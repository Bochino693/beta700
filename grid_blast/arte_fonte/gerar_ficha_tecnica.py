#!/usr/bin/env python3
"""GRID BLAST - gera a ficha tecnica da mesa (grid_blast/ficha_tecnica.html).

Todas as medidas saem das constantes abaixo (em mm), as mesmas da lista de
materiais e do firmware: 12 x 12 quadrados, 2 x 2 LEDs por quadrado, fita de
30 LEDs/m (um LED a cada 33,3 mm) -> quadrado de 66,7 mm de centro a centro.

Para o PDF:  node arte_fonte/ficha_para_pdf.js  (usa o Chromium do Playwright)
"""
import os

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
SAIDA = os.path.join(RAIZ, "ficha_tecnica.html")

# ---- medidas (mm) -----------------------------------------------------------
LADO = 12
MESA = 910.0                 # tampo quadrado
AREA = 800.0                 # area de jogo (12 quadrados)
BORDA = (MESA - AREA) / 2    # 55
PASSO = AREA / LADO          # 66,67 (2 LEDs de 33,33)
LINHA = 10.0                 # linha preta entre os quadrados
JANELA = PASSO - LINHA       # 56,67
ANEL = 4.0                   # largura do anel de cobre
ANEL_RECUO = 1.0             # do eixo da linha ate o anel (folga entre aneis = 2 mm)
LED_PASSO = PASSO / 2        # 33,33
BASE = 15.0
GRADE = 25.0
PAREDE = 3.0
DIFUSOR = 3.0
MASCARA = 3.0
TAMPO = BASE + GRADE + DIFUSOR + MASCARA   # 46

CORES_JOG = ["#2F8BFF", "#FF8A1F", "#2FBF6A", "#C44BEA"]
ENTRADAS = [(2, 0), (8, 0), (2, 10), (8, 10)]
TINTA = "#14161f"
CIANO = "#0FB5D6"
ROSA = "#E8338C"
COBRE = "#C8743A"


def f(v, d=1):
    """numero no formato brasileiro"""
    s = f"{v:.{d}f}".replace(".", ",")
    return s[:-2] if d == 1 and s.endswith(",0") else s


def cota_h(x0, x1, y, txt, cor="#333", tam=17, acima=True, ext0=None, ext1=None):
    """cota horizontal com setas e linhas de chamada"""
    s = []
    if ext0 is not None:
        s.append(f'<line x1="{x0}" y1="{ext0}" x2="{x0}" y2="{y + (4 if y > ext0 else -4)}" stroke="{cor}" stroke-width="0.8"/>')
    if ext1 is not None:
        s.append(f'<line x1="{x1}" y1="{ext1}" x2="{x1}" y2="{y + (4 if y > ext1 else -4)}" stroke="{cor}" stroke-width="0.8"/>')
    s.append(f'<line x1="{x0}" y1="{y}" x2="{x1}" y2="{y}" stroke="{cor}" stroke-width="1.2" '
             f'marker-start="url(#seta)" marker-end="url(#seta)"/>')
    ty = y - 6 if acima else y + tam + 2
    s.append(f'<text x="{(x0 + x1) / 2}" y="{ty}" text-anchor="middle" font-size="{tam}" fill="{cor}" '
             f'font-weight="600">{txt}</text>')
    return "\n".join(s)


def cota_v(x, y0, y1, txt, cor="#333", tam=17, ext0=None, ext1=None, lado=1):
    s = []
    if ext0 is not None:
        s.append(f'<line x1="{ext0}" y1="{y0}" x2="{x + 4 * lado}" y2="{y0}" stroke="{cor}" stroke-width="0.8"/>')
    if ext1 is not None:
        s.append(f'<line x1="{ext1}" y1="{y1}" x2="{x + 4 * lado}" y2="{y1}" stroke="{cor}" stroke-width="0.8"/>')
    s.append(f'<line x1="{x}" y1="{y0}" x2="{x}" y2="{y1}" stroke="{cor}" stroke-width="1.2" '
             f'marker-start="url(#seta)" marker-end="url(#seta)"/>')
    cx = x + 8 * lado
    cy = (y0 + y1) / 2
    anc = "start" if lado > 0 else "end"
    s.append(f'<text x="{cx}" y="{cy + tam * 0.35}" text-anchor="{anc}" font-size="{tam}" fill="{cor}" '
             f'font-weight="600">{txt}</text>')
    return "\n".join(s)


