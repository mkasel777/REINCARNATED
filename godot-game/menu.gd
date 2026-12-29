# "Options", top right, always there: Play, Skip to, Sound, Text, Camera.
extends Control
const PLACES := ["Pier", "Town hall", "Fountain court", "Garden", "Garden shack", "Park", "Hedge maze", "Pool", "Dorms", "Bedroom 1", "Theatre", "Food court", "Dining room"]
const KEYS := [["W A S D", "Move"], ["Mouse", "Look (or arrow keys)"], ["Pinch or scroll", "Closer or further"], ["J, K", "Bring June, bring Esme"], ["V", "See through her eyes, or not"], ["E", "Doors, hide, sit, lie down"], ["Shift", "Run"], ["Space", "Jump, also into the pool"], ["C", "Crouch"], ["T", "Change time of day"], ["Esc", "Options"]]
const GOLD := Color("#ffd67a")
var game: Node
var open := Button.new()
var panel := PanelContainer.new()
var pages := {}
var tabs := HBoxContainer.new()
var body := MarginContainer.new()
var fresh: Array[Callable] = []        # brings every control up to date
var rows: Array[Button] = []

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = _look()
	open.text = "Options"
	open.pressed.connect(func() -> void: turn(not panel.visible))
	add_child(open)
	open.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 12)
	open.grow_horizontal = GROW_DIRECTION_BEGIN
	for s in ["normal", "hover", "pressed", "focus"]:
		var b := _box(Color(0.07, 0.043, 0.10, 0.85), GOLD if s == "focus" else Color("#b8904a"), 2)
		b.content_margin_left = 14
		b.content_margin_right = 14
		b.content_margin_top = 7
		b.content_margin_bottom = 7
		open.add_theme_stylebox_override(s, b)
	open.add_theme_color_override("font_hover_color", GOLD)
	panel.add_theme_stylebox_override("panel", _box(Color("#120b1a"), Color("#b8904a"), 2))
	add_child(panel)
	panel.set_anchors_preset(PRESET_TOP_RIGHT)
	panel.offset_left = -432
	panel.offset_right = -12
	panel.offset_top = 58
	panel.offset_bottom = 658
	panel.visible = false
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	panel.add_child(col)
	tabs.add_theme_constant_override("separation", 0)
	col.add_child(tabs)
	body.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(body)
	_play()
	_skip()
	var s := _page("Sound")
	_slide(s, "Volume", "volume", 0, 100, "%", 100.0)
	_slide(s, "Character voices", "voices", 0, 100, "%", 100.0)
	var t := _page("Text")
	_pick(t, "Speed", [["slow", "Slow"], ["normal", "Normal"], ["fast", "Fast"], ["instant", "Instant"]], "speed")
	_pick(t, "Size", [["small", "Small"], ["normal", "Normal"], ["large", "Large"]], "size")
	_tick(t, "Lines move on by themselves", "auto")
	var c := _page("Camera")
	_head(c, "Story")
	_tick(c, "Screen shake", "shake")
	_tick(c, "View follows the mouse", "sway")
	_head(c, "Walking")
	_tick(c, "Through Iris's eyes (V)", "eyes")
	_slide(c, "View width", "fov", 60, 100, "°", 1.0)
	_slide(c, "Distance from Iris", "zoom", 8, 70, " m", 10.0)
	_slide(c, "Look speed", "look", 3, 30, "", 1.0)
	_tick(c, "Head bob", "bob")

