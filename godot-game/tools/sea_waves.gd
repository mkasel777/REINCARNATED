extends SceneTree      # see sea_waves.py
func _initialize() -> void:
	var i := Image.create_from_data(512, 512, false, Image.FORMAT_RGBAH, FileAccess.get_file_as_bytes(OS.get_cmdline_user_args()[0])); i.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(i), "res://world/paint/sea_waves.res", ResourceSaver.FLAG_COMPRESS); quit()
