extends Node2D
## GRID BLAST - cadastro do MODO EVENTO: nome, idade, telefone e cidade.
##
## Teclado na tela, feito para o controle remoto da TV Box: setas andam nas
## teclas, OK digita, VOLTAR cancela. Tambem aceita teclado USB (digitar
## direto, Enter = proximo campo, Backspace apaga) e mouse.
## Idade e telefone mostram um teclado so de numeros.

signal confirmado(p, dados)
signal cancelado(p)

const Arte = preload("res://arte.gd")
const W := 1920.0
const H := 1080.0
const CAMPOS := ["nome", "idade", "telefone", "cidade"]
const ROTULOS := {"nome": "NOME", "idade": "IDADE", "telefone": "TELEFONE (WHATSAPP)", "cidade": "CIDADE"}
const LIMITE := {"nome": 28, "idade": 3, "telefone": 11, "cidade": 24}
const LETRAS := [["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
	["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P"],
	["A", "S", "D", "F", "G", "H", "J", "K", "L", "Ç"],
	["Z", "X", "C", "V", "B", "N", "M", "Á", "É", "Ã"],
	["ESPAÇO", "APAGAR", "PRÓXIMO"]]
const NUMEROS := [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["APAGAR", "0", "PRÓXIMO"]]

var arte
var aberto = false
var jogador = -1
var cor = Color(1, 1, 1)
var dados = {}
var campo = 0
var lin = 0
var col = 0
var _erro = ""
var _t = 0.0
var _t_tecla = -10.0
var _teclas = []        # [Rect2, texto]
var _rect_campos = []


func abrir(p: int, k: Color) -> void:
	jogador = p
	cor = k
	dados = {"nome": "", "idade": "", "telefone": "", "cidade": ""}
	campo = 0
	lin = 1
	col = 0
	_erro = ""
	aberto = true
	visible = true


func fechar() -> void:
	aberto = false
	visible = false


func _process(delta: float) -> void:
	_t += delta
	if aberto:
		update()


func _numerico() -> bool:
	return CAMPOS[campo] == "idade" or CAMPOS[campo] == "telefone"


func _layout() -> Array:
	return NUMEROS if _numerico() else LETRAS


func _digitar(s: String) -> void:
	var c: String = CAMPOS[campo]
	_erro = ""
	_t_tecla = _t
	match s:
		"APAGAR":
			var v: String = dados[c]
			dados[c] = v.substr(0, max(0, v.length() - 1))
		"ESPAÇO":
			if (dados[c] as String).length() > 0 and not (dados[c] as String).ends_with(" "):
				dados[c] = str(dados[c]) + " "
		"PRÓXIMO":
			_proximo()
		_:
			if _numerico() and not s.is_valid_integer():
				return
			if (dados[c] as String).length() >= int(LIMITE[c]):
				return
			var v: String = dados[c]
			# primeira letra de cada palavra maiuscula, o resto minusculo
			if not _numerico() and v.length() > 0 and not v.ends_with(" "):
				s = s.to_lower()
			dados[c] = v + s


func _valido(c: String) -> String:
	var v: String = str(dados[c]).strip_edges()
	match c:
		"nome":
			return "" if v.length() >= 2 else "Digite o nome"
		"idade":
			return "" if v.is_valid_integer() and int(v) >= 3 and int(v) <= 110 else "Idade inválida"
		"telefone":
			return "" if v.length() >= 10 else "Telefone com DDD (10 ou 11 números)"
		"cidade":
			return "" if v.length() >= 2 else "Digite a cidade"
	return ""


func _proximo() -> void:
	var e = _valido(CAMPOS[campo])
	if e != "":
		_erro = e
		return
	if campo < CAMPOS.size() - 1:
		campo += 1
		lin = 0 if _numerico() else 1
		col = 0
		return
	for c in CAMPOS:
		var e2 = _valido(c)
		if e2 != "":
			campo = CAMPOS.find(c)
			_erro = e2
			return
	var d = {}
	for c in CAMPOS:
		d[c] = str(dados[c]).strip_edges()
	fechar()
	emit_signal("confirmado", jogador, d)


static func formatar_telefone(v: String) -> String:
	if v.length() <= 2:
		return v
	var ddd = v.substr(0, 2)
	var resto = v.substr(2)
	if resto.length() > 5:
		var corte = resto.length() - 4
		return "(%s) %s-%s" % [ddd, resto.substr(0, corte), resto.substr(corte)]
	return "(%s) %s" % [ddd, resto]


## acao: "cima", "baixo", "esq", "dir", "ok", "voltar"
func tecla(acao: String) -> void:
	if not aberto:
		return
	var lay = _layout()
	match acao:
		"cima":
			lin = posmod(lin - 1, lay.size())
		"baixo":
			lin = posmod(lin + 1, lay.size())
		"esq":
			col -= 1
		"dir":
			col += 1
		"ok":
			var linha: Array = lay[int(clamp(lin, 0, lay.size() - 1))]
			_digitar(linha[posmod(col, linha.size())])
			return
		"voltar":
			if campo > 0:
				campo -= 1
				lin = 0 if _numerico() else 1
				col = 0
			else:
				fechar()
				emit_signal("cancelado", jogador)
			return
	var linha: Array = lay[int(clamp(lin, 0, lay.size() - 1))]
	col = posmod(col, linha.size())


## teclado USB
func texto(ev: InputEventKey) -> void:
	if not aberto:
		return
	match ev.scancode:
		KEY_BACKSPACE:
			_digitar("APAGAR")
		KEY_TAB:
			_digitar("PRÓXIMO")
		KEY_ESCAPE:
			fechar()
			emit_signal("cancelado", jogador)
		KEY_SPACE:
			_digitar("ESPAÇO")
		_:
			if ev.unicode >= 32:
				_digitar(char(ev.unicode).to_upper())


func clique(pos: Vector2) -> void:
	if not aberto:
		return
	for i in _rect_campos.size():
		if (_rect_campos[i] as Rect2).has_point(pos):
			campo = i
			lin = 0 if _numerico() else 1
			col = 0
			return
	for k in _teclas:
		if (k[0] as Rect2).has_point(pos):
			_digitar(k[1])
			return


func _draw() -> void:
	if not aberto:
		return
	draw_rect(Rect2(0, 0, W, H), Color(0.01, 0.015, 0.035, 0.9))
	var painel = Rect2(W * 0.5 - 760, 50, 1520, 980)
	arte.painel(self, painel, cor, 0.5, 30)
	arte.chip(self, painel.position + Vector2(48, 40), "P%d" % (jogador + 1), 24, cor, Arte.FUNDO, "titulo")
	arte.txt(self, "titulo", Vector2(painel.position.x + 150, painel.position.y + 80), "CADASTRO DO EVENTO", 40, Arte.TEXTO)
	arte.txt(self, "texto", Vector2(painel.end.x - 48, painel.position.y + 78), "Preencha e vá para o seu lugar na mesa", 22,
		Arte.TEXTO2, 1)
	# campos
	_rect_campos = []
	for i in CAMPOS.size():
		var c: String = CAMPOS[i]
		var r = Rect2(painel.position.x + 48 + (i % 2) * 720, painel.position.y + 130 + (i / 2) * 124, 696, 104)
		_rect_campos.append(r)
		var ativo = i == campo
		arte.caixa(self, r, Color(1, 1, 1, 0.07 if ativo else 0.035), 16, 2,
			Arte.com_alfa(cor if ativo else Arte.TEXTO3, 0.9 if ativo else 0.3))
		arte.txt(self, "rotulo", r.position + Vector2(22, 32), ROTULOS[c], 16, cor if ativo else Arte.TEXTO3)
		var v: String = dados[c]
		if c == "telefone":
			v = formatar_telefone(v)
		var cursor = "|" if ativo and fmod(_t, 1.0) < 0.55 else ""
		arte.txt(self, "forte", r.position + Vector2(22, 82), v + cursor, 34, Arte.TEXTO)
		if not ativo and _valido(c) == "":
			arte.txt(self, "rotulo", r.position + Vector2(r.size.x - 22, 32), "OK", 16, Arte.VERDE, 1)
	# teclado
	_teclas = []
	var lay = _layout()
	var y0 = painel.position.y + 400
	var area = Rect2(painel.position.x + 48, y0, painel.size.x - 96, 470)
	var n_lin = lay.size()
	var alt = min(88.0, (area.size.y - 12 * (n_lin - 1)) / n_lin)
	for li in n_lin:
		var linha: Array = lay[li]
		var larg_total = area.size.x if not _numerico() else 720.0
		var x0 = area.position.x + (area.size.x - larg_total) * 0.5
		var gap = 12.0
		var lk = (larg_total - gap * (linha.size() - 1)) / linha.size()
		for ci in linha.size():
			var s: String = linha[ci]
			var r = Rect2(x0 + ci * (lk + gap), y0 + li * (alt + 12), lk, alt)
			var foco = li == lin and ci == posmod(col, linha.size())
			var especial = s.length() > 1
			var fundo = Color(1, 1, 1, 0.06)
			if especial:
				fundo = Arte.com_alfa(cor, 0.22) if s == "PRÓXIMO" else Color(1, 1, 1, 0.1)
			if foco:
				var bate = 1.0 if _t - _t_tecla > 0.15 else 0.6
				fundo = Arte.com_alfa(cor, 0.85 * bate)
			arte.caixa(self, r, fundo, 14, 2 if foco else 0, Color(1, 1, 1, 0.9))
			var rotulo = s
			if s == "PRÓXIMO" and campo == CAMPOS.size() - 1:
				rotulo = "CONFIRMAR"
			arte.txt_meio(self, "forte", r.position + r.size * 0.5, rotulo, 22 if especial else 34,
				Arte.FUNDO if foco else Arte.TEXTO, 0)
			_teclas.append([r, s])
	# erro, aviso de dados e ajuda
	if _erro != "":
		arte.chip(self, Vector2(W * 0.5, painel.end.y - 118), _erro, 20, Arte.PERIGO, Arte.FUNDO, "forte", 0)
	arte.txt(self, "texto", Vector2(W * 0.5, painel.end.y - 66),
		"Ao confirmar, você autoriza a Lazer & Sport a usar estes dados para contato sobre o evento.", 19, Arte.TEXTO3, 0)
	arte.txt(self, "texto", Vector2(W * 0.5, painel.end.y - 30),
		"SETAS escolhem a tecla   ·   OK digita   ·   VOLTAR: campo anterior / cancelar", 19, Arte.TEXTO3, 0)
