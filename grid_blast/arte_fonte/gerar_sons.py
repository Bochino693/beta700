#!/usr/bin/env python3
"""GRID BLAST - gera a trilha e os efeitos sonoros (tudo original, sintetizado).

    python3 gerar_sons.py ../godot/sons

Precisa de numpy e do ffmpeg com libvorbis. Gera arquivos .ogg que o Godot
importa sozinho. Rode de novo se quiser mudar algum som: os numeros abaixo
(andamento, notas, volumes) sao o "arranjo".
"""
import os
import subprocess
import sys
import wave

import numpy as np

SR = 44100
rng = np.random.default_rng(2026)


# ---------------------------------------------------------------------------
#  osciladores e ajudantes
# ---------------------------------------------------------------------------

def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def amostras(seg):
    return int(round(seg * SR))


def tempo(n):
    return np.arange(n) / SR


def _blep(fase, dt):
    """correcao polyBLEP (tira o chiado de serrilhado da serra e do quadrado)"""
    c = np.zeros_like(fase)
    m = fase < dt
    x = fase[m] / dt[m] if np.ndim(dt) else fase[m] / dt
    c[m] = x + x - x * x - 1.0
    m2 = fase > 1.0 - (dt if not np.ndim(dt) else dt)
    if np.ndim(dt):
        m2 = fase > 1.0 - dt
        x = (fase[m2] - 1.0) / dt[m2]
    else:
        x = (fase[m2] - 1.0) / dt
    c[m2] = x * x + x + x + 1.0
    return c


def fase_de(freq, n):
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    return np.cumsum(f / SR) % 1.0, f / SR


def serra(freq, n, fase0=0.0):
    fase, dt = fase_de(freq, n)
    fase = (fase + fase0) % 1.0
    return 2.0 * fase - 1.0 - _blep(fase, dt)


def quadrada(freq, n, pw=0.5):
    fase, dt = fase_de(freq, n)
    a = 2.0 * fase - 1.0 - _blep(fase, dt)
    f2 = (fase + pw) % 1.0
    b = 2.0 * f2 - 1.0 - _blep(f2, dt)
    return (a - b) * 0.5


def seno(freq, n, fase0=0.0):
    fase, _ = fase_de(freq, n)
    return np.sin(2 * np.pi * (fase + fase0))


def triangulo(freq, n):
    fase, _ = fase_de(freq, n)
    return 2.0 * np.abs(2.0 * fase - 1.0) - 1.0


def ruido(n):
    return rng.uniform(-1.0, 1.0, n)


def filtro(x, corte, tipo="lp", ordem=2):
    """filtro sem fase (FFT); x ganha folga de zeros para nao embrulhar"""
    n = len(x)
    pad = min(n, 4096)
    xx = np.concatenate([x, np.zeros(pad)])
    X = np.fft.rfft(xx)
    f = np.fft.rfftfreq(len(xx), 1.0 / SR)
    f = np.maximum(f, 1e-3)
    if tipo == "lp":
        H = 1.0 / np.sqrt(1.0 + (f / corte) ** (2 * ordem))
    else:
        H = 1.0 / np.sqrt(1.0 + (corte / f) ** (2 * ordem))
    return np.fft.irfft(X * H, len(xx))[:n]


def passa_faixa(x, baixo, alto, ordem=2):
    return filtro(filtro(x, alto, "lp", ordem), baixo, "hp", ordem)


def env(n, a=0.005, d=0.1, s=0.0, r=0.05, solta=None):
    """ADSR em amostras. solta = quando a nota e solta (seg); None = no fim - r"""
    t = tempo(n)
    dur = n / SR
    if solta is None:
        solta = max(dur - r, a)
    e = np.where(t < a, t / max(a, 1e-6), s + (1.0 - s) * np.exp(-(t - a) / max(d, 1e-6)))
    nivel_solta = s + (1.0 - s) * np.exp(-(max(solta - a, 0.0)) / max(d, 1e-6)) if solta > a else solta / max(a, 1e-6)
    e = np.where(t >= solta, nivel_solta * np.exp(-(t - solta) / max(r / 4.0, 1e-6)), e)
    return e


