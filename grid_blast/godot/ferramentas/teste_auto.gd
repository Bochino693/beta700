extends Node
## Autoteste do GRID BLAST: robos jogam todas as combinacoes (3 jogos x 1/2/4
## jogadores) entrando pela mesma fila de toques da mesa, e o protocolo UDP e
## conferido com pacotes montados a mao.
##
##   godot --headless --path . -- --autoteste
##   godot --path . -- --autoteste --capturas=/pasta   (salva PNGs das telas)

const Main := preload("res://main.gd")
const LADO := 12
const N := 144

var m: Node
var cenarios: Array = []
var i_cen := 0
var ultimo_estado := -1
var t_fase := 0.0
var tocou := false
var registrado := false
var prox: Array[float] = [0.0, 0.0, 0.0, 0.0]
var falhas := 0
var capturas := ""
var capturado := {}
var testou_timeout := false
var observar := false   # so assiste: quem toca e a mesa (ESP32 de verdade ou simulado)
var t_total := 0.0


func _ready() -> void:
	m = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capturas="):
			capturas = a.substr(11)
		elif a == "--observar":
			observar = true
	if observar:
		print("=== observando: os toques vem da mesa por UDP ===")
		return
	if capturas != "":  # para as fotos basta um cenario de cada jogo
		cenarios = [[0, 4], [1, 2], [2, 1]]
	else:
		for n in [4, 2, 1]:
			for j in 3:
				cenarios.append([j, n])
	Engine.time_scale = 2.0 if capturas != "" else 4.0
	_teste_protocolo()


func checar(cond: bool, msg: String) -> void:
	if cond:
		print("   ok: ", msg)
	else:
		print("   ** FALHA: ", msg)
		falhas += 1


func toque(c: int) -> void:
	m.mesa.injetar_toque(c)


func faixa(f: int) -> int:
	return 3 * LADO + f * 4 + 1


func _process(delta: float) -> void:
	if observar:
		_observar(delta)
		return
	if m.estado != ultimo_estado:
		ultimo_estado = m.estado
		t_fase = 0.0
		tocou = false
		registrado = false
	t_fase += delta
	var cen: Array = cenarios[mini(i_cen, cenarios.size() - 1)]
	match m.estado:
		Main.ATRACAO:
			_capturar("1_vitrine", 2.0)
			if capturas != "" and not capturado.has("1c_vitrine_recordes"):
				_capturar("1b_vitrine_jogos", 11.0)
				_capturar("1c_vitrine_recordes", 20.0)
				return
			if testou_timeout:
				print("\n%s (%d falhas)" % ["TODOS OS TESTES PASSARAM" if falhas == 0 else "TESTES FALHARAM", falhas])
				get_tree().quit(1 if falhas else 0)
				return
			if t_fase > 0.8 and not tocou:
				tocou = true
				toque(randi() % N)
		Main.JOGADORES:
			_capturar("2_jogadores", 0.75)
			if i_cen >= cenarios.size():
				if not tocou:
					tocou = true
					print("\n=== tempo esgotado no menu volta para a vitrine ===")
					testou_timeout = true
				return
			if t_fase > 0.8 and not tocou:
				tocou = true
				toque(faixa([1, 2, 4].find(cen[1])))
		Main.ESCOLHA:
			_capturar("3_escolha", 0.75)
			if t_fase > 0.8 and not tocou:
				tocou = true
				checar(m.n_jog == cen[1], "faixa escolheu %d jogador(es)" % cen[1])
				toque(faixa(cen[0]))
		Main.CONTAGEM:
			_capturar("4_contagem", 1.2)
			if not tocou:
				tocou = true
				checar(m.indice_jogo == cen[0], "faixa escolheu o jogo %s" % m.jogo.nome)
				print("\n=== %s com %d jogador(es) ===" % [m.jogo.nome, m.n_jog])
				m.jogo.duracao = 20.0 if capturas == "" else 30.0
				for p in 4:
					prox[p] = 0.0
		Main.JOGO:
			_robos(delta)
			_capturar("5_jogo_%d_%dp" % [cen[0], cen[1]], 9.0)
			if capturas != "" and i_cen == 0 and t_fase > 10.0 and not capturado.has("7_mesa_virtual"):
				m.mesa_virtual = true
				await _capturar("7_mesa_virtual", 10.0)
				m.mesa_virtual = false
		Main.FIM:
			_capturar("6_fim_%d_%dp" % [cen[0], cen[1]], 3.3)
			if not registrado:
				registrado = true
				var j = m.jogo
				for p in m.n_jog:
					print("   P%d: %d pontos, %s" % [p + 1, j.pontos[p], j.texto_stat(p)])
				var todos := true
				for p in m.n_jog:
					todos = todos and j.pontos[p] > 0
				checar(todos, "todos os jogadores pontuaram")
				var ordenado := true
				for k in range(1, m.ranking.size()):
					ordenado = ordenado and j.pontos[m.ranking[k - 1]] >= j.pontos[m.ranking[k]]
				checar(ordenado and m.ranking.size() == m.n_jog, "ranking em ordem")
			if t_fase > 3.4 and not tocou:
				tocou = true
				i_cen += 1
				toque(5)  # jogar de novo direto do fim


