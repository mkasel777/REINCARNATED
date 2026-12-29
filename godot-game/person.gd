# One character: body, face, walking, light and shadow.
extends Node3D
signal stepped(foot: int)
const Limbs := preload("res://limbs.gd")
# size: wanted height over the model's own. June's and Esme's heights are first guesses.
# walk, run (before GROW): metres a second at which the recorded feet stay planted
const GROW := 1.08          # everyone's size against the map; heights, steps, seats and story shots all follow it
# Iris's own recordings, used instead of the poses in limbs.gd: pose -> [clip, clip while moving, metres a second its feet stay planted at]
const CLIPS := {
	"sit": ["Iris_sit"], "table": ["Iris_sit_table"], "stool": ["Iris_stool"], "bed": ["Iris_lie"],
	"crouch": ["Iris_crouch", "Iris_crouch_walk", 0.46], "wade": ["Iris_idle", "Iris_wade", 0.46, 1.75],      # arms no quicker than 1.75 times; the water hides her feet
}
const WHO := {
	"IRIS": {"file": "iris", "walk": 1.0, "run": 2.1, "skin": ["face", "lid"], "idle": "Iris_idle", "clips": CLIPS, "district": ["77", "Right"]},
	"AERO": {"file": "aero", "walk": 1.1, "run": 2.2, "skin": ["face"], "idle": "Aero_idle", "district": ["05", "Left"]},
	"JUNE": {"file": "june", "size": 1.63 / 1.90, "walk": 0.97, "run": 1.92, "skin": ["face"], "idle": "June_idle"},
	"ESME": {"file": "esme", "size": 1.73 / 1.90, "walk": 0.72, "run": 1.96, "skin": ["face"], "idle": "Esme_idle"},
}
# Mixes of the shapes in each face. Iris's "Full smile" is approved; the rest are first tries, for the story editor to refine.
const FACES := {
	"IRIS": {
		"Resting": {}, "Full smile": {"SmileFull": 1.0, "SmileEyes": 1.0, "BrowsUp": 1.0}, "Small smile": {"SmileLeft": 0.55, "SmileRight": 0.7},
		"Cold": {"EyesNarrow": 0.6, "BrowDown": 0.6, "LipPress": 0.4}, "Sad": {"Frown": 0.7, "BrowInnerUp": 0.9, "LowerLidUp": 0.2},
		"Shocked": {"EyesWide": 0.9, "BrowsUp": 1.0, "JawOpen": 0.3}, "Dazed": {"Blink": 0.35, "BrowInnerUp": 0.5}, "Asleep": {"Blink": 1.0},
		"Startled": {"EyesWide": 0.8, "BrowsUp": 0.8}, "Wary": {"EyesNarrow": 0.45, "BrowDown": 0.35, "BrowRaiseLeft": 0.4},
		"dumbfounded": {"EyesWide": 0.6, "BrowsUp": 0.8, "BrowInnerUp": 0.4}, "sarcastic": {"SmileRight": 0.6, "SmileLeft": 0.25, "EyesNarrow": 0.3, "BrowRaiseLeft": 0.8},
		"Annoyed": {"EyesNarrow": 0.45, "BrowDown": 0.7, "Frown": 0.3, "LipPress": 0.3},
	},
	"AERO": {
		"Resting": {}, "disappointed": {"Frown": 0.8, "BrowInnerUp": 0.55, "LowerLidUp": 0.3, "Blink": 0.2}, "judging": {"SneerLeft": 0.7, "BrowRaiseLeft": 0.8, "EyesNarrow": 0.45, "Frown": 0.3},
		"Annoyed": {"BrowDown": 0.8, "EyesNarrow": 0.4, "LipPress": 0.6, "Frown": 0.35}, "Shocked": {"EyesWide": 0.9, "BrowRaiseLeft": 0.9, "BrowRaiseRight": 0.9, "JawOpen": 0.2},
	},
	"JUNE": {"Resting": {}, "Small smile": {"SmileLeft": 0.5, "SmileRight": 0.5}},
	"ESME": {"Resting": {}, "Small smile": {"SmileLeft": 0.5, "SmileRight": 0.5}},
}
const MARK_OUT := 0.029
var who := "IRIS"
var face := "Resting"
var talking := 0.0          # seconds of talking left
var speed := 0.0            # how fast she is really moving
var pose := ""              # one of limbs.gd's, one of CLIPS, or none
var pose_speed := 5.0
var look_at_point: Variant = null
var limbs: Limbs
var lids := -1.0            # when 0 to 1, how far the eyes are open, for waking up
var ground_y := 0.0
var _model: Node3D
var _mesh: MeshInstance3D
var _cast: MeshInstance3D
var _dark: MeshInstance3D
var _coat: MeshInstance3D    # the pixel look, when on
var _bones: Skeleton3D
var _anim: AnimationPlayer
var _now := {}
var _blink := 2.0
var _names := []
var _feet := {}             # clip -> [times the left foot lands, times the right does]
var _was := 0.0
var _clip := ""
var _means := {}
var special := ""           # a recorded gesture to play once
var act := ""               # a recorded move being played once, start to end: sitting down, getting up, jumping in

