from PIL import Image, ImageDraw, ImageFont
import sys
F = '/home/user/beta700/grid_blast/godot/fontes/'
S = 2
W, H = 1600*S, 1000*S
im = Image.new('RGB', (W, H), (14, 16, 28))
d = ImageDraw.Draw(im)
def f(n, t): return ImageFont.truetype(F + n, t*S)
tit, forte, txt, leve = f('Unbounded-Black.ttf', 40), f('Sora-ExtraBold.ttf', 26), f('Sora-SemiBold.ttf', 22), f('Sora-Regular.ttf', 19)
def P(*v): return [x*S for x in v]
d.text(P(60, 40), "MESA DE TESTE 3 x 3", font=tit, fill=(255, 255, 255))
d.text(P(60, 100), "so o ESP32 + fita de cobre + 9 LEDs WS2812B  (sem MPR121, sem multiplexador)", font=txt, fill=(150, 200, 255))

# ---- pads
pinos = [4, 2, 15, 13, 12, 14, 27, 33, 32]
cores = [(255,90,90),(255,170,60),(250,230,70),(120,230,90),(60,220,200),(70,160,255),(140,110,255),(230,100,240),(255,120,170)]
X0, Y0, L, G = 80, 190, 150, 42
centros = []
for q in range(9):
    l, c = divmod(q, 3)
    x, y = X0 + c*(L+G), Y0 + l*(L+G)
    d.rounded_rectangle(P(x, y, x+L, y+L), radius=14*S, fill=(40, 36, 44), outline=(90, 90, 110), width=2*S)
    d.rounded_rectangle(P(x+18, y+18, x+L-18, y+L-18), radius=8*S, fill=(196, 112, 52), outline=(240, 160, 90), width=2*S)
    d.text(P(x+L/2, y+L/2-6), str(q+1), font=forte, fill=(255, 245, 230), anchor='mm')
    d.text(P(x+L/2, y+L/2+26), "GPIO%d" % pinos[q], font=leve, fill=(255, 230, 200), anchor='mm')
    d.text(P(x+L/2, y+L/2-34), "LED %d" % (l*3 + (2-c if l == 1 else c)), font=f('Sora-SemiBold.ttf', 14), fill=(255, 225, 190), anchor='mm')
    centros.append((x+L/2, y+L-18, y+L+10+(2-c)*10))
d.text(P(X0, Y0+3*(L+G)+10), "cobre (ou papel aluminio) ~5 x 5 cm, com um furo de ~2 cm\nno meio para a luz passar; LED embaixo do furo, papel por cima", font=leve, fill=(200, 200, 210))

# ---- ESP32
EX, EY, EW, EH = 1000, 180, 240, 640
d.rounded_rectangle(P(EX, EY, EX+EW, EY+EH), radius=16*S, fill=(20, 60, 110), outline=(120, 180, 255), width=3*S)
d.rectangle(P(EX+70, EY+20, EX+170, EY+120), fill=(170, 175, 185))
d.text(P(EX+120, EY+70), "ESP32", font=forte, fill=(20, 30, 50), anchor='mm')
d.text(P(EX+120, EY+EH-30), "DevKit (USB)", font=leve, fill=(200, 220, 255), anchor='mm')
# pinos a esquerda
ordem = [4, 2, 15, 13, 12, 14, 27, 33, 32]
py = {}
for i, p in enumerate(ordem):
    y = EY + 160 + i*42
    py[p] = y
    d.ellipse(P(EX-8, y-8, EX+8, y+8), fill=(230, 200, 80))
    d.text(P(EX+16, y), "GPIO%d  T" % p, font=leve, fill=(255, 255, 255), anchor='lm')
# fios pads -> pinos
for q, (cx, cy, gy) in enumerate(centros):
    p = pinos[q]
    y = py[p]
    xm = 660 + q*34
    d.line(P(cx, cy, cx, gy, xm, gy, xm, y, EX, y), fill=cores[q], width=4*S, joint='curve')
    d.ellipse(P(cx-6, cy-6, cx+6, cy+6), fill=cores[q])
# pinos a direita
dir_ = [("VIN (5V)", (255, 80, 80)), ("GND", (200, 200, 200)), ("GPIO25", (90, 230, 120))]
for i, (n, cor) in enumerate(dir_):
    y = EY + 200 + i*70
    d.ellipse(P(EX+EW-8, y-8, EX+EW+8, y+8), fill=(230, 200, 80))
    d.text(P(EX+EW-16, y), n, font=leve, fill=(255, 255, 255), anchor='rm')
    d.line(P(EX+EW, y, 1360, y), fill=cor, width=5*S)
# fita LED
LX, LY = 1360, 330
d.rounded_rectangle(P(LX, LY-40, LX+190, LY+200), radius=10*S, fill=(30, 30, 36), outline=(160, 160, 170), width=2*S)
for i, (n, cor) in enumerate([("5V", (255, 80, 80)), ("GND", (200, 200, 200)), ("DIN", (90, 230, 120))]):
    y = EY + 200 + i*70
    d.text(P(LX+14, y), n, font=txt, fill=cor, anchor='lm')
for i in range(3):
    d.rectangle(P(LX+110, LY-20+i*70, LX+150, LY+20+i*70), fill=(250, 250, 240))
d.text(P(LX+95, LY+230), "fita WS2812B\n9 LEDs", font=leve, fill=(220, 220, 230), anchor='ma', align='center')

# notas
notas = ["Placa: ESP32 Dev Module · biblioteca FastLED · Monitor Serial 115200",
         "Ligou: espere 2 s sem a mao em cima (calibra). Toque em qualquer quadrado para jogar.",
         "Se a gravacao falhar: solte o fio do GPIO12 (e do GPIO2) so durante o upload.",
         "Toque fantasma? digite  d  no Monitor Serial, veja os valores e suba SENSIBILIDADE no codigo."]
for i, n in enumerate(notas):
    d.text(P(60, 860 + i*30), "• " + n, font=leve, fill=(210, 215, 230))
im = im.resize((W//S, H//S), Image.LANCZOS)
im.save(sys.argv[1])
