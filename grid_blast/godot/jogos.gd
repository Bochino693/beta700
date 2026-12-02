extends Reference
## GRID BLAST - os jogos, os niveis e as areas dos jogadores (Godot 3.6).
##
## CATALOGO: 12 jogos com nomes que todo mundo conhece. Os jogadores ESCOLHEM
## o jogo na mesa (12 paineis 4x3). Cada jogo tem 3 NIVEIS, cada um mais rapido
## e mais dificil. Regra de ouro das cores: cada luz acende na COR DO SEU
## JOGADOR; so o VERMELHO e diferente: ele e sempre o "contra".
##   BATATINHA FRITA 1,2,3  (Round 6) pegue as suas luzes enquanto a musica toca;
##                          quando ela para, tudo vira vermelho: nao toque em nada!
##   PEGA-PEGA DAS CORES    mesa toda livre: cada um pega a SUA cor; se voce pegar
##                          a cor do outro, o ponto vai para ele
##   O CHAO E LAVA          a lava vermelha sobe e desce; pegue as pedras da sua cor
##   GENIUS                 repita a sequencia de luzes (rapido vale mais)
##   REDEMOINHO             bracos vermelhos giram saindo do meio da sua area
##   FUJA DO LASER          uma faixa vermelha varre a area; tire a mao
##   COBRINHA               uma cobra vermelha anda pela area e come as suas luzes
##   CHUVA DE METEOROS      estrelas da sua cor caem; pegue antes da borda e
##                          desvie dos meteoros vermelhos
##   TOUPEIRA               bata na toupeira da sua cor antes que ela se esconda
##   DANCA DAS CADEIRAS     a musica para e aparece a sua cadeira: quem senta
##                          primeiro ganha mais (reflexo medido em milesimos)
##   BATATA QUENTE          a sua batata pula pela area; bata antes que exploda
##   SURPRESA               3 jogos sorteados, um em cada nivel
## Antes de CADA nivel: nome e dica do nivel e depois 3, 2, 1 (na TV e na mesa).
## Ultimos 10 s da partida: RETA FINAL, pontos em dobro.
##
## AREAS (as 4 posicoes: P1/P2 no lado de cima, P3/P4 no de baixo):
##   1 jogador   a mesa inteira
##   2 jogadores a mesa toda dividida em duas metades: do mesmo lado da mesa =
##               metade esquerda e metade direita; em lados opostos = cada um
##               fica com a metade do seu lado
##   3 jogadores cada um no seu quadrante 6x6; o quarto fica desativado
##   4 jogadores um quadrante 6x6 para cada
##   (o PEGA-PEGA usa a mesa inteira para todos ao mesmo tempo)

const LADO := 12
const N := 144
const CORES_JOG := [Color("#2F8BFF"), Color("#FF8A1F"), Color("#3BE37A"), Color("#E04BFF")]
const NOMES_JOG := ["AZUL", "LARANJA", "VERDE", "ROXO"]
const COR_CIANO := Color("#22E1FF")
const COR_OURO := Color("#FFD447")
const COR_BOMBA := Color("#FF1E3C")

