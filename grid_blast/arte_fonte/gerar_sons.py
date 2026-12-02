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
    with np.errstate(over="ignore", invalid="ignore"):
        cai = np.exp(-np.maximum(t - a, 0.0) / max(d, 1e-6))
    e = np.where(t < a, t / max(a, 1e-6), s + (1.0 - s) * cai)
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


def sino(midi, dur, tau=0.35, brilho=0.12):
    """sino/marimba suave: seno com um pouco de harmonico, ataque macio"""
    n = amostras(dur)
    f = hz(midi) if midi < 200 else midi
    s = seno(f, n) + brilho * seno(f * 2.0, n) * decai(n, tau * 0.4) + 0.05 * seno(f * 3.01, n) * decai(n, tau * 0.2)
    return s * env(n, 0.004, 0.0, 1.0, 0.02) * decai(n, tau)


def fm(freq, dur, razao=2.0, indice=2.5, tau=0.3, tau_ind=0.08):
    """sino FM moderno: o brilho (indice) cai rapido, o corpo fica"""
    n = amostras(dur)
    t = tempo(n)
    ind = indice * np.exp(-t / tau_ind)
    mod = np.sin(2 * np.pi * freq * razao * t) * ind
    s = np.sin(2 * np.pi * freq * t + mod)
    return s * env(n, 0.002, 0.0, 1.0, 0.03) * decai(n, tau)


def supersaw(freq, n, vozes=5, detune=0.18):
    s = np.zeros(n)
    for v in range(vozes):
        d = (v - (vozes - 1) / 2) / max(1, (vozes - 1) / 2) * detune
        s += serra(freq * 2.0 ** (d / 12.0), n, rng.uniform())
    return s / vozes


def varrer(x, c0, c1, partes=16):
    """filtro passa-baixa que abre (ou fecha) ao longo do som"""
    n = len(x)
    out = np.zeros_like(x)
    for k in range(partes):
        a, b = k * n // partes, (k + 1) * n // partes
        u = (k + 0.5) / partes
        corte = c0 * (c1 / c0) ** u
        out[a:b] = filtro(x, corte, "lp", 2)[a:b]
    return out


def estereo(x, rt=0.9, mistura=0.25, largura=0.012):
    """mono -> estereo com um pouco de espaco (cauda curta)"""
    d = amostras(largura)
    l = x
    r = np.concatenate([np.zeros(d), x[:-d]]) if d > 0 else x
    st = np.stack([l, r * 0.92 + l * 0.08], axis=1)
    return reverb(st, rt, mistura, 0.01, 5200.0, laco=False)


def pluck_fm(midi, dur, brilho=1.0):
    f = hz(midi)
    n = amostras(dur)
    corpo = fm(f, dur, 1.0, 1.6 * brilho, dur * 0.5, 0.05) * 0.7
    ataque = fm(f, dur, 3.0, 2.0 * brilho, 0.06, 0.02) * 0.3
    sub = seno(f * 0.5, n) * decai(n, dur * 0.3) * 0.2
    return (corpo + ataque + sub) * env(n, 0.003, 0.0, 1.0, 0.05)


def pad_moderno(notas, dur, corte=1600.0, ataque=0.4):
    n = amostras(dur + 0.8)
    st = np.zeros((n, 2))
    for m in notas:
        for pan in (-0.6, 0.6):
            sw = supersaw(hz(m), n, 5, 0.16) * 0.25
            mixar(st, sw, 0, 1.0, pan)
    st = filtro_st(st, corte)
    e = env(n, ataque, 1.5, 0.8, 0.8, solta=dur)
    return st * e[:, None] / max(1, len(notas))


def sub_baixo(midi, dur, brilho=420.0):
    n = amostras(dur + 0.04)
    f = hz(midi)
    s = seno(f, n) * 0.85 + filtro(serra(f, n), brilho, "lp", 2) * 0.35
    return suave_borda(s * env(n, 0.004, 0.12, 0.7, 0.05, solta=dur))


