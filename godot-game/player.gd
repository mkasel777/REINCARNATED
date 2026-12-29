# Walking Iris about, seen from behind with her in the middle of the picture. Pinch or scroll moves nearer or further.
# V switches to looking out of her eyes and back.
# All the island's rules (doors, hiding, seats, jumping, the pool) work as they did in the web game.
extends Node
signal area_changed(name: String, hiding: int)
signal prompt_changed(key: String, text: String)
signal wants_menu
const G := preload("res://person.gd").GROW
const WALK := 2.4 * G
const RUN := 5.4 * G
const SNEAK := 0.75 * G
const WADE := 0.92 * G
const HOPS := {"island": 4.6, "hall": 4.6, "row": 4.6, "theatre": 4.2}
const DRIP := 15.0         # seconds her hair drips freely after the pool
const DRY := 10.0          # and then ever slower, until it stops
const BOTTOM := 0.06 - 1.0 * G    # where she stands in the pool: water up to her waist, as in her wading clip
const NEAR := 0.8 * G          # closest the view comes to her
const FAR := 7.0
const EYE := 1.62 * G          # how high her eyes are
const CLOSEST := 6.0         # the most she can look closer
var game: Node             # main.gd
var on := false            # the player is in control
var zone := "island"
var x := 0.0
var y := -103.0
var h := 0.2
var yaw := PI / 2          # where the view looks
var pitch := -0.08
var body := PI / 2         # where she faces
var vz := 0.0
var air := NAN             # height a jump began from
var swim := false
var seat: Dictionary = {}
var hidden_in: Dictionary = {}
var before := {}
var busy := false
var target := {}
var area := ""
var pace := Vector2.ZERO   # her real movement, eased
var _paddle := 0.0
var _seat_mix := 0.0
var doing := ""            # sitting down and getting up again: "go" to the seat, "turn", "down", "sat", "up", "off" to where there is room; "leap" into the pool; "climb" out of it
var _path: Array[Vector2] = []
var _task := -1
var _found := {}
var _plan := {}            # the move ahead: clips, where she stands for it, which way she faces
var _held := 0.0           # seconds in the present part of it
var _aim: Variant = null   # where the view is turning by itself: [yaw, pitch]
var _gaze_from := Vector3.ZERO     # her eyes against her head as a move begins
var _gaze_to := Vector3.ZERO       # and as it ends
var _stay := false         # there is no room to climb out here
var _clock := 0.0          # how far the climb was a frame ago
var _plain := false        # she could not jump in from here
var _asked := false        # the player pressed space for it
var _let_go := false       # the walking keys have been up since she went for the seat
var zoom := 3.0            # how far back the player wants the view
var _back := 3.0           # and where it is on the way there
var _room := 3.0
var near := 1.0             # through her eyes: how many times larger things look, as asked
var _near := 1.0            # and on the way there
var _eye := EYE
var _lift := 1.45
var _shown := ""
var _bob := 0.0
var low := false
var drips: Node3D
var wet := 0.0             # seconds until her hair is dry
var dips := 0              # times she has climbed out of the pool
var _muse := 0.0           # until she thinks about it
var test_keys := {}        # the self-test presses these

func _ready() -> void:
	zoom = Settings.saved.zoom
	_back = zoom
	Settings.changed.connect(func(k: String) -> void:
		if k == "zoom": zoom = Settings.saved.zoom
		if k == "eyes": _switch())

# Looking out of her eyes, or from behind her again. A seat has a good direction to look for each.
func _switch() -> void:
	_eye = EYE
	near = 1.0
	_near = 1.0
	pitch = clampf(pitch, -1.1, 0.75)
	_aim = null
	if not seat.is_empty():
		_face_seat()
	_room = 0.6                     # step back out from her head
	_back = zoom

func _face_seat() -> void:
	if Settings.saved.eyes:
		yaw = seat.yaw
		pitch = 0.0
	elif seat.kind == "lie":         # seen from the foot of the bed, not from behind the pillow
		yaw = seat.yaw + 2.5
		pitch = -0.22
	elif seat.kind == "sit":         # a chair against a wall leaves no room behind: look at her from the front
		var top := Vector3(seat.cam[0], seat.h + 0.46 + 0.70 * G, -seat.cam[1])
		var room := func(a: float) -> float: return game.ground.clear_way(zone, top, top - Vector3(cos(a), 0, -sin(a)) * 3.0)
		if _settle(seat)[0] in ["table", "stool"]:       # from behind, her hair would hide that she is sitting at all
			for turn: float in [2.3, -2.3, 1.8, -1.8, 1.4, -1.4]:
				if room.call(seat.yaw + turn) >= 2.2:
					yaw = seat.yaw + turn
					pitch = -0.2
					return
		if room.call(yaw) < 1.6:
			for turn: float in [0.7, -0.7, 1.4, -1.4, 2.1, -2.1, 2.6, -2.6, PI]:
				if room.call(yaw + turn) >= 1.6:
					yaw += turn
					break

func _look(up: float) -> void:
	pitch = clampf(pitch + up, -1.45 if Settings.saved.eyes else -1.1, 1.45 if Settings.saved.eyes else 0.75)

# Seeing what she sees, in first person or from a hiding place.
func inside() -> bool:
	return Settings.saved.eyes or not hidden_in.is_empty()

# The view width once she looks closer.
func fov() -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(Settings.saved.fov) / 2.0) / _near))

