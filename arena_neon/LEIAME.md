# ARENA NEON — mesa arcade de ladrilhos de LED

Mesa para até 4 jogadores. É uma grade de ladrilhos que acendem e são apertados, com um placar LCD em cima. Tudo roda num **Arduino Mega 2560**.

O jogo segue o estilo das mesas de ladrilhos de LED (como a do vídeo), mas o nome, os modos e as regras são próprios.

```
arena_neon/
  arena_neon.ino   <- o firmware completo (um arquivo só)
  LEIAME.md        <- este guia
simulador_pc/      <- roda o mesmo .ino no PC, com robôs jogando (opcional)
```

---

## 1. Como se joga

1. **Vitrine:** a mesa fica animada. Toque em qualquer ladrilho.
2. **Menu:** a mesa se divide em 4 faixas, numeradas de 1 a 4. Toque na faixa do jogo.
3. **Entrada:** cada jogador toca a **própria área**, ou seja, o quadrante na sua frente. A partida começa 4 s depois que o último entrou. Também começa na hora se os 4 entrarem.
4. **3‑2‑1**, a partida, e o **placar final** com ranking e recorde salvo.
5. No fim, um toque na mesa já volta para o menu.

```
              lado B  →  [ P3 azul      | P4 amarelo ]
                         [              |            ]
                         [--------------+------------]
                         [              |            ]
              lado A  →  [ P1 vermelho  | P2 verde   ]
                         coluna 0           coluna 11
```
Ponha adesivos P1–P4 nas bordas da mesa. Se faltar jogador, a área dele vai para o vizinho do mesmo lado. Um jogador sozinho usa a mesa inteira.

| # | Jogo | Regra | Pontos |
|---|------|-------|--------|
| 1 | **CAÇA‑CORES** | Luzes da sua cor aparecem: 60% na sua área e 40% em qualquer lugar da mesa. Bata nelas antes que apaguem. Elas piscam quando estão para sumir. As que piscam em branco são **ouro**. | 10 + bônus de rapidez (até +10). Ouro vale 50. Combo: x2 a cada 5 acertos seguidos, até x4. Deixar uma luz apagar zera o combo. |
| 2 | **DOMÍNIO** | Cabo de guerra: **VERMELHO** (esquerda, P1+P3) contra **VERDE** (direita, P2+P4). Cada alvo do seu time empurra a fronteira daquela linha uma casa para o lado inimigo. O alvo **raio** (pisca branco) empurra 3 linhas. Linha perdida inteira pode ser reconquistada por um alvo na sua borda. Quem tem menos de 1/3 da mesa ganha alvo extra. Sem adversário, joga a **CPU**. | Território no fim. Quem toma a mesa inteira ganha na hora. |
| 3 | **METEOROS** | Luzes caem na sua área em direção à **sua borda**, que é o chão. Bata antes que cheguem. **Roxo é bomba**: não toque! Meteoro dourado cai mais rápido. | 10 + 5 por casa de distância do chão. Dourado vale 40+. Combo igual ao do CAÇA‑CORES. Meteoro no chão: −10. Bomba: −25. |
| 4 | **MEMÓRIA** | Sua área mostra uma sequência. Quando tocar o "sua vez", repita na mesma ordem. Acertou: a próxima fica 1 maior. Errou: fica 1 menor. | 10 × tamanho da sequência. |

As durações são 60 s, 75 s, 60 s e 90 s. A dificuldade sobe durante a partida: mais alvos e vida mais curta. Nos últimos 10 s toca um tique por segundo. Os recordes de cada jogo ficam na EEPROM.

---

## 2. Material (grade 12 × 8 = 96 ladrilhos de 10 cm → área de jogo de 120 × 80 cm)

