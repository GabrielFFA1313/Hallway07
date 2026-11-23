extends Node2D
## One hall. Hall 0 is the normal study hallway. Halls 1-7 hide one anomaly or none.
## The hall is built in code (see HallBuilder.gd), so Hall.tscn only needs this script on a Node2D.

const HallBuilder := preload("res://scripts/HallBuilder.gd")

const RESULT_SCENE := "res://scenes/ui/Result.tscn"
const MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const ONLINE_RESULT_SCENE := "res://scenes/ui/OnlineResult.tscn"

const HALL_WIDTH := HallBuilder.HALL_WIDTH
const FLOOR_Y := HallBuilder.FLOOR_Y
const WALK_SPEED := 320.0
const SPRINT_MULTIPLIER := 3.0
const START_X := 200.0
const LEFT_DOOR_X := 60.0
const RIGHT_DOOR_X := HALL_WIDTH - 40.0
const BUTTON_SIZE := Vector2(170, 150)
const BOOK_X := 700.0              # where the hint book stands (near the spawn, same in every hall)
const BOOK_RANGE := 170.0          # how close the player must be to see its text bubble


var hall_number: int = 0
var anomaly_id: String = ""
var player: Node2D
var player_body: Control   # the sprite inside player (walk-cycle animation)
var walk_time := 0.0       # grows while walking; one step = PI
var facing_right := true
var finished := false
var bubble: Control   # the text bubble above the book
var hud_goal: Label
var hud_menu: Button
var hud_toast: Label
var hud_buttons := {}   # action name -> TouchScreenButton
var online := false         # true during the online race
var hud_opp: Label          # "Opponent: Hall n" (online only)


func _ready() -> void:
	online = GameState.mode == "online"
	hall_number = GameState.current_hall
	anomaly_id = GameState.pick_anomaly(hall_number)
	if OS.is_debug_build():
		print("Hall %d  anomaly: '%s'" % [hall_number, anomaly_id])   # handy while testing
	_build_background()
	_build_objects()
	_build_player()
	_build_hud()
	if online:
		Net.opponent_progress.connect(_on_opponent_progress)
		Net.race_finished.connect(_on_race_finished)
		Net.net_error.connect(_on_net_error)
		Net.send_progress(hall_number)   # tell the other player which hall I am in


func _process(delta: float) -> void:
	if finished:
		return
	bubble.visible = absf(player.position.x - BOOK_X) < BOOK_RANGE

	var dir := Input.get_axis("move_left", "move_right")
	var speed := WALK_SPEED
	if Input.is_action_pressed("sprint"):
		speed *= SPRINT_MULTIPLIER
	player.position.x = clampf(player.position.x + dir * speed * delta, LEFT_DOOR_X, RIGHT_DOOR_X)
	_animate(dir, speed / WALK_SPEED, delta)

	if player.position.x >= RIGHT_DOOR_X - 20.0:
		_decide(false)      # player says: no anomaly
	elif hall_number > 0 and player.position.x <= LEFT_DOOR_X + 20.0:
		_decide(true)       # player says: anomaly


func _decide(said_anomaly: bool) -> void:
	finished = true
	Sound.door_creak()
	var has_anomaly := anomaly_id != ""
	if said_anomaly == has_anomaly:
		var won := GameState.on_correct(hall_number, anomaly_id)
		if won:
			if online:
				Net.send_finished()   # the host decides who finished first
				get_tree().change_scene_to_file(ONLINE_RESULT_SCENE)
			else:
				get_tree().change_scene_to_file(RESULT_SCENE)
		else:
			get_tree().reload_current_scene()   # next hall
	else:
		# Wrong call: back to hall 0 (offline and in the online race).
		GameState.on_fail(hall_number, anomaly_id)
		get_tree().reload_current_scene()


# ---------- online race events ----------

func _on_opponent_progress(hall: int) -> void:
	hud_opp.text = "Opponent: Hall %d" % hall


