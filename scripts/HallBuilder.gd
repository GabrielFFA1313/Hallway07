extends RefCounted
## Builds the hallway objects and applies anomalies. Used by Hall.gd (the real game) and by
## HintsMenu.gd (to draw the small preview pictures), so both always look the same.
## When you replace the placeholder rectangles with sprites, the previews update automatically.

const HALL_WIDTH := 3400
const FLOOR_Y := 560.0
const WALL_COLOR := Color(0.11, 0.11, 0.14)
const FLOOR_COLOR := Color(0.06, 0.06, 0.08)

# The normal hallway. Hall 0 shows exactly this; other halls change at most one thing.
const LAYOUT := [
	{"name": "poster", "x": 450.0, "y": 180.0, "w": 140.0, "h": 200.0, "color": Color(0.6, 0.15, 0.15)},
	{"name": "window", "x": 900.0, "y": 200.0, "w": 200.0, "h": 220.0, "color": Color(0.2, 0.35, 0.6)},
	{"name": "rug", "x": 1150.0, "y": 540.0, "w": 400.0, "h": 20.0, "color": Color(0.45, 0.2, 0.5)},
	{"name": "clock", "x": 1350.0, "y": 130.0, "w": 90.0, "h": 90.0, "color": Color(0.8, 0.7, 0.2)},
	{"name": "lamp", "x": 1750.0, "y": 300.0, "w": 40.0, "h": 260.0, "color": Color(0.902, 0.549, 1.0, 1.0)},
	{"name": "frame", "x": 2100.0, "y": 180.0, "w": 170.0, "h": 130.0, "color": Color(0.5, 0.3, 0.15)},
	{"name": "plant", "x": 2450.0, "y": 440.0, "w": 80.0, "h": 120.0, "color": Color(0.15, 0.5, 0.2)},
	{"name": "painting", "x": 2650.0, "y": 170.0, "w": 150.0, "h": 190.0, "color": Color(0.3, 0.45, 0.35)},
	{"name": "vase", "x": 2850.0, "y": 450.0, "w": 70.0, "h": 110.0, "color": Color(0.55, 0.4, 0.6)},
	{"name": "shelf", "x": 3000.0, "y": 250.0, "w": 220.0, "h": 40.0, "color": Color(0.4, 0.28, 0.18)},
	{"name": "sconce", "x": 3200.0, "y": 350.0, "w": 40.0, "h": 90.0, "color": Color(0.85, 0.6, 0.2)},
]

# Which object each anomaly is shown on in the Hints menu pictures.
const PREVIEW_TARGET := {
	"missing": "poster",
	"recolor_strong": "window",
	"extra_object": "lamp",
	"moved_clear": "frame",
	"resized": "clock",
	"color_shift_small": "poster",
	"position_shift_small": "frame",
	"tilt": "window",
	"hue_tiny": "plant",
	"detail_change": "clock",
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
# object at index target_index. sign (+1 or -1) is the direction used by the moving anomalies.
static func add_objects(parent: Node, anomaly_id: String, target_index: int, sign: float) -> void:
	for i in LAYOUT.size():
		var def: Dictionary = LAYOUT[i]
		var obj := make_object(def)
		parent.add_child(obj)
		if anomaly_id != "" and i == target_index:
			apply_anomaly(parent, anomaly_id, obj, def, sign)


static func make_object(def: Dictionary) -> ColorRect:
	var obj := ColorRect.new()
	obj.name = def["name"]
	obj.color = def["color"]
	obj.position = Vector2(def["x"], def["y"])
	obj.size = Vector2(def["w"], def["h"])
	obj.pivot_offset = obj.size / 2.0
	var detail := ColorRect.new()   # small detail on every object (used by "detail_change")
	detail.name = "Detail"
	detail.color = obj.color.lightened(0.35)
	detail.position = obj.size * 0.3
	detail.size = obj.size * 0.25
	obj.add_child(detail)
	set_art(obj, def["name"])
	return obj


static func apply_anomaly(parent: Node, id: String, obj: ColorRect, def: Dictionary, sign: float) -> void:
	match id:
		"missing":
			obj.visible = false
		"recolor_strong":
			obj.color = shift_hue(obj.color, 0.5)
		"extra_object":
			var extra := make_object(def)
			extra.name = str(def["name"]) + "_extra"
			extra.position.x += 260.0
			parent.add_child(extra)
		"moved_clear":
			obj.position.x += 160.0 * sign
		"resized":
			obj.scale = Vector2(1.4, 1.4)
		"color_shift_small":
			obj.color = shift_hue(obj.color, 0.10)
		"position_shift_small":
			obj.position.x += 28.0 * sign
		"tilt":
			obj.rotation_degrees = 8.0
		"hue_tiny":
			obj.color = shift_hue(obj.color, 0.04)
		"detail_change":
			var d: ColorRect = obj.get_node("Detail")
			d.position += Vector2(12, 8)
		_:
			var info: Dictionary = GameState.ANOMALIES.get(id, {})
			var tex_name: String = info.get("texture", "")
			if not set_art(obj, tex_name):
				push_warning("Missing art for anomaly '%s': res://assets/art/objects/%s.png" % [id, tex_name])

static func shift_hue(c: Color, amount: float) -> Color:
	return Color.from_hsv(fposmod(c.h + amount, 1.0), c.s, c.v)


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
	obj.get_node("Detail").visible = false
	return true
