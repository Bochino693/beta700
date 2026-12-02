#!/usr/bin/env python3
"""GRID BLAST - video demonstrativo da montagem da mesa (animacao).

    python3 gerar_video_montagem.py saida.mp4

Mostra cada camada da mesa entrando no seu lugar (vista explodida) e depois
a logica: toque -> cobre -> MPR121 -> TCA9548A -> ESP32 -> Wi-Fi -> TV Box,
e o caminho de volta das cores ate os LEDs. Desenho simplificado (fora de
escala na altura) feito com Pillow; o ffmpeg junta os quadros em MP4.
"""
import math
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

W, H = 1280, 720
SS = 2                    # desenha em 2x e reduz (bordas suaves)
FPS = 30
AQUI = os.path.dirname(os.path.abspath(__file__))
FONTES = os.path.join(AQUI, "..", "godot", "fontes")


def fonte(nome, tam):
    return ImageFont.truetype(os.path.join(FONTES, nome), int(tam * SS))


F_TIT = fonte("Unbounded-Black.ttf", 30)
F_NUM = fonte("Unbounded-Black.ttf", 26)
F_TXT = fonte("Sora-SemiBold.ttf", 21)
F_LEVE = fonte("Sora-Regular.ttf", 17)
F_ROT = fonte("Sora-ExtraBold.ttf", 14)
F_CAIXA = fonte("Sora-ExtraBold.ttf", 17)
F_CAIXA2 = fonte("Sora-Regular.ttf", 13)

FUNDO = (6, 8, 16)
TEXTO = (244, 247, 255)
TEXTO2 = (195, 204, 227)
TEXTO3 = (136, 147, 179)
CIANO = (34, 225, 255)
ROSA = (255, 62, 165)
OURO = (255, 212, 71)
VERDE = (59, 227, 122)
AZUL = (47, 139, 255)
LARANJA = (255, 138, 31)
ROXO = (224, 75, 255)
COBRE = (214, 128, 64)
MDF = (150, 118, 84)
JOG = [AZUL, LARANJA, VERDE, ROXO]


def lerp(a, b, t):
    return a + (b - a) * t


def sai(x):
    x = max(0.0, min(1.0, x))
    return 1 - (1 - x) ** 3


def mistura(c1, c2, t):
    return tuple(int(lerp(a, b, t)) for a, b in zip(c1, c2))


def escurece(c, v):
    return tuple(int(x * v) for x in c)


# ---------------------------------------------------------------------------
#  projecao isometrica (cm da mesa -> pixels)
# ---------------------------------------------------------------------------
MESA = 91.0
ESC = 4.5 * SS            # pixels por cm
CX, CY = W * SS * 0.5, 210 * SS
KY = 0.42                 # achatamento da vista (0.5 = isometrica)
KZ = 1.0                  # altura vale o mesmo que o plano (a altura ja esta exagerada)


def P(x, y, z):
    X = CX + (x - y) * 0.866 * ESC
    Y = CY + (x + y) * KY * ESC - z * ESC * KZ
    return (X, Y)


def quad(x0, y0, x1, y1, z):
    return [P(x0, y0, z), P(x1, y0, z), P(x1, y1, z), P(x0, y1, z)]


def caixa3d(d, x0, y0, x1, y1, z0, z1, topo, lado1, lado2, contorno=None):
    """caixa vista de cima-frente: lados da frente (y1 e x1) e o topo"""
    d.polygon([P(x0, y1, z0), P(x1, y1, z0), P(x1, y1, z1), P(x0, y1, z1)], fill=lado1)
    d.polygon([P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1), P(x1, y0, z1)], fill=lado2)
    d.polygon(quad(x0, y0, x1, y1, z1), fill=topo, outline=contorno)


def janela(i):
    """inicio (cm) da janela do quadrado i (0..11): 12 x 5 cm com 1 cm entre eles"""
    return 10.0 + 6.0 * i


# alturas (exageradas 3x para dar para ver as camadas)
Z_BASE = (0.0, 3.0)
Z_GRADE = (3.0, 8.0)
Z_COBRE = 8.1
Z_DIF = (8.2, 8.8)
Z_MASC = (8.8, 9.4)
Z_ELETR = -4.0


