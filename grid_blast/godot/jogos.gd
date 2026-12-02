extends Reference
## GRID BLAST - a partida e as fases (Godot 3.6).
##
## Uma partida passa por FASES, cada uma com uma mecanica diferente:
##   1 CACA-LUZES   bata nas luzes da sua cor antes que apaguem
##   2 CHUVA        gotas correm para a sua borda: bata antes que cheguem
##   3 PINTA        pinte a sua area e nao deixe apagar
##   4 FRENESI      luzes rapidas, muita luz dourada... e muito vermelho
## Em todas as fases o VERMELHO atrapalha: bater nele tira pontos.
## Os pontos de cada jogador somam de uma fase para a outra.
##
## Jogadores: as 4 posicoes da mesa (P1/P2 no lado de cima, P3/P4 no de
## baixo). Cada um entra batendo no seu ponto. A area de cada jogador:
##   - sozinho no seu lado da mesa: a metade inteira daquele lado;
##   - dois no mesmo lado: um quadrante 6x6 para cada.
##
## O main.gd le daqui: pontos, sons ([nome, tom]), eventos ({"tipo": ...}),
## fase atual, tempo, e pede pintar(cores) com um Array de 144 Color.

const LADO := 12
const N := 144
const CORES_JOG := [Color("#2F8BFF"), Color("#FF8A1F"), Color("#3BE37A"), Color("#E04BFF")]
const NOMES_JOG := ["AZUL", "LARANJA", "VERDE", "ROXO"]
const COR_CIANO := Color("#22E1FF")
const COR_OURO := Color("#FFD447")
const COR_BOMBA := Color("#FF1E3C")

const FASES := [
	{"nome": "CAÇA-LUZES", "dica": "Bata nas luzes da sua cor antes que apaguem. Vermelho tira pontos!", "dur": 18.0},
	{"nome": "CHUVA", "dica": "Bata nas gotas antes que cheguem na sua borda. Vermelho tira pontos!", "dur": 18.0},
	{"nome": "PINTA TERRITÓRIO", "dica": "Pinte a sua área e não deixe apagar. Fuja do vermelho!", "dur": 18.0},
	{"nome": "FRENESI", "dica": "Tudo mais rápido! Dourada vale muito, vermelho tira muito.", "dur": 16.0},
]
## Fonte 3x5 dos numeros desenhados na mesa (bit 2 = coluna da esquerda)
const DIGITOS := [[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 1, 1, 1], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7]]
const INTERVALO := 2.8   # segundos de "FASE 2" entre uma fase e outra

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


