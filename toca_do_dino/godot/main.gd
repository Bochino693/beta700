extends Node2D
## ============================================================================
##  TOCA DO DINO - Lazer & Sport (Godot 3.6, GLES2: roda na TV Box e no PC)
## ============================================================================
##  Os dinossaurinhos saem das tocas e a crianca martela! Cada BOTAO ARCADE
##  fica no lugar da sua toca na tela: dino subiu, bata no botao dele.
##
##    DINO (rex, triceratops ou estegossauro) .. +100 (mais rapido, mais pontos)
##    DINO DE OURO ............................. +300, aparece pouco e some rapido
##    DINO DE CAPACETE ......................... precisa de 2 marteladas
##    ESPINHUDO ................................ NAO bata: espeta e tira 100 pontos
##
##  Acertos seguidos fazem COMBO (x2, x3, x4). Ultimos 10 s: RETA FINAL,
##  pontos em dobro. 1 crianca por vez; os 5 melhores ficam no recorde.
##
##  QUALIDADE DA IMAGEM (menu): o cenario, as tocas e cada dino sao pintados
##  numa imagem so quando mudam, e a tela so cola essas imagens (cerca de 120
##  desenhos por quadro: leve para a TV Box). No PC as imagens sao pintadas
##  no dobro do tamanho e reduzidas (bordas lisas). AUTOMATICA: TV BOX no
##  Android, PC no Windows.
##
##  Este script e o jogo inteiro: desenha tudo e sintetiza os sons sozinho
##  (sem imagens, sem audios, sem outras cenas). Basta um Node2D com este
##  script. As fontes ficam em res://fontes (se faltarem, usa a padrao).
##
##  BOTOES: o encoder USB pode aparecer como TECLADO ou como CONTROLE; os
##  dois funcionam. Na configuracao, APRENDER BOTOES grava qual botao e de
##  qual buraco, a entrada do moedeiro e o botao de servico.
##    sem aprender: controle = botoes 1, 2, 3... na ordem de leitura;
##                  teclado  = Q W E / A S D / Z X C, o numerico
##                  (7 8 9 / 4 5 6 / 1 2 3) e, com 5 ou 6 buracos, 1 a 6.
##  ARDUINO: o programa de arduino/toca_do_dino_arduino le as tocas (botao ou
##  piezo). No NANO ele aperta os botoes do encoder USB (use APRENDER BOTOES);
##  no Leonardo / Pro Micro ele vira teclado e manda Q W E A S D Z X C, um por
##  buraco, na ordem de leitura: funciona sem aprender.
##  CONFIGURACAO: tecla 9 do controle remoto, F1 ou M (ou o botao de servico).
##  FICHA: tecla F ou a entrada do moedeiro.  Esc: volta para a vitrine.
##  F11 ou Alt+Enter: tela cheia / janela (PC).
## ============================================================================

const VERSAO := "1.1"
const W := 1920.0
const H := 1080.0
const MIX := 22050          # taxa dos sons sintetizados
const AA := true            # bordas suaves nos desenhos

enum {VITRINE, CONTAGEM, JOGO, FIM, APRENDER}
enum {NORMAL, OURO, CAPACETE, ESPINHO}

const OPCOES_BURACOS := [5, 6, 9]
## qualidade da imagem: o cenario, as tocas e os dinos sao pintados numa
## imagem so quando mudam (leve para a TV Box); no PC essa imagem e pintada
## no dobro do tamanho e reduzida (bordas lisas)
const QUALIDADES := ["auto", "tvbox", "pc"]
const NOMES_QUALIDADE := {"auto": "AUTOMÁTICA", "tvbox": "TV BOX", "pc": "PC"}
const OPCOES_TEMPO := [30, 45, 60, 90]
const NOMES_DIF := ["FÁCIL", "MÉDIO", "DIFÍCIL"]
const VEL_DIF := [0.8, 1.0, 1.25]
const CONTA := 3.0          # 3, 2, 1
const RETA_FINAL := 10.0    # ultimos segundos: pontos em dobro
const TEMPO_FIM := 14.0     # segundos na tela de resultado
const T_SOBE := 0.15
const T_DESCE := 0.14
const ESPERA_APRENDER := 8.0

## teclas padrao, na ordem de leitura dos buracos (de cima para baixo,
## da esquerda para a direita)
const TECLAS := {
	5: [[KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T], [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5], [KEY_Q, KEY_W, KEY_E, KEY_A, KEY_S]],
	6: [[KEY_Q, KEY_W, KEY_E, KEY_A, KEY_S, KEY_D], [KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_1, KEY_KP_2, KEY_KP_3],
		[KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]],
	9: [[KEY_Q, KEY_W, KEY_E, KEY_A, KEY_S, KEY_D, KEY_Z, KEY_X, KEY_C],
		[KEY_KP_7, KEY_KP_8, KEY_KP_9, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_1, KEY_KP_2, KEY_KP_3]],
}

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
	[Color("#5CC45A"), Color("#E6F6A6"), Color("#3E9E48"), Color("#FF8A3D")],
	[Color("#FF9A3C"), Color("#FFE3B0"), Color("#E5762A"), Color("#FFCF4A")],
	[Color("#4FB3E8"), Color("#D8F1FF"), Color("#3489C2"), Color("#FF6FAE")],
	[Color("#8E6BB8"), Color("#E5D6F5"), Color("#6C4C94"), Color("#F3E3C3")],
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

const ITENS_MENU := ["modo", "fichas_partida", "creditos", "buracos", "tempo", "dificuldade", "qualidade",
	"vol_musica", "vol_efeitos", "aprender", "botoes_fabrica", "zerar", "sair"]
const ROTULOS_MENU := {"modo": "MODO", "fichas_partida": "FICHAS POR PARTIDA", "creditos": "FICHAS GUARDADAS",
	"buracos": "BURACOS (BOTÕES)", "tempo": "TEMPO DE JOGO", "dificuldade": "DIFICULDADE", "qualidade": "QUALIDADE DA IMAGEM",
	"vol_musica": "VOLUME DA MÚSICA", "vol_efeitos": "VOLUME DOS EFEITOS", "aprender": "APRENDER BOTÕES",
	"botoes_fabrica": "BOTÕES DE FÁBRICA", "zerar": "ZERAR RECORDES", "sair": "SALVAR E SAIR"}

