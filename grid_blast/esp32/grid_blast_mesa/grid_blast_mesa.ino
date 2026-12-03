/*
  ============================================================================
   GRID BLAST - firmware da MESA (ESP32)
  ============================================================================
   O jogo roda no Godot (TV Box). A mesa so faz duas coisas:
     1. le o toque dos 144 quadrados (12 x MPR121 capacitivo) e avisa a TV;
     2. acende os 576 LEDs WS2812B (2 x 2 por quadrado) com as cores que a TV
        manda, 40 vezes por segundo.

   Ligacao com a TV Box: Wi-Fi. O ESP32 cria a rede "GRIDBLAST"
   (IP 192.168.4.1) e conversa por UDP na porta 4210.

   Sem TV conectada (ou durante a montagem), a mesa entra no MODO LOCAL:
   arco-iris fraco, o quadrado tocado acende branco e o bloco 4 x 3 de um
   sensor que nao respondeu pisca vermelho - da para testar tudo sem a TV Box.

   Montagem em 4 FAIXAS iguais de 12 x 3 quadrados. Cada faixa tem:
     1 canal do multiplexador TCA9548A + 3 MPR121 + 1 saida de LEDs.

   Placa ......: ESP32 Dev Module (ESP32-WROOM)
   Bibliotecas : FastLED 3.9 ou mais nova (Wire e WiFi ja vem com o ESP32)
   Serial .....: 115200 - comandos: i (info), d (forca de cada quadrado),
                 r (reinicia os sensores)

   Protocolo UDP (bytes; inteiros little-endian):
     TV -> mesa  'P'                                  procura a mesa
     TV -> mesa  'L' brilho R G B x 144               cores dos quadrados
     TV -> mesa  'M' modo(1) fichas(2)                modo de operacao (0 livre,
                                                      1 ficha, 2 evento) e fichas
                                                      guardadas, 1 vez por segundo
     mesa -> TV  'H' boot(4) seq(4) sensores(2) varreduras(1) tocados(18) fichas(4)
     mesa -> TV  'E' boot(4) seq(4) n(1) celula x n   ultimos n toques
   Cada toque recebe um numero (seq) e e reenviado por meio segundo:
   um pacote perdido no Wi-Fi nao perde o toque, e a TV ignora repetidos.
   Quando muda quem esta com a mao em cima, o batimento sai na hora (ate 20
   por segundo): a TV usa isso na "mao no caminho" do laser, da lava etc.

   MODOS (vem da TV): LIVRE, FICHA ou EVENTO. No modo FICHA, com a TV
   ligada, o moedeiro aceita moedas; nos outros modos (ou sem TV) a mesa
   pode BLOQUEAR o moedeiro (fio de bloqueio/INHIBIT, se o seu tiver), para
   ninguem perder dinheiro.
  ============================================================================
*/

// Placa certa: "ESP32 Dev Module", do pacote "esp32" da Espressif Systems.
// Com outra placa a IDE mostraria dezenas de erros confusos; estes avisos
// dizem o que fazer.
#if !defined(ARDUINO_ARCH_ESP32) && !defined(ESP32) && !defined(SIMULADOR_PC)
#error "Este firmware e para ESP32: instale o pacote 'esp32' da Espressif Systems (Gerenciador de Placas) e escolha Ferramentas > Placa > esp32 > ESP32 Dev Module."
#endif
#if defined(BOARD_HAS_PIN_REMAP) && !defined(BOARD_USES_HW_GPIO_NUMBERS)
#error "Placa do pacote 'Arduino ESP32 Boards' (Nano ESP32): a FastLED nao compila com a numeracao de pinos do Arduino. Use o pacote 'esp32' da Espressif e a placa 'ESP32 Dev Module' (ou, no Nano ESP32, Ferramentas > Pin Numbering > By GPIO number (legacy))."
#endif

#include <WiFi.h>
#include <WiFiUdp.h>
#include <Wire.h>
#include <FastLED.h>
#if __has_include(<esp_random.h>)
#include <esp_random.h>  // esp_random() no pacote esp32 3.x
#endif
#include <stdarg.h>
#include <stdio.h>

