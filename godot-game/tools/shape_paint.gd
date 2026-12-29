# Paints foliage the way a painter blocks it in: a few big, middling and small masses, each in three flat tones (shade, body, light).
# Every leaf is there, but it wears the flat tone of the part of the mass it sits on, so from afar one reads shapes and up close leaves. Contrast is
# kept for the borders between tones and masses, and for a few finished leaves where light turns into body.
# Needs a window. Godot --path . -s tools/shape_paint.gd -- <folder for pictures to look at>      Writes world/paint/drapes.res (ivy) and paint_src/bushes.png (its first four shapes)
extends SceneTree
const IVY := [Vector2(0, 0), Vector2(0.20, -0.12), Vector2(0.44, -0.06), Vector2(0.40, 0.14), Vector2(0.60, 0.40), Vector2(0.33, 0.46), Vector2(0.20, 0.72), Vector2(0, 1.06)]
const OVAL := [Vector2(0, 0), Vector2(0.17, 0.16), Vector2(0.27, 0.40), Vector2(0.22, 0.68), Vector2(0, 1.10)]
var r := RandomNumberGenerator.new()
var n: Node2D
var form: Array = IVY

func _initialize() -> void:
	var to := OS.get_cmdline_user_args()[0]
	var a := await _shoot(Vector2i(4096, 2048), _drapes)
	a.save_png(to + "/drapes.png")
	a.generate_mipmaps()
	a.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB)
	ResourceSaver.save(ImageTexture.create_from_image(a), "res://world/paint/drapes.res", ResourceSaver.FLAG_COMPRESS)
	await _hedge(to)
	var b := await _shoot(Vector2i(2048, 1024), _bushes)
	var old := Image.load_from_file(ProjectSettings.globalize_path("res://paint_src/bushes.png"))
	old.convert(Image.FORMAT_RGBA8)
	old.blit_rect(b, Rect2i(0, 0, 2048, 512), Vector2i.ZERO)
	old.blit_rect(b, Rect2i(1024, 512, 1024, 512), Vector2i(1024, 512))      # fern and grass
	old.save_png(ProjectSettings.globalize_path("res://paint_src/bushes.png"))
	b.save_png(to + "/bushes.png")
	print("SHAPES done")
	quit()

func _shoot(size: Vector2i, what: Callable, raw := false) -> Image:
	var v := SubViewport.new()
	v.size = size
	v.transparent_bg = true
	v.msaa_2d = Viewport.MSAA_DISABLED if raw else Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	n = Node2D.new()
	n.draw.connect(what)
	v.add_child(n)
	root.add_child(v)
	for i in 4: await process_frame
	var img := v.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if not raw: img.fix_alpha_edges()
	v.queue_free()
	return img

# ---------- strokes ----------
func _leaf(at: Vector2, way: Vector2, size: float, c: Color, fine := 0.0) -> void:      # fine: 0 a flat dab in the shape of a leaf, 1 a finished leaf
	var slim := r.randf_range(0.75, 1.0)
	n.draw_set_transform(at, way.angle() - PI / 2, Vector2(size * slim, size))
	var all := PackedVector2Array(form)
	var left := PackedVector2Array(form)
	for i in range(form.size() - 2, 0, -1): all.append(Vector2(-form[i].x, form[i].y))
	for i in left.size(): left[i].x = -left[i].x
	n.draw_colored_polygon(all, c)
	if fine > 0.0:
		var ivy := form == IVY
		var warm := c.lerp(Color(0.92, 0.90, 0.52), 0.34 * fine) if ivy else c.lightened(0.28 * fine)
		var cool := c.lerp(Color(0.03, 0.10, 0.13), 0.40 * fine) if ivy else c.darkened(0.16 * fine)
		var right := PackedVector2Array(form)
		n.draw_colored_polygon(left if way.x > 0 else right, cool if ivy else c.darkened(0.16 * fine))      # folded along the middle: one half turned from the light
		if ivy:
			var lit := right if way.x > 0 else left
			var inner := PackedVector2Array()      # a paler heart on the lit half, as light slides over the bend
			for q in lit: inner.append(Vector2(q.x * 0.62, 0.12 + q.y * 0.66))
			n.draw_colored_polygon(inner, c.lerp(warm, 0.55))
			for g: float in [-1.0, 1.0]:
				n.draw_line(Vector2(0, 0.05), Vector2(0.50 * g, 0.36), warm, 0.030)
				n.draw_line(Vector2(0, 0.30), Vector2(0.24 * g, 0.62), c.lerp(warm, 0.7), 0.022)
				n.draw_line(Vector2(0, 0.05), Vector2(0.34 * g, 0.00), c.lerp(warm, 0.6), 0.020)
			n.draw_polyline(PackedVector2Array([lit[1], lit[2], lit[3], lit[4]]), warm, 0.030)      # light along the upper edge
		n.draw_line(Vector2(0, 0.04), Vector2(0, 0.92), warm, 0.038)
	n.draw_set_transform(Vector2.ZERO)

