extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 2:
		push_error("Expected VENUE_PATH and OUTPUT_PNG.")
		quit(2)
		return
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	var load_error := document.append_from_file(arguments[0], state)
	if load_error != OK:
		push_error("Could not load venue: %s" % arguments[0])
		quit(3)
		return
	var venue := document.generate_scene(state)
	get_root().add_child(venue)
	var bounds_state := {"found": false, "bounds": AABB()}
	_collect_bounds(venue, Transform3D.IDENTITY, bounds_state)
	if not bool(bounds_state.found):
		push_error("Venue has no meshes: %s" % arguments[0])
		quit(4)
		return
	var bounds: AABB = bounds_state.bounds
	var horizontal_extent := maxf(bounds.size.x, bounds.size.z)
	var scale_value := 24.0 / maxf(horizontal_extent, 0.001)
	var center := bounds.get_center()
	venue.scale = Vector3.ONE * scale_value
	venue.position = Vector3(-center.x * scale_value, -bounds.position.y * scale_value, -center.z * scale_value)

	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#13151d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d8e3ff")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.environment = env
	get_root().add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	light.light_energy = 1.8
	light.shadow_enabled = true
	get_root().add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(20.0, 13.0, 24.0)
	camera.fov = 48.0
	get_root().add_child(camera)
	camera.look_at(Vector3(0.0, minf(bounds.size.y * scale_value * 0.35, 5.0), 0.0), Vector3.UP)
	for ignored in range(12):
		await process_frame
	var image := get_root().get_texture().get_image()
	var error := image.save_png(arguments[1])
	print("VENUE_OVERVIEW path=%s output=%s error=%d" % [arguments[0], arguments[1], error])
	quit(error)

func _collect_bounds(node: Node, inherited: Transform3D, state: Dictionary) -> void:
	var current := inherited
	if node is Node3D:
		current = inherited * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh != null:
			var transformed := current * mesh_node.get_aabb()
			state.bounds = transformed if not bool(state.found) else (state.bounds as AABB).merge(transformed)
			state.found = true
	for child in node.get_children():
		_collect_bounds(child, current, state)
