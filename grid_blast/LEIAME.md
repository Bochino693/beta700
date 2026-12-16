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
| `godot/` | o jogo (**Godot 3.6**): `main.gd` (telas, entrada, escolha, placar), `jogos.gd` (os 12 jogos, os níveis e as demonstrações), `config.gd` (modos, fichas, cadastros e a página do celular), `menu_operador.gd`, `cadastro.gd` (formulário do evento), `fundo_vivo.gd` (fundo animado), `mesa.gd` (Wi‑Fi/UDP), `arte.gd` (fontes, cores, logos, ícones), `espelho.gd` (a mesa em 3D na TV), `som.gd` (trilha e efeitos), `main.tscn` (a cena principal, 5 linhas), `ferramentas/` (autotestes) |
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

**Fluxo:** vitrine → **entrada** (cada jogador bate no ponto aceso da sua posição: **um toque, um jogador**) → **escolha do jogo** (os jogadores votam na mesa) → **3 níveis** do jogo escolhido → resultado.

### Modos de operação (menu do operador)

| Modo | Como funciona |
|------|---------------|
| **LIVRE** | qualquer um entra, sem ficha |
| **FICHA** | cada jogador gasta **1 ficha** (ajustável) ao bater no seu ponto. A ficha é que libera o ponto: sem ficha, os pontos ficam apagados e a TV pede **INSIRA A FICHA**. Pôs 5 fichas e só 3 jogaram? As **2 que sobram ficam guardadas** para os próximos, mesmo se a TV Box ou a mesa desligarem. As fichas vêm do **moedeiro** ligado na mesa (seção 3) ou do menu |
| **EVENTO** | quem entra preenche **nome, idade, telefone e cidade** na TV (teclado na tela, pelo controle remoto ou teclado USB). O nome aparece no placar e no resultado, a vitrine mostra o **ranking do evento** e os cadastros ficam salvos com os pontos |

**Configuração (menu do operador): tecla 9 do controle remoto** abre e fecha. Também abre com o botão MENU, segurando OK por 2 s na vitrine ou tocando os **4 cantos da mesa** em sequência na vitrine (cima-esquerda → cima-direita → baixo-direita → baixo-esquerda). No PC: **9**, **M** ou **F1**. No alto, 5 cartões mostram a situação: modo, fichas guardadas, leads na TV Box, pendrive e mesa. As opções ficam em seções:

| Seção | Opções |
|-------|--------|
| **OPERAÇÃO** | modo (LIVRE · FICHA · EVENTO), fichas por jogador, fichas guardadas (ajuste manual) |
| **JOGO** | tempo de cada nível, pontos por ticket, chamariz na vitrine |
| **SOM E TELA** | volume da música, volume dos efeitos, mesa na TV (plana ou 3D) |
| **LEADS DO EVENTO** | **descarregar no pendrive**, ver no celular, apagar todos os leads |
| **MANUTENÇÃO** | zerar recordes, salvar e sair |

Controle: cima/baixo escolhe, esquerda/direita muda, OK confirma, 9 ou VOLTAR salva e sai. Apagar leads e zerar recordes pedem OK duas vezes.

**Leads no pendrive:** coloque o pendrive na TV Box e escolha **Descarregar leads no pendrive**. O jogo:
1. procura o pendrive onde as TV Box montam o USB (`/storage/XXXX-XXXX`, `/mnt/media_rw/…`, `/mnt/usb…`);
2. **confere se dá para gravar** (escreve, lê de volta e apaga um arquivo de teste);
3. grava `GRID_BLAST/leads_gridblast.csv` (abre no Excel). Se a planilha já existe no pendrive, **só entram os leads cujo telefone ainda não está lá: nada fica duplicado**;
4. confere a planilha de novo e mostra quantos entraram e quantos já estavam lá.

Se o pendrive não aparecer ou estiver protegido, a mensagem diz isso e nada é gravado. Em algumas TV Box com Android novo, a gravação vai para `Android/data/br.com.lazersport.gridblast/files/GRID_BLAST` dentro do pendrive. **Cadastro sem repetição:** quem se cadastra de novo com o mesmo telefone não vira um lead novo; o lead é atualizado, conta mais uma partida e a TV diz "BEM-VINDO DE VOLTA".

**Leads no celular:** com o celular na mesma rede Wi‑Fi da TV Box, abra o endereço que a configuração mostra (`http://IP-DA-TV-BOX:8080`): aparece a lista e o botão **Baixar planilha (.csv)**.

### Escolha do jogo

