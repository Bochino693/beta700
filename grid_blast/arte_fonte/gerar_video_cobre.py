#!/usr/bin/env python3
"""GRID BLAST - video da fita de cobre (o sensor de cada quadrado).

    python3 gerar_video_cobre.py saida.mp4

Mostra de perto: onde o anel de cobre fica, o corte da mesa, como os 12 anéis
de um bloco ligam na MPR121 (E0 a E11), como um toque acende o quadrado certo
e como os 12 blocos se distribuem pela mesa. Usa as mesmas fontes e cores do
video de montagem (gerar_video_montagem.py).
"""
import math
import subprocess
import sys

from PIL import Image, ImageDraw

import gerar_video_montagem as g
from gerar_video_montagem import (SS, W, H, FPS, CIANO, ROSA, OURO, VERDE, AZUL, LARANJA, ROXO, COBRE, MDF, TEXTO,
                                  TEXTO2, TEXTO3, FUNDO, F_TIT, F_TXT, F_LEVE, F_ROT, F_CAIXA, F_CAIXA2, mistura,
                                  escurece, sai, lerp, texto, legenda)

COBRE_CLARO = (255, 196, 140)
PRETO = (14, 15, 20)
LEITOSO = (232, 235, 242)
JOG = [AZUL, LARANJA, VERDE, ROXO]


def S(v):
    return v * SS


def ret(d, x0, y0, x1, y1, **kw):
    d.rectangle([S(x0), S(y0), S(x1), S(y1)], **kw)


def linha(d, pts, cor, larg=2):
    d.line([(S(x), S(y)) for x, y in pts], fill=cor, width=int(S(larg)))


def cota(d, x0, y0, x1, y1, txt, cor=TEXTO2, acima=True):
    """linha de medida com setinhas e texto"""
    linha(d, [(x0, y0), (x1, y1)], cor, 1.5)
    for (x, y) in ((x0, y0), (x1, y1)):
        if y0 == y1:
            linha(d, [(x, y - 6), (x, y + 6)], cor, 1.5)
        else:
            linha(d, [(x - 6, y), (x + 6, y)], cor, 1.5)
    if y0 == y1:
        texto(d, ((x0 + x1) / 2, y0 - 16 if acima else y0 + 16), txt, F_ROT, cor, "mm")
    else:
        texto(d, (x0 + 12, (y0 + y1) / 2), txt, F_ROT, cor, "lm")


def cabecalho(d, sub):
    texto(d, (40, 26), "GRID BLAST · A FITA DE COBRE", F_ROT, COBRE)
    texto(d, (40, 46), sub, F_LEVE, TEXTO3)
    texto(d, (W - 40, 26), "LAZER & SPORT", F_ROT, TEXTO2, "ra")


CENAS = []


def cena(dur):
    def reg(f):
        CENAS.append((dur, f))
        return f
    return reg


# ---------------------------------------------------------------------------
@cena(6.0)
def c_titulo(img, d, t, dur):
    a = sai(t / 0.8) * (1 - sai((t - dur + 0.6) / 0.6))
    texto(d, (W / 2, 270), "A FITA DE COBRE", F_TIT, mistura(FUNDO, COBRE, a), "mm")
    texto(d, (W / 2, 322), "o sensor que sente a mão em cada quadrado", F_TXT, mistura(FUNDO, TEXTO, a), "mm")
    texto(d, (W / 2, 362), "onde ela fica · onde liga · como o quadrado acende · como se distribui na mesa", F_LEVE,
          mistura(FUNDO, TEXTO3, a), "mm")
    return img