// Escreve no Monitor Serial com formato (igual ao printf), sem depender do
// Serial.printf, que nem toda versao da placa tem.
void escreveLog(const char *fmt, ...) {
  char buf[256];
  va_list ap;
  va_start(ap, fmt);
  vsnprintf(buf, sizeof(buf), fmt, ap);
  va_end(ap);
  Serial.print(buf);
}

// ============================== CONFIGURACAO =================================

// ---- Wi-Fi --------------------------------------------------------------
#define WIFI_CRIA_REDE 1            // 1 = o ESP32 cria a rede; 0 = entra numa rede existente
#define WIFI_NOME "GRIDBLAST"
#define WIFI_SENHA "gridblast2026"  // minimo 8 caracteres
#define WIFI_CANAL 6
#define PORTA_UDP 4210

// ---- Toque: 12 x MPR121 atras de um multiplexador TCA9548A ----------------
// Cada MPR121 cuida de um BLOCO de 4 x 3 quadrados, para o fio do anel ate o
// chip ficar abaixo de 15 cm (no centro do bloco, o mais longe fica a ~11 cm).
//   faixa f (fileiras 3f a 3f+2) = canal f do TCA9548A
//   0x5A = colunas 0-3 | 0x5B = colunas 4-7 | 0x5C = colunas 8-11  (pino ADDR)
//   E0-E3 = 1a fileira do bloco, E4-E7 = 2a, E8-E11 = 3a, da coluna menor
//   para a maior. Chip k: faixa k / 3, posicao k % 3.
#define PINO_SDA 21
#define PINO_SCL 22
#define I2C_HZ 400000
#define ENDERECO_MUX 0x70
#define NUM_CHIPS 12
#define LIMIAR_TOQUE 8   // menor = mais sensivel (acrilico de 6 mm: comece com 6-8)
#define LIMIAR_SOLTA 4   // sempre menor que LIMIAR_TOQUE
#define CHIPS_POR_FAIXA 3

// ---- LEDs -----------------------------------------------------------------
#define LADO 12
#define LEDS_LADO 2  // 2 x 2 LEDs por quadrado
// MAPA_LEDS 0: os LEDs formam uma matriz 24 x 24 ligada em zigue-zague por
//              fileira de LEDs (a fileira 0 vai da esquerda para a direita).
// MAPA_LEDS 1: os 4 LEDs de cada quadrado sao seguidos (placa por quadrado),
//              e os quadrados vao em zigue-zague por fileira.
#define MAPA_LEDS 0
#define N_SAIDAS 4  // fita dividida em 4 pedacos iguais, ligados em paralelo
#define PINO_SAIDA_1 25
#define PINO_SAIDA_2 26
#define PINO_SAIDA_3 27
#define PINO_SAIDA_4 32
#define FONTE_5V_MA 15000  // corrente maxima que a FastLED pode puxar da fonte

// ---- Moedeiro (modo FICHA) ---------------------------------------------------
// Fio COIN (sinal) do moedeiro no GPIO33; GND do moedeiro no GND comum.
// Moedeiros tipo CH-926 tem saida "coletor aberto": cada ficha puxa o sinal
// para o GND por ~20-100 ms. O ESP32 conta esses pulsos e manda o total para
// a TV em todo batimento; a TV guarda as fichas (mesmo se ela reiniciar).
// Sem moedeiro: pode deixar o pino solto (o pull-up segura em 1).
#define PINO_FICHA 33          // -1 = sem moedeiro
#define PULSOS_POR_FICHA 1     // quantos pulsos o moedeiro da por ficha
#define FICHA_PULSO_MIN_MS 15  // ignora ruido menor que isso entre pulsos
// Fio de bloqueio do moedeiro (INHIBIT/SET, nos modelos que tem): -1 = sem.
// A mesa libera o moedeiro so no modo FICHA com a TV conectada.
#define PINO_BLOQUEIO_MOEDA -1
#define BLOQUEIO_EM_NIVEL_ALTO 1   // 1 = nivel alto bloqueia; 0 = nivel baixo bloqueia

