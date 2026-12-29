# Grows the flowers, petal by petal, and photographs them for the far-away cards. Run after paint_build's "plants" (which rewrites the sizes in dims_*).
# Godot --path . -s tools/flower_build.gd [-- models]      -> world/paint/flower_<name><v>.res, sheet_flowers.res, dims_*.res
# uv: across, along one petal. uv2: colour row in the ramp, shift along it. colour: r tone, g its own number, b kind (0 stem, .25 leaf, .5 petal, .75 spotted, 1 heart), a throat (.3 dark, .6 pale, 1 yellow; 0 none; .1 a toothed tip), on a leaf .5 = saw-edged
extends SceneTree
const OUT := "res://world/paint/"
const KINDS := {"lav": 0, "iris": 1, "rose": 4, "wist": 7, "fox": 10, "delph": 11, "poppy": 12, "daisy": 13, "hyd": 14}
const LEAF := 0.021; const STEM := 0.146
var r := RandomNumberGenerator.new()
var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array(); var C := PackedColorArray()

func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var made := {}
	for n: String in KINDS:
		made[n] = []; var most := 0
		for v in 3:
			P.clear(); N.clear(); U.clear(); U2.clear(); C.clear(); r.seed = hash(n) + v * 7; call("_" + n)
			var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_COLOR] = C
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); most = maxi(most, P.size() / 3)
			var st := SurfaceTool.new(); st.create_from(m, 0); st.index(); m = st.commit(); ResourceSaver.save(m, OUT + "flower_%s%d.res" % [n, v], ResourceSaver.FLAG_COMPRESS); made[n].append(m)
		print("FLOWER ", n, " tris ", most, " ", made[n][0].get_aabb())
	if not "models" in OS.get_cmdline_user_args(): await _photograph(made)
	quit()

func _any() -> Vector3: return Vector3(r.randfn(), r.randfn(), r.randfn())
func _round(a: float) -> Vector3: return Vector3(cos(a), 0, sin(a))
func _wide(shape: int, t: float) -> float:
	match shape:
		0: return pow(sin(PI * pow(t, 0.72)), 0.9) if t < 1.0 else 0.0                                       # pointed
		1: return minf(1.0, 0.24 + 1.45 * t) * pow(maxf(0.0, 1.0 - pow(maxf(t - 0.42, 0.0) / 0.58, 2.6)), 0.5)      # rounded
		2: return minf(1.0, 0.45 + 3.0 * t) * sqrt(maxf(0.0, 1.0 - pow(t, 7.0)))                              # a strap
		3: return pow(t, 0.62) * sqrt(maxf(0.0, 1.0 - pow(maxf(t - 0.60, 0.0) / 0.40, 3.0)))                       # a fan with a round end
	return (1.0 - pow(t, 2.6)) * minf(1.0, 0.7 + 3.0 * t)                                                       # a blade
