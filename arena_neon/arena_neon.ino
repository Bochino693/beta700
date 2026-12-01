/*
  ============================================================================
   ARENA NEON - mesa arcade de ladrilhos de LED para ate 4 jogadores
  ============================================================================
   Placa .......: Arduino Mega 2560
   LEDs ........: WS2812B (1 ou mais LEDs embaixo de cada ladrilho)
   Botoes ......: 1 microswitch por ladrilho, ligados em matriz
                  LINHAS x COLUNAS, com 1 diodo 1N4148 por botao
   Placar ......: 1 ou 2 LCDs 20x4 I2C (detectados sozinhos; com 2, o mesmo
                  placar aparece virado para cada lado da mesa)
   Som .........: buzzer passivo ou alto-falante no pino 11 (Timer1, nao
                  engasga enquanto os LEDs atualizam)
   Bibliotecas .: FastLED (Daniel Garcia)
                  LiquidCrystal I2C (Frank de Brabander)
                  Wire e EEPROM (ja vem com a IDE)

   JOGOS (escolhidos tocando numa das 4 faixas da mesa):
     1 CACA-CORES - luzes da sua cor aparecem pela mesa: bata nelas antes que
                    apaguem. Rapidez e combo multiplicam os pontos.
     2 DOMINIO    - cabo de guerra de territorio: VERMELHO (esquerda, P1+P3)
                    contra VERDE (direita, P2+P4). Cada alvo acertado empurra
                    a fronteira daquela linha. Sem adversario, joga a CPU.
     3 METEOROS   - luzes caem na sua area em direcao a sua borda. Bata antes
                    que cheguem no chao. Roxo e bomba: nao toque!
     4 MEMORIA    - a sua area mostra uma sequencia; repita na mesma ordem.
                    Acertou, a proxima fica maior.

   Mapa da mesa (vista de cima, LINHA 0 = lado de P1 e P2):

          lado B ->   [ P3 (azul)     | P4 (amarelo) ]   linha LINHAS-1
                      [               |              ]
                      [---------------+--------------]
                      [               |              ]
          lado A ->   [ P1 (vermelho) | P2 (verde)   ]   linha 0
                      coluna 0                 coluna COLUNAS-1

   Comandos no Monitor Serial (115200, "Nova linha"):
     t      -> liga/desliga o MODO TESTE (acende o ladrilho apertado)
     r      -> zera os recordes
     C L    -> simula um toque na coluna C, linha L (ex.: "3 2")
  ============================================================================
*/

#include <FastLED.h>
#include <Wire.h>
#include <LiquidCrystal_I2C.h>
#include <EEPROM.h>
#include <stdarg.h>

// ============================== CONFIGURACAO =================================

// ---- Grade --------------------------------------------------------------
#define COLUNAS 12  // ladrilhos no lado comprido (multiplo de 4)
#define LINHAS 8    // ladrilhos no lado curto (par, minimo 6)

// ---- LEDs WS2812B -------------------------------------------------------
#define PINO_LEDS 6
#define LEDS_POR_LADRILHO 3     // LEDs sob cada ladrilho (fita 30 LED/m x 10 cm = 3)
#define LEDS_SERPENTINA 1       // 1 = a fita vai e volta (zigue-zague) por linha
#define BRILHO_GERAL 170        // 0..255
#define FONTE_5V_MA 8000        // corrente maxima que a FastLED pode usar (mA)

// ---- Matriz de botoes ---------------------------------------------------
// Cada linha da matriz e uma linha de ladrilhos; cada coluna, uma coluna.
// Diodo: anodo no lado da COLUNA, catodo (faixa) no lado da LINHA.
const uint8_t PINOS_LINHA[LINHAS] = { 22, 24, 26, 28, 30, 32, 34, 36 };
const uint8_t PINOS_COLUNA[COLUNAS] = { 23, 25, 27, 29, 31, 33, 35, 37, 39, 41, 43, 45 };
#define DEBOUNCE_MS 30

// ---- Som ----------------------------------------------------------------
#define PINO_SOM 11   // no Mega o pino 11 e o OC1A (som por hardware)
#define SOM_LIGADO 1

// ---- LCD ----------------------------------------------------------------
#define LCD_I2C_HZ 100000UL  // pode testar 400000UL se o seu modulo aguentar

// ---- Tempos -------------------------------------------------------------
const uint32_t DURACAO_MODO[4] = { 60000UL, 75000UL, 60000UL, 90000UL };
#define TEMPO_LOBBY_MS 10000UL   // ninguem entrou: volta para a vitrine
#define TEMPO_ENTRAR_MS 4000UL   // a partida comeca 4 s apos o ultimo jogador entrar
#define TEMPO_MENU_MS 20000UL
#define TEMPO_FIM_MS 12000UL

// ---- CPU do DOMINIO (quando um time nao tem ninguem) -----------------------
#define CPU_INTERVALO_INICIO 900  // ms entre jogadas da CPU no comeco
#define CPU_INTERVALO_FIM 450     // ... e no final (menor = CPU mais forte)

#define MODO_TESTE_AO_LIGAR 0

// ============================== DERIVADOS ====================================

#define NUM_LADRILHOS (COLUNAS * LINHAS)
#define NUM_LEDS (NUM_LADRILHOS * LEDS_POR_LADRILHO)
#define MEIO_C (COLUNAS / 2)
#define MEIO_L (LINHAS / 2)
#define NENHUM 0xFF

#if NUM_LADRILHOS > 250
#error "No maximo 250 ladrilhos"
#endif
#if (COLUNAS % 4) != 0
#error "COLUNAS precisa ser multiplo de 4"
#endif
#if (LINHAS % 2) != 0 || LINHAS < 6
#error "LINHAS precisa ser par e no minimo 6"
#endif

// Cada LED leva ~30 us para receber a cor e, durante o show(), o Arduino nao
// le os botoes. O quadro sempre deixa ~10 ms livres para a varredura.
#define INTERVALO_QUADRO_MS ((uint16_t)(NUM_LEDS * 3UL / 100UL) + 10)

#define MAX_METEOROS 16
#define MAX_ONDAS 10
#define MAX_SEQ 12
#define MAX_NOTAS 10

// Cores extras da paleta (0..3 sao as cores dos jogadores)
#define C_BRANCO 4
#define C_ERRO 5
#define C_ROXO 6
#define C_OURO 7

// ================================ TIPOS ======================================

enum Estado : uint8_t { E_ATRACAO, E_MENU, E_LOBBY, E_CONTAGEM, E_JOGO, E_FIM, E_TESTE };
enum : uint8_t { M_CORES = 0, M_DOMINIO = 1, M_METEOROS = 2, M_MEMORIA = 3 };
enum : uint8_t { A_NADA = 0, A_NORMAL, A_OURO, A_BOMBA, A_RAIO };

struct Alvo {
  uint8_t tipo;
  uint8_t dono;      // jogador (ou time, no DOMINIO)
  uint32_t nasceu;
  uint16_t vida;
};

struct Meteoro {
  uint8_t ativo;
  uint8_t dono;
  uint8_t tipo;
  uint8_t col;
  int8_t lin;
  int8_t linAnterior;
  int8_t dir;       // -1 cai para a linha 0, +1 cai para a ultima linha
  int8_t linChao;   // borda do jogador
  uint16_t passoMs;
  uint32_t ultimoPasso;
};

struct Onda {
  uint8_t ativa;
  uint8_t x, y;
  uint8_t cor;
  uint32_t t0;
};

struct Nota {
  uint16_t freq;
  uint16_t dur;
};

struct Salvo {
  uint16_t magica;
  uint32_t recorde[4];
};

typedef bool (*Filtro)(uint8_t t, uint8_t arg);

// ============================== GLOBAIS ======================================

CRGB leds[NUM_LEDS];
CRGB tela[NUM_LADRILHOS];  // uma cor por ladrilho; vira LEDs em mostrar()

LiquidCrystal_I2C *lcds[2] = { NULL, NULL };  // ate 2 placares (um por lado)
uint8_t nLcds = 0;
char lcdNovo[4][20];
char lcdAtual[4][20];

const CRGB COR_JOG[4] = { CRGB(255, 0, 0), CRGB(0, 255, 0), CRGB(0, 90, 255), CRGB(255, 170, 0) };
const char *const NOME_COR[4] = { "VERM", "VERDE", "AZUL", "AMAR" };
const char *const NOME_MODO[4] = { "CACA-CORES", "DOMINIO", "METEOROS", "MEMORIA" };
const char *const DICA_MODO[4] = { "Bata na SUA cor!", "Empurre a fronteira!", "Pegue antes do chao!",
                                   "Repita a sequencia!" };
const CRGB COR_MODO[4] = { CRGB(255, 0, 160), CRGB(255, 80, 0), CRGB(0, 170, 255), CRGB(130, 0, 255) };

