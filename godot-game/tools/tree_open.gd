# Open trees: a real stem, limbs that can be followed to their tips, and flat leafy branches hung on them with sky between.
# style 5 = tall park tree, 8 = the same in blossom, 6 = weeping willow, 9 = wisteria, 0 = cypress. far = true keeps every second branch, a little larger.
# A branch card: UV = place in the picture, UV2 = (own number, 5 for a branch or 6 for something hanging), colour r = how far out in the crown, g = along the branch, b = height. Normal = way out of the crown.
extends "res://tools/tree_calm.gd"
var bloom := false; var keep := false; var lift := 1.0; var count := 0; var heart := Vector3.ZERO; var size_ := Vector3.ONE
func card(p: Vector3, way: Vector3, face: Vector3, L: float, W: float, cell: int, droop: float) -> void:
	count += 1; var id := r.randf(); var flip := -1.0 if r.randf() < 0.5 else 1.0; var hang := cell in [2, 4, 5, 6]
	if far:
		if count % 2 and not keep: return
		if not keep: L *= 1.12; W *= 1.45
	way = way.normalized(); var s := way.cross(face).normalized() * W / 2; var rows := 1 if far else 3; var q := []
	for i in rows + 1:
		var t := float(i) / rows; var m := p + way * L * t - Vector3.UP * droop * t * t * L; var o := (m - heart) / size_; var d := clampf(o.length(), 0, 1); var n := (o / size_).normalized(); var v := t * 0.98 + 0.01 if hang else 0.99 - 0.98 * t
		for e: float in [-1.0, 1.0]: q.append([m + s * e, Vector2((cell % 4 + 0.5 + e * flip * 0.49) / 4.0, (cell / 4 + v) / 2.0), Color(d * d, t, clampf(o.y * 0.5 + 0.5, 0, 1)), (n + s.normalized() * e * 0.35).normalized()])
	for i in rows: for k: int in [0, 1, 3, 0, 3, 2]: var v: Array = q[i * 2 + k]; P.append(v[0]); N.append(v[3]); U.append(v[1]); U2.append(Vector2(id, 6 if hang else 5)); C.append(v[2])
func branch() -> int: return 7 if bloom and r.randf() < 0.78 else r.randi() % 2
func leafy(line: Array, from_: float, many: int, L: float, out: Vector3, droop: float) -> void:      # branches set round the outer part of a limb, one at its tip
	for i in many:
		var t := lerpf(from_, 1.0, (i + 0.5) / many); var at := t * (line.size() - 1); var j := mini(int(at), line.size() - 2); var p: Vector3 = (line[j] as Vector3).lerp(line[j + 1], at - j); var dir_: Vector3 = (line[j + 1] - line[j]).normalized()
		var side := dir_.cross(Vector3.UP).normalized() * (1.0 if i % 2 else -1.0); var way := dir_ * r.randf_range(0.35, 0.9) + side * r.randf_range(0.5, 1.0) + Vector3.UP * r.randf_range(-0.15, 0.55) + out * 0.25; var z := L * r.randf_range(0.75, 1.2) * (1.15 - 0.35 * t)
		card(p, way, (Vector3.UP * lift + any() * 0.9).normalized(), z, z * r.randf_range(0.88, 1.05), branch(), droop)
	var e: Vector3 = line[-1]; var w: Vector3 = (line[-1] - line[-2]).normalized()
	keep = true
	for k in 2: card(e - w * 0.05, w + any() * 0.3, (w.cross(Vector3.UP) if k else Vector3.UP) + any() * 0.35, L, L * 0.95, branch(), droop)
	keep = false
func twig(line: Array, w0: float, w1: float) -> void: stem_(line, w0, w1, 4 if far else 7 if w0 > 0.02 else 5)

