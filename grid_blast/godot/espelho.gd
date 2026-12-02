extends Reference
## GRID BLAST - "espelho" da mesa na TV (Godot 3.6, sem shader).
##
## Desenha a mesa de verdade (os 144 quadrados, com as cores que vao para os
## LEDs) como uma placa inclinada em 3D ou, com as larguras iguais, plana de
## frente (como no jogo original). Cada quadrado e um poligono ja
## projetado; os cantos so sao recalculados quando a placa muda de lugar.
##
## Giro da vista (GIRO): como a mesa aparece para quem olha a TV.
##   0 = vista de cima, linha 0 (P1/P2) no fundo da tela, coluna 0 a esquerda
##   1 = TV na torre do lado da coluna 0 (padrao): quem olha a TV ve o lado
##       de cima da mesa (P1/P2) a DIREITA e o de baixo a ESQUERDA
##   2 e 3 = as outras duas posicoes da torre
## "m" = coordenadas da mesa (0..1: x = coluna, y = linha)
## "s" = coordenadas da placa na tela (0..1: x esquerda->direita, y fundo->frente)

const LADO := 12
const ARO := 0.045
const JANELA := 0.82   # parte acesa de cada quadrado (o resto e a linha preta)

var giro = 1
var visivel = false
var opacidade = 1.0
var _h = Basis()
var _h_inv = Basis()
var _params = []
var _quads = []           # 144 PoolVector2Array (na ordem das celulas da mesa)
var _centros = []         # 144 Vector2
var _moldura = PoolVector2Array()
var _mesa = PoolVector2Array()
var _larg_celula = 40.0
var _apagado = Color(0.055, 0.062, 0.09)


func _init(g: int) -> void:
	giro = posmod(g, 4)
	for i in LADO * LADO:
		_quads.append(PoolVector2Array())
		_centros.append(Vector2.ZERO)


## Posiciona a placa: centro, largura do lado da frente e do fundo, altura
func definir(centro: Vector2, larg_frente: float, larg_fundo: float, altura: float) -> void:
	var p = [centro, larg_frente, larg_fundo, altura]
	if _params.size() == 4 and centro.distance_to(_params[0]) < 0.3 and abs(larg_frente - _params[1]) < 0.3 \
			and abs(larg_fundo - _params[2]) < 0.3 and abs(altura - _params[3]) < 0.3:
		return
	_params = p
	var y0 = centro.y - altura * 0.5
	var y1 = centro.y + altura * 0.5
	var q = [Vector2(centro.x - larg_fundo * 0.5, y0), Vector2(centro.x + larg_fundo * 0.5, y0),
		Vector2(centro.x + larg_frente * 0.5, y1), Vector2(centro.x - larg_frente * 0.5, y1)]
	_h = _homografia(q)
	_h_inv = _h.inverse()
	_mesa = PoolVector2Array([tela_de_s(Vector2(0, 0)), tela_de_s(Vector2(1, 0)), tela_de_s(Vector2(1, 1)),
		tela_de_s(Vector2(0, 1))])
	_moldura = PoolVector2Array([tela_de_s(Vector2(-ARO, -ARO)), tela_de_s(Vector2(1 + ARO, -ARO)),
		tela_de_s(Vector2(1 + ARO, 1 + ARO)), tela_de_s(Vector2(-ARO, 1 + ARO))])
	var m = (1.0 - JANELA) * 0.5
	for c in LADO * LADO:
		var x = float(c % LADO)
		var y = float(c / LADO)
		var pts = PoolVector2Array()
		for canto in [Vector2(m, m), Vector2(1 - m, m), Vector2(1 - m, 1 - m), Vector2(m, 1 - m)]:
			pts.append(tela_de_mesa(Vector2((x + canto.x) / LADO, (y + canto.y) / LADO)))
		_quads[c] = pts
		_centros[c] = tela_de_mesa(Vector2((x + 0.5) / LADO, (y + 0.5) / LADO))
	_larg_celula = larg_frente / LADO


## Unit square -> quadrilatero (Heckbert). Colunas da Basis = colunas da matriz.
func _homografia(q: Array) -> Basis:
	var x0: float = q[0].x
	var y0: float = q[0].y
	var x1: float = q[1].x
	var y1: float = q[1].y
	var x2: float = q[2].x
	var y2: float = q[2].y
	var x3: float = q[3].x
	var y3: float = q[3].y
	var dx1 = x1 - x2
	var dx2 = x3 - x2
	var dx3 = x0 - x1 + x2 - x3
	var dy1 = y1 - y2
	var dy2 = y3 - y2
	var dy3 = y0 - y1 + y2 - y3
	var g = 0.0
	var h = 0.0
	var det = dx1 * dy2 - dx2 * dy1
	if abs(det) > 1e-9:
		g = (dx3 * dy2 - dx2 * dy3) / det
		h = (dx1 * dy3 - dx3 * dy1) / det
	var a = x1 - x0 + g * x1
	var b = x3 - x0 + h * x3
	var d = y1 - y0 + g * y1
	var e = y3 - y0 + h * y3
	return Basis(Vector3(a, d, g), Vector3(b, e, h), Vector3(x0, y0, 1.0))


