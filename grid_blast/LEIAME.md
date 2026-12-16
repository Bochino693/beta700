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
| `godot/` | o jogo (**Godot 3.6**): `main.gd` (telas, entrada, placar), `jogos.gd` (a partida e as fases), `mesa.gd` (Wi‑Fi/UDP), `arte.gd` (fontes, cores, logos, ícones), `espelho.gd` (a mesa em 3D na TV), `som.gd` (trilha e efeitos), `main.tscn` (a cena principal, 5 linhas), `ferramentas/` (autotestes) |
| `godot/fontes/` | fontes **Unbounded** e **Sora** (licença livre OFL, arquivos `OFL-*.txt`) |
| `godot/sons/` | trilha da vitrine, trilha da partida e 19 efeitos (`.ogg`) |
| `godot/arte/` | fundo, logos e tela de abertura prontos, e o lugar do **logo da empresa** (veja `arte/LEIAME.txt`) |
| `arte_fonte/` | scripts que geram os sons (`gerar_sons.py`) e o ícone/abertura (`gerar_arte.py`) |
| `esp32/grid_blast_mesa/` | firmware da mesa (Arduino IDE) — **o único firmware do projeto** |
| `esp32/teste_pc/` | roda o firmware no PC, com sensores simulados, para testar sem hardware |
| `diagrama_montagem.html` | diagrama de fiação da mesa (abra no navegador) |
| `video_montagem.mp4` | vídeo de 1 min e meio: cada camada da mesa no seu lugar e a lógica do toque até os LEDs (gerado por `arte_fonte/gerar_video_montagem.py`) |
| `video_fita_de_cobre.mp4` | vídeo de 1 min e meio só do sensor: onde fica o anel de cobre, o corte da mesa, a ligação dos 12 anéis na MPR121, como o quadrado acende e a distribuição na mesa (gerado por `arte_fonte/gerar_video_cobre.py`) |
| `LISTA_DE_MATERIAIS.md` | o que comprar em 2 etapas: primeiro a metade de cima (P1 e P2, mesmo firmware e mesmo APK), depois a de baixo (P3 e P4) |

---

## 1. A partida

**Entrada:** depois do primeiro toque, a mesa acende **4 pontos**, um na posição de cada jogador (P1 e P2 no lado de cima, P3 e P4 no de baixo). Cada um bate no **seu** ponto para entrar: **um toque, um jogador**. Quem entrou fica com o ponto aceso e aparece **PRONTO!** na TV. A partida começa 10 s depois do primeiro (cada novo jogador dá mais tempo), ou na hora se os 4 entrarem.

**Áreas:** quem está sozinho no seu lado da mesa fica com a **metade inteira** daquele lado; dois no mesmo lado dividem a metade em dois quadrantes 6 × 6.

**Fases** (os pontos somam de uma fase para a outra):

| Fase | Mecânica |
|------|----------|
| 1 **CAÇA-LUZES** | luzes da sua cor acendem na sua área; bata antes que apaguem. Quanto mais rápido, mais pontos; combo ×2 e ×3; a dourada vale 300 |
| 2 **CHUVA** | gotas correm do meio da mesa para a sua borda; bata antes que cheguem. A dourada vale mais; deixar passar tira 30 |
| 3 **PINTA TERRITÓRIO** | pinte a sua área; os quadrados vão apagando (piscam antes) e um toque salva |
| 4 **FRENESI** | caça-luzes muito rápido, com muita dourada… e muito vermelho |

**Vermelho atrapalha em todas as fases:** quadrados vermelhos aparecem na sua área; bater neles **tira pontos** (−100, −200 no frenesi) e, no Pinta Território, ainda apaga uma cruz da sua pintura.

Entre as fases aparece **"FASE 2 · CHUVA"** na TV e o número da fase na área de cada jogador. No fim, a **cor de quem venceu toma a mesa inteira**, com fogos.

### O que aparece na TV

