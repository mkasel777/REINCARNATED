# Grows the clipped hedges: a sculpted heart made of cushions, stems at the foot, and real sprays of leaves drooping over it.
# Godot --headless --path . -s tools/hedge_build.gd      -> world/paint/hedge_<place>.res (heart, stems), hedge_<place>.dat (sprays), spray0/1.res
extends SceneTree
const OUT := "res://world/paint/"
const HW := 0.20       # half width of the heart before the cushions
const FOOT := 0.20     # clear stems below this
const THICK := 104.0    # sprays on a square metre
var r := RandomNumberGenerator.new()
var P := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); var L := PackedVector2Array(); var X := PackedInt32Array()
# the hedge being grown
var mid: Vector3; var along: Vector3; var side: Vector3; var half: float; var tall: float; var flat_s: float; var arc: float
var pads := []; var pads_at := {}; var every := []; var lit: Image

func _initialize() -> void:
	for far in 2: ResourceSaver.save(_spray(far == 1), OUT + "spray%d.res" % far, ResourceSaver.FLAG_COMPRESS)
	for part: String in ["isl_maze", "isl_park"]:
		var began := Time.get_ticks_msec(); r.seed = hash(part)
		var node: Node = load("res://world/zones/%s.scn" % part).instantiate()
		P.clear(); N.clear(); C.clear(); U.clear(); L.clear(); X.clear()
		var lots := {}; var blocks := []
		for q: MeshInstance3D in node.find_children("hedge_*", "MeshInstance3D", true, false):
			var a := q.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var l: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			lit = (q.mesh.surface_get_material(0).get_shader_parameter("lm") as Texture2D).get_image(); if lit.is_compressed(): lit.decompress()
			var b := {}
			for i in range(0, ix.size(), 6):
				var k := [ix[i], ix[i + 1], ix[i + 2]]; var f := {"o": v[k[0]], "a": v[k[1]] - v[k[0]], "b": v[k[2]] - v[k[0]], "lo": l[k[0]], "la": l[k[1]] - l[k[0]], "lb": l[k[2]] - l[k[0]], "n": n[k[0]]}
				if n[k[0]].y > 0.9 and v[k[0]].y < 0.1: b = {"faces": []}; blocks.append(b)      # the underside opens each block
				elif n[k[0]].y > 0.9:
					var c := [v[ix[i]], v[ix[i + 1]], v[ix[i + 2]], v[ix[i + 3]], v[ix[i + 4]], v[ix[i + 5]]]; var m := Vector3.ZERO; var u := []
					for p: Vector3 in c: if not u.any(func(e: Vector3) -> bool: return e.distance_to(p) < 0.01): u.append(p); m += p
					m /= u.size(); var e1: Vector3 = u[1] - u[0]; var e2: Vector3 = u[2] - u[0]; var e3: Vector3 = u[3] - u[0]; var e := [e1, e2, e3]; e.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.length() < y.length())
					b.along = e[1].normalized(); b.half = e[1].length() * 0.5; b.mid = Vector3(m.x, 0, m.z); b.tall = m.y; b.faces.append(f)
				else: b.faces.append(f)
		every = blocks
		for b: Dictionary in blocks: _grow(b, blocks, lots)
		var m := ArrayMesh.new(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = L; a[Mesh.ARRAY_INDEX] = X
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); ResourceSaver.save(m, OUT + "hedge_%s.res" % part, ResourceSaver.FLAG_COMPRESS)
		var all := []; var many := 0
		for k: Vector3i in lots:
			var s: Array = lots[k]; for i in range(s.size() - 1, 0, -1): var j := r.randi_range(0, i); var t: PackedFloat32Array = s[i]; s[i] = s[j]; s[j] = t      # any first part of them covers evenly
			var flat := PackedFloat32Array(); for t: PackedFloat32Array in s: flat.append_array(t)
			all.append(flat); many += s.size()
		var f := FileAccess.open(OUT + "hedge_%s.dat" % part, FileAccess.WRITE); f.store_var(all); f.close()
		print("HEDGE ", part, " blocks ", blocks.size(), " heart ", X.size() / 3, " sprays ", many, " lots ", all.size(), " s ", (Time.get_ticks_msec() - began) / 1000.0); node.free()
	quit()

