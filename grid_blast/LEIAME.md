# GRID BLAST — mesa de 144 quadrados de luz + placar na TV (Godot)

Mesa arcade 12 × 12 com toque capacitivo para 1, 2 ou 4 jogadores. O **jogo roda no Godot**, numa TV Box Android ligada à TV de 32" da torre. O **ESP32** debaixo da mesa só lê o toque e acende os LEDs.

```
  MESA (91 × 91 cm)                                         TORRE
  ┌──────────────────────────────┐                     ┌──────────────┐
  │ 144 anéis de cobre           │                     │  TV 32"      │
  │   └─ 12 × MPR121 ─ TCA9548A ─┤                     │  (HDMI)      │
  │                    (I2C)     ├─ ESP32 ~~ Wi-Fi ~~ ─┤  TV Box      │
  │ 576 LEDs WS2812B ── 4 saídas ┤   "GRIDBLAST"  UDP  │  Android     │
  └──────────────────────────────┘                     │  (Godot)     │
                                                       └──────────────┘
```

**Por que Wi‑Fi e não o cabo USB-C direto na TV Box?** No Android, o Godot não lê a porta USB serial sem um plugin escrito em Java/Kotlin. Já o UDP é GDScript puro e funciona igual no PC e na TV Box. O ESP32 cria a própria rede, sem precisar de roteador, e o atraso fica em poucos milissegundos. O USB-C continua servindo para alimentar e gravar o ESP32.

| Pasta | O que é |
|-------|---------|
| `godot/` | o jogo: `main.gd` (telas, menus, placar, som), `jogos.gd` (as regras), `mesa.gd` (Wi‑Fi/UDP), `main.tscn` (5 linhas: o Godot 4 exige uma cena principal), `ferramentas/teste_auto.gd` |
| `esp32/grid_blast_mesa/` | firmware da mesa (Arduino IDE) |
| `esp32/teste_pc/` | roda o firmware no PC, com sensores simulados, para testar sem hardware |
| `diagrama_montagem.html` | diagrama de fiação da mesa (abra no navegador) |

---

## 1. Os jogos

Como a mesa não sabe **quem** encostou, cada toque vale para o dono da área onde ele caiu. Assim o mesmo jogo funciona nos 3 modos sem mudar nada:

| Modo | Áreas |
|------|-------|
| **1 jogador** | P1 joga na metade de baixo (6 fileiras); a de cima fica com um brilho fraco |
| **2 jogadores** | frente a frente: P1 na metade de cima, P2 na de baixo |
| **4 jogadores** | um quadrante 6 × 6 cada: P1 e P2 em cima, P3 e P4 embaixo |

| # | Jogo | Regra |
|---|------|-------|
| 1 | **PINTA TERRITÓRIO** | Bata nos quadrados apagados ou do adversário para pintá-los com a sua cor. Os quadrados vão apagando sozinhos (piscam antes de apagar, e um toque salva). A cada 8 pintados você joga uma **bomba de tinta**: uma cruz da sua cor na área de outro jogador. Ganha quem tiver mais quadrados no fim. |
| 2 | **CHUVA** | Gotas caem do meio da mesa em direção à sua borda. Bata nelas antes que cheguem. Quanto mais longe da borda, mais pontos. A **dourada** vale mais e a **vermelha** é bomba. Combo x2 a cada 8 seguidas. |
| 3 | **PONG DE TOQUE** | A bola atravessa a mesa e quica nas laterais. Quando ela chega no seu lado, bata nela: ela volta mais rápida e o ângulo depende de onde você bateu. Deixou passar, é ponto do outro lado. Em 4P vira dupla contra dupla. Em 1P a metade de cima é uma parede. Da metade do jogo em diante entra uma segunda bola. |

**Fluxo:** vitrine → toque → **quantos jogadores** (toque na faixa 1, 2 ou 4 da mesa) → **qual jogo** (faixa 1, 2 ou 3) → 3‑2‑1 → 60 s de jogo → resultado com ranking, **tickets** (pontos ÷ 500) e recorde → um toque já começa outra partida. Os números aparecem na mesa nas duas orientações, para quem está de cada lado.

Atalhos no PC: **V** mostra ou esconde a **mesa virtual** (clique nos quadrados para jogar sem hardware) e **Esc** volta para a vitrine.

---

## 2. TV Box com GPU Mali

O projeto usa o renderizador **Compatibility (OpenGL ES 3.0)**, o mais leve e o mais estável nas Mali. Não usa shaders e desenha só em 2D.

| GPU da TV Box | Roda Godot 4? |
|---------------|---------------|
| Mali‑G31, G52, G57, G610 (Amlogic S905X3/X4, S905Y4, RK3566, RK3588, Allwinner H616/H618…) | **sim** |
| Mali‑T720/T820 (OpenGL ES 3.1) | deve rodar; teste antes |
| **Mali‑400 / Mali‑450** (S905W, S905X, RK3318, RK3328, H3/H6 antigas) | **não**: só têm OpenGL ES 2.0 |

