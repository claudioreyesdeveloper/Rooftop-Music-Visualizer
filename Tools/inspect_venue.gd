extends SceneTree

func _initialize() -> void:
	for path in OS.get_cmdline_user_args():
		var state := GLTFState.new()
		var document := GLTFDocument.new()
		var result := document.append_from_file(path, state)
		if result != OK:
			print("VENUE_ERROR path=%s" % path)
			continue
		var root := document.generate_scene(state)
		root.name = "VenueInspection"
		get_root().add_child(root)
		var combined := AABB()
		var found := false
		var meshes := 0
		var entries: Array = []
		_collect_meshes(root, Transform3D.IDENTITY, entries)
		for entry in entries:
			var bounds: AABB = entry.bounds
			combined = bounds if not found else combined.merge(bounds)
			found = true
			meshes += 1
			print("  MESH name=%s position=%s size=%s" % [entry.name, bounds.position, bounds.size])
		print("VENUE path=%s meshes=%d position=%s size=%s children=%d" % [path, meshes, combined.position, combined.size, root.get_child_count()])
		root.queue_free()
	quit()

func _collect_meshes(node: Node, inherited: Transform3D, entries: Array) -> void:
	var current := inherited
	if node is Node3D:
		current = inherited * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh != null:
			entries.append({"name": String(mesh_node.name), "bounds": current * mesh_node.get_aabb()})
	for child in node.get_children():
		_collect_meshes(child, current, entries)
