extends Node
## Autoteste da CORRIDA DE SACO 3D (Godot 3.6): um robo corre partidas
## inteiras e confere o pulo perfeito (no chao e um pouquinho antes de cair),
## o tropeco por afobacao, a troca de faixa, o fardo de feno (derruba), a poca
## de lama (atola), os milhos, a chegada, o podio, os recordes por distancia,
## a corrida sem desvios, o modo FICHA, a desistencia por inatividade, o menu
## do operador e o APRENDER BOTOES. Usa um arquivo de configuracao proprio
## (user://corrida_de_saco_teste.cfg), nao mexe no real.
##
##   godot --path . --autoteste                    (use o Godot headless, sem janela)
##   godot --path . --autoteste --capturas=/pasta  (salva um PNG de cada tela)

const Main = preload("res://main.gd")

var m
var falhas := 0
var capturas := ""
var passo := 0
var tp := 0.0
var fotos := {}
var corrida_n := 0          # 0: robo perfeito, desviando (tropeco, feno e lama de proposito); 1: sem desvios, so pulo bom
var tempo_1 := 0.0
var tempo_2 := 0.0
var t_tapete := 0.0
var afobou := false
var viu_caido := false
var viu_guardado := false
var viu_lama := false
var viu_feno := false
var pos_lama := -1          # obstaculos postos de proposito na frente do robo
var pos_feno := -1
var trocas := 0


func _ready() -> void:
	m = get_parent()
	for a in OS.get_cmdline_args():
		if a.begins_with("--icone="):
			# so gera o icone (ferramentas/gerar_icone.gd) e sai
			set_process(false)
			add_child(load("res://ferramentas/gerar_icone.gd").new())
			return
		if a == "--medir":
			# so mede o peso do jogo (ferramentas/medir.gd) e sai
			set_process(false)
			add_child(load("res://ferramentas/medir.gd").new())
			return
	for a in OS.get_cmdline_args():
		if a.begins_with("--capturas="):
			capturas = a.substr(11, a.length() - 11)
	# quadros de 50 ms no maximo: o pulo dura 0,4 s
	Engine.time_scale = 1.0 if capturas != "" else 3.0
	m.cfg.distancia = 40
	m.cfg.dificuldade = 1
	m.cfg.desvios = true
	print("=== autoteste CORRIDA DE SACO 3D ===")


func checar(cond: bool, msg: String) -> void:
	if cond:
		print("   ok: ", msg)
	else:
		print("   ** FALHA: ", msg)
		falhas += 1


func foto(nome: String) -> void:
	if capturas == "" or fotos.has(nome):
		return
	fotos[nome] = true
	yield(VisualServer, "frame_post_draw")
	var img: Image = get_viewport().get_texture().get_data()
	img.flip_y()
	img.save_png(capturas.plus_file(nome + ".png"))
	print("   foto: ", nome)


func tecla(sc: int) -> void:
	var e := InputEventKey.new()
	e.scancode = sc
	e.pressed = true
	m._input(e)


