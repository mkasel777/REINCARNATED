# Packs the hand-painted look into world/paint: pictures, foliage shapes, bookshelf, far-off places.
# Needs a window (it photographs the foliage). Run: Godot --path . -s tools/paint_build.gd [-- pics|plants|shelf|far|trees ...]
extends SceneTree
const OUT := "res://world/paint/"
var r := RandomNumberGenerator.new()
var P: PackedVector3Array; var N: PackedVector3Array; var U: PackedVector2Array; var U2: PackedVector2Array; var C: PackedColorArray

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var want := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(OUT)
	if want.is_empty() or "pics" in want: _pics()
	if want.is_empty() or "plants" in want: await _plants()
	if want.is_empty() or "shelf" in want: _shelf()
	if want.is_empty() or "open" in want:
		var open_: RefCounted = load("res://tools/tree_open.gd").new()
		for style in [5, 6, 8, 9]: for v in 4: for far: bool in [false, true]: ResourceSaver.save(open_.open(style, v, far), OUT + "open%d_%d%s.res" % [style, v, "_far" if far else ""], ResourceSaver.FLAG_COMPRESS)
		for v in 2: for far: bool in [false, true]: ResourceSaver.save(open_.open(0, v, far), OUT + "spire%d%s.res" % [v, "_far" if far else ""], ResourceSaver.FLAG_COMPRESS)
	if want.is_empty() or "trees" in want:
		var t: RefCounted = load("res://tools/tree_models.gd").new()
		var fine: RefCounted = load("res://tools/tree_fine.gd").new()
		for v in 5: for far: bool in [false, true]: ResourceSaver.save(fine.fine(v > 2, v % 3, far), OUT + "olive%d%s.res" % [v, "_far" if far else ""], ResourceSaver.FLAG_COMPRESS)
		var calm: RefCounted = load("res://tools/tree_calm.gd").new()
		for v in 5: for far: bool in [false, true]: ResourceSaver.save(calm.calm(v > 2, v % 3, far), OUT + "crown%d%s.res" % [v, "_far" if far else ""], ResourceSaver.FLAG_COMPRESS)
		for style in [1, 2]: for v in 5: ResourceSaver.save(t.make(style, v > 2, v % 3), OUT + "tree%d_%d.res" % [style, v], ResourceSaver.FLAG_COMPRESS)
	quit()

func _pics() -> void:
	var only := Array(OS.get_cmdline_user_args()).filter(func(n: String) -> bool: return FileAccess.file_exists("res://paint_src/%s.png" % n))      # name some to do only those
	for f in DirAccess.get_files_at("res://paint_src"):
		if not f.ends_with(".png") or f == "dabs.png": continue
		if only.size() > 0 and not f.get_basename() in only: continue
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://paint_src/" + f)); var n := f.get_basename()
		if n == "lawn": img.convert(Image.FORMAT_RG8)
		else:
			var cut := n in ["bushes", "sprays", "mass", "boughs", "boughs_n", "rind", "grit"]
			if cut and n not in ["rind", "grit"]: img.fix_alpha_edges()
			img.generate_mipmaps(); img.compress(Image.COMPRESS_BPTC if cut else Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_GENERIC if n in ["sprays", "mass", "boughs", "boughs_n", "rind", "grit"] else Image.COMPRESS_SOURCE_SRGB)
		ResourceSaver.save(ImageTexture.create_from_image(img), OUT + n + ".res", ResourceSaver.FLAG_COMPRESS)
	print("pictures done")

func _shared(m: ArrayMesh) -> ArrayMesh:
	var s := SurfaceTool.new(); s.create_from(m, 0); s.index(); return s.commit()
func _new() -> void: P = []; N = []; U = []; U2 = []; C = []
func _mesh() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_COLOR] = C
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var s := SurfaceTool.new(); s.create_from(m, 0); s.index(); s.optimize_indices_for_cache(); return s.commit()      # corners shared between triangles are worked out once

# ---------- foliage ----------
# cell: which of the eight shapes. Corner colour: tone, turn, and which corner it is.
func _cell(cell: int, x: float, y: float) -> Vector2: return Vector2((cell % 4 + 0.01 + 0.98 * x) / 4.0, (cell / 4 + 0.01 + 0.98 * y) / 2.0)
func _puff(at: Vector3, out: Vector3, size: float, cell: int, kind: float, tone: float) -> void:
	var turn := r.randf_range(0.28, 0.72); var flip := false      # the painted light always comes from the upper left
	for k in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
		P.append(at); N.append(out); U.append(_cell(cell, 1.0 - k[0] if flip else k[0], 1.0 - k[1])); U2.append(Vector2(size, kind)); C.append(Color(tone, turn, k[0], k[1]))
