extends Node
## Online race over Wi-Fi or a phone hotspot (Godot high-level multiplayer with ENet).
## One phone hosts, the other joins by IP. No server needed.
## Add this in Project Settings -> Globals -> Autoload with the name Net (after GameState).

signal match_ready                      # host only: the other player connected
signal connected_to_host                # guest only: the connection worked
signal opponent_progress(hall: int)     # the other player is now in this hall
signal race_finished(i_won: bool)       # the host announced the winner
signal net_error(message: String)       # something went wrong: show it and go back
signal ready_changed                    # either player pressed Ready or Cancel
signal countdown_changed(seconds: int)  # 3, 2, 1 while the race is starting; -1 = cancelled

const PORT := 7777
const MAX_CLIENTS := 1                  # 1 guest + the host = 2 players
const JOIN_TIMEOUT := 5.0               # seconds before "cannot reach host"

var state := "idle"                     # idle, hosting, joining, connected, racing, done
var opponent_hall: int = 0
var race_result: Dictionary = {}        # {} until the host announces the winner, then {"won": bool}
var pending_error: String = ""          # the main menu shows this after an error sent the player back
var _winner_id: int = 0
var my_ready := false                   # lobby: I pressed Ready
var opponent_ready := false             # lobby: the other player pressed Ready
var _counting := false                  # host: the countdown is running
var _count_token: int = 0               # host: lets a cancelled countdown stop itself
var _join_attempt: int = 0
var _session: int = 0                   # changes every time leave() runs; stops a second error from repeating


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


# ---------- hosting and joining ----------

func host_game() -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_CLIENTS) != OK:
		_fail("Cannot start hosting. Close other copies of the game and try again.")
		return false
	multiplayer.multiplayer_peer = peer
	state = "hosting"
	return true


func join_game(ip: String) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK:
		_fail("That address does not work.")
		return false
	multiplayer.multiplayer_peer = peer
	state = "joining"
	_join_attempt += 1
	var attempt := _join_attempt
	get_tree().create_timer(JOIN_TIMEOUT).timeout.connect(func(): _on_join_timeout(attempt))
	return true


func leave() -> void:
	state = "idle"          # set first, so the signals below are ignored
	_join_attempt += 1
	_session += 1
	var peer := multiplayer.multiplayer_peer
	if peer != null and not (peer is OfflineMultiplayerPeer):
		peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	opponent_hall = 0
	race_result = {}
	_winner_id = 0
	my_ready = false
	opponent_ready = false
	_counting = false
	_count_token += 1
	GameState.mode = "offline"


# Errors often arrive from inside the network's own signals. Closing the connection right there
# can crash the game, so the clean-up is always postponed to the end of the frame.
func _fail(message: String) -> void:
	_do_fail.call_deferred(message, _session)


func _do_fail(message: String, session: int) -> void:
	if session != _session:
		return   # the connection was already closed, so this error is old news
	leave()
	pending_error = message
	net_error.emit(message)


func _active() -> bool:
	return state in ["hosting", "joining", "connected", "racing"]


func _on_join_timeout(attempt: int) -> void:
	if attempt == _join_attempt and state == "joining":
		_fail("Cannot reach the host. Check that you are on the same Wi-Fi or hotspot.")


func _on_peer_connected(_id: int) -> void:
	if state == "hosting" and multiplayer.is_server():
		state = "connected"
		match_ready.emit()


func _on_connected_to_server() -> void:
	if state == "joining":
		state = "connected"
		connected_to_host.emit()


func _on_connection_failed() -> void:
	if state == "joining":
		_fail("Cannot reach the host. Check that you are on the same Wi-Fi or hotspot.")


func _on_server_disconnected() -> void:
	if _active():
		_fail("The host left the game.")


func _on_peer_disconnected(_id: int) -> void:
	if _active():
		_fail("The other player left.")


# ---------- finding addresses ----------

