# Light through the windows: 3D beams, coloured light on people and floors, and dust in the air.
extends Node3D
const MOTES := 4200
const MOST := 8                  # windows worked out at once, nearest first
# how thick the light hangs in each place, on top of its own beam strength
const AIR := {"hall": 0.85, "inside": 1.3, "dorm": 1.15, "bed": 2.8, "theatre": 5.5, "kitchen": 3.0, "shack": 3.0, "island": 2.6}
# how brightly dust shows in the open air of a room; places not named get the last
const DUST := {"hall": 0.229, "sunrise": 0.229, "row": 0.264, "inside": 0.229, "dorm": 0.206, "bed": 0.206, "theatre": 0.126, "kitchen": 0.184, "shack": 0.138, "cellar": 0.0803, "tunnelA": 0.0688, "tunnelB": 0.0688, "": 0.161}
var indoors := false
const PIC := Vector2i(256, 384)
var on := true
var parts_on := {"beams": true, "surfaces": true, "dust": true}      # for tests
var beams := []                  # one per window on show
var people: Array[Node3D] = []
var _pics := {}                  # glass picture -> layer
var _imgs: Array[Image] = []
var _arr: Texture2DArray
var _img := Image.create(4, MOST, false, Image.FORMAT_RGBAF)
var _tex := ImageTexture.create_from_image(_img)
var _motes: MultiMeshInstance3D
var _cube := BoxMesh.new()

func _ready() -> void:
	RenderingServer.global_shader_parameter_set("win_t", _tex)
	RenderingServer.global_shader_parameter_set("win_n", 0)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = QuadMesh.new()
	many.instance_count = MOTES
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in MOTES:
		many.set_instance_transform(i, Transform3D())
		many.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	many.custom_aabb = AABB(Vector3.ONE * -5000, Vector3.ONE * 10000)
	_motes = MultiMeshInstance3D.new()
	_motes.multimesh = many
	_motes.material_override = ShaderMaterial.new()
	_motes.material_override.shader = load("res://shaders/motes.gdshader")
	_motes.layers = 2
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_motes)

func show_for(parts: Array[Node3D], place: String) -> void:
	for b: Dictionary in beams:
		b.node.queue_free()
	beams.clear()
	indoors = place != "island"
	_motes.material_override.set_shader_parameter("room", Vector3(1.0, 0.90, 0.74) * DUST.get(place, DUST[""]) if indoors else Vector3.ZERO)
	var fresh := false
	for part in parts:
		for q: MeshInstance3D in part.find_children("beam_*", "MeshInstance3D", true, false):
			var v: PackedVector3Array = q.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]     # 16 sheets of 6 corners, from the web game
			var across := v[1] - v[0]
			var up := v[2] - v[0]
			var way := (v[6] - v[0]) * 16.0
			var from := v[0] - way * 0.35 / 16.0
			way = way.normalized()
			var far := minf(32.0, (from.y + up.y) / maxf(0.2, -way.y) + 0.5)      # on until the top of the window's light meets the floor
			var m := q.material_override as ShaderMaterial
			var pic: Texture2D = m.get_shader_parameter("map")
			if not _pics.has(pic):
				var img := pic.get_image()
				if img.is_compressed():
					img.decompress()
				img.convert(Image.FORMAT_RGBA8)
				img.clear_mipmaps()
				img.resize(PIC.x, PIC.y, Image.INTERPOLATE_LANCZOS)
				img.generate_mipmaps()
				_pics[pic] = _imgs.size()
				_imgs.append(img)
				fresh = true
			var inv := Basis(across, up, way * far).inverse()
			var b := {"a": from, "c": from + across / 2 + up / 2 + way * far * 0.5, "inv": inv, "layer": _pics[pic], "arch": m.get_shader_parameter("arch"), "k": m.get_shader_parameter("k"), "old": q}
			var node := MeshInstance3D.new()
			node.mesh = _cube
			node.transform = Transform3D(Basis(across, up, way * far), from + (across + up + way * far) * 0.5)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.layers = 6                        # and in the polished floor
			node.visibility_range_end = 60.0
			node.material_override = ShaderMaterial.new()
			node.material_override.shader = load("res://shaders/tone.gdshader")      # first the colour over the room, then the glow
			node.material_override.next_pass = ShaderMaterial.new()
			node.material_override.next_pass.shader = load("res://shaders/rays.gdshader")
			for p: Array in [["ix", Vector3(inv.x.x, inv.y.x, inv.z.x)], ["iy", Vector3(inv.x.y, inv.y.y, inv.z.y)], ["iz", Vector3(inv.x.z, inv.y.z, inv.z.z)], ["at", from], ["layer", float(b.layer)], ["arch", b.arch], ["far", far], ["dots", PIC.x / across.length()], ["which", float(beams.size())], ["fade", 1.55 if place in ["hall", "sunrise"] else 2.5], ["k", b.k * AIR.get(place, 1.5)], ["to_sun", -way]]:
				node.material_override.set_shader_parameter(p[0], p[1])
				node.material_override.next_pass.set_shader_parameter(p[0], p[1])
			add_child(node)
			b.node = node
			beams.append(b)
	if fresh:
		_arr = Texture2DArray.new()
		_arr.create_from_images(_imgs)
		RenderingServer.global_shader_parameter_set("win_pic", _arr)

func tick(eye: Vector3) -> void:
	RenderingServer.global_shader_parameter_set("win_k", 1.0 if on and parts_on.surfaces else 0.0)
	_motes.visible = on and parts_on.dust and (indoors or not beams.is_empty())
	_motes.material_override.set_shader_parameter("mid", eye)
	var near := beams.duplicate()
	if near.size() > MOST:
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.c.distance_squared_to(eye) < b.c.distance_squared_to(eye))
	var n := mini(MOST, near.size())
	for i in n:
		var b: Dictionary = near[i]
		var v: Basis = b.inv
		var o: Vector3 = v * -(b.a as Vector3)
		_img.set_pixel(0, i, Color(v.x.x, v.y.x, v.z.x, o.x))
		_img.set_pixel(1, i, Color(v.x.y, v.y.y, v.z.y, o.y))
		_img.set_pixel(2, i, Color(v.x.z, v.y.z, v.z.z, o.z))
		_img.set_pixel(3, i, Color(b.layer, b.arch, b.k, 0))
	_tex.update(_img)
	RenderingServer.global_shader_parameter_set("win_n", n)
	var who := PackedVector4Array()
	for p in people:
		if p.visible and who.size() < 6 and p.global_position.distance_to(eye) < 25.0:
			who.append(Vector4(p.global_position.x, p.global_position.y, p.global_position.z, 1.80))
	var count := who.size()
	who.resize(6)
	for b: Dictionary in beams:
		b.old.visible = not on
		b.node.visible = on and parts_on.beams
		var inside := PackedVector4Array()       # only those standing in this window's light
		for i in count:
			for up: float in [0.2, 1.4]:
				var q: Vector3 = b.inv * (Vector3(who[i].x, who[i].y + up, who[i].z) - (b.a as Vector3))
				if q.x > -0.1 and q.x < 1.1 and q.y > -0.1 and q.y < 1.1 and q.z > 0.0 and q.z < 1.0:
					inside.append(who[i])
					break
		var many := inside.size()
		inside.resize(6)
		for m: ShaderMaterial in [b.node.material_override, b.node.material_override.next_pass]:
			m.set_shader_parameter("who", inside)
			m.set_shader_parameter("whos", many)