func _strip(line: Array, wide: Array, side: Vector3, cell: int, kind: float, t0: float, t1: float) -> void:      # a ribbon along a line, the shape painted along it
	for i in line.size() - 1:
		var q := []
		for j in [i, i + 1]:
			var v := float(j) / (line.size() - 1); var n: Vector3 = (line[mini(j + 1, line.size() - 1)] - line[maxi(j - 1, 0)]).cross(side).normalized(); if n.y < 0: n = -n
			for s in [-1, 1]: q.append([line[j] + side * s * wide[j] / 2, n, _cell(cell, 0.5 + s * {4: 0.25, 5: 0.27, 6: 0.34}.get(cell, 0.5), 1.0 - v), lerpf(t0, t1, v)])
		for k in [0, 1, 3, 0, 3, 2]: P.append(q[k][0]); N.append(q[k][1]); U.append(q[k][2]); U2.append(Vector2(1, kind)); C.append(Color(q[k][3], 0.5, 0, 0))

func _model(name: String, v: int) -> ArrayMesh:
	r.seed = hash(name) + v; _new()
	match name:
		"leaf", "blos":
			# thought of as shapes: one large mass, two middling, a few small ones on the outline, never evenly spread. Each dab is itself a painted mass (tools/shape_paint.gd)
			var lead := v * 2.1 + r.randf()
			for q: Array in [[0.0, 0.00, 0.10, 0.33], [2.6, -0.10, 0.16, 0.29], [4.4, -0.12, 0.17, 0.28],      # turn, height, how far out, size
					[0.4, 0.13, 0.20, 0.255], [2.3, 0.10, 0.27, 0.215], [3.7, 0.17, 0.20, 0.235], [5.3, 0.02, 0.29, 0.225], [1.3, -0.12, 0.29, 0.215], [3.1, -0.17, 0.29, 0.20], [4.7, -0.18, 0.28, 0.205],
					[0.9, 0.27, 0.12, 0.165], [3.3, -0.02, 0.38, 0.135], [5.8, -0.16, 0.36, 0.140], [2.0, 0.24, 0.24, 0.130]]:
				var a: float = q[0] + lead + r.randf_range(-0.25, 0.25); var p := Vector3(cos(a) * q[2], q[1] + r.randf_range(-0.03, 0.03), sin(a) * q[2])
				var bloom: bool = name == "blos" and q[3] < 0.27 and r.randf() < 0.75
				_puff(p, p.normalized(), q[3] * r.randf_range(0.93, 1.08), 3 if bloom else r.randi() % 3, 1.0 if bloom else 0.0, 0.46)
		"ivy", "will":
			var w := name == "will"; var n := 7 if w else 6
			for i in n:
				var x := (i + 0.5) / n - 0.5; x = x * 0.86 + r.randf_range(-0.04, 0.04); var len_ := r.randf_range(0.55, 0.98); var m := 7 if w else 5; var z := r.randf_range(-0.05, 0.07)
				for j in m:
					var y0 := -len_ * j / m * 0.92; var y1 := y0 - len_ / m * (2.1 if w else 1.45); var sz := (0.20 if w else 0.25) * (1.0 - 0.45 * j / m); var ang := r.randf_range(-0.7, 0.7); var line := []; for q in 3: line.append(Vector3(x + sin(j * 1.7 + i) * 0.025, lerpf(y1, y0, q / 2.0), z + sin(q * 1.5) * 0.03 + j * 0.008))
					_strip(line, [sz, sz, sz], Vector3(cos(ang), 0, sin(ang)), 5 if w else 4, 2.0 if w else 0.0, 0.50 + 0.10 * j / m, 0.34 + 0.12 * (i % 2))
		"fern":
			# eight broad fronds in two sizes: long ones low and open, short ones upright in the middle. One tone per frond, so the plant falls into a lit and a shaded side
			for i in 8:
				var a := TAU * i / 8 * 1.0 + r.randf_range(-0.22, 0.22); var o := Vector3(cos(a), 0, sin(a)); var small := i % 3 == 2; var L := r.randf_range(0.44, 0.56) if small else r.randf_range(0.72, 0.90); var top := r.randf_range(0.52, 0.66) if small else r.randf_range(0.30, 0.44); var line := []
				for q in 8: var t := q / 7.0; line.append(o * L * t + Vector3.UP * (sin(t * 2.55) * top))
				var w := 0.34 if small else 0.44; var tone := clampf(0.50 + 0.30 * o.dot(Vector3(-0.6, 0, 0.8)) + (0.12 if small else 0.0), 0.0, 1.0)
				_strip(line, [w, w, w, w, w, w * 0.95, w * 0.9, w * 0.8], Vector3(-o.z, 0, o.x), 6, 3.0, tone - 0.10, tone + 0.08)
		"grass":
			for i in 4:      # few broad tufts, one leading, the rest lower round it
				var a := PI * i / 4 + r.randf_range(-0.25, 0.25); var s := Vector3(cos(a), 0, sin(a)); var o := Vector3(-s.z, 0, s.x) * (1 if i % 2 else -1); var h: float = [1.0, 0.72, 0.82, 0.55][i] * r.randf_range(0.9, 1.05); var line := []; var c := Vector3(r.randf_range(-0.16, 0.16), 0, r.randf_range(-0.16, 0.16))
				for q in 4: var t := q / 3.0; line.append(c + o * t * t * 0.26 + Vector3.UP * h * t * (1.0 - 0.10 * t))
				_strip(line, [0.72, 0.78, 0.84, 0.90], s, 7, 3.0, 0.34, 0.66)
	return _mesh()

