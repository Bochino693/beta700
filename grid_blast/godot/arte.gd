extends RefCounted
## GRID BLAST - kit visual da TV: fontes, cores, texturas geradas por codigo,
## logos, icones, paineis de vidro e curvas de animacao.
##
## Nada aqui depende de arquivos de imagem: as texturas (brilhos, vinheta,
## granulado, grade de pontos) sao geradas na hora, ao abrir o jogo.
## Unica imagem opcional: res://arte/logo_empresa.png (veja arte/LEIAME.txt).

# ---- cores ---------------------------------------------------------------------
const FUNDO := Color("#05070E")
const FUNDO2 := Color("#0A0F1F")
const VIDRO := Color(0.055, 0.075, 0.14, 0.78)
const LINHA := Color(1, 1, 1, 0.09)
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
const DEGRADE := Color(1, 0, 1)  # cor-sinal: o shader do logo pinta com o degrade ciano->rosa

const LOGO_EMPRESA := "res://arte/logo_empresa.png"

# ---- fontes ----------------------------------------------------------------------
var titulo: FontFile      # Unbounded Black: logo, placares, numeros grandes
var forte: FontFile       # Unbounded Bold: titulos menores
var texto: FontFile       # Sora SemiBold: textos
var leve: FontFile        # Sora Regular
var rotulo: FontVariation # Sora ExtraBold espacado: rotulos em caixa alta

# ---- texturas ------------------------------------------------------------------
var tex_brilho: ImageTexture     # bola de luz (gaussiana)
var tex_anel: ImageTexture       # anel de luz
var tex_topo: ImageTexture       # luz vindo de cima (dentro dos paineis)
var tex_vinheta: ImageTexture
var tex_granulado: ImageTexture
var tex_pontos: ImageTexture     # grade de pontos do fundo
var tex_raio: ImageTexture       # faixa de luz horizontal
var tex_logo_empresa: Texture2D = null

var _caixa := StyleBoxFlat.new()
var sh_logo: Shader


func _init() -> void:
	titulo = load("res://fontes/Unbounded-Black.ttf")
	forte = load("res://fontes/Unbounded-Bold.ttf")
	texto = load("res://fontes/Sora-SemiBold.ttf")
	leve = load("res://fontes/Sora-Regular.ttf")
	var eb: FontFile = load("res://fontes/Sora-ExtraBold.ttf")
	rotulo = FontVariation.new()
	rotulo.base_font = eb
	rotulo.spacing_glyph = 3
	for f in [titulo, forte]:
		f.set_meta("cap", 0.75)
	for f in [texto, leve, eb]:
		f.set_meta("cap", 0.73)
	rotulo.set_meta("cap", 0.73)
	_gerar_texturas()
	if ResourceLoader.exists(LOGO_EMPRESA):
		tex_logo_empresa = load(LOGO_EMPRESA)
	sh_logo = Shader.new()
	sh_logo.code = SHADER_LOGO


const SHADER_LOGO := """
shader_type canvas_item;
uniform vec4 cor_a : source_color = vec4(0.133, 0.882, 1.0, 1.0);
uniform vec4 cor_b : source_color = vec4(1.0, 0.243, 0.647, 1.0);
uniform vec2 faixa = vec2(0.0, 1920.0);
uniform float brilho = -2.0;
varying vec2 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec4 c = COLOR;
	float u = clamp((p.x - faixa.x) / max(faixa.y - faixa.x, 1.0), 0.0, 1.0);
	bool grad = c.r > 0.97 && c.g < 0.03 && c.b > 0.97;
	vec3 rgb = grad ? mix(cor_a.rgb, cor_b.rgb, smoothstep(0.0, 1.0, u)) : c.rgb;
	float k = (p.x - faixa.x) / max(faixa.y - faixa.x, 1.0) - brilho + p.y * 0.0012;
	rgb += vec3(1.0) * exp(-k * k * 220.0) * 0.55;
	COLOR = vec4(rgb, c.a);
}
"""


# =============================================================================
#  TEXTURAS GERADAS
# =============================================================================

