# Makes the table linen: for each size of table a long round cloth that hangs in folds with a square one laid over it, and a plate.
# Takes the old stiff cloths and plates out of the places' meshes and keeps their baked light. Godot --headless --path . -s tools/cloth_build.gd
extends SceneTree
const OUT := "res://world/paint/"
const AROUND := 168
const TOP := 0.762
var folds := 13

func _initialize() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://paint_src/damask.png"))
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(img), OUT + "damask.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(plate(), OUT + "plate.res", ResourceSaver.FLAG_COMPRESS)
	var sizes := {}
	var all := {}
	for part: String in ["inside", "row"]:
		var node: Node = load("res://world/zones/%s.scn" % part).instantiate()
		for q: MeshInstance3D in node.find_children("linen_*", "MeshInstance3D", true, false):
			var got := clear(q.mesh)
			if got.is_empty():
				continue
			for t: Array in got.tables:
				sizes[roundi(t[1] * 100)] = t[1]
			ResourceSaver.save(got.mesh, OUT + "linen_%s.res" % part, ResourceSaver.FLAG_COMPRESS)
			ResourceSaver.save(ImageTexture.create_from_image(got.light), OUT + "linen_%s_light.res" % part, ResourceSaver.FLAG_COMPRESS)
			all[part] = {"node": String(q.name), "tables": got.tables, "plates": got.plates}
			print(part, " ", q.name, " tables ", got.tables.size(), " plates ", got.plates.size())
		node.free()
	for r: int in sizes:
		folds = roundi(sizes[r] * 21)
		ResourceSaver.save(cloth(sizes[r]), OUT + "cloth%d.res" % r, ResourceSaver.FLAG_COMPRESS)
	print("sizes ", sizes)
	FileAccess.open(OUT + "tables.dat", FileAccess.WRITE).store_var(all)
	quit()

# The folds: rounded outside, pinched inside, no two alike.
func fold(a: float) -> float:
	var s := sin(folds * a + 1.1 * sin(2 * a + 0.7) + 0.8 * sin(3 * a + 2.1) + 0.5 * sin(5 * a))
	return (1.0 - 2.0 * pow(0.5 - 0.5 * s, 1.5)) * (0.72 + 0.28 * sin(3 * a + 1.3) * sin(2 * a + 0.4))

# Where a point of the cloth lies: s metres from its middle, in direction a.
func place(r: float, s: float, a: float, over: float) -> Vector3:
	const BEND := 0.022
	var h := s - r + BEND * 0.8
	var lift := over * 0.004
	if h <= 0.0:
		return Vector3(cos(a) * s, TOP + lift, sin(a) * s)
	var t := minf(h / (BEND * PI / 2), 1.0) * PI / 2
	var down := maxf(h - BEND * PI / 2, 0.0)
	var grow := smoothstep(0.0, 0.34, down)
	var out := r - BEND * 0.8 + sin(t) * BEND + 0.075 * down + 0.066 * grow * fold(a) + over * (0.004 + 0.030 * smoothstep(0.0, 0.1, down) + 0.010 * grow * sin(folds * 2.0 * a + 0.8))
	var y := TOP + lift - (1.0 - cos(t)) * BEND - down
	var turn := a + 0.20 / folds * grow * cos(folds * a)
	return Vector3(cos(turn) * out, y, sin(turn) * out)

func cloth(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for over in 2:
		var rows: Array = [0.0, 0.4, 0.8, 0.93, 0.965, 1.0]
		var side := r * 1.17
		var n := 14 if over == 0 else 9
		for j in rows.size() + n:
			for i in AROUND + 1:
				var a := TAU * i / AROUND
				var c := pow(pow(absf(cos(a)), 14.0) + pow(absf(sin(a)), 14.0), -1.0 / 14.0)
				var edge := r + 0.53 if over == 0 else side * c
				var s: float = r * rows[j] * 0.99 if j < rows.size() else r * 0.99 + (edge - r * 0.99) * (j - rows.size() + 1) / n
				var p := place(r, s, a, over)
				var e := 0.004
				var du := place(r, s, a + 0.012, over) - place(r, s, a - 0.012, over)
				var dv := place(r, s + e, a, over) - place(r, maxf(s - e, 0.0), a, over)
				var nn := du.cross(dv).normalized() if s > 0.01 else Vector3.UP
				var m := Vector2(cos(a), sin(a)) * s
				var hem := edge - s if over == 0 else side - maxf(absf(m.x), absf(m.y))
				st.set_normal(nn)
				st.set_uv(m)
				st.set_uv2(Vector2(hem, a * r if over == 0 else (m.y if absf(m.x) > absf(m.y) else m.x)))
				st.set_color(Color(over, 0.5 + 0.5 * fold(a), clampf((s - r) / 0.5, 0.0, 1.0)))
				st.add_vertex(p)
		var many := rows.size() + n
		for j in many - 1:
			for i in AROUND:
				var k := base + j * (AROUND + 1) + i
				for q: int in [k, k + 1, k + AROUND + 1, k + 1, k + AROUND + 2, k + AROUND + 1]:
					st.add_index(q)
		base += many * (AROUND + 1)
	return st.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)

