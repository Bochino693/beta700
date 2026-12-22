# TOCA DO DINO — o martelinho dos dinossaurinhos (Godot 3.6)

Jogo de martelar para **1 criança por vez**, na TV, com **botões arcade**. Os dinossaurinhos saem das tocas e a criança bate no botão da toca certa antes que eles se escondam. Roda na **TV Box Android** (APK) e no **PC com Windows** (`.exe`).

| Arquivo | O que é |
|---------|---------|
| `godot/main.gd` | o jogo inteiro: telas, dinos, placar, menu e sons (gerados no próprio script, sem imagens nem áudios) |
| `godot/main.tscn` | a cena (um `Node2D` com o `main.gd`) |
| `godot/fontes/` | fontes **Unbounded** e **Sora** (licença livre OFL) |
| `godot/ferramentas/teste_auto.gd` | autoteste: joga sozinho e confere tudo (seção 5) |
| `godot/ferramentas/gerar_icone.gd` | gera o ícone com a arte do jogo |
| `godot/ferramentas/medir.gd` | mede o peso do jogo (quadros por segundo, desenhos, memória) |
| `arduino/toca_do_dino_arduino/` | programa do Arduino (Nano com encoder USB, ou Leonardo / Pro Micro) que lê as marteladas nas tocas — seção 2b |
| `gerar_apk.bat` / `gerar_exe.bat` | geram o APK da TV Box e o `.exe` do PC (Windows) |

> O nome aparece em poucos lugares do `main.gd` (logo, títulos e `config/name` no `project.godot`): dá para trocar sem mexer no jogo.

---

## 1. Como se joga

Cada **botão arcade** fica no lugar da sua toca na tela. Dino subiu: bata no botão dele.

| Quem sai da toca | O que fazer |
|------------------|-------------|
| **DINO** (rex, tricerátopo ou estegossauro) | bata! **+100**, e quanto mais rápido, mais pontos |
| **DINO DE OURO** | aparece pouco e some rápido: **+300** |
| **DINO DE CAPACETE** | precisa de **2 marteladas** |
| **ESPINHUDO** | **NÃO bata**: espeta e tira **100 pontos** |

- Acertos seguidos fazem **COMBO** (×2, ×3, ×4). Errou ou bateu no espinhudo, o combo zera.
- **RETA FINAL:** nos últimos 10 s os pontos valem **em dobro**.
- No fim, os **5 melhores** entram no recorde.

**Fluxo:** vitrine (os dinos brincando sozinhos, recordes e "como jogar") → aperte um botão (ou ponha a ficha) → **3, 2, 1** → partida → resultado.

## 2. Botões e encoder USB

O encoder USB dos botões arcade aparece para a TV Box como **teclado** ou como **controle (joystick)**: os dois funcionam.

**Sem configurar nada:**
- **controle:** botões 1, 2, 3… na ordem de leitura das tocas (da esquerda para a direita, de cima para baixo);
- **teclado:** Q W E / A S D / Z X C (com 5 tocas, Q W E A S da esquerda para a direita), o teclado numérico (7 8 9 / 4 5 6 / 1 2 3) e, com 5 ou 6 tocas, também 1 a 6.

**APRENDER BOTÕES** (no menu): a TV pede um botão de cada vez — cada **toca** (na ordem em que acendem na tela), depois a **entrada do moedeiro** (ficha) e o **botão de serviço** (abre o menu). Um botão não vale para duas tocas. A máquina não tem moedeiro ou botão de serviço? Espere 8 s e ele pula. Depois de aprender, as teclas de fábrica deixam de valer; **BOTÕES DE FÁBRICA** volta para o padrão acima.

## 2b. Arduino (marteladas nas tocas de verdade)

O Arduino lê as tocas da máquina (botão, micro chave ou **disco piezo** que sente a martelada) e passa para a TV Box. O programa é `arduino/toca_do_dino_arduino/toca_do_dino_arduino.ino` e percebe sozinho qual placa é.

### Com Arduino NANO (+ encoder USB)
O Nano **não consegue virar teclado USB** (o USB dele só serve para gravar). Por isso ele **aperta os botões de um encoder USB de fliperama** (zero delay, o mesmo dos botões arcade): cada saída do Nano puxa uma entrada do encoder para o GND por um instante, igual a um botão. A TV Box e o Windows veem o encoder como controle, sem instalar nada.

No Arduino IDE: **Ferramentas → Placa → Arduino Nano** (se der erro ao gravar, **Processador → ATmega328P (Old Bootloader)**).

