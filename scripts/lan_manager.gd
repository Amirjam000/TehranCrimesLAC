extends Node

# ==============================================================================
# Native Godot 4 Port 7000 LAN Multiplayer Server, HTTP API & Wi-Fi /24 Scanner
# ==============================================================================

signal host_started(info: Dictionary)
signal connected_to_host(info: Dictionary)
signal disconnected_from_lan(reason: String)
signal message_received(msg: Dictionary)
signal scan_progress(percent: int, subnet: String)
signal server_found(srv: Dictionary)
signal scan_finished(servers: Array)

const GAME_PORT := 7000
const MAX_PLAYERS := 16
const UDP_MAGIC := "TCO_DISCOVER_7000"

var mode := "offline" # offline | host | client
var room_name := "سرور تهران"
var room_mode := "freeroam"
var room_spawn := "azadi"
var my_id := "local"
var host_ip := ""

var _tcp_server: TCPServer
var _udp_server: UDPServer
var _host_peers: Array[Dictionary] = [] # {peer: StreamPeerTCP, id: String, buf: String, name: String, joined: bool, t: float}
var _next_cid := 1

var _client_peer: StreamPeerTCP
var _client_buf := ""
var _client_joined := false

# Non-blocking parallel Wi-Fi /24 subnet scanner state
var _scanning := false
var _scan_ips: Array[String] = []
var _scan_cursor := 0
var _scan_active: Array[Dictionary] = [] # {ip, peer, start_ms, sent_ping, buf}
var _scan_found: Dictionary = {}
var _scan_subnet := "192.168.1.0/24"
var _scan_udp: PacketPeerUDP
var _scan_udp_end_ms := 0

func get_local_ip() -> String:
	var fallback := "127.0.0.1"
	for addr in IP.get_local_addresses():
		if addr.find(":") != -1 or addr == "127.0.0.1":
			continue
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
		fallback = addr
	return fallback

func get_subnet_base(ip: String) -> String:
	var parts := ip.split(".")
	if parts.size() == 4:
		return "%s.%s.%s" % [parts[0], parts[1], parts[2]]
	return "192.168.1"

func get_network_info() -> Dictionary:
	var ip := get_local_ip()
	var base := get_subnet_base(ip)
	return {
		"ip": ip,
		"subnet": base + ".0/24",
		"port": GAME_PORT,
		"mode": mode,
		"players": get_player_count(),
		"api_url": "http://%s:%d/api/info" % [ip, GAME_PORT]
	}

func get_player_count() -> int:
	if mode == "host":
		var cnt := 1
		for p in _host_peers:
			if p["joined"]:
				cnt += 1
		return cnt
	return 1

func _build_info_dict() -> Dictionary:
	var ip := get_local_ip()
	var plist := [{"id": "host", "name": str(GameData.save_data["player_name"])}]
	for p in _host_peers:
		if p["joined"]:
			plist.append({"id": p["id"], "name": p["name"]})
	return {
		"type": "PONG",
		"game": "TehranCrimesLAC",
		"version": "1.0.0",
		"room": room_name,
		"mode": room_mode,
		"spawn": room_spawn,
		"ip": ip,
		"port": GAME_PORT,
		"players": plist.size(),
		"maxPlayers": MAX_PLAYERS,
		"playerList": plist
	}

func start_host(r_name: String, r_mode: String, r_spawn: String) -> Dictionary:
	stop_all()
	room_name = r_name.strip_edges() if r_name.strip_edges() != "" else "اتاق تهران آنلاین"
	room_mode = r_mode
	room_spawn = r_spawn
	my_id = "host"

	_tcp_server = TCPServer.new()
	var err := _tcp_server.listen(GAME_PORT, "0.0.0.0")
	if err != OK:
		_tcp_server = null
		return {"ok": false, "error": "پورت 7000 در حال استفاده است (کد %d)" % err}

	_udp_server = UDPServer.new()
	_udp_server.listen(GAME_PORT, "0.0.0.0")

	mode = "host"
	host_ip = get_local_ip()
	var info := _build_info_dict()
	info["ok"] = true
	host_started.emit(info)
	return info

