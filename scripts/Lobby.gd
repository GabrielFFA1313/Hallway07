extends Control
## Lobby for the online race: one phone hosts, the other joins with the host's IP address.

var status: Label
var ip_edit: LineEdit
var host_button: Button
var join_button: Button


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
	box.add_child(GameState.make_button("Back", _on_back))

	Net.match_ready.connect(_on_match_ready)
	Net.connected_to_host.connect(_on_connected)
	Net.net_error.connect(_on_error)


func _set_buttons_enabled(enabled: bool) -> void:
	host_button.disabled = not enabled
	join_button.disabled = not enabled


func _on_host() -> void:
	var ips := Net.local_ips()
	if ips.is_empty():
		_set_status("No network found. Turn on Wi-Fi, or this phone's hotspot, and try again.")
		return
	if Net.host_game():
		_set_buttons_enabled(false)
		_set_status("Waiting for the other player...\nTell them this IP: " + " or ".join(PackedStringArray(ips)))


func _on_join() -> void:
	var ip := ip_edit.text.strip_edges()
	if not ip.is_valid_ip_address():
		_set_status("That is not a valid IP address. It looks like 192.168.43.1")
		return
	if Net.local_ips().is_empty():
		_set_status("Not connected to Wi-Fi or a hotspot. Connect first, then try again.")
		return
	if Net.join_game(ip):
		_set_buttons_enabled(false)
		_set_status("Connecting to %s ..." % ip)


func _on_connected() -> void:
	_set_status("Connected! Waiting for the host to start...")


func _on_match_ready() -> void:   # host side
	_set_status("The other player joined! Starting...")
	await get_tree().create_timer(1.0).timeout
	Net.begin_race()


func _on_error(message: String) -> void:
	Net.pending_error = ""   # shown here, so the main menu does not repeat it
	_set_status(message)
	_set_buttons_enabled(true)


func _on_back() -> void:
	Net.leave()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func _set_status(text: String) -> void:
	status.text = text
