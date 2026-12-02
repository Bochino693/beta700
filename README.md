# GRID BLAST — Lazer & Sport

Mesa arcade de **144 quadrados de luz** (12 × 12) com toque capacitivo, para até 4 jogadores. O jogo e o placar rodam em **Godot** numa TV Box Android, na TV da torre. Um **ESP32** na mesa lê os sensores e acende os 576 LEDs, e conversa com a TV Box por Wi‑Fi.

Partida em 4 fases: **CAÇA-LUZES**, **FAIXA VERMELHA**, **QUADRADO GIRANDO** e **FRENESI**, com o vermelho tirando pontos e 3, 2, 1 antes de cada fase. Cada jogador entra batendo no ponto da sua posição na mesa.

| Pasta | Conteúdo |
|-------|----------|
| [`grid_blast/`](grid_blast/) | **o projeto atual** — leia o [guia](grid_blast/LEIAME.md) |
| [`grid_blast/godot/`](grid_blast/godot/) | jogo + placar da TV (Godot 3.6, renderizador GLES2 para TV Box) |
| [`grid_blast/esp32/`](grid_blast/esp32/) | firmware da mesa (ESP32 + 12 × MPR121 + WS2812B) e o teste dele no PC |
