extends Node2D
## ============================================================================
##  TOCA DO DINO - Lazer & Sport (Godot 3.6, GLES2: roda na TV Box e no PC)
## ============================================================================
##  Os dinossaurinhos saem das tocas e a crianca martela! Cada BOTAO ARCADE
##  fica no lugar da sua toca na tela: dino subiu, bata no botao dele.
##
##    FILHOTE (rex, triceratops, estegossauro) . +100 (mais rapido, mais pontos)
##    DINO DE OURO ............................. +300, aparece pouco e some rapido
##    CASCA DE OVO (ainda com a casca) ......... precisa de 2 marteladas
##    ESPINHOSSAURO ............................ NAO bata: espeta e tira 100 pontos
##
##  Acertos seguidos fazem COMBO (x2, x3, x4). Ultimos 10 s: RETA FINAL,
##  pontos em dobro. 1 crianca por vez; os 5 melhores ficam no recorde.
##
##  O JOGO E 3D, VISTO DO ALTO: tocas num terreiro de terra no meio da selva
##  (palmeiras, araucarias, samambaias, moitas, lagoa com taboas,
##  brontossauro passeando, pterodatilos voando, ninhos com ovos, ossos e
##  pegadas), em cores vivas. Os dinos sao FILHOTES GORDINHOS 3D, LISOS (sem
##  facetas, brilho de brinquedo de vinil e contorno de desenho animado):
##  cabecao redondo, bochechas fofas e rosadas, olhos enormes com brilho,
##  sorrisinho, barrigao claro e bracinhos com a mao na barriga. Nada de
##  dente pontudo nem garra: ate os espinhos sao de borracha. Mexem cabeca,
##  queixo (a boca abre e mostra a linguinha), olhos, sobrancelhas e bracos.
##  O MARTELO DAS CAVERNAS (pedra amarrada num cabo de osso) e 3D: desce,
##  achata o dino, da galo, olho em X, estrelinhas, poeira e tremor; a casca
##  de ovo sai voando.
##
##  SEM PIXEL QUEBRADO: antisserrilhado (FXAA) em todos os niveis, sombras
##  lisas e redondas no chao (nada de sombra serrilhada), chao sem cacos.
##  QUALIDADE DA IMAGEM (menu): TV BOX LEVE, TV BOX (luz simples, menos
##  mato, dinos com um pouco menos de poligonos) e PC (imagem maior reduzida,
##  luz por pixel e mais mato). AUTOMATICA: TV BOX no Android, PC no Windows; se os
##  quadros nao passarem de ~38 por segundo ela desce um nivel e grava.
##  Para testar no PC: --qualidade=leve, tvbox ou pc.
##
##  Este script e o jogo inteiro: monta o 3D, desenha o placar e sintetiza os
##  sons sozinho (sem modelos, sem imagens, sem audios, sem outras cenas).
##  Basta um Node2D com este script. As fontes ficam em res://fontes (se
##  faltarem, usa a padrao).
##
##  BOTOES: o encoder USB pode aparecer como TECLADO ou como CONTROLE; os
##  dois funcionam. Na configuracao, APRENDER BOTOES grava qual botao e de
##  qual buraco, a entrada do moedeiro e o botao de servico.
##  A MAQUINA TEM 5 TOCAS: 3 atras e 2 na frente. Ordem de leitura:
##        1   2   3
##          4   5
##    sem aprender: controle = botoes 1 a 5 nessa ordem;
##                  teclado  = Q W E / A S, 1 a 5 e o numerico 7 8 9 / 4 6.
##  ARDUINO: o programa de arduino/toca_do_dino_arduino le as tocas (botao ou
##  piezo). No NANO ele aperta os botoes do encoder USB (use APRENDER BOTOES);
##  no Leonardo / Pro Micro ele vira teclado e manda Q W E A S, um por toca,
##  na ordem de leitura: funciona sem aprender.
##  CONFIGURACAO: tecla 9 do controle remoto, F1 ou M (ou o botao de servico).
##  FICHA: tecla F ou a entrada do moedeiro.  Esc: volta para a vitrine.
##  F11 ou Alt+Enter: tela cheia / janela (PC).
## ============================================================================

const VERSAO := "2.2"
const W := 1920.0
const H := 1080.0
const MIX := 22050          # taxa dos sons sintetizados
const AA := true            # bordas suaves nos desenhos

enum {VITRINE, CONTAGEM, JOGO, FIM, APRENDER}
enum {NORMAL, OURO, CAPACETE, ESPINHO}

const N_TOCAS := 5           # 3 tocas atras e 2 na frente
## qualidade da imagem: o cenario, as tocas e os dinos sao pintados numa
## imagem so quando mudam (leve para a TV Box); no PC essa imagem e pintada
## no dobro do tamanho e reduzida (bordas lisas)
const QUALIDADES := ["auto", "leve", "tvbox", "pc"]
const NOMES_QUALIDADE := {"auto": "AUTOMÁTICA", "leve": "TV BOX LEVE", "tvbox": "TV BOX", "pc": "PC"}
## escala: tamanho da imagem 3D (1.5 = maior e reduzida, bordas lisas)
## mato: quantas plantas; luz_pixel: luz por ponto (PC) ou por vertice (TV Box)
const PERFIS := {
	"leve": {"escala": 0.75, "fxaa": true, "luz_pixel": false, "mato": 0.5, "det": 0.6},
	"tvbox": {"escala": 1.0, "fxaa": true, "luz_pixel": false, "mato": 0.8, "det": 0.8},
	"pc": {"escala": 1.5, "fxaa": true, "luz_pixel": true, "mato": 1.25, "det": 1.0},
}
const ANG_CAMERA := 54.0     # graus da camera olhando para baixo (vista do alto)
const OPCOES_TEMPO := [30, 45, 60, 90]
const NOMES_DIF := ["FÁCIL", "MÉDIO", "DIFÍCIL"]
const VEL_DIF := [0.8, 1.0, 1.25]
const CONTA := 3.0          # 3, 2, 1
const RETA_FINAL := 10.0    # ultimos segundos: pontos em dobro
const TEMPO_FIM := 14.0     # segundos na tela de resultado
const T_SOBE := 0.15
const T_DESCE := 0.14
const ESPERA_APRENDER := 8.0

## teclas padrao, na ordem de leitura das tocas (as 3 de tras da esquerda
## para a direita, depois as 2 da frente)
const TECLAS := [
	[KEY_Q, KEY_W, KEY_E, KEY_A, KEY_S],
	[KEY_1, KEY_2, KEY_3, KEY_4, KEY_5],
	[KEY_KP_7, KEY_KP_8, KEY_KP_9, KEY_KP_4, KEY_KP_6],
]

# ---- cores -------------------------------------------------------------------
const C_TINTA := Color("#2B1B2E")       # contorno de desenho animado
const C_CREME := Color("#FFF6E0")
const C_BRANCO := Color("#FFFFFF")
const C_AMARELO := Color("#FFD23F")
const C_LARANJA := Color("#FF8A1F")
const C_VERMELHO := Color("#F2384A")
const C_VERDE := Color("#3BD16F")
const C_AZUL := Color("#3FA7FF")
const C_ROXO := Color("#B07CFF")
const C_CEU_ALTO := Color("#4DB8FF")
const C_CEU_BAIXO := Color("#C9F0FF")
const C_GRAMA_LONGE := Color("#7ACB4E")
const C_GRAMA_PERTO := Color("#47A52F")
## dinos: [corpo, barriga, pintas, enfeite] - rex, triceratops, estegossauro, espinhudo
const CORES_DINO := [
	[Color("#45D65A"), Color("#F0FFB8"), Color("#25AE48"), Color("#FF8A1F")],
	[Color("#FF9426"), Color("#FFE9BC"), Color("#F06A12"), Color("#FFD21F")],
	[Color("#33B8FF"), Color("#DDF5FF"), Color("#1594E8"), Color("#FF5FB0")],
	[Color("#9B62F0"), Color("#EFE2FF"), Color("#7340D6"), Color("#FFF0C2")],
]
const C_TERRA := Color("#A8693A")
const C_TERRA_CLARA := Color("#CF9157")
const C_TERRA_ESCURA := Color("#6E3F1E")
const C_BURACO := Color("#2A1609")
const CORES_LETRAS := [Color("#FFD23F"), Color("#FF8A1F"), Color("#FF5C7A"), Color("#3BD16F"), Color("#3FA7FF"), Color("#B07CFF")]

const ARQ_FONTES := {
	"titulo": "res://fontes/Unbounded-Black.ttf",
	"forte": "res://fontes/Sora-ExtraBold.ttf",
	"texto": "res://fontes/Sora-SemiBold.ttf",
}

const ITENS_MENU := ["modo", "fichas_partida", "creditos", "tempo", "dificuldade", "qualidade",
	"vol_musica", "vol_efeitos", "aprender", "botoes_fabrica", "zerar", "sair"]
const ROTULOS_MENU := {"modo": "MODO", "fichas_partida": "FICHAS POR PARTIDA", "creditos": "FICHAS GUARDADAS",
	"tempo": "TEMPO DE JOGO", "dificuldade": "DIFICULDADE", "qualidade": "QUALIDADE DA IMAGEM",
	"vol_musica": "VOLUME DA MÚSICA", "vol_efeitos": "VOLUME DOS EFEITOS", "aprender": "APRENDER BOTÕES",
	"botoes_fabrica": "BOTÕES DE FÁBRICA", "zerar": "ZERAR RECORDES", "sair": "SALVAR E SAIR"}

# ---- configuracao (salva em user://) ----------------------------------------------
var arq_cfg := "user://toca_do_dino.cfg"
var cfg := {
	"modo": "livre",          # "livre" ou "ficha"
	"fichas_partida": 1,
	"creditos": 0,            # fichas que ja entraram e ainda nao foram usadas
	"tempo": 45,
	"dificuldade": 1,
	"qualidade": "auto",      # auto, leve, tvbox, pc
	"auto_leve": false,       # a AUTOMATICA mediu e desceu um nivel
	"vol_musica": 6,
	"vol_efeitos": 8,
}
var mapas := {}             # buracos (int) -> [codigo do botao de cada buraco]
var cod_ficha := ""
var cod_servico := ""
var recordes := []          # [{"pontos": int, "data": "dd/mm"}], do maior para o menor
var _mapa := []             # para cada buraco, os codigos que batem nele
var _eixos := {}

# ---- estado -----------------------------------------------------------------------
var estado := VITRINE
var t := 0.0
var t_estado := 0.0
var buracos := []           # {"c", "rx", "ry", "b": bicho ou {}, "no": [tras, bicho, frente], "t_saiu"}
var _ultimo_buraco := -1

# partida
var pontos := 0
var pontos_vis := 0.0
var acertos := 0
var erros := 0
var escapes := 0
var espetadas := 0
var combo := 0
var melhor_combo := 0
var tempo_total := 45.0
var tempo_rest := 45.0
var prox_bicho := 0.0
var reta_final := false
var novo_recorde := false
var pos_recorde := -1
var estrelas := 0
var _ultimo_tique := -1
var _t_fim_jogo := -1.0

# vitrine
var demo_prox := 0.0
var cena_vit := 0
var t_cena := 0.0
var _t_sem_ficha := -9.0
var _t_ficha := -9.0

# efeitos
var marteladas := []
var _atraso := 0.0                 # efeitos de tela esperando o martelo encostar        # {"i", "t0", "alvo", "u"}
var fx := []                # {"tipo", "pos", "t0", "dur", "txt", "cor", "u", "rot"}
var part := []              # {"pos", "vel", "vida", "dur", "tam", "cor", "g", "forma", "rot", "vr"}
var avisos := []            # textos grandes no meio da tela {"txt", "cor", "t0", "dur"}
var tremor := 0.0
var confete := []

# menu do operador
var menu_aberto := false
var menu_i := 0
var menu_confirma := ""
var menu_msg := ""
var _t_menu_msg := -9.0

# aprender botoes
var apr_passo := 0          # 0..n-1 buracos, n = ficha, n+1 = servico
var apr_codigos := []
var apr_ficha := ""
var apr_servico := ""
var apr_t := 0.0
var apr_msg := ""
var _t_apr_msg := -9.0
var _apr_fim := -1.0

# 3D
var perfil := {}
var vp3d: Viewport = null       # no PC a imagem 3D e maior e reduzida
var tela3d: TextureRect = null
var camera: Camera
var cam_base := Transform()
var luz: DirectionalLight
var cena3d: Spatial
var no_campo: Spatial = null    # chao, tocas e dinos (muda com o numero de tocas)
var mat_toon: ShaderMaterial
var mat_contorno: ShaderMaterial
var mat_liso: ShaderMaterial
var mat_cena: SpatialMaterial
var mat_sombra: SpatialMaterial
var mat_planta: ShaderMaterial
var mat_escuro: SpatialMaterial
var mat_brilho: SpatialMaterial
var mat_agua: ShaderMaterial
var malhas_dino := []           # por visual: corpo, cabeca, queixo, sobrancelha, bracos
var pecas := {}                 # olhos, galo, estrela, capacete, coroa...
var malha_mini := {}
var bronto := {}
var pteros := []
var martelos := []
var ondas := []
var _onda_prox := 0
var retratos := []              # os 4 dinos do COMO JOGAR (cada um no seu mundo)

# 2D por cima do 3D
var c_efeitos: Node2D
var c_hud: Node2D
var c_tela: Node2D

# fontes
var _dados_fonte := {}
var _fontes := {}
var _fonte_padrao: Font
var _caixa := StyleBoxFlat.new()

# som
var _sons := {}
var _canais := []
var _t_canal := []
var _musica: AudioStreamPlayer
var _musica_pronta: AudioStreamSample = null
var _musica_tom := 1.0
var _musica_alvo := -80.0
var _job := {}              # musica sendo sintetizada aos poucos

# autoteste
var autoteste := false


# =============================================================================
#  INICIO
# =============================================================================

func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_args():
		if a == "--autoteste":
			autoteste = true
	if autoteste:
		arq_cfg = "user://toca_do_dino_teste.cfg"
		var d = Directory.new()
		if d.file_exists(arq_cfg):
			d.remove(arq_cfg)
	_carregar_fontes()
	_carregar_cfg()
	for a in OS.get_cmdline_args():
		# para testar no PC como fica na TV Box: --qualidade=tvbox (ou leve, pc)
		if a.begins_with("--qualidade=") and a.substr(12) in QUALIDADES:
			cfg.qualidade = a.substr(12)
	_definir_perfil()
	_montar_materiais()
	_montar_malhas_dino()
	_montar_mundo3d()
	_preparar_tela3d()
	c_efeitos = _camada(self, "_d_efeitos")
	c_hud = _camada(self, "_d_hud")
	c_tela = _camada(self, "_d_tela")
	_montar_buracos()
	var tipos := [[NORMAL, 0], [OURO, 4], [CAPACETE, 1], [ESPINHO, 3]]
	for k in 4:
		retratos.append(_criar_retrato(tipos[k][0], tipos[k][1], 256))
	_preparar_sons()
	_mudar(VITRINE)
	if autoteste and ResourceLoader.exists("res://ferramentas/teste_auto.gd"):
		add_child(load("res://ferramentas/teste_auto.gd").new())


func _camada(pai: Node, metodo: String, extra: Array = []) -> Node2D:
	var n := Node2D.new()
	pai.add_child(n)
	var binds := [n]
	binds.append_array(extra)
	n.connect("draw", self, metodo, binds)
	return n


func _carregar_fontes() -> void:
	var c := Control.new()
	_fonte_padrao = c.get_font("font")
	c.free()
	for k in ARQ_FONTES:
		if ResourceLoader.exists(ARQ_FONTES[k]):
			var d = load(ARQ_FONTES[k])
			if d is DynamicFontData:
				_dados_fonte[k] = d


func _f(nome: String, tam: int, contorno: int = 0) -> Font:
	var chave := "%s|%d|%d" % [nome, tam, contorno]
	if _fontes.has(chave):
		return _fontes[chave]
	var fonte: Font = _fonte_padrao
	if _dados_fonte.has(nome):
		var df := DynamicFont.new()
		df.font_data = _dados_fonte[nome]
		df.size = tam
		df.use_filter = true
		if contorno > 0:
			df.outline_size = contorno
			df.outline_color = C_TINTA
		fonte = df
	_fontes[chave] = fonte
	return fonte


# =============================================================================
#  CONFIGURACAO, RECORDES E MAPA DOS BOTOES
# =============================================================================

func _carregar_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(arq_cfg) == OK:
		for k in cfg.keys():
			cfg[k] = c.get_value("config", k, cfg[k])
		var m = c.get_value("botoes", "mapa_%d" % N_TOCAS, [])
		if m is Array and m.size() == N_TOCAS:
			mapas[N_TOCAS] = m
		cod_ficha = str(c.get_value("botoes", "ficha", ""))
		cod_servico = str(c.get_value("botoes", "servico", ""))
		var r = c.get_value("recordes", "lista", [])
		if r is Array:
			recordes = r
	if not cfg.modo in ["livre", "ficha"]:
		cfg.modo = "livre"
	if not int(cfg.tempo) in OPCOES_TEMPO:
		cfg.tempo = 45
	cfg.dificuldade = int(clamp(int(cfg.dificuldade), 0, 2))
	cfg.fichas_partida = int(clamp(int(cfg.fichas_partida), 1, 5))
	cfg.creditos = int(clamp(int(cfg.creditos), 0, 999))
	cfg.vol_musica = int(clamp(int(cfg.vol_musica), 0, 10))
	cfg.vol_efeitos = int(clamp(int(cfg.vol_efeitos), 0, 10))
	if not str(cfg.qualidade) in QUALIDADES:
		cfg.qualidade = "auto"
	_recalcular_mapa()


func _salvar_cfg() -> void:
	var c := ConfigFile.new()
	for k in cfg.keys():
		c.set_value("config", k, cfg[k])
	for n in mapas.keys():
		c.set_value("botoes", "mapa_%d" % int(n), mapas[n])
	c.set_value("botoes", "ficha", cod_ficha)
	c.set_value("botoes", "servico", cod_servico)
	c.set_value("recordes", "lista", recordes)
	c.save(arq_cfg)


func _recalcular_mapa() -> void:
	var n := N_TOCAS
	_mapa = []
	for i in n:
		var lista := []
		if mapas.has(n):
			lista.append(str(mapas[n][i]))
		else:
			for grupo in TECLAS:
				lista.append("k%d" % grupo[i])
			lista.append("j%d" % i)
		_mapa.append(lista)


func _buraco_do_cod(cod: String) -> int:
	for i in _mapa.size():
		if cod in _mapa[i]:
			return i
	return -1


func _botoes_aprendidos() -> bool:
	return mapas.has(N_TOCAS)


# =============================================================================
#  ENTRADA (botoes arcade, teclado, controle, mouse/toque)
# =============================================================================

func _codigo(ev: InputEvent) -> String:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		return "k%d" % ev.scancode
	if ev is InputEventJoypadButton and ev.pressed:
		return "j%d" % ev.button_index
	if ev is InputEventJoypadMotion:
		var antes = _eixos.get(ev.axis, "")
		if abs(ev.axis_value) > 0.6 and antes == "":
			var cod := "a%d%s" % [ev.axis, "+" if ev.axis_value > 0 else "-"]
			_eixos[ev.axis] = cod
			return cod
		if abs(ev.axis_value) < 0.3:
			_eixos[ev.axis] = ""
	return ""


func _tecla(ev: InputEvent, lista: Array) -> bool:
	return ev is InputEventKey and ev.pressed and not ev.echo and ev.scancode in lista


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.pressed and ev.button_index == BUTTON_LEFT and not menu_aberto and estado != APRENDER:
			_clique(ev.position)
		return
	if _tecla(ev, [KEY_F11]) or (_tecla(ev, [KEY_ENTER]) and ev.alt):
		OS.window_fullscreen = not OS.window_fullscreen
		return
	var cod := _codigo(ev)
	if cod == "":
		return
	if estado == APRENDER:
		_aprender_cod(cod, ev)
		return
	if menu_aberto:
		_menu_tecla(ev, cod)
		return
	if cod_ficha != "" and cod == cod_ficha:
		_ficha()
		return
	var i := _buraco_do_cod(cod)
	if i >= 0:
		_apertou(i)
		return
	if cod_servico != "" and cod == cod_servico:
		_abrir_menu()
	elif _tecla(ev, [KEY_F]):
		_ficha()
	elif _tecla(ev, [KEY_9, KEY_F1, KEY_M, KEY_MENU]):
		_abrir_menu()
	elif _tecla(ev, [KEY_ESCAPE, KEY_BACK]):
		if estado != VITRINE:
			_mudar(VITRINE)
	elif _tecla(ev, [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]):
		_apertou(-1)


func _clique(p: Vector2) -> void:
	var melhor := -1
	var dist := 1e9
	for i in buracos.size():
		var bq = buracos[i]
		var d: Vector2 = p - bq.c
		if abs(d.x) < bq.rx * 1.2 and d.y > -bq.rx * 1.7 and d.y < bq.ry * 2.0:
			var dd: float = d.length()
			if dd < dist:
				dist = dd
				melhor = i
	if melhor >= 0:
		_apertou(melhor)
	elif estado == VITRINE or estado == FIM:
		_apertou(-1)


## um botao de buraco foi apertado (-1 = botao sem buraco, so para comecar)
func _apertou(i: int) -> void:
	match estado:
		VITRINE:
			if _pode_jogar():
				_iniciar_partida()
			else:
				_t_sem_ficha = t
				_tocar("sem_ficha")
		CONTAGEM:
			if i >= 0:
				_martelar(i)
		JOGO:
			if i >= 0:
				_martelar(i)
		FIM:
			if t_estado > 2.5:
				if _pode_jogar():
					_iniciar_partida()
				else:
					_mudar(VITRINE)


func _pode_jogar() -> bool:
	return cfg.modo == "livre" or int(cfg.creditos) >= int(cfg.fichas_partida)


func _ficha() -> void:
	cfg.creditos = int(cfg.creditos) + 1
	_salvar_cfg()
	_t_ficha = t
	_tocar("ficha")


func _iniciar_partida() -> void:
	if cfg.modo == "ficha":
		cfg.creditos = int(cfg.creditos) - int(cfg.fichas_partida)
		_salvar_cfg()
	_mudar(CONTAGEM)


# =============================================================================
#  ESTADOS
# =============================================================================

func _mudar(e: int) -> void:
	estado = e
	t_estado = 0.0
	match e:
		VITRINE:
			_esvaziar_buracos()
			demo_prox = 1.0
			cena_vit = 0
			t_cena = 0.0
			_musica_tom = 1.0
		CONTAGEM:
			_esvaziar_buracos()
			pontos = 0
			pontos_vis = 0.0
			acertos = 0
			erros = 0
			escapes = 0
			espetadas = 0
			combo = 0
			melhor_combo = 0
			tempo_total = float(cfg.tempo)
			tempo_rest = tempo_total
			reta_final = false
			novo_recorde = false
			pos_recorde = -1
			estrelas = 0
			_ultimo_tique = -1
			_t_fim_jogo = -1.0
			avisos = []
			_tocar("conta")
		JOGO:
			prox_bicho = 0.45
			_musica_tom = 1.0
			_tocar("ja")
		FIM:
			_musica_tom = 1.0
		APRENDER:
			_esvaziar_buracos()


func _esvaziar_buracos() -> void:
	for bq in buracos:
		bq.b = {}
	marteladas = []


func _process(delta: float) -> void:
	t += delta
	t_estado += delta
	_sintetizar_aos_poucos()
	match estado:
		VITRINE:
			_proc_vitrine(delta)
		CONTAGEM:
			var antes := int(ceil(CONTA - (t_estado - delta)))
			var agora := int(ceil(CONTA - t_estado))
			if agora != antes and agora > 0:
				_tocar("conta")
			if t_estado >= CONTA:
				_mudar(JOGO)
		JOGO:
			_proc_jogo(delta)
		FIM:
			if t_estado > TEMPO_FIM:
				_mudar(VITRINE)
		APRENDER:
			_proc_aprender(delta)
	_atualizar_bichos(delta)
	_animar_dinos(delta)
	_animar_retratos(delta)
	_atualizar_fx(delta)
	_animar_martelos()
	pontos_vis = lerp(pontos_vis, float(pontos), 1.0 - exp(-delta * 10.0))
	if abs(pontos_vis - pontos) < 1.0:
		pontos_vis = float(pontos)
	tremor = max(0.0, tremor - delta * 3.5)
	_animar_cenario(delta)
	_medir_auto(delta)
	_atualizar_musica(delta)
	c_efeitos.update()
	c_hud.update()
	c_tela.update()


func _proc_vitrine(delta: float) -> void:
	t_cena += delta
	if t_cena > (8.0 if cena_vit == 0 else 7.0):
		t_cena = 0.0
		cena_vit = (cena_vit + 1) % 3
	# demonstracao: os dinos sobem e um martelo fantasma bate
	demo_prox -= delta
	if demo_prox <= 0.0:
		demo_prox = rand_range(0.7, 1.4)
		var b := _nascer(true)
		if not b.empty() and b.tipo != ESPINHO and randf() < 0.8:
			b["demo_bate"] = t + rand_range(0.3, 0.75)
	for i in buracos.size():
		var b: Dictionary = buracos[i].b
		if not b.empty() and b.has("demo_bate") and t >= float(b.demo_bate):
			b.erase("demo_bate")
			if _acertavel(b):
				_martelar(i)


func _proc_jogo(delta: float) -> void:
	tempo_rest -= delta
	if not reta_final and tempo_rest <= RETA_FINAL:
		reta_final = true
		_musica_tom = 1.12
		_avisar("RETA FINAL!", C_VERMELHO, 1.8, "PONTOS EM DOBRO")
		_tocar("combo", 0.8)
	var seg := int(ceil(tempo_rest))
	if seg <= 5 and seg != _ultimo_tique and seg > 0:
		_ultimo_tique = seg
		_tocar("tique", 1.0 + (5 - seg) * 0.06)
	if tempo_rest <= 0.0:
		tempo_rest = 0.0
		if _t_fim_jogo < 0.0:
			_t_fim_jogo = t
			_fim_da_partida()
		return
	_diretor(delta)


## decide quando e onde sobe o proximo dino
func _diretor(delta: float) -> void:
	prox_bicho -= delta
	var p := 1.0 - tempo_rest / tempo_total
	var dif := int(cfg.dificuldade)
	var vel: float = VEL_DIF[dif]
	var max_sim := 1 + int(p * 2.2 + dif * 0.5)
	if reta_final:
		max_sim += 1
	max_sim = int(clamp(max_sim, 1, buracos.size() - 2))
	if prox_bicho <= 0.0 and _bichos_ativos() < max_sim:
		_nascer(false)
		prox_bicho = lerp(0.95, 0.42, p) / vel * rand_range(0.75, 1.25)
		if reta_final:
			prox_bicho *= 0.8


func _bichos_ativos() -> int:
	var n := 0
	for bq in buracos:
		if not bq.b.empty() and bq.b.fase in ["sobe", "cima", "ble"]:
			n += 1
	return n


