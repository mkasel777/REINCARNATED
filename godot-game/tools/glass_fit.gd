# Stained glass, step 0: no window may stretch its picture. Measures every window in world/zones, sorts it by true shape and writes meshes whose
# picture lies on the glass without being pulled: world/paint/glass/fit/<zone>-<window>.res, one surface per picture (its name in the mesh's "pics").
# Prints FIT lines: the pictures that have to be drawn (tools/glass_art.py -- <folder> fit <file with these lines>).
extends SceneTree
const GlassS := preload("res://glass.gd")
const OUT := "res://world/paint/glass/fit/"
const SHAPES := [0.285, 0.47, 0.52, 0.56, 0.60, 0.645, 0.71, 0.80, 0.86, 0.92, 1.0, 1.14, 1.23, 1.33, 1.55, 1.92, 2.15]      # width for a height of one
var want := {}
func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for f in DirAccess.get_files_at("res://world/zones"):
		var zone := f.get_basename()
		if zone == "isl_far": continue
		var node: Node3D = load("res://world/zones/" + f).instantiate()
		for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var m := q.mesh.surface_get_material(0) as ShaderMaterial if q.mesh and q.mesh.get_surface_count() else null
			if m == null or not m.get_shader_parameter("kind") in [2, 3] or m.get_shader_parameter("pane") != 1.0: continue
			var t := m.get_shader_parameter("map_edge") as Texture2D
			if t == null: continue
			var n: String = t.resource_path.get_file().get_basename(); n = GlassS.SAME.get(n, n)
			if ResourceLoader.exists(GlassS.DIR + n + "_l.res"): one(zone, q, n, (load(GlassS.DIR + n + "_l.res") as Texture2D).get_size())
		node.free()
	for k: String in want: print("FIT ", k, " ", want[k][0], " ", want[k][1])
	quit()

func one(zone: String, q: MeshInstance3D, n: String, size: Vector2) -> void:
	var a := q.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size())); var sets := {}
	if n.begins_with("g_dome") or n.begins_with("gd_g_rot"):
		sets[n] = dome(v, no, ix)
	else:
		var top := {}      # along a curved roof: how far round the curve each spot is
		if n.begins_with("g_vv"): top = curve(v)
		for i in range(0, ix.size(), 3):
			var p := [ix[i], ix[i + 1], ix[i + 2]]; var e1 := v[p[1]] - v[p[0]]; var e2 := v[p[2]] - v[p[0]]; var d1 := u[p[1]] - u[p[0]]; var d2 := u[p[2]] - u[p[0]]; var det := d1.x * d2.y - d1.y * d2.x
			var c := n; var uv := [u[p[0]], u[p[1]], u[p[2]]]
			if n.begins_with("g_vv"):
				if absf(e1.cross(e2).normalized().z) > 0.9: c = need(n + "~gable", 4.4, 5.4); uv = uv.map(func(x: Vector2) -> Vector2: return Vector2(x.x, x.y * 1.5))
				else: c = need(n + "~roof", 4.7, 6.0); uv = p.map(func(x: int) -> Vector2: return Vector2(top[snappedf(v[x].x, 0.01)], u[x].y * 2.0))
			elif n.begins_with("g_fan"): c = need(n + "~gable", 2.55, 5.5); uv = uv.map(func(x: Vector2) -> Vector2: return Vector2(x.x, x.y * 2.0 - 1.0))
			elif absf(det) > 1e-9 and e1.cross(e2).length() > 1e-6:
				var w := ((e1 * d2.y - e2 * d1.y) / det).length(); var h := ((e2 * d1.x - e1 * d2.x) / det).length()
				if absf(log(w / h / (size.x / size.y))) > 0.075: c = need(n, w / h, h)
			if not sets.has(c): sets[c] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
			for k in 3: sets[c][0].append(v[p[k]]); sets[c][1].append(no[p[k]]); sets[c][2].append(uv[k])
	if sets.size() == 1 and sets.has(n) and not n.contains("dome") and not n.contains("rot"): return
	var mesh := ArrayMesh.new(); var pics := []
	for c: String in sets:
		var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = sets[c][0]; o[Mesh.ARRAY_NORMAL] = sets[c][1]; o[Mesh.ARRAY_TEX_UV] = sets[c][2]
		var st := SurfaceTool.new(); st.create_from_arrays(o); st.index(); st.commit(mesh); pics.append(c)
	mesh.set_meta("pics", pics); ResourceSaver.save(mesh, OUT + zone + "-" + q.name + ".res", ResourceSaver.FLAG_COMPRESS); print("MESH ", zone, " ", q.name, " ", pics)