def decai(n, tau):
    return np.exp(-tempo(n) / tau)


def suave_borda(x, ms=3.0):
    k = min(amostras(ms / 1000.0), len(x) // 2)
    if k > 0:
        x[:k] *= np.linspace(0, 1, k)
        x[-k:] *= np.linspace(1, 0, k)
    return x


def mixar(dest, sinal, pos, ganho=1.0, pan=0.0):
    """soma sinal mono (ou estereo Nx2) em dest estereo na amostra pos, embrulhando no fim"""
    if sinal.ndim == 1:
        l = sinal * ganho * np.sqrt(0.5 * (1.0 - pan))
        r = sinal * ganho * np.sqrt(0.5 * (1.0 + pan))
        st = np.stack([l, r], axis=1) * np.sqrt(2.0)
    else:
        st = sinal * ganho
    n = len(st)
    total = len(dest)
    fim = pos + n
    if fim <= total:
        dest[pos:fim] += st
    else:
        cabe = total - pos
        dest[pos:] += st[:cabe]
        dest[: n - cabe] += st[cabe:]


def reverb(x, rt=1.8, mistura=0.2, pre=0.02, brilho=5000.0, laco=True):
    """reverb por convolucao com cauda de ruido; laco=True embrulha a cauda no comeco"""
    n_ir = amostras(rt)
    ir = np.zeros((n_ir + amostras(pre), 2))
    for c in range(2):
        cauda = ruido(n_ir) * np.exp(-6.9 * tempo(n_ir) / rt)
        cauda = filtro(cauda, brilho, "lp", 1)
        ir[amostras(pre):, c] = cauda
    ir /= np.sqrt(np.sum(ir ** 2) / 2.0) + 1e-9
    n = len(x)
    tam = 1 << int(np.ceil(np.log2(n + len(ir))))
    saida = np.zeros((n + len(ir), 2))
    for c in range(2):
        y = np.fft.irfft(np.fft.rfft(x[:, c], tam) * np.fft.rfft(ir[:, c], tam), tam)[: n + len(ir)]
        saida[:, c] = y
    molhado = saida[:n].copy()
    if laco:
        resto = saida[n:]
        k = min(len(resto), n)
        molhado[:k] += resto[:k]
    else:
        x = np.concatenate([x, np.zeros((len(ir), 2))])
        molhado = saida
    return x * (1.0 - mistura * 0.5) + molhado * mistura


def eco(x, atraso, retorno=0.35, vezes=4, pingpong=True):
    """eco embrulhado (para trilhas em laco)"""
    y = x.copy()
    k = amostras(atraso)
    g = 1.0
    for i in range(1, vezes + 1):
        g *= retorno
        z = np.roll(x, k * i, axis=0) * g
        if pingpong and i % 2 == 1:
            z = z[:, ::-1]
        y += filtro_st(z, 4500.0 - 600.0 * i)
    return y


def filtro_st(x, corte, tipo="lp"):
    return np.stack([filtro(x[:, 0], corte, tipo), filtro(x[:, 1], corte, tipo)], axis=1)


def limitar(x, teto=0.89):
    pico = np.max(np.abs(x)) + 1e-9
    x = x / pico
    x = np.tanh(x * 1.25) / np.tanh(1.25)
    return x * teto


def salvar_ogg(caminho, x, qualidade=6):
    if x.ndim == 1:
        canais = 1
        dados = x
    else:
        canais = 2
        dados = x.reshape(-1)
    pcm = np.clip(dados * 32767.0, -32768, 32767).astype("<i2")
    wav = caminho[:-4] + ".tmp.wav"
    with wave.open(wav, "wb") as w:
        w.setnchannels(canais)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", str(qualidade), caminho],
                   check=True)
    os.remove(wav)
    print(f"  {os.path.basename(caminho):24s} {len(x) / SR:5.2f} s  {os.path.getsize(caminho) // 1024:5d} KB")


# ---------------------------------------------------------------------------
#  instrumentos
# ---------------------------------------------------------------------------