# ---------------------------------------------------------------------------
#  1. onde fica: vista de cima de 3 x 3 quadrados, a mascara fica transparente
# ---------------------------------------------------------------------------
@cena(13.0)
def c_onde(img, d, t, dur):
    cabecalho(d, "1 · onde o anel fica")
    pas = 25.0                       # pixels por cm
    ox, oy = W / 2 - 8.5 * pas, 120
    transp = sai((t - 2.5) / 1.2)    # mascara preta vai ficando transparente
    # anel de cobre por baixo
    for qy in range(3):
        for qx in range(3):
            x0 = ox + qx * 6 * pas
            y0 = oy + qy * 6 * pas
            r0 = (x0 - 0.4 * pas, y0 - 0.4 * pas, x0 + 5.4 * pas, y0 + 5.4 * pas)
            cor = COBRE if not (qx == 1 and qy == 1) else mistura(COBRE, COBRE_CLARO, 0.5 + 0.5 * math.sin(t * 6))
            d.rectangle([S(r0[0]), S(r0[1]), S(r0[2]), S(r0[3])], outline=cor, width=int(S(0.4 * pas)))
    # mascara preta (linhas de 1 cm) e janelas leitosas por cima
    cam = Image.new("RGBA", img.size, (0, 0, 0, 0))
    dc = ImageDraw.Draw(cam)
    alfa = int(255 * (1 - 0.78 * transp))
    dc.rectangle([S(ox - 1.0 * pas), S(oy - 1.0 * pas), S(ox + 17 * pas), S(oy + 17 * pas)], fill=PRETO + (alfa,))
    for qy in range(3):
        for qx in range(3):
            x0 = ox + qx * 6 * pas
            y0 = oy + qy * 6 * pas
            dc.rectangle([S(x0), S(y0), S(x0 + 5 * pas), S(y0 + 5 * pas)], fill=LEITOSO + (255,))
    img = Image.alpha_composite(img, cam)
    d = ImageDraw.Draw(img)
    if t > 4.0:
        a = sai((t - 4.0) / 0.6)
        k = mistura(FUNDO, TEXTO, a)
        x0 = ox + 6 * pas
        y0 = oy + 6 * pas
        cota(d, x0, oy + 17 * pas + 20, x0 + 5 * pas, oy + 17 * pas + 20, "janela 5 cm", k, False)
        cota(d, x0 + 5 * pas, oy - 30, x0 + 6 * pas, oy - 30, "linha 1 cm", k)
        cota(d, ox + 17 * pas + 24, y0 - 0.4 * pas, ox + 17 * pas + 24, y0, "anel 4 mm", mistura(FUNDO, COBRE, a))
        cota(d, ox + 17 * pas + 24, y0 + 5 * pas + 0.4 * pas, ox + 17 * pas + 24, y0 + 6 * pas - 0.4 * pas,
             "folga 2 mm", mistura(FUNDO, OURO, a))
    legenda(d, "1", "O anel fica escondido embaixo da linha preta, em volta da janela",
            "4 mm de cobre de cada lado da janela e 2 mm de folga até o anel vizinho: um anel nunca encosta no outro.",
            sai(t / 0.6))
    return img


# ---------------------------------------------------------------------------
#  2. corte lateral: as camadas, o anel e o fio ate a MPR121
# ---------------------------------------------------------------------------
X0_CORTE = 70           # inicio do corte (px)
PCM = 26.0              # px por cm no corte (horizontal)
PCMZ = 62.0             # px por cm na altura (exagerada para ver as camadas finas)


