extends RefCounted
## GRID BLAST - "espelho" da mesa na TV.
##
## Desenha a mesa de verdade (os 144 quadrados, com as cores que estao indo
## para os LEDs) como uma placa de vidro inclinada em 3D, com moldura, luz
## vazando pelas linhas pretas e brilho em volta. Tudo em um shader leve
## (roda no Compatibility / OpenGL ES 3.0 das TV Box Mali).
##
## Giro da vista (GIRO): como a mesa aparece para quem olha a TV.
##   0 = vista de cima, linha 0 (P1/P2) no fundo da tela, coluna 0 a esquerda
##   1 = TV na torre do lado da coluna 0 (padrao do projeto): quem olha a TV
##       ve o lado de cima da mesa (P1/P2) a DIREITA e o de baixo a ESQUERDA
##   2 e 3 = as outras duas posicoes da torre
## As coordenadas "m" sao da mesa (0..1): m.x = coluna, m.y = linha.
## As coordenadas "s" sao do plano na tela (0..1): s.x esquerda->direita,
## s.y fundo->frente.

const LADO := 12
const ARO := 0.045  # largura da moldura em fracao do lado

const SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D leds : filter_nearest, repeat_disable;
uniform sampler2D leds_suave : filter_linear, repeat_disable;
uniform mat3 inv_h;
uniform int giro = 1;
uniform float opacidade = 1.0;
uniform float tempo = 0.0;
uniform vec4 cor_aro : source_color = vec4(0.133, 0.882, 1.0, 1.0);
uniform float aro = 0.045;

varying vec2 pos;

void vertex() {
	pos = VERTEX;
}

vec2 girar(vec2 s) {
	for (int i = 0; i < giro; i++) {
		s = vec2(s.y, 1.0 - s.x);
	}
	return s;
}

