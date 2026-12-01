#pragma once
#include <stdint.h>
#include <string.h>
struct LiquidCrystal_I2C {
  char buf[4][21]; uint8_t cx = 0, cy = 0; long escritas = 0;
  LiquidCrystal_I2C(uint8_t, uint8_t, uint8_t) { memset(buf, ' ', sizeof buf); for (int i = 0; i < 4; i++) buf[i][20] = 0; }
  void init() {} void backlight() {} void clear() { memset(buf, ' ', sizeof buf); for (int i = 0; i < 4; i++) buf[i][20] = 0; }
  void setCursor(uint8_t c, uint8_t l) { cx = c; cy = l; }
  void write(uint8_t ch) { if (cy < 4 && cx < 20) buf[cy][cx] = ch; cx++; escritas++; }
};
