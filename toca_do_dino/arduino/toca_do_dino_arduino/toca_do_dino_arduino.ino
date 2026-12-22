/*
  =============================================================================
   TOCA DO DINO - placa das tocas (Lazer & Sport)
  =============================================================================
   O Arduino le as marteladas nas tocas de verdade e passa para a TV Box (ou
   para o PC). O jogo nao precisa de nada instalado.

   A MAQUINA TEM 5 TOCAS: 3 atras e 2 na frente, como na tela:
          1     2     3
             4     5

   PLACA (o programa percebe sozinho qual e):
     ARDUINO NANO: nao consegue virar teclado USB. Ele "aperta" os botoes de
       um ENCODER USB de fliperama (zero delay, o mesmo dos botoes arcade):
       cada saida do Nano puxa uma entrada do encoder para o GND por um
       instante, igual a um botao. A TV Box ve o encoder como controle.
       Um Nano so cuida das 5 tocas.
     ARDUINO LEONARDO / PRO MICRO: viram teclado USB sozinhos (sem encoder)
       e mandam Q W E A S (uma tecla por toca), a ficha (F) e o servico (F1).
   No Arduino IDE: Ferramentas > Placa > "Arduino Nano" (ATmega328P; se der
   erro ao gravar, tente Processador "ATmega328P (Old Bootloader)").

   SENSOR DE CADA TOCA (escolha em USAR_PIEZO, logo abaixo):
     0 = BOTAO: botao arcade, micro chave ou contato embaixo da tampa da toca.
         Um fio no pino, o outro no GND. Nao precisa de resistor.
         (Com botao a toca nem precisa do Arduino: pode ligar direto no
         encoder. O Arduino so ajuda a filtrar batida repetida.)
     1 = PIEZO: disco piezo colado embaixo da tampa (sente a martelada).
         Fio vermelho no pino, preto no GND, e um resistor de 1 MOhm entre o
         pino e o GND (ao lado do piezo). Para proteger mais, um diodo zener
         de 5,1 V no mesmo lugar do resistor.

   LIGACOES NO NANO (ordem das tocas = ordem de leitura da tela: as 3 de
   tras da esquerda para a direita, depois as 2 da frente):

     toca   PIEZO   BOTAO   saida para o encoder
      1      A0      A0      D2  -> entrada 1 do encoder   (atras, esquerda)
      2      A1      A1      D3  -> entrada 2              (atras, meio)
      3      A2      A2      D4  -> entrada 3              (atras, direita)
      4      A3      A3      D5  -> entrada 4              (frente, esquerda)
      5      A4      A4      D6  -> entrada 5              (frente, direita)
     GND do Nano no GND do encoder (OBRIGATORIO, senao nao aperta).
     Moedeiro e botao de servico: direto no encoder (nao passam pelo Nano).
     Energia: cabo USB do Nano numa porta USB da TV Box ou num carregador.
     Com optoacoplador (PC817) em cada saida, ponha COM_OPTO em 1 (abaixo).
   Depois, no jogo: CONFIGURACAO > APRENDER BOTOES e bata em cada toca na
   ordem que a TV pedir (o encoder pode numerar os botoes do jeito dele).

   LIGACOES NO LEONARDO / PRO MICRO (vira teclado, nao precisa de encoder):
     toca 1..5: pinos 2..6 (BOTAO) ou A0 A1 A2 A3 e 4 (PIEZO)
     teclas Q W E A S | moedeiro: pino 0 (RX) -> F | servico: pino 1 (TX) -> F1

   O LED da placa (D13) pisca a cada batida.

   AJUSTE FINO: ponha DEPURAR em 1, grave, abra o Monitor Serial (115200) e
   bata nas tocas: aparece a forca de cada batida. LIMIAR fica um pouco
   abaixo das batidas mais fracas que devem valer.
  =============================================================================
*/

// ============================== AJUSTES ======================================
#define USAR_PIEZO 0              // 0 = botoes / micro chaves   1 = piezos
#define COM_OPTO 0                // 1 = cada saida passa por um optoacoplador (so no Nano)
#define DEPURAR 0                 // 1 = escreve no Monitor Serial o que leu

const uint8_t QTD_TOCAS = 5;      // a maquina tem 5 tocas (a placa aguenta mais: Nano 8, Leonardo 9)

// piezo
const int LIMIAR = 140;               // 0 a 1023: suba se disparar sozinho, desca se nao pegar
const uint16_t JANELA_PICO_US = 3000; // depois da batida escuta todas e fica com a mais forte
// botao
const uint8_t FIRME_MS = 5;           // anti-repique: o contato fica firme por esse tempo
// as duas
const uint16_t ESPERA_MESMA_MS = 140; // a mesma toca nao conta duas vezes antes disso
const uint16_t ESPERA_OUTRA_MS = 35;  // tremida que passa para a toca vizinha nao conta
const uint8_t APERTO_MS = 40;         // quanto tempo o "botao" fica apertado
// =============================================================================

