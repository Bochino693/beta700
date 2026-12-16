#!/usr/bin/env python3
"""GRID BLAST - gera o icone do app e a tela de abertura (splash).

    python3 gerar_arte.py ../godot

Precisa de Pillow e numpy. Usa as fontes de ../godot/fontes.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

CIANO = (34, 225, 255)
AZUL = (47, 139, 255)
VIOLETA = (139, 92, 255)
ROSA = (255, 62, 165)
FUNDO = (5, 7, 14)
FUNDO2 = (10, 15, 31)
BRANCO = (244, 247, 255)


def brilho(tam, cor, alfa=1.0):
    """bola de luz (gaussiana) RGBA"""
    y, x = np.mgrid[0:tam, 0:tam]
    d = np.hypot(x - tam / 2, y - tam / 2) / (tam / 2)
    a = np.exp(-d * d * 5.5) * (d < 1) * alfa
    img = np.zeros((tam, tam, 4), np.uint8)
    img[..., 0], img[..., 1], img[..., 2] = cor
    img[..., 3] = (a * 255).astype(np.uint8)
    return Image.fromarray(img, "RGBA")


def somar_luz(base, luz, pos):
    """soma a luz (aditivo) na imagem RGB"""
    b = np.asarray(base, np.float32)
    l = np.asarray(luz, np.float32)
    x, y = pos
    h, w = l.shape[:2]
    x0, y0 = max(0, x), max(0, y)
    x1, y1 = min(b.shape[1], x + w), min(b.shape[0], y + h)
    if x1 <= x0 or y1 <= y0:
        return base
    parte = l[y0 - y:y1 - y, x0 - x:x1 - x]
    b[y0:y1, x0:x1, :3] += parte[..., :3] * (parte[..., 3:4] / 255.0)
    return Image.fromarray(np.clip(b, 0, 255).astype(np.uint8), base.mode)


def marca(tam):
    """simbolo 3x3 com o quadrado do meio aceso"""
    img = Image.new("RGBA", (tam, tam), (0, 0, 0, 0))
    gap = tam * 0.09
    q = (tam - 2 * gap) / 3
    cores = [CIANO, AZUL, VIOLETA, AZUL, (255, 255, 255), ROSA, VIOLETA, ROSA, CIANO]
    d = ImageDraw.Draw(img)
    for i in range(9):
        x, y = i % 3, i // 3
        x0, y0 = x * (q + gap), y * (q + gap)
        d.rounded_rectangle([x0, y0, x0 + q, y0 + q], radius=q * 0.28, fill=cores[i] + (255,))
    return img


def texto_degrade(txt, fonte, a, b):
    caixa = fonte.getbbox(txt)
    w, h = caixa[2] - caixa[0], caixa[3] - caixa[1]
    mascara = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mascara).text((-caixa[0], -caixa[1]), txt, font=fonte, fill=255)
    u = np.linspace(0, 1, w)[None, :, None]
    u = u * u * (3 - 2 * u)
    cor = (np.array(a)[None, None, :] * (1 - u) + np.array(b)[None, None, :] * u)
    cor = np.repeat(cor, h, axis=0)
    rgba = np.dstack([cor, np.asarray(mascara)[..., None]]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def texto_cor(txt, fonte, cor):
    caixa = fonte.getbbox(txt)
    img = Image.new("RGBA", (caixa[2] - caixa[0], caixa[3] - caixa[1]), (0, 0, 0, 0))
    ImageDraw.Draw(img).text((-caixa[0], -caixa[1]), txt, font=fonte, fill=cor + (255,))
    return img


def com_halo(img, cor, raio, forca):
    halo = Image.new("RGBA", img.size, cor + (0,))
    halo.putalpha(img.getchannel("A").point(lambda v: int(v * forca)))
    pad = raio * 3
    grande = Image.new("RGBA", (img.width + 2 * pad, img.height + 2 * pad), (0, 0, 0, 0))
    grande.alpha_composite(halo, (pad, pad))
    grande = grande.filter(ImageFilter.GaussianBlur(raio))
    grande.alpha_composite(img, (pad, pad))
    return grande, pad


def fundo(w, h):
    img = Image.new("RGB", (w, h), FUNDO)
    for cor, (cx, cy), tam, a in [(CIANO, (0.2, 0.25), 1.0, 0.16), (ROSA, (0.82, 0.78), 1.0, 0.14),
                                  (VIOLETA, (0.5, 0.5), 1.2, 0.12)]:
        t = int(tam * h)
        img = somar_luz(img, brilho(t, cor, a), (int(cx * w - t / 2), int(cy * h - t / 2)))
    return img


def icone(caminho):
    t = 512
    img = Image.new("RGB", (t, t), FUNDO2)
    img = somar_luz(img, brilho(t, VIOLETA, 0.35), (0, 0))
    img = somar_luz(img, brilho(300, ROSA, 0.6), (106, 106))
    m = marca(300)
    rgba = img.convert("RGBA")
    rgba.alpha_composite(m, (106, 106))
    mascara = Image.new("L", (t, t), 0)
    ImageDraw.Draw(mascara).rounded_rectangle([0, 0, t - 1, t - 1], radius=112, fill=255)
    rgba.putalpha(mascara)
    rgba.save(caminho)
    print("  ", caminho)
    # o mesmo icone em .ico, para o .exe do Windows e a barra de tarefas
    ico = os.path.splitext(caminho)[0] + ".ico"
    rgba.save(ico, sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("  ", ico)


def splash(caminho, fontes):
    w, h = 1920, 1080
    img = fundo(w, h).convert("RGBA")
    titulo = ImageFont.truetype(os.path.join(fontes, "Unbounded-Black.ttf"), 150)
    rotulo = ImageFont.truetype(os.path.join(fontes, "Unbounded-Bold.ttf"), 34)
    m = marca(190)
    grid = texto_cor("GRID", titulo, BRANCO)
    blast = texto_degrade("BLAST", titulo, CIANO, ROSA)
    grid_h, pg = com_halo(grid, CIANO, 18, 0.35)
    blast_h, pb = com_halo(blast, VIOLETA, 18, 0.45)
    espaco = 46
    total = m.width + 60 + grid.width + espaco + blast.width
    x = (w - total) // 2
    y = h // 2 - 120
    img = somar_luz(img.convert("RGB"), brilho(300, ROSA, 0.6), (x + 95 - 150, y + 95 - 150)).convert("RGBA")
    img.alpha_composite(m, (x, y))
    xt = x + m.width + 60
    yt = y + (m.height - grid.height) // 2
    img.alpha_composite(grid_h, (xt - pg, yt - pg))
    img.alpha_composite(blast_h, (xt + grid.width + espaco - pb, yt - pb))
    empresa = texto_cor("LAZER", rotulo, BRANCO)
    e2 = texto_cor("&", rotulo, ROSA)
    e3 = texto_cor("SPORT", rotulo, BRANCO)
    larg = empresa.width + 24 + e2.width + 24 + e3.width
    xe = (w - larg) // 2
    ye = y + m.height + 140
    img.alpha_composite(empresa, (xe, ye))
    img.alpha_composite(e2, (xe + empresa.width + 24, ye))
    img.alpha_composite(e3, (xe + empresa.width + 24 + e2.width + 24, ye))
    img.convert("RGB").save(caminho)
    print("  ", caminho)


def fundo_tv(caminho):
    """fundo da TV (1920x1080): azul-noite, luzes suaves, grade de pontos e vinheta"""
    w, h = 1920, 1080
    img = Image.new("RGB", (w, h), FUNDO)
    img = somar_luz(img, brilho(1800, (23, 30, 66), 0.9), (w // 2 - 900, -1100))
    for cor, (cx, cy), tam, a in [(CIANO, (0.18, 0.22), 1.25, 0.12), (ROSA, (0.84, 0.82), 1.2, 0.11),
                                  (VIOLETA, (0.55, 0.55), 1.4, 0.09), (AZUL, (0.12, 0.88), 1.0, 0.07)]:
        t = int(tam * h)
        img = somar_luz(img, brilho(t, cor, a), (int(cx * w - t / 2), int(cy * h - t / 2)))
    arr = np.asarray(img, np.float32)
    # grade de pontos a cada 48 px
    for y in range(24, h, 48):
        for x in range(24, w, 48):
            arr[y - 1:y + 2, x - 1:x + 2] += np.array([10, 12, 20], np.float32) * np.array([[0.4, 0.8, 0.4], [0.8, 1.2, 0.8], [0.4, 0.8, 0.4]])[..., None]
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.hypot((xx - w / 2) / (w / 2), (yy - h / 2) / (h / 2)) / 1.25
    vin = 1.0 - np.clip(d ** 2.4, 0, 1) * 0.75
    arr *= vin[..., None]
    rng = np.random.default_rng(3)
    arr += rng.normal(0, 1.6, arr.shape)   # granulado fixo, quase invisivel
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).save(caminho)
    print("  ", caminho)


def logo_grande(caminho, fontes):
    """GRID / BLAST em duas linhas, com brilho (vitrine)"""
    titulo = ImageFont.truetype(os.path.join(fontes, "Unbounded-Black.ttf"), 178)
    grid = texto_cor("GRID", titulo, BRANCO)
    blast = texto_degrade("BLAST", titulo, CIANO, ROSA)
    grid_h, pg = com_halo(grid, CIANO, 20, 0.35)
    blast_h, pb = com_halo(blast, VIOLETA, 22, 0.5)
    w = max(grid_h.width, blast_h.width)
    entre = int(178 * 0.26)
    h = grid.height + entre + blast.height + 2 * max(pg, pb)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.alpha_composite(grid_h, (0, 0))
    img.alpha_composite(blast_h, (pg - pb, grid.height + entre + pg - pb))
    img.save(caminho)
    print("  ", caminho, img.size, "margem", pg)


def logo_linha(caminho, fontes):
    """[marca] GRID BLAST numa linha (canto da TV)"""
    alt = 128
    titulo = ImageFont.truetype(os.path.join(fontes, "Unbounded-Black.ttf"), int(alt * 0.62))
    m = marca(alt)
    grid = texto_cor("GRID", titulo, BRANCO)
    blast = texto_degrade("BLAST", titulo, CIANO, ROSA)
    esp = int(alt * 0.22)
    w = alt + int(alt * 0.28) + grid.width + esp + blast.width + 8
    img = Image.new("RGBA", (w, alt), (0, 0, 0, 0))
    img.alpha_composite(m, (0, 0))
    x = alt + int(alt * 0.28)
    y = (alt - grid.height) // 2
    img.alpha_composite(grid, (x, y))
    img.alpha_composite(blast, (x + grid.width + esp, y))
    img.save(caminho)
    print("  ", caminho, img.size)


def logo_empresa(caminho, fontes):
    """letreiro L&S LAZER & SPORT (usado enquanto nao houver o logo oficial)"""
    alt = 120
    f = ImageFont.truetype(os.path.join(fontes, "Unbounded-Black.ttf"), int(alt * 0.42))
    fs = ImageFont.truetype(os.path.join(fontes, "Unbounded-Black.ttf"), int(alt * 0.3))
    selo = Image.new("RGBA", (alt, alt), (0, 0, 0, 0))
    d = ImageDraw.Draw(selo)
    d.ellipse([2, 2, alt - 3, alt - 3], fill=FUNDO2 + (255,))
    anel = texto_degrade("O", ImageFont.truetype(os.path.join(fontes, "Unbounded-Black.ttf"), 10), CIANO, ROSA)
    # anel em degrade: desenha varias arcadas
    for i in range(360):
        u = i / 359.0
        cor = tuple(int(CIANO[k] * (1 - u) + ROSA[k] * u) for k in range(3))
        d.arc([5, 5, alt - 6, alt - 6], i - 90, i - 89 + 1.5, fill=cor + (255,), width=int(alt * 0.07))
    ls = texto_cor("L&S", fs, BRANCO)
    selo.alpha_composite(ls, ((alt - ls.width) // 2, (alt - ls.height) // 2))
    partes = [texto_cor("LAZER", f, BRANCO), texto_cor(" & ", f, ROSA), texto_cor("SPORT", f, BRANCO)]
    larg = alt + int(alt * 0.32) + sum(p.width for p in partes) + 24
    img = Image.new("RGBA", (larg, alt), (0, 0, 0, 0))
    img.alpha_composite(selo, (0, 0))
    x = alt + int(alt * 0.32)
    for p in partes:
        y = (alt - p.height) // 2 + (2 if p is partes[1] else 0)
        img.alpha_composite(p, (x, y))
        x += p.width + (8 if p is partes[1] else 0)
    img.save(caminho)
    print("  ", caminho, img.size)


def main():
    projeto = sys.argv[1] if len(sys.argv) > 1 else "../godot"
    fontes = os.path.join(projeto, "fontes")
    os.makedirs(os.path.join(projeto, "arte"), exist_ok=True)
    icone(os.path.join(projeto, "icon.png"))
    splash(os.path.join(projeto, "arte", "abertura.png"), fontes)
    fundo_tv(os.path.join(projeto, "arte", "fundo.png"))
    logo_grande(os.path.join(projeto, "arte", "logo_grande.png"), fontes)
    logo_linha(os.path.join(projeto, "arte", "logo_linha.png"), fontes)
    logo_empresa(os.path.join(projeto, "arte", "logo_lazer_sport.png"), fontes)


if __name__ == "__main__":
    main()