func _light(b: Dictionary, at: Vector3, n: Vector3) -> Vector2:      # where the baked light for this spot lies
	var u := _on(b, at, n); var best := _seen(u)
	for e: Dictionary in every:      # blocks that overlap share a face, and one of the two was baked black there: take the lit one
		if e == b or absf((at - e.mid).dot(e.along)) > e.half + 0.25 or absf((at - e.mid).dot(e.along.cross(Vector3.UP))) > 0.75: continue
		if not e.faces.any(func(f: Dictionary) -> bool: return f.n.dot(n) > 0.75): continue
		var w := _on(e, at, n); var g := _seen(w)
		if g > best: best = g; u = w
	return u
func _seen(u: Vector2) -> float: var c := lit.get_pixel(clampi(int(u.x * lit.get_width()), 0, lit.get_width() - 1), clampi(int((1.0 - u.y) * lit.get_height()), 0, lit.get_height() - 1)); return c.r + c.g + c.b
func _on(b: Dictionary, at: Vector3, n: Vector3) -> Vector2:
	var best := -9.0; var f: Dictionary
	for e: Dictionary in b.faces: if e.n.dot(n) > best: best = e.n.dot(n); f = e
	var d: Vector3 = at - f.o; var aa: float = f.a.dot(f.a); var bb: float = f.b.dot(f.b); var ab: float = f.a.dot(f.b); var da: float = d.dot(f.a); var db: float = d.dot(f.b); var q := aa * bb - ab * ab
	var x := (da * bb - db * ab) / q; var y := (db * aa - da * ab) / q; var p: Vector3 = f.a * x + f.b * y
	# stay on the face, a hand away from its edges
	var e1: Vector3 = f.a; var e2: Vector3 = f.b
	if absf(e1.normalized().dot(e2.normalized())) > 0.05:      # the first corner is not the square one: work from the right-angled pair
		if absf(e1.normalized().dot((e2 - e1).normalized())) < 0.05: e2 = e2 - e1
		else: e1 = e1 - e2
	var u := clampf(p.dot(e1) / e1.length_squared(), 0.10 / maxf(e1.length(), 0.3), 1.0 - 0.10 / maxf(e1.length(), 0.3)); var w := clampf(p.dot(e2) / e2.length_squared(), 0.10 / maxf(e2.length(), 0.3), 1.0 - 0.10 / maxf(e2.length(), 0.3))
	p = e1 * u + e2 * w; da = p.dot(f.a); db = p.dot(f.b); x = (da * bb - db * ab) / q; y = (db * aa - da * ab) / q
	return f.lo + f.la * x + f.lb * y

# The plain loaf: s runs up one side, over the top and down the other, t along it.
func _loaf(s: float, t: float) -> Array:
	var end := clampf((half - absf(t)) / 0.34, 0.0, 1.0); var hw := HW * maxf(sqrt(1.0 - pow(1.0 - end, 2.0)), 0.02); var y: float; var x: float; var n: Vector3
	if s < flat_s: y = FOOT + s; x = -hw; n = -side
	elif s > arc - flat_s: y = FOOT + arc - s; x = hw; n = side
	else: var a := (s - flat_s) / HW; x = -cos(a) * hw; y = FOOT + flat_s + sin(a) * HW; n = -side * cos(a) + Vector3.UP * sin(a)
	y -= 0.22 * (1.0 - sqrt(1.0 - pow(1.0 - end, 2.0))) * smoothstep(tall * 0.4, tall, y); y += 0.05 * sin(t * 0.9 + mid.x) * smoothstep(0.5, tall, y)
	n = (n + along * signf(t) * pow(1.0 - end, 2.0) * 1.6).normalized()
	return [mid + along * t + side * x + Vector3.UP * y, n]
func _swell(s: float, t: float) -> Vector2:      # how far the cushions push out here, and whose cushion it is
	var best := 0.0; var who := -1; var c := Vector2i(floori(t), floori(s))
	for i in range(-1, 2): for j in range(-1, 2):
		for k: int in pads_at.get(c + Vector2i(i, j), []):
			var p: Dictionary = pads[k]; var d := Vector2((t - p.t) / p.rt, (s - p.s) / p.rs); var q := d.length_squared()
			if q < 1.0: var h: float = p.amp * sqrt(1.0 - q); if h > best: best = h; who = k
	var low := minf(s, arc - s); return Vector2(best * smoothstep(-0.25, 0.9, low), who)