func _gerar_texturas() -> void:
	tex_brilho = _radial(128, func(d: float) -> float: return exp(-d * d * 5.5))
	tex_anel = _radial(128, func(d: float) -> float: return exp(-pow((d - 0.72) * 9.0, 2.0)))
	tex_vinheta = _radial(256, func(d: float) -> float: return clampf(pow(d / 1.25, 2.4), 0.0, 1.0) * 0.85, true)
	# luz de cima dentro dos paineis
	var img := Image.create(128, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 128:
			var lado := pow(sin(PI * (x + 0.5) / 128.0), 0.7)
			var a := pow(1.0 - y / 63.0, 2.2) * lado
			img.set_pixel(x, y, Color(1, 1, 1, a))
	tex_topo = ImageTexture.create_from_image(img)
	# faixa horizontal (raio de luz)
	img = Image.create(256, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 256:
			var u := (x + 0.5) / 256.0
			var v := (y + 0.5) / 16.0
			var a := pow(sin(PI * u), 1.5) * exp(-pow((v - 0.5) * 5.0, 2.0))
			img.set_pixel(x, y, Color(1, 1, 1, a))
	tex_raio = ImageTexture.create_from_image(img)
	# granulado
	img = Image.create(256, 256, false, Image.FORMAT_LA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in 256:
		for x in 256:
			img.set_pixel(x, y, Color(1, 1, 1, rng.randf()))
	tex_granulado = ImageTexture.create_from_image(img)
	# grade de pontos (um ponto por ladrilho de 48 px)
	img = Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	for y in 5:
		for x in 5:
			var d := Vector2(x - 2, y - 2).length()
			img.set_pixel(22 + x, 22 + y, Color(1, 1, 1, clampf(1.6 - d, 0.0, 1.0)))
	tex_pontos = ImageTexture.create_from_image(img)


func _radial(tam: int, curva: Callable, invertido: bool = false) -> ImageTexture:
	var img := Image.create(tam, tam, false, Image.FORMAT_RGBA8)
	var meio := (tam - 1) * 0.5
	for y in tam:
		for x in tam:
			var d := Vector2(x - meio, y - meio).length() / meio
			var a: float = curva.call(d)
			if not invertido:
				a = a if d < 1.0 else 0.0
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


# =============================================================================
#  TEXTO
# =============================================================================

func larg(f: Font, s: String, tam: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x


func cap(f: Font, tam: int) -> float:
	return float(f.get_meta("cap", 0.73)) * tam


## texto com a linha de base em pos.y. alinh: -1 esquerda, 0 centro, 1 direita (em relacao a pos.x)
func txt(ci: CanvasItem, f: Font, pos: Vector2, s: String, tam: int, cor: Color, alinh: int = -1) -> void:
	var x := pos.x
	if alinh != -1:
		var w := larg(f, s, tam)
		x -= w if alinh == 1 else w * 0.5
	ci.draw_string(f, Vector2(x, pos.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


## texto centrado na vertical (pela altura das maiusculas) em pos.y
func txt_meio(ci: CanvasItem, f: Font, pos: Vector2, s: String, tam: int, cor: Color, alinh: int = 0) -> void:
	txt(ci, f, Vector2(pos.x, pos.y + cap(f, tam) * 0.5), s, tam, cor, alinh)


## texto com halo de luz (neon)
func neon(ci: CanvasItem, f: Font, pos: Vector2, s: String, tam: int, cor: Color, halo: Color,
		alinh: int = -1, forca: float = 1.0) -> void:
	var x := pos.x
	if alinh != -1:
		var w := larg(f, s, tam)
		x -= w if alinh == 1 else w * 0.5
	var p := Vector2(x, pos.y)
	if forca > 0.0:
		var o1 := maxi(4, int(tam * 0.2))
		var o2 := maxi(2, int(tam * 0.09))
		ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, o1, Color(halo, halo.a * 0.07 * forca))
		ci.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, o2, Color(halo, halo.a * 0.18 * forca))
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


## texto que cabe na largura: diminui o tamanho ate caber
func tam_que_cabe(f: Font, s: String, tam: int, largura: float, minimo: int = 12) -> int:
	while tam > minimo and larg(f, s, tam) > largura:
		tam -= 2
	return tam


## texto em escala (para animar sem gerar fontes novas a cada quadro)
func txt_escala(ci: CanvasItem, f: Font, centro: Vector2, s: String, tam: int, cor: Color, escala: float,
		halo: Color = Color(0, 0, 0, 0)) -> void:
	ci.draw_set_transform(centro, 0.0, Vector2(escala, escala))
	var base := Vector2(0, cap(f, tam) * 0.5)
	if halo.a > 0.0:
		neon(ci, f, base, s, tam, cor, halo, 0)
	else:
		txt(ci, f, base, s, tam, cor, 0)
	ci.draw_set_transform(Vector2.ZERO)


static func milhar(n: int) -> String:
	var s := str(absi(n))
	var r := ""
	while s.length() > 3:
		r = "." + s.substr(s.length() - 3) + r
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + r


# =============================================================================
#  PAINEIS
# =============================================================================

func caixa(ci: CanvasItem, r: Rect2, cor: Color, raio: float, borda: float = 0.0, cor_borda: Color = Color(0, 0, 0, 0),
		sombra: float = 0.0, cor_sombra: Color = Color(0, 0, 0, 0)) -> void:
	_caixa.bg_color = cor
	_caixa.set_corner_radius_all(int(raio))
	_caixa.set_border_width_all(int(borda))
	_caixa.border_color = cor_borda
	_caixa.shadow_size = int(sombra)
	_caixa.shadow_color = cor_sombra
	_caixa.shadow_offset = Vector2.ZERO
	_caixa.anti_aliasing = true
	_caixa.corner_detail = 10
	ci.draw_style_box(_caixa, r)


## painel de vidro escuro com luz da cor de destaque vindo de cima
func painel(ci: CanvasItem, r: Rect2, destaque: Color, brilho: float = 0.0, raio: float = 30.0, alfa: float = 1.0) -> void:
	if brilho > 0.0:
		caixa(ci, r, Color(0, 0, 0, 0), raio, 0, Color(0, 0, 0, 0), 26.0 + 30.0 * brilho, Color(destaque, 0.22 * brilho * alfa))
	caixa(ci, r, Color(VIDRO, VIDRO.a * alfa), raio, 2, Color(1, 1, 1, 0.07 * alfa))
	if destaque.a > 0.0:
		var alt := minf(r.size.y * 0.55, 220.0)
		ci.draw_texture_rect(tex_topo, Rect2(r.position + Vector2(raio * 0.4, 2), Vector2(r.size.x - raio * 0.8, alt)), false,
			Color(destaque, (0.13 + 0.12 * brilho) * alfa))
		var w := r.size.x - 2.0 * raio
		ci.draw_texture_rect(tex_raio, Rect2(r.position.x + raio, r.position.y - 3, w, 8), false, Color(destaque, 0.95 * alfa))


## pilula (chip) com texto
func chip(ci: CanvasItem, pos: Vector2, s: String, tam: int, cor_fundo: Color, cor_texto: Color, f: Font = null,
		alinh: int = -1, pad: float = -1.0) -> Rect2:
	if f == null:
		f = rotulo
	if pad < 0.0:
		pad = tam * 0.85
	var w := larg(f, s, tam) + pad * 2.0
	var h := tam * 2.0
	var x := pos.x
	if alinh == 0:
		x -= w * 0.5
	elif alinh == 1:
		x -= w
	var r := Rect2(x, pos.y, w, h)
	caixa(ci, r, cor_fundo, h * 0.5)
	txt_meio(ci, f, Vector2(r.position.x + w * 0.5 + (1.5 if f == rotulo else 0.0), r.position.y + h * 0.5), s, tam, cor_texto)
	return r


## barra de progresso com brilho
func barra(ci: CanvasItem, r: Rect2, frac: float, cor: Color, fundo: Color = Color(1, 1, 1, 0.07)) -> void:
	var raio := r.size.y * 0.5
	caixa(ci, r, fundo, raio)
	frac = clampf(frac, 0.0, 1.0)
	if frac <= 0.0:
		return
	var w := maxf(r.size.y, r.size.x * frac)
	var rf := Rect2(r.position, Vector2(w, r.size.y))
	caixa(ci, rf, cor, raio, 0, Color(0, 0, 0, 0), 14, Color(cor, 0.45))
	caixa(ci, Rect2(rf.position + Vector2(raio * 0.6, 2), Vector2(maxf(0.0, w - raio * 1.2), r.size.y * 0.32)),
		Color(1, 1, 1, 0.28), r.size.y * 0.16)


## anel de progresso (0..1), comecando no topo, sentido horario
func anel(ci: CanvasItem, centro: Vector2, raio: float, esp: float, frac: float, cor: Color,
		fundo: Color = Color(1, 1, 1, 0.08)) -> void:
	ci.draw_arc(centro, raio, 0.0, TAU, 72, fundo, esp, true)
	frac = clampf(frac, 0.0, 1.0)
	if frac > 0.001:
		var pts := maxi(4, int(72 * frac))
		ci.draw_arc(centro, raio, -PI * 0.5, -PI * 0.5 + TAU * frac, pts, cor, esp, true)
		var ponta := centro + Vector2.from_angle(-PI * 0.5 + TAU * frac) * raio
		ci.draw_circle(ponta, esp * 0.5, cor)
		ci.draw_circle(centro + Vector2(0, -raio), esp * 0.5, cor)


# =============================================================================
#  ICONES (desenhados, sem imagens)
# =============================================================================

func icone_toque(ci: CanvasItem, c: Vector2, tam: float, cor: Color, t: float) -> void:
	for k in 2:
		var f := fmod(t * 0.9 + k * 0.5, 1.0)
		ci.draw_arc(c, tam * (0.3 + 0.55 * f), 0, TAU, 40, Color(cor, 0.8 * (1.0 - f)), tam * 0.06, true)
	ci.draw_circle(c, tam * 0.24, cor)
	ci.draw_circle(c, tam * 0.12, Color(1, 1, 1, 0.9))


func icone_trofeu(ci: CanvasItem, c: Vector2, tam: float, cor: Color) -> void:
	var s := tam / 100.0
	var copa := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0
		copa.append(c + Vector2(cos(a) * 30.0, -14.0 + sin(a) * 34.0) * s)
	copa.append(c + Vector2(-30, -40) * s)
	copa.append(c + Vector2(30, -40) * s)
	ci.draw_colored_polygon(copa, cor)
	ci.draw_arc(c + Vector2(-30, -22) * s, 13.0 * s, PI * 0.5, PI * 1.5, 12, cor, 6.0 * s, true)
	ci.draw_arc(c + Vector2(30, -22) * s, 13.0 * s, -PI * 0.5, PI * 0.5, 12, cor, 6.0 * s, true)
	ci.draw_rect(Rect2(c + Vector2(-6, 18) * s, Vector2(12, 14) * s), cor)
	caixa(ci, Rect2(c + Vector2(-22, 31) * s, Vector2(44, 11) * s), cor, 3.0 * s)


func icone_ticket(ci: CanvasItem, c: Vector2, tam: float, cor: Color, recorte: Color) -> void:
	var r := Rect2(c - Vector2(tam * 0.5, tam * 0.32), Vector2(tam, tam * 0.64))
	caixa(ci, r, cor, tam * 0.1)
	ci.draw_circle(Vector2(r.position.x, c.y), tam * 0.11, recorte)
	ci.draw_circle(Vector2(r.end.x, c.y), tam * 0.11, recorte)
	var x := r.position.x + tam * 0.66
	var y := r.position.y + tam * 0.08
	while y < r.end.y - tam * 0.08:
		ci.draw_line(Vector2(x, y), Vector2(x, minf(y + tam * 0.07, r.end.y - tam * 0.08)), recorte, maxf(1.5, tam * 0.04))
		y += tam * 0.12


func icone_coroa(ci: CanvasItem, c: Vector2, tam: float, cor: Color) -> void:
	var s := tam / 100.0
	var p := PackedVector2Array([c + Vector2(-42, 26) * s, c + Vector2(-48, -26) * s, c + Vector2(-20, 0) * s,
		c + Vector2(0, -38) * s, c + Vector2(20, 0) * s, c + Vector2(48, -26) * s, c + Vector2(42, 26) * s])
	ci.draw_colored_polygon(p, cor)
	for q in [Vector2(-48, -30), Vector2(0, -42), Vector2(48, -30)]:
		ci.draw_circle(c + q * s, 7.0 * s, cor)


func icone_raio(ci: CanvasItem, c: Vector2, tam: float, cor: Color) -> void:
	var s := tam / 100.0
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(8, -50) * s, c + Vector2(-26, 6) * s, c + Vector2(-2, 6) * s,
		c + Vector2(-10, 50) * s, c + Vector2(26, -8) * s, c + Vector2(2, -8) * s]), cor)


func estrela(ci: CanvasItem, c: Vector2, r: float, cor: Color, giro: float = 0.0) -> void:
	var p := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + giro + PI * i / 5.0
		p.append(c + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.45))
	ci.draw_colored_polygon(p, cor)


