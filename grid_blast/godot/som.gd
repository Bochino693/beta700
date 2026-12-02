extends Node
## GRID BLAST - som: trilhas em laco e efeitos.
##
## Os arquivos ficam em res://sons e sao gerados pelo script
## grid_blast/arte_fonte/gerar_sons.py (tudo original, sintetizado).
## Volumes no topo do main.gd.

const EFEITOS := ["toque", "selecionar", "whoosh", "bip", "bip_alto", "vai", "pinta", "salva", "bomba", "ouro",
	"gota", "erro", "rebate", "gol", "tique", "combo", "fim", "vitoria", "recorde"]
const CANAIS := 12

var volume_musica_db := -10.0
var volume_efeitos_db := -2.0
var musica_ligada := true

var _fx := {}
var _canais: Array[AudioStreamPlayer] = []
var _ultimo_ms := {}
var _musicas := {}
var _mus: Array[AudioStreamPlayer] = []
var _atual := ""
var _lado := 0
var _abafar := 0.0   # abaixa a musica enquanto toca uma fanfarra


func _ready() -> void:
	for n in EFEITOS:
		var cam := "res://sons/fx_%s.ogg" % n
		if ResourceLoader.exists(cam):
			_fx[n] = load(cam)
	for i in CANAIS:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_canais.append(p)
	for n in ["vitrine", "jogo"]:
		var cam := "res://sons/musica_%s.ogg" % n
		if ResourceLoader.exists(cam):
			var s: AudioStreamOggVorbis = load(cam)
			s.loop = true
			_musicas[n] = s
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		add_child(p)
		_mus.append(p)


## toca um efeito; tom muda a altura (1 = normal)
func tocar(nome: String, tom: float = 1.0, vol_db: float = 0.0) -> void:
	if not _fx.has(nome):
		return
	var agora := Time.get_ticks_msec()
	if agora - int(_ultimo_ms.get(nome, -1000)) < 25:
		return  # o mesmo som duas vezes no mesmo instante so soma volume
	_ultimo_ms[nome] = agora
	var escolhido: AudioStreamPlayer = null
	var mais_adiantado := -1.0
	for p in _canais:
		if not p.playing:
			escolhido = p
			break
		var pos := p.get_playback_position()
		if pos > mais_adiantado:
			mais_adiantado = pos
			escolhido = p
	escolhido.stream = _fx[nome]
	escolhido.pitch_scale = clampf(tom, 0.25, 4.0)
	escolhido.volume_db = volume_efeitos_db + vol_db
	escolhido.play()
	if nome == "vitoria" or nome == "recorde":
		_abafar = 3.5


## troca a trilha com transicao suave ("" = silencio)
func musica(nome: String, fade: float = 0.8) -> void:
	if not musica_ligada:
		nome = ""
	if nome == _atual:
		return
	_atual = nome
	var velho := _mus[_lado]
	_lado = 1 - _lado
	var novo := _mus[_lado]
	if velho.playing:
		var tw := create_tween()
		tw.tween_property(velho, "volume_db", -60.0, fade)
		tw.tween_callback(velho.stop)
	if nome != "" and _musicas.has(nome):
		novo.stream = _musicas[nome]
		novo.pitch_scale = 1.0
		novo.volume_db = -40.0
		novo.play()
		var tw2 := create_tween()
		tw2.tween_property(novo, "volume_db", volume_musica_db, fade)


## acelera a trilha (ultimos segundos da partida)
func ritmo(fator: float) -> void:
	var p := _mus[_lado]
	if p.playing:
		p.pitch_scale = lerpf(p.pitch_scale, fator, 0.1)


func _process(delta: float) -> void:
	if _abafar > 0.0:
		_abafar -= delta
		var p := _mus[_lado]
		if p.playing:
			p.volume_db = volume_musica_db - (14.0 if _abafar > 0.4 else 14.0 * _abafar / 0.4)
