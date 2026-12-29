# What is right in front of the view while hiding: cupboard doors, stone, curtains, leaves, falling water.
extends TextureRect
var _slide := 0.0
var _water: TextureRect
var spot := {}

func _ready() -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_SCALE
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false

static func file(q: Dictionary) -> String:
	return "res://world/peek/%s.webp" % (String(q.area) + " " + String(q.name)).to_lower().replace(" ", "_").validate_filename()

func show_for(q: Dictionary) -> void:
	spot = q
	visible = false
	if q.is_empty() or not ResourceLoader.exists(file(q)):
		return
	texture = load(file(q))
	visible = true

func tick(turn: float, hour: String) -> void:
	if not visible:
		return
	var s := get_viewport_rect().size
	size = Vector2(s.x * 1.16, s.y)
	position = Vector2(-s.x * 0.08 + turn * 0.07 * size.x, 0)
	modulate = {"day": Color.WHITE, "dusk": Color(1.0, 0.80, 0.62), "night": Color(0.36, 0.40, 0.55)}[hour]