// Fonte 3x5 (bit 2 = coluna da esquerda), usada no menu e na contagem
const uint8_t FONTE[10][5] = {
  { 7, 5, 5, 5, 7 }, { 2, 6, 2, 2, 7 }, { 7, 1, 7, 4, 7 }, { 7, 1, 7, 1, 7 }, { 5, 5, 7, 1, 1 },
  { 7, 4, 7, 1, 7 }, { 7, 4, 7, 5, 7 }, { 7, 1, 1, 1, 1 }, { 7, 5, 7, 5, 7 }, { 7, 5, 7, 1, 7 }
};

const Nota SOM_INICIO[] = { { 523, 90 }, { 659, 90 }, { 784, 90 }, { 1047, 260 } };
const Nota SOM_VITORIA[] = { { 523, 120 }, { 659, 120 }, { 784, 120 }, { 1047, 200 }, { 0, 60 }, { 784, 120 }, { 1047, 400 } };
const Nota SOM_FIM[] = { { 659, 180 }, { 523, 180 }, { 415, 180 }, { 330, 450 } };
const Nota SOM_RECORDE[] = { { 784, 90 }, { 988, 90 }, { 1175, 90 }, { 1568, 90 }, { 0, 50 }, { 1175, 90 }, { 1568, 90 }, { 2093, 450 } };
const Nota SOM_OURO[] = { { 1319, 50 }, { 1760, 50 }, { 2637, 110 } };
const Nota SOM_BOMBA[] = { { 220, 90 }, { 140, 260 } };
const Nota SOM_ERRO[] = { { 330, 90 }, { 220, 200 } };
const Nota SOM_ENTROU[] = { { 988, 60 }, { 1319, 110 } };
const Nota SOM_SUA_VEZ[] = { { 1047, 70 }, { 1568, 120 } };
#define TOCAR(x) tocar(x, sizeof(x) / sizeof(x[0]))

// Estado geral
uint32_t agora = 0;
uint32_t estadoDesde = 0;
uint32_t ultimaEntrada = 0;
uint32_t ultimoQuadro = 0;
uint32_t ultimoLcd = 0;
Estado estado = E_ATRACAO;
uint8_t modo = M_CORES;

// Jogadores
bool ativo[4];
uint8_t donoZona[4];  // quadrante -> jogador dono
int32_t pontos[4];
uint8_t combo[4];
uint32_t proxSpawn[4];

// Partida
uint32_t inicioJogo = 0;
uint32_t duracaoJogo = 60000UL;
uint8_t contagemUltima = NENHUM;
uint8_t ultimoSegBip = NENHUM;

Alvo alvo[NUM_LADRILHOS];
Meteoro met[MAX_METEOROS];

// DOMINIO
uint8_t fronteira[LINHAS];  // colunas do time VERMELHO em cada linha
bool timeHumano[2];
uint32_t proxCpu = 0;

// MEMORIA
uint8_t memSeq[4][MAX_SEQ];
uint8_t memTam[4];
uint8_t memPos[4];
uint8_t memSit[4];  // 0 jogando, 1 acertou, 2 errou
uint8_t memFase = 0;  // 0 mostrando, 1 resposta, 2 resultado
uint8_t memRodada = 0;
uint8_t memPassoTocado = NENHUM;
uint16_t memPassoMs = 600;
uint32_t memFaseDesde = 0;
uint32_t memPrazo = 0;

// Fim de jogo
uint8_t ranking[4];
uint8_t nRanking = 0;
uint8_t corVencedor = C_BRANCO;
uint8_t timeVencedor = 2;
bool novoRecorde = false;
uint32_t ultimoFogo = 0;

// Efeitos
uint8_t brilhoFlash[NUM_LADRILHOS];
uint8_t corFlash[NUM_LADRILHOS];
Onda ondas[MAX_ONDAS];

// Entrada
uint8_t teclaCont[NUM_LADRILHOS];
uint16_t teclaMudou[NUM_LADRILHOS];
uint8_t teclaEstado[(NUM_LADRILHOS + 7) / 8];
uint8_t filaToque[16];
uint8_t filaIni = 0, filaFim = 0;
char serialBuf[16];
uint8_t serialLen = 0;
uint8_t testeUltimo = NENHUM;

// Som
Nota somFila[MAX_NOTAS];
uint8_t somN = 0, somI = 0;
bool somTocando = false;
uint32_t somProx = 0;

// Recordes
Salvo salvo;

// ============================== PROTOTIPOS ===================================

uint8_t colDe(uint8_t t);
uint8_t linDe(uint8_t t);
uint8_t idx(uint8_t c, uint8_t l);
uint8_t quadranteDe(uint8_t t);
uint8_t donoDe(uint8_t t);
uint8_t numAtivos();
int32_t lerpI(int32_t a, int32_t b, uint8_t p);
uint8_t progresso();
uint16_t segRestantes(uint32_t desde, uint32_t dur);
CRGB corPaleta(uint8_t i);
CRGB escala(CRGB c, uint8_t v);
uint8_t multiplicador(uint8_t p);
void somarPontos(uint8_t p, int16_t v);
void subirCombo(uint8_t p);
uint8_t sortearLadrilho(Filtro ok, uint8_t arg);
void calcularZonas();
uint16_t primeiroLed(uint8_t t);
void mostrar();
bool teclaPressionada(uint8_t t);
void empurraToque(uint8_t t);
void varrerMatriz();
void lerSerial();
void executarComando(char *s);
void somLigar(uint16_t f);
void somDesligar();
void tocar(const Nota *n, uint8_t qtd);
void bip(uint16_t f, uint16_t d);
void somTick();
void somAcerto(uint8_t p);
void piscar(uint8_t t, uint8_t cor, uint8_t intens);
void soltarOnda(uint8_t t, uint8_t cor);
void desenharOndas();
void limparEfeitos();
void limparJogo();
void desenharDigito(uint8_t d, int8_t x0, int8_t y0, bool girado, CRGB cor);
void criarAlvo(uint8_t t, uint8_t tipo, uint8_t dono, uint16_t vida);
void desenharAlvos();
void desenharZonas(uint8_t v);
bool livreNaZona(uint8_t t, uint8_t p);
bool livreNaFrente(uint8_t t, uint8_t time);
bool alvoDoTime(uint8_t t, uint8_t time);
bool daZona(uint8_t t, uint8_t p);
void coresIniciar();
void coresAtualizar();
void coresToque(uint8_t t);
void coresDesenhar();
uint8_t timeDe(uint8_t t);
uint8_t contarTerritorio(uint8_t time);
void domIniciar();
void empurrar(uint8_t time, uint8_t l);
void domAcertar(uint8_t t);
void domAtualizar();
void domToque(uint8_t t);
void domDesenhar(bool comAlvos);
bool colunaLivreMeteoro(uint8_t p, uint8_t c);
void metGerar(uint8_t p, uint8_t pr);
void metIniciar();
void metAtualizar();
void metToque(uint8_t t);
void metDesenhar();
uint8_t memTamMax();
void memNovaRodada();
void memIniciar();
void memAtualizar();
void memToque(uint8_t t);
void memDesenhar();
void prepararJogo();
void iniciarJogo();
void atualizarJogo();
void toqueJogo(uint8_t t);
void terminarJogo();
void mudarEstado(Estado e);
void processarToques();
void atualizarEstado();
void desenharAtracao();
void desenharMenu();
void desenharLobby();
void desenharContagem();
void desenharFim();
void desenharTeste();
void desenharQuadro(uint16_t dt);
void lcdLinha(uint8_t l, const char *fmt, ...);
void fmtPontos(uint8_t p, char *s);
void nomeTime(uint8_t time, char *s);
void montarLcdJogo();
void montarLcdFim();
void montarLcd();
void lcdEnviar(uint8_t orcamento);
void iniciarLcd();
void carregarRecordes();
void salvarRecordes();

// ============================== UTILITARIOS ==================================

uint8_t colDe(uint8_t t) { return t % COLUNAS; }
uint8_t linDe(uint8_t t) { return t / COLUNAS; }
uint8_t idx(uint8_t c, uint8_t l) { return l * COLUNAS + c; }

uint8_t quadranteDe(uint8_t t) {
  return (linDe(t) >= MEIO_L ? 2 : 0) + (colDe(t) >= MEIO_C ? 1 : 0);
}

uint8_t donoDe(uint8_t t) { return donoZona[quadranteDe(t)]; }

uint8_t numAtivos() {
  uint8_t n = 0;
  for (uint8_t p = 0; p < 4; p++) n += ativo[p];
  return n;
}

int32_t lerpI(int32_t a, int32_t b, uint8_t p) { return a + (b - a) * (int32_t)p / 255; }

// 0 no inicio da partida, 255 no final (controla a dificuldade)
uint8_t progresso() {
  uint32_t e = agora - inicioJogo;
  if (e >= duracaoJogo) return 255;
  return (uint8_t)(e * 255UL / duracaoJogo);
}

uint16_t segRestantes(uint32_t desde, uint32_t dur) {
  uint32_t e = agora - desde;
  if (e >= dur) return 0;
  return (uint16_t)((dur - e + 999UL) / 1000UL);
}

