# Stained glass, step 1: `-- out <folder>` writes every glass picture as png. Then tools/glass_art.py paints the windows anew (tools/glass_relief.py only traces the old ones). Step 2: `-- in <folder>` packs the results into world/paint/glass.
extends SceneTree
const OUT := "res://world/paint/glass/"
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "out":
		for f in DirAccess.get_files_at("res://world/tex"):
			if (f.begins_with("g_") or f.contains("_g_")) and not f.begins_with("g_screen"):
				var x: Image = load("res://world/tex/" + f).get_image()
				if x.is_compressed(): x.decompress()
				x.clear_mipmaps(); x.convert(Image.FORMAT_RGB8); x.save_png(a[1] + "/" + f.get_basename() + ".png"); print(f, x.get_size())
	else:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://world/paint/glass"))
		var all := DirAccess.get_files_at(a[1])
		for z in all.size():
			var f := all[z]
			if not f.ends_with(".png") or (a.size() > 3 and z % int(a[3]) != int(a[2])): continue
			var x := Image.load_from_file(a[1] + "/" + f); var relief := f.ends_with("_l.png")
			if relief:      # two plain pictures, uncompressed, or the lead's edges fray: _l distance, _i (half size) the pane's own numbers and solder
				x.convert(Image.FORMAT_RGBA8); var b := x.get_data(); var l := PackedByteArray(); var own := PackedByteArray(); var w := x.get_width(); var h := x.get_height(); l.resize(w * h); own.resize(w * h / 4 * 3)
				for i in w * h: l[i] = b[i * 4]
				for j in h / 2: for i in w / 2:
					var o := (j * w / 2 + i) * 3; var q := (j * 2 * w + i * 2) * 4; own[o] = b[q + 1]; own[o + 1] = b[q + 2]; own[o + 2] = b[q + 3]
				for q: Array in [["_l", Image.create_from_data(w, h, false, Image.FORMAT_R8, l)], ["_i", Image.create_from_data(w / 2, h / 2, false, Image.FORMAT_RGB8, own)]]:
					q[1].generate_mipmaps(); ResourceSaver.save(ImageTexture.create_from_image(q[1]), OUT + f.get_basename().trim_suffix("_l") + q[0] + ".res", ResourceSaver.FLAG_COMPRESS)
				continue
			x.convert(Image.FORMAT_RGB8); x.generate_mipmaps(); x.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
			ResourceSaver.save(ImageTexture.create_from_image(x), OUT + f.get_basename() + ".res", ResourceSaver.FLAG_COMPRESS)
	quit()
