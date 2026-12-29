# Roots the hanging ivy: works out where it can creep over the real wall around each drape, never over glass. Godot --headless --path . -s tools/ivy_build.gd -- <place> ...
extends SceneTree
var r := RandomNumberGenerator.new()
var walls := []      # [triangles, box, is glass]

func _initialize() -> void:
	var names: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/plants/names.json"))
	for part in OS.get_cmdline_user_args():
		var t := Time.get_ticks_msec()
		r.seed = hash(part)
		var node: Node = load("res://world/zones/%s.scn" % part).instantiate()
		walls.clear()
		for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var n := String(q.name)
			if q.mesh == null or n.begins_with("beam") or n.begins_with("sheer") or n.begins_with("lamp") or n.begins_with("candle") or n.begins_with("contact"):
				continue
			var tri := q.mesh.generate_triangle_mesh()
			if tri: walls.append([tri, q.mesh.get_aabb().grow(0.05), n.begins_with("g_") or n.contains("_g_")])
		var all := []
		for q: MultiMeshInstance3D in node.find_children("plants_*", "MultiMeshInstance3D", true, false):
			var a: PackedFloat32Array = q.get_meta("near")
			var ids: PackedInt32Array = q.get_meta("ids")
			for i in ids.size():
				var strand: bool = names[ids[i] / 3] == "will" and part == "isl_garden" and a[i * 16 + 7] > 4.0 and a[i * 16 + 3] < 32.6 and a[i * 16 + 11] < -5.2      # the fringe on the colonnade
				if names[ids[i] / 3] != "ivy" and not strand: continue
				var o := i * 16
				var x := Vector3(a[o], a[o + 4], a[o + 8])
				all.append({"node": String(q.name), "i": i, "at": Vector3(a[o + 3], a[o + 7], a[o + 11]), "x": x.normalized(), "wide": x.length(), "tall": a[o + 5] * (0.6 if strand else 1.0), "out": Vector3(a[o + 2], a[o + 6], a[o + 10]).normalized()})
		var sprigs := []
		var shades := []
		var size := []
		for d: Dictionary in all: size.append([d.node, d.i])
		# drapes that hang side by side become one curtain, with one shape
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.wide * a.tall > b.wide * b.tall)
		var t_ := {}
		for d: Dictionary in all: t_[snappedf(d.wide, 0.2)] = t_.get(snappedf(d.wide, 0.2), 0) + 1
		print(t_)
		var done := {}
		_climbers(sprigs, shades, all, done)
		for d: Dictionary in all:
			if done.has(d): continue
			var lo: float = -d.wide * 0.5
			var hi: float = d.wide * 0.5
			var tall: float = d.tall
			var off := 0.0      # how far the wall bends away
			done[d] = true
			var grew := true
			while grew:
				grew = false
				for e: Dictionary in all:
					if done.has(e) or e.out.dot(d.out) < 0.86: continue
					var v: Vector3 = e.at - d.at
					var x := v.dot(d.x)
					if absf(v.y) > 0.45 or absf(v.dot(d.out)) > 0.35: continue
					var a: float = minf(lo, x - e.wide * 0.5)
					var b: float = maxf(hi, x + e.wide * 0.5)
					if x - e.wide * 0.5 > hi + 0.25 or x + e.wide * 0.5 < lo - 0.25 or b - a > maxf(3.4, d.wide): continue
					lo = a
					hi = b
					tall = maxf(tall, e.tall)
					done[e] = true
					grew = true
			_curtain(sprigs, d, (lo + hi) * 0.5, hi - lo, tall)
			for k in 2:      # and it creeps on along the wall past both ends
				_sprig(sprigs, d, [lo, hi][k] * 0.96, -tall * 0.04, [-1.0, 1.0][k] * r.randf_range(1.2, 2.2), r.randf_range(0.6, 1.3), 0.02)
			var hit := _wall(d.at + d.x * (lo + hi) * 0.5 + Vector3.DOWN * tall * 0.45, d.out)
			if hit.size() and not hit[2] and hit[1].dot(d.out) > 0.7:
				var side_ := Vector3.UP.cross(hit[1]).normalized()
				shades.append([d.node, d.i, Transform3D(Basis(side_ * (hi - lo) * 1.2, Vector3.UP * tall * 1.25, hit[1]), Vector3(hit[0].x, d.at.y + tall * 0.10, hit[0].z) + hit[1] * 0.012), r.randf()])
		FileAccess.open("res://world/paint/ivy_%s.dat" % part, FileAccess.WRITE).store_var({"sprigs": sprigs, "shades": shades, "size": size})
		print("IVY ", part, " drapes ", all.size(), " sprigs ", sprigs.size(), " shades ", shades.size(), " in ", Time.get_ticks_msec() - t, " ms")
		node.free()
	quit()

