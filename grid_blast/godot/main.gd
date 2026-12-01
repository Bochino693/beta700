extends Node2D
## GRID BLAST - jogo principal (roda na TV Box Android ou no PC).
##
## Este script cuida de tudo que nao e regra de jogo:
##   - fluxo: vitrine -> quantos jogadores -> qual jogo -> 3-2-1 -> jogo -> fim
##   - menus desenhados na propria mesa (toque na faixa)
##   - a TV inteira em 1920x1080 (escala sozinha para qualquer tela), em camadas:
##       fundo -> aurora (luz) -> vinheta -> paineis/textos -> logos ->
##       mesa 3D (shader) -> brilhos/particulas -> textos da frente -> transicao
##   - som (trilhas e efeitos em res://sons) e recordes salvos
##
## No PC: clique na mesa 3D da TV para tocar, ou nos cartoes dos menus.
## Teclas: 1/2/3 = faixas da mesa, Espaco = toque, V = mesa virtual plana,
## Esc = volta para a vitrine.
## Linha de comando (depois de --): --esp=IP  --mesa-virtual  --sem-musica

const Mesa := preload("res://mesa.gd")
const Jogos := preload("res://jogos.gd")
const Arte := preload("res://arte.gd")
const Espelho := preload("res://espelho.gd")
const Som := preload("res://som.gd")

# ============================== AJUSTES =======================================
## Como a mesa aparece na TV (veja espelho.gd). 1 = torre do lado da coluna 0.
const GIRO_ESPELHO := 1
const VOLUME_MUSICA_DB := -10.0
const VOLUME_EFEITOS_DB := -2.0
const MUSICA_LIGADA := true
## 1 = visual completo; 0 = leve (sem granulado nem grade de pontos, menos luzes).
## Com AUTO, o jogo baixa sozinho para 0 se a TV Box nao der conta de 45 quadros/s.
const QUALIDADE := 1
const QUALIDADE_AUTO := true
const PONTOS_POR_TICKET := 500
const ARQUIVO_RECORDES := "user://grid_blast.cfg"
# ==============================================================================

const W := 1920.0
const H := 1080.0
const LADO := 12
const N := 144

const OPCOES_JOG := [1, 2, 4]
const CORES_FAIXA_JOG := [Arte.CIANO, Arte.ROSA, Arte.OURO]
const NOMES_MODO := ["SOLO", "DUELO", "QUARTETO"]
const DESCR_JOG := [
	"Você contra a máquina na metade da frente da mesa.",
	"Frente a frente: cada um defende a metade do seu lado.",
	"Dois de cada lado: um quadrante 6 × 6 para cada jogador.",
]
const DURACAO_TRANSICAO := 0.85

## Fonte 3x5 para numeros e letras desenhados na mesa (bit 2 = coluna da esquerda)
const FONTE := [[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 1, 1, 1], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7]]
const LETRAS := {"G": [7, 4, 5, 5, 7], "R": [6, 5, 6, 5, 5], "I": [7, 2, 2, 2, 7], "D": [6, 5, 5, 5, 6],
	"B": [6, 5, 6, 5, 6], "L": [4, 4, 4, 4, 7], "A": [2, 5, 7, 5, 5], "S": [7, 4, 7, 1, 7], "T": [7, 2, 2, 2, 2],
	" ": [0, 0, 0, 0, 0]}
const PALETA := [Arte.CIANO, Arte.AZUL, Arte.VIOLETA, Arte.ROSA]

enum { ATRACAO, JOGADORES, ESCOLHA, CONTAGEM, JOGO, FIM }

var mesa: Mesa
var arte: Arte
var espelho: Espelho
var som: Som
var jogo: Jogos.Jogo = null
var estado := ATRACAO
var t := 0.0
var t_estado := 0.0
var n_jog := 1
var indice_jogo := 0
var ranking: Array[int] = []
var empate := false
var novo_recorde := false
var recorde_antes := 0
var mesa_virtual := false
var recordes := {}
var qualidade := QUALIDADE

# camadas da TV
var c_fundo: Node2D
var c_aurora: Node2D
var c_vinheta: Node2D
var c_ui: Node2D
var c_logo: Node2D
var c_espelho: Node2D
var c_luz: Node2D
var c_frente: Node2D
var c_transicao: Node2D
var c_virtual: Node2D
var mat_logo: ShaderMaterial

# estado visual
var _t_trans0 := -10.0
var _ultimo_bip := -1
var _rect_tabuleiro := Rect2()
var _residuo := PackedColorArray()
var _novo := PackedColorArray()
var _cor_media := Color.BLACK
var _mapa_giro := PackedInt32Array()   # celula na miniatura (como a TV mostra) -> celula da mesa
var _esp_atual := [Vector2(1330, 560), 900.0, 640.0, 560.0, 0.0]
var _cartoes: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]
var _lado_cartao: Array[int] = [0, 0, 0, 0]   # -1 esquerda, 1 direita
var _rect_meta := Rect2()
var _pontos_vis: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _pulso: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _seq: Array[int] = [0, 0, 0, 0]
var _t_ultimo_ponto: Array[float] = [-9.0, -9.0, -9.0, -9.0]
var _melhor_seq: Array[int] = [0, 0, 0, 0]
var _toques_jog: Array[int] = [0, 0, 0, 0]
var _calor := PackedInt32Array()
var _popups: Array[Dictionary] = []
var _anuncio := {}
var _confete: Array[Dictionary] = []
var _fogos: Array[Dictionary] = []
var _prox_fogo := 0.0
var _ondas_menu: Array[Dictionary] = []
var _letreiro := PackedInt32Array()
var _fps_medido := false
var _fps_soma := 0.0
var _fps_n := 0
var _toque_cartao := -1

# particulas (luz aditiva)
const MAX_PART := 420
var _p_pos := PackedVector2Array()
var _p_vel := PackedVector2Array()
var _p_vida := PackedFloat32Array()
var _p_dur := PackedFloat32Array()
var _p_tam := PackedFloat32Array()
var _p_cor := PackedColorArray()


func _ready() -> void:
	var ip := ""
	var autoteste := false
	var musica := MUSICA_LIGADA
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--esp="):
			ip = a.substr(6)
		elif a == "--mesa-virtual":
			mesa_virtual = true
		elif a == "--sem-musica":
			musica = false
		elif a == "--autoteste" or a == "--observar":
			autoteste = true
	mesa = Mesa.new()
	mesa.iniciar(ip)
	arte = Arte.new()
	espelho = Espelho.new(GIRO_ESPELHO)
	_residuo.resize(N)
	_residuo.fill(Color.BLACK)
	_novo.resize(N)
	_calor.resize(N)
	_mapa_giro.resize(N)
	for i in N:
		var s := Vector2((i % LADO + 0.5) / LADO, (i / LADO + 0.5) / LADO)
		var m := espelho.mesa_de_s(s)
		_mapa_giro[i] = clampi(int(m.y * LADO), 0, LADO - 1) * LADO + clampi(int(m.x * LADO), 0, LADO - 1)
	_montar_letreiro("GRID BLAST  ")
	_criar_camadas()
	som = Som.new()
	som.volume_musica_db = VOLUME_MUSICA_DB
	som.volume_efeitos_db = VOLUME_EFEITOS_DB
	som.musica_ligada = musica
	add_child(som)
	_carregar_recordes()
	_mudar(ATRACAO)
	if autoteste:
		var teste: Node = load("res://ferramentas/teste_auto.gd").new()
		add_child(teste)


func _criar_camadas() -> void:
	var aditivo := CanvasItemMaterial.new()
	aditivo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	c_fundo = _camada(_d_fundo)
	c_fundo.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	c_aurora = _camada(_d_aurora, aditivo)
	c_vinheta = _camada(_d_vinheta)
	c_ui = _camada(_d_ui)
	mat_logo = ShaderMaterial.new()
	mat_logo.shader = arte.sh_logo
	c_logo = _camada(_d_logo, mat_logo)
	c_espelho = Node2D.new()
	add_child(c_espelho)
	espelho.ligar(c_espelho)
	c_luz = _camada(_d_luz, aditivo)
	c_frente = _camada(_d_frente)
	c_frente.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	c_transicao = _camada(_d_transicao)
	c_virtual = _camada(_d_virtual)


func _camada(desenho: Callable, mat: Material = null) -> Node2D:
	var n := Node2D.new()
	if mat:
		n.material = mat
	add_child(n)
	n.draw.connect(desenho)
	return n


# =============================================================================
#  LACO PRINCIPAL
# =============================================================================

func _process(delta: float) -> void:
	t += delta
	t_estado += delta
	mesa.atualizar()
	for c in mesa.pegar_toques():
		_tocar(c)
	_atualizar_estado(delta)
	_pintar_mesa(delta)
	if jogo != null:
		for s in jogo.sons:
			som.tocar(s[0], s[1])
		jogo.sons.clear()
		for e in jogo.eventos:
			_evento(e)
		jogo.eventos.clear()
	_atualizar_visual(delta)
	_medir_fps(delta)
	for n in [c_fundo, c_aurora, c_vinheta, c_ui, c_logo, c_luz, c_frente, c_transicao, c_virtual]:
		(n as Node2D).queue_redraw()


func _mudar(e: int) -> void:
	estado = e
	t_estado = 0.0
	_t_trans0 = t
	if t > 0.5:
		som.tocar("whoosh", 1.0, -6.0)
	match e:
		ATRACAO:
			jogo = null
			som.musica("vitrine")
		JOGADORES:
			som.musica("vitrine")
		CONTAGEM:
			jogo = Jogos.criar(indice_jogo, n_jog)
			_ultimo_bip = -1
			_preparar_partida()
			som.musica("", 0.6)
		JOGO:
			_ultimo_bip = -1
			som.tocar("vai")
			som.musica("jogo", 0.3)
		FIM:
			som.musica("", 0.4)
			som.tocar("fim")
			_fechar_partida()


func _preparar_partida() -> void:
	for p in 4:
		_pontos_vis[p] = 0.0
		_pulso[p] = 0.0
		_seq[p] = 0
		_melhor_seq[p] = 0
		_toques_jog[p] = 0
	_calor.fill(0)
	_popups.clear()
	_anuncio = {}
	_calcular_cartoes()