# ---- configuracao (salva em user://) ----------------------------------------------
var arq_cfg := "user://toca_do_dino.cfg"
var cfg := {
	"modo": "livre",          # "livre" ou "ficha"
	"fichas_partida": 1,
	"creditos": 0,            # fichas que ja entraram e ainda nao foram usadas
	"buracos": 6,
	"tempo": 45,
	"dificuldade": 1,
	"qualidade": "auto",      # auto, tvbox, pc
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
var marteladas := []        # {"i", "t0", "alvo", "u"}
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

# nos de desenho
var mundo: Node2D
var c_ceu: Node2D
var c_fundo: Node2D             # so o que mexe no fundo (fumaca do vulcao)
var spr_fundo: Sprite           # o cenario e o fundo das tocas, pintados uma vez
var fileiras := []             # tocas por fileira: {"buracos", "no", "ret", "spr"} (beirada pintada por fileira)
var k_assar := 1.0              # pontos da imagem pintada por ponto da tela (1920 x 1080)
var mat_premult: CanvasItemMaterial
var telas := {}                 # imagens pintadas: nome -> {"vp", "pintor"}
var retratos_cartao := []       # os 4 dinos do COMO JOGAR
var c_campo: Node2D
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
	mundo = Node2D.new()
	add_child(mundo)
	# as imagens pintadas saem com a cor ja multiplicada pela transparencia
	mat_premult = CanvasItemMaterial.new()
	mat_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	c_ceu = _camada(mundo, "_d_ceu")
	c_ceu.material = mat_premult
	spr_fundo = _sprite_assado(mundo)
	c_fundo = _camada(mundo, "_d_fundo")
	c_fundo.material = mat_premult
	c_campo = Node2D.new()
	mundo.add_child(c_campo)
	c_efeitos = _camada(mundo, "_d_efeitos")
	c_hud = _camada(self, "_d_hud")
	c_tela = _camada(self, "_d_tela")
	for k in 4:
		retratos_cartao.append({"u": 92.0, "dados": [], "chave": ""})
	_montar_buracos()
	get_viewport().connect("size_changed", self, "_assar")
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
		for n in OPCOES_BURACOS:
			var m = c.get_value("botoes", "mapa_%d" % n, [])
			if m is Array and m.size() == n:
				mapas[n] = m
		cod_ficha = str(c.get_value("botoes", "ficha", ""))
		cod_servico = str(c.get_value("botoes", "servico", ""))
		var r = c.get_value("recordes", "lista", [])
		if r is Array:
			recordes = r
	if not cfg.modo in ["livre", "ficha"]:
		cfg.modo = "livre"
	if not int(cfg.buracos) in OPCOES_BURACOS:
		cfg.buracos = 6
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
	var n := int(cfg.buracos)
	_mapa = []
	for i in n:
		var lista := []
		if mapas.has(n):
			lista.append(str(mapas[n][i]))
		else:
			for grupo in TECLAS[n]:
				lista.append("k%d" % grupo[i])
			lista.append("j%d" % i)
		_mapa.append(lista)


func _buraco_do_cod(cod: String) -> int:
	for i in _mapa.size():
		if cod in _mapa[i]:
			return i
	return -1


func _botoes_aprendidos() -> bool:
	return mapas.has(int(cfg.buracos))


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
		bq.no[1].update()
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
	_atualizar_retratos()
	_atualizar_fx(delta)
	pontos_vis = lerp(pontos_vis, float(pontos), 1.0 - exp(-delta * 10.0))
	if abs(pontos_vis - pontos) < 1.0:
		pontos_vis = float(pontos)
	tremor = max(0.0, tremor - delta * 3.5)
	mundo.position = Vector2(rand_range(-1, 1), rand_range(-1, 1)) * tremor * 12.0 if tremor > 0.0 else Vector2.ZERO
	_atualizar_musica(delta)
	c_ceu.update()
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

## posicao e escala dos buracos, na ordem de leitura
func _posicoes(qtd: int) -> Array:
	var r := []
	match qtd:
		5:
			for i in 5:
				var y := 700.0 - sin(PI * i / 4.0) * 120.0
				r.append([Vector2(250.0 + i * 355.0, y), 0.9 + (y - 580.0) / 120.0 * 0.1])
		9:
			var ys := [445.0, 685.0, 935.0]
			var es := [0.76, 0.88, 1.0]
			for lin in 3:
				for col in 3:
					r.append([Vector2(960.0 + (col - 1) * 430.0 * es[lin], ys[lin]), es[lin]])
		_:
			var ys := [560.0, 860.0]
			var es := [0.86, 1.0]
			for lin in 2:
				for col in 3:
					r.append([Vector2(960.0 + (col - 1) * 470.0 * es[lin], ys[lin]), es[lin]])
	return r


func _base_rx(qtd: int) -> float:
	match qtd:
		5:
			return 122.0
		9:
			return 122.0
	return 140.0


func _montar_buracos() -> void:
	for ch in c_campo.get_children():
		c_campo.remove_child(ch)
		ch.queue_free()
	for nome in telas.keys():
		if nome.begins_with("toca") or nome.begins_with("frentes"):
			telas[nome].vp.queue_free()
			telas.erase(nome)
	buracos = []
	var qtd := int(cfg.buracos)
	var pos := _posicoes(qtd)
	var base := _base_rx(qtd)
	for i in qtd:
		var rx: float = base * pos[i][1]
		buracos.append({"c": pos[i][0], "rx": rx, "ry": rx * 0.34, "b": {}, "no": [], "t_saiu": -9.0})
	var ordem := range(qtd)
	ordem.sort_custom(self, "_mais_atras")
	# fileira por fileira, de tras para a frente: os dinos e depois a beirada
	# da frente das tocas daquela fileira (assim o dino da frente passa por
	# cima da beirada da toca de tras)
	fileiras = []
	var y_ant := -9999.0
	for i in ordem:
		var bq = buracos[i]
		if bq.c.y - y_ant >= 60.0:
			var no := Node2D.new()
			c_campo.add_child(no)
			fileiras.append({"buracos": [], "no": no})
		y_ant = bq.c.y
		fileiras[-1].buracos.append(i)
		# o fundo e a frente da toca estao nas imagens pintadas; aqui so o dino,
		# recortado na beirada da toca
		var clip := Control.new()
		clip.rect_clip_content = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.rect_position = Vector2(bq.c.x - bq.rx * 1.25, bq.c.y - bq.rx * 3.4)
		clip.rect_size = Vector2(bq.rx * 2.5, bq.rx * 3.4 + bq.ry * 0.97)
		fileiras[-1].no.add_child(clip)
		var bicho := _camada(clip, "_d_bicho", [i])
		bicho.position = bq.c - clip.rect_position
		bicho.material = mat_premult
		var estrelas := _camada(clip, "_d_estrelas", [i])
		estrelas.position = bicho.position
		bq.no = [null, bicho, estrelas]
		bq["ret"] = {"u": bq.rx, "dados": [], "chave": ""}
	for f in fileiras:
		var r := Rect2()
		var primeiro := true
		for i in f.buracos:
			var bq = buracos[i]
			var ri := Rect2(bq.c.x - bq.rx * 1.6, bq.c.y - bq.ry - 14.0, bq.rx * 3.2, bq.ry * 3.3 + 30.0)
			r = ri if primeiro else r.merge(ri)
			primeiro = false
		f["ret"] = r
		f["spr"] = _sprite_assado(f.no)
	_recalcular_mapa()
	_assar()


func _mais_atras(a: int, b: int) -> bool:
	return buracos[a].c.y < buracos[b].c.y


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
		"susto": 0.0, "t_squash": -9.0}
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
		bq.no[1].update()
		bq.no[2].update()


func _saiu(i: int, fugiu: bool) -> void:
	var b: Dictionary = buracos[i].b
	if fugiu and estado == JOGO and _t_fim_jogo < 0.0 and b.tipo != ESPINHO:
		escapes += 1
		combo = 0
	buracos[i].b = {}
	buracos[i].t_saiu = t
	buracos[i].no[1].update()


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
		var topo := -1.45 * u
		if b.capacete:
			topo = -1.75 * u
		var alvo: Vector2 = bq.c + Vector2(0, topo * b.alt + u * 0.05)
		marteladas.append({"i": i, "t0": t, "alvo": alvo, "u": u})
		_acerto(i, alvo, vale)
	else:
		marteladas.append({"i": i, "t0": t, "alvo": bq.c + Vector2(0, -bq.ry * 0.2), "u": u})
		_errou(i, vale)


func _acerto(i: int, alvo: Vector2, vale: bool) -> void:
	var bq = buracos[i]
	var b: Dictionary = bq.b
	var u: float = bq.rx
	var vol := 0.0 if vale else -8.0
	if b.tipo == ESPINHO:
		b.fase = "espetou"
		b.tf = 0.0
		b.t_squash = t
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
		b.t_squash = t
		b.susto = 0.4
		b.dur = max(b.dur, b.tf + 0.7)
		if b.fase != "cima":
			b.fase = "cima"
			b.tf = 0.0
		_pow(alvo, "PLINC!", C_AZUL, u * 0.8)
		_tocar("plinc", 1.0, vol)
		part.append({"pos": alvo + Vector2(0, u * 0.25), "vel": Vector2(rand_range(-1, 1) * 260.0, -820.0), "vida": 0.0,
			"dur": 1.1, "tam": u, "cor": C_AMARELO, "g": 1900.0, "forma": "capacete", "rot": 0.0, "vr": rand_range(-9, 9)})
		if vale:
			_somar(50, alvo, u, false)
		return
	b.fase = "bateu"
	b.tf = 0.0
	b.t_squash = t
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


func _errou(i: int, vale: bool) -> void:
	var bq = buracos[i]
	var c: Vector2 = bq.c + Vector2(0, -bq.ry * 0.2)
	for k in 9:
		_particula(c, Vector2(rand_range(-1, 1) * 320.0, rand_range(-520, -200)), rand_range(0.35, 0.6), rand_range(6, 11),
			C_TERRA_CLARA.darkened(rand_range(0.0, 0.3)), 1500.0, "terra")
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
	part.append({"pos": pos, "vel": vel, "vida": 0.0, "dur": dur, "tam": tam, "cor": cor, "g": g, "forma": forma,
		"rot": rand_range(0, TAU), "vr": rand_range(-8, 8)})


func _pow(pos: Vector2, txt: String, cor: Color, u: float) -> void:
	fx.append({"tipo": "pow", "pos": pos + Vector2(rand_range(-0.2, 0.2) * u, -0.25 * u), "t0": t, "dur": 0.42,
		"txt": txt, "cor": cor, "u": u, "rot": rand_range(-0.25, 0.25)})


func _popup(pos: Vector2, txt: String, cor: Color, u: float) -> void:
	fx.append({"tipo": "txt", "pos": pos, "t0": t, "dur": 0.95, "txt": txt, "cor": cor, "u": u, "rot": 0.0})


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
		if p.vida < p.dur:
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
				mapas.erase(int(cfg.buracos))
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
		"buracos":
			var k := OPCOES_BURACOS.find(int(cfg.buracos))
			cfg.buracos = OPCOES_BURACOS[(k + d + OPCOES_BURACOS.size()) % OPCOES_BURACOS.size()]
			_montar_buracos()
		"tempo":
			var k2 := OPCOES_TEMPO.find(int(cfg.tempo))
			cfg.tempo = OPCOES_TEMPO[int(clamp(k2 + d, 0, OPCOES_TEMPO.size() - 1))]
		"dificuldade":
			cfg.dificuldade = int(clamp(int(cfg.dificuldade) + d, 0, 2))
		"qualidade":
			var kq := QUALIDADES.find(str(cfg.qualidade))
			cfg.qualidade = QUALIDADES[(kq + d + QUALIDADES.size()) % QUALIDADES.size()]
			_assar()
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
		"buracos":
			return str(cfg.buracos)
		"tempo":
			return "%d s" % int(cfg.tempo)
		"dificuldade":
			return NOMES_DIF[int(cfg.dificuldade)]
		"qualidade":
			var nq: String = NOMES_QUALIDADE[str(cfg.qualidade)]
			if cfg.qualidade == "auto":
				nq += " (%s)" % NOMES_QUALIDADE[qualidade_real()]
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


func _painel(ci: CanvasItem, r: Rect2, cor: Color, borda: Color = C_TINTA, w: int = 6, raio: int = 30, sombra: float = 10.0) -> void:
	_caixa.set_corner_radius_all(raio)
	_caixa.corner_detail = 8
	_caixa.anti_aliasing = true
	if sombra > 0.0:
		_caixa.bg_color = Color(0, 0, 0, 0.25)
		_caixa.set_border_width_all(0)
		ci.draw_style_box(_caixa, Rect2(r.position + Vector2(0, sombra), r.size))
	_caixa.bg_color = cor
	_caixa.border_color = borda
	_caixa.set_border_width_all(w)
	ci.draw_style_box(_caixa, r)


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
#  DESENHO: CENARIO
# =============================================================================

const HORIZONTE := 300.0
const SOL := Vector2(1640, 125)
const VULCAO := Vector2(1210, HORIZONTE + 10)


# =============================================================================
#  IMAGENS PINTADAS (o que nao mexe e pintado uma vez so)
# =============================================================================
#  Uma TV Box fraca sofre com centenas de desenhos por quadro. Aqui o cenario,
#  o fundo e a frente das tocas, o sol, as nuvens e cada dino sao pintados
#  numa imagem (um Viewport) so quando mudam; a cada quadro a tela so cola
#  essas imagens. No PC as imagens sao pintadas no dobro do tamanho e
#  reduzidas: as bordas ficam lisas.

