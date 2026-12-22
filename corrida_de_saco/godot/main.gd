extends Spatial
## ============================================================================
##  CORRIDA DE SACO 3D - Lazer & Sport (Godot 3.6, GLES2: roda na TV Box e no PC)
## ============================================================================
##  Festa junina em 3D! A camera fica atras da crianca, que corre dentro do
##  saco numa pista de terra com 4 faixas, contra 3 amigos (o computador).
##
##    PULAR (botao grande) .. cada aperto e um pulo para a frente
##        PULO BOM ......... apertou com o saco parado no chao
##        PULO PERFEITO .... apertou bem quando o saco tocou o chao: vai mais longe!
##        TROPECOU ......... apertou demais com o saco no ar: cai e perde tempo
##                           (no nivel FACIL ninguem tropeca)
##    ESQUERDA / DIREITA .... troca de faixa para desviar dos FARDOS DE FENO
##                           (bateu = cai) e das POCAS DE LAMA (atola), e para
##                           pegar os MILHOS
##
##  Maquina com um botao so? No menu, DESVIOS: DESLIGADOS tira os obstaculos
##  e a corrida fica so no ritmo do pulo.
##
##  PULO DE VERDADE: a crianca pula no saco em cima de um tapete de contato e
##  um Arduino (arduino/corrida_de_saco_arduino) manda um pulo cada vez que ela
##  sai do chao (o Nano aperta um botao do encoder USB; o Leonardo / Pro Micro
##  vira teclado e manda Espaco). No menu, COMO A CRIANCA PULA: PULO DE VERDADE (TAPETE): pular
##  rapido nunca derruba e emendar um pulo no outro e PERFEITO.
##
##  QUALIDADE DA IMAGEM (menu): AUTOMATICA usa TV BOX no Android e PC no
##  Windows (imagem maior reduzida = bordas ainda mais lisas e luz em cada
##  ponto); se a maquina nao aguentar, desce um nivel sozinha.
##  Para testar no PC: --qualidade=leve, tvbox, pc ou pc_max.
##
##  Chegou primeiro? Ouro! O tempo entra no recorde (os 5 melhores de cada
##  distancia). 1 crianca por vez.
##
##  VISUAL 3.1 (TUDO 3D, LISO E COLORIDO): dia de sol com ceu azul e nuvens
##  fofas, cores vivas, nada de textura de pontinhos (sem pixel quebrado):
##  a terra, a grama, as listras do saco e o chapeu de palha sao formas e
##  cores de verdade. As criancas sao bonecas lisas e gordinhas com contorno
##  de desenho animado: cabeca redonda, olhos grandes com brilho e piscada,
##  bochechas rosadas, sorriso, franja, chapeu de palha com fita, bone,
##  trancas com lacos; camisa de festa junina com listras, lenco, botoes e o
##  numero nas costas; saco de estopa com a boca dobrada, listras vermelha e
##  azul, remendos e laco de corda; cabelo e chapeu quicam no pulo. O publico
##  e de bonequinhos redondos que pulam e abanam. Arraial com barracas,
##  bandeirinhas, fogueiras, arvores, moitas, pedras e flores; sombras
##  redondas e macias embaixo de cada um; antisserrilhado (FXAA) em todas as
##  qualidades; placar com paineis grossos e letras com volume.
##
##  Este script e o jogo inteiro: monta o cenario e os personagens 3D com
##  formas geradas aqui mesmo, desenha o placar e sintetiza os sons (sem
##  modelos, imagens, audios ou outras cenas). Basta um no Spatial com este
##  script. As fontes ficam em res://fontes (se faltarem, usa a padrao).
##
##  BOTOES: o encoder USB (ou o Arduino Leonardo / Pro Micro) pode aparecer
##  como TECLADO ou como CONTROLE; os dois funcionam. Na configuracao,
##  APRENDER BOTOES grava o botao de pular
##  (um ou dois), esquerda, direita, a entrada do moedeiro e o botao de servico.
##    sem aprender: PULAR = qualquer botao do controle (ou Espaco, Enter, seta
##                  para cima, W, Z, X); ESQUERDA/DIREITA = setas, A/D, o
##                  direcional do controle ou o manche para os lados.
##  CONFIGURACAO: tecla 9 do controle remoto, F1 ou M (ou o botao de servico).
##  FICHA: tecla F ou a entrada do moedeiro.  Esc: volta para a vitrine.
##  F11 ou Alt+Enter: tela cheia / janela (PC).
## ============================================================================

const VERSAO := "3.1"
const W := 1920.0
const H := 1080.0
const MIX := 22050
const AA := true

enum {VITRINE, CONTAGEM, CORRIDA, CHEGADA, FIM, APRENDER}

const OPCOES_DIST := [40, 60, 80, 100]
## qualidade da imagem: AUTOMATICA escolhe TV BOX no Android e PC no Windows
const QUALIDADES := ["auto", "leve", "tvbox", "pc", "pc_max"]
const NOMES_QUALIDADE := {"auto": "AUTOMÁTICA", "leve": "TV BOX LEVE", "tvbox": "TV BOX", "pc": "PC", "pc_max": "PC MÁXIMA"}
##   escala ...... resolucao do 3D (1.5 e 2 = supersample: bordas lisas no PC)
##   det ......... quantos lados tem as formas redondas (cenario, ceu, publico)
##   torcida ..... quanta gente atras da cerca
##   longe ....... ate onde a camera enxerga (metros)
##   luz_pixel ... luz calculada em cada ponto da tela (mais bonito, mais pesado)
##   fxaa ........ antisserrilhado: alisa as bordas (ligado em todas)
## (sombra de verdade e brilho ficaram de fora: as sombras sao manchas
## redondas e macias, que nao tremem nem quebram em pontinhos)
const PERFIS := {
	"leve": {"escala": 0.75, "det": 0.6, "torcida": 0.35, "longe": 60.0, "luz_pixel": false, "fxaa": true},
	"tvbox": {"escala": 1.0, "det": 0.8, "torcida": 0.55, "longe": 74.0, "luz_pixel": false, "fxaa": true},
	"pc": {"escala": 1.5, "det": 1.0, "torcida": 1.0, "longe": 95.0, "luz_pixel": true, "fxaa": true},
	"pc_max": {"escala": 2.0, "det": 1.25, "torcida": 1.3, "longe": 110.0, "luz_pixel": true, "fxaa": true},
}
const NOMES_DIF := ["FÁCIL", "MÉDIO", "DIFÍCIL"]
const CONTA := 3.0
const TEMPO_FIM := 15.0
const ESPERA_APRENDER := 8.0

# ---- o pulo ----------------------------------------------------------------------
const PULO_DUR := 0.4
const PULO_BOM := 0.75          # metros
const PULO_PERFEITO := 1.1
const PULO_ALTO := 0.42         # altura do pulo (m)
const PULO_ALTO_PERF := 0.6
const ANTES_DO_CHAO := 0.1      # apertar um pouquinho antes de cair tambem vale perfeito
const JANELA := [0.24, 0.18, 0.14]      # depois de cair, por nivel
const TROPECA := [99, 4, 3]             # apertos no ar que derrubam, por nivel
const JANELA_TAPETE := 0.36             # PULO DE VERDADE: emendar os pulos e perfeito
const CAIDO_DUR := 1.1
const LAMA_DUR := 0.75
const INATIVO_AVISO := 4.0
const INATIVO_DESISTE := 25.0

# ---- a pista -----------------------------------------------------------------------
const FAIXAS := 4
const LARG_FAIXA := 1.3         # metros entre o meio de uma faixa e o da outra
const FAIXA_JOGADOR := 2
const VEL_LATERAL := 7.5        # m/s trocando de faixa
const PISTA_COMPR := 135.0      # metros de pista montados depois da largada
const FENO_MEIO := 0.36         # meia profundidade do fardo
const LAMA_MEIO := 0.75

# ---- teclas de fabrica -------------------------------------------------------------
const TECLAS_PULO := [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_UP, KEY_W, KEY_Z, KEY_X]
const TECLAS_ESQ := [KEY_LEFT, KEY_A]
const TECLAS_DIR := [KEY_RIGHT, KEY_D]
const JOY_ESQ := ["j14", "a0-"]
const JOY_DIR := ["j15", "a0+"]

# ---- cores -------------------------------------------------------------------------
const C_TINTA := Color("#2B1B2E")
const C_NEBLINA := Color("#C4ECFF")     # ar azulado do dia (e o fim do chao)
const C_CREME := Color("#FFF6E0")
const C_BRANCO := Color("#FFFFFF")
const C_AMARELO := Color("#FFD23F")
const C_LARANJA := Color("#FF8A1F")
const C_VERMELHO := Color("#F2384A")
const C_VERDE := Color("#3BD16F")
const C_AZUL := Color("#3FA7FF")
const C_ROXO := Color("#B07CFF")
const C_ROSA := Color("#FF5C9A")
const C_SACO := Color("#F2BC72")
const C_PALHA := Color("#FFD653")
const C_MARROM := Color("#8A5A35")
const CORES_LETRAS := [Color("#FFD23F"), Color("#FF8A1F"), Color("#FF5C7A"), Color("#3BD16F"), Color("#3FA7FF"), Color("#B07CFF")]
const CORES_BANDEIRA := [Color("#FF4F6D"), Color("#FFD23F"), Color("#3FA7FF"), Color("#3BD16F"), Color("#FF8A1F"), Color("#B07CFF"), Color("#FFFFFF")]

## os bonecos: os 3 amigos do computador, o jogador e o LULA (da demonstracao)
const CORREDORES := [
	{"nome": "ZÉ", "camisa": Color("#2F7DE1"), "pele": Color("#F1C27D"), "cabelo": Color("#6B4223"), "chapeu": "palha",
		"ritmo": 0.94, "numero": 7, "lenco": Color("#FFD23F"), "sardas": true},
	{"nome": "CHICA", "camisa": Color("#FF6FAE"), "pele": Color("#C68642"), "cabelo": Color("#2B1A12"), "chapeu": "trancas",
		"ritmo": 1.0, "numero": 3, "lenco": Color("#3FA7FF"), "sardas": false},
	{"nome": "TONICO", "camisa": Color("#3BB54A"), "pele": Color("#8D5524"), "cabelo": Color("#1E130C"), "chapeu": "bone",
		"ritmo": 1.05, "numero": 5, "lenco": Color("#FF8A1F"), "sardas": false},
	{"nome": "VOCÊ", "camisa": Color("#E53935"), "pele": Color("#E8B48A"), "cabelo": Color("#8A5228"), "chapeu": "palha",
		"ritmo": 1.0, "numero": 1, "lenco": Color("#FFFFFF"), "sardas": true},
	{"nome": "LULA", "camisa": Color("#FF8A1F"), "pele": Color("#F1C27D"), "cabelo": Color("#3A2416"), "chapeu": "bone",
		"ritmo": 1.0, "numero": 9, "lenco": Color("#3BD16F"), "sardas": false},
]
const BARRACAS := ["PIPOCA", "PESCARIA", "CANJICA", "PAÇOCA", "MAÇÃ DO AMOR", "CORREIO ELEGANTE", "PAMONHA", "ARGOLA",
	"QUENTÃO", "CURAU", "BOLO DE MILHO", "ARGOLA"]

const ARQ_FONTES := {
	"titulo": "res://fontes/Unbounded-Black.ttf",
	"forte": "res://fontes/Sora-ExtraBold.ttf",
	"texto": "res://fontes/Sora-SemiBold.ttf",
}

const ITENS_MENU := ["modo", "fichas_partida", "creditos", "distancia", "dificuldade", "pulo", "desvios", "qualidade",
	"vol_musica", "vol_efeitos", "aprender", "botoes_fabrica", "zerar", "sair"]
const ROTULOS_MENU := {"modo": "MODO", "fichas_partida": "FICHAS POR PARTIDA", "creditos": "FICHAS GUARDADAS",
	"distancia": "DISTÂNCIA DA CORRIDA", "dificuldade": "DIFICULDADE", "desvios": "DESVIOS (FENO, LAMA, MILHO)", "qualidade": "QUALIDADE DA IMAGEM", "pulo": "COMO A CRIANÇA PULA",
	"vol_musica": "VOLUME DA MÚSICA", "vol_efeitos": "VOLUME DOS EFEITOS", "aprender": "APRENDER BOTÕES",
	"botoes_fabrica": "BOTÕES DE FÁBRICA", "zerar": "ZERAR RECORDES", "sair": "SALVAR E SAIR"}

# ---- configuracao (salva em user://) ----------------------------------------------
var arq_cfg := "user://corrida_de_saco.cfg"
var cfg := {
	"modo": "livre",
	"fichas_partida": 1,
	"creditos": 0,
	"distancia": 60,
	"dificuldade": 1,
	"desvios": true,
	"qualidade": "auto",      # auto, leve, tvbox, pc, pc_max
	"pulo": "botao",          # botao: aperta o botao | tapete: pula de verdade no tapete (Arduino)
	"auto_leve": false,       # a AUTOMATICA mediu que a maquina nao aguenta e desceu um nivel
	"vol_musica": 6,
	"vol_efeitos": 8,
}
var cods_pulo := []         # botoes aprendidos para pular (vazio = de fabrica)
var cod_esq := ""
var cod_dir := ""
var cod_ficha := ""
var cod_servico := ""
var recordes := {}          # "60" -> [{"tempo": float, "data": "dd/mm"}], do mais rapido
var _eixos := {}

# ---- estado ------------------------------------------------------------------------
var estado := VITRINE
var t := 0.0
var t_estado := 0.0
var corr := []              # os 4 corredores (indice 3 = jogador)
var dist := 60.0
var t_corrida := 0.0
var chegaram := []          # indices na ordem de chegada
var posicao := 0            # posicao atual do jogador (1 a 4)
var _pos_ant := 0
var tempo_final := 0.0
var novo_recorde := false
var pos_recorde := -1
var _t_ultimo_aperto := 0.0
var _demo := false
var obst := []              # fenos, lamas e milhos da corrida
var milhos := 0
var milhos_total := 0

# vitrine
var cena_vit := 0
var t_cena := 0.0
var plano_vit := 0
var _t_sem_ficha := -9.0
var _t_ficha := -9.0

# efeitos 2D (por cima do 3D)
var part := []
var fx := []
var avisos := []
var confete := []
var tremor := 0.0

# menu
var menu_aberto := false
var menu_i := 0
var menu_confirma := ""
var menu_msg := ""
var _t_menu_msg := -9.0

# aprender
var apr_passo := 0          # 0 pular, 1 pular 2, 2 esquerda, 3 direita, 4 ficha, 5 servico
var apr_pulo := []
var apr_esq := ""
var apr_dir := ""
var apr_ficha := ""
var apr_servico := ""
var apr_t := 0.0
var apr_msg := ""
var _t_apr_msg := -9.0
var _apr_fim := -1.0

# 3D
var camera: Camera
var luz: DirectionalLight
var cenario: Spatial
var no_obst: Spatial
var arco_chegada: Spatial
var faixa_chegada: MeshInstance
var placas := []
var podio: Spatial
var bonecos := []           # os 5 bonecos montados (ver _montar_boneco)
var poeira: CPUParticles
var respingo: CPUParticles
var brilho: CPUParticles
var torcida_mm: Array = []
var fogos := []
var cam_pos := Vector3(0, 2.4, 5.0)
var cam_alvo := Vector3(0, 0.8, -4.0)
var cam_fov := 62.0
var _cam_corte := true      # na proxima atualizacao a camera pula direto (sem suavizar)

# materiais e texturas
var mat_boneco: ShaderMaterial
var mat_contorno: ShaderMaterial
var mat_cena: SpatialMaterial
var mat_cena_tex := {}
var mat_sombra: SpatialMaterial
var mat_fogo: SpatialMaterial
var _malhas := {}           # malhas que se repetem (milho, feno, lama...)
var _regioes := {}          # (sem atlas: tudo e cor lisa)
var _blobs_ped := []        # sombras redondas do pedaco do arraial em montagem

# 2D
var tela2d: CanvasLayer
var c_efeitos: Node2D
var c_hud: Node2D
var c_tela: Node2D

# fontes
var _dados_fonte := {}
var _fontes := {}
var _fonte_padrao: Font

# som
var _sons := {}
var _canais := []
var _t_canal := []
var _musica: AudioStreamPlayer
var _musica_pronta: AudioStreamSample = null
var _musica_tom := 1.0
var _job := {}

var autoteste := false

# qualidade da imagem
var perfil := {}
var det := 1.0                  # detalhe das malhas que estao sendo montadas
var _qualidade_ini := ""
var vp3d: Viewport = null       # o 3D numa tela propria quando a escala nao e 1
var tela3d: TextureRect = null
var ceu: Spatial                # o ceu (acompanha a camera)


# =============================================================================
#  INICIO
# =============================================================================

func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_args():
		if a == "--autoteste":
			autoteste = true
	if autoteste:
		arq_cfg = "user://corrida_de_saco_teste.cfg"
		var d = Directory.new()
		if d.file_exists(arq_cfg):
			d.remove(arq_cfg)
	_carregar_fontes()
	_carregar_cfg()
	for a in OS.get_cmdline_args():
		# para testar no PC como fica na TV Box: --qualidade=tvbox (ou leve, pc, pc_max)
		if a.begins_with("--qualidade=") and a.substr(12) in QUALIDADES:
			cfg.qualidade = a.substr(12)
	_definir_perfil()
	_montar_materiais()
	_montar_mundo()
	for k in CORREDORES.size():
		bonecos.append(_montar_boneco(k))
	_preparar_tela3d()
	tela2d = CanvasLayer.new()
	add_child(tela2d)
	c_efeitos = _camada(tela2d, "_d_efeitos")
	c_hud = _camada(tela2d, "_d_hud")
	c_tela = _camada(tela2d, "_d_tela")
	_preparar_sons()
	_mudar(VITRINE)
	if autoteste and ResourceLoader.exists("res://ferramentas/teste_auto.gd"):
		add_child(load("res://ferramentas/teste_auto.gd").new())


func qualidade_real() -> String:
	var q := str(cfg.qualidade)
	if q == "auto":
		if OS.get_name() in ["Android", "iOS", "HTML5"]:
			q = "leve" if bool(cfg.auto_leve) else "tvbox"
		else:
			q = "tvbox" if bool(cfg.auto_leve) else "pc"
	return q


## AUTOMATICA: mede os quadros na vitrine; se ficar abaixo de ~38 quadros por
## segundo, desce um nivel (TV BOX -> TV BOX LEVE, PC -> TV BOX) e grava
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
		cfg.auto_leve = bool(cfg.auto_leve)
		set_meta("medido", true)


func _definir_perfil() -> void:
	_qualidade_ini = str(cfg.qualidade)
	var q := qualidade_real()
	perfil = PERFIS[q].duplicate()
	perfil["nome"] = q
	det = float(perfil.det)


## no PC o 3D e desenhado maior e reduzido com media de 4 pontos (bordas
## lisas sem depender do antisserrilhado da placa); na TV BOX LEVE, menor.
## O FXAA alisa as bordas em todas as qualidades (sem escadinha de pixel)
func _preparar_tela3d() -> void:
	get_viewport().fxaa = bool(perfil.fxaa)
	if abs(float(perfil.escala) - 1.0) < 0.01:
		return
	get_viewport().fxaa = false
	vp3d = Viewport.new()
	vp3d.fxaa = bool(perfil.fxaa)
	vp3d.render_target_v_flip = true
	vp3d.render_target_update_mode = Viewport.UPDATE_ALWAYS
	vp3d.usage = Viewport.USAGE_3D
	vp3d.gui_disable_input = true
	vp3d.shadow_atlas_size = 0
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
	var alvo := real * float(perfil.escala)
	var lim := 4096.0 if perfil.nome == "pc_max" else 3840.0
	if alvo.x > lim:
		alvo *= lim / alvo.x
	vp3d.size = Vector2(round(alvo.x), round(alvo.y))
	vp3d.get_texture().flags = Texture.FLAG_FILTER
	if tela3d.material:
		tela3d.material.set_shader_param("passo", Vector2(0.25, 0.25) / real)


func _camada(pai: Node, metodo: String) -> Node2D:
	var n := Node2D.new()
	pai.add_child(n)
	n.connect("draw", self, metodo, [n])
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
#  CONFIGURACAO E RECORDES
# =============================================================================

func _carregar_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(arq_cfg) == OK:
		for k in cfg.keys():
			cfg[k] = c.get_value("config", k, cfg[k])
		var p = c.get_value("botoes", "pulo", [])
		if p is Array:
			cods_pulo = p
		cod_esq = str(c.get_value("botoes", "esquerda", ""))
		cod_dir = str(c.get_value("botoes", "direita", ""))
		cod_ficha = str(c.get_value("botoes", "ficha", ""))
		cod_servico = str(c.get_value("botoes", "servico", ""))
		var r = c.get_value("recordes", "tempos", {})
		if r is Dictionary:
			recordes = r
	if not cfg.modo in ["livre", "ficha"]:
		cfg.modo = "livre"
	if not int(cfg.distancia) in OPCOES_DIST:
		cfg.distancia = 60
	cfg.desvios = bool(cfg.desvios)
	cfg.auto_leve = bool(cfg.auto_leve)
	if not str(cfg.pulo) in ["botao", "tapete"]:
		cfg.pulo = "botao"
	if not str(cfg.qualidade) in QUALIDADES:
		cfg.qualidade = "auto"
	cfg.dificuldade = int(clamp(int(cfg.dificuldade), 0, 2))
	cfg.fichas_partida = int(clamp(int(cfg.fichas_partida), 1, 5))
	cfg.creditos = int(clamp(int(cfg.creditos), 0, 999))
	cfg.vol_musica = int(clamp(int(cfg.vol_musica), 0, 10))
	cfg.vol_efeitos = int(clamp(int(cfg.vol_efeitos), 0, 10))


func _salvar_cfg() -> void:
	var c := ConfigFile.new()
	for k in cfg.keys():
		c.set_value("config", k, cfg[k])
	c.set_value("botoes", "pulo", cods_pulo)
	c.set_value("botoes", "esquerda", cod_esq)
	c.set_value("botoes", "direita", cod_dir)
	c.set_value("botoes", "ficha", cod_ficha)
	c.set_value("botoes", "servico", cod_servico)
	c.set_value("recordes", "tempos", recordes)
	c.save(arq_cfg)


func lista_recordes() -> Array:
	var k := str(int(cfg.distancia))
	return recordes[k] if recordes.has(k) else []


func melhor_tempo() -> float:
	var l := lista_recordes()
	return float(l[0].tempo) if not l.empty() else 0.0


func _registrar_recorde() -> void:
	pos_recorde = -1
	novo_recorde = false
	var l := lista_recordes()
	for k in l.size():
		if tempo_final < float(l[k].tempo):
			pos_recorde = k
			break
	if pos_recorde < 0 and l.size() < 5:
		pos_recorde = l.size()
	if pos_recorde < 0:
		return
	var d := OS.get_date()
	l.insert(pos_recorde, {"tempo": stepify(tempo_final, 0.01), "data": "%02d/%02d" % [d.day, d.month]})
	while l.size() > 5:
		l.pop_back()
	recordes[str(int(cfg.distancia))] = l
	novo_recorde = pos_recorde == 0
	_salvar_cfg()


# =============================================================================
#  ENTRADA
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


func _e_pulo(cod: String) -> bool:
	if not cods_pulo.empty():
		return cod in cods_pulo
	if cod.begins_with("j") or cod.begins_with("a"):
		return true
	for k in TECLAS_PULO:
		if cod == "k%d" % k:
			return true
	return false


## -1 esquerda, +1 direita, 0 nao e de lado
func _lado(cod: String) -> int:
	if not cfg.desvios:
		return 0
	if cod_esq != "" and cod == cod_esq:
		return -1
	if cod_dir != "" and cod == cod_dir:
		return 1
	if cod_esq == "":
		if cod in JOY_ESQ:
			return -1
		for k in TECLAS_ESQ:
			if cod == "k%d" % k:
				return -1
	if cod_dir == "":
		if cod in JOY_DIR:
			return 1
		for k in TECLAS_DIR:
			if cod == "k%d" % k:
				return 1
	return 0


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.pressed and ev.button_index == BUTTON_LEFT and not menu_aberto and estado != APRENDER:
			_apertou()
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
	if cod_servico != "" and cod == cod_servico:
		_abrir_menu()
		return
	if not cods_pulo.empty() and cod in cods_pulo:
		_apertou()
		return
	var lado := _lado(cod)
	if lado != 0:
		_lateral(lado)
		return
	if _tecla(ev, [KEY_F]):
		_ficha()
	elif _tecla(ev, [KEY_9, KEY_F1, KEY_M, KEY_MENU]):
		_abrir_menu()
	elif _tecla(ev, [KEY_ESCAPE, KEY_BACK]):
		if estado != VITRINE:
			_mudar(VITRINE)
	elif _e_pulo(cod):
		_apertou()


func _apertou() -> void:
	match estado:
		VITRINE:
			if _pode_jogar():
				_iniciar_partida()
			else:
				_t_sem_ficha = t
				_tocar("sem_ficha")
		CONTAGEM:
			corr[3].agacha = t
		CORRIDA:
			_t_ultimo_aperto = t
			_pular(3, true)
		FIM:
			if t_estado > 3.0:
				if _pode_jogar():
					_iniciar_partida()
				else:
					_mudar(VITRINE)


func _lateral(lado: int) -> void:
	if estado == CORRIDA:
		_t_ultimo_aperto = t
		_trocar_faixa(3, lado)
	elif estado == FIM and t_estado > 3.0:
		_apertou()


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
	_cam_corte = e != CORRIDA
	match e:
		VITRINE:
			_demo = true
			_novos_corredores(true)
			cena_vit = 0
			t_cena = 0.0
			plano_vit = 0
			_musica_tom = 1.0
		CONTAGEM:
			_demo = false
			_novos_corredores(false)
			avisos = []
			confete = []
			novo_recorde = false
			pos_recorde = -1
			_tocar("conta")
		CORRIDA:
			t_corrida = 0.0
			_t_ultimo_aperto = t
			_tocar("apito")
			for k in 3:
				corr[k].prox = t + rand_range(0.05, 0.35)
		FIM:
			_musica_tom = 1.0
			_subir_no_podio()
		_:
			pass


