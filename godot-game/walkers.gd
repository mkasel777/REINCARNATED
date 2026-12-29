# Tells the plants who is walking near you, so that flowers and grass lean out of the way and swing back slowly behind them.
extends RefCounted
const MOST := 8
const NEAR := 24.0      # people further off than this are not worth it
var tex: ImageTexture
var _img := Image.create(MOST, 2, false, Image.FORMAT_RGBAF)
var _was := {}          # person -> where the plants still remember them
var _n := -1

func _init() -> void:
	tex = ImageTexture.create_from_image(_img)

func tick(dt: float, people: Array, eye: Vector3) -> void:
	var near := []
	for p: Node3D in people:
		if not is_instance_valid(p) or not p.is_visible_in_tree() or p.global_position.distance_to(eye) > NEAR:
			_was.erase(p)
			continue
		near.append(p)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(eye) < b.global_position.distance_squared_to(eye))
	near = near.slice(0, MOST)
	for i in near.size():
		var p: Node3D = near[i]
		var at := p.global_position
		var s: Dictionary = _was.get(p, {"at": at, "k": 0.0})
		if at.distance_to(s.at) > 3.0:      # carried somewhere else, not walked
			s = {"at": at, "k": 0.0}
		s.at = at + (s.at - at).limit_length(1.5) * exp(-1.7 * dt)
		s.k = move_toward(s.k, 1.0, dt * 3.0)
		_was[p] = s
		_img.set_pixel(i, 0, Color(at.x, -at.z, at.y, s.k))
		_img.set_pixel(i, 1, Color(s.at.x, -s.at.z, s.at.y, 0.0))
	if not near.is_empty():
		tex.update(_img)
		var box := AABB(near[0].global_position, Vector3.ZERO)
		for p: Node3D in near:
			box = box.expand(p.global_position)
		var c := box.get_center()
		RenderingServer.global_shader_parameter_set("walk_in", Vector3(c.x, -c.z, Vector2(box.size.x, box.size.z).length() * 0.5 + 2.4))
	if near.size() != _n:
		_n = near.size()
		RenderingServer.global_shader_parameter_set("walk_n", _n)
