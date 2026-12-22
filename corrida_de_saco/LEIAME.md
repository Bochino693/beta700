# CORRIDA DE SACO 3D — festa junina (Godot 3.6)

Corrida de saco em **3D** para **1 criança por vez**, na TV, com **botões arcade** ou com **pulo de verdade** num tapete lido por um **Arduino**. A câmera fica atrás da criança, que pula dentro do saco por uma pista de terra de **4 faixas** contra 3 amigos (o computador), desviando de fardos de feno e poças de lama e pegando milhos até a chegada. Roda na **TV Box Android** (APK) e no **PC com Windows** (`.exe`).

| Arquivo | O que é |
|---------|---------|
| `godot/main.gd` | o jogo inteiro: monta o cenário e os personagens 3D com formas geradas no próprio script, desenha o placar e sintetiza os sons (sem modelos, imagens nem áudios) |
| `godot/main.tscn` | a cena (um `Spatial` com o `main.gd`) |
| `godot/fontes/` | fontes **Unbounded** e **Sora** (licença livre OFL) |
| `godot/ferramentas/teste_auto.gd` | autoteste: corre sozinho e confere tudo (seção 5) |
| `godot/ferramentas/gerar_icone.gd` | gera o ícone com o próprio boneco 3D do jogo |
| `godot/ferramentas/medir.gd` | mede o peso do jogo (quadros por segundo, desenhos, vértices) — seção 6 |
| `arduino/corrida_de_saco_arduino/` | programa do Arduino (Nano com encoder USB, ou Leonardo / Pro Micro) do tapete de pulo — seção 2b |
| `gerar_apk.bat` / `gerar_exe.bat` | geram o APK da TV Box e o `.exe` do PC (Windows) |

---

## 1. Como se joga

| Botão | O que faz |
|-------|-----------|
| **PULAR** (o botão grande) | cada aperto é um pulo para a frente |
| **ESQUERDA / DIREITA** | troca de faixa |

**O ritmo do pulo é o segredo:**
- **PULO BOM:** apertou com o saco parado no chão.
- **PULO PERFEITO:** apertou **bem quando o saco tocou o chão** (ou um pouquinho antes): vai mais longe!
- **TROPEÇOU:** apertou demais com o saco no ar: a criança cai e perde tempo. No nível FÁCIL ninguém tropeça.

**Na pista:**
- **FARDO DE FENO:** bateu, caiu (quica para trás, dá tempo de desviar). Nenhuma fileira fecha as 4 faixas: sempre sobra caminho.
- **POÇA DE LAMA:** atola por um instante e o saco sai sujo de barro.
- **MILHO:** passe por cima para pegar. Conta no resultado.

Chegou primeiro? **Pódio** com o campeão no alto. O tempo entra no recorde: **os 5 melhores de cada distância**.

**Personagens:** VOCÊ (camisa vermelha e chapéu de palha), ZÉ (azul, chapéu de palha), CHICA (rosa, tranças de contas com laço e flor) e TONICO (verde, boné). Na vitrine corre também o LULA (laranja). Todos com olhos que piscam, expressões (feliz, boca aberta, tonto, aflito), braços que balançam, o número nas costas e o cabelo e o chapéu que **quicam** a cada pulo.

**Visual (versão 3.1): tudo 3D, liso e colorido.** Nada de textura de pixel: cada objeto é uma peça inteira, feita de malhas lisas com cor própria, num **dia de sol** de céu azul:
- **bonecos:** crianças gordinhas de cabeça redonda e lisa, olhos grandes de desenho animado (íris, dois brilhos e cílios na Chica), bochechas rosadas, sardas, sorriso com dentes e língua, franja em mechas, camisa com lenço e botões, mãos com dedão e o número nas costas; o saco de estopa tem a boca enrolada, faixas coloridas, remendos redondos e laço de corda;
- **chapéus:** chapéu de palha com a copa amassada, aros de palha, fita, palha arrepiada na beirada e remendos; boné com aba larga, botão e escudo de estrela; tranças com laços cor-de-rosa e uma flor;
- **arraial:** grama e pista com cor suave (sem quadriculado), faixas brancas, cerca com pontas coloridas, árvores de copa redonda, moitas com frutinhas, flores, barracas, bandeirinhas e público colorido (com sombra redonda no chão);
- **obstáculos:** fardo de feno com quinas arredondadas e barbante, milho com grãos, poça de lama;
- **placar:** painéis com espessura 3D e letras com relevo.

**Fluxo:** vitrine (os amigos correndo sozinhos, "como jogar" e recordes) → aperte PULAR (ou ponha a ficha) → a câmera mostra o rosto de cada um e gira para trás da criança no **3, 2, 1** → corrida → chegada → pódio e resultado (tempo, pulos perfeitos, milhos, tropeços).

