#pragma once
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <stdarg.h>
#include <string>
#include <deque>
typedef bool boolean; typedef uint8_t byte;
#define INPUT 0
#define OUTPUT 1
#define INPUT_PULLUP 2
#define LOW 0
#define HIGH 1
#define HEX 16
#define A0 54
#define A1 55
#define F(s) (s)
#define PSTR(s) (s)
#define vsnprintf_P vsnprintf
#define snprintf_P snprintf
#define strcpy_P strcpy
extern uint64_t g_us;
inline uint32_t millis() { return (uint32_t)(g_us / 1000); }
inline uint32_t micros() { return (uint32_t)g_us; }
inline void delayMicroseconds(unsigned us) { g_us += us; }
inline void delay(unsigned ms) { g_us += ms * 1000ULL; }
void pinMode(uint8_t p, uint8_t m);
void digitalWrite(uint8_t p, uint8_t v);
int digitalRead(uint8_t p);
inline int analogRead(uint8_t) { return 512; }
inline void randomSeed(unsigned long s) { srand(s); }
inline long random(long n) { return n <= 0 ? 0 : rand() % n; }
inline long random(long a, long b) { return a + random(b - a); }
extern int g_tom;
inline void tone(uint8_t, unsigned f) { g_tom = f; }
inline void noTone(uint8_t) { g_tom = 0; }
struct SerialSim {
  std::deque<char> in; std::string out;
  void begin(long) {}
  int available() { return (int)in.size(); }
  int read() { if (in.empty()) return -1; char c = in.front(); in.pop_front(); return c; }
  void print(const char *s) { out += s; }
  void print(int v) { out += std::to_string(v); }
  void print(unsigned v) { out += std::to_string(v); }
  void println(const char *s) { out += s; out += "\n"; }
  void println(unsigned v, int base) { char b[16]; snprintf(b, sizeof b, base == 16 ? "%X" : "%u", v); out += b; out += "\n"; }
};
extern SerialSim Serial;
