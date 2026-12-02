extends Reference
## GRID BLAST - os jogos, os niveis e as areas dos jogadores (Godot 3.6).
##
## CATALOGO: os jogadores ESCOLHEM o jogo na mesa (6 paineis). Cada jogo tem
## 3 NIVEIS diferentes, cada um mais rapido e mais dificil que o anterior:
##   CACA-LUZES        bata nas luzes da sua cor (depois com vermelhos, depois turbo)
##   FAIXA VERMELHA    uma faixa varre a area: tire a mao (depois vai e volta, depois dupla)
##   QUADRADO GIRANDO  bloco vermelho roda pela borda e come as luzes (depois 2, depois contramao)
##   MEMORIA           veja a sequencia e repita na ordem (cada vez mais longa e rapida)
##   PINTA TERRITORIO  pinte a sua area e nao deixe apagar (depois com vermelho)
##   ARENA             um jogo diferente em cada nivel
## Antes de CADA nivel: nome e dica do nivel e depois 3, 2, 1 (na TV e na mesa).
##
## AREAS (as 4 posicoes: P1/P2 no lado de cima, P3/P4 no de baixo):
##   1 jogador   a mesa inteira
##   2 jogadores a mesa inteira dividida em duas metades: do mesmo lado da
##               mesa = metade esquerda e metade direita; em lados opostos =
##               cada um fica com a metade do seu lado
##   3 jogadores cada um no seu quadrante 6x6; o quarto fica desativado
##   4 jogadores um quadrante 6x6 para cada
##
## O main.gd le daqui: pontos, sons ([nome, tom]), eventos ({"tipo": ...}),
## nivel atual, tempo, e pede pintar(cores) com um Array de 144 Color.
## Ele tambem copia em partida.pressionados quem esta com a mao na mesa.

const LADO := 12
const N := 144
const CORES_JOG := [Color("#2F8BFF"), Color("#FF8A1F"), Color("#3BE37A"), Color("#E04BFF")]
const NOMES_JOG := ["AZUL", "LARANJA", "VERDE", "ROXO"]
const COR_CIANO := Color("#22E1FF")
const COR_OURO := Color("#FFD447")
const COR_BOMBA := Color("#FF1E3C")

const JOGOS := [
	{"id": "caca", "nome": "CAÇA-LUZES", "cor": Color("#22E1FF"), "desc": "Bata nas luzes da sua cor antes que apaguem.",
		"niveis": [
			{"nome": "AQUECIMENTO", "dica": "Bata nas luzes da sua cor. Quanto mais rápido, mais pontos!"},
			{"nome": "VERMELHO SOLTO", "dica": "Agora aparece vermelho: não bata nele!"},
			{"nome": "TURBO DOURADO", "dica": "Tudo muito rápido! A dourada vale 300."}]},
	{"id": "faixa", "nome": "FAIXA VERMELHA", "cor": Color("#FF4D5E"), "desc": "Uma faixa vermelha varre a área: tire a mão!",
		"niveis": [
			{"nome": "FAIXA LENTA", "dica": "A faixa anda devagar. Tire a mão quando ela passar!"},
			{"nome": "VAI E VOLTA", "dica": "Deitada e em pé, cada vez mais rápida."},
			{"nome": "FAIXA DUPLA", "dica": "Duas faixas ao mesmo tempo!"}]},
	{"id": "girando", "nome": "QUADRADO GIRANDO", "cor": Color("#FF8A1F"), "desc": "O bloco vermelho gira e come as suas luzes.",
		"niveis": [
			{"nome": "UM BLOCO", "dica": "O bloco roda pela borda e come as luzes. Não encoste!"},
			{"nome": "DOIS BLOCOS", "dica": "Dois blocos girando, mais rápidos."},
			{"nome": "CONTRAMÃO", "dica": "Os blocos trocam de sentido sem avisar!"}]},
	{"id": "memoria", "nome": "MEMÓRIA", "cor": Color("#8B5CFF"), "desc": "Veja a sequência de luzes e repita na ordem.",
		"niveis": [
			{"nome": "3 LUZES", "dica": "Olhe a sequência e repita na mesma ordem."},
			{"nome": "MAIS LONGA", "dica": "Sequências maiores e mais rápidas."},
			{"nome": "RELÂMPAGO", "dica": "Muito rápido, e com vermelho de pegadinha!"}]},
	{"id": "pinta", "nome": "PINTA TERRITÓRIO", "cor": Color("#3BE37A"), "desc": "Pinte a sua área e não deixe apagar.",
		"niveis": [
			{"nome": "PINCEL", "dica": "Pinte a sua área. O que pisca vai apagar: toque para salvar!"},
			{"nome": "APAGA RÁPIDO", "dica": "Apaga mais rápido, e o vermelho borra a pintura."},
			{"nome": "TEMPESTADE", "dica": "Apaga muito rápido! Segure o seu território."}]},
	{"id": "arena", "nome": "ARENA", "cor": Color("#FFD447"), "desc": "Um jogo diferente em cada nível, sempre mais difícil.",
		"niveis": [
			{"nome": "CAÇA-LUZES", "dica": "Bata nas luzes da sua cor. Vermelho tira pontos!"},
			{"nome": "FAIXA VERMELHA", "dica": "A faixa varre a área: tire a mão quando ela passar!"},
			{"nome": "FRENESI GIRANDO", "dica": "Blocos girando e luzes rápidas. Dourada vale muito!"}]},
]
const NIVEIS := 3

