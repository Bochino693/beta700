extends Node2D
## GRID BLAST - jogo principal (Godot 3.6, renderizador GLES2).
##
## Fluxo: vitrine -> ENTRADA (cada jogador bate no ponto aceso da sua posicao:
## um toque, um jogador) -> 3-2-1 -> partida em 4 FASES -> resultado.
##
## A TV e desenhada em camadas (nos filhos deste no):
##   fundo (imagem pronta) -> paineis/textos/logos -> mesa 3D -> brilhos
##   (aditivo) -> textos da frente -> transicao -> mesa virtual (PC)
## Tudo leve para TV Box: nada de shader nem efeito de tela cheia.
##
## No PC: clique na mesa 3D da TV para tocar. Teclas 1-4 = ponto de entrada
## de cada jogador, Espaco = toque, V = mesa virtual plana, Esc = vitrine,
## F11 ou Alt+Enter = tela cheia / janela (o .exe do Windows abre em tela cheia).
## Linha de comando (depois de --): --esp=IP  --mesa-virtual  --sem-musica

const Mesa = preload("res://mesa.gd")
const Jogos = preload("res://jogos.gd")
const Arte = preload("res://arte.gd")
const Espelho = preload("res://espelho.gd")
const Som = preload("res://som.gd")

# ============================== AJUSTES =======================================
## Como a mesa aparece na TV (veja espelho.gd). 1 = torre do lado da coluna 0.
const GIRO_ESPELHO := 1
const VOLUME_MUSICA_DB := -10.0
const VOLUME_EFEITOS_DB := -2.0
const MUSICA_LIGADA := true
const PONTOS_POR_TICKET := 500
const ESPERA_ENTRADA := 10.0    # segundos para entrar depois do primeiro jogador
const ARQUIVO_RECORDES := "user://grid_blast.cfg"
# ==============================================================================

const W := 1920.0
const H := 1080.0
const LADO := 12
const N := 144
const DURACAO_TRANSICAO := 0.8
const LETRAS := {"G": [7, 4, 5, 5, 7], "R": [6, 5, 6, 5, 5], "I": [7, 2, 2, 2, 7], "D": [6, 5, 5, 5, 6],
	"B": [6, 5, 6, 5, 6], "L": [4, 4, 4, 4, 7], "A": [2, 5, 7, 5, 5], "S": [7, 4, 7, 1, 7], "T": [7, 2, 2, 2, 2],
	" ": [0, 0, 0, 0, 0]}
const PALETA := [Color("#22E1FF"), Color("#2F8BFF"), Color("#8B5CFF"), Color("#FF3EA5")]

enum { ATRACAO, ENTRADA, CONTAGEM, JOGO, FIM }

var mesa
var arte
var espelho
var som
var partida = null
var estado = ATRACAO
var t = 0.0
var t_estado = 0.0
var entrou = [false, false, false, false]
var t_entrou = [-9.0, -9.0, -9.0, -9.0]
var espera = 0.0
var ranking = []
var empate = false
var novo_recorde = false
var mesa_virtual = false
var recordes = []      # [{"pontos", "p", "data"}] os 5 melhores

# camadas da TV
var c_fundo: Node2D
var c_ui: Node2D
var c_mesa: Node2D
var c_luz: Node2D
var c_frente: Node2D
var c_transicao: Node2D
var c_virtual: Node2D
var _aditivo = CanvasItemMaterial.new()

# estado visual
var _t_trans0 = -10.0
var _ultimo_bip = -1
var _rect_tabuleiro = Rect2()
var _residuo = []
var _novo = []
var _esp_atual = [Vector2(1340, 600), 820.0, 600.0, 520.0, 0.0]
var _pontos_vis = [0.0, 0.0, 0.0, 0.0]
var _pulso = [0.0, 0.0, 0.0, 0.0]
var _seq = [0, 0, 0, 0]
var _t_ultimo_ponto = [-9.0, -9.0, -9.0, -9.0]
var _melhor_seq = [0, 0, 0, 0]
var _calor = []
var _tex_calor: ImageTexture = null
var _popups = []
var _anuncio = {}
var _confete = []
var _fogos = []
var _prox_fogo = 0.0
var _ondas_menu = []
var _letreiro = []
var _previa = []        # cores das miniaturas da vitrine (reaproveitado)

# particulas (luz aditiva)
const MAX_PART := 160
var _part = []          # {"pos", "vel", "vida", "dur", "tam", "cor"}


func _ready() -> void:
	randomize()
	var ip = ""
	var autoteste = false
	var musica = MUSICA_LIGADA
	for a in OS.get_cmdline_args():
		if a.begins_with("--esp="):
			ip = a.substr(6, a.length() - 6)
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
	for i in N:
		_residuo.append(Color(0, 0, 0))
		_novo.append(Color(0, 0, 0))
		_calor.append(0)
	for i in 64:
		_previa.append(Color(0, 0, 0))
	_montar_letreiro("GRID BLAST  ")
	_aditivo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	c_fundo = _camada("_d_fundo")
	c_ui = _camada("_d_ui")
	c_mesa = _camada("_d_mesa")
	c_luz = _camada("_d_luz", _aditivo)
	c_frente = _camada("_d_frente")
	c_transicao = _camada("_d_transicao")
	c_virtual = _camada("_d_virtual")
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


func _camada(metodo: String, mat: Material = null) -> Node2D:
	var n = Node2D.new()
	if mat:
		n.material = mat
	add_child(n)
	n.connect("draw", self, metodo)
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
	if partida != null:
		for s in partida.sons:
			som.tocar(s[0], s[1])
		partida.sons.clear()
		for e in partida.eventos:
			_evento(e)
		partida.eventos.clear()
	_atualizar_visual(delta)
	for n in [c_fundo, c_ui, c_mesa, c_luz, c_frente, c_transicao, c_virtual]:
		n.update()


func _mudar(e: int) -> void:
	estado = e
	t_estado = 0.0
	_t_trans0 = t
	if t > 0.5:
		som.tocar("whoosh", 1.0, -6.0)
	match e:
		ATRACAO:
			partida = null
			som.musica("vitrine")
		ENTRADA:
			partida = null
			entrou = [false, false, false, false]
			t_entrou = [-9.0, -9.0, -9.0, -9.0]
			espera = 0.0
			som.musica("vitrine")
		CONTAGEM:
			var lista = []
			for p in 4:
				if entrou[p]:
					lista.append(p)
			partida = Jogos.Partida.new(lista)
			_ultimo_bip = -1
			_preparar_partida()
			som.musica("", 0.6)
		JOGO:
			_ultimo_bip = -1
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
	for c in N:
		_calor[c] = 0
	_popups.clear()
	_anuncio = {}


func _tocar(c: int) -> void:
	if estado != JOGO and estado != ENTRADA and t_estado < 0.35:
		return  # evita que o mesmo tapa conte duas vezes ao trocar de tela
	if estado != JOGO:
		_ondas_menu.append({"c": c, "t0": t, "cor": Color(1, 1, 1)})
	match estado:
		ATRACAO:
			som.tocar("selecionar")
			_mudar(ENTRADA)
			_entrar(Jogos.entrada_em(c))
		ENTRADA:
			_entrar(Jogos.entrada_em(c))
		JOGO:
			_calor[c] += 1
			partida.tocar(c)
			_faiscas(espelho.tela_da_celula(c), Color(1, 1, 1), 5, 240.0, 24.0)
		FIM:
			if t_estado > 3.0:
				som.tocar("selecionar")
				_mudar(ENTRADA)
				_entrar(Jogos.entrada_em(c))


## um jogador bateu no ponto de entrada dele
func _entrar(p: int) -> void:
	if p < 0 or entrou[p]:
		return
	entrou[p] = true
	t_entrou[p] = t
	som.tocar("selecionar", 1.0 + 0.08 * p)
	var n = 0
	for q in 4:
		if entrou[q]:
			n += 1
	if n == 1:
		espera = ESPERA_ENTRADA
	else:
		espera = max(espera, 6.0)
	if n == 4:
		espera = min(espera, 2.0)
	_faiscas(espelho.tela_da_celula(Jogos.celulas_entrada(p)[0]), Jogos.CORES_JOG[p], 24, 520.0, 40.0)


