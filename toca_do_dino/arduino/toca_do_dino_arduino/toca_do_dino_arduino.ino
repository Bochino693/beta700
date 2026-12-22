/*
  =============================================================================
   TOCA DO DINO - placa das tocas (Lazer & Sport)
  =============================================================================
   O Arduino le as batidas do martelo nas tocas de verdade, o moedeiro e o
   botao de servico, e manda tudo para a TV Box (ou para o PC) como se fosse
   um TECLADO USB. Nao precisa instalar nada: o jogo ja entende essas teclas.

   PLACA: precisa ter USB proprio (chip ATmega32U4):
     Arduino Leonardo, Arduino Micro ou Pro Micro 5 V / 16 MHz.
     (Uno e Nano NAO viram teclado.)
   No Arduino IDE: Ferramentas > Placa > "Arduino Leonardo" (serve para o
   Pro Micro 5 V tambem). Pro Micro de 3,3 V / 8 MHz: escolha a placa certa
   da SparkFun, senao o USB nao funciona.

   SENSOR DE CADA TOCA (escolha em USAR_PIEZO, logo abaixo):
     0 = BOTAO: botao arcade, micro chave ou contato embaixo da tampa da toca.
         Um fio no pino, o outro no GND. Nao precisa de resistor.
     1 = PIEZO: disco piezo colado embaixo da tampa (sente a martelada).
         Piezo: fio vermelho no pino, preto no GND, e um resistor de 1 MOhm
         entre o pino e o GND (ao lado do piezo). Se quiser proteger mais,
         um diodo zener de 5,1 V no mesmo lugar do resistor.

   LIGACOES (ordem das tocas = ordem de leitura da tela: de cima para baixo,
   da esquerda para a direita; com 5 tocas, da esquerda para a direita):

     toca    tecla   BOTAO (USAR_PIEZO 0)   PIEZO (USAR_PIEZO 1)
      1        Q          pino 2                 A0
      2        W          pino 3                 A1
      3        E          pino 4                 A2
      4        A          pino 5                 A3
      5        S          pino 6                 pino 4  (A6)
      6        D          pino 7                 pino 6  (A7)
      7        Z          pino 8                 pino 8  (A8)
      8        X          pino 9                 pino 9  (A9)
      9        C          pino 10                pino 10 (A10)

     moedeiro (pulso para o GND) ...... pino 0 (RX)  -> tecla F (1 ficha)
     botao de servico ................. pino 1 (TX)  -> tecla F1 (configuracao)

   O LED da placa (pino 13 no Leonardo) pisca a cada batida.

   AJUSTE FINO: ponha DEPURAR em 1, grave, abra o Monitor Serial (115200) e
   bata nas tocas: aparece a forca de cada batida. LIMIAR fica um pouco
   abaixo das batidas mais fracas que devem valer.
  =============================================================================
*/

#include <Keyboard.h>

// ============================== AJUSTES ======================================
#define USAR_PIEZO 0              // 0 = botoes / micro chaves   1 = piezos
#define DEPURAR 0                 // 1 = escreve no Monitor Serial o que leu

const uint8_t QTD_TOCAS = 9;      // quantas tocas a maquina tem (5, 6 ou 9)

#if USAR_PIEZO
const uint8_t PINO_TOCA[9] = {A0, A1, A2, A3, A6, A7, A8, A9, A10};
#else
const uint8_t PINO_TOCA[9] = {2, 3, 4, 5, 6, 7, 8, 9, 10};
#endif
const uint8_t TECLA_TOCA[9] = {'q', 'w', 'e', 'a', 's', 'd', 'z', 'x', 'c'};

const uint8_t PINO_FICHA = 0;
const uint8_t PINO_SERVICO = 1;
const uint8_t TECLA_FICHA = 'f';
const uint8_t TECLA_SERVICO = KEY_F1;
const uint8_t PULSOS_POR_FICHA = 1;   // moedeiro que manda 2 pulsos por moeda? ponha 2

// piezo
const int LIMIAR = 140;               // 0 a 1023: suba se disparar sozinho, desca se nao pegar
const uint16_t JANELA_PICO_US = 3000; // depois da batida escuta todas e fica com a mais forte
// botao
const uint8_t FIRME_MS = 5;           // anti-repique: o contato fica firme por esse tempo
// as duas
const uint16_t ESPERA_MESMA_MS = 140; // a mesma toca nao conta duas vezes antes disso
const uint16_t ESPERA_OUTRA_MS = 35;  // tremida que passa para a toca vizinha nao conta
const uint8_t TECLA_APERTADA_MS = 30; // quanto tempo a "tecla" fica apertada
// =============================================================================

#ifdef LED_BUILTIN
const uint8_t PINO_LED = LED_BUILTIN;
#else
const uint8_t PINO_LED = 13;
#endif

struct Entrada {
  uint8_t pino;
  bool leitura;        // o que o pino mostra agora (true = fechado no GND)
  bool firme;          // depois do anti-repique
  uint32_t desde;      // quando a leitura mudou
};

struct Solta {
  uint8_t tecla;
  uint32_t quando;
  bool ativa;
};

Entrada toca[9];
Entrada ficha;
Entrada servico;
uint32_t ultimaDaToca[9];
uint32_t ultimaBatida = 0;
uint8_t pulsos = 0;
uint32_t ultimoPulso = 0;
Solta soltar[8];
uint32_t ledAte = 0;

