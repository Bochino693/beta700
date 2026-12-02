extends Node
## GRID BLAST - configuracoes do operador, fichas e cadastros do evento.
##
## MODOS DE OPERACAO
##   LIVRE   qualquer um joga, sem ficha
##   FICHA   cada jogador gasta FICHAS_POR_JOGADOR para entrar. As fichas que
##           sobram ficam guardadas (ate depois de desligar) para os proximos.
##           As fichas chegam do moedeiro ligado na mesa (ESP32) ou do menu.
##   EVENTO  cada jogador preenche nome, idade, telefone e cidade antes de
##           jogar. Os cadastros ficam salvos com os pontos de cada um.
##
## Os cadastros podem ser baixados por qualquer celular na mesma rede da
## TV Box: abra no navegador o endereco que o menu do operador mostra
## (http://IP-DA-TV-BOX:8080). Tem a lista na tela e a planilha .csv.

const ARQUIVO := "user://grid_blast.cfg"
const ARQUIVO_CADASTROS := "user://cadastros_evento.csv"
const PORTA_HTTP := 8080

const MODOS := ["livre", "ficha", "evento"]
const NOMES_MODOS := {"livre": "LIVRE", "ficha": "FICHA", "evento": "EVENTO"}

# valores padrao
var modo = "livre"
var fichas_por_jogador = 1
var fichas = 0
var tempo_nivel = 20
var vol_musica = 6           # 0 a 10
var vol_efeitos = 8          # 0 a 10
var pontos_ticket = 500
var chamariz = true
var chamariz_intervalo = 45  # segundos
var mesa_tv = "plana"        # "plana" (de frente, como o jogo original) ou "3d"
var _moedeiro_boot = -1
var _moedeiro_total = 0

var cadastros = []           # {"id","data","hora","nome","idade","telefone","cidade","jogo","pontos"}

var _http = TCP_Server.new()
var _conexoes = []           # {"s": StreamPeerTCP, "t0": ms, "buf": String}
var http_ok = false


func _ready() -> void:
	carregar()
	_carregar_cadastros()
	http_ok = _http.listen(PORTA_HTTP) == OK


func carregar() -> void:
	var cf = ConfigFile.new()
	if cf.load(ARQUIVO) != OK:
		return
	modo = str(cf.get_value("config", "modo", modo))
	if not MODOS.has(modo):
		modo = "livre"
	fichas_por_jogador = int(cf.get_value("config", "fichas_por_jogador", fichas_por_jogador))
	tempo_nivel = int(cf.get_value("config", "tempo_nivel", tempo_nivel))
	vol_musica = int(cf.get_value("config", "vol_musica", vol_musica))
	vol_efeitos = int(cf.get_value("config", "vol_efeitos", vol_efeitos))
	pontos_ticket = int(cf.get_value("config", "pontos_ticket", pontos_ticket))
	chamariz = bool(cf.get_value("config", "chamariz", chamariz))
	chamariz_intervalo = int(cf.get_value("config", "chamariz_intervalo", chamariz_intervalo))
	mesa_tv = str(cf.get_value("config", "mesa_tv", mesa_tv))
	fichas = int(cf.get_value("fichas", "guardadas", 0))
	_moedeiro_boot = int(cf.get_value("fichas", "moedeiro_boot", -1))
	_moedeiro_total = int(cf.get_value("fichas", "moedeiro_total", 0))


func salvar() -> void:
	var cf = ConfigFile.new()
	cf.load(ARQUIVO)   # mantem as outras secoes (recordes)
	cf.set_value("config", "modo", modo)
	cf.set_value("config", "fichas_por_jogador", fichas_por_jogador)
	cf.set_value("config", "tempo_nivel", tempo_nivel)
	cf.set_value("config", "vol_musica", vol_musica)
	cf.set_value("config", "vol_efeitos", vol_efeitos)
	cf.set_value("config", "pontos_ticket", pontos_ticket)
	cf.set_value("config", "chamariz", chamariz)
	cf.set_value("config", "chamariz_intervalo", chamariz_intervalo)
	cf.set_value("config", "mesa_tv", mesa_tv)
	cf.set_value("fichas", "guardadas", fichas)
	cf.set_value("fichas", "moedeiro_boot", _moedeiro_boot)
	cf.set_value("fichas", "moedeiro_total", _moedeiro_total)
	cf.save(ARQUIVO)


static func db_de(v: int, base: float) -> float:
	return -80.0 if v <= 0 else base + v * 2.5