def corte(d, t, acesos=None, luz=0.0, mao=None, campo=0.0, fio=1.0):
    """corte de 3 quadrados: o do meio e o tocado"""
    base_y = 470
    x = lambda cm: X0_CORTE + cm * PCM
    z = lambda cm: base_y - cm * PCMZ
    # base de MDF (1,5 cm) e a MPR121 embaixo
    ret(d, x(0), z(0), x(28), z(-1.5) + 0, fill=MDF)
    ret(d, x(12.5), z(-1.5), x(15.5), z(-1.9), fill=(30, 70, 160))
    texto(d, (x(15.8), z(-1.75)), "MPR121 (embaixo da base)", F_ROT, AZUL, "lm")
    # paredes da grade (2,5 cm) entre os quadrados
    for i in range(4):
        cx = 3.0 + i * 6.0 - 0.5
        ret(d, x(cx), z(2.5), x(cx + 1.0), z(0), fill=(196, 168, 128))
    # LEDs: 2 por quadrado no corte
    for q in range(3):
        for k in range(2):
            lx = 3.0 + 0.5 + q * 6.0 + 1.25 + k * 2.5
            cor = (60, 64, 76)
            if acesos is not None and acesos[q]:
                cor = acesos[q]
            ret(d, x(lx - 0.35), z(0.35), x(lx + 0.35), z(0), fill=cor)
    # luz do quadrado aceso: sobe e espalha no difusor, sem passar a parede
    if luz > 0 and acesos is not None:
        for q in range(3):
            if not acesos[q]:
                continue
            k = acesos[q]
            x_a = x(3.5 + q * 6.0)
            x_b = x(8.5 + q * 6.0)
            for j in range(8):
                fr = j / 7.0
                yy = lerp(z(0.4), z(2.5), fr * luz)
                ret(d, x_a + 2, yy - S(0) - 4, x_b - 2, yy, fill=mistura((10, 12, 20), k, 0.18 + 0.1 * fr))
    # anel de cobre em cima de cada parede (embaixo do difusor)
    for i in range(4):
        cx = 3.0 + i * 6.0 - 0.5
        for lado in (0, 1):
            if (i == 0 and lado == 0) or (i == 3 and lado == 1):
                continue
            ax = cx + (0.0 if lado == 0 else 0.6)
            destaque = (i == 1 and lado == 1) or (i == 2 and lado == 0)
            cor = mistura(COBRE, COBRE_CLARO, campo) if destaque else COBRE
            ret(d, x(ax), z(2.62), x(ax + 0.4), z(2.5), fill=cor)
    # difusor (3 mm) e mascara (3 mm) com as janelas
    for q in range(3):
        k = LEITOSO
        if acesos is not None and acesos[q] and luz > 0:
            k = mistura(LEITOSO, acesos[q], 0.75 * luz)
        ret(d, x(3.5 + q * 6.0), z(2.92), x(8.5 + q * 6.0), z(2.62), fill=k)
    ret(d, x(2.0), z(2.92), x(26.0), z(2.62), outline=(180, 184, 196), width=S(1))
    for i in range(4):
        cx = 3.0 + i * 6.0 - 0.5
        ret(d, x(cx), z(3.22), x(cx + 1.0), z(2.92), fill=PRETO)
    for q in range(3):
        k = (210, 214, 224)
        if acesos is not None and acesos[q] and luz > 0:
            k = mistura(k, acesos[q], 0.9 * luz)
        ret(d, x(3.5 + q * 6.0), z(3.22), x(8.5 + q * 6.0), z(2.92), fill=k)
    # fio: soldado no anel do quadrado do meio, desce pela parede e fura a base
    if fio > 0:
        cx = 3.0 + 6.0 - 0.5 + 0.8
        pts = [(x(cx), z(2.5)), (x(cx), z(-1.5)), (x(12.8), z(-1.6))]
        n = max(2, int(len(pts) * 1.0))
        linha(d, pts[:n], (230, 150, 80), 2.2)
        d.ellipse([S(x(cx) - 5), S(z(2.5) - 5), S(x(cx) + 5), S(z(2.5) + 5)], fill=(200, 200, 210))
    # mao e campo eletrico
    if mao is not None:
        mx = x(12.0)
        my = lerp(z(8.5), z(3.6), mao)
        d.rounded_rectangle([S(mx - 30), S(my - 120), S(mx + 30), S(my)], radius=S(26), fill=(222, 170, 140))
        if campo > 0:
            for k in range(5):
                fr = (k + 1) / 6.0
                xa = lerp(x(8.9), x(14.9), fr)
                d.line([(S(mx), S(my)), (S(xa), S(z(2.6)))], fill=mistura(FUNDO, CIANO, 0.35 * campo), width=S(1))
    return x, z


@cena(14.0)
def c_corte(img, d, t, dur):
    cabecalho(d, "2 · o corte da mesa")
    x, z = corte(d, t)
    a = sai((t - 1.0) / 0.6)
    rotulos = [
        (z(3.07), "máscara preta 3 mm (linha de 1 cm por cima do anel)", TEXTO2),
        (z(2.77), "difusor leitoso 3 mm (peça inteira)", TEXTO2),
        (z(2.56), "ANEL DE COBRE: em cima da parede, embaixo do difusor", COBRE),
        (z(1.4), "parede da grade 25 mm (câmara de luz)", TEXTO2),
        (z(0.2), "LEDs 2 × 2 por quadrado", TEXTO2),
        (z(-0.75), "base de MDF 15 mm (furo para o fio)", TEXTO2),
    ]
    alvo_y = [z(3.07) - 40, z(2.77) - 12, z(2.56) + 18, z(1.4), z(0.2), z(-0.75)]
    for i, (yy, s, k) in enumerate(rotulos):
        aa = sai((t - 1.0 - 0.6 * i) / 0.5)
        ly = alvo_y[i]
        linha(d, [(x(26.2), yy), (x(27.2), yy), (x(27.8), ly), (x(28.4), ly)], mistura(FUNDO, k, aa), 1.5)
        texto(d, (x(28.6), ly), s, F_ROT, mistura(FUNDO, k, aa), "lm")
    if t > 5.5:
        aa = sai((t - 5.5) / 0.6)
        texto(d, (x(9.3), z(4.4)), "fio soldado no anel", F_ROT, mistura(FUNDO, OURO, aa), "lm")
        linha(d, [(x(9.3), z(4.2)), (x(9.3), z(2.7))], mistura(FUNDO, OURO, aa), 1.5)
    legenda(d, "2", "O cobre fica em cima das paredes da grade, embaixo do acrílico",
            "De cada anel sai um fio: desce pela parede, passa por um furo na base e vai até a MPR121 (no máximo 15 cm).",
            sai(t / 0.6))
    return img