# One mass, laid with leaves from the bottom up. Which tone a leaf gets depends on how the mass, taken as a smooth round thing, faces the light.
# reach: middle and half size of that round thing. fan: how much leaves spread outwards rather than hang.
func _mass(line: PackedVector2Array, tones: Array, size: float, light: float, fan: float, loose := 0.5) -> void:
	var box := Rect2(line[0], Vector2.ZERO)
	for p in line: box = box.expand(p)
	var c := box.get_center() - Vector2(0, box.size.y * 0.10)
	var half := box.size * Vector2(0.54, 0.70)
	var under := _moved(line, Vector2(0.93, 0.95), Vector2.ZERO)
	if not Geometry2D.triangulate_polygon(under).is_empty(): n.draw_colored_polygon(under, tones[1])
	var wave := FastNoiseLite.new()
	wave.seed = r.randi()
	wave.frequency = 0.55 / size
	var spots := []
	var gap := size * (0.47 if form == IVY else 0.40)
	var y := box.position.y - gap
	while y < box.end.y + gap:
		var x := box.position.x - gap + r.randf() * gap
		while x < box.end.x + gap:
			var p := Vector2(x, y) + Vector2(r.randf_range(-0.3, 0.3), r.randf_range(-0.3, 0.3)) * gap
			var deep_in := Geometry2D.is_point_in_polygon(p, line)
			if deep_in or (r.randf() < loose * 0.35 and Geometry2D.is_point_in_polygon(p.lerp(c, 0.10), line)): spots.append([p, deep_in])
			x += gap
		y += gap * 0.80
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y > b[0].y)
	for q: Array in spots:
		var p: Vector2 = q[0]
		var u := (p - c) / half
		var z := sqrt(maxf(0.0, 1.0 - u.length_squared()))
		var f := Vector3(u.x, u.y, z).normalized().dot(Vector3(-0.46, -0.66, 0.60)) + wave.get_noise_2d(p.x, p.y) * 0.34 + (light - 1.0) * 0.45
		var way := (Vector2(u.x * fan, 1.0 - fan * 0.75 + u.y * fan) + Vector2(r.randf_range(-0.34, 0.34), r.randf_range(-0.10, 0.10)) * (1.5 if form == IVY else 1.0)).normalized()
		var k := 0 if f < 0.04 else 1 if f < 0.40 else 2 if f < 0.74 else 3
		var edge := absf(f - 0.74) < 0.09 and light > 0.6
		var s := size * r.randf_range(0.72, 1.05) * (1.12 if k == 3 else 1.0) * (1.0 if q[1] else 0.80)
		var t: Color = tones[k]
		t = t.lerp(tones[mini(k + 1, 3)], r.randf() * 0.10).lerp(tones[maxi(k - 1, 0)], r.randf() * 0.10)
		if edge and r.randf() < 0.13:
			_leaf(p, way, s * 1.18, tones[0].lerp(tones[1], 0.6), 0.0)
			_leaf(p, way, s * 1.08, tones[4], 1.0)
		else:
			_leaf(p + Vector2(size * 0.05, size * 0.08), way, s, t.lerp(tones[maxi(k - 1, 0)], 0.42 if k > 1 else 0.25) if form != IVY else t.lerp(Color(0.03, 0.075, 0.085), 0.62 if k > 1 else 0.45), 0.0)      # its own thin shade: enough to tell leaves apart up close, too little to be seen from afar
			if form == IVY:
				var dice := r.randf()
				if k >= 2 and dice < 0.045: t = t.lerp(Color(0.60, 0.72, 0.26), 0.55)            # a young leaf
				elif k == 1 and dice < 0.030: t = t.lerp(Color(0.46, 0.24, 0.17), 0.50)          # one that is turning
				_leaf(p, way, s * (1.0 + 0.10 * r.randf()), t, [0.34, 0.58, 0.85, 1.0][k])
			else: _leaf(p, way, s, t, 0.30)

