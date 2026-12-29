# Loads a place, lights it for the time of day, and keeps its plants, butterflies, lamps and water going.
extends Node3D
const PARTS := {"island": ["isl_ground", "isl_far", "isl_south", "isl_hall", "isl_garden", "isl_fountain", "isl_west", "isl_pool", "isl_maze", "isl_park"]}
const ALIAS := {"dining": "inside"}
# haze: colour and thickness of the air   bright: light on see-through and metal things   shaft: sunbeams   mirror: has a polished floor
const LOOKS := {
	"island": {"leak": 1.7, "airy": 0.2, "contrast": 1.25, "expo": 0.25, "haze": [0.88, 0.86, 0.84], "haze_k": 0.0022, "bright": 2.0, "sky": 1.15, "shaft": 0.22, "moss": 0.35, "leafy": 0.7, "near": 2.6},
	"shack": {"cut": [0.6, 1.6], "haze": [0.10, 0.075, 0.05], "haze_k": 0.012, "bright": 0.30, "sky": 3.0, "shaft": 0.12, "flip": true},
	"hall": {"bloom": 1.9, "cut": [1.0, 4.0], "expo": 0.15, "leafy": 1.45, "haze": [0.46, 0.43, 0.42], "haze_k": 0.0035, "bright": 0.8, "sky": 1.0, "shaft": 0.38, "mirror": true, "flip": true},
	"dorm": {"cut": [0.35, 1.2], "expo": 0.3, "leafy": 1.45, "haze": [0.40, 0.36, 0.33], "haze_k": 0.003, "bright": 0.6, "sky": 1.0, "shaft": 0.16, "mirror": true, "flip": true},
	"bed": {"cut": [0.35, 2.0], "leafy": 1.45, "haze": [0.42, 0.38, 0.34], "haze_k": 0.006, "bright": 0.7, "sky": 1.0, "shaft": 0.14},
	"row": {"cut": [0.9, 3.0], "haze": [0.72, 0.70, 0.68], "haze_k": 0.003, "bright": 0.8, "sky": 2.0, "mirror": true},
	"inside": {"cut": [0.9, 2.6], "leafy": 1.45, "haze": [0.46, 0.42, 0.37], "haze_k": 0.004, "bright": 0.6, "sky": 1.0, "shaft": 0.16, "mirror": true},
	"theatre": {"cut": [0.3, 0.9], "expo": 0.35, "leafy": 1.45, "haze": [0.18, 0.15, 0.13], "haze_k": 0.004, "bright": 0.35, "sky": 1.0, "shaft": 0.235, "focus": 0.85},
	"kitchen": {"cut": [0.15, 1.2], "expo": 0.3, "haze": [0.30, 0.26, 0.22], "haze_k": 0.012, "bright": 0.4, "sky": 1.0, "shaft": 0.12, "mirror": true},
	"cellar": {"haze": [0.06, 0.05, 0.04], "haze_k": 0.03, "bright": 0.1, "leak": 0.5},
	"tunnelA": {"haze": [0.035, 0.03, 0.026], "haze_k": 0.045, "bright": 0.08, "leak": 0.4},
	"tunnelB": {"haze": [0.035, 0.03, 0.026], "haze_k": 0.045, "bright": 0.08, "leak": 0.4},
	# the story's town hall, warmed up for sunrise
	"sunrise": {"bloom": 1.9, "cut": [1.0, 4.0], "expo": 0.3, "leafy": 1.45, "haze": [0.52, 0.41, 0.34], "haze_k": 0.0045, "bright": 1.15, "sky": 1.0, "shaft": 0.55, "mirror": true, "flip": true, "wb": [1.07, 0.98, 0.87]},
}
const GLOWS := [Vector3(0.33, 0.13, 0.56), Vector3(0.56, 0.14, 0.35), Vector3(0.60, 0.24, 0.08), Vector3(0.54, 0.42, 0.10)]
var hours: Dictionary
var place := ""              # the scenery now on show
var parts: Array[Node3D] = []
var kept := {}               # places already loaded, newest last
var look: Dictionary = LOOKS.island
var mood: Dictionary
var plain := true            # full daylight, exactly as baked
var _from := "day"
var hour := "day"
var _turn := 1.0
var reflection: Texture2D
var expo := 0.0              # set for main.gd's finish
var ramp: Texture2D
var models := {}             # "0": plain, "1": fine -> list of plant models, by kind and variant
var _drawn := Vector3(1e9, 0, 0)
var _lights := []
var _lamp_img := Image.create(16, 2, false, Image.FORMAT_RGBAF)
var _lamp_tex := ImageTexture.create_from_image(_lamp_img)
var _rip_img := Image.create(8, 1, false, Image.FORMAT_RGBAF)
var _rip_tex := ImageTexture.create_from_image(_rip_img)
var water := preload("res://water.gd").new()          # all the water there is, and its sound
var walkers := preload("res://walkers.gd").new()      # flowers and grass lean away from people
var flies := []
var fly_models: Array[MultiMesh] = []
var halo: MultiMesh
var marks: MultiMesh
var mark_at := []
var spray: MultiMesh
var drops := []
var rings := []
var later := []
var light_at := {}
var time := 0.0
var names: Array
var rays := preload("res://rays.gd").new()
const Paint := preload("res://paint.gd")
const Glass := preload("res://glass.gd")

