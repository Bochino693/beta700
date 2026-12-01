// Simulador de mesa: roda o .ino real no PC, com "robos" apertando os
// ladrilhos pela matriz de botoes (passa pela varredura + debounce).
#include "Arduino.h"
#include "FastLED.h"
#include "Wire.h"
#include "LiquidCrystal_I2C.h"
#include "EEPROM.h"
#include <vector>
#include <cassert>

uint64_t g_us = 0;
int g_tom = 0;
int g_numLeds = 0;
SerialSim Serial;
FastLEDSim FastLED;
WireSim Wire;
EEPROMSim EEPROM;
void simShowHook() { g_us += (uint64_t)g_numLeds * 30; }

#ifndef SKETCH
#define SKETCH "../arena_neon/arena_neon.ino"
#endif
#include SKETCH

static uint8_t modoPino[80], nivelPino[80];
static uint32_t soltaEm[NUM_LADRILHOS];
void pinMode(uint8_t p, uint8_t m) { modoPino[p] = m; if (m == INPUT_PULLUP) nivelPino[p] = HIGH; }
void digitalWrite(uint8_t p, uint8_t v) { nivelPino[p] = v; }
int digitalRead(uint8_t p) {
  int c = -1;
  for (int i = 0; i < COLUNAS; i++) if (PINOS_COLUNA[i] == p) c = i;
  if (c < 0) return nivelPino[p];
  for (int l = 0; l < LINHAS; l++) {
    uint8_t rp = PINOS_LINHA[l];
    if (modoPino[rp] == OUTPUT && nivelPino[rp] == LOW && millis() < soltaEm[idx(c, l)]) return LOW;
  }
  return HIGH;
}
static uint32_t ultimaSoltura[NUM_LADRILHOS];
static long toquesFisicos = 0;
bool apertar(uint8_t t, uint32_t dur = 70) {
  uint32_t m = millis();
  if (m < soltaEm[t] || m - ultimaSoltura[t] < 60) return false;  // dedo ainda la
  soltaEm[t] = m + dur; ultimaSoltura[t] = m + dur; toquesFisicos++;
  return true;
}

static int rnd(int n) { return rand() % n; }
static uint32_t botLivre[4];
static const int REACAO[4] = { 330, 420, 520, 380 };  // ms medios por jogador

// chance de agir proporcional ao tempo que passou (independe da velocidade do loop)
static double g_dtBot = 1;
static bool sorte(double mediaMs) { return (double)rand() / RAND_MAX < g_dtBot / mediaMs; }
static uint64_t ultimoBot = 0;
void botJogo() {
  uint32_t m = millis();
  g_dtBot = ultimoBot ? (g_us - ultimoBot) / 1000.0 : 1;
  ultimoBot = g_us;
  if (modo == M_CORES || modo == M_DOMINIO) {
    for (uint8_t t = 0; t < NUM_LADRILHOS; t++) {
      if (alvo[t].tipo == A_NADA) continue;
      int p = alvo[t].dono;
      if (modo == M_DOMINIO) {  // um humano do time aperta
        if (!timeHumano[p]) continue;
        p = ativo[p] ? p : p + 2;
      }
      if (!ativo[p] || m < botLivre[p]) continue;
      if (sorte(REACAO[p]) && apertar(t)) botLivre[p] = m + 180;
    }
  } else if (modo == M_METEOROS) {
    for (int i = 0; i < MAX_METEOROS; i++) {
      Meteoro &x = met[i];
      if (!x.ativo || m < botLivre[x.dono]) continue;
      int chance = x.tipo == A_BOMBA ? REACAO[x.dono] * 12 : REACAO[x.dono];
      if (sorte(chance) && apertar(idx(x.col, x.lin))) botLivre[x.dono] = m + 180;
    }
  } else if (memFase == 1) {
    for (int p = 0; p < 4; p++) {
      if (!ativo[p] || memSit[p] != 0 || m < botLivre[p]) continue;
      uint8_t t = rnd(100) < 93 ? memSeq[p][memPos[p]] : sortearLadrilho(daZona, p);
      if (apertar(t)) botLivre[p] = m + 300 + rnd(250);
    }
  }
  // de vez em quando alguem bate num ladrilho vazio
  if (sorte(3000)) apertar(rnd(NUM_LADRILHOS));
}

const char *NOME_EST[] = { "ATRACAO", "MENU", "LOBBY", "CONTAGEM", "JOGO", "FIM", "TESTE" };

