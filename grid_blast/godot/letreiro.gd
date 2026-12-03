extends Reference
## GRID BLAST - letreiro da mesa (Godot 3.6).
##
## Quem joga olha para a MESA, nao para a TV. Por isso os textos importantes
## (nome do jogo, "toque para jogar", nome do jogo escolhido, quem venceu)
## tambem passam nos proprios ladrilhos, como um letreiro de LED.
##
## Fonte propria de 5 linhas e largura variavel (alfabeto completo, numeros e
## pontuacao). Acentos sao trocados pela letra sem acento.
##
##   colunas(texto)        -> Array de colunas (bit r aceso = linha r)
##   brilho(...)           -> 0..1 de um ladrilho (com meio-passo suave)
##   duracao(cols, e, vel) -> segundos para o texto atravessar a mesa
##
## Orientacao: 0 = lido por quem esta no lado de baixo da mesa (y = 11);
## 2 = lido por quem esta no lado de cima (y = 0), texto girado 180 graus.

const LADO := 12

const FONTE := {
	"A": [".#.", "#.#", "###", "#.#", "#.#"],
	"B": ["##.", "#.#", "##.", "#.#", "##."],
	"C": [".##", "#..", "#..", "#..", ".##"],
	"D": ["##.", "#.#", "#.#", "#.#", "##."],
	"E": ["###", "#..", "##.", "#..", "###"],
	"F": ["###", "#..", "##.", "#..", "#.."],
	"G": [".##.", "#...", "#.##", "#..#", ".##."],
	"H": ["#.#", "#.#", "###", "#.#", "#.#"],
	"I": ["###", ".#.", ".#.", ".#.", "###"],
	"J": ["..#", "..#", "..#", "#.#", ".#."],
	"K": ["#..#", "#.#.", "##..", "#.#.", "#..#"],
	"L": ["#..", "#..", "#..", "#..", "###"],
	"M": ["#...#", "##.##", "#.#.#", "#...#", "#...#"],
	"N": ["#..#", "##.#", "#.##", "#..#", "#..#"],
	"O": [".##.", "#..#", "#..#", "#..#", ".##."],
	"P": ["##.", "#.#", "##.", "#..", "#.."],
	"Q": [".##.", "#..#", "#..#", "#.##", ".###"],
	"R": ["##.", "#.#", "##.", "#.#", "#.#"],
	"S": [".##", "#..", ".#.", "..#", "##."],
	"T": ["###", ".#.", ".#.", ".#.", ".#."],
	"U": ["#.#", "#.#", "#.#", "#.#", "###"],
	"V": ["#.#", "#.#", "#.#", "#.#", ".#."],
	"W": ["#...#", "#...#", "#.#.#", "##.##", "#...#"],
	"X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
	"Y": ["#.#", "#.#", ".#.", ".#.", ".#."],
	"Z": ["###", "..#", ".#.", "#..", "###"],
	"0": ["###", "#.#", "#.#", "#.#", "###"],
	"1": [".#.", "##.", ".#.", ".#.", "###"],
	"2": ["##.", "..#", ".#.", "#..", "###"],
	"3": ["##.", "..#", ".#.", "..#", "##."],
	"4": ["#.#", "#.#", "###", "..#", "..#"],
	"5": ["###", "#..", "##.", "..#", "##."],
	"6": [".##", "#..", "###", "#.#", "###"],
	"7": ["###", "..#", ".#.", ".#.", ".#."],
	"8": ["###", "#.#", "###", "#.#", "###"],
	"9": ["###", "#.#", "###", "..#", "##."],
	" ": ["..", "..", "..", "..", ".."],
	"!": ["#", "#", "#", ".", "#"],
	"?": ["##.", "..#", ".#.", "...", ".#."],
	".": [".", ".", ".", ".", "#"],
	",": ["..", "..", "..", ".#", "#."],
	":": [".", "#", ".", "#", "."],
	"-": ["...", "...", "###", "...", "..."],
	"+": ["...", ".#.", "###", ".#.", "..."],
	"'": ["#", "#", ".", ".", "."],
	"*": ["#.#", ".#.", "#.#", "...", "..."],
}

const SEM_ACENTO := {"Á": "A", "À": "A", "Â": "A", "Ã": "A", "Ä": "A", "É": "E", "È": "E", "Ê": "E", "Ë": "E",
	"Í": "I", "Ì": "I", "Î": "I", "Ï": "I", "Ó": "O", "Ò": "O", "Ô": "O", "Õ": "O", "Ö": "O",
	"Ú": "U", "Ù": "U", "Û": "U", "Ü": "U", "Ç": "C", "Ñ": "N", "·": "-", "×": "X"}

const _cache := {}


## texto -> colunas (com uma coluna apagada entre as letras)
static func colunas(texto: String) -> Array:
	if _cache.has(texto):
		return _cache[texto]
	var cols = []
	var s = texto.to_upper()
	for i in s.length():
		var ch = s[i]
		ch = SEM_ACENTO.get(ch, ch)
		var g: Array = FONTE.get(ch, FONTE[" "])
		var larg = String(g[0]).length()
		for gx in larg:
			var bits = 0
			for r in 5:
				if String(g[r])[gx] == "#":
					bits |= 1 << r
			cols.append(bits)
		cols.append(0)
	if _cache.size() > 64:
		_cache.clear()
	_cache[texto] = cols
	return cols


## segundos para o texto entrar pela direita e sair pela esquerda
static func duracao(cols: Array, escala: int, vel: float) -> float:
	return (cols.size() * escala + LADO) / max(0.1, vel)


## pixel do texto aceso? (u = coluna em ladrilhos, v = linha em ladrilhos)
static func _pixel(cols: Array, u: int, v: int, escala: int) -> bool:
	if u < 0 or v < 0:
		return false
	var col = u / escala
	var lin = v / escala
	if col >= cols.size() or lin >= 5:
		return false
	return (int(cols[col]) >> lin) & 1 == 1


## brilho (0..1) do ladrilho (x, y) com o texto andando para a esquerda.
## e = segundos desde que o texto comecou a entrar; y0 = linha de cima do texto
static func brilho(cols: Array, x: int, y: int, e: float, vel: float, y0: int, escala: int, orient: int) -> float:
	var xx = x
	var yy = y
	if orient == 2:
		xx = LADO - 1 - x
		yy = LADO - 1 - y
	var v = yy - y0
	if v < 0 or v >= 5 * escala:
		return 0.0
	var pos = xx + e * vel - LADO   # coluna do texto que esta neste ladrilho
	var base = floor(pos)
	var frac = pos - base
	var a = 1.0 if _pixel(cols, int(base), v, escala) else 0.0
	var b = 1.0 if _pixel(cols, int(base) + 1, v, escala) else 0.0
	return lerp(a, b, frac)


## letreiro "duplo": metade de baixo lida de baixo, metade de cima lida de
## cima, ao mesmo tempo (escala 1). Bom para textos curtos que todos precisam ver.
static func brilho_duplo(cols: Array, x: int, y: int, e: float, vel: float) -> float:
	if y >= 6:
		return brilho(cols, x, y, e, vel, 6, 1, 0)
	return brilho(cols, x, y, e, vel, 6, 1, 2)   # girado: as linhas 1..5 viram 10..6