CRGB corPaleta(uint8_t i) {
  if (i < 4) return COR_JOG[i];
  switch (i) {
    case C_BRANCO: return CRGB(255, 255, 255);
    case C_ERRO: return CRGB(255, 25, 0);
    case C_ROXO: return CRGB(170, 0, 255);
    default: return CRGB(255, 200, 60);
  }
}

CRGB escala(CRGB c, uint8_t v) {
  c.nscale8_video(v);
  return c;
}

uint8_t multiplicador(uint8_t p) {
  uint8_t m = 1 + combo[p] / 5;
  return m > 4 ? 4 : m;
}

void somarPontos(uint8_t p, int16_t v) {
  int32_t n = pontos[p] + v;
  if (n < 0) n = 0;
  if (n > 99999L) n = 99999L;
  pontos[p] = n;
}

void subirCombo(uint8_t p) {
  if (combo[p] < 200) combo[p]++;
}

// Sorteia um ladrilho que passe no filtro (NENHUM se nao houver)
uint8_t sortearLadrilho(Filtro ok, uint8_t arg) {
  uint8_t n = 0;
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++)
    if (ok(t, arg)) n++;
  if (n == 0) return NENHUM;
  uint8_t k = random(n);
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    if (!ok(t, arg)) continue;
    if (k == 0) return t;
    k--;
  }
  return NENHUM;
}

// Cada quadrante e de um jogador. Quadrante vazio passa para o vizinho do
// mesmo lado da mesa; se nao houver, para o da frente; por ultimo, a diagonal.
void calcularZonas() {
  for (uint8_t q = 0; q < 4; q++) {
    donoZona[q] = NENHUM;
    const uint8_t ordem[4] = { q, (uint8_t)(q ^ 1), (uint8_t)(q ^ 2), (uint8_t)(q ^ 3) };
    for (uint8_t k = 0; k < 4; k++) {
      if (ativo[ordem[k]]) {
        donoZona[q] = ordem[k];
        break;
      }
    }
  }
}

// ============================ LEDS ===========================================

uint16_t primeiroLed(uint8_t t) {
  uint8_t c = colDe(t), l = linDe(t);
#if LEDS_SERPENTINA
  if (l & 1) c = COLUNAS - 1 - c;
#endif
  return ((uint16_t)l * COLUNAS + c) * LEDS_POR_LADRILHO;
}

void mostrar() {
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    uint16_t base = primeiroLed(t);
    for (uint8_t k = 0; k < LEDS_POR_LADRILHO; k++) leds[base + k] = tela[t];
  }
  FastLED.show();
}

// ============================ ENTRADAS =======================================

bool teclaPressionada(uint8_t t) { return teclaEstado[t >> 3] & (1 << (t & 7)); }

void empurraToque(uint8_t t) {
  uint8_t prox = (filaFim + 1) & 15;
  if (prox == filaIni) return;  // fila cheia: descarta
  filaToque[filaFim] = t;
  filaFim = prox;
}

void varrerMatriz() {
  uint16_t ms = (uint16_t)millis();
  for (uint8_t l = 0; l < LINHAS; l++) {
    pinMode(PINOS_LINHA[l], OUTPUT);
    digitalWrite(PINOS_LINHA[l], LOW);
    delayMicroseconds(8);
    for (uint8_t c = 0; c < COLUNAS; c++) {
      uint8_t t = idx(c, l);
      bool cru = digitalRead(PINOS_COLUNA[c]) == LOW;
      uint8_t &k = teclaCont[t];
      if (cru) {
        if (k < 3) k++;
      } else if (k > 0) {
        k--;
      }
      bool apertada = teclaPressionada(t);
      uint16_t dt = ms - teclaMudou[t];
      if (!apertada && k >= 2 && dt >= DEBOUNCE_MS) {
        teclaEstado[t >> 3] |= (1 << (t & 7));
        teclaMudou[t] = ms;
        empurraToque(t);
      } else if (apertada && k == 0 && dt >= DEBOUNCE_MS) {
        teclaEstado[t >> 3] &= ~(1 << (t & 7));
        teclaMudou[t] = ms;
      }
    }
    pinMode(PINOS_LINHA[l], INPUT);  // linha volta a ficar "solta"
  }
}

void lerSerial() {
  while (Serial.available()) {
    char ch = Serial.read();
    if (ch == '\n' || ch == '\r') {
      serialBuf[serialLen] = 0;
      executarComando(serialBuf);
      serialLen = 0;
    } else if (serialLen < sizeof(serialBuf) - 1) {
      serialBuf[serialLen++] = ch;
    }
  }
}

void executarComando(char *s) {
  while (*s == ' ') s++;
  if (*s == 0) return;
  if (*s == 't' || *s == 'T') {
    mudarEstado(estado == E_TESTE ? E_ATRACAO : E_TESTE);
    Serial.println(estado == E_TESTE ? F("Modo teste LIGADO") : F("Modo teste DESLIGADO"));
    return;
  }
  if (*s == 'r' || *s == 'R') {
    for (uint8_t m = 0; m < 4; m++) salvo.recorde[m] = 0;
    salvarRecordes();
    Serial.println(F("Recordes zerados"));
    return;
  }
  if (*s >= '0' && *s <= '9') {
    int c = atoi(s);
    while (*s >= '0' && *s <= '9') s++;
    while (*s == ' ' || *s == ',') s++;
    if (*s < '0' || *s > '9') return;
    int l = atoi(s);
    if (c < COLUNAS && l < LINHAS) empurraToque(idx(c, l));
  }
}

// ================================ SOM ========================================
// No Mega o som e gerado pelo Timer1 direto no pino 11 (sem interrupcao), por
// isso nao "picota" quando a FastLED desliga as interrupcoes para os LEDs.

void somLigar(uint16_t f) {
#if SOM_LIGADO
  if (f == 0) {
    somDesligar();
    return;
  }
#if defined(__AVR_ATmega2560__) && PINO_SOM == 11
  uint32_t ocr = (F_CPU / 16UL) / f - 1;  // prescaler 8, alterna o pino
  if (ocr > 65535UL) ocr = 65535UL;
  TCCR1A = _BV(COM1A0);
  TCCR1B = _BV(WGM12) | _BV(CS11);
  OCR1A = (uint16_t)ocr;
  TCNT1 = 0;
#else
  tone(PINO_SOM, f);
#endif
#endif
}

void somDesligar() {
#if defined(__AVR_ATmega2560__) && PINO_SOM == 11
  TCCR1A = 0;
  TCCR1B = 0;
  digitalWrite(PINO_SOM, LOW);
#else
  noTone(PINO_SOM);
#endif
}

void tocar(const Nota *n, uint8_t qtd) {
#if SOM_LIGADO
  if (qtd > MAX_NOTAS) qtd = MAX_NOTAS;
  for (uint8_t i = 0; i < qtd; i++) somFila[i] = n[i];
  somN = qtd;
  somI = 0;
  somTocando = true;
  somProx = agora;
  somTick();
#endif
}

void bip(uint16_t f, uint16_t d) {
  Nota n = { f, d };
  tocar(&n, 1);
}

void somTick() {
  if (!somTocando) return;
  if ((int32_t)(agora - somProx) < 0) return;
  if (somI >= somN) {
    somDesligar();
    somTocando = false;
    return;
  }
  Nota n = somFila[somI++];
  somLigar(n.freq);
  somProx = agora + n.dur;
}

void somAcerto(uint8_t p) {
  uint16_t f = 880 + (uint16_t)combo[p] * 35;
  if (f > 2400) f = 2400;
  bip(f, 35);
}

// ============================== EFEITOS ======================================

void piscar(uint8_t t, uint8_t cor, uint8_t intens) {
  if (t >= NUM_LADRILHOS) return;
  if (intens >= brilhoFlash[t]) {
    brilhoFlash[t] = intens;
    corFlash[t] = cor;
  }
}

void soltarOnda(uint8_t t, uint8_t cor) {
  uint8_t escolhida = 0;
  bool achou = false;
  for (uint8_t i = 0; i < MAX_ONDAS; i++) {
    if (!ondas[i].ativa) {
      escolhida = i;
      achou = true;
      break;
    }
  }
  if (!achou) {  // substitui a mais velha
    uint32_t idade = 0;
    for (uint8_t i = 0; i < MAX_ONDAS; i++) {
      if (agora - ondas[i].t0 >= idade) {
        idade = agora - ondas[i].t0;
        escolhida = i;
      }
    }
  }
  Onda &o = ondas[escolhida];
  o.ativa = 1;
  o.x = colDe(t);
  o.y = linDe(t);
  o.cor = cor;
  o.t0 = agora;
}

void desenharOndas() {
  for (uint8_t i = 0; i < MAX_ONDAS; i++) {
    Onda &o = ondas[i];
    if (!o.ativa) continue;
    uint32_t e = agora - o.t0;
    if (e >= 650) {
      o.ativa = 0;
      continue;
    }
    int16_t r = e / 20;  // raio em 1/4 de ladrilho
    int16_t rin = r - 3, rout = r + 3;
    int16_t in2 = rin > 0 ? rin * rin : 0;
    int16_t out2 = rout * rout;
    CRGB c = escala(corPaleta(o.cor), 150 - (uint8_t)(e * 150UL / 650UL));
    uint8_t t = 0;
    for (uint8_t l = 0; l < LINHAS; l++) {
      for (uint8_t col = 0; col < COLUNAS; col++, t++) {
        int16_t dx = (int16_t)col - o.x, dy = (int16_t)l - o.y;
        int16_t d2 = 16 * (dx * dx + dy * dy);
        if (d2 >= in2 && d2 <= out2) tela[t] += c;
      }
    }
  }
}