## Fonte 3x5 dos numeros desenhados na mesa (bit 2 = coluna da esquerda)
const DIGITOS := [[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 1, 1, 1], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7]]
const APRESENTA := 2.5   # segundos mostrando o nome e a dica do nivel
const CONTA := 3.0       # depois, 3, 2, 1
const INTERVALO := 5.5   # APRESENTA + CONTA, antes de cada nivel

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


## area (em quadrados) de cada jogador; Rect2() vazio = nao esta jogando
static func montar_zonas(ativos: Array) -> Array:
	var z = [Rect2(), Rect2(), Rect2(), Rect2()]
	var lista = ativos.duplicate()
	lista.sort()
	if lista.size() == 1:
		z[lista[0]] = Rect2(0, 0, LADO, LADO)
	elif lista.size() == 2:
		var a: int = lista[0]
		var b: int = lista[1]
		if (a < 2) == (b < 2):
			# os dois do mesmo lado: metade esquerda e metade direita
			z[a] = Rect2(0, 0, 6, LADO)
			z[b] = Rect2(6, 0, 6, LADO)
		else:
			# lados opostos: cada um com a metade do seu lado
			z[a] = Rect2(0, 0, LADO, 6)
			z[b] = Rect2(0, 6, LADO, 6)
	else:
		for p in lista:
			z[p] = Rect2((p % 2) * 6, (p / 2) * 6, 6, 6)
	return z


## mapa celula -> jogador (-1 = ninguem, quadrante desativado)
static func montar_mapa(ativos: Array) -> Array:
	var z = montar_zonas(ativos)
	var mapa = []
	for c in N:
		var d = -1
		for p in 4:
			var r: Rect2 = z[p]
			if r.size.x > 0 and r.has_point(Vector2(c % LADO, c / LADO)):
				d = p
		mapa.append(d)
	return mapa


## painel de escolha de jogo sob a celula (3 colunas x 2 linhas de paineis)
static func painel_em(c: int) -> int:
	return (c / LADO / 6) * 3 + (c % LADO) / 4