## faixas da mesa (1, 2, 3): desenho pequeno de onde tocar
func icone_faixa(ci: CanvasItem, r: Rect2, faixa: int, cor: Color) -> void:
	var w := (r.size.x - 8.0) / 3.0
	for i in 3:
		var q := Rect2(r.position.x + i * (w + 4.0), r.position.y, w, r.size.y)
		caixa(ci, q, cor if i == faixa else Color(1, 1, 1, 0.12), 4)


# =============================================================================
#  LOGOS
# =============================================================================

## simbolo do GRID BLAST: grade 3x3 com o quadrado do meio "explodindo"
func marca(ci: CanvasItem, pos: Vector2, tam: float, t: float, alfa: float = 1.0) -> void:
	var gap := tam * 0.09
	var q := (tam - 2.0 * gap) / 3.0
	var cores := [CIANO, AZUL, VIOLETA, AZUL, Color.WHITE, ROSA, VIOLETA, ROSA, CIANO]
	for i in 9:
		var x := i % 3
		var y := i / 3
		var r := Rect2(pos + Vector2(x, y) * (q + gap), Vector2(q, q))
		var k: Color = cores[i]
		var pulso := 0.75 + 0.25 * sin(t * 3.0 - (absi(x - 1) + absi(y - 1)) * 1.3)
		if i == 4:
			caixa(ci, r, Color(1, 1, 1, alfa), q * 0.28, 0, Color(0, 0, 0, 0), q * 0.9, Color(ROSA, 0.55 * alfa))
		else:
			caixa(ci, r, Color(k.r * pulso, k.g * pulso, k.b * pulso, alfa), q * 0.28)


