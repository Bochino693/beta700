extends Reference
## GRID BLAST - a partida e as fases (Godot 3.6).
##
## Uma partida passa por 4 FASES. Em todas, cada jogador bate nas luzes da
## SUA cor dentro da SUA area; o que muda e o vermelho que atrapalha:
##   1 CACA-LUZES        quadrados vermelhos aparecem soltos: bater tira pontos
##   2 FAIXA VERMELHA    uma faixa vermelha varre a area de ponta a ponta; ela
##                       apaga as luzes por onde passa e tira pontos de quem
##                       bater nela ou estiver com a mao no caminho
##   3 QUADRADO GIRANDO  um bloco vermelho 2x2 fica rodando pela borda da area
##                       e come as luzes; depois vem um segundo bloco
##   4 FRENESI           luzes rapidas e muita dourada, com o bloco girando e
##                       vermelhos soltos
## Antes de CADA fase: o nome e a dica da fase e depois 3, 2, 1 (na TV e na mesa).
## Os pontos de cada jogador somam de uma fase para a outra.
##
## Jogadores: as 4 posicoes da mesa (P1/P2 no lado de cima, P3/P4 no de
## baixo). Cada um entra batendo no seu ponto e joga SEMPRE no seu quadrante
## 6x6. Quadrante sem jogador fica desativado (apagado e sem toque).
##
## O main.gd le daqui: pontos, sons ([nome, tom]), eventos ({"tipo": ...}),
## fase atual, tempo, e pede pintar(cores) com um Array de 144 Color.
## Ele tambem copia em partida.pressionados quem esta com a mao na mesa.

const LADO := 12
const N := 144
const CORES_JOG := [Color("#2F8BFF"), Color("#FF8A1F"), Color("#3BE37A"), Color("#E04BFF")]
const NOMES_JOG := ["AZUL", "LARANJA", "VERDE", "ROXO"]
const COR_CIANO := Color("#22E1FF")
const COR_OURO := Color("#FFD447")
const COR_BOMBA := Color("#FF1E3C")

const FASES := [
	{"nome": "CAÇA-LUZES", "dica": "Bata nas luzes da sua cor. Quadrado vermelho tira pontos!", "dur": 20.0},
	{"nome": "FAIXA VERMELHA", "dica": "A faixa vermelha varre a área: tire a mão quando ela passar!", "dur": 20.0},
	{"nome": "QUADRADO GIRANDO", "dica": "O bloco vermelho gira e come as suas luzes. Não encoste!", "dur": 20.0},
	{"nome": "FRENESI", "dica": "Tudo mais rápido! Dourada vale muito, vermelho tira muito.", "dur": 18.0},
]
## Fonte 3x5 dos numeros desenhados na mesa (bit 2 = coluna da esquerda)
const DIGITOS := [[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 1, 1, 1], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7]]
const APRESENTA := 2.5   # segundos mostrando o nome e a dica da fase
const CONTA := 3.0       # depois, 3, 2, 1
const INTERVALO := 5.5   # APRESENTA + CONTA, antes de cada fase

## ponto de entrada de cada jogador na mesa (canto de cima-esquerdo do bloco 2x2)
const PONTOS_ENTRADA := [Vector2(2, 0), Vector2(8, 0), Vector2(2, 10), Vector2(8, 10)]


static func escala(c: Color, v: float) -> Color:
	return Color(c.r * v, c.g * v, c.b * v)


static func somar(a: Color, b: Color) -> Color:
	return Color(min(a.r + b.r, 1.0), min(a.g + b.g, 1.0), min(a.b + b.b, 1.0))


static func lado_do_jogador(p: int) -> int:   # 0 = de cima, 1 = de baixo
	return 0 if p < 2 else 1


static func borda_do_jogador(p: int) -> int:
	return 0 if p < 2 else LADO - 1


## quadrante da celula: 0 cima-esquerda (P1), 1 cima-direita (P2),
## 2 baixo-esquerda (P3), 3 baixo-direita (P4)
static func quadrante(c: int) -> int:
	return (0 if c % LADO < 6 else 1) + (0 if c / LADO < 6 else 2)