## regras: [o que bater, o que evitar, como ganhar mais]
const JOGOS := [
	{"id": "batatinha", "nome": "BATATINHA FRITA 1, 2, 3", "curto": "BATATINHA FRITA", "cor": Color("#2EE6A8"),
		"conhece": "A brincadeira de criança que virou febre no ROUND 6",
		"chamada": "Mexeu quando a música parou? Perdeu!",
		"regras": ["Enquanto a música toca, bata nas luzes da SUA cor",
			"Quando a música para, TUDO fica vermelho: não toque em nada!",
			"Quanto mais rápido você pega a luz, mais pontos"],
		"estrelas": 2, "niveis": [
			{"nome": "MÚSICA LENTA", "dica": "Pegue as suas luzes e congele quando a música parar!"},
			{"nome": "MÚSICA RÁPIDA", "dica": "A música acelera e para sem avisar."},
			{"nome": "BONECA BRAVA", "dica": "Música bem rápida e a boneca vigia por mais tempo!"}]},
	{"id": "pegapega", "nome": "PEGA-PEGA DAS CORES", "curto": "PEGA-PEGA", "cor": Color("#FFD447"),
		"conhece": "Todos contra todos na mesa inteira",
		"chamada": "Pegou a cor do outro? O ponto é dele!",
		"regras": ["A mesa toda é de todos: pegue as luzes da SUA cor",
			"Se você tocar na cor de outro jogador, o ponto vai para ele",
			"No último nível as luzes fogem de lugar!"],
		"estrelas": 2, "niveis": [
			{"nome": "AQUECIMENTO", "dica": "Pegue só a sua cor. A cor do outro dá ponto para ele!"},
			{"nome": "COM VERMELHO", "dica": "Aparece vermelho no meio: fuja dele!"},
			{"nome": "LUZES FUJONAS", "dica": "As luzes pulam de lugar. Seja rápido!"}]},
	{"id": "lava", "nome": "O CHÃO É LAVA", "curto": "CHÃO É LAVA", "cor": Color("#FF8A1F"),
		"conhece": "A brincadeira que todo mundo já fez no sofá",
		"chamada": "A lava sobe... e você?",
		"regras": ["Pegue as pedras da SUA cor antes que a lava chegue",
			"A lava vermelha sobe e desce: não encoste nela",
			"Mão na lava quando ela sobe também tira pontos"],
		"estrelas": 2, "niveis": [
			{"nome": "LAVA MORNA", "dica": "A lava sobe devagar pelas bordas."},
			{"nome": "LAVA QUENTE", "dica": "A lava sobe mais alto e mais rápido."},
			{"nome": "VULCÃO", "dica": "Quase tudo vira lava! Ache as pedras que sobram."}]},
	{"id": "genius", "nome": "GENIUS", "curto": "GENIUS", "cor": Color("#8B5CFF"),
		"conhece": "O clássico jogo da memória das luzes",
		"chamada": "Quanto da sequência você aguenta lembrar?",
		"regras": ["Olhe a sequência de luzes na sua área",
			"Repita na MESMA ordem, o mais rápido que puder",
			"Errou? A sequência diminui e você tenta de novo"],
		"estrelas": 3, "niveis": [
			{"nome": "3 LUZES", "dica": "Olhe a sequência e repita na mesma ordem."},
			{"nome": "MAIS LONGA", "dica": "Sequências maiores e mais rápidas."},
			{"nome": "RELÂMPAGO", "dica": "Muito rápido, e com vermelho de pegadinha!"}]},
	{"id": "redemoinho", "nome": "REDEMOINHO", "curto": "REDEMOINHO", "cor": Color("#22E1FF"),
		"conhece": "Os braços vermelhos giram saindo do meio",
		"chamada": "Entra no giro sem se queimar!",
		"regras": ["Bata nas luzes da SUA cor",
			"Braços vermelhos giram a partir do meio e apagam as luzes",
			"Mão no caminho do giro tira pontos"],
		"estrelas": 2, "niveis": [
			{"nome": "UM BRAÇO", "dica": "Um braço vermelho gira devagar."},
			{"nome": "DOIS BRAÇOS", "dica": "Dois braços, girando mais rápido."},
			{"nome": "FURACÃO", "dica": "Três braços que trocam de sentido!"}]},
	{"id": "laser", "nome": "FUJA DO LASER", "curto": "FUJA DO LASER", "cor": Color("#E04BFF"),
		"conhece": "Igual filme de espião: passe pelos lasers",
		"chamada": "O laser está vindo... tira a mão!",
		"regras": ["Bata nas luzes da SUA cor",
			"Uma faixa de laser vermelho varre a área: tire a mão",
			"O laser apaga as luzes por onde passa"],
		"estrelas": 2, "niveis": [
			{"nome": "LASER LENTO", "dica": "O laser anda devagar. Tire a mão quando ele passar!"},
			{"nome": "VAI E VOLTA", "dica": "Deitado e em pé, cada vez mais rápido."},
			{"nome": "LASER DUPLO", "dica": "Dois lasers ao mesmo tempo!"}]},
	{"id": "cobrinha", "nome": "COBRINHA", "curto": "COBRINHA", "cor": Color("#7CFF4F"),
		"conhece": "O jogo do celular antigo, agora contra você",
		"chamada": "A cobra está com fome das suas luzes!",
		"regras": ["Bata nas luzes da SUA cor antes da cobra",
			"A cobra vermelha anda pela área e come as luzes",
			"Encostar na cobra tira pontos"],
		"estrelas": 2, "niveis": [
			{"nome": "FILHOTE", "dica": "Uma cobrinha pequena e devagar."},
			{"nome": "SUCURI", "dica": "Uma cobra comprida e mais rápida."},
			{"nome": "NINHO", "dica": "Duas cobras soltas na área!"}]},
	{"id": "meteoros", "nome": "CHUVA DE METEOROS", "curto": "METEOROS", "cor": Color("#2F8BFF"),
		"conhece": "Estrelas cadentes caindo na sua direção",
		"chamada": "Pegue as estrelas, desvie dos meteoros!",
		"regras": ["Estrelas da SUA cor caem até a sua borda: pegue antes",
			"Meteoros vermelhos caem junto: não toque neles",
			"Pegar a estrela perto da borda vale mais"],
		"estrelas": 1, "niveis": [
			{"nome": "GAROA", "dica": "Pegue as estrelas antes que cheguem na sua borda."},
			{"nome": "TEMPESTADE", "dica": "Mais rápidas e mais meteoros."},
			{"nome": "CHUVA DE FOGO", "dica": "Muitos meteoros! Só pegue a sua cor."}]},
	{"id": "toupeira", "nome": "TOUPEIRA", "curto": "TOUPEIRA", "cor": Color("#C98BFF"),
		"conhece": "O clássico do parque: acerte a toupeira!",
		"chamada": "Ela aparece e some... seja mais rápido!",
		"regras": ["Bata na toupeira da SUA cor antes que ela se esconda",
			"A toupeira que pisca rápido vale 300 pontos",
			"A toupeira vermelha é armadilha: não bata!"],
		"estrelas": 1, "niveis": [
			{"nome": "AQUECIMENTO", "dica": "Bata nas toupeiras da sua cor. Quanto mais rápido, mais pontos!"},
			{"nome": "TOUPEIRA VERMELHA", "dica": "Agora tem toupeira vermelha: não bata nela!"},
			{"nome": "TURBO", "dica": "Toupeiras rápidas e muitas armadilhas!"}]},
	{"id": "cadeiras", "nome": "DANÇA DAS CADEIRAS", "curto": "CADEIRAS", "cor": Color("#FF7AD9"),
		"conhece": "A brincadeira de festa: a música para, todo mundo senta",
		"chamada": "A música parou: quem senta primeiro?",
		"regras": ["Enquanto a música toca, NÃO toque na mesa",
			"Quando ela para, a sua cadeira acende: bata nela rapidinho",
			"Quanto mais rápido, mais pontos (conta em milésimos!)"],
		"estrelas": 1, "niveis": [
			{"nome": "FESTA", "dica": "Espere a música parar e bata na sua cadeira!"},
			{"nome": "MÚSICA MALUCA", "dica": "A música para quando você menos espera."},
			{"nome": "CADEIRA FALSA", "dica": "Cuidado: aparecem cadeiras vermelhas falsas!"}]},
	{"id": "batata", "nome": "BATATA QUENTE", "curto": "BATATA QUENTE", "cor": Color("#FFB347"),
		"conhece": "Passa a batata antes que ela queime!",
		"chamada": "Bata na batata antes que ela exploda!",
		"regras": ["A sua batata (na SUA cor) pula pela área",
			"Bata nela antes que o tempo acabe: ela pula de novo",
			"Se demorar, ela EXPLODE em vermelho e tira pontos"],
		"estrelas": 2, "niveis": [
			{"nome": "MORNA", "dica": "Bata na sua batata antes que ela exploda!"},
			{"nome": "PELANDO", "dica": "Duas batatas, e o pavio fica mais curto."},
			{"nome": "FERVENDO", "dica": "Batatas rápidas e vermelho solto pela área!"}]},
	{"id": "surpresa", "nome": "SURPRESA", "curto": "SURPRESA", "cor": Color("#F4F7FF"),
		"conhece": "Não sabe escolher? Deixa com a mesa!",
		"chamada": "3 jogos sorteados, um em cada nível",
		"regras": ["Cada nível é um jogo diferente, sorteado na hora",
			"Bata sempre na SUA cor e fuja do vermelho",
			"Cada nível mais rápido que o anterior"],
		"estrelas": 3, "niveis": [
			{"nome": "?", "dica": ""}, {"nome": "?", "dica": ""}, {"nome": "?", "dica": ""}]},
]
const NIVEIS := 3

## Fonte 3x5 dos numeros desenhados na mesa (bit 2 = coluna da esquerda)
const DIGITOS := [[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 1, 1, 1], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7]]
const COMO_JOGAR := 4.5  # antes do nivel 1: o cartao "como jogar"
const APRESENTA := 2.5   # segundos mostrando o nome e a dica do nivel
const CONTA := 3.0       # depois, 3, 2, 1
const INTERVALO := 5.5   # APRESENTA + CONTA, antes de cada nivel
const RETA_FINAL := 10.0 # ultimos segundos da partida: pontos em dobro

## ponto de entrada de cada jogador na mesa (canto de cima-esquerdo do bloco 2x2)
const PONTOS_ENTRADA := [Vector2(2, 0), Vector2(8, 0), Vector2(2, 10), Vector2(8, 10)]


static func escala(c: Color, v: float) -> Color:
	return Color(c.r * v, c.g * v, c.b * v)


static func somar(a: Color, b: Color) -> Color:
	return Color(min(a.r + b.r, 1.0), min(a.g + b.g, 1.0), min(a.b + b.b, 1.0))


static func indice_jogo(id: String) -> int:
	for i in JOGOS.size():
		if JOGOS[i]["id"] == id:
			return i
	return 0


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
			z[a] = Rect2(0, 0, 6, LADO)
			z[b] = Rect2(6, 0, 6, LADO)
		else:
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


## painel de escolha de jogo sob a celula (3 colunas x 4 linhas de 4 x 3)
static func painel_em(c: int) -> int:
	return (c / LADO / 3) * 3 + (c % LADO) / 4


static func celulas_painel(i: int) -> Array:
	var r = []
	var x0 = (i % 3) * 4
	var y0 = (i / 3) * 3
	for y in range(y0, y0 + 3):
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


static func _h(i: float) -> float:
	return fposmod(sin(i * 12.9898) * 43758.5453, 1.0)


