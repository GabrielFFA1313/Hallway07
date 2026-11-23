extends Control
## "How to Play" screen, opened from the main menu. Each page is a small animated scene built
## from the game's own art (wall/floor tiles, objects, doors, the player) with one short caption.
## The whole screen is built in code, so Tutorial.tscn only needs this script.
##
## The example "change" uses the lamp art (lamp.png -> lamp_red.png). The lamp is not in the
## real hallway, so the tutorial does not spoil any real anomaly. If you ever add the lamp to
## the hallway, change EXAMPLE_NORMAL / EXAMPLE_CHANGED to art that is not used in the game.
##
## To add a page: write a func _page_xxx(stage: Control) that adds nodes to the stage
## (STAGE size), and add it to PAGES with a caption. Animations use tweens created on the
## page's nodes, so they stop by themselves when the page is cleared.

const HallBuilder := preload("res://scripts/HallBuilder.gd")
const FLOOR_Y := HallBuilder.FLOOR_Y
const STAGE := Vector2(1100, 420)
const ART := "res://assets/art/"
const EXAMPLE_NORMAL := "objects/lamp"
const EXAMPLE_CHANGED := "objects/lamp_red"
const LAMP_SIZE := Vector2(60, 390)          # lamp.png is 80 x 520, kept in proportion
const FRIEND_TINT := Color(0.5, 0.85, 0.45)  # tints the (white) player sprite for the online friend
const FRIEND_COLOR := FRIEND_TINT            # label color that matches the tinted sprite
const WALK_FPS := 10.0                       # walk-cycle frames per second in the tutorial
const GOOD := Color(0.35, 0.85, 0.4)
const BAD := Color(0.95, 0.3, 0.3)
const GOLD := Color(0.95, 0.85, 0.55)

const PAGES := [
	{"caption": "Get through 7 halls to escape", "build": "_page_goal"},
	{"caption": "HALL 0 is always normal. Remember it!", "build": "_page_study"},
	{"caption": "In halls 1 to 7, something MAY change", "build": "_page_change"},
	{"caption": "Changed? Go LEFT.      Normal? Go RIGHT.", "build": "_page_choose"},
	{"caption": "Wrong door? Back to HALL 0!", "build": "_page_wrong"},
	{"caption": "The book shows what you missed", "build": "_page_book"},
	{"caption": "Hold the buttons to walk and run", "build": "_page_controls"},
	{"caption": "Fill your Hints and race a friend online", "build": "_page_extra"},
]

var page := 0
var figures: Array = []   # [{body, last_x, t, right}] players on the current page, animated in _process
var caption: Label
var stage: Control
var dots: HBoxContainer
var prev_button: Button
var next_button: Button


func _ready() -> void:
	var box := GameState.build_menu(self)
	box.add_theme_constant_override("separation", 14)

	caption = GameState.make_label("", 40)
	caption.add_theme_color_override("font_color", GOLD)
	box.add_child(caption)

	stage = Control.new()
	stage.custom_minimum_size = STAGE
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.clip_contents = true
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(stage)

	dots = HBoxContainer.new()
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	dots.add_theme_constant_override("separation", 14)
	for i in PAGES.size():
		var d := ColorRect.new()
		d.custom_minimum_size = Vector2(16, 16)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.add_child(d)
	box.add_child(dots)

	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 24)
	prev_button = GameState.make_button("< Prev", _on_prev)
	next_button = GameState.make_button("Next >", _on_next)
	var back := GameState.make_button("Back", _on_back)
	for b in [prev_button, back, next_button]:
		b.custom_minimum_size.x = 260
		nav.add_child(b)
	box.add_child(nav)

	_show_page()


func _show_page() -> void:
	var p: Dictionary = PAGES[page]
	caption.text = p["caption"]
	prev_button.disabled = page == 0
	next_button.text = "Play!" if page == PAGES.size() - 1 else "Next >"
	for i in dots.get_child_count():
		var d: ColorRect = dots.get_child(i)
		d.color = GOLD if i == page else Color(0.3, 0.3, 0.35)
	figures.clear()
	for child in stage.get_children():
		stage.remove_child(child)   # remove now, so the new page never overlaps the old one
		child.queue_free()          # its tweens stop with it
	call(p["build"], stage)