const PUFF := {"leaf": 1.0, "blos": 1.0}
func _plants() -> void:
	var names: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/plants/names.json"))
	var mine := {}
	for n in ["leaf", "blos", "ivy", "will", "fern", "grass"]:
		var all := []
		for v in 3: var m := _model(n, v); ResourceSaver.save(m, OUT + "%s%d.res" % [n, v], ResourceSaver.FLAG_COMPRESS); all.append(m)
		mine[n] = all
	_new()                                       # the short lawn: five blades, each bent, with a lit and a shaded half
	r.seed = 5
	for i in 5:
		var a := TAU * i / 5 + r.randf_range(-0.4, 0.4); var o := Vector3(cos(a), 0, sin(a)); var s := Vector3(-o.z, 0, o.x); var h := r.randf_range(0.6, 1.1); var lean := r.randf_range(0.15, 0.75); var c := o * r.randf_range(0.05, 0.42); var wide := r.randf_range(0.10, 0.15); var id := r.randf()
		var pt := func(t: float, k: float) -> Vector3: return c + o * lean * t * t + Vector3.UP * h * t + s * wide * k * (1.0 - t * 0.35)
		for half in 2:
			var k := -1.0 if half == 0 else 1.0
			for t in [[pt.call(0, 0), pt.call(0, k * 0.8), pt.call(0.5, k), 0, 0, 0.5], [pt.call(0, 0), pt.call(0.5, k), pt.call(0.5, 0), 0, 0.5, 0.5], [pt.call(0.5, 0), pt.call(0.5, k), pt.call(1, 0), 0.5, 0.5, 1]]:
				for j in 3: P.append(t[j]); N.append(Vector3.UP); U.append(Vector2(half, t[3 + j])); U2.append(Vector2(id, 0)); C.append(Color.WHITE)
		if i == 2: ResourceSaver.save(_mesh(), OUT + "turf_far.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(_mesh(), OUT + "turf.res", ResourceSaver.FLAG_COMPRESS)
	# photographs for the far-away cards, laid over the old sheets so the flowers stay as they are
	var box := {"leaf": [0.56, -0.5, 0.56, 0.25], "blos": [0.56, -0.5, 0.56, 0.25], "ivy": [0.58, -1.12, 0.03, 0.0], "will": [0.58, -1.15, 0.03, 0.0], "fern": [0.9, -0.03, 0.66, 0.0], "grass": [0.78, -0.02, 0.98, 0.0]}
	for lib in ["plain", "fine"]:
		var view := SubViewport.new(); view.size = Vector2i(4096, 2048); view.transparent_bg = true; view.own_world_3d = true; view.msaa_3d = Viewport.MSAA_4X; view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(view)
		var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 2048; cam.near = 1.0; cam.far = 3000.0; view.add_child(cam); cam.position = Vector3(2048, 1024, 1500); cam.current = true
		var dims: Image = load("res://world/plants/dims_%s.res" % lib).get_image(); var sheet: Image = load("res://world/tex/sheet_%s.res" % lib).get_image(); sheet.decompress(); sheet.clear_mipmaps(); sheet.convert(Image.FORMAT_RGBA8)
		for n: String in mine:
			var i := names.find(n); var d: Array = box[n]; dims.set_pixel(i, 0, Color(d[0], d[1], d[2], d[3]))
			for v in 3: for k in 2:
				var cell := (i * 3 + v) * 2 + k; if cell >= 128: continue
				var node := MeshInstance3D.new(); node.mesh = mine[n][v]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/leafy.gdshader"); m.set_shader_parameter("dab", load(OUT + "bushes.res")); m.set_shader_parameter("atlas", true); m.set_shader_parameter("puff", PUFF.get(n, 0.0)); node.material_override = m; node.custom_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 8)
				var sx: float = 123.0 / d[0]; var sy: float = 246.0 / (d[2] - d[1]); var turn := Basis(Vector3.UP, 0.0 if n in ["ivy", "will"] else k * 1.3)
				node.transform = Transform3D(Basis.from_scale(Vector3(sx, sy, 80.0)) * turn, Vector3((cell % 16) * 256 + 128, (cell / 16) * 256 + 5 - d[1] * sy, 0)); view.add_child(node)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8)
		for n: String in mine:
			var i := names.find(n)
			for k in 6: var cell := i * 6 + k; if cell < 128: var at := Rect2i((cell % 16) * 256, 2048 - 256 * (cell / 16 + 1), 256, 256); sheet.blit_rect(img, at, at.position)
		sheet.fix_alpha_edges(); if OS.has_environment("LOOK"): sheet.save_png(OS.get_environment("LOOK") + "/sheet_new_%s.png" % lib)
		sheet.generate_mipmaps(); sheet.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB)
		ResourceSaver.save(ImageTexture.create_from_image(sheet), OUT + "sheet_%s.res" % lib, ResourceSaver.FLAG_COMPRESS); ResourceSaver.save(ImageTexture.create_from_image(dims), OUT + "dims_%s.res" % lib); view.queue_free()
	# bushes, blossom, ivy and willow are photographed once more, four times as finely, on a sheet of their own
	var big := SubViewport.new(); big.size = Vector2i(3072, 2048); big.transparent_bg = true; big.own_world_3d = true; big.msaa_3d = Viewport.MSAA_4X; big.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(big)
	var eye := Camera3D.new(); eye.projection = Camera3D.PROJECTION_ORTHOGONAL; eye.size = 2048; eye.near = 1.0; eye.far = 3000.0; big.add_child(eye); eye.position = Vector3(1536, 1024, 1500); eye.current = true; var at_ := 0
	for n: String in ["leaf", "blos", "ivy", "will"]:
		var d: Array = box[n]
		for v in 3: for k in 2:
			var node := MeshInstance3D.new(); node.mesh = mine[n][v]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/leafy.gdshader"); m.set_shader_parameter("dab", load(OUT + "bushes.res")); m.set_shader_parameter("atlas", true); m.set_shader_parameter("puff", PUFF.get(n, 0.0)); node.material_override = m; node.custom_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 8)
			var sx: float = 246.0 / d[0]; var sy: float = 492.0 / (d[2] - d[1]); node.transform = Transform3D(Basis.from_scale(Vector3(sx, sy, 80.0)) * Basis(Vector3.UP, 0.0 if n in ["ivy", "will"] else k * 1.3), Vector3((at_ % 6) * 512 + 256, (at_ / 6) * 512 + 10 - d[1] * sy, 0)); big.add_child(node); at_ += 1
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var shot := big.get_texture().get_image(); shot.convert(Image.FORMAT_RGBA8); shot.fix_alpha_edges(); if OS.has_environment("LOOK"): shot.save_png(OS.get_environment("LOOK") + "/sheet_leaves.png")
	shot.generate_mipmaps(); shot.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB); ResourceSaver.save(ImageTexture.create_from_image(shot), OUT + "sheet_leaves.res", ResourceSaver.FLAG_COMPRESS)
	print("foliage done")

