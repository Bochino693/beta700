extends Node2D
## GRID BLAST - jogo principal (Godot 3.6, renderizador GLES2).
##
## Fluxo: vitrine -> ENTRADA (cada jogador bate no ponto aceso da sua posicao:
## um toque, um jogador) -> ESCOLHA do jogo (6 paineis na mesa, cada jogador
## vota tocando) -> partida em 3 NIVEIS do jogo escolhido (antes de cada um:
## nome do nivel e 3, 2, 1) -> resultado.
##
## Modos de operacao (menu do operador, config.gd): LIVRE, FICHA (cada
## jogador gasta uma ficha para entrar; as que sobram ficam guardadas) e
## EVENTO (cada jogador preenche nome, idade, telefone e cidade).
##
## A TV e desenhada em camadas (nos filhos deste no):
##   fundo (imagem) -> fundo vivo (aditivo) -> paineis/textos -> mesa ->
##   brilhos (aditivo) -> textos da frente -> transicao -> mesa virtual (PC)
##   -> cadastro -> menu do operador
## Tudo leve para TV Box: nada de shader nem efeito de tela cheia.
##
## Controle remoto: MENU (ou segurar OK 2 s na vitrine) abre o menu do
## operador. No PC: clique na mesa da TV para tocar; teclas 1-4 = ponto de
## entrada de cada jogador; F = +1 ficha; M ou F1 = menu; V = mesa virtual;
## Esc = vitrine. Linha de comando (depois de --): --esp=IP --mesa-virtual
## --sem-musica

const Mesa = preload("res://mesa.gd")
const Jogos = preload("res://jogos.gd")
const Arte = preload("res://arte.gd")
const Espelho = preload("res://espelho.gd")
const Som = preload("res://som.gd")
const Config = preload("res://config.gd")
const MenuOperador = preload("res://menu_operador.gd")
const Cadastro = preload("res://cadastro.gd")
const FundoVivo = preload("res://fundo_vivo.gd")

# ============================== AJUSTES =======================================
## Mesa 3D na TV (veja espelho.gd): 1 = torre do lado da coluna 0.
## A mesa PLANA (padrao, de frente como no jogo original) usa o giro 0:
## P1 em cima a esquerda, P2 em cima a direita, P3 e P4 embaixo.
const GIRO_ESPELHO := 1
const MUSICA_LIGADA := true
const ESPERA_ENTRADA := 10.0    # segundos para entrar depois do primeiro jogador
const TEMPO_ESCOLHA := 12.0     # segundos para votar no jogo
const ARQUIVO_RECORDES := "user://grid_blast.cfg"
# ==============================================================================

const W := 1920.0
const H := 1080.0
const LADO := 12
const N := 144
const DURACAO_TRANSICAO := 0.8
const LETRAS := {"G": [7, 4, 5, 5, 7], "R": [6, 5, 6, 5, 5], "I": [7, 2, 2, 2, 7], "D": [6, 5, 5, 5, 6],
	"B": [6, 5, 6, 5, 6], "L": [4, 4, 4, 4, 7], "A": [2, 5, 7, 5, 5], "S": [7, 4, 7, 1, 7], "T": [7, 2, 2, 2, 2],
	" ": [0, 0, 0, 0, 0]}
const PALETA := [Color("#22E1FF"), Color("#2F8BFF"), Color("#8B5CFF"), Color("#FF3EA5")]
const CANTOS := [0, 11, 143, 132]   # toque secreto na vitrine: abre o menu do operador

enum { ATRACAO, ENTRADA, CONTAGEM, JOGO, FIM, ESCOLHA }   # CONTAGEM nao e mais usada

var mesa
var arte
var espelho
var som
var config
var menu
var cadastro
var fundo
var partida = null
var estado = ATRACAO
var t = 0.0
var t_estado = 0.0
var entrou = [false, false, false, false]
var t_entrou = [-9.0, -9.0, -9.0, -9.0]
var nomes = ["", "", "", ""]          # modo evento: primeiro nome de cada jogador
var cadastro_id = [-1, -1, -1, -1]    # modo evento: id do cadastro de cada jogador
var _fila_cadastro = []               # jogadores esperando o formulario
var espera = 0.0
var votos = [-1, -1, -1, -1]          # escolha do jogo: painel de cada jogador
var jogo_escolhido = -1
var _cursor_escolha = 0
var ranking = []
var empate = false
var novo_recorde = false
var mesa_virtual = false
var recordes = []      # [{"pontos", "p", "data", "nome"}] os 5 melhores

# camadas da TV
var c_fundo: Node2D
var c_ui: Node2D
var c_mesa: Node2D
var c_luz: Node2D
var c_frente: Node2D
var c_transicao: Node2D
var c_virtual: Node2D
var _aditivo = CanvasItemMaterial.new()

# estado visual
var _t_trans0 = -10.0
var _ultimo_bip = -1
var _rect_tabuleiro = Rect2()
var _residuo = []
var _novo = []
var _esp_atual = [Vector2(1340, 600), 820.0, 600.0, 520.0, 0.0]
var _pontos_vis = [0.0, 0.0, 0.0, 0.0]
var _pulso = [0.0, 0.0, 0.0, 0.0]
var _seq = [0, 0, 0, 0]
var _t_ultimo_ponto = [-9.0, -9.0, -9.0, -9.0]
var _melhor_seq = [0, 0, 0, 0]
var _calor = []
var _tex_calor: ImageTexture = null
var _popups = []
var _anuncio = {}
var _confete = []
var _fogos = []
var _prox_fogo = 0.0
var _ondas_menu = []
var _letreiro = []
var _previa = []        # cores das miniaturas da vitrine (reaproveitado)
var _aviso = {}         # faixa de aviso na TV: {"txt", "cor", "t0"}
var _prox_chamariz = 30.0
var _t_chamariz = -99.0
var _cantos = []        # progresso do toque secreto nos cantos
var _t_ok = -1.0        # quando o OK do controle comecou a ser segurado
var _giro_atual = -1

# particulas (luz aditiva)
const MAX_PART := 160
var _part = []          # {"pos", "vel", "vida", "dur", "tam", "cor"}


func _ready() -> void:
	randomize()
	var ip = ""
	var autoteste = false
	var musica = MUSICA_LIGADA
	for a in OS.get_cmdline_args():
		if a.begins_with("--esp="):
			ip = a.substr(6, a.length() - 6)
		elif a == "--mesa-virtual":
			mesa_virtual = true
		elif a == "--sem-musica":
			musica = false
		elif a == "--autoteste" or a == "--observar":
			autoteste = true
	config = Config.new()
	add_child(config)
	mesa = Mesa.new()
	mesa.iniciar(ip)
	arte = Arte.new()
	espelho = Espelho.new(GIRO_ESPELHO)
	for i in N:
		_residuo.append(Color(0, 0, 0))
		_novo.append(Color(0, 0, 0))
		_calor.append(0)
	for i in 64:
		_previa.append(Color(0, 0, 0))
	_montar_letreiro("GRID BLAST  ")
	_aditivo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	c_fundo = _camada("_d_fundo")
	fundo = FundoVivo.new()
	fundo.tex = arte.tex_brilho
	add_child(fundo)
	c_ui = _camada("_d_ui")
	c_mesa = _camada("_d_mesa")
	c_luz = _camada("_d_luz", _aditivo)
	c_frente = _camada("_d_frente")
	c_transicao = _camada("_d_transicao")
	c_virtual = _camada("_d_virtual")
	cadastro = Cadastro.new()
	cadastro.arte = arte
	cadastro.visible = false
	add_child(cadastro)
	cadastro.connect("confirmado", self, "_cadastro_ok")
	cadastro.connect("cancelado", self, "_cadastro_cancelado")
	menu = MenuOperador.new()
	menu.arte = arte
	menu.config = config
	menu.visible = false
	add_child(menu)
	menu.connect("mudou", self, "_config_mudou")
	menu.connect("fechou", self, "_config_mudou")
	menu.connect("zerar_recordes", self, "_zerar_recordes")
	som = Som.new()
	som.musica_ligada = musica
	add_child(som)
	_config_mudou()
	_carregar_recordes()
	_prox_chamariz = float(config.chamariz_intervalo)
	_mudar(ATRACAO)
	if autoteste:
		var teste: Node = load("res://ferramentas/teste_auto.gd").new()
		add_child(teste)


func _camada(metodo: String, mat: Material = null) -> Node2D:
	var n = Node2D.new()
	if mat:
		n.material = mat
	add_child(n)
	n.connect("draw", self, metodo)
	return n


func _config_mudou() -> void:
	som.aplicar_volumes(config.db_musica(), config.db_efeitos())
	var g = 0 if config.mesa_tv == "plana" else GIRO_ESPELHO
	if g != _giro_atual:
		_giro_atual = g
		espelho.giro = g
		espelho._params = []   # recalcula os quadrados na proxima definicao


func _zerar_recordes() -> void:
	recordes = []
	_salvar_recordes()


func avisar(txt: String, k: Color) -> void:
	_aviso = {"txt": txt, "cor": k, "t0": t}


# =============================================================================
#  LACO PRINCIPAL
# =============================================================================

func _process(delta: float) -> void:
	t += delta
	t_estado += delta
	mesa.atualizar()
	if mesa.fichas_total >= 0:
		var novas = config.atualizar_moedeiro(mesa.boot_mesa, mesa.fichas_total)
		if novas > 0:
			_ficha_entrou(novas)
	for c in mesa.pegar_toques():
		if not menu.aberto:
			_tocar(c)
	if partida != null:
		partida.pressionados = mesa.tocados
	_atualizar_estado(delta)
	_pintar_mesa(delta)
	if partida != null:
		for s in partida.sons:
			som.tocar(s[0], s[1])
		partida.sons.clear()
		for e in partida.eventos:
			_evento(e)
		partida.eventos.clear()
	_atualizar_visual(delta)
	_atualizar_fundo(delta)
	if _t_ok >= 0.0 and t - _t_ok > 2.0 and estado == ATRACAO and not menu.aberto:
		_t_ok = -1.0
		menu.abrir()
	for n in [c_fundo, c_ui, c_mesa, c_luz, c_frente, c_transicao, c_virtual]:
		n.update()


func _atualizar_fundo(delta: float) -> void:
	var energia = 1.0
	var tinta = Color(1, 1, 1)
	match estado:
		ATRACAO:
			energia = 1.2 + (0.4 if t - _t_chamariz < 6.5 else 0.0)
		ENTRADA, ESCOLHA:
			energia = 1.0
		JOGO:
			energia = 0.75
			if partida != null and partida.ativos.size() > 1:
				var l = partida.lider()
				if partida.pontos[l] > 0:
					tinta = Jogos.CORES_JOG[l]
		FIM:
			energia = 1.3
			if not ranking.empty() and not empate:
				tinta = Jogos.CORES_JOG[ranking[0]]
	fundo.energia = lerp(fundo.energia, energia, 1.0 - exp(-delta * 2.0))
	fundo.tinta = fundo.tinta.linear_interpolate(tinta, 1.0 - exp(-delta * 1.5))
	fundo.batida = som.batida()
	fundo.atualizar(delta)