A mesa vira **12 painéis** (3 × 4), cada um com uma **demonstração animada** do jogo. A TV mostra uma **grade de 12 cartões na mesma posição dos painéis da mesa** (nome, demonstração, chamada, dificuldade e quem votou) e, ao lado, o cartão **COMO JOGAR** do jogo em destaque: de onde você conhece, a demonstração ao vivo, as 3 regras (BATA na sua cor · EVITE o vermelho · GANHE MAIS) e a dificuldade. Cada jogador **toca no painel** (o voto conta para o dono do quadrante tocado). Em 12 s, ou quando todos votarem, começa o mais votado (empate: sorteio). O operador também escolhe pelo controle (setas + OK). Antes do nível 1 o cartão COMO JOGAR aparece de novo, em tela cheia.

**Regra de ouro das cores:** cada luz acende na **cor do seu jogador**; só o **vermelho** é diferente: ele é sempre o "contra".

### Os 12 jogos (3 níveis cada, sempre mais rápido e mais difícil)

| Jogo | Você conhece | Como joga | Níveis |
|------|--------------|-----------|--------|
| **BATATINHA FRITA 1, 2, 3** | a brincadeira do Round 6 | com a música tocando, pegue as luzes da sua cor; quando ela para (**PAROU!**), tudo fica vermelho: quem tocar perde 150 | música lenta → rápida → boneca brava |
| **PEGA-PEGA DAS CORES** | todos contra todos | a mesa inteira é de todos: pegue a sua cor; se tocar a cor do outro, o ponto vai para ele | aquecimento → com vermelho → luzes fujonas |
| **O CHÃO É LAVA** | a brincadeira do sofá | a lava vermelha sobe e desce pelas bordas; pegue as pedras da sua cor no que sobra | lava morna → quente → vulcão |
| **GENIUS** | o jogo da memória das luzes | repita a sequência na ordem; rápido vale mais; errou, a sequência diminui | 3 luzes → mais longa → relâmpago com pegadinha |
| **REDEMOINHO** | o redemoinho da vitrine | braços vermelhos giram a partir do meio e apagam as luzes | 1 braço → 2 → furacão (troca de sentido) |
| **FUJA DO LASER** | filme de espião | uma faixa de laser varre a área: tire a mão | lento → vai e volta → laser duplo |
| **COBRINHA** | o jogo do celular antigo | cobras vermelhas andam pela área e comem as suas luzes | filhote → sucuri → ninho com 2 cobras |
| **CHUVA DE METEOROS** | a chuva de estrelas da vitrine | estrelas da sua cor caem até a sua borda (pegar perto da borda vale mais); meteoros vermelhos caem junto | garoa → tempestade → chuva de fogo |
| **TOUPEIRA** | o clássico do parque | bata na toupeira antes que se esconda; a que pisca vale 300 | aquecimento → toupeira vermelha → turbo |
| **DANÇA DAS CADEIRAS** | a brincadeira de festa | com a música, ninguém toca; quando para, a sua cadeira acende: **o reflexo conta em milésimos** | festa → música maluca → cadeira falsa |
| **BATATA QUENTE** | passa a batata! | a sua batata pula pela área; bata antes que o pavio acabe, senão ela explode | morna → pelando (2 batatas) → fervendo |
| **SURPRESA** | "deixa com a mesa" | 3 jogos sorteados, um em cada nível | sempre diferente |

**Para prender o jogador:** pontos pela rapidez; chamadas na TV ("P2 NA LIDERANÇA!", "PEGANDO FOGO!", "IMPARÁVEL!", "SENTA!", "PAROU!"); painéis laterais grandes mostrando o que está acontecendo; **RETA FINAL** (últimos 10 s valendo **pontos em dobro**); prêmios no resultado (maior sequência, fugiu do vermelho, mais acertos). **Empates:** os pontos dependem da rapidez e, se mesmo assim empatar, desempata quem acertou mais e depois quem levou menos vermelho.

### Comparativo com a Arcade Haus (fliperama imersivo de São Paulo)

A Arcade Haus é um piso e paredes de LED para grupos **cooperativos** (todos somam uma pontuação só). A lógica dos jogos é livre; aqui ela foi adaptada para uma mesa 12 × 12 **competitiva**, com 1 a 4 jogadores, cada um na sua cor:

