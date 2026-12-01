extends RefCounted
## GRID BLAST - os jogos da mesa.
##
## Cada jogo so enxerga a grade 12x12, as zonas dos jogadores e os toques.
## O mesmo jogo funciona com 1, 2 ou 4 jogadores sem mudar nada:
##   1P: P1 joga na metade de baixo (linhas 6-11); a de cima fica apagada.
##   2P: P1 na metade de cima (linhas 0-5), P2 na de baixo, frente a frente.
##   4P: um quadrante 6x6 por jogador (P1/P2 em cima, P3/P4 embaixo).
##
## O jogo avisa o main.gd do que aconteceu por duas listas:
##   sons    -> [nome do efeito, tom]           (som.gd toca)
##   eventos -> {"tipo": "pontos"/"anuncio"/"combo", ...}  (TV anima)
## Quem desenha a TV e cuida dos menus e o main.gd.

const LADO := 12
const N := 144
const CORES_JOG := [Color("#2F8BFF"), Color("#FF8A1F"), Color("#3BE37A"), Color("#E04BFF")]
const COR_CIANO := Color("#22E1FF")
const COR_ROSA := Color("#FF3EA5")
const COR_OURO := Color("#FFD447")
const COR_BOMBA := Color("#FF1E3C")

const NOMES := ["PINTA TERRITÓRIO", "CHUVA", "PONG DE TOQUE"]
const ETIQUETAS := ["ESTRATÉGIA", "REFLEXO", "DUELO"]
const CORES_MENU := [COR_ROSA, COR_CIANO, COR_OURO]
const RESUMOS := [
	"Pinte quadrados com a sua cor. A cada 8 você lança uma bomba de tinta na área de outro jogador.",
	"Gotas caem em direção à sua borda: bata antes que cheguem. A dourada vale mais. A vermelha é bomba!",
	"A bola cruza a mesa. Quando chegar no seu lado, bata nela para devolver. Deixou passar, é gol.",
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
	var sons: Array = []                     # [nome, tom]
	var eventos: Array[Dictionary] = []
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

	func som(nome_som: String, tom: float = 1.0) -> void:
		if sons.size() < 10:
			sons.append([nome_som, tom])

	## pontos que aparecem voando na TV saindo do quadrado c
	func ganhar(p: int, v: int, c: int) -> void:
		var antes := pontos[p]
		pontos[p] = maxi(0, pontos[p] + v)
		if eventos.size() < 40:
			eventos.append({"tipo": "pontos", "p": p, "v": pontos[p] - antes if v < 0 else v, "c": c})

	func anunciar(txt: String, cor: Color, c: int = -1) -> void:
		eventos.append({"tipo": "anuncio", "txt": txt, "cor": cor, "c": c})

	func piscar(c: int, cor: Color, forca: float = 1.0) -> void:
		if c < 0 or c >= N:
			return
		if forca >= flash[c]:
			flash[c] = forca
			flash_cor[c] = cor

	func onda(c: int, cor: Color, vel: float = 13.0, forca: float = 0.85) -> void:
		if ondas.size() >= 8:
			ondas.pop_front()
		ondas.append({"x": c % LADO + 0.5, "y": c / LADO + 0.5, "cor": cor, "t0": t, "vel": vel, "forca": forca})

	func atualizar_base(dt: float) -> void:
		t += dt
		for c in N:
			if flash[c] > 0.0:
				flash[c] = maxf(0.0, flash[c] - dt * 4.0)
		if t >= duracao:
			terminou = true

	## Fundo para a metade sem jogador (modo 1P): um brilho bem fraco que passeia
	func fundo_vazio(c: int) -> Color:
		var x := c % LADO
		var y := c / LADO
		var v := 0.02 + 0.025 * (0.5 + 0.5 * sin(t * 1.3 + x * 0.55 + y * 0.3))
		return Color(COR_CIANO.r * v, COR_CIANO.g * v, COR_CIANO.b * v)

	## Chao da zona do jogador: cor dele bem fraca, um pouco mais forte na borda dele
	func chao(c: int, p: int, base: float = 0.06) -> Color:
		var y := c / LADO
		var perto := 1.0 - absf(float(y - borda(p))) / 5.0
		var v := base * (0.75 + 0.5 * perto) * (0.9 + 0.1 * sin(t * 2.0 - perto * 3.0))
		var k: Color = CORES_JOG[p]
		return Color(k.r * v, k.g * v, k.b * v)

	func escala_c(c: Color, v: float) -> Color:
		return Color(c.r * v, c.g * v, c.b * v)

	func somar_c(a: Color, b: Color) -> Color:
		return Color(minf(a.r + b.r, 1.0), minf(a.g + b.g, 1.0), minf(a.b + b.b, 1.0))

	## acende um ponto "entre" quadrados (posicao continua em quadrados, 0..12):
	## a luz se divide entre os 4 vizinhos, e o movimento fica suave
	func ponto_suave(cores: PackedColorArray, pos: Vector2, cor: Color, forca: float = 1.0) -> void:
		var fx := pos.x - 0.5
		var fy := pos.y - 0.5
		var x0 := floori(fx)
		var y0 := floori(fy)
		var ax := fx - x0
		var ay := fy - y0
		for dy in 2:
			for dx in 2:
				var x := x0 + dx
				var y := y0 + dy
				if x < 0 or x >= LADO or y < 0 or y >= LADO:
					continue
				var w := (ax if dx == 1 else 1.0 - ax) * (ay if dy == 1 else 1.0 - ay)
				if w <= 0.01:
					continue
				var c := y * LADO + x
				cores[c] = somar_c(cores[c], escala_c(cor, pow(w, 0.55) * forca))

	func desenhar_efeitos(cores: PackedColorArray) -> void:
		for c in N:
			if flash[c] > 0.0:
				cores[c] = cores[c].lerp(flash_cor[c], minf(1.0, flash[c]))
		var vivas: Array[Dictionary] = []
		for o in ondas:
			var e: float = t - float(o["t0"])
			if e > 0.75:
				continue
			vivas.append(o)
			var raio: float = e * float(o["vel"])
			var forca: float = float(o["forca"]) * (1.0 - e / 0.75)
			var cor: Color = o["cor"]
			var ox: float = o["x"]
			var oy: float = o["y"]
			var y0 := maxi(0, floori(oy - raio - 1.5))
			var y1 := mini(LADO - 1, ceili(oy + raio + 1.5))
			var x0 := maxi(0, floori(ox - raio - 1.5))
			var x1 := mini(LADO - 1, ceili(ox + raio + 1.5))
			for y in range(y0, y1 + 1):
				for x in range(x0, x1 + 1):
					var d := Vector2(x + 0.5 - ox, y + 0.5 - oy).length()
					var a := exp(-pow((d - raio) / 0.8, 2.0)) * forca
					if a > 0.03:
						var c := y * LADO + x
						cores[c] = somar_c(cores[c], escala_c(cor, a))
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

	## texto curto embaixo da barra (ex.: "x2", "COMBO")
	func extra(_p: int) -> String:
		return ""


# =============================================================================
#  1. PINTA TERRITORIO
# =============================================================================
class Territorio:
	extends Jogo

	var cor := PackedInt32Array()          # -1 apagado, senao o jogador
	var apagando := PackedFloat32Array()   # > 0: piscando, vai apagar
	var pintado_em := PackedFloat32Array() # quando foi pintado (efeito de tinta fresca)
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
		pintado_em.resize(N)
		pintado_em.fill(-10.0)

	func tocar(c: int) -> void:
		var p := dono(c)
		if p < 0:
			return
		if cor[c] == p:
			if apagando[c] > 0.0:  # salvou um quadrado que ia apagar
				apagando[c] = 0.0
				piscar(c, Color.WHITE, 0.7)
				som("salva")
			return
		cor[c] = p
		apagando[c] = 0.0
		pintado_em[c] = t
		piscar(c, Color.WHITE)
		onda(c, CORES_JOG[p], 9.0, 0.35)
		som("pinta", 1.0 + 0.06 * carga[p])
		ganhar(p, 100, c)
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
				pintado_em[c] = t
				piscar(c, Color.WHITE, 0.9)
		onda(centro, CORES_JOG[p], 12.0, 1.0)
		som("bomba")
		anunciar("BOMBA DE TINTA!", CORES_JOG[p], centro)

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
				var fresco := clampf(1.0 - (t - pintado_em[c]) / 0.5, 0.0, 1.0)
				var brilho := 0.82 + 0.12 * sin(t * 2.4 + (c % LADO) * 0.6 + (c / LADO) * 0.4)
				k = escala_c(k, brilho).lerp(Color.WHITE, fresco * 0.35)
				if apagando[c] > 0.0 and fmod(apagando[c], 0.28) < 0.14:
					k = escala_c(k, 0.2)
				cores[c] = k
			elif p >= 0:
				cores[c] = chao(c, p, 0.07)
			else:
				cores[c] = fundo_vazio(c)
		desenhar_efeitos(cores)

	func barra(p: int) -> float:
		return float(stat[p]) / maxf(1.0, float(zona[p].size()))

	func extra(p: int) -> String:
		if n_jog == 1:
			return ""
		return "BOMBA EM %d" % (8 - carga[p])


# =============================================================================
#  2. CHUVA
# =============================================================================
class Chuva:
	extends Jogo

	const NORMAL := 0
	const DOURADA := 1
	const BOMBA := 2

	## gota: "y" e o centro da gota em quadrados (o centro do quadrado k e k + 0.5)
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
		var y0 := 5.5 if b == 0 else 6.5   # nasce no meio da mesa
		var r := randf()
		var tipo := NORMAL
		if r < 0.08:
			tipo = DOURADA
		elif prog() > 0.2 and r < 0.23:
			tipo = BOMBA
		var vel := lerpf(1.7, 4.6, prog())
		if tipo == DOURADA:
			vel *= 1.6
		gotas.append({"x": livres.pick_random(), "y": y0, "p": p, "tipo": tipo, "vel": vel, "dir": dir})

	func atualizar(dt: float) -> void:
		atualizar_base(dt)
		var restantes: Array[Dictionary] = []
		var qtd: Array[int] = [0, 0, 0, 0]
		for g in gotas:
			var y_novo: float = float(g["y"]) + float(g["dir"]) * float(g["vel"]) * dt
			g["y"] = y_novo
			var p: int = g["p"]
			var b := borda(p)
			var caiu := y_novo < -0.3 if b == 0 else y_novo > float(LADO) + 0.3
			if caiu:
				var cel := b * LADO + int(g["x"])
				if int(g["tipo"]) == BOMBA:
					piscar(cel, COR_BOMBA, 0.4)
				else:
					ganhar(p, -30, cel)
					if combo[p] >= 8:
						anunciar("COMBO PERDIDO", COR_BOMBA, cel)
					combo[p] = 0
					perdidas[p] += 1
					piscar(cel, COR_BOMBA, 1.0)
					som("erro")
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
			if absf(y + 0.5 - float(g["y"])) > 0.95:
				continue
			gotas.erase(g)
			var p: int = g["p"]
			if int(g["tipo"]) == BOMBA:
				ganhar(p, -100, c)
				combo[p] = 0
				piscar(c, COR_BOMBA, 1.0)
				onda(c, COR_BOMBA, 14.0, 1.0)
				som("bomba")
				anunciar("BOMBA!", COR_BOMBA, c)
				return
			var dist := absi(borda(p) - y)
			var m_antes := mult(p)
			combo[p] += 1
			stat[p] += 1
			var base := 150 if int(g["tipo"]) == DOURADA else 40
			ganhar(p, (base + 10 * dist) * mult(p), c)
			piscar(c, Color.WHITE)
			if int(g["tipo"]) == DOURADA:
				onda(c, COR_OURO, 13.0, 1.0)
				som("ouro")
			else:
				onda(c, CORES_JOG[p], 10.0, 0.4)
				som("gota", minf(1.0 + combo[p] * 0.025, 1.6))
			if mult(p) > m_antes:
				anunciar("COMBO ×%d" % mult(p), COR_OURO, c)
				som("combo")
			return
		piscar(c, Color.WHITE, 0.15)

	func pintar(cores: PackedColorArray) -> void:
		for c in N:
			var p := dono(c)
			if p < 0:
				cores[c] = fundo_vazio(c)
			else:
				var k := chao(c, p, 0.05)
				if c / LADO == borda(p):
					var m := mult(p)
					var base_cor: Color = CORES_JOG[p] if m == 1 else COR_OURO
					k = escala_c(base_cor, 0.16 + 0.05 * m + 0.05 * sin(t * (3.0 + m * 2.0) + (c % LADO) * 0.8))
				cores[c] = k
		for g in gotas:
			var p: int = g["p"]
			var k: Color = CORES_JOG[p].lerp(Color.WHITE, 0.15)
			match int(g["tipo"]):
				DOURADA:
					k = Color.WHITE if fmod(t, 0.12) < 0.06 else COR_OURO
				BOMBA:
					k = escala_c(COR_BOMBA, 0.55 + 0.45 * sin(t * 18.0))
			var x := float(g["x"]) + 0.5
			var y := float(g["y"])
			var dir := float(g["dir"])
			ponto_suave(cores, Vector2(x, y), k, 1.0)
			ponto_suave(cores, Vector2(x, y - dir * 0.9), k, 0.28)  # rastro
			ponto_suave(cores, Vector2(x, y - dir * 1.7), k, 0.1)
		desenhar_efeitos(cores)

	func barra(p: int) -> float:
		var total := stat[p] + perdidas[p]
		return float(stat[p]) / float(total) if total > 0 else 0.0

	func texto_stat(p: int) -> String:
		var total := stat[p] + perdidas[p]
		if total == 0:
			return "0 gotas"
		return "%d gotas · %d%% de acerto" % [stat[p], roundi(100.0 * stat[p] / total)]

	func extra(p: int) -> String:
		return "COMBO ×%d" % mult(p) if mult(p) > 1 else ""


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
		return {"pos": Vector2(6.0, 6.0), "vel": Vector2(vx, vel_y if lado_alvo == 1 else -vel_y), "pausa": pausa}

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
			som("combo")
			anunciar("BOLA EXTRA!", COR_CIANO)
		for b in bolas:
			if float(b["pausa"]) > 0.0:
				b["pausa"] = float(b["pausa"]) - dt
				continue
			var pos: Vector2 = b["pos"]
			var vel: Vector2 = b["vel"]
			pos += vel * dt
			if pos.x < 0.5:
				pos.x = 1.0 - pos.x
				vel.x = absf(vel.x)
			elif pos.x > float(LADO) - 0.5:
				pos.x = 2.0 * (float(LADO) - 0.5) - pos.x
				vel.x = -absf(vel.x)
			if parede_cpu and pos.y < 1.0 and vel.y < 0.0:
				pos.y = 1.0
				vel.y = absf(vel.y)
				som("rebate", 0.8)
			b["pos"] = pos
			b["vel"] = vel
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
		onda(y * LADO + x, COR_BOMBA, 14.0, 1.0)
		for p in jogadores_do_lado(que_sofreu):
			sofridos[p] += 1
		if n_jog == 1:
			ganhar(0, -200, y * LADO + x)
			anunciar("PASSOU!", COR_BOMBA, y * LADO + x)
		else:
			var marcaram := jogadores_do_lado(1 - que_sofreu)
			for p in marcaram:
				ganhar(p, 300, y * LADO + x)
				gols[p] += 1
			if marcaram.size() == 1:
				anunciar("GOL DO P%d!" % (marcaram[0] + 1), CORES_JOG[marcaram[0]], y * LADO + x)
			else:
				anunciar("GOL!", COR_OURO, y * LADO + x)
		som("gol")
		var nova := nova_bola(que_sofreu, 1.2)
		b["pos"] = nova["pos"]
		b["vel"] = nova["vel"]
		b["pausa"] = nova["pausa"]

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
				ganhar(p, 100, c)
			piscar(c, Color.WHITE)
			onda(c, COR_CIANO, 13.0, 0.9)
			som("rebate", minf(0.9 + vel_nova * 0.035, 1.5))
			return
		piscar(c, Color.WHITE, 0.15)

	func pintar(cores: PackedColorArray) -> void:
		for c in N:
			var p := dono(c)
			cores[c] = fundo_vazio(c) if p < 0 else chao(c, p, 0.07)
		if parede_cpu:
			for x in LADO:
				cores[x] = escala_c(COR_CIANO, 0.25 + 0.12 * sin(t * 4.0 + x * 0.7))
		# linha do meio
		for x in LADO:
			if x % 2 == 0:
				for y in [5, 6]:
					var c: int = y * LADO + x
					cores[c] = somar_c(cores[c], Color(0.035, 0.035, 0.045))
		for b in bolas:
			var pos: Vector2 = b["pos"]
			var vel: Vector2 = b["vel"]
			if float(b["pausa"]) > 0.0:
				var v := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 14.0))
				ponto_suave(cores, pos, escala_c(Color.WHITE, v), 1.0)
				continue
			var dir := vel.normalized()
			ponto_suave(cores, pos - dir * 0.8, COR_CIANO, 0.35)
			ponto_suave(cores, pos - dir * 1.6, COR_CIANO, 0.15)
			ponto_suave(cores, pos, Color.WHITE, 1.0)
		desenhar_efeitos(cores)

	func texto_stat(p: int) -> String:
		if n_jog == 1:
			return "%d rebatidas" % stat[p]
		return "%d rebatidas · %d gols" % [stat[p], gols[p]]

	## proporcao de bolas que o seu lado devolveu
	func barra(p: int) -> float:
		var total := stat[p] + sofridos[p]
		return float(stat[p]) / float(total) if total > 0 else 0.0
