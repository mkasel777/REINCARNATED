# Gives every stained-glass window its lead, its hand-blown panes, its shine, and something to be seen through it.
# The pictures come from tools/glass_art.py and tools/glass_build.gd (world/paint/glass).
extends RefCounted
const Paint := preload("res://paint.gd")
const DIR := "res://world/paint/glass/"
const OPEN := ["isl_garden", "isl_fountain", "isl_maze", "isl_park"]      # glass standing free: the real view shows through
const SAME := {"g_b_b3702370667": "g_side_b1716723663", "g_sun_b1716723663": "g_side_b1716723663", "g_win_b1716723663": "g_side_b1716723663", "gd_g_ruin2_b1716723663": "g_side_b1716723663", "g_k_b2149951764": "g_su_b938223444"}      # windows that share one picture
const FIT := DIR + "fit/"      # windows laid out again so no picture is stretched (tools/glass_fit.gd)
static var on := not "old-glass" in OS.get_cmdline_user_args()

static func dress(part: String, node: Node3D) -> void:
	if not on or part == "isl_far":
		return
	var made := {}
	for q: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var old := q.mesh.surface_get_material(0) as ShaderMaterial if q.mesh and q.mesh.get_surface_count() else null
		if old == null or not old.get_shader_parameter("kind") in [2, 3] or old.get_shader_parameter("pane") != 1.0:
			continue
		var t := old.get_shader_parameter("map_edge") as Texture2D
		var n := t.resource_path.get_file().get_basename() if t else ""
		n = SAME.get(n, n)
		if not ResourceLoader.exists(DIR + n + "_l.res"):
			continue
		var fit := FIT + part + "-" + q.name + ".res"
		if ResourceLoader.exists(fit):
			q.mesh = load(fit)
			var pics: Array = q.mesh.get_meta("pics")
			for i in pics.size():
				q.set_surface_override_material(i, look(part, old, pics[i], t.get_height()))
			continue
		if not made.has(old):
			made[old] = look(part, old, n, t.get_height())
		q.material_override = made[old]

static func look(part: String, old: ShaderMaterial, n: String, first: int) -> ShaderMaterial:
	var outdoors := part.begins_with("isl_")
	var real: bool = part in OPEN and old.get_shader_parameter("kind") == 2
	var m := Paint.mat("pane" if real else "window", {"panes": load(DIR + n + ".res"), "lead": load(DIR + n + "_l.res"), "own": load(DIR + n + "_i.res"), "joint": load(DIR + n + "_i.res"), "fine": float(load(DIR + n + "_l.res").get_height()) / first, "k": old.get_shader_parameter("k"), "clear": 1.0 if real else 0.93, "room": 1.0 if outdoors else 0.0})
	if real:
		m.render_priority = -3
	return m