def bumbo_moderno(forte=1.0):
    n = amostras(0.45)
    t = tempo(n)
    f = 48.0 + 110.0 * np.exp(-t / 0.03)
    corpo = seno(f, n) * decai(n, 0.22) * forte
    clique = filtro(ruido(n), 2500.0, "hp") * decai(n, 0.003) * 0.25
    return suave_borda(np.tanh((corpo + clique) * 1.4) * 0.9)


def palma_macia():
    return filtro(palma(), 3800.0, "lp", 2) * 0.9


def chimbal_macio(aberto=False):
    return filtro(chimbal(aberto), 9000.0, "lp", 1)


ACORDES_MOD = {
    "Am": ([57, 60, 64, 67, 71], 33), "F": ([53, 57, 60, 64, 67], 29), "C": ([55, 60, 64, 67, 71], 36),
    "G": ([55, 59, 62, 66, 69], 31), "Dm": ([53, 57, 60, 62, 65], 38), "E": ([56, 59, 64, 68, 71], 28),
    "Em": ([55, 59, 62, 64, 67], 28),
}


def trilha(bpm, prog, energia, lead=None):
    """trilha synthwave em laco: bumbo, palma, chimbal macio, baixo com respiro,
    pad largo, arpejo FM com eco e (opcional) um tema"""
    batida = 60.0 / bpm
    s16 = batida / 4
    compasso = batida * 4
    total = amostras(compasso * len(prog))
    bat = np.zeros((total, 2))
    bx = np.zeros((total, 2))
    harm = np.zeros((total, 2))
    arp = np.zeros((total, 2))
    tema = np.zeros((total, 2))
    bumbos = []
    for b, nome in enumerate(prog):
        notas, raiz = ACORDES_MOD[nome]
        t0 = b * compasso
        mixar(harm, pad_moderno(notas[:4], compasso * 0.98, 1300.0 + 700.0 * energia, 0.3), amostras(t0), 0.5)
        for k in range(16):
            p = amostras(t0 + k * s16)
            if energia >= 1.0:
                if k % 4 == 0:
                    mixar(bat, bumbo_moderno(1.0), p, 0.75)
                    bumbos.append(p)
                if k in (4, 12):
                    mixar(bat, palma_macia(), p, 0.22, 0.05)
                if k % 4 == 2:
                    mixar(bat, chimbal_macio(True), p, 0.07, 0.3)
                elif k % 2 == 1:
                    mixar(bat, chimbal_macio(), p, 0.035, -0.3)
                if k % 4 != 0:
                    mixar(bx, sub_baixo(raiz + 12, s16 * 0.85), p, 0.55)
            else:
                if k in (0, 10):
                    mixar(bat, bumbo_moderno(0.8), p, 0.55)
                    bumbos.append(p)
                if k in (4, 12):
                    mixar(bat, palma_macia(), p, 0.14, 0.05)
                if k % 2 == 1:
                    mixar(bat, chimbal_macio(), p, 0.025, -0.3)
                if k in (0, 3, 6, 10, 14):
                    mixar(bx, sub_baixo(raiz + 12, s16 * 2.4), p, 0.5)
        sobe = notas + [m + 12 for m in notas]
        padrao = [0, 2, 4, 2, 5, 4, 6, 4, 0, 2, 4, 7, 5, 4, 2, 4]
        passo = 1 if energia >= 1.0 else 2
        for k in range(0, 16, passo):
            m = sobe[padrao[k] % len(sobe)] + 12
            mixar(arp, pluck_fm(m, s16 * 2.2, 0.8), amostras(t0 + k * s16), 0.11 if energia >= 1.0 else 0.13,
                  -0.45 if (k // passo) % 2 == 0 else 0.45)
    if lead:
        oit = batida / 2
        for comp, pos, nota, dur in lead:
            mixar(tema, fm(hz(nota), dur * oit + 0.4, 1.0, 1.2, dur * oit * 0.9 + 0.2, 0.15) * 0.8,
                  amostras(comp * compasso + pos * oit), 0.16, 0.0)
    g = bomba_cauda(total, bumbos, 0.5, 0.14)
    bx *= g[:, None]
    harm *= g[:, None]
    arp *= (0.5 + 0.5 * g)[:, None]
    arp = eco(arp, batida * 0.75, 0.3, 3)
    tema = eco(tema, batida * 0.75, 0.25, 2)
    mix = bat + bx + harm + arp + tema
    mix = reverb(mix, 2.0, 0.22, 0.02, 4500.0)
    mix = filtro_st(mix, 12000.0)
    return limitar(mix, 0.6)


TEMA_JOGO = [
    (4, 0, 76, 1), (4, 1, 79, 1), (4, 2, 81, 2), (4, 4, 79, 1), (4, 5, 76, 1), (4, 6, 74, 2),
    (5, 0, 72, 2), (5, 2, 74, 1), (5, 3, 76, 1), (5, 4, 77, 2), (5, 6, 76, 2),
    (6, 0, 79, 1), (6, 1, 81, 1), (6, 2, 83, 2), (6, 4, 81, 1), (6, 5, 79, 1), (6, 6, 76, 2),
    (7, 0, 76, 3), (7, 3, 74, 1), (7, 4, 76, 4),
]


def trilha_vitrine():
    """vitrine e escolha do jogo: 100 BPM, synthwave calma"""
    return trilha(100.0, ["Am", "F", "C", "G", "Am", "F", "Dm", "E"], 0.6)


def trilha_jogo():
    """partida: 120 BPM, animada, com tema"""
    return trilha(120.0, ["Am", "F", "C", "G", "Am", "F", "G", "E"], 1.0, TEMA_JOGO)


# ---------------------------------------------------------------------------
#  efeitos: modernos e macios (sinos FM, plucks, impactos com cauda curta).
#  VOLUME_FX = volume de cada um: os que repetem muito ficam baixinhos.
# ---------------------------------------------------------------------------

VOLUME_FX = {
    "acerto": 0.34, "nota": 0.34, "pinta": 0.3, "ouro": 0.42, "combo": 0.38, "vermelho": 0.42, "erro": 0.3,
    "salva": 0.3, "conta": 0.42, "vai": 0.55, "nivel": 0.45, "faixa": 0.2, "vez": 0.3, "ficha": 0.5,
    "sem_ficha": 0.3, "entrou": 0.45, "voto": 0.32, "tecla": 0.22, "selecionar": 0.4, "escolha": 0.5,
    "tique": 0.18, "fim": 0.42, "whoosh": 0.16, "batatinha": 0.5, "parou": 0.55, "cadeiras": 0.42, "lider": 0.45,
}


def _junta(partes, dur):
    out = np.zeros(amostras(dur))
    for ini, x in partes:
        p = amostras(ini)
        k = min(len(x), len(out) - p)
        out[p:p + k] += x[:k]
    return out


def fx_acerto():      # tocado com o tom subindo pela escala pentatonica
    corpo = pluck_fm(72, 0.4, 1.1)
    brilho = 0.22 * fm(hz(84), 0.25, 3.0, 1.2, 0.05, 0.02)
    sub = 0.25 * seno(hz(48), amostras(0.12)) * decai(amostras(0.12), 0.03)
    return estereo(_junta([(0.0, corpo), (0.0, brilho), (0.0, sub)], 0.42), 0.8, 0.2)


def fx_nota():
    return estereo(fm(hz(72), 0.45, 1.0, 0.8, 0.22, 0.05) + 0.15 * seno(hz(72) * 4, amostras(0.45)) * decai(amostras(0.45), 0.03), 0.9, 0.2)


def fx_pinta():
    return estereo(pluck_fm(67, 0.3, 0.7), 0.6, 0.15)


def fx_ouro():
    partes = [(i * 0.045, fm(hz(m), 0.5, 3.5, 1.2, 0.18, 0.04)) for i, m in enumerate([84, 88, 91, 96, 100])]
    x = _junta(partes, 0.8)
    n = len(x)
    brilho = filtro(ruido(n), 7000.0, "hp") * env(n, 0.05, 0.25, 0.0, 0.1) * 0.08
    return estereo(x + brilho, 1.2, 0.3)


def fx_combo():
    partes = [(i * 0.06, pluck_fm(m, 0.35, 0.9)) for i, m in enumerate([72, 76, 79, 84])]
    return estereo(_junta(partes, 0.7), 1.0, 0.25)


def fx_vermelho():
    """erro: 'uou-uou' descendo, grave e redondo (avisa sem doer no ouvido)"""
    n = amostras(0.55)
    t = tempo(n)
    f = np.where(t < 0.16, 330.0, 247.0) * 2.0 ** (-t * 0.6)
    voz = filtro(serra(f, n) * 0.5 + seno(f, n) * 0.6, 1400.0, "lp", 2)
    voz *= env(n, 0.01, 0.0, 1.0, 0.08) * (0.65 + 0.35 * (t > 0.16)) * decai(n, 0.35)
    baque = seno(90.0 * 2.0 ** (-t * 3.0), n) * decai(n, 0.08) * 0.7
    return estereo(voz + baque, 0.5, 0.12)


def fx_erro():
    return estereo(_junta([(0.0, fm(hz(67), 0.3, 1.0, 0.8, 0.1, 0.04)), (0.12, fm(hz(63), 0.4, 1.0, 0.8, 0.14, 0.04))], 0.6), 0.6, 0.15)


def fx_salva():
    return estereo(_junta([(0.0, fm(hz(84), 0.3, 2.0, 1.0, 0.08)), (0.06, fm(hz(91), 0.35, 2.0, 1.0, 0.1))], 0.5), 0.8, 0.2)


def fx_conta():
    return estereo(fm(hz(81), 0.35, 2.0, 1.4, 0.12, 0.03) + 0.4 * seno(hz(69), amostras(0.35)) * decai(amostras(0.35), 0.08), 0.8, 0.2)


def fx_vai():
    n = amostras(1.4)
    t = tempo(n)
    boom = seno(55.0 + 90.0 * np.exp(-t / 0.04), n) * decai(n, 0.3) * 0.9
    acorde = np.zeros(n)
    for m in [57, 64, 69, 73, 76]:
        acorde += supersaw(hz(m), n, 5, 0.2) * 0.22
    acorde = varrer(acorde, 6000.0, 900.0) * env(n, 0.005, 0.35, 0.25, 0.4)
    brilho = filtro(ruido(n), 5000.0, "hp") * decai(n, 0.12) * 0.15
    return estereo(np.tanh(boom * 1.3) + acorde + brilho, 1.6, 0.3)


def fx_nivel():
    partes = [(i * 0.07, pluck_fm(m, 0.4, 1.0)) for i, m in enumerate([72, 76, 79, 84, 88])]
    x = _junta(partes, 1.0)
    n = len(x)
    x += filtro(ruido(n), 6000.0, "hp") * env(n, 0.3, 0.3, 0.0, 0.1) * 0.05
    return estereo(x, 1.3, 0.3)


def fx_faixa():
    n = amostras(0.6)
    x = varrer(ruido(n), 300.0, 4000.0) * np.sin(np.pi * np.linspace(0, 1, n)) ** 2
    return estereo(filtro(x, 200.0, "hp", 1), 0.5, 0.15)


def fx_vez():
    return estereo(_junta([(0.0, fm(hz(76), 0.25, 1.0, 0.8, 0.08)), (0.09, fm(hz(83), 0.35, 1.0, 0.8, 0.12))], 0.5), 0.8, 0.2)


def fx_ficha():
    """a ficha caiu: o 'plim plim' classico, macio"""
    a = filtro(quadrada(hz(83), amostras(0.09), 0.5) * 0.5 + seno(hz(83), amostras(0.09)), 5000.0)
    b = filtro(quadrada(hz(88), amostras(0.5), 0.5) * 0.4 + seno(hz(88), amostras(0.5)), 5000.0) * decai(amostras(0.5), 0.18)
    return estereo(_junta([(0.0, a), (0.085, b)], 0.65), 0.9, 0.2)


def fx_sem_ficha():
    return estereo(_junta([(0.0, fm(hz(60), 0.18, 1.0, 0.6, 0.06)), (0.16, fm(hz(60), 0.22, 1.0, 0.6, 0.07))], 0.45), 0.5, 0.1)


def fx_entrou():
    partes = [(i * 0.04, pluck_fm(m, 0.5, 1.1)) for i, m in enumerate([67, 72, 76, 79])]
    return estereo(_junta(partes, 0.8), 1.1, 0.25)


def fx_voto():
    n = amostras(0.16)
    t = tempo(n)
    return estereo(seno(700.0 + 500.0 * (1 - np.exp(-t / 0.02)), n) * env(n, 0.002, 0.0, 1.0, 0.02) * decai(n, 0.05), 0.4, 0.1)


def fx_tecla():
    n = amostras(0.05)
    return estereo(seno(1800.0, n) * decai(n, 0.006) + filtro(ruido(n), 4000.0, "hp") * decai(n, 0.002) * 0.3, 0.2, 0.05)


def fx_selecionar():
    return estereo(_junta([(0.0, fm(hz(79), 0.3, 2.0, 0.9, 0.1)), (0.05, fm(hz(86), 0.35, 2.0, 0.9, 0.12))], 0.5), 0.8, 0.2)


def fx_escolha():
    n = amostras(1.2)
    sobe = varrer(ruido(n), 400.0, 6000.0) * env(n, 0.3, 0.3, 0.0, 0.2) * 0.25
    partes = [(0.25 + i * 0.05, pluck_fm(m, 0.7, 1.0)) for i, m in enumerate([60, 67, 72, 76, 79])]
    return estereo(sobe + _junta(partes, 1.2), 1.4, 0.3)


def fx_tique():
    n = amostras(0.06)
    return estereo(seno(1300.0, n) * decai(n, 0.012), 0.2, 0.05)


def fx_whoosh():
    n = amostras(0.5)
    x = varrer(ruido(n), 500.0, 3000.0) * np.sin(np.pi * np.linspace(0, 1, n)) ** 2
    return estereo(filtro(x, 200.0, "hp", 1), 0.4, 0.1)


def fx_fim():
    n = amostras(2.0)
    x = np.zeros(n)
    for m in [57, 64, 69, 72, 76]:
        x += supersaw(hz(m), n, 5, 0.15) * 0.2
    x = varrer(x, 2500.0, 700.0) * env(n, 0.05, 0.8, 0.4, 0.8)
    return estereo(x, 1.8, 0.3)


def _fanfarra(notas, acorde, dur_final):
    """vitoria: plucks FM rapidos + acorde largo que abre"""
    tot = max(i + d for _, i, d in notas) + dur_final + 0.8
    partes = [(ini, pluck_fm(m, d + 0.35, 1.2)) for m, ini, d in notas]
    x = _junta(partes, tot)
    ini = max(i + d for _, i, d in notas)
    n = amostras(dur_final + 0.8)
    ac = np.zeros(n)
    for m in acorde:
        ac += supersaw(hz(m), n, 5, 0.18) * 0.16
    ac = varrer(ac, 900.0, 4500.0) * env(n, 0.05, 0.8, 0.6, 0.6, solta=dur_final)
    x[amostras(ini):amostras(ini) + n] += ac[: len(x) - amostras(ini)]
    for k in range(8):
        m = acorde[k % len(acorde)] + 24
        p = amostras(ini + k * 0.07)
        b = fm(hz(m), 0.3, 3.0, 1.0, 0.08) * 0.15
        x[p:p + len(b)] += b[: len(x) - p]
    return limitar(estereo(x, 1.8, 0.3), 0.6)


def fx_vitoria():
    s = [(67, 0.0, 0.1), (72, 0.11, 0.1), (76, 0.22, 0.1), (79, 0.33, 0.25), (76, 0.62, 0.1), (79, 0.73, 0.1)]
    return _fanfarra(s, [60, 67, 72, 76, 79], 1.2)


def fx_recorde():
    s = [(72, 0.0, 0.09), (76, 0.09, 0.09), (79, 0.18, 0.09), (84, 0.27, 0.22), (83, 0.55, 0.09), (84, 0.64, 0.09),
         (86, 0.73, 0.09), (88, 0.82, 0.4)]
    return _fanfarra(s, [64, 72, 76, 79, 83], 1.6)


def fx_batatinha():
    """'Ba-ta-ti-nha fri-ta 1, 2, 3': 9 notas de marimba, melodia original (2,4 s)"""
    notas = [(67, 0.2), (67, 0.2), (64, 0.2), (67, 0.3), (69, 0.2), (67, 0.3), (72, 0.3), (74, 0.3), (76, 0.5)]
    partes = []
    pos = 0.0
    for m, d in notas:
        partes.append((pos, fm(hz(m), d + 0.35, 1.0, 1.4, d * 0.8 + 0.1, 0.03) * 0.9))
        partes.append((pos, 0.3 * fm(hz(m + 12), 0.2, 4.0, 1.0, 0.05)))
        pos += d * 0.92
    base = np.zeros(amostras(2.6))
    for i in range(4):
        b = bumbo_moderno(0.6)
        p = amostras(i * 0.6)
        base[p:p + len(b)] += b[: len(base) - p] * 0.5
    return estereo(_junta(partes, 2.6) + base, 0.9, 0.2)


def fx_parou():
    """a boneca vira: grave descendo + dois bipes de 'scanner'"""
    n = amostras(1.0)
    t = tempo(n)
    grave = seno(110.0 * 2.0 ** (-t * 1.5), n) * decai(n, 0.4) * 0.9
    vira = varrer(ruido(n), 2500.0, 300.0) * env(n, 0.02, 0.25, 0.0, 0.1) * 0.25
    bip = _junta([(0.35, fm(hz(88), 0.12, 1.0, 0.5, 0.05)), (0.55, fm(hz(88), 0.12, 1.0, 0.5, 0.05))], 1.0) * 0.5
    return estereo(np.tanh((grave + vira) * 1.2) + bip, 0.9, 0.2)


def fx_cadeiras():
    """musiquinha de festa (6 s, para no meio quando a musica 'para')"""
    bpm = 132.0
    b = 60.0 / bpm
    tot = 6.5
    st = np.zeros((amostras(tot), 2))
    tema = [72, 76, 79, 76, 77, 81, 84, 81, 79, 76, 72, 76, 74, 77, 79, 74]
    acordes = [ACORDES_MOD["C"], ACORDES_MOD["F"], ACORDES_MOD["G"], ACORDES_MOD["C"]]
    k = 0
    while k * b / 2 < tot - 0.3:
        tt = k * b / 2
        mixar(st, pluck_fm(tema[k % len(tema)], b * 0.45, 1.0), amostras(tt), 0.3, -0.3 if k % 2 else 0.3)
        if k % 2 == 0:
            mixar(st, bumbo_moderno(0.7), amostras(tt), 0.4 if k % 4 == 0 else 0.0)
            mixar(st, palma_macia(), amostras(tt), 0.0 if k % 4 == 0 else 0.18)
            notas, raiz = acordes[(k // 8) % 4]
            mixar(st, sub_baixo(raiz + 12, b * 0.4), amostras(tt), 0.4)
        k += 1
    return limitar(reverb(st, 1.0, 0.15, 0.01, 5000.0, laco=False), 0.6)


def fx_lider():
    partes = [(i * 0.07, pluck_fm(m, 0.45, 1.2)) for i, m in enumerate([67, 72, 79])]
    x = _junta(partes, 0.9)
    n = len(x)
    x += filtro(ruido(n), 6000.0, "hp") * env(n, 0.15, 0.2, 0.0, 0.1) * 0.04
    return estereo(x, 1.1, 0.25)


def fx_chamariz():
    """vinheta da vitrine (chama quem passa): arpejo com batida e um final brilhante"""
    bpm = 124.0
    s16 = 60.0 / bpm / 4
    tot = s16 * 32 + 1.6
    st = np.zeros((amostras(tot), 2))
    riff = [72, 76, 79, 84, 83, 79, 76, 79, 81, 77, 72, 77, 79, 74, 71, 74,
            72, 76, 79, 84, 86, 84, 83, 79, 81, 84, 88, 86, 84, 83, 79, 84]
    for k, m in enumerate(riff):
        mixar(st, pluck_fm(m, s16 * 2.5, 1.0), amostras(k * s16), 0.32, -0.3 if k % 2 == 0 else 0.3)
        if k % 4 == 0:
            mixar(st, bumbo_moderno(0.9), amostras(k * s16), 0.55)
        if k % 8 == 4:
            mixar(st, palma_macia(), amostras(k * s16), 0.25)
    for b, (notas, raiz) in enumerate([ACORDES_MOD["C"], ACORDES_MOD["G"], ACORDES_MOD["Am"], ACORDES_MOD["G"]]):
        mixar(st, pad_moderno(notas[:4], s16 * 7.5, 2200.0, 0.05), amostras(b * 8 * s16), 0.35)
        mixar(st, sub_baixo(raiz + 12, s16 * 7), amostras(b * 8 * s16), 0.45)
    fim = _fanfarra([(84, 0.0, 0.08)], [60, 67, 72, 76, 84], 0.9)
    mixar(st, fim, amostras(32 * s16), 0.8)
    st = eco(st, s16 * 3, 0.22, 2)
    return limitar(reverb(st, 1.6, 0.2, 0.02, 5000.0, laco=False), 0.62)


# ---------------------------------------------------------------------------

def main():
    destino = sys.argv[1] if len(sys.argv) > 1 else "../godot/sons"
    os.makedirs(destino, exist_ok=True)
    for velho in ["toque", "bip", "bip_alto", "bomba", "gota", "rebate", "gol"]:
        caminho = os.path.join(destino, f"fx_{velho}.ogg")
        for c in (caminho, caminho + ".import"):
            if os.path.exists(c):
                os.remove(c)
    print("trilhas:")
    salvar_ogg(os.path.join(destino, "musica_vitrine.ogg"), trilha_vitrine(), 5)
    salvar_ogg(os.path.join(destino, "musica_jogo.ogg"), trilha_jogo(), 5)
    print("efeitos:")
    efeitos = {
        "acerto": fx_acerto(), "nota": fx_nota(), "pinta": fx_pinta(), "ouro": fx_ouro(), "combo": fx_combo(),
        "vermelho": fx_vermelho(), "erro": fx_erro(), "salva": fx_salva(), "conta": fx_conta(), "vai": fx_vai(),
        "nivel": fx_nivel(), "faixa": fx_faixa(), "vez": fx_vez(), "ficha": fx_ficha(), "sem_ficha": fx_sem_ficha(),
        "entrou": fx_entrou(), "voto": fx_voto(), "tecla": fx_tecla(), "selecionar": fx_selecionar(),
        "escolha": fx_escolha(), "tique": fx_tique(), "fim": fx_fim(), "whoosh": fx_whoosh(),
        "batatinha": fx_batatinha(), "parou": fx_parou(), "cadeiras": fx_cadeiras(), "lider": fx_lider(),
    }
    for nome, x in efeitos.items():
        x = np.asarray(x, dtype=float)
        x[: amostras(0.002)] *= np.linspace(0, 1, amostras(0.002))[:, None]
        x[-amostras(0.01):] *= np.linspace(1, 0, amostras(0.01))[:, None]
        x = x / (np.max(np.abs(x)) + 1e-9) * VOLUME_FX.get(nome, 0.4)
        salvar_ogg(os.path.join(destino, f"fx_{nome}.ogg"), x, 5)
    salvar_ogg(os.path.join(destino, "fx_vitoria.ogg"), fx_vitoria(), 6)
    salvar_ogg(os.path.join(destino, "fx_recorde.ogg"), fx_recorde(), 6)
    salvar_ogg(os.path.join(destino, "fx_chamariz.ogg"), fx_chamariz(), 6)


if __name__ == "__main__":
    main()