def bumbo(forte=1.0, dur=0.42):
    n = amostras(dur)
    t = tempo(n)
    f = 46.0 + 118.0 * np.exp(-t / 0.035)
    corpo = seno(f, n) * decai(n, 0.16 * forte + 0.05)
    clique = filtro(ruido(n), 3500, "hp") * decai(n, 0.004) * 0.5
    return suave_borda(np.tanh((corpo + clique) * 1.6) * 0.9)


def palma(dur=0.32):
    n = amostras(dur)
    r = passa_faixa(ruido(n), 900, 5200)
    e = np.zeros(n)
    for k, atraso in enumerate([0.0, 0.011, 0.022, 0.031]):
        i = amostras(atraso)
        e[i:] += decai(n - i, 0.007 if k < 3 else 0.09)
    corpo = seno(190.0, n) * decai(n, 0.03) * 0.3
    return suave_borda((r * e * 0.8 + corpo))


def chimbal(aberto=False):
    dur = 0.28 if aberto else 0.06
    n = amostras(dur)
    metal = sum(quadrada(f, n) for f in (3150.0, 4700.0, 6230.0, 7400.0, 8800.0)) * 0.2
    s = filtro(metal * 0.6 + ruido(n) * 0.7, 7000.0, "hp", 3)
    return suave_borda(s * decai(n, 0.09 if aberto else 0.018) * 0.6)


def baixo(midi, dur, brilho=520.0):
    n = amostras(dur + 0.05)
    f = hz(midi)
    s = serra(f, n) * 0.55 + seno(f, n) * 0.8 + quadrada(f * 0.5, n) * 0.25
    s = filtro(s, brilho, "lp", 2)
    return suave_borda(s * env(n, 0.004, 0.18, 0.55, 0.06, solta=dur))


def pluck(midi, dur, brilho=2600.0, onda="serra"):
    n = amostras(dur + 0.25)
    f = hz(midi)
    if onda == "serra":
        s = serra(f, n) * 0.6 + serra(f * 1.004, n, 0.3) * 0.4
    else:
        s = quadrada(f, n, 0.35) * 0.7 + seno(f * 2, n) * 0.15
    s = filtro(s, brilho, "lp", 2)
    return suave_borda(s * env(n, 0.002, 0.12, 0.0, 0.1, solta=dur))


def pad(notas, dur, brilho=1500.0, ataque=0.5):
    n = amostras(dur + 1.2)
    st = np.zeros((n, 2))
    for k, m in enumerate(notas):
        f = hz(m)
        for v, (detune, pan) in enumerate([(-0.11, -0.8), (-0.04, -0.3), (0.0, 0.0), (0.05, 0.35), (0.12, 0.8)]):
            fr = f * 2.0 ** (detune / 12.0)
            s = serra(fr, n, rng.uniform()) * 0.22
            mixar(st, s, 0, 1.0, pan)
    st = filtro_st(st, brilho)
    e = env(n, ataque, 2.0, 0.75, 1.0, solta=dur)
    return st * e[:, None] / max(1, len(notas))


def lead(midi, dur, brilho=3800.0):
    n = amostras(dur + 0.3)
    f = hz(midi)
    t = tempo(n)
    vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.15) * 4.0, 0, 1)
    s = quadrada(f * vib, n, 0.5) * 0.5 + serra(f * vib * 1.003, n) * 0.4 + seno(f * 2 * vib, n) * 0.1
    s = filtro(s, brilho, "lp", 2)
    return suave_borda(s * env(n, 0.01, 0.3, 0.6, 0.18, solta=dur))


def bomba_cauda(n_total, pos_bumbos, quanto=0.55, tau=0.16):
    """ganho de 'respiro' (sidechain): abaixa o resto quando o bumbo bate"""
    g = np.ones(n_total)
    t = tempo(amostras(0.6))
    curva = 1.0 - quanto * np.exp(-t / tau)
    for p in pos_bumbos:
        k = min(len(curva), n_total - p)
        g[p:p + k] = np.minimum(g[p:p + k], curva[:k])
        if k < len(curva):
            g[: len(curva) - k] = np.minimum(g[: len(curva) - k], curva[k:])
    return g


