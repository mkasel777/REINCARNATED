# Poses laid over the recorded walking: longer strides, sitting, crouching, lying, reaching, looking.
# Directions are the body's own: x to the left hand, y up, z ahead.
extends SkeletonModifier3D
const LEGS := ["LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg"]
const SWING := ["LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg", "LeftArm", "RightArm"]
# for each pose: thigh, shin, upper arm, forearm (for the left side; the right mirrors it), how far the hips sink, how far the back leans
const POSES := {
	"sit": [Vector3(0.12, -0.06, 1), Vector3(0.02, -1, 0.06), Vector3(0.22, -1, 0.22), Vector3(-0.22, -0.35, 1), 0.27, 0.04],
	"floor": [Vector3(0.14, 0.42, 1), Vector3(0.05, -0.62, 1), Vector3(0.40, -1, -0.55), Vector3(0.10, -1, -0.10), 0.66, -0.20],
	"crouch": [Vector3(0.22, -0.40, 0.9), Vector3(0.0, -0.85, -0.55), Vector3(0.20, -0.9, 0.35), Vector3(-0.15, -0.3, 1), 0.25, 0.42],
	"air": [Vector3(0.08, -0.85, 0.55), Vector3(0.0, -0.75, -0.65), Vector3(0.75, -0.55, 0.10), Vector3(0.45, -0.35, 0.60), 0.0, 0.10],
	"lie": [Vector3(0.10, -1, 0.02), Vector3(0.02, -1, -0.02), Vector3(0.42, -1, -0.10), Vector3(0.18, -1, 0.18), 0.0, 0.0],
	"swim": [Vector3(0.10, -1, 0.10), Vector3(0.03, -1, -0.12), Vector3(0.7, 0.2, 0.7), Vector3(0.1, 0.2, 1), 0.0, -0.35],
	"hop": [Vector3(0.10, -0.9, 0.30), Vector3(0.0, -0.9, -0.40), Vector3(0.45, -0.8, 0.10), Vector3(0.25, -0.5, 0.60), 0.0, 0.15],
}
var weight := {}           # pose -> how much of it, 0 to 1
var stride := 1.0          # how much longer than recorded her steps are
var middle := {}           # the average of each swinging bone over the walk
var reach := {"Left": [Vector3.ZERO, 0.0], "Right": [Vector3.ZERO, 0.0]}   # world point, how much
var twist := 0.0          # left hand held up, its back shown
var gaze: Variant = null   # world point the head turns to
var lean := 0.0
var creep := 0.0           # moving while crouched, 0 to 1
var size := 1.0            # leg length against Iris's
var time := 0.0
var _turn := Vector2.ZERO
var _id := {}
var last_dt := 0.016

func bone(n: String) -> int:
	if not _id.has(n):
		_id[n] = get_skeleton().find_bone(n)
	return _id[n]

func _aim(s: Skeleton3D, b: String, child: String, to: Vector3, w: float) -> void:
	if w <= 0.001:
		return
	var i := bone(b)
	var p := s.get_bone_global_pose(i)
	var now := (s.get_bone_global_pose(bone(child)).origin - p.origin).normalized()
	var q := Quaternion(now, to.normalized())
	p.basis = Basis(Quaternion.IDENTITY.slerp(q, w)) * p.basis
	s.set_bone_global_pose(i, p)

func _spin(s: Skeleton3D, b: String, axis: Vector3, a: float) -> void:
	var i := bone(b)
	var p := s.get_bone_global_pose(i)
	p.basis = Basis(axis, a) * p.basis
	s.set_bone_global_pose(i, p)

func _sink(s: Skeleton3D, by: Vector3) -> void:
	var p := s.get_bone_global_pose(bone("Hips"))
	p.origin += by
	s.set_bone_global_pose(bone("Hips"), p)

func _lowest(s: Skeleton3D) -> float:
	return minf(s.get_bone_global_pose(bone("LeftToeBase")).origin.y, s.get_bone_global_pose(bone("RightToeBase")).origin.y)

