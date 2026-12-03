extends Node
## Autoteste do GRID BLAST (Godot 3.6): robos entram pelos pontos da mesa,
## votam no jogo tocando nos paineis e jogam os 3 niveis, com 1 a 4
## jogadores, passando pelos 6 jogos. Tambem confere as areas, as mecanicas
## do vermelho, o modo FICHA (moedeiro) e o cadastro do modo EVENTO, e o
## protocolo UDP com pacotes montados a mao.
##
##   godot --no-window --path . -- --autoteste
##   godot --path . -- --autoteste --capturas=/pasta   (salva PNGs das telas)

const Main = preload("res://main.gd")
const Jogos = preload("res://jogos.gd")
const LADO := 12
const N := 144

var m: Node
## [jogadores, jogo]: 0 batatinha, 1 pega-pega, 2 lava, 3 genius, 4 redemoinho,
## 5 laser, 6 cobrinha, 7 meteoros, 8 toupeira, 9 cadeiras, 10 batata, 11 surpresa
var cenarios = [[[0, 1, 2, 3], 0], [[0, 1], 1], [[2], 2], [[1, 2, 3], 3], [[0, 3], 4], [[0, 1, 2, 3], 5],
	[[1, 3], 6], [[0, 2], 7], [[3], 8], [[0, 1, 2], 9], [[0, 1, 2, 3], 10], [[1, 2], 11]]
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
var _roteiro = 0        # capturas das telas extras (menu, cadastro, ficha)
var _t_roteiro = 0.0
var _modo_antes = ""
var _fichas_antes = 0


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
		cenarios = [[[0, 1, 2, 3], 0], [[0, 1], 9], [[1, 2, 3], 2], [[0, 3], 11]]
	Engine.time_scale = 2.0 if capturas != "" else 4.0
	_modo_antes = m.config.modo
	_fichas_antes = m.config.fichas
	m.config.modo = "livre"
	m.config.chamariz = false
	_teste_protocolo()


func checar(cond: bool, msg: String) -> void:
	if cond:
		print("   ok: ", msg)
	else:
		print("   ** FALHA: ", msg)
		falhas += 1


func toque(c: int) -> void:
	m.mesa.injetar_toque(c)


func _fim_dos_testes() -> void:
	m.config.modo = _modo_antes
	m.config.fichas = _fichas_antes
	m.config.salvar()
	print("\n%s (%d falhas)" % ["TODOS OS TESTES PASSARAM" if falhas == 0 else "TESTES FALHARAM", falhas])
	get_tree().quit(1 if falhas else 0)


