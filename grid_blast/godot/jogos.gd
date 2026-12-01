extends RefCounted
## GRID BLAST - os jogos da mesa.
##
## Cada jogo so enxerga a grade 12x12, as zonas dos jogadores e os toques.
## O mesmo jogo funciona com 1, 2 ou 4 jogadores sem mudar nada:
##   1P: P1 joga na metade de baixo (linhas 6-11); a de cima fica apagada.
##   2P: P1 na metade de cima (linhas 0-5), P2 na de baixo, frente a frente.
##   4P: um quadrante 6x6 por jogador (P1/P2 em cima, P3/P4 embaixo).
## Quem desenha a TV e cuida dos menus e o main.gd.

const LADO := 12
const N := 144
const CORES_JOG := [Color("#2F8BFF"), Color("#FF8A1F"), Color("#3BE37A"), Color("#E04BFF")]
const COR_CIANO := Color("#22E1FF")
const COR_ROSA := Color("#FF3EA5")
const COR_OURO := Color("#FFD447")
const COR_BOMBA := Color("#FF1E1E")

const NOMES := ["PINTA TERRITÓRIO", "CHUVA", "PONG DE TOQUE"]
const CORES_MENU := [COR_ROSA, COR_CIANO, COR_OURO]
const RESUMOS := [
	"Bata nos quadrados apagados ou do adversário para pintar com a sua cor. A cada 8 pintados você joga uma bomba de tinta na área de outro jogador.",
	"Gotas caem na sua área em direção à sua borda. Bata nelas antes que cheguem. A dourada vale mais; a vermelha é bomba.",
	"A bola atravessa a mesa. Quando ela chegar no seu lado, bata nela para devolver. Deixou passar, é ponto do outro lado.",
]


static func criar(indice: int, n_jog: int) -> Jogo:
	var j: Jogo
	match indice:
		0:
			j = Territorio.new(n_jog)
		1:
			j = Chuva.new(n_jog)
		_:
			j = Pong.new(n_jog)
	j.iniciar()
	return j


static func escala(c: Color, v: float) -> Color:
	return Color(c.r * v, c.g * v, c.b * v)


static func somar(a: Color, b: Color) -> Color:
	return Color(minf(a.r + b.r, 1.0), minf(a.g + b.g, 1.0), minf(a.b + b.b, 1.0))


static func dono_da_celula(c: int, n_jog: int) -> int:
	var x := c % LADO
	var y := c / LADO
	match n_jog:
		1:
			return 0 if y >= 6 else -1
		2:
			return 0 if y < 6 else 1
		_:
			return (0 if x < 6 else 1) + (0 if y < 6 else 2)


## Linha da borda onde o jogador fica em pe (0 = lado de cima, 11 = de baixo)
static func borda_do_jogador(p: int, n_jog: int) -> int:
	if n_jog == 1:
		return LADO - 1
	if n_jog == 2:
		return 0 if p == 0 else LADO - 1
	return 0 if p < 2 else LADO - 1