func db_musica() -> float:
	return db_de(vol_musica, -30.0)


func db_efeitos() -> float:
	return db_de(vol_efeitos, -24.0)


# =============================================================================
#  FICHAS
# =============================================================================

func modo_ficha() -> bool:
	return modo == "ficha"


func modo_evento() -> bool:
	return modo == "evento"


## alguem pode entrar agora? (no modo ficha: so com ficha guardada)
func pode_entrar() -> bool:
	return not modo_ficha() or fichas >= fichas_por_jogador


## gasta as fichas de um jogador; false = nao tem ficha suficiente
func gastar_ficha() -> bool:
	if not modo_ficha():
		return true
	if fichas < fichas_por_jogador:
		return false
	fichas -= fichas_por_jogador
	salvar()
	return true


func adicionar_fichas(n: int) -> void:
	fichas = int(clamp(fichas + n, 0, 999))
	salvar()


## O moedeiro conta as fichas desde que a mesa ligou (total + numero de boot).
## Aqui vira credito so o que ainda nao foi contado, mesmo se a TV Box
## reiniciou no meio. Devolve quantas fichas novas entraram.
func atualizar_moedeiro(boot: int, total: int) -> int:
	if boot < 0 or total < 0:
		return 0
	var novas = 0
	if boot != _moedeiro_boot:
		novas = total               # mesa reiniciou: tudo desde o boot e novo
	elif total > _moedeiro_total:
		novas = total - _moedeiro_total
	if boot == _moedeiro_boot and total == _moedeiro_total:
		return 0
	_moedeiro_boot = boot
	_moedeiro_total = total
	if novas > 0:
		fichas = int(clamp(fichas + novas, 0, 999))
	salvar()
	return novas


# =============================================================================
#  CADASTROS DO EVENTO
# =============================================================================

func novo_cadastro(nome: String, idade: String, telefone: String, cidade: String) -> Dictionary:
	var d = OS.get_datetime()
	var c = {"id": cadastros.size() + 1, "data": "%02d/%02d/%04d" % [d["day"], d["month"], d["year"]],
		"hora": "%02d:%02d" % [d["hour"], d["minute"]], "nome": nome.strip_edges(), "idade": idade,
		"telefone": telefone, "cidade": cidade.strip_edges(), "jogo": "", "pontos": 0}
	cadastros.append(c)
	salvar_cadastros()
	return c


func registrar_pontos(id: int, jogo: String, pontos: int) -> void:
	for c in cadastros:
		if int(c["id"]) == id:
			c["jogo"] = jogo
			c["pontos"] = int(max(int(c["pontos"]), pontos))
	salvar_cadastros()


## os melhores cadastrados (para o ranking do evento)
func ranking_evento(n: int = 5) -> Array:
	var r = cadastros.duplicate()
	r.sort_custom(self, "_maior")
	return r.slice(0, int(min(n, r.size())) - 1) if not r.empty() else []


func _maior(a: Dictionary, b: Dictionary) -> bool:
	return int(a["pontos"]) > int(b["pontos"])


static func _campo(s) -> String:
	var t = str(s).replace("\"", "'").replace("\n", " ")
	return "\"%s\"" % t


func csv() -> String:
	var linhas = ["id;data;hora;nome;idade;telefone;cidade;jogo;pontos"]
	for c in cadastros:
		linhas.append("%d;%s;%s;%s;%s;%s;%s;%s;%d" % [int(c["id"]), c["data"], c["hora"], _campo(c["nome"]),
			_campo(c["idade"]), _campo(c["telefone"]), _campo(c["cidade"]), _campo(c["jogo"]), int(c["pontos"])])
	return PoolStringArray(linhas).join("\n") + "\n"


func salvar_cadastros() -> void:
	var f = File.new()
	if f.open(ARQUIVO_CADASTROS, File.WRITE) == OK:
		f.store_string(csv())
		f.close()


func _carregar_cadastros() -> void:
	cadastros = []
	var f = File.new()
	if f.open(ARQUIVO_CADASTROS, File.READ) != OK:
		return
	var primeira = true
	while not f.eof_reached():
		var l = f.get_line()
		if primeira:
			primeira = false
			continue
		if l.strip_edges() == "":
			continue
		var v = []
		for x in l.split(";"):
			v.append(str(x).trim_prefix("\"").trim_suffix("\""))
		if v.size() < 9:
			continue
		cadastros.append({"id": int(v[0]), "data": v[1], "hora": v[2], "nome": v[3], "idade": v[4],
			"telefone": v[5], "cidade": v[6], "jogo": v[7], "pontos": int(v[8])})
	f.close()