func _skin(s: float, t: float) -> Vector3: var l := _loaf(s, t); return l[0] + l[1] * _swell(s, t).x

func _grow(b: Dictionary, blocks: Array, lots: Dictionary) -> void:
	mid = b.mid; along = b.along; side = along.cross(Vector3.UP).normalized(); half = b.half + 0.02; tall = b.tall; flat_s = tall - 0.14 - HW - FOOT; arc = 2.0 * flat_s + PI * HW; pads.clear(); pads_at.clear()
	var row := 0; var s := 0.18
	while s < arc:
		var t := -half + (0.45 if row % 2 else 0.0) + r.randf_range(-0.1, 0.1)
		while t < half + 0.3:
			var big := r.randf(); var p := {"t": t + r.randf_range(-0.16, 0.16), "s": s + r.randf_range(-0.17, 0.17), "rt": lerpf(0.42, 0.95, big), "rs": lerpf(0.38, 0.74, big), "amp": lerpf(0.16, 0.46, big) * r.randf_range(0.85, 1.15), "own": r.randf()}
			var c := Vector2i(floori(p.t), floori(p.s)); if not pads_at.has(c): pads_at[c] = []
			pads_at[c].append(pads.size()); pads.append(p); t += r.randf_range(0.72, 1.05)
		s += 0.62; row += 1
	# the heart
	var nt := ceili(half * 2.0 / 0.17); var ns := ceili(arc / 0.15); var o := P.size()
	for i in nt + 1:
		var t := lerpf(-half, half, float(i) / nt)
		for j in ns + 1:
			var q := arc * j / ns; var l := _loaf(q, t); var w := _swell(q, t); var at: Vector3 = l[0] + l[1] * (w.x - 0.05); var e := 0.05
			var n := (_skin(q + e, t) - _skin(q - e, t)).cross(_skin(q, minf(t + e, half)) - _skin(q, maxf(t - e, -half))).normalized(); if n.dot(l[1]) < 0.0: n = -n
			if n.length() < 0.5: n = l[1]
			P.append(at); N.append(n); U.append(Vector2(t + mid.x, q + mid.z)); L.append(_light(b, l[0], l[1])); C.append(Color(_tone(w, at, l), 0.0, 0.0))
	for i in nt: for j in ns: var k := o + i * (ns + 1) + j; X.append_array([k, k + 1, k + ns + 2, k, k + ns + 2, k + ns + 1])
	for i in nt: var k := o + i * (ns + 1); X.append_array([k, k + ns + 1, k + ns, k + ns, k + ns + 1, k + ns + 1 + ns])      # closed below
	# stems
	var t := -half + 0.2
	while t < half - 0.1:
		var foot := mid + along * t + side * r.randf_range(-0.10, 0.10); var lit := _light(b, foot + Vector3.UP * 0.3 - side * 0.3, -side)
		for k in r.randi_range(2, 3): _stem(foot, foot + along * r.randf_range(-0.26, 0.26) + side * r.randf_range(-0.16, 0.16) + Vector3.UP * r.randf_range(0.42, 0.6), r.randf_range(0.008, 0.016), lit)
		t += r.randf_range(0.34, 0.62)
	# earth heaped along the foot
	var no := P.size(); var nu := ceili(half * 2.0 / 0.25)
	for i in nu + 1:
		var g := lerpf(-half - 0.06, half + 0.06, float(i) / nu); var end := smoothstep(0.0, 0.3, half + 0.06 - absf(g)); var wide := 0.44 + 0.05 * sin(g * 5.0 + mid.x) + 0.03 * sin(g * 13.0)
		for j in 7:
			var x := (j / 3.0 - 1.0); var h := (1.0 - x * x) * 0.09 * end - 0.012; var sd := -side if x < 0.0 else side; var at := mid + along * g + side * x * wide + Vector3.UP * h
			P.append(at); N.append((Vector3.UP + side * x * 0.5).normalized()); C.append(Color(absf(x), 0.5, 0.0)); U.append(Vector2(g + mid.x, x * wide + mid.z)); L.append(_light(b, mid + along * clampf(g, -half, half) + sd * 0.4 + Vector3.UP * 0.2, sd))
	for i in nu: for j in 6: var k := no + i * 7 + j; X.append_array([k, k + 1, k + 8, k, k + 8, k + 7])
	# the sprays
	var due := 0.0      # evenly over the real, bulging surface
	for i in nt: for j in ns:
		var c0 := o + i * (ns + 1) + j; due += THICK * 0.5 * ((P[c0 + 1] - P[c0]).cross(P[c0 + ns + 2] - P[c0]).length() + (P[c0 + ns + 2] - P[c0]).cross(P[c0 + ns + 1] - P[c0]).length())
		while due > 0.0:
			due -= r.randf_range(0.6, 1.4)
			var pt := lerpf(-half, half, (i + r.randf()) / nt); var ps := arc * (j + r.randf()) / ns; var w := _swell(ps, pt); if w.y < 0.0: continue
			var p: Dictionary = pads[int(w.y)]
			var l := _loaf(ps, pt); var at: Vector3 = l[0] + l[1] * (w.x - 0.045)
			if blocks.any(func(e: Dictionary) -> bool: return e != b and absf((at - e.mid).dot(e.along)) < e.half - 0.12 and absf((at - e.mid).dot(e.along.cross(Vector3.UP))) < 0.30 and at.y < e.tall - 0.12): continue
			var e := 0.06; var n := (_skin(ps + e, pt) - _skin(ps - e, pt)).cross(_skin(ps, minf(pt + e, half)) - _skin(ps, maxf(pt - e, -half))).normalized(); if n.dot(l[1]) < 0.0: n = -n
			n = (n + l[1] * 0.5).normalized(); if n.length() < 0.5: n = l[1]
			# they spring from the cushion's crown and fall over its edge
			var hub := _loaf(clampf(p.s + (0.35 * p.rs if p.s < arc * 0.5 else -0.35 * p.rs) * (1.0 if minf(p.s, arc - p.s) < flat_s else 0.0), 0.0, arc), clampf(p.t, -half, half)); var go: Vector3 = (at - hub[0]).normalized() * 0.8 + Vector3.DOWN * 0.75 * (1.0 - 0.6 * maxf(n.y, 0.0)) + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.42
			go = go - n * go.dot(n); go = go.normalized() if go.length() > 0.05 else along
			var long: float = r.randf_range(0.19, 0.33) * (0.85 + 0.2 * p.rt); var lift := r.randf_range(0.16, 0.50); var under := r.randf() < 0.42; var tone := _tone(w, at, l) + r.randfn() * 0.09
			if under: tone = tone * 0.62 - 0.04; at -= n * 0.05; lift *= 0.55; long *= 1.12      # the layer behind: deeper in, darker
			if l[1].y > 0.5 and not under and r.randf() < 0.05: go = (Vector3.UP + along * r.randfn() * 0.3 + side * r.randfn() * 0.3).normalized(); n = (side * r.randf_range(-1, 1) + along * r.randf_range(-1, 1)).normalized(); n = (n - go * n.dot(go)).normalized(); long *= r.randf_range(0.7, 1.0); lift = 0.0; tone += 0.22      # new shoots the shears have missed
			var y := (go * cos(lift) + n * sin(lift)).normalized(); var z := (n * cos(lift) - go * sin(lift)).normalized(); var x := y.cross(z).normalized(); var g: float = long * r.randf_range(0.85, 1.15) * (1.0 if r.randf() < 0.5 else -1.0); var u := _light(b, l[0], l[1])
			at -= y * long * 0.32
			var lot := Vector3i(floori(at.x / 4.0), 0, floori(at.z / 4.0)); if not lots.has(lot): lots[lot] = []
			lots[lot].append(PackedFloat32Array([x.x * g, y.x * long, z.x * long, at.x, x.y * g, y.y * long, z.y * long, at.y, x.z * g, y.z * long, z.z * long, at.z, u.x, u.y, clampf(tone, 0.0, 1.0), r.randf()]))

