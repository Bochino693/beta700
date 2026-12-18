# CORRIDA DE SACO 3D — festa junina (Godot 3.6)

Corrida de saco em **3D** para **1 criança por vez**, na TV, com **botões arcade**. A câmera fica atrás da criança, que pula dentro do saco por uma pista de terra de **4 faixas** contra 3 amigos (o computador), desviando de fardos de feno e poças de lama e pegando milhos até a chegada. Roda na **TV Box Android** (APK) e no **PC com Windows** (`.exe`).

| Arquivo | O que é |
|---------|---------|
| `godot/main.gd` | o jogo inteiro: monta o cenário e os personagens 3D com formas geradas no próprio script, desenha o placar e sintetiza os sons (sem modelos, imagens nem áudios) |
| `godot/main.tscn` | a cena (um `Spatial` com o `main.gd`) |
| `godot/fontes/` | fontes **Unbounded** e **Sora** (licença livre OFL) |
| `godot/ferramentas/teste_auto.gd` | autoteste: corre sozinho e confere tudo (seção 5) |
| `godot/ferramentas/gerar_icone.gd` | gera o ícone com o próprio boneco 3D do jogo |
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

**Personagens:** VOCÊ (camisa xadrez vermelha e chapéu de palha), ZÉ (azul, chapéu de palha), CHICA (rosa, tranças com laço) e TONICO (verde, boné). Na vitrine corre também o LULA (laranja). Todos com olhos que piscam, expressões (feliz, boca aberta, tonto, aflito), braços que balançam e o número nas costas.

**Fluxo:** vitrine (os amigos correndo sozinhos, "como jogar" e recordes) → aperte PULAR (ou ponha a ficha) → a câmera mostra o rosto de cada um e gira para trás da criança no **3, 2, 1** → corrida → chegada → pódio e resultado (tempo, pulos perfeitos, milhos, tropeços).

### Máquina com um botão só?
No menu, **DESVIOS: DESLIGADOS** tira o feno, a lama e o milho: a corrida fica só no ritmo do pulo, e ESQUERDA/DIREITA não fazem nada.

## 2. Botões e encoder USB

O encoder USB aparece para a TV Box como **teclado** ou como **controle (joystick)**: os dois funcionam.

**Sem configurar nada:**
- **PULAR:** qualquer botão do controle, ou Espaço, Enter, seta para cima, W, Z ou X;
- **ESQUERDA / DIREITA:** setas, A / D, o direcional do controle ou o manche para os lados.

**APRENDER BOTÕES** (no menu): a TV pede um botão de cada vez — **PULAR**, um **segundo botão de pular** (opcional, para máquina com dois botões grandes), **ESQUERDA**, **DIREITA**, a **entrada do moedeiro** e o **botão de serviço** (abre o menu). Vale botão do encoder, tecla ou o manche. Um botão não vale para duas funções. Não tem algum deles? Espere 8 s e ele pula (sem ESQUERDA, ele pula a DIREITA também). Depois de aprender, as teclas de fábrica deixam de valer; **BOTÕES DE FÁBRICA** volta para o padrão acima.

## 3. Menu do operador

Abre com a **tecla 9 do controle remoto**, **F1** ou **M** (ou o botão de serviço aprendido). Setas para cima/baixo escolhem, esquerda/direita mudam, OK confirma, 9 ou Esc salva e sai.

| Opção | Valores |
|-------|---------|
| **MODO** | LIVRE (aperta e joga) · FICHA (cada corrida gasta fichas) |
| **FICHAS POR PARTIDA** | quantas fichas cada corrida gasta |
| **FICHAS GUARDADAS** | fichas que já entraram e ainda não foram usadas (ficam salvas mesmo se desligar) |
| **DISTÂNCIA DA CORRIDA** | 40, 60, 80 ou 100 m (cada distância tem os seus recordes) |
| **DIFICULDADE** | FÁCIL · MÉDIO · DIFÍCIL: muda a janela do pulo perfeito, o tropeço, o quanto os amigos erram o ritmo e a quantidade de feno |
| **DESVIOS (FENO, LAMA, MILHO)** | LIGADOS · DESLIGADOS (seção 1) |
| **VOLUME DA MÚSICA / DOS EFEITOS** | 0 a 10 |
| **APRENDER BOTÕES / BOTÕES DE FÁBRICA** | seção 2 |
| **ZERAR RECORDES** | pede OK duas vezes |

**Ficha:** tecla **F** no PC ou a entrada do moedeiro. **Esc** volta para a vitrine (e ela volta sozinha se ninguém apertar nada por um tempo). No PC, **F11** ou **Alt+Enter** alternam tela cheia e janela.

## 4. TV Box (APK) e PC (.exe)

O jogo usa o **Godot 3.6** com **GLES2**, o renderizador mais leve: roda em TV Box com GPU antiga. Para o 3D não pesar:
- os personagens e o cenário são malhas simples feitas no script, com **luz desenhada (toon)** e contorno preto;
- o público é desenhado em lote (**MultiMesh**), a pista é dividida em pedaços de 30 m e o que está fora da câmera não é desenhado; neblina esconde o fim da pista;
- o **antisserrilhado (MSAA) fica desligado**: em várias placas GLES2 ele deixa a tela preta.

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

Corre duas corridas sozinho e confere: a vitrine e os 5 bonecos 3D; na 1ª corrida um robô que pula no ritmo perfeito, troca de faixa, pega milhos, se afoba de propósito (tropeço) e bate num feno e numa lama postos na frente dele — e mesmo assim ganha e faz NOVO RECORDE; na 2ª, sem desvios e sempre atrasado, chega mais devagar e entra em 2º no recorde. Depois confere o pódio, o modo FICHA, a volta para a vitrine, o menu (distância e desvios) e o APRENDER BOTÕES (dois botões de pular, manche, moedeiro). No fim mostra **TODOS OS TESTES PASSARAM**:
```bash
godot --path . --autoteste
```
Com `--capturas=PASTA` ele salva fotos de cada tela; com `--icone=arquivo.png` gera o ícone (512 × 512). As duas opções precisam de janela (no Linux sem tela, use `xvfb-run`).