| Qtd | Item | Obs. |
|-----|------|------|
| 1 | Arduino Mega 2560 | |
| 96 | Microswitch com haste (tipo KW11 / D2F‑L) | um por ladrilho |
| 96 | Diodo 1N4148 | um por chave (evita "toque fantasma" com várias mãos) |
| ~10 m | Fita WS2812B **30 LED/m** | 3 LEDs por ladrilho = 288 LEDs |
| 1 | Fonte 5 V **10 A** | o firmware limita o consumo a 8 A (`FONTE_5V_MA`) |
| 1 | Capacitor 1000 µF / 16 V + resistor 330 Ω | na entrada da fita / no fio de dados |
| 1 ou 2 | LCD 20×4 com módulo I2C (PCF8574) | 2 = um placar virado para cada lado |
| 1 | Buzzer **passivo**, ou alto‑falante 8 Ω + módulo PAM8403 | |
| 96 | Placa de acrílico **leitoso** de 3–4 mm (~9,6 × 9,6 cm) | o difusor e a superfície de toque |
| — | Grade de MDF/PVC de 3 mm, ~4 cm de altura, pintada de branco | separa a luz de cada ladrilho |
| — | Pés de EVA/borracha, fio 18 AWG para os 5 V, cabo de rede/flat para a matriz | |

> Outro tamanho de ladrilho ou de fita? `LEDS_POR_LADRILHO` = LEDs/m × lado do ladrilho em metros. Por exemplo, 60 LED/m × 0,10 m = 6.

---

## 3. Ligações

### Matriz de botões (8 linhas × 12 colunas = 20 pinos)

```
 pino da COLUNA ───── microswitch ─────▶|───── pino da LINHA
 (23,25,27...45)                    1N4148     (22,24,26...36)
                                 (faixa do diodo do lado da LINHA)
```
- Todos os ladrilhos da **linha 0** ligam o diodo no pino 22, os da linha 1 no pino 24, e assim por diante.
- Todos os ladrilhos da **coluna 0** ligam a chave no pino 23, os da coluna 1 no 25, e assim por diante.
- A linha 0 é a borda de P1/P2. A coluna 0 fica à esquerda de P1.
- Não precisa de resistor: as colunas usam o pull‑up interno.

### Fita de LEDs

```
 Fonte +5V ──┬────────────────── +5V da fita (injete +5V também no início de CADA linha)
             = 1000 µF
 Fonte GND ──┴────────────────── GND da fita ──── GND do Arduino  (GND comum é OBRIGATÓRIO)
 Pino 6 ──── 330 Ω ───────────── DIN da fita
```
- A fita começa no ladrilho da **linha 0, coluna 0** e vai em **zigue‑zague**: a linha 0 vai da esquerda para a direita, a linha 1 volta, e assim por diante. Se a sua fita volta sempre pelo mesmo lado, use `LEDS_SERPENTINA 0`.
- Não alimente a fita pelo Arduino. A fonte 5 V pode alimentar o Mega pelo pino **5V**, com GND junto.

### Placar e som

```
 LCD:  SDA → 20   SCL → 21   VCC → 5V   GND → GND
 Som:  pino 11 → 100 Ω → buzzer passivo (+), (−) → GND
       (mais alto: pino 11 → 10 kΩ → entrada do PAM8403 → alto‑falante)
```
- **Dois placares:** ligue os dois LCDs no mesmo SDA/SCL. Eles precisam de endereços diferentes: solde o jumper **A0** de um dos módulos (0x27 vira 0x26). O jogo detecta os dois sozinho e mostra o mesmo conteúdo nos dois.
- O som sai do **Timer1 por hardware**, no pino 11. Por isso não engasga enquanto a fita atualiza. Não use a biblioteca Servo junto, porque ela também usa o Timer1.

### Corte de um ladrilho

```
   ┌──────────── acrílico leitoso 4 mm (solto na célula) ────────────┐
   │ [EVA]                                                    [EVA]  │  apoios macios nos cantos
   │                    ~4 cm de altura (espalha a luz)              │
   │   ●    ●    ●   fita WS2812B          [microswitch]◄────────────│  haste encosta sob o acrílico
   └──────────────────────────── base de MDF ────────────────────────┘
        paredes brancas entre os ladrilhos (luz não vaza para o vizinho)
```
Ajuste a altura da chave para que ela dispare com 2–3 mm de curso, em qualquer ponto do acrílico.

