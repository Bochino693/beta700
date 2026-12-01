// UDP de verdade (sockets do sistema), para conversar com o Godot no PC
#pragma once
#include "WiFi.h"
#include <vector>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <fcntl.h>
#include <unistd.h>
struct WiFiUDP {
  int fd = -1;
  uint8_t rx[2048];
  int rxLen = 0, rxPos = 0;
  sockaddr_in de{}, para{};
  std::vector<uint8_t> tx;
  uint8_t begin(uint16_t porta) {
    fd = socket(AF_INET, SOCK_DGRAM, 0);
    int um = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &um, sizeof um);
    sockaddr_in a{}; a.sin_family = AF_INET; a.sin_port = htons(porta); a.sin_addr.s_addr = htonl(INADDR_ANY);
    if (bind(fd, (sockaddr *)&a, sizeof a) != 0) { perror("bind"); return 0; }
    fcntl(fd, F_SETFL, O_NONBLOCK);
    return 1;
  }
  int parsePacket() {
    socklen_t l = sizeof de;
    int n = recvfrom(fd, rx, sizeof rx, 0, (sockaddr *)&de, &l);
    if (n <= 0) return 0;
    rxLen = n; rxPos = 0;
    return n;
  }
  int read(uint8_t *b, size_t len) {
    int n = (int)len < rxLen - rxPos ? (int)len : rxLen - rxPos;
    memcpy(b, rx + rxPos, n); rxPos += n; return n;
  }
  IPAddress remoteIP() { uint32_t a = ntohl(de.sin_addr.s_addr); return IPAddress(a >> 24, a >> 16, a >> 8, a); }
  uint16_t remotePort() { return ntohs(de.sin_port); }
  int beginPacket(IPAddress ip, uint16_t porta) {
    tx.clear(); para = {}; para.sin_family = AF_INET; para.sin_port = htons(porta);
    para.sin_addr.s_addr = htonl((uint32_t)ip.b[0] << 24 | ip.b[1] << 16 | ip.b[2] << 8 | ip.b[3]);
    return 1;
  }
  size_t write(const uint8_t *b, size_t n) { tx.insert(tx.end(), b, b + n); return n; }
  int endPacket() { sendto(fd, tx.data(), tx.size(), 0, (sockaddr *)&para, sizeof para); return 1; }
};