func setup(name_: String) -> void:
	who = name_
	var w: Dictionary = WHO[who]
	_model = load("res://people/%s.glb" % w.file).instantiate()
	add_child(_model)
	_mesh = _model.find_children("*", "MeshInstance3D", true, false)[0]
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_bones = _model.find_children("*", "Skeleton3D", true, false)[0]
	for i in _mesh.get_blend_shape_count():
		_names.append(String(_mesh.mesh.get_blend_shape_name(i)))
	for n in _anim.get_animation_list():
		var a := _anim.get_animation(n)
		if n.ends_with("idle") or n.ends_with("walk") or n.ends_with("run") or w.get("clips", {}).values().any(func(c: Array) -> bool: return n in c):
			a.loop_mode = Animation.LOOP_LINEAR
		var own_face: bool = who in ["IRIS", "JUNE", "ESME"] and a.loop_mode == Animation.LOOP_NONE    # their gestures come with a face
		for i in range(a.get_track_count() - 1, -1, -1):     # faces are driven below instead
			if not own_face and a.track_get_type(i) == Animation.TYPE_BLEND_SHAPE:
				a.remove_track(i)
	_study()
	limbs = Limbs.new()
	limbs.size = -(_bones.get_bone_global_rest(_bones.find_bone("LeftFoot")).origin.y - _bones.get_bone_global_rest(_bones.find_bone("LeftUpLeg")).origin.y) / 0.648
	_bones.add_child(limbs)
	_dress(w)
	if w.has("district"):
		_mark(w.district[0], w.district[1])
	play(w.idle, 0.0)

func _dress(w: Dictionary) -> void:
	for i in _mesh.mesh.get_surface_count():
		var old := _mesh.mesh.surface_get_material(i) as BaseMaterial3D
		if old == null or old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/person.gdshader")
		m.set_shader_parameter("map", old.albedo_texture)
		m.set_shader_parameter("tint", old.albedo_color)
		m.set_shader_parameter("bump", old.normal_texture)
		m.set_shader_parameter("rough_map", old.roughness_texture)
		m.set_shader_parameter("rough", old.roughness)
		m.set_shader_parameter("metal", old.metallic)
		var n := old.resource_name.to_lower()
		m.set_shader_parameter("skin", 1.0 if w.skin.any(func(k: String) -> bool: return k in n) else 0.35 if ["body", "under_skin", "under_satin", "back_panel"].any(func(k: String) -> bool: return k in n) else 0.0)
		m.set_shader_parameter("shine", 0.9 if "eye" in n else 0.35)
		_mesh.set_surface_override_material(i, m)
	_mesh.layers = 1
	_mesh.extra_cull_margin = 1.0
	_cast = MeshInstance3D.new()
	_cast.mesh = _mesh.mesh
	_cast.skin = _mesh.skin
	_cast.layers = 2
	_cast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cast.extra_cull_margin = 6.0
	_cast.material_override = ShaderMaterial.new()
	_cast.material_override.shader = preload("res://shaders/cast.gdshader")
	_mesh.get_parent().add_child(_cast)
	_cast.transform = _mesh.transform
	_cast.skeleton = _cast.get_path_to(_bones)
	_dark = MeshInstance3D.new()
	_dark.mesh = PlaneMesh.new()
	_dark.mesh.size = Vector2(0.85, 0.7) * GROW
	_dark.layers = 2
	_dark.material_override = ShaderMaterial.new()
	_dark.material_override.shader = preload("res://shaders/contact.gdshader")
	_dark.top_level = true
	add_child(_dark)

