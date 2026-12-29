# The story: which line comes next, how words appear, the text box, choices. Reads story/plot.json.
# Everything is drawn small and enlarged, so letters look chunky. All sizes match the web game.
extends Control
signal beat_started
const WHITE := Color8(244, 238, 224)
const GOLD := Color8(255, 214, 122)
const LILAC := Color8(214, 190, 255)
const DARK := Color("#120b1a")
const PX := 2.0
var game: Node
var stage: Node
var font: Font
var slant: Font
var plot: Dictionary
var beats: Array[Dictionary] = []
var moments: Array[Dictionary] = []
var state := {}            # choice id -> chosen option id
var morality := 0
var queue: Array = []
var beat := {}
var phase := "silence"
var phase_at := 0.0        # game clock, ms
var now := 0.0
var ready_at := 0.0
var hold := false          # Options is open: lines do not move on by themselves
var paused := false
var words: Array[Dictionary] = []
var buttons: Array[Dictionary] = []
var picked := -1
var focus := -1
var by_mouse := false
var syllables := PackedFloat32Array()
var box := {}
var box_a := 0.0
var band_a := 0.0
var cover := 1.0
var in_hall := false
var resume := false
var W := 640.0
var H := 380.0

func _ready() -> void:
	plot = JSON.parse_string(FileAccess.get_file_as_string("res://story/plot.json"))
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = ShaderMaterial.new()
	material.shader = preload("res://shaders/ink.gdshader")
	for s: Dictionary in plot.scenes:
		var first := true
		if s.start == "eyes":
			_add({"id": s.id + "_eyes", "kind": "wake", "ms": 6200.0, "chapter": s.part + ": " + String(s.name).to_lower(), "cam": "wake"})
			first = false
		for i: Dictionary in s["items"]:
			var b := i.duplicate()
			if first:
				b["chapter"] = s.name if s.part == "Opening" else s.part + ": " + String(s.name).to_lower()
				first = false
			_add(b)
		if s.end == "walk":
			_add({"id": s.id + "_walk", "kind": "leave", "ms": 8000.0, "cam": "follow"})
	for i in beats.size():
		var b := beats[i]
		if b.kind == "silence":
			continue
		moments.append({"beat": b, "top": i, "answer": {}, "at": -1, "chapter": b.get("chapter", ""), "label": label(b), "branch": false})
		for o: Dictionary in b.get("options", []):
			for k in o["then"].size():
				moments.append({"beat": o["then"][k], "top": i, "answer": o, "at": k, "chapter": "", "label": "%s: %s" % [o.label, label(o["then"][k])], "branch": true})

func _add(b: Dictionary) -> void:
	# A line of narration followed by a choice is shown together with it.
	if b.kind == "choice" and not beats.is_empty() and beats[-1].kind == "say":
		beats[-1]["options"] = b.options
		beats[-1]["choice"] = b.id
		return
	beats.append(b)

func shown_name(who: String) -> String:
	return plot.cast[who].get("shown", plot.cast[who].name)

func label(b: Dictionary) -> String:
	match b.kind:
		"wake": return "(Eyes open)"
		"steps": return "(Footsteps)"
		"leave": return "(They walk out)"
		"line": return "%s: %s" % [shown_name(b.who), b.text]
	return b.text

func here() -> int:
	for i in moments.size():
		if moments[i].beat.get("id", "") == beat.get("id", "-"):
			return i
	return -1

# ---------- flow ----------
func start() -> void:
	state = {}
	morality = 0
	_clear(beats.duplicate(), 1200.0)

func restart() -> void:
	state = {}
	morality = 0
	_clear(beats.duplicate(), 600.0)

func _clear(from: Array, wait: float) -> void:
	queue = from
	box = {}
	resume = false
	in_hall = false
	cover = 1.0
	box_a = 0.0
	band_a = 0.0
	stage.leave()
	game.note("")
	game.sounds.hush()
	beat = {"kind": "silence", "secs": wait / 1000.0}
	_layout()
	_phase("silence")

