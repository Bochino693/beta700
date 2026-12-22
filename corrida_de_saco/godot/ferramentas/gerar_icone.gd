extends Node
## Gera o icone do jogo (PNG 512x512) com o proprio boneco 3D do jogo
## (o VOCE, de chapeu de palha, pulando no saco) num dia de sol:
##   godot --path . --autoteste --icone=/pasta/icone.png
## (precisa do Godot com janela; no Linux sem tela use xvfb-run)

var m
var saida := ""
var vp3: Viewport       # o boneco em 3D, num mundo so dele, fundo transparente
var vp2: Viewport       # o icone pronto: fundo 2D e o boneco por cima
var b: Dictionary


func _ready() -> void:
	m = get_parent().get_parent()
	for a in OS.get_cmdline_args():
		if a.begins_with("--icone="):
			saida = a.substr(8, a.length() - 8)

	# --- o boneco em 3D ---
	vp3 = Viewport.new()
	vp3.size = Vector2(512, 512)
	vp3.transparent_bg = true
	vp3.render_target_v_flip = true
	vp3.render_target_update_mode = Viewport.UPDATE_ALWAYS
	var mundo := World.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_color = Color("#E4F3FF")
	env.ambient_light_energy = 0.5
	mundo.environment = env
	vp3.world = mundo
	add_child(vp3)
	var luz := DirectionalLight.new()
	luz.rotation_degrees = Vector3(-35, 205, 0)
	luz.light_color = Color("#FFF7EC")
	luz.light_energy = 0.78
	vp3.add_child(luz)
	var cam := Camera.new()
	cam.fov = 37.0
	vp3.add_child(cam)
	cam.translation = Vector3(-0.85, 1.05, -3.25)
	cam.look_at(Vector3(0.0, 0.84, 0.0), Vector3.UP)
	cam.current = true

	b = m._montar_boneco(3)
	var raiz: Spatial = b.raiz
	raiz.get_parent().remove_child(raiz)
	vp3.add_child(raiz)
	raiz.visible = true
	raiz.translation = Vector3.ZERO
	b.etiqueta.visible = false
	b.sombra.visible = false
	b.pisca = 9.0
	# pulando, bracos para cima e boca aberta de alegria
	m._pose(b, 0.12, Vector3(0.97, 1.04, 0.97), 0.0, 0.3, 0.06, 2.5, 0.0, "aberta", 0.0)

	# --- o icone ---
	vp2 = Viewport.new()
	vp2.size = Vector2(512, 512)
	vp2.transparent_bg = true
	vp2.usage = Viewport.USAGE_2D
	vp2.render_target_v_flip = true
	vp2.render_target_update_mode = Viewport.UPDATE_ALWAYS
	add_child(vp2)
	var n := Node2D.new()
	vp2.add_child(n)
	n.connect("draw", self, "_desenhar", [n])

	for i in 4:
		yield(VisualServer, "frame_post_draw")
	n.update()
	for i in 3:
		yield(VisualServer, "frame_post_draw")
	var img: Image = vp2.get_texture().get_data()
	img.save_png(saida)
	print("icone salvo: ", saida)
	get_tree().quit(0)


func _desenhar(ci: Node2D) -> void:
	# fundo de quinas cortadas (igual aos paineis do jogo)
	var fora := Rect2(8, 8, 496, 496)
	var ch := 64.0
	var fundo: PoolVector2Array = m._pts_chanfro(fora, ch)
	m._poly(ci, fundo, Color("#3FA9FF"))
	# ceu: degrade liso, azul vivo em cima e clarinho perto do chao
	for q in Geometry.intersect_polygons_2d(PoolVector2Array([Vector2(0, 0), Vector2(512, 0), Vector2(512, 400), Vector2(0, 400)]), fundo):
		var cores := PoolColorArray()
		for p in q:
			cores.append(Color("#2F95F5").linear_interpolate(Color("#C8EEFF"), clamp((p.y - 40.0) / 360.0, 0.0, 1.0)))
		ci.draw_polygon(q, cores)
	# sol redondo com brilho
	var cs := Vector2(392, 150)
	for k in 3:
		var sol := PoolVector2Array()
		for i in 48:
			var a: float = TAU * i / 48.0
			sol.append(cs + Vector2(cos(a), sin(a)) * [88.0, 66.0, 46.0][k])
		for q in Geometry.intersect_polygons_2d(sol, fundo):
			m._poly(ci, q, [Color(1, 1, 0.85, 0.25), Color(1, 0.97, 0.75, 0.5), Color("#FFF3A6")][k])
	# nuvens fofas
	for nv in [[Vector2(120, 200), 1.0], [Vector2(300, 250), 0.75]]:
		var c0: Vector2 = nv[0]
		var e: float = nv[1]
		for bo in [[-38, 6, 26], [-10, -10, 34], [24, -2, 30], [48, 8, 22]]:
			m._circ(ci, c0 + Vector2(bo[0], bo[1]) * e, float(bo[2]) * e, Color("#FFFFFF"))
		m._poly(ci, PoolVector2Array([c0 + Vector2(-64, 14) * e, c0 + Vector2(70, 14) * e, c0 + Vector2(70, 30) * e, c0 + Vector2(-64, 30) * e]), Color("#FFFFFF"))
	# grama (cortada pela moldura)
	var grama := PoolVector2Array([Vector2(0, 392), Vector2(512, 392), Vector2(512, 512), Vector2(0, 512)])
	for q in Geometry.intersect_polygons_2d(grama, fundo):
		m._poly(ci, q, Color("#5ED04A"))
	var pista := PoolVector2Array([Vector2(190, 392), Vector2(322, 392), Vector2(420, 512), Vector2(92, 512)])
	for q in Geometry.intersect_polygons_2d(pista, fundo):
		m._poly(ci, q, Color("#F0AE68"))
	ci.draw_line(Vector2(16, 394), Vector2(496, 394), Color(1, 1, 1, 0.8), 6.0)
	# bandeirinhas
	var pts := PoolVector2Array()
	for i in 21:
		var x = 30.0 + 452.0 * i / 20.0
		var u = float(i) / 20.0
		pts.append(Vector2(x, 62.0 + 64.0 * 4.0 * u * (1.0 - u)))
	ci.draw_polyline(pts, m.C_TINTA, 4.0, true)
	for i in 8:
		var u = (i + 0.5) / 8.0
		var p = Vector2(30.0 + 452.0 * u, 62.0 + 64.0 * 4.0 * u * (1.0 - u))
		m._poly(ci, PoolVector2Array([p + Vector2(-17, 0), p + Vector2(17, 0), p + Vector2(17, 38), p + Vector2(0, 26), p + Vector2(-17, 38)]), m.CORES_BANDEIRA[i % 7])
	# sombra no chao e o boneco 3D por cima
	m._elipse(ci, Vector2(256, 446), 80.0, 14.0, Color(0, 0, 0, 0.3))
	ci.draw_texture_rect(vp3.get_texture(), Rect2(0, 6, 512, 512), false)
	# moldura por cima de tudo: 8 faixas entre a borda de fora e a de dentro
	var w := 16.0
	var dentro: PoolVector2Array = m._pts_chanfro(fora.grow(-w), ch - w * 0.42)
	for i in 8:
		var j: int = (i + 1) % 8
		m._poly(ci, PoolVector2Array([fundo[i], fundo[j], dentro[j], dentro[i]]), m.C_TINTA)
