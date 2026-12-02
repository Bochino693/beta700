/*
  ============================================================================
   GRID BLAST - MESA DE TESTE 3 x 3 (so com o ESP32)
  ============================================================================
   Para testar a ideia sem MPR121, sem multiplexador e sem TV Box.

   O ESP32 tem 10 pinos de toque capacitivo embutidos (T0 a T9). Aqui, 9
   deles leem 9 quadradinhos de fita de cobre (ou papel aluminio), e uma
   fita de LED WS2812B mostra o jogo. O jogo roda inteiro no ESP32, com a
   mesma mecanica do GRID BLAST:
     FASE 1 CACA-LUZES : bata na luz azul antes que apague (rapido = mais pontos)
     FASE 2 PINTA      : pinte os quadrados de verde e nao deixe apagar
     FASE 3 FRENESI    : luzes rapidas, dourada vale muito
     Em todas as fases o VERMELHO aparece: bater nele tira pontos.
   O placar sai no Monitor Serial (115200).

   PECAS: ESP32 DevKit + 9 pedacos de fita de cobre (ou aluminio) de uns
   5 x 5 cm + 9 fios + um pedaco de fita WS2812B com 9 LEDs (1 por
   quadrado). Nada mais.
   Faca um furo de ~2 cm no meio de cada cobre (vira uma moldura, como na
   mesa grande) e cole o LED embaixo do furo; uma folha de papel ou
   acrilico fino por cima espalha a luz e o toque continua funcionando.

   LIGACAO
     Quadrado  1   2   3        Pino de toque do ESP32 (GPIO):
               4   5   6          1=4   2=2   3=15
               7   8   9          4=13  5=12  6=14
                                  7=27  8=33  9=32
     LEDs: DIN da fita -> GPIO25 · 5V da fita -> pino VIN (5V) do ESP32 ·
           GND da fita -> GND do ESP32. A fita vai em zigue-zague:
           LED 0,1,2 na fileira de cima, 3,4,5 na do meio (voltando), 6,7,8 em baixo.
     Cada fio vai direto do cobre ao pino (de preferencia com menos de 30 cm).
     Se a gravacao falhar, solte o fio do GPIO12 (e do GPIO2) so durante o upload.

   Placa: "ESP32 Dev Module" (pacote esp32 da Espressif) · Biblioteca: FastLED
   Monitor Serial 115200 - comandos: d (valores dos sensores), c (recalibra)
  ============================================================================
*/

#if !defined(ARDUINO_ARCH_ESP32) && !defined(ESP32) && !defined(SIMULADOR_PC)
#error "Este firmware e para ESP32: escolha Ferramentas > Placa > esp32 > ESP32 Dev Module."
#endif

#include <FastLED.h>

// ============================== CONFIGURACAO =================================
const uint8_t PINOS_TOQUE[9] = {4, 2, 15, 13, 12, 14, 27, 33, 32};
#define PINO_LEDS 25
#define LEDS_SERPENTINA 1     // 1 = a fileira do meio volta (zigue-zague); 0 = todas no mesmo sentido
#define BRILHO 110            // 0..255 (9 LEDs pela USB: nao passe de ~150)
#define SENSIBILIDADE 25      // % de mudanca no sensor para contar toque (suba se der toque fantasma)
#define DUR_FASE_MS 20000UL
#define DUR_FRENESI_MS 15000UL
// ==============================================================================

#define NQ 9
CRGB leds[NQ];
float base[NQ];               // valor do sensor sem mao (calibrado ao ligar)
float valor[NQ];
bool tocado[NQ];
uint8_t contaToque[NQ];

enum Estado { VITRINE, CONTAGEM, INTERVALO, FASE, FIM };
Estado estado = VITRINE;
uint32_t tEstado = 0;
int fase = 0;                  // 0, 1, 2
long pontos = 0, recorde = 0;
int acertos = 0, vermelhos = 0;

