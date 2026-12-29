# Turns the raw files from convert.js into native Godot scenes. See tools/make.sh.
extends SceneTree
var raw := OS.get_environment("RAW")
var data: PackedByteArray
var pics := {}        # picture fingerprint -> saved texture
var solid: Shader
var sheer: Shader

func _initialize() -> void:
	_run.call_deferred()

func _json(n: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(raw + "/" + n + ".json"))
func _cut(r: Array) -> PackedByteArray:
	return data.slice(int(r[0]), int(r[0]) + int(r[1]))
func _v3(r: Array) -> PackedVector3Array:
	return _cut(r).to_vector3_array()
func _v2(r: Array) -> PackedVector2Array:
	return _cut(r).to_vector2_array()
func _col(r: Array) -> PackedColorArray:
	return _cut(r).to_color_array()

func _tex(img: Image, name: String, squeeze: int) -> Texture2D:
	img.generate_mipmaps()
	if squeeze >= 0 and img.get_width() % 4 == 0 and img.get_height() % 4 == 0:
		img.compress(squeeze, Image.COMPRESS_SOURCE_SRGB)
	var path := "res://world/tex/%s.res" % name
	ResourceSaver.save(ImageTexture.create_from_image(img), path, ResourceSaver.FLAG_COMPRESS)
	return load(path)

func _picture(m: Dictionary, name: String) -> Texture2D:
	var b := _cut(m.tex)
	var h := name.validate_filename().replace(":", "_") + "_" + b.get_string_from_ascii().md5_text().left(1) + str(hash(b))
	if not pics.has(h):
		var img := Image.new()
		if m.raw != null:
			img = Image.create_from_data(int(m.raw[0]), int(m.raw[1]), false, Image.FORMAT_RGBA8, b)
			img.flip_y()
		else:
			img.load_jpg_from_buffer(b)
		pics[h] = _tex(img, h, Image.COMPRESS_S3TC)
	return pics[h]

func _run() -> void:
	for d in ["world/tex", "world/zones", "world/plants"]:
		DirAccess.make_dir_recursive_absolute("res://" + d)
	solid = load("res://shaders/solid.gdshader")
	sheer = load("res://shaders/sheer.gdshader")
	var only := OS.get_environment("ONLY")
	if only == "" or only == "plants":
		await _plants()
	var card := _card_mesh()
	for f in DirAccess.get_files_at(raw):
		var z := f.get_basename()
		if not f.ends_with(".bin") or z == "plants" or (only != "" and not z in only.split(",")):
			continue
		var t := Time.get_ticks_msec()
		_zone(z, card)
		print(z, " ", Time.get_ticks_msec() - t, " ms")
	if only == "":
		for n in ["map", "hours"]:
			DirAccess.copy_absolute(raw + "/" + n + ".json", ProjectSettings.globalize_path("res://world/" + n + ".json"))
		var grain := _json("noise")
		var img := Image.create_from_data(256, 256, false, Image.FORMAT_RGBA8, Marshalls.base64_to_raw(grain.rgba))
		_tex(img, "noise", -1)
	quit()

func _card_mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(1, 1, 0)])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)
	ResourceSaver.save(m, "res://world/plants/card.res")
	return load("res://world/plants/card.res")