func _mudar(e: int) -> void:
	estado = e
	t_estado = 0.0
	_t_trans0 = t
	match e:
		ATRACAO:
			partida = null
			cadastro.fechar()
			_fila_cadastro = []
			som.musica("vitrine")
		ENTRADA:
			partida = null
			entrou = [false, false, false, false]
			t_entrou = [-9.0, -9.0, -9.0, -9.0]
			nomes = ["", "", "", ""]
			cadastro_id = [-1, -1, -1, -1]
			_fila_cadastro = []
			espera = 0.0
			som.musica("vitrine")
		ESCOLHA:
			votos = [-1, -1, -1, -1]
			jogo_escolhido = -1
			espera = TEMPO_ESCOLHA
			_ultimo_bip = -1
			som.musica("vitrine")
		JOGO:
			var lista = []
			for p in 4:
				if entrou[p]:
					lista.append(p)
			if jogo_escolhido < 0:
				jogo_escolhido = randi() % Jogos.JOGOS.size()
			partida = Jogos.Partida.new(lista, jogo_escolhido, float(config.tempo_nivel))
			partida.pressionados = mesa.tocados
			_ultimo_bip = -1
			_preparar_partida()
			som.musica("jogo", 0.8)
		FIM:
			som.musica("", 0.4)
			som.tocar("fim")
			_fechar_partida()


func _preparar_partida() -> void:
	for p in 4:
		_pontos_vis[p] = 0.0
		_pulso[p] = 0.0
		_seq[p] = 0
		_melhor_seq[p] = 0
	for c in N:
		_calor[c] = 0
	_popups.clear()
	_anuncio = {}


## alguem bateu na mesa
func _tocar(c: int) -> void:
	if estado != JOGO and estado != ENTRADA and estado != ESCOLHA and t_estado < 0.35:
		return  # evita que o mesmo tapa conte duas vezes ao trocar de tela
	if estado != JOGO:
		_ondas_menu.append({"c": c, "t0": t, "cor": Color(1, 1, 1)})
	match estado:
		ATRACAO:
			if _toque_secreto(c):
				return
			if not config.pode_entrar():
				_sem_ficha()
				return
			_mudar(ENTRADA)
			_entrar(Jogos.entrada_em(c))
		ENTRADA:
			_entrar(Jogos.entrada_em(c))
		ESCOLHA:
			_votar(c)
		JOGO:
			_calor[c] += 1
			partida.tocar(c)
			_faiscas(espelho.tela_da_celula(c), Color(1, 1, 1), 5, 240.0, 24.0)
		FIM:
			if t_estado > 3.0:
				if not config.pode_entrar():
					_sem_ficha()
					return
				_mudar(ENTRADA)
				_entrar(Jogos.entrada_em(c))


## tocar os 4 cantos em sequencia na vitrine abre o menu do operador
func _toque_secreto(c: int) -> bool:
	if not CANTOS.has(c):
		_cantos = []
		return false
	if _cantos.empty() or t - float(_cantos.back()[1]) > 3.0:
		_cantos = []
	var esperado: int = CANTOS[_cantos.size()]
	if c == esperado:
		_cantos.append([c, t])
		if _cantos.size() == CANTOS.size():
			_cantos = []
			menu.abrir()
		return true
	_cantos = [] if c != CANTOS[0] else [[c, t]]
	return c == CANTOS[0]


func _sem_ficha() -> void:
	som.tocar("sem_ficha")
	avisar("INSIRA SUA FICHA PARA JOGAR", Arte.OURO)


func _ficha_entrou(n: int) -> void:
	som.tocar("ficha")
	avisar("+%d FICHA%s  ·  %d GUARDADA%s" % [n, "S" if n > 1 else "", config.fichas, "S" if config.fichas != 1 else ""],
		Arte.OURO)
	for i in 30:
		_faiscas(Vector2(rand_range(300, W - 300), rand_range(250, 700)), Arte.OURO, 1, 420.0, 30.0)
	if estado == ATRACAO or (estado == FIM and t_estado > 3.0):
		if config.pode_entrar():
			_mudar(ENTRADA)   # a ficha libera os pontos de entrada na mesa
	elif estado == ENTRADA:
		espera = max(espera, 6.0)


## um jogador bateu no ponto de entrada dele
func _entrar(p: int) -> void:
	if p < 0 or entrou[p]:
		return
	if not config.gastar_ficha():
		_sem_ficha()
		return
	entrou[p] = true
	t_entrou[p] = t
	som.tocar("entrou", 1.0 + 0.06 * p)
	var n = 0
	for q in 4:
		if entrou[q]:
			n += 1
	if n == 1:
		espera = ESPERA_ENTRADA
	else:
		espera = max(espera, 6.0)
	if n == 4:
		espera = min(espera, 2.0)
	_faiscas(espelho.tela_da_celula(Jogos.celulas_entrada(p)[0]), Jogos.CORES_JOG[p], 24, 520.0, 40.0)
	if config.modo_evento():
		_fila_cadastro.append(p)
		_abrir_proximo_cadastro()


func _abrir_proximo_cadastro() -> void:
	if cadastro.aberto or _fila_cadastro.empty():
		return
	var p: int = _fila_cadastro.pop_front()
	cadastro.abrir(p, Jogos.CORES_JOG[p])


func _cadastro_ok(p: int, dados: Dictionary) -> void:
	var c = config.novo_cadastro(dados["nome"], dados["idade"], dados["telefone"], dados["cidade"])
	cadastro_id[p] = int(c["id"])
	nomes[p] = str(dados["nome"]).split(" ")[0].to_upper()
	som.tocar("selecionar")
	avisar("BEM-VINDO, %s!" % nomes[p], Jogos.CORES_JOG[p])
	espera = max(espera, 5.0)
	_abrir_proximo_cadastro()


func _cadastro_cancelado(p: int) -> void:
	entrou[p] = false
	espera = max(espera, 5.0)
	_abrir_proximo_cadastro()


func _cadastros_pendentes() -> bool:
	if not config.modo_evento():
		return false
	if cadastro.aberto or not _fila_cadastro.empty():
		return true
	return false


func _votar(c: int) -> void:
	if partida_ativos().empty():
		return
	var painel = Jogos.painel_em(c)
	# quem vota: o dono do quadrante tocado; se nao estiver jogando, o primeiro sem voto
	var p = Jogos.quadrante(c)
	if not entrou[p]:
		p = -1
		for q in 4:
			if entrou[q] and votos[q] < 0:
				p = q
				break
		if p < 0:
			for q in 4:
				if entrou[q]:
					p = q
					break
	if p < 0:
		return
	votos[p] = painel
	_cursor_escolha = painel
	som.tocar("voto", 1.0 + 0.08 * painel)
	var todos = true
	for q in partida_ativos():
		todos = todos and votos[q] >= 0
	if todos:
		espera = min(espera, 1.4)


func partida_ativos() -> Array:
	var r = []
	for p in 4:
		if entrou[p]:
			r.append(p)
	return r


## o jogo mais votado (empate: sorteio entre os empatados)
func _apurar() -> int:
	var conta = []
	for i in Jogos.JOGOS.size():
		conta.append(0)
	for p in 4:
		if entrou[p] and votos[p] >= 0:
			conta[votos[p]] += 1
	var maior = 0
	for v in conta:
		maior = int(max(maior, v))
	var lista = []
	for i in conta.size():
		if conta[i] == maior:
			lista.append(i)
	return lista[randi() % lista.size()]


func _atualizar_estado(delta: float) -> void:
	match estado:
		ATRACAO:
			if config.chamariz and not menu.aberto:
				_prox_chamariz -= delta
				if _prox_chamariz <= 0.0:
					_prox_chamariz = float(config.chamariz_intervalo)
					_t_chamariz = t
					som.tocar("chamariz")
		ENTRADA:
			var algum = false
			for p in 4:
				algum = algum or entrou[p]
			if _cadastros_pendentes():
				t_estado = min(t_estado, 5.0)
				return
			if algum:
				var antes = espera
				espera -= delta
				if int(ceil(espera)) != int(ceil(antes)) and espera > 0.0 and espera <= 3.0:
					som.tocar("conta")
				if espera <= 0.0:
					_mudar(ESCOLHA)
			elif t_estado > 25.0:
				_mudar(ATRACAO)
		ESCOLHA:
			var antes = espera
			espera -= delta
			if int(ceil(espera)) != int(ceil(antes)) and espera > 0.0 and espera <= 3.0:
				som.tocar("tique")
			if espera <= 0.0:
				jogo_escolhido = _apurar()
				som.tocar("escolha")
				avisar(Jogos.JOGOS[jogo_escolhido]["nome"], Jogos.JOGOS[jogo_escolhido]["cor"])
				_mudar(JOGO)
		JOGO:
			partida.atualizar(delta)
			if partida.intervalo <= 0.0 and partida.fase == partida.total_fases() - 1:
				var resta = int(ceil(partida.resta_fase()))
				if resta <= 5 and resta != _ultimo_bip and resta > 0:
					_ultimo_bip = resta
					som.tocar("tique" if resta > 3 else "conta")
				som.ritmo(1.04 if resta <= 10 else 1.0)
			if partida.terminou:
				_mudar(FIM)
		FIM:
			if t_estado > 0.9 and t_estado - delta <= 0.9:
				som.tocar("recorde" if novo_recorde else "vitoria")
			if t_estado > 13.0:
				_mudar(ATRACAO)


func _fechar_partida() -> void:
	ranking = partida.ativos.duplicate()
	ranking.sort_custom(self, "_maior_pontos")
	empate = ranking.size() > 1 and partida.pontos[ranking[0]] == partida.pontos[ranking[1]]
	var melhor: int = partida.pontos[ranking[0]]
	novo_recorde = recordes.empty() or melhor > int(recordes[0]["pontos"])
	for p in partida.ativos:
		recordes.append({"pontos": partida.pontos[p], "p": p, "data": _data_hoje(), "nome": nomes[p],
			"jogo": partida.nome_jogo()})
		if cadastro_id[p] >= 0:
			config.registrar_pontos(cadastro_id[p], partida.nome_jogo(), partida.pontos[p])
	recordes.sort_custom(self, "_maior_recorde")
	while recordes.size() > 5:
		recordes.pop_back()
	_salvar_recordes()
	for p in 4:
		_pontos_vis[p] = 0.0
	_confete.clear()
	var k: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
	var cores = [k, k, Arte.OURO, Color(1, 1, 1), Arte.CIANO, Arte.ROSA]
	for i in 90:
		_confete.append({"x": randf() * W, "y": -randf() * 900.0 - 40.0, "vx": rand_range(-60, 60),
			"vy": rand_range(160, 340), "giro": randf() * TAU, "vg": rand_range(-6, 6),
			"tam": rand_range(10, 22), "cor": cores[randi() % cores.size()], "fase": randf() * TAU})
	_tex_calor = _textura_calor()
	print("FIM jogo=%s pontos=%s ranking=%s" % [partida.nome_jogo(), str(partida.pontos), str(ranking)])


func _maior_pontos(a: int, b: int) -> bool:
	return partida.pontos[a] > partida.pontos[b]


func _maior_recorde(a: Dictionary, b: Dictionary) -> bool:
	return int(a["pontos"]) > int(b["pontos"])


func _data_hoje() -> String:
	var d = OS.get_date()
	return "%02d/%02d" % [d["day"], d["month"]]


func tickets(pontos: int) -> int:
	return int(round(float(pontos) / max(1, config.pontos_ticket)))


## nome do jogador para mostrar (modo evento) ou "P1"
func rotulo_jogador(p: int) -> String:
	return nomes[p] if nomes[p] != "" else "P%d" % (p + 1)


