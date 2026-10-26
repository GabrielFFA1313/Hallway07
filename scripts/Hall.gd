extends Node2D
## One hall. Hall 0 is the normal study hallway. Halls 1-7 hide one anomaly or none.
## The hall is built in code (see HallBuilder.gd), so Hall.tscn only needs this script on a Node2D.

const HallBuilder := preload("res://scripts/HallBuilder.gd")

const RESULT_SCENE := "res://scenes/ui/Result.tscn"
const MENU_SCENE := "res://scenes/ui/MainMenu.tscn"

const HALL_WIDTH := HallBuilder.HALL_WIDTH
const FLOOR_Y := HallBuilder.FLOOR_Y
const WALK_SPEED := 320.0
const SPRINT_MULTIPLIER := 1.8
const START_X := 200.0
const LEFT_DOOR_X := 60.0
const RIGHT_DOOR_X := 2740.0
const BUTTON_SIZE := Vector2(170, 150)
const BOOK_X := HALL_WIDTH * 0.5   # where the hint book stands (middle of every hall)
const BOOK_RANGE := 170.0          # how close the player must be to read it


var hall_number: int = 0
var anomaly_id: String = ""
var player: Node2D
var armed_left := false   # becomes true once the player walked past the middle
var finished := false
var bubble: Control   # the text bubble above the book
var left_door_label: Label   # says SEALED until the player has read the book


func _ready() -> void:
	hall_number = GameState.current_hall
	anomaly_id = GameState.pick_anomaly(hall_number)
	if OS.is_debug_build():
		print("Hall %d  anomaly: '%s'" % [hall_number, anomaly_id])   # handy while testing
	_build_background()
	_build_objects()
	_build_player()
	_build_hud()


func _process(delta: float) -> void:
	if finished:
		return
	var dir := Input.get_axis("move_left", "move_right")
	var speed := WALK_SPEED
	if Input.is_action_pressed("sprint"):
		speed *= SPRINT_MULTIPLIER
	player.position.x = clampf(player.position.x + dir * speed * delta, LEFT_DOOR_X, RIGHT_DOOR_X)

	var near_book := absf(player.position.x - BOOK_X) < BOOK_RANGE
	bubble.visible = near_book
	if near_book and not armed_left:
		armed_left = true   # reading the book unseals the left door
		if hall_number > 0:
			left_door_label.text = "BACK"

	if player.position.x >= RIGHT_DOOR_X - 20.0:
		_decide(false)      # player says: no anomaly
	elif armed_left and hall_number > 0 and player.position.x <= LEFT_DOOR_X + 20.0:
		_decide(true)       # player says: anomaly


func _decide(said_anomaly: bool) -> void:
	finished = true
	var has_anomaly := anomaly_id != ""
	if said_anomaly == has_anomaly:
		var won := GameState.on_correct(hall_number, anomaly_id)
		if won:
			get_tree().change_scene_to_file(RESULT_SCENE)
		else:
			get_tree().reload_current_scene()   # next hall
	else:
		GameState.on_fail(hall_number, anomaly_id)   # back to hall 0, no stop screen
		get_tree().reload_current_scene()


# ---------- building the hall ----------

func _build_background() -> void:
	HallBuilder.add_background(self)
	left_door_label = _add_door(LEFT_DOOR_X, "SEALED")
	_add_door(RIGHT_DOOR_X, "NEXT")
	var sign_label := Label.new()
	sign_label.text = "HALL %d" % hall_number
	sign_label.position = Vector2(140, 60)
	sign_label.add_theme_font_size_override("font_size", 48)
	add_child(sign_label)
	_build_book()


# A table with a book, in every hall (part of the normal hallway, never an anomaly).
# Walk close to it and a text bubble shows the hint about your last wrong decision.
func _build_book() -> void:
	var table := ColorRect.new()
	table.color = Color(0.3, 0.2, 0.12)
	table.position = Vector2(BOOK_X - 70.0, FLOOR_Y - 90.0)
	table.size = Vector2(140, 90)
	add_child(table)
	var book := ColorRect.new()
	book.color = Color(0.55, 0.08, 0.08)
	book.position = Vector2(BOOK_X - 30.0, FLOOR_Y - 118.0)
	book.size = Vector2(60, 28)
	add_child(book)
	var mark := Label.new()
	mark.text = "?"
	mark.position = Vector2(BOOK_X - 8.0, FLOOR_Y - 170.0)
	mark.add_theme_font_size_override("font_size", 40)
	add_child(mark)

	var text := GameState.pending_hint
	if text == "":
		text = "The pages are blank... for now."
	var panel := PanelContainer.new()
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 440
	label.add_theme_font_size_override("font_size", 28)
	panel.add_child(label)
	panel.position = Vector2(BOOK_X - 230.0, 250.0)
	panel.z_index = 20   # draw above the hallway objects
	panel.visible = false
	add_child(panel)
	bubble = panel