func _process(delta: float) -> void:
	if observar:
		_observar(delta)
		return
	if m.estado != ultimo_estado:
		ultimo_estado = m.estado
		t_fase = 0.0
		feito = {}
	t_fase += delta
	if capturas != "" and _roteiro < 10:
		_telas_extras(delta)
		return
	var cen: Array = cenarios[min(i_cen, cenarios.size() - 1)]
	var quem: Array = cen[0]
	match m.estado:
		Main.ATRACAO:
			_capturar("1_vitrine", 2.0)
			if capturas != "" and not capturado.has("1c_vitrine_recordes"):
				_capturar("1b_vitrine_jogos", 11.0)
				_capturar("1c_vitrine_recordes", 20.0)
				return
			if testou_timeout:
				_fim_dos_testes()
				return
			if i_cen >= cenarios.size():
				if t_fase > 0.8 and not feito.has("toque"):
					feito["toque"] = true
					toque(5 * LADO + 5)   # fora dos pontos: entra na tela de entrada sem ninguem
				return
			if t_fase > 0.8 and not feito.has("toque"):
				feito["toque"] = true
				print("\n=== %d jogador(es): %s · jogo %s ===" % [quem.size(), str(quem), Jogos.JOGOS[cen[1]]["nome"]])
				toque(Jogos.celulas_entrada(quem[0])[1])
		Main.ENTRADA:
			if i_cen >= cenarios.size():
				if not feito.has("timeout"):
					feito["timeout"] = true
					print("\n=== ninguem entrou: volta para a vitrine sozinho ===")
					testou_timeout = true
				return
			for k in range(1, quem.size()):
				if t_fase > 0.4 * k and not feito.has("p%d" % k):
					feito["p%d" % k] = true
					toque(Jogos.celulas_entrada(quem[k])[3])
			_capturar("2_entrada", 0.4 * quem.size() + 0.3)
			if t_fase > 0.4 * quem.size() + 0.5 and not feito.has("rapido"):
				feito["rapido"] = true
				var dentro = []
				for p in 4:
					if m.entrou[p]:
						dentro.append(p)
				checar(dentro == quem, "entraram exatamente os jogadores que bateram: %s" % str(dentro))
				m.espera = min(m.espera, 0.6)
		Main.ESCOLHA:
			# cada robo vota tocando no painel do jogo do cenario
			var cel: int = Jogos.celulas_painel(cen[1])[5]
			for k in quem.size():
				if t_fase > 0.3 + 0.3 * k and not feito.has("v%d" % k):
					feito["v%d" % k] = true
					var p: int = quem[k]
					# toca no painel, dentro do quadrante do jogador quando da
					var alvo = cel
					for c in Jogos.celulas_painel(cen[1]):
						if Jogos.quadrante(c) == p:
							alvo = c
							break
					toque(alvo)
			_capturar("3_escolha", 0.3 + 0.3 * quem.size())
		Main.JOGO:
			var pt = m.partida
			if not feito.has("ok"):
				feito["ok"] = true
				pt.fator_duracao = 0.4
				pt.fase_atual.duracao *= 0.4
				for p in 4:
					prox[p] = 0.0
				checar(pt.jogo == cen[1], "o jogo votado foi o escolhido: %s" % pt.nome_jogo())
				checar(pt.intervalo > 5.0 and pt.fase == 0, "o nivel 1 tambem tem apresentacao e 3, 2, 1")
			_robos(delta)
			if pt.em_como_jogar() and pt.intervalo < Jogos.INTERVALO + Jogos.COMO_JOGAR - 1.0:
				_capturar("3b_como_jogar_%s" % pt.id_jogo(), 0.0)
			if pt.fase == 0 and pt.em_contagem() and pt.numero_contagem() == 2:
				_capturar("4_contagem_%dp" % quem.size(), 0.0)
			if pt.intervalo <= 0.0 and pt.fase_atual.t > pt.fase_atual.duracao * 0.6:
				_capturar("5_%s_nivel%d_%dp" % [pt.id_jogo(), pt.fase + 1, quem.size()], 0.0)
		Main.FIM:
			_capturar("6_fim_%dp" % quem.size(), 3.3)
			if not feito.has("conferiu"):
				feito["conferiu"] = true
				var pt = m.partida
				for p in pt.ativos:
					print("   P%d: %d pontos, %d acertos, %d vermelhos" % [p + 1, pt.pontos[p], pt.acertos[p], pt.vermelhos[p]])
				var todos = true
				for p in pt.ativos:
					todos = todos and pt.pontos[p] > 0
				checar(todos, "todos os jogadores pontuaram")
				checar(pt.fase >= pt.total_fases(), "passou pelos %d niveis" % pt.total_fases())
				var ordenado = true
				for k in range(1, m.ranking.size()):
					ordenado = ordenado and pt.pontos[m.ranking[k - 1]] >= pt.pontos[m.ranking[k]]
				checar(ordenado and m.ranking.size() == quem.size(), "ranking em ordem")
			if t_fase > 3.4 and not feito.has("de_novo"):
				feito["de_novo"] = true
				i_cen += 1
				if i_cen < cenarios.size():
					var prox_cen: Array = cenarios[i_cen]
					print("\n=== %d jogador(es): %s · jogo %s ===" % [prox_cen[0].size(), str(prox_cen[0]),
						Jogos.JOGOS[prox_cen[1]]["nome"]])
					toque(Jogos.celulas_entrada(prox_cen[0][0])[0])   # jogar de novo direto do fim
				else:
					m._mudar(Main.ATRACAO)


