# Puts the game together: the picture, the light on people, the story, walking, Options.
extends Node
const BLUR := [2, 8, 32]
const TALL := 760          # the 3D picture is drawn this many rows high, then enlarged
var view := SubViewport.new()
var under := SubViewport.new()         # sees the room from below the floor, for reflections
var cam := Camera3D.new()
var low := Camera3D.new()
var key := DirectionalLight3D.new()
var screen := TextureRect.new()
var finish := ShaderMaterial.new()
var blurs: Array[SubViewport] = []     # the soft glow round bright things, in three sizes
var paper := SubViewport.new()         # words, drawn at half size
var dark := ColorRect.new()
var world := preload("res://world.gd").new()
var ground := preload("res://ground.gd").new()
var sounds := preload("res://sounds.gd").new()
var player := preload("res://player.gd").new()
var stage := preload("res://stage.gd").new()
var story := preload("res://story.gd").new()
var aside := preload("res://aside.gd").new()      # her thoughts while walking about
var peek := preload("res://peek.gd").new()
var menu := preload("res://menu.gd").new()
var iris: Node3D
var people: Array[Node3D] = []
var folk := preload("res://folk.gd").new()
var font: Font
var walking := false
var resting := false       # Options is open while walking
var _been := false
var _note := Label.new()
var _where := Label.new()
var _prompt := RichTextLabel.new()
var _light := Vector3.ONE
var _fade: Tween

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	font = serif("Georgia")
	for v: SubViewport in [view, under]:
		v.use_hdr_2d = true
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		v.positional_shadow_atlas_size = 0
		add_child(v)
	view.msaa_3d = Viewport.MSAA_4X
	view.own_world_3d = true
	under.world_3d = view.find_world_3d()
	view.add_child(cam)
	under.add_child(low)
	cam.cull_mask = 3
	low.cull_mask = 5
	for c: Camera3D in [cam, low]:
		c.keep_aspect = Camera3D.KEEP_WIDTH
		c.near = 0.05
		c.far = 1800.0
		c.current = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	view.add_child(env)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 9.0
	key.shadow_blur = 1.6
	view.add_child(key)
	world.reflection = under.get_texture()
	view.add_child(world)
	add_child(sounds)
	for n: Node in [player, stage, story, menu]:
		n.game = self
	iris = add_person("IRIS")
	iris.stepped.connect(player.stepped)
	iris.stepped.connect(func(f: int) -> void:
		if stage.on and stage.her.speed > 0.05: sounds.step("IRIS", f, "glass", 1.15, 1.2))
	stage.iris = iris
	add_child(player)
	folk.game = self
	add_child(folk)
	add_child(stage)

	screen.texture = view.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	finish.shader = preload("res://shaders/finish.gdshader")
	screen.material = finish
	add_child(screen)
	var from: Texture2D = view.get_texture()
	for i in 3:
		var v := SubViewport.new()
		v.use_hdr_2d = true
		v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var r := TextureRect.new()
		r.texture = from
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.material = ShaderMaterial.new()
		r.material.shader = preload("res://shaders/down.gdshader")
		r.material.set_shader_parameter("cut", 0.9 if i == 0 else 0.0)
		r.material.set_shader_parameter("wide", float(BLUR[i]) / (1 if i == 0 else BLUR[i - 1]))
		v.add_child(r)
		add_child(v)
		blurs.append(v)
		from = v.get_texture()
		finish.set_shader_parameter("b%d" % i, from)
	add_child(peek)
	paper.transparent_bg = true
	paper.disable_3d = true
	paper.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	paper.gui_snap_controls_to_pixels = true
	add_child(paper)
	story.stage = stage
	story.font = serif("Georgia")
	story.slant = serif("Georgia Italic")
	paper.add_child(story)
	aside.game = self
	paper.add_child(aside)
	var sheet := TextureRect.new()
	sheet.texture = paper.get_texture()
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)
	_signs()
	dark.color = Color.BLACK
	dark.modulate.a = 0.0
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	get_viewport().size_changed.connect(_fit)
	_fit()
	Settings.changed.connect(_setting)
	_setting("full")
	world.ask("hall")                  # fetched while the intro plays
	await _first_start()
	story.start()
	if Settings.testing:
		var t: Node = load("res://tests/tests.gd").new()
		t.game = self
		add_child(t)