# Figures are moved by tweens; this plays the walk cycle while one moves and the standing
# frame when it stops, facing the way it last walked.
func _process(delta: float) -> void:
	for f in figures:
		var body: Control = f["body"]
		if not is_instance_valid(body):
			continue
		var dx: float = body.position.x - f["last_x"]
		f["last_x"] = body.position.x
		if absf(dx) > 80.0:   # jumped back to the start of the loop: stand, facing right
			f["right"] = true
			f["t"] = 0.0
			HallBuilder.set_player_pose(body, -1, true)
		elif absf(dx) > 0.01:
			f["right"] = dx > 0.0
			f["t"] += delta * WALK_FPS
			HallBuilder.set_player_pose(body, floori(f["t"]), f["right"])
		else:
			f["t"] = 0.0
			HallBuilder.set_player_pose(body, -1, f["right"])


func _on_prev() -> void:
	page = maxi(page - 1, 0)
	_show_page()


func _on_next() -> void:
	if page == PAGES.size() - 1:   # last page: start an offline run straight away
		GameState.mode = "offline"
		GameState.start_run()
		get_tree().change_scene_to_file("res://scenes/halls/Hall.tscn")
		return
	page += 1
	_show_page()


func _on_back() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


# =====================================================================================
# Pages
# =====================================================================================

# Doors 0..7 then EXIT; the player hops through them one by one.
func _page_goal(s: Control) -> void:
	var world := _mini_hall(s, Vector2.ZERO, STAGE)
	var xs: Array[float] = []
	for i in 9:
		var x := 130.0 + i * 200.0
		xs.append(x)
		var exit := i == 8
		_door(world, x, "EXIT" if exit else str(i), GOOD if exit else Color.WHITE)
	var fig := _figure(world, xs[0])
	var tw := fig.create_tween().set_loops()
	for i in range(1, 9):
		tw.tween_interval(0.15)
		_walk(tw, fig, xs[i], 0.45)
	tw.tween_interval(1.0)
	tw.tween_callback(func(): _place(fig, xs[0]))


# The whole normal hallway; the player walks through it "looking" at everything.
func _page_study(s: Control) -> void:
	var h := 720.0 * STAGE.x / HallBuilder.HALL_WIDTH   # height that fits the whole hall in the width
	var world := _mini_hall(s, Vector2(0, 20), Vector2(STAGE.x, h))
	HallBuilder.add_objects(world, "", -1, 1.0)
	_door(world, 130, "START")
	_door(world, HallBuilder.HALL_WIDTH - 130, "NEXT")
	_text(world, "HALL 0", Vector2(260, 90), 72)
	var fig := _figure(world, 200)
	var glow := ColorRect.new()   # a soft light in front of the player = "look around"
	glow.color = Color(1, 0.95, 0.7, 0.12)
	glow.size = Vector2(520, 560)
	glow.position = Vector2(fig.size.x / 2.0 - 260, fig.size.y - 560)
	glow.show_behind_parent = true
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fig.add_child(glow)
	var tw := fig.create_tween().set_loops()
	_walk(tw, fig, HallBuilder.HALL_WIDTH - 200, 7.0)
	tw.tween_interval(1.0)
	tw.tween_callback(func(): _place(fig, 200))

	# Under the hallway: every object, so the player knows what to remember.
	var names := ["poster", "window", "rug", "clock", "frame", "plant", "painting", "vase", "shelf"]
	var sz := Vector2(90, 90)
	var gap := 22.0
	var x0 := (STAGE.x - (names.size() * sz.x + (names.size() - 1) * gap)) / 2.0
	for i in names.size():
		var pos := Vector2(x0 + i * (sz.x + gap), 20 + h + 40)
		var tile := ColorRect.new()
		tile.color = Color(1, 1, 1, 0.06)
		tile.position = pos - Vector2(6, 6)
		tile.size = sz + Vector2(12, 12)
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.add_child(tile)
		_art(s, "objects/" + names[i], pos, sz)