# ---------------------------------------------------------------------------
#  3. ligacao de um bloco 4 x 3: os 12 aneis na MPR121 (E0 a E11)
# ---------------------------------------------------------------------------
@cena(16.0)
def c_bloco(img, d, t, dur):
    cabecalho(d, "3 · um bloco de 4 × 3 quadrados = uma MPR121")
    pas = 15.0
    ox, oy = 140, 120
    texto(d, (ox - 6, oy - 36), "E0–E3: fileira de cima · E4–E7: do meio · E8–E11: de baixo (da esquerda para a direita)",
          F_ROT, TEXTO2)
    # MPR121 (desenhada ao lado, como se estivesse embaixo da base)
    mx0, my0 = 760, 150
    d.rounded_rectangle([S(mx0), S(my0), S(mx0 + 230), S(my0 + 330)], radius=S(12), fill=(26, 60, 140),
                        outline=(90, 140, 230), width=S(2))
    texto(d, (mx0 + 115, my0 + 26), "MPR121", F_CAIXA, TEXTO, "mm")
    texto(d, (mx0 + 115, my0 + 48), "(fica embaixo da base, no meio do bloco)", F_CAIXA2, TEXTO2, "mm")
    pinos = []
    for e in range(12):
        py = my0 + 78 + e * 20
        d.ellipse([S(mx0 - 7), S(py - 7), S(mx0 + 7), S(py + 7)], fill=(210, 190, 120))
        texto(d, (mx0 + 16, py), "E%d" % e, F_ROT, TEXTO2, "lm")
        pinos.append((mx0, py))
    for i, s in enumerate(["3.3V", "IRQ", "SCL", "SDA", "ADD", "GND"]):
        py = my0 + 78 + i * 38
        d.ellipse([S(mx0 + 223), S(py - 7), S(mx0 + 237), S(py + 7)], fill=(210, 190, 120))
        texto(d, (mx0 + 214, py), s, F_ROT, TEXTO2, "rm")
    # fios aparecendo um a um, na ordem E0..E11 (saem do canto do anel e vao direto ao pino)
    feitos = max(0.0, (t - 1.5) / 0.6)
    for e in range(12):
        if e > feitos:
            break
        qx, qy = e % 4, e // 4
        x0 = ox + qx * 6 * pas + 5.2 * pas
        y0 = oy + qy * 6 * pas + 5.2 * pas
        px, py = pinos[e]
        fr = min(1.0, feitos - e)
        linha(d, [(x0, y0), (lerp(x0, px - 8, fr), lerp(y0, py, fr))], (230, 150, 80), 2)
    # quadrados e aneis (desenhados por cima dos fios)
    fios_txt = []
    for e in range(12):
        qx, qy = e % 4, e // 4
        x0 = ox + qx * 6 * pas
        y0 = oy + qy * 6 * pas
        d.rectangle([S(x0 - 0.4 * pas), S(y0 - 0.4 * pas), S(x0 + 5.4 * pas), S(y0 + 5.4 * pas)], outline=COBRE,
                    width=int(S(0.4 * pas)))
        d.rectangle([S(x0), S(y0), S(x0 + 5 * pas), S(y0 + 5 * pas)], fill=(30, 34, 46))
        texto(d, (x0 + 2.5 * pas, y0 + 2.5 * pas), "E%d" % e, F_CAIXA, TEXTO3, "mm")
    for e in range(12):
        if e > feitos:
            break
        qx, qy = e % 4, e // 4
        x0 = ox + qx * 6 * pas + 5.2 * pas
        y0 = oy + qy * 6 * pas + 5.2 * pas
        d.ellipse([S(x0 - 5), S(y0 - 5), S(x0 + 5), S(y0 + 5)], fill=(200, 200, 210))
    legenda(d, "3", "Cada anel tem o seu fio até um pino da MPR121 (E0 a E11)",
            "Solde o fio no cobre. Um fio por anel, nunca dois anéis no mesmo pino. Fio de no máximo 15 cm.",
            sai(t / 0.6))
    return img