# ---------------------------------------------------------------------------
#  pecas
# ---------------------------------------------------------------------------

def desenha_eletronica(d, dz, alfa, destaque=None, t=0.0):
    if alfa <= 0:
        return
    z = Z_ELETR + dz
    # fonte 5 V
    caixa3d(d, 66, 6, 86, 18, z - 4, z, (170, 176, 188), (120, 126, 138), (140, 146, 158))
    # ESP32, conversor e multiplexador (lado da torre)
    caixa3d(d, 4, 40, 10, 52, z - 0.6, z, (30, 60, 140), (20, 40, 100), (25, 50, 120), (90, 140, 230))
    caixa3d(d, 4, 55, 8, 59, z - 0.6, z, (40, 40, 48), (25, 25, 30), (30, 30, 36))
    caixa3d(d, 4, 30, 8, 35, z - 0.6, z, (30, 90, 160), (20, 60, 110), (25, 75, 135))
    # 12 MPR121 no centro de cada bloco 4x3
    for k in range(12):
        bx, by = k % 3, k // 3
        cx = janela(bx * 4) + (6 * 4 - 1) / 2
        cy = janela(by * 3) + (6 * 3 - 1) / 2
        cor = (30, 70, 160) if destaque != k else mistura((30, 70, 160), CIANO, 0.5 + 0.5 * math.sin(t * 12))
        caixa3d(d, cx - 1.8, cy - 1.2, cx + 1.8, cy + 1.2, z - 0.5, z, cor, (20, 40, 100), (25, 55, 120))
    # fios I2C: TCA -> uma MPR121 de cada faixa
    for f in range(4):
        cy = janela(f * 3) + (6 * 3 - 1) / 2
        d.line([P(8, 32.5, z), P(janela(0) + 11.5 - 1.8, cy, z)], fill=(80, 150, 255), width=SS)


def desenha_base(d, dz):
    caixa3d(d, 0, 0, MESA, MESA, Z_BASE[0] + dz, Z_BASE[1] + dz, MDF, escurece(MDF, 0.62), escurece(MDF, 0.78))


def pos_leds():
    """posicoes dos 576 LEDs (2x2 por quadrado), em ordem de fita (zigue-zague)"""
    r = []
    for faixa in range(4):
        for ly in range(6):
            linha = faixa * 6 + ly
            cols = range(24) if ly % 2 == 0 else range(23, -1, -1)
            for lx in cols:
                q, s = lx // 2, lx % 2
                qy, sy = linha // 2, linha % 2
                x = janela(q) + 1.25 + s * 2.5
                y = janela(qy) + 1.25 + sy * 2.5
                r.append((x, y, faixa))
    return r


LEDS = pos_leds()