---

## 4. Instalar o firmware

1. Arduino IDE → **Gerenciar Bibliotecas** → instale **FastLED** (Daniel Garcia) e **LiquidCrystal I2C** (Frank de Brabander).
2. Abra `arena_neon/arena_neon.ino`, escolha a placa **Arduino Mega or Mega 2560** e clique em Carregar.
3. Abra o **Monitor Serial** em 115200, com "Nova linha". Deve aparecer `ARENA NEON pronta!` e o endereço do LCD.

O firmware foi compilado aqui para o ATmega2560 sem nenhum aviso, com `-Wall -Wextra`: **32,9 KB de flash (12%)** e **~4,2 KB de RAM (~51%)**.

## 5. Testar a montagem (faça isso antes de fechar a mesa!)

Digite **`t`** no Monitor Serial, ou ligue `MODO_TESTE_AO_LIGAR 1`:

- **Cantos:** a linha 0 / coluna 0 acende **vermelha** (P1), a ponta direita da linha 0 **verde** (P2), a linha 7 / coluna 0 **azul** (P3) e a ponta direita da linha 7 **amarela** (P4). Se os cantos estiverem trocados, a fita começou no lugar errado ou a `LEDS_SERPENTINA` está errada.
- **Ladrilho guia azul:** percorre os ladrilhos na ordem 0, 1, 2… Se ele "pular", confira `LEDS_POR_LADRILHO`.
- **Aperte cada ladrilho:** ele acende branco, apita, e a serial mostra `Toque: coluna X linha Y`.

| Sintoma | Causa provável |
|---------|----------------|
| Linha ou coluna inteira não responde | fio daquela linha/coluna solto |
| Apertar um ladrilho acende outros | diodo faltando ou invertido |
| Cores trocadas (vermelho aparece verde) | troque `GRB` por `RGB` no `addLeds` |
| LEDs piscando aleatoriamente | falta o GND comum, o resistor de 330 Ω ou o capacitor |
| Placar em branco | ajuste o contraste (trimpot azul atrás do LCD) |

Comandos da serial: `t` liga/desliga o teste · `r` zera os recordes · `C L` simula um toque (ex.: `3 2`).

## 6. Ajustes no topo do `.ino`

| Constante | Padrão | Para que serve |
|-----------|--------|----------------|
| `COLUNAS`, `LINHAS` | 12, 8 | tamanho da grade (colunas múltiplo de 4, linhas par ≥ 6, máx. 250 ladrilhos) |
| `PINOS_LINHA`, `PINOS_COLUNA` | 22…36, 23…45 | um pino por linha/coluna. Para 16×10: linhas até 40, colunas até 53 |
| `LEDS_POR_LADRILHO`, `LEDS_SERPENTINA` | 3, 1 | como a fita está montada |
| `BRILHO_GERAL`, `FONTE_5V_MA` | 170, 8000 | brilho e limite de corrente da fonte |
| `DURACAO_MODO` | 60/75/60/90 s | duração de cada jogo |
| `CPU_INTERVALO_INICIO/FIM` | 900/450 ms | força da CPU no DOMÍNIO (menor = mais difícil) |

Uma grade **16×10** (160 ladrilhos) também foi compilada e testada: usa ~71% da RAM do Mega com 3 LEDs por ladrilho. Com fita mais longa, o firmware baixa sozinho a taxa de quadros para continuar lendo os botões com folga.

## 7. Simulador no PC (opcional)

`simulador_pc/` compila o **mesmo** `arena_neon.ino` no computador, com versões falsas do Arduino, da FastLED e do LCD. Quatro robôs jogam todos os modos apertando os ladrilhos pela matriz, e a mesa e o placar aparecem em texto. Serve para testar mudanças nas regras sem ligar o hardware:

```bash
cd simulador_pc && g++ -std=gnu++17 -O1 -Iinc main.cpp -o simulador && ./simulador
```