func _tocar(c: int) -> void:
	if estado != JOGO and t_estado < 0.35:
		return  # evita que o mesmo tapa conte duas vezes ao trocar de tela
	var faixa := (c % LADO) / 4
	if estado != JOGO:
		_ondas_menu.append({"c": c, "t0": t, "cor": Color.WHITE})
	match estado:
		ATRACAO:
			som.tocar("selecionar")
			_mudar(JOGADORES)
		JOGADORES:
			n_jog = OPCOES_JOG[faixa]
			_toque_cartao = faixa
			som.tocar("selecionar")
			_mudar(ESCOLHA)
		ESCOLHA:
			indice_jogo = faixa
			som.tocar("selecionar", 1.12)
			_mudar(CONTAGEM)
		JOGO:
			_calor[c] += 1
			var p := jogo.dono(c)
			if p >= 0:
				_toques_jog[p] += 1
			jogo.tocar(c)
			_faiscas(espelho.tela_da_celula(c), Color.WHITE, 6, 260.0, 26.0)
		FIM:
			if t_estado > 3.0:
				som.tocar("selecionar")
				_mudar(JOGADORES)


func _atualizar_estado(delta: float) -> void:
	match estado:
		JOGADORES, ESCOLHA:
			if t_estado > 25.0:
				_mudar(ATRACAO)
		CONTAGEM:
			var s := int(t_estado)
			if s != _ultimo_bip and s < 3:
				_ultimo_bip = s
				som.tocar("bip")
			if t_estado >= 3.0:
				_mudar(JOGO)
		JOGO:
			jogo.atualizar(delta)
			var resta := int(ceil(jogo.duracao - jogo.t))
			if resta <= 10 and resta != _ultimo_bip and resta > 0:
				_ultimo_bip = resta
				som.tocar("bip_alto" if resta <= 3 else "tique")
			som.ritmo(1.06 if resta <= 10 else 1.0)
			if jogo.terminou:
				_mudar(FIM)
		FIM:
			if t_estado > 0.9 and t_estado - delta <= 0.9:
				som.tocar("recorde" if novo_recorde else "vitoria")
			if t_estado > 13.0:
				_mudar(ATRACAO)


func _fechar_partida() -> void:
	ranking.clear()
	for p in n_jog:
		ranking.append(p)
	ranking.sort_custom(func(a: int, b: int) -> bool: return jogo.pontos[a] > jogo.pontos[b])
	empate = n_jog > 1 and jogo.pontos[ranking[0]] == jogo.pontos[ranking[1]]
	var melhor := jogo.pontos[ranking[0]]
	var chave := "%d_%d" % [indice_jogo, n_jog]
	recorde_antes = int(recordes.get(chave, 0))
	novo_recorde = melhor > recorde_antes
	if novo_recorde:
		recordes[chave] = melhor
		_salvar_recordes()
	for p in 4:
		_pontos_vis[p] = 0.0
	_confete.clear()
	var k: Color = Color.WHITE if empate else Jogos.CORES_JOG[ranking[0]]
	for i in 150:
		var cores := [k, k, Arte.OURO, Color.WHITE, Arte.CIANO, Arte.ROSA]
		_confete.append({"x": randf() * W, "y": -randf() * 900.0 - 40.0, "vx": randf_range(-60, 60),
			"vy": randf_range(160, 340), "giro": randf() * TAU, "vg": randf_range(-6, 6),
			"tam": randf_range(10, 22), "cor": cores.pick_random(), "fase": randf() * TAU})
	print("FIM %s %dP pontos=%s ranking=%s" % [jogo.nome, n_jog, str(jogo.pontos.slice(0, n_jog)), str(ranking)])


func tickets(pontos: int) -> int:
	return int(round(float(pontos) / PONTOS_POR_TICKET))


## eventos do jogo -> animacoes da TV
func _evento(e: Dictionary) -> void:
	var c: int = e.get("c", -1)
	var pos := espelho.tela_da_celula(c) if c >= 0 else Vector2(W * 0.5, 420)
	match e["tipo"]:
		"pontos":
			var p: int = e["p"]
			var v: int = e["v"]
			var cor: Color = Jogos.CORES_JOG[p]
			if v > 0:
				_pulso[p] = 1.0
				_popup(pos, "+%d" % v, cor.lerp(Color.WHITE, 0.25), 30)
				_faiscas(pos, cor, 10, 380.0, 34.0)
				if t - _t_ultimo_ponto[p] < 1.1:
					_seq[p] += 1
				else:
					_seq[p] = 1
				_t_ultimo_ponto[p] = t
				_melhor_seq[p] = maxi(_melhor_seq[p], _seq[p])
				if _seq[p] >= 5 and _seq[p] % 5 == 0:
					som.tocar("combo", 1.0 + 0.05 * mini(_seq[p] / 5, 8), -4.0)
			else:
				_popup(pos, "%d" % v, Arte.PERIGO, 30)
				_seq[p] = 0
		"anuncio":
			_anuncio = {"txt": e["txt"], "cor": e["cor"], "t0": t}
			if c >= 0:
				_faiscas(pos, e["cor"], 34, 640.0, 46.0)


func _popup(pos: Vector2, txt: String, cor: Color, tam: int, dur: float = 1.0) -> void:
	if _popups.size() > 26:
		_popups.pop_front()
	_popups.append({"pos": pos, "txt": txt, "cor": cor, "tam": tam, "t0": t, "dur": dur})


# =============================================================================
#  A MESA (cores dos 144 quadrados)
# =============================================================================

func _pintar_mesa(delta: float) -> void:
	var cores := _novo
	match estado:
		ATRACAO:
			_pintar_vitrine(cores)
		JOGADORES:
			_pintar_faixas(cores, CORES_FAIXA_JOG, [1, 2, 4])
		ESCOLHA:
			_pintar_faixas(cores, Jogos.CORES_MENU, [1, 2, 3])
		CONTAGEM:
			_pintar_contagem(cores)
		JOGO:
			jogo.pintar(cores)
		FIM:
			_pintar_fim(cores, delta)
	if estado != JOGO:
		_pintar_ondas_menu(cores)
	# rastro de luz: o que apaga, apaga suave (movimento mais bonito nos LEDs)
	var k := exp(-delta * 14.0)
	var soma := Color(0, 0, 0)
	for c in N:
		var a := cores[c]
		var b := _residuo[c]
		var r := Color(maxf(a.r, b.r * k), maxf(a.g, b.g * k), maxf(a.b, b.b * k))
		_residuo[c] = r
		mesa.cores[c] = r
		soma += r
	_cor_media = Color(soma.r / N, soma.g / N, soma.b / N)


func _paleta(u: float) -> Color:
	u = fposmod(u, 1.0) * PALETA.size()
	var i := int(u)
	var a: Color = PALETA[i]
	var b: Color = PALETA[(i + 1) % PALETA.size()]
	return a.lerp(b, u - i)


func _montar_letreiro(s: String) -> void:
	_letreiro = PackedInt32Array()
	for ch in s:
		var g: Array = LETRAS.get(ch, LETRAS[" "])
		for col in 3:
			var bits := 0
			for r in 5:
				if (int(g[r]) >> (2 - col)) & 1:
					bits |= 1 << r
			_letreiro.append(bits)
		_letreiro.append(0)


## vitrine da mesa: 4 animacoes que se revezam (troca suave a cada 8 s)
func _pintar_vitrine(cores: PackedColorArray) -> void:
	var ciclo := 8.0
	var k := int(t / ciclo) % 4
	var f := fmod(t, ciclo)
	var mistura := clampf((f - (ciclo - 1.0)) / 1.0, 0.0, 1.0)
	for c in N:
		var a := _padrao(k, c)
		if mistura > 0.0:
			a = a.lerp(_padrao((k + 1) % 4, c), mistura)
		cores[c] = a
	# gotas de luz aleatorias (efeito "ondas")
	if randf() < get_process_delta_time() * 1.6:
		_ondas_menu.append({"c": randi() % N, "t0": t, "cor": _paleta(randf())})


func _padrao(k: int, c: int) -> Color:
	var x := c % LADO
	var y := c / LADO
	match k:
		0:  # aurora
			var v := 0.16 + 0.12 * sin(t * 2.0 - (x + y) * 0.45)
			return Jogos.escala(_paleta(t * 0.05 + x * 0.035 + y * 0.025), v)
		1:  # espiral
			var d := Vector2(x - 5.5, y - 5.5)
			var ang := atan2(d.y, d.x)
			var v := 0.5 + 0.5 * sin(ang * 3.0 + d.length() * 0.9 - t * 3.0)
			return Jogos.escala(_paleta(d.length() * 0.06 - t * 0.08), 0.04 + 0.3 * pow(v, 3.0))
		2:  # letreiro GRID BLAST (lido dos dois lados da mesa)
			var o := int(t * 7.0)
			var tam := _letreiro.size()
			var fundo := Jogos.escala(Arte.VIOLETA, 0.025 + 0.015 * sin(t * 2.0 + x * 0.5))
			if y >= 6 and y <= 10:
				if (_letreiro[(x + o) % tam] >> (y - 6)) & 1:
					return Jogos.escala(_paleta(x * 0.06 + t * 0.1), 0.55)
			elif y >= 1 and y <= 5:
				if (_letreiro[((LADO - 1 - x) + o) % tam] >> (5 - y)) & 1:
					return Jogos.escala(_paleta(0.5 + x * 0.06 + t * 0.1), 0.55)
			return fundo
		_:  # chuva de estrelas
			var fase := fmod(t * (0.35 + 0.05 * (x % 3)) + x * 0.37, 1.0)
			var cabeca := fase * 14.0 - 1.0
			var dist := cabeca - y
			if dist >= 0.0 and dist < 4.0:
				return Jogos.escala(_paleta(x * 0.08), 0.5 * pow(1.0 - dist / 4.0, 1.6))
			return Color(0.01, 0.012, 0.025)


func _pintar_ondas_menu(cores: PackedColorArray) -> void:
	var vivas: Array[Dictionary] = []
	for o in _ondas_menu:
		var e: float = t - float(o["t0"])
		if e > 0.9:
			continue
		vivas.append(o)
		var c0: int = o["c"]
		var ox := c0 % LADO + 0.5
		var oy := c0 / LADO + 0.5
		var raio := e * 11.0
		var forca := 0.7 * (1.0 - e / 0.9)
		var cor: Color = o["cor"]
		for c in N:
			var d := Vector2(c % LADO + 0.5 - ox, c / LADO + 0.5 - oy).length()
			var a := exp(-pow((d - raio) / 0.9, 2.0)) * forca
			if a > 0.03:
				cores[c] = Jogos.somar(cores[c], Jogos.escala(cor, a))
	_ondas_menu = vivas