DEFS = """<defs>
<marker id="seta" viewBox="0 0 10 10" refX="5" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
<path d="M0,1 L10,5 L0,9 z" fill="#333"/></marker>
<marker id="setaC" viewBox="0 0 10 10" refX="5" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">
<path d="M0,1 L10,5 L0,9 z" fill="#0FB5D6"/></marker>
</defs>"""


# ---- desenho 1: vista de cima ------------------------------------------------
def vista_de_cima():
    s = [f'<svg viewBox="-115 -95 1395 1185" xmlns="http://www.w3.org/2000/svg" font-family="Sora">', DEFS]
    s.append(f'<rect x="0" y="0" width="{MESA}" height="{MESA}" rx="6" fill="{TINTA}"/>')
    # janelas, com os pontos de entrada na cor de cada jogador
    entrada = {}
    for p, (ex, ey) in enumerate(ENTRADAS):
        for dy in range(2):
            for dx in range(2):
                entrada[(ex + dx, ey + dy)] = p
    for r in range(LADO):
        for c in range(LADO):
            x = BORDA + c * PASSO + LINHA / 2
            y = BORDA + r * PASSO + LINHA / 2
            cor = CORES_JOG[entrada[(c, r)]] if (c, r) in entrada else "#E6EEF8"
            op = "0.95" if (c, r) in entrada else "1"
            s.append(f'<rect x="{x:.2f}" y="{y:.2f}" width="{JANELA:.2f}" height="{JANELA:.2f}" rx="3" '
                     f'fill="{cor}" opacity="{op}"/>')
    # blocos 4 x 3 (1 MPR121 cada)
    for by in range(4):
        for bx in range(3):
            x = BORDA + bx * 4 * PASSO
            y = BORDA + by * 3 * PASSO
            s.append(f'<rect x="{x + 2:.1f}" y="{y + 2:.1f}" width="{4 * PASSO - 4:.1f}" height="{3 * PASSO - 4:.1f}" '
                     f'fill="none" stroke="{CIANO}" stroke-width="2" stroke-dasharray="10 7" opacity="0.85"/>')
    # divisao das faixas (linha mais forte)
    for k in range(1, 4):
        y = BORDA + k * 3 * PASSO
        s.append(f'<line x1="{BORDA - 12}" y1="{y:.1f}" x2="{MESA - BORDA + 12}" y2="{y:.1f}" stroke="{ROSA}" '
                 f'stroke-width="2.5" opacity="0.8"/>')
    # numeros das colunas e fileiras
    for i in range(LADO):
        cx = BORDA + (i + 0.5) * PASSO
        s.append(f'<text x="{cx:.1f}" y="{BORDA - 14}" text-anchor="middle" font-size="15" fill="#8C93A8">{i}</text>')
        s.append(f'<text x="{BORDA - 14}" y="{cx + 5:.1f}" text-anchor="end" font-size="15" fill="#8C93A8">{i}</text>')
    # jogadores
    for p, (ex, ey) in enumerate(ENTRADAS):
        cx = BORDA + (ex + 1) * PASSO
        y = -40 if ey == 0 else MESA + 62
        s.append(f'<rect x="{cx - 34:.1f}" y="{y - 27}" width="68" height="38" rx="19" fill="{CORES_JOG[p]}"/>')
        s.append(f'<text x="{cx:.1f}" y="{y}" text-anchor="middle" font-size="24" font-weight="800" '
                 f'fill="#fff" font-family="Unbounded">P{p + 1}</text>')
    s.append(f'<text x="{MESA / 2}" y="-48" text-anchor="middle" font-size="17" fill="#555">lado de cima · fileira 0</text>')
    s.append(f'<text x="{MESA / 2}" y="{MESA + 56}" text-anchor="middle" font-size="17" fill="#555">lado de baixo · fileira 11</text>')
    # torre / TV
    s.append(f'<g transform="translate(-62,{MESA / 2}) rotate(-90)">'
             f'<text x="0" y="0" text-anchor="middle" font-size="22" font-weight="800" fill="{ROSA}" '
             f'font-family="Unbounded">TORRE · TV</text>'
             f'<text x="0" y="24" text-anchor="middle" font-size="15" fill="#555">lado da coluna 0 (entrada das fitas de LED)</text></g>')
    # faixas (direita)
    gp = ["GPIO25", "GPIO26", "GPIO27", "GPIO32"]
    for k in range(4):
        y0 = BORDA + k * 3 * PASSO + 4
        y1 = BORDA + (k + 1) * 3 * PASSO - 4
        x = MESA + 18
        s.append(f'<path d="M{x},{y0:.1f} h10 V{y1:.1f} h-10" fill="none" stroke="{ROSA}" stroke-width="2.2"/>')
        s.append(f'<text x="{x + 20}" y="{(y0 + y1) / 2 - 8:.1f}" font-size="19" font-weight="700" fill="{TINTA}">faixa {k}</text>')
        s.append(f'<text x="{x + 20}" y="{(y0 + y1) / 2 + 14:.1f}" font-size="14" fill="#555">fileiras {3 * k}–{3 * k + 2}</text>')
        s.append(f'<text x="{x + 20}" y="{(y0 + y1) / 2 + 33:.1f}" font-size="14" fill="#555">{gp[k]} · canal {k}</text>')
    # cotas
    s.append(cota_h(0, MESA, MESA + 150, f"{f(MESA, 0)} mm (tampo)", ext0=MESA, ext1=MESA, tam=19))
    s.append(cota_h(BORDA, MESA - BORDA, MESA + 108, f"{f(AREA, 0)} mm (área de jogo · 12 × {f(PASSO)} mm)",
                    ext0=MESA - BORDA, ext1=MESA - BORDA, cor=CIANO, tam=17))
    s.append(cota_h(0, BORDA, MESA + 108, "", ext0=MESA, ext1=MESA - BORDA))
    s.append(f'<text x="{BORDA / 2}" y="{MESA + 132}" text-anchor="middle" font-size="15" fill="#333" font-weight="600">{f(BORDA, 0)}</text>')
    s.append(cota_h(MESA - BORDA, MESA, MESA + 108, "", ext0=MESA - BORDA, ext1=MESA))
    s.append(f'<text x="{MESA - BORDA / 2}" y="{MESA + 132}" text-anchor="middle" font-size="15" fill="#333" font-weight="600">{f(BORDA, 0)}</text>')
    s.append(cota_v(MESA + 225, 0, MESA, "", ext0=MESA, ext1=MESA))
    s.append(f'<g transform="translate({MESA + 247},{MESA / 2}) rotate(90)"><text x="0" y="0" text-anchor="middle" '
             f'font-size="19" font-weight="600" fill="#333">{f(MESA, 0)} mm</text></g>')
    s.append("</svg>")
    return "\n".join(s)


