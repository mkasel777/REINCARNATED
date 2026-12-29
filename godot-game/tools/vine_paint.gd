# Paints the ivy: six single vines, each leaf on its own, and two crowns that cover the roots. Needs a window. Godot --path . -s tools/vine_paint.gd
extends SceneTree
const LEAF := [Vector2(0, 0), Vector2(0.20, -0.12), Vector2(0.44, -0.06), Vector2(0.40, 0.14), Vector2(0.60, 0.40), Vector2(0.33, 0.46), Vector2(0.20, 0.72), Vector2(0, 1.06)]
var r := RandomNumberGenerator.new()
func _initialize() -> void:
	r.seed = 11
	var v := SubViewport.new()
	v.size = Vector2i(4096, 2048)
	v.transparent_bg = true
	v.msaa_2d = Viewport.MSAA_8X
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	var n := Node2D.new()
	n.draw.connect(_all.bind(n))
	v.add_child(n)
	root.add_child(v)
	for i in 4: await process_frame
	var img := v.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	img.save_png(OS.get_cmdline_user_args()[0])
	img.generate_mipmaps()
	img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
	ResourceSaver.save(ImageTexture.create_from_image(img), "res://world/paint/vines.res", ResourceSaver.FLAG_COMPRESS)
	print("VINES ", img.get_size())
	quit()

func _leaf(n: Node2D, at: Vector2, turn: float, size: float, lit: float) -> void:
	var c := Color(0.13, 0.22, 0.13).lerp(Color(0.46, 0.60, 0.27), lit)
	c = c.lerp(Color(0.55, 0.62, 0.30), r.randf() * 0.18).lerp(Color(0.16, 0.38, 0.30), r.randf() * 0.25)
	var squash := r.randf_range(0.72, 1.0)
	n.draw_set_transform(at, turn, Vector2(size * squash, size))
	var right := PackedVector2Array(LEAF)
	var left := PackedVector2Array()
	for p: Vector2 in LEAF: left.append(Vector2(-p.x, p.y))
	var rim := PackedVector2Array()
	for p: Vector2 in LEAF: rim.append((p - Vector2(0, 0.4)) * 1.10 + Vector2(0.03, 0.44))
	for i in range(LEAF.size() - 2, 0, -1): rim.append((Vector2(-LEAF[i].x, LEAF[i].y) - Vector2(0, 0.4)) * 1.10 + Vector2(0.03, 0.44))
	n.draw_colored_polygon(rim, Color(0.05, 0.10, 0.08))
	var sun := cos(turn) > 0.0
	n.draw_colored_polygon(left, c.lightened(0.10) if sun else c.darkened(0.20))
	n.draw_colored_polygon(right, c.darkened(0.20) if sun else c.lightened(0.10))
	var vein := c.lerp(Color(0.80, 0.86, 0.58), 0.45)
	n.draw_line(Vector2(0, 0.02), Vector2(0, 0.92), vein, 0.030)
	for g: float in [-1.0, 1.0]:
		n.draw_line(Vector2(0, 0.06), Vector2(0.46 * g, 0.36), vein, 0.020)
		n.draw_line(Vector2(0, 0.04), Vector2(0.32 * g, 0.0), vein, 0.016)
	n.draw_set_transform(Vector2.ZERO)

func _stem(n: Node2D, a: Vector2, len_: float, lean: float, sway: float, size: float, back: bool) -> Array:
	var line := PackedVector2Array()
	var ph := r.randf() * TAU
	var steps := int(len_ / 12.0)
	for i in steps + 1:
		var t := float(i) / steps
		line.append(a + Vector2(lean * t * len_ + sway * (sin(ph + t * len_ / 150.0) - sin(ph)) * (1.0 - 0.4 * t), t * len_))
	for i in steps: n.draw_line(line[i], line[i + 1], Color(0.20, 0.15, 0.10) if back else Color(0.30, 0.22, 0.13), lerpf(7.0, 2.0, float(i) / steps))
	var leaves := []
	var y := 0.0
	var g := 1.0
	while y < len_:
		var t := y / len_
		var p := line[mini(int(t * steps), steps)]
		var s := size * lerpf(1.0, 0.38, pow(t, 1.8)) * r.randf_range(0.78, 1.15)
		leaves.append([p + Vector2(g * s * r.randf_range(0.10, 0.38), -s * 0.1), -g * r.randf_range(0.15, 0.95), s, clampf(r.randf_range(0.30, 0.95) - (0.45 if back else 0.0), 0.0, 1.0)])
		g = -g
		y += s * lerpf(0.40, 0.75, t)
	leaves.append([line[steps], r.randf_range(-0.2, 0.2), size * 0.34, 0.8])
	for l: Array in leaves:
		n.draw_line(l[0], line[clampi(int((l[0].y - a.y) / 12.0), 0, steps)], Color(0.32, 0.28, 0.15), 2.5)
	return leaves

func _all(n: Node2D) -> void:
	for k in 6:
		var mid := 256.0 + 512.0 * k
		var fronts := []
		for b in 3:      # side shoots, behind
			var y := r.randf_range(0, 1100)
			fronts.append_array(_stem(n, Vector2(mid + r.randf_range(-50, 50), y), minf(r.randf_range(450, 900), 1880 - y), r.randf_range(-0.13, 0.13), 22, 82, true))
		fronts.append_array(_stem(n, Vector2(mid, 0), r.randf_range(1850, 1960), r.randf_range(-0.02, 0.02), 38, 104, false))
		fronts.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
		for l: Array in fronts: _leaf(n, l[0], l[1], l[2], l[3])
	for k in 2:         # crowns, a square each at the foot of the last two strips; the strip above holds a thinner vine
		var mid := Vector2(256.0 + 512.0 * (6 + k), 256)
		var all := []
		for i in 95:
			var a := r.randf() * TAU
			var d := pow(r.randf(), 0.6)
			var p := mid + Vector2(cos(a) * 195 * d, sin(a) * 150 * d - 20)
			all.append([p, atan2(-cos(a) * d, 0.55 + sin(a) * d * 0.5) + r.randf_range(-0.4, 0.4), 96 * r.randf_range(0.65, 1.1) * (1.0 - 0.3 * d), clampf(r.randf_range(0.1, 0.9) - 0.25 * sin(a) * d, 0.0, 1.0)])
		all.sort_custom(func(a: Array, b: Array) -> bool: return a[3] < b[3])
		for l: Array in all: _leaf(n, l[0], l[1], l[2], l[3])
		var list := _stem(n, Vector2(mid.x, 600), 1330, 0.0, 45, 84, false)
		for l: Array in list: _leaf(n, l[0], l[1], l[2], l[3])
