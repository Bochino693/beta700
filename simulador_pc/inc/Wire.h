#pragma once
#include <stdint.h>
struct WireSim { uint8_t a; void begin() {} void setWireTimeout(uint32_t, bool) {} void setClock(uint32_t) {}
  void beginTransmission(uint8_t x) { a = x; } uint8_t endTransmission() { return (a == 0x27 || a == 0x3F) ? 0 : 2; } };
extern WireSim Wire;