func _box(back: Color, line := Color.TRANSPARENT, wide := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = back
	s.border_color = line
	s.set_border_width_all(wide)
	return s

func _look() -> Theme:
	var t := Theme.new()
	t.default_font = game.font
	t.default_font_size = 16
	for k in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var s := _box({"normal": Color("#2a1a3d"), "hover": Color("#4a3169"), "pressed": Color("#6b46a8"), "hover_pressed": Color("#6b46a8"), "disabled": Color("#1c1228"), "focus": Color.TRANSPARENT}[k], GOLD if k == "focus" else Color.TRANSPARENT, 2 if k == "focus" else 0)
		s.draw_center = k != "focus"
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 7
		s.content_margin_bottom = 7
		for w in ["Button", "OptionButton"]:
			t.set_stylebox(k, w, s)
	for w in ["Button", "Label", "OptionButton", "CheckBox"]:
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(k, w, Color("#f4eee0"))
	t.set_color("checkbox_unchecked_color", "CheckBox", Color.WHITE)
	t.set_color("checkbox_checked_color", "CheckBox", Color.WHITE)
	for k in ["normal", "hover", "pressed", "hover_pressed"]:
		t.set_stylebox(k, "CheckBox", StyleBoxEmpty.new())
	for on in [false, true]:
		var i := Image.create(20, 20, false, Image.FORMAT_RGBA8)
		i.fill(Color("#b8904a"))
		i.fill_rect(Rect2i(2, 2, 16, 16), Color("#2a1a3d"))
		if on:
			i.fill_rect(Rect2i(5, 5, 10, 10), GOLD)
		t.set_icon("checked" if on else "unchecked", "CheckBox", ImageTexture.create_from_image(i))
	return t

# ---------- pieces ----------
func _page(name_: String) -> VBoxContainer:
	var tab := Button.new()
	tab.text = name_
	tab.toggle_mode = true
	tab.size_flags_horizontal = SIZE_EXPAND_FILL
	tab.pressed.connect(func() -> void: show_page(name_))
	tabs.add_child(tab)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	for m in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + m, 0 if name_ == "Skip to" else 13)
	scroll.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0 if name_ == "Skip to" else 6)
	pad.add_child(col)
	pages[name_] = [tab, scroll]
	return col

func show_page(name_: String) -> void:
	for k: String in pages:
		pages[k][0].button_pressed = k == name_
		pages[k][1].visible = k == name_
	if name_ == "Skip to":
		var at: int = game.story.here()
		for i in rows.size():
			rows[i].button_pressed = i == at
		if at >= 0:
			await get_tree().process_frame
			(pages[name_][1] as ScrollContainer).scroll_vertical = int(rows[at].position.y - 250)