func joy(b: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	m._input(e)


func eixo(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	m._input(e)


func proximo() -> void:
	passo += 1
	tp = 0.0


func _process(delta: float) -> void:
	tp += delta
	match passo:
		0:
			if tp > 2.6:
				foto("01_vitrine")
			if tp > 3.0:
				checar(m.estado == Main.VITRINE, "abre na vitrine")
				checar(m._musica_pronta != null or not m._job.empty(), "musica sintetizada ou sendo sintetizada")
				checar(m.bonecos.size() == 5 and m.camera.current, "5 bonecos 3D montados e a camera ligada")
				var andou := false
				for c in m.corr:
					if float(c.d) > 0.5:
						andou = true
				checar(andou, "os corredores da demonstracao pulam sozinhos")
				checar(not m.obst.empty(), "a pista da demonstracao tem feno, lama e milho")
				m.cena_vit = 1
				m.t_cena = 1.0
				proximo()
		1:
			if tp > 0.6:
				foto("02_como_jogar")
			if tp > 1.0:
				m.cena_vit = 2
				m.t_cena = 1.0
				proximo()
		2:
			if tp > 0.6:
				foto("03_recordes_vazio")
			if tp > 1.0:
				m.cena_vit = 0
				m.t_cena = 0.0
				tecla(KEY_SPACE)
				checar(m.estado == Main.CONTAGEM, "Espaco na vitrine comeca a contagem")
				checar(float(m.corr[3].d) == 0.0 and not m.corr[3].bot and int(m.corr[3].faixa) == Main.FAIXA_JOGADOR, "o jogador comeca na largada, na faixa dele")
				var fenos := 0
				var milhos := 0
				var linhas := {}
				for o in m.obst:
					if o.tipo == "feno":
						fenos += 1
						var k := str(stepify(float(o.d), 0.01))
						linhas[k] = int(linhas.get(k, 0)) + 1
					elif o.tipo == "milho":
						milhos += 1
				var fechada := false
				for k in linhas:
					if int(linhas[k]) >= Main.FAIXAS:
						fechada = true
				checar(fenos > 0 and milhos > 0, "corrida com %d fenos e %d milhos" % [fenos, milhos])
				checar(not fechada, "nenhuma fileira de feno fecha todas as faixas")
				afobou = false
				proximo()
		3:
			if tp > 0.8:
				foto("04_contagem_rosto")
			if tp > 2.4:
				foto("04b_contagem_giro")
			if m.estado == Main.CORRIDA:
				proximo()
		4:
			if tp > 150.0:
				checar(false, "a corrida travou (passou de 150 s)")
				get_tree().quit(1)
				return
			_robo()
			if tp > 3.0:
				foto("05_corrida_%d" % corrida_n)
			if float(m.corr[3].d) > m.dist * 0.5:
				foto("05b_meio_%d" % corrida_n)
			var c: Dictionary = m.corr[3]
			if c.fase == "caido":
				viu_caido = true
				if c.motivo == "feno":
					viu_feno = true
					foto("06c_feno")
				else:
					foto("06_tropecou")
			if c.fase == "lama":
				viu_lama = true
				foto("06b_atolou")
			if float(c.d) > m.dist - 4.0:
				foto("07_perto_da_chegada")
			if m.estado == Main.CHEGADA:
				proximo()
		5:
			if tp > 0.6:
				foto("08_chegada_%d" % corrida_n)
			if m.estado == Main.FIM:
				proximo()
		6:
			if tp > 3.2:
				foto("09_fim_%d" % corrida_n)
			if tp > 3.6:
				var c: Dictionary = m.corr[3]
				checar(m.tempo_final > 1.0, "tempo da corrida: %.2f s" % m.tempo_final)
				checar(m.chegaram.find(3) >= 0 and m.posicao == int(c.lugar), "chegou em %dº" % m.posicao)
				checar(m.podio.visible and m.podio_ordem.size() == 4 and int(m.podio_ordem[0]) == int(m.chegaram[0]), "podio com o primeiro que chegou no alto")
				checar(m.lista_recordes().size() == corrida_n + 1, "recorde gravado (%d na lista dos 40 m)" % m.lista_recordes().size())
				var l: Array = m.lista_recordes()
				for k in l.size() - 1:
					checar(float(l[k].tempo) <= float(l[k + 1].tempo), "recordes do mais rapido para o mais lento")
				if corrida_n == 0:
					tempo_1 = m.tempo_final
					checar(m.posicao == 1, "robo perfeito ganha a corrida")
					checar(m.novo_recorde, "primeira corrida e NOVO RECORDE")
					checar(trocas > 0, "trocou de faixa com as setas (%d vezes)" % trocas)
					checar(int(c.fenos) == 1 and viu_feno, "bateu no feno posto na frente (fenos: %d)" % int(c.fenos))
					checar(int(c.lamas) == 1 and viu_lama, "atolou na lama posta na frente (lamas: %d)" % int(c.lamas))
					checar(int(c.tropecos) == 2 and viu_caido, "4 apertos no ar derrubam, e o feno tambem (tropecos: %d)" % int(c.tropecos))
					checar(m.milhos > 0, "pegou milhos: %d de %d" % [m.milhos, m.milhos_total])
					checar(int(c.perfeitos) >= int(c.pulos) - 6, "pulos perfeitos: %d de %d" % [int(c.perfeitos), int(c.pulos)])
					checar(viu_guardado, "apertar um pouquinho antes de cair tambem vale perfeito")
				elif corrida_n == 1:
					checar(int(c.perfeitos) == 0, "apertando atrasado nao tem pulo perfeito")
					checar(int(c.faixa) == Main.FAIXA_JOGADOR, "sem desvios as setas nao trocam de faixa")
					checar(m.tempo_final > tempo_1, "so pulo bom e mais lento (%.1f s > %.1f s)" % [m.tempo_final, tempo_1])
					checar(not m.novo_recorde and m.pos_recorde == 1, "segundo tempo entra em 2º nos recordes")
					tempo_2 = m.tempo_final
				else:
					checar(int(c.tropecos) == 0, "PULO DE VERDADE: pular rapido demais nunca derruba")
					checar(int(c.perfeitos) >= int(c.pulos) - 2, "PULO DE VERDADE: emendando os pulos e perfeito (%d de %d)" % [int(c.perfeitos), int(c.pulos)])
					checar(m.tempo_final < tempo_2, "PULO DE VERDADE: pular sem parar e mais rapido (%.1f s < %.1f s)" % [m.tempo_final, tempo_2])
				corrida_n += 1
				if corrida_n < 3:
					m.cfg.desvios = false
					m.cfg.pulo = "tapete" if corrida_n == 2 else "botao"
					tecla(KEY_SPACE)
					checar(m.estado == Main.CONTAGEM, "botao no fim comeca outra corrida")
					checar(m.obst.empty(), "DESVIOS DESLIGADOS: pista sem obstaculos")
					passo = 3
					tp = 0.0
				else:
					m.cfg.pulo = "botao"
					m.cfg.desvios = true
					tecla(KEY_ESCAPE)
					checar(m.estado == Main.VITRINE, "Esc volta para a vitrine")
					m.cena_vit = 2
					m.t_cena = 1.0
					proximo()
		7:
			if tp > 0.6:
				foto("10_recordes")
			if tp > 1.0:
				m.cena_vit = 0
				# modo FICHA
				m.cfg.modo = "ficha"
				m.cfg.creditos = 0
				m.cfg.fichas_partida = 1
				tecla(KEY_SPACE)
				checar(m.estado == Main.VITRINE, "sem ficha nao comeca")
				proximo()
		8:
			if tp > 0.3:
				foto("11_insira_ficha")
			if tp > 0.7:
				tecla(KEY_F)
				checar(int(m.cfg.creditos) == 1, "tecla F poe uma ficha")
				joy(0)
				checar(m.estado == Main.CONTAGEM and int(m.cfg.creditos) == 0, "com ficha comeca e gasta a ficha")
				proximo()
		9:
			if m.estado == Main.CORRIDA and tp > 0.2:
				# ninguem aperta: depois de um tempo parado a corrida desiste sozinha
				m._t_ultimo_aperto = m.t - (Main.INATIVO_AVISO + 0.5)
				proximo()
		10:
			if tp > 0.3:
				foto("12_parado")
			if tp > 0.5:
				m._t_ultimo_aperto = m.t - (Main.INATIVO_DESISTE + 1.0)
			if tp > 0.7:
				checar(m.estado == Main.VITRINE, "parado demais volta para a vitrine")
				m.cfg.modo = "livre"
				tecla(KEY_F1)
				checar(m.menu_aberto, "F1 abre a configuracao")
				proximo()
		11:
			if tp > 0.4:
				foto("13_menu")
			if tp > 0.8:
				m.menu_i = m.ITENS_MENU.find("distancia")
				tecla(KEY_RIGHT)
				checar(int(m.cfg.distancia) == 60, "menu troca a distancia (40 -> %d m)" % int(m.cfg.distancia))
				checar(m.lista_recordes().empty(), "cada distancia tem os seus recordes")
				tecla(KEY_LEFT)
				m.menu_i = m.ITENS_MENU.find("desvios")
				tecla(KEY_RIGHT)
				checar(not m.cfg.desvios, "menu desliga os desvios")
				tecla(KEY_ENTER)
				checar(m.cfg.desvios, "e liga de novo")
				m.menu_i = m.ITENS_MENU.find("aprender")
				tecla(KEY_ENTER)
				checar(m.estado == Main.APRENDER and not m.menu_aberto, "APRENDER BOTOES abre")
				proximo()
		12:
			if tp > 0.4:
				foto("14_aprender")
			if tp > 0.8:
				joy(7)
				joy(7)
				checar(m.apr_pulo.size() == 1 and m.apr_passo == 1, "botao repetido nao e aceito duas vezes")
				joy(8)
				checar(m.apr_pulo.size() == 2 and m.apr_passo == 2, "segundo botao de pular aprendido")
				proximo()
		13:
			if tp > 0.4:
				foto("15_aprender_esquerda")
			if tp > 0.8:
				eixo(0, -1.0)
				checar(m.apr_esq == "a0-", "manche para a esquerda aprendido")
				eixo(0, 0.0)
				joy(15)
				checar(m.apr_dir == "j15", "botao da direita aprendido")
				tecla(KEY_P)
				checar(m.apr_ficha == "k%d" % KEY_P, "ficha aprendida")
				proximo()
		14:
			if tp > 0.5:
				foto("16_aprender_servico")
			if m.estado == Main.VITRINE and m.menu_aberto and tp > 1.0:
				checar(m.cods_pulo == ["j7", "j8"], "botoes de pular gravados")
				checar(m.cod_esq == "a0-" and m.cod_dir == "j15", "esquerda e direita gravados")
				checar(m.cod_ficha == "k%d" % KEY_P and m.cod_servico == "", "ficha gravada e servico pulado")
				checar(m._lado("k%d" % KEY_LEFT) == 0 and m._lado("a0-") == -1 and m._lado("j15") == 1, "setas de fabrica param de valer, as aprendidas valem")
				tecla(KEY_ESCAPE)
				checar(not m.menu_aberto, "Esc fecha a configuracao")
				tecla(KEY_P)
				checar(int(m.cfg.creditos) == 1, "moedeiro aprendido poe ficha")
				tecla(KEY_SPACE)
				joy(3)
				checar(m.estado == Main.VITRINE, "tecla e botao de fabrica nao valem depois de aprender")
				joy(8)
				checar(m.estado == Main.CONTAGEM, "segundo botao aprendido comeca a corrida")
				tecla(KEY_ESCAPE)
				tecla(KEY_F1)
				m.menu_i = m.ITENS_MENU.find("botoes_fabrica")
				tecla(KEY_ENTER)
				checar(m.cods_pulo.empty() and m._e_pulo("k%d" % KEY_SPACE) and m._lado("k%d" % KEY_LEFT) == -1, "botoes de fabrica de volta")
				tecla(KEY_ESCAPE)
				proximo()
		15:
			print("\n%s (%d falhas)" % ["TODOS OS TESTES PASSARAM" if falhas == 0 else "TESTES FALHARAM", falhas])
			var d := Directory.new()
			d.remove(m.arq_cfg)
			get_tree().quit(1 if falhas else 0)
			proximo()


## robo: na 1a corrida aperta quando o saco toca o chao (ou um pouquinho antes
## de cair), desvia dos fenos e da lama, vai atras dos milhos, se afoba uma vez
## e cai de proposito num feno e numa lama postos na frente dele; na 2a corrida
## (sem desvios) aperta sempre atrasado e tenta trocar de faixa
func _robo() -> void:
	var c: Dictionary = m.corr[3]
	if corrida_n == 2:
		# PULO DE VERDADE: o "Arduino" manda um pulo a cada 0,27 s, mais rapido
		# que o boneco (0,4 s no ar), sem olhar a tela
		if m.t - t_tapete >= 0.27:
			t_tapete = m.t
			tecla(KEY_SPACE)
		return
	if corrida_n == 1:
		if c.fase == "chao" and float(c.tf) > 0.3:
			tecla(KEY_SPACE)
			tecla(KEY_LEFT)
		return
	# obstaculos de proposito
	if c.fase == "chao" and int(c.pulos) == 4 and pos_lama < 0:
		pos_lama = m.obst.size()
		m._novo_obst("lama", float(c.d) + 0.95, int(c.faixa))
	if c.fase == "chao" and int(c.pulos) >= 16 and pos_feno < 0 and _livre_feno(c):
		pos_feno = m.obst.size()
		m._novo_obst("feno", float(c.d) + 1.6, int(c.faixa))
	# desvia (menos do que foi posto de proposito)
	if c.fase != "caido" and c.fase != "lama" and abs(float(c.x) - m._x_faixa(int(c.faixa))) < 0.05:
		var i: int = m._perigo(int(c.faixa), float(c.d), 3.6)
		var de_proposito: bool = (i == pos_lama and not viu_lama) or (i == pos_feno and not viu_feno)
		if i >= 0 and not de_proposito:
			# vai para a faixa com o caminho mais livre (perto e com milho conta ponto)
			var melhor := -1
			var nota_melhor := -99.0
			for f in Main.FAIXAS:
				if f == int(c.faixa):
					continue
				var j: int = m._perigo(f, float(c.d) - 0.6, 4.2)
				var livre: float = 9.0 if j < 0 else float(m.obst[j].d) - float(c.d)
				var nota: float = livre - abs(f - int(c.faixa)) * 0.6 + (0.4 if _tem_milho(f, float(c.d)) else 0.0)
				if nota > nota_melhor:
					nota_melhor = nota
					melhor = f
			if melhor >= 0 and nota_melhor > 1.0:
				tecla(KEY_LEFT if melhor < int(c.faixa) else KEY_RIGHT)
				trocas += 1
		elif i < 0:
			for f in [int(c.faixa) - 1, int(c.faixa) + 1]:
				if f >= 0 and f < Main.FAIXAS and _tem_milho(f, float(c.d)) and not _tem_milho(int(c.faixa), float(c.d)) \
						and m._perigo(f, float(c.d) - 0.6, 4.2) < 0:
					tecla(KEY_LEFT if f < int(c.faixa) else KEY_RIGHT)
					trocas += 1
					break
	if c.fase == "chao":
		tecla(KEY_SPACE)
	elif c.fase == "ar":
		var falta: float = Main.PULO_DUR - float(c.tf)
		if not afobou and int(c.pulos) == 8 and float(c.tf) < 0.2:
			afobou = true
			for k in 4:
				tecla(KEY_UP)
		elif int(c.pulos) % 2 == 1 and falta <= Main.ANTES_DO_CHAO * 0.8 and not c.guardado:
			tecla(KEY_ENTER)
			if c.guardado:
				viu_guardado = true


func _tem_milho(f: int, d: float) -> bool:
	for o in m.obst:
		if o.tipo == "milho" and not o.pego and int(o.faixa) == f and float(o.d) > d and float(o.d) < d + 3.0:
			return true
	return false


## o feno de proposito so vai onde nao ha outro obstaculo perto
func _livre_feno(c: Dictionary) -> bool:
	return m._perigo(int(c.faixa), float(c.d), 4.0) < 0 and float(c.d) < m.dist - 6.0