# more than 1 comes closer
func zoom_by(k: float) -> void:
	if inside():
		near = clampf(near * k, 1.0, CLOSEST)
		return
	zoom = clampf(zoom / k, NEAR, FAR)
	_keep = 0.6

var _keep := 0.0           # remember the distance once the fingers rest

func _key(k: Key) -> bool:
	return test_keys.get(k, false) or Input.is_physical_key_pressed(k)

func flat() -> Vector3:
	return Vector3(x, h, -y)

func arrive(t: Dictionary) -> void:
	zone = t.zone
	near = 1.0
	_near = 1.0
	x = t.x
	y = t.y
	yaw = t.yaw
	body = t.yaw
	pitch = -0.12
	vz = 0.0
	air = NAN
	swim = false
	halt()
	hidden_in = {}
	pace = Vector2.ZERO
	h = game.ground.height(zone, x, y, t.get("h", 0.0) + 0.1)
	for i in 12:                             # a little way in, so the view behind her has room
		var nx := x + cos(yaw) * 0.1
		var ny := y + sin(yaw) * 0.1
		var nh: float = game.ground.height(zone, nx, ny, h)
		if game.ground.blocked(zone, nx, ny, nh) or absf(nh - h) > 0.3 or game.ground.in_pool(zone, nx, ny, 0.5):
			break
		x = nx
		y = ny
		h = nh
	game.peek.show_for({})
	game.sounds.place(zone)
	area = "?"

func go_to(t: Dictionary) -> void:        # with a fade
	if busy:
		return
	busy = true
	await game.fade(1.0)
	arrive(t)
	await game.open_place(zone)
	marks()
	busy = false
	game.fade(0.0)

func marks() -> void:
	var list := []
	if on and Settings.saved.marks and hidden_in.is_empty():
		for q: Dictionary in game.ground.j.hides:
			if q.zone == zone and q != target.get("spot", {}):      # not on top of her when she is there
				list.append(Vector3(q.x, q.h + 1.25, -q.y))
	game.world.show_marks(list)

# ---------- doors, seats, hiding places ----------
func _find() -> Dictionary:
	if doing not in ["", "sat"]:
		return {}
	if not seat.is_empty():
		return {"rise": true, "text": "Step away" if seat.kind == "stand" else "Get up"}
	if not hidden_in.is_empty():
		return {"leave": true, "text": "Come out"}
	var best := {}
	var score := [9.0]
	var looks := Vector2(cos(body), sin(body))
	var views := Vector2(cos(yaw), sin(yaw))
	var test := func(o: Dictionary, r: float, more: Dictionary, later := 0.0) -> void:
		var d := Vector2(o.x - x, o.y - y)
		if d.length() > r or absf(o.get("h", 0.0) - h) > 1.0:
			return
		var facing := 1.0 if d.length() < 0.6 else maxf(d.normalized().dot(looks), d.normalized().dot(views))
		if facing < 0.2:
			return
		var s := d.length() + (1.0 - facing) * (7.0 if later else 2.0) + later
		if s < score[0]:
			score[0] = s
			best.clear()
			best.merge(more)
	for d: Dictionary in game.ground.j.doors:
		if d.zone == zone:
			test.call(d, 2.2, {"door": d, "text": d.label})
	for q: Dictionary in game.ground.j.hides:
		if q.zone == zone:
			test.call(q, 2.1, {"spot": q, "text": "Hide: " + String(q.name).to_lower()})
	if not swim and is_nan(air):
		for q: Dictionary in game.ground.j.seats:
			if q.zone == zone:
				test.call(q, q.reach, {"seat": q, "text": q.label}, 0.5)
	return best

func use() -> void:
	if not on or busy or target.is_empty():
		return
	var t := target
	if t.has("rise"):
		rise()
	elif t.has("seat"):
		take(t.seat)
	elif t.has("leave"):
		busy = true
		await game.fade(1.0)
		x = before.x
		y = before.y
		h = before.h
		yaw = before.yaw
		body = yaw
		hidden_in = {}
		near = 1.0
		game.peek.show_for({})
		marks()
		busy = false
		game.fade(0.0)
	elif t.has("spot"):
		busy = true
		await game.fade(1.0)
		before = {"x": x, "y": y, "h": h, "yaw": yaw}
		hidden_in = t.spot
		near = 1.0
		yaw = t.spot.yaw
		pitch = 0.0
		air = NAN
		vz = 0.0
		pace = Vector2.ZERO
		game.peek.show_for(t.spot)
		marks()
		busy = false
		game.fade(0.0)
	else:
		game.sounds.effect("latch", 0.5)
		go_to(t.door.to)
		get_tree().create_timer(0.36).timeout.connect(func() -> void: game.sounds.effect("shut", 0.55))

func rise() -> void:
	if doing == "":
		seat = {}
	elif doing == "sat":
		_begin("up", _plan.up)
		_aim = [_plan.way, 0.0] if Settings.saved.eyes else null