## DEMONSTRACAO animada de cada jogo numa grade w x h (cor de cada quadrado).
## Usada nos paineis da mesa (4x4) e nos cartoes "como jogar" da TV (6x6).
## k = cor do jogador da demonstracao.
static func demo(id: String, x: int, y: int, w: int, h: int, t: float, k: Color) -> Color:
	var cx = (w - 1) * 0.5
	var cy = (h - 1) * 0.5
	var vazio = Color(0.03, 0.035, 0.06)
	match id:
		"batatinha":
			var ciclo = fmod(t, 4.5)
			if ciclo > 3.0:
				return escala(COR_BOMBA, 0.55 + 0.45 * float(int(t * 8.0) % 2))
			var s = int(t * 2.5)
			if _h(s * 7 + x * 3 + y * 11) > 0.82:
				return k
			return vazio
		"pegapega":
			var s = int(t * 2.0)
			var r = _h(s * 13 + x * 5 + y * 17)
			if r > 0.72:
				return CORES_JOG[int(_h(s + x * 2 + y * 9) * 4.0) % 4]
			return vazio
		"lava":
			var d = min(min(x, w - 1 - x), min(y, h - 1 - y)) / max(1.0, min(cx, cy))
			var nivel = 0.15 + 0.6 * (0.5 - 0.5 * cos(t * 1.3))
			if d < nivel:
				return escala(COR_BOMBA, 0.5 + 0.3 * sin(t * 7.0 + x * 1.7 + y))
			if x == int(cx) and y == int(cy):
				return k
			return vazio
		"genius":
			var seq = [Vector2(0, 0), Vector2(w - 1, h - 1), Vector2(w - 1, 0), Vector2(0, h - 1), Vector2(int(cx), int(cy))]
			var i = int(t * 2.2) % (seq.size() + 2)
			if i < seq.size() and seq[i] == Vector2(x, y):
				return k.linear_interpolate(Color(1, 1, 1), 0.3)
			return vazio
		"redemoinho":
			var dx = x - cx
			var dy = y - cy
			var r = Vector2(dx, dy).length()
			if r < 0.75:
				return COR_BOMBA
			var fase = fposmod(atan2(dy, dx) - t * 2.2 + r * 0.5, TAU)
			if min(fase, TAU - fase) * r < 0.6:
				return COR_BOMBA
			if _h(int(t) * 3 + x * 7 + y * 13) > 0.9:
				return k
			return vazio
		"laser":
			var p = int(fmod(t * 3.0, h + 2.0)) - 1
			if y == p:
				return COR_BOMBA
			if _h(int(t * 1.5) * 5 + x * 7 + y * 3) > 0.85:
				return k
			return vazio
		"cobrinha":
			var per = 2 * (w - 1) + 2 * (h - 1)
			var cab = int(t * 5.0)
			for i in 4:
				var s = posmod(cab - i, per)
				var q = Vector2()
				if s < w - 1:
					q = Vector2(s, 0)
				elif s < w - 1 + h - 1:
					q = Vector2(w - 1, s - (w - 1))
				elif s < 2 * (w - 1) + h - 1:
					q = Vector2(w - 1 - (s - (w - 1 + h - 1)), h - 1)
				else:
					q = Vector2(0, h - 1 - (s - (2 * (w - 1) + h - 1)))
				if q == Vector2(x, y):
					return escala(COR_BOMBA, 1.0 - i * 0.18)
			if x == int(cx) and y == int(cy):
				return k
			return vazio
		"meteoros":
			for i in 3:
				var col = int(_h(i * 31 + int(t * 0.5 + i * 0.3)) * w)
				var pos = fmod(t * 4.0 + i * 2.7, h + 3.0) - 1.0
				if x == col:
					var dist = pos - y
					if dist >= 0.0 and dist < 2.5:
						var kk = COR_BOMBA if i == 2 else k
						return escala(kk, 1.0 - dist / 2.5)
			return vazio
		"toupeira":
			var s = int(t * 1.6)
			var a = int(_h(s * 3) * w * h)
			var b = int(_h(s * 7 + 1) * w * h)
			if y * w + x == a:
				return k if fmod(t * 1.6, 1.0) < 0.75 else escala(k, 0.3)
			if y * w + x == b and s % 3 == 0:
				return COR_BOMBA
			return vazio
		"cadeiras":
			var ciclo = fmod(t, 3.6)
			if ciclo < 2.4:
				var onda = sin(x * 1.3 + y * 0.7 - t * 6.0)
				return escala(k, 0.12 + 0.18 * max(0.0, onda))
			var s = int(t / 3.6)
			if y * w + x == int(_h(s * 5) * w * h):
				return k.linear_interpolate(Color(1, 1, 1), 0.25 if ciclo < 2.6 else 0.0)
			return vazio
		"batata":
			var s = int(t / 1.2)
			var pos = int(_h(s * 11) * w * h)
			var pavio = fmod(t, 1.2) / 1.2
			if y * w + x == pos:
				if pavio > 0.8:
					return COR_BOMBA if int(t * 12.0) % 2 == 0 else k
				return k
			return vazio
		"surpresa":
			var outros = ["batatinha", "lava", "redemoinho", "meteoros", "cobrinha", "laser", "batata", "cadeiras"]
			var qual = outros[int(t / 1.6) % outros.size()]
			var c = demo(qual, x, y, w, h, t, k)
			if fmod(t, 1.6) < 0.25:
				return Color(1, 1, 1) if _h(x * 5 + y * 3 + int(t * 20.0)) > 0.6 else vazio
			return c
	return vazio


