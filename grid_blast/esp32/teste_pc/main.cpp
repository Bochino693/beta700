// Testes do firmware da mesa no PC: compila o MESMO grid_blast_mesa.ino com
// I2C/MPR121 simulados e UDP de verdade.
//
//   g++ -std=gnu++17 -Iinc main.cpp -o teste_mesa
//   ./teste_mesa            -> testes do firmware (o programa faz papel de TV)
//   ./teste_mesa --e2e      -> mesa simulada para o Godot: rode junto com
//                              godot --path ../../godot -- --esp=127.0.0.1 --observar
#include "Arduino.h"
#include "WiFi.h"
#include "WiFiUdp.h"
#include "Wire.h"
#include "FastLED.h"

SerialSim Serial;
WiFiClass WiFi;
TwoWire Wire;
FastLEDSim FastLED;
int simForca[144];
bool simChipPresente[12] = { true, true, true, true, true, true, true, true, true, true, true, true };
void (*simInterrupcao)() = nullptr;
int simPinos[64];

#include "../grid_blast_mesa/grid_blast_mesa.ino"

int simCelula(int chip, int eletrodo) { return celulaDe(chip, eletrodo); }

#include <vector>
#include <map>

static int falhas = 0;
#define CHECA(c, msg) do { if (c) printf("   ok: %s\n", msg); else { printf("   ** FALHA: %s\n", msg); falhas++; } } while (0)

// ---- "TV" de teste ---------------------------------------------------------
struct TV {
  int fd;
  sockaddr_in mesa{};
  TV() {
    fd = socket(AF_INET, SOCK_DGRAM, 0);
    sockaddr_in a{}; a.sin_family = AF_INET; a.sin_port = htons(4299); a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    bind(fd, (sockaddr *)&a, sizeof a);
    fcntl(fd, F_SETFL, O_NONBLOCK);
    mesa.sin_family = AF_INET; mesa.sin_port = htons(PORTA_UDP); mesa.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  }
  void manda(const std::vector<uint8_t> &p) { sendto(fd, p.data(), p.size(), 0, (sockaddr *)&mesa, sizeof mesa); }
  std::vector<std::vector<uint8_t>> recebe() {
    std::vector<std::vector<uint8_t>> r;
    uint8_t b[2048];
    int n;
    while ((n = recv(fd, b, sizeof b, 0)) > 0) r.emplace_back(b, b + n);
    return r;
  }
};

static void rodar(int ms) {
  uint32_t fim = millis() + ms;
  while ((int32_t)(millis() - fim) < 0) { loop(); delay(1); }
}

static uint32_t u32(const std::vector<uint8_t> &p, int o) { uint32_t v; memcpy(&v, &p[o], 4); return v; }

// toques novos (seq > visto) de uma leva de pacotes
static std::vector<int> toquesNovos(const std::vector<std::vector<uint8_t>> &pk, uint32_t &visto) {
  std::vector<int> r;
  for (auto &p : pk) {
    if (p[0] != 'E') continue;
    uint32_t seq = u32(p, 5);
    int n = p[9];
    for (int k = 0; k < n; k++) {
      uint32_t s = seq - (n - 1 - k);
      if (s > visto) { r.push_back(p[10 + k]); visto = s; }
    }
  }
  return r;
}

static void soltarTudo() { memset(simForca, 0, sizeof simForca); }