func _pintar_faixas(cores: PackedColorArray, lista_cores: Array, numeros: Array) -> void:
	for c in N:
		var f := (c % LADO) / 4
		var k: Color = lista_cores[f]
		var y := c / LADO
		var onda := 0.5 + 0.5 * sin(t * 3.0 - absf(y - 5.5) * 0.7 + f * 2.1)
		cores[c] = Jogos.escala(k, 0.08 + 0.12 * onda)
	for f in 3:
		var k: Color = lista_cores[f]
		_digito(cores, numeros[f], f * 4, 1, true, k.lerp(Color.WHITE, 0.3))       # lido de cima
		_digito(cores, numeros[f], f * 4 + 1, 6, false, k.lerp(Color.WHITE, 0.3))  # lido de baixo


func _pintar_contagem(cores: PackedColorArray) -> void:
	var f := fmod(t_estado, 1.0)
	for c in N:
		var p := Jogos.dono_da_celula(c, n_jog)
		if p < 0:
			cores[c] = Color.BLACK
			continue
		# a zona "enche" da borda do jogador para o meio a cada segundo
		var b := Jogos.borda_do_jogador(p, n_jog)
		var dist := absf(float(c / LADO - b)) / 5.0
		var cheio := 1.0 if dist <= f * 1.4 else 0.0
		cores[c] = Jogos.escala(Jogos.CORES_JOG[p], 0.1 + 0.16 * cheio)
	var d := clampi(3 - int(t_estado), 1, 3)
	for p in n_jog:
		_digito_na_zona(cores, d, p)


func _digito_na_zona(cores: PackedColorArray, d: int, p: int) -> void:
	var x0 := 99
	var x1 := -1
	var y0 := 99
	for c in N:
		if Jogos.dono_da_celula(c, n_jog) == p:
			x0 = mini(x0, c % LADO)
			x1 = maxi(x1, c % LADO)
			y0 = mini(y0, c / LADO)
	var de_cima := Jogos.borda_do_jogador(p, n_jog) == 0
	var x := x0 + (x1 - x0 + 1 - 3) / 2
	_digito(cores, d, x, y0 if de_cima else y0 + 1, de_cima, Color.WHITE)


## de_cima = lido por quem esta na borda de cima (o numero fica girado 180 graus)
func _digito(cores: PackedColorArray, d: int, x0: int, y0: int, de_cima: bool, cor: Color) -> void:
	var linhas: Array = FONTE[d]
	for gy in 5:
		for gx in 3:
			if (int(linhas[gy]) >> (2 - gx)) & 1 == 0:
				continue
			var x := x0 + (2 - gx if de_cima else gx)
			var y := y0 + (4 - gy if de_cima else gy)
			if x >= 0 and x < LADO and y >= 0 and y < LADO:
				cores[y * LADO + x] = cor


func _pintar_fim(cores: PackedColorArray, delta: float) -> void:
	var k: Color = Color.WHITE if empate else Jogos.CORES_JOG[ranking[0]]
	if jogo is Jogos.Territorio:
		jogo.pintar(cores)  # mostra como a mesa terminou
		var v := 0.5 + 0.5 * sin(t * 5.0)
		for c in N:
			if (jogo as Jogos.Territorio).cor[c] == ranking[0] and not empate:
				cores[c] = Jogos.escala(k, 0.55 + 0.45 * v)
	else:
		for c in N:
			var y := c / LADO
			var x := c % LADO
			cores[c] = Jogos.escala(k, 0.1 + 0.08 * sin(t * 3.0 - Vector2(x - 5.5, y - 5.5).length() * 0.8))
	# fogos de artificio
	_prox_fogo -= delta
	if _prox_fogo <= 0.0 and t_estado < 10.0:
		_prox_fogo = 0.3
		_fogos.append({"x": randf_range(1.5, 10.5), "y": randf_range(1.5, 10.5), "t0": t,
			"cor": k if randf() < 0.6 else (Arte.OURO if randf() < 0.5 else Color.WHITE)})
	var vivos: Array[Dictionary] = []
	for f in _fogos:
		var e: float = t - float(f["t0"])
		if e > 0.8:
			continue
		vivos.append(f)
		var cor: Color = f["cor"]
		var raio := e * 10.0
		for c in N:
			var d := Vector2(c % LADO + 0.5 - float(f["x"]), c / LADO + 0.5 - float(f["y"])).length()
			var a := exp(-pow((d - raio) / 0.8, 2.0)) * (1.0 - e / 0.8)
			if a > 0.03:
				cores[c] = Jogos.somar(cores[c], Jogos.escala(cor, a))
	_fogos = vivos


# =============================================================================
#  ANIMACOES DA TV (particulas, contagem dos pontos, mesa 3D, qualidade)
# =============================================================================

func _atualizar_visual(delta: float) -> void:
	# mesa 3D: cada tela tem a sua posicao, e a mesa "voa" suave de uma para outra
	var alvo: Array
	match estado:
		ATRACAO:
			alvo = [Vector2(1340, 575 + 8.0 * sin(t * 0.9)), 880.0, 640.0, 560.0, 1.0]
		CONTAGEM:
			alvo = [Vector2(960, 610), 1000.0, 740.0, 600.0, 1.0]
		JOGO:
			alvo = [Vector2(960, 600), 780.0, 580.0, 520.0, 1.0]
		_:
			alvo = [Vector2(960, 1500), 700.0, 520.0, 420.0, 0.0]
	var k := 1.0 - exp(-delta * 5.0)
	_esp_atual[0] = (_esp_atual[0] as Vector2).lerp(alvo[0], k)
	for i in range(1, 5):
		_esp_atual[i] = lerpf(_esp_atual[i], alvo[i], k)
	espelho.definir(_esp_atual[0], _esp_atual[1], _esp_atual[2], _esp_atual[3])
	espelho.opacidade = _esp_atual[4]
	espelho.visivel = _esp_atual[4] > 0.01
	espelho.atualizar(mesa.cores, t)
	# pontos contando
	if jogo != null:
		for p in 4:
			var alvo_p := float(jogo.pontos[p])
			_pontos_vis[p] = lerpf(_pontos_vis[p], alvo_p, 1.0 - exp(-delta * (10.0 if estado == JOGO else 2.2)))
			if absf(_pontos_vis[p] - alvo_p) < 0.6:
				_pontos_vis[p] = alvo_p
			_pulso[p] = maxf(0.0, _pulso[p] - delta * 3.0)
	# particulas
	var i := 0
	while i < _p_pos.size():
		_p_vida[i] -= delta
		if _p_vida[i] <= 0.0:
			var u := _p_pos.size() - 1
			_p_pos[i] = _p_pos[u]
			_p_vel[i] = _p_vel[u]
			_p_vida[i] = _p_vida[u]
			_p_dur[i] = _p_dur[u]
			_p_tam[i] = _p_tam[u]
			_p_cor[i] = _p_cor[u]
			for arr in [_p_pos, _p_vel, _p_vida, _p_dur, _p_tam, _p_cor]:
				arr.resize(u)
			continue
		_p_vel[i] = _p_vel[i] * exp(-delta * 2.6) + Vector2(0, 260.0 * delta)
		_p_pos[i] += _p_vel[i] * delta
		i += 1
	# fogos na TV (fim)
	if estado == FIM and t_estado < 10.0 and fmod(t_estado, 0.55) < delta:
		var k2: Color = Color.WHITE if empate else Jogos.CORES_JOG[ranking[0]]
		_faiscas(Vector2(randf_range(200, W - 200), randf_range(120, 520)), k2 if randf() < 0.6 else Arte.OURO,
			40, 720.0, 30.0)
	# logo: degrade e brilho passando
	mat_logo.set_shader_parameter("faixa", arte.faixa_blast)
	mat_logo.set_shader_parameter("brilho", fmod(t * 0.22, 1.8) - 0.4)


func _faiscas(pos: Vector2, cor: Color, n: int, vel: float, tam: float) -> void:
	for k in n:
		if _p_pos.size() >= MAX_PART:
			return
		var a := randf() * TAU
		_p_pos.append(pos)
		_p_vel.append(Vector2.from_angle(a) * vel * randf_range(0.3, 1.0))
		var d := randf_range(0.35, 0.8)
		_p_vida.append(d)
		_p_dur.append(d)
		_p_tam.append(tam * randf_range(0.5, 1.2))
		_p_cor.append(cor)


func _medir_fps(delta: float) -> void:
	if not QUALIDADE_AUTO or _fps_medido or qualidade == 0 or estado != JOGO or t_estado < 4.0:
		return
	_fps_soma += delta
	_fps_n += 1
	if _fps_n >= 240:
		_fps_medido = true
		var fps := _fps_n / _fps_soma
		if fps < 45.0:
			qualidade = 0
			print("Qualidade visual reduzida (%.0f quadros/s)" % fps)


## onde fica o cartao de cada jogador: do lado da TV em que ele esta na mesa
func _calcular_cartoes() -> void:
	var esq: Array[int] = []
	var dir: Array[int] = []
	var profundidade: Array[float] = [0, 0, 0, 0]
	for p in n_jog:
		var soma := Vector2.ZERO
		var cont := 0
		for c in N:
			if Jogos.dono_da_celula(c, n_jog) == p:
				soma += Vector2((c % LADO + 0.5) / LADO, (c / LADO + 0.5) / LADO)
				cont += 1
		var s := espelho.s_de_mesa(soma / cont)
		profundidade[p] = s.y
		if s.x < 0.5:
			esq.append(p)
		else:
			dir.append(p)
		_lado_cartao[p] = -1 if s.x < 0.5 else 1
	var por_prof := func(a: int, b: int) -> bool: return profundidade[a] < profundidade[b]
	esq.sort_custom(por_prof)
	dir.sort_custom(por_prof)
	var larg := 500.0
	var y0 := 270.0
	var y1 := 900.0
	for lado in 2:
		var lista := esq if lado == 0 else dir
		var x := 64.0 if lado == 0 else W - 64.0 - larg
		var n := lista.size()
		for i in n:
			var alt := (y1 - y0 - 24.0 * (n - 1)) / maxi(n, 1)
			_cartoes[lista[i]] = Rect2(x, y0 + i * (alt + 24.0), larg, alt)
		if n == 0:
			_rect_meta = Rect2(x, y0, larg, y1 - y0)


# =============================================================================
#  CAMADAS DA TV
# =============================================================================

func _d_fundo() -> void:
	var ci := c_fundo
	ci.draw_rect(Rect2(0, 0, W, H), Arte.FUNDO)
	ci.draw_texture_rect(arte.tex_brilho, Rect2(-300, -1100, W + 600, 1800), false, Color(0.09, 0.12, 0.26, 0.85))
	if qualidade > 0:
		ci.draw_texture_rect(arte.tex_pontos, Rect2(0, 0, W, H), true, Color(0.6, 0.7, 1.0, 0.075))