# ---------- sitting down, getting up, jumping in: her own recorded moves ----------
# For each way of sitting: going down, getting up, and where she stands for it from the seat (to her left, ahead) in the clips' own size.
const MOVES := {
	"sit": ["Iris_sit_down", "Iris_stand_up", Vector2(0.0, 0.375)], "table": ["Iris_table_down", "Iris_table_up", Vector2(0.47, 0.20)],
	"stool": ["Iris_stool_down", "Iris_stool_up", Vector2(0.44, 0.12)],
}
const BEDSIDE := {"L": Vector2(0.89, 0.72), "R": Vector2(-0.85, 0.72)}       # for the beds, on the step at the open side
const BED_STEP := 0.296
const LEAP := Vector2(1.30, -1.13)         # how far the jump into the pool takes her, ahead and down
const CLIMB := Vector2(0.70, 1.13)         # and climbing out
const HANDS := 0.36 * G                    # from the wall to where she stands to climb
const RIM := 0.27                          # from the water's edge to where she stands to jump

# Where she stands to sit there and which clips it takes.
func plan(q: Dictionary) -> Dictionary:
	var how: String = _settle(q)[0]
	var root := Vector2(q.cam[0], q.cam[1])
	var ahead := Vector2.from_angle(q.yaw)
	var left := ahead.rotated(PI / 2)
	var r := {"loop": game.iris.CLIPS[how][0]}
	if how == "bed":
		for side: Array in [["L", 1.0], ["R", -1.0]]:        # the side with the step
			var p: Vector2 = root + (left * BEDSIDE[side[0]].x + ahead * BEDSIDE[side[0]].y) * G
			var up: float = game.ground.height(q.zone, p.x, p.y, q.h + 0.4)
			if up > q.h + 0.2 and up < q.h + 0.45 and not game.ground.blocked(q.zone, p.x, p.y, up):
				r.merge({"down": "Iris_lie_down_" + side[0], "up": "Iris_get_up_" + side[0], "spot": p, "floor": up, "way": q.yaw + PI / 2 * side[1], "drop": q.h + BED_STEP * G - up})
				return r
		return {}
	var m: Array = MOVES[how]
	r.merge({"down": m[0], "up": m[1], "spot": root + (left * m[2].x + ahead * m[2].y) * G, "floor": q.h, "way": q.yaw, "drop": 0.0})
	return r

func take(q: Dictionary) -> void:
	seat = q
	vz = 0.0
	pace = Vector2.ZERO
	low = false
	var was := [yaw, pitch]
	_face_seat()
	if q.kind == "stand":
		return
	_plan = plan(q)
	if _plan.is_empty():
		return
	_plan.gate = game.ground.clear_spot(zone, _plan.spot, _plan.floor)
	if is_nan(_plan.gate.x):
		return
	_aim = [yaw, pitch]
	yaw = was[0]
	pitch = was[1]
	_seek(_plan.gate)
	_let_go = false
	_held = 0.0

# In the seat at once, for the self-tests.
func seated(q: Dictionary) -> void:
	seat = q
	_face_seat()
	_aim = null
	_seat_mix = 1.0
	_plan = {} if q.kind == "stand" else plan(q)
	if _plan.is_empty():
		return
	_plan.gate = game.ground.clear_spot(zone, _plan.spot, _plan.floor)
	x = _plan.spot.x
	y = _plan.spot.y
	h = _plan.floor
	doing = "sat"

# The way straight into the water from the edge nearest to her.
func _inward() -> Vector2:
	var q: Dictionary = game.ground.j.swim
	var in_ := Vector2(q.x - x, q.y - y)
	return Vector2(signf(in_.x), 0.0) if q.hx - absf(in_.x) < q.hy - absf(in_.y) else Vector2(0.0, signf(in_.y))

# Walking or running into the water she jumps by herself. Along the edge, or away from it, she does not.
func _leaps(want: Vector2, dt: float) -> bool:
	if swim or not is_nan(air) or vz != 0.0 or not game.ground.in_pool(zone, x, y, 1.2):
		_plain = false
		return false
	if _plain or want == Vector2.ZERO:
		return false
	var dir := _inward()
	var speed := want.normalized().dot(dir) * maxf(pace.length(), 0.5)
	if want.normalized().dot(dir) < 0.5:       # within 60 degrees of straight at it
		return false
	if not game.ground.in_pool(zone, x, y, RIM + speed * maxf(0.05, dt * 1.5)):
		return false
	leap(false)
	return doing != ""

func leap(asked := true) -> void:
	var q: Dictionary = game.ground.j.swim
	var dir := _inward()
	var at := Vector2(x, y)
	_asked = asked
	if dir.x != 0.0:
		at = Vector2(q.x - dir.x * (q.hx + RIM), clampf(y, q.y - q.hy + 0.6, q.y + q.hy - 0.6))
	else:
		at = Vector2(clampf(x, q.x - q.hx + 0.6, q.x + q.hx - 0.6), q.y - dir.y * (q.hy + RIM))
	var rim: float = game.ground.height(zone, at.x, at.y, h)
	if game.ground.blocked(zone, at.x, at.y, rim):
		_no_leap()
		return
	_plan = {"down": "Iris_pool_jump", "spot": at, "floor": rim, "way": dir.angle(), "as": "leap", "goes": LEAP * G}
	low = false
	_seek(at)

# Wading at the wall she climbs out by herself. Along it she does not.
func _climbs(want: Vector2, dt: float) -> bool:
	if not swim:
		_stay = false
		return false
	if _stay or want == Vector2.ZERO:
		return false
	var best := 0.5                            # within 60 degrees of straight at it
	var dir := Vector2.ZERO
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var much := want.normalized().dot(d)
		if much > best and _to_wall(d) <= HANDS + much * pace.length() * maxf(0.05, dt * 1.5):
			best = much
			dir = d
	return dir != Vector2.ZERO and climb(dir)

