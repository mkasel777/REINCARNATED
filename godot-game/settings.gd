# The player's choices from the Options menu, remembered on this computer.
extends Node
signal changed(what: String)
const FILE := "user://options.cfg"
var saved := {
	"volume": 0.8, "voices": 1.0, "speed": "normal", "size": "normal", "auto": false, "shake": true, "sway": true,
	"fov": 75.0, "zoom": 3.0, "look": 12.0, "bob": true, "eyes": false, "marks": true, "others": true, "shoes": "IRIS", "hour": "day", "full": false,
}
var testing := false      # self-tests must not change what the player chose

func _ready() -> void:
	testing = not OS.get_cmdline_user_args().is_empty()
	var f := ConfigFile.new()
	if testing or f.load(FILE) != OK:
		return
	for k: String in saved:
		var v: Variant = f.get_value("options", k, saved[k])
		if typeof(v) == typeof(saved[k]):
			saved[k] = v

func put(k: String, v: Variant) -> void:
	saved[k] = v
	if not testing:
		var f := ConfigFile.new()
		for n: String in saved:
			f.set_value("options", n, saved[n])
		f.save(FILE)
	changed.emit(k)

func pace() -> float:
	return {"slow": 1.6, "normal": 1.0, "fast": 0.55, "instant": 0.0}.get(saved.speed, 1.0)

func scale() -> float:
	return {"small": 0.85, "normal": 1.0, "large": 1.3}.get(saved.size, 1.0)
