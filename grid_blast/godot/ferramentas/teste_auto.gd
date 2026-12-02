extends Node
## Autoteste do GRID BLAST (Godot 3.6): robos entram pelos pontos da mesa e
## jogam as 4 fases com 4, 2, 1 e 3 jogadores, entrando pela mesma fila de
## toques da mesa. O protocolo UDP e conferido com pacotes montados a mao.
##
##   godot --no-window --path . -- --autoteste
##   godot --path . -- --autoteste --capturas=/pasta   (salva PNGs das telas)

const Main = preload("res://main.gd")
const Jogos = preload("res://jogos.gd")
const LADO := 12
const N := 144

var m: Node
var cenarios = [[0, 1, 2, 3], [0, 3], [2], [1, 2, 3]]
var i_cen = 0
var ultimo_estado = -1
var t_fase = 0.0
var feito = {}
var prox = [0.0, 0.0, 0.0, 0.0]
var falhas = 0
var capturas = ""
var capturado = {}
var testou_timeout = false
var observar = false
var t_total = 0.0


func _ready() -> void:
	m = get_parent()
	for a in OS.get_cmdline_args():
		if a.begins_with("--capturas="):
			capturas = a.substr(11, a.length() - 11)
		elif a == "--observar":
			observar = true
	if observar:
		print("=== observando: os toques vem da mesa por UDP ===")
		return
	if capturas != "":
		cenarios = [[0, 1, 2, 3], [1, 2]]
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


func _process(delta: float) -> void:
	if observar:
		_observar(delta)
		return
	if m.estado != ultimo_estado:
		ultimo_estado = m.estado
		t_fase = 0.0
		feito = {}
	t_fase += delta
	var cen: Array = cenarios[min(i_cen, cenarios.size() - 1)]
	match m.estado:
		Main.ATRACAO:
			_capturar("1_vitrine", 2.0)
			if capturas != "" and not capturado.has("1c_vitrine_recordes"):
				_capturar("1b_vitrine_fases", 11.0)
				_capturar("1c_vitrine_recordes", 20.0)
				return
			if testou_timeout:
				print("\n%s (%d falhas)" % ["TODOS OS TESTES PASSARAM" if falhas == 0 else "TESTES FALHARAM", falhas])
				get_tree().quit(1 if falhas else 0)
				return
			if i_cen >= cenarios.size():
				if t_fase > 0.8 and not feito.has("toque"):
					feito["toque"] = true
					toque(5 * LADO + 5)   # fora dos pontos: entra na tela de entrada sem ninguem
				return
			if t_fase > 0.8 and not feito.has("toque"):
				feito["toque"] = true
				print("\n=== %d jogador(es): %s ===" % [cen.size(), str(cen)])
				toque(Jogos.celulas_entrada(cen[0])[1])
		Main.ENTRADA:
			if i_cen >= cenarios.size():
				if not feito.has("timeout"):
					feito["timeout"] = true
					print("\n=== ninguem entrou: volta para a vitrine sozinho ===")
					testou_timeout = true
				return
			for k in range(1, cen.size()):
				if t_fase > 0.4 * k and not feito.has("p%d" % k):
					feito["p%d" % k] = true
					toque(Jogos.celulas_entrada(cen[k])[3])
			_capturar("2_entrada", 0.4 * cen.size() + 0.3)
			if t_fase > 0.4 * cen.size() + 0.5 and not feito.has("rapido"):
				feito["rapido"] = true
				var quem = []
				for p in 4:
					if m.entrou[p]:
						quem.append(p)
				checar(quem == cen, "entraram exatamente os jogadores que bateram: %s" % str(quem))
				m.espera = min(m.espera, 0.6)
		Main.JOGO:
			var pt = m.partida
			if not feito.has("ok"):
				feito["ok"] = true
				pt.fator_duracao = 0.4
				pt.fase_atual.duracao *= 0.4
				for p in 4:
					prox[p] = 0.0
				checar(pt.intervalo > 5.0 and pt.fase == 0, "a fase 1 tambem tem apresentacao e 3, 2, 1")
			_robos(delta)
			if pt.fase == 0 and pt.em_contagem() and pt.numero_contagem() == 2:
				_capturar("3_contagem", 0.0)
			if pt.intervalo <= 0.0 and pt.fase_atual.t > pt.fase_atual.duracao * 0.6:
				_capturar("4_fase%d_%dp" % [pt.fase + 1, cen.size()], 0.0)
			if pt.fase == 1 and pt.intervalo > Jogos.CONTA + 0.6:
				_capturar("5_intervalo", 0.0)
			if pt.fase == 1 and pt.em_contagem():
				_capturar("5b_contagem_fase2", 0.0)
		Main.FIM:
			_capturar("6_fim_%dp" % cen.size(), 3.3)
			if not feito.has("conferiu"):
				feito["conferiu"] = true
				var pt = m.partida
				for p in pt.ativos:
					print("   P%d: %d pontos, %d acertos, %d vermelhos" % [p + 1, pt.pontos[p], pt.acertos[p], pt.vermelhos[p]])
				var todos = true
				for p in pt.ativos:
					todos = todos and pt.pontos[p] > 0
				checar(todos, "todos os jogadores pontuaram")
				checar(pt.fase >= pt.total_fases(), "passou pelas %d fases" % pt.total_fases())
				var ordenado = true
				for k in range(1, m.ranking.size()):
					ordenado = ordenado and pt.pontos[m.ranking[k - 1]] >= pt.pontos[m.ranking[k]]
				checar(ordenado and m.ranking.size() == cen.size(), "ranking em ordem")
				var verm = 0
				for p in pt.ativos:
					verm += pt.vermelhos[p]
				checar(verm > 0, "bater no vermelho tira pontos (%d vezes)" % verm)
			if t_fase > 3.4 and not feito.has("de_novo"):
				feito["de_novo"] = true
				i_cen += 1
				if i_cen < cenarios.size():
					toque(Jogos.celulas_entrada(cenarios[i_cen][0])[0])   # jogar de novo direto do fim
					print("\n=== %d jogador(es): %s ===" % [cenarios[i_cen].size(), str(cenarios[i_cen])])
				else:
					m._mudar(Main.ATRACAO)


