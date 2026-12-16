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
## Controle remoto: tecla 9 (ou MENU, ou segurar OK 2 s na vitrine) abre e
## fecha a configuracao do operador. No PC: clique na mesa da TV para tocar; teclas 1-4 = ponto de
## entrada de cada jogador; F = +1 ficha; M ou F1 = menu; V = mesa virtual;
## Esc = vitrine; F11 ou Alt+Enter = tela cheia / janela (o .exe do Windows
## abre em tela cheia). Linha de comando (depois de --): --esp=IP --mesa-virtual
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
const Letreiro = preload("res://letreiro.gd")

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
const VEL_LETREIRO := 12.0   # ladrilhos por segundo do letreiro grande da mesa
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
var _vit_i = -1         # vitrine da mesa: trecho atual da sequencia
var _vit_seg = {}
var _vit_t0 = 0.0
var _vit_ant = {}       # trecho anterior (troca suave)
var _vit_ant_t0 = 0.0
var _previa = []        # cores das miniaturas da vitrine (reaproveitado)
var _aviso = {}         # faixa de aviso na TV: {"txt", "cor", "t0"}
var _prox_chamariz = 30.0
var _t_chamariz = -99.0
var _cantos = []        # progresso do toque secreto nos cantos
var _t_ok = -1.0        # quando o OK do controle comecou a ser segurado
var _giro_atual = -1
var _premios = {}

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
			if str(s[0]).begins_with("parar:"):
				som.parar(str(s[0]).substr(6))
			else:
				som.tocar(s[0], s[1])
		partida.sons.clear()
		for e in partida.eventos:
			_evento(e)
		partida.eventos.clear()
	_atualizar_visual(delta)
	_atualizar_fundo(delta)
	menu.mesa_ok = mesa.conectada()
	mesa.modo_operacao = config.MODOS.find(config.modo)
	mesa.fichas_guardadas = config.fichas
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
	var tema: Color = Arte.CIANO
	if estado == ESCOLHA:
		tema = Jogos.JOGOS[_jogo_em_foco()]["cor"]
	elif estado == JOGO and partida != null:
		tema = Jogos.JOGOS[Jogos.indice_jogo(partida.id_nivel())]["cor"]
	fundo.tema = fundo.tema.linear_interpolate(tema, 1.0 - exp(-delta * 1.5))
	fundo.atualizar(delta)


func _mudar(e: int) -> void:
	estado = e
	t_estado = 0.0
	_t_trans0 = t
	match e:
		ATRACAO:
			partida = null
			cadastro.fechar()
			_vit_i = -1   # a vitrine da mesa recomeca pelo nome do jogo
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
	if c.get("voltou", false):
		avisar("BEM-VINDO DE VOLTA, %s!" % nomes[p], Jogos.CORES_JOG[p])
	else:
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
	empate = ranking.size() > 1 and not partida.melhor_que(ranking[0], ranking[1]) and not partida.melhor_que(ranking[1], ranking[0])
	_premios = _calcular_premios()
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
	return partida.melhor_que(a, b)


## destaques do resultado: um premio para quem foi melhor em cada coisa
func _calcular_premios() -> Dictionary:
	var r = {}
	for p in partida.ativos:
		r[p] = []
	if partida.ativos.size() < 2:
		return r
	var mais_seq = -1
	var mais_limpo = -1
	var mais_acertos = -1
	for p in partida.ativos:
		if mais_seq < 0 or _melhor_seq[p] > _melhor_seq[mais_seq]:
			mais_seq = p
		if mais_limpo < 0 or partida.vermelhos[p] < partida.vermelhos[mais_limpo]:
			mais_limpo = p
		if mais_acertos < 0 or partida.acertos[p] > partida.acertos[mais_acertos]:
			mais_acertos = p
	r[mais_seq].append("MAIOR SEQUÊNCIA")
	r[mais_limpo].append("FUGIU DO VERMELHO")
	r[mais_acertos].append("MAIS ACERTOS")
	return r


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
				if _seq[p] in [10, 20, 30, 50]:
					var frases = {10: "PEGANDO FOGO!", 20: "IMPARÁVEL!", 30: "LENDÁRIO!", 50: "INACREDITÁVEL!"}
					_anuncio = {"txt": "%s %s" % [rotulo_jogador(p), frases[_seq[p]]], "cor": k, "t0": t}
					som.tocar("combo", 1.2)
			else:
				_popup(pos, "%d" % v, Arte.PERIGO, 44)
				_seq[p] = 0
		"anuncio":
			_anuncio = {"txt": e["txt"], "cor": e["cor"], "t0": t}
			if c >= 0:
				_faiscas(pos, e["cor"], 26, 600.0, 44.0)
		"fase":
			_anuncio = {}
		"lider":
			var p: int = e["p"]
			_anuncio = {"txt": "%s NA LIDERANÇA!" % rotulo_jogador(p), "cor": Jogos.CORES_JOG[p], "t0": t}
			som.tocar("lider")
		"reta_final":
			avisar("RETA FINAL · PONTOS EM DOBRO!", Arte.OURO)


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
			if partida.em_como_jogar():
				_pintar_nome_do_jogo(cores)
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


# ---- vitrine da mesa ----------------------------------------------------------------
# Quem passa olha para a MESA. A vitrine e uma sequencia de trechos: o nome
# GRID BLAST em letras gigantes (a mesa inteira, lido de um lado e depois do
# outro), a chamada do modo (TOQUE E JOGUE / INSIRA A FICHA / JOGUE GRATIS),
# nomes de jogos passando para os dois lados ao mesmo tempo e animacoes.

func _sequencia_vitrine() -> Array:
	return [
		{"tipo": "texto", "txt": "GRID BLAST", "orient": 0},
		{"tipo": "padrao", "k": 1, "dur": 6.0},
		{"tipo": "texto", "txt": "@chamada", "orient": 2},
		{"tipo": "duplo", "txt": "@jogos"},
		{"tipo": "texto", "txt": "GRID BLAST", "orient": 2},
		{"tipo": "padrao", "k": 3, "dur": 6.0},
		{"tipo": "texto", "txt": "@chamada", "orient": 0},
		{"tipo": "padrao", "k": 0, "dur": 5.0},
	]