static int testesFirmware() {
  printf("=== firmware da mesa ===\n");
  setup();
  CHECA(mascaraChips == 0x0FFF, "12 sensores MPR121 iniciados pelo multiplexador");
  CHECA(Wire.chip[3].reg[0x41] == LIMIAR_TOQUE && Wire.chip[3].reg[0x5E] == 0x8C, "limiar de toque e modo de varredura gravados no chip");
  CHECA(FastLED.segmentos == 4 && FastLED.total == 576, "576 LEDs em 4 saidas paralelas");
  bool usado[144] = {false};
  bool mapaOk = true;
  for (int k = 0; k < 12; k++)
    for (int e = 0; e < 12; e++) {
      int c = celulaDe(k, e);
      mapaOk = mapaOk && !usado[c] && chipDaCelula(c) == k && canalDoChip(k) == (c / 12) / 3;
      usado[c] = true;
    }
  CHECA(mapaOk, "12 chips x 12 eletrodos cobrem os 144 quadrados, 1 bloco 4x3 por chip, 1 canal por faixa");
  CHECA(celulaDe(4, 0) == 3 * 12 + 4 && celulaDe(4, 11) == 5 * 12 + 7, "chip 4 = faixa 1 (fileiras 3-5), colunas 4-7");

  TV tv;
  tv.manda({'P'});
  rodar(60);
  auto pk = tv.recebe();
  bool achouH = false;
  for (auto &p : pk)
    if (p[0] == 'H' && p.size() == 34) achouH = (p[9] | p[10] << 8) == 0x0FFF;
  CHECA(achouH, "responde a procura da TV com o batimento (34 bytes, 12 sensores)");

  // moedeiro: 3 pulsos (um deles com ruido logo depois) = 3 fichas
  CHECA(simInterrupcao != nullptr, "moedeiro ligado na interrupcao do GPIO33");
  tv.recebe();
  for (int i = 0; i < 3; i++) {
    simInterrupcao();
    if (i == 1) simInterrupcao();  // ruido: pulso duplicado em menos de 15 ms
    std::this_thread::sleep_for(std::chrono::milliseconds(25));
  }
  rodar(30);
  uint32_t fichas = 0;
  for (auto &p : tv.recebe())
    if (p[0] == 'H' && p.size() == 34) memcpy(&fichas, &p[30], 4);
  CHECA(fichas == 3, "3 fichas no moedeiro chegam na TV no batimento (o ruido nao conta)");

  uint32_t visto = 0;
  // dedo unico
  simForca[7 * 12 + 3] = 40;
  rodar(80);
  auto t1 = toquesNovos(tv.recebe(), visto);
  CHECA(t1.size() == 1 && t1[0] == 7 * 12 + 3, "dedo em x=3 y=7 gera 1 toque na celula certa");
  rodar(600);
  CHECA(toquesNovos(tv.recebe(), visto).empty(), "dedo parado nao repete o toque (so reenvia o mesmo numero)");
  soltarTudo();
  rodar(60);
  simForca[7 * 12 + 3] = 40;
  rodar(80);
  CHECA(toquesNovos(tv.recebe(), visto).size() == 1, "soltou e bateu de novo: novo toque");
  soltarTudo();
  rodar(60);

  // estado das maos chega rapido na TV (para a "mao no caminho" dos jogos)
  tv.recebe();
  simForca[2 * 12 + 9] = 40;
  rodar(60);
  bool viuMao = false;
  for (auto &p : tv.recebe())
    if (p[0] == 'H' && p.size() == 34) viuMao = viuMao || ((p[12 + (2 * 12 + 9) / 8] >> ((2 * 12 + 9) % 8)) & 1);
  CHECA(viuMao, "mao em cima chega na TV em menos de 60 ms (batimento na hora)");
  soltarTudo();
  rodar(60);
  tv.recebe();
  visto = seqToque;

  // modo de operacao vindo da TV
  tv.manda({'M', 1, 5, 0});
  rodar(30);
  CHECA(modoTV == 1 && fichasTV == 5 && moedeiroLiberado, "modo FICHA vindo da TV: moedeiro liberado, 5 fichas guardadas");
  tv.manda({'M', 0, 0, 0});
  rodar(30);
  CHECA(modoTV == 0 && !moedeiroLiberado, "modo LIVRE: moedeiro bloqueado (ninguem perde moeda)");

  // palma cobrindo 3x3, mais forte no centro (5,5)
  for (int dy = -1; dy <= 1; dy++)
    for (int dx = -1; dx <= 1; dx++) simForca[(5 + dy) * 12 + 5 + dx] = (dx == 0 && dy == 0) ? 45 : 20;
  rodar(100);
  auto t2 = toquesNovos(tv.recebe(), visto);
  CHECA(t2.size() == 1 && t2[0] == 5 * 12 + 5, "palma em 9 quadrados: 1 toque so, no de sinal mais forte");
  // a mao sai devagar: o centro solta primeiro, os vizinhos ainda encostados nao viram toque
  simForca[5 * 12 + 5] = 0;
  rodar(100);
  CHECA(toquesNovos(tv.recebe(), visto).empty(), "mao saindo torta nao gera toque fantasma");
  soltarTudo();
  rodar(60);

  // dois jogadores ao mesmo tempo, longe um do outro
  simForca[0 * 12 + 1] = 30;
  simForca[11 * 12 + 10] = 30;
  rodar(80);
  auto t3 = toquesNovos(tv.recebe(), visto);
  CHECA(t3.size() == 2, "dois dedos longe um do outro: 2 toques");
  soltarTudo();
  rodar(60);

  // toque leve abaixo do limiar nao conta
  simForca[2 * 12 + 2] = LIMIAR_TOQUE - 2;
  rodar(80);
  CHECA(toquesNovos(tv.recebe(), visto).empty(), "encostar fraco (abaixo do limiar) nao conta");
  soltarTudo();

  // pacote perdido: a TV pede de novo? nao - a mesa reenvia sozinha por 0,5 s
  simForca[4 * 12 + 4] = 35;
  rodar(30);
  int reenvios = 0;
  rodar(300);
  for (auto &p : tv.recebe())
    if (p[0] == 'E') reenvios++;
  CHECA(reenvios >= 4, "toque e reenviado varias vezes (Wi-Fi pode perder pacote)");
  soltarTudo();
  rodar(60);
  visto = seqToque;

  // quadro de cores da TV -> LEDs
  std::vector<uint8_t> q(TAM_QUADRO, 0);
  q[0] = 'L'; q[1] = 200;
  int cel = 3 * 12 + 2;  // x=2 y=3
  q[2 + 3 * cel] = 10; q[3 + 3 * cel] = 20; q[4 + 3 * cel] = 30;
  tv.manda(q);
  rodar(40);
  CRGB k(10, 20, 30);
  bool ok = leds[indiceLed(4, 6)] == k && leds[indiceLed(5, 6)] == k && leds[indiceLed(4, 7)] == k && leds[indiceLed(5, 7)] == k;
  CHECA(ok, "quadrado x=2 y=3 acende os seus 4 LEDs (2x2)");
  CHECA(indiceLed(0, 1) == 47 && indiceLed(23, 1) == 24, "fita em zigue-zague: a fileira 1 volta da direita para a esquerda");
  CHECA(FastLED.brilho == 200, "brilho vem da TV");

  // sensor que cai e volta
  simChipPresente[4] = false;
  rodar(60);
  CHECA(!(mascaraChips & (1 << 4)), "chip 4 desligado: a mesa percebe");
  simChipPresente[4] = true;
  rodar(3200);
  CHECA(mascaraChips == 0x0FFF, "chip 4 religado: volta sozinho em ate 3 s");

  // modo local (sem quadros da TV)
  rodar(2200);
  simForca[6 * 12 + 6] = 40;
  rodar(60);
  CRGB c = corQuadrado[6 * 12 + 6];
  CHECA(c.r > 100 && c.g > 100 && c.b > 100, "sem TV: quadrado tocado acende branco (teste de montagem)");
  soltarTudo();
  printf("   (%ld transacoes I2C, %ld quadros de LED mostrados)\n", Wire.transacoes, FastLED.shows);
  return falhas;
}

