extends Node
## Global game state. Add this in Project Settings -> Globals -> Autoload with the name GameState.

const SAVE_PATH := "user://save.cfg"   # private folder on the phone
const TOTAL_HALLS := 7
const ANOMALY_CHANCE := 0.6         # chance that a hall (1-7) 
const MAX_NORMAL_IN_A_ROW := 2         # after this many normal halls in a row, the next one gets an anomaly
const DEBUG_FORCE := ""

# Every anomaly the game can create, with the text shown in hints.
const ANOMALIES := {
	"poster_mirror": {"name": "Mirrored Poster", "hint": "The poster changed position.", "object": "poster", "texture": "poster_mirror", "tier": 3},
	"poster_red": {"name": "Torn Blood", "hint": "The poster has a different background.", "object": "poster", "texture": "poster_red", "tier": 1},
	"window_people": {"name": "Figure outside", "hint": "Someone was standing outside the window.", "object": "window", "texture": "window_people", "tier": 1},
	"window_red": {"name": "Wrong moon", "hint": "The moon outside looked different.", "object": "window", "texture": "window_red", "tier": 3},
	"clock_666": {"name": "666", "hint": "The Clock became a bit sinister", "object": "clock", "texture": "clock_666", "tier": 3},
	"clock_figure": {"name": "Blood Clock", "hint": "There someone in the clock", "object": "clock", "texture": "clock_figure", "tier": 2},
	"frame_grayflowers": {"name": "Dead Flowers", "hint": "All of the flowers have withered away on the hills", "object": "frame", "texture": "frame_grayflowers", "tier": 4},
	"frame_ritual": {"name": "Hill Ritual", "hint": "There is a ritual happening on a hill", "object": "frame", "texture": "frame_ritual", "tier": 3},
	"rug_solidcolor": {"name": "Rug", "hint": "The rug became only one color", "object": "rug", "texture": "rug_solidcolor", "tier": 1},
	"rug_bloodprints": {"name": "Bloodprints", "hint": "Did you not notice the prints that you walked by?", "object": "rug", "texture": "rug_bloodyprints", "tier": 2},
	"plant_eyes": {"name": "Plant Creature", "hint": "Apparently it wasn't a normal plant", "object": "plant", "texture": "plant_eyes", "tier": 3},
	"plant_dead": {"name": "Dried Plants", "hint": "The pot of plant have dried up", "object": "plant", "texture": "plant_dead", "tier": 1},
	"painting_shirt": {"name": "Shirt Change", "hint": "A certain person shouldn't be able to change his shirt", "object": "painting", "texture": "painting_shirt", "tier": 2},
	"painting_tie": {"name": "Tie Change", "hint": "A certain person shouldn't be able to change his tie", "object": "painting", "texture": "painting_tie", "tier": 3},
	"vase_broken": {"name": "Broken Vase", "hint": "The vase seems to be broken in bits", "object": "vase", "texture": "vase_broken", "tier": 3},
	"vase_swap": {"name": "Wrong Vase", "hint": "There is something wrong with its vase", "object": "vase", "texture": "vase_swap", "tier": 3},
	"shelf_nothing": {"name": "Empty Shelf", "hint": "There supposed to be items on the shelf", "object": "shelf", "texture": "shelf_nothing", "tier": 2},
	"shelf_sad": {"name": "Sad Drawing", "hint": "The drawing is depressed ", "object": "shelf", "texture": "shelf_sad", "tier": 3},
	"missing": {"name": "Missing object", "hint": "Something that was in the hallway had vanished."},
	"extra_object": {"name": "Extra object", "hint": "There was one more object than before."},
	"moved_clear": {"name": "Moved object", "hint": "An object had been moved a long way from its spot."},
	"resized": {"name": "Resized object", "hint": "An object looked bigger than it should."},
	"tilt": {"name": "Tilted object", "hint": "An object was hanging at a slight angle."},
}

var mode: String = "offline"          # "offline" or "online" (online comes in Phase 5)
var current_hall: int = 0             # hall the player is in right now (0 = study hall)
var best_hall: int = 0                # highest hall cleared (saved)
var discovered: Array = []            # anomaly ids the player has discovered (saved)
var sound_on: bool = true             # saved
var last_result: Dictionary = {}      # filled when a run ends
var last_anomaly_id: String = ""      # used so the same anomaly never appears twice in a row
var normal_streak: int = 0            # how many normal halls (no anomaly) in a row so far
var pending_hint: String = ""         # text the book in the hall shows (about the last wrong decision)
var just_failed: bool = false         # lets the next hall show a short "wrong call" message
var fail_toast: String = ""           # text of that message
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	print("GameState loaded | anomalies: ", ANOMALIES.size(), " | keys: ", ANOMALIES.keys())
	_setup_input()
	load_progress()
	rng.randomize()