void imprimeLcd(const char *titulo) {
  printf("   +--------------------+  %s (t=%.1fs)\n", titulo, millis() / 1000.0);
  for (int l = 0; l < 4; l++) printf("   |%.20s|\n", lcds[0]->buf[l]);
  printf("   +--------------------+\n");
}

char letra(const CRGB &c) {
  int s = c.r + c.g + c.b;
  if (s < 30) return '.';
  bool forte = s > 300;
  if (c.r > 200 && c.g > 200 && c.b > 200) return '#';
  if (c.r > c.g * 2 && c.r > c.b * 2) return forte ? 'R' : 'r';
  if (c.g > c.r * 2 && c.g > c.b * 2) return forte ? 'G' : 'g';
  if (c.b > c.r && c.b > c.g) return c.r > 80 ? (forte ? 'M' : 'm') : (forte ? 'B' : 'b');
  if (c.r > 150 && c.g > 80) return forte ? 'Y' : 'y';
  return '+';
}
void imprimeMesa(const char *titulo) {
  printf("   %s  (lado B em cima, lado A embaixo)\n", titulo);
  for (int l = LINHAS - 1; l >= 0; l--) {
    printf("   ");
    for (int c = 0; c < COLUNAS; c++) printf("%c ", letra(tela[idx(c, l)]));
    printf("\n");
  }
}

void rodar(uint32_t ms) {
  uint64_t fim = g_us + (uint64_t)ms * 1000;
  while (g_us < fim) { loop(); g_us += 600; }
}
void rodarAte(Estado e, uint32_t limiteMs, bool comBot) {
  uint64_t fim = g_us + (uint64_t)limiteMs * 1000;
  while (estado != e && g_us < fim) { loop(); g_us += 600; if (comBot && estado == E_JOGO) botJogo(); }
  if (estado != e) { printf("FALHA: esperava %s, esta em %s\n", NOME_EST[e], NOME_EST[estado]); exit(1); }
}

struct Cenario { uint8_t modo; std::vector<int> jog; };
int falhas = 0;
#define CHECA(cond, msg) do { if (!(cond)) { printf("   ** FALHA: %s\n", msg); falhas++; } else printf("   ok: %s\n", msg); } while (0)