func zerar_cadastros() -> void:
	cadastros = []
	salvar_cadastros()


## tenta copiar a planilha para a pasta Download do aparelho
func exportar_downloads() -> String:
	var pasta = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if pasta == "":
		return ""
	var caminho = pasta.plus_file("grid_blast_cadastros.csv")
	var f = File.new()
	if f.open(caminho, File.WRITE) != OK:
		return ""
	f.store_string(char(0xFEFF) + csv())
	f.close()
	return caminho


# =============================================================================
#  PAGINA PARA O CELULAR (http://IP:8080)
# =============================================================================

func enderecos() -> Array:
	var r = []
	for ip in IP.get_local_addresses():
		var s = str(ip)
		if s.find(":") < 0 and not s.begins_with("127.") and not s.begins_with("169.254"):
			r.append(s)
	return r


func link() -> String:
	var ips = enderecos()
	if ips.empty() or not http_ok:
		return ""
	return "http://%s:%d" % [ips[0], PORTA_HTTP]


func _process(_delta: float) -> void:
	if not http_ok:
		return
	while _http.is_connection_available():
		_conexoes.append({"s": _http.take_connection(), "t0": OS.get_ticks_msec(), "buf": ""})
	var vivas = []
	for k in _conexoes:
		var s: StreamPeerTCP = k["s"]
		if s.get_status() != StreamPeerTCP.STATUS_CONNECTED or OS.get_ticks_msec() - int(k["t0"]) > 3000:
			s.disconnect_from_host()
			continue
		var n = s.get_available_bytes()
		if n > 0:
			k["buf"] = str(k["buf"]) + s.get_utf8_string(n)
		var buf: String = k["buf"]
		if buf.find("\r\n\r\n") >= 0 or buf.find("\n\n") >= 0:
			_responder(s, buf)
			s.disconnect_from_host()
			continue
		vivas.append(k)
	_conexoes = vivas


func _responder(s: StreamPeerTCP, pedido: String) -> void:
	var linha = pedido.split("\n")[0]
	var partes = linha.split(" ")
	var caminho = partes[1] if partes.size() > 1 else "/"
	var corpo: PoolByteArray
	var tipo = "text/html; charset=utf-8"
	var extra = ""
	if caminho.begins_with("/cadastros.csv"):
		corpo = (char(0xFEFF) + csv()).to_utf8()
		tipo = "text/csv; charset=utf-8"
		extra = "Content-Disposition: attachment; filename=\"grid_blast_cadastros.csv\"\r\n"
	else:
		corpo = _pagina().to_utf8()
	var cab = "HTTP/1.1 200 OK\r\nContent-Type: %s\r\nContent-Length: %d\r\n%sConnection: close\r\n\r\n" % [
		tipo, corpo.size(), extra]
	s.put_data(cab.to_utf8())
	s.put_data(corpo)


static func _html(t) -> String:
	return str(t).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


func _pagina() -> String:
	var linhas = ""
	var lista = cadastros.duplicate()
	lista.invert()
	for c in lista:
		linhas += "<tr><td>%d</td><td>%s %s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%s</td><td>%d</td></tr>" % [
			int(c["id"]), c["data"], c["hora"], _html(c["nome"]), _html(c["idade"]), _html(c["telefone"]),
			_html(c["cidade"]), _html(c["jogo"]), int(c["pontos"])]
	return """<!doctype html><html lang="pt-br"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>GRID BLAST - cadastros</title>
<style>body{font-family:sans-serif;background:#0a0f1f;color:#f4f7ff;margin:16px}a{color:#22e1ff}
table{border-collapse:collapse;width:100%%;font-size:14px}td,th{border-bottom:1px solid #2a3150;padding:6px;text-align:left}
th{color:#22e1ff}.b{display:inline-block;background:#22e1ff;color:#05070e;padding:10px 16px;border-radius:8px;
text-decoration:none;font-weight:bold;margin:8px 0}</style></head><body>
<h1>GRID BLAST · cadastros do evento</h1><p>%d cadastros · modo atual: %s</p>
<a class="b" href="/cadastros.csv">Baixar planilha (.csv)</a>
<table><tr><th>#</th><th>Quando</th><th>Nome</th><th>Idade</th><th>Telefone</th><th>Cidade</th><th>Jogo</th><th>Pontos</th></tr>
%s</table></body></html>""" % [cadastros.size(), NOMES_MODOS[modo], linhas]