void limparEfeitos() {
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) brilhoFlash[t] = 0;
  for (uint8_t i = 0; i < MAX_ONDAS; i++) ondas[i].ativa = 0;
}

void limparJogo() {
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) alvo[t].tipo = A_NADA;
  for (uint8_t i = 0; i < MAX_METEOROS; i++) met[i].ativo = 0;
}

void desenharDigito(uint8_t d, int8_t x0, int8_t y0, bool girado, CRGB cor) {
  for (uint8_t gy = 0; gy < 5; gy++) {
    for (uint8_t gx = 0; gx < 3; gx++) {
      if (!(FONTE[d][gy] & (4 >> gx))) continue;
      int8_t x = girado ? x0 + 2 - gx : x0 + gx;
      int8_t y = girado ? y0 + gy : y0 + 4 - gy;
      if (x >= 0 && x < COLUNAS && y >= 0 && y < LINHAS) tela[idx(x, y)] = cor;
    }
  }
}

// ======================= ALVOS (CACA-CORES e DOMINIO) ========================

void criarAlvo(uint8_t t, uint8_t tipo, uint8_t dono, uint16_t vida) {
  alvo[t].tipo = tipo;
  alvo[t].dono = dono;
  alvo[t].nasceu = agora;
  alvo[t].vida = vida;
}

void desenharAlvos() {
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    Alvo &a = alvo[t];
    if (a.tipo == A_NADA) continue;
    CRGB c = COR_JOG[a.dono];
    uint32_t idade = agora - a.nasceu;
    if (a.tipo == A_OURO || a.tipo == A_RAIO) {
      tela[t] = ((agora / 70) & 1) ? CRGB(255, 255, 255) : c;
    } else if (idade * 10UL > (uint32_t)a.vida * 7UL) {
      tela[t] = ((agora / 80) & 1) ? c : escala(c, 40);  // ultimos 30%: pisca
    } else {
      uint8_t v = 190 + scale8(sin8((uint8_t)(agora / 2) + t * 37), 65);
      if (idade < 120) v = scale8(v, 80 + idade);  // "acende" suave
      tela[t] = escala(c, v);
    }
  }
}

void desenharZonas(uint8_t v) {
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    uint8_t p = donoDe(t);
    if (p != NENHUM) tela[t] = escala(COR_JOG[p], v);
  }
}

bool livreNaZona(uint8_t t, uint8_t p) {
  if (alvo[t].tipo != A_NADA || brilhoFlash[t] > 40 || teclaPressionada(t)) return false;
  return p == NENHUM || donoDe(t) == p;
}

// Alvos do DOMINIO nascem no proprio territorio, ate 4 casas da fronteira.
// Linha toda conquistada nao gera alvo para o dono; o time que perdeu a linha
// inteira ganha um alvo de reconquista na sua borda da mesa.
bool livreNaFrente(uint8_t t, uint8_t time) {
  if (alvo[t].tipo != A_NADA || brilhoFlash[t] > 40 || teclaPressionada(t)) return false;
  uint8_t c = colDe(t), f = fronteira[linDe(t)];
  if (time == 0) {
    if (f >= COLUNAS) return false;
    if (f == 0) return c == 0;
    return c < f && f - 1 - c < 4;
  }
  if (f == 0) return false;
  if (f >= COLUNAS) return c == COLUNAS - 1;
  return c >= f && c - f < 4;
}

bool alvoDoTime(uint8_t t, uint8_t time) { return alvo[t].tipo != A_NADA && alvo[t].dono == time; }

bool daZona(uint8_t t, uint8_t p) { return donoDe(t) == p; }

// ============================ 1. CACA-CORES ==================================

void coresIniciar() {
  for (uint8_t p = 0; p < 4; p++) proxSpawn[p] = agora + 300 + random(400);
}

void coresAtualizar() {
  uint8_t pr = progresso();
  uint8_t maxAlvos = 1 + (uint16_t)pr * 3 / 255;  // 1 -> 4 por jogador
  uint16_t vida = lerpI(2600, 1100, pr);
  uint8_t qtd[4] = { 0, 0, 0, 0 };

  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    Alvo &a = alvo[t];
    if (a.tipo == A_NADA) continue;
    if (agora - a.nasceu >= a.vida) {  // perdeu o alvo: quebra o combo
      combo[a.dono] = 0;
      piscar(t, a.dono, 70);
      a.tipo = A_NADA;
      continue;
    }
    qtd[a.dono]++;
  }

  for (uint8_t p = 0; p < 4; p++) {
    if (!ativo[p] || qtd[p] >= maxAlvos || (int32_t)(agora - proxSpawn[p]) < 0) continue;
    // 60% na propria area, 40% em qualquer lugar da mesa
    uint8_t t = (random(100) < 60) ? sortearLadrilho(livreNaZona, p) : sortearLadrilho(livreNaZona, NENHUM);
    if (t != NENHUM) {
      bool ouro = random(100) < 7;
      criarAlvo(t, ouro ? A_OURO : A_NORMAL, p, ouro ? vida * 7 / 10 : vida);
    }
    proxSpawn[p] = agora + lerpI(450, 120, pr) + random(250);
  }
}

void coresToque(uint8_t t) {
  Alvo &a = alvo[t];
  if (a.tipo == A_NADA) {
    piscar(t, C_BRANCO, 50);
    return;
  }
  uint8_t p = a.dono;
  uint32_t idade = agora - a.nasceu;
  uint8_t rapidez = idade >= a.vida ? 0 : (uint8_t)((a.vida - idade) * 10UL / a.vida);
  subirCombo(p);
  int16_t v = (a.tipo == A_OURO) ? 50 : 10 + rapidez;
  somarPontos(p, v * multiplicador(p));
  if (a.tipo == A_OURO) {
    TOCAR(SOM_OURO);
    soltarOnda(t, C_OURO);
  } else {
    somAcerto(p);
  }
  piscar(t, C_BRANCO, 255);
  a.tipo = A_NADA;
}

void coresDesenhar() {
  desenharZonas(16);
  desenharAlvos();
}

// ============================== 2. DOMINIO ===================================
// Time 0 = VERMELHO (esquerda: P1 e P3)   Time 1 = VERDE (direita: P2 e P4)

uint8_t timeDe(uint8_t t) { return colDe(t) < fronteira[linDe(t)] ? 0 : 1; }

uint8_t contarTerritorio(uint8_t time) {
  uint8_t n = 0;
  for (uint8_t l = 0; l < LINHAS; l++) n += (time == 0) ? fronteira[l] : COLUNAS - fronteira[l];
  return n;
}

void domIniciar() {
  for (uint8_t l = 0; l < LINHAS; l++) fronteira[l] = MEIO_C;
  timeHumano[0] = ativo[0] || ativo[2];
  timeHumano[1] = ativo[1] || ativo[3];
  proxSpawn[0] = proxSpawn[1] = agora + 300;
  proxCpu = agora + 1800;
}

void empurrar(uint8_t time, uint8_t l) {
  uint8_t novo;
  if (time == 0) {
    if (fronteira[l] >= COLUNAS) return;
    novo = idx(fronteira[l], l);
    fronteira[l]++;
  } else {
    if (fronteira[l] == 0) return;
    fronteira[l]--;
    novo = idx(fronteira[l], l);
  }
  alvo[novo].tipo = A_NADA;  // alvo inimigo engolido
  piscar(novo, time, 255);
}

void domAcertar(uint8_t t) {
  uint8_t time = alvo[t].dono, tipo = alvo[t].tipo;
  alvo[t].tipo = A_NADA;
  int8_t l = linDe(t);
  piscar(t, C_BRANCO, 255);
  if (tipo == A_RAIO) {  // raio empurra 3 linhas de uma vez
    for (int8_t d = -1; d <= 1; d++) {
      int8_t ll = l + d;
      if (ll >= 0 && ll < LINHAS) empurrar(time, ll);
    }
    soltarOnda(t, time);
    TOCAR(SOM_OURO);
  } else {
    empurrar(time, l);
    bip(time == 0 ? 700 : 950, 40);
  }
}