func _ready() -> void:
	hours = JSON.parse_string(FileAccess.get_file_as_string("res://world/hours.json"))
	RenderingServer.global_shader_parameter_set("nz", load("res://world/tex/noise.res"))
	RenderingServer.global_shader_parameter_set("lamp_t", _lamp_tex)
	RenderingServer.global_shader_parameter_set("rip_t", _rip_tex)
	RenderingServer.global_shader_parameter_set("walk_t", walkers.tex)
	var sky := MeshInstance3D.new()
	sky.mesh = QuadMesh.new()
	sky.mesh.size = Vector2(2, 2)
	sky.extra_cull_margin = 16384.0
	sky.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)
	sky.layers = 3
	sky.material_override = _mat("sky")
	add_child(sky)
	ramp = load("res://world/plants/ramp.res")
	names = JSON.parse_string(FileAccess.get_file_as_string("res://world/plants/names.json"))
	for lib in 2:
		var all := []
		for n: String in names:
			for v in 3:
				var path := "res://world/plants/%s%s%d.res" % ["fine_" if lib else "", n, v]
				if lib and not ResourceLoader.exists(path):
					path = "res://world/plants/%s%d.res" % [n, v]
				if Paint.on and n in Paint.SHAPES:
					all.append(_many(load(Paint.DIR + "%s%d.res" % [n, v]), "leafy", false))
					(get_child(-1) as MultiMeshInstance3D).material_override.set_shader_parameter("puff", 1.0 if n in ["leaf", "blos"] else 0.0)
				elif Paint.on and n in Paint.flowers:
					all.append(_many(load(Paint.DIR + "flower_%s%d.res" % [n, v]), "bloom", false))
				else:
					all.append(_many(load(path), "plant", false) if ResourceLoader.exists(path) else null)
		models[lib] = all
	for v in 3:
		fly_models.append(_many(load("res://world/plants/fly%d.res" % v), "plant", true))
	halo = _many(QuadMesh.new(), "glow", false)
	(get_child(-1) as MultiMeshInstance3D).material_override.set_shader_parameter("soft", 1.0)
	marks = _many(QuadMesh.new(), "glow", false)
	spray = _many(QuadMesh.new(), "spray", false)
	add_child(rays)
	add_child(water)
	water.ripples.drop = _drop
	set_hour("day", true)

