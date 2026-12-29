# Puts the hand-painted look on a place as it loads: repainted surfaces, carved statue, bookshelf, lawn, far-off places.
# Everything it needs is in world/paint (made by tools/paint.py and tools/paint_build.gd). Set on = false for the look before.
extends RefCounted
const DIR := "res://world/paint/"
const PICS := ["stone", "trim", "vault", "marble", "wood", "dark", "plank", "floorw", "fabric", "fabric2", "linen", "velvet", "seat", "wallp", "grass", "hedge", "bark", "sand", "path", "roof"]
static var flowers := ["lav", "iris", "rose", "wist", "fox", "delph", "poppy", "daisy", "hyd"] if not "old-flowers" in OS.get_cmdline_user_args() else []     # grown by tools/flower_build.gd
const SHAPES := ["leaf", "blos", "ivy", "will", "fern", "grass"]     # foliage drawn as brush shapes
static var on := not "plain-look" in OS.get_cmdline_user_args()

# Which trees stand on the island: 8 = tall park trees, with willows and wisteria in the garden and the park. (To compare: 5 park trees only, 6 weeping only, 0 as they were, 1 carved, 2 parasol, 3 every leaf drawn, 4 big calm shapes.)
static var trees := _asked()
static func _asked() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("tree="):
			return int(a.trim_prefix("tree="))
	return 8

# Flowers and tufts stand in drifts, one or two kinds together, with plain lawn between. Lavender fields are left whole.
# How much of each kind stays: fewer where the number is higher.
const THIN := {1: -0.15, 8: 0.0, 9: -0.10, 10: -0.05, 11: -0.05, 12: -0.05, 13: -0.10, 14: -0.10}
static func _drifts(part: String, node: Node3D) -> void:
	var wave := FastNoiseLite.new()
	wave.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	wave.fractal_type = FastNoiseLite.FRACTAL_NONE
	wave.frequency = 0.085
	for q: MultiMeshInstance3D in node.find_children("plants_*", "MultiMeshInstance3D", true, false):
		var near: PackedFloat32Array = q.get_meta("near")
		var ids: PackedInt32Array = q.get_meta("ids")
		var stay := PackedInt32Array()
		for i in ids.size():
			var kind := ids[i] / 3
			var at := Vector3(near[i * 16 + 3], near[i * 16 + 7], near[i * 16 + 11])
			if kind == 6 and trees >= 5 and part == "isl_garden" and (at.x > 32.6 or at.z > -5.2):      # old willow strands by the temple: only those that hide someone stay, none in front of its windows
				continue
			if at.y > 0.5 or not THIN.has(kind) or wave.get_noise_3d(at.x, at.z, kind * 70.0) > THIN[kind]:
				stay.append(i)
		_keep(q, stay)
		_vary(q, wave)

# No two flowers alike: some drifts grow tall, others stay low; each plant is slimmer or bushier, and leans its own way.
const VARY := {0: 0.55, 1: 0.9, 4: 0.6, 8: 0.8, 9: 0.7, 10: 1.0, 11: 1.0, 12: 1.0, 13: 0.9, 14: 0.9}      # how strongly, by kind
static func _vary(q: MultiMeshInstance3D, wave: FastNoiseLite) -> void:
	var near: PackedFloat32Array = q.get_meta("near")
	var ids: PackedInt32Array = q.get_meta("ids")
	if ids.is_empty():
		return
	var card := q.multimesh.buffer
	var dice := RandomNumberGenerator.new()
	for i in ids.size():
		var kind := ids[i] / 3
		if not VARY.has(kind):
			continue
		var o := i * 16
		dice.seed = hash(Vector3i(near[o + 3] * 50, near[o + 7] * 50, near[o + 11] * 50))
		var much: float = VARY[kind]
		var drift := wave.get_noise_3d(near[o + 3] * 1.7, near[o + 11] * 1.7, 900.0 + kind * 31.0)
		var high := clampf(1.0 + much * (0.34 * drift + dice.randfn(0.04, 0.26)), 0.45, 1.75)
		var wide := clampf(1.0 + much * dice.randfn(0.02, 0.24) + (0.25 * (1.0 - high) if high > 1.0 else 0.0), 0.55, 1.60)
		if dice.randf() < 0.10 * much:      # now and then a young one
			high *= 0.55
			wide *= 0.70
		var a := dice.randf() * TAU
		var lean := Vector2(cos(a), sin(a)) * absf(dice.randfn(0.0, 0.13)) * much
		for r in 3:
			near[o + r * 4] *= wide
			near[o + r * 4 + 2] *= wide
			near[o + r * 4 + 1] *= high
		var up := Vector3(near[o + 1], near[o + 5], near[o + 9]).length()
		near[o + 1] += lean.x * up
		near[o + 9] += lean.y * up
		card[o] *= wide
		card[o + 4] *= high
		card[o + 8] *= maxf(wide, high)
		card[o + 9] = lean.x
		card[o + 10] = -lean.y
	q.set_meta("near", near)
	q.multimesh.buffer = card