func connect_to_host(ip: String, port := GAME_PORT) -> void:
	stop_all()
	host_ip = ip.strip_edges()
	_client_peer = StreamPeerTCP.new()
	var err := _client_peer.connect_to_host(host_ip, port)
	if err != OK:
		_client_peer = null
		disconnected_from_lan.emit("خطا در اتصال به %s:%d" % [host_ip, port])
		return
	mode = "client"
	_client_buf = ""
	_client_joined = false

func stop_all() -> void:
	if _tcp_server:
		_tcp_server.stop()
		_tcp_server = null
	if _udp_server:
		_udp_server.stop()
		_udp_server = null
	for p in _host_peers:
		(p["peer"] as StreamPeerTCP).disconnect_from_host()
	_host_peers.clear()
	if _client_peer:
		_client_peer.disconnect_from_host()
		_client_peer = null
	_client_joined = false
	if mode != "offline":
		mode = "offline"
		disconnected_from_lan.emit("قطع اتصال")

func send_packet(obj: Dictionary) -> void:
	if mode == "offline":
		return
	var line := JSON.stringify(obj) + "\n"
	var bytes := line.to_utf8_buffer()
	if mode == "host":
		var out := obj.duplicate()
		out["from"] = "host"
		var b2 := (JSON.stringify(out) + "\n").to_utf8_buffer()
		for p in _host_peers:
			if p["joined"]:
				(p["peer"] as StreamPeerTCP).put_data(b2)
	elif mode == "client" and _client_peer and _client_joined:
		_client_peer.put_data(bytes)

func send_action(act: String, payload: Dictionary) -> void:
	if mode == "offline":
		return
	var d := payload.duplicate()
	d["type"] = "ACTION"
	d["action"] = act
	send_packet(d)

# ==============================================================================
# PARALLEL WI-FI /24 SUBNET SCANNER ON PORT 7000 (UDP + NON-BLOCKING TCP)
# ==============================================================================

func start_wifi_scan() -> void:
	var local_ip := get_local_ip()
	var base := get_subnet_base(local_ip)
	_scan_subnet = base + ".0/24"
	_scan_found.clear()
	_scan_active.clear()
	_scan_ips.clear()
	_scan_cursor = 0
	_scanning = true

	# Prioritize gateway .1 first (mobile hotspot host!), then 2..254
	_scan_ips.append(base + ".1")
	for i in range(2, 255):
		var cand := "%s.%d" % [base, i]
		if cand != local_ip or mode == "host":
			_scan_ips.append(cand)

	# Send fast UDP broadcast probe on Port 7000
	if _scan_udp:
		_scan_udp.close()
	_scan_udp = PacketPeerUDP.new()
	_scan_udp.set_broadcast_enabled(true)
	_scan_udp.set_dest_address("255.255.255.255", GAME_PORT)
	_scan_udp.put_packet(UDP_MAGIC.to_utf8_buffer())
	_scan_udp.set_dest_address(base + ".255", GAME_PORT)
	_scan_udp.put_packet(UDP_MAGIC.to_utf8_buffer())
	_scan_udp_end_ms = Time.get_ticks_msec() + 1200

	scan_progress.emit(2, _scan_subnet)

func _process(_dt: float) -> void:
	if mode == "host":
		_tick_host()
	elif mode == "client":
		_tick_client()
	if _scanning:
		_tick_wifi_scan()

func _tick_host() -> void:
	# 1) UDP Discovery Responder
	if _udp_server:
		_udp_server.poll()
		while _udp_server.is_connection_available():
			var up := _udp_server.take_connection()
			var pkt := up.get_packet().get_string_from_utf8().strip_edges()
			if pkt.begins_with(UDP_MAGIC):
				up.put_packet(JSON.stringify(_build_info_dict()).to_utf8_buffer())

	# 2) Accept Incoming TCP Connections (Multiplayer OR HTTP API /api/info!)
	if _tcp_server:
		while _tcp_server.is_connection_available():
			var peer := _tcp_server.take_connection()
			peer.set_no_delay(true)
			_host_peers.append({
				"peer": peer, "id": "", "name": "Player",
				"buf": "", "joined": false, "t": Time.get_ticks_msec()
			})

	# 3) Poll all client streams
	for i in range(_host_peers.size() - 1, -1, -1):
		var p: Dictionary = _host_peers[i]
		var sock: StreamPeerTCP = p["peer"]
		sock.poll()
		var st := sock.get_status()
		if st == StreamPeerTCP.STATUS_NONE or st == StreamPeerTCP.STATUS_ERROR:
			_drop_host_peer(i)
			continue
		var avail := sock.get_available_bytes()
		if avail > 0:
			var res := sock.get_data(avail)
			if res[0] == OK:
				p["buf"] += (res[1] as PackedByteArray).get_string_from_utf8()
				if _handle_host_buffer(i):
					continue