func _x_faixa(f: int) -> float:
	return (f - (FAIXAS - 1) * 0.5) * LARG_FAIXA


func _novos_corredores(demo: bool) -> void:
	dist = float(cfg.distancia) if not demo else 40.0
	corr = []
	var faixas_ini := [0, 1, 3, FAIXA_JOGADOR]
	for k in 4:
		var mod = k if (k < 3 or not demo) else 4
		var c: Dictionary = CORREDORES[mod].duplicate()
		c["boneco"] = mod
		c["faixa"] = faixas_ini[k]
		c["x"] = _x_faixa(faixas_ini[k])
		c["d"] = 0.0
		c["y"] = 0.0
		c["fase"] = "chao"      # chao, ar, caido, lama, chegou
		c["tf"] = 1.0
		c["d0"] = 0.0
		c["salto"] = PULO_BOM
		c["alto"] = PULO_ALTO
		c["perfeito"] = false
		c["perfeito_robo"] = false
		c["afobado"] = 0
		c["guardado"] = false   # apertou um pouquinho antes de cair
		c["t_chegou"] = 0.0
		c["lugar"] = 0
		c["bot"] = demo or k < 3
		c["prox"] = t + rand_range(0.3, 0.8)
		c["agacha"] = -9.0
		c["t_pouso"] = -9.0
		c["t_pulo"] = -9.0
		c["t_lado"] = -9.0
		c["lado"] = 0
		c["motivo"] = ""
		c["sujo"] = 0.0
		c["obst_visto"] = -1
		c["forcar"] = false
		c["perfeitos"] = 0
		c["tropecos"] = 0
		c["fenos"] = 0
		c["lamas"] = 0
		c["pulos"] = 0
		corr.append(c)
	for b in bonecos:
		b.raiz.visible = false
	for c in corr:
		var b: Dictionary = bonecos[c.boneco]
		b.raiz.visible = true
		b.raiz.rotation = Vector3.ZERO
		b.etiqueta.visible = c.bot
	chegaram = []
	posicao = 4
	_pos_ant = 4
	part = []
	fx = []
	milhos = 0
	podio.visible = false
	_posicionar_chegada()
	_gerar_obstaculos(demo)


func _process(delta: float) -> void:
	t += delta
	t_estado += delta
	_sintetizar_aos_poucos()
	if not has_meta("medido"):
		_medir_auto(delta)
	match estado:
		VITRINE:
			_proc_vitrine(delta)
		CONTAGEM:
			var antes := int(ceil(CONTA - (t_estado - delta)))
			var agora := int(ceil(CONTA - t_estado))
			if agora != antes and agora > 0:
				_tocar("conta")
			if t_estado >= CONTA:
				_mudar(CORRIDA)
		CORRIDA:
			t_corrida += delta
			_proc_corrida(delta)
			if t - _t_ultimo_aperto > INATIVO_DESISTE:
				_mudar(VITRINE)
		CHEGADA:
			_proc_corrida(delta)
			var todos := chegaram.size() >= 4
			if t_estado > 4.5 or (todos and t_estado > 2.5):
				_mudar(FIM)
		FIM:
			if t_estado > TEMPO_FIM:
				_mudar(VITRINE)
		APRENDER:
			_proc_aprender(delta)
	_atualizar_fx(delta)
	tremor = max(0.0, tremor - delta * 3.0)
	_atualizar_bonecos(delta)
	_atualizar_obstaculos(delta)
	_atualizar_cenario(delta)
	_atualizar_camera(delta)
	_atualizar_musica(delta)
	c_efeitos.update()
	c_hud.update()
	c_tela.update()


func _proc_vitrine(delta: float) -> void:
	t_cena += delta
	if t_cena > (9.0 if cena_vit == 0 else 7.0):
		t_cena = 0.0
		cena_vit = (cena_vit + 1) % 3
	_proc_corrida(delta)
	# a demonstracao recomeca quando todos chegam
	if chegaram.size() >= 4 and t - float(corr[chegaram[3]].t_chegou) > 2.5:
		_novos_corredores(true)
		_cam_corte = true


func _proc_corrida(delta: float) -> void:
	var largou := estado != CONTAGEM and (estado != VITRINE or t_estado > 1.2)
	for k in 4:
		var c: Dictionary = corr[k]
		_mover(k, c, delta)
		if largou and c.bot and c.fase != "chegou":
			_robo(k, c)
			_robo_faixa(k, c)
	# posicao do jogador
	if not _demo and estado == CORRIDA:
		var p := 1
		for k in 3:
			var c: Dictionary = corr[k]
			if c.fase == "chegou" or float(c.d) > float(corr[3].d):
				p += 1
		posicao = p
		if posicao < _pos_ant and t_corrida > 2.0:
			_avisar("%dº LUGAR!" % posicao if posicao > 1 else "NA FRENTE!", C_VERDE if posicao == 1 else C_AMARELO, 1.1)
			_tocar("passou", 1.0 + (4 - posicao) * 0.08)
		_pos_ant = posicao


func _mover(k: int, c: Dictionary, delta: float) -> void:
	c.tf += delta
	match c.fase:
		"ar":
			var x: float = min(1.0, c.tf / PULO_DUR)
			c.d = float(c.d0) + float(c.salto) * x
			c.y = float(c.alto) * sin(PI * x)
			if c.tf >= PULO_DUR:
				_pousou(k, c)
		"caido":
			if c.tf >= CAIDO_DUR:
				c.fase = "chao"
				c.tf = 0.3
				c.afobado = 0
		"lama":
			if c.tf >= LAMA_DUR:
				c.fase = "chao"
				c.tf = 0.3
				c.afobado = 0
		"chegou":
			# desliza um pouquinho depois da linha
			c.d = float(c.d) + max(0.0, 1.2 - c.tf * 2.0) * delta
			c.y = 0.0
		_:
			c.y = 0.0
	if c.fase != "caido" and c.fase != "lama":
		c.x = move_toward(float(c.x), _x_faixa(int(c.faixa)), VEL_LATERAL * delta)
	c.sujo = max(0.0, float(c.sujo) - delta * 0.12)
	if c.fase != "chegou":
		_colisoes(k, c)
		if float(c.d) >= dist:
			_chegou(k, c)


func _colisoes(k: int, c: Dictionary) -> void:
	for o in obst:
		var dx: float = abs(float(c.x) - _x_faixa(int(o.faixa)))
		if o.tipo == "feno":
			if c.fase == "caido" or dx > 0.78:
				continue
			if float(c.d) + 0.28 > float(o.d) - FENO_MEIO and float(c.d) - 0.28 < float(o.d) + FENO_MEIO:
				_bateu(k, c, o)
				return
		elif o.tipo == "milho":
			if k == 3 and not _demo and not o.pego and dx < 0.62 and abs(float(c.d) - float(o.d)) < 0.5:
				_pegou_milho(o)


## PULO DE VERDADE: o Arduino le um tapete de contato e manda um aperto
## cada vez que a crianca sai do chao
func tapete() -> bool:
	return cfg.pulo == "tapete"


func _pular(k: int, do_jogador: bool) -> void:
	var c: Dictionary = corr[k]
	var real := do_jogador and tapete()
	match c.fase:
		"chao":
			var janela: float = JANELA[int(cfg.dificuldade)]
			if real:
				janela = JANELA_TAPETE      # pulou de novo logo depois de cair: perfeito
			var perf = c.tf <= janela and c.t_pouso > 0.0
			if c.bot:
				perf = c.perfeito_robo
			_saltar(k, c, perf)
		"ar":
			if real or PULO_DUR - c.tf <= ANTES_DO_CHAO:
				# no tapete a crianca pode pular mais rapido que o boneco:
				# guarda o pulo para quando ele cair (e nunca tropeca)
				c.guardado = true
			else:
				c.afobado = int(c.afobado) + 1
				if do_jogador and int(c.afobado) == TROPECA[int(cfg.dificuldade)] - 1:
					_popup_corredor(k, "CALMA!", C_LARANJA)


func _saltar(k: int, c: Dictionary, perf: bool) -> void:
	c.fase = "ar"
	c.tf = 0.0
	c.d0 = c.d
	c.perfeito = perf
	c.salto = PULO_PERFEITO if perf else PULO_BOM
	c.alto = PULO_ALTO_PERF if perf else PULO_ALTO
	c.afobado = 0
	c.guardado = false
	c.t_pulo = t
	c.pulos = int(c.pulos) + 1
	var eu: bool = not c.bot
	var vol := 0.0 if eu else -12.0
	_tocar("pulo", (1.15 if perf else 1.0) * rand_range(0.96, 1.04), vol)
	if perf:
		c.perfeitos = int(c.perfeitos) + 1
		if eu:
			_popup_corredor(k, "PERFEITO!", C_AMARELO)
			_tocar("perfeito", 1.0, -2.0)
			var p := _tela(Vector3(float(c.x), 0.6, -float(c.d)))
			for i in 12:
				var a = rand_range(PI * 0.9, PI * 2.1)
				_particula(p, Vector2(cos(a), sin(a)) * rand_range(220, 520), rand_range(0.4, 0.7),
					rand_range(9, 16), C_AMARELO, 600.0, "estrela")


func _pousou(k: int, c: Dictionary) -> void:
	c.d = float(c.d0) + float(c.salto)
	c.y = 0.0
	c.fase = "chao"
	c.tf = 0.0
	c.t_pouso = t
	var eu: bool = not c.bot
	var b: Dictionary = bonecos[c.boneco]
	b.poeira.restart()
	if int(c.afobado) >= TROPECA[int(cfg.dificuldade)]:
		_cair(k, c, "tropeco")
		return
	for o in obst:
		if o.tipo == "lama" and abs(float(c.x) - _x_faixa(int(o.faixa))) < 0.62 and abs(float(c.d) - float(o.d)) < LAMA_MEIO:
			c.fase = "lama"
			c.tf = 0.0
			c.sujo = 1.0
			c.lamas = int(c.lamas) + 1
			c.guardado = false
			respingo.translation = Vector3(float(c.x), 0.05, -float(c.d))
			respingo.restart()
			_tocar("lama", rand_range(0.9, 1.1), 0.0 if eu else -12.0)
			if eu:
				_popup_corredor(k, "ATOLOU!", C_LARANJA)
				tremor = 0.3
			return
	_tocar("pouso", rand_range(0.9, 1.1), -4.0 if eu else -16.0)
	if c.guardado:
		_saltar(k, c, true)


func _cair(k: int, c: Dictionary, motivo: String) -> void:
	c.fase = "caido"
	c.tf = 0.0
	c.y = 0.0
	c.motivo = motivo
	c.tropecos = int(c.tropecos) + 1
	c.guardado = false
	var eu: bool = not c.bot
	if eu:
		_popup_corredor(k, "TROPEÇOU!" if motivo == "tropeco" else "BATEU NO FENO!", C_VERMELHO)
		tremor = 0.6
	_tocar("tropeco", 1.0, 0.0 if eu else -10.0)


func _bateu(k: int, c: Dictionary, o: Dictionary) -> void:
	c.d = float(o.d) - FENO_MEIO - 0.62     # quica para tras: da tempo de desviar
	c.fenos = int(c.fenos) + 1
	c.obst_visto = -1
	c.forcar = true
	o.t_bate = t
	_tocar("feno", rand_range(0.9, 1.1), 0.0 if not c.bot else -10.0)
	brilho.translation = Vector3(_x_faixa(int(o.faixa)), 0.6, -float(o.d) + FENO_MEIO)
	brilho.restart()
	_cair(k, c, "feno")


func _pegou_milho(o: Dictionary) -> void:
	o.pego = true
	o.t_pego = t
	milhos += 1
	_tocar("milho", 1.0 + 0.06 * (milhos % 6))
	var p := _tela(Vector3(_x_faixa(int(o.faixa)), 0.6, -float(o.d)))
	for i in 6:
		var a = rand_range(0, TAU)
		_particula(p, Vector2(cos(a), sin(a)) * rand_range(120, 300), rand_range(0.3, 0.5), rand_range(7, 12), C_AMARELO, 200.0, "estrela")


func _trocar_faixa(k: int, lado: int) -> void:
	var c: Dictionary = corr[k]
	if c.fase in ["caido", "lama", "chegou"]:
		return
	var nf := int(clamp(int(c.faixa) + lado, 0, FAIXAS - 1))
	c.t_lado = t
	c.lado = lado
	if nf == int(c.faixa):
		if k == 3:
			_tocar("menu", 0.6, -6.0)
		return
	c.faixa = nf
	if k == 3:
		_tocar("troca", 1.0 + lado * 0.05)


func _chegou(k: int, c: Dictionary) -> void:
	c.fase = "chegou"
	c.tf = 0.0
	c.y = 0.0
	c.d = max(float(c.d), dist)
	chegaram.append(k)
	c.lugar = chegaram.size()
	c.t_chegou = t
	if _demo:
		return
	if k == 3:
		tempo_final = t_corrida
		posicao = int(c.lugar)
		_registrar_recorde()
		var txts := ["1º LUGAR!", "2º LUGAR!", "3º LUGAR!", "CHEGOU!"]
		_avisar(txts[posicao - 1], [C_AMARELO, C_BRANCO, C_LARANJA, C_AZUL][posicao - 1], 2.2, "%.1f s" % tempo_final)
		_tocar("chegada")
		_soltar_confete(150 if posicao == 1 else 70)
		_mudar(CHEGADA)
	else:
		_tocar("pouso", 1.4, -10.0)


## os amigos do computador: cada um com o seu ritmo, perto do jogador
func _robo(k: int, c: Dictionary) -> void:
	if c.fase == "chao" and t >= float(c.prox) and c.tf > 0.02:
		var dif := int(cfg.dificuldade)
		var p_perf: float = [0.15, 0.4, 0.65][dif]
		var espera: Vector2 = [Vector2(0.25, 0.45), Vector2(0.14, 0.3), Vector2(0.05, 0.18)][dif]
		c.perfeito_robo = randf() < p_perf
		_pular(k, false)
		if randf() < [0.0, 0.03, 0.04][dif]:
			c.afobado = 9    # tropeca de vez em quando
		var e := rand_range(espera.x, espera.y) / float(c.ritmo)
		if not _demo and estado == CORRIDA:
			var gap := float(c.d) - float(corr[3].d)
			if gap > 3.0:
				e += 0.06 * min(gap - 3.0, 4.0)
			elif gap < -3.0:
				e = max(0.02, e - 0.05 * min(-gap - 3.0, 4.0))
		if estado == CHEGADA:
			e *= 0.5
		c.prox = t + PULO_DUR + e
	elif c.fase == "chao" and t >= float(c.prox) + 1.0:
		c.prox = t


## os amigos tambem desviam (nem sempre: as vezes batem no feno)
func _robo_faixa(k: int, c: Dictionary) -> void:
	if not cfg.desvios or c.fase in ["caido", "lama", "chegou"]:
		return
	var i := _perigo(int(c.faixa), float(c.d), 2.8)
	if i < 0 or int(c.obst_visto) == i:
		return
	c.obst_visto = i
	var falha: float = [0.3, 0.16, 0.06][int(cfg.dificuldade)]
	if _demo:
		falha = 0.12
	if obst[i].tipo == "lama":
		falha += 0.25
	if not c.forcar and randf() < falha:
		return
	c.forcar = false
	var opcoes := []
	var todas := []
	for f in [int(c.faixa) - 1, int(c.faixa) + 1]:
		if f >= 0 and f < FAIXAS:
			todas.append(f)
			if _perigo(f, float(c.d) - 0.6, 3.4) < 0:
				opcoes.append(f)
	if opcoes.empty():
		opcoes = todas
	_trocar_faixa(k, int(opcoes[randi() % opcoes.size()]) - int(c.faixa))


## o primeiro feno ou lama na faixa f entre d e d + alcance (-1: nenhum)
func _perigo(f: int, d: float, alcance: float) -> int:
	for i in obst.size():
		var o: Dictionary = obst[i]
		if o.tipo == "milho" or int(o.faixa) != f:
			continue
		var dd := float(o.d) - d
		if dd > -0.7 and dd < alcance:
			return i
	return -1


## fenos, lamas e milhos espalhados pela pista (sempre sobra faixa livre)
func _gerar_obstaculos(demo: bool) -> void:
	for n in no_obst.get_children():
		n.free()
	obst = []
	milhos_total = 0
	if not cfg.desvios:
		return
	var dif := int(cfg.dificuldade) if not demo else 1
	var passo: Vector2 = [Vector2(7.5, 10.0), Vector2(5.5, 8.0), Vector2(4.5, 6.5)][dif]
	var d := 7.0
	while d < dist - 5.0:
		var fs := range(FAIXAS)
		fs.shuffle()
		var usadas := []
		if randf() < 0.62:
			var n := 1
			if dif == 1 and randf() < 0.45:
				n = 2
			elif dif == 2:
				n = 2 if randf() < 0.8 else 3
			for j in n:
				_novo_obst("feno", d, fs[j])
				usadas.append(fs[j])
		else:
			var n := 1 if randf() < 0.6 else 2
			for j in n:
				_novo_obst("lama", d, fs[j])
				usadas.append(fs[j])
		# uma fileira de milhos numa faixa livre mostra o caminho
		if randf() < 0.8:
			var livres := []
			for f in FAIXAS:
				if not f in usadas:
					livres.append(f)
			var fm: int = livres[randi() % livres.size()]
			for j in 3:
				_novo_obst("milho", d - 2.6 + j * 0.85, fm)
		d += rand_range(passo.x, passo.y)


func _novo_obst(tipo: String, d: float, f: int) -> void:
	var mi := MeshInstance.new()
	mi.mesh = _malhas[tipo]
	mi.material_override = _malhas.mat_lama if tipo == "lama" else mat_boneco
	no_obst.add_child(mi)
	mi.translation = Vector3(_x_faixa(f), 0.0, -d)
	if tipo == "feno":
		mi.rotation.y = rand_range(-0.08, 0.08)
	elif tipo == "lama":
		mi.rotation.y = rand_range(0, TAU)
		mi.translation.y = 0.012
	else:
		milhos_total += 1
	obst.append({"tipo": tipo, "d": d, "faixa": f, "no": mi, "pego": false, "t_pego": -9.0, "t_bate": -9.0,
		"fase": rand_range(0, TAU), "rot": mi.rotation.y})


func _atualizar_obstaculos(delta: float) -> void:
	var perto := float(corr[3].d) if not corr.empty() else 0.0
	for o in obst:
		var mi: MeshInstance = o.no
		if estado == CORRIDA:
			mi.visible = float(o.d) > perto - 1.2 and not (o.pego and t - float(o.t_pego) > 0.35)
		else:
			mi.visible = not o.pego
		if abs(float(o.d) - perto) > 45.0:
			continue
		if o.tipo == "milho":
			if o.pego:
				var k: float = (t - float(o.t_pego)) / 0.35
				mi.visible = k < 1.0
				mi.translation.y = 0.55 + k * 0.9
				mi.scale = Vector3.ONE * max(0.01, 1.0 - k)
			else:
				mi.translation.y = 0.5 + sin(t * 3.0 + float(o.fase)) * 0.07
			mi.rotation.y = t * 2.4 + float(o.fase)
		elif o.tipo == "feno":
			var kb: float = (t - float(o.t_bate)) / 0.45
			if kb < 1.0:
				mi.rotation.y = float(o.rot) + sin(kb * 30.0) * 0.12 * (1.0 - kb)
			else:
				mi.rotation.y = float(o.rot)

# =============================================================================
#  EFEITOS 2D (por cima do 3D)
# =============================================================================

func _particula(pos: Vector2, vel: Vector2, dur: float, tam: float, cor: Color, g: float, forma: String) -> void:
	if part.size() > 200:
		part.pop_front()
	part.append({"pos": pos, "vel": vel, "vida": 0.0, "dur": dur, "tam": tam, "cor": cor, "g": g, "forma": forma,
		"rot": rand_range(0, TAU), "vr": rand_range(-8, 8)})


func _popup_corredor(k: int, txt: String, cor: Color) -> void:
	var outros := []
	for f in fx:
		if int(f.k) != k:
			outros.append(f)
	fx = outros
	fx.append({"k": k, "t0": t, "dur": 0.9, "txt": txt, "cor": cor})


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
	if estado in [CONTAGEM, CORRIDA, CHEGADA]:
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
		# a qualidade muda as malhas e a tela 3D: monta o jogo de novo
		get_tree().reload_current_scene()
		return
	if estado == VITRINE:
		_mudar(VITRINE)     # distancia ou desvios podem ter mudado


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
				cods_pulo = []
				cod_esq = ""
				cod_dir = ""
				cod_ficha = ""
				cod_servico = ""
				_salvar_cfg()
				_menu_aviso("BOTÕES DE FÁBRICA DE VOLTA")
			"zerar":
				if menu_confirma == "zerar":
					recordes = {}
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
		"distancia":
			var k := OPCOES_DIST.find(int(cfg.distancia))
			cfg.distancia = OPCOES_DIST[int(clamp(k + d, 0, OPCOES_DIST.size() - 1))]
		"dificuldade":
			cfg.dificuldade = int(clamp(int(cfg.dificuldade) + d, 0, 2))
		"desvios":
			cfg.desvios = not cfg.desvios
		"pulo":
			cfg.pulo = "tapete" if cfg.pulo == "botao" else "botao"
		"qualidade":
			var kq := QUALIDADES.find(str(cfg.qualidade))
			cfg.qualidade = QUALIDADES[(kq + d + QUALIDADES.size()) % QUALIDADES.size()]
			cfg.auto_leve = false        # voltando para AUTOMATICA, mede de novo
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
		"distancia":
			return "%d m" % int(cfg.distancia)
		"dificuldade":
			return NOMES_DIF[int(cfg.dificuldade)]
		"desvios":
			return "LIGADOS" if cfg.desvios else "DESLIGADOS"
		"pulo":
			return "PULO DE VERDADE (TAPETE)" if tapete() else "APERTA O BOTÃO"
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
			return "APRENDIDOS" if not cods_pulo.empty() else "DE FÁBRICA"
		"zerar":
			return "OK DE NOVO PARA ZERAR" if menu_confirma == "zerar" else ""
	return ""


# =============================================================================
#  APRENDER BOTOES
# =============================================================================

func _comecar_aprender() -> void:
	apr_passo = 0
	apr_pulo = []
	apr_esq = ""
	apr_dir = ""
	apr_ficha = ""
	apr_servico = ""
	apr_t = 0.0
	apr_msg = ""
	_apr_fim = -1.0
	_mudar(APRENDER)


func _proc_aprender(delta: float) -> void:
	apr_t += delta
	if _apr_fim >= 0.0:
		if t - _apr_fim > 1.6:
			_mudar(VITRINE)
			menu_aberto = true
		return
	_proc_corrida(delta)
	if apr_passo >= 1 and apr_t > ESPERA_APRENDER:
		_apr_proximo()


func _aprender_cod(cod: String, ev: InputEvent) -> void:
	if _apr_fim >= 0.0:
		return
	if _tecla(ev, [KEY_ESCAPE, KEY_BACK]):
		_mudar(VITRINE)
		menu_aberto = true
		return
	if cod in apr_pulo or cod == apr_esq or cod == apr_dir or cod == apr_ficha:
		apr_msg = "ESSE BOTÃO JÁ FOI USADO"
		_t_apr_msg = t
		_tocar("sem_ficha")
		return
	match apr_passo:
		0, 1:
			apr_pulo.append(cod)
			_tocar("pulo")
		2:
			apr_esq = cod
			_tocar("troca", 0.95)
		3:
			apr_dir = cod
			_tocar("troca", 1.05)
		4:
			apr_ficha = cod
			_tocar("ficha")
		_:
			apr_servico = cod
			_tocar("menu")
	_apr_proximo()


func _apr_proximo() -> void:
	apr_passo += 1
	apr_t = 0.0
	if apr_passo == 3 and apr_esq == "":
		apr_passo = 4       # sem esquerda, sem direita
	if apr_passo > 5:
		cods_pulo = apr_pulo.duplicate()
		cod_esq = apr_esq
		cod_dir = apr_dir
		cod_ficha = apr_ficha
		cod_servico = apr_servico
		_salvar_cfg()
		_apr_fim = t
		_tocar("recorde")

# =============================================================================
#  3D: FERRAMENTAS PARA MONTAR MALHAS (tudo gerado aqui, sem modelos)
# =============================================================================

var _mv := PoolVector3Array()
var _mn := PoolVector3Array()
var _mc := PoolColorArray()
var _muv := PoolVector2Array()
var _mix := PoolIntArray()


func _mb_ini() -> void:
	_mv = PoolVector3Array()
	_mn = PoolVector3Array()
	_mc = PoolColorArray()
	_muv = PoolVector2Array()
	_mix = PoolIntArray()


## junta uma forma na malha em construcao: posicao/rotacao/escala, cor e
## o pedaco do atlas (textura) que ela usa
func _mb_add(arr: Array, xf: Transform, cor: Color, reg = null) -> void:
	var r: Rect2 = _regioes.liso if reg == null else reg
	var cru := r == Rect2(0, 0, 1, 1)     # textura que se repete (chao)
	var base := _mv.size()
	var nb := xf.basis.inverse().transposed()
	var vs: PoolVector3Array = arr[0]
	var ns: PoolVector3Array = arr[1]
	var uvs: PoolVector2Array = arr[2]
	var ids: PoolIntArray = arr[3]
	for i in vs.size():
		_mv.append(xf.xform(vs[i]))
		_mn.append((nb.xform(ns[i])).normalized())
		_mc.append(cor)
		var u: Vector2 = uvs[i] if i < uvs.size() else Vector2.ZERO
		if cru:
			_muv.append(u)
		else:
			_muv.append(r.position + Vector2(clamp(u.x, 0.0, 1.0), clamp(u.y, 0.0, 1.0)) * r.size)
	var espelho := xf.basis.determinant() < 0.0
	var k := 0
	while k + 2 < ids.size():
		_mix.append(base + ids[k])
		if espelho:
			_mix.append(base + ids[k + 2])
			_mix.append(base + ids[k + 1])
		else:
			_mix.append(base + ids[k + 1])
			_mix.append(base + ids[k + 2])
		k += 3


