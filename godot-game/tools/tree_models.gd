# Three ways to draw a tree. Each: three round trees and two tall narrow ones. Trunk foot at 0, crown about 1 across from the middle, stem about 1.6 high
# (tall ones: 1 high). Corner data: UV = place on the brush stroke (-1..1) or corner of a facet, UV2 = (own number, kind: 0 facet, 1 stroke, 2 bark), colour r = depth in the crown (0 inside, 1 outside).
extends RefCounted
var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var U2 := PackedVector2Array(); var C := PackedColorArray()
var r := RandomNumberGenerator.new()
func _add(p: Vector3, n: Vector3, u: Vector2, id: float, kind: float, d: float) -> void: P.append(p); N.append(n); U.append(u); U2.append(Vector2(id, kind)); C.append(Color(clampf(d, 0, 1), 0, 0))
func facet(a: Vector3, b: Vector3, c: Vector3, mid: Vector3, d: float, kind := 0.0) -> void:
	var n := (b - a).cross(c - a).normalized(); if n.dot((a + b + c) / 3.0 - mid) < 0: n = -n
	var id := r.randf(); _add(a, n, Vector2(1, 0), id, kind, d); _add(b, n, Vector2(0, 1), id, kind, d); _add(c, n, Vector2(0, 0), id, kind, d)
func stroke(p: Vector3, along: Vector3, n: Vector3, L: float, w: float, d: float, bend := 0.0) -> void:      # one brush mark; bends down towards its end
	along = along.normalized(); var s := along.cross(n).normalized() * w / 2; var id := r.randf(); var q := []
	for i in 3: var t := i / 2.0; var m := p + along * L * (t - 0.5) - Vector3.UP * bend * t * t * L; q.append([m - s, m + s, t * 2.0 - 1.0])
	for i in 2:
		var a: Array = q[i]; var b: Array = q[i + 1]
		for k in [[a, 0], [a, 1], [b, 1], [a, 0], [b, 1], [b, 0]]: _add(k[0][k[1]], n, Vector2(k[0][2], k[1] * 2.0 - 1.0), id, 1.0, d)
func limb(line: Array, w0: float, w1: float, seg := 6) -> void:      # bark, flat-sided, a little knotted
	var last := []
	for i in line.size():
		var t := float(i) / (line.size() - 1); var way: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized(); var x := way.cross(Vector3(0.3, 0.1, 1)).normalized(); var y := way.cross(x); var ring := []
		for k in seg: var a := TAU * k / seg + t * 1.4; ring.append(line[i] + (x * cos(a) + y * sin(a)) * lerpf(w0, w1, t) * r.randf_range(0.80, 1.22) * (1.7 if i == 0 and k % 2 == 0 and w0 > 0.08 else 1.0))
		if i:
			for k in seg: var m: Vector3 = (line[i - 1] + line[i]) / 2; facet(last[k], last[(k + 1) % seg], ring[k], m, 0.6, 2.0); facet(last[(k + 1) % seg], ring[(k + 1) % seg], ring[k], m, 0.6, 2.0)
		last = ring
func lump(c: Vector3, R: Vector3, d0: float, d1: float, rough := 0.16, flat_ := 0.55) -> void:      # a cut block of leaves
	var ico := IcosahedronPoints(); var ps := []; for p: Vector3 in ico[0]: var k := r.randf_range(1.0 - rough, 1.0 + rough); ps.append(c + Vector3(p.x, p.y * (flat_ if p.y < 0 else 1.0), p.z) * R * k)
	for f in ico[1]: var m: Vector3 = (ps[f[0]] + ps[f[1]] + ps[f[2]]) / 3; facet(ps[f[0]], ps[f[1]], ps[f[2]], c, lerpf(d0, d1, clampf(0.5 + 0.5 * (m.y - c.y) / R.y, 0, 1)))