# =============================================================================
#  PARTIDA: um jogo escolhido, 3 niveis, os pontos somam
# =============================================================================
class Partida:
	extends Reference

	var ativos = []
	var zonas = []
	var mapa = []
	var jogo = 0                     # indice em JOGOS
	var sequencia = []               # id do jogo de cada nivel (SURPRESA sorteia)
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
	var reta_final = false
	var _lider = -1

	func _init(jogadores: Array, qual_jogo: int = 0, duracao: float = 20.0) -> void:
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
		var id: String = JOGOS[jogo]["id"]
		if id == "surpresa":
			var outros = []
			for j in JOGOS:
				if j["id"] != "surpresa":
					outros.append(j["id"])
			outros.shuffle()
			sequencia = [outros[0], outros[1], outros[2]]
		else:
			sequencia = [id, id, id]
		proxima_fase()
		intervalo += COMO_JOGAR   # antes do primeiro nivel: o cartao "como jogar"

	func _indice_jogo(id: String) -> int:
		for i in JOGOS.size():
			if JOGOS[i]["id"] == id:
				return i
		return 0

	func id_jogo() -> String:
		return JOGOS[jogo]["id"]

	## o jogo deste nivel (na SURPRESA muda a cada nivel)
	func id_nivel() -> String:
		return sequencia[int(clamp(fase, 0, NIVEIS - 1))]

	func proxima_fase() -> void:
		fase += 1
		if fase >= NIVEIS:
			terminou = true
			return
		intervalo = INTERVALO
		t_fase = 0.0
		fase_atual = _criar_nivel(id_nivel(), fase)
		fase_atual.duracao = dur_nivel * fator_duracao * (1.0 if fase < 2 else 1.1)
		eventos.append({"tipo": "fase", "fase": fase})
		if fase > 0:
			sons.append(["nivel", 1.0])

	func _criar_nivel(id: String, nv: int):
		match id:
			"batatinha":
				return Batatinha.new(self, nv)
			"pegapega":
				return PegaPega.new(self, nv)
			"lava":
				return Lava.new(self, nv)
			"genius":
				return Genius.new(self, nv)
			"redemoinho":
				return Redemoinho.new(self, nv)
			"laser":
				return Faixa.new(self, nv)
			"cobrinha":
				return Cobrinha.new(self, nv)
			"meteoros":
				return Meteoros.new(self, nv)
			"cadeiras":
				return Cadeiras.new(self, nv)
			"batata":
				return Batata.new(self, nv)
		return Luzes.new(self, nv, nv >= 1, nv >= 2)   # TOUPEIRA

	func nome_jogo() -> String:
		return JOGOS[jogo]["nome"]

	func nome_fase() -> String:
		if fase < 0 or fase >= NIVEIS:
			return ""
		var j: Dictionary = JOGOS[_indice_jogo(id_nivel())]
		if id_jogo() == "surpresa":
			return j["curto"]
		return j["niveis"][fase]["nome"]

	func dica() -> String:
		if fase < 0 or fase >= NIVEIS:
			return ""
		return JOGOS[_indice_jogo(id_nivel())]["niveis"][fase]["dica"]

	func resta_fase() -> float:
		if fase_atual == null:
			return 0.0
		return max(0.0, fase_atual.duracao - fase_atual.t)

	func total_fases() -> int:
		return NIVEIS

	## true durante o 3, 2, 1 antes do nivel
	func em_contagem() -> bool:
		return intervalo > 0.0 and intervalo <= CONTA

	## true durante o cartao "como jogar" (antes do nivel 1)
	func em_como_jogar() -> bool:
		return fase == 0 and intervalo > INTERVALO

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
		if fase == NIVEIS - 1 and not reta_final and resta_fase() <= RETA_FINAL:
			reta_final = true
			eventos.append({"tipo": "reta_final"})
			sons.append(["nivel", 1.2])
		# quem passou na frente?
		var l = lider()
		if ativos.size() > 1 and l >= 0 and pontos[l] > 0 and l != _lider:
			var antes_lider = _lider
			_lider = l
			if antes_lider >= 0:
				eventos.append({"tipo": "lider", "p": l})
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
			fase_atual.pintar_intervalo(cores, fase + 1, min(intervalo, INTERVALO))
		else:
			fase_atual.pintar(cores)

	func ganhar(p: int, v: int, c: int) -> void:
		if v > 0 and reta_final:
			v *= 2   # RETA FINAL: pontos em dobro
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

	## o melhor (empate: mais acertos, depois menos vermelhos)
	func lider() -> int:
		var melhor = -1
		for p in ativos:
			if melhor < 0 or melhor_que(p, melhor):
				melhor = p
		return melhor

	func melhor_que(a: int, b: int) -> bool:
		if pontos[a] != pontos[b]:
			return pontos[a] > pontos[b]
		if acertos[a] != acertos[b]:
			return acertos[a] > acertos[b]
		return vermelhos[a] < vermelhos[b]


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
	## a cor do jogador mais clara (brilho de acerto: continua sendo a cor dele)
	func claro(p: int) -> Color:
		return cor(p).linear_interpolate(Color(1, 1, 1), 0.45) if p >= 0 else Color(0.4, 0.45, 0.6)

	func penalizar(p: int, c: int, multa: int, texto: String = "") -> void:
		ganhar(p, -multa, c)
		partida.vermelhos[p] += 1
		acertos_seguidos[p] = 0
		piscar(c, COR_BOMBA, 1.0)
		onda(c, COR_BOMBA, 14.0, 1.0)
		som("vermelho")
		anunciar((texto if texto != "" else "VERMELHO!") + " -%d" % multa, COR_BOMBA, c)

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
				_digito_na_zona(cores, d, p, claro(p) if f > 0.25 else cor(p))
			else:
				_digito_na_zona(cores, numero, p, claro(p) if fmod(resta, 0.5) < 0.38 else cor(p))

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
	const OURO := 1        # a "rapida": pisca na cor do jogador e vale 300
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
			piscar(c, claro(p))
			if int(l["tipo"]) == OURO:
				onda(c, claro(p), 13.0, 1.0)
				som("ouro")
			else:
				onda(c, cor(p), 10.0, 0.45)
				som_acerto(p)
			if mult(p) > m_antes:
				anunciar("COMBO ×%d" % mult(p), COR_OURO, c)
				som("combo")
			return
		piscar(c, claro(p), 0.15)

	func pintar(cores: Array) -> void:
		fundo(cores)
		for l in luzes:
			var c: int = l["c"]
			var p: int = l["p"]
			var k: Color = cor(p)
			if int(l["tipo"]) == OURO:
				k = claro(p) if fmod(t, 0.14) < 0.07 else escala(cor(p), 0.55)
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
#  FUJA DO LASER: faixas de laser vermelho varrem a area de ponta a ponta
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
#  GENIUS: a mesa mostra uma sequencia na sua area; repita na ordem
#  (cada toque certo vale mais quanto mais rapido; errou, a sequencia diminui)
# =============================================================================
class Genius:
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
					e["t_toque"] = t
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
			piscar(c, claro(p))
			onda(c, cor(p), 9.0, 0.4)
			var demora = t - float(e.get("t_toque", t - 1.0))
			e["t_toque"] = t
			ganhar(p, 40 + 20 * nivel + int(80.0 * clamp(1.0 - demora / 1.5, 0.0, 1.0)), c)
			som("nota", pow(2.0, [0, 4, 7, 12, 16, 19, 24, 28][i % 8] / 12.0))
			if i + 1 >= seq.size():
				ganhar(p, 100 * seq.size(), c)
				anunciar("SEQUÊNCIA DE %d!" % seq.size(), cor(p), c)
				som("combo")
				e["tam"] = int(e["tam"]) + 1
				e["espera"] = 0.7
				if int(e["tam"]) % 3 == 0:
					anunciar("GENIAL!", cor(p), c)
		else:
			ganhar(p, -50, c)
			acertos_seguidos[p] = 0
			for k in seq:
				piscar(int(k), COR_BOMBA, 0.6)
			som("erro")
			anunciar("ERROU A ORDEM", COR_BOMBA, c)
			e["espera"] = 0.9
			e["tam"] = int(max([3, 4, 5][int(clamp(nivel, 0, 2))], int(e["tam"]) - 1))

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
					cores[int(seq[k])] = claro(p)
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
#  BATATINHA FRITA 1, 2, 3: enquanto a musica toca, pegue as suas luzes;
#  quando ela para (PAROU!), tudo fica vermelho e quem tocar perde pontos
# =============================================================================
class Batatinha:
	extends Luzes

	var anda = true
	var t_etapa = 0.0
	var dur_etapa = 3.0
	var rodada = 0
	var ultimo_erro = [-9.0, -9.0, -9.0, -9.0]

	func _init(pt, nv: int).(pt, nv, false, false):
		_comecar_anda()

	func _comecar_anda() -> void:
		anda = true
		t_etapa = 0.0
		rodada += 1
		var a = [3.2, 2.4, 1.8][int(clamp(nivel, 0, 2))]
		var b = [5.5, 4.4, 3.6][int(clamp(nivel, 0, 2))]
		dur_etapa = rand_range(a, b)
		vermelhos = []
		# a musica "batatinha frita 1, 2, 3" dura 2,4 s: acelera para caber
		som("batatinha", clamp(2.4 / dur_etapa, 0.75, 1.6))

	func _comecar_parou() -> void:
		anda = false
		t_etapa = 0.0
		var a = [1.8, 1.8, 2.2][int(clamp(nivel, 0, 2))]
		var b = [2.2, 2.6, 3.2][int(clamp(nivel, 0, 2))]
		dur_etapa = rand_range(a, b)
		# as luzes que sobraram viram armadilhas vermelhas
		for l in luzes:
			vermelhos.append({"c": l["c"], "p": l["p"], "vida": dur_etapa})
		luzes = []
		som("parar:batatinha")
		som("parou")
		anunciar("PAROU!", COR_BOMBA, -1)

	func parado() -> bool:
		return not anda

	## quanto da etapa ja passou (0 a 1), para a TV mostrar a musica
	func fracao() -> float:
		return clamp(t_etapa / dur_etapa, 0.0, 1.0)

	func atualizar(dt: float) -> void:
		t_etapa += dt
		if anda:
			.atualizar(dt)
			if t_etapa >= dur_etapa:
				_comecar_parou()
		else:
			atualizar_base(dt)
			if t_etapa >= dur_etapa:
				_comecar_anda()

	func tocar(c: int) -> void:
		if anda:
			.tocar(c)
			return
		var p = dono(c)
		if p < 0 or t - ultimo_erro[p] < 0.4:
			return
		ultimo_erro[p] = t
		combo[p] = 0
		penalizar(p, c, 150, "SE MEXEU!")

	func pintar(cores: Array) -> void:
		if anda:
			.pintar(cores)
			return
		# PAROU: a area inteira de cada jogador fica vermelha pulsando
		var pulso = 0.12 + 0.08 * sin(t * 10.0)
		for c in N:
			cores[c] = Color(0, 0, 0) if dono(c) < 0 else escala(COR_BOMBA, pulso)
		for v in vermelhos:
			cores[int(v["c"])] = escala(COR_BOMBA, 0.85 + 0.15 * sin(t * 18.0))
		desenhar_efeitos(cores)

	func celulas_obstaculo(p: int) -> Array:
		return [] if anda else zona[p].duplicate()

	func alvo_bom(p: int) -> int:
		return .alvo_bom(p) if anda else -1

	func extra(p: int) -> String:
		return "RODADA %d" % rodada