# What stands behind a point: where, which way it faces, whether it is glass.
func _wall(p: Vector3, out: Vector3) -> Array:
	var from := p + out * 0.45
	var best := INF
	var got := []
	for w: Array in walls:
		if not (w[1] as AABB).intersects_segment(from, from - out * 1.3): continue
		var h: Dictionary = (w[0] as TriangleMesh).intersect_ray(from, -out)
		if h.is_empty(): continue
		var d: float = from.distance_to(h.position)
		if d < best and d < 1.3:
			best = d
			var n: Vector3 = h.normal
			got = [h.position, n if n.dot(out) > 0.0 else -n, w[2]]
	return got

func list_add(list: Array, d: Dictionary, t: Transform3D, cell: int, back: float) -> void:
	list.append([d.node, d.i, t, cell + clampf(back, 0.0, 0.95)])

# Small drapes one above the other are one climbing vine: a single band of leaves from top to foot, swaying a little to each side.
func _climbers(list: Array, shades: Array, all: Array, done: Dictionary) -> void:
	for d: Dictionary in all:
		if done.has(d) or d.tall > d.wide * 1.12: continue
		var line := [d]
		var open := [d]
		while open.size():
			var q: Dictionary = open.pop_back()
			for e: Dictionary in all:
				if e in line or done.has(e) or e.tall > e.wide * 1.12: continue
				var v: Vector3 = e.at - q.at
				var aside := Vector2(v.x, v.z).length()
				if aside < 1.25 and absf(v.y) < 1.9:
					line.append(e)
					open.append(e)
		line.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.y > b.at.y)
		var high: float = line[0].at.y - line[-1].at.y
		if line.size() < 3 or high < 1.0: continue
		var out := Vector3.ZERO      # each old drape was turned its own way; the vine lies flat along the wall
		for e: Dictionary in line: out += e.out
		out = out.normalized() if out.length() > 0.2 else d.out
		var facing := _wall(line[line.size() / 2].at, out)
		if facing.size() and absf(facing[1].y) < 0.3: out = facing[1]
		var across := Vector3.UP.cross(out).normalized()
		for e: Dictionary in line: done[e] = true
		var n := maxi(int(high / 0.62), 3)
		for k in range(n, -1, -1):
			var y: float = line[0].at.y + 0.12 - high * k / n
			var at := Vector3.ZERO
			var sum := 0.0
			for e: Dictionary in line:
				var g := exp(-pow((e.at.y - y) / 0.75, 2.0)) + 1e-6
				at += e.at * g
				sum += g
			at /= sum
			var w := (0.95 if k % 2 else 0.72) * lerpf(1.0, 0.70, float(k) / n) * r.randf_range(0.9, 1.1)
			var len_ := w * r.randf_range(1.15, 1.45)
			at += across * r.randf_range(-0.08, 0.08) + out * (0.02 + 0.05 * (1.0 - float(k) / n))
			at.y = y
			var hit := _wall(at, out)
			if hit.size() and hit[2]: continue
			var near_: Dictionary = line[clampi(roundi(float(k) / n * (line.size() - 1)), 0, line.size() - 1)]
			for g in 2: list_add(list, near_, Transform3D(Basis(across * 0.46, Vector3.UP * minf(1.25, y - 0.15), out), at + across * (g - 0.5) * r.randf_range(0.10, 0.42) + out * 0.03 * g), r.randi() % 6, 0.25)      # stems that run from tuft to tuft
			list_add(list, near_, Transform3D(Basis(across * w * (1.0 if r.randf() < 0.5 else -1.0), Vector3.UP * len_, out), at + Vector3.UP * len_ * 0.13), 22 + (k + n) % 4, 0.15 * float(k) / n)