# One petal or leaf, curved along and across; the normals are smooth, and the shader cuts the light into painted tones. Big ones get a rounder section.
func _petal(o: Vector3, d: Vector3, up: Vector3, len_: float, wide: float, shape: int, cup: float, curl: float, n: int, row: float, off: float, tone: float, kind := 0.5, mark := 0.0, frill := 0.0) -> void:
	d = d.normalized(); up = up - d * up.dot(d); up = up.normalized() if up.length() > 0.01 else d.cross(Vector3(0.3, 0.9, 0.2)).normalized(); var s := d.cross(up); var id := r.randf(); var ph := r.randf() * TAU; var c := Color(clampf(tone, 0, 1), id, kind, mark); var lean := r.randfn(0.0, 0.05) * len_
	var large := wide > 0.034; if large: n += 3 if wide > 0.06 else 2
	var cuts: Array = [-1.0, -0.55, 0.0, 0.55, 1.0] if large else [-1.0, 0.0, 1.0]; var rows := []
	for i in n + 1:
		var t := sin(PI / 2 * i / n) if shape == 1 or shape == 3 else pow(float(i) / n, 0.85); var hw := wide * _wide(shape, t); var mid := o + d * len_ * t + up * curl * len_ * t * t + s * lean * t * t; var line := []
		for h: float in cuts:
			var a := absf(h); var wave := frill * sin(t * 13.0 + ph + signf(h) * 1.3) * t * a * a; var bow := a if not large else a * a * 0.75 + a * 0.25
			var nn := (up - s * signf(h) * cup * 1.5 * a - d * (curl * 1.5 * t + frill * 2.6 * cos(t * 13.0 + ph + signf(h) * 1.3) * t * a)).normalized()
			line.append([mid + s * h * hw + up * (cup * hw * bow + wide * wave), nn, Vector2(0.5 + 0.5 * h, t)])
		rows.append(line)
	for i in n: for k in cuts.size() - 1:
		var q := [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
		for f: Array in [[0, 1, 2], [0, 2, 3]]:
			if (q[f[1]][0] - q[f[0]][0]).cross(q[f[2]][0] - q[f[0]][0]).length() < 1e-8: continue
			for j: int in f: P.append(q[j][0]); N.append(q[j][1]); U.append(q[j][2]); U2.append(Vector2(row, off)); C.append(c)
func _stem(line: Array, w0: float, w1: float, row := STEM, tone := 0.5) -> void:      # three-sided
	var id := r.randf(); var c := Color(tone, id, 0.0, 0.0); var rings := []
	for i in line.size():
		var d: Vector3 = ((line[mini(i + 1, line.size() - 1)] as Vector3) - (line[maxi(i - 1, 0)] as Vector3)).normalized(); var x := d.cross(Vector3(0.31, 0.12, 0.94)).normalized(); var y := d.cross(x); var ring := []
		for k in 3: ring.append((line[i] as Vector3) + (x * cos(TAU * k / 3.0) + y * sin(TAU * k / 3.0)) * lerpf(w0, w1, float(i) / (line.size() - 1)))
		rings.append(ring)
	for i in line.size() - 1: for k in 3:
		var z := (k + 1) % 3; var n: Vector3 = (rings[i][k] + rings[i][z] - (line[i] as Vector3) * 2.0).normalized()
		for p: Array in [[i, k, 0.0], [i, z, 1.0], [i + 1, z, 1.0], [i, k, 0.0], [i + 1, z, 1.0], [i + 1, k, 0.0]]: P.append(rings[p[0]][p[1]]); N.append(n); U.append(Vector2(p[2], float(p[0]) / line.size())); U2.append(Vector2(row, 0.4)); C.append(c)
func _arch(a: Vector3, z: Vector3, bow: Vector3, n: int) -> Array:
	var o := []
	for i in n + 1: o.append(a.lerp(z, float(i) / n) + bow * sin(PI * i / n))
	return o
func _along(line: Array, t: float) -> Array: var q := clampf(t, 0.0, 0.999) * (line.size() - 1); var i := int(q); return [(line[i] as Vector3).lerp(line[i + 1], q - i), ((line[i + 1] as Vector3) - (line[i] as Vector3)).normalized()]
func _ball(o: Vector3, up: Vector3, R: float, high: float, row: float, tone: float) -> void:      # the heart of a flower: a low dome in two rings
	var x := up.cross(Vector3(0.3, 0.1, 0.9)).normalized(); var y := up.cross(x); var id := r.randf()
	for i in 8:
		var a := TAU * i / 8.0; var b := TAU * (i + 1) / 8.0; var da := x * cos(a) + y * sin(a); var db := x * cos(b) + y * sin(b); var p := [o + da * R, o + db * R, o + db * R * 0.6 + up * high * 0.8, o + da * R * 0.6 + up * high * 0.8, o + up * high]
		for k: Array in [[0, 1, 2], [0, 2, 3], [3, 2, 4]]:
			var n: Vector3 = ((da + db).normalized() * (1.0 if k[2] != 4 else 0.35) + up * (0.6 if k[2] != 4 else 1.0)).normalized()
			for j: int in k: P.append(p[j]); N.append(n); U.append(Vector2(0.5, 0.5) + ([Vector2.from_angle(a) * 0.5, Vector2.from_angle(b) * 0.5, Vector2.from_angle(b) * 0.3, Vector2.from_angle(a) * 0.3, Vector2.ZERO][j] as Vector2)); U2.append(Vector2(row, 0.5)); C.append(Color(tone, id, 1.0, 0.0))

func _lav() -> void:
	var many := 15
	for i in many:
		var a := i * 2.4 + r.randf_range(-0.3, 0.3); var out := _round(a); var far := sqrt((i + 0.4) / many); var tall := lerpf(0.98, 0.66, far * far) * r.randf_range(0.92, 1.03)
		var line := _arch(out * 0.05 * far, out * 0.34 * far + Vector3.UP * tall, -out * 0.03, 4); _stem(line, 0.0045, 0.003, 0.188, 0.5)
		var from := r.randf_range(0.50, 0.60); var hue := r.randf(); var rings := 9; var big := r.randf_range(0.9, 1.15)
		for k in rings:
			var t := lerpf(from, 0.985, k / (rings - 1.0)); if k == 0: t -= 0.05      # the lowest whorl stands a little apart
			var at := _along(line, t); var fat := (1.0 - 0.50 * pow(k / (rings - 1.0), 1.6)) * big; var up: Vector3 = at[1]
			for j in 5:
				var o := _round(TAU * (j + 0.5 * (k % 2)) / 5.0 + a); _petal(at[0] + o * 0.0075 * fat, o * 0.44 + up * 0.92, o - up * 0.3, 0.050 * fat, 0.0135 * fat, 1, 0.55, 0.10, 2, 0.229, hue * 0.8 + 0.2 * r.randf(), 0.42 + 0.20 * k / rings + r.randfn(0, 0.05))
			if k % 2 == 1 and k < rings - 1: var o := _round(k * 2.4 + a); for h in [-1, 0, 1]: _petal(at[0] + o * 0.030 * fat, o * 0.8 + up * 0.3 + o.cross(up) * 0.55 * h, up, 0.024 if h else 0.030, 0.0085, 1, 0.1, -0.35, 2, 0.229, 1.0, 0.80 if h else 0.62, 0.5, 0.3)
	for i in 14: var o := _round(r.randf() * TAU); _petal(o * r.randf_range(0.01, 0.07), o * r.randf_range(0.3, 1.0) + Vector3.UP, Vector3.UP - o * 0.3, r.randf_range(0.18, 0.36), 0.0085, 4, 0.5, -0.12, 2, 0.188, r.randf(), r.randf_range(0.2, 0.6), 0.25)

func _iris() -> void:
	for i in 10:
		var a := i * 2.4 + r.randf_range(-0.3, 0.3); var o := _round(a); _petal(o * r.randf_range(0.03, 0.12), o * r.randf_range(0.10, 0.42) + Vector3.UP, o, r.randf_range(0.42, 0.78), 0.026, 4, 0.30, r.randf_range(0.02, 0.22), 5, LEAF, r.randf(), r.randf_range(0.25, 0.75), 0.25)
	for i in 3:
		var o := _round(i * 2.1 + r.randf()); var tall: float = [0.84, 0.70, 0.56][i]; var top: Vector3 = o * [0.03, 0.17, 0.20][i] + Vector3.UP * tall; var line := _arch(o * 0.04, top, o * 0.02, 4); _stem(line, 0.0115, 0.008)
		var a := r.randf() * TAU; var hue := r.randf_range(0.0, 0.4); var g := r.randf_range(0.92, 1.08)
		for k in 2: _petal(top - Vector3.UP * 0.085, Vector3.UP + _round(a + k * PI) * 0.35, _round(a + k * PI), 0.10, 0.021, 0, 0.6, -0.1, 3, LEAF, 0.6, 0.5, 0.25)
		for k in 3:
			var b := a + TAU * k / 3.0; var f := _round(b); var u := _round(b + PI / 3.0)
			_petal(top, f * 1.0 + Vector3.UP * 0.62, Vector3.UP - f * 0.3, 0.215 * g, 0.094 * g, 1, -0.18, -1.00, 7, 0.271, hue, 0.48 + r.randfn(0, 0.05), 0.5, 1.0, 0.26)       # falls
			_petal(top + Vector3.UP * 0.008 + f * 0.018, f * 1.0 + Vector3.UP * 0.80, Vector3.UP - f * 0.3, 0.085 * g, 0.0085, 2, 0.5, -0.65, 3, 0.354, 0.3, 0.8, 1.0)                                      # beard
			for q in 9: var e := f + Vector3.UP * (0.80 - 0.10 * q); _petal(top + Vector3.UP * (0.012 + 0.0055 * q) * g + f * (0.022 + 0.0075 * q) * g, Vector3.UP + f * 0.4 + f.cross(Vector3.UP) * (0.9 if q % 2 else -0.9), e, 0.017, 0.0022, 4, 0, -0.2, 1, 0.354, 0.3, 0.45 + 0.05 * q, 1.0)
			_petal(top, u * 0.66 + Vector3.UP, -u, 0.200 * g, 0.086 * g, 1, 0.42, 0.52, 6, 0.313, hue * 0.5, 0.70 + r.randfn(0, 0.05), 0.5, 0.3, 0.26)                                                      # standards
			_petal(top + Vector3.UP * 0.02, f + Vector3.UP * 1.0, Vector3.UP, 0.088 * g, 0.021 * g, 1, -0.4, -0.4, 3, 0.313, 0.2, 0.86)
	var bud := _round(r.randf() * TAU) * 0.13 + Vector3.UP * 0.52; _stem(_arch(Vector3.ZERO, bud, Vector3.ZERO, 2), 0.009, 0.006)
	for k in 3: var o := _round(TAU * k / 3.0); _petal(bud + o * 0.004, Vector3.UP + o * 0.12, o, 0.13, 0.026, 0, -0.7, -0.05, 3, 0.271 if k else LEAF, 0.2, 0.35 + 0.15 * k, 0.5 if k else 0.25)

func _leaflet(o: Vector3, d: Vector3, up: Vector3, g: float, tone: float) -> void: _petal(o, d, up, g, g * 0.36, 0, 0.28, -0.22, 3, LEAF, r.randf(), tone, 0.25, 0.5)
func _rose() -> void:
	var canes := []
	for i in 7:
		var o := _round(i * 2.4 + r.randf()); var out := sqrt((i + 0.5) / 7.0); var line := _arch(Vector3(0, -0.5, 0) + o * 0.05, o * 0.40 * out + Vector3.UP * lerpf(0.36, 0.08, out * out), o * 0.08, 4); _stem(line, 0.012, 0.006, 0.979, 0.4); canes.append(line)
	var kept := 0
	for i in 150:
		var at := _along(canes[i % 7], 0.25 + 0.72 * r.randf()); var o: Vector3 = (at[0] * Vector3(1, 0.3, 1) + _any() * 0.22).normalized(); o.y = o.y * 0.6 + 0.12; var up: Vector3 = (Vector3.UP + o * 0.4).normalized(); var side: Vector3 = o.cross(up).normalized(); var g := r.randf_range(0.10, 0.145); var tone: float = 0.26 + 0.42 * smoothstep(-0.35, 0.35, (at[0] as Vector3).y) + r.randfn(0, 0.07); var p: Vector3 = at[0]
		var hits := false      # no leaf through a bloom
		for cane: Array in canes:
			var bloom: Vector3 = (cane.back() as Vector3) + ((cane.back() as Vector3) * Vector3(1, 0, 1) * 1.6 + Vector3.UP * 0.75).normalized() * 0.075
			for q: Vector2 in [Vector2(0.6, 0), Vector2(1.2, 0), Vector2(1.8, 0), Vector2(2.5, 0), Vector2(1.5, 0.5), Vector2(1.5, -0.5), Vector2(1.6, 0.9), Vector2(1.6, -0.9), Vector2(0.8, 0.6), Vector2(0.8, -0.6)]:
				if bloom.distance_to(p + (o * q.x + side * q.y) * g) < 0.085: hits = true
		for k in 3: var q := p + o * g * (0.6 + 0.9 * k); if q.y > 0.24 - 1.5 * (q.x * q.x + q.z * q.z): hits = true      # leaves stay under the dome of flowers, so a neighbour's never cover them
		if hits or kept >= 34: continue
		kept += 1
		_leaflet(p + o * g * 1.45, o, up, g * 1.1, tone)
		for h: float in [-1.0, 1.0]: _leaflet(p + o * g * 1.25, side * h + o * 0.45, up, g * 0.92, tone); _leaflet(p + o * g * 0.55, side * h + o * 0.35, up, g * 0.72, tone - 0.08)
		_stem([p, p + o * g * 1.5], 0.0035, 0.002, LEAF, 0.4)
	for i in 7:
		var end: Vector3 = canes[i].back(); var up := (end * Vector3(1, 0, 1) * 1.6 + Vector3.UP * 0.75 + _any() * 0.12).normalized(); var x := up.cross(Vector3(0.2, 0.1, 0.9)).normalized(); var y := up.cross(x); var g := r.randf_range(0.80, 1.12) if i != 5 else 0.55; var row := 0.396 if i % 3 else 0.438; var hue := r.randf(); var a0 := r.randf() * TAU; var o := end + up * 0.02
		for k in 5: var d := x * cos(k * TAU / 5) + y * sin(k * TAU / 5); _petal(o - up * 0.01, d + up * 0.1, up, 0.06 * g, 0.013 * g, 0, 0.2, -0.4, 2, LEAF, 0.5, 0.35, 0.25)
		for ring: Array in [[6, 1.00, 0.36, 0.110, 0.072, 0.30, 0.46], [6, 0.84, 0.68, 0.104, 0.066, 0.45, 0.60], [6, 0.60, 0.90, 0.096, 0.054, 0.65, 0.70], [5, 0.38, 1.0, 0.088, 0.047, 0.62, 0.62], [4, 0.24, 1.0, 0.084, 0.043, 0.66, 0.50], [3, 0.12, 1.0, 0.078, 0.035, 0.70, 0.40], [3, 0.02, 1.0, 0.072, 0.022, 0.55, 0.28]]:      # how many, out, up, length, width, cup, tone
			a0 += 0.55
			for k in ring[0]: var a: float = a0 + TAU * k / ring[0] + r.randfn(0, 0.08); var d := x * cos(a) + y * sin(a); _petal(o + d * 0.012 * ring[1], d * ring[1] + up * ring[2], up - d * ring[2], ring[3] * g * r.randf_range(0.92, 1.08), ring[4] * g, 1, ring[5], 0.10 - 0.36 * ring[1], 4 if ring[1] > 0.7 else 5, row, hue, ring[6] + r.randfn(0, 0.05), 0.5, 0.3, 0.09)

func _wist() -> void:
	for i in 3:
		var o := Vector3([0.0, 0.24, -0.15][i] + r.randf_range(-0.03, 0.03), 0, [0.0, 0.05, -0.08][i]); var deep: float = [0.93, 0.70, 0.54][i] * r.randf_range(0.93, 1.02); var line := _arch(o, o - Vector3.UP * deep, Vector3(r.randf_range(-0.04, 0.04), 0, r.randf_range(-0.03, 0.03)), 6); _stem(line, 0.006, 0.002); var hue := r.randf(); var many := int(150 * deep)
		for k in many:
			var t := lerpf(0.10, 0.99, float(k) / many); var at := _along(line, t); var d := _round(k * 2.4); var fat := lerpf(1.0, 0.34, pow(t, 1.5)); var p: Vector3 = at[0] + d * lerpf(0.034, 0.072, float(k % 3) / 2.0) * fat; var tone := 0.72 - 0.34 * t + r.randfn(0, 0.06); var off := clampf(hue * 0.6 + 0.4 * t, 0, 1)
			if t < 0.80:
				_petal(p, Vector3.UP * 0.85 + d * 0.55, d, 0.058 * fat, 0.036 * fat, 1, 0.15, -0.30, 3, 0.479, off, tone + 0.10, 0.5, 0.6)      # banner
				for h: float in [-1.0, 1.0]: _petal(p, d - Vector3.UP * 0.35 + d.cross(Vector3.UP) * 0.35 * h, Vector3.UP, 0.046 * fat, 0.017 * fat, 0, 0.2, -0.25, 2, 0.479, off * 0.5, tone - 0.16)
			else: _petal(p - d * 0.02 * fat, d * 0.7 - Vector3.UP, d, 0.046, 0.011, 0, 0.5, 0.1, 2, 0.479, off * 0.3, tone - 0.05)
	for i in 5:
		var o := _round(i * 1.3 + r.randf()); var d := (o - Vector3.UP * 0.35).normalized(); var side := d.cross(Vector3.UP).normalized(); var from := Vector3(r.randf_range(-0.12, 0.2), -0.01, 0)
		for k in 9: var t := (k / 2 + 1) / 5.0; var h := 1.0 if k % 2 else -1.0; _petal(from + d * 0.24 * t, side * h + d * 0.5 if k < 8 else d, Vector3.UP, 0.085, 0.022, 0, 0.25, -0.35, 2, LEAF, r.randf(), 0.45 + r.randfn(0, 0.08), 0.25)

func _bell(o: Vector3, d: Vector3, len_: float, R: float, off: float, tone: float) -> void:
	d = d.normalized(); var up := (Vector3.UP - d * d.y).normalized(); var s := d.cross(up); var c := Color(clampf(tone, 0, 1), r.randf(), 0.5, 0.0); var prof := [[0.0, 0.26, 0.9], [0.14, 0.52, 0.8], [0.42, 0.72, 0.25], [0.74, 0.80, 0.1], [0.90, 0.94, 0.5], [1.0, 1.12, 0.9]]; var sides := 15; var rows := []
	for i in prof.size():
		var line := []; var f: Array = prof[i]
		for k in sides + 1:
			var a := TAU * k / sides; var e := up * cos(a) + s * sin(a); var lobe := 0.5 + 0.5 * cos(5.0 * a); var long: float = f[0] + (lobe * 0.05 + 0.15 * smoothstep(0.1, -0.9, cos(a)) if i == prof.size() - 1 else 0.0)
			line.append([o + d * len_ * long + e * R * f[1] * (1.0 + (0.05 * lobe if i > 3 else 0.0)), (e - d * f[2] * (0.6 if i > 2 else 0.3)).normalized(), Vector2(float(k) / sides, f[0])])
		rows.append(line)
	for i in prof.size() - 1: for k in sides:
		var q := [rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]]
		for j in [0, 1, 2, 0, 2, 3]: P.append(q[j][0]); N.append(q[j][1]); U.append(q[j][2]); U2.append(Vector2(0.729, off)); C.append(c)
	for k in 4: var a := TAU * (k + 0.5) / 4.0; var e := up * cos(a) + s * sin(a); _petal(o + e * R * 0.18, d + e * 0.55, e, len_ * 0.30, R * 0.26, 0, -0.3, -0.35, 2, LEAF, 0.5, 0.50, 0.25)      # the green cap it hangs from
	_petal(o + d * len_ * 0.55 - up * R * 0.62, d - up * 0.10, up, len_ * 0.55, R * 0.58, 1, 0.45, -0.10, 4, 0.729, 0.4, 0.95, 0.75)      # freckled lip