# The very first start on a computer: every kind of drawing is prepared now, behind the
# "Getting ready" window that tools/launch.swift shows, so nothing freezes later.
func _first_start() -> void:
	var done := OS.get_environment("REINCARNATED_READY")
	if done == "":
		return
	set_process(false)
	note("Getting ready. This happens only once.")
	var steps := func(n: int) -> void:
		for i in n:
			await get_tree().process_frame
			if not DisplayServer.window_can_draw():
				RenderingServer.force_draw(false)
	set_process(true)
	story.set_process(false)
	for zone in ["hall", "island", "bed0", "theatre"]:
		world.ask(zone)
		while not world.ready_for(zone):
			await steps.call(1)
		if zone == "hall":
			stage.enter()
			stage.him.seen = true
			stage._cut({"p": Vector3(0.4, 1.6, 4.5), "to": Vector3(0.6, 1.2, 0), "fov": 60.0})
			story.in_hall = true
		else:
			world.show_place(zone)
			world.set_hour("day", true)
		await steps.call(12)
	stage.leave()
	story.in_hall = false
	iris.visible = false
	note("")
	story.set_process(true)
	DirAccess.make_dir_recursive_absolute(done.get_base_dir())
	FileAccess.open(done, FileAccess.WRITE).store_string("ready")

static func serif(n: String) -> Font:
	var f := FontFile.new()
	if f.load_dynamic_font("/System/Library/Fonts/Supplemental/%s.ttf" % n) != OK:
		var s := SystemFont.new()
		s.font_names = ["Georgia", "Times New Roman", "serif"]
		s.font_italic = "Italic" in n
		return s
	return f

func add_person(who: String) -> Node3D:
	var p: Node3D = preload("res://person.gd").new()
	view.add_child(p)
	p.setup(who)
	p.visible = false
	people.append(p)
	return p

func screen_size() -> Vector2:
	return get_viewport().get_visible_rect().size

func _fit() -> void:
	var s := screen_size()
	view.size = Vector2i(roundi(TALL * s.x / s.y), TALL)
	under.size = view.size / 2
	finish.set_shader_parameter("size", Vector2(view.size))
	for i in 3:
		blurs[i].size = view.size / BLUR[i]
	paper.size = Vector2i((s / 2.0).ceil())
	story.fit(Vector2(paper.size))
	aside.fit(Vector2(paper.size))

func _setting(k: String) -> void:
	match k:
		"full": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.saved.full else DisplayServer.WINDOW_MODE_WINDOWED)
		"hour": if walking: world.set_hour(Settings.saved.hour)
		"marks": player.marks()

# ---------- story and walking ----------
func to_walk(place: String) -> void:
	if player.busy:
		return
	var t: Dictionary = ground.j.start if not _been else {}
	for q: Dictionary in ground.j.places:
		if q.name == place:
			t = q
	if place == "Pier" and t.is_empty():
		t = ground.j.start
	if walking and t.is_empty():
		return
	if not walking:
		walking = true
		story.pause(true)
		stage.leave()
		if t.is_empty():                   # back to where you were
			t = {"zone": player.zone, "x": player.x, "y": player.y, "h": player.h, "yaw": player.yaw}
	_been = true
	player.on = true
	iris.lids = -1.0
	iris.limbs.lean = 0.0
	grab()
	await player.go_to(t)