# The pixel look, not used for now: size of the squares on the body in mm, squares across cloth and hair, squares across the face, shades.
func pixels(mm: float, cloth := 0.0, skin := 0.0, steps := 0.0) -> void:
	if mm > 0.0 and _coat == null:
		_coat = MeshInstance3D.new()
		_coat.mesh = _mesh.mesh
		_coat.skin = _mesh.skin
		_coat.layers = 2
		_coat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_coat.extra_cull_margin = 1.0
		_coat.material_override = ShaderMaterial.new()
		_coat.material_override.shader = preload("res://shaders/pixels.gdshader")
		_cast.material_override.render_priority = -2
		_dark.material_override.render_priority = -2
		_coat.material_override.render_priority = -1        # before curtains, beams and spray, after shadows on the floor
		_mesh.get_parent().add_child(_coat)
		_coat.transform = _mesh.transform
		_coat.skeleton = _coat.get_path_to(_bones)
	if _coat:
		_coat.visible = mm > 0.0
		_coat.material_override.set_shader_parameter("mm", mm)
		_coat.material_override.set_shader_parameter("steps", steps)
	for i in _mesh.mesh.get_surface_count():
		var m := _mesh.get_surface_override_material(i) as ShaderMaterial
		if m:
			var n := _mesh.mesh.surface_get_material(i).resource_name.to_lower()
			var fine: bool = ["face", "lid", "eye", "mouth", "teeth", "tongue"].any(func(k: String) -> bool: return k in n)
			m.set_shader_parameter("mosaic", skin if fine else cloth)

# The district number inked on the back of one hand.
func _mark(number: String, side: String) -> void:
	var i := _bones.find_bone(side + "Hand")
	var rest := _bones.get_bone_global_rest(i)
	var f := (rest.origin - _bones.get_bone_global_rest(_bones.find_bone(side + "ForeArm")).origin).normalized()
	var out := Vector3.RIGHT if side == "Left" else Vector3.LEFT      # arms hang at rest, so the back of the hand faces out
	out = (out - f * out.dot(f)).normalized()
	var hold := BoneAttachment3D.new()
	_bones.add_child(hold)
	hold.bone_name = side + "Hand"
	var ink := Label3D.new()
	ink.text = number
	ink.font_size = 64
	ink.outline_size = 0
	ink.font = load("res://main.gd").serif("Georgia")
	ink.pixel_size = 0.0005
	ink.modulate = Color(0.10, 0.07, 0.13, 0.82)
	ink.double_sided = false
	hold.add_child(ink)
	ink.transform = rest.affine_inverse() * Transform3D(Basis(f.cross(out), f, out), rest.origin + f * 0.055 + out * MARK_OUT)

# Learns each recorded walk: when each foot lands, and the middle of every swinging limb.
func _study() -> void:
	var size: float = WHO[who].get("size", 1.0) * GROW
	var low := INF
	for n in _anim.get_animation_list():
		if not (n.ends_with("walk") or n.ends_with("run")):
			continue
		_anim.play(n)
		var len_ := _anim.get_animation(n).length
		var h := [[], []]
		var sum := {}
		for i in 96:
			_anim.seek(len_ * i / 96.0, true)
			for f in 2:
				h[f].append(_bones.get_bone_global_pose(_bones.find_bone(["LeftToeBase", "RightToeBase"][f])).origin.y)
			for b: String in Limbs.SWING:
				var q := _bones.get_bone_pose_rotation(_bones.find_bone(b))
				var t: Quaternion = sum.get(b, q)
				if i and t.dot(q) < 0.0:
					q = -q
				sum[b] = Quaternion(t.x + q.x, t.y + q.y, t.z + q.z, t.w + q.w) if i else q
		for b: String in sum:
			sum[b] = sum[b].normalized()
		_means[n] = sum
		low = minf(low, minf(h[0].min(), h[1].min()))
		_feet[n] = _landings(n, len_)
	# Some models are centred on their hips: stand them on the floor.
	if low < -0.3:
		_model.position.y = (0.045 - low) * size
	_model.scale = Vector3.ONE * size