func _mat(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	return m

func _many(mesh: Mesh, shader: String, wing: bool) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = mesh
	many.custom_aabb = AABB(Vector3.ONE * -500, Vector3.ONE * 1000)
	var m := _mat(shader)
	if shader == "leafy":
		m.set_shader_parameter("dab", Paint.pic("bushes"))
	if shader in ["plant", "bloom"]:
		m.set_shader_parameter("ramp", ramp)
	if shader == "plant":
		m.set_shader_parameter("wing", wing)
		if wing:
			m.set_shader_parameter("wide", mesh.get_aabb().end.x)
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = 3 if shader in ["plant", "leafy", "bloom"] else 2
	add_child(node)
	return many

# ---------- places ----------
static func model(zone: String) -> String:
	if zone.begins_with("bed"):
		return "bed"
	return ALIAS.get(zone, zone)

func ask(zone: String) -> void:            # start loading in the background
	for p: String in PARTS.get(model(zone), [model(zone)]):
		if not kept.has(p):
			ResourceLoader.load_threaded_request("res://world/zones/%s.scn" % p)

func ready_for(zone: String) -> bool:
	for p: String in PARTS.get(model(zone), [model(zone)]):
		if not kept.has(p) and ResourceLoader.load_threaded_get_status("res://world/zones/%s.scn" % p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true

func show_place(zone: String, as_look := "") -> void:
	var m := model(zone)
	look = LOOKS[as_look if as_look else m]
	if m == place:
		if m == "bed" and Paint.on:
			Paint.bedding(parts[0], zone)
		_light_up()
		return
	place = m
	for p in parts:
		p.visible = false
	parts.clear()
	_lights = []
	flies = []
	light_at = {}
	for p: String in PARTS.get(m, [m]):
		if not kept.has(p):
			var path := "res://world/zones/%s.scn" % p
			var s: PackedScene = ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(path)
			var node: Node3D = s.instantiate()
			add_child(node)
			Paint.dress(p, node)
			water.dress(p, node)
			Glass.dress(p, node)
			for q in node.find_children("*", "MeshInstance3D", true, false):
				if q.is_in_group("mirror"):
					q.mesh.surface_get_material(0).set_shader_parameter("refl", reflection)
			for q in node.find_children("plants_*", "MultiMeshInstance3D", true, false):
				var c := _mat("card")
				var lib := "fine" if q.get_meta("gd") == 1 else "plain"
				c.set_shader_parameter("sheet", load(("res://world/paint/sheet_%s.res" if Paint.on else "res://world/tex/sheet_%s.res") % lib))
				if Paint.on:
					c.set_shader_parameter("leaves", Paint.pic("sheet_leaves"))
					c.set_shader_parameter("sharp", true)
					if Paint.flowers.size():
						c.set_shader_parameter("flowers", Paint.pic("sheet_flowers"))
						c.set_shader_parameter("grown", true)
				c.set_shader_parameter("dims", load(("res://world/paint/dims_%s.res" if Paint.on else "res://world/plants/dims_%s.res") % lib))
				c.set_shader_parameter("rng", node.get_meta("rng"))
				q.material_override = c
			kept[p] = node
		var n: Node3D = kept[p]
		kept.erase(p)
		kept[p] = n                      # newest last
		n.visible = true
		parts.append(n)
		_lights.append_array(n.get_meta("lights"))
		flies.append_array(n.get_meta("flies"))
		light_at.merge(FileAccess.open("res://world/light/%s.dat" % p, FileAccess.READ).get_var())
	if m == "bed" and Paint.on:
		Paint.bedding(parts[0], zone)
	rays.show_for(parts, m)
	var all := light_at.values().map(func(q: Color) -> float: return q.r * 0.3 + q.g * 0.59 + q.b * 0.11)
	all.sort()
	_usual = all[all.size() / 2] if all.size() else 0.6
	while kept.size() > 16:              # hand back memory for places not seen for a while
		var old: String = kept.keys()[0]
		if kept[old].visible:
			break
		kept[old].queue_free()
		kept.erase(old)
	_drawn = Vector3(1e9, 0, 0)
	drops.clear()
	rings.clear()
	later.clear()
	_light_up()

# ---------- time of day ----------
func set_hour(h: String, quick := false) -> void:
	if h != hour or quick:
		_from = hour
		hour = h
		_turn = 1.0 if quick else 0.0
	_light_up()

func _at(h: String) -> Dictionary:
	var a: Dictionary = hours.T[h].duplicate()
	if place == "island":
		a.merge(hours.outside[h], true)
	return a

func _light_up() -> void:
	var under := place.begins_with("cellar") or place.begins_with("tunnel")
	plain = under or (hour == "day" and _turn >= 1.0)
	mood = _at("day" if under else hour)
	if _turn < 1.0 and not under:
		var a := _at(_from)
		var k := smoothstep(0.0, 1.0, _turn)
		for q: String in mood:
			if mood[q] is Array:
				var mix := []
				for i in mood[q].size():
					mix.append(lerpf(a[q][i], mood[q][i], k))
				mood[q] = mix
			else:
				mood[q] = lerpf(a[q], mood[q], k)
	var L := look
	var M := mood
	var put := func(n: String, v: Variant) -> void: RenderingServer.global_shader_parameter_set(n, v)
	var haze := _v(L.haze)
	put.call("haze", haze if plain else haze * _v(M.air))
	put.call("haze_k", L.haze_k)
	put.call("focus", L.get("focus", 0.0))
	put.call("bright", L.bright)
	put.call("moss", L.get("moss", 0.0))
	put.call("leafy", L.get("leafy", 1.0))
	put.call("airy", L.get("airy", 0.0))
	var s := Vector3(0.4, -0.4, 0.8) if parts.is_empty() else parts[0].get_meta("sun") as Vector3
	put.call("sun_l", s)
	put.call("sun_to", Vector3(s.x, s.y, s.z * M.low).normalized())
	put.call("sky_k", L.get("sky", 0.0))
	put.call("star", M.star)
	put.call("moon", M.moon)
	for i in 5:
		put.call("sky%d" % i, _v(M.sky, i * 3))
	put.call("cloud", _v(M.cloud))
	put.call("disc", _v(M.disc))
	put.call("open_l", _v(M.open))
	put.call("m_on", 0.0 if plain else 1.0)
	put.call("m_amb", _v(M.amb))
	put.call("m_sun", _v(M.sun))
	put.call("m_cool", _v(M.cool))
	put.call("m_warm", _v(M.warm))
	var cut: Array = L.get("cut", [0.5, 1.7])
	put.call("m_k", Vector4(M.keep, M.dye, cut[0], cut[1]))
	put.call("glass_gain", _v(M.glass))
	put.call("glass_dye", M.gdye)
	put.call("beam_k", _beam())
	expo = L.get("expo", 0.0) + M.expo + (0.0 if parts.is_empty() else parts[0].get_meta("expo") as float)

static func _v(a: Array, o := 0) -> Vector3:
	return Vector3(a[o], a[o + 1], a[o + 2])

func sun() -> Vector3:                   # Godot direction towards the sun or moon
	var s := Vector3(0.4, -0.4, 0.8) if parts.is_empty() else parts[0].get_meta("sun") as Vector3
	return Vector3(s.x, s.z * lerpf(1.0, mood.low, 0.6), -s.y).normalized()

# How much light falls at a spot: the same baked light as the floor and walls around it.
var _usual := 0.6
func light_near(p: Vector3) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0.0
	var c := Vector2i(floori(p.x), floori(-p.z))
	for x in range(-2, 3):
		for y in range(-2, 3):
			var q: Variant = light_at.get(c + Vector2i(x, y))
			if q != null:
				var w := 1.0 / (0.4 + Vector2(c.x + x + 0.5 - p.x, c.y + y + 0.5 + p.z).length_squared())
				sum += Vector3(q.r, q.g, q.b) * w
				n += w
	var e := sum / n if n > 0.0 else Vector3.ONE * _usual
	var short := _usual * 0.4 - e.dot(Vector3(0.3, 0.59, 0.11))     # over water or in a hole in the samples: never black
	if short > 0.0:
		e += Vector3.ONE * short
	return e if plain else _turned(e)

func _turned(e: Vector3) -> Vector3:
	var M := mood
	var l := e.dot(Vector3(0.3, 0.59, 0.11))
	var g := maxf(e.x, maxf(e.y, e.z))
	var sat := (g - minf(e.x, minf(e.y, e.z))) / maxf(g, 0.001)
	var dyed := g * _v(M.cool).lerp(_v(M.warm), clampf(0.5 + 1.1 * (e.x - e.z) / maxf(g, 0.001), 0.0, 1.0))
	var cut: Array = look.get("cut", [0.5, 1.7])
	return (Vector3.ONE * l).lerp(e, M.keep) * _v(M.amb) * (1.0 - smoothstep(cut[0], cut[1], l)) + (e * _v(M.sun)).lerp(dyed, M.dye * smoothstep(0.10, 0.45, sat)) * smoothstep(cut[0], cut[1], l)

func lamps_near(p: Vector3) -> Vector3:
	var w := Vector3(p.x, -p.z, p.y)
	var s := Vector3.ZERO
	for i in _lamp_n:
		var c := _lamp_img.get_pixel(i, 0)
		var q := (Vector3(c.r, c.g, c.b) - w).length_squared()
		var a := maxf(0.0, 1.0 - q / (c.a * c.a))
		var k := _lamp_img.get_pixel(i, 1)
		s += Vector3(k.r, k.g, k.b) * a * a / (1.0 + q * 0.42) * 0.6
	return s

# ---------- every frame ----------
var _lamp_n := 0

func tick(dt: float, eye: Vector3, focus: Vector3) -> void:
	time += dt
	if _turn < 1.0:
		_turn = minf(1.0, _turn + dt / 2.5)
		_light_up()
	_lanterns(eye)
	rays.tick(eye)
	walkers.tick(dt, rays.people, eye)
	water.tick(eye, ahead.cross(Vector3.UP).normalized(), place == "island")
	water.ripples.tick(dt, rays.people, place == "island")
	if focus.distance_to(_drawn) > 0.5 or ahead.dot(_drawn_way) < 0.978:       # moved half a metre or turned 12 degrees
		_plants_near(focus, eye, ahead)
	_butterflies(eye)
	for i in marks.instance_count:
		var b := 1.0 + 0.25 * sin(time * 2.4)
		marks.set_instance_custom_data(i, Color(3.4 * b, 0.35 * b, 0.5 * b, 0.34 + minf(0.4, mark_at[i].distance_to(eye) * 0.012)))
	_water(dt)

func _lanterns(eye: Vector3) -> void:
	var was := _lamp_n
	_lamp_n = 0
	if not plain and mood.lamp > 0.0 and not _lights.is_empty():
		var all := []
		for q: Dictionary in _lights:
			all.append([Vector3(q.p[0], q.p[2], -q.p[1]).distance_to(eye) * q.far, q])
		all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var end := minf(60.0, all[16][0] if all.size() > 16 else 60.0)
		for a: Array in all.slice(0, 16):
			var q: Dictionary = a[1]
			var k: float = mood.lamp * q.k * clampf((end - a[0]) / (end * 0.25), 0.0, 1.0)
			_lamp_img.set_pixel(_lamp_n, 0, Color(q.p[0], q.p[1], q.p[2], q.r))
			_lamp_img.set_pixel(_lamp_n, 1, Color(q.c[0] * k, q.c[1] * k, q.c[2] * k))
			_lamp_n += 1
		_lamp_tex.update(_lamp_img)
	if was != _lamp_n:
		RenderingServer.global_shader_parameter_set("lamp_n", _lamp_n)

var ahead := Vector3.FORWARD      # where the view looks
var _drawn_way := Vector3.ZERO

func _plants_near(focus: Vector3, eye: Vector3, way: Vector3) -> void:
	_drawn = focus
	_drawn_way = way
	var near: float = look.get("near", 5.0)
	RenderingServer.global_shader_parameter_set("plant_eye", Vector3(focus.x, -focus.z, focus.y))
	RenderingServer.global_shader_parameter_set("plant_near", near)
	var bufs := [{}, {}]
	for part in parts:
		for node: MultiMeshInstance3D in part.find_children("plants_*", "MultiMeshInstance3D", true, false):
			var gd: int = node.get_meta("gd")
			var box := node.multimesh.custom_aabb
			var d := focus.distance_to(focus.clamp(box.position, box.end))
			if d > near * (1.0 + node.get_meta("big") * 1.6) * (1.0 + gd * 0.5):
				continue
			var a: PackedFloat32Array = node.get_meta("near")
			var ids: PackedInt32Array = node.get_meta("ids")
			var scale_: float = pow(part.get_meta("rng"), 1.0 / 2.2)      # each part stores its light at its own scale
			for i in ids.size():
				var o := i * 16
				var s := maxf(Vector3(a[o], a[o + 4], a[o + 8]).length(), Vector3(a[o + 1], a[o + 5], a[o + 9]).length())
				var at := Vector3(a[o + 3], a[o + 7], a[o + 11])
				var far := at.distance_to(focus)
				if far < near * (1.0 + s * 1.6) * (1.0 + gd * 0.5):
					var v := at - eye
					if v.length() > 1.5 + 2.5 * s and v.normalized().dot(way) < 0.45:      # out of view, even after a small turn
						continue
					var one := a.slice(o, o + 16)
					for c in 3:
						one[12 + c] *= scale_
					# the garden's finest models only within reach; a step further the plain ones look the same
					var b: Dictionary = bufs[gd if far < 1.9 + s else 0]
					if not b.has(ids[i]):
						b[ids[i]] = PackedFloat32Array()
					b[ids[i]].append_array(one)
	for lib in 2:
		for i in models[lib].size():
			var many: MultiMesh = models[lib][i]
			if many == null:
				continue
			if bufs[lib].has(i):
				many.instance_count = bufs[lib][i].size() / 16
				many.buffer = bufs[lib][i]
			elif many.instance_count:
				many.instance_count = 0

static func _flight(f: Dictionary, t: float) -> Vector3:
	var a: float = f.a
	var R: float = f.R
	var v: float = f.v
	var x: float = f.x + R * (sin(t * 0.37 * v + a) + 0.55 * sin(t * 0.83 * v + 2.3 * a)) / 1.55
	var y: float = f.y + R * (cos(t * 0.31 * v + 1.7 * a) + 0.55 * sin(t * 0.71 * v + a)) / 1.55
	return Vector3(x, maxf(0.45, f.z + 0.4 * sin(t * 0.9 * v + a) + 0.13 * sin(t * 2.9 + a * 3.0)), -y)

func _butterflies(eye: Vector3) -> void:
	var rows := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	var glow := PackedFloat32Array()
	for f: Dictionary in flies:
		var d := Vector2(f.x - eye.x, -f.y - eye.z).length()
		if d > 34.0:
			continue
		var p := _flight(f, time)
		var v := _flight(f, time + 0.05) - p
		var tip := 0.3 + clampf(v.y * 9.0, -0.5, 0.5)
		var b := Basis(Vector3.UP, atan2(-v.z, v.x) - PI / 2) * Basis(Vector3.BACK, -0.25 * sin(time * 1.3 + f.a)) * Basis(Vector3.RIGHT, tip) * Basis.from_scale(Vector3(f.s[0], f.s[2], f.s[1]))
		rows[int(f.m)].append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z, f.l[0] * 1.7, f.l[1] * 1.7, f.l[2] * 1.7, f.r])
		var beat: float = mood.fly * (0.64 + 0.46 * sin(time * 1.5 + f.a * 5.0)) * minf(1.0, (34.0 - d) / 6.0) * (0.8 + minf(0.2, d * 0.03)) * 0.33
		var c: Vector3 = GLOWS[int(f.g)] * beat
		var q := p + (p - eye).normalized() * 0.32
		glow.append_array([1, 0, 0, q.x, 0, 1, 0, q.y, 0, 0, 1, q.z, c.x, c.y, c.z, 0.44 + minf(0.10, d * 0.007)])
	for i in 3:
		_fill(fly_models[i], rows[i])
	_fill(halo, glow)

