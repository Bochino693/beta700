extends Reference
## GRID BLAST - kit visual da TV (Godot 3.6): fontes, cores, imagens,
## paineis, icones e curvas de animacao.
##
## Pensado para TV Box fraca: o fundo e os logos sao imagens prontas
## (res://arte, geradas por arte_fonte/gerar_arte.py) e nada aqui cobre a
## tela inteira a cada quadro alem do proprio fundo.
## Logo oficial da empresa: res://arte/logo_empresa.png (veja arte/LEIAME.txt).

# ---- cores ---------------------------------------------------------------------
const FUNDO := Color("#05070E")
const FUNDO2 := Color("#0A0F1F")
const VIDRO := Color(0.055, 0.075, 0.14, 0.86)
const TEXTO := Color("#F4F7FF")
const TEXTO2 := Color("#C3CCE3")
const TEXTO3 := Color("#8893B3")
const CIANO := Color("#22E1FF")
const ROSA := Color("#FF3EA5")
const OURO := Color("#FFD447")
const VIOLETA := Color("#8B5CFF")
const AZUL := Color("#2F8BFF")
const VERDE := Color("#3BE37A")
const PERIGO := Color("#FF4D5E")

const ARQ_FONTES := {
	"titulo": "res://fontes/Unbounded-Black.ttf",
	"forte": "res://fontes/Unbounded-Bold.ttf",
	"texto": "res://fontes/Sora-SemiBold.ttf",
	"leve": "res://fontes/Sora-Regular.ttf",
	"rotulo": "res://fontes/Sora-ExtraBold.ttf",
	"numero": "res://fontes/Sora-ExtraBold.ttf",
}
const CAP := {"titulo": 0.75, "forte": 0.75, "texto": 0.73, "leve": 0.73, "rotulo": 0.73, "numero": 0.73}

var _dados = {}
var _fontes = {}
var _caixa = StyleBoxFlat.new()

var tex_fundo: Texture
var tex_logo_grande: Texture
var tex_logo_linha: Texture
var tex_logo_empresa: Texture
var tex_brilho: ImageTexture


func _init() -> void:
	for k in ARQ_FONTES:
		_dados[k] = load(ARQ_FONTES[k])
	tex_fundo = load("res://arte/fundo.png")
	tex_logo_grande = load("res://arte/logo_grande.png")
	tex_logo_linha = load("res://arte/logo_linha.png")
	if ResourceLoader.exists("res://arte/logo_empresa.png"):
		tex_logo_empresa = load("res://arte/logo_empresa.png")
	else:
		tex_logo_empresa = load("res://arte/logo_lazer_sport.png")
	tex_brilho = _radial(64)
	_caixa.anti_aliasing = true
	_caixa.corner_detail = 8


func _radial(tam: int) -> ImageTexture:
	var img = Image.new()
	img.create(tam, tam, false, Image.FORMAT_RGBA8)
	img.lock()
	var meio = (tam - 1) * 0.5
	for y in tam:
		for x in tam:
			var d = Vector2(x - meio, y - meio).length() / meio
			var a = exp(-d * d * 5.5) if d < 1.0 else 0.0
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.unlock()
	var t = ImageTexture.new()
	t.create_from_image(img, Texture.FLAG_FILTER)
	return t


# =============================================================================
#  TEXTO
# =============================================================================

## fonte pelo nome ("titulo", "forte", "texto", "leve", "rotulo") e tamanho
func f(nome: String, tam: int, contorno: int = 0) -> DynamicFont:
	var chave = "%s_%d_%d" % [nome, tam, contorno]
	if _fontes.has(chave):
		return _fontes[chave]
	var df = DynamicFont.new()
	df.font_data = _dados[nome]
	df.size = tam
	df.use_filter = true
	if nome == "rotulo":
		df.extra_spacing_char = int(max(1, tam * 0.18))
	if contorno > 0:
		df.outline_size = contorno
		df.outline_color = Color(1, 1, 1)
	_fontes[chave] = df
	return df


func larg(nome: String, s: String, tam: int) -> float:
	return f(nome, tam).get_string_size(s).x


func cap(nome: String, tam: int) -> float:
	return float(CAP[nome]) * tam


## texto com a linha de base em pos.y. alinh: -1 esquerda, 0 centro, 1 direita
func txt(ci: CanvasItem, nome: String, pos: Vector2, s: String, tam: int, k: Color, alinh: int = -1) -> void:
	var x = pos.x
	if alinh != -1:
		var w = larg(nome, s, tam)
		x -= w if alinh == 1 else w * 0.5
	ci.draw_string(f(nome, tam), Vector2(x, pos.y), s, k)