# The same spot before and now; the changed lamp pulses.
func _page_change(s: Control) -> void:
	var sz := Vector2(500, 330)
	var left := _mini_hall(s, Vector2(20, 20), sz)
	var right := _mini_hall(s, Vector2(580, 20), sz)
	for w in [left, right]:
		_art(w, "objects/clock", Vector2(140, 150), Vector2(120, 120))
		_art(w, "objects/poster", Vector2(780, 170), Vector2(140, 200))
	_lamp(left, 520, false)
	_lamp(right, 520, true)
	_ring(right, Rect2(520 - 80, 140, 160, 450), 10.0)
	_text(s, "BEFORE", Vector2(20, 362), 30, Color.WHITE, sz.x)
	_text(s, "NOW", Vector2(580, 362), 30, GOLD, sz.x)
	_text(s, "?", Vector2(520, 140), 64, GOLD, 60)


# Left panel: changed -> walk to the LEFT door. Right panel: normal -> walk to the RIGHT door.
func _page_choose(s: Control) -> void:
	var sz := Vector2(520, 330)
	var lw := _mini_hall(s, Vector2(15, 20), sz)
	var rw := _mini_hall(s, Vector2(565, 20), sz)
	var world_w := sz.x * 720.0 / sz.y

	_door(lw, 90)
	_lamp(lw, 620, true)
	_arrow(lw, Vector2(820, 120), Vector2(260, 120), GOOD, 22.0)
	var lfig := _figure(lw, 900)
	var lmark := _mark(lw, Vector2(90, 150), true, 70.0)

	_door(rw, world_w - 90)
	_lamp(rw, 500, false)
	_arrow(rw, Vector2(300, 120), Vector2(world_w - 260, 120), GOOD, 22.0)
	var rfig := _figure(rw, 200)
	var rmark := _mark(rw, Vector2(world_w - 90, 150), true, 70.0)

	_text(s, "CHANGED", Vector2(15, 362), 30, BAD, sz.x)
	_text(s, "NORMAL", Vector2(565, 362), 30, GOOD, sz.x)

	var tw := lfig.create_tween().set_loops()
	tw.tween_interval(0.6)
	_walk(tw, lfig, 90, 1.8)
	_walk(tw, rfig, world_w - 90, 1.8, true)
	tw.tween_callback(lmark.show)
	tw.tween_callback(rmark.show)
	tw.tween_interval(1.4)
	tw.tween_callback(func():
		lmark.hide()
		rmark.hide()
		_place(lfig, 900)
		_place(rfig, 200))


# The lamp changed but the player walks RIGHT: red X, and the hall sign drops to HALL 0.
func _page_wrong(s: Control) -> void:
	var sz := Vector2(800, 380)
	var world := _mini_hall(s, Vector2(150, 10), sz)
	var world_w := sz.x * 720.0 / sz.y
	_door(world, 90, "BACK")
	_door(world, world_w - 90, "NEXT")
	_lamp(world, 760, true)
	var hall_sign := _text(world, "HALL 4", Vector2(200, 90), 80)
	var ring := _ring(world, Rect2(760 - 80, 140, 160, 450), 10.0)
	ring.hide()
	var cross := _mark(world, Vector2(world_w - 90, 150), false, 80.0)
	var flash := ColorRect.new()
	flash.color = Color(1, 0, 0, 0.25)
	flash.size = Vector2(world_w, 720)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.hide()
	world.add_child(flash)
	var fig := _figure(world, 500)

	var tw := fig.create_tween().set_loops()
	tw.tween_interval(0.6)
	_walk(tw, fig, world_w - 90, 2.2)
	tw.tween_callback(func():
		cross.show()
		ring.show()
		flash.show())
	tw.tween_interval(0.7)
	tw.tween_callback(func():
		flash.hide()
		hall_sign.text = "HALL 0"
		hall_sign.add_theme_color_override("font_color", BAD))
	tw.tween_interval(1.6)
	tw.tween_callback(func():
		cross.hide()
		ring.hide()
		hall_sign.text = "HALL 4"
		hall_sign.remove_theme_color_override("font_color")
		_place(fig, 500))