int main() {
  srand(1234);
  setup();
  rodar(1500);
  CHECA(nLcds == 2, "dois LCDs encontrados (0x27 e 0x3F)");
  imprimeLcd("vitrine");

  // ---- modo teste pela serial
  for (char ch : std::string("t\n")) Serial.in.push_back(ch);
  rodar(400);
  CHECA(estado == E_TESTE, "comando 't' entra no modo teste");
  apertar(idx(3, 2), 120);
  rodar(300);
  CHECA(testeUltimo == idx(3, 2), "teste: toque fisico na C3 L2 detectado");
  for (char ch : std::string("5 6\n")) Serial.in.push_back(ch);
  rodar(300);
  CHECA(testeUltimo == idx(5, 6), "teste: toque simulado '5 6' pela serial");
  rodar(200);
  imprimeLcd("modo teste");
  for (char ch : std::string("t\n")) Serial.in.push_back(ch);
  rodar(400);
  CHECA(estado == E_ATRACAO, "'t' de novo volta para a vitrine");

  // ---- regra de reconquista do DOMINIO
  for (int l = 0; l < LINHAS; l++) fronteira[l] = MEIO_C;
  fronteira[0] = 0;        // linha 0 toda VERDE
  fronteira[1] = COLUNAS;  // linha 1 toda VERMELHA
  CHECA(livreNaFrente(idx(0, 0), 0), "VERM pode reconquistar linha perdida pela borda (C0)");
  CHECA(!livreNaFrente(idx(1, 0), 0), "...mas so na borda");
  CHECA(livreNaFrente(idx(COLUNAS - 1, 1), 1), "VERDE pode reconquistar pela borda (ultima coluna)");
  bool nenhum = true;
  for (int c = 0; c < COLUNAS; c++) nenhum &= !livreNaFrente(idx(c, 1), 0) && !livreNaFrente(idx(c, 0), 1);
  CHECA(nenhum, "linha toda conquistada nao gera alvo inutil para o dono");
  empurrar(0, 0);
  CHECA(fronteira[0] == 1 && timeDe(idx(0, 0)) == 0, "acertar o alvo de reconquista devolve a casa");
  for (int l = 0; l < LINHAS; l++) fronteira[l] = MEIO_C;

  std::vector<Cenario> cen = {
    { M_CORES, { 0, 1, 2, 3 } }, { M_DOMINIO, { 0, 1 } }, { M_DOMINIO, { 2 } }, { M_METEOROS, { 0, 3 } },
    { M_MEMORIA, { 1, 2 } },     { M_METEOROS, { 1 } },   { M_CORES, { 2 } },  { M_MEMORIA, { 0, 1, 2, 3 } },
    { M_DOMINIO, { 0, 1, 2, 3 } },
  };

  for (size_t k = 0; k < cen.size(); k++) {
    Cenario &c = cen[k];
    printf("\n=== Cenario %zu: %s com", k + 1, NOME_MODO[c.modo]);
    for (int p : c.jog) printf(" P%d", p + 1);
    printf(" ===\n");
    if (estado == E_ATRACAO) { rodar(500); apertar(idx(rnd(COLUNAS), rnd(LINHAS))); rodarAte(E_MENU, 3000, false); }
    rodar(700);
    if (k == 0) { imprimeMesa("menu"); imprimeLcd("menu"); }
    apertar(idx(c.modo * (COLUNAS / 4) + 1, 3));
    rodarAte(E_LOBBY, 3000, false);
    CHECA(modo == c.modo, "faixa do menu escolhe o modo certo");
    CHECA(numAtivos() == 0, "escolher o modo nao inscreve ninguem");
    rodar(600);
    for (int p : c.jog) {
      int col = (p & 1) ? COLUNAS - 2 : 1, lin = (p >= 2) ? LINHAS - 2 : 1;
      apertar(idx(col, lin));
      rodar(700);
    }
    if (k == 0) { imprimeMesa("lobby"); imprimeLcd("lobby"); }
    rodarAte(E_CONTAGEM, 6000, false);
    bool certos = true;
    for (int p = 0; p < 4; p++) {
      bool quer = false;
      for (int q : c.jog) quer |= q == p;
      certos &= ativo[p] == quer;
    }
    CHECA(certos, "jogadores inscritos = os que tocaram a propria area");
    rodar(1500);
    if (k == 0) imprimeMesa("contagem (3-2-1)");
    rodarAte(E_JOGO, 3000, false);
    uint32_t t0 = millis();
    long toques0 = toquesFisicos;
    rodar(1);
    uint64_t meio = g_us + (uint64_t)(duracaoJogo / 2) * 1000;
    while (g_us < meio && estado == E_JOGO) { loop(); g_us += 600; botJogo(); }
    if (estado == E_JOGO) {
      char tit[40];
      snprintf(tit, sizeof tit, "%s no meio", NOME_MODO[c.modo]);
      imprimeMesa(tit);
      imprimeLcd(tit);
    }
    rodarAte(E_FIM, duracaoJogo + 5000, true);
    printf("   partida durou %.1fs, %ld toques fisicos\n", (millis() - t0) / 1000.0, toquesFisicos - toques0);
    rodar(900);
    imprimeLcd("fim");
    if (c.modo == M_DOMINIO) {
      uint8_t ter = contarTerritorio(0);
      printf("   territorio final: VERM %u x %u VERDE\n", ter, NUM_LADRILHOS - ter);
      CHECA(ter != NUM_LADRILHOS / 2 || timeVencedor == 2, "fronteira se moveu");
    } else {
      bool todos = true;
      for (int p : c.jog) { printf("   P%d: %d pontos\n", p + 1, pontos[p]); todos &= pontos[p] > 0; }
      CHECA(todos, "todos os jogadores pontuaram");
      CHECA(nRanking == c.jog.size() && (nRanking < 2 || pontos[ranking[0]] >= pontos[ranking[1]]), "ranking ordenado");
    }
    if (c.modo == M_MEMORIA) printf("   rodadas de memoria: %u\n", memRodada);
    if (k % 2 == 0) {
      rodar(3000);
      apertar(idx(2, 2));  // jogar de novo direto pelo fim
      rodarAte(E_MENU, 3000, false);
    } else {
      rodarAte(E_ATRACAO, TEMPO_FIM_MS + 2000, false);
    }
  }

  printf("\nRecordes na EEPROM:");
  Salvo s2;
  EEPROM.get(0, s2);
  for (int m = 0; m < 4; m++) printf(" %s=%u", NOME_MODO[m], s2.recorde[m]);
  printf("\nCaracteres enviados ao LCD: %ld\n", lcds[0]->escritas);
  CHECA(memcmp(lcds[0]->buf, lcds[1]->buf, sizeof lcds[0]->buf) == 0, "os dois placares mostram o mesmo conteudo");
  printf("Saida serial:\n%s", Serial.out.c_str());
  printf("\n%s (%d falhas)\n", falhas ? "TESTES FALHARAM" : "TODOS OS TESTES PASSARAM", falhas);
  return falhas ? 1 : 0;
}
