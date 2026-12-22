/*
  =============================================================================
   CORRIDA DE SACO 3D - placa do pulo (Lazer & Sport)
  =============================================================================
   A crianca pula DE VERDADE, dentro do saco, em cima de um tapete de contato.
   O Arduino sente cada pulo e passa para a TV Box (ou para o PC): cada pulo
   de verdade e um pulo do boneco na tela. O jogo nao precisa de nada
   instalado.

   No jogo: CONFIGURACAO > COMO A CRIANCA PULA > PULO DE VERDADE (TAPETE).
   Assim pular rapido nunca derruba e emendar um pulo no outro e PERFEITO.
   Sugestao para o tapete: DISTANCIA 40 m e DESVIOS DESLIGADOS (ou ligue os
   botoes de lado, abaixo).

   PLACA (o programa percebe sozinho qual e):
     ARDUINO NANO: nao consegue virar teclado USB. Ele "aperta" um botao de
       um ENCODER USB de fliperama (zero delay, o mesmo dos botoes arcade):
       a saida do Nano puxa a entrada do encoder para o GND por um instante,
       igual a um botao. A TV Box ve o encoder como controle, e no jogo
       QUALQUER botao do controle pula (nao precisa aprender).
     ARDUINO LEONARDO / PRO MICRO: viram teclado USB sozinhos (sem encoder)
       e mandam Espaco, setas, F (ficha) e F1 (servico).
   No Arduino IDE: Ferramentas > Placa > "Arduino Nano" (ATmega328P; se der
   erro ao gravar, tente Processador "ATmega328P (Old Bootloader)").

   SENSOR DO PULO (escolha em MODO_TAPETE, logo abaixo):
     1 = TAPETE DE CONTATO: fecha o contato enquanto a crianca esta em cima
         (tapete de pressao / "tapete de seguranca" normalmente aberto, ou
         duas chapas finas separadas por espuma furada). O pulo e mandado
         quando a crianca SAI do chao: o boneco sobe junto com ela.
     0 = BOTAO GRANDE (cogumelo) ou pedal: manda quando aperta.
   Sensor: um fio no pino, o outro no GND. Nao precisa de resistor.
   Fio comprido ate o tapete? Use cabo par trancado e, se aparecer pulo
   fantasma, aumente FIRME_AR_MS.

   LIGACOES NO NANO:
     tapete / botao de pulo ............ D2  ->  saida D6 -> um botao do encoder
     tapete ou botao da ESQUERDA (opc.)  D3  ->  saida D7 -> ESQUERDA do manche no encoder
     tapete ou botao da DIREITA (opc.) . D4  ->  saida D8 -> DIREITA do manche no encoder
     GND do Nano no GND do encoder (OBRIGATORIO, senao nao aperta).
     Moedeiro e botao de servico: direto no encoder (nao passam pelo Nano).
     Energia: cabo USB do Nano numa porta USB da TV Box ou num carregador.
     Com optoacoplador (PC817) em cada saida, ponha COM_OPTO em 1 (abaixo).
   ESQUERDA/DIREITA no conector do manche do encoder ja valem como lados no
   jogo; ligou em botoes comuns? Use APRENDER BOTOES no menu do jogo.

   LIGACOES NO LEONARDO / PRO MICRO (vira teclado, nao precisa de encoder):
     pulo: pino 2 -> Espaco | esquerda: 3 -> seta | direita: 4 -> seta
     moedeiro: pino 5 -> F | servico: pino 6 -> F1

   O LED da placa (D13) acende enquanto a crianca esta no tapete e pisca a
   cada pulo mandado.

   AJUSTE FINO: ponha DEPURAR em 1, grave, abra o Monitor Serial (115200) e
   pule no tapete: aparece quanto tempo ficou no chao.
  =============================================================================
*/

// ============================== AJUSTES ======================================
#define MODO_TAPETE 1              // 1 = tapete de contato   0 = botao grande
#define COM_OPTO 0                 // 1 = cada saida passa por um optoacoplador (so no Nano)
#define DEPURAR 0                  // 1 = escreve no Monitor Serial o que leu

const uint8_t PINO_PULO = 2;
const uint8_t PINO_ESQ = 3;
const uint8_t PINO_DIR = 4;

// tapete
const uint16_t FIRME_CHAO_MS = 15;   // contato fechado por isso = pisou
const uint16_t FIRME_AR_MS = 25;     // contato aberto por isso = saiu do chao (o saco balancando nao conta)
const uint16_t NO_CHAO_MIN_MS = 60;  // precisa ter ficado no chao pelo menos isso antes de pular
const uint16_t ENTRE_PULOS_MS = 200; // no maximo 5 pulos por segundo
// botoes
const uint8_t FIRME_MS = 8;          // anti-repique
const uint8_t APERTO_MS = 40;        // quanto tempo o "botao" fica apertado
// =============================================================================

