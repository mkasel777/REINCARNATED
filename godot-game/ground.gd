# The walking rules of the island: what is solid, how high the floor is, and every door, seat and hiding place.
# Places are measured the island's own way: x east, y north, h up. The numbers come from world/map.json.
extends RefCounted
const R := 0.3
const STEP := 0.55
const TALL := 1.7 * preload("res://person.gd").GROW
var j: Dictionary
var grids := {}

func _init() -> void:
	j = JSON.parse_string(FileAccess.get_file_as_string("res://world/map.json"))
	_benches()
	for z: String in j.zones:
		var grid := {}
		for c: Array in j.zones[z].cols:
			var ex: float = maxf(c[3], c[4]) if c[0] == 1 else absf(c[3] * c[5]) + absf(c[4] * c[6])
			var ey: float = maxf(c[3], c[4]) if c[0] == 1 else absf(c[3] * c[6]) + absf(c[4] * c[5])
			var p := PackedFloat32Array(c)
			for x in range(floori((c[1] - ex - R) / 4), floori((c[1] + ex + R) / 4) + 1):
				for y in range(floori((c[2] - ey - R) / 4), floori((c[2] + ey + R) / 4) + 1):
					var k := Vector2i(x, y)
					if not grid.has(k):
						grid[k] = []
					grid[k].append(p)
		grids[z] = grid

# The eight benches round the running track, all facing it, with room for three on each.
# They stand where env/island.py put them (p_park).
const BENCH_IN := 0.03           # from the middle of the bench to where she is placed, towards the track
func _benches() -> void:
	for t in range(2, 56, 7):
		var a := TAU * t / 56.0
		var bend := 1.0 + 0.05 * sin(3.0 * a)
		var mid := Vector2(130.0 + cos(a) * 23.1 * bend, -4.0 + sin(a) * 31.1 * bend)
		var ahead := Vector2.from_angle(a + PI)
		for k: float in [0.0, -0.6, 0.6]:
			var p := mid + ahead.orthogonal() * k
			var c := p + ahead * BENCH_IN
			j.seats.append({"zone": "island", "x": p.x, "y": p.y, "h": 0.0, "cam": [c.x, c.y, 1.18], "yaw": wrapf(a + PI, -PI, PI), "label": "Sit down", "kind": "sit", "reach": 1.5, "bench": true})

func near(zone: String, x: float, y: float) -> Array:
	return grids[zone].get(Vector2i(floori(x / 4), floori(y / 4)), [])

static func touches(c: PackedFloat32Array, x: float, y: float, r: float) -> bool:
	var dx := x - c[1]
	var dy := y - c[2]
	if c[0] == 1.0:
		return pow(dx / (c[3] + r), 2) + pow(dy / (c[4] + r), 2) < 1.0
	var a := maxf(0.0, absf(dx * c[5] + dy * c[6]) - c[3])
	var b := maxf(0.0, absf(dy * c[5] - dx * c[6]) - c[4])
	return a * a + b * b < r * r or (a == 0.0 and b == 0.0)

func height(zone: String, x: float, y: float, feet: float) -> float:
	var g := 0.0
	for c: PackedFloat32Array in near(zone, x, y):
		if c[9] == 0.0 and c[8] > g and c[8] <= feet + STEP and touches(c, x, y, 0.05):
			g = c[8]
	return g

func inside(x: float, y: float) -> bool:
	if absf(x) < 5.1 and y > -106.6 and y < -60:
		return true
	var c := false
	var p: Array = j.safe
	var k := p.size() - 1
	for i in p.size():
		if (p[i][1] > y) != (p[k][1] > y) and x < (p[k][0] - p[i][0]) * (y - p[i][1]) / (p[k][1] - p[i][1]) + p[i][0]:
			c = not c
		k = i
	return c

func blocked(zone: String, x: float, y: float, feet: float, tall := TALL) -> bool:
	if zone == "island" and not inside(x, y):
		return true
	for c: PackedFloat32Array in near(zone, x, y):
		if c[10] == 0.0 and (feet < c[8] + 0.02 if c[9] == 1.0 else c[8] > feet + STEP and c[7] < feet + tall) and touches(c, x, y, R):
			return true
	return false

# How far a camera can go from a to b (both Godot points) before something is in the way.
func clear_way(zone: String, a: Vector3, b: Vector3, fat := 0.16) -> float:
	var d := a.distance_to(b)
	var n := maxi(1, ceili(d / 0.12))
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		for c: PackedFloat32Array in near(zone, p.x, -p.z):
			if c[9] == 0.0 and p.y > c[7] - fat and p.y < c[8] + fat and touches(c, p.x, -p.z, fat):
				return d * (i - 1) / n
	return d

# Whether a seat has a table or counter within reach of someone's hands.
func at_table(q: Dictionary) -> bool:
	var x: float = q.cam[0] + cos(q.yaw) * 0.45
	var y: float = q.cam[1] + sin(q.yaw) * 0.45
	for c: PackedFloat32Array in near(q.zone, x, y):
		if c[7] < q.h + 0.5 and c[8] > q.h + 0.7 and c[8] < q.h + 0.95 and touches(c, x, y, 0.0):
			return true
	return false