static func pic(n: String) -> Texture2D: return load(DIR + n + ".res")
static func mat(shader: String, set_ := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for k: String in set_:
		m.set_shader_parameter(k, set_[k])
	return m

static func dress(part: String, node: Node3D) -> void:
	if not on:
		return
	var seen := {}
	for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var m := q.mesh.surface_get_material(0) as ShaderMaterial if q.mesh and q.mesh.get_surface_count() else null
		if m == null or seen.has(m) or not m.shader.resource_path.ends_with("solid.gdshader"):
			continue
		seen[m] = true
		var t := m.get_shader_parameter("map") as Texture2D
		var n := t.resource_path.get_file().split("_b")[0] if t else ""
		if part == "hall" and n in ["inlay", "marble"] and not "old-floor" in OS.get_cmdline_user_args():      # (to compare)
			m.set_shader_parameter("inlaid", 1.0 if n == "inlay" else 2.0)
			m.set_shader_parameter("drawn", 1.0)
			for k: Array in [["in_col", ""], ["in_line", "_l"], ["in_own", "_i"]]:
				m.set_shader_parameter(k[0], load(DIR + "glass/floor_hall%s.res" % k[1]))
			continue
		if n == "statue":
			m.set_shader_parameter("rock", 1.4)
			m.set_shader_parameter("map", pic("statue"))
		elif n in PICS:
			m.set_shader_parameter("map", pic(n))
			m.set_shader_parameter("drawn", 1.0)
			m.set_shader_parameter("rest", {"grass": 0.72}.get(n, 0.0))
			var worn: float = {"stone": 1.0, "trim": 0.8, "vault": 0.8, "path": 1.0, "marble": 0.35, "roof": 0.8}.get(n, 0.0)
			if n == "hedge" and part.begins_with("isl_"):      # the clipped block behind the leaves, as bright as they are
				m.set_shader_parameter("tint", Vector3(1.55, 1.62, 1.50))
			if worn > 0.0:
				worn *= 1.0 if part.begins_with("isl_") else 0.6
				m.set_shader_parameter("worn", worn)
				m.set_shader_parameter("grit", pic("grit"))
			if part.begins_with("isl_") and n in ["grass", "path", "sand"]:
				m.set_shader_parameter("ground", 1 if n == "grass" else 2)
				m.set_shader_parameter("lawn_map", pic("lawn"))
				m.set_shader_parameter("turf_map", pic("grass"))
	if not part.begins_with("isl_"):
		if not "old-seats" in OS.get_cmdline_user_args():      # (to compare)
			_soft(part, node)
			_brighten(part, node)
			if not "old-ivy" in OS.get_cmdline_user_args():
				_whole(node)
	if not "old-ivy" in OS.get_cmdline_user_args():      # (to compare)
		_ivy(part, node)
	if part == "bed":
		_cut(node.find_child("sheer_*", true, false), AABB(Vector3(-3.35, -0.1, -4.4), Vector3(0.9, 5.8, 3.4)))      # one curtain hung in the middle of the room from nothing
		_shelf(node)
		if not "old-bed" in OS.get_cmdline_user_args():      # (to compare)
			_bed(node)
	if part in ["inside", "row"] and not "old-cloth" in OS.get_cmdline_user_args():      # (to compare)
		_tables(part, node)
	if part == "isl_ground":
		_lawn(node)
	if trees > 0 and part.begins_with("isl_"):
		_trees(part, node)
	if part.begins_with("isl_"):
		_drifts(part, node)
	if not "old-hedge" in OS.get_cmdline_user_args():      # (to compare; last: ivy and trees know their plants by number)
		_hedges(part, node)
	if part == "isl_far":
		for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			if not q.name.begins_with("sea"):
				q.visible = false
		for q: Array in [["heaven", 3], ["heaven_air", 3]]:      # tools/heaven.gd
			var o := _add(node, load(DIR + q[0] + ".res"), mat(q[0], {"text": load(DIR + "heaven_text.res")} if q[0] == "heaven" else {}), q[0], q[1])
			o.custom_aabb = AABB(Vector3.ONE * -2200, Vector3.ONE * 4400)      # it goes with the eye

# Leaves only these plants standing.
static func _keep(q: MultiMeshInstance3D, stay: PackedInt32Array) -> void:
	var near: PackedFloat32Array = q.get_meta("near")
	var card := q.multimesh.buffer
	var ids: PackedInt32Array = q.get_meta("ids")
	var near2 := PackedFloat32Array()
	var card2 := PackedFloat32Array()
	var ids2 := PackedInt32Array()
	for i in stay:
		near2.append_array(near.slice(i * 16, i * 16 + 16))
		card2.append_array(card.slice(i * 16, i * 16 + 16))
		ids2.append(ids[i])
	q.set_meta("near", near2)
	q.set_meta("ids", ids2)
	var many: MultiMesh = q.multimesh.duplicate()
	many.instance_count = ids2.size()
	if ids2.size():
		many.buffer = card2
	q.multimesh = many

# Takes away the old trees (stems and their leaves) and stands new ones on the same spots.
static var _spots := {}
static func _trees(part: String, node: Node3D) -> void:
	if _spots.is_empty():
		_spots = FileAccess.open(DIR + "trees.dat", FileAccess.READ).get_var()
	if not _spots.has(part):
		return
	var all: Dictionary = _spots[part]
	for n: String in all.bark:
		var q: MeshInstance3D = node.get_node(n)
		var a := q.mesh.surface_get_arrays(0)
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i: int in all.bark[n]:                    # squash the triangle to nothing
			ix[i + 1] = ix[i]
			ix[i + 2] = ix[i]
		a[Mesh.ARRAY_INDEX] = ix
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(0, q.mesh.surface_get_material(0))
		q.mesh = mesh
	for n: String in all.leaves:
		var q: MultiMeshInstance3D = node.get_node(n)
		var gone := {}
		for i: int in all.leaves[n]:
			gone[i] = true
		var stay := PackedInt32Array()
		for i in q.multimesh.instance_count:
			if not gone.has(i):
				stay.append(i)
		_keep(q, stay)
	if trees >= 3:
		_olives(all.trees, node)
		return
	var by := {}
	for t: Dictionary in all.trees:
		var k := absi(hash(Vector2i(t.at.x * 10, t.at.z * 10)))
		var v: int = 3 + k % 2 if t.tall else k % 3
		if not by.has(v):
			by[v] = []
		by[v].append([t, k])
	for v: int in by:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = load(DIR + "tree%d_%d.res" % [trees, v])
		many.instance_count = by[v].size()
		for i in many.instance_count:
			var t: Dictionary = by[v][i][0]
			var tall: float = t.hi + 0.5 if t.tall else (t.hi + 0.5) / 2.4
			var wide: float = tall * 1.25 if t.tall else t.wide + 0.5
			many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, by[v][i][1] % 628 / 100.0).scaled_local(Vector3(wide, tall, wide)), t.at))
			many.set_instance_custom_data(i, Color(t.light.r, t.light.g, t.light.b, 1.0 if t.blos else 2.0 if t.tall else 0.0))
		var q := MultiMeshInstance3D.new()
		q.name = "trees%d" % v
		q.multimesh = many
		q.layers = 3
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.material_override = mat("tree", {"style": trees})
		node.add_child(q)