void domAtualizar() {
  uint8_t pr = progresso();
  uint8_t maxAlvos = 2 + (pr >= 128);
  uint8_t qtd[2] = { 0, 0 };

  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    if (alvo[t].tipo == A_NADA) continue;
    if (agora - alvo[t].nasceu >= alvo[t].vida) {
      alvo[t].tipo = A_NADA;
      continue;
    }
    qtd[alvo[t].dono]++;
  }

  for (uint8_t time = 0; time < 2; time++) {
    // quem esta perdendo feio (menos de 1/3 da mesa) ganha um alvo extra
    uint8_t extra = (contarTerritorio(time) * 3 < NUM_LADRILHOS) ? 1 : 0;
    if (qtd[time] >= maxAlvos + extra || (int32_t)(agora - proxSpawn[time]) < 0) continue;
    uint8_t t = sortearLadrilho(livreNaFrente, time);
    if (t != NENHUM) criarAlvo(t, random(100) < 10 ? A_RAIO : A_NORMAL, time, 3500);
    proxSpawn[time] = agora + 150 + random(350);
  }

  // CPU joga pelo time sem ninguem
  if ((!timeHumano[0] || !timeHumano[1]) && (int32_t)(agora - proxCpu) >= 0) {
    uint8_t cpu = timeHumano[0] ? 1 : 0;
    if (random(100) < 90) {
      uint8_t t = sortearLadrilho(alvoDoTime, cpu);
      if (t != NENHUM) domAcertar(t);
    }
    proxCpu = agora + lerpI(CPU_INTERVALO_INICIO, CPU_INTERVALO_FIM, pr) + random(250);
  }

  uint8_t t0 = contarTerritorio(0);
  for (uint8_t p = 0; p < 4; p++)
    if (ativo[p]) pontos[p] = (p & 1) ? NUM_LADRILHOS - t0 : t0;
  if (t0 == 0 || t0 == NUM_LADRILHOS) terminarJogo();  // dominio total!
}

void domToque(uint8_t t) {
  if (alvo[t].tipo != A_NADA) domAcertar(t);
  else piscar(t, C_BRANCO, 40);
}

void domDesenhar(bool comAlvos) {
  uint8_t t = 0;
  for (uint8_t l = 0; l < LINHAS; l++) {
    uint8_t f = fronteira[l];
    for (uint8_t c = 0; c < COLUNAS; c++, t++) {
      uint8_t time = c < f ? 0 : 1;
      bool borda = (time == 0) ? (c + 1 == f) : (c == f);
      tela[t] = escala(COR_JOG[time], borda ? 110 : 38);
    }
  }
  if (comAlvos) desenharAlvos();
}

// ============================== 3. METEOROS ==================================

bool colunaLivreMeteoro(uint8_t p, uint8_t c) {
  for (uint8_t i = 0; i < MAX_METEOROS; i++)
    if (met[i].ativo && met[i].col == c && met[i].dono == p) return false;
  for (uint8_t l = 0; l < LINHAS; l++)
    if (donoDe(idx(c, l)) == p) return true;
  return false;
}

void metGerar(uint8_t p, uint8_t pr) {
  int8_t slot = -1;
  for (uint8_t i = 0; i < MAX_METEOROS; i++) {
    if (!met[i].ativo) {
      slot = i;
      break;
    }
  }
  if (slot < 0) return;

  uint8_t n = 0;
  for (uint8_t c = 0; c < COLUNAS; c++) n += colunaLivreMeteoro(p, c);
  if (n == 0) return;
  uint8_t k = random(n), col = 0;
  for (uint8_t c = 0; c < COLUNAS; c++) {
    if (!colunaLivreMeteoro(p, c)) continue;
    if (k == 0) {
      col = c;
      break;
    }
    k--;
  }

  int8_t lmin = -1, lmax = -1;
  for (uint8_t l = 0; l < LINHAS; l++) {
    if (donoDe(idx(col, l)) == p) {
      if (lmin < 0) lmin = l;
      lmax = l;
    }
  }

  Meteoro &m = met[slot];
  bool casaEmBaixo = p < 2;  // P1/P2 ficam na linha 0
  m.ativo = 1;
  m.dono = p;
  m.col = col;
  m.dir = casaEmBaixo ? -1 : 1;
  m.lin = casaEmBaixo ? lmax : lmin;
  m.linChao = casaEmBaixo ? lmin : lmax;
  m.linAnterior = -1;
  uint8_t r = random(100);
  m.tipo = (r < 8) ? A_OURO : ((pr > 60 && r < 22) ? A_BOMBA : A_NORMAL);
  m.passoMs = lerpI(650, 260, pr);
  if (m.tipo == A_OURO) m.passoMs = m.passoMs * 6 / 10;
  m.ultimoPasso = agora;
}

void metIniciar() {
  for (uint8_t p = 0; p < 4; p++) proxSpawn[p] = agora + 300 + random(600);
}

void metAtualizar() {
  uint8_t pr = progresso();
  uint8_t maxPorJog = 1 + (pr >= 85) + (pr >= 170);
  uint8_t qtd[4] = { 0, 0, 0, 0 };

  for (uint8_t i = 0; i < MAX_METEOROS; i++) {
    Meteoro &m = met[i];
    if (!m.ativo) continue;
    if (agora - m.ultimoPasso >= m.passoMs) {
      if (m.lin == m.linChao) {  // chegou no chao
        uint8_t t = idx(m.col, m.lin);
        m.ativo = 0;
        if (m.tipo == A_BOMBA) {
          piscar(t, C_ROXO, 120);
        } else {
          somarPontos(m.dono, -10);
          combo[m.dono] = 0;
          piscar(t, C_ERRO, 255);
          bip(150, 120);
        }
        continue;
      }
      m.linAnterior = m.lin;
      m.lin += m.dir;
      m.ultimoPasso = agora;
    }
    qtd[m.dono]++;
  }

  for (uint8_t p = 0; p < 4; p++) {
    if (!ativo[p] || qtd[p] >= maxPorJog || (int32_t)(agora - proxSpawn[p]) < 0) continue;
    metGerar(p, pr);
    proxSpawn[p] = agora + lerpI(700, 250, pr) + random(lerpI(700, 300, pr));
  }
}

void metToque(uint8_t t) {
  uint8_t c = colDe(t);
  int8_t l = linDe(t);
  for (uint8_t i = 0; i < MAX_METEOROS; i++) {
    Meteoro &m = met[i];
    if (!m.ativo || m.col != c) continue;
    bool naCabeca = m.lin == l;
    bool naCauda = m.linAnterior == l && agora - m.ultimoPasso < 180;  // tolerancia
    if (!naCabeca && !naCauda) continue;

    uint8_t p = m.dono;
    m.ativo = 0;
    if (m.tipo == A_BOMBA) {
      somarPontos(p, -25);
      combo[p] = 0;
      TOCAR(SOM_BOMBA);
      piscar(t, C_ROXO, 255);
      soltarOnda(t, C_ROXO);
      return;
    }
    uint8_t dist = (m.dir < 0) ? m.lin - m.linChao : m.linChao - m.lin;  // longe do chao vale mais
    subirCombo(p);
    int16_t v = (m.tipo == A_OURO ? 40 : 10) + dist * 5;
    somarPontos(p, v * multiplicador(p));
    if (m.tipo == A_OURO) {
      TOCAR(SOM_OURO);
      soltarOnda(t, C_OURO);
    } else {
      somAcerto(p);
    }
    piscar(t, C_BRANCO, 255);
    return;
  }
  piscar(t, C_BRANCO, 40);
}

void metDesenhar() {
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    uint8_t p = donoDe(t);
    if (p == NENHUM) continue;
    uint8_t l = linDe(t);
    bool chao = (p < 2) ? (l == 0) : (l == LINHAS - 1);
    tela[t] = escala(COR_JOG[p], chao ? 45 : 14);
  }
  for (uint8_t i = 0; i < MAX_METEOROS; i++) {
    Meteoro &m = met[i];
    if (!m.ativo) continue;
    CRGB c;
    if (m.tipo == A_OURO) c = ((agora / 60) & 1) ? CRGB(255, 255, 255) : corPaleta(C_OURO);
    else if (m.tipo == A_BOMBA) c = escala(corPaleta(C_ROXO), 140 + scale8(sin8((uint8_t)(agora / 3)), 115));
    else c = COR_JOG[m.dono];
    tela[idx(m.col, m.lin)] = c;
    if (m.linAnterior >= 0) tela[idx(m.col, m.linAnterior)] += escala(c, 50);  // rastro
  }
}

// ============================== 4. MEMORIA ===================================

uint8_t memTamMax() {
  uint8_t m = 0;
  for (uint8_t p = 0; p < 4; p++)
    if (ativo[p] && memTam[p] > m) m = memTam[p];
  return m;
}

void memNovaRodada() {
  if (memRodada < 255) memRodada++;
  int16_t passo = 620 - (int16_t)memRodada * 25;
  memPassoMs = passo < 320 ? 320 : passo;
  for (uint8_t p = 0; p < 4; p++) {
    if (!ativo[p]) continue;
    uint8_t ant = NENHUM;
    for (uint8_t i = 0; i < memTam[p]; i++) {
      uint8_t t;
      do {
        t = sortearLadrilho(daZona, p);
      } while (t == ant);
      memSeq[p][i] = t;
      ant = t;
    }
    memPos[p] = 0;
    memSit[p] = 0;
  }
  memFase = 0;
  memFaseDesde = agora;
  memPassoTocado = NENHUM;
}