## eventos da partida -> animacoes da TV
func _evento(e: Dictionary) -> void:
	var c: int = e.get("c", -1)
	var pos: Vector2 = espelho.tela_da_celula(c) if c >= 0 else Vector2(W * 0.5, 520)
	match e["tipo"]:
		"pontos":
			var p: int = e["p"]
			var v: int = e["v"]
			var k: Color = Jogos.CORES_JOG[p]
			if v > 0:
				_pulso[p] = 1.0
				_popup(pos, "+%d" % v, k, 44)
				_faiscas(pos, k, 8, 360.0, 32.0)
				if t - _t_ultimo_ponto[p] < 1.1:
					_seq[p] += 1
				else:
					_seq[p] = 1
				_t_ultimo_ponto[p] = t
				_melhor_seq[p] = int(max(_melhor_seq[p], _seq[p]))
			else:
				_popup(pos, "%d" % v, Arte.PERIGO, 44)
				_seq[p] = 0
		"anuncio":
			_anuncio = {"txt": e["txt"], "cor": e["cor"], "t0": t}
			if c >= 0:
				_faiscas(pos, e["cor"], 26, 600.0, 44.0)
		"fase":
			_anuncio = {}


func _popup(pos: Vector2, txt: String, k: Color, tam: int, dur: float = 1.0) -> void:
	if _popups.size() > 20:
		_popups.pop_front()
	_popups.append({"pos": pos, "txt": txt, "cor": k, "tam": tam, "t0": t, "dur": dur})


# =============================================================================
#  A MESA (cores dos 144 quadrados)
# =============================================================================

func _pintar_mesa(delta: float) -> void:
	var cores = _novo
	match estado:
		ATRACAO:
			_pintar_vitrine(cores)
		ENTRADA:
			_pintar_entrada(cores)
		ESCOLHA:
			_pintar_escolha(cores)
		JOGO:
			partida.pintar(cores)
		FIM:
			_pintar_fim(cores, delta)
	if estado == ATRACAO and t - _t_chamariz < 6.5:
		_pintar_chamariz(cores, t - _t_chamariz)
	if estado != JOGO:
		_pintar_ondas_menu(cores)
	# rastro de luz: o que apaga, apaga suave (movimento mais bonito nos LEDs)
	var k = exp(-delta * 14.0)
	for c in N:
		var a: Color = cores[c]
		var b: Color = _residuo[c]
		var r = Color(max(a.r, b.r * k), max(a.g, b.g * k), max(a.b, b.b * k))
		_residuo[c] = r
		mesa.cores[c] = r


func _paleta(u: float) -> Color:
	u = fposmod(u, 1.0) * PALETA.size()
	var i = int(u)
	var a: Color = PALETA[i]
	var b: Color = PALETA[(i + 1) % PALETA.size()]
	return a.linear_interpolate(b, u - i)


func _montar_letreiro(s: String) -> void:
	_letreiro = []
	for i in s.length():
		var g: Array = LETRAS.get(s[i], LETRAS[" "])
		for col in 3:
			var bits = 0
			for r in 5:
				if (int(g[r]) >> (2 - col)) & 1:
					bits |= 1 << r
			_letreiro.append(bits)
		_letreiro.append(0)


## vitrine da mesa: 4 animacoes que se revezam (troca suave a cada 8 s)
func _pintar_vitrine(cores: Array) -> void:
	var ciclo = 8.0
	var k = int(t / ciclo) % 4
	var f = fmod(t, ciclo)
	var mistura: float = clamp(f - (ciclo - 1.0), 0.0, 1.0)
	for c in N:
		var a = _padrao(k, c)
		if mistura > 0.0:
			a = a.linear_interpolate(_padrao((k + 1) % 4, c), mistura)
		cores[c] = a
	if randf() < get_process_delta_time() * 1.6:
		_ondas_menu.append({"c": randi() % N, "t0": t, "cor": _paleta(randf())})


func _padrao(k: int, c: int) -> Color:
	var x = c % LADO
	var y = c / LADO
	match k:
		0:  # aurora
			var v = 0.16 + 0.12 * sin(t * 2.0 - (x + y) * 0.45)
			return Jogos.escala(_paleta(t * 0.05 + x * 0.035 + y * 0.025), v)
		1:  # espiral
			var d = Vector2(x - 5.5, y - 5.5)
			var ang = atan2(d.y, d.x)
			var v = 0.5 + 0.5 * sin(ang * 3.0 + d.length() * 0.9 - t * 3.0)
			return Jogos.escala(_paleta(d.length() * 0.06 - t * 0.08), 0.04 + 0.3 * pow(v, 3.0))
		2:  # letreiro GRID BLAST (lido dos dois lados da mesa)
			var o = int(t * 7.0)
			var tam = _letreiro.size()
			if y >= 6 and y <= 10:
				if (int(_letreiro[(x + o) % tam]) >> (y - 6)) & 1:
					return Jogos.escala(_paleta(x * 0.06 + t * 0.1), 0.55)
			elif y >= 1 and y <= 5:
				if (int(_letreiro[((LADO - 1 - x) + o) % tam]) >> (5 - y)) & 1:
					return Jogos.escala(_paleta(0.5 + x * 0.06 + t * 0.1), 0.55)
			return Jogos.escala(Arte.VIOLETA, 0.025 + 0.015 * sin(t * 2.0 + x * 0.5))
		_:  # chuva de estrelas
			var fase = fmod(t * (0.35 + 0.05 * (x % 3)) + x * 0.37, 1.0)
			var cabeca = fase * 14.0 - 1.0
			var dist = cabeca - y
			if dist >= 0.0 and dist < 4.0:
				return Jogos.escala(_paleta(x * 0.08), 0.5 * pow(1.0 - dist / 4.0, 1.6))
			return Color(0.01, 0.012, 0.025)


func _pintar_ondas_menu(cores: Array) -> void:
	var vivas = []
	for o in _ondas_menu:
		var e: float = t - float(o["t0"])
		if e > 0.9:
			continue
		vivas.append(o)
		var c0: int = o["c"]
		var ox = c0 % LADO + 0.5
		var oy = c0 / LADO + 0.5
		var raio = e * 11.0
		var forca = 0.7 * (1.0 - e / 0.9)
		var k: Color = o["cor"]
		for c in N:
			var d = Vector2(c % LADO + 0.5 - ox, c / LADO + 0.5 - oy).length()
			var a = exp(-pow((d - raio) / 0.9, 2.0)) * forca
			if a > 0.03:
				cores[c] = Jogos.somar(cores[c], Jogos.escala(k, a))
	_ondas_menu = vivas


## entrada: os 4 pontos acesos, um na posicao de cada jogador
func _pintar_entrada(cores: Array) -> void:
	for c in N:
		var x = c % LADO
		var y = c / LADO
		var v = 0.02 + 0.02 * sin(t * 2.0 + x * 0.4 + y * 0.3)
		cores[c] = Jogos.escala(Arte.VIOLETA, v)
	for p in 4:
		var k: Color = Jogos.CORES_JOG[p]
		var o: Vector2 = Jogos.PONTOS_ENTRADA[p]
		var livre: bool = config.pode_entrar()
		# moldura de luz em volta do ponto (convida a bater)
		if not entrou[p] and livre:
			var giro = int(t * 10.0) % 12
			var borda = []
			for i in 4:
				borda.append(Vector2(o.x - 1 + i, o.y - 1))
			for i in 4:
				borda.append(Vector2(o.x + 2, o.y - 1 + i))
			for i in 4:
				borda.append(Vector2(o.x + 2 - i, o.y + 2))
			for i in 4:
				borda.append(Vector2(o.x - 1, o.y + 2 - i))
			for i in borda.size():
				var q: Vector2 = borda[i]
				if q.x < 0 or q.x >= LADO or q.y < 0 or q.y >= LADO:
					continue
				var dist = posmod(i - giro, 16)
				if dist < 4:
					var cel = int(q.y) * LADO + int(q.x)
					cores[cel] = Jogos.escala(k, 0.7 * (1.0 - dist / 4.0))
		for cel in Jogos.celulas_entrada(p):
			if entrou[p]:
				var e: float = t - t_entrou[p]
				cores[cel] = Color(1, 1, 1) if e < 0.25 else k
			elif livre:
				cores[cel] = Jogos.escala(k, 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 5.0 + p)))
			else:
				cores[cel] = Jogos.escala(k, 0.08)   # sem ficha: ponto apagado


## fim: a cor de quem venceu toma a mesa inteira, com fogos
func _pintar_fim(cores: Array, delta: float) -> void:
	var k: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
	for c in N:
		var x = c % LADO
		var y = c / LADO
		var d = Vector2(x - 5.5, y - 5.5).length()
		var cheio: float = clamp(t_estado * 6.0 - d, 0.0, 1.0)
		var v = 0.12 + (0.45 + 0.15 * sin(t * 4.0 - d * 0.8)) * cheio
		cores[c] = Jogos.escala(k, v)
	_prox_fogo -= delta
	if _prox_fogo <= 0.0 and t_estado < 10.0 and t_estado > 1.2:
		_prox_fogo = 0.35
		_fogos.append({"x": rand_range(1.5, 10.5), "y": rand_range(1.5, 10.5), "t0": t,
			"cor": Color(1, 1, 1) if randf() < 0.5 else Arte.OURO})
	var vivos = []
	for fg in _fogos:
		var e: float = t - float(fg["t0"])
		if e > 0.8:
			continue
		vivos.append(fg)
		var cor: Color = fg["cor"]
		var raio = e * 10.0
		for c in N:
			var d = Vector2(c % LADO + 0.5 - float(fg["x"]), c / LADO + 0.5 - float(fg["y"])).length()
			var a = exp(-pow((d - raio) / 0.8, 2.0)) * (1.0 - e / 0.8)
			if a > 0.03:
				cores[c] = Jogos.somar(cores[c], Jogos.escala(cor, a))
	_fogos = vivos


## escolha do jogo: 6 paineis na mesa, cada um com uma previa animada do
## jogo; a borda acende na cor de quem votou nele
func _pintar_escolha(cores: Array) -> void:
	for i in Jogos.JOGOS.size():
		var k: Color = Jogos.JOGOS[i]["cor"]
		var cels: Array = Jogos.celulas_painel(i)
		var x0 = (i % 3) * 4
		var y0 = (i / 3) * 6
		var quem = []
		for p in 4:
			if entrou[p] and votos[p] == i:
				quem.append(p)
		var destaque = 1.0 if (not quem.empty() or i == _cursor_escolha) else 0.6
		for c in cels:
			var lx = c % LADO - x0
			var ly = c / LADO - y0
			var borda = lx == 0 or lx == 3 or ly == 0 or ly == 5
			var v = 0.05 * destaque
			var cor = k
			if borda:
				v = 0.16 * destaque
				if not quem.empty():
					var idx = (lx + ly + int(t * 6.0)) % quem.size()
					cor = Jogos.CORES_JOG[quem[idx]]
					v = 0.55 + 0.25 * sin(t * 8.0 + lx + ly)
			cores[c] = Jogos.escala(cor, v)
		_previa_jogo(cores, i, x0, y0, k * destaque)


## animacao pequena dentro do painel, mostrando como e o jogo
func _previa_jogo(cores: Array, i: int, x0: int, y0: int, k: Color) -> void:
	var id: String = Jogos.JOGOS[i]["id"]
	var dentro = []   # celulas internas 2x4 do painel
	for ly in range(1, 5):
		for lx in range(1, 3):
			dentro.append((y0 + ly) * LADO + x0 + lx)
	match id:
		"caca":
			var a = int(t * 3.0)
			cores[dentro[(a * 5) % 8]] = k
			cores[dentro[(a * 3 + 4) % 8]] = Jogos.escala(k, 0.6)
		"faixa":
			var ly = 1 + int(t * 4.0) % 4
			for lx in range(1, 3):
				cores[(y0 + ly) * LADO + x0 + lx] = Jogos.COR_BOMBA
		"girando":
			var cam = [0, 1, 3, 5, 7, 6, 4, 2]
			var a = int(t * 5.0) % cam.size()
			cores[dentro[cam[a]]] = Jogos.COR_BOMBA
			cores[dentro[cam[(a + 4) % cam.size()]]] = Jogos.escala(k, 0.8)
		"memoria":
			var seq = [0, 5, 2, 7, 3, 6]
			var a = int(t * 2.5) % (seq.size() + 2)
			if a < seq.size():
				cores[dentro[seq[a]]] = Color(1, 1, 1).linear_interpolate(k, 0.4)
		"pinta":
			var n = int(fmod(t * 3.0, 11.0))
			for j in int(min(n, 8)):
				cores[dentro[j]] = Jogos.escala(k, 0.85)
		_:
			for j in dentro.size():
				cores[dentro[j]] = Jogos.escala(_paleta(t * 0.4 + j * 0.12), 0.7)