func qualidade_real() -> String:
	var q := str(cfg.qualidade)
	if q == "auto":
		q = "tvbox" if OS.get_name() in ["Android", "iOS", "HTML5"] else "pc"
	return q


func _sprite_assado(pai: Node) -> Sprite:
	var sp := Sprite.new()
	sp.centered = false
	sp.material = mat_premult
	pai.add_child(sp)
	return sp


## pontos da imagem por ponto da tela: o tamanho real da janela (a tela de
## 1920 x 1080 e esticada) vezes 2 no PC
func _calc_k() -> float:
	var real := get_viewport().size
	if real.x < 8.0 or real.y < 8.0:
		real = Vector2(W, H)
	var k: float = min(real.x / W, real.y / H)
	if qualidade_real() == "pc":
		k *= 2.0
	return clamp(k, 0.5, 4096.0 / W)


## cria (ou reaproveita) uma imagem pintada de tam pontos da tela
func _tela(nome: String, tam: Vector2, metodo: String, extra: Array = []) -> Dictionary:
	var tl: Dictionary = telas.get(nome, {})
	if tl.empty():
		var vp := Viewport.new()
		vp.transparent_bg = true
		vp.render_target_v_flip = true
		vp.usage = Viewport.USAGE_2D
		vp.disable_3d = true
		vp.gui_disable_input = true
		vp.render_target_clear_mode = Viewport.CLEAR_MODE_ALWAYS
		add_child(vp)
		tl = {"vp": vp, "pintor": _camada(vp, metodo, extra), "tam": tam}
		telas[nome] = tl
	tl.tam = tam
	tl.vp.size = Vector2(ceil(tam.x * k_assar), ceil(tam.y * k_assar))
	tl.pintor.scale = Vector2(k_assar, k_assar)
	tl.vp.get_texture().flags = Texture.FLAG_FILTER
	_repintar(tl)
	return tl


func _repintar(tl: Dictionary) -> void:
	tl.vp.render_target_update_mode = Viewport.UPDATE_ONCE
	tl.pintor.update()


## pinta tudo de novo (comeco, troca de buracos, de qualidade ou de janela)
func _assar() -> void:
	if spr_fundo == null:
		return
	k_assar = _calc_k()
	var fundo := _tela("fundo", Vector2(W, H), "_pinta_fundo")
	spr_fundo.texture = fundo.vp.get_texture()
	spr_fundo.scale = Vector2.ONE / k_assar
	for g in fileiras.size():
		var f: Dictionary = fileiras[g]
		var tf := _tela("frentes%d" % g, f.ret.size, "_pinta_frentes", [g])
		f.spr.texture = tf.vp.get_texture()
		f.spr.position = f.ret.position
		f.spr.scale = Vector2.ONE / k_assar
	_tela("raios", Vector2(330, 330), "_pinta_raios")
	_tela("sol", Vector2(240, 240), "_pinta_sol")
	_tela("nuvem", Vector2(330, 170), "_pinta_nuvem")
	_tela("fumaca", Vector2(140, 140), "_pinta_fumaca")
	for i in buracos.size():
		var r: Dictionary = buracos[i].ret
		r.chave = ""
		r["tl"] = _tela("toca%d" % i, Vector2(2.4, 2.75) * float(r.u), "_pinta_retrato", [r])
	for k in retratos_cartao.size():
		var r: Dictionary = retratos_cartao[k]
		r.chave = ""
		r["tl"] = _tela("cartao%d" % k, Vector2(2.4, 2.75) * float(r.u), "_pinta_retrato", [r])


## cola uma imagem pintada com o centro em c (girada e com escala)
func _colar(ci: CanvasItem, nome: String, c: Vector2, ang: float = 0.0, esc: float = 1.0, alfa: float = 1.0) -> void:
	var tl: Dictionary = telas.get(nome, {})
	if tl.empty():
		return
	var tam: Vector2 = tl.vp.size / k_assar
	ci.draw_set_transform(c, ang, Vector2(esc, esc))
	ci.draw_texture_rect(tl.vp.get_texture(), Rect2(-tam * 0.5, tam), false, Color(alfa, alfa, alfa, alfa))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


# =============================================================================
#  DESENHO: CEU E CENARIO
# =============================================================================

## a cada quadro: o degrade do ceu, o sol girando e as nuvens (imagens prontas)
func _d_ceu(ci: Node2D) -> void:
	var ys := [0.0, 140.0, 245.0, HORIZONTE + 10.0]
	var cores := [C_CEU_ALTO, C_CEU_ALTO.linear_interpolate(C_CEU_BAIXO, 0.6), C_CEU_BAIXO, Color("#FFF3CF")]
	for k in 3:
		ci.draw_polygon(PoolVector2Array([Vector2(0, ys[k]), Vector2(W, ys[k]), Vector2(W, ys[k + 1]), Vector2(0, ys[k + 1])]),
			PoolColorArray([cores[k], cores[k], cores[k + 1], cores[k + 1]]))
	_colar(ci, "raios", SOL, t * 0.25)
	_colar(ci, "sol", SOL, 0.0, 1.0 + 0.02 * sin(t * 2.0))
	var nuvens := [[0.0, 70.0, 1.0], [0.37, 150.0, 0.8], [0.62, 95.0, 1.15], [0.85, 200.0, 0.7]]
	for n in nuvens:
		var x := fmod(float(n[0]) * (W + 600.0) + t * 14.0 * float(n[2]), W + 600.0) - 300.0
		_colar(ci, "nuvem", Vector2(x, n[1]), 0.0, float(n[2]))
	# pterodatilos passando la no alto
	for k in 2:
		var vel = 38.0 + 12.0 * k
		var x2 := fmod(t * vel + k * 1100.0, W + 400.0) - 200.0
		var y2 = 110.0 + 70.0 * k + sin(t * 0.8 + k) * 18.0
		_pterodatilo(ci, Vector2(x2, y2), 0.7 - 0.2 * k, sin(t * (7.0 + k)))


func _pterodatilo(ci: CanvasItem, c: Vector2, e: float, bate: float) -> void:
	var cor := Color("#7B5BA6").linear_interpolate(C_CEU_BAIXO, 0.35)
	var asa := -18.0 * bate
	for lado in [-1.0, 1.0]:
		_poly(ci, PoolVector2Array([c + Vector2(lado * 6, -2) * e, c + Vector2(lado * 34, asa - 4) * e,
			c + Vector2(lado * 58, asa + 6) * e, c + Vector2(lado * 20, 6) * e]), cor)
	_poly(ci, PoolVector2Array([c + Vector2(-8, -6) * e, c + Vector2(14, -10) * e, c + Vector2(30, -6) * e,
		c + Vector2(14, -2) * e, c + Vector2(8, 8) * e, c + Vector2(-10, 6) * e]), cor)
	_poly(ci, PoolVector2Array([c + Vector2(10, -9) * e, c + Vector2(2, -20) * e, c + Vector2(16, -9) * e]), cor)


## o que mexe por cima do cenario pintado: a fumaca do vulcao
func _d_fundo(ci: Node2D) -> void:
	var topo := VULCAO.y - 225.0
	for k in 5:
		var f := fmod(t * 0.12 + k / 5.0, 1.0)
		var c := Vector2(VULCAO.x + sin(f * 5.0 + k) * 24.0 + f * 60.0, topo - 18.0 - f * 200.0)
		_colar(ci, "fumaca", c, f * 2.0 + k, (26.0 + f * 46.0) / 52.0, 0.85 * (1.0 - f))


func _pinta_raios(ci: Node2D) -> void:
	var c := Vector2(165, 165)
	for k in 12:
		var a = TAU * k / 12.0
		var tri := PoolVector2Array([c + Vector2(cos(a - 0.09), sin(a - 0.09)) * 95.0,
			c + Vector2(cos(a), sin(a)) * 152.0, c + Vector2(cos(a + 0.09), sin(a + 0.09)) * 95.0])
		_poly(ci, tri, Color(1.0, 0.92, 0.45, 0.55))


func _pinta_sol(ci: Node2D) -> void:
	var c := Vector2(120, 120)
	for k in 6:
		_circ(ci, c, 112.0 - k * 4.0, Color(1.0, 0.95, 0.6, 0.07))
	_elipse_b(ci, c, 78.0, 78.0, Color("#FFE15C"), 5.0, Color("#F0A92E"))
	_elipse(ci, c + Vector2(8, 10), 62.0, 60.0, Color("#FFD23F"))
	_elipse(ci, c + Vector2(-26, -28), 22.0, 14.0, Color(1, 1, 1, 0.55))


func _pinta_nuvem(ci: Node2D) -> void:
	var c := Vector2(165, 92)
	var bolas := [[-70, 10, 42], [-25, -18, 55], [30, -8, 50], [75, 12, 38], [0, 18, 50]]
	for b in bolas:
		_circ(ci, c + Vector2(b[0], b[1] + 7), b[2] + 4, Color(0.55, 0.75, 0.95, 0.35))
	for b in bolas:
		_circ(ci, c + Vector2(b[0], b[1]), b[2], Color("#EAF6FF"))
	for b in bolas:
		_circ(ci, c + Vector2(b[0] - 6, b[1] - 8), b[2] * 0.82, C_BRANCO)


func _pinta_fumaca(ci: Node2D) -> void:
	var c := Vector2(70, 70)
	for k in 8:
		_circ(ci, c, 52.0 - k * 5.0, Color(0.96, 0.94, 0.93, 0.22))