func _shape(q: Dictionary, uv2: bool, col: bool) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v3(q.pos)
	a[Mesh.ARRAY_NORMAL] = _v3(q.nor)
	a[Mesh.ARRAY_TEX_UV] = _v2(q.uv)
	if uv2:
		a[Mesh.ARRAY_TEX_UV2] = _v2(q.uv2)
	if col:
		a[Mesh.ARRAY_COLOR] = _col(q.col)
	a[Mesh.ARRAY_INDEX] = _cut(q.idx).to_int32_array()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _zone(z: String, card: ArrayMesh) -> void:
	var j := _json(z)
	data = FileAccess.get_file_as_bytes(raw + "/" + z + ".bin")
	var top := Node3D.new()
	top.name = z
	var light: Texture2D = null
	var bake: Image = null
	if j.has("lm"):
		bake = Image.new()
		bake.load_jpg_from_buffer(_cut(j.lm))
	if bake and not OS.get_environment("LIGHT_ONLY"):
		var copy: Image = bake.duplicate()
		copy.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_GENERIC)
		var path := "res://world/tex/light_%s.res" % z
		ResourceSaver.save(ImageTexture.create_from_image(copy), path, ResourceSaver.FLAG_COMPRESS)
		light = load(path)
	if OS.get_environment("LIGHT_ONLY"):
		var spots := {}
		for b: Dictionary in j.batches:
			if j.mats[b.m].kind == 0 and b.vc < 2:
				_measure(spots, b, j.rng, bake)
		_keep_light(z, spots)
		return
	var mats := {}
	var cells := {}       # how light it is, metre by metre, so characters can stand in the same light
	for b: Dictionary in j.batches:
		var d: Dictionary = j.mats[b.m]
		var key := "%s|%d" % [b.m, b.vc]
		if not mats.has(key):
			var m := ShaderMaterial.new()
			m.shader = sheer if d.kind >= 5 else solid
			if d.tex != null:
				var p := _picture(d, b.m)
				m.set_shader_parameter("map_edge" if d.clamp else "map", p)
				m.set_shader_parameter("edge", 1.0 if d.clamp else 0.0)
			if light:
				m.set_shader_parameter("lm", light)
			m.set_shader_parameter("tint", Vector3(d.tint[0], d.tint[1], d.tint[2]))
			for q in ["mode", "kind", "surf"]:
				m.set_shader_parameter(q, int(b.vc if q == "mode" else d[q]))
			for q in ["k", "op", "gloss", "metal", "pane"]:
				m.set_shader_parameter(q, float(d[q]))
			m.set_shader_parameter("rng", j.rng)
			m.set_shader_parameter("lawn", j.lawn)
			mats[key] = m
		var part := MeshInstance3D.new()
		part.name = "%s_%d" % [String(b.m).validate_node_name(), top.get_child_count()]
		part.mesh = _shape(b, b.vc == 0, b.vc == 1)
		part.mesh.surface_set_material(0, mats[key])
		var floor_: bool = d.surf == 2 and d.gloss > 0.0
		part.layers = 3
		if floor_:
			part.add_to_group("mirror", true)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top.add_child(part)
		part.owner = top
		if d.kind == 0 and b.vc < 2:
			_measure(cells, b, j.rng, bake)
	for c: Dictionary in j.chunks:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = card
		many.instance_count = int(c.n)
		many.buffer = _cut(c.card).to_float32_array()
		var lo := Vector3(c.lo[0], c.lo[1], c.lo[2])
		many.custom_aabb = AABB(lo, Vector3(c.hi[0], c.hi[1], c.hi[2]) - lo)
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.name = "plants_%d" % top.get_child_count()
		node.layers = 3
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 60.0 + c.big * 170.0
		node.set_meta("near", _cut(c.near).to_float32_array())
		node.set_meta("ids", _cut(c.ids).to_int32_array())
		node.set_meta("gd", int(c.gd))
		node.set_meta("big", float(c.big))
		node.add_to_group("plants", true)
		top.add_child(node)
		node.owner = top
	_beams(j, top)
	if not j.lamps.is_empty():
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.mesh = QuadMesh.new()
		many.instance_count = j.lamps.size()
		for i in j.lamps.size():
			var q: Dictionary = j.lamps[i]
			var e := minf(1.0, 0.22 + q.e / 260.0)
			many.set_instance_transform(i, Transform3D(Basis(), Vector3(q.p[0], q.p[2], -q.p[1])))
			many.set_instance_custom_data(i, Color(q.c[0] * 0.22 * e, q.c[1] * 0.22 * e, q.c[2] * 0.22 * e, 0.45 + e * 1.2))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.name = "lamps"
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/glow.gdshader")
		node.material_override = m
		node.layers = 2
		top.add_child(node)
		node.owner = top
	var sun: Array = [0.4, -0.4, 0.8]
	if not j.suns.is_empty():
		sun = j.suns[0][0].map(func(v: float) -> float: return -v)
	top.set_meta("sun", Vector3(sun[0], sun[1], sun[2]))
	top.set_meta("expo", float(j.expo))
	top.set_meta("rng", float(j.rng))
	top.set_meta("lights", j.lights)
	top.set_meta("flies", j.flies)
	_keep_light(z, cells)
	var pack := PackedScene.new()
	pack.pack(top)
	ResourceSaver.save(pack, "res://world/zones/%s.scn" % z, ResourceSaver.FLAG_COMPRESS)
	top.free()