# Private IPv4 addresses of this phone (Wi-Fi or hotspot). Empty = no network.
func local_ips() -> Array:
	var found: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and _is_private(a):
			found.append(a)
	found.sort_custom(func(x, y): return x.begins_with("192.168.") and not y.begins_with("192.168."))
	return found


func _is_private(a: String) -> bool:
	if a.begins_with("192.168.") or a.begins_with("10."):
		return true
	if a.begins_with("172."):
		var second := int(a.split(".")[1])
		return second >= 16 and second <= 31
	return false


# On a phone hotspot the host is usually the first address of the network (x.x.x.1).
func guess_host_ip() -> String:
	var ips := local_ips()
	if ips.is_empty():
		return ""
	var parts: PackedStringArray = str(ips[0]).split(".")
	parts[3] = "1"
	return ".".join(parts)


# ---------- the race (the host is in charge) ----------

# ---------- ready check and countdown (the host is in charge) ----------

# Press Ready (true) or Cancel (false) in the lobby. Both players must be ready to start.
func set_ready(value: bool) -> void:
	if state != "connected":
		return
	my_ready = value
	_receive_ready.rpc(value)
	ready_changed.emit()
	_check_all_ready()


@rpc("any_peer", "reliable")
func _receive_ready(value: bool) -> void:
	opponent_ready = value
	ready_changed.emit()
	_check_all_ready()


# Host only: start the countdown when both are ready, cancel it if someone backs out.
func _check_all_ready() -> void:
	if not multiplayer.is_server() or state != "connected":
		return
	var both := my_ready and opponent_ready
	if both and not _counting:
		_run_countdown()
	elif not both and _counting:
		_counting = false
		_count_token += 1
		countdown_tick.rpc(-1)


func _run_countdown() -> void:
	_counting = true
	_count_token += 1
	var token := _count_token
	for n in [3, 2, 1]:
		countdown_tick.rpc(n)
		await get_tree().create_timer(1.0).timeout
		if token != _count_token or state != "connected":
			return   # cancelled or disconnected
	_counting = false
	start_race.rpc()   # both phones start together


@rpc("authority", "call_local", "reliable")
func countdown_tick(seconds: int) -> void:
	countdown_changed.emit(seconds)


@rpc("authority", "call_local", "reliable")
func start_race() -> void:
	state = "racing"
	race_result = {}
	_winner_id = 0
	opponent_hall = 0
	my_ready = false
	opponent_ready = false
	_counting = false
	GameState.mode = "online"
	GameState.start_run()
	get_tree().change_scene_to_file("res://scenes/halls/Hall.tscn")


# Tell the other player which hall I am in. Only a small number is sent.
func send_progress(hall: int) -> void:
	if state == "racing":
		_receive_progress.rpc(hall)


@rpc("any_peer", "reliable")
func _receive_progress(hall: int) -> void:
	opponent_hall = hall
	opponent_progress.emit(hall)


# I cleared the last hall. The host decides who finished first.
func send_finished() -> void:
	if state != "racing":
		return
	if multiplayer.is_server():
		_register_finish(multiplayer.get_unique_id())
	else:
		_client_finished.rpc_id(1)


@rpc("any_peer", "reliable")
func _client_finished() -> void:
	if multiplayer.is_server():
		_register_finish(multiplayer.get_remote_sender_id())


func _register_finish(peer_id: int) -> void:
	if _winner_id != 0:
		return   # someone already won
	# Do not simply trust the other phone: it must have reported being in the last hall.
	if peer_id != multiplayer.get_unique_id() and opponent_hall < GameState.TOTAL_HALLS:
		return
	_winner_id = peer_id
	_announce_winner.rpc(peer_id)


@rpc("authority", "call_local", "reliable")
func _announce_winner(peer_id: int) -> void:
	state = "done"
	var i_won := peer_id == multiplayer.get_unique_id()
	race_result = {"won": i_won}
	race_finished.emit(i_won)
