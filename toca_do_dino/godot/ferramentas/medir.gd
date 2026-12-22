extends Node
## Mede o peso do jogo para a TV Box: quanto tempo de processador cada quadro
## gasta (script + motor) e, com janela, quantas chamadas de desenho, objetos
## e vertices vao para a placa de video. Joga sozinho alguns segundos na
## vitrine e na partida e imprime a media e o pior quadro.
##   godot --path . --autoteste --medir            (com janela: conta o desenho)
##   godot --path . --autoteste --medir --fixed-fps 60   (headless: so processador)

var m
var t := 0.0
var fase := 0
var dados := {}
var ult := 0
var t_aperto := 0.0
var foto := ""
var fotos_tiradas := {}
const DUR := 8.0


func _ready() -> void:
	m = get_parent().get_parent()
	Engine.target_fps = 0
	OS.vsync_enabled = false
	ult = OS.get_ticks_usec()
	print("=== medir: ", ProjectSettings.get_setting("application/config/name"), " ===")
	for a in OS.get_cmdline_args():
		if a.begins_with("--foto="):
			foto = a.substr(7)


func _tecla(sc: int) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.scancode = sc
		e.pressed = p
		Input.parse_input_event(e)


func _process(delta: float) -> void:
	var agora := OS.get_ticks_usec()
	var us := agora - ult
	ult = agora
	t += delta
	var nome := "vitrine" if fase == 0 else "partida"
	if t > 1.0:
		if not dados.has(nome):
			dados[nome] = {"n": 0, "us": 0, "pior": 0, "dc": 0, "obj": 0, "vtx": 0, "dc2d": 0, "it2d": 0, "mat": 0}
		var d: Dictionary = dados[nome]
		d.n += 1
		d.us += us
		d.pior = max(d.pior, us)
		d.dc += Performance.get_monitor(Performance.RENDER_DRAW_CALLS_IN_FRAME)
		d.obj += Performance.get_monitor(Performance.RENDER_OBJECTS_IN_FRAME)
		d.vtx += Performance.get_monitor(Performance.RENDER_VERTICES_IN_FRAME)
		d.dc2d += Performance.get_monitor(Performance.RENDER_2D_DRAW_CALLS_IN_FRAME)
		d.it2d += Performance.get_monitor(Performance.RENDER_2D_ITEMS_IN_FRAME)
		d.mat += Performance.get_monitor(Performance.RENDER_MATERIAL_CHANGES_IN_FRAME)
	if foto != "" and t > DUR * 0.6 and not fotos_tiradas.has(nome):
		fotos_tiradas[nome] = true
		var img: Image = get_viewport().get_texture().get_data()
		img.flip_y()
		img.save_png("%s_%s.png" % [foto, nome])
	if fase == 1:
		t_aperto += delta
		if t_aperto > 0.36:
			t_aperto = 0.0
			_tecla(KEY_SPACE)
			_tecla(KEY_Q)
	if t > DUR:
		if fase == 0:
			fase = 1
			t = 0.0
			_tecla(KEY_SPACE)
			_tecla(KEY_Q)
		else:
			_relatorio()
			get_tree().quit(0)


func _relatorio() -> void:
	for nome in dados:
		var d: Dictionary = dados[nome]
		var n := float(max(1, d.n))
		print("%s: %d quadros | %.2f ms por quadro (pior %.2f ms) | desenho 3D %d chamadas, %d objetos, %d vertices | 2D %d chamadas, %d itens | %d trocas de material" % [
			nome, d.n, d.us / n / 1000.0, d.pior / 1000.0, d.dc / n, d.obj / n, d.vtx / n, d.dc2d / n, d.it2d / n, d.mat / n])
	print("memoria: %.1f MB (estatica) | %.1f MB de video" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("objetos na arvore: %d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