# ---------------------------------------------------------------------------
#  as trilhas
# ---------------------------------------------------------------------------

ACORDES = {
    "Am": ([57, 60, 64, 69], 33),
    "F": ([53, 57, 60, 65], 29),
    "C": ([55, 60, 64, 67], 36),
    "G": ([55, 59, 62, 67], 31),
    "Dm": ([53, 57, 62, 65], 38),
    "E": ([56, 59, 64, 68], 28),
}


def trilha_vitrine():
    """vitrine e menus: 100 BPM, clima de neon calmo"""
    bpm = 100.0
    batida = 60.0 / bpm
    compasso = batida * 4
    prog = ["Am", "F", "C", "G", "Am", "F", "Dm", "E"]
    total = amostras(compasso * len(prog))
    bat = np.zeros((total, 2))
    harm = np.zeros((total, 2))
    arp = np.zeros((total, 2))
    bumbos = []
    for b, nome in enumerate(prog):
        notas, raiz = ACORDES[nome]
        t0 = b * compasso
        mixar(harm, pad(notas, compasso * 0.98, 1400.0, 0.6), amostras(t0), 0.55)
        for k in range(2):
            p = amostras(t0 + k * 2 * batida)
            mixar(harm, baixo(raiz + 12, batida * 1.6, 420.0), p, 0.6)
        mixar(harm, baixo(raiz + 24, batida * 0.4, 600.0), amostras(t0 + 3.5 * batida), 0.35)
        sobe = notas + [m + 12 for m in notas]
        padrao = [0, 2, 4, 3, 5, 4, 6, 7]
        for k in range(8):
            m = sobe[padrao[k] % len(sobe)] + 12
            mixar(arp, pluck(m, batida * 0.45, 2200.0, "quadrado"), amostras(t0 + k * batida / 2), 0.22,
                  -0.4 if k % 2 == 0 else 0.4)
        for k in range(4):
            p = amostras(t0 + k * batida)
            if k in (0, 2):
                mixar(bat, bumbo(0.8), p, 0.75)
                bumbos.append(p)
            else:
                mixar(bat, palma(), p, 0.3, 0.1)
            mixar(bat, chimbal(), amostras(t0 + (k + 0.5) * batida), 0.18, 0.3)
    g = bomba_cauda(total, bumbos, 0.35, 0.2)
    harm *= g[:, None]
    arp = eco(arp, batida * 0.75, 0.38, 4)
    mix = bat + harm + arp
    mix = reverb(mix, 2.4, 0.28, 0.03, 4200.0)
    return limitar(mix, 0.72)


