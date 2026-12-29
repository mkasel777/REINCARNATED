# Makes the bed: mattress, quilted cover with folds, turned-back sheet, throw with fringe, pillows, padded headboard. Light is taken from the old bed's baked light.
# Colour comes later, from each bedroom's door (paint.gd, BEDDING). Godot --headless --path . -s tools/bed_build.gd
extends SceneTree
const MID := Vector2(-0.30, -2.80)      # middle of the bed, x and z
const HALF := Vector2(1.65, 1.35)
var st := SurfaceTool.new()
var tri := []                           # old bed: corners, normal, light of each corner
var count := 0

func _initialize() -> void:
	_old_light()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	# mattress and its sheet
	_cloth(0, Rect2(-1.98, -1.68, 3.96, 3.36), 0.04, 0.600, 0.09, 0.30, HALF - Vector2(0.03, 0.03), 0.0)
	# cover: from below the pillows, over the foot
	_cloth(1, Rect2(-2.04, -0.62, 4.08, 2.36), 0.022, 0.690, 0.10, 0.345, HALF, 1.0)
	# sheet turned back over it
	_cloth(2, Rect2(-2.03, -0.66, 4.06, 0.40), 0.022, 0.722, 0.11, 0.36, HALF + Vector2(0.018, 0.018), 0.55)
	# throw across the foot end
	_cloth(3, Rect2(-2.10, 0.42, 4.20, 0.50), 0.022, 0.748, 0.11, 0.30, HALF + Vector2(0.026, 0.026), 0.8)
	# pillows: kind, middle, half size, thickness, lean, turn
	for p: Array in [[4, Vector3(-0.98, 0.84, -1.10), Vector2(0.52, 0.33), 0.15, 0.62, 0.03], [4, Vector3(0.98, 0.84, -1.10), Vector2(0.52, 0.33), 0.15, 0.62, -0.04],
			[5, Vector3(-0.90, 0.75, -0.86), Vector2(0.46, 0.28), 0.125, 0.34, -0.05], [5, Vector3(0.92, 0.75, -0.86), Vector2(0.46, 0.28), 0.125, 0.34, 0.06], [6, Vector3(0.02, 0.86, -0.90), Vector2(0.24, 0.24), 0.105, 0.95, 0.10]]:
		_pillow(p[0], p[1], p[2], p[3], p[4], p[5])
	_board()
	st.index()
	var mesh := st.commit()
	ResourceSaver.save(mesh, "res://world/paint/bed.res", ResourceSaver.FLAG_COMPRESS)
	print("BED corners ", mesh.surface_get_array_len(0), " triangles ", mesh.surface_get_array_index_len(0) / 3, " ", mesh.get_aabb())
	quit()

# ---------- the light that fell on the old one ----------
func _old_light() -> void:
	var node: Node = load("res://world/zones/bed.scn").instantiate()
	for name_: String in ["linen_5", "fabric_6"]:
		var q := node.get_node(name_) as MeshInstance3D
		var m := q.mesh.surface_get_material(0) as ShaderMaterial
		var img: Image = (m.get_shader_parameter("lm") as Texture2D).get_image()
		img.decompress()
		var a := q.mesh.surface_get_arrays(0)
		for i in range(0, a[Mesh.ARRAY_INDEX].size(), 3):
			var t := [[], Vector3.ZERO, []]
			for j in 3:
				var k: int = a[Mesh.ARRAY_INDEX][i + j]
				t[0].append(a[Mesh.ARRAY_VERTEX][k])
				t[1] += a[Mesh.ARRAY_NORMAL][k]
				t[2].append(a[Mesh.ARRAY_TEX_UV2][k])
			t[1] = t[1].normalized()
			t.append(img)
			t.append(name_ == "linen_5")
			if AABB(Vector3(-2.0, 0.28, -4.2), Vector3(3.4, 0.6, 2.95)).has_point(t[0][0]):
				tri.append(t)
		print("LIGHT ", name_, " rng ", m.get_shader_parameter("rng"), " ", img.get_size())
	_old_pillows(node)
	node.free()