static func celulas_painel(i: int) -> Array:
	var r = []
	var x0 = (i % 3) * 4
	var y0 = (i / 3) * 6
	for y in range(y0, y0 + 6):
		for x in range(x0, x0 + 4):
			r.append(y * LADO + x)
	return r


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
#  PARTIDA: um jogo escolhido, 3 niveis, os pontos somam
# =============================================================================
class Partida:
	extends Reference

	var ativos = []
	var zonas = []
	var mapa = []
	var jogo = 0                     # indice em JOGOS
	var pontos = [0, 0, 0, 0]
	var acertos = [0, 0, 0, 0]
	var vermelhos = [0, 0, 0, 0]     # quantas vezes levou vermelho
	var fase = -1                    # nivel atual (0, 1, 2)
	var fase_atual = null
	var t_fase = 0.0
	var intervalo = 0.0              # > 0: apresentando o nivel / 3, 2, 1
	var terminou = false
	var sons = []
	var eventos = []
	var t = 0.0
	var dur_nivel = 20.0
	var fator_duracao = 1.0          # o autoteste encurta os niveis
	var pressionados = []            # 1 = mao em cima agora (vem da mesa)

	func _init(jogadores: Array, qual_jogo: int = 5, duracao: float = 20.0) -> void:
		ativos = jogadores.duplicate()
		ativos.sort()
		jogo = int(clamp(qual_jogo, 0, JOGOS.size() - 1))
		dur_nivel = duracao
		zonas = [Rect2(), Rect2(), Rect2(), Rect2()]
		var lista = ativos
		if lista.size() == 1:
			zonas[lista[0]] = Rect2(0, 0, LADO, LADO)
		elif lista.size() == 2:
			var a: int = lista[0]
			var b: int = lista[1]
			if (a < 2) == (b < 2):
				zonas[a] = Rect2(0, 0, 6, LADO)
				zonas[b] = Rect2(6, 0, 6, LADO)
			else:
				zonas[a] = Rect2(0, 0, LADO, 6)
				zonas[b] = Rect2(0, 6, LADO, 6)
		else:
			for p in lista:
				zonas[p] = Rect2((p % 2) * 6, (p / 2) * 6, 6, 6)
		for c in N:
			var d = -1
			for p in 4:
				var r: Rect2 = zonas[p]
				if r.size.x > 0 and r.has_point(Vector2(c % LADO, c / LADO)):
					d = p
			mapa.append(d)
			pressionados.append(0)
		proxima_fase()

	func id_jogo() -> String:
		return JOGOS[jogo]["id"]

	func proxima_fase() -> void:
		fase += 1
		if fase >= NIVEIS:
			terminou = true
			return
		intervalo = INTERVALO
		t_fase = 0.0
		fase_atual = _criar_nivel(id_jogo(), fase)
		fase_atual.duracao = dur_nivel * fator_duracao * (1.0 if fase < 2 else 0.9)
		eventos.append({"tipo": "fase", "fase": fase})
		if fase > 0:
			sons.append(["nivel", 1.0])

	func _criar_nivel(id: String, nv: int):
		match id:
			"caca":
				return Luzes.new(self, nv, nv >= 1, nv >= 2)
			"faixa":
				return Faixa.new(self, nv)
			"girando":
				return Girando.new(self, nv, false)
			"memoria":
				return Memoria.new(self, nv)
			"pinta":
				return Territorio.new(self, nv)
		# ARENA: um jogo diferente em cada nivel
		match nv:
			0:
				return Luzes.new(self, 1, true, false)
			1:
				return Faixa.new(self, 1)
		return Girando.new(self, 2, true)

	func nome_jogo() -> String:
		return JOGOS[jogo]["nome"]

	func nome_fase() -> String:
		return JOGOS[jogo]["niveis"][fase]["nome"] if fase >= 0 and fase < NIVEIS else ""

	func dica() -> String:
		return JOGOS[jogo]["niveis"][fase]["dica"] if fase >= 0 and fase < NIVEIS else ""

	func resta_fase() -> float:
		if fase_atual == null:
			return 0.0
		return max(0.0, fase_atual.duracao - fase_atual.t)

	func total_fases() -> int:
		return NIVEIS

	## true durante o 3, 2, 1 antes do nivel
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
				sons.append(["conta", 1.0 if ceil(intervalo) > 1 else 1.26])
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
	var nivel = 0
	var duracao = 18.0
	var t = 0.0
	var zona = [[], [], [], []]   # celulas de cada jogador
	var flash = []
	var flash_cor = []
	var ondas = []
	var vermelhos = []            # {"c", "p", "vida"}: quadrados vermelhos soltos
	var prox_vermelho = [2.0, 2.0, 2.0, 2.0]
	var acertos_seguidos = [0, 0, 0, 0]   # para a nota do som subir com a sequencia

	func _init(pt, nv: int = 0) -> void:
		partida = pt
		nivel = nv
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

	func area(p: int) -> Rect2:
		return partida.zonas[p]

	## tamanho da area comparado com um quadrante 6x6 (1 = quadrante)
	func tamanho(p: int) -> float:
		return max(1.0, zona[p].size() / 36.0)

	func cor(p: int) -> Color:
		return CORES_JOG[p]

	func prog() -> float:
		return clamp(t / duracao, 0.0, 1.0)

	func som(nome: String, tom: float = 1.0) -> void:
		partida.som(nome, tom)

	## acerto: a nota sobe pela escala pentatonica a cada acerto seguido
	func som_acerto(p: int, nome: String = "acerto") -> void:
		var escala_pent = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
		var i = int(min(acertos_seguidos[p], escala_pent.size() - 1))
		acertos_seguidos[p] += 1
		som(nome, pow(2.0, escala_pent[i] / 12.0))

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
		acertos_seguidos[p] = 0
		piscar(c, COR_BOMBA, 1.0)
		onda(c, COR_BOMBA, 14.0, 1.0)
		som("vermelho")
		anunciar("VERMELHO! -%d" % multa, COR_BOMBA, c)

	func atualizar_base(dt: float) -> void:
		t += dt
		for c in N:
			if flash[c] > 0.0:
				flash[c] = max(0.0, flash[c] - dt * 4.0)
		_atualizar_vermelhos(dt)

	# ---- vermelhos soltos ----
	func chance_vermelho() -> float:
		return 0.0   # 0 = este nivel nao tem vermelho solto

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
			prox_vermelho[p] -= dt * chance_vermelho() * sqrt(tamanho(p))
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
		var perto = 1.0 - clamp(abs(float(y - borda(p))) / 11.0, 0.0, 1.0)
		var v = base * (0.75 + 0.5 * perto) * (0.9 + 0.1 * sin(t * 2.0 - perto * 6.0))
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

	## antes do nivel: o numero do nivel e depois 3, 2, 1 na area de cada jogador
	func pintar_intervalo(cores: Array, numero: int, resta: float) -> void:
		var contando: bool = resta <= CONTA
		var f = fmod(resta, 1.0)          # 1 -> 0 dentro de cada segundo
		for c in N:
			var p = dono(c)
			if p < 0:
				cores[c] = Color(0, 0, 0)
				continue
			var r = area(p)
			var y = c / LADO
			var perto = 1.0 - clamp(abs(float(y - borda(p))) / max(1.0, r.size.y - 1.0), 0.0, 1.0)
			if contando:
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

	## numero 3x5 (2x maior na mesa inteira), lido do lado do jogador
	func _digito_na_zona(cores: Array, d: int, p: int, k: Color) -> void:
		var r = area(p)
		var s = 2 if r.size.x >= 12 and r.size.y >= 12 else 1
		var de_cima = borda(p) == 0
		var x0 = int(r.position.x + (r.size.x - 3 * s) / 2)
		var y0 = int(r.position.y) if de_cima else int(r.position.y + r.size.y - 5 * s)
		if s == 1 and r.size.y == 6:
			y0 = int(r.position.y) if de_cima else int(r.position.y) + 1
		elif r.size.y > 6 and s == 1:
			y0 = int(r.position.y) + 1 if de_cima else int(r.position.y + r.size.y - 6)
		var linhas: Array = DIGITOS[int(clamp(d, 0, 9))]
		for gy in 5:
			for gx in 3:
				if (int(linhas[gy]) >> (2 - gx)) & 1 == 0:
					continue
				for sy in s:
					for sx in s:
						var lx = (2 - gx if de_cima else gx) * s + sx
						var ly = (4 - gy if de_cima else gy) * s + sy
						var xx = x0 + lx
						var yy = y0 + ly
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

	## para o autoteste: onde um bom jogador tocaria agora (-1 = nada)
	func alvo_bom(_p: int) -> int:
		return -1