func _atualizar_estado(delta: float) -> void:
	match estado:
		ENTRADA:
			var algum = false
			for p in 4:
				algum = algum or entrou[p]
			if algum:
				var antes = espera
				espera -= delta
				if int(ceil(espera)) != int(ceil(antes)) and espera > 0.0 and espera <= 3.0:
					som.tocar("bip")
				if espera <= 0.0:
					_mudar(CONTAGEM)
			elif t_estado > 25.0:
				_mudar(ATRACAO)
		CONTAGEM:
			var s = int(t_estado)
			if s != _ultimo_bip and s < 3:
				_ultimo_bip = s
				som.tocar("bip")
			if t_estado >= 3.0:
				som.tocar("vai")
				_mudar(JOGO)
		JOGO:
			partida.atualizar(delta)
			if partida.intervalo <= 0.0 and partida.fase == partida.total_fases() - 1:
				var resta = int(ceil(partida.resta_fase()))
				if resta <= 10 and resta != _ultimo_bip and resta > 0:
					_ultimo_bip = resta
					som.tocar("bip_alto" if resta <= 3 else "tique")
				som.ritmo(1.06 if resta <= 10 else 1.0)
			if partida.terminou:
				_mudar(FIM)
		FIM:
			if t_estado > 0.9 and t_estado - delta <= 0.9:
				som.tocar("recorde" if novo_recorde else "vitoria")
			if t_estado > 13.0:
				_mudar(ATRACAO)


func _fechar_partida() -> void:
	ranking = partida.ativos.duplicate()
	ranking.sort_custom(self, "_maior_pontos")
	empate = ranking.size() > 1 and partida.pontos[ranking[0]] == partida.pontos[ranking[1]]
	var melhor: int = partida.pontos[ranking[0]]
	novo_recorde = recordes.empty() or melhor > int(recordes[0]["pontos"])
	for p in partida.ativos:
		recordes.append({"pontos": partida.pontos[p], "p": p, "data": _data_hoje()})
	recordes.sort_custom(self, "_maior_recorde")
	while recordes.size() > 5:
		recordes.pop_back()
	_salvar_recordes()
	for p in 4:
		_pontos_vis[p] = 0.0
	_confete.clear()
	var k: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
	var cores = [k, k, Arte.OURO, Color(1, 1, 1), Arte.CIANO, Arte.ROSA]
	for i in 90:
		_confete.append({"x": randf() * W, "y": -randf() * 900.0 - 40.0, "vx": rand_range(-60, 60),
			"vy": rand_range(160, 340), "giro": randf() * TAU, "vg": rand_range(-6, 6),
			"tam": rand_range(10, 22), "cor": cores[randi() % cores.size()], "fase": randf() * TAU})
	_tex_calor = _textura_calor()
	print("FIM pontos=%s ranking=%s" % [str(partida.pontos), str(ranking)])


func _maior_pontos(a: int, b: int) -> bool:
	return partida.pontos[a] > partida.pontos[b]


func _maior_recorde(a: Dictionary, b: Dictionary) -> bool:
	return int(a["pontos"]) > int(b["pontos"])


func _data_hoje() -> String:
	var d = OS.get_date()
	return "%02d/%02d" % [d["day"], d["month"]]


func tickets(pontos: int) -> int:
	return int(round(float(pontos) / PONTOS_POR_TICKET))


## eventos da partida -> animacoes da TV
func _evento(e: Dictionary) -> void:
	var c: int = e.get("c", -1)
	var pos: Vector2 = espelho.tela_da_celula(c) if c >= 0 else Vector2(W * 0.5, 520)
	match e["tipo"]:
		"pontos":
			var p: int = e["p"]
			var v: int = e["v"]
			var k: Color = Jogos.CORES_JOG[p]
			if v > 0:
				_pulso[p] = 1.0
				_popup(pos, "+%d" % v, k, 44)
				_faiscas(pos, k, 8, 360.0, 32.0)
				if t - _t_ultimo_ponto[p] < 1.1:
					_seq[p] += 1
				else:
					_seq[p] = 1
				_t_ultimo_ponto[p] = t
				_melhor_seq[p] = int(max(_melhor_seq[p], _seq[p]))
				if _seq[p] >= 5 and _seq[p] % 5 == 0:
					som.tocar("combo", 1.0 + 0.05 * min(_seq[p] / 5, 8), -4.0)
			else:
				_popup(pos, "%d" % v, Arte.PERIGO, 44)
				_seq[p] = 0
		"anuncio":
			_anuncio = {"txt": e["txt"], "cor": e["cor"], "t0": t}
			if c >= 0:
				_faiscas(pos, e["cor"], 26, 600.0, 44.0)
		"fase":
			_anuncio = {}


func _popup(pos: Vector2, txt: String, k: Color, tam: int, dur: float = 1.0) -> void:
	if _popups.size() > 20:
		_popups.pop_front()
	_popups.append({"pos": pos, "txt": txt, "cor": k, "tam": tam, "t0": t, "dur": dur})


# =============================================================================
#  A MESA (cores dos 144 quadrados)
# =============================================================================

func _pintar_mesa(delta: float) -> void:
	var cores = _novo
	match estado:
		ATRACAO:
			_pintar_vitrine(cores)
		ENTRADA:
			_pintar_entrada(cores)
		CONTAGEM:
			_pintar_contagem(cores)
		JOGO:
			partida.pintar(cores)
		FIM:
			_pintar_fim(cores, delta)
	if estado != JOGO:
		_pintar_ondas_menu(cores)
	# rastro de luz: o que apaga, apaga suave (movimento mais bonito nos LEDs)
	var k = exp(-delta * 14.0)
	for c in N:
		var a: Color = cores[c]
		var b: Color = _residuo[c]
		var r = Color(max(a.r, b.r * k), max(a.g, b.g * k), max(a.b, b.b * k))
		_residuo[c] = r
		mesa.cores[c] = r


func _paleta(u: float) -> Color:
	u = fposmod(u, 1.0) * PALETA.size()
	var i = int(u)
	var a: Color = PALETA[i]
	var b: Color = PALETA[(i + 1) % PALETA.size()]
	return a.linear_interpolate(b, u - i)


func _montar_letreiro(s: String) -> void:
	_letreiro = []
	for i in s.length():
		var g: Array = LETRAS.get(s[i], LETRAS[" "])
		for col in 3:
			var bits = 0
			for r in 5:
				if (int(g[r]) >> (2 - col)) & 1:
					bits |= 1 << r
			_letreiro.append(bits)
		_letreiro.append(0)


## vitrine da mesa: 4 animacoes que se revezam (troca suave a cada 8 s)
func _pintar_vitrine(cores: Array) -> void:
	var ciclo = 8.0
	var k = int(t / ciclo) % 4
	var f = fmod(t, ciclo)
	var mistura: float = clamp(f - (ciclo - 1.0), 0.0, 1.0)
	for c in N:
		var a = _padrao(k, c)
		if mistura > 0.0:
			a = a.linear_interpolate(_padrao((k + 1) % 4, c), mistura)
		cores[c] = a
	if randf() < get_process_delta_time() * 1.6:
		_ondas_menu.append({"c": randi() % N, "t0": t, "cor": _paleta(randf())})