def trilha_jogo():
    """partida: 124 BPM, bumbo reto, baixo pulsando e um tema no fim"""
    bpm = 124.0
    batida = 60.0 / bpm
    s16 = batida / 4
    compasso = batida * 4
    prog = ["Am", "F", "C", "G", "Am", "F", "G", "E"]
    total = amostras(compasso * len(prog))
    bat = np.zeros((total, 2))
    bx = np.zeros((total, 2))
    harm = np.zeros((total, 2))
    arp = np.zeros((total, 2))
    tema = np.zeros((total, 2))
    bumbos = []
    for b, nome in enumerate(prog):
        notas, raiz = ACORDES[nome]
        t0 = b * compasso
        mixar(harm, pad(notas, compasso * 0.98, 2000.0, 0.25), amostras(t0), 0.3)
        for k in range(16):
            p = amostras(t0 + k * s16)
            if k % 4 == 0:
                mixar(bat, bumbo(1.0), p, 0.95)
                bumbos.append(p)
            if k in (4, 12):
                mixar(bat, palma(), p, 0.5, 0.05)
            if k % 4 == 2:
                mixar(bat, chimbal(True), p, 0.2, 0.25)
            else:
                mixar(bat, chimbal(), p, 0.13 if k % 2 else 0.08, -0.25)
            if k % 4 != 0:
                oit = 12 if k % 2 else 0
                mixar(bx, baixo(raiz + 12 + oit, s16 * 0.8, 700.0), p, 0.5)
        sobe = notas + [m + 12 for m in notas] + [m + 24 for m in notas]
        for k in range(16):
            idx = [0, 1, 2, 3, 4, 3, 2, 1, 2, 3, 4, 5, 6, 5, 4, 3][k]
            mixar(arp, pluck(sobe[idx] + 12, s16 * 0.6, 3000.0), amostras(t0 + k * s16), 0.13,
                  -0.5 if k % 2 == 0 else 0.5)
    # tema (compassos 5 a 8), notas em colcheias: (compasso, posicao em 1/8, nota, duracao em 1/8)
    melodia = [
        (4, 0, 76, 1), (4, 1, 74, 1), (4, 2, 72, 2), (4, 4, 69, 2), (4, 6, 72, 2),
        (5, 0, 72, 1), (5, 1, 74, 1), (5, 2, 77, 3), (5, 5, 76, 1), (5, 6, 74, 2),
        (6, 0, 79, 2), (6, 2, 76, 1), (6, 3, 74, 1), (6, 4, 72, 2), (6, 6, 74, 2),
        (7, 0, 71, 3), (7, 3, 74, 1), (7, 4, 76, 4),
    ]
    oit = batida / 2
    for comp, pos, nota, dur in melodia:
        mixar(tema, lead(nota, dur * oit * 0.92), amostras(comp * compasso + pos * oit), 0.22, 0.0)
    g = bomba_cauda(total, bumbos, 0.6, 0.13)
    bx *= g[:, None]
    harm *= g[:, None]
    arp *= (0.4 + 0.6 * g)[:, None]
    arp = eco(arp, batida * 0.75, 0.3, 3)
    tema = eco(tema, batida * 0.75, 0.28, 3)
    mix = bat + bx + harm + arp + tema
    mix = reverb(mix, 1.6, 0.16, 0.02, 5000.0)
    return limitar(mix, 0.75)


# ---------------------------------------------------------------------------
#  efeitos
# ---------------------------------------------------------------------------

def fx_toque():
    n = amostras(0.12)
    s = seno(1318.5, n) * 0.7 + seno(1975.5, n) * 0.3 * decai(n, 0.02)
    return s * env(n, 0.002, 0.04, 0.0, 0.03)


def fx_selecionar():
    out = np.zeros(amostras(0.5))
    for i, m in enumerate([88, 95]):
        n = amostras(0.38)
        s = (seno(hz(m), n) * 0.6 + seno(hz(m) * 2.0, n) * 0.25 + triangulo(hz(m), n) * 0.2) * decai(n, 0.11)
        p = amostras(i * 0.07)
        out[p:p + n] += s[: len(out) - p]
    return out


def fx_whoosh():
    n = amostras(0.55)
    t = tempo(n)
    r = ruido(n)
    partes = []
    for k in range(8):
        a, b = k * n // 8, (k + 1) * n // 8
        corte = 400.0 + 5200.0 * (k / 7.0) ** 1.6
        partes.append(filtro(r, corte, "lp", 2)[a:b])
    s = np.concatenate(partes)
    e = np.sin(np.pi * np.clip(t / (n / SR), 0, 1)) ** 2
    return filtro(s, 250.0, "hp", 1) * e * 0.9


def fx_bip(alto=False):
    n = amostras(0.2)
    f = 1760.0 if alto else 880.0
    s = quadrada(f, n, 0.5) * 0.35 + seno(f, n) * 0.5
    return filtro(s, 4000.0) * env(n, 0.002, 0.08, 0.3, 0.06)


def fx_vai():
    n = amostras(0.9)
    out = np.zeros(n)
    for m in [69, 73, 76, 81]:
        out += serra(hz(m), n) * 0.25 + serra(hz(m) * 1.006, n) * 0.2
    t = tempo(n)
    out = filtro(out, 3500.0) * env(n, 0.005, 0.3, 0.25, 0.3)
    sobe = seno(220.0 * 2.0 ** (t * 6.0), n) * 0.0
    ataque = filtro(ruido(n), 2000.0, "hp") * decai(n, 0.06) * 0.6
    return out + ataque + sobe


