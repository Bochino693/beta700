extends Node
## Gera o icone do jogo (PNG 512x512) com o proprio boneco 3D do jogo
## (o VOCE, de chapeu de palha, pulando no saco) na frente do por do sol:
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
	env.ambient_light_color = Color("#FFE0C0")
	env.ambient_light_energy = 0.32
	mundo.environment = env
	vp3.world = mundo
	add_child(vp3)
	var luz := DirectionalLight.new()
	luz.rotation_degrees = Vector3(-35, 205, 0)
	luz.light_color = Color("#FFF0DA")
	luz.light_energy = 0.72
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
	var caixa := StyleBoxFlat.new()
	caixa.set_corner_radius_all(110)
	caixa.corner_detail = 12
	caixa.anti_aliasing = true
	caixa.bg_color = Color("#8E3F8F")
	ci.draw_style_box(caixa, Rect2(8, 8, 496, 496))
	# por do sol
	m._circ(ci, Vector2(256, 340), 170.0, Color("#E86A7A"))
	m._circ(ci, Vector2(256, 340), 120.0, Color("#FFB36B"))
	m._circ(ci, Vector2(256, 340), 70.0, Color("#FFD98A"))
	# grama
	var grama := StyleBoxFlat.new()
	grama.corner_radius_bottom_left = 96
	grama.corner_radius_bottom_right = 96
	grama.corner_detail = 12
	grama.anti_aliasing = true
	grama.bg_color = Color("#6FB84A")
	ci.draw_style_box(grama, Rect2(24, 392, 464, 96))
	ci.draw_line(Vector2(24, 394), Vector2(488, 394), Color(1, 1, 1, 0.8), 6.0)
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
	# moldura por cima de tudo
	var borda := StyleBoxFlat.new()
	borda.set_corner_radius_all(110)
	borda.corner_detail = 12
	borda.anti_aliasing = true
	borda.draw_center = false
	borda.border_color = m.C_TINTA
	borda.set_border_width_all(16)
	ci.draw_style_box(borda, Rect2(8, 8, 496, 496))
