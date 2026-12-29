# Acts the town hall scene out with real characters, seen from outside: Iris on the left, the camera beside or behind her.
# Spots are the island's own way round: x east, y north, z up. Iris wakes facing north, towards the statue.
extends Node
const G := preload("res://person.gd").GROW     # shots and spots spread out from her as everyone grows
const N := PI / 2
const SOUTH := -PI / 2
const HER := Vector2(0.0, -2.5)          # where she stands
const HIM := Vector2(0.95, -1.15)
var game: Node
var iris: Node3D
var aero: Node3D
var on := false
var catch_up: Array = []
var cam := {"p": Vector3(0, 2, 3), "to": Vector3.ZERO, "fov": 50.0}
var _from := {}
var _to := {}
var _k := 1.0
var _secs := 1.0
var _shake := 9.0
var _lean := Vector2.ZERO
var her := {"at": HER, "way": N, "pose": "", "lie": 0.0}
var him := {"at": Vector2(0.9, -16), "way": SOUTH, "seen": false}
var _goto := []            # [person dictionary, target, speed, final way]
var _lie := 0.0
var _hand := 0.0
var _show := 0.0
var _him_lean := 0.0
var time := 0.0
var behind := false        # the shoulder view follows her
var _shot := ""

func enter() -> void:
	on = true
	game.world.show_place("hall", "sunrise")
	game.world.set_hour("day", true)
	if not aero:
		aero = game.add_person("AERO")
		aero.stepped.connect(func(f: int) -> void:
			if on and _walking(him): game.sounds.step("AERO", f, "glass", 0.95, aero.global_position.distance_to(game.cam.global_position)))
	iris.visible = true
	game.player.on = false
	_reset()

func leave() -> void:
	on = false
	if aero:
		aero.visible = false
	iris.limbs.reach.Left[1] = 0.0
	iris.limbs.reach.Right[1] = 0.0
	iris.lids = -1.0
	iris.look_at_point = null

func _reset() -> void:
	her = {"at": Vector2(0, -1.3), "way": N, "pose": "lie", "speed": 0.0}
	him = {"at": Vector2(0.95, -1.25), "way": -2.2, "seen": false, "speed": 0.0}
	_goto.clear()
	_lie = 1.0
	_hand = 0.0
	_show = 0.0
	_him_lean = 0.0
	iris.face = "Asleep"
	iris.lids = 0.0
	aero.face = "Resting"
	for n in iris.limbs.weight:
		iris.limbs.weight[n] = 1.0 if n == "lie" else 0.0

# After skipping: put everyone where the scene so far would have left them.
func place() -> void:
	_reset()
	iris.lids = 1.0
	for b: Dictionary in catch_up:
		begin(b, true)
	while not _goto.is_empty():
		var g: Array = _goto.pop_front()
		g[0].at = g[1]
		g[0].way = g[3]
	_lie = 1.0 if her.pose == "lie" else 0.0
	for n in iris.limbs.weight:
		iris.limbs.weight[n] = 1.0 if n == her.pose else 0.0
	game.sounds.hush()
	_k = 1.0

func eyes(k: float) -> void:             # two heavy blinks, then awake
	var key := [[0.0, 0.0], [0.28, 0.0], [0.38, 0.3], [0.46, 0.0], [0.52, 0.0], [0.64, 0.55], [0.72, 0.12], [0.9, 1.0], [1.0, 1.0]]
	for i in range(1, key.size()):
		if k <= key[i][0]:
			iris.lids = lerpf(key[i - 1][1], key[i][1], smoothstep(key[i - 1][0], key[i][0], k))
			return
	iris.lids = 1.0

func talk(who: String, secs: float) -> void:
	iris.talking = secs if who == "IRIS" else 0.0
	if aero:
		aero.talking = secs if who == "AERO" else 0.0