## fecha a malha com indices (cada ponto guardado uma vez so: a placa da
## TV Box calcula menos). As formas redondas ficam lisas (normal suave) e as
## caixas e quinas continuam retas (os pontos de cada face sao separados).
## Os triangulos sao virados para fora pela normal. contorno: guarda a
## normal no TANGENT para o contorno de desenho animado crescer por ela
func _mb_fim(contorno: bool = false) -> ArrayMesh:
	var k := 0
	while k + 2 < _mix.size():
		var i0 := _mix[k]
		var i1 := _mix[k + 1]
		var i2 := _mix[k + 2]
		var p0 := _mv[i0]
		var fn := (_mv[i2] - p0).cross(_mv[i1] - p0)
		if fn.dot(_mn[i0] + _mn[i1] + _mn[i2]) < 0.0:
			_mix[k + 1] = i2
			_mix[k + 2] = i1
		k += 3
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _mv
	a[Mesh.ARRAY_NORMAL] = _mn
	a[Mesh.ARRAY_COLOR] = _mc
	a[Mesh.ARRAY_TEX_UV] = _muv
	a[Mesh.ARRAY_INDEX] = _mix
	if contorno:
		var tg := PoolRealArray()
		tg.resize(_mn.size() * 4)
		for i in _mn.size():
			var q: Vector3 = _mn[i]
			tg[i * 4] = q.x
			tg[i * 4 + 1] = q.y
			tg[i * 4 + 2] = q.z
			tg[i * 4 + 3] = 1.0
		a[Mesh.ARRAY_TANGENT] = tg
	var m := ArrayMesh.new()
	if _mv.size() > 0 and _mix.size() > 2:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mb_ini()
	return m


func _xf(pos: Vector3, rot: Vector3 = Vector3.ZERO, esc: Vector3 = Vector3.ONE) -> Transform:
	var b := Basis(rot).scaled(esc)
	return Transform(b, pos)


## superficie de revolucao em volta do eixo Y. perfil: Vector2(raio, altura)
## de baixo para cima; ponto repetido = quina (normal dura)
## numero de lados/aneis conforme o detalhe da qualidade
func _q(n: int, minimo: int = 3) -> int:
	return int(max(minimo, round(n * det)))


## lados das formas redondas do cenario: conforme o detalhe da qualidade
## (as formas sao lisas: com a luz suave, poucos lados ja ficam redondos)
func _qf(n: int, minimo: int = 4) -> int:
	return int(max(minimo, round(n * det)))


## giro: gira os lados (PI / lados = uma face reta virada para a frente)
## exato: usa o numero de lados pedido (formas desenhadas lado a lado)
func _torno(perfil: Array, lados: int, giro: float = 0.0, exato: bool = false, setores: Array = []) -> Array:
	if not exato:
		lados = _qf(lados, 5)
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var uv := PoolVector2Array()
	var idx := PoolIntArray()
	var np := perfil.size()
	var nperf := []
	for i in np:
		var a: Vector2 = perfil[max(i - 1, 0)]
		var b: Vector2 = perfil[min(i + 1, np - 1)]
		if i > 0 and perfil[i - 1] == perfil[i]:
			a = perfil[i]
		elif i < np - 1 and perfil[i + 1] == perfil[i]:
			b = perfil[i]
		var tg: Vector2 = (b - a).normalized()
		nperf.append(Vector2(tg.y, -tg.x))
	for j in lados + 1:
		var ang = TAU * j / lados + giro
		var ca = cos(ang)
		var sa = sin(ang)
		for i in np:
			var p: Vector2 = perfil[i]
			v.append(Vector3(p.x * sa, p.y, p.x * ca))
			var nn: Vector2 = nperf[i]
			n.append(Vector3(nn.x * sa, nn.y, nn.x * ca).normalized())
			uv.append(Vector2(float(j) / lados, 1.0 - float(i) / (np - 1)))
	for j in lados:
		if not setores.empty() and not j in setores:
			continue                        # so alguns lados (cabelo atras)
		for i in np - 1:
			var p0: Vector2 = perfil[i]
			var p1: Vector2 = perfil[i + 1]
			if p0 == p1:
				continue                    # quina dura: faixa sem area
			var a = j * np + i
			var b = (j + 1) * np + i
			if p0.x != 0.0:
				idx.append(a)
				idx.append(a + 1)
				idx.append(b)
			if p1.x != 0.0:
				idx.append(a + 1)
				idx.append(b + 1)
				idx.append(b)
	return [v, n, uv, idx]


func _esfera(r: float, aneis: int = 10, lados: int = 16) -> Array:
	aneis = _qf(aneis, 2)
	var p := []
	for i in aneis + 1:
		var a = -PI / 2 + PI * i / aneis
		p.append(Vector2(cos(a) * r, sin(a) * r))
	p[0].x = 0.0
	p[aneis].x = 0.0
	return _torno(p, lados)


## cilindro (ou cone) centrado na origem
func _cilindro(r0: float, r1: float, h: float, lados: int = 14, tampas: bool = true) -> Array:
	var y0 := -h * 0.5
	var y1 := h * 0.5
	if tampas:
		var p := [Vector2(0, y0), Vector2(r0, y0), Vector2(r0, y0), Vector2(r1, y1), Vector2(r1, y1), Vector2(0, y1)]
		if r1 <= 0.0:
			p = [Vector2(0, y0), Vector2(r0, y0), Vector2(r0, y0), Vector2(0, y1)]
		elif r0 <= 0.0:
			p = [Vector2(0, y0), Vector2(r1, y1), Vector2(r1, y1), Vector2(0, y1)]
		return _torno(p, lados)
	return _torno([Vector2(r0, y0), Vector2(r1, y1)], lados)


func _toro(raio: float, grossura: float, lados: int = 18, aneis: int = 8) -> Array:
	aneis = _qf(aneis, 4)
	var p := []
	for i in aneis + 1:
		var a = -PI / 2 + TAU * i / aneis
		p.append(Vector2(raio + cos(a) * grossura, sin(a) * grossura))
	return _torno(p, lados)


func _caixa(tam: Vector3) -> Array:
	var cm := CubeMesh.new()
	cm.size = tam
	var a := cm.get_mesh_arrays()
	return [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_INDEX]]


func _prisma(tam: Vector3) -> Array:
	var pm := PrismMesh.new()
	pm.size = tam
	var a := pm.get_mesh_arrays()
	return [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_INDEX]]


## tubo que segue uma linha de pontos (sobrancelha, boca, corda, tranca...)
func _tubo(pts: Array, raios, lados: int = 8) -> Array:
	lados = _qf(lados, 4)
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var uv := PoolVector2Array()
	var idx := PoolIntArray()
	var np := pts.size()
	var cima := Vector3.UP
	for i in np:
		var a: Vector3 = pts[max(i - 1, 0)]
		var b: Vector3 = pts[min(i + 1, np - 1)]
		var tg := (b - a).normalized()
		if abs(tg.dot(cima)) > 0.95:
			cima = Vector3.FORWARD
		var lado1 := tg.cross(cima).normalized()
		var lado2 := lado1.cross(tg).normalized()
		var r: float = raios[i] if typeof(raios) == TYPE_ARRAY else float(raios)
		for j in lados + 1:
			var ang = TAU * j / lados
			var d: Vector3 = lado1 * cos(ang) + lado2 * sin(ang)
			v.append(pts[i] + d * r)
			n.append(d)
			uv.append(Vector2(float(j) / lados, float(i) / (np - 1)))
	for i in np - 1:
		for j in lados:
			var a = i * (lados + 1) + j
			var b = a + lados + 1
			idx.append(a)
			idx.append(b)
			idx.append(a + 1)
			idx.append(a + 1)
			idx.append(b)
			idx.append(b + 1)
	return [v, n, uv, idx]


## disco de raio 1 e espessura 1 no eixo Y (gire para onde quiser)
func _disco(lados: int, giro: float = 0.0) -> Array:
	return _torno([Vector2(0, -0.5), Vector2(1, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(1, 0.5), Vector2(0, 0.5)],
		lados, giro, true)


## chapa: poligono no plano XY com espessura em Z (boca, franja, aba)
func _chapa(pol: Array, esp: float) -> Array:
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var uv := PoolVector2Array()
	var idx := PoolIntArray()
	var pp := PoolVector2Array(pol)
	var area := 0.0
	for i in pp.size():
		var a: Vector2 = pp[i]
		var b: Vector2 = pp[(i + 1) % pp.size()]
		area += a.x * b.y - b.x * a.y
	if area < 0.0:
		pp.invert()                 # sempre anti-horario
	var tri := Geometry.triangulate_polygon(pp)
	var np := pp.size()
	for lado in [1.0, -1.0]:
		var base := v.size()
		for q in pp:
			v.append(Vector3(q.x, q.y, esp * 0.5 * lado))
			n.append(Vector3(0, 0, lado))
			uv.append(Vector2.ZERO)
		for k in tri.size():
			idx.append(base + tri[k])
	for i in np:
		var a: Vector2 = pp[i]
		var b: Vector2 = pp[(i + 1) % np]
		var d := (b - a).normalized()
		var fora := Vector3(d.y, -d.x, 0)
		var base := v.size()
		for q in [Vector3(a.x, a.y, esp * 0.5), Vector3(b.x, b.y, esp * 0.5), Vector3(b.x, b.y, -esp * 0.5), Vector3(a.x, a.y, -esp * 0.5)]:
			v.append(q)
			n.append(fora)
			uv.append(Vector2.ZERO)
		idx.append_array(PoolIntArray([base, base + 1, base + 2, base, base + 2, base + 3]))
	return [v, n, uv, idx]


## quadrado deitado no chao (y = 0), virado para cima
func _plano(larg: float, compr: float, rep: Vector2 = Vector2.ONE) -> Array:
	var v := PoolVector3Array([Vector3(-larg / 2, 0, -compr / 2), Vector3(larg / 2, 0, -compr / 2),
		Vector3(larg / 2, 0, compr / 2), Vector3(-larg / 2, 0, compr / 2)])
	var n := PoolVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var uv := PoolVector2Array([Vector2(0, 0), Vector2(rep.x, 0), Vector2(rep.x, rep.y), Vector2(0, rep.y)])
	return [v, n, uv, PoolIntArray([0, 1, 2, 0, 2, 3])]


## chao dividido em quadrados: com luz por vertice a neblina tambem e por
## vertice, e um plano enorme de 4 pontas ficaria todo da cor da neblina
func _grade(larg: float, compr: float, nx: int, nz: int, rep: Vector2 = Vector2.ONE) -> Array:
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var uv := PoolVector2Array()
	var idx := PoolIntArray()
	for j in nz + 1:
		for i in nx + 1:
			var fx = float(i) / nx
			var fz = float(j) / nz
			v.append(Vector3((fx - 0.5) * larg, 0, (fz - 0.5) * compr))
			n.append(Vector3.UP)
			uv.append(Vector2(fx * rep.x, fz * rep.y))
	for j in nz:
		for i in nx:
			var a = j * (nx + 1) + i
			var b = a + nx + 1
			idx.append_array(PoolIntArray([a, a + 1, b + 1, a, b + 1, b]))
	return [v, n, uv, idx]


## quadrado em pe (plano XY), virado para +Z
func _placa(larg: float, alt: float) -> Array:
	var v := PoolVector3Array([Vector3(-larg / 2, alt / 2, 0), Vector3(larg / 2, alt / 2, 0),
		Vector3(larg / 2, -alt / 2, 0), Vector3(-larg / 2, -alt / 2, 0)])
	var n := PoolVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var uv := PoolVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	return [v, n, uv, PoolIntArray([0, 1, 2, 0, 2, 3])]


# =============================================================================
#  3D: TEXTURAS E MATERIAIS
# =============================================================================

const SHADER_BONECO := """shader_type spatial;
render_mode specular_disabled;
uniform vec4 tom : hint_color = vec4(1.0);
uniform float sujo = 0.0;
uniform float alfa = 1.0;
varying float alt;
void vertex() { alt = VERTEX.y; }
void fragment() {
	vec3 c = COLOR.rgb * tom.rgb;
	c = mix(c, vec3(0.46, 0.28, 0.14), sujo * (1.0 - smoothstep(0.12, 0.5, alt)));
	ALBEDO = c;
	// luz de preenchimento (de frente ou de costas o boneco fica colorido)
	// e luz de borda: fofinho e destacado do fundo
	float borda = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = c * (0.16 + smoothstep(0.5, 1.0, borda) * 0.12);
	if (alfa < 0.99) {
		// some aos poucos sem ficar transparente (tela de pontinhos)
		vec2 p = floor(FRAGCOORD.xy);
		float d = mod(p.x, 2.0) * 0.5 + mod(p.y, 2.0) * 0.25 + mod(floor(p.x * 0.5) + floor(p.y * 0.5), 2.0) * 0.125;
		if (d > alfa) { discard; }
	}
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	// luz macia de desenho animado: o lado escuro nunca fica apagado
	float aceso = smoothstep(-0.15, 0.4, nl);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (0.04 + 0.3 * aceso + 0.06 * clamp(nl, 0.0, 1.0));
	// brilhinho de brinquedo de vinil
	vec3 h = normalize(LIGHT + VIEW);
	DIFFUSE_LIGHT += LIGHT_COLOR * smoothstep(0.86, 0.97, dot(NORMAL, h)) * aceso * 0.1;
}
"""

## reduz a tela 3D grande (supersample) com a media de 4 pontos por pixel
## contorno de desenho animado: a malha cresce pela normal suave (TANGENT),
## assim o contorno nao racha nas quinas das faces
const SHADER_CONTORNO := """shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float grossura = 0.013;
void vertex() { VERTEX += TANGENT * grossura; }
void fragment() { ALBEDO = vec3(0.17, 0.106, 0.18); }
"""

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

## ceu, nuvens e sol: ficam sempre no fundo (desenhados na distancia maxima);
## o alfa da cor diz a camada (1 = ceu, 0 = nuvem, na frente do ceu)
const SHADER_CEU := """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled;
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * (0.99984 + 0.00006 * COLOR.a);
}
void fragment() { ALBEDO = COLOR.rgb; }
"""

## brilho do sol: soma luz por cima do ceu
const SHADER_HALO := """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.99982;
}
void fragment() { ALBEDO = COLOR.rgb * COLOR.a; }
"""

## torcida: pula sem precisar de script (cada um no seu tempo)
const SHADER_TORCIDA := """shader_type spatial;
render_mode specular_disabled, vertex_lighting;
uniform float pulo = 0.12;
void vertex() {
	float f = WORLD_MATRIX[3].x * 1.7 + WORLD_MATRIX[3].z * 0.9;
	// o alfa da cor marca os bracos: eles abanam
	VERTEX.x += COLOR.a * sin(TIME * (6.0 + fract(f * 3.1) * 4.0) + f * 2.0) * 0.09 * clamp((VERTEX.y - 0.85) * 3.0, 0.0, 1.0);
	VERTEX.y += abs(sin(TIME * (4.0 + fract(f) * 3.0) + f)) * pulo;
}
void fragment() { ALBEDO = COLOR.rgb; }
"""


func _montar_materiais() -> void:
	# sem texturas de pontinhos: tudo e cor lisa (a cor vai em cada ponto)
	_regioes["liso"] = Rect2(0, 0, 1, 1)
	var sh := Shader.new()
	sh.code = SHADER_BONECO
	mat_boneco = ShaderMaterial.new()
	mat_boneco.shader = sh
	var sc := Shader.new()
	sc.code = SHADER_CONTORNO
	mat_contorno = ShaderMaterial.new()
	mat_contorno.shader = sc
	mat_boneco.next_pass = mat_contorno

	mat_cena = SpatialMaterial.new()
	mat_cena.vertex_color_use_as_albedo = true
	mat_cena.flags_vertex_lighting = not perfil.luz_pixel
	mat_cena.roughness = 1.0
	mat_cena.metallic_specular = 0.0

	# --- sombra redonda (e poeira): degrade macio, sem quinas ---
	var ts := Image.new()
	ts.create(64, 64, false, Image.FORMAT_RGBA8)
	ts.lock()
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			var a: float = clamp(1.0 - r, 0.0, 1.0)
			ts.set_pixel(x, y, Color(1, 1, 1, smoothstep(0.0, 1.0, a) * 1.25))
	ts.unlock()
	var tex_sombra := ImageTexture.new()
	tex_sombra.create_from_image(ts, Texture.FLAG_FILTER | Texture.FLAG_MIPMAPS)
	mat_sombra = SpatialMaterial.new()
	mat_sombra.flags_unshaded = true
	mat_sombra.flags_transparent = true
	mat_sombra.albedo_texture = tex_sombra
	mat_sombra.albedo_color = Color(0.16, 0.22, 0.12, 0.42)
	var mp := SpatialMaterial.new()
	mp.flags_unshaded = true
	mp.flags_transparent = true
	mp.vertex_color_use_as_albedo = true
	mp.albedo_texture = tex_sombra
	mp.params_billboard_mode = SpatialMaterial.BILLBOARD_PARTICLES
	mat_cena_tex["particula"] = mp

	mat_fogo = SpatialMaterial.new()
	mat_fogo.flags_unshaded = true
	mat_fogo.vertex_color_use_as_albedo = true


# =============================================================================
#  3D: OS BONECOS (crianca no saco de estopa, montada com formas simples)
# =============================================================================

## calota de esfera: do angulo a0 (0 = linha do equador) ate o topo
func _calota(r: float, a0: float, aneis: int = 9, lados: int = 22) -> Array:
	aneis = _qf(aneis, 2)
	var p := []
	for i in aneis + 1:
		var a = lerp(a0, PI / 2, float(i) / aneis)
		p.append(Vector2(cos(a) * r, sin(a) * r))
	p[aneis].x = 0.0
	return _torno(p, lados)


## estrela achatada (tontura, brilhos)
func _estrela3d(r1: float, r2: float, esp: float) -> Array:
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var uv := PoolVector2Array()
	var idx := PoolIntArray()
	for lado in [1, -1]:
		var c0 := v.size()
		v.append(Vector3(0, 0, esp * 0.5 * lado))
		n.append(Vector3(0, 0, lado))
		uv.append(Vector2.ZERO)
		for k in 10:
			var r = r1 if k % 2 == 0 else r2
			var a = PI / 2 + PI * k / 5.0
			v.append(Vector3(cos(a) * r, sin(a) * r, 0))
			n.append(Vector3(cos(a) * 0.4, sin(a) * 0.4, lado).normalized())
			uv.append(Vector2.ZERO)
		for k in 10:
			var a1 = c0 + 1 + k
			var a2 = c0 + 1 + (k + 1) % 10
			idx.append(c0)
			if lado > 0:
				idx.append(a2)
				idx.append(a1)
			else:
				idx.append(a1)
				idx.append(a2)
	return [v, n, uv, idx]


## cabeca redonda e lisa (elipse girada); o centro dela fica em CAB_C
const CAB_RX := 0.235
const CAB_RY := 0.225
const CAB_C := Vector3(0, 0.22, 0)
const OLHO_X := 0.083
const OLHO_Y := -0.005


## lados das formas das criancas: lisas em todas as qualidades
func _qb(n: int) -> int:
	return int(max(8, round(n * max(det, 0.75))))


## posicao, rotacao e escala na ordem do proprio objeto (estica e depois gira)
func _xfl(pos: Vector3, rot: Vector3 = Vector3.ZERO, esc: Vector3 = Vector3.ONE) -> Transform:
	return Transform(Basis(rot) * Basis().scaled(esc), pos)


## rosca lisa com o numero exato de lados
func _toro_exato(raio: float, grossura: float, lados: int, aneis: int) -> Array:
	var p := []
	for i in aneis + 1:
		var a: float = -PI / 2 + TAU * i / aneis
		p.append(Vector2(raio + cos(a) * grossura, sin(a) * grossura))
	return _torno(p, lados, 0.0, true)


## bola lisa com o numero exato de aneis e lados
func _bola(r: float, aneis: int = 8, lados: int = 16) -> Array:
	var p := []
	for i in aneis + 1:
		var a: float = -PI / 2 + PI * i / aneis
		p.append(Vector2(cos(a) * r, sin(a) * r))
	p[0].x = 0.0
	p[aneis].x = 0.0
	return _torno(p, lados, 0.0, true)


## normal da cabeca (elipse) num ponto (relativo ao centro)
func _normal_cab(p: Vector3) -> Vector3:
	return Vector3(p.x / (CAB_RX * CAB_RX), p.y / (CAB_RY * CAB_RY), p.z / (CAB_RX * CAB_RX)).normalized()


## ponto do rosto (relativo ao centro da cabeca): x para o lado, y para cima;
## fora: quanto sai da pele
func _rosto(x: float, y: float, fora: float = 0.0) -> Vector3:
	var yy: float = clamp(y / CAB_RY, -0.99, 0.99)
	var r: float = CAB_RX * sqrt(1.0 - yy * yy)
	var p := Vector3(x, y, sqrt(max(0.0, r * r - x * x)))
	return p + _normal_cab(p) * fora


## base colada no rosto: Z sai da pele, X vai para o lado (giro: roda no plano)
func _xf_rosto(x: float, y: float, fora: float = 0.0, giro: float = 0.0) -> Transform:
	var p := _rosto(x, y, 0.0)
	var z := _normal_cab(p)
	var xa := Vector3.UP.cross(z).normalized()
	var ya := z.cross(xa).normalized()
	return Transform(Basis(xa, ya, z) * Basis(Vector3(0, 0, giro)), CAB_C + p + z * fora)


## base colada do lado de um torno (corpo, saco): Z para fora, na altura y
func _xf_lado(perf: Array, ang: float, y: float, fora: float = 0.0, giro: float = 0.0) -> Transform:
	var r := _raio_perfil(perf, y)
	var z := Vector3(sin(ang), 0, cos(ang))
	var xa := Vector3.UP.cross(z).normalized()
	return Transform(Basis(xa, Vector3.UP, z) * Basis(Vector3(0, 0, giro)), z * (r + fora) + Vector3(0, y, 0))


## raio de um perfil de torno numa altura
func _raio_perfil(perf: Array, y: float) -> float:
	for i in perf.size() - 1:
		var a: Vector2 = perf[i]
		var b: Vector2 = perf[i + 1]
		if y >= a.y and y <= b.y and b.y > a.y:
			return a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y)
	return 0.0


## pastilha: bola deitada (o redondo fica de frente, no plano XY, e a
## espessura em Z) para olhos, bochechas, botoes e remendos
func _pastilha(aneis: int, lados: int) -> Array:
	var b := _bola(1.0, aneis, lados)
	var vs: PoolVector3Array = b[0]
	var ns: PoolVector3Array = b[1]
	var ov := PoolVector3Array()
	var on := PoolVector3Array()
	for i in vs.size():
		var v: Vector3 = vs[i]
		var q: Vector3 = ns[i]
		ov.append(Vector3(v.x, v.z, v.y))
		on.append(Vector3(q.x, q.z, q.y))
	return [ov, on, b[2], b[3]]


## forma achatada colada numa superficie curva (olho, bochecha, remendo):
## estica pelo tamanho e entorta para acompanhar a curva (raio para os
## lados e raio_y para cima; no corpo e no saco, que sao retos em pe, so
## para os lados)
func _colado(arr: Array, esc: Vector3, raio: float, raio_y: float = -1.0) -> Array:
	if raio_y <= 0.0:
		raio_y = raio
	var vs: PoolVector3Array = arr[0]
	var ns: PoolVector3Array = arr[1]
	var ov := PoolVector3Array()
	var on := PoolVector3Array()
	for i in vs.size():
		var v: Vector3 = vs[i] * esc
		v.z -= v.x * v.x / (2.0 * raio) + v.y * v.y / (2.0 * raio_y)
		ov.append(v)
		var q: Vector3 = ns[i] / esc
		on.append(q.normalized())
	return [ov, on, arr[2], arr[3]]


## listra em volta de um torno (alta no meio, macia nas beiradas)
func _faixa(perf: Array, y0: float, y1: float, folga: float, lados: int) -> Array:
	var r0 := _raio_perfil(perf, y0)
	var r1 := _raio_perfil(perf, y1)
	var rm := _raio_perfil(perf, (y0 + y1) * 0.5)
	var p := [Vector2(r0 - 0.002, y0 - 0.004), Vector2((r0 + rm) * 0.5 + folga, y0 + (y1 - y0) * 0.22),
		Vector2((r1 + rm) * 0.5 + folga, y1 - (y1 - y0) * 0.22), Vector2(r1 - 0.002, y1 + 0.004)]
	return _torno(p, lados, 0.0, true)


## altura (angulo) da linha do cabelo em volta da cabeca (fi = 0 na frente):
## a_frente na testa, a_tras na nuca; franja: as mechas descem em pontas
## redondas na testa
func _linha_cabelo(fi: float, a_frente: float, a_tras: float, franja: float) -> float:
	var tr := (1.0 - cos(fi)) * 0.5
	var a: float = lerp(a_frente, a_tras, pow(tr, 0.8))
	if franja > 0.0:
		var f := wrapf(fi, -PI, PI)
		var ponta: float = pow(0.5 + 0.5 * cos(f * TAU / 0.5), 1.4)
		var junto: float = 1.0 - smoothstep(0.7, 1.15, abs(f))
		a -= franja * ponta * junto
	return a


## cabelo: casca lisa por cima da cabeca, da linha do cabelo ate o topo
func _casca_cabelo(folga: float, a_frente: float, a_tras: float, lados: int, aneis: int, franja: float = 0.0) -> Array:
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var uv := PoolVector2Array()
	var idx := PoolIntArray()
	for j in lados + 1:
		var fi: float = TAU * j / lados
		var a0 := _linha_cabelo(fi, a_frente, a_tras, franja)
		for i in aneis + 1:
			var a: float = lerp(a0, PI / 2, float(i) / aneis)
			var p := Vector3(sin(fi) * cos(a) * (CAB_RX + folga), sin(a) * (CAB_RY + folga), cos(fi) * cos(a) * (CAB_RX + folga))
			v.append(CAB_C + p)
			n.append(_normal_cab(p))
			uv.append(Vector2.ZERO)
	for j in lados:
		for i in aneis:
			var a: int = j * (aneis + 1) + i
			var b: int = a + aneis + 1
			idx.append_array(PoolIntArray([a, b, a + 1, a + 1, b, b + 1]))
	return [v, n, uv, idx]


