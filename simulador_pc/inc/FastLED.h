#pragma once
#include <stdint.h>
inline uint8_t qadd8(uint8_t a, uint8_t b) { int s = a + b; return s > 255 ? 255 : s; }
inline uint8_t qsub8(uint8_t a, uint8_t b) { return a > b ? a - b : 0; }
inline uint8_t scale8(uint8_t a, uint8_t s) { return ((uint16_t)a * (1 + s)) >> 8; }
inline uint8_t sin8(uint8_t t) { static const double PI2 = 6.283185307; return (uint8_t)(128 + 127.0 * __builtin_sin(t * PI2 / 256.0)); }
struct CHSV { uint8_t h, s, v; CHSV(uint8_t a, uint8_t b, uint8_t c) : h(a), s(b), v(c) {} };
struct CRGB {
  uint8_t r, g, b;
  CRGB() : r(0), g(0), b(0) {}
  CRGB(uint8_t a, uint8_t c, uint8_t d) : r(a), g(c), b(d) {}
  CRGB(const CHSV &x) { // aproximacao simples
    uint8_t reg = x.h / 43, rem = (x.h - reg * 43) * 6;
    uint8_t p = (x.v * (255 - x.s)) >> 8, q = (x.v * (255 - ((x.s * rem) >> 8))) >> 8, t = (x.v * (255 - ((x.s * (255 - rem)) >> 8))) >> 8;
    switch (reg) { case 0: r=x.v; g=t; b=p; break; case 1: r=q; g=x.v; b=p; break; case 2: r=p; g=x.v; b=t; break;
      case 3: r=p; g=q; b=x.v; break; case 4: r=t; g=p; b=x.v; break; default: r=x.v; g=p; b=q; }
  }
  CRGB &operator+=(const CRGB &o) { r = qadd8(r, o.r); g = qadd8(g, o.g); b = qadd8(b, o.b); return *this; }
  CRGB &nscale8_video(uint8_t s) { auto f = [&](uint8_t v) -> uint8_t { return v == 0 ? 0 : (uint8_t)(((v * s) >> 8) + (s ? 1 : 0)); }; r = f(r); g = f(g); b = f(b); return *this; }
};
inline void fill_solid(CRGB *l, int n, const CRGB &c) { for (int i = 0; i < n; i++) l[i] = c; }
#define TypicalLEDStrip 0
enum { WS2812B, GRB };
struct Ctl { Ctl &setCorrection(int) { return *this; } };
extern int g_numLeds;
void simShowHook();
struct FastLEDSim {
  template <int A, int P, int B> Ctl &addLeds(CRGB *, int n) { static Ctl c; g_numLeds = n; return c; }
  void setBrightness(uint8_t) {}
  void setMaxPowerInVoltsAndMilliamps(uint8_t, uint32_t) {}
  void clear(bool) {}
  void show() { simShowHook(); }
};
extern FastLEDSim FastLED;
