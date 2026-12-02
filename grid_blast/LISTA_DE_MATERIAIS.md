# GRID BLAST · Lista de materiais em 2 etapas

A mesa é feita de **4 faixas iguais** (12 × 3 quadrados cada). O jogo continua sendo para **4 jogadores**, mas dá para montar primeiro só a **metade de cima** (faixas 0 e 1 = 72 quadrados), onde jogam **P1 e P2**:

- com P1 e P2, cada um fica com um quarto da mesa (6 × 6), e esses dois quartos são justamente a metade de cima;
- com só um jogador em cima, ele fica com a metade de cima inteira.

Nada muda no software. O **mesmo firmware** (`grid_blast_mesa.ino`) e o **mesmo APK** funcionam com meia mesa. Os 6 sensores que faltam aparecem no Monitor Serial como "FALTA o chip 6…11", e é só isso. Quando você comprar o resto, encaixa a metade de baixo e P3/P4 passam a jogar.

---

## Etapa 1 · metade de cima (P1 e P2): compre agora

### Eletrônica

| Qtd | Item | Para quê / observação |
|----:|------|------------------------|
| 1 | **ESP32 DevKit** (ESP32-WROOM, 30 ou 38 pinos) | você já tem |
| 1 | **TCA9548A** (módulo multiplexador I2C) | serve para a mesa inteira, não precisa comprar outro |
| **6** (+1 de reserva) | **MPR121** (módulo sensor capacitivo de 12 canais) | 3 por faixa (endereços 0x5A, 0x5B e 0x5C). No 0x5B e no 0x5C, corte a trilha do ADDR que vem ligada ao GND |
| 1 | **74AHCT125** (CI DIP-14) + soquete de 14 pinos | converte 3,3 V → 5 V para os LEDs. Tem 4 canais e serve para a mesa inteira |
| **2 rolos** | **Fita WS2812B 5 V, 30 LEDs/m, 5 m** (IP30, sem silicone) | 300 LEDs; a meia mesa usa 288 (12 pedaços de 24 LEDs). Veja "Medida dos quadrados" abaixo |
| 1 | **Fonte 5 V 20 A** (colmeia/chaveada) | já é a da mesa inteira. Se quiser economizar agora: 5 V 10 A e mude `FONTE_5V_MA` para `8000` no firmware |
| 2 | Resistor **330 Ω** | um no DIN de cada faixa |
| 2 | Capacitor eletrolítico **1000 µF / 10 V** (ou 16 V/25 V) | no começo de cada faixa, entre + e − |
| 2 + 2 | **Fusível 10 A** + porta-fusível | no +5 V de cada faixa |
| 1 | Placa perfurada (ilhada) ~7 × 9 cm | para o ESP32, o 74AHCT125 e o TCA9548A |
| 1 | Barra de pinos fêmea + jumpers dupont | ligar os módulos |
| 1 | **Moedeiro** tipo CH‑926 (opcional, só para o modo FICHA) + fonte **12 V · 1 A** | o fio COIN vai no GPIO33 do ESP32; sem moedeiro, as fichas podem ser lançadas pelo menu do operador |

### Fios e cobre

| Qtd | Item | Para quê |
|----:|------|----------|
| ~20 m | **Fita de cobre adesiva de 5 mm** (ou de 10 mm cortada ao meio) | o anel de cada quadrado: 72 anéis de ~25 cm |
| 1 rolo (20 m) | Cabinho flexível **26 AWG** | do anel até a MPR121 (72 fios de até 15 cm) e I2C |
| 3 m vermelho + 3 m preto | Cabo flexível **1,5 mm²** | +5 V e GND de cada faixa |
| 1 m vermelho + 1 m preto | Cabo flexível **2,5 mm²** | da fonte até a distribuição |
| 1 | Conectores de emenda tipo Wago (5 vias) ou borne | distribuição do +5 V e do GND |
| 1 | Cabo de força com tomada (para a fonte) | |

### Estrutura (metade de cima)

| Qtd | Item | Observação |
|----:|------|------------|
| 1 | **MDF 15 mm, 91 × 91 cm** (base) | compre a base **inteira** agora (é barata) e monte só a metade de cima |
| — | Tiras de MDF 3 mm × 25 mm de altura (paredes da grade) | só da metade de cima: 7 tiras de 80 cm + 13 tiras de 40 cm |
| 1 | **Acrílico leitoso 3 mm, ~91 × 46 cm** (difusor) | metade; a emenda com a outra metade fica escondida embaixo da linha preta do meio |
| 1 | **Máscara preta 3 mm, ~91 × 46 cm** (acrílico preto ou MDF pintado, cortado a laser) | mesma ideia: só a metade |

**Versão mais barata, só para testar:** no lugar do acrílico leitoso use uma folha de **polipropileno leitoso** ou **papel vegetal** sobre um vidro/acrílico transparente. No lugar da máscara cortada a laser, use **EVA ou cartolina preta** recortada à mão. O toque funciona igual. Só ajuste o `LIMIAR_TOQUE` com o comando `d` quando trocar pelo acrílico definitivo.

### Você já tem
TV de 32" e TV Box Android, com o APK do jogo.

---

## Medida dos quadrados (importante para a fita de LED)

A fita de **30 LEDs/m** tem um LED a cada **3,33 cm**, e cada quadrado usa 2 × 2 LEDs. Para a fita passar **inteira, sem cortar entre os quadrados**, faça os quadrados com **6,67 cm de centro a centro**:

- janela de luz de **5,67 cm** + linha preta de **1 cm** entre os quadrados;
- 12 quadrados = **80 cm**, e sobra borda de ~5,5 cm de cada lado na mesa de 91 cm;
- cada fileira de LEDs é um pedaço de **24 LEDs = 80 cm**, e cada faixa tem 6 pedaços em zigue-zague.

O anel de cobre continua igual: 4 mm de cobre em volta da janela e 2 mm de folga até o anel vizinho. (O desenho antigo usava 6 cm de centro a centro, e com fita de 30 LEDs/m isso obrigaria a cortar a fita a cada 2 LEDs.)

---

## Etapa 2 · metade de baixo (P3 e P4): compre depois

| Qtd | Item |
|----:|------|
| 6 | MPR121 |
| 2 rolos | Fita WS2812B 30 LEDs/m, 5 m |
| ~20 m | Fita de cobre 5 mm |
| 1 rolo | Cabinho 26 AWG (se acabar) |
| 2 + 2 + 2 + 2 | Resistor 330 Ω, capacitor 1000 µF, fusível 10 A, porta-fusível |
| 3 m + 3 m | Cabo 1,5 mm² vermelho e preto |
| — | Tiras de MDF da grade da metade de baixo |
| 1 + 1 | Acrílico leitoso e máscara preta da metade de baixo (~91 × 46 cm) |
| (se comprou a de 10 A) | Fonte 5 V 20 A, e volte `FONTE_5V_MA` para `15000` |

Ligação da metade de baixo: faixa 2 no canal 2 do TCA9548A e no GPIO27, faixa 3 no canal 3 e no GPIO32, exatamente como as faixas 0 e 1 (veja `diagrama_montagem.html`).

---

## Ainda menor: teste de bancada (só o ESP32)
Para só ver o sensor e a mecânica antes de gastar com a meia mesa: `esp32/mesa_teste_3x3/`. São 9 quadradinhos de cobre ou papel alumínio, 9 fios e 9 LEDs, e o jogo roda no próprio ESP32 (veja o LEIAME).