## linha do cabelo (beirada redonda da casca)
func _beira_cabelo(folga: float, a_frente: float, a_tras: float, lados: int, franja: float = 0.0) -> Array:
	var pts := []
	for j in lados + 1:
		var fi: float = TAU * j / lados
		var a := _linha_cabelo(fi, a_frente, a_tras, franja)
		pts.append(CAB_C + Vector3(sin(fi) * cos(a) * (CAB_RX + folga * 0.5), sin(a) * (CAB_RY + folga * 0.5), cos(fi) * cos(a) * (CAB_RX + folga * 0.5)))
	pts.append(pts[1])
	return _tubo(pts, folga * 0.75, 6)


func _sem_sombra(g: GeometryInstance) -> GeometryInstance:
	g.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	return g


func _mi(pai: Node, malha: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance:
	var mi := MeshInstance.new()
	mi.mesh = malha
	mi.material_override = mat
	mi.translation = pos
	pai.add_child(mi)
	return mi


func _rotulo3d(txt: String, tam: int, contorno: int, px: float, cor: Color) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = _f("titulo", tam, contorno)
	l.pixel_size = px
	l.modulate = cor
	l.shaded = false
	l.double_sided = false
	l.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	return l


func _montar_boneco(k: int) -> Dictionary:
	var d: Dictionary = CORREDORES[k]
	var pele: Color = d.pele
	var cab: Color = d.cabelo
	var camisa: Color = d.camisa
	var mat_b: ShaderMaterial = mat_boneco.duplicate()
	var mat_liso: ShaderMaterial = mat_boneco.duplicate()
	mat_liso.next_pass = null
	var b := {"mat": mat_b, "mat_liso": mat_liso, "alfa": 1.0}
	var raiz := Spatial.new()
	raiz.name = "Boneco%d" % k
	add_child(raiz)
	raiz.visible = false
	b["raiz"] = raiz
	# sombra redonda e macia no chao
	_mb_ini()
	_mb_add(_plano(1.0, 1.0), Transform(), Color.white)
	b["sombra"] = _mi(raiz, _mb_fim(), mat_sombra, Vector3(0, 0.012, 0))
	_sem_sombra(b.sombra)
	# poeira dos pousos (fica no mundo, nao anda junto)
	var po := CPUParticles.new()
	po.emitting = false
	po.one_shot = true
	po.explosiveness = 0.95
	po.amount = 10
	po.lifetime = 0.55
	po.local_coords = false
	var qm := QuadMesh.new()
	qm.size = Vector2(0.22, 0.22)
	qm.material = mat_cena_tex.particula
	po.mesh = qm
	po.emission_shape = CPUParticles.EMISSION_SHAPE_SPHERE
	po.emission_sphere_radius = 0.25
	po.direction = Vector3(0, 1, 0)
	po.spread = 80.0
	po.gravity = Vector3(0, -1.5, 0)
	po.initial_velocity = 1.1
	po.scale_amount = 1.4
	po.scale_amount_random = 0.5
	po.color = Color(0.96, 0.84, 0.66, 0.65)
	var rampa := Gradient.new()
	rampa.set_color(0, Color(0.97, 0.86, 0.68, 0.7))
	rampa.set_color(1, Color(0.97, 0.86, 0.68, 0.0))
	po.color_ramp = rampa
	po.translation = Vector3(0, 0.08, 0)
	_sem_sombra(po)
	raiz.add_child(po)
	b["poeira"] = po
	var pulo := Spatial.new()
	raiz.add_child(pulo)
	pulo.rotation.y = PI          # o boneco e montado olhando para +Z; corre para -Z
	b["pulo"] = pulo
	var nl := _qb(22)             # lados das formas grandes

	# ---- o saco de estopa: gordinho, boca dobrada, listras, remendos e laco ----
	_mb_ini()
	var perfil_saco := [Vector2(0, 0), Vector2(0.17, 0.0), Vector2(0.25, 0.03), Vector2(0.295, 0.1), Vector2(0.315, 0.22),
		Vector2(0.318, 0.36), Vector2(0.305, 0.5), Vector2(0.287, 0.6), Vector2(0.29, 0.66), Vector2(0.31, 0.7)]
	_mb_add(_torno(perfil_saco, nl, 0.0, true), Transform(), C_SACO)
	# a boca dobrada para fora: um rolo grosso
	_mb_add(_toro_exato(0.305, 0.034, nl, 7), _xf(Vector3(0, 0.715, 0)), C_SACO.lightened(0.08))
	_mb_add(_torno([Vector2(0, 0.69), Vector2(0.28, 0.69), Vector2(0.28, 0.69), Vector2(0.28, 0.72)], nl, 0.0, true), Transform(), Color("#7A4A2A"))
	# listras de verdade (vermelha larga e azul fina)
	_mb_add(_faixa(perfil_saco, 0.43, 0.5, 0.008, nl), Transform(), C_VERMELHO)
	_mb_add(_faixa(perfil_saco, 0.375, 0.4, 0.007, nl), Transform(), Color("#2F7DE1"))
	# remendos (pano colorido costurado)
	_mb_add(_colado(_pastilha(3, 18), Vector3(0.08, 0.07, 0.012), 0.31, 9.0), _xf_lado(perfil_saco, PI + 0.5, 0.25, 0.002, 0.15), Color("#FF8A1F"))
	_mb_add(_colado(_pastilha(3, 18), Vector3(0.064, 0.058, 0.012), 0.31, 9.0), _xf_lado(perfil_saco, -0.6, 0.22, 0.002, -0.2), Color("#3BD16F"))
	# laco de corda na frente
	var corda := Color("#E0A458")
	var pl := Vector3(0, 0.712, 0.338)
	_mb_add(_bola(0.03, 4, 8), _xf(pl), corda)
	for lado in [-1, 1]:
		_mb_add(_toro_exato(0.032, 0.011, 10, 5), _xfl(pl + Vector3(0.04 * lado, 0.006, 0.002), Vector3(PI * 0.5, 0, 0.35 * lado), Vector3(1.3, 1, 0.8)), corda)
		_mb_add(_tubo([pl + Vector3(0.008 * lado, -0.01, 0.004), pl + Vector3(0.03 * lado, -0.06, 0.012), pl + Vector3(0.036 * lado, -0.1, 0.006)],
			[0.011, 0.01, 0.009], 6), Transform(), corda)
	var ms: ShaderMaterial = mat_boneco.duplicate()
	b["saco"] = _mi(pulo, _mb_fim(true), ms)
	b["mat_saco"] = ms

	# ---- tronco: camisa de festa junina, lenco, botoes, remendo e numero ----
	var tronco := Spatial.new()
	tronco.translation.y = 0.6
	pulo.add_child(tronco)
	b["tronco"] = tronco
	_mb_ini()
	var perfil_corpo := [Vector2(0, -0.04), Vector2(0.2, -0.04), Vector2(0.222, 0.06), Vector2(0.228, 0.16), Vector2(0.218, 0.26),
		Vector2(0.19, 0.335), Vector2(0.13, 0.388), Vector2(0.07, 0.408), Vector2(0, 0.412)]
	_mb_add(_torno(perfil_corpo, nl, 0.0, true), Transform(), camisa)
	# listras claras da camisa (festa junina)
	_mb_add(_faixa(perfil_corpo, 0.1, 0.125, 0.006, nl), Transform(), camisa.linear_interpolate(Color.white, 0.55))
	_mb_add(_faixa(perfil_corpo, 0.2, 0.225, 0.006, nl), Transform(), camisa.linear_interpolate(Color.white, 0.55))
	# lenco no pescoco: rolinho e a ponta triangular no peito
	_mb_add(_toro_exato(0.085, 0.026, _qb(16), 6), _xf(Vector3(0, 0.395, 0.01)), d.lenco)
	# (muitos pontos na beirada para a ponta acompanhar a curva do peito)
	var pts_lenco := []
	for i in 7:
		pts_lenco.append(Vector2(lerp(-0.085, 0.085, i / 6.0), 0.0))
	for i in range(1, 4):
		pts_lenco.append(Vector2(0.085, 0.0).linear_interpolate(Vector2(0.0, -0.11), i / 4.0))
	pts_lenco.append(Vector2(0.0, -0.11))
	for i in range(1, 4):
		pts_lenco.append(Vector2(0.0, -0.11).linear_interpolate(Vector2(-0.085, 0.0), i / 4.0))
	var ponta := _chapa(pts_lenco, 0.02)
	_mb_add(_colado(ponta, Vector3.ONE, 0.2, 9.0), _xf_lado(perfil_corpo, 0.0, 0.35, 0.012) * _xf(Vector3.ZERO, Vector3(-0.38, 0, 0)), d.lenco)
	_mb_add(_bola(0.026, 4, 8), _xf(Vector3(0, 0.375, 0.135)), d.lenco.darkened(0.12))
	for i in 2:
		_mb_add(_colado(_pastilha(2, 8), Vector3(0.022, 0.022, 0.009), 0.22, 9.0), _xf_lado(perfil_corpo, 0.0, 0.14 + i * 0.07, 0.006), Color("#FFF6DC"))
	# remendo colorido costurado na barriga
	var cor_rem: Color = C_AZUL if d.lenco == Color("#FFFFFF") else d.lenco
	_mb_add(_colado(_pastilha(3, 16), Vector3(0.056, 0.05, 0.008), 0.22, 9.0), _xf_lado(perfil_corpo, 0.72, 0.16, 0.01, 0.3), cor_rem)
	# o numero nas costas: retalho branco
	_mb_add(_colado(_pastilha(3, 20), Vector3(0.115, 0.095, 0.012), 0.22, 9.0), _xf_lado(perfil_corpo, PI, 0.19, 0.004), Color("#FFFDF5"))
	b["corpo"] = _mi(tronco, _mb_fim(true), mat_b)
	var num := _rotulo3d(str(d.numero), 96, 0, 0.0013, C_TINTA)
	num.translation = Vector3(0, 0.19, -0.243)
	num.rotation.y = PI
	tronco.add_child(num)

	# ---- bracos gordinhos (seguram a boca do saco) ----
	for lado in [-1, 1]:
		var piv := Spatial.new()
		piv.translation = Vector3(0.205 * lado, 0.33, 0.0)
		tronco.add_child(piv)
		_mb_ini()
		_mb_add(_bola(0.078, 5, 12), Transform(), camisa)
		_mb_add(_tubo([Vector3(0, 0, 0), Vector3(0, -0.17, 0.008)], [0.074, 0.066], 12), Transform(), camisa)
		_mb_add(_toro_exato(0.062, 0.016, 10, 4), _xf(Vector3(0, -0.175, 0.008)), camisa.linear_interpolate(Color.white, 0.55))
		_mb_add(_tubo([Vector3(0, -0.17, 0.008), Vector3(0, -0.27, 0.01)], [0.047, 0.045], 8), Transform(), pele)
		# mao redondinha com o dedao
		_mb_add(_bola(0.058, 5, 10), _xf(Vector3(0, -0.302, 0.012), Vector3.ZERO, Vector3(0.95, 0.92, 0.88)), pele)
		_mb_add(_bola(0.024, 3, 6), _xf(Vector3(-0.042 * lado, -0.284, 0.04)), pele)
		_mi(piv, _mb_fim(true), mat_b)
		b["braco%d" % lado] = piv

	# ---- cabeca redonda ----
	var cabeca := Spatial.new()
	cabeca.translation.y = 0.395
	tronco.add_child(cabeca)
	b["cabeca"] = cabeca
	_mb_ini()
	_mb_add(_tubo([Vector3(0, -0.04, 0), Vector3(0, 0.08, 0)], 0.062, 12), Transform(), pele)
	var perfil_cab := []
	var na := _qb(12)
	for i in na + 1:
		var a: float = -PI / 2 + PI * i / na
		var x: float = cos(a) * CAB_RX * (1.0 - 0.06 * max(0.0, -sin(a)))
		perfil_cab.append(Vector2(x, sin(a) * CAB_RY))
	perfil_cab[0].x = 0.0
	perfil_cab[na].x = 0.0
	_mb_add(_torno(perfil_cab, nl, 0.0, true), _xf(CAB_C), pele)
	# orelhas
	for lado in [-1, 1]:
		_mb_add(_bola(0.05, 4, 8), _xfl(CAB_C + Vector3(0.222 * lado, -0.012, -0.01), Vector3(0, 0.3 * lado, 0), Vector3(0.55, 1.0, 0.85)), pele)
	b["cabeca_mi"] = _mi(cabeca, _mb_fim(true), mat_b)

	# cabelo e chapeu: num no proprio (quicam quando ele pula)
	var topo := Spatial.new()
	cabeca.add_child(topo)
	b["topo"] = topo
	_mb_ini()
	var af := 0.58              # linha do cabelo na testa (angulo)
	var at := -0.78             # e na nuca
	var franja := 0.19          # as mechas da franja descem em pontas
	if d.chapeu == "bone":
		af = 0.3                # embaixo do bone: so os lados e a nuca
		franja = 0.0
	var lados_cab := _qb(64) if franja > 0.0 else nl
	_mb_add(_casca_cabelo(0.014, af, at, lados_cab, 6, franja), Transform(), cab)
	match d.chapeu:
		"palha":
			var ch := CAB_C + Vector3(0, 0.125, -0.012)
			var bch := Basis(Vector3(-0.2, 0, 0.06))
			var palha := C_PALHA
			# aba larga com a beirada virada para cima
			var perfil_aba := [Vector2(0, 0), Vector2(0.24, 0.0), Vector2(0.31, 0.01), Vector2(0.36, 0.034), Vector2(0.378, 0.058),
				Vector2(0.366, 0.064), Vector2(0.342, 0.044), Vector2(0.3, 0.024), Vector2(0.24, 0.016), Vector2(0, 0.016)]
			_mb_add(_torno(perfil_aba, _qb(28), 0.0, true), Transform(bch, ch), palha)
			# copa com o meio afundadinho
			var perfil_copa := [Vector2(0, 0.012), Vector2(0.222, 0.012), Vector2(0.222, 0.012), Vector2(0.214, 0.09), Vector2(0.196, 0.15),
				Vector2(0.15, 0.185), Vector2(0.08, 0.19), Vector2(0, 0.176)]
			_mb_add(_torno(perfil_copa, nl, 0.0, true), Transform(bch, ch), palha)
			# trancado da palha: aneis em relevo (forma de verdade, nao textura)
			for rr in [0.27, 0.325]:
				_mb_add(_toro_exato(rr, 0.006, _qb(28), 4), Transform(bch, ch + bch.xform(Vector3(0, 0.016 + (rr - 0.27) * 0.25, 0))), palha.darkened(0.1))
			var fita: Color = C_VERMELHO if k == 3 else camisa
			_mb_add(_torno([Vector2(0.222, 0.02), Vector2(0.232, 0.024), Vector2(0.232, 0.07), Vector2(0.222, 0.074)], nl, 0.0, true),
				Transform(bch, ch), fita)
			# palha arrepiada na beirada
			for i in 12:
				var a: float = TAU * i / 12.0 + 0.1
				var pf2 := Vector3(sin(a) * 0.37, 0.05, cos(a) * 0.37)
				_mb_add(_cilindro(0.013, 0.0, 0.05, 5), Transform(bch * Basis(Vector3(0, a, 0)) * Basis(Vector3(1.2, 0, 0)), ch + bch.xform(pf2)),
					palha.lightened(0.12))
			# remendos coloridos na aba
			_mb_add(_bola(1.0, 2, 10), Transform(bch * Basis(Vector3(0, 0.4, 0)) * Basis().scaled(Vector3(0.05, 0.007, 0.045)), ch + bch.xform(Vector3(0.22, 0.024, -0.17))), Color("#F2384A"))
			_mb_add(_bola(1.0, 2, 10), Transform(bch * Basis(Vector3(0, -0.3, 0)) * Basis().scaled(Vector3(0.042, 0.007, 0.04)), ch + bch.xform(Vector3(-0.25, 0.024, 0.06))), Color("#3FA7FF"))
			if k == 3:
				_mb_add(_estrela3d(0.045, 0.02, 0.02), Transform(bch, ch + bch.xform(Vector3(0, 0.047, 0.234))), C_AMARELO)
		"bone":
			# copa redonda, aba e botao
			var perfil_bone := []
			for i in 9:
				var a: float = lerp(0.16, PI / 2, i / 8.0)
				perfil_bone.append(Vector2(cos(a) * (CAB_RX + 0.018), sin(a) * (CAB_RY + 0.02)))
			perfil_bone[8].x = 0.0
			var bb := Basis(Vector3(-0.14, 0, 0))
			var cb := CAB_C + Vector3(0, 0.03, -0.01)
			_mb_add(_torno(perfil_bone, nl, 0.0, true), Transform(bb, cb), camisa)
			_mb_add(_toro_exato(CAB_RX + 0.016, 0.011, nl, 6), Transform(bb, cb + bb.xform(Vector3(0, 0.04, 0))), camisa.darkened(0.2))
			# aba comprida para a frente, um pouco para baixo
			_mb_add(_bola(1.0, 5, 24), Transform(bb * Basis(Vector3(0.14, 0, 0)) * Basis().scaled(Vector3(0.16, 0.013, 0.15)), cb + bb.xform(Vector3(0, 0.05, 0.2))),
				camisa.darkened(0.2))
			_mb_add(_bola(0.022, 4, 8), Transform(bb.scaled(Vector3(1, 0.6, 1)), cb + bb.xform(Vector3(0, CAB_RY + 0.02, 0))), camisa.darkened(0.2))
			# escudo branco com estrela na frente
			_mb_add(_colado(_pastilha(4, 20), Vector3(0.05, 0.045, 0.01), 0.25), _xf_rosto(0.0, 0.15, 0.022), Color("#FFFDF5"))
			_mb_add(_estrela3d(0.03, 0.013, 0.012), _xf_rosto(0.0, 0.15, 0.034), camisa)
		"trancas":
			for lado in [-1, 1]:
				# trancas de bolinhas descendo atras das orelhas
				for i in 6:
					var pt := CAB_C + Vector3(lado * (0.21 + i * 0.01), -0.06 - i * 0.046, -0.08 + i * 0.006)
					_mb_add(_bola(0.046 - i * 0.002, 4, 8), _xfl(pt, Vector3(0, 0, lado * 0.2), Vector3(1.0, 1.15, 1.0)), cab)
				var fim := CAB_C + Vector3(lado * 0.27, -0.34, -0.046)
				_mb_add(_bola(0.03, 5, 10), _xf(fim + Vector3(0, -0.026, 0), Vector3.ZERO, Vector3(1, 1.4, 1)), cab)
				# laco cor-de-rosa na ponta e em cima
				for lc in [fim + Vector3(0, 0.02, 0), CAB_C + Vector3(lado * 0.2, 0.02, -0.08)]:
					for q in [-1, 1]:
						_mb_add(_bola(1.0, 4, 10), _xf(lc + Vector3(lado * 0.012, 0.0, 0.03 * q), Vector3(0, 0, 0), Vector3(0.016, 0.03, 0.034)), C_ROSA)
					_mb_add(_bola(0.016, 4, 8), _xf(lc + Vector3(lado * 0.018, 0, 0)), C_ROSA.darkened(0.15))
			# flor no cabelo
			var fl := CAB_C + Vector3(-0.1, 0.2, 0.08)
			var bfl := Basis(Vector3(-0.5, 0, 0.35))
			for i in 5:
				var a: float = TAU * i / 5.0
				_mb_add(_bola(1.0, 3, 8), Transform(bfl * Basis(Vector3(0, a, 0)) * Basis().scaled(Vector3(0.022, 0.01, 0.03)), fl + bfl.xform(Vector3(sin(a), 0, cos(a)) * 0.026)), Color("#FFFFFF"))
			_mb_add(_bola(0.016, 4, 8), Transform(bfl, fl + bfl.xform(Vector3(0, 0.008, 0))), C_AMARELO)
	b["topo_mi"] = _mi(topo, _mb_fim(true), mat_b)

	# rosto (sem contorno): nariz, bochechas, sardas, sobrancelhas
	_mb_ini()
	_mb_add(_bola(0.026, 4, 8), Transform(_xf_rosto(0.0, -0.05, -0.006).basis.scaled(Vector3(1.15, 0.9, 0.9)), _xf_rosto(0.0, -0.05, -0.006).origin), pele.darkened(0.06))
	for lado in [-1, 1]:
		_mb_add(_colado(_pastilha(2, 14), Vector3(0.046, 0.03, 0.008), 0.23), _xf_rosto(0.128 * lado, -0.062, 0.0), pele.linear_interpolate(Color("#FF6F9A"), 0.55))
		if d.sardas:
			for i in 3:
				var sx: float = lado * (0.105 + i * 0.022)
				var sy: float = -0.03 - (i % 2) * 0.012
				_mb_add(_colado(_pastilha(2, 5), Vector3(0.0075, 0.0075, 0.004), 0.23), _xf_rosto(sx, sy, 0.002), pele.darkened(0.32))
		# sobrancelha: arquinho
		var sp := []
		for i in 5:
			var u := float(i) / 4.0
			sp.append(CAB_C + _rosto(lado * (OLHO_X - 0.03 + u * 0.06), 0.07 + sin(u * PI) * 0.011, 0.004))
		_mb_add(_tubo(sp, 0.0075, 6), Transform(), cab.darkened(0.25))
	b["rosto"] = _mi(cabeca, _mb_fim(), mat_liso)

	# olhos grandes (piscam com escala): borda escura, branco, iris, pupila, brilho
	var olhos := Spatial.new()
	olhos.translation = CAB_C + Vector3(0, OLHO_Y, 0)
	cabeca.add_child(olhos)
	var volta := Transform(Basis(), -olhos.translation)
	_mb_ini()
	var iris: Color = Color("#6B4226") if k != 1 else Color("#4A2E1E")
	for lado in [-1, 1]:
		var ex: float = OLHO_X * lado
		# olho grande e escuro de desenho fofo: iris, pupila e dois brilhos
		_mb_add(_colado(_pastilha(4, 22), Vector3(0.04, 0.052, 0.014), 0.23), volta * _xf_rosto(ex, OLHO_Y, 0.0), Color("#24161E"))
		_mb_add(_colado(_pastilha(3, 16), Vector3(0.031, 0.027, 0.012), 0.23), volta * _xf_rosto(ex, OLHO_Y - 0.022, 0.004), iris)
		_mb_add(_colado(_pastilha(3, 14), Vector3(0.017, 0.02, 0.01), 0.23), volta * _xf_rosto(ex + 0.011 * lado, OLHO_Y + 0.017, 0.007), Color.white)
		_mb_add(_colado(_pastilha(2, 8), Vector3(0.008, 0.008, 0.008), 0.23), volta * _xf_rosto(ex - 0.012 * lado, OLHO_Y - 0.024, 0.009), Color.white)
		if k == 1:
			# cilios da menina
			for q in 3:
				var cq := CAB_C + _rosto(ex + lado * (0.03 + q * 0.007), OLHO_Y + 0.04 - q * 0.014, 0.004)
				_mb_add(_tubo([cq, cq + Vector3(lado * 0.018, 0.009, 0.004)], [0.0055, 0.002], 4), volta, Color("#24161E"))
	_mi(olhos, _mb_fim(), mat_liso)
	b["olhos"] = olhos
	# olhos em X (tonto)
	_mb_ini()
	for lado in [-1, 1]:
		var ex: float = OLHO_X * lado
		for q in [-1, 1]:
			var pa := CAB_C + _rosto(ex - 0.032, OLHO_Y + 0.032 * q, 0.004)
			var pm := CAB_C + _rosto(ex, OLHO_Y, 0.006)
			var pb := CAB_C + _rosto(ex + 0.032, OLHO_Y - 0.032 * q, 0.004)
			_mb_add(_tubo([pa, pm, pb], 0.009, 6), Transform(), C_TINTA)
	b["olhos_x"] = _mi(cabeca, _mb_fim(), mat_liso)
	# bocas: sorriso aberto com lingua, boca de "oh!", boca tremida
	var vermelho_boca := Color("#8E2234")
	var lingua := Color("#FF7A8A")
	_mb_ini()
	var sorriso := []
	for i in 11:
		var a: float = lerp(0.0, PI, i / 10.0)
		sorriso.append(Vector2(cos(a) * 0.05, -sin(a) * 0.042))
	sorriso.append(Vector2(-0.044, 0.006))
	sorriso.append(Vector2(0.044, 0.006))
	_mb_add(_colado(_chapa(sorriso, 0.012), Vector3.ONE, 0.23), _xf_rosto(0.0, -0.092, 0.0), vermelho_boca)
	_mb_add(_colado(_pastilha(2, 10), Vector3(0.027, 0.015, 0.006), 0.23), _xf_rosto(0.0, -0.122, 0.004), lingua)
	_mb_add(_colado(_chapa([Vector2(-0.034, 0.004), Vector2(0.034, 0.004), Vector2(0.03, -0.008), Vector2(-0.03, -0.008)], 0.01), Vector3.ONE, 0.23),
		_xf_rosto(0.0, -0.093, 0.004), Color.white)
	b["boca_feliz"] = _mi(cabeca, _mb_fim(), mat_liso)
	_mb_ini()
	_mb_add(_colado(_pastilha(3, 14), Vector3(0.035, 0.041, 0.01), 0.23), _xf_rosto(0.0, -0.1, 0.0), vermelho_boca)
	_mb_add(_colado(_pastilha(2, 10), Vector3(0.023, 0.015, 0.008), 0.23), _xf_rosto(0.0, -0.118, 0.004), lingua)
	b["boca_aberta"] = _mi(cabeca, _mb_fim(), mat_liso)
	_mb_ini()
	var bt := []
	for i in 9:
		var u := float(i) / 8.0
		bt.append(CAB_C + _rosto(lerp(-0.045, 0.045, u), -0.1 + sin(u * TAU * 2.0) * 0.008, 0.004))
	_mb_add(_tubo(bt, 0.0075, 6), Transform(), vermelho_boca)
	b["boca_tonta"] = _mi(cabeca, _mb_fim(), mat_liso)
	# estrelinhas da tontura
	var est := Spatial.new()
	est.translation = CAB_C + Vector3(0, 0.32, 0)
	cabeca.add_child(est)
	_mb_ini()
	for i in 3:
		var a: float = TAU * i / 3.0
		_mb_add(_estrela3d(0.055, 0.024, 0.025), _xf(Vector3(cos(a) * 0.22, 0, sin(a) * 0.22), Vector3(0, -a, 0)), C_AMARELO)
	_mi(est, _mb_fim(), mat_fogo)
	b["estrelas"] = est
	# nome em cima da cabeca (os amigos)
	var et := _rotulo3d(d.nome, 64, 8, 0.002, C_BRANCO)
	et.billboard = SpatialMaterial.BILLBOARD_ENABLED
	et.translation = Vector3(0, 1.64, 0)
	raiz.add_child(et)
	b["etiqueta"] = et
	b["pisca"] = randf() * 3.0
	b["expr"] = ""
	_expressao(b, "feliz")
	return b


func _transparencia(b: Dictionary, alfa: float) -> void:
	if abs(float(b.alfa) - alfa) < 0.02:
		return
	b.alfa = alfa
	for m in [b.mat, b.mat_liso, b.mat_saco]:
		m.set_shader_param("alfa", alfa)
	var contorno: Material = mat_contorno if alfa >= 0.99 else null
	b.mat.next_pass = contorno
	b.mat_saco.next_pass = contorno


func _expressao(b: Dictionary, e: String) -> void:
	if b.expr == e:
		return
	b.expr = e
	b.olhos.visible = e != "tonto"
	b.olhos_x.visible = e == "tonto"
	b.boca_feliz.visible = e == "feliz"
	b.boca_aberta.visible = e == "aberta"
	b.boca_tonta.visible = e == "tonto" or e == "aflito"
	b.estrelas.visible = e == "tonto"

# =============================================================================
#  3D: ANIMACAO DOS BONECOS
# =============================================================================

var podio_ordem := []


func _atualizar_bonecos(delta: float) -> void:
	for k in corr.size():
		var c: Dictionary = corr[k]
		var b: Dictionary = bonecos[c.boneco]
		if estado == FIM:
			var i := podio_ordem.find(k)
			if i >= 0 and i < 3:
				_animar_podio(c, b, i, delta)
			continue
		_animar(c, b, k, delta)


func _animar(c: Dictionary, b: Dictionary, k: int, delta: float) -> void:
	var raiz: Spatial = b.raiz
	raiz.translation = Vector3(float(c.x), 0.0, -float(c.d))
	var dx := _x_faixa(int(c.faixa)) - float(c.x)
	var yaw: float = clamp(-dx * 0.45, -0.4, 0.4)
	var y := 0.0
	var esc := Vector3.ONE
	var inc := 0.0          # inclinacao para a frente
	var giro := 0.0         # balanco de lado
	var br := 0.45          # abertura dos bracos
	var br_x := 0.0         # bracos para a frente / para tras
	var expr := "feliz"
	var topo := 0.0         # cabelo e chapeu: atrasam no pulo e quicam no pouso
	match c.fase:
		"ar":
			var x: float = clamp(float(c.tf) / PULO_DUR, 0.0, 1.0)
			var s := sin(PI * x)
			topo = -0.03 * cos(PI * x)
			y = float(c.y)
			esc = Vector3(1.0 - 0.07 * s, 1.0 + 0.12 * s, 1.0 - 0.07 * s)
			inc = 0.2 * s
			br = 0.45 + 0.6 * s
			br_x = -0.35 * s
			if c.perfeito:
				expr = "aberta"
		"caido":
			var kc := float(c.tf) / CAIDO_DUR
			var queda: float = clamp(kc / 0.22, 0.0, 1.0)
			var levanta: float = clamp((kc - 0.72) / 0.28, 0.0, 1.0)
			var ang := ease(queda, 0.4) * (1.0 - ease(levanta, 2.0))
			inc = (-1.2 if c.motivo == "feno" else 1.3) * ang
			y = 0.15 * sin(queda * PI)
			br = 0.45 + 1.7 * ang
			expr = "tonto"
		"lama":
			var kl := float(c.tf) / LAMA_DUR
			giro = sin(t * 26.0) * 0.12 * (1.0 - kl)
			esc = Vector3(1.07, 0.9 + 0.08 * kl, 1.07)
			y = -0.05 * (1.0 - kl)
			br = 1.4
			br_x = -0.7
			expr = "aflito"
		"chegou":
			y = abs(sin(t * 6.0 + k)) * 0.14
			br = 2.5 + sin(t * 12.0 + k) * 0.15
			expr = "aberta"
			topo = 0.02 * cos(t * 12.0 + k)
		_:
			var kp := t - float(c.t_pouso)
			if kp < 0.8:
				topo = 0.03 * exp(-kp * 6.5) * cos(kp * 24.0)
			if kp < 0.16:
				var a := 1.0 - kp / 0.16
				esc = Vector3(1.0 + 0.15 * a, 1.0 - 0.22 * a, 1.0 + 0.15 * a)
			var ka := t - float(c.agacha)
			if ka < 0.3:
				var a2 := sin(ka / 0.3 * PI)
				esc = Vector3(1.0 + 0.1 * a2, 1.0 - 0.18 * a2, 1.0 + 0.1 * a2)
			esc.y *= 1.0 + sin(t * 3.0 + k) * 0.014
			inc = 0.05
	# virou para o lado agora ha pouco: o corpo acompanha
	var kl2 := t - float(c.t_lado)
	if kl2 < 0.3:
		giro += -float(c.lado) * 0.18 * sin(kl2 / 0.3 * PI)
	b["topo_y"] = topo
	_pose(b, y, esc, inc, yaw, giro, br, br_x, expr, delta)
	b.mat_saco.set_shader_param("sujo", float(c.sujo))
	if k == 3 and not c.bot:
		b.etiqueta.visible = false     # o "3, 2, 1" fica bem em cima
	else:
		b.etiqueta.visible = estado in [VITRINE, CONTAGEM, CHEGADA, APRENDER]
	# amigo entre a camera e o jogador: some aos poucos para nao tapar a vista
	var alfa := 1.0
	if estado == CORRIDA and k != 3 and float(c.d) < float(corr[3].d) - 0.3:
		var dc := Vector2(float(c.x) - camera.translation.x, -float(c.d) - camera.translation.z).length()
		alfa = clamp((dc - 1.8) / 2.0, 0.2, 1.0)
	_transparencia(b, alfa)


func _pose(b: Dictionary, y: float, esc: Vector3, inc: float, yaw: float, giro: float, br: float, br_x: float, expr: String, delta: float) -> void:
	var pulo: Spatial = b.pulo
	pulo.translation.y = y
	pulo.rotation = Vector3(inc, PI + yaw, giro)
	pulo.scale = esc
	b.braco1.rotation = Vector3(br_x, 0, br)
	b["braco-1"].rotation = Vector3(br_x, 0, -br)
	var ty := float(b.get("topo_y", 0.0))
	b.topo.translation.y = ty
	b.topo.scale = Vector3(1.0 - ty * 1.2, 1.0 + ty * 2.0, 1.0 - ty * 1.2)
	b.cabeca.rotation = Vector3(-inc * 0.35 - ty * 2.2, 0, -giro * 0.5)
	b.sombra.scale = Vector3.ONE * clamp(1.0 - y * 0.7, 0.4, 1.0)
	b.sombra.translation.y = 0.012 - y
	b.estrelas.rotation.y = t * 5.0
	b.pisca = float(b.pisca) - delta
	if b.pisca < 0.0:
		b.pisca = rand_range(2.0, 4.5)
	b.olhos.scale.y = 0.12 if b.pisca < 0.12 else 1.0
	_expressao(b, expr)


## no podio: o campeao pula mais alto
func _animar_podio(c: Dictionary, b: Dictionary, i: int, delta: float) -> void:
	var alturas := [0.62, 0.42, 0.28]
	var xs := [0.0, 1.05, -1.05]
	var raiz: Spatial = b.raiz
	raiz.translation = podio.translation + Vector3(xs[i], alturas[i], 0.0)
	var y := abs(sin(t * (6.0 if i == 0 else 4.0) + i)) * (0.22 if i == 0 else 0.06)
	var br := 2.6 + sin(t * 12.0) * 0.15 if i == 0 else 0.9 + sin(t * 4.0 + i) * 0.2
	var expr := "aberta" if i == 0 or not c.bot else "feliz"
	b["topo_y"] = 0.02 * cos(t * (12.0 if i == 0 else 8.0) + i)
	_pose(b, y, Vector3.ONE, 0.0, 0.0, 0.0, br, 0.0, expr, delta)
	b.etiqueta.visible = false


func _subir_no_podio() -> void:
	var ordem := chegaram.duplicate()
	var resto := []
	for j in 4:
		if not j in ordem:
			resto.append(j)
	resto.sort_custom(self, "_mais_longe")
	ordem.append_array(resto)
	podio_ordem = ordem
	podio.translation = Vector3(0, 0, -(dist + 9.0))
	podio.visible = true
	for i in 4:
		var c: Dictionary = corr[ordem[i]]
		var b: Dictionary = bonecos[c.boneco]
		b.raiz.visible = i < 3
		b.mat_saco.set_shader_param("sujo", 0.0)
	_cam_corte = true


func _mais_longe(a: int, b: int) -> bool:
	return float(corr[a].d) > float(corr[b].d)


# =============================================================================
#  3D: CAMERA
# =============================================================================

func _atualizar_camera(delta: float) -> void:
	var pos := cam_pos
	var alvo := cam_alvo
	var fov := 62.0
	var suave := 8.0
	var p: Dictionary = corr[3]
	var px := float(p.x)
	var pd := float(p.d)
	match estado:
		CONTAGEM:
			# gira da frente da crianca (o rosto) ate atras dela
			var k: float = clamp((t_estado - 0.5) / (CONTA - 0.6), 0.0, 1.0)
			var e := ease(k, -2.2)
			var ang := e * PI
			var r: float = lerp(2.6, 3.4, e)
			pos = Vector3(px + sin(ang) * r * 0.85, lerp(1.25, 2.1, e), -pd - cos(ang) * r)
			alvo = Vector3(px, lerp(1.05, 0.7, e), -pd - lerp(0.0, 4.0, e))
			fov = lerp(48.0, 62.0, e)
			suave = 30.0
		CORRIDA:
			pos = Vector3(px * 0.75, 2.1 + float(p.y) * 0.35, -pd + 3.4)
			alvo = Vector3(px * 0.85, 0.7 + float(p.y) * 0.3, -pd - 4.0)
			if pd > dist - 6.0:
				fov = lerp(62.0, 68.0, clamp((pd - dist + 6.0) / 6.0, 0.0, 1.0))
		CHEGADA:
			pos = Vector3(px * 0.4 + 1.3, 1.45, -(dist + 4.6))
			alvo = Vector3(px * 0.7, 0.85, -pd)
			fov = 55.0
			suave = 4.0
		FIM:
			var zp := podio.translation.z
			pos = Vector3(-2.2, 1.6, zp - 5.4)
			alvo = Vector3(-2.2, 1.0, zp)
			fov = 55.0
		_:
			# vitrine e aprender: planos de cinema seguindo quem vai na frente
			var lider := -9.0
			var lx := 0.0
			for c in corr:
				if float(c.d) > lider:
					lider = float(c.d)
					lx = float(c.x)
			var plano := int(t_estado / 5.0) % 3
			if plano != plano_vit:
				plano_vit = plano
				_cam_corte = true
			match plano_vit:
				0:
					# grua na frente da turma: o letreiro fica no ceu
					pos = Vector3(-3.0, 3.0, -lider - 3.8)
					alvo = Vector3(0.4, 0.55, -lider + 1.2)
				1:
					pos = Vector3(5.0, 1.5, -lider + 0.8)
					alvo = Vector3(0.0, 0.85, -lider - 0.8)
					fov = 50.0
				_:
					pos = Vector3(lx * 0.5 + 1.2, 1.1, -lider - 5.2)
					alvo = Vector3(lx * 0.4, 0.85, -lider + 1.0)
					fov = 50.0
			suave = 3.0
	if _cam_corte:
		cam_pos = pos
		cam_alvo = alvo
		cam_fov = fov
		_cam_corte = false
	else:
		var f := 1.0 - exp(-delta * suave)
		cam_pos = cam_pos.linear_interpolate(pos, f)
		cam_alvo = cam_alvo.linear_interpolate(alvo, f)
		cam_fov = lerp(cam_fov, fov, f)
	var tr := Vector3.ZERO
	if tremor > 0.0:
		tr = Vector3(rand_range(-1, 1), rand_range(-1, 1), 0) * tremor * 0.08
	camera.translation = cam_pos + tr
	camera.look_at(cam_alvo + tr * 0.5, Vector3.UP)
	camera.fov = cam_fov
	# o fundo (morros) e o ceu acompanham a camera
	fundo.translation.z = cam_pos.z
	ceu.translation = cam_pos


## posicao na tela (2D) de um ponto do mundo 3D
func _tela(p: Vector3) -> Vector2:
	if camera == null or camera.is_position_behind(p):
		return Vector2(-999, -999)
	var q := camera.unproject_position(p)
	if vp3d != null:
		q *= Vector2(W, H) / vp3d.size
	return q

# =============================================================================
#  3D: O ARRAIAL (pista, barracas, bandeirinhas, torcida, fogueiras...)
# =============================================================================

var fundo: Spatial
var chamas := []
var _rotulos_bar := 0


## chao em quadradinhos com a cor calculada em cada ponto (metodo de cor):
## os degrades ficam lisos e a neblina por vertice funciona longe
func _chao_grade(larg: float, compr: float, nx: int, nz: int, centro: Vector3, metodo: String) -> void:
	var base := _mv.size()
	for j in nz + 1:
		for i in nx + 1:
			var p := centro + Vector3((float(i) / nx - 0.5) * larg, 0.0, (float(j) / nz - 0.5) * compr)
			_mv.append(p)
			_mn.append(Vector3.UP)
			_mc.append(call(metodo, p))
			_muv.append(Vector2.ZERO)
	for j in nz:
		for i in nx:
			var a: int = base + j * (nx + 1) + i
			var b: int = a + nx + 1
			_mix.append_array(PoolIntArray([a, a + 1, b + 1, a, b + 1, b]))


## grama viva: manchas grandes mais claras e mais escuras (sem pontinhos)
func _cor_grama(p: Vector3) -> Color:
	var o := sin(p.x * 0.21 + p.z * 0.13) * 0.5 + sin(p.x * 0.073 - p.z * 0.19 + 1.3) * 0.5
	var c := Color("#4FC646").linear_interpolate(Color("#86E35C"), clamp(o * 0.5 + 0.5, 0.0, 1.0))
	# perto da pista a grama e mais baixinha e clara
	var perto: float = clamp(1.0 - (abs(p.x) - 3.2) / 3.0, 0.0, 1.0)
	return c.linear_interpolate(Color("#9BEA6A"), perto * 0.35)


## terra batida da pista: o meio de cada faixa mais claro (gasto de pular)
func _cor_pista(p: Vector3) -> Color:
	var d := 9.0
	for f in FAIXAS + 1:
		d = min(d, abs(p.x - (f - FAIXAS * 0.5) * LARG_FAIXA))
	var meio: float = smoothstep(0.1, 0.62, d)
	var c := Color("#E39651").linear_interpolate(Color("#F7BE7C"), meio)
	return c.lightened(sin(p.z * 0.31 + p.x) * 0.025 + 0.02)


func _montar_mundo() -> void:
	var longe: float = perfil.longe
	# o ceu e uma cupula desenhada (mais leve e igual em toda placa de video)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = C_NEBLINA
	# dia de sol: luz clara do ceu por todo lado (nada fica apagado)
	env.ambient_light_color = Color("#E4F3FF")
	env.ambient_light_energy = 0.5
	env.fog_enabled = true
	env.fog_color = C_NEBLINA
	env.fog_sun_color = Color("#FFF6D8")
	env.fog_sun_amount = 0.25
	env.fog_depth_begin = longe * 0.34
	env.fog_depth_end = longe - 6.0
	env.fog_depth_curve = 1.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	luz = DirectionalLight.new()
	luz.rotation_degrees = Vector3(-56, 52, 0)
	luz.light_color = Color("#FFF7EC")
	luz.light_energy = 0.78
	luz.shadow_enabled = false
	add_child(luz)
	camera = Camera.new()
	camera.fov = 62.0
	camera.near = 0.2
	camera.far = longe
	add_child(camera)
	camera.current = true
	_montar_ceu()
	cenario = Spatial.new()
	cenario.name = "Arraial"
	add_child(cenario)
	no_obst = Spatial.new()
	no_obst.name = "Obstaculos"
	add_child(no_obst)
	_montar_malhas_obst()

	var lt := FAIXAS * LARG_FAIXA + 0.8      # largura da pista
	var meia := lt * 0.5
	var z0 := 14.0
	var z1 := -(PISTA_COMPR + 16.0)
	# chao: grama e a pista de terra, com a cor em cada ponto (degrades
	# lisos, sem textura de pontinhos) e as faixas de cal de verdade
	_mb_ini()
	_chao_grade(160.0, z0 - z1 + 60.0, 24, 40, Vector3(0, 0, (z0 + z1) * 0.5), "_cor_grama")
	_sem_sombra(_mi(cenario, _mb_fim(), mat_cena))
	_mb_ini()
	_chao_grade(lt, z0 - z1, 18, 48, Vector3(0, 0.012, (z0 + z1) * 0.5), "_cor_pista")
	for f in FAIXAS + 1:
		var xl: float = (f - FAIXAS * 0.5) * LARG_FAIXA
		_mb_add(_grade(0.085, z0 - z1, 1, 40), _xf(Vector3(xl, 0.026, (z0 + z1) * 0.5)), Color("#FFFDF4"))
	# meio-fio de madeira pintada dos dois lados da pista
	for lado in [-1, 1]:
		_mb_add(_grade(0.16, z0 - z1, 1, 40), _xf(Vector3(lado * (meia + 0.02), 0.03, (z0 + z1) * 0.5)), Color("#FFFFFF"))
	_sem_sombra(_mi(cenario, _mb_fim(), mat_cena))

	# pedacos de 30 m (o que esta fora da camera nao e desenhado)
	var z := z0
	var nb := 0
	while z > z1:
		var za := z
		var zb: float = max(z - 30.0, z1)
		_montar_pedaco(za, zb, meia, nb)
		nb += 6
		z = zb

	# largada (fixa) e chegada (muda com a distancia)
	_mb_ini()
	_arco(meia, Color("#E53935"), Color("#FFD23F"))
	for i in 24:
		_mb_add(_caixa(Vector3(lt / 24.0, 0.01, 0.12)), _xf(Vector3(-meia + (i + 0.5) * lt / 24.0, 0.02, 0.0)), Color("#FFFFFF"))
	_mi(cenario, _mb_fim(), mat_cena)
	_faixa_arco(cenario, "LARGADA", 0.0, meia)
	arco_chegada = Spatial.new()
	cenario.add_child(arco_chegada)
	_mb_ini()
	_arco(meia, Color("#2F7DE1"), Color("#FFFFFF"))
	for i in 24:
		for j in 3:
			var cor := Color("#2B1B2E") if (i + j) % 2 == 0 else Color("#FFFFFF")
			_mb_add(_caixa(Vector3(lt / 24.0, 0.01, 0.14)), _xf(Vector3(-meia + (i + 0.5) * lt / 24.0, 0.022, (j - 1) * 0.14)), cor)
	for lado in [-1, 1]:
		for i in 5:
			var a = TAU * i / 5.0
			_mb_add(_esfera(0.22, 6, 10), _xf(Vector3(lado * (meia + 0.35) + cos(a) * 0.22, 3.75 + sin(a) * 0.16, sin(a) * 0.2)),
				CORES_BANDEIRA[(i + (lado + 1)) % CORES_BANDEIRA.size()])
	_mi(arco_chegada, _mb_fim(), mat_cena)
	_faixa_arco(arco_chegada, "CHEGADA", 0.0, meia)
	# placas de distancia
	for m in range(10, 101, 10):
		var pl := Spatial.new()
		cenario.add_child(pl)
		pl.translation = Vector3(meia + 0.12, 0, -float(m))
		_mb_ini()
		_mb_add(_cilindro(0.035, 0.035, 1.1, 6), _xf(Vector3(0, 0.55, 0)), Color("#8A5A35"))
		_mb_add(_caixa(Vector3(0.62, 0.34, 0.05)), _xf(Vector3(0, 1.15, 0)), Color("#FFF6E0"))
		_mb_add(_caixa(Vector3(0.68, 0.4, 0.04)), _xf(Vector3(0, 1.15, -0.01)), Color("#E53935"))
		_mi(pl, _mb_fim(), mat_cena)
		var r := _rotulo3d("%d m" % m, 48, 0, 0.0045, C_TINTA)
		r.translation = Vector3(0, 1.15, 0.03)
		pl.add_child(r)
		placas.append([m, pl])
	# podio
	podio = Spatial.new()
	cenario.add_child(podio)
	podio.visible = false
	_mb_ini()
	var alturas := [0.62, 0.42, 0.28]
	var xs := [0.0, 1.05, -1.05]
	var cores_p := [Color("#FFC21F"), Color("#C9D3DD"), Color("#E09A5B")]
	for i in 3:
		_mb_add(_caixa(Vector3(1.0, alturas[i], 0.9)), _xf(Vector3(xs[i], alturas[i] * 0.5, 0)), Color("#FFF6E0"))
		_mb_add(_caixa(Vector3(1.04, 0.06, 0.94)), _xf(Vector3(xs[i], alturas[i], 0)), cores_p[i])
	_mb_add(_caixa(Vector3(3.6, 3.1, 0.1)), _xf(Vector3(0, 1.55, 0.9)), Color("#8E2DE2").lightened(0.2))
	for i in 9:
		_mb_add(_prisma(Vector3(0.36, 0.3, 0.02)), _xf(Vector3(-1.6 + i * 0.4, 2.95, 0.82), Vector3(0, 0, PI)), CORES_BANDEIRA[i % 7])
	_mi(podio, _mb_fim(), mat_cena)
	for i in 3:
		var rn := _rotulo3d(str(i + 1), 120, 0, 0.004, C_TINTA)
		rn.translation = Vector3(xs[i], alturas[i] * 0.5, -0.46)
		rn.rotation.y = PI
		podio.add_child(rn)
	var rt := _rotulo3d("CAMPEÕES DO ARRAIÁ", 64, 8, 0.0045, C_AMARELO)
	rt.translation = Vector3(0, 2.55, 0.84)
	rt.rotation.y = PI
	podio.add_child(rt)
	# morros ao longe (acompanham a camera)
	fundo = Spatial.new()
	fundo.name = "Morros"
	add_child(fundo)
	_mb_ini()
	var em := longe / 95.0
	var verdes_m := [Color("#4FC24A"), Color("#3FB04A"), Color("#62CC52")]
	for i in 16:
		var a = PI * (0.08 + 0.84 * i / 15.0)
		var dd = (longe - 17.0) + (i % 3) * 6.0 * em
		_mb_add(_esfera(1.0, 8, 16), _xf(Vector3(cos(a) * dd, -6.0 * em, -sin(a) * dd), Vector3.ZERO,
			Vector3(rand_range(16, 26), rand_range(11, 18), rand_range(10, 16)) * em), verdes_m[i % 3])
	var morros := _mi(fundo, _mb_fim(), mat_cena)
	morros.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	# particulas: lama e palha
	respingo = _particulas(Color(0.4, 0.26, 0.14, 1.0), 14, 0.6, 2.2, 0.16)
	brilho = _particulas(Color(0.98, 0.84, 0.4, 1.0), 16, 0.7, 2.6, 0.12)


## cupula do ceu de dia (azul vivo em cima, claro no horizonte), com nuvens
## fofas e o sol; anda junto com a camera
func _montar_ceu() -> void:
	ceu = Spatial.new()
	ceu.name = "Ceu"
	add_child(ceu)
	var r := 20.0
	var sol_el := deg2rad(24.0)
	var sol_az := deg2rad(-28.0)
	var sol_dir := Vector3(-sin(sol_az) * cos(sol_el), sin(sol_el), -cos(sol_az) * cos(sol_el))
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var c := PoolColorArray()
	var idx := PoolIntArray()
	var lados := _q(32, 12)
	var faixas := [-0.35, -0.04, 0.0, 0.03, 0.08, 0.16, 0.28, 0.45, 0.65, 0.85, 1.0]   # seno da altura
	var cores := [C_NEBLINA, C_NEBLINA, Color("#D2F2FF"), Color("#C2ECFF"), Color("#A8E2FF"), Color("#86D3FF"),
		Color("#62C0FF"), Color("#45AEFF"), Color("#329DF7"), Color("#2A90EE"), Color("#278AE8")]
	for j in lados + 1:
		var ang = TAU * j / lados
		for i in faixas.size():
			var sy: float = faixas[i]
			var cy := sqrt(max(0.0, 1.0 - sy * sy))
			var d := Vector3(sin(ang) * cy, sy, -cos(ang) * cy)
			v.append(d * r)
			n.append(-d)
			# perto do sol o ceu fica mais claro
			var perto: float = pow(max(0.0, d.dot(sol_dir)), 8.0)
			var cor: Color = cores[i]
			if sy > -0.01:
				cor = cor.linear_interpolate(Color("#F4FCFF"), perto * 0.7)
			cor.a = 1.0
			c.append(cor)
	var nf := faixas.size()
	for j in lados:
		for i in nf - 1:
			var a = j * nf + i
			var b = a + nf
			idx.append_array(PoolIntArray([a, b, a + 1, a + 1, b, b + 1]))
	# nuvens fofas: bolas brancas juntas, com a barriga azulada
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 16:
		var az := rng.randf_range(-PI, PI)
		if abs(az + sol_az) < 0.3:
			az += 0.6                          # nao tampa o sol
		var alt := rng.randf_range(0.07, 0.34)
		var base := Vector3(sin(az) * cos(alt), sin(alt), -cos(az) * cos(alt)) * (r * 0.92)
		var lado := Vector3(cos(az), 0, sin(az))
		var tam := rng.randf_range(1.0, 2.0)
		var nb: int = 5 + k % 3
		for b in nb:
			var m: float = b - (nb - 1) * 0.5
			var o = lado * m * tam * 0.5 + Vector3(0, (1.0 - abs(m) * 0.36) * tam * 0.3, 0)
			var rb: float = tam * (0.6 - abs(m) * 0.09)
			var esf := _esfera(rb, 5, 10)
			var bv: PoolVector3Array = esf[0]
			var bi: PoolIntArray = esf[3]
			var ini := v.size()
			for q in bv.size():
				var pq: Vector3 = bv[q]
				if pq.y < 0.0:
					pq.y *= 0.4                # barriga reta
				v.append(base + o + pq)
				n.append(Vector3.UP)
				var cc := Color("#C9E4FA").linear_interpolate(Color("#FFFFFF"), clamp(pq.y / rb * 1.6 + 0.55, 0.0, 1.0))
				cc.a = 0.0
				c.append(cc)
			for q in bi.size():
				idx.append(ini + bi[q])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sm := ShaderMaterial.new()
	sm.shader = Shader.new()
	sm.shader.code = SHADER_CEU
	var mi := _mi(ceu, malha, sm)
	mi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	# o sol: disco claro e um halo que soma luz
	var hv := PoolVector3Array()
	var hc := PoolColorArray()
	var hi := PoolIntArray()
	var lado1 := sol_dir.cross(Vector3.UP).normalized()
	var lado2 := sol_dir.cross(lado1).normalized()
	var centro := sol_dir * (r * 0.9)
	var seg := _q(28, 12)
	# disco e halo em aneis: (raio de dentro, raio de fora, cor); o alfa some para fora
	var aneis := [[0.0, 0.85, Color(1.0, 1.0, 0.92, 1.0), Color(1.0, 0.98, 0.86, 1.0)],
		[0.85, 1.0, Color(1.0, 0.98, 0.86, 1.0), Color(1.0, 0.95, 0.7, 0.6)],
		[1.0, 2.4, Color(1.0, 0.95, 0.7, 0.6), Color(1.0, 0.96, 0.8, 0.16)],
		[2.4, 5.5, Color(1.0, 0.96, 0.8, 0.16), Color(1.0, 1.0, 1.0, 0.0)]]
	for an in aneis:
		var ini := hv.size()
		for j in seg + 1:
			var a = TAU * j / seg
			var dd: Vector3 = lado1 * cos(a) + lado2 * sin(a)
			hv.append(centro + dd * float(an[0]))
			hc.append(an[2])
			hv.append(centro + dd * float(an[1]))
			hc.append(an[3])
		for j in seg:
			var a = ini + j * 2
			hi.append_array(PoolIntArray([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = hv
	arr2[Mesh.ARRAY_COLOR] = hc
	arr2[Mesh.ARRAY_INDEX] = hi
	var malha2 := ArrayMesh.new()
	malha2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
	var sh := ShaderMaterial.new()
	sh.shader = Shader.new()
	sh.shader.code = SHADER_HALO
	var mh := _mi(ceu, malha2, sh)
	mh.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
	mh.extra_cull_margin = 16384.0


func _particulas(cor: Color, qtd: int, vida: float, vel: float, tam: float) -> CPUParticles:
	var p := CPUParticles.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = qtd
	p.lifetime = vida
	p.local_coords = false
	var qm := QuadMesh.new()
	qm.size = Vector2(tam, tam)
	qm.material = mat_cena_tex.particula
	p.mesh = qm
	p.direction = Vector3(0, 1, 0)
	p.spread = 60.0
	p.gravity = Vector3(0, -7.0, 0)
	p.initial_velocity = vel
	p.initial_velocity_random = 0.5
	p.scale_amount_random = 0.5
	p.color = cor
	_sem_sombra(p)
	add_child(p)
	return p


func _arco(meia: float, c1: Color, c2: Color) -> void:
	for lado in [-1, 1]:
		var x = lado * (meia + 0.35)
		for i in 7:
			_mb_add(_cilindro(0.11, 0.11, 0.5, 10, i == 0 or i == 6), _xf(Vector3(x, 0.25 + i * 0.5, 0)), c1 if i % 2 == 0 else c2)
		_mb_add(_cilindro(0.2, 0.22, 0.18, 10), _xf(Vector3(x, 0.09, 0)), Color("#6B4A2E"))
	_mb_add(_caixa(Vector3(meia * 2.0 + 1.1, 0.78, 0.14)), _xf(Vector3(0, 3.15, 0)), c1)
	_mb_add(_caixa(Vector3(meia * 2.0 + 0.9, 0.58, 0.16)), _xf(Vector3(0, 3.15, 0)), c2)
	for i in 14:
		_mb_add(_prisma(Vector3(0.36, 0.26, 0.03)), _xf(Vector3(-meia - 0.2 + i * (meia * 2.0 + 0.4) / 13.0, 2.62, 0), Vector3(0, 0, PI)),
			CORES_BANDEIRA[i % CORES_BANDEIRA.size()])


func _faixa_arco(pai: Spatial, txt: String, z: float, meia: float) -> void:
	for lado in [1, -1]:
		var r := _rotulo3d(txt, 96, 0, 0.0062, C_TINTA)
		r.translation = Vector3(0, 3.15, z + 0.09 * lado)
		if lado < 0:
			r.rotation.y = PI
		pai.add_child(r)


func _posicionar_chegada() -> void:
	arco_chegada.translation = Vector3(0, 0, -dist)
	for pl in placas:
		pl[1].visible = int(pl[0]) < int(dist)


## um pedaco do arraial entre za e zb (za > zb)
func _montar_pedaco(za: float, zb: float, meia: float, nb: int) -> void:
	var xc := meia + 0.32           # cerca
	var xb := meia + 3.4            # barracas
	_mb_ini()
	_blobs_ped = []
	var lamp_v := []                # lampadas (sem luz: brilham sozinhas)
	# cerca dos dois lados: mourao redondo com a ponta de bola e duas tabuas
	for lado in [-1, 1]:
		var z := za
		while z > zb:
			_mb_add(_torno([Vector2(0.055, 0.0), Vector2(0.05, 0.72), Vector2(0.05, 0.72), Vector2(0, 0.72)], 6, 0.0, true), _xf(Vector3(lado * xc, 0, z)), Color("#C98546"))
			_mb_add(_bola(0.06, 2, 6), _xf(Vector3(lado * xc, 0.74, z)), Color("#FFD23F") if int(abs(z) / 2.0) % 2 == 0 else Color("#F2384A"))
			z -= 2.0
		var comp := za - zb
		for h in [0.3, 0.58]:
			_mb_add(_caixa(Vector3(0.05, 0.09, comp)), _xf(Vector3(lado * xc, h, (za + zb) * 0.5)), Color("#EBAE68"))
	# bandeirinhas atravessando a pista, presas em postes
	var z2 := ceil(za / 6.0) * 6.0
	while z2 > zb:
		if z2 < za:
			for lado in [-1, 1]:
				_mb_add(_cilindro(0.06, 0.07, 3.6, 6), _xf(Vector3(lado * (meia + 0.75), 1.8, z2)), Color("#8A5A35"))
			var n := 17
			var pts := []
			for i in n + 1:
				var u := float(i) / n
				var x = lerp(-(meia + 0.75), meia + 0.75, u)
				var y = 3.45 - 0.55 * (1.0 - pow(2.0 * u - 1.0, 2.0))
				pts.append(Vector3(x, y, z2))
				if i < n:
					var cor: Color = CORES_BANDEIRA[(i + int(abs(z2))) % CORES_BANDEIRA.size()]
					_mb_add(_prisma(Vector3(0.3, 0.34, 0.012)), _xf(Vector3(x + (meia + 0.75) / n, y - 0.2, z2), Vector3(0, 0, PI)), cor)
			var corda := []
			for i in range(0, pts.size(), 2):
				corda.append(pts[i])
			if pts.size() % 2 == 0:
				corda.append(pts[pts.size() - 1])
			_mb_add(_tubo(corda, 0.012, 4), Transform(), Color("#5A4636"))
			# varal de lampadas do lado
			for lado in [-1, 1]:
				var pl := []
				for i in 11:
					var u := float(i) / 10.0
					var zz = z2 - 6.0 * u
					var y = 3.1 - 0.4 * (1.0 - pow(2.0 * u - 1.0, 2.0))
					if i % 2 == 0:
						pl.append(Vector3(lado * (meia + 0.75), y, zz))
					if i > 0 and i < 10:
						lamp_v.append([Vector3(lado * (meia + 0.75), y - 0.1, zz), [Color("#FFE27A"), Color("#FFB347"), Color("#FF7A7A"), Color("#8FE3FF")][i % 4]])
				if z2 - 6.0 > zb - 6.0:
					_mb_add(_tubo(pl, 0.01, 4), Transform(), Color("#3E3226"))
		z2 -= 6.0
	# barracas e arvores
	var zbar := ceil(za / 12.0) * 12.0 - 4.0
	var i_b := nb
	while zbar > zb:
		if zbar < za and zbar < 6.0:
			for lado in [-1, 1]:
				_barraca(Vector3(lado * xb, 0, zbar + lado * 3.0), lado, i_b)
				i_b += 1
		zbar -= 12.0
	var zar := ceil(za / 8.0) * 8.0
	while zar > zb:
		if zar < za:
			var lado := 1 if int(zar / 8.0) % 2 == 0 else -1
			_arvore(Vector3(lado * rand_range(meia + 6.5, meia + 9.0), 0, zar + rand_range(-2, 2)))
			_arvore(Vector3(-lado * rand_range(meia + 10.0, meia + 14.0), 0, zar + rand_range(-3, 3)))
		zar -= 8.0
	# moitas, pedras e flores na grama (low-poly)
	var zm := za - rand_range(0.5, 2.0)
	while zm > zb:
		for lado in [-1, 1]:
			var x: float = lado * rand_range(meia + 4.8, meia + 15.0)
			if abs(fmod(abs(zm) + 4.0, 12.0) - 6.0) > 4.5 and abs(x) < meia + 6.0:
				continue                  # nao entra nas barracas
			var p := Vector3(x, 0, zm + rand_range(-1.0, 1.0))
			var r := randf()
			if r < 0.45:
				_moita(p, rand_range(0.7, 1.2))
			elif r < 0.75:
				var e := rand_range(0.25, 0.55)
				_mb_add(_esfera(1.0, 6, 10), _xf(p + Vector3(0, e * 0.25, 0), Vector3(rand_range(-0.4, 0.4), randf() * TAU, 0), Vector3(e * 1.3, e * 0.7, e)),
					Color("#BDB8D2").darkened(rand_range(0.0, 0.12)))
			else:
				_flores(p)
		zm -= rand_range(2.2, 3.6)
	# fogueira
	for fz in [-2.0, -38.0, -76.0, -114.0]:
		if fz <= za and fz > zb:
			var lado := -1 if int(abs(fz)) % 4 == 2 else 1
			_fogueira(Vector3(lado * (meia + 1.9), 0, fz - 3.0))
	_mi(cenario, _mb_fim(), mat_cena)
	# sombras redondas e macias das arvores e moitas
	if not _blobs_ped.empty():
		_mb_ini()
		for bl in _blobs_ped:
			var rb: float = bl[1]
			_mb_add(_plano(rb * 2.0, rb * 2.0), _xf(bl[0] + Vector3(0, 0.03, 0)), Color.white)
		_sem_sombra(_mi(cenario, _mb_fim(), mat_sombra))
	# lampadas
	_mb_ini()
	for l in lamp_v:
		_mb_add(_bola(0.058, 2, 5), _xf(l[0]), l[1])
	_sem_sombra(_mi(cenario, _mb_fim(), mat_fogo))
	# torcida atras da cerca
	_torcida(za, zb, meia)


func _barraca(pos: Vector3, lado: int, k: int) -> void:
	var bs := Basis(Vector3(0, -lado * PI / 2.0, 0))
	var paletas := [[Color("#E53935"), Color("#FFFFFF")], [Color("#2F7DE1"), Color("#FFFFFF")], [Color("#3BB54A"), Color("#FFD23F")],
		[Color("#FF8A1F"), Color("#FFF2C2")], [Color("#B07CFF"), Color("#FFFFFF")]]
	var pal: Array = paletas[k % paletas.size()]
	var madeira := Color("#E3A35F")
	var partes := [
		[_caixa(Vector3(2.4, 0.95, 0.7)), Vector3(0, 0.475, 0.25), Vector3.ZERO, madeira],
		[_caixa(Vector3(2.44, 0.42, 0.03)), Vector3(0, 0.6, 0.61), Vector3.ZERO, pal[0]],
		[_caixa(Vector3(2.4, 2.2, 0.08)), Vector3(0, 1.1, -0.45), Vector3.ZERO, madeira.lightened(0.15)],
		[_caixa(Vector3(1.7, 0.46, 0.07)), Vector3(0, 2.86, 0.62), Vector3.ZERO, Color("#FFF6E0")],
		[_caixa(Vector3(1.8, 0.54, 0.05)), Vector3(0, 2.86, 0.6), Vector3.ZERO, pal[0]],
	]
	for p in partes:
		_mb_add(p[0], Transform(bs, pos) * _xf(p[1], p[2]), p[3])
	for px in [-1.15, 1.15]:
		for pz in [0.58, -0.45]:
			_mb_add(_torno([Vector2(0.05, -1.25), Vector2(0.05, 1.25)], 5, 0.0, true), Transform(bs, pos) * _xf(Vector3(px, 1.25, pz)), madeira.darkened(0.2))
	# telhado listrado
	for i in 8:
		var x = -1.2 + 0.15 + i * 0.3
		_mb_add(_caixa(Vector3(0.3, 0.04, 1.4)), Transform(bs, pos) * _xf(Vector3(x, 2.45, 0.08), Vector3(0.28, 0, 0)), pal[i % 2])
	for i in 10:
		var x = -1.2 + 0.12 + i * 0.24
		_mb_add(_prisma(Vector3(0.24, 0.18, 0.02)), Transform(bs, pos) * _xf(Vector3(x, 2.17, 0.79), Vector3(0, 0, PI)), pal[(i + 1) % 2])
	# coisas no balcao
	for i in 5:
		var cor: Color = [Color("#FFF2C2"), Color("#E53935"), Color("#FFD23F"), Color("#8A5A35"), Color("#FF8FB8")][(i + k) % 5]
		_mb_add(_bola(0.11, 3, 7), Transform(bs, pos) * _xf(Vector3(-0.9 + i * 0.45, 1.02, 0.3), Vector3.ZERO, Vector3(1, 0.8, 1)), cor)
	var r := _rotulo3d(BARRACAS[k % BARRACAS.size()], 48, 0, 0.0042, C_TINTA)
	r.transform = Transform(bs, pos) * Transform(Basis(), Vector3(0, 2.86, 0.665))
	cenario.add_child(r)


## moita: bolotas facetadas, as vezes com frutinhas
func _moita(p: Vector3, e: float) -> void:
	var verdes := [Color("#3DB548"), Color("#4FC650"), Color("#36A845"), Color("#62D15A")]
	for k in 3:
		var a := randf() * TAU
		var d := rand_range(0.0, 0.4) * e
		var r := rand_range(0.32, 0.5) * e
		_mb_add(_esfera(r, 5, 8), _xf(p + Vector3(cos(a) * d, r * 0.75, sin(a) * d), Vector3.ZERO, Vector3(1.0, 0.85, 1.0)),
			verdes[randi() % verdes.size()])
	if randf() < 0.45:
		var fruta: Color = [Color("#FF4F5E"), Color("#FFC233"), Color("#B46BFF")][randi() % 3]
		for k in 4:
			var a := randf() * TAU
			_mb_add(_bola(0.065 * e, 2, 5), _xf(p + Vector3(cos(a) * 0.4 * e, rand_range(0.45, 0.7) * e, sin(a) * 0.4 * e)), fruta)
	_blobs_ped.append([p, 0.75 * e])


## tufo de flores: talinhos e petalas (chapas) coloridas
func _flores(p: Vector3) -> void:
	var cor: Color = [Color("#FFE15A"), Color("#FFFFFF"), Color("#FF7AA8"), Color("#FF8A3D"), Color("#B07CFF")][randi() % 5]
	for k in 3:
		var a := randf() * TAU
		var q := p + Vector3(cos(a), 0, sin(a)) * rand_range(0.0, 0.3)
		var h := rand_range(0.18, 0.32)
		_mb_add(_torno([Vector2(0.012, 0.0), Vector2(0.008, h)], 3, 0.0, true), _xf(q), Color("#4FB43C"))
		_mb_add(_torno([Vector2(0, -0.01), Vector2(0.07, 0.0), Vector2(0.074, 0.012), Vector2(0, 0.02)], 6, randf(), true),
			_xf(q + Vector3(0, h, 0)), cor)
		_mb_add(_bola(0.024, 2, 5), _xf(q + Vector3(0, h + 0.02, 0), Vector3.ZERO, Vector3(1, 0.5, 1)), Color("#FFB627"))


## arvore de copa redonda e lisa (bolas juntas, mais clara em cima)
func _arvore(pos: Vector3) -> void:
	var h := rand_range(1.5, 2.2)
	_mb_add(_torno([Vector2(0.22, 0), Vector2(0.16, 0.25), Vector2(0.13, h)], 8, randf()), _xf(pos), Color("#A0663A"))
	var verde := Color("#43BB45").lightened(rand_range(-0.04, 0.1))
	var bolas := [[Vector3(0, h + 0.5, 0), 1.0], [Vector3(-0.62, h + 0.25, 0.2), 0.72], [Vector3(0.6, h + 0.3, 0.05), 0.74],
		[Vector3(0.1, h + 1.1, -0.04), 0.64]]
	for i in bolas.size():
		var bb: Array = bolas[i]
		var c := verde
		if i == bolas.size() - 1:
			c = verde.lightened(0.1)
		elif i > 0:
			c = verde.darkened(0.06)
		_mb_add(_esfera(float(bb[1]) * rand_range(0.92, 1.08), 5, 9), _xf(pos + bb[0]), c)
	_blobs_ped.append([pos, 1.35])


func _fogueira(pos: Vector3) -> void:
	for i in 8:
		var a = TAU * i / 8.0
		_mb_add(_esfera(0.13, 4, 7), _xf(pos + Vector3(cos(a) * 0.5, 0.06, sin(a) * 0.5), Vector3.ZERO, Vector3(1, 0.7, 1)), Color("#8C8C8C"))
	for i in 4:
		var a = TAU * i / 4.0 + 0.4
		_mb_add(_cilindro(0.07, 0.07, 0.9, 6), _xf(pos + Vector3(cos(a) * 0.12, 0.3, sin(a) * 0.12), Vector3(0, -a, 0.55)), Color("#6B4223"))
	var fogo := Spatial.new()
	cenario.add_child(fogo)
	fogo.translation = pos + Vector3(0, 0.15, 0)
	var mb_ant := [_mv, _mn, _mc, _muv, _mix]
	_mb_ini()
	_mb_add(_cilindro(0.34, 0.0, 1.0, 7), _xf(Vector3(0, 0.5, 0)), Color("#FF6A1F"))
	_mb_add(_cilindro(0.22, 0.0, 0.8, 7), _xf(Vector3(0.06, 0.42, 0.06)), Color("#FFB627"))
	_mb_add(_cilindro(0.12, 0.0, 0.55, 6), _xf(Vector3(-0.04, 0.3, 0.02)), Color("#FFF1A8"))
	_sem_sombra(_mi(fogo, _mb_fim(), mat_fogo))
	_mv = mb_ant[0]
	_mn = mb_ant[1]
	_mc = mb_ant[2]
	_muv = mb_ant[3]
	_mix = mb_ant[4]
	chamas.append(fogo)
	var fa := CPUParticles.new()
	fa.amount = 10
	fa.lifetime = 1.2
	var qm := QuadMesh.new()
	qm.size = Vector2(0.06, 0.06)
	qm.material = mat_cena_tex.particula
	fa.mesh = qm
	fa.direction = Vector3(0, 1, 0)
	fa.spread = 20.0
	fa.gravity = Vector3(0, 0.6, 0)
	fa.initial_velocity = 1.2
	fa.color = Color(1.0, 0.7, 0.3, 1.0)
	fa.translation = pos + Vector3(0, 0.8, 0)
	_sem_sombra(fa)
	cenario.add_child(fa)


func _torcida(za: float, zb: float, meia: float) -> void:
	var cores_cam := [Color("#FF4A4A"), Color("#3A8DFF"), Color("#FFD23F"), Color("#3BD16F"), Color("#FF8A1F"), Color("#B07CFF"), Color("#FF6FAE"), Color("#22C7C7")]
	var peles := [Color("#F1C27D"), Color("#E0A47A"), Color("#C68642"), Color("#8D5524"), Color("#FFDBB4")]
	var dens: float = perfil.torcida
	var xs := []
	for lado in [-1, 1]:
		var z := za - rand_range(0.2, 1.0)
		while z > zb:
			if randf() < 0.88 * min(1.0, dens):
				var e := rand_range(0.85, 1.15) if randf() > 0.22 else rand_range(0.66, 0.76)   # tem crianca tambem
				xs.append([Vector3(lado * (meia + rand_range(0.85, 1.35)), 0, z), e])
				if randf() < 0.45 * dens:
					xs.append([Vector3(lado * (meia + rand_range(1.6, 2.1)), 0, z + rand_range(-0.4, 0.4)), rand_range(0.95, 1.2)])
				if dens > 1.0 and randf() < (dens - 1.0) * 1.5:
					xs.append([Vector3(lado * (meia + rand_range(2.4, 2.9)), 0, z + rand_range(-0.4, 0.4)), rand_range(1.0, 1.25)])
			z -= rand_range(0.7, 1.25)
	if xs.empty():
		return
	if not _malhas.has("pessoa_corpo"):
		# bonequinhos redondos e lisos; a cor de cada um vem da instancia
		# (camisa, pele, chapeu) e o alfa da cor marca o que abana
		# (poucos lados: com a luz suave ja ficam redondos e a TV Box aguenta muita gente)
		var sem := Color(1, 1, 1, 0)      # alfa 0: parado; alfa 1: braco que abana
		_mb_ini()
		_mb_add(_torno([Vector2(0, 0.18), Vector2(0.16, 0.18), Vector2(0.2, 0.32), Vector2(0.2, 0.5), Vector2(0.15, 0.7), Vector2(0, 0.77)], 8, 0.0, true),
			Transform(), sem)
		for lado in [-1, 1]:
			_mb_add(_torno([Vector2(0.06, 0.0), Vector2(0.066, 0.24)], 5, 0.0, true), _xf(Vector3(lado * 0.085, 0, 0)), Color(0.42, 0.45, 0.62, 0))
			_mb_add(_torno([Vector2(0.055, 0.0), Vector2(0.048, 0.4)], 5, 0.0, true), _xf(Vector3(lado * 0.15, 0.64, 0.02), Vector3(0.12, 0, -lado * 0.45)),
				Color.white)
		_malhas["pessoa_corpo"] = _mb_fim()
		# cabeca: o cabelo e pintado nos pontos de cima e de tras da mesma bola
		_mb_ini()
		var ini := _mv.size()
		_mb_add(_bola(0.17, 4, 9), _xf(Vector3(0, 0.94, 0)), sem)
		for q in range(ini, _mv.size()):
			var nq: Vector3 = _mn[q]
			if nq.y > 0.45 or (nq.z < -0.25 and nq.y > -0.45):
				_mc[q] = Color(0.32, 0.21, 0.16, 0)
		for lado in [-1, 1]:
			_mb_add(_bola(0.024, 2, 4), _xf(Vector3(lado * 0.058, 0.955, 0.16), Vector3.ZERO, Vector3(1.0, 1.4, 0.6)), Color(0.12, 0.08, 0.1, 0))
			_mb_add(_bola(0.056, 2, 5), _xf(Vector3(lado * 0.3, 1.02, 0.1)), Color.white)
		_malhas["pessoa_cabeca"] = _mb_fim()
		_mb_ini()
		var bch := Vector3(-0.12, 0, 0)
		_mb_add(_torno([Vector2(0, 0), Vector2(0.28, 0), Vector2(0.3, 0.024), Vector2(0, 0.014)], 10, 0.0, true),
			_xf(Vector3(0, 1.03, -0.01), bch), Color(1, 1, 1, 0))
		_mb_add(_torno([Vector2(0.15, 0.0), Vector2(0.14, 0.1), Vector2(0, 0.135)], 8, 0.0, true), _xf(Vector3(0, 1.035, -0.01), bch), Color(1, 1, 1, 0))
		_malhas["pessoa_chapeu"] = _mb_fim()
		_mb_ini()
		_mb_add(_plano(0.62, 0.62), _xf(Vector3(0, 0.025, 0)), Color.white)
		_malhas["pessoa_sombra"] = _mb_fim()
		var sh := Shader.new()
		sh.code = SHADER_TORCIDA
		_malhas["mat_torcida"] = ShaderMaterial.new()
		_malhas["mat_torcida"].shader = sh
	var com_chapeu := []
	for i in xs.size():
		if (i * 5 + int(abs(xs[i][0].z) * 7.0)) % 5 < 2:
			com_chapeu.append(xs[i])
	for parte in ["pessoa_sombra", "pessoa_corpo", "pessoa_cabeca", "pessoa_chapeu"]:
		var lista: Array = com_chapeu if parte == "pessoa_chapeu" else xs
		if lista.empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.color_format = MultiMesh.COLOR_8BIT
		mm.mesh = _malhas[parte]
		mm.instance_count = lista.size()
		for i in lista.size():
			var p: Vector3 = lista[i][0]
			var e: float = lista[i][1]
			var rs := RandomNumberGenerator.new()
			rs.seed = int(abs(p.z) * 1000.0) + int(abs(p.x) * 100.0)
			var rot := -sign(p.x) * PI / 2.0 + rs.randf_range(-0.3, 0.3)
			mm.set_instance_transform(i, Transform(Basis(Vector3(0, rot, 0)).scaled(Vector3.ONE * e), p))
			var cor: Color
			if parte == "pessoa_corpo":
				cor = cores_cam[(i * 7 + int(abs(p.z) * 3.0)) % cores_cam.size()]
			elif parte == "pessoa_cabeca":
				cor = peles[(i * 3 + int(abs(p.z))) % peles.size()]
			else:
				cor = Color("#FFD45C").linear_interpolate(Color("#FFE89A"), rs.randf())
			mm.set_instance_color(i, cor)
		var mmi := MultiMeshInstance.new()
		mmi.multimesh = mm
		mmi.material_override = mat_sombra if parte == "pessoa_sombra" else _malhas.mat_torcida
		mmi.cast_shadow = GeometryInstance.SHADOW_CASTING_SETTING_OFF
		cenario.add_child(mmi)


## fardo de feno, poca de lama e milho (a malha e montada uma vez so)
func _montar_malhas_obst() -> void:
	# fardo de feno de quinas chanfradas, sulcos da palha prensada (forma de
	# verdade, sem textura), dois barbantes e fiapos por cima
	_mb_ini()
	var secao := [Vector2(-0.36, 0.06), Vector2(-0.3, 0.0), Vector2(0.3, 0.0), Vector2(0.36, 0.06), Vector2(0.36, 0.49),
		Vector2(0.3, 0.55), Vector2(-0.3, 0.55), Vector2(-0.36, 0.49)]
	_mb_add(_chapa(secao, 1.0), _xf(Vector3.ZERO, Vector3(0, PI / 2, 0)), Color("#F7C948"))
	var secao_b := []
	for q in secao:
		secao_b.append(Vector2(q.x * 1.04, (q.y - 0.275) * 1.035 + 0.275))
	for x in [-0.27, 0.27]:
		_mb_add(_chapa(secao_b, 0.045), _xf(Vector3(x, 0, 0), Vector3(0, PI / 2, 0)), Color("#C0612B"))
	for lado in [-1, 1]:
		for i in 4:
			_mb_add(_caixa(Vector3(0.94, 0.014, 0.01)), _xf(Vector3(0, 0.12 + i * 0.1, lado * 0.362)), Color("#E3AE2F"))
	for i in 6:
		var p := Vector3(rand_range(-0.42, 0.42), 0.55, rand_range(-0.26, 0.26))
		_mb_add(_cilindro(0.022, 0.0, 0.11, 5), _xf(p + Vector3(0, 0.035, 0), Vector3(rand_range(-0.6, 0.6), 0, rand_range(-0.6, 0.6))), Color("#FFE27A"))
	_malhas["feno"] = _mb_fim(true)
	# lama: poca torta, mais escura no meio, com bolhas
	var v := PoolVector3Array()
	var n := PoolVector3Array()
	var uv := PoolVector2Array()
	var idx := PoolIntArray()
	v.append(Vector3.ZERO)
	n.append(Vector3.UP)
	uv.append(Vector2.ZERO)
	var lados := 24
	for i in lados:
		var a = TAU * i / lados
		var r = 1.0 + 0.13 * sin(3.0 * a + 0.5) + 0.08 * cos(5.0 * a)
		v.append(Vector3(sin(a) * r * 0.58, 0, cos(a) * r * LAMA_MEIO))
		n.append(Vector3.UP)
		uv.append(Vector2.ZERO)
	for i in lados:
		idx.append(0)
		idx.append(1 + i)
		idx.append(1 + (i + 1) % lados)
	_mb_ini()
	var lama := [v, n, uv, idx]
	_mb_add(lama, _xf(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.08, 1, 1.08)), Color("#A67444"))
	_mb_add(lama, _xf(Vector3(0, 0.006, 0)), Color("#6B4426"))
	_mb_add(lama, _xf(Vector3(0.05, 0.012, -0.05), Vector3.ZERO, Vector3(0.55, 1, 0.5)), Color("#5A361E"))
	_mb_add(lama, _xf(Vector3(-0.15, 0.016, 0.2), Vector3.ZERO, Vector3(0.2, 1, 0.12)), Color("#C9A27A"))
	for i in 5:
		_mb_add(_esfera(0.045, 4, 6), _xf(Vector3(rand_range(-0.3, 0.3), 0.0, rand_range(-0.45, 0.45)), Vector3.ZERO, Vector3(1, 0.5, 1)), Color("#7A5030"))
	var ml: ShaderMaterial = mat_boneco.duplicate()
	ml.next_pass = null
	_malhas["mat_lama"] = ml
	_malhas["lama"] = _mb_fim()
	# milho com palha verde
	_mb_ini()
	_mb_add(_esfera(0.075, 8, 10), _xf(Vector3(0, 0.0, 0), Vector3(0, 0, 0.35), Vector3(1, 2.0, 1)), Color("#FFD23F"))
	for i in 3:
		_mb_add(_bola(0.022, 2, 5), _xf(Vector3(-0.035 * 0.35, -0.06 + i * 0.05, 0.066), Vector3.ZERO, Vector3(1.3, 0.8, 0.6)), Color("#FFE680"))
	for i in 3:
		var a = TAU * i / 3.0
		_mb_add(_esfera(0.05, 5, 8), _xf(Vector3(cos(a) * 0.05 + 0.04, -0.1, sin(a) * 0.05), Vector3(sin(a) * 0.5, 0, 0.35 - cos(a) * 0.5), Vector3(0.55, 1.8, 0.35)), Color("#5DBB3F"))
	_malhas["milho"] = _mb_fim(true)


func _atualizar_cenario(delta: float) -> void:
	for i in chamas.size():
		var f: Spatial = chamas[i]
		var s := 1.0 + sin(t * 13.0 + i * 2.0) * 0.08 + sin(t * 21.0 + i) * 0.06
		f.scale = Vector3(1.0 + sin(t * 9.0 + i) * 0.05, s, 1.0 + cos(t * 11.0 + i) * 0.05)
		f.rotation.y = t * 0.8 + i

# =============================================================================
#  2D: FERRAMENTAS DE DESENHO (placar e telas por cima do 3D)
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


func _elipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, cor: Color) -> void:
	_poly(ci, _pts_elipse(c, rx, ry), cor)


func _elipse_b(ci: CanvasItem, c: Vector2, rx: float, ry: float, cor: Color, w: float, borda: Color = C_TINTA) -> void:
	_elipse(ci, c, rx + w, ry + w, borda)
	_elipse(ci, c, rx, ry, cor)


func _circ(ci: CanvasItem, c: Vector2, r: float, cor: Color) -> void:
	_elipse(ci, c, r, r, cor)


func _pts_estrela(c: Vector2, r1: float, r2: float, pontas: int = 5, rot: float = -PI / 2) -> PoolVector2Array:
	var p := PoolVector2Array()
	for k in pontas * 2:
		var r = r1 if k % 2 == 0 else r2
		var a = rot + PI * k / pontas
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p


func _linha(ci: CanvasItem, a: Vector2, b: Vector2, cor: Color, w: float) -> void:
	ci.draw_line(a, b, cor, w, AA)
	_circ(ci, a, w * 0.5, cor)
	_circ(ci, b, w * 0.5, cor)


func _pts_chanfro(r: Rect2, c: float) -> PoolVector2Array:
	c = clamp(c, 0.0, min(r.size.x, r.size.y) * 0.5)
	return PoolVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c),
		Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y), Vector2(r.position.x + c, r.end.y),
		Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)])