func _robos(_delta: float) -> void:
	var pt = m.partida
	if pt.intervalo > 0.0 or pt.fase_atual == null:
		for p in 4:
			prox[p] = 0.0   # a fase nova comeca do tempo zero
		return
	var f = pt.fase_atual
	var tj: float = f.t
	for p in pt.ativos:
		if tj < prox[p]:
			continue
		# de vez em quando o robo erra e bate no vermelho
		if randf() < 0.04:
			var erros: Array = f.celulas_obstaculo(p)
			for v in f.vermelhos:
				if int(v["p"]) == p:
					erros.append(int(v["c"]))
			if not erros.empty():
				prox[p] = tj + 0.3
				toque(erros[randi() % erros.size()])
				return
		for l in f.luzes:
			if int(l["p"]) == p:
				prox[p] = tj + rand_range(0.15, 0.35)
				toque(int(l["c"]))
				break


func _observar(delta: float) -> void:
	t_total += delta
	if m.estado != ultimo_estado:
		ultimo_estado = m.estado
		print("   estado: ", ["VITRINE", "ENTRADA", "CONTAGEM", "JOGO", "FIM"][m.estado],
			"  (mesa conectada: %s)" % m.mesa.conectada())
		if m.estado == Main.JOGO:
			m.partida.fator_duracao = 0.25
			m.partida.fase_atual.duracao *= 0.25
		if m.estado == Main.FIM:
			var pt = m.partida
			var ok: bool = m.mesa.conectada() and pt.ativos.size() == 2
			for p in pt.ativos:
				print("   P%d: %d pontos" % [p + 1, pt.pontos[p]])
				ok = ok and pt.pontos[p] > 0
			print("   pacotes da mesa recebidos: %d, quadros enviados: %d" % [m.mesa.pacotes_recebidos, m.mesa.quadros_enviados])
			print("OBSERVACAO ", "OK" if ok else "FALHOU")
			get_tree().quit(0 if ok else 1)
	if t_total > 90.0:
		print("OBSERVACAO FALHOU: tempo esgotado no estado %d" % m.estado)
		get_tree().quit(1)