func _fim_da_partida() -> void:
	for bq in buracos:
		var b: Dictionary = bq.b
		if not b.empty() and b.fase in ["sobe", "cima", "ble"]:
			b.fase = "desce"
			b.tf = 0.0
	_tocar("apito")
	_avisar("TEMPO!", C_AMARELO, 1.4)
	var ref: float = tempo_total * [0.8, 1.0, 1.25][int(cfg.dificuldade)]
	estrelas = 0
	if pontos >= ref * 40.0:
		estrelas = 1
	if pontos >= ref * 95.0:
		estrelas = 2
	if pontos >= ref * 160.0:
		estrelas = 3
	_registrar_recorde()
	yield(get_tree().create_timer(1.3), "timeout")
	if estado != JOGO:
		return
	_mudar(FIM)
	if novo_recorde:
		_tocar("recorde")
		_soltar_confete(160)
	else:
		_tocar("vitoria")
		if estrelas >= 2:
			_soltar_confete(70)


func _registrar_recorde() -> void:
	pos_recorde = -1
	novo_recorde = false
	if pontos <= 0:
		return
	for k in recordes.size():
		if pontos > int(recordes[k].pontos):
			pos_recorde = k
			break
	if pos_recorde < 0 and recordes.size() < 5:
		pos_recorde = recordes.size()
	if pos_recorde < 0:
		return
	var d := OS.get_date()
	recordes.insert(pos_recorde, {"pontos": pontos, "data": "%02d/%02d" % [d.day, d.month]})
	while recordes.size() > 5:
		recordes.pop_back()
	novo_recorde = pos_recorde == 0
	_salvar_cfg()


func melhor_recorde() -> int:
	return int(recordes[0].pontos) if not recordes.empty() else 0


# =============================================================================
#  BURACOS (TOCAS) E DINOS
# =============================================================================

## monta o campo, a camera e uma toca (com o seu dino) para cada botao
func _montar_buracos() -> void:
	buracos = []
	var qtd := N_TOCAS
	var arr := _arrumacao(qtd)
	_montar_campo(arr)
	# camera do alto olhando o terreiro
	var alvo := Vector3(0, 0.35, campo_z + float(arr.ajuste))
	var ang := deg2rad(ANG_CAMERA)
	var pos := alvo + Vector3(0, sin(ang), cos(ang)) * float(arr.dist)
	cam_base = Transform(Basis(), pos).looking_at(alvo, Vector3.UP)
	camera.transform = cam_base
	for i in qtd:
		var p3: Vector3 = arr.pos[i]
		var no := Spatial.new()
		no.translation = p3
		no_campo.add_child(no)
		# cada dino olha para a camera
		var face := atan2(pos.x - p3.x, pos.z - p3.z)
		var rig := _montar_rig(no)
		rig.raiz.translation = Vector3(0, ALT_BEIRA, 0)
		rig.raiz.rotation.y = face
		# o que fica dentro da toca vai escurecendo
		rig.mat.set_shader_param("chao", p3.y + ALT_BEIRA - 0.05)
		rig.liso.set_shader_param("chao", p3.y + ALT_BEIRA - 0.05)
		var pt := _particulas_toca(no)
		var cap := _mi(no_campo, pecas.capacete, mat_toon)
		cap.visible = false
		buracos.append({"p3": p3, "b": {}, "t_saiu": -9.0, "rig": rig, "face": face, "terra": pt[0], "faiscas": pt[1],
			"cap_voa": {"ativo": false, "t": 0.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "ang": Vector3.ZERO,
				"giro": Vector3.ZERO, "mi": cap}})
	_projetar_buracos()
	_recalcular_mapa()


## onde cada toca fica na tela (para o toque, os numeros e os efeitos 2D)
func _projetar_buracos() -> void:
	for bq in buracos:
		var p: Vector3 = bq.p3 + Vector3(0, ALT_BEIRA, 0)
		var c := _tela(p)
		var dx := _tela(p + Vector3(raio_toca, 0, 0)) - _tela(p - Vector3(raio_toca, 0, 0))
		var dz := _tela(p + Vector3(0, 0, raio_toca)) - _tela(p - Vector3(0, 0, raio_toca))
		bq["c"] = c
		bq["rx"] = dx.length() * 0.5
		bq["ry"] = dz.length() * 0.5
		bq["cab2d"] = c + Vector2(0, -dx.length() * 0.8)


func _nascer(demo: bool) -> Dictionary:
	var livres := []
	for i in buracos.size():
		if buracos[i].b.empty() and i != _ultimo_buraco and t - float(buracos[i].t_saiu) > 0.2:
			livres.append(i)
	if livres.empty():
		return {}
	var i: int = livres[randi() % livres.size()]
	var p := 0.0 if demo else 1.0 - tempo_rest / tempo_total
	var dif := int(cfg.dificuldade)
	var tipo := NORMAL
	var r := randf()
	var ch_espinho: float = 0.1 if demo else (0.0 if p < 0.12 else [0.08, 0.12, 0.16][dif])
	var ch_ouro := 0.08
	var ch_capacete: float = 0.12 if demo else (0.0 if p < 0.18 else 0.14)
	if r < ch_espinho:
		tipo = ESPINHO
	elif r < ch_espinho + ch_ouro:
		tipo = OURO
	elif r < ch_espinho + ch_ouro + ch_capacete:
		tipo = CAPACETE
	var dur := 1.25
	if not demo:
		dur = lerp(1.55, 0.78, p) / float(VEL_DIF[dif]) * rand_range(0.85, 1.15)
	if tipo == OURO:
		dur *= 0.65
	elif tipo == ESPINHO:
		dur *= 1.15
	elif tipo == CAPACETE:
		dur *= 1.2
	var b := {"tipo": tipo, "fase": "sobe", "tf": 0.0, "alt": 0.0, "dur": dur, "t_nasceu": t,
		"capacete": tipo == CAPACETE, "especie": randi() % 3, "piscar": rand_range(0.6, 2.4), "olhar": rand_range(-1.0, 1.0),
		"susto": 0.0, "t_squash": -9.0, "semente": rand_range(0.0, 10.0)}
	buracos[i].b = b
	_ultimo_buraco = i
	var tom := 1.0
	if tipo == OURO:
		tom = 1.35
	elif tipo == ESPINHO:
		tom = 0.8
	_tocar("pop", tom * rand_range(0.95, 1.05), -6.0 if demo else 0.0)
	return b


func _acertavel(b: Dictionary) -> bool:
	if b.empty():
		return false
	match b.fase:
		"sobe":
			return b.alt > 0.35
		"cima", "ble":
			return true
		"desce":
			return b.alt > 0.45
	return false


func _atualizar_bichos(delta: float) -> void:
	for i in buracos.size():
		var bq = buracos[i]
		var b: Dictionary = bq.b
		if b.empty():
			continue
		b.tf += delta
		b.piscar -= delta
		if b.piscar < -0.13:
			b.piscar = rand_range(1.2, 3.2)
		b.susto = max(0.0, b.susto - delta)
		match b.fase:
			"sobe":
				b.alt = _sobe_mola(min(1.0, b.tf / T_SOBE))
				if b.tf >= T_SOBE:
					b.fase = "cima"
					b.tf = 0.0
			"cima":
				b.alt = 1.0
				if b.tf >= b.dur:
					b.fase = "ble"
					b.tf = 0.0
			"ble":
				b.alt = 1.0
				if b.tf >= 0.3:
					b.fase = "desce"
					b.tf = 0.0
			"desce":
				b.alt = 1.0 - min(1.0, b.tf / T_DESCE)
				if b.tf >= T_DESCE:
					_saiu(i, true)
			"bateu":
				b.alt = 1.0 if b.tf < 0.42 else 1.0 - min(1.0, (b.tf - 0.42) / 0.13)
				if b.tf >= 0.55:
					_saiu(i, false)
			"espetou":
				b.alt = 1.0 if b.tf < 0.55 else 1.0 - min(1.0, (b.tf - 0.55) / 0.13)
				if b.tf >= 0.68:
					_saiu(i, false)


func _saiu(i: int, fugiu: bool) -> void:
	var b: Dictionary = buracos[i].b
	if fugiu and estado == JOGO and _t_fim_jogo < 0.0 and b.tipo != ESPINHO:
		escapes += 1
		combo = 0
	buracos[i].b = {}
	buracos[i].t_saiu = t


## curva de "pulo" do dino saindo do buraco (passa um pouco e volta)
func _sobe_mola(x: float) -> float:
	var c1 := 2.2
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3) + c1 * pow(x - 1.0, 2)


# =============================================================================
#  MARTELADAS E PONTOS
# =============================================================================

func _martelar(i: int) -> void:
	var bq = buracos[i]
	var b: Dictionary = bq.b
	var u: float = bq.rx
	var vale := estado == JOGO and _t_fim_jogo < 0.0
	if _acertavel(b):
		# o martelo 3D desce na cabeca (ou no capacete)
		var p3 := _topo_cabeca(i)
		var alvo := _tela(p3)
		marteladas.append({"i": i, "t0": t, "alvo": alvo, "u": u, "p3": p3, "espinho": int(b.tipo) == ESPINHO})
		# os efeitos de tela aparecem quando o martelo encosta
		_atraso = T_IMPACTO
		_acerto(i, alvo, vale)
		_atraso = 0.0
	else:
		var p3: Vector3 = bq.p3 + Vector3(0, ALT_BEIRA - 0.05, 0)
		marteladas.append({"i": i, "t0": t, "alvo": _tela(p3), "u": u, "p3": p3, "erro": true})
		_errou(i, vale)


func _acerto(i: int, alvo: Vector2, vale: bool) -> void:
	var bq = buracos[i]
	var b: Dictionary = bq.b
	var u: float = bq.rx
	var vol := 0.0 if vale else -8.0
	if b.tipo == ESPINHO:
		b.fase = "espetou"
		b.tf = 0.0
		b.t_squash = t + T_IMPACTO
		_pow(alvo, "AI!", C_VERMELHO, u)
		_tocar("ai", 1.0, vol)
		for k in 10:
			_particula(alvo, Vector2(rand_range(-1, 1), rand_range(-1.4, -0.2)) * 420.0, 0.5, 9.0, C_VERMELHO, 900.0, "estrela")
		if vale:
			pontos = int(max(0, pontos - 100))
			combo = 0
			espetadas += 1
			_popup(alvo + Vector2(0, -40), "-100", C_VERMELHO, u)
			tremor = 0.7
		return
	if b.capacete:
		# a primeira martelada so derruba o capacete
		b.capacete = false
		b.cap_ate = t + T_IMPACTO
		b.t_squash = t + T_IMPACTO
		b.susto = 0.4
		b.dur = max(b.dur, b.tf + 0.7)
		if b.fase != "cima":
			b.fase = "cima"
			b.tf = 0.0
		_pow(alvo, "PLINC!", C_AZUL, u * 0.8)
		_tocar("plinc", 1.0, vol)
		_soltar_capacete(i)
		if vale:
			_somar(50, alvo, u, false)
		return
	b.fase = "bateu"
	b.tf = 0.0
	b.t_squash = t + T_IMPACTO
	var palavras := ["POW!", "TOIN!", "BAM!", "PLAFT!", "TUM!"]
	_pow(alvo, palavras[randi() % palavras.size()], C_AMARELO if b.tipo != OURO else C_LARANJA, u)
	for k in 8:
		var a := rand_range(-PI, 0.0)
		_particula(alvo, Vector2(cos(a), sin(a)) * rand_range(250, 520), rand_range(0.4, 0.7), rand_range(9, 15),
			C_AMARELO, 1100.0, "estrela")
	if b.tipo == OURO:
		_tocar("ouro", 1.0, vol)
		for k in 18:
			var a2 := rand_range(0, TAU)
			_particula(alvo, Vector2(cos(a2), sin(a2)) * rand_range(200, 600), rand_range(0.5, 0.9), rand_range(6, 12),
				Color("#FFE680"), 300.0, "brilho")
	if not vale:
		_tocar("pow", 1.0, vol)
		return
	var base := 100
	if b.tipo == OURO:
		base = 300
	elif b.tipo == CAPACETE:
		base = 150
	var reacao: float = t - float(b.t_nasceu)
	var rapidez: float = clamp(1.0 - reacao / (float(b.dur) + T_SOBE), 0.0, 1.0)
	combo += 1
	melhor_combo = int(max(melhor_combo, combo))
	acertos += 1
	var ganho := base + int(round(rapidez * 5.0)) * 10
	_somar(ganho, alvo, u, true)
	_tocar("pow", 1.0 + min(combo, 12) * 0.035)
	tremor = 0.35
	if combo == 5 or combo == 10 or combo == 15:
		_avisar("COMBO x%d!" % _mult_combo(), C_LARANJA, 1.2, "%d SEGUIDOS" % combo)
		_tocar("combo", 1.0 + combo * 0.02)


func _mult_combo() -> int:
	return int(min(4, 1 + combo / 5))


## soma pontos com o combo e a reta final
func _somar(base: int, pos: Vector2, u: float, com_combo: bool) -> void:
	var mult := _mult_combo() if com_combo else 1
	if reta_final:
		mult *= 2
	var ganho := base * mult
	pontos += ganho
	var txt := "+%d" % ganho
	_popup(pos + Vector2(u * 0.9, -u * 0.55), txt, C_BRANCO if mult == 1 else C_AMARELO, u)


## martelou a toca vazia: a terra voa (no 3D, quando o martelo chega)
func _errou(i: int, vale: bool) -> void:
	_tocar("erro", rand_range(0.9, 1.1), 0.0 if vale else -8.0)
	if vale:
		erros += 1
		combo = 0


# =============================================================================
#  EFEITOS
# =============================================================================

func _particula(pos: Vector2, vel: Vector2, dur: float, tam: float, cor: Color, g: float, forma: String) -> void:
	if part.size() > 220:
		part.pop_front()
	part.append({"pos": pos, "vel": vel, "vida": -_atraso, "dur": dur, "tam": tam, "cor": cor, "g": g, "forma": forma,
		"rot": rand_range(0, TAU), "vr": rand_range(-8, 8)})


func _pow(pos: Vector2, txt: String, cor: Color, u: float) -> void:
	fx.append({"tipo": "pow", "pos": pos + Vector2(rand_range(-0.2, 0.2) * u, -0.25 * u), "t0": t + _atraso, "dur": 0.42,
		"txt": txt, "cor": cor, "u": u, "rot": rand_range(-0.25, 0.25)})


func _popup(pos: Vector2, txt: String, cor: Color, u: float) -> void:
	fx.append({"tipo": "txt", "pos": pos, "t0": t + _atraso, "dur": 0.95, "txt": txt, "cor": cor, "u": u, "rot": 0.0})


func _avisar(txt: String, cor: Color, dur: float, sub: String = "") -> void:
	avisos = [{"txt": txt, "sub": sub, "cor": cor, "t0": t, "dur": dur}]


func _soltar_confete(qtd: int) -> void:
	for k in qtd:
		confete.append({"pos": Vector2(rand_range(0, W), rand_range(-600, -20)), "vel": Vector2(rand_range(-60, 60), rand_range(160, 330)),
			"rot": rand_range(0, TAU), "vr": rand_range(-6, 6), "cor": CORES_LETRAS[randi() % CORES_LETRAS.size()],
			"tam": rand_range(10, 20), "fase": rand_range(0, TAU)})


func _atualizar_fx(delta: float) -> void:
	var vivas := []
	for p in part:
		p.vida += delta
		if p.vida < 0.0:
			vivas.append(p)
		elif p.vida < p.dur:
			p.vel.y += p.g * delta
			p.pos += p.vel * delta
			p.rot += p.vr * delta
			vivas.append(p)
	part = vivas
	var f2 := []
	for f in fx:
		if t - f.t0 < f.dur:
			f2.append(f)
	fx = f2
	var m2 := []
	for m in marteladas:
		if t - m.t0 < 0.36:
			m2.append(m)
	marteladas = m2
	if not avisos.empty() and t - avisos[0].t0 > avisos[0].dur:
		avisos = []
	var c2 := []
	for c in confete:
		c.pos += c.vel * delta
		c.pos.x += sin(t * 3.0 + c.fase) * 40.0 * delta
		c.rot += c.vr * delta
		if c.pos.y < H + 40:
			c2.append(c)
	confete = c2


# =============================================================================
#  MENU DO OPERADOR
# =============================================================================

func _abrir_menu() -> void:
	if estado == JOGO or estado == CONTAGEM:
		_mudar(VITRINE)
	menu_aberto = true
	menu_i = 0
	menu_confirma = ""
	_tocar("menu")


func _fechar_menu() -> void:
	menu_aberto = false
	_salvar_cfg()
	_tocar("menu", 0.8)
	if qualidade_real() != str(perfil.nome):
		# a qualidade muda os materiais e a tela 3D: monta o jogo de novo
		get_tree().reload_current_scene()


func _menu_tecla(ev: InputEvent, cod: String) -> void:
	var cima := _tecla(ev, [KEY_UP]) or cod == "j12"
	var baixo := _tecla(ev, [KEY_DOWN]) or cod == "j13"
	var esq := _tecla(ev, [KEY_LEFT]) or cod == "j14"
	var dir := _tecla(ev, [KEY_RIGHT]) or cod == "j15"
	var ok := _tecla(ev, [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	var sair := _tecla(ev, [KEY_ESCAPE, KEY_BACK, KEY_BACKSPACE, KEY_9, KEY_F1, KEY_M, KEY_MENU]) or \
		(cod_servico != "" and cod == cod_servico)
	if cod_ficha != "" and cod == cod_ficha:
		_ficha()
		return
	if sair:
		_fechar_menu()
		return
	var item: String = ITENS_MENU[menu_i]
	if cima or baixo:
		menu_i = (menu_i + (1 if baixo else -1) + ITENS_MENU.size()) % ITENS_MENU.size()
		menu_confirma = ""
		_tocar("menu", 1.2)
	elif esq or dir:
		_menu_mudar(item, 1 if dir else -1)
	elif ok:
		match item:
			"aprender":
				menu_aberto = false
				_comecar_aprender()
			"botoes_fabrica":
				mapas.erase(N_TOCAS)
				cod_ficha = ""
				cod_servico = ""
				_recalcular_mapa()
				_salvar_cfg()
				_menu_aviso("BOTÕES DE FÁBRICA DE VOLTA")
			"zerar":
				if menu_confirma == "zerar":
					recordes = []
					_salvar_cfg()
					menu_confirma = ""
					_menu_aviso("RECORDES ZERADOS")
				else:
					menu_confirma = "zerar"
					_tocar("sem_ficha")
			"sair":
				_fechar_menu()
			_:
				_menu_mudar(item, 1)


func _menu_mudar(item: String, d: int) -> void:
	match item:
		"modo":
			cfg.modo = "ficha" if cfg.modo == "livre" else "livre"
		"fichas_partida":
			cfg.fichas_partida = int(clamp(int(cfg.fichas_partida) + d, 1, 5))
		"creditos":
			cfg.creditos = int(clamp(int(cfg.creditos) + d, 0, 999))
		"tempo":
			var k2 := OPCOES_TEMPO.find(int(cfg.tempo))
			cfg.tempo = OPCOES_TEMPO[int(clamp(k2 + d, 0, OPCOES_TEMPO.size() - 1))]
		"dificuldade":
			cfg.dificuldade = int(clamp(int(cfg.dificuldade) + d, 0, 2))
		"qualidade":
			var kq := QUALIDADES.find(str(cfg.qualidade))
			cfg.qualidade = QUALIDADES[(kq + d + QUALIDADES.size()) % QUALIDADES.size()]
			if cfg.qualidade == "auto":
				cfg.auto_leve = false
		"vol_musica":
			cfg.vol_musica = int(clamp(int(cfg.vol_musica) + d, 0, 10))
		"vol_efeitos":
			cfg.vol_efeitos = int(clamp(int(cfg.vol_efeitos) + d, 0, 10))
		_:
			return
	_tocar("menu", 1.1)
	_salvar_cfg()


func _menu_aviso(s: String) -> void:
	menu_msg = s
	_t_menu_msg = t
	_tocar("ficha")


func _valor_menu(item: String) -> String:
	match item:
		"modo":
			return "LIVRE" if cfg.modo == "livre" else "FICHA"
		"fichas_partida":
			return str(cfg.fichas_partida)
		"creditos":
			return str(cfg.creditos)
		"tempo":
			return "%d s" % int(cfg.tempo)
		"dificuldade":
			return NOMES_DIF[int(cfg.dificuldade)]
		"qualidade":
			var nq: String = NOMES_QUALIDADE[str(cfg.qualidade)]
			if cfg.qualidade == "auto":
				nq += " (%s)" % NOMES_QUALIDADE[qualidade_real()]
			if qualidade_real() != str(perfil.nome):
				nq += " · REINICIA AO SAIR"
			return nq
		"vol_musica":
			return str(cfg.vol_musica)
		"vol_efeitos":
			return str(cfg.vol_efeitos)
		"aprender":
			return "APRENDIDOS" if _botoes_aprendidos() else "DE FÁBRICA"
		"zerar":
			return "OK DE NOVO PARA ZERAR" if menu_confirma == "zerar" else ""
	return ""


# =============================================================================
#  APRENDER BOTOES
# =============================================================================

func _comecar_aprender() -> void:
	apr_passo = 0
	apr_codigos = []
	apr_ficha = ""
	apr_servico = ""
	apr_t = 0.0
	apr_msg = ""
	_apr_fim = -1.0
	_mudar(APRENDER)


func _proc_aprender(delta: float) -> void:
	apr_t += delta
	var n := buracos.size()
	if _apr_fim >= 0.0:
		if t - _apr_fim > 1.6:
			_mudar(VITRINE)
			menu_aberto = true
		return
	if apr_passo >= n and apr_t > ESPERA_APRENDER:
		_apr_proximo()


func _aprender_cod(cod: String, ev: InputEvent) -> void:
	if _apr_fim >= 0.0:
		return
	if _tecla(ev, [KEY_ESCAPE, KEY_BACK]):
		_mudar(VITRINE)
		menu_aberto = true
		return
	var n := buracos.size()
	var usado := apr_codigos.find(cod)
	if usado >= 0 or cod == apr_ficha:
		apr_msg = "ESSE BOTÃO JÁ FOI USADO" if usado < 0 else "ESSE JÁ É DO BURACO %d" % (usado + 1)
		_t_apr_msg = t
		_tocar("sem_ficha")
		return
	if apr_passo < n:
		apr_codigos.append(cod)
		_martelar(apr_passo)
	elif apr_passo == n:
		apr_ficha = cod
		_tocar("ficha")
	else:
		apr_servico = cod
		_tocar("menu")
	_apr_proximo()


func _apr_proximo() -> void:
	apr_passo += 1
	apr_t = 0.0
	if apr_passo > buracos.size() + 1:
		mapas[buracos.size()] = apr_codigos.duplicate()
		cod_ficha = apr_ficha
		cod_servico = apr_servico
		_recalcular_mapa()
		_salvar_cfg()
		_apr_fim = t
		_tocar("recorde")


# =============================================================================
#  DESENHO: FERRAMENTAS
# =============================================================================

func _ca(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


func _pts_elipse(c: Vector2, rx: float, ry: float, a0: float = 0.0, a1: float = TAU, n: int = -1) -> PoolVector2Array:
	if n < 0:
		n = int(clamp(max(rx, ry) * 0.45, 12, 48))
	var p := PoolVector2Array()
	var fechado: bool = abs(a1 - a0 - TAU) < 0.001
	var m := n if fechado else n + 1
	for k in m:
		var a = a0 + (a1 - a0) * k / n
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return p


func _poly(ci: CanvasItem, p: PoolVector2Array, cor: Color) -> void:
	ci.draw_colored_polygon(p, cor, PoolVector2Array(), null, null, AA)


## poligono com a cor indo de c0 (em y0) ate c1 (em y1)
func _poly_degrade(ci: CanvasItem, p: PoolVector2Array, c0: Color, c1: Color, y0: float, y1: float) -> void:
	var cores := PoolColorArray()
	for q in p:
		cores.append(c0.linear_interpolate(c1, clamp((q.y - y0) / (y1 - y0), 0.0, 1.0)))
	ci.draw_polygon(p, cores, PoolVector2Array(), null, null, AA)


func _elipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, cor: Color) -> void:
	_poly(ci, _pts_elipse(c, rx, ry), cor)


func _elipse_b(ci: CanvasItem, c: Vector2, rx: float, ry: float, cor: Color, w: float, borda: Color = C_TINTA) -> void:
	_elipse(ci, c, rx + w, ry + w, borda)
	_elipse(ci, c, rx, ry, cor)


func _circ(ci: CanvasItem, c: Vector2, r: float, cor: Color) -> void:
	_elipse(ci, c, r, r, cor)


## meia lua em cima (centro c, raio r) descendo reto ate y_base
func _pts_capsula(c: Vector2, r: float, y_base: float) -> PoolVector2Array:
	var p := PoolVector2Array()
	p.append(Vector2(c.x + r, y_base))
	var n := int(clamp(r * 0.4, 10, 36))
	for k in n + 1:
		var a = -PI * k / n
		p.append(c + Vector2(cos(a), sin(a)) * r)
	p.append(Vector2(c.x - r, y_base))
	return p


func _pts_estrela(c: Vector2, r1: float, r2: float, pontas: int = 5, rot: float = -PI / 2) -> PoolVector2Array:
	var p := PoolVector2Array()
	for k in pontas * 2:
		var r := r1 if k % 2 == 0 else r2
		var a = rot + PI * k / pontas
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p


func _linha(ci: CanvasItem, a: Vector2, b: Vector2, cor: Color, w: float) -> void:
	ci.draw_line(a, b, cor, w, AA)
	_circ(ci, a, w * 0.5, cor)
	_circ(ci, b, w * 0.5, cor)


func _arco(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, cor: Color, w: float) -> void:
	var p := _pts_elipse(c, r, r, a0, a1, int(clamp(r * 0.5, 8, 40)))
	ci.draw_polyline(p, cor, w, AA)
	_circ(ci, p[0], w * 0.5, cor)
	_circ(ci, p[p.size() - 1], w * 0.5, cor)


## retangulo de quinas cortadas (c = tamanho do corte)
func _pts_chanfro(r: Rect2, c: float) -> PoolVector2Array:
	c = clamp(c, 0.0, min(r.size.x, r.size.y) * 0.5)
	return PoolVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c),
		Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y),
		Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])


## painel de quinas cortadas, borda grossa, sombra dura e um brilho em cima
func _painel(ci: CanvasItem, r: Rect2, cor: Color, borda: Color = C_TINTA, w: int = 6, raio: int = 30, sombra: float = 10.0) -> void:
	var ch := raio * 0.72
	if sombra > 0.0:
		# painel de verdade: sombra no chao, espessura escura e o lado colorido
		var prof: float = sombra * 0.9
		_poly(ci, _pts_chanfro(Rect2(r.position + Vector2(sombra * 0.4, prof + sombra * 0.6), r.size), ch), Color(0, 0, 0, 0.2 * cor.a))
		if w > 0:
			_poly(ci, _pts_chanfro(Rect2(r.position + Vector2(0, prof), r.size), ch), _ca(borda, cor.a))
			_poly(ci, _pts_chanfro(Rect2(r.position + Vector2(w, prof * 0.5 + w * 0.2), r.size - Vector2(w * 2, w * 2)), max(0.0, ch - w * 0.42)),
				Color(cor.r * 0.62, cor.g * 0.62, cor.b * 0.66, cor.a))
	var dentro := _pts_chanfro(r.grow(-w), max(0.0, ch - w * 0.42))
	if w <= 0:
		_poly(ci, _pts_chanfro(r, ch), cor)
	elif cor.a > 0.99 and borda.a > 0.99:
		_poly(ci, _pts_chanfro(r, ch), borda)
		_poly(ci, dentro, cor)
	else:
		# transparente (aparecendo): fundo e borda separados
		_poly(ci, dentro, cor)
		var anel := _pts_chanfro(r.grow(-w * 0.5), max(0.0, ch - w * 0.21))
		anel.append(anel[0])
		ci.draw_polyline(anel, borda, float(w), AA)
	if w > 0 and r.size.y > w * 6:
		# faixa clara logo abaixo da borda de cima
		var ri := r.grow(-w)
		var c2: float = max(0.0, ch - w * 0.42)
		var hf: float = min(ri.size.y * 0.22, 9.0 + w)
		var f := PoolVector2Array([ri.position + Vector2(c2, 0), Vector2(ri.end.x - c2, ri.position.y),
			Vector2(ri.end.x - max(0.0, c2 - hf), ri.position.y + min(hf, c2)), Vector2(ri.position.x + max(0.0, c2 - hf), ri.position.y + min(hf, c2))])
		if c2 < hf:
			f = PoolVector2Array([ri.position + Vector2(c2, 0), Vector2(ri.end.x - c2, ri.position.y), Vector2(ri.end.x, ri.position.y + c2),
				Vector2(ri.end.x, ri.position.y + hf), Vector2(ri.position.x, ri.position.y + hf), Vector2(ri.position.x, ri.position.y + c2)])
		_poly(ci, f, Color(1, 1, 1, 0.22 * cor.a))