## mapa celula -> jogador (-1 = ninguem): cada jogador so no seu quadrante
static func montar_mapa(ativos: Array) -> Array:
	var mapa = []
	for c in N:
		var q = (0 if c % LADO < 6 else 1) + (0 if c / LADO < 6 else 2)
		mapa.append(q if ativos.has(q) else -1)
	return mapa


## celula do ponto de entrada sob c (-1 = nao e ponto de entrada).
## Aceita o bloco 2x2 e uma margem de 1 quadrado em volta.
static func entrada_em(c: int) -> int:
	var x = c % LADO
	var y = c / LADO
	for p in 4:
		var o: Vector2 = PONTOS_ENTRADA[p]
		if x >= o.x - 1 and x <= o.x + 2 and y >= o.y - 1 and y <= o.y + 2:
			return p
	return -1


static func celulas_entrada(p: int) -> Array:
	var o: Vector2 = PONTOS_ENTRADA[p]
	var r = []
	for dy in 2:
		for dx in 2:
			r.append(int(o.y + dy) * LADO + int(o.x + dx))
	return r


# =============================================================================
#  PARTIDA: junta as fases e soma os pontos
# =============================================================================
class Partida:
	extends Reference

	var ativos = []
	var mapa = []
	var pontos = [0, 0, 0, 0]
	var acertos = [0, 0, 0, 0]
	var vermelhos = [0, 0, 0, 0]     # quantas vezes levou vermelho
	var fase = -1
	var fase_atual = null
	var t_fase = 0.0                 # tempo dentro da fase
	var intervalo = 0.0              # > 0: apresentando a fase / 3, 2, 1
	var terminou = false
	var sons = []
	var eventos = []
	var t = 0.0
	var fator_duracao = 1.0          # o autoteste encurta as fases
	var pressionados = []            # 1 = mao em cima agora (vem da mesa)

	func _init(jogadores: Array) -> void:
		ativos = jogadores.duplicate()
		ativos.sort()
		for c in N:
			var q = (0 if c % LADO < 6 else 1) + (0 if c / LADO < 6 else 2)
			mapa.append(q if ativos.has(q) else -1)
			pressionados.append(0)
		proxima_fase()

	func proxima_fase() -> void:
		fase += 1
		if fase >= FASES.size():
			terminou = true
			return
		intervalo = INTERVALO
		t_fase = 0.0
		match fase:
			0:
				fase_atual = Luzes.new(self, false, true)
			1:
				fase_atual = Faixa.new(self)
			2:
				fase_atual = Girando.new(self, false)
			_:
				fase_atual = Girando.new(self, true)
		fase_atual.duracao = FASES[fase]["dur"] * fator_duracao
		eventos.append({"tipo": "fase", "fase": fase})

	func nome_fase() -> String:
		return FASES[fase]["nome"] if fase >= 0 and fase < FASES.size() else ""

	func dica() -> String:
		return FASES[fase]["dica"] if fase >= 0 and fase < FASES.size() else ""

	func resta_fase() -> float:
		if fase_atual == null:
			return 0.0
		return max(0.0, fase_atual.duracao - fase_atual.t)

	func total_fases() -> int:
		return FASES.size()

	## true durante o 3, 2, 1 antes da fase
	func em_contagem() -> bool:
		return intervalo > 0.0 and intervalo <= CONTA

	## 3, 2 ou 1 durante a contagem
	func numero_contagem() -> int:
		return int(clamp(ceil(intervalo), 1, 3))

	func atualizar(dt: float) -> void:
		if terminou:
			return
		t += dt
		if intervalo > 0.0:
			var antes = intervalo
			intervalo -= dt
			if intervalo > 0.0 and ceil(intervalo) <= CONTA and int(ceil(antes)) != int(ceil(intervalo)):
				sons.append(["bip", 1.0])
			if intervalo <= 0.0:
				intervalo = 0.0
				sons.append(["vai", 1.0])
			return
		fase_atual.atualizar(dt)
		t_fase = fase_atual.t
		if fase_atual.t >= fase_atual.duracao:
			proxima_fase()

	func tocar(c: int) -> void:
		if terminou or intervalo > 0.0 or fase_atual == null:
			return
		fase_atual.tocar(c)

	func pintar(cores: Array) -> void:
		if fase_atual == null:
			for c in N:
				cores[c] = Color(0, 0, 0)
			return
		if intervalo > 0.0:
			fase_atual.pintar_intervalo(cores, fase + 1, intervalo)
		else:
			fase_atual.pintar(cores)

	func ganhar(p: int, v: int, c: int) -> void:
		var antes: int = pontos[p]
		pontos[p] = int(max(0, pontos[p] + v))
		if v > 0:
			acertos[p] += 1
		if eventos.size() < 40:
			eventos.append({"tipo": "pontos", "p": p, "v": (pontos[p] - antes) if v < 0 else v, "c": c})

	func anunciar(txt: String, k: Color, cel: int = -1) -> void:
		eventos.append({"tipo": "anuncio", "txt": txt, "cor": k, "c": cel})

	func som(nome: String, tom: float = 1.0) -> void:
		if sons.size() < 12:
			sons.append([nome, tom])

	func lider() -> int:
		var melhor = -1
		for p in ativos:
			if melhor < 0 or pontos[p] > pontos[melhor]:
				melhor = p
		return melhor