## painel de quinas cortadas com volume: sombra, espessura escura e o lado
## colorido embaixo, borda grossa e um brilho em cima
func _painel(ci: CanvasItem, r: Rect2, cor: Color, borda: Color = C_TINTA, w: int = 6, raio: int = 30, sombra: float = 10.0) -> void:
	var ch := raio * 0.72
	if sombra > 0.0:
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


func _txt(ci: CanvasItem, nome: String, tam: int, pos: Vector2, s: String, cor: Color, alinh: int = 0, contorno: int = 0) -> void:
	var f := _f(nome, tam, contorno)
	var x := pos.x
	if alinh != -1:
		var w := f.get_string_size(s).x
		x -= w if alinh == 1 else w * 0.5
	ci.draw_string(f, Vector2(x, pos.y + tam * 0.36), s, cor)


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


func _cabe(nome: String, tam: int, s: String, larg_max: float) -> int:
	var tt := tam
	while tt > 16 and _larg(nome, tt, s) > larg_max:
		tt -= 2
	return tt


## icones simples para os cartoes e o placar
func _icone_milho(ci: CanvasItem, c: Vector2, s: float) -> void:
	_poly(ci, PoolVector2Array([c + Vector2(-6, 30) * s, c + Vector2(-34, -6) * s, c + Vector2(-8, 12) * s]), Color("#5DBB3F"))
	_poly(ci, PoolVector2Array([c + Vector2(6, 30) * s, c + Vector2(34, -6) * s, c + Vector2(8, 12) * s]), Color("#4CA035"))
	_elipse_b(ci, c + Vector2(0, -10) * s, 17 * s, 36 * s, C_AMARELO, 4.0 * s)
	for j in 4:
		for i in 2:
			_circ(ci, c + Vector2(-6 + i * 12, -32 + j * 13) * s, 4.5 * s, Color("#FFE680"))