# ---- desenho 2: um quadrado em detalhe -----------------------------------------
def detalhe_quadrado():
    t = 5.6
    s = [f'<svg viewBox="-36 -34 {PASSO + 96} {PASSO + 66}" xmlns="http://www.w3.org/2000/svg" font-family="Sora">',
         DEFS.replace('markerWidth="7" markerHeight="7"', 'markerWidth="4" markerHeight="4"')]
    s.append(f'<rect x="-12" y="-12" width="{PASSO + 24}" height="{PASSO + 24}" fill="{TINTA}"/>')
    a0 = ANEL_RECUO
    s.append(f'<rect x="{a0 + ANEL / 2}" y="{a0 + ANEL / 2}" width="{PASSO - 2 * a0 - ANEL}" height="{PASSO - 2 * a0 - ANEL}" '
             f'fill="none" stroke="{COBRE}" stroke-width="{ANEL}" opacity="0.9"/>')
    s.append(f'<rect x="{LINHA / 2}" y="{LINHA / 2}" width="{JANELA}" height="{JANELA}" rx="1" fill="#E6EEF8"/>')
    for i in range(2):
        for j in range(2):
            cx = LED_PASSO / 2 + i * LED_PASSO
            cy = LED_PASSO / 2 + j * LED_PASSO
            s.append(f'<rect x="{cx - 2.5}" y="{cy - 2.5}" width="5" height="5" fill="#fff" stroke="#888" stroke-width="0.3"/>')
            s.append(f'<circle cx="{cx}" cy="{cy}" r="1.6" fill="{CIANO}"/>')
    for v in (0, PASSO):
        s.append(f'<line x1="{v}" y1="-12" x2="{v}" y2="{PASSO + 12}" stroke="#999" stroke-width="0.4" stroke-dasharray="1.5 1"/>')
        s.append(f'<line x1="-12" y1="{v}" x2="{PASSO + 12}" y2="{v}" stroke="#999" stroke-width="0.4" stroke-dasharray="1.5 1"/>')
    s.append(f'<circle cx="{LINHA / 2 + 4}" cy="{LINHA / 2 + 4}" r="1.5" fill="none" stroke="{ROSA}" stroke-width="0.7"/>')
    s.append(cota_h(0, PASSO, -20, f"{f(PASSO)} mm", tam=t, ext0=-12, ext1=-12))
    s.append(cota_h(LINHA / 2, LINHA / 2 + JANELA, PASSO + 19, f"janela {f(JANELA)} mm", tam=t, acima=False,
                    ext0=PASSO - 5, ext1=PASSO - 5, cor="#0A7F99"))
    s.append(cota_v(PASSO + 18, LED_PASSO / 2, LED_PASSO * 1.5, f"{f(LED_PASSO)} mm", tam=t, ext0=LED_PASSO * 1.5 + 3,
                    ext1=LED_PASSO * 1.5 + 3, cor="#0A7F99"))
    s.append(cota_v(-18, 0, LINHA / 2, "", tam=t, ext0=-12, ext1=-12, lado=-1))
    s.append(f'<text x="-25" y="{LINHA / 4 + 2}" text-anchor="end" font-size="{t}" fill="#333" font-weight="600">5</text>')
    s.append("</svg>")
    return "\n".join(s)