# =============================================================================
#  FASE: base comum (area de cada jogador, efeitos, vermelhos soltos)
# =============================================================================
class Fase:
	extends Reference

	var partida
	var duracao = 18.0
	var t = 0.0
	var zona = [[], [], [], []]   # celulas de cada jogador
	var flash = []
	var flash_cor = []
	var ondas = []
	var vermelhos = []            # {"c", "p", "vida"}: quadrados vermelhos soltos
	var prox_vermelho = [2.0, 2.0, 2.0, 2.0]

	func _init(pt) -> void:
		partida = pt
		for c in N:
			flash.append(0.0)
			flash_cor.append(Color(1, 1, 1))
			var p: int = partida.mapa[c]
			if p >= 0:
				zona[p].append(c)

	func ativos() -> Array:
		return partida.ativos

	func escala(k: Color, v: float) -> Color:
		return Color(k.r * v, k.g * v, k.b * v)

	func somar(a: Color, b: Color) -> Color:
		return Color(min(a.r + b.r, 1.0), min(a.g + b.g, 1.0), min(a.b + b.b, 1.0))

	func dono(c: int) -> int:
		return partida.mapa[c]

	func borda(p: int) -> int:
		return 0 if p < 2 else LADO - 1

	## canto de cima-esquerdo do quadrante do jogador
	func origem(p: int) -> Vector2:
		return Vector2((p % 2) * 6, (p / 2) * 6)

	func cel(p: int, lx: int, ly: int) -> int:
		var o = origem(p)
		return (int(o.y) + ly) * LADO + int(o.x) + lx

	func cor(p: int) -> Color:
		return CORES_JOG[p]

	func prog() -> float:
		return clamp(t / duracao, 0.0, 1.0)

	func som(nome: String, tom: float = 1.0) -> void:
		partida.som(nome, tom)

	func ganhar(p: int, v: int, c: int) -> void:
		partida.ganhar(p, v, c)

	func anunciar(txt: String, k: Color, c: int = -1) -> void:
		partida.anunciar(txt, k, c)

	func piscar(c: int, k: Color, forca: float = 1.0) -> void:
		if c < 0 or c >= N:
			return
		if forca >= flash[c]:
			flash[c] = forca
			flash_cor[c] = k

	func onda(c: int, k: Color, vel: float = 13.0, forca: float = 0.85) -> void:
		if ondas.size() >= 6:
			ondas.pop_front()
		ondas.append({"x": c % LADO + 0.5, "y": c / LADO + 0.5, "cor": k, "t0": t, "vel": vel, "forca": forca})

	## o jogador levou vermelho (bateu ou estava com a mao no caminho)
	func penalizar(p: int, c: int, multa: int) -> void:
		ganhar(p, -multa, c)
		partida.vermelhos[p] += 1
		piscar(c, COR_BOMBA, 1.0)
		onda(c, COR_BOMBA, 14.0, 1.0)
		som("bomba")
		anunciar("VERMELHO! -%d" % multa, COR_BOMBA, c)

	func atualizar_base(dt: float) -> void:
		t += dt
		for c in N:
			if flash[c] > 0.0:
				flash[c] = max(0.0, flash[c] - dt * 4.0)
		_atualizar_vermelhos(dt)

	# ---- vermelhos soltos (CACA-LUZES e FRENESI) ----
	func chance_vermelho() -> float:
		return 0.0   # 0 = esta fase nao tem vermelho solto

	func celula_ocupada(_c: int) -> bool:
		return false

	func _atualizar_vermelhos(dt: float) -> void:
		var vivos = []
		for v in vermelhos:
			v["vida"] = float(v["vida"]) - dt
			if float(v["vida"]) > 0.0:
				vivos.append(v)
		vermelhos = vivos
		if t < 1.5 or chance_vermelho() <= 0.0:
			return
		for p in ativos():
			prox_vermelho[p] -= dt * chance_vermelho()
			if prox_vermelho[p] > 0.0:
				continue
			prox_vermelho[p] = rand_range(lerp(3.0, 1.6, prog()), lerp(5.0, 2.8, prog()))
			var livres = []
			for c in zona[p]:
				if celula_ocupada(c) or tem_vermelho(c):
					continue
				livres.append(c)
			if not livres.empty():
				vermelhos.append({"c": livres[randi() % livres.size()], "p": p, "vida": rand_range(1.8, 2.8)})

	func tem_vermelho(c: int) -> bool:
		for v in vermelhos:
			if int(v["c"]) == c:
				return true
		return false

	## devolve true se o toque foi num vermelho solto (e ja descontou)
	func tocou_vermelho(c: int, multa: int = 100) -> bool:
		for v in vermelhos:
			if int(v["c"]) == c:
				vermelhos.erase(v)
				penalizar(int(v["p"]), c, multa)
				return true
		return false

	func pintar_vermelhos(cores: Array) -> void:
		for v in vermelhos:
			var pulso = 0.6 + 0.4 * sin(t * 16.0)
			if float(v["vida"]) < 0.5 and fmod(float(v["vida"]), 0.16) < 0.08:
				pulso *= 0.3
			cores[int(v["c"])] = escala(COR_BOMBA, pulso)

	# ---- fundo e efeitos ----
	func chao(c: int, p: int, base: float = 0.06) -> Color:
		var y = c / LADO
		var perto = 1.0 - abs(float(y - borda(p))) / 5.0
		var v = base * (0.75 + 0.5 * perto) * (0.9 + 0.1 * sin(t * 2.0 - perto * 3.0))
		var k: Color = cor(p)
		return Color(k.r * v, k.g * v, k.b * v)

	func fundo(cores: Array, base: float = 0.05) -> void:
		for c in N:
			var p = dono(c)
			cores[c] = Color(0, 0, 0) if p < 0 else chao(c, p, base)

	func desenhar_efeitos(cores: Array) -> void:
		for c in N:
			if flash[c] > 0.0 and dono(c) >= 0:
				cores[c] = (cores[c] as Color).linear_interpolate(flash_cor[c], min(1.0, flash[c]))
		var vivas = []
		for o in ondas:
			var e: float = t - float(o["t0"])
			if e > 0.75:
				continue
			vivas.append(o)
			var raio: float = e * float(o["vel"])
			var forca: float = float(o["forca"]) * (1.0 - e / 0.75)
			var k: Color = o["cor"]
			var ox: float = o["x"]
			var oy: float = o["y"]
			var ya = int(max(0, floor(oy - raio - 1.5)))
			var yb = int(min(LADO - 1, ceil(oy + raio + 1.5)))
			var xa = int(max(0, floor(ox - raio - 1.5)))
			var xb = int(min(LADO - 1, ceil(ox + raio + 1.5)))
			for y in range(ya, yb + 1):
				for x in range(xa, xb + 1):
					var c = y * LADO + x
					if dono(c) < 0:
						continue   # quadrante desativado fica apagado
					var d = Vector2(x + 0.5 - ox, y + 0.5 - oy).length()
					var a = exp(-pow((d - raio) / 0.8, 2.0)) * forca
					if a > 0.03:
						cores[c] = somar(cores[c], escala(k, a))
		ondas = vivas

	## antes da fase: o numero da fase e depois 3, 2, 1 na area de cada jogador
	func pintar_intervalo(cores: Array, numero: int, resta: float) -> void:
		var contando: bool = resta <= CONTA
		var f = fmod(resta, 1.0)          # 1 -> 0 dentro de cada segundo
		for c in N:
			var p = dono(c)
			if p < 0:
				cores[c] = Color(0, 0, 0)
				continue
			var y = c / LADO
			var perto = 1.0 - abs(float(y - borda(p))) / 5.0
			if contando:
				# a cor do jogador enche a area a cada segundo
				var cheio = 1.0 if (1.0 - perto) <= (1.0 - f) * 1.2 else 0.0
				cores[c] = escala(cor(p), 0.06 + 0.16 * cheio)
			else:
				var onda_v = 0.5 + 0.5 * sin(partida.t * 6.0 - perto * 4.0)
				cores[c] = escala(cor(p), 0.06 + 0.12 * onda_v)
		for p in ativos():
			if contando:
				var d = int(clamp(ceil(resta), 1, 3))
				_digito_na_zona(cores, d, p, Color(1, 1, 1) if f > 0.25 else cor(p))
			else:
				_digito_na_zona(cores, numero, p, Color(1, 1, 1) if fmod(resta, 0.5) < 0.38 else cor(p))

	func _digito_na_zona(cores: Array, d: int, p: int, k: Color) -> void:
		var o = origem(p)
		var de_cima = borda(p) == 0
		var x = int(o.x) + 1
		var linhas: Array = DIGITOS[int(clamp(d, 0, 9))]
		var ya = int(o.y) if de_cima else int(o.y) + 1
		for gy in 5:
			for gx in 3:
				if (int(linhas[gy]) >> (2 - gx)) & 1 == 0:
					continue
				var xx = x + (2 - gx if de_cima else gx)
				var yy = ya + (4 - gy if de_cima else gy)
				if xx >= 0 and xx < LADO and yy >= 0 and yy < LADO:
					cores[yy * LADO + xx] = k

	# ---- a implementar em cada mecanica ----
	func atualizar(dt: float) -> void:
		atualizar_base(dt)

	func tocar(_c: int) -> void:
		pass

	func pintar(_cores: Array) -> void:
		pass

	func extra(_p: int) -> String:
		return ""

	## celulas vermelhas que se mexem (faixa, bloco) da area do jogador
	func celulas_obstaculo(_p: int) -> Array:
		return []


