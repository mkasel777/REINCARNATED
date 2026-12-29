# Everything you hear. The sounds themselves are made by tools/make_sounds.js and kept in sound/.
extends Node
# how much a place echoes: [size of the room, how loud the echo is, how soft it gets]
const ECHO := {"none": [0.0, 0.0, 0.5], "small": [0.25, 0.10, 0.6], "medium": [0.55, 0.18, 0.5], "high": [0.88, 0.30, 0.35]}
var info: Dictionary
var data: PackedByteArray
var made := {}
var free_: Array[AudioStreamPlayer] = []
var echo := AudioEffectReverb.new()
var voice := AudioStreamPlayer.new()
var waiting := []          # footsteps still to come in a scene: [seconds left, who, foot, metres away, side]
var held := false          # silent while the story is paused

func _ready() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://sound/sounds.json"))
	data = FileAccess.get_file_as_bytes("res://sound/sounds.bin")
	for b in ["World", "Far", "Voice"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), echo)
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Far"), AudioEffectLowPassFilter.new())
	var guard := AudioEffectHardLimiter.new()
	guard.ceiling_db = -1.0
	AudioServer.add_bus_effect(0, guard)
	voice.bus = "Voice"
	add_child(voice)
	place("none")
	Settings.changed.connect(func(_k: String) -> void: _loud())
	_loud()

func _loud() -> void:
	AudioServer.set_bus_volume_linear(0, Settings.saved.volume / 0.8)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index("Voice"), Settings.saved.voices)

func place(zone: String) -> void:
	var level: String = zone if ECHO.has(zone) else info.places.get(zone, info.places.get(zone.rstrip("0123456789"), "small"))
	var e: Array = ECHO[level]
	echo.room_size = e[0]
	echo.wet = e[1]
	echo.damping = e[2]
	echo.dry = 1.0
	echo.spread = 0.8

func _stream(n: String) -> AudioStreamWAV:
	if not made.has(n):
		var at: Array = info.index[n]
		var s := AudioStreamWAV.new()
		s.format = AudioStreamWAV.FORMAT_16_BITS
		s.mix_rate = int(info.rate)
		s.data = data.slice(int(at[0]) * 2, int(at[0] + at[1]) * 2)
		made[n] = s
	return made[n]

func _play(n: String, gain: float, rate := 1.0, side := 0.0, bus := "World") -> void:
	if gain <= 0.001 or held:
		return
	var p: AudioStreamPlayer = null
	for q in free_:
		if not q.playing:
			p = q
			break
	if not p:
		if free_.size() > 24:
			return
		p = AudioStreamPlayer.new()
		add_child(p)
		free_.append(p)
	p.stream = _stream(n)
	p.volume_linear = gain * 2.0
	p.pitch_scale = rate
	p.bus = bus
	p.play()

func effect(n: String, gain := 1.0) -> void:
	_play("%s %d" % [n, randi() % 4], gain * 0.7, randf_range(0.94, 1.06))

# One footstep. far: metres away.
func step(who: String, foot: int, ground: String, gain := 1.0, far := 0.0, bus := "World") -> void:
	if info.walks[who].hum:
		_play("step GOD bare 0 0", gain)
		return
	_play("step %s %s %d %d" % [who, ground, foot & 1, randi() % 5], gain / (0.7 + maxf(2.0, far) * 0.16), 1.0, 0.0, bus)

# ---------- story: someone walks in the town hall, far away to near ----------
func walk(who: String, count: int, from: float, to: float, delay := 0.0) -> void:
	var w: Dictionary = info.walks[who]
	var t := 0.06 + delay
	for i in count:
		waiting.append([t, who, i & 1, lerpf(from, to, float(i) / maxi(1, count - 1))])
		t += w.gap * (1.0 + randf_range(-1, 1) * w.loose * 0.14)

func _process(dt: float) -> void:
	if held:
		return
	for i in range(waiting.size() - 1, -1, -1):
		waiting[i][0] -= dt
		if waiting[i][0] <= 0.0:
			var q: Array = waiting.pop_at(i)
			(AudioServer.get_bus_effect(AudioServer.get_bus_index("Far"), 0) as AudioEffectLowPassFilter).cutoff_hz = 17000.0 / (1.0 + q[3] / 9.0)
			step(q[1], q[2], "glass", 1.15, q[3], "Far")

func hush() -> void:
	waiting.clear()
	voice.stop()

# ---------- voices: one line's syllables laid end to end, so the rhythm never stutters ----------
func speak(who: String, times: PackedFloat32Array, how: String) -> void:
	voice.stop()
	if times.is_empty() or not info.voices.has(who) or held:
		return
	var rate := int(info.rate)
	var out := PackedByteArray()
	for n in times.size():
		var at: Array = info.index["voice %s %d" % [who, n % int(info.voices[who].count)]]
		var start := maxi(0, int(times[n] / 1000.0 * rate)) * 2
		if out.size() > start:
			out.resize(start)
		elif out.size() < start:
			var gap := PackedByteArray()
			gap.resize(start - out.size())
			out.append_array(gap)
		out.append_array(data.slice(int(at[0]) * 2, int(at[0] + at[1]) * 2))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = out
	voice.stream = s
	voice.volume_linear = 2.0 * {"thinking": 0.5, "hushed": 0.4, "off screen": 0.7}.get(how, 1.0)
	voice.play()