# =============================================================================
#  PEGA-PEGA DAS CORES: a mesa inteira e de todos; cada luz tem a cor de um
#  jogador e o ponto vai sempre para o dono da cor
# =============================================================================
class PegaPega:
	extends Fase

	var luzes = []        # {"c", "p", "vida", "total", "t_pulo"}
	var prox = [0.3, 0.6, 0.9, 1.2]
	var livres_todas = []

	func _init(pt, nv: int).(pt, nv):
		for c in N:
			livres_todas.append(c)

	func chance_vermelho() -> float:
		return 0.0 if nivel == 0 else (0.9 if nivel == 1 else 1.3)

	func celula_ocupada(c: int) -> bool:
		for l in luzes:
			if int(l["c"]) == c:
				return true
		return tem_vermelho(c)

	func _livre() -> int:
		var op = []
		for c in livres_todas:
			if not celula_ocupada(c):
				op.append(c)
		return op[randi() % op.size()] if not op.empty() else -1

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		var vivas = []
		var qtd = [0, 0, 0, 0]
		for l in luzes:
			l["vida"] = float(l["vida"]) - dt
			if float(l["vida"]) <= 0.0:
				acertos_seguidos[int(l["p"])] = 0
				continue
			# nivel 3: as luzes fogem para um vizinho
			if nivel >= 2:
				l["t_pulo"] = float(l["t_pulo"]) - dt
				if float(l["t_pulo"]) <= 0.0:
					l["t_pulo"] = rand_range(0.6, 1.0)
					var c: int = l["c"]
					var viz = []
					for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
						var x = c % LADO + int(d.x)
						var y = c / LADO + int(d.y)
						if x >= 0 and x < LADO and y >= 0 and y < LADO and not celula_ocupada(y * LADO + x):
							viz.append(y * LADO + x)
					if not viz.empty():
						l["c"] = viz[randi() % viz.size()]
			vivas.append(l)
			qtd[int(l["p"])] += 1
		luzes = vivas
		for p in ativos():
			var maximo = int(2 + nivel + prog() * 2.0)
			prox[p] -= dt
			if prox[p] <= 0.0 and qtd[p] < maximo:
				var c = _livre()
				if c >= 0:
					var vida = lerp([2.4, 2.0, 1.7][int(clamp(nivel, 0, 2))], [1.6, 1.3, 1.1][int(clamp(nivel, 0, 2))], prog())
					luzes.append({"c": c, "p": p, "vida": vida, "total": vida, "t_pulo": rand_range(0.6, 1.0)})
				prox[p] = rand_range(0.35, 0.8) * lerp(1.0, 0.6, prog())

	func tocar(c: int) -> void:
		for v in vermelhos:
			if int(v["c"]) == c:
				vermelhos.erase(v)
				# o vermelho do pega-pega tira de quem esta mais perto (dono da area)
				var p = dono(c)
				if p < 0:
					p = int(v["p"])
				penalizar(p, c, 100)
				return
		for l in luzes:
			if int(l["c"]) != c:
				continue
			luzes.erase(l)
			var p: int = l["p"]
			var rapidez: float = float(l["vida"]) / float(l["total"])
			ganhar(p, int(50 + 100 * rapidez), c)
			piscar(c, claro(p))
			onda(c, cor(p), 10.0, 0.45)
			som_acerto(p)
			return

	func _atualizar_vermelhos(dt: float) -> void:
		# vermelho do pega-pega: solto em qualquer lugar da mesa
		var vivos = []
		for v in vermelhos:
			v["vida"] = float(v["vida"]) - dt
			if float(v["vida"]) > 0.0:
				vivos.append(v)
		vermelhos = vivos
		if t < 1.5 or chance_vermelho() <= 0.0:
			return
		prox_vermelho[0] -= dt * chance_vermelho() * max(1, ativos().size())
		if prox_vermelho[0] <= 0.0:
			prox_vermelho[0] = rand_range(lerp(2.2, 1.2, prog()), lerp(3.6, 2.2, prog()))
			var c = _livre()
			if c >= 0:
				vermelhos.append({"c": c, "p": ativos()[randi() % ativos().size()], "vida": rand_range(2.0, 3.2)})

	func pintar(cores: Array) -> void:
		for c in N:
			var x = c % LADO
			var y = c / LADO
			var v = 0.012 + 0.012 * sin(t * 1.5 + x * 0.6 + y * 0.4)
			cores[c] = Color(v, v * 1.2, v * 2.0)
		for l in luzes:
			var p: int = l["p"]
			var resta: float = float(l["vida"]) / float(l["total"])
			cores[int(l["c"])] = escala(cor(p), 0.45 + 0.55 * resta)
		pintar_vermelhos(cores)
		desenhar_efeitos(cores)

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for v in vermelhos:
			r.append(int(v["c"]))
		return r

	func alvo_bom(p: int) -> int:
		for l in luzes:
			if int(l["p"]) == p:
				return int(l["c"])
		return -1