func _capturar(nome: String, depois: float) -> void:
	if capturas == "" or capturado.has(nome) or t_fase < depois:
		return
	capturado[nome] = true
	yield(VisualServer, "frame_post_draw")
	var img: Image = get_viewport().get_texture().get_data()
	img.flip_y()
	img.save_png(capturas.plus_file(nome + ".png"))
	print("   captura: ", nome)


## Pacotes montados a mao, como o ESP32 manda
func _teste_protocolo() -> void:
	print("=== protocolo UDP da mesa ===")
	var mesa = m.mesa
	var h = PoolByteArray([0x48])
	h.resize(30)
	for i in range(1, 30):
		h[i] = 0
	h = _u32(h, 1, 777)
	h = _u32(h, 5, 40)
	h[9] = 0xFF
	h[10] = 0x0F
	h[11] = 90
	h[12 + 1] = 0x04          # celula 10 tocada
	mesa._tratar(h, "10.0.0.9")
	checar(mesa.numero_sensores() == 12 and mesa.tocados[10] == 1, "batimento: 12 sensores e celula 10 tocada")
	checar(mesa.ip_mesa == "10.0.0.9", "aprende o IP da mesa pela resposta")
	var e = _pacote_toques(777, 42, [7, 8, 9])  # seqs 40,41,42: so 41 e 42 sao novos
	mesa._tratar(e, "10.0.0.9")
	checar(mesa.pegar_toques() == [8, 9], "toques novos entram, os ja vistos nao")
	mesa._tratar(e, "10.0.0.9")
	checar(mesa.pegar_toques().empty(), "pacote repetido nao duplica toque")
	mesa._tratar(_pacote_toques(777, 44, [9, 11, 12]), "10.0.0.9")
	checar(mesa.pegar_toques() == [11, 12], "pacote perdido no meio: o reenvio recupera o toque")
	mesa._tratar(_pacote_toques(5, 2, [20, 21]), "10.0.0.9")
	checar(mesa.pegar_toques() == [20, 21], "mesa reiniciada (boot novo): toques voltam a contar do zero")
	checar(mesa.conectada(), "mesa marcada como conectada")
	mesa.ip_mesa = "192.168.4.1"
	# mapa das areas
	var mapa: Array = Jogos.montar_mapa([2])
	checar(mapa[11 * LADO] == 2 and mapa[6 * LADO + 5] == 2 and mapa[6 * LADO + 11] == -1 and mapa[0] == -1,
		"1 jogador: so o quadrante dele")
	mapa = Jogos.montar_mapa([0, 1, 3])
	checar(mapa[0] == 0 and mapa[11] == 1 and mapa[11 * LADO + 11] == 3 and mapa[11 * LADO] == -1 and mapa[6 * LADO + 5] == -1,
		"3 jogadores: cada um no seu quadrante, o quarto fica desativado")
	var conta = [0, 0, 0, 0, 0]
	for c in N:
		conta[mapa[c] + 1] += 1
	checar(conta == [36, 36, 36, 0, 36], "cada area tem 36 quadrados (6 x 6)")
	_teste_mecanicas()
	checar(Jogos.entrada_em(Jogos.celulas_entrada(3)[0]) == 3 and Jogos.entrada_em(5 * LADO + 5) == -1,
		"pontos de entrada reconhecidos")


