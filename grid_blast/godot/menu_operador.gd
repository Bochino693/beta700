extends Node2D
## GRID BLAST - tela de CONFIGURACAO do operador, desenhada por cima de tudo.
##
## Abre e fecha com a tecla 9 do controle remoto (tambem: MENU, F1/M no
## teclado, segurar OK por 2 s na vitrine, ou tocar os 4 cantos da mesa em
## sequencia na vitrine). Controle: cima/baixo escolhe, esquerda/direita muda,
## OK confirma, VOLTAR (ou 9) salva e sai. Mouse: clique na linha / nas setas.
##
## Secoes: OPERACAO (modo, fichas), JOGO (tempo, tickets, chamariz), SOM E TELA
## (volumes, mesa plana/3D), LEADS DO EVENTO (descarregar no pendrive sem
## repetir, ver no celular, apagar) e MANUTENCAO (recordes, sair).

signal mudou
signal fechou
signal zerar_recordes

const Arte = preload("res://arte.gd")
const W := 1920.0
const H := 1080.0

var arte
var config
var mesa_ok = false          # o main.gd avisa se a mesa esta conectada
var aberto = false
var sel = 0
var _confirma = ""          # item esperando o segundo OK
var _msg = ""
var _msg_ok = true
var _t_msg = -10.0
var _t = 0.0
var _rects = []             # [Rect2 da linha, Rect2 seta esquerda, Rect2 seta direita] por item
var _pendrive = ""          # pasta gravavel do pendrive ("" = nenhum)
var _t_pendrive = -10.0

## [secao, itens]
const SECOES := [
	["OPERAÇÃO", ["modo", "fichas_por_jogador", "fichas"]],
	["JOGO", ["tempo_nivel", "pontos_ticket", "chamariz"]],
	["SOM E TELA", ["vol_musica", "vol_efeitos", "mesa_tv"]],
	["LEADS DO EVENTO", ["pendrive", "celular", "zerar_cadastros"]],
	["MANUTENÇÃO", ["zerar_recordes", "sair"]],
]
const ROTULOS := {"modo": "Modo de operação", "fichas_por_jogador": "Fichas por jogador", "fichas": "Fichas guardadas",
	"tempo_nivel": "Tempo de cada nível", "pontos_ticket": "Pontos por ticket", "chamariz": "Chamariz na vitrine",
	"vol_musica": "Volume da música", "vol_efeitos": "Volume dos efeitos", "mesa_tv": "Mesa na TV",
	"pendrive": "Descarregar leads no pendrive", "celular": "Ver leads no celular", "zerar_cadastros": "Apagar todos os leads",
	"zerar_recordes": "Zerar recordes", "sair": "Salvar e sair"}


func itens() -> Array:
	var r = []
	for s in SECOES:
		for i in s[1]:
			r.append(i)
	return r


func abrir() -> void:
	aberto = true
	sel = 0
	_confirma = ""
	visible = true
	_t_pendrive = -10.0


func fechar() -> void:
	aberto = false
	visible = false
	config.salvar()
	emit_signal("fechou")


func _process(delta: float) -> void:
	_t += delta
	if aberto:
		if _t - _t_pendrive > 2.5:
			_t_pendrive = _t
			_pendrive = config.pasta_pendrive()
		update()


func _valor(item: String) -> String:
	match item:
		"modo":
			return config.NOMES_MODOS[config.modo]
		"fichas_por_jogador":
			return str(config.fichas_por_jogador)
		"fichas":
			return str(config.fichas)
		"tempo_nivel":
			return "%d s" % config.tempo_nivel
		"vol_musica":
			return "%d" % config.vol_musica
		"vol_efeitos":
			return "%d" % config.vol_efeitos
		"pontos_ticket":
			return str(config.pontos_ticket)
		"chamariz":
			return "DESLIGADO" if not config.chamariz else "A CADA %d s" % config.chamariz_intervalo
		"mesa_tv":
			return "PLANA" if config.mesa_tv == "plana" else "3D"
		"pendrive":
			return "OK DESCARREGA" if _pendrive != "" else "SEM PENDRIVE"
		"celular":
			return config.link() if config.link() != "" else "SEM REDE"
		"zerar_recordes", "zerar_cadastros":
			return "OK DE NOVO CONFIRMA" if _confirma == item else "OK"
	return ""


func _ajustavel(item: String) -> bool:
	return ["modo", "fichas_por_jogador", "fichas", "tempo_nivel", "pontos_ticket", "chamariz", "vol_musica",
		"vol_efeitos", "mesa_tv"].has(item)