# ---------- shots ----------
# Looks at someone so that they land where you say across the picture: side -1 left edge, 1 right edge.
func _on(p: Vector3, from: float, away: float, up: float, side: float, fov: float, tip := 0.0) -> Dictionary:
	var out := Vector3(cos(from), 0, -sin(from))
	var eye := p + (out * away + Vector3(0, up, 0)) * G
	var ahead := (p + Vector3(0, tip * G, 0) - eye)
	var turn := atan(side * tan(deg_to_rad(fov) / 2.0))
	return {"p": eye, "to": eye + ahead.rotated(Vector3.UP, turn), "fov": fov}

func _w(x: float, y: float, z: float) -> Vector3:
	return Vector3(HER.x + (x - HER.x) * G, z * G, -(HER.y + (y - HER.y) * G))

func _cut(s: Dictionary, secs := 0.0) -> void:
	behind = false
	_from = cam.duplicate()
	_to = s
	_secs = maxf(secs, 0.001)
	_k = 0.0 if secs > 0.0 else 1.0
	if secs <= 0.0:
		cam = s.duplicate()

func begin(b: Dictionary, quick := false) -> void:
	if b.get("shake", false) and not quick and Settings.saved.shake:
		_shake = 0.0
	var mood: String = b.get("mood", "")
	if b.kind == "line":
		var p := iris if b.who == "IRIS" else aero
		p.face = mood if mood else "Resting"
	elif b.kind == "text" and mood:
		(aero if mood in aero.FACES.AERO else iris).face = mood
	if b.kind == "steps" and not quick:
		game.sounds.walk("AERO", 8, 17.0, 2.0)
	var c: String = b.get("cam", "")
	if c == "":
		return
	_shot = c
	var face_up := _w(0.0, -2.86, 0.26)
	match c:
		"wake", "asleep", "waking":
			if c != "wake" : iris.lids = -1.0
			iris.face = "Asleep" if c == "wake" else "Dazed"
			if c != "asleep":
				_cut(_on(face_up, -0.35, 0.55, 0.62, -0.36, 46.0))
			if c == "wake":
				_cut(_on(face_up, -0.2, 0.40, 0.46, -0.36, 46.0))
				_cut(_on(face_up, -0.35, 0.55, 0.62, -0.36, 46.0), 9.0)
		"dome":
			_cut({"p": _w(0.62, -4.25, 0.42), "to": _w(0.75, 0.6, 4.6), "fov": 74.0})
			_cut({"p": _w(0.62, -4.25, 0.50), "to": _w(0.75, 0.6, 5.6), "fov": 74.0}, 6.0)
		"startled":
			iris.lids = -1.0
			_cut(_on(face_up, -0.35, 0.62, 0.70, -0.34, 46.0))
		"stir":
			her.at = Vector2(0, -2.24)
			her.pose = "floor"
			_cut(_on(_w(0, -2.3, 0.62), 2.25, 2.0, 0.30, -0.36, 50.0))
			_cut(_on(_w(0, -2.3, 0.72), 2.25, 1.75, 0.30, -0.36, 50.0), 1.6)
		"floor":
			_cut(_on(_w(0, -2.3, 0.78), 2.25, 1.45, 0.18, -0.36, 46.0))
		"lookForHim":
			him.seen = true
			_cut(_on(_w(0.0, -2.3, 0.85), 0.10, 3.1, 0.35, -0.38, 50.0))
		"himAbove":
			him.seen = true
			_cut({"p": _w(0.60, -3.75, 0.92), "to": _w(0.78, -1.25, 1.42), "fov": 48.0})
		"handTaken":
			_hand = 1.0
			_him_lean = 0.42
			him.at = Vector2(0.40, -1.50)
			_cut(_on(_w(0.1, -2.1, 0.85), -0.25, 1.9, 0.30, -0.22, 48.0), 0.5)
		"lookUpAtHim":
			_him_lean = 0.35
			_cut({"p": _w(0.42, -3.35, 0.90), "to": _w(0.62, -1.42, 1.38), "fov": 50.0})
		"pulledUp":
			her.at = HER
			her.pose = ""
			_hand = 0.0
			_him_lean = 0.0
			him.at = HIM
			him.way = -2.3
			_cut(_on(_w(0, -2.4, 1.2), -0.35, 2.9, 0.25, -0.36, 52.0), 0.25)
		"lookHimOver":
			_cut({"p": _w(0.62, -4.3, 1.45), "to": _w(0.85, HIM.y, 0.55), "fov": 48.0})
			_cut({"p": _w(0.62, -4.3, 1.62), "to": _w(0.85, HIM.y, 1.55), "fov": 48.0}, 2.6)
		"her":
			_cut(_on(_w(HER.x, HER.y, 1.50), 0.62, 1.25, 0.02, -0.36, 42.0))
			_cut(_on(_w(HER.x, HER.y, 1.50), 0.62, 1.12, 0.02, -0.36, 42.0), 8.0)
		"him":
			_cut({"p": _w(0.42, -3.35, 1.60), "to": _w(HIM.x - 0.18, HIM.y, 1.62), "fov": 42.0})
		"behindHer":
			_cut({"p": _w(0.78, -4.75, 1.66), "to": _w(0.72, -0.6, 1.36), "fov": 46.0})
		"lookAtHisHand":
			_show = 1.0
			_cut({"p": _w(0.42, -2.62, 1.60), "to": _w(HIM.x - 0.02, HIM.y - 0.2, 1.42), "fov": 40.0}, 0.9)
		"lookAtWindows":
			_show = 0.0
			_cut({"p": _w(0.95, -5.6, 0.9), "to": _w(1.6, 6.0, 4.4), "fov": 66.0})
			_cut({"p": _w(0.95, -5.6, 1.2), "to": _w(-0.6, 6.0, 5.2), "fov": 66.0}, 5.0)
		"turnToDoor":
			_goto = [[him, Vector2(0.55, -11.0), 1.15, SOUTH]]
			her.way = SOUTH
			behind = true
		"herLeaving":
			_cut(_on(_w(HER.x, HER.y, 1.50), SOUTH + 0.62, 1.35, 0.02, -0.36, 42.0))
		"follow":
			_goto = [[him, Vector2(0.1, HER.y - 16.5 / G), 1.35, SOUTH], [her, Vector2(0, HER.y - 14.5 / G), 1.7, SOUTH]]
			her.way = SOUTH
			behind = true