# =============================================================================
#  LUZES: bata nas luzes da sua cor (base de varios jogos)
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

	func _init(pt, nv: int, com_soltos: bool, turbo: bool).(pt, nv):
		rapido = turbo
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
		var ini = [1.9, 1.5, 1.15][int(clamp(nivel, 0, 2))]
		var fim = [1.25, 0.95, 0.7][int(clamp(nivel, 0, 2))]
		var vida: float = lerp(ini, fim, prog())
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
				acertos_seguidos[p] = 0
				continue
			restantes.append(l)
			qtd[p] += 1
		luzes = restantes
		for p in ativos():
			var maximo = int(round((2 + nivel + prog() * 2.0) * sqrt(tamanho(p))))
			prox[p] -= dt
			if prox[p] <= 0.0 and qtd[p] < maximo:
				gerar(p)
				var a = [0.55, 0.4, 0.25][int(clamp(nivel, 0, 2))]
				var b = [0.95, 0.75, 0.5][int(clamp(nivel, 0, 2))]
				prox[p] = rand_range(a, b) * lerp(1.0, 0.6, prog()) / sqrt(tamanho(p))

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
				som_acerto(p)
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

	func alvo_bom(p: int) -> int:
		for l in luzes:
			if int(l["p"]) == p:
				return int(l["c"])
		return -1