func _moved(line: PackedVector2Array, k: Vector2, by: Vector2) -> PackedVector2Array:
	var mid := Vector2.ZERO
	for p in line: mid += p / line.size()
	var o := PackedVector2Array()
	for p in line: o.append(mid + (p - mid) * k + by)
	return o

# ---------- ivy ----------
const DEEP := [Color(0.085, 0.155, 0.150), Color(0.115, 0.210, 0.175), Color(0.150, 0.270, 0.180)]
func _tones(k: float) -> Array:      # shade is cool, light is warm
	return [Color(0.090, 0.175, 0.165), Color(0.140, 0.260, 0.190).lerp(Color(0.14, 0.25, 0.17), k), Color(0.205, 0.360, 0.185).lerp(Color(0.25, 0.40, 0.18), k), Color(0.430, 0.560, 0.240).lerp(Color(0.52, 0.62, 0.27), k), Color(0.700, 0.760, 0.400)]

func _tongue(x: float, top: float, wide: float, long: float, bend: float) -> PackedVector2Array:      # hangs broad at the top, narrows, ends in a point a little to one side
	var a := []
	var b := []
	var ph := r.randf() * TAU
	for i in 11:
		var t := i / 10.0
		var w := wide * 0.5 * (0.80 + 0.28 * sin(PI * minf(t * 1.5, 1.0))) * pow(1.0 - pow(t, 2.6), 0.8) + 3.0
		var c := x + bend * t * t + sin(ph + t * 5.0) * wide * 0.07
		a.append(Vector2(c - w * (1.0 + 0.16 * sin(ph + t * 9.0)), top + long * t))
		b.append(Vector2(c + w * (1.0 + 0.16 * sin(ph * 1.7 + t * 8.0)), top + long * t))
	b.reverse()
	return PackedVector2Array(a + b)

func _strand(at: Vector2, long: float, bend: float, size: float, c: Color, fine: float) -> void:      # one thin trail: the smallest shapes
	var side := 1.0
	var last := at
	var y := 0.0
	while y < long:
		var t := y / long
		var p := at + Vector2(bend * t * t + sin(y / 70.0 + at.x) * 9.0, y)
		n.draw_line(last, p, Color(0.17, 0.17, 0.10), 4.0)
		var s := size * lerpf(1.0, 0.45, t) * r.randf_range(0.8, 1.15)
		_leaf(p, Vector2(side * r.randf_range(0.5, 1.0), 1).normalized(), s, c.lerp(c.lightened(0.18), t), fine)
		side = -side
		last = p
		y += s * lerpf(0.75, 1.15, t)
	_leaf(last, Vector2(0.1, 1), size * 0.45, c.lightened(0.2), fine)

