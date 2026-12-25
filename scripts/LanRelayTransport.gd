extends Node
class_name LanRelayTransport

# ==============================================================================
# MAWA RIVALS — DIRECT LAN / WI-FI / MULTI-WINDOW WEBSOCKET RELAY TRANSPORT
# Pure Godot 4.5.2 TCPServer + WebSocketPeer (zero external dependencies).
# Allows instant real multiplayer on local Wi-Fi or 2 PC windows without cloud
# keys, using the exact same JSON event envelope as Supabase Realtime!
# ==============================================================================

signal connected_to_host
signal disconnected_from_host(reason: String)
signal peer_connected(peer_id: int)
signal peer_disconnected(peer_id: int)
signal event_received(event_name: String, payload: Dictionary, sender_peer_id: int)

const DEFAULT_PORT: int = 19420
const MAX_PORT_TRIES: int = 10

var is_server: bool = false
var is_client: bool = false
var bound_port: int = 0
var local_ip: String = "127.0.0.1"

var _tcp_server: TCPServer = null
var _server_peers: Dictionary = {} # peer_id -> {ws: WebSocketPeer, opened: bool}
var _next_peer_id: int = 1

var _client_ws: WebSocketPeer = null
var _client_opened: bool = false

func _exit_tree() -> void:
	stop()

func start_host(preferred_port: int = DEFAULT_PORT) -> Dictionary:
	stop()
	_tcp_server = TCPServer.new()
	var listen_err := ERR_CANT_CREATE
	var chosen_port := preferred_port
	for offset in range(MAX_PORT_TRIES):
		chosen_port = preferred_port + offset
		listen_err = _tcp_server.listen(chosen_port, "*")
		if listen_err == OK:
			break
	if listen_err != OK:
		_tcp_server = null
		return {"ok": false, "error": "Impossible d'ouvrir un port LAN (19420-19429 occupés)."}
	is_server = true
	bound_port = chosen_port
	local_ip = detect_lan_ipv4()
	return {"ok": true, "ip": local_ip, "port": bound_port}

func connect_client(host: String, port: int) -> Dictionary:
	stop()
	_client_ws = WebSocketPeer.new()
	_client_ws.inbound_buffer_size = 262144
	_client_ws.outbound_buffer_size = 262144
	var url := "ws://%s:%d" % [host.strip_edges(), port]
	var err := _client_ws.connect_to_url(url)
	if err != OK:
		_client_ws = null
		return {"ok": false, "error": "Connexion LAN impossible vers %s:%d (code %d)." % [host, port, err]}
	is_client = true
	_client_opened = false
	return {"ok": true, "url": url}

func stop() -> void:
	if _tcp_server != null:
		_tcp_server.stop()
		_tcp_server = null
	for pid in _server_peers:
		var ws: WebSocketPeer = _server_peers[pid]["ws"]
		ws.close(1000, "host_closed")
	_server_peers.clear()
	if _client_ws != null:
		_client_ws.close(1000, "client_closed")
		_client_ws = null
	is_server = false
	is_client = false
	_client_opened = false
	bound_port = 0

func is_active() -> bool:
	return is_server or (is_client and _client_opened)

func send_event(event_name: String, payload: Dictionary, target_peer_id: int = -1, exclude_peer_id: int = -1) -> void:
	var txt := JSON.stringify({"event": event_name, "payload": payload})
	if is_server:
		if target_peer_id >= 0:
			if _server_peers.has(target_peer_id) and bool(_server_peers[target_peer_id]["opened"]):
				(_server_peers[target_peer_id]["ws"] as WebSocketPeer).send_text(txt)
		else:
			for pid in _server_peers:
				if int(pid) == exclude_peer_id:
					continue
				if bool(_server_peers[pid]["opened"]):
					(_server_peers[pid]["ws"] as WebSocketPeer).send_text(txt)
	elif is_client and _client_opened and _client_ws != null:
		_client_ws.send_text(txt)

func _process(_delta: float) -> void:
	if is_server and _tcp_server != null:
		while _tcp_server.is_connection_available():
			var tcp := _tcp_server.take_connection()
			if tcp != null:
				var ws := WebSocketPeer.new()
				ws.inbound_buffer_size = 262144
				ws.outbound_buffer_size = 262144
				if ws.accept_stream(tcp) == OK:
					var pid := _next_peer_id
					_next_peer_id += 1
					_server_peers[pid] = {"ws": ws, "opened": false}
		var dead_peers: Array[int] = []
		for pid in _server_peers.keys():
			var entry: Dictionary = _server_peers[pid]
			var ws: WebSocketPeer = entry["ws"]
			ws.poll()
			var st := ws.get_ready_state()
			if st == WebSocketPeer.STATE_OPEN:
				if not bool(entry["opened"]):
					entry["opened"] = true
					peer_connected.emit(int(pid))
				while ws.get_available_packet_count() > 0:
					var raw := ws.get_packet().get_string_from_utf8()
					_handle_incoming_text(raw, int(pid))
			elif st == WebSocketPeer.STATE_CLOSED:
				dead_peers.append(int(pid))
		for pid in dead_peers:
			var was_open := bool(_server_peers[pid]["opened"])
			_server_peers.erase(pid)
			if was_open:
				peer_disconnected.emit(pid)

	elif is_client and _client_ws != null:
		_client_ws.poll()
		var st := _client_ws.get_ready_state()
		if st == WebSocketPeer.STATE_OPEN:
			if not _client_opened:
				_client_opened = true
				connected_to_host.emit()
			while _client_ws.get_available_packet_count() > 0:
				var raw := _client_ws.get_packet().get_string_from_utf8()
				_handle_incoming_text(raw, 0)
		elif st == WebSocketPeer.STATE_CLOSED:
			var reason := _client_ws.get_close_reason()
			var code := _client_ws.get_close_code()
			_client_ws = null
			is_client = false
			_client_opened = false
			disconnected_from_host.emit("Hôte déconnecté (%d %s)" % [code, reason])

func _handle_incoming_text(raw: String, sender_peer_id: int) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed
	var ev := str(d.get("event", ""))
	var pl: Variant = d.get("payload", {})
	var pdict: Dictionary = pl if pl is Dictionary else {}
	if ev.is_empty():
		return
	# When server receives a peer broadcast (chat/action/ready), relay to other peers too!
	if is_server and sender_peer_id > 0 and ev in ["chat", "match_action", "emote"]:
		send_event(ev, pdict, -1, sender_peer_id)
	event_received.emit(ev, pdict, sender_peer_id)

static func detect_lan_ipv4() -> String:
	var addrs := IP.get_local_addresses()
	var fallback := "127.0.0.1"
	for raw in addrs:
		var ip := str(raw)
		if ":" in ip:
			continue # Skip IPv6 for compact QR codes
		if ip.begins_with("127.") or ip.begins_with("169.254."):
			continue
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
		fallback = ip
	return fallback