### Máquina com um botão só?
No menu, **DESVIOS: DESLIGADOS** tira o feno, a lama e o milho: a corrida fica só no ritmo do pulo, e ESQUERDA/DIREITA não fazem nada.

### Pulo de verdade (tapete + Arduino)
A criança pula **dentro do saco de verdade**, em cima de um tapete de contato. O Arduino manda um pulo cada vez que ela **sai do chão**, e o boneco sobe junto. No menu, **COMO A CRIANÇA PULA: PULO DE VERDADE (TAPETE)**:
- pular rápido **nunca derruba** (o pulo fica guardado para quando o boneco cair);
- **emendar um pulo no outro é PERFEITO** (vai mais longe): quem pula sem parar ganha;
- as frases da tela mudam ("PULE NO TAPETE PARA CORRER!", "PULE SEM PARAR!").

Sugestão: **DISTÂNCIA 40 m** (uns 35 pulos) e **DESVIOS DESLIGADOS**, ou ligue dois botões/tapetes de lado no Arduino.

## 2. Botões e encoder USB

O encoder USB aparece para a TV Box como **teclado** ou como **controle (joystick)**: os dois funcionam.

**Sem configurar nada:**
- **PULAR:** qualquer botão do controle, ou Espaço, Enter, seta para cima, W, Z ou X;
- **ESQUERDA / DIREITA:** setas, A / D, o direcional do controle ou o manche para os lados.

**APRENDER BOTÕES** (no menu): a TV pede um botão de cada vez — **PULAR**, um **segundo botão de pular** (opcional, para máquina com dois botões grandes), **ESQUERDA**, **DIREITA**, a **entrada do moedeiro** e o **botão de serviço** (abre o menu). Vale botão do encoder, tecla ou o manche. Um botão não vale para duas funções. Não tem algum deles? Espere 8 s e ele pula (sem ESQUERDA, ele pula a DIREITA também). Depois de aprender, as teclas de fábrica deixam de valer; **BOTÕES DE FÁBRICA** volta para o padrão acima.

## 2b. Arduino (tapete de pulo)

O Arduino lê o tapete de contato e manda um pulo cada vez que a criança **sai do chão**. O programa é `arduino/corrida_de_saco_arduino/corrida_de_saco_arduino.ino` e percebe sozinho qual placa é.

### Com Arduino NANO (+ encoder USB)
O Nano **não consegue virar teclado USB** (o USB dele só serve para gravar). Por isso ele **aperta um botão de um encoder USB de fliperama** (zero delay, o mesmo dos botões arcade): a saída do Nano puxa a entrada do encoder para o GND por um instante, igual a um botão. No jogo **qualquer botão do controle pula**, então funciona sem aprender nada.

No Arduino IDE: **Ferramentas → Placa → Arduino Nano** (se der erro ao gravar, **Processador → ATmega328P (Old Bootloader)**).

| Ligação | Entrada no Nano | Saída do Nano → encoder |
|---------|-----------------|--------------------------|
| tapete de contato (ou botão grande) | D2 | D6 → qualquer botão do encoder (PULAR) |
| tapete ou botão da esquerda (opcional) | D3 | D7 → ESQUERDA do manche no encoder |
| tapete ou botão da direita (opcional) | D4 | D8 → DIREITA do manche no encoder |

- **GND do Nano no GND do encoder: obrigatório** (senão a saída não "aperta").
- **Moedeiro e botão de serviço:** direto no encoder, como sempre (não passam pelo Nano).
- **Energia:** o cabo USB do Nano numa porta USB da TV Box ou num carregador de celular.
- Esquerda/direita no conector do manche já valem como lados. Ligou em botões comuns do encoder? Use **APRENDER BOTÕES** no menu.
- Quer isolar tudo? Ponha um optoacoplador (PC817) em cada saída e mude `COM_OPTO` para `1`.

### Com Arduino LEONARDO / PRO MICRO (sem encoder)
Essas placas têm USB próprio (chip ATmega32U4) e **viram teclado USB**. Placa no IDE: **Arduino Leonardo** (serve para o Pro Micro 5 V).

| Ligação | Pino | Tecla que manda |
|---------|------|-----------------|
| tapete de contato (ou botão grande) | 2 | Espaço (PULAR) |
| botão ou tapete da esquerda (opcional) | 3 | seta para a esquerda |
| botão ou tapete da direita (opcional) | 4 | seta para a direita |
| moedeiro (pulso para o GND) | 5 | F (uma ficha) |
| botão de serviço | 6 | F1 (abre o menu) |