# =============================================================================
#  LUZES: bata nas luzes da sua cor (base das 4 fases)
# =============================================================================
class Luzes:
	extends Fase

	const NORMAL := 0
	const OURO := 1
	var rapido = false
	var soltos = false     # tem vermelhos soltos
	var luzes = []         # {"c", "p", "vida", "total", "tipo"}
	var prox = [0.4, 0.4, 0.4, 0.4]
	var combo = [0, 0, 0, 0]

	func _init(pt, frenesi: bool, com_soltos: bool).(pt):
		rapido = frenesi
		soltos = com_soltos

	func multa() -> int:
		return 200 if rapido else 100

	func chance_vermelho() -> float:
		if not soltos:
			return 0.0
		return 1.6 if rapido else 1.0

	## a celula esta coberta pelo vermelho que se mexe?
	func obstaculo(_c: int) -> bool:
		return false

	## o vermelho que se mexe vai passar aqui logo? (nao nasce luz)
	func perigo(c: int) -> bool:
		return obstaculo(c)

	func atualizar_obstaculos(_dt: float) -> void:
		pass

	func pintar_obstaculos(_cores: Array) -> void:
		pass

	func celula_ocupada(c: int) -> bool:
		if obstaculo(c):
			return true
		for l in luzes:
			if int(l["c"]) == c:
				return true
		return false

	func mult(p: int) -> int:
		return int(min(1 + combo[p] / 6, 3))

	func gerar(p: int) -> void:
		var livres = []
		for c in zona[p]:
			if celula_ocupada(c) or perigo(c) or tem_vermelho(c):
				continue
			livres.append(c)
		if livres.empty():
			return
		var tipo = OURO if randf() < (0.16 if rapido else 0.07) else NORMAL
		var vida: float = lerp(1.8, 1.0, prog())
		if rapido:
			vida = lerp(1.1, 0.7, prog())
		luzes.append({"c": livres[randi() % livres.size()], "p": p, "vida": vida, "total": vida, "tipo": tipo})

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		atualizar_obstaculos(dt)
		var restantes = []
		var qtd = [0, 0, 0, 0]
		for l in luzes:
			l["vida"] = float(l["vida"]) - dt
			var c: int = l["c"]
			var p: int = l["p"]
			if obstaculo(c):
				piscar(c, COR_BOMBA, 0.5)   # o vermelho passou e levou a luz
				continue
			if float(l["vida"]) <= 0.0:
				if combo[p] >= 6:
					anunciar("COMBO PERDIDO", COR_BOMBA, c)
				combo[p] = 0
				continue
			restantes.append(l)
			qtd[p] += 1
		luzes = restantes
		var maximo = (3 if rapido else 2) + int(prog() * 2.0)
		for p in ativos():
			prox[p] -= dt
			if prox[p] <= 0.0 and qtd[p] < maximo:
				gerar(p)
				if rapido:
					prox[p] = rand_range(0.15, 0.35)
				else:
					prox[p] = rand_range(lerp(0.5, 0.25, prog()), lerp(0.9, 0.5, prog()))

	func tocar(c: int) -> void:
		var p = dono(c)
		if p < 0:
			return
		if obstaculo(c):
			penalizar(p, c, multa())
			combo[p] = 0
			return
		if tocou_vermelho(c, multa()):
			combo[p] = 0
			return
		for l in luzes:
			if int(l["c"]) != c:
				continue
			luzes.erase(l)
			var m_antes = mult(p)
			combo[p] += 1
			var rapidez: float = float(l["vida"]) / float(l["total"])
			var base = 300 if int(l["tipo"]) == OURO else int(40 + 80 * rapidez)
			ganhar(p, base * mult(p), c)
			piscar(c, Color(1, 1, 1))
			if int(l["tipo"]) == OURO:
				onda(c, COR_OURO, 13.0, 1.0)
				som("ouro")
			else:
				onda(c, cor(p), 10.0, 0.45)
				som("pinta", min(1.0 + combo[p] * 0.02, 1.35))
			if mult(p) > m_antes:
				anunciar("COMBO ×%d" % mult(p), COR_OURO, c)
				som("combo")
			return
		piscar(c, Color(1, 1, 1), 0.15)

	func pintar(cores: Array) -> void:
		fundo(cores)
		for l in luzes:
			var c: int = l["c"]
			var p: int = l["p"]
			var k: Color = cor(p).linear_interpolate(Color(1, 1, 1), 0.2)
			if int(l["tipo"]) == OURO:
				k = Color(1, 1, 1) if fmod(t, 0.12) < 0.06 else COR_OURO
			var resta: float = float(l["vida"]) / float(l["total"])
			cores[c] = escala(k, 0.45 + 0.55 * resta)
		pintar_vermelhos(cores)
		pintar_obstaculos(cores)
		desenhar_efeitos(cores)

	func extra(p: int) -> String:
		return "COMBO ×%d" % mult(p) if mult(p) > 1 else ""