# =============================================================================
class Jogo:
	extends RefCounted

	var nome := ""
	var rotulo_stat := ""
	var dica := ""
	var duracao := 60.0
	var n_jog := 1
	var t := 0.0
	var pontos: Array[int] = [0, 0, 0, 0]
	var stat: Array[int] = [0, 0, 0, 0]
	var terminou := false
	var sons: Array[Vector2] = []          # (frequencia, duracao) para o main tocar
	var zona: Array = [[], [], [], []]       # celulas de cada jogador
	var flash := PackedFloat32Array()
	var flash_cor := PackedColorArray()
	var ondas: Array[Dictionary] = []

	func _init(n: int) -> void:
		n_jog = n
		flash.resize(N)
		flash_cor.resize(N)
		for c in N:
			var p := dono(c)
			if p >= 0:
				zona[p].append(c)

	## jogador dono da celula (-1 = fora de jogo)
	func dono(c: int) -> int:
		var x := c % LADO
		var y := c / LADO
		match n_jog:
			1:
				return 0 if y >= 6 else -1
			2:
				return 0 if y < 6 else 1
			_:
				return (0 if x < 6 else 1) + (0 if y < 6 else 2)

	func borda(p: int) -> int:
		if n_jog == 1:
			return LADO - 1
		if n_jog == 2:
			return 0 if p == 0 else LADO - 1
		return 0 if p < 2 else LADO - 1

	func prog() -> float:
		return clampf(t / duracao, 0.0, 1.0)

	func som(freq: float, dur: float) -> void:
		if sons.size() < 8:
			sons.append(Vector2(freq, dur))

	func piscar(c: int, cor: Color, forca: float = 1.0) -> void:
		if c < 0 or c >= N:
			return
		if forca >= flash[c]:
			flash[c] = forca
			flash_cor[c] = cor

	func onda(c: int, cor: Color) -> void:
		if ondas.size() >= 8:
			ondas.pop_front()
		ondas.append({"x": c % LADO, "y": c / LADO, "cor": cor, "t0": t})

	func somar_pontos(p: int, v: int) -> void:
		pontos[p] = maxi(0, pontos[p] + v)

	func atualizar_base(dt: float) -> void:
		t += dt
		for c in N:
			if flash[c] > 0.0:
				flash[c] = maxf(0.0, flash[c] - dt * 4.5)
		if t >= duracao:
			terminou = true

	## Fundo para a metade sem jogador (modo 1P)
	func fundo_vazio(c: int) -> Color:
		var x := c % LADO
		var y := c / LADO
		return escala_c(COR_CIANO, 0.03 + 0.03 * sin(t * 1.5 + x * 0.5 + y * 0.35))

	func escala_c(c: Color, v: float) -> Color:
		return Color(c.r * v, c.g * v, c.b * v)

	func somar_c(a: Color, b: Color) -> Color:
		return Color(minf(a.r + b.r, 1.0), minf(a.g + b.g, 1.0), minf(a.b + b.b, 1.0))

	func desenhar_efeitos(cores: PackedColorArray) -> void:
		for c in N:
			if flash[c] > 0.0:
				cores[c] = cores[c].lerp(flash_cor[c], flash[c])
		var vivas: Array[Dictionary] = []
		for o in ondas:
			var e: float = t - float(o["t0"])
			if e > 0.7:
				continue
			vivas.append(o)
			var raio := e * 14.0
			var forca := 0.8 * (1.0 - e / 0.7)
			var cor: Color = o["cor"]
			for c in N:
				var d := Vector2(c % LADO - int(o["x"]), c / LADO - int(o["y"])).length()
				if absf(d - raio) < 0.75:
					cores[c] = somar_c(cores[c], escala_c(cor, forca))
		ondas = vivas

	# ---- a implementar em cada jogo ----
	func iniciar() -> void:
		pass

	func atualizar(dt: float) -> void:
		atualizar_base(dt)

	func tocar(_c: int) -> void:
		pass

	func pintar(_cores: PackedColorArray) -> void:
		pass

	func texto_stat(p: int) -> String:
		return "%d %s" % [stat[p], rotulo_stat]

	## valor de 0 a 1 para a barra do placar
	func barra(_p: int) -> float:
		return 0.0