# Every tree on its own, so that those out of sight cost nothing; full detail near, a lighter one further off.
static var _leaves: ShaderMaterial
static func _olives(all: Array, node: Node3D) -> void:
	if trees >= 5:
		_open(all, node)
		return
	if _leaves == null:
		_leaves = mat("olive", {"sprays": pic("sprays"), "bark": pic("bark")}) if trees == 3 else mat("crown", {"mass": pic("mass"), "rind": pic("rind")})
	for t: Dictionary in all:
		var k := absi(hash(Vector2i(t.at.x * 10, t.at.z * 10)))
		var v: int = 3 + k % 2 if t.tall else k % 3
		var tall: float = t.hi + 0.5 if t.tall else (t.hi + 0.5) / 2.4
		var wide: float = tall * 1.25 if t.tall else t.wide + 0.5
		for far in 2:
			var q := _add(node, load(DIR + "%s%d%s.res" % ["olive" if trees == 3 else "crown", v, "_far" if far else ""]), _leaves, "tree", 3)
			q.transform = Transform3D(Basis(Vector3.UP, k % 628 / 100.0).scaled_local(Vector3(wide, tall, wide)), t.at)
			q.set_instance_shader_parameter("own", Vector4(t.light.r, t.light.g, t.light.b, 1.0 if t.blos else 2.0 if t.tall else 0.0))
			if far:
				q.visibility_range_begin = 34.0
			else:
				q.visibility_range_end = 34.0