// ============================== DERIVADOS ====================================

#define N_QUADRADOS (LADO * LADO)
#define LADO_LEDS (LADO * LEDS_LADO)
#define NUM_LEDS (N_QUADRADOS * LEDS_LADO * LEDS_LADO)
#define LEDS_POR_SAIDA (NUM_LEDS / N_SAIDAS)
#define TAM_QUADRO (2 + N_QUADRADOS * 3)
#define HISTORICO 32

#if (NUM_LEDS % N_SAIDAS) != 0
#error "NUM_LEDS precisa dividir igualmente entre as saidas"
#endif

// Registradores do MPR121
#define MPR_STATUS 0x00
#define MPR_FILTRADO 0x04
#define MPR_ECR 0x5E
#define MPR_CONFIG2 0x5D

// ============================== GLOBAIS ======================================

CRGB leds[NUM_LEDS];
CRGB corQuadrado[N_QUADRADOS];
uint8_t brilhoTV = 220;

WiFiUDP udp;
IPAddress ipTV;
uint16_t portaTV = 0;
bool temTV = false;
uint32_t ultimoQuadroMs = 0;
bool quadroNovo = false;

uint32_t bootId = 0;
uint32_t seqToque = 0;
uint8_t historico[HISTORICO];
uint32_t ultimoToqueMs = 0;
uint32_t proxReenvioMs = 0;
uint32_t proxBatimentoMs = 0;

bool chipOk[NUM_CHIPS];
uint16_t mascaraChips = 0;
uint32_t proxReinicioMs = 0;
int8_t canalAtual = -1;

bool tocado[N_QUADRADOS];
uint16_t forca[N_QUADRADOS];  // baseline - filtrado: quanto maior, mais "mao"
uint8_t contato[N_QUADRADOS];  // 0 livre, 1 assentando, 2 apertado, 3 absorvido
uint8_t brilhoLocal[N_QUADRADOS];

uint32_t varreduras = 0, varredurasPorSeg = 0, proxContagemMs = 0;
volatile uint32_t pulsosFicha = 0;
volatile uint32_t ultimoPulsoUs = 0;
uint32_t fichasEnviadas = 0;
uint8_t modoTV = 0;            // 0 livre, 1 ficha, 2 evento (vem da TV)
uint16_t fichasTV = 0;         // fichas guardadas na TV
uint32_t ultimoModoMs = 0;
uint32_t assinaturaToques = 0; // muda quando muda quem esta com a mao em cima
uint32_t ultimoEstadoMs = 0;
bool moedeiroLiberado = true;
const char *NOME_MODO[] = {"LIVRE", "FICHA", "EVENTO"};
uint32_t ultimoShowMs = 0;

// ============================== PROTOTIPOS ===================================

uint8_t canalDoChip(uint8_t k);
uint8_t enderecoDoChip(uint8_t k);
uint8_t celulaDe(uint8_t k, uint8_t e);
uint8_t chipDaCelula(uint8_t c);
void muxCanal(uint8_t ch);
bool mprEscreve(uint8_t end, uint8_t reg, uint8_t val);
bool mprLe(uint8_t end, uint8_t reg, uint8_t *buf, uint8_t n);
bool mprIniciar(uint8_t k);
void iniciarSensores();
void varrer();
void decidirToques();
void registrarToque(uint8_t cel);
void enviarToques();
void enviarBatimento();
void enviar(const uint8_t *dados, size_t n);
void lerUdp();
uint16_t indiceLed(uint8_t lx, uint8_t ly);
void desenharLocal();
void montarLeds();
void comandoSerial();
void iniciarWifi();

// ============================== SENSORES =====================================

uint8_t canalDoChip(uint8_t k) { return k / CHIPS_POR_FAIXA; }
uint8_t enderecoDoChip(uint8_t k) { return 0x5A + (k % CHIPS_POR_FAIXA); }