| Toca (ordem de leitura da tela) | Sensor com piezo | Sensor com botão | Saída do Nano → encoder |
|------|------|------|------|
| 1 | A0 | A0 | D2 → botão 1 do encoder |
| 2 | A1 | A1 | D3 → botão 2 |
| 3 | A2 | A2 | D4 → botão 3 |
| 4 | A3 | A3 | D5 → botão 4 |
| 5 | A4 | A4 | D6 → botão 5 |
| 6 | A5 | A5 | D7 → botão 6 |
| 7 | A6 | D10 | D8 → botão 7 |
| 8 | A7 | D11 | D9 → botão 8 |

- **GND do Nano no GND do encoder: obrigatório** (senão a saída não "aperta").
- **Moedeiro e botão de serviço:** direto no encoder, como sempre (não passam pelo Nano).
- **Energia:** o cabo USB do Nano numa porta USB da TV Box ou num carregador de celular.
- **9 tocas com piezo:** um Nano lê até 8. Use dois Nanos no mesmo encoder (um com `QTD_TOCAS 5`, outro com `4`), ou deixe a 9ª toca com botão direto no encoder.
- Quer isolar tudo? Ponha um optoacoplador (PC817) em cada saída e mude `COM_OPTO` para `1`.
- Depois de ligar: no jogo, **CONFIGURAÇÃO → APRENDER BOTÕES** e bata em cada toca na ordem que a TV pedir (cada encoder numera os botões do seu jeito).

Com **botão** (sem piezo) a toca nem precisa do Arduino: pode ir direto no encoder. O Nano ajuda a não contar batida repetida e a ignorar a tremida que passa para a toca vizinha.

### Com Arduino LEONARDO / PRO MICRO (sem encoder)
Essas placas têm USB próprio (chip ATmega32U4) e **viram teclado USB**: mandam **Q W E A S D Z X C** (uma tecla por toca), que o jogo entende com 5, 6 ou 9 tocas sem aprender botões. Placa no IDE: **Arduino Leonardo** (serve para o Pro Micro 5 V). Tocas 1 a 9 nos pinos **2 a 10** (botão) ou **A0 A1 A2 A3 4 6 8 9 10** (piezo); moedeiro no pino **0 (RX)** → F; serviço no pino **1 (TX)** → F1.

### Sensor de cada toca (`USAR_PIEZO` no começo do programa)
- `0` = **botão arcade, micro chave ou contato** embaixo da tampa: um fio no pino e o outro no GND, sem resistor;
- `1` = **disco piezo** colado embaixo da tampa: fio vermelho no pino, preto no GND e um **resistor de 1 MΩ** entre o pino e o GND (para proteger mais, um diodo zener de 5,1 V no mesmo lugar). A martelada treme a mesa toda: o programa escuta todas as tocas por 3 ms e fica só com a batida mais forte.

Ordem das tocas: de cima para baixo, da esquerda para a direita (com 5 tocas, que ficam numa fileira só, da esquerda para a direita). Com menos tocas, ligue só as primeiras e ajuste `QTD_TOCAS`.

Outros ajustes no começo do programa: `LIMIAR` (força mínima da batida no piezo; suba se disparar sozinho), `ESPERA_MESMA_MS` (a mesma toca não conta duas vezes seguidas), `ESPERA_OUTRA_MS` (tremida que passa para a toca vizinha não conta), `APERTO_MS` (quanto tempo o "botão" fica apertado). Com `DEPURAR 1`, o **Monitor Serial** (115200) mostra cada batida e a força dela — bom para acertar o `LIMIAR`. O LED da placa pisca a cada batida.

## 3. Menu do operador

Abre com a **tecla 9 do controle remoto**, **F1** ou **M** (ou o botão de serviço aprendido). Setas para cima/baixo escolhem, esquerda/direita mudam, OK confirma, 9 ou Esc salva e sai.

| Opção | Valores |
|-------|---------|
| **MODO** | LIVRE (aperta e joga) · FICHA (cada partida gasta fichas) |
| **FICHAS POR PARTIDA** | quantas fichas cada partida gasta |
| **FICHAS GUARDADAS** | fichas que já entraram e ainda não foram usadas (ficam salvas mesmo se desligar) |
| **BURACOS (BOTÕES)** | 5, 6 ou 9 tocas — o mesmo número de botões da máquina |
| **TEMPO DE JOGO** | 30, 45, 60 ou 90 s |
| **DIFICULDADE** | FÁCIL · MÉDIO · DIFÍCIL (velocidade dos dinos) |
| **QUALIDADE DA IMAGEM** | AUTOMÁTICA · TV BOX · PC (seção 4) |
| **VOLUME DA MÚSICA / DOS EFEITOS** | 0 a 10 |
| **APRENDER BOTÕES / BOTÕES DE FÁBRICA** | seção 2 |
| **ZERAR RECORDES** | pede OK duas vezes |

