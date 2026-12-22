extends Node
## Gera o icone do jogo (PNG 512x512) com o proprio dino 3D do jogo:
##   godot --path . --autoteste --icone=/pasta/icone.png
## (precisa do Godot com janela; no Linux sem tela use xvfb-run)

var m
var saida := ""
var vp: Viewport
var rt: Dictionary
var n := 0


func _ready() -> void:
	m = get_parent().get_parent()
	for a in OS.get_cmdline_args():
		if a.begins_with("--icone="):
			saida = a.substr(8, a.length() - 8)
	# o rex verde saindo da toca, de boca aberta
	rt = m._criar_retrato(m.NORMAL, 0, 512)
	rt.vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	rt.b.olhar = 0.0
	rt.b.piscar = 2.0
	rt.b.fase = "sobe"
	rt.b.tf = m.T_SOBE * 0.6
	# camera mais perto: o filhote ocupa o icone
	for c in rt.vp.get_children():
		if c is Camera:
			c.fov = 21.0
			c.look_at_from_position(Vector3(0, 5.0, 5.8), Vector3(0, 1.2, 0), Vector3.UP)
	# moldura de quinas cortadas por cima
	vp = Viewport.new()
	vp.size = Vector2(512, 512)
	vp.transparent_bg = true
	vp.usage = Viewport.USAGE_2D
	vp.render_target_v_flip = true
	vp.render_target_update_mode = Viewport.UPDATE_ALWAYS
	add_child(vp)
	var no := Node2D.new()
	vp.add_child(no)
	no.connect("draw", self, "_desenhar", [no])


func _process(_delta: float) -> void:
	m._aplicar_pose(rt.rig, m._pose_dino(rt.b, 0.0))
	n += 1
	if n == 8:
		_salvar()


func _salvar() -> void:
	yield(VisualServer, "frame_post_draw")
	var img: Image = vp.get_texture().get_data()
	img.save_png(saida)
	print("icone salvo: ", saida)
	get_tree().quit(0)


func _desenhar(ci: Node2D) -> void:
	var r := Rect2(10, 10, 492, 492)
	m._poly(ci, m._pts_chanfro(r, 96), m.C_TINTA)
	var dentro := Rect2(26, 26, 460, 460)
	var pts: PoolVector2Array = m._pts_chanfro(dentro, 84)
	var uvs := PoolVector2Array()
	for q in pts:
		uvs.append((q - dentro.position) / dentro.size)
	ci.draw_polygon(pts, PoolColorArray([Color(1, 1, 1)]), uvs, rt.vp.get_texture())