func _to_wall(d: Vector2) -> float:
	var q: Dictionary = game.ground.j.swim
	return absf(d.x) * q.hx + absf(d.y) * q.hy - d.dot(Vector2(x - q.x, y - q.y))

func climb(dir: Vector2) -> bool:
	var q: Dictionary = game.ground.j.swim
	var mid := Vector2(q.x, q.y)
	var side := Vector2(absf(dir.y), absf(dir.x))
	var along: float = side.dot(Vector2(x, y) - mid)
	var room: float = side.dot(Vector2(q.hx, q.hy)) - 0.6           # knees and hands clear of the corners
	var at: Vector2 = mid + dir * (absf(dir.x) * q.hx + absf(dir.y) * q.hy - HANDS) + side * clampf(along, -room, room)
	var end: Vector2 = at + dir * CLIMB.x * G
	var rim: float = game.ground.height(zone, end.x, end.y, 0.2)
	if absf(rim - BOTTOM - CLIMB.y * G) > 0.1 or game.ground.blocked(zone, end.x, end.y, rim) or (Settings.saved.others and game.folk.blocks(zone, end.x, end.y, at)):
		_stay = true                           # someone or something is there: she steps out as best she can
		return false
	_plan = {"down": "Iris_pool_out", "spot": at, "floor": BOTTOM, "way": dir.angle(), "as": "climb", "goes": Vector2(CLIMB.x * G, rim - BOTTOM)}
	_path = [at]
	_let_go = false
	_held = 0.0
	_clock = 0.0
	doing = "go"
	return true

# No room to jump from there: a plain hop if the player asked for one, else she just steps in.
func _no_leap() -> void:
	_plain = true
	if _asked: _hop()

# Looks for a way there on another thread: a long way round can take a few frames to find.
func _seek(to: Vector2) -> void:
	_let_go = false
	_held = 0.0
	if absf(_plan.floor - h) < 0.02 and game.ground._open(zone, Vector2(x, y), to, h):     # nothing between: off at once
		_path = [to, _plan.spot]
		doing = "go"
		return
	doing = "seek"
	pace = Vector2.ZERO
	var z := zone
	var a := Vector2(x, y)
	var up := h
	var floor_: float = _plan.floor
	var ground: RefCounted = game.ground
	var found := {}
	_found = found
	_task = WorkerThreadPool.add_task(func() -> void: found.way = ground.way(z, a, up, to, floor_))

func _drop_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _exit_tree() -> void:
	_drop_task()

# Whatever she was in the middle of is off.
func halt() -> void:
	_drop_task()
	doing = ""
	seat = {}
	_seat_mix = 0.0
	_path = []
	_aim = null
	if game.iris.act != "":
		game.iris.stop()

func _begin(what: String, clip: String) -> void:
	doing = what
	_held = 0.0
	pace = Vector2.ZERO
	var stands := Vector3(_plan.spot.x, _plan.floor + EYE, -_plan.spot.y)
	var first := _seated_eyes(seat) if what == "up" else stands
	var last := _seated_eyes(seat) if what == "down" else stands
	if _plan.has("goes"):
		last += Vector3(cos(_plan.way) * _plan.goes.x, _plan.goes.y, -sin(_plan.way) * _plan.goes.x)
	_seat_mix = 1.0 if what == "down" else 0.0
	_place()
	game.iris.begin(clip)
	_gaze_to = last - game.iris.head_at(clip, 1.0)
	_seat_mix = 1.0 if what == "up" else 0.0
	_place()                                  # to the seat and into the clip in the same frame
	game.iris.begin(clip)                     # again: looking at its end has finished it
	_gaze_from = first - game.iris.head()
	_eye = EYE

# The point her recordings are placed at while she is at a seat or jumping.
func _place() -> void:
	var p: Node3D = game.iris
	if _plan.has("as"):
		p.global_position = Vector3(_plan.spot.x, _plan.floor, -_plan.spot.y)
		p.face_way(_plan.way)
		return
	var k := smoothstep(0.0, 1.0, _seat_mix)
	p.global_position = Vector3(seat.cam[0], seat.h - lerpf(_plan.drop, _settle(seat)[1], k), -seat.cam[1])     # feet on the floor to begin with
	p.face_way(seat.yaw)

func _walk_path(dt: float, quick: float) -> bool:
	var left := 0.0
	var at := Vector2(x, y)
	for q in _path:
		left += at.distance_to(q)
		at = q
	pace = pace.move_toward((_path[0] - Vector2(x, y)).normalized() * clampf(left * 5.0, 0.9, quick), dt * 22.0) if not _path.is_empty() else Vector2.ZERO
	var go := pace.length() * dt
	while not _path.is_empty() and go > 0.0:
		var d := _path[0] - Vector2(x, y)
		var s := minf(go, d.length())
		if _plan.has("as") or (doing == "go" and left < 0.3):      # nearly there: already turning
			body = lerp_angle(body, _plan.way, 1.0 - exp(-14.0 * dt))
		elif d.length() > 0.05:
			body = lerp_angle(body, d.angle(), 1.0 - exp(-11.0 * dt))
		if s < d.length():
			d = d.normalized() * s
		x += d.x
		y += d.y
		go -= s
		if d.length() <= s + 0.0001 and Vector2(x, y).distance_to(_path[0]) < 0.001:
			_path.pop_front()
	if swim:
		h = BOTTOM
	elif doing == "go" and _path.size() < 2 and absf(_plan.floor - h) < 0.3:
		h = _plan.floor                         # not up onto the chair's own edge
	else:
		h = game.ground.height(zone, x, y, h)
	return _path.is_empty()