def fx_pinta():
    n = amostras(0.13)
    t = tempo(n)
    f = 520.0 + 700.0 * np.exp(-t / 0.018)
    s = seno(f, n) * 0.85 + seno(f * 2.0, n) * 0.15
    clique = filtro(ruido(n), 2500.0, "hp") * decai(n, 0.003) * 0.4
    return (s * decai(n, 0.045) + clique)


def fx_salva():
    out = np.zeros(amostras(0.45))
    for i, m in enumerate([84, 88, 91, 96]):
        n = amostras(0.25)
        s = (seno(hz(m), n) + 0.3 * seno(hz(m) * 2.76, n)) * decai(n, 0.06) * 0.5
        p = amostras(i * 0.045)
        out[p:p + n] += s
    return out


def fx_bomba():
    n = amostras(1.0)
    t = tempo(n)
    boom = seno(32.0 + 90.0 * np.exp(-t / 0.08), n) * decai(n, 0.35)
    estouro = filtro(ruido(n), 1800.0, "lp", 1) * decai(n, 0.12)
    respingo = passa_faixa(ruido(n), 1500.0, 7000.0) * decai(n, 0.05) * 0.5
    return np.tanh((boom * 1.1 + estouro * 0.7 + respingo) * 1.5) * 0.85


def fx_ouro():
    out = np.zeros(amostras(0.6))
    for i, m in enumerate([83, 88, 95]):
        n = amostras(0.4)
        s = (quadrada(hz(m), n, 0.5) * 0.25 + seno(hz(m), n) * 0.5 + seno(hz(m) * 3.0, n) * 0.12) * decai(n, 0.12)
        p = amostras(i * 0.06)
        out[p:p + n] += filtro(s, 6000.0)
    return out


def fx_gota():
    n = amostras(0.12)
    t = tempo(n)
    f = 700.0 + 900.0 * (1.0 - np.exp(-t / 0.02))
    return seno(f, n) * env(n, 0.002, 0.04, 0.0, 0.03) * 0.9


def fx_erro():
    n = amostras(0.38)
    t = tempo(n)
    f = 196.0 * 2.0 ** (-t * 2.2)
    s = serra(f, n) * 0.5 + quadrada(f * 1.01, n) * 0.4
    return filtro(s, 1200.0) * env(n, 0.004, 0.2, 0.4, 0.1)


def fx_rebate():
    n = amostras(0.11)
    s = triangulo(740.0, n) * 0.7 + seno(1480.0, n) * 0.25
    clique = filtro(ruido(n), 3000.0, "hp") * decai(n, 0.002) * 0.6
    return s * decai(n, 0.03) + clique


def fx_gol():
    out = np.zeros(amostras(0.9))
    for i, m in enumerate([72, 67, 60]):
        n = amostras(0.35)
        s = filtro(serra(hz(m), n) * 0.5 + quadrada(hz(m) * 0.5, n) * 0.3, 2200.0) * env(n, 0.004, 0.12, 0.3, 0.1)
        p = amostras(i * 0.12)
        out[p:p + n] += s
    out += filtro(ruido(len(out)), 900.0) * decai(len(out), 0.15) * 0.3
    return out


def fx_tique():
    n = amostras(0.07)
    s = seno(1600.0, n) * 0.6 + filtro(ruido(n), 4000.0, "hp") * 0.3
    return s * decai(n, 0.012)


def fx_combo():
    n = amostras(0.4)
    t = tempo(n)
    f = 400.0 * 2.0 ** (t * 7.5)
    s = quadrada(f, n, 0.3) * 0.35 + seno(f * 2.0, n) * 0.25
    return filtro(s, 5000.0) * env(n, 0.005, 0.3, 0.3, 0.08)