func _walking(q: Dictionary) -> bool:
	return q.speed > 0.05

func tick(dt: float) -> void:
	time += dt
	_shake += dt
	for q: Dictionary in [her, him]:
		q.speed = 0.0
	for i in range(_goto.size() - 1, -1, -1):
		var g: Array = _goto[i]
		var q: Dictionary = g[0]
		var d: Vector2 = g[1] - q.at
		if d.length() < 0.03:
			q.way = g[3]
			_goto.remove_at(i)
			continue
		var go := d.normalized()
		# he goes round her, not through her
		if q == him and q.at.distance_to(her.at) < 1.0 and absf(q.at.x - her.at.x) < 0.8:
			go = Vector2(1, -0.4).normalized()
		q.at += go * minf(d.length(), g[2] * dt)
		q.way = lerp_angle(q.way, go.angle(), 1.0 - exp(-6.0 * dt))
		q.speed = g[2]
	# Iris
	iris.pose = her.pose
	iris.pose_speed = 1.35
	iris.speed = her.speed * G
	_lie = move_toward(_lie, 1.0 if her.pose == "lie" else 0.0, dt / 0.95)
	_her_at = her.at if _lie >= 1.0 and her.pose == "lie" else _her_at.lerp(her.at, 1.0 - exp(-(20.0 if her.speed > 0.0 else 4.5) * dt))
	_her_way = lerp_angle(_her_way, her.way, 1.0 - exp(-4.0 * dt))
	iris.global_position = _w(_her_at.x, _her_at.y, 0.13 * smoothstep(0, 1, _lie))
	iris.face_way(_her_way)
	iris.rotate_object_local(Vector3.RIGHT, -smoothstep(0.0, 1.0, _lie) * PI / 2)
	# Aero
	aero.visible = him.seen
	_him_at = _him_at.lerp(him.at, 1.0 - exp(-(20.0 if him.speed > 0.0 else 5.0) * dt))
	var way: float = him.way if him.speed > 0.0 or not _goto.is_empty() else (_her_at - _him_at).angle()
	_him_way = lerp_angle(_him_way, way, 1.0 - exp(-5.0 * dt))
	aero.global_position = _w(_him_at.x, _him_at.y, 0)
	aero.face_way(_him_way)
	aero.speed = him.speed * G
	aero.pose = "crouch" if _him_lean > 0.0 else ""
	aero.limbs.lean = lerpf(aero.limbs.lean, _him_lean, 1.0 - exp(-5.0 * dt))
	# hands: his right takes her right; later he shows the back of his own
	var meet := _w(0.25, -1.93, 0.96)
	for q: Array in [[iris, "Right", _hand, meet], [aero, "Right", _hand, meet], [aero, "Left", _show, aero.to_global(Vector3(0.10, 1.46, 0.36) * G)]]:
		var r: Array = q[0].limbs.reach[q[1]]
		r[1] = move_toward(r[1], q[2], dt * 2.2)
		if q[2] > 0.5:
			r[0] = (r[0] as Vector3).lerp(q[3], 1.0 - exp(-8.0 * dt)) if r[1] > 0.3 else q[3]
	aero.limbs.twist = lerpf(aero.limbs.twist, _show, 1.0 - exp(-5.0 * dt))
	# they look at each other, unless walking off
	if her.pose != "lie" and him.seen and _goto.is_empty():
		iris.look_at_point = aero.head()
		aero.look_at_point = iris.head()
	else:
		iris.look_at_point = null
		aero.look_at_point = null
	if _shot == "lookAtHisHand":
		iris.look_at_point = aero.limbs.reach.Left[0]
	if _shot == "lookAtWindows":
		iris.look_at_point = _w(-1.0, 8.0, 5.0)