# plan: [where across, how wide, how long, how light] of each mass, back to front, as shares of the picture
func _drape(o: Vector2, size: Vector2, plan: Array, trails: Array, leaf: float) -> void:
	var top := o.y + size.y * 0.13
	for t: Array in trails: _strand(o + Vector2(size.x * t[0], size.y * 0.25), size.y * (t[1] - 0.25), size.x * t[2], leaf * 0.80, DEEP[2] if t[3] < 0.5 else Color(0.23, 0.38, 0.19), t[3])
	for p: Array in plan:
		var line := _tongue(o.x + size.x * p[0], top, size.x * p[1], size.y * p[2], size.x * p[4])
		var dark := [DEEP[0], DEEP[0].lerp(DEEP[1], 0.5), DEEP[1], DEEP[1], DEEP[1]]
		_mass(_moved(line, Vector2(1.05, 1.02), Vector2(size.x * p[1] * 0.045, size.y * 0.022)), dark, leaf, 0.7, 0.25, 0.3)      # the dark it throws on what lies behind
		_mass(line, _tones(p[3]), leaf, 0.42 + 0.60 * p[3], 0.25)
		for k in 2 + int(p[1] * 9.0):
			var at: Vector2 = line[r.randi_range(5, 15)]
			_strand(at - Vector2(0, size.y * 0.07), size.y * r.randf_range(0.11, 0.24), r.randf_range(-26, 26), leaf * r.randf_range(0.62, 0.85), _tones(p[3])[1 if k % 2 else 2], 0.8)
	# a low bank of leaves rolls over the ledge, in three humps of different size
	var x0: float = plan.map(func(p: Array) -> float: return p[0] - p[1] * 0.46).min()
	var x1: float = plan.map(func(p: Array) -> float: return p[0] + p[1] * 0.46).max()
	for h: Array in [[0.10, 0.12, 0.40, 0.150, 0.042], [0.86, 0.15, 0.45, 0.138, 0.050], [0.29, 0.17, 0.70, 0.120, 0.062], [0.60, 0.24, 0.95, 0.128, 0.078]]:
		var w: float = size.x * (x1 - x0) * h[1]
		_mass(_blob(o + Vector2(size.x * lerpf(x0, x1, h[0]), size.y * h[3]), Vector2(w, size.y * h[4]), 5), _tones(h[2]), leaf * 0.92, 0.70 + 0.35 * h[2], 0.45)

func _drapes() -> void:
	r.seed = 42
	form = IVY
	# two broad curtains, three metres wide: one large mass, one or two middling, a few small, never evenly spaced
	_drape(Vector2(0, 0), Vector2(2048, 1024), [[0.14, 0.16, 0.38, 0.1, -0.02], [0.60, 0.20, 0.52, 0.1, 0.01], [0.88, 0.13, 0.26, 0.3, 0.02], [0.75, 0.21, 0.44, 0.55, 0.02], [0.34, 0.33, 0.76, 1.0, -0.02], [0.52, 0.12, 0.34, 0.5, 0.01]], [[0.08, 0.62, -0.01, 0.6], [0.47, 0.86, 0.01, 0.0], [0.69, 0.80, 0.01, 0.8], [0.93, 0.52, 0.01, 0.3]], 66)
	_drape(Vector2(2048, 0), Vector2(2048, 1024), [[0.32, 0.20, 0.40, 0.1, 0.0], [0.90, 0.14, 0.34, 0.1, 0.02], [0.12, 0.15, 0.30, 0.4, -0.02], [0.46, 0.17, 0.50, 0.6, -0.01], [0.70, 0.30, 0.70, 1.0, 0.03], [0.25, 0.13, 0.52, 0.5, 0.0]], [[0.17, 0.74, 0.0, 0.7], [0.56, 0.88, 0.01, 0.3], [0.86, 0.66, 0.02, 0.6]], 66)
	# four smaller tufts, a metre and a half
	_drape(Vector2(0, 1024), Vector2(1024, 1024), [[0.66, 0.30, 0.46, 0.15, 0.03], [0.24, 0.24, 0.30, 0.4, -0.04], [0.44, 0.40, 0.70, 1.0, 0.0]], [[0.74, 0.76, 0.03, 0.6], [0.20, 0.55, -0.03, 0.4]], 70)
	_drape(Vector2(1024, 1024), Vector2(1024, 1024), [[0.30, 0.30, 0.56, 0.2, -0.03], [0.76, 0.24, 0.28, 0.5, 0.05], [0.56, 0.36, 0.46, 1.0, 0.02]], [[0.36, 0.86, -0.02, 0.7], [0.66, 0.66, 0.03, 0.2]], 70)
	_drape(Vector2(2048, 1024), Vector2(1024, 1024), [[0.50, 0.32, 0.36, 0.1, 0.0], [0.28, 0.30, 0.62, 0.9, -0.04], [0.70, 0.28, 0.40, 0.6, 0.05]], [[0.54, 0.74, 0.0, 0.6], [0.82, 0.60, 0.03, 0.4]], 70)
	_drape(Vector2(3072, 1024), Vector2(1024, 1024), [[0.34, 0.26, 0.30, 0.2, -0.03], [0.62, 0.42, 0.56, 1.0, 0.03], [0.42, 0.17, 0.44, 0.5, 0.0]], [[0.60, 0.84, 0.02, 0.7], [0.26, 0.50, -0.03, 0.5]], 70)