# ---------- run flow ----------

func start_run() -> void:
	current_hall = 0
	last_anomaly_id = ""
	normal_streak = 0
	last_result = {}
	just_failed = false


func tier_for_hall(hall: int) -> int:
	if hall <= 2:
		return 1
	elif hall <= 4:
		return 2
	elif hall <= 6:
		return 3
	return 4


func pool_for_hall(hall: int) -> Array:
	var tier := tier_for_hall(hall)
	var pool: Array = []
	match tier:   # generic anomalies (no art needed); every id here must be in ANOMALIES
		1:
			pool = ["missing"]
		2:
			pool = ["extra_object", "moved_clear", "resized"]
		3:
			pool = ["tilt"]
	for id in ANOMALIES:   # add every art anomaly that belongs to this tier
		if ANOMALIES[id].get("tier", 0) == tier:
			pool.append(id)
	return pool


# Returns the anomaly id for this hall, or "" if the hall is normal.
func pick_anomaly(hall: int) -> String:
	if hall <= 0:
		return ""
	if DEBUG_FORCE != "" and OS.is_debug_build():
		return DEBUG_FORCE
	var make_one := rng.randf() < ANOMALY_CHANCE or normal_streak >= MAX_NORMAL_IN_A_ROW
	if not make_one:
		normal_streak += 1
		return ""
	normal_streak = 0
	var pool: Array = pool_for_hall(hall).duplicate()
	if pool.size() > 1:
		pool.erase(last_anomaly_id)
	# Anomalies the player has not discovered yet are 3 times more likely.
	var total := 0.0
	var weights: Array = []
	for p in pool:
		var w := 1.0 if discovered.has(p) else 3.0
		weights.append(w)
		total += w
	var roll := rng.randf() * total
	var id: String = pool[0]
	for i in pool.size():
		roll -= weights[i]
		if roll <= 0.0:
			id = pool[i]
			break
	last_anomaly_id = id
	return id

# Called when the player made the right decision. Returns true if the game is won.
# In the online race nothing is saved: online play never changes the offline progress.
func on_correct(hall: int, anomaly_id: String) -> bool:
	var online := mode == "online"
	if anomaly_id != "" and not online:
		discover(anomaly_id)
	if not online:
		best_hall = maxi(best_hall, hall)
	if hall >= TOTAL_HALLS:
		last_result = {"won": true, "hall": hall, "hint": ""}
		if not online:
			save_progress()
		return true
	current_hall = hall + 1
	if not online:
		save_progress()
	return false


# Called when the player made the wrong decision: back to hall 0, offline and in the online race.
# There is no fail screen: the book in the hall shows the hint, so the game keeps going.
# In the online race nothing is saved and no hint is unlocked.
func on_fail(hall: int, anomaly_id: String) -> void:
	var online := mode == "online"
	var hint := "There was no anomaly in that hall. You should have gone right."
	if anomaly_id != "":
		if not online:
			discover(anomaly_id)
		hint = "You missed it. " + ANOMALIES[anomaly_id]["hint"]
	pending_hint = "Hall %d: %s" % [hall, hint]
	last_result = {"won": false, "hall": hall, "hint": hint}
	just_failed = true
	fail_toast = "Wrong call! Back to the start. The book may help."
	current_hall = 0
	normal_streak = 0
	if not online:
		save_progress()


func discover(anomaly_id: String) -> void:
	if not discovered.has(anomaly_id):
		discovered.append(anomaly_id)


# ---------- saving ----------

func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "best_hall", best_hall)
	cfg.set_value("progress", "discovered", discovered)
	cfg.set_value("settings", "sound_on", sound_on)
	cfg.save(SAVE_PATH)


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_hall = cfg.get_value("progress", "best_hall", 0)
		discovered = cfg.get_value("progress", "discovered", [])
		discovered = discovered.filter(func(id): return ANOMALIES.has(id))   # drop removed anomalies from old saves
		sound_on = cfg.get_value("settings", "sound_on", true)


func reset_progress() -> void:   # used by the "Reset saved data" button while testing
	best_hall = 0
	discovered.clear()
	save_progress()


# ---------- input actions (keyboard for testing, touch buttons use the same names) ----------

func _setup_input() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("sprint", [KEY_SHIFT])


func _add_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


# ---------- small helpers to build simple menus in code ----------

func build_menu(root: Control) -> VBoxContainer:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.07)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 20)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(box)
	return box


func make_label(text: String, font_size: int = 40) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 900
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l


func make_button(text: String, on_press: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 90)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 40)
	b.pressed.connect(Sound.click.bind(text in ["Back", "Menu"]))   # click before the scene changes
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b