## frase da chamada conforme o modo de operacao
func chamada_vitrine() -> String:
	if config.modo_ficha():
		return "TOQUE E JOGUE!" if config.pode_entrar() else "INSIRA A FICHA"
	if config.modo_evento():
		return "JOGUE GRATIS!"
	return "TOQUE E JOGUE!"


func _novo_trecho(i: int) -> Dictionary:
	var seq = _sequencia_vitrine()
	var sg: Dictionary = seq[i % seq.size()].duplicate()
	var txt: String = sg.get("txt", "")
	if txt == "@chamada":
		txt = chamada_vitrine()
	elif txt == "@jogos":
		var idx = range(Jogos.JOGOS.size() - 1)   # sem a SURPRESA
		idx.shuffle()
		var nomes_j = []
		for k in 3:
			nomes_j.append(Jogos.JOGOS[idx[k]]["curto"])
		txt = PoolStringArray(nomes_j).join(" - ")
	sg["txt"] = txt
	match sg["tipo"]:
		"texto":
			sg["cols"] = Letreiro.colunas(txt)
			sg["dur"] = Letreiro.duracao(sg["cols"], 2, VEL_LETREIRO) + 0.4
		"duplo":
			sg["cols"] = Letreiro.colunas(txt)
			sg["dur"] = Letreiro.duracao(sg["cols"], 1, VEL_LETREIRO) + 0.4
	return sg


func _pintar_vitrine(cores: Array) -> void:
	if _vit_i < 0 or t - _vit_t0 >= float(_vit_seg.get("dur", 0.0)):
		_vit_ant = _vit_seg
		_vit_ant_t0 = _vit_t0
		_vit_i = 0 if _vit_i < 0 else _vit_i + 1
		_vit_seg = _novo_trecho(_vit_i)
		_vit_t0 = t
	var e = t - _vit_t0
	var mistura: float = clamp(e / 0.6, 0.0, 1.0)
	for c in N:
		var a = _cor_trecho(_vit_seg, e, c)
		if mistura < 1.0 and not _vit_ant.empty():
			a = _cor_trecho(_vit_ant, t - _vit_ant_t0, c).linear_interpolate(a, mistura)
		cores[c] = a
	# ondas soltas so nas animacoes: atras das letras elas atrapalham a leitura
	if _vit_seg.get("tipo", "") == "padrao" and randf() < get_process_delta_time() * 1.6:
		_ondas_menu.append({"c": randi() % N, "t0": t, "cor": _paleta(randf())})


func _cor_trecho(sg: Dictionary, e: float, c: int) -> Color:
	var x = c % LADO
	var y = c / LADO
	match sg.get("tipo", ""):
		"texto":
			var b = Letreiro.brilho(sg["cols"], x, y, e, VEL_LETREIRO, 1, 2, int(sg["orient"]))
			if y == 0 or y == LADO - 1:
				# lampadas correndo nas bordas, como letreiro de cinema
				var lado_x = x if y == LADO - 1 else LADO - 1 - x
				var acesa = (lado_x + int(t * 9.0)) % 3 == 0
				return Jogos.escala(_paleta(x * 0.04 + t * 0.2), 0.42 if acesa else 0.03)
			return _cor_letra(b, x, y, 0.03)
		"duplo":
			if y == 0 or y == LADO - 1:
				return Color(0.01, 0.01, 0.02)
			var b = Letreiro.brilho_duplo(sg["cols"], x, y, e, VEL_LETREIRO)
			return _cor_letra(b, x, y, 0.025)
		"padrao":
			return _padrao(int(sg["k"]), c)
	return Color(0, 0, 0)


## letra do letreiro: arco-iris andando, com fundo bem escuro
func _cor_letra(b: float, x: int, y: int, fundo_v: float) -> Color:
	var fundo_k = Jogos.escala(_paleta(t * 0.05 + (x + y) * 0.03), fundo_v * (0.7 + 0.3 * sin(t * 2.0 + x * 0.6)))
	if b <= 0.0:
		return fundo_k
	var k = _paleta(x * 0.05 - t * 0.18).linear_interpolate(Color(1, 1, 1), 0.18)
	return fundo_k.linear_interpolate(Jogos.escala(k, 0.95), b)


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
		_:  # chuva de estrelas
			var fase = fmod(t * (0.35 + 0.05 * (x % 3)) + x * 0.37, 1.0)
			var cabeca = fase * 14.0 - 1.0
			var dist = cabeca - y
			if dist >= 0.0 and dist < 4.0:
				return Jogos.escala(_paleta(x * 0.08), 0.5 * pow(1.0 - dist / 4.0, 1.6))
			return Color(0.01, 0.012, 0.025)


## letreiro por cima do que ja esta na mesa: escurece o fundo e escreve.
## orient -1 = duplo (os dois lados leem ao mesmo tempo)
func _sobrepor_letreiro(cores: Array, cols: Array, e: float, vel: float, orient: int, k: Color, escurece: float) -> void:
	for c in N:
		var x = c % LADO
		var y = c / LADO
		var b = 0.0
		if orient < 0:
			b = Letreiro.brilho_duplo(cols, x, y, e, vel)
		else:
			b = Letreiro.brilho(cols, x, y, e, vel, 1, 2, orient)
		var base = Jogos.escala(cores[c], escurece)
		cores[c] = base.linear_interpolate(k, b) if b > 0.0 else base


## lado da mesa de onde o jogador le (pontos de entrada: P1/P2 em cima, P3/P4 embaixo)
func orient_jogador(p: int) -> int:
	return 2 if int((Jogos.PONTOS_ENTRADA[p] as Vector2).y) == 0 else 0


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


## antes do nivel 1: o nome do jogo escolhido passa na mesa, para os dois
## lados ao mesmo tempo, na cor do jogo (quem joga nao precisa olhar a TV)
func _pintar_nome_do_jogo(cores: Array) -> void:
	var jg: Dictionary = Jogos.JOGOS[partida.jogo]
	var cols = Letreiro.colunas(jg["curto"])
	var janela = Jogos.COMO_JOGAR - 0.3
	var vel = max(VEL_LETREIRO, (cols.size() + LADO) / janela)
	var e = (Jogos.INTERVALO + Jogos.COMO_JOGAR) - partida.intervalo
	var k: Color = (jg["cor"] as Color).linear_interpolate(Color(1, 1, 1), 0.2)
	_sobrepor_letreiro(cores, cols, e, vel, -1, k, 0.3)