| Arcade Haus | GRID BLAST | O que muda |
|-------------|------------|------------|
| Batatinha Frita 1, 2, 3 (piso apaga enquanto a música toca; parou, o que sobra vira armadilha vermelha) | **BATATINHA FRITA 1, 2, 3** | cada um pega as luzes da sua cor; parou: tocar em qualquer coisa tira pontos |
| Pega-Pega (capturar os quadrados da sua cor antes dos adversários) | **PEGA-PEGA DAS CORES** | mesa inteira de todos; quem pega a cor do outro dá o ponto para ele |
| Travessia Extrema ("o chão é lava") | **O CHÃO É LAVA** | a lava sobe e desce em ondas; pedras da sua cor para pegar |
| Genius / Jogo da Memória / Caminho Secreto | **GENIUS** | cada jogador tem a sua sequência; rapidez vale ponto |
| Caça às Cores (achar a cor da rodada a tempo) | **TOUPEIRA** e **DANÇA DAS CADEIRAS** | achar a sua cor a tempo; na dança, o reflexo decide |
| Missão Verde (desviar dos obstáculos vermelhos) | **FUJA DO LASER**, **COBRINHA**, **REDEMOINHO** | o vermelho anda pela área de cada um |
| Corrida pelo Ouro (pegar todos os amarelos antes do tempo) | **CHUVA DE METEOROS** e **BATATA QUENTE** | pegar a sua cor antes que fuja ou exploda |
| níveis Kids → Arcade Hero | **3 níveis por jogo** + **SURPRESA** | cada nível mais rápido; a Surpresa sorteia 3 jogos |

### Áreas dos jogadores

| Jogadores | Área de cada um |
|-----------|-----------------|
| 1 | a **mesa inteira** |
| 2 | a **mesa toda dividida em duas metades**: do mesmo lado (P1 e P2, ou P3 e P4) = metade esquerda e metade direita; em lados opostos = cada um com a metade do seu lado |
| 3 | cada um no seu quadrante 6 × 6; o quarto fica **desativado** (apagado, sem toque e com o selo DESATIVADO na TV) |
| 4 | um quadrante 6 × 6 para cada |

### Sons e vida na TV

- **Sons modernos e macios:** sinos FM, plucks e arpejos com eco; o acerto sobe uma nota da escala a cada acerto seguido (vira melodia); ficha com o "plim plim" clássico; "VAI!" com impacto; subir de nível com arpejo. Trilha **synthwave** (vitrine 100 BPM, partida 120 BPM) com bateria macia.
- **Chamariz:** na vitrine, a cada 45 s (ajustável), toca uma vinheta, a mesa faz um show de luzes e a TV chama **VEM JOGAR!** (no modo ficha: **INSIRA A FICHA!**).
- **Fundo vivo:** brilhos coloridos passeando, feixes de luz, partículas e um piso neon que pulsam na batida da música e ganham a cor de quem está ganhando.

### O que aparece na MESA (quem joga olha para a mesa, não para a TV)

Os textos importantes passam nos próprios ladrilhos, como um **letreiro de LED gigante** usando a mesa inteira (fonte própria de 5 linhas, alfabeto completo, cada letra com 10 ladrilhos de altura):

| Momento | Letreiro na mesa |
|---------|------------------|
| **Vitrine** | sequência em laço: **GRID BLAST** gigante lido por quem está embaixo → espiral → a **chamada do modo** lida por quem está em cima → **3 nomes de jogos** passando para os dois lados ao mesmo tempo → **GRID BLAST** para quem está em cima → chuva de estrelas → chamada para quem está embaixo → aurora. Enquanto as letras passam, as bordas viram **lâmpadas de cinema correndo** |
| **Chamada** | LIVRE: **TOQUE E JOGUE!** · FICHA: **INSIRA A FICHA** (com ficha guardada: TOQUE E JOGUE!) · EVENTO: **JOGUE GRÁTIS!** |
| **Jogo escolhido** | antes do nível 1 (6 s) o **nome do jogo** passa na cor dele, para os dois lados ao mesmo tempo |
| **Nível** | o número do nível e o **3, 2, 1** aparecem grandes na área de cada jogador, virados para ele |
| **Fim** | **P2 VENCEU!** (no evento, o primeiro nome) passa em letras gigantes **virado para o lado de quem ganhou**; empate: EMPATE! para os dois lados; 1 jogador: os pontos |

### O que aparece na TV

| Tela | O que mostra |
|------|--------------|
| **Vitrine** | logo, a **mesa ao vivo** e três cenas que se revezam: apresentação, a grade dos **12 jogos animados** e o **Hall da Fama** (no modo evento, o ranking com nomes e cidades) |
| **Entrada** | os 4 jogadores lado a lado: **BATA NO SEU PONTO**, **INSIRA A FICHA** ou **PRONTO!** (no evento, o nome), e a contagem para começar |
| **Escolha** | a mesa com os 12 painéis animados e os nomes, os votos e o cartão COMO JOGAR do jogo em destaque |
| **Partida** | placar com os 4 jogadores **sempre individuais**, lado a lado (pontos, posição, coroa, acertos, vermelhos e tickets), o tempo do nível e, embaixo, a **mesa plana de frente** (como no jogo original; no menu dá para trocar para 3D) |
| **Fim** | "ANA VENCEU!" (ou P3) com confete, ranking, tickets, **NOVO RECORDE** e o **mapa de calor** |