func _head(to: Node, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", GOLD)
	if to.get_child_count():
		l.add_theme_constant_override("line_spacing", 0)
		var gap := Control.new()
		gap.custom_minimum_size.y = 4
		to.add_child(gap)
	to.add_child(l)

func _button(to: Node, text: String, done: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(done)
	to.add_child(b)
	return b

func _row(to: Node, text: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.custom_minimum_size.y = 38
	r.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	r.add_child(l)
	to.add_child(r)
	return r

func _pick(to: Node, text: String, list: Array, key: String) -> void:
	var r := _row(to, text)
	var all := []
	for q: Array in list:
		var b := Button.new()
		b.text = q[1]
		b.toggle_mode = true
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.pressed.connect(func() -> void: Settings.put(key, q[0]); refresh())
		r.add_child(b)
		all.append([b, q[0]])
	fresh.append(func() -> void:
		for a: Array in all: a[0].button_pressed = a[1] == Settings.saved[key])

func _tick(to: Node, text: String, key: String) -> void:
	var c := CheckBox.new()
	c.toggled.connect(func(v: bool) -> void:
		if v != Settings.saved[key]: Settings.put(key, v))
	_row(to, text).add_child(c)
	fresh.append(func() -> void: c.button_pressed = Settings.saved[key])

func _slide(to: Node, text: String, key: String, lo: float, hi: float, unit: String, times: float) -> void:
	var r := _row(to, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.custom_minimum_size.x = 165
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	var out := Label.new()
	out.custom_minimum_size.x = 44
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var says := func(v: float) -> String: return ("%.1f" % (v / times) if unit == " m" else str(int(v))) + unit
	s.value_changed.connect(func(v: float) -> void:
		out.text = says.call(v)
		if absf(v / times - Settings.saved[key]) > 0.0001: Settings.put(key, v / times))
	r.add_child(s)
	r.add_child(out)
	fresh.append(func() -> void:
		s.value = roundf(Settings.saved[key] * times)
		out.text = says.call(s.value))

# ---------- pages ----------
func _play() -> void:
	var p := _page("Play")
	_head(p, "How do you want to play?")
	var ways := HBoxContainer.new()
	p.add_child(ways)
	var way := func(title: String, about: String, done: Callable) -> Button:
		var b := _button(ways, title + "\n" + about, done)
		b.toggle_mode = true
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(150, 92)
		return b
	var tale: Button = way.call("Storyline", "Play the story from where you left off", func() -> void: game.to_story(); turn(false))
	var roam: Button = way.call("Walk around the map", "No story. Explore the island and test things", func() -> void: game.to_walk(""); turn(false))
	fresh.append(func() -> void:
		tale.button_pressed = not game.walking
		roam.button_pressed = game.walking)
	_head(p, "Walk straight to")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	p.add_child(grid)
	for n: String in PLACES:
		_button(grid, n, func() -> void: turn(false); game.to_walk(n))
	_head(p, "While walking")
	_pick(p, "Time", [["day", "Day"], ["dusk", "Sunset"], ["night", "Night"]], "hour")
	_tick(p, "June and Esme out and about", "others")
	var row := _row(p, "Bring to Iris (J, K)")
	for w: String in ["JUNE", "ESME"]:
		var b := _button(row, w.capitalize(), func() -> void: turn(false); game.player.call_over(w))
		fresh.append(func() -> void: b.disabled = not game.walking)
	var shoes := OptionButton.new()
	var people: Array = game.sounds.info.walks.keys()
	for w: String in people:
		shoes.add_item(w.capitalize())
	shoes.item_selected.connect(func(i: int) -> void: Settings.put("shoes", people[i]))
	_row(p, "Footsteps of").add_child(shoes)
	fresh.append(func() -> void: shoes.select(people.find(Settings.saved.shoes)))
	_tick(p, "Glow on hiding places", "marks")
	var keys := GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 14)
	for k: Array in KEYS:
		for i in 2:
			var l := Label.new()
			l.text = k[i]
			if i == 0:
				l.add_theme_color_override("font_color", GOLD)
			keys.add_child(l)
	p.add_child(keys)
	_head(p, "Game")
	var full := _button(p, "", func() -> void: Settings.put("full", not Settings.saved.full); refresh())
	fresh.append(func() -> void: full.text = "Leave full screen" if Settings.saved.full else "Full screen")
	_button(p, "Start the story over", func() -> void: game.to_story(); turn(false); game.story.restart())
	_button(p, "Quit", func() -> void: get_tree().quit())

func _skip() -> void:
	var p := _page("Skip to")
	for i in game.story.moments.size():
		var m: Dictionary = game.story.moments[i]
		if m.chapter:
			var h := _button(p, m.chapter, func() -> void: _jump(i))
			h.add_theme_color_override("font_color", GOLD)
		var b := _button(p, ("      " if m.branch else "") + m.label, func() -> void: _jump(i))
		b.toggle_mode = true
		b.flat = false
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var s := _box(Color("#120b1a"))
		s.set_content_margin_all(7)
		s.content_margin_left = 14
		b.add_theme_stylebox_override("normal", s)
		rows.append(b)

func _jump(i: int) -> void:
	game.to_story()
	turn(false)
	game.story.jump(i)

func refresh() -> void:
	for f in fresh:
		f.call()

func turn(on: bool) -> void:
	if on == panel.visible:
		return
	panel.visible = on
	open.text = "Close" if on else "Options"
	game.story.hold = on
	if on:
		refresh()
		show_page("Play")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		get_viewport().gui_release_focus()
	game.rest(on)