## texto com o meio das maiusculas em pos.y. alinh: -1 esquerda, 0 centro, 1 direita
func _txt(ci: CanvasItem, nome: String, tam: int, pos: Vector2, s: String, cor: Color, alinh: int = 0, contorno: int = 0) -> void:
	var f := _f(nome, tam, contorno)
	var x := pos.x
	if alinh != -1:
		var w := f.get_string_size(s).x
		x -= w if alinh == 1 else w * 0.5
	ci.draw_string(f, Vector2(x, pos.y + tam * 0.36), s, cor)


## texto com contorno desenhado a mao (funciona com transparencia)
func _txt_fx(ci: CanvasItem, nome: String, tam: int, pos: Vector2, s: String, cor: Color, borda: Color, w: float, alinh: int = 0) -> void:
	# volume: camadas escuras descendo (letra 3D)
	var prof := int(max(2.0, tam * 0.09))
	var i := prof
	while i > 0:
		_txt(ci, nome, tam, pos + Vector2(0, i), s, borda, alinh, int(w))
		i -= 2
	for k in 8:
		var a = TAU * k / 8.0
		_txt(ci, nome, tam, pos + Vector2(cos(a), sin(a)) * w, s, borda, alinh)
	_txt(ci, nome, tam, pos, s, cor, alinh)


func _larg(nome: String, tam: int, s: String, contorno: int = 0) -> float:
	return _f(nome, tam, contorno).get_string_size(s).x


## maior tamanho (ate tam) em que o texto cabe na largura
func _cabe(nome: String, tam: int, s: String, larg_max: float) -> int:
	var tt := tam
	while tt > 16 and _larg(nome, tt, s) > larg_max:
		tt -= 2
	return tt


# =============================================================================
#  3D: QUALIDADE DA IMAGEM
# =============================================================================
#  O jogo e 3D com formas facetadas (poucos lados, cada face com a sua luz):
#  fica definido e leve. TV BOX: luz por vertice, sem sombra. PC: imagem
#  maior reduzida (bordas lisas), sombras de verdade e brilho na lava.

func qualidade_real() -> String:
	var q := str(cfg.qualidade)
	if q == "auto":
		if OS.get_name() in ["Android", "iOS", "HTML5"]:
			q = "leve" if bool(cfg.auto_leve) else "tvbox"
		else:
			q = "tvbox" if bool(cfg.auto_leve) else "pc"
	return q


## AUTOMATICA: mede os quadros na vitrine; abaixo de ~38 por segundo desce um
## nivel (TV BOX -> TV BOX LEVE, PC -> TV BOX) e grava
var _med_n := 0
var _med_soma := 0.0

func _medir_auto(delta: float) -> void:
	if cfg.qualidade != "auto" or bool(cfg.auto_leve) or autoteste:
		return
	if estado != VITRINE or t < 6.0 or menu_aberto:
		return
	_med_n += 1
	_med_soma += delta
	if _med_n >= 240:
		if _med_soma / _med_n > 1.0 / 38.0:
			cfg.auto_leve = true
			_salvar_cfg()
			get_tree().reload_current_scene()
		_med_n = 0
		_med_soma = 0.0


func _definir_perfil() -> void:
	var q := qualidade_real()
	perfil = PERFIS[q].duplicate()
	perfil["nome"] = q


## no PC o 3D e desenhado maior e reduzido com media de 4 pontos (bordas
## lisas); na TV BOX LEVE, menor
func _preparar_tela3d() -> void:
	# antisserrilhado (FXAA): bordas lisas, sem pixel quebrado
	get_viewport().fxaa = bool(perfil.fxaa)
	if abs(float(perfil.escala) - 1.0) < 0.01:
		return
	get_viewport().fxaa = false
	vp3d = Viewport.new()
	vp3d.render_target_v_flip = true
	vp3d.render_target_update_mode = Viewport.UPDATE_ALWAYS
	vp3d.usage = Viewport.USAGE_3D
	vp3d.gui_disable_input = true
	vp3d.shadow_atlas_size = 0
	vp3d.fxaa = bool(perfil.fxaa)
	add_child(vp3d)
	remove_child(camera)
	vp3d.add_child(camera)
	camera.current = true
	var atras := CanvasLayer.new()
	atras.layer = -1
	add_child(atras)
	tela3d = TextureRect.new()
	tela3d.expand = true
	tela3d.stretch_mode = TextureRect.STRETCH_SCALE
	tela3d.rect_size = Vector2(W, H)
	tela3d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela3d.texture = vp3d.get_texture()
	if float(perfil.escala) > 1.0:
		var sm := ShaderMaterial.new()
		sm.shader = Shader.new()
		sm.shader.code = SHADER_REDUZ
		tela3d.material = sm
	atras.add_child(tela3d)
	get_viewport().connect("size_changed", self, "_ajustar_tela3d")
	_ajustar_tela3d()


func _ajustar_tela3d() -> void:
	if vp3d == null:
		return
	var real := get_viewport().size
	if real.x < 8.0 or real.y < 8.0:
		real = Vector2(W, H)
	var alvo: Vector2 = real * float(perfil.escala)
	if alvo.x > 3840.0:
		alvo *= 3840.0 / alvo.x
	vp3d.size = Vector2(round(alvo.x), round(alvo.y))
	vp3d.get_texture().flags = Texture.FLAG_FILTER
	if tela3d.material:
		tela3d.material.set_shader_param("passo", Vector2(0.25, 0.25) / real)


## ponto 3D -> ponto da tela (1920 x 1080)
func _tela(p: Vector3) -> Vector2:
	if camera == null or camera.is_position_behind(p):
		return Vector2(-999, -999)
	var q := camera.unproject_position(p)
	if vp3d != null:
		q *= Vector2(W, H) / vp3d.size
	return q


# =============================================================================
#  3D: MONTADOR DE MALHAS FACETADAS
# =============================================================================
#  Cada forma vira triangulos soltos: cada face tem a sua propria normal (luz
#  dura, facetada). A normal "suave" (do centro da forma para fora) vai no
#  TANGENT: o contorno preto cresce por ela sem abrir rachaduras. Ela tambem
#  vira os triangulos para fora sozinha.

var _mv := PoolVector3Array()
var _ms := PoolVector3Array()
var _mc := PoolColorArray()
var _suave := false        # true: a peca fica lisa (normais suaves, sem facetas)


func _mb_ini() -> void:
	_mv = PoolVector3Array()
	_ms = PoolVector3Array()
	_mc = PoolColorArray()


## f = [pontos, indices, normais suaves (ou null = do centro da forma)]
## alfa_h > 0: o alfa da cor vai de 0 (no pe) a 1 (na altura alfa_h): balanco das plantas
func _mb_add(f: Array, xf: Transform, cor: Color, varia: float = 0.0, rng: RandomNumberGenerator = null, alfa_h: float = 0.0, alfa_y0: float = 0.0) -> void:
	var vs: PoolVector3Array = f[0]
	var ids: PoolIntArray = f[1]
	var ns = f[2]
	var nb := xf.basis.inverse().transposed()
	var k := 0
	while k + 2 < ids.size():
		var c := cor
		if varia > 0.0 and rng != null:
			var dv := rng.randf_range(-varia, varia)
			c = c.lightened(dv) if dv > 0.0 else c.darkened(-dv)
		for j in 3:
			var v: Vector3 = vs[ids[k + j]]
			var vw: Vector3 = xf.xform(v)
			_mv.append(vw)
			var n: Vector3 = v
			if ns != null:
				n = ns[ids[k + j]]
			if n.length_squared() < 0.000001:
				n = Vector3.UP
			# normal com tamanho 2 = "peca lisa" (o _mb_fim usa a normal suave)
			_ms.append(nb.xform(n).normalized() * (2.0 if _suave else 1.0))
			var cc := c
			if alfa_h > 0.0:
				cc.a = clamp((vw.y - alfa_y0) / alfa_h, 0.0, 1.0)
			_mc.append(cc)
		k += 3


## um triangulo solto (chao, folhas)
func _mb_tri(a: Vector3, b: Vector3, c: Vector3, cor: Color, n: Vector3) -> void:
	_mv.append(a)
	_mv.append(b)
	_mv.append(c)
	for j in 3:
		_ms.append(n)
		_mc.append(cor)


func _mb_fim() -> ArrayMesh:
	var n := _mv.size()
	var i := 0
	while i + 2 < n:
		var p0: Vector3 = _mv[i]
		var p1: Vector3 = _mv[i + 1]
		var p2: Vector3 = _mv[i + 2]
		var fn: Vector3 = (p2 - p0).cross(p1 - p0)
		var sn: Vector3 = _ms[i] + _ms[i + 1] + _ms[i + 2]
		if fn.dot(sn) < 0.0:
			# triangulo virado para dentro: troca a ordem
			_mv[i + 1] = p2
			_mv[i + 2] = p1
			var sm: Vector3 = _ms[i + 1]
			_ms[i + 1] = _ms[i + 2]
			_ms[i + 2] = sm
			var cm: Color = _mc[i + 1]
			_mc[i + 1] = _mc[i + 2]
			_mc[i + 2] = cm
		i += 3
	# monta a malha com indices: nas pecas lisas, o ponto que se repete
	# (mesma posicao, normal e cor) e guardado uma vez so (a placa calcula menos)
	var ov := PoolVector3Array()
	var on := PoolVector3Array()
	var oc := PoolColorArray()
	var ot := PoolRealArray()
	var oi := PoolIntArray()
	var mapa := {}
	i = 0
	while i + 2 < n:
		var p0: Vector3 = _mv[i]
		var fn: Vector3 = (_mv[i + 2] - p0).cross(_mv[i + 1] - p0).normalized()
		for j in 3:
			var v: Vector3 = _mv[i + j]
			var q: Vector3 = _ms[i + j]
			var lisa := q.length_squared() > 2.0
			q = q.normalized()
			var cor: Color = _mc[i + j]
			if lisa:
				var chave := [v, q, cor]
				if mapa.has(chave):
					oi.append(mapa[chave])
					continue
				mapa[chave] = ov.size()
			oi.append(ov.size())
			ov.append(v)
			on.append(q if lisa else fn)
			oc.append(cor)
			ot.append_array(PoolRealArray([q.x, q.y, q.z, 1.0]))
		i += 3
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = ov
	a[Mesh.ARRAY_NORMAL] = on
	a[Mesh.ARRAY_TANGENT] = ot
	a[Mesh.ARRAY_COLOR] = oc
	a[Mesh.ARRAY_INDEX] = oi
	var m := ArrayMesh.new()
	if n > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mb_ini()
	return m


func _xf(pos: Vector3, rot: Vector3 = Vector3.ZERO, esc: Vector3 = Vector3.ONE) -> Transform:
	return Transform(Basis(rot) * Basis().scaled(esc), pos)


## base com o eixo Y apontando para d
func _base_y(d: Vector3) -> Basis:
	var y := d.normalized()
	var x := Vector3.RIGHT if abs(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.BACK
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	return Basis(x, y, z)


## superficie de revolucao com poucos lados. perfil: Vector2(raio, altura)
func _torno(pf: Array, lados: int, giro: float = 0.0) -> Array:
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var idx := PoolIntArray()
	var np := pf.size()
	var y0 := 1e9
	var y1 := -1e9
	for p in pf:
		y0 = min(y0, p.y)
		y1 = max(y1, p.y)
	var ym := (y0 + y1) * 0.5
	var n2s := []
	if _suave:
		# normal de cada ponto do perfil (lado de fora pelo sentido do contorno)
		var area := 0.0
		for i in np:
			var pa: Vector2 = pf[i]
			var pb: Vector2 = pf[(i + 1) % np]
			area += pa.x * pb.y - pb.x * pa.y
		var sg := 1.0 if area >= 0.0 else -1.0
		for i in np:
			var p0: Vector2 = pf[int(max(i - 1, 0))]
			var p1: Vector2 = pf[int(min(i + 1, np - 1))]
			var tg := p1 - p0
			var n2 := Vector2(tg.y, -tg.x) * sg
			var pp: Vector2 = pf[i]
			if pp.x < 0.0001:
				n2 = Vector2(0, 1.0 if n2.y >= 0.0 else -1.0)
			n2s.append(n2.normalized())
	for j in lados:
		var a = giro + TAU * j / lados
		var sa = sin(a)
		var ca = cos(a)
		for i in np:
			var p: Vector2 = pf[i]
			var q := Vector3(p.x * sa, p.y, p.x * ca)
			v.append(q)
			if _suave:
				var n2: Vector2 = n2s[i]
				n.append(Vector3(n2.x * sa, n2.y, n2.x * ca))
			else:
				n.append(q - Vector3(0, ym, 0))
	for j in lados:
		var jn: int = (j + 1) % lados
		for i in np - 1:
			var a0: int = j * np + i
			var b0: int = jn * np + i
			if pf[i].x > 0.0001:
				idx.append_array(PoolIntArray([a0, a0 + 1, b0]))
			if pf[i + 1].x > 0.0001:
				idx.append_array(PoolIntArray([a0 + 1, b0 + 1, b0]))
	return [v, idx, n]


## caixa de quinas cortadas (octogono deitado de pe), tam = largura, altura, fundura
func _bloco(tam: Vector3, ch: float = 0.2, lados: int = 8) -> Array:
	var c: float = clamp(ch, 0.0, 0.45)
	var pf := [Vector2(0, -0.5), Vector2(0.5 - c, -0.5), Vector2(0.5, -0.5 + c), Vector2(0.5, 0.5 - c),
		Vector2(0.5 - c, 0.5), Vector2(0, 0.5)]
	var f := _torno(pf, lados, PI / lados)
	var k: float = 1.0 / cos(PI / lados)
	var vs: PoolVector3Array = f[0]
	for i in vs.size():
		var q: Vector3 = vs[i]
		vs[i] = Vector3(q.x * k * tam.x, q.y * tam.y, q.z * k * tam.z)
	return [vs, f[1], f[2]]


func _bola(r: float, aneis: int = 3, lados: int = 7, giro: float = 0.3) -> Array:
	var p := []
	for i in aneis + 1:
		var a = -PI / 2 + PI * i / aneis
		p.append(Vector2(cos(a) * r, sin(a) * r))
	p[0].x = 0.0
	p[aneis].x = 0.0
	return _torno(p, lados, giro)


## bola com a face da frente (+Z) inteira, raios diferentes em x, y, z
func _ovo(pos: Vector3, raios: Vector3, aneis: int = 5, lados: int = 12, rot: Vector3 = Vector3.ZERO) -> Array:
	var f := _bola(1.0, aneis, lados, PI / lados)
	var xf := _xf(pos, rot, raios)
	var vs: PoolVector3Array = f[0]
	var ns: PoolVector3Array = f[2]
	var nb := xf.basis.inverse().transposed()
	for i in vs.size():
		vs[i] = xf.xform(vs[i])
		ns[i] = nb.xform(ns[i]).normalized()
	return [vs, f[1], ns]


func _cone(r: float, h: float, lados: int = 5) -> Array:
	return _torno([Vector2(0, 0), Vector2(r, 0), Vector2(0, h)], lados, 0.2)


## tronco de cone de a ate b
func _seg(a: Vector3, b: Vector3, r0: float, r1: float, lados: int = 6) -> Array:
	var d := b - a
	var f := _torno([Vector2(0, 0), Vector2(r0, 0), Vector2(r1, d.length()), Vector2(0, d.length())], lados, 0.4)
	var xf := Transform(_base_y(d), a)
	var vs: PoolVector3Array = f[0]
	var ns: PoolVector3Array = f[2]
	for i in vs.size():
		vs[i] = xf.xform(vs[i])
		ns[i] = xf.basis.xform(ns[i])
	return [vs, f[1], ns]


## capsula (tubo de pontas redondas) de a ate b
func _capsula(a: Vector3, b: Vector3, r0: float, r1: float, lados: int = 12, aneis: int = 3) -> Array:
	var d := b - a
	var L := d.length()
	var pf := []
	for i in aneis + 1:
		var an: float = -PI / 2 + (PI / 2) * i / aneis
		pf.append(Vector2(cos(an) * r0, sin(an) * r0))
	for i in aneis + 1:
		var an: float = (PI / 2) * i / aneis
		pf.append(Vector2(cos(an) * r1, L + sin(an) * r1))
	pf[0].x = 0.0
	pf[pf.size() - 1].x = 0.0
	var f := _torno(pf, lados, 0.4)
	var xf := Transform(_base_y(d), a)
	var vs: PoolVector3Array = f[0]
	var ns: PoolVector3Array = f[2]
	for i in vs.size():
		vs[i] = xf.xform(vs[i])
		ns[i] = xf.basis.xform(ns[i])
	return [vs, f[1], ns]


## gota de ponta redonda (espinho fofo, cristinha, chifrinho)
func _gota(r: float, h: float, lados: int = 12, ponta: float = 0.25) -> Array:
	return _torno([Vector2(0, -r * 0.3), Vector2(r, 0.0), Vector2(r * 0.9, h * 0.32), Vector2(r * 0.55, h * 0.66),
		Vector2(r * ponta, h * 0.93), Vector2(0, h)], _q(lados), 0.0)


## quantos lados / aneis conforme a qualidade (a TV Box leva menos)
func _q(n: int) -> int:
	return int(max(4, round(n * float(perfil.get("det", 1.0)))))


## icosaedro (pedras, moitas, fumaca); jit deixa torto
func _icosa(r: float, jit: float = 0.0, rng: RandomNumberGenerator = null) -> Array:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var base := [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g),
		Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var v := PoolVector3Array()
	for p in base:
		var q: Vector3 = p.normalized() * r
		if jit > 0.0 and rng != null:
			q *= 1.0 + rng.randf_range(-jit, jit)
		v.append(q)
	var faces := PoolIntArray([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
	return [v, faces, null]


## poligono (no plano XY) com espessura em Z
func _chapa(pol: Array, esp: float) -> Array:
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var idx := PoolIntArray()
	var c := Vector2.ZERO
	for p in pol:
		c += p
	c /= pol.size()
	var np := pol.size()
	for lado in [1.0, -1.0]:
		var z = esp * 0.5 * lado
		var c0 := v.size()
		v.append(Vector3(c.x, c.y, z))
		n.append(Vector3(0, 0, lado))
		for p in pol:
			v.append(Vector3(p.x, p.y, z))
			n.append(Vector3(p.x - c.x, p.y - c.y, lado * 6.0))
		for k in np:
			idx.append_array(PoolIntArray([c0, c0 + 1 + k, c0 + 1 + (k + 1) % np]))
	for k in np:
		var a: int = 1 + k
		var b: int = 1 + (k + 1) % np
		var a2 := a + np + 1
		var b2 := b + np + 1
		idx.append_array(PoolIntArray([a, b, a2, b, b2, a2]))
	return [v, idx, n]


func _estrela_pol(r1: float, r2: float, pontas: int = 5) -> Array:
	var p := []
	for k in pontas * 2:
		var r := r1 if k % 2 == 0 else r2
		var a = PI / 2 + PI * k / pontas
		p.append(Vector2(cos(a) * r, sin(a) * r))
	return p


func _mi(pai: Node, malha: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance:
	var mi := MeshInstance.new()
	mi.mesh = malha
	mi.material_override = mat
	mi.translation = pos
	pai.add_child(mi)
	return mi


func _sem_sombra(g: GeometryInstance) -> GeometryInstance:
	g.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	return g


# =============================================================================
#  3D: MATERIAIS
# =============================================================================

## personagens: luz dura (desenho animado) em cada face; flash branco na pancada;
## dentro da toca vai escurecendo
const SHADER_TOON := """shader_type spatial;
render_mode specular_disabled;
uniform vec4 tom : hint_color = vec4(1.0);
uniform float flash = 0.0;
uniform float chao = -50.0;
uniform float suave = 0.0;
varying float alt;
void vertex() { alt = (WORLD_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	vec3 c = COLOR.rgb * tom.rgb;
	c *= mix(0.18, 1.0, clamp((alt - chao + 0.9) / 0.9, 0.0, 1.0));
	ALBEDO = mix(c, vec3(1.0, 0.97, 0.88), flash);
	// luz de borda: o boneco fica fofinho e destacado do fundo
	float borda = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = ALBEDO * smoothstep(0.55, 1.0, borda) * 0.2 * suave;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	float sombra = clamp(dot(ATTENUATION, vec3(0.3333)), 0.0, 1.0);
	float aceso = mix(smoothstep(0.0, 0.04, nl), smoothstep(-0.12, 0.35, nl), suave) * sombra;
	// a cor da luz chega multiplicada por PI
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (0.2 + 0.5 * aceso + 0.1 * clamp(nl, 0.0, 1.0)) * 0.3183;
	// brilhinho de brinquedo de vinil
	vec3 h = normalize(LIGHT + VIEW);
	DIFFUSE_LIGHT += LIGHT_COLOR * smoothstep(0.88, 0.97, dot(NORMAL, h)) * suave * aceso * 0.09;
}
"""

## contorno preto: a malha cresce pela normal suave (guardada no TANGENT)
const SHADER_CONTORNO := """shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float grossura = 0.024;
void vertex() { VERTEX += TANGENT * grossura; }
void fragment() { ALBEDO = vec3(0.13, 0.08, 0.14); }
"""

## plantas: balancam com o vento (o alfa da cor diz quanto)
const SHADER_PLANTA := """shader_type spatial;
render_mode specular_disabled, cull_disabled%s;
void vertex() {
	vec3 w = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float f = w.x * 0.37 + w.z * 0.23;
	VERTEX.x += sin(TIME * 1.7 + f) * COLOR.a * 0.11;
	VERTEX.z += cos(TIME * 1.3 + f * 1.3) * COLOR.a * 0.07;
}
void fragment() { ALBEDO = COLOR.rgb; }
"""

## agua da lagoa: brilho que anda devagar pelas faces
const SHADER_AGUA := """shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 w;
void vertex() { w = (WORLD_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float b = sin(TIME * 1.6 + w.x * 2.3 + w.z * 1.1) * sin(TIME * 1.1 - w.z * 2.7 + w.x * 0.6);
	ALBEDO = COLOR.rgb * (0.94 + 0.1 * b) + vec3(0.06) * smoothstep(0.6, 0.95, b);
}
"""

## reduz a tela 3D grande (supersample) com a media de 4 pontos por pixel
const SHADER_REDUZ := """shader_type canvas_item;
uniform vec2 passo = vec2(0.0001);
void fragment() {
	vec4 c = texture(TEXTURE, UV + vec2(-passo.x, -passo.y));
	c += texture(TEXTURE, UV + vec2(passo.x, -passo.y));
	c += texture(TEXTURE, UV + vec2(-passo.x, passo.y));
	c += texture(TEXTURE, UV + vec2(passo.x, passo.y));
	COLOR = vec4(c.rgb * 0.25, 1.0);
}
"""


func _montar_materiais() -> void:
	var sh := Shader.new()
	sh.code = SHADER_TOON
	mat_toon = ShaderMaterial.new()
	mat_toon.shader = sh
	var sc := Shader.new()
	sc.code = SHADER_CONTORNO
	mat_contorno = ShaderMaterial.new()
	mat_contorno.shader = sc
	mat_toon.next_pass = mat_contorno
	mat_liso = ShaderMaterial.new()
	mat_liso.shader = sh
	mat_cena = SpatialMaterial.new()
	mat_cena.vertex_color_use_as_albedo = true
	mat_cena.flags_vertex_lighting = not perfil.luz_pixel
	mat_cena.roughness = 1.0
	mat_cena.metallic_specular = 0.0
	var sp := Shader.new()
	sp.code = SHADER_PLANTA % ("" if perfil.luz_pixel else ", vertex_lighting")
	mat_planta = ShaderMaterial.new()
	mat_planta.shader = sp
	mat_escuro = SpatialMaterial.new()
	mat_escuro.flags_unshaded = true
	mat_escuro.vertex_color_use_as_albedo = true
	mat_escuro.params_cull_mode = SpatialMaterial.CULL_DISABLED
	mat_brilho = SpatialMaterial.new()
	mat_brilho.flags_unshaded = true
	mat_brilho.vertex_color_use_as_albedo = true
	# sombras redondas e lisas (centro escuro, borda some)
	mat_sombra = SpatialMaterial.new()
	mat_sombra.flags_unshaded = true
	mat_sombra.flags_transparent = true
	mat_sombra.vertex_color_use_as_albedo = true
	mat_sombra.flags_do_not_receive_shadows = true
	var sl := Shader.new()
	sl.code = SHADER_AGUA
	mat_agua = ShaderMaterial.new()
	mat_agua.shader = sl


# =============================================================================
#  3D: O MUNDO (luz, camera, vulcao, brontossauro, pterodatilos, martelos)
# =============================================================================

const C_NEBLINA := Color("#8FD8FF")
const ALT_BEIRA := 0.34          # altura da beirada das tocas


func _montar_mundo3d() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = C_NEBLINA
	env.ambient_light_color = Color("#FFFFFF")
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_color = C_NEBLINA
	env.fog_depth_begin = 34.0
	env.fog_depth_end = 95.0
	env.fog_depth_curve = 1.5
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)
	luz = DirectionalLight.new()
	luz.rotation_degrees = Vector3(-54, -30, 0)
	luz.light_color = Color("#FFF7EA")
	luz.light_energy = 0.72
	# sem sombra de mapa (fica serrilhada): as sombras sao manchas lisas no chao
	luz.shadow_enabled = false
	add_child(luz)
	camera = Camera.new()
	camera.fov = 42.0
	camera.near = 0.5
	camera.far = 110.0
	add_child(camera)
	camera.current = true
	cena3d = Spatial.new()
	cena3d.name = "Cenario"
	add_child(cena3d)
	_montar_bronto()
	for k in 2:
		_montar_ptero(k)
	_montar_martelos()


## lagoa: agua facetada (brilho andando), pedras em volta, taboas e folhas
func _montar_lagoa(c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var y := _altura(c) + 0.06
	var n := 11
	var borda := []
	for k in n:
		var a = TAU * k / n
		var rr := r * rng.randf_range(0.82, 1.1)
		borda.append(Vector2(c.x + cos(a) * rr * 1.25, c.y + sin(a) * rr * 0.9))
	_mb_ini()
	var fundo := Color("#139CF0")
	var meio := Color("#2EBBFF")
	var raso := Color("#8EE3FF")
	var cv := Vector3(c.x, y, c.y)
	for k in n:
		var a: Vector2 = borda[k]
		var b: Vector2 = borda[(k + 1) % n]
		var a1 := c.linear_interpolate(a, 0.55)
		var b1 := c.linear_interpolate(b, 0.55)
		var a2 := c.linear_interpolate(a, 0.86)
		var b2 := c.linear_interpolate(b, 0.86)
		var va := Vector3(a.x, y, a.y)
		var vb := Vector3(b.x, y, b.y)
		var va1 := Vector3(a1.x, y, a1.y)
		var vb1 := Vector3(b1.x, y, b1.y)
		var va2 := Vector3(a2.x, y, a2.y)
		var vb2 := Vector3(b2.x, y, b2.y)
		_mv.append_array(PoolVector3Array([cv, va1, vb1, va1, va2, vb2, va1, vb2, vb1, va2, va, vb, va2, vb, vb2]))
		_mc.append_array(PoolColorArray([fundo, meio, meio, meio, meio, meio, meio, meio, meio, meio, raso, raso, meio, raso, meio]))
		for q in 15:
			_ms.append(Vector3.UP)
	_sem_sombra(_mi(no_campo, _mb_fim(), mat_agua))
	_mb_ini()
	for k in n:
		var a: Vector2 = borda[k]
		var b: Vector2 = borda[(k + 1) % n]
		for q in 2:
			var p: Vector2 = a.linear_interpolate(b, 0.25 + q * 0.5)
			var rr := rng.randf_range(0.16, 0.3)
			_mb_add(_icosa(rr, 0.25, rng), _xf(Vector3(p.x, y + rr * 0.1, p.y), Vector3(rng.randf(), rng.randf(), 0), Vector3(1.2, 0.7, 1.0)),
				C_PEDRA, 0.04, rng)
	# folhas boiando (com uma flor)
	for k in 4:
		var a := rng.randf_range(0, TAU)
		var p := c + Vector2(cos(a) * 1.2, sin(a) * 0.8) * r * rng.randf_range(0.2, 0.6)
		var pol := []
		for j in 7:
			var aa = 0.5 + TAU * j / 8.0
			pol.append(Vector2(cos(aa), sin(aa)) * 0.28)
		pol.append(Vector2.ZERO)
		_mb_add(_chapa(pol, 0.03), _xf(Vector3(p.x, y + 0.02, p.y), Vector3(PI * 0.5, rng.randf_range(0, TAU), 0)), Color("#3FCB45"))
		if k == 0:
			_mb_add(_cone(0.1, 0.12, 5), _xf(Vector3(p.x, y + 0.04, p.y)), Color("#FF8FC0"))
	_mi(no_campo, _mb_fim(), mat_cena)
	# taboas na beira (entram nas plantas que balancam)
	_mb_ini()
	for k in 7:
		var b: Vector2 = borda[(k * 3) % n]
		var p := c.linear_interpolate(b, 1.02)
		var h := rng.randf_range(0.9, 1.4)
		var base := Vector3(p.x, y - 0.05, p.y)
		var cor := Color("#4E8F3A")
		_mb_add(_seg(base, base + Vector3(0, h, 0), 0.025, 0.02, 4), Transform(), cor, 0.0, null, h * 1.6, base.y)
		_mb_add(_seg(base + Vector3(0, h * 0.72, 0), base + Vector3(0, h * 0.92, 0), 0.06, 0.06, 5), Transform(), Color("#7A4A26"), 0.0, null, h * 1.6, base.y)
	_sem_sombra(_mi(no_campo, _mb_fim(), mat_planta))


## raio do perfil numa altura
func _raio_perfil(pf: Array, y: float) -> float:
	for i in pf.size() - 1:
		var a: Vector2 = pf[i]
		var b: Vector2 = pf[i + 1]
		if y >= min(a.y, b.y) and y <= max(a.y, b.y) and abs(b.y - a.y) > 0.0001:
			return lerp(a.x, b.x, (y - a.y) / (b.y - a.y))
	return 0.0


## brontossauro passeando la no fundo (pernas, pescoco e rabo mexem)
func _montar_bronto() -> void:
	var raiz := Spatial.new()
	cena3d.add_child(raiz)
	var cor := Color("#3FCFA8")
	var esc := Color("#FFB23F")
	var bar := Color("#D8FFE9")
	_suave = true
	_mb_ini()
	_mb_add(_bola(1.0, 10, 20), _xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.9, 1.05, 1.05)), cor)
	_mb_add(_bola(1.0, 6, 16), _xf(Vector3(0.1, -0.35, 0), Vector3.ZERO, Vector3(1.5, 0.65, 0.9)), bar)
	for k in 4:
		_mb_add(_gota(0.24, 0.42, 10, 0.3), _xf(Vector3(-1.0 + k * 0.6, 0.98, 0), Vector3(0, 0, -0.1)), esc)
	for q in [Vector3(0.6, 0.5, 0.82), Vector3(-0.4, 0.7, 0.75), Vector3(-0.9, 0.2, 0.9), Vector3(0.3, 0.75, -0.7), Vector3(-0.6, 0.4, -0.85)]:
		_mb_add(_ovo(q, Vector3(0.22, 0.18, 0.06), 2, 8, Vector3(0, atan2(q.x, q.z), 0)), Transform(), cor.darkened(0.15))
	_mb_add(_seg(Vector3(-1.6, 0.1, 0), Vector3(-4.4, -0.5, 0), 0.6, 0.06, 14), Transform(), cor)
	_sem_sombra(_mi(raiz, _mb_fim(), mat_toon))
	var pesc := Spatial.new()
	pesc.translation = Vector3(1.4, 0.4, 0)
	raiz.add_child(pesc)
	_mb_ini()
	_mb_add(_seg(Vector3.ZERO, Vector3(1.4, 2.9, 0), 0.5, 0.26, 14), Transform(), cor)
	_mb_add(_bola(1.0, 8, 16), _xf(Vector3(1.75, 3.05, 0), Vector3(0, 0, -0.2), Vector3(0.48, 0.3, 0.3)), cor)
	for lz in [-1.0, 1.0]:
		_mb_add(_bola(1.0, 3, 8), _xf(Vector3(1.86, 3.16, lz * 0.2), Vector3.ZERO, Vector3(0.11, 0.12, 0.07)), Color(1, 1, 1))
		_mb_add(_bola(1.0, 2, 6), _xf(Vector3(1.9, 3.15, lz * 0.255), Vector3.ZERO, Vector3(0.06, 0.07, 0.03)), C_TINTA)
		_mb_add(_bola(1.0, 2, 6), _xf(Vector3(1.98, 2.98, lz * 0.2), Vector3.ZERO, Vector3(0.06, 0.035, 0.04)), Color("#FF8FA8"))
	_sem_sombra(_mi(pesc, _mb_fim(), mat_toon))
	_mb_ini()
	_mb_add(_seg(Vector3.ZERO, Vector3(0, -1.9, 0), 0.34, 0.3, 12), Transform(), cor.darkened(0.08))
	var perna := _mb_fim()
	var pernas := []
	for p in [Vector3(1.0, -0.3, 0.5), Vector3(1.0, -0.3, -0.5), Vector3(-1.0, -0.3, 0.5), Vector3(-1.0, -0.3, -0.5)]:
		var piv := Spatial.new()
		piv.translation = p
		raiz.add_child(piv)
		_sem_sombra(_mi(piv, perna, mat_toon))
		pernas.append(piv)
	# o filhote vai atras
	var filhote := Spatial.new()
	raiz.add_child(filhote)
	filhote.translation = Vector3(-6.0, -0.9, 0.8)
	filhote.scale = Vector3.ONE * 0.5
	_mb_ini()
	var cf := Color("#7DE0B8")
	_mb_add(_bola(1.0, 10, 20), _xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.9, 1.05, 1.05)), cf)
	_mb_add(_seg(Vector3(1.4, 0.4, 0), Vector3(2.6, 2.6, 0), 0.5, 0.3, 14), Transform(), cf)
	_mb_add(_bola(1.0, 8, 16), _xf(Vector3(2.9, 2.75, 0), Vector3.ZERO, Vector3(0.55, 0.38, 0.36)), cf)
	for lz in [-1.0, 1.0]:
		_mb_add(_bola(1.0, 3, 8), _xf(Vector3(3.08, 2.88, lz * 0.2), Vector3.ZERO, Vector3(0.15, 0.17, 0.09)), Color(1, 1, 1))
		_mb_add(_bola(1.0, 2, 6), _xf(Vector3(3.14, 2.87, lz * 0.27), Vector3.ZERO, Vector3(0.08, 0.1, 0.04)), C_TINTA)
	for k in 3:
		_mb_add(_gota(0.24, 0.4, 10, 0.3), _xf(Vector3(-0.6 + k * 0.6, 0.98, 0)), Color("#FF8FC8"))
	_mb_add(_seg(Vector3(-1.6, 0.1, 0), Vector3(-3.6, -0.4, 0), 0.6, 0.06, 14), Transform(), cf)
	for p in [Vector3(1.0, -0.3, 0.5), Vector3(-1.0, -0.3, -0.5), Vector3(1.0, -0.3, -0.5), Vector3(-1.0, -0.3, 0.5)]:
		_mb_add(_seg(p, p + Vector3(0, -1.9, 0), 0.34, 0.3, 12), Transform(), cf.darkened(0.06))
	_sem_sombra(_mi(filhote, _mb_fim(), mat_toon))
	raiz.scale = Vector3.ONE * 0.5
	bronto = {"raiz": raiz, "pesc": pesc, "pernas": pernas, "filhote": filhote, "x": -6.0}
	_suave = false