# =============================================================================
#  FAIXA VERMELHA: faixas varrem a area de ponta a ponta
# =============================================================================
class Faixa:
	extends Luzes

	## por jogador, uma lista de faixas: pos (dentro da area), dir (+1/-1),
	## eixo (0 = faixa deitada andando no comprimento; 1 = em pe andando para
	## os lados), espera (pausa fora da area), passada (contador)
	var faixas = []
	var punido = {}      # "p:faixa:passada" -> ja levou multa por mao no caminho

	func _init(pt, nv: int).(pt, nv, false, false):
		for p in 4:
			var lista = [{"pos": -0.6, "dir": 1, "eixo": 0, "espera": 0.8 + 0.3 * p, "passada": 0}]
			if nv >= 2:
				lista.append({"pos": -0.6, "dir": 1, "eixo": 1, "espera": 2.0 + 0.3 * p, "passada": 0})
			faixas.append(lista)

	func comprimento(p: int, f: Dictionary) -> float:
		var r = area(p)
		return r.size.y if int(f["eixo"]) == 0 else r.size.x

	func velocidade(p: int, f: Dictionary) -> float:
		var a = [2.0, 2.8, 3.0][int(clamp(nivel, 0, 2))]
		var b = [3.4, 4.6, 5.0][int(clamp(nivel, 0, 2))]
		return lerp(a, b, prog()) * (0.6 + 0.4 * comprimento(p, f) / 6.0)

	func indice(p: int, f: Dictionary) -> int:
		if float(f["espera"]) > 0.0:
			return -1
		var pos: float = f["pos"]
		if pos < 0.0 or pos >= comprimento(p, f):
			return -1
		return int(floor(pos))

	func cobre(p: int, f: Dictionary, c: int, idx: int) -> bool:
		if idx < 0 or dono(c) != p:
			return false
		var r = area(p)
		var lx = c % LADO - int(r.position.x)
		var ly = c / LADO - int(r.position.y)
		return (ly if int(f["eixo"]) == 0 else lx) == idx

	func obstaculo(c: int) -> bool:
		var p = dono(c)
		if p < 0:
			return false
		for f in faixas[p]:
			if cobre(p, f, c, indice(p, f)):
				return true
		return false

	func perigo(c: int) -> bool:
		var p = dono(c)
		if p < 0:
			return false
		for f in faixas[p]:
			var idx = indice(p, f)
			if idx < 0:
				continue
			if cobre(p, f, c, idx) or cobre(p, f, c, idx + int(f["dir"])):
				return true
		return false

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for c in zona[p]:
			if obstaculo(c):
				r.append(c)
		return r

	func atualizar_obstaculos(dt: float) -> void:
		for p in ativos():
			var k = 0
			for f in faixas[p]:
				_andar(p, k, f, dt)
				k += 1

	func _andar(p: int, k: int, f: Dictionary, dt: float) -> void:
		if float(f["espera"]) > 0.0:
			f["espera"] = float(f["espera"]) - dt
			if float(f["espera"]) <= 0.0:
				som("faixa", 1.0)
			return
		var compr = comprimento(p, f)
		f["pos"] = float(f["pos"]) + int(f["dir"]) * velocidade(p, f) * dt
		var pos: float = f["pos"]
		if (int(f["dir"]) > 0 and pos > compr + 0.6) or (int(f["dir"]) < 0 and pos < -0.6):
			# terminou a passada: volta pelo outro sentido; no nivel 2 troca o eixo
			f["dir"] = -int(f["dir"])
			f["passada"] = int(f["passada"]) + 1
			if nivel == 1 and int(f["passada"]) % 2 == 0:
				f["eixo"] = 1 - int(f["eixo"])
				f["pos"] = -0.6 if int(f["dir"]) > 0 else comprimento(p, f) + 0.6
			f["espera"] = lerp(0.9, 0.35, prog()) if nivel < 2 else lerp(0.6, 0.25, prog())
			return
		# mao no caminho da faixa: perde pontos (uma vez por passada)
		var idx = indice(p, f)
		var chave = "%d:%d:%d" % [p, k, int(f["passada"])]
		if idx >= 0 and not punido.has(chave):
			for c in zona[p]:
				if cobre(p, f, c, idx) and int(partida.pressionados[c]) == 1:
					punido[chave] = true
					penalizar(p, c, multa())
					combo[p] = 0
					break

	func pintar_obstaculos(cores: Array) -> void:
		for p in ativos():
			for f in faixas[p]:
				if float(f["espera"]) > 0.0:
					# aviso: a borda de onde a faixa vai sair pisca fraquinho
					if fmod(t, 0.3) < 0.15:
						var lado = 0 if int(f["dir"]) > 0 else int(comprimento(p, f)) - 1
						for c in zona[p]:
							if cobre(p, f, c, lado):
								cores[c] = somar(cores[c], escala(COR_BOMBA, 0.12))
					continue
				var pos: float = f["pos"]
				var idx = indice(p, f)
				var atras = idx - int(f["dir"])
				for c in zona[p]:
					if cobre(p, f, c, idx):
						cores[c] = escala(COR_BOMBA, 0.85 + 0.15 * sin(t * 30.0))
					elif cobre(p, f, c, atras):
						var resto = abs(pos - (idx + 0.5))
						cores[c] = somar(cores[c], escala(COR_BOMBA, 0.25 * (1.0 - resto)))