# Weeping trees stand only in the garden and the park, and never where they would hang in front of stained glass.
const WEEP := [Rect2(25, -24, 52, 48), Rect2(105, -39, 52, 70)]      # x and north, in metres
const GLASS := [Vector2(33.2, 6.9), Vector2(33.2, -6.9), Vector2(54.9, 14.4), Vector2(57.8, -15.6), Vector2(120.9, 15.2)]      # these would, so they are park trees
static func _weeps(at: Vector3) -> bool:
	if trees != 8:
		return trees == 6
	var p := Vector2(at.x, -at.z)
	return WEEP.any(func(q: Rect2) -> bool: return q.has_point(p)) and not GLASS.any(func(q: Vector2) -> bool: return q.distance_to(p) < 1.0)

# Open trees with branches to follow; no two the same height or width.
static func _open(all: Array, node: Node3D) -> void:
	if _leaves == null:
		_leaves = mat("bough", {"boughs": pic("boughs"), "faces": pic("boughs_n"), "rind": pic("rind")})
	for t: Dictionary in all:
		var k := absi(hash(Vector2i(t.at.x * 10, t.at.z * 10)))
		var tall: float = (t.hi + 0.5) * (0.88 + k % 23 / 100.0) if t.tall else (t.hi + 0.5) / 2.4 * (0.80 + k % 41 / 100.0)
		var wide: float = tall * (1.05 + k % 37 / 100.0) if t.tall else (t.wide + 0.5) * (0.88 + k / 41 % 31 / 100.0)
		var weeps: bool = not t.tall and _weeps(t.at)
		if weeps:
			tall = maxf(tall, 3.9)
		for far in 2:
			var file := "spire%d" % (k % 2) if t.tall else "open%d_%d" % [(9 if t.blos else 6) if weeps else (8 if t.blos else 5), k % 4]
			var q := _add(node, load(DIR + file + ("_far.res" if far else ".res")), _leaves, "tree", 3)
			q.transform = Transform3D(Basis(Vector3.UP, k % 628 / 100.0).scaled_local(Vector3(wide, tall, wide)), t.at)
			q.set_instance_shader_parameter("own", Vector4(t.light.r, t.light.g, t.light.b, 2.0 if t.tall else 3.0 if weeps and not t.blos else 1.0 if t.blos else 0.0))
			q.extra_cull_margin = 0.5
			if far:
				q.visibility_range_begin = 32.0
			else:
				q.visibility_range_end = 32.0

static func _add(node: Node3D, mesh: Mesh, m: Material, name_: String, layers: int) -> MeshInstance3D:
	var q := MeshInstance3D.new()
	q.name = name_
	q.mesh = mesh
	q.material_override = m
	q.layers = layers
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(q)
	return q