# The player walks up to the book; a bubble shows the lamp before -> after.
func _page_book(s: Control) -> void:
	var sz := Vector2(800, 380)
	var world := _mini_hall(s, Vector2(150, 10), sz)
	var book_x := 1050.0
	_rect(world, Color(0.3, 0.2, 0.12), Vector2(book_x - 70, FLOOR_Y - 90), Vector2(140, 90))   # table
	_rect(world, Color(0.55, 0.08, 0.08), Vector2(book_x - 30, FLOOR_Y - 118), Vector2(60, 28))  # book
	_text(world, "?", Vector2(book_x - 30, FLOOR_Y - 190), 56, Color.WHITE, 60)
	_text(world, "HALL 0", Vector2(200, 90), 80)

	var bubble := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.95, 0.92, 0.85)
	sb.set_corner_radius_all(24)
	bubble.add_theme_stylebox_override("panel", sb)
	bubble.position = Vector2(book_x - 330, 60)
	bubble.size = Vector2(660, 300)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	world.add_child(bubble)
	var tail := Polygon2D.new()
	tail.color = sb.bg_color
	tail.polygon = PackedVector2Array([Vector2(300, 298), Vector2(360, 298), Vector2(330, 340)])
	bubble.add_child(tail)
	var small := Vector2(36, 234)
	_art(bubble, EXAMPLE_NORMAL, Vector2(150, 33), small)
	_arrow(bubble, Vector2(230, 150), Vector2(420, 150), Color(0.25, 0.2, 0.2), 16.0)
	_art(bubble, EXAMPLE_CHANGED, Vector2(470, 33), small)
	_ring(bubble, Rect2(440, 20, 96, 260), 8.0, BAD)
	bubble.hide()

	var fig := _figure(world, 150)
	var tw := fig.create_tween().set_loops()
	tw.tween_interval(0.5)
	_walk(tw, fig, book_x - 120, 2.0)
	tw.tween_callback(bubble.show)
	tw.tween_interval(2.5)
	tw.tween_callback(func():
		bubble.hide()
		_place(fig, 150))


# The touch buttons (same look and place as in the game) light up as the player moves.
func _page_controls(s: Control) -> void:
	var world := _mini_hall(s, Vector2(100, 4), Vector2(900, 220))
	HallBuilder.add_objects(world, "", -1, 1.0)
	var start := 1300.0
	var fig := _figure(world, start)

	var bsize := Vector2(150, 120)
	var by := 245.0
	var left := _touch_button(s, "<", Vector2(100, by), bsize)
	var right := _touch_button(s, ">", Vector2(270, by), bsize)
	var run := _touch_button(s, "RUN", Vector2(850, by), bsize)
	var key_a := _keycap(s, "A", Vector2(100, by + 130), bsize.x)
	var key_d := _keycap(s, "D", Vector2(270, by + 130), bsize.x)
	var key_shift := _keycap(s, "Shift", Vector2(850, by + 130), bsize.x)

	var tw := fig.create_tween().set_loops()
	# walk right
	tw.tween_callback(func(): _press([right, key_d], true))
	_walk(tw, fig, start + 500, 1.3)
	tw.tween_callback(func(): _press([right, key_d], false))
	tw.tween_interval(0.4)
	# walk left
	tw.tween_callback(func(): _press([left, key_a], true))
	_walk(tw, fig, start, 1.3)
	tw.tween_callback(func(): _press([left, key_a], false))
	tw.tween_interval(0.4)
	# run right, then run back left
	tw.tween_callback(func(): _press([right, key_d, run, key_shift], true))
	_walk(tw, fig, start + 1200, 1.0)
	tw.tween_callback(func():
		_press([right, key_d], false)
		_press([left, key_a], true))
	_walk(tw, fig, start, 1.0)
	tw.tween_callback(func(): _press([left, key_a, run, key_shift], false))
	tw.tween_interval(0.8)