| Tela | O que mostra |
|------|--------------|
| **Vitrine** | logo GRID BLAST, a **mesa em 3D ao vivo** (o mesmo desenho que está nos LEDs) e três cenas que se revezam: apresentação, as 4 fases e o **Hall da Fama** (os 5 melhores pontos) |
| **Entrada** | os 4 jogadores lado a lado (P1 a P4): **BATA NO SEU PONTO** ou **PRONTO!**, e a contagem para começar |
| **Partida** | **placar com os 4 jogadores sempre individuais, lado a lado**, cada um na sua cor: pontos grandes, posição ao vivo (1º, 2º…), coroa do líder, barra comparando com o líder, acertos, vermelhos e tickets. Em cima, o tempo da fase e as fases (bolinhas); embaixo, a mesa 3D, com os pontos saindo voando do quadrado tocado. Quem não entrou aparece como **LIVRE** |
| **Fim** | “P3 VENCEU!” com confete, ranking com pontos e tickets, **NOVO RECORDE** e o **mapa de calor** de onde a mesa foi tocada |

Atalhos no PC: clique na **mesa 3D** da TV para tocar nela; **1 a 4** tocam no ponto de entrada de cada jogador, **Espaço** toca num quadrado qualquer, **V** mostra uma mesa virtual plana e **Esc** volta para a vitrine.

---

## 2. TV Box (Godot 3.6, GLES2)

O jogo roda no **Godot 3.6** com o renderizador **GLES2**, o mais leve e o mais estável em TV Box. Roda até nas GPUs antigas (Mali‑400/450, que o Godot 4 não aceita). Para não pesar:
- o fundo e os logos são **imagens prontas** (`godot/arte`), sem efeito de tela cheia a cada quadro;
- não há shader: a mesa 3D é desenhada com polígonos já calculados;
- o número de partículas é limitado.

### Gerar o APK
**No Windows, o jeito mais fácil:** clique duas vezes em **`grid_blast/gerar_apk.bat`**. Ele acha o Godot 3.6 (ou pergunta onde está, só na primeira vez), confere se falta alguma preparação abaixo e gera o APK em `grid_blast/exportado/grid_blast.apk`.

Preparar o Godot **uma vez**:
1. Baixe o **Godot 3.6** (Windows, Standard, 64 bits): https://godotengine.org/download/archive/3.6-stable/
2. Abra o projeto `grid_blast/godot` nele. **Editor → Gerenciar Modelos de Exportação → Baixar.**
3. Instale o **Android SDK** (o jeito mais simples é instalar o Android Studio) e crie a chave de depuração uma vez:
   ```bash
   keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999
   ```
4. **Editor → Configurações do Editor → Exportar → Android:** preencha **Android Sdk Path**, **Debug Keystore** (o `debug.keystore` criado), **Debug Keystore User** `androiddebugkey` e **Debug Keystore Pass** `android`.
5. **Projeto → Exportar → Android (TV Box) → Exportar Projeto** (ou use o `.bat`).

Pela linha de comando (de dentro de `grid_blast/godot`):
```bash
godot --no-window --path . --export-debug "Android (TV Box)" ../exportado/grid_blast.apk
```
O preset já vem pronto: pacote `br.com.lazersport.gridblast` (versão 2.0, atualiza por cima da anterior), `arm64-v8a` e `armeabi-v7a`, permissões de Wi‑Fi, tela cheia deitada.

**Chave de release (para a máquina final):** para atualizar as máquinas sem precisar desinstalar, use sempre a mesma chave sua (`keytool -genkeypair -keystore gridblast.keystore -alias gridblast -keyalg RSA -keysize 2048 -validity 10000`), preencha *Keystore → Release* no preset e exporte **sem** depuração. Guarde o `.keystore` e a senha fora do Git.

### Instalar na TV Box
1. Copie o `grid_blast.apk` para um pendrive. Na TV Box, abra o arquivo pelo gerenciador de arquivos e permita "fontes desconhecidas" quando ela pedir. Também dá pelo cabo: `adb install -r grid_blast.apk`.
2. Na TV Box, conecte o Wi‑Fi na rede **GRIDBLAST** (senha `gridblast2026`). Ela reconecta sozinha quando ligar.
3. Abra o **GRID BLAST**. No rodapé da TV deve aparecer **"MESA OK · 12/12 sensores"**.

> A TV Box precisa de internet para outra coisa? No firmware, use `WIFI_CRIA_REDE 0` com o nome e a senha da rede do local, e ligue a TV Box nessa mesma rede. O jogo acha a mesa sozinho (por broadcast).