## o cenario inteiro, pintado uma vez: serra, vulcao, morros com mata,
## palmeiras e samambaias, gramado com folhinhas, cerca de troncos, pegadas,
## ovos, flores, pedras e o fundo das tocas
func _pinta_fundo(ci: Node2D) -> void:
	var hz := HORIZONTE
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	# serra azulada la longe
	var serra := PoolVector2Array([Vector2(0, hz + 10)])
	var x := 0.0
	while x <= W + 40.0:
		serra.append(Vector2(x, hz - 120.0 - 55.0 * abs(sin(x / 230.0 + 0.6)) - rng.randf_range(0, 18)))
		x += 40.0
	serra.append(Vector2(W, hz + 10))
	_poly(ci, serra, Color("#B4D3E6"))
	_vulcao(ci, VULCAO)
	# morros com mata em cima
	var longe := PoolVector2Array([Vector2(0, hz + 10)])
	for k in 49:
		var xx = W * k / 48.0
		longe.append(Vector2(xx, _morro_longe(xx)))
	longe.append(Vector2(W, hz + 10))
	_poly(ci, longe, Color("#9DDB79"))
	x = 0.0
	while x < W:
		var yt := _morro_longe(x)
		var rr := rng.randf_range(16, 30)
		_circ(ci, Vector2(x, yt + rr * 0.5), rr, Color("#6FBF55"))
		_circ(ci, Vector2(x - rr * 0.3, yt + rr * 0.2), rr * 0.55, Color("#8BD46A"))
		x += rng.randf_range(26, 44)
	var perto := PoolVector2Array([Vector2(0, hz + 10)])
	for k in 49:
		var xx = W * k / 48.0
		perto.append(Vector2(xx, _morro_perto(xx)))
	perto.append(Vector2(W, hz + 10))
	_poly(ci, perto, Color("#86CF5F"))
	# palmeiras e samambaias gigantes
	var lados := [1.0, -1.0, 1.0, -1.0, 1.0]
	var xs := [120.0, 420.0, 1530.0, 1800.0, 860.0]
	for k in xs.size():
		var xp: float = xs[k]
		_palmeira(ci, Vector2(xp, _morro_perto(xp) + 6.0), 0.8 + 0.1 * (k % 3), float(lados[k]))
	for xp in [260.0, 640.0, 1080.0, 1390.0, 1690.0]:
		_samambaia(ci, Vector2(xp, _morro_perto(xp) + 14.0), 0.75)
	# gramado com faixas cortadas em perspectiva
	var g := PoolVector2Array([Vector2(0, hz - 25), Vector2(W, hz - 25), Vector2(W, H), Vector2(0, H)])
	ci.draw_polygon(g, PoolColorArray([C_GRAMA_LONGE, C_GRAMA_LONGE, C_GRAMA_PERTO, C_GRAMA_PERTO]))
	var vp := Vector2(W / 2.0, -1100.0)
	for k in range(-9, 9, 2):
		var b0 := Vector2(W / 2.0 + k * 250.0, H)
		var b1 := Vector2(W / 2.0 + (k + 1) * 250.0, H)
		var f0 := (hz - 25.0 - vp.y) / (H - vp.y)
		_poly(ci, PoolVector2Array([vp.linear_interpolate(b0, f0), vp.linear_interpolate(b1, f0), b1, b0]), Color(1, 1, 1, 0.05))
	# folhinhas de grama (mais perto = maiores)
	for k in 1500:
		var y := rng.randf_range(hz, H)
		var pz := (y - hz) / (H - hz)
		if rng.randf() > 0.3 + pz * 0.7:
			continue
		var xg := rng.randf_range(0, W)
		var e := 0.45 + pz * 0.9
		var cor := C_GRAMA_PERTO.darkened(rng.randf_range(0.08, 0.22)) if rng.randf() < 0.6 else C_GRAMA_LONGE.lightened(rng.randf_range(0.05, 0.2))
		ci.draw_line(Vector2(xg, y), Vector2(xg + rng.randf_range(-4, 4) * e, y - rng.randf_range(7, 13) * e), cor, 2.2 * e, true)
	# cerca de troncos amarrados
	_cerca(ci, hz - 20.0)
	# pegadas de dinossauro atravessando o gramado
	var passo := Vector2(118, 34)
	var p0 := Vector2(70, H - 60)
	for k in 16:
		var pp := p0 + Vector2(passo.x * k, -passo.y * k * 0.5 - (k % 2) * 30.0)
		if pp.y < hz + 40 or _perto_de_toca(pp, 1.0):
			continue
		_pegada(ci, pp, 0.55 + 0.4 * (pp.y - hz) / (H - hz), -0.35)
	# flores, tufos, ovos, pedras e ossinhos (sempre no mesmo lugar)
	rng.seed = 7 + buracos.size()
	for k in 110:
		var p := Vector2(rng.randf_range(20, W - 20), rng.randf_range(hz + 20, H - 10))
		if _perto_de_toca(p, 1.0):
			continue
		var e := 0.55 + 0.45 * (p.y - hz) / (H - hz)
		if k % 15 == 4:
			_ninho(ci, p, e * 1.3, [Color("#FF9BC8"), Color("#7CC6FF"), Color("#B9F27C")][k % 3])
		elif k % 11 == 6:
			_pedra(ci, p, 16.0 * e, Color("#B8AFA6"))
		elif k % 23 == 9:
			_osso(ci, p, e)
		elif k % 3 == 0:
			_flor(ci, p, e, [Color("#FFFFFF"), Color("#FF9BC8"), Color("#FFE066"), Color("#B9A2FF")][k % 4])
		else:
			_tufo(ci, p, e)
	# folhagem grande nos cantos de baixo, emoldurando
	_folhagem(ci, Vector2(-20, H + 10), 1.0)
	_folhagem(ci, Vector2(W + 20, H + 10), -1.0)
	# o fundo das tocas
	var ordem := range(buracos.size())
	ordem.sort_custom(self, "_mais_atras")
	for i in ordem:
		var bq = buracos[i]
		_buraco_tras(ci, bq.c, bq.rx, bq.ry)


## a beirada da frente das tocas de uma fileira (a imagem cobre so a fileira)
func _pinta_frentes(ci: Node2D, g: int) -> void:
	if g >= fileiras.size():
		return
	var f: Dictionary = fileiras[g]
	ci.draw_set_transform(-f.ret.position, 0.0, Vector2(1, 1))
	for i in f.buracos:
		var bq = buracos[i]
		_buraco_frente(ci, bq.c, bq.rx, bq.ry)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


func _morro_longe(x: float) -> float:
	return HORIZONTE - 95.0 - 45.0 * sin(x / 270.0 + 1.0) - 22.0 * sin(x / 120.0 + 2.0)


func _morro_perto(x: float) -> float:
	return HORIZONTE - 40.0 - 32.0 * sin(x / 210.0 + 0.4) - 12.0 * sin(x / 90.0)


func _perto_de_toca(p: Vector2, folga: float) -> bool:
	for bq in buracos:
		var d: Vector2 = p - bq.c
		if pow(d.x / (bq.rx * 1.75 * folga), 2) + pow((d.y - bq.ry * 0.5) / (bq.ry * 3.2 * folga), 2) < 1.0:
			return true
	return false