func _fox() -> void:
	for i in 2:
		var o := _round(i * 3.0 + r.randf()); var tall: float = [0.83, 0.60][i]; var line := _arch(o * 0.03, o * [0.04, 0.15][i] + Vector3.UP * tall, o * 0.02, 5); _stem(line, 0.012, 0.004); var face := r.randf() * TAU; var hue := r.randf(); var many: int = [22, 15][i]
		for k in many:
			var t := lerpf(0.30, 0.90, float(k) / many); var at := _along(line, t); var fat := lerpf(1.0, 0.40, pow(float(k) / many, 1.4)); var d := _round(face + sin(k * 2.4) * 1.9)
			_bell(at[0] + d * 0.012, d * 0.85 - Vector3.UP * lerpf(0.72, 0.25, t), 0.112 * fat, 0.036 * fat, clampf(hue * 0.7 + r.randf() * 0.2, 0, 1), 0.40 + 0.30 * t + r.randfn(0, 0.04))
		for k in 9: var at := _along(line, 0.90 + 0.011 * k); var d := _round(k * 2.4); _petal(at[0], d * 0.6 + Vector3.UP * (0.2 + 0.1 * k), Vector3.UP, 0.034 - 0.002 * k, 0.010, 0, 0.5, -0.1, 2, 0.729 if k < 5 else LEAF, 0.9, 0.7, 0.5 if k < 5 else 0.25)
	for i in 11: var o := _round(i * 2.4); _petal(o * 0.02 + Vector3.UP * 0.02 * (i % 4), o + Vector3.UP * r.randf_range(0.35, 0.95), Vector3.UP, r.randf_range(0.20, 0.32), 0.056, 0, 0.22, -0.52, 5, LEAF, r.randf(), 0.35 + 0.035 * i, 0.25, 0.0, 0.10)