func _do(dt: float) -> void:
	_held += dt
	var keys: bool = _key(KEY_W) or _key(KEY_S) or _key(KEY_A) or _key(KEY_D)
	_let_go = _let_go or not keys
	var asks := keys and _let_go
	match doing:
		"seek":
			if WorkerThreadPool.is_task_completed(_task):
				_drop_task()
				_path = _found.way
				var long := 0.0
				for i in _path.size():
					long += _path[i].distance_to(_path[i - 1] if i else Vector2(x, y))
				if not _path.is_empty() and long < 4.5:       # further, and it is the next row's seat: not worth the walk round
					_path.append(_plan.spot)
					doing = "go"
				else:                                 # no way round: into the seat from where she is, or a plain jump
					doing = ""
					if _plan.has("as"): _no_leap()
		"go":
			if asks:             # the player would rather walk on
				halt()
			elif _walk_path(dt, WADE if swim else WALK) or _held > 5.0:
				x = _plan.spot.x
				y = _plan.spot.y
				h = _plan.floor
				pace = Vector2.ZERO
				doing = "turn"
				_held = 0.0
				game.iris.play(game.iris.WHO.IRIS.idle, 0.12)
				game.iris._anim.seek(0.0)
		"turn":
			body = rotate_toward(lerp_angle(body, _plan.way, 1.0 - exp(-14.0 * dt)), _plan.way, dt * 1.5)
			if _held > 0.13 and absf(angle_difference(body, _plan.way)) < 0.01:
				body = _plan.way
				_y = h
				_begin(_plan.get("as", "down"), _plan.down)
		"down":
			_seat_mix = game.iris.act_done()
			if _seat_mix >= 1.0:
				doing = "sat"
				_place()
				game.iris.follow(_plan.loop)
		"sat":
			_seat_mix = 1.0
			if asks:
				rise()
		"up":
			_seat_mix = 1.0 - game.iris.act_done()
			if _seat_mix <= 0.0:
				seat = {}
				_stand_at(_plan.spot, _plan.floor)
				_path = [_plan.gate]
				doing = "off"
				_held = 0.0
				if _plan.gate.distance_to(_plan.spot) < 0.01 or is_nan(_plan.gate.x):
					doing = ""
		"off":
			var turned := body
			if _walk_path(dt, 1.1) or _held > 1.0:
				x = _plan.gate.x
				y = _plan.gate.y
				doing = ""
			if _plan.gate.distance_to(_plan.spot) < 0.25:
				body = turned                      # a small step aside, not a turn
		"leap":
			var t: float = game.iris.act_time()
			if t >= 1.47 and not swim:
				swim = true
				game.aside.stop()
				_muse = 0.0
				_paddle = 0.0
				var p: Vector2 = _plan.spot + Vector2.from_angle(_plan.way) * 0.95 * G
				game.sounds.effect("splash", 0.85)
				game.world.burst(p.x, p.y, 1.1)
			if game.iris.act_done() >= 1.0:
				_stand_at(_plan.spot + Vector2.from_angle(_plan.way) * LEAP.x * G, BOTTOM)
				doing = ""
		"climb":
			var t: float = game.iris.act_time()
			var edge: Vector2 = _plan.spot + Vector2.from_angle(_plan.way) * HANDS
			if _clock < 1.2 and t >= 1.2:            # her hips leave the water
				swim = false
				wet = DRIP + DRY
				game.world.burst(edge.x, edge.y, 0.3)
				game.sounds.effect("paddle", 0.6)
			if _clock < 2.45 and t >= 2.45: _foot(1, 0.8)
			if _clock < 3.2 and t >= 3.2: _foot(0, 0.7)
			_clock = t
			if game.iris.act_done() >= 1.0:
				_stand_at(_plan.spot + Vector2.from_angle(_plan.way) * _plan.goes.x, _plan.floor + _plan.goes.y)
				doing = ""
				_muse = 0.5

# The end of a move that carried her: the point she is placed at catches up with her, in the same frame.
func _stand_at(p: Vector2, floor_: float) -> void:
	x = p.x
	y = p.y
	h = floor_
	_y = h
	body = _plan.way
	vz = 0.0
	pace = Vector2.ZERO
	game.iris.global_position = Vector3(x, _y, -y)
	game.iris.face_way(body)
	game.iris.follow(game.iris.WHO.IRIS.idle)

func call_over(who: String) -> void:
	var why: String = game.folk.call_over(who)
	if why != "":
		game.note(why)
		await get_tree().create_timer(2.0).timeout
		if not busy: game.note("")

func hop() -> void:
	if not on or busy or not hidden_in.is_empty() or not is_nan(air) or vz != 0.0 or low:
		return
	if doing not in ["", "sat"]:
		return
	if swim:                                   # at the wall
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			if _to_wall(d) < 1.0 and climb(d):
				return
		return
	if not seat.is_empty():
		rise()
		return
	if target.is_empty() and game.ground.in_pool(zone, x, y, 1.6):
		leap()
		return
	_hop()

func _hop() -> void:
	air = h
	vz = HOPS.get(zone, 3.1)
	if game.ground.blocked(zone, x, y, h + 0.1):
		vz = 1.5