void memIniciar() {
  memRodada = 0;
  for (uint8_t p = 0; p < 4; p++) memTam[p] = 3;
  memNovaRodada();
}

void memAtualizar() {
  uint32_t e = agora - memFaseDesde;
  if (memFase == 0) {  // mostrando
    uint8_t maxT = memTamMax();
    if (e >= 600) {
      uint8_t i = (e - 600) / memPassoMs;
      if (i < maxT && i != memPassoTocado) {
        memPassoTocado = i;
        bip(523 + i * 60, 70);
      }
    }
    if (e >= 600UL + (uint32_t)maxT * memPassoMs) {
      memFase = 1;
      memFaseDesde = agora;
      memPrazo = agora + maxT * 1300UL + 2500UL;
      TOCAR(SOM_SUA_VEZ);
    }
  } else if (memFase == 1) {  // jogadores repetindo
    bool todos = true;
    for (uint8_t p = 0; p < 4; p++)
      if (ativo[p] && memSit[p] == 0) todos = false;
    if (!todos && (int32_t)(agora - memPrazo) >= 0) {
      for (uint8_t p = 0; p < 4; p++) {
        if (ativo[p] && memSit[p] == 0) {
          memSit[p] = 2;
          if (memTam[p] > 3) memTam[p]--;
        }
      }
      TOCAR(SOM_ERRO);
      todos = true;
    }
    if (todos) {
      memFase = 2;
      memFaseDesde = agora;
    }
  } else if (e >= 1400) {  // resultado
    memNovaRodada();
  }
}

void memToque(uint8_t t) {
  uint8_t p = donoDe(t);
  if (memFase != 1 || p == NENHUM || memSit[p] != 0) {
    piscar(t, C_BRANCO, 40);
    return;
  }
  if (t == memSeq[p][memPos[p]]) {
    memPos[p]++;
    piscar(t, C_BRANCO, 255);
    bip(523 + memPos[p] * 60, 60);
    if (memPos[p] >= memTam[p]) {
      memSit[p] = 1;
      somarPontos(p, 10 * memTam[p]);
      if (memTam[p] < MAX_SEQ) memTam[p]++;
      TOCAR(SOM_OURO);
    }
  } else {
    memSit[p] = 2;
    if (memTam[p] > 3) memTam[p]--;
    piscar(t, C_ERRO, 255);
    TOCAR(SOM_ERRO);
  }
}

void memDesenhar() {
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    uint8_t p = donoDe(t);
    if (p == NENHUM) continue;
    CRGB c = COR_JOG[p];
    uint8_t v = 18;
    if (memFase >= 1) {
      if (memSit[p] == 1) {
        v = 80;
      } else if (memSit[p] == 2) {
        c = corPaleta(C_ERRO);
        v = 45;
      } else {
        v = 22 + scale8(sin8((uint8_t)(agora / 4)), 30);
      }
    }
    tela[t] = escala(c, v);
  }
  if (memFase == 0) {
    uint32_t e = agora - memFaseDesde;
    if (e >= 600) {
      uint8_t i = (e - 600) / memPassoMs;
      uint16_t dentro = (e - 600) % memPassoMs;
      if (dentro < memPassoMs * 3 / 4) {
        for (uint8_t p = 0; p < 4; p++) {
          if (!ativo[p] || i >= memTam[p]) continue;
          CRGB c = COR_JOG[p];
          c += CRGB(70, 70, 70);
          tela[memSeq[p][i]] = c;
        }
      }
    }
  }
}

// ============================ CONTROLE DO JOGO ===============================

void prepararJogo() {  // na contagem regressiva
  calcularZonas();
  limparJogo();
  limparEfeitos();
  for (uint8_t p = 0; p < 4; p++) {
    pontos[p] = 0;
    combo[p] = 0;
  }
  for (uint8_t l = 0; l < LINHAS; l++) fronteira[l] = MEIO_C;
}

void iniciarJogo() {  // quando a contagem termina
  inicioJogo = agora;
  duracaoJogo = DURACAO_MODO[modo];
  ultimoSegBip = NENHUM;
  switch (modo) {
    case M_CORES: coresIniciar(); break;
    case M_DOMINIO: domIniciar(); break;
    case M_METEOROS: metIniciar(); break;
    default: memIniciar(); break;
  }
}

void atualizarJogo() {
  switch (modo) {
    case M_CORES: coresAtualizar(); break;
    case M_DOMINIO: domAtualizar(); break;
    case M_METEOROS: metAtualizar(); break;
    default: memAtualizar(); break;
  }
  if (estado != E_JOGO) return;
  uint32_t e = agora - inicioJogo;
  if (e >= duracaoJogo) {
    terminarJogo();
    return;
  }
  uint8_t s = (duracaoJogo - e) / 1000UL;
  if (s < 10 && s != ultimoSegBip) {  // tique nos ultimos 10 segundos
    ultimoSegBip = s;
    if (!somTocando) bip(1400, 30);
  }
}

void toqueJogo(uint8_t t) {
  switch (modo) {
    case M_CORES: coresToque(t); break;
    case M_DOMINIO: domToque(t); break;
    case M_METEOROS: metToque(t); break;
    default: memToque(t); break;
  }
}

void terminarJogo() {
  nRanking = 0;
  for (uint8_t p = 0; p < 4; p++)
    if (ativo[p]) ranking[nRanking++] = p;
  for (uint8_t i = 1; i < nRanking; i++) {  // ordena por pontos
    uint8_t x = ranking[i];
    int8_t j = i - 1;
    while (j >= 0 && pontos[ranking[j]] < pontos[x]) {
      ranking[j + 1] = ranking[j];
      j--;
    }
    ranking[j + 1] = x;
  }

  uint32_t melhor = 0;
  if (modo == M_DOMINIO) {
    uint8_t t0 = contarTerritorio(0);
    timeVencedor = (t0 * 2 > NUM_LADRILHOS) ? 0 : ((t0 * 2 < NUM_LADRILHOS) ? 1 : 2);
    corVencedor = timeVencedor < 2 ? timeVencedor : C_BRANCO;
    if (timeVencedor < 2 && timeHumano[timeVencedor]) melhor = (timeVencedor == 0) ? t0 : NUM_LADRILHOS - t0;
  } else {
    corVencedor = nRanking ? ranking[0] : C_BRANCO;
    melhor = nRanking ? pontos[ranking[0]] : 0;
  }

  novoRecorde = melhor > salvo.recorde[modo];
  if (novoRecorde) {
    salvo.recorde[modo] = melhor;
    salvarRecordes();
    TOCAR(SOM_RECORDE);
  } else if (modo == M_DOMINIO && timeVencedor < 2 && !timeHumano[timeVencedor]) {
    TOCAR(SOM_FIM);  // a CPU ganhou
  } else {
    TOCAR(SOM_VITORIA);
  }
  limparEfeitos();
  mudarEstado(E_FIM);
}

void mudarEstado(Estado e) {
  estado = e;
  estadoDesde = agora;
  switch (e) {
    case E_ATRACAO:
      for (uint8_t p = 0; p < 4; p++) ativo[p] = false;
      limparJogo();
      limparEfeitos();
      break;
    case E_MENU:
      limparEfeitos();
      break;
    case E_CONTAGEM:
      prepararJogo();
      contagemUltima = NENHUM;
      break;
    case E_JOGO:
      iniciarJogo();
      TOCAR(SOM_INICIO);
      break;
    case E_FIM:
      ultimoFogo = 0;
      break;
    case E_TESTE:
      limparEfeitos();
      testeUltimo = NENHUM;
      break;
    default:
      break;
  }
}

void processarToques() {
  while (filaIni != filaFim) {
    uint8_t t = filaToque[filaIni];
    filaIni = (filaIni + 1) & 15;

    if (estado == E_TESTE) {
      testeUltimo = t;
      piscar(t, C_BRANCO, 255);
      bip(1000, 30);
      Serial.print(F("Toque: coluna "));
      Serial.print(colDe(t));
      Serial.print(F("  linha "));
      Serial.print(linDe(t));
      Serial.print(F("  (ladrilho "));
      Serial.print(t);
      Serial.print(F(", area de P"));
      Serial.print(quadranteDe(t) + 1);
      Serial.println(F(")"));
      continue;
    }
    // ignora toques que chegam logo depois de trocar de tela
    if (estado != E_JOGO && agora - estadoDesde < 300) continue;

    switch (estado) {
      case E_ATRACAO:
        TOCAR(SOM_ENTROU);
        mudarEstado(E_MENU);
        break;
      case E_MENU:
        // escolher o jogo NAO inscreve ninguem: cada um toca a propria area
        // depois (quem esta do lado direito pode escolher a faixa 1, etc.)
        modo = colDe(t) / (COLUNAS / 4);
        for (uint8_t p = 0; p < 4; p++) ativo[p] = false;
        TOCAR(SOM_ENTROU);
        mudarEstado(E_LOBBY);
        soltarOnda(t, C_BRANCO);
        break;
      case E_LOBBY: {
        uint8_t q = quadranteDe(t);
        if (!ativo[q]) {
          ativo[q] = true;
          ultimaEntrada = agora;
          TOCAR(SOM_ENTROU);
          soltarOnda(t, q);
        }
        if (numAtivos() == 4) mudarEstado(E_CONTAGEM);
      } break;
      case E_JOGO:
        toqueJogo(t);
        break;
      case E_FIM:
        if (agora - estadoDesde > 2500) {
          TOCAR(SOM_ENTROU);
          for (uint8_t p = 0; p < 4; p++) ativo[p] = false;
          mudarEstado(E_MENU);
        }
        break;
      default:
        break;
    }
  }
}