func _palm(p: Vector3, d: Vector3, up: Vector3, g: float, tone: float, lobes := 5) -> void:
	var s := d.cross(up).normalized(); for k in lobes: var a := (k - (lobes - 1) / 2.0) * 0.58; _petal(p, d * cos(a) + s * sin(a), up, g * (1.0 - 0.13 * absf(k - (lobes - 1) / 2.0)), g * 0.17, 0, 0.25, -0.25, 3, LEAF, 0.5, tone + r.randfn(0, 0.05), 0.25)
func _delph() -> void:
	for i in 3:
		var o := _round(i * 2.2 + r.randf()); var tall: float = [1.0, 0.78, 0.58][i]; var line := _arch(o * 0.03, o * [0.03, 0.17, 0.19][i] + Vector3.UP * tall, o * 0.03, 5); _stem(line, 0.010, 0.003); var hue := r.randf(); var many: int = [34, 26, 19][i]
		for k in many:
			var q := float(k) / many; var t := lerpf(0.30, 0.97, q); var at := _along(line, t); var fat := lerpf(1.0, 0.36, pow(q, 1.7)); var d := (_round(k * 2.4) + Vector3.UP * 0.12).normalized(); var p: Vector3 = at[0] + d * 0.044 * fat; var x := d.cross(Vector3.UP).normalized(); var y := x.cross(d); var tone := 0.44 + 0.26 * q + r.randfn(0, 0.06); var off := clampf(hue * 0.7 + 0.3 * r.randf(), 0, 1)
			if q > 0.84: _petal(p - d * 0.02 * fat, d * 0.5 + Vector3.UP, d, 0.036, 0.011, 0, 0.5, 0, 2, 0.688, off, tone); continue
			for j in 5: var a := TAU * j / 5.0 + PI / 2; var e := x * cos(a) + y * sin(a); _petal(p + e * 0.004, e + d * 0.35, d, 0.052 * fat, 0.026 * fat, 1, 0.14, -0.20, 3, 0.688, off, tone + (0.10 if j == 0 else 0.0) - (0.10 if e.y < -0.3 else 0.0), 0.5, 0.3, 0.10)
			for j in 5: var a := TAU * (j + 0.5) / 5.0 + PI / 2; var e := x * cos(a) + y * sin(a); _petal(p + d * 0.004, e + d * 0.62, d, 0.034 * fat, 0.016 * fat, 1, 0.2, -0.15, 2, 0.688, 1.0 - off, tone + 0.14, 0.5, 0.3)
			for j in 3: var a := TAU * j / 3.0; var e := x * cos(a) + y * sin(a); _petal(p + d * 0.006, e * 0.6 + d, d, 0.017 * fat, 0.0085 * fat, 1, 0.2, -0.3, 1, 0.646, 0.3, 0.85)
	for i in 8: var o := _round(i * 2.4 + 0.5); var h := r.randf_range(0.06, 0.26); var d := (o + Vector3.UP * 0.25).normalized(); _stem([Vector3.UP * h * 0.4, Vector3.UP * h + o * 0.10], 0.004, 0.003, LEAF); _palm(Vector3.UP * h + o * 0.10, d, Vector3.UP, r.randf_range(0.15, 0.21), 0.38 + h)