# Two grids of standing grass that travel with the camera: fine close by, coarser beyond.
static func _lawn(node: Node3D) -> void:
	for g: Array in [[96, 0.128, 6.1, 0.0, 1.0], [100, 0.30, 15.0, 5.2, 1.55]]:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = load(DIR + ("turf.res" if g[3] == 0.0 else "turf_far.res"))
		many.instance_count = g[0] * g[0]
		for i in many.instance_count:
			many.set_instance_transform(i, Transform3D())
		many.custom_aabb = AABB(Vector3.ONE * -500, Vector3.ONE * 1000)
		var q := MultiMeshInstance3D.new()
		q.name = "turf%d" % g[0]
		q.multimesh = many
		q.layers = 2
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.material_override = mat("turf", {"across": g[0], "gap": g[1], "reach": g[2], "inner": g[3], "tall": g[4], "lawn_map": pic("lawn"), "turf_map": pic("grass"), "lm": load("res://world/tex/light_isl_ground.res"), "rng": node.get_meta("rng")})
		node.add_child(q)

# Cushions, sofas and beds with smooth light and one pattern over the whole piece (tools/seat_build.gd).
static func _soft(part: String, node: Node3D) -> void:
	for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var file := DIR + "soft_%s_%s.res" % [part, q.name]
		if q.mesh and ResourceLoader.exists(file):
			var mesh: Mesh = load(file)
			mesh.surface_set_material(0, q.mesh.surface_get_material(0))
			q.mesh = mesh

# Potted plants were baked almost black, as their leaves shade one another completely. They get a share of the light on the floor around them.
const PLANT_SHARE := 0.50
static func _brighten(part: String, node: Node3D) -> void:
	if part.begins_with("cellar") or part.begins_with("tunnel"):
		return
	var spots: Dictionary = FileAccess.open("res://world/light/%s.dat" % part, FileAccess.READ).get_var()
	var rng: float = node.get_meta("rng")
	for q: MultiMeshInstance3D in node.find_children("plants_*", "MultiMeshInstance3D", true, false):
		var near: PackedFloat32Array = q.get_meta("near")
		var card := q.multimesh.buffer
		for i in q.multimesh.instance_count:
			var o := i * 16
			var at := Vector3(near[o + 3], near[o + 7], near[o + 11])
			var sum := Vector3.ZERO
			var n := 0
			for x in range(-2, 3):
				for y in range(-2, 3):
					var e: Variant = spots.get(Vector2i(floori(at.x) + x, floori(-at.z) + y))
					if e != null:
						sum += Vector3(e.r, e.g, e.b)
						n += 1
			sum = sum / n if n else Vector3.ONE
			var l := maxf(sum.dot(Vector3(0.3, 0.59, 0.11)), 0.01)
			var least := clampf(l * PLANT_SHARE, 0.22 if part == "theatre" else 0.50, 1.10)
			least *= 0.78 + 0.44 * fposmod(sin(at.x * 41.3 + at.y * 17.7 + at.z * 29.1) * 437.5, 1.0)      # clump by clump, so a bush keeps its shape
			var fair := (sum / l).lerp(Vector3.ONE, 0.5) * least / rng
			for k in 3:
				var was := pow(near[o + 12 + k], 2.2)
				var now := pow(sqrt(was * was + fair[k] * fair[k]), 1.0 / 2.2)
				near[o + 12 + k] = now
				card[o + 12 + k] = now
		q.set_meta("near", near)
		if card.size():
			q.multimesh.buffer = card

