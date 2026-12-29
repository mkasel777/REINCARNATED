# Trees painted the way Arcane's background artists do it: a few big quiet masses of leaf, one flowing pale stem, and separate leaves only where
# the light catches the top of a mass. far = true leaves even those out. Same measures as tree_models.gd.
# Leaf masses always face you: vertex = middle, colour b a = corner, UV2 = half size, normal = way out of the mass, colour r = height in the crown, g = tilt.
extends "res://tools/tree_fine.gd"
func puff_(p: Vector3, out: Vector3, sx: float, sy: float, cell: int, d: float, tilt: float) -> void:
	var flip := -1.0 if r.randf() < 0.5 else 1.0
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		P.append(p); N.append(out.normalized()); U.append(Vector2((cell + 0.5 + k.x * flip * 0.49) / 4.0, 0.5 - k.y * 0.49)); U2.append(Vector2(sx, sy)); C.append(Color(clampf(d, 0, 1), tilt, k.x * 0.5 + 0.5, k.y * 0.5 + 0.5))
func stem_(line: Array, w0: float, w1: float, seg: int, foot := false) -> void:      # smooth, twisting, broad roots; UV = round, along
	var last := []; var id := r.randf(); var run := 0.0
	for i in line.size():
		var t := float(i) / (line.size() - 1); var way: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized(); var x := way.cross(Vector3(0.3, 0.1, 1)).normalized(); var y := way.cross(x); var ring := []
		if i: run += (line[i] - line[i - 1]).length()
		for k in seg + 1:
			var a := TAU * k / seg; var o := x * cos(a) + y * sin(a); var w := lerpf(w0, w1, pow(t, 0.8)) * (1.0 + 0.13 * sin(a * 3.0 + t * 3.0 + id * 6.0))
			if foot: w *= 1.0 + 1.0 * pow(maxf(0.0, 1.0 - line[i].y * 3.6), 2.0) * (0.7 + 0.3 * sin(a * 3.0))      # roots spread
			ring.append([line[i] + o * w, o, Vector2(float(k) / seg, run)])
		if i:
			for k in seg: for q in [last[k], last[k + 1], ring[k + 1], last[k], ring[k + 1], ring[k]]: P.append(q[0]); N.append(q[1]); U.append(q[2] * Vector2(maxf(1.0, roundf(w0 * 24.0)), 1.0)); U2.append(Vector2(id, -1)); C.append(Color(clampf(q[0].y * 0.5, 0, 1), 0, 0, 0))
		last = ring

func sweep(pts: Array, n: int) -> Array:      # one smooth line through these points
	var out := []
	for i in pts.size() - 1:
		for k in n: out.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], float(k) / n))
	out.append(pts[-1]); return out