# =============================================================================
#  O CHAO E LAVA: a lava vermelha sobe e desce pelas bordas da area; pegue
#  as pedras da sua cor no que sobra
# =============================================================================
class Lava:
	extends Fase

	var altura = []       # por celula: 0 = borda (vira lava primeiro), 1 = centro
	var pedras = []       # {"c", "p", "vida", "total"}
	var prox = [0.5, 0.5, 0.5, 0.5]
	var ultimo_erro = [-9.0, -9.0, -9.0, -9.0]
	var era_lava = []

	func _init(pt, nv: int).(pt, nv):
		for c in N:
			var p = dono(c)
			var h = 1.0
			if p >= 0:
				var r = area(p)
				var lx = c % LADO - r.position.x
				var ly = c / LADO - r.position.y
				var d = min(min(lx, r.size.x - 1 - lx), min(ly, r.size.y - 1 - ly))
				var meio = max(1.0, min(r.size.x, r.size.y) * 0.5 - 0.5)
				h = 0.7 * clamp(d / meio, 0.0, 1.0) + 0.3 * randf()
			altura.append(h)
			era_lava.append(false)

	func nivel_lava() -> float:
		var pico = [0.5, 0.65, 0.8][int(clamp(nivel, 0, 2))] + 0.08 * prog()
		var periodo = [7.0, 6.0, 5.0][int(clamp(nivel, 0, 2))]
		return 0.08 + pico * (0.5 - 0.5 * cos(TAU * t / periodo))

	func lava(c: int) -> bool:
		return dono(c) >= 0 and altura[c] < nivel_lava()

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		var nl = nivel_lava()
		# mao na lava quando ela chega
		for c in N:
			var agora: bool = dono(c) >= 0 and altura[c] < nl
			if agora and not era_lava[c] and int(partida.pressionados[c]) == 1:
				var p = dono(c)
				if t - ultimo_erro[p] > 1.0:
					ultimo_erro[p] = t
					penalizar(p, c, 100, "QUEIMOU!")
			era_lava[c] = agora
		var vivas = []
		var qtd = [0, 0, 0, 0]
		for s in pedras:
			s["vida"] = float(s["vida"]) - dt
			var c: int = s["c"]
			if altura[c] < nl:
				piscar(c, COR_BOMBA, 0.6)   # a lava engoliu a pedra
				continue
			if float(s["vida"]) <= 0.0:
				acertos_seguidos[int(s["p"])] = 0
				continue
			vivas.append(s)
			qtd[int(s["p"])] += 1
		pedras = vivas
		for p in ativos():
			prox[p] -= dt
			var maximo = int(round((2 + nivel * 0.5) * sqrt(tamanho(p))))
			if prox[p] <= 0.0 and qtd[p] < maximo:
				var op = []
				for c in zona[p]:
					if altura[c] > nl + 0.12:
						var ocupada = false
						for s in pedras:
							ocupada = ocupada or int(s["c"]) == c
						if not ocupada:
							op.append(c)
				if not op.empty():
					var vida = lerp(2.2, 1.4, prog()) - 0.2 * nivel
					pedras.append({"c": op[randi() % op.size()], "p": p, "vida": vida, "total": vida})
				prox[p] = rand_range(0.3, 0.7) / sqrt(tamanho(p))

	func tocar(c: int) -> void:
		var p = dono(c)
		if p < 0:
			return
		if lava(c):
			if t - ultimo_erro[p] > 0.5:
				ultimo_erro[p] = t
				penalizar(p, c, 100, "LAVA!")
			return
		for s in pedras:
			if int(s["c"]) == c:
				pedras.erase(s)
				var rapidez: float = float(s["vida"]) / float(s["total"])
				# pedra perto da lava vale mais
				var perigo = clamp(1.0 - (altura[c] - nivel_lava()) / 0.4, 0.0, 1.0)
				ganhar(p, int(50 + 60 * rapidez + 60 * perigo), c)
				piscar(c, claro(p))
				onda(c, cor(p), 9.0, 0.4)
				som_acerto(p)
				return

	func pintar(cores: Array) -> void:
		var nl = nivel_lava()
		for c in N:
			var p = dono(c)
			if p < 0:
				cores[c] = Color(0, 0, 0)
				continue
			if altura[c] < nl:
				var borbulha = 0.5 + 0.5 * sin(t * 5.0 + c * 1.7)
				cores[c] = escala(COR_BOMBA, 0.45 + 0.35 * borbulha)
			elif altura[c] < nl + 0.08:
				cores[c] = somar(chao(c, p, 0.04), escala(COR_BOMBA, 0.12))   # aviso: a lava vem ai
			else:
				cores[c] = chao(c, p, 0.04)
		for s in pedras:
			var p: int = s["p"]
			var resta: float = float(s["vida"]) / float(s["total"])
			cores[int(s["c"])] = escala(cor(p), 0.5 + 0.5 * resta)
		desenhar_efeitos(cores)

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for c in zona[p]:
			if lava(c):
				r.append(c)
		return r

	func alvo_bom(p: int) -> int:
		for s in pedras:
			if int(s["p"]) == p:
				return int(s["c"])
		return -1

	func extra(_p: int) -> String:
		return "LAVA %d%%" % int(nivel_lava() * 100.0)


# =============================================================================
#  REDEMOINHO: bracos vermelhos giram saindo do meio da area de cada jogador
# =============================================================================
class Redemoinho:
	extends Luzes

	var giro = [0.0, 0.0, 0.0, 0.0]
	var sentido = [1.0, -1.0, 1.0, -1.0]
	var prox_troca = 3.0
	var ultimo_erro = [-9.0, -9.0, -9.0, -9.0]
	var era_braco = []

	func _init(pt, nv: int).(pt, nv, false, false):
		for c in N:
			era_braco.append(false)

	func bracos() -> int:
		return nivel + 1

	func velocidade() -> float:
		return [1.1, 1.5, 1.9][int(clamp(nivel, 0, 2))] + 0.8 * prog()

	func braco(c: int) -> bool:
		var p = dono(c)
		if p < 0:
			return false
		var r = area(p)
		var dx = c % LADO + 0.5 - (r.position.x + r.size.x * 0.5)
		var dy = c / LADO + 0.5 - (r.position.y + r.size.y * 0.5)
		var raio = Vector2(dx, dy).length()
		if raio < 0.8:
			return true   # o olho do redemoinho
		var fase = atan2(dy, dx) - giro[p] + raio * 0.45
		var passo = TAU / bracos()
		var d = fposmod(fase, passo)
		d = min(d, passo - d)
		return d * raio < 0.62

	func obstaculo(c: int) -> bool:
		return braco(c)

	func perigo(c: int) -> bool:
		if braco(c):
			return true
		var p = dono(c)
		if p < 0:
			return false
		giro[p] += 0.35 * sentido[p]
		var r = braco(c)
		giro[p] -= 0.35 * sentido[p]
		return r

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for c in zona[p]:
			if braco(c):
				r.append(c)
		return r

	func atualizar_obstaculos(dt: float) -> void:
		if nivel >= 2:
			prox_troca -= dt
			if prox_troca <= 0.0:
				prox_troca = rand_range(2.5, 4.0)
				for p in 4:
					sentido[p] = -sentido[p]
				som("faixa", 1.2)
		for p in ativos():
			giro[p] += velocidade() * sentido[p] * dt
		for c in N:
			var agora = braco(c)
			if agora and not era_braco[c] and int(partida.pressionados[c]) == 1:
				var p = dono(c)
				if t - ultimo_erro[p] > 1.0:
					ultimo_erro[p] = t
					penalizar(p, c, multa())
					combo[p] = 0
			era_braco[c] = agora

	func pintar_obstaculos(cores: Array) -> void:
		for c in N:
			if braco(c):
				cores[c] = escala(COR_BOMBA, 0.8 + 0.2 * sin(t * 20.0))


