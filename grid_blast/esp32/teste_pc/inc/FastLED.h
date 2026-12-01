#pragma once
#include "Arduino.h"
#include <cmath>
struct CHSV { uint8_t h, s, v; CHSV(uint8_t a, uint8_t b, uint8_t c) : h(a), s(b), v(c) {} };
struct CRGB {
  uint8_t r = 0, g = 0, b = 0;
  CRGB() {}
  CRGB(uint8_t a, uint8_t c, uint8_t d) : r(a), g(c), b(d) {}
  CRGB(const CHSV &x) { r = x.v; g = x.v / 2; b = x.v / 3; }
  bool operator==(const CRGB &o) const { return r == o.r && g == o.g && b == o.b; }
};
#define TypicalLEDStrip CRGB(255, 176, 240)
enum { WS2812B };
enum { GRB };
struct FastLEDSim {
  long shows = 0; int segmentos = 0, total = 0; uint8_t brilho = 255;
  template <int C, int P, int O> void addLeds(CRGB *, int offset, int n) { segmentos++; total += n; (void)offset; }
  void setCorrection(const CRGB &) {}
  void setMaxPowerInVoltsAndMilliamps(uint8_t, uint32_t) {}
  void clear(bool) {}
  void setBrightness(uint8_t b) { brilho = b; }
  void show() { shows++; }
};
extern FastLEDSim FastLED;
