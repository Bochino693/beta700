// Barramento I2C falso: multiplexador TCA9548A (0x70) + 12 MPR121.
// Cada MPR121 guarda seus registradores; o toque vem de simForca[celula].
#pragma once
#include "Arduino.h"
#include <vector>

extern int simForca[144];          // "quanto de mao" em cima de cada quadrado
extern bool simChipPresente[12];
int simCelula(int chip, int eletrodo);  // o mesmo mapa do firmware

struct MprSim {
  uint8_t reg[256];
  void reset() { memset(reg, 0, sizeof reg); reg[0x5D] = 0x24; }
  uint8_t le(int chip, uint8_t r) {
    bool rodando = (reg[0x5E] & 0x0F) == 12;
    int fil[13], base[13];
    uint16_t st = 0;
    for (int e = 0; e < 13; e++) {
      int d = (e < 12 && rodando) ? simForca[simCelula(chip, e)] : 0;
      base[e] = 200; fil[e] = 800 - d;
      if (e < 12 && rodando && d >= reg[0x41 + 2 * e] && reg[0x41 + 2 * e] > 0) st |= 1 << e;
    }
    if (r == 0x00) return st & 0xFF;
    if (r == 0x01) return st >> 8;
    if (r >= 0x04 && r <= 0x1D) { int e = (r - 4) / 2; return (r - 4) % 2 ? fil[e] >> 8 : fil[e] & 0xFF; }
    if (r >= 0x1E && r <= 0x2A) return base[r - 0x1E];
    return reg[r];
  }
  void escreve(uint8_t r, uint8_t v) { if (r == 0x80 && v == 0x63) reset(); else reg[r] = v; }
};

struct TwoWire {
  MprSim chip[12];
  uint8_t mux = 0, alvo = 0, ponteiro = 0;
  std::vector<uint8_t> tx, rx;
  size_t pos = 0;
  long transacoes = 0;
  TwoWire() { for (auto &c : chip) c.reset(); }
  int achar(uint8_t a) {
    for (int k = 0; k < 12; k++)
      if (simChipPresente[k] && (mux & (1 << (k / 3))) && a == 0x5A + k % 3) return k;
    return -1;
  }
  bool begin(int, int, uint32_t) { return true; }
  void beginTransmission(int a) { alvo = a; tx.clear(); }
  size_t write(uint8_t b) { tx.push_back(b); return 1; }
  uint8_t endTransmission(bool = true) {
    transacoes++;
    if (alvo == 0x70) { if (tx.size() == 1) mux = tx[0]; return 0; }
    int k = achar(alvo);
    if (k < 0) return 2;  // NACK
    if (!tx.empty()) ponteiro = tx[0];
    if (tx.size() >= 2) chip[k].escreve(tx[0], tx[1]);
    return 0;
  }
  uint8_t requestFrom(int a, int n) {
    transacoes++;
    int k = achar(a);
    if (k < 0) return 0;
    rx.clear(); pos = 0;
    for (int i = 0; i < n; i++) rx.push_back(chip[k].le(k, ponteiro + i));
    return n;
  }
  int read() { return pos < rx.size() ? rx[pos++] : -1; }
};
extern TwoWire Wire;