## cerca de troncos fincados e amarrados com cipo
func _cerca(ci: CanvasItem, y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var x := 6.0
	while x < W:
		var alto := rng.randf_range(58, 74)
		var lw := rng.randf_range(20, 26)
		var tronco := PoolVector2Array([Vector2(x, y + 4), Vector2(x, y - alto + 8), Vector2(x + lw * 0.5, y - alto),
			Vector2(x + lw, y - alto + 8), Vector2(x + lw, y + 4)])
		_poly(ci, tronco, Color("#6E4526"))
		var dentro := PoolVector2Array([Vector2(x + 3, y + 1), Vector2(x + 3, y - alto + 10), Vector2(x + lw * 0.5, y - alto + 4),
			Vector2(x + lw - 3, y - alto + 10), Vector2(x + lw - 3, y + 1)])
		ci.draw_polygon(dentro, PoolColorArray([Color("#A8743F"), Color("#C48D52"), Color("#C48D52"), Color("#A8743F"), Color("#8E5C30")]))
		ci.draw_line(Vector2(x + lw * 0.35, y - alto + 16), Vector2(x + lw * 0.35, y - 6), Color(1, 1, 1, 0.18), 3.0, true)
		x += lw + rng.randf_range(4, 9)
	for yy in [y - 46.0, y - 20.0]:
		var corda := PoolVector2Array()
		var xc := 0.0
		while xc <= W:
			corda.append(Vector2(xc, yy + sin(xc / 23.0) * 2.0))
			xc += 24.0
		ci.draw_polyline(corda, Color("#5B7A2C"), 5.0, AA)
		ci.draw_polyline(corda, Color("#86A845"), 2.0, AA)


## vulcao la no fundo, com a boca brilhando e lava escorrendo
func _vulcao(ci: CanvasItem, base: Vector2) -> void:
	var topo := base.y - 225.0
	var mont := PoolVector2Array([Vector2(base.x - 360, base.y), Vector2(base.x - 150, topo + 70), Vector2(base.x - 75, topo),
		Vector2(base.x + 75, topo), Vector2(base.x + 160, topo + 80), Vector2(base.x + 370, base.y)])
	_poly(ci, mont, Color("#A9746A"))
	_poly(ci, PoolVector2Array([Vector2(base.x + 20, topo), Vector2(base.x + 75, topo), Vector2(base.x + 160, topo + 80),
		Vector2(base.x + 370, base.y), Vector2(base.x + 120, base.y)]), Color("#94635A"))
	# veios de pedra
	for k in 4:
		var xv = base.x - 200 + k * 110
		ci.draw_line(Vector2(xv, base.y - 20), Vector2(xv + 30 + k * 8, base.y - 90 - k * 12), Color(0.45, 0.28, 0.25, 0.35), 4.0, true)
	for k in 5:
		_elipse(ci, Vector2(base.x, topo + 2), 100.0 - k * 10.0, 26.0 - k * 2.5, Color(1.0, 0.55, 0.2, 0.08))
	_elipse(ci, Vector2(base.x, topo + 2), 76.0, 14.0, Color("#FF7A3D"))
	_elipse(ci, Vector2(base.x, topo + 2), 52.0, 8.0, Color("#FFD23F"))
	var lava := PoolVector2Array([Vector2(base.x - 60, topo + 4), Vector2(base.x - 20, topo + 6), Vector2(base.x - 30, topo + 60),
		Vector2(base.x - 52, topo + 95), Vector2(base.x - 70, topo + 70), Vector2(base.x - 58, topo + 30)])
	_poly(ci, lava, Color("#FF7A3D"))
	ci.draw_line(Vector2(base.x - 40, topo + 10), Vector2(base.x - 52, topo + 70), Color("#FFD23F"), 5.0, true)
	var lava2 := PoolVector2Array([Vector2(base.x + 22, topo + 5), Vector2(base.x + 55, topo + 4), Vector2(base.x + 60, topo + 40),
		Vector2(base.x + 48, topo + 62), Vector2(base.x + 34, topo + 36)])
	_poly(ci, lava2, Color("#FF7A3D"))


## samambaia: folhas compridas e recortadas saindo do chao
func _samambaia(ci: CanvasItem, base: Vector2, e: float) -> void:
	for k in 7:
		var ang = -PI * 0.5 + (k - 3) * 0.34
		var d := Vector2(cos(ang), sin(ang))
		var L = (70.0 + 22.0 * ((k + 1) % 3)) * e
		var cor := Color("#2E8B3E") if k % 2 == 0 else Color("#3FA24B")
		var ponta: Vector2 = base + d * L + Vector2(0, L * 0.25 * abs(k - 3) / 3.0)
		ci.draw_line(base, ponta, cor.darkened(0.2), 3.0 * e, true)
		for i in 8:
			var s = (i + 1) / 9.0
			var pp: Vector2 = base.linear_interpolate(ponta, s)
			var fl = (1.0 - s) * 16.0 * e + 3.0 * e
			var perp := Vector2(-d.y, d.x)
			_poly(ci, PoolVector2Array([pp, pp + perp * fl + d * fl * 0.6, pp + d * fl * 0.5]), cor)
			_poly(ci, PoolVector2Array([pp, pp - perp * fl + d * fl * 0.6, pp + d * fl * 0.5]), cor)


## folhagem grande no canto de baixo (lado = 1 esquerda, -1 direita)
func _folhagem(ci: CanvasItem, c: Vector2, lado: float) -> void:
	var cores := [Color("#1F6E33"), Color("#2A8640"), Color("#3A9E4C")]
	for k in 5:
		var ang = -PI * 0.5 + lado * (0.25 + k * 0.28)
		var d := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-d.y, d.x)
		var L = 250.0 - k * 22.0
		var pts := PoolVector2Array()
		var pts2 := PoolVector2Array()
		for i in 11:
			var s := float(i) / 10.0
			var p = c + d * L * s + Vector2(lado * 40.0 * s * s, 30.0 * s * s)
			var larg := sin(PI * pow(s, 0.8)) * 42.0
			pts.append(p + perp * larg)
			pts2.insert(0, p - perp * larg)
		pts.append_array(pts2)
		_poly(ci, pts, cores[k % 3])
		var nervura := PoolVector2Array()
		for i in 9:
			var s2 := float(i) / 8.0 * 0.92
			nervura.append(c + d * L * s2 + Vector2(lado * 40.0 * s2 * s2, 30.0 * s2 * s2))
		ci.draw_polyline(nervura, Color(1, 1, 1, 0.22), 3.0, AA)


func _pegada(ci: CanvasItem, c: Vector2, e: float, ang: float) -> void:
	var cor := Color(0.16, 0.42, 0.12, 0.28)
	ci.draw_set_transform(c, ang, Vector2(e, e * 0.55))
	_elipse(ci, Vector2(0, 6), 13.0, 11.0, cor)
	for k in 3:
		var a = -PI * 0.5 + (k - 1) * 0.55
		_elipse(ci, Vector2(cos(a), sin(a)) * 20.0, 5.0, 9.0, cor)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


func _pedra(ci: CanvasItem, c: Vector2, r: float, cor: Color) -> void:
	_elipse(ci, c + Vector2(r * 0.15, r * 0.35), r * 1.1, r * 0.45, Color(0, 0, 0, 0.15))
	var p := _pts_elipse(c, r, r * 0.72, 0.0, TAU, 9)
	var borda := PoolVector2Array()
	for q in p:
		borda.append(c + (q - c) * 1.0 + (q - c).normalized() * 2.5)
	_poly(ci, borda, C_TINTA.lightened(0.15))
	_poly(ci, p, cor)
	_elipse(ci, c + Vector2(-r * 0.25, -r * 0.25), r * 0.45, r * 0.25, cor.lightened(0.3))


func _osso(ci: CanvasItem, c: Vector2, e: float) -> void:
	var a := c + Vector2(-16, 4) * e
	var b := c + Vector2(16, -4) * e
	_linha(ci, a, b, C_TINTA, 9.0 * e)
	for q in [a, b]:
		for s in [-1.0, 1.0]:
			_circ(ci, q + Vector2(0, s * 4.0) * e, 5.5 * e, C_TINTA)
	_linha(ci, a, b, Color("#FFF6E0"), 6.0 * e)
	for q in [a, b]:
		for s in [-1.0, 1.0]:
			_circ(ci, q + Vector2(0, s * 4.0) * e, 4.0 * e, Color("#FFF6E0"))


## ninho com ovos pintadinhos
func _ninho(ci: CanvasItem, c: Vector2, e: float, pinta: Color) -> void:
	_elipse(ci, c + Vector2(0, 2) * e, 30.0 * e, 11.0 * e, Color("#8A5A2B"))
	_ovo(ci, c + Vector2(-10, 0) * e, e * 0.8, pinta)
	_ovo(ci, c + Vector2(10, 2) * e, e * 0.85, pinta.darkened(0.15))
	for k in 7:
		var a = PI * (0.05 + 0.9 * k / 6.0)
		var p := c + Vector2(cos(a) * 28.0, sin(a) * 9.0) * e
		ci.draw_line(p + Vector2(-8, -2) * e, p + Vector2(8, 2) * e, Color("#C08A4A"), 3.0 * e, true)


func _palmeira(ci: CanvasItem, base: Vector2, e: float, lado: float) -> void:
	# tronco curvinho em gomos
	var topo := base + Vector2(lado * 26.0, -120.0) * e
	var n := 6
	for k in n:
		var u0 := float(k) / n
		var u1 := float(k + 1) / n
		var a := base.linear_interpolate(topo, u0) + Vector2(lado * 14.0 * sin(u0 * PI), 0) * e
		var b := base.linear_interpolate(topo, u1) + Vector2(lado * 14.0 * sin(u1 * PI), 0) * e
		_linha(ci, a, b, Color("#8A5A35"), (15.0 - k * 1.0) * e)
		_linha(ci, b + Vector2(-6, 0) * e, b + Vector2(6, 0) * e, Color("#6B4426"), 3.0 * e)
	# folhas
	for k in 6:
		var ang = -PI * 0.5 + (k - 2.5) * 0.55
		var d := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-d.y, d.x)
		var L = (78.0 + 10.0 * (k % 2)) * e
		var pts := PoolVector2Array()
		var pts2 := PoolVector2Array()
		for i in 9:
			var s := float(i) / 8.0
			var p = topo + d * L * s + Vector2(0, 58.0 * e * s * s)
			var larg := sin(PI * s) * 15.0 * e
			pts.append(p + perp * larg)
			pts2.insert(0, p - perp * larg)
		pts.append_array(pts2)
		_poly(ci, pts, Color("#2F8F3A") if k % 2 == 0 else Color("#3EAA45"))
	_circ(ci, topo + Vector2(-8, 10) * e, 9.0 * e, Color("#7A4A24"))
	_circ(ci, topo + Vector2(8, 12) * e, 9.0 * e, Color("#6B4426"))


## ovo de dinossauro pintadinho na grama
func _ovo(ci: CanvasItem, c: Vector2, e: float, pinta: Color) -> void:
	_elipse(ci, c + Vector2(3, 4) * e, 15.0 * e, 6.0 * e, Color(0, 0, 0, 0.18))
	var centro := c + Vector2(0, -16) * e
	_elipse_b(ci, centro, 14.0 * e, 19.0 * e, Color("#FFF6E0"), 2.5 * e)
	_circ(ci, centro + Vector2(-5, -6) * e, 3.5 * e, pinta)
	_circ(ci, centro + Vector2(5, 2) * e, 4.5 * e, pinta)
	_circ(ci, centro + Vector2(-3, 9) * e, 3.0 * e, pinta)


func _flor(ci: CanvasItem, c: Vector2, e: float, cor: Color) -> void:
	_linha(ci, c, c + Vector2(0, 16) * e, Color("#2F7D25"), 3.0 * e)
	for k in 5:
		var a = TAU * k / 5.0
		_circ(ci, c + Vector2(cos(a), sin(a)) * 7.0 * e, 6.0 * e, cor)
	_circ(ci, c, 5.0 * e, Color("#FFB627"))


func _tufo(ci: CanvasItem, c: Vector2, e: float) -> void:
	var cor := Color("#3A8F28")
	for k in 3:
		var dx = (k - 1) * 7.0 * e
		_poly(ci, PoolVector2Array([c + Vector2(dx - 4 * e, 0), c + Vector2(dx + (k - 1) * 6.0 * e, -18.0 * e), c + Vector2(dx + 4 * e, 0)]), cor)


# =============================================================================
#  DESENHO: BURACOS, DINOSSAURINHOS E MARTELO
# =============================================================================

