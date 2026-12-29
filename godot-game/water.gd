# All the water on the island: surfaces, fountain jets, falling sheets, flying drops, and the sound each makes, louder the closer you are.
extends Node3D
const Paint := preload("res://paint.gd")
const N := 44.0                     # the fountain stands this far north
var on := true
var ripples := preload("res://ripples.gd").new()
var _rose: Texture2D

static func _m(shader: String, set_: Dictionary, order := 0) -> ShaderMaterial:
	var m := Paint.mat(shader, set_)
	m.render_priority = order
	return m

# ---------- shapes ----------
static func _made(tool: SurfaceTool) -> ArrayMesh:
	tool.index()
	return tool.commit()

static func _disc(r: float, at: Vector3, sides := 64) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	t.set_normal(Vector3.UP)
	for i in sides:
		for a: float in [-1.0, float(i + 1), float(i)]:
			var q := a / sides * TAU
			t.add_vertex(at if a < 0.0 else at + Vector3(cos(q), 0, sin(q)) * r)
	return _made(t)

static func _flat(x: float, z0: float, z1: float, y: float) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	t.set_normal(Vector3.UP)
	for p: Array in [[-x, z0], [x, z0], [x, z1], [-x, z0], [x, z1], [-x, z1]]:
		t.add_vertex(Vector3(p[0], y, p[1]))
	return _made(t)

# A sheet of water. edge(across 0-1) gives [where it leaves, the way it is thrown]; it falls to `floor_`.
static func _sheet(t: SurfaceTool, edge: Callable, wide: float, floor_: float, throw_: float, own: float) -> void:
	var cols := maxi(6, int(wide * 2.4))
	const ROWS := 12
	var at := func(i: int, j: int) -> void:
		var e: Array = edge.call(float(i) / cols)
		var from: Vector3 = e[0]
		var y := (from.y - floor_) * j / ROWS
		t.set_normal(e[1])
		t.set_uv(Vector2(wide * i / cols, y))
		t.set_uv2(Vector2(from.y - floor_, own))
		t.add_vertex(from - Vector3(0, y, 0) + (e[1] as Vector3) * throw_ * sqrt(maxf(0.0, y)))
	for i in cols:
		for j in ROWS:
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				at.call(i + q[0], j + q[1])

static func _circle(r: float, y: float) -> Callable:
	return func(k: float) -> Array:
		var d := Vector3(cos(k * TAU), 0, sin(k * TAU))
		return [Vector3(0, y, -N) + d * r, d]

static func _line(x0: float, x1: float, y: float, z: float) -> Callable:
	return func(k: float) -> Array: return [Vector3(lerpf(x0, x1, k), y, z), Vector3(0, 0, 1)]

const JETS := 16
const JET := [6.62, 3.95, 0.58, 1.62]      # leaves at this distance from the middle, lands at this one, height of the water, how high it goes
static func _jets() -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in JETS:
		var a := TAU * i / JETS
		var out := Vector3(cos(a), 0, sin(a))
		for k in 3:
			var hi: float = JET[3] * r.randf_range(0.93, 1.05)
			var up := sqrt(19.6 * hi)
			var secs := up / 4.9
			var v: Vector3 = -out * (JET[0] - JET[1] + r.randf_range(-0.16, 0.16)) / secs + out.cross(Vector3.UP) * r.randf_range(-0.07, 0.07) + Vector3(0, up, 0)
			var o := Vector3(0, JET[2], -N) + out * JET[0]
			for j in 22:
				for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var s: float = secs * (j + q[1]) / 22.0
					t.set_normal((v - Vector3(0, 9.8 * s, 0)).normalized())
					t.set_uv(Vector2(q[0], s))
					t.set_uv2(Vector2(secs, i * 3.7 + k * 11.3))
					t.add_vertex(o + v * s - Vector3(0, 4.9 * s * s, 0))
	return _made(t)

# ---------- drops and mist ----------
var _r := RandomNumberGenerator.new()
func _drop(a: PackedFloat32Array, p: Vector3, v: Vector3, size: float, secs: float, mist := false) -> void:
	a.append_array([size, 0, 0, p.x, 0, secs, 0, p.y, 0, 0, 2.0 if mist else 1.0, p.z, v.x, v.y, v.z, _r.randf()])