## texto do fim que passa na mesa
func texto_fim_mesa() -> String:
	if ranking.empty():
		return ""
	if ranking.size() == 1:
		return "%d PONTOS!" % partida.pontos[ranking[0]]
	if empate:
		return "EMPATE!"
	var nome: String = rotulo_jogador(ranking[0]).strip_edges()
	nome = nome.split(" ")[0] if nome != "" else "P%d" % (ranking[0] + 1)
	return "%s VENCEU!" % nome.substr(0, 10)


## fim: a cor de quem venceu toma a mesa inteira, com fogos e o letreiro
## "P2 VENCEU!" passando virado para o lado de quem ganhou
func _pintar_fim(cores: Array, delta: float) -> void:
	var k: Color = Color(1, 1, 1) if empate else Jogos.CORES_JOG[ranking[0]]
	for c in N:
		var x = c % LADO
		var y = c / LADO
		var d = Vector2(x - 5.5, y - 5.5).length()
		var cheio: float = clamp(t_estado * 6.0 - d, 0.0, 1.0)
		var v = 0.12 + (0.45 + 0.15 * sin(t * 4.0 - d * 0.8)) * cheio
		cores[c] = Jogos.escala(k, v)
	var txt = texto_fim_mesa()
	if t_estado > 1.2 and txt != "" and partida != null:
		var cols = Letreiro.colunas(txt)
		var orient = -1 if empate else orient_jogador(ranking[0])
		var esc = 1 if orient < 0 else 2
		var dur = Letreiro.duracao(cols, esc, VEL_LETREIRO) + 0.6
		var e = fmod(t_estado - 1.2, dur)
		var letra = Color(1, 1, 1) if empate else k.linear_interpolate(Color(1, 1, 1), 0.55)
		_sobrepor_letreiro(cores, cols, e, VEL_LETREIRO, orient, letra, 0.35)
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


## escolha do jogo: 12 paineis 4x3 na mesa, cada um com a demonstracao
## animada do jogo; a borda acende na cor de quem votou nele
func _pintar_escolha(cores: Array) -> void:
	var k_demo: Color = Jogos.CORES_JOG[_primeiro_ativo()]
	for i in Jogos.JOGOS.size():
		var jg: Dictionary = Jogos.JOGOS[i]
		var x0 = (i % 3) * 4
		var y0 = (i / 3) * 3
		var quem = _votos_em(i)
		var foco = i == _jogo_em_foco()
		for ly in 3:
			for lx in 4:
				var c = (y0 + ly) * LADO + x0 + lx
				var k: Color = Jogos.demo(jg["id"], lx, ly, 4, 3, t + i * 0.37, k_demo)
				if not foco and quem.empty():
					k = Jogos.escala(k, 0.55)
				var borda = lx == 0 or lx == 3 or ly == 0 or ly == 2
				if borda and not quem.empty():
					var idx = (lx + ly + int(t * 6.0)) % quem.size()
					var kv: Color = Jogos.CORES_JOG[quem[idx]]
					if fmod(t * 3.0 + lx * 0.3 + ly * 0.2, 1.0) < 0.6:
						k = kv
				cores[c] = k


func _primeiro_ativo() -> int:
	for p in 4:
		if entrou[p]:
			return p
	return 0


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
				return [Vector2(960, 772), 520.0, 520.0, 520.0, 1.0]
			return [Vector2(960, 770), 760.0, 560.0, 400.0, 1.0]
		ESCOLHA:
			return [Vector2(530, 1500), 600.0, 600.0, 600.0, 0.0]   # a grade de cartoes faz o papel da mesa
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
	if estado != ESCOLHA:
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
			for s in ["ATÉ 4 JOGADORES", "12 JOGOS", "3 NÍVEIS", "GANHE TICKETS"]:
				var r: Rect2 = arte.chip(ci, Vector2(x, 738), s, 17, Color(1, 1, 1, 0.08 * a), Arte.com_alfa(Arte.TEXTO, a))
				x = r.end.x + 14.0
		1:
			arte.txt(ci, "rotulo", Vector2(96 + dx, 196), "12 JOGOS · ESCOLHA O SEU NA MESA", 24, Arte.com_alfa(Arte.CIANO, a))
			var destaque = int(fmod(t_estado, 9.0) / 0.75) % Jogos.JOGOS.size()
			var jd: Dictionary = Jogos.JOGOS[destaque]
			arte.txt(ci, "forte", Vector2(96 + dx, 836), "“" + jd["chamada"] + "”", arte.tam_que_cabe("forte", jd["chamada"], 28, 780),
				Arte.com_alfa(Arte.clarear(jd["cor"], 0.3), a))
			for j in Jogos.JOGOS.size():
				var aj = Arte.sai((fmod(t_estado, 9.0) - 0.05 * j) / 0.5) * a
				var jg: Dictionary = Jogos.JOGOS[j]
				var k: Color = jg["cor"]
				var r = Rect2(88 + dx + (j % 3) * 276, 222 + (j / 3) * 150, 262, 138)
				var foco = j == destaque
				arte.painel(ci, r, k, 0.7 if foco else 0.12, 18, aj)
				var q = Rect2(r.position + Vector2(16, 14), Vector2(96, 72))
				for yy in 3:
					for xx in 4:
						var kk: Color = Jogos.demo(jg["id"], xx, yy, 4, 3, t + j * 0.4, Jogos.CORES_JOG[j % 4])
						ci.draw_rect(Rect2(q.position + Vector2(xx * 24 + 1, yy * 24 + 1), Vector2(22, 22)),
							Color(0.06 + pow(kk.r, 0.7), 0.07 + pow(kk.g, 0.7), 0.1 + pow(kk.b, 0.7), aj))
				var nome: String = jg["curto"]
				arte.txt(ci, "titulo", r.position + Vector2(16, 120), nome, arte.tam_que_cabe("titulo", nome, 24, r.size.x - 32),
					Arte.com_alfa(Arte.TEXTO, aj))
				for e2 in 3:
					ci.draw_circle(r.position + Vector2(r.size.x - 26 - (2 - e2) * 18, 30), 7, Arte.com_alfa(k if e2 < int(jg["estrelas"]) else Color(1, 1, 1, 0.15), aj))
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
	arte.txt(ci, "rotulo", Vector2(r.end.x - 28, r.position.y + 58), Jogos.NOMES_JOG[p], 17, k if aceso else Arte.TEXTO3, 1)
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
		arte.chip(ci, Vector2(selo.end.x + 10, selo.position.y + 7), "%d SEGUIDOS" % _seq[p], 16, Arte.OURO, Arte.FUNDO)
	elif extra != "":
		arte.chip(ci, Vector2(selo.end.x + 10, selo.position.y + 7), extra, 16, Arte.com_alfa(Arte.OURO, 0.18), Arte.OURO)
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
		partida.vermelhos[p]], 20, Arte.TEXTO2)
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
		arte.chip(c_frente, pos, "DESATIVADO", 18, Color(0.03, 0.04, 0.08, 0.85), Arte.TEXTO2, "rotulo", 0)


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