func _padrao(k: int, c: int) -> Color:
	var x = c % LADO
	var y = c / LADO
	match k:
		0:  # aurora
			var v = 0.16 + 0.12 * sin(t * 2.0 - (x + y) * 0.45)
			return Jogos.escala(_paleta(t * 0.05 + x * 0.035 + y * 0.025), v)
		1:  # espiral
			var d = Vector2(x - 5.5, y - 5.5)
			var ang = atan2(d.y, d.x)
			var v = 0.5 + 0.5 * sin(ang * 3.0 + d.length() * 0.9 - t * 3.0)
			return Jogos.escala(_paleta(d.length() * 0.06 - t * 0.08), 0.04 + 0.3 * pow(v, 3.0))
		2:  # letreiro GRID BLAST (lido dos dois lados da mesa)
			var o = int(t * 7.0)
			var tam = _letreiro.size()
			if y >= 6 and y <= 10:
				if (int(_letreiro[(x + o) % tam]) >> (y - 6)) & 1:
					return Jogos.escala(_paleta(x * 0.06 + t * 0.1), 0.55)
			elif y >= 1 and y <= 5:
				if (int(_letreiro[((LADO - 1 - x) + o) % tam]) >> (5 - y)) & 1:
					return Jogos.escala(_paleta(0.5 + x * 0.06 + t * 0.1), 0.55)
			return Jogos.escala(Arte.VIOLETA, 0.025 + 0.015 * sin(t * 2.0 + x * 0.5))
		_:  # chuva de estrelas
			var fase = fmod(t * (0.35 + 0.05 * (x % 3)) + x * 0.37, 1.0)
			var cabeca = fase * 14.0 - 1.0
			var dist = cabeca - y
			if dist >= 0.0 and dist < 4.0:
				return Jogos.escala(_paleta(x * 0.08), 0.5 * pow(1.0 - dist / 4.0, 1.6))
			return Color(0.01, 0.012, 0.025)


func _pintar_ondas_menu(cores: Array) -> void:
	var vivas = []
	for o in _ondas_menu:
		var e: float = t - float(o["t0"])
		if e > 0.9:
			continue
		vivas.append(o)
		var c0: int = o["c"]
		var ox = c0 % LADO + 0.5
		var oy = c0 / LADO + 0.5
		var raio = e * 11.0
		var forca = 0.7 * (1.0 - e / 0.9)
		var k: Color = o["cor"]
		for c in N:
			var d = Vector2(c % LADO + 0.5 - ox, c / LADO + 0.5 - oy).length()
			var a = exp(-pow((d - raio) / 0.9, 2.0)) * forca
			if a > 0.03:
				cores[c] = Jogos.somar(cores[c], Jogos.escala(k, a))
	_ondas_menu = vivas


## entrada: os 4 pontos acesos, um na posicao de cada jogador
func _pintar_entrada(cores: Array) -> void:
	for c in N:
		var x = c % LADO
		var y = c / LADO
		var v = 0.02 + 0.02 * sin(t * 2.0 + x * 0.4 + y * 0.3)
		cores[c] = Jogos.escala(Arte.VIOLETA, v)
	for p in 4:
		var k: Color = Jogos.CORES_JOG[p]
		var o: Vector2 = Jogos.PONTOS_ENTRADA[p]
		# moldura de luz em volta do ponto (convida a bater)
		if not entrou[p]:
			var giro = int(t * 10.0) % 12
			var borda = []
			for i in 4:
				borda.append(Vector2(o.x - 1 + i, o.y - 1))
			for i in 4:
				borda.append(Vector2(o.x + 2, o.y - 1 + i))
			for i in 4:
				borda.append(Vector2(o.x + 2 - i, o.y + 2))
			for i in 4:
				borda.append(Vector2(o.x - 1, o.y + 2 - i))
			for i in borda.size():
				var q: Vector2 = borda[i]
				if q.x < 0 or q.x >= LADO or q.y < 0 or q.y >= LADO:
					continue
				var dist = posmod(i - giro, 16)
				if dist < 4:
					var cel = int(q.y) * LADO + int(q.x)
					cores[cel] = Jogos.escala(k, 0.7 * (1.0 - dist / 4.0))
		for cel in Jogos.celulas_entrada(p):
			if entrou[p]:
				var e: float = t - t_entrou[p]
				cores[cel] = Color(1, 1, 1) if e < 0.25 else k
			else:
				cores[cel] = Jogos.escala(k, 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 5.0 + p)))


func _pintar_contagem(cores: Array) -> void:
	var f = fmod(t_estado, 1.0)
	for c in N:
		var p: int = partida.mapa[c]
		if p < 0:
			cores[c] = Color(0, 0, 0)
			continue
		var b = Jogos.borda_do_jogador(p)
		var dist = abs(float(c / LADO - b)) / 5.0
		var cheio = 1.0 if dist <= f * 1.4 else 0.0
		cores[c] = Jogos.escala(Jogos.CORES_JOG[p], 0.1 + 0.16 * cheio)
	var d = int(clamp(3 - int(t_estado), 1, 3))
	if partida.fase_atual != null:
		for p in partida.ativos:
			partida.fase_atual._digito_na_zona(cores, d, p, Color(1, 1, 1))


## fim: a cor de quem venceu toma a mesa inteira, com fogos
func _pintar_fim(cores: Array, delta: float) -> void:
	var k: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
	for c in N:
		var x = c % LADO
		var y = c / LADO
		var d = Vector2(x - 5.5, y - 5.5).length()
		var cheio: float = clamp(t_estado * 6.0 - d, 0.0, 1.0)
		var v = 0.12 + (0.45 + 0.15 * sin(t * 4.0 - d * 0.8)) * cheio
		cores[c] = Jogos.escala(k, v)
	_prox_fogo -= delta
	if _prox_fogo <= 0.0 and t_estado < 10.0 and t_estado > 1.2:
		_prox_fogo = 0.35
		_fogos.append({"x": rand_range(1.5, 10.5), "y": rand_range(1.5, 10.5), "t0": t,
			"cor": Color(1, 1, 1) if randf() < 0.5 else Arte.OURO})
	var vivos = []
	for fg in _fogos:
		var e: float = t - float(fg["t0"])
		if e > 0.8:
			continue
		vivos.append(fg)
		var cor: Color = fg["cor"]
		var raio = e * 10.0
		for c in N:
			var d = Vector2(c % LADO + 0.5 - float(fg["x"]), c / LADO + 0.5 - float(fg["y"])).length()
			var a = exp(-pow((d - raio) / 0.8, 2.0)) * (1.0 - e / 0.8)
			if a > 0.03:
				cores[c] = Jogos.somar(cores[c], Jogos.escala(cor, a))
	_fogos = vivos


# =============================================================================
#  ANIMACOES DA TV
# =============================================================================

func _atualizar_visual(delta: float) -> void:
	var alvo: Array
	match estado:
		ATRACAO:
			alvo = [Vector2(1340, 600 + 8.0 * sin(t * 0.9)), 820.0, 600.0, 520.0, 1.0]
		ENTRADA:
			alvo = [Vector2(960, 770), 760.0, 560.0, 400.0, 1.0]
		CONTAGEM:
			alvo = [Vector2(960, 640), 960.0, 700.0, 560.0, 1.0]
		JOGO:
			alvo = [Vector2(960, 770), 760.0, 560.0, 400.0, 1.0]
		_:
			alvo = [Vector2(960, 1500), 700.0, 520.0, 420.0, 0.0]
	var k = 1.0 - exp(-delta * 5.0)
	_esp_atual[0] = (_esp_atual[0] as Vector2).linear_interpolate(alvo[0], k)
	for i in range(1, 5):
		_esp_atual[i] = lerp(_esp_atual[i], alvo[i], k)
	espelho.definir(_esp_atual[0], _esp_atual[1], _esp_atual[2], _esp_atual[3])
	espelho.opacidade = _esp_atual[4]
	espelho.visivel = _esp_atual[4] > 0.01
	if partida != null:
		for p in 4:
			var alvo_p = float(partida.pontos[p])
			_pontos_vis[p] = lerp(_pontos_vis[p], alvo_p, 1.0 - exp(-delta * (10.0 if estado == JOGO else 2.2)))
			if abs(_pontos_vis[p] - alvo_p) < 0.6:
				_pontos_vis[p] = alvo_p
			_pulso[p] = max(0.0, _pulso[p] - delta * 3.0)
	var vivas = []
	for pt in _part:
		pt["vida"] = float(pt["vida"]) - delta
		if float(pt["vida"]) <= 0.0:
			continue
		pt["vel"] = (pt["vel"] as Vector2) * exp(-delta * 2.6) + Vector2(0, 260.0 * delta)
		pt["pos"] = (pt["pos"] as Vector2) + (pt["vel"] as Vector2) * delta
		vivas.append(pt)
	_part = vivas
	if estado == FIM and t_estado < 10.0 and fmod(t_estado, 0.6) < delta:
		var k2: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
		_faiscas(Vector2(rand_range(200, W - 200), rand_range(120, 480)), k2 if randf() < 0.6 else Arte.OURO,
			30, 700.0, 30.0)