# Water landing on water at p throws up little arcs; now and then a breath of mist.
func _land(a: PackedFloat32Array, p: Vector3, out: Vector3, hard: float, drops: int, mist: int) -> void:
	for i in drops:
		var up := _r.randf_range(0.7, 2.3) * hard
		var way := (Vector3(_r.randfn(0, 1), 0, _r.randfn(0, 1)) * 0.5 + out * _r.randf_range(0.0, 0.9)) * hard * 0.55
		_drop(a, p + Vector3(_r.randfn(0, 0.07), 0.01, _r.randfn(0, 0.07)), way + Vector3(0, up, 0), _r.randf_range(0.006, 0.017), up / 4.9)
	for i in mist:
		_drop(a, p + Vector3(_r.randfn(0, 0.2), 0.12, _r.randfn(0, 0.2)), out * 0.16 + Vector3(0, _r.randf_range(0.25, 0.6), 0), _r.randf_range(0.16, 0.34), _r.randf_range(1.2, 2.2), true)

func _spray(node: Node3D, a: PackedFloat32Array, box: AABB) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = QuadMesh.new()
	many.instance_count = a.size() / 16
	many.buffer = a
	many.custom_aabb = box
	var q := MultiMeshInstance3D.new()
	q.name = "drops"
	q.multimesh = many
	q.material_override = _m("drip", {}, 1)
	q.layers = 2
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.visibility_range_end = 60.0
	node.add_child(q)

func _ready() -> void:
	add_child(ripples)

# ---------- putting it in place, as each part of the island loads ----------
func dress(part: String, node: Node3D) -> void:
	if not on or not part.begins_with("isl_"):
		return
	_r.seed = hash(part)
	match part:
		"isl_far":
			for q: MeshInstance3D in node.find_children("sea_*", "MeshInstance3D", true, false):
				q.material_override = _m("sea", {"shore": load("res://world/paint/shore.res"), "sea": load("res://world/paint/sea_waves.res")}, -2)
				q.layers = 2 | q.layers
		"isl_park":
			_give(node, "pond", {"body": 3, "round_": true, "shape": Vector4(130.0, -2.0, 9.0, 5.6), "deep": 0.95, "chop": 0.55, "drift": Vector2(-0.10, 0.03), "murk": Vector3(0.95, 0.50, 0.75), "body_c": Vector3(0.020, 0.045, 0.030)})
		"isl_pool":
			if _rose == null:
				_rose = load("res://world/tex/g_rose_b1981339210.res")
			_give(node, "po_pw", {"body": 1, "shape": Vector4(-128, 1.0, 4.6, 9.5), "deep": 1.45, "chop": 1.0, "rose": _rose, "murk": Vector3(0.46, 0.105, 0.055), "body_c": Vector3(0.010, 0.085, 0.105), "line_": Vector4(-128.9, -127.1, 10.36, 1.0)})
			for q: MeshInstance3D in node.find_children("po_pw_*", "MeshInstance3D", true, false):
				ripples.looks = q.material_override
			var t := SurfaceTool.new()
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
			_sheet(t, _line(-128.9, -127.1, 1.05, -10.60), 1.8, 0.05, 0.17, 3.0)
			_swap(node, "po_c_fall", _made(t), _m("fall", {"slip": 0.7}))
			var a := PackedFloat32Array()
			for i in 16:
				_land(a, Vector3(_r.randf_range(-128.85, -127.15), 0.06, -10.40), Vector3(0, 0, 1), 0.72, 7, 1 if i % 3 == 0 else 0)
			_spray(node, a, AABB(Vector3(-130.5, -0.2, -11.5), Vector3(5, 3, 4)))
		"isl_fountain":
			_fountain(node)

func _give(node: Node3D, name_: String, set_: Dictionary) -> void:
	for q: MeshInstance3D in node.find_children(name_ + "_*", "MeshInstance3D", true, false):
		q.material_override = _m("water", set_, -2)
		q.layers = 2 | q.layers

func _swap(node: Node3D, name_: String, mesh: Mesh, m: Material) -> void:
	for q: MeshInstance3D in node.find_children(name_ + "_*", "MeshInstance3D", true, false):
		q.visible = false
	_put(node, mesh, m, "new_" + name_)

func _put(node: Node3D, mesh: Mesh, m: Material, name_: String) -> void:
	Paint._add(node, mesh, m, name_, 3)