void fragment() {
	vec3 q = inv_h * vec3(pos, 1.0);
	vec2 s = q.xy / q.z;
	float aa = max(length(dFdx(s)), length(dFdy(s))) + 1e-5;
	vec2 dq = abs(s - 0.5) - 0.5;
	float fora = length(max(dq, 0.0)) + min(max(dq.x, dq.y), 0.0);
	vec2 m = girar(clamp(s, 0.0, 1.0));
	vec3 espalhado = pow(texture(leds_suave, m).rgb, vec3(0.6));
	vec4 res;
	if (fora > aro) {
		vec2 b = min(UV, 1.0 - UV);
		float borda_ret = smoothstep(0.0, 0.07, min(b.x, b.y));
		float g = exp(-(fora - aro) * 30.0) * borda_ret;
		vec3 luz = espalhado * 1.6 + cor_aro.rgb * 0.3;
		float forca_luz = max(luz.r, max(luz.g, luz.b));
		res = vec4(luz / max(forca_luz, 0.001), g * min(forca_luz, 1.0) * 0.55);
	} else if (fora > 0.0) {
		float u = fora / aro;
		vec3 base = mix(vec3(0.035, 0.04, 0.065), vec3(0.015, 0.017, 0.03), u);
		float filete = 1.0 - smoothstep(0.0, aa * 2.5, abs(fora - aro + aa * 1.5));
		float sombra = 1.0 - smoothstep(0.0, aro * 0.6, fora);
		vec3 c = base + cor_aro.rgb * filete * 0.9 + espalhado * 0.22 * sombra;
		float borda = 1.0 - smoothstep(-aa, aa, fora - aro);
		res = vec4(c, borda);
	} else {
		vec2 cel = m * float(12);
		vec2 id = floor(cel);
		vec2 f = cel - id - 0.5;
		vec3 led = texture(leds, (id + 0.5) / 12.0).rgb;
		vec3 led_tv = pow(led, vec3(0.6));
		float meia = 5.0 / 12.0;
		float r = 0.09;
		vec2 d = abs(f) - vec2(meia - r);
		float sd = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
		float px = aa * 12.0;
		float janela = 1.0 - smoothstep(-px, px, sd);
		float centro = exp(-dot(f, f) * 4.0);
		float forca = clamp(max(led.r, max(led.g, led.b)) * 4.0, 0.0, 1.0);
		vec3 apagado = vec3(0.05, 0.056, 0.08) * (0.8 + 0.4 * centro);
		vec3 aceso = led_tv * (0.7 + 0.45 * centro) + led_tv * led_tv * 0.45 * centro;
		vec3 vidro = mix(apagado, aceso, forca) + aceso * (1.0 - forca);
		vec3 grade = vec3(0.012, 0.014, 0.024) + espalhado * 0.2;
		vec3 c = mix(grade, vidro, janela);
		float fase = fract(tempo * 0.08) * 2.6 - 0.8;
		float faixa = s.x * 0.75 + s.y * 0.45 - fase;
		c += vec3(0.6, 0.8, 1.0) * exp(-faixa * faixa * 90.0) * 0.07;
		c *= mix(0.82, 1.0, s.y);
		res = vec4(c, 1.0);
	}
	COLOR = vec4(res.rgb, res.a * opacidade);
}
"""

var giro := 1
var no: Node2D
var material := ShaderMaterial.new()
var textura: ImageTexture
var _img: Image
var _bytes := PackedByteArray()
var _h := Basis()        # plano (s) -> tela
var _h_inv := Basis()    # tela -> plano (s)
var area := Rect2()      # retangulo da tela coberto (com a margem do brilho)
var cantos := PackedVector2Array()  # fundo-esq, fundo-dir, frente-dir, frente-esq
var opacidade := 1.0
var visivel := false


func _init(g: int) -> void:
	giro = posmod(g, 4)
	var sh := Shader.new()
	sh.code = SHADER
	material.shader = sh
	_bytes.resize(LADO * LADO * 4)
	_img = Image.create_from_data(LADO, LADO, false, Image.FORMAT_RGBA8, _bytes)
	textura = ImageTexture.create_from_image(_img)
	material.set_shader_parameter("leds", textura)
	material.set_shader_parameter("leds_suave", textura)
	material.set_shader_parameter("giro", giro)
	material.set_shader_parameter("aro", ARO)


func ligar(n: Node2D) -> void:
	no = n
	no.material = material
	no.draw.connect(_desenhar)


## Posiciona a placa: centro na tela, largura do lado da frente e do fundo, altura
func definir(centro: Vector2, larg_frente: float, larg_fundo: float, altura: float) -> void:
	var y0 := centro.y - altura * 0.5
	var y1 := centro.y + altura * 0.5
	cantos = PackedVector2Array([
		Vector2(centro.x - larg_fundo * 0.5, y0), Vector2(centro.x + larg_fundo * 0.5, y0),
		Vector2(centro.x + larg_frente * 0.5, y1), Vector2(centro.x - larg_frente * 0.5, y1)])
	_h = _homografia(cantos)
	_h_inv = _h.inverse()
	material.set_shader_parameter("inv_h", _h_inv)
	var margem := 90.0
	var x0 := minf(cantos[0].x, cantos[3].x) - margem
	var x1 := maxf(cantos[1].x, cantos[2].x) + margem
	area = Rect2(x0, y0 - margem, x1 - x0, y1 - y0 + 2.0 * margem)


## Unit square -> quadrilatero (Heckbert). Colunas da Basis = colunas da matriz.
func _homografia(q: PackedVector2Array) -> Basis:
	var x0 := q[0].x
	var y0 := q[0].y
	var x1 := q[1].x
	var y1 := q[1].y
	var x2 := q[2].x
	var y2 := q[2].y
	var x3 := q[3].x
	var y3 := q[3].y
	var dx1 := x1 - x2
	var dx2 := x3 - x2
	var dx3 := x0 - x1 + x2 - x3
	var dy1 := y1 - y2
	var dy2 := y3 - y2
	var dy3 := y0 - y1 + y2 - y3
	var g := 0.0
	var h := 0.0
	var det := dx1 * dy2 - dx2 * dy1
	if absf(det) > 1e-9:
		g = (dx3 * dy2 - dx2 * dy3) / det
		h = (dx1 * dy3 - dx3 * dy1) / det
	var a := x1 - x0 + g * x1
	var b := x3 - x0 + h * x3
	var d := y1 - y0 + g * y1
	var e := y3 - y0 + h * y3
	return Basis(Vector3(a, d, g), Vector3(b, e, h), Vector3(x0, y0, 1.0))


func atualizar(cores: PackedColorArray, t: float) -> void:
	var k := 0
	for c in cores:
		_bytes[k] = clampi(int(c.r * 255.0), 0, 255)
		_bytes[k + 1] = clampi(int(c.g * 255.0), 0, 255)
		_bytes[k + 2] = clampi(int(c.b * 255.0), 0, 255)
		_bytes[k + 3] = 255
		k += 4
	_img.set_data(LADO, LADO, false, Image.FORMAT_RGBA8, _bytes)
	textura.update(_img)
	material.set_shader_parameter("tempo", t)
	material.set_shader_parameter("opacidade", opacidade)
	if no:
		no.visible = visivel and opacidade > 0.01
		no.queue_redraw()


func _desenhar() -> void:
	no.draw_texture_rect(textura, area, false)


# ---- conversoes ----------------------------------------------------------------

## plano s (0..1) -> mesa m (0..1)
func mesa_de_s(s: Vector2) -> Vector2:
	for i in giro:
		s = Vector2(s.y, 1.0 - s.x)
	return s


## mesa m (0..1) -> plano s (0..1)
func s_de_mesa(m: Vector2) -> Vector2:
	for i in giro:
		m = Vector2(1.0 - m.y, m.x)
	return m


func tela_de_s(s: Vector2) -> Vector2:
	var v := _h * Vector3(s.x, s.y, 1.0)
	return Vector2(v.x / v.z, v.y / v.z)


## centro de uma celula (0..143) na tela
func tela_da_celula(c: int) -> Vector2:
	return tela_de_mesa(Vector2((c % LADO + 0.5) / LADO, (c / LADO + 0.5) / LADO))


func tela_de_mesa(m: Vector2) -> Vector2:
	return tela_de_s(s_de_mesa(m))


func s_da_tela(p: Vector2) -> Vector2:
	var v := _h_inv * Vector3(p.x, p.y, 1.0)
	return Vector2(v.x / v.z, v.y / v.z)


## celula sob um ponto da tela (-1 = fora da mesa)
func celula_em(p: Vector2) -> int:
	if not visivel:
		return -1
	var s := s_da_tela(p)
	if s.x < 0.0 or s.x >= 1.0 or s.y < 0.0 or s.y >= 1.0:
		return -1
	var m := mesa_de_s(s)
	return clampi(int(m.y * LADO), 0, LADO - 1) * LADO + clampi(int(m.x * LADO), 0, LADO - 1)


## os 4 cantos externos da moldura (para desenhar a espessura da placa)
func cantos_moldura() -> PackedVector2Array:
	return PackedVector2Array([tela_de_s(Vector2(-ARO, -ARO)), tela_de_s(Vector2(1.0 + ARO, -ARO)),
		tela_de_s(Vector2(1.0 + ARO, 1.0 + ARO)), tela_de_s(Vector2(-ARO, 1.0 + ARO))])