## chamariz da vitrine: ondas de cor varrendo a mesa no ritmo da vinheta
func _pintar_chamariz(cores: Array, e: float) -> void:
	var forca = Arte.sai(e / 0.3) * (1.0 - Arte.sai((e - 5.8) / 0.7))
	var s16 = 60.0 / 124.0 / 4.0
	var passo = int(e / s16)
	var pulso = exp(-fmod(e, s16 * 4.0) / 0.18)
	for c in N:
		var x = c % LADO
		var y = c / LADO
		var d = Vector2(x - 5.5, y - 5.5).length()
		var anel = exp(-pow(fmod(d - e * 7.0, 8.0) - 1.0, 2.0) / 1.5)
		var k = _paleta(d * 0.05 + e * 0.3)
		var v = (0.55 * anel + 0.25 * pulso) * forca
		if (x + y + passo) % 8 == 0:
			v += 0.35 * forca
		cores[c] = Jogos.somar(cores[c], Jogos.escala(k, v))


func _frente_chamariz(e: float) -> void:
	var ci = c_frente
	var a = Arte.sai(e / 0.25) * (1.0 - Arte.sai((e - 5.8) / 0.7))
	var esc = 1.0 + 0.5 * (1.0 - Arte.elastico(e / 0.8)) + 0.04 * exp(-fmod(e, 60.0 / 124.0) / 0.12)
	var txt = "VEM JOGAR!"
	if config.modo_ficha():
		txt = "INSIRA A FICHA!" if not config.pode_entrar() else "VEM JOGAR!"
	elif config.modo_evento():
		txt = "PARTICIPE!"
	var tam = arte.tam_que_cabe("titulo", txt, 120, 1200)
	var larg = arte.larg("titulo", txt, tam) + 160
	ci.draw_set_transform(Vector2(W * 0.5, 560), -0.04, Vector2(esc, esc))
	arte.caixa(ci, Rect2(-larg * 0.5, -tam * 0.85, larg, tam * 1.7), Color(0.02, 0.03, 0.07, 0.78 * a), tam * 0.85, 3,
		Arte.com_alfa(_paleta(e * 0.3), a), 40, Arte.com_alfa(_paleta(e * 0.3), 0.4 * a))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	arte.txt_escala(ci, "titulo", Vector2(W * 0.5, 560), txt, tam, Arte.com_alfa(Color(1, 1, 1), a), esc,
		Arte.com_alfa(_paleta(e * 0.3), a))


## faixa de aviso por cima de tudo (ficha inserida, sem ficha, boas-vindas...)
func _faixa_aviso() -> void:
	if _aviso.empty():
		return
	var e: float = t - float(_aviso["t0"])
	if e > 2.6:
		_aviso = {}
		return
	var ci = c_frente
	var a = Arte.sai(e / 0.2) * (1.0 - Arte.sai((e - 2.2) / 0.4))
	var k: Color = _aviso["cor"]
	var txt: String = _aviso["txt"]
	var tam = arte.tam_que_cabe("titulo", txt, 54, 1300)
	var w = arte.larg("titulo", txt, tam) + 140
	var esc = 1.0 + 0.25 * (1.0 - Arte.sai_volta(e / 0.35))
	ci.draw_set_transform(Vector2(W * 0.5, 540), 0.0, Vector2(esc, esc))
	arte.caixa(ci, Rect2(-w * 0.5, -60, w, 120), Color(0.03, 0.04, 0.09, 0.94 * a), 60, 3, Arte.com_alfa(k, a), 30,
		Arte.com_alfa(k, 0.35 * a))
	arte.txt_meio(ci, "titulo", Vector2(0, 0), txt, tam, Arte.com_alfa(Arte.clarear(k, 0.3), a), 0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# =============================================================================
#  ANIMACOES DA TV
# =============================================================================

func _atualizar_visual(delta: float) -> void:
	var alvo: Array = _alvo_espelho()
	var k = 1.0 - exp(-delta * 5.0)
	_esp_atual[0] = (_esp_atual[0] as Vector2).linear_interpolate(alvo[0], k)
	for i in range(1, 5):
		_esp_atual[i] = lerp(_esp_atual[i], alvo[i], k)
	espelho.definir(_esp_atual[0], _esp_atual[1], _esp_atual[2], _esp_atual[3])
	espelho.opacidade = _esp_atual[4]
	espelho.visivel = _esp_atual[4] > 0.01
	if partida != null:
		for p in 4:
			var alvo_p = float(partida.pontos[p])
			_pontos_vis[p] = lerp(_pontos_vis[p], alvo_p, 1.0 - exp(-delta * (10.0 if estado == JOGO else 2.2)))
			if abs(_pontos_vis[p] - alvo_p) < 0.6:
				_pontos_vis[p] = alvo_p
			_pulso[p] = max(0.0, _pulso[p] - delta * 3.0)
	var vivas = []
	for pt in _part:
		pt["vida"] = float(pt["vida"]) - delta
		if float(pt["vida"]) <= 0.0:
			continue
		pt["vel"] = (pt["vel"] as Vector2) * exp(-delta * 2.6) + Vector2(0, 260.0 * delta)
		pt["pos"] = (pt["pos"] as Vector2) + (pt["vel"] as Vector2) * delta
		vivas.append(pt)
	_part = vivas
	if estado == FIM and t_estado < 10.0 and fmod(t_estado, 0.6) < delta:
		var k2: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
		_faiscas(Vector2(rand_range(200, W - 200), rand_range(120, 480)), k2 if randf() < 0.6 else Arte.OURO,
			30, 700.0, 30.0)


## onde a mesa aparece na TV: [centro, largura da frente, do fundo, altura, opacidade]
func _alvo_espelho() -> Array:
	var plana: bool = config.mesa_tv == "plana"
	match estado:
		ATRACAO:
			if plana:
				return [Vector2(1360, 575 + 6.0 * sin(t * 0.9)), 620.0, 620.0, 620.0, 1.0]
			return [Vector2(1340, 600 + 8.0 * sin(t * 0.9)), 820.0, 600.0, 520.0, 1.0]
		ENTRADA:
			if plana:
				return [Vector2(960, 778), 400.0, 400.0, 400.0, 1.0]
			return [Vector2(960, 770), 760.0, 560.0, 400.0, 1.0]
		JOGO:
			if plana:
				return [Vector2(960, 770), 500.0, 500.0, 500.0, 1.0]
			return [Vector2(960, 770), 760.0, 560.0, 400.0, 1.0]
		ESCOLHA:
			if plana:
				return [Vector2(960, 600), 720.0, 720.0, 720.0, 1.0]
			return [Vector2(960, 640), 1000.0, 760.0, 600.0, 1.0]
	return [Vector2(960, 1500), 700.0, 520.0, 420.0, 0.0]


func _faiscas(pos: Vector2, k: Color, n: int, vel: float, tam: float) -> void:
	for i in n:
		if _part.size() >= MAX_PART:
			return
		var a = randf() * TAU
		var d = rand_range(0.35, 0.8)
		_part.append({"pos": pos, "vel": Vector2(cos(a), sin(a)) * vel * rand_range(0.3, 1.0), "vida": d, "dur": d,
			"tam": tam * rand_range(0.5, 1.2), "cor": k})


# =============================================================================
#  CAMADAS DA TV
# =============================================================================

func _d_fundo() -> void:
	c_fundo.draw_texture_rect(arte.tex_fundo, Rect2(0, 0, W, H), false)


func _d_ui() -> void:
	match estado:
		ATRACAO:
			_ui_atracao()
		ENTRADA:
			_ui_entrada()
		ESCOLHA:
			_ui_escolha()
		JOGO:
			_ui_jogo()
		FIM:
			_ui_fim()
	if not (estado == ATRACAO and _cena_vitrine() == 0):
		arte.logo_linha(c_ui, Vector2(72, 44), 60)
	arte.logo_empresa(c_ui, Vector2(W - 72, 44), 60)
	_rodape()


func _d_mesa() -> void:
	var borda: Color = Arte.CIANO
	if estado == JOGO and partida.fase == partida.total_fases() - 1 and partida.intervalo <= 0.0 \
			and partida.resta_fase() <= 10.0:
		borda = Arte.PERIGO.linear_interpolate(Color(1, 1, 1), 0.3 * (0.5 + 0.5 * cos(fmod(partida.resta_fase(), 1.0) * TAU)))
	espelho.desenhar(c_mesa, mesa.cores, borda)


func _d_luz() -> void:
	var ci = c_luz
	espelho.desenhar_brilho(ci, mesa.cores, arte.tex_brilho)
	for pt in _part:
		var a: float = float(pt["vida"]) / float(pt["dur"])
		var s: float = float(pt["tam"]) * (0.4 + 0.6 * a)
		var k: Color = pt["cor"]
		ci.draw_texture_rect(arte.tex_brilho, Rect2((pt["pos"] as Vector2) - Vector2(s, s) * 0.5, Vector2(s, s)), false,
			Color(k.r, k.g, k.b, a * 0.9))
	match estado:
		ATRACAO:
			var r = _rect_cta()
			var p = 0.5 + 0.5 * sin(t * 3.2)
			arte.brilho(ci, r.position + r.size * 0.5, r.size + Vector2(160, 160), Arte.com_alfa(Arte.CIANO, 0.12 + 0.12 * p))
		JOGO:
			if not _anuncio.empty():
				var e: float = t - float(_anuncio["t0"])
				if e < 1.6:
					var a = Arte.sai(e / 0.2) * (1.0 - Arte.sai((e - 1.2) / 0.4))
					var w = 1200.0 * Arte.sai(e / 0.35)
					arte.brilho(ci, Vector2(960, 640), Vector2(w, 90), Arte.com_alfa(_anuncio["cor"], 0.45 * a))


func _d_frente() -> void:
	var ci = c_frente
	match estado:
		ENTRADA:
			_frente_entrada()
		ESCOLHA:
			_frente_escolha()
		JOGO:
			_frente_jogo()
		FIM:
			_frente_fim()
	if estado == ATRACAO and t - _t_chamariz < 6.5:
		_frente_chamariz(t - _t_chamariz)
	_faixa_aviso()
	var vivos = []
	for pp in _popups:
		var e: float = t - float(pp["t0"])
		var dur: float = pp["dur"]
		if e > dur:
			continue
		vivos.append(pp)
		var esc = 0.55 + 0.45 * Arte.sai_volta(e / 0.22)
		var a = 1.0 - Arte.sai((e - dur * 0.65) / (dur * 0.35))
		var pos: Vector2 = (pp["pos"] as Vector2) + Vector2(0, -90.0 * Arte.sai(e / dur))
		var k: Color = pp["cor"]
		arte.txt_escala(ci, "numero", pos, pp["txt"], pp["tam"], Arte.com_alfa(Arte.clarear(k, 0.2), a), esc, Arte.com_alfa(k, a))
	_popups = vivos


func _d_transicao() -> void:
	var e = t - _t_trans0
	if e > DURACAO_TRANSICAO:
		return
	var ci = c_transicao
	var q = 120.0
	for j in 9:
		for i in 16:
			var atraso = (i + j) * 0.02
			var fr: float = clamp((e - atraso) / 0.3, 0.0, 1.0)
			var s = 1.0 - Arte.sai(fr)
			if s <= 0.01:
				continue
			var tam = q * s
			ci.draw_rect(Rect2(Vector2(i * q + (q - tam) * 0.5, j * q + (q - tam) * 0.5), Vector2(tam, tam)), Arte.FUNDO2)


# =============================================================================
#  TELAS
# =============================================================================

func _cena_vitrine() -> int:
	return int(t_estado / 9.0) % 3


func _alfa_cena() -> float:
	var f = fmod(t_estado, 9.0)
	return Arte.sai(f / 0.7) * (1.0 - Arte.sai((f - 8.4) / 0.6))


func _rect_cta() -> Rect2:
	return Rect2(88, 852, 720, 104)


# ---- vitrine ---------------------------------------------------------------------

func _ui_atracao() -> void:
	var ci = c_ui
	var cena = _cena_vitrine()
	var a = _alfa_cena()
	var dx = -40.0 * (1.0 - a)
	match cena:
		0:
			arte.txt(ci, "rotulo", Vector2(96 + dx, 200), "MESA ARCADE INTERATIVA", 22, Arte.com_alfa(Arte.CIANO, a))
			arte.logo_grande(ci, Vector2(40 + dx, 220), 820, a)
			arte.txt(ci, "texto", Vector2(96 + dx, 700), "A mesa de luz que reage ao seu toque.", 34, Arte.com_alfa(Arte.TEXTO2, a))
			var x = 96.0 + dx
			for s in ["ATÉ 4 JOGADORES", "6 JOGOS", "3 NÍVEIS", "GANHE TICKETS"]:
				var r: Rect2 = arte.chip(ci, Vector2(x, 738), s, 17, Color(1, 1, 1, 0.08 * a), Arte.com_alfa(Arte.TEXTO, a))
				x = r.end.x + 14.0
		1:
			arte.txt(ci, "rotulo", Vector2(96 + dx, 214), "ESCOLHA O SEU JOGO NA MESA", 22, Arte.com_alfa(Arte.CIANO, a))
			for j in Jogos.JOGOS.size():
				var aj = Arte.sai((fmod(t_estado, 9.0) - 0.12 * j) / 0.6) * a
				var r = Rect2(88 + dx - 30.0 * (1.0 - aj), 240 + j * 98, 820, 88)
				var k: Color = Jogos.JOGOS[j]["cor"]
				arte.painel(ci, r, k, 0.15, 22, aj)
				arte.txt_meio(ci, "titulo", Vector2(r.position.x + 50, r.position.y + 44), str(j + 1), 40, Arte.com_alfa(k, aj))
				arte.txt(ci, "titulo", Vector2(r.position.x + 104, r.position.y + 40), Jogos.JOGOS[j]["nome"], 26,
					Arte.com_alfa(Arte.TEXTO, aj))
				arte.txt(ci, "leve", Vector2(r.position.x + 104, r.position.y + 72), Jogos.JOGOS[j]["desc"], 19,
					Arte.com_alfa(Arte.TEXTO2, aj))
		2:
			var evento: bool = config.modo_evento()
			arte.txt(ci, "rotulo", Vector2(96 + dx, 228), "RANKING DO EVENTO" if evento else "HALL DA FAMA", 22,
				Arte.com_alfa(Arte.OURO, a))
			arte.icone_trofeu(ci, Vector2(130 + dx, 300), 70, Arte.com_alfa(Arte.OURO, a))
			arte.txt(ci, "titulo", Vector2(184 + dx, 322), "RECORDES", 64, Arte.com_alfa(Arte.TEXTO, a))
			var lista = []
			if evento:
				for c in config.ranking_evento(5):
					if int(c["pontos"]) > 0:
						lista.append({"pontos": c["pontos"], "p": -1, "nome": str(c["nome"]).split(" ")[0].to_upper(),
							"data": c["cidade"]})
			else:
				lista = recordes
			if lista.empty():
				arte.txt(ci, "texto", Vector2(96 + dx, 420), "Seja o primeiro recorde da mesa!", 30, Arte.com_alfa(Arte.TEXTO2, a))
			for j in lista.size():
				var aj = Arte.sai((fmod(t_estado, 9.0) - 0.12 * j) / 0.6) * a
				var r = Rect2(88 + dx - 30.0 * (1.0 - aj), 370 + j * 92, 820, 78)
				var rec: Dictionary = lista[j]
				var pj = int(rec.get("p", -1))
				var k: Color = Jogos.CORES_JOG[pj] if pj >= 0 else Arte.CIANO
				arte.painel(ci, r, Arte.OURO if j == 0 else k, 0.1, 20, aj)
				arte.txt_meio(ci, "titulo", Vector2(r.position.x + 50, r.position.y + 39), "%dº" % (j + 1), 30,
					Arte.com_alfa(Arte.OURO if j == 0 else Arte.TEXTO2, aj))
				var rot = str(rec.get("nome", ""))
				if rot == "":
					rot = "P%d" % (pj + 1)
				var chip: Rect2 = arte.chip(ci, Vector2(r.position.x + 100, r.position.y + 21), rot.substr(0, 12), 18,
					Arte.com_alfa(k, aj), Arte.com_alfa(Arte.FUNDO, aj), "titulo")
				arte.txt_meio(ci, "numero", Vector2(max(r.position.x + 200, chip.end.x + 24), r.position.y + 39),
					Arte.milhar(int(rec["pontos"])), 44, Arte.com_alfa(Arte.TEXTO, aj), -1)
				arte.txt_meio(ci, "texto", Vector2(r.end.x - 30, r.position.y + 39), str(rec.get("data", "")), 22,
					Arte.com_alfa(Arte.TEXTO3, aj), 1)
	var r = _rect_cta()
	var p = 0.5 + 0.5 * sin(t * 3.2)
	arte.caixa(ci, r, Color(0.06, 0.09, 0.17, 0.92), 52, 2, Arte.com_alfa(Arte.CIANO, 0.45 + 0.4 * p))
	arte.icone_toque(ci, r.position + Vector2(58, 52), 64, Arte.CIANO, t)
	var cta = "TOQUE NA MESA PARA JOGAR"
	if config.modo_ficha():
		cta = "BATA NO SEU PONTO PARA JOGAR" if config.pode_entrar() else "INSIRA A FICHA PARA JOGAR"
	elif config.modo_evento():
		cta = "TOQUE NA MESA E CADASTRE-SE"
	arte.txt_meio(ci, "forte", Vector2(r.position.x + 112, r.position.y + 52), cta,
		arte.tam_que_cabe("forte", cta, 30, r.size.x - 140), Arte.TEXTO, -1)
	if config.modo_ficha():
		var tf = "FICHAS GUARDADAS: %d" % config.fichas
		arte.chip(ci, Vector2(r.position.x + 24, r.position.y - 46), tf, 18, Arte.com_alfa(Arte.OURO, 0.18), Arte.OURO, "forte")


# ---- placar: os 4 jogadores lado a lado -------------------------------------------

func _rects_placar() -> Array:
	var larg = 418.0
	var gap = 24.0
	var x0 = (W - 4.0 * larg - 3.0 * gap) * 0.5
	var r = []
	for i in 4:
		r.append(Rect2(x0 + i * (larg + gap), 196, larg, 276))
	return r


## posicao de cada jogador (0 = primeiro), empates dividem a posicao
func _posicoes() -> Array:
	var r = [0, 0, 0, 0]
	for p in partida.ativos:
		for q in partida.ativos:
			if partida.pontos[q] > partida.pontos[p]:
				r[p] += 1
	return r


func _cartao_livre(r: Rect2, p: int, texto: String, k: Color, aceso: bool) -> void:
	var ci = c_ui
	arte.painel(ci, r, k if aceso else Color(1, 1, 1, 0.15), 0.6 if aceso else 0.0, 26, 1.0 if aceso else 0.7)
	arte.chip(ci, r.position + Vector2(28, 26), "P%d" % (p + 1), 22, k if aceso else Color(1, 1, 1, 0.14),
		Arte.FUNDO if aceso else Arte.TEXTO3, "titulo")
	arte.txt(ci, "rotulo", Vector2(r.end.x - 28, r.position.y + 58), Jogos.NOMES_JOG[p], 15, k if aceso else Arte.TEXTO3, 1)
	arte.txt_meio(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 160), texto, arte.tam_que_cabe("titulo", texto, 44,
		r.size.x - 50), Arte.TEXTO if aceso else Arte.TEXTO3)