func _montar_ptero(k: int) -> void:
	var raiz := Spatial.new()
	cena3d.add_child(raiz)
	var cor := Color("#FF7A4A") if k == 0 else Color("#A46BFF")
	_mb_ini()
	_mb_add(_bloco(Vector3(0.28, 0.24, 0.95), 0.35), Transform(), cor)
	_mb_add(_bloco(Vector3(0.2, 0.18, 0.5), 0.3), _xf(Vector3(0, 0.12, 0.62), Vector3(-0.2, 0, 0)), cor)
	_mb_add(_cone(0.07, 0.55, 4), _xf(Vector3(0, 0.12, 0.85), Vector3(PI * 0.5, 0, 0)), Color("#FFC24A"))
	_mb_add(_cone(0.06, 0.5, 4), _xf(Vector3(0, 0.22, 0.45), Vector3(-PI * 0.7, 0, 0)), cor.darkened(0.2))
	var corpo := _mb_fim()
	_mi(raiz, corpo, mat_toon)
	var asas := []
	for lado in [-1.0, 1.0]:
		var piv := Spatial.new()
		piv.translation = Vector3(lado * 0.12, 0.05, 0.1)
		raiz.add_child(piv)
		_mb_ini()
		var pol := [Vector2(0, 0.25), Vector2(lado * 1.3, 0.05), Vector2(lado * 1.9, -0.35), Vector2(0, -0.35)]
		var f := _chapa(pol, 0.04)
		# a chapa fica no plano XY: deita a asa (XZ)
		_mb_add(f, _xf(Vector3.ZERO, Vector3(PI * 0.5, 0, 0)), cor.lightened(0.12))
		_mi(piv, _mb_fim(), mat_toon)
		asas.append(piv)
	raiz.scale = Vector3.ONE * 0.62
	pteros.append({"raiz": raiz, "asas": asas, "fase": k * 3.1, "raio": 11.0 - k * 2.0, "alt": 4.6 + k * 0.7})


## martelos 3D (podem estar varios no ar) e as ondas da pancada
const TAM_MARTELO := 1.45

func _montar_martelos() -> void:
	# martelo das cavernas: pedra redonda amarrada com tiras de couro num cabo de osso
	_mb_ini()
	_suave = true
	var osso := Color("#FFF1D2")
	_mb_add(_capsula(Vector3(0.08, 0, 0), Vector3(-1.66, 0, 0), 0.075, 0.085, 12, 2), Transform(), osso)
	for sz in [-1.0, 1.0]:
		_mb_add(_ovo(Vector3(0.12, 0, sz * 0.075), Vector3(0.11, 0.11, 0.11), 6, 12), Transform(), osso)
	# pegada de couro no cabo
	for k in 3:
		_mb_add(_capsula(Vector3(-0.14 - k * 0.13, 0, 0), Vector3(-0.2 - k * 0.13, 0, 0), 0.1, 0.1, 12, 2), Transform(), Color("#D9642A"))
	var hc := Vector3(-1.78, 0, 0)
	_mb_add(_ovo(hc, Vector3(0.38, 0.5, 0.38), 10, 20), Transform(), Color("#9EA6C8"))
	_mb_add(_ovo(hc + Vector3(0.16, 0.2, 0.25), Vector3(0.14, 0.12, 0.05), 4, 10, Vector3(0.4, 0.6, 0)), Transform(), Color("#BEC5E2"))
	_mb_add(_ovo(hc + Vector3(-0.2, -0.22, 0.26), Vector3(0.1, 0.09, 0.04), 4, 10, Vector3(-0.4, -0.6, 0)), Transform(), Color("#BEC5E2"))
	# tiras de couro cruzando a pedra
	for sy in [-1.0, 1.0]:
		var pf := []
		for i in 9:
			var an: float = -PI * 0.5 + TAU * i / 8.0
			pf.append(Vector2(0.36 + 0.03 * cos(an), 0.055 * sin(an)))
		_mb_add(_torno(pf, 20, 0.0), _xf(hc + Vector3(0, sy * 0.17, 0)), Color("#D9642A"))
	_mb_add(_ovo(hc + Vector3(0.38, 0, 0), Vector3(0.08, 0.09, 0.09), 5, 10), Transform(), Color("#B84E1E"))
	_suave = false
	var malha := _mb_fim()
	for k in 4:
		var raiz := Spatial.new()
		add_child(raiz)
		var piv := Spatial.new()
		raiz.add_child(piv)
		_mi(piv, malha, mat_toon).scale = Vector3.ONE * TAM_MARTELO
		raiz.visible = false
		martelos.append({"raiz": raiz, "piv": piv})
	_mb_ini()
	var anel := []
	for k in 14:
		var a0 = TAU * k / 14.0
		var a1 = TAU * (k + 1) / 14.0
		var p0 := Vector3(sin(a0), 0, cos(a0))
		var p1 := Vector3(sin(a1), 0, cos(a1))
		_mb_tri(p0 * 0.8, p0, p1, Color.white, Vector3.UP)
		_mb_tri(p0 * 0.8, p1, p1 * 0.8, Color.white, Vector3.UP)
	var malha_anel := _mb_fim()
	for k in 4:
		var m := SpatialMaterial.new()
		m.flags_unshaded = true
		m.flags_transparent = true
		m.params_cull_mode = SpatialMaterial.CULL_DISABLED
		var mi := _sem_sombra(_mi(self, malha_anel, m))
		mi.visible = false
		ondas.append({"mi": mi, "mat": m, "t0": -9.0})


# =============================================================================
#  3D: O CAMPO (chao facetado com as tocas, plantas, pedras, ninhos)
# =============================================================================

## posicoes das tocas (na ordem de leitura) e a camera de cada arrumacao
## onde ficam as tocas: 3 atras e 2 na frente, encaixadas entre as de tras
func _arrumacao(_qtd: int) -> Dictionary:
	var pos := []
	for col in 3:
		pos.append(Vector3((col - 1) * 3.4, 0, -1.55))
	for col in 2:
		pos.append(Vector3((col - 0.5) * 3.4, 0, 1.55))
	return {"pos": pos, "r": 1.0, "dist": 11.6, "ajuste": -0.25}


var raio_toca := 0.95
var raio_monte := 1.9
var centros_tocas := []
var campo_meia := Vector2(6, 4)
var campo_z := 0.0


func _montar_campo(arr: Dictionary) -> void:
	if no_campo != null:
		remove_child(no_campo)
		no_campo.queue_free()
	no_campo = Spatial.new()
	no_campo.name = "Campo"
	add_child(no_campo)
	raio_toca = arr.r
	raio_monte = raio_toca * 2.05
	centros_tocas = []
	var xmin := 1e9
	var xmax := -1e9
	var zmin := 1e9
	var zmax := -1e9
	for p in arr.pos:
		centros_tocas.append(Vector2(p.x, p.z))
		xmin = min(xmin, p.x)
		xmax = max(xmax, p.x)
		zmin = min(zmin, p.z)
		zmax = max(zmax, p.z)
	campo_meia = Vector2((xmax - xmin) * 0.5 + 2.4, (zmax - zmin) * 0.5 + 2.1)
	campo_z = (zmin + zmax) * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + centros_tocas.size()
	_blobs = []
	# ---- pontos do chao: mais juntos perto das tocas ----
	var pts := PoolVector2Array()
	var z := -46.0
	while z <= 16.0:
		var passo := 0.9
		if z < -12.0 or z > 9.0:
			passo = 2.4
		var x := -34.0
		while x <= 34.0:
			var px := x + rng.randf_range(-0.15, 0.15) * passo
			var pz := z + rng.randf_range(-0.15, 0.15) * passo
			var p := Vector2(px, pz)
			if not _no_monte(p, raio_monte * 1.04) and abs(_clareira(p) - 1.0) > 0.05:
				pts.append(p)
			x += passo if abs(x) < 13.0 else passo * 2.2
		z += passo
	# a beira do terreiro: pontos em cima da linha (a divisa terra / grama fica lisa)
	for k in 110:
		var a: float = TAU * k / 110.0
		var d := Vector2(cos(a) * campo_meia.x, sin(a) * campo_meia.y)
		var r0 := 0.5
		var r1 := 1.6
		for it in 18:
			var rm: float = (r0 + r1) * 0.5
			if _clareira(Vector2(d.x * rm, campo_z + d.y * rm)) < 1.0:
				r0 = rm
			else:
				r1 = rm
		var pb := Vector2(d.x * r0, campo_z + d.y * r0)
		if not _no_monte(pb, raio_monte * 1.04):
			pts.append(pb)
	for c in centros_tocas:
		var aneis := [[raio_toca, 24, 0.0], [raio_toca + 0.18, 24, 0.5], [raio_toca * 1.5, 24, 0.25], [raio_monte, 28, 0.0]]
		for an in aneis:
			for k in int(an[1]):
				var a = TAU * (k + float(an[2])) / float(an[1])
				pts.append(c + Vector2(sin(a), cos(a)) * float(an[0]))
	for q in [Vector2(-40, -50), Vector2(40, -50), Vector2(-40, 20), Vector2(40, 20)]:
		pts.append(q)
	var tri := Geometry.triangulate_delaunay_2d(pts)
	_mb_ini()
	var k := 0
	while k + 2 < tri.size():
		var a: Vector2 = pts[tri[k]]
		var b: Vector2 = pts[tri[k + 1]]
		var c: Vector2 = pts[tri[k + 2]]
		k += 3
		var cen := (a + b + c) / 3.0
		if _na_boca(cen):
			continue
		var cor := _cor_chao(cen)
		_mb_tri(Vector3(a.x, _altura(a), a.y), Vector3(b.x, _altura(b), b.y), Vector3(c.x, _altura(c), c.y), cor, Vector3.UP)
	_sem_sombra(_mi(no_campo, _mb_fim(), mat_cena))
	# ---- o buraco de cada toca: paredes escuras descendo ----
	_mb_ini()
	for c in centros_tocas:
		var cc := Vector3(c.x, 0, c.y)
		var prof := [Vector2(raio_toca, ALT_BEIRA), Vector2(raio_toca * 0.93, -0.35), Vector2(raio_toca * 0.88, -2.9)]
		var cores := [Color("#8A4E22"), Color("#3A1C0A"), Color("#0A0402")]
		for j in 24:
			var a0 = TAU * j / 24.0
			var a1 = TAU * (j + 1) / 24.0
			for i in 2:
				var r0: Vector2 = prof[i]
				var r1: Vector2 = prof[i + 1]
				var p00 := cc + Vector3(sin(a0) * r0.x, r0.y, cos(a0) * r0.x)
				var p01 := cc + Vector3(sin(a1) * r0.x, r0.y, cos(a1) * r0.x)
				var p10 := cc + Vector3(sin(a0) * r1.x, r1.y, cos(a0) * r1.x)
				var p11 := cc + Vector3(sin(a1) * r1.x, r1.y, cos(a1) * r1.x)
				var c0: Color = cores[i]
				var c1: Color = cores[i + 1]
				_mv.append_array(PoolVector3Array([p00, p01, p10, p01, p11, p10]))
				_mc.append_array(PoolColorArray([c0, c0, c1, c0, c1, c1]))
				for q in 6:
					_ms.append(Vector3.UP)
			var b0 := cc + Vector3(sin(a0) * prof[2].x, -2.9, cos(a0) * prof[2].x)
			var b1 := cc + Vector3(sin(a1) * prof[2].x, -2.9, cos(a1) * prof[2].x)
			_mb_tri(cc + Vector3(0, -2.9, 0), b0, b1, Color("#050201"), Vector3.UP)
	_sem_sombra(_mi(no_campo, _mb_fim(), mat_escuro))
	# ---- pedras, plantas, ninhos e ossos ----
	_mb_ini()
	for c in centros_tocas:
		var n_ped := 3 + rng.randi() % 2
		for q in n_ped:
			var a := rng.randf_range(0, TAU)
			if cos(a) > 0.55:
				a += PI * 0.6
			var p: Vector2 = c + Vector2(sin(a), cos(a)) * raio_toca * rng.randf_range(1.35, 1.75)
			var rr := rng.randf_range(0.14, 0.26)
			_mb_add(_icosa(rr, 0.25, rng), _xf(Vector3(p.x, _altura(p) + rr * 0.3, p.y), Vector3(rng.randf(), rng.randf(), 0), Vector3(1.2, 0.75, 1.0)),
				C_PEDRA, 0.04, rng)
			_blob(p, rr * 1.5, 0.22)
	var n_obj := 0
	while n_obj < 60:
		var p := Vector2(rng.randf_range(-15, 15), rng.randf_range(-11, 7))
		var cl := _clareira(p)
		if _no_monte(p, raio_monte * 1.15):
			continue
		n_obj += 1
		var h := _altura(p)
		if cl < 0.95:
			# no terreiro: pedrinhas, ossos e ninhos
			match n_obj % 6:
				0:
					_osso(Vector3(p.x, h + 0.06, p.y), rng.randf_range(0, TAU))
					_blob(p, 0.4, 0.18)
				1:
					_ninho(Vector3(p.x, h, p.y), rng)
					_blob(p, 0.55, 0.25)
				2:
					_pegada(p, rng.randf_range(0, TAU))
				_:
					var rr := rng.randf_range(0.08, 0.18)
					_mb_add(_icosa(rr, 0.25, rng), _xf(Vector3(p.x, h + rr * 0.2, p.y), Vector3(rng.randf(), rng.randf(), 0), Vector3(1.2, 0.7, 1.0)),
						C_PEDRA.lightened(0.08), 0.04, rng)
		else:
			var rr := rng.randf_range(0.25, 0.7)
			_mb_add(_icosa(rr, 0.28, rng), _xf(Vector3(p.x, h + rr * 0.15, p.y), Vector3(rng.randf(), rng.randf(), 0), Vector3(1.3, 0.8, 1.0)),
				C_PEDRA.darkened(0.05), 0.05, rng)
			_blob(p, rr * 1.5, 0.25)
	_mi(no_campo, _mb_fim(), mat_cena)
	# lagoa na lateral direita, com pedras, taboas e folhas boiando
	var pv := Vector2(campo_meia.x + 2.3, campo_z + 0.2)
	_montar_lagoa(pv, 1.7, rng)
	var z_bronto := campo_z - campo_meia.y - 1.2
	# plantas (um so desenho que balanca com o vento)
	_mb_ini()
	var z0 := campo_z - campo_meia.y - 6.0
	var z1 := campo_z + campo_meia.y + 3.0
	var n_pl := int(300 * float(perfil.mato))
	for q in n_pl:
		var p := Vector2(rng.randf_range(-13, 13), rng.randf_range(z0, z1))
		if _clareira(p) < 1.02 or _no_monte(p, raio_monte * 1.1) or _na_lagoa(p, pv, 0.4):
			continue
		var h := _altura(p)
		var r := rng.randf()
		if r < 0.5:
			_tufo(Vector3(p.x, h, p.y), rng)
		elif r < 0.75:
			_flor(Vector3(p.x, h, p.y), rng)
		else:
			_samambaia(Vector3(p.x, h, p.y), rng.randf_range(0.8, 1.4), rng)
	# moitas na beira do terreiro
	var n_mo := 0
	var tent := 0
	while n_mo < int(36 * min(1.2, float(perfil.mato))) and tent < 500:
		tent += 1
		var p := Vector2(rng.randf_range(-13, 13), rng.randf_range(z0, z1))
		var cl := _clareira(p)
		if cl < 1.0 or cl > 2.0 or _no_monte(p, raio_monte * 1.1) or _na_lagoa(p, pv, 0.7) or abs(p.y - z_bronto) < 1.0:
			continue
		n_mo += 1
		var em := rng.randf_range(0.7, 1.25)
		_moita(Vector3(p.x, _altura(p), p.y), em, rng)
		_blob(p, 0.75 * em, 0.3)
	# arvores em volta do terreiro (palmeiras e araucarias)
	var n_arv := 0
	tent = 0
	while n_arv < int(24 * min(1.2, float(perfil.mato))) and tent < 600:
		tent += 1
		var p := Vector2(rng.randf_range(-16, 16), rng.randf_range(z0 - 3.0, z1))
		var cl := _clareira(p)
		if cl < 1.3 or cl > 3.4 or _na_lagoa(p, pv, 1.6) or abs(p.y - z_bronto) < 1.6:
			continue
		if p.y > campo_z + campo_meia.y - 1.0 and abs(p.x) < campo_meia.x + 2.5:
			continue           # nada alto na frente da camera
		n_arv += 1
		var h := _altura(p)
		var ea := rng.randf_range(0.8, 1.12)
		if n_arv % 3 == 0:
			_araucaria(Vector3(p.x, h - 0.1, p.y), ea, rng)
			_blob(p + _desvio_sombra(5.0 * ea), 1.9 * ea, 0.26)
		else:
			_palmeira(Vector3(p.x, h - 0.1, p.y), ea, rng)
			_blob(p + _desvio_sombra(4.0 * ea), 1.7 * ea, 0.24)
	# samambaias grandes na frente (enquadram)
	for lado in [-1.0, 1.0]:
		for q in 3:
			var p := Vector2(lado * (campo_meia.x + 1.2 + q * 1.3), campo_z + campo_meia.y - 0.5 - q * 1.6)
			_samambaia(Vector3(p.x, _altura(p), p.y), 1.6 - q * 0.2, rng)
	_sem_sombra(_mi(no_campo, _mb_fim(), mat_planta))
	# as sombras lisas de tudo, num desenho so
	_mb_ini()
	for bl in _blobs:
		_mancha(bl[0], bl[1], bl[2])
	_sem_sombra(_mi(no_campo, _mb_fim(), mat_sombra))


func _na_lagoa(p: Vector2, c: Vector2, folga: float) -> bool:
	var q := (p - c) / Vector2(1.25, 0.9)
	return q.length() < 1.7 * 1.1 + folga


## dentro da boca de alguma toca (ali nao tem chao)
func _na_boca(p: Vector2) -> bool:
	for c in centros_tocas:
		if p.distance_to(c) < raio_toca * 0.97:
			return true
	return false