# ---------- the bedroom bookshelf ----------
var old := {}      # light that fell on the old one, by 15 cm cell
func _q(g: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, uv: Array, shade := 1.0) -> void:     # points are x east, y north, z up
	if not sets.has(g): sets[g] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray()]
	var p := [a, b, c, d]
	for k in [0, 1, 2, 0, 2, 3]: sets[g][0].append(Vector3(p[k].x, p[k].z, -p[k].y)); sets[g][1].append(Vector3(n.x, n.z, -n.y)); sets[g][2].append(uv[k]); sets[g][3].append(_lit(p[k], n) * Color(shade, shade, shade))
var sets := {}
var rng_ := 1.0
func _lit(p: Vector3, n: Vector3) -> Color:
	var s := Vector3.ZERO; var w := 0.0001
	for k: Vector3i in old:
		var q := (Vector3(k) + Vector3.ONE * 0.5) * 0.15; var e := 1.0 / (0.01 + Vector2(q.y - p.y, q.z - p.z).length_squared()); e *= e; s += old[k] * e; w += e
	s /= w; var into := clampf((p.x + 4.93) / 0.68, 0.0, 1.0); var k := lerpf(0.30, 1.0, into) * (1.0 if n.x > 0.5 else 0.95 if n.z > 0.5 else 0.50 if n.z < -0.5 else 0.68); s *= k
	return Color(pow(clampf(s.x, 0, 1), 1 / 2.2), pow(clampf(s.y, 0, 1), 1 / 2.2), pow(clampf(s.z, 0, 1), 1 / 2.2))