void prepara(Entrada &e, uint8_t pino) {
  e.pino = pino;
  pinMode(pino, INPUT_PULLUP);
  e.leitura = false;
  e.firme = false;
  e.desde = millis();
}

// true no momento em que o contato fecha (ja sem repique)
bool fechou(Entrada &e, uint8_t firmeMs) {
  bool agora = digitalRead(e.pino) == LOW;
  uint32_t ag = millis();
  if (agora != e.leitura) {
    e.leitura = agora;
    e.desde = ag;
  }
  if (e.leitura != e.firme && ag - e.desde >= firmeMs) {
    e.firme = e.leitura;
    return e.firme;
  }
  return false;
}

void aperta(uint8_t tecla) {
  Keyboard.press(tecla);
  for (uint8_t i = 0; i < 8; i++) {
    if (!soltar[i].ativa) {
      soltar[i].tecla = tecla;
      soltar[i].quando = millis() + TECLA_APERTADA_MS;
      soltar[i].ativa = true;
      digitalWrite(PINO_LED, HIGH);
      ledAte = millis() + 60;
      return;
    }
  }
  delay(5);                 // sem vaga (nao deve acontecer): solta logo
  Keyboard.release(tecla);
}

void cuidaDasTeclas() {
  uint32_t ag = millis();
  for (uint8_t i = 0; i < 8; i++) {
    if (soltar[i].ativa && (int32_t)(ag - soltar[i].quando) >= 0) {
      Keyboard.release(soltar[i].tecla);
      soltar[i].ativa = false;
    }
  }
  if (ledAte != 0 && (int32_t)(ag - ledAte) >= 0) {
    digitalWrite(PINO_LED, LOW);
    ledAte = 0;
  }
}

void bateu(uint8_t i, int forca) {
  uint32_t ag = millis();
  if (ag - ultimaDaToca[i] < ESPERA_MESMA_MS) return;
  if (ag - ultimaBatida < ESPERA_OUTRA_MS) return;
  ultimaDaToca[i] = ag;
  ultimaBatida = ag;
  aperta(TECLA_TOCA[i]);
#if DEPURAR
  Serial.print("toca ");
  Serial.print(i + 1);
  Serial.print("  forca ");
  Serial.println(forca);
#else
  (void)forca;
#endif
}

#if USAR_PIEZO
int lePiezo(uint8_t pino) {
  analogRead(pino);         // a primeira leitura depois de trocar de pino sai torta
  return analogRead(pino);
}

void lePiezos() {
  if (millis() - ultimaBatida < ESPERA_OUTRA_MS) return;
  bool alguma = false;
  for (uint8_t i = 0; i < QTD_TOCAS; i++) {
    if (lePiezo(PINO_TOCA[i]) > LIMIAR) {
      alguma = true;
      break;
    }
  }
  if (!alguma) return;
  // a martelada treme a mesa toda: escuta um pouquinho e fica com a mais forte
  int pico[9] = {0, 0, 0, 0, 0, 0, 0, 0, 0};
  uint32_t t0 = micros();
  while (micros() - t0 < JANELA_PICO_US) {
    for (uint8_t i = 0; i < QTD_TOCAS; i++) {
      int v = lePiezo(PINO_TOCA[i]);
      if (v > pico[i]) pico[i] = v;
    }
  }
  int8_t melhor = -1;
  int forte = LIMIAR;
  for (uint8_t i = 0; i < QTD_TOCAS; i++) {
    if (pico[i] > forte) {
      forte = pico[i];
      melhor = i;
    }
  }
  if (melhor >= 0) bateu(melhor, forte);
}
#endif

void setup() {
  pinMode(PINO_LED, OUTPUT);
  for (uint8_t i = 0; i < QTD_TOCAS; i++) {
#if USAR_PIEZO
    pinMode(PINO_TOCA[i], INPUT);
    toca[i].pino = PINO_TOCA[i];
#else
    prepara(toca[i], PINO_TOCA[i]);
#endif
    ultimaDaToca[i] = 0;
  }
  prepara(ficha, PINO_FICHA);
  prepara(servico, PINO_SERVICO);
  for (uint8_t i = 0; i < 8; i++) soltar[i].ativa = false;
#if DEPURAR
  Serial.begin(115200);
#endif
  // espera a TV Box reconhecer o teclado e os sinais assentarem
  for (uint8_t i = 0; i < 6; i++) {
    digitalWrite(PINO_LED, i % 2);
    delay(250);
  }
  digitalWrite(PINO_LED, LOW);
  Keyboard.begin();
}

void loop() {
#if USAR_PIEZO
  lePiezos();
#else
  for (uint8_t i = 0; i < QTD_TOCAS; i++) {
    if (fechou(toca[i], FIRME_MS)) bateu(i, 1023);
  }
#endif

  // moedeiro: cada pulso fechado no GND e um pulso
  if (fechou(ficha, 10)) {
    pulsos++;
    ultimoPulso = millis();
  }
  if (pulsos >= PULSOS_POR_FICHA) {
    pulsos = 0;
    aperta(TECLA_FICHA);
#if DEPURAR
    Serial.println("ficha");
#endif
  }
  if (pulsos > 0 && millis() - ultimoPulso > 600) pulsos = 0;   // pulso solto perdido

  if (fechou(servico, 20)) {
    aperta(TECLA_SERVICO);
#if DEPURAR
    Serial.println("servico");
#endif
  }

  cuidaDasTeclas();
}