# =============================================================================
#  FAIXA VERMELHA (fase 2): uma faixa varre a area de ponta a ponta
# =============================================================================
class Faixa:
	extends Luzes

	## por jogador: pos (0..6 dentro da area), dir (+1/-1), eixo (0 = faixa
	## deitada andando para baixo/cima; 1 = faixa em pe andando para os lados),
	## espera (pausa fora da area antes da proxima passada), passada (contador)
	var faixas = []
	var punido = []     # [jogador][passada] ja levou multa por mao no caminho

	func _init(pt).(pt, false, false):
		for p in 4:
			faixas.append({"pos": -0.6, "dir": 1, "eixo": 0, "espera": 0.8 + 0.3 * p, "passada": 0})
			punido.append(-1)

	func velocidade() -> float:
		return lerp(2.4, 4.6, prog())   # quadrados por segundo

	func indice(p: int) -> int:
		var f: Dictionary = faixas[p]
		if float(f["espera"]) > 0.0:
			return -1
		var pos: float = f["pos"]
		if pos < 0.0 or pos >= 6.0:
			return -1
		return int(floor(pos))

	func cobre(p: int, c: int, idx: int) -> bool:
		if idx < 0 or dono(c) != p:
			return false
		var o = origem(p)
		var lx = c % LADO - int(o.x)
		var ly = c / LADO - int(o.y)
		return (ly if int(faixas[p]["eixo"]) == 0 else lx) == idx

	func obstaculo(c: int) -> bool:
		var p = dono(c)
		if p < 0:
			return false
		return cobre(p, c, indice(p))

	func perigo(c: int) -> bool:
		var p = dono(c)
		if p < 0:
			return false
		var idx = indice(p)
		if idx < 0:
			return false
		var prox_idx = idx + int(faixas[p]["dir"])
		return cobre(p, c, idx) or cobre(p, c, prox_idx)

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for c in zona[p]:
			if obstaculo(c):
				r.append(c)
		return r

	func atualizar_obstaculos(dt: float) -> void:
		for p in ativos():
			var f: Dictionary = faixas[p]
			if float(f["espera"]) > 0.0:
				f["espera"] = float(f["espera"]) - dt
				if float(f["espera"]) <= 0.0:
					som("whoosh", 1.0)
				continue
			f["pos"] = float(f["pos"]) + int(f["dir"]) * velocidade() * dt
			var pos: float = f["pos"]
			if (int(f["dir"]) > 0 and pos > 6.6) or (int(f["dir"]) < 0 and pos < -0.6):
				# terminou a passada: volta pelo outro sentido, as vezes troca o eixo
				f["dir"] = -int(f["dir"])
				f["passada"] = int(f["passada"]) + 1
				if int(f["passada"]) % 2 == 0:
					f["eixo"] = 1 - int(f["eixo"])
				f["espera"] = lerp(0.9, 0.35, prog())
				continue
			# mao no caminho da faixa: perde pontos (uma vez por passada)
			var idx = indice(p)
			if idx >= 0 and punido[p] != int(f["passada"]):
				for c in zona[p]:
					if cobre(p, c, idx) and int(partida.pressionados[c]) == 1:
						punido[p] = int(f["passada"])
						penalizar(p, c, multa())
						combo[p] = 0
						break

	func pintar_obstaculos(cores: Array) -> void:
		for p in ativos():
			var f: Dictionary = faixas[p]
			if float(f["espera"]) > 0.0:
				# aviso: a borda de onde a faixa vai sair pisca fraquinho
				if fmod(t, 0.3) < 0.15:
					var lado = 0 if int(f["dir"]) > 0 else 5
					for c in zona[p]:
						if cobre(p, c, lado):
							cores[c] = somar(cores[c], escala(COR_BOMBA, 0.12))
				continue
			var pos: float = f["pos"]
			var idx = indice(p)
			var atras = idx - int(f["dir"])
			for c in zona[p]:
				if cobre(p, c, idx):
					cores[c] = escala(COR_BOMBA, 0.85 + 0.15 * sin(t * 30.0))
				elif cobre(p, c, atras):
					var resto = abs(pos - (idx + 0.5))
					cores[c] = somar(cores[c], escala(COR_BOMBA, 0.25 * (1.0 - resto)))


