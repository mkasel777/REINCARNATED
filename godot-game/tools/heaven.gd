# The far shore: the afterlife. The dullest heaven there could be: the same ivory hall over and over, all one height, all evenly spaced, on level cloud,
# and eleven gates exactly alike, one to each district, 0 to 10. All that is holy about it is the light. Writes world/paint/heaven.res, heaven_text.res and shore.res.
# Needs a window (it photographs the lettering): Godot --path . -s tools/heaven.gd
extends SceneTree
const OUT := "res://world/paint/"
const GATES := 11
const STEP := 360.0 / GATES
const SMALL := 0.66      # everything is built this much smaller than its measures say: small is far
var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var K := PackedVector2Array()
# island directions to Godot's; a: degrees, 0 east, 90 north. side: metres along the ring, R: distance, z: height
func at(a: float, side: float, R: float, z: float) -> Vector3: side *= SMALL; z *= SMALL; var t := deg_to_rad(a); return Vector3(cos(t) * R - sin(t) * side, z, -(sin(t) * R + cos(t) * side))
func way(a: float, x: float, out: float) -> Vector3: return at(a, x, out, 0.0)
func quad(p: Array, n: Vector3, u: Array, k: Vector2) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]: P.append(p[i]); N.append(n); U.append(u[i]); K.append(k)
func tri3(p: Array, n: Vector3, k: Vector2) -> void:
	for i in 3: P.append(p[i]); N.append(n); U.append(Vector2.ZERO); K.append(k)
# a block facing the island. kind: what the shader draws on its front; own: a number for it
func block(a: float, x: float, R: float, w: float, d: float, z0: float, z1: float, kind := 0.0, own := 0.0) -> void:
	var h := w / 2
	quad([at(a, x + h, R, z0), at(a, x - h, R, z0), at(a, x - h, R, z1), at(a, x + h, R, z1)], way(a, 0, -1), [Vector2(0, 0), Vector2(w, 0), Vector2(w, z1 - z0), Vector2(0, z1 - z0)], Vector2(kind, own))
	for s: float in [-1.0, 1.0]: quad([at(a, x + s * h, R, z0), at(a, x + s * h, R + d, z0), at(a, x + s * h, R + d, z1), at(a, x + s * h, R, z1)], way(a, s, 0), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector2(0, 0))
	quad([at(a, x + h, R, z1), at(a, x - h, R, z1), at(a, x - h, R + d, z1), at(a, x + h, R + d, z1)], Vector3.UP, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector2(0, 0))
func drum(a: float, x: float, R: float, r: float, z0: float, z1: float, kind := 0.0, r1 := -1.0, sides := 20) -> void:      # a round wall, or a cone when the top is narrower
	var top := r if r1 < 0.0 else r1
	for j in sides:
		var t0 := TAU * j / sides; var t1 := TAU * (j + 1) / sides; var u0 := r * t0; var u1 := r * t1; var n := (way(a, cos((t0 + t1) / 2), sin((t0 + t1) / 2)) * (z1 - z0) + Vector3.UP * (r - top)).normalized()
		quad([at(a, x + cos(t0) * r, R + sin(t0) * r, z0), at(a, x + cos(t1) * r, R + sin(t1) * r, z0), at(a, x + cos(t1) * top, R + sin(t1) * top, z1), at(a, x + cos(t0) * top, R + sin(t0) * top, z1)], n, [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, z1 - z0), Vector2(u0, z1 - z0)], Vector2(kind, z1 - z0))
func dome(a: float, x: float, R: float, r: float, z: float, h: float) -> void:      # ribbed, with a small lantern on top
	for i in 7: var e0 := i / 7.0 * 1.42; var e1 := (i + 1) / 7.0 * 1.42; drum(a, x, R, cos(e0) * r, z + sin(e0) * h, z + sin(e1) * h, 9.0, cos(e1) * r, 24)
	drum(a, x, R, r * 0.17, z + h * 0.97, z + h * 1.28, 0.0, -1.0, 10); drum(a, x, R, r * 0.21, z + h * 1.28, z + h * 1.55, 0.0, 0.0, 10)