func _on_race_finished(_i_won: bool) -> void:
	if not finished and is_inside_tree():   # the other player finished first
		finished = true
		get_tree().change_scene_to_file(ONLINE_RESULT_SCENE)


func _on_net_error(_message: String) -> void:   # the other phone left or the connection dropped
	if finished or not is_inside_tree():
		return
	finished = true
	get_tree().change_scene_to_file(MENU_SCENE)   # the main menu shows the message


# ---------- building the hall ----------

func _build_background() -> void:
	HallBuilder.add_background(self)
	_add_door(LEFT_DOOR_X, "BACK" if hall_number > 0 else "START")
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


func _add_door(x: float, text: String) -> void:
	var door := ColorRect.new()
	door.color = Color(0.2, 0.12, 0.08)
	door.position = Vector2(x - 40.0, FLOOR_Y - 300.0)
	door.size = Vector2(80, 300)
	add_child(door)
	var lbl := Label.new()
	lbl.text = text
	lbl.position = Vector2(x - 40.0, FLOOR_Y - 340.0)
	add_child(lbl)


func _build_objects() -> void:
	var target := -1
	if anomaly_id != "":
		var wanted: String = GameState.ANOMALIES[anomaly_id].get("object", "")
		if wanted != "":
			for i in HallBuilder.LAYOUT.size():
				if HallBuilder.LAYOUT[i]["name"] == wanted:
					target = i
		else:
			target = GameState.rng.randi() % HallBuilder.LAYOUT.size()
	HallBuilder.add_objects(self, anomaly_id, target, _random_sign())


func _random_sign() -> float:
	return 1.0 if GameState.rng.randf() < 0.5 else -1.0


func _build_player() -> void:
	player = Node2D.new()
	player.position = Vector2(START_X, FLOOR_Y - HallBuilder.PLAYER_SIZE.y)
	player_body = HallBuilder.make_player()
	player_body.position = Vector2(-HallBuilder.PLAYER_SIZE.x / 2.0, 0)
	player.add_child(player_body)
	var cam := Camera2D.new()
	cam.position = Vector2(0, HallBuilder.PLAYER_SIZE.y - 200.0)   # same view as before the sprite
	cam.limit_left = 0
	cam.limit_right = int(HALL_WIDTH)
	cam.limit_top = 0
	cam.limit_bottom = 720
	player.add_child(cam)
	add_child(player)
	cam.make_current()


# Walk-cycle animation. The 8 frames hold 2 steps, so each step is 4 frames; a footstep
# sound plays each time a foot lands (every PI of walk_time). Faster when running.
func _animate(dir: float, pace: float, delta: float) -> void:
	if dir != 0.0:
		facing_right = dir > 0.0
		var before := floori(walk_time / PI)
		walk_time += delta * 7.5 * (1.7 if pace > 1.0 else 1.0)   # ~0.42 s per step, ~0.25 s running
		if floori(walk_time / PI) != before:
			Sound.step()
		HallBuilder.set_player_pose(player_body, floori(walk_time / PI * 4.0), facing_right)
	else:
		walk_time = 0.0
		HallBuilder.set_player_pose(player_body, -1, facing_right)


