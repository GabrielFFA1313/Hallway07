extends Control
## Main menu. The whole screen is built in code, so MainMenu.tscn only needs this script on a Control.


func _ready() -> void:
	var box := GameState.build_menu(self)
	box.add_child(GameState.make_label("SPOT THE SHIFT", 72))
	box.add_child(GameState.make_label("Best hall cleared: %d / %d" % [GameState.best_hall, GameState.TOTAL_HALLS], 28))
	box.add_child(GameState.make_button("Play Offline", _on_offline))
	var online := GameState.make_button("Play Online (Phase 5)")
	online.disabled = true
	box.add_child(online)
	box.add_child(GameState.make_button("Hints", _on_hints))
	box.add_child(GameState.make_button("Reset saved data", _on_reset))


func _on_offline() -> void:
	GameState.mode = "offline"
	GameState.start_run()
	get_tree().change_scene_to_file("res://scenes/halls/Hall.tscn")


func _on_hints() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/HintsMenu.tscn")


func _on_reset() -> void:   # testing helper; hide or remove before the final build
	GameState.reset_progress()
	get_tree().reload_current_scene()