func _poppy() -> void:
	for i in 5:
		var o := _round(i * 2.4 + r.randf()); var tall: float = [0.96, 0.82, 0.68, 0.74, 0.55][i]; var bud := i == 3; var top := o * (0.05 + 0.055 * i) + Vector3.UP * tall; var line := _arch(o * 0.03, top, Vector3(r.randf_range(-0.05, 0.05), 0, r.randf_range(-0.05, 0.05)), 5)
		if bud: line.append(top + o * 0.035 + Vector3.UP * 0.005); line.append(top + o * 0.05 - Vector3.UP * 0.035)
		_stem(line, 0.0055, 0.004)
		if bud: for k in 4: var d := _round(TAU * k / 4.0); _petal(line.back(), -Vector3.UP + d * 0.25, d, 0.080, 0.022, 0, -0.6, -0.15, 3, LEAF, 0.4, 0.4 + 0.05 * k, 0.25); continue
		if bud: continue
		var up := (Vector3.UP + o * 0.28 + _any() * 0.08).normalized(); var x := up.cross(Vector3(0.2, 0.1, 0.9)).normalized(); var y := up.cross(x); var g := r.randf_range(0.88, 1.12); var hue := r.randf(); var a0 := r.randf() * TAU; var open := r.randf_range(0.45, 1.0)
		for k in 6: var a := a0 + TAU * k / 3.0 + (0.0 if k < 3 else PI / 3.0); var d := x * cos(a) + y * sin(a); _petal(top, d * (1.0 if k < 3 else 0.82) + up * open, up - d * open, 0.150 * g, 0.092 * g, 3, 0.34, -0.10, 4, 0.563, hue, (0.44 if k < 3 else 0.66) + r.randfn(0, 0.06), 0.5, 0.3, 0.26)
		for k in 34: var a := k * 2.4; var d := x * cos(a) + y * sin(a); _petal(top + up * 0.012, d * (0.45 + 0.45 * float(k % 3)) + up, d, (0.034 + 0.005 * (k % 3)) * g, 0.0034, 3, 0, -0.2, 1, 0.604, 0.3, 0.5, 1.0)
		_ball(top + up * 0.010, up, 0.016 * g, 0.034 * g, STEM, 0.6)
	for i in 12:
		var o := _round(i * 2.4); var d := (o + Vector3.UP * r.randf_range(0.35, 1.0)).normalized(); var side := d.cross(Vector3.UP).normalized(); var g := r.randf_range(0.18, 0.30); var tone := r.randf_range(0.3, 0.7)
		for k in 7: var t := (k / 2 + 1) / 4.0; var h := 1.0 if k % 2 else -1.0; _petal(d * g * t * 0.8 - Vector3.UP * 0.10 * t * t * g, (side * h * 0.9 + d) if k < 6 else d, Vector3.UP, g * 0.36, g * 0.065, 0, 0.2, -0.2, 2, LEAF, 0.5, tone, 0.25)
		_stem([Vector3.ZERO, d * g * 0.8], 0.003, 0.002, LEAF)