func _d_aurora() -> void:
	var ci := c_aurora
	var forca := 1.0 if qualidade > 0 else 0.7
	var blobs := [
		[Arte.CIANO, Vector2(380 + 260 * sin(t * 0.11), 260 + 120 * cos(t * 0.13)), 1300.0, 0.13],
		[Arte.ROSA, Vector2(1560 + 240 * cos(t * 0.09), 820 + 140 * sin(t * 0.12)), 1300.0, 0.11],
		[Arte.VIOLETA, Vector2(960 + 500 * sin(t * 0.07 + 1.0), 560 + 200 * sin(t * 0.1)), 1500.0, 0.10],
	]
	if qualidade > 0:
		blobs.append([Arte.AZUL, Vector2(300 + 200 * cos(t * 0.08), 900 + 100 * sin(t * 0.15)), 1100.0, 0.08])
	for b in blobs:
		var tam: float = b[2]
		var cor: Color = b[0]
		ci.draw_texture_rect(arte.tex_brilho, Rect2((b[1] as Vector2) - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), false,
			Color(cor, float(b[3]) * forca))
	# luz da mesa 3D iluminando o "chao"
	if espelho.visivel:
		var cc := espelho.cantos_moldura()
		var centro := (cc[0] + cc[1] + cc[2] + cc[3]) * 0.25
		var larg := (cc[2].x - cc[3].x) * 1.5
		var cor := _cor_media * 3.0
		ci.draw_texture_rect(arte.tex_brilho, Rect2(centro - Vector2(larg * 0.5, larg * 0.42), Vector2(larg, larg * 0.84)),
			false, Color(cor.r, cor.g, cor.b, 0.55 * espelho.opacidade))
	match estado:
		JOGO:
			for p in n_jog:
				var r := _cartoes[p]
				var k: Color = Jogos.CORES_JOG[p]
				var tam := r.size.y * 1.6
				ci.draw_texture_rect(arte.tex_brilho, Rect2(r.get_center() - Vector2(tam, tam) * 0.5, Vector2(tam, tam)), false,
					Color(k, 0.07 + 0.12 * _pulso[p]))
		FIM:
			var k: Color = Color.WHITE if empate else Jogos.CORES_JOG[ranking[0]]
			ci.draw_texture_rect(arte.tex_brilho, Rect2(Vector2(W * 0.5 - 900, -500), Vector2(1800, 1100)), false,
				Color(k, 0.22 + 0.06 * sin(t * 2.0)))


func _d_vinheta() -> void:
	var ci := c_vinheta
	ci.draw_texture_rect(arte.tex_vinheta, Rect2(-80, -60, W + 160, H + 120), false, Color(0, 0, 0, 0.9))
	if estado == JOGO and jogo != null and jogo.duracao - jogo.t <= 10.0:
		var pulso := 0.5 + 0.5 * cos(fmod(jogo.t, 1.0) * TAU)
		ci.draw_texture_rect(arte.tex_vinheta, Rect2(-80, -60, W + 160, H + 120), false, Color(Arte.PERIGO, 0.22 * pulso))


func _d_ui() -> void:
	match estado:
		ATRACAO:
			_ui_atracao()
		JOGADORES:
			_ui_jogadores()
		ESCOLHA:
			_ui_escolha()
		CONTAGEM:
			_ui_contagem()
		JOGO:
			_ui_jogo()
		FIM:
			_ui_fim()
	_rodape()


func _d_logo() -> void:
	var ci := c_logo
	var hero := estado == ATRACAO and _cena_vitrine() == 0
	if hero:
		var a := _alfa_cena()
		arte.logo_grande(ci, Vector2(92, 250 + 30.0 * (1.0 - a)), 178, t, a)
	else:
		arte.logo_linha(ci, Vector2(72, 44), 64, t)
	arte.logo_empresa(ci, Vector2(W - 72, 46), 60, true)


func _d_luz() -> void:
	var ci := c_luz
	for i in _p_pos.size():
		var a := _p_vida[i] / _p_dur[i]
		var s := _p_tam[i] * (0.4 + 0.6 * a)
		ci.draw_texture_rect(arte.tex_brilho, Rect2(_p_pos[i] - Vector2(s, s) * 0.5, Vector2(s, s)), false,
			Color(_p_cor[i], a * 0.9))
	match estado:
		ATRACAO:
			var r := _rect_cta()
			var p := 0.5 + 0.5 * sin(t * 3.2)
			ci.draw_texture_rect(arte.tex_brilho, r.grow(70), false, Color(Arte.CIANO, 0.10 + 0.12 * p))
		JOGO:
			var resta := jogo.duracao - jogo.t
			var cor := Arte.PERIGO if resta <= 10.0 else Arte.ROSA
			var pulso := 0.5 + 0.5 * cos(fmod(jogo.t, 1.0) * TAU) if resta <= 10.0 else 0.4
			ci.draw_texture_rect(arte.tex_brilho, Rect2(Vector2(960, 108) - Vector2(210, 210), Vector2(420, 420)), false,
				Color(cor, 0.16 + 0.2 * pulso))
			if not _anuncio.is_empty():
				var e: float = t - float(_anuncio["t0"])
				if e < 1.6:
					var a := Arte.sai(e / 0.2) * (1.0 - Arte.sai((e - 1.2) / 0.4))
					var w := 1300.0 * Arte.sai(e / 0.35)
					ci.draw_texture_rect(arte.tex_raio, Rect2(960 - w * 0.5, 262, w, 70), false, Color(_anuncio["cor"], 0.5 * a))


func _d_frente() -> void:
	var ci := c_frente
	match estado:
		CONTAGEM:
			_frente_contagem()
		JOGO:
			_frente_jogo()
		FIM:
			_frente_fim()
	for pp in _popups:
		var e: float = t - float(pp["t0"])
		var dur: float = pp["dur"]
		if e > dur:
			continue
		var esc := 0.55 + 0.45 * Arte.sai_volta(e / 0.22)
		var a := 1.0 - Arte.sai((e - dur * 0.65) / (dur * 0.35))
		var pos: Vector2 = pp["pos"] + Vector2(0, -90.0 * Arte.sai(e / dur))
		var cor: Color = pp["cor"]
		arte.txt_escala(ci, arte.titulo, pos, pp["txt"], pp["tam"], Color(cor, a), esc, Color(cor, a))
	_popups = _popups.filter(func(pp: Dictionary) -> bool: return t - float(pp["t0"]) <= float(pp["dur"]))
	if qualidade > 0:
		var o := Vector2(randf() * 256.0, randf() * 256.0)
		ci.draw_texture_rect(arte.tex_granulado, Rect2(-o, Vector2(W, H) + o), true, Color(1, 1, 1, 0.035))


func _d_transicao() -> void:
	var e := t - _t_trans0
	if e > DURACAO_TRANSICAO:
		return
	var ci := c_transicao
	var q := 120.0
	for j in 9:
		for i in 16:
			var atraso := (i + j) * 0.022
			var f := clampf((e - atraso) / 0.32, 0.0, 1.0)
			var s := 1.0 - Arte.sai(f)
			if s <= 0.01:
				continue
			var tam := q * s
			var r := Rect2(Vector2(i * q + (q - tam) * 0.5, j * q + (q - tam) * 0.5), Vector2(tam, tam))
			ci.draw_rect(r, Arte.FUNDO2)
			if s < 0.9:
				ci.draw_rect(r, Color(_paleta((i + j) * 0.04), 0.6 * s), false, 2.0)


# =============================================================================
#  TELAS
# =============================================================================

func _cena_vitrine() -> int:
	return int(t_estado / 9.0) % 3


func _alfa_cena() -> float:
	var f := fmod(t_estado, 9.0)
	return Arte.sai(f / 0.7) * (1.0 - Arte.sai((f - 8.4) / 0.6))


func _rect_cta() -> Rect2:
	return Rect2(88, 852, 720, 104)


# ---- vitrine ---------------------------------------------------------------------

func _ui_atracao() -> void:
	var ci := c_ui
	_lastro_mesa()
	var cena := _cena_vitrine()
	var a := _alfa_cena()
	var dx := -40.0 * (1.0 - a)
	match cena:
		0:
			arte.txt(ci, arte.rotulo, Vector2(96 + dx, 228), "MESA ARCADE INTERATIVA", 22, Color(Arte.CIANO, a))
			arte.txt(ci, arte.texto, Vector2(96 + dx, 690), "A mesa de luz que reage ao seu toque.", 34, Color(Arte.TEXTO2, a))
			var x := 96.0 + dx
			for s in ["1, 2 OU 4 JOGADORES", "3 JOGOS", "GANHE TICKETS"]:
				var r := arte.chip(ci, Vector2(x, 728), s, 17, Color(1, 1, 1, 0.08 * a), Color(Arte.TEXTO, a))
				x = r.end.x + 14.0
		1:
			arte.txt(ci, arte.rotulo, Vector2(96 + dx, 228), "3 JOGOS · UMA MESA", 22, Color(Arte.CIANO, a))
			for j in 3:
				var aj := Arte.sai((fmod(t_estado, 9.0) - 0.15 * j) / 0.6) * a
				var r := Rect2(88 + dx - 30.0 * (1.0 - aj), 262 + j * 186, 800, 164)
				var k: Color = Jogos.CORES_MENU[j]
				arte.painel(ci, r, k, 0.2, 26, aj)
				var mini := Rect2(r.position + Vector2(26, 26), Vector2(112, 112))
				arte.mini_mesa(ci, mini, func(c: int) -> Color: return _cor_previa(j, c, 2, Color(1, 1, 1, aj)))
				arte.txt(ci, arte.titulo, Vector2(r.position.x + 172, r.position.y + 66), Jogos.NOMES[j], 34, Color(Arte.TEXTO, aj))
				arte.chip(ci, Vector2(r.end.x - 26, r.position.y + 28), Jogos.ETIQUETAS[j], 14, Color(k, 0.18 * aj), Color(k, aj),
					null, 1)
				var linhas := _quebrar(Jogos.RESUMOS[j], arte.leve, 21, r.size.x - 200)
				for li in mini(2, linhas.size()):
					arte.txt(ci, arte.leve, Vector2(r.position.x + 172, r.position.y + 104 + li * 28), linhas[li], 21,
						Color(Arte.TEXTO2, aj))
		2:
			arte.txt(ci, arte.rotulo, Vector2(96 + dx, 228), "HALL DA FAMA", 22, Color(Arte.OURO, a))
			arte.icone_trofeu(ci, Vector2(130 + dx, 300), 70, Color(Arte.OURO, a))
			arte.txt(ci, arte.titulo, Vector2(184 + dx, 322), "RECORDES", 64, Color(Arte.TEXTO, a))
			for j in 3:
				var aj := Arte.sai((fmod(t_estado, 9.0) - 0.15 * j) / 0.6) * a
				var r := Rect2(88 + dx - 30.0 * (1.0 - aj), 372 + j * 152, 800, 134)
				var k: Color = Jogos.CORES_MENU[j]
				arte.painel(ci, r, k, 0.15, 24, aj)
				arte.txt(ci, arte.forte, Vector2(r.position.x + 30, r.position.y + 50), Jogos.NOMES[j], 26, Color(Arte.TEXTO, aj))
				for m in 3:
					var x := r.position.x + 30 + m * 256
					arte.txt(ci, arte.rotulo, Vector2(x, r.position.y + 86), NOMES_MODO[m], 14, Color(Arte.TEXTO3, aj))
					var v := int(recordes.get("%d_%d" % [j, OPCOES_JOG[m]], 0))
					arte.txt(ci, arte.titulo, Vector2(x, r.position.y + 118), Arte.milhar(v) if v > 0 else "—", 28,
						Color(k if v > 0 else Arte.TEXTO3, aj))
	# chamada
	var r := _rect_cta()
	var p := 0.5 + 0.5 * sin(t * 3.2)
	arte.caixa(ci, r, Color(0.06, 0.09, 0.17, 0.92), 52, 2, Color(Arte.CIANO, 0.45 + 0.4 * p), 18, Color(Arte.CIANO, 0.25))
	arte.icone_toque(ci, r.position + Vector2(58, 52), 64, Arte.CIANO, t)
	arte.txt_meio(ci, arte.forte, Vector2(r.position.x + 112, r.position.y + 52), "TOQUE NA MESA PARA JOGAR", 30,
		Arte.TEXTO, -1)


