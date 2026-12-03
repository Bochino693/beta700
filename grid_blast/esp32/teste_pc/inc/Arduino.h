// Arduino falso para rodar o firmware da mesa no PC (testes)
#pragma once
#define SIMULADOR_PC 1
#include <cstdint>
#include <cstring>
#include <cstdio>
#include <cstdlib>
#include <cstdarg>
#include <string>
#include <deque>
#include <chrono>
#include <thread>
#include <random>

inline uint32_t millis() {
  static auto t0 = std::chrono::steady_clock::now();
  return (uint32_t)std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now() - t0).count();
}
inline uint32_t micros() { return millis() * 1000u + 1000000u; }  // como no ESP32: ja passou tempo desde o boot
#define IRAM_ATTR
#define INPUT_PULLUP 2
#define FALLING 2
#define OUTPUT 1
#define HIGH 1
#define LOW 0
inline void pinMode(int, int) {}
extern int simPinos[64];
inline void digitalWrite(int p, int v) { if (p >= 0 && p < 64) simPinos[p] = v; }
inline int digitalPinToInterrupt(int p) { return p; }
extern void (*simInterrupcao)();
inline void attachInterrupt(int, void (*f)(), int) { simInterrupcao = f; }
inline void delay(uint32_t ms) { std::this_thread::sleep_for(std::chrono::milliseconds(ms)); }
inline uint32_t esp_random() { static std::mt19937 g(1234); return g(); }

struct SerialSim {
  std::deque<char> entrada;
  std::string saida;
  bool eco = false;
  void begin(long) {}
  int available() { return (int)entrada.size(); }
  int read() { if (entrada.empty()) return -1; char c = entrada.front(); entrada.pop_front(); return c; }
  void escreve(const char *s) { saida += s; if (eco) fputs(s, stdout); }
  void print(const char *s) { escreve(s); }
  void println(const char *s = "") { escreve(s); escreve("\n"); }
  int printf(const char *f, ...) {
    char b[512]; va_list ap; va_start(ap, f); int n = vsnprintf(b, sizeof b, f, ap); va_end(ap);
    escreve(b); return n;
  }
};
extern SerialSim Serial;