# Pillows and headboard stand up off the bed: they get the light the old pillows had, evened out.
var old_v := PackedVector3Array()
var old_n := PackedVector3Array()
var old_c := PackedColorArray()
var usual := Vector3.ZERO
func _old_pillows(node: Node) -> void:
	for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if q.name.begins_with("linen_14"):
			var a := q.mesh.surface_get_arrays(0)
			for i in a[Mesh.ARRAY_VERTEX].size():
				var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
				if AABB(Vector3(-2.0, 0.6, -4.3), Vector3(3.4, 0.7, 1.4)).has_point(p):
					old_v.append(p)
					old_n.append(a[Mesh.ARRAY_NORMAL][i])
					old_c.append(a[Mesh.ARRAY_COLOR][i])
	for c in old_c: usual += Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)) / old_c.size()
	print("PILLOWS ", old_v.size(), " usual ", usual)
func _round(p: Vector3, n: Vector3, kind: float) -> Color:
	var sum := usual * (0.02 if kind < 6.5 else 3.0)
	var all := 0.02 if kind < 6.5 else 3.0
	if kind < 6.5:
		for i in old_v.size():
			var w := exp(-old_v[i].distance_squared_to(p) / 0.03) * pow(maxf(old_n[i].dot(n) * 0.5 + 0.5, 0.0), 3.0)
			if w < 1e-4: continue
			sum += Vector3(pow(old_c[i].r, 2.2), pow(old_c[i].g, 2.2), pow(old_c[i].b, 2.2)) * w
			all += w
	sum = (sum / all).lerp(usual, 0.35) * (1.0 if kind < 6.5 else 0.8)
	return Color(pow(minf(sum.x, 1.0), 1 / 2.2), pow(minf(sum.y, 1.0), 1 / 2.2), pow(minf(sum.z, 1.0), 1 / 2.2))

func _light(p: Vector3, n: Vector3) -> Color:
	var best := INF
	var out := Color.BLACK
	if n.y > 0.2: n = (n + Vector3.UP * 1.5).normalized()      # quilting is shaded later, here only top or side counts
	for t: Array in tri:
		var g: float = t[1].dot(n)
		if g < 0.1 or t[4] and (n.y > 0.5 or p.y > 0.47) and p.z > -3.05: continue      # the old mattress lay in the dark under its cover
		var a: Vector3 = t[0][0]
		var u: Vector3 = t[0][1] - a
		var v: Vector3 = t[0][2] - a
		var w := p - a
		var uu := u.dot(u)
		var vv := v.dot(v)
		var uv := u.dot(v)
		var d := uu * vv - uv * uv
		if d < 1e-12: continue
		var s := (vv * w.dot(u) - uv * w.dot(v)) / d
		var r := (uu * w.dot(v) - uv * w.dot(u)) / d
		s = clampf(s, 0.0, 1.0)
		r = clampf(r, 0.0, 1.0)
		if s + r > 1.0:
			var e := s + r
			s /= e
			r /= e
		var far := p.distance_to(a + u * s + v * r) + (1.0 - g) * 0.25
		if far < best:
			best = far
			var at: Vector2 = t[2][0] + (t[2][1] - t[2][0]) * s + (t[2][2] - t[2][0]) * r
			var img: Image = t[3]
			var x := at.x * img.get_width() - 0.5
			var y := (1.0 - at.y) * img.get_height() - 0.5
			var c := Color(0, 0, 0)
			for k in 4:
				var fx := floorf(x) + (k & 1)
				var fy := floorf(y) + (k >> 1)
				c += img.get_pixel(clampi(int(fx), 0, img.get_width() - 1), clampi(int(fy), 0, img.get_height() - 1)) * (1.0 - absf(x - fx)) * (1.0 - absf(y - fy))
			out = c
	return Color(out.r, out.g, out.b)