# ---- desenho 3: corte (camadas) ---------------------------------------------------
def corte():
    n = 2            # ladrilhos mostrados
    larg = BORDA + n * PASSO + 12
    alt = TAMPO
    t = 6.2
    s = [f'<svg viewBox="-4 -16 {larg + 190} {alt + 44}" xmlns="http://www.w3.org/2000/svg" font-family="Sora">',
         DEFS.replace('markerWidth="7" markerHeight="7"', 'markerWidth="3.5" markerHeight="3.5"')]
    def Y(z):  # z = altura a partir de baixo da base
        return alt - z
    s.append(f'<rect x="0" y="{Y(BASE)}" width="{larg}" height="{BASE}" fill="#C9A77C" stroke="#8a6a44" stroke-width="0.4"/>')
    s.append(f'<rect x="{BORDA - 6}" y="{Y(BASE + 0.6)}" width="{larg - BORDA + 6}" height="0.6" fill="#ddd"/>')
    for i in range(n * 2):
        cx = BORDA + LED_PASSO / 2 + i * LED_PASSO
        s.append(f'<path d="M{cx - 11},{Y(BASE + 2.2)} L{cx},{Y(BASE + GRADE * 0.8)} L{cx + 11},{Y(BASE + 2.2)} z" '
                 f'fill="{CIANO}" opacity="0.13"/>')
        s.append(f'<rect x="{cx - 2.5}" y="{Y(BASE + 2.2)}" width="5" height="1.6" fill="#fff" stroke="#777" stroke-width="0.25"/>')
    for k in range(n + 1):
        x = BORDA + k * PASSO - PAREDE / 2
        s.append(f'<rect x="{x}" y="{Y(BASE + GRADE)}" width="{PAREDE}" height="{GRADE}" fill="#B8936A" stroke="#8a6a44" stroke-width="0.3"/>')
    s.append(f'<rect x="0" y="{Y(BASE + GRADE)}" width="{BORDA - 1.5}" height="{GRADE}" fill="#d9c3a3" opacity="0.55"/>')
    for k in range(n + 1):
        cx = BORDA + k * PASSO
        for lado in (-1, 1):
            if k == 0 and lado < 0:
                continue
            x0 = cx + ANEL_RECUO if lado > 0 else cx - ANEL_RECUO - ANEL
            s.append(f'<rect x="{x0}" y="{Y(BASE + GRADE)}" width="{ANEL}" height="0.9" fill="{COBRE}"/>')
    s.append(f'<rect x="0" y="{Y(BASE + GRADE + DIFUSOR)}" width="{larg}" height="{DIFUSOR}" fill="#F2F4F7" stroke="#bbb" stroke-width="0.3"/>')
    z0 = BASE + GRADE + DIFUSOR
    s.append(f'<rect x="0" y="{Y(z0 + MASCARA)}" width="{BORDA + LINHA / 2}" height="{MASCARA}" fill="{TINTA}"/>')
    for k in range(1, n + 1):
        x = BORDA + k * PASSO - LINHA / 2
        w = LINHA if k < n else larg - x
        s.append(f'<rect x="{x}" y="{Y(z0 + MASCARA)}" width="{w}" height="{MASCARA}" fill="{TINTA}"/>')
    xc = larg + 8
    cam = [(0, BASE, f"{f(BASE, 0)} base MDF", BASE / 2), (BASE, BASE + GRADE, f"{f(GRADE, 0)} grade (câmara de luz)", BASE + GRADE / 2),
           (BASE + GRADE, z0, f"{f(DIFUSOR, 0)} acrílico leitoso", BASE + GRADE - 3.5), (z0, TAMPO, f"{f(MASCARA, 0)} máscara preta", TAMPO + 4.5)]
    for a, b, txt, zt in cam:
        s.append(f'<line x1="{xc}" y1="{Y(a)}" x2="{xc}" y2="{Y(b)}" stroke="#333" stroke-width="0.5" '
                 f'marker-start="url(#seta)" marker-end="url(#seta)"/>')
        s.append(f'<line x1="{larg}" y1="{Y(b)}" x2="{xc + 3}" y2="{Y(b)}" stroke="#999" stroke-width="0.25"/>')
        s.append(f'<text x="{xc + 5}" y="{Y(zt) + t * 0.35}" font-size="{t}" fill="#333">{txt}</text>')
    s.append(f'<line x1="{larg}" y1="{Y(0)}" x2="{xc + 3}" y2="{Y(0)}" stroke="#999" stroke-width="0.25"/>')
    xt = xc + 128
    s.append(f'<line x1="{xt}" y1="{Y(0)}" x2="{xt}" y2="{Y(TAMPO)}" stroke="{ROSA}" stroke-width="0.8" '
             f'marker-start="url(#seta)" marker-end="url(#seta)"/>')
    s.append(f'<text x="{xt + 5}" y="{Y(TAMPO / 2) + 1}" font-size="{t * 1.5}" font-weight="800" fill="{ROSA}">{f(TAMPO, 0)}</text>')
    s.append(f'<text x="{xt + 5}" y="{Y(TAMPO / 2) + 10}" font-size="{t}" fill="#555">mm tampo</text>')
    yb = alt + 8
    def chamada(x, z, txt, dx=0):
        s.append(f'<line x1="{x}" y1="{Y(z)}" x2="{x + dx}" y2="{yb}" stroke="#777" stroke-width="0.35"/>')
        s.append(f'<text x="{x + dx}" y="{yb + t}" text-anchor="middle" font-size="{t}" fill="#333">{txt}</text>')
    chamada(BORDA + LED_PASSO / 2, BASE + 1.4, "LEDs", -14)
    chamada(BORDA + PASSO + ANEL_RECUO + ANEL / 2, BASE + GRADE + 0.4, "anel de cobre", 16)
    chamada(BORDA + 2 * PASSO, BASE + GRADE * 0.3, "parede 3 mm", 34)
    s.append(f'<text x="{BORDA / 2}" y="{Y(BASE + GRADE / 2) + 2}" text-anchor="middle" font-size="{t}" fill="#6b5536">borda {f(BORDA, 0)}</text>')
    s.append(f'<text x="{larg / 2}" y="-7" text-anchor="middle" font-size="{t}" fill="#555">medidas em mm · eletrônica e fonte presas embaixo da base</text>')
    s.append("</svg>")
    return "\n".join(s)