func _cartao_jogador(r: Rect2, p: int, posicao: int) -> void:
	var ci = c_ui
	var k: Color = Jogos.CORES_JOG[p]
	var lider: bool = posicao == 0 and partida.ativos.size() > 1 and partida.pontos[p] > 0
	arte.painel(ci, r, k, 0.25 + 0.75 * _pulso[p] + (0.35 if lider else 0.0), 26)
	var pad = 28.0
	var selo: Rect2 = arte.chip(ci, r.position + Vector2(pad, 24), rotulo_jogador(p).substr(0, 9), 22, k, Arte.FUNDO, "titulo")
	# sequencia de acertos ou o extra da fase (combo...)
	var extra = ""
	if partida.fase_atual != null and partida.intervalo <= 0.0:
		extra = partida.fase_atual.extra(p)
	var seq_ativa: bool = _seq[p] >= 3 and t - _t_ultimo_ponto[p] < 1.1
	if seq_ativa:
		arte.chip(ci, Vector2(selo.end.x + 10, selo.position.y + 7), "%d SEGUIDOS" % _seq[p], 13, Arte.OURO, Arte.FUNDO)
	elif extra != "":
		arte.chip(ci, Vector2(selo.end.x + 10, selo.position.y + 7), extra, 13, Arte.com_alfa(Arte.OURO, 0.18), Arte.OURO)
	if partida.ativos.size() > 1:
		var txt = "%dº" % (posicao + 1)
		arte.txt(ci, "titulo", Vector2(r.end.x - pad, r.position.y + 62), txt, 34, Arte.OURO if posicao == 0 else Arte.TEXTO2, 1)
		if lider:
			arte.icone_coroa(ci, Vector2(r.end.x - pad - arte.larg("titulo", txt, 34) - 30, r.position.y + 46), 36, Arte.OURO)
	# pontos
	var valor = Arte.milhar(int(round(_pontos_vis[p])))
	var tam = arte.tam_que_cabe("numero", valor, 124, r.size.x - 2.0 * pad)
	var esc = 1.0 + 0.06 * _pulso[p]
	var placa = Rect2(r.position.x + 14, r.position.y + 76, r.size.x - 28, 116)
	arte.caixa(ci, placa, Color(0, 0, 0, 0.45), 18)
	ci.draw_set_transform(Vector2(r.position.x + r.size.x * 0.5, placa.position.y + placa.size.y * 0.5), 0.0, Vector2(esc, esc))
	arte.neon(ci, "numero", Vector2(0, arte.cap("numero", tam) * 0.5), valor, tam, Color(1, 1, 1), k, 0, 1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# barra: quanto falta para alcancar o lider
	var melhor = 1
	for q in partida.ativos:
		melhor = int(max(melhor, partida.pontos[q]))
	var yb = r.end.y - 74.0
	arte.barra(ci, Rect2(r.position.x + pad, yb, r.size.x - 2.0 * pad, 12), float(partida.pontos[p]) / melhor, k)
	arte.txt(ci, "texto", Vector2(r.position.x + pad, yb + 46), "%d acertos · %d vermelhos" % [partida.acertos[p],
		partida.vermelhos[p]], 18, Arte.TEXTO2)
	var tk = tickets(int(round(_pontos_vis[p])))
	arte.txt(ci, "numero", Vector2(r.end.x - pad, yb + 50), str(tk), 30, Arte.OURO, 1)
	arte.icone_ticket(ci, Vector2(r.end.x - pad - arte.larg("numero", str(tk), 30) - 28, yb + 39), 32, Arte.OURO,
		Color(0.06, 0.08, 0.15))


func _placar() -> void:
	var rs = _rects_placar()
	var ordem = _posicoes()
	for p in 4:
		if partida.ativos.has(p):
			_cartao_jogador(rs[p], p, ordem[p])
		else:
			_cartao_livre(rs[p], p, "LIVRE", Jogos.CORES_JOG[p], false)


# ---- entrada ------------------------------------------------------------------------

func _ui_entrada() -> void:
	var ci = c_ui
	var a = Arte.sai(t_estado / 0.5)
	arte.neon(ci, "titulo", Vector2(W * 0.5, 150), "ENTRE NO JOGO!", 56, Arte.com_alfa(Arte.TEXTO, a),
		Arte.com_alfa(Arte.CIANO, a), 0, 0.6)
	var rs = _rects_placar()
	for p in 4:
		var r: Rect2 = rs[p]
		r.position.y += 20
		var k: Color = Jogos.CORES_JOG[p]
		if entrou[p]:
			var e: float = t - t_entrou[p]
			var esc = 1.0 + 0.12 * (1.0 - Arte.sai(e / 0.4))
			ci.draw_set_transform(r.position + r.size * 0.5, 0.0, Vector2(esc, esc))
			var txt_pronto = "PRONTO!"
			if config.modo_evento():
				txt_pronto = nomes[p] if nomes[p] != "" else "CADASTRO..."
			_cartao_livre(Rect2(-r.size * 0.5, r.size), p, txt_pronto, k, true)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var pulso = 0.5 + 0.5 * sin(t * 4.0 + p)
			var txt_livre = "BATA NO SEU PONTO" if config.pode_entrar() else "INSIRA A FICHA"
			_cartao_livre(r, p, txt_livre, k, false)
			arte.caixa(ci, r, Color(0, 0, 0, 0), 26, 3, Arte.com_alfa(k, 0.25 + 0.5 * pulso))


func _frente_entrada() -> void:
	var ci = c_frente
	var algum = false
	for p in 4:
		algum = algum or entrou[p]
	if algum:
		var centro = Vector2(400, 778)
		var seg = int(ceil(espera))
		arte.caixa(ci, Rect2(centro - Vector2(330, 34), Vector2(660, 68)), Color(0.05, 0.07, 0.13, 0.92), 34, 2,
			Arte.com_alfa(Arte.ROSA, 0.6))
		arte.txt_meio(ci, "forte", centro, "COMEÇA EM %d s · MAIS ALGUÉM?" % seg, 26, Arte.TEXTO)
	else:
		arte.txt_meio(ci, "texto", Vector2(W * 0.5, 545), "Cada jogador bate no ponto aceso da sua posição na mesa", 26,
			Arte.TEXTO2)
	# rotulo P1..P4 em cima de cada ponto da mesa 3D
	for p in 4:
		var cel: int = Jogos.celulas_entrada(p)[0]
		var pos: Vector2 = espelho.tela_da_celula(cel)
		var k: Color = Jogos.CORES_JOG[p]
		arte.chip(ci, pos + Vector2(0, -52), "P%d" % (p + 1), 16, k if entrou[p] else Color(0.05, 0.07, 0.13, 0.9),
			Arte.FUNDO if entrou[p] else k, "titulo", 0)


## quadrante sem jogador: selo "DESATIVADO" em cima dele na mesa 3D
func _selos_desativados() -> void:
	if partida == null:
		return
	for q in 4:
		var vazio = true
		for c in N:
			if Jogos.quadrante(c) == q and partida.mapa[c] >= 0:
				vazio = false
				break
		if not vazio:
			continue
		var centro = Vector2((q % 2) * 6 + 3.0, (q / 2) * 6 + 3.0) / LADO
		var pos: Vector2 = espelho.tela_de_mesa(centro)
		arte.chip(c_frente, pos, "DESATIVADO", 14, Color(0.03, 0.04, 0.08, 0.85), Arte.TEXTO3, "rotulo", 0)


func _centro_zona_tela(p: int) -> Vector2:
	var soma = Vector2.ZERO
	var n = 0
	for c in N:
		if partida.mapa[c] == p:
			soma += Vector2((c % LADO + 0.5) / LADO, (c / LADO + 0.5) / LADO)
			n += 1
	return espelho.tela_de_mesa(soma / max(1.0, n))


# ---- escolha do jogo ------------------------------------------------------------------

func _jogo_em_foco() -> int:
	var conta = []
	for i in Jogos.JOGOS.size():
		conta.append(0)
	var algum = false
	for p in 4:
		if entrou[p] and votos[p] >= 0:
			conta[votos[p]] += 1
			algum = true
	if not algum:
		return _cursor_escolha
	var melhor = 0
	for i in conta.size():
		if conta[i] > conta[melhor]:
			melhor = i
	return melhor


func _ui_escolha() -> void:
	var ci = c_ui
	var a = Arte.sai(t_estado / 0.4)
	arte.neon(ci, "titulo", Vector2(W * 0.5, 150), "ESCOLHAM O JOGO!", 60, Arte.com_alfa(Arte.TEXTO, a),
		Arte.com_alfa(Arte.OURO, a), 0, 0.6)
	arte.txt(ci, "texto", Vector2(W * 0.5, 200), "Cada jogador toca no painel do jogo, na mesa. O mais votado começa.", 24,
		Arte.com_alfa(Arte.TEXTO2, a), 0)
	# tempo
	var centro = Vector2(W - 190, 170)
	arte.caixa(ci, Rect2(centro - Vector2(66, 66), Vector2(132, 132)), Color(0.05, 0.07, 0.13, 0.95), 66, 2, Color(1, 1, 1, 0.08))
	arte.anel(ci, centro, 54, 7, espera / TEMPO_ESCOLHA, Arte.OURO)
	arte.txt_meio(ci, "numero", centro + Vector2(0, -4), str(int(ceil(espera))), 50, Color(1, 1, 1), 0)
	# votos (esquerda)
	var y = 300.0
	arte.txt(ci, "rotulo", Vector2(80, y), "VOTOS", 20, Arte.OURO)
	for p in 4:
		if not entrou[p]:
			continue
		y += 74.0
		var k: Color = Jogos.CORES_JOG[p]
		var r = Rect2(64, y - 30, 470, 62)
		arte.caixa(ci, r, Color(0.05, 0.07, 0.13, 0.9), 18, 2, Arte.com_alfa(k, 0.6))
		var chip: Rect2 = arte.chip(ci, Vector2(84, y - 15), rotulo_jogador(p), 18, k, Arte.FUNDO, "titulo")
		var voto = "tocando..." if votos[p] < 0 else Jogos.JOGOS[votos[p]]["nome"]
		arte.txt_meio(ci, "forte", Vector2(chip.end.x + 18, y), voto, 22, Arte.TEXTO if votos[p] >= 0 else Arte.TEXTO3, -1)
	# o jogo em destaque (direita): descricao e os 3 niveis
	var j = _jogo_em_foco()
	var jg: Dictionary = Jogos.JOGOS[j]
	var k2: Color = jg["cor"]
	var r2 = Rect2(W - 560, 300, 500, 600)
	arte.painel(ci, r2, k2, 0.4, 26)
	arte.txt(ci, "rotulo", r2.position + Vector2(32, 52), "EM DESTAQUE", 16, k2)
	var tam = arte.tam_que_cabe("titulo", jg["nome"], 40, r2.size.x - 64)
	arte.txt(ci, "titulo", r2.position + Vector2(32, 112), jg["nome"], tam, Arte.TEXTO)
	arte.txt(ci, "texto", r2.position + Vector2(32, 160), jg["desc"], 19, Arte.TEXTO2)
	for n in Jogos.NIVEIS:
		var yy = r2.position.y + 230 + n * 116
		var rr = Rect2(r2.position.x + 24, yy, r2.size.x - 48, 100)
		arte.caixa(ci, rr, Color(1, 1, 1, 0.05), 16)
		arte.txt_meio(ci, "titulo", Vector2(rr.position.x + 42, rr.position.y + 50), str(n + 1), 40,
			k2.linear_interpolate(Arte.PERIGO, n * 0.35), 0)
		arte.txt(ci, "forte", Vector2(rr.position.x + 86, rr.position.y + 42), jg["niveis"][n]["nome"], 22, Arte.TEXTO)
		var dica: String = jg["niveis"][n]["dica"]
		arte.txt(ci, "leve", Vector2(rr.position.x + 86, rr.position.y + 76), dica, arte.tam_que_cabe("leve", dica, 16,
			rr.size.x - 100), Arte.TEXTO3)
	arte.txt(ci, "rotulo", Vector2(r2.position.x + 32, r2.end.y - 22), "CADA NÍVEL MAIS RÁPIDO E MAIS DIFÍCIL", 14, Arte.TEXTO3)


func _frente_escolha() -> void:
	var ci = c_frente
	for i in Jogos.JOGOS.size():
		var jg: Dictionary = Jogos.JOGOS[i]
		var x0 = (i % 3) * 4
		var y0 = (i / 3) * 6
		var pos: Vector2 = espelho.tela_de_mesa(Vector2((x0 + 2.0) / LADO, (y0 + 3.0) / LADO))
		var larg = abs((espelho.tela_de_mesa(Vector2((x0 + 3.6) / LADO, (y0 + 3.0) / LADO)) - espelho.tela_de_mesa(
			Vector2((x0 + 0.4) / LADO, (y0 + 3.0) / LADO))).length())
		var nome: String = jg["nome"]
		var linhas = [nome]
		var tam = arte.tam_que_cabe("titulo", nome, 24, max(80.0, larg))
		if tam < 20 and nome.find(" ") > 0:
			linhas = [nome.substr(0, nome.find(" ")), nome.substr(nome.find(" ") + 1)]
			tam = int(min(arte.tam_que_cabe("titulo", linhas[0], 22, larg), arte.tam_que_cabe("titulo", linhas[1], 22, larg)))
		var foco = i == _jogo_em_foco()
		var alt_caixa = 52.0 if linhas.size() == 1 else 76.0
		arte.caixa(ci, Rect2(pos - Vector2(larg * 0.5 + 10, alt_caixa * 0.5), Vector2(larg + 20, alt_caixa)),
			Color(0.02, 0.03, 0.07, 0.82), 14, 2 if foco else 0, Arte.com_alfa(jg["cor"], 0.9))
		for li in linhas.size():
			var dy = 0.0 if linhas.size() == 1 else (li - 0.5) * 26.0
			arte.txt_meio(ci, "titulo", pos + Vector2(0, dy), linhas[li], tam, Arte.TEXTO if foco else Arte.TEXTO2, 0)
		var x = pos.x - 18.0 * (_votos_em(i).size() - 1)
		for p in _votos_em(i):
			arte.chip(ci, Vector2(x, pos.y + alt_caixa * 0.5 + 8), "P%d" % (p + 1), 13, Jogos.CORES_JOG[p], Arte.FUNDO, "titulo", 0)
			x += 36.0


func _votos_em(i: int) -> Array:
	var r = []
	for p in 4:
		if entrou[p] and votos[p] == i:
			r.append(p)
	return r


# ---- partida ----------------------------------------------------------------------------

func _ui_jogo() -> void:
	var ci = c_ui
	# fase e relogio da fase
	var centro = Vector2(960, 100)
	var resta: float = partida.resta_fase()
	var dur: float = partida.fase_atual.duracao if partida.fase_atual != null else 1.0
	var ultima: bool = partida.fase == partida.total_fases() - 1
	var urgente: bool = ultima and partida.intervalo <= 0.0 and resta <= 10.0
	var k = Arte.PERIGO if urgente else Arte.ROSA
	arte.caixa(ci, Rect2(centro - Vector2(76, 76), Vector2(152, 152)), Color(0.05, 0.07, 0.13, 0.95), 76, 2, Color(1, 1, 1, 0.08))
	arte.anel(ci, centro, 62, 8, resta / dur if partida.intervalo <= 0.0 else 1.0, k)
	var bate = 1.0 + (0.18 * (1.0 - Arte.sai(fmod(resta, 1.0) / 0.3)) if urgente else 0.0)
	arte.txt_escala(ci, "numero", centro + Vector2(0, -6), str(int(ceil(resta))), 60,
		Color(1, 1, 1) if not urgente else Arte.clarear(k, 0.3), bate)
	arte.txt(ci, "rotulo", centro + Vector2(0, 38), "SEG", 13, Arte.TEXTO3, 0)
	# fases (bolinhas) e nome da fase
	var nf: int = partida.total_fases()
	for i in nf:
		var pos = Vector2(960 - (nf - 1) * 22 + i * 44, 184)
		var feita: bool = i < partida.fase
		var atual: bool = i == partida.fase
		ci.draw_circle(pos, 9 if atual else 6, Arte.CIANO if (feita or atual) else Color(1, 1, 1, 0.18))
	_placar()
	arte.chip(ci, Vector2(W * 0.5, 492), "%s · NÍVEL %d · %s" % [partida.nome_jogo(), partida.fase + 1, partida.nome_fase()], 16,
		Color(0.05, 0.07, 0.13, 0.9), Arte.TEXTO2, "rotulo", 0)


func _frente_jogo() -> void:
	var ci = c_frente
	_selos_desativados()
	# antes de cada fase: nome e dica da fase, depois 3, 2, 1
	if partida.intervalo > 0.0:
		var e: float = Jogos.INTERVALO - partida.intervalo
		var a = Arte.sai(e / 0.3) * (1.0 - Arte.sai((e - (Jogos.INTERVALO - 0.25)) / 0.25))
		var esc = 1.3 - 0.3 * Arte.sai_volta(e / 0.4)
		var r = Rect2(260, 520, 1400, 420)
		arte.caixa(ci, r, Color(0.04, 0.06, 0.12, 0.94 * a), 34, 2, Arte.com_alfa(Arte.CIANO, 0.5 * a), 30, Arte.com_alfa(Arte.CIANO, 0.25 * a))
		arte.txt(ci, "rotulo", Vector2(960, 576), "%s  ·  NÍVEL %d DE %d" % [partida.nome_jogo(), partida.fase + 1, partida.total_fases()], 22,
			Arte.com_alfa(Arte.CIANO, a), 0)
		arte.txt_escala(ci, "titulo", Vector2(960, 656), partida.nome_fase(), 72, Arte.com_alfa(Arte.TEXTO, a), esc,
			Arte.com_alfa(Arte.CIANO, a))
		arte.txt(ci, "texto", Vector2(960, 742), partida.dica(), 26, Arte.com_alfa(Arte.TEXTO2, a), 0)
		var centro = Vector2(960, 848)
		if partida.em_contagem():
			var n: int = partida.numero_contagem()
			var f = fmod(partida.intervalo, 1.0)
			var bate = 1.0 + 0.35 * Arte.sai(clamp((f - 0.75) / 0.25, 0.0, 1.0))
			arte.anel(ci, centro, 62, 8, f, Arte.com_alfa(Arte.ROSA, a), Color(1, 1, 1, 0.08 * a))
			arte.txt_escala(ci, "numero", centro + Vector2(0, -4), str(n), 74, Arte.com_alfa(Color(1, 1, 1), a), bate,
				Arte.com_alfa(Arte.ROSA, a))
		else:
			var ap = 1.0 - (partida.intervalo - Jogos.CONTA) / Jogos.APRESENTA
			arte.chip(ci, centro, "PREPARE-SE", 18, Color(1, 1, 1, 0.08 * a), Arte.com_alfa(Arte.TEXTO2, a), "rotulo", 0)
			arte.barra(ci, Rect2(centro.x - 150, centro.y + 40, 300, 6), clamp(ap, 0.0, 1.0), Arte.com_alfa(Arte.CIANO, a))
		return
	var resta: float = partida.resta_fase()
	if partida.fase == partida.total_fases() - 1 and resta <= 5.0 and resta > 0.0:
		var f = fmod(resta, 1.0)
		arte.txt_escala(ci, "titulo", Vector2(960, 770), str(int(ceil(resta))), 260, Color(1, 1, 1, 0.22 * f + 0.05),
			1.0 + 0.3 * f, Arte.com_alfa(Arte.PERIGO, 0.4 * f))
	if not _anuncio.empty():
		var e: float = t - float(_anuncio["t0"])
		if e < 1.6:
			var a = Arte.sai(e / 0.15) * (1.0 - Arte.sai((e - 1.2) / 0.4))
			var esc = 1.35 - 0.35 * Arte.sai_volta(e / 0.3)
			var k: Color = _anuncio["cor"]
			arte.txt_escala(ci, "titulo", Vector2(960, 640), _anuncio["txt"], 50, Arte.com_alfa(Arte.clarear(k, 0.35), a), esc,
				Arte.com_alfa(k, a))


# ---- fim ---------------------------------------------------------------------------------

func _ui_fim() -> void:
	var ci = c_ui
	var k: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
	var a = Arte.sai(t_estado / 0.5)
	var titulo = "FIM DE JOGO!" if ranking.size() == 1 else ("EMPATE!" if empate else "%s VENCEU!" % rotulo_jogador(ranking[0]))
	var esc = 1.6 - 0.6 * Arte.sai_volta(t_estado / 0.6)
	arte.chip(ci, Vector2(W * 0.5, 112), "%s · RESULTADO" % partida.nome_jogo(), 16, Color(1, 1, 1, 0.08 * a),
		Arte.com_alfa(Arte.TEXTO2, a), "rotulo", 0)
	arte.txt_escala(ci, "titulo", Vector2(W * 0.5, 214), titulo, 100, Arte.com_alfa(Arte.clarear(k, 0.25), a), esc, Arte.com_alfa(k, a))
	var area = Rect2(80, 340, 1080, 600)
	var gap = 18.0
	var n: int = ranking.size()
	var alt: float = min(240.0, (area.size.y - gap * (n - 1)) / n)
	var y0 = area.position.y + (area.size.y - alt * n - gap * (n - 1)) * 0.5
	var ordem = _posicoes()
	for i in n:
		var p: int = ranking[i]
		var e = Arte.sai_volta((t_estado - 0.5 - 0.15 * i) / 0.5)
		var r = Rect2(area.position.x - 160.0 * (1.0 - e), y0 + i * (alt + gap), area.size.x, alt)
		_linha_ranking(r, p, ordem[p], Arte.sai((t_estado - 0.5 - 0.15 * i) / 0.4))
	_painel_calor(Rect2(1200, 340, 640, 600))
	if t_estado > 3.0:
		var r = Rect2(W * 0.5 - 390, 962, 780, 74)
		var aa = Arte.sai((t_estado - 3.0) / 0.4)
		arte.caixa(ci, r, Color(0.06, 0.09, 0.17, 0.92 * aa), 37, 2, Arte.com_alfa(Arte.CIANO, 0.6 * aa))
		arte.icone_toque(ci, r.position + Vector2(40, 37), 46, Arte.com_alfa(Arte.CIANO, aa), t)
		arte.txt_meio(ci, "forte", Vector2(r.position.x + 80, r.position.y + 37), "TOQUE NA MESA PARA JOGAR DE NOVO", 23,
			Arte.com_alfa(Arte.TEXTO, aa), -1)
		arte.anel(ci, Vector2(r.end.x - 40, r.position.y + 37), 18, 4, 1.0 - (t_estado - 3.0) / 10.0, Arte.com_alfa(Arte.CIANO, aa))


func _linha_ranking(r: Rect2, p: int, posicao: int, a: float) -> void:
	var ci = c_ui
	var k: Color = Jogos.CORES_JOG[p]
	var primeiro = posicao == 0 and not empate
	arte.painel(ci, r, k, 0.9 if primeiro else 0.2, 26, a)
	var cy = r.position.y + r.size.y * 0.5
	var grande = r.size.y >= 200.0
	var cor_pos = Arte.OURO if posicao == 0 else Arte.TEXTO2
	arte.txt_meio(ci, "titulo", Vector2(r.position.x + 70, cy), "%dº" % (posicao + 1), 62 if grande else 50, Arte.com_alfa(cor_pos, a))
	if primeiro:
		arte.icone_coroa(ci, Vector2(r.position.x + 70, cy - (78 if grande else 62)), 44, Arte.com_alfa(Arte.OURO, a))
	arte.chip(ci, Vector2(r.position.x + 150, cy - 22), rotulo_jogador(p).substr(0, 9), 20, Arte.com_alfa(k, a),
		Arte.com_alfa(Arte.FUNDO, a), "titulo")
	var pontos = int(round(_pontos_vis[p]))
	var tam = 96 if grande else 70
	arte.neon(ci, "numero", Vector2(r.position.x + 270, cy + arte.cap("titulo", tam) * 0.5 - (14 if grande else 8)),
		Arte.milhar(pontos), tam, Arte.com_alfa(Arte.TEXTO, a), Arte.com_alfa(k, a), -1, 0.6 if primeiro else 0.0)
	arte.txt(ci, "texto", Vector2(r.position.x + 272, cy + (62 if grande else 46)), "%d acertos · %d vermelhos · sequência %d" % [
		partida.acertos[p], partida.vermelhos[p], _melhor_seq[p]], 19, Arte.com_alfa(Arte.TEXTO3, a))
	var tk = tickets(partida.pontos[p])
	var tt = 54 if grande else 44
	arte.txt_meio(ci, "numero", Vector2(r.end.x - 36, cy), str(tk), tt, Arte.com_alfa(Arte.OURO, a), 1)
	arte.icone_ticket(ci, Vector2(r.end.x - 74 - arte.larg("numero", str(tk), tt), cy), 56 if grande else 50,
		Arte.com_alfa(Arte.OURO, a), Color(0.06, 0.08, 0.15))
	arte.txt(ci, "rotulo", Vector2(r.end.x - 36, cy + (58 if grande else 44)), "TICKETS", 13, Arte.com_alfa(Arte.TEXTO3, a), 1)


## mapa de calor como imagem (feito uma vez, no fim da partida)
func _textura_calor() -> ImageTexture:
	var maximo = 1
	for c in N:
		maximo = int(max(maximo, _calor[c]))
	var passo = 10
	var img = Image.new()
	img.create(LADO * passo, LADO * passo, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.02, 0.025, 0.045, 1))
	img.lock()
	for i in N:
		var s = Vector2((i % LADO + 0.5) / LADO, (i / LADO + 0.5) / LADO)
		var m: Vector2 = espelho.mesa_de_s(s)
		var c = int(clamp(int(m.y * LADO), 0, LADO - 1)) * LADO + int(clamp(int(m.x * LADO), 0, LADO - 1))
		var p: int = partida.mapa[c]
		var v = pow(float(_calor[c]) / maximo, 0.6)
		var k: Color = Arte.CIANO if p < 0 else Jogos.CORES_JOG[p]
		var cor = Color(0.05, 0.06, 0.09).linear_interpolate(k.linear_interpolate(Color(1, 1, 1), v * v * 0.5), v)
		for yy in range(1, passo - 1):
			for xx in range(1, passo - 1):
				img.set_pixel((i % LADO) * passo + xx, (i / LADO) * passo + yy, cor)
	img.unlock()
	var tex = ImageTexture.new()
	tex.create_from_image(img, 0)
	return tex


