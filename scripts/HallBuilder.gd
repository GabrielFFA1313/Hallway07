extends RefCounted
## Builds the hallway objects and applies anomalies. Used by Hall.gd (the real game) and by
## HintsMenu.gd (to draw the small preview pictures), so both always look the same.
## When you replace the placeholder rectangles with sprites, the previews update automatically.

const HALL_WIDTH := 3400
const FLOOR_Y := 560.0
const WALL_COLOR := Color(0.11, 0.11, 0.14)
const FLOOR_COLOR := Color(0.06, 0.06, 0.08)
# Player walk cycle: 8 frames side by side, each 248 x 440 (drawn at 2x).
# Source: "animationwalk" by Enix12 (see assets/art/CREDITS.txt).
const PLAYER_SHEET := "res://assets/art/objects/player_walk.png"
const PLAYER_FRAMES := 8
const PLAYER_FRAME_PX := Vector2(248, 440)
const PLAYER_IDLE_FRAME := 7             # legs together = standing still
const PLAYER_SIZE := Vector2(124, 220)   # size in the game (half of the drawing)
const PLAYER_ART_FACES_RIGHT := false    # the sheet is named "walk_right" but the drawing faces left
const DOOR_ART := "res://assets/art/objects/door.svg"
const DOOR_SIZE := Vector2(100, 310)     # door with its frame (door.svg is drawn at 2x)
const BOOK_ART := "res://assets/art/objects/book.svg"
const BOOK_SIZE := Vector2(140, 118)     # table + open book + candle (book.svg is drawn at 2x)