# =============================================================================
#  QUADRADO GIRANDO: blocos vermelhos 2x2 rodam pela borda e comem as luzes
# =============================================================================
class Girando:
	extends Luzes

	var caminhos = [[], [], [], []]   # cantos (x, y locais) do bloco pela borda da area
	var blocos = []        # {"p", "s" (posicao no caminho), "sentido"}
	var ultimo_toque = [-9.0, -9.0, -9.0, -9.0]
	var prox_troca = 3.0

	func _init(pt, nv: int, frenesi: bool).(pt, nv, frenesi, frenesi):
		for p in 4:
			var r = area(p)
			var w = int(r.size.x)
			var h = int(r.size.y)
			if w < 2 or h < 2:
				continue
			var cam = []
			for x in range(0, w - 1):
				cam.append(Vector2(x, 0))
			for y in range(1, h - 1):
				cam.append(Vector2(w - 2, y))
			for x in range(w - 3, -1, -1):
				cam.append(Vector2(x, h - 2))
			for y in range(h - 3, 0, -1):
				cam.append(Vector2(0, y))
			caminhos[p] = cam
			# mais blocos nas areas maiores
			var base = 1 if nv == 0 else 2
			var qtd = int(max(base, round(base * cam.size() / 16.0)))
			var s0 = float(randi() % cam.size())
			var sentido = 1 if p % 2 == 0 else -1
			for i in qtd:
				blocos.append({"p": p, "s": s0 + i * cam.size() / float(qtd), "sentido": sentido})

	func velocidade(p: int) -> float:
		var a = [2.5, 3.2, 3.6][int(clamp(nivel, 0, 2))]
		var b = [4.0, 5.2, 6.2][int(clamp(nivel, 0, 2))]
		return lerp(a, b, prog()) * (0.7 + 0.3 * caminhos[p].size() / 16.0)

	func canto(b: Dictionary) -> Vector2:
		var cam: Array = caminhos[int(b["p"])]
		if cam.empty():
			return Vector2(-9, -9)
		var i = posmod(int(floor(float(b["s"]))), cam.size())
		return cam[i]

	func cobre_bloco(b: Dictionary, c: int) -> bool:
		var p: int = b["p"]
		if dono(c) != p:
			return false
		var r = area(p)
		var k = canto(b)
		var lx = c % LADO - int(r.position.x)
		var ly = c / LADO - int(r.position.y)
		return lx >= k.x and lx <= k.x + 1 and ly >= k.y and ly <= k.y + 1

	func obstaculo(c: int) -> bool:
		for b in blocos:
			if cobre_bloco(b, c):
				return true
		return false

	func perigo(c: int) -> bool:
		if obstaculo(c):
			return true
		for b in blocos:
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
		# CONTRAMAO: no nivel 3 os blocos trocam de sentido de vez em quando
		if nivel >= 2:
			prox_troca -= dt
			if prox_troca <= 0.0:
				prox_troca = rand_range(2.0, 4.0)
				for b in blocos:
					b["sentido"] = -int(b["sentido"])
				som("faixa", 1.2)
		for b in blocos:
			var antes = canto(b)
			var p: int = b["p"]
			b["s"] = float(b["s"]) + int(b["sentido"]) * velocidade(p) * dt
			if canto(b) == antes:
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
			var atras = {"p": p, "s": float(b["s"]) - int(b["sentido"]) * 1.0}
			for c in zona[p]:
				if cobre_bloco(b, c):
					cores[c] = escala(COR_BOMBA, 0.85 + 0.15 * sin(t * 24.0))
				elif cobre_bloco(atras, c):
					cores[c] = somar(cores[c], escala(COR_BOMBA, 0.18))


