class_name VenueLoader
extends RefCounted

static func add_authored_glb(
	parent: Node3D,
	path: String,
	scale_value: float,
	position_value: Vector3,
	rotation_degrees_value := Vector3.ZERO
) -> Node3D:
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	var error := document.append_from_file(path, state)
	if error != OK:
		push_error("Could not load venue %s (error %d)." % [path, error])
		return null
	var scene := document.generate_scene(state)
	if scene == null:
		push_error("Could not generate venue scene %s." % path)
		return null
	var venue := Node3D.new()
	venue.name = path.get_file().get_basename().to_pascal_case()
	venue.position = position_value
	venue.rotation_degrees = rotation_degrees_value
	venue.scale = Vector3.ONE * scale_value
	parent.add_child(venue)
	venue.add_child(scene)
	venue.set_meta("source_path", path)
	venue.set_meta("authored_scale", scale_value)
	venue.set_meta("authored_position", position_value)
	venue.set_meta("authored_rotation", rotation_degrees_value)
	return venue

static func add_fitted_glb(
	parent: Node3D,
	path: String,
	target_width: float,
	target_height: float,
	floor_y: float,
	center_z: float,
	rotation_y_degrees := 0.0,
	ignored_mesh_prefixes: Array[String] = []
) -> Node3D:
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	var error := document.append_from_file(path, state)
	if error != OK:
		push_error("Could not load venue %s (error %d)." % [path, error])
		return null
	var scene := document.generate_scene(state)
	if scene == null:
		push_error("Could not generate venue scene %s." % path)
		return null
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		for pattern in ignored_mesh_prefixes:
			var node_name := String(mesh_node.name)
			var matches := node_name == pattern or (pattern.ends_with("*") and node_name.begins_with(pattern.trim_suffix("*")))
			if matches:
				mesh_node.visible = false
				break
	var bounds_state := {"found": false, "bounds": AABB()}
	_collect_bounds(scene, Transform3D.IDENTITY, bounds_state)
	if not bool(bounds_state.found):
		push_error("Venue contains no renderable meshes: %s." % path)
		scene.free()
		return null
	var bounds: AABB = bounds_state.bounds
	var width_scale := target_width / maxf(bounds.size.x, 0.001)
	var height_scale := target_height / maxf(bounds.size.y, 0.001)
	var fitted_scale := minf(width_scale, height_scale)
	var center := bounds.get_center()

	var venue := Node3D.new()
	venue.name = path.get_file().get_basename().to_pascal_case()
	venue.position = Vector3(0.0, floor_y, center_z)
	venue.rotation_degrees.y = rotation_y_degrees
	parent.add_child(venue)
	scene.scale = Vector3.ONE * fitted_scale
	scene.position = Vector3(-center.x * fitted_scale, -bounds.position.y * fitted_scale, -center.z * fitted_scale)
	venue.add_child(scene)
	venue.set_meta("source_path", path)
	venue.set_meta("source_bounds", bounds)
	venue.set_meta("fitted_scale", fitted_scale)
	return venue

static func _collect_bounds(node: Node, inherited: Transform3D, state: Dictionary) -> void:
	var current := inherited
	if node is Node3D:
		current = inherited * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh != null and mesh_node.visible:
			var transformed := current * mesh_node.get_aabb()
			state.bounds = transformed if not bool(state.found) else (state.bounds as AABB).merge(transformed)
			state.found = true
	for child in node.get_children():
		_collect_bounds(child, current, state)