# The nearest place to p where someone has room to stand, on a floor about as high as h. NAN if there is none close by.
func clear_spot(zone: String, p: Vector2, h: float, far := 0.7) -> Vector2:
	for ring in range(0, ceili(far / 0.04) + 1):
		for k in (24 if ring else 1):
			var q := p + Vector2.from_angle(TAU * k / 24.0) * ring * 0.04
			var up := height(zone, q.x, q.y, h + 0.05)
			if absf(up - h) < 0.12 and not blocked(zone, q.x, q.y, up) and not in_pool(zone, q.x, q.y):
				return q
	return Vector2(NAN, NAN)

# A way on foot from a to b round the furniture, as a list of points ending in b. Empty if there is none within reach.
func way(zone: String, a: Vector2, ah: float, b: Vector2, bh: float, far := 3.4) -> Array[Vector2]:
	const CELL := 0.12
	if absf(ah - bh) < 0.02 and _open(zone, a, b, ah):
		return [b]
	var seen := {Vector2i.ZERO: [0.0, bh, Vector2i.ZERO]}      # searched from b back to a: cell -> [length so far, floor, next cell]
	var edge := [[a.distance_to(b), Vector2i.ZERO]]
	var done := {}
	while not edge.is_empty() and done.size() < 2500:
		var best := 0
		for i in edge.size():
			if edge[i][0] < edge[best][0]: best = i
		var c: Vector2i = edge[best][1]
		edge[best] = edge[-1]
		edge.pop_back()
		if done.has(c): continue
		done[c] = true
		var at := b + Vector2(c) * CELL
		if at.distance_to(a) <= CELL and absf(seen[c][1] - ah) < STEP:
			var list: Array[Vector2] = []
			while true:
				list.append(b + Vector2(c) * CELL)
				if c == Vector2i.ZERO: break
				c = seen[c][2]
			return _straighten(zone, a, ah, list)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n := c + d
			if done.has(n): continue
			var p := b + Vector2(n) * CELL
			if p.distance_to(b) > far or in_pool(zone, p.x, p.y): continue
			var up := height(zone, p.x, p.y, seen[c][1])
			if absf(up - seen[c][1]) > STEP or blocked(zone, p.x, p.y, up): continue
			var l: float = seen[c][0] + d.length() * CELL + absf(up - seen[c][1])     # rather round a chair than over it
			if not seen.has(n) or l < seen[n][0] - 0.0001:
				seen[n] = [l, up, c]
				edge.append([l + p.distance_to(a), n])
	return []

func _straighten(zone: String, a: Vector2, h: float, list: Array[Vector2]) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var i := 0
	while i < list.size():
		var far := i
		for k in range(list.size() - 1, i, -1):
			if _open(zone, a, list[k], h):
				far = k
				break
		a = list[far]
		h = height(zone, a.x, a.y, h)
		out.append(a)
		i = far + 1
	return out

func _open(zone: String, a: Vector2, b: Vector2, h: float) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.05))
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if in_pool(zone, p.x, p.y) or absf(height(zone, p.x, p.y, h) - h) > 0.02 or blocked(zone, p.x, p.y, h):
			return false
	return true

func in_pool(zone: String, x: float, y: float, more := 0.0) -> bool:
	return zone == "island" and absf(x - j.swim.x) < j.swim.hx + more and absf(y - j.swim.y) < j.swim.hy + more

func area(zone: String, x: float, y: float) -> String:
	for a: Dictionary in j.areas:
		if a.zone == zone and x >= a.x0 and x <= a.x1 and y >= a.y0 and y <= a.y1:
			return a.name
	return ""

# ---------- what is underfoot, for the footsteps ----------
const GLASS := ["hall", "row", "dining"]      # town hall, food court and restaurant: stained glass underfoot
func _by_road(list: Array, w: float, x: float, y: float) -> bool:
	var p := Vector2(x, y)
	for road: Array in list:
		for i in road.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, Vector2(road[i][0], road[i][1]), Vector2(road[i + 1][0], road[i + 1][1])).distance_to(p) < w:
				return true
	return false

func surface(zone: String, x: float, y: float, h: float) -> String:
	if zone == "island":
		if absf(x) < 5.6 and y < -65.5:
			return "wood"
		if h > 0.25:
			return "stone"
		if Vector2(x, y).length() < 28 or Vector2(x, y - 44).length() < 17 or (x > -151 and x < -105 and absf(y) < 29) or (x > 63 and x < 97 and y > 69 and y < 95) or (absf(x + 88) < 16 and y > 63.5 and y < 67.2) or (absf(x) < 12 and y < -30 and y > -66) or Vector2(x - 60, y).length() < 6.2:
			return "stone"
		if _by_road(j.roads.old, 2.2, x, y):
			return "stone"
		if _by_road(j.roads.loop, 1.5, x, y):
			return "sand"
		var a := atan2(y, x)
		var best := 9.0
		var far := 1.0
		for p: Array in j.shore:
			var q := absf(angle_difference(atan2(p[1], p[0]), a))
			if q < best:
				best = q
				far = Vector2(p[0], p[1]).length()
		return "sand" if Vector2(x, y).length() / far > 0.955 else "grass"
	if zone == "dorm":
		return "carpet" if absf(x) < 1.2 else "stone"
	if zone.begins_with("bed"):
		return "carpet" if absf(x) < 3.2 and absf(y - 0.6) < 2.3 else "wood"
	if zone in GLASS:
		return "glass"
	return "wood" if zone in ["theatre", "shack"] else "stone"