# Hedges: the block and the leafy balls stuck all over it go; a sculpted heart, stems and real sprays of leaves stand there instead.
static func _hedges(part: String, node: Node3D) -> void:
	for q: MeshInstance3D in node.find_children("hedge_*", "MeshInstance3D", true, false):
		var a := q.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var box: Array[AABB] = []
		for i in range(0, ix.size(), 3):
			var f := AABB(v[ix[i]], Vector3.ZERO).expand(v[ix[i + 1]]).expand(v[ix[i + 2]])
			if f.size.y > 0.5: box.append(f.grow(0.55))
			elif f.size.length() > 0.5 and nrm[ix[i]].y > 0.5: box.append(f.grow(0.45))
		q.visible = false      # the plain block; what stands here now was grown by tools/hedge_build.gd
		var was := q.mesh.surface_get_material(0) as ShaderMaterial
		var light := {"lm": was.get_shader_parameter("lm"), "rng": was.get_shader_parameter("rng")}
		var heart := mat("hedge", light)
		heart.set_shader_parameter("leaves", load(DIR + "hedge_leaves.res"))
		_add(node, load(DIR + "hedge_%s.res" % part), heart, "heart", 1)
		var leaf := mat("hedge_spray", light)
		var f := FileAccess.open(DIR + "hedge_%s.dat" % part, FileAccess.READ)
		for lot: PackedFloat32Array in f.get_var():
			for far in 2:      # close by every spray; further off fewer of them, plainer
				var many := MultiMesh.new()
				many.transform_format = MultiMesh.TRANSFORM_3D
				many.use_custom_data = true
				many.mesh = load(DIR + "spray%d.res" % far)
				var n := lot.size() / 16
				if far: n = ceili(n * 0.50)
				many.instance_count = n
				many.buffer = lot.slice(0, n * 16)
				var p := MultiMeshInstance3D.new()
				p.name = "sprays"
				p.multimesh = many
				p.material_override = leaf
				p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				p.visibility_range_begin = 5.5 * far
				p.visibility_range_end = 50.0 if far else 5.5
				node.add_child(p)
		var gone := 0
		for p: MultiMeshInstance3D in node.find_children("plants_*", "MultiMeshInstance3D", true, false):
			var near: PackedFloat32Array = p.get_meta("near")
			var ids: PackedInt32Array = p.get_meta("ids")
			var stay := PackedInt32Array()
			for i in ids.size():
				var at := Vector3(near[i * 16 + 3], near[i * 16 + 7], near[i * 16 + 11])
				if ids[i] / 3 == 2 and box.any(func(b: AABB) -> bool: return b.has_point(at)): gone += 1
				else: stay.append(i)
			if stay.size() < ids.size(): _keep(p, stay)
		if "say" in OS.get_cmdline_user_args(): print("HEDGE ", q.name, " balls gone ", gone)

# Bushes and tall shrubs are heaps of leafy balls. Light each heap as one plant: its top and sunny side bright, its foot and far side in shade.
static func _whole(node: Node3D) -> void:
	var all := []
	var grid := {}
	for q: MultiMeshInstance3D in node.find_children("plants_*", "MultiMeshInstance3D", true, false):
		var near: PackedFloat32Array = q.get_meta("near")
		var ids: PackedInt32Array = q.get_meta("ids")
		for i in ids.size():
			if ids[i] / 3 not in [2, 3]: continue      # leaf, blos
			var o := i * 16
			var at := Vector3(near[o + 3], near[o + 7], near[o + 11])
			var one := [q, o, at, Vector3(near[o], near[o + 4], near[o + 8]).length(), Vector3(pow(near[o + 12], 2.2), pow(near[o + 13], 2.2), pow(near[o + 14], 2.2))]
			all.append(one)
			var g := Vector3i((at / 1.2).floor())
			if not grid.has(g): grid[g] = []
			grid[g].append(one)
	var bufs := {}
	for a: Array in all:
		var mid := Vector3.ZERO
		var n := 0.0
		var shared := Vector3.ZERO
		var g := Vector3i((a[2] / 1.2).floor())
		for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
			for b: Array in grid.get(g + Vector3i(x, y, z), []):
				var d: float = a[2].distance_to(b[2])
				if d < 1.2:
					mid += b[2]
					shared += b[4]
					n += 1.0
		if n < 2.0: continue
		var way: Vector3 = (a[2] - mid / n) / maxf(a[3] * 0.55, 0.12)
		var f := way.dot(Vector3(-0.45, 0.75, 0.50)) / maxf(way.length(), 1.0)
		var k := 0.46 + 0.42 * smoothstep(-0.40, -0.15, f) + 0.50 * smoothstep(0.25, 0.50, f)      # three planes: shade, body, light
		if not bufs.has(a[0]): bufs[a[0]] = [a[0].get_meta("near"), a[0].multimesh.buffer]
		var lit: Vector3 = (a[4] as Vector3).lerp(shared / n, 0.75) * k
		for c in 3:
			for w in 2:
				if bufs[a[0]][w].size(): bufs[a[0]][w][a[1] + 12 + c] = pow(lit[c], 1.0 / 2.2)
	for q: MultiMeshInstance3D in bufs:
		q.set_meta("near", bufs[q][0])
		if bufs[q][1].size(): q.multimesh.buffer = bufs[q][1]