// ---- ponta a ponta com o Godot --------------------------------------------
struct Dedo { uint32_t em; int cel; };

static int e2e() {
  printf("=== mesa simulada para o Godot (ponta a ponta) ===\n");
  setup();
  uint32_t t0 = 0;
  long quadros = 0;
  uint32_t ultimoQuadro = 0;
  std::vector<Dedo> soltar;
  int fase = 0, toques_jogo = 0;
  bool viuMenu = false, viuPintado = false;
  uint32_t limite = millis() + 60000;
  std::mt19937 rng(7);
  int ultimoToqueJogo = -1;
  while ((int32_t)(millis() - limite) < 0) {
    loop();
    if (ultimoQuadroMs != ultimoQuadro) { ultimoQuadro = ultimoQuadroMs; quadros++; if (!t0) t0 = millis(); }
    uint32_t agora = millis();
    for (size_t i = 0; i < soltar.size();) {
      if ((int32_t)(agora - soltar[i].em) >= 0) { simForca[soltar[i].cel] = 0; soltar.erase(soltar.begin() + i); }
      else i++;
    }
    auto bate = [&](int c) { simForca[c] = 40; soltar.push_back({agora + 90, c}); };
    if (t0) {
      uint32_t e = agora - t0;
      if (fase == 0 && e > 1000) { bate(50); fase = 1; }                    // acorda a vitrine
      else if (fase == 1 && e > 2000) { bate(3 * 12 + 5); fase = 2; }       // faixa 2: 2 jogadores
      else if (fase == 2 && e > 2700) {
        // menu de jogos na mesa: o "1" da faixa 1 e rosa, lido de baixo (celula x=2, y=6)
        CRGB k = corQuadrado[6 * 12 + 2];
        viuMenu = k.r > 200 && k.b > 120 && k.g < 110;
        printf("   cor do numero 1 na mesa: (%d,%d,%d)\n", k.r, k.g, k.b);
        bate(3 * 12 + 1); fase = 3;                                           // faixa 1: territorio
      } else if (fase == 3 && e > 7000) fase = 4;                           // fim da contagem
      else if (fase == 4 && e % 150 < 5 && soltar.empty()) {
        if (ultimoToqueJogo >= 0) {
          CRGB k = corQuadrado[ultimoToqueJogo];
          if (k.r + k.g + k.b > 300) viuPintado = true;
        }
        int c = rng() % 144;
        bate(c); ultimoToqueJogo = c; toques_jogo++;
      }
    }
    delay(1);
    if (fase == 4 && quadros > 0 && (int32_t)(millis() - ultimoQuadroMs) > 3000) break;  // Godot fechou
  }
  double seg = (ultimoQuadroMs - t0) / 1000.0;
  printf("   quadros recebidos do Godot: %ld em %.1f s (%.0f por segundo)\n", quadros, seg, quadros / (seg > 0 ? seg : 1));
  printf("   toques de jogo mandados: %d (total na mesa: %u)\n", toques_jogo, seqToque);
  CHECA(quadros / (seg > 0 ? seg : 1) > 25, "Godot manda as cores da mesa a cada quadro (mais de 25/s)");
  CHECA(viuMenu, "a mesa mostrou o menu de jogos que o Godot desenhou");
  CHECA(viuPintado, "quadrado tocado acendeu na mesa (toque ida e volta pelo Wi-Fi)");
  return falhas;
}

int main(int argc, char **argv) {
  bool modoE2E = argc > 1 && std::string(argv[1]) == "--e2e";
  int f = modoE2E ? e2e() : testesFirmware();
  printf("\n%s (%d falhas)\n", f ? "TESTES FALHARAM" : "TODOS OS TESTES PASSARAM", f);
  return f ? 1 : 0;
}