## cartao "COMO JOGAR": nome, de onde voce conhece, demonstracao animada e as 3 regras
func _cartao_como_jogar(ci: CanvasItem, r: Rect2, j: int, a: float, extra_surpresa: Array = []) -> void:
	var jg: Dictionary = Jogos.JOGOS[j]
	var k: Color = jg["cor"]
	var kp: Color = Jogos.CORES_JOG[_primeiro_ativo()]
	arte.painel(ci, r, k, 0.55, 28, a)
	var x = r.position.x + 36
	arte.txt(ci, "rotulo", Vector2(x, r.position.y + 50), "COMO JOGAR", 18, Arte.com_alfa(k, a))
	arte.txt(ci, "rotulo", Vector2(r.end.x - 36 - 3 * 26, r.position.y + 50), "DIFICULDADE", 16, Arte.com_alfa(Arte.TEXTO2, a), 1)
	for s in 3:
		var cc = Vector2(r.end.x - 36 - (2 - s) * 26 - 10, r.position.y + 44)
		ci.draw_circle(cc, 9, Arte.com_alfa(k if s < int(jg["estrelas"]) else Color(1, 1, 1, 0.15), a))
	var nome: String = jg["nome"]
	var tam = arte.tam_que_cabe("titulo", nome, 52, r.size.x - 72)
	arte.neon(ci, "titulo", Vector2(x, r.position.y + 112), nome, tam, Arte.com_alfa(Arte.TEXTO, a), Arte.com_alfa(k, a), -1, 0.5)
	arte.txt(ci, "forte", Vector2(x, r.position.y + 154), jg["conhece"], arte.tam_que_cabe("forte", jg["conhece"], 24, r.size.x - 72),
		Arte.com_alfa(Arte.clarear(k, 0.35), a))
	# demonstracao ao vivo (6 x 6)
	var grande: bool = r.size.x > 1100.0
	var vertical: bool = r.size.y > r.size.x * 0.8
	var lado = min(420.0 if grande else 320.0, r.size.y - 300.0)
	var tam_regra = 28 if grande else 22
	var q = Rect2(x, r.position.y + 182, lado, lado)
	if vertical:
		lado = min(230.0, r.size.x - 72.0)
		q = Rect2(r.position.x + (r.size.x - lado) * 0.5, r.position.y + 180, lado, lado)
	arte.caixa(ci, q.grow(8), Color(0.01, 0.012, 0.025, 0.95 * a), 12, 2, Arte.com_alfa(k, 0.5 * a))
	var passo = lado / 6.0
	for yy in 6:
		for xx in 6:
			var kk: Color = Jogos.demo(jg["id"], xx, yy, 6, 6, t, kp)
			var cel = Rect2(q.position + Vector2(xx, yy) * passo + Vector2(3, 3), Vector2(passo - 6, passo - 6))
			ci.draw_rect(cel, Color(pow(kk.r, 0.7), pow(kk.g, 0.7), pow(kk.b, 0.7), a))
	arte.txt(ci, "leve", Vector2(q.position.x + lado * 0.5, q.end.y + 30), "demonstração", 16, Arte.com_alfa(Arte.TEXTO3, a), 0)
	# as 3 regras: o que bater (cor do jogador), o que evitar (vermelho), como ganhar mais
	var rx = q.end.x + 36
	var larg = r.end.x - 36 - rx - 56
	if vertical:
		rx = x
		larg = r.size.x - 72.0 - 56.0
	var icones = [kp, Jogos.COR_BOMBA, Arte.OURO]
	var titulos = ["BATA", "EVITE", "GANHE MAIS"]
	for i in 3:
		var y = q.position.y + 8 + i * (lado / 3.0)
		if vertical:
			y = q.end.y + 46 + i * 78.0
		ci.draw_rect(Rect2(rx, y + 4, 34, 34), Arte.com_alfa(icones[i], a))
		if i == 2:
			arte.estrela(ci, Vector2(rx + 17, y + 21), 12, Arte.com_alfa(Arte.FUNDO, a), t)
		arte.txt(ci, "rotulo", Vector2(rx + 50, y + 18), titulos[i], 18 if grande else 16, Arte.com_alfa(icones[i] if i != 1 else Arte.PERIGO, a))
		var regra: String = jg["regras"][i]
		_texto_quebrado(ci, "texto", Vector2(rx + 50, y + 52 + (8 if grande else 0)), regra, tam_regra, larg, Arte.com_alfa(Arte.TEXTO, a))
	# rodape do cartao: chamada (ou os 3 jogos sorteados da SURPRESA)
	var yb = r.end.y - 40
	if not extra_surpresa.empty():
		var s = "SORTEADOS:  " + PoolStringArray(extra_surpresa).join("  ·  ")
		arte.txt(ci, "forte", Vector2(x, yb), s, arte.tam_que_cabe("forte", s, 24, r.size.x - 72), Arte.com_alfa(Arte.OURO, a))
	else:
		arte.txt(ci, "forte", Vector2(x, yb), "“" + jg["chamada"] + "”", arte.tam_que_cabe("forte", jg["chamada"], 26, r.size.x - 90),
			Arte.com_alfa(Arte.OURO, a))