func _fountain(node: Node3D) -> void:
	for n: String in ["fo_water", "fo_jet"]:
		for q: MeshInstance3D in node.find_children(n + "_*", "MeshInstance3D", true, false):
			q.visible = false
	var stone := {"body": 2, "murk": Vector3(0.85, 0.27, 0.14), "body_c": Vector3(0.010, 0.068, 0.105)}
	var put := func(mesh: Mesh, more: Dictionary, n: String) -> void:
		more.merge(stone)
		_put(node, mesh, _m("water", more, -2), n)
	put.call(_disc(7.05, Vector3(0, 0.579, -N)), {"round_": true, "shape": Vector4(0, N, 7.05, 7.05), "deep": 0.50, "chop": 0.62, "ring_": 3.52, "jets": float(JETS), "jet_r": JET[1]}, "basin")
	put.call(_disc(2.98, Vector3(0, 3.085, -N)), {"round_": true, "shape": Vector4(0, N, 2.98, 2.98), "deep": 0.28, "ring_": 1.98}, "bowl")
	put.call(_disc(1.58, Vector3(0, 4.805, -N)), {"round_": true, "shape": Vector4(0, N, 1.58, 1.58), "deep": 0.25, "chop": 0.9}, "bowl_top")
	var falls := SurfaceTool.new()
	falls.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sheet(falls, _circle(3.36, 3.13), TAU * 3.36, 0.57, 0.10, 0.0)
	_sheet(falls, _circle(1.88, 4.84), TAU * 1.88, 3.07, 0.08, 1.0)
	_swap(node, "fo_c_fall", _made(falls), _m("fall", {"slip": 0.55}))
	_put(node, _jets(), _m("jet", {}, 1), "jets")
	var a := PackedFloat32Array()
	for i in 90:
		var d := Vector3(cos(i * TAU / 90), 0, sin(i * TAU / 90))
		_land(a, Vector3(0, 0.58, -N) + d * 3.52, d, 0.8, 2, 1 if i % 5 == 0 else 0)
		if i % 2 == 0:
			_land(a, Vector3(0, 3.09, -N) + d * 1.98, d, 0.6, 1, 0)
	for i in JETS:
		var d := Vector3(cos(i * TAU / JETS), 0, sin(i * TAU / JETS))
		_land(a, Vector3(0, 0.58, -N) + d * JET[1], -d * 0.4, 0.8, 7, 1)
		var up := sqrt(19.6 * JET[3])
		for k in 7:      # loose drops flying along with the stream
			_drop(a, Vector3(0, JET[2], -N) + d * JET[0], -d * (JET[0] - JET[1]) / (up / 4.9) * _r.randf_range(0.94, 1.06) + Vector3(_r.randfn(0, 0.06), up * _r.randf_range(0.93, 1.05), _r.randfn(0, 0.06)), _r.randf_range(0.005, 0.011), up / 4.9)
	# the great stairs: six pools, each running over into the next
	var steps := SurfaceTool.new()
	steps.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var w := 8.6 - 0.75 * i
		var z := -57.9 - 3.2 * i
		var y := 2.06 + 2.0 * i
		put.call(_flat(w, z - 3.4, z, y), {"shape": Vector4(0, 1.7 - z, w, 1.7), "deep": 0.30, "drift": Vector2(0, -0.38), "chop": 0.9, "lip": 1.0, "line_": Vector4(-w + 0.75, w - 0.75, 3.05 - z, 1.0 if i < 5 else 0.0)}, "step")
		_sheet(steps, _line(-w, w, y + 0.005, z + 0.02), 2.0 * w, y - 2.05, 0.075, 5.0 + i)
		for k in int(w * 9.0):
			_land(a, Vector3(_r.randf_range(-w, w), y - 1.98, z + 0.15), Vector3(0, 0, 1), 0.8, 3, 1 if k % 9 == 0 else 0)
	_put(node, _made(steps), _m("fall", {"slip": 0.5, "cling": 1.0}), "steps_fall")
	_put(node, _flat(8.6, -57.9, -57.15, 0.018), _m("water", {"body": 4, "shape": Vector4(0, 57.5, 8.6, 0.375), "deep": 0.05, "chop": 0.8, "drift": Vector2(0.3, 0), "murk": stone.murk, "body_c": stone.body_c, "line_": Vector4(-8.6, 8.6, 57.72, 1.0)}, -2), "runnel")
	_spray(node, a, AABB(Vector3(-10, -0.5, -76), Vector3(20, 16, 40)))