void atualizarEstado() {
  switch (estado) {
    case E_MENU:
      if (agora - estadoDesde >= TEMPO_MENU_MS) mudarEstado(E_ATRACAO);
      break;
    case E_LOBBY:
      if (numAtivos() == 0) {
        if (agora - estadoDesde >= TEMPO_LOBBY_MS) mudarEstado(E_ATRACAO);
      } else if (agora - ultimaEntrada >= TEMPO_ENTRAR_MS) {
        mudarEstado(E_CONTAGEM);
      }
      break;
    case E_CONTAGEM: {
      uint32_t e = agora - estadoDesde;
      if (e >= 3000) {
        mudarEstado(E_JOGO);
        break;
      }
      uint8_t s = e / 1000;
      if (s != contagemUltima) {
        contagemUltima = s;
        bip(880, 120);
      }
    } break;
    case E_JOGO:
      atualizarJogo();
      break;
    case E_FIM:
      if (agora - estadoDesde >= TEMPO_FIM_MS) mudarEstado(E_ATRACAO);
      break;
    default:
      break;
  }
}

// ============================== DESENHO ======================================

void desenharAtracao() {
  uint8_t a = agora / 12, b = agora / 17, h0 = agora / 50, w = agora / 7;
  uint8_t t = 0;
  for (uint8_t l = 0; l < LINHAS; l++) {
    for (uint8_t c = 0; c < COLUNAS; c++, t++) {
      uint8_t h = sin8(c * 21 + a) / 2 + sin8(l * 29 + b) / 2 + h0;
      uint8_t v = 70 + scale8(sin8(c * 40 + l * 40 + w), 110);
      tela[t] = CHSV(h, 230, v);
    }
  }
  if (random(8) == 0) piscar(random(NUM_LADRILHOS), C_BRANCO, 160);
}

void desenharMenu() {
  const uint8_t w = COLUNAS / 4;
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    uint8_t f = colDe(t) / w;
    tela[t] = escala(COR_MODO[f], 28 + scale8(sin8((uint8_t)(agora / 5) + f * 64), 40));
  }
  for (uint8_t f = 0; f < 4; f++) desenharDigito(f + 1, f * w + (w - 3) / 2, (LINHAS - 5) / 2, false, COR_MODO[f]);
}

void desenharLobby() {
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    uint8_t q = quadranteDe(t);
    if (ativo[q]) tela[t] = escala(COR_JOG[q], 90 + scale8(sin8((uint8_t)(agora / 4)), 50));
    else tela[t] = ((agora / 350) & 1) ? escala(COR_JOG[q], 30) : CRGB(0, 0, 0);
  }
}

void desenharContagem() {
  if (modo == M_DOMINIO) domDesenhar(false);
  else desenharZonas(25);
  uint32_t e = agora - estadoDesde;
  uint8_t n = (e >= 3000) ? 1 : 3 - e / 1000;
  CRGB branco(255, 255, 255);
  int8_t y0 = (LINHAS - 5) / 2;
  desenharDigito(n, MEIO_C - 4, y0, false, branco);  // lido do lado A
  desenharDigito(n, MEIO_C + 1, y0, true, branco);   // lido do lado B
}

void desenharFim() {
  if (modo == M_DOMINIO) {
    domDesenhar(false);
  } else {
    CRGB c = escala(corPaleta(corVencedor), 30 + scale8(sin8((uint8_t)(agora / 4)), 60));
    fill_solid(tela, NUM_LADRILHOS, c);
  }
  if (agora - ultimoFogo > 260) {  // fogos de artificio
    ultimoFogo = agora;
    soltarOnda(random(NUM_LADRILHOS), random(3) ? corVencedor : C_BRANCO);
  }
}

void desenharTeste() {
  // cantos com as cores dos jogadores para conferir a orientacao da mesa
  tela[idx(0, 0)] = escala(COR_JOG[0], 60);
  tela[idx(COLUNAS - 1, 0)] = escala(COR_JOG[1], 60);
  tela[idx(0, LINHAS - 1)] = escala(COR_JOG[2], 60);
  tela[idx(COLUNAS - 1, LINHAS - 1)] = escala(COR_JOG[3], 60);
  // ladrilho guia percorre a ordem dos indices (confere a fiacao dos LEDs)
  tela[(agora / 400) % NUM_LADRILHOS] = CRGB(0, 0, 90);
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++)
    if (teclaPressionada(t)) tela[t] = CRGB(255, 255, 255);
}

void desenharQuadro(uint16_t dt) {
  fill_solid(tela, NUM_LADRILHOS, CRGB(0, 0, 0));
  switch (estado) {
    case E_ATRACAO: desenharAtracao(); break;
    case E_MENU: desenharMenu(); break;
    case E_LOBBY: desenharLobby(); break;
    case E_CONTAGEM: desenharContagem(); break;
    case E_JOGO:
      switch (modo) {
        case M_CORES: coresDesenhar(); break;
        case M_DOMINIO: domDesenhar(true); break;
        case M_METEOROS: metDesenhar(); break;
        default: memDesenhar(); break;
      }
      break;
    case E_FIM: desenharFim(); break;
    case E_TESTE: desenharTeste(); break;
  }

  uint16_t dec16 = dt * 5 / 4;  // o brilho dos flashes some em ~200 ms
  uint8_t dec = dec16 > 255 ? 255 : dec16;
  for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
    if (!brilhoFlash[t]) continue;
    tela[t] += escala(corPaleta(corFlash[t]), brilhoFlash[t]);
    brilhoFlash[t] = qsub8(brilhoFlash[t], dec);
  }
  desenharOndas();
  mostrar();
}

// =============================== PLACAR (LCD) ================================

void lcdLinha(uint8_t l, const char *fmt, ...) {
  char buf[32];
  va_list ap;
  va_start(ap, fmt);
  vsnprintf_P(buf, sizeof(buf), fmt, ap);
  va_end(ap);
  uint8_t i = 0;
  for (; i < 20 && buf[i]; i++) lcdNovo[l][i] = buf[i];
  for (; i < 20; i++) lcdNovo[l][i] = ' ';
}

void fmtPontos(uint8_t p, char *s) {
  if (ativo[p]) snprintf_P(s, 12, PSTR("%05ld"), (long)pontos[p]);
  else strcpy_P(s, PSTR("-----"));
}

void nomeTime(uint8_t time, char *s) {
  if (!timeHumano[time]) {
    strcpy_P(s, PSTR("CPU"));
    return;
  }
  uint8_t n = 0;
  for (uint8_t p = time; p < 4; p += 2) {
    if (!ativo[p]) continue;
    if (n) s[n++] = ' ';
    s[n++] = 'P';
    s[n++] = '1' + p;
  }
  s[n] = 0;
}

void montarLcdJogo() {
  uint16_t s = segRestantes(inicioJogo, duracaoJogo);
  lcdLinha(0, PSTR("%-12s  %u:%02u"), NOME_MODO[modo], (unsigned)(s / 60), (unsigned)(s % 60));

  if (modo == M_DOMINIO) {
    char a[10], b[10];
    nomeTime(0, a);
    nomeTime(1, b);
    uint8_t t0 = contarTerritorio(0);
    lcdLinha(1, PSTR("VERMELHO: %s"), a);
    lcdLinha(2, PSTR("VERDE   : %s"), b);
    lcdLinha(3, PSTR("VERM %2u  x  %2u VERDE"), (unsigned)t0, (unsigned)(NUM_LADRILHOS - t0));
    return;
  }

  char a[12], b[12];
  fmtPontos(0, a);
  fmtPontos(1, b);
  lcdLinha(1, PSTR("P1 %s   P2 %s"), a, b);
  fmtPontos(2, a);
  fmtPontos(3, b);
  lcdLinha(2, PSTR("P3 %s   P4 %s"), a, b);

  if (s <= 10) {
    lcdLinha(3, PSTR("  ULTIMOS %u SEG!"), (unsigned)s);
  } else if (modo == M_MEMORIA) {
    if (memFase == 0) lcdLinha(3, PSTR("R%u  OLHE A SEQUENCIA"), (unsigned)memRodada);
    else if (memFase == 1) lcdLinha(3, PSTR("R%u  SUA VEZ: REPITA"), (unsigned)memRodada);
    else lcdLinha(3, PSTR("R%u  PROXIMA RODADA.."), (unsigned)memRodada);
  } else {
    uint8_t melhor = 0;
    for (uint8_t p = 1; p < 4; p++)
      if (combo[p] > combo[melhor]) melhor = p;
    if (combo[melhor] >= 5)
      lcdLinha(3, PSTR("P%u COMBO x%u  (%u)"), (unsigned)(melhor + 1), (unsigned)multiplicador(melhor),
               (unsigned)combo[melhor]);
    else lcdLinha(3, PSTR("%s"), DICA_MODO[modo]);
  }
}