# Light on every surface you could stand on, spread over its triangles. Bright spots count more than the dark under furniture.
func _measure(cells: Dictionary, b: Dictionary, rng: float, bake: Image) -> void:
	var pos := _v3(b.pos)
	var idx := _cut(b.idx).to_int32_array()
	var uv := _v2(b.uv2) if b.vc == 0 else PackedVector2Array()
	var col := _col(b.col) if b.vc == 1 else PackedColorArray()
	for t in range(0, idx.size(), 3):
		var p0 := pos[idx[t]]
		if p0.y < -0.2 or p0.y > 3.2:
			continue
		var e1 := pos[idx[t + 1]] - p0
		var e2 := pos[idx[t + 2]] - p0
		var n := e1.cross(e2)
		var size := n.length()
		if size < 0.02 or absf(n.y) < size * 0.6 or n.y < 0.0:
			continue
		var many := clampi(ceili(sqrt(size) * 2.0), 1, 160)
		for i in many:
			for k in many - i:
				var u := (i + 0.33) / many
				var v := (k + 0.33) / many
				var p := p0 + e1 * u + e2 * v
				var c: Color
				if b.vc == 0:
					var q := uv[idx[t]] * (1.0 - u - v) + uv[idx[t + 1]] * u + uv[idx[t + 2]] * v
					c = bake.get_pixel(clampi(int(q.x * bake.get_width()), 0, bake.get_width() - 1), clampi(int((1.0 - q.y) * bake.get_height()), 0, bake.get_height() - 1))
				else:
					c = col[idx[t]] * (1.0 - u - v) + col[idx[t + 1]] * u + col[idx[t + 2]] * v
				var e := Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)) * rng
				var w := 0.02 + e.dot(Vector3(0.3, 0.59, 0.11))
				var at := Vector2i(floori(p.x), floori(-p.z))
				var s: Color = cells.get(at, Color(0, 0, 0, 0))
				cells[at] = Color(s.r + e.x * w, s.g + e.y * w, s.b + e.z * w, s.a + w)

func _keep_light(z: String, cells: Dictionary) -> void:
	for c in cells:
		var s: Color = cells[c]
		cells[c] = Color(s.r / s.a, s.g / s.a, s.b / s.a)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://world/light"))
	FileAccess.open("res://world/light/%s.dat" % z, FileAccess.WRITE).store_var(cells)
	print("light ", z, " ", cells.size())

func _up(a: Array) -> Vector3:
	return Vector3(a[0], a[2], -a[1])

func _beams(j: Dictionary, top: Node3D) -> void:
	var outside := String(j.zone).begins_with("isl_")
	for p: Array in j.panes:
		var a := _up(p[1])
		var u := _up(p[2])
		var v := _up(p[3])
		var c := a + u / 2 + v / 2
		var nx := Vector2(-u.z, u.x).normalized()      # any way across the window will do
		var inn := 0.0 if outside else signf((j.mid[0] - c.x) * nx.x + (-j.mid[1] - c.z) * nx.y)
		for s: Array in j.suns:
			var d := _up(s[0])
			var f := d.x * nx.x + d.z * nx.y
			if absf(f) < 0.08 or (inn != 0.0 and f * inn < 0.08):
				continue
			var far := minf(13.0, c.y / maxf(0.2, -d.y))
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 16:
				var g := (i + 0.35) / 16.0
				for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					st.set_color(Color(g, 0, 0))
					st.set_uv(q)
					st.add_vertex(a + u * q.x + v * q.y + d * g * far)
			var m := ShaderMaterial.new()
			m.shader = load("res://shaders/beam.gdshader")
			m.set_shader_parameter("map", _picture(j.mats[p[0]], p[0]))
			m.set_shader_parameter("arch", p[4])
			m.set_shader_parameter("k", minf(1.0, s[1] / 12.0))
			var node := MeshInstance3D.new()
			node.name = "beam_%d" % top.get_child_count()
			node.mesh = st.commit()
			node.material_override = m
			node.layers = 2
			node.visibility_range_end = 45.0
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			top.add_child(node)
			node.owner = top