Atalhos no PC: clique na mesa da TV para tocar nela; **1 a 4** tocam no ponto de entrada de cada jogador; **F** põe uma ficha; **M** abre o menu; **Espaço** toca num quadrado qualquer; **V** mostra uma mesa virtual; **Esc** volta para a vitrine.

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
- Sem a mesa, jogue pelos atalhos de PC (seção 1): clique na mesa da TV para tocar, **1 a 4** para entrar, **F** põe uma ficha, **9** abre a configuração, **V** mostra a mesa virtual.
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

### Modos de operação na mesa
A TV manda para a mesa, 1 vez por segundo, o **modo** (LIVRE, FICHA ou EVENTO) e as fichas guardadas. A mesa usa isso para o moedeiro: **só aceita moedas no modo FICHA com a TV ligada**. Se o seu moedeiro tiver o fio de bloqueio (INHIBIT/SET), ligue-o num pino livre e configure `PINO_BLOQUEIO_MOEDA` (e `BLOQUEIO_EM_NIVEL_ALTO`): nos outros modos, ou sem TV, ele recusa a moeda e ninguém perde dinheiro. O comando `i` do Monitor Serial mostra o modo, as fichas e se o moedeiro está liberado.

Quando muda quem está com a mão em cima, a mesa avisa a TV **na hora** (até 20 vezes por segundo): é isso que faz a "mão no caminho" do laser, da lava, do redemoinho e da cobra funcionar sem atraso.

### Moedeiro (modo FICHA)
- Fio **COIN** do moedeiro no **GPIO33**; **GND** do moedeiro no GND comum; o moedeiro tem a sua fonte de **12 V · 1 A**.
- Moedeiros tipo **CH‑926** têm saída coletor aberto e ligam direto (o ESP32 usa o pull-up interno). Se o COIN do seu tiver 12 V, ligue por um optoacoplador **PC817**.
- No firmware: `PINO_FICHA 33` (−1 = sem moedeiro) e `PULSOS_POR_FICHA` (quantos pulsos o moedeiro dá por ficha).
- O ESP32 conta as fichas e manda o total no batimento; a TV guarda as fichas mesmo se ela ou a mesa reiniciarem. Para testar sem moedeiro, digite `f` no Monitor Serial.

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

A maioria dos ajustes fica no **menu do operador** (seção 1) e é salva na própria TV Box. No código:

| Onde | O quê |
|------|-------|
| `config.gd` | valores padrão do menu (modo, fichas por jogador, tempo de cada nível, volumes, pontos por ticket, chamariz, mesa plana/3D) e a porta da página dos cadastros (`PORTA_HTTP`, 8080) |
| `jogos.gd` → `JOGOS` | o catálogo: nome, cor, descrição e os 3 níveis de cada jogo |
| `jogos.gd` → `PONTOS_ENTRADA` | onde ficam os 4 pontos de entrada na mesa |
| `main.gd` → `ESPERA_ENTRADA`, `TEMPO_ESCOLHA` | segundos para os outros entrarem (10) e para votar no jogo (12) |
| `main.gd` → `GIRO_ESPELHO` | como a mesa **3D** aparece na TV (`1` = torre do lado da coluna 0). A mesa plana usa sempre P1/P2 em cima |
| `mesa.gd` → `brilho` | brilho geral da mesa (0 a 1) |
| `mesa.gd` → `IP_PADRAO` / linha de comando `--esp=IP` | endereço da mesa |
| `arte_fonte/gerar_sons.py` | todos os sons (trilhas, efeitos, chamariz) e o volume de cada efeito (`VOLUME_FX`) |
| `godot/arte/logo_empresa.png` | logo oficial da empresa no canto da TV (PNG com fundo transparente). Sem o arquivo, aparece o letreiro LAZER & SPORT |

Configurações, fichas guardadas e os 5 melhores pontos ficam em `user://grid_blast.cfg`; os cadastros do evento, em `user://cadastros_evento.csv`.

---

## 5. Testes que já rodam

```bash
# robôs entram, votam e jogam os 12 jogos (1 a 4 jogadores) + áreas, mecânicas, modo ficha, cadastro do evento e protocolo UDP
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