func _box(g: String, a: Vector3, b: Vector3, m := 1.0) -> void:            # a..b opposite corners; wood grain runs along the longest side
	var d := b - a
	var flat := func(u: float, v: float, along: bool) -> Vector2: return Vector2(v, u) / m if along else Vector2(u, v) / m
	var cut := func(o: Vector3, e: Vector3, f: Vector3, n: Vector3) -> void:
		var L := e.length(); var H := f.length(); var ne := maxi(1, ceili(L / 0.35)); var nf := maxi(1, ceili(H / 0.35)); var al := L > H; var j := Vector2(o.y * 1.7 + o.z, o.x + o.z * 2.3)
		for x in ne: for y in nf:
			var c := []; for k in [[0, 0], [1, 0], [1, 1], [0, 1]]: c.append(Vector2(float(x + k[0]) / ne, float(y + k[1]) / nf))
			_q(g, o + e * c[0].x + f * c[0].y, o + e * c[1].x + f * c[1].y, o + e * c[2].x + f * c[2].y, o + e * c[3].x + f * c[3].y, n, c.map(func(t: Vector2) -> Vector2: return flat.call(t.x * L, t.y * H, al) + j))
	cut.call(Vector3(b.x, a.y, a.z), Vector3(0, d.y, 0), Vector3(0, 0, d.z), Vector3.RIGHT); cut.call(Vector3(a.x, a.y, b.z), Vector3(d.x, 0, 0), Vector3(0, d.y, 0), Vector3(0, 0, 1)); cut.call(a, Vector3(d.x, 0, 0), Vector3(0, d.y, 0), Vector3(0, 0, -1)); cut.call(a, Vector3(d.x, 0, 0), Vector3(0, 0, d.z), Vector3(0, -1, 0)); cut.call(Vector3(a.x, b.y, a.z), Vector3(d.x, 0, 0), Vector3(0, 0, d.z), Vector3(0, 1, 0))
func _turned(g: String, at: Vector3, prof: Array, seg := 10, m := 0.5) -> void:
	for j in prof.size() - 1: for i in seg:
		var a := TAU * i / seg; var b := TAU * (i + 1) / seg; var f := func(k: int, t: float) -> Vector3: return at + Vector3(cos(t) * prof[k][0], sin(t) * prof[k][0], prof[k][1])
		var n := Vector3(cos((a + b) / 2), sin((a + b) / 2), 0.0 if absf(prof[j + 1][1] - prof[j][1]) > absf(prof[j + 1][0] - prof[j][0]) else 1.0).normalized()
		_q(g, f.call(j, a), f.call(j, b), f.call(j + 1, b), f.call(j + 1, a), n, [Vector2(a, prof[j][1] * 8) * m, Vector2(b, prof[j][1] * 8) * m, Vector2(b, prof[j + 1][1] * 8) * m, Vector2(a, prof[j + 1][1] * 8) * m])