# =============================================================================
#  COBRINHA: cobras vermelhas andam pela area e comem as suas luzes
# =============================================================================
class Cobrinha:
	extends Luzes

	var cobras = []       # {"p", "corpo": [Vector2 locais], "dir": Vector2, "acc"}
	var ultimo_erro = [-9.0, -9.0, -9.0, -9.0]
	const DIRS := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]

	func _init(pt, nv: int).(pt, nv, false, false):
		for p in 4:
			var r = area(p)
			if r.size.x < 2:
				continue
			var qtd = (1 if nv < 2 else 2) * int(max(1, round(tamanho(p) / 2.0)))
			var tam = [3, 5, 4][int(clamp(nv, 0, 2))]
			for i in qtd:
				var cab = Vector2(randi() % int(r.size.x), randi() % int(r.size.y))
				var corpo = []
				for k in tam:
					corpo.append(cab)
				cobras.append({"p": p, "corpo": corpo, "dir": DIRS[randi() % 4], "acc": 0.0})

	func velocidade() -> float:
		return [3.0, 4.0, 4.6][int(clamp(nivel, 0, 2))] + 2.0 * prog()

	func _cel(p: int, v: Vector2) -> int:
		var r = area(p)
		return int(r.position.y + v.y) * LADO + int(r.position.x + v.x)

	func _dentro(p: int, v: Vector2) -> bool:
		var r = area(p)
		return v.x >= 0 and v.y >= 0 and v.x < r.size.x and v.y < r.size.y

	func _passo(cb: Dictionary) -> void:
		var p: int = cb["p"]
		var corpo: Array = cb["corpo"]
		var cab: Vector2 = corpo[0]
		var atual: Vector2 = cb["dir"]
		var op = []
		for d in DIRS:
			if d == -atual:
				continue
			var n = cab + d
			if _dentro(p, n) and not corpo.slice(0, corpo.size() - 2).has(n):
				op.append(d)
		var dir = atual
		if op.empty():
			corpo.invert()   # sem saida: a cobra vira para tras
			cb["dir"] = -atual
			return
		if not op.has(atual) or randf() < 0.3:
			dir = op[randi() % op.size()]
		cb["dir"] = dir
		var nova = cab + dir
		corpo.push_front(nova)
		corpo.pop_back()
		var c = _cel(p, nova)
		if int(partida.pressionados[c]) == 1 and t - ultimo_erro[p] > 0.8:
			ultimo_erro[p] = t
			penalizar(p, c, multa(), "MORDIDA!")
			combo[p] = 0

	func atualizar_obstaculos(dt: float) -> void:
		for cb in cobras:
			if not ativos().has(int(cb["p"])):
				continue
			cb["acc"] = float(cb["acc"]) + dt * velocidade()
			while float(cb["acc"]) >= 1.0:
				cb["acc"] = float(cb["acc"]) - 1.0
				_passo(cb)

	func obstaculo(c: int) -> bool:
		var p = dono(c)
		if p < 0:
			return false
		for cb in cobras:
			if int(cb["p"]) != p:
				continue
			for v in cb["corpo"]:
				if _cel(p, v) == c:
					return true
		return false

	func perigo(c: int) -> bool:
		if obstaculo(c):
			return true
		var p = dono(c)
		for cb in cobras:
			if int(cb["p"]) == p and _cel(p, (cb["corpo"][0] as Vector2) + (cb["dir"] as Vector2)) == c:
				return true
		return false

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for cb in cobras:
			if int(cb["p"]) == p:
				for v in cb["corpo"]:
					r.append(_cel(p, v))
		return r

	func pintar_obstaculos(cores: Array) -> void:
		for cb in cobras:
			var p: int = cb["p"]
			if not ativos().has(p):
				continue
			var corpo: Array = cb["corpo"]
			for i in range(corpo.size() - 1, -1, -1):
				var v = 1.0 if i == 0 else 0.75 - 0.4 * float(i) / corpo.size()
				cores[_cel(p, corpo[i])] = escala(COR_BOMBA, v)


# =============================================================================
#  CHUVA DE METEOROS: estrelas da sua cor caem ate a sua borda; pegue antes.
#  Meteoros vermelhos caem junto: nao toque neles
# =============================================================================
class Meteoros:
	extends Fase

	const ESTRELA := 0
	const METEORO := 1
	var objs = []        # {"p", "x" (coluna da mesa), "pos" (linha, float), "tipo", "vel"}
	var prox = [0.4, 0.4, 0.4, 0.4]

	func _init(pt, nv: int).(pt, nv):
		pass

	## a linha onde a estrela nasce (o lado de longe) e a direcao da queda
	func _origem(p: int) -> float:
		var r = area(p)
		return r.position.y + r.size.y - 0.5 if borda(p) == 0 else r.position.y + 0.5

	func _dir(p: int) -> float:
		return -1.0 if borda(p) == 0 else 1.0

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		var vivos = []
		var qtd = [0, 0, 0, 0]
		for o in objs:
			var p: int = o["p"]
			o["pos"] = float(o["pos"]) + _dir(p) * float(o["vel"]) * dt
			var r = area(p)
			var saiu = float(o["pos"]) < r.position.y - 0.4 if _dir(p) < 0 else float(o["pos"]) > r.position.y + r.size.y + 0.4
			if saiu:
				if int(o["tipo"]) == ESTRELA:
					acertos_seguidos[p] = 0
					piscar(int(borda(p)) * LADO + int(o["x"]), escala(cor(p), 0.3), 0.6)
				continue
			vivos.append(o)
			qtd[p] += 1
		objs = vivos
		for p in ativos():
			prox[p] -= dt
			var maximo = int(round((2 + nivel + prog() * 2.0) * sqrt(tamanho(p))))
			if prox[p] <= 0.0 and qtd[p] < maximo:
				var r = area(p)
				var tipo = METEORO if randf() < [0.15, 0.25, 0.35][int(clamp(nivel, 0, 2))] else ESTRELA
				var vel = lerp([2.2, 3.0, 3.8][int(clamp(nivel, 0, 2))], [3.4, 4.6, 5.6][int(clamp(nivel, 0, 2))], prog())
				vel *= 0.6 + 0.4 * r.size.y / 6.0
				objs.append({"p": p, "x": int(r.position.x) + randi() % int(r.size.x), "pos": _origem(p), "tipo": tipo,
					"vel": vel * rand_range(0.85, 1.15)})
				prox[p] = rand_range(0.3, 0.8) * lerp(1.0, 0.6, prog()) / sqrt(tamanho(p))

	func _objeto_em(c: int) -> Dictionary:
		var x = c % LADO
		var y = c / LADO
		for o in objs:
			if int(o["x"]) == x and abs(y + 0.5 - float(o["pos"])) < 0.95:
				return o
		return {}

	func tocar(c: int) -> void:
		var p = dono(c)
		if p < 0:
			return
		var o = _objeto_em(c)
		if o.empty():
			return
		objs.erase(o)
		if int(o["tipo"]) == METEORO:
			penalizar(p, c, 100, "METEORO!")
			return
		# pegar perto da borda vale mais (e e mais emocionante)
		var r = area(p)
		var dist = abs(float(o["pos"]) - (r.position.y if _dir(p) < 0 else r.position.y + r.size.y)) / r.size.y
		ganhar(p, int(100 + 200 * clamp(1.0 - dist, 0.0, 1.0)), c)
		piscar(c, claro(p))
		onda(c, cor(p), 10.0, 0.4)
		som_acerto(p)

	func pintar(cores: Array) -> void:
		for c in N:
			var p = dono(c)
			if p < 0:
				cores[c] = Color(0, 0, 0)
			elif c / LADO == borda(p):
				cores[c] = escala(cor(p), 0.1 + 0.04 * sin(t * 4.0 + c % LADO))   # a borda a defender
			else:
				var v = 0.01 + 0.01 * sin(t * 0.8 + c * 0.37)
				cores[c] = Color(v, v, v * 2.5)
		for o in objs:
			var p: int = o["p"]
			var k: Color = cor(p) if int(o["tipo"]) == ESTRELA else COR_BOMBA
			var y = float(o["pos"])
			var x = int(o["x"])
			for i in 3:
				var yy = int(floor(y - _dir(p) * i * 0.9))
				if yy >= 0 and yy < LADO and dono(yy * LADO + x) == p:
					cores[yy * LADO + x] = somar(cores[yy * LADO + x], escala(k, [1.0, 0.35, 0.12][i]))
		desenhar_efeitos(cores)

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for o in objs:
			if int(o["p"]) == p and int(o["tipo"]) == METEORO:
				var y = int(clamp(floor(float(o["pos"])), 0, LADO - 1))
				r.append(y * LADO + int(o["x"]))
		return r

	func alvo_bom(p: int) -> int:
		for o in objs:
			if int(o["p"]) == p and int(o["tipo"]) == ESTRELA:
				var y = int(clamp(floor(float(o["pos"])), 0, LADO - 1))
				return y * LADO + int(o["x"])
		return -1