func _no_monte(p: Vector2, r: float) -> bool:
	for c in centros_tocas:
		if p.distance_to(c) < r:
			return true
	return false


## < 1 dentro do terreiro de terra onde ficam as tocas
func _clareira(p: Vector2) -> float:
	var q := Vector2(p.x / campo_meia.x, (p.y - campo_z) / campo_meia.y)
	return q.length() + sin(p.x * 1.3 + p.y * 0.7) * 0.06 + sin(p.y * 2.1 - p.x) * 0.04


func _monte(d: float) -> float:
	if d <= raio_toca + 0.18:
		return ALT_BEIRA
	var s: float = clamp((d - raio_toca - 0.18) / (raio_monte - raio_toca - 0.18), 0.0, 1.0)
	return ALT_BEIRA * pow(1.0 - s, 1.7)


func _altura(p: Vector2) -> float:
	var h := 0.0
	# atras do terreiro o chao sobe num morro (a frente e plana)
	var fz: float = max(0.0, (campo_z - campo_meia.y - 1.5) - p.y)
	h += fz * 0.36 + sin(p.x * 0.33) * min(fz, 5.0) * 0.28
	var fx: float = max(0.0, abs(p.x) - campo_meia.x - 4.5)
	h += fx * 0.32
	h += (sin(p.x * 0.9 + p.y * 0.4) + sin(p.y * 1.3 - p.x * 0.5)) * 0.05
	for c in centros_tocas:
		var d: float = p.distance_to(c)
		if d < raio_monte:
			h = max(h, _monte(d))
	return h


const C_PEDRA := Color("#B9B5CC")
const C_AREIA := Color("#FBCB7E")
const C_BEIRA := Color("#FFD99A")
var _blobs := []


## cor do chao: faixas limpas (sem pontinho de cor trocada), variando devagar
func _cor_chao(p: Vector2) -> Color:
	var dmin := 99.0
	for c in centros_tocas:
		dmin = min(dmin, p.distance_to(c))
	var ondula: float = 0.5 + 0.25 * sin(p.x * 0.45 + p.y * 0.3) + 0.25 * sin(p.y * 0.7 - p.x * 0.25)
	if dmin < raio_toca + 0.2:
		return C_BEIRA
	if dmin < raio_monte * 0.97:
		var sm: float = clamp((dmin - raio_toca) / (raio_monte - raio_toca), 0.0, 1.0)
		return Color("#F08A3A").linear_interpolate(Color("#F7AE5C"), sm)
	var cl := _clareira(p)
	if cl < 1.0:
		return C_AREIA.linear_interpolate(Color("#F6BE6C"), ondula)
	var c := Color("#46C93A").linear_interpolate(Color("#6BDA47"), ondula)
	if _altura(p) > 2.6:
		c = c.linear_interpolate(Color("#3FB548"), 0.5)
	return c


## guarda uma sombra redonda (centro, raio, forca) para montar no fim
func _blob(c: Vector2, r: float, forca: float) -> void:
	_blobs.append([c, r, forca])


## a luz vem do alto e de lado: a sombra de coisa alta fica um pouco para o lado
func _desvio_sombra(alto: float) -> Vector2:
	var d := -Basis(Vector3(deg2rad(-54.0), deg2rad(-30.0), 0.0)).z
	return Vector2(d.x, d.z).normalized() * alto * 0.36


## sombra lisa no chao: disco de 18 lados, escuro no meio, some na borda
func _mancha(c: Vector2, r: float, forca: float) -> void:
	var n := 12
	var cor_m := Color(0.08, 0.16, 0.05, forca)
	var cor_b := Color(0.08, 0.16, 0.05, 0.0)
	var meio := Vector3(c.x, _altura(c) + 0.04, c.y)
	for k in n:
		var a0 = TAU * k / n
		var a1 = TAU * (k + 1) / n
		var q0 := c + Vector2(cos(a0), sin(a0)) * r * 0.55
		var q1 := c + Vector2(cos(a1), sin(a1)) * r * 0.55
		var e0 := c + Vector2(cos(a0), sin(a0)) * r
		var e1 := c + Vector2(cos(a1), sin(a1)) * r
		var v0 := Vector3(q0.x, _altura(q0) + 0.04, q0.y)
		var v1 := Vector3(q1.x, _altura(q1) + 0.04, q1.y)
		var w0 := Vector3(e0.x, _altura(e0) + 0.04, e0.y)
		var w1 := Vector3(e1.x, _altura(e1) + 0.04, e1.y)
		_mv.append_array(PoolVector3Array([meio, v0, v1, v0, w0, w1, v0, w1, v1]))
		_mc.append_array(PoolColorArray([cor_m, cor_m, cor_m, cor_m, cor_b, cor_b, cor_m, cor_b, cor_m]))
		for q in 9:
			_ms.append(Vector3.UP * 2.0)      # lisa: os pontos repetidos viram um so


## pegada de dino na terra (tres dedos)
func _pegada(p: Vector2, ang: float) -> void:
	var b := Basis(Vector3(0, ang, 0))
	var cor := Color("#E9A65A")
	var h := _altura(p) + 0.02
	_mb_add(_ovo(Vector3.ZERO, Vector3(0.16, 0.02, 0.13), 2, 10), Transform(b, Vector3(p.x, h, p.y)), cor)
	for k in 3:
		var a: float = (k - 1) * 0.5
		var d := b.xform(Vector3(sin(a), 0, cos(a)))
		_mb_add(_ovo(Vector3.ZERO, Vector3(0.05, 0.02, 0.11), 2, 8), Transform(b * Basis(Vector3(0, a, 0)), Vector3(p.x, h, p.y) + d * 0.22), cor)


## folha com volume: uma tira que passa pelos pontos (largura em cada ponto),
## com espessura (nao e um caco de triangulo: e uma folha inteira)
func _folha(pts: Array, larg: Array, lado: Vector3, esp: float, cor0: Color, cor1: Color, alfa_h: float = 0.0, alfa_y0: float = 0.0) -> void:
	var n := pts.size()
	var tops := []
	var bots := []
	var nors := []
	for i in n:
		var tg: Vector3
		if i < n - 1:
			tg = pts[i + 1] - pts[i]
		else:
			tg = pts[i] - pts[i - 1]
		var nr: Vector3 = tg.cross(lado).normalized()
		if nr.y < 0.0:
			nr = -nr
		nors.append(nr)
		var l: float = larg[i]
		var c: Vector3 = pts[i]
		tops.append([c - lado * l + nr * esp * 0.5, c + lado * l + nr * esp * 0.5])
		bots.append([c - lado * l - nr * esp * 0.5, c + lado * l - nr * esp * 0.5])
	for i in n - 1:
		var s0 := float(i) / (n - 1)
		var s1 := float(i + 1) / (n - 1)
		var c0 := cor0.linear_interpolate(cor1, s0)
		var c1 := cor0.linear_interpolate(cor1, s1)
		var quads := [
			[tops[i][0], tops[i][1], tops[i + 1][1], tops[i + 1][0], nors[i]],
			[bots[i][1], bots[i][0], bots[i + 1][0], bots[i + 1][1], -nors[i]]]
		for qd in quads:
			var vs := [qd[0], qd[1], qd[2], qd[0], qd[2], qd[3]]
			var cs := [c0, c0, c1, c0, c1, c1]
			for j in 6:
				var v: Vector3 = vs[j]
				var cc: Color = cs[j]
				cc = cc.darkened(0.18) if qd[4].y < -0.3 else cc
				if alfa_h > 0.0:
					cc.a = clamp((v.y - alfa_y0) / alfa_h, 0.0, 1.0)
				_mv.append(v)
				_mc.append(cc)
				_ms.append(qd[4])


## tufo de capim: tres folhinhas pontudas inteiras
func _tufo(p: Vector3, rng: RandomNumberGenerator) -> void:
	var cor := Color("#38B83A").linear_interpolate(Color("#62D64A"), rng.randf())
	for k in 3:
		var a := rng.randf_range(0, TAU)
		var incl := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.06, 0.16)
		var alto := rng.randf_range(0.26, 0.46)
		var base := p + Vector3(cos(a), 0, sin(a)) * 0.04 - Vector3(0, 0.03, 0)
		_mb_add(_torno([Vector2(0.05, 0), Vector2(0.0, alto)], 4, rng.randf()), Transform(_base_y(Vector3(0, alto, 0) + incl), base),
			cor.lightened(0.06 * k), 0.0, null, 0.7, p.y)


## moita: bolas facetadas redondinhas (as vezes com frutinhas)
func _moita(p: Vector3, e: float, rng: RandomNumberGenerator) -> void:
	var verdes := [Color("#2DB44A"), Color("#43C653"), Color("#27A044"), Color("#58D25C")]
	var n := 2 + rng.randi() % 3
	for k in n:
		var a := rng.randf_range(0, TAU)
		var d := rng.randf_range(0.0, 0.42) * e
		var r := rng.randf_range(0.34, 0.55) * e
		var c := p + Vector3(cos(a) * d, r * 0.78, sin(a) * d)
		_mb_add(_bola(r, 4, 8, rng.randf()), _xf(c, Vector3(0, rng.randf() * TAU, 0), Vector3(1.0, 0.88, 1.0)), verdes[rng.randi() % verdes.size()],
			0.0, null, 9.0, p.y)
	if rng.randf() < 0.45:
		var fruta: Color = [Color("#FF3B57"), Color("#FFC21F"), Color("#B45CFF")][rng.randi() % 3]
		for k in 3:
			var a := rng.randf_range(0, TAU)
			_mb_add(_bola(0.075 * e, 2, 6), _xf(p + Vector3(cos(a) * 0.42 * e, rng.randf_range(0.45, 0.75) * e, sin(a) * 0.42 * e)), fruta,
				0.0, null, 9.0, p.y)


## flor: cabinho, coroa de cinco petalas redondas (com volume) e o miolo
func _flor(p: Vector3, rng: RandomNumberGenerator) -> void:
	var cores := [Color("#FFFFFF"), Color("#FF6FB0"), Color("#FFD21F"), Color("#A98BFF"), Color("#FF6A3D")]
	var cor: Color = cores[rng.randi() % cores.size()]
	var h := rng.randf_range(0.16, 0.26)
	_mb_add(_torno([Vector2(0.016, 0.0), Vector2(0.0, h)], 4, 0.0), _xf(p - Vector3(0, 0.02, 0)), Color("#36A332"), 0.0, null, 0.7, p.y)
	var c := p + Vector3(0, h, 0)
	# coroa: disco de 15 lados com a beira ondulada (cinco petalas)
	var lados := 15
	var f := _torno([Vector2(0, -0.012), Vector2(0.1, -0.004), Vector2(0.1, 0.008), Vector2(0, 0.016)], lados, rng.randf() * TAU)
	var vs: PoolVector3Array = f[0]
	for j in lados:
		var k := 0.45 + 0.55 * abs(sin(PI * 5.0 * j / lados))
		for i in [1, 2]:
			var q: Vector3 = vs[j * 4 + i]
			vs[j * 4 + i] = Vector3(q.x * k, q.y, q.z * k)
	f[0] = vs
	_mb_add(f, _xf(c), cor, 0.0, null, 0.7, p.y)
	_mb_add(_bola(0.035, 2, 6), _xf(c + Vector3(0, 0.012, 0), Vector3.ZERO, Vector3(1, 0.7, 1)), Color("#FFB71F"), 0.0, null, 0.7, p.y)


## samambaia: folhas inteiras (com volume) abrindo do chao
func _samambaia(p: Vector3, e: float, rng: RandomNumberGenerator) -> void:
	var cor := Color("#1FA046").linear_interpolate(Color("#36BE52"), rng.randf())
	var n := 7
	for k in n:
		var a = TAU * k / n + rng.randf_range(-0.2, 0.2)
		var d := Vector3(cos(a), 0, sin(a))
		var lado := Vector3(-d.z, 0, d.x)
		var L := rng.randf_range(0.9, 1.3) * e
		var pts := [p]
		var larg := [0.03 * e]
		for i in 4:
			var sx: float = float(i + 1) / 4.0
			pts.append(p + d * L * sx + Vector3(0, L * (0.9 * sx - 0.75 * sx * sx), 0))
			larg.append(sin(PI * min(1.0, sx * 0.95 + 0.05)) * 0.17 * e if i < 3 else 0.0)
		_folha(pts, larg, lado, 0.03 * e, cor, cor.lightened(0.2), 1.2 * e, p.y)


func _palmeira(p: Vector3, e: float, rng: RandomNumberGenerator) -> void:
	var alto := 4.2 * e
	var inclina := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.3, 0.4))
	var topo := p + Vector3(0, alto, 0) + inclina
	var n := 6
	var ant := p
	for k in n:
		var s := float(k + 1) / n
		var q := p + Vector3(0, alto * s, 0) + inclina * s * s
		var cor := Color("#B5733C") if k % 2 == 0 else Color("#CC8A4C")
		_mb_add(_seg(ant, q, (0.2 - k * 0.018) * e, (0.18 - k * 0.018) * e, 5), Transform(), cor, 0.0, null, alto * 2.5, p.y)
		ant = q
	# folhas: compridas, inteiras e com volume, dobrando para baixo
	var nf := 7
	for k in nf:
		var a = TAU * k / nf + rng.randf_range(-0.15, 0.15)
		var d := Vector3(cos(a), 0, sin(a))
		var lado := Vector3(-d.z, 0, d.x)
		var L := rng.randf_range(2.0, 2.6) * e
		var cor := Color("#1FA544").linear_interpolate(Color("#33C24F"), rng.randf())
		var pts := [topo]
		var larg := [0.06 * e]
		for i in 6:
			var sx: float = float(i + 1) / 6.0
			pts.append(topo + d * L * sx + Vector3(0, L * (0.45 * sx - 0.85 * sx * sx), 0))
			larg.append(sin(PI * min(1.0, sx * 0.92 + 0.08)) * 0.4 * e if i < 5 else 0.0)
		_folha(pts, larg, lado, 0.05 * e, cor, cor.lightened(0.22), alto * 2.5, p.y)
	# cocos
	for k in 3:
		var a = TAU * k / 3.0
		_mb_add(_bola(0.16 * e, 3, 7), _xf(topo + Vector3(cos(a) * 0.2, -0.2, sin(a) * 0.2)), Color("#8A5426"))


## araucaria: tronco reto e copas em andares, bem pre-historica
func _araucaria(p: Vector3, e: float, rng: RandomNumberGenerator) -> void:
	var alto := 6.0 * e
	_mb_add(_seg(p, p + Vector3(0, alto, 0), 0.24 * e, 0.12 * e, 7), Transform(), Color("#A86A3A"), 0.0, null, alto * 3.0, p.y)
	var andares := 4
	for k in andares:
		var s := float(k) / (andares - 1)
		var y := alto * (0.55 + 0.45 * s)
		var r := (2.3 - 1.4 * s) * e
		var cor := Color("#14954A").linear_interpolate(Color("#22AE55"), s)
		var perfil_c := [Vector2(0, 0.42 * e), Vector2(r * 0.55, 0.22 * e), Vector2(r, -0.12 * e), Vector2(r * 0.8, -0.3 * e), Vector2(0, -0.2 * e)]
		var ini := _mc.size()
		_mb_add(_torno(perfil_c, 9, rng.randf()), _xf(p + Vector3(0, y, 0)), cor)
		# cada andar balanca um pouco mais que o de baixo
		for q in range(ini, _mc.size()):
			var cc: Color = _mc[q]
			cc.a = 0.25 + 0.5 * s
			_mc[q] = cc


func _ninho(p: Vector3, rng: RandomNumberGenerator) -> void:
	_mb_add(_torno([Vector2(0.28, 0.0), Vector2(0.42, 0.06), Vector2(0.4, 0.16), Vector2(0.3, 0.12)], 12, 0.0), _xf(p), Color("#C07A36"))
	_mb_add(_torno([Vector2(0, 0.02), Vector2(0.3, 0.02), Vector2(0, 0.06)], 12, 0.0), _xf(p), Color("#8E5424"))
	var pintas := [Color("#FF6FB0"), Color("#3FB8FF"), Color("#8CE04A")]
	var pinta: Color = pintas[rng.randi() % 3]
	for k in 3:
		var a = TAU * k / 3.0 + 0.4
		var q := p + Vector3(cos(a) * 0.13, 0.16, sin(a) * 0.13)
		_suave = true
		_mb_add(_bola(0.1, 7, 12), _xf(q, Vector3(0.2, 0, 0.1 * k), Vector3(0.95, 1.3, 0.95)), Color("#FFF6E2"))
		_mb_add(_bola(0.035, 3, 8), _xf(q + Vector3(0.02, 0.05, 0.08)), pinta)
		_suave = false


func _osso(p: Vector3, ang: float) -> void:
	var b := Basis(Vector3(0, ang, 0))
	var a := p + b.xform(Vector3(-0.28, 0, 0))
	var c := p + b.xform(Vector3(0.28, 0, 0))
	_mb_add(_seg(a, c, 0.055, 0.055, 5), Transform(), Color("#F4ECD8"))
	for q in [a, c]:
		for s in [-1.0, 1.0]:
			_mb_add(_bola(0.075, 2, 5), _xf(q + b.xform(Vector3(0, 0, s * 0.06))), Color("#F4ECD8"))


# =============================================================================
#  3D: OS DINOSSAURINHOS (pecas que se mexem: corpo, cabeca, queixo, bracos,
#  olhos, sobrancelhas; galo, estrelas, capacete, coroa)
# =============================================================================
#  visual: 0 rex verde, 1 triceratops laranja, 2 estegossauro azul,
#          3 espinhudo roxo, 4 rex de ouro

const CAB0 := Vector3(0, 0.92, 0.06)         # onde a cabeca encaixa no corpo
## corpo de pera gordinha: barrigao embaixo, ombrinho redondo em cima
const PERFIL_CORPO := [Vector2(0, -2.5), Vector2(0.52, -2.5), Vector2(0.6, -0.7), Vector2(0.66, -0.15), Vector2(0.68, 0.16),
	Vector2(0.64, 0.44), Vector2(0.54, 0.67), Vector2(0.4, 0.83), Vector2(0.22, 0.94), Vector2(0, 0.98)]
const ESCONDIDO := -2.75                     # o dino la no fundo da toca
const T_IMPACTO := 0.07                      # o martelo leva isso para descer


func _cores_visual(v: int) -> Array:
	if v == 4:
		return [Color("#FFC21F"), Color("#FFF3C4"), Color("#F0A000"), Color("#FFE45C")]
	return CORES_DINO[v]


func _visual_do(b: Dictionary) -> int:
	match int(b.tipo):
		OURO:
			return 4
		ESPINHO:
			return 3
	return int(b.get("especie", 0))


## cabeca de filhote: cranio grande e redondo, bochechas fofas, focinho curtinho
const CRANIO := Vector3(0, 0.42, -0.02)
const CRANIO_R := Vector3(0.56, 0.5, 0.52)
const FOCINHO := Vector3(0, 0.17, 0.3)
const FOCINHO_R := Vector3(0.35, 0.2, 0.3)
const BOCHECHA := Vector3(0.28, 0.2, 0.15)
const BOCHECHA_R := Vector3(0.22, 0.2, 0.2)
const OLHO_POS := Vector3(0.21, 0.5, 0.41)
const SOBR_POS := Vector3(0.2, 0.76, 0.31)
const TOPO_CAB := 0.92


## ponto na frente de um elipsoide (c, raios) na altura y e no x pedidos
func _na_frente(c: Vector3, rr: Vector3, x: float, y: float, fora: float = 0.0) -> Vector3:
	var k: float = 1.0 - pow((x - c.x) / rr.x, 2) - pow((y - c.y) / rr.y, 2)
	var z: float = c.z + rr.z * sqrt(max(0.0, k))
	return Vector3(x, y, z + fora)


## normal do elipsoide num ponto
func _normal_ovo(c: Vector3, rr: Vector3, p: Vector3) -> Vector3:
	var d := p - c
	return Vector3(d.x / (rr.x * rr.x), d.y / (rr.y * rr.y), d.z / (rr.z * rr.z)).normalized()


## ponto no alto do cranio (x, z)
func _no_topo(x: float, z: float) -> Vector3:
	var k: float = 1.0 - pow(x / CRANIO_R.x, 2) - pow((z - CRANIO.z) / CRANIO_R.z, 2)
	return Vector3(x, CRANIO.y + CRANIO_R.y * sqrt(max(0.0, k)), z)


## ponto nas costas / lados do corpo (angulo a: 0 = frente, PI = costas)
func _no_corpo(a: float, y: float, fora: float = 0.0) -> Vector3:
	var r := _raio_perfil(PERFIL_CORPO, y) + fora
	return Vector3(sin(a) * r, y, cos(a) * r)


## tirinha curva (sorriso, sobrancelha): capsulas ligando os pontos
func _tira(pts: Array, r: float, cor: Color, lados: int = 6) -> void:
	for i in pts.size() - 1:
		_mb_add(_capsula(pts[i], pts[i + 1], r, r, lados, 1), Transform(), cor)


## enfeite redondinho grudado numa superficie (pinta, bochecha rosada)
func _adesivo(p: Vector3, nrm: Vector3, raios: Vector2, cor: Color) -> void:
	_mb_add(_ovo(Vector3.ZERO, Vector3(raios.x, 0.016, raios.y), 2, _q(12)), Transform(_base_y(nrm), p), cor)


func _montar_malhas_dino() -> void:
	for v in 5:
		malhas_dino.append(_malhas_visual(v))
	_suave = true
	# pecas iguais para todos
	# olho: branco grande; pupila enorme com dois brilhos (olhar de filhote)
	_mb_ini()
	_mb_add(_ovo(Vector3.ZERO, Vector3(0.17, 0.2, 0.1), 7, 18), Transform(), Color(1, 1, 1))
	pecas["olho"] = _mb_fim()
	_mb_ini()
	_mb_add(_ovo(Vector3.ZERO, Vector3(0.118, 0.138, 0.04), 5, 18), Transform(), Color("#1E1428"))
	_mb_add(_ovo(Vector3(0, -0.04, 0.012), Vector3(0.08, 0.065, 0.035), 3, 14), Transform(), Color("#4A3470"))
	_mb_add(_ovo(Vector3(-0.04, 0.052, 0.03), Vector3(0.044, 0.044, 0.016), 3, 10), Transform(), Color(1, 1, 1))
	_mb_add(_ovo(Vector3(0.045, -0.055, 0.03), Vector3(0.022, 0.022, 0.012), 2, 8), Transform(), Color(1, 1, 1))
	pecas["pupila"] = _mb_fim()
	_mb_ini()
	for sx in [-1.0, 1.0]:
		for g in [-1.0, 1.0]:
			var d := Vector3(cos(g * 0.8), sin(g * 0.8), 0) * 0.12
			var c := Vector3(sx * OLHO_POS.x, OLHO_POS.y, OLHO_POS.z + 0.1)
			_mb_add(_capsula(c - d, c + d, 0.03, 0.03, 8, 2), Transform(), Color("#1E1428"))
	pecas["olhos_x"] = _mb_fim()
	_mb_ini()
	_mb_add(_ovo(Vector3(0, 0, 0.2), Vector3(0.12, 0.035, 0.21), 4, 14), Transform(), Color("#FF6F8E"))
	_mb_add(_capsula(Vector3(0, 0.03, 0.08), Vector3(0, 0.03, 0.3), 0.01, 0.01, 6, 1), Transform(), Color("#E0466B"))
	pecas["lingua"] = _mb_fim()
	_mb_ini()
	_mb_add(_ovo(Vector3.ZERO, Vector3(0.17, 0.17, 0.17), 6, 14), Transform(), Color("#FF8C8C"))
	_mb_add(_ovo(Vector3(-0.06, 0.1, 0.06), Vector3(0.05, 0.05, 0.05), 3, 8), Transform(), Color("#FFD0D0"))
	pecas["galo"] = _mb_fim()
	_suave = false
	_mb_ini()
	_mb_add(_chapa(_estrela_pol(0.13, 0.06), 0.05), Transform(), C_AMARELO)
	pecas["estrela"] = _mb_fim()
	# casca de ovo: o filhote ainda nao saiu direito do ovo (protege a cabeca)
	_suave = true
	_mb_ini()
	var lados := 22
	var fora := [Vector2(0.62, 0.0), Vector2(0.65, 0.14), Vector2(0.6, 0.32), Vector2(0.47, 0.48), Vector2(0.26, 0.6), Vector2(0, 0.64)]
	var dentro := [Vector2(0.57, 0.0), Vector2(0.6, 0.13), Vector2(0.55, 0.3), Vector2(0.43, 0.45), Vector2(0.23, 0.56), Vector2(0, 0.6)]
	for camada in 2:
		var f := _torno(fora if camada == 0 else dentro, lados, 0.0)
		var vs: PoolVector3Array = f[0]
		var np := 6
		for j in lados:
			if j % 2 == 0:
				var q: Vector3 = vs[j * np]
				q.y = -0.1
				vs[j * np] = q
		if camada == 1:
			var ns: PoolVector3Array = f[2]
			for i in ns.size():
				ns[i] = -ns[i]
			f[2] = ns
		f[0] = vs
		_mb_add(f, Transform(), Color("#FFF8EA") if camada == 0 else Color("#F0DDB8"))
	var pintas := [Color("#7DDB6A"), Color("#62C3FF"), Color("#FF8FC0")]
	for k in 7:
		var a: float = TAU * k / 7.0 + 0.3
		var y: float = 0.22 + 0.16 * (k % 2)
		var r := _raio_perfil(fora, y)
		var p := Vector3(sin(a) * r, y, cos(a) * r)
		_adesivo(p, Vector3(sin(a), 0.5 + y, cos(a)), Vector2(0.07, 0.06), pintas[k % 3])
	pecas["capacete"] = _mb_fim()
	_suave = false
	# coroa do dourado
	_mb_ini()
	_mb_add(_torno([Vector2(0, 0), Vector2(0.38, 0), Vector2(0.4, 0.17), Vector2(0, 0.17)], 12, PI / 12), Transform(), Color("#FFD94A"))
	_suave = true
	for k in 5:
		var a = TAU * k / 5.0
		_mb_add(_gota(0.085, 0.26, 10, 0.3), _xf(Vector3(sin(a) * 0.32, 0.14, cos(a) * 0.32)), Color("#FFE45C"))
		_mb_add(_ovo(Vector3(sin(a) * 0.32, 0.42, cos(a) * 0.32), Vector3(0.045, 0.045, 0.045), 3, 8), Transform(), Color("#FFF3A0"))
	_mb_add(_ovo(Vector3(0, 0.085, 0.4), Vector3(0.075, 0.075, 0.04), 4, 10), Transform(), C_VERMELHO)
	_suave = false
	pecas["coroa"] = _mb_fim()
	# aviso "!" do espinhossauro
	_mb_ini()
	var pol := []
	var pol2 := []
	for k in 8:
		var a = PI / 8 + TAU * k / 8.0
		pol.append(Vector2(cos(a) * 0.34, sin(a) * 0.34))
		pol2.append(Vector2(cos(a) * 0.28, sin(a) * 0.28))
	var inclina := Basis(Vector3(-0.55, 0, 0))
	_mb_add(_chapa(pol, 0.08), Transform(inclina, Vector3.ZERO), Color(1, 1, 1))
	_mb_add(_chapa(pol2, 0.1), Transform(inclina, Vector3.ZERO), C_VERMELHO)
	_mb_add(_chapa([Vector2(-0.06, 0.2), Vector2(0.06, 0.2), Vector2(0.035, -0.07), Vector2(-0.035, -0.07)], 0.12),
		Transform(inclina, inclina.xform(Vector3(0, 0.0, 0.02))), Color(1, 1, 1))
	_mb_add(_ovo(Vector3.ZERO, Vector3(0.048, 0.048, 0.05), 2, 8), Transform(inclina, inclina.xform(Vector3(0, -0.15, 0.03))), Color(1, 1, 1))
	pecas["alerta"] = _mb_fim()