### Versão para Windows (PC)
O mesmo jogo também sai como um **`.exe` único** (o jogo vai dentro dele): é só copiar para o PC e clicar duas vezes. Serve para testar e demonstrar no computador ou para ligar a TV num PC em vez da TV Box.

- Abre **direto, sem o ativador por serial**, e **em tela cheia**. **F11** ou **Alt+Enter** alternam entre tela cheia e janela; **Alt+F4** fecha. O APK da TV Box continua com o ativador, como sempre.
- Sem a mesa, jogue pelos atalhos de PC (seção 1): clique na mesa 3D, **1 a 4** para entrar, **V** para a mesa virtual plana.
- Com a mesa: ligue o PC no Wi‑Fi **GRIDBLAST** e, se o Windows perguntar, **permita o GRID BLAST no firewall** (redes privadas). O rodapé mostra **"MESA OK"** quando a mesa conecta.
- Na primeira vez, o Windows pode mostrar *"O Windows protegeu o computador"* (o `.exe` não tem assinatura digital): clique em **Mais informações → Executar assim mesmo**.
- Os recordes do PC ficam em `%APPDATA%\Godot\app_userdata\GRID BLAST\grid_blast.cfg`.

**Gerar o `.exe` no Windows:** clique duas vezes em **`grid_blast/gerar_exe.bat`**. Ele usa o mesmo Godot 3.6 do `gerar_apk.bat` (precisa só dos modelos de exportação, sem Android SDK) e gera `grid_blast/exportado/GRID_BLAST.exe`. Pela linha de comando (de dentro de `grid_blast/godot`):
```bash
godot --no-window --path . --export "Windows (PC)" ../exportado/GRID_BLAST.exe
```
Para o arquivo `.exe` sair com o ícone do GRID BLAST (e não o do Godot), baixe o [`rcedit-x64.exe`](https://github.com/electron/rcedit/releases) e preencha em **Editor → Configurações do Editor → Exportar → Windows → Rcedit**. Sem ele o jogo funciona igual.

Como funciona: o preset **Windows (PC)** (`godot/export_presets.cfg`) leva as marcas `sem_ativador` (desliga o ativador em `autoload/Licenca.gd`) e `tela_cheia` (liga `window/size/fullscreen` no `project.godot`). O preset do Android não tem essas marcas.

---

## 3. Firmware da mesa (ESP32)

### Gravar no ESP32 (Arduino IDE)
1. **Arquivo → Preferências → URLs adicionais para Gerenciadores de Placas:** `https://espressif.github.io/arduino-esp32/package_esp32_index.json`
2. **Ferramentas → Placa → Gerenciador de Placas:** instale **esp32** da **Espressif Systems** (o pacote “Arduino ESP32 Boards” é outro e não serve).
3. **Ferramentas → Gerenciar Bibliotecas:** instale a **FastLED** (versão mais nova). WiFi, WiFiUdp e Wire já vêm com o ESP32.
4. Abra `esp32/grid_blast_mesa/grid_blast_mesa.ino` (a pasta tem o mesmo nome do arquivo).
5. **Ferramentas → Placa → esp32 → ESP32 Dev Module**, escolha a **Porta** e clique em **Carregar**. Parou em `Connecting...`? Segure o botão **BOOT**.
6. Monitor Serial em **115200**: aparece `GRID BLAST - mesa` e quantos sensores responderam.

| Erro na IDE | O que fazer |
|-------------|-------------|
| `LiquidCrystal_I2C.h: No such file` ou `Sketch too big` | o código aberto é o da versão antiga (ARENA NEON, Arduino Mega + LCD), que saiu do projeto. Abra o `grid_blast_mesa.ino` |
| `Este firmware e para ESP32` | a placa escolhida não é ESP32: escolha **ESP32 Dev Module** |
| `Placa do pacote 'Arduino ESP32 Boards'` ou erros de `pinMode` dentro da FastLED | troque para o pacote **esp32 da Espressif** e a placa **ESP32 Dev Module** |
| `Failed to connect to ESP32` | segure o **BOOT** durante o `Connecting...` e use um cabo USB de dados |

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

### Teste rápido só com o ESP32 (mesa 3 × 3)
Para provar a ideia **sem MPR121, sem TCA9548A, sem 74AHCT125 e sem TV**: o firmware `esp32/mesa_teste_3x3/mesa_teste_3x3.ino` usa os **sensores de toque que já vêm dentro do ESP32** e roda o jogo inteiro no próprio chip (placar no Monitor Serial).

- **Peças:** ESP32 DevKit, 9 quadradinhos de fita de cobre ou papel alumínio (~5 × 5 cm, com furo de ~2 cm no meio para a luz), 9 fios e 9 LEDs WS2812B (um pedaço de fita).
- **Ligação** (desenho em `esp32/mesa_teste_3x3/ligacao_mesa_3x3.png`): quadrados 1 a 9 → GPIO 4, 2, 15, 13, 12, 14, 27, 33, 32. Fita: DIN → GPIO25, 5V → VIN, GND → GND. Fita em zigue-zague (a fileira do meio volta).
- **Jogo:** toque em qualquer quadrado → 3, 2, 1 → **CAÇA-LUZES** (bata na luz azul; dourada vale 300) → **PINTA** (pinte de verde e salve os que piscam) → **FRENESI** (rápido). Em todas as fases o **vermelho tira pontos** (−100, −200 no frenesi).
- **Monitor Serial 115200:** `d` mostra os valores dos sensores, `c` recalibra. Ao ligar, deixe a mão longe por 2 s (ele calibra sozinho).
- Toque fantasma? Suba `SENSIBILIDADE` (padrão 25 %). Não pega o toque? Baixe para 15, encurte os fios.
- Se a gravação falhar, solte o fio do GPIO12 (e do GPIO2) só durante o upload.

---

## 4. Ajustes no Godot

| Onde | O quê |
|------|-------|
| `main.gd` → `PONTOS_POR_TICKET` | quantos pontos valem 1 ticket (padrão 500) |
| `main.gd` → `ESPERA_ENTRADA` | segundos para os outros entrarem depois do primeiro (padrão 10) |
| `jogos.gd` → `FASES` | nome, dica e duração de cada fase (padrão 18, 18, 18 e 16 s) |
| `jogos.gd` → `PONTOS_ENTRADA` | onde ficam os 4 pontos de entrada na mesa |
| `mesa.gd` → `brilho` | brilho geral da mesa (0 a 1) |
| `mesa.gd` → `IP_PADRAO` / linha de comando `--esp=IP` | endereço da mesa |
| `main.gd` → `GIRO_ESPELHO` | como a mesa 3D aparece na TV. `1` (padrão) = torre do lado da coluna 0: quem olha a TV vê o lado de P1/P2 à direita. Se a torre ficar em outro lado, teste `0`, `2` ou `3` |
| `main.gd` → `VOLUME_MUSICA_DB`, `VOLUME_EFEITOS_DB`, `MUSICA_LIGADA` | volume da trilha e dos efeitos (em dB; −6 = metade do volume) e liga/desliga a trilha |
| `godot/arte/logo_empresa.png` | logo oficial da empresa no canto da TV (PNG com fundo transparente). Sem o arquivo, aparece o letreiro LAZER & SPORT |

Os 5 melhores pontos ficam em `user://grid_blast.cfg`.

---

## 5. Testes que já rodam

```bash
# robôs entram pelos pontos e jogam as 4 fases com 4, 2, 1 e 3 jogadores + protocolo UDP
godot --path godot --autoteste
# o mesmo, salvando uma foto de cada tela
godot --path godot --resolution 1920x1080 --autoteste --capturas=/pasta/das/fotos
```
```bash
# 20 testes do firmware (mapa dos sensores, toque, palma, reenvio, LEDs, sensor que cai e volta)
cd esp32/teste_pc && g++ -std=gnu++17 -Iinc main.cpp -o teste_mesa && ./teste_mesa
```

Para refazer os sons ou as imagens (fundo, logos, ícone, abertura): `cd arte_fonte && python3 gerar_sons.py ../godot/sons` e `python3 gerar_arte.py ../godot` (precisam de numpy, Pillow e ffmpeg).

**Ainda não foi testado:** o hardware real, a compilação com o pacote real do ESP32 (só com o simulador de PC) e o `.apk` numa TV Box de verdade.