func _unhandled_input(e: InputEvent) -> void:
	if not on or (Settings.testing and e is InputEventMouse and e.device != 77):     # 77: the self-test's own
		return
	if not busy:
		if e is InputEventMagnifyGesture:                 # two fingers apart or together
			zoom_by(e.factor)
			return
		if e is InputEventPanGesture:                     # two fingers sliding
			zoom_by(exp(-e.delta.y * 0.035))
			return
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var n: float = clampf(e.factor, 0.2, 3.0) if e.factor > 0.0 else 1.0
			zoom_by(pow(1.12, n if e.button_index == MOUSE_BUTTON_WHEEL_UP else -n))
			return
	if e is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var k: float = Settings.saved.look / 10000.0 * 1.6 / _near          # steadier while looking closely
		_aim = null                       # the player looks where they like
		yaw -= e.screen_relative.x * k
		_look(-e.screen_relative.y * k)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		game.grab()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_E: use()
			KEY_SPACE: hop()
			KEY_J: call_over("JUNE")
			KEY_K: call_over("ESME")
			KEY_V: if not busy: Settings.put("eyes", not Settings.saved.eyes)
			KEY_T: Settings.put("hour", {"day": "dusk", "dusk": "night", "night": "day"}[Settings.saved.hour])

# ---------- moving ----------
func tick(dt: float) -> void:
	if not on:
		return
	if _keep > 0.0:
		_keep -= dt
		if _keep <= 0.0:
			Settings.put("zoom", zoom)
	_near = lerpf(_near, near, 1.0 - exp(-12.0 * dt))
	var turn := 1.9 * dt / _near
	if _key(KEY_LEFT) or _key(KEY_RIGHT) or _key(KEY_UP) or _key(KEY_DOWN):
		_aim = null
	if _aim != null:                          # round to where she shows best, no quicker than she moves
		yaw = lerp_angle(yaw, _aim[0], 1.0 - exp(-2.6 * dt))
		pitch = lerpf(pitch, _aim[1], 1.0 - exp(-2.6 * dt))
		if absf(angle_difference(yaw, _aim[0])) < 0.004 and absf(pitch - _aim[1]) < 0.004:
			_aim = null
	yaw += turn * (float(_key(KEY_LEFT)) - float(_key(KEY_RIGHT)))
	_look(turn * 0.7 * (float(_key(KEY_UP)) - float(_key(KEY_DOWN))))
	if not hidden_in.is_empty():
		yaw = clampf(yaw, hidden_in.yaw - 0.9, hidden_in.yaw + 0.9)
	elif not busy:
		if doing != "":
			_do(dt)
		else:
			_move(dt)
	_dress(dt)
	_drip(dt)
	var was: Dictionary = target.get("spot", {})
	target = {} if busy else _find()
	if target.get("spot", {}) != was:
		marks()
	var says: String = target.get("text", "")
	if says != _shown:
		_shown = says
		prompt_changed.emit("E", says)
	var a: String = game.ground.area(zone, x, y)
	if a != area:
		area = a
		var n := 0
		for q: Dictionary in game.ground.j.hides:
			if q.zone == zone and (zone != "island" or q.area == a):
				n += 1
		area_changed.emit(a if a else "Outside", n)

func _move(dt: float) -> void:
	var g: RefCounted = game.ground
	var go := Vector2(float(_key(KEY_W)) - float(_key(KEY_S)), float(_key(KEY_D)) - float(_key(KEY_A)))
	if not seat.is_empty():
		if go != Vector2.ZERO and _seat_mix >= 1.0:
			rise()
		return
	low = not swim and (_key(KEY_C) or (low and g.blocked(zone, x, y, h)))
	var tall := 1.1 * G if low else 1.7 * G
	var fast := _key(KEY_SHIFT)
	var speed := WADE if swim else SNEAK if low else RUN if fast else WALK
	var want := Vector2(cos(yaw) * go.x + sin(yaw) * go.y, sin(yaw) * go.x - cos(yaw) * go.y).normalized() * speed if go != Vector2.ZERO else Vector2.ZERO
	pace = pace.move_toward(want, dt * (22.0 if want.length() > pace.length() else 28.0))
	if want != Vector2.ZERO:
		body = lerp_angle(body, want.angle(), 1.0 - exp(-11.0 * dt))
	if Settings.saved.eyes:
		body = yaw
	if _leaps(want, dt) or _climbs(want, dt):
		return
	var from := Vector2(x, y)
	var base: float = 0.0 if swim else h if is_nan(air) else air
	if pace.length() > 0.01:
		var n := maxi(1, ceili(pace.length() * dt / 0.1))
		var free := func(a: float, b: float) -> bool: return not g.blocked(zone, a, b, maxf(base, g.height(zone, a, b, base)), tall) and not (Settings.saved.others and game.folk.blocks(zone, a, b, Vector2(x, y)))
		for i in n:
			var nx := x + pace.x * dt / n
			var ny := y + pace.y * dt / n
			if free.call(nx, ny):
				x = nx
				y = ny
			elif free.call(nx, y):
				x = nx
			elif free.call(x, ny):
				y = ny
			if g.in_pool(zone, x, y):
				continue
			var up: float = g.height(zone, x, y, base)
			if up > h:
				h = up
				if swim:
					swim = false
					vz = 0.0
					_muse = 0.9               # dropped if she goes straight back in
					wet = DRIP + DRY
					game.world.burst(x, y, 0.3)
					game.sounds.effect("paddle", 0.6)
				elif vz <= 0.0:
					vz = 0.0
					air = NAN
	if g.in_pool(zone, x, y):
		if swim:
			vz += ((BOTTOM - h) * 26.0 - vz * 4.2) * dt      # sinks until her feet are on the floor of the pool
			h += vz * dt
			if h <= BOTTOM:
				h = BOTTOM
				vz = 0.0
			_paddle += from.distance_to(Vector2(x, y))
			if _paddle > 0.55:
				_paddle = 0.0
				game.sounds.effect("paddle", 0.22)
				game.world.burst(x + cos(body) * 0.5, y + sin(body) * 0.5, 0.08, pace.x, pace.y)
		else:
			vz -= 12.0 * dt
			h += vz * dt
			if h < -0.35:
				swim = true
				game.aside.stop()
				_muse = 0.0
				air = NAN
				_paddle = 0.0
				game.sounds.effect("splash", clampf(-vz / 7.0, 0.3, 1.0))
				game.world.burst(x, y, clampf(pow(-vz / 6.0, 1.3) * 1.3, 0.5, 1.5), pace.x, pace.y)
	else:
		var gr: float = g.height(zone, x, y, h if is_nan(air) else air)
		if h > gr + 0.001 or vz > 0.0:
			if h - gr < 0.55 and vz == 0.0:
				h = gr
			else:
				vz -= 12.0 * dt
				h = maxf(gr, h + vz * dt)
				if not is_nan(air):
					air = minf(air, h)
				if h == gr and vz <= 0.0:
					if vz < -1.0:
						_foot(0, clampf(-vz / 4.0, 0.7, 1.4))
						_foot(1, clampf(-vz / 5.0, 0.5, 1.1))
					vz = 0.0
					air = NAN
		else:
			vz = 0.0
			air = NAN
	var real := from.distance_to(Vector2(x, y)) / maxf(dt, 0.0001)
	if real < pace.length() * 0.5:            # walking into a wall: her legs stop too
		pace = pace.limit_length(maxf(real, 0.2))