func roofline(a: float, x: float, R: float, w: float, z: float, gap: float, h: float) -> void:      # a row of plinths with nothing on them
	var n := int(w / gap)
	for i in n + 1: block(a, x - w / 2 + w * i / n, R, h * 0.55, h * 0.55, z, z + h)
func tier(a: float, x: float, R: float, w: float, d: float, z0: float, z1: float, kind: float) -> void:      # a storey: wall, ledge, and plinths along the edge
	block(a, x, R, w, d, z0, z1 - 4, kind, z1 - 4 - z0); block(a, x, R - 3, w + 6, d + 6, z1 - 4, z1); block(a, x, R - 1.5, w + 3, d + 3, z1 - 7.5, z1 - 6)
func hall(a: float, x: float, R: float, w := 66.0) -> void:      # a temple front with nothing in the gable
	for i in 3: block(a, x, R - 14 + i * 4, w + 16 - i * 5, 60, -40 if i == 0 else i * 3, 3 + i * 3)
	block(a, x, R, w, 50, 9, 40, 1.0, 31.0); block(a, x, R - 3, w + 5, 56, 40, 42.5); block(a, x, R - 2, w + 3, 54, 42.5, 46)
	var h := w / 2 + 3
	tri3([at(a, x + h, R - 1, 46), at(a, x - h, R - 1, 46), at(a, x, R - 1, 60)], way(a, 0, -1), Vector2(10, 0))
	for s: float in [-1.0, 1.0]: quad([at(a, x + s * (h + 2), R - 4, 45), at(a, x, R - 4, 61.5), at(a, x, R + 52, 61.5), at(a, x + s * (h + 2), R + 52, 45)], (way(a, s * 0.4, -0.2) + Vector3.UP).normalized(), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector2(0, 0))
	for s: float in [-1.0, 0.0, 1.0]: block(a, x + s * h, R - 3, 4, 4, 61.5 if s == 0.0 else 46.0, 67.0 if s == 0.0 else 52.0)
func tower(a: float, x: float, R: float, w: float, h: float) -> void:      # a bell tower without a bell
	tier(a, x, R, w, w, -40, h * 0.42, 6.0); tier(a, x, R + w * 0.06, w * 0.88, w * 0.88, h * 0.42, h * 0.74, 6.0); tier(a, x, R + w * 0.1, w * 0.8, w * 0.8, h * 0.74, h, 7.0)
	dome(a, x, R + w * 0.5, w * 0.36, h, w * 0.42)