func _icone_feno(ci: CanvasItem, c: Vector2, s: float) -> void:
	var r := Rect2(c + Vector2(-60, -40) * s, Vector2(120, 80) * s)
	_painel(ci, r, Color("#F4D27A"), C_TINTA, int(5 * s), int(10 * s), 0.0)
	for i in 6:
		ci.draw_line(r.position + Vector2(10 + i * 19, 12) * s, r.position + Vector2(20 + i * 19, 68) * s, Color("#D8A84A"), 3.0 * s, AA)
	for x in [-30, 30]:
		ci.draw_rect(Rect2(c + Vector2(x - 3, -40) * s, Vector2(6, 80) * s), Color("#9A6235"))


func _icone_saco(ci: CanvasItem, c: Vector2, s: float, expr: String = "feliz") -> void:
	# saco
	_poly(ci, PoolVector2Array([c + Vector2(-44, -70) * s, c + Vector2(44, -70) * s, c + Vector2(52, -10) * s,
		c + Vector2(40, 0) * s, c + Vector2(-40, 0) * s, c + Vector2(-52, -10) * s]), C_TINTA)
	_poly(ci, PoolVector2Array([c + Vector2(-39, -66) * s, c + Vector2(39, -66) * s, c + Vector2(46, -12) * s,
		c + Vector2(36, -5) * s, c + Vector2(-36, -5) * s, c + Vector2(-46, -12) * s]), C_SACO)
	ci.draw_rect(Rect2(c + Vector2(-40, -58) * s, Vector2(80, 7) * s), Color("#C8343F"))
	# corpo e cabeca
	_elipse_b(ci, c + Vector2(0, -90) * s, 34 * s, 26 * s, C_VERMELHO, 4 * s)
	_elipse_b(ci, c + Vector2(0, -132) * s, 32 * s, 31 * s, Color("#E8B48A"), 4 * s)
	_elipse_b(ci, c + Vector2(0, -158) * s, 56 * s, 9 * s, C_PALHA, 4 * s)
	_elipse_b(ci, c + Vector2(0, -170) * s, 26 * s, 16 * s, C_PALHA, 4 * s)
	if expr == "tonto":
		for lado in [-1, 1]:
			var o := c + Vector2(lado * 12, -134) * s
			_linha(ci, o + Vector2(-6, -6) * s, o + Vector2(6, 6) * s, C_TINTA, 4 * s)
			_linha(ci, o + Vector2(-6, 6) * s, o + Vector2(6, -6) * s, C_TINTA, 4 * s)
	else:
		for lado in [-1, 1]:
			_elipse(ci, c + Vector2(lado * 12, -135) * s, 5 * s, 7 * s, C_TINTA)
		ci.draw_arc(c + Vector2(0, -124) * s, 10 * s, 0.3, PI - 0.3, 10, C_TINTA, 3.5 * s, AA)