#if defined(USBCON)
  // Leonardo / Pro Micro / Micro: teclado USB
  #define TECLADO 1
  #include <Keyboard.h>
  const uint8_t ALVO_PULO = ' ';
  const uint8_t ALVO_ESQ = KEY_LEFT_ARROW;
  const uint8_t ALVO_DIR = KEY_RIGHT_ARROW;
  const uint8_t PINO_FICHA = 5;
  const uint8_t PINO_SERVICO = 6;
  const uint8_t TECLA_FICHA = 'f';
  const uint8_t TECLA_SERVICO = KEY_F1;
  const uint8_t PULSOS_POR_FICHA = 1;  // moedeiro que manda 2 pulsos por moeda? ponha 2
#else
  // Nano: aperta as entradas de um encoder USB
  #define TECLADO 0
  const uint8_t ALVO_PULO = 6;
  const uint8_t ALVO_ESQ = 7;
  const uint8_t ALVO_DIR = 8;
#endif

const uint8_t PINO_LED = 13;

struct Entrada {
  uint8_t pino;
  bool leitura;        // o que o pino mostra agora (true = fechado no GND)
  bool firme;          // depois do anti-repique
  uint32_t desde;      // quando a leitura mudou
  uint32_t firmeDesde; // quando o estado firme mudou
};

struct Solta {
  uint8_t alvo;        // tecla (teclado) ou pino de saida (encoder)
  uint32_t quando;
  bool ativa;
};

Entrada pulo;
Entrada esq;
Entrada dir;
uint32_t ultimoPulo = 0;
Solta soltar[6];
uint32_t piscaAte = 0;
#if TECLADO
Entrada ficha;
Entrada servico;
uint8_t pulsos = 0;
uint32_t ultimoPulso = 0;
#endif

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

// ----- apertar e soltar (tecla no Leonardo, entrada do encoder no Nano) -----
void segura(uint8_t alvo) {
#if TECLADO
  Keyboard.press(alvo);
#else
  #if COM_OPTO
  digitalWrite(alvo, HIGH);       // acende o LED do optoacoplador: fecha a entrada
  #else
  pinMode(alvo, OUTPUT);          // ja esta em LOW: puxa a entrada do encoder para o GND
  #endif
#endif
}

void larga(uint8_t alvo) {
#if TECLADO
  Keyboard.release(alvo);
#else
  #if COM_OPTO
  digitalWrite(alvo, LOW);
  #else
  pinMode(alvo, INPUT);           // solta: o encoder volta sozinho para o "nao apertado"
  #endif
#endif
}

void aperta(uint8_t alvo) {
  segura(alvo);
  piscaAte = millis() + 80;
  for (uint8_t i = 0; i < 6; i++) {
    if (!soltar[i].ativa) {
      soltar[i].alvo = alvo;
      soltar[i].quando = millis() + APERTO_MS;
      soltar[i].ativa = true;
      return;
    }
  }
  delay(APERTO_MS);
  larga(alvo);
}

void cuidaDasSaidas() {
  uint32_t ag = millis();
  for (uint8_t i = 0; i < 6; i++) {
    if (soltar[i].ativa && (int32_t)(ag - soltar[i].quando) >= 0) {
      larga(soltar[i].alvo);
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
  aperta(ALVO_PULO);
}

void preparaSaida(uint8_t alvo) {
#if !TECLADO
  digitalWrite(alvo, LOW);
  pinMode(alvo, COM_OPTO ? OUTPUT : INPUT);   // comeca solta
#else
  (void)alvo;
#endif
}

void setup() {
  pinMode(PINO_LED, OUTPUT);
  preparaSaida(ALVO_PULO);
  preparaSaida(ALVO_ESQ);
  preparaSaida(ALVO_DIR);
  prepara(pulo, PINO_PULO);
  prepara(esq, PINO_ESQ);
  prepara(dir, PINO_DIR);
#if TECLADO
  prepara(ficha, PINO_FICHA);
  prepara(servico, PINO_SERVICO);
#endif
  for (uint8_t i = 0; i < 6; i++) soltar[i].ativa = false;
#if DEPURAR
  Serial.begin(115200);
#endif
  // espera a TV Box reconhecer o teclado/encoder e os sinais assentarem
  for (uint8_t i = 0; i < 6; i++) {
    digitalWrite(PINO_LED, i % 2);
    delay(250);
  }
  prepara(pulo, PINO_PULO);
#if TECLADO
  Keyboard.begin();
#endif
}

void loop() {
#if MODO_TAPETE
  // pisou: guarda a hora; saiu do chao: se ficou la de verdade, e um pulo
  int8_t m = muda(pulo, FIRME_CHAO_MS, FIRME_AR_MS);
  static uint32_t pisou = 0;
  if (m > 0) {
    pisou = pulo.firmeDesde;
#if DEPURAR
    Serial.println("pisou");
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

  if (muda(esq, FIRME_MS, FIRME_MS) > 0) aperta(ALVO_ESQ);
  if (muda(dir, FIRME_MS, FIRME_MS) > 0) aperta(ALVO_DIR);

#if TECLADO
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
#endif

  cuidaDasSaidas();
}