func _faiscas(pos: Vector2, k: Color, n: int, vel: float, tam: float) -> void:
	for i in n:
		if _part.size() >= MAX_PART:
			return
		var a = randf() * TAU
		var d = rand_range(0.35, 0.8)
		_part.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * vel * rand_range(0.3, 1.0), "vida": d, "dur": d,
			"tam": tam * rand_range(0.5, 1.2), "cor": k})


# =============================================================================
#  CAMADAS DA TV
# =============================================================================

func _d_fundo() -> void:
	c_fundo.draw_texture_rect(arte.tex_fundo, Rect2(0, 0, W, H), false)


func _d_ui() -> void:
	match estado:
		ATRACAO:
			_ui_atracao()
		ENTRADA:
			_ui_entrada()
		CONTAGEM:
			_ui_contagem()
		JOGO:
			_ui_jogo()
		FIM:
			_ui_fim()
	if not (estado == ATRACAO and _cena_vitrine() == 0):
		arte.logo_linha(c_ui, Vector2(72, 44), 60)
	arte.logo_empresa(c_ui, Vector2(W - 72, 44), 60)
	_rodape()


func _d_mesa() -> void:
	var borda: Color = Arte.CIANO
	if estado == JOGO and partida.fase == partida.total_fases() - 1 and partida.intervalo <= 0.0 \
			and partida.resta_fase() <= 10.0:
		borda = Arte.PERIGO.linear_interpolate(Color(1, 1, 1), 0.3 * (0.5 + 0.5 * cos(fmod(partida.resta_fase(), 1.0) * TAU)))
	espelho.desenhar(c_mesa, mesa.cores, borda)


func _d_luz() -> void:
	var ci = c_luz
	espelho.desenhar_brilho(ci, mesa.cores, arte.tex_brilho)
	for pt in _part:
		var a: float = float(pt["vida"]) / float(pt["dur"])
		var s: float = float(pt["tam"]) * (0.4 + 0.6 * a)
		var k: Color = pt["cor"]
		ci.draw_texture_rect(arte.tex_brilho, Rect2((pt["pos"] as Vector2) - Vector2(s, s) * 0.5, Vector2(s, s)), false,
			Color(k.r, k.g, k.b, a * 0.9))
	match estado:
		ATRACAO:
			var r = _rect_cta()
			var p = 0.5 + 0.5 * sin(t * 3.2)
			arte.brilho(ci, r.position + r.size * 0.5, r.size + Vector2(160, 160), Arte.com_alfa(Arte.CIANO, 0.12 + 0.12 * p))
		JOGO:
			if not _anuncio.empty():
				var e: float = t - float(_anuncio["t0"])
				if e < 1.6:
					var a = Arte.sai(e / 0.2) * (1.0 - Arte.sai((e - 1.2) / 0.4))
					var w = 1200.0 * Arte.sai(e / 0.35)
					arte.brilho(ci, Vector2(960, 640), Vector2(w, 90), Arte.com_alfa(_anuncio["cor"], 0.45 * a))


func _d_frente() -> void:
	var ci = c_frente
	match estado:
		ENTRADA:
			_frente_entrada()
		CONTAGEM:
			_frente_contagem()
		JOGO:
			_frente_jogo()
		FIM:
			_frente_fim()
	var vivos = []
	for pp in _popups:
		var e: float = t - float(pp["t0"])
		var dur: float = pp["dur"]
		if e > dur:
			continue
		vivos.append(pp)
		var esc = 0.55 + 0.45 * Arte.sai_volta(e / 0.22)
		var a = 1.0 - Arte.sai((e - dur * 0.65) / (dur * 0.35))
		var pos: Vector2 = (pp["pos"] as Vector2) + Vector2(0, -90.0 * Arte.sai(e / dur))
		var k: Color = pp["cor"]
		arte.txt_escala(ci, "numero", pos, pp["txt"], pp["tam"], Arte.com_alfa(Arte.clarear(k, 0.2), a), esc, Arte.com_alfa(k, a))
	_popups = vivos


func _d_transicao() -> void:
	var e = t - _t_trans0
	if e > DURACAO_TRANSICAO:
		return
	var ci = c_transicao
	var q = 120.0
	for j in 9:
		for i in 16:
			var atraso = (i + j) * 0.02
			var fr: float = clamp((e - atraso) / 0.3, 0.0, 1.0)
			var s = 1.0 - Arte.sai(fr)
			if s <= 0.01:
				continue
			var tam = q * s
			ci.draw_rect(Rect2(Vector2(i * q + (q - tam) * 0.5, j * q + (q - tam) * 0.5), Vector2(tam, tam)), Arte.FUNDO2)


# =============================================================================
#  TELAS
# =============================================================================

func _cena_vitrine() -> int:
	return int(t_estado / 9.0) % 3


func _alfa_cena() -> float:
	var f = fmod(t_estado, 9.0)
	return Arte.sai(f / 0.7) * (1.0 - Arte.sai((f - 8.4) / 0.6))


func _rect_cta() -> Rect2:
	return Rect2(88, 852, 720, 104)


# ---- vitrine ---------------------------------------------------------------------