func strand(line: Array, w0: float, w1: float, seg: int) -> void: stem_(line, w0, w1, seg, w0 > 0.05)
func round_(v: int) -> void:
	var lean := dir(v * 2.1); var pads := []
	for i in 3:      # three strands wind round each other as the stem, then lean out and become the limbs; each forks, every end buried in leaves
		var a := TAU * i / 3 + v * 0.9 + r.randf_range(-0.25, 0.25); var split: float = [0.50, 0.62, 0.74][i]
		var knee: Vector3 = lean * 0.08 + dir(a) * r.randf_range(0.27, 0.38) + Vector3.UP * (split + r.randf_range(0.30, 0.42)); var top: Vector3 = knee + dir(a + r.randf_range(-0.3, 0.3)) * r.randf_range(0.16, 0.30) + Vector3.UP * r.randf_range(0.36, 0.56)
		var line := sweep([dir(a + 2.3) * 0.085 + Vector3.DOWN * 0.03, dir(a + 1.5) * 0.045 + Vector3.UP * split * 0.45, lean * 0.08 + dir(a + 0.5) * 0.045 + Vector3.UP * split, knee, knee.lerp(top, 0.88)], 3 if far else 6)
		strand(line, 0.082, 0.010, 6 if far else 11); pads.append([top, r.randf_range(0.34, 0.42)])
		for k: int in [-1, 1]:
			var at: int = line.size() * (13 if k < 0 else 15) / 20; var from: Vector3 = line[at]; var b := a + k * r.randf_range(0.8, 1.15); var e: Vector3 = from + dir(b) * r.randf_range(0.34, 0.52) + Vector3.UP * r.randf_range(0.22, 0.46)
			strand(sweep([from, from.lerp(e, 0.45) + dir(b) * 0.05 + Vector3.DOWN * 0.03, from.lerp(e, 0.88)], 2 if far else 5), 0.027, 0.008, 4 if far else 7); pads.append([e, r.randf_range(0.28, 0.38)])
	pads.append([Vector3(0, 1.62, 0) + lean * 0.10, 0.44])
	for i in 4: var q: Array = pads[(i * 2 + v) % 9]; var a := atan2(q[0].z, q[0].x) + r.randf_range(-0.7, 0.7); pads.append([q[0] + dir(a) * q[1] * 0.85 + Vector3.UP * r.randf_range(-0.10, 0.12), r.randf_range(0.14, 0.22)])      # small ones break the outline
	var heart := Vector3(0, 1.50, 0)
	for q in pads:
		var c: Vector3 = q[0]; var R: float = q[1]; var flat_ := Vector3(1, 0.56, 1); var whole: Vector3 = ((c - heart) * Vector3(1, 1.3, 1)); var m := (6 if far else 12) if R > 0.25 else (3 if far else 5)
		for i in m:
			var y := 1.0 - 2.0 * (i + 0.5) / m; var o := (dir(i * 2.39996 + v) * sqrt(1.0 - y * y) + Vector3.UP * y); var p := c + o * flat_ * R * 0.58; var z := R * r.randf_range(0.62, 0.80) * (1.15 if far else 1.0)
			puff_(p, o * 1.0 + whole * 0.35 + Vector3.UP * 0.10, z, z * 0.84, r.randi() % 2, (p.y - 0.95) / 1.25, r.randf_range(0.3, 0.7))
		if far: continue
		for i in (7 if R > 0.25 else 3):      # leaves you can count: only along the top and outer edge
			var a := i * 2.39996 + R * 40.0; var o := (dir(a) * r.randf_range(0.35, 0.95) + Vector3.UP * r.randf_range(0.45, 0.9)).normalized(); var p := c + o * flat_ * R * 1.02; var z := R * r.randf_range(0.58, 0.82)
			puff_(p, o * 0.85 + whole * 0.4 + Vector3.UP * 0.35, z, z, 2, (p.y - 0.95) / 1.25 + 0.1, clampf(0.5 + r.randf_range(-0.2, 0.2), 0, 1))
func column(v: int) -> void:
	stem_(bent(Vector3.ZERO, Vector3(0, 0.30, 0), dir(v * 2.0) * 0.004, 3), 0.020, 0.012, 7); var m := 22 if far else 44
	for i in m:
		var t := (i + 0.5) / m; var w := 0.066 * pow(sin(PI * minf(1.0, 0.15 + t * 0.83)), 0.7) * (1.0 + 0.04 * sin(t * 17.0 + v * 2.0)); var o := dir(i * 2.39996 + v)
		puff_(o * w * 0.30 + Vector3.UP * (0.12 + t * 0.78), o + Vector3.UP * (0.15 + 0.5 * t * t), w * 1.02, 0.135 * (1.10 - 0.35 * t), i % 2, 0.25 + 0.65 * t, 0.5 + r.randf_range(-0.06, 0.06))
func calm(tall: bool, v: int, far_: bool) -> ArrayMesh:
	P = []; N = []; U = []; U2 = []; C = []; far = far_; r.seed = 1300 + v * 11 + (50 if tall else 0)
	if tall: column(v)
	else: round_(v)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_COLOR] = C
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); m.custom_aabb = AABB(Vector3(-1.4, -0.1, -1.4), Vector3(2.8, 2.9, 2.8)) if not tall else AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 1.15, 0.4)); print("calm ", "tall" if tall else "round", v, " far" if far_ else "", ": ", P.size() / 3); return m