// Eletrodo e do chip k -> quadrado da mesa
uint8_t celulaDe(uint8_t k, uint8_t e) {
  uint8_t x = (k % CHIPS_POR_FAIXA) * 4 + (e % 4);
  uint8_t y = (k / CHIPS_POR_FAIXA) * 3 + (e / 4);
  return y * LADO + x;
}

// Quadrado da mesa -> chip que le esse quadrado
uint8_t chipDaCelula(uint8_t c) { return (c / LADO / 3) * CHIPS_POR_FAIXA + (c % LADO) / 4; }

void muxCanal(uint8_t ch) {
  if ((int8_t)ch == canalAtual) return;
  Wire.beginTransmission(ENDERECO_MUX);
  Wire.write((uint8_t)(1 << ch));
  if (Wire.endTransmission() == 0) canalAtual = ch;
  else canalAtual = -1;
}

bool mprEscreve(uint8_t end, uint8_t reg, uint8_t val) {
  Wire.beginTransmission(end);
  Wire.write(reg);
  Wire.write(val);
  return Wire.endTransmission() == 0;
}

bool mprLe(uint8_t end, uint8_t reg, uint8_t *buf, uint8_t n) {
  Wire.beginTransmission(end);
  Wire.write(reg);
  if (Wire.endTransmission(false) != 0) return false;
  if (Wire.requestFrom((int)end, (int)n) != n) return false;
  for (uint8_t i = 0; i < n; i++) buf[i] = Wire.read();
  return true;
}

// Configuracao do MPR121 (baseada na nota de aplicacao AN3944 da NXP)
bool mprIniciar(uint8_t k) {
  uint8_t a = enderecoDoChip(k);
  muxCanal(canalDoChip(k));
  if (!mprEscreve(a, 0x80, 0x63)) return false;  // reset por software
  delay(2);
  mprEscreve(a, MPR_ECR, 0x00);  // modo de configuracao
  uint8_t c2 = 0;
  if (!mprLe(a, MPR_CONFIG2, &c2, 1) || c2 != 0x24) return false;  // valor de fabrica
  for (uint8_t e = 0; e < 12; e++) {
    mprEscreve(a, 0x41 + 2 * e, LIMIAR_TOQUE);
    mprEscreve(a, 0x42 + 2 * e, LIMIAR_SOLTA);
  }
  const uint8_t filtros[11] = { 0x01, 0x01, 0x0E, 0x00, 0x01, 0x05, 0x01, 0x00, 0x00, 0x00, 0x00 };
  for (uint8_t i = 0; i < 11; i++) mprEscreve(a, 0x2B + i, filtros[i]);  // MHDR..FDLT
  mprEscreve(a, 0x5B, 0x11);  // debounce: 1 amostra para tocar e para soltar
  mprEscreve(a, 0x5C, 0x10);  // CONFIG1: 6 amostras, 16 uA
  mprEscreve(a, 0x5D, 0x20);  // CONFIG2: 0,5 us, 4 amostras, 1 ms
  mprEscreve(a, 0x7D, 200);   // autoconfig para 3,3 V: limite superior
  mprEscreve(a, 0x7F, 180);   //                          alvo
  mprEscreve(a, 0x7E, 130);   //                          limite inferior
  mprEscreve(a, 0x7B, 0x0B);  // liga a autoconfiguracao
  return mprEscreve(a, MPR_ECR, 0x8C);  // roda: 12 eletrodos, baseline automatica
}

void iniciarSensores() {
  mascaraChips = 0;
  for (uint8_t k = 0; k < NUM_CHIPS; k++) {
    chipOk[k] = mprIniciar(k);
    if (chipOk[k]) mascaraChips |= (1 << k);
  }
  escreveLog("Sensores MPR121 respondendo: %d de %d\n", __builtin_popcount(mascaraChips), NUM_CHIPS);
  for (uint8_t k = 0; k < NUM_CHIPS; k++)
    if (!chipOk[k])
      escreveLog("  FALTA o chip %d (canal %d do mux, endereco 0x%02X) = fileiras %d-%d, colunas %d-%d\n", k,
                    canalDoChip(k), enderecoDoChip(k), (k / CHIPS_POR_FAIXA) * 3, (k / CHIPS_POR_FAIXA) * 3 + 2,
                    (k % CHIPS_POR_FAIXA) * 4, (k % CHIPS_POR_FAIXA) * 4 + 3);
}

