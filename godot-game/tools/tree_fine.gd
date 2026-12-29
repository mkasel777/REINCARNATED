# The chosen tree, in full detail: an old olive with knotted stem, limbs, branches and twigs, and hundreds of painted leaf sprays hung on them;
# and a narrow cypress feathered with plumes. far = true gives the light version for trees a good way off.
# Same measures as tree_models.gd. Sprays: UV = place in the sprays picture, UV2 = (own number, 3), colour r = depth, g = how far along the spray.
extends "res://tools/tree_models.gd"
var far := false
func bough(line: Array, w0: float, w1: float, seg: int, foot := false, grown := false) -> void:      # round bark, smooth, swelling and sinking, with a picture wrapped round it
	var last := []; var len_ := r.randf() * 3.0; var id := 0.37 if foot or grown else r.randf(); var bumps := []
	for k in seg: bumps.append(r.randf_range(0.82, 1.20))
	for i in line.size():
		var t := float(i) / (line.size() - 1); var way: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized(); var x := way.cross(Vector3(0.3, 0.1, 1)).normalized(); var y := way.cross(x); var ring := []
		if i: len_ += (line[i] - line[i - 1]).length()
		for k in seg + 1:
			var a := TAU * k / seg + t * 1.9; var o := x * cos(a) + y * sin(a); var w := lerpf(w0, w1, pow(t, 0.8)) * lerpf(bumps[k % seg], 1.0, t * 0.5) * (1.0 + 0.10 * sin(i * 2.3 + k * 1.7 if k < seg else i * 2.3))
			if grown: w *= lerpf(0.42, 1.0, smoothstep(0.0, 0.42, t))      # a limb starts hidden inside the stem and swells out of it
			if foot: w *= 1.0 - smoothstep(0.50, 0.80, t)      # the stem ends inside its limbs, closed to a point
			if foot: w *= 1.0 + (0.95 if k % 3 == 0 else 0.35) * pow(maxf(0.0, 1.0 - t * 3.2), 2.0)      # roots
			ring.append([line[i] + o * w, o, Vector2(float(k) / seg * maxf(1.0, roundf(w0 * 16.0)), len_ * 1.3)])
		if i:
			for k in seg: for q in [last[k], last[k + 1], ring[k + 1], last[k], ring[k + 1], ring[k]]: P.append(q[0]); N.append(q[1]); U.append(q[2]); U2.append(Vector2(id, 2)); C.append(Color(clampf(0.35 + q[0].y * 0.25, 0, 1), 0, 0))
		last = ring
func spray(p: Vector3, way: Vector3, face: Vector3, L: float, W: float, cell: int, d: float, n: Vector3, droop := 0.16) -> void:
	way = way.normalized(); var s := way.cross(face).normalized() * W / 2; var id := r.randf(); var rows := 1 if far else 2; var q := []; var flip := 1.0 if r.randf() < 0.5 else -1.0; var half := 0.5 if cell > 6 else 0.17 if cell == 6 else 0.33
	for i in rows + 1:
		var t := float(i) / rows; var m := p + way * L * t - Vector3.UP * droop * t * t * L
		for e: float in [-1.0, 1.0]: q.append([m + s * e, Vector2((cell % 4 + 0.5 + e * flip * half * 0.98) / 4.0, (cell / 4 + 0.99 - 0.98 * t) / 2.0), t])
	for i in rows: for k: int in [0, 1, 3, 0, 3, 2]: var v: Array = q[i * 2 + k]; P.append(v[0]); N.append(n); U.append(v[1]); U2.append(Vector2(id, 3)); C.append(Color(clampf(d, 0, 1), v[2], 0))
func any() -> Vector3: return Vector3(r.randfn(0, 1), r.randfn(0, 1), r.randfn(0, 1)).normalized()