# A foot lands once a stride: it swings out ahead, then heel or toe first comes down to the floor.
func _landings(n: String, len_: float) -> Array:
	const N := 240
	var lands := [[], []]
	for f in 2:
		var ahead := []
		var heel := []
		var toe := []
		for i in N:
			_anim.seek(len_ * i / N, true)
			var foot := _bones.get_bone_global_pose(_bones.find_bone(["LeftFoot", "RightFoot"][f])).origin
			ahead.append(foot.z - _bones.get_bone_global_pose(_bones.find_bone("Hips")).origin.z)
			heel.append(foot.y)
			toe.append(_bones.get_bone_global_pose(_bones.find_bone(["LeftToeBase", "RightToeBase"][f])).origin.y)
		var near := floori(0.27 / len_ * N)
		for i in N:
			var top := true
			for k in range(-near, near + 1):
				var o: float = ahead[posmod(i + k, N)]
				if o > ahead[i] or (o == ahead[i] and k < 0):
					top = false
					break
			if not top:
				continue
			for k in near * 2:
				var j := (i + k) % N
				if heel[j] < heel.min() + (heel.max() - heel.min()) * 0.10 or toe[j] < toe.min() + (toe.max() - toe.min()) * 0.10 or k == near * 2 - 1:
					lands[f].append(len_ * j / N)
					break
		lands[f].sort()
	return lands

# How far through a stride a moment of a clip is: 0 as the left foot lands, 1 as it lands again.
func _through(clip: String, t: float) -> float:
	var l: Array = _feet[clip][0]
	var len_ := _anim.get_animation(clip).length
	for i in l.size():
		var a: float = l[i]
		var b: float = l[i + 1] if i + 1 < l.size() else l[0] + len_
		if fposmod(t - a, len_) < b - a:
			return fposmod(t - a, len_) / (b - a)
	return 0.0

func play(clip: String, blend := 0.25) -> void:
	if _clip != clip:
		var at := _through(_clip, _anim.current_animation_position) if _feet.has(_clip) and _feet.has(clip) else -1.0
		_clip = clip
		_anim.play(clip, blend)
		if at >= 0.0:              # from walking to running the same foot stays in front
			var l: Array = _feet[clip][0]
			_anim.seek(l[0] + at * (l[1] - l[0]), true)
		_was = _anim.current_animation_position

# A recorded move, cut to at once: its first frame is the pose she is in.
func begin(clip: String) -> void:
	special = ""
	_cut_to(clip)
	act = clip
	_anim.speed_scale = _quick()

# And on into what follows it, which starts with the move's last frame.
func follow(clip: String) -> void:
	act = ""
	_cut_to(clip)

func _cut_to(clip: String) -> void:
	_clip = clip
	_anim.speed_scale = 1.0
	_anim.play(clip, 0.0)
	_anim.seek(0.0, true)
	_was = 0.0
	limbs.stride = 1.0
	for n: String in limbs.weight:
		limbs.weight[n] = 0.0

# How much quicker than recorded a move plays. In bed her legs swing over the edge: no quicker than a person's there.
const QUICK := 1.6
const QUICK_BED := 2.0
const SWING_BED := 1.25
const SWINGS := {"Iris_lie_down": Vector2(1.95, 2.75), "Iris_get_up": Vector2(3.45, 4.15)}
func _quick() -> float:
	if act.begins_with("Iris_pool"):
		return 1.2 if act == "Iris_pool_out" else 1.0
	var when: Vector2 = SWINGS.get(act.left(-2), Vector2.ZERO)
	if when == Vector2.ZERO:
		return QUICK
	var t := act_time()
	return lerpf(QUICK_BED, SWING_BED, smoothstep(when.x - 0.25, when.x, t) * (1.0 - smoothstep(when.y, when.y + 0.25, t)))

