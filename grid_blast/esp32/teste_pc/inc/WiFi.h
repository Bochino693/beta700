#pragma once
#include "Arduino.h"
#define WIFI_STA 1
#define WIFI_AP 2
struct IPAddress {
  uint8_t b[4] = {0, 0, 0, 0};
  IPAddress() {}
  IPAddress(uint8_t a, uint8_t c, uint8_t d, uint8_t e) { b[0] = a; b[1] = c; b[2] = d; b[3] = e; }
  bool operator==(const IPAddress &o) const { return memcmp(b, o.b, 4) == 0; }
  std::string toString() const { char s[20]; snprintf(s, sizeof s, "%u.%u.%u.%u", b[0], b[1], b[2], b[3]); return s; }
};
struct WiFiClass {
  void mode(int) {}
  bool softAP(const char *, const char *, int = 1, int = 0, int = 4) { return true; }
  IPAddress softAPIP() { return IPAddress(192, 168, 4, 1); }
  void setSleep(bool) {}
  void begin(const char *, const char *) {}
};
extern WiFiClass WiFi;