func plate() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := [[0.0, 0.004], [0.072, 0.004], [0.082, 0.007], [0.094, 0.013], [0.126, 0.018], [0.130, 0.0165], [0.126, 0.013], [0.090, 0.0]]
	for j in line.size():
		for i in 41:
			var a := TAU * i / 40
			var b: Array = line[maxi(j - 1, 0)]
			var c: Array = line[mini(j + 1, line.size() - 1)]
			var d := Vector2(c[0] - b[0], c[1] - b[1]).normalized()
			st.set_normal(Vector3(cos(a) * -d.y, d.x, sin(a) * -d.y).normalized())
			st.set_uv(Vector2(cos(a), sin(a)) * line[j][0])
			st.set_uv2(Vector2(line[j][0], a))
			st.set_color(Color(1, 1, 0))
			st.add_vertex(Vector3(cos(a) * line[j][0], line[j][1], sin(a) * line[j][0]))
	for j in line.size() - 1:
		for i in 40:
			var k := j * 41 + i
			for q: int in [k, k + 1, k + 41, k + 1, k + 42, k + 41]:
				st.add_index(q)
	return st.commit()

func clear(mesh: Mesh) -> Dictionary:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var mid: Array[Vector2] = []
	var sums: Array = []
	for p in v:      # candle sticks mark the middles
		if absf(p.y - 0.93) > 0.004:
			continue
		var f := Vector2(p.x, p.z)
		var k := -1
		for i in mid.size():
			if mid[i].distance_to(f) < 0.12: k = i
		if k < 0:
			mid.append(f)
			sums.append(AABB(p, Vector3.ZERO))
		else:
			sums[k] = sums[k].expand(p)
	if mid.is_empty() or c.is_empty():
		return {}
	var tables := []
	for b: AABB in sums:
		tables.append([Vector3(b.get_center().x, 0.0, b.get_center().z), 0.0])
	var who := PackedInt32Array()
	for p in v:
		var k := -1
		for i in tables.size():
			var d := Vector2(p.x - tables[i][0].x, p.z - tables[i][0].z).length()
			if d < 0.90 and p.y > 0.25 and p.y < 0.79:
				k = i
				if absf(p.y - 0.76) < 0.003: tables[i][1] = maxf(tables[i][1], d)
		who.append(k)
	for t: Array in tables:
		t[1] = snappedf(t[1], 0.01)
	# baked light, by direction and by height: middle, half way, rim, upper and lower part of the hanging cloth
	const W := 16
	var tot := PackedFloat32Array()
	tot.resize(W * 5 * tables.size() * 4)
	var keep := PackedInt32Array()
	var plates := []
	for i in v.size():
		var k := who[i]
		if k < 0: continue
		var p: Vector3 = v[i] - tables[k][0]
		var d := Vector2(p.x, p.z).length()
		if d < 0.05 and p.y > 0.75: continue
		if p.y > 0.77:
			var hit := false
			for q: Array in plates:
				if q[0] == k and Vector2(v[i].x, v[i].z).distance_to(q[2]) < 0.29:
					q[1] = q[1].expand(v[i])
					hit = true
			if not hit: plates.append([k, AABB(v[i], Vector3.ZERO), Vector2(v[i].x, v[i].z)])
			continue
		var h: int = (0 if d < tables[k][1] * 0.35 else 1 if d < tables[k][1] * 0.8 else 2) if p.y > 0.755 else (3 if p.y > 0.55 else 4)
		var at := atan2(p.z, p.x) / TAU * W
		for s in W:
			var g := absf(fposmod(at - s + W / 2.0, W) - W / 2.0)
			var w := exp(-g * g * 0.9) + 1e-6
			var o := ((k * 5 + h) * W + s) * 4
			tot[o] += pow(c[i].r, 2.2) * w; tot[o + 1] += pow(c[i].g, 2.2) * w; tot[o + 2] += pow(c[i].b, 2.2) * w; tot[o + 3] += w
	var img := Image.create(W, 5 * tables.size(), false, Image.FORMAT_RGBAH)
	for y in img.get_height():
		for x in W:
			var o := (y * W + x) * 4
			var w := maxf(tot[o + 3], 1e-9)
			img.set_pixel(x, y, Color(tot[o] / w, tot[o + 1] / w, tot[o + 2] / w))
	for i in range(0, ix.size(), 3):
		var gone := true
		for j in 3:
			var n := ix[i + j]
			if who[n] < 0 or Vector2(v[n].x - tables[who[n]][0].x, v[n].z - tables[who[n]][0].z).length() < 0.05 and v[n].y > 0.77: gone = false
		if not gone: keep.append_array([ix[i], ix[i + 1], ix[i + 2]])
	a[Mesh.ARRAY_INDEX] = keep
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var dishes := []
	for q: Array in plates:
		var e: Vector3 = q[1].get_center()
		dishes.append([q[0], Vector3(e.x, TOP + 0.005, e.z)])
	return {"mesh": m, "tables": tables, "plates": dishes, "light": img}
