extends Node2D
## GRID BLAST - fundo vivo da TV: faixas de aurora ondulando, brilhos que
## passeiam, feixes de luz, particulas subindo e um piso neon que corre, tudo
## pulsando na batida da musica e puxado para a cor do jogo da vez.
## Desenhado em modo aditivo (so soma luz) e leve para TV Box: ~75 desenhos
## por quadro, nada de shader.

const W := 1920.0
const H := 1080.0
const CORES := [Color("#22E1FF"), Color("#2F8BFF"), Color("#8B5CFF"), Color("#FF3EA5")]

var tex: Texture             # brilho radial (arte.tex_brilho)
var energia = 1.0            # 0 a 1.5: quanto o fundo se mexe
var batida = 0.0             # 0 a 1: pulso da musica
var tinta = Color(1, 1, 1)   # mistura de cor (cor de quem esta ganhando)
var tema = Color("#22E1FF")  # cor do jogo da vez (aurora)
var t = 0.0
var _part = []
var _blobs = []


func _init() -> void:
	var mat = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	for i in 5:
		_blobs.append({"cor": CORES[i % CORES.size()], "fx": rand_range(0.03, 0.07), "fy": rand_range(0.025, 0.06),
			"ox": randf() * TAU, "oy": randf() * TAU, "tam": rand_range(700, 1100)})
	for i in 46:
		_part.append(_nova_part(true))


func _nova_part(qualquer_altura: bool) -> Dictionary:
	return {"x": randf() * W, "y": randf() * H if qualquer_altura else H + 20.0, "v": rand_range(18, 60),
		"tam": rand_range(6, 18), "fase": randf() * TAU, "cor": CORES[randi() % CORES.size()], "deriva": rand_range(-12, 12)}


func atualizar(delta: float) -> void:
	t += delta
	for p in _part:
		p["y"] = float(p["y"]) - float(p["v"]) * delta * (0.6 + 0.6 * energia)
		p["x"] = float(p["x"]) + float(p["deriva"]) * delta
		if float(p["y"]) < -30.0:
			var n = _nova_part(false)
			for k in n:
				p[k] = n[k]
	update()


func _cor(k: Color, a: float) -> Color:
	var m = k.linear_interpolate(tinta, 0.35)
	return Color(m.r, m.g, m.b, a)


func _draw() -> void:
	if tex == null:
		return
	var pulso = 1.0 + 0.35 * batida
	# 0) tres faixas de aurora ondulando atras de tudo
	for i in 3:
		var pts = PoolVector2Array()
		var cols = PoolColorArray()
		var y0 = H * (0.22 + 0.2 * i)
		var amp = 70.0 + 30.0 * i
		var espessura = 150.0 + 40.0 * sin(t * 0.3 + i)
		var k: Color = tema.linear_interpolate(CORES[(i + 2) % CORES.size()], 0.45)
		var ka = Color(k.r, k.g, k.b, 0.055 * energia * pulso)
		var k0 = Color(k.r, k.g, k.b, 0.0)
		var n = 24
		for j in n + 1:
			var x = W * float(j) / n
			var y = y0 + amp * sin(x * 0.0032 + t * (0.25 + 0.07 * i) + i * 1.7) + 25.0 * sin(x * 0.011 - t * 0.6)
			pts.append(Vector2(x, y))
			cols.append(ka)
		for j in range(n, -1, -1):
			var x = W * float(j) / n
			var y = y0 + amp * sin(x * 0.0032 + t * (0.25 + 0.07 * i) + i * 1.7) + 25.0 * sin(x * 0.011 - t * 0.6)
			pts.append(Vector2(x, y + espessura))
			cols.append(k0)
		draw_polygon(pts, cols)
	# 1) brilhos grandes passeando devagar
	for b in _blobs:
		var c = Vector2(W * (0.5 + 0.42 * sin(t * float(b["fx"]) * TAU * 0.25 + float(b["ox"]))),
			H * (0.5 + 0.38 * sin(t * float(b["fy"]) * TAU * 0.25 + float(b["oy"]))))
		var s = float(b["tam"]) * (0.9 + 0.1 * pulso)
		draw_texture_rect(tex, Rect2(c - Vector2(s, s) * 0.5, Vector2(s, s)), false,
			_cor((b["cor"] as Color).linear_interpolate(tema, 0.3), 0.1 * energia * pulso))
	# 2) dois feixes de luz vindo de cima, balancando
	for i in 2:
		var base = Vector2(W * (0.2 if i == 0 else 0.8), -60)
		var ang = (0.22 if i == 0 else -0.22) + 0.18 * sin(t * 0.35 + i * 2.1)
		var dir = Vector2(sin(ang), cos(ang))
		var lado = Vector2(dir.y, -dir.x)
		var comp = 1300.0
		var larg = 260.0
		var k: Color = _cor(CORES[1 + i * 2], 0.075 * energia * pulso)
		var k0 = Color(k.r, k.g, k.b, 0.0)
		draw_polygon(PoolVector2Array([base - lado * 14.0, base + lado * 14.0, base + dir * comp + lado * larg,
			base + dir * comp - lado * larg]), PoolColorArray([k, k, k0, k0]))
	# 3) piso neon correndo na parte de baixo
	var horizonte = 640.0
	var fuga = Vector2(W * 0.5, horizonte)
	var kg: Color = _cor(CORES[0], 0.05 * energia * pulso)
	for i in range(-9, 10):
		var x = W * 0.5 + i * 260.0
		draw_line(fuga, Vector2(x + (x - W * 0.5) * 1.6, H + 40), kg, 2.0)
	var avanco = fmod(t * 0.45 * (0.5 + energia), 1.0)
	for j in 9:
		var u = (j + avanco) / 9.0
		var y = horizonte + (H + 40 - horizonte) * u * u
		draw_line(Vector2(0, y), Vector2(W, y), Color(kg.r, kg.g, kg.b, kg.a * (0.3 + 0.9 * u)), 2.0)
	# 4) particulas subindo, piscando
	for p in _part:
		var a = (0.25 + 0.25 * sin(t * 2.2 + float(p["fase"]))) * energia
		var s2 = float(p["tam"]) * (0.8 + 0.3 * pulso)
		draw_texture_rect(tex, Rect2(Vector2(p["x"], p["y"]) - Vector2(s2, s2) * 0.5, Vector2(s2, s2)), false, _cor(p["cor"], a))
