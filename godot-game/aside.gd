# A thought of Iris's while the player walks about: the story's text box, which leaves by itself.
extends "res://story.gd"
# Climbing out of the pool: the first time, the second, and every time after that.
const POOL := ["Don't know why I did that. Now I'm all wet.", "Seriously? Again?", "...Ugh."]

func _ready() -> void:                    # none of the plot, only the way words are drawn
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = game.story.material
	font = game.story.font
	slant = game.story.slant
	plot = game.story.plot
	in_hall = true
	cover = 0.0
	visible = false

func think(text: String) -> void:
	beat = {"id": "aside", "kind": "line", "who": "IRIS", "how": "thinking", "text": text}
	box_a = 0.0
	_phase("enter")
	_layout()
	_time_words()
	game.sounds.speak("IRIS", syllables, "thinking")
	visible = true

func thinking() -> bool:
	return visible

func stop() -> void:
	if visible:
		visible = false
		game.sounds.voice.stop()

func _process(dt: float) -> void:
	if not visible:
		return
	if not game.walking:
		stop()
		return
	if game.resting:                      # Options is open
		return
	now += minf(dt, 0.1) * 1000.0
	var t := now - phase_at
	if phase == "enter" and t >= ready_at:
		_phase("wait")
	elif phase == "wait" and t > 1400.0 + String(beat.text).length() * 45.0:
		_phase("leave")
	elif phase == "leave" and t > 250.0:
		visible = false
	box_a = move_toward(box_a, 0.0 if phase == "leave" else 1.0, dt / 0.2)
	queue_redraw()