func _add_door(x: float, text: String) -> Label:
	var door := ColorRect.new()
	door.color = Color(0.2, 0.12, 0.08)
	door.position = Vector2(x - 40.0, FLOOR_Y - 300.0)
	door.size = Vector2(80, 300)
	add_child(door)
	var lbl := Label.new()
	lbl.text = text
	lbl.position = Vector2(x - 40.0, FLOOR_Y - 340.0)
	add_child(lbl)
	return lbl


func _build_objects() -> void:
	var target := -1
	if anomaly_id != "":
		target = GameState.rng.randi() % HallBuilder.LAYOUT.size()
	HallBuilder.add_objects(self, anomaly_id, target, _random_sign())


func _random_sign() -> float:
	return 1.0 if GameState.rng.randf() < 0.5 else -1.0


func _build_player() -> void:
	player = Node2D.new()
	player.position = Vector2(START_X, FLOOR_Y - 110.0)
	var body := ColorRect.new()
	body.color = Color(0.75, 0.75, 0.8)
	body.size = Vector2(44, 110)
	body.position = Vector2(-22, 0)
	player.add_child(body)
	var cam := Camera2D.new()
	cam.position = Vector2(0, -90)
	cam.limit_left = 0
	cam.limit_right = int(HALL_WIDTH)
	cam.limit_top = 0
	cam.limit_bottom = 720
	player.add_child(cam)
	add_child(player)
	cam.make_current()


# ---------- HUD and touch buttons ----------

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)

	var goal_text := "Study the hallway, then walk right."
	if hall_number > 0:
		goal_text = "Hall %d of %d: Something changed? Go LEFT. All normal? Go RIGHT." % [hall_number, GameState.TOTAL_HALLS]
	var goal := Label.new()
	goal.text = goal_text
	goal.position = Vector2(30, 20)
	goal.add_theme_font_size_override("font_size", 30)
	hud.add_child(goal)

	var menu := Button.new()
	menu.text = "Menu"
	menu.position = Vector2(1100, 20)
	menu.custom_minimum_size = Vector2(150, 70)
	menu.add_theme_font_size_override("font_size", 32)
	menu.pressed.connect(_on_menu_pressed)
	hud.add_child(menu)

	_add_touch_button(hud, "move_left", "<", Vector2(40, 540))
	_add_touch_button(hud, "move_right", ">", Vector2(230, 540))
	_add_touch_button(hud, "sprint", "RUN", Vector2(1070, 540))

	if GameState.just_failed:   # short message after a wrong call; it never stops the game
		GameState.just_failed = false
		var toast := Label.new()
		toast.text = "Wrong call! Back to the start. The book may help."
		toast.position = Vector2(30, 70)
		toast.add_theme_font_size_override("font_size", 30)
		toast.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
		hud.add_child(toast)
		var tw := create_tween()
		tw.tween_interval(3.0)
		tw.tween_property(toast, "modulate:a", 0.0, 1.0)
		tw.tween_callback(toast.queue_free)


# TouchScreenButton supports several fingers at once (hold RIGHT and RUN together).
# pos is the top-left corner of the visible button. A TouchScreenButton's touch shape is
# centered on the node's position, so the node sits at the button's CENTER and the
# drawing is shifted back by half the size. That way the touch area matches what you see.
func _add_touch_button(parent: Node, action: String, label_text: String, pos: Vector2) -> void:
	var btn := TouchScreenButton.new()
	btn.position = pos + BUTTON_SIZE / 2.0
	btn.action = action
	var shape := RectangleShape2D.new()
	shape.size = BUTTON_SIZE
	btn.shape = shape
	btn.shape_centered = false
	btn.shape_visible = false
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.18)
	bg.size = BUTTON_SIZE
	bg.position = -BUTTON_SIZE / 2.0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(bg)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size = BUTTON_SIZE
	lbl.position = -BUTTON_SIZE / 2.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 56)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(lbl)
	parent.add_child(btn)


func _on_menu_pressed() -> void:
	finished = true
	get_tree().change_scene_to_file(MENU_SCENE)