# The normal hallway. Hall 0 shows exactly this; other halls change at most one thing.
const LAYOUT := [
	{"name": "poster", "x": 450.0
		{"name": "window", "x": 900.0, "y": 200.0, "w": 200.0, "h": 220.0, "color": Color(0.2, 0.35, 0.6)},
	{"name": "rug", "x": 1150.0, "y": 540.0, "w": 400.0, "h": 20.0, "color": Color(0.45, 0.2, 0.5)},
	{"name": "clock", "x": 1350.0, "y": 130.0, "w": 90.0, "h": 90.0, "color": Color(0.8, 0.7, 0.2)},
	{"name": "frame", "x": 1700.0, "y": 180.0, "w": 170.0, "h": 130.0, "color": Color(0.5, 0.3, 0.15)},
	{"name": "plant", "x": 2150.0, "y": 440.0, "w": 80.0, "h": 120.0, "color": Color(0.15, 0.5, 0.2)},
	{"name": "painting", "x": 2450.0, "y": 170.0, "w": 150.0, "h": 190.0, "color": Color(0.3, 0.45, 0.35)},
	{"name": "vase", "x": 2750.0, "y": 450.0, "w": 70.0, "h": 110.0, "color": Color(0.55, 0.4, 0.6)},
	{"name": "shelf", "x": 3000.0, "y": 250.0, "w": 220.0, "h": 100.0, "color": Color(0.4, 0.28, 0.18)},
]

# Which object each anomaly is shown on in the Hints menu pictures.
const PREVIEW_TARGET := {
	"missing": "poster",
	"extra_object": "plant",
	"moved_clear": "frame",
	"resized": "clock",
	"tilt": "window",
}


static func add_background(parent: Node) -> void:
	var wall := TextureRect.new()
	wall.texture = load("res://assets/art/wall_tile.png")
	wall.stretch_mode = TextureRect.STRETCH_TILE
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.size = Vector2(HALL_WIDTH, FLOOR_Y)
	parent.add_child(wall)
	var floor_rect := TextureRect.new()
	floor_rect.texture = load("res://assets/art/floor_tile.png")
	floor_rect.stretch_mode = TextureRect.STRETCH_TILE
	floor_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	floor_rect.position = Vector2(0, FLOOR_Y)
	floor_rect.size = Vector2(HALL_WIDTH, 720.0 - FLOOR_Y)
	parent.add_child(floor_rect)
	var ceiling := TextureRect.new()
	ceiling.texture = load("res://assets/art/ceiling_tile.png")
	ceiling.stretch_mode = TextureRect.STRETCH_TILE
	ceiling.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ceiling.size = Vector2(HALL_WIDTH, 80.0)
	parent.add_child(ceiling)

# Adds every object of the normal hallway. If anomaly_id is not "", it is applied to the
# object at index target_index. dir_sign (+1 or -1) is the direction used by the moving anomalies.
static func add_objects(parent: Node, anomaly_id: String, target_index: int, dir_sign: float) -> void:
	for i in LAYOUT.size():
		var def: Dictionary = LAYOUT[i]
		var obj := make_object(def)
		parent.add_child(obj)
		if anomaly_id != "" and i == target_index:
			apply_anomaly(parent, anomaly_id, obj, def, dir_sign)


static func make_object(def: Dictionary) -> ColorRect:
	var obj := ColorRect.new()
	obj.name = def["name"]
	obj.color = def["color"]
	obj.position = Vector2(def["x"], def["y"])
	obj.size = Vector2(def["w"], def["h"])
	obj.pivot_offset = obj.size / 2.0
	set_art(obj, def["name"])
	return obj


static func apply_anomaly(parent: Node, id: String, obj: ColorRect, def: Dictionary, dir_sign: float) -> void:
	match id:
		"missing":
			obj.visible = false
		"extra_object":
			var extra := make_object(def)
			extra.name = str(def["name"]) + "_extra"
			extra.position.x += 260.0
			parent.add_child(extra)
		"moved_clear":
			obj.position.x += 160.0 * dir_sign
		"resized":
			obj.scale = Vector2(1.4, 1.4)
		"tilt":
			obj.rotation_degrees = 8.0
		_:
			var info: Dictionary = GameState.ANOMALIES.get(id, {})
			var tex_name: String = info.get("texture", "")
			if not set_art(obj, tex_name):
				push_warning("Missing art for anomaly '%s': res://assets/art/objects/%s.png" % [id, tex_name])

# The player, used by Hall.gd and Tutorial.gd. Shows the walk-cycle sprite (standing frame),
# or a plain box if the art is missing. Its top-left is (0, 0) and its feet are at
# PLAYER_SIZE.y, so place it with position = (x - PLAYER_SIZE.x / 2, FLOOR_Y - PLAYER_SIZE.y).
# tint recolors it (online friend). Animate it with set_player_pose().
static func make_player(tint := Color.WHITE) -> Control:
	var body: Control
	if ResourceLoader.exists(PLAYER_SHEET):
		var frame := AtlasTexture.new()
		frame.atlas = load(PLAYER_SHEET)
		var art := TextureRect.new()
		art.texture = frame
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_SCALE
		body = art
		set_player_pose(body, -1, true)
	else:
		var box := ColorRect.new()
		box.color = Color(0.75, 0.75, 0.8)
		body = box
	body.size = PLAYER_SIZE
	body.modulate = tint
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return body


# frame = 0..PLAYER_FRAMES-1 while walking, or -1 for standing still. facing_right = false mirrors it.
static func set_player_pose(body: Control, frame: int, facing_right: bool) -> void:
	if not (body is TextureRect and body.texture is AtlasTexture):
		return   # plain box: nothing to animate
	var f := PLAYER_IDLE_FRAME if frame < 0 else posmod(frame, PLAYER_FRAMES)
	var atlas: AtlasTexture = body.texture
	atlas.region = Rect2(Vector2(f * PLAYER_FRAME_PX.x, 0), PLAYER_FRAME_PX)
	body.flip_h = facing_right != PLAYER_ART_FACES_RIGHT   # mirror when the art faces the other way

# A door standing on the floor, centered on x. knob_on_left mirrors it (so the knob faces
# the middle of the hall). Falls back to a plain box if the art is missing.
static func make_door(x: float, knob_on_left := false) -> Control:
	var door := _make_art(DOOR_ART, DOOR_SIZE, Color(0.2, 0.12, 0.08))
	door.position = Vector2(x - DOOR_SIZE.x / 2.0, FLOOR_Y - DOOR_SIZE.y)
	if door is TextureRect:
		door.flip_h = knob_on_left
	return door


# The hint table with the open book on it, standing on the floor, centered on x.
static func make_book_table(x: float) -> Control:
	var table := _make_art(BOOK_ART, BOOK_SIZE, Color(0.3, 0.2, 0.12))
	table.position = Vector2(x - BOOK_SIZE.x / 2.0, FLOOR_Y - BOOK_SIZE.y)
	return table


static func _make_art(path: String, sz: Vector2, fallback: Color) -> Control:
	var node: Control
	if ResourceLoader.exists(path):
		var art := TextureRect.new()
		art.texture = load(path)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_SCALE
		node = art
	else:
		var box := ColorRect.new()
		box.color = fallback
		node = box
	node.size = sz
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


# A small picture of the hallway around the object an anomaly affects.
# changed = false shows the normal hallway, changed = true shows it with the anomaly.
static func build_preview(anomaly_id: String, changed: bool, view_size: Vector2) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.custom_minimum_size = view_size
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE   # lets the menu scroll by dragging
	var vp := SubViewport.new()
	vp.size = Vector2i(view_size)
	container.add_child(vp)
	var world := Node2D.new()
	vp.add_child(world)
	add_background(world)

	var target_name: String = GameState.ANOMALIES.get(anomaly_id, {}).get("object", PREVIEW_TARGET.get(anomaly_id, "poster"))
	var target := 0
	for i in LAYOUT.size():
		if LAYOUT[i]["name"] == target_name:
			target = i
	add_objects(world, anomaly_id if changed else "", target, 1.0)

	var def: Dictionary = LAYOUT[target]
	var center := Vector2(def["x"] + def["w"] / 2.0, def["y"] + def["h"] / 2.0)
	if anomaly_id == "extra_object":
		center.x += 130.0   # keep the extra copy inside the picture
	var zoom := 0.5
	world.scale = Vector2(zoom, zoom)
	world.position = view_size / 2.0 - center * zoom
	return container

static func set_art(obj: ColorRect, tex_name: String, verbose := false) -> bool:
	if tex_name == "":
		return false
	var path := "res://assets/art/objects/%s.png" % tex_name
	if not ResourceLoader.exists(path):
		if verbose:
			print("ART NOT FOUND: ", path)
			print("files in that folder: ", DirAccess.get_files_at("res://assets/art/objects/"))
		return false
	var art: TextureRect = obj.get_node_or_null("Art")
	if art == null:
		art = TextureRect.new()
		art.name = "Art"
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_SCALE
		art.size = obj.size
		obj.add_child(art)
	art.texture = load(path)
	obj.color = Color(0, 0, 0, 0)
	return true