# =============================================================================
#  DANCA DAS CADEIRAS: com a musica tocando ninguem toca; quando ela para,
#  a cadeira de cada um acende: quem sentar primeiro ganha mais
# =============================================================================
class Cadeiras:
	extends Fase

	var musica = true
	var t_etapa = 0.0
	var dur_etapa = 3.0
	var cadeira = [-1, -1, -1, -1]
	var t_acendeu = 0.0
	var ms_acendeu = 0     # relogio real (ms): o reflexo nao depende da velocidade do jogo
	var sentou = [false, false, false, false]
	var falsas = []
	var tempos = [[], [], [], []]   # reflexos de cada jogador (segundos)
	var ultimo_erro = [-9.0, -9.0, -9.0, -9.0]
	var rodada = 0

	func _init(pt, nv: int).(pt, nv):
		_tocar_musica()

	func limite() -> float:
		return [2.2, 1.7, 1.4][int(clamp(nivel, 0, 2))]

	func _tocar_musica() -> void:
		musica = true
		t_etapa = 0.0
		var a = [2.5, 1.6, 1.6][int(clamp(nivel, 0, 2))]
		var b = [4.5, 4.8, 4.2][int(clamp(nivel, 0, 2))]
		dur_etapa = rand_range(a, b)
		falsas = []
		som("cadeiras", 1.0 + 0.1 * nivel)

	func _parar() -> void:
		musica = false
		t_etapa = 0.0
		rodada += 1
		t_acendeu = t
		ms_acendeu = OS.get_ticks_msec()
		som("parar:cadeiras")
		som("parou")
		anunciar("SENTA!", Color(1, 1, 1), -1)
		for p in ativos():
			sentou[p] = false
			cadeira[p] = zona[p][randi() % zona[p].size()]
			if nivel >= 2:
				for k in 2:
					var c = zona[p][randi() % zona[p].size()]
					if c != cadeira[p]:
						falsas.append({"c": c, "p": p})

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		t_etapa += dt
		if musica:
			if t_etapa >= dur_etapa:
				_parar()
			return
		var todos = true
		for p in ativos():
			todos = todos and sentou[p]
		if todos or t_etapa >= limite():
			for p in ativos():
				if not sentou[p]:
					anunciar("SEM CADEIRA!", COR_BOMBA, cadeira[p])
					acertos_seguidos[p] = 0
			_tocar_musica()

	func tocar(c: int) -> void:
		var p = dono(c)
		if p < 0:
			return
		if musica:
			# tocou antes da hora
			if t - ultimo_erro[p] > 0.6:
				ultimo_erro[p] = t
				penalizar(p, c, 50, "CALMA!")
			return
		if sentou[p]:
			return
		for f in falsas:
			if int(f["c"]) == c:
				falsas.erase(f)
				penalizar(p, c, 100, "CADEIRA FALSA!")
				return
		if c == cadeira[p]:
			sentou[p] = true
			var reflexo = max(0.01, (OS.get_ticks_msec() - ms_acendeu) / 1000.0 * Engine.time_scale)
			tempos[p].append(reflexo)
			var pts = int(max(150, 1000 - 700 * reflexo))
			ganhar(p, pts, c)
			piscar(c, claro(p))
			onda(c, cor(p), 12.0, 0.7)
			som_acerto(p)
			anunciar("%.2f s" % reflexo, cor(p), c)

	func pintar(cores: Array) -> void:
		for c in N:
			var p = dono(c)
			if p < 0:
				cores[c] = Color(0, 0, 0)
				continue
			if musica:
				# todo mundo dancando: ondas da cor de cada um
				var x = c % LADO
				var y = c / LADO
				var o = sin(x * 1.1 + y * 0.7 - t * 6.0) + sin(y * 0.9 - x * 0.4 + t * 4.0)
				cores[c] = escala(cor(p), 0.05 + 0.12 * max(0.0, o * 0.5))
			else:
				cores[c] = chao(c, p, 0.03)
		if not musica:
			for p in ativos():
				if cadeira[p] >= 0 and not sentou[p]:
					cores[cadeira[p]] = claro(p) if fmod(t, 0.2) < 0.1 else cor(p)
			for f in falsas:
				cores[int(f["c"])] = escala(COR_BOMBA, 0.8)
		desenhar_efeitos(cores)

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for f in falsas:
			if int(f["p"]) == p:
				r.append(int(f["c"]))
		return r

	func alvo_bom(p: int) -> int:
		if musica or sentou[p]:
			return -1
		return cadeira[p]

	func extra(p: int) -> String:
		var l: Array = tempos[p]
		if l.empty():
			return "RODADA %d" % max(1, rodada)
		var m = 99.0
		for x in l:
			m = min(m, float(x))
		return "MELHOR %.2f s" % m


# =============================================================================
#  BATATA QUENTE: a batata de cada um pula pela area; bata antes que exploda
# =============================================================================
class Batata:
	extends Fase

	var batatas = []     # {"p", "c", "pavio", "total", "espera"}

	func _init(pt, nv: int).(pt, nv):
		for p in 4:
			if zona[p].empty():
				continue
			var qtd = 1 if nv == 0 else 2
			for i in qtd:
				batatas.append({"p": p, "c": zona[p][randi() % zona[p].size()], "pavio": pavio_novo(), "total": pavio_novo(),
					"espera": 0.4 * i})

	func pavio_novo() -> float:
		return max(0.7, [2.6, 2.1, 1.7][int(clamp(nivel, 0, 2))] - 0.8 * prog())

	func chance_vermelho() -> float:
		return 1.2 if nivel >= 2 else 0.0

	func celula_ocupada(c: int) -> bool:
		for b in batatas:
			if int(b["c"]) == c:
				return true
		return false

	func _pular(b: Dictionary) -> void:
		var p: int = b["p"]
		var antes: int = b["c"]
		var op = []
		for c in zona[p]:
			var d = abs(c % LADO - antes % LADO) + abs(c / LADO - antes / LADO)
			if d >= 3 and not celula_ocupada(c) and not tem_vermelho(c):
				op.append(c)
		if op.empty():
			op = zona[p]
		b["c"] = op[randi() % op.size()]
		b["total"] = pavio_novo()
		b["pavio"] = b["total"]

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		for b in batatas:
			if not ativos().has(int(b["p"])):
				continue
			if float(b["espera"]) > 0.0:
				b["espera"] = float(b["espera"]) - dt
				continue
			b["pavio"] = float(b["pavio"]) - dt
			if float(b["pavio"]) <= 0.0:
				var p: int = b["p"]
				onda(int(b["c"]), COR_BOMBA, 14.0, 1.0)
				penalizar(p, int(b["c"]), 80, "EXPLODIU!")
				_pular(b)
				b["espera"] = 0.6

	func tocar(c: int) -> void:
		var p = dono(c)
		if p < 0:
			return
		if tocou_vermelho(c, 100):
			return
		for b in batatas:
			if int(b["c"]) == c and float(b["espera"]) <= 0.0:
				var sobra = float(b["pavio"]) / float(b["total"])
				ganhar(p, int(60 + 120 * sobra), c)
				piscar(c, claro(p))
				onda(c, cor(p), 11.0, 0.5)
				som_acerto(p)
				_pular(b)
				return

	func pintar(cores: Array) -> void:
		fundo(cores, 0.04)
		for b in batatas:
			if not ativos().has(int(b["p"])) or float(b["espera"]) > 0.0:
				continue
			var p: int = b["p"]
			var resta = float(b["pavio"]) / float(b["total"])
			# pisca cada vez mais rapido; no fim alterna com vermelho
			var freq = lerp(14.0, 3.0, resta)
			var liga = fmod(t * freq, 1.0) < 0.5
			var k: Color = cor(p)
			if resta < 0.3 and not liga:
				k = COR_BOMBA
			cores[int(b["c"])] = k if liga or resta < 0.3 else escala(k, 0.45)
		pintar_vermelhos(cores)
		desenhar_efeitos(cores)

	func celulas_obstaculo(p: int) -> Array:
		var r = []
		for v in vermelhos:
			if int(v["p"]) == p:
				r.append(int(v["c"]))
		return r

	func alvo_bom(p: int) -> int:
		for b in batatas:
			if int(b["p"]) == p and float(b["espera"]) <= 0.0:
				return int(b["c"])
		return -1