## texto em ate 2 linhas dentro de uma largura
func _texto_quebrado(ci: CanvasItem, fonte: String, pos: Vector2, s: String, tam: int, larg: float, k: Color) -> void:
	if arte.larg(fonte, s, tam) <= larg:
		arte.txt(ci, fonte, pos, s, tam, k)
		return
	var palavras = s.split(" ")
	var l1 = ""
	var i = 0
	while i < palavras.size() and arte.larg(fonte, (l1 + " " + palavras[i]).strip_edges(), tam) <= larg:
		l1 = (l1 + " " + palavras[i]).strip_edges()
		i += 1
	var resto = PoolStringArray(Array(palavras).slice(i, palavras.size() - 1)).join(" ") if i < palavras.size() else ""
	arte.txt(ci, fonte, pos + Vector2(0, -12), l1, tam, k)
	arte.txt(ci, fonte, pos + Vector2(0, tam + 2 - 12), resto, arte.tam_que_cabe(fonte, resto, tam, larg), k)


## a grade da tela espelha os paineis da mesa: 3 colunas x 4 linhas
func _rect_cartao_escolha(i: int) -> Rect2:
	var x0 = 56.0
	var y0 = 150.0
	var w = (960.0 - 2 * 16.0) / 3.0
	var h = (850.0 - 3 * 14.0) / 4.0
	return Rect2(x0 + (i % 3) * (w + 16.0), y0 + (i / 3) * (h + 14.0), w, h)


func _ui_escolha() -> void:
	var ci = c_ui
	var a = Arte.sai(t_estado / 0.4)
	arte.txt(ci, "rotulo", Vector2(60, 132), "TOQUE NA MESA O PAINEL NA MESMA POSIÇÃO DA TELA", 19, Arte.com_alfa(Arte.CIANO, a))
	var foco = _jogo_em_foco()
	var kd: Color = Jogos.CORES_JOG[_primeiro_ativo()]
	for i in Jogos.JOGOS.size():
		var jg: Dictionary = Jogos.JOGOS[i]
		var k: Color = jg["cor"]
		var r = _rect_cartao_escolha(i)
		var aj = Arte.sai((t_estado - 0.04 * i) / 0.4) * a
		var em_foco = i == foco
		var vs = _votos_em(i)
		if em_foco:
			var pulso = 0.5 + 0.5 * sin(t * 5.0)
			arte.caixa(ci, r.grow(4), Color(0, 0, 0, 0), 22, 4, Arte.com_alfa(k, (0.7 + 0.3 * pulso) * aj), 26,
				Arte.com_alfa(k, 0.35 * aj))
		arte.painel(ci, r, k, 0.75 if em_foco else (0.35 if not vs.empty() else 0.1), 18, aj)
		# demonstracao 4 x 3 (igual ao painel da mesa)
		var q = Rect2(r.position + Vector2(16, 18), Vector2(116, 87))
		arte.caixa(ci, q.grow(4), Color(0.01, 0.012, 0.025, 0.95 * aj), 8)
		for yy in 3:
			for xx in 4:
				var kk: Color = Jogos.demo(jg["id"], xx, yy, 4, 3, t + i * 0.37, kd)
				ci.draw_rect(Rect2(q.position + Vector2(xx * 29 + 1, yy * 29 + 1), Vector2(27, 27)),
					Color(0.05 + pow(kk.r, 0.7), 0.06 + pow(kk.g, 0.7), 0.09 + pow(kk.b, 0.7), aj))
		# nome em ate 2 linhas
		var nome: String = jg["curto"]
		var larg_nome = r.size.x - 164.0
		var palavras = nome.split(" ")
		if palavras.size() > 1 and arte.larg("titulo", nome, 22) > larg_nome:
			var meio = int(ceil(palavras.size() / 2.0))
			var l1 = PoolStringArray(Array(palavras).slice(0, meio - 1)).join(" ")
			var l2 = PoolStringArray(Array(palavras).slice(meio, palavras.size() - 1)).join(" ")
			var tn = int(min(arte.tam_que_cabe("titulo", l1, 22, larg_nome), arte.tam_que_cabe("titulo", l2, 22, larg_nome)))
			arte.txt(ci, "titulo", r.position + Vector2(148, 52), l1, tn, Arte.com_alfa(Arte.TEXTO, aj))
			arte.txt(ci, "titulo", r.position + Vector2(148, 80), l2, tn, Arte.com_alfa(Arte.TEXTO, aj))
		else:
			arte.txt(ci, "titulo", r.position + Vector2(148, 64), nome, arte.tam_que_cabe("titulo", nome, 22, larg_nome),
				Arte.com_alfa(Arte.TEXTO, aj))
		for e2 in 3:
			ci.draw_circle(r.position + Vector2(154 + e2 * 18, 102), 6,
				Arte.com_alfa(k if e2 < int(jg["estrelas"]) else Color(1, 1, 1, 0.15), aj))
		# chamada
		_texto_quebrado(ci, "texto", r.position + Vector2(18, 140), jg["chamada"], 18, r.size.x - 36,
			Arte.com_alfa(Arte.clarear(k, 0.35) if em_foco else Arte.TEXTO2, aj))
		# votos
		var xv = r.position.x + 18
		for p in vs:
			var cr: Rect2 = arte.chip(ci, Vector2(xv, r.end.y - 34), rotulo_jogador(p).substr(0, 8), 15, Jogos.CORES_JOG[p],
				Arte.FUNDO, "titulo")
			xv = cr.end.x + 8
	# coluna da direita: titulo, tempo, votos e o cartao COMO JOGAR
	var xd = 1056.0
	arte.neon(ci, "titulo", Vector2(xd, 128), "ESCOLHAM O JOGO!", 48, Arte.com_alfa(Arte.TEXTO, a), Arte.com_alfa(Arte.OURO, a), -1, 0.6)
	var centro = Vector2(W - 104, 158)
	arte.caixa(ci, Rect2(centro - Vector2(52, 52), Vector2(104, 104)), Color(0.05, 0.07, 0.13, 0.95), 52, 2, Color(1, 1, 1, 0.08))
	arte.anel(ci, centro, 42, 6, espera / TEMPO_ESCOLHA, Arte.OURO)
	arte.txt_meio(ci, "numero", centro + Vector2(0, -2), str(int(ceil(espera))), 40, Color(1, 1, 1), 0)
	var n_v = 0
	for p in 4:
		if not entrou[p]:
			continue
		var k: Color = Jogos.CORES_JOG[p]
		var voto = "escolhendo..." if votos[p] < 0 else Jogos.JOGOS[votos[p]]["curto"]
		arte.chip(ci, Vector2(xd + (n_v % 2) * 360, 176 + (n_v / 2) * 38), rotulo_jogador(p) + " · " + voto, 16,
			k if votos[p] >= 0 else Color(0.05, 0.07, 0.13, 0.9), Arte.FUNDO if votos[p] >= 0 else k, "forte")
		n_v += 1
	_cartao_como_jogar(ci, Rect2(xd, 262, W - 56 - xd, 738), foco, a)