void varrer() {
  for (uint8_t k = 0; k < NUM_CHIPS; k++) {
    uint16_t estado = 0;
    if (chipOk[k]) {
      uint8_t a = enderecoDoChip(k);
      muxCanal(canalDoChip(k));
      uint8_t s[2];
      if (!mprLe(a, MPR_STATUS, s, 2) || (s[1] & 0x80)) {  // sem resposta ou sobrecorrente
        chipOk[k] = false;
        mascaraChips &= ~(1 << k);
        escreveLog("Chip %d parou de responder\n", k);
      } else {
        estado = (s[0] | (s[1] << 8)) & 0x0FFF;
        if (estado) {  // so le a forca quando ha toque (economiza o I2C)
          uint8_t d[39];  // 0x04..0x1D filtrado (2 bytes) + 0x1E..0x2A baseline
          if (mprLe(a, MPR_FILTRADO, d, 39)) {
            for (uint8_t e = 0; e < 12; e++) {
              if (!(estado & (1 << e))) continue;
              uint16_t filtrado = d[2 * e] | ((d[2 * e + 1] & 0x03) << 8);
              uint16_t base = (uint16_t)d[26 + e] << 2;
              forca[celulaDe(k, e)] = base > filtrado ? base - filtrado : 0;
            }
          }
        }
      }
    }
    for (uint8_t e = 0; e < 12; e++) tocado[celulaDe(k, e)] = estado & (1 << e);
  }
  varreduras++;
  decidirToques();
}

// A palma pode cobrir ate 4 quadrados. Cada mancha de toque gera UM evento:
// o quadrado de sinal mais forte. Os vizinhos dela ficam "absorvidos" ate a
// mao sair. O quadrado espera 2 varreduras (alguns ms) antes de decidir, para
// a mao terminar de encostar.
void decidirToques() {
  for (uint8_t c = 0; c < N_QUADRADOS; c++) {
    if (!tocado[c]) {
      contato[c] = 0;
      continue;
    }
    if (contato[c] == 0) {
      contato[c] = 1;
      continue;
    }
    if (contato[c] != 1) continue;
    bool vence = true;
    int8_t cx = c % LADO, cy = c / LADO;
    for (int8_t dy = -1; dy <= 1 && vence; dy++) {
      for (int8_t dx = -1; dx <= 1; dx++) {
        if (dx == 0 && dy == 0) continue;
        int8_t x = cx + dx, y = cy + dy;
        if (x < 0 || x >= LADO || y < 0 || y >= LADO) continue;
        uint8_t v = y * LADO + x;
        if (!tocado[v]) continue;
        bool vizinhoForte = forca[v] > forca[c] || (forca[v] == forca[c] && v < c);
        if (contato[v] == 2 || vizinhoForte) {  // ja tem toque ao lado, ou o vizinho e mais forte
          vence = false;
          break;
        }
      }
    }
    contato[c] = vence ? 2 : 3;
    if (vence) registrarToque(c);
  }
}

void registrarToque(uint8_t cel) {
  seqToque++;
  historico[seqToque % HISTORICO] = cel;
  ultimoToqueMs = millis();
  brilhoLocal[cel] = 255;
  enviarToques();
  escreveLog("toque x=%d y=%d forca=%d\n", cel % LADO, cel / LADO, forca[cel]);
}

// ============================== REDE =========================================

void enviar(const uint8_t *dados, size_t n) {
  if (!temTV) return;
  udp.beginPacket(ipTV, portaTV);
  udp.write(dados, n);
  udp.endPacket();
}