## mapa celula -> jogador (-1 = ninguem) para quem esta jogando
static func montar_mapa(ativos: Array) -> Array:
	var mapa = []
	for c in N:
		var x = c % LADO
		var y = c / LADO
		var lado = 0 if y < 6 else 1
		var dono = -1
		var no_lado = []
		for p in ativos:
			if lado_do_jogador(p) == lado:
				no_lado.append(p)
		if no_lado.size() == 1:
			dono = no_lado[0]
		elif no_lado.size() == 2:
			dono = (0 if x < 6 else 1) + lado * 2
		mapa.append(dono)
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
	var vermelhos = [0, 0, 0, 0]     # quantas vezes bateu no vermelho
	var fase = -1
	var fase_atual = null
	var t_fase = 0.0                 # tempo dentro da fase
	var intervalo = 0.0              # > 0: mostrando "FASE N"
	var terminou = false
	var sons = []
	var eventos = []
	var t = 0.0
	var fator_duracao = 1.0          # o autoteste encurta as fases

	func _init(jogadores: Array) -> void:
		ativos = jogadores.duplicate()
		ativos.sort()
		mapa = _montar_mapa(ativos)
		proxima_fase()
		intervalo = 0.0   # a fase 1 comeca direto depois do 3-2-1

	func _montar_mapa(lista: Array) -> Array:
		var r = []
		for c in N:
			var x = c % LADO
			var y = c / LADO
			var lado = 0 if y < 6 else 1
			var no_lado = []
			for p in lista:
				if (0 if p < 2 else 1) == lado:
					no_lado.append(p)
			var d = -1
			if no_lado.size() == 1:
				d = no_lado[0]
			elif no_lado.size() == 2:
				d = (0 if x < 6 else 1) + lado * 2
			r.append(d)
		return r

	func proxima_fase() -> void:
		fase += 1
		if fase >= FASES.size():
			terminou = true
			return
		intervalo = INTERVALO
		t_fase = 0.0
		match fase:
			0:
				fase_atual = CacaLuzes.new(self, false)
			1:
				fase_atual = Chuva.new(self)
			2:
				fase_atual = Territorio.new(self)
			_:
				fase_atual = CacaLuzes.new(self, true)
		fase_atual.duracao = FASES[fase]["dur"] * fator_duracao
		eventos.append({"tipo": "fase", "fase": fase})
		sons.append(["whoosh", 1.0])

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

	func atualizar(dt: float) -> void:
		if terminou:
			return
		t += dt
		if intervalo > 0.0:
			var antes = intervalo
			intervalo -= dt
			if int(ceil(antes)) != int(ceil(intervalo)) and intervalo > 0.0 and intervalo < 2.0:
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
#  FASE: base comum das mecanicas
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
	var vermelhos = []            # {"c", "p", "vida"}: quadrados vermelhos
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

	func atualizar_base(dt: float) -> void:
		t += dt
		for c in N:
			if flash[c] > 0.0:
				flash[c] = max(0.0, flash[c] - dt * 4.0)
		_atualizar_vermelhos(dt)

	# ---- o vermelho que atrapalha (igual em todas as fases) ----
	func chance_vermelho() -> float:
		return 1.0   # multiplica a frequencia (o FRENESI usa mais)

	func celula_ocupada(_c: int) -> bool:
		return false

	func _atualizar_vermelhos(dt: float) -> void:
		var vivos = []
		for v in vermelhos:
			v["vida"] = float(v["vida"]) - dt
			if float(v["vida"]) > 0.0:
				vivos.append(v)
		vermelhos = vivos
		if t < 1.5:
			return
		for p in ativos():
			prox_vermelho[p] -= dt * chance_vermelho()
			if prox_vermelho[p] > 0.0:
				continue
			prox_vermelho[p] = rand_range(lerp(3.0, 1.6, prog()), lerp(5.0, 2.8, prog()))
			var livres = []
			for c in zona[p]:
				if celula_ocupada(c):
					continue
				var ja = false
				for v in vermelhos:
					if int(v["c"]) == c:
						ja = true
				if not ja:
					livres.append(c)
			if not livres.empty():
				vermelhos.append({"c": livres[randi() % livres.size()], "p": p, "vida": rand_range(1.8, 2.8)})

	## devolve true se o toque foi num vermelho (e ja descontou os pontos)
	func tocou_vermelho(c: int, multa: int = 100) -> bool:
		for v in vermelhos:
			if int(v["c"]) == c:
				vermelhos.erase(v)
				var p: int = v["p"]
				ganhar(p, -multa, c)
				partida.vermelhos[p] += 1
				piscar(c, COR_BOMBA, 1.0)
				onda(c, COR_BOMBA, 14.0, 1.0)
				som("bomba")
				anunciar("VERMELHO! -%d" % multa, COR_BOMBA, c)
				return true
		return false

	func pintar_vermelhos(cores: Array) -> void:
		for v in vermelhos:
			var pulso = 0.6 + 0.4 * sin(t * 16.0)
			if float(v["vida"]) < 0.5 and fmod(float(v["vida"]), 0.16) < 0.08:
				pulso *= 0.3
			cores[int(v["c"])] = escala(COR_BOMBA, pulso)

	# ---- fundo e efeitos ----
	func fundo_vazio(c: int) -> Color:
		var x = c % LADO
		var y = c / LADO
		var v = 0.015 + 0.02 * (0.5 + 0.5 * sin(t * 1.3 + x * 0.55 + y * 0.3))
		return Color(COR_CIANO.r * v, COR_CIANO.g * v, COR_CIANO.b * v)

	func chao(c: int, p: int, base: float = 0.06) -> Color:
		var y = c / LADO
		var perto = 1.0 - abs(float(y - borda(p))) / 5.0
		var v = base * (0.75 + 0.5 * perto) * (0.9 + 0.1 * sin(t * 2.0 - perto * 3.0))
		var k: Color = cor(p)
		return Color(k.r * v, k.g * v, k.b * v)

	func ponto_suave(cores: Array, pos: Vector2, k: Color, forca: float = 1.0) -> void:
		var fx = pos.x - 0.5
		var fy = pos.y - 0.5
		var x0 = int(floor(fx))
		var y0 = int(floor(fy))
		var ax = fx - x0
		var ay = fy - y0
		for dy in 2:
			for dx in 2:
				var x = x0 + dx
				var y = y0 + dy
				if x < 0 or x >= LADO or y < 0 or y >= LADO:
					continue
				var w = (ax if dx == 1 else 1.0 - ax) * (ay if dy == 1 else 1.0 - ay)
				if w <= 0.01:
					continue
				var c = y * LADO + x
				cores[c] = somar(cores[c], escala(k, pow(w, 0.55) * forca))

	func desenhar_efeitos(cores: Array) -> void:
		for c in N:
			if flash[c] > 0.0:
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
					var d = Vector2(x + 0.5 - ox, y + 0.5 - oy).length()
					var a = exp(-pow((d - raio) / 0.8, 2.0)) * forca
					if a > 0.03:
						var c = y * LADO + x
						cores[c] = somar(cores[c], escala(k, a))
		ondas = vivas

	## "FASE N" desenhado na area de cada jogador, lido do lado dele
	func pintar_intervalo(cores: Array, numero: int, resta: float) -> void:
		for c in N:
			var p = dono(c)
			if p < 0:
				cores[c] = Color(0, 0, 0)
			else:
				var y = c / LADO
				var perto = 1.0 - abs(float(y - borda(p))) / 5.0
				var onda_v = 0.5 + 0.5 * sin(partida.t * 6.0 - perto * 4.0)
				cores[c] = escala(cor(p), 0.06 + 0.12 * onda_v)
		for p in ativos():
			_digito_na_zona(cores, numero, p, Color(1, 1, 1) if fmod(resta, 0.5) < 0.38 else cor(p))

	func _digito_na_zona(cores: Array, d: int, p: int, k: Color) -> void:
		var x0 = 99
		var x1 = -1
		var y0 = 99
		for c in zona[p]:
			x0 = int(min(x0, c % LADO))
			x1 = int(max(x1, c % LADO))
			y0 = int(min(y0, c / LADO))
		var de_cima = borda(p) == 0
		var x = x0 + (x1 - x0 + 1 - 3) / 2
		var linhas: Array = DIGITOS[int(clamp(d, 0, 9))]
		var ya = y0 if de_cima else y0 + 1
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