func _botao_arcade(ci: CanvasItem, c: Vector2, r: float, apertado: bool) -> void:
	_elipse_b(ci, c + Vector2(0, r * 0.25), r * 1.25, r * 0.55, Color("#3A3A48"), 4.0)
	var dy := r * (0.05 if apertado else 0.22)
	_elipse_b(ci, c + Vector2(0, r * 0.2 - dy), r, r * 0.45, Color("#B71C1C"), 4.0)
	ci.draw_rect(Rect2(c.x - r, c.y - dy - r * 0.1, r * 2.0, dy + r * 0.3), Color("#D32F2F"))
	_elipse_b(ci, c + Vector2(0, -dy - r * 0.1), r, r * 0.45, Color("#F44336"), 4.0)
	_elipse(ci, c + Vector2(-r * 0.35, -dy - r * 0.2), r * 0.25, r * 0.1, Color(1, 1, 1, 0.5))


func _seta(ci: CanvasItem, c: Vector2, lado: int, s: float, cor: Color) -> void:
	var p := PoolVector2Array([c + Vector2(lado * 34, 0) * s, c + Vector2(0, -30) * s, c + Vector2(0, -14) * s,
		c + Vector2(-lado * 30, -14) * s, c + Vector2(-lado * 30, 14) * s, c + Vector2(0, 14) * s, c + Vector2(0, 30) * s])
	var pb := PoolVector2Array()
	for q in p:
		pb.append(c + (q - c) * 1.18)
	_poly(ci, pb, C_TINTA)
	_poly(ci, p, cor)


# =============================================================================
#  2D: EFEITOS E PLACAR
# =============================================================================

func _d_efeitos(ci: Node2D) -> void:
	for p in part:
		var k: float = p.vida / p.dur
		var a: float = 1.0 - k * k
		match p.forma:
			"estrela":
				_poly(ci, _pts_estrela(p.pos, p.tam, p.tam * 0.45, 5, p.rot), _ca(p.cor, a))
			_:
				_circ(ci, p.pos, p.tam, _ca(p.cor, a))
	for f in fx:
		var c: Dictionary = corr[int(f.k)]
		var base := _tela(Vector3(float(c.x), 1.95 + float(c.y), -float(c.d)))
		if base.x < -900:
			continue
		var dt: float = t - float(f.t0)
		var k: float = dt / f.dur
		var s: float = 0.6 + 0.4 * min(1.0, dt / 0.1) + 0.2 * max(0.0, 1.0 - dt / 0.2)
		var a: float = 1.0 if k < 0.65 else 1.0 - (k - 0.65) / 0.35
		var pos: Vector2 = base + Vector2(0, -70.0 * ease(k, 0.5))
		ci.draw_set_transform(pos, 0.0, Vector2(s, s))
		_txt_fx(ci, "titulo", 50, Vector2.ZERO, f.txt, _ca(f.cor, a), _ca(C_TINTA, a), 5.0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


func _d_hud(ci: Node2D) -> void:
	if not estado in [CONTAGEM, CORRIDA, CHEGADA]:
		return
	# posicao
	var rp := Rect2(30, 24, 250, 150)
	var cor_pos: Color = [C_AMARELO, Color("#DDE3EA"), Color("#F0B27A"), C_CREME][posicao - 1]
	_painel(ci, rp, cor_pos)
	_txt(ci, "titulo", 78, rp.position + Vector2(rp.size.x * 0.5, 66), "%dº" % posicao, C_TINTA)
	_txt(ci, "forte", 24, rp.position + Vector2(rp.size.x * 0.5, 124), "LUGAR", C_TINTA)
	# milhos
	if cfg.desvios:
		var rm := Rect2(30, 196, 250, 92)
		_painel(ci, rm, C_CREME)
		_icone_milho(ci, rm.position + Vector2(62, 50), 0.85)
		_txt(ci, "titulo", 48, rm.position + Vector2(150, 46), str(milhos), C_TINTA)
	# barra do caminho
	var rb := Rect2(320, 34, 1180, 116)
	_painel(ci, rb, C_CREME)
	var x0 := rb.position.x + 80
	var x1 := rb.end.x - 80
	var yb := rb.position.y + 54
	ci.draw_line(Vector2(x0, yb), Vector2(x1, yb), Color("#D9C7A6"), 14.0, AA)
	var prog := clamp(float(corr[3].d) / dist, 0.0, 1.0)
	ci.draw_line(Vector2(x0, yb), Vector2(lerp(x0, x1, prog), yb), C_VERDE, 14.0, AA)
	_txt(ci, "forte", 20, Vector2(x0 - 40, yb), "0", Color("#8A6A55"))
	for i in 4:
		for j in 3:
			var cc = C_TINTA if (i + j) % 2 == 0 else C_BRANCO
			ci.draw_rect(Rect2(x1 + 22 + i * 10, yb - 34 + j * 10, 10, 10), cc)
	ci.draw_rect(Rect2(x1 + 18, yb - 36, 4, 60), C_TINTA)
	for k in [0, 1, 2, 3]:
		var c: Dictionary = corr[k]
		var px = lerp(x0, x1, clamp(float(c.d) / dist, 0.0, 1.0))
		var eu: bool = k == 3
		var r = 22.0 if eu else 15.0
		var yy = yb - (0.0 if eu else 26.0 - k * 4.0)
		_elipse_b(ci, Vector2(px, yy), r, r, c.camisa, 4.0)
		if eu:
			_txt(ci, "titulo", 18, Vector2(px, yy + 38), "VOCÊ", C_TINTA)
	_txt(ci, "forte", 20, Vector2(rb.end.x - 20, rb.position.y + 22), "%d m" % int(dist), Color("#8A6A55"), 1)
	# tempo e recorde
	var rt := Rect2(W - 390, 24, 360, 150)
	_painel(ci, rt, C_CREME)
	_txt(ci, "forte", 22, Vector2(rt.position.x + 30, 56), "TEMPO", Color("#8A6A55"), -1)
	var tt := t_corrida if estado != CHEGADA else tempo_final
	_txt(ci, "titulo", 56, Vector2(rt.position.x + 28, 104), "%.1f" % tt, C_TINTA, -1)
	var mt := melhor_tempo()
	_txt(ci, "forte", 22, Vector2(rt.end.x - 28, 150), "RECORDE %s" % ("%.1f s" % mt if mt > 0.0 else "---"), Color("#8A6A55"), 1)
	# dicas no comeco e se ficar parado
	var parado := estado == CORRIDA and t - _t_ultimo_aperto > INATIVO_AVISO
	var txt := ""
	if parado:
		txt = "PULE! PULE! PULE!" if tapete() else "APERTE O BOTÃO PARA PULAR!"
	elif estado == CORRIDA and t_corrida < 4.5:
		txt = "PULE SEM PARAR: VAI MAIS LONGE!" if tapete() else "APERTE QUANDO O SACO TOCAR O CHÃO!"
	elif estado == CORRIDA and cfg.desvios and t_corrida < 9.0:
		txt = "PARA OS LADOS: DESVIE DO FENO!"
	if txt != "":
		var a := 0.75 + 0.25 * sin(t * 6.0)
		var lw := _larg("titulo", 34, txt) + 70
		var rd := Rect2(W / 2.0 - lw * 0.5, H - 120, lw, 76)
		_painel(ci, rd, _ca(C_AMARELO, a), C_TINTA, 5, 38, 8.0)
		_txt(ci, "titulo", 34, rd.position + rd.size * 0.5, txt, C_TINTA)
		if txt.begins_with("PARA OS LADOS"):
			_seta(ci, Vector2(rd.position.x - 50, rd.position.y + 38), -1, 0.9, C_AMARELO)
			_seta(ci, Vector2(rd.end.x + 50, rd.position.y + 38), 1, 0.9, C_AMARELO)


# =============================================================================
#  2D: TELAS
# =============================================================================

func _d_tela(ci: Node2D) -> void:
	match estado:
		VITRINE:
			_tela_vitrine(ci)
		CONTAGEM:
			_tela_contagem(ci)
		CORRIDA:
			if t_estado < 0.8:
				var k := t_estado / 0.8
				_texto_grande(ci, "JÁ!", C_VERDE, 1.0 + k * 0.5, 1.0 - k, 330.0)
		FIM:
			_tela_fim(ci)
		APRENDER:
			_tela_aprender(ci)
	if not avisos.empty():
		var av = avisos[0]
		var dt: float = t - float(av.t0)
		var k: float = dt / av.dur
		var s: float = 0.5 + 0.5 * min(1.0, dt / 0.12) + 0.08 * sin(dt * 18.0) * max(0.0, 1.0 - dt * 2.0)
		var a := 1.0 if k < 0.75 else 1.0 - (k - 0.75) / 0.25
		var grande: bool = estado == CHEGADA
		ci.draw_set_transform(Vector2(W / 2.0, H - 260 if grande else 250), sin(t * 3.0) * 0.03, Vector2(s, s))   # na chegada vai embaixo: o rosto fica livre
		_txt_fx(ci, "titulo", 120 if grande else 64, Vector2.ZERO, av.txt, _ca(av.cor, a), _ca(C_TINTA, a), 8.0 if grande else 5.0)
		if av.sub != "":
			_txt_fx(ci, "titulo", 48, Vector2(0, 105), av.sub, _ca(C_BRANCO, a), _ca(C_TINTA, a), 5.0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
	for c in confete:
		ci.draw_set_transform(c.pos, c.rot, Vector2(1.0, 0.35 + 0.65 * abs(sin(t * 4.0 + c.fase))))
		ci.draw_rect(Rect2(-c.tam * 0.5, -c.tam * 0.3, c.tam, c.tam * 0.6), c.cor)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
	if cfg.modo == "ficha" and not menu_aberto and estado != APRENDER:
		var txt := "FICHAS: %d" % int(cfg.creditos)
		var lw := _larg("forte", 26, txt) + 48
		var rf := Rect2(W - lw - 24, H - 66, lw, 48)
		var flash := t - _t_ficha < 0.8
		_painel(ci, rf, C_AMARELO if flash else _ca(C_CREME, 0.92), C_TINTA, 4, 24, 0.0)
		_txt(ci, "forte", 26, rf.position + rf.size * 0.5, txt, C_TINTA)
	if menu_aberto:
		_tela_menu(ci)


func _texto_grande(ci: CanvasItem, s: String, cor: Color, esc: float, a: float, y: float = 400.0) -> void:
	ci.draw_set_transform(Vector2(W / 2.0, y), 0.0, Vector2(esc, esc))
	_txt_fx(ci, "titulo", 200, Vector2.ZERO, s, _ca(cor, a), _ca(C_TINTA, a), 12.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))


func _logo(ci: CanvasItem, c: Vector2, tam: int) -> void:
	var linhas := ["CORRIDA", "DE SACO"]
	for li in 2:
		var s: String = linhas[li]
		var tl := tam if li == 0 else int(tam * 0.82)
		var larg_total := 0.0
		var ls := []
		for ch in s:
			var lw := _larg("titulo", tl, ch, 10) if ch != " " else tl * 0.42
			ls.append(lw)
			larg_total += lw - tl * 0.06
		var x := c.x - larg_total * 0.5
		var y = c.y + li * tam * 0.98
		for k in s.length():
			var ch: String = s[k]
			var pulo = max(0.0, sin(t * 5.0 - k * 0.6 - li * 2.0)) * tl * 0.14
			var pos = Vector2(x + ls[k] * 0.5, y - pulo)
			if ch != " ":
				# letra 3D: sombra, camadas mais escuras e a frente colorida
				var cl: Color = CORES_LETRAS[(k + li * 3) % CORES_LETRAS.size()]
				_txt(ci, "titulo", tl, pos + Vector2(tl * 0.03, tl * 0.16), ch, Color(0, 0, 0, 0.25), 0, 10)
				for camada in range(6, 0, -1):
					_txt(ci, "titulo", tl, pos + Vector2(0, camada * tl * 0.016), ch, cl.darkened(0.45 + camada * 0.04), 0, 10)
				_txt(ci, "titulo", tl, pos, ch, cl, 0, 10)
			x += ls[k] - tl * 0.06


func _tela_vitrine(ci: CanvasItem) -> void:
	var a := 0.0
	if cena_vit > 0:
		a = clamp(t_cena / 0.35, 0.0, 1.0) * clamp((7.0 - t_cena) / 0.35, 0.0, 1.0)
	if a > 0.0:
		ci.draw_rect(Rect2(0, 0, W, H), Color(0.08, 0.05, 0.12, 0.5 * a))
	_logo(ci, Vector2(W / 2.0, 120), 104)
	var rb := Rect2(W / 2.0 - 330, 300, 660, 64)
	_painel(ci, rb, C_VERMELHO, C_TINTA, 5, 32, 8.0)
	_txt(ci, "titulo", 30, rb.position + rb.size * 0.5, "PULE ATÉ A CHEGADA!", C_BRANCO)
	if a > 0.0:
		var r := Rect2(W / 2.0 - 760, 395 + (1.0 - a) * 60.0, 1520, 520)
		if cena_vit == 1:
			_cartao_como_jogar(ci, r, a)
		else:
			_cartao_recordes(ci, r, a)
	var pisca := 0.5 + 0.5 * sin(t * 5.0)
	var cr := Rect2(W / 2.0 - 520, H - 140, 1040, 100)
	var sem: bool = cfg.modo == "ficha" and not _pode_jogar()
	if t - _t_sem_ficha < 0.4:
		cr.position.x += sin(t * 60.0) * 10.0
	_painel(ci, cr, C_AMARELO.linear_interpolate(C_BRANCO, pisca * 0.35), C_TINTA, 6, 50, 10.0)
	var chamada := "PULE NO TAPETE PARA CORRER!" if tapete() else "APERTE O BOTÃO PARA CORRER!"
	if sem:
		chamada = "INSIRA A FICHA PARA CORRER!"
		if int(cfg.fichas_partida) > 1:
			chamada = "INSIRA %d FICHAS  (%d/%d)" % [int(cfg.fichas_partida), int(cfg.creditos), int(cfg.fichas_partida)]
	_txt(ci, "titulo", _cabe("titulo", 40, chamada, cr.size.x - 70), cr.position + cr.size * 0.5, chamada, C_TINTA)


func _cartao_como_jogar(ci: CanvasItem, r: Rect2, a: float) -> void:
	_painel(ci, r, _ca(C_CREME, a), _ca(C_TINTA, a))
	_txt(ci, "titulo", 48, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 60), "COMO JOGAR", _ca(C_TINTA, a))
	var itens := [["APERTE E PULE", "Cada aperto é um pulo", C_AZUL], ["NO CHÃO = PERFEITO", "Aperte quando o saco cai", C_VERDE]]
	if tapete():
		itens = [["PULE DE VERDADE", "Cada pulo seu é um pulo dele", C_AZUL], ["SEM PARAR = PERFEITO", "Emende um pulo no outro", C_VERDE]]
	if cfg.desvios:
		itens.append(["DESVIE DO FENO", "Para os lados: troque de faixa", C_LARANJA])
		itens.append(["PEGUE O MILHO", "Quantos você consegue?", C_ROXO])
	elif int(cfg.dificuldade) > 0 and not tapete():
		itens.append(["CALMA NO AR!", "Apertou demais? Tropeça", C_VERMELHO])
	var cols := itens.size()
	for k in cols:
		var cx = r.position.x + r.size.x * (k + 0.5) / cols
		var base = Vector2(cx, r.position.y + 330)
		match k:
			0:
				_botao_arcade(ci, base + Vector2(0, -70), 66.0, fmod(t, 0.6) < 0.15)
			1:
				var fase = fmod(t, 1.0)
				var hh = max(0.0, sin(fase * PI * 2.0)) * 50.0
				_elipse(ci, base + Vector2(0, 4), 64, 14, _ca(C_VERDE, 0.6 if hh < 5.0 else 0.15))
				_icone_saco(ci, base + Vector2(0, -hh), 0.95)
			2:
				if cfg.desvios:
					_icone_feno(ci, base + Vector2(0, -40), 1.0)
					var dx := sin(t * 3.0) * 10.0
					_seta(ci, base + Vector2(-110 - dx, -40), -1, 0.9, C_AMARELO)
					_seta(ci, base + Vector2(110 + dx, -40), 1, 0.9, C_AMARELO)
				else:
					_icone_saco(ci, base + Vector2(0, 0), 0.95, "tonto")
					for i in 3:
						var ang = t * 6.0 + TAU * i / 3.0
						_poly(ci, _pts_estrela(base + Vector2(cos(ang) * 40, -190 + sin(ang) * 10), 12, 5), C_AMARELO)
			3:
				_icone_milho(ci, base + Vector2(0, -50 + sin(t * 4.0) * 8.0), 1.7)
		var lw = _larg("titulo", 24, itens[k][0]) + 40
		var rp = Rect2(cx - lw * 0.5, r.position.y + 380, lw, 50)
		_painel(ci, rp, _ca(itens[k][2], a), _ca(C_TINTA, a), 4, 25, 0.0)
		_txt(ci, "titulo", 24, rp.position + rp.size * 0.5, itens[k][0], _ca(C_BRANCO, a), 0, 3)
		_txt(ci, "texto", _cabe("texto", 24, itens[k][1], r.size.x / cols - 20), Vector2(cx, r.position.y + 466), itens[k][1], _ca(Color("#6B5446"), a))