# ---------- cloth ----------
func _corner(p: Vector3, n: Vector3, uv: Vector2, more: Color, plain := []) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.set_custom(0, more)      # kind, distance to the edge, how open to the light, along the edge
	st.set_color(_light(plain[0], Vector3.UP).lerp(_light(plain[1], plain[2]), plain[3]) if plain.size() else _light(p, n) if more.r < 3.5 else _round(p, n, more.r))
	st.add_vertex(p)

func _sheet(at: Callable, more: Callable, nu: int, nv: int, uv: Callable, turn := false, plain := Callable()) -> void:
	var base := count
	for j in nv + 1:
		for i in nu + 1:
			var u := float(i) / nu
			var v := float(j) / nv
			var e := 0.35
			var a: Vector3 = at.call(minf(u + e / nu, 1.0), v) - at.call(maxf(u - e / nu, 0.0), v)
			var b: Vector3 = at.call(u, minf(v + e / nv, 1.0)) - at.call(u, maxf(v - e / nv, 0.0))
			var n := b.cross(a).normalized()
			if turn: n = -n
			if n == Vector3.ZERO: n = Vector3.UP
			if plain.is_valid():
				var pl: Array = plain.call(u, v)
				_corner(at.call(u, v), n, uv.call(u, v), more.call(u, v), pl)
			else:
				_corner(at.call(u, v), n, uv.call(u, v), more.call(u, v))
	for j in nv:
		for i in nu:
			var k := base + j * (nu + 1) + i
			for q: int in [k, k + 1, k + nu + 1, k + 1, k + nu + 2, k + nu + 1]:
				st.add_index(q)
	count += (nu + 1) * (nv + 1)

# A cloth lying on the bed and hanging over its edges. area: the flat cloth, metres from the middle. how: 0 tight, 1 full folds and quilting
func _drape(q: Vector2, top: float, bend: float, low: float, half: Vector2, how: float, kind: int) -> Vector3:
	var core := half - Vector2.ONE * bend
	var e := q.clamp(-core, core)
	if q.y < 0.0: e.y = q.y                                   # nothing hangs at the head end
	var o := q - e
	var h := o.length()
	var out := o / h if h > 1e-5 else Vector2.ZERO
	var round_ := bend * PI / 2
	var t := minf(h / round_, 1.0) * PI / 2
	var down := maxf(h - round_, 0.0)
	var along := q.y if absf(o.x) > absf(o.y) else q.x
	var fold := sin(along * 17.0 + 1.3 * sin(along * 5.1 + kind) + kind * 1.9) * (0.6 + 0.4 * sin(along * 7.3 + 0.5 + kind))
	var grow := smoothstep(0.0, 0.30, down) * how
	var far := sin(t) * bend + 0.05 * down * how + 0.030 * grow * (fold + 0.55)
	var y := top - (1.0 - cos(t)) * bend - down
	var flat := 1.0 - smoothstep(0.0, 0.25, h)
	if kind == 1:                                              # quilted in diamonds, each puffed up
		var a := (q.x + q.y) / 0.30 * PI
		var b := (q.x - q.y) / 0.30 * PI
		var puff := _puff(sin(a) * sin(b))
		y += 0.030 * puff * (0.45 + 0.55 * flat)
		far += 0.020 * puff * (1.0 - flat)
	var rumple := sin(q.x * 6.1 + 2.0 * sin(q.y * 3.7 + kind)) * sin(q.y * 7.9 + 1.4 * sin(q.x * 4.3)) + 0.5 * sin(q.x * 13.0 + q.y * 9.0 + 2.0 * sin(q.y * 5.0))
	y += rumple * (0.004 if kind in [0, 1] else 0.0055) * flat
	var p := e + out * far
	return Vector3(MID.x + p.x, maxf(y, low - 0.05), MID.y + p.y)