func _ui_atracao() -> void:
	var ci = c_ui
	var cena = _cena_vitrine()
	var a = _alfa_cena()
	var dx = -40.0 * (1.0 - a)
	match cena:
		0:
			arte.txt(ci, "rotulo", Vector2(96 + dx, 200), "MESA ARCADE INTERATIVA", 22, Arte.com_alfa(Arte.CIANO, a))
			arte.logo_grande(ci, Vector2(40 + dx, 220), 820, a)
			arte.txt(ci, "texto", Vector2(96 + dx, 700), "A mesa de luz que reage ao seu toque.", 34, Arte.com_alfa(Arte.TEXTO2, a))
			var x = 96.0 + dx
			for s in ["ATÉ 4 JOGADORES", "4 FASES", "GANHE TICKETS"]:
				var r: Rect2 = arte.chip(ci, Vector2(x, 738), s, 17, Color(1, 1, 1, 0.08 * a), Arte.com_alfa(Arte.TEXTO, a))
				x = r.end.x + 14.0
		1:
			arte.txt(ci, "rotulo", Vector2(96 + dx, 228), "COMO É A PARTIDA", 22, Arte.com_alfa(Arte.CIANO, a))
			for j in Jogos.FASES.size():
				var aj = Arte.sai((fmod(t_estado, 9.0) - 0.15 * j) / 0.6) * a
				var r = Rect2(88 + dx - 30.0 * (1.0 - aj), 256 + j * 140, 820, 124)
				var k: Color = PALETA[j % PALETA.size()]
				arte.painel(ci, r, k, 0.15, 24, aj)
				arte.txt_meio(ci, "titulo", Vector2(r.position.x + 56, r.position.y + 62), str(j + 1), 56, Arte.com_alfa(k, aj))
				arte.txt(ci, "titulo", Vector2(r.position.x + 120, r.position.y + 56), Jogos.FASES[j]["nome"], 30,
					Arte.com_alfa(Arte.TEXTO, aj))
				arte.txt(ci, "leve", Vector2(r.position.x + 120, r.position.y + 96), Jogos.FASES[j]["dica"], 20,
					Arte.com_alfa(Arte.TEXTO2, aj))
		2:
			arte.txt(ci, "rotulo", Vector2(96 + dx, 228), "HALL DA FAMA", 22, Arte.com_alfa(Arte.OURO, a))
			arte.icone_trofeu(ci, Vector2(130 + dx, 300), 70, Arte.com_alfa(Arte.OURO, a))
			arte.txt(ci, "titulo", Vector2(184 + dx, 322), "RECORDES", 64, Arte.com_alfa(Arte.TEXTO, a))
			if recordes.empty():
				arte.txt(ci, "texto", Vector2(96 + dx, 420), "Seja o primeiro recorde da mesa!", 30, Arte.com_alfa(Arte.TEXTO2, a))
			for j in recordes.size():
				var aj = Arte.sai((fmod(t_estado, 9.0) - 0.12 * j) / 0.6) * a
				var r = Rect2(88 + dx - 30.0 * (1.0 - aj), 370 + j * 92, 820, 78)
				var rec: Dictionary = recordes[j]
				var k: Color = Jogos.CORES_JOG[int(rec["p"])]
				arte.painel(ci, r, Arte.OURO if j == 0 else k, 0.1, 20, aj)
				arte.txt_meio(ci, "titulo", Vector2(r.position.x + 50, r.position.y + 39), "%dº" % (j + 1), 30,
					Arte.com_alfa(Arte.OURO if j == 0 else Arte.TEXTO2, aj))
				arte.chip(ci, Vector2(r.position.x + 100, r.position.y + 21), "P%d" % (int(rec["p"]) + 1), 18,
					Arte.com_alfa(k, aj), Arte.com_alfa(Arte.FUNDO, aj), "titulo")
				arte.txt_meio(ci, "numero", Vector2(r.position.x + 200, r.position.y + 39), Arte.milhar(int(rec["pontos"])), 44,
					Arte.com_alfa(Arte.TEXTO, aj), -1)
				arte.txt_meio(ci, "texto", Vector2(r.end.x - 30, r.position.y + 39), str(rec["data"]), 22,
					Arte.com_alfa(Arte.TEXTO3, aj), 1)
	var r = _rect_cta()
	var p = 0.5 + 0.5 * sin(t * 3.2)
	arte.caixa(ci, r, Color(0.06, 0.09, 0.17, 0.92), 52, 2, Arte.com_alfa(Arte.CIANO, 0.45 + 0.4 * p))
	arte.icone_toque(ci, r.position + Vector2(58, 52), 64, Arte.CIANO, t)
	arte.txt_meio(ci, "forte", Vector2(r.position.x + 112, r.position.y + 52), "TOQUE NA MESA PARA JOGAR", 30, Arte.TEXTO, -1)


# ---- placar: os 4 jogadores lado a lado -------------------------------------------

func _rects_placar() -> Array:
	var larg = 418.0
	var gap = 24.0
	var x0 = (W - 4.0 * larg - 3.0 * gap) * 0.5
	var r = []
	for i in 4:
		r.append(Rect2(x0 + i * (larg + gap), 196, larg, 276))
	return r


## posicao de cada jogador (0 = primeiro), empates dividem a posicao
func _posicoes() -> Array:
	var r = [0, 0, 0, 0]
	for p in partida.ativos:
		for q in partida.ativos:
			if partida.pontos[q] > partida.pontos[p]:
				r[p] += 1
	return r


func _cartao_livre(r: Rect2, p: int, texto: String, k: Color, aceso: bool) -> void:
	var ci = c_ui
	arte.painel(ci, r, k if aceso else Color(1, 1, 1, 0.15), 0.6 if aceso else 0.0, 26, 1.0 if aceso else 0.7)
	arte.chip(ci, r.position + Vector2(28, 26), "P%d" % (p + 1), 22, k if aceso else Color(1, 1, 1, 0.14),
		Arte.FUNDO if aceso else Arte.TEXTO3, "titulo")
	arte.txt(ci, "rotulo", Vector2(r.end.x - 28, r.position.y + 58), Jogos.NOMES_JOG[p], 15, k if aceso else Arte.TEXTO3, 1)
	arte.txt_meio(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 160), texto, arte.tam_que_cabe("titulo", texto, 44,
		r.size.x - 50), Arte.TEXTO if aceso else Arte.TEXTO3)