# ---------- sound ----------
# Each is a loop made by tools/make_water.py. gain: right beside it   reach: metres until it is gone
const SOUNDS := {"fountain": [0.62, 46.0], "cascade": [0.66, 48.0], "spout": [0.30, 20.0], "pool": [0.26, 16.0], "pond": [0.24, 17.0], "sea": [0.34, 55.0]}
var loops := {}            # name -> [player, panner, filter, gain now]
var _shore := PackedVector2Array()
var _heard := 9.0          # seconds since the world last moved: silent while the story or a menu is on

func _voices() -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sound/water.json"))
	var data := FileAccess.get_file_as_bytes("res://sound/water.bin")
	for p: Array in JSON.parse_string(FileAccess.get_file_as_string("res://world/map.json")).shore:
		_shore.append(Vector2(p[0], p[1]))
	for n: String in SOUNDS:
		var s := AudioStreamWAV.new()
		s.format = AudioStreamWAV.FORMAT_16_BITS
		s.stereo = true
		s.mix_rate = int(info.rate)
		s.data = data.slice(int(info.index[n][0]) * 4, int(info.index[n][0] + info.index[n][1]) * 4)
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(info.index[n][1])
		var bus := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus, "Water " + n)
		AudioServer.set_bus_send(bus, "Master")
		var side := AudioEffectPanner.new()
		var dull := AudioEffectLowPassFilter.new()
		AudioServer.add_bus_effect(bus, dull)
		AudioServer.add_bus_effect(bus, side)
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.bus = "Water " + n
		p.volume_linear = 0.0
		add_child(p)
		loops[n] = [p, side, dull, 0.0]

# The nearest spot of each piece of water to p (x, north).
func nearest(n: String, p: Vector2) -> Vector2:
	match n:
		"fountain": return Vector2(0, N) + (p - Vector2(0, N)).limit_length(5.0)
		"cascade": return Vector2(clampf(p.x, -8, 8), clampf(p.y, 58, 74))
		"spout": return Vector2(clampf(p.x, -128.9, -127.1), 10.4)
		"pool": return Vector2(clampf(p.x, -132.6, -123.4), clampf(p.y, -8.5, 10.5))
		"pond": return Vector2(130, -2) + ((p - Vector2(130, -2)) / Vector2(9, 5.6)).limit_length(1.0) * Vector2(9, 5.6)
	var best := Vector2(1e6, 0)
	for i in _shore.size():
		var q := Geometry2D.get_closest_point_to_segment(p, _shore[i], _shore[(i + 1) % _shore.size()])
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return p if not Geometry2D.is_point_in_polygon(p, _shore) else best

static func loudness(n: String, d: float) -> float:
	var k := clampf(1.0 - d / (SOUNDS[n][1] as float), 0.0, 1.0)
	return SOUNDS[n][0] * k * k / (1.0 + d * 0.10)

var _at := Vector3(1e9, 0, 0)
var _want := {}
func tick(eye: Vector3, right: Vector3, outside: bool) -> void:
	if not on:
		return
	if loops.is_empty():
		_voices()
	_heard = 0.0
	if eye.distance_to(_at) > 0.15 or _want.is_empty() or _want.out != outside or _want.right.dot(right) < 0.999:
		_at = eye
		_want = {"out": outside, "right": right}
		var p := Vector2(eye.x, -eye.z)
		for n: String in SOUNDS:
			var q := nearest(n, p)
			var flat := Vector3(q.x - p.x, 0, p.y - q.y)
			var d := Vector2(flat.length(), maxf(0.0, eye.y - 1.8) * 0.7).length()
			_want[n] = [loudness(n, d) if outside else 0.0, flat.normalized().dot(right) * 0.75 * d / (d + 3.5), 17000.0 / (1.0 + d / 9.0)]

func _process(dt: float) -> void:
	_heard += dt
	for n: String in loops:
		var l: Array = loops[n]
		var p: AudioStreamPlayer = l[0]
		var want: float = _want[n][0] if _heard < 0.25 and _want.has(n) else 0.0
		l[3] = lerpf(l[3], want, 1.0 - exp(-4.0 * dt)) if absf(l[3] - want) > 0.0005 else want
		if l[3] <= 0.0005 and want == 0.0:
			if p.playing:
				p.stream_paused = true
			continue
		if p.stream_paused:
			p.stream_paused = false
		if not p.playing:
			p.play(randf() * 5.0)
		p.volume_linear = l[3]
		if _want.has(n):
			l[1].pan = lerpf(l[1].pan, _want[n][1], 1.0 - exp(-8.0 * dt))
			l[2].cutoff_hz = lerpf(l[2].cutoff_hz, _want[n][2], 1.0 - exp(-6.0 * dt))