## espessura da mesa 3D (desenhada antes do shader, por baixo)
func _lastro_mesa() -> void:
	if not espelho.visivel:
		return
	var ci := c_ui
	var cc := espelho.cantos_moldura()
	var esp: float = 30.0 * (float(_esp_atual[3]) / 560.0)
	var a := espelho.opacidade
	var topo := Color(0.1, 0.12, 0.2, a)
	var base := Color(0.02, 0.025, 0.04, a)
	for lado in [[cc[0], cc[3]], [cc[1], cc[2]]]:
		var l: Array = lado
		var p0: Vector2 = l[0]
		var p1: Vector2 = l[1]
		ci.draw_polygon(PackedVector2Array([p0, p1, p1 + Vector2(0, esp), p0 + Vector2(0, esp * 0.5)]),
			PackedColorArray([base, topo, base, base]))
	ci.draw_polygon(PackedVector2Array([cc[3], cc[2], cc[2] + Vector2(0, esp), cc[3] + Vector2(0, esp)]),
		PackedColorArray([topo, topo, base, base]))
	ci.draw_line(cc[3] + Vector2(6, esp), cc[2] + Vector2(-6, esp), Color(Arte.CIANO, 0.18 * a), 2.0, true)


# ---- quantos jogadores / qual jogo ---------------------------------------------

func _cabecalho_passo(passo: int) -> void:
	var ci := c_ui
	var itens := ["JOGADORES", "JOGO"]
	var x := W * 0.5 - 220.0
	for i in 2:
		var ativo := i == passo
		var feito := i < passo
		var cor := Arte.CIANO if (ativo or feito) else Color(1, 1, 1, 0.18)
		ci.draw_circle(Vector2(x + 18, 76), 18, cor if ativo or feito else Color(0, 0, 0, 0))
		ci.draw_arc(Vector2(x + 18, 76), 18, 0, TAU, 32, cor, 2.0, true)
		arte.txt_meio(ci, arte.forte, Vector2(x + 18, 76), str(i + 1), 18, Arte.FUNDO if ativo or feito else Arte.TEXTO3)
		arte.txt_meio(ci, arte.rotulo, Vector2(x + 48, 76), itens[i], 17, Arte.TEXTO if ativo else Arte.TEXTO3, -1)
		if i == 0:
			ci.draw_line(Vector2(x + 190, 76), Vector2(x + 250, 76), Color(1, 1, 1, 0.2), 2.0)
		x += 260.0


func _titulo_menu(titulo: String, sub: String) -> void:
	var ci := c_ui
	var a := Arte.sai(t_estado / 0.5)
	arte.neon(ci, arte.titulo, Vector2(W * 0.5, 232 + 20.0 * (1.0 - a)), titulo, 66, Color(Arte.TEXTO, a), Color(Arte.CIANO, a),
		0, 0.6)
	arte.txt(ci, arte.texto, Vector2(W * 0.5, 282), sub, 26, Color(Arte.TEXTO3, a), 0)


func _rects_cartoes() -> Array[Rect2]:
	var larg := 530.0
	var gap := 50.0
	var x0 := (W - 3.0 * larg - 2.0 * gap) * 0.5
	var r: Array[Rect2] = []
	for i in 3:
		var e := Arte.sai_volta((t_estado - 0.08 * i) / 0.55)
		r.append(Rect2(x0 + i * (larg + gap), 318 + 90.0 * (1.0 - e) + 6.0 * sin(t * 1.4 + i), larg, 640))
	return r


func _ui_jogadores() -> void:
	var ci := c_ui
	_cabecalho_passo(0)
	_titulo_menu("QUANTOS JOGADORES?", "Toque na faixa da mesa com o número")
	var rs := _rects_cartoes()
	for i in 3:
		var r := rs[i]
		var k: Color = CORES_FAIXA_JOG[i]
		var a := Arte.sai((t_estado - 0.08 * i) / 0.4)
		var pulso := 0.5 + 0.5 * sin(t * 3.0 + i * 2.1)
		arte.painel(ci, r, k, 0.3 + 0.5 * pulso, 30, a)
		arte.chip(ci, r.position + Vector2(32, 30), "FAIXA %d" % (i + 1), 15, Color(k, a), Color(Arte.FUNDO, a))
		arte.icone_faixa(ci, Rect2(r.end.x - 32 - 84, r.position.y + 38, 84, 24), i, Color(k, a))
		arte.neon(ci, arte.titulo, r.position + Vector2(30, 250), str(OPCOES_JOG[i]), 190, Color(k, a), Color(k, a), -1, 0.9)
		var xn := r.position.x + 32 + arte.larg(arte.titulo, str(OPCOES_JOG[i]), 190) + 22
		var tam_modo := arte.tam_que_cabe(arte.titulo, NOMES_MODO[i], 42, r.end.x - 28 - xn)
		arte.txt(ci, arte.titulo, Vector2(xn, r.position.y + 176), NOMES_MODO[i], tam_modo, Color(Arte.TEXTO, a))
		arte.txt(ci, arte.rotulo, Vector2(xn, r.position.y + 216), "JOGADOR" if OPCOES_JOG[i] == 1 else "JOGADORES", 16,
			Color(Arte.TEXTO3, a))
		# mesa em miniatura com as zonas (como a TV mostra a mesa)
		var mini := Rect2(r.position + Vector2((r.size.x - 236) * 0.5, 276), Vector2(236, 236))
		var nj: int = OPCOES_JOG[i]
		arte.mini_mesa(ci, mini, func(c: int) -> Color:
			var p := Jogos.dono_da_celula(_mapa_giro[c], nj)
			var cor: Color = Color(1, 1, 1, 0.06) if p < 0 else Jogos.CORES_JOG[p]
			return Color(cor, (0.95 if p >= 0 else 0.06) * a))
		for p in nj:
			var centro := _centro_zona_mini(mini, p, nj)
			arte.chip(ci, centro - Vector2(0, 17), "P%d" % (p + 1), 17, Color(Arte.FUNDO, 0.88 * a),
				Color(Jogos.CORES_JOG[p], a), arte.titulo, 0, 12.0)
		var linhas := _quebrar(DESCR_JOG[i], arte.texto, 22, r.size.x - 64)
		for li in linhas.size():
			arte.txt(ci, arte.texto, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 560 + li * 32), linhas[li], 22,
				Color(Arte.TEXTO2, a), 0)


func _centro_zona_mini(mini: Rect2, p: int, nj: int) -> Vector2:
	var soma := Vector2.ZERO
	var n := 0
	for i in N:
		if Jogos.dono_da_celula(_mapa_giro[i], nj) == p:
			soma += Vector2(i % LADO + 0.5, i / LADO + 0.5)
			n += 1
	return mini.position + soma / maxf(1.0, n) * (mini.size.x / LADO)


func _ui_escolha() -> void:
	var ci := c_ui
	_cabecalho_passo(1)
	_titulo_menu("ESCOLHA O JOGO", "%s · %d %s · toque na faixa da mesa" % [NOMES_MODO[OPCOES_JOG.find(n_jog)], n_jog,
		"jogador" if n_jog == 1 else "jogadores"])
	var rs := _rects_cartoes()
	for i in 3:
		var r := rs[i]
		var k: Color = Jogos.CORES_MENU[i]
		var a := Arte.sai((t_estado - 0.08 * i) / 0.4)
		var pulso := 0.5 + 0.5 * sin(t * 3.0 + i * 2.1)
		arte.painel(ci, r, k, 0.3 + 0.5 * pulso, 30, a)
		arte.chip(ci, r.position + Vector2(32, 30), "FAIXA %d" % (i + 1), 15, Color(k, a), Color(Arte.FUNDO, a))
		arte.chip(ci, Vector2(r.end.x - 32, r.position.y + 30), Jogos.ETIQUETAS[i], 15, Color(k, 0.16 * a), Color(k, a), null, 1)
		var mini := Rect2(r.position + Vector2((r.size.x - 250) * 0.5, 96), Vector2(250, 250))
		var j := i
		arte.mini_mesa(ci, mini, func(c: int) -> Color: return _cor_previa(j, c, n_jog, Color(1, 1, 1, a)))
		var nome: String = Jogos.NOMES[i]
		var tam := arte.tam_que_cabe(arte.titulo, nome, 40, r.size.x - 64)
		arte.txt(ci, arte.titulo, Vector2(r.position.x + 32, r.position.y + 420), nome, tam, Color(Arte.TEXTO, a))
		var linhas := _quebrar(Jogos.RESUMOS[i], arte.leve, 21, r.size.x - 64)
		for li in mini(4, linhas.size()):
			arte.txt(ci, arte.leve, Vector2(r.position.x + 32, r.position.y + 462 + li * 29), linhas[li], 21, Color(Arte.TEXTO2, a))
		var rec := int(recordes.get("%d_%d" % [i, n_jog], 0))
		arte.icone_trofeu(ci, Vector2(r.position.x + 50, r.end.y - 50), 34, Color(Arte.OURO, a))
		arte.txt(ci, arte.rotulo, Vector2(r.position.x + 80, r.end.y - 44), "RECORDE", 15, Color(Arte.TEXTO3, a))
		arte.txt(ci, arte.titulo, Vector2(r.end.x - 32, r.end.y - 40), Arte.milhar(rec) if rec > 0 else "—", 28,
			Color(k, a), 1)