## menu do operador, cadastro do evento e vitrine do modo ficha (so com --capturas)
func _telas_extras(delta: float) -> void:
	_t_roteiro += delta
	if _t_roteiro < 1.2:
		return
	_t_roteiro = 0.0
	match _roteiro:
		0:
			m.menu.abrir()
			m.menu.sel = 2
		1:
			_foto("7_menu_operador")
		2:
			m.menu.fechar()
			m.config.modo = "ficha"
			m.config.fichas = 0
			m._t_chamariz = m.t
		3:
			_foto("8_vitrine_ficha_chamariz")
		4:
			m.config.modo = "evento"
			m._mudar(Main.ENTRADA)
			m._entrar(2)
			for x in ["M", "A", "R", "I", "A", "ESPAÇO", "C", "L", "A", "R", "A", "PRÓXIMO", "1", "9", "PRÓXIMO", "1", "1", "9", "8"]:
				m.cadastro._digitar(x)
			m.cadastro.lin = 2
			m.cadastro.col = 1
		5:
			_foto("9_cadastro_evento")
		6:
			m.cadastro.fechar()
			m.config.modo = "ficha"
			m.config.fichas = 0
			m._mudar(Main.ATRACAO)
		7:
			m.config.adicionar_fichas(1)
			m._ficha_entrou(1)
		8:
			_foto("10_ficha_inserida")
		9:
			m.config.modo = "livre"
			m.config.fichas = _fichas_antes
			m._mudar(Main.ATRACAO)
	_roteiro += 1


func _foto(nome: String) -> void:
	yield(VisualServer, "frame_post_draw")
	var img: Image = get_viewport().get_texture().get_data()
	img.flip_y()
	img.save_png(capturas.plus_file(nome + ".png"))
	print("   captura: ", nome)


func _robos(_delta: float) -> void:
	var pt = m.partida
	if pt.intervalo > 0.0 or pt.fase_atual == null:
		for p in 4:
			prox[p] = 0.0   # o nivel novo comeca do tempo zero
		return
	var f = pt.fase_atual
	var tj: float = f.t
	for p in pt.ativos:
		if tj < prox[p]:
			continue
		# de vez em quando o robo erra e bate no vermelho
		if randf() < 0.03:
			var erros: Array = f.celulas_obstaculo(p)
			for v in f.vermelhos:
				if int(v["p"]) == p:
					erros.append(int(v["c"]))
			if not erros.empty():
				prox[p] = tj + 0.3
				toque(erros[randi() % erros.size()])
				return
		var alvo: int = f.alvo_bom(p)
		if alvo >= 0:
			prox[p] = tj + rand_range(0.15, 0.35)
			toque(alvo)


