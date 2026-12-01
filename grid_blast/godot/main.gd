extends Node2D
## GRID BLAST - jogo principal (roda na TV Box Android ou no PC).
##
## Este script cuida de tudo que nao e regra de jogo:
##   - fluxo: vitrine -> quantos jogadores -> qual jogo -> 3-2-1 -> jogo -> fim
##   - menus desenhados na propria mesa (toque na faixa)
##   - placar da TV em 1920x1080 (escala sozinho para qualquer tela)
##   - mesa virtual para testar sem hardware (clique nos quadrados)
##   - som gerado por codigo (sem arquivos) e recordes salvos
##
## Atalhos no PC: V = mostra/esconde a mesa virtual, Esc = volta para a vitrine.
## Linha de comando (depois de --): --esp=IP  --mesa-virtual  --sem-mesa-virtual

const Mesa := preload("res://mesa.gd")
const Jogos := preload("res://jogos.gd")

const W := 1920.0
const H := 1080.0
const LADO := 12
const N := 144
const PONTOS_POR_TICKET := 500
const ARQUIVO_RECORDES := "user://grid_blast.cfg"

const FUNDO := Color("#070A14")
const CARTAO := Color("#101629")
const PAINEL := Color("#131A2C")
const TRILHO := Color("#1E2640")
const TEXTO2 := Color("#C9D2E8")
const TEXTO3 := Color("#9AA6C4")
const CIANO := Color("#22E1FF")
const ROSA := Color("#FF3EA5")
const OURO := Color("#FFD447")
const ESCURO := Color("#070A14")
const AVISO := Color("#FF4D4D")

const OPCOES_JOG := [1, 2, 4]
const CORES_FAIXA_JOG := [CIANO, ROSA, OURO]
const TEXTO_JOG := ["1 JOGADOR", "2 JOGADORES", "4 JOGADORES"]
const DESCR_JOG := [
	"Joga na metade da frente da mesa. A outra metade fica apagada.",
	"Frente a frente: cada um defende a metade do seu lado.",
	"Dois de cada lado: um quadrante 6 × 6 para cada jogador.",
]

## Fonte 3x5 para os numeros desenhados na mesa (bit 2 = coluna da esquerda)
const FONTE := [[7, 5, 5, 5, 7], [2, 6, 2, 2, 7], [7, 1, 7, 4, 7], [7, 1, 7, 1, 7], [5, 5, 7, 1, 1],
	[7, 4, 7, 1, 7], [7, 4, 7, 5, 7], [7, 1, 1, 1, 1], [7, 5, 7, 5, 7], [7, 5, 7, 1, 7]]

enum { ATRACAO, JOGADORES, ESCOLHA, CONTAGEM, JOGO, FIM }

var mesa: Mesa
var jogo: Jogos.Jogo = null
var estado := ATRACAO
var t := 0.0
var t_estado := 0.0
var n_jog := 1
var indice_jogo := 0
var ranking: Array[int] = []
var empate := false
var novo_recorde := false
var mesa_virtual := false
var recordes := {}

var f_titulo: SystemFont
var f_texto: SystemFont
var _caixa := StyleBoxFlat.new()
var _rect_tabuleiro := Rect2()
var _ultimo_bip := -1
var _fogos: Array[Dictionary] = []
var _prox_fogo := 0.0

# som
const TAXA_SOM := 22050.0
var _som_pb: AudioStreamGeneratorPlayback = null
var _fila_som: Array[Vector2] = []
var _som_freq := 0.0
var _som_resta := 0.0
var _som_fase := 0.0


func _ready() -> void:
	var ip := ""
	mesa_virtual = OS.has_feature("pc")
	var autoteste := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--esp="):
			ip = a.substr(6)
		elif a == "--mesa-virtual":
			mesa_virtual = true
		elif a == "--sem-mesa-virtual":
			mesa_virtual = false
		elif a == "--autoteste" or a == "--observar":
			autoteste = true
	mesa = Mesa.new()
	mesa.iniciar(ip)
	_criar_fontes()
	_iniciar_som()
	_carregar_recordes()
	if autoteste:
		var teste: Node = load("res://ferramentas/teste_auto.gd").new()
		add_child(teste)


# =============================================================================
#  LACO PRINCIPAL
# =============================================================================

