extends Control
## Lobby for the online race. One phone hosts, the other joins with the host's IP address.
## Once both are connected, each player presses Ready. When both are ready a 3-2-1
## countdown runs and the race starts on both phones at the same time.

var status: Label
var ip_edit: LineEdit
var host_button: Button
var join_button: Button
var you_label: Label
var opp_label: Label
var ready_button: Button
var back_button: Button


func _ready() -> void:
	Net.leave()   # start clean (also sets GameState.mode back to offline)
	var box := GameState.build_menu(self)
	box.add_child(GameState.make_label("ONLINE RACE", 64))
	status = GameState.make_label("Host a game, or type the host's IP address and join.", 30)
	box.add_child(status)

	host_button = GameState.make_button("Host game", _on_host)
	box.add_child(host_button)

	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "Host IP address"
	ip_edit.text = Net.guess_host_ip()   # on a hotspot this is usually already right
	ip_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	ip_edit.custom_minimum_size = Vector2(420, 90)
	ip_edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ip_edit.add_theme_font_size_override("font_size", 40)
	ip_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	box.add_child(ip_edit)

	join_button = GameState.make_button("Join game", _on_join)
	box.add_child(join_button)

	# the "room" shown once both players are connected
	you_label = GameState.make_label("", 44)
	opp_label = GameState.make_label("", 44)
	ready_button = GameState.make_button("I'm ready!", _on_ready_pressed)
	for c in [you_label, opp_label, ready_button]:
		c.visible = false
		box.add_child(c)

	back_button = GameState.make_button("Back", _on_back)
	box.add_child(back_button)

	Net.match_ready.connect(_enter_room)       # host: the other player joined
	Net.connected_to_host.connect(_enter_room) # guest: the connection worked
	Net.ready_changed.connect(_refresh_room)
	Net.countdown_changed.connect(_on_countdown)
	Net.net_error.connect(_on_error)


# ---------- connecting ----------

func _set_connect_controls(shown: bool, enabled: bool = true) -> void:
	host_button.visible = shown
	ip_edit.visible = shown
	join_button.visible = shown
	host_button.disabled = not enabled
	join_button.disabled = not enabled
	ip_edit.editable = enabled


func _on_host() -> void:
	var ips := Net.local_ips()
	if ips.is_empty():
		status.text = "No network found. Turn on Wi-Fi, or this phone's hotspot, and try again."
		return
	if Net.host_game():
		_set_connect_controls(true, false)
		status.text = "Waiting for the other player...\nTell them this IP: " + " or ".join(PackedStringArray(ips))


func _on_join() -> void:
	var ip := ip_edit.text.strip_edges()
	if not ip.is_valid_ip_address():
		status.text = "That is not a valid IP address. It looks like 192.168.43.1"
		return
	if Net.local_ips().is_empty():
		status.text = "Not connected to Wi-Fi or a hotspot. Connect first, then try again."
		return
	if Net.join_game(ip):
		_set_connect_controls(true, false)
		status.text = "Connecting to %s ..." % ip


# ---------- the room: Ready and countdown ----------

func _enter_room() -> void:
	_set_connect_controls(false)
	status.text = "Connected! Press Ready when you are set. The race starts when both players are ready."
	for c in [you_label, opp_label, ready_button]:
		c.visible = true
	_refresh_room()


func _refresh_room() -> void:
	if you_label == null or not you_label.visible:
		return
	_style_ready(you_label, "You", Net.my_ready)
	_style_ready(opp_label, "Opponent", Net.opponent_ready)
	ready_button.text = "Cancel ready" if Net.my_ready else "I'm ready!"


func _style_ready(label: Label, who: String, is_ready: bool) -> void:
	label.text = "%s: %s" % [who, "READY" if is_ready else "not ready"]
	label.add_theme_color_override("font_color", Color(0.4, 0.9, 0.4) if is_ready else Color(0.75, 0.75, 0.75))


func _on_ready_pressed() -> void:
	Net.set_ready(not Net.my_ready)
	_refresh_room()


func _on_countdown(seconds: int) -> void:
	if seconds > 0:
		status.text = "Starting in %d..." % seconds
	else:
		status.text = "Countdown cancelled. The race starts when both players are ready."


# ---------- errors and leaving ----------

func _on_error(message: String) -> void:
	Net.pending_error = ""   # shown here, so the main menu does not repeat it
	status.text = message
	for c in [you_label, opp_label, ready_button]:
		c.visible = false
	_set_connect_controls(true, true)


func _on_back() -> void:
	Net.leave()   # the other player is told that you left
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