Para conferir a GPU da sua TV Box, instale o app **AIDA64** ou **CPU‑Z** e veja a GPU e a versão do OpenGL ES (precisa ser 3.0 ou maior).

### Gerar o APK
O projeto já vem com o preset **"Android (TV Box)"** pronto (`godot/export_presets.cfg`):

| Item | Valor |
|------|-------|
| Pacote | `br.com.lazersport.gridblast`, versão 1.0 |
| Arquiteturas | `arm64-v8a` e `armeabi-v7a` (servem para TV Box de 64 e de 32 bits) |
| Permissões | Wi‑Fi e internet |
| Tela | cheia, deitada (paisagem) |
| Ícone | o do GRID BLAST |
| Exige | OpenGL ES 3.0 |

Para gerar o APK você precisa preparar o Godot **uma vez**:
1. **Editor → Gerenciar modelos de exportação → Baixar e instalar** (Godot 4.4.1).
2. Instale o **JDK 17** e o **Android SDK** (o jeito mais simples é instalar o Android Studio).
3. **Editor → Configurações do Editor → Exportar → Android**: preencha *Java SDK Path* e *Android SDK Path*. A chave de depuração o Godot cria sozinho.
4. **Projeto → Exportar → Android (TV Box) → Exportar Projeto**. O APK sai em `grid_blast/exportado/grid_blast.apk`.

Pela linha de comando (de dentro de `grid_blast/godot`):
```bash
godot --headless --path . --export-debug "Android (TV Box)" ../exportado/grid_blast.apk
```

**Chave de release (para a máquina final):** o APK de depuração instala normalmente, mas, para atualizar as máquinas sem precisar desinstalar, use sempre a mesma chave sua:
```bash
keytool -genkeypair -keystore gridblast.keystore -alias gridblast -keyalg RSA -keysize 2048 -validity 10000
```
No preset, preencha *Keystore → Release* com esse arquivo, o alias e a senha, e exporte **sem** "Exportar com depuração". Guarde o `.keystore` e a senha fora do Git. Se perder a chave, não dá mais para atualizar o app por cima.

**Google TV / Android TV oficial:** nesses aparelhos, um app só aparece na tela inicial se for exportado com Gradle. No preset, ligue *Use Gradle Build* e *Show In Android Tv*; isso pede o Android SDK completo. Sem isso o app instala, mas só abre por **Configurações → Apps**. TV Box com Android comum (X96, Tanix, H96…) mostra o app normalmente na lista de aplicativos.

### Instalar na TV Box
1. Copie o `grid_blast.apk` para um pendrive. Na TV Box, abra o arquivo pelo gerenciador de arquivos e permita "fontes desconhecidas" quando ela pedir. Também dá pelo cabo: `adb install -r grid_blast.apk`.
2. Na TV Box, conecte o Wi‑Fi na rede **GRIDBLAST** (senha `gridblast2026`). Ela reconecta sozinha quando ligar.
3. Abra o **GRID BLAST**. No rodapé da TV deve aparecer **"MESA OK · 12/12 sensores"**.

> A TV Box precisa de internet para outra coisa? No firmware, use `WIFI_CRIA_REDE 0` com o nome e a senha da rede do local, e ligue a TV Box nessa mesma rede. O jogo acha a mesa sozinho (por broadcast).

---

## 3. Firmware da mesa (ESP32)

**Arduino IDE:** instale a placa **esp32** (Espressif) e a biblioteca **FastLED 3.9 ou mais nova**. Escolha **ESP32 Dev Module** e carregue `esp32/grid_blast_mesa/grid_blast_mesa.ino`.

### Ligações
O desenho completo, com as três figuras, as tabelas e o checklist, está em **[`diagrama_montagem.html`](diagrama_montagem.html)**: abra no navegador.