func ring(a: float, x: float, R: float, z: float, r: float, thick: float) -> void:      # a halo lying nearly level
	for i in 48:
		var q := []
		for j: Array in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 1]]: var t: float = TAU * j[0] / 48; q.append([t, r + thick * (j[1] - 0.5) * 2.0])
		quad(q.map(func(e: Array) -> Vector3: return at(a, x + cos(e[0]) * e[1], R + sin(e[0]) * e[1] * 0.9, z - sin(e[0]) * e[1] * 0.30)), way(a, 0, -1), [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector2(4, 0))
func gate(a: float, n: int) -> void:
	const R := 1430.0
	for i in 7: block(a, 0, R - 40 + i * 5, 236 - i * 9, 90, -40 if i == 0 else i * 2.4, 2.4 + i * 2.4)      # broad steps
	quad([at(a, 89, R, 16), at(a, -89, R, 16), at(a, -89, R, 106), at(a, 89, R, 106)], way(a, 0, -1), [Vector2(178, 0), Vector2(0, 0), Vector2(0, 90), Vector2(178, 90)], Vector2(3, 0))
	for s: float in [-1.0, 1.0]:
		block(a, s * 98, R - 4, 22, 50, 16, 106); block(a, s * 98, R - 8, 28, 58, 16, 24); block(a, s * 98, R - 8, 28, 58, 99, 106)
		for x: float in [61.0, 80.0]: drum(a, s * x, R - 7, 5.2, 24, 94, 0.0, 4.4, 14); block(a, s * x, R - 14, 15, 14, 16, 24); block(a, s * x, R - 13.5, 13, 13, 94, 100)
	block(a, 0, R - 15, 222, 66, 100, 106); block(a, 0, R - 9, 178, 56, 106, 144, 2.0, n)
	for s: float in [-1.0, 1.0]: block(a, s * 98, R - 11, 24, 60, 106, 144, 5.0)
	block(a, 0, R - 14, 226, 66, 144, 147); block(a, 0, R - 17, 232, 72, 147, 151); block(a, 0, R - 6, 160, 46, 151, 160); block(a, 0, R - 2, 110, 40, 160, 167); roofline(a, 0, R - 15, 220, 151, 27.5, 7)
	ring(a, 0, R + 15, 192, 30, 2.4)
	for s: float in [-1.0, 1.0]:      # arms of columns sweep out from it to both sides
		for i in 5:
			var x := s * (140.0 + i * 33.0); var back := R + 4 + 44.0 * pow(i / 4.0, 1.6)
			block(a, x, back - 6, 36, 40, -40, 9); block(a, x, back, 33.4, 30, 9, 44, 1.0, 35.0); block(a, x, back - 3, 34.5, 36, 44, 49); roofline(a, x, back - 2, 22, 49, 11, 5)
		tower(a, s * 318, R + 48, 30, 104)
func citadel(a: float) -> void:      # storey on storey, each smaller, and at the top one more dome
	const R := 1540.0
	tier(a, 0, R, 420, 90, -40, 66, 7.0); roofline(a, 0, R, 410, 66, 20.5, 6)
	tier(a, 0, R + 8, 320, 76, 66, 112, 1.0); roofline(a, 0, R + 8, 310, 112, 20.6, 6)
	tier(a, 0, R + 16, 226, 62, 112, 150, 7.0); tier(a, 0, R + 22, 142, 50, 150, 180, 6.0)
	drum(a, 0, R + 46, 46, 180, 206, 1.0, -1.0, 28); drum(a, 0, R + 46, 50, 206, 210, 0.0, -1.0, 28); dome(a, 0, R + 46, 43, 210, 40)
	for s: float in [-1.0, 1.0]: tower(a, s * 172, R - 4, 34, 146); dome(a, s * 92, R + 44, 17, 150, 17)
func basilica(a: float) -> void:      # half way between each two gates, always the same
	const R := 1470.0
	hall(a, 0, R - 14, 74.0); tier(a, 0, R + 10, 170, 80, -40, 52, 6.0); roofline(a, 0, R + 10, 164, 52, 16.4, 5)
	drum(a, 0, R + 46, 34, 52, 84, 1.0, -1.0, 28); drum(a, 0, R + 46, 37, 84, 88, 0.0, -1.0, 28); dome(a, 0, R + 46, 32, 88, 32)
	for s: float in [-1.0, 1.0]: tower(a, s * 82, R - 2, 24, 92)

func take(mesh: ArrayMesh) -> void:
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = P; o[Mesh.ARRAY_NORMAL] = N; o[Mesh.ARRAY_TEX_UV] = U; o[Mesh.ARRAY_TEX_UV2] = K
	var st := SurfaceTool.new(); st.create_from_arrays(o); st.index(); st.commit(mesh); P.clear(); N.clear(); U.clear(); K.clear()

func _initialize() -> void:
	var stone := ArrayMesh.new(); var air := ArrayMesh.new()
	for g in GATES:
		var a := 90.0 - g * STEP      # number 0 stands due north, the rest follow round to the right
		gate(a, g); citadel(a)
		for e: float in [12.4, STEP - 12.4]:
			basilica(a + e)
			for s: float in [-1.0, 1.0]: hall(a + e + s * 3.1, 0, 1476, 52.0)
	for i in 132:      # an aqueduct of three storeys, once round everything, carrying nothing
		var a := (i + 0.5) * 360.0 / 132; var w := TAU * 1600 / 132 / SMALL + 1.5
		tier(a, 0, 1600, w, 20, -40, 34, 7.0); tier(a, 0, 1602, w, 16, 34, 68, 7.0); tier(a, 0, 1604, w, 12, 68, 92, 7.0)
	for i in 66:      # behind it the same tower again and again, joined by the same wall
		var a := (i + 0.5) * 360.0 / 66; tower(a, 0, 1668, 46, 158); tier(a + 360.0 / 132, 0, 1680, 196, 30, -40, 118, 6.0)
	take(stone)
	for l: Array in [[1652.0, 88.0, 3.0], [1590.0, 62.0, 2.0], [1528.0, 46.0, 1.0], [1375.0, 17.0, 0.0]]:      # level cloud, furthest first
		if l[2] == 1.0:
			for g in GATES: var a := 90.0 - g * STEP; quad([at(a, 70, 1500, 30), at(a, -70, 1500, 30), at(a, -130, 1500, 520), at(a, 130, 1500, 520)], way(a, 0, -1), [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], Vector2(9, g))      # the light that falls on each gate
		for i in 180:
			var a0 := i * 2.0; var a1 := a0 + 2.0; var top: float = l[1] * 1.6
			quad([at(a1, 0, l[0], -90), at(a0, 0, l[0], -90), at(a0, 0, l[0], top), at(a1, 0, l[0], top)], way(a0, 0, -1), [Vector2(a1, -90), Vector2(a0, -90), Vector2(a0, top), Vector2(a1, top)], Vector2(8, l[2] + l[1] * 0.001))
	take(air)
	ResourceSaver.save(stone, OUT + "heaven.res", ResourceSaver.FLAG_COMPRESS); ResourceSaver.save(air, OUT + "heaven_air.res", ResourceSaver.FLAG_COMPRESS)
	print("HEAVEN ", stone.surface_get_array_len(0), " ", air.surface_get_array_len(0))
	shoal(); lettering()

# How far each spot of water is from the shore, 0 to 64 metres, on a square 512 metres wide.
func shoal() -> void:
	var s := PackedVector2Array()
	for p: Array in JSON.parse_string(FileAccess.get_file_as_string("res://world/map.json")).shore: s.append(Vector2(p[0], p[1]))
	var img := Image.create(192, 192, false, Image.FORMAT_R8)
	for y in 192: for x in 192:
		var p := Vector2(x + 0.5, y + 0.5) / 192.0 * 512.0 - Vector2(256, 256); var best := 1e9
		if absf(p.x) < 190 or absf(p.y) < 190:
			for i in s.size(): best = minf(best, Geometry2D.get_closest_point_to_segment(p, s[i], s[(i + 1) % s.size()]).distance_squared_to(p))
		img.set_pixel(x, y, Color(0.0 if Geometry2D.is_point_in_polygon(p, s) else minf(1.0, sqrt(best) / 64.0), 0, 0))
	ResourceSaver.save(ImageTexture.create_from_image(img), OUT + "shore.res", ResourceSaver.FLAG_COMPRESS)

# An old book face, drawn small in four shades, so the shader can show every square of it.
func lettering() -> void:
	var view := SubViewport.new(); view.size = Vector2i(256, 120); view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(view)
	var back := ColorRect.new(); back.color = Color.BLACK; back.size = view.size; view.add_child(back)
	var face := SystemFont.new(); face.font_names = ["Baskerville", "Times New Roman"]; face.font_weight = 600; face.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var wide := FontVariation.new(); wide.base_font = face; wide.spacing_glyph = 1
	for n in GATES:
		var l := Label.new(); l.text = "DISTRICT %d" % n; l.add_theme_font_override("font", wide); l.add_theme_font_size_override("font_size", 13); l.size = Vector2(128, 20); l.position = Vector2(n % 2 * 128, n / 2 * 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; view.add_child(l)
	for i in 4: await process_frame
	var img := view.get_texture().get_image(); img.convert(Image.FORMAT_R8)
	for y in 120: for x in 256: var v := roundf(minf(1.0, img.get_pixel(x, y).r * 1.15) * 3.0) / 3.0; img.set_pixel(x, y, Color(v, v, v))
	ResourceSaver.save(ImageTexture.create_from_image(img), OUT + "heaven_text.res", ResourceSaver.FLAG_COMPRESS)
	if OS.get_cmdline_user_args(): img.resize(1536, 720, Image.INTERPOLATE_NEAREST); img.save_png(OS.get_cmdline_user_args()[0])
	quit()