func _frente_escolha() -> void:
	pass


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
	var k = Arte.PERIGO if urgente else (Arte.OURO if partida.reta_final else Arte.ROSA)
	arte.caixa(ci, Rect2(centro - Vector2(76, 76), Vector2(152, 152)), Color(0.05, 0.07, 0.13, 0.95), 76, 2, Color(1, 1, 1, 0.08))
	arte.anel(ci, centro, 62, 8, resta / dur if partida.intervalo <= 0.0 else 1.0, k)
	var bate = 1.0 + (0.18 * (1.0 - Arte.sai(fmod(resta, 1.0) / 0.3)) if urgente else 0.0)
	arte.txt_escala(ci, "numero", centro + Vector2(0, -6), str(int(ceil(resta))), 60,
		Color(1, 1, 1) if not urgente else Arte.clarear(k, 0.3), bate)
	arte.txt(ci, "rotulo", centro + Vector2(0, 38), "SEG", 15, Arte.TEXTO3, 0)
	# fases (bolinhas) e nome da fase
	var nf: int = partida.total_fases()
	for i in nf:
		var pos = Vector2(960 - (nf - 1) * 22 + i * 44, 184)
		var feita: bool = i < partida.fase
		var atual: bool = i == partida.fase
		ci.draw_circle(pos, 9 if atual else 6, Arte.CIANO if (feita or atual) else Color(1, 1, 1, 0.18))
	_placar()
	if partida.reta_final:
		arte.chip(ci, centro + Vector2(96, -40), "×2", 22, Arte.OURO, Arte.FUNDO, "titulo")