def tabela(linhas, cab=None):
    h = ['<table>']
    if cab:
        h.append("<tr>" + "".join(f"<th>{c}</th>" for c in cab) + "</tr>")
    for l in linhas:
        h.append("<tr>" + "".join(f"<td>{c}</td>" for c in l) + "</tr>")
    h.append("</table>")
    return "\n".join(h)


def coords():
    janelas = [BORDA + LINHA / 2 + i * PASSO for i in range(LADO)]
    paredes = [BORDA + k * PASSO for k in range(LADO + 1)]
    leds = [BORDA + LED_PASSO / 2 + j * LED_PASSO for j in range(LADO * 2)]
    return janelas, paredes, leds


def html():
    janelas, paredes, leds = coords()
    peso_mdf = MESA * MESA * BASE * 1e-9 * 750
    peso_acr = 2 * MESA * MESA * 3 * 1e-9 * 1190
    peso_grade = 26 * AREA * GRADE * PAREDE * 1e-9 * 750
    peso = peso_mdf + peso_acr + peso_grade + 1.5
    numeros = [
        (f"{f(MESA, 0)} × {f(MESA, 0)}", "mm · tampo"),
        ("12 × 12", "144 ladrilhos"),
        (f"{f(PASSO)}", "mm · ladrilho (centro a centro)"),
        (f"{f(JANELA)}", "mm · janela de luz"),
        (f"{f(TAMPO, 0)}", "mm · altura do tampo"),
        ("576", "LEDs WS2812B (2 × 2 por ladrilho)"),
    ]
    tiles = "".join(f'<div class="num"><b>{a}</b><span>{b}</span></div>' for a, b in numeros)
    geral = tabela([
        ["Tampo", f"{f(MESA, 0)} × {f(MESA, 0)} mm, quadrado"],
        ["Área de jogo", f"{f(AREA, 0)} × {f(AREA, 0)} mm, centralizada (borda de {f(BORDA, 0)} mm em volta)"],
        ["Altura do tampo", f"{f(TAMPO, 0)} mm = base {f(BASE, 0)} + grade {f(GRADE, 0)} + difusor {f(DIFUSOR, 0)} + máscara {f(MASCARA, 0)}"],
        ["Superfície de toque", f"{f(DIFUSOR + MASCARA, 0)} mm de acrílico sobre o anel de cobre (o sensor sente a mão através dele)"],
        ["Jogadores", "1 a 4 · P1 e P2 no lado de cima, P3 e P4 no lado de baixo; a torre com a TV fica no lado da coluna 0"],
        ["Áreas", "1 jogador: mesa inteira · 2: metades (6 × 12 ou 12 × 6) · 3: quadrantes 6 × 6 (o 4º desligado) · 4: quadrantes 6 × 6"],
        ["Peso estimado do tampo", f"~{f(peso, 0)} kg (MDF {f(peso_mdf, 1)} kg + acrílicos {f(peso_acr, 1)} kg + grade {f(peso_grade, 1)} kg + eletrônica)"],
    ])
    corte_lista = tabela([
        ["1", f"MDF 15 mm", f"{f(MESA, 0)} × {f(MESA, 0)} mm", "base; furo de 3 mm em cada ladrilho, no canto, para o fio do anel descer"],
        ["26", "MDF 3 mm (tiras)", f"{f(AREA + PAREDE, 0)} × {f(GRADE, 0)} mm", "grade: 13 tiras em cada direção, encaixe meia-madeira (3,2 × 12,5 mm) a cada " + f(PASSO) + " mm"],
        ["", "", "", "as 13 tiras que cruzam a fita de LED levam 24 rebaixos de 14 × 4 mm na base, onde a fita passa"],
        ["1", "Acrílico leitoso 3 mm", f"{f(MESA, 0)} × {f(MESA, 0)} mm", "difusor, peça inteira (ou 2 de 910 × 455 com a emenda sobre a linha do meio)"],
        ["1", "Acrílico preto 3 mm", f"{f(MESA, 0)} × {f(MESA, 0)} mm", f"máscara: 144 janelas de {f(JANELA)} × {f(JANELA)} mm cortadas a laser"],
        ["~40 m", "Fita de cobre 5 mm", "144 anéis de ~25 cm", f"anel de {f(ANEL, 0)} mm, colado embaixo do difusor sob a linha preta; 2 mm de folga entre anéis vizinhos"],
        ["4 rolos", "Fita WS2812B 30 LEDs/m", "24 pedaços de 24 LEDs (80 cm)", "6 pedaços por faixa, em zigue-zague, entrando pelo lado da torre"],
    ], ["Qtd", "Material", "Medida", "Observação"])
    pos = tabela([
        ["Começo das janelas (x e y)", " · ".join(f(v) for v in janelas)],
        ["Eixo das paredes da grade", " · ".join(f(v) for v in paredes)],
        ["Eixo dos LEDs (x e y)", " · ".join(f(v) for v in leds[:12]) + " · …"],
        ["", "… " + " · ".join(f(v) for v in leds[12:])],
    ], ["Medida a partir da borda do tampo (mm)", "Posições"])
    eletrica = tabela([
        ["Controle e tela", "ESP32 DevKit (Wi-Fi próprio com a TV Box) · TV 20\" Full HD com TV Box Android, na torre"],
        ["Toque", "144 anéis de cobre · 12 × MPR121 (1 por bloco de 4 × 3) · multiplexador TCA9548A · fio do anel ≤ 15 cm"],
        ["LEDs", "576 × WS2812B 5 V em 4 faixas de 144 (GPIO 25, 26, 27 e 32 via 74AHCT125 + 330 Ω)"],
        ["Fonte", "5 V · 20 A · fusível 10 A + capacitor 1000 µF por faixa · o firmware limita o consumo a 15 A (75 W)"],
        ["Moedeiro (opcional)", "CH-926 no GPIO33, fonte própria de 12 V · 1 A; só aceita moeda no modo FICHA"],
    ])
    return f"""<!doctype html>
<html lang="pt-BR"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ficha técnica GRID BLAST</title>
<style>
@font-face {{ font-family: Sora; src: url("godot/fontes/Sora-Regular.ttf"); font-weight: 400; }}
@font-face {{ font-family: Sora; src: url("godot/fontes/Sora-SemiBold.ttf"); font-weight: 600; }}
@font-face {{ font-family: Sora; src: url("godot/fontes/Sora-ExtraBold.ttf"); font-weight: 800; }}
@font-face {{ font-family: Unbounded; src: url("godot/fontes/Unbounded-Black.ttf"); font-weight: 800; }}
:root {{ --tinta: {TINTA}; --ciano: {CIANO}; --rosa: {ROSA}; --cinza: #5b6275; --linha: #e3e6ee; }}
@page {{ size: A4; margin: 12mm 12mm 12mm 12mm; }}
* {{ box-sizing: border-box; }}
body {{ margin: 0; background: #fff; color: var(--tinta); font-family: Sora, sans-serif; font-size: 10.5pt; line-height: 1.4; }}
.pagina {{ page-break-after: always; }}
.pagina:last-child {{ page-break-after: auto; }}
header {{ display: flex; align-items: flex-end; justify-content: space-between; border-bottom: 3px solid var(--tinta); padding-bottom: 6px; margin-bottom: 12px; }}
h1 {{ font-family: Unbounded; font-weight: 800; font-size: 24pt; margin: 0; letter-spacing: -0.5px; }}
h1 .b {{ background: linear-gradient(90deg, #22E1FF, #8B5CFF, #FF3EA5); -webkit-background-clip: text; color: transparent; }}
header .sub {{ font-size: 10pt; color: var(--cinza); text-align: right; }}
h2 {{ font-family: Unbounded; font-weight: 800; font-size: 12pt; margin: 11px 0 5px; text-transform: uppercase; letter-spacing: 0.5px; }}
h2 small {{ font-family: Sora; font-weight: 400; text-transform: none; color: var(--cinza); font-size: 9pt; letter-spacing: 0; margin-left: 6px; }}
.nums {{ display: grid; grid-template-columns: repeat(3, 1fr); gap: 6px; margin-bottom: 4px; }}
.num {{ border: 1px solid var(--linha); border-left: 4px solid var(--ciano); border-radius: 6px; padding: 6px 10px; }}
.num:nth-child(even) {{ border-left-color: var(--rosa); }}
.num b {{ display: block; font-family: Unbounded; font-size: 15pt; font-weight: 800; }}
.num span {{ font-size: 8.5pt; color: var(--cinza); }}
svg {{ display: block; width: 100%; height: auto; }}
.fig {{ border: 1px solid var(--linha); border-radius: 8px; padding: 6px; }}
.leg {{ font-size: 8.5pt; color: var(--cinza); margin-top: 4px; }}
.leg i {{ display: inline-block; width: 18px; height: 0; border-top: 2px dashed var(--ciano); vertical-align: middle; margin: 0 4px 0 10px; }}
.leg i.r {{ border-top: 2.5px solid var(--rosa); }}
table {{ width: 100%; border-collapse: collapse; font-size: 9pt; }}
th {{ text-align: left; background: #f3f5f9; font-weight: 600; padding: 3px 6px; border-bottom: 1px solid var(--linha); }}
td {{ padding: 3px 6px; border-bottom: 1px solid var(--linha); vertical-align: top; }}
td:first-child {{ font-weight: 600; white-space: nowrap; }}
.duas {{ display: grid; grid-template-columns: 1fr 1.15fr; gap: 10px; align-items: start; }}
.nota {{ background: #fff6e8; border-left: 4px solid #f0a020; padding: 6px 10px; font-size: 9pt; border-radius: 4px; margin-top: 8px; }}
.pos td:last-child {{ font-variant-numeric: tabular-nums; font-size: 8.5pt; }}
.p2 table {{ font-size: 8.6pt; }}
.p2 td {{ padding: 2px 6px; }}
.corte svg {{ width: 86%; margin: 0 auto; }}
.quad svg {{ width: 88%; margin: 0 auto; }}
footer {{ margin-top: 8px; font-size: 8pt; color: var(--cinza); text-align: right; }}
</style></head><body>

<section class="pagina">
<header><h1>GRID <span class="b">BLAST</span></h1>
<div class="sub"><b>Ficha técnica da mesa</b><br>Lazer &amp; Sport · medidas em milímetros</div></header>
<div class="nums">{tiles}</div>
<h2>Vista de cima <small>tampo de {f(MESA, 0)} mm com a área de jogo centralizada</small></h2>
<div class="fig">{vista_de_cima()}
<div class="leg">Quadrados coloridos: pontos de entrada de cada jogador (2 × 2).<i></i>bloco de 4 × 3 ladrilhos = 1 MPR121<i class="r"></i>divisão das 4 faixas (LEDs e sensores)</div></div>
</section>

<section class="pagina p2">
<header><h1>GRID <span class="b">BLAST</span></h1><div class="sub"><b>Ficha técnica da mesa</b><br>ladrilho e camadas</div></header>
<div class="duas">
<div><h2>Um ladrilho <small>visto de cima</small></h2>
<div class="fig quad">{detalhe_quadrado()}
<div class="leg">Cobre: anel escondido sob a linha preta · azul: os 4 LEDs · círculo rosa: furo do fio · tracejado: eixo da parede.</div></div></div>
<div><h2>Medidas do ladrilho</h2>
{tabela([
    ["Centro a centro", f"{f(PASSO)} mm (2 LEDs da fita de 30 LEDs/m)"],
    ["Janela de luz", f"{f(JANELA)} × {f(JANELA)} mm"],
    ["Linha preta", f"{f(LINHA, 0)} mm (5 mm de cada lado)"],
    ["Anel de cobre", f"{f(ANEL, 0)} mm de largura, a {f(ANEL_RECUO, 0)} mm do eixo da linha; ~25 cm de fita por anel"],
    ["Folga entre anéis", "2 mm (não podem encostar)"],
    ["LEDs", f"2 × 2, a {f(LED_PASSO / 2)} mm da borda e {f(LED_PASSO)} mm entre eles"],
    ["Distância LED → difusor", f"{f(GRADE, 0)} mm (altura da grade: a luz se espalha e o ladrilho acende por igual)"],
])}
<div class="nota"><b>Por que {f(PASSO)} mm?</b> A fita de 30 LEDs/m tem um LED a cada {f(LED_PASSO)} mm. Com 2 LEDs por ladrilho, a fita passa <b>inteira, sem cortes</b> de um ladrilho para o outro: cada fileira é um pedaço de 24 LEDs = 80 cm.</div>
</div></div>
<h2>Corte lateral <small>altura real, 2 ladrilhos a partir da borda</small></h2>
<div class="fig corte">{corte()}</div>
<h2>Camadas, de baixo para cima</h2>
{tabela([
    ["1 · Eletrônica", "ESP32, TCA9548A, 12 MPR121, 74AHCT125 e fonte 5 V presos embaixo da base"],
    [f"2 · Base", f"MDF {f(BASE, 0)} mm, {f(MESA, 0)} × {f(MESA, 0)} mm"],
    ["3 · LEDs", "fita WS2812B colada na base, 24 fileiras de 24 LEDs"],
    ["4 · Grade", f"tiras de MDF {f(PAREDE, 0)} mm × {f(GRADE, 0)} mm de altura: cada ladrilho vira uma caixinha e a luz não vaza para o vizinho"],
    ["5 · Anéis de cobre", "colados embaixo do difusor, alinhados com as linhas pretas; 1 fio de cada anel desce pelo furo da base até a MPR121"],
    ["6 · Difusor", f"acrílico leitoso {f(DIFUSOR, 0)} mm"],
    ["7 · Máscara", f"acrílico preto {f(MASCARA, 0)} mm com as 144 janelas"],
])}
<h2>Elétrica e eletrônica</h2>
{eletrica}
</section>

<section class="pagina">
<header><h1>GRID <span class="b">BLAST</span></h1><div class="sub"><b>Ficha técnica da mesa</b><br>marcenaria, corte a laser e elétrica</div></header>
<h2>Resumo</h2>
{geral}
<h2>Lista de corte <small>mesa inteira (4 jogadores)</small></h2>
{corte_lista}
<h2>Posições para o corte a laser e a montagem <small>a partir da borda do tampo, iguais em x e em y</small></h2>
<div class="pos">{pos}</div>
<div class="nota"><b>A definir com o marceneiro:</b> a altura das pernas ou do gabinete (o projeto não fixa; mesas de toque em pé costumam ficar entre 75 e 85 cm do chão), o espaço livre embaixo da base para a fonte e as placas (mínimo ~8 cm) e a moldura em volta do tampo. Deixe ventilação para a fonte e uma tampa de acesso embaixo.</div>
<footer>GRID BLAST · Lazer &amp; Sport · gerado por arte_fonte/gerar_ficha_tecnica.py</footer>
</section>
</body></html>
"""


if __name__ == "__main__":
    with open(SAIDA, "w", encoding="utf-8") as fh:
        fh.write(html())
    print("ok:", SAIDA)