// cada quadrado: o que tem nele agora
enum Coisa { NADA, LUZ, OURO, VERMELHO, PINTADO };
uint8_t coisa[NQ];
uint32_t nasceu[NQ], vida[NQ];
uint32_t proxLuz = 0, proxVermelho = 0;

const CRGB COR_LUZ = CRGB(30, 120, 255);
const CRGB COR_PINTA = CRGB(40, 230, 110);
const CRGB COR_OURO = CRGB(255, 200, 40);
const CRGB COR_VERMELHO = CRGB(255, 20, 40);

int ledDo(int q) {
  int lin = q / 3, col = q % 3;
  if (LEDS_SERPENTINA && lin == 1) col = 2 - col;
  return lin * 3 + col;
}

// ---- sensores ------------------------------------------------------------------
float lerToque(uint8_t pino) {
  uint32_t soma = 0;
  for (int i = 0; i < 3; i++) soma += touchRead(pino);
  return soma / 3.0f;
}

void calibrar() {
  for (int q = 0; q < NQ; q++) {
    float s = 0;
    for (int i = 0; i < 16; i++) { s += lerToque(PINOS_TOQUE[q]); delay(2); }
    base[q] = s / 16.0f;
    tocado[q] = false;
    contaToque[q] = 0;
  }
  Serial.println("Sensores calibrados (sem a mao em cima).");
}

// devolve o quadrado que acabou de ser tocado (-1 = nenhum)
int lerToques() {
  int novo = -1;
  float maior = 0;
  for (int q = 0; q < NQ; q++) {
    valor[q] = lerToque(PINOS_TOQUE[q]);
    // no ESP32 o valor CAI quando a mao chega (no S2/S3 ele sobe): vale a diferenca
    float mud = fabsf(valor[q] - base[q]) / (base[q] > 1 ? base[q] : 1) * 100.0f;
    if (!tocado[q]) {
      if (mud > SENSIBILIDADE) {
        if (++contaToque[q] >= 2) {        // 2 leituras seguidas: toque de verdade
          tocado[q] = true;
          if (mud > maior) { maior = mud; novo = q; }   // palma: fica o mais forte
        }
      } else {
        contaToque[q] = 0;
        base[q] = base[q] * 0.995f + valor[q] * 0.005f;  // acompanha a umidade/temperatura
      }
    } else if (mud < SENSIBILIDADE * 0.6f) {
      tocado[q] = false;
      contaToque[q] = 0;
    }
  }
  return novo;
}

// ---- jogo --------------------------------------------------------------------------
void mudar(Estado e) {
  estado = e;
  tEstado = millis();
}

void ganhar(long v, const char *motivo) {
  pontos += v;
  if (pontos < 0) pontos = 0;
  Serial.printf("%+ld  %-22s TOTAL %ld\n", v, motivo, pontos);
}

uint32_t durFase() { return fase == 2 ? DUR_FRENESI_MS : DUR_FASE_MS; }

float progFase() {
  float p = (millis() - tEstado) / (float)durFase();
  return p > 1 ? 1 : p;
}

int livreAleatorio(bool deixaPintado) {
  int op[NQ], n = 0;
  for (int q = 0; q < NQ; q++)
    if (coisa[q] == NADA || (deixaPintado && coisa[q] == PINTADO)) op[n++] = q;
  return n ? op[random(n)] : -1;
}

void iniciarFase() {
  for (int q = 0; q < NQ; q++) coisa[q] = NADA;
  proxLuz = millis() + 300;
  proxVermelho = millis() + 2500;
  const char *nomes[] = {"CACA-LUZES", "PINTA", "FRENESI"};
  Serial.printf("\n=== FASE %d: %s ===\n", fase + 1, nomes[fase]);
  mudar(FASE);
}