func _daisy() -> void:
	for i in 7:
		var o := _round(i * 2.4 + r.randf()); var tall: float = [0.97, 0.86, 0.78, 0.90, 0.68, 0.60, 0.73][i]; var top := o * (0.04 + 0.045 * i) + Vector3.UP * tall; _stem(_arch(o * 0.03, top, o * 0.03, 4), 0.0048, 0.0036); var up := (Vector3.UP + o * r.randf_range(0.1, 0.5) + _any() * 0.08).normalized(); var x := up.cross(Vector3(0.2, 0.1, 0.9)).normalized(); var y := up.cross(x); var g := r.randf_range(0.85, 1.12)
		for k in 30: var a := TAU * k / 15.0 + (0.21 if k > 14 else 0.0) + r.randfn(0, 0.035); var d := x * cos(a) + y * sin(a); _petal(top + d * 0.014, d + up * (0.10 if k > 14 else 0.24), up, 0.082 * g * r.randf_range(0.88, 1.06), 0.0105 * g, 2, 0.35, r.randf_range(-0.40, 0.02), 3, 0.646, r.randf(), (0.32 if k > 14 else 0.50) + r.randfn(0, 0.07), 0.5, 0.1)
		for k in 5: var d := x * cos(k * 1.26) + y * sin(k * 1.26); _petal(top - up * 0.008, d + up * 0.1, up, 0.03, 0.009, 0, 0.2, 0.2, 1, LEAF, 0.4, 0.35, 0.25)
		_ball(top, up, 0.026 * g, 0.016 * g, 0.354, 0.66)
	for i in 15: var o := _round(i * 2.4); _petal(o * 0.02, o + Vector3.UP * r.randf_range(0.5, 2.2), Vector3.UP + o * 0.2, r.randf_range(0.16, 0.30), 0.024, 1, 0.25, -0.35, 4, LEAF, r.randf(), r.randf_range(0.25, 0.75), 0.25)