func park(v: int) -> void:
	var tall: float = [2.55, 2.30, 2.70, 2.40][v]; var wide: float = [0.80, 0.98, 0.72, 0.90][v]; heart = Vector3(0, tall * 0.62, 0); size_ = Vector3(wide * 1.12, tall * 0.44, wide * 1.12); var lean := dir(v * 2.1) * 0.07
	var trunk := sweep([Vector3.DOWN * 0.03, lean * 0.4 + Vector3.UP * tall * 0.20, lean * -0.3 + dir(v + 1.0) * 0.03 + Vector3.UP * tall * 0.42, lean + Vector3.UP * tall * 0.66, lean * 0.6 + Vector3.UP * tall * 0.90], 3 if far else 6); stem_(trunk, 0.072, 0.012, 6 if far else 12, true)
	for i in 16:
		var t := (i + 0.5) / 16.0; var h := lerpf(0.33, 0.87, t); var at := h / 0.90 * (trunk.size() - 1); var j := mini(int(at), trunk.size() - 2); var p: Vector3 = (trunk[j] as Vector3).lerp(trunk[j + 1], at - j)
		var a := i * 2.39996 + v * 1.3 + r.randf_range(-0.3, 0.3); var reach := wide * sqrt(maxf(0.10, 1.0 - pow((h - 0.50) / 0.50, 2.0))) * r.randf_range(0.62, 1.0); var e := p + dir(a) * reach * 0.78 + Vector3.UP * (0.30 + 0.22 * t) * r.randf_range(0.6, 1.4)
		var limb := sweep([p, p.lerp(e, 0.45) + Vector3.UP * 0.07 + dir(a + 1.5) * r.randf_range(-0.07, 0.07), e], 3 if far else 5); twig(limb, lerpf(0.032, 0.013, t), 0.005); leafy(limb, 0.28, 7, 0.56, dir(a) * 0.6 + Vector3.UP * 0.8, 0.10)
		if i % 2 == 0: var f: Vector3 = limb[limb.size() / 2]; var g := f + dir(a + (0.9 if i % 4 else -0.9)) * reach * 0.42 + Vector3.UP * r.randf_range(0.05, 0.25); var b := sweep([f, f.lerp(g, 0.5) + Vector3.UP * 0.03, g], 2 if far else 3); twig(b, 0.012, 0.004); leafy(b, 0.30, 4, 0.44, dir(a), 0.12)
	for i in 6: card(trunk[-1] - Vector3.UP * 0.05, Vector3.UP * 1.1 + dir(i * 1.05) * 0.55, dir(i * 1.05 + 1.0), 0.46, 0.46, branch(), 0.0)
func along(line: Array, t: float) -> Vector3: var at := t * (line.size() - 1); var j := mini(int(at), line.size() - 2); return (line[j] as Vector3).lerp(line[j + 1], at - j)
# Curtains stop well above head height, so windows behind stay in view.
func weeping(v: int) -> void:
	var tall: float = [2.15, 2.40, 2.05, 2.28][v]; heart = Vector3(0, tall * 0.66, 0); size_ = Vector3(1.15, tall * 0.42, 1.15); var lean := dir(v * 1.7) * 0.14
	var trunk := sweep([Vector3.DOWN * 0.03, lean * 0.9 + Vector3.UP * 0.34, lean * -0.2 + Vector3.UP * 0.80, lean * 0.5 + Vector3.UP * tall * 0.62], 3 if far else 7); stem_(trunk, 0.080, 0.034, 6 if far else 12, true); var top: Vector3 = trunk[-1]
	for i in 13:
		var a := TAU * i / 13 + v + r.randf_range(-0.2, 0.2); var ring := i % 3; var R: float = [1.0, 0.72, 0.42][ring] * r.randf_range(0.82, 1.12); var hi: float = tall * ([0.86, 0.97, 1.03][ring] + r.randf_range(-0.05, 0.05)); var from: Vector3 = top - Vector3.UP * r.randf_range(0.0, 0.28)
		var arch := sweep([from, from.lerp(Vector3(0, hi, 0) + dir(a) * R * 0.5, 0.62) + dir(a + 1.5) * r.randf_range(-0.06, 0.06), dir(a) * R * 0.66 + Vector3.UP * hi, dir(a) * R + Vector3.UP * (hi - 0.18)], 2 if far else 4); twig(arch, 0.028, 0.005)
		for k in 7:
			var t := lerpf(0.42, 1.0, k / 6.0); var p := along(arch, t); var end_ := r.randf_range(0.84, 1.36); var L := maxf(0.42, minf(1.25, p.y - end_))
			card(p + dir(a + 1.5) * r.randf_range(-0.12, 0.12) + Vector3.UP * 0.03, Vector3.DOWN + dir(a) * r.randf_range(0.10, 0.42) * (1.4 - t), dir(a + r.randf_range(-1.4, 1.4)), L, r.randf_range(0.42, 0.60), 2, 0.0)
		for k in 3: var p := along(arch, 0.48 + 0.24 * k); card(p, dir(a + r.randf_range(-0.9, 0.9)) + Vector3.UP * 0.35, Vector3.UP + any() * 0.7, r.randf_range(0.42, 0.62), 0.50, 2, 0.95)      # over the top, so that no bare hoops show