## Faixa vermelha e bloco girando, conferidos passo a passo
func _teste_mecanicas() -> void:
	print("=== mecanicas do vermelho ===")
	var pt = Jogos.Partida.new([0, 2])
	checar(pt.intervalo == Jogos.INTERVALO, "toda fase comeca com apresentacao + 3, 2, 1")
	# FAIXA
	var fx = Jogos.Faixa.new(pt)
	fx.duracao = 20.0
	for k in 60:
		fx.atualizar(0.05)
	var faixa: Array = fx.celulas_obstaculo(0)
	checar(faixa.size() == 6, "a faixa cobre uma linha inteira da area (6 quadrados): %d" % faixa.size())
	var fora = true
	for c in faixa:
		fora = fora and Jogos.quadrante(c) == 0
	checar(fora, "a faixa fica so dentro da area do jogador")
	var v0 = pt.vermelhos[0]
	fx.tocar(faixa[0])
	checar(pt.vermelhos[0] == v0 + 1, "bater na faixa tira pontos")
	# mao parada no caminho da faixa
	var alvo = -1
	for k in 200:
		fx.atualizar(0.02)
		var cs: Array = fx.celulas_obstaculo(2)
		if not cs.empty():
			var f2: Dictionary = fx.faixas[2]
			var ix = fx.indice(2) + int(f2["dir"])
			for c in fx.zona[2]:
				if fx.cobre(2, c, ix):
					alvo = c
					break
			if alvo >= 0:
				break
	checar(alvo >= 0, "achou um quadrado no caminho da faixa")
	if alvo >= 0:
		pt.pressionados[alvo] = 1
		var v2 = pt.vermelhos[2]
		for k in 40:
			fx.atualizar(0.02)
		checar(pt.vermelhos[2] == v2 + 1, "mao parada no caminho da faixa leva vermelho (uma vez so)")
		pt.pressionados[alvo] = 0
	# luz apagada pela faixa
	fx.luzes = []
	var idx = fx.indice(0)
	var luz_cel = -1
	if idx >= 0:
		var prox_i = idx + int(fx.faixas[0]["dir"])
		for c in fx.zona[0]:
			if fx.cobre(0, c, prox_i):
				luz_cel = c
				break
	if luz_cel >= 0:
		fx.luzes.append({"c": luz_cel, "p": 0, "vida": 5.0, "total": 5.0, "tipo": 0})
		for k in 30:
			fx.atualizar(0.02)
		checar(fx.luzes.empty() or int(fx.luzes[0]["c"]) != luz_cel, "a faixa apaga a luz por onde passa")
	# BLOCO GIRANDO
	var gi = Jogos.Girando.new(pt, false)
	gi.duracao = 20.0
	var cs0: Array = gi.celulas_obstaculo(0)
	checar(cs0.size() == 4, "o bloco vermelho tem 2 x 2 quadrados")
	var antes = str(cs0)
	for k in 30:
		gi.atualizar(0.03)
	checar(str(gi.celulas_obstaculo(0)) != antes, "o bloco anda pela borda da area")
	var v3 = pt.vermelhos[0]
	gi.tocar(gi.celulas_obstaculo(0)[0])
	checar(pt.vermelhos[0] == v3 + 1, "bater no bloco tira pontos")
	gi.t = 12.0
	gi.atualizar(0.01)
	checar(gi.celulas_obstaculo(0).size() == 8, "na segunda metade entra o segundo bloco")
	checar(gi.celulas_obstaculo(1).empty(), "quadrante desativado nao tem bloco")


## (PoolByteArray e copiado ao passar: por isso devolve o pacote)
func _u32(p: PoolByteArray, pos: int, v: int) -> PoolByteArray:
	p[pos] = v & 0xFF
	p[pos + 1] = (v >> 8) & 0xFF
	p[pos + 2] = (v >> 16) & 0xFF
	p[pos + 3] = (v >> 24) & 0xFF
	return p


func _pacote_toques(boot: int, seq: int, celulas: Array) -> PoolByteArray:
	var p = PoolByteArray([0x45])
	p.resize(10)
	p = _u32(p, 1, boot)
	p = _u32(p, 5, seq)
	p[9] = celulas.size()
	for c in celulas:
		p.append(c)
	return p