func to_story() -> void:
	if not walking:
		return
	walking = false
	player.on = false
	player.halt()
	iris.unseen(false)
	folk.tick(0.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	peek.show_for({})
	world.show_marks([])
	sounds.place("none")
	_where.visible = false
	_prompt.visible = false
	if story.in_hall:
		stage.on = true
		stage.aero.visible = stage.him.seen
		iris.visible = true
		world.show_place("hall", "sunrise")
		world.set_hour("day", true)
	story.pause(false)

func open_place(zone: String) -> void:     # loads it if need be, then shows it
	world.ask(zone)
	var t := 0.0
	while not world.ready_for(zone):
		await get_tree().process_frame
		if not DisplayServer.window_can_draw():     # a covered window draws nothing, and loading waits for drawing
			RenderingServer.force_sync()
		t += get_process_delta_time()
		if t > 0.6:
			note("Loading...")
	world.show_place(zone)
	if zone == "island":
		folk.fill()
	world.set_hour(Settings.saved.hour, true)
	note("")
	for d: Dictionary in ground.j.doors:   # and quietly fetch what is behind its doors
		if d.zone == zone:
			world.ask(d.to.zone)

func grab() -> void:                       # self-tests leave the real mouse alone
	if not Settings.testing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func rest(on: bool) -> void:
	resting = on and walking
	player.on = walking and not on
	if walking and not on:
		grab()

func fade(to: float) -> Signal:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(dark, "modulate:a", to, 0.3)
	return _fade.finished

func note(text: String) -> void:
	_note.text = text

func _signs() -> void:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 18
	for l: Control in [_note, _where, _prompt]:
		l.theme = t
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
	_note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_note.anchor_right = 1.0
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_color_override("font_color", Color("#ffd67a"))
	var back := StyleBoxFlat.new()
	back.bg_color = Color("#211c18d9")
	back.set_corner_radius_all(4)
	back.content_margin_left = 12
	back.content_margin_right = 12
	back.content_margin_top = 5
	back.content_margin_bottom = 5
	_where.add_theme_stylebox_override("normal", back)
	_where.position = Vector2(16, 14)
	_where.visible = false
	_prompt.add_theme_stylebox_override("normal", back)
	_prompt.bbcode_enabled = true
	_prompt.fit_content = true
	_prompt.autowrap_mode = TextServer.AUTOWRAP_OFF
	remove_child(_prompt)
	var beside := HBoxContainer.new()        # to the right of her, never on top of her
	beside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(beside)
	beside.set_anchors_preset(Control.PRESET_CENTER)
	beside.set_anchor_and_offset(SIDE_RIGHT, 0.60, 0.0)
	beside.set_anchor_and_offset(SIDE_LEFT, 0.60, 0.0)
	beside.set_anchor_and_offset(SIDE_BOTTOM, 0.62, 0.0)
	beside.set_anchor_and_offset(SIDE_TOP, 0.62, 0.0)
	beside.add_child(_prompt)
	_prompt.visible = false
	player.area_changed.connect(func(n: String, hiding: int) -> void:
		_where.text = n + ("" if hiding == 0 else "\n%d hiding place%s here" % [hiding, "" if hiding == 1 else "s"])
		_where.reset_size()
		_where.visible = true)
	player.prompt_changed.connect(func(k: String, text: String) -> void:
		_prompt.visible = text != ""
		_prompt.text = "[color=#ffd67a]%s[/color]  %s" % [k, text])

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		menu.turn(not menu.panel.visible)
		return
	if menu.panel.visible:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			menu.turn(false)
		return
	if not walking:
		story.press(e)

# ---------- every frame ----------
func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var show: bool = walking or story.in_hall
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show else SubViewport.UPDATE_DISABLED
	screen.visible = show
	if not show:
		under.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if walking:
		player.tick(dt)
		folk.tick(dt)
		cam.global_transform = player.view(dt)
		cam.fov = player.fov()
		peek.tick(player.yaw - player.hidden_in.yaw if not player.hidden_in.is_empty() else 0.0, Settings.saved.hour)
	elif stage.on:
		stage.tick(dt)
		cam.global_transform = stage.view(dt)
		cam.fov = stage.fov()
	var mirror: bool = world.look.get("mirror", false)
	under.render_target_update_mode = SubViewport.UPDATE_ALWAYS if mirror else SubViewport.UPDATE_DISABLED
	if mirror:
		low.fov = cam.fov
		var b := cam.global_basis
		var m := Vector3(1, -1, 1)
		low.global_transform = Transform3D(Basis(b.x * m * -1.0, b.y * m, b.z * m), cam.global_position * m)
	var focus := (iris.global_position + Vector3(0, 0.8, 0)).lerp(cam.global_position, 0.4) if iris.visible else cam.global_position
	world.ahead = -cam.global_basis.z
	world.tick(dt, cam.global_position, focus)
	_light_people(dt)
	_finish()

func _light_people(dt: float) -> void:
	var base: Vector3 = world.light_near(iris.global_position) + world.lamps_near(iris.global_position + Vector3(0, 1, 0))
	base /= 1.0 + 0.9 * maxf(0.0, base.dot(Vector3(0.3, 0.59, 0.11)) - 0.35)     # eyes adjust: bright sun must not wash faces out
	if stage.on:
		base = base.lerp(Vector3(0.88, 0.90, 0.97), 0.8)     # the story keeps faces evenly lit from shot to shot
	_light = _light.lerp(base, 1.0 - exp(-4.0 * dt))
	var l := maxf(0.02, _light.dot(Vector3(0.3, 0.59, 0.11)))
	# The key light comes from the sun, brought round a little so faces are never fully dark.
	var s: Vector3 = world.sun()
	var way := (s + cam.global_basis.z * 0.55 + Vector3(0, 0.25, 0)).normalized()
	key.look_at_from_position(Vector3.ZERO, -way)
	var tone := (_light / l).lerp(Vector3.ONE, 0.72)
	key.light_color = Color(clampf(tone.x, 0, 2), clampf(tone.y, 0, 2), clampf(tone.z, 0, 2))
	key.light_energy = l * 0.82
	for one in folk.all:
		if one.body.visible:
			var own: Vector3 = folk.light(one, dt)
			one.body.light(own, s, clampf(own.dot(Vector3(0.3, 0.59, 0.11)) * 0.55, 0.0, 0.85))
	world.rays.people = people
	for p in people:
		if p.visible and p in [iris, stage.aero]:
			var floating: bool = p == iris and walking and (player.swim or player.hidden_in.size() > 0)
			p.light(_light, s, clampf(l * 0.55, 0.0, 0.85), not floating)

func _finish() -> void:
	var L: Dictionary = world.look
	blurs[0].get_child(0).material.set_shader_parameter("cut", L.get("cut_glow", 0.9))
	finish.set_shader_parameter("expo", world.expo)
	finish.set_shader_parameter("contrast", L.get("contrast", 1.3))
	var wb: Array = L.get("wb", [1.0, 1.0, 1.0])
	finish.set_shader_parameter("wb", Vector3(wb[0], wb[1], wb[2]))
	finish.set_shader_parameter("leak", L.get("leak", 1.0) * world.mood.leak)
	finish.set_shader_parameter("bloom", L.get("bloom", 1.4))
	finish.set_shader_parameter("flip", L.get("flip", false))
	var c := PackedVector3Array()
	for i in 5:
		c.append(Vector3(world.mood.leaks[i * 3], world.mood.leaks[i * 3 + 1], world.mood.leaks[i * 3 + 2]))
	finish.set_shader_parameter("lc", c)
	# Rays spreading from the sun, or from the bright glass it shines through.
	var s: Vector3 = cam.global_position + world.sun() * 500.0
	var facing := (-cam.global_basis.z).dot(world.sun())
	finish.set_shader_parameter("sun_at", cam.unproject_position(s) / Vector2(view.size) if facing > 0.05 else Vector2(-9, -9))
	finish.set_shader_parameter("sun_k", smoothstep(0.15, 0.7, facing) if world.rays.on and world.look.get("sky", 0.0) > 0.0 else 0.0)