## previa animada de cada jogo nos cartoes (mesa achatada, vista de cima)
func _cor_previa(j: int, c: int, nj: int, mod: Color) -> Color:
	var x := c % LADO
	var y := c / LADO
	var p := Jogos.dono_da_celula(c, nj)
	var base: Color = Color(0.03, 0.035, 0.05) if p < 0 else Jogos.escala(Jogos.CORES_JOG[p], 0.16)
	var k := base
	match j:
		0:
			if p >= 0:
				var h := fmod(sin(c * 12.9898 + floorf(t * 1.6 + c * 0.13) * 78.233) * 43758.5, 1.0)
				if absf(h) < 0.55:
					var dono := p
					if nj > 1 and absf(h) < 0.12:
						dono = (p + 1) % nj
					k = Jogos.CORES_JOG[dono]
		1:
			if p >= 0:
				var b := Jogos.borda_do_jogador(p, nj)
				var dir := -1.0 if b == 0 else 1.0
				var fase := fmod(t * 0.55 + x * 0.41 + p * 0.3, 1.0)
				var gy := (5.5 if dir < 0 else 6.5) + dir * fase * 6.5
				var d := (y + 0.5 - gy) * dir
				if d <= 0.5 and d > -2.5:
					var ouro := x % 5 == 2
					var cor: Color = Arte.OURO if ouro else Jogos.CORES_JOG[p].lerp(Color.WHITE, 0.2)
					k = Jogos.somar(base, Jogos.escala(cor, clampf(1.0 + d * 0.45, 0.0, 1.0)))
		2:
			var bx := 0.5 + absf(fmod(t * 4.1, 22.0) - 11.0)
			var by := 0.5 + absf(fmod(t * 5.3, 22.0) - 11.0)
			var d := Vector2(x + 0.5 - bx, y + 0.5 - by).length()
			if d < 1.4:
				k = Jogos.somar(base, Jogos.escala(Color.WHITE, 1.0 - d / 1.4))
	return Color(k.r * mod.r, k.g * mod.g, k.b * mod.b, mod.a)


# ---- 3, 2, 1 --------------------------------------------------------------------

func _ui_contagem() -> void:
	var ci := c_ui
	_lastro_mesa()
	var a := Arte.sai(t_estado / 0.4)
	arte.neon(ci, arte.titulo, Vector2(W * 0.5, 196), "PREPARE-SE!", 70, Color(Arte.TEXTO, a), Color(Arte.ROSA, a), 0, 0.8)
	arte.chip(ci, Vector2(W * 0.5, 226), "%s · %s" % [jogo.nome, NOMES_MODO[OPCOES_JOG.find(n_jog)]], 16,
		Color(1, 1, 1, 0.08 * a), Color(Arte.TEXTO2, a), null, 0)


func _frente_contagem() -> void:
	var ci := c_frente
	# onde cada jogador fica
	for p in n_jog:
		var centro := _centro_zona_tela(p)
		var k: Color = Jogos.CORES_JOG[p]
		var r := arte.chip(ci, centro + Vector2(0, -26), "P%d" % (p + 1), 20, k, Arte.FUNDO, arte.titulo, 0)
		ci.draw_arc(r.get_center(), r.size.x * 0.75 + 8.0 * sin(t * 6.0), 0, TAU, 40, Color(k, 0.5), 3.0, true)
	var d := clampi(3 - int(t_estado), 1, 3)
	var f := fmod(t_estado, 1.0)
	var esc := 1.25 - 0.25 * Arte.sai(f / 0.25)
	var a := 1.0 - Arte.sai((f - 0.85) / 0.15)
	var centro_tela := Vector2(W * 0.5, 620)
	arte.anel(ci, centro_tela, 190, 10, 1.0 - f, Color(Arte.ROSA, 0.9 * a), Color(1, 1, 1, 0.08 * a))
	arte.txt_escala(ci, arte.titulo, centro_tela, str(d), 260, Color(1, 1, 1, a), esc, Color(Arte.ROSA, a))


func _centro_zona_tela(p: int) -> Vector2:
	var soma := Vector2.ZERO
	var n := 0
	for c in N:
		if Jogos.dono_da_celula(c, n_jog) == p:
			soma += Vector2((c % LADO + 0.5) / LADO, (c / LADO + 0.5) / LADO)
			n += 1
	return espelho.tela_de_mesa(soma / maxf(1.0, n))


# ---- partida ----------------------------------------------------------------------

func _ui_jogo() -> void:
	var ci := c_ui
	_lastro_mesa()
	# relogio
	var resta := maxf(0.0, jogo.duracao - jogo.t)
	var seg := int(ceil(resta))
	var urgente := resta <= 10.0
	var cor := Arte.PERIGO if urgente else Arte.ROSA
	var centro := Vector2(960, 108)
	arte.caixa(ci, Rect2(centro - Vector2(84, 84), Vector2(168, 168)), Color(0.05, 0.07, 0.13, 0.95), 84, 2, Color(1, 1, 1, 0.08))
	arte.anel(ci, centro, 70, 9, resta / jogo.duracao, cor)
	var bate := 1.0 + (0.18 * (1.0 - Arte.sai(fmod(jogo.t, 1.0) / 0.3)) if urgente else 0.0)
	arte.txt_escala(ci, arte.titulo, centro + Vector2(0, -6), str(seg), 50, Color.WHITE if not urgente else Arte.clarear(cor, 0.3),
		bate)
	arte.txt(ci, arte.rotulo, centro + Vector2(0, 40), "SEG", 13, Arte.TEXTO3, 0)
	arte.chip(ci, Vector2(960, 212), "%s · %s" % [jogo.nome, NOMES_MODO[OPCOES_JOG.find(n_jog)]], 15, Color(1, 1, 1, 0.07),
		Arte.TEXTO2, null, 0)
	# cartoes
	var ordem := _posicoes()
	for p in n_jog:
		_cartao_jogador(_cartoes[p], p, ordem[p])
	if n_jog == 1:
		_painel_meta(_rect_meta)


## posicao de cada jogador (0 = primeiro), empates dividem a posicao
func _posicoes() -> Array[int]:
	var r: Array[int] = [0, 0, 0, 0]
	for p in n_jog:
		for q in n_jog:
			if jogo.pontos[q] > jogo.pontos[p]:
				r[p] += 1
	return r


func _cartao_jogador(r: Rect2, p: int, posicao: int) -> void:
	var ci := c_ui
	var k: Color = Jogos.CORES_JOG[p]
	var lider := posicao == 0 and n_jog > 1 and jogo.pontos[p] > 0
	var entra := Arte.sai_volta((t_estado - 0.1 * p) / 0.5) if estado == JOGO else 1.0
	r.position.x += (1.0 - entra) * 120.0 * _lado_cartao[p]
	arte.painel(ci, r, k, 0.25 + 0.75 * _pulso[p] + (0.35 if lider else 0.0), 30)
	var pad := 32.0
	var compacto := r.size.y < 400.0
	# topo: selo do jogador, selo de sequencia/extra e posicao
	var selo := arte.chip(ci, r.position + Vector2(pad, pad - 4), "P%d" % (p + 1), 22, k, Arte.FUNDO, arte.titulo)
	var extra: String = jogo.extra(p)
	var seq_ativa := _seq[p] >= 3 and t - _t_ultimo_ponto[p] < 1.1
	if seq_ativa:
		var bate := 1.0 + 0.25 * _pulso[p]
		var centro := Vector2(selo.end.x + 14, selo.position.y + selo.size.y * 0.5)
		ci.draw_set_transform(centro, 0.0, Vector2(bate, bate))
		var rr := arte.chip(ci, Vector2(0, -14), "%d SEGUIDOS" % _seq[p], 14, Arte.OURO, Arte.FUNDO)
		ci.draw_set_transform(Vector2.ZERO)
		arte.icone_raio(ci, centro + Vector2(rr.size.x * bate + 16, 0), 30, Arte.OURO)
	elif extra != "":
		arte.chip(ci, Vector2(selo.end.x + 14, selo.position.y + 4), extra, 14, Color(Arte.OURO, 0.16), Arte.OURO)
	if n_jog > 1:
		var txt := "%dº" % (posicao + 1)
		var cor_pos := Arte.OURO if posicao == 0 else Arte.TEXTO2
		arte.txt(ci, arte.titulo, Vector2(r.end.x - pad, r.position.y + pad + 34), txt, 34, cor_pos, 1)
		if lider and not compacto:
			var wpos := arte.larg(arte.titulo, txt, 34)
			arte.icone_coroa(ci, Vector2(r.end.x - pad - wpos - 34, r.position.y + pad + 20), 40, Arte.OURO)
	# pontos
	var valor := Arte.milhar(int(round(_pontos_vis[p])))
	var tam := 118 if not compacto else 76
	tam = arte.tam_que_cabe(arte.titulo, valor, tam, r.size.x - 2.0 * pad)
	var esc := 1.0 + 0.08 * _pulso[p]
	var y_pontos := r.position.y + (232.0 if not compacto else 146.0)
	if not compacto:
		arte.txt(ci, arte.rotulo, Vector2(r.position.x + pad, r.position.y + 118), "PONTOS", 15, Arte.TEXTO3)
	ci.draw_set_transform(Vector2(r.position.x + pad, y_pontos), 0.0, Vector2(esc, esc))
	arte.neon(ci, arte.titulo, Vector2.ZERO, valor, tam, Color.WHITE, k, -1, 0.5 + _pulso[p])
	ci.draw_set_transform(Vector2.ZERO)
	# numeros da partida (so no cartao grande)
	if not compacto:
		var y := r.position.y + 300.0
		var itens := [["SEQUÊNCIA", str(_seq[p] if t - _t_ultimo_ponto[p] < 1.1 else 0)], ["MELHOR", str(_melhor_seq[p])],
			["TOQUES", str(_toques_jog[p])]]
		var w := (r.size.x - 2.0 * pad) / 3.0
		for i in 3:
			var x := r.position.x + pad + i * w
			arte.txt(ci, arte.rotulo, Vector2(x, y + 20), itens[i][0], 13, Arte.TEXTO3)
			arte.txt(ci, arte.forte, Vector2(x, y + 62), itens[i][1], 30, Arte.TEXTO)
	# barra e estatistica
	var yb := r.end.y - (170.0 if not compacto else 92.0)
	arte.barra(ci, Rect2(r.position.x + pad, yb, r.size.x - 2.0 * pad, 16 if not compacto else 12), jogo.barra(p), k)
	arte.txt(ci, arte.texto, Vector2(r.position.x + pad, yb + (52 if not compacto else 46)), jogo.texto_stat(p),
		22 if not compacto else 19, Arte.TEXTO2)
	# tickets
	var tk := tickets(int(round(_pontos_vis[p])))
	if compacto:
		var txt_tk := str(tk)
		arte.txt(ci, arte.titulo, Vector2(r.end.x - pad, yb + 48), txt_tk, 24, Arte.OURO, 1)
		arte.icone_ticket(ci, Vector2(r.end.x - pad - arte.larg(arte.titulo, txt_tk, 24) - 30, yb + 38), 34, Arte.OURO,
			Color(0.06, 0.08, 0.15))
	else:
		ci.draw_line(Vector2(r.position.x + pad, r.end.y - 86), Vector2(r.end.x - pad, r.end.y - 86), Color(1, 1, 1, 0.07), 2.0)
		arte.icone_ticket(ci, Vector2(r.position.x + pad + 26, r.end.y - 46), 46, Arte.OURO, Color(0.06, 0.08, 0.15))
		arte.txt(ci, arte.titulo, Vector2(r.position.x + pad + 66, r.end.y - 34), str(tk), 32, Arte.OURO)
		arte.txt(ci, arte.rotulo, Vector2(r.position.x + pad + 76 + arte.larg(arte.titulo, str(tk), 32), r.end.y - 36),
			"TICKET" if tk == 1 else "TICKETS", 15, Arte.TEXTO3)