func _tone(w: Vector2, at: Vector3, l: Array) -> float:      # light on the big shapes: crown of each cushion bright, its underside and the gaps deep
	if w.y < 0.0: return 0.05
	var p: Dictionary = pads[int(w.y)]; var c := _loaf(clampf(p.s, 0.0, arc), clampf(p.t, -half, half)); var up: float = (at.y - c[0].y) / p.rs; var full: float = w.x / p.amp
	return clampf(-0.16 + 0.34 * smoothstep(0.25, 0.95, full) + 0.52 * smoothstep(-0.75, 0.85, up) + 0.16 * maxf(l[1].y, 0.0) + 0.22 * (p.own - 0.5) + 0.14 * smoothstep(0.2, tall, at.y), 0.0, 1.0)

func _stem(a: Vector3, z: Vector3, w: float, lit: Vector2) -> void:
	var o := P.size(); var d := (z - a).normalized(); var x := d.cross(Vector3(0.3, 0.1, 1.0)).normalized(); var y := d.cross(x)
	for i in 3: for j in 5: var g := TAU * j / 5.0; var n := x * cos(g) + y * sin(g); P.append(a.lerp(z, i / 2.0) + n * w * (1.35 - 0.35 * i) + x * 0.03 * sin(i * 1.6)); N.append(n); C.append(Color(0.3 + 0.0, 1.0, 0.0)); U.append(Vector2(j / 5.0, i * 0.3)); L.append(lit)
	for i in 2: for j in 5: var k := o + i * 5 + j; var q := o + i * 5 + (j + 1) % 5; X.append_array([k, q, q + 5, k, q + 5, k + 5])

