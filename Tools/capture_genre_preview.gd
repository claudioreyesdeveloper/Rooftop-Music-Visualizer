extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() < 2 or arguments.size() > 3:
		push_error("Expected GENRE, OUTPUT_PNG, and optional SECONDS.")
		quit(2)
		return
	var scene_script := load("res://Scripts/rooftop_scene.gd")
	var visual_scene: Node3D = scene_script.new()
	get_root().add_child(visual_scene)
	visual_scene.set_genre(arguments[0])
	visual_scene.set_bpm(112.0)
	visual_scene.set_song_title("")
	visual_scene.set_offline_rendering(true)
	for ignored in range(8):
		await process_frame
	var seconds := float(arguments[2]) if arguments.size() == 3 else 0.0
	for ignored in range(int(seconds * 30.0)):
		visual_scene.advance_offline_frame()
	var image := get_root().get_texture().get_image()
	var error := image.save_png(arguments[1])
	print("GENRE_PREVIEW genre=%s path=%s error=%d" % [arguments[0], arguments[1], error])
	quit(error)