## 1 jogador: o outro lado da TV mostra a meta (recorde e proximo ticket)
func _painel_meta(r: Rect2) -> void:
	var ci := c_ui
	var entra := Arte.sai_volta((t_estado - 0.15) / 0.5)
	r.position.x -= (1.0 - entra) * 120.0 * _lado_cartao[0]
	arte.painel(ci, r, Arte.OURO, 0.2, 30)
	var pad := 32.0
	var x := r.position.x + pad
	var w := r.size.x - 2.0 * pad
	var rec := int(recordes.get("%d_%d" % [indice_jogo, n_jog], 0))
	var pts := int(round(_pontos_vis[0]))
	arte.icone_trofeu(ci, Vector2(x + 24, r.position.y + 62), 46, Arte.OURO)
	arte.txt(ci, arte.rotulo, Vector2(x + 60, r.position.y + 70), "RECORDE A BATER", 16, Arte.TEXTO3)
	arte.txt(ci, arte.titulo, Vector2(x, r.position.y + 170), Arte.milhar(rec) if rec > 0 else "—", 70, Arte.OURO)
	if rec > 0:
		arte.barra(ci, Rect2(x, r.position.y + 206, w, 16), float(pts) / rec, Arte.OURO)
		var falta := rec - pts
		arte.txt(ci, arte.texto, Vector2(x, r.position.y + 260),
			"Faltam %s pontos" % Arte.milhar(falta) if falta > 0 else "RECORDE BATIDO!", 22,
			Arte.TEXTO2 if falta > 0 else Arte.OURO)
	else:
		arte.txt(ci, arte.texto, Vector2(x, r.position.y + 230), "Seja o primeiro recorde da mesa!", 22, Arte.TEXTO2)
	ci.draw_line(Vector2(x, r.position.y + 310), Vector2(x + w, r.position.y + 310), Color(1, 1, 1, 0.07), 2.0)
	arte.txt(ci, arte.rotulo, Vector2(x, r.position.y + 370), "PRÓXIMO TICKET", 16, Arte.TEXTO3)
	var resto := posmod(pts + PONTOS_POR_TICKET / 2, PONTOS_POR_TICKET)
	arte.barra(ci, Rect2(x, r.position.y + 392, w, 16), float(resto) / PONTOS_POR_TICKET, Arte.CIANO)
	arte.icone_ticket(ci, Vector2(x + 26, r.end.y - 46), 46, Arte.OURO, Color(0.06, 0.08, 0.15))
	var tk := tickets(pts)
	arte.txt(ci, arte.titulo, Vector2(x + 66, r.end.y - 34), str(tk), 32, Arte.OURO)
	arte.txt(ci, arte.rotulo, Vector2(x + 76 + arte.larg(arte.titulo, str(tk), 32), r.end.y - 36), "TICKETS", 15, Arte.TEXTO3)


func _frente_jogo() -> void:
	var ci := c_frente
	var resta := jogo.duracao - jogo.t
	if resta <= 5.0 and resta > 0.0:
		var f := fmod(resta, 1.0)
		var esc := 1.0 + 0.3 * f
		arte.txt_escala(ci, arte.titulo, Vector2(960, 600), str(int(ceil(resta))), 300, Color(1, 1, 1, 0.22 * f + 0.05), esc,
			Color(Arte.PERIGO, 0.4 * f))
	if not _anuncio.is_empty():
		var e: float = t - float(_anuncio["t0"])
		if e < 1.6:
			var a := Arte.sai(e / 0.15) * (1.0 - Arte.sai((e - 1.2) / 0.4))
			var esc := 1.35 - 0.35 * Arte.sai_volta(e / 0.3)
			var cor: Color = _anuncio["cor"]
			arte.txt_escala(ci, arte.titulo, Vector2(960, 298), _anuncio["txt"], 64, Color(Arte.clarear(cor, 0.35), a), esc,
				Color(cor, a))


# ---- fim -----------------------------------------------------------------------------

func _ui_fim() -> void:
	var ci := c_ui
	var k: Color = Color.WHITE if empate else Jogos.CORES_JOG[ranking[0]]
	var a := Arte.sai(t_estado / 0.5)
	var titulo := "FIM DE JOGO!" if n_jog == 1 else ("EMPATE!" if empate else "P%d VENCEU!" % (ranking[0] + 1))
	var esc := 1.6 - 0.6 * Arte.sai_volta(t_estado / 0.6)
	arte.chip(ci, Vector2(W * 0.5, 112), "%s · %s" % [jogo.nome, NOMES_MODO[OPCOES_JOG.find(n_jog)]], 16,
		Color(1, 1, 1, 0.08 * a), Color(Arte.TEXTO2, a), null, 0)
	arte.txt_escala(ci, arte.titulo, Vector2(W * 0.5, 214), titulo, 104, Color(Arte.clarear(k, 0.25), a), esc, Color(k, a))
	# ranking
	var area := Rect2(80, 340, 1080, 600)
	if n_jog == 1:
		_fim_solo(area)
	else:
		var gap := 18.0
		var alt := minf(240.0, (area.size.y - gap * (n_jog - 1)) / n_jog)
		var y0 := area.position.y + (area.size.y - alt * n_jog - gap * (n_jog - 1)) * 0.5
		var ordem := _posicoes()
		for i in ranking.size():
			var p: int = ranking[i]
			var e := Arte.sai_volta((t_estado - 0.5 - 0.15 * i) / 0.5)
			var r := Rect2(area.position.x - 160.0 * (1.0 - e), y0 + i * (alt + gap), area.size.x, alt)
			_linha_ranking(r, p, ordem[p], Arte.sai((t_estado - 0.5 - 0.15 * i) / 0.4))
	# mapa de calor
	_painel_calor(Rect2(1200, 340, 640, 600))
	# chamada
	if t_estado > 3.0:
		var r := Rect2(W * 0.5 - 390, 962, 780, 74)
		var aa := Arte.sai((t_estado - 3.0) / 0.4)
		arte.caixa(ci, r, Color(0.06, 0.09, 0.17, 0.92 * aa), 37, 2, Color(Arte.CIANO, 0.6 * aa))
		arte.icone_toque(ci, r.position + Vector2(40, 37), 46, Color(Arte.CIANO, aa), t)
		arte.txt_meio(ci, arte.forte, Vector2(r.position.x + 80, r.position.y + 37), "TOQUE NA MESA PARA JOGAR DE NOVO", 23,
			Color(Arte.TEXTO, aa), -1)
		arte.anel(ci, Vector2(r.end.x - 40, r.position.y + 37), 18, 4, 1.0 - (t_estado - 3.0) / 10.0, Color(Arte.CIANO, aa))


func _linha_ranking(r: Rect2, p: int, posicao: int, a: float) -> void:
	var ci := c_ui
	var k: Color = Jogos.CORES_JOG[p]
	var primeiro := posicao == 0 and not empate
	arte.painel(ci, r, k, 0.9 if primeiro else 0.2, 26, a)
	var cy := r.position.y + r.size.y * 0.5
	var grande := r.size.y >= 200.0
	var cor_pos := Arte.OURO if posicao == 0 else Arte.TEXTO2
	arte.txt_meio(ci, arte.titulo, Vector2(r.position.x + 70, cy), "%dº" % (posicao + 1), 62 if grande else 50, Color(cor_pos, a))
	if primeiro:
		arte.icone_coroa(ci, Vector2(r.position.x + 70, cy - (78 if grande else 62)), 44, Color(Arte.OURO, a))
	arte.chip(ci, Vector2(r.position.x + 150, cy - 22), "P%d" % (p + 1), 20, Color(k, a), Color(Arte.FUNDO, a), arte.titulo)
	var pontos := int(round(_pontos_vis[p]))
	var tam := 80 if grande else 58
	arte.neon(ci, arte.titulo, Vector2(r.position.x + 270, cy + arte.cap(arte.titulo, tam) * 0.5 - (14 if grande else 8)),
		Arte.milhar(pontos), tam, Color(Arte.TEXTO, a), Color(k, a), -1, 0.6 if primeiro else 0.0)
	arte.txt(ci, arte.texto, Vector2(r.position.x + 272, cy + (62 if grande else 46)), jogo.texto_stat(p), 20 if grande else 19,
		Color(Arte.TEXTO3, a))
	var tk := tickets(jogo.pontos[p])
	var tt := 54 if grande else 44
	arte.txt_meio(ci, arte.titulo, Vector2(r.end.x - 36, cy), str(tk), tt, Color(Arte.OURO, a), 1)
	arte.icone_ticket(ci, Vector2(r.end.x - 74 - arte.larg(arte.titulo, str(tk), tt), cy), 56 if grande else 50,
		Color(Arte.OURO, a), Color(0.06, 0.08, 0.15))
	arte.txt(ci, arte.rotulo, Vector2(r.end.x - 36, cy + (58 if grande else 44)), "TICKETS", 13, Color(Arte.TEXTO3, a), 1)