func _mudar(item: String, d: int) -> void:
	match item:
		"modo":
			var i = config.MODOS.find(config.modo)
			config.modo = config.MODOS[posmod(i + d, config.MODOS.size())]
		"fichas_por_jogador":
			config.fichas_por_jogador = int(clamp(config.fichas_por_jogador + d, 1, 4))
		"fichas":
			config.fichas = int(clamp(config.fichas + d, 0, 999))
		"tempo_nivel":
			var op = [15, 20, 25, 30, 40]
			var i = op.find(config.tempo_nivel)
			config.tempo_nivel = op[int(clamp((i if i >= 0 else 1) + d, 0, op.size() - 1))]
		"vol_musica":
			config.vol_musica = int(clamp(config.vol_musica + d, 0, 10))
		"vol_efeitos":
			config.vol_efeitos = int(clamp(config.vol_efeitos + d, 0, 10))
		"pontos_ticket":
			var op = [100, 250, 500, 750, 1000, 2000]
			var i = op.find(config.pontos_ticket)
			config.pontos_ticket = op[int(clamp((i if i >= 0 else 2) + d, 0, op.size() - 1))]
		"chamariz":
			var op = [0, 30, 45, 60, 90, 120]
			var atual = config.chamariz_intervalo if config.chamariz else 0
			var i = op.find(atual)
			var novo = op[int(clamp((i if i >= 0 else 2) + d, 0, op.size() - 1))]
			config.chamariz = novo > 0
			if novo > 0:
				config.chamariz_intervalo = novo
		"mesa_tv":
			config.mesa_tv = "3d" if config.mesa_tv == "plana" else "plana"
		_:
			return
	config.salvar()
	emit_signal("mudou")


func _ok(item: String) -> void:
	match item:
		"pendrive":
			var r: Dictionary = config.descarregar_pendrive()
			_aviso(r["msg"], bool(r["ok"]))
			_t_pendrive = -10.0
		"celular":
			_aviso("Abra no celular (mesma rede da TV Box): " + config.link() if config.link() != "" else
				"Conecte a TV Box numa rede Wi-Fi para ver os leads no celular", config.link() != "")
		"zerar_recordes":
			if _confirma == item:
				_confirma = ""
				emit_signal("zerar_recordes")
				_aviso("Recordes zerados", true)
			else:
				_confirma = item
		"zerar_cadastros":
			if _confirma == item:
				_confirma = ""
				config.zerar_cadastros()
				_aviso("Leads apagados da TV Box", true)
			else:
				_confirma = item
				_aviso("Descarregue no pendrive antes de apagar!", false)
		"sair":
			fechar()
		_:
			_mudar(item, 1)


func _aviso(s: String, ok: bool) -> void:
	_msg = s
	_msg_ok = ok
	_t_msg = _t


## acao: "cima", "baixo", "esq", "dir", "ok", "voltar"
func tecla(acao: String) -> void:
	if not aberto:
		return
	var lista = itens()
	var item: String = lista[sel]
	match acao:
		"cima":
			sel = posmod(sel - 1, lista.size())
			_confirma = ""
		"baixo":
			sel = posmod(sel + 1, lista.size())
			_confirma = ""
		"esq":
			_mudar(item, -1)
		"dir":
			_mudar(item, 1)
		"ok":
			_ok(item)
		"voltar":
			fechar()


func clique(pos: Vector2) -> void:
	if not aberto:
		return
	var lista = itens()
	for i in _rects.size():
		var r: Array = _rects[i]
		if (r[1] as Rect2).has_point(pos) and _ajustavel(lista[i]):
			sel = i
			_mudar(lista[i], -1)
			return
		if (r[2] as Rect2).has_point(pos) and _ajustavel(lista[i]):
			sel = i
			_mudar(lista[i], 1)
			return
		if (r[0] as Rect2).has_point(pos):
			if sel == i:
				_ok(lista[i])
			sel = i
			return


func _seta(c: Vector2, lado: int, k: Color) -> void:
	var a = Vector2(9.0 * lado, 0)
	draw_colored_polygon(PoolVector2Array([c + a, c - a * 0.6 + Vector2(0, -11), c - a * 0.6 + Vector2(0, 11)]), k)


func _cartao_status(r: Rect2, rotulo: String, valor: String, k: Color) -> void:
	arte.caixa(self, r, Color(0.05, 0.07, 0.13, 0.95), 18, 2, Arte.com_alfa(k, 0.55))
	arte.txt(self, "rotulo", r.position + Vector2(20, 34), rotulo, 15, Arte.TEXTO3)
	arte.txt(self, "titulo", r.position + Vector2(20, 82), valor, arte.tam_que_cabe("titulo", valor, 30, r.size.x - 40), k)


