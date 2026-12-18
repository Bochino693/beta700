# TOCA DO DINO — o martelinho dos dinossaurinhos (Godot 3.6)

Jogo de martelar para **1 criança por vez**, na TV, com **botões arcade**. Os dinossaurinhos saem das tocas e a criança bate no botão da toca certa antes que eles se escondam. Roda na **TV Box Android** (APK) e no **PC com Windows** (`.exe`).

| Arquivo | O que é |
|---------|---------|
| `godot/main.gd` | o jogo inteiro: telas, dinos, placar, menu e sons (gerados no próprio script, sem imagens nem áudios) |
| `godot/main.tscn` | a cena (um `Node2D` com o `main.gd`) |
| `godot/fontes/` | fontes **Unbounded** e **Sora** (licença livre OFL) |
| `godot/ferramentas/teste_auto.gd` | autoteste: joga sozinho e confere tudo (seção 5) |
| `godot/ferramentas/gerar_icone.gd` | gera o ícone com a arte do jogo |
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
- **teclado:** Q W E / A S D / Z X C, o teclado numérico (7 8 9 / 4 5 6 / 1 2 3) e, com 5 ou 6 tocas, também 1 a 6.

**APRENDER BOTÕES** (no menu): a TV pede um botão de cada vez — cada **toca** (na ordem em que acendem na tela), depois a **entrada do moedeiro** (ficha) e o **botão de serviço** (abre o menu). Um botão não vale para duas tocas. A máquina não tem moedeiro ou botão de serviço? Espere 8 s e ele pula. Depois de aprender, as teclas de fábrica deixam de valer; **BOTÕES DE FÁBRICA** volta para o padrão acima.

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
| **VOLUME DA MÚSICA / DOS EFEITOS** | 0 a 10 |
| **APRENDER BOTÕES / BOTÕES DE FÁBRICA** | seção 2 |
| **ZERAR RECORDES** | pede OK duas vezes |

**Ficha:** tecla **F** no PC ou a entrada do moedeiro. **Esc** volta para a vitrine. No PC, **F11** ou **Alt+Enter** alternam tela cheia e janela.

## 4. TV Box (APK) e PC (.exe)

O jogo usa o **Godot 3.6** com **GLES2**, o renderizador mais leve: roda até em TV Box com GPU antiga (Mali-400/450).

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