# Left: a locked Hints card that unlocks. Right: you and a friend racing to hall 7.
func _page_extra(s: Control) -> void:
	# --- Hints card ---
	_text(s, "HINTS", Vector2(20, 10), 34, GOLD, 500)
	var card := _rect(s, Color(0.12, 0.12, 0.15), Vector2(20, 60), Vector2(500, 300))
	var thumb := Vector2(210, 230)
	var a := _mini_hall(card, Vector2(25, 20), thumb)
	var b := _mini_hall(card, Vector2(265, 20), thumb)
	_lamp(a, 330, false)
	_lamp(b, 330, true)
	_text(card, "NORMAL", Vector2(25, 255), 22, Color.WHITE, thumb.x)
	_text(card, "CHANGED", Vector2(265, 255), 22, Color.WHITE, thumb.x)
	var lock := _rect(card, Color(0.12, 0.12, 0.15), Vector2.ZERO, card.size)
	var q := _text(lock, "?", Vector2.ZERO, 120, Color.WHITE, card.size.x)
	q.size.y = card.size.y

	# --- Online race ---
	_text(s, "ONLINE", Vector2(580, 10), 34, GOLD, 500)
	var lane := Vector2(500, 140)
	var lane_w := lane.x * 720.0 / lane.y
	var w1 := _mini_hall(s, Vector2(580, 60), lane)
	var w2 := _mini_hall(s, Vector2(580, 220), lane)
	for w in [w1, w2]:
		_door(w, lane_w - 90, "7", GOOD, 120)
	var you := _figure(w1, 150)
	var friend := _figure(w2, 150, FRIEND_TINT)
	_text(w1, "YOU", Vector2(60, 120), 90)
	_text(w2, "FRIEND", Vector2(60, 120), 90, FRIEND_COLOR)
	var win := _text(w1, "WIN!", Vector2(lane_w - 760, 200), 160, GOLD, 500)
	win.hide()

	var tw := card.create_tween().set_loops()
	tw.tween_callback(lock.show)
	tw.tween_interval(1.2)
	tw.tween_callback(lock.hide)
	tw.tween_interval(0.4)
	_walk(tw, you, lane_w - 90, 2.4)
	_walk(tw, friend, lane_w - 500, 2.4, true)
	tw.tween_callback(win.show)
	tw.tween_interval(1.6)
	tw.tween_callback(func():
		win.hide()
		_place(you, 150)
		_place(friend, 150))


# =====================================================================================
# Drawing helpers
# =====================================================================================

# A framed window onto a hallway. Returns the "world" inside it: put things there in the
# same units as the real hall (floor at FLOOR_Y, screen height 720). It is scaled to fit.
func _mini_hall(parent: Control, pos: Vector2, sz: Vector2) -> Control:
	_rect(parent, Color(0.35, 0.35, 0.4), pos - Vector2(3, 3), sz + Vector2(6, 6))   # border
	var frame := Control.new()
	frame.position = pos
	frame.size = sz
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var zoom := sz.y / 720.0
	var world := Control.new()
	world.scale = Vector2(zoom, zoom)
	world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(world)
	var w := sz.x / zoom
	_tiled(world, "wall_tile", Vector2.ZERO, Vector2(w, FLOOR_Y))
	_tiled(world, "floor_tile", Vector2(0, FLOOR_Y), Vector2(w, 720.0 - FLOOR_Y))
	_tiled(world, "ceiling_tile", Vector2.ZERO, Vector2(w, 80))
	return world


func _tiled(parent: Control, tex: String, pos: Vector2, sz: Vector2) -> void:
	var t := TextureRect.new()
	t.texture = load(ART + tex + ".png")
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = pos
	t.size = sz
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)