func _foot(f: int, gain: float) -> void:
	game.sounds.step(Settings.saved.shoes, f, game.ground.surface(zone, x, y, h), gain)

func stepped(f: int) -> void:
	if on and is_nan(air) and not swim:
		var v := pace.length()
		_foot(f, 1.05 if v > 3.4 else 0.22 if v < 1.6 else 0.75)

# Water running off her once she is out of the pool.
func _drip(dt: float) -> void:
	if _muse > 0.0:
		_muse -= dt
		if _muse <= 0.0:
			game.aside.think(game.aside.POOL[mini(dips, game.aside.POOL.size() - 1)])
			dips += 1
	if drips == null:
		drips = preload("res://drips.gd").new()
		drips.game = game
		game.world.add_child(drips)
	if not swim and not busy:
		wet = maxf(0.0, wet - dt)
	drips.run(dt, DRIP + DRY - wet, 0.0 if swim or busy or not hidden_in.is_empty() else wet, maxf(h, 0.0))

# ---------- how she looks doing it ----------
var _y := 0.2

# Where her eyes are in each sitting recording, ahead of and above the point she is placed at. Measured with the pupils test.
const SEATED := {"sit": Vector2(0.12, 1.41), "table": Vector2(0.19, 1.41), "stool": Vector2(0.19, 1.525)}

# Which recording a chair needs, and how far she comes down from the floor line so that she touches it: she is GROW
# times the size her clips were made for. In armchairs and theatre seats her feet show, so she comes down less there.
func _settle(q: Dictionary) -> Array:
	if q.kind == "lie": return ["bed", 0.05]
	if q.zone == "kitchen": return ["stool", 0.05]
	if q.has("bench"): return ["sit", 0.075]         # by the running track: a lower seat, and grass a little below the path
	if q.zone in ["dorm", "theatre"]: return ["sit", 0.025]
	return ["table", 0.04] if game.ground.at_table(q) else ["sit", 0.04]      # wall benches stand too far from their tables

func _dress(dt: float) -> void:
	var p: Node3D = game.iris
	p.visible = hidden_in.is_empty() and (_room > 0.55 * G or Settings.saved.eyes)
	p.unseen(Settings.saved.eyes)
	p.face = "Annoyed" if game.aside.thinking() else "Resting"
	if doing == "":
		_seat_mix = move_toward(_seat_mix, 0.0 if seat.is_empty() else 1.0, dt / 0.55)
	_y = h if absf(h - _y) > 1.2 or not is_nan(air) or swim else lerpf(_y, h, 1.0 - exp(-14.0 * dt))     # glide up steps
	p.speed = pace.length() if is_nan(air) else 0.0
	p.ground_y = maxf(game.ground.height(zone, x, y, h), -0.02)
	var at := Vector3(x, _y, -y)
	var face := body
	var lie := 0.0
	p.pose = "wade" if swim else "crouch" if low else "" if is_nan(air) and vz == 0.0 else "air" if vz > 0.0 else "hop"
	p.pose_speed = 5.0
	if not seat.is_empty():
		_last_seat = seat
	if doing in ["down", "sat", "up", "leap", "climb"]:
		_place()
		p.pose = _settle(seat)[0] if doing == "sat" else ""
		p.look_at_point = null
		var k := smoothstep(0.0, 1.0, _seat_mix)
		if doing not in ["leap", "climb"]:
			p.ground_y = lerpf(p.ground_y, seat.h, k)
			game.world.thin(smoothstep(0.0, 0.15, _seat_mix) if seat.kind == "lie" else 0.0)      # out of the way before she is lying in it
		return
	if _seat_mix > 0.0 and not _last_seat.is_empty():
		var q := _last_seat
		var k := smoothstep(0.0, 1.0, _seat_mix)
		var spot := Vector3(q.cam[0], q.h, -q.cam[1])
		if q.kind != "stand":
			var how := _settle(q)
			spot.y -= how[1]
			if not seat.is_empty():
				p.pose = how[0]
			if q.kind == "lie":
				lie = k
		face = lerp_angle(body, q.yaw, k)
		at = at.lerp(spot, k)
		p.pose_speed = 2.2
	p.global_position = at
	p.face_way(face)
	p.look_at_point = null
	# lying down puts the view inside the window's shaft of light: thin it out
	game.world.thin(lie)