## logo em linha: [marca] GRID BLAST. Devolve a largura e guarda onde ficou o BLAST
var faixa_blast := Vector2(0, 1)


func logo_linha(ci: CanvasItem, pos: Vector2, altura: float, t: float, alfa: float = 1.0) -> float:
	marca(ci, pos, altura, t, alfa)
	var tam := int(altura * 0.62)
	var base := pos.y + altura * 0.5 + cap(titulo, tam) * 0.5
	var x := pos.x + altura * 1.28
	txt(ci, titulo, Vector2(x, base), "GRID", tam, Color(TEXTO, alfa))
	x += larg(titulo, "GRID ", tam)
	var wb := larg(titulo, "BLAST", tam)
	faixa_blast = Vector2(x, x + wb)
	txt(ci, titulo, Vector2(x, base), "BLAST", tam, Color(DEGRADE, alfa))
	return x + wb - pos.x


## logo grande, em duas linhas (vitrine)
func logo_grande(ci: CanvasItem, pos: Vector2, tam: int, t: float, alfa: float = 1.0) -> void:
	var base1 := pos.y + cap(titulo, tam)
	var base2 := base1 + tam * 1.02
	neon(ci, titulo, Vector2(pos.x, base1), "GRID", tam, Color(TEXTO, alfa), Color(CIANO, alfa), -1, 0.8)
	var wb := larg(titulo, "BLAST", tam)
	faixa_blast = Vector2(pos.x, pos.x + wb)
	ci.draw_string_outline(titulo, Vector2(pos.x, base2), "BLAST", HORIZONTAL_ALIGNMENT_LEFT, -1, tam, int(tam * 0.2),
		Color(ROSA, 0.07 * alfa))
	ci.draw_string_outline(titulo, Vector2(pos.x, base2), "BLAST", HORIZONTAL_ALIGNMENT_LEFT, -1, tam, int(tam * 0.08),
		Color(VIOLETA, 0.2 * alfa))
	txt(ci, titulo, Vector2(pos.x, base2), "BLAST", tam, Color(DEGRADE, alfa))


