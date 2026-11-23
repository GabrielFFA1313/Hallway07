extends Control
## Main menu. The whole screen is built in code, so MainMenu.tscn only needs this script on a Control.


func _ready() -> void:
	GameState.mode = "offline"
	var box := GameState.build_menu(self)
	box.add_theme_constant_override("separation", 14)   # 5 buttons need a bit less spacing to fit
	box.add_child(GameState.make_label("Hallway 07", 72))
	box.add_child(GameState.make_label("Best hall cleared: %d / %d" % [GameState.best_hall, GameState.TOTAL_HALLS], 28))
	if Net.pending_error != "":   # an online error sent the player back here: say why, then clear it
		var err := GameState.make_label(Net.pending_error, 30)
		err.add_theme_color_override("font_color", Color(0.95, 0.4, 0.4))
		box.add_child(err)
		Net.pending_error = ""
	box.add_child(GameState.make_button("Play Offline", _on_offline))
	box.add_child(GameState.make_button("Play Online", _on_online))
	box.add_child(GameState.make_button("How to Play", _on_tutorial))
	box.add_child(GameState.make_button("Hints", _on_hints))
	box.add_child(GameState.make_button("Reset saved data", _on_reset))
	_add_sound_toggle()


# Small "Sound: ON / OFF" button in the top-right corner (saved, applies to the whole game).
func _add_sound_toggle() -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(230, 70)
	b.add_theme_font_size_override("font_size", 30)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -260
	b.offset_top = 24
	b.offset_right = -30
	b.text = _sound_text()
	b.pressed.connect(func():
		Sound.toggle()
		Sound.click()   # heard only when sound was just turned on
		b.text = _sound_text())
	add_child(b)


func _sound_text() -> String:
	return "Sound: ON" if GameState.sound_on else "Sound: OFF"


func _on_offline() -> void:
	GameState.mode = "offline"
	GameState.start_run()
	get_tree().change_scene_to_file("res://scenes/halls/Hall.tscn")


func _on_online() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/Lobby.tscn")


func _on_tutorial() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/Tutorial.tscn")


func _on_hints() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/HintsMenu.tscn")


func _on_reset() -> void:   # testing helper; hide or remove before the final build
	GameState.reset_progress()
	get_tree().reload_current_scene()