func _process(delta: float) -> void:
	t += delta
	t_estado += delta
	mesa.atualizar()
	for c in mesa.pegar_toques():
		_tocar(c)
	_atualizar_estado(delta)
	_pintar_mesa()
	if jogo != null:
		for s in jogo.sons:
			tocar_som(s.x, s.y)
		jogo.sons.clear()
	_som_processar()
	queue_redraw()


func _mudar(e: int) -> void:
	estado = e
	t_estado = 0.0
	match e:
		ATRACAO:
			jogo = null
		CONTAGEM:
			jogo = Jogos.criar(indice_jogo, n_jog)
			_ultimo_bip = -1
		JOGO:
			_ultimo_bip = -1
			_melodia([[523, 0.09], [659, 0.09], [784, 0.09], [1047, 0.25]])
		FIM:
			_fechar_partida()


func _tocar(c: int) -> void:
	if estado != JOGO and t_estado < 0.35:
		return  # evita que o mesmo tapa conte duas vezes ao trocar de tela
	var faixa := (c % LADO) / 4
	match estado:
		ATRACAO:
			_melodia([[988, 0.06], [1319, 0.1]])
			_mudar(JOGADORES)
		JOGADORES:
			n_jog = OPCOES_JOG[faixa]
			_melodia([[988, 0.06], [1319, 0.1]])
			_mudar(ESCOLHA)
		ESCOLHA:
			indice_jogo = faixa
			_melodia([[1319, 0.06], [1760, 0.1]])
			_mudar(CONTAGEM)
		JOGO:
			jogo.tocar(c)
		FIM:
			if t_estado > 3.0:
				_melodia([[988, 0.06], [1319, 0.1]])
				_mudar(JOGADORES)


func _atualizar_estado(delta: float) -> void:
	match estado:
		JOGADORES, ESCOLHA:
			if t_estado > 25.0:
				_mudar(ATRACAO)
		CONTAGEM:
			var s := int(t_estado)
			if s != _ultimo_bip and s < 3:
				_ultimo_bip = s
				tocar_som(880.0, 0.12)
			if t_estado >= 3.0:
				_mudar(JOGO)
		JOGO:
			jogo.atualizar(delta)
			var resta := int(ceil(jogo.duracao - jogo.t))
			if resta <= 10 and resta != _ultimo_bip and resta > 0:
				_ultimo_bip = resta
				tocar_som(1400.0, 0.03)
			if jogo.terminou:
				_mudar(FIM)
		FIM:
			if t_estado > 12.0:
				_mudar(ATRACAO)


func _fechar_partida() -> void:
	ranking.clear()
	for p in n_jog:
		ranking.append(p)
	ranking.sort_custom(func(a: int, b: int) -> bool: return jogo.pontos[a] > jogo.pontos[b])
	empate = n_jog > 1 and jogo.pontos[ranking[0]] == jogo.pontos[ranking[1]]
	var melhor := jogo.pontos[ranking[0]]
	var chave := "%d_%d" % [indice_jogo, n_jog]
	novo_recorde = melhor > int(recordes.get(chave, 0))
	if novo_recorde:
		recordes[chave] = melhor
		_salvar_recordes()
		_melodia([[784, 0.09], [988, 0.09], [1175, 0.09], [1568, 0.09], [0, 0.05], [1175, 0.09], [1568, 0.09], [2093, 0.45]])
	else:
		_melodia([[523, 0.12], [659, 0.12], [784, 0.12], [1047, 0.2], [0, 0.06], [784, 0.12], [1047, 0.4]])
	print("FIM %s %dP pontos=%s ranking=%s" % [jogo.nome, n_jog, str(jogo.pontos.slice(0, n_jog)), str(ranking)])


func tickets(pontos: int) -> int:
	return int(round(float(pontos) / PONTOS_POR_TICKET))


# =============================================================================
#  A MESA (cores dos 144 quadrados)
# =============================================================================