func jump(n: int) -> void:
	var m := moments[n]
	# Keep answers given before this moment; forget any that have not happened yet.
	var kept := {}
	morality = 0
	for i in m.top + 1:
		var b := beats[i]
		if not b.has("options"):
			continue
		for o: Dictionary in b.options:
			if (o.id == m.answer.get("id", "") if i == m.top else o.id == state.get(b.choice, "")):
				kept[b.choice] = o.id
				morality += worth(o)
	state = kept
	var rest: Array = m.answer["then"].slice(m.at) + beats.slice(m.top + 1) if m.branch else beats.slice(m.top)
	_clear(rest, 120.0)
	var woke := beats.find_custom(func(b: Dictionary) -> bool: return b.kind == "wake")
	if woke >= 0 and m.top > woke:
		resume = true
		stage.catch_up = beats.slice(woke, m.top)

static func worth(o: Dictionary) -> int:
	return {"small": 1, "medium": 2, "large": 4}.get(o.get("size", "small"), 1) * {"good": 1, "bad": -1}.get(o.get("morality", "none"), 0)

func pause(on: bool) -> void:
	if paused == on:
		return
	paused = on
	game.sounds.hush()
	if not on and phase == "act":             # its sounds were cut off, so play it again
		queue.push_front(beat)
		_next()

func _phase(p: String) -> void:
	phase = p
	phase_at = now

func _next() -> void:
	beat = queue.pop_front()
	var arriving: bool = beat.kind == "wake" or resume
	if arriving and not game.world.ready_for("hall"):       # still loading: stay on black
		queue.push_front(beat)
		beat = {"kind": "silence", "secs": 0.1}
		game.note("Loading the town hall...")
	elif arriving:
		game.note("")
		stage.enter()
		in_hall = true
		if resume:
			resume = false
			cover = 0.0
			stage.place()
	picked = -1
	focus = -1
	if in_hall:
		stage.begin(beat)
	_phase("silence" if beat.kind == "silence" else "act" if beat.kind in ["wake", "steps", "leave"] else "enter")
	_layout()
	_time_words()
	if not syllables.is_empty():
		game.sounds.speak(beat.who, syllables, beat.get("how", ""))
		stage.talk(beat.who, 0.0 if beat.get("how", "") == "thinking" else (syllables[-1] + 90.0) / 1000.0)
	beat_started.emit()

func _time_words() -> void:
	ready_at = 0.0
	if not words.is_empty():
		var e: Dictionary = words[-1]
		ready_at = e.delay + (e.letter * e.text.length() if e.letter > 0.0 else 160.0 if e.talk else 700.0)

func advance() -> void:
	if paused:
		return
	if phase == "enter":
		phase_at = now - ready_at
		game.sounds.voice.stop()
		stage.talk(beat.get("who", ""), 0.0)
	elif phase == "wait":
		_phase("leave")
	elif phase == "end" and now - phase_at > (1500.0 if beat.kind == "title" else 0.0):
		_phase("leave")

func _process(dt: float) -> void:
	if paused:
		visible = false
		return
	visible = true
	now += minf(dt, 0.1) * 1000.0
	var t := now - phase_at
	match phase:
		"silence":
			if t > float(beat.secs) * 1000.0:
				_next()
		"act":
			var ms := float(beat.get("ms", float(beat.get("secs", 1.0)) * 1000.0))
			if beat.kind == "wake":
				cover = 1.0 - smoothstep(0.06, 0.30, t / ms)
				stage.eyes(t / ms)
			if beat.kind == "leave":
				cover = clampf((t / ms - 0.45) / 0.5, 0.0, 1.0)
			if t > ms:
				if queue.is_empty():
					cover = 1.0
					stage.leave()
					_phase("end")
				else:
					_next()
		"enter":
			if t >= ready_at:
				_phase("end" if beat.kind == "title" else "choose" if beat.has("options") else "wait")
		"wait":
			if Settings.saved.auto and not hold and t > 900.0 + String(beat.text).length() * 45.0:
				_phase("leave")
		"leave":
			if t > (170.0 if in_hall else 900.0):
				if queue.is_empty():
					start()
				else:
					_next()
	var live := phase != "act" and phase != "end"
	band_a = move_toward(band_a, 1.0 if live and beat.kind == "text" else 0.0, dt / 0.2)
	box_a = move_toward(box_a, 1.0 if live and beat.kind == "line" else 0.0, dt / 0.2)
	queue_redraw()

func choose(i: int) -> void:
	if phase != "choose":
		return
	picked = i
	var o: Dictionary = beat.options[i]
	state[beat.choice] = o.id
	morality += worth(o)
	queue = o["then"] + queue
	_phase("leave")

