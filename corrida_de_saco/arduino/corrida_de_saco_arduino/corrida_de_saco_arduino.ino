/*
  =============================================================================
   CORRIDA DE SACO 3D - placa do pulo (Lazer & Sport)
  =============================================================================
   A crianca pula DE VERDADE, dentro do saco, em cima de um tapete de contato.
   O Arduino sente cada pulo e manda para a TV Box (ou para o PC) como se fosse
   um TECLADO USB: cada pulo de verdade e um pulo do boneco na tela.
   Nao precisa instalar nada: o jogo ja entende essas teclas.

   No jogo: CONFIGURACAO > COMO A CRIANCA PULA > PULO DE VERDADE (TAPETE).
   Assim pular rapido nunca derruba e emendar um pulo no outro e PERFEITO.
   Sugestao para o tapete: DISTANCIA 40 m e DESVIOS DESLIGADOS (ou ligue os
   botoes de lado, abaixo).

   PLACA: precisa ter USB proprio (chip ATmega32U4):
     Arduino Leonardo, Arduino Micro ou Pro Micro 5 V / 16 MHz.
     (Uno e Nano NAO viram teclado.)
   No Arduino IDE: Ferramentas > Placa > "Arduino Leonardo" (serve para o
   Pro Micro 5 V tambem). Pro Micro de 3,3 V / 8 MHz: escolha a placa certa
   da SparkFun, senao o USB nao funciona.

   SENSOR DO PULO (escolha em MODO_TAPETE, logo abaixo):
     1 = TAPETE DE CONTATO: fecha o contato enquanto a crianca esta em cima
         (tapete de pressao / "tapete de seguranca" normalmente aberto, ou
         duas chapas finas separadas por espuma furada). O pulo e mandado
         quando a crianca SAI do chao: o boneco sobe junto com ela.
     0 = BOTAO GRANDE (cogumelo) ou pedal: manda quando aperta.
   Em todos: um fio no pino, o outro no GND. Nao precisa de resistor.
   Fio comprido ate o tapete? Use cabo par trancado e, se aparecer pulo
   fantasma, aumente FIRME_AR_MS.

   LIGACOES:
     tapete / botao de pulo ....... pino 2  -> tecla ESPACO
     botao ou tapete da ESQUERDA .. pino 3  -> seta para a esquerda (opcional)
     botao ou tapete da DIREITA ... pino 4  -> seta para a direita (opcional)
     moedeiro (pulso para o GND) .. pino 5  -> tecla F (1 ficha)
     botao de servico ............. pino 6  -> tecla F1 (configuracao)

   O LED da placa (pino 13 no Leonardo) acende enquanto a crianca esta no
   tapete e pisca a cada pulo mandado.

   AJUSTE FINO: ponha DEPURAR em 1, grave, abra o Monitor Serial (115200) e
   pule no tapete: aparece quanto tempo ficou no chao e no ar.
  =============================================================================
*/

#include <Keyboard.h>

// ============================== AJUSTES ======================================
#define MODO_TAPETE 1              // 1 = tapete de contato   0 = botao grande
#define DEPURAR 0                  // 1 = escreve no Monitor Serial o que leu

const uint8_t PINO_PULO = 2;
const uint8_t PINO_ESQ = 3;
const uint8_t PINO_DIR = 4;
const uint8_t PINO_FICHA = 5;
const uint8_t PINO_SERVICO = 6;

const uint8_t TECLA_PULO = ' ';
const uint8_t TECLA_ESQ = KEY_LEFT_ARROW;
const uint8_t TECLA_DIR = KEY_RIGHT_ARROW;
const uint8_t TECLA_FICHA = 'f';
const uint8_t TECLA_SERVICO = KEY_F1;
const uint8_t PULSOS_POR_FICHA = 1;  // moedeiro que manda 2 pulsos por moeda? ponha 2

// tapete
const uint16_t FIRME_CHAO_MS = 15;   // contato fechado por isso = pisou
const uint16_t FIRME_AR_MS = 25;     // contato aberto por isso = saiu do chao (o saco balancando nao conta)
const uint16_t NO_CHAO_MIN_MS = 60;  // precisa ter ficado no chao pelo menos isso antes de pular
const uint16_t ENTRE_PULOS_MS = 200; // no maximo 5 pulos por segundo
// botoes
const uint8_t FIRME_MS = 8;          // anti-repique
const uint8_t TECLA_APERTADA_MS = 30;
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
  uint32_t firmeDesde; // quando o estado firme mudou
};

struct Solta {
  uint8_t tecla;
  uint32_t quando;
  bool ativa;
};

Entrada pulo;
Entrada esq;
Entrada dir;
Entrada ficha;
Entrada servico;
uint32_t ultimoPulo = 0;
uint8_t pulsos = 0;
uint32_t ultimoPulso = 0;
Solta soltar[6];
uint32_t piscaAte = 0;