func _pintar_mesa() -> void:
	var cores := mesa.cores
	match estado:
		ATRACAO:
			for c in N:
				var x := c % LADO
				var y := c / LADO
				var h := fmod(t * 0.07 + x * 0.035 + y * 0.025, 1.0)
				var v := 0.22 + 0.18 * sin(t * 2.2 - (x + y) * 0.45)
				cores[c] = Color.from_hsv(h, 0.85, v)
		JOGADORES:
			_pintar_faixas(cores, CORES_FAIXA_JOG, [1, 2, 4])
		ESCOLHA:
			_pintar_faixas(cores, Jogos.CORES_MENU, [1, 2, 3])
		CONTAGEM:
			for c in N:
				var p := Jogos.dono_da_celula(c, n_jog)
				cores[c] = Jogos.escala(Jogos.CORES_JOG[p], 0.18) if p >= 0 else Color.BLACK
			var d := clampi(3 - int(t_estado), 1, 3)
			for p in n_jog:
				_digito_na_zona(cores, d, p)
		JOGO:
			jogo.pintar(cores)
		FIM:
			_pintar_fim(cores)


func _pintar_faixas(cores: PackedColorArray, lista_cores: Array, numeros: Array) -> void:
	for c in N:
		var f := (c % LADO) / 4
		var k: Color = lista_cores[f]
		cores[c] = Jogos.escala(k, 0.14 + 0.08 * sin(t * 3.0 + f * 2.1))
	for f in 3:
		var k: Color = lista_cores[f]
		_digito(cores, numeros[f], f * 4, 1, true, k)       # lido de cima
		_digito(cores, numeros[f], f * 4 + 1, 6, false, k)  # lido de baixo


func _digito_na_zona(cores: PackedColorArray, d: int, p: int) -> void:
	var x0 := 99
	var x1 := -1
	var y0 := 99
	for c in N:
		if Jogos.dono_da_celula(c, n_jog) == p:
			x0 = mini(x0, c % LADO)
			x1 = maxi(x1, c % LADO)
			y0 = mini(y0, c / LADO)
	var de_cima := Jogos.borda_do_jogador(p, n_jog) == 0
	var x := x0 + (x1 - x0 + 1 - 3) / 2
	_digito(cores, d, x, y0 if de_cima else y0 + 1, de_cima, Color.WHITE)


## de_cima = lido por quem esta na borda de cima (o numero fica girado 180 graus)
func _digito(cores: PackedColorArray, d: int, x0: int, y0: int, de_cima: bool, cor: Color) -> void:
	var linhas: Array = FONTE[d]
	for gy in 5:
		for gx in 3:
			if (int(linhas[gy]) >> (2 - gx)) & 1 == 0:
				continue
			var x := x0 + (2 - gx if de_cima else gx)
			var y := y0 + (4 - gy if de_cima else gy)
			if x >= 0 and x < LADO and y >= 0 and y < LADO:
				cores[y * LADO + x] = cor


func _pintar_fim(cores: PackedColorArray) -> void:
	var k: Color = Color.WHITE if empate else Jogos.CORES_JOG[ranking[0]]
	if jogo is Jogos.Territorio:
		jogo.pintar(cores)  # mostra como a mesa terminou
		var v := 0.5 + 0.5 * sin(t * 5.0)
		for c in N:
			if (jogo as Jogos.Territorio).cor[c] == ranking[0] and not empate:
				cores[c] = Jogos.escala(k, 0.55 + 0.45 * v)
	else:
		var v := 0.18 + 0.12 * sin(t * 3.0)
		cores.fill(Jogos.escala(k, v))
	# fogos de artificio
	_prox_fogo -= get_process_delta_time()
	if _prox_fogo <= 0.0 and t_estado < 9.0:
		_prox_fogo = 0.28
		_fogos.append({"x": randi() % LADO, "y": randi() % LADO, "t0": t,
			"cor": k if randf() < 0.7 else Color.WHITE})
	var vivos: Array[Dictionary] = []
	for f in _fogos:
		var e: float = t - float(f["t0"])
		if e > 0.7:
			continue
		vivos.append(f)
		var cor: Color = f["cor"]
		for c in N:
			var d := Vector2(c % LADO - int(f["x"]), c / LADO - int(f["y"])).length()
			if absf(d - e * 12.0) < 0.75:
				cores[c] = Jogos.somar(cores[c], Jogos.escala(cor, 0.9 * (1.0 - e / 0.7)))
	_fogos = vivos


