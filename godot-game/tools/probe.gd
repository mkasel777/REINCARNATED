extends SceneTree
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	for who in ["iris", "aero"]:
		var m: Node3D = load("res://people/%s.glb" % who).instantiate()
		root.add_child(m)
		await process_frame
		var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		var an: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		print(who, " skeleton at ", sk.global_transform, " bones ", sk.get_bone_count(), " surfaces ", (m.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.get_surface_count())
		for b in ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "Spine02", "Spine", "neck", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"]:
			print("  ", b, " ", (sk.global_transform * sk.get_bone_global_rest(sk.find_bone(b)).origin).snapped(Vector3.ONE * 0.001))
		for c in an.get_animation_list():
			if not ("walk" in c or "run" in c): continue
			an.play(c)
			var n := 120
			var L: float = an.get_animation(c).length
			var row := ""
			var prev := []
			var sp := []
			for i in n:
				an.seek(L * i / n, true)
				var now := []
				for f in ["LeftToeBase", "RightToeBase", "Hips"]:
					now.append(sk.global_transform * sk.get_bone_global_pose(sk.find_bone(f)).origin)
				if prev and minf(now[0].y, prev[0].y) == minf(now[0].y, now[1].y):
					sp.append(-(now[0].z - prev[0].z) / (L / n))
				if i % 3 == 0: row += "%.2f/%.2f " % [now[0].y, now[0].z]
				prev = now
			sp.sort()
			print("  ", c, " length ", L, " ground speed ", sp[sp.size() / 2], " hips ", prev[2], "\n   ", row)
		m.queue_free()
	quit()