func _painel_calor(r: Rect2) -> void:
	var ci = c_ui
	var a = Arte.sai((t_estado - 0.8) / 0.5)
	arte.painel(ci, r, Arte.CIANO, 0.15, 30, a)
	arte.txt(ci, "rotulo", r.position + Vector2(36, 58), "MAPA DE CALOR", 18, Arte.com_alfa(Arte.CIANO, a))
	var total = 0
	for c in N:
		total += _calor[c]
	arte.txt(ci, "texto", r.position + Vector2(36, 94), "Onde a mesa foi tocada · %d toques" % total, 20, Arte.com_alfa(Arte.TEXTO3, a))
	if _tex_calor != null:
		var lado = 380.0
		var q = Rect2(r.position + Vector2((r.size.x - lado) * 0.5, 130), Vector2(lado, lado))
		arte.caixa(ci, q.grow(8), Color(0.02, 0.025, 0.045, 0.95 * a), 10, 2, Color(1, 1, 1, 0.08 * a))
		ci.draw_texture_rect(_tex_calor, q, false, Color(1, 1, 1, a))
	var melhor = 0
	for p in partida.ativos:
		melhor = int(max(melhor, _melhor_seq[p]))
	arte.txt(ci, "texto", Vector2(r.position.x + r.size.x * 0.5, r.end.y - 34), "Maior sequência de acertos: %d" % melhor,
		20, Arte.com_alfa(Arte.TEXTO2, a), 0)


