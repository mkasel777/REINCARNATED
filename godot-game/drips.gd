# Water running off Iris after the pool. It gathers at the ends of her hair, her fingertips and her hem, swells into a bead, lets go,
# falls as a thin clear streak, breaks where it lands and leaves a wet spot that dries.
extends Node3D

var game: Node

# Where water hangs, in the space of each bone. Made with the hang test; run it again if her shape changes.
const POINTS := {
	"Braid_8": [Vector3(0.001, 0.088, -0.012)],
	"Hair1_5": [Vector3(-0.026, 0.045, -0.022), Vector3(-0.055, 0.031, -0.068)],
	"Hair1_6": [Vector3(-0.001, 0.024, -0.025), Vector3(-0.01, -0.027, -0.068), Vector3(-0.001, 0.016, -0.028), Vector3(0.007, 0.065, -0.013), Vector3(0.025, 0.102, 0.014), Vector3(0.034, 0.05, -0.029), Vector3(0.039, 0.088, -0.031)],
	"Hair2_5": [Vector3(-0.028, 0.07, 0.013)],
	"Hair2_6": [Vector3(0.003, 0.039, 0.02), Vector3(0.023, 0.091, 0.01), Vector3(-0.001, 0.045, 0.008), Vector3(-0.007, 0.013, 0.023), Vector3(-0.001, -0.013, -0.05), Vector3(-0.024, -0.002, -0.016), Vector3(0.038, 0.108, 0.028)],
	"Hair3_5": [Vector3(-0.022, 0.041, 0.056)],
	"Hair3_6": [Vector3(-0.023, 0.03, 0.01), Vector3(0.013, 0.087, -0.011), Vector3(0.016, 0.054, 0.022), Vector3(0.027, 0.091, 0.001), Vector3(0.028, 0.072, 0.018)],
	"Hair4_5": [Vector3(-0.022, 0.056, 0.051), Vector3(-0.024, 0.063, 0.022)],
	"Hair4_6": [Vector3(-0.001, 0.079, -0.004), Vector3(0.031, 0.014, 0.022), Vector3(0.0, 0.089, -0.015)],
	"Hair5_5": [Vector3(-0.023, 0.046, 0.059)],
	"Hair5_6": [Vector3(-0.006, 0.036, 0.018), Vector3(-0.033, 0.09, -0.005), Vector3(-0.018, 0.087, -0.007), Vector3(0.014, 0.034, 0.002)],
	"Hair6_5": [Vector3(0.013, 0.068, -0.045), Vector3(0.026, 0.046, 0.023)],
	"Hair6_6": [Vector3(0.002, 0.035, 0.017), Vector3(-0.018, 0.063, 0.027), Vector3(-0.024, 0.092, 0.011), Vector3(0.022, -0.008, -0.012), Vector3(0.003, 0.031, 0.013), Vector3(-0.032, 0.094, 0.03), Vector3(0.001, 0.012, -0.053)],
	"Hair7_5": [Vector3(0.054, 0.017, -0.064), Vector3(0.022, 0.041, -0.023)],
	"Hair7_6": [Vector3(-0.026, 0.104, 0.015), Vector3(-0.01, 0.066, -0.013), Vector3(0.002, 0.021, -0.023), Vector3(0.005, -0.022, -0.067), Vector3(-0.041, 0.088, -0.03), Vector3(-0.036, 0.056, -0.025), Vector3(-0.002, 0.018, -0.025)],
	"LeftHandIndex3": [Vector3(-0.007, 0.039, 0.003)],
	"LeftHandMiddle3": [Vector3(-0.007, 0.04, 0.002)],
	"LeftHandPinky3": [Vector3(-0.001, 0.033, -0.013)],
	"LeftHandRing3": [Vector3(-0.007, 0.041, -0.011)],
	"LeftUpLeg": [Vector3(0.048, 0.127, -0.091), Vector3(0.005, 0.131, -0.113), Vector3(0.079, 0.123, -0.018)],
	"RightHandIndex3": [Vector3(0.003, 0.035, 0.004)],
	"RightHandMiddle3": [Vector3(0.005, 0.039, -0.002)],
	"RightHandPinky3": [Vector3(0.002, 0.029, -0.001)],
	"RightHandRing3": [Vector3(0.008, 0.035, -0.001)],
	"RightUpLeg": [Vector3(-0.047, 0.128, -0.1), Vector3(-0.009, 0.133, -0.115), Vector3(-0.087, 0.123, -0.015)],
}
const MOST := 700          # drops in the air
const SPOTS := 1400        # wet spots kept
const WATER := 0.061       # the pool's surface
const THIN := 0.0025       # a bead when it lets go, metres across half its middle

var _tips := []            # bone, place, how much runs here, water gathered 0 to 1, size it lets go at, where it was
var _air := []             # place, speed, size, floor, kind: 0 a drop, 1 a speck off the ground
var _beads: MultiMesh
var _spots: MultiMesh
var _next := 0
var _clock := 0.0
var _rings := 0.0
var _zone := ""

func _ready() -> void:
	_beads = _many("drop", QuadMesh.new(), 1)
	_beads.instance_count = MOST + 128
	_beads.visible_instance_count = 0
	var flat := QuadMesh.new()
	flat.orientation = PlaneMesh.FACE_Y
	_spots = _many("wetspot", flat, -1)
	_spots.instance_count = SPOTS
	_forget()