# ---------- fern, grass ----------
# One frond: a long leaf shape, the half towards the light pale, the other in shade; broad leaflets, fewer than in life.
func _frond(o: Vector2) -> void:
	var foot := o + Vector2(256, 506)
	var pt := func(t: float) -> Vector2: return foot + Vector2(sin(t * 2.4) * 10.0, -492.0 * t)
	for lay in 2:
		for g: float in [1.0, -1.0]:
			for i in range(16, -1, -1):
				var t := lerpf(0.10, 0.965, i / 16.0)
				var long := 168.0 * pow(sin(PI * pow(t, 0.62)), 0.85) + 10.0
				var at: Vector2 = pt.call(t)
				var way := Vector2(g, -lerpf(0.34, 0.95, t)).normalized()
				var out := way.orthogonal() * (-g)
				var w := lerpf(21.0, 9.0, t)
				var line := PackedVector2Array([at])
				for side: float in [1.0, -1.0]:      # the leaflet, its edge cut into a few soft teeth
					for k in 5:
						var s := (k + 1) / 6.0 if side > 0 else 1.0 - (k + 1) / 6.0
						line.append(at + way * long * s + out * side * w * sin(PI * pow(s, 0.7)) * (1.12 if k % 2 else 0.86) + Vector2(0, long * 0.16 * s * s))
					if side > 0: line.append(at + way * long + Vector2(0, long * 0.16))
				if Geometry2D.triangulate_polygon(line).is_empty(): continue
				if lay == 0:
					n.draw_colored_polygon(_moved(line, Vector2(1.03, 1.08), Vector2(2, 6)), _g(0.20))
					continue
				var v := (0.74 if g < 0 else 0.44) + (0.05 if i % 3 == 0 else 0.0) - 0.10 * (1.0 - t)
				n.draw_colored_polygon(line, _g(v))
				var low := PackedVector2Array([at])      # its under half, a tone darker
				for q in range(7, line.size()): low.append(line[q])
				low.insert(1, line[6])
				if not Geometry2D.triangulate_polygon(low).is_empty(): n.draw_colored_polygon(low, _g(v - 0.07))
				n.draw_line(at, at + way * long * 0.9 + Vector2(0, long * 0.13), _g(v + 0.07), 2.0)
	for i in 24: n.draw_line(pt.call(i / 24.0), pt.call((i + 1) / 24.0), _g(0.86), lerpf(8.0, 2.0, i / 24.0))