func _cartao_jogador(r: Rect2, p: int, posicao: int) -> void:
	var ci = c_ui
	var k: Color = Jogos.CORES_JOG[p]
	var lider: bool = posicao == 0 and partida.ativos.size() > 1 and partida.pontos[p] > 0
	arte.painel(ci, r, k, 0.25 + 0.75 * _pulso[p] + (0.35 if lider else 0.0), 26)
	var pad = 28.0
	var selo: Rect2 = arte.chip(ci, r.position + Vector2(pad, 24), "P%d" % (p + 1), 22, k, Arte.FUNDO, "titulo")
	# sequencia de acertos ou o extra da fase (combo...)
	var extra = ""
	if partida.fase_atual != null and partida.intervalo <= 0.0:
		extra = partida.fase_atual.extra(p)
	var seq_ativa: bool = _seq[p] >= 3 and t - _t_ultimo_ponto[p] < 1.1
	if seq_ativa:
		arte.chip(ci, Vector2(selo.end.x + 10, selo.position.y + 7), "%d SEGUIDOS" % _seq[p], 13, Arte.OURO, Arte.FUNDO)
	elif extra != "":
		arte.chip(ci, Vector2(selo.end.x + 10, selo.position.y + 7), extra, 13, Arte.com_alfa(Arte.OURO, 0.18), Arte.OURO)
	if partida.ativos.size() > 1:
		var txt = "%dº" % (posicao + 1)
		arte.txt(ci, "titulo", Vector2(r.end.x - pad, r.position.y + 62), txt, 34, Arte.OURO if posicao == 0 else Arte.TEXTO2, 1)
		if lider:
			arte.icone_coroa(ci, Vector2(r.end.x - pad - arte.larg("titulo", txt, 34) - 30, r.position.y + 46), 36, Arte.OURO)
	# pontos
	var valor = Arte.milhar(int(round(_pontos_vis[p])))
	var tam = arte.tam_que_cabe("numero", valor, 124, r.size.x - 2.0 * pad)
	var esc = 1.0 + 0.06 * _pulso[p]
	var placa = Rect2(r.position.x + 14, r.position.y + 76, r.size.x - 28, 116)
	arte.caixa(ci, placa, Color(0, 0, 0, 0.45), 18)
	ci.draw_set_transform(Vector2(r.position.x + r.size.x * 0.5, placa.position.y + placa.size.y * 0.5), 0.0, Vector2(esc, esc))
	arte.neon(ci, "numero", Vector2(0, arte.cap("numero", tam) * 0.5), valor, tam, Color(1, 1, 1), k, 0, 1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# barra: quanto falta para alcancar o lider
	var melhor = 1
	for q in partida.ativos:
		melhor = int(max(melhor, partida.pontos[q]))
	var yb = r.end.y - 74.0
	arte.barra(ci, Rect2(r.position.x + pad, yb, r.size.x - 2.0 * pad, 12), float(partida.pontos[p]) / melhor, k)
	arte.txt(ci, "texto", Vector2(r.position.x + pad, yb + 46), "%d acertos · %d vermelhos" % [partida.acertos[p],
		partida.vermelhos[p]], 18, Arte.TEXTO2)
	var tk = tickets(int(round(_pontos_vis[p])))
	arte.txt(ci, "numero", Vector2(r.end.x - pad, yb + 50), str(tk), 30, Arte.OURO, 1)
	arte.icone_ticket(ci, Vector2(r.end.x - pad - arte.larg("numero", str(tk), 30) - 28, yb + 39), 32, Arte.OURO,
		Color(0.06, 0.08, 0.15))


func _placar() -> void:
	var rs = _rects_placar()
	var ordem = _posicoes()
	for p in 4:
		if partida.ativos.has(p):
			_cartao_jogador(rs[p], p, ordem[p])
		else:
			_cartao_livre(rs[p], p, "LIVRE", Jogos.CORES_JOG[p], false)


# ---- entrada ------------------------------------------------------------------------

func _ui_entrada() -> void:
	var ci = c_ui
	var a = Arte.sai(t_estado / 0.5)
	arte.neon(ci, "titulo", Vector2(W * 0.5, 150), "ENTRE NO JOGO!", 56, Arte.com_alfa(Arte.TEXTO, a),
		Arte.com_alfa(Arte.CIANO, a), 0, 0.6)
	var rs = _rects_placar()
	for p in 4:
		var r: Rect2 = rs[p]
		r.position.y += 20
		var k: Color = Jogos.CORES_JOG[p]
		if entrou[p]:
			var e: float = t - t_entrou[p]
			var esc = 1.0 + 0.12 * (1.0 - Arte.sai(e / 0.4))
			ci.draw_set_transform(r.position + r.size * 0.5, 0.0, Vector2(esc, esc))
			_cartao_livre(Rect2(-r.size * 0.5, r.size), p, "PRONTO!", k, true)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var pulso = 0.5 + 0.5 * sin(t * 4.0 + p)
			_cartao_livre(r, p, "BATA NO SEU PONTO", k, false)
			arte.caixa(ci, r, Color(0, 0, 0, 0), 26, 3, Arte.com_alfa(k, 0.25 + 0.5 * pulso))


func _frente_entrada() -> void:
	var ci = c_frente
	var algum = false
	for p in 4:
		algum = algum or entrou[p]
	if algum:
		var centro = Vector2(W * 0.5, 550)
		var seg = int(ceil(espera))
		arte.caixa(ci, Rect2(centro - Vector2(330, 34), Vector2(660, 68)), Color(0.05, 0.07, 0.13, 0.92), 34, 2,
			Arte.com_alfa(Arte.ROSA, 0.6))
		arte.txt_meio(ci, "forte", centro, "COMEÇA EM %d s · MAIS ALGUÉM?" % seg, 26, Arte.TEXTO)
	else:
		arte.txt_meio(ci, "texto", Vector2(W * 0.5, 550), "Cada jogador bate no ponto aceso da sua posição na mesa", 26,
			Arte.TEXTO2)
	# rotulo P1..P4 em cima de cada ponto da mesa 3D
	for p in 4:
		var cel: int = Jogos.celulas_entrada(p)[0]
		var pos: Vector2 = espelho.tela_da_celula(cel)
		var k: Color = Jogos.CORES_JOG[p]
		arte.chip(ci, pos + Vector2(0, -52), "P%d" % (p + 1), 16, k if entrou[p] else Color(0.05, 0.07, 0.13, 0.9),
			Arte.FUNDO if entrou[p] else k, "titulo", 0)


# ---- 3, 2, 1 --------------------------------------------------------------------------

func _ui_contagem() -> void:
	var ci = c_ui
	var a = Arte.sai(t_estado / 0.4)
	arte.neon(ci, "titulo", Vector2(W * 0.5, 196), "PREPARE-SE!", 70, Arte.com_alfa(Arte.TEXTO, a), Arte.com_alfa(Arte.ROSA, a), 0, 0.8)
	arte.chip(ci, Vector2(W * 0.5, 226), "FASE 1 · %s" % Jogos.FASES[0]["nome"], 16, Color(1, 1, 1, 0.08 * a),
		Arte.com_alfa(Arte.TEXTO2, a), "rotulo", 0)


func _frente_contagem() -> void:
	var ci = c_frente
	for p in partida.ativos:
		var centro = _centro_zona_tela(p)
		var k: Color = Jogos.CORES_JOG[p]
		var r: Rect2 = arte.chip(ci, centro + Vector2(0, -26), "P%d" % (p + 1), 20, k, Arte.FUNDO, "titulo", 0)
		ci.draw_arc(r.position + r.size * 0.5, r.size.x * 0.75 + 8.0 * sin(t * 6.0), 0, TAU, 40, Arte.com_alfa(k, 0.5), 3.0, true)
	var d = int(clamp(3 - int(t_estado), 1, 3))
	var f = fmod(t_estado, 1.0)
	var esc = 1.25 - 0.25 * Arte.sai(f / 0.25)
	var a = 1.0 - Arte.sai((f - 0.85) / 0.15)
	var centro_tela = Vector2(W * 0.5, 650)
	arte.anel(ci, centro_tela, 190, 10, 1.0 - f, Arte.com_alfa(Arte.ROSA, 0.9 * a), Color(1, 1, 1, 0.08 * a))
	arte.txt_escala(ci, "titulo", centro_tela, str(d), 240, Color(1, 1, 1, a), esc, Arte.com_alfa(Arte.ROSA, a))


func _centro_zona_tela(p: int) -> Vector2:
	var soma = Vector2.ZERO
	var n = 0
	for c in N:
		if partida.mapa[c] == p:
			soma += Vector2((c % LADO + 0.5) / LADO, (c / LADO + 0.5) / LADO)
			n += 1
	return espelho.tela_de_mesa(soma / max(1.0, n))


# ---- partida ----------------------------------------------------------------------------

func _ui_jogo() -> void:
	var ci = c_ui
	# fase e relogio da fase
	var centro = Vector2(960, 100)
	var resta: float = partida.resta_fase()
	var dur: float = partida.fase_atual.duracao if partida.fase_atual != null else 1.0
	var ultima: bool = partida.fase == partida.total_fases() - 1
	var urgente: bool = ultima and partida.intervalo <= 0.0 and resta <= 10.0
	var k = Arte.PERIGO if urgente else Arte.ROSA
	arte.caixa(ci, Rect2(centro - Vector2(76, 76), Vector2(152, 152)), Color(0.05, 0.07, 0.13, 0.95), 76, 2, Color(1, 1, 1, 0.08))
	arte.anel(ci, centro, 62, 8, resta / dur if partida.intervalo <= 0.0 else 1.0, k)
	var bate = 1.0 + (0.18 * (1.0 - Arte.sai(fmod(resta, 1.0) / 0.3)) if urgente else 0.0)
	arte.txt_escala(ci, "numero", centro + Vector2(0, -6), str(int(ceil(resta))), 60,
		Color(1, 1, 1) if not urgente else Arte.clarear(k, 0.3), bate)
	arte.txt(ci, "rotulo", centro + Vector2(0, 38), "SEG", 13, Arte.TEXTO3, 0)
	# fases (bolinhas) e nome da fase
	var nf: int = partida.total_fases()
	for i in nf:
		var pos = Vector2(960 - (nf - 1) * 22 + i * 44, 184)
		var feita: bool = i < partida.fase
		var atual: bool = i == partida.fase
		ci.draw_circle(pos, 9 if atual else 6, Arte.CIANO if (feita or atual) else Color(1, 1, 1, 0.18))
	_placar()
	arte.chip(ci, Vector2(W * 0.5, 492), "FASE %d · %s" % [partida.fase + 1, partida.nome_fase()], 16,
		Color(0.05, 0.07, 0.13, 0.9), Arte.TEXTO2, "rotulo", 0)


func _frente_jogo() -> void:
	var ci = c_frente
	# intervalo entre fases: "FASE 2 · CHUVA"
	if partida.intervalo > 0.0:
		var e: float = Jogos.INTERVALO - partida.intervalo
		var a = Arte.sai(e / 0.3) * (1.0 - Arte.sai((e - (Jogos.INTERVALO - 0.3)) / 0.3))
		var esc = 1.3 - 0.3 * Arte.sai_volta(e / 0.4)
		var r = Rect2(260, 560, 1400, 300)
		arte.caixa(ci, r, Color(0.04, 0.06, 0.12, 0.94 * a), 34, 2, Arte.com_alfa(Arte.CIANO, 0.5 * a), 30, Arte.com_alfa(Arte.CIANO, 0.25 * a))
		arte.txt(ci, "rotulo", Vector2(960, 616), "FASE %d DE %d" % [partida.fase + 1, partida.total_fases()], 22,
			Arte.com_alfa(Arte.CIANO, a), 0)
		arte.txt_escala(ci, "titulo", Vector2(960, 700), partida.nome_fase(), 76, Arte.com_alfa(Arte.TEXTO, a), esc,
			Arte.com_alfa(Arte.CIANO, a))
		arte.txt(ci, "texto", Vector2(960, 800), partida.dica(), 26, Arte.com_alfa(Arte.TEXTO2, a), 0)
		return
	var resta: float = partida.resta_fase()
	if partida.fase == partida.total_fases() - 1 and resta <= 5.0 and resta > 0.0:
		var f = fmod(resta, 1.0)
		arte.txt_escala(ci, "titulo", Vector2(960, 770), str(int(ceil(resta))), 260, Color(1, 1, 1, 0.22 * f + 0.05),
			1.0 + 0.3 * f, Arte.com_alfa(Arte.PERIGO, 0.4 * f))
	if not _anuncio.empty():
		var e: float = t - float(_anuncio["t0"])
		if e < 1.6:
			var a = Arte.sai(e / 0.15) * (1.0 - Arte.sai((e - 1.2) / 0.4))
			var esc = 1.35 - 0.35 * Arte.sai_volta(e / 0.3)
			var k: Color = _anuncio["cor"]
			arte.txt_escala(ci, "titulo", Vector2(960, 640), _anuncio["txt"], 50, Arte.com_alfa(Arte.clarear(k, 0.35), a), esc,
				Arte.com_alfa(k, a))


# ---- fim ---------------------------------------------------------------------------------

func _ui_fim() -> void:
	var ci = c_ui
	var k: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
	var a = Arte.sai(t_estado / 0.5)
	var titulo = "FIM DE JOGO!" if ranking.size() == 1 else ("EMPATE!" if empate else "P%d VENCEU!" % (ranking[0] + 1))
	var esc = 1.6 - 0.6 * Arte.sai_volta(t_estado / 0.6)
	arte.chip(ci, Vector2(W * 0.5, 112), "RESULTADO · %d FASES" % partida.total_fases(), 16, Color(1, 1, 1, 0.08 * a),
		Arte.com_alfa(Arte.TEXTO2, a), "rotulo", 0)
	arte.txt_escala(ci, "titulo", Vector2(W * 0.5, 214), titulo, 100, Arte.com_alfa(Arte.clarear(k, 0.25), a), esc, Arte.com_alfa(k, a))
	var area = Rect2(80, 340, 1080, 600)
	var gap = 18.0
	var n: int = ranking.size()
	var alt: float = min(240.0, (area.size.y - gap * (n - 1)) / n)
	var y0 = area.position.y + (area.size.y - alt * n - gap * (n - 1)) * 0.5
	var ordem = _posicoes()
	for i in n:
		var p: int = ranking[i]
		var e = Arte.sai_volta((t_estado - 0.5 - 0.15 * i) / 0.5)
		var r = Rect2(area.position.x - 160.0 * (1.0 - e), y0 + i * (alt + gap), area.size.x, alt)
		_linha_ranking(r, p, ordem[p], Arte.sai((t_estado - 0.5 - 0.15 * i) / 0.4))
	_painel_calor(Rect2(1200, 340, 640, 600))
	if t_estado > 3.0:
		var r = Rect2(W * 0.5 - 390, 962, 780, 74)
		var aa = Arte.sai((t_estado - 3.0) / 0.4)
		arte.caixa(ci, r, Color(0.06, 0.09, 0.17, 0.92 * aa), 37, 2, Arte.com_alfa(Arte.CIANO, 0.6 * aa))
		arte.icone_toque(ci, r.position + Vector2(40, 37), 46, Arte.com_alfa(Arte.CIANO, aa), t)
		arte.txt_meio(ci, "forte", Vector2(r.position.x + 80, r.position.y + 37), "TOQUE NA MESA PARA JOGAR DE NOVO", 23,
			Arte.com_alfa(Arte.TEXTO, aa), -1)
		arte.anel(ci, Vector2(r.end.x - 40, r.position.y + 37), 18, 4, 1.0 - (t_estado - 3.0) / 10.0, Arte.com_alfa(Arte.CIANO, aa))


func _linha_ranking(r: Rect2, p: int, posicao: int, a: float) -> void:
	var ci = c_ui
	var k: Color = Jogos.CORES_JOG[p]
	var primeiro = posicao == 0 and not empate
	arte.painel(ci, r, k, 0.9 if primeiro else 0.2, 26, a)
	var cy = r.position.y + r.size.y * 0.5
	var grande = r.size.y >= 200.0
	var cor_pos = Arte.OURO if posicao == 0 else Arte.TEXTO2
	arte.txt_meio(ci, "titulo", Vector2(r.position.x + 70, cy), "%dº" % (posicao + 1), 62 if grande else 50, Arte.com_alfa(cor_pos, a))
	if primeiro:
		arte.icone_coroa(ci, Vector2(r.position.x + 70, cy - (78 if grande else 62)), 44, Arte.com_alfa(Arte.OURO, a))
	arte.chip(ci, Vector2(r.position.x + 150, cy - 22), "P%d" % (p + 1), 20, Arte.com_alfa(k, a), Arte.com_alfa(Arte.FUNDO, a), "titulo")
	var pontos = int(round(_pontos_vis[p]))
	var tam = 96 if grande else 70
	arte.neon(ci, "numero", Vector2(r.position.x + 270, cy + arte.cap("titulo", tam) * 0.5 - (14 if grande else 8)),
		Arte.milhar(pontos), tam, Arte.com_alfa(Arte.TEXTO, a), Arte.com_alfa(k, a), -1, 0.6 if primeiro else 0.0)
	arte.txt(ci, "texto", Vector2(r.position.x + 272, cy + (62 if grande else 46)), "%d acertos · %d vermelhos · sequência %d" % [
		partida.acertos[p], partida.vermelhos[p], _melhor_seq[p]], 19, Arte.com_alfa(Arte.TEXTO3, a))
	var tk = tickets(partida.pontos[p])
	var tt = 54 if grande else 44
	arte.txt_meio(ci, "numero", Vector2(r.end.x - 36, cy), str(tk), tt, Arte.com_alfa(Arte.OURO, a), 1)
	arte.icone_ticket(ci, Vector2(r.end.x - 74 - arte.larg("numero", str(tk), tt), cy), 56 if grande else 50,
		Arte.com_alfa(Arte.OURO, a), Color(0.06, 0.08, 0.15))
	arte.txt(ci, "rotulo", Vector2(r.end.x - 36, cy + (58 if grande else 44)), "TICKETS", 13, Arte.com_alfa(Arte.TEXTO3, a), 1)


## mapa de calor como imagem (feito uma vez, no fim da partida)
func _textura_calor() -> ImageTexture:
	var maximo = 1
	for c in N:
		maximo = int(max(maximo, _calor[c]))
	var passo = 10
	var img = Image.new()
	img.create(LADO * passo, LADO * passo, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.02, 0.025, 0.045, 1))
	img.lock()
	for i in N:
		var s = Vector2((i % LADO + 0.5) / LADO, (i / LADO + 0.5) / LADO)
		var m: Vector2 = espelho.mesa_de_s(s)
		var c = int(clamp(int(m.y * LADO), 0, LADO - 1)) * LADO + int(clamp(int(m.x * LADO), 0, LADO - 1))
		var p: int = partida.mapa[c]
		var v = pow(float(_calor[c]) / maximo, 0.6)
		var k: Color = Arte.CIANO if p < 0 else Jogos.CORES_JOG[p]
		var cor = Color(0.05, 0.06, 0.09).linear_interpolate(k.linear_interpolate(Color(1, 1, 1), v * v * 0.5), v)
		for yy in range(1, passo - 1):
			for xx in range(1, passo - 1):
				img.set_pixel((i % LADO) * passo + xx, (i / LADO) * passo + yy, cor)
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img, 0)
	return tex


