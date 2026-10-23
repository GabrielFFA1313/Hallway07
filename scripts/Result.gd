extends Control
## Shown only when the player clears all 7 halls. (A wrong decision has no screen:
## the player goes back to hall 0 and the book in the hall shows the hint.)


func _ready() -> void:
	var box := GameState.build_menu(self)
	box.add_child(GameState.make_label("YOU ESCAPED", 72))
	box.add_child(GameState.make_label("You passed all %d halls." % GameState.TOTAL_HALLS, 36))
	box.add_child(GameState.make_button("Play again", _on_retry))
	box.add_child(GameState.make_button("Menu", _on_menu))


func _on_retry() -> void:
	GameState.start_run()
	get_tree().change_scene_to_file("res://scenes/halls/Hall.tscn")


func _on_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