# =============================================================================
#  1. PINTA TERRITORIO
# =============================================================================
class Territorio:
	extends Jogo

	var cor := PackedInt32Array()          # -1 apagado, senao o jogador
	var apagando := PackedFloat32Array()   # > 0: piscando, vai apagar
	var carga: Array[int] = [0, 0, 0, 0]
	var prox_apagar := 1.5

	func _init(n: int) -> void:
		super(n)
		nome = "PINTA TERRITÓRIO"
		rotulo_stat = "quadrados"
		dica = "Bata nos quadrados apagados ou do adversário para pintar com a sua cor"
		if n == 1:
			dica = "Os quadrados vão apagando: bata para manter tudo aceso"
		cor.resize(N)
		cor.fill(-1)
		apagando.resize(N)

	func tocar(c: int) -> void:
		var p := dono(c)
		if p < 0:
			return
		if cor[c] == p:
			if apagando[c] > 0.0:  # salvou um quadrado que ia apagar
				apagando[c] = 0.0
				piscar(c, Color.WHITE, 0.7)
				som(990.0, 0.04)
			return
		cor[c] = p
		apagando[c] = 0.0
		piscar(c, Color.WHITE)
		som(620.0 + 45.0 * carga[p], 0.05)
		if n_jog > 1:
			carga[p] += 1
			if carga[p] >= 8:
				carga[p] = 0
				bomba(p)

	## bomba de tinta: pinta uma cruz com a cor de P na area de outro jogador
	func bomba(p: int) -> void:
		var outros: Array[int] = []
		for q in n_jog:
			if q != p:
				outros.append(q)
		var q: int = outros.pick_random()
		var centro: int = zona[q].pick_random()
		var cx := centro % LADO
		var cy := centro / LADO
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var x: int = cx + d.x
			var y: int = cy + d.y
			if x < 0 or x >= LADO or y < 0 or y >= LADO:
				continue
			var c := y * LADO + x
			if dono(c) == q:
				cor[c] = p
				apagando[c] = 0.0
				piscar(c, Color.WHITE, 0.9)
		onda(centro, CORES_JOG[p])
		som(330.0, 0.08)
		som(196.0, 0.22)

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		for c in N:
			if apagando[c] > 0.0:
				apagando[c] -= dt
				if apagando[c] <= 0.0:
					apagando[c] = 0.0
					cor[c] = -1
		prox_apagar -= dt
		if prox_apagar <= 0.0:
			prox_apagar = 1.0 / lerpf(0.8, 3.2, prog())
			for p in n_jog:
				var acesos: Array[int] = []
				for c in zona[p]:
					if cor[c] >= 0 and apagando[c] <= 0.0:
						acesos.append(c)
				if not acesos.is_empty():
					apagando[acesos.pick_random()] = 1.4
		var cont: Array[int] = [0, 0, 0, 0]
		for c in N:
			if cor[c] >= 0:
				cont[cor[c]] += 1
		for p in 4:
			stat[p] = cont[p]
			pontos[p] = cont[p] * 100

	func pintar(cores: PackedColorArray) -> void:
		for c in N:
			var p := dono(c)
			if cor[c] >= 0:
				var k: Color = CORES_JOG[cor[c]]
				if apagando[c] > 0.0 and fmod(apagando[c], 0.28) < 0.14:
					k = escala_c(k, 0.22)
				cores[c] = k
			elif p >= 0:
				cores[c] = escala_c(CORES_JOG[p], 0.07)
			else:
				cores[c] = fundo_vazio(c)
		desenhar_efeitos(cores)

	func barra(p: int) -> float:
		return float(stat[p]) / maxf(1.0, float(zona[p].size()))


