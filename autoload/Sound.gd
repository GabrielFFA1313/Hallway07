extends Node
## All game audio: the ambient horror loop, footsteps, the door creak and button clicks.
## Autoload with the name Sound (after GameState, because it reads GameState.sound_on).
## Turn sound on or off with set_enabled(); the choice is saved with the rest of the progress.
## Sources and licenses of the sound files: assets/audio/CREDITS.txt

const AUDIO := "res://assets/audio/"
const AMBIENT := AUDIO + "ambient_horror.ogg"
const STEPS := ["step_1.ogg", "step_2.ogg", "step_3.ogg", "step_4.ogg"]
const DOOR := AUDIO + "door_creak.ogg"
const CLICK := AUDIO + "ui_click.ogg"
const BACK := AUDIO + "ui_back.ogg"

const AMBIENT_DB := -16.0   # background loop sits under everything else
const STEP_DB := -6.0
const DOOR_DB := -10.0
const UI_DB := -6.0
const POOL_SIZE := 6        # how many short sounds can play at the same time

var ambient: AudioStreamPlayer
var pool: Array[AudioStreamPlayer] = []
var next_player := 0
var steps: Array[AudioStream] = []
var last_step := -1
var door: AudioStream
var click_sound: AudioStream
var back_sound: AudioStream


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # keeps playing across scene changes
	ambient = AudioStreamPlayer.new()
	ambient.stream = _load(AMBIENT)
	ambient.volume_db = AMBIENT_DB
	if ambient.stream is AudioStreamOggVorbis:
		(ambient.stream as AudioStreamOggVorbis).loop = true
	add_child(ambient)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	for f in STEPS:
		var s := _load(AUDIO + f)
		if s != null:
			steps.append(s)
	door = _load(DOOR)
	click_sound = _load(CLICK)
	back_sound = _load(BACK)

	set_enabled(GameState.sound_on, false)
	if ambient.stream != null:
		ambient.play()


# Mutes or unmutes the whole game (the Master bus). save = false only when loading.
func set_enabled(on: bool, save := true) -> void:
	GameState.sound_on = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not on)
	if save:
		GameState.save_progress()


func toggle() -> void:
	set_enabled(not GameState.sound_on)


# One footstep, never the same sample twice in a row, with a little pitch change so
# repeated steps do not sound robotic.
func step() -> void:
	if steps.is_empty():
		return
	var i := randi() % steps.size()
	if steps.size() > 1 and i == last_step:
		i = (i + 1) % steps.size()
	last_step = i
	_play(steps[i], STEP_DB, randf_range(0.9, 1.1))


func door_creak() -> void:
	_play(door, DOOR_DB, randf_range(0.95, 1.05))


# Button sound. back = true for buttons that go back (Back, Menu).
func click(back := false) -> void:
	_play(back_sound if back else click_sound, UI_DB, 1.0)


func _play(stream: AudioStream, db: float, pitch: float) -> void:
	if stream == null:
		return
	var p := pool[next_player]
	next_player = (next_player + 1) % pool.size()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# A missing file only prints a warning, so the game still runs without it.
func _load(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("Sound file missing: " + path)
		return null
	return load(path)