# =============================================================================
#  CACA-LUZES (fases 1 e 4)
# =============================================================================
class CacaLuzes:
	extends Fase

	const NORMAL := 0
	const OURO := 1
	var frenesi = false
	var luzes = []     # {"c", "p", "vida", "total", "tipo"}
	var prox = [0.4, 0.4, 0.4, 0.4]
	var combo = [0, 0, 0, 0]

	func _init(pt, rapido: bool).(pt):
		frenesi = rapido

	func chance_vermelho() -> float:
		return 2.2 if frenesi else 1.0

	func celula_ocupada(c: int) -> bool:
		for l in luzes:
			if int(l["c"]) == c:
				return true
		return false

	func mult(p: int) -> int:
		return int(min(1 + combo[p] / 6, 3))

	func gerar(p: int) -> void:
		var livres = []
		for c in zona[p]:
			if celula_ocupada(c):
				continue
			var ja = false
			for v in vermelhos:
				if int(v["c"]) == c:
					ja = true
			if not ja:
				livres.append(c)
		if livres.empty():
			return
		var tipo = OURO if randf() < (0.16 if frenesi else 0.07) else NORMAL
		var vida: float = lerp(1.7, 0.85, prog())
		if frenesi:
			vida = lerp(1.0, 0.65, prog())
		luzes.append({"c": livres[randi() % livres.size()], "p": p, "vida": vida, "total": vida, "tipo": tipo})

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		var restantes = []
		var qtd = [0, 0, 0, 0]
		for l in luzes:
			l["vida"] = float(l["vida"]) - dt
			var p: int = l["p"]
			if float(l["vida"]) <= 0.0:
				if combo[p] >= 6:
					anunciar("COMBO PERDIDO", COR_BOMBA, int(l["c"]))
				combo[p] = 0
				piscar(int(l["c"]), COR_BOMBA, 0.35)
				continue
			restantes.append(l)
			qtd[p] += 1
		luzes = restantes
		var maximo = (3 if frenesi else 1) + int(prog() * 2.5)
		for p in ativos():
			prox[p] -= dt
			if prox[p] <= 0.0 and qtd[p] < maximo:
				gerar(p)
				if frenesi:
					prox[p] = rand_range(0.12, 0.35)
				else:
					prox[p] = rand_range(lerp(0.55, 0.2, prog()), lerp(1.0, 0.5, prog()))

	func tocar(c: int) -> void:
		if tocou_vermelho(c, 200 if frenesi else 100):
			var p = dono(c)
			if p >= 0:
				combo[p] = 0
			return
		for l in luzes:
			if int(l["c"]) != c:
				continue
			luzes.erase(l)
			var p: int = l["p"]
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
				som("pinta", min(1.0 + combo[p] * 0.03, 1.6))
			if mult(p) > m_antes:
				anunciar("COMBO ×%d" % mult(p), COR_OURO, c)
				som("combo")
			return
		piscar(c, Color(1, 1, 1), 0.15)

	func pintar(cores: Array) -> void:
		for c in N:
			var p = dono(c)
			cores[c] = fundo_vazio(c) if p < 0 else chao(c, p, 0.05)
		for l in luzes:
			var c: int = l["c"]
			var p: int = l["p"]
			var k: Color = cor(p).linear_interpolate(Color(1, 1, 1), 0.2)
			if int(l["tipo"]) == OURO:
				k = Color(1, 1, 1) if fmod(t, 0.12) < 0.06 else COR_OURO
			var resta: float = float(l["vida"]) / float(l["total"])
			cores[c] = escala(k, 0.45 + 0.55 * resta)
		pintar_vermelhos(cores)
		desenhar_efeitos(cores)

	func extra(p: int) -> String:
		return "COMBO ×%d" % mult(p) if mult(p) > 1 else ""