# =============================================================================
#  QUADRADO GIRANDO (fase 3) e FRENESI (fase 4): bloco vermelho 2x2 que
#  roda pela borda da area e come as luzes
# =============================================================================
class Girando:
	extends Luzes

	## caminho do canto de cima-esquerdo do bloco 2x2 pela borda da area 6x6
	const CAMINHO := [Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(3, 0), Vector2(4, 0), Vector2(4, 1),
		Vector2(4, 2), Vector2(4, 3), Vector2(4, 4), Vector2(3, 4), Vector2(2, 4), Vector2(1, 4), Vector2(0, 4),
		Vector2(0, 3), Vector2(0, 2), Vector2(0, 1)]
	var blocos = []        # {"p", "s" (posicao no caminho), "sentido"}
	var segundo = false    # ja entrou o segundo bloco
	var ultimo_toque = [-9.0, -9.0, -9.0, -9.0]

	func _init(pt, frenesi: bool).(pt, frenesi, frenesi):
		for p in 4:
			blocos.append({"p": p, "s": float(randi() % 16), "sentido": 1 if p % 2 == 0 else -1})

	func velocidade() -> float:
		return lerp(3.5, 6.5, prog()) if rapido else lerp(2.5, 5.0, prog())

	func canto(b: Dictionary) -> Vector2:
		var i = posmod(int(floor(float(b["s"]))), CAMINHO.size())
		return CAMINHO[i]

	func cobre_bloco(b: Dictionary, c: int) -> bool:
		var p: int = b["p"]
		if dono(c) != p:
			return false
		var o = origem(p)
		var k = canto(b)
		var lx = c % LADO - int(o.x)
		var ly = c / LADO - int(o.y)
		return lx >= k.x and lx <= k.x + 1 and ly >= k.y and ly <= k.y + 1

	func obstaculo(c: int) -> bool:
		for b in blocos:
			if partida.ativos.has(int(b["p"])) and cobre_bloco(b, c):
				return true
		return false

	func perigo(c: int) -> bool:
		if obstaculo(c):
			return true
		for b in blocos:
			if not partida.ativos.has(int(b["p"])):
				continue
			var adiante = {"p": b["p"], "s": float(b["s"]) + int(b["sentido"]) * 1.0}
			if cobre_bloco(adiante, c):
				return true
		return false

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for c in zona[p]:
			if obstaculo(c):
				r.append(c)
		return r

	func atualizar_obstaculos(dt: float) -> void:
		if not segundo and prog() > 0.45:
			segundo = true
			var novos = []
			for b in blocos:
				novos.append({"p": b["p"], "s": float(b["s"]) + 8.0, "sentido": b["sentido"]})
			for b in novos:
				blocos.append(b)
			anunciar("MAIS UM BLOCO!", COR_BOMBA, -1)
		for b in blocos:
			var antes = canto(b)
			b["s"] = float(b["s"]) + int(b["sentido"]) * velocidade() * dt
			var p: int = b["p"]
			if not partida.ativos.has(p) or canto(b) == antes:
				continue
			# o bloco andou: quem estiver com a mao onde ele chegou perde pontos
			if t - ultimo_toque[p] < 0.8:
				continue
			for c in zona[p]:
				if cobre_bloco(b, c) and int(partida.pressionados[c]) == 1:
					ultimo_toque[p] = t
					penalizar(p, c, multa())
					combo[p] = 0
					break

	func pintar_obstaculos(cores: Array) -> void:
		for b in blocos:
			var p: int = b["p"]
			if not partida.ativos.has(p):
				continue
			var atras = {"p": p, "s": float(b["s"]) - int(b["sentido"]) * 1.0}
			for c in zona[p]:
				if cobre_bloco(b, c):
					cores[c] = escala(COR_BOMBA, 0.85 + 0.15 * sin(t * 24.0))
				elif cobre_bloco(atras, c):
					cores[c] = somar(cores[c], escala(COR_BOMBA, 0.18))