func _painel_calor(r: Rect2) -> void:
	var ci = c_ui
	var a = Arte.sai((t_estado - 0.8) / 0.5)
	arte.painel(ci, r, Arte.CIANO, 0.15, 30, a)
	arte.txt(ci, "rotulo", r.position + Vector2(36, 58), "MAPA DE CALOR", 18, Arte.com_alfa(Arte.CIANO, a))
	var total = 0
	for c in N:
		total += _calor[c]
	arte.txt(ci, "texto", r.position + Vector2(36, 94), "Onde a mesa foi tocada · %d toques" % total, 20, Arte.com_alfa(Arte.TEXTO3, a))
	if _tex_calor != null:
		var lado = 380.0
		var q = Rect2(r.position + Vector2((r.size.x - lado) * 0.5, 130), Vector2(lado, lado))
		arte.caixa(ci, q.grow(8), Color(0.02, 0.025, 0.045, 0.95 * a), 10, 2, Color(1, 1, 1, 0.08 * a))
		ci.draw_texture_rect(_tex_calor, q, false, Color(1, 1, 1, a))
	var melhor = 0
	for p in partida.ativos:
		melhor = int(max(melhor, _melhor_seq[p]))
	arte.txt(ci, "texto", Vector2(r.position.x + r.size.x * 0.5, r.end.y - 34), "Maior sequência de acertos: %d" % melhor,
		20, Arte.com_alfa(Arte.TEXTO2, a), 0)