## um dino inteiro (todas as pecas lisas, sem facetas)
func _malhas_visual(v: int) -> Dictionary:
	var cs := _cores_visual(v)
	var corpo: Color = cs[0]
	var barriga: Color = cs[1]
	var mancha: Color = cs[2]
	var enfeite: Color = cs[3]
	var focinho := corpo.linear_interpolate(Color(1, 1, 1), 0.16)
	var rosa := Color("#FF86B4").linear_interpolate(corpo, 0.12)
	var escuro := Color("#2A1430")
	var m := {}
	_suave = true
	# ---------- corpo: pera gordinha, barrigao claro ----------
	_mb_ini()
	_mb_add(_torno(PERFIL_CORPO, _q(24), 0.0), Transform(), corpo)
	var rb := _raio_perfil(PERFIL_CORPO, 0.12)
	_mb_add(_ovo(Vector3(0, 0.1, rb - 0.12), Vector3(0.42, 0.5, 0.17), _q(9), _q(18)), Transform(), barriga.linear_interpolate(corpo, 0.12))
	# pintinhas redondas nas costas e nos lados
	for pp in [[-1.9, 0.3, 0.12], [1.95, 0.5, 0.1], [-2.3, 0.62, 0.08], [2.4, 0.12, 0.09], [PI, 0.38, 0.11], [2.9, 0.7, 0.08],
			[-2.75, 0.05, 0.1]]:
		var a: float = pp[0]
		var y: float = pp[1]
		var q := _no_corpo(a, y, -0.005)
		_adesivo(q, Vector3(sin(a), 0.35, cos(a)), Vector2(float(pp[2]), float(pp[2]) * 0.9), mancha)
	match v:
		0, 4:
			# cristinha de bolinhas pontudas descendo pelas costas
			for k in 4:
				var y: float = 0.82 - k * 0.24
				var q := _no_corpo(PI, y, -0.04)
				_mb_add(_gota(0.13 - k * 0.012, 0.28 - k * 0.03, 12, 0.3), Transform(_base_y(Vector3(0, 0.45, -1)), q), enfeite)
		2:
			# plaquinhas de estegossauro (folhas redondas)
			for k in 3:
				var y: float = 0.76 - k * 0.28
				var q := _no_corpo(PI, y, -0.03)
				_mb_add(_ovo(Vector3.ZERO, Vector3(0.05, 0.22, 0.17), 5, 12), Transform(_base_y(Vector3(0, 0.6, -1)), q + Vector3(0, 0, -0.1)),
					enfeite if k % 2 == 0 else Color("#FFD23F"))
		3:
			for k in 7:
				var a: float = PI - 1.4 + k * 0.47
				var y: float = 0.58 + 0.08 * (k % 2)
				var q := _no_corpo(a, y, -0.03)
				_mb_add(_gota(0.09, 0.3, 10, 0.16), Transform(_base_y(Vector3(sin(a), 0.6, cos(a))), q), enfeite)
	m["corpo"] = _mb_fim()
	# ---------- cabeca: cranio, bochechas fofas, focinho, narinas, sorriso ----------
	_mb_ini()
	_mb_add(_ovo(CRANIO, CRANIO_R, _q(14), _q(26)), Transform(), corpo)
	for sx in [-1.0, 1.0]:
		_mb_add(_ovo(Vector3(sx * BOCHECHA.x, BOCHECHA.y, BOCHECHA.z), BOCHECHA_R, _q(8), _q(16)), Transform(), corpo)
	_mb_add(_ovo(FOCINHO, FOCINHO_R, _q(9), _q(20)), Transform(), focinho)
	# boca por dentro (aparece quando o queixo abre)
	_mb_add(_ovo(Vector3(0, 0.07, 0.29), Vector3(0.25, 0.09, 0.2), 4, 12), Transform(), Color("#5A1426"))
	for sx in [-1.0, 1.0]:
		# narina
		var pn := _na_frente(FOCINHO, FOCINHO_R, sx * 0.085, 0.31)
		_mb_add(_ovo(Vector3.ZERO, Vector3(0.032, 0.014, 0.022), 3, 10), Transform(_base_y(_normal_ovo(FOCINHO, FOCINHO_R, pn)), pn), escuro)
		# bochecha rosada (na bochecha fofa)
		var bc := Vector3(sx * BOCHECHA.x, BOCHECHA.y, BOCHECHA.z)
		var pb := _na_frente(bc, BOCHECHA_R, sx * 0.33, 0.27)
		_adesivo(pb, _normal_ovo(bc, BOCHECHA_R, pb), Vector2(0.085, 0.065), rosa)
	# pintinhas no alto e atras da cabeca (aparecem de cima)
	for q in [Vector2(-0.26, -0.14), Vector2(0.28, -0.22), Vector2(0.08, -0.36), Vector2(-0.14, -0.4)]:
		var pt := _no_topo(q.x, q.y)
		_adesivo(pt, _normal_ovo(CRANIO, CRANIO_R, pt), Vector2(0.06, 0.055), mancha)
	# sorriso pequenininho em U
	var sorri := []
	for i in 7:
		var u: float = (i - 3) / 3.0
		sorri.append(_na_frente(FOCINHO, FOCINHO_R, u * 0.12, 0.12 + 0.035 * u * u, 0.006))
	_tira(sorri, 0.015, escuro)
	match v:
		0, 4:
			# cristinha de tres bolinhas pontudas no alto da cabeca
			for k in 3:
				var pc := _no_topo(0.0, 0.16 - k * 0.24)
				var h: float = [0.2, 0.26, 0.2][k]
				_mb_add(_gota(0.1, h, 12, 0.3), Transform(_base_y(_normal_ovo(CRANIO, CRANIO_R, pc) + Vector3(0, 0.6, 0)), pc - Vector3(0, 0.03, 0)),
					enfeite)
		1:
			# gola redonda com bolinhas na beira e tres chifrinhos fofos
			var c := Vector3(0, 0.58, -0.4)
			var rot := Vector3(-0.5, 0, 0)
			var b := Basis(rot)
			_mb_add(_ovo(c, Vector3(0.86, 0.86, 0.07), 3, _q(28), rot), Transform(), enfeite)
			_mb_add(_ovo(c + b.xform(Vector3(0, 0, 0.03)), Vector3(0.64, 0.64, 0.06), 3, _q(24), rot), Transform(), enfeite.darkened(0.1))
			for k in 12:
				var a: float = TAU * (k + 0.5) / 12.0
				var d := Vector3(sin(a), cos(a), 0)
				if d.y < -0.3:
					continue
				_mb_add(_ovo(c + b.xform(d * 0.86), Vector3(0.095, 0.095, 0.08), 4, 10), Transform(), mancha)
			for sx in [-1.0, 1.0]:
				var ph := _no_topo(sx * 0.2, 0.2)
				_mb_add(_gota(0.08, 0.3, 12, 0.3), Transform(Basis(Vector3(0.75, 0, -sx * 0.25)), ph - Vector3(0, 0.05, 0)), C_CREME)
			var pn2 := _na_frente(FOCINHO, FOCINHO_R, 0.0, 0.33)
			_mb_add(_gota(0.065, 0.17, 10, 0.3), Transform(Basis(Vector3(0.45, 0, 0)), pn2 + Vector3(0, -0.02, -0.04)), C_CREME)
		2:
			for k in 3:
				var pp := _no_topo(0.0, 0.1 - k * 0.26)
				_mb_add(_ovo(Vector3.ZERO, Vector3(0.045, 0.18, 0.14), 5, 12), Transform(Basis(Vector3(-0.3 - k * 0.25, 0, 0)), pp + Vector3(0, 0.08, 0)),
					enfeite if k % 2 == 0 else Color("#FFD23F"))
		3:
			# espinhos fofos em volta da cabeca (de borracha!)
			for k in 7:
				var a: float = -1.25 + k * 0.4167
				var dir := Vector3(sin(a), cos(a) * 0.95, -0.42).normalized()
				_mb_add(_gota(0.085, 0.3, 10, 0.16), Transform(_base_y(dir), CRANIO + Vector3(0, -0.02, -0.06) + dir * 0.44), enfeite)
	m["cabeca"] = _mb_fim()
	# ---------- queixo (abre e fecha; da cor do focinho) ----------
	_mb_ini()
	_mb_add(_ovo(Vector3(0, -0.03, 0.29), Vector3(0.28, 0.1, 0.23), _q(6), _q(16)), Transform(), focinho)
	# chao da boca e a linguinha (aparecem quando abre)
	_mb_add(_ovo(Vector3(0, 0.01, 0.28), Vector3(0.24, 0.06, 0.2), 4, 14), Transform(), Color("#6A1A2E"))
	_mb_add(_ovo(Vector3(0, 0.045, 0.3), Vector3(0.13, 0.035, 0.13), 4, 12), Transform(), Color("#FF7A94"))
	m["queixo"] = _mb_fim()
	# ---------- sobrancelha: arquinho ----------
	_mb_ini()
	_tira([Vector3(-0.08, -0.016, 0), Vector3(-0.035, 0.01, 0.004), Vector3(0.035, 0.01, 0.004), Vector3(0.08, -0.016, 0)], 0.019,
		corpo.darkened(0.5), 6)
	m["sobr"] = _mb_fim()
	# ---------- bracinhos gordinhos com maozinha redonda (sem garra) ----------
	for sx in [-1, 1]:
		_mb_ini()
		var mao := Vector3(-sx * 0.16, -0.2, 0.34)
		_mb_add(_capsula(Vector3.ZERO, mao, 0.15, 0.13, _q(12), 2), Transform(), corpo)
		_mb_add(_ovo(mao + Vector3(0, 0.0, 0.03), Vector3(0.14, 0.13, 0.13), _q(6), _q(12)), Transform(), focinho)
		_mb_add(_ovo(mao + Vector3(sx * 0.06, 0.07, 0.07), Vector3(0.055, 0.05, 0.055), 3, 8), Transform(), focinho)
		m["braco%d" % sx] = _mb_fim()
	_suave = false
	return m


## monta as pecas de um dino (as malhas trocam conforme o visual)
func _montar_rig(pai: Node) -> Dictionary:
	var mat: ShaderMaterial = mat_toon.duplicate()
	mat.set_shader_param("suave", 1.0)
	var liso: ShaderMaterial = mat_liso.duplicate()
	var r := {"mat": mat, "liso": liso, "visual": -1}
	var raiz := Spatial.new()
	pai.add_child(raiz)
	r["raiz"] = raiz
	var sobe := Spatial.new()
	raiz.add_child(sobe)
	r["sobe"] = sobe
	r["corpo"] = _mi(sobe, null, mat)
	var cab := Spatial.new()
	cab.translation = CAB0
	sobe.add_child(cab)
	r["cabeca"] = cab
	r["cab_mi"] = _mi(cab, null, mat)
	var qx := Spatial.new()
	qx.translation = Vector3(0, 0.08, 0.0)
	cab.add_child(qx)
	r["queixo"] = qx
	r["queixo_mi"] = _mi(qx, null, mat)
	var li := Spatial.new()
	li.translation = Vector3(0, 0.05, 0.12)
	qx.add_child(li)
	_sem_sombra(_mi(li, pecas.lingua, liso))
	r["lingua"] = li
	r["olhos"] = []
	r["pupilas"] = []
	r["sobr"] = []
	for s in [-1.0, 1.0]:
		var o := Spatial.new()
		o.translation = Vector3(s * OLHO_POS.x, OLHO_POS.y, OLHO_POS.z)
		o.rotation = Vector3(-0.3, s * 0.22, 0)
		cab.add_child(o)
		_mi(o, pecas.olho, mat)
		var pu := Spatial.new()
		pu.translation = Vector3(0, -0.01, 0.072)
		o.add_child(pu)
		_sem_sombra(_mi(pu, pecas.pupila, liso))
		r.olhos.append(o)
		r.pupilas.append(pu)
		var sb := Spatial.new()
		sb.translation = Vector3(s * SOBR_POS.x, SOBR_POS.y, SOBR_POS.z)
		sb.rotation.x = -0.9
		cab.add_child(sb)
		r.sobr.append({"no": sb, "mi": _mi(sb, null, liso), "lado": s})
	r["olhos_x"] = _mi(cab, pecas.olhos_x, mat)
	r["bracos"] = []
	for s in [-1, 1]:
		var piv := Spatial.new()
		piv.translation = Vector3(s * 0.5, 0.52, 0.28)
		sobe.add_child(piv)
		r.bracos.append({"no": piv, "mi": _mi(piv, null, mat), "lado": s})
	r["galo"] = _mi(cab, pecas.galo, mat, _no_topo(0.1, 0.06) - Vector3(0, 0.04, 0))
	var est := Spatial.new()
	est.translation = Vector3(0, TOPO_CAB + 0.28, 0.0)
	cab.add_child(est)
	for k in 3:
		var a = TAU * k / 3.0
		var e := _sem_sombra(_mi(est, pecas.estrela, mat_brilho, Vector3(sin(a) * 0.45, 0, cos(a) * 0.45)))
		e.rotation.y = a
	r["estrelas"] = est
	r["capacete"] = _mi(cab, pecas.capacete, mat, Vector3(0, 0.66, -0.04))
	r.capacete.rotation.x = -0.3
	r["coroa"] = _mi(cab, pecas.coroa, mat, Vector3(0, 0.79, -0.02))
	var al := Spatial.new()
	sobe.add_child(al)
	al.translation = Vector3(0.0, 2.72, 0.1)
	_sem_sombra(_mi(al, pecas.alerta, mat))
	r["alerta"] = al
	raiz.visible = false
	return r


func _visual_rig(r: Dictionary, v: int) -> void:
	if int(r.visual) == v:
		return
	r.visual = v
	var m: Dictionary = malhas_dino[v]
	r.corpo.mesh = m.corpo
	r.cab_mi.mesh = m.cabeca
	r.queixo_mi.mesh = m.queixo
	for sb in r.sobr:
		sb.mi.mesh = m.sobr
	for br in r.bracos:
		br.mi.mesh = m["braco%d" % int(br.lado)]


## como o dino esta agora (a partir do estado do jogo)
func _pose_dino(b: Dictionary, sem: float) -> Dictionary:
	var p := {"alt": float(b.alt), "esc": Vector3.ONE, "corpo": Vector3.ONE, "cab_rot": Vector3.ZERO, "cab_pos": Vector3.ZERO,
		"queixo": 0.0, "olhar": float(b.olhar), "olho": Vector2.ONE, "pupila": 1.0, "x": false, "sobr": 0.0, "sobr_y": 0.0,
		"lingua": 0.0, "bracos": [0.0, 0.0], "galo": 0.0, "estrelas": false, "tom": Color(1, 1, 1), "flash": 0.0,
		"capacete": bool(b.capacete) or t < float(b.get("cap_ate", -1.0)), "alerta": int(b.tipo) == ESPINHO,
		"coroa": int(b.tipo) == OURO}
	var fase: String = b.fase
	var tf: float = b.tf
	var resp := sin(t * 3.4 + sem)
	p.corpo = Vector3(1.0 - 0.015 * resp, 1.0 + 0.028 * resp, 1.0 - 0.015 * resp)
	p.cab_rot = Vector3(-0.28 + 0.05 * sin(t * 2.1 + sem), float(b.olhar) * 0.32, 0.06 * sin(t * 1.7 + sem * 2.0))
	p.cab_pos = Vector3(0, 0.018 * sin(t * 3.4 + sem + 0.8), 0)
	if float(b.piscar) < 0.0:
		var k: float = 1.0 - abs(float(b.piscar) + 0.065) / 0.065
		p.olho.y = 1.0 - 0.9 * clamp(k, 0.0, 1.0)
	p.bracos = [0.1 * max(0.0, sin(t * 6.5 + sem)), 0.1 * max(0.0, sin(t * 6.5 + sem + PI))]
	var ciclo := fmod(t * 0.6 + sem, 2.2)
	if ciclo < 0.32:
		p.queixo = sin(ciclo / 0.32 * PI) * 0.5
	match fase:
		"sobe":
			var k: float = clamp(tf / T_SOBE, 0.0, 1.0)
			p.bracos = [1.2 * (1.0 - k), 1.2 * (1.0 - k)]
			p.olho = Vector2(1.15, 1.15)
			p.queixo = 0.7
			p.sobr_y = 0.05
		"cima":
			if tf < 0.4:
				var k := sin(tf / 0.4 * PI)
				p.queixo = max(p.queixo, 0.9 * k)
				p.cab_rot.x -= 0.25 * k
				p.bracos = [0.6 * k, 0.6 * k]
		"ble":
			p.lingua = 1.0
			p.olho.y = min(p.olho.y, 0.45)
			p.queixo = 0.55
			p.cab_rot.z += 0.25 * sin(tf * 28.0)
			p.bracos = [0.7 + 0.35 * sin(tf * 30.0), 0.7 - 0.35 * sin(tf * 30.0)]
		"desce":
			p.olho.y = min(p.olho.y, 0.4)
	if int(b.tipo) == ESPINHO:
		p.sobr = 0.28
	if float(b.susto) > 0.0:
		p.olho = Vector2(1.28, 1.28)
		p.pupila = 0.6
		p.queixo = max(p.queixo, 0.55)
		p.sobr_y = 0.08
		p.sobr = -0.25
	# a pancada: achata, pisca branco, galo, olhos em X e estrelinhas
	var ts: float = t - float(b.t_squash)
	if ts >= 0.0 and ts < 0.7:
		var kk := ts / 0.7
		var mola := exp(-kk * 5.0) * cos(kk * 13.0)
		p.esc = Vector3(1.0 + 0.35 * mola, 1.0 - 0.5 * mola, 1.0 + 0.35 * mola)
		p.flash = max(0.0, 1.0 - ts / 0.12)
	if fase == "bateu" and ts >= 0.0:
		p.x = true
		p.estrelas = true
		p.queixo = 0.65
		p.lingua = 0.55
		p.galo = max(0.0, 1.0 - exp(-ts * 9.0) * cos(ts * 17.0))
		p.cab_rot.z += 0.4 * sin(ts * 12.0) * exp(-ts * 2.5) + 0.18
		p.cab_rot.x += 0.15
		p.bracos = [1.4 + 0.35 * sin(ts * 22.0), 1.4 + 0.35 * sin(ts * 22.0 + 1.3)]
		p.sobr_y = 0.07
		p.capacete = false
	if fase == "espetou":
		p.queixo = 1.0
		p.sobr = 0.6
		p.tom = Color(1.0, 0.62, 0.62)
		p.cab_rot.y += 0.14 * sin(tf * 42.0)
		p.cab_rot.x -= 0.3
		p.bracos = [1.0, 1.0]
		p.flash = 0.0
	return p


func _aplicar_pose(r: Dictionary, p: Dictionary) -> void:
	r.sobe.translation = Vector3(0, lerp(ESCONDIDO, 0.0, float(p.alt)), 0)
	r.sobe.scale = p.esc
	r.corpo.scale = p.corpo
	r.cabeca.translation = Vector3(CAB0.x, CAB0.y * p.corpo.y, CAB0.z) + p.cab_pos
	r.cabeca.rotation = p.cab_rot
	r.queixo.rotation = Vector3(float(p.queixo) * 0.6, 0, 0)
	var lg: float = p.lingua
	r.lingua.visible = lg > 0.02
	r.lingua.scale = Vector3(1, 1, 0.3 + lg * 0.9)
	r.lingua.translation = Vector3(0, 0.05, 0.12 + lg * 0.22)
	for k in 2:
		var o: Spatial = r.olhos[k]
		o.visible = not p.x
		o.scale = Vector3(p.olho.x, max(0.06, p.olho.y), 1.0)
		r.pupilas[k].translation = Vector3(float(p.olhar) * 0.045, -0.01, 0.072)
		r.pupilas[k].scale = Vector3.ONE * float(p.pupila)
		var sb: Dictionary = r.sobr[k]
		var lado: float = sb.lado
		sb.no.translation = Vector3(lado * SOBR_POS.x + float(p.olhar) * 0.03, SOBR_POS.y + float(p.sobr_y), SOBR_POS.z - float(p.sobr_y) * 0.6)
		sb.no.rotation = Vector3(-0.9, lado * 0.2, lado * float(p.sobr))
		var br: Dictionary = r.bracos[k]
		var a: float = p.bracos[k]
		br.no.rotation = Vector3(-a, 0, -float(br.lado) * a * 0.35)
	r.olhos_x.visible = p.x
	var g: float = p.galo
	r.galo.visible = g > 0.01
	r.galo.scale = Vector3.ONE * max(0.01, g)
	r.estrelas.visible = p.estrelas
	r.estrelas.rotation.y = t * 5.0
	r.capacete.visible = p.capacete
	r.coroa.visible = p.coroa and not p.capacete
	r.coroa.rotation.z = 0.08 * sin(t * 3.0)
	r.alerta.visible = p.alerta
	r.alerta.translation.y = 2.72 + 0.1 * sin(t * 5.0)
	r.alerta.scale = Vector3.ONE * (1.0 + 0.12 * abs(sin(t * 6.0)))
	r.mat.set_shader_param("flash", p.flash)
	r.mat.set_shader_param("tom", p.tom)
	r.liso.set_shader_param("flash", p.flash)


## a cada quadro: poe cada dino na pose, o capacete que voou e os pontos da tela
func _animar_dinos(delta: float) -> void:
	for i in buracos.size():
		var bq = buracos[i]
		var r: Dictionary = bq.rig
		var b: Dictionary = bq.b
		if b.empty():
			r.raiz.visible = false
		else:
			r.raiz.visible = true
			_visual_rig(r, _visual_do(b))
			_aplicar_pose(r, _pose_dino(b, float(b.get("semente", i * 1.7))))
			bq["cab2d"] = _tela(r.cabeca.global_transform.xform(Vector3(0, 0.4, 0.2)))
		var cv: Dictionary = bq.cap_voa
		if cv.ativo:
			cv.t += delta
			if cv.t < 0.0:
				continue          # espera o martelo encostar
			if not cv.mi.visible:
				cv.pos = bq.rig.capacete.global_transform.origin
				cv.ang = bq.rig.capacete.global_transform.basis.get_euler()
				cv.mi.visible = true
			cv.vel.y -= 16.0 * delta
			cv.pos += cv.vel * delta
			cv.ang += cv.giro * delta
			cv.mi.global_transform = Transform(Basis(cv.ang), cv.pos)
			if cv.t > 1.4:
				cv.ativo = false
				cv.mi.visible = false


## ponto onde o martelo bate na cabeca (no mundo)
func _topo_cabeca(i: int) -> Vector3:
	var r: Dictionary = buracos[i].rig
	var b: Dictionary = buracos[i].b
	_aplicar_pose(r, _pose_dino(b, float(b.get("semente", 0.0))))
	var y := 1.2 if bool(b.capacete) else TOPO_CAB
	return r.cabeca.global_transform.xform(Vector3(0, y, 0.06))


## o capacete sai voando girando
func _soltar_capacete(i: int) -> void:
	var bq = buracos[i]
	var cv: Dictionary = bq.cap_voa
	cv.ativo = true
	cv.t = -T_IMPACTO
	cv.pos = bq.rig.capacete.global_transform.origin
	var lado := 1.0 if randf() < 0.5 else -1.0
	cv.vel = Vector3(lado * rand_range(1.5, 2.6), rand_range(6.5, 8.0), rand_range(0.5, 1.5))
	cv.ang = bq.rig.capacete.global_transform.basis.get_euler()
	cv.giro = Vector3(rand_range(-8, 8), rand_range(-6, 6), lado * rand_range(6, 10))
	cv.mi.visible = false


# =============================================================================
#  3D: MARTELO, ONDA DA PANCADA, POEIRA E FAISCAS
# =============================================================================

func _animar_martelos() -> void:
	var usados := 0
	for m in marteladas:
		if usados >= martelos.size():
			break
		var mt: Dictionary = martelos[usados]
		usados += 1
		var dt: float = t - float(m.t0)
		var ang := -1.35
		var esc := 1.0
		var sobe := 0.0
		if dt < 0.07:
			ang = lerp(-1.35, 0.0, ease(dt / 0.07, 2.4))
		elif dt < 0.17:
			var k := (dt - 0.07) / 0.1
			ang = -0.07 * sin(k * PI)
			if m.get("espinho", false):
				ang = -1.0 * sin(min(1.0, k * 1.6) * PI * 0.5)
		else:
			var k: float = min(1.0, (dt - 0.17) / 0.19)
			ang = lerp(-0.07 if not m.get("espinho", false) else -1.0, -1.1, k)
			sobe = 0.9 * k
			esc = 1.0 - k
		if dt >= 0.07 and not m.has("fx"):
			m["fx"] = true
			_impacto(m)
		var bq = buracos[int(m.i)]
		var face: float = bq.face
		var b := Basis(Vector3(0, face, 0))
		var p3: Vector3 = m.p3
		mt.raiz.global_transform = Transform(b * Basis().scaled(Vector3.ONE * max(0.02, esc)), p3 + b.xform(Vector3(1.78 * TAM_MARTELO, 0.44 * TAM_MARTELO + sobe, 0)))
		mt.piv.rotation = Vector3(0, 0, ang)
		mt.raiz.visible = esc > 0.03
	for k in range(usados, martelos.size()):
		martelos[k].raiz.visible = false
	for o in ondas:
		var dt: float = t - float(o.t0)
		if dt < 0.0 or dt > 0.42:
			o.mi.visible = false
			continue
		var k := dt / 0.42
		o.mi.visible = true
		o.mi.scale = Vector3.ONE * lerp(0.6, 2.4, ease(k, 0.4)) * raio_toca
		o.mat.albedo_color = Color(1, 0.97, 0.85, 0.85 * (1.0 - k))


func _impacto(m: Dictionary) -> void:
	var bq = buracos[int(m.i)]
	var onda: Dictionary = ondas[_onda_prox]
	_onda_prox = (_onda_prox + 1) % ondas.size()
	onda.t0 = t
	onda.mi.translation = bq.p3 + Vector3(0, ALT_BEIRA + 0.04, 0)
	if m.get("erro", false):
		bq.terra.restart()
		bq.terra.emitting = true
	else:
		bq.faiscas.translation = m.p3 - bq.p3
		bq.faiscas.restart()
		bq.faiscas.emitting = true
	tremor = max(tremor, 0.45 if not m.get("erro", false) else 0.25)