func _hyd() -> void:
	var heads := [[Vector3(0.02, 0.68, 0.02), 0.205], [Vector3(0.27, 0.55, 0.13), 0.180], [Vector3(-0.22, 0.56, 0.20), 0.185], [Vector3(-0.10, 0.50, -0.25), 0.170]]; var turn := Basis(Vector3.UP, r.randf() * TAU)
	for i in 4:
		var c: Vector3 = turn * (heads[i][0] as Vector3) + _any() * 0.012; var R: float = heads[i][1] * r.randf_range(0.92, 1.06); _stem(_arch(Vector3(0, 0.08, 0), c - Vector3.UP * R * 0.4, c * Vector3(0.2, 0, 0.2), 3), 0.011, 0.007); var row := 0.729 if i % 2 else 0.688; var many := 88; var hue := r.randf(); var bent := _any() * 2.0
		for up in [Vector3.UP, Vector3.DOWN]: _ball(c, up, R * 0.86, R * 0.74, row, 0.14)      # dark behind the florets
		for k in many:
			var h := 1.0 - 1.62 * (k + 0.5) / many; var d := Vector3(cos(k * 2.39996) * sqrt(1 - h * h), h, sin(k * 2.39996) * sqrt(1 - h * h)); var mass := sin(d.x * 3.1 + bent.x) * sin(d.y * 3.4 + bent.y) + sin(d.z * 3.3 + bent.z) * 0.6; var p := c + d * Vector3(1, 0.84, 1) * R * (1.0 + 0.06 * mass) - d * 0.012; var x := d.cross(Vector3(0.3, 0.2, 0.9)).normalized(); var y := d.cross(x); var a0 := r.randf() * TAU; var nod := (d + _any() * 0.20).normalized(); var big := r.randf_range(0.80, 1.14); var tone := 0.44 + 0.24 * h + 0.13 * mass
			for j in 4: var a := a0 + PI / 2 * j; var e := x * cos(a) + y * sin(a); _petal(p, e + nod * 0.22, nod, R * 0.212 * big, R * 0.104 * big, 1, 0.16, -0.34, 3, row, clampf(hue * 0.5 + 0.3 + 0.25 * mass, 0, 1), tone + r.randfn(0, 0.035), 0.5, 0.6)
	for i in 17:
		var o := _round(i * 2.4 + r.randf_range(-0.2, 0.2)); var h := 0.10 + 0.40 * i / 17.0; var from := Vector3.UP * h + o * 0.05; _petal(from, o + Vector3.UP * r.randf_range(0.10, 0.65), Vector3.UP, r.randf_range(0.27, 0.40) * (1.0 - 0.25 * i / 17.0), 0.098, 0, 0.24, -0.42, 5, LEAF, r.randf(), 0.24 + 0.55 * i / 17.0 + r.randfn(0, 0.05), 0.25, 0.5, 0.10)