func _frente_jogo() -> void:
	var ci = c_frente
	_selos_desativados()
	_laterais_jogo()
	# antes do nivel 1: o cartao "COMO JOGAR" do jogo escolhido
	if partida.em_como_jogar():
		var e0: float = (Jogos.INTERVALO + Jogos.COMO_JOGAR) - partida.intervalo
		var a0 = Arte.sai(e0 / 0.4) * clamp((partida.intervalo - Jogos.INTERVALO) / 0.3, 0.0, 1.0)
		ci.draw_rect(Rect2(0, 0, W, H), Color(0.01, 0.015, 0.03, 0.7 * a0))
		var nomes_seq = []
		if partida.id_jogo() == "surpresa":
			for id in partida.sequencia:
				nomes_seq.append(Jogos.JOGOS[Jogos.indice_jogo(id)]["curto"])
		_cartao_como_jogar(ci, Rect2(260, 170, 1400, 800), partida.jogo, a0, nomes_seq)
		return
	# antes de cada nivel: nome e dica do nivel, depois 3, 2, 1
	if partida.intervalo > 0.0:
		var e: float = Jogos.INTERVALO - partida.intervalo
		var a = Arte.sai(e / 0.3) * (1.0 - Arte.sai((e - (Jogos.INTERVALO - 0.25)) / 0.25))
		var esc = 1.3 - 0.3 * Arte.sai_volta(e / 0.4)
		var r = Rect2(260, 520, 1400, 420)
		arte.caixa(ci, r, Color(0.04, 0.06, 0.12, 0.94 * a), 34, 2, Arte.com_alfa(Arte.CIANO, 0.5 * a), 30, Arte.com_alfa(Arte.CIANO, 0.25 * a))
		arte.txt(ci, "rotulo", Vector2(960, 576), "%s  ·  NÍVEL %d DE %d" % [partida.nome_jogo(), partida.fase + 1, partida.total_fases()], 24,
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


## paineis grandes dos dois lados da mesa: o que esta acontecendo agora
func _laterais_jogo() -> void:
	var ci = c_frente
	var f = partida.fase_atual
	if f == null or partida.intervalo > 0.0:
		return
	var L = Rect2(64, 540, 620, 440)
	var R = Rect2(W - 64 - 620, 540, 620, 440)
	var jg: Dictionary = Jogos.JOGOS[Jogos.indice_jogo(partida.id_nivel())]
	var k: Color = jg["cor"]
	if f is Jogos.Batatinha:
		var parado: bool = f.parado()
		for r in [L, R]:
			if parado:
				var pulso = 0.5 + 0.5 * sin(t * 12.0)
				arte.caixa(ci, r, Color(0.25, 0.01, 0.03, 0.85), 30, 4, Arte.com_alfa(Jogos.COR_BOMBA, 0.6 + 0.4 * pulso), 40,
					Arte.com_alfa(Jogos.COR_BOMBA, 0.4 * pulso))
				arte.txt_escala(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 170), "PAROU!", 110, Color(1, 0.85, 0.85),
					1.0 + 0.06 * pulso, Jogos.COR_BOMBA)
				arte.txt(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 300), "NÃO TOQUE!", 44, Arte.TEXTO, 0)
				arte.txt(ci, "texto", r.position + Vector2(r.size.x * 0.5, 360), "quem mexer perde 150", 26, Arte.TEXTO2, 0)
			else:
				arte.caixa(ci, r, Color(0.02, 0.12, 0.09, 0.8), 30, 3, Arte.com_alfa(k, 0.7))
				var silabas = ["BA", "TA", "TI", "NHA", "FRI", "TA", "1,", "2,", "3"]
				var n = int(clamp(floor(f.fracao() * silabas.size()) + 1, 1, silabas.size()))
				var l1 = PoolStringArray(Array(silabas).slice(0, min(n, 6) - 1)).join("-")
				var l2 = PoolStringArray(Array(silabas).slice(6, n - 1)).join(" ") if n > 6 else ""
				arte.txt(ci, "rotulo", r.position + Vector2(r.size.x * 0.5, 64), "A MÚSICA ESTÁ TOCANDO", 20, k, 0)
				arte.txt(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 170), l1, arte.tam_que_cabe("titulo", l1, 64, r.size.x - 60),
					Arte.TEXTO, 0)
				arte.txt_escala(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 268), l2, 72, Arte.OURO, 1.0, Arte.com_alfa(Arte.OURO, 0.4))
				arte.txt(ci, "forte", r.position + Vector2(r.size.x * 0.5, 370), "PEGUE AS LUZES DA SUA COR!", 30, k, 0)
				arte.barra(ci, Rect2(r.position.x + 60, r.end.y - 40, r.size.x - 120, 12), f.fracao(), Jogos.COR_BOMBA)
		if f.parado():
			for i in 2:
				var x0 = 0.0 if i == 0 else W - 90.0
				var kk = Color(1, 0, 0.1, 0.22 + 0.1 * sin(t * 12.0))
				var k0 = Color(1, 0, 0.1, 0.0)
				ci.draw_polygon(PoolVector2Array([Vector2(x0, 0), Vector2(x0 + 90, 0), Vector2(x0 + 90, H), Vector2(x0, H)]),
					PoolColorArray([kk if i == 0 else k0, k0 if i == 0 else kk, k0 if i == 0 else kk, kk if i == 0 else k0]))
		return
	if f is Jogos.Cadeiras:
		for r in [L, R]:
			if f.musica:
				var pula = abs(sin(t * 6.0)) * 14.0
				arte.caixa(ci, r, Color(0.14, 0.03, 0.12, 0.8), 30, 3, Arte.com_alfa(k, 0.7))
				arte.txt(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 170 - pula), "DANCE!", 96, k, 0)
				arte.txt(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 290), "NÃO TOQUE NA MESA", 36, Arte.TEXTO, 0)
				arte.txt(ci, "texto", r.position + Vector2(r.size.x * 0.5, 350), "espere a música parar", 26, Arte.TEXTO2, 0)
			else:
				arte.caixa(ci, r, Color(0.05, 0.08, 0.16, 0.9), 30, 4, Arte.com_alfa(Color(1, 1, 1), 0.8))
				arte.txt_escala(ci, "titulo", r.position + Vector2(r.size.x * 0.5, 150), "SENTA!", 110, Arte.TEXTO, 1.0 + 0.05 * sin(t * 20.0), k)
				var y = 250.0
				for p in partida.ativos:
					var l: Array = f.tempos[p]
					var txt = "%s  %s" % [rotulo_jogador(p), ("%.2f s" % float(l.back())) if (f.sentou[p] and not l.empty()) else "..."]
					arte.txt(ci, "forte", r.position + Vector2(r.size.x * 0.5, y), txt, 30, Jogos.CORES_JOG[p], 0)
					y += 44.0
		return
	# os outros jogos: o jogo e o nivel na esquerda, o placar ao vivo na direita
	arte.caixa(ci, L, Color(0.03, 0.05, 0.1, 0.72), 30, 2, Arte.com_alfa(k, 0.55))
	arte.txt(ci, "rotulo", L.position + Vector2(40, 60), "NÍVEL %d DE %d" % [partida.fase + 1, partida.total_fases()], 20, k)
	var nome: String = jg["curto"]
	arte.neon(ci, "titulo", L.position + Vector2(40, 132), nome, arte.tam_que_cabe("titulo", nome, 54, L.size.x - 80), Arte.TEXTO, k, -1, 0.5)
	arte.txt(ci, "forte", L.position + Vector2(40, 188), partida.nome_fase(), 30, Arte.clarear(k, 0.3))
	_texto_quebrado(ci, "texto", L.position + Vector2(40, 262), partida.dica(), 26, L.size.x - 80, Arte.TEXTO2)
	var yi = L.position.y + 330
	ci.draw_rect(Rect2(L.position.x + 40, yi, 30, 30), Jogos.CORES_JOG[_primeiro_ativo()])
	arte.txt_meio(ci, "forte", Vector2(L.position.x + 86, yi + 15), "BATA NA SUA COR", 26, Arte.TEXTO, -1)
	ci.draw_rect(Rect2(L.position.x + 40, yi + 48, 30, 30), Jogos.COR_BOMBA)
	arte.txt_meio(ci, "forte", Vector2(L.position.x + 86, yi + 63), "FUJA DO VERMELHO", 26, Arte.TEXTO, -1)
	# direita: lider, reta final e (na lava) o medidor
	arte.caixa(ci, R, Color(0.03, 0.05, 0.1, 0.72), 30, 2, Arte.com_alfa(Arte.OURO if partida.reta_final else k, 0.55))
	if partida.reta_final:
		var pulso = 0.5 + 0.5 * sin(t * 8.0)
		arte.txt(ci, "rotulo", R.position + Vector2(R.size.x * 0.5, 70), "RETA FINAL", 26, Arte.OURO, 0)
		arte.txt_escala(ci, "titulo", R.position + Vector2(R.size.x * 0.5, 190), "×2", 140, Arte.OURO, 1.0 + 0.08 * pulso,
			Arte.com_alfa(Arte.OURO, 0.5))
		arte.txt(ci, "forte", R.position + Vector2(R.size.x * 0.5, 300), "PONTOS EM DOBRO!", 34, Arte.TEXTO, 0)
	else:
		var l = partida.lider()
		arte.txt(ci, "rotulo", R.position + Vector2(R.size.x * 0.5, 70), "NA LIDERANÇA", 22, Arte.OURO, 0)
		if l >= 0 and partida.pontos[l] > 0 and partida.ativos.size() > 1:
			arte.icone_coroa(ci, R.position + Vector2(R.size.x * 0.5, 120), 50, Arte.OURO)
			arte.txt(ci, "titulo", R.position + Vector2(R.size.x * 0.5, 220), rotulo_jogador(l), 72, Jogos.CORES_JOG[l], 0)
			var seg = 0
			for q in partida.ativos:
				if q != l:
					seg = int(max(seg, partida.pontos[q]))
			arte.txt(ci, "forte", R.position + Vector2(R.size.x * 0.5, 290), "+%s pontos na frente" % Arte.milhar(partida.pontos[l] - seg),
				28, Arte.TEXTO2, 0)
		elif partida.ativos.size() == 1:
			arte.txt(ci, "titulo", R.position + Vector2(R.size.x * 0.5, 200), "BATA O", 48, Arte.TEXTO, 0)
			arte.txt(ci, "titulo", R.position + Vector2(R.size.x * 0.5, 262), "RECORDE!", 56, Arte.OURO, 0)
			var rec = int(recordes[0]["pontos"]) if not recordes.empty() else 0
			arte.txt(ci, "forte", R.position + Vector2(R.size.x * 0.5, 320), "recorde: %s" % Arte.milhar(rec), 28, Arte.TEXTO2, 0)
		else:
			arte.txt(ci, "titulo", R.position + Vector2(R.size.x * 0.5, 230), "VALENDO!", 64, Arte.TEXTO, 0)
		if f is Jogos.Lava:
			var nv: float = f.nivel_lava()
			var bar = Rect2(R.position.x + 60, R.end.y - 70, R.size.x - 120, 26)
			arte.txt(ci, "rotulo", bar.position + Vector2(0, -14), "NÍVEL DA LAVA", 18, Jogos.COR_BOMBA)
			arte.barra(ci, bar, nv, Jogos.COR_BOMBA)
	var resta_f = partida.resta_fase()
	arte.barra(ci, Rect2(R.position.x + 60, R.end.y - 26, R.size.x - 120, 8), resta_f / max(0.1, f.duracao),
		Arte.OURO if partida.reta_final else k)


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
	var xp = r.position.x + 272
	for pr in _premios.get(p, []):
		var cp: Rect2 = arte.chip(ci, Vector2(xp, r.position.y + 12), str(pr), 16,
			Arte.com_alfa(Arte.OURO, 0.9 * a), Arte.com_alfa(Arte.FUNDO, a), "forte")
		xp = cp.end.x + 8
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
	arte.txt(ci, "rotulo", Vector2(r.end.x - 36, cy + (58 if grande else 44)), "TICKETS", 16, Arte.com_alfa(Arte.TEXTO3, a), 1)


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
			dica = ""   # a dica do nivel ja aparece no painel ao lado da mesa
	if dica != "":
		arte.txt_meio(ci, "texto", Vector2(80, y), dica, arte.tam_que_cabe("texto", dica, 24, 980), Arte.TEXTO3, -1)
	var modo = ""
	if config.modo_ficha():
		modo = "MODO FICHA · %d FICHA%s" % [config.fichas, "S" if config.fichas != 1 else ""]
	elif config.modo_evento():
		modo = "MODO EVENTO · %d CADASTROS" % config.cadastros.size()
	var ok: bool = mesa.conectada()
	var status = ("MESA CONECTADA · %d/12 SENSORES" % mesa.numero_sensores()) if ok else "MESA DESCONECTADA · WI-FI GRIDBLAST"
	var k = Arte.VERDE if ok else Arte.PERIGO
	var w: float = arte.larg("rotulo", status, 16) + 64.0
	var r = Rect2(W - 72 - w, y - 20, w, 40)
	arte.caixa(ci, r, Color(0.05, 0.07, 0.13, 0.85), 20, 1, Arte.com_alfa(k, 0.35))
	ci.draw_circle(r.position + Vector2(24, 20), 6, Arte.com_alfa(k, 0.6 + 0.4 * sin(t * (2.0 if ok else 6.0))))
	arte.txt_meio(ci, "rotulo", r.position + Vector2(42, 20), status, 16, Arte.TEXTO2 if ok else k, -1)
	if modo != "":
		var wm: float = arte.larg("rotulo", modo, 16) + 40.0
		var rm = Rect2(r.position.x - 16 - wm, y - 20, wm, 40)
		arte.caixa(ci, rm, Color(0.05, 0.07, 0.13, 0.85), 20, 1, Arte.com_alfa(Arte.OURO, 0.45))
		arte.txt_meio(ci, "rotulo", rm.position + Vector2(20, 20), modo, 16, Arte.OURO, -1)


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
		# PC: F11 ou Alt+Enter alternam tela cheia / janela (antes de tudo)
		if event.scancode == KEY_F11 or (event.alt and event.scancode in [KEY_ENTER, KEY_KP_ENTER]):
			_alternar_tela_cheia()
			return
		if acao == "voltar":
			_t_voltar = t
		# menu do operador por cima de tudo
		if menu.aberto:
			if acao != "":
				menu.tecla(acao)
			elif event.scancode in [KEY_9, KEY_KP_9, KEY_MENU, KEY_F1, KEY_M]:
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
			KEY_9, KEY_KP_9, KEY_MENU, KEY_F1, KEY_M:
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
		ESCOLHA:
			for i in Jogos.JOGOS.size():
				if _rect_cartao_escolha(i).has_point(pos):
					mesa.injetar_toque(Jogos.celulas_painel(i)[5])
		ENTRADA:
			var rs = _rects_placar()
			for p in 4:
				if (rs[p] as Rect2).grow(30).has_point(pos):
					mesa.injetar_toque(Jogos.celulas_entrada(p)[0])
		ATRACAO, FIM:
			mesa.injetar_toque(randi() % N)


## PC: alterna tela cheia / janela. Ao sair da tela cheia, a janela fica com
## 3/4 do monitor (sempre 16:9) e centralizada. Na TV Box nao faz nada.
func _alternar_tela_cheia() -> void:
	if OS.has_feature("mobile"):
		return
	OS.window_fullscreen = not OS.window_fullscreen
	if not OS.window_fullscreen:
		var tela: Vector2 = OS.get_screen_size()
		var larg: float = min(tela.x * 0.75, tela.y * 0.75 * W / H)
		OS.window_size = Vector2(round(larg), round(larg * H / W))
		OS.center_window()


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
