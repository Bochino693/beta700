#pragma once
#include <string.h>
#include <stdint.h>
struct EEPROMSim { uint8_t mem[4096]; EEPROMSim() { memset(mem, 0xFF, sizeof mem); }
  template <class T> void get(int a, T &v) { memcpy(&v, mem + a, sizeof v); }
  template <class T> void put(int a, const T &v) { memcpy(mem + a, &v, sizeof v); } };
extern EEPROMSim EEPROM;