# ---------- keys and mouse ----------
func press(e: InputEvent) -> bool:            # main.gd passes on whatever Options did not use
	if paused:
		return false
	if e is InputEventMouse:
		var at: Vector2 = e.position / PX
		var over := -1
		if phase == "choose":
			for i in buttons.size():
				if (buttons[i].hit as Rect2).has_point(at):
					over = i
			if e is InputEventMouseMotion and (over >= 0 or by_mouse):   # a nudge of the mouse must not undo the arrow keys
				focus = over
				by_mouse = over >= 0
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			if over >= 0:
				choose(over)
			else:
				advance()
		return true
	if e is InputEventKey and e.pressed and not e.echo:
		if phase == "choose":
			var n := buttons.size()
			by_mouse = false
			if e.keycode in [KEY_RIGHT, KEY_DOWN]:
				focus = (focus + 1) % n
			elif e.keycode in [KEY_LEFT, KEY_UP]:
				focus = (maxi(focus, 0) - 1 + n) % n
			elif e.keycode in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER] and focus >= 0:
				choose(focus)
			return true
		if e.keycode in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]:
			advance()
			return true
	return false

# ---------- laying words out ----------
func fit(s: Vector2) -> void:
	size = s
	W = s.x
	H = s.y
	if beat:
		var at := ready_at
		_layout()
		_time_words()
		if phase != "enter" and at > 0.0:
			ready_at = at

func _wide(t: String, s: int, f: Font = null) -> float:
	return (f if f else font).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x

func _word(t: String, s: int, c: Color, f: Font = null) -> Dictionary:
	var g := f if f else font
	return {"text": t, "size": s, "color": c, "font": g, "adv": _wide(t, s, g), "x": 0.0, "y": 0.0, "delay": 0.0, "letter": 0.0, "talk": false,
		"seed": randf() * TAU, "speed": randf_range(0.55, 0.9), "dx": randf_range(-5, 5), "dy": randf_range(5, 13)}

func _layout() -> void:
	words.clear()
	buttons.clear()
	syllables = PackedFloat32Array()
	if beat.is_empty():
		return
	match beat.kind:
		"line", "text": _layout_talk()
		"title":
			var s := minf(W * 0.115, H * 0.26)
			var measure := func(z: float) -> float:
				var sum := -z * 0.12
				for c in String(beat.text):
					sum += _wide(c, int(z)) + z * 0.12
				return sum
			while measure.call(s) > W * 0.88:
				s *= 0.96
			var x: float = (W - measure.call(s)) / 2
			var i := 0
			for c in String(beat.text):
				var w := _word(c, int(s), GOLD)
				w.x = x
				w.y = H / 2 - s * 0.75
				w.delay = 300.0 + i * 130.0
				x += w.adv + s * 0.12
				words.append(w)
				i += 1
		"say": _layout_say()

func _layout_say() -> void:
	var s := roundi(clampf(minf(W * PX * 0.036, H * PX * 0.075), 24, 50) * Settings.scale() / PX)
	var space := s * 0.42
	var line_h := roundf(s * 1.6)
	var widest := minf(W * 0.84, s * 21.0)
	var lines := [[]]
	var width := 0.0
	var t := 0.0
	for part in String(beat.text).split(" "):
		var w := _word(part, s, WHITE)
		if width > 0.0 and width + w.adv > widest:
			lines.append([])
			width = 0.0
		w.delay = t
		t += Settings.pace() * (95.0 + (650.0 if "..." in part else 420.0 if _ends(part, ".?!") else 180.0 if _ends(part, ",") else 0.0))
		lines[-1].append(w)
		width += w.adv + space
		words.append(w)
	var y := (H - lines.size() * line_h - (line_h * 2.4 if beat.has("options") else 0.0)) / 2
	y = _set_lines(lines, y, line_h, space, -1.0)
	if beat.has("options"):
		var n: int = beat.options.size()
		var gap := minf(W / (n + 1), s * 9.0)
		for i in n:
			var w := _word(beat.options[i].label, roundi(s * 1.25), WHITE)
			w.x = W / 2 + (i - (n - 1) / 2.0) * gap - w.adv / 2
			w.y = y + line_h * 0.9
			w["hit"] = Rect2(w.x - 8, w.y - 4, w.adv + 16, w.size * 1.5 + 8)
			buttons.append(w)