# ---------------------------------------------------------------------------
#  4. como o quadrado acende
# ---------------------------------------------------------------------------
@cena(16.0)
def c_acende(img, d, t, dur):
    cabecalho(d, "4 · do toque à luz")
    mao = sai((t - 0.5) / 1.6)
    campo = sai((t - 1.6) / 1.0)
    leitura = 13.0 * sai((t - 1.8) / 1.6)          # forca medida pela MPR121
    tocou = leitura >= 8.0
    t_luz = 9.0
    luz = sai((t - t_luz) / 1.2)
    acesos = [None, VERDE if t > t_luz else None, None]
    x, z = corte(d, t, acesos=acesos, luz=luz, mao=mao, campo=campo)
    # medidor da MPR121
    gx, gy = 900, 120
    d.rounded_rectangle([S(gx), S(gy), S(gx + 330), S(gy + 150)], radius=S(14), fill=(14, 18, 34),
                        outline=(60, 70, 100), width=S(2))
    texto(d, (gx + 18, gy + 22), "MPR121 · pino E5 (este quadrado)", F_ROT, AZUL, "lm")
    barra_w = 290
    ret(d, gx + 20, gy + 60, gx + 20 + barra_w, gy + 84, fill=(36, 40, 56))
    ret(d, gx + 20, gy + 60, gx + 20 + barra_w * min(1, leitura / 16.0), gy + 84,
        fill=VERDE if tocou else CIANO)
    lim = gx + 20 + barra_w * 8 / 16.0
    linha(d, [(lim, gy + 52), (lim, gy + 92)], OURO, 2)
    texto(d, (lim, gy + 106), "LIMIAR_TOQUE = 8", F_ROT, OURO, "mm")
    texto(d, (gx + 20, gy + 132), "força: %d" % int(leitura) + ("  ·  TOQUE!" if tocou else ""), F_ROT,
          VERDE if tocou else TEXTO2, "lm")
    # caminho do sinal
    etapas = ["MPR121", "ESP32", "TV BOX", "cor verde", "ESP32", "4 LEDs"]
    for i, s in enumerate(etapas):
        bx = 900 + (i % 3) * 112
        by = 300 + (i // 3) * 64
        on = t > 4.0 + i * 0.8
        k = [AZUL, CIANO, ROSA, VERDE, CIANO, VERDE][i]
        d.rounded_rectangle([S(bx), S(by), S(bx + 100), S(by + 44)], radius=S(10),
                            fill=mistura((14, 18, 34), k, 0.35 if on else 0.0), outline=mistura((40, 46, 70), k, 1 if on else 0.3),
                            width=S(2))
        texto(d, (bx + 50, by + 22), s, F_CAIXA2, TEXTO if on else TEXTO3, "mm")
    if t > t_luz + 0.4:
        texto(d, (x(17.0), z(4.9)), "acende só este quadrado", F_ROT, VERDE, "lm")
        texto(d, (x(17.0), z(4.5)), "(a parede segura a luz)", F_ROT, TEXTO2, "lm")
    textos = [(0, "A mão chega perto do quadrado (não precisa encostar no cobre)."),
              (1.8, "A mão muda o campo do anel: a MPR121 mede a força e compara com o limiar."),
              (4.0, "Passou do limiar: é um toque no pino E5. O ESP32 descobre que é o quadrado 0–143 certo."),
              (6.4, "O toque vai para a TV Box; o jogo decide a cor e manda de volta para o ESP32."),
              (t_luz, "Os 4 LEDs embaixo do quadrado acendem; o difusor espalha a luz e a parede não deixa vazar.")]
    atual = [s for (ti, s) in textos if t >= ti][-1]
    legenda(d, "4", "Como o quadrado acende", atual, 1.0)
    return img


# ---------------------------------------------------------------------------
#  5. distribuicao na mesa
# ---------------------------------------------------------------------------
@cena(14.0)
def c_mesa(img, d, t, dur):
    cabecalho(d, "5 · os 144 anéis na mesa inteira")
    pas = 34.0
    ox, oy = 90, 95
    faixa_ativa = int(t / 2.4) % 4 if t < 9.6 else -1
    for c in range(144):
        qx, qy = c % 12, c // 12
        x0 = ox + qx * pas
        y0 = oy + qy * pas * 0.92
        f = qy // 3
        k = COBRE if f != faixa_ativa else mistura(COBRE, COBRE_CLARO, 0.5 + 0.5 * math.sin(t * 8))
        d.rectangle([S(x0), S(y0), S(x0 + pas - 6), S(y0 + pas * 0.92 - 6)], outline=k, width=S(2))
    # blocos 4x3 e a MPR121 de cada um
    for k in range(12):
        bx, by = k % 3, k // 3
        x0 = ox + bx * 4 * pas - 3
        y0 = oy + by * 3 * pas * 0.92 - 3
        d.rectangle([S(x0), S(y0), S(x0 + 4 * pas), S(y0 + 3 * pas * 0.92)], outline=(90, 140, 230), width=S(2))
        cx = x0 + 2 * pas
        cy = y0 + 1.5 * pas * 0.92
        d.rounded_rectangle([S(cx - 32), S(cy - 13), S(cx + 32), S(cy + 13)], radius=S(6), fill=(26, 60, 140))
        texto(d, (cx, cy), ["0x5A", "0x5B", "0x5C"][bx], F_CAIXA2, TEXTO, "mm")
    for f in range(4):
        y = oy + (f * 3 + 1.5) * pas * 0.92
        k = mistura(TEXTO3, CIANO, 1.0 if f == faixa_ativa else 0.0)
        texto(d, (ox + 12 * pas + 16, y), "faixa %d · canal %d do TCA9548A" % (f, f), F_ROT, k, "lm")
    # palma em cima de 4 quadrados (fim da cena)
    if t > 9.6:
        a = sai((t - 9.6) / 0.6)
        px, py = ox + 6.5 * pas, oy + 7.2 * pas * 0.92
        d.ellipse([S(px - 60), S(py - 50), S(px + 60), S(py + 50)], fill=mistura(FUNDO, (222, 170, 140), 0.55 * a))
        if t > 11.0:
            qx, qy = 6, 7
            x0 = ox + qx * pas
            y0 = oy + qy * pas * 0.92
            d.rectangle([S(x0), S(y0), S(x0 + pas - 6), S(y0 + pas * 0.92 - 6)], fill=VERDE)
            texto(d, (ox, oy + 12 * pas * 0.92 + 22), "Palma em cima de 4 quadrados: vale só o de sinal mais forte (o firmware escolhe).",
                  F_ROT, VERDE, "lm")
    legenda(d, "5", "12 blocos × 12 anéis = 144 sensores",
            "Cada faixa de 12 × 3 quadrados tem 3 MPR121 (0x5A, 0x5B, 0x5C) e usa um canal do multiplexador.",
            sai(t / 0.6))
    return img


# ---------------------------------------------------------------------------
@cena(9.0)
def c_dicas(img, d, t, dur):
    cabecalho(d, "dicas de montagem")
    texto(d, (80, 110), "ANTES DE COLAR A MESA TODA", F_ROT, OURO)
    dicas = [
        "Use fita de cobre de 5 mm (corte para 4 mm), de preferência com cola condutiva.",
        "Faça o anel com 4 pedaços; nos cantos, sobreponha e passe um pouco de solda.",
        "Solde o fio no anel antes de colar o difusor por cima.",
        "Um anel nunca pode encostar no vizinho (deixe 2 mm de folga).",
        "Fio do anel até a MPR121 com no máximo 15 cm; cruze os fios dos LEDs em ângulo reto.",
        "Teste um módulo de 4 × 4 quadrados primeiro: comando d no Monitor Serial mostra a força.",
    ]
    for i, s in enumerate(dicas):
        a = sai((t - 0.4 * i) / 0.5)
        d.ellipse([S(80), S(156 + i * 62 - 7), S(94), S(156 + i * 62 + 7)], fill=mistura(FUNDO, COBRE, a))
        texto(d, (110, 156 + i * 62), s, F_TXT, mistura(FUNDO, TEXTO, a), "lm")
    return img


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else "fita_de_cobre.mp4"
    base = g.fundo()
    proc = subprocess.Popen(["ffmpeg", "-loglevel", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24",
                             "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "medium",
                             "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart", saida],
                            stdin=subprocess.PIPE)
    total = 0
    for dur, f in CENAS:
        for i in range(int(dur * FPS)):
            img = base.copy()
            dd = ImageDraw.Draw(img)
            img = f(img, dd, i / FPS, dur)
            proc.stdin.write(img.convert("RGB").resize((W, H), Image.LANCZOS).tobytes())
            total += 1
        print("  cena %-10s %5.1f s" % (f.__name__, dur), flush=True)
    proc.stdin.close()
    proc.wait()
    print("video:", saida, "%d quadros, %.0f s" % (total, total / FPS))


if __name__ == "__main__":
    main()