void enviarToques() {
  uint8_t n = seqToque < 16 ? seqToque : 16;
  uint8_t pkt[10 + 16];
  pkt[0] = 'E';
  memcpy(pkt + 1, &bootId, 4);
  memcpy(pkt + 5, &seqToque, 4);
  pkt[9] = n;
  for (uint8_t i = 0; i < n; i++) pkt[10 + i] = historico[(seqToque - (n - 1 - i)) % HISTORICO];
  enviar(pkt, 10 + n);
  proxReenvioMs = millis() + 50;
}

// Interrupcao do moedeiro: conta um pulso (com filtro contra ruido)
void IRAM_ATTR pulsoFicha() {
  uint32_t agora = micros();
  if (agora - ultimoPulsoUs >= FICHA_PULSO_MIN_MS * 1000UL) {
    pulsosFicha++;
    ultimoPulsoUs = agora;
  }
}

uint32_t fichasTotal() { return pulsosFicha / PULSOS_POR_FICHA; }

// Libera o moedeiro so no modo FICHA com a TV conectada
void atualizarMoedeiro() {
  bool tv = temTV && millis() - ultimoModoMs < 3000;
  bool liberar = tv && modoTV == 1;
#if PINO_BLOQUEIO_MOEDA >= 0
  bool bloquear = !liberar;
  digitalWrite(PINO_BLOQUEIO_MOEDA, (bloquear == (BLOQUEIO_EM_NIVEL_ALTO == 1)) ? HIGH : LOW);
#endif
  if (liberar != moedeiroLiberado) escreveLog(liberar ? "Moedeiro liberado\n" : "Moedeiro bloqueado\n");
  moedeiroLiberado = liberar;
}

// Quem esta com a mao em cima mudou? Avisa a TV na hora (no maximo 20x/s)
void avisarMaos() {
  uint32_t h = 2166136261u;
  for (uint8_t c = 0; c < N_QUADRADOS; c++)
    if (tocado[c]) h = (h ^ c) * 16777619u;
  if (h != assinaturaToques && millis() - ultimoEstadoMs >= 50) {
    assinaturaToques = h;
    ultimoEstadoMs = millis();
    enviarBatimento();
  }
}

void enviarBatimento() {
  uint8_t pkt[34];
  pkt[0] = 'H';
  memcpy(pkt + 1, &bootId, 4);
  memcpy(pkt + 5, &seqToque, 4);
  memcpy(pkt + 9, &mascaraChips, 2);
  pkt[11] = varredurasPorSeg > 255 ? 255 : varredurasPorSeg;
  memset(pkt + 12, 0, 18);
  for (uint8_t c = 0; c < N_QUADRADOS; c++)
    if (tocado[c]) pkt[12 + (c >> 3)] |= (1 << (c & 7));
  uint32_t fichas = fichasTotal();
  memcpy(pkt + 30, &fichas, 4);
  fichasEnviadas = fichas;
  enviar(pkt, sizeof(pkt));
  proxBatimentoMs = millis() + 250;
}

void lerUdp() {
  static uint8_t buf[TAM_QUADRO];
  int tam;
  while ((tam = udp.parsePacket()) > 0) {
    int n = udp.read(buf, sizeof(buf));
    if (n <= 0) continue;
    bool primeiro = !temTV || !(ipTV == udp.remoteIP()) || portaTV != udp.remotePort();
    ipTV = udp.remoteIP();
    portaTV = udp.remotePort();
    temTV = true;
    if (primeiro) escreveLog("TV conectada: %s:%d\n", ipTV.toString().c_str(), portaTV);
    if (buf[0] == 'L' && n >= TAM_QUADRO) {
      brilhoTV = buf[1];
      for (uint8_t i = 0; i < N_QUADRADOS; i++)
        corQuadrado[i] = CRGB(buf[2 + 3 * i], buf[3 + 3 * i], buf[4 + 3 * i]);
      ultimoQuadroMs = millis();
      quadroNovo = true;
    } else if (buf[0] == 'P') {
      enviarBatimento();
    } else if (buf[0] == 'M' && n >= 4) {
      uint8_t novo = buf[1] > 2 ? 0 : buf[1];
      if (novo != modoTV) escreveLog("Modo de operacao: %s\n", NOME_MODO[novo]);
      modoTV = novo;
      fichasTV = buf[2] | (buf[3] << 8);
      ultimoModoMs = millis();
    }
  }
}

