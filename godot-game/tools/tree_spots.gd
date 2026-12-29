# Finds every tree standing on the island (trunk, size, light, which leaves belong to it) and writes world/paint/trees.dat,
# so that new trees can stand exactly where the old ones do. Run: Godot --headless --path . -s tools/tree_spots.gd
extends SceneTree
func _initialize() -> void:
	var out := {}; var t0 := Time.get_ticks_msec(); var all := ["isl_ground", "isl_south", "isl_hall", "isl_garden", "isl_fountain", "isl_west", "isl_pool", "isl_maze", "isl_park"]
	for part: String in all:
		print(part, " at ", Time.get_ticks_msec() - t0)
		var top: Node3D = load("res://world/zones/%s.scn" % part).instantiate()
		out[part] = _part(part, top)
		top.free()
	var f := FileAccess.open("res://world/paint/trees.dat", FileAccess.WRITE); f.store_var(out); f.close()
	quit()

var up: PackedInt32Array
func _root(i: int) -> int:
	while up[i] != i:
		up[i] = up[up[i]]; i = up[i]
	return i
func _part(part: String, top: Node3D) -> Dictionary:
	var bits := []          # separate pieces of bark: [node, triangles, box]
	for q: MeshInstance3D in top.find_children("bark_*", "MeshInstance3D", true, false):
		var a := q.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var same := {}; var id := PackedInt32Array(); up = PackedInt32Array()
		for p in v:
			var k := Vector3i(p * 500.0)
			if not same.has(k): same[k] = up.size(); up.append(up.size())
			id.append(same[k])
		for i in range(0, ix.size(), 3):
			for j in [1, 2]: var x := _root(id[ix[i]]); var y := _root(id[ix[i + j]]); up[x] = y
		var got := {}
		for i in range(0, ix.size(), 3):
			var g := _root(id[ix[i]])
			if not got.has(g): got[g] = [q.name, PackedInt32Array(), AABB(v[ix[i]], Vector3.ZERO), PackedVector3Array()]
			got[g][1].append(i)
			for j in 3: got[g][2] = got[g][2].expand(v[ix[i + j]]); got[g][3].append(v[ix[i + j]])
		bits.append_array(got.values())
	var trees := []; var bark := {}
	for b in bits:
		var box: AABB = b[2]
		if (box.position.y < 0.6 or part == "isl_fountain" and absf(fposmod(box.position.y + 0.25, 1.0) - 0.25) < 0.1 and box.position.y < 5.0) and box.end.y > 1.4 and maxf(box.size.x, box.size.z) < 1.0 + box.size.y * 0.35 and box.size.y > maxf(box.size.x, box.size.z) * 2.0:
			var low := Vector3.ZERO; var n := 0; var tip := Vector3.ZERO; var m := 0
			for p in b[3]:
				if p.y < box.position.y + 0.05: low += p; n += 1
				if p.y > box.end.y - 0.4: tip += p; m += 1
			trees.append({"at": low / n, "tip": tip / m, "h": box.size.y, "leaves": [], "light": Color(0, 0, 0), "blos": 0, "bit": b, "lo": 1e9, "hi": 0.0, "wide": 0.0})
	var near_ := {}       # which stems are close to each 8 m square
	for t: Dictionary in trees:
		for x in range(-1, 2): for z in range(-1, 2):
			var k := Vector2i(floori(t.at.x / 8) + x, floori(t.at.z / 8) + z)
			if not near_.has(k): near_[k] = []
			near_[k].append(t)
	for node: MultiMeshInstance3D in top.find_children("plants_*", "MultiMeshInstance3D", true, false):      # first: which stems carry a narrow column of leaves
		var a: PackedFloat32Array = node.get_meta("near"); var ids: PackedInt32Array = node.get_meta("ids")
		for i in ids.size():
			if ids[i] / 3 == 2:
				var p := Vector3(a[i * 16 + 3], a[i * 16 + 7], a[i * 16 + 11])
				for t: Dictionary in near_.get(Vector2i(floori(p.x / 8), floori(p.z / 8)), []): if Vector2(p.x - t.at.x, p.z - t.at.z).length() < 0.25: t.core = t.get("core", 0) + 1
	var left := []; var drop := {}; var rng: float = top.get_meta("rng")
	for node: MultiMeshInstance3D in top.find_children("plants_*", "MultiMeshInstance3D", true, false):
		var a: PackedFloat32Array = node.get_meta("near"); var ids: PackedInt32Array = node.get_meta("ids")
		for i in ids.size():
			var kind := ids[i] / 3
			if kind != 2 and kind != 3: continue
			var o := i * 16; var p := Vector3(a[o + 3], a[o + 7], a[o + 11]); var best := 1e9; var who := {}
			for t: Dictionary in near_.get(Vector2i(floori(p.x / 8), floori(p.z / 8)), []):
				var d := Vector2(p.x - t.at.x, p.z - t.at.z).length(); var y: float = p.y - t.at.y
				if d < best and (d < 0.6 and y > 0.2 if t.get("core", 0) >= 8 else d < 7.5 and y > 2.3): best = d; who = t
			if who.is_empty():
				if p.y > 4.5: left.append(Vector3i(p))
				continue
			who.leaves.append([node.name, i, best, p.y - who.at.y]); who.light += Color(pow(a[o + 12], 2.2), pow(a[o + 13], 2.2), pow(a[o + 14], 2.2)) * rng; who.blos += 1 if kind == 3 else 0
	var good := []
	for t: Dictionary in trees:
		if t.leaves.size() < 5: continue
		var gaps: Array = t.leaves.map(func(l: Array) -> float: return l[2]); gaps.sort(); var slim: bool = t.get("core", 0) >= 8
		var d := []; var y := []
		for l in t.leaves: d.append(l[2]); y.append(l[3])
		d.sort(); y.sort(); var n := d.size(); var wide: float = d[int(n * 0.9)]; var hi: float = minf(y[-1], t.h * 3.3) if slim else y[-1]; var lo: float = y[0]
		for l in t.leaves:
			if not drop.has(String(l[0])): drop[String(l[0])] = PackedInt32Array()
			drop[String(l[0])].append(l[1])
		good.append({"at": t.at, "h": t.h, "wide": wide, "lo": lo, "hi": hi, "tall": slim, "blos": t.blos * 2 > n, "light": Color(t.light.r / n, t.light.g / n, t.light.b / n), "n": n})
		for b in bits:
			var own: bool = b == t.bit
			if not own:
				var c: Vector3 = b[2].get_center(); var away := Vector2(c.x - t.at.x, c.z - t.at.z).length()
				own = away < (0.4 if slim else 0.75) or (not slim and b[2].position.y > 1.6 and away < wide * 0.95 and b[2].end.y < hi + 1.0)
			if own:
				if not bark.has(String(b[0])): bark[String(b[0])] = PackedInt32Array()
				bark[String(b[0])].append_array(b[1])
	print(part, ": pieces ", bits.size(), "  stems ", trees.size(), "  trees ", good.size(), "  tall ", good.filter(func(g: Dictionary) -> bool: return g.tall).size(), "  blossom ", good.filter(func(g: Dictionary) -> bool: return g.blos).size())
	var far_ := []
	for q: Vector3i in left:
		if far_.all(func(b: Vector3i) -> bool: return Vector3(b - q).length() > 6.0): far_.append(q)
	print("    high leaves without a tree: ", left.size(), " ", far_)
	return {"trees": good, "leaves": drop, "bark": bark}