func _fill(m: MultiMesh, a: PackedFloat32Array) -> void:
	if m.instance_count != a.size() / 16:
		m.instance_count = a.size() / 16
	if not a.is_empty():
		m.buffer = a

# How strong the shafts are. Moonlight in the theatre is held back, or its violet bleaches to white.
func _beam() -> float:
	return look.get("shaft", 0.0) * mood.beam * (1.0 - 0.45 * look.get("focus", 0.0) * mood.moon)

var _thin := 0.0
func thin(k: float) -> void:
	if absf(k - _thin) > 0.01:
		_thin = k
		RenderingServer.global_shader_parameter_set("beam_k", _beam() * (1.0 - 0.85 * k))

func show_marks(list: Array) -> void:     # red glow over hiding places
	mark_at = list
	marks.instance_count = list.size()
	for i in list.size():
		marks.set_instance_transform(i, Transform3D(Basis(), list[i]))

# ---------- pool water. s: 0.1 a paddle, 0.7 stepping in, 1.3 a running jump ----------
func ring(x: float, y: float, s: float) -> void:
	rings.append([x, y, 0.0, s])
	if rings.size() > 8:
		rings.pop_front()

func burst(x: float, y: float, s: float, vx := 0.0, vy := 0.0) -> void:
	if s > 0.15 or not water.ripples.works():      # a step in the water needs no ring: the water itself answers
		ring(x, y, s)
	if s > 0.5:
		water.ripples.fall(x, y, s)
		later.append([0.22, ring.bind(x, y, s * 0.7)])
		later.append([0.5, ring.bind(x, y, s * 0.45)])
		later.append([0.16, _spout.bind(x, y, s)])
		for i in int(34 * s):
			var a := randf() * TAU
			var o := randf_range(0.4, 1.8)
			_drop(Vector3(x + cos(a) * 0.7, 0.07 + randf_range(0.05, 0.3), -y - sin(a) * 0.7), Vector3(cos(a) * o, randf_range(0.5, 2.0), sin(a) * o), randf_range(0.16, 0.42), randf_range(0.5, 1.0), true)
	for i in int(330 * s):
		var a := randf() * TAU
		var r := randf_range(0.25, 0.6) * minf(1.0, 0.4 + s)
		var o := randf_range(0.5, 2.6) * (0.5 + s * 0.6)
		_drop(Vector3(x + cos(a) * r, 0.09, -y - sin(a) * r), Vector3(cos(a) * o + vx * 0.35, randf_range(1.6, 5.4) * sqrt(s), -sin(a) * o - vy * 0.35), randf_range(0.006, 0.02) * randf_range(0.6, 1.5), 3.0, false)

