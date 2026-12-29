# Characters living on the island while the player walks about: they stroll between spots near
# their home, stop, look round, do something of their own, and notice Iris when she comes by.
extends Node
const G := preload("res://person.gd").GROW
const LIVES := {
	"JUNE": {"home": "Garden", "pace": 0.97, "hello": "June_wave", "habits": ["June_resolve"], "fright": "June_startle"},
	"ESME": {"home": "Fountain court", "pace": 0.72, "hello": "Esme_welcome", "habits": ["Esme_fix", "Esme_bless"], "fright": ""},
}
const FAR := 55.0          # further off than this they are not drawn
const ROOM := 0.55 * G         # how close Iris can come to one of them
var game: Node             # main.gd
var all: Array[Dictionary] = []

# Called behind the black screen the first time the island opens.
func fill() -> void:
	if not all.is_empty():
		return
	for who: String in LIVES:
		var life: Dictionary = LIVES[who]
		var a: Dictionary
		for q: Dictionary in game.ground.j.areas:
			if q.zone == "island" and q.name == life.home:
				a = q
		var p: Node3D = game.add_person(who)
		var one := {"who": who, "life": life, "body": p, "zone": "island", "area": a, "at": Vector2.ZERO, "h": 0.0, "y": 0.0, "way": 0.0,
			"goal": null, "wait": 2.0, "hello": 0.0, "scare": 0.0, "stuck": 0.0, "light": Vector3.ONE, "look": 0.0, "side": Vector3.ZERO}
		var from: Dictionary = game.ground.j.start        # somewhere Iris can get to, so they never start fenced in
		for q: Dictionary in game.ground.j.places:
			if q.name == life.home:
				from = q
		one.at = Vector2(from.x, from.y)
		one.h = game.ground.height("island", from.x, from.y, from.get("h", 0.0) + 0.1)
		for i in 8:
			_next(one)
			if one.goal != null:
				one.h = _path(one.zone, one.at, one.h, one.goal)
				one.at = one.goal
		one.goal = null
		one.y = one.h
		p.visible = false
		p.stepped.connect(func(f: int) -> void: _step(one, f))
		all.append(one)

func _open(z: String, x: float, y: float, h: float) -> bool:      # room to stand, with a little to spare
	var g: RefCounted = game.ground
	if g.blocked(z, x, y, h) or g.in_pool(z, x, y, 1.0):
		return false
	for i in 6:
		var a := TAU * i / 6.0
		if g.blocked(z, x + cos(a) * 0.35, y + sin(a) * 0.35, h):
			return false
	return true

# The height at the far end if one can walk straight there, or NAN.
func _path(z: String, a: Vector2, h: float, b: Vector2) -> float:
	var n := ceili(a.distance_to(b) / 0.25)
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		var up: float = game.ground.height(z, p.x, p.y, h)
		if absf(up - h) > 0.3 or not _open(z, p.x, p.y, up):
			return NAN
		h = up
	return h

func _next(one: Dictionary) -> void:
	var a: Dictionary = one.area
	var best = null
	var score := -INF
	for i in 24:
		var p: Vector2 = one.at + Vector2.from_angle(randf() * TAU) * randf_range(3.0, 11.0)
		if p.x < a.x0 or p.x > a.x1 or p.y < a.y0 or p.y > a.y1:
			continue
		var h := _path(one.zone, one.at, one.h, p)
		if is_nan(h):
			continue
		var s: float = randf() * 3.0 + p.distance_to(one.at) * 0.15
		if game.ground.surface(one.zone, p.x, p.y, h) in ["stone", "sand"]:      # paths rather than flowers
			s += 3.0
		if s > score:
			score = s
			best = p
	one.goal = best
	one.wait = 1.5

func blocks(z: String, x: float, y: float, from: Vector2) -> bool:  # Iris cannot walk through them, but can always step away
	for one in all:
		var d: float = one.at.distance_to(Vector2(x, y))
		if one.zone == z and d < ROOM and d < one.at.distance_to(from):
			return true
	return false

# Puts one of them right beside Iris, wherever she is. Says why not when there is no room.
func call_over(who: String) -> String:
	var pl: Node = game.player
	if not game.walking or pl.busy:
		return ""
	if pl.swim or not is_nan(pl.air) or pl.vz != 0.0:
		return "%s can come once Iris is on solid ground." % who.capitalize()
	fill()
	var one: Dictionary
	for q in all:
		if q.who == who:
			one = q
	var g: RefCounted = game.ground
	var iris := Vector2(pl.x, pl.y)
	var feet: float = pl.h
	if not pl.hidden_in.is_empty():                       # come to where she stood before hiding
		iris = Vector2(pl.before.x, pl.before.y)
		feet = pl.before.h
	var best = null
	var height := 0.0
	var score := INF
	for far: float in [1.2, 1.0, 1.5, 0.8, 1.9, 2.4, 3.0]:
		for i in 24:
			var a: float = pl.yaw + TAU * i / 24.0
			var p := iris + Vector2.from_angle(a) * far
			var h := feet
			var clear := true
			for k in range(1, 13):                           # nothing between the two, and no drop
				var m := iris.lerp(p, k / 12.0)
				var up: float = g.height(pl.zone, m.x, m.y, h)
				if absf(up - h) > 0.55 or absf(up - feet) > 0.9 or g.in_pool(pl.zone, m.x, m.y, 0.3) or (k > 3 and g.blocked(pl.zone, m.x, m.y, up)):
					clear = false
					break
				h = up
			if not clear:
				continue
			for q in all:
				if q != one and q.zone == pl.zone and q.at.distance_to(p) < 0.9:
					clear = false
			if not clear:
				continue
			# ahead of the view and a little to one side is best; tight spots and far ones are worse
			var s := absf(absf(angle_difference(pl.yaw, a)) - 0.55) + absf(far - 1.2) * 1.5 + absf(h - feet) + (0.0 if _open(pl.zone, p.x, p.y, h) else 1.5)
			if s < score:
				score = s
				best = p
				height = h
	if best == null:
		return "No room for %s here." % who.capitalize()
	if not Settings.saved.others:
		Settings.put("others", true)
	var wide := 14.0 if pl.zone == "island" else 7.0       # from now on they stroll about here
	one.zone = pl.zone
	one.area = {"x0": best.x - wide, "x1": best.x + wide, "y0": best.y - wide, "y1": best.y + wide}
	one.at = best
	one.h = height
	one.y = height
	one.way = (iris - best).angle()
	one.goal = null
	one.stuck = 0.0
	one.scare = 6.0
	one.hello = 0.0
	one.wait = 12.0
	one.body.stop()
	return ""