def desenha_leds(d, dz, acesos=None, ordem=None):
    z = Z_BASE[1] + dz + 0.2
    # as fitas (uma linha escura por fileira de LEDs)
    for linha in range(24):
        y = janela(linha // 2) + 1.25 + (linha % 2) * 2.5
        d.line([P(janela(0) - 1, y, z), P(janela(11) + 6, y, z)], fill=(40, 44, 52), width=int(1.6 * SS))
    for i, (x, y, faixa) in enumerate(LEDS):
        cor = (70, 74, 86)
        if acesos is not None:
            cor = acesos(i, x, y, faixa)
        X, Y = P(x, y, z)
        r = 0.55 * ESC
        d.ellipse([X - r, Y - r * 0.6, X + r, Y + r * 0.6], fill=cor)


def desenha_grade(d, dz, cor=(196, 168, 128)):
    z0, z1 = Z_GRADE[0] + dz, Z_GRADE[1] + dz
    # paredes: a grade vista de cima (linhas de 1 cm) + borda
    topo = cor
    for i in range(13):
        a = janela(i) - 1.0 if i < 12 else janela(11) + 5.0
        b = a + 1.0
        # parede ao longo de y (linha vertical da grade)
        d.polygon([P(b, 9, z0), P(b, 82, z0), P(b, 82, z1), P(b, 9, z1)], fill=escurece(topo, 0.7))
        d.polygon(quad(a, 9, b, 82, z1), fill=topo)
    for i in range(13):
        a = janela(i) - 1.0 if i < 12 else janela(11) + 5.0
        b = a + 1.0
        d.polygon([P(9, b, z0), P(82, b, z0), P(82, b, z1), P(9, b, z1)], fill=escurece(topo, 0.6))
        d.polygon(quad(9, a, 82, b, z1), fill=topo)


def desenha_cobre(d, dz, alfa=1.0, destaque_bloco=None, t=0.0):
    z = Z_COBRE + dz
    for qy in range(12):
        for qx in range(12):
            x0, y0 = janela(qx) - 0.45, janela(qy) - 0.45
            x1, y1 = x0 + 5.9, y0 + 5.9
            cor = COBRE
            if destaque_bloco is not None:
                bloco = (qy // 3) * 3 + qx // 4
                if bloco == destaque_bloco:
                    cor = mistura(COBRE, (255, 220, 160), 0.5 + 0.5 * math.sin(t * 8))
            d.line([P(x0, y0, z), P(x1, y0, z), P(x1, y1, z), P(x0, y1, z), P(x0, y0, z)], fill=cor,
                   width=int(0.5 * ESC))


def desenha_fios(d, dz_cobre, dz_eletr, bloco, cor=(220, 150, 80)):
    """os 12 fios de um bloco 4x3 descendo ate a MPR121 dele"""
    bx, by = bloco % 3, bloco // 3
    cx = janela(bx * 4) + (6 * 4 - 1) / 2
    cy = janela(by * 3) + (6 * 3 - 1) / 2
    for e in range(12):
        qx, qy = bx * 4 + e % 4, by * 3 + e // 4
        x, y = janela(qx) - 0.45, janela(qy) + 2.5
        d.line([P(x, y, Z_COBRE + dz_cobre), P(x, y, Z_ELETR + dz_eletr + 0.5),
                P(cx - 1.8 + (e % 6) * 0.7, cy - 1.2 + (e // 6) * 2.4, Z_ELETR + dz_eletr)], fill=cor, width=SS)


def desenha_difusor(img, dz, alfa):
    if alfa <= 0:
        return img
    cam = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(cam)
    z0, z1 = Z_DIF[0] + dz, Z_DIF[1] + dz
    a = int(170 * alfa)
    d.polygon([P(9, 82, z0), P(82, 82, z0), P(82, 82, z1), P(9, 82, z1)], fill=(220, 224, 232, a))
    d.polygon([P(82, 9, z0), P(82, 82, z0), P(82, 82, z1), P(82, 9, z1)], fill=(200, 204, 214, a))
    d.polygon(quad(9, 9, 82, 82, z1), fill=(238, 240, 246, a))
    return Image.alpha_composite(img, cam)


def desenha_mascara(d, dz, cores=None):
    z0, z1 = Z_MASC[0] + dz, Z_MASC[1] + dz
    caixa3d(d, 0, 0, MESA, MESA, z0, z1, (16, 18, 24), (8, 9, 12), (12, 13, 18))
    for qy in range(12):
        for qx in range(12):
            c = qy * 12 + qx
            cor = (205, 210, 220) if cores is None else cores[c]
            d.polygon(quad(janela(qx), janela(qy), janela(qx) + 5, janela(qy) + 5, z1), fill=cor)


# ---------------------------------------------------------------------------
#  textos e esquemas 2D
# ---------------------------------------------------------------------------

def texto(d, xy, s, f, cor, ancora="la"):
    d.text((xy[0] * SS, xy[1] * SS), s, font=f, fill=cor, anchor=ancora)


def legenda(d, num, titulo, linha, a=1.0):
    if a <= 0:
        return
    y0 = H - 106
    d.rounded_rectangle([40 * SS, y0 * SS, (W - 40) * SS, (H - 28) * SS], radius=18 * SS,
                        fill=(12, 16, 30), outline=mistura((12, 16, 30), CIANO, 0.6 * a), width=2 * SS)
    x = 70
    if num:
        d.ellipse([x * SS, (y0 + 16) * SS, (x + 46) * SS, (y0 + 62) * SS], fill=mistura((12, 16, 30), CIANO, a))
        texto(d, (x + 23, y0 + 39), num, F_NUM, (6, 8, 16), "mm")
        x += 70
    texto(d, (x, y0 + 14), titulo, F_TXT, mistura((12, 16, 30), TEXTO, a))
    texto(d, (x, y0 + 46), linha, F_LEVE, mistura((12, 16, 30), TEXTO2, a))


def cabecalho(d):
    texto(d, (40, 26), "GRID BLAST", F_ROT, CIANO)
    texto(d, (40, 46), "como a mesa é montada", F_LEVE, TEXTO3)
    texto(d, (W - 40, 26), "LAZER & SPORT", F_ROT, TEXTO2, "ra")


def rotulo_3d(d, ponto, s, cor=TEXTO2):
    X, Y = ponto
    d.line([(X, Y), (X + 40 * SS, Y - 26 * SS)], fill=cor, width=SS)
    d.text((X + 44 * SS, Y - 36 * SS), s, font=F_ROT, fill=cor)


def bloco_esq(d, r, titulo, sub, cor, aceso):
    x0, y0, x1, y1 = [v * SS for v in r]
    fundo = mistura((14, 18, 34), cor, 0.25 * aceso)
    d.rounded_rectangle([x0, y0, x1, y1], radius=14 * SS, fill=fundo,
                        outline=mistura((40, 46, 70), cor, 0.4 + 0.6 * aceso), width=int((2 + 2 * aceso) * SS))
    cx = (x0 + x1) / 2
    d.text((cx, y0 + (y1 - y0) * 0.38), titulo, font=F_CAIXA, fill=TEXTO, anchor="mm")
    d.text((cx, y0 + (y1 - y0) * 0.72), sub, font=F_CAIXA2, fill=TEXTO2, anchor="mm")


def seta_esq(d, a, b, cor, prog=None):
    A = (a[0] * SS, a[1] * SS)
    B = (b[0] * SS, b[1] * SS)
    d.line([A, B], fill=escurece(cor, 0.6), width=3 * SS)
    ang = math.atan2(B[1] - A[1], B[0] - A[0])
    for s in (-1, 1):
        d.line([B, (B[0] - 12 * SS * math.cos(ang + s * 0.5), B[1] - 12 * SS * math.sin(ang + s * 0.5))],
               fill=escurece(cor, 0.6), width=3 * SS)
    if prog is not None and 0 <= prog <= 1:
        X, Y = lerp(A[0], B[0], prog), lerp(A[1], B[1], prog)
        r = 9 * SS
        d.ellipse([X - r, Y - r, X + r, Y + r], fill=cor)


# ---------------------------------------------------------------------------
#  as cenas
# ---------------------------------------------------------------------------
CENAS = []   # (duracao em s, funcao(img, d, t_local, dur))


def cena(dur):
    def reg(f):
        CENAS.append((dur, f))
        return f
    return reg


def explodido(t, entrada):
    """deslocamento de altura de uma camada que cai do alto ate a pilha explodida"""
    return 60.0 * (1.0 - sai((t - entrada) / 1.2))


# altura extra de cada camada na vista explodida
GAP = {"eletr": -12.0, "base": 0.0, "leds": 3.0, "grade": 8.0, "cobre": 15.0, "dif": 19.0, "masc": 23.0}


def pilha(img, d, t, mostra, aceso_leds=None, destaque=None, fios=None, cores_masc=None, junta=0.0, base_alfa=1.0):
    """desenha a pilha de camadas; junta=1 = mesa montada (sem vao entre as camadas)"""
    g = {k: v * (1 - junta) for k, v in GAP.items()}
    if "eletr" in mostra:
        desenha_eletronica(d, g["eletr"] + mostra["eletr"], 1, destaque[1] if destaque else None, t)
    if "base" in mostra:
        if base_alfa >= 0.99:
            desenha_base(d, g["base"] + mostra["base"])
        else:   # base "transparente" para mostrar a eletronica embaixo
            cam = Image.new("RGBA", img.size, (0, 0, 0, 0))
            desenha_base(ImageDraw.Draw(cam), g["base"] + mostra["base"])
            r, gg, b, a = cam.split()
            cam.putalpha(a.point(lambda v: int(v * base_alfa)))
            img = Image.alpha_composite(img, cam)
            d = ImageDraw.Draw(img)
    if "leds" in mostra:
        desenha_leds(d, g["leds"] + mostra["leds"], aceso_leds)
    if "grade" in mostra:
        desenha_grade(d, g["grade"] + mostra["grade"])
    if fios is not None and "cobre" in mostra:
        desenha_fios(d, g["cobre"] + mostra["cobre"], g["eletr"] + mostra.get("eletr", 0.0), fios)
    if "cobre" in mostra:
        desenha_cobre(d, g["cobre"] + mostra["cobre"], 1, destaque[0] if destaque else None, t)
    if "dif" in mostra:
        img = desenha_difusor(img, g["dif"] + mostra["dif"], 1.0)
        d = ImageDraw.Draw(img)
    if "masc" in mostra:
        desenha_mascara(d, g["masc"] + mostra["masc"], cores_masc)
    return img, d


@cena(5.0)
def c_titulo(img, d, t, dur):
    a = sai(t / 0.8) * (1 - sai((t - dur + 0.6) / 0.6))
    texto(d, (W / 2, 280), "GRID BLAST", F_TIT, mistura(FUNDO, CIANO, a), "mm")
    texto(d, (W / 2, 330), "Montagem da mesa e a lógica de funcionamento", F_TXT, mistura(FUNDO, TEXTO, a), "mm")
    texto(d, (W / 2, 372), "cada peça no seu lugar · desenho fora de escala na altura", F_LEVE, mistura(FUNDO, TEXTO3, a), "mm")
    texto(d, (W / 2, 640), "LAZER & SPORT", F_ROT, mistura(FUNDO, TEXTO2, a), "mm")
    return img


@cena(9.0)
def c_base(img, d, t, dur):
    cabecalho(d)
    m = {"eletr": explodido(t, 0.2), "base": explodido(t, 1.4)}
    alfa = 1.0 - 0.6 * sai((t - 2.6) / 0.6) * (1 - sai((t - 8.0) / 0.6))
    img, d = pilha(img, d, t, m, base_alfa=alfa)
    if t > 2.8:
        rotulo_3d(d, P(76, 12, Z_ELETR + GAP["eletr"]), "FONTE 5 V · 20 A")
        rotulo_3d(d, P(7, 46, Z_ELETR + GAP["eletr"]), "ESP32 (o cérebro da mesa)", CIANO)
        rotulo_3d(d, P(6, 32, Z_ELETR + GAP["eletr"]), "TCA9548A (multiplexador)")
        rotulo_3d(d, P(janela(5), janela(10), Z_ELETR + GAP["eletr"]), "12 × MPR121 (1 por bloco 4 × 3)", AZUL)
    legenda(d, "1", "Base de MDF 15 mm e a eletrônica embaixo dela",
            "ESP32, multiplexador TCA9548A, 12 leitores de toque MPR121 e a fonte 5 V ficam presos embaixo da base.",
            sai(t / 0.6))
    return img


@cena(10.0)
def c_leds(img, d, t, dur):
    cabecalho(d)
    corre = max(0.0, (t - 2.0) / 6.0) * 144   # LEDs acendendo na ordem da fita

    def aceso(i, x, y, faixa):
        pos = i % 144
        if pos < corre:
            return [AZUL, LARANJA, VERDE, ROXO][faixa]
        return (70, 74, 86)
    m = {"eletr": 0.0, "base": 0.0, "leds": explodido(t, 0.2)}
    img, d = pilha(img, d, t, m, aceso_leds=aceso)
    if t > 1.6:
        rotulo_3d(d, P(janela(11) + 5, janela(1), Z_BASE[1] + GAP["leds"]), "faixa 0 · GPIO25", AZUL)
        rotulo_3d(d, P(janela(11) + 5, janela(4), Z_BASE[1] + GAP["leds"]), "faixa 1 · GPIO26", LARANJA)
        rotulo_3d(d, P(janela(11) + 5, janela(7), Z_BASE[1] + GAP["leds"]), "faixa 2 · GPIO27", VERDE)
        rotulo_3d(d, P(janela(11) + 5, janela(10), Z_BASE[1] + GAP["leds"]), "faixa 3 · GPIO32", ROXO)
    legenda(d, "2", "576 LEDs WS2812B: 2 × 2 embaixo de cada quadrado",
            "4 pedaços de fita, um por faixa de 12 × 3 quadrados. A fita entra pelo lado da torre e vai em zigue-zague.",
            sai(t / 0.6))
    return img


@cena(7.0)
def c_grade(img, d, t, dur):
    cabecalho(d)
    m = {"eletr": 0.0, "base": 0.0, "leds": 0.0, "grade": explodido(t, 0.2)}
    img, d = pilha(img, d, t, m, aceso_leds=lambda i, x, y, f: [AZUL, LARANJA, VERDE, ROXO][f])
    legenda(d, "3", "Câmara de luz: grade de MDF de 25 mm de altura",
            "Cada quadrado vira uma caixinha: a luz de um quadrado não vaza para o vizinho.", sai(t / 0.6))
    return img


@cena(11.0)
def c_cobre(img, d, t, dur):
    cabecalho(d)
    m = {"eletr": 0.0, "base": 0.0, "leds": 0.0, "grade": 0.0, "cobre": explodido(t, 0.2)}
    bloco = 4 if t > 4.0 else None
    alfa = 1.0 - 0.55 * sai((t - 4.0) / 0.6) * (1 - sai((t - 10.2) / 0.6))
    img, d = pilha(img, d, t, m, aceso_leds=lambda i, x, y, f: [AZUL, LARANJA, VERDE, ROXO][f],
                   destaque=(bloco, bloco), fios=bloco, base_alfa=alfa)
    if t > 4.2:
        rotulo_3d(d, P(janela(4), janela(3), Z_COBRE + GAP["cobre"]), "1 bloco = 4 × 3 quadrados = 1 MPR121", COBRE)
    legenda(d, "4", "Sensores de toque: um anel de fita de cobre por quadrado",
            "O anel fica embaixo da linha preta. Cada um tem 1 fio (até 15 cm) até a MPR121 do seu bloco.",
            sai(t / 0.6))
    return img


@cena(6.0)
def c_difusor(img, d, t, dur):
    cabecalho(d)
    m = {"eletr": 0.0, "base": 0.0, "leds": 0.0, "grade": 0.0, "cobre": 0.0, "dif": explodido(t, 0.2)}
    img, d = pilha(img, d, t, m, aceso_leds=lambda i, x, y, f: [AZUL, LARANJA, VERDE, ROXO][f])
    legenda(d, "5", "Difusor: acrílico leitoso de 3 mm, peça inteira",
            "Espalha a luz dos 4 LEDs e deixa o quadrado todo aceso por igual.", sai(t / 0.6))
    return img


@cena(6.0)
def c_mascara(img, d, t, dur):
    cabecalho(d)
    m = {"eletr": 0.0, "base": 0.0, "leds": 0.0, "grade": 0.0, "cobre": 0.0, "dif": 0.0, "masc": explodido(t, 0.2)}
    img, d = pilha(img, d, t, m, aceso_leds=lambda i, x, y, f: [AZUL, LARANJA, VERDE, ROXO][f])
    legenda(d, "6", "Máscara: acrílico preto de 3 mm com 144 janelas de 5 × 5 cm",
            "As linhas pretas de 1 cm escondem os anéis de cobre. O sensor sente a mão através dos 6 mm de acrílico.",
            sai(t / 0.6))
    return img


@cena(10.0)
def c_montada(img, d, t, dur):
    cabecalho(d)
    junta = sai(t / 1.5)
    cores = []
    for c in range(144):
        x, y = c % 12, c // 12
        p = (0 if x < 6 else 1) + (0 if y < 6 else 2)
        v = 0.35 + 0.25 * math.sin(t * 3 + x * 0.5 + y * 0.3)
        cores.append(escurece(JOG[p], v))
    # toques de demonstracao: o quadrado acende e uma onda sai dele
    for k, (tq, cel) in enumerate([(3.0, 26), (4.2, 101), (5.4, 64), (6.6, 117), (7.8, 30)]):
        e = t - tq
        if 0 <= e < 0.9:
            cx, cy = cel % 12, cel // 12
            for c in range(144):
                dd = math.hypot(c % 12 - cx, c // 12 - cy)
                a = math.exp(-((dd - e * 10) / 0.9) ** 2) * (1 - e / 0.9)
                if a > 0.05:
                    cores[c] = mistura(cores[c], (255, 255, 255), min(1, a))
            cores[cel] = (255, 255, 255)
    m = {"eletr": 0.0, "base": 0.0, "leds": 0.0, "grade": 0.0, "cobre": 0.0, "dif": 0.0, "masc": 0.0}
    img, d = pilha(img, d, t, m, aceso_leds=lambda i, x, y, f: [AZUL, LARANJA, VERDE, ROXO][f],
                   cores_masc=cores, junta=junta)
    legenda(d, "", "Mesa montada: 91 × 91 cm, 144 quadrados",
            "Bateu num quadrado: o anel sente, a MPR121 avisa, a TV Box decide a cor e os LEDs acendem.", sai(t / 0.6))
    return img


CAIXAS = {
    "mao": (40, 140, 220, 220, "MÃO", "bate no quadrado", OURO),
    "cobre": (260, 140, 440, 220, "ANEL DE COBRE", "sente a mão (capacitivo)", COBRE),
    "mpr": (480, 140, 660, 220, "MPR121", "mede os 12 anéis do bloco", AZUL),
    "tca": (700, 140, 880, 220, "TCA9548A", "junta as 4 faixas no I2C", CIANO),
    "esp": (920, 140, 1100, 220, "ESP32", "descobre o quadrado tocado", CIANO),
    "wifi": (920, 300, 1100, 380, "WI-FI", "rede GRIDBLAST · UDP", ROSA),
    "box": (700, 300, 880, 380, "TV BOX", "o jogo (Godot)", ROSA),
    "tv": (480, 300, 660, 380, "TV 32\"", "placar dos 4 jogadores", ROSA),
    "esp2": (920, 460, 1100, 540, "ESP32", "recebe as 144 cores", CIANO),
    "ahct": (700, 460, 880, 540, "74AHCT125", "sinal de 3,3 V para 5 V", VERDE),
    "fita": (480, 460, 660, 540, "4 FITAS DE LED", "576 WS2812B", VERDE),
    "quad": (260, 460, 440, 540, "QUADRADOS", "acendem na cor do jogo", VERDE),
}


@cena(16.0)
def c_logica(img, d, t, dur):
    cabecalho(d)
    texto(d, (40, 92), "A LÓGICA: do toque à TV e de volta aos LEDs", F_TXT, TEXTO)
    ordem = ["mao", "cobre", "mpr", "tca", "esp", "wifi", "box", "tv", "esp2", "ahct", "fita", "quad"]
    passo = 1.15
    ativo = int(t / passo)
    for i, k in enumerate(ordem):
        x0, y0, x1, y1, tit, sub, cor = CAIXAS[k]
        aceso = 1.0 if i == ativo else (0.35 if i < ativo else 0.0)
        bloco_esq(d, (x0, y0, x1, y1), tit, sub, cor, aceso)
    pares = [("mao", "cobre"), ("cobre", "mpr"), ("mpr", "tca"), ("tca", "esp"), ("esp", "wifi"), ("wifi", "box"),
             ("box", "tv"), ("wifi", "esp2"), ("esp2", "ahct"), ("ahct", "fita"), ("fita", "quad")]
    for i, (a, b) in enumerate(pares):
        A, B = CAIXAS[a], CAIXAS[b]
        ca = ((A[0] + A[2]) / 2, (A[1] + A[3]) / 2)
        cb = ((B[0] + B[2]) / 2, (B[1] + B[3]) / 2)
        if abs(ca[1] - cb[1]) < 1:   # mesma linha: de lado a lado
            pa = (A[2] if cb[0] > ca[0] else A[0], ca[1])
            pb = (B[0] if cb[0] > ca[0] else B[2], cb[1])
        else:
            pa = (ca[0], A[3] if cb[1] > ca[1] else A[1])
            pb = (cb[0], B[1] if cb[1] > ca[1] else B[3])
        prog = (t - i * passo) / passo if i < 7 else (t - (i + 1) * passo) / passo
        seta_esq(d, pa, pb, CAIXAS[b][6], prog if 0 <= prog <= 1 else None)
    textos = [
        "A mão chega perto do quadrado.",
        "O anel de cobre embaixo da linha preta muda de capacitância.",
        "A MPR121 do bloco mede os 12 anéis e diz qual mudou.",
        "O TCA9548A liga o ESP32 a uma faixa por vez (4 faixas × 3 MPR121).",
        "O ESP32 descobre o quadrado (0 a 143) e manda o toque.",
        "O toque vai pelo Wi-Fi da própria mesa, sem roteador.",
        "A TV Box roda o jogo: soma pontos, troca fases, decide as cores.",
        "A TV mostra o placar dos 4 jogadores.",
        "60 vezes por segundo a TV Box manda as 144 cores de volta, pelo mesmo Wi-Fi.",
        "O 74AHCT125 transforma o sinal de 3,3 V do ESP32 nos 5 V que a fita pede.",
        "As 4 fitas recebem as cores, cada uma pela sua saída.",
        "Os quadrados acendem: o jogador vê a resposta na hora.",
    ]
    legenda(d, "", "Como funciona", textos[min(ativo, len(textos) - 1)], 1.0)
    return img


@cena(6.0)
def c_fim(img, d, t, dur):
    a = sai(t / 0.8)
    texto(d, (W / 2, 250), "RESUMO", F_ROT, mistura(FUNDO, CIANO, a), "mm")
    linhas = [
        "Toque  »  anel de cobre  »  MPR121  »  TCA9548A  »  ESP32",
        "ESP32  »  Wi-Fi  »  TV Box (jogo)  »  TV (placar)",
        "TV Box  »  Wi-Fi  »  ESP32  »  74AHCT125  »  fitas de LED  »  quadrados",
    ]
    for i, s in enumerate(linhas):
        aa = sai((t - 0.4 * i) / 0.6)
        texto(d, (W / 2, 310 + i * 48), s, F_TXT, mistura(FUNDO, TEXTO, aa), "mm")
    texto(d, (W / 2, 520), "Detalhes de cada fio: diagrama de ligação (grid_blast/diagrama_montagem.html)", F_LEVE,
          mistura(FUNDO, TEXTO3, a), "mm")
    texto(d, (W / 2, 640), "GRID BLAST · LAZER & SPORT", F_ROT, mistura(FUNDO, TEXTO2, a), "mm")
    return img


def fundo():
    img = Image.new("RGBA", (W * SS, H * SS), FUNDO + (255,))
    d = ImageDraw.Draw(img)
    # brilho suave no meio
    for r in range(10, 0, -1):
        a = int(4 * (11 - r))
        cor = (14 + r, 18 + r, 36 + 2 * r)
        d.ellipse([W * SS / 2 - r * 90 * SS, H * SS / 2 - r * 50 * SS, W * SS / 2 + r * 90 * SS, H * SS / 2 + r * 50 * SS],
                  fill=mistura(FUNDO, cor, 0.5 - r * 0.04))
    return img


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else "montagem_grid_blast.mp4"
    base = fundo()
    proc = subprocess.Popen(["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
                             "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "medium",
                             "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart", saida],
                            stdin=subprocess.PIPE)
    total = 0
    for dur, f in CENAS:
        n = int(dur * FPS)
        for i in range(n):
            t = i / FPS
            img = base.copy()
            d = ImageDraw.Draw(img)
            img = f(img, d, t, dur)
            quadro = img.convert("RGB").resize((W, H), Image.LANCZOS)
            proc.stdin.write(quadro.tobytes())
            total += 1
        print("  cena %-12s %5.1f s" % (f.__name__, dur), flush=True)
    proc.stdin.close()
    proc.wait()
    print("video:", saida, "%d quadros, %.0f s" % (total, total / FPS))


if __name__ == "__main__":
    main()