# =============================================================================
#  TV
# =============================================================================

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), FUNDO)
	match estado:
		ATRACAO:
			_tela_atracao()
		JOGADORES:
			_tela_jogadores()
		ESCOLHA:
			_tela_escolha()
		CONTAGEM:
			_tela_contagem()
		JOGO, FIM:
			_tela_placar()
	_rodape()
	if mesa_virtual:
		_mesa_virtual()


func _area() -> Rect2:
	var larg := W - 144.0 - (720.0 if mesa_virtual else 0.0)
	return Rect2(72, 170, larg, 790)


func _cabecalho(subtitulo: String) -> void:
	var x := 72.0
	var base := 54.0 + f_titulo.get_ascent(60)
	draw_string(f_titulo, Vector2(x, base), "GRID", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color.WHITE)
	x += _larg("GRID ", 60, f_titulo)
	draw_string(f_titulo, Vector2(x, base), "BLAST", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, CIANO)
	x += _larg("BLAST", 60, f_titulo) + 30.0
	draw_string(f_texto, Vector2(x, base), subtitulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, TEXTO3)


func _rodape() -> void:
	var y := H - 46.0
	var dica := ""
	match estado:
		ATRACAO:
			dica = "Toque em qualquer quadrado da mesa para começar"
		JOGADORES, ESCOLHA:
			dica = "Toque na faixa da mesa com o número  ·  volta ao início em %ds" % int(ceil(25.0 - t_estado))
		CONTAGEM, JOGO:
			dica = jogo.dica
		FIM:
			dica = "Toque na mesa para jogar de novo" if t_estado > 3.0 else ""
	draw_string(f_texto, Vector2(72, y), dica, HORIZONTAL_ALIGNMENT_LEFT, W - 820.0, 24, TEXTO3)
	draw_string(f_texto, Vector2(0, y), "LAZER & SPORT", HORIZONTAL_ALIGNMENT_RIGHT, W - 72.0, 24, CIANO)
	var status: String
	var cor: Color
	if mesa.conectada():
		status = "● MESA OK · %d/12 sensores" % mesa.numero_sensores()
		cor = TEXTO3
	else:
		status = "● MESA DESCONECTADA · Wi-Fi GRIDBLAST"
		cor = AVISO
	var larg_marca := _larg("LAZER & SPORT", 24, f_texto)
	draw_string(f_texto, Vector2(0, y), status, HORIZONTAL_ALIGNMENT_RIGHT, W - 72.0 - larg_marca - 40.0, 20, cor)


# ---- vitrine ----------------------------------------------------------------

