extends Node
## The connector's listener inside Pixelorama. It answers on 127.0.0.1 only; request_guard.gd judges the head of each
## request, command_table.gd its body, and only then does draw_commands.gd touch Pixelorama. It runs in _process, on
## the main thread, so commands never overlap. Derived from pix-MCP (see README.md and LICENSE).

const BridgeConfig := preload("bridge_config.gd")
const RequestGuard := preload("request_guard.gd")
const CommandTable := preload("command_table.gd")

const TAG := "[spirit-bakery-bridge] "
const MAX_CLIENTS := 8
const TIMEOUT_MSEC := 5000
const CHUNK := 65536
const REASONS: Dictionary[int, String] = {200: "OK", 400: "Bad Request", 401: "Unauthorized", 403: "Forbidden",
	404: "Not Found", 411: "Length Required", 413: "Content Too Large", 415: "Unsupported Media Type",
	431: "Request Header Fields Too Large", 503: "Service Unavailable"}


class Client:
	var peer: StreamPeerTCP
	var received := PackedByteArray()
	var body_from: int = -1
	var body_length: int = 0
	var body_hash: String = ""
	## Both set once the request has proved itself; from then on the answers are signed.
	var token: String = ""
	var nonce: String = ""
	var answer := PackedByteArray()
	var last_msec: int = Time.get_ticks_msec()


## What carries out the checked commands: `run(command, params) -> Dictionary`. The security test puts a stub here.
var commands: RefCounted = null
var config_path: String = BridgeConfig.default_path()

var _server := TCPServer.new()
var _port: int = 0
var _table: RefCounted = null
var _clients: Array[Client] = []
var _started_msec: int = 0
## Nonce of a good request -> when it came; kept as long as its signature is young enough to be sent again.
var _nonces: Dictionary[String, int] = {}


func _enter_tree() -> void:
	# Pixelorama pauses itself when another window has the focus.
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var here: String = (get_script() as Script).resource_path.get_base_dir()
	_table = CommandTable.new(here.path_join("commands.json"))
	if commands == null:
		var api: Node = get_node_or_null(^"/root/ExtensionsApi")
		if api == null:
			push_error(TAG + "not inside Pixelorama")
			return
		commands = (load(here.path_join("draw_commands.gd")) as GDScript).new(api)
	var config := BridgeConfig.new(config_path)
	if not config.error.is_empty():
		push_error(TAG + "not started: " + config.error)
		return
	_port = config.port
	if _server.listen(_port, "127.0.0.1") != OK:
		push_error(TAG + "not started: port %d is taken" % _port)
		return
	_started_msec = RequestGuard.now_msec()
	print(TAG + "listening on 127.0.0.1:%d" % _port)


func _exit_tree() -> void:
	_server.stop()
	for client: Client in _clients:
		client.peer.disconnect_from_host()
	_clients.clear()


func _process(_delta: float) -> void:
	while _server.is_listening() and _server.is_connection_available():
		var peer: StreamPeerTCP = _server.take_connection()
		if _clients.size() >= MAX_CLIENTS or peer.get_connected_host() != "127.0.0.1":
			peer.disconnect_from_host()
			continue
		var client := Client.new()
		client.peer = peer
		_clients.append(client)
	for i: int in range(_clients.size() - 1, -1, -1):
		if not _serve(_clients[i]):
			_clients[i].peer.disconnect_from_host()
			_clients.remove_at(i)


## One step of a connection; false when it is over.
func _serve(client: Client) -> bool:
	client.peer.poll()
	if client.peer.get_status() != StreamPeerTCP.STATUS_CONNECTED \
			or Time.get_ticks_msec() - client.last_msec > TIMEOUT_MSEC:
		return false
	if client.answer.is_empty():
		_receive(client)
	if client.answer.is_empty():
		return true
	var sent: Array = client.peer.put_partial_data(client.answer.slice(0, CHUNK))
	if sent[0] != OK:
		return false
	if sent[1] > 0:
		client.last_msec = Time.get_ticks_msec()
		client.answer = client.answer.slice(sent[1])
	return not client.answer.is_empty()