static func _ends(w: String, with: String) -> bool:
	return w.trim_suffix("”").right(1) in with and not w.is_empty()

func _set_lines(lines: Array, y: float, line_h: float, space: float, left: float) -> float:
	for line: Array in lines:
		var full := -space
		for w: Dictionary in line:
			full += w.adv + space
		var x := left if left >= 0.0 else (W - full) / 2
		for w: Dictionary in line:
			w.x = x
			w.y = y
			x += w.adv + space
		y += line_h
	return y

func _layout_talk() -> void:
	var who: String = beat.get("who", "")
	var how: String = beat.get("how", "")
	var base := roundi(clampf(minf(W * PX * 0.023, H * PX * 0.05), 21, 30) * Settings.scale() / PX)
	var s := roundi(base * 0.62) if how == "hushed" else base
	var line_h := roundf(base * 1.45)
	var space := s * 0.34
	var pad := roundf(base * 1.1)
	var bw := roundf(minf(W * 0.92, 900.0 / PX))
	var widest := bw - pad * 2.4
	var lines := [[]]
	var width := 0.0
	var t := 60.0
	var letters := 0
	var pace: float = Settings.pace()
	var v: Dictionary = game.sounds.info.voices.get(who, {}) if pace > 0.0 else {}
	var every := ceili(v.every / minf(1.0, pace)) if v else 1
	for part in String(beat.text).split(" "):
		var w := _word(part, s, LILAC if how == "thinking" else WHITE, slant if how == "thinking" else font)
		w.talk = true
		w.dx = 0.0
		w.dy = 0.0 if who else 4.0
		if width > 0.0 and width + w.adv > widest:
			lines.append([])
			width = 0.0
		w.delay = t
		if v:
			w.letter = v.letter * pace
			for i in part.length():
				if part[i].to_lower() != part[i].to_upper() or part[i].is_valid_int():
					if letters % every == 0:
						syllables.append(t + i * w.letter)
					letters += 1
			t += (part.length() + 1) * w.letter
		var rest := 320.0 if "..." in part else 200.0 if _ends(part, ".?!") else 90.0 if _ends(part, ",") else 0.0
		if rest > 0.0:
			letters = 0
		t += pace * ((0.0 if v else 42.0) + rest)
		lines[-1].append(w)
		width += w.adv + space
		words.append(w)
	var bh := maxi(2, lines.size()) * line_h + pad * 1.7
	var bx := roundf((W - bw) / 2)
	var by := roundf(H - bh - maxf(8, H * 0.045))
	if who:
		box = {"x": bx, "y": by, "w": bw, "h": roundf(bh), "hue": Color(plot.cast[who].hue), "name": shown_name(who), "size": roundi(base * 0.95)}
	_set_lines(lines, by + pad * 0.95 if who else by + (bh - lines.size() * line_h) / 2, line_h, space, bx + pad * 1.2 if who else -1.0)

# ---------- drawing ----------
func _put(w: Dictionary, a: float, o: Vector2, c: Color, letters := -1) -> void:
	var s := now / 1000.0
	var amp := 0.0 if beat.kind == "line" else 0.9 if beat.kind == "text" else 2.2
	var p := Vector2(roundf(w.x + sin(s * w.speed * 0.7 + w.seed * 2.0) * amp * 0.35 + o.x), roundf(w.y + sin(s * w.speed + w.seed) * amp + o.y) + roundf(w.size * 1.08))
	c.a = roundf(a * 8.0) / 8.0
	draw_string(w.font, p, w.text if letters < 0 else String(w.text).left(letters), HORIZONTAL_ALIGNMENT_LEFT, -1, w.size, c)