# One curtain. It ends above any glass. Pictures 20, 21: broad ones; 22 to 25: narrow ones. Never the same picture twice running.
var was := -1
func _curtain(list: Array, d: Dictionary, x: float, wide: float, tall: float) -> void:
	var len_ := tall * r.randf_range(1.05, 1.35)
	for k in 5:
		var at: Vector3 = d.at + d.x * (x + wide * (k - 2) * 0.2)
		while len_ > 0.35:
			var w := _wall(at + Vector3.DOWN * len_ * 0.62, d.out)
			if w.is_empty() or not w[2]: break
			len_ *= 0.85
	var broad := wide / len_ > 1.25
	var cell := was
	while cell == was: cell = 20 + r.randi() % 2 if broad else 22 + r.randi() % 4
	was = cell
	var w := wide * 1.22
	len_ = clampf(len_, w * (0.40 if broad else 0.8), w * (0.75 if broad else 2.2)) if len_ > 0.6 else len_
	var side: Vector3 = d.x * w * (1.0 if r.randf() < 0.5 else -1.0)
	for k in clampi(int(wide * 1.3), 1, 3):      # single vines hang free in front of it, so it has depth when you walk by
		var v := x + wide * r.randf_range(-0.42, 0.42)
		var l := len_ * r.randf_range(0.55, 1.05)
		var hit := _wall(d.at + d.x * v + Vector3.DOWN * l, d.out)
		if hit.size() and hit[2]: continue
		list_add(list, d, Transform3D(Basis(d.x * 0.42, Vector3.UP * l, d.out), d.at + d.x * v + d.out * r.randf_range(0.10, 0.17)), r.randi() % 6, 0.0)
	list_add(list, d, Transform3D(Basis(side, Vector3.UP * len_, d.out), d.at + d.x * x + Vector3.UP * len_ * 0.13), cell, r.randf() * 0.2)

func _sprig(list: Array, d: Dictionary, x: float, y: float, turn: float, len_: float, lift: float) -> void:
	var way: Vector3 = Vector3.DOWN * cos(turn) + (d.x as Vector3) * sin(turn)      # 0 hangs, PI climbs
	var root_: Vector3 = d.at + d.x * x + Vector3.UP * y
	var a := _wall(root_, d.out)
	if a.is_empty() or a[2]:
		return
	if (a[0] - d.at as Vector3).dot(d.out) > 0.14: return      # a face standing out in front of the drape: it would look stuck on
	while len_ > 0.18:                                     # shorter until all of it lies on the wall
		var b := _wall(root_ + way * len_ * 0.55, d.out)
		var c := _wall(root_ + way * len_, d.out)
		if b.size() and c.size() and not b[2] and not c[2] and absf((c[0] - a[0]).dot(d.out)) < 0.22 and absf((b[0] - a[0]).dot(d.out)) < 0.22:
			var n: Vector3 = (a[1] + c[1]).normalized()
			var down: Vector3 = c[0] - a[0]
			down = (down - n * down.dot(n)).normalized()
			down = (down + n * lift).normalized()          # its tip stands off the wall a little
			var side := down.cross(n).normalized()
			var wide := 0.5 * r.randf_range(0.8, 1.1)
			list.append([d.node, d.i, Transform3D(Basis(side * wide * (1 if r.randf() < 0.5 else -1), -down * len_, n), a[0] + n * r.randf_range(0.015, 0.05)), 8 + r.randi() % 8 % 6 + r.randf() * 0.35])
			return
		len_ *= 0.7
