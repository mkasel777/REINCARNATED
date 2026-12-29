# Writes every low, level surface of the island to paint_src/floors.json, for tools/mask.py
extends SceneTree
func _init() -> void:
	var out := {"grass": [], "pave": [], "block": []}
	for f in DirAccess.get_files_at("res://world/zones"):
		if not f.begins_with("isl_") or f.begins_with("isl_far"): continue
		var n: Node3D = load("res://world/zones/" + f).instantiate()
		for q in n.find_children("*", "MeshInstance3D", true, false):
			var name_: String = q.name.rsplit("_", true, 1)[0]
			if q.name.begins_with("beam") or name_ in ["bark", "iron", "gold", "lamp", "linen", "fabric", "fabric2", "wood", "line"]: continue
			var a: Array = q.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[0]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in range(0, ix.size(), 3):
				var p := [v[ix[i]], v[ix[i + 1]], v[ix[i + 2]]]; var c: Vector3 = (p[1] - p[0]).cross(p[2] - p[0]); var top := maxf(p[0].y, maxf(p[1].y, p[2].y))
				if c.length() < 0.004 or absf(c.normalized().y) < 0.8 or top > 0.9 or minf(p[0].y, minf(p[1].y, p[2].y)) < -0.06: continue
				var kind := "block" if top > 0.10 else "grass" if name_ == "grass" else "pave" if name_ in ["path", "sand", "track"] else "block"
				var t := []
				for k in p: t.append_array([snappedf(k.x, 0.01), snappedf(-k.z, 0.01)])
				out[kind].append(t)
		n.free()
	FileAccess.open("res://paint_src/floors.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	for k in out: print(k, " ", out[k].size())
	quit()