static var _ico := []
static func IcosahedronPoints() -> Array:
	if _ico: return _ico
	var g := (1.0 + sqrt(5.0)) / 2; var v := []; for p: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]: v.append(p.normalized())
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]; var mid := {}; var out := []
	for t in f:
		var m := []
		for e in [[0, 1], [1, 2], [2, 0]]:
			var k := Vector2i(mini(t[e[0]], t[e[1]]), maxi(t[e[0]], t[e[1]]))
			if not mid.has(k): mid[k] = v.size(); v.append(((v[k.x] + v[k.y]) / 2).normalized())
			m.append(mid[k])
		out.append_array([[t[0], m[0], m[2]], [t[1], m[1], m[0]], [t[2], m[2], m[1]], m])
	_ico = [v, out]; return _ico
func dir(a: float, y := 0.0) -> Vector3: return Vector3(cos(a), y, sin(a))
func bent(a: Vector3, b: Vector3, side: Vector3, n := 4) -> Array: return range(n + 1).map(func(i: int) -> Vector3: return a.lerp(b, float(i) / n) + side * sin(float(i) / n * PI))

# ---- 1 CARVED: crowns cut from a few big blocks, like the statue's rock; flat planes, crisp light edges ----
func carved(v: int) -> void:
	var top := Vector3(r.randf_range(-0.12, 0.12), 1.35, r.randf_range(-0.12, 0.12)); limb(bent(Vector3.ZERO, top, dir(v * 2.0) * 0.10, 5), 0.085, 0.050, 6)
	lump(Vector3(0, 1.86, 0), Vector3(0.62, 0.52, 0.62), 0.15, 0.95)
	var n := 5 + v % 2
	for i in n:
		var a := TAU * i / n + v + r.randf_range(-0.25, 0.25); var q := r.randf_range(0.46, 0.66); var y := 1.50 + 0.30 * (i % 2) + r.randf_range(-0.06, 0.10); var R := r.randf_range(0.34, 0.48); var c := dir(a) * q + Vector3.UP * y
		limb(bent(top - Vector3.UP * 0.25, c, Vector3.DOWN * 0.06, 2), 0.045, 0.02, 5); lump(c, Vector3(R, R * 0.80, R), 0.05, 0.85)
	for i in 3: var a := TAU * i / 3 + v * 1.7; lump(dir(a) * 0.30 + Vector3.UP * r.randf_range(2.16, 2.30), Vector3.ONE * r.randf_range(0.24, 0.34), 0.35, 1.0)
	for i in 16: var a := r.randf() * TAU; var e := r.randf_range(-0.3, 1.0); var p := Vector3(0, 1.82, 0) + dir(a, e * 0.7).normalized() * Vector3(1.02, 0.78, 1.02); var s := r.randf_range(0.05, 0.10); facet(p + Vector3(0, s, 0), p + dir(a + 1.5) * s, p + dir(a) * s * 0.9 - Vector3(0, s * 0.5, 0), Vector3(0, 1.8, 0), 0.9)      # chips flying off
func carved_tall(v: int) -> void:
	limb([Vector3.ZERO, Vector3(0, 0.12, 0)], 0.022, 0.018, 6); var last := []; var rows := 15; var seg := 9
	for j in rows + 1:
		var t := float(j) / rows; var w := 0.105 * pow(sin(PI * minf(1.0, 0.10 + t * 0.90)), 0.75) * (1.10 if j % 2 else 0.90) + 0.004; var ring := []
		for k in seg: var a := TAU * (k + 0.5 * (j % 2)) / seg + v + t * 1.1; ring.append(dir(a) * w * r.randf_range(0.88, 1.14) + Vector3.UP * (0.07 + t * 0.93 + r.randf_range(-0.014, 0.014)))
		if j: for k in seg: var c := Vector3(0, 0.07 + t * 0.93, 0); facet(last[k], last[(k + 1) % seg], ring[k], c, 0.25 + 0.5 * t); facet(last[(k + 1) % seg], ring[(k + 1) % seg], ring[k], c, 0.35 + 0.5 * t)
		last = ring