# Lays the tables again: draped cloths and plates (tools/cloth_build.gd) in place of the stiff old ones.
static func _tables(part: String, node: Node3D) -> void:
	var all: Dictionary = FileAccess.open(DIR + "tables.dat", FileAccess.READ).get_var()[part]
	var old: MeshInstance3D = node.get_node(all.node)
	var stuff := old.mesh.surface_get_material(0) as ShaderMaterial
	var rest: Mesh = load(DIR + "linen_%s.res" % part)
	rest.surface_set_material(0, stuff)
	old.mesh = rest
	var set_ := {"damask": pic("damask"), "baked": pic("linen_%s_light" % part), "rng": stuff.get_shader_parameter("rng")}
	var m := mat("cloth", set_)
	for i: int in all.tables.size():
		var t: Array = all.tables[i]
		var q := _add(node, load(DIR + "cloth%d.res" % roundi(t[1] * 100)), m, "cloth%d" % i, 3)
		q.position = t[0]
		q.set_instance_shader_parameter("table", float(i))
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = load(DIR + "plate.res")
	many.instance_count = all.plates.size()
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D(Basis(), all.plates[i][1]))
		many.set_instance_custom_data(i, Color(all.plates[i][0], atan2(all.plates[i][1].z - all.tables[all.plates[i][0]][0].z, all.plates[i][1].x - all.tables[all.plates[i][0]][0].x), 0))
	var dishes := MultiMeshInstance3D.new()
	dishes.name = "plates"
	dishes.multimesh = many
	dishes.layers = 3
	dishes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_.plate = true
	dishes.material_override = mat("cloth", set_)
	node.add_child(dishes)

# The bed, dressed in the colours of the glass door it lies behind: light panes, flower, border. Same order as the doors.
const BEDDING := [["b48cff", "6a35d8", "ffd070"], ["ffe08a", "c07828", "b890ff"], ["8fffc0", "2a9a78", "ffe08a"], ["8fb4ff", "2a48c8", "e8ecff"], ["ff8f9c", "b02850", "ffd070"],
	["ffd0ea", "e05cc0", "8fb4ff"], ["9ce8ff", "2888c8", "fff0b0"], ["ffb890", "d0583c", "b48cff"], ["c8c8ff", "4a4a98", "ff8fd0"], ["f0a0ff", "9a30c8", "9ce8ff"]]
const BED := AABB(Vector3(-2.06, 0.29, -4.25), Vector3(3.48, 0.95, 3.0))
static func _bed(node: Node3D) -> void:
	for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if q.name.get_slice("_", 0) in ["fabric", "fabric2", "linen"] and q.mesh and q.mesh.get_aabb().intersects(BED):
			_cut(q, BED)
	_add(node, load(DIR + "bed.res"), mat("bedding", {"damask": pic("damask"), "rng": node.get_node("linen_5").mesh.surface_get_material(0).get_shader_parameter("rng")}), "bed", 3)

# Called on entering a bedroom, as all ten share one room.
static func bedding(node: Node3D, zone: String) -> void:
	var q := node.get_node_or_null("bed") as MeshInstance3D
	if q == null:
		return
	var c: Array = BEDDING[clampi(int(zone.trim_prefix("bed")), 0, 9)]
	for i in 3:
		(q.material_override if q.material_override else q.mesh.surface_get_material(0)).set_shader_parameter(["pale", "deep", "other"][i], Color(c[i]))

