extends Reference
## GRID BLAST - ligacao com a mesa (ESP32) por Wi-Fi/UDP (Godot 3.6).
##
## O ESP32 cria a rede Wi-Fi "GRIDBLAST" (IP 192.168.4.1). A TV Box entra
## nessa rede e este script:
##   - manda o quadro de cores dos 144 quadrados (ate 60 por segundo);
##   - recebe os toques (com numero de sequencia, reenviados por seguranca:
##     um pacote perdido no Wi-Fi nao perde o toque);
##   - recebe o "batimento" com os sensores ok e o que esta sendo tocado.
##
## Protocolo (bytes, inteiros little-endian):
##   TV -> mesa  'P'                                     procura a mesa
##   TV -> mesa  'L' brilho  R G B x 144                 quadro de LEDs
##   TV -> mesa  'M' modo(1) fichas(2)                   modo de operacao (0 livre,
##                                                       1 ficha, 2 evento), 1x por s
##   mesa -> TV  'H' boot(4) seq(4) sensores(2) varreduras_s(1) tocados(18)
##                   [fichas(4)]   total de fichas do moedeiro desde que a
##                                 mesa ligou (firmware novo; o antigo nao manda)
##   mesa -> TV  'E' boot(4) seq(4) n(1) celula x n      ultimos toques;
##                                                       o ultimo tem numero seq

const LADO := 12
const N := 144
const PORTA_MESA := 4210
const PORTA_TV := 4211
const IP_PADRAO := "192.168.4.1"
const QUADRO_MS := 16

var udp = PacketPeerUDP.new()
var ip_mesa = IP_PADRAO
var ip_fixo = false
var cores = []                   # o que a mesa deve mostrar (144 Color; escreva aqui)
var brilho = 0.85
var tocados = []                 # 1 = tem mao em cima agora
var sensores_ok = 0              # bits: um por MPR121 respondendo
var varreduras_s = 0
var pacotes_recebidos = 0
var quadros_enviados = 0
var boot_mesa = -1               # numero de boot da mesa (muda quando ela reinicia)
var fichas_total = -1            # fichas do moedeiro desde que a mesa ligou (-1 = sem moedeiro)
var modo_operacao = 0            # o main.gd preenche: 0 livre, 1 ficha, 2 evento
var fichas_guardadas = 0
var _prox_modo_ms = 0

var _toques = []
var _boot = -1
var _ultimo_seq = 0
var _ultimo_pacote_ms = -100000
var _prox_procura_ms = 0
var _prox_quadro_ms = 0
var _leitor = StreamPeerBuffer.new()


func _init() -> void:
	for i in N:
		cores.append(Color(0, 0, 0))
		tocados.append(0)


func iniciar(ip: String = "") -> void:
	if ip != "":
		ip_mesa = ip
		ip_fixo = true
	if udp.listen(PORTA_TV) != OK:
		push_warning("Mesa: porta UDP %d ocupada, usando outra" % PORTA_TV)
		udp.listen(0)
	udp.set_broadcast_enabled(true)


func conectada() -> bool:
	return OS.get_ticks_msec() - _ultimo_pacote_ms < 2000


func numero_sensores() -> int:
	var n = 0
	for i in 16:
		n += (sensores_ok >> i) & 1
	return n


## Devolve e limpa os toques que chegaram desde a ultima chamada
func pegar_toques() -> Array:
	var r = _toques
	_toques = []
	return r


## Toque vindo da mesa virtual (mouse/tela) - entra na mesma fila
func injetar_toque(c: int) -> void:
	if c >= 0 and c < N:
		_toques.append(c)


func atualizar() -> void:
	var agora = OS.get_ticks_msec()
	while udp.get_available_packet_count() > 0:
		var pkt = udp.get_packet()
		if pkt.size() > 0:
			_tratar(pkt, udp.get_packet_ip())
	if not conectada() and agora >= _prox_procura_ms:
		_prox_procura_ms = agora + 1000
		_enviar(PoolByteArray([0x50]), ip_mesa)  # 'P'
		if not ip_fixo:
			_enviar(PoolByteArray([0x50]), "255.255.255.255")
	if agora >= _prox_modo_ms and (conectada() or ip_fixo):
		_prox_modo_ms = agora + 1000
		var fg = int(clamp(fichas_guardadas, 0, 65535))
		_enviar(PoolByteArray([0x4D, modo_operacao, fg & 0xFF, (fg >> 8) & 0xFF]), ip_mesa)   # 'M'
	if agora >= _prox_quadro_ms:
		_prox_quadro_ms = agora + QUADRO_MS
		if conectada() or ip_fixo:
			_enviar_quadro()


func _enviar(dados: PoolByteArray, ip: String) -> void:
	if udp.set_dest_address(ip, PORTA_MESA) == OK:
		udp.put_packet(dados)


func _enviar_quadro() -> void:
	var p = PoolByteArray()
	p.resize(2 + N * 3)
	p[0] = 0x4C  # 'L'
	p[1] = int(clamp(brilho * 255.0, 0, 255))
	var k = 2
	for c in cores:
		p[k] = int(clamp(c.r * 255.0 + 0.5, 0, 255))
		p[k + 1] = int(clamp(c.g * 255.0 + 0.5, 0, 255))
		p[k + 2] = int(clamp(c.b * 255.0 + 0.5, 0, 255))
		k += 3
	_enviar(p, ip_mesa)
	quadros_enviados += 1


func _u32(p: PoolByteArray, pos: int) -> int:
	return p[pos] | (p[pos + 1] << 8) | (p[pos + 2] << 16) | (p[pos + 3] << 24)


## Primeiro contato: ignora toques antigos que a mesa ainda esta reenviando.
## Mesa reiniciada (boot novo): a contagem dos toques recomeca do zero.
func _checar_boot(boot: int, seq: int) -> void:
	if boot == _boot:
		return
	_ultimo_seq = seq if _boot == -1 else 0
	_boot = boot


func _tratar(p: PoolByteArray, ip: String) -> void:
	match p[0]:
		0x48:  # 'H' batimento
			if p.size() < 30:
				return
			_checar_boot(_u32(p, 1), _u32(p, 5))
			sensores_ok = p[9] | (p[10] << 8)
			varreduras_s = p[11]
			for i in N:
				tocados[i] = (p[12 + (i >> 3)] >> (i & 7)) & 1
			boot_mesa = _u32(p, 1)
			if p.size() >= 34:
				fichas_total = _u32(p, 30)
		0x45:  # 'E' toques
			if p.size() < 10:
				return
			var seq = _u32(p, 5)
			var n: int = p[9]
			if p.size() < 10 + n:
				return
			_checar_boot(_u32(p, 1), seq)
			for k in n:
				var s = seq - (n - 1 - k)
				if s > _ultimo_seq and p[10 + k] < N:
					_toques.append(p[10 + k])
			_ultimo_seq = int(max(_ultimo_seq, seq))
		_:
			return
	pacotes_recebidos += 1
	_ultimo_pacote_ms = OS.get_ticks_msec()
	if not ip_fixo:
		ip_mesa = ip