# ---- 2 PARASOL: Mediterranean pine; bare forked trunk, flat shelves of leaves with sky between ----
func shelf(c: Vector3, R: float, h: float, marks: int) -> void:
	lump(c, Vector3(R * 0.86, h * 0.8, R * 0.86), 0.0, 0.50, 0.10, 0.25)
	for i in marks:
		var a := i * 2.39996 + r.randf_range(-0.2, 0.2); var q := sqrt((i + 0.5) / marks); var up_ := sqrt(maxf(0.0, 1.0 - q * q)); var p := c + dir(a) * R * q * r.randf_range(0.93, 1.08) + Vector3.UP * h * (up_ * 0.95 + r.randf_range(-0.05, 0.10)); var n := (dir(a) * q * 0.7 + Vector3.UP * (0.45 + up_)).normalized()
		var along := dir(a + PI / 2 + r.randf_range(-0.5, 0.5)); stroke(p, along, n if q < 0.82 else (dir(a) + Vector3.UP * 0.35).normalized(), r.randf_range(0.22, 0.36) * (0.7 + R * 0.5), r.randf_range(0.09, 0.14), 0.45 + 0.5 * up_ + r.randf_range(-0.12, 0.12), 0.10)
	for i in int(marks * 0.5): var a := r.randf() * TAU; stroke(c + dir(a) * R * r.randf_range(0.80, 0.98) - Vector3.UP * h * r.randf_range(0.02, 0.22), dir(a + PI / 2), (dir(a) - Vector3.UP * 0.2).normalized(), r.randf_range(0.18, 0.30), 0.09, 0.12, 0.05)
func parasol(v: int) -> void:
	var lean := dir(v * 2.1 + 0.6) * r.randf_range(0.12, 0.26); var fork := lean * 0.6 + Vector3.UP * 1.02; limb(bent(Vector3.ZERO, fork, -lean * 0.35, 5), 0.080, 0.055, 7)
	var pads := [[0.0, 0.06, 2.14, 0.74, 0.27], [0.4, 0.70, 1.80, 0.46, 0.19], [2.5, 0.66, 1.64, 0.50, 0.19], [4.3, 0.74, 1.92, 0.42, 0.18]]; if v != 1: pads.append([5.4, 0.48, 1.46, 0.36, 0.15])
	for q in pads:
		var c: Vector3 = lean + dir(q[0] + v * 1.3) * q[1] + Vector3.UP * (q[2] + r.randf_range(-0.06, 0.06)); var mid := fork.lerp(c, 0.55) + Vector3(0, -0.10, 0); limb([fork - Vector3.UP * 0.03, mid, c + Vector3.DOWN * 0.02], 0.052, 0.022, 5)
		for i in 3: var a: float = q[0] + TAU * i / 3; limb([mid, c + dir(a) * q[3] * 0.55 + Vector3.DOWN * 0.03], 0.020, 0.008, 4)
		shelf(c, q[3], q[4], int(26 + 60 * q[3]))
func parasol_tall(v: int) -> void:      # a slim flame of upward strokes round a dark core
	limb([Vector3.ZERO, Vector3(0, 0.16, 0)], 0.020, 0.016, 6)
	for j in 6: var t := j / 5.0; lump(Vector3(sin(j * 1.8 + v) * 0.010, 0.15 + t * 0.66, cos(j * 1.8 + v) * 0.010), Vector3(0.070, 0.13, 0.070) * lerpf(1.0, 0.45, t * t), 0.0, 0.35, 0.08, 1.0)
	for i in 230:
		var t := (i + 0.5) / 230; var a := i * 2.39996 + v; var w := 0.092 * pow(sin(PI * minf(1.0, 0.16 + t * 0.82)), 0.8); var o := dir(a); stroke(o * w + Vector3.UP * (0.08 + t * 0.86), Vector3.UP + dir(a + PI / 2) * r.randf_range(0.1, 0.5) - o * 0.10, o, r.randf_range(0.055, 0.095), r.randf_range(0.018, 0.028), 0.30 + 0.60 * r.randf())
	stroke(Vector3(0, 0.95, 0), Vector3.UP, Vector3.RIGHT, 0.12, 0.022, 0.9); stroke(Vector3(0, 0.95, 0), Vector3.UP, Vector3.BACK, 0.12, 0.022, 0.9)

