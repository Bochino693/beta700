extends Node
## Autoteste da TOCA DO DINO (Godot 3.6): um robo joga duas partidas inteiras
## nas 5 tocas (3 atras, 2 na frente) e confere pontos, combo, espinhudo,
## recorde, modo FICHA, menu do operador e APRENDER BOTOES. Usa um arquivo de
## configuracao proprio (user://toca_do_dino_teste.cfg), nao mexe no real.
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
var espetou := false
var errou_de_proposito := false
var partida := 0
const PARTIDAS := 2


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
	Engine.time_scale = 1.0 if capturas != "" else 6.0
	m.cfg.tempo = 30
	print("=== autoteste TOCA DO DINO ===")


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


## aperta o botao do buraco i pelo mapa atual (tecla ou controle)
func botao(i: int) -> void:
	var cod: String = m._mapa[i][0]
	if cod.begins_with("k"):
		tecla(int(cod.substr(1, cod.length() - 1)))
	else:
		joy(int(cod.substr(1, cod.length() - 1)))


func proximo() -> void:
	passo += 1
	tp = 0.0


func _process(delta: float) -> void:
	tp += delta
	match passo:
		0:
			if tp > 2.1:
				foto("01_vitrine")
			if tp > 2.5:
				checar(m.estado == Main.VITRINE, "abre na vitrine")
				var bs: Array = m.buracos
				var ok_pos: bool = bs.size() == 5
				if ok_pos:
					ok_pos = bs[0].p3.z == bs[1].p3.z and bs[1].p3.z == bs[2].p3.z and bs[3].p3.z == bs[4].p3.z
					ok_pos = ok_pos and bs[0].p3.z < bs[3].p3.z
					ok_pos = ok_pos and bs[0].p3.x < bs[3].p3.x and bs[3].p3.x < bs[1].p3.x and bs[1].p3.x < bs[4].p3.x and bs[4].p3.x < bs[2].p3.x
				checar(ok_pos, "5 tocas: 3 atras e 2 na frente, encaixadas")
				checar(m._buraco_do_cod("k%d" % KEY_A) == 3 and m._buraco_do_cod("k%d" % KEY_S) == 4, "Q W E / A S de fabrica")
				checar(m._musica_pronta != null or not m._job.empty(), "musica sintetizada ou sendo sintetizada")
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
				botao(0)
				checar(m.estado == Main.CONTAGEM, "botao na vitrine comeca a contagem (%d buracos)" % m.buracos.size())
				proximo()
		3:
			if tp > 0.5:
				foto("04_contagem")
			if m.estado == Main.JOGO:
				proximo()
		4:
			_robo()
			if tp > 6.0:
				foto("05_jogo_%d" % (partida + 1))
			if m.reta_final:
				foto("06_reta_final")
			if m.estado == Main.FIM:
				proximo()
		5:
			if tp > 3.2:
				foto("07_fim_%d" % (partida + 1))
			if tp > 3.6:
				checar(m.pontos > 0, "fez pontos: %d" % m.pontos)
				checar(m.acertos > 0, "acertou dinos: %d" % m.acertos)
				checar(m.recordes.size() >= 1, "recorde gravado (%d na lista)" % m.recordes.size())
				checar(m.melhor_combo >= 2, "fez combo: %d" % m.melhor_combo)
				if partida == 0:
					checar(espetou == (m.espetadas > 0), "espinhudo conta como espetada")
					checar(m.erros > 0, "martelada no buraco vazio conta como erro")
				for k in m.recordes.size() - 1:
					checar(int(m.recordes[k].pontos) >= int(m.recordes[k + 1].pontos), "recordes em ordem")
				tecla(KEY_ESCAPE)
				checar(m.estado == Main.VITRINE, "Esc volta para a vitrine")
				partida += 1
				if partida < PARTIDAS:
					m.cfg.dificuldade = 2
					passo = 2
					tp = 0.0
				else:
					proximo()
		6:
			if tp > 1.0:
				foto("08_vitrine")
				m.cena_vit = 2
				m.t_cena = 1.0
				proximo()
		7:
			if tp > 0.6:
				foto("09_recordes")
			if tp > 1.0:
				m.cena_vit = 0
				# modo FICHA
				m.cfg.modo = "ficha"
				m.cfg.creditos = 0
				m.cfg.fichas_partida = 1
				botao(1)
				checar(m.estado == Main.VITRINE, "sem ficha nao comeca")
				proximo()
		8:
			if tp > 0.3:
				foto("10_insira_ficha")
			if tp > 0.7:
				tecla(KEY_F)
				checar(int(m.cfg.creditos) == 1, "tecla F poe uma ficha")
				botao(1)
				checar(m.estado == Main.CONTAGEM and int(m.cfg.creditos) == 0, "com ficha comeca e gasta a ficha")
				tecla(KEY_ESCAPE)
				# menu do operador
				tecla(KEY_F1)
				checar(m.menu_aberto, "F1 abre a configuracao")
				proximo()
		9:
			if tp > 0.4:
				foto("11_menu")
			if tp > 0.8:
				checar(not "buracos" in m.ITENS_MENU, "sem opcao de buracos: a maquina tem 5 tocas")
				var antes = int(m.cfg.tempo)
				m.menu_i = m.ITENS_MENU.find("tempo")
				tecla(KEY_RIGHT)
				checar(int(m.cfg.tempo) != antes, "menu troca o tempo (%d -> %d s)" % [antes, int(m.cfg.tempo)])
				m.cfg.tempo = 30
				m.menu_i = m.ITENS_MENU.find("aprender")
				tecla(KEY_ENTER)
				checar(m.estado == Main.APRENDER and not m.menu_aberto, "APRENDER BOTOES abre")
				proximo()
		10:
			if tp > 0.4:
				foto("12_aprender")
			if tp > 0.8:
				for k in 5:
					joy(10 - k)
				joy(10)
				checar(m.apr_codigos.size() == 5, "botao repetido nao e aceito duas vezes")
				tecla(KEY_P)
				checar(m.apr_ficha == "k%d" % KEY_P, "ficha aprendida")
				proximo()
		11:
			if tp > 0.5:
				foto("13_aprender_servico")
			if m.estado == Main.VITRINE and m.menu_aberto and tp > 1.0:
				checar(m.mapas.has(5) and m.mapas[5][0] == "j10" and m.mapas[5][4] == "j6", "mapa aprendido gravado")
				checar(m.cod_ficha == "k%d" % KEY_P and m.cod_servico == "", "ficha e servico gravados")
				tecla(KEY_ESCAPE)
				checar(not m.menu_aberto, "Esc fecha a configuracao")
				tecla(KEY_P)
				checar(int(m.cfg.creditos) == 1, "moedeiro aprendido poe ficha")
				tecla(KEY_Q)
				checar(m.estado == Main.VITRINE, "tecla de fabrica nao vale depois de aprender")
				joy(10)
				checar(m.estado == Main.CONTAGEM, "botao aprendido comeca o jogo")
				tecla(KEY_ESCAPE)
				# volta para os botoes de fabrica
				tecla(KEY_F1)
				m.menu_i = m.ITENS_MENU.find("botoes_fabrica")
				tecla(KEY_ENTER)
				checar(not m.mapas.has(5) and m._buraco_do_cod("k%d" % KEY_Q) == 0, "botoes de fabrica de volta")
				tecla(KEY_ESCAPE)
				proximo()
		12:
			print("\n%s (%d falhas)" % ["TODOS OS TESTES PASSARAM" if falhas == 0 else "TESTES FALHARAM", falhas])
			var d := Directory.new()
			d.remove(m.arq_cfg)
			get_tree().quit(1 if falhas else 0)
			proximo()


## robo: bate nos dinos depois de um tempinho de reacao; uma vez no
## espinhudo e uma vez num buraco vazio, de proposito
func _robo() -> void:
	for i in m.buracos.size():
		var b: Dictionary = m.buracos[i].b
		if b.empty():
			continue
		if not m._acertavel(b) or b.fase == "bateu":
			continue
		var idade: float = m.t - float(b.t_nasceu)
		if b.tipo == Main.ESPINHO:
			if not espetou and partida == 0 and idade > 0.3:
				espetou = true
				botao(i)
			continue
		if idade > 0.28 and randf() < 0.5:
			botao(i)
	if not errou_de_proposito and tp > 3.0:
		for i in m.buracos.size():
			if m.buracos[i].b.empty():
				errou_de_proposito = true
				botao(i)
				break