void montarLcdFim() {
  if (novoRecorde && ((agora / 700) & 1)) lcdLinha(0, PSTR("** NOVO RECORDE! **"));
  else lcdLinha(0, PSTR("*** FIM DE JOGO ***"));

  if (modo == M_DOMINIO) {
    uint8_t t0 = contarTerritorio(0);
    if (timeVencedor == 2) {
      lcdLinha(1, PSTR("      EMPATE!"));
    } else {
      char n[10];
      nomeTime(timeVencedor, n);
      lcdLinha(1, PSTR("VENCEU %s (%s)"), timeVencedor ? "VERDE" : "VERM", n);
    }
    lcdLinha(2, PSTR("VERM %2u  x  %2u VERDE"), (unsigned)t0, (unsigned)(NUM_LADRILHOS - t0));
    lcdLinha(3, PSTR("Toque: nova partida"));
    return;
  }

  for (uint8_t i = 0; i < 3; i++) {
    if (i < nRanking) {
      uint8_t p = ranking[i];
      lcdLinha(1 + i, PSTR("%uo P%u %-5s %05ld"), (unsigned)(i + 1), (unsigned)(p + 1), NOME_COR[p], (long)pontos[p]);
    } else if (i == nRanking) {
      lcdLinha(1 + i, PSTR("Recorde:    %05lu"), (unsigned long)salvo.recorde[modo]);
    } else {
      lcdLinha(1 + i, PSTR("Toque: nova partida"));
    }
  }
}

void montarLcd() {
  switch (estado) {
    case E_ATRACAO: {
      uint8_t m = (agora / 3000) % 4;
      lcdLinha(0, PSTR("     ARENA NEON"));
      lcdLinha(1, PSTR("  Toque na mesa e"));
      lcdLinha(2, PSTR("  escolha o jogo!"));
      lcdLinha(3, PSTR("REC %-10s %05lu"), NOME_MODO[m], (unsigned long)salvo.recorde[m]);
    } break;
    case E_MENU:
      lcdLinha(0, PSTR("== ESCOLHA O JOGO =="));
      lcdLinha(1, PSTR("1 CORES   2 DOMINIO"));
      lcdLinha(2, PSTR("3 METEORO 4 MEMORIA"));
      lcdLinha(3, PSTR("Toque numa faixa %2u"), (unsigned)segRestantes(estadoDesde, TEMPO_MENU_MS));
      break;
    case E_LOBBY:
      lcdLinha(0, PSTR("== %s =="), NOME_MODO[modo]);
      if (numAtivos() == 0) lcdLinha(1, PSTR("Toque na sua area!"));
      else lcdLinha(1, PSTR("Comeca em %us..."), (unsigned)segRestantes(ultimaEntrada, TEMPO_ENTRAR_MS));
      lcdLinha(2, PSTR("P1:%s       P2:%s"), ativo[0] ? "OK" : "--", ativo[1] ? "OK" : "--");
      lcdLinha(3, PSTR("P3:%s       P4:%s"), ativo[2] ? "OK" : "--", ativo[3] ? "OK" : "--");
      break;
    case E_CONTAGEM:
      lcdLinha(0, PSTR("== %s =="), NOME_MODO[modo]);
      lcdLinha(1, PSTR(""));
      lcdLinha(2, PSTR("    PREPARAR...  %u"), (unsigned)segRestantes(estadoDesde, 3000));
      lcdLinha(3, PSTR("%s"), DICA_MODO[modo]);
      break;
    case E_JOGO:
      montarLcdJogo();
      break;
    case E_FIM:
      montarLcdFim();
      break;
    case E_TESTE: {
      uint8_t n = 0;
      for (uint8_t t = 0; t < NUM_LADRILHOS; t++) n += teclaPressionada(t);
      lcdLinha(0, PSTR("MODO TESTE  ('t')"));
      if (testeUltimo == NENHUM) lcdLinha(1, PSTR("Aperte um ladrilho"));
      else lcdLinha(1, PSTR("Ultimo: C%u L%u #%u"), (unsigned)colDe(testeUltimo), (unsigned)linDe(testeUltimo),
                    (unsigned)testeUltimo);
      lcdLinha(2, PSTR("Apertados agora: %u"), (unsigned)n);
      lcdLinha(3, PSTR("LED guia: #%u"), (unsigned)((agora / 400) % NUM_LADRILHOS));
    } break;
  }
}

// Envia ao LCD so o que mudou, poucos caracteres por vez (o I2C e lento e o
// jogo nao pode parar de ler os botoes).
void lcdEnviar(uint8_t orcamento) {
  if (nLcds == 0) return;
  for (uint8_t l = 0; l < 4; l++) {
    int8_t cursor = -1;
    for (uint8_t c = 0; c < 20; c++) {
      if (lcdNovo[l][c] == lcdAtual[l][c]) continue;
      if (orcamento == 0) return;
      for (uint8_t i = 0; i < nLcds; i++) {  // os placares ficam sempre iguais
        if (cursor != (int8_t)c) lcds[i]->setCursor(c, l);
        lcds[i]->write((uint8_t)lcdNovo[l][c]);
      }
      lcdAtual[l][c] = lcdNovo[l][c];
      cursor = c + 1;
      orcamento--;
    }
  }
}

void iniciarLcd() {
  memset(lcdNovo, ' ', sizeof(lcdNovo));
  memset(lcdAtual, ' ', sizeof(lcdAtual));
  Wire.begin();
  Wire.setWireTimeout(5000, true);  // se o cabo do LCD soltar, o jogo nao trava
  // Procura modulos PCF8574 (0x20-0x27) e PCF8574A (0x38-0x3F)
  for (uint8_t a = 0x20; a <= 0x3F && nLcds < 2; a++) {
    if (a == 0x28) a = 0x38;
    Wire.beginTransmission(a);
    if (Wire.endTransmission() == 0) {
      lcds[nLcds++] = new LiquidCrystal_I2C(a, 20, 4);
      Serial.print(F("LCD encontrado no endereco 0x"));
      Serial.println(a, HEX);
    }
  }
  if (nLcds == 0) {
    Serial.println(F("AVISO: nenhum LCD I2C encontrado. O jogo roda sem placar."));
    return;
  }
  for (uint8_t i = 0; i < nLcds; i++) lcds[i]->init();
  Wire.setWireTimeout(5000, true);
  Wire.setClock(LCD_I2C_HZ);
  for (uint8_t i = 0; i < nLcds; i++) {
    lcds[i]->backlight();
    lcds[i]->clear();
  }
}

// ============================== RECORDES =====================================

void carregarRecordes() {
  EEPROM.get(0, salvo);
  if (salvo.magica != 0xA7E2) {
    salvo.magica = 0xA7E2;
    for (uint8_t m = 0; m < 4; m++) salvo.recorde[m] = 0;
    salvarRecordes();
  }
}

void salvarRecordes() { EEPROM.put(0, salvo); }

// ============================ SETUP / LOOP ===================================

void setup() {
  Serial.begin(115200);
  for (uint8_t l = 0; l < LINHAS; l++) pinMode(PINOS_LINHA[l], INPUT);
  for (uint8_t c = 0; c < COLUNAS; c++) pinMode(PINOS_COLUNA[c], INPUT_PULLUP);
  pinMode(PINO_SOM, OUTPUT);
  digitalWrite(PINO_SOM, LOW);

  FastLED.addLeds<WS2812B, PINO_LEDS, GRB>(leds, NUM_LEDS).setCorrection(TypicalLEDStrip);
  FastLED.setBrightness(BRILHO_GERAL);
  FastLED.setMaxPowerInVoltsAndMilliamps(5, FONTE_5V_MA);
  FastLED.clear(true);

  iniciarLcd();
  carregarRecordes();
  randomSeed(analogRead(A0) ^ ((uint32_t)analogRead(A1) << 10) ^ micros());

  Serial.println(F("ARENA NEON pronta!"));
  Serial.println(F("Comandos: 't' = modo teste | 'r' = zera recordes | 'C L' = simula toque"));

  agora = millis();
  ultimoQuadro = agora;
  mudarEstado(MODO_TESTE_AO_LIGAR ? E_TESTE : E_ATRACAO);
}

void loop() {
  agora = millis();
  varrerMatriz();
  lerSerial();
  processarToques();
  atualizarEstado();
  somTick();

  if (agora - ultimoQuadro >= INTERVALO_QUADRO_MS) {
    uint32_t dt = agora - ultimoQuadro;
    ultimoQuadro = agora;
    desenharQuadro(dt > 100 ? 100 : (uint16_t)dt);
  }
  if (agora - ultimoLcd >= 150) {
    ultimoLcd = agora;
    montarLcd();
  }
  lcdEnviar(estado == E_JOGO ? 2 : 6);
}