# =============================================================================
#  MEMORIA: a mesa mostra uma sequencia na sua area; repita na ordem
# =============================================================================
class Memoria:
	extends Fase

	var estado = []      # por jogador: {"seq", "i", "mostrando", "t", "tam", "espera"}
	var pegadinha = []   # nivel 3: vermelho durante a sua vez

	func _init(pt, nv: int).(pt, nv):
		for p in 4:
			estado.append({"seq": [], "i": 0, "mostrando": false, "t": 0.0, "tam": [3, 4, 5][int(clamp(nv, 0, 2))],
				"espera": 0.6 + 0.2 * p, "k_som": -1})

	func passo() -> float:
		return [0.6, 0.45, 0.32][int(clamp(nivel, 0, 2))]

	func _nova(p: int) -> void:
		var e: Dictionary = estado[p]
		var seq = []
		var ultimo = -1
		for i in int(e["tam"]):
			var c = ultimo
			while c == ultimo:
				c = zona[p][randi() % zona[p].size()]
			seq.append(c)
			ultimo = c
		e["seq"] = seq
		e["i"] = 0
		e["mostrando"] = true
		e["t"] = 0.0
		e["k_som"] = -1

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		for p in ativos():
			var e: Dictionary = estado[p]
			if float(e["espera"]) > 0.0:
				e["espera"] = float(e["espera"]) - dt
				if float(e["espera"]) <= 0.0:
					_nova(p)
				continue
			if bool(e["mostrando"]):
				var k = int(float(e["t"]) / passo())
				if k >= (e["seq"] as Array).size():
					e["mostrando"] = false
					som("vez")
				elif k != int(e["k_som"]):
					e["k_som"] = k
					som("nota", pow(2.0, [0, 4, 7, 12, 16, 19, 24, 28][k % 8] / 12.0))
				e["t"] = float(e["t"]) + dt
		# pegadinha: um vermelho aparece na area de quem esta repetindo
		if nivel >= 2:
			var vivos = []
			for v in pegadinha:
				v["vida"] = float(v["vida"]) - dt
				if float(v["vida"]) > 0.0:
					vivos.append(v)
			pegadinha = vivos
			for p in ativos():
				var e: Dictionary = estado[p]
				if not bool(e["mostrando"]) and float(e["espera"]) <= 0.0 and randf() < dt * 0.5:
					var tem = false
					for v in pegadinha:
						tem = tem or int(v["p"]) == p
					if not tem:
						var livres = []
						for c in zona[p]:
							if not (e["seq"] as Array).has(c):
								livres.append(c)
						if not livres.empty():
							pegadinha.append({"c": livres[randi() % livres.size()], "p": p, "vida": 1.6})

	func tocar(c: int) -> void:
		var p = dono(c)
		if p < 0:
			return
		for v in pegadinha:
			if int(v["c"]) == c:
				pegadinha.erase(v)
				penalizar(p, c, 100)
				return
		var e: Dictionary = estado[p]
		if bool(e["mostrando"]) or float(e["espera"]) > 0.0:
			return
		var seq: Array = e["seq"]
		var i: int = e["i"]
		if i >= seq.size():
			return
		if int(seq[i]) == c:
			e["i"] = i + 1
			piscar(c, Color(1, 1, 1))
			onda(c, cor(p), 9.0, 0.4)
			ganhar(p, 60 + 20 * nivel, c)
			som("nota", pow(2.0, [0, 4, 7, 12, 16, 19, 24, 28][i % 8] / 12.0))
			if i + 1 >= seq.size():
				ganhar(p, 100 * seq.size(), c)
				anunciar("SEQUÊNCIA DE %d!" % seq.size(), cor(p), c)
				som("combo")
				e["tam"] = int(e["tam"]) + 1
				e["espera"] = 0.7
		else:
			ganhar(p, -50, c)
			acertos_seguidos[p] = 0
			for k in seq:
				piscar(int(k), COR_BOMBA, 0.6)
			som("erro")
			anunciar("ERROU A ORDEM", COR_BOMBA, c)
			e["espera"] = 0.9

	func pintar(cores: Array) -> void:
		for c in N:
			var p = dono(c)
			if p < 0:
				cores[c] = Color(0, 0, 0)
				continue
			var e: Dictionary = estado[p]
			var vez = not bool(e["mostrando"]) and float(e["espera"]) <= 0.0
			cores[c] = chao(c, p, 0.09 if vez else 0.04)
		for p in ativos():
			var e: Dictionary = estado[p]
			if bool(e["mostrando"]):
				var k = int(float(e["t"]) / passo())
				var dentro = fmod(float(e["t"]), passo()) / passo()
				var seq: Array = e["seq"]
				if k < seq.size() and dentro < 0.72:
					cores[int(seq[k])] = cor(p).linear_interpolate(Color(1, 1, 1), 0.35)
		for v in pegadinha:
			cores[int(v["c"])] = escala(COR_BOMBA, 0.6 + 0.4 * sin(t * 16.0))
		desenhar_efeitos(cores)

	func extra(p: int) -> String:
		var e: Dictionary = estado[p]
		return "SEQUÊNCIA %d" % int(e["tam"])

	func alvo_bom(p: int) -> int:
		var e: Dictionary = estado[p]
		if bool(e["mostrando"]) or float(e["espera"]) > 0.0:
			return -1
		var seq: Array = e["seq"]
		var i: int = e["i"]
		return int(seq[i]) if i < seq.size() else -1