func _step(one: Dictionary, f: int) -> void:
	var d: float = one.at.distance_to(Vector2(game.player.x, game.player.y))
	if one.body.visible and one.zone == game.player.zone and d < 16.0:
		game.sounds.step(one.who, f, game.ground.surface(one.zone, one.at.x, one.at.y, one.h), 0.6 * (1.0 - d / 16.0), d)

func tick(dt: float) -> void:
	var here: bool = game.walking and Settings.saved.others
	var iris := Vector2(game.player.x, game.player.y)
	for one in all:
		var p: Node3D = one.body
		var d: float = one.at.distance_to(iris)
		var shown: bool = here and one.zone == game.player.zone and d < FAR
		p.visible = shown
		p.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
		if shown and not game.player.busy:
			_live(one, p, iris, d, dt)

func _live(one: Dictionary, p: Node3D, iris: Vector2, d: float, dt: float) -> void:
	one.hello -= dt
	one.scare -= dt
	var hidden: bool = not game.player.hidden_in.is_empty()
	var to: Vector2 = iris - one.at
	var ahead := cos(angle_difference(one.way, to.angle()))
	var sees: bool = not hidden and d < 5.0 and ahead > -0.2
	var want := 0.0
	var turn_to: Variant = null
	if p.special != "":                                  # in the middle of a gesture
		if d < 5.0 and p.special in [one.life.hello, one.life.fright]:
			turn_to = to.angle()
	elif not hidden and one.life.fright != "" and d < 2.2 and game.player.pace.length() > 3.4 and one.scare <= 0.0:
		one.scare = 25.0                                 # someone came running up
		one.goal = null
		one.wait = 3.0
		p.special = one.life.fright
	elif sees and d < 3.4 and one.hello <= 0.0:
		one.hello = 45.0
		one.goal = null
		one.wait = 2.5
		p.special = one.life.hello
	elif one.goal != null:
		var way: Vector2 = one.goal - one.at
		if way.length() < 0.15:
			one.goal = null
			one.wait = randf_range(3.0, 8.0)
			if randf() < 0.55:
				p.special = one.life.habits.pick_random()
		else:
			turn_to = way.angle()
			var facing := cos(angle_difference(one.way, turn_to))
			want = one.life.pace * G * clampf((facing - 0.5) * 2.0, 0.0, 1.0) * clampf(way.length() / 0.5, 0.35, 1.0)
			if d < 1.3 and to.dot(way) > 0.0 and not hidden:       # Iris is in the way: wait, then go elsewhere
				want = 0.0
				one.stuck += dt
				if one.stuck > 2.5:
					one.goal = null
					one.wait = 0.5
			else:
				one.stuck = 0.0
	else:
		one.wait -= dt
		if one.wait <= 0.0:
			_next(one)
	p.speed = move_toward(p.speed, want, dt * 2.5)
	if turn_to != null:
		one.way += clampf(angle_difference(one.way, turn_to), -2.6 * dt, 2.6 * dt)
	if p.speed > 0.01:
		var to_: Vector2 = one.at + Vector2.from_angle(one.way) * p.speed * dt
		var up: float = game.ground.height(one.zone, to_.x, to_.y, one.h)
		if game.ground.blocked(one.zone, to_.x, to_.y, up) or absf(up - one.h) > 0.35:
			one.goal = null
			one.wait = 1.0
		else:
			one.at = to_
			one.h = up
	one.y = lerpf(one.y, one.h, 1.0 - exp(-12.0 * dt))
	p.global_position = Vector3(one.at.x, one.y, -one.at.y)
	p.face_way(one.way)
	p.ground_y = maxf(one.h, -0.02)
	# eyes: on Iris when she is near, otherwise wandering while standing still
	if sees:
		p.look_at_point = game.iris.head()
	elif p.speed < 0.1 and p.special == "":
		one.look -= dt
		if one.look <= 0.0:
			one.look = randf_range(1.5, 4.0)
			var a: float = one.way + randf_range(-0.9, 0.9)
			one.side = Vector3(cos(a) * 5.0, randf_range(1.0, 2.4), -sin(a) * 5.0)
		p.look_at_point = p.global_position + one.side
	else:
		p.look_at_point = null
	p.face = "Small smile" if sees else "Resting"

func light(one: Dictionary, dt: float) -> Vector3:      # each stands in light of their own
	var at: Vector3 = one.body.global_position
	var b: Vector3 = game.world.light_near(at) + game.world.lamps_near(at + Vector3(0, 1, 0))
	b /= 1.0 + 0.9 * maxf(0.0, b.dot(Vector3(0.3, 0.59, 0.11)) - 0.35)
	one.light = one.light.lerp(b, 1.0 - exp(-4.0 * dt))
	return one.light