# ---------- HUD and touch buttons ----------
# Phones have different screen shapes. Every HUD element is placed from the edges of the
# VISIBLE screen (and away from camera notches), and placed again whenever the size changes.

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)

	var goal_text := "Study the hallway, then walk right."
	if hall_number > 0:
		goal_text = "Hall %d of %d: Something changed? Go LEFT. All normal? Go RIGHT." % [hall_number, GameState.TOTAL_HALLS]
	hud_goal = Label.new()
	hud_goal.text = goal_text
	hud_goal.add_theme_font_size_override("font_size", 30)
	hud.add_child(hud_goal)

	hud_menu = Button.new()
	hud_menu.text = "Menu"
	hud_menu.custom_minimum_size = Vector2(150, 70)
	hud_menu.add_theme_font_size_override("font_size", 32)
	hud_menu.pressed.connect(Sound.click.bind(true))
	hud_menu.pressed.connect(_on_menu_pressed)
	hud.add_child(hud_menu)

	hud_buttons["move_left"] = _add_touch_button(hud, "move_left", "<")
	hud_buttons["move_right"] = _add_touch_button(hud, "move_right", ">")
	hud_buttons["sprint"] = _add_touch_button(hud, "sprint", "RUN")

	if GameState.just_failed:   # short message after a wrong call; it never stops the game
		GameState.just_failed = false
		hud_toast = Label.new()
		hud_toast.text = GameState.fail_toast
		hud_toast.add_theme_font_size_override("font_size", 30)
		hud_toast.add_theme_color_override("font_color", Color(0.9, 0.3, 0.3))
		hud.add_child(hud_toast)
		var tw := create_tween()
		tw.tween_interval(3.0)
		tw.tween_property(hud_toast, "modulate:a", 0.0, 1.0)
		tw.tween_callback(hud_toast.queue_free)

	if online:
		hud_opp = Label.new()
		hud_opp.text = "Opponent: Hall %d" % Net.opponent_hall
		hud_opp.add_theme_font_size_override("font_size", 30)
		hud_opp.add_theme_color_override("font_color", Color(0.9, 0.8, 0.4))
		hud.add_child(hud_opp)

	_layout_hud()
	get_viewport().size_changed.connect(_layout_hud)


# Puts every HUD element where it belongs for the current screen shape.
func _layout_hud() -> void:
	var view := get_viewport().get_visible_rect().size
	var ins := _safe_insets()
	var margin := 30.0
	var left_x := ins.x + margin
	var right_x := view.x - ins.z - margin
	var top_y := ins.y + 20.0
	var bottom_y := view.y - ins.w - margin

	hud_goal.position = Vector2(left_x, top_y)
	hud_menu.position = Vector2(right_x - hud_menu.custom_minimum_size.x, top_y)
	if is_instance_valid(hud_opp):
		hud_opp.position = Vector2(left_x, top_y + 45.0)
	if is_instance_valid(hud_toast):
		hud_toast.position = Vector2(left_x, top_y + 90.0)

	var row_y := bottom_y - BUTTON_SIZE.y
	_place_touch_button("move_left", Vector2(left_x, row_y))
	_place_touch_button("move_right", Vector2(left_x + BUTTON_SIZE.x + 20.0, row_y))
	_place_touch_button("sprint", Vector2(right_x - BUTTON_SIZE.x, row_y))


# How far the phone's safe area is inset from each side, in game units: (left, top, right, bottom).
# It keeps buttons away from camera notches and rounded corners. Zero on a computer.
func _safe_insets() -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	if win.x <= 0.0:
		return Vector4.ZERO
	var units_per_pixel := get_viewport().get_visible_rect().size.x / win.x
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	return Vector4(
		maxf(safe.position.x, 0.0) * units_per_pixel,
		maxf(safe.position.y, 0.0) * units_per_pixel,
		maxf(screen.x - safe.end.x, 0.0) * units_per_pixel,
		maxf(screen.y - safe.end.y, 0.0) * units_per_pixel)


# A TouchScreenButton's touch shape is centered on the node, so the node sits at the button's
# CENTER and the drawing is shifted back by half the size (touch area = what you see).
func _place_touch_button(action: String, top_left: Vector2) -> void:
	var btn: TouchScreenButton = hud_buttons[action]
	btn.position = top_left + BUTTON_SIZE / 2.0


# TouchScreenButton supports several fingers at once (hold RIGHT and RUN together).
func _add_touch_button(parent: Node, action: String, label_text: String) -> TouchScreenButton:
	var btn := TouchScreenButton.new()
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
	return btn


func _on_menu_pressed() -> void:
	finished = true
	if online:
		Net.leave()   # the other player is told that you left
	get_tree().change_scene_to_file(MENU_SCENE)