func _cloth(kind: int, area: Rect2, step: float, top: float, bend: float, low: float, half: Vector2, how: float) -> void:
	var at := func(u: float, v: float) -> Vector3:
		var q := area.position + area.size * Vector2(u, v)
		if kind == 3: q.y += 0.035 * sin(q.x * 1.7 + 0.6) + 0.05 * q.x      # laid on by hand, not quite straight
		var p := _drape(q, top, bend, low, half, how, kind)
		if kind == 2:                                          # the turned edge is a soft roll
			var r := minf(v, 1.0 - v) * area.size.y
			p.y -= 0.018 * pow(1.0 - clampf(r / 0.05, 0.0, 1.0), 2.0) - 0.006
		return p
	var more := func(u: float, v: float) -> Color:
		var q := area.position + area.size * Vector2(u, v)
		var hem := minf(minf(u, 1.0 - u) * area.size.x, minf(v, 1.0 - v) * area.size.y)
		var h := (q - q.clamp(-half, half)).length()
		var ao := lerpf(1.0, 0.62, smoothstep(0.02, 0.42, h))
		if kind == 1:
			ao *= lerpf(0.66, 1.0, smoothstep(0.0, 0.45, _puff(sin((q.x + q.y) / 0.30 * PI) * sin((q.x - q.y) / 0.30 * PI))))
			ao *= lerpf(0.6, 1.0, smoothstep(0.0, 0.10, absf(q.y - 0.42 - 0.05 * q.x) if q.y < 0.42 + 0.05 * q.x else 0.1))
		if kind == 0: ao *= lerpf(0.55, 1.0, smoothstep(-0.55, -1.2, q.y))
		return Color(kind, hem, ao, q.x if minf(v, 1.0 - v) * area.size.y < minf(u, 1.0 - u) * area.size.x else q.y)
	_sheet(at, more, int(area.size.x / step), int(area.size.y / step), func(u: float, v: float) -> Vector2: return area.position + area.size * Vector2(u, v), false, func(u: float, v: float) -> Array:
		var q := area.position + area.size * Vector2(u, v)
		var o := q - q.clamp(-half, half)
		if q.y < 0.0: o.y = 0.0
		var p := _drape(q, top, 0.04, low, half, 0.0, 0)
		var far := smoothstep(0.02, 0.20, o.length())
		return [Vector3(p.x, top, p.z), Vector3(p.x, minf(p.y, 0.43), p.z), Vector3(o.x, 0, o.y).normalized() if far > 0.0 else Vector3.UP, far])

func _puff(s: float) -> float: return (pow(s * s + 0.03, 0.25) - 0.416) / 0.591

func _pillow(kind: int, mid: Vector3, half: Vector2, thick: float, lean: float, turn: float) -> void:
	var b := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, lean)
	var o := Vector3(MID.x, 0, MID.y) + mid
	for side: float in [1.0, -1.0]:
		var at := func(u: float, v: float) -> Vector3:
			var x := u * 2.0 - 1.0
			var y := v * 2.0 - 1.0
			x = signf(x) * (1.0 - pow(1.0 - absf(x), 1.35))       # closer together at the seam
			y = signf(y) * (1.0 - pow(1.0 - absf(y), 1.35))
			var full := pow(maxf((1.0 - x * x) * (1.0 - y * y), 0.0), 0.40)
			var pull := 1.0 - 0.055 * (1.0 - absf(x * y)) * 1.0
			var a := atan2(y, x)
			var crease := sin(a * 14.0 + 2.0 * sin(a * 3.0 + kind)) * smoothstep(0.55, 0.95, maxf(absf(x), absf(y))) * 0.05 + 0.035 * sin(x * 5.0 + kind) * sin(y * 4.0 + 1.0 + turn * 30.0)
			var dent := 0.18 * exp(-(x * x * 3.0 + (y - 0.1) * (y - 0.1) * 5.0)) if kind < 6 else 0.0
			return o + b * Vector3(x * half.x * lerpf(pull, 1.0, y * y), side * thick * full * (1.0 + crease - dent), y * half.y * lerpf(pull, 1.0, x * x))
		var more := func(u: float, v: float) -> Color:
			var x := absf(u * 2.0 - 1.0)
			var y := absf(v * 2.0 - 1.0)
			var hem := minf((pow(1.0 - x, 1.35)) * half.x, pow(1.0 - y, 1.35) * half.y)
			return Color(kind, hem, (1.0 if side > 0 else 0.5) * lerpf(0.7, 1.0, smoothstep(0.0, 0.06, hem)), u * 2.0 * half.x if y > x else v * 2.0 * half.y)
		_sheet(at, more, 40, 30, func(u: float, v: float) -> Vector2: return Vector2((u - 0.5) * 2.0 * half.x, (v - 0.5) * 2.0 * half.y), side < 0.0)

