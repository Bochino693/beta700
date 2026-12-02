extends Node
## GRID BLAST - som: trilhas em laco e efeitos (Godot 3.6).
##
## Os arquivos ficam em res://sons e sao gerados pelo script
## grid_blast/arte_fonte/gerar_sons.py (tudo original, sintetizado).
## Os volumes vem do menu do operador (config.gd).

const EFEITOS := ["acerto", "nota", "pinta", "ouro", "combo", "vermelho", "erro", "salva", "conta", "vai", "nivel",
	"faixa", "vez", "ficha", "sem_ficha", "entrou", "voto", "tecla", "selecionar", "escolha", "tique", "fim",
	"whoosh", "vitoria", "recorde", "chamariz", "batatinha", "parou", "cadeiras", "lider"]
const BPM := {"vitrine": 100.0, "jogo": 120.0}
const CANAIS := 12

var volume_musica_db = -15.0
var volume_efeitos_db = -4.0
var musica_ligada = true

var _fx = {}
var _canais = []
var _ultimo_ms = {}
var _musicas = {}
var _mus = []          # dois tocadores para a troca suave
var _alvo_vol = [-80.0, -80.0]
var _vel_fade = [40.0, 40.0]
var _atual = ""
var _lado = 0
var _abafar = 0.0      # abaixa a musica enquanto toca uma fanfarra ou o chamariz
var _ritmo = 1.0


func _ready() -> void:
	for n in EFEITOS:
		var cam = "res://sons/fx_%s.ogg" % n
		if ResourceLoader.exists(cam):
			_fx[n] = load(cam)
	for i in CANAIS:
		var p = AudioStreamPlayer.new()
		add_child(p)
		_canais.append(p)
	for n in ["vitrine", "jogo"]:
		var cam = "res://sons/musica_%s.ogg" % n
		if ResourceLoader.exists(cam):
			var s = load(cam)
			s.loop = true
			_musicas[n] = s
	for i in 2:
		var p = AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		_mus.append(p)


func aplicar_volumes(musica_db: float, efeitos_db: float) -> void:
	volume_musica_db = musica_db
	volume_efeitos_db = efeitos_db
	if _atual != "":
		_alvo_vol[_lado] = volume_musica_db


## toca um efeito; tom muda a altura (1 = normal)
func tocar(nome: String, tom: float = 1.0, vol_db: float = 0.0) -> void:
	if not _fx.has(nome) or volume_efeitos_db <= -79.0:
		return
	var agora = OS.get_ticks_msec()
	if agora - int(_ultimo_ms.get(nome, -1000)) < 30:
		return
	_ultimo_ms[nome] = agora
	var escolhido = null
	var mais_adiantado = -1.0
	for p in _canais:
		if not p.playing:
			escolhido = p
			break
		var pos: float = p.get_playback_position()
		if pos > mais_adiantado:
			mais_adiantado = pos
			escolhido = p
	escolhido.stream = _fx[nome]
	escolhido.pitch_scale = clamp(tom, 0.25, 4.0)
	escolhido.volume_db = volume_efeitos_db + vol_db
	escolhido.play()
	if nome == "vitoria" or nome == "recorde":
		_abafar = 3.5
	elif nome == "chamariz":
		_abafar = 6.5
	elif nome == "cadeiras" or nome == "batatinha":
		_abafar = 6.0   # a trilha abaixa enquanto a musica do jogo toca


## para um efeito que ainda esta tocando (a musica da danca das cadeiras)
func parar(nome: String) -> void:
	if not _fx.has(nome):
		return
	for p in _canais:
		if p.playing and p.stream == _fx[nome]:
			p.stop()
	if nome == "cadeiras" or nome == "batatinha":
		_abafar = 0.0


## troca a trilha com transicao suave ("" = silencio)
func musica(nome: String, fade: float = 0.8) -> void:
	if not musica_ligada:
		nome = ""
	if nome == _atual:
		return
	_atual = nome
	var velho = _lado
	_lado = 1 - _lado
	_alvo_vol[velho] = -80.0
	_vel_fade[velho] = 70.0 / max(fade, 0.05)
	if nome != "" and _musicas.has(nome):
		var novo: AudioStreamPlayer = _mus[_lado]
		novo.stream = _musicas[nome]
		novo.pitch_scale = 1.0
		novo.volume_db = -40.0
		novo.play()
		_alvo_vol[_lado] = volume_musica_db
		_vel_fade[_lado] = 40.0 / max(fade, 0.05)
	_ritmo = 1.0


## acelera a trilha (ultimos segundos da partida)
func ritmo(fator: float) -> void:
	_ritmo = fator


## pulso da batida da musica: 1 no bumbo, cai ate 0 (para o fundo pulsar)
func batida() -> float:
	if _atual == "" or not BPM.has(_atual):
		return 0.0
	var p: AudioStreamPlayer = _mus[_lado]
	if not p.playing:
		return 0.0
	var b = p.get_playback_position() * BPM[_atual] / 60.0 * p.pitch_scale
	return exp(-fmod(b, 1.0) * 5.0) * clamp((p.volume_db + 40.0) / 25.0, 0.0, 1.0)


func _process(delta: float) -> void:
	if _abafar > 0.0:
		_abafar -= delta
	for i in 2:
		var p: AudioStreamPlayer = _mus[i]
		if not p.playing:
			continue
		var alvo: float = _alvo_vol[i]
		if i == _lado and _abafar > 0.0:
			alvo -= 14.0 if _abafar > 0.4 else 14.0 * _abafar / 0.4
		p.volume_db = move_toward(p.volume_db, alvo, _vel_fade[i] * delta)
		if i == _lado:
			p.pitch_scale = lerp(p.pitch_scale, _ritmo, 0.1)
		if i != _lado and p.volume_db <= -79.0:
			p.stop()