A mesa é montada em **4 faixas iguais de 12 × 3 quadrados**, e cada faixa tem o mesmo kit: 1 canal do TCA9548A, 3 MPR121 e 1 saída de LED. Cada MPR121 cuida de um **bloco de 4 × 3 quadrados** e fica no centro dele, assim nenhum fio de anel passa de 15 cm.
```
 ESP32 GPIO21 (SDA) ─┬─ TCA9548A (0x70) ─ canal 0: MPR121 0x5A 0x5B 0x5C → faixa 0 (fileiras 0-2)
 ESP32 GPIO22 (SCL) ─┘                  ├ canal 1: MPR121 0x5A 0x5B 0x5C → faixa 1 (fileiras 3-5)
                                        ├ canal 2: MPR121 0x5A 0x5B 0x5C → faixa 2 (fileiras 6-8)
                                        └ canal 3: MPR121 0x5A 0x5B 0x5C → faixa 3 (fileiras 9-11)
   0x5A = ADDR no GND, colunas 0-3 · 0x5B = ADDR no 3V3, colunas 4-7 · 0x5C = ADDR no SDA, colunas 8-11
   eletrodos: E0-E3 na fileira de cima do bloco, E4-E7 na do meio, E8-E11 na de baixo

 GPIO25 ─ 74AHCT125 pino 2 → 3  ─ 330 Ω ─ DIN faixa 0 (LEDs 0-143)
 GPIO26 ─ 74AHCT125 pino 5 → 6  ─ 330 Ω ─ DIN faixa 1 (LEDs 144-287)
 GPIO27 ─ 74AHCT125 pino 9 → 8  ─ 330 Ω ─ DIN faixa 2 (LEDs 288-431)
 GPIO32 ─ 74AHCT125 pino 12 → 11 ─ 330 Ω ─ DIN faixa 3 (LEDs 432-575)
   74AHCT125: pino 14 no +5 V, pino 7 no GND, pinos 1, 4, 10 e 13 (OE) no GND

 Fonte 5 V 20 A ─ +5 V em cada faixa (fusível 10 A + 1000 µF) · GND comum com tudo
```
- TCA9548A e MPR121 no **3,3 V** do ESP32. As fitas e o 74AHCT125 ficam no 5 V da fonte.
- Nas plaquinhas MPR121 mais baratas, o ADDR costuma vir ligado ao GND por uma trilha: corte essa trilha nos chips 0x5B e 0x5C.
- Orientação: a fileira 0 é o **lado de cima** (P1/P2) e a coluna 0 é o **lado da torre**.
- LEDs com `MAPA_LEDS 0`: cada faixa é um pedaço de fita separado (matriz de 24 × 6 LEDs) que entra pelo lado da torre e vai em zigue-zague: fileira de LED par da esquerda para a direita, ímpar de volta. Se cada quadrado tiver a sua plaquinha de 4 LEDs ligados em sequência, use `MAPA_LEDS 1`.

### Testar a mesa sozinha (sem TV)
Sem a TV conectada, a mesa entra no **modo local**:
- arco-íris fraco;
- o quadrado tocado acende branco;
- o **bloco 4 × 3 de um MPR121 que não respondeu pisca vermelho**.

No Monitor Serial (115200):

| Comando | O que faz |
|---------|-----------|
| `i` | resumo: sensores, varreduras por segundo, TV conectada |
| `d` | mapa 12 × 12 com a **força** de cada toque; use para ajustar `LIMIAR_TOQUE` |
| `r` | reinicia os sensores |

### Ajuste do toque
- Com o acrílico de 6 mm, comece com `LIMIAR_TOQUE 8` / `LIMIAR_SOLTA 4`. Não detecta? Baixe para 6/3. Toque fantasma? Suba.
- **Palma em cima de vários quadrados:** o firmware gera **um toque só**, no quadrado de sinal mais forte. Os vizinhos ficam ignorados até a mão sair, então a mão saindo torta não gera toque fantasma. Consequência: dois dedos de pessoas diferentes em quadrados **encostados** contam como um só.
- Toque perdido no Wi‑Fi: cada toque tem número de sequência e é reenviado por 0,5 s, e a TV ignora os repetidos.

---

## 4. Ajustes no Godot

| Onde | O quê |
|------|-------|
| `main.gd` → `PONTOS_POR_TICKET` | quantos pontos valem 1 ticket (padrão 500) |
| `jogos.gd` → `duracao` em `Jogo` | duração da partida (padrão 60 s) |
| `mesa.gd` → `brilho` | brilho geral da mesa (0 a 1) |
| `mesa.gd` → `IP_PADRAO` / linha de comando `-- --esp=IP` | endereço da mesa |

Recordes por jogo e modo ficam em `user://grid_blast.cfg`.

---

## 5. Testes que já rodam

```bash
# 9 partidas (3 jogos × 1/2/4 jogadores) jogadas por robôs + protocolo UDP
godot --headless --path godot -- --autoteste
```
```bash
# 20 testes do firmware (mapa dos sensores, toque, palma, reenvio, LEDs, sensor que cai e volta)
cd esp32/teste_pc && g++ -std=gnu++17 -Iinc main.cpp -o teste_mesa && ./teste_mesa
```
```bash
# ponta a ponta: firmware simulado conversando por UDP com o Godot (rode os dois juntos)
./teste_mesa --e2e
```
```bash
godot --headless --path ../../godot -- --esp=127.0.0.1 --observar
```

**Ainda não foi testado:** o hardware real, a compilação com o core real do ESP32 (só com o simulador de PC) e o `.apk` numa TV Box Mali.