var _last_seat := {}

# ---------- the view ----------
func view(dt: float) -> Transform3D:
	var dir := Basis(Vector3.UP, yaw - PI / 2) * Basis(Vector3.RIGHT, pitch)
	if not hidden_in.is_empty():             # looking out from the hiding place
		return Transform3D(dir, Vector3(hidden_in.cam[0], hidden_in.cam[2], -hidden_in.cam[1]))
	if Settings.saved.eyes:
		return Transform3D(dir, _out_of_her_eyes(dt))
	_back = lerpf(_back, zoom, 1.0 - exp(-10.0 * dt))
	var close := 1.0 - smoothstep(NEAR, 2.4, _back)          # near her, the view settles on her face
	var goal := lerpf(1.55, 1.52, close) * G
	if low: goal = 1.15 * G
	if not seat.is_empty(): goal = lerpf(goal, {"stand": 1.55 * G, "sit": 0.46 + 0.70 * G, "lie": 0.75}[seat.kind], _seat_mix if doing else 1.0)
	_lift = lerpf(_lift, goal, 1.0 - exp(-7.0 * dt))
	var p: Vector3 = Vector3(x, _y, -y)
	if _seat_mix > 0.0 and not _last_seat.is_empty():
		p = p.lerp(Vector3(_last_seat.cam[0], _last_seat.h if _last_seat.kind != "lie" else _last_seat.cam[2] - 0.55, -_last_seat.cam[1]), smoothstep(0, 1, _seat_mix))
	if doing in ["leap", "climb"]:           # with her down into the water and out again
		var j: Vector3 = game.iris.hips()
		p = Vector3(j.x - cos(body) * 0.036 * G, minf(_y, j.y - 0.937 * G) if doing == "leap" else maxf(BOTTOM, j.y - 0.937 * G), j.z + sin(body) * 0.036 * G)      # standing, her hips are that far ahead
	if Settings.saved.bob and is_nan(air) and not swim:
		_bob += pace.length() * dt * 2.6
		p.y += sin(_bob) * 0.018 * clampf(pace.length() / WALK, 0.0, 1.4)
	return chase(p + Vector3(0, _lift, 0), dir, zone, dt)

func _out_of_her_eyes(dt: float) -> Vector3:
	if doing in ["down", "up", "leap", "climb"]:       # carried by her head through the move, from where her eyes were to where they will be
		return game.iris.head() + _gaze_from.lerp(_gaze_to, smoothstep(0.0, 1.0, game.iris.act_done()))
	_eye = lerpf(_eye, 1.02 * G if low else EYE, 1.0 - exp(-10.0 * dt))
	var p := Vector3(x, _y + _eye, -y)
	if Settings.saved.bob and is_nan(air) and not swim:
		var v := pace.length()
		var beat: float = game.iris.beat()             # 0 as her left foot lands, half as the right does
		var much := clampf(v / WALK, 0.0, 1.3) / _near
		p.y -= cos(beat * TAU * 2.0) * 0.022 * much
		p += Vector3(sin(yaw), 0, cos(yaw)) * sin(beat * TAU) * 0.014 * much
	if _seat_mix > 0.0 and not _last_seat.is_empty():
		p = p.lerp(_seated_eyes(_last_seat), smoothstep(0, 1, _seat_mix))
	return p

func _seated_eyes(q: Dictionary) -> Vector3:
	if q.kind != "sit":
		return Vector3(q.cam[0], q.cam[2], -q.cam[1])
	var how := _settle(q)
	var eyes: Vector2 = SEATED[how[0]]
	return Vector3(q.cam[0] + cos(q.yaw) * eyes.x, q.h + eyes.y - how[1], -q.cam[1] - sin(q.yaw) * eyes.x)

# The view from behind, kept out of walls. Also used by the story.
func chase(top: Vector3, dir: Basis, z: String, dt: float, back := _back) -> Transform3D:
	var room: float = clampf(game.ground.clear_way(z, top, top + dir.z * (back + 0.1)) - 0.1, 0.3, back)
	if dir.z.y < 0.0:                        # looking up: stay above the floor
		room = minf(room, maxf(0.3, (top.y - (0.12 + minf(_y, top.y - 0.3))) / -dir.z.y))
	_room = room if room < _room else lerpf(_room, room, 1.0 - exp(-8.0 * dt))
	return Transform3D(dir, top + dir.z * _room)