## particulas de uma toca: terra (martelada no vazio) e faiscas (na cabeca)
func _particulas_toca(pai: Spatial) -> Array:
	var terra := CPUParticles.new()
	_mb_ini()
	_mb_add(_icosa(0.09, 0.3, null), Transform(), Color(1, 1, 1))
	terra.mesh = _mb_fim()
	terra.material_override = mat_cena
	terra.emitting = false
	terra.one_shot = true
	terra.explosiveness = 1.0
	terra.amount = 14
	terra.lifetime = 0.8
	terra.direction = Vector3(0, 1, 0)
	terra.spread = 55.0
	terra.initial_velocity = 4.2
	terra.initial_velocity_random = 0.4
	terra.gravity = Vector3(0, -14, 0)
	terra.angular_velocity = 300.0
	terra.scale_amount = 1.2
	terra.scale_amount_random = 0.6
	terra.color = Color("#B87A45")
	terra.translation = Vector3(0, ALT_BEIRA, 0)
	_sem_sombra(terra)
	pai.add_child(terra)
	var fa := CPUParticles.new()
	fa.mesh = pecas.estrela
	fa.material_override = mat_brilho
	fa.emitting = false
	fa.one_shot = true
	fa.explosiveness = 1.0
	fa.amount = 10
	fa.lifetime = 0.55
	fa.direction = Vector3(0, 1, 0)
	fa.spread = 85.0
	fa.initial_velocity = 5.0
	fa.gravity = Vector3(0, -9, 0)
	fa.angular_velocity = 400.0
	fa.scale_amount = 1.3
	_sem_sombra(fa)
	pai.add_child(fa)
	return [terra, fa]


## a cada quadro: brontossauro, pterodatilos e a camera (tremor)
func _animar_cenario(delta: float) -> void:
	if not bronto.empty():
		bronto.x += delta * 0.9
		if bronto.x > 18.0:
			bronto.x = -18.0
		var x: float = bronto.x
		var z := campo_z - campo_meia.y - 1.2
		var y := _altura(Vector2(x, z)) + 2.05 * 0.5
		bronto.raiz.translation = Vector3(x, y + abs(sin(t * 2.2)) * 0.05, z)
		for k in 4:
			var fase := 0.0 if k == 0 or k == 3 else PI
			bronto.pernas[k].rotation.z = sin(t * 2.2 + fase) * 0.35
		bronto.pesc.rotation.z = sin(t * 0.9) * 0.08
		bronto.filhote.rotation.z = sin(t * 3.0) * 0.04
	for pt in pteros:
		var a: float = t * 0.22 + float(pt.fase)
		var rr: float = pt.raio
		var c := Vector3(0, float(pt.alt), campo_z - campo_meia.y - 1.0)
		var pos := c + Vector3(cos(a) * rr, sin(t * 0.7 + float(pt.fase)) * 0.3, sin(a) * 1.8)
		pt.raiz.translation = pos
		# voa para onde esta indo, inclinado na curva
		var vel := Vector3(-sin(a) * rr, 0, cos(a) * 1.8)
		pt.raiz.rotation = Vector3(0, atan2(vel.x, vel.z), -0.35 * sign(rr))
		var bate := sin(t * 7.0 + float(pt.fase))
		pt.asas[0].rotation.z = -bate * 0.6
		pt.asas[1].rotation.z = bate * 0.6
	camera.transform = cam_base
	if tremor > 0.0:
		camera.translation += Vector3(rand_range(-1, 1), rand_range(-1, 1), 0) * tremor * 0.14


# =============================================================================
#  3D: JANELINHAS DOS 4 DINOS DO COMO JOGAR (cada uma com o seu mundo)
# =============================================================================

func _criar_retrato(tipo: int, visual: int, tam: int) -> Dictionary:
	var vp := Viewport.new()
	vp.size = Vector2(tam, tam)
	vp.own_world = true
	vp.transparent_bg = false
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_DISABLED
	vp.usage = Viewport.USAGE_3D
	vp.shadow_atlas_size = 0
	vp.gui_disable_input = true
	vp.fxaa = true
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9EE0FF")
	env.ambient_light_color = Color("#FFFFFF")
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var lz := DirectionalLight.new()
	lz.rotation_degrees = Vector3(-54, -30, 0)
	lz.light_energy = 0.9
	vp.add_child(lz)
	var raiz := Spatial.new()
	vp.add_child(raiz)
	if malha_mini.empty():
		_mb_ini()
		_mb_add(_torno([Vector2(raio_toca, ALT_BEIRA), Vector2(raio_toca + 0.2, ALT_BEIRA), Vector2(raio_toca * 1.5, 0.18),
			Vector2(raio_toca * 2.05, 0.0), Vector2(4.5, -0.05), Vector2(4.5, -0.3)], 24, 0.0), Transform(), Color("#F59E4E"))
		malha_mini["chao"] = _mb_fim()
		_mb_ini()
		_mb_add(_torno([Vector2(raio_toca, ALT_BEIRA), Vector2(raio_toca * 0.9, -2.9), Vector2(0, -2.9)], 24, 0.0), Transform(), Color("#2A1206"))
		malha_mini["buraco"] = _mb_fim()
	_mi(raiz, malha_mini.chao, mat_cena)
	_mi(raiz, malha_mini.buraco, mat_escuro)
	var rig := _montar_rig(raiz)
	_visual_rig(rig, visual)
	rig.raiz.visible = true
	rig.raiz.translation = Vector3(0, ALT_BEIRA, 0)
	var cam := Camera.new()
	cam.fov = 30.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 5.4, 5.6), Vector3(0, 1.15, 0), Vector3.UP)
	var b := {"tipo": tipo, "fase": "cima", "tf": 1.0, "alt": 1.0, "piscar": 1.0, "olhar": 0.0, "susto": 0.0,
		"t_squash": -9.0, "capacete": tipo == CAPACETE, "especie": visual}
	return {"vp": vp, "rig": rig, "b": b}


func _animar_retratos(delta: float) -> void:
	var ver := estado == VITRINE and cena_vit == 1 and not menu_aberto
	for k in retratos.size():
		var rt: Dictionary = retratos[k]
		rt.vp.render_target_update_mode = Viewport.UPDATE_ALWAYS if ver else Viewport.UPDATE_DISABLED
		if not ver:
			continue
		var b: Dictionary = rt.b
		b.tf = fmod(t + k * 0.9, 3.2) + 0.45
		b.fase = "cima"
		b.olhar = sin(t * 1.1 + k) * 0.8
		b.piscar = fmod(t + k * 0.7, 2.9) - 0.13
		if int(b.tipo) == ESPINHO and fmod(t, 2.4) < 0.7:
			b.fase = "espetou"
			b.tf = fmod(t, 2.4)
		_aplicar_pose(rt.rig, _pose_dino(b, k * 1.3))


# =============================================================================
#  DESENHO 2D: MARTELO DO LOGO
# =============================================================================

## martelo de brinquedo: a ponta do cabo (pivo) gira; ang = 0 bate em alvo
func _desenhar_martelo(ci: CanvasItem, alvo: Vector2, ang: float, u: float, a: float) -> void:
	# martelo das cavernas: pedra redonda amarrada num cabo de osso
	var L := 1.9 * u
	var rx := 0.42 * u           # pedra: meia largura
	var ry := 0.62 * u           # pedra: meia altura
	var pivo := alvo + Vector2(L, -ry)
	ci.draw_set_transform(pivo, ang, Vector2(1, 1))
	var tinta := _ca(C_TINTA, a)
	var osso := _ca(Color("#FFF1D2"), a)
	var couro := _ca(Color("#D9642A"), a)
	# cabo de osso (com os dois carocinhos na ponta)
	var cabo := Rect2(Vector2(-L, -0.09 * u), Vector2(L + 0.12 * u, 0.18 * u))
	for sy in [-1.0, 1.0]:
		_circ(ci, Vector2(0.14 * u, sy * 0.09 * u), 0.12 * u + 4.0, tinta)
	ci.draw_rect(cabo.grow(4.0), tinta)
	ci.draw_rect(cabo, osso)
	for sy in [-1.0, 1.0]:
		_circ(ci, Vector2(0.14 * u, sy * 0.09 * u), 0.12 * u, osso)
	ci.draw_rect(Rect2(Vector2(-L, 0.02 * u), Vector2(L, 0.05 * u)), _ca(Color("#EAD3A8"), a))
	# pegada de couro
	ci.draw_rect(Rect2(Vector2(-0.5 * u, -0.12 * u), Vector2(0.36 * u, 0.24 * u)), couro)
	for k in 3:
		ci.draw_rect(Rect2(Vector2(-0.48 * u + k * 0.12 * u, -0.12 * u), Vector2(0.03 * u, 0.24 * u)), _ca(Color("#B84E1E"), a))
	# a pedra
	_elipse(ci, Vector2(-L, 0), rx + 4.0, ry + 4.0, tinta)
	_elipse(ci, Vector2(-L, 0), rx, ry, _ca(Color("#9EA6C8"), a))
	_elipse(ci, Vector2(-L + rx * 0.22, ry * 0.08), rx * 0.72, ry * 0.86, _ca(Color("#8790B6"), a))
	_elipse(ci, Vector2(-L - rx * 0.12, -ry * 0.05), rx * 0.66, ry * 0.8, _ca(Color("#A9B1D2"), a))
	_elipse(ci, Vector2(-L - rx * 0.4, -ry * 0.45), rx * 0.2, ry * 0.14, _ca(Color("#DCE1F4"), a))
	# tiras de couro amarrando
	for sy in [-1.0, 1.0]:
		var y: float = sy * ry * 0.28
		var w: float = rx * sqrt(1.0 - pow(y / ry, 2)) + 2.0
		ci.draw_rect(Rect2(Vector2(-L - w, y - 0.07 * u - 3.0), Vector2(w * 2.0, 0.14 * u + 6.0)), tinta)
		ci.draw_rect(Rect2(Vector2(-L - w + 3.0, y - 0.07 * u), Vector2(w * 2.0 - 6.0, 0.14 * u)), couro)
	_circ(ci, Vector2(-L + rx * 0.9, 0), 0.11 * u + 4.0, tinta)
	_circ(ci, Vector2(-L + rx * 0.9, 0), 0.11 * u, _ca(Color("#B84E1E"), a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


# =============================================================================
#  DESENHO: EFEITOS (martelos, particulas, POW, pontos)
# =============================================================================

func _d_efeitos(ci: Node2D) -> void:
	# brilho em volta dos dinos de ouro
	for bq in buracos:
		var b: Dictionary = bq.b
		if not b.empty() and b.tipo == OURO and b.alt > 0.6 and b.fase != "bateu":
			for k in 4:
				var a = t * 2.0 + TAU * k / 4.0
				var sp: Vector2 = bq.cab2d + Vector2(cos(a) * bq.rx * 1.05, sin(a) * bq.rx * 0.7)
				var tw := 0.5 + 0.5 * sin(t * 9.0 + k * 2.0)
				_poly(ci, _pts_estrela(sp, 16.0 * tw + 6.0, 5.0, 4, t), Color(1.0, 0.95, 0.6, 0.9))
	# particulas
	for p in part:
		if p.vida < 0.0:
			continue
		var k: float = p.vida / p.dur
		var a: float = 1.0 - k * k
		match p.forma:
			"estrela":
				_poly(ci, _pts_estrela(p.pos, p.tam, p.tam * 0.45, 5, p.rot), _ca(p.cor, a))
			"brilho":
				_poly(ci, _pts_estrela(p.pos, p.tam, p.tam * 0.25, 4, p.rot), _ca(p.cor, a))
			_:
				_circ(ci, p.pos, p.tam * (1.0 - k * 0.4), _ca(p.cor, a))
	# POW! e pontos
	for f in fx:
		var dt: float = t - float(f.t0)
		if dt < 0.0:
			continue
		var k: float = dt / f.dur
		if f.tipo == "pow":
			var s: float = min(1.0, dt / 0.07) * (1.0 + 0.1 * sin(dt * 30.0) * (1.0 - k))
			var a := 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
			ci.draw_set_transform(f.pos, f.rot, Vector2(s, s))
			var r: float = f.u * 0.78
			_poly(ci, _pts_estrela(Vector2(0, 14), r + 8.0, r * 0.62 + 8.0, 11, f.rot), _ca(C_TINTA, a))
			_poly(ci, _pts_estrela(Vector2(0, 8), r, r * 0.62, 11, f.rot), _ca(Color(f.cor.r * 0.6, f.cor.g * 0.6, f.cor.b * 0.6), a))
			_poly(ci, _pts_estrela(Vector2.ZERO, r + 8.0, r * 0.62 + 8.0, 11, f.rot), _ca(C_TINTA, a))
			_poly(ci, _pts_estrela(Vector2.ZERO, r, r * 0.62, 11, f.rot), _ca(f.cor, a))
			_poly(ci, _pts_estrela(Vector2.ZERO, r * 0.62, r * 0.42, 11, f.rot + 0.2), _ca(C_BRANCO, a * 0.85))
			var tam := int(clamp(f.u * 0.34, 26, 52))
			_txt_fx(ci, "titulo", tam, Vector2.ZERO, f.txt, _ca(C_VERMELHO if f.cor != C_VERMELHO else C_BRANCO, a), _ca(C_TINTA, a), 3.0)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
		else:
			var s2: float = 0.6 + 0.4 * min(1.0, dt / 0.1) + 0.15 * max(0.0, 1.0 - dt / 0.2)
			var a2 := 1.0 if k < 0.65 else 1.0 - (k - 0.65) / 0.35
			var pos: Vector2 = f.pos + Vector2(0, -110.0 * ease(k, 0.5))
			ci.draw_set_transform(pos, 0.0, Vector2(s2, s2))
			_txt_fx(ci, "titulo", 50, Vector2.ZERO, f.txt, _ca(f.cor, a2), _ca(C_TINTA, a2), 4.0)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


# =============================================================================
#  DESENHO: PLACAR (HUD)
# =============================================================================

func _d_hud(ci: Node2D) -> void:
	if not estado in [CONTAGEM, JOGO, FIM]:
		return
	# pontos
	var rp := Rect2(30, 24, 430, 150)
	_painel(ci, rp, C_CREME)
	_txt(ci, "forte", 26, Vector2(rp.position.x + 34, 62), "PONTOS", Color("#8A6A55"), -1)
	_txt(ci, "titulo", 66, Vector2(rp.position.x + 30, 122), str(int(round(pontos_vis))), C_TINTA, -1)
	if combo >= 2 and estado == JOGO:
		var m := _mult_combo()
		var rc := Rect2(44, 184, 300 if m > 1 else 250, 58)
		var pulso := 1.0 + 0.04 * sin(t * 12.0)
		_painel(ci, rc, C_LARANJA if m > 1 else C_AMARELO, C_TINTA, 5, 29, 6.0)
		var txt := "COMBO x%d" % m if m > 1 else "%d SEGUIDOS" % combo
		ci.draw_set_transform(rc.position + rc.size * 0.5, 0.0, Vector2(pulso, pulso))
		_txt(ci, "titulo", 28, Vector2.ZERO, txt, C_BRANCO if m > 1 else C_TINTA, 0, 4 if m > 1 else 0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
	# relogio
	var c := Vector2(W / 2.0, 104)
	var r := 78.0
	var frac := tempo_rest / tempo_total if estado == JOGO else (1.0 if estado == CONTAGEM else 0.0)
	var cor := C_VERDE
	if tempo_rest <= RETA_FINAL and estado == JOGO:
		cor = C_VERMELHO
	elif frac < 0.5:
		cor = C_AMARELO
	var pul := 1.0
	if estado == JOGO and tempo_rest <= 5.0:
		pul = 1.0 + 0.08 * abs(sin(t * PI * 2.0))
	ci.draw_set_transform(c, 0.0, Vector2(pul, pul))
	_circ(ci, Vector2(0, 10), r + 8.0, Color(0, 0, 0, 0.25))
	_elipse_b(ci, Vector2.ZERO, r, r, C_CREME, 6.0)
	if frac > 0.0:
		var p := PoolVector2Array([Vector2.ZERO])
		var n := int(max(2, 60 * frac))
		for k in n + 1:
			var a = -PI / 2 + TAU * frac * k / n
			p.append(Vector2(cos(a), sin(a)) * (r - 10.0))
		_poly(ci, p, cor)
	_circ(ci, Vector2.ZERO, r - 30.0, C_CREME)
	var seg := int(ceil(tempo_rest)) if estado != CONTAGEM else int(tempo_total)
	_txt(ci, "titulo", 48 if seg < 100 else 40, Vector2(0, 2), str(seg), C_TINTA)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
	# recorde
	var rr := Rect2(W - 460, 24, 430, 150)
	var bateu := pontos > melhor_recorde() and melhor_recorde() > 0
	_painel(ci, rr, C_AMARELO if bateu else C_CREME)
	_txt(ci, "forte", 26, Vector2(rr.end.x - 34, 62), "NOVO RECORDE!" if bateu else "RECORDE", Color("#8A6A55") if not bateu else C_TINTA, 1)
	_txt(ci, "titulo", 66, Vector2(rr.end.x - 30, 122), str(int(max(melhor_recorde(), pontos if bateu else 0))), C_TINTA, 1)
	_trofeu(ci, Vector2(rr.position.x + 62, 99), 1.0)
	# reta final
	if reta_final and estado == JOGO:
		var rb := Rect2(W / 2.0 - 260, 196, 520, 60)
		var a := 0.75 + 0.25 * sin(t * 10.0)
		_painel(ci, rb, _ca(C_VERMELHO, a), C_TINTA, 5, 30, 6.0)
		_txt(ci, "titulo", 26, rb.position + rb.size * 0.5, "RETA FINAL · PONTOS x2", C_BRANCO)


func _trofeu(ci: CanvasItem, c: Vector2, e: float) -> void:
	var ouro := Color("#FFC21F")
	_arco(ci, c + Vector2(-26, -14) * e, 16.0 * e, PI * 0.5, PI * 1.5, C_TINTA, 12.0 * e)
	_arco(ci, c + Vector2(26, -14) * e, 16.0 * e, -PI * 0.5, PI * 0.5, C_TINTA, 12.0 * e)
	_arco(ci, c + Vector2(-26, -14) * e, 16.0 * e, PI * 0.5, PI * 1.5, ouro, 6.0 * e)
	_arco(ci, c + Vector2(26, -14) * e, 16.0 * e, -PI * 0.5, PI * 0.5, ouro, 6.0 * e)
	var copa := PoolVector2Array([Vector2(-30, -36), Vector2(30, -36), Vector2(22, 4), Vector2(8, 16), Vector2(-8, 16), Vector2(-22, 4)])
	var copa_b := PoolVector2Array()
	var copa_e := PoolVector2Array()
	for q in copa:
		copa_b.append(c + q * 1.16 * e + Vector2(0, -2))
		copa_e.append(c + q * e)
	_poly(ci, copa_b, C_TINTA)
	_poly(ci, copa_e, ouro)
	ci.draw_rect(Rect2(c + Vector2(-6, 14) * e, Vector2(12, 16) * e), C_TINTA)
	ci.draw_rect(Rect2(c + Vector2(-24, 28) * e, Vector2(48, 14) * e).grow(3), C_TINTA)
	ci.draw_rect(Rect2(c + Vector2(-24, 28) * e, Vector2(48, 14) * e), ouro)
	_elipse(ci, c + Vector2(-12, -22) * e, 5.0 * e, 10.0 * e, Color(1, 1, 1, 0.6))


# =============================================================================
#  DESENHO: TELAS (vitrine, contagem, fim, menu, aprender)
# =============================================================================

func _d_tela(ci: Node2D) -> void:
	match estado:
		VITRINE:
			_tela_vitrine(ci)
		CONTAGEM:
			_tela_contagem(ci)
		JOGO:
			if t_estado < 0.7:
				var k := t_estado / 0.7
				_texto_grande(ci, "JÁ!", C_VERDE, 1.0 + k * 0.5, 1.0 - k)
		FIM:
			_tela_fim(ci)
		APRENDER:
			_tela_aprender(ci)
	# avisos grandes
	if not avisos.empty():
		var av = avisos[0]
		var dt: float = t - float(av.t0)
		var k: float = dt / av.dur
		var s: float = 0.5 + 0.5 * min(1.0, dt / 0.12) + 0.08 * sin(dt * 18.0) * max(0.0, 1.0 - dt * 2.0)
		var a := 1.0 if k < 0.75 else 1.0 - (k - 0.75) / 0.25
		ci.draw_set_transform(Vector2(W / 2.0, 470), sin(t * 3.0) * 0.03, Vector2(s, s))
		_txt_fx(ci, "titulo", 110, Vector2.ZERO, av.txt, _ca(av.cor, a), _ca(C_TINTA, a), 8.0)
		if av.sub != "":
			_txt_fx(ci, "titulo", 44, Vector2(0, 95), av.sub, _ca(C_BRANCO, a), _ca(C_TINTA, a), 5.0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
	# confete
	for c in confete:
		ci.draw_set_transform(c.pos, c.rot, Vector2(1.0, 0.35 + 0.65 * abs(sin(t * 4.0 + c.fase))))
		ci.draw_rect(Rect2(-c.tam * 0.5, -c.tam * 0.3, c.tam, c.tam * 0.6), c.cor)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
	# fichas (modo ficha)
	if cfg.modo == "ficha" and not menu_aberto and estado != APRENDER:
		var txt := "FICHAS: %d" % int(cfg.creditos)
		var lw := _larg("forte", 26, txt) + 48
		var rf := Rect2(W - lw - 24, H - 66, lw, 48)
		var flash := t - _t_ficha < 0.8
		_painel(ci, rf, C_AMARELO if flash else _ca(C_CREME, 0.92), C_TINTA, 4, 24, 0.0)
		_txt(ci, "forte", 26, rf.position + rf.size * 0.5, txt, C_TINTA)
	if menu_aberto:
		_tela_menu(ci)


func _texto_grande(ci: CanvasItem, s: String, cor: Color, esc: float, a: float, y: float = 540.0) -> void:
	ci.draw_set_transform(Vector2(W / 2.0, y), 0.0, Vector2(esc, esc))
	_txt_fx(ci, "titulo", 200, Vector2.ZERO, s, _ca(cor, a), _ca(C_TINTA, a), 12.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


func _logo(ci: CanvasItem, c: Vector2, tam: int) -> void:
	var s := "TOCA DO DINO"
	var larg_total := 0.0
	var ls := []
	for ch in s:
		var lw := _larg("titulo", tam, ch, 10) if ch != " " else tam * 0.42
		ls.append(lw)
		larg_total += lw - tam * 0.06
	var x := c.x - larg_total * 0.5
	for k in s.length():
		var ch: String = s[k]
		var dy := sin(t * 4.0 + k * 0.55) * tam * 0.07
		var pos := Vector2(x + ls[k] * 0.5, c.y + dy)
		var cl: Color = CORES_LETRAS[k % CORES_LETRAS.size()]
		_txt(ci, "titulo", tam, pos + Vector2(tam * 0.02, tam * 0.16), ch, Color(0, 0, 0, 0.25), 0, 10)
		for q in range(6, 0, -1):
			_txt(ci, "titulo", tam, pos + Vector2(0, q * tam * 0.018), ch, Color(cl.r * 0.55, cl.g * 0.55, cl.b * 0.6), 0, 10)
		_txt(ci, "titulo", tam, pos, ch, cl, 0, 10)
		x += ls[k] - tam * 0.06
	# marteladinha no "O" do fim
	var bate := fmod(t, 1.6)
	var ang := 0.7
	if bate < 0.1:
		ang = lerp(0.7, 0.0, bate / 0.1)
	elif bate < 0.5:
		ang = 0.0
	elif bate < 0.8:
		ang = lerp(0.0, 0.7, (bate - 0.5) / 0.3)
	var alvo := Vector2(c.x + larg_total * 0.5 - ls[ls.size() - 1] * 0.45, c.y - tam * 0.42)
	if bate < 0.25:
		var k := bate / 0.25
		_poly(ci, _pts_estrela(alvo, tam * 0.5 * (0.5 + k), tam * 0.22 * (0.5 + k), 8), Color(1.0, 0.9, 0.3, 1.0 - k))
	_desenhar_martelo(ci, alvo, ang, tam * 0.38, 1.0)


func _tela_vitrine(ci: CanvasItem) -> void:
	var a := 0.0
	if cena_vit > 0:
		a = clamp(t_cena / 0.35, 0.0, 1.0) * clamp((7.0 - t_cena) / 0.35, 0.0, 1.0)
	if a > 0.0:
		ci.draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.05, 0.1, 0.45 * a))
	var y_logo := 165.0
	_logo(ci, Vector2(W / 2.0 - 40, y_logo), 120)
	# faixa vermelha
	var rb := Rect2(W / 2.0 - 330, y_logo + 92, 660, 64)
	_painel(ci, rb, C_VERMELHO, C_TINTA, 5, 32, 8.0)
	_txt(ci, "titulo", 30, rb.position + rb.size * 0.5, "MARTELE OS DINOSSAUROS!", C_BRANCO)
	# cartoes
	if a > 0.0:
		var r := Rect2(W / 2.0 - 760, 350 + (1.0 - a) * 60.0, 1520, 560)
		if cena_vit == 1:
			_cartao_como_jogar(ci, r, a)
		else:
			_cartao_recordes(ci, r, a)
	# chamada
	var pisca := 0.5 + 0.5 * sin(t * 5.0)
	var cr := Rect2(W / 2.0 - 520, H - 140, 1040, 100)
	var sem: bool = cfg.modo == "ficha" and not _pode_jogar()
	var tremer := Vector2(sin(t * 60.0) * 10.0, 0) if t - _t_sem_ficha < 0.4 else Vector2.ZERO
	cr.position += tremer
	_painel(ci, cr, C_AMARELO.linear_interpolate(C_BRANCO, pisca * 0.35), C_TINTA, 6, 50, 10.0)
	var chamada := "APERTE UM BOTÃO PARA JOGAR!"
	if sem:
		chamada = "INSIRA A FICHA PARA JOGAR!"
		if int(cfg.fichas_partida) > 1:
			chamada = "INSIRA %d FICHAS  (%d/%d)" % [int(cfg.fichas_partida), int(cfg.creditos), int(cfg.fichas_partida)]
	_txt(ci, "titulo", _cabe("titulo", 40, chamada, cr.size.x - 70), cr.position + cr.size * 0.5, chamada, C_TINTA)


func _cartao_como_jogar(ci: CanvasItem, r: Rect2, a: float) -> void:
	_painel(ci, r, _ca(C_CREME, a), _ca(C_TINTA, a))
	_txt(ci, "titulo", 48, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 62), "COMO JOGAR", _ca(C_TINTA, a))
	_txt(ci, "texto", 28, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 112),
		"O dino subiu? Bata no botão da toca dele!", _ca(Color("#6B5446"), a))
	var itens := [[NORMAL, "FILHOTE", "+100", C_VERDE], [OURO, "DINO DE OURO", "+300", C_LARANJA],
		[CAPACETE, "CASCA DE OVO", "2 MARTELADAS", C_AZUL], [ESPINHO, "ESPINHOSSAURO", "NÃO BATA!", C_VERMELHO]]
	for k in 4:
		var cx = r.position.x + r.size.x * (k + 0.5) / 4.0
		# janelinha com o dino 3D (quinas cortadas)
		var rj := Rect2(cx - 132, r.position.y + 148, 264, 264)
		_poly(ci, _pts_chanfro(rj.grow(6), 30), _ca(itens[k][3], a))
		_poly(ci, _pts_chanfro(rj.grow(2), 26), _ca(C_TINTA, a))
		if k < retratos.size():
			var pts := _pts_chanfro(rj, 22)
			var uvs := PoolVector2Array()
			for q in pts:
				uvs.append((q - rj.position) / rj.size)
			ci.draw_polygon(pts, PoolColorArray([Color(1, 1, 1, a)]), uvs, retratos[k].vp.get_texture())
		_txt(ci, "titulo", _cabe("titulo", 30, itens[k][1], 290), Vector2(cx, r.position.y + 452), itens[k][1], _ca(C_TINTA, a))
		var lw := _larg("titulo", 26, itens[k][2]) + 40
		var rp := Rect2(cx - lw * 0.5, r.position.y + 482, lw, 46)
		_painel(ci, rp, _ca(itens[k][3], a), _ca(C_TINTA, a), 4, 23, 0.0)
		_txt(ci, "titulo", 26, rp.position + rp.size * 0.5, itens[k][2], _ca(C_BRANCO, a), 0, 3)


func _cartao_recordes(ci: CanvasItem, r: Rect2, a: float) -> void:
	_painel(ci, r, _ca(C_CREME, a), _ca(C_TINTA, a))
	var lt := _larg("titulo", 48, "RECORDES")
	var x0 := r.position.x + r.size.x * 0.5 - (lt + 90) * 0.5
	_trofeu(ci, Vector2(x0 + 30, r.position.y + 66), 0.9)
	_txt(ci, "titulo", 48, Vector2(x0 + 90, r.position.y + 66), "RECORDES", _ca(C_TINTA, a), -1)
	if recordes.empty():
		_txt(ci, "texto", 34, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 300), "Ninguém jogou ainda. Seja o primeiro!", _ca(Color("#6B5446"), a))
		return
	var medalhas := [Color("#FFC21F"), Color("#C9D3DD"), Color("#E09A5B"), Color("#B9A79A"), Color("#B9A79A")]
	for k in recordes.size():
		var y = r.position.y + 160 + k * 80
		var linha := Rect2(r.position.x + 300, y - 34, r.size.x - 600, 68)
		_painel(ci, linha, _ca(C_AMARELO if k == 0 else C_BRANCO, a), _ca(C_TINTA, a), 4, 34, 0.0)
		_elipse_b(ci, Vector2(linha.position.x + 40, y), 24, 24, _ca(medalhas[k], a), 4.0, _ca(C_TINTA, a))
		_txt(ci, "titulo", 26, Vector2(linha.position.x + 40, y), str(k + 1), _ca(C_TINTA, a))
		_txt(ci, "titulo", 40, Vector2(linha.position.x + 90, y), str(recordes[k].pontos), _ca(C_TINTA, a), -1)
		_txt(ci, "texto", 28, Vector2(linha.end.x - 34, y), str(recordes[k].data), _ca(Color("#6B5446"), a), 1)