void prepara(Entrada &e, uint8_t pino) {
  e.pino = pino;
  pinMode(pino, INPUT_PULLUP);
  e.leitura = digitalRead(pino) == LOW;
  e.firme = e.leitura;
  e.desde = millis();
  e.firmeDesde = millis();
}

// atualiza o estado firme; devolve +1 quando fechou, -1 quando abriu, 0 nada
int8_t muda(Entrada &e, uint16_t firmeFechar, uint16_t firmeAbrir) {
  bool agora = digitalRead(e.pino) == LOW;
  uint32_t ag = millis();
  if (agora != e.leitura) {
    e.leitura = agora;
    e.desde = ag;
  }
  if (e.leitura != e.firme && ag - e.desde >= (e.leitura ? firmeFechar : firmeAbrir)) {
    e.firme = e.leitura;
    e.firmeDesde = e.desde;
    return e.firme ? 1 : -1;
  }
  return 0;
}

void aperta(uint8_t tecla) {
  Keyboard.press(tecla);
  for (uint8_t i = 0; i < 6; i++) {
    if (!soltar[i].ativa) {
      soltar[i].tecla = tecla;
      soltar[i].quando = millis() + TECLA_APERTADA_MS;
      soltar[i].ativa = true;
      piscaAte = millis() + 80;
      return;
    }
  }
  delay(5);
  Keyboard.release(tecla);
}

void cuidaDasTeclas() {
  uint32_t ag = millis();
  for (uint8_t i = 0; i < 6; i++) {
    if (soltar[i].ativa && (int32_t)(ag - soltar[i].quando) >= 0) {
      Keyboard.release(soltar[i].tecla);
      soltar[i].ativa = false;
    }
  }
  // LED: aceso no chao, apagado no ar, e uma piscada a cada pulo mandado
  bool aceso = pulo.firme;
  if (piscaAte != 0) {
    if ((int32_t)(ag - piscaAte) >= 0) piscaAte = 0;
    else aceso = !aceso;
  }
  digitalWrite(PINO_LED, aceso ? HIGH : LOW);
}

void mandaPulo() {
  uint32_t ag = millis();
  if (ag - ultimoPulo < ENTRE_PULOS_MS) return;
  ultimoPulo = ag;
  aperta(TECLA_PULO);
}

void setup() {
  pinMode(PINO_LED, OUTPUT);
  prepara(pulo, PINO_PULO);
  prepara(esq, PINO_ESQ);
  prepara(dir, PINO_DIR);
  prepara(ficha, PINO_FICHA);
  prepara(servico, PINO_SERVICO);
  for (uint8_t i = 0; i < 6; i++) soltar[i].ativa = false;
#if DEPURAR
  Serial.begin(115200);
#endif
  // espera a TV Box reconhecer o teclado e os sinais assentarem
  for (uint8_t i = 0; i < 6; i++) {
    digitalWrite(PINO_LED, i % 2);
    delay(250);
  }
  prepara(pulo, PINO_PULO);
  Keyboard.begin();
}

void loop() {
#if MODO_TAPETE
  // pisou: guarda a hora; saiu do chao: se ficou la de verdade, e um pulo
  int8_t m = muda(pulo, FIRME_CHAO_MS, FIRME_AR_MS);
  static uint32_t pisou = 0;
  if (m > 0) {
    pisou = pulo.firmeDesde;
#if DEPURAR
    Serial.print("pisou  (ar ");
    Serial.print(pisou - ultimoPulo);
    Serial.println(" ms desde o ultimo pulo)");
#endif
  } else if (m < 0) {
    uint32_t tempoChao = pulo.firmeDesde - pisou;
#if DEPURAR
    Serial.print("saiu do chao  (ficou ");
    Serial.print(tempoChao);
    Serial.println(" ms no chao)");
#endif
    if (tempoChao >= NO_CHAO_MIN_MS) mandaPulo();
  }
#else
  if (muda(pulo, FIRME_MS, FIRME_MS) > 0) mandaPulo();
#endif

  if (muda(esq, FIRME_MS, FIRME_MS) > 0) aperta(TECLA_ESQ);
  if (muda(dir, FIRME_MS, FIRME_MS) > 0) aperta(TECLA_DIR);

  // moedeiro: cada pulso fechado no GND e um pulso
  if (muda(ficha, 10, 10) > 0) {
    pulsos++;
    ultimoPulso = millis();
  }
  if (pulsos >= PULSOS_POR_FICHA) {
    pulsos = 0;
    aperta(TECLA_FICHA);
  }
  if (pulsos > 0 && millis() - ultimoPulso > 600) pulsos = 0;

  if (muda(servico, 20, 20) > 0) aperta(TECLA_SERVICO);

  cuidaDasTeclas();
}