func _book(o: Vector3, across: Vector3, up: Vector3, w: float, h: float, deep: float, id: int) -> void:      # o: front, bottom, left; its back is rounded
	var F := Vector3.RIGHT; var c := id % 8; var row := id / 8
	var X := func(u: float, v: float) -> Vector2: return Vector2((c + 0.02 + 0.96 * u) / 8.0, 1.0 - ((row + 1 - v) * 320.0) / 768.0)
	var arc := [[0.0, -0.012], [0.22, 0.004], [0.78, 0.004], [1.0, -0.012]]
	for i in 3: _q("spines", o + across * w * arc[i][0] + F * arc[i][1], o + across * w * arc[i + 1][0] + F * arc[i + 1][1], o + across * w * arc[i + 1][0] + F * arc[i + 1][1] + up * h, o + across * w * arc[i][0] + F * arc[i][1] + up * h, F, [X.call(arc[i][0], 0.0), X.call(arc[i + 1][0], 0.0), X.call(arc[i + 1][0], 1.0), X.call(arc[i][0], 1.0)], [0.86, 1.0, 0.86][i])
	var B := F * -deep; var f := F * -0.012; var t := up * h
	for s in 2:                                   # boards
		var e := across * w * s; var uv := [X.call(0.9, 0.42), X.call(0.86, 0.42), X.call(0.86, 0.56), X.call(0.9, 0.56)]; _q("spines", o + e + f, o + e + B, o + e + B + t, o + e + f + t, across * (1 if s else -1), uv)
		var g := across * w * (1.0 - 0.12 if s else 0.0); _q("spines", o + g + f + t, o + g + across * w * 0.12 + f + t, o + g + across * w * 0.12 + B + t, o + g + B + t, up, uv)
	var pg := t - up * 0.010; var y0 := 0.03; var y1 := 0.14; _q("spines", o + across * w * 0.12 + f + pg, o + across * w * 0.88 + f + pg, o + across * w * 0.88 + B + pg, o + across * w * 0.12 + B + pg, up, [Vector2(0.1, y0), Vector2(0.1 + w * 3, y0), Vector2(0.1 + w * 3, y1), Vector2(0.1, y1)])

