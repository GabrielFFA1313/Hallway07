extends Control
## Shown at the end of an online race. The host decides the winner and tells both phones.

var title: Label
var message: Label


func _ready() -> void:
	var box := GameState.build_menu(self)
	title = GameState.make_label("", 72)
	message = GameState.make_label("", 36)
	box.add_child(title)
	box.add_child(message)
	box.add_child(GameState.make_button("Menu", _on_menu))

	Net.race_finished.connect(_show_result)
	Net.net_error.connect(_on_error)
	if Net.race_result.has("won"):
		_show_result(Net.race_result["won"])
	else:
		title.text = "FINISHED"
		message.text = "Waiting for the host to confirm the winner..."


func _show_result(i_won: bool) -> void:
	title.text = "YOU WIN!" if i_won else "YOU LOST"
	message.text = "You escaped first." if i_won else "The other player escaped first."


func _on_error(text: String) -> void:
	Net.pending_error = ""
	title.text = "CONNECTION LOST"
	message.text = text


func _on_menu() -> void:
	Net.leave()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