func _buraco_tras(ci: CanvasItem, c: Vector2, rx: float, ry: float) -> void:
	var cm := c + Vector2(0, ry * 0.35)
	_elipse(ci, cm + Vector2(0, ry * 0.5), rx * 1.5, ry * 1.9, Color(0, 0, 0, 0.18))
	_elipse(ci, cm, rx * 1.42 + 5.0, ry * 1.85 + 5.0, C_TERRA_ESCURA)
	_elipse(ci, cm, rx * 1.42, ry * 1.85, C_TERRA)
	_elipse(ci, c + Vector2(0, -ry * 0.15), rx * 1.3, ry * 1.45, C_TERRA_CLARA)
	_elipse(ci, c + Vector2(-rx * 0.45, -ry * 0.75), rx * 0.5, ry * 0.4, C_TERRA_CLARA.lightened(0.12))
	# pedras na beirada de tras
	var tam_p := [0.11, 0.06, 0.085, 0.13]
	var ang_p := [1.12, 1.33, 1.62, 1.86]
	for k in 4:
		var a = PI * float(ang_p[k])
		_pedra(ci, c + Vector2(cos(a) * rx * 1.18, sin(a) * ry * 1.32), rx * float(tam_p[k]),
			Color("#B9AEA2") if k % 2 == 0 else Color("#A3978B"))
	_elipse(ci, c, rx + 4.0, ry + 4.0, C_TERRA_ESCURA)
	_elipse(ci, c, rx, ry, C_BURACO)
	_elipse(ci, c + Vector2(0, ry * 0.25), rx * 0.82, ry * 0.62, Color("#140A03"))


func _buraco_frente(ci: CanvasItem, c: Vector2, rx: float, ry: float) -> void:
	var cm := c + Vector2(0, ry * 0.35)
	var p := PoolVector2Array()
	var n := 28
	for k in n + 1:
		var a = PI * k / n
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	for k in n + 1:
		var a = PI - PI * k / n
		p.append(cm + Vector2(cos(a) * rx * 1.42, sin(a) * ry * 1.85))
	_poly(ci, p, C_TERRA)
	# beirada clara na frente do buraco
	var beira := PoolVector2Array()
	for k in n + 1:
		var a = PI * k / n
		beira.append(c + Vector2(cos(a) * (rx + 2.0), sin(a) * (ry + 2.0)))
	ci.draw_polyline(beira, C_TERRA_CLARA, max(3.0, rx * 0.05), AA)
	# contorno de baixo do monte
	var base := PoolVector2Array()
	for k in n + 1:
		var a = PI * 0.08 + PI * 0.84 * k / n
		base.append(cm + Vector2(cos(a) * (rx * 1.42 + 2.0), sin(a) * (ry * 1.85 + 2.0)))
	ci.draw_polyline(base, C_TERRA_ESCURA, 5.0, AA)
	# torroes e pedras na frente
	var tam_f := [0.09, 0.12, 0.065]
	var ang_f := [0.2, 0.47, 0.78]
	for k in 3:
		var a = PI * float(ang_f[k])
		var pp := cm + Vector2(cos(a) * rx * 1.12, sin(a) * ry * 1.05)
		_circ(ci, pp + Vector2(rx * 0.16, ry * 0.1), rx * 0.035, C_TERRA_ESCURA)
		_pedra(ci, pp, rx * float(tam_f[k]), Color("#C2B7AA") if k % 2 == 0 else Color("#ADA195"))
	_tufo(ci, c + Vector2(-rx * 1.38, ry * 0.9), rx / 120.0 * 1.3)
	_tufo(ci, c + Vector2(rx * 1.4, ry * 1.0), rx / 120.0 * 1.2)


## mola e balanco do dino (o retrato pintado se estica junto)
func _transf_bicho(i: int) -> Array:
	var bq = buracos[i]
	var b: Dictionary = bq.b
	var u: float = bq.rx
	var desloc: float = (1.0 - b.alt) * (2.2 * u + bq.ry + 10.0)
	var esc := Vector2(1, 1)
	var ts: float = t - float(b.t_squash)
	if ts < 0.3:
		var k := ts / 0.3
		var mola := exp(-k * 4.0) * cos(k * 9.0)
		esc = Vector2(1.0 + 0.24 * mola, 1.0 - 0.3 * mola)
	elif b.fase == "cima":
		var bal := sin(t * 5.0 + i) * 0.015
		esc = Vector2(1.0 - bal, 1.0 + bal)
	return [desloc, esc]


func _expr_bicho(b: Dictionary) -> String:
	match b.fase:
		"bateu":
			return "tonto"
		"espetou":
			return "bravo"
		"ble":
			return "ble"
	if b.susto > 0.0:
		return "susto"
	if b.piscar < 0.0:
		return "pisca"
	return "feliz"


func _d_bicho(ci: Node2D, i: int) -> void:
	if i >= buracos.size() or ci.get_parent() == null:
		return
	var bq = buracos[i]
	var b: Dictionary = bq.b
	if b.empty() or not bq.ret.has("tl"):
		return
	var tr := _transf_bicho(i)
	ci.draw_set_transform(Vector2(0, tr[0]), 0.0, tr[1])
	_colar_retrato(ci, bq.ret)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


func _d_estrelas(ci: Node2D, i: int) -> void:
	if i >= buracos.size() or ci.get_parent() == null:
		return
	var bq = buracos[i]
	var b: Dictionary = bq.b
	if b.empty() or b.fase != "bateu":
		return
	var tr := _transf_bicho(i)
	ci.draw_set_transform(Vector2(0, tr[0]), 0.0, tr[1])
	_estrelinhas(ci, bq.rx)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