func _fim_solo(area: Rect2) -> void:
	var ci := c_ui
	var a := Arte.sai((t_estado - 0.4) / 0.5)
	var r := Rect2(area.position.x, area.position.y, area.size.x, area.size.y)
	arte.painel(ci, r, Jogos.CORES_JOG[0], 0.7, 32, a)
	arte.txt(ci, arte.rotulo, r.position + Vector2(48, 80), "SEUS PONTOS", 18, Color(Arte.TEXTO3, a))
	var pts := int(round(_pontos_vis[0]))
	arte.neon(ci, arte.titulo, r.position + Vector2(44, 230), Arte.milhar(pts), 140, Color(Arte.TEXTO, a),
		Color(Jogos.CORES_JOG[0], a), -1, 0.8)
	arte.txt(ci, arte.texto, r.position + Vector2(48, 290), jogo.texto_stat(0), 24, Color(Arte.TEXTO2, a))
	ci.draw_line(r.position + Vector2(48, 340), Vector2(r.end.x - 48, r.position.y + 340), Color(1, 1, 1, 0.08 * a), 2.0)
	var tk := tickets(jogo.pontos[0])
	arte.icone_ticket(ci, r.position + Vector2(92, 440), 90, Color(Arte.OURO, a), Color(0.06, 0.08, 0.15))
	arte.txt(ci, arte.titulo, r.position + Vector2(160, 470), str(tk), 90, Color(Arte.OURO, a))
	arte.txt(ci, arte.rotulo, r.position + Vector2(170 + arte.larg(arte.titulo, str(tk), 90), 466),
		"TICKET" if tk == 1 else "TICKETS", 20, Color(Arte.TEXTO3, a))
	if recorde_antes > 0 and not novo_recorde:
		arte.txt(ci, arte.texto, r.position + Vector2(48, 548), "Recorde da mesa: %s" % Arte.milhar(recorde_antes), 22,
			Color(Arte.TEXTO3, a))


func _painel_calor(r: Rect2) -> void:
	var ci := c_ui
	var a := Arte.sai((t_estado - 0.8) / 0.5)
	arte.painel(ci, r, Arte.CIANO, 0.15, 30, a)
	arte.txt(ci, arte.rotulo, r.position + Vector2(36, 58), "MAPA DE CALOR", 18, Color(Arte.CIANO, a))
	var total := 0
	var maximo := 1
	for c in N:
		total += _calor[c]
		maximo = maxi(maximo, _calor[c])
	arte.txt(ci, arte.texto, r.position + Vector2(36, 94), "Onde a mesa foi tocada · %d toques" % total, 20,
		Color(Arte.TEXTO3, a))
	var lado := 380.0
	var mini := Rect2(r.position + Vector2((r.size.x - lado) * 0.5, 130), Vector2(lado, lado))
	var revela := clampf((t_estado - 0.8) / 1.2, 0.0, 1.0)
	arte.mini_mesa(ci, mini, func(i: int) -> Color:
		var c := _mapa_giro[i]
		var p := Jogos.dono_da_celula(c, n_jog)
		var v := pow(float(_calor[c]) / maximo, 0.6) * revela
		var cor: Color = Arte.CIANO if p < 0 else Jogos.CORES_JOG[p]
		var base := Color(0.05, 0.06, 0.09)
		var kk := base.lerp(cor.lerp(Color.WHITE, v * v * 0.5), v)
		return Color(kk, a))
	var melhor := 0
	for p in n_jog:
		melhor = maxi(melhor, _melhor_seq[p])
	arte.txt(ci, arte.texto, Vector2(r.position.x + r.size.x * 0.5, r.end.y - 34), "Maior sequência de acertos: %d" % melhor,
		20, Color(Arte.TEXTO2, a), 0)


func _frente_fim() -> void:
	var ci := c_frente
	# confete
	var dt := get_process_delta_time()
	for cf in _confete:
		cf["y"] = float(cf["y"]) + float(cf["vy"]) * dt
		cf["x"] = float(cf["x"]) + float(cf["vx"]) * dt + sin(t * 2.0 + float(cf["fase"])) * 40.0 * dt
		cf["giro"] = float(cf["giro"]) + float(cf["vg"]) * dt
		if float(cf["y"]) > H + 40.0:
			if t_estado < 9.0:
				cf["y"] = -40.0
			else:
				continue
		var tam: float = cf["tam"]
		var g: float = cf["giro"]
		var lx := Vector2(cos(g), sin(g)) * tam * 0.5
		var ly := Vector2(-sin(g), cos(g)) * tam * 0.3 * maxf(0.2, absf(sin(t * 4.0 + float(cf["fase"]))))
		var c := Vector2(cf["x"], cf["y"])
		ci.draw_colored_polygon(PackedVector2Array([c - lx - ly, c + lx - ly, c + lx + ly, c - lx + ly]), cf["cor"])
	# novo recorde
	if novo_recorde and t_estado > 1.0:
		var e := t_estado - 1.0
		var esc := 1.0 + 0.6 * (1.0 - Arte.elastico(e / 0.9))
		var centro := Vector2(W * 0.5, 302)
		ci.draw_set_transform(centro, -0.03, Vector2(esc, esc))
		var r := Rect2(-230, -34, 460, 68)
		arte.caixa(ci, r, Arte.OURO, 34, 0, Color(0, 0, 0, 0), 30, Color(Arte.OURO, 0.5))
		arte.estrela(ci, Vector2(-190, 0), 20, Arte.FUNDO, t * 2.0)
		arte.estrela(ci, Vector2(190, 0), 20, Arte.FUNDO, -t * 2.0)
		arte.txt_meio(ci, arte.titulo, Vector2(0, 0), "NOVO RECORDE!", 32, Arte.FUNDO)
		ci.draw_set_transform(Vector2.ZERO)


# ---- rodape e mesa virtual ------------------------------------------------------

func _rodape() -> void:
	var ci := c_ui
	var y := H - 44.0
	var dica := ""
	match estado:
		ATRACAO:
			dica = ""
		JOGADORES, ESCOLHA:
			dica = "Volta para o início em %ds" % int(ceil(25.0 - t_estado))
		CONTAGEM, JOGO:
			dica = jogo.dica
		FIM:
			dica = ""
	if dica != "":
		arte.txt_meio(ci, arte.texto, Vector2(80, y), dica, 22, Arte.TEXTO3, -1)
	var ok := mesa.conectada()
	var status := ("MESA CONECTADA · %d/12 SENSORES" % mesa.numero_sensores()) if ok else "MESA DESCONECTADA · WI-FI GRIDBLAST"
	var cor := Arte.VERDE if ok else Arte.PERIGO
	var w := arte.larg(arte.rotulo, status, 14) + 64.0
	var r := Rect2(W - 72 - w, y - 20, w, 40)
	arte.caixa(ci, r, Color(0.05, 0.07, 0.13, 0.85), 20, 1, Color(cor, 0.35))
	var pulso := 0.6 + 0.4 * sin(t * (2.0 if ok else 6.0))
	ci.draw_circle(r.position + Vector2(24, 20), 6, Color(cor, pulso))
	arte.txt_meio(ci, arte.rotulo, r.position + Vector2(42, 20), status, 14, Arte.TEXTO2 if ok else cor, -1)


func _d_virtual() -> void:
	if not mesa_virtual:
		return
	var ci := c_virtual
	var painel := Rect2(W - 72 - 420, 300, 420, 470)
	arte.painel(ci, painel, Arte.ROSA, 0.3, 24)
	arte.txt(ci, arte.rotulo, painel.position + Vector2(24, 44), "MESA VIRTUAL (V ESCONDE)", 14, Arte.TEXTO3)
	var lado := 372.0
	var o := painel.position + Vector2(24, 70)
	_rect_tabuleiro = Rect2(o, Vector2(lado, lado))
	var gap := 4.0
	var cel := (lado - (LADO - 1) * gap) / LADO
	ci.draw_rect(_rect_tabuleiro.grow(4), Color.BLACK)
	for c in N:
		var r := Rect2(o + Vector2(c % LADO, c / LADO) * (cel + gap), Vector2(cel, cel))
		var k := mesa.cores[c]
		ci.draw_rect(r, Color(0.08 + k.r, 0.09 + k.g, 0.13 + k.b))
		if mesa.tocados[c] == 1:
			ci.draw_rect(r.grow(2), Color.WHITE, false, 2.0)
	arte.txt(ci, arte.leve, o + Vector2(lado * 0.5, lado + 30), "vista de cima · linha 0 em cima", 14, Arte.TEXTO3, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_V:
				mesa_virtual = not mesa_virtual
			KEY_ESCAPE:
				_mudar(ATRACAO)
			KEY_1, KEY_2, KEY_3:
				var f: int = (event as InputEventKey).keycode - KEY_1
				mesa.injetar_toque(6 * LADO + f * 4 + 1)
			KEY_SPACE:
				mesa.injetar_toque(randi() % N)
		return
	var apertou: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not apertou:
		return
	var pos: Vector2 = make_input_local(event).position
	if mesa_virtual and _rect_tabuleiro.has_point(pos):
		var rel := (pos - _rect_tabuleiro.position) / _rect_tabuleiro.size * LADO
		mesa.injetar_toque(clampi(int(rel.y), 0, LADO - 1) * LADO + clampi(int(rel.x), 0, LADO - 1))
		return
	var c := espelho.celula_em(pos)
	if c >= 0:
		mesa.injetar_toque(c)
		return
	match estado:
		JOGADORES, ESCOLHA:
			var rs := _rects_cartoes()
			for i in 3:
				if rs[i].has_point(pos):
					mesa.injetar_toque(6 * LADO + i * 4 + 1)
		ATRACAO, FIM:
			mesa.injetar_toque(randi() % N)


# =============================================================================
#  AJUDANTES
# =============================================================================

## quebra o texto em linhas que cabem na largura
func _quebrar(s: String, f: Font, tam: int, largura: float) -> PackedStringArray:
	var linhas := PackedStringArray()
	var atual := ""
	for palavra in s.split(" "):
		var teste := palavra if atual == "" else atual + " " + palavra
		if arte.larg(f, teste, tam) > largura and atual != "":
			linhas.append(atual)
			atual = palavra
		else:
			atual = teste
	if atual != "":
		linhas.append(atual)
	return linhas


# =============================================================================
#  RECORDES
# =============================================================================

func _carregar_recordes() -> void:
	var cf := ConfigFile.new()
	if cf.load(ARQUIVO_RECORDES) != OK or not cf.has_section("recordes"):
		return
	for k in cf.get_section_keys("recordes"):
		recordes[k] = int(cf.get_value("recordes", k, 0))


func _salvar_recordes() -> void:
	var cf := ConfigFile.new()
	for k in recordes:
		cf.set_value("recordes", k, recordes[k])
	cf.save(ARQUIVO_RECORDES)