func _frente_fim() -> void:
	var ci = c_frente
	var dt = get_process_delta_time()
	for cf in _confete:
		cf["y"] = float(cf["y"]) + float(cf["vy"]) * dt
		cf["x"] = float(cf["x"]) + float(cf["vx"]) * dt + sin(t * 2.0 + float(cf["fase"])) * 40.0 * dt
		cf["giro"] = float(cf["giro"]) + float(cf["vg"]) * dt
		if float(cf["y"]) > H + 40.0:
			if t_estado < 9.0:
				cf["y"] = -40.0
			else:
				continue
		var tam: float = cf["tam"]
		var g: float = cf["giro"]
		var lx = Vector2(cos(g), sin(g)) * tam * 0.5
		var ly = Vector2(-sin(g), cos(g)) * tam * 0.3 * max(0.2, abs(sin(t * 4.0 + float(cf["fase"]))))
		var c = Vector2(cf["x"], cf["y"])
		ci.draw_colored_polygon(PoolVector2Array([c - lx - ly, c + lx - ly, c + lx + ly, c - lx + ly]), cf["cor"])
	if novo_recorde and t_estado > 1.0:
		var e = t_estado - 1.0
		var esc = 1.0 + 0.6 * (1.0 - Arte.elastico(e / 0.9))
		ci.draw_set_transform(Vector2(W * 0.5, 302), -0.03, Vector2(esc, esc))
		arte.caixa(ci, Rect2(-230, -34, 460, 68), Arte.OURO, 34, 0, Color(0, 0, 0, 0), 24, Arte.com_alfa(Arte.OURO, 0.5))
		arte.estrela(ci, Vector2(-190, 0), 20, Arte.FUNDO, t * 2.0)
		arte.estrela(ci, Vector2(190, 0), 20, Arte.FUNDO, -t * 2.0)
		arte.txt_meio(ci, "titulo", Vector2(0, 0), "NOVO RECORDE!", 32, Arte.FUNDO)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---- rodape e mesa virtual ------------------------------------------------------

