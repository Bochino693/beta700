extends RefCounted
## GRID BLAST - ligacao com a mesa (ESP32) por Wi-Fi/UDP.
##
## O ESP32 cria a rede Wi-Fi "GRIDBLAST" (IP 192.168.4.1). A TV Box entra
## nessa rede e este script:
##   - manda o quadro de cores dos 144 quadrados a cada quadro (ate 60 por segundo);
##   - recebe os toques (com numero de sequencia, reenviados por seguranca:
##     um pacote perdido no Wi-Fi nao perde o toque);
##   - recebe o "batimento" com os sensores ok e o que esta sendo tocado.
##
## Protocolo (bytes, inteiros little-endian):
##   TV -> mesa  'P'                                     procura a mesa
##   TV -> mesa  'L' brilho  R G B x 144                 quadro de LEDs
##   mesa -> TV  'H' boot(4) seq(4) sensores(2) varreduras_s(1) tocados(18)
##   mesa -> TV  'E' boot(4) seq(4) n(1) celula x n      ultimos toques;
##                                                       o ultimo tem numero seq

const LADO := 12
const N := 144
const PORTA_MESA := 4210
const PORTA_TV := 4211
const IP_PADRAO := "192.168.4.1"
const QUADRO_MS := 15  # cada quadro do jogo (60/s); TV Box mais lenta manda menos

var udp := PacketPeerUDP.new()
var ip_mesa := IP_PADRAO
var ip_fixo := false
var cores := PackedColorArray()   # o que a mesa deve mostrar (escreva aqui)
var brilho := 0.85
var tocados := PackedByteArray()   # 1 = tem mao em cima agora
var sensores_ok := 0               # bits: um por MPR121 respondendo
var varreduras_s := 0
var pacotes_recebidos := 0
var quadros_enviados := 0

var _toques: Array[int] = []
var _boot := -1
var _ultimo_seq := 0
var _ultimo_pacote_ms := -100000
var _prox_procura_ms := 0
var _prox_quadro_ms := 0
var _pacote_quadro := PackedByteArray()


func _init() -> void:
	cores.resize(N)
	cores.fill(Color.BLACK)
	tocados.resize(N)
	_pacote_quadro.resize(2 + N * 3)
	_pacote_quadro[0] = 0x4C  # 'L'


func iniciar(ip: String = "") -> void:
	if ip != "":
		ip_mesa = ip
		ip_fixo = true
	if udp.bind(PORTA_TV) != OK:
		push_warning("Mesa: porta UDP %d ocupada, usando outra" % PORTA_TV)
		udp.bind(0)
	udp.set_broadcast_enabled(true)


func conectada() -> bool:
	return Time.get_ticks_msec() - _ultimo_pacote_ms < 2000


func numero_sensores() -> int:
	var n := 0
	for i in 16:
		n += (sensores_ok >> i) & 1
	return n


## Devolve e limpa os toques que chegaram desde a ultima chamada
func pegar_toques() -> Array[int]:
	var r := _toques
	_toques = []
	return r


## Toque vindo da mesa virtual (mouse/tela) - entra na mesma fila
func injetar_toque(c: int) -> void:
	if c >= 0 and c < N:
		_toques.append(c)


func atualizar() -> void:
	var agora := Time.get_ticks_msec()
	while udp.get_available_packet_count() > 0:
		var pkt := udp.get_packet()
		if pkt.size() > 0:
			_tratar(pkt, udp.get_packet_ip())
	if not conectada() and agora >= _prox_procura_ms:
		_prox_procura_ms = agora + 1000
		_enviar(PackedByteArray([0x50]), ip_mesa)  # 'P'
		if not ip_fixo:
			_enviar(PackedByteArray([0x50]), "255.255.255.255")
	if agora >= _prox_quadro_ms:
		_prox_quadro_ms = agora + QUADRO_MS
		_enviar_quadro()


func _enviar(dados: PackedByteArray, ip: String) -> void:
	if udp.set_dest_address(ip, PORTA_MESA) == OK:
		udp.put_packet(dados)


func _enviar_quadro() -> void:
	_pacote_quadro[1] = clampi(int(brilho * 255.0), 0, 255)
	var k := 2
	for c in cores:
		_pacote_quadro[k] = clampi(int(c.r * 255.0 + 0.5), 0, 255)
		_pacote_quadro[k + 1] = clampi(int(c.g * 255.0 + 0.5), 0, 255)
		_pacote_quadro[k + 2] = clampi(int(c.b * 255.0 + 0.5), 0, 255)
		k += 3
	_enviar(_pacote_quadro, ip_mesa)
	quadros_enviados += 1


## Primeiro contato: ignora toques antigos que a mesa ainda esta reenviando.
## Mesa reiniciada (boot novo): a contagem dos toques recomeca do zero.
func _checar_boot(boot: int, seq: int) -> void:
	if boot == _boot:
		return
	_ultimo_seq = seq if _boot == -1 else 0
	_boot = boot


func _tratar(p: PackedByteArray, ip: String) -> void:
	match p[0]:
		0x48:  # 'H' batimento
			if p.size() < 30:
				return
			_checar_boot(p.decode_u32(1), p.decode_u32(5))
			sensores_ok = p.decode_u16(9)
			varreduras_s = p[11]
			for i in N:
				tocados[i] = (p[12 + (i >> 3)] >> (i & 7)) & 1
		0x45:  # 'E' toques
			if p.size() < 10:
				return
			var seq := p.decode_u32(5)
			var n := p[9]
			if p.size() < 10 + n:
				return
			_checar_boot(p.decode_u32(1), seq)
			for k in n:
				var s := seq - (n - 1 - k)
				if s > _ultimo_seq and p[10 + k] < N:
					_toques.append(p[10 + k])
			_ultimo_seq = maxi(_ultimo_seq, seq)
		_:
			return
	pacotes_recebidos += 1
	_ultimo_pacote_ms = Time.get_ticks_msec()
	if not ip_fixo:
		ip_mesa = ip
