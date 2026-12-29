# Cleans up cushions, sofas and beds. Their baked light jumped from one small triangle to the next and the pattern started anew on every piece;
# here the light is made smooth over each cushion and one pattern is laid over the whole of it, centred. Godot --headless --path . -s tools/seat_build.gd -- <place> ...
extends SceneTree
const OUT := "res://world/paint/"
const KINDS := ["fabric", "fabric2", "seat", "velvet", "linen"]
const CELL := 0.07
const TILE := 0.8            # metres to one repeat of the picture
const REPEAT := {"fabric": 3, "fabric2": 3, "seat": 4, "velvet": 2, "linen": 3}

func _initialize() -> void:
	for part in OS.get_cmdline_user_args():
		var node: Node = load("res://world/zones/%s.scn" % part).instantiate()
		for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var kind := String(q.name).get_slice("_", 0)
			var m := q.mesh.surface_get_material(0) as ShaderMaterial
			if not kind in KINDS or m == null or m.get_shader_parameter("mode") != 1 or kind == "linen" and part != "bed":
				continue
			var t := Time.get_ticks_msec()
			var mesh := clean(q.mesh, REPEAT[kind])
			ResourceSaver.save(mesh, OUT + "soft_%s_%s.res" % [part, q.name], ResourceSaver.FLAG_COMPRESS)
			print("SOFT ", part, " ", q.name, " ", mesh.surface_get_array_len(0), " in ", Time.get_ticks_msec() - t, " ms")
		node.free()
	quit()

var up := PackedInt32Array()
func root_(i: int) -> int:
	while up[i] != i:
		up[i] = up[up[i]]
		i = up[i]
	return i

func clean(mesh: Mesh, repeat: int) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	# which corners belong to the same cushion
	var seen := {}
	var id := PackedInt32Array()
	up.clear()
	for p in v:
		var k := Vector3i((p * 500.0).round())
		if not seen.has(k):
			seen[k] = up.size()
			up.append(up.size())
		id.append(seen[k])
	for i in range(0, ix.size(), 3):
		up[root_(id[ix[i]])] = root_(id[ix[i + 1]])
		up[root_(id[ix[i + 1]])] = root_(id[ix[i + 2]])
	var pieces := {}
	var of := PackedInt32Array()
	for i in v.size():
		var r := root_(id[i])
		of.append(r)
		if not pieces.has(r):
			pieces[r] = PackedVector3Array()
		pieces[r].append(v[i])
	# how each one is turned: the way round in which it fits the smallest box
	var frames := {}
	for r: int in pieces:
		var pts: PackedVector3Array = pieces[r]
		var least := INF
		var best := Basis()
		var box := AABB()
		for d in range(0, 90, 2):
			var b := Basis(Vector3.UP, deg_to_rad(d))
			var e := AABB(pts[0] * b, Vector3.ZERO)
			for i in range(0, pts.size(), maxi(1, pts.size() / 150)):
				e = e.expand(pts[i] * b)
			var s := e.size.x * e.size.z * (1.0 if d == 0 else 1.01)
			if s < least:
				least = s
				best = b
				box = e
		var big := Vector3(box.size.y * box.size.z, box.size.x * box.size.z, box.size.x * box.size.y)
		frames[r] = [best, box, big.max_axis_index()]
	# light: gathered in small cells by cushion, place and facing, then spread softly to neighbours
	var cells := {}
	for i in v.size():
		var f: Array = frames[of[i]]
		var p: Vector3 = (v[i] * (f[0] as Basis) / CELL).floor()
		var l := Vector3(pow(c[i].r, 2.2), pow(c[i].g, 2.2), pow(c[i].b, 2.2))
		var w := l.dot(Vector3(0.3, 0.59, 0.11)) + 0.004      # black specks come from corners buried in something: they count for little
		var m := n[i] * (f[0] as Basis)
		for k in 3:
			var g: float = m[k] * m[k] * w
			if g < w * 0.05: continue
			var key := [of[i], k * 2 + (1 if m[k] > 0.0 else 0), Vector3i(p)]
			var was: Vector4 = cells.get(key, Vector4.ZERO)
			cells[key] = was + Vector4(l.x, l.y, l.z, 1.0) * g
	var soft := {}
	for key: Array in cells:
		var sum := Vector4.ZERO
		for x in range(-2, 3):
			for y in range(-2, 3):
				for z in range(-2, 3):
					var o: Variant = cells.get([key[0], key[1], key[2] + Vector3i(x, y, z)])
					if o != null:
						sum += (o as Vector4) / pow((o as Vector4).w, 0.5) * exp(-(x * x + y * y + z * z) * 0.28)
		soft[key] = Vector3(sum.x, sum.y, sum.z) / maxf(sum.w, 1e-9)
	var light := func(i: int) -> Color:
		var f: Array = frames[of[i]]
		var p: Vector3 = v[i] * (f[0] as Basis) / CELL - Vector3.ONE * 0.5
		var m := n[i] * (f[0] as Basis)
		var sum := Vector3.ZERO
		var all := 0.0
		for k in 3:
			if m[k] * m[k] < 0.05: continue
			for j in 8:
				var o := Vector3(j & 1, (j >> 1) & 1, j >> 2)
				var q: Vector3 = p.floor() + o
				var e: Variant = soft.get([of[i], k * 2 + (1 if m[k] > 0.0 else 0), Vector3i(q)])
				if e == null: continue
				var t: Vector3 = Vector3.ONE - (p - q).abs()
				var w: float = (t.x * t.y * t.z + 0.001) * m[k] * m[k]
				sum += (e as Vector3) * w
				all += w
		if all <= 0.0: return c[i]
		sum /= all
		return Color(pow(minf(sum.x, 1.0), 1 / 2.2), pow(minf(sum.y, 1.0), 1 / 2.2), pow(minf(sum.z, 1.0), 1 / 2.2))
	var tint := []
	for i in v.size():
		tint.append(light.call(i))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := 0.5 / repeat
	for i in range(0, ix.size(), 3):
		var f: Array = frames[of[ix[i]]]
		var b: Basis = f[0]
		var box: AABB = f[1]
		var mid := box.get_center()
		var way := ((v[ix[i + 1]] - v[ix[i]]).cross(v[ix[i + 2]] - v[ix[i]]) * b).normalized().abs() as Vector3
		var main: int = f[2]
		way[main] *= 1.9                      # rounded edges carry on the pattern of the big face
		var k := way.max_axis_index()
		for j in 3:
			var p := v[ix[i + j]] * b - mid
			var uv: Vector2
			if main == 1:                     # a seat: pattern centred on top, folded down over the sides
				var drop := box.size.y / 2 - p.y
				uv = Vector2(p.x, p.z) if k == 1 else Vector2(p.x, signf(p.z) * (box.size.z / 2 + drop)) if k == 2 else Vector2(signf(p.x) * (box.size.x / 2 + drop), p.z)
			elif main == 2:                   # a back, standing
				uv = Vector2(p.x, -p.y) if k != 0 else Vector2(p.z, -p.y)
			else:
				uv = Vector2(p.z, -p.y) if k != 2 else Vector2(p.x, -p.y)
			if k == 1 and main != 1:
				uv = Vector2(p.x, p.z) if main == 2 else Vector2(p.z, p.x)
			uv = uv / TILE
			st.set_uv(Vector2(uv.x + half, 1.0 - (uv.y + half)))
			st.set_normal(n[ix[i + j]])
			st.set_color(tint[ix[i + j]])
			st.add_vertex(v[ix[i + j]])
	st.index()
	return st.commit()
