extends SceneTree
var controller: Node
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	controller = load("res://Scripts/render_controller.gd").new()
	root.add_child(controller)
	controller.completed.connect(func(path: String): print("EXPORT_PASS ", path); quit())
	controller.failed.connect(func(message: String): push_error(message); quit(1))
	var args := OS.get_cmdline_user_args()
	var options := {"composition":"held_sequence","camera_oscillation":0.0,"camera_fov_reactivity":0.0,"shared_illumination":0.25,"dance_sections":{"INTRO":"dance/DanceHipHop","PEAK":"dance/DanceHouseB"}}
	var analysis := {"bpm":120.0,"sections":[{"start":0.0,"end":5.0,"label":"INTRO"},{"start":5.0,"end":24.0,"label":"PEAK"}]}
	controller.start_job(ProjectSettings.globalize_path("res://work/click_120.mp3"),120.0,"",args[0],"hip_hop",analysis,"balanced","cinematic",true,"720p","compact",4.0,12.0,options)
