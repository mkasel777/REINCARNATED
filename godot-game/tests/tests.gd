# Self-tests. Run: Godot --path godot-game -- <test name> [more]. Pictures go to $OUT.
extends Node
var game: Node
var out := OS.get_environment("OUT")

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	call.call_deferred(a[0], a.slice(1))

var _beat := 0.0
func _process(dt: float) -> void:          # a line a second, so a stall shows where it happened
	_beat += dt
	if fmod(_beat, 3.0) < dt: print("  .%d s: busy %s walking %s dark %.2f draw %s waiting %s" % [_beat, game.player.busy, game.walking, game.dark.modulate.a, DisplayServer.window_can_draw(), ["island", "hall"].filter(func(z: String) -> bool: return not game.world.ready_for(z))])
	if dt > 0.25: print("slow frame %.2f s at %.1f, place %s" % [dt, Time.get_ticks_msec() / 1000.0, game.world.place])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func snap(n: String) -> void:
	for i in 5:                            # drawn on purpose: a covered window draws nothing by itself
		await get_tree().process_frame
		RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	img.resize(960, 570, Image.INTERPOLATE_LANCZOS)
	if n.begins_with("zoom"): img = get_viewport().get_texture().get_image()
	img.save_jpg(out + "/" + n + ".jpg", 0.85)

# at zone,x,y,z,yaw,pitch,width[,hour] ...  : fixed views, to set beside the web game's
func at(list: Array) -> void:
	game.menu.open.visible = false
	game.walking = true
	game.story.pause(true)
	game.player.set_script(load("res://tests/still.gd"))
	game.player.game = game
	game._where.visible = false
	for s: String in list:
		var q := s.split(",")
		var n := Array(q.slice(1, 7)).map(func(v: String) -> float: return float(v))
		Settings.saved.hour = q[7] if q.size() > 7 else "day"
		Settings.saved.fov = n[5]
		game.player.at = Transform3D(Basis(Vector3.UP, n[3] - PI / 2) * Basis(Vector3.RIGHT, n[4]), Vector3(n[0], n[2], -n[1]))
		game.iris.visible = false
		await game.open_place(q[0])
		await wait(0.5)
		await snap("gd_" + s.replace(",", "_"))
	get_tree().quit()

# lines from to : plays the story and photographs each line
func scene(a: Array) -> void:
	var st: Node = game.story
	st.jump(int(a[0]))
	for i in range(int(a[0]), int(a[1]) + 1):
		var id: String = st.moments[i].beat.id
		while st.beat.get("id", "") != id:
			if st.phase in ["enter", "wait", "end"]:
				st.advance()
			await get_tree().process_frame
		await wait(1.5)
		await snap("story_%02d" % i)
	get_tree().quit()

# light list-file : before and after pictures of the window light. Each row: name zone hour  camera(x y z)  looks-at(x y z)  width  [who x z turn]...
func light(a: Array) -> void:
	game.menu.open.visible = false
	game.walking = true
	game.story.pause(true)
	game.player.set_script(load("res://tests/still.gd"))
	game.player.game = game
	game._where.visible = false
	game.folk.set_process(false)
	for s: String in FileAccess.get_file_as_string(a[0]).strip_edges().split("\n"):
		var q := s.split(" ", false)
		var n := func(i: int) -> Vector3: return Vector3(float(q[i]), float(q[i + 1]), float(q[i + 2]))
		Settings.saved.hour = q[2]
		Settings.saved.fov = float(q[9])
		game.player.at = Transform3D(Basis(), n.call(3)).looking_at(n.call(6))
		await game.open_place(q[1])
		for p in game.people: p.visible = false
		for i in range(10, q.size(), 4):
			var p: Node3D = game.iris if q[i] == "IRIS" else _extra(q[i])
			p.visible = true
			var up: float = game.ground.height(q[1], float(q[i + 1]), -float(q[i + 2]), float(q[4]) - 1.4)
			p.global_position = Vector3(float(q[i + 1]), up, float(q[i + 2]))
			p.rotation.y = deg_to_rad(float(q[i + 3]))
			p.ground_y = up
			if p != game.iris:
				var own: Vector3 = game.world.light_near(p.global_position)
				p.light(own / (1.0 + 0.9 * maxf(0.0, own.dot(Vector3(0.3, 0.59, 0.11)) - 0.35)), game.world.sun(), 0.4)
		await wait(1.6)
		for on: bool in ([false, true] if a.size() < 2 else [true]):
			game.world.rays.on = on
			var id: RID = game.view.get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(id, true)
			var ms := []
			for i in 6:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
				ms.append(RenderingServer.viewport_get_measured_render_time_gpu(id))
			ms.sort()
			print("GPU ", q[0], " ", "after " if on else "before ", "best %.1f  middle %.1f ms" % [ms[1], ms[3]])
			await snap("zoom_%s_%s" % [q[0], "after" if on else "before"])
	get_tree().quit()

# film list-file : pictures for a video, 30 a second however slow the computer is (run with --fixed-fps 30).
# Each row: name zone hour  camera from(x y z) to(x y z)  looks from(x y z) to(x y z)  width seconds  [who x z  x2 z2]
func film(a: Array) -> void:
	game.menu.open.visible = false
	game.walking = true
	game.story.pause(true)
	game.player.set_script(load("res://tests/still.gd"))
	game.player.game = game
	game._where.visible = false
	game.folk.set_process(false)
	var made := 0
	for s: String in FileAccess.get_file_as_string(a[0]).strip_edges().split("\n"):
		var q := s.split(" ", false)
		var n := func(i: int) -> Vector3: return Vector3(float(q[i]), float(q[i + 1]), float(q[i + 2]))
		Settings.saved.hour = q[2]
		Settings.saved.fov = float(q[15])
		game.player.at = Transform3D(Basis(), n.call(3)).looking_at(n.call(9))
		await game.open_place(q[1])
		for p in game.people: p.visible = false
		var who: Node3D = null
		var from := Vector3.ZERO
		var to := Vector3.ZERO
		if q.size() > 17:
			who = game.iris if q[17] == "IRIS" else _extra(q[17])
			who.visible = true
			from = Vector3(float(q[18]), 0, float(q[19]))
			to = Vector3(float(q[20]), 0, float(q[21]))
			if from != to: who.rotation.y = atan2(to.x - from.x, to.z - from.z)
			elif q.size() > 22: who.rotation.y = deg_to_rad(float(q[22]))
		RenderingServer.render_loop_enabled = false      # drawn by hand, one thirtieth of a second at a time
		var count := int(float(q[16]) * 30.0)
		DirAccess.make_dir_recursive_absolute(out + "/film")
		for i in range(-40, count):                      # a little run-up, so everything has settled
			var t := clampf(float(i) / count, 0.0, 1.0)
			var e := t * t * (3.0 - 2.0 * t)
			game.player.at = Transform3D(Basis(), n.call(3).lerp(n.call(6), e)).looking_at(n.call(9).lerp(n.call(12), e))
			if who:
				var p := from.lerp(to, float(i) / count)
				p.y = game.ground.height(q[1], p.x, -p.z, float(q[4]) - 1.4)
				who.global_position = p
				who.ground_y = p.y
				who.speed = from.distance_to(to) / float(q[16])
			await get_tree().process_frame
			RenderingServer.force_draw(false, 1.0 / 30.0)
			if i >= 0:
				get_viewport().get_texture().get_image().save_jpg("%s/film/%s_%04d.jpg" % [out, q[0], i], 0.95)
				made += 1
		RenderingServer.render_loop_enabled = true
	print("FILMED ", made)
	get_tree().quit()

# cost list-file : what each part of the window light costs the graphics chip, taken in turns so other programs' work evens out
func cost(a: Array) -> void:
	game.menu.open.visible = false
	game.walking = true
	game.story.pause(true)
	game.player.set_script(load("res://tests/still.gd"))
	game.player.game = game
	game.folk.set_process(false)
	var q := FileAccess.get_file_as_string(a[0]).strip_edges().split("\n")[0].split(" ", false)
	game.player.at = Transform3D(Basis(), Vector3(float(q[3]), float(q[4]), float(q[5]))).looking_at(Vector3(float(q[6]), float(q[7]), float(q[8])))
	await game.open_place(q[1])
	var id: RID = game.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	var got := {"none": [], "beams": [], "surfaces": [], "dust": [], "all": []}
	for round_ in 14:
		for what: String in got:
			game.world.rays.on = what != "none"
			for p: String in game.world.rays.parts_on: game.world.rays.parts_on[p] = what in [p, "all"]
			for i in 4:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
				if i == 3: got[what].append(RenderingServer.viewport_get_measured_render_time_gpu(id))
	for what: String in got:
		got[what].sort()
		print("COST %-9s best %.1f  low quarter %.1f  middle %.1f ms" % [what, got[what][0], got[what][3], got[what][7]])
	get_tree().quit()

func _extra(who: String) -> Node3D:
	for p in game.people:
		if p.who == who: return p
	return game.add_person(who)

func press(k: Key, on: bool) -> void:
	game.player.test_keys[k] = on

func into(place: Dictionary) -> void:
	game.player.arrive(place)
	await game.open_place(place.zone)
	await wait(0.4)

func begin_walk() -> void:
	game.menu.open.visible = false
	await game.to_walk("Pier")
	await wait(0.6)

# Everything her body does, photographed, with speeds.
func moves(_a: Array) -> void:
	var p: Node = game.player
	await begin_walk()
	await snap("mv_0stand")
	for q: Array in [["1walk", KEY_W, false], ["2run", KEY_SHIFT, true], ["3crouch", KEY_C, true]]:
		await into(game.ground.j.start)
		press(KEY_W, true)
		if q[2]: press(q[1], true)
		await wait(0.8)
		var from := Vector2(p.x, p.y)
		var t := Time.get_ticks_usec()
		await wait(0.6)
		print("%s %.2f m/s, frames %d, stride %.2f, playback %.2f" % [q[0], from.distance_to(Vector2(p.x, p.y)) / ((Time.get_ticks_usec() - t) / 1e6), Engine.get_frames_per_second(), game.iris.limbs.stride, game.iris._anim.speed_scale])
		await snap("mv_" + q[0])
		await wait(0.17)
		await snap("mv_" + q[0] + "b")
		press(KEY_W, false)
		if q[2]: press(q[1], false)
	p.hop()
	await wait(0.3)
	await snap("mv_4jump")
	get_tree().quit()

func swims(_a: Array) -> void:
	var p: Node = game.player
	await begin_walk()
	var pool: Dictionary = game.ground.j.places.filter(func(d: Dictionary) -> bool: return d.name == "Pool")[0]
	await into(pool)
	press(KEY_W, true)
	var t := 0.0
	while not p.swim and t < 6.0:
		await wait(0.1)
		t += 0.1
		if game.ground.in_pool(p.zone, p.x, p.y, 1.0): p.hop()
	print("swimming ", p.swim, " after ", t)
	await wait(1.2)
	await snap("mv_5swim")
	get_tree().quit()

func rests(_a: Array) -> void:
	var p: Node = game.player
	await begin_walk()
	print("light ", game._light)
	for kind in ["sit", "lie", "stand"]:
		for q: Dictionary in game.ground.j.seats:
			if q.kind == kind:
				await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
				p.seated(q)
				await wait(1.5)
				await wait(0.5)
				await snap("mv_6" + kind)
				print(kind, " ", q.zone, " ", q.label)
				break
	var h: Dictionary = game.ground.j.hides[0]
	await into({"zone": h.zone, "x": h.x, "y": h.y, "h": h.h, "yaw": h.yaw})
	await snap("mv_7spot")
	p.target = {"spot": h}
	await p.use()
	await wait(0.6)
	await snap("mv_7hidden")
	get_tree().quit()

# Close look at both numbered hands
func zoom(_a: Array) -> void:
	for q: Array in [[43, "aero", "LeftHand", Vector3(0.05, 0.1, 0.36)], [33, "iris", "RightHand", Vector3(0.36, 0.12, 0.1)]]:
		game.story.jump(q[0])
		await wait(3.5)
		var p: Node3D = game.stage[q[1]]
		var s: Skeleton3D = p._bones
		var h: Vector3 = p.find_children("*", "Label3D", true, false)[0].global_position
		game.stage._cut({"p": h + p.global_basis.orthonormalized() * (Vector3(0, 0.02, 0.34) if q[1] == "aero" else Vector3(-0.34, 0.12, 0.1)), "to": h, "fov": 40.0})
		await wait(0.4)
		await snap("zoom_" + q[1])
	get_tree().quit()

func options(_a: Array) -> void:
	await wait(1.0)
	game.menu.turn(true)
	for n: String in game.menu.pages:
		game.menu.show_page(n)
		await wait(0.3)
		await snap("opt_" + n.replace(" ", ""))
	game.menu.turn(false)
	await wait(3.0)
	await snap("opt_intro")
	get_tree().quit()

# Every door, hiding place and seat. No pictures needed: run with --headless.
func tour(_a: Array) -> void:
	var p: Node = game.player
	var g: RefCounted = game.ground
	Engine.max_fps = 0
	var bad := []
	p.on = true
	game.walking = true
	game.story.pause(true)
	game.stage.leave()
	for d: Dictionary in g.j.doors:
		_put(p, {"zone": d.zone, "x": d.x, "y": d.y, "h": d.get("h", 0.0), "yaw": 0.0})
		p.target = p._find()
		var found: bool = p.target.has("door")
		p.arrive(d.to)
		if not found: bad.append("door not offered: %s in %s" % [d.label, d.zone])
		if g.blocked(p.zone, p.x, p.y, p.h): bad.append("stuck after %s from %s" % [d.label, d.zone])
		var from := Vector2(p.x, p.y)
		var far := 0.0
		for a in 8:
			p.arrive(d.to)
			p.yaw += a * PI / 4
			p.test_keys = {KEY_W: true}
			for i in 40: p._move(0.03)
			far = maxf(far, from.distance_to(Vector2(p.x, p.y)))
		p.test_keys = {}
		if far < 1.0: bad.append("cannot walk away from %s (%.1f m)" % [d.label, far])
	print("doors ", g.j.doors.size())
	for k in ["hides", "seats"]:
		for q: Dictionary in g.j[k]:
			var best := false
			for a in 8:             # from any side she can stand on
				var r: float = 0.5 if k == "hides" else minf(q.reach, 0.8) * 0.9
				_put(p, {"zone": q.zone, "x": q.x + cos(a * PI / 4) * r, "y": q.y + sin(a * PI / 4) * r, "h": q.h, "yaw": a * PI / 4 + PI})
				var t: Dictionary = p._find()
				if t.get("spot", t.get("seat", {})) == q: best = true
			if not best: bad.append("%s not offered: %s %s" % [k, q.zone, q.get("name", q.get("label", ""))])
			if k == "hides" and q.view != "none" and not ResourceLoader.exists(game.peek.file(q)): bad.append("no cover: " + q.name)
		print(k, " ", g.j[k].size())
	print("problems ", bad.size())
	for b in bad: print("  ", b)
	get_tree().quit()