func _many(shader: String, mesh: Mesh, order: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = mesh
	m.custom_aabb = AABB(Vector3.ONE * -500, Vector3.ONE * 1000)
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = load("res://shaders/%s.gdshader" % shader)
	node.material_override.render_priority = order
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = 2
	node.visible = false
	add_child(node)
	return m

func _forget() -> void:
	_air.clear()
	_beads.visible_instance_count = 0
	for i in SPOTS:
		_spots.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	for t: Array in _tips:
		t[5] = Vector3.INF
	get_child(1).visible = false
	_clock = 0.0

func count() -> int:
	return _air.size()

# since: seconds out of the water, left: seconds until she is dry (0: nothing runs any more).
func run(dt: float, since: float, left: float, feet: float) -> void:
	if game.player.zone != _zone:
		_zone = game.player.zone
		_forget()
	_clock += dt
	_rings -= dt
	var body: Skeleton3D = game.iris._bones
	if _tips.is_empty():
		for n: String in POINTS:
			var b := body.find_bone(n)
			if b < 0: continue
			for p: Vector3 in POINTS[n]:
				# a few locks carry most of it; hands and hem less
				var much := (0.2 + 4.0 * pow(randf(), 5.0)) if n.begins_with("Hair") else 1.5 if n.begins_with("Braid") else 0.45
				_tips.append([b, p, much, randf(), randf_range(0.8, 1.2), Vector3.INF])
	var hang := []
	if left > 0.0 and dt > 0.0:
		# pours at first, then drips, then a last drop now and again
		var rate := 1.9 * minf(1.0, left / 10.0) * minf(1.0, left / 10.0) + 9.0 * exp(-since / 0.9) + 1.5 * exp(-since / 5.0)
		var eye: Vector3 = game.cam.global_position
		var at_: Transform3D = body.global_transform
		for t: Array in _tips:
			var p: Vector3 = at_ * body.get_bone_global_pose(t[0]) * t[1]
			var v: Vector3 = Vector3.ZERO if t[5] == Vector3.INF else (p - t[5]) / dt
			t[5] = p
			if v.length() > 6.0: v = Vector3.ZERO         # she was put somewhere else
			if Settings.saved.eyes and p.distance_to(eye) < 0.45: continue
			if p.y < WATER and _pool(p): continue          # still under water
			t[3] += dt * rate * t[2] * (1.0 + 0.5 * minf(v.length(), 3.0))         # moving shakes it loose
			var fell := 0
			while t[3] >= 1.0 and fell < 3:
				t[3] -= 1.0
				fell += 1
				if _air.size() < MOST:
					# when it pours, the water that let go a moment earlier in this frame is a little further down
					var ago := dt * randf()
					var side := Vector3(randf_range(-0.05, 0.05), 0, randf_range(-0.05, 0.05))
					var u: Vector3 = v * 0.8 + side + Vector3(0, -9.8 * ago, 0)
					_air.append([p + Vector3(0, -THIN, 0) + u * ago * 0.5, u, THIN * t[4] * (0.75 if rate > 8.0 else 1.0), _under(p, v, feet), 0])
				t[4] = randf_range(0.6, 1.3)
			t[3] = minf(t[3], 1.0)
			if t[3] > 0.15:
				hang.append([p, THIN * t[4] * pow(t[3], 0.4), t[3]])
	var n := 0
	for h: Array in hang:                                    # beads on her, stretching just before they let go
		var r: float = h[1]
		var long := 1.0 + 0.7 * smoothstep(0.75, 1.0, h[2])
		_beads.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * r), h[0] + Vector3(0, -r * long * 0.7, 0)))
		_beads.set_instance_custom_data(n, Color(0, -1, 0, long))
		n += 1
	for i in range(_air.size() - 1, -1, -1):
		var d: Array = _air[i]
		d[1].y -= 9.8 * dt
		d[0] += d[1] * dt
		if d[0].y <= d[3]:
			_land(d)
			_air[i] = _air[-1]
			_air.pop_back()
	for d: Array in _air:
		if n >= _beads.instance_count: break
		_beads.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * d[2]), d[0]))
		_beads.set_instance_custom_data(n, Color(d[1].x, d[1].y, d[1].z, 0.0))
		n += 1
	_beads.visible_instance_count = n
	get_child(0).visible = n > 0
	(get_child(1) as MultiMeshInstance3D).material_override.set_shader_parameter("clock", _clock)

func _pool(p: Vector3) -> bool:
	var q: Dictionary = game.ground.j.swim
	return _zone == "island" and absf(p.x - q.x) < q.hx and absf(-p.z - q.y) < q.hy

# What a drop will meet: the floor, the seat under her, or the pool.
func _under(p: Vector3, v: Vector3, feet: float) -> float:
	var t := sqrt(maxf(0.0, p.y - feet) / 4.9)
	var to := p + v * 0.8 * t
	if _pool(to): return WATER
	return game.ground.height(_zone, to.x, -to.z, feet) + 0.012

func _land(d: Array) -> void:
	if d[4] == 1: return
	var p := Vector3(d[0].x, d[3], d[0].z)
	if _pool(p) and d[3] == WATER:
		if _rings <= 0.0:
			_rings = 0.22
			game.world.ring(p.x, -p.z, 0.035)
	else:
		# spots grow with the drop; many together run into one puddle
		var size: float = d[2] / THIN * randf_range(0.013, 0.027)
		_spots.set_instance_transform(_next, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * size * 2.6), p + Vector3(0, 0.0004 * (_next % 12), 0)))
		_spots.set_instance_custom_data(_next, Color(_clock, randf_range(9.0, 17.0), randf() * 20.0, 0))
		_next = (_next + 1) % SPOTS
		get_child(1).visible = true
	if _air.size() < MOST and randf() < 0.6:
		for i in randi_range(2, 4):                          # a tiny crown
			var a := randf() * TAU
			var o := randf_range(0.2, 0.7)
			_air.append([p + Vector3(0, 0.004, 0), Vector3(cos(a) * o, randf_range(0.4, 1.15), sin(a) * o), d[2] * randf_range(0.25, 0.45), d[3], 1])