## logo da empresa (imagem em res://arte/logo_empresa.png, ou o letreiro desenhado)
## ancora = canto de referencia; dir = true alinha pela direita
func logo_empresa(ci: CanvasItem, ancora: Vector2, altura: float, dir: bool, alfa: float = 1.0) -> float:
	if tex_logo_empresa != null:
		var sz := tex_logo_empresa.get_size()
		var w := sz.x * altura / sz.y
		var x := ancora.x - w if dir else ancora.x
		ci.draw_texture_rect(tex_logo_empresa, Rect2(x, ancora.y, w, altura), false, Color(1, 1, 1, alfa))
		return w
	var tam := int(altura * 0.42)
	var selo := altura
	var w_txt := larg(titulo, "LAZER", tam) + larg(titulo, " & ", tam) + larg(titulo, "SPORT", tam)
	var w_total := selo + altura * 0.32 + w_txt
	var x0 := ancora.x - w_total if dir else ancora.x
	# selo: circulo com anel em degrade e "L&S"
	var c := Vector2(x0 + selo * 0.5, ancora.y + altura * 0.5)
	ci.draw_circle(c, selo * 0.5, Color(FUNDO2, alfa))
	ci.draw_arc(c, selo * 0.46, 0, TAU, 48, Color(DEGRADE, alfa), selo * 0.07, true)
	var tl := int(selo * 0.3)
	txt_meio(ci, titulo, c + Vector2(0, 0), "L&S", tl, Color(TEXTO, alfa))
	var base := ancora.y + altura * 0.5 + cap(titulo, tam) * 0.5
	var x := x0 + selo + altura * 0.32
	txt(ci, titulo, Vector2(x, base), "LAZER", tam, Color(TEXTO, alfa))
	x += larg(titulo, "LAZER", tam)
	txt(ci, titulo, Vector2(x, base), " & ", tam, Color(ROSA, alfa))
	x += larg(titulo, " & ", tam)
	txt(ci, titulo, Vector2(x, base), "SPORT", tam, Color(TEXTO, alfa))
	return w_total