# =============================================================================
#  2. CHUVA
# =============================================================================
class Chuva:
	extends Jogo

	const NORMAL := 0
	const DOURADA := 1
	const BOMBA := 2

	var gotas: Array[Dictionary] = []
	var prox: Array[float] = [0.6, 0.6, 0.6, 0.6]
	var combo: Array[int] = [0, 0, 0, 0]
	var perdidas: Array[int] = [0, 0, 0, 0]

	func _init(n: int) -> void:
		super(n)
		nome = "CHUVA"
		rotulo_stat = "gotas"
		dica = "Bata nas gotas antes que cheguem na sua borda. A vermelha é bomba!"

	func mult(p: int) -> int:
		return mini(1 + combo[p] / 8, 2)

	func colunas(p: int) -> Array[int]:
		var r: Array[int] = []
		for c in zona[p]:
			if c / LADO == (zona[p][0] as int) / LADO:
				r.append(c % LADO)
		return r

	func gerar(p: int) -> void:
		var livres: Array[int] = []
		for x in colunas(p):
			var ocupada := false
			for g in gotas:
				if int(g["p"]) == p and int(g["x"]) == x:
					ocupada = true
			if not ocupada:
				livres.append(x)
		if livres.is_empty():
			return
		var b := borda(p)
		var dir := -1 if b == 0 else 1
		var y0 := 5.99 if b == 0 else 6.0   # nasce no meio da mesa
		var r := randf()
		var tipo := NORMAL
		if r < 0.08:
			tipo = DOURADA
		elif prog() > 0.2 and r < 0.23:
			tipo = BOMBA
		var vel := lerpf(1.7, 4.6, prog())
		if tipo == DOURADA:
			vel *= 1.6
		gotas.append({"x": livres.pick_random(), "y": y0, "p": p, "tipo": tipo, "vel": vel, "dir": dir,
			"ant": -1, "t_ant": -10.0})

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		var restantes: Array[Dictionary] = []
		var qtd: Array[int] = [0, 0, 0, 0]
		for g in gotas:
			var y_velho: float = g["y"]
			var y_novo: float = y_velho + float(g["dir"]) * float(g["vel"]) * dt
			g["y"] = y_novo
			if floori(y_novo) != floori(y_velho):
				g["ant"] = floori(y_velho)
				g["t_ant"] = t
			var p: int = g["p"]
			var b := borda(p)
			var caiu := y_novo < 0.0 if b == 0 else y_novo >= float(LADO)
			if caiu:
				var cel := b * LADO + int(g["x"])
				if int(g["tipo"]) == BOMBA:
					piscar(cel, COR_BOMBA, 0.4)
				else:
					somar_pontos(p, -30)
					combo[p] = 0
					perdidas[p] += 1
					piscar(cel, COR_BOMBA, 1.0)
					som(150.0, 0.12)
				continue
			restantes.append(g)
			qtd[p] += 1
		gotas = restantes
		var maximo := 1 + int(prog() * 2.6)
		for p in n_jog:
			prox[p] -= dt
			if prox[p] <= 0.0 and qtd[p] < maximo:
				gerar(p)
				prox[p] = randf_range(lerpf(0.7, 0.25, prog()), lerpf(1.4, 0.7, prog()))

	func tocar(c: int) -> void:
		var x := c % LADO
		var y := c / LADO
		for g in gotas:
			if int(g["x"]) != x:
				continue
			var cel := floori(float(g["y"]))
			var na_cauda: bool = int(g["ant"]) == y and t - float(g["t_ant"]) < 0.18
			if cel != y and not na_cauda:
				continue
			gotas.erase(g)
			var p: int = g["p"]
			if int(g["tipo"]) == BOMBA:
				somar_pontos(p, -100)
				combo[p] = 0
				piscar(c, COR_BOMBA, 1.0)
				onda(c, COR_BOMBA)
				som(220.0, 0.09)
				som(140.0, 0.25)
				return
			var dist := absi(borda(p) - y)
			combo[p] += 1
			stat[p] += 1
			var base := 150 if int(g["tipo"]) == DOURADA else 40
			somar_pontos(p, (base + 10 * dist) * mult(p))
			piscar(c, Color.WHITE)
			if int(g["tipo"]) == DOURADA:
				onda(c, COR_OURO)
				som(1319.0, 0.05)
				som(1760.0, 0.05)
				som(2637.0, 0.1)
			else:
				som(minf(880.0 + combo[p] * 35.0, 2400.0), 0.04)
			return
		piscar(c, Color.WHITE, 0.15)

	func pintar(cores: PackedColorArray) -> void:
		for c in N:
			var p := dono(c)
			if p < 0:
				cores[c] = fundo_vazio(c)
			else:
				var chao := c / LADO == borda(p)
				cores[c] = escala_c(CORES_JOG[p], 0.2 if chao else 0.06)
		for g in gotas:
			var p: int = g["p"]
			var k: Color = CORES_JOG[p]
			match int(g["tipo"]):
				DOURADA:
					k = Color.WHITE if fmod(t, 0.12) < 0.06 else COR_OURO
				BOMBA:
					k = escala_c(COR_BOMBA, 0.55 + 0.45 * sin(t * 18.0))
			var cel := clampi(floori(float(g["y"])), 0, LADO - 1) * LADO + int(g["x"])
			cores[cel] = k
			var ant: int = g["ant"]
			if ant >= 0 and ant < LADO:
				var rastro := ant * LADO + int(g["x"])
				cores[rastro] = somar_c(cores[rastro], escala_c(k, 0.3))
		desenhar_efeitos(cores)

	func barra(p: int) -> float:
		var total := stat[p] + perdidas[p]
		return float(stat[p]) / float(total) if total > 0 else 0.0


