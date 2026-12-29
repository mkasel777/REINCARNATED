# The pool's surface, worked out as real waves on the graphics chip: whoever wades pushes water ahead, leaves a wake, and the waves come back off the walls.
# Hands moving through the surface make small waves of their own and throw up a few drops.
extends Node
const POOL := Rect2(-132.6, -8.5, 9.2, 19.0)      # x and north
const CELL := 0.04
const TOP := 0.06                  # height of the water
const STEP := 1.0 / 60.0           # each is worked out in two halves
const MOST := 12
const REST := 9.0                  # seconds until the water lies still again
const PARTS := {"Hips": [0.20, 0.24], "LeftHand": [0.075, 0.13], "RightHand": [0.075, 0.13]}      # how wide, how much water it pushes aside
const CODE := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(rgba16f, set = 0, binding = 0) uniform readonly image2D was;
layout(rgba16f, set = 0, binding = 1) uniform writeonly image2D now;
layout(std430, set = 0, binding = 2) readonly buffer Who { vec4 who[]; };      // from, to; how wide, how much, foam, 1 = something that fell in
layout(push_constant) uniform P { ivec2 size; float cell; float dt; float a; float b; int n; float first; } p;
float lump(vec2 at, vec2 c, float r) { vec2 d = (at - c) / r; return exp(-dot(d, d)); }
void main() {
	ivec2 i = ivec2(gl_GlobalInvocationID.xy), m = p.size - 1; if (any(greaterThan(i, m))) return;
	vec4 c = imageLoad(was, i), l = imageLoad(was, max(i - ivec2(1, 0), ivec2(0))), r = imageLoad(was, min(i + ivec2(1, 0), m)), d = imageLoad(was, max(i - ivec2(0, 1), ivec2(0))), u = imageLoad(was, min(i + ivec2(0, 1), m));
	vec4 lap = l + r + d + u - 4.0 * c; float h = c.x, v = c.y, f = c.z, k = p.dt / (p.cell * p.cell);
	v += lap.x * 1.35 * 1.35 * k + lap.y * 0.0016 * k; v *= exp(-0.55 * p.dt); h += v * p.dt; h *= exp(-0.25 * p.dt);
	f = (f + lap.z * 0.004 * k) * exp(-1.5 * p.dt);
	vec2 at = (vec2(i) + 0.5) * p.cell;
	for (int j = 0; j < p.n; j++) {
		vec4 w = who[j * 2], q = who[j * 2 + 1];
		if (q.w > 0.5) { float s = lump(at, w.zw, q.x) * p.first; h -= q.y * s; f = max(f, q.z * s); continue; }
		vec2 from = mix(w.xy, w.zw, p.a), to = mix(w.xy, w.zw, p.b), go = to - from;
		h += q.y * (lump(at, to, q.x) - lump(at, from, q.x)); f = max(f, q.z * lump(at, to, q.x * 1.35));
	}
	imageStore(now, i, vec4(clamp(h, -0.4, 0.4), clamp(v, -8.0, 8.0), clamp(f, 0.0, 1.0), 0.0));
}"""
var looks: ShaderMaterial          # the pool water's
var drop := Callable()             # throws one drop: where, how fast, size, seconds, mist
var _rd: RenderingDevice
var _size := Vector2i((POOL.size / CELL).round())
var _tex := [RID(), RID()]
var _sets := [RID(), RID()]
var _who := RID()
var _shader := RID()
var _pipe := RID()
var _show := Texture2DRD.new()
var _been := {}                    # person -> what the water knows of them
var _fell := []
var _left := 0.0
var _wake := 0.0

func _ready() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd:
		RenderingServer.call_on_render_thread(_make)

func _make() -> void:
	var src := RDShaderSource.new()
	src.source_compute = CODE
	var spirv := _rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error("ripples: " + spirv.compile_error_compute)
		_rd = null
		return
	_shader = _rd.shader_create_from_spirv(spirv)
	_pipe = _rd.compute_pipeline_create(_shader)
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.width = _size.x
	f.height = _size.y
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	for i in 2:
		_tex[i] = _rd.texture_create(f, RDTextureView.new())
		_rd.texture_clear(_tex[i], Color(0, 0, 0, 0), 0, 1, 0, 1)
	_who = _rd.storage_buffer_create(MOST * 32)
	for i in 2:
		var all: Array[RDUniform] = []
		for b in 3:
			var q := RDUniform.new()
			q.binding = b
			q.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER if b == 2 else RenderingDevice.UNIFORM_TYPE_IMAGE
			q.add_id(_who if b == 2 else _tex[(i + b) % 2])
			all.append(q)
		_sets[i] = _rd.uniform_set_create(all, _shader, 0)
	_show.texture_rd_rid = _tex[0]

func _exit_tree() -> void:
	if _rd and _shader.is_valid():
		_show.texture_rd_rid = RID()
		for r: RID in [_sets[0], _sets[1], _pipe, _shader, _who, _tex[0], _tex[1]]:
			_rd.free_rid(r)

func works() -> bool:
	return _rd != null and looks != null

# Something heavy falls in. s as in world.gd: 0.7 stepping in, 1.3 a running jump.
func fall(x: float, y: float, s: float) -> void:
	if POOL.has_point(Vector2(x, y)) and _fell.size() < 4:
		_fell.append([Vector2(x, y) - POOL.position, 0.42, 0.16 * s, minf(1.0, s)])
		_wake = REST

func tick(dt: float, people: Array, here: bool) -> void:
	if not works() or dt <= 0.0:
		return
	var list := []
	for p in people:
		if not is_instance_valid(p):
			_been.erase(p)
			continue
		var at: Vector3 = p.global_position
		if not here or not p.is_visible_in_tree() or not POOL.has_point(Vector2(at.x, -at.z)) or at.y > TOP - 0.3:
			_been.erase(p)
			continue
		_wake = REST
		if not _been.has(p):
			var b: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
			var parts := []
			for n: String in PARTS:
				parts.append({"bone": b.find_bone(n), "r": PARTS[n][0], "much": PARTS[n][1], "hand": n != "Hips", "at": Vector3.INF, "drawn": Vector2.INF, "owed": 0.0})
			_been[p] = {"bones": b, "parts": parts}
		var bones: Skeleton3D = _been[p].bones
		for q: Dictionary in _been[p].parts:
			if q.bone < 0:
				continue
			var now: Vector3 = bones.global_transform * bones.get_bone_global_pose(q.bone).origin
			if q.at == Vector3.INF or now.distance_to(q.at) > 1.5:      # just arrived
				q.at = now
				q.drawn = Vector2.INF
			var v: Vector3 = (now - q.at) / dt
			if q.hand:
				_hand(q, now, v, dt)
			q.at = now
			q.speed = v.length()
			list.append(q)
	if _wake <= 0.0:
		return
	_wake -= dt
	looks.set_shader_parameter("rip_on", clampf(_wake / 2.0, 0.0, 1.0))
	looks.set_shader_parameter("rip", _show)
	_left = minf(_left + dt, STEP * 3.0)
	var steps := int(_left / STEP)
	if steps == 0:
		return
	_left -= steps * STEP
	var data := PackedFloat32Array()
	for q: Dictionary in list:
		var to := Vector2(q.at.x, -q.at.z) - POOL.position
		var from: Vector2 = to if q.drawn == Vector2.INF else q.drawn
		q.drawn = to
		var in_ := clampf(1.0 - absf(q.at.y - TOP) / 0.16, 0.0, 1.0) if q.hand else 1.0      # a hand counts only near the surface
		data.append_array([from.x, from.y, to.x, to.y, q.r, q.much * in_, in_ * smoothstep(0.35, 1.6, q.speed) * (1.0 if q.hand else 0.7), 0.0])
	for d: Array in _fell:
		data.append_array([0.0, 0.0, d[0].x, d[0].y, d[1], d[2], d[3], 1.0])
	_fell.clear()
	data.resize(mini(data.size(), MOST * 8))
	RenderingServer.call_on_render_thread(_run.bind(data, steps * 2))

# Drops off a hand that moves through the surface, or slaps it.
func _hand(q: Dictionary, now: Vector3, v: Vector3, dt: float) -> void:
	if not drop.is_valid():
		return
	var speed := v.length()
	var low: float = now.y - TOP - 0.05      # the wrist is a little above the fingers
	var was: float = q.at.y - TOP - 0.05
	if speed > 0.25 and absf(low) < 0.13:
		q.owed += dt * minf(speed, 2.5) * 42.0
	if (low > 0.0) != (was > 0.0) and speed > 0.2:
		q.owed += 5.0 + 6.0 * minf(speed, 2.0)
	while q.owed >= 1.0:
		q.owed -= 1.0
		var a := randf() * TAU
		var o := randf_range(0.10, 0.45)
		var out := Vector3(cos(a), 0, sin(a))
		var k := minf(speed, 2.0)
		drop.call(Vector3(now.x, TOP + 0.02, now.z) + out * 0.07, Vector3(v.x, 0, v.z) * randf_range(0.25, 0.75) + out * o + Vector3(0, randf_range(0.55, 1.15) * (0.8 + 0.5 * k), 0), randf_range(0.007, 0.018), 3.0, false)

func _run(data: PackedFloat32Array, n: int) -> void:
	if _rd == null or not _pipe.is_valid():
		return
	if not data.is_empty():
		_rd.buffer_update(_who, 0, data.size() * 4, data.to_byte_array())
	for i in n:
		var c := PackedByteArray()
		c.resize(32)
		c.encode_s32(0, _size.x)
		c.encode_s32(4, _size.y)
		c.encode_float(8, CELL)
		c.encode_float(12, STEP * 0.5)
		c.encode_float(16, float(i) / n)
		c.encode_float(20, float(i + 1) / n)
		c.encode_s32(24, data.size() / 8)
		c.encode_float(28, 1.0 if i == 0 else 0.0)
		var l := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(l, _pipe)
		_rd.compute_list_bind_uniform_set(l, _sets[i % 2], 0)
		_rd.compute_list_set_push_constant(l, c, 32)
		_rd.compute_list_dispatch(l, ceili(_size.x / 8.0), ceili(_size.y / 8.0), 1)
		_rd.compute_list_end()