func _observar(delta: float) -> void:
	t_total += delta
	if m.estado != ultimo_estado:
		ultimo_estado = m.estado
		print("   estado: ", ["VITRINE", "ENTRADA", "-", "JOGO", "FIM", "ESCOLHA"][m.estado],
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
	if t_total > 120.0:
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
	h.resize(34)
	for i in range(1, 34):
		h[i] = 0
	h = _u32(h, 1, 777)
	h = _u32(h, 5, 40)
	h[9] = 0xFF
	h[10] = 0x0F
	h[11] = 90
	h[12 + 1] = 0x04          # celula 10 tocada
	h = _u32(h, 30, 3)        # 3 fichas no moedeiro
	mesa._tratar(h, "10.0.0.9")
	checar(mesa.numero_sensores() == 12 and mesa.tocados[10] == 1, "batimento: 12 sensores e celula 10 tocada")
	checar(mesa.fichas_total == 3 and mesa.boot_mesa == 777, "batimento novo traz o total de fichas do moedeiro")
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
	mesa.fichas_total = -1
	_teste_areas()
	_teste_mecanicas()
	_teste_tecla_9()
	_teste_letreiro()
	_teste_fichas()
	_teste_cadastro()
	checar(Jogos.entrada_em(Jogos.celulas_entrada(3)[0]) == 3 and Jogos.entrada_em(5 * LADO + 5) == -1,
		"pontos de entrada reconhecidos")


func _teste_areas() -> void:
	print("=== areas dos jogadores ===")
	var mapa: Array = Jogos.montar_mapa([2])
	checar(mapa[0] == 2 and mapa[143] == 2, "1 jogador: a mesa inteira")
	mapa = Jogos.montar_mapa([0, 1])
	checar(mapa[0] == 0 and mapa[11 * LADO + 5] == 0 and mapa[6] == 1 and mapa[143] == 1,
		"2 jogadores do mesmo lado: metade esquerda e metade direita (mesa toda)")
	mapa = Jogos.montar_mapa([0, 3])
	checar(mapa[11] == 0 and mapa[5 * LADO + 11] == 0 and mapa[6 * LADO] == 3 and mapa[132] == 3,
		"2 jogadores em lados opostos: cada um com a metade do seu lado")
	mapa = Jogos.montar_mapa([0, 1, 3])
	checar(mapa[0] == 0 and mapa[11] == 1 and mapa[143] == 3 and mapa[11 * LADO] == -1 and mapa[6 * LADO + 5] == -1,
		"3 jogadores: cada um no seu quadrante, o quarto fica desativado")
	var conta = [0, 0, 0, 0, 0]
	for c in N:
		conta[mapa[c] + 1] += 1
	checar(conta == [36, 36, 36, 0, 36], "com 3 jogadores cada area tem 36 quadrados (6 x 6)")
	checar(Jogos.painel_em(0) == 0 and Jogos.painel_em(11) == 2 and Jogos.painel_em(143) == 11 and Jogos.celulas_painel(4).size() == 12, "12 paineis de escolha na mesa (4 x 3)")


## Faixa vermelha, bloco girando e memoria, conferidos passo a passo
func _teste_mecanicas() -> void:
	print("=== mecanicas do vermelho ===")
	var pt = Jogos.Partida.new([0, 1, 2], 1, 20.0)
	checar(abs(pt.intervalo - (Jogos.INTERVALO + Jogos.COMO_JOGAR)) < 0.01, "antes do nivel 1: como jogar + nome + 3, 2, 1")
	# FAIXA
	var fx = Jogos.Faixa.new(pt, 0)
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
		var f2: Dictionary = fx.faixas[2][0]
		var ix = fx.indice(2, f2)
		if ix >= 0:
			for c in fx.zona[2]:
				if fx.cobre(2, f2, c, ix + int(f2["dir"])):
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
	var dupla = Jogos.Faixa.new(pt, 2)
	checar(dupla.faixas[0].size() == 2, "nivel 3 da faixa: duas faixas")
	# COBRINHA
	var cb = Jogos.Cobrinha.new(pt, 0)
	cb.duracao = 20.0
	var corpo0 = str(cb.celulas_obstaculo(0))
	for k in 40:
		cb.atualizar(0.03)
	checar(str(cb.celulas_obstaculo(0)) != corpo0, "a cobrinha anda pela area")
	var dentro = true
	for c in cb.celulas_obstaculo(0):
		dentro = dentro and Jogos.quadrante(c) == 0
	checar(dentro, "a cobrinha fica dentro da area do jogador")
	var v3 = pt.vermelhos[0]
	cb.tocar(cb.celulas_obstaculo(0)[0])
	checar(pt.vermelhos[0] == v3 + 1, "encostar na cobrinha tira pontos")
	checar(Jogos.Cobrinha.new(pt, 0).celulas_obstaculo(3).empty(), "quadrante desativado nao tem cobra")
	# GENIUS
	var me = Jogos.Genius.new(pt, 0)
	me.duracao = 20.0
	for k in 200:
		me.atualizar(0.02)
		if me.alvo_bom(0) >= 0:
			break
	var antes_p = pt.pontos[0]
	var tam = int(me.estado[0]["tam"])
	for k in tam:
		me.tocar(me.alvo_bom(0))
	checar(pt.pontos[0] > antes_p and int(me.estado[0]["tam"]) == tam + 1, "genius: repetir a sequencia certa aumenta a sequencia")
	for k in 200:
		me.atualizar(0.02)
		if me.alvo_bom(0) >= 0:
			break
	var certo = me.alvo_bom(0)
	var errado = me.zona[0][0] if me.zona[0][0] != certo else me.zona[0][1]
	var p2 = pt.pontos[0]
	me.tocar(errado)
	checar(pt.pontos[0] < p2, "genius: errar a ordem tira pontos")
	# BATATINHA FRITA
	var bf = Jogos.Batatinha.new(pt, 0)
	bf.duracao = 20.0
	for k in 400:
		bf.atualizar(0.02)
		if bf.parado():
			break
	checar(bf.parado(), "batatinha: a musica para (PAROU!)")
	var v4 = pt.vermelhos[1]
	bf.tocar(bf.zona[1][3])
	checar(pt.vermelhos[1] == v4 + 1, "batatinha: tocar quando parou tira pontos")
	for k in 300:
		bf.atualizar(0.02)
		if not bf.parado():
			break
	checar(not bf.parado(), "batatinha: a musica volta e pode pegar de novo")
	# DANCA DAS CADEIRAS
	var dc = Jogos.Cadeiras.new(pt, 0)
	dc.duracao = 20.0
	var v5 = pt.vermelhos[2]
	dc.tocar(dc.zona[2][0])
	checar(pt.vermelhos[2] == v5 + 1, "cadeiras: tocar com a musica tocando tira pontos")
	for k in 400:
		dc.atualizar(0.02)
		if not dc.musica:
			break
	var p0 = pt.pontos[0]
	dc.ms_acendeu = OS.get_ticks_msec() - int(200 / Engine.time_scale)   # reflexo de 0,2 s
	dc.tocar(dc.cadeira[0])
	var p1 = pt.pontos[1]
	dc.ms_acendeu = OS.get_ticks_msec() - int(700 / Engine.time_scale)   # reflexo de 0,7 s
	dc.tocar(dc.cadeira[1])
	checar(pt.pontos[0] - p0 > pt.pontos[1] - p1 and pt.pontos[1] > p1, "cadeiras: quem senta primeiro ganha mais (reflexo)")
	# LAVA
	var lv = Jogos.Lava.new(pt, 1)
	lv.duracao = 20.0
	lv.t = 3.0
	var lava_cel = -1
	for c in lv.zona[0]:
		if lv.lava(c):
			lava_cel = c
			break
	checar(lava_cel >= 0, "lava: a lava sobe pelas bordas")
	if lava_cel >= 0:
		var v6 = pt.vermelhos[0]
		lv.tocar(lava_cel)
		checar(pt.vermelhos[0] == v6 + 1, "lava: tocar na lava tira pontos")
	# METEOROS
	var mt = Jogos.Meteoros.new(pt, 1)
	mt.duracao = 20.0
	for k in 60:
		mt.atualizar(0.03)
	var est = mt.alvo_bom(0)
	var pm = pt.pontos[0]
	if est >= 0:
		mt.tocar(est)
	checar(est >= 0 and pt.pontos[0] > pm, "meteoros: pegar a estrela da pontos")
	# BATATA QUENTE
	var bq = Jogos.Batata.new(pt, 0)
	bq.duracao = 20.0
	var v7 = pt.vermelhos[0]
	for k in 200:
		bq.atualizar(0.02)
	checar(pt.vermelhos[0] > v7, "batata quente: se demorar, ela explode e tira pontos")
	var cel_b = bq.alvo_bom(1)
	var pb = pt.pontos[1]
	bq.tocar(cel_b)
	checar(pt.pontos[1] > pb and bq.alvo_bom(1) != cel_b, "batata quente: bater nela da pontos e ela pula")
	# PEGA-PEGA: o ponto vai para o dono da cor
	var pp = Jogos.PegaPega.new(pt, 0)
	pp.duracao = 20.0
	for k in 60:
		pp.atualizar(0.03)
	var luz_p2 = pp.alvo_bom(2)
	var antes2 = pt.pontos[2]
	pp.tocar(luz_p2)
	checar(luz_p2 >= 0 and pt.pontos[2] > antes2, "pega-pega: tocar a luz verde da ponto para o P3 (dono da cor)")
	# REDEMOINHO
	var rd = Jogos.Redemoinho.new(pt, 1)
	rd.duracao = 20.0
	var b0 = str(rd.celulas_obstaculo(0))
	for k in 20:
		rd.atualizar(0.05)
	checar(not rd.celulas_obstaculo(0).empty() and str(rd.celulas_obstaculo(0)) != b0, "redemoinho: os bracos giram")
	# SURPRESA: 3 jogos diferentes
	var sp = Jogos.Partida.new([0, 1], Jogos.indice_jogo("surpresa"), 20.0)
	checar(sp.sequencia.size() == 3 and sp.sequencia[0] != sp.sequencia[1] and sp.sequencia[1] != sp.sequencia[2]
		and sp.sequencia[0] != sp.sequencia[2] and not sp.sequencia.has("surpresa"), "surpresa: 3 jogos sorteados diferentes")
	# niveis cada vez mais rapidos
	var l0 = Jogos.Luzes.new(pt, 0, false, false)
	var l2 = Jogos.Luzes.new(pt, 2, true, true)
	l0.gerar(0)
	l2.gerar(0)
	checar(float(l2.luzes[0]["total"]) < float(l0.luzes[0]["total"]), "nivel 3 tem luzes mais rapidas que o nivel 1")
	# reta final: pontos em dobro
	var rf = Jogos.Partida.new([0], 0, 20.0)
	rf.reta_final = true
	rf.ganhar(0, 100, 0)
	checar(rf.pontos[0] == 200, "reta final: pontos em dobro")
	# desempate: mesmos pontos, ganha quem acertou mais
	var de = Jogos.Partida.new([0, 1], 0, 20.0)
	de.pontos = [500, 500, 0, 0]
	de.acertos = [9, 7, 0, 0]
	checar(de.lider() == 0 and de.melhor_que(0, 1), "empate nos pontos: desempata pelos acertos")


func _teste_tecla_9() -> void:
	print("=== tecla 9: configuracao ===")
	var ev = InputEventKey.new()
	ev.scancode = KEY_9
	ev.pressed = true
	m._unhandled_input(ev)
	checar(m.menu.aberto, "a tecla 9 abre a configuracao")
	m._unhandled_input(ev)
	checar(not m.menu.aberto, "a tecla 9 fecha a configuracao")


func _teste_letreiro() -> void:
	print("=== letreiro da mesa ===")
	var L = Main.Letreiro
	var faltando = []
	var textos = ["GRID BLAST", "TOQUE E JOGUE!", "INSIRA A FICHA", "JOGUE GRATIS!", "EMPATE!", "1250 PONTOS!"]
	for jg in Jogos.JOGOS:
		textos.append(jg["curto"])
		textos.append(jg["nome"])
	for txt in textos:
		var s = String(txt).to_upper()
		for i in s.length():
			var ch = L.SEM_ACENTO.get(s[i], s[i])
			if not L.FONTE.has(ch) and not ch in faltando:
				faltando.append(ch)
	checar(faltando.empty(), "a fonte da mesa tem todas as letras dos nomes " + str(faltando))
	var cols = L.colunas("GRID BLAST")
	var acesos = 0
	var meio = L.duracao(cols, 2, 12.0) * 0.5
	for c in N:
		if L.brilho(cols, c % LADO, c / LADO, meio, 12.0, 1, 2, 0) > 0.5:
			acesos += 1
	checar(acesos > 20, "GRID BLAST passa grande na mesa (%d ladrilhos acesos)" % acesos)
	var vazio = true
	for c in N:
		if L.brilho(cols, c % LADO, c / LADO, L.duracao(cols, 2, 12.0) + 0.5, 12.0, 1, 2, 0) > 0.0:
			vazio = false
	checar(vazio, "depois de passar, o letreiro sai da mesa")
	var b0 = L.brilho(cols, 3, 2, meio, 12.0, 1, 2, 0)
	var b2 = L.brilho(cols, 8, 9, meio, 12.0, 1, 2, 2)
	checar(b0 == b2, "virado para o lado de cima: a mesma letra girada 180 graus")
	var cf = m.config
	cf.modo = "livre"
	var ch_livre = m.chamada_vitrine()
	cf.modo = "evento"
	var ch_evento = m.chamada_vitrine()
	cf.modo = "ficha"
	cf.fichas = 0
	var ch_sem = m.chamada_vitrine()
	cf.fichas = 3
	var ch_com = m.chamada_vitrine()
	cf.modo = "livre"
	checar(ch_livre == "TOQUE E JOGUE!" and ch_evento == "JOGUE GRATIS!" and ch_sem == "INSIRA A FICHA"
		and ch_com == "TOQUE E JOGUE!", "a chamada da mesa segue o modo (livre/evento/ficha)")
	checar(m.orient_jogador(0) == 2 and m.orient_jogador(3) == 0, "o vencedor le o letreiro do lado dele")
	m._mudar(Main.ATRACAO)
	var vistos = {}
	for i in 1500:
		m.t += 0.05
		var cores = m._novo
		m._pintar_vitrine(cores)
		vistos[m._vit_seg["tipo"] + ":" + String(m._vit_seg.get("txt", ""))] = true
	var tem_nome = vistos.has("texto:GRID BLAST") and vistos.has("texto:TOQUE E JOGUE!")
	var tem_duplo = false
	for k in vistos:
		if String(k).begins_with("duplo:"):
			tem_duplo = true
	checar(tem_nome and tem_duplo, "vitrine da mesa: nome, chamada e jogos passando " + str(vistos.keys().size()))


func _teste_fichas() -> void:
	print("=== modo FICHA ===")
	var cf = m.config
	cf.modo = "ficha"
	cf.fichas_por_jogador = 1
	cf.fichas = 2
	m._mudar(Main.ENTRADA)
	m._entrar(0)
	m._entrar(1)
	m._entrar(2)
	checar(m.entrou == [true, true, false, false] and cf.fichas == 0, "2 fichas: entram 2 jogadores, o terceiro nao")
	cf.fichas = 5
	m._mudar(Main.ENTRADA)
	for p in 3:
		m._entrar(p)
	checar(cf.fichas == 2, "5 fichas e 3 jogadores: sobram 2 guardadas")
	cf.salvar()
	cf.carregar()
	checar(cf.fichas == 2, "as fichas guardadas continuam depois de recarregar")
	var boot = 4242
	var n1 = cf.atualizar_moedeiro(boot, 0)
	var n2 = cf.atualizar_moedeiro(boot, 3)
	var n3 = cf.atualizar_moedeiro(boot, 3)
	checar(n1 == 0 and n2 == 3 and n3 == 0 and cf.fichas == 5, "moedeiro: 3 fichas entram uma vez so")
	var n4 = cf.atualizar_moedeiro(9999, 1)
	checar(n4 == 1 and cf.fichas == 6, "mesa reiniciada: a ficha nova conta")
	cf.modo = "livre"
	m._mudar(Main.ATRACAO)


func _teste_cadastro() -> void:
	print("=== modo EVENTO ===")
	var cf = m.config
	cf.modo = "evento"
	var antes = cf.cadastros.size()
	m._mudar(Main.ENTRADA)
	m._entrar(1)
	checar(m.cadastro.aberto and m.cadastro.jogador == 1, "no modo evento o jogador abre o cadastro ao entrar")
	var cad = m.cadastro
	for s in ["A", "N", "A", "ESPAÇO", "L", "U", "Z", "PRÓXIMO", "2", "5", "PRÓXIMO"]:
		cad._digitar(s)
	checar(cad.campo == 2, "nome e idade aceitos")
	cad._digitar("1")
	cad._digitar("PRÓXIMO")
	checar(cad.campo == 2 and cad._erro != "", "telefone curto nao passa")
	for s in "1987654321":
		cad._digitar(s)
	cad._digitar("PRÓXIMO")
	for s in ["S", "A", "N", "T", "O", "S", "PRÓXIMO"]:
		cad._digitar(s)
	checar(not cad.aberto and cf.cadastros.size() == antes + 1, "cadastro salvo")
	var c: Dictionary = cf.cadastros.back()
	checar(c["nome"] == "Ana Luz" and c["idade"] == "25" and c["telefone"] == "11987654321" and c["cidade"] == "Santos",
		"dados certos: %s, %s, %s, %s" % [c["nome"], c["idade"], c["telefone"], c["cidade"]])
	checar(m.nomes[1] == "ANA", "o nome aparece no placar")
	checar(cf.csv().find("Ana Luz") > 0 and cf._pagina().find("Ana Luz") > 0, "planilha e pagina do celular tem o cadastro")
	# o mesmo telefone de novo: atualiza o lead, nao duplica
	var n_antes = cf.cadastros.size()
	var volta = cf.novo_cadastro("Ana Luz", "26", "(11) 98765-4321", "Santos")
	checar(cf.cadastros.size() == n_antes and volta.get("voltou", false) and int(cf.cadastros.back()["partidas"]) == 2,
		"mesmo telefone: o lead volta (sem duplicar) e conta 2 partidas")
	# pendrive: grava, confere e nao repete
	var guardados = cf.cadastros.duplicate(true)
	var pasta = OS.get_user_data_dir().plus_file("pendrive_de_teste")
	var dir = Directory.new()
	dir.make_dir_recursive(pasta)
	var arq = pasta.plus_file("GRID_BLAST/leads_gridblast.csv")
	if dir.file_exists(arq):
		dir.remove(arq)
	cf.pendrive_forcado = pasta
	cf.novo_cadastro("Bruno Reis", "30", "21999990000", "Rio")
	var r1: Dictionary = cf.descarregar_pendrive()
	checar(r1["ok"] and int(r1["novos"]) == cf.cadastros.size() and dir.file_exists(arq), "pendrive: %s" % r1["msg"])
	cf.novo_cadastro("Carla Dias", "19", "31988887777", "BH")
	var r2: Dictionary = cf.descarregar_pendrive()
	checar(r2["ok"] and int(r2["novos"]) == 1 and int(r2["ja_tinha"]) == cf.cadastros.size() - 1,
		"pendrive de novo: so o lead novo entra, os outros nao repetem (%s)" % r2["msg"])
	checar(int(r2["total"]) == cf.cadastros.size(), "pendrive: a planilha tem cada lead uma vez so (%d linhas)" % int(r2["total"]))
	cf.pendrive_forcado = pasta.plus_file("nao_existe_%d" % OS.get_ticks_usec())
	var r3: Dictionary = cf.descarregar_pendrive()
	checar(not r3["ok"], "sem pendrive gravavel: avisa e nao grava (%s)" % r3["msg"])
	cf.pendrive_forcado = ""
	cf.cadastros = guardados
	cf.cadastros.pop_back()
	cf.salvar_cadastros()
	cf.modo = "livre"
	m._mudar(Main.ATRACAO)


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
