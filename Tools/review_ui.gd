extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var main: Node = load("res://Scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in range(4): await process_frame
	main.control_widgets["camera_oscillation"].value = 0.0
	main.control_widgets["lighting_reactivity"].value = 0.5
	assert(main.visual_scene.camera_oscillation == 0.0 and main.visual_scene.lighting_reactivity == 0.5)
	main.control_widgets["dance_INTRO"].item_selected.emit(1)
	main.control_widgets["dance_PEAK"].item_selected.emit(2)
	assert(main.visual_scene.dance_section_assignments.has("INTRO") and main.visual_scene.dance_section_assignments.has("PEAK"))
	main._set_busy(true)
	assert(root.disable_3d and main.visual_scene.process_mode == Node.PROCESS_MODE_DISABLED)
	main._set_busy(false)
	assert(not root.disable_3d)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("UI_SUSPENSION_PASS")
	quit()