# Seconds into the move, and how much of it has gone by. 1 once it is over.
func act_time() -> float:
	return _anim.current_animation_position if _anim.is_playing() else _anim.get_animation(act).length

func act_done() -> float:
	return act_time() / _anim.get_animation(act).length

func head_at(clip: String, part: float) -> Vector3:
	_anim.seek(_anim.get_animation(clip).length * part, true)
	return head()

func hips() -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(_bones.find_bone("Hips")).origin

# At once standing still, nothing left over from what she was doing.
func stop() -> void:
	special = ""
	act = ""
	speed = 0.0
	limbs.stride = 1.0
	limbs.creep = 0.0
	look_at_point = null
	play(WHO[who].idle, 0.0)

# Where she is in her stride.
func beat() -> float:
	return _through(_clip, _anim.current_animation_position) if _feet.has(_clip) else 0.0

# Her own eyes do not see her, but the floor still mirrors her and she keeps her shadow.
func unseen(on: bool) -> void:
	_mesh.layers = 4 if on else 1
	if _coat:
		_coat.layers = 0 if on else 2
	for ink: Label3D in _bones.find_children("*", "Label3D", true, false):
		ink.layers = _mesh.layers

func head() -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(_bones.find_bone("Head")).origin + _model.global_basis.y * 0.09

func face_way(a: float) -> void:         # the island's angle: 0 east, a quarter turn north
	rotation = Vector3(0, a + PI / 2, 0)

func _process(dt: float) -> void:
	_walk(dt)
	_expression(dt)

func _walk(dt: float) -> void:
	var w: Dictionary = WHO[who]
	var speed := self.speed / GROW          # as if she were her recorded size
	var own_clip: Array = w.get("clips", {}).get(pose, [])
	for n: String in Limbs.POSES:
		var goal := 1.0 if n == pose and own_clip.is_empty() else 0.0
		limbs.weight[n] = move_toward(limbs.weight.get(n, 0.0), goal, dt * pose_speed)
	if act != "":
		_anim.speed_scale = _quick()
		limbs.gaze = null
		limbs.lean = 0.0
		limbs.stride = 1.0
		return
	limbs.gaze = look_at_point
	limbs.creep = move_toward(limbs.creep, 1.0 if speed > 0.15 else 0.0, dt * 4.0)
	limbs.lean = lerpf(limbs.lean, 0.16 if speed > 3.4 and pose == "" else 0.0, 1.0 - exp(-6.0 * dt)) if who == "IRIS" else limbs.lean
	if special != "":
		play(special, 0.4)
		_anim.speed_scale = 1.0
		if not _anim.is_playing():
			special = ""
		limbs.stride = 1.0
		return
	if not own_clip.is_empty():           # nothing laid over these: the whole body is in the recording
		var going := own_clip.size() > 1 and speed > 0.05
		limbs.stride = 1.0
		play(own_clip[1] if going else own_clip[0], 0.35 if own_clip.size() > 1 else 0.5)
		_anim.speed_scale = minf(speed / own_clip[2], own_clip[3] if own_clip.size() > 3 else INF) if going else 1.0
		if going:
			_step()
		return
	var still := pose not in ["", "crouch"]
	if speed < 0.15 or still:
		play(w.idle)
		_anim.speed_scale = 1.0
		limbs.stride = lerpf(limbs.stride, 1.0, 1.0 - exp(-10.0 * dt))
		return
	var clip: String = w.idle.replace("idle", "run" if speed > 3.4 else "walk")
	play(clip, 0.2)
	var own: float = w.run if speed > 3.4 else w.walk
	# Going faster is mostly longer steps. Legs never turn over quicker than a person's:
	# about 145 steps a minute walking briskly, 185 running.
	var longer := clampf(pow(speed / own, 0.6), 1.0, 1.75)
	limbs.middle = _means[clip]
	limbs.stride = lerpf(limbs.stride, longer, 1.0 - exp(-8.0 * dt))
	_anim.speed_scale = minf(speed / own / limbs.stride, 1.17 if speed > 3.4 else 1.42)
	_step()