# ---- 3 LOOSE: old olive; twisted open branches, separate broad brush marks, sky showing through ----
func loose(v: int) -> void:
	var foot := Vector3.UP * 0.62 + dir(v * 1.9) * 0.10; limb(bent(Vector3.ZERO, foot, dir(v * 1.9 + 2.0) * 0.07, 3), 0.118, 0.078, 7); var ends := []
	for i in 4:
		var a := TAU * i / 4 + v * 0.7 + r.randf_range(-0.3, 0.3); var e := foot + dir(a) * r.randf_range(0.34, 0.50) + Vector3.UP * r.randf_range(0.62, 0.95); limb(bent(foot - Vector3.UP * 0.06, e, dir(a + 1.6) * r.randf_range(-0.12, 0.12) + Vector3.DOWN * 0.05, 4), 0.068, 0.034, 6)
		for k in 4: var b := a + (k - 1.5) * 0.62; var g := e + dir(b) * r.randf_range(0.20, 0.46) + Vector3.UP * r.randf_range(-0.10, 0.55); limb(bent(e, g, Vector3.UP * 0.05, 2), 0.026, 0.009, 4); ends.append(g)
	for i in 3: ends.append(Vector3(r.randf_range(-0.2, 0.2), r.randf_range(1.95, 2.25), r.randf_range(-0.2, 0.2)))
	var heart := Vector3(0, 1.72, 0)
	for g: Vector3 in ends:
		var o := (g - heart).normalized()
		for i in 24:
			var j := Vector3(r.randfn(0, 1), r.randfn(0, 0.72), r.randfn(0, 1)) * 0.125; var p := g + j; var n := (o * 0.5 + j.normalized() * 0.7 + Vector3.UP * 0.25).normalized(); var way := (o * 0.5 + dir(r.randf() * TAU, r.randf_range(-0.2, 0.7))).normalized(); if absf(way.dot(n)) > 0.9: way = way.cross(Vector3.UP + n * 0.1)
			stroke(p, way - n * way.dot(n), n, r.randf_range(0.15, 0.30), r.randf_range(0.055, 0.105), 0.40 + 0.5 * clampf((p - heart).length() * 0.9 - 0.2 + j.y * 1.5, -0.3, 1.0), 0.16)
func loose_tall(v: int) -> void:
	limb(bent(Vector3.ZERO, Vector3(0, 0.88, 0), dir(v * 2.0) * 0.012, 5), 0.024, 0.005, 6)
	for i in 14: var t := i / 13.0; var a := i * 2.4 + v; var w := 0.075 * sin(PI * (0.2 + t * 0.75)); limb([Vector3.UP * (0.12 + t * 0.66), dir(a) * w + Vector3.UP * (0.20 + t * 0.70)], 0.006, 0.002, 4)
	for i in 170:
		var t := (i + 0.5) / 170; var a := i * 2.39996 + v + r.randf(); var k := r.randf_range(0.45, 1.1); var w := 0.098 * k * pow(sin(PI * minf(1.0, 0.20 + t * 0.78)), 0.8); var o := dir(a); stroke(o * w + Vector3.UP * (0.15 + t * 0.82), Vector3.UP + o * 0.45 + dir(a + 1.57) * r.randf_range(-0.5, 0.5), (o + Vector3.UP * 0.2).normalized(), r.randf_range(0.055, 0.10), r.randf_range(0.018, 0.030), 0.15 + 0.75 * k * r.randf_range(0.7, 1.0))

func make(style: int, tall: bool, v: int) -> ArrayMesh:
	P = []; N = []; U = []; U2 = []; C = []; r.seed = style * 100 + v * 7 + (50 if tall else 0)
	call(["carved", "parasol", "loose"][style - 1] + ("_tall" if tall else ""), v)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_COLOR] = C
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); print("tree ", style, " tall" if tall else " round", v, ": ", P.size() / 3); return m