func _draw() -> void:
	if not in_hall:
		draw_rect(Rect2(0, 0, W, H), Color.BLACK)
	else:
		if band_a > 0.0:
			for i in 80:
				var k := i / 79.0
				var top := roundf(H * (0.5 + 0.5 * i / 80.0))
				draw_rect(Rect2(0, top, W, roundf(H * (0.5 + 0.5 * (i + 1) / 80.0)) - top), Color(0.055, 0.031, 0.078, band_a * (0.72 * minf(1.0, k / 0.45) + 0.16 * maxf(0.0, (k - 0.45) / 0.55))))
		if box_a > 0.0 and not box.is_empty():
			_draw_box()
		if cover > 0.0:
			draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, cover))
	if phase in ["silence", "act"]:
		return
	var t := now - phase_at
	var out := minf(1.0, t / (130.0 if in_hall else 650.0)) if phase == "leave" else 0.0
	for w in words:
		if w.letter > 0.0:
			var n := clampi(int((t - w.delay) / w.letter) + 1, 0, w.text.length()) if phase == "enter" else (w.text as String).length()
			if t < w.delay and phase == "enter":
				n = 0
			if n > 0 and out < 1.0:
				_put(w, 1.0 - out, Vector2.ZERO, w.color, n)
			continue
		var k := _ease((t - w.delay) / (160.0 if w.talk else 700.0)) if phase == "enter" else 1.0
		if k * (1.0 - out) > 0.0:
			_put(w, k * (1.0 - out), Vector2(w.dx * (1.0 - k) + w.dx * out, w.dy * (1.0 - k) - w.dy * 1.6 * out), w.color)
	if phase == "choose" or (phase == "leave" and not buttons.is_empty()):
		var k := _ease(t / 700.0) if phase == "choose" else 1.0
		for i in buttons.size():
			var on := i == focus or i == picked
			var fade := 1.0 - pow(out, 3) if i == picked else 1.0 - minf(1.0, out * 2.0)
			_put(buttons[i], k * fade * (1.0 if on else 0.65), Vector2.ZERO, GOLD if on else WHITE)
	# small drifting diamond: click to continue
	if self == game.aside:                    # leaves by itself
		return
	if (phase == "wait" and t > (150.0 if in_hall else 500.0)) or (phase == "end" and beat.kind != "title" and t > 1200.0):
		var c := Color(GOLD, 0.35 + 0.25 * sin(now / 420.0))
		var talk: bool = beat.kind == "line"
		var p := Vector2(box.x + box.w - 12, box.y + box.h - 11) if talk else Vector2(roundf(W / 2), roundf(H * (0.95 if beat.kind == "text" else 0.88)))
		for r in range(-3, 4):
			draw_rect(Rect2(p.x - (3 - absi(r)), p.y + r, (3 - absi(r)) * 2 + 1, 1), c)

static func _ease(k: float) -> float:
	return 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3)

# Dark panel with stepped corners and a gold line, like leaded glass.
func _draw_box() -> void:
	var x: float = box.x
	var y: float = box.y
	var w: float = box.w
	var h: float = box.h
	var back := Color(DARK, 0.9 * box_a)
	draw_rect(Rect2(x + 3, y - 1, w - 6, 1), back)
	draw_rect(Rect2(x + 1, y, w - 2, 3), back)
	draw_rect(Rect2(x - 1, y + 3, w + 2, h - 6), back)
	draw_rect(Rect2(x + 1, y + h - 3, w - 2, 3), back)
	draw_rect(Rect2(x + 3, y + h, w - 6, 1), back)
	var gold := Color(Color("#b8904a"), box_a)
	for r: Rect2 in [Rect2(x + 4, y, w - 8, 1), Rect2(x + 4, y + h - 1, w - 8, 1), Rect2(x, y + 4, 1, h - 8), Rect2(x + w - 1, y + 4, 1, h - 8), Rect2(x + 2, y + 2, 2, 2), Rect2(x + w - 4, y + 2, 2, 2), Rect2(x + 2, y + h - 4, 2, 2), Rect2(x + w - 4, y + h - 4, 2, 2)]:
		draw_rect(r, gold)
	var pw := ceilf(_wide(box.name, box.size)) + 20
	var ph := roundf(box.size * 1.5)
	var py := y - roundf(ph * 0.68)
	draw_rect(Rect2(x + 9, py - 1, pw + 2, ph + 2), Color(DARK, box_a))
	draw_rect(Rect2(x + 10, py, pw, ph), Color(box.hue, box_a))
	draw_rect(Rect2(x + 10, py, pw, 1), Color(1, 1, 1, 0.22 * box_a))
	draw_string(font, Vector2(x + 20, py + roundf(box.size * 1.05)), box.name, HORIZONTAL_ALIGNMENT_LEFT, -1, box.size, Color(WHITE, box_a))