#if defined(USBCON)
  // Leonardo / Pro Micro / Micro: teclado USB
  #define TECLADO 1
  #include <Keyboard.h>
  const uint8_t MAX_TOCAS = 9;
  #if USAR_PIEZO
  const uint8_t PINO_TOCA[9] = {A0, A1, A2, A3, A6, A7, A8, A9, A10};
  #else
  const uint8_t PINO_TOCA[9] = {2, 3, 4, 5, 6, 7, 8, 9, 10};
  #endif
  const uint8_t ALVO_TOCA[9] = {'q', 'w', 'e', 'a', 's', 'd', 'z', 'x', 'c'};
  const uint8_t PINO_FICHA = 0;
  const uint8_t PINO_SERVICO = 1;
  const uint8_t TECLA_FICHA = 'f';
  const uint8_t TECLA_SERVICO = KEY_F1;
  const uint8_t PULSOS_POR_FICHA = 1;   // moedeiro que manda 2 pulsos por moeda? ponha 2
#else
  // Nano: aperta as entradas de um encoder USB
  #define TECLADO 0
  const uint8_t MAX_TOCAS = 8;
  #if USAR_PIEZO
  const uint8_t PINO_TOCA[8] = {A0, A1, A2, A3, A4, A5, A6, A7};
  #else
  const uint8_t PINO_TOCA[8] = {A0, A1, A2, A3, A4, A5, 10, 11};
  #endif
  const uint8_t ALVO_TOCA[8] = {2, 3, 4, 5, 6, 7, 8, 9};   // saidas para o encoder
#endif

const uint8_t PINO_LED = 13;
const uint8_t N_TOCAS = QTD_TOCAS < MAX_TOCAS ? QTD_TOCAS : MAX_TOCAS;

struct Entrada {
  uint8_t pino;
  bool leitura;        // o que o pino mostra agora (true = fechado no GND)
  bool firme;          // depois do anti-repique
  uint32_t desde;      // quando a leitura mudou
};

struct Solta {
  uint8_t alvo;        // tecla (teclado) ou pino de saida (encoder)
  uint32_t quando;
  bool ativa;
};

Entrada toca[9];
uint32_t ultimaDaToca[9];
uint32_t ultimaBatida = 0;
Solta soltar[10];
uint32_t ledAte = 0;
#if TECLADO
Entrada ficha;
Entrada servico;
uint8_t pulsos = 0;
uint32_t ultimoPulso = 0;
#endif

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
  digitalWrite(PINO_LED, HIGH);
  ledAte = millis() + 60;
  for (uint8_t i = 0; i < 10; i++) {
    if (!soltar[i].ativa) {
      soltar[i].alvo = alvo;
      soltar[i].quando = millis() + APERTO_MS;
      soltar[i].ativa = true;
      return;
    }
  }
  delay(APERTO_MS);         // sem vaga (nao deve acontecer): solta logo
  larga(alvo);
}

void cuidaDasSaidas() {
  uint32_t ag = millis();
  for (uint8_t i = 0; i < 10; i++) {
    if (soltar[i].ativa && (int32_t)(ag - soltar[i].quando) >= 0) {
      larga(soltar[i].alvo);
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
  aperta(ALVO_TOCA[i]);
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
  for (uint8_t i = 0; i < N_TOCAS; i++) {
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
    for (uint8_t i = 0; i < N_TOCAS; i++) {
      int v = lePiezo(PINO_TOCA[i]);
      if (v > pico[i]) pico[i] = v;
    }
  }
  int8_t melhor = -1;
  int forte = LIMIAR;
  for (uint8_t i = 0; i < N_TOCAS; i++) {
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
  for (uint8_t i = 0; i < N_TOCAS; i++) {
#if USAR_PIEZO
    pinMode(PINO_TOCA[i], INPUT);
    toca[i].pino = PINO_TOCA[i];
#else
    prepara(toca[i], PINO_TOCA[i]);
#endif
    ultimaDaToca[i] = 0;
#if !TECLADO
    // saida para o encoder comeca solta
    digitalWrite(ALVO_TOCA[i], LOW);
    pinMode(ALVO_TOCA[i], COM_OPTO ? OUTPUT : INPUT);
#endif
  }
#if TECLADO
  prepara(ficha, PINO_FICHA);
  prepara(servico, PINO_SERVICO);
#endif
  for (uint8_t i = 0; i < 10; i++) soltar[i].ativa = false;
#if DEPURAR
  Serial.begin(115200);
#endif
  // espera a TV Box reconhecer o teclado/encoder e os sinais assentarem
  for (uint8_t i = 0; i < 6; i++) {
    digitalWrite(PINO_LED, i % 2);
    delay(250);
  }
  digitalWrite(PINO_LED, LOW);
#if TECLADO
  Keyboard.begin();
#endif
}

void loop() {
#if USAR_PIEZO
  lePiezos();
#else
  for (uint8_t i = 0; i < N_TOCAS; i++) {
    if (fechou(toca[i], FIRME_MS)) bateu(i, 1023);
  }
#endif

#if TECLADO
  // moedeiro: cada pulso fechado no GND e um pulso
  if (fechou(ficha, 10)) {
    pulsos++;
    ultimoPulso = millis();
  }
  if (pulsos >= PULSOS_POR_FICHA) {
    pulsos = 0;
    aperta(TECLA_FICHA);
  }
  if (pulsos > 0 && millis() - ultimoPulso > 600) pulsos = 0;   // pulso solto perdido
  if (fechou(servico, 20)) aperta(TECLA_SERVICO);
#endif

  cuidaDasSaidas();
}