# =============================================================================
#  MESA EM MINIATURA (cartoes dos menus)
# =============================================================================

## grade 12x12 achatada; cor_de(c) devolve a cor da celula c (0..143) e
## mapa(s) converte a posicao na miniatura para a celula (para usar o giro)
func mini_mesa(ci: CanvasItem, r: Rect2, cor_de: Callable, n: int = 12) -> void:
	caixa(ci, r.grow(8), Color(0.02, 0.025, 0.045, 0.95), 10, 2, Color(1, 1, 1, 0.08))
	var passo := r.size.x / n
	var q := passo * 0.8
	for i in n * n:
		var x := i % n
		var y := i / n
		var k: Color = cor_de.call(i)
		var rr := Rect2(r.position + Vector2(x, y) * passo + Vector2((passo - q) * 0.5, (passo - q) * 0.5), Vector2(q, q))
		ci.draw_rect(rr, k)


# =============================================================================
#  CURVAS DE ANIMACAO
# =============================================================================

static func sai(x: float) -> float:          # ease out cubic
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func sai_volta(x: float) -> float:    # ease out back (passa um pouco e volta)
	x = clampf(x, 0.0, 1.0)
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)


static func elastico(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	if x == 0.0 or x == 1.0:
		return x
	return pow(2.0, -10.0 * x) * sin((x * 10.0 - 0.75) * TAU / 3.0) + 1.0


static func vai_e_volta(x: float) -> float:  # ease in-out
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func clarear(c: Color, v: float) -> Color:
	return Color(lerpf(c.r, 1.0, v), lerpf(c.g, 1.0, v), lerpf(c.b, 1.0, v), c.a)


static func escurecer(c: Color, v: float) -> Color:
	return Color(c.r * (1.0 - v), c.g * (1.0 - v), c.b * (1.0 - v), c.a)