**Ficha:** tecla **F** no PC ou a entrada do moedeiro. **Esc** volta para a vitrine. No PC, **F11** ou **Alt+Enter** alternam tela cheia e janela.

## 4. TV Box (APK) e PC (.exe)

O jogo usa o **Godot 3.6** com **GLES2**, o renderizador mais leve: roda até em TV Box com GPU antiga (Mali-400/450).

### Leve na TV Box, caprichado no PC
Tudo o que não mexe — o cenário (serra, vulcão, morros com mata, palmeiras, samambaias, cerca de troncos, gramado com folhinhas, pegadas, ninhos, pedras), o fundo e a beirada das tocas, o sol e as nuvens — é **pintado uma vez numa imagem**; cada dino vira um **retrato pintado** que só é refeito quando ele muda de cara (pisca, leva susto, fica tonto). A cada quadro a tela só cola essas imagens: **cerca de 120 desenhos por quadro, em vez de ~2000** (16 vezes menos), o que alivia muito a GPU fraca da TV Box.

| Qualidade | O que muda |
|-----------|------------|
| **TV BOX** | as imagens são pintadas no tamanho da tela |
| **PC** | as imagens são pintadas no **dobro do tamanho** e reduzidas: bordas lisas, sem serrilhado |

**AUTOMÁTICA** (padrão) usa TV BOX no Android e PC no Windows. Trocar a qualidade repinta na hora, sem reiniciar.

**APK, no Windows:** clique duas vezes em **`gerar_apk.bat`**. Ele acha o Godot 3.6 (ou pergunta onde está, só na primeira vez), confere a preparação e gera `exportado/toca_do_dino.apk`.

Preparar o Godot **uma vez** (igual ao GRID BLAST):
1. Baixe o **Godot 3.6** (Windows, Standard, 64 bits): https://godotengine.org/download/archive/3.6-stable/
2. Abra o projeto `toca_do_dino/godot`. **Editor → Gerenciar Modelos de Exportação → Baixar.**
3. Instale o **Android SDK** (o mais simples é instalar o Android Studio) e crie a chave de depuração:
   ```bash
   keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999
   ```
4. **Editor → Configurações do Editor → Exportar → Android:** preencha **Android Sdk Path**, **Debug Keystore** (o `debug.keystore`), **Debug Keystore User** `androiddebugkey` e **Debug Keystore Pass** `android`.

Pela linha de comando (de dentro de `toca_do_dino/godot`):
```bash
godot --no-window --path . --export-debug "Android (TV Box)" ../exportado/toca_do_dino.apk
```
Pacote `br.com.lazersport.tocadodino`, `arm64-v8a` e `armeabi-v7a`, tela cheia deitada. Para atualizar as máquinas sem desinstalar, crie uma chave de release sua (`keytool -genkeypair -keystore tocadodino.keystore -alias tocadodino -keyalg RSA -keysize 2048 -validity 10000`), preencha *Keystore → Release* no preset e exporte sem depuração. Guarde o `.keystore` e a senha fora do Git.

**Instalar:** copie o APK para um pendrive e abra na TV Box (permita "fontes desconhecidas"), ou `adb install -r toca_do_dino.apk`.

**PC (Windows):** **`gerar_exe.bat`** gera `exportado/TOCA_DO_DINO.exe` (um arquivo só, com o jogo dentro, abre em tela cheia). Precisa só dos modelos de exportação. Linha de comando:
```bash
godot --no-window --path . --export "Windows (PC)" ../exportado/TOCA_DO_DINO.exe
```
Na primeira vez o Windows pode mostrar *"O Windows protegeu o computador"*: **Mais informações → Executar assim mesmo**.

## 5. Autoteste

Joga sozinho e confere a vitrine, a partida (pontos, acertos, combo, espinhudo, martelada no buraco vazio), os recordes, o modo FICHA, o menu (troca de buracos) e o APRENDER BOTÕES (moedeiro e botões aprendidos). No fim mostra **TODOS OS TESTES PASSARAM**:
```bash
godot --path . --autoteste
```
Com `--capturas=PASTA` ele salva fotos de cada tela; com `--icone=arquivo.png` gera o ícone (512 × 512). As duas opções precisam de janela (no Linux sem tela, use `xvfb-run`).

**Medir o peso:** `godot --path . --autoteste --medir` fica 8 s na vitrine e 8 s numa partida e mostra os milissegundos por quadro, as chamadas de desenho e a memória (com `--foto=/pasta/nome`, salva uma foto de cada fase).