# =============================================================================
#  PINTA TERRITORIO: pinte a sua area e nao deixe apagar
# =============================================================================
class Territorio:
	extends Fase

	var dono_cor = []       # -1 apagado, senao o jogador
	var apagando = []       # > 0: piscando, vai apagar
	var pintado_em = []
	var prox_apagar = 1.2

	func _init(pt, nv: int).(pt, nv):
		for c in N:
			dono_cor.append(-1)
			apagando.append(0.0)
			pintado_em.append(-10.0)

	func chance_vermelho() -> float:
		return 0.0 if nivel == 0 else (1.0 if nivel == 1 else 1.4)

	func celula_ocupada(c: int) -> bool:
		return dono_cor[c] < 0   # o vermelho aparece em cima do que ja esta pintado

	func tocar(c: int) -> void:
		var p = dono(c)
		if p < 0:
			return
		if tocou_vermelho(c, 100):
			# o vermelho tambem borra uma cruz da sua pintura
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
				ganhar(p, 40, c)
			return
		dono_cor[c] = p
		apagando[c] = 0.0
		pintado_em[c] = t
		piscar(c, Color(1, 1, 1))
		onda(c, cor(p), 9.0, 0.35)
		som_acerto(p, "pinta")
		ganhar(p, 80, c)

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
			var ritmo = [1.0, 1.6, 2.3][int(clamp(nivel, 0, 2))]
			prox_apagar = 1.0 / (lerp(1.0, 3.0, prog()) * ritmo)
			for p in ativos():
				var acesos = []
				for c in zona[p]:
					if dono_cor[c] >= 0 and apagando[c] <= 0.0:
						acesos.append(c)
				var vezes = int(max(1, round(sqrt(tamanho(p)))))
				for k in vezes:
					if acesos.empty():
						break
					var i = randi() % acesos.size()
					apagando[acesos[i]] = [1.6, 1.3, 1.0][int(clamp(nivel, 0, 2))]
					acesos.remove(i)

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
				cores[c] = Color(0, 0, 0)
		pintar_vermelhos(cores)
		desenhar_efeitos(cores)

	func extra(p: int) -> String:
		var n = 0
		for c in zona[p]:
			if dono_cor[c] == p:
				n += 1
		return "%d PINTADOS" % n

	func alvo_bom(p: int) -> int:
		var alvos = []
		for c in zona[p]:
			if (dono_cor[c] != p or apagando[c] > 0.0) and not tem_vermelho(c):
				alvos.append(c)
		return alvos[randi() % alvos.size()] if not alvos.empty() else -1