# =============================================================================
#  3. PONG DE TOQUE
# =============================================================================
class Pong:
	extends Jogo

	var bolas: Array[Dictionary] = []
	var parede_cpu := false   # 1P: a metade de cima devolve sozinha
	var gols: Array[int] = [0, 0, 0, 0]
	var sofridos: Array[int] = [0, 0, 0, 0]

	func _init(n: int) -> void:
		super(n)
		nome = "PONG DE TOQUE"
		rotulo_stat = "rebatidas"
		dica = "Quando a bola chegar no seu lado, bata nela para devolver"

	func iniciar() -> void:
		parede_cpu = n_jog == 1
		bolas.append(nova_bola(randi() % 2, 1.6))

	## lado 0 = metade de cima, 1 = metade de baixo
	func nova_bola(lado_alvo: int, pausa: float) -> Dictionary:
		var vel_y := lerpf(4.0, 6.0, prog())
		var vx := randf_range(-2.2, 2.2)
		var rastro: Array[Vector2i] = []
		return {"pos": Vector2(6.0, 6.0), "vel": Vector2(vx, vel_y if lado_alvo == 1 else -vel_y),
			"pausa": pausa, "rastro": rastro}

	func lado_de(y: float) -> int:
		return 0 if y < 6.0 else 1

	func jogadores_do_lado(lado: int) -> Array[int]:
		var r: Array[int] = []
		for p in n_jog:
			if (borda(p) == 0) == (lado == 0):
				r.append(p)
		return r

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		if prog() > 0.5 and bolas.size() == 1:   # segunda bola na metade do jogo
			bolas.append(nova_bola(1 - lado_de((bolas[0]["pos"] as Vector2).y), 0.8))
			som(1568.0, 0.08)
		for b in bolas:
			if float(b["pausa"]) > 0.0:
				b["pausa"] = float(b["pausa"]) - dt
				continue
			var pos: Vector2 = b["pos"]
			var vel: Vector2 = b["vel"]
			pos += vel * dt
			if pos.x < 0.0:
				pos.x = -pos.x
				vel.x = absf(vel.x)
			elif pos.x > float(LADO) - 0.001:
				pos.x = 2.0 * float(LADO) - 0.002 - pos.x
				vel.x = -absf(vel.x)
			if parede_cpu and pos.y < 0.5 and vel.y < 0.0:
				pos.y = 0.5
				vel.y = absf(vel.y)
				som(440.0, 0.03)
			b["pos"] = pos
			b["vel"] = vel
			var cel := Vector2i(clampi(floori(pos.x), 0, LADO - 1), clampi(floori(pos.y), 0, LADO - 1))
			var rastro: Array[Vector2i] = b["rastro"]
			if rastro.is_empty() or rastro[0] != cel:
				rastro.push_front(cel)
				if rastro.size() > 3:
					rastro.pop_back()
			if pos.y < 0.0:
				gol(b, 0)
			elif pos.y >= float(LADO):
				gol(b, 1)

	## a bola passou pela borda do lado que_sofreu
	func gol(b: Dictionary, que_sofreu: int) -> void:
		var x := clampi(floori((b["pos"] as Vector2).x), 0, LADO - 1)
		var y := 0 if que_sofreu == 0 else LADO - 1
		for xx in LADO:
			piscar(y * LADO + xx, COR_BOMBA, 0.8)
		onda(y * LADO + x, COR_BOMBA)
		for p in jogadores_do_lado(que_sofreu):
			sofridos[p] += 1
		if n_jog == 1:
			somar_pontos(0, -200)
		else:
			for p in jogadores_do_lado(1 - que_sofreu):
				somar_pontos(p, 300)
				gols[p] += 1
		som(392.0, 0.1)
		som(262.0, 0.3)
		var nova := nova_bola(que_sofreu, 1.2)
		b["pos"] = nova["pos"]
		b["vel"] = nova["vel"]
		b["pausa"] = nova["pausa"]
		(b["rastro"] as Array).clear()

	func tocar(c: int) -> void:
		var x := c % LADO
		var y := c / LADO
		for b in bolas:
			if float(b["pausa"]) > 0.0:
				continue
			var pos: Vector2 = b["pos"]
			var vel: Vector2 = b["vel"]
			var lado := 0 if vel.y < 0.0 else 1          # lado que precisa rebater
			if lado_de(float(y)) != lado or lado_de(pos.y) != lado:
				continue
			if absf(x + 0.5 - pos.x) > 1.5 or absf(y + 0.5 - pos.y) > 1.6:
				continue
			var vel_nova := minf(vel.length() * 1.07, 13.0)
			var vx := clampf((pos.x - (x + 0.5)) * 3.0 + randf_range(-0.8, 0.8), -0.7 * vel_nova, 0.7 * vel_nova)
			var vy := sqrt(vel_nova * vel_nova - vx * vx)
			b["vel"] = Vector2(vx, vy if lado == 0 else -vy)
			var p := dono(c)
			if p >= 0:
				stat[p] += 1
				somar_pontos(p, 100)
			piscar(c, Color.WHITE)
			onda(c, COR_CIANO)
			som(minf(700.0 + vel_nova * 60.0, 2200.0), 0.05)
			return
		piscar(c, Color.WHITE, 0.15)

	func pintar(cores: PackedColorArray) -> void:
		for c in N:
			var p := dono(c)
			cores[c] = fundo_vazio(c) if p < 0 else escala_c(CORES_JOG[p], 0.08)
		if parede_cpu:
			for x in LADO:
				cores[x] = escala_c(COR_CIANO, 0.35)
		for b in bolas:
			var rastro: Array[Vector2i] = b["rastro"]
			for i in range(rastro.size() - 1, 0, -1):
				var r := rastro[i].y * LADO + rastro[i].x
				cores[r] = somar_c(cores[r], escala_c(COR_CIANO, 0.45 / i))
			var pos: Vector2 = b["pos"]
			var cel := clampi(floori(pos.y), 0, LADO - 1) * LADO + clampi(floori(pos.x), 0, LADO - 1)
			var piscando := float(b["pausa"]) > 0.0 and fmod(t, 0.3) < 0.15
			cores[cel] = escala_c(Color.WHITE, 0.25) if piscando else Color.WHITE
		desenhar_efeitos(cores)

	func texto_stat(p: int) -> String:
		if n_jog == 1:
			return "%d rebatidas" % stat[p]
		return "%d rebatidas · %d gols" % [stat[p], gols[p]]

	## proporcao de bolas que o seu lado devolveu
	func barra(p: int) -> float:
		var total := stat[p] + sofridos[p]
		return float(stat[p]) / float(total) if total > 0 else 0.0