# Plays the whole story once for every choice, printing each line as shown.
func read(a: Array) -> void:
	Settings.saved.speed = "instant"
	var st: Node = game.story
	var turn := int(a[0])
	Engine.time_scale = 6.0
	st.beat_started.connect(func() -> void:
		if st.beat.kind == "silence" or st.beat.kind == "wake": return
		print("> ", st.beat.get("who", ""), "|", st.beat.get("how", ""), "|", st.beat.get("text", st.beat.kind)))
	st.restart()
	while true:
		await get_tree().process_frame
		if st.phase == "choose":
			print("? ", st.beat.options.map(func(o: Dictionary) -> String: return o.label))
			st.choose(turn % st.beat.options.size())
		elif st.phase in ["enter", "wait"] or (st.phase == "end" and not st.queue.is_empty()):
			st.advance()
		elif st.phase == "end":
			print("END choices ", st.state, " morality ", st.morality)
			get_tree().quit()
			return

# Frame time in the heaviest places, at full size, without waiting for the screen.
func pace(_a: Array) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await begin_walk()
	for n in ["Pier", "Garden", "Fountain court", "Park", "Hedge maze", "Town hall", "Dorms", "Food court"]:
		for q: Dictionary in game.ground.j.places + [game.ground.j.start.merged({"name": "Start"})]:
			if q.name == n:
				await into(q)
		await wait(0.6)
		var all: Array[SubViewport] = [game.view, game.under]
		for v in all: RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)
		var gpu := 0.0
		var cpu := 0.0
		for i in 50:
			await get_tree().process_frame
			RenderingServer.force_draw(true)
			if i >= 20:
				for v in all:
					gpu += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid()) / 30.0
					cpu += RenderingServer.viewport_get_measured_render_time_cpu(v.get_viewport_rid()) / 30.0
		var t := Time.get_ticks_usec()
		game.world._plants_near(game.world._drawn, game.cam.global_position, game.world.ahead)
		print("   picking plants %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
		await snap("pace_" + n)
		print("%s: graphics %.1f ms, processor %.1f ms, triangles %d k" % [n, gpu, cpu, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	get_tree().quit()

# Her stride from the side.
func side(_a: Array) -> void:
	await begin_walk()
	for fast in [false, true]:
		await into({"zone": "island", "x": -4.0, "y": -100.0, "h": 0.2, "yaw": PI / 2})
		game.player.pitch = 0.0
		press(KEY_D, true)
		press(KEY_SHIFT, fast)
		await wait(0.45)
		for i in 4:
			await snap("side_%s%d" % ["run" if fast else "walk", i])
			await wait(0.02)
		press(KEY_D, false)
	get_tree().quit()

func _put(p: Node, t: Dictionary) -> void:      # exactly there, without the step in
	p.arrive(t)
	p.x = t.x
	p.y = t.y
	p.h = game.ground.height(t.zone, t.x, t.y, t.h + 0.1)

# Are the sounds really there? Loudest level on each channel, with the speakers muted.
func noise(_a: Array) -> void:
	AudioServer.set_bus_mute(0, true)
	var most := {}
	var hear := func(secs: float) -> Dictionary:
		most = {}
		for i in int(secs / 0.03):
			await wait(0.03)
			for b in AudioServer.bus_count:
				var n := AudioServer.get_bus_name(b)
				most[n] = maxf(most.get(n, -200.0), AudioServer.get_bus_peak_volume_left_db(b, 0))
		for n in most: most[n] = roundi(most[n])
		return most
	print("quiet  ", await hear.call(0.5))
	game.story.jump(26)
	print("voice  ", await hear.call(2.5))
	game.story.jump(game.story.moments.find_custom(func(m: Dictionary) -> bool: return m.beat.kind == "steps"))
	print("steps  ", await hear.call(4.0))
	await begin_walk()
	press(KEY_W, true)
	print("walk   ", await hear.call(2.0))
	press(KEY_SHIFT, true)
	print("run    ", await hear.call(1.5))
	press(KEY_W, false)
	game.sounds.effect("splash", 1.0)
	print("splash ", await hear.call(1.0))
	get_tree().quit()

# Real key presses, sent the way the system sends them.
func tap(k: Key, secs := 0.05) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await wait(secs)

func click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.05)

func keys(_a: Array) -> void:
	var p: Node = game.player
	var st: Node = game.story
	var ok := func(what: String, good: bool) -> void: print("ok   " if good else "FAIL ", what)
	await wait(1.6)
	var first: String = st.beat.text
	await tap(KEY_SPACE)
	await wait(0.1)
	await tap(KEY_ENTER)
	await wait(1.1)
	ok.call("space and enter move the story on", st.beat.text != first)
	st.jump(9)
	while st.phase != "choose":
		if st.phase == "enter": st.advance()
		await wait(0.05)
	await tap(KEY_RIGHT)
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	ok.call("arrows and enter choose", st.state.size() == 1 and st.state.values()[0] == st.moments[9].beat.options[1].id)
	st.jump(9)
	while st.phase != "choose":
		if st.phase == "enter": st.advance()
		await wait(0.05)
	await click((st.buttons[0].hit as Rect2).get_center() * 2.0)
	ok.call("click chooses", st.state.values()[0] == st.moments[9].beat.options[0].id)
	await tap(KEY_ESCAPE)
	ok.call("esc opens options", game.menu.panel.visible)
	await tap(KEY_ESCAPE)
	ok.call("esc closes options", not game.menu.panel.visible)
	await click(game.menu.open.get_global_rect().get_center())
	ok.call("options button", game.menu.panel.visible)
	await click(Vector2(200, 400))
	ok.call("click outside closes", not game.menu.panel.visible)
	while st.phase != "wait":
		await wait(0.1)
	var where: String = st.beat.id
	await game.to_walk("Pier")
	await wait(0.5)
	var y: float = p.y
	await tap(KEY_W, 0.5)
	ok.call("W walks", p.y > y + 0.5)
	await tap(KEY_SPACE)
	ok.call("space jumps", not is_nan(p.air))
	await wait(1.0)
	await tap(KEY_T)
	ok.call("T changes time", Settings.saved.hour == "dusk")
	p.x = 0.0
	p.y = game.ground.j.doors.filter(func(d: Dictionary) -> bool: return d.zone == "island" and d.to.zone == "hall")[0].y - 1.2
	p.body = PI / 2
	await wait(0.2)
	await tap(KEY_E)
	await wait(3.0)
	ok.call("E goes through the door", p.zone == "hall" and not p.busy)
	await tap(KEY_ESCAPE)
	y = p.y
	await tap(KEY_W, 0.4)
	ok.call("she waits while options is open", absf(p.y - y) < 0.01)
	await tap(KEY_ESCAPE)
	game.to_story()
	await wait(0.3)
	ok.call("story is where it was left", st.beat.id == where and st.visible)
	if st.beat.id != where: print(where, " ", st.beat)
	get_tree().quit()

# Opens the island right after starting, then every other place. Prints how long each took.
func loads(_a: Array) -> void:
	print("can_draw ", DisplayServer.window_can_draw())
	for z in ["island", "dorm", "row", "theatre", "dining", "hall", "bed0", "shack", "kitchen", "cellar", "tunnelA", "tunnelB"]:
		var t := Time.get_ticks_msec()
		game.world.ask(z)
		while not game.world.ready_for(z):
			await get_tree().process_frame
			if Time.get_ticks_msec() - t > 9000:
				print("STUCK %s can_draw %s focused %s" % [z, DisplayServer.window_can_draw(), DisplayServer.window_is_focused()])
				get_tree().quit()
				return
		var mid := Time.get_ticks_msec()
		game.world.show_place(z)
		print("%s %d+%d ms" % [z, mid - t, Time.get_ticks_msec() - mid])
	get_tree().quit()

# Loading while the window is put away, then brought back.
func covered(a: Array) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	await wait(1.5)
	print("can_draw ", DisplayServer.window_can_draw())
	var t := Time.get_ticks_msec()
	var done := [false]
	var go := func() -> void:
		await game.to_walk("Pier")
		done[0] = true
	go.call()
	while not done[0] and Time.get_ticks_msec() - t < 6000: await get_tree().process_frame
	print("while away: ", "arrived" if done[0] else "still waiting", " ", Time.get_ticks_msec() - t)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	while not done[0] and Time.get_ticks_msec() - t < 14000: await get_tree().process_frame
	print("back: ", "arrived" if done[0] else "STUCK", " ", Time.get_ticks_msec() - t)
	get_tree().quit()

func sit(_a: Array) -> void:       # only stays in front of another window
	await wait(20.0)
	get_tree().quit()

# First start: how long each step takes on a clock on the wall, and the longest freeze in it.
func first(_a: Array) -> void:
	var st: Node = game.story
	var gap := [0.0, Time.get_ticks_msec()]
	get_tree().process_frame.connect(func() -> void:
		var n := Time.get_ticks_msec()
		gap[0] = maxf(gap[0], n - gap[1])
		gap[1] = n)
	var say := func(what: String) -> void:
		print("%5.1f s  %s  (longest freeze %.1f s)" % [Time.get_ticks_msec() / 1000.0, what, gap[0] / 1000.0])
		gap[0] = 0.0
	say.call("started")
	while not game.world.ready_for("hall"): await get_tree().process_frame
	say.call("hall loaded")
	st.jump(26)
	while not st.in_hall: await get_tree().process_frame
	await wait(1.0)
	await snap("first_hall")
	say.call("hall drawn")
	await game.to_walk("Pier")
	await wait(1.0)
	await snap("first_pier")
	say.call("island drawn")
	for n in ["Garden", "Dorms", "Theatre", "Pool"]:
		await game.to_walk(n)
		await wait(0.5)
		await snap("first_" + n)
		say.call(n)
	get_tree().quit()

# When each foot sound plays while walking and running: steps a minute and how even they are.
func beat(_a: Array) -> void:
	for who in ["IRIS", "AERO"]:
		var q: Node3D = game.iris if who == "IRIS" else game.add_person("AERO")
		for c: String in q._feet:
			print(c, " length %.2f left %s right %s" % [q._anim.get_animation(c).length, q._feet[c][0].map(func(x: float) -> String: return "%.2f" % x), q._feet[c][1].map(func(x: float) -> String: return "%.2f" % x)])
	await begin_walk()
	var at := []
	game.iris.stepped.connect(func(f: int) -> void: at.append([Time.get_ticks_usec() / 1e6, f]))
	for k in ["walk", "run", "sneak"]:
		await into(game.ground.j.start)
		press(KEY_W, true)
		press(KEY_SHIFT, k == "run")
		press(KEY_C, k == "sneak")
		await wait(0.7)
		at.clear()
		await wait(3.0)
		var gaps := []
		var same := 0
		for i in range(1, at.size()):
			gaps.append(roundi((at[i][0] - at[i - 1][0]) * 1000))
			same += int(at[i][1] == at[i - 1][1])
		var mean: float = gaps.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / maxf(1, gaps.size())
		print("%s: %d steps a minute, %.2f m each, same foot twice %d, gaps %s" % [k, 60000.0 / mean, game.player.pace.length() * mean / 1000.0, same, gaps])
		press(KEY_W, false)
	get_tree().quit()

# Pinching, sliding two fingers and the wheel, then the picture at each distance.
func near(_a: Array) -> void:
	var p: Node = game.player
	await begin_walk()
	var send := func(what: String, e: InputEvent, times: int) -> void:
		var was: float = p.zoom
		for i in times:
			get_viewport().push_input(e.duplicate())
			await get_tree().process_frame
		await wait(0.7)
		print("%s: %.2f to %.2f, view at %.2f" % [what, was, p.zoom, p._room])
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.05
	await send.call("pinch apart", pinch, 10)
	pinch.factor = 0.95
	await send.call("pinch together", pinch, 30)
	await snap("near_far")
	var slide := InputEventPanGesture.new()
	slide.delta = Vector2(0, -1)
	await send.call("slide", slide, 20)
	var wheel := InputEventMouseButton.new()
	wheel.device = 77
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	await send.call("wheel back", wheel, 5)
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	await send.call("wheel in", wheel, 40)
	await snap("near_back")
	p.yaw += PI
	p.pitch = -0.02
	await wait(0.6)
	await snap("near_face")
	p.zoom = 1.6
	await wait(0.8)
	await snap("near_bust")
	p.zoom = 3.0
	get_tree().quit()

# The picture at the very moment each foot sounds, from the side.
func land(_a: Array) -> void:
	await begin_walk()
	for k in ["walk", "run", "sneak"]:
		await into(game.ground.j.start)
		press(KEY_W, true)
		press(KEY_SHIFT, k == "run")
		press(KEY_C, k == "sneak")
		await wait(1.0)
		game.player.yaw += 0.0
		for i in 3:
			await game.iris.stepped
			var s: Skeleton3D = game.iris._bones
			var y := func(b: String) -> String: return "%.2f" % s.get_bone_global_pose(s.find_bone(b)).origin.y
			var z := func(b: String) -> String: return "%.2f" % s.get_bone_global_pose(s.find_bone(b)).origin.z
			print(k, " heels ", y.call("LeftFoot"), " ", y.call("RightFoot"), " toes ", y.call("LeftToeBase"), " ", y.call("RightToeBase"), " ahead ", z.call("LeftFoot"), " ", z.call("RightFoot"))
			var c: Camera3D = game.cam
			game.set_process(false)
			game.iris._anim.pause()
			game.iris.set_process(false)
			var at: Vector3 = game.iris.global_position
			c.global_transform = Transform3D(Basis(), at + Vector3(2.6, 0.9, 0)).looking_at(at + Vector3(0, 0.85, 0))
			await snap("land_%s%d" % [k, i])
			game.iris.set_process(true)
			game.iris._anim.play()
			game.set_process(true)
		press(KEY_W, false)
	get_tree().quit()

func path(_a: Array) -> void:
	var q: Node3D = game.iris
	var s: Skeleton3D = q._bones
	for c in ["Iris_walk", "Iris_run"]:
		q._anim.play(c)
		var out := ""
		for i in 40:
			q._anim.seek(1.2 / 40 * i, true)
			var f := s.get_bone_global_pose(s.find_bone("LeftFoot")).origin
			var hip := s.get_bone_global_pose(s.find_bone("Hips")).origin
			out += "%.2f: z%+.2f heel %.2f toe %.2f hip %.2f\n" % [1.2 / 40 * i, f.z - hip.z, f.y, s.get_bone_global_pose(s.find_bone("LeftToeBase")).origin.y, hip.y]
		print(c, "\n", out)
	get_tree().quit()

# The view behind her just inside every door.
func rooms(_a: Array) -> void:
	await begin_walk()
	var done := {}
	var n := 0
	for d: Dictionary in game.ground.j.doors:
		if done.has(d.to.zone + d.label): continue
		done[d.to.zone + d.label] = true
		await into(d.to)
		await wait(0.35)
		print("%02d %s: %s, view %.2f m behind" % [n, d.to.zone, d.label, game.player._room])
		await snap("room_%02d" % n)
		n += 1
		if n >= 24: break
	get_tree().quit()

# Every kind of chair: how much room the view has once she sits.
func chairs(_a: Array) -> void:
	var p: Node = game.player
	await begin_walk()
	var tight := 0
	var n := 0
	for q: Dictionary in game.ground.j.seats:
		if q.kind != "sit" or n % 6: 
			n += int(q.kind == "sit")
			continue
		n += 1
		p.zone = q.zone
		p.arrive({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
		p.seated(q)
		p._room = 3.0
		for i in 3: await get_tree().process_frame
		if p._room < 1.2:
			tight += 1
			print("tight ", q.zone, " %.2f" % p._room)
	print("chairs ", n, " tight ", tight)
	get_tree().quit()

# June and Esme: speeds at which their feet stay planted, then a minute of their lives at speed.
func others(_a: Array) -> void:
	await begin_walk()
	for who in ["IRIS", "JUNE", "ESME"]:
		var q: Node3D = game.iris if who == "IRIS" else game.folk.all[0 if who == "JUNE" else 1].body
		var out: String = who
		for c: String in q._feet:
			q._anim.play(c)
			var len_: float = q._anim.get_animation(c).length
			var was := [0.0, 0.0]
			var sp := []
			for i in 200:
				q._anim.seek(len_ * i / 200.0, true)
				var o := []
				for b in ["LeftToeBase", "RightToeBase"]: o.append(q._bones.get_bone_global_pose(q._bones.find_bone(b)).origin)
				var k := 0 if o[0].y < o[1].y else 1
				if i: sp.append((was[k] - o[k].z) / len_ * 200.0)
				was = [o[0].z, o[1].z]
			sp.sort()
			out += "  %s %.2f m/s, steps %s" % [c, sp[100], q._feet[c].map(func(l: Array) -> int: return l.size())]
		q._anim.play(q._clip)
		print(out)
	for one in game.folk.all:
		var from: Vector2 = one.at
		var far := 0.0
		var moved := 0.0
		var did := {}
		var bad := 0
		var was: Vector2 = one.at
		var stay := false
		for i in 60 * 180:           # three minutes of game time
			one.hello = 9.0
			game.folk._live(one, one.body, Vector2(0, -103), 99.0, 1.0 / 60)
			if one.body.special != "":
				did[one.body.special] = did.get(one.body.special, 0) + 1
				if did[one.body.special] % 300 == 0: one.body.special = ""
			moved += was.distance_to(one.at)
			was = one.at
			far = maxf(far, from.distance_to(one.at))
			bad += int(game.ground.blocked("island", one.at.x, one.at.y, one.h) or game.ground.in_pool("island", one.at.x, one.at.y))
		print("%s: home %s, starts %.1f %.1f, walked %.0f m, up to %.0f m off, gestures %s, frames inside something %d" % [one.who, one.life.home, from.x, from.y, moved, far, did.keys(), bad])
	get_tree().quit()

# Pictures of both: walking, each gesture, meeting Iris, being run up to, and the frame rate.
func meet(a: Array) -> void:
	await begin_walk()
	var p: Node = game.player
	var one: Dictionary = game.folk.all[int(a[0])]
	var n: String = one.who.to_lower()
	var c: Camera3D = game.cam
	var shot := func(what: String, turn: float, far: float, up: float) -> void:
		game.set_process(false)
		var at: Vector3 = one.body.global_position + Vector3(0, up, 0)
		for k in 12:                                   # from wherever nothing is in between
			var w: float = one.way + turn + k * 0.5
			var eye := at + Vector3(cos(w), 0.1, -sin(w)) * far
			if game.ground.clear_way("island", at, eye) > far * 0.97 or k == 11:
				c.look_at_from_position(eye, at)
				break
		c.fov = 45.0
		game.world.tick(0.016, c.global_position, at)
		await snap("folk_%s_%s" % [n, what])
		game.set_process(true)
	var by := func(d: float) -> void:
		for k in 24:
			var at: Vector2 = one.at + Vector2.from_angle(one.way + (k + 1) / 2 * (1 if k % 2 else -1) * 0.26) * d
			if not game.ground.blocked("island", at.x, at.y, one.h):
				p.x = at.x
				p.y = at.y
				break
		p.h = one.h
		p.yaw = (one.at - Vector2(p.x, p.y)).angle()
		p.body = p.yaw
	one.hello = 99.0
	by.call(9.0)
	one.wait = 0.0
	await wait(1.7)
	print(n, " walking %.2f m/s, fps %d, at %s, stairs h %.2f" % [one.body.speed, Engine.get_frames_per_second(), one.at, one.h])
	await shot.call("walk", 1.2, 3.6, 0.85)
	one.goal = null
	one.wait = 60.0
	for g: String in one.life.habits + ([one.life.fright] if one.life.fright else []):
		one.body.special = g
		await wait(2.4)
		await shot.call(g, 0.3, 3.6, 0.85)
		await wait(3.2)
	one.hello = 0.0
	by.call(2.4)
	await wait(2.2)
	print(n, " greets: ", one.body.special)
	await shot.call("meet", 1.5, 4.2, 0.85)
	await wait(3.5)
	await shot.call("face", 0.0, 1.1, one.body.head().y - one.body.global_position.y)
	var from := Vector2(p.x, p.y)                      # Iris walks straight at her
	press(KEY_W, true)
	await wait(1.8)
	press(KEY_W, false)
	print("stopped %.2f m from her" % one.at.distance_to(Vector2(p.x, p.y)))
	get_tree().quit()

func away(_a: Array) -> void:          # the Options switch takes them off the island, and they never show in the story
	await begin_walk()
	var one: Dictionary = game.folk.all[0]
	await into({"zone": "island", "x": one.at.x + 4, "y": one.at.y, "h": one.h, "yaw": PI})
	print("on: ", one.body.visible)
	Settings.saved.others = false
	await wait(0.2)
	print("off: ", one.body.visible, ", blocks ", game.folk.blocks("island", one.at.x, one.at.y, one.at + Vector2(1, 0)) and Settings.saved.others)
	Settings.saved.others = true
	await wait(0.2)
	game.to_story()
	await wait(0.2)
	print("story: ", one.body.visible)
	get_tree().quit()

# V: out of her eyes and back, doing everything she can do.
func eyes(_a: Array) -> void:
	await begin_walk()
	var p: Node = game.player
	var c: Camera3D = game.cam
	var say := func(what: String) -> void:
		print("%s: eyes %.2f m up, %.2f m from her middle, seen by view %s, by mirror %s" % [what, c.global_position.y - p.h, Vector2(c.global_position.x - p.x, -c.global_position.z - p.y).length(), game.iris._mesh.layers & c.cull_mask != 0, game.iris._mesh.layers & game.low.cull_mask != 0])
	say.call("behind")
	tap(KEY_V)
	await wait(0.4)
	print("V on: ", Settings.saved.eyes)
	say.call("standing")
	await snap("eye_stand")
	press(KEY_W, true)
	await wait(1.0)
	var lo := 9.0
	var hi := 0.0
	for i in 90:
		await get_tree().process_frame
		lo = minf(lo, c.global_position.y - p._y)
		hi = maxf(hi, c.global_position.y - p._y)
	print("walk %.2f m/s, head moves %.1f cm" % [p.pace.length(), (hi - lo) * 100])
	press(KEY_W, false)
	press(KEY_C, true)
	await wait(0.6)
	say.call("crouched")
	press(KEY_C, false)
	p._look(-9.0)
	await wait(0.3)
	await snap("eye_down")
	for kind in ["sit", "lie", "stand"]:
		for q: Dictionary in game.ground.j.seats:
			if q.kind == kind:
				await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
				p.seated(q)
				await wait(1.0)
				say.call(kind)
				await snap("eye_" + kind)
				if kind == "lie":
					tap(KEY_V)
					await wait(0.8)
					say.call("lie from outside")
					await snap("eye_lie_out")
					tap(KEY_V)
					await wait(0.3)
				break
	p.rise()
	var one: Dictionary = game.folk.all[0]
	await into({"zone": "island", "x": one.at.x + 2.2, "y": one.at.y, "h": one.h, "yaw": PI})
	p.yaw = (one.at - Vector2(p.x, p.y)).angle()
	await wait(1.5)
	await snap("eye_june")
	await into({"zone": "island", "x": -128.0, "y": 1.0, "h": 0.0, "yaw": PI / 2})
	await wait(2.5)
	say.call("swimming " + str(p.swim))
	await snap("eye_swim")
	tap(KEY_V)
	await wait(0.6)
	print("V off: ", Settings.saved.eyes)
	say.call("behind")
	tap(KEY_V)
	await wait(0.2)
	game.to_story()
	await wait(0.2)
	say.call("story")
	get_tree().quit()

# Calls both to Iris at every door, hiding place and seat, and at random spots, stairs included.
func called(_a: Array) -> void:
	await begin_walk()
	var p: Node = game.player
	var g: RefCounted = game.ground
	var spots := []
	for d: Dictionary in g.j.doors: spots.append([d.to, "door " + d.label])
	for q: Dictionary in g.j.hides: spots.append([q, "hide " + q.name])
	for i in range(0, g.j.seats.size(), 5): spots.append([g.j.seats[i], "seat " + g.j.seats[i].label])
	var stairs := 0
	var tries := 0
	while stairs < 60 and tries < 60000:             # raised ground, next to a drop or a step
		tries += 1
		var x := randf_range(-150, 150)
		var y := randf_range(-60, 95)
		var h: float = g.height("island", x, y, 3.0)
		if h > 0.25 and not g.blocked("island", x, y, h) and absf(g.height("island", x + 0.6, y, h) - h) > 0.1:
			stairs += 1
			spots.append([{"zone": "island", "x": x, "y": y, "h": h, "yaw": randf() * TAU}, "step"])
	var none := {}
	var bad := 0
	var most := 0.0
	for s: Array in spots:
		var t: Dictionary = s[0]
		p.zone = t.zone
		p.x = t.x
		p.y = t.y
		p.h = g.height(t.zone, t.x, t.y, t.get("h", 0.0) + 0.1)
		p.yaw = t.yaw
		if g.blocked(t.zone, p.x, p.y, p.h):             # a seat's own spot can be inside the chair: stand where one can
			for i in 60:
				var q := Vector2(t.x, t.y) + Vector2.from_angle(i * 0.7) * (0.2 + i * 0.02)
				if not g.blocked(t.zone, q.x, q.y, p.h):
					p.x = q.x
					p.y = q.y
					break
		p.seat = {}
		p.hidden_in = {}
		p.swim = false
		p.air = NAN
		p.vz = 0.0
		for who in ["JUNE", "ESME"]:
			var why: String = game.folk.call_over(who)
			if why != "":
				none[s[1]] = none.get(s[1], 0) + 1
				if none[s[1]] < 3: print("none ", s[1], " ", t.zone, " %.1f %.1f %.2f %s" % [p.x, p.y, p.h, g.blocked(t.zone, p.x, p.y, p.h)])
				continue
			var one: Dictionary = game.folk.all[0 if who == "JUNE" else 1]
			var d: float = one.at.distance_to(Vector2(p.x, p.y))
			most = maxf(most, d)
			if one.zone != p.zone or g.blocked(p.zone, one.at.x, one.at.y, one.h) or d < 0.7 or absf(one.h - p.h) > 1.3 or cos(one.way - (Vector2(p.x, p.y) - one.at).angle()) < 0.99:
				bad += 1
				print("BAD ", s[1], " ", who, " ", one.at, " ", one.h, " iris ", p.h)
		if game.folk.all[0].at.distance_to(game.folk.all[1].at) < 0.7 and game.folk.all[0].zone == game.folk.all[1].zone and none.get(s[1], 0) == 0:
			bad += 1
			print("BAD together ", s[1])
	print("called at %d places (%d on steps): bad %d, furthest %.1f m, no room %s" % [spots.size(), stairs, bad, most, none])
	get_tree().quit()

func call_pictures(_a: Array) -> void:
	await begin_walk()
	tap(KEY_J)
	tap(KEY_K)
	await wait(2.2)
	await snap("call_pier")
	for z in ["Bedroom 1", "Dining room", "Theatre"]:
		await game.to_walk(z)
		await wait(0.4)
		tap(KEY_J)
		tap(KEY_K)
		await wait(2.0)
		await snap("call_" + z.replace(" ", ""))
		print(z, " ", game.folk.all.map(func(o: Dictionary) -> String: return "%s in %s %.2f m away, visible %s" % [o.who, o.zone, o.at.distance_to(Vector2(game.player.x, game.player.y)), o.body.visible]))
	await game.to_walk("Pier")
	await wait(0.3)
	print("left behind, visible ", game.folk.all.map(func(o: Dictionary) -> bool: return o.body.visible))
	await into({"zone": "island", "x": -128.0, "y": 1.0, "h": 0.0, "yaw": 0.0})
	await wait(1.5)
	tap(KEY_J)
	await wait(0.3)
	print("in the pool: ", game._note.text)
	await wait(2.2)
	print("then: '", game._note.text, "'")
	get_tree().quit()

func bring(_a: Array) -> void:         # the Options buttons
	await begin_walk()
	game.menu.turn(true)
	game.menu.show_page("Play")
	await wait(0.3)
	for s: ScrollContainer in game.menu.find_children("*", "ScrollContainer", true, false): s.scroll_vertical = 9999
	await wait(0.3)
	await snap("opt_bring")
	for b: Button in game.menu.find_children("*", "Button", true, false):
		if b.text == "June": 
			print("June button off: ", b.disabled)
			b.pressed.emit()
	await wait(0.5)
	print("June %.2f m away, menu open %s" % [game.folk.all[0].at.distance_to(Vector2(game.player.x, game.player.y)), game.menu.panel.visible])
	get_tree().quit()

# The pixel look at several strengths. looks: name,px,cloth,skin,steps
func pix(a: Array) -> void:
	await begin_walk()
	var p: Node = game.player
	await into({"zone": "island", "x": 1.4, "y": -92.0, "h": 0.2, "yaw": -PI / 2})
	game.folk.call_over("JUNE")
	game.folk.call_over("ESME")
	var aero: Node3D = game.add_person("AERO")
	var c: Camera3D = game.cam
	await wait(1.2)
	game.set_process(false)
	game._where.visible = false
	game.menu.open.visible = false
	var who := {"iris": game.iris, "june": game.folk.all[0].body, "esme": game.folk.all[1].body, "aero": aero}
	var i := 0
	for n: String in who:                               # side by side, still, on the same spot of paving
		var q: Node3D = who[n]
		q.special = ""
		q.speed = 0.0
		q.look_at_point = null
		q.process_mode = Node.PROCESS_MODE_INHERIT
		q.visible = true
		q.global_position = game.iris.global_position if i == 0 else who.iris.global_position + Vector3(-0.95 * i, 0, 0)
		q.rotation = who.iris.rotation
		i += 1
	await wait(1.0)
	for q: Node3D in who.values():
		q.light(game._light, game.world.sun(), 0.3)
		q.set_process(false)
		q._anim.pause()
	var front: Vector3 = who.iris.global_basis.z
	var side_: Vector3 = who.iris.global_basis.x
	print(who.iris.global_position, " ", side_)
	for s: String in a:
		var v := s.split(",")
		for q: Node3D in who.values(): q.pixels(float(v[1]), float(v[2]), float(v[3]), float(v[4]))
		for n: String in who:
			var h: Vector3 = who[n].head()
			c.fov = 42.0
			c.look_at_from_position(h + front * 1.25 + side_ * 0.25 + Vector3(0, 0.05, 0), h - Vector3(0, 0.12, 0))
			for k in 30: game._light_people(0.1)
			await snap("zoom_%s_%s" % [n, v[0]])
		var mid: Vector3 = who.iris.global_position + Vector3(-1.42, 0, 0) + Vector3(0, 0.95, 0)
		c.fov = 60.0
		c.look_at_from_position(mid + front * 4.4 + Vector3(0, 0.4, 0), mid)
		await snap("zoom_all_" + v[0])
	print("size ", get_viewport().get_texture().get_size(), " view ", game.view.size)
	get_tree().quit()

# The pixel look while things move, and what it costs.
func pixmove(_a: Array) -> void:
	await begin_walk()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(game.view.get_viewport_rid(), true)
	game.folk.call_over("JUNE")
	game.folk.call_over("ESME")
	await wait(1.5)
	var all: Array = [game.iris, game.folk.all[0].body, game.folk.all[1].body]
	for turn in 2:
		for on in [true, false]:
			for q: Node3D in all: q.pixels(3.0 if on else 0.0, 384.0 if on else 0.0, 768.0 if on else 0.0, 40.0)
			await wait(0.6)
			var gpu := 0.0
			var t := Time.get_ticks_usec()
			for i in 150:
				await get_tree().process_frame
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(game.view.get_viewport_rid())
			print("pixels %s: %.2f ms a frame, 3D picture %.2f ms" % ["on " if on else "off", (Time.get_ticks_usec() - t) / 150000.0, gpu / 150])
	for q: Node3D in all: q.pixels(3.0, 384.0, 768.0, 40.0)
	press(KEY_W, true)
	press(KEY_SHIFT, true)
	await wait(0.8)
	for i in 3:
		await snap("zoom_pm_run%d" % i)
	press(KEY_W, false)
	press(KEY_SHIFT, false)
	game.player.zoom = 0.9
	await wait(1.0)
	await snap("zoom_pm_near")
	game.player.zoom = 7.0
	await wait(1.2)
	await snap("zoom_pm_far")
	game.player.zoom = 3.0
	await into({"zone": "island", "x": -128.0, "y": 1.0, "h": 0.0, "yaw": PI / 2})
	await wait(2.5)
	await snap("zoom_pm_swim")
	for z in ["Bedroom 1", "Garden shack"]:
		await game.to_walk(z)
		await wait(1.0)
		await snap("zoom_pm_" + z.replace(" ", ""))
	get_tree().quit()

func pixrun(_a: Array) -> void:
	await begin_walk()
	press(KEY_D, true)
	press(KEY_SHIFT, true)
	await into({"zone": "island", "x": -4.0, "y": -100.0, "h": 0.2, "yaw": PI / 2})
	await wait(0.35)
	print("speed ", game.player.pace.length())
	await snap("zoom_pr_run")
	press(KEY_D, false)
	press(KEY_SHIFT, false)
	await into({"zone": "island", "x": 0.0, "y": -100.0, "h": 0.2, "yaw": PI / 2})
	tap(KEY_J)
	tap(KEY_K)
	tap(KEY_V)
	await wait(1.8)
	await snap("zoom_pr_eyes")
	tap(KEY_V)
	var s: Dictionary = game.ground.j.seats.filter(func(q: Dictionary) -> bool: return q.kind == "lie")[0]
	await into({"zone": s.zone, "x": s.x, "y": s.y, "h": s.h, "yaw": s.yaw})
	game.player.seated(s)
	await wait(1.6)
	await snap("zoom_pr_lie")
	get_tree().quit()

# How pixelated she is from near to far, for squares of several sizes.
func pixfar(a: Array) -> void:
	await begin_walk()
	game._where.visible = false
	game.menu.open.visible = false
	await into({"zone": "island", "x": 0.0, "y": -96.0, "h": 0.2, "yaw": -PI / 2})
	await wait(1.0)
	game.set_process(false)
	var q: Node3D = game.iris
	q.look_at_point = null
	await wait(0.4)
	q.set_process(false)
	q._anim.pause()
	game.cam.fov = 75.0
	print("facing ", q.global_basis.z, " view ", game.view.size)
	for mm: String in a:
		q.pixels(float(mm), 384.0, 768.0, 40.0)
		for d: float in [0.8, 1.5, 3.0, 6.0]:
			var h: Vector3 = q.head() - Vector3(0, 0.1, 0)
			game.cam.look_at_from_position(h + q.global_basis.z.normalized() * d, h)
			await snap("zoom_far_%s_%d" % [mm, d * 10])
	get_tree().quit()

# Which footstep plays where, for everyone.
func floors(_a: Array) -> void:
	await begin_walk()
	var p: Node = game.player
	var heard := func(q: AudioStreamPlayer) -> String:
		for n: String in game.sounds.made:
			if game.sounds.made[n] == q.stream: return n
		return "?"
	for z: String in ["Town hall", "Food court", "Dining room", "Dorms", "Theatre", "Pier", "Garden"]:
		await game.to_walk(z)
		while p.busy: await get_tree().process_frame
		print("  ", game.folk.call_over("JUNE"))
		await wait(0.5)
		game.sounds.made.clear()
		p.stepped(0)
		p._foot(0, 1.0)
		game.folk._step(game.folk.all[0], 1)
		print("%s: %s" % [z, game.sounds.made.keys()])
	for who: String in game.sounds.info.walks:
		for foot in 2:
			for v in 5:
				if who != "GOD" and game.sounds._stream("step %s glass %d %d" % [who, foot, v]).data.size() < 9000: print("BAD ", who)
	game.sounds.made.clear()
	game.to_story()
	game.story.jump(game.story.moments.find_custom(func(m: Dictionary) -> bool: return m.beat.kind == "steps"))
	await wait(3.0)
	print("story: ", game.sounds.made.keys().filter(func(n: String) -> bool: return n.begins_with("step")))
	get_tree().quit()

# Out of the pool: her thought, and her hair dripping until it is dry.
func wet(a: Array) -> void:
	var p: Node = game.player
	await begin_walk()
	var q: Dictionary = game.ground.j.swim
	await into({"zone": "island", "x": q.x + q.hx - 1.0, "y": q.y, "h": 0.0, "yaw": 0.0})
	await wait(1.2)
	print("swimming ", p.swim, " wet %.1f" % p.wet)
	press(KEY_W, true)
	var t := 0.0
	while p.wet <= 0.0 and t < 6.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await wait(0.4)
	press(KEY_W, false)
	p.yaw += PI * (0.8 if a.is_empty() else 0.0)
	var gone := 0.0
	var shown := 0.0
	var from: float = p.wet
	for i in (29 if a.is_empty() else 7):
		await wait(1.0)
		if game.aside.visible: shown += 1.0
		print("%2d s after: drops in the air %d, wet %.1f, thought %s %s, face %s" % [i + 1, p.drips.count(), p.wet, game.aside.visible, game.aside.phase, game.iris.face])
		if i in [1, 3, 5, 8, 16, 21, 27]: await snap("zoom_wet_%s%02d" % ["" if a.is_empty() else "back_", i + 1])
		if i == 9: p.zoom = 1.4
	press(KEY_V, false)
	await dip(4)
	game.to_story()
	await wait(0.5)
	print("back to story, thought ", game.aside.visible, " story shown ", game.story.visible)
	get_tree().quit()

# In and out of the pool, still wet: what she thinks each time.
func dip(n: int) -> void:
	var p: Node = game.player
	var q: Dictionary = game.ground.j.swim
	for k in n:
		p.arrive({"zone": "island", "x": q.x + q.hx - 1.0, "y": q.y, "h": 0.0, "yaw": 0.0})
		await wait(0.8)
		press(KEY_W, true)
		var t := 0.0
		while (p.swim or p.doing != "") and t < 12.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		await wait(0.5)
		press(KEY_W, false)
		await wait(1.3)
		print("out %d: thinks %s, shown %s, face %s" % [p.dips, game.aside.beat.get("text", ""), game.aside.visible, game.iris.face])
		await snap("zoom_dip_%d" % p.dips)
		await wait(2.0)

func dips(_a: Array) -> void:
	await begin_walk()
	await into({"zone": "island", "x": game.ground.j.swim.x, "y": game.ground.j.swim.y, "h": 0.0, "yaw": 0.0})
	await dip(4)
	get_tree().quit()

# Looking closer through her eyes: pinch, two fingers, wheel, limits, and what puts it back.
func closer(_a: Array) -> void:
	await begin_walk()
	var p: Node = game.player
	var behind: float = p.zoom
	tap(KEY_V)
	await wait(0.4)
	var one: Dictionary = game.folk.all[0]
	await into({"zone": "island", "x": one.at.x + 7.0, "y": one.at.y, "h": one.h, "yaw": PI})
	var send := func(what: String, e: InputEvent, times: int) -> void:
		for i in times:
			get_viewport().push_input(e.duplicate())
			await get_tree().process_frame
		await wait(0.6)
		print("%s: %.2f times, view width %.1f" % [what, p._near, game.cam.fov])
	var aim := func() -> void:
		p.yaw = (one.at - Vector2(p.x, p.y)).angle()
		p.pitch = -0.03
	aim.call()
	await wait(0.3)
	await snap("zoom_c1")
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.05
	await send.call("pinch apart", pinch, 15)
	aim.call()
	await snap("zoom_c2")
	var slide := InputEventPanGesture.new()
	slide.delta = Vector2(0, -1)
	await send.call("slide up", slide, 60)
	aim.call()
	await snap("zoom_c3")
	slide.delta = Vector2(0, 1)
	await send.call("slide down", slide, 90)
	var wheel := InputEventMouseButton.new()
	wheel.device = 77
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	await send.call("wheel up", wheel, 8)
	print("distance from behind unchanged: ", is_equal_approx(p.zoom, behind))
	tap(KEY_V)
	await wait(0.4)
	print("V off: %.2f times, view width %.1f" % [p._near, game.cam.fov])
	await send.call("wheel up behind her", wheel, 4)
	print("distance now %.2f, was %.2f" % [p.zoom, behind])
	for q: Dictionary in game.ground.j.hides:
		await into({"zone": q.zone, "x": q.x, "y": q.y, "h": 0.0, "yaw": 0.0})
		p.target = {"spot": q}
		p.use()
		await wait(1.2)
		if p.hidden_in.is_empty(): continue
		await snap("zoom_c4")
		await send.call("hiding, wheel up", wheel, 8)
		await snap("zoom_c5")
		p.use()
		await wait(1.2)
		print("out again: %.2f times, view width %.1f" % [p._near, game.cam.fov])
		break
	get_tree().quit()

# Real heights of the furniture and pool as drawn, straight down at a few points ahead of each kind of seat.
func heights(_a: Array) -> void:
	await begin_walk()
	var tris := func() -> Array:
		var all := []
		for m: MeshInstance3D in game.world.find_children("*", "MeshInstance3D", true, false):
			if m.mesh: all.append([m, m.global_transform * m.get_aabb()])
		return all
	var down := func(all: Array, x: float, y: float, top: float) -> Array:
		var hit := []
		var from := Vector3(x, top, -y)
		for q: Array in all:
			var b: AABB = q[1]
			if x < b.position.x or x > b.end.x or -y < b.position.z or -y > b.end.z: continue
			var f: PackedVector3Array = q[0].mesh.get_faces()
			var t: Transform3D = q[0].global_transform
			for i in range(0, f.size(), 3):
				var p: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, t * f[i], t * f[i + 1], t * f[i + 2])
				if p != null: hit.append(snappedf(p.y, 0.001))
		hit.sort()
		hit.reverse()
		return hit.slice(0, 4)
	var done := {}
	for q: Dictionary in game.ground.j.seats:
		var k: String = q.kind + (q.zone if q.zone != "theatre" or q.h < 0.1 else "theatre up")
		if q.zone.begins_with("bed") and q.zone != "bed0" or q.kind == "stand" or done.has(k): continue
		done[k] = 1
		await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
		var all: Array = tris.call()
		var f := Vector2(cos(q.yaw), sin(q.yaw))
		var line := ""
		for d: float in ([-0.1, 0.0, 0.05, 0.1, 0.15, 0.25, 0.35, 0.45] if q.kind == "sit" else [-0.2, 0.0, 0.3, 0.7, 1.1, 1.5]):
			line += "  %.2f:%s" % [d, down.call(all, q.cam[0] + f.x * d, q.cam[1] + f.y * d, q.h + 1.3)]
		print("%s floor %.2f %s" % [k, q.h, line])
	await into({"zone": "island", "x": -120.0, "y": 1.0, "h": 0.1, "yaw": PI})
	var all: Array = tris.call()
	for s: Vector2 in [Vector2(-128, 1), Vector2(-131.9, 9), Vector2(-124, -7), Vector2(-128, -8.2), Vector2(-122.9, 1)]:
		print("pool %s %s" % [s, down.call(all, s.x, s.y, 1.0)])
	get_tree().quit()

# The new Iris: every kind of seat from the side and close to the floor, the bed, crouching, wading, and her six gestures.
func newiris(a: Array) -> void:
	var p: Node = game.player
	var i: Node3D = game.iris
	await begin_walk()
	Settings.saved.fov = 50.0
	var part: String = a[0] if a.size() else "seats"
	var c: Camera3D = game.cam
	var shot := func(n: String, from: Vector3, to: Vector3) -> void:     # a view of its own, for the picture only
		game.set_process(false)
		c.look_at_from_position(from, to)
		c.fov = 45.0
		await snap("zoom_ni_" + n)
		game.set_process(true)
	if part == "seats":
		var done := {}
		for q: Dictionary in game.ground.j.seats:
			var k: String = q.kind + ("bed" if q.zone.begins_with("bed") else q.zone + ("_up" if q.zone == "theatre" and q.h > 0.1 else "_bench" if q.zone == "dining" and not game.ground.at_table(q) else ""))
			if q.kind == "stand" or done.has(k): continue
			done[k] = 1
			await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
			p.seated(q)
			await wait(1.3)
			var m := Vector3(q.cam[0], q.h + (0.75 if q.kind == "sit" else 0.85), -q.cam[1])
			var f := Vector3(cos(q.yaw), 0, -sin(q.yaw))
			var s := f.cross(Vector3.UP)
			if q.kind == "lie": m += f * 0.7
			print("%s: %s, clip %s, root %.3f below floor, toes %.3f above floor" % [k, i.pose, i._clip, q.h - i.global_position.y, minf(i._bones.to_global(i._bones.get_bone_global_pose(i._bones.find_bone("LeftToeBase")).origin).y, i._bones.to_global(i._bones.get_bone_global_pose(i._bones.find_bone("RightToeBase")).origin).y) - q.h])
			if q.kind == "sit": m.y = q.h + 0.95
			await shot.call(k + "_side", m + s * 2.5 * (-1.0 if k == "sitbed" else 1.0) + f * 0.2 + Vector3(0, 0.15, 0), m + f * 0.2)
			var low: Vector3 = Vector3(m.x, q.h + 0.58, m.z) + f * 0.12
			await shot.call(k + "_low", low + s * 0.95 * (-1.0 if k == "sitbed" else 1.0), low - Vector3(0, 0.08, 0))
			await shot.call(k + "_front", m + f * 1.9 + s * 1.0 + Vector3(0, 0.45, 0), m)
			await shot.call(k + "_back", m - f * 1.0 + s * 1.3 + Vector3(0, 0.3, 0), m - f * 0.1)
			await wait(0.3)
			await snap("zoom_ni_" + k + "_own")
			Settings.put("eyes", true)
			await wait(0.4)
			var eye: Vector3 = c.global_position - i.head()
			print("   her eyes to her head bone: ahead %.2f, up %.2f" % [eye.dot(f), eye.y])
			await snap("zoom_ni_" + k + "_eyes")
			Settings.put("eyes", false)
	elif part == "move":
		for q: Array in [["crouch", KEY_C, false], ["creep", KEY_C, true], ["walk", KEY_W, true], ["run", KEY_SHIFT, true]]:
			await into(game.ground.j.start)
			press(q[1], true)
			if q[2]: press(KEY_W, true)
			await wait(1.0)
			# how far a planted foot slips over the ground
			var slip := [0.0, 0.0]
			var foot := func(f: String) -> Vector3: return i._bones.to_global(i._bones.get_bone_global_pose(i._bones.find_bone(f + "ToeBase")).origin)
			var was: Vector3 = foot.call("Left")
			var low_ := INF
			var track := []
			for n in 90:
				await get_tree().process_frame
				var at: Vector3 = foot.call("Left")
				track.append([at.y - i.global_position.y, Vector2(at.x - was.x, at.z - was.z).length() / maxf(get_process_delta_time(), 0.001)])
				low_ = minf(low_, at.y - i.global_position.y)
				was = at
			var kept := track.filter(func(t: Array) -> bool: return t[0] < low_ + 0.006).map(func(t: Array) -> float: return t[1])
			kept.sort()
			print("%s: %.2f m/s, clip %s, playback %.2f, stride %.2f, planted foot moves %.2f m/s (middle)" % [q[0], p.pace.length(), i._clip, i._anim.speed_scale, i.limbs.stride, kept[kept.size() / 2] if kept.size() else -1.0])
			for v in 2:
				var m: Vector3 = i.global_position + Vector3(0, 0.75, 0)
				var f := Vector3(cos(p.body), 0, -sin(p.body))
				await shot.call(q[0] + str(v), m + f.cross(Vector3.UP) * 2.6 + f * (0.5 if v else 1.6), m)
				await wait(0.35)
			for k in [KEY_C, KEY_W, KEY_SHIFT]: press(k, false)
			await wait(0.4)
	elif part == "pool":
		var q: Dictionary = game.ground.j.swim
		await into({"zone": "island", "x": q.x + q.hx + 0.9, "y": q.y, "h": 0.2, "yaw": PI})
		var gate := func(n: String) -> void:
			var m: Vector3 = Vector3(i.global_position.x, 0.35, i.global_position.z)
			await shot.call("pool_" + n, m + Vector3(-0.6, 0.45, 2.6), m)
		press(KEY_W, true)
		var t := 0.0
		while not p.swim and t < 4.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		await wait(0.25)
		await gate.call("1in")
		await wait(1.5)
		print("wading %.2f m/s, clip %s, playback %.2f, feet at %.2f, vz %.2f" % [p.pace.length(), i._clip, i._anim.speed_scale, p.h, p.vz])
		await gate.call("2wade")
		await wait(0.6)
		await gate.call("3wade")
		press(KEY_SHIFT, true)
		await wait(0.4)
		print("with shift %.2f m/s" % p.pace.length())
		press(KEY_SHIFT, false)
		press(KEY_W, false)
		await wait(0.8)
		print("stopped: clip ", i._clip)
		await gate.call("4still")
		await snap("zoom_ni_pool_5own")
		p.yaw = 0.0
		press(KEY_W, true)
		t = 0.0
		while p.swim and t < 9.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		print("out after %.1f s" % t)
		await gate.call("6out")
		await wait(0.5)
		print("then clip ", i._clip, " feet at %.2f, wet %.0f" % [p.h, p.wet])
		press(KEY_W, false)
		p.hop()
	elif part == "close":
		for z in ["dorm", "theatre"]:
			for q: Dictionary in game.ground.j.seats:
				if q.zone != z: continue
				await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
				p.seated(q)
				await wait(1.2)
				var g := Vector3(cos(q.yaw), 0, -sin(q.yaw))
				var m := Vector3(q.cam[0], q.h + 0.25, -q.cam[1]) + g * 0.4
				await shot.call("feet_" + z, m + g * 1.1 + g.cross(Vector3.UP) * 0.5 + Vector3(0, 0.25, 0), m)
				await snap("zoom_ni_own_" + z)
				p.rise()
				await wait(0.8)
				break
		await into(game.ground.j.start)
		var f := Vector3(cos(p.body), 0, -sin(p.body))
		for n in ["", "accuse", "laugh", "shock", "smug", "crack"]:
			i.special = "Iris_" + n if n else ""
			await wait(1.8)
			var m: Vector3 = i.head() + Vector3(0, 0.02, 0)
			await shot.call("face_" + n, m + f * 0.75 + f.cross(Vector3.UP) * 0.2, m)
			i.special = ""
			await wait(0.5)
	elif part == "emotes":
		await into(game.ground.j.start)
		var f := Vector3(cos(p.body), 0, -sin(p.body))
		for n in ["accuse", "campaign", "crack", "laugh", "shock", "smug"]:
			i.special = "Iris_" + n
			await wait(0.1)
			for v in 2:
				await wait(1.7)
				var m: Vector3 = i.global_position + Vector3(0, 1.05, 0)
				await shot.call("em_%s%d" % [n, v], m + f * 2.6 + f.cross(Vector3.UP) * 0.5 + Vector3(0, 0.3, 0), m)
			print(n, " clip ", i._clip, " still going ", i._anim.is_playing())
			var t := 0.0
			while i.special != "" and t < 7.0:
				await wait(0.1)
				t += 0.1
			await wait(0.5)
			print("  over, back to ", i._clip, ", face left over %.2f" % i._now.values().max())
	get_tree().quit()

# The underside of her body in each resting clip at her size in the game: lowest point in every 5 cm going forward from where she is placed.
func under(_a: Array) -> void:
	var i: Node3D = game.iris
	i.set_process(false)
	i.limbs.active = false
	i.global_transform = Transform3D.IDENTITY
	var b: Skeleton3D = i._bones
	var skin: Skin = i._mesh.skin
	var map := []
	for k in skin.get_bind_count():
		map.append(b.find_bone(skin.get_bind_name(k)) if skin.get_bind_name(k) != &"" else skin.get_bind_bone(k))
	var parts := []
	for s in i._mesh.mesh.get_surface_count():
		var arr: Array = i._mesh.mesh.surface_get_arrays(s)
		parts.append([arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_BONES], arr[Mesh.ARRAY_WEIGHTS]])
	for clip: String in ["Iris_sit", "Iris_sit_table", "Iris_stool", "Iris_lie", "Iris_idle"]:
		var lows := {"body": {}, "feet": {}, "hands": {}, "hair": {}}
		for t in [0.5, 6.0]:
			i._anim.play(clip)
			i._anim.seek(t, true)
			var m := []
			for k in map.size(): m.append(b.global_transform * b.get_bone_global_pose(map[k]) * skin.get_bind_pose(k))
			for q: Array in parts:
				var per: int = q[1].size() / q[0].size()
				for v in range(0, q[0].size(), 2):
					var best := 0
					var p := Vector3.ZERO
					for w in per:
						var we: float = q[2][v * per + w]
						if we > 0.0: p += m[q[1][v * per + w]] * q[0][v] * we
						if we > q[2][v * per + best]: best = w
					var n: String = b.get_bone_name(map[q[1][v * per + best]])
					var kind := "hair" if n.begins_with("Hair") or n.begins_with("Braid") else "feet" if "Foot" in n or "Toe" in n else "hands" if "Hand" in n else "body"
					var z := snappedf(p.z, 0.05 if clip != "Iris_lie" else 0.15)
					lows[kind][z] = minf(lows[kind].get(z, 9.0), p.y)
		for kind: String in lows:
			var line := ""
			var ks: Array = lows[kind].keys()
			ks.sort()
			for z: float in ks: line += " %.2f:%.3f" % [z, lows[kind][z]]
			print(clip, " ", kind, line)
	get_tree().quit()

# Every seat in the food court and the dining room, sat on with the E key as in play: which clip runs and how her body is held.
func meals(a: Array) -> void:
	var p: Node = game.player
	var i: Node3D = game.iris
	await begin_walk()
	var tally := {}
	var n := 0
	for q: Dictionary in game.ground.j.seats:
		if not q.zone in ["row", "dining"]: continue
		n += 1
		if a.size() and n % int(a[0]): continue
		if a.size() > 1 and floori(n / 21.0) != int(a[1]): continue      # a quarter of them, so four can run together
		if p.zone != q.zone: await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
		p.arrive({"zone": q.zone, "x": q.x - cos(q.yaw) * 0.75, "y": q.y - sin(q.yaw) * 0.75, "h": q.h, "yaw": q.yaw})
		await wait(0.15)
		var offered: String = p.target.get("text", "nothing")
		await tap(KEY_E)
		for k in 900:
			if p.doing in ["", "sat"]: break
			await get_tree().process_frame
		await wait(0.6)
		var b: Skeleton3D = i._bones
		var at := func(s: String) -> Vector3: return b.to_global(b.get_bone_global_pose(b.find_bone(s)).origin)
		var bent := rad_to_deg((at.call("LeftLeg") - at.call("LeftUpLeg")).angle_to(at.call("LeftFoot") - at.call("LeftLeg")))
		var k := "%s offered '%s' seated %s pose %s clip %s knee %d hips %.2f" % [q.zone, offered, not p.seat.is_empty(), i.pose, i._clip, roundi(bent / 10) * 10, at.call("Hips").y - q.h]
		tally[k] = tally.get(k, 0) + 1
		if DisplayServer.get_name() != "headless" and (tally[k] == 1 or a.size()): await snap("zoom_meal_%s_%02d" % [q.zone, n])
		p.rise()
		await wait(0.1)
	for k: String in tally: print(tally[k], " x ", k)
	get_tree().quit()

# One person by herself from every side, then in each of her recordings: turnabout ESME
func turnabout(a: Array) -> void:
	await begin_walk()
	await into({"zone": "island", "x": 0.0, "y": -100.0, "h": 0.2, "yaw": 0.0})
	Settings.put("others", false)
	var q: Node3D = game.add_person(a[0])
	q.visible = true
	game.iris.visible = false
	var c: Camera3D = game.cam
	q.global_position = Vector3(0, 0.2, 100)
	q.ground_y = 0.2
	q.face_way(0.0)
	q.light(Vector3.ONE * 0.95, game.world.sun(), 0.5)
	await wait(0.5)
	var see := func(n: String, turn: float, high: float, off: float) -> void:
		game.set_process(false)
		game.iris.visible = false
		var m := q.global_position + Vector3(0, high, 0)
		c.look_at_from_position(m + Vector3(cos(turn), 0.12, -sin(turn)) * off, m)
		c.fov = 45.0
		await snap("zoom_turn_" + n)
	var k := 0
	for v: String in ["front", "quarter", "side", "back34", "back", "other"]:
		await see.call("a%d_%s" % [k, v], [0.0, 0.8, PI / 2, 2.4, PI, -PI / 2][k], 0.95, 2.5)
		await see.call("b%d_%s" % [k, v], [0.0, 0.8, PI / 2, 2.4, PI, -PI / 2][k], 1.45 if a.size() < 2 else 1.72, 1.1)
		k += 1
	for n: String in q._anim.get_animation_list():
		if n.ends_with("idle"): continue
		var moving := n.ends_with("walk") or n.ends_with("run")
		if moving: q.speed = 0.9 if n.ends_with("walk") else 4.0
		else: q.special = n
		await wait(1.6)
		print("%s: playing %s at %.2f, face shapes up to %.2f" % [n, q._clip, q._anim.current_animation_position, range(q._names.size()).map(func(i: int) -> float: return q._mesh.get_blend_shape_value(i)).max()])
		await see.call("c_" + n, 0.6 if not moving else PI / 2, 1.1, 2.5)
		await see.call("d_" + n, PI - 0.4, 1.1, 2.5)
		q.special = ""
		q.speed = 0.0
		await wait(0.4)
	get_tree().quit()

# Where her eyes are in each resting clip at her size in the game, from the point she is placed at: ahead and up.
func pupils(_a: Array) -> void:
	var i: Node3D = game.iris
	i.set_process(false)
	i.limbs.active = false
	i.global_transform = Transform3D.IDENTITY
	var b: Skeleton3D = i._bones
	var skin: Skin = i._mesh.skin
	for s in i._mesh.mesh.get_surface_count():
		if not "eyes" in i._mesh.mesh.surface_get_material(s).resource_name: continue
		var arr: Array = i._mesh.mesh.surface_get_arrays(s)
		var per: int = arr[Mesh.ARRAY_BONES].size() / arr[Mesh.ARRAY_VERTEX].size()
		for clip: String in ["Iris_idle", "Iris_sit", "Iris_sit_table", "Iris_stool", "Iris_crouch", "Iris_lie"]:
			var box := AABB()
			var mid := Vector3.ZERO
			for t in 12:
				i._anim.play(clip)
				i._anim.seek(t + 0.5, true)
				var sum := Vector3.ZERO
				var n: int = arr[Mesh.ARRAY_VERTEX].size()
				for v in n:
					for w in per:
						var we: float = arr[Mesh.ARRAY_WEIGHTS][v * per + w]
						if we > 0.0:
							var k: int = arr[Mesh.ARRAY_BONES][v * per + w]
							var bone: int = b.find_bone(skin.get_bind_name(k)) if skin.get_bind_name(k) != &"" else skin.get_bind_bone(k)
							sum += b.global_transform * b.get_bone_global_pose(bone) * skin.get_bind_pose(k) * arr[Mesh.ARRAY_VERTEX][v] * we
				sum /= n
				box = AABB(sum, Vector3.ZERO) if t == 0 else box.expand(sum)
				mid += sum / 12.0
			print("eyes %s ahead %.3f up %.3f, moves %s" % [clip, mid.z, mid.y, box.size.snappedf(0.001)])
	get_tree().quit()

# Where the one-time moves begin and end, against standing and the resting clips: root to hips and feet, in clip metres, and the face shapes they carry.
func seams(_a: Array) -> void:
	var i: Node3D = game.iris
	i.set_process(false)
	i.limbs.active = false
	i._model.scale = Vector3.ONE
	i._model.position = Vector3.ZERO
	i.global_transform = Transform3D.IDENTITY
	var b: Skeleton3D = i._bones
	var pose := func(clip: String, t: float) -> Dictionary:
		i._anim.play(clip, 0.0)
		i._anim.seek(t, true)
		var r := {}
		for n in ["Hips", "LeftToeBase", "RightToeBase", "LeftHand", "Head"]: r[n] = (b.global_transform * b.get_bone_global_pose(b.find_bone(n)).origin).snappedf(0.001)
		return r
	var idle: Dictionary = pose.call("Iris_idle", 0.0)
	print("idle ", idle)
	for q: Array in [["sit_down", "sit"], ["stand_up", ""], ["table_down", "sit_table"], ["table_up", ""], ["stool_down", "stool"], ["stool_up", ""], ["lie_down_L", "lie"], ["get_up_L", ""], ["lie_down_R", "lie"], ["get_up_R", ""], ["pool_jump", ""]]:
		var a: Animation = i._anim.get_animation("Iris_" + q[0])
		print(q[0], " first ", pose.call("Iris_" + q[0], 0.0))
		print("   last ", pose.call("Iris_" + q[0], a.length))
		if q[1]: print("   loop ", pose.call("Iris_" + q[1], 0.0))
		for k in a.get_track_count():
			if a.track_get_type(k) == Animation.TYPE_BLEND_SHAPE: print("   face ", a.track_get_path(k), " keys ", a.track_get_key_count(k), " most ", range(a.track_get_key_count(k)).map(func(z: int) -> float: return a.track_get_key_value(k, z)).max())
	var low := []
	for t in 42:
		var r: Dictionary = pose.call("Iris_pool_jump", t * 0.1)
		low.append("%.1f: z %.2f hip %.2f toe %.2f %.2f/z%.2f" % [t * 0.1, r.Hips.z, r.Hips.y, r.LeftToeBase.y, r.RightToeBase.y, r.LeftToeBase.z])
	print("\n".join(low))
	print("pool ", game.ground.j.swim, " rim ", game.ground.height("island", game.ground.j.swim.x + game.ground.j.swim.hx + 0.2, game.ground.j.swim.y, 0.3))
	get_tree().quit()

# Every seat from where E is offered, at speed: a way there, down, up, and room to walk off afterwards. Also the largest jump of any joint between two frames.
func perch(a: Array) -> void:
	var p: Node = game.player
	var i: Node3D = game.iris
	Settings.saved.marks = false
	Settings.put("others", false)
	await begin_walk()
	var b: Skeleton3D = i._bones
	var part := int(a[0]) if a.size() else 0
	var parts := int(a[1]) if a.size() > 1 else 1
	var tally := {}
	var n := -1
	for q: Dictionary in game.ground.j.seats:
		if q.kind == "stand": continue
		n += 1
		if n % parts != part or (a.size() > 2 and q.kind != a[2] and not (a[2] == "bench" and q.has("bench"))): continue
		if p.zone != q.zone: await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
		# from somewhere she could be standing, within reach, a different side for each seat
		var from := Vector2(NAN, NAN)
		for k in 16:
			var c := Vector2(q.x, q.y) + Vector2.from_angle(n * 2.4 + k * 0.39) * minf(q.reach - 0.15, 1.35)
			var up: float = game.ground.height(q.zone, c.x, c.y, q.h + 0.05)
			if absf(up - q.h) < 0.5 and not game.ground.blocked(q.zone, c.x, c.y, up) and not game.ground.way(q.zone, c, up, c, up).is_empty():
				from = c
				break
		if is_nan(from.x):
			print("nowhere to come from: ", q.zone, " ", n)
			continue
		p.halt()
		p.x = from.x
		p.y = from.y
		p.h = game.ground.height(q.zone, from.x, from.y, q.h + 0.05)
		p._y = p.h
		p.pace = Vector2.ZERO
		p.target = {"seat": q}
		var t0 := Time.get_ticks_usec()
		p.use()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		while p.doing == "seek": await get_tree().process_frame
		if p.doing != "go":
			print("NO WAY: %s %d from %s, plan %s" % [q.zone, n, from, p._plan])
			tally["no way " + q.zone] = tally.get("no way " + q.zone, 0) + 1
			continue
		if ms > 25.0: print("slow to plan: %.0f ms %s %d" % [ms, q.zone, n])
		var worst := [0.0, "", 0.0]
		var last := []
		var was := "go"
		var t := 0.0
		var phases := []
		var sat := 0.0
		while p.doing != "" and t < 30.0:
			await get_tree().process_frame
			var dt := get_process_delta_time()
			t += dt
			var now := []
			for m in ["Hips", "Head", "LeftToeBase", "RightToeBase", "LeftHand", "RightHand"]: now.append(b.global_transform * b.get_bone_global_pose(b.find_bone(m)).origin)
			if last.size() and p.doing != was:
				for m in 6:
					var d: float = now[m].distance_to(last[m])
					if d > worst[0]: worst = [d, was + ">" + p.doing + " " + str(m), dt]
			if p.doing != was: phases.append("%s %.2f" % [p.doing, t])
			last = now
			was = p.doing
			if was == "sat":
				sat += dt
				if sat > 0.3: p.rise()
		var stuck: bool = game.ground.blocked(p.zone, p.x, p.y, p.h) or absf(p.h - (q.h if q.kind == "sit" else 0.32)) > 0.13
		var k := "%s %s %s, stuck %s, up on something %.2f" % [q.zone.left(3), q.kind, p._plan.down, stuck, p.h - q.h]
		tally[k] = tally.get(k, 0) + 1
		if worst[0] > 0.05: print("JUMP %.3f m at %s (%.3f s frame) %s %d" % [worst[0], worst[1], worst[2], q.zone, n])
		if not tally.has("time " + p._plan.down):
			tally["time " + p._plan.down] = 1
			print("times ", p._plan.down, " ", phases)
		if t >= 30.0: print("NEVER DONE ", q.zone, n, phases)
	for k: String in tally: print(tally[k], " x ", k)
	get_tree().quit()

# The benches by the running track: benches [which place, 0 to 23]. Sat on with E from the track, seen from the side, close to, the front, the back, as in play and out of her eyes.
func benches(a: Array) -> void:
	var p: Node = game.player
	var c: Camera3D = game.cam
	await begin_walk()
	var all: Array = game.ground.j.seats.filter(func(s: Dictionary) -> bool: return s.has("bench"))
	var q: Dictionary = all[int(a[0]) if a.size() else 0]
	var f := Vector3(cos(q.yaw), 0, -sin(q.yaw))
	var s := f.cross(Vector3.UP)
	await into({"zone": "island", "x": q.x + f.x * 1.3, "y": q.y - f.z * 1.3, "h": 0.0, "yaw": q.yaw + PI})
	p.x = q.x + f.x * 1.1
	p.y = q.y - f.z * 1.1
	await wait(0.3)
	print("offered: ", p.target.get("text", "nothing"), ", this place: ", p.target.get("seat", {}) == q)
	p.use()
	var t := 0.0
	while p.doing != "sat" and t < 9.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	print("sat after %.1f s" % t)
	await wait(1.0)
	await snap("zoom_bench_play")
	var m := Vector3(q.cam[0], 0.75, -q.cam[1])
	game.set_process(false)
	c.fov = 45.0
	for v: Array in [["side", m + s * 2.6, m], ["low", m + s * 1.3 + f * 0.3 - Vector3(0, 0.25, 0), m + f * 0.1 - Vector3(0, 0.35, 0)], ["front", m + f * 2.6 + s * 1.2 + Vector3(0, 0.4, 0), m], ["back", m - f * 2.0 + s * 1.4 + Vector3(0, 0.5, 0), m]]:
		c.look_at_from_position(v[1], v[2])
		await snap("zoom_bench_" + v[0])
	game.set_process(true)
	Settings.put("eyes", true)
	await wait(0.6)
	await snap("zoom_bench_eyes")
	get_tree().quit()

# The new moves in pictures, a strip of moments for each: takes [sit|bed|pool] [eyes]
func takes(a: Array) -> void:
	var p: Node = game.player
	var i: Node3D = game.iris
	Settings.put("others", false)
	await begin_walk()
	Settings.saved.fov = 50.0
	var c: Camera3D = game.cam
	var eyes: bool = a.size() > 1 and a[1] == "eyes"
	var own: bool = a.size() > 1 and a[1] == "own"
	if eyes: Settings.put("eyes", true)
	var film := func(n: String, parts: Array, m: Vector3, from: Vector3) -> void:
		var clip: String = p.doing
		for f: float in parts:
			var t := 0.0
			for k in 3: await get_tree().process_frame      # the game stood still for the last picture
			while p.doing == clip and i.act_done() < f and t < 9.0:
				await get_tree().process_frame
				t += get_process_delta_time()
			if not eyes and not own:
				game.set_process(false)
				c.look_at_from_position(from, m)
				c.fov = 45.0
			i.set_process(false)
			i._anim.speed_scale = 0.0
			print("film %s %.2f at %.2f: running off her %d, splash %d, spots %d, wet %.1f, frame %.3f" % [n, f, i.act_time(), p.drips.count(), game.world.drops.size(), p.drips._next, p.wet, get_process_delta_time()])
			await snap("zoom_tk_%s_%s_%02d" % [n, clip, roundi(f * 100)])
			i.set_process(true)
			game.set_process(true)
	var until := func(s: Array) -> void:
		var t := 0.0
		while not p.doing in s and t < 9.0:
			await get_tree().process_frame
			t += get_process_delta_time()
	if a[0] == "out":
		var w: Dictionary = game.ground.j.swim
		await into({"zone": "island", "x": w.x + w.hx - 1.2, "y": w.y, "h": 0.0, "yaw": 0.0})
		await wait(1.5)
		press(KEY_W, true)
		await until.call(["climb"])
		press(KEY_W, false)
		var m := Vector3(w.x + w.hx, 0.55, -w.y)
		await film.call("out", [0.0, 0.1, 0.18, 0.25, 0.33, 0.42, 0.52, 0.62, 0.72, 0.85, 1.0], m, m + Vector3(-1.1, 0.7, 3.0))
		await wait(0.4)
		await snap("zoom_tk_out_z")
		await wait(1.2)
		print("out: h %.2f clip %s thinks '%s' wet %.0f" % [p.h, i._clip, game.aside.beat.get("text", ""), p.wet])
	elif a[0] in ["sit", "bed"]:
		var done := {}
		for q: Dictionary in game.ground.j.seats:
			var k: String = q.zone.left(3) + q.kind + ("_bench" if q.zone == "dining" and not game.ground.at_table(q) else "") + (str(q.x) if q.kind == "lie" else "")
			if q.kind == "stand" or done.has(k) or (q.kind == "lie") != (a[0] == "bed"): continue
			if q.zone.begins_with("bed") and q.zone != "bed0": continue
			done[k] = 1
			await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
			var by: Dictionary = p.plan(q)
			var g: Vector2 = game.ground.clear_spot(q.zone, by.spot, by.floor)
			p.x = g.x
			p.y = g.y
			p.h = by.floor
			p.target = {"seat": q}
			p.use()
			await until.call(["down"])
			var f := Vector3(cos(q.yaw), 0, -sin(q.yaw))
			var s := f.cross(Vector3.UP)
			var m := Vector3(q.cam[0], q.h + (0.85 if q.kind == "sit" else 1.0), -q.cam[1])
			var from := m + f * 1.7 - s * 1.9 + Vector3(0, 0.5, 0)
			if q.kind == "lie":
				m += f * 0.7
				from = m + f * 2.6 + s * (2.2 if p._plan.down.ends_with("R") else -2.2) + Vector3(0, 0.8, 0)
			print(k, " ", p._plan)
			await film.call(k, [0.0, 0.3, 0.5, 0.7, 1.0] if q.kind == "sit" else [0.0, 0.2, 0.35, 0.5, 0.65, 0.8, 1.0], m, from)
			await until.call(["sat"])
			await wait(0.5)
			p.rise()
			await film.call(k, [0.3, 0.6, 1.0] if q.kind == "sit" else [0.2, 0.4, 0.6, 0.8, 1.0], m, from)
			await wait(0.6)
			print("  after: doing '%s' at %.2f %.2f h %.2f clip %s" % [p.doing, p.x, p.y, p.h, i._clip])
	else:
		var q: Dictionary = game.ground.j.swim
		await into({"zone": "island", "x": q.x + q.hx + 1.2, "y": q.y, "h": 0.2, "yaw": PI * 0.8})
		p.hop()
		await until.call(["leap"])
		var m: Vector3 = i.global_position + Vector3(-0.7, 0.5, 0)
		await film.call("pool", [0.0, 0.15, 0.25, 0.3, 0.35, 0.4, 0.45, 0.5, 0.7, 1.0], m, m + Vector3(-0.4, 0.7, 3.4))
		await wait(0.3)
		print("in: swim %s h %.2f clip %s doing '%s'" % [p.swim, p.h, i._clip, p.doing])
		await snap("zoom_tk_pool_z")
		press(KEY_W, true)
		await wait(1.0)
		print("wading %.2f m/s clip %s" % [p.pace.length(), i._clip])
	get_tree().quit()

# Her feet beside the bed, on its step, and at the rim of the pool; then what the player sees of it all, in either view.
func steps(_a: Array) -> void:
	var p: Node = game.player
	var i: Node3D = game.iris
	Settings.put("others", false)
	await begin_walk()
	var c: Camera3D = game.cam
	for q: Dictionary in game.ground.j.seats:
		if q.zone != "bed0" or q.kind != "lie": continue
		await into({"zone": "bed0", "x": 0.0, "y": 0.0, "h": 0.0, "yaw": 1.5})
		for eyes in [false, true]:
			Settings.put("eyes", eyes)
			p.x = 2.6 if q.x > 0 else -2.9
			p.y = 1.6
			p.target = {"seat": q}
			p.use()
			var worst := 0.0
			var at: Vector3 = c.global_position
			var n := 0
			var t := 0.0
			var next := 0.0
			while p.doing != "" and t < 22.0:
				await get_tree().process_frame
				var dt := get_process_delta_time()
				t += dt
				var v := c.global_position.distance_to(at) / maxf(dt, 0.004)
				if v > worst:
					worst = v
					print("  view %.1f m/s in %s at %.2f, frame %.3f" % [v, p.doing, i.act_done() if i.act else 0.0, dt])
				at = c.global_position
				if p.doing == "down" and n == 0:
					n = 1
					if not eyes:
						game.set_process(false)
						var toe: Vector3 = i._bones.to_global(i._bones.get_bone_global_pose(i._bones.find_bone("LeftToeBase")).origin)
						c.look_at_from_position(toe + Vector3(signf(q.x) * 0.9, 0.35, 1.0), toe)
						await snap("zoom_st_feet_%.1f" % q.x)
						game.set_process(true)
				if t > next:
					next += 1.6
					await snap("zoom_st_%s_%.1f_%02d_%s" % ["eyes" if eyes else "own", q.x, roundi(t), p.doing])
					at = c.global_position
				if p.doing == "sat": p.rise()
		Settings.put("eyes", false)
	get_tree().quit()

# Getting in the way of her moves: keys held or pressed halfway, E again and again, another place, the story, the view switched.
func meddle(_a: Array) -> void:
	var p: Node = game.player
	var i: Node3D = game.iris
	Settings.put("others", false)
	await begin_walk()
	var q: Dictionary = game.ground.j.seats.filter(func(s: Dictionary) -> bool: return s.zone == "row")[0]
	var ok := func(what: String, fine: bool) -> void: print("ok   " if fine else "FAIL ", what, "   (doing '%s', act '%s', clip %s, seat %s, mix %.2f)" % [p.doing, i.act, i._clip, not p.seat.is_empty(), p._seat_mix])
	var until := func(s: Array) -> void:
		for k in 900:
			if p.doing in s: return
			await get_tree().process_frame
	var start := func() -> void:
		p.arrive({"zone": "row", "x": q.x - cos(q.yaw) * 1.1, "y": q.y - sin(q.yaw) * 1.1, "h": q.h, "yaw": q.yaw})
		p.target = {"seat": q}
		p.use()
	await into({"zone": "row", "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
	press(KEY_W, true)
	start.call()
	await until.call(["sat", ""])
	ok.call("walking key held as E is pressed: still sits", p.doing == "sat")
	await wait(0.5)
	ok.call("and stays while it is still held", p.doing == "sat")
	press(KEY_W, false)
	await wait(0.2)
	press(KEY_W, true)
	await wait(0.2)
	ok.call("pressed anew: gets up", p.doing == "up")
	await until.call([""])
	await wait(0.5)
	ok.call("and walks off", p.pace.length() > 0.5 and i._clip in ["Iris_walk", "Iris_run"])
	press(KEY_W, false)
	start.call()
	await until.call(["go"])
	await wait(0.15)
	press(KEY_S, true)
	await wait(0.1)
	ok.call("a walking key on the way there: called off", p.doing == "" and p.seat.is_empty())
	press(KEY_S, false)
	start.call()
	await until.call(["down"])
	for k in 5:
		await tap(KEY_E)
		await tap(KEY_SPACE)
	await tap(KEY_W, 0.2)
	ok.call("keys while sitting down do nothing", p.doing == "down" and i.act == "Iris_table_down")
	Settings.put("eyes", true)
	await wait(0.2)
	Settings.put("eyes", false)
	await until.call(["sat"])
	await wait(0.2)
	ok.call("sat after all that", i._clip == "Iris_sit_table")
	await tap(KEY_SPACE)
	await wait(0.1)
	ok.call("space gets her up", p.doing == "up")
	await until.call([""])
	start.call()
	await until.call(["down"])
	await wait(0.5)
	await game.to_walk("Pool")
	await wait(0.3)
	ok.call("another place halfway down", p.doing == "" and i.act == "" and p.seat.is_empty() and i._clip == "Iris_idle" and p.zone == "island")
	var w: Dictionary = game.ground.j.swim
	p.arrive({"zone": "island", "x": w.x + w.hx + 1.2, "y": w.y, "h": 0.2, "yaw": PI})
	await wait(0.1)
	var said: String = p._shown
	await tap(KEY_SPACE)
	await until.call(["leap"])
	ok.call("space by the pool ('%s')" % said, p.doing == "leap")
	await until.call([""])
	ok.call("in the water", p.swim and absf(p.h - p.BOTTOM) < 0.01)
	p.arrive({"zone": "island", "x": w.x + w.hx + 2.4, "y": w.y, "h": 0.2, "yaw": PI})
	press(KEY_SHIFT, true)
	press(KEY_W, true)
	await wait(0.18)
	await tap(KEY_SPACE)
	await until.call(["leap"])
	ok.call("space at a run: the same jump", p.doing == "leap")
	press(KEY_W, false)
	press(KEY_SHIFT, false)
	await wait(1.5)
	await game.to_walk("Food court")
	start.call()
	await until.call(["down"])
	await wait(0.4)
	game.to_story()
	await wait(0.3)
	ok.call("back to the story halfway down", p.doing == "" and i.act == "")
	get_tree().quit()

# Someone turning her head to look to each side, and what she costs to draw: glance ESME
func glance(a: Array) -> void:
	await begin_walk()
	await into({"zone": "island", "x": 0.0, "y": -100.0, "h": 0.2, "yaw": 0.0})
	Settings.put("others", false)
	var q: Node3D = game.add_person(a[0])
	q.visible = true
	q.global_position = Vector3(0, 0.2, 100)
	q.ground_y = 0.2
	q.face_way(0.0)
	q.light(Vector3.ONE * 0.95, game.world.sun(), 0.5)
	var c: Camera3D = game.cam
	var m := q.global_position + Vector3(0, 1.45, 0)
	for look: Array in [["left", Vector3(1.0, 1.5, -3.0)], ["right", Vector3(1.0, 1.5, 3.0)], ["down", Vector3(1.5, 0.2, 0.3)]]:
		q.look_at_point = q.global_position + look[1]
		await wait(1.6)
		game.set_process(false)
		game.iris.visible = false
		for v in 3:
			c.look_at_from_position(m + [Vector3(1.4, 0.05, 0.3), Vector3(0.6, 0.1, -1.3), Vector3(-1.4, 0.15, 0.4)][v], m)
			c.fov = 45.0
			await snap("zoom_gl_%s%d" % [look[0], v])
		game.set_process(true)
	game.set_process(false)
	c.look_at_from_position(m + Vector3(2.2, -0.2, 0.3), m - Vector3(0, 0.5, 0))
	var id: RID = game.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(id, true)
	for on in [true, false, true, false]:
		q.visible = on
		await wait(0.5)
		var sum := 0.0
		for k in 60:
			await get_tree().process_frame
			sum += RenderingServer.viewport_get_measured_render_time_gpu(id)
		print("drawn %s: %.2f ms on the graphics chip, %d frames a second" % [on, sum / 60.0, Engine.get_frames_per_second()])
	get_tree().quit()


# ---------- from the environment session ----------
# waters : how loud the water is at different distances, whether it comes from the right side, and that it stops indoors
func waters(_a: Array) -> void:
	game.menu.open.visible = false
	game.walking = true
	game.story.pause(true)
	game.player.set_script(load("res://tests/still.gd"))
	game.player.game = game
	game.folk.set_process(false)
	var cap := AudioEffectCapture.new()
	cap.buffer_length = 2.0
	AudioServer.add_bus_effect(0, cap)
	AudioServer.set_bus_volume_db(0, -80.0)      # measured before this, so nothing is heard aloud
	var bad := 0
	var hear := func(zone: String, at: Vector3, to: Vector3, secs := 1) -> Array:
		game.player.at = Transform3D(Basis(), at).looking_at(to)
		await game.open_place(zone)
		await wait(1.6)
		cap.clear_buffer()
		var b := PackedVector2Array()
		for t in secs:      # waves come and go over several seconds, so the sea needs a longer listen
			await wait(1.0)
			b.append_array(cap.get_buffer(cap.get_frames_available()))
		var s := Vector2.ZERO
		for v in b: s += v * v
		s = Vector2(sqrt(s.x / maxi(1, b.size())), sqrt(s.y / maxi(1, b.size())))
		return [s, s.length()]
	for row: Array in [["fountain", Vector3(12, 1.7, -40), Vector3(26, 1.7, -36), Vector3(60, 1.7, -30), Vector3(0, 2, -44)], ["pool", Vector3(-122.8, 1.7, 1), Vector3(-118, 1.7, 1), Vector3(-100, 1.7, 10), Vector3(-128, 0, 1)], ["pond", Vector3(120.5, 1.7, 2), Vector3(116, 1.7, 2), Vector3(108, 1.7, 2), Vector3(130, 0, 2)], ["stairs", Vector3(0, 1.7, -55), Vector3(0, 1.7, -30), Vector3(0, 1.7, 5), Vector3(0, 2, -60)], ["sea", Vector3(0, 2, 80), Vector3(0, 1.7, 60), Vector3(0, 1.7, 25), Vector3(0, 0, 200)]]:
		var got := []
		for i in [1, 2, 3]: got.append((await hear.call("island", row[i], row[4], 8 if row[0] == "sea" else 1))[1])
		var ok: bool = got[0] > got[1] and got[1] > got[2] and got[0] > 0.01
		bad += int(not ok)
		print("HEARD %s near %.4f  middle %.4f  far %.4f  %s" % [row[0], got[0], got[1], got[2], "ok" if ok else "BAD"])
	var l: Vector2 = (await hear.call("island", Vector3(14, 1.7, -44), Vector3(14, 1.7, -30)))[0]
	print("SIDES fountain on the right hand: left %.4f right %.4f" % [l.x, l.y])
	bad += int(l.y <= l.x)
	var quiet: float = (await hear.call("hall", Vector3(0, 1.7, 6), Vector3(0, 2, 0)))[1]
	print("INDOORS %.5f" % quiet)
	bad += int(quiet > 0.0005)
	print("WATERS bad ", bad)
	get_tree().quit(bad)

# hark <list> : the sound that belongs to `film`'s pictures: walks the same paths in real time and keeps what is heard, one file per row
func hark(a: Array) -> void:
	game.menu.open.visible = false
	game.walking = true
	game.story.pause(true)
	game.player.set_script(load("res://tests/still.gd"))
	game.player.game = game
	game.folk.set_process(false)
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, rec)
	AudioServer.set_bus_volume_db(0, -80.0)
	for s: String in FileAccess.get_file_as_string(a[0]).strip_edges().split("\n"):
		var q := s.split(" ", false)
		var n := func(i: int) -> Vector3: return Vector3(float(q[i]), float(q[i + 1]), float(q[i + 2]))
		game.player.at = Transform3D(Basis(), n.call(3)).looking_at(n.call(9))
		await game.open_place(q[1])
		await wait(1.5)
		rec.set_recording_active(true)
		var t := 0.0
		while t < float(q[16]) + 0.1:
			var k := clampf(t / float(q[16]), 0.0, 1.0)
			var e := k * k * (3.0 - 2.0 * k)
			game.player.at = Transform3D(Basis(), n.call(3).lerp(n.call(6), e)).looking_at(n.call(9).lerp(n.call(12), e))
			await get_tree().process_frame
			t += get_process_delta_time()
		rec.set_recording_active(false)
		rec.get_recording().save_to_wav("%s/%s.wav" % [out, q[0]])
		print("HARK ", q[0])
	get_tree().quit()

# seaside : the sea's gain and what comes out, half second by half second, near and further off
func seaside(_a: Array) -> void:
	game.menu.open.visible = false
	game.walking = true
	game.story.pause(true)
	game.player.set_script(load("res://tests/still.gd"))
	game.player.game = game
	game.folk.set_process(false)
	var cap := AudioEffectCapture.new()
	cap.buffer_length = 2.0
	AudioServer.add_bus_effect(0, cap)
	AudioServer.set_bus_volume_db(0, -80.0)
	for z: float in [103.0, 80.0]:
		game.player.at = Transform3D(Basis(), Vector3(0, 1.9, z)).looking_at(Vector3(0, 0, 200))
		await game.open_place("island")
		await wait(1.0)
		var line := ""
		var sum := 0.0
		for t in 24:
			cap.clear_buffer()
			await wait(0.5)
			var b := cap.get_buffer(cap.get_frames_available())
			var s := 0.0
			for v in b: s += v.length_squared()
			sum += s / maxi(1, b.size())
			line += " %.2f/%.3f" % [game.world.water.loops.sea[3], sqrt(s / maxi(1, b.size()))]
		print("SEA ", z, " mean ", sqrt(sum / 24), " gain/level", line)
	get_tree().quit()

# beds : lying in a bedroom, seen from the side at mattress height
func beds(_a: Array) -> void:
	await begin_walk()
	var q: Dictionary = game.ground.j.seats.filter(func(s: Dictionary) -> bool: return s.kind == "lie")[0]
	await into({"zone": q.zone, "x": q.x, "y": q.y, "h": q.h, "yaw": q.yaw})
	game.player.seated(q)
	await wait(2.0)
	await snap("mv_bed_player")
	game.set_process(false)      # hold still, and look from the side
	game.cam.fov = 45.0
	game.cam.global_transform = Transform3D(Basis(), Vector3(-3.9, 1.15, -1.9)).looking_at(Vector3(-1.1, 0.80, -2.9))
	RenderingServer.global_shader_parameter_set("beam_k", 0.0)
	await wait(0.3)
	await snap("mv_bed_side")
	for n: String in ["Head", "Hips", "LeftUpLeg", "LeftFoot", "LeftHand", "RightHand"]:
		var k: int = game.iris._bones.find_bone(n)
		if k >= 0: print("BONE ", n, " ", game.iris._bones.to_global(game.iris._bones.get_bone_global_pose(k).origin))
	print("BED h ", q.h, " cam ", q.cam)
	game.cam.global_transform = Transform3D(Basis(), Vector3(-1.1, 1.5, -0.2)).looking_at(Vector3(-1.1, 0.75, -3.0))
	await wait(0.3)
	await snap("mv_bed_foot")
	get_tree().quit()

# Into the pool from every side, walking, running, at a slant, crouched and through her eyes; then along the edge, out again, and stopping short.
func plunge(_a: Array) -> void:
	var p: Node = game.player
	var i: Node3D = game.iris
	Settings.put("others", false)
	await begin_walk()
	var w: Dictionary = game.ground.j.swim
	var tally := []
	for side in 4:
		var out := Vector2.from_angle(side * PI / 2)
		var edge: float = w.hx if side % 2 == 0 else w.hy
		for how: String in ["walk", "run", "slant", "crouch", "eyes", "corner", "along", "stop"]:
			var over := out.rotated(PI / 2)
			var off: float = {"corner": (w.hy if side % 2 == 0 else w.hx) - 0.2}.get(how, 2.2)
			var from: Vector2 = Vector2(w.x, w.y) + out * (edge + (0.40 if how == "along" else 1.0)) + over * off
			var way: Vector2 = -over if how == "along" else (-out).rotated(0.7) if how == "slant" else -out
			var up: float = game.ground.height("island", from.x, from.y, 0.2)
			if game.ground.blocked("island", from.x, from.y, up):
				print("side %d %s: something stands there" % [side, how])
				continue
			p.halt()
			p.arrive({"zone": "island", "x": from.x, "y": from.y, "h": up, "yaw": way.angle()})
			p.x = from.x
			p.y = from.y
			Settings.put("eyes", how == "eyes")
			await get_tree().process_frame
			press(KEY_W, true)
			if how == "run": press(KEY_SHIFT, true)
			if how == "crouch": press(KEY_C, true)
			var t := 0.0
			var jumped := 0
			var hopped := false
			var began := 0.0
			var was := ""
			var fell := false
			while t < (1.0 if how == "along" else 9.0):
				await get_tree().process_frame
				t += get_process_delta_time()
				if p.doing == "leap" and was != "leap":
					jumped += 1
					began = t
				if not is_nan(p.air): hopped = true
				if p.swim and p.doing == "" and jumped == 0: fell = true
				was = p.doing
				if how == "stop" and p.doing == "go": press(KEY_W, false)
				if p.swim and p.doing == "" and jumped: break
			var end := "jumped %d after %.2f s, plain hop %s, fell in %s, in water %s, clip %s" % [jumped, began, hopped, fell, p.swim, i._clip]
			var good: bool = (jumped == 0 and not p.swim) if how == "along" else (jumped == 1 and p.swim and not hopped and not fell)
			print("ok   " if good else "FAIL ", "side %d %s: " % [side, how], end)
			for k in [KEY_W, KEY_SHIFT, KEY_C]: press(k, false)
			if how == "walk":                        # and out the way she came
				p.yaw = out.angle()
				press(KEY_W, true)
				t = 0.0
				var again := false
				while t < 9.0:
					await get_tree().process_frame
					t += get_process_delta_time()
					if p.doing == "leap": again = true
					if not p.swim and p.doing == "" and t > 5.5: break
				press(KEY_W, false)
				print("ok   " if not p.swim and not again else "FAIL ", "side %d out again, on dry land %s, jumped back %s" % [side, not p.swim, again])
	Settings.put("eyes", false)
	get_tree().quit()

# Out of the pool: every side, near corners, at a slant, along the wall, keys let go, called off, someone in the way, and in and out again. Any joint that jumps between frames is told with the time in the clip.
func ashore(_a: Array) -> void:
	var p: Node = game.player
	var i: Node3D = game.iris
	Settings.put("others", false)
	await begin_walk()
	var b: Skeleton3D = i._bones
	var w: Dictionary = game.ground.j.swim
	var go := func(name_: String, from: Vector2, way: Vector2, let: bool, secs: float) -> Dictionary:
		p.halt()
		p.arrive({"zone": "island", "x": from.x, "y": from.y, "h": 0.0, "yaw": way.angle()})
		p.x = from.x
		p.y = from.y
		p.h = p.BOTTOM
		p.swim = true
		p.vz = 0.0
		await wait(0.4)
		press(KEY_W, true)
		var r := {"climbs": 0, "leaps": 0, "popped": false, "worst": 0.0, "when": "", "low": 9.0}
		var last := []
		var was := ""
		var eye := Vector3.ZERO
		var t := 0.0
		while t < secs:
			await get_tree().process_frame
			t += get_process_delta_time()
			if p.doing == "climb" and was != "climb": r.climbs += 1
			if p.doing == "leap" and was != "leap": r.leaps += 1
			if not p.swim and r.climbs == 0: r.popped = true
			if let and p.doing == "go": press(KEY_W, false)
			var now := []
			for m in ["Hips", "Head", "LeftToeBase", "RightToeBase", "LeftHand", "RightHand"]: now.append(b.global_transform * b.get_bone_global_pose(b.find_bone(m)).origin)
			if last.size() and (p.doing == "climb" or was == "climb"):
				for m in 6:
					var far: float = now[m].distance_to(last[m])
					if far > r.worst:
						r.worst = far
						r.when = "%s>%s joint %d at %.2f" % [was, p.doing, m, i.act_time() if i.act else -1.0]
			last = now
			was = p.doing
			if r.climbs and p.doing == "" and t > secs - 1.0: break
		press(KEY_W, false)
		return r
	var say := func(n: String, good: bool, r: Dictionary) -> void:
		print("ok   " if good else "FAIL ", n, "  climbs %d, jumped back %d, popped up %s, dry %s, at %.2f %.2f h %.2f, fastest joint %.3f m a frame, %s" % [r.climbs, r.leaps, r.popped, not p.swim, p.x, p.y, p.h, r.worst, r.when])
	for side in 4:
		var out := Vector2.from_angle(side * PI / 2)
		var over := out.rotated(PI / 2)
		var edge: float = w.hx if side % 2 == 0 else w.hy
		var half: float = w.hy if side % 2 == 0 else w.hx
		for how: String in ["held", "let go", "corner", "slant", "eyes", "along", "close"]:
			var from: Vector2 = Vector2(w.x, w.y) + out * (edge - (0.15 if how == "close" else 0.5 if how == "along" else 1.4)) + over * (half - 0.35 if how == "corner" else 0.0)
			var way := out.rotated(0.8) if how == "slant" else over if how == "along" else out
			Settings.put("eyes", how == "eyes")
			var r: Dictionary = await go.call(how, from, way, how == "let go", 2.0 if how == "along" else 7.0)
			var good: bool = (r.climbs == 0 and p.swim) if how == "along" else (r.climbs == 1 and r.leaps == 0 and not r.popped and not p.swim and absf(p.h - 0.2) < 0.25 and not game.ground.blocked(p.zone, p.x, p.y, p.h))
			say.call("side %d %s:" % [side, how], good, r)
	Settings.put("eyes", false)
	p.arrive({"zone": "island", "x": w.x, "y": w.y, "h": 0.0, "yaw": 0.0})
	p.x = w.x + w.hx - 0.7
	p.y = w.y
	p.h = p.BOTTOM
	p.swim = true
	await wait(0.4)
	await tap(KEY_SPACE)
	await wait(4.5)
	print("ok   " if not p.swim and p.doing == "" else "FAIL ", "space at the wall climbs out")
	# something standing on the rim: she still gets out
	var c := PackedFloat32Array([0, w.x + w.hx + 0.6, w.y, 0.5, 0.35, 1, 0, 0.0, 1.8, 0, 0])
	var cell := Vector2i(floori(c[1] / 4), floori(c[2] / 4))
	var kept: Array = game.ground.grids.island.get(cell, [])
	game.ground.grids.island[cell] = kept + [c]
	var r2: Dictionary = await go.call("blocked", Vector2(w.x + w.hx - 1.4, w.y), Vector2.RIGHT, false, 4.0)
	print("rim blocked ahead: climbs %d, at %.2f %.2f, still free to move: " % [r2.climbs, p.x, p.y], p.doing == "")
	game.ground.grids.island[cell] = kept
	p.yaw = PI / 2
	press(KEY_W, true)
	await wait(1.0)
	print("ok   " if p.pace.length() > 0.5 or not p.swim else "FAIL ", "and she can go another way")
	press(KEY_W, false)
	# in and out, over and over, on one key
	for n in 3:
		p.arrive({"zone": "island", "x": w.x + w.hx + 1.0, "y": w.y, "h": 0.2, "yaw": PI})
		press(KEY_W, true)
		var seen := []
		var t := 0.0
		while t < 24.0:
			await get_tree().process_frame
			t += get_process_delta_time()
			if p.doing != "" and (seen.is_empty() or seen[-1] != p.doing): seen.append(p.doing)
			if "climb" in seen and p.doing == "": break
		await wait(1.0)
		press(KEY_W, false)
		print("ok   " if not p.swim and seen == ["go", "turn", "leap", "go", "turn", "climb"] else "FAIL ", "across the pool on one key, %d: %s in %.1f s, dips %d, wet %.0f" % [n, seen, t, p.dips, p.wet])
	get_tree().quit()

# Where water hangs from her, for drips.gd: the ends of every lock and the braid, fingertips, and the hem all round. Run again if her shape changes.
func hang(_a: Array) -> void:
	var i: Node3D = game.iris
	var b: Skeleton3D = i._bones
	var skin: Skin = i._mesh.skin
	var best := {}
	for s in i._mesh.mesh.get_surface_count():
		var arr: Array = i._mesh.mesh.surface_get_arrays(s)
		var per: int = arr[Mesh.ARRAY_BONES].size() / arr[Mesh.ARRAY_VERTEX].size()
		for v in arr[Mesh.ARRAY_VERTEX].size():
			var top := 0
			for w in per:
				if arr[Mesh.ARRAY_WEIGHTS][v * per + w] > arr[Mesh.ARRAY_WEIGHTS][v * per + top]: top = w
			var k: int = arr[Mesh.ARRAY_BONES][v * per + top]
			var n: String = skin.get_bind_name(k) if skin.get_bind_name(k) != &"" else b.get_bone_name(skin.get_bind_bone(k))
			var p: Vector3 = arr[Mesh.ARRAY_VERTEX][v]
			var cell := ""
			if n.begins_with("Hair") and int(n.get_slice("_", 1)) >= 5: cell = "%s %d %d" % [n.get_slice("_", 0), roundi(p.x / 0.045), roundi(p.z / 0.045)]
			elif n == "Braid_8" or n.contains("Hand") and n.ends_with("3") and not n.contains("Thumb"): cell = n
			elif p.y > 0.70 and p.y < 0.80 and Vector2(p.x, p.z).length() > 0.163 and not n.contains("Arm") and not n.contains("Hand") and not n.begins_with("Braid"): cell = "hem %d" % roundi(atan2(p.z, p.x) / TAU * 12.0)
			if cell != "" and (not best.has(cell) or p.y < best[cell][1].y): best[cell] = [n, p]
	for c: String in best:
		if c.begins_with("Hair") and best[c][1].y > 1.02: continue
		var at: Vector3 = b.get_bone_global_rest(b.find_bone(best[c][0])).affine_inverse() * best[c][1]
		print("POINT %s | %s | %s | y %.3f" % [c, best[c][0], at.snappedf(0.001), best[c][1].y])
	get_tree().quit()

# Drips close up: her hair ends and the floor under her, at several moments.
func drops(a: Array) -> void:
	var p: Node = game.player
	Settings.put("others", false)
	if a.has("night"): Settings.put("hour", "night")
	await begin_walk()
	var w: Dictionary = game.ground.j.swim
	p.arrive({"zone": "island", "x": w.x + w.hx + 1.6, "y": w.y, "h": 0.0, "yaw": 0.0 if not a.has("front") else PI})
	await wait(1.5)
	var c := Camera3D.new()
	game.view.add_child(c)
	c.fov = 40.0
	p.wet = p.DRIP + p.DRY
	var t := 0.0
	var at: Vector3 = game.iris.global_position
	var worst := 0
	for s: float in [0.25, 1.0, 3.0, 6.0, 12.0, 19.0]:
		while t < s:
			await get_tree().process_frame
			t += get_process_delta_time()
			var u := Time.get_ticks_usec()
			p.drips.run(0.0, 1.0, 1.0, p.h)
			worst = maxi(worst, Time.get_ticks_usec() - u)
		for v in [["hair", Vector3(-1.2, 0.95, 0.35), Vector3(0, 0.85, 0)], ["floor", Vector3(-1.1, 0.7, 0.9), Vector3(0, 0.1, 0)]]:
			c.look_at_from_position(at + v[1], at + v[2])
			c.make_current()
			await snap("zoom_dr_%s_%02d" % [v[0], int(s * 4)])
		game.cam.make_current()
		await snap("zoom_dr_game_%02d" % int(s * 4))
		print("%.1f s: in the air %d, beads and drops drawn %d" % [t, p.drips.count(), p.drips._beads.visible_instance_count])
	# walking: the trail she leaves, then back in the pool and in another place
	p.wet = p.DRIP + p.DRY - 2.0
	press(KEY_W, true)
	await wait(2.2)
	await snap("zoom_dr_walk")
	press(KEY_W, false)
	c.look_at_from_position(game.iris.global_position + Vector3(-2.6, 1.5, 1.2), game.iris.global_position + Vector3(-1.2, 0, 0))
	c.make_current()
	await snap("zoom_dr_trail")
	game.cam.make_current()
	Settings.put("eyes", true)
	await wait(0.6)
	await snap("zoom_dr_eyes")
	Settings.put("eyes", false)
	p.arrive({"zone": "dorm", "x": 0.0, "y": 0.0, "h": 0.0, "yaw": 0.0})
	await get_tree().process_frame
	print("another place: in the air %d" % p.drips.count())
	p.wet = 0.0
	await wait(1.5)
	print("dry: in the air %d, drawn %s" % [p.drips.count(), p.drips.get_child(0).visible])
	print("longest redraw %d us" % worst)
	get_tree().quit()

# What the drips cost a frame: standing dry, then in the heaviest pour.
func dripcost(_a: Array) -> void:
	var p: Node = game.player
	Settings.put("others", false)
	await begin_walk()
	var w: Dictionary = game.ground.j.swim
	p.arrive({"zone": "island", "x": w.x + w.hx + 1.6, "y": w.y, "h": 0.0, "yaw": 0.0})
	await wait(2.0)
	var v: RID = game.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(v, true)
	for turn in 3:
		for wet: float in [0.0, 24.5]:
			p.wet = wet
			await wait(0.8 if wet > 0.0 else 1.5)
			var gpu := []
			var cpu := []
			for n in 90:
				if wet > 0.0: p.wet = 24.0
				await get_tree().process_frame
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(v))
				cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			gpu.sort()
			cpu.sort()
			print("wet %.0f: gpu %.2f ms, code %.2f ms, in the air %d, %d frames a second" % [wet, gpu[45], cpu[45], p.drips.count(), Engine.get_frames_per_second()])
	get_tree().quit()