func _cartao_recordes(ci: CanvasItem, r: Rect2, a: float) -> void:
	_painel(ci, r, _ca(C_CREME, a), _ca(C_TINTA, a))
	var titulo := "RECORDES · %d METROS" % int(cfg.distancia)
	_txt(ci, "titulo", 44, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 62), titulo, _ca(C_TINTA, a))
	var l := lista_recordes()
	if l.empty():
		_txt(ci, "texto", 34, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 280), "Ninguém correu ainda. Seja o primeiro!", _ca(Color("#6B5446"), a))
		return
	var medalhas := [Color("#FFC21F"), Color("#C9D3DD"), Color("#E09A5B"), Color("#B9A79A"), Color("#B9A79A")]
	for k in l.size():
		var y = r.position.y + 150 + k * 74
		var linha = Rect2(r.position.x + 300, y - 31, r.size.x - 600, 62)
		_painel(ci, linha, _ca(C_AMARELO if k == 0 else C_BRANCO, a), _ca(C_TINTA, a), 4, 31, 0.0)
		_elipse_b(ci, Vector2(linha.position.x + 38, y), 22, 22, _ca(medalhas[k], a), 4.0, _ca(C_TINTA, a))
		_txt(ci, "titulo", 24, Vector2(linha.position.x + 38, y), str(k + 1), _ca(C_TINTA, a))
		_txt(ci, "titulo", 38, Vector2(linha.position.x + 86, y), "%.1f s" % float(l[k].tempo), _ca(C_TINTA, a), -1)
		_txt(ci, "texto", 26, Vector2(linha.end.x - 34, y), str(l[k].data), _ca(Color("#6B5446"), a), 1)


func _tela_contagem(ci: CanvasItem) -> void:
	var n := int(ceil(CONTA - t_estado))
	var k := fmod(t_estado, 1.0)
	var s := 1.4 - 0.4 * ease(min(1.0, k / 0.25), 0.4)
	var a := 1.0 if k < 0.8 else 1.0 - (k - 0.8) / 0.2
	_texto_grande(ci, str(max(1, n)), [C_VERDE, C_AMARELO, C_LARANJA][int(clamp(n - 1, 0, 2))], s, a, 300.0)
	_txt_fx(ci, "titulo", 44, Vector2(W / 2.0, H - 150), "PREPARA... NO SACO!", C_BRANCO, C_TINTA, 5.0)


func _tela_fim(ci: CanvasItem) -> void:
	var k: float = clamp(t_estado / 0.4, 0.0, 1.0)
	var r := Rect2(1010, 150 + (1.0 - ease(k, 0.3)) * 500.0, 860, 780)
	_painel(ci, r, C_CREME)
	var cx := r.position.x + r.size.x * 0.5
	var titulos := ["1º LUGAR!", "2º LUGAR!", "3º LUGAR!", "4º LUGAR"]
	var titulo: String = titulos[clamp(posicao - 1, 0, 3)]
	if novo_recorde:
		titulo = "NOVO RECORDE!"
	var faixa := Rect2(cx - 360, r.position.y - 46, 720, 100)
	var dourado: bool = novo_recorde or posicao == 1
	_painel(ci, faixa, C_AMARELO if dourado else C_VERMELHO, C_TINTA, 6, 50, 8.0)
	_txt(ci, "titulo", 52, faixa.position + faixa.size * 0.5, titulo, C_TINTA if dourado else C_BRANCO)
	# medalha
	var mc := Vector2(cx, r.position.y + 190)
	var cor_m: Color = [Color("#FFC21F"), Color("#C9D3DD"), Color("#E09A5B"), Color("#7CC6FF")][clamp(posicao - 1, 0, 3)]
	_poly(ci, PoolVector2Array([mc + Vector2(-40, -110), mc + Vector2(-10, -110), mc + Vector2(14, -40), mc + Vector2(-16, -40)]), C_AZUL)
	_poly(ci, PoolVector2Array([mc + Vector2(40, -110), mc + Vector2(10, -110), mc + Vector2(-14, -40), mc + Vector2(16, -40)]), C_VERMELHO)
	var gira := 1.0 + 0.05 * sin(t * 4.0)
	_elipse_b(ci, mc, 72 * gira, 72, cor_m, 6.0)
	_elipse(ci, mc, 54 * gira, 54, cor_m.lightened(0.25))
	if posicao <= 3:
		_txt(ci, "titulo", 64, mc + Vector2(0, 2), str(posicao), C_TINTA)
	else:
		_poly(ci, _pts_estrela(mc, 40, 18), C_TINTA)
		_poly(ci, _pts_estrela(mc, 32, 14), C_AMARELO)
	var frase := "VOCÊ FOI O MAIS RÁPIDO!" if posicao == 1 else ("QUASE! DÁ PARA GANHAR!" if posicao == 2 else "VALEU! TENTE DE NOVO!")
	_txt(ci, "titulo", _cabe("titulo", 34, frase, r.size.x - 60), Vector2(cx, r.position.y + 310), frase, C_TINTA)
	var c: Dictionary = corr[3]
	var dados := [["TEMPO", "%.1f s" % tempo_final], ["PERFEITOS", str(c.perfeitos)]]
	if cfg.desvios:
		dados.append(["MILHOS", "%d/%d" % [milhos, milhos_total]])
	else:
		dados.append(["TROPEÇOS", str(c.tropecos)])
	for d in 3:
		var bx = cx + (d - 1) * 275
		var rb = Rect2(bx - 125, r.position.y + 370, 250, 120)
		_painel(ci, rb, C_BRANCO, C_TINTA, 4, 24, 0.0)
		_txt(ci, "forte", 22, Vector2(bx, rb.position.y + 34), dados[d][0], Color("#8A6A55"))
		_txt(ci, "titulo", _cabe("titulo", 44, dados[d][1], 230), Vector2(bx, rb.position.y + 82), dados[d][1], C_TINTA)
	var mt := melhor_tempo()
	_txt(ci, "forte", 28, Vector2(cx, r.position.y + 548), "RECORDE DOS %d m: %s" % [int(cfg.distancia), "%.1f s" % mt if mt > 0.0 else "---"], Color("#8A6A55"))
	if pos_recorde > 0:
		_txt(ci, "forte", 28, Vector2(cx, r.position.y + 596), "VOCÊ ENTROU NO %dº LUGAR DOS RECORDES!" % (pos_recorde + 1), C_LARANJA)
	elif cfg.desvios and int(c.tropecos) > 0:
		_txt(ci, "forte", 26, Vector2(cx, r.position.y + 596), "TROPEÇOS: %d   ·   NO FENO: %d   ·   ATOLOU: %d" % [int(c.tropecos), int(c.fenos), int(c.lamas)], Color("#8A6A55"))
	if t_estado > 3.0:
		var pisca := 0.55 + 0.45 * sin(t * 5.0)
		var txt := ("PULE PARA CORRER DE NOVO" if tapete() else "APERTE O BOTÃO PARA CORRER DE NOVO") if _pode_jogar() else "INSIRA A FICHA PARA CORRER DE NOVO"
		_txt(ci, "titulo", _cabe("titulo", 30, txt, r.size.x - 60), Vector2(cx, r.end.y - 52), txt, _ca(C_TINTA, pisca))


func _tela_menu(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.03, 0.08, 0.72))
	var r := Rect2(W / 2.0 - 640, 70, 1280, 940)
	_painel(ci, r, C_CREME)
	_txt(ci, "titulo", 44, Vector2(r.position.x + 60, r.position.y + 62), "CONFIGURAÇÃO", C_TINTA, -1)
	_txt(ci, "texto", 22, Vector2(r.end.x - 60, r.position.y + 62), "CORRIDA DE SACO %s" % VERSAO, Color("#8A6A55"), 1)
	var y0 := r.position.y + 136
	for k in ITENS_MENU.size():
		var item: String = ITENS_MENU[k]
		var y = y0 + k * 48
		var sel = k == menu_i
		if sel:
			_painel(ci, Rect2(r.position.x + 36, y - 22, r.size.x - 72, 44), C_AMARELO, C_TINTA, 4, 22, 0.0)
		_txt(ci, "forte", 27, Vector2(r.position.x + 70, y), ROTULOS_MENU[item], C_TINTA, -1)
		var v := _valor_menu(item)
		if v != "":
			var cor := C_VERMELHO if item == "zerar" else C_TINTA
			_txt(ci, "titulo", 27, Vector2(r.end.x - 110, y), v, cor, 1)
			if sel and not item in ["aprender", "zerar"]:
				var xv = r.end.x - 110 - _larg("titulo", 27, v) - 30
				_poly(ci, PoolVector2Array([Vector2(xv, y - 12), Vector2(xv, y + 12), Vector2(xv - 16, y)]), C_TINTA)
				_poly(ci, PoolVector2Array([Vector2(r.end.x - 90, y - 12), Vector2(r.end.x - 90, y + 12), Vector2(r.end.x - 74, y)]), C_TINTA)
	var rodape := "CIMA/BAIXO escolhe · ESQ/DIR muda · OK confirma · 9 ou VOLTAR salva e sai"
	_txt(ci, "texto", 22, Vector2(W / 2.0, r.end.y - 70), rodape, Color("#6B5446"))
	var info := "Pular: %s · Lados: %s · Ficha: %s · Serviço: %s" % [
		"%d botão(ões)" % cods_pulo.size() if not cods_pulo.empty() else "de fábrica",
		"aprendidos" if cod_esq != "" else "setas/direcional",
		"aprendida" if cod_ficha != "" else "tecla F", "aprendido" if cod_servico != "" else "não"]
	_txt(ci, "texto", _cabe("texto", 22, info, r.size.x - 60), Vector2(W / 2.0, r.end.y - 36), info, Color("#8A6A55"))
	if t - _t_menu_msg < 2.0:
		var rm := Rect2(W / 2.0 - 360, r.end.y - 152, 720, 60)
		_painel(ci, rm, C_VERDE, C_TINTA, 5, 32, 6.0)
		_txt(ci, "titulo", 28, rm.position + rm.size * 0.5, menu_msg, C_BRANCO, 0, 3)


func _tela_aprender(ci: CanvasItem) -> void:
	var r := Rect2(W / 2.0 - 780, 180, 1560, 440)
	_painel(ci, r, C_CREME)
	var titulo := ""
	var sub := ""
	var falta := int(ceil(ESPERA_APRENDER - apr_t))
	if _apr_fim >= 0.0:
		titulo = "BOTÕES GRAVADOS!"
	else:
		match apr_passo:
			0:
				titulo = "APERTE O BOTÃO DE PULAR"
				sub = "O botão grande que a criança vai apertar · Esc cancela"
			1:
				titulo = "TEM UM SEGUNDO BOTÃO DE PULAR?"
				sub = "Aperte ele agora. Não tem? Espere %d s para pular" % falta
			2:
				titulo = "AGORA O BOTÃO DA ESQUERDA"
				sub = "Botão ou manche para a esquerda. Não tem? Espere %d s (fica só o pulo)" % falta
			3:
				titulo = "AGORA O BOTÃO DA DIREITA"
				sub = "Botão ou manche para a direita. Não tem? Espere %d s para pular" % falta
			4:
				titulo = "AGORA A FICHA: PONHA UMA MOEDA"
				sub = "Entrada do moedeiro no encoder. Sem moedeiro? Espere %d s para pular" % falta
			_:
				titulo = "AGORA O BOTÃO DE SERVIÇO"
				sub = "Ele abre esta configuração. Não tem? Espere %d s para pular" % falta
	_txt(ci, "titulo", _cabe("titulo", 54, titulo, r.size.x - 80), Vector2(W / 2.0, r.position.y + 80), titulo, C_TINTA)
	if sub != "":
		_txt(ci, "texto", _cabe("texto", 28, sub, r.size.x - 80), Vector2(W / 2.0, r.position.y + 150), sub, Color("#6B5446"))
	if apr_passo == 2 or apr_passo == 3:
		_seta(ci, Vector2(W / 2.0, r.position.y + 300), -1 if apr_passo == 2 else 1, 2.2, C_AMARELO)
	else:
		_botao_arcade(ci, Vector2(W / 2.0, r.position.y + 300), 80.0, fmod(t, 0.8) < 0.2)
	var feitos := ["PULAR", "PULAR 2", "ESQUERDA", "DIREITA", "FICHA", "SERVIÇO"]
	for i in 6:
		var x = W / 2.0 + (i - 2.5) * 250
		var ok = false
		match i:
			0:
				ok = apr_pulo.size() >= 1
			1:
				ok = apr_pulo.size() >= 2
			2:
				ok = apr_esq != ""
			3:
				ok = apr_dir != ""
			4:
				ok = apr_ficha != ""
			5:
				ok = apr_servico != ""
		var atual = i == apr_passo and _apr_fim < 0.0
		var rp = Rect2(x - 115, r.end.y + 30, 230, 56)
		_painel(ci, rp, C_VERDE if ok else (C_AMARELO if atual else C_CREME), C_TINTA, 4, 28, 6.0)
		_txt(ci, "titulo", _cabe("titulo", 22, feitos[i], 200), rp.position + rp.size * 0.5, feitos[i], C_TINTA)
	if apr_passo >= 1 and _apr_fim < 0.0:
		var fr: float = clamp(1.0 - apr_t / ESPERA_APRENDER, 0.0, 1.0)
		ci.draw_rect(Rect2(r.position.x + 40, r.end.y - 22, (r.size.x - 80) * fr, 10), C_LARANJA)
	if t - _t_apr_msg < 1.5:
		var rm := Rect2(W / 2.0 - 400, 90, 800, 70)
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
		"pulo": [[0.0, 0.2, 180.0, 520.0, "sen", 0.5, 6.0, 14.0], [0.0, 0.05, 900.0, 300.0, "ruido_grave", 0.25, 30.0]],
		"pouso": [[0.0, 0.12, 120.0, 60.0, "sen", 0.6, 18.0], [0.0, 0.09, 600.0, 200.0, "ruido_grave", 0.5, 25.0]],
		"perfeito": [[0.0, 0.25, 1568.0, 1568.0, "sen", 0.3, 10.0], [0.05, 0.3, 2093.0, 2093.0, "sen", 0.3, 8.0],
			[0.0, 0.2, 1568.0, 1568.0, "pul", 0.08, 12.0]],
		"tropeco": [[0.0, 0.45, 600.0, 140.0, "qua", 0.22, 3.0, 9.0], [0.3, 0.2, 110.0, 50.0, "sen", 0.7, 12.0],
			[0.3, 0.15, 700.0, 150.0, "ruido_grave", 0.6, 18.0]],
		"passou": [[0.0, 0.1, 880.0, 880.0, "pul", 0.18, 10.0], [0.08, 0.18, 1175.0, 1175.0, "pul", 0.2, 8.0]],
		"conta": [[0.0, 0.16, 880.0, 880.0, "qua", 0.22, 8.0], [0.0, 0.16, 880.0, 880.0, "sen", 0.3, 8.0]],
		"apito": [[0.0, 0.55, 2100.0, 2080.0, "sen", 0.45, 2.0, 30.0], [0.0, 0.55, 2100.0, 2080.0, "ruido", 0.05, 3.0]],
		"chegada": [[0.0, 0.14, 523.0, 523.0, "qua", 0.22, 6.0], [0.13, 0.14, 659.0, 659.0, "qua", 0.22, 6.0],
			[0.26, 0.14, 784.0, 784.0, "qua", 0.22, 6.0], [0.39, 0.7, 1047.0, 1047.0, "qua", 0.24, 3.0],
			[0.39, 0.7, 523.0, 523.0, "tri", 0.35, 3.0], [0.0, 1.2, 1500.0, 900.0, "ruido_grave", 0.25, 1.5]],
		"vitoria": [[0.0, 0.14, 523.0, 523.0, "qua", 0.22, 6.0], [0.13, 0.14, 659.0, 659.0, "qua", 0.22, 6.0],
			[0.26, 0.6, 784.0, 784.0, "qua", 0.24, 3.0]],
		"recorde": [[0.0, 0.1, 784.0, 784.0, "qua", 0.2, 8.0], [0.09, 0.1, 988.0, 988.0, "qua", 0.2, 8.0],
			[0.18, 0.1, 1175.0, 1175.0, "qua", 0.2, 8.0], [0.27, 0.1, 1568.0, 1568.0, "qua", 0.2, 8.0],
			[0.36, 0.14, 1319.0, 1319.0, "qua", 0.2, 8.0], [0.5, 0.8, 1568.0, 1568.0, "qua", 0.22, 2.5],
			[0.5, 0.8, 2093.0, 2093.0, "sen", 0.2, 2.5], [0.5, 0.8, 784.0, 784.0, "tri", 0.35, 2.5]],
		"ficha": [[0.0, 0.12, 988.0, 988.0, "qua", 0.2, 10.0], [0.09, 0.4, 1319.0, 1319.0, "qua", 0.22, 6.0]],
		"sem_ficha": [[0.0, 0.14, 220.0, 200.0, "qua", 0.22, 6.0], [0.18, 0.22, 196.0, 170.0, "qua", 0.22, 6.0]],
		"menu": [[0.0, 0.05, 1200.0, 1000.0, "qua", 0.12, 30.0]],
		"milho": [[0.0, 0.07, 1319.0, 1319.0, "qua", 0.15, 12.0], [0.06, 0.14, 1976.0, 1976.0, "qua", 0.15, 9.0],
			[0.06, 0.2, 2637.0, 2637.0, "sen", 0.12, 9.0]],
		"lama": [[0.0, 0.32, 320.0, 70.0, "ruido_grave", 0.65, 7.0], [0.05, 0.12, 170.0, 380.0, "sen", 0.3, 14.0],
			[0.17, 0.1, 230.0, 450.0, "sen", 0.22, 18.0]],
		"feno": [[0.0, 0.16, 150.0, 55.0, "sen", 0.75, 13.0], [0.0, 0.3, 2600.0, 700.0, "ruido", 0.22, 11.0]],
		"troca": [[0.0, 0.15, 500.0, 1900.0, "ruido_grave", 0.4, 9.0]],
	}
	for nome in defs:
		_sons[nome] = _gerar(defs[nome])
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
	var spb := StreamPeerBuffer.new()
	for v in buf:
		spb.put_16(int(clamp(v, -1.0, 1.0) * 32000.0))
	var s := AudioStreamSample.new()
	s.format = AudioStreamSample.FORMAT_16_BITS
	s.mix_rate = MIX
	s.stereo = false
	s.data = spb.data_array
	return s


## trilha de forro/baiao (8 compassos em laco): sanfona, baixo, zabumba e
## triangulo. Sintetizada aos poucos (~6 ms por quadro) para nao travar.
func _comecar_musica() -> void:
	var frases := [
		[[0, 74, 2], [2, 79, 2], [4, 83, 2], [6, 86, 2], [8, 83, 2], [10, 79, 2], [12, 81, 2], [14, 83, 2]],
		[[0, 81, 2], [2, 78, 2], [4, 74, 2], [6, 78, 2], [8, 81, 2], [10, 84, 2], [12, 83, 2], [14, 81, 2]],
		[[0, 83, 4], [4, 79, 2], [6, 83, 2], [8, 86, 4], [12, 83, 4]],
		[[0, 84, 2], [2, 88, 2], [4, 84, 2], [6, 81, 2], [8, 86, 2], [10, 84, 2], [12, 83, 2], [14, 81, 2]],
		[[0, 79, 2], [2, 83, 2], [4, 86, 2], [6, 91, 2], [8, 90, 2], [10, 88, 2], [12, 86, 4]],
		[[0, 78, 2], [2, 81, 2], [4, 86, 2], [6, 90, 2], [8, 88, 2], [10, 86, 2], [12, 84, 2], [14, 81, 2]],
		[[0, 88, 2], [2, 84, 2], [4, 79, 2], [6, 84, 2], [8, 86, 2], [10, 81, 2], [12, 78, 2], [14, 81, 2]],
		[[0, 79, 4], [4, 83, 2], [6, 86, 2], [8, 91, 4]],
	]
	var mel := []
	for c in frases.size():
		for n in frases[c]:
			mel.append([c * 16 + n[0], n[1], n[2]])
	# acordes: G D G C/D G D C/D G  -> [tonica, quinta] na 1a e 2a metade do compasso
	var acordes := [[[43, 50], [43, 50]], [[38, 45], [38, 45]], [[43, 50], [43, 50]], [[48, 55], [38, 45]],
		[[43, 50], [43, 50]], [[38, 45], [38, 45]], [[48, 55], [38, 45]], [[43, 50], [43, 50]]]
	var baixo := []
	for c in 8:
		for metade in 2:
			var ac: Array = acordes[c][metade]
			var b0: int = c * 16 + metade * 8
			baixo.append([b0, ac[0], 3])
			baixo.append([b0 + 3, ac[0], 3])
			baixo.append([b0 + 6, ac[1], 2])
	var bateria := ""
	for c in 8:
		bateria += "k..k..s.k..k..s."
	_job = {"bpm": 116.0, "passos": 128, "mel": mel, "baixo": baixo, "bateria": bateria}
	var ev := {}
	for n in mel:
		if not ev.has(n[0]):
			ev[n[0]] = []
		ev[n[0]].append(["m", n[1], n[2]])
	for n in baixo:
		if not ev.has(n[0]):
			ev[n[0]] = []
		ev[n[0]].append(["b", n[1], n[2]])
	_job["ev"] = ev
	_job["sp"] = int(MIX * 60.0 / _job.bpm / 4.0)
	_job["passo"] = 0
	_job["spb"] = StreamPeerBuffer.new()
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
			var nv = [_midi(e[1]), 0, int(e[2]) * sp, 0.0]
			if e[0] == "m":
				_job.vm = nv
			else:
				_job.vb = nv
	var bat: String = _job.bateria[passo]
	if bat != ".":
		_job.vd = [bat, 0, 0.0]
	var vm: Array = _job.vm
	var vb: Array = _job.vb
	var vd: Array = _job.vd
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
	# triangulo: aberto no "e" de cada tempo, fechado nos outros
	var tri_aberto: bool = passo % 4 == 2
	var tri_vol: float = 0.07 if tri_aberto else (0.045 if passo % 2 == 0 else 0.025)
	var tri_dec: float = 9.0 if tri_aberto else 45.0
	var buf := PoolRealArray()
	buf.resize(sp)
	for k in sp:
		var v := 0.0
		# sanfona: quadrada + dente de serra com vibrato
		if fm > 0.0 and km < dm + 1500:
			var vib: float = 1.0 + 0.006 * sin(TAU * 5.5 * km / MIX)
			fasem += fm * vib / MIX
			fasem -= floor(fasem)
			var env: float = min(1.0, km / 120.0) * (0.7 + 0.3 * exp(-km / 3000.0))
			if km > dm:
				env *= 1.0 - (km - dm) / 1500.0
			v += ((0.1 if fasem < 0.5 else -0.1) + (2.0 * fasem - 1.0) * 0.07) * env
			km += 1
		if fb > 0.0 and kb < db + 600:
			faseb += fb / MIX
			faseb -= floor(faseb)
			var envb: float = min(1.0, kb / 80.0) * exp(-kb / 9000.0)
			if kb > db:
				envb *= 1.0 - (kb - db) / 600.0
			v += (4.0 * abs(faseb - 0.5) - 1.0) * 0.36 * envb
			kb += 1
		if tipo != "":
			var td := float(kd) / MIX
			if tipo == "k":
				fased += (55.0 + 90.0 * exp(-td * 30.0)) / MIX
				v += sin(TAU * fased) * 0.5 * exp(-td * 10.0)
			else:
				v += rand_range(-1.0, 1.0) * 0.16 * exp(-td * 22.0)
				fased += 330.0 / MIX
				v += sin(TAU * fased) * 0.12 * exp(-td * 30.0)
			kd += 1
		var tt := float(k) / MIX
		v += (sin(TAU * 4150.0 * tt) * 0.6 + sin(TAU * 6020.0 * tt) * 0.4) * tri_vol * exp(-tt * tri_dec)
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
	if estado == FIM:
		alvo -= 8.0
	if menu_aberto or estado == APRENDER:
		alvo -= 10.0
	_musica.volume_db = lerp(_musica.volume_db, alvo, 1.0 - exp(-delta * 4.0))
	var tom := _musica_tom
	if estado == CORRIDA and float(corr[3].d) > dist - 8.0:
		tom = 1.1
	_musica.pitch_scale = lerp(_musica.pitch_scale, tom, 1.0 - exp(-delta * 3.0))
	if not _musica.playing:
		_musica.play()
