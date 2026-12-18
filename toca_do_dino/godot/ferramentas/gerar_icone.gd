extends Node
## Gera o icone do jogo (PNG 512x512) com a propria arte do jogo:
##   godot --path . --autoteste --icone=/pasta/icone.png
## (precisa do Godot com janela; no Linux sem tela use xvfb-run)

var m
var saida := ""
var vp: Viewport


func _ready() -> void:
	m = get_parent().get_parent()
	for a in OS.get_cmdline_args():
		if a.begins_with("--icone="):
			saida = a.substr(8, a.length() - 8)
	vp = Viewport.new()
	vp.size = Vector2(512, 512)
	vp.transparent_bg = true
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	add_child(vp)
	var n := Node2D.new()
	vp.add_child(n)
	n.connect("draw", self, "_desenhar", [n])
	yield(get_tree(), "idle_frame")
	yield(VisualServer, "frame_post_draw")
	yield(VisualServer, "frame_post_draw")
	var img: Image = vp.get_texture().get_data()
	img.save_png(saida)
	print("icone salvo: ", saida)
	get_tree().quit(0)


func _desenhar(ci: Node2D) -> void:
	var caixa := StyleBoxFlat.new()
	caixa.set_corner_radius_all(110)
	caixa.corner_detail = 12
	caixa.anti_aliasing = true
	caixa.bg_color = m.C_CEU_ALTO
	caixa.border_color = m.C_TINTA
	caixa.set_border_width_all(16)
	ci.draw_style_box(caixa, Rect2(8, 8, 496, 496))
	var grama := StyleBoxFlat.new()
	grama.corner_radius_bottom_left = 96
	grama.corner_radius_bottom_right = 96
	grama.corner_detail = 12
	grama.anti_aliasing = true
	grama.bg_color = m.C_GRAMA_LONGE
	ci.draw_style_box(grama, Rect2(24, 330, 464, 158))
	# sol e vulcaozinho
	m._circ(ci, Vector2(410, 110), 50.0, Color("#FFE15C"))
	var base := Vector2(130, 332)
	m._poly(ci, PoolVector2Array([base + Vector2(-110, 0), base + Vector2(-30, -110), base + Vector2(30, -110), base + Vector2(110, 0)]), Color("#A9746A"))
	m._elipse(ci, base + Vector2(0, -110), 32.0, 7.0, Color("#FF7A3D"))
	m._circ(ci, base + Vector2(10, -150), 20.0, Color(1, 1, 1, 0.8))
	m._circ(ci, base + Vector2(30, -180), 26.0, Color(1, 1, 1, 0.6))
	# toca com o rex saindo
	var c := Vector2(256, 400)
	var u := 132.0
	m._buraco_tras(ci, c, u, u * 0.34)
	ci.draw_set_transform(c, 0.0, Vector2(1, 1))
	m._desenhar_bicho(ci, m.NORMAL, u, "feliz", false, 0.0, 0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1, 1))
	m._buraco_frente(ci, c, u, u * 0.34)