func _rodape() -> void:
	var ci = c_ui
	var y = H - 44.0
	var dica = ""
	match estado:
		ENTRADA:
			var algum = false
			for p in 4:
				algum = algum or entrou[p]
			if not algum:
				dica = "Volta para o início em %ds" % int(ceil(25.0 - t_estado))
		JOGO:
			dica = partida.dica()
	if dica != "":
		arte.txt_meio(ci, "texto", Vector2(80, y), dica, 22, Arte.TEXTO3, -1)
	var modo = ""
	if config.modo_ficha():
		modo = "MODO FICHA · %d FICHA%s" % [config.fichas, "S" if config.fichas != 1 else ""]
	elif config.modo_evento():
		modo = "MODO EVENTO · %d CADASTROS" % config.cadastros.size()
	var ok: bool = mesa.conectada()
	var status = ("MESA CONECTADA · %d/12 SENSORES" % mesa.numero_sensores()) if ok else "MESA DESCONECTADA · WI-FI GRIDBLAST"
	var k = Arte.VERDE if ok else Arte.PERIGO
	var w: float = arte.larg("rotulo", status, 14) + 64.0
	var r = Rect2(W - 72 - w, y - 20, w, 40)
	arte.caixa(ci, r, Color(0.05, 0.07, 0.13, 0.85), 20, 1, Arte.com_alfa(k, 0.35))
	ci.draw_circle(r.position + Vector2(24, 20), 6, Arte.com_alfa(k, 0.6 + 0.4 * sin(t * (2.0 if ok else 6.0))))
	arte.txt_meio(ci, "rotulo", r.position + Vector2(42, 20), status, 14, Arte.TEXTO2 if ok else k, -1)
	if modo != "":
		var wm: float = arte.larg("rotulo", modo, 14) + 40.0
		var rm = Rect2(r.position.x - 16 - wm, y - 20, wm, 40)
		arte.caixa(ci, rm, Color(0.05, 0.07, 0.13, 0.85), 20, 1, Arte.com_alfa(Arte.OURO, 0.45))
		arte.txt_meio(ci, "rotulo", rm.position + Vector2(20, 20), modo, 14, Arte.OURO, -1)


func _d_virtual() -> void:
	if not mesa_virtual:
		return
	var ci = c_virtual
	var painel = Rect2(W - 72 - 420, 300, 420, 470)
	arte.painel(ci, painel, Arte.ROSA, 0.3, 24)
	arte.txt(ci, "rotulo", painel.position + Vector2(24, 44), "MESA VIRTUAL (V ESCONDE)", 14, Arte.TEXTO3)
	var lado = 372.0
	var o = painel.position + Vector2(24, 70)
	_rect_tabuleiro = Rect2(o, Vector2(lado, lado))
	var gap = 4.0
	var cel = (lado - (LADO - 1) * gap) / LADO
	ci.draw_rect(_rect_tabuleiro.grow(4), Color(0, 0, 0))
	for c in N:
		var r = Rect2(o + Vector2(c % LADO, c / LADO) * (cel + gap), Vector2(cel, cel))
		var k: Color = mesa.cores[c]
		ci.draw_rect(r, Color(0.08 + k.r, 0.09 + k.g, 0.13 + k.b))
		if mesa.tocados[c] == 1:
			ci.draw_rect(r.grow(2), Color(1, 1, 1), false, 2.0)
	arte.txt(ci, "leve", o + Vector2(lado * 0.5, lado + 30), "vista de cima · linha 0 em cima", 14, Arte.TEXTO3, 0)


## tecla -> acao dos menus ("" = nenhuma)
func _acao_tecla(ev: InputEventKey) -> String:
	match ev.scancode:
		KEY_UP:
			return "cima"
		KEY_DOWN:
			return "baixo"
		KEY_LEFT:
			return "esq"
		KEY_RIGHT:
			return "dir"
		KEY_ENTER, KEY_KP_ENTER:
			return "ok"
		KEY_BACK, KEY_ESCAPE:
			return "voltar"
	return ""


var _t_voltar = -10.0


func _notification(what: int) -> void:
	# botao VOLTAR do Android (se nao chegou como tecla)
	if what == MainLoop.NOTIFICATION_WM_GO_BACK_REQUEST and t - _t_voltar > 0.2:
		_t_voltar = t
		if menu.aberto:
			menu.tecla("voltar")
		elif cadastro.aberto:
			cadastro.tecla("voltar")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var acao = _acao_tecla(event)
		if not event.pressed:
			if acao == "ok":
				_t_ok = -1.0
			return
		if event.echo:
			return
		if acao == "voltar":
			_t_voltar = t
		# menu do operador por cima de tudo
		if menu.aberto:
			if acao != "":
				menu.tecla(acao)
			elif event.scancode in [KEY_MENU, KEY_F1, KEY_M]:
				menu.fechar()
			return
		if cadastro.aberto:
			if acao != "":
				cadastro.tecla(acao)
				if acao != "voltar":
					som.tocar("tecla")
			else:
				cadastro.texto(event)
				som.tocar("tecla")
			return
		match event.scancode:
			KEY_MENU, KEY_F1, KEY_M:
				menu.abrir()
				return
			KEY_F:
				config.adicionar_fichas(1)
				_ficha_entrou(1)
				return
			KEY_V:
				mesa_virtual = not mesa_virtual
				return
			KEY_ESCAPE:
				_mudar(ATRACAO)
				return
			KEY_1, KEY_2, KEY_3, KEY_4:
				var p: int = event.scancode - KEY_1
				mesa.injetar_toque(Jogos.celulas_entrada(p)[0])
				return
			KEY_SPACE:
				mesa.injetar_toque(randi() % N)
				return
		if estado == ESCOLHA:
			# o operador tambem pode escolher pelo controle
			if acao == "esq" or acao == "cima":
				_cursor_escolha = posmod(_cursor_escolha - 1, Jogos.JOGOS.size())
				som.tocar("voto")
			elif acao == "dir" or acao == "baixo":
				_cursor_escolha = posmod(_cursor_escolha + 1, Jogos.JOGOS.size())
				som.tocar("voto")
			elif acao == "ok":
				for q in 4:
					if entrou[q]:
						votos[q] = _cursor_escolha
				espera = min(espera, 0.8)
			return
		if acao == "ok":
			_t_ok = t   # segurar OK 2 s na vitrine abre o menu
		return
	var apertou: bool = (event is InputEventMouseButton and event.pressed and event.button_index == BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if not apertou:
		return
	var pos: Vector2 = make_input_local(event).position
	if menu.aberto:
		menu.clique(pos)
		return
	if cadastro.aberto:
		cadastro.clique(pos)
		som.tocar("tecla")
		return
	if mesa_virtual and _rect_tabuleiro.has_point(pos):
		var rel = (pos - _rect_tabuleiro.position) / _rect_tabuleiro.size * LADO
		mesa.injetar_toque(int(clamp(int(rel.y), 0, LADO - 1)) * LADO + int(clamp(int(rel.x), 0, LADO - 1)))
		return
	var c: int = espelho.celula_em(pos)
	if c >= 0:
		mesa.injetar_toque(c)
		return
	match estado:
		ENTRADA:
			var rs = _rects_placar()
			for p in 4:
				if (rs[p] as Rect2).grow(30).has_point(pos):
					mesa.injetar_toque(Jogos.celulas_entrada(p)[0])
		ATRACAO, FIM:
			mesa.injetar_toque(randi() % N)


# =============================================================================
#  RECORDES
# =============================================================================

func _carregar_recordes() -> void:
	var cf = ConfigFile.new()
	if cf.load(ARQUIVO_RECORDES) != OK:
		return
	var lista = cf.get_value("recordes", "top5", [])
	if typeof(lista) == TYPE_ARRAY:
		recordes = lista


func _salvar_recordes() -> void:
	var cf = ConfigFile.new()
	cf.set_value("recordes", "top5", recordes)
	cf.save(ARQUIVO_RECORDES)