func _photograph(made: Dictionary) -> void:
	var cell := 384; var view := SubViewport.new(); view.size = Vector2i(cell * 8, cell * 7); view.transparent_bg = true; view.own_world_3d = true; view.msaa_3d = Viewport.MSAA_4X; view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(view)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = view.size.y; cam.near = 1.0; cam.far = 4000.0; view.add_child(cam); cam.position = Vector3(view.size.x / 2.0, view.size.y / 2.0, 2000); cam.current = true
	RenderingServer.global_shader_parameter_set("nz", load("res://world/tex/noise.res")); var dims := {}; for lib: String in ["plain", "fine"]: dims[lib] = load(OUT + "dims_%s.res" % lib).get_image()
	var i := 0
	for n: String in made:
		var b := AABB(); for m: Mesh in made[n]: b = b.merge(m.get_aabb())
		var half := 0.0; for m: ArrayMesh in made[n]: for p: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: half = maxf(half, Vector2(p.x, p.z).length())
		half *= 0.98; var lo := b.position.y - 0.005; var hi := b.end.y + 0.01
		for lib: String in dims: dims[lib].set_pixel(KINDS[n], 0, Color(half, lo, hi, 0.0))
		for v in 3: for k in 2:
			var node := MeshInstance3D.new(); node.mesh = made[n][v]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/bloom.gdshader"); m.set_shader_parameter("ramp", load("res://world/plants/ramp.res")); m.set_shader_parameter("atlas", true); m.set_shader_parameter("hue", 0.30 + 0.08 * (v * 2 + k)); node.material_override = m; node.custom_aabb = AABB(Vector3.ONE * -4, Vector3.ONE * 8)
			var sx := (cell * 0.48) / half; var sy := cell * 0.96 / (hi - lo); node.transform = Transform3D(Basis.from_scale(Vector3(sx, sy, 300.0)) * Basis(Vector3.UP, k * 1.3), Vector3((i % 8 + 0.5) * cell, (6 - i / 8) * cell + cell * 0.02 - lo * sy, 0)); view.add_child(node); i += 1
	for q in 4: await process_frame
	await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image(); img.convert(Image.FORMAT_RGBA8); img.fix_alpha_edges(); if OS.has_environment("LOOK"): img.save_png(OS.get_environment("LOOK") + "/sheet_flowers.png")
	img.generate_mipmaps(); img.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB); ResourceSaver.save(ImageTexture.create_from_image(img), OUT + "sheet_flowers.res", ResourceSaver.FLAG_COMPRESS)
	for lib: String in dims: ResourceSaver.save(ImageTexture.create_from_image(dims[lib]), OUT + "dims_%s.res" % lib)
	print("flowers done")