func need(n: String, shape: float, high: float) -> String:
	var best := shape
	if not n.contains("~"):
		best = SHAPES[0]
		for s: float in SHAPES:
			if absf(log(s / shape)) < absf(log(best / shape)): best = s
	var c := "%s~%d" % [n, roundi(best * 1000)]; var tall := 1536.0 if high > 5.0 else 1152.0; var wide := best * tall
	if best > 1.2: wide = minf(best * 1024.0, 1920.0 if best > 2.3 else 1400.0); tall = wide / best
	want[c] = Vector2i(roundi(wide / 8) * 8, roundi(tall / 8) * 8); return c

func curve(v: PackedVector3Array) -> Dictionary:      # the highest line across the roof, measured along itself
	var hi := {}
	for p in v: var x := snappedf(p.x, 0.01); hi[x] = maxf(hi.get(x, -9.0), p.y)
	var xs := hi.keys(); xs.sort(); var s := 0.0; var o := {xs[0]: 0.0}
	for i in range(1, xs.size()): s += Vector2(xs[i] - xs[i - 1], hi[xs[i]] - hi[xs[i - 1]]).length(); o[xs[i]] = s
	for x in xs: o[x] /= s
	print("CURVE ", s); return o

# A dome of flat sides. The picture's rings follow the dome's own rings; how fast they shrink follows the slope, so shapes stay true from rim to crown.
func dome(v: PackedVector3Array, no: PackedVector3Array, ix: PackedInt32Array) -> Array:
	var box := AABB(v[0], Vector3.ZERO); for p in v: box = box.expand(p)
	var mid := box.get_center(); var angles := {}; var rim := 0.0
	for p in v: rim = maxf(rim, Vector2(p.x - mid.x, p.z - mid.z).length())
	for p in v:
		var d := Vector2(p.x - mid.x, p.z - mid.z)
		if d.length() > rim * 0.98: angles[roundi(rad_to_deg(d.angle()) * 2)] = d.angle()
	var sides := angles.size(); var first: float = angles.values()[0]; var step := TAU / sides
	var flat := func(p: Vector3) -> float: var d := Vector2(p.x - mid.x, p.z - mid.z); return d.length() * cos(fposmod(d.angle() - first, step) - step / 2)
	var rings := {}
	for p in v: rings[snappedf(flat.call(p), 0.02)] = p.y
	var rs := rings.keys(); rs.sort(); rs.reverse(); var ln := [log(0.488)]      # log of the picture radius on each ring
	for i in range(1, rs.size()): var da: float = rs[i - 1] - rs[i]; ln.append(ln[i - 1] - Vector2(da, rings[rs[i]] - rings[rs[i - 1]]).length() / da * log(rs[i - 1] / maxf(rs[i], 0.05)))
	print("DOME sides ", sides, " rings ", rs, " at ", ln.map(func(x: float) -> float: return snappedf(exp(x), 0.001)))
	var uv := func(p: Vector3) -> Vector2:
		var r: float = maxf(flat.call(p), 0.0); var i := 1
		if r < 0.03: return Vector2(0.5, 0.5)
		while i < rs.size() - 1 and r < rs[i]: i += 1
		var da: float = rs[i - 1] - rs[i]; var l: float = ln[i - 1] - Vector2(da, rings[rs[i]] - rings[rs[i - 1]]).length() / da * log(rs[i - 1] / r) if r >= rs[-1] - 0.03 else ln[-1] - log(rs[-1] / r)
		return Vector2(0.5, 0.5) + Vector2(p.x - mid.x, -(p.z - mid.z)).normalized() * exp(l)
	var o := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]; const N := 8
	for i in range(0, ix.size(), 3):
		var A := v[ix[i]]; var B := v[ix[i + 1]]; var C := v[ix[i + 2]]; var nn := no[ix[i]]
		var at := func(j: int, k: int) -> Vector3: return A + (B - A) * (float(j) / N) + (C - A) * (float(k) / N)
		for j in N:
			for k in N - j:
				var t := [at.call(j, k), at.call(j + 1, k), at.call(j, k + 1)]
				if j + k < N - 1: t.append_array([at.call(j + 1, k), at.call(j + 1, k + 1), at.call(j, k + 1)])
				for p: Vector3 in t: o[0].append(p); o[1].append(nn); o[2].append(uv.call(p))
	return o