def _fanfarra(notas, acorde, dur_final):
    """notas = [(midi, inicio, dur)] + acorde final sustentado"""
    tot = amostras(max(i + d for _, i, d in notas) + dur_final + 0.8)
    out = np.zeros((tot, 2))
    for m, ini, d in notas:
        n = amostras(d + 0.2)
        s = serra(hz(m), n) * 0.4 + serra(hz(m) * 1.005, n) * 0.3 + quadrada(hz(m) * 0.5, n) * 0.2
        s = filtro(s, 3200.0) * env(n, 0.01, 0.2, 0.6, 0.12, solta=d)
        mixar(out, s, amostras(ini), 0.5)
    ini = max(i + d for _, i, d in notas)
    for k, m in enumerate(acorde):
        n = amostras(dur_final + 0.6)
        s = serra(hz(m), n) * 0.3 + serra(hz(m) * 1.007, n) * 0.25 + seno(hz(m), n) * 0.3
        s = filtro(s, 2600.0) * env(n, 0.02, 0.8, 0.5, 0.5, solta=dur_final)
        mixar(out, s, amostras(ini), 0.3, (k - 1.5) * 0.4)
    brilho = np.zeros((tot, 2))
    for k in range(10):
        m = acorde[k % len(acorde)] + 24
        n = amostras(0.2)
        s = seno(hz(m), n) * decai(n, 0.05) * 0.25
        mixar(brilho, s, amostras(ini + k * 0.07), 1.0, -0.8 + 0.16 * k)
    return limitar(reverb(out + brilho, 1.4, 0.22, 0.02, 6000.0, laco=False), 0.85)


def fx_vitoria():
    s = [(67, 0.0, 0.12), (72, 0.13, 0.12), (76, 0.26, 0.12), (79, 0.39, 0.3), (76, 0.72, 0.12), (79, 0.85, 0.12)]
    return _fanfarra(s, [60, 67, 72, 76, 84], 1.1)


def fx_recorde():
    s = [(72, 0.0, 0.1), (76, 0.1, 0.1), (79, 0.2, 0.1), (84, 0.3, 0.25), (83, 0.6, 0.1), (84, 0.7, 0.1),
         (86, 0.8, 0.1), (88, 0.9, 0.45)]
    return _fanfarra(s, [64, 72, 76, 79, 88], 1.6)


def fx_fim():
    n = amostras(1.4)
    out = np.zeros(n)
    for m in [57, 64, 69, 72]:
        out += serra(hz(m), n) * 0.22 + serra(hz(m) * 0.997, n) * 0.18
    t = tempo(n)
    corte = 600.0 + 3000.0 * np.clip(t * 2.0, 0, 1)
    partes = []
    for k in range(10):
        a, b = k * n // 10, (k + 1) * n // 10
        partes.append(filtro(out, float(np.mean(corte[a:b])))[a:b])
    out = np.concatenate(partes)
    return out * env(n, 0.06, 0.6, 0.4, 0.5)


# ---------------------------------------------------------------------------

def main():
    destino = sys.argv[1] if len(sys.argv) > 1 else "../godot/sons"
    os.makedirs(destino, exist_ok=True)
    print("trilhas:")
    salvar_ogg(os.path.join(destino, "musica_vitrine.ogg"), trilha_vitrine(), 5)
    salvar_ogg(os.path.join(destino, "musica_jogo.ogg"), trilha_jogo(), 5)
    print("efeitos:")
    efeitos = {
        "toque": fx_toque(), "selecionar": fx_selecionar(), "whoosh": fx_whoosh(), "bip": fx_bip(),
        "bip_alto": fx_bip(True), "vai": fx_vai(), "pinta": fx_pinta(), "salva": fx_salva(),
        "bomba": fx_bomba(), "ouro": fx_ouro(), "gota": fx_gota(), "erro": fx_erro(), "rebate": fx_rebate(),
        "gol": fx_gol(), "tique": fx_tique(), "combo": fx_combo(), "fim": fx_fim(),
    }
    for nome, x in efeitos.items():
        x = suave_borda(np.asarray(x, dtype=float), 2.0)
        x = x / (np.max(np.abs(x)) + 1e-9) * 0.85
        salvar_ogg(os.path.join(destino, f"fx_{nome}.ogg"), x, 5)
    salvar_ogg(os.path.join(destino, "fx_vitoria.ogg"), fx_vitoria(), 6)
    salvar_ogg(os.path.join(destino, "fx_recorde.ogg"), fx_recorde(), 6)


if __name__ == "__main__":
    main()