# ---------- headboard: buttoned velvet in a wooden frame ----------
func _rim(x: float) -> float: return 1.30 + 0.20 * pow(maxf(cos(x / 1.66 * PI / 2), 0.0), 0.8)
func _board() -> void:
	var z := MID.y - 1.395
	var at := func(u: float, v: float) -> Vector3:
		var x := (u * 2.0 - 1.0) * 1.60
		var top := _rim(x) - 0.05
		var y := lerpf(0.30, top, v)
		var a := (x / 0.30 + y / 0.24) * PI
		var b_ := (x / 0.30 - y / 0.24) * PI
		var puff := _puff(sin(a) * sin(b_))
		var edge := minf(minf(1.60 - absf(x), top - y) / 0.05, 1.0)
		return Vector3(MID.x + x, y, z + 0.042 * puff * smoothstep(0.0, 1.0, edge) + 0.015 * edge)
	var more := func(u: float, v: float) -> Color:
		var p: Vector3 = at.call(u, v)
		return Color(7, 1.0, clampf((p.z - z) / 0.045, 0.35, 1.0) * lerpf(0.55, 1.0, smoothstep(0.65, 1.05, p.y)), 0)
	_sheet(at, more, 160, 56, func(u: float, v: float) -> Vector2: var p: Vector3 = at.call(u, v); return Vector2(p.x, p.y), true)
	var line := PackedVector3Array()
	line.append(Vector3(-1.64, 0.28, 0)); line.append(Vector3(-1.64, 0.8, 0))
	for i in 41:
		var x := lerpf(-1.64, 1.64, i / 40.0)
		line.append(Vector3(x, _rim(x), 0))
	line.append(Vector3(1.64, 0.8, 0)); line.append(Vector3(1.64, 0.28, 0))
	var tube := func(u: float, v: float) -> Vector3:
		var f := v * (line.size() - 1)
		var i := mini(int(f), line.size() - 2)
		var c := line[i].lerp(line[i + 1], f - i)
		var d := (line[mini(i + 2, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var s := Vector3(-d.y, d.x, 0)
		var g := u * TAU
		var r := 0.040 * (1.0 + 0.16 * cos(g * 4.0))      # moulded, not a plain rod
		return Vector3(MID.x, 0, z - 0.01) + c + s * cos(g) * r + Vector3(0, 0, sin(g) * r * 1.25)
	_sheet(tube, func(u: float, v: float) -> Color: return Color(8, 1.0, 0.75 + 0.25 * sin(u * TAU), v * 6.0), 28, 110, func(u: float, v: float) -> Vector2: return Vector2(u * 0.25, v * 6.0))
	for x: float in [-1.64, 1.64]:                     # knobs
		var c := Vector3(MID.x + x, _rim(1.64) + 0.055, z - 0.01)
		_sheet(func(u: float, v: float) -> Vector3: return c + Vector3(sin(v * PI) * cos(u * TAU), -cos(v * PI), sin(v * PI) * sin(u * TAU)) * 0.062, func(_u: float, _v: float) -> Color: return Color(9, 1, 1, 0), 20, 12, func(u: float, v: float) -> Vector2: return Vector2(u, v) * 0.3)