func _shelf() -> void:
	var zone: Node3D = load("res://world/zones/bed.scn").instantiate(); rng_ = zone.get_meta("rng"); var from := {}; var sum := {}
	for q in zone.find_children("*", "MeshInstance3D", true, false):
		var m := q.mesh.surface_get_material(0) as ShaderMaterial; if m == null: continue
		if int(m.get_shader_parameter("mode") if m.get_shader_parameter("mode") != null else 0) != 1: continue
		from[q.name.rsplit("_", true, 1)[0]] = m; var a: Array = q.mesh.surface_get_arrays(0)
		for i in a[0].size():
			var p: Vector3 = a[0][i]
			if p.x > -4.4 and p.x < -4.1 and p.z > -1.6 and p.z < 1.0 and p.y < 2.6 and a[1][i].x > 0.5:
				var k := Vector3i((Vector3(p.x, -p.z, p.y) / 0.15).floor()); k.x = 0; var c: Color = a[3][i] 
				var v: Array = sum.get(k, [Vector3.ZERO, 0]); v[0] += Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)); v[1] += 1; sum[k] = v
	for k in sum: old[k] = sum[k][0] / sum[k][1]
	print("old light cells ", old.size(), " materials ", from.keys())
	r.seed = 11; sets = {}
	const X0 := -4.95; const F := -4.17; const Y0 := -1.0; const Y1 := 1.6
	_box("dark", Vector3(X0, Y0, 0.0), Vector3(-4.88, Y1, 2.5), 1.1)                                                         # back
	for y in [Y0, 0.262, Y1 - 0.075]: _box("dark", Vector3(X0, y, 0.0), Vector3(F, y + 0.075, 2.45), 1.1)                        # uprights
	_box("dark", Vector3(X0, Y0 - 0.02, 0.0), Vector3(F + 0.035, Y1 + 0.02, 0.13), 1.1); _box("gold", Vector3(F + 0.02, Y0, 0.112), Vector3(F + 0.043, Y1, 0.126), 1.0)
	_box("dark", Vector3(X0, Y0 - 0.02, 2.41), Vector3(F + 0.03, Y1 + 0.02, 2.49), 1.1); _box("dark", Vector3(X0, Y0 - 0.05, 2.49), Vector3(F + 0.07, Y1 + 0.05, 2.545), 1.1); _box("dark", Vector3(X0, Y0 - 0.03, 2.545), Vector3(F + 0.04, Y1 + 0.03, 2.60), 1.1)
	for i in 21: var y := Y0 + 0.06 + i * 0.1235; _box("dark", Vector3(F + 0.02, y, 2.452), Vector3(F + 0.055, y + 0.055, 2.492), 1.1)      # small blocks under the top moulding
	for y in [Y0 + 0.0375, 0.2995, Y1 - 0.0375]:                                                                                  # fluting and gold bosses on the uprights
		for e in [-0.018, 0.018]: _box("dark", Vector3(F, y + e - 0.007, 0.22), Vector3(F + 0.013, y + e + 0.007, 2.30), 1.1)
		for z in [0.18, 2.35]: for i in 8: var a := TAU * i / 8; var b := TAU * (i + 1) / 8; var o := Vector3(F + 0.026, y, z); _q("gold", o, Vector3(F + 0.006, y + cos(a) * 0.03, z + sin(a) * 0.03), Vector3(F + 0.006, y + cos(b) * 0.03, z + sin(b) * 0.03), o, Vector3(0.8, cos(a) * 0.6, sin(a) * 0.6).normalized(), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var mid := Vector3(F + 0.085, 0.3, 2.535)                                                                                    # a carved sun on the top rail
	for i in 32: var a := TAU * i / 32; var b := TAU * (i + 1) / 32; var ra := 0.115 if i % 2 else 0.062; var rb := 0.062 if i % 2 else 0.115; var n := Vector3(0.85, cos(a), sin(a)).normalized(); _q("gold", mid, mid + Vector3(-0.022, cos(a) * ra, sin(a) * ra), mid + Vector3(-0.022, cos(b) * rb, sin(b) * rb), mid, n, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	var zs := [0.13, 0.72, 1.29, 1.85]
	for i in range(1, 4): _box("dark", Vector3(X0, Y0 + 0.075, zs[i] - 0.045), Vector3(F - 0.02, Y1 - 0.075, zs[i]), 1.1); _box("gold", Vector3(F - 0.022, Y0 + 0.075, zs[i] - 0.030), Vector3(F - 0.014, Y1 - 0.075, zs[i] - 0.022), 1.0)
	var books := 0; var last := -1
	for row in 4: for bay in 2:
		var y: float = [Y0 + 0.085, 0.347][bay]; var end: float = [0.252, Y1 - 0.085][bay]; var z: float = zs[row]; var room: float = (zs[row + 1] - 0.045 if row < 3 else 2.41) - z; var slot := 0; var special := (row * 2 + bay * 3) % 5
		while y < end - 0.05:
			slot += 1
			if slot == 6 + special and end - y > 0.36:                          # a stack lying flat, with something on top
				var top := z; var w := r.randf_range(0.27, 0.33)
				for i in r.randi_range(3, 4):
					var id := r.randi() % 16; if id == last: id = (id + 5) % 16
					last = id; var th := r.randf_range(0.045, 0.065); var off := r.randf_range(-0.012, 0.012); _book(Vector3(F - 0.06 - r.randf() * 0.03, y + 0.012 + off, top + th), Vector3(0, 0, -1), Vector3(0, 1, 0), th, w * r.randf_range(0.88, 1.0), 0.36, id); top += th; books += 1
				var c := Vector3(F - 0.21, y + w / 2, top)
				if row % 2 == 0: _turned("trim", c, [[0.045, 0], [0.05, 0.01], [0.075, 0.06], [0.07, 0.10], [0.032, 0.145], [0.045, 0.165], [0.03, 0.165]], 12); _turned("gold", c + Vector3(0, 0, 0.092), [[0.0745, 0], [0.0745, 0.008]], 12)
				else: _turned("gold", c, [[0.05, 0], [0.05, 0.012], [0.014, 0.022], [0.014, 0.05]], 10); _turned("fabric2", c + Vector3(0, 0, 0.115), [[0.0, -0.066], [0.04, -0.054], [0.064, -0.02], [0.064, 0.02], [0.04, 0.054], [0.0, 0.066]], 12); _turned("gold", c + Vector3(0, 0, 0.115), [[0.068, -0.005], [0.068, 0.005]], 14)
				y += w + 0.03; continue
			if slot == 11 and special % 2 == 1 and end - y > 0.24:                  # rolled papers
				for i in 6: var c := Vector3(F - 0.07, y + 0.045 + (i % 3) * 0.066 + (0.033 if i > 2 else 0.0), z + 0.033 + (0.057 if i > 2 else 0.0)); _roll(c, 0.031, 0.40)
				y += 0.235; continue
			var w := r.randf_range(0.044, 0.088); var h := minf(room - 0.035, r.randf_range(0.34, 0.50)); var id := r.randi() % 16; if id == last: id = (id + 7) % 16
			last = id; if y + w > end: break
			var lean := 0.0; if end - y < 0.22 and end - y > 0.13: lean = 0.16
			var up := Vector3(0, sin(lean), cos(lean)); var ac := Vector3(0, cos(lean), -sin(lean)); _book(Vector3(F - 0.05 - r.randf() * 0.045, y, z + sin(lean) * w), ac, up, w, h, r.randf_range(0.28, 0.36), id); books += 1; y += w + r.randf_range(0.001, 0.005) + (0.09 if lean > 0 else 0.0)
	var py := -2.05; var pz := 1.72; var pw := 0.56; var ph := 0.40; var px := -4.925       # a small oil painting on the wall beside it
	_q("picture", Vector3(px, py - pw, pz - ph), Vector3(px, py + pw, pz - ph), Vector3(px, py + pw, pz + ph), Vector3(px, py - pw, pz + ph), Vector3.RIGHT, [Vector2(0, 0.1), Vector2(1, 0.1), Vector2(1, 0.9), Vector2(0, 0.9)], 1.45)
	for s in [[py - pw - 0.07, py - pw, pz - ph - 0.07, pz + ph + 0.07], [py + pw, py + pw + 0.07, pz - ph - 0.07, pz + ph + 0.07], [py - pw, py + pw, pz - ph - 0.07, pz - ph], [py - pw, py + pw, pz + ph, pz + ph + 0.07]]: _box("dark", Vector3(-4.99, s[0], s[2]), Vector3(-4.89, s[1], s[3]), 1.1)
	for s in [[py - pw - 0.012, py - pw + 0.008, pz - ph, pz + ph], [py + pw - 0.008, py + pw + 0.012, pz - ph, pz + ph], [py - pw, py + pw, pz - ph - 0.012, pz - ph + 0.008], [py - pw, py + pw, pz + ph - 0.008, pz + ph + 0.012]]: _box("gold", Vector3(-4.95, s[0], s[2]), Vector3(-4.882, s[1], s[3]), 1.0)
	var m := ArrayMesh.new()
	for g: String in sets:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = sets[g][0]; a[Mesh.ARRAY_NORMAL] = sets[g][1]; a[Mesh.ARRAY_TEX_UV] = sets[g][2]; a[Mesh.ARRAY_COLOR] = sets[g][3]; m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.surface_set_name(m.get_surface_count() - 1, g)
	ResourceSaver.save(m, OUT + "shelf.res", ResourceSaver.FLAG_COMPRESS); print("shelf: ", books, " books, ", sets.values().map(func(s: Array) -> int: return s[0].size() / 3))
func _roll(c: Vector3, R: float, L: float) -> void:
	for i in 10:
		var a := TAU * i / 10; var b := TAU * (i + 1) / 10; var p := Vector3(0, cos(a), sin(a)); var q := Vector3(0, cos(b), sin(b)); _q("linen", c + p * R, c + q * R, c + q * R - Vector3(L, 0, 0), c + p * R - Vector3(L, 0, 0), (p + q).normalized(), [Vector2(0, i * 0.02), Vector2(0, i * 0.02 + 0.02), Vector2(0.3, i * 0.02 + 0.02), Vector2(0.3, i * 0.02)])
		_q("linen", c + p * R, c + q * R, c + q * R * 0.45 - Vector3(0.01, 0, 0), c + p * R * 0.45 - Vector3(0.01, 0, 0), Vector3.RIGHT, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], 0.9 if i % 2 else 0.75)