# Says when a foot lands.
func _step() -> void:
	if not _feet.has(_clip):
		return
	var clip := _clip
	var now := _anim.current_animation_position
	for f in 2:
		for t: float in _feet[clip][f]:
			if (_was < t and t <= now) or (now < _was and (t > _was or t <= now)):
				stepped.emit(f)
	_was = now

func _expression(dt: float) -> void:
	if (special != "" or act != "") and who in ["IRIS", "JUNE", "ESME"]:        # the recorded gesture moves the face
		for i in _names.size():
			_now[_names[i]] = _mesh.get_blend_shape_value(i)
		return
	var goal: Dictionary = FACES[who].get(face, {}).duplicate()
	var t := Time.get_ticks_msec() / 1000.0
	if talking > 0.0:
		talking -= dt
		goal["JawOpen"] = goal.get("JawOpen", 0.0) + maxf(0.0, sin(t * 17.0) * 0.5 + sin(t * 11.3) * 0.5) * 0.42
		goal["MouthRound"] = maxf(0.0, sin(t * 7.1)) * 0.45
	if look_at_point != null:
		var d := (global_basis.inverse() * ((look_at_point as Vector3) - head())).normalized()
		var side := clampf(atan2(d.x, d.z) * 0.35, -0.5, 0.5)      # the head has done most of the turning
		goal["LookLeft"] = clampf(side / 0.6, 0.0, 0.8)
		goal["LookRight"] = clampf(-side / 0.6, 0.0, 0.8)
		goal["LookUp"] = clampf(asin(clampf(d.y, -1, 1)) * 0.5, 0.0, 0.6)
		goal["LookDown"] = clampf(-asin(clampf(d.y, -1, 1)) * 0.5, 0.0, 0.6)
	_blink -= dt
	if _blink < -0.16:
		_blink = randf_range(1.8, 5.0)
	var shut := sin(clampf(-_blink / 0.16, 0.0, 1.0) * PI)
	for i in _names.size():
		var n: String = _names[i]
		_now[n] = lerpf(_now.get(n, 0.0), goal.get(n, 0.0), 1.0 - exp(-(28.0 if n in ["JawOpen", "MouthRound"] else 9.0) * dt))
		var v: float = _now[n]
		if n == "Blink":
			v = 1.0 - lids if lids >= 0.0 else maxf(v, shut)
		elif n == "BlinkSmile":
			v = shut * _now.get("SmileFull", 0.0)
		_mesh.set_blend_shape_value(i, v)

# Light from the place she stands in: base is what falls on the floor there, key the way to the sun.
func light(base: Vector3, key: Vector3, warm: float, plane := true) -> void:
	var l := base.dot(Vector3(0.3, 0.59, 0.11))
	var soft := base.lerp(Vector3.ONE * l, 0.75)
	_mesh.set_instance_shader_parameter("up_light", soft * 0.62)
	_mesh.set_instance_shader_parameter("down_light", soft * Vector3(1.05, 0.96, 0.88) * 0.34)
	_mesh.set_instance_shader_parameter("rim_light", soft * Vector3(0.95, 0.92, 1.2) * 0.55)
	_cast.visible = plane and warm > 0.05
	_cast.set_instance_shader_parameter("way", Vector3(key.x, maxf(key.y, 0.35), key.z))
	_cast.set_instance_shader_parameter("floor_y", ground_y)
	_cast.set_instance_shader_parameter("shade", Vector3.ONE.lerp(Vector3(0.60, 0.60, 0.68), warm))
	_dark.visible = plane
	var under := hips() if act != "" else global_position        # those moves carry her away from the point she is placed at
	_dark.global_position = Vector3(under.x, ground_y + 0.016, under.z)