func _tela_atracao() -> void:
	# mosaico da mesa ao fundo
	var cel := 72.0
	var gap := 10.0
	var lado := LADO * cel + (LADO - 1) * gap
	var o := Vector2((W - lado) / 2.0, (H - lado) / 2.0 - 40.0)
	for c in N:
		var k := mesa.cores[c]
		k.a = 0.35
		draw_rect(Rect2(o + Vector2(c % LADO, c / LADO) * (cel + gap), Vector2(cel, cel)), k)
	draw_rect(Rect2(0, 0, W, H), Color(FUNDO, 0.55))
	var base := 420.0
	var lg := _larg("GRID ", 210, f_titulo)
	var lb := _larg("BLAST", 210, f_titulo)
	var x := (W - lg - lb) / 2.0
	draw_string(f_titulo, Vector2(x, base), "GRID", HORIZONTAL_ALIGNMENT_LEFT, -1, 210, Color.WHITE)
	draw_string(f_titulo, Vector2(x + lg, base), "BLAST", HORIZONTAL_ALIGNMENT_LEFT, -1, 210, CIANO)
	draw_string(f_texto, Vector2(0, base + 70), "MESA ARCADE  ·  1, 2 OU 4 JOGADORES", HORIZONTAL_ALIGNMENT_CENTER, W, 34, TEXTO2)
	var pulso := Color(ROSA, 0.55 + 0.45 * sin(t * 4.0))
	draw_string(f_titulo, Vector2(0, base + 200), "TOQUE NA MESA PARA JOGAR", HORIZONTAL_ALIGNMENT_CENTER, W, 56, pulso)
	# recordes
	var larg := 520.0
	var gap2 := 36.0
	var x0 := (W - 3 * larg - 2 * gap2) / 2.0
	for j in 3:
		var r := Rect2(x0 + j * (larg + gap2), 760, larg, 150)
		var k: Color = Jogos.CORES_MENU[j]
		_caixa_desenhar(r, CARTAO, 24, k, 8)
		var melhor := 0
		for n in OPCOES_JOG:
			melhor = maxi(melhor, int(recordes.get("%d_%d" % [j, n], 0)))
		draw_string(f_texto, r.position + Vector2(32, 58), Jogos.NOMES[j], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
		draw_string(f_texto, r.position + Vector2(32, 112), "RECORDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, TEXTO3)
		draw_string(f_titulo, r.position + Vector2(0, 122), _milhar(melhor), HORIZONTAL_ALIGNMENT_RIGHT, larg - 32, 56, k)


# ---- quantos jogadores / qual jogo -------------------------------------------

func _tela_jogadores() -> void:
	_cabecalho("ESCOLHA")
	var a := _area()
	draw_string(f_titulo, Vector2(a.position.x, 250), "QUANTOS JOGADORES?", HORIZONTAL_ALIGNMENT_CENTER, a.size.x, 72, Color.WHITE)
	var cartoes := _colunas(Rect2(a.position.x, 310, a.size.x, 600), 3, 36.0)
	for i in 3:
		var r: Rect2 = cartoes[i]
		var k: Color = CORES_FAIXA_JOG[i]
		_caixa_desenhar(r, CARTAO, 27, k, 10, k if fmod(t, 1.2) < 0.6 else Color(0, 0, 0, 0), 24)
		draw_string(f_titulo, r.position + Vector2(0, 260), str(OPCOES_JOG[i]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 230, k)
		draw_string(f_titulo, r.position + Vector2(0, 360), TEXTO_JOG[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 44, Color.WHITE)
		draw_multiline_string(f_texto, r.position + Vector2(40, 430), DESCR_JOG[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 80, 26, 4, TEXTO2)
		draw_string(f_texto, r.position + Vector2(0, r.size.y - 34), "faixa %d da mesa" % (i + 1), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, TEXTO3)


func _tela_escolha() -> void:
	_cabecalho("%d %s" % [n_jog, "JOGADOR" if n_jog == 1 else "JOGADORES"])
	var a := _area()
	draw_string(f_titulo, Vector2(a.position.x, 250), "ESCOLHA O JOGO", HORIZONTAL_ALIGNMENT_CENTER, a.size.x, 72, Color.WHITE)
	var cartoes := _colunas(Rect2(a.position.x, 310, a.size.x, 600), 3, 36.0)
	for i in 3:
		var r: Rect2 = cartoes[i]
		var k: Color = Jogos.CORES_MENU[i]
		_caixa_desenhar(r, CARTAO, 27, k, 10)
		draw_string(f_titulo, r.position + Vector2(40, 170), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 150, k)
		var tam := 44 if _larg(Jogos.NOMES[i], 44, f_titulo) < r.size.x - 80 else 34
		draw_string(f_titulo, r.position + Vector2(40, 250), Jogos.NOMES[i], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 80, tam, Color.WHITE)
		draw_multiline_string(f_texto, r.position + Vector2(40, 310), Jogos.RESUMOS[i], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 80, 25, 7, TEXTO2)
		var rec := int(recordes.get("%d_%d" % [i, n_jog], 0))
		draw_string(f_texto, r.position + Vector2(40, r.size.y - 34), "Recorde (%dP): %s" % [n_jog, _milhar(rec)], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, TEXTO3)


func _tela_contagem() -> void:
	_cabecalho("%s · %d %s" % [jogo.nome, n_jog, "JOGADOR" if n_jog == 1 else "JOGADORES"])
	var a := _area()
	var d := clampi(3 - int(t_estado), 1, 3)
	var escala := 1.0 + 0.25 * (1.0 - fmod(t_estado, 1.0))
	draw_string(f_titulo, Vector2(a.position.x, 280), "PREPARE-SE", HORIZONTAL_ALIGNMENT_CENTER, a.size.x, 64, TEXTO2)
	draw_string(f_titulo, Vector2(a.position.x, 700), str(d), HORIZONTAL_ALIGNMENT_CENTER, a.size.x, int(380 * escala), ROSA)
	draw_string(f_texto, Vector2(a.position.x, 830), jogo.dica, HORIZONTAL_ALIGNMENT_CENTER, a.size.x, 32, TEXTO2)


# ---- placar (jogo e fim) -------------------------------------------------------

func _tela_placar() -> void:
	_cabecalho("%s · %d %s" % [jogo.nome, n_jog, "JOGADOR" if n_jog == 1 else "JOGADORES"])
	# tempo
	var resta := maxi(0, int(ceil(jogo.duracao - jogo.t)))
	var tb := Rect2(W - 72 - 330, 36, 330, 104)
	_caixa_desenhar(tb, PAINEL, 21, ROSA, 0, Color(0, 0, 0, 0), 0, 3)
	draw_string(f_texto, tb.position + Vector2(30, 64), "TEMPO", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, TEXTO2)
	var cor_tempo := ROSA if resta > 10 or fmod(t, 0.5) < 0.3 else Color.WHITE
	draw_string(f_titulo, tb.position + Vector2(0, 78), "%d:%02d" % [resta / 60, resta % 60], HORIZONTAL_ALIGNMENT_RIGHT, tb.size.x - 30, 66, cor_tempo)

	var a := _area()
	if estado == FIM:
		_faixa_vencedor(Rect2(a.position.x, a.position.y, a.size.x, 120))
		a = Rect2(a.position.x, a.position.y + 150, a.size.x, a.size.y - 150)
	var colunas := n_jog
	if n_jog == 4 and a.size.x < 1500.0:
		colunas = 2
	var linhas := ceili(float(n_jog) / colunas)
	var gap := 30.0
	var alt := (a.size.y - (linhas - 1) * gap) / linhas
	var larg := (a.size.x - (colunas - 1) * gap) / colunas
	if n_jog == 1:
		larg = minf(larg, 900.0)
	var ordem := _posicoes()
	for p in n_jog:
		var col := p % colunas
		var lin := p / colunas
		var x := a.position.x + col * (larg + gap)
		if n_jog == 1:
			x = a.position.x + (a.size.x - larg) / 2.0
		_cartao_jogador(Rect2(x, a.position.y + lin * (alt + gap), larg, alt), p, ordem[p])


## posicao de cada jogador (0 = primeiro), empates dividem a posicao
func _posicoes() -> Array[int]:
	var r: Array[int] = [0, 0, 0, 0]
	for p in n_jog:
		for q in n_jog:
			if jogo.pontos[q] > jogo.pontos[p]:
				r[p] += 1
	return r


func _cartao_jogador(r: Rect2, p: int, posicao: int) -> void:
	var k: Color = Jogos.CORES_JOG[p]
	var lider := posicao == 0 and n_jog > 1 and jogo.pontos[p] > 0
	_caixa_desenhar(r, CARTAO, 27, k, 9, Color(k, 0.55) if lider else Color(0, 0, 0, 0), 36 if lider else 0)
	var pad := 36.0
	var compacto := r.size.y < 330.0
	# selo P1 + posicao
	var selo := Rect2(r.position + Vector2(pad, pad + 6), Vector2(_larg("P%d" % (p + 1), 33, f_titulo) + 42, 56))
	_caixa_desenhar(selo, k, 15)
	draw_string(f_titulo, selo.position + Vector2(0, 41), "P%d" % (p + 1), HORIZONTAL_ALIGNMENT_CENTER, selo.size.x, 33, ESCURO)
	if n_jog > 1:
		draw_string(f_titulo, r.position + Vector2(0, pad + 48), "%dº" % (posicao + 1), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - pad, 30, OURO)
	# pontos
	var txt := _milhar(jogo.pontos[p])
	var tam := 112 if not compacto else 84
	while tam > 40 and _larg(txt, tam, f_titulo) > r.size.x - 2 * pad:
		tam -= 6
	var y_pontos := r.position.y + (r.size.y * 0.52 if not compacto else 168.0)
	draw_string(f_titulo, Vector2(r.position.x + pad, y_pontos), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)
	# barra
	var yb := r.position.y + r.size.y - (150.0 if not compacto else 112.0)
	var trilho := Rect2(r.position.x + pad, yb, r.size.x - 2 * pad, 21)
	_caixa_desenhar(trilho, TRILHO, 10)
	var f := clampf(jogo.barra(p), 0.0, 1.0)
	if f > 0.0:
		_caixa_desenhar(Rect2(trilho.position, Vector2(maxf(21.0, trilho.size.x * f), 21)), k, 10)
	draw_string(f_texto, Vector2(r.position.x + pad, yb + 58), jogo.texto_stat(p), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 2 * pad, 25, TEXTO2)
	var tk := tickets(jogo.pontos[p])
	draw_string(f_texto, Vector2(r.position.x + pad, yb + 96), "%d %s" % [tk, "ticket" if tk == 1 else "tickets"], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, TEXTO3)


func _faixa_vencedor(r: Rect2) -> void:
	var k: Color = Color.WHITE if empate else Jogos.CORES_JOG[ranking[0]]
	_caixa_desenhar(r, k, 24, Color(0, 0, 0, 0), 0, Color(k, 0.5), 30)
	var txt: String
	if n_jog == 1:
		txt = "FIM!  %s PONTOS  ·  %d TICKETS" % [_milhar(jogo.pontos[0]), tickets(jogo.pontos[0])]
	elif empate:
		txt = "EMPATE!"
	else:
		txt = "P%d VENCEU!" % (ranking[0] + 1)
	draw_string(f_titulo, r.position + Vector2(40, 82), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 60, ESCURO)
	if novo_recorde:
		var chip := Rect2(r.end.x - 380, r.position.y + 26, 340, 68)
		_caixa_desenhar(chip, ESCURO if fmod(t, 0.8) < 0.4 else OURO, 18)
		draw_string(f_titulo, chip.position + Vector2(0, 48), "NOVO RECORDE!", HORIZONTAL_ALIGNMENT_CENTER, chip.size.x,
			34, OURO if fmod(t, 0.8) < 0.4 else ESCURO)


# ---- mesa virtual (teste sem hardware) --------------------------------------

func _mesa_virtual() -> void:
	var painel := Rect2(W - 72 - 680, 170, 680, 790)
	_caixa_desenhar(painel, Color("#0D1120"), 18, ROSA, 0, Color(ROSA, 0.25), 24, 3)
	draw_string(f_texto, painel.position + Vector2(30, 48), "MESA VIRTUAL · clique para tocar (V esconde)", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, TEXTO3)
	var gap := 7.0
	var cel := (620.0 - (LADO - 1) * gap) / LADO
	var o := painel.position + Vector2(30, 120)
	_rect_tabuleiro = Rect2(o, Vector2(620, 620))
	draw_rect(_rect_tabuleiro.grow(6), Color.BLACK)
	for c in N:
		var r := Rect2(o + Vector2(c % LADO, c / LADO) * (cel + gap), Vector2(cel, cel))
		var k := mesa.cores[c]
		var apagado := Color("#1A2033")
		draw_rect(r, Color(apagado.r + k.r, apagado.g + k.g, apagado.b + k.b))
		if mesa.tocados[c] == 1:
			draw_rect(r.grow(2), Color.WHITE, false, 3.0)
	var lado_txt := "lado de cima (P1/P2)" if n_jog != 1 else "lado de cima (sem jogador)"
	draw_string(f_texto, o + Vector2(0, -16), lado_txt, HORIZONTAL_ALIGNMENT_CENTER, 620, 18, TEXTO3)
	draw_string(f_texto, o + Vector2(0, 652), "lado de baixo (P3/P4, 1P)" if n_jog != 2 else "lado de baixo (P2)", HORIZONTAL_ALIGNMENT_CENTER, 620, 18, TEXTO3)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_V:
				mesa_virtual = not mesa_virtual
			KEY_ESCAPE:
				_mudar(ATRACAO)
		return
	if not mesa_virtual:
		return
	var apertou: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not apertou:
		return
	var pos: Vector2 = make_input_local(event).position
	if _rect_tabuleiro.has_point(pos):
		var rel := (pos - _rect_tabuleiro.position) / _rect_tabuleiro.size * LADO
		mesa.injetar_toque(clampi(int(rel.y), 0, LADO - 1) * LADO + clampi(int(rel.x), 0, LADO - 1))


# =============================================================================
#  AJUDANTES DE DESENHO
# =============================================================================

func _criar_fontes() -> void:
	f_titulo = SystemFont.new()
	f_titulo.font_names = PackedStringArray(["Space Grotesk", "Inter", "Roboto", "Noto Sans", "DejaVu Sans", "sans-serif"])
	f_titulo.font_weight = 700
	f_texto = SystemFont.new()
	f_texto.font_names = PackedStringArray(["Inter", "Roboto", "Noto Sans", "DejaVu Sans", "sans-serif"])
	f_texto.font_weight = 600


func _larg(s: String, tam: int, f: Font) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x


## Caixa arredondada. cor_borda + topo = faixa colorida em cima do cartao;
## brilho = sombra colorida em volta; borda = contorno em todos os lados.
func _caixa_desenhar(r: Rect2, cor: Color, raio: int, cor_borda: Color = Color(0, 0, 0, 0), topo: int = 0,
		cor_brilho: Color = Color(0, 0, 0, 0), brilho: int = 0, borda: int = 0) -> void:
	_caixa.bg_color = cor
	_caixa.set_corner_radius_all(raio)
	_caixa.border_color = cor_borda
	_caixa.set_border_width_all(borda)
	if topo > 0:
		_caixa.border_width_top = topo
	_caixa.shadow_color = cor_brilho
	_caixa.shadow_size = brilho
	_caixa.anti_aliasing = true
	draw_style_box(_caixa, r)


func _colunas(r: Rect2, n: int, gap: float) -> Array[Rect2]:
	var larg := (r.size.x - (n - 1) * gap) / n
	var lista: Array[Rect2] = []
	for i in n:
		lista.append(Rect2(r.position.x + i * (larg + gap), r.position.y, larg, r.size.y))
	return lista


func _milhar(n: int) -> String:
	var s := str(absi(n))
	var r := ""
	while s.length() > 3:
		r = "." + s.substr(s.length() - 3) + r
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + r


# =============================================================================
#  SOM (sintetizado: onda quadrada, sem arquivos de audio)
# =============================================================================

func _iniciar_som() -> void:
	var gerador := AudioStreamGenerator.new()
	gerador.mix_rate = TAXA_SOM
	gerador.buffer_length = 0.12
	var player := AudioStreamPlayer.new()
	player.stream = gerador
	player.volume_db = -6.0
	add_child(player)
	player.play()
	_som_pb = player.get_stream_playback() as AudioStreamGeneratorPlayback


func tocar_som(freq: float, dur: float) -> void:
	if _fila_som.size() < 12:
		_fila_som.append(Vector2(freq, dur))


func _melodia(notas: Array) -> void:
	_fila_som.clear()
	_som_resta = 0.0
	for n in notas:
		tocar_som(float(n[0]), float(n[1]))


func _som_processar() -> void:
	if _som_pb == null:
		return
	var livres := _som_pb.get_frames_available()
	if livres <= 0:
		return
	var buf := PackedVector2Array()
	buf.resize(livres)
	for i in livres:
		if _som_resta <= 0.0:
			if _fila_som.is_empty():
				break  # o resto do buffer ja e silencio
			var nota: Vector2 = _fila_som.pop_front()
			_som_freq = nota.x
			_som_resta = nota.y
		var s := 0.0
		if _som_freq > 0.0:
			_som_fase = fmod(_som_fase + _som_freq / TAXA_SOM, 1.0)
			s = (0.2 if _som_fase < 0.5 else -0.2) * minf(1.0, _som_resta * 80.0)
		_som_resta -= 1.0 / TAXA_SOM
		buf[i] = Vector2(s, s)
	_som_pb.push_buffer(buf)


# =============================================================================
#  RECORDES
# =============================================================================

func _carregar_recordes() -> void:
	var cf := ConfigFile.new()
	if cf.load(ARQUIVO_RECORDES) != OK or not cf.has_section("recordes"):
		return
	for k in cf.get_section_keys("recordes"):
		recordes[k] = int(cf.get_value("recordes", k, 0))


func _salvar_recordes() -> void:
	var cf := ConfigFile.new()
	for k in recordes:
		cf.set_value("recordes", k, recordes[k])
	cf.save(ARQUIVO_RECORDES)