### O tapete
Cada sensor: um fio no pino e o outro no **GND** (não precisa de resistor). O tapete é um contato **normalmente aberto** que fecha com a criança em cima (tapete de pressão, ou duas chapas finas separadas por espuma furada).

No começo do programa:
- `MODO_TAPETE 1` = tapete (manda o pulo quando a criança **sai** do chão) · `0` = botão grande (manda quando aperta);
- `FIRME_AR_MS`, `NO_CHAO_MIN_MS`, `ENTRE_PULOS_MS` = filtros contra pulo fantasma (saco balançando, fio comprido);
- `APERTO_MS` = quanto tempo o "botão" fica apertado;
- `DEPURAR 1` = abra o **Monitor Serial** (115200) e veja quanto tempo a criança fica no chão.

O LED da placa acende enquanto a criança está no tapete e pisca a cada pulo mandado. Ao ligar, a placa espera 1,5 s antes de começar (tempo de a TV Box reconhecer o teclado ou o encoder).

## 3. Menu do operador

Abre com a **tecla 9 do controle remoto**, **F1** ou **M** (ou o botão de serviço aprendido). Setas para cima/baixo escolhem, esquerda/direita mudam, OK confirma, 9 ou Esc salva e sai.

| Opção | Valores |
|-------|---------|
| **MODO** | LIVRE (aperta e joga) · FICHA (cada corrida gasta fichas) |
| **FICHAS POR PARTIDA** | quantas fichas cada corrida gasta |
| **FICHAS GUARDADAS** | fichas que já entraram e ainda não foram usadas (ficam salvas mesmo se desligar) |
| **DISTÂNCIA DA CORRIDA** | 40, 60, 80 ou 100 m (cada distância tem os seus recordes) |
| **DIFICULDADE** | FÁCIL · MÉDIO · DIFÍCIL: muda a janela do pulo perfeito, o tropeço, o quanto os amigos erram o ritmo e a quantidade de feno |
| **COMO A CRIANÇA PULA** | APERTA O BOTÃO · PULO DE VERDADE (TAPETE) (seção 1) |
| **DESVIOS (FENO, LAMA, MILHO)** | LIGADOS · DESLIGADOS (seção 1) |
| **QUALIDADE DA IMAGEM** | AUTOMÁTICA · TV BOX LEVE · TV BOX · PC · PC MÁXIMA (seção 4); trocar reinicia o jogo ao sair do menu |
| **VOLUME DA MÚSICA / DOS EFEITOS** | 0 a 10 |
| **APRENDER BOTÕES / BOTÕES DE FÁBRICA** | seção 2 |
| **ZERAR RECORDES** | pede OK duas vezes |

**Ficha:** tecla **F** no PC ou a entrada do moedeiro. **Esc** volta para a vitrine (e ela volta sozinha se ninguém apertar nada por um tempo). No PC, **F11** ou **Alt+Enter** alternam tela cheia e janela.

## 4. TV Box (APK) e PC (.exe)

O jogo usa o **Godot 3.6** com **GLES2**, o renderizador mais leve: roda em TV Box com GPU antiga. Para o 3D não pesar:
- os personagens e o cenário são malhas **lisas** feitas no script, com cor nos vértices (sem textura nenhuma: nada de pixel quebrado), **luz desenhada (toon)** suave e contorno escuro; tudo o que é parado vira uma malha só por pedaço de pista;
- as sombras são **manchas redondas** no chão (leves e iguais em toda placa), não sombras calculadas;
- o público é desenhado em lote (**MultiMesh**), a pista é dividida em pedaços de 30 m e o que está fora da câmera não é desenhado; neblina esconde o fim da pista;
- o céu é uma cúpula desenhada (azul de dia, nuvens fofas e o sol com brilho), igual em toda placa de vídeo;
- o **antisserrilhado (MSAA) fica desligado**: em várias placas GLES2 ele deixa a tela preta. No lugar dele, todas as qualidades usam o **FXAA** (alisa as bordas sem pesar) e o PC ainda desenha o 3D maior e reduz (abaixo).

### Qualidade da imagem
| Qualidade | Para quê | O que muda |
|-----------|----------|------------|
| **TV BOX LEVE** | TV Box mais fraca (ex.: Aquário STV-2000, 1 GB) | 3D em 75 % da tela, malhas com menos detalhe, um terço do público, vê até 60 m |
| **TV BOX** | TV Box comum (ex.: Aquário STV-3000, Mali-450 / S905W) | tela cheia, bonecos e cenário com detalhe médio, metade do público, vê até 74 m |
| **PC** | Windows | 3D desenhado em 1,5× e reduzido (**bordas bem lisas**), malhas com todo o detalhe, público cheio, luz calculada em cada ponto |
| **PC MÁXIMA** | PC com placa de vídeo | 3D em 2×, ainda mais detalhe nas curvas, mais público, vê até 110 m |