func _frente_fim() -> void:
	var ci = c_frente
	var dt = get_process_delta_time()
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
		var lx = Vector2(cos(g), sin(g)) * tam * 0.5
		var ly = Vector2(-sin(g), cos(g)) * tam * 0.3 * max(0.2, abs(sin(t * 4.0 + float(cf["fase"]))))
		var c = Vector2(cf["x"], cf["y"])
		ci.draw_colored_polygon(PoolVector2Array([c - lx - ly, c + lx - ly, c + lx + ly, c - lx + ly]), cf["cor"])
	if novo_recorde and t_estado > 1.0:
		var e = t_estado - 1.0
		var esc = 1.0 + 0.6 * (1.0 - Arte.elastico(e / 0.9))
		ci.draw_set_transform(Vector2(W * 0.5, 302), -0.03, Vector2(esc, esc))
		arte.caixa(ci, Rect2(-230, -34, 460, 68), Arte.OURO, 34, 0, Color(0, 0, 0, 0), 24, Arte.com_alfa(Arte.OURO, 0.5))
		arte.estrela(ci, Vector2(-190, 0), 20, Arte.FUNDO, t * 2.0)
		arte.estrela(ci, Vector2(190, 0), 20, Arte.FUNDO, -t * 2.0)
		arte.txt_meio(ci, "titulo", Vector2(0, 0), "NOVO RECORDE!", 32, Arte.FUNDO)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---- rodape e mesa virtual ------------------------------------------------------

func _rodape() -> void:
	var ci = c_ui
	var y = H - 44.0
	var dica = ""
	match estado:
		ENTRADA:
			var algum = false
			for p in 4:
				algum = algum or entrou[p]
			if not algum:
				dica = "Volta para o início em %ds" % int(ceil(25.0 - t_estado))
		CONTAGEM, JOGO:
			dica = partida.dica()
	if dica != "":
		arte.txt_meio(ci, "texto", Vector2(80, y), dica, 22, Arte.TEXTO3, -1)
	var ok: bool = mesa.conectada()
	var status = ("MESA CONECTADA · %d/12 SENSORES" % mesa.numero_sensores()) if ok else "MESA DESCONECTADA · WI-FI GRIDBLAST"
	var k = Arte.VERDE if ok else Arte.PERIGO
	var w: float = arte.larg("rotulo", status, 14) + 64.0
	var r = Rect2(W - 72 - w, y - 20, w, 40)
	arte.caixa(ci, r, Color(0.05, 0.07, 0.13, 0.85), 20, 1, Arte.com_alfa(k, 0.35))
	ci.draw_circle(r.position + Vector2(24, 20), 6, Arte.com_alfa(k, 0.6 + 0.4 * sin(t * (2.0 if ok else 6.0))))
	arte.txt_meio(ci, "rotulo", r.position + Vector2(42, 20), status, 14, Arte.TEXTO2 if ok else k, -1)


func _d_virtual() -> void:
	if not mesa_virtual:
		return
	var ci = c_virtual
	var painel = Rect2(W - 72 - 420, 300, 420, 470)
	arte.painel(ci, painel, Arte.ROSA, 0.3, 24)
	arte.txt(ci, "rotulo", painel.position + Vector2(24, 44), "MESA VIRTUAL (V ESCONDE)", 14, Arte.TEXTO3)
	var lado = 372.0
	var o = painel.position + Vector2(24, 70)
	_rect_tabuleiro = Rect2(o, Vector2(lado, lado))
	var gap = 4.0
	var cel = (lado - (LADO - 1) * gap) / LADO
	ci.draw_rect(_rect_tabuleiro.grow(4), Color(0, 0, 0))
	for c in N:
		var r = Rect2(o + Vector2(c % LADO, c / LADO) * (cel + gap), Vector2(cel, cel))
		var k: Color = mesa.cores[c]
		ci.draw_rect(r, Color(0.08 + k.r, 0.09 + k.g, 0.13 + k.b))
		if mesa.tocados[c] == 1:
			ci.draw_rect(r.grow(2), Color(1, 1, 1), false, 2.0)
	arte.txt(ci, "leve", o + Vector2(lado * 0.5, lado + 30), "vista de cima · linha 0 em cima", 14, Arte.TEXTO3, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.scancode:
			KEY_V:
				mesa_virtual = not mesa_virtual
			KEY_ESCAPE:
				_mudar(ATRACAO)
			KEY_1, KEY_2, KEY_3, KEY_4:
				var p: int = event.scancode - KEY_1
				mesa.injetar_toque(Jogos.celulas_entrada(p)[0])
			KEY_SPACE:
				mesa.injetar_toque(randi() % N)
			KEY_F11:
				_alternar_tela_cheia()
			KEY_ENTER, KEY_KP_ENTER:
				if event.alt:
					_alternar_tela_cheia()
		return
	var apertou: bool = (event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not apertou:
		return
	var pos: Vector2 = make_input_local(event).position
	if mesa_virtual and _rect_tabuleiro.has_point(pos):
		var rel = (pos - _rect_tabuleiro.position) / _rect_tabuleiro.size * LADO
		mesa.injetar_toque(int(clamp(int(rel.y), 0, LADO - 1)) * LADO + int(clamp(int(rel.x), 0, LADO - 1)))
		return
	var c: int = espelho.celula_em(pos)
	if c >= 0:
		mesa.injetar_toque(c)
		return
	match estado:
		ENTRADA:
			var rs = _rects_placar()
			for p in 4:
				if (rs[p] as Rect2).grow(30).has_point(pos):
					mesa.injetar_toque(Jogos.celulas_entrada(p)[0])
		ATRACAO, FIM:
			mesa.injetar_toque(randi() % N)


## PC: alterna tela cheia / janela. Ao sair da tela cheia, a janela fica com
## 3/4 do monitor (sempre 16:9) e centralizada. Na TV Box nao faz nada.
func _alternar_tela_cheia() -> void:
	if OS.has_feature("mobile"):
		return
	OS.window_fullscreen = not OS.window_fullscreen
	if not OS.window_fullscreen:
		var tela: Vector2 = OS.get_screen_size()
		var larg: float = min(tela.x * 0.75, tela.y * 0.75 * W / H)
		OS.window_size = Vector2(round(larg), round(larg * H / W))
		OS.center_window()


# =============================================================================
#  RECORDES
# =============================================================================

func _carregar_recordes() -> void:
	var cf = ConfigFile.new()
	if cf.load(ARQUIVO_RECORDES) != OK:
		return
	var lista = cf.get_value("recordes", "top5", [])
	if typeof(lista) == TYPE_ARRAY:
		recordes = lista


func _salvar_recordes() -> void:
	var cf = ConfigFile.new()
	cf.set_value("recordes", "top5", recordes)
	cf.save(ARQUIVO_RECORDES)