func _process_modification_with_delta(dt: float) -> void:
	last_dt = dt
	time += dt
	var s := get_skeleton()
	if stride > 1.01 and not middle.is_empty():
		var was := _lowest(s)
		for b: String in SWING:
			var m: Quaternion = middle[b]
			var d := (m.inverse() * s.get_bone_pose_rotation(bone(b))).normalized()
			if d.w < 0.0:
				d = -d
			var k := stride if b.ends_with("Leg") else 1.0 + (stride - 1.0) * 0.6
			s.set_bone_pose_rotation(bone(b), (m * Quaternion(d.get_axis().normalized() if d.get_angle() > 0.0001 else Vector3.UP, d.get_angle() * k)).normalized())
		_sink(s, Vector3(0, was - _lowest(s), 0))
	for n: String in weight:
		var w: float = weight[n]
		if w <= 0.001:
			continue
		var p: Array = POSES[n]
		var steps := n == "crouch"        # creeping along: bent legs that still take steps
		var floor_ := _lowest(s)
		if not steps:
			_sink(s, Vector3(0, -p[4] * size * w, 0))
		if p[5] != 0.0:
			for b in ["Spine02", "Spine01", "Spine"]:
				_spin(s, b, Vector3.RIGHT, p[5] * w / 3.0)
		for side in ["Left", "Right"]:
			var f := Vector3(1 if side == "Left" else -1, 1, 1)
			var beat := Vector3.ZERO
			if n == "swim":       # legs flutter, arms sweep round
				beat = Vector3(0, 0, sin(time * 7.0 + (0.0 if side == "Left" else PI)) * 0.28)
			_aim(s, side + "UpLeg", side + "Leg", p[0] * f + beat, w * (1.0 - 0.45 * creep if steps else 1.0))
			_aim(s, side + "Leg", side + "Foot", p[1] * f + beat * 0.6, w * (1.0 - 0.45 * creep if steps else 1.0))
			var arm := Vector3.ZERO
			if n == "swim":
				var t := time * 3.2
				arm = Vector3(sin(t) * 0.5, sin(t) * -0.4, cos(t) * 0.6)
			_aim(s, side + "Arm", side + "ForeArm", (p[2] + arm) * f, w)
			_aim(s, side + "ForeArm", side + "Hand", (p[3] + arm * 0.7) * f, w)
		if steps:
			_sink(s, Vector3(0, floor_ - _lowest(s), 0))
	if absf(lean) > 0.001:
		for b in ["Spine02", "Spine01", "Spine"]:
			_spin(s, b, Vector3.RIGHT, lean / 3.0)
	var back := s.global_transform.affine_inverse()
	for side: String in reach:
		var w: float = reach[side][1]
		if w > 0.001:
			_reach(s, side, back * (reach[side][0] as Vector3), w)
	if twist > 0.01:
		_show_hand(s)
	# the head follows what matters, as far as a neck can
	var want := Vector2.ZERO
	if gaze != null:
		var h := s.get_bone_global_pose(bone("Head"))
		var d := (back * (gaze as Vector3) - h.origin - Vector3(0, 0.1, 0)).normalized()
		want = Vector2(atan2(d.x, d.z), asin(clampf(d.y, -1, 1)))
		want = Vector2(clampf(want.x, -1.0, 1.0), clampf(want.y, -0.55, 0.6)) if absf(want.x) < 1.9 else Vector2.ZERO
	_turn = _turn.lerp(want, 1.0 - exp(-5.0 * dt))
	if _turn.length() > 0.002:
		for b in ["neck", "Head"]:
			_spin(s, b, Vector3.UP, _turn.x * 0.42)
			_spin(s, b, Basis(Vector3.UP, _turn.x) * Vector3.RIGHT, -_turn.y * 0.42)

func _reach(s: Skeleton3D, side: String, to: Vector3, w: float) -> void:
	var a := s.get_bone_global_pose(bone(side + "Arm")).origin
	var e := s.get_bone_global_pose(bone(side + "ForeArm")).origin
	var h := s.get_bone_global_pose(bone(side + "Hand")).origin
	var l1 := a.distance_to(e)
	var l2 := e.distance_to(h)
	var d := clampf(a.distance_to(to), absf(l1 - l2) + 0.02, (l1 + l2) * 0.995)
	var dir := (to - a).normalized()
	var c := clampf((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	var pole := Vector3(0.35 if side == "Left" else -0.35, -1, -0.25)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var elbow := a + dir * c * l1 + pole * sqrt(1 - c * c) * l1
	_aim(s, side + "Arm", side + "ForeArm", elbow - a, w)
	var e2 := s.get_bone_global_pose(bone(side + "ForeArm")).origin
	_aim(s, side + "ForeArm", side + "Hand", a + dir * d - e2, w)

# Fingers up, back of the hand to whoever is in front.
func _show_hand(s: Skeleton3D) -> void:
	var i := bone("LeftHand")
	var p := s.get_bone_global_pose(i)
	var rest := s.get_bone_global_rest(i)
	var f := (s.get_bone_global_rest(bone("LeftHand")).origin - s.get_bone_global_rest(bone("LeftForeArm")).origin).normalized()
	# At rest the arm hangs: the back of the left hand faces out, to +x.
	var out := (Vector3.RIGHT - f * f.x).normalized()
	var from := Basis(f, out, f.cross(out))
	var up := Vector3(-0.25, 0.9, 0.15).normalized()
	var ahead := (Vector3(-0.1, 0, 1) - up * up.dot(Vector3(-0.1, 0, 1))).normalized()
	var to := Basis(up, ahead, up.cross(ahead)) * from.inverse() * rest.basis.orthonormalized()
	p.basis = Basis(p.basis.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), twist)).scaled(p.basis.get_scale())
	s.set_bone_global_pose(i, p)