func _handle_host_buffer(idx: int) -> bool:
	var p: Dictionary = _host_peers[idx]
	var sock: StreamPeerTCP = p["peer"]
	var buf: String = p["buf"]

	# Respond to HTTP REST API requests on Port 7000!
	if not p["joined"] and (buf.begins_with("GET ") or buf.begins_with("OPTIONS ")):
		var body := JSON.stringify(_build_info_dict())
		var b_bytes := body.to_utf8_buffer()
		var hdr := "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nAccess-Control-Allow-Origin: *\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % b_bytes.size()
		sock.put_data(hdr.to_utf8_buffer())
		sock.put_data(b_bytes)
		sock.disconnect_from_host()
		_host_peers.remove_at(idx)
		return true

	while buf.find("\n") != -1:
		var nl := buf.find("\n")
		var line := buf.substr(0, nl).strip_edges()
		buf = buf.substr(nl + 1)
		p["buf"] = buf
		if line == "":
			continue
		var parsed = JSON.parse_string(line)
		if typeof(parsed) != TYPE_DICTIONARY:
			continue
		var t: String = str(parsed.get("type", ""))
		if t == "PING":
			sock.put_data((JSON.stringify(_build_info_dict()) + "\n").to_utf8_buffer())
			sock.disconnect_from_host()
			_host_peers.remove_at(idx)
			return true
		elif t == "JOIN" and not p["joined"]:
			var cid := "p_%d" % _next_cid
			_next_cid += 1
			p["id"] = cid
			p["name"] = str(parsed.get("name", "بازیکن"))
			p["joined"] = true
			var welcome := {"type": "WELCOME", "id": cid, "room": room_name, "mode": room_mode, "spawn": room_spawn, "players": get_player_count()}
			sock.put_data((JSON.stringify(welcome) + "\n").to_utf8_buffer())
			var join_ev := {"type": "PLAYER_JOIN", "id": cid, "name": p["name"], "players": get_player_count()}
			_broadcast_from_host(join_ev, cid)
			message_received.emit(join_ev)
		elif p["joined"]:
			parsed["from"] = p["id"]
			_broadcast_from_host(parsed, p["id"])
			message_received.emit(parsed)
	return false

func _broadcast_from_host(obj: Dictionary, exclude_id: String) -> void:
	var bytes := (JSON.stringify(obj) + "\n").to_utf8_buffer()
	for p in _host_peers:
		if p["joined"] and p["id"] != exclude_id:
			(p["peer"] as StreamPeerTCP).put_data(bytes)

func _drop_host_peer(idx: int) -> void:
	var p: Dictionary = _host_peers[idx]
	var was_joined: bool = p["joined"]
	var cid: String = p["id"]
	(p["peer"] as StreamPeerTCP).disconnect_from_host()
	_host_peers.remove_at(idx)
	if was_joined:
		var ev := {"type": "PLAYER_LEAVE", "id": cid, "players": get_player_count()}
		_broadcast_from_host(ev, cid)
		message_received.emit(ev)

