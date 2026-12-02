extends Node2D
## GRID BLAST - menu do operador (configuracoes), desenhado por cima de tudo.
##
## Abre com: botao MENU do controle remoto, tecla F1 ou M, segurar OK por 2 s
## na vitrine, ou tocar os 4 cantos da mesa em sequencia na vitrine
## (cima-esquerda, cima-direita, baixo-direita, baixo-esquerda).
## Controle: cima/baixo escolhe, esquerda/direita muda, OK confirma, VOLTAR sai.
## Mouse: clique na linha para escolher; clique nas setas para mudar.

signal mudou
signal fechou
signal zerar_recordes

const Arte = preload("res://arte.gd")
const W := 1920.0
const H := 1080.0

var arte
var config
var aberto = false
var sel = 0
var _confirma = ""          # item esperando o segundo OK
var _msg = ""
var _t_msg = -10.0
var _t = 0.0
var _rects = []             # [Rect2 da linha, Rect2 seta esquerda, Rect2 seta direita]

const ITENS := ["modo", "fichas_por_jogador", "fichas", "tempo_nivel", "vol_musica", "vol_efeitos",
	"pontos_ticket", "chamariz", "mesa_tv", "cadastros", "zerar_recordes", "zerar_cadastros", "sair"]
const ROTULOS := {"modo": "Modo de operação", "fichas_por_jogador": "Fichas por jogador", "fichas": "Fichas guardadas",
	"tempo_nivel": "Tempo de cada nível", "vol_musica": "Volume da música", "vol_efeitos": "Volume dos efeitos",
	"pontos_ticket": "Pontos por ticket", "chamariz": "Chamariz na vitrine", "mesa_tv": "Mesa na TV",
	"cadastros": "Cadastros do evento", "zerar_recordes": "Zerar recordes", "zerar_cadastros": "Zerar cadastros",
	"sair": "Salvar e sair"}


func abrir() -> void:
	aberto = true
	sel = 0
	_confirma = ""
	visible = true


func fechar() -> void:
	aberto = false
	visible = false
	config.salvar()
	emit_signal("fechou")


func _process(delta: float) -> void:
	_t += delta
	if aberto:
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
			return "PLANA (DE FRENTE)" if config.mesa_tv == "plana" else "3D (DEITADA)"
		"cadastros":
			return "%d · OK EXPORTA" % config.cadastros.size()
		"zerar_recordes", "zerar_cadastros":
			return "OK DE NOVO PARA CONFIRMAR" if _confirma == item else "OK"
		"sair":
			return ""
	return ""


func _ajustavel(item: String) -> bool:
	return not ["cadastros", "zerar_recordes", "zerar_cadastros", "sair"].has(item)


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
		"cadastros":
			var c = config.exportar_downloads()
			_aviso(("Planilha salva em " + c) if c != "" else "Não deu para salvar na pasta Download: use o link do celular")
		"zerar_recordes":
			if _confirma == item:
				_confirma = ""
				emit_signal("zerar_recordes")
				_aviso("Recordes zerados")
			else:
				_confirma = item
		"zerar_cadastros":
			if _confirma == item:
				_confirma = ""
				config.zerar_cadastros()
				_aviso("Cadastros apagados")
			else:
				_confirma = item
		"sair":
			fechar()
		_:
			_mudar(item, 1)


func _aviso(s: String) -> void:
	_msg = s
	_t_msg = _t


## acao: "cima", "baixo", "esq", "dir", "ok", "voltar"
func tecla(acao: String) -> void:
	if not aberto:
		return
	var item: String = ITENS[sel]
	match acao:
		"cima":
			sel = posmod(sel - 1, ITENS.size())
			_confirma = ""
		"baixo":
			sel = posmod(sel + 1, ITENS.size())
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
	for i in _rects.size():
		var r: Array = _rects[i]
		if (r[1] as Rect2).has_point(pos) and _ajustavel(ITENS[i]):
			sel = i
			_mudar(ITENS[i], -1)
			return
		if (r[2] as Rect2).has_point(pos) and _ajustavel(ITENS[i]):
			sel = i
			_mudar(ITENS[i], 1)
			return
		if (r[0] as Rect2).has_point(pos):
			if sel == i:
				_ok(ITENS[i])
			sel = i
			return


func _seta(c: Vector2, lado: int, k: Color) -> void:
	var a = Vector2(8.0 * lado, 0)
	draw_colored_polygon(PoolVector2Array([c + a, c - a * 0.6 + Vector2(0, -10), c - a * 0.6 + Vector2(0, 10)]), k)


func _draw() -> void:
	if not aberto:
		return
	draw_rect(Rect2(0, 0, W, H), Color(0.01, 0.015, 0.035, 0.88))
	var painel = Rect2(W * 0.5 - 600, 60, 1200, 960)
	arte.painel(self, painel, Arte.CIANO, 0.3, 30)
	arte.txt(self, "rotulo", Vector2(painel.position.x + 48, painel.position.y + 64), "MENU DO OPERADOR", 20, Arte.CIANO)
	arte.txt(self, "titulo", Vector2(painel.position.x + 48, painel.position.y + 118), "CONFIGURAÇÕES", 44, Arte.TEXTO)
	var info = "Fichas guardadas: %d" % config.fichas
	arte.txt(self, "forte", Vector2(painel.end.x - 48, painel.position.y + 112), info, 22, Arte.OURO, 1)
	_rects = []
	var y0 = painel.position.y + 160
	var alt = 50.0
	for i in ITENS.size():
		var item: String = ITENS[i]
		var r = Rect2(painel.position.x + 36, y0 + i * alt, painel.size.x - 72, alt - 6)
		var ativo = i == sel
		if ativo:
			arte.caixa(self, r, Color(0.13, 0.88, 1.0, 0.14 + 0.05 * sin(_t * 5.0)), 14, 2, Arte.com_alfa(Arte.CIANO, 0.8))
		var cor_rot = Arte.TEXTO if ativo else Arte.TEXTO2
		if item.begins_with("zerar"):
			cor_rot = Arte.PERIGO if ativo else Arte.com_alfa(Arte.PERIGO, 0.75)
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
			arte.txt_meio(self, "forte", Vector2(r.end.x - 30, r.position.y + r.size.y * 0.5), v, 22,
				Arte.PERIGO if _confirma == item else Arte.TEXTO2, 1)
		_rects.append([r, esq, dir])
	# rodape: link para o celular e ajuda
	var yb = painel.end.y - 110
	var lk = config.link()
	var txt_link = ("Cadastros no celular (mesma rede da TV Box): " + lk) if lk != "" else "Cadastros no celular: conecte a TV Box numa rede Wi-Fi"
	arte.txt(self, "texto", Vector2(painel.position.x + 48, yb), txt_link, 20, Arte.TEXTO2)
	arte.txt(self, "texto", Vector2(painel.position.x + 48, yb + 40),
		"CIMA/BAIXO escolhe   ·   ESQUERDA/DIREITA muda   ·   OK confirma   ·   VOLTAR ou MENU salva e sai", 20, Arte.TEXTO3)
	if _t - _t_msg < 4.0:
		var a = 1.0 - Arte.sai((_t - _t_msg - 3.4) / 0.6)
		arte.chip(self, Vector2(W * 0.5, painel.end.y - 22), _msg, 18, Arte.com_alfa(Arte.OURO, a), Arte.com_alfa(Arte.FUNDO, a), "forte", 0)