void iniciarWifi() {
#if WIFI_CRIA_REDE
  WiFi.mode(WIFI_AP);
  WiFi.softAP(WIFI_NOME, WIFI_SENHA, WIFI_CANAL, 0, 2);
  escreveLog("Rede Wi-Fi \"%s\" criada. IP da mesa: %s\n", WIFI_NOME, WiFi.softAPIP().toString().c_str());
#else
  WiFi.mode(WIFI_STA);
  WiFi.setSleep(false);  // sem economia de energia: menos atraso no toque
  WiFi.begin(WIFI_NOME, WIFI_SENHA);
  escreveLog("Entrando na rede \"%s\"...\n", WIFI_NOME);
#endif
  udp.begin(PORTA_UDP);
}

// ============================== LEDS =========================================

// Posicao na fita do LED (lx, ly) da matriz de LEDs 24 x 24
uint16_t indiceLed(uint8_t lx, uint8_t ly) {
#if MAPA_LEDS == 0
  return (uint16_t)ly * LADO_LEDS + ((ly & 1) ? (LADO_LEDS - 1 - lx) : lx);
#else
  uint8_t x = lx / LEDS_LADO, y = ly / LEDS_LADO;
  uint8_t sx = lx % LEDS_LADO, sy = ly % LEDS_LADO;
  uint16_t q = (uint16_t)y * LADO + ((y & 1) ? (LADO - 1 - x) : x);
  uint8_t sub = sy * LEDS_LADO + ((sy & 1) ? (LEDS_LADO - 1 - sx) : sx);
  return q * (LEDS_LADO * LEDS_LADO) + sub;
#endif
}

void montarLeds() {
  for (uint8_t y = 0; y < LADO; y++)
    for (uint8_t x = 0; x < LADO; x++) {
      CRGB c = corQuadrado[y * LADO + x];
      for (uint8_t sy = 0; sy < LEDS_LADO; sy++)
        for (uint8_t sx = 0; sx < LEDS_LADO; sx++) leds[indiceLed(x * LEDS_LADO + sx, y * LEDS_LADO + sy)] = c;
    }
}

// Sem TV: arco-iris fraco, toque acende branco, bloco sem sensor pisca
void desenharLocal() {
  uint32_t t = millis();
  bool pisca = (t / 300) & 1;
  for (uint8_t c = 0; c < N_QUADRADOS; c++) {
    uint8_t x = c % LADO, y = c / LADO;
    CRGB k = CHSV((uint8_t)(t / 20 + x * 8 + y * 5), 255, 40);
    if (!chipOk[chipDaCelula(c)]) k = pisca ? CRGB(120, 0, 0) : CRGB(0, 0, 0);
    if (tocado[c]) k = CRGB(60, 60, 60);
    if (brilhoLocal[c]) {
      k = CRGB(brilhoLocal[c], brilhoLocal[c], brilhoLocal[c]);
      brilhoLocal[c] = brilhoLocal[c] > 12 ? brilhoLocal[c] - 12 : 0;
    }
    corQuadrado[c] = k;
  }
}

// ============================== SERIAL =======================================

void comandoSerial() {
  while (Serial.available()) {
    char ch = Serial.read();
    if (ch == 'i') {
      escreveLog("sensores %d/%d | varreduras/s %u | toques %u | TV %s\n", __builtin_popcount(mascaraChips),
                    NUM_CHIPS, (unsigned)varredurasPorSeg, (unsigned)seqToque,
                    temTV ? ipTV.toString().c_str() : "nao conectada");
      escreveLog("modo %s | fichas na TV %u | moedeiro %s | fichas desde que ligou %u\n", NOME_MODO[modoTV],
                    (unsigned)fichasTV, moedeiroLiberado ? "liberado" : "bloqueado", (unsigned)fichasTotal());
    } else if (ch == 'd') {
      for (uint8_t y = 0; y < LADO; y++) {
        for (uint8_t x = 0; x < LADO; x++) {
          uint8_t c = y * LADO + x;
          escreveLog(tocado[c] ? "[%3d]" : " %3d ", tocado[c] ? forca[c] : 0);
        }
        Serial.println();
      }
    } else if (ch == 'r') {
      iniciarSensores();
    } else if (ch == 'f') {
      pulsosFicha += PULSOS_POR_FICHA;  // simula uma ficha (teste sem moedeiro)
    }
  }
}