func _draw() -> void:
	if not aberto:
		return
	draw_rect(Rect2(0, 0, W, H), Color(0.01, 0.015, 0.035, 0.93))
	# cabecalho
	arte.txt(self, "rotulo", Vector2(80, 70), "MENU DO OPERADOR · TECLA 9 ABRE E FECHA", 18, Arte.CIANO)
	arte.txt(self, "titulo", Vector2(80, 128), "CONFIGURAÇÃO", 54, Arte.TEXTO)
	# cartoes de situacao
	var leads = config.cadastros.size()
	var kmodo = {"livre": Arte.VERDE, "ficha": Arte.OURO, "evento": Arte.ROSA}[config.modo]
	var cartoes = [
		["MODO", config.NOMES_MODOS[config.modo], kmodo],
		["FICHAS GUARDADAS", str(config.fichas), Arte.OURO],
		["LEADS NA TV BOX", str(leads), Arte.ROSA],
		["PENDRIVE", "CONECTADO" if _pendrive != "" else "NÃO ENCONTRADO", Arte.VERDE if _pendrive != "" else Arte.TEXTO3],
		["MESA", "CONECTADA" if mesa_ok else "DESCONECTADA", Arte.VERDE if mesa_ok else Arte.PERIGO],
	]
	var cw = (W - 160 - 4 * 18) / 5.0
	for i in cartoes.size():
		var c: Array = cartoes[i]
		_cartao_status(Rect2(80 + i * (cw + 18), 160, cw, 104), c[0], c[1], c[2])
	# duas colunas de secoes
	_rects = []
	var colunas = [[0, 1, 2], [3, 4]]
	var larg_col = (W - 160 - 40) / 2.0
	var idx = 0
	var lista = itens()
	var pos_item = {}
	for ci in colunas.size():
		var x = 80 + ci * (larg_col + 40)
		var y = 300.0
		for si in colunas[ci]:
			var sec: Array = SECOES[si]
			arte.txt(self, "rotulo", Vector2(x + 4, y + 20), sec[0], 18, Arte.CIANO)
			draw_line(Vector2(x + 4, y + 30), Vector2(x + larg_col, y + 30), Color(1, 1, 1, 0.08), 2.0)
			y += 40.0
			for item in sec[1]:
				pos_item[item] = Rect2(x, y, larg_col, 46)
				y += 52.0
			y += 12.0
	for i in lista.size():
		var item: String = lista[i]
		var r: Rect2 = pos_item[item]
		var ativo = i == sel
		if ativo:
			arte.caixa(self, r, Color(0.13, 0.88, 1.0, 0.13 + 0.05 * sin(_t * 5.0)), 14, 2, Arte.com_alfa(Arte.CIANO, 0.85))
		else:
			arte.caixa(self, r, Color(1, 1, 1, 0.035), 14)
		var cor_rot = Arte.TEXTO if ativo else Arte.TEXTO2
		if item.begins_with("zerar"):
			cor_rot = Arte.PERIGO if ativo else Arte.com_alfa(Arte.PERIGO, 0.8)
		arte.txt_meio(self, "forte", Vector2(r.position.x + 22, r.position.y + r.size.y * 0.5), ROTULOS[item], 24, cor_rot, -1)
		var v = _valor(item)
		var esq = Rect2()
		var dir = Rect2()
		if _ajustavel(item):
			var wv = arte.larg("forte", v, 24)
			var xd = r.end.x - 30
			dir = Rect2(xd - 30, r.position.y, 50, r.size.y)
			esq = Rect2(xd - 60 - wv - 50, r.position.y, 50, r.size.y)
			var ka = Arte.CIANO if ativo else Arte.TEXTO3
			_seta(Vector2(xd - 8, r.position.y + r.size.y * 0.5), 1, ka)
			_seta(Vector2(xd - 60 - wv - 22, r.position.y + r.size.y * 0.5), -1, ka)
			arte.txt_meio(self, "forte", Vector2(xd - 46, r.position.y + r.size.y * 0.5), v, 24,
				Arte.OURO if item == "fichas" else Arte.TEXTO, 1)
		elif v != "":
			var kv = Arte.TEXTO2
			if _confirma == item:
				kv = Arte.PERIGO
			elif item == "pendrive":
				kv = Arte.VERDE if _pendrive != "" else Arte.TEXTO3
			arte.txt_meio(self, "forte", Vector2(r.end.x - 26, r.position.y + r.size.y * 0.5), v,
				arte.tam_que_cabe("forte", v, 22, r.size.x * 0.45), kv, 1)
		_rects.append([r, esq, dir])
	# rodape: ajuda e mensagem
	arte.txt(self, "texto", Vector2(80, H - 44), "CIMA/BAIXO escolhe   ·   ESQUERDA/DIREITA muda   ·   OK confirma   ·   9 ou VOLTAR salva e sai",
		22, Arte.TEXTO3)
	if _t - _t_msg < 5.0:
		var a = 1.0 - Arte.sai((_t - _t_msg - 4.4) / 0.6)
		var k = Arte.VERDE if _msg_ok else Arte.OURO
		var tam = arte.tam_que_cabe("forte", _msg, 26, 1500)
		var wm = arte.larg("forte", _msg, tam) + 80
		arte.caixa(self, Rect2(W * 0.5 - wm * 0.5, H - 150, wm, 64), Color(0.04, 0.06, 0.12, 0.97 * a), 32, 3, Arte.com_alfa(k, a))
		arte.txt_meio(self, "forte", Vector2(W * 0.5, H - 118), _msg, tam, Arte.com_alfa(k, a), 0)