func _tick_client() -> void:
	if _client_peer == null:
		return
	_client_peer.poll()
	var st := _client_peer.get_status()
	if st == StreamPeerTCP.STATUS_CONNECTED:
		if not _client_joined:
			_client_joined = true
			_client_peer.set_no_delay(true)
			var j := {"type": "JOIN", "name": str(GameData.save_data["player_name"]), "character": str(GameData.save_data["character_id"])}
			_client_peer.put_data((JSON.stringify(j) + "\n").to_utf8_buffer())
			connected_to_host.emit({"ip": host_ip, "port": GAME_PORT})
		var avail := _client_peer.get_available_bytes()
		if avail > 0:
			var res := _client_peer.get_data(avail)
			if res[0] == OK:
				_client_buf += (res[1] as PackedByteArray).get_string_from_utf8()
				while _client_buf.find("\n") != -1:
					var nl := _client_buf.find("\n")
					var line := _client_buf.substr(0, nl).strip_edges()
					_client_buf = _client_buf.substr(nl + 1)
					if line == "":
						continue
					var parsed = JSON.parse_string(line)
					if typeof(parsed) == TYPE_DICTIONARY:
						if parsed.get("type", "") == "WELCOME":
							my_id = str(parsed.get("id", "client"))
						message_received.emit(parsed)
	elif st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
		stop_all()

func _tick_wifi_scan() -> void:
	var now_ms := Time.get_ticks_msec()

	# Check fast UDP replies
	if _scan_udp and now_ms < _scan_udp_end_ms:
		while _scan_udp.get_available_packet_count() > 0:
			var pkt := _scan_udp.get_packet().get_string_from_utf8().strip_edges()
			var sip := _scan_udp.get_packet_ip()
			var parsed = JSON.parse_string(pkt)
			if typeof(parsed) == TYPE_DICTIONARY and not _scan_found.has(sip):
				parsed["ip"] = sip
				parsed["port"] = GAME_PORT
				parsed["pingMs"] = 5
				_scan_found[sip] = parsed
				server_found.emit(parsed)

	# Keep up to 44 parallel non-blocking TCP probes in flight on Port 7000!
	while _scan_active.size() < 44 and _scan_cursor < _scan_ips.size():
		var ip := _scan_ips[_scan_cursor]
		_scan_cursor += 1
		if _scan_found.has(ip):
			continue
		var peer := StreamPeerTCP.new()
		if peer.connect_to_host(ip, GAME_PORT) == OK:
			_scan_active.append({"ip": ip, "peer": peer, "t0": now_ms, "sent": false, "buf": ""})

	for i in range(_scan_active.size() - 1, -1, -1):
		var slot: Dictionary = _scan_active[i]
		var sock: StreamPeerTCP = slot["peer"]
		sock.poll()
		var st := sock.get_status()
		var elapsed: int = now_ms - int(slot["t0"])
		if st == StreamPeerTCP.STATUS_CONNECTED:
			if not slot["sent"]:
				slot["sent"] = true
				sock.put_data("{\"type\":\"PING\"}\n".to_utf8_buffer())
			var avail := sock.get_available_bytes()
			if avail > 0:
				var res := sock.get_data(avail)
				if res[0] == OK:
					slot["buf"] += (res[1] as PackedByteArray).get_string_from_utf8()
					if slot["buf"].find("\n") != -1:
						var parsed = JSON.parse_string(slot["buf"].split("\n")[0].strip_edges())
						if typeof(parsed) == TYPE_DICTIONARY:
							parsed["ip"] = slot["ip"]
							parsed["port"] = GAME_PORT
							parsed["pingMs"] = maxi(1, elapsed)
							if not _scan_found.has(slot["ip"]):
								_scan_found[slot["ip"]] = parsed
								server_found.emit(parsed)
						sock.disconnect_from_host()
						_scan_active.remove_at(i)
						continue
			if elapsed > 650:
				sock.disconnect_from_host()
				_scan_active.remove_at(i)
		elif st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE or elapsed > 360:
			sock.disconnect_from_host()
			_scan_active.remove_at(i)

	var pct := int((float(_scan_cursor - _scan_active.size()) / maxf(1.0, float(_scan_ips.size()))) * 100.0)
	scan_progress.emit(clampi(pct, 2, 100), _scan_subnet)

	if _scan_cursor >= _scan_ips.size() and _scan_active.is_empty():
		_scanning = false
		if _scan_udp:
			_scan_udp.close()
			_scan_udp = null
		scan_progress.emit(100, _scan_subnet)
		scan_finished.emit(_scan_found.values())