# ---------- plants: the models, and a sheet of pictures of them ----------
func _plants() -> void:
	var j := _json("plants")
	data = FileAccess.get_file_as_bytes(raw + "/plants.bin")
	var ramp := ImageTexture.create_from_image(Image.create_from_data(8, int(j.rows), false, Image.FORMAT_RGBA8, PackedByteArray(j.ramp)))
	ResourceSaver.save(ramp, "res://world/plants/ramp.res")
	var fine: Array = j.fine
	var names: Array = j.names
	FileAccess.open("res://world/plants/names.json", FileAccess.WRITE).store_string(JSON.stringify(names))
	for lib in ["", "fine_"]:
		var view := SubViewport.new()
		view.size = Vector2i(4096, 2048)
		view.transparent_bg = true
		view.own_world_3d = true
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 2048
		cam.near = 1.0
		cam.far = 3000.0
		view.add_child(cam)
		cam.position = Vector3(2048, 1024, 1500)
		cam.current = true
		var dims := Image.create(maxi(32, names.size()), 1, false, Image.FORMAT_RGBAF)
		for i in names.size():
			var name: String = names[i]
			var good: bool = lib != "" and name in fine
			var d: Array = j.fdims[name] if good else j.dims[name]
			dims.set_pixel(i, 0, Color(d[0], d[1], d[2], d[3]))
			for v in 3:
				var q = j.models.get(("fine_" if good else "") + name + str(v))
				if q == null:
					continue
				var mesh := _shape(q, true, true)
				ResourceSaver.save(mesh, "res://world/plants/%s%s%d.res" % ["fine_" if good else "", name, v], ResourceSaver.FLAG_COMPRESS)
				for r in 2:
					var cell := (i * 3 + v) * 2 + r
					if cell >= 128:
						continue
					var many := MultiMesh.new()       # so that each picture gets its own shade
					many.transform_format = MultiMesh.TRANSFORM_3D
					many.use_custom_data = true
					many.mesh = mesh
					many.instance_count = 1
					many.set_instance_transform(0, Transform3D())
					many.set_instance_custom_data(0, Color(0, 0, 0, 0.75 if r else 0.25))
					var node := MultiMeshInstance3D.new()
					node.multimesh = many
					var m := ShaderMaterial.new()
					m.shader = load("res://shaders/plant.gdshader")
					m.set_shader_parameter("ramp", ramp)
					m.set_shader_parameter("atlas", true)
					node.material_override = m
					var sx: float = 123.0 / d[0]
					var sy: float = 246.0 / (d[2] - d[1])
					node.transform = Transform3D(Basis.from_scale(Vector3(sx, sy, 80.0)), Vector3((cell % 16) * 256 + 128, (cell / 16) * 256 + 5 - d[1] * sy, 0))
					view.add_child(node)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := view.get_texture().get_image()
		print("sheet ", img.get_format(), " used ", img.get_used_rect(), " things ", view.get_child_count(), " ", RenderingServer.viewport_get_render_info(view.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		img.convert(Image.FORMAT_RGBA8)
		img.save_png(raw + "/sheet_" + ("fine" if lib else "plain") + ".png")
		img.fix_alpha_edges()
		_tex(img, "sheet_" + ("fine" if lib else "plain"), Image.COMPRESS_BPTC)
		ResourceSaver.save(ImageTexture.create_from_image(dims), "res://world/plants/dims_%s.res" % ("fine" if lib else "plain"))
		view.queue_free()
	print("plants done")