func wisteria(v: int) -> void:
	var tall: float = [2.30, 2.45, 2.22, 2.38][v]; heart = Vector3(0, tall * 0.78, 0); size_ = Vector3(1.22, tall * 0.38, 1.22); var top := dir(v * 1.9) * 0.10 + Vector3.UP * tall * 0.66
	for m in 2:      # two old stems wound round each other
		var a := v * 1.3 + m * PI; var w := []
		for i in 6: var t := i / 5.0; w.append(dir(a + t * 4.2) * lerpf(0.095, 0.030, t) + dir(v * 1.9) * 0.10 * sin(t * PI * 0.5) + Vector3.UP * (tall * 0.68 * t - 0.03))
		stem_(sweep(w, 2 if far else 5), 0.062 - 0.012 * m, 0.028, 6 if far else 10, true)
	for i in 14:
		var a := TAU * i / 14 + v + r.randf_range(-0.18, 0.18); var R := (1.08 if i % 2 else 0.68) * r.randf_range(0.82, 1.10); var hi := tall * (0.84 if i % 2 else 0.95) + r.randf_range(-0.10, 0.10); var from := top - Vector3.UP * r.randf_range(0.0, 0.16)
		var limb := sweep([from, dir(a - 0.25) * R * 0.34 + Vector3.UP * (hi - 0.10), dir(a + 0.10) * R * 0.70 + Vector3.UP * (hi + 0.03), dir(a) * R + Vector3.UP * (hi - 0.10)], 2 if far else 5); twig(limb, 0.026, 0.006)
		for k in 6:      # flowers in full hanging clusters, long and short, two crossed cards each
			var t := lerpf(0.42, 1.0, (k + 0.5) / 6); var p := along(limb, t) + dir(a + 1.57) * r.randf_range(-0.16, 0.16); var L := r.randf_range(0.36, 0.68) * (1.10 - 0.25 * absf(t - 0.7)); var f := r.randf() * PI
			for c in 2: card(p + any() * 0.03, Vector3.DOWN + any() * 0.05, dir(f + c * 1.45), L, r.randf_range(0.46, 0.60), 4 + r.randi() % 2, 0.0)
		for k in 8: var p := along(limb, 0.22 + 0.11 * k); card(p + Vector3.UP * 0.07, dir(a + r.randf_range(-1.3, 1.3)) + Vector3.UP * r.randf_range(0.05, 0.6), Vector3.UP + any() * 0.6, r.randf_range(0.38, 0.54), 0.52, 6, 0.42)
func spire(v: int) -> void:
	heart = Vector3(0, 0.45, 0); size_ = Vector3(0.085, 0.60, 0.085); stem_(bent(Vector3.ZERO, Vector3(0, 0.55, 0), dir(v * 2.0) * 0.004, 3), 0.014, 0.006, 6)
	for i in 74:
		var t := (i + 0.5) / 74.0; var a := i * 2.39996 + v; var w := 0.058 * pow(sin(PI * minf(1.0, 0.16 + t * 0.82)), 0.75) * r.randf_range(0.65, 1.12); var o := dir(a); var L := lerpf(0.21, 0.13, t) * r.randf_range(0.85, 1.2)
		card(o * w * 0.75 + Vector3.UP * (0.045 + t * 0.80), Vector3.UP + o * r.randf_range(0.05, 0.20), (o + dir(a + 1.57) * r.randf_range(-0.6, 0.6)).normalized(), L, L * r.randf_range(0.42, 0.55), 3, 0.0)
	for i in 3: card(Vector3(0, 0.83, 0), Vector3.UP, dir(i * 1.05), 0.17, 0.05, 3, 0.0)
func open(style: int, v: int, far_: bool) -> ArrayMesh:
	P = []; N = []; U = []; U2 = []; C = []; far = far_; count = 0; lift = 0.25; bloom = style == 8; r.seed = 2100 + style * 100 + v * 11
	match style:
		5, 8: park(v)
		6: weeping(v)
		9: wisteria(v)
		_: spire(v)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_COLOR] = C
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); print("calm open ", style, " ", v, " far" if far_ else "", ": ", P.size() / 3); return m