# =============================================================================
#  CHUVA (fase 2)
# =============================================================================
class Chuva:
	extends Fase

	const NORMAL := 0
	const DOURADA := 1
	const VERMELHA := 2
	## gota: "y" e o centro da gota em quadrados (o centro do quadrado k e k + 0.5)
	var gotas = []
	var prox = [0.5, 0.5, 0.5, 0.5]
	var combo = [0, 0, 0, 0]

	func _init(pt).(pt):
		pass

	func chance_vermelho() -> float:
		return 0.0   # aqui o vermelho cai junto com as gotas

	func mult(p: int) -> int:
		return int(min(1 + combo[p] / 8, 2))

	func colunas(p: int) -> Array:
		var r = []
		for c in zona[p]:
			var x = c % LADO
			if not r.has(x):
				r.append(x)
		return r

	func gerar(p: int) -> void:
		var livres = []
		for x in colunas(p):
			var ocupada = false
			for g in gotas:
				if int(g["p"]) == p and int(g["x"]) == x:
					ocupada = true
			if not ocupada:
				livres.append(x)
		if livres.empty():
			return
		var b = borda(p)
		var dir = -1 if b == 0 else 1
		var y0 = 5.5 if b == 0 else 6.5   # nasce no meio da mesa
		var r = randf()
		var tipo = NORMAL
		if r < 0.08:
			tipo = DOURADA
		elif t > 2.0 and r < 0.25:
			tipo = VERMELHA
		var vel: float = lerp(2.0, 4.8, prog())
		if tipo == DOURADA:
			vel *= 1.5
		gotas.append({"x": livres[randi() % livres.size()], "y": y0, "p": p, "tipo": tipo, "vel": vel, "dir": dir})

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		var restantes = []
		var qtd = [0, 0, 0, 0]
		for g in gotas:
			var y_novo: float = float(g["y"]) + float(g["dir"]) * float(g["vel"]) * dt
			g["y"] = y_novo
			var p: int = g["p"]
			var b = borda(p)
			var caiu = y_novo < -0.3 if b == 0 else y_novo > float(LADO) + 0.3
			if caiu:
				var cel = b * LADO + int(g["x"])
				if int(g["tipo"]) != VERMELHA:
					ganhar(p, -30, cel)
					if combo[p] >= 8:
						anunciar("COMBO PERDIDO", COR_BOMBA, cel)
					combo[p] = 0
					piscar(cel, COR_BOMBA, 1.0)
					som("erro")
				continue
			restantes.append(g)
			qtd[p] += 1
		gotas = restantes
		var maximo = 1 + int(prog() * 2.6)
		for p in ativos():
			prox[p] -= dt
			if prox[p] <= 0.0 and qtd[p] < maximo:
				gerar(p)
				prox[p] = rand_range(lerp(0.7, 0.25, prog()), lerp(1.3, 0.6, prog()))

	func tocar(c: int) -> void:
		var x = c % LADO
		var y = c / LADO
		for g in gotas:
			if int(g["x"]) != x:
				continue
			if abs(y + 0.5 - float(g["y"])) > 0.95:
				continue
			gotas.erase(g)
			var p: int = g["p"]
			if int(g["tipo"]) == VERMELHA:
				ganhar(p, -100, c)
				partida.vermelhos[p] += 1
				combo[p] = 0
				piscar(c, COR_BOMBA, 1.0)
				onda(c, COR_BOMBA, 14.0, 1.0)
				som("bomba")
				anunciar("VERMELHO! -100", COR_BOMBA, c)
				return
			var dist: int = int(abs(borda(p) - y))
			var m_antes = mult(p)
			combo[p] += 1
			var base = 150 if int(g["tipo"]) == DOURADA else 40
			ganhar(p, (base + 10 * dist) * mult(p), c)
			piscar(c, Color(1, 1, 1))
			if int(g["tipo"]) == DOURADA:
				onda(c, COR_OURO, 13.0, 1.0)
				som("ouro")
			else:
				onda(c, cor(p), 10.0, 0.4)
				som("gota", min(1.0 + combo[p] * 0.025, 1.6))
			if mult(p) > m_antes:
				anunciar("COMBO ×%d" % mult(p), COR_OURO, c)
				som("combo")
			return
		piscar(c, Color(1, 1, 1), 0.15)

	func pintar(cores: Array) -> void:
		for c in N:
			var p = dono(c)
			if p < 0:
				cores[c] = fundo_vazio(c)
			else:
				var k = chao(c, p, 0.05)
				if c / LADO == borda(p):
					var m = mult(p)
					var base_cor: Color = cor(p) if m == 1 else COR_OURO
					k = escala(base_cor, 0.16 + 0.05 * m + 0.05 * sin(t * (3.0 + m * 2.0) + (c % LADO) * 0.8))
				cores[c] = k
		for g in gotas:
			var p: int = g["p"]
			var k: Color = cor(p).linear_interpolate(Color(1, 1, 1), 0.15)
			match int(g["tipo"]):
				DOURADA:
					k = Color(1, 1, 1) if fmod(t, 0.12) < 0.06 else COR_OURO
				VERMELHA:
					k = escala(COR_BOMBA, 0.6 + 0.4 * sin(t * 18.0))
			var x = float(g["x"]) + 0.5
			var y = float(g["y"])
			var dir = float(g["dir"])
			ponto_suave(cores, Vector2(x, y), k, 1.0)
			ponto_suave(cores, Vector2(x, y - dir * 0.9), k, 0.28)
			ponto_suave(cores, Vector2(x, y - dir * 1.7), k, 0.1)
		desenhar_efeitos(cores)

	func extra(p: int) -> String:
		return "COMBO ×%d" % mult(p) if mult(p) > 1 else ""