// ============================ SETUP / LOOP ===================================

void setup() {
  Serial.begin(115200);
  delay(200);
  Serial.println("\nGRID BLAST - mesa");
  bootId = esp_random();

  FastLED.addLeds<WS2812B, PINO_SAIDA_1, GRB>(leds, 0 * LEDS_POR_SAIDA, LEDS_POR_SAIDA);
#if N_SAIDAS >= 2
  FastLED.addLeds<WS2812B, PINO_SAIDA_2, GRB>(leds, 1 * LEDS_POR_SAIDA, LEDS_POR_SAIDA);
#endif
#if N_SAIDAS >= 3
  FastLED.addLeds<WS2812B, PINO_SAIDA_3, GRB>(leds, 2 * LEDS_POR_SAIDA, LEDS_POR_SAIDA);
#endif
#if N_SAIDAS >= 4
  FastLED.addLeds<WS2812B, PINO_SAIDA_4, GRB>(leds, 3 * LEDS_POR_SAIDA, LEDS_POR_SAIDA);
#endif
  FastLED.setCorrection(TypicalLEDStrip);
  FastLED.setMaxPowerInVoltsAndMilliamps(5, FONTE_5V_MA);
  FastLED.clear(true);

#if PINO_BLOQUEIO_MOEDA >= 0
  pinMode(PINO_BLOQUEIO_MOEDA, OUTPUT);
#endif
#if PINO_FICHA >= 0
  pinMode(PINO_FICHA, INPUT_PULLUP);
  attachInterrupt(digitalPinToInterrupt(PINO_FICHA), pulsoFicha, FALLING);
#endif

  Wire.begin(PINO_SDA, PINO_SCL, I2C_HZ);
  iniciarSensores();
  iniciarWifi();
}

void loop() {
  uint32_t agora = millis();
  lerUdp();
  varrer();

  if (agora - ultimoToqueMs < 500 && (int32_t)(agora - proxReenvioMs) >= 0) enviarToques();
  if ((int32_t)(agora - proxBatimentoMs) >= 0) enviarBatimento();
  avisarMaos();
  atualizarMoedeiro();
  if (fichasTotal() != fichasEnviadas) {  // ficha nova: avisa a TV na hora
    escreveLog("Ficha! total desde que ligou: %u\n", (unsigned)fichasTotal());
    enviarBatimento();
  }
  if ((int32_t)(agora - proxContagemMs) >= 0) {
    varredurasPorSeg = varreduras;
    varreduras = 0;
    proxContagemMs = agora + 1000;
  }
  if (mascaraChips != (1 << NUM_CHIPS) - 1 && (int32_t)(agora - proxReinicioMs) >= 0) {
    proxReinicioMs = agora + 3000;  // tenta de novo os sensores que falharam
    for (uint8_t k = 0; k < NUM_CHIPS; k++) {
      if (!chipOk[k] && mprIniciar(k)) {
        chipOk[k] = true;
        mascaraChips |= (1 << k);
        escreveLog("Chip %d voltou\n", k);
      }
    }
  }

  bool local = agora - ultimoQuadroMs > 2000;
  if ((quadroNovo || local) && agora - ultimoShowMs >= 16) {
    if (local) desenharLocal();
    montarLeds();
    FastLED.setBrightness(local ? 160 : brilhoTV);
    FastLED.show();
    quadroNovo = false;
    ultimoShowMs = agora;
  }
  comandoSerial();
}