**AUTOMÁTICA** (padrão) usa **TV BOX** no Android e **PC** no Windows. Ela mede os quadros por segundo na vitrine e, se ficar abaixo de ~38, desce um nível sozinha (TV Box → **TV BOX LEVE**; PC fraco → **TV BOX**) e grava (aparece, por exemplo, "AUTOMÁTICA (TV BOX LEVE)" no menu; escolher a AUTOMÁTICA de novo mede outra vez). Para ver no PC como fica na TV Box: `godot --path . --qualidade=tvbox` (ou `leve`, `pc`, `pc_max`).

**APK, no Windows:** clique duas vezes em **`gerar_apk.bat`**. Ele acha o Godot 3.6 (ou pergunta onde está, só na primeira vez), confere a preparação e gera `exportado/corrida_de_saco.apk`.

Preparar o Godot **uma vez** (igual ao GRID BLAST):
1. Baixe o **Godot 3.6** (Windows, Standard, 64 bits): https://godotengine.org/download/archive/3.6-stable/
2. Abra o projeto `corrida_de_saco/godot`. **Editor → Gerenciar Modelos de Exportação → Baixar.**
3. Instale o **Android SDK** (o mais simples é instalar o Android Studio) e crie a chave de depuração:
   ```bash
   keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999
   ```
4. **Editor → Configurações do Editor → Exportar → Android:** preencha **Android Sdk Path**, **Debug Keystore** (o `debug.keystore`), **Debug Keystore User** `androiddebugkey` e **Debug Keystore Pass** `android`.

Pela linha de comando (de dentro de `corrida_de_saco/godot`):
```bash
godot --no-window --path . --export-debug "Android (TV Box)" ../exportado/corrida_de_saco.apk
```
Pacote `br.com.lazersport.corridadesaco`, `arm64-v8a` e `armeabi-v7a`, tela cheia deitada. Para atualizar as máquinas sem desinstalar, crie uma chave de release sua (`keytool -genkeypair -keystore corridadesaco.keystore -alias corridadesaco -keyalg RSA -keysize 2048 -validity 10000`), preencha *Keystore → Release* no preset e exporte sem depuração. Guarde o `.keystore` e a senha fora do Git.

**Instalar:** copie o APK para um pendrive e abra na TV Box (permita "fontes desconhecidas"), ou `adb install -r corrida_de_saco.apk`.

**PC (Windows):** **`gerar_exe.bat`** gera `exportado/CORRIDA_DE_SACO.exe` (um arquivo só, com o jogo dentro, abre em tela cheia). Precisa só dos modelos de exportação. Linha de comando:
```bash
godot --no-window --path . --export "Windows (PC)" ../exportado/CORRIDA_DE_SACO.exe
```
Na primeira vez o Windows pode mostrar *"O Windows protegeu o computador"*: **Mais informações → Executar assim mesmo**.

## 5. Autoteste

Corre três corridas sozinho e confere: a vitrine e os 5 bonecos 3D; na 1ª corrida um robô que pula no ritmo perfeito, troca de faixa, pega milhos, se afoba de propósito (tropeço) e bate num feno e numa lama postos na frente dele — e mesmo assim ganha e faz NOVO RECORDE; na 2ª, sem desvios e sempre atrasado, chega mais devagar e entra em 2º no recorde; na 3ª, no **PULO DE VERDADE**, um "Arduino" pula a cada 0,27 s (mais rápido que o boneco) e confere que ninguém tropeça e que emendar os pulos é perfeito. Depois confere o pódio, o modo FICHA, a volta para a vitrine, o menu (distância e desvios) e o APRENDER BOTÕES (dois botões de pular, manche, moedeiro). No fim mostra **TODOS OS TESTES PASSARAM**:
```bash
godot --path . --autoteste
```
Com `--capturas=PASTA` ele salva fotos de cada tela; com `--icone=arquivo.png` gera o ícone (512 × 512). As duas opções precisam de janela (no Linux sem tela, use `xvfb-run`).

## 6. Medir o peso (TV Box × PC)

```bash
godot --path . --autoteste --medir --qualidade=tvbox
```
Fica 8 s na vitrine e 8 s numa corrida apertando sozinho e mostra: milissegundos por quadro (o pior também), chamadas de desenho 3D e 2D, objetos, vértices, trocas de material, memória e as malhas mais pesadas. Com `--foto=/pasta/nome` salva uma foto de cada fase. Os números de verdade dependem da TV Box: nela, quem mede é a qualidade **AUTOMÁTICA** (seção 4).