# ---- desenho -------------------------------------------------------------------

## corpo da mesa + os 144 quadrados (camada normal)
func desenhar(ci: CanvasItem, cores: Array, borda: Color) -> void:
	if not visible_ok():
		return
	var a = opacidade
	var esp = 26.0 * (_larg_celula / 60.0)
	var base = Color(0.02, 0.025, 0.04, a)
	var topo = Color(0.1, 0.12, 0.2, a)
	# espessura (frente e, na vista 3D, os lados)
	ci.draw_polygon(PoolVector2Array([_moldura[3], _moldura[2], _moldura[2] + Vector2(0, esp), _moldura[3] + Vector2(0, esp)]),
		PoolColorArray([topo, topo, base, base]))
	if abs(_moldura[0].x - _moldura[3].x) > 2.0:
		ci.draw_polygon(PoolVector2Array([_moldura[0], _moldura[3], _moldura[3] + Vector2(0, esp), _moldura[0] + Vector2(0, esp * 0.5)]),
			PoolColorArray([base, topo, base, base]))
		ci.draw_polygon(PoolVector2Array([_moldura[1], _moldura[2], _moldura[2] + Vector2(0, esp), _moldura[1] + Vector2(0, esp * 0.5)]),
			PoolColorArray([base, topo, base, base]))
	# moldura e fundo preto da mesa
	ci.draw_colored_polygon(_moldura, Color(0.035, 0.04, 0.065, a))
	ci.draw_colored_polygon(_mesa, Color(0.012, 0.014, 0.024, a))
	var contorno = PoolVector2Array(_moldura)
	contorno.append(_moldura[0])
	ci.draw_polyline(contorno, Color(borda.r, borda.g, borda.b, 0.9 * a), 3.0, true)
	# quadrados
	for c in LADO * LADO:
		var k: Color = cores[c]
		var forca: float = max(k.r, max(k.g, k.b))
		var tv = _apagado
		if forca > 0.004:
			tv = Color(pow(k.r, 0.6), pow(k.g, 0.6), pow(k.b, 0.6))
			if forca < 0.25:   # bem fraco: mistura com o leitoso apagado
				tv = _apagado.linear_interpolate(tv, clamp(forca * 4.0 + 0.3, 0.0, 1.0))
		ci.draw_colored_polygon(_quads[c], Color(tv.r, tv.g, tv.b, a))


## brilho dos quadrados acesos (camada aditiva)
func desenhar_brilho(ci: CanvasItem, cores: Array, tex: Texture) -> void:
	if not visible_ok():
		return
	var tam = Vector2(_larg_celula, _larg_celula) * 2.2
	for c in LADO * LADO:
		var k: Color = cores[c]
		var forca: float = max(k.r, max(k.g, k.b))
		if forca < 0.18:
			continue
		ci.draw_texture_rect(tex, Rect2(_centros[c] - tam * 0.5, tam), false,
			Color(k.r, k.g, k.b, 0.32 * forca * opacidade))


func visible_ok() -> bool:
	return visivel and opacidade > 0.01 and _params.size() == 4


# ---- conversoes ----------------------------------------------------------------

## plano s (0..1) -> mesa m (0..1)
func mesa_de_s(s: Vector2) -> Vector2:
	for i in giro:
		s = Vector2(s.y, 1.0 - s.x)
	return s


## mesa m (0..1) -> plano s (0..1)
func s_de_mesa(m: Vector2) -> Vector2:
	for i in giro:
		m = Vector2(1.0 - m.y, m.x)
	return m


func tela_de_s(s: Vector2) -> Vector2:
	var v = _h.xform(Vector3(s.x, s.y, 1.0))
	return Vector2(v.x / v.z, v.y / v.z)


func tela_de_mesa(m: Vector2) -> Vector2:
	return tela_de_s(s_de_mesa(m))


## centro de uma celula (0..143) na tela
func tela_da_celula(c: int) -> Vector2:
	if c < 0 or c >= _centros.size():
		return Vector2(960, 540)
	return _centros[c]


func cantos_moldura() -> PoolVector2Array:
	return _moldura


func s_da_tela(p: Vector2) -> Vector2:
	var v = _h_inv.xform(Vector3(p.x, p.y, 1.0))
	return Vector2(v.x / v.z, v.y / v.z)


## celula sob um ponto da tela (-1 = fora da mesa)
func celula_em(p: Vector2) -> int:
	if not visible_ok():
		return -1
	var s = s_da_tela(p)
	if s.x < 0.0 or s.x >= 1.0 or s.y < 0.0 or s.y >= 1.0:
		return -1
	var m = mesa_de_s(s)
	return int(clamp(int(m.y * LADO), 0, LADO - 1)) * LADO + int(clamp(int(m.x * LADO), 0, LADO - 1))
