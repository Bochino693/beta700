extends SceneTree
# abre direto a tela de FIM com N jogadores, para achar problemas de desenho
var main
var quadros = 0
func _init():
	main = load("res://main.tscn").instance()
	root.add_child(main)
func _idle(_d):
	quadros += 1
	if quadros == 3:
		var J = load("res://jogos.gd")
		var lista = [0, 3]
		for a in OS.get_cmdline_args():
			if a.begins_with("--jog="):
				lista = []
				for s in a.substr(6, 10).split(","):
					lista.append(int(s))
		main.partida = J.Partida.new(lista)
		for p in lista:
			main.partida.pontos[p] = 1000 + p * 300
		main._mudar(4)
		printerr("FIM ABERTO")
	if quadros == 40:
		quit()
