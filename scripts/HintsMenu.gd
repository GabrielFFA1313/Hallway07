extends Control
## Lists every anomaly. Undiscovered ones stay locked. Discovered ones show a picture of the
## normal hallway next to the changed hallway, plus the hint text.
## Optional: put your own picture in res://assets/art/hints/<anomaly id>.png (for example
## tilt.png) and it replaces the generated "CHANGED" picture for that anomaly.

const HallBuilder := preload("res://scripts/HallBuilder.gd")
const THUMB := Vector2(300, 170)
const OVERRIDE_DIR := "res://assets/art/hints/"


func _ready() -> void:
	var box := GameState.build_menu(self)
	var found := GameState.discovered.size()
	box.add_child(GameState.make_label("Hints  (%d / %d discovered)" % [found, GameState.ANOMALIES.size()], 48))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1120, 460)
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 16)
	scroll.add_child(list)

	for id in GameState.ANOMALIES:
		list.add_child(_make_row(id))

	box.add_child(scroll)
	box.add_child(GameState.make_button("Back", _on_back))


func _make_row(id: String) -> Control:
	var info: Dictionary = GameState.ANOMALIES[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if GameState.discovered.has(id):
		row.add_child(_thumb_box(HallBuilder.build_preview(id, false, THUMB), "NORMAL"))
		row.add_child(_thumb_box(_changed_picture(id), "CHANGED"))
		var text := GameState.make_label("%s\n%s" % [info["name"], info["hint"]], 28)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.custom_minimum_size.x = 440
		row.add_child(text)
	else:
		var locked := ColorRect.new()
		locked.color = Color(0.12, 0.12, 0.15)
		locked.custom_minimum_size = THUMB
		locked.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := Label.new()
		mark.text = "?"
		mark.add_theme_font_size_override("font_size", 72)
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		locked.add_child(mark)
		row.add_child(locked)
		var text := GameState.make_label("[LOCKED]  ???", 30)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		text.custom_minimum_size.x = 440
		row.add_child(text)
	return row


func _thumb_box(picture: Control, caption: String) -> Control:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(picture)
	var l := Label.new()
	l.text = caption
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	col.add_child(l)
	return col


# Your own picture if it exists, otherwise a live picture of the changed hallway.
func _changed_picture(id: String) -> Control:
	var path := OVERRIDE_DIR + id + ".png"
	if ResourceLoader.exists(path):
		var pic := TextureRect.new()
		pic.texture = load(path)
		pic.custom_minimum_size = THUMB
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return pic
	return HallBuilder.build_preview(id, true, THUMB)


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