func _tela_contagem(ci: CanvasItem) -> void:
	var n := int(ceil(CONTA - t_estado))
	var k := fmod(t_estado, 1.0)
	var s := 1.4 - 0.4 * ease(min(1.0, k / 0.25), 0.4)
	var a := 1.0 if k < 0.8 else 1.0 - (k - 0.8) / 0.2
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.05, 0.1, 0.25))
	_texto_grande(ci, str(max(1, n)), [C_VERDE, C_AMARELO, C_LARANJA][int(clamp(n - 1, 0, 2))], s, a)
	_txt_fx(ci, "titulo", 44, Vector2(W / 2.0, 760), "PREPARE O MARTELO!", C_BRANCO, C_TINTA, 5.0)


func _tela_fim(ci: CanvasItem) -> void:
	var k: float = clamp(t_estado / 0.4, 0.0, 1.0)
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.05, 0.1, 0.5 * k))
	var r := Rect2(W / 2.0 - 560, 250 + (1.0 - ease(k, 0.3)) * 500.0, 1120, 700)
	_painel(ci, r, C_CREME)
	var cx := r.position.x + r.size.x * 0.5
	var titulo := "NOVO RECORDE!" if novo_recorde else "FIM DE JOGO!"
	var faixa := Rect2(cx - 420, r.position.y - 46, 840, 100)
	_painel(ci, faixa, C_AMARELO if novo_recorde else C_VERMELHO, C_TINTA, 6, 50, 8.0)
	_txt(ci, "titulo", 52, faixa.position + faixa.size * 0.5, titulo, C_TINTA if novo_recorde else C_BRANCO, 0)
	# estrelas
	for e in 3:
		var sc := Vector2(cx + (e - 1) * 150, r.position.y + 150 - (20.0 if e == 1 else 0.0))
		var ativa = e < estrelas
		var te = t_estado - 0.6 - e * 0.35
		var s := 1.0
		if ativa and te < 0.0:
			ativa = false
		elif ativa and te < 0.25:
			s = 1.0 + 0.6 * sin(te / 0.25 * PI)
		_poly(ci, _pts_estrela(sc, 66.0 * s + 7.0, 30.0 * s + 5.0), C_TINTA)
		_poly(ci, _pts_estrela(sc, 66.0 * s, 30.0 * s), C_AMARELO if ativa else Color("#D9CDB8"))
		if ativa:
			_poly(ci, _pts_estrela(sc + Vector2(-8, -8), 24.0 * s, 10.0 * s), Color(1, 1, 1, 0.6))
	# pontos
	_txt(ci, "forte", 30, Vector2(cx, r.position.y + 262), "SEUS PONTOS", Color("#8A6A55"))
	var pv := int(min(float(pontos), pontos * clamp((t_estado - 0.3) / 1.2, 0.0, 1.0)))
	_txt(ci, "titulo", 120, Vector2(cx, r.position.y + 350), str(pv), C_TINTA, 0, 0)
	# numeros da partida
	var dados := [["ACERTOS", str(acertos)], ["MELHOR COMBO", str(melhor_combo)], ["RECORDE", str(melhor_recorde())]]
	for d in 3:
		var bx = cx + (d - 1) * 340
		var rb := Rect2(bx - 150, r.position.y + 440, 300, 120)
		_painel(ci, rb, C_BRANCO, C_TINTA, 4, 24, 0.0)
		_txt(ci, "forte", 22, Vector2(bx, rb.position.y + 34), dados[d][0], Color("#8A6A55"))
		_txt(ci, "titulo", 46, Vector2(bx, rb.position.y + 82), dados[d][1], C_TINTA)
	if pos_recorde > 0:
		_txt(ci, "forte", 28, Vector2(cx, r.position.y + 600), "VOCÊ ENTROU NO %dº LUGAR DOS RECORDES!" % (pos_recorde + 1), C_LARANJA)
	if t_estado > 2.5:
		var pisca := 0.55 + 0.45 * sin(t * 5.0)
		var txt := "APERTE UM BOTÃO PARA JOGAR DE NOVO" if _pode_jogar() else "INSIRA A FICHA PARA JOGAR DE NOVO"
		_txt(ci, "titulo", 30, Vector2(cx, r.end.y - 48), txt, _ca(C_TINTA, pisca))


func _tela_menu(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.03, 0.08, 0.72))
	var r := Rect2(W / 2.0 - 620, 70, 1240, 940)
	_painel(ci, r, C_CREME)
	_txt(ci, "titulo", 44, Vector2(r.position.x + 60, r.position.y + 62), "CONFIGURAÇÃO", C_TINTA, -1)
	_txt(ci, "texto", 22, Vector2(r.end.x - 60, r.position.y + 62), "TOCA DO DINO %s" % VERSAO, Color("#8A6A55"), 1)
	var y0 := r.position.y + 140
	for k in ITENS_MENU.size():
		var item: String = ITENS_MENU[k]
		var y = y0 + k * 52
		var sel = k == menu_i
		if sel:
			_painel(ci, Rect2(r.position.x + 36, y - 24, r.size.x - 72, 48), C_AMARELO, C_TINTA, 4, 24, 0.0)
		_txt(ci, "forte", 28, Vector2(r.position.x + 70, y), ROTULOS_MENU[item], C_TINTA, -1)
		var v := _valor_menu(item)
		if v != "":
			var cor := C_VERMELHO if item == "zerar" else C_TINTA
			_txt(ci, "titulo", 28, Vector2(r.end.x - 110, y), v, cor, 1)
			if sel and not item in ["aprender", "zerar"]:
				var xv := r.end.x - 110 - _larg("titulo", 28, v) - 30
				_poly(ci, PoolVector2Array([Vector2(xv, y - 12), Vector2(xv, y + 12), Vector2(xv - 16, y)]), C_TINTA)
				_poly(ci, PoolVector2Array([Vector2(r.end.x - 90, y - 12), Vector2(r.end.x - 90, y + 12), Vector2(r.end.x - 74, y)]), C_TINTA)
	var rodape := "CIMA/BAIXO escolhe · ESQ/DIR muda · OK confirma · 9 ou VOLTAR salva e sai"
	_txt(ci, "texto", 22, Vector2(W / 2.0, r.end.y - 72), rodape, Color("#6B5446"))
	var info := "Botões: %s · Ficha: %s · Serviço: %s" % ["aprendidos" if _botoes_aprendidos() else "de fábrica (teclado e controle)",
		"aprendida" if cod_ficha != "" else "tecla F", "aprendido" if cod_servico != "" else "não"]
	_txt(ci, "texto", 22, Vector2(W / 2.0, r.end.y - 38), info, Color("#8A6A55"))
	if t - _t_menu_msg < 2.0:
		var rm := Rect2(W / 2.0 - 360, r.end.y - 150, 720, 60)
		_painel(ci, rm, C_VERDE, C_TINTA, 5, 32, 6.0)
		_txt(ci, "titulo", 28, rm.position + rm.size * 0.5, menu_msg, C_BRANCO, 0, 3)


func _tela_aprender(ci: CanvasItem) -> void:
	var n := buracos.size()
	# numeros nos buracos
	for i in n:
		var bq = buracos[i]
		var c: Vector2 = bq.c + Vector2(0, -bq.rx * 0.75)
		var feito = i < apr_codigos.size()
		var atual = i == apr_passo and _apr_fim < 0.0
		if atual:
			var pul := 1.0 + 0.12 * sin(t * 8.0)
			_elipse(ci, bq.c, bq.rx * 1.25 * pul + 8, bq.ry * 1.25 * pul + 8, Color(1, 0.85, 0.2, 0.35))
			ci.draw_polyline(_pts_elipse(bq.c, bq.rx * 1.2 * pul, bq.ry * 1.2 * pul, 0.0, TAU, 40) + PoolVector2Array([bq.c + Vector2(bq.rx * 1.2 * pul, 0)]),
				C_AMARELO, 8.0, AA)
		var cor := C_VERDE if feito else (C_AMARELO if atual else C_CREME)
		_elipse_b(ci, c, 52, 52, cor, 6.0)
		_txt(ci, "titulo", 52, c, str(i + 1), C_TINTA)
	# painel de cima
	var r := Rect2(W / 2.0 - 760, 24, 1520, 190)
	_painel(ci, r, C_CREME)
	var titulo := ""
	var sub := "Esc cancela"
	if _apr_fim >= 0.0:
		titulo = "BOTÕES GRAVADOS!"
		sub = ""
	elif apr_passo < n:
		titulo = "APERTE O BOTÃO DO BURACO %d" % (apr_passo + 1)
		sub = "Aperte cada botão na ordem dos números (de cima para baixo, da esquerda para a direita) · Esc cancela"
	elif apr_passo == n:
		titulo = "AGORA A FICHA: PONHA UMA MOEDA"
		sub = "Entrada do moedeiro no encoder. Sem moedeiro? Espere %d s para pular" % int(ceil(ESPERA_APRENDER - apr_t))
	else:
		titulo = "AGORA O BOTÃO DE SERVIÇO"
		sub = "Ele abre esta configuração. Não tem? Espere %d s para pular" % int(ceil(ESPERA_APRENDER - apr_t))
	_txt(ci, "titulo", _cabe("titulo", 50, titulo, r.size.x - 80), Vector2(W / 2.0, r.position.y + 72), titulo, C_TINTA)
	if sub != "":
		_txt(ci, "texto", _cabe("texto", 26, sub, r.size.x - 80), Vector2(W / 2.0, r.position.y + 140), sub, Color("#6B5446"))
	if apr_passo >= n and _apr_fim < 0.0:
		var fr: float = clamp(1.0 - apr_t / ESPERA_APRENDER, 0.0, 1.0)
		ci.draw_rect(Rect2(r.position.x + 40, r.end.y - 22, (r.size.x - 80) * fr, 10), C_LARANJA)
	if t - _t_apr_msg < 1.5:
		var rm := Rect2(W / 2.0 - 400, 240, 800, 70)
		_painel(ci, rm, C_VERMELHO, C_TINTA, 5, 35, 6.0)
		_txt(ci, "titulo", 30, rm.position + rm.size * 0.5, apr_msg, C_BRANCO, 0, 3)


# =============================================================================
#  SOM: tudo sintetizado aqui (sem arquivos de audio)
# =============================================================================

func _db(v: int) -> float:
	return -80.0 if v <= 0 else linear2db(v / 10.0)


func _preparar_sons() -> void:
	for k in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_canais.append(p)
		_t_canal.append(-9.0)
	_musica = AudioStreamPlayer.new()
	_musica.volume_db = -80.0
	add_child(_musica)
	# cada nota: [inicio, duracao, freq inicial, freq final, forma, volume, decaimento, vibrato]
	var defs := {
		"pop": [[0.0, 0.1, 330.0, 900.0, "sen", 0.55, 14.0], [0.0, 0.03, 1800.0, 900.0, "ruido", 0.08, 60.0]],
		"pow": [[0.0, 0.18, 190.0, 55.0, "sen", 0.95, 14.0], [0.0, 0.07, 2000.0, 400.0, "ruido", 0.45, 40.0],
			[0.0, 0.12, 620.0, 280.0, "qua", 0.18, 22.0]],
		"plinc": [[0.0, 0.5, 1320.0, 1300.0, "sen", 0.5, 7.0], [0.0, 0.45, 2950.0, 2900.0, "sen", 0.25, 9.0],
			[0.0, 0.04, 4000.0, 2000.0, "ruido", 0.2, 50.0]],
		"ouro": [[0.0, 0.14, 1047.0, 1047.0, "qua", 0.22, 10.0], [0.08, 0.14, 1319.0, 1319.0, "qua", 0.22, 10.0],
			[0.16, 0.3, 1568.0, 1568.0, "qua", 0.22, 7.0], [0.16, 0.3, 2093.0, 2093.0, "sen", 0.25, 6.0]],
		"ai": [[0.0, 0.32, 520.0, 170.0, "qua", 0.3, 5.0, 18.0], [0.0, 0.12, 180.0, 60.0, "sen", 0.6, 12.0]],
		"erro": [[0.0, 0.16, 140.0, 70.0, "sen", 0.6, 16.0], [0.0, 0.12, 900.0, 200.0, "ruido_grave", 0.6, 20.0]],
		"combo": [[0.0, 0.1, 784.0, 784.0, "qua", 0.2, 12.0], [0.07, 0.1, 988.0, 988.0, "qua", 0.2, 12.0],
			[0.14, 0.1, 1175.0, 1175.0, "qua", 0.2, 12.0], [0.21, 0.25, 1568.0, 1568.0, "qua", 0.22, 8.0]],
		"conta": [[0.0, 0.16, 880.0, 880.0, "qua", 0.22, 8.0], [0.0, 0.16, 880.0, 880.0, "sen", 0.3, 8.0]],
		"ja": [[0.0, 0.45, 1320.0, 1320.0, "qua", 0.22, 4.0], [0.0, 0.45, 1760.0, 1760.0, "sen", 0.25, 4.0]],
		"tique": [[0.0, 0.05, 1500.0, 1400.0, "sen", 0.35, 40.0]],
		"apito": [[0.0, 0.75, 2100.0, 2050.0, "sen", 0.45, 1.5, 28.0], [0.0, 0.75, 2100.0, 2050.0, "ruido", 0.05, 2.0]],
		"vitoria": [[0.0, 0.14, 523.0, 523.0, "qua", 0.22, 6.0], [0.13, 0.14, 659.0, 659.0, "qua", 0.22, 6.0],
			[0.26, 0.14, 784.0, 784.0, "qua", 0.22, 6.0], [0.39, 0.6, 1047.0, 1047.0, "qua", 0.24, 3.0],
			[0.39, 0.6, 523.0, 523.0, "tri", 0.35, 3.0]],
		"recorde": [[0.0, 0.1, 784.0, 784.0, "qua", 0.2, 8.0], [0.09, 0.1, 988.0, 988.0, "qua", 0.2, 8.0],
			[0.18, 0.1, 1175.0, 1175.0, "qua", 0.2, 8.0], [0.27, 0.1, 1568.0, 1568.0, "qua", 0.2, 8.0],
			[0.36, 0.14, 1319.0, 1319.0, "qua", 0.2, 8.0], [0.5, 0.8, 1568.0, 1568.0, "qua", 0.22, 2.5],
			[0.5, 0.8, 2093.0, 2093.0, "sen", 0.2, 2.5], [0.5, 0.8, 784.0, 784.0, "tri", 0.35, 2.5]],
		"ficha": [[0.0, 0.12, 988.0, 988.0, "qua", 0.2, 10.0], [0.09, 0.4, 1319.0, 1319.0, "qua", 0.22, 6.0]],
		"sem_ficha": [[0.0, 0.14, 220.0, 200.0, "qua", 0.22, 6.0], [0.18, 0.22, 196.0, 170.0, "qua", 0.22, 6.0]],
		"menu": [[0.0, 0.05, 1200.0, 1000.0, "qua", 0.12, 30.0]],
	}
	for nome in defs:
		_sons[nome] = _gerar(defs[nome])
	_job = {}
	_comecar_musica()


func _tocar(nome: String, tom: float = 1.0, vol: float = 0.0) -> void:
	if not _sons.has(nome) or int(cfg.vol_efeitos) <= 0:
		return
	var esc := 0
	var mais_velho := 1e9
	for k in _canais.size():
		if not _canais[k].playing:
			esc = k
			break
		if _t_canal[k] < mais_velho:
			mais_velho = _t_canal[k]
			esc = k
	var p: AudioStreamPlayer = _canais[esc]
	_t_canal[esc] = t
	p.stream = _sons[nome]
	p.pitch_scale = clamp(tom, 0.3, 3.0)
	p.volume_db = _db(int(cfg.vol_efeitos)) + vol
	p.play()


func _gerar(notas: Array) -> AudioStreamSample:
	var fim := 0.0
	for n in notas:
		fim = max(fim, float(n[0]) + float(n[1]))
	var total := int(fim * MIX) + 16
	var buf := PoolRealArray()
	buf.resize(total)
	for i in total:
		buf[i] = 0.0
	for n in notas:
		var i0 := int(float(n[0]) * MIX)
		var cnt := int(float(n[1]) * MIX)
		var f0 := float(n[2])
		var f1 := float(n[3])
		var forma: String = n[4]
		var vol := float(n[5])
		var dec := float(n[6])
		var vib := float(n[7]) if n.size() > 7 else 0.0
		var razao := log(f1 / f0)
		var fase := 0.0
		var lp := 0.0
		for k in cnt:
			var i = i0 + k
			if i >= total:
				break
			var x := float(k) / cnt
			var f := f0 * exp(razao * x)
			if vib > 0.0:
				f *= 1.0 + 0.025 * sin(TAU * vib * k / MIX)
			fase += f / MIX
			fase -= floor(fase)
			var v := 0.0
			if forma == "sen":
				v = sin(TAU * fase)
			elif forma == "qua":
				v = 0.7 if fase < 0.5 else -0.7
			elif forma == "pul":
				v = 0.7 if fase < 0.25 else -0.7
			elif forma == "tri":
				v = 4.0 * abs(fase - 0.5) - 1.0
			elif forma == "saw":
				v = 2.0 * fase - 1.0
			elif forma == "ruido":
				v = rand_range(-1.0, 1.0)
			else:
				lp += (rand_range(-1.0, 1.0) - lp) * clamp(f / MIX * 6.0, 0.02, 1.0)
				v = lp * 2.0
			var env: float = min(1.0, k / (0.003 * MIX)) * exp(-dec * k / MIX) * min(1.0, (cnt - k) / (0.005 * MIX))
			buf[i] += v * env * vol
	return _amostra(buf, false)


func _amostra(buf: PoolRealArray, loop: bool) -> AudioStreamSample:
	var spb := StreamPeerBuffer.new()
	for v in buf:
		spb.put_16(int(clamp(v, -1.0, 1.0) * 32000.0))
	var s := AudioStreamSample.new()
	s.format = AudioStreamSample.FORMAT_16_BITS
	s.mix_rate = MIX
	s.stereo = false
	s.data = spb.data_array
	if loop:
		s.loop_mode = AudioStreamSample.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = buf.size()
	return s


## trilha alegre de parque (8 compassos em laco), sintetizada aos poucos
## para nao travar a abertura: ~6 ms por quadro
func _comecar_musica() -> void:
	var bpm := 132.0
	# melodia: [passo (semicolcheia), nota MIDI, duracao em passos]
	var mel := []
	var frases := [
		[[0, 76, 2], [2, 79, 2], [4, 84, 2], [6, 79, 2], [8, 76, 2], [10, 79, 2], [12, 81, 2], [14, 79, 2]],
		[[0, 74, 2], [2, 79, 2], [4, 83, 2], [6, 79, 2], [8, 74, 2], [10, 79, 2], [12, 83, 2], [14, 86, 2]],
		[[0, 84, 2], [2, 83, 2], [4, 81, 2], [6, 76, 2], [8, 81, 4], [12, 84, 4]],
		[[0, 81, 2], [2, 79, 2], [4, 77, 2], [6, 81, 2], [8, 84, 6]],
		[[0, 76, 2], [2, 79, 2], [4, 84, 2], [6, 88, 2], [8, 86, 2], [10, 84, 2], [12, 79, 4]],
		[[0, 83, 2], [2, 81, 2], [4, 79, 2], [6, 83, 2], [8, 86, 4], [12, 83, 4]],
		[[0, 81, 2], [2, 84, 2], [4, 81, 2], [6, 77, 2], [8, 79, 2], [10, 83, 2], [12, 86, 2], [14, 83, 2]],
		[[0, 84, 4], [4, 79, 2], [6, 76, 2], [8, 72, 4]],
	]
	for c in frases.size():
		for n in frases[c]:
			mel.append([c * 16 + n[0], n[1], n[2]])
	var acordes := [[48, 55], [43, 50], [45, 52], [41, 48], [48, 55], [43, 50], [41, 43], [48, 55]]
	var baixo := []
	for c in 8:
		for q in 4:
			var nota: int = acordes[c][q % 2]
			if c == 6:
				nota = 41 if q < 2 else 43
				nota += 0 if q % 2 == 0 else 7
			baixo.append([c * 16 + q * 4, nota, 3])
	var bateria := ""
	for c in 8:
		bateria += "k.h.s.h.k.h.s.hh" if c % 2 == 1 else "k.h.s.h.k.h.s.h."
	_job = {"bpm": bpm, "passos": 128, "mel": mel, "baixo": baixo, "bateria": bateria}
	_preparar_job()


func _preparar_job() -> void:
	var ev := {}
	for n in _job.mel:
		if not ev.has(n[0]):
			ev[n[0]] = []
		ev[n[0]].append(["m", n[1], n[2]])
	for n in _job.baixo:
		if not ev.has(n[0]):
			ev[n[0]] = []
		ev[n[0]].append(["b", n[1], n[2]])
	_job["ev"] = ev
	_job["sp"] = int(MIX * 60.0 / _job.bpm / 4.0)
	_job["passo"] = 0
	_job["spb"] = StreamPeerBuffer.new()
	# estado das vozes: [freq, amostra desde o inicio, duracao em amostras, fase]
	_job["vm"] = [0.0, 0, 0, 0.0]
	_job["vb"] = [0.0, 0, 0, 0.0]
	_job["vd"] = ["", 0, 0.0]


func _sintetizar_aos_poucos() -> void:
	if _job.empty():
		return
	var ini := OS.get_ticks_usec()
	while OS.get_ticks_usec() - ini < 6000:
		_sintetizar_passo()
		if _job.passo >= _job.passos:
			var spb: StreamPeerBuffer = _job.spb
			var s := AudioStreamSample.new()
			s.format = AudioStreamSample.FORMAT_16_BITS
			s.mix_rate = MIX
			s.stereo = false
			s.data = spb.data_array
			s.loop_mode = AudioStreamSample.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(_job.passos) * int(_job.sp)
			_musica_pronta = s
			_job = {}
			_musica.stream = s
			_musica.play()
			return


func _midi(n: int) -> float:
	return 440.0 * pow(2.0, (n - 69) / 12.0)


func _sintetizar_passo() -> void:
	var passo: int = _job.passo
	var sp: int = _job.sp
	if _job.ev.has(passo):
		for e in _job.ev[passo]:
			var v := [_midi(e[1]), 0, int(e[2]) * sp, 0.0]
			if e[0] == "m":
				_job.vm = v
			else:
				_job.vb = v
	var bat: String = _job.bateria[passo]
	if bat != ".":
		_job.vd = [bat, 0, 0.0]
	var vm: Array = _job.vm
	var vb: Array = _job.vb
	var vd: Array = _job.vd
	var buf := PoolRealArray()
	buf.resize(sp)
	# melodia: onda quadrada fina (25%) com eco curto
	var fm: float = vm[0]
	var km: int = vm[1]
	var dm: int = vm[2]
	var fasem: float = vm[3]
	var fb: float = vb[0]
	var kb: int = vb[1]
	var db: int = vb[2]
	var faseb: float = vb[3]
	var tipo: String = vd[0]
	var kd: int = vd[1]
	var fased: float = vd[2]
	for k in sp:
		var v := 0.0
		if fm > 0.0 and km < dm + 2000:
			fasem += fm / MIX
			fasem -= floor(fasem)
			var env: float = min(1.0, km / 60.0) * (0.55 + 0.45 * exp(-km / 2500.0))
			if km > dm:
				env *= 1.0 - (km - dm) / 2000.0
			v += (0.16 if fasem < 0.25 else -0.16) * env
			v += sin(TAU * fasem) * 0.08 * env
			km += 1
		if fb > 0.0 and kb < db + 800:
			faseb += fb / MIX
			faseb -= floor(faseb)
			var envb: float = min(1.0, kb / 80.0)
			if kb > db:
				envb *= 1.0 - (kb - db) / 800.0
			v += (4.0 * abs(faseb - 0.5) - 1.0) * 0.32 * envb
			kb += 1
		if tipo != "":
			var td := float(kd) / MIX
			if tipo == "k":
				fased += (50.0 + 120.0 * exp(-td * 28.0)) / MIX
				v += sin(TAU * fased) * 0.55 * exp(-td * 11.0)
			elif tipo == "s":
				v += rand_range(-1.0, 1.0) * 0.22 * exp(-td * 18.0)
				fased += 185.0 / MIX
				v += sin(TAU * fased) * 0.18 * exp(-td * 25.0)
			else:
				v += rand_range(-1.0, 1.0) * 0.07 * exp(-td * 55.0)
			kd += 1
		buf[k] = v
	_job.vm = [fm, km, dm, fasem]
	_job.vb = [fb, kb, db, faseb]
	_job.vd = [tipo, kd, fased]
	var spb: StreamPeerBuffer = _job.spb
	for v in buf:
		spb.put_16(int(clamp(v, -1.0, 1.0) * 30000.0))
	_job.passo = passo + 1


func _atualizar_musica(delta: float) -> void:
	if _musica_pronta == null:
		return
	var alvo := _db(int(cfg.vol_musica)) - 5.0
	if estado == FIM or (estado == JOGO and _t_fim_jogo >= 0.0):
		alvo -= 8.0
	if menu_aberto or estado == APRENDER:
		alvo -= 10.0
	_musica.volume_db = lerp(_musica.volume_db, alvo, 1.0 - exp(-delta * 4.0))
	_musica.pitch_scale = lerp(_musica.pitch_scale, _musica_tom, 1.0 - exp(-delta * 3.0))
	if not _musica.playing:
		_musica.play()
