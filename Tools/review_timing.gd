extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene := load("res://Scripts/rooftop_scene.gd").new() as Node3D
	root.add_child(scene)
	scene.set_offline_rendering(true)
	var inventory: Array = []
	var player: AnimationPlayer = scene.dancer_player
	for name in player.get_animation_list():
		var clip := player.get_animation(name)
		var missing: Array = []
		for i in clip.get_track_count():
			var path := clip.track_get_path(i)
			var target := player.get_node(player.root_node).get_node_or_null(NodePath(path.get_concatenated_names()))
			if target == null:
				missing.append(str(path))
			elif target is Skeleton3D and path.get_subname_count() == 1 and target.find_bone(path.get_subname(0)) < 0:
				missing.append(str(path))
		inventory.append({"name": name, "duration": clip.length, "tracks": clip.get_track_count(), "missing_targets": missing, "source_bpm": null})
	print("INVENTORY ", JSON.stringify(inventory))
	scene.set_music_analysis({"bpm":120.0,"curve_step":0.26,"curve_times":[0.0,0.26,0.52],"energy":[0.0,0.5,1.0],"sections":[{"start":0.0,"end":5.0,"label":"INTRO"},{"start":5.0,"end":20.0,"label":"PEAK"}]})
	scene.set_visual_controls({"dance_sections":{"INTRO":"dance/DanceHipHop","PEAK":"dance/DanceHouseB"},"composition":"full_body","camera_oscillation":0.0,"camera_fov_reactivity":0.0})
	scene.reset_motion()
	for frame in range(180): scene.advance_offline_frame()
	var before := snapshot(scene)
	scene.reset_motion()
	scene.set_playback_time(6.0)
	var after := snapshot(scene)
	assert(before == after, "Segment warm-up differs from continuous export")
	scene.reset_motion()
	for frame in range(361): scene.sync_playback_time(float(frame) / 60.0)
	assert(snapshot(scene) == after, "60 Hz preview differs from 30 Hz export")
	assert(scene.dancer_animation_name == "dance/DanceHouseB")
	assert(is_equal_approx(player.get_playing_speed(), 1.0))
	scene.set_playback_time(0.26)
	assert(scene._analysis_value("energy", -1.0) > 0.44)
	assert(scene.avatar_mesh.get_blend_shape_value(scene.avatar_shape_indices["Jaw_Open"]) == 0.0)
	var director := load("res://Scripts/music_director.gd").new() as Node
	assert(is_equal_approx(director.CURVE_STEP, 0.26))
	var result: Dictionary = director._analyze_in_thread(ProjectSettings.globalize_path("res://work/click_120.mp3"), ProjectSettings.globalize_path("res://work/review-analysis.raw"))
	assert(result.get("ok", false))
	var data: Dictionary = result.data
	assert(is_equal_approx(data.curve_times[80], 20.8))
	print("TIMING_TESTS_PASS bpm=", data.bpm, " curve_time_80=", data.curve_times[80])
	director.free()
	scene.free()
	quit()

func snapshot(scene: Node3D) -> String:
	var state: Array = [scene.elapsed, scene.dancer_animation_name, scene.dancer_player.current_animation_position, scene.camera.transform, scene.director_transition]
	for skeleton in scene.find_children("*", "Skeleton3D", true, false):
		for bone in skeleton.get_bone_count(): state.append(skeleton.get_bone_pose(bone))
	return str(state)