## texto centrado na vertical (pela altura das maiusculas) em pos.y
func txt_meio(ci: CanvasItem, nome: String, pos: Vector2, s: String, tam: int, k: Color, alinh: int = 0) -> void:
	txt(ci, nome, Vector2(pos.x, pos.y + cap(nome, tam) * 0.5), s, tam, k, alinh)


## texto com halo de luz (neon): o halo e a mesma letra com contorno, tingida
func neon(ci: CanvasItem, nome: String, pos: Vector2, s: String, tam: int, k: Color, halo: Color,
		alinh: int = -1, forca: float = 1.0) -> void:
	var x = pos.x
	if alinh != -1:
		var w = larg(nome, s, tam)
		x -= w if alinh == 1 else w * 0.5
	if forca > 0.0:
		# sombra colorida + sombra escura (no Godot 3 o contorno da fonte nao
		# respeita a transparencia, entao o "brilho" e feito com sombras)
		var d = max(2.0, tam * 0.045)
		ci.draw_string(f(nome, tam), Vector2(x, pos.y + d * 1.6), s, Color(0, 0, 0, 0.55 * k.a))
		ci.draw_string(f(nome, tam), Vector2(x, pos.y + d * 0.6), s, Color(halo.r * 0.6, halo.g * 0.6, halo.b * 0.6, 0.9 * k.a * min(1.0, forca)))
	ci.draw_string(f(nome, tam), Vector2(x, pos.y), s, k)


## diminui o tamanho ate o texto caber na largura
func tam_que_cabe(nome: String, s: String, tam: int, largura: float, minimo: int = 12) -> int:
	while tam > minimo and larg(nome, s, tam) > largura:
		tam -= 4
	return tam