# =============================================================================
#  PINTA TERRITORIO (fase 3)
# =============================================================================
class Territorio:
	extends Fase

	var dono_cor = []       # -1 apagado, senao o jogador
	var apagando = []       # > 0: piscando, vai apagar
	var pintado_em = []
	var prox_apagar = 1.2

	func _init(pt).(pt):
		for c in N:
			dono_cor.append(-1)
			apagando.append(0.0)
			pintado_em.append(-10.0)

	func celula_ocupada(c: int) -> bool:
		return dono_cor[c] < 0   # o vermelho aparece em cima do que ja esta pintado

	func tocar(c: int) -> void:
		var p = dono(c)
		if p < 0:
			return
		if tocou_vermelho(c, 100):
			# o vermelho tambem apaga uma cruz da sua pintura
			var cx = c % LADO
			var cy = c / LADO
			for d in [Vector2(0, 0), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var x: int = cx + int(d.x)
				var y: int = cy + int(d.y)
				if x >= 0 and x < LADO and y >= 0 and y < LADO and dono_cor[y * LADO + x] == p:
					dono_cor[y * LADO + x] = -1
			return
		if dono_cor[c] == p:
			if apagando[c] > 0.0:
				apagando[c] = 0.0
				piscar(c, Color(1, 1, 1), 0.7)
				som("salva")
				ganhar(p, 20, c)
			return
		dono_cor[c] = p
		apagando[c] = 0.0
		pintado_em[c] = t
		piscar(c, Color(1, 1, 1))
		onda(c, cor(p), 9.0, 0.35)
		som("pinta", 1.0 + 0.002 * (c % 20))
		ganhar(p, 50, c)

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		for c in N:
			if apagando[c] > 0.0:
				apagando[c] -= dt
				if apagando[c] <= 0.0:
					apagando[c] = 0.0
					dono_cor[c] = -1
		prox_apagar -= dt
		if prox_apagar <= 0.0:
			prox_apagar = 1.0 / lerp(1.0, 3.6, prog())
			for p in ativos():
				var acesos = []
				for c in zona[p]:
					if dono_cor[c] >= 0 and apagando[c] <= 0.0:
						acesos.append(c)
				if not acesos.empty():
					apagando[acesos[randi() % acesos.size()]] = 1.4

	func pintar(cores: Array) -> void:
		for c in N:
			var p = dono(c)
			if dono_cor[c] >= 0:
				var k: Color = cor(dono_cor[c])
				var fresco: float = clamp(1.0 - (t - pintado_em[c]) / 0.5, 0.0, 1.0)
				var brilho = 0.82 + 0.12 * sin(t * 2.4 + (c % LADO) * 0.6 + (c / LADO) * 0.4)
				k = escala(k, brilho).linear_interpolate(Color(1, 1, 1), fresco * 0.35)
				if apagando[c] > 0.0 and fmod(apagando[c], 0.28) < 0.14:
					k = escala(k, 0.2)
				cores[c] = k
			elif p >= 0:
				cores[c] = chao(c, p, 0.07)
			else:
				cores[c] = fundo_vazio(c)
		pintar_vermelhos(cores)
		desenhar_efeitos(cores)

	func extra(p: int) -> String:
		var n = 0
		for c in zona[p]:
			if dono_cor[c] == p:
				n += 1
		return "%d PINTADOS" % n