func _observar(delta: float) -> void:
	t_total += delta
	if m.estado != ultimo_estado:
		ultimo_estado = m.estado
		print("   estado: ", ["VITRINE", "JOGADORES", "ESCOLHA", "CONTAGEM", "JOGO", "FIM"][m.estado],
			"  (mesa conectada: %s)" % m.mesa.conectada())
		if m.estado == Main.CONTAGEM:
			m.jogo.duracao = 15.0
		if m.estado == Main.FIM:
			var j = m.jogo
			var ok: bool = m.mesa.conectada() and m.n_jog == 2 and j is Main.Jogos.Territorio
			for p in m.n_jog:
				print("   P%d: %d pontos, %s" % [p + 1, j.pontos[p], j.texto_stat(p)])
				ok = ok and j.pontos[p] > 0
			print("   pacotes da mesa recebidos: %d, quadros enviados: %d" % [m.mesa.pacotes_recebidos, m.mesa.quadros_enviados])
			print("OBSERVACAO ", "OK" if ok else "FALHOU")
			get_tree().quit(0 if ok else 1)
	if t_total > 50.0:
		print("OBSERVACAO FALHOU: tempo esgotado no estado %d" % m.estado)
		get_tree().quit(1)


func _robos(delta: float) -> void:
	var j = m.jogo
	var tj: float = j.t
	if j is Main.Jogos.Territorio:
		for p in m.n_jog:
			if tj < prox[p]:
				continue
			prox[p] = tj + randf_range(0.18, 0.4)
			var alvos: Array[int] = []
			for c in j.zona[p]:
				if j.cor[c] != p or j.apagando[c] > 0.0:
					alvos.append(c)
			if not alvos.is_empty():
				toque(alvos.pick_random())
	elif j is Main.Jogos.Chuva:
		for g in j.gotas:
			var p: int = g["p"]
			if tj < prox[p]:
				continue
			var bomba: bool = int(g["tipo"]) == 2
			if randf() < delta * (0.3 if bomba else 4.0):
				prox[p] = tj + 0.15
				toque(clampi(floori(float(g["y"])), 0, LADO - 1) * LADO + int(g["x"]))
	elif j is Main.Jogos.Pong:
		for b in j.bolas:
			if float(b["pausa"]) > 0.0:
				continue
			var pos: Vector2 = b["pos"]
			var vel: Vector2 = b["vel"]
			var perto := pos.y < 2.5 if vel.y < 0.0 else pos.y > 9.5
			if perto and randf() < delta * 7.0:
				toque(clampi(floori(pos.y), 0, LADO - 1) * LADO + clampi(floori(pos.x), 0, LADO - 1))


func _capturar(nome: String, depois: float) -> void:
	if capturas == "" or capturado.has(nome) or t_fase < depois:
		return
	capturado[nome] = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(capturas.path_join(nome + ".png"))
	print("   captura: ", nome)


## Pacotes montados a mao, como o ESP32 manda
func _teste_protocolo() -> void:
	print("=== protocolo UDP da mesa ===")
	var mesa = m.mesa
	var h := PackedByteArray([0x48])
	h.resize(30)
	h.encode_u32(1, 777)     # boot
	h.encode_u32(5, 40)      # seq atual
	h.encode_u16(9, 0x0FFF)  # 12 sensores
	h[11] = 90
	h[12 + 1] = 0x04          # celula 10 tocada
	mesa._tratar(h, "10.0.0.9")
	checar(mesa.numero_sensores() == 12 and mesa.tocados[10] == 1, "batimento: 12 sensores e celula 10 tocada")
	checar(mesa.ip_mesa == "10.0.0.9", "aprende o IP da mesa pela resposta")
	var e := _pacote_toques(777, 42, [7, 8, 9])  # seqs 40,41,42: so 41 e 42 sao novos
	mesa._tratar(e, "10.0.0.9")
	checar(mesa.pegar_toques() == [8, 9], "toques novos entram, os ja vistos nao")
	mesa._tratar(e, "10.0.0.9")
	checar(mesa.pegar_toques().is_empty(), "pacote repetido nao duplica toque")
	mesa._tratar(_pacote_toques(777, 44, [9, 11, 12]), "10.0.0.9")
	checar(mesa.pegar_toques() == [11, 12], "pacote perdido no meio: o reenvio recupera o toque")
	mesa._tratar(_pacote_toques(5, 2, [20, 21]), "10.0.0.9")
	checar(mesa.pegar_toques() == [20, 21], "mesa reiniciada (boot novo): toques voltam a contar do zero")
	checar(mesa.conectada(), "mesa marcada como conectada")
	mesa.ip_mesa = "192.168.4.1"


func _pacote_toques(boot: int, seq: int, celulas: Array) -> PackedByteArray:
	var p := PackedByteArray([0x45])
	p.resize(10)
	p.encode_u32(1, boot)
	p.encode_u32(5, seq)
	p[9] = celulas.size()
	for c in celulas:
		p.append(c)
	return p