# A tuft: one dark fan at the back, a middle one, then a handful of broad lit blades. Short and long ones together, leaning in one sweep.
func _tuft(o: Vector2) -> void:
	var foot := o + Vector2(256, 506)
	for b: Array in [[0.36, 9, 1.0, 25.0, 1.0], [0.48, 7, 0.84, 27.0, 0.82], [0.64, 4, 0.94, 25.0, 0.60]]:
		for i in b[1]:
			var x: float = (i + r.randf_range(0.2, 0.8)) / b[1] * 2.0 - 1.0
			var tall: float = 480.0 * b[2] * (1.0 - 0.55 * absf(x)) * r.randf_range(0.68, 1.0)
			var at := foot + Vector2(x * 46.0, 0)
			var tip := foot + Vector2((x * 205.0 + 22.0) * b[4], -tall)
			var bend := at.lerp(tip, 0.55) + Vector2(-x * 26.0, -tall * 0.10)
			var a := []
			var c := []
			var m := PackedVector2Array()
			for k in 9:
				var t := k / 8.0
				var p := at.lerp(bend, t).lerp(bend.lerp(tip, t), t)
				var d := (bend.lerp(tip, t) - at.lerp(bend, t)).normalized().orthogonal() * (b[3] as float) * 0.5 * (0.55 + 0.9 * t) * pow(1.0 - t, 0.62)
				m.append(p)
				a.append(p + d)
				c.append(p - d - Vector2(0.3, 0))
			c.reverse()
			var v: float = b[0]
			n.draw_colored_polygon(PackedVector2Array(a.slice(0, 8) + [tip] + c.slice(1)), _g(v))
			var half := a.slice(0, 8) + [tip]      # the side turned from the light
			var back := Array(m).slice(0, 8)
			back.reverse()
			if not Geometry2D.triangulate_polygon(PackedVector2Array(half + back)).is_empty(): n.draw_colored_polygon(PackedVector2Array(half + back), _g(v - 0.05))
			n.draw_polyline(m, _g(v + 0.05), 1.6)

# ---------- hedge ----------
# A square of leaves that repeats on every side. Drawn twice: what each leaf looks like, and where its middle is.
const HEDGE := 1536
var where := false
func _tile() -> void:
	r.seed = 31
	n.draw_rect(Rect2(0, 0, HEDGE, HEDGE), Color(0.5, 0.5, 0.0) if where else Color(0.2, 0.1, 0.0))
	for i in 9000:
		var at := Vector2(r.randf(), r.randf()) * HEDGE
		var way := Vector2.from_angle(r.randf_range(0.0, TAU)) + Vector2(0, 0.7)
		var s := r.randf_range(34.0, 52.0)
		var id := r.randf()
		var turn := Transform2D(way.angle() - PI / 2, Vector2(s * r.randf_range(0.85, 1.1), s), 0.0, Vector2.ZERO)
		for x in [-HEDGE, 0, HEDGE]:
			for y in [-HEDGE, 0, HEDGE]:
				var c := at + Vector2(x, y)
				if not Rect2(-70, -70, HEDGE + 140, HEDGE + 140).has_point(c): continue
				for half: float in [1.0, -1.0]:
					var line := PackedVector2Array()
					var col := PackedColorArray()
					for q: Vector2 in OVAL:
						var p: Vector2 = turn * (Vector2(q.x * half, q.y - 0.5))
						line.append(c + p)
						col.append(Color(0.5 - p.x / 128.0, 0.5 + p.y / 128.0, 0) if where else Color((0.66 if half * way.y > 0 else 0.42) + 0.10 * q.y, id, 0))
					n.draw_polygon(line, col)
				if not where:
					n.draw_line(c + turn * Vector2(0, -0.45), c + turn * Vector2(0, 0.5), Color(0.92, id, 0), 1.6)
					for half: float in [1.0, -1.0]:
						for k in 2: n.draw_line(c + turn * Vector2(0, -0.25 + 0.28 * k), c + turn * Vector2(0.17 * half, 0.0 + 0.26 * k), Color(0.74, id, 0), 1.2)
func _hedge(to: String) -> void:
	var a := await _shoot(Vector2i(HEDGE, HEDGE), _tile, true)
	where = true
	var b := await _shoot(Vector2i(HEDGE, HEDGE), _tile, true)
	var da := a.get_data()
	var db := b.get_data()
	for i in range(0, da.size(), 4):
		da[i + 2] = db[i]
		da[i + 3] = db[i + 1]
	a.save_png(to + "/hedge_look.png")
	var img := Image.create_from_data(HEDGE, HEDGE, false, Image.FORMAT_RGBA8, da)
	img.flip_y()
	img.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://world/paint/hedge_leaves.res", ResourceSaver.FLAG_COMPRESS)