func _art(parent: Control, tex: String, pos: Vector2, sz: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(ART + tex + ".png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = pos
	t.size = sz
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func _lamp(world: Control, x: float, changed: bool) -> void:
	_art(world, EXAMPLE_CHANGED if changed else EXAMPLE_NORMAL,
		Vector2(x - LAMP_SIZE.x / 2.0, FLOOR_Y - LAMP_SIZE.y), LAMP_SIZE)


func _rect(parent: Control, color: Color, pos: Vector2, sz: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.position = pos
	r.size = sz
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _text(parent: Control, t: String, pos: Vector2, font_size: int, color := Color.WHITE, width := 0.0) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	if color != Color.WHITE:
		l.add_theme_color_override("font_color", color)
	if width > 0.0:
		l.size.x = width
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


# A door like the ones in Hall.gd, with an optional label above it.
func _door(world: Control, x: float, label := "", color := Color.WHITE, font_size := 56) -> void:
	_rect(world, Color(0.2, 0.12, 0.08), Vector2(x - 40, FLOOR_Y - 300), Vector2(80, 300))
	_rect(world, Color(0.75, 0.6, 0.3), Vector2(x + 20, FLOOR_Y - 160), Vector2(10, 10))   # knob
	if label != "":
		_text(world, label, Vector2(x - 100, FLOOR_Y - 380 - (font_size - 56)), font_size, color, 200)


# The player, exactly as in the game (HallBuilder.make_player). x is the center.
func _figure(world: Control, x: float, tint := Color.WHITE) -> Control:
	var body := HallBuilder.make_player(tint)
	world.add_child(body)
	_place(body, x)
	figures.append({"body": body, "last_x": body.position.x, "t": 0.0, "right": true})
	return body


func _place(fig: Control, x: float) -> void:
	fig.position = Vector2(x - fig.size.x / 2.0, FLOOR_Y - fig.size.y)


func _walk(tw: Tween, fig: Control, x: float, seconds: float, together := false) -> void:
	if together:   # runs at the same time as the step added just before
		tw.parallel()
	tw.tween_property(fig, "position:x", x - fig.size.x / 2.0, seconds)


func _arrow(parent: Node, from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var dir := (to - from).normalized()
	var side := Vector2(-dir.y, dir.x)
	var head_len := width * 2.5
	var line := Line2D.new()
	line.points = PackedVector2Array([from, to - dir * head_len])
	line.width = width
	line.default_color = color
	parent.add_child(line)
	var head := Polygon2D.new()
	head.polygon = PackedVector2Array([to, to - dir * head_len + side * width * 1.6, to - dir * head_len - side * width * 1.6])
	head.color = color
	parent.add_child(head)


# A green tick (good = true) or a red cross, hidden until shown.
func _mark(parent: Node, center: Vector2, good: bool, s: float) -> Node2D:
	var n := Node2D.new()
	n.position = center
	n.z_index = 5
	var lines: Array = []
	if good:
		lines.append([Vector2(-0.6, 0.0), Vector2(-0.15, 0.45), Vector2(0.7, -0.5)])
	else:
		lines.append([Vector2(-0.55, -0.55), Vector2(0.55, 0.55)])
		lines.append([Vector2(0.55, -0.55), Vector2(-0.55, 0.55)])
	for pts in lines:
		var l := Line2D.new()
		for p in pts:
			l.add_point(p * s)
		l.width = s * 0.22
		l.default_color = GOOD if good else BAD
		l.joint_mode = Line2D.LINE_JOINT_ROUND
		l.begin_cap_mode = Line2D.LINE_CAP_ROUND
		l.end_cap_mode = Line2D.LINE_CAP_ROUND
		n.add_child(l)
	n.hide()
	parent.add_child(n)
	return n


# A blinking outline that points at something.
func _ring(parent: Control, r: Rect2, border: float, color := GOLD) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(int(border))
	sb.border_color = color
	sb.set_corner_radius_all(int(border * 2.0))
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var tw := p.create_tween().set_loops()
	tw.tween_property(p, "modulate:a", 0.2, 0.45)
	tw.tween_property(p, "modulate:a", 1.0, 0.45)
	return p


# Looks like the game's TouchScreenButtons (see Hall.gd _add_touch_button).
func _touch_button(parent: Control, label: String, pos: Vector2, sz: Vector2) -> ColorRect:
	var bg := _rect(parent, Color(1, 1, 1, 0.18), pos, sz)
	var l := _text(bg, label, Vector2.ZERO, 52, Color.WHITE, sz.x)
	l.size.y = sz.y
	return bg


func _keycap(parent: Control, label: String, pos: Vector2, width: float) -> ColorRect:
	var bg := _rect(parent, Color(1, 1, 1, 0.08), pos + Vector2(width * 0.2, 0), Vector2(width * 0.6, 40))
	var l := _text(bg, label, Vector2.ZERO, 22, Color(0.8, 0.8, 0.85), width * 0.6)
	l.size.y = 40
	return bg


func _press(rects: Array, down: bool) -> void:
	for r in rects:
		var rect: ColorRect = r
		rect.color.a = (0.55 if down else 0.18) if rect.size.y > 60 else (0.4 if down else 0.08)