void atualizarFase() {
  uint32_t agora = millis();
  float p = progFase();
  // o que acabou de vencer
  for (int q = 0; q < NQ; q++) {
    if (coisa[q] == NADA || agora - nasceu[q] < vida[q]) continue;
    if (coisa[q] == LUZ || coisa[q] == OURO) Serial.println("   (deixou apagar)");
    coisa[q] = NADA;
  }
  // luzes novas
  if (agora >= proxLuz) {
    int maxLuzes = fase == 2 ? 3 : 2;
    int n = 0;
    for (int q = 0; q < NQ; q++) if (coisa[q] == LUZ || coisa[q] == OURO) n++;
    if (fase != 1 && n < maxLuzes) {
      int q = livreAleatorio(false);
      if (q >= 0) {
        bool ouro = random(100) < (fase == 2 ? 18 : 7);
        coisa[q] = ouro ? OURO : LUZ;
        nasceu[q] = agora;
        vida[q] = fase == 2 ? 900 - 300 * p : 1700 - 800 * p;
      }
      proxLuz = agora + (fase == 2 ? random(150, 400) : random(400, 1000));
    } else if (fase == 1) {   // PINTA: quadrados pintados vao apagando sozinhos
      int op[NQ], k = 0;
      for (int q = 0; q < NQ; q++) if (coisa[q] == PINTADO && vida[q] > 60000UL) op[k++] = q;
      if (k) {
        int q = op[random(k)];
        nasceu[q] = agora;
        vida[q] = 1400;                  // pisca 1,4 s e apaga
      }
      proxLuz = agora + (uint32_t)(1100 - 700 * p);
    }
  }
  // o vermelho que atrapalha
  if (agora >= proxVermelho) {
    int q = livreAleatorio(fase == 1);
    if (q >= 0) {
      coisa[q] = VERMELHO;
      nasceu[q] = agora;
      vida[q] = 1800;
    }
    proxVermelho = agora + (fase == 2 ? random(900, 1800) : random(1800, 3500));
  }
  if (agora - tEstado >= durFase()) {
    if (fase == 1) {   // PINTA: cada quadrado que ficou verde vale bonus
      int verdes = 0;
      for (int q = 0; q < NQ; q++) if (coisa[q] == PINTADO) verdes++;
      if (verdes) ganhar(verdes * 40L, "bonus dos verdes");
    }
    fase++;
    if (fase >= 3) {
      Serial.printf("\n=== FIM: %ld pontos · %d acertos · %d vermelhos · %ld tickets ===\n", pontos, acertos, vermelhos,
                    (pontos + 250) / 500);
      if (pontos > recorde) {
        recorde = pontos;
        Serial.println("*** NOVO RECORDE! ***");
      }
      mudar(FIM);
    } else {
      mudar(INTERVALO);
    }
  }
}

void tocar(int q) {
  uint32_t agora = millis();
  switch (estado) {
    case VITRINE:
      pontos = acertos = vermelhos = 0;
      fase = 0;
      Serial.println("\n>>> Comecando! 3, 2, 1...");
      mudar(CONTAGEM);
      break;
    case FASE:
      if (coisa[q] == VERMELHO) {
        coisa[q] = NADA;
        vermelhos++;
        ganhar(fase == 2 ? -200 : -100, "VERMELHO!");
        if (fase == 1) {   // no PINTA o vermelho ainda apaga os vizinhos
          int l = q / 3, c = q % 3;
          for (int o = 0; o < NQ; o++)
            if (coisa[o] == PINTADO && abs(o / 3 - l) + abs(o % 3 - c) == 1) coisa[o] = NADA;
        }
      } else if (coisa[q] == LUZ || coisa[q] == OURO) {
        float rapidez = 1.0f - (agora - nasceu[q]) / (float)vida[q];
        long v = coisa[q] == OURO ? 300 : (long)(40 + 80 * rapidez);
        coisa[q] = NADA;
        acertos++;
        ganhar(v, v >= 300 ? "DOURADA!" : "acertou a luz");
      } else if (fase == 1) {
        if (coisa[q] == PINTADO && vida[q] < 60000UL) {
          vida[q] = 999999UL;
          ganhar(20, "salvou");
        } else if (coisa[q] == NADA) {
          coisa[q] = PINTADO;
          nasceu[q] = agora;
          vida[q] = 999999UL;
          acertos++;
          ganhar(50, "pintou");
        }
      }
      break;
    case FIM:
      if (agora - tEstado > 3000) mudar(VITRINE);
      break;
    default:
      break;
  }
}