# ---------- bushes ----------
func _g(v: float) -> Color: return Color(v, v, v)
func _blob(c: Vector2, w: Vector2, lobes: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	var ph := r.randf() * TAU
	for i in 26:
		var a := TAU * i / 26.0
		o.append(c + Vector2(cos(a), sin(a)) * w * (1.0 + 0.10 * absf(sin(a * lobes * 0.5 + ph)) + 0.05 * sin(a * 2.0 + ph * 2.0)))
	return o

func _bushes() -> void:
	r.seed = 9
	form = OVAL
	var T := [_g(0.20), _g(0.34), _g(0.53), _g(0.76), _g(0.93)]
	var D := [_g(0.17), _g(0.22), _g(0.30), _g(0.34), _g(0.34)]
	for k in 3:
		var o := Vector2(512 * k + 256, 256)
		_mass(_blob(o + Vector2(0, 10), Vector2(176, 158), 5), D, 46, 0.8, 0.8, 0.9)
		var plan: Array = [[[88, 54, 80, 62, 0.72], [-62, 40, 122, 104, 1.0], [48, -74, 92, 66, 1.05]], [[-96, 52, 72, 60, 0.72], [52, 34, 126, 108, 1.0], [-52, -72, 90, 66, 1.05]], [[2, 88, 112, 52, 0.70], [-54, -14, 108, 100, 1.0], [92, -38, 76, 72, 0.95]]][k]
		for p: Array in plan:
			var b := _blob(o + Vector2(p[0], p[1]), Vector2(p[2], p[3]), 3)
			_mass(_moved(b, Vector2(1.05, 1.05), Vector2(8, 12)), D, 40, 0.7, 0.8, 0.3)
			_mass(b, T, 40, p[4], 0.8, 0.6)
	# blossom: round heads grouped into a big and three smaller bunches, leaves showing under them
	var o := Vector2(512 * 3 + 256, 256)
	_mass(_blob(o + Vector2(0, 8), Vector2(178, 156), 5), D, 46, 0.8, 0.8, 0.9)
	for p: Array in [[92, 56, 76, 64], [-20, 86, 74, 50], [72, -66, 80, 66], [-56, -14, 116, 100]]:
		var line := _blob(o + Vector2(p[0], p[1]), Vector2(p[2], p[3]), 6)
		var c := o + Vector2(p[0], p[1])
		n.draw_colored_polygon(_moved(line, Vector2(1.05, 1.05), Vector2(6, 10)), _g(0.22))
		n.draw_colored_polygon(line, _g(0.44))
		var all := []
		for i in int(p[2] * p[3] / 62.0):
			var a := r.randf() * TAU
			all.append(c + Vector2(cos(a), sin(a)) * sqrt(r.randf()) * Vector2(p[2], p[3]) * 1.02)
		all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
		for q: Vector2 in all:
			var u := (q - c) / Vector2(p[2], p[3]) / 1.05
			var f := Vector3(u.x, u.y, sqrt(maxf(0.0, 1.0 - u.length_squared()))).dot(Vector3(-0.46, -0.66, 0.60)) + r.randf_range(-0.05, 0.05)
			var v: float = 0.42 if f < 0.25 else 0.60 if f < 0.70 else 0.82
			if absf(f - 0.70) < 0.10 and r.randf() < 0.2: v = 0.96
			var turn := r.randf() * TAU
			n.draw_circle(q + Vector2(1.5, 2.5), 13.5, _g(v - 0.09))
			for a in 4: n.draw_circle(q + Vector2.from_angle(turn + a * TAU / 4) * 6.5, 6.6, _g(v))
			n.draw_circle(q, 2.4, _g(v - 0.14))
	_frond(Vector2(1024, 512))
	_tuft(Vector2(1536, 512))