func _receive(client: Client) -> void:
	var limit: int = RequestGuard.MAX_HEAD + 4
	if client.body_from >= 0:
		limit = client.body_from + client.body_length
	var wanted: int = mini(client.peer.get_available_bytes(), limit - client.received.size())
	if wanted > 0:
		var data: Array = client.peer.get_data(wanted)
		if data[0] == OK:
			client.received.append_array(data[1])
	var config: BridgeConfig = null
	if client.body_from < 0:
		var end: int = _head_end(client.received)
		if end < 0:
			if client.received.size() >= limit:
				_answer(client, 431, {"ok": false, "error": "head too long"})
			return
		config = BridgeConfig.new(config_path)
		if not _usable(client, config):
			return
		var verdict: Dictionary = RequestGuard.check_head(client.received.slice(0, end), _port, config.token,
				_started_msec)
		if verdict.status != 0:
			_answer(client, verdict.status, {"ok": false, "error": verdict.error})
			return
		if _seen(verdict.nonce):
			_answer(client, 401, {"ok": false, "error": "sent before"})
			return
		client.token = config.token
		client.nonce = verdict.nonce
		client.body_hash = verdict.body_hash
		client.body_from = end + 4
		client.body_length = verdict.length
	if client.received.size() < client.body_from + client.body_length:
		return
	if config == null:
		config = BridgeConfig.new(config_path)
		if not _usable(client, config):
			return
	var body: PackedByteArray = client.received.slice(client.body_from, client.body_from + client.body_length)
	if RequestGuard.hash_of(body) != client.body_hash:
		_answer(client, 401, {"ok": false, "error": "not the signed body"})
		return
	var asked: Dictionary = _table.check(body, config.project_root)
	if asked.has("error"):
		_answer(client, 400, {"ok": false, "error": asked.error})
		return
	var result: Dictionary = commands.run(asked.command, asked.params)
	_answer(client, 400 if result.has("error") else 200, {"ok": not result.has("error")}.merged(result))


func _seen(nonce: String) -> bool:
	var now: int = Time.get_ticks_msec()
	for old: String in _nonces.keys():
		# Twice the age: a signature may also lie that much in the future.
		if now - _nonces[old] > 2 * RequestGuard.MAX_AGE_MSEC:
			_nonces.erase(old)
	if _nonces.has(nonce):
		return true
	_nonces[nonce] = now
	return false


func _usable(client: Client, config: BridgeConfig) -> bool:
	if config.error.is_empty() and config.port == _port:
		return true
	_answer(client, 503, {"ok": false, "error": "the connector is not set up: restart Pixelorama after setup.mjs"})
	return false


static func _head_end(bytes: PackedByteArray) -> int:
	var at: int = bytes.find(13)
	while at >= 0 and at + 3 < bytes.size():
		if bytes[at + 1] == 10 and bytes[at + 2] == 13 and bytes[at + 3] == 10:
			return at
		at = bytes.find(13, at + 1)
	return -1


## No Access-Control header, ever: a web page can neither send a request here nor read an answer.
func _answer(client: Client, status: int, data: Dictionary) -> void:
	var body: PackedByteArray = JSON.stringify(data).to_utf8_buffer()
	var head: String = "HTTP/1.1 %d %s\r\n" % [status, REASONS.get(status, "Error")]
	head += "Content-Type: application/json\r\nX-Content-Type-Options: nosniff\r\nCache-Control: no-store\r\n"
	if not client.token.is_empty():
		head += "X-Signature: %s\r\n" % RequestGuard.sign_answer(client.token, client.nonce, body)
	head += "Content-Length: %d\r\nConnection: close\r\n\r\n" % body.size()
	client.answer = head.to_utf8_buffer() + body
	client.last_msec = Time.get_ticks_msec()