## texto em escala (anima sem gerar fontes novas a cada quadro)
func txt_escala(ci: CanvasItem, nome: String, centro: Vector2, s: String, tam: int, k: Color, escala: float,
		halo: Color = Color(0, 0, 0, 0)) -> void:
	ci.draw_set_transform(centro, 0.0, Vector2(escala, escala))
	var base = Vector2(0, cap(nome, tam) * 0.5)
	if halo.a > 0.0:
		neon(ci, nome, base, s, tam, k, halo, 0)
	else:
		txt(ci, nome, base, s, tam, k, 0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func milhar(n: int) -> String:
	var s = str(int(abs(n)))
	var r = ""
	while s.length() > 3:
		r = "." + s.substr(s.length() - 3, 3) + r
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + r


# =============================================================================
#  PAINEIS
# =============================================================================

func caixa(ci: CanvasItem, r: Rect2, k: Color, raio: float, borda: float = 0.0, cor_borda: Color = Color(0, 0, 0, 0),
		sombra: float = 0.0, cor_sombra: Color = Color(0, 0, 0, 0)) -> void:
	# posicao e tamanho inteiros: com fracoes o Godot 3 as vezes nao consegue
	# montar os cantos arredondados (aviso "Invalid polygon data")
	r = Rect2(r.position.round(), r.size.round())
	raio = min(raio, floor(min(r.size.x, r.size.y) * 0.5))
	_caixa.bg_color = k
	_caixa.set_corner_radius_all(int(raio))
	_caixa.set_border_width_all(int(borda))
	_caixa.border_color = cor_borda
	_caixa.shadow_size = int(sombra)
	_caixa.shadow_color = cor_sombra
	ci.draw_style_box(_caixa, r)


static func com_alfa(k: Color, a: float) -> Color:
	return Color(k.r, k.g, k.b, a)


## painel de vidro escuro com filete e luz da cor de destaque em cima
func painel(ci: CanvasItem, r: Rect2, destaque: Color, brilho: float = 0.0, raio: float = 28.0, alfa: float = 1.0) -> void:
	caixa(ci, r, com_alfa(VIDRO, VIDRO.a * alfa), raio, 2, Color(1, 1, 1, 0.07 * alfa),
		10.0 + 18.0 * brilho, com_alfa(destaque, (0.12 + 0.25 * brilho) * alfa))
	var w = r.size.x - 2.0 * raio
	caixa(ci, Rect2(r.position.x + raio, r.position.y, w, 4), com_alfa(destaque, 0.95 * alfa), 2)


## pilula (chip) com texto; devolve o retangulo ocupado
func chip(ci: CanvasItem, pos: Vector2, s: String, tam: int, fundo: Color, k: Color, nome: String = "rotulo",
		alinh: int = -1, pad: float = -1.0) -> Rect2:
	if pad < 0.0:
		pad = tam * 0.85
	var w = larg(nome, s, tam) + pad * 2.0
	var h = tam * 2.0
	var x = pos.x
	if alinh == 0:
		x -= w * 0.5
	elif alinh == 1:
		x -= w
	var r = Rect2(x, pos.y, w, h)
	caixa(ci, r, fundo, h * 0.5)
	txt_meio(ci, nome, Vector2(x + w * 0.5, pos.y + h * 0.5), s, tam, k)
	return r


## barra de progresso com brilho
func barra(ci: CanvasItem, r: Rect2, frac: float, k: Color, fundo: Color = Color(1, 1, 1, 0.08)) -> void:
	var raio = r.size.y * 0.5
	caixa(ci, r, fundo, raio)
	frac = clamp(frac, 0.0, 1.0)
	if frac <= 0.0:
		return
	var w: float = max(r.size.y, r.size.x * frac)
	caixa(ci, Rect2(r.position, Vector2(w, r.size.y)), k, raio, 0, Color(0, 0, 0, 0), 8, com_alfa(k, 0.45))
	caixa(ci, Rect2(r.position + Vector2(raio * 0.6, 2), Vector2(max(0.0, w - raio * 1.2), r.size.y * 0.32)),
		Color(1, 1, 1, 0.28), r.size.y * 0.16)


## anel de progresso (0..1), comecando no topo, sentido horario
func anel(ci: CanvasItem, centro: Vector2, raio: float, esp: float, frac: float, k: Color,
		fundo: Color = Color(1, 1, 1, 0.08)) -> void:
	ci.draw_arc(centro, raio, 0.0, TAU, 64, fundo, esp, true)
	frac = clamp(frac, 0.0, 1.0)
	if frac > 0.001:
		var pts = int(max(4, 64 * frac))
		ci.draw_arc(centro, raio, -PI * 0.5, -PI * 0.5 + TAU * frac, pts, k, esp, true)
		ci.draw_circle(centro + Vector2(cos(-PI * 0.5 + TAU * frac), sin(-PI * 0.5 + TAU * frac)) * raio, esp * 0.5, k)
		ci.draw_circle(centro + Vector2(0, -raio), esp * 0.5, k)


func brilho(ci: CanvasItem, centro: Vector2, tam: Vector2, k: Color) -> void:
	ci.draw_texture_rect(tex_brilho, Rect2(centro - tam * 0.5, tam), false, k)


# =============================================================================
#  ICONES (desenhados, sem imagens)
# =============================================================================

func icone_toque(ci: CanvasItem, c: Vector2, tam: float, k: Color, t: float) -> void:
	for i in 2:
		var fr = fmod(t * 0.9 + i * 0.5, 1.0)
		ci.draw_arc(c, tam * (0.3 + 0.55 * fr), 0, TAU, 32, com_alfa(k, 0.8 * (1.0 - fr)), tam * 0.06, true)
	ci.draw_circle(c, tam * 0.24, k)
	ci.draw_circle(c, tam * 0.12, Color(1, 1, 1, 0.9))


func icone_trofeu(ci: CanvasItem, c: Vector2, tam: float, k: Color) -> void:
	var s = tam / 100.0
	var copa = PoolVector2Array()
	for i in 13:
		var a = PI * i / 12.0
		copa.append(c + Vector2(cos(a) * 30.0, -14.0 + sin(a) * 34.0) * s)
	copa.append(c + Vector2(-30, -40) * s)
	copa.append(c + Vector2(30, -40) * s)
	ci.draw_colored_polygon(copa, k)
	ci.draw_arc(c + Vector2(-30, -22) * s, 13.0 * s, PI * 0.5, PI * 1.5, 10, k, 6.0 * s, true)
	ci.draw_arc(c + Vector2(30, -22) * s, 13.0 * s, -PI * 0.5, PI * 0.5, 10, k, 6.0 * s, true)
	ci.draw_rect(Rect2(c + Vector2(-6, 18) * s, Vector2(12, 14) * s), k)
	caixa(ci, Rect2(c + Vector2(-22, 31) * s, Vector2(44, 11) * s), k, 3.0 * s)


func icone_ticket(ci: CanvasItem, c: Vector2, tam: float, k: Color, recorte: Color) -> void:
	var r = Rect2(c - Vector2(tam * 0.5, tam * 0.32), Vector2(tam, tam * 0.64))
	caixa(ci, r, k, tam * 0.1)
	ci.draw_circle(Vector2(r.position.x, c.y), tam * 0.11, recorte)
	ci.draw_circle(Vector2(r.end.x, c.y), tam * 0.11, recorte)
	var x = r.position.x + tam * 0.66
	var y = r.position.y + tam * 0.08
	while y < r.end.y - tam * 0.08:
		var y2 = min(y + tam * 0.07, r.end.y - tam * 0.08)
		if y2 - y > 0.5:   # linha de tamanho zero vira "poligono invalido" no Godot 3
			ci.draw_line(Vector2(x, y), Vector2(x, y2), recorte, max(1.5, tam * 0.04))
		y += tam * 0.12


func icone_coroa(ci: CanvasItem, c: Vector2, tam: float, k: Color) -> void:
	var s = tam / 100.0
	var p = PoolVector2Array([c + Vector2(-42, 26) * s, c + Vector2(-48, -26) * s, c + Vector2(-20, 0) * s,
		c + Vector2(0, -38) * s, c + Vector2(20, 0) * s, c + Vector2(48, -26) * s, c + Vector2(42, 26) * s])
	ci.draw_colored_polygon(p, k)
	for q in [Vector2(-48, -30), Vector2(0, -42), Vector2(48, -30)]:
		ci.draw_circle(c + q * s, 7.0 * s, k)


func icone_raio(ci: CanvasItem, c: Vector2, tam: float, k: Color) -> void:
	var s = tam / 100.0
	ci.draw_colored_polygon(PoolVector2Array([c + Vector2(8, -50) * s, c + Vector2(-26, 6) * s, c + Vector2(-2, 6) * s,
		c + Vector2(-10, 50) * s, c + Vector2(26, -8) * s, c + Vector2(2, -8) * s]), k)


func estrela(ci: CanvasItem, c: Vector2, r: float, k: Color, giro: float = 0.0) -> void:
	var p = PoolVector2Array()
	for i in 10:
		var a = -PI * 0.5 + giro + PI * i / 5.0
		p.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(p, k)


## faixas da mesa: desenho pequeno de onde tocar (n faixas, a escolhida acesa)
func icone_faixa(ci: CanvasItem, r: Rect2, faixa: int, n: int, k: Color) -> void:
	var w = (r.size.x - 4.0 * (n - 1)) / n
	for i in n:
		var q = Rect2(r.position.x + i * (w + 4.0), r.position.y, w, r.size.y)
		caixa(ci, q, k if i == faixa else Color(1, 1, 1, 0.12), 4)


# =============================================================================
#  LOGOS (imagens prontas)
# =============================================================================

func logo_linha(ci: CanvasItem, pos: Vector2, altura: float, alfa: float = 1.0) -> void:
	var sz = tex_logo_linha.get_size()
	ci.draw_texture_rect(tex_logo_linha, Rect2(pos, Vector2(sz.x * altura / sz.y, altura)), false, Color(1, 1, 1, alfa))


func logo_grande(ci: CanvasItem, pos: Vector2, largura: float, alfa: float = 1.0) -> void:
	var sz = tex_logo_grande.get_size()
	ci.draw_texture_rect(tex_logo_grande, Rect2(pos, Vector2(largura, sz.y * largura / sz.x)), false, Color(1, 1, 1, alfa))


## logo da empresa alinhado pela direita em ancora.x
func logo_empresa(ci: CanvasItem, ancora: Vector2, altura: float, alfa: float = 1.0) -> void:
	var sz = tex_logo_empresa.get_size()
	var w = sz.x * altura / sz.y
	ci.draw_texture_rect(tex_logo_empresa, Rect2(ancora.x - w, ancora.y, w, altura), false, Color(1, 1, 1, alfa))


## grade n x n achatada; cores = Array de n*n Color
func mini_mesa(ci: CanvasItem, r: Rect2, cores: Array, n: int = 12, alfa: float = 1.0) -> void:
	caixa(ci, r.grow(8), Color(0.02, 0.025, 0.045, 0.95 * alfa), 10, 2, Color(1, 1, 1, 0.08 * alfa))
	var passo = r.size.x / n
	var q = passo * 0.8
	var o = (passo - q) * 0.5
	for i in n * n:
		var k: Color = cores[i]
		ci.draw_rect(Rect2(r.position.x + (i % n) * passo + o, r.position.y + (i / n) * passo + o, q, q),
			Color(k.r, k.g, k.b, k.a * alfa))


# =============================================================================
#  CURVAS DE ANIMACAO
# =============================================================================

static func sai(x: float) -> float:          # ease out cubic
	x = clamp(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func sai_volta(x: float) -> float:    # ease out back (passa um pouco e volta)
	x = clamp(x, 0.0, 1.0)
	var c1 = 1.70158
	var c3 = c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


static func elastico(x: float) -> float:
	x = clamp(x, 0.0, 1.0)
	if x == 0.0 or x == 1.0:
		return x
	return pow(2.0, -10.0 * x) * sin((x * 10.0 - 0.75) * TAU / 3.0) + 1.0


static func clarear(k: Color, v: float) -> Color:
	return Color(lerp(k.r, 1.0, v), lerp(k.g, 1.0, v), lerp(k.b, 1.0, v), k.a)