func _spout(x: float, y: float, s: float) -> void:
	for i in int(130 * s):
		var a := randf() * TAU
		var o := randf() * 0.8
		_drop(Vector3(x + cos(a) * 0.3, 0.09, -y - sin(a) * 0.3), Vector3(cos(a) * o, randf_range(3.0, 6.6) * sqrt(s), sin(a) * o), randf_range(0.006, 0.024), 3.0, false)

func _drop(p: Vector3, v: Vector3, size: float, life: float, mist: bool) -> void:
	if drops.size() < 900:
		drops.append([p, v, size, life, 0.0, mist])

func _water(dt: float) -> void:
	for i in range(later.size() - 1, -1, -1):
		later[i][0] -= dt
		if later[i][0] <= 0.0:
			(later.pop_at(i)[1] as Callable).call()
	var a := PackedFloat32Array()
	for i in range(drops.size() - 1, -1, -1):
		var d: Array = drops[i]
		d[4] += dt
		d[1].y -= (2.2 if d[5] else 9.8) * dt
		var k := 1.0 - (1.8 if d[5] else 0.25) * dt
		d[1] *= Vector3(k, 1, k)
		d[0] += d[1] * dt
		if d[5]:
			d[2] += 0.35 * dt
		if d[4] > d[3] or d[0].y < 0.02:
			drops[i] = drops[-1]
			drops.pop_back()
			continue
		var p: Vector3 = d[0]
		var v: Vector3 = d[1]
		a.append_array([d[2], 0, 0, p.x, 0, d[2], 0, p.y, 0, 0, d[2], p.z, v.x, v.y, v.z, 0.2 * (1.0 - d[4] / d[3]) if d[5] else -1.0])
	_fill(spray, a)
	if rings.is_empty():
		return
	_rip_img.fill(Color(0, 0, 0, 0))
	for i in range(rings.size() - 1, -1, -1):
		rings[i][2] += dt
		if rings[i][2] > 4.5:
			rings.remove_at(i)
	for i in rings.size():
		_rip_img.set_pixel(i, 0, Color(rings[i][0], rings[i][1], rings[i][2], rings[i][3]))
	_rip_tex.update(_rip_img)