// ---- LEDs ----------------------------------------------------------------------------
void pintar() {
  uint32_t agora = millis();
  uint32_t e = agora - tEstado;
  for (int q = 0; q < NQ; q++) {
    CRGB k = CRGB::Black;
    switch (estado) {
      case VITRINE:
        k = CHSV(agora / 12 + q * 28, 255, 120);
        break;
      case CONTAGEM:   // 3 piscadas e "VAI"
        k = (e % 1000) < 400 ? CRGB(255, 255, 255) : CRGB::Black;
        break;
      case INTERVALO:  // acende tantos quadrados quanto o numero da fase
        k = q <= fase && (e % 500) < 350 ? CRGB(200, 200, 255) : CRGB(0, 0, 8);
        break;
      case FASE: {
        k = CRGB(0, 0, 6);
        uint32_t idade = agora - nasceu[q];
        switch (coisa[q]) {
          case LUZ: {
            uint8_t v = 255 - 200 * idade / (vida[q] ? vida[q] : 1);   // vai apagando
            k = COR_LUZ;
            k.nscale8(v);
            break;
          }
          case OURO:
            k = (agora / 60) % 2 ? COR_OURO : CRGB(255, 255, 255);
            break;
          case VERMELHO:
            k = COR_VERMELHO;
            k.nscale8(150 + 105 * ((agora / 90) % 2));
            break;
          case PINTADO:
            k = COR_PINTA;
            if (vida[q] < 60000UL && (agora / 140) % 2) k.nscale8(50);   // piscando: vai apagar
            break;
          default:
            break;
        }
        break;
      }
      case FIM: {   // a cor toma a mesa a partir do centro
        int dist = abs(q / 3 - 1) + abs(q % 3 - 1);
        bool cheio = e > (uint32_t)dist * 250;
        k = cheio ? ((agora / 300) % 2 ? COR_PINTA : COR_OURO) : CRGB::Black;
        break;
      }
    }
    if (tocado[q] && estado != FASE) k = CRGB(255, 255, 255);
    leds[ledDo(q)] = k;
  }
  FastLED.show();
}

// ---- comandos do Monitor Serial ------------------------------------------------------
void comandoSerial() {
  while (Serial.available()) {
    char ch = Serial.read();
    if (ch == 'd') {
      Serial.println("quadrado: valor / sem mao (mudanca %)");
      for (int q = 0; q < NQ; q++)
        Serial.printf("  %d (GPIO%2d): %6.0f / %6.0f  (%4.1f%%)%s\n", q + 1, PINOS_TOQUE[q], valor[q], base[q],
                      fabsf(valor[q] - base[q]) / (base[q] > 1 ? base[q] : 1) * 100.0f, tocado[q] ? "  TOCADO" : "");
    } else if (ch == 'c') {
      calibrar();
    }
  }
}

void setup() {
  Serial.begin(115200);
  delay(300);
  Serial.println("\nGRID BLAST - mesa de teste 3 x 3 (so ESP32)");
  FastLED.addLeds<WS2812B, PINO_LEDS, GRB>(leds, NQ);
  FastLED.setBrightness(BRILHO);
  FastLED.clear(true);
  randomSeed(esp_random());
  calibrar();
  Serial.println("Toque em qualquer quadrado para comecar. Comandos: d = sensores, c = recalibrar.");
}

void loop() {
  comandoSerial();
  int q = lerToques();
  if (q >= 0) tocar(q);
  uint32_t e = millis() - tEstado;
  switch (estado) {
    case CONTAGEM:  if (e >= 3000) iniciarFase(); break;
    case INTERVALO: if (e >= 2500) iniciarFase(); break;
    case FASE:      atualizarFase(); break;
    case FIM:       if (e >= 12000) mudar(VITRINE); break;
    default: break;
  }
  pintar();
  delay(10);
}