# One spray, one metre long: a stem that arches over, leaves in uneven pairs, each folded along its middle. uv: across (fold), along; colour: r its own number, g how far along the spray
func _spray(far: bool) -> ArrayMesh:
	var q := RandomNumberGenerator.new(); q.seed = 5; var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedColorArray()
	var way := func(t: float) -> Vector3: return Vector3(0.05 * sin(t * 3.0), t * 0.80, 0.30 * sin(t * 2.2) - 0.20 * t * t)
	var tri := func(p: Array, w: Array, k: Color) -> void:
		var f: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		if f.z < 0.0: f = -f
		for i in 3: v.append(p[i]); n.append(f); u.append(w[i]); c.append(k)
	var pairs := 5 if not far else 4
	if not far: for i in 3: var a: Vector3 = way.call(i / 3.0); var b: Vector3 = way.call((i + 1) / 3.0); var x := Vector3(0.011, 0, 0); tri.call([a - x, a + x, b], [Vector2(0.5, -1), Vector2(0.5, -1), Vector2(0.5, -1)], Color(0.5, i / 3.0, 0))
	for i in pairs * 2 + 1:
		var last := i == pairs * 2; var t := 0.96 if last else 0.14 + 0.80 * (floorf(i / 2.0) + 0.38 * (i % 2)) / pairs; var o: Vector3 = way.call(t); var on: Vector3 = (way.call(t + 0.03) - way.call(t - 0.03)).normalized(); var s := 0.0 if last else (1.0 if i % 2 else -1.0)
		var d := (on * (1.0 if last else 0.72) + Vector3(s * 0.80, 0, 0) + Vector3(q.randf_range(-0.12, 0.12), 0, q.randf_range(-0.16, 0.10))).normalized(); var up := (Vector3(s * 0.20, 0, 1) + Vector3(q.randf_range(-0.2, 0.2), q.randf_range(-0.2, 0.2), 0)).normalized(); var x := d.cross(up).normalized(); up = x.cross(d).normalized()
		var g := (0.27 if last else 0.285 * (1.0 - 0.28 * absf(t - 0.45) * 1.6)) * q.randf_range(0.9, 1.12) * (1.22 if far else 1.0); var wd := g * 0.27; var k := Color(q.randf(), t, 0); var tip := o + d * g - up * g * 0.16; var hi := o + d * g * 0.5 - up * wd * 0.10
		for h: float in [-1.0, 1.0]:
			var m := 0.0 if h < 0.0 else 1.0
			if far: tri.call([o, o + d * g * 0.46 + x * h * wd + up * wd * 0.35, tip], [Vector2(0.5, 0), Vector2(m, 0.46), Vector2(0.5, 1)], k)
			else: var e1 := o + d * g * 0.30 + x * h * wd * 0.92 + up * wd * 0.38; var e2 := o + d * g * 0.66 + x * h * wd * 0.80 + up * wd * 0.26 - up * g * 0.05; tri.call([o, e1, hi], [Vector2(0.5, 0), Vector2(m, 0.3), Vector2(0.5, 0.5)], k); tri.call([hi, e1, e2], [Vector2(0.5, 0.5), Vector2(m, 0.3), Vector2(m, 0.66)], k); tri.call([hi, e2, tip], [Vector2(0.5, 0.5), Vector2(m, 0.66), Vector2(0.5, 1)], k)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_COLOR] = c; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); print("SPRAY ", v.size() / 3); return m