func olive(v: int) -> void:
	var foot := Vector3.UP * r.randf_range(0.52, 0.66) + dir(v * 1.9) * 0.12; bough(bent(Vector3.ZERO, foot, dir(v * 1.9 + 2.0) * 0.08, 7), 0.112, 0.050, 7 if far else 12, true); var tips := []; var heart := Vector3(0, 1.62, 0); var n := 5
	for i in n:
		var a := TAU * i / n + v * 0.7 + r.randf_range(-0.28, 0.28); var e := foot + dir(a) * r.randf_range(0.30, 0.50) + Vector3.UP * r.randf_range(0.55, 0.98); var limb_ := bent(foot * 0.50, e, dir(a + 1.6) * r.randf_range(-0.13, 0.13) + Vector3.DOWN * 0.06, 5); bough(limb_, 0.070, 0.027, 5 if far else 9, false, true)
		for k in 4:
			var from: Vector3 = limb_[[3, 4, 5, 5][k]]; var b := a + (k - 1.5) * 0.75 + r.randf_range(-0.2, 0.2); var g := from + dir(b) * r.randf_range(0.20, 0.44) + Vector3.UP * r.randf_range(-0.06, 0.50); var br := bent(from, g, Vector3.UP * 0.05 + dir(b + 1.5) * r.randf_range(-0.05, 0.05), 3); bough(br, 0.024, 0.009, 4 if far else 6)
			tips.append([br[2], (g - from).normalized()])
			for j in 3:
				var h := g + (dir(b + (j - 1) * 0.95 + r.randf_range(-0.2, 0.2)) * r.randf_range(0.10, 0.24) + Vector3.UP * r.randf_range(-0.09, 0.20))
				if not far: bough(bent(g, h, Vector3.UP * 0.02, 2), 0.009, 0.004, 4)
				tips.append([h, (h - g).normalized()])
	for i in 7: var a := TAU * i / 7 + v; var h := Vector3(0, r.randf_range(1.92, 2.18), 0) + dir(a) * r.randf_range(0.05, 0.34); tips.append([h, (h - heart).normalized()])
	for q in tips:
		var o: Vector3 = (q[0] - heart).normalized(); var marks := 3 if far else 8
		for i in marks:
			var way: Vector3 = (q[1] * 0.45 + o * 0.45 + any() * 0.85 + Vector3.UP * 0.12).normalized(); var p: Vector3 = q[0] - way * 0.07 + any() * 0.05; var L := r.randf_range(0.24, 0.40) * (1.42 if far else 1.0); var end := p + way * L * 0.6; var d := clampf(((end - heart) * Vector3(1, 1.25, 1)).length() * 1.05 - 0.22 + (end.y - heart.y) * 0.32, 0.0, 1.0)
			spray(p, way, any(), L, L * 0.68, 7 if i == 7 else r.randi() % 4, d, ((end - heart).normalized() * 0.75 + way * 0.25 + Vector3.UP * 0.15).normalized())
func cypress_fine(v: int) -> void:
	bough(bent(Vector3.ZERO, Vector3(0, 0.80, 0), dir(v * 2.0) * 0.006, 6), 0.022, 0.005, 5 if far else 8); var count := 90 if far else 250
	for lay in 2:
		var m := count / 4 if lay == 0 else count
		for i in m:
			var t := (i + 0.5) / m; var a := i * 2.39996 + v + r.randf_range(-0.4, 0.4); var k := r.randf_range(0.30, 0.55) if lay == 0 else r.randf_range(0.66, 1.12); var w := 0.082 * k * pow(sin(PI * minf(1.0, 0.17 + t * 0.80)), 0.75); var o := dir(a); var y := 0.05 + t * 0.80
			spray(o * w * 0.80 + Vector3.UP * y, Vector3.UP + o * r.randf_range(0.02, 0.13) + dir(a + 1.57) * r.randf_range(-0.07, 0.07), (o + dir(a + 1.57) * r.randf_range(-0.9, 0.9)).normalized(), r.randf_range(0.13, 0.20) * (1.3 if far else 1.0) * (1.0 - 0.35 * t), r.randf_range(0.040, 0.062) * (1.55 if far else 1.0) * (1.0 - 0.30 * t), 6, 0.12 if lay == 0 else 0.35 + 0.5 * (k - 0.6) / 0.5 + 0.15 * t, (o + Vector3.UP * 0.25).normalized(), 0.0)
	for i in 5: spray(Vector3(0, 0.84, 0) + dir(i * 1.26) * 0.004, Vector3.UP, dir(i * 1.26), 0.15, 0.035, 6, 0.9, (dir(i * 1.26) + Vector3.UP).normalized(), 0.0)
func fine(tall: bool, v: int, far_: bool) -> ArrayMesh:
	P = []; N = []; U = []; U2 = []; C = []; far = far_; r.seed = 900 + v * 7 + (50 if tall else 0)
	if tall: cypress_fine(v)
	else: olive(v)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_COLOR] = C
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var s := SurfaceTool.new(); s.create_from(m, 0); s.index(); s.optimize_indices_for_cache(); print("tree ", "tall" if tall else "round", v, " far" if far_ else "", ": ", P.size() / 3); return s.commit()