## retrato pintado do dino: a base do dino fica em (1,2u ; 2,05u) da imagem
func _pinta_retrato(ci: Node2D, r: Dictionary) -> void:
	if r.dados.empty():
		return
	var u: float = r.u
	var d: Array = r.dados
	ci.draw_set_transform(Vector2(1.2 * u, 2.05 * u), 0.0, Vector2(1, 1))
	_desenhar_bicho(ci, d[0], u, d[1], d[2], d[3], d[4], false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


func _colar_retrato(ci: CanvasItem, r: Dictionary) -> void:
	var tl: Dictionary = r.tl
	var u: float = r.u
	ci.draw_texture_rect(tl.vp.get_texture(), Rect2(Vector2(-1.2 * u, -2.05 * u), tl.vp.size / k_assar), false)


## pinta o retrato de novo so se o dino mudou de cara
func _retrato_ver(r: Dictionary, dados: Array) -> void:
	if not r.has("tl"):
		return
	var chave := str(dados)
	if chave != r.chave:
		r.chave = chave
		r.dados = dados
		_repintar(r.tl)


func _atualizar_retratos() -> void:
	for bq in buracos:
		var b: Dictionary = bq.b
		if not b.empty():
			_retrato_ver(bq.ret, [b.tipo, _expr_bicho(b), b.capacete, stepify(float(b.olhar), 0.1), int(b.get("especie", 0))])
	if estado == VITRINE and cena_vit == 1:
		var tipos := [NORMAL, OURO, CAPACETE, ESPINHO]
		for k in 4:
			var expr := "feliz"
			if k == 3:
				expr = "bravo" if fmod(t, 2.0) < 1.0 else "feliz"
			elif fmod(t + k * 0.7, 3.1) < 0.13:
				expr = "pisca"
			_retrato_ver(retratos_cartao[k], [tipos[k], expr, tipos[k] == CAPACETE, stepify(sin(t * 2.0 + k), 0.25),
				int(t / 1.6) % 3 if k == 0 else 0])


func _estrelinhas(ci: CanvasItem, u: float) -> void:
	var topo := -1.45 * u
	for k in 3:
		var a = t * 6.0 + TAU * k / 3.0
		var sp := Vector2(cos(a) * 0.55 * u, topo - 0.1 * u + sin(a) * 0.14 * u)
		_poly(ci, _pts_estrela(sp, 0.13 * u, 0.06 * u), C_TINTA)
		_poly(ci, _pts_estrela(sp, 0.1 * u, 0.045 * u), C_AMARELO)


## o dinossaurinho com a base no centro do buraco (y = 0) e o topo da cabeca em -1.45u
## especie (so para NORMAL e CAPACETE): 0 rex verde, 1 triceratops laranja, 2 estegossauro azul
func _desenhar_bicho(ci: CanvasItem, tipo: int, u: float, expr: String, capacete: bool, olhar: float, especie: int = 0, estrelas: bool = true) -> void:
	var w: float = max(2.5, u * 0.045)
	var esp := especie
	if tipo == OURO:
		esp = 0
	elif tipo == ESPINHO:
		esp = 3
	var cores: Array = CORES_DINO[esp]
	var corpo: Color = cores[0]
	var barriga: Color = cores[1]
	var mancha: Color = cores[2]
	var enfeite: Color = cores[3]
	if tipo == OURO:
		corpo = Color("#FFC21F")
		barriga = Color("#FFF0B0")
		mancha = Color("#F29A00")
		enfeite = Color("#FFE45C")
	var cc := Vector2(0, -0.73 * u)
	var topo := -1.45 * u
	# ---- atras da cabeca: espinhos, babado do triceratops ou placas ----
	if esp == 3:
		var cor_esp := Color("#E04B4B") if expr == "bravo" else enfeite
		var nesp := 13
		for k in nesp:
			var a = PI * 0.94 + PI * 1.12 * (k + 0.5) / nesp
			var d := Vector2(cos(a), sin(a))
			var lado := Vector2(-d.y, d.x) * 0.15 * u
			var b0 := cc + d * 0.5 * u
			_poly(ci, PoolVector2Array([b0 + lado * 1.4, cc + d * 1.1 * u, b0 - lado * 1.4]), C_TINTA)
			_poly(ci, PoolVector2Array([b0 + lado, cc + d * 1.02 * u, b0 - lado]), cor_esp)
	elif esp == 1:
		var fc := Vector2(0, -0.98 * u)
		var babado := _pts_elipse(fc, 0.98 * u, 0.86 * u, PI * 0.93, PI * 2.07, 30)
		babado.append(fc + Vector2(0, 0.3 * u))
		var babado_b := PoolVector2Array()
		for q in babado:
			babado_b.append(fc + (q - fc) * 1.0 + (q - fc).normalized() * w)
		_poly(ci, babado_b, C_TINTA)
		_poly(ci, babado, enfeite)
		for k in 7:
			var a = PI * 1.0 + PI * (k + 0.5) / 7.0
			_circ(ci, fc + Vector2(cos(a) * 0.82 * u, sin(a) * 0.7 * u), 0.075 * u, mancha)
	elif esp == 2 and not capacete:
		for k in 5:
			var a = PI * 1.18 + PI * 0.64 * k / 4.0
			var d := Vector2(cos(a), sin(a))
			var lado := Vector2(-d.y, d.x)
			var b0 := cc + d * 0.6 * u
			var alto := (0.42 if k == 2 else 0.34) * u
			var placa := PoolVector2Array([b0 + lado * 0.16 * u, b0 + d * alto * 0.6 + lado * 0.15 * u, b0 + d * alto,
				b0 + d * alto * 0.6 - lado * 0.15 * u, b0 - lado * 0.16 * u])
			var placa_b := PoolVector2Array()
			for q in placa:
				placa_b.append(b0 + (q - b0) * 1.0 + (q - b0).normalized() * w)
			_poly(ci, placa_b, C_TINTA)
			_poly(ci, placa, enfeite if k % 2 == 0 else Color("#FFD23F"))
	# ---- corpo ----
	_poly(ci, _pts_capsula(cc, 0.72 * u + w, 0.6 * u), C_TINTA)
	_poly_degrade(ci, _pts_capsula(cc, 0.72 * u, 0.6 * u), corpo.lightened(0.14), corpo.darkened(0.3), cc.y - 0.72 * u, 0.45 * u)
	# sombra do lado direito do corpo
	_elipse(ci, cc + Vector2(0.42 * u, 0.25 * u), 0.22 * u, 0.62 * u, Color(0.1, 0.05, 0.15, 0.12))
	# pintinhas de dinossauro
	for m in [[-0.48, -1.08, 0.085], [-0.6, -0.8, 0.055], [0.5, -1.12, 0.065], [0.58, -0.86, 0.085], [-0.57, -0.45, 0.06], [0.56, -0.5, 0.05]]:
		_circ(ci, Vector2(m[0], m[1]) * u, float(m[2]) * u, mancha)
	# brilho do corpo
	_elipse(ci, cc + Vector2(-0.36 * u, -0.3 * u), 0.08 * u, 0.17 * u, Color(1, 1, 1, 0.25))
	# barriga listrada
	_poly_degrade(ci, _pts_elipse(Vector2(0, -0.12 * u), 0.45 * u, 0.55 * u), barriga.lightened(0.12), barriga.darkened(0.18), -0.67 * u, 0.43 * u)
	for k in 3:
		var yb = (-0.34 + k * 0.15) * u
		var lb = (0.3 - abs(k - 1) * 0.03) * u
		_linha(ci, Vector2(-lb, yb), Vector2(lb, yb), barriga.darkened(0.12), w * 0.6)
	# bracinhos curtos segurando a beira do buraco, com garrinhas
	var cor_pata := corpo.darkened(0.08)
	for sx in [-1.0, 1.0]:
		var pc := Vector2(sx * 0.47 * u, 0.06 * u)
		_elipse_b(ci, pc, 0.16 * u, 0.1 * u, cor_pata, w * 0.8)
		for k in 3:
			var x0 = pc.x + (k - 1) * 0.075 * u
			var garra := PoolVector2Array([Vector2(x0 - 0.028 * u, pc.y + 0.05 * u), Vector2(x0 + 0.028 * u, pc.y + 0.05 * u), Vector2(x0, pc.y + 0.13 * u)])
			_poly(ci, garra, C_CREME)
	# bochechas
	for sx in [-1.0, 1.0]:
		_elipse(ci, Vector2(sx * 0.5 * u, -0.66 * u), 0.1 * u, 0.06 * u, Color(1.0, 0.45, 0.55, 0.45))
	# ---- olhos ----
	var ye := -1.0 * u
	for sx in [-1.0, 1.0]:
		var e := Vector2(sx * 0.25 * u, ye)
		match expr:
			"pisca":
				_arco(ci, e + Vector2(0, -0.02 * u), 0.14 * u, PI * 0.15, PI * 0.85, C_TINTA, w)
			"tonto":
				var r := 0.12 * u
				_linha(ci, e + Vector2(-r, -r), e + Vector2(r, r), C_TINTA, w * 1.2)
				_linha(ci, e + Vector2(-r, r), e + Vector2(r, -r), C_TINTA, w * 1.2)
			"ble":
				_arco(ci, e + Vector2(0, 0.06 * u), 0.14 * u, PI * 1.15, PI * 1.85, C_TINTA, w * 1.1)
			_:
				var ry := 0.22 * u if expr != "susto" else 0.25 * u
				_elipse_b(ci, e, 0.19 * u, ry, C_BRANCO, w * 0.8)
				var pr := 0.11 * u if expr != "susto" else 0.07 * u
				var pp := e + Vector2(olhar * 0.05 * u - sx * 0.015 * u, 0.04 * u)
				if expr == "bravo":
					pp = e + Vector2(-sx * 0.03 * u, 0.06 * u)
				_circ(ci, pp, pr, C_TINTA)
				_circ(ci, pp + Vector2(-0.035, -0.045) * u, pr * 0.38, C_BRANCO)
		if expr == "bravo" or (esp == 3 and expr != "tonto"):
			var inc := 0.1 * u if expr == "bravo" else 0.05 * u
			_linha(ci, e + Vector2(-sx * 0.17 * u, -0.27 * u - inc), e + Vector2(sx * 0.14 * u, -0.25 * u + inc * 0.6), C_TINTA, w * 1.1)
	# chifres do triceratops (dois em cima dos olhos)
	if esp == 1 and not capacete:
		for sx in [-1.0, 1.0]:
			var hb := Vector2(sx * 0.3 * u, -1.3 * u)
			var chifre := PoolVector2Array([hb + Vector2(-0.08 * u, 0.04 * u), hb + Vector2(sx * 0.12 * u, -0.34 * u), hb + Vector2(0.08 * u, 0.04 * u)])
			var chifre_b := PoolVector2Array([hb + Vector2(-0.08 * u - w, 0.04 * u + w * 0.5), hb + Vector2(sx * 0.12 * u, -0.34 * u - w * 1.6), hb + Vector2(0.08 * u + w, 0.04 * u + w * 0.5)])
			_poly(ci, chifre_b, C_TINTA)
			_poly(ci, chifre, C_CREME)
	# ---- focinho largo com narinas ----
	_elipse_b(ci, Vector2(0, -0.64 * u), 0.34 * u, 0.2 * u, corpo.lightened(0.22), w * 0.7)
	for sx in [-1.0, 1.0]:
		_elipse(ci, Vector2(sx * 0.09 * u, -0.7 * u), 0.035 * u, 0.025 * u, C_TINTA)
	if esp == 1:
		# chifrinho do nariz
		var nb := Vector2(0, -0.8 * u)
		_poly(ci, PoolVector2Array([nb + Vector2(-0.07 * u - w, 0.02 * u), nb + Vector2(0, -0.2 * u - w * 1.4), nb + Vector2(0.07 * u + w, 0.02 * u)]), C_TINTA)
		_poly(ci, PoolVector2Array([nb + Vector2(-0.07 * u, 0.02 * u), nb + Vector2(0, -0.2 * u), nb + Vector2(0.07 * u, 0.02 * u)]), C_CREME)
	# ---- boca ----
	var bm := Vector2(0, -0.5 * u)
	match expr:
		"tonto", "susto":
			_elipse_b(ci, bm + Vector2(0, 0.02 * u), 0.08 * u, 0.1 * u, Color("#7A1F35"), w * 0.7)
			_elipse(ci, bm + Vector2(0, 0.06 * u), 0.05 * u, 0.04 * u, Color("#FF7F98"))
		"bravo":
			_arco(ci, bm + Vector2(0, 0.14 * u), 0.15 * u, PI * 1.2, PI * 1.8, C_TINTA, w)
			for k in 4:
				var xd = (k - 1.5) * 0.06 * u
				_poly(ci, PoolVector2Array([Vector2(xd - 0.03 * u, bm.y - 0.02 * u), Vector2(xd + 0.03 * u, bm.y - 0.02 * u), Vector2(xd, bm.y + 0.05 * u)]), C_BRANCO)
		"ble":
			_arco(ci, bm + Vector2(0, -0.04 * u), 0.16 * u, PI * 0.1, PI * 0.9, C_TINTA, w)
			_elipse_b(ci, bm + Vector2(0.02 * u, 0.12 * u), 0.075 * u, 0.07 * u, Color("#FF5E7E"), w * 0.6)
		_:
			_arco(ci, bm + Vector2(0, -0.07 * u), 0.17 * u, PI * 0.12, PI * 0.88, C_TINTA, w)
			if esp != 3:
				# dentinhos de dinossauro
				for sx in [-1.0, 1.0]:
					var dc := Vector2(sx * 0.1 * u, bm.y + 0.075 * u)
					_poly(ci, PoolVector2Array([dc + Vector2(-0.035 * u - w * 0.5, -0.02 * u), dc + Vector2(0.035 * u + w * 0.5, -0.02 * u), dc + Vector2(0, 0.07 * u + w * 0.6)]), C_TINTA)
					_poly(ci, PoolVector2Array([dc + Vector2(-0.035 * u, -0.015 * u), dc + Vector2(0.035 * u, -0.015 * u), dc + Vector2(0, 0.07 * u)]), C_BRANCO)
	# ---- crista do rex / coroa do dourado ----
	if tipo == OURO and not capacete:
		var cy := topo + 0.06 * u
		var coroa := PoolVector2Array([Vector2(-0.3 * u, cy), Vector2(-0.34 * u, cy - 0.3 * u), Vector2(-0.15 * u, cy - 0.14 * u),
			Vector2(0, cy - 0.36 * u), Vector2(0.15 * u, cy - 0.14 * u), Vector2(0.34 * u, cy - 0.3 * u), Vector2(0.3 * u, cy)])
		var coroa_b := PoolVector2Array()
		for q in coroa:
			coroa_b.append(q * 1.12 + Vector2(0, cy * -0.12))
		_poly(ci, coroa_b, C_TINTA)
		_poly(ci, coroa, Color("#FFE45C"))
		_circ(ci, Vector2(0, cy - 0.08 * u), 0.05 * u, C_VERMELHO)
	elif esp == 0 and not capacete:
		for k in 3:
			var xc = (k - 1) * 0.2 * u
			var alto = (0.26 if k == 1 else 0.19) * u
			var yb = topo + (0.05 if k == 1 else 0.09) * u
			_poly(ci, PoolVector2Array([Vector2(xc - 0.11 * u - w, yb + w), Vector2(xc, yb - alto - w * 1.5), Vector2(xc + 0.11 * u + w, yb + w)]), C_TINTA)
			_poly(ci, PoolVector2Array([Vector2(xc - 0.11 * u, yb), Vector2(xc, yb - alto), Vector2(xc + 0.11 * u, yb)]), enfeite)
	# capacete de obra
	if capacete:
		var hc := Vector2(0, -1.25 * u)
		_poly(ci, _pts_capsula(hc, 0.58 * u + w, hc.y), C_TINTA)
		_poly(ci, _pts_capsula(hc, 0.58 * u, hc.y), Color("#FFD21F"))
		ci.draw_rect(Rect2(-0.08 * u, hc.y - 0.58 * u, 0.16 * u, 0.58 * u), Color("#F2B705"))
		_elipse(ci, hc + Vector2(-0.25 * u, -0.32 * u), 0.08 * u, 0.12 * u, Color(1, 1, 1, 0.55))
		_elipse_b(ci, hc, 0.8 * u, 0.09 * u, Color("#FFC107"), w)
	# aviso "!" do espinhudo
	if esp == 3 and expr != "tonto":
		var bc := Vector2(0.66 * u, topo - 0.28 * u)
		_elipse_b(ci, bc, 0.2 * u, 0.2 * u, C_VERMELHO, w * 0.8, C_BRANCO)
		ci.draw_rect(Rect2(bc.x - 0.035 * u, bc.y - 0.13 * u, 0.07 * u, 0.15 * u), C_BRANCO)
		_circ(ci, bc + Vector2(0, 0.1 * u), 0.04 * u, C_BRANCO)
	# estrelinhas rodando na cabeca (no retrato pintado elas vem por cima, ao vivo)
	if expr == "tonto" and estrelas:
		_estrelinhas(ci, u)


## martelo de brinquedo: a ponta do cabo (pivo) gira; ang = 0 bate em alvo
func _desenhar_martelo(ci: CanvasItem, alvo: Vector2, ang: float, u: float, a: float) -> void:
	var L := 1.9 * u
	var hr := 0.36 * u           # raio da cabeca
	var hl := 0.64 * u           # meia altura da cabeca
	var pivo := alvo + Vector2(L, -hl)
	ci.draw_set_transform(pivo, ang, Vector2(1, 1))
	var tinta := _ca(C_TINTA, a)
	# cabo
	var cabo := Rect2(Vector2(-L, -0.1 * u), Vector2(L + 0.15 * u, 0.2 * u))
	ci.draw_rect(cabo.grow(4.0), tinta)
	ci.draw_rect(cabo, _ca(Color("#C68A4E"), a))
	ci.draw_rect(Rect2(Vector2(-L, -0.02 * u), Vector2(L, 0.05 * u)), _ca(Color("#A66B35"), a))
	ci.draw_rect(Rect2(Vector2(-0.35 * u, -0.12 * u), Vector2(0.5 * u, 0.24 * u)), _ca(Color("#E0464A"), a))
	_circ(ci, Vector2(0.2 * u, 0), 0.15 * u + 4.0, tinta)
	_circ(ci, Vector2(0.2 * u, 0), 0.15 * u, _ca(Color("#E0464A"), a))
	# cabeca (um cilindro em pe)
	var cab := Rect2(Vector2(-L - hr, -hl), Vector2(hr * 2.0, hl * 2.0))
	_elipse(ci, Vector2(-L, -hl), hr + 4.0, hr * 0.32 + 4.0, tinta)
	_elipse(ci, Vector2(-L, hl), hr + 4.0, hr * 0.32 + 4.0, tinta)
	ci.draw_rect(cab.grow_individual(4.0, 0, 4.0, 0), tinta)
	ci.draw_rect(cab, _ca(Color("#F0483E"), a))
	ci.draw_rect(Rect2(Vector2(-L - hr, -hl), Vector2(hr * 0.5, hl * 2.0)), _ca(Color("#FF7A6E"), a))
	ci.draw_rect(Rect2(Vector2(-L + hr * 0.45, -hl), Vector2(hr * 0.55, hl * 2.0)), _ca(Color("#C9302C"), a))
	for sy in [-1.0, 1.0]:
		ci.draw_rect(Rect2(Vector2(-L - hr, sy * hl * 0.62 - 0.06 * u), Vector2(hr * 2.0, 0.12 * u)), _ca(C_AMARELO, a))
	_elipse(ci, Vector2(-L, -hl), hr, hr * 0.32, _ca(Color("#FF8F85"), a))
	_elipse(ci, Vector2(-L, hl), hr, hr * 0.32, _ca(Color("#B32A26"), a))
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
				var sp: Vector2 = bq.c + Vector2(cos(a) * bq.rx * 0.95, -bq.rx * 0.8 + sin(a) * bq.rx * 0.6)
				var tw := 0.5 + 0.5 * sin(t * 9.0 + k * 2.0)
				_poly(ci, _pts_estrela(sp, 16.0 * tw + 6.0, 5.0, 4, t), Color(1.0, 0.95, 0.6, 0.9))
	# martelos
	for m in marteladas:
		var dt: float = t - float(m.t0)
		var ang := 0.0
		var a := 1.0
		var sobe := Vector2.ZERO
		if dt < 0.06:
			ang = lerp(1.15, -0.05, dt / 0.06)
			# rastro do movimento
			for k in 2:
				var ang2 = ang + 0.22 * (k + 1)
				_desenhar_martelo(ci, m.alvo, ang2, m.u, 0.18 / (k + 1))
		elif dt < 0.16:
			ang = -0.05 + 0.05 * sin((dt - 0.06) / 0.1 * PI)
		else:
			var k := (dt - 0.16) / 0.2
			ang = lerp(0.0, 0.9, k)
			sobe = Vector2(0, -60.0 * k)
			a = 1.0 - k
		_desenhar_martelo(ci, m.alvo + sobe, ang, m.u, a)
	# particulas
	for p in part:
		var k: float = p.vida / p.dur
		var a: float = 1.0 - k * k
		match p.forma:
			"estrela":
				_poly(ci, _pts_estrela(p.pos, p.tam, p.tam * 0.45, 5, p.rot), _ca(p.cor, a))
			"brilho":
				_poly(ci, _pts_estrela(p.pos, p.tam, p.tam * 0.25, 4, p.rot), _ca(p.cor, a))
			"capacete":
				ci.draw_set_transform(p.pos, p.rot, Vector2(1, 1))
				var u: float = p.tam
				_poly(ci, _pts_capsula(Vector2.ZERO, 0.58 * u + 4.0, 0.0), _ca(C_TINTA, a))
				_poly(ci, _pts_capsula(Vector2.ZERO, 0.58 * u, 0.0), _ca(Color("#FFD21F"), a))
				_elipse_b(ci, Vector2.ZERO, 0.8 * u, 0.09 * u, _ca(Color("#FFC107"), a), 4.0, _ca(C_TINTA, a))
				ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
			_:
				_circ(ci, p.pos, p.tam * (1.0 - k * 0.4), _ca(p.cor, a))
	# POW! e pontos
	for f in fx:
		var dt: float = t - float(f.t0)
		var k: float = dt / f.dur
		if f.tipo == "pow":
			var s: float = min(1.0, dt / 0.07) * (1.0 + 0.1 * sin(dt * 30.0) * (1.0 - k))
			var a := 1.0 if k < 0.6 else 1.0 - (k - 0.6) / 0.4
			ci.draw_set_transform(f.pos, f.rot, Vector2(s, s))
			var r: float = f.u * 0.78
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
		_txt(ci, "titulo", tam, pos + Vector2(0, tam * 0.1), ch, Color(0, 0, 0, 0.3), 0, 10)
		_txt(ci, "titulo", tam, pos, ch, CORES_LETRAS[k % CORES_LETRAS.size()], 0, 10)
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
	var itens := [[NORMAL, "DINO", "+100", C_VERDE], [OURO, "DINO DE OURO", "+300", C_LARANJA],
		[CAPACETE, "CAPACETE", "2 MARTELADAS", C_AZUL], [ESPINHO, "ESPINHUDO", "NÃO BATA!", C_VERMELHO]]
	for k in 4:
		var cx = r.position.x + r.size.x * (k + 0.5) / 4.0
		var base := Vector2(cx, r.position.y + 380)
		var u := 92.0
		_buraco_tras(ci, base, u, u * 0.34)
		var rc: Dictionary = retratos_cartao[k]
		if rc.has("tl"):
			ci.draw_set_transform(base, 0.0, Vector2(1, 1))
			_colar_retrato(ci, rc)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
		_buraco_frente(ci, base, u, u * 0.34)
		_txt(ci, "titulo", 30, Vector2(cx, r.position.y + 470), itens[k][1], _ca(C_TINTA, a))
		var lw := _larg("titulo", 26, itens[k][2]) + 40
		var rp := Rect2(cx - lw * 0.5, r.position.y + 498, lw, 46)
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