var _her_at := HER
var _him_at := HIM
var _her_way := N
var _him_way := SOUTH

func view(dt: float) -> Transform3D:
	if behind:
		var dir := Basis(Vector3.UP, _her_way - PI / 2) * Basis(Vector3.RIGHT, -0.06)
		var t: Transform3D = game.player.chase(iris.global_position + Vector3(0, 1.55 * G, 0), dir, "hall", dt, 3.0 * G)
		cam = {"p": t.origin, "to": t.origin - t.basis.z, "fov": 52.0}
	elif _k < 1.0:
		_k = minf(1.0, _k + dt / _secs)
		var k := smoothstep(0.0, 1.0, _k) if _secs < 4.0 else _k
		cam = {"p": (_from.p as Vector3).lerp(_to.p, k), "to": (_from.to as Vector3).lerp(_to.to, k), "fov": lerpf(_from.fov, _to.fov, k)}
	var mouse := Vector2.ZERO
	if Settings.saved.sway:
		var s: Vector2 = game.screen_size()
		mouse = (get_viewport().get_mouse_position() / s * 2.0 - Vector2.ONE).clampf(-1, 1)
	_lean = _lean.lerp(mouse, 0.05)
	var t := Transform3D(Basis.looking_at(cam.to - cam.p), cam.p)
	var wob := func(rate: float) -> float: return pow(1.0 - _shake / 0.65, 2) * 0.022 * sin(_shake * 1000.0 * rate) if _shake < 0.65 else 0.0
	t.basis = t.basis * Basis.from_euler(Vector3(-_lean.y * 0.035 + sin(time * 0.9) * 0.003 + wob.call(0.107), -_lean.x * 0.06 + wob.call(0.083), wob.call(0.071)))
	t.origin.y += sin(time * 1.3) * 0.004
	return t

func fov() -> float:
	return cam.fov