# Hanging ivy grows out of the wall (tools/ivy_build.gd): no two drapes the same length, sprigs creeping on around them, a shadow behind.
static func _ivy(part: String, node: Node3D) -> void:
	if not FileAccess.file_exists(DIR + "ivy_%s.dat" % part):
		return
	var d: Dictionary = FileAccess.open(DIR + "ivy_%s.dat" % part, FileAccess.READ).get_var()
	var near := {}
	var card := {}
	for s: Array in d.size:
		if not near.has(s[0]):
			var q: MultiMeshInstance3D = node.get_node(s[0])
			near[s[0]] = q.get_meta("near")
			card[s[0]] = q.multimesh.buffer
		for k: int in [0, 1, 2, 4, 5, 6, 8, 9, 10]:      # the old drape goes
			near[s[0]][s[1] * 16 + k] = 0.0
		card[s[0]][s[1] * 16] = 0.0
		card[s[0]][s[1] * 16 + 4] = 0.0
	for n: String in near:
		var q: MultiMeshInstance3D = node.get_node(n)
		q.set_meta("near", near[n])
		if card[n].size():
			q.multimesh.buffer = card[n]
	for kind: String in ["shades", "sprigs"]:
		var list: Array = d[kind]
		if list.is_empty():
			continue
		var quad := QuadMesh.new()
		quad.center_offset = Vector3(0, -0.5, 0)
		quad.subdivide_depth = 7 if kind == "sprigs" else 0
		quad.subdivide_width = 5 if kind == "sprigs" else 0
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = quad
		many.instance_count = list.size()
		for i in list.size():
			var s: Array = list[i]
			var o: int = s[1] * 16 + 12
			var c: PackedFloat32Array = near[s[0]]
			many.set_instance_transform(i, s[2])
			many.set_instance_custom_data(i, Color(c[o], c[o + 1], c[o + 2], s[3]))
		var q := MultiMeshInstance3D.new()
		q.name = "ivy_" + kind
		q.multimesh = many
		q.layers = 3
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.material_override = mat("creeper", {"vines": pic("vines"), "drapes": load(DIR + "drapes.res"), "rng": node.get_meta("rng")}) if kind == "sprigs" else mat("ivyshade", {})
		node.add_child(q)

# Takes away what stands inside a box.
static func _cut(q: MeshInstance3D, box: AABB) -> void:
	var a := q.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var keep := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		if not (box.has_point(v[ix[i]]) and box.has_point(v[ix[i + 1]]) and box.has_point(v[ix[i + 2]])):
			keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
	if keep.is_empty():
		q.visible = false
		return
	a[Mesh.ARRAY_INDEX] = keep
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mesh.surface_set_material(0, q.mesh.surface_get_material(0))
	q.mesh = mesh

# Takes the old bookshelf out of the room's meshes and stands the new one in its place.
const SHELF := AABB(Vector3(-4.96, -0.01, -1.61), Vector3(0.84, 2.62, 2.62))
static func _shelf(node: Node3D) -> void:
	var metal: ShaderMaterial = null
	for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var m := q.mesh.surface_get_material(0) as ShaderMaterial
		if q.name.begins_with("gold") and m.get_shader_parameter("mode") == 1:
			metal = m
		if q.name.get_slice("_", 0) not in ["dark", "wood", "fabric", "fabric2", "linen"] or not q.mesh.get_aabb().intersects(SHELF):
			continue
		var a := q.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			if not (SHELF.has_point(v[ix[i]]) and SHELF.has_point(v[ix[i + 1]]) and SHELF.has_point(v[ix[i + 2]])):
				keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
		if keep.size() == ix.size():
			continue
		if keep.is_empty():
			q.visible = false
			continue
		a[Mesh.ARRAY_INDEX] = keep
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(0, m)
		q.mesh = mesh
	var shelf := _add(node, load(DIR + "shelf.res"), null, "bookshelf", 3)
	for i in shelf.mesh.get_surface_count():
		var n: String = shelf.mesh.surface_get_name(i)
		if n == "gold" and metal:
			shelf.set_surface_override_material(i, metal)
		else:
			shelf.set_surface_override_material(i, mat("solid", {"map": pic(n), "mode": 1, "surf": {"dark": 4, "trim": 1}.get(n, 3 if n != "spines" else 0), "rng": node.get_meta("rng"), "drawn": 1.0, "gloss": 0.35 if n in ["dark", "spines"] else 0.0}))
