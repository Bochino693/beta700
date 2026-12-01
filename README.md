# GRID BLAST — Lazer & Sport

Mesa arcade de **144 quadrados de luz** (12 × 12) com toque capacitivo, para 1, 2 ou 4 jogadores. O jogo e o placar rodam em **Godot** numa TV Box Android, na TV da torre. Um **ESP32** na mesa lê os sensores e acende os 576 LEDs, e conversa com a TV Box por Wi‑Fi.

Jogos: **PINTA TERRITÓRIO**, **CHUVA** e **PONG DE TOQUE**.

| Pasta | Conteúdo |
|-------|----------|
| [`grid_blast/`](grid_blast/) | **o projeto atual** — leia o [guia](grid_blast/LEIAME.md) |
| [`grid_blast/godot/`](grid_blast/godot/) | jogo + placar da TV (Godot 4, renderizador Compatibility para GPUs Mali) |
| [`grid_blast/esp32/`](grid_blast/esp32/) | firmware da mesa (ESP32 + 12 × MPR121 + WS2812B) e o teste dele no PC |
| [`arena_neon/`](arena_neon/), [`simulador_pc/`](simulador_pc/) | versão anterior: tudo num Arduino Mega com placar em LCD |
