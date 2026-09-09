class_name RooftopVisualScene
extends Node3D

const MUSIC_AVATAR_SCENE := preload("res://ThirdParty/ActorCore/MusicAvatar.glb")
const BAND_ENSEMBLE_SCRIPT := preload("res://Scripts/band_ensemble.gd")
const VENUE_LOADER := preload("res://Scripts/venue_loader.gd")
const TRON_STUDIO_PATH := "res://ThirdParty/Venues/TronStudio/scifi_tron_studio_baked.glb"
const INTERIOR_BUILDING_PATH := "res://ThirdParty/Venues/InteriorBuilding/interior_building_scene.glb"
const OLD_CHURCH_PATH := "res://ThirdParty/Venues/OldChurch/old_church.glb"
const LOFT_APARTMENT_PATH := "res://ThirdParty/Venues/LoftApartment/loft_apartment.glb"
const AVATAR_IDLE := "Idle"
const AVATAR_GRACEFUL := "DanceGraceful"
const DANCE_LIBRARY := "dance"

const DANCE_MOTION_SCENES := [
	{"name": "DanceHipHop", "scene": preload("res://ThirdParty/Mixamo/Animations/Hip_Hop_Street_Groove.fbx")},
	{"name": "DanceHouseA", "scene": preload("res://ThirdParty/Mixamo/Animations/House_Dancing_Variation_2.fbx")},
	{"name": "DanceHouseB", "scene": preload("res://ThirdParty/Mixamo/Animations/House_Dancing_Variation_3.fbx")},
	{"name": "DanceJazz", "scene": preload("res://ThirdParty/Mixamo/Animations/Jazz_Around_The_World_Loop.fbx")},
	{"name": "DanceRumba", "scene": preload("res://ThirdParty/Mixamo/Animations/Rumba_Loop.fbx")},
	{"name": "DanceSalsa", "scene": preload("res://ThirdParty/Mixamo/Animations/Salsa_Female.fbx")},
	{"name": "DanceSwing", "scene": preload("res://ThirdParty/Mixamo/Animations/Swing_Charleston.fbx")},
]

const DANCE_SWITCH_SECONDS := 8.0
const DANCE_GENRES := {
	"hip_hop": true,
	"electronic": true,
	"pop": true,
	"latin": true,
}
const GENRE_LABELS := {
	"hip_hop": "HIP-HOP ROOFTOP",
	"electronic": "ELECTRONIC LASER TUNNEL",
	"pop": "POP COLOR STUDIO",
	"latin": "LATIN SUNSET PLAZA",
	"ballad": "BALLAD CANDLELIT THEATRE",
	"jazz": "JAZZ MIDNIGHT CLUB",
	"acoustic": "ACOUSTIC COFFEEHOUSE",
	"classical": "CLASSICAL RECITAL HALL",
	"lofi": "LO-FI MOONLIGHT ROOFTOP",
	"rock": "ROCK INDUSTRIAL STAGE",
}
const GENRE_AVATAR_ANIMATIONS := {
	"hip_hop": AVATAR_GRACEFUL,
	"electronic": AVATAR_GRACEFUL,
	"pop": AVATAR_GRACEFUL,
	"latin": AVATAR_GRACEFUL,
	"rock": AVATAR_GRACEFUL,
	"ballad": AVATAR_IDLE,
	"jazz": AVATAR_IDLE,
	"acoustic": AVATAR_IDLE,
	"classical": AVATAR_IDLE,
	"lofi": AVATAR_IDLE,
}
const GENRE_DANCE_PLAYLISTS := {
	"hip_hop": ["dance/DanceHipHop", "dance/DanceHouseB", AVATAR_GRACEFUL, "dance/DanceHouseA"],
	"electronic": ["dance/DanceHouseA", "dance/DanceHouseB", "dance/DanceHipHop", "dance/DanceJazz"],
	"pop": [AVATAR_GRACEFUL, "dance/DanceHouseA", "dance/DanceSalsa", "dance/DanceSwing"],
	"latin": ["dance/DanceSalsa", "dance/DanceRumba", AVATAR_GRACEFUL, "dance/DanceHouseA"],
	"rock": ["dance/DanceHipHop", "dance/DanceHouseB", AVATAR_GRACEFUL],
	"jazz": ["dance/DanceJazz", "dance/DanceSwing", AVATAR_GRACEFUL],
	"ballad": [AVATAR_IDLE, AVATAR_GRACEFUL],
	"acoustic": [AVATAR_IDLE, AVATAR_GRACEFUL],
	"classical": [AVATAR_IDLE],
	"lofi": [AVATAR_IDLE, AVATAR_GRACEFUL],
}

var camera: Camera3D
var world_environment: WorldEnvironment
var scene_environment: Environment
var sun: DirectionalLight3D
var pulse_light: OmniLight3D
var side_light_left: OmniLight3D
var side_light_right: OmniLight3D
var avatar_key_light: DirectionalLight3D
var genre_root: Node3D
var pulse_rings: Array[MeshInstance3D] = []
var pulse_ring_materials: Array[StandardMaterial3D] = []
var ambient_spinners: Array[Node3D] = []
var animated_keys: Array[MeshInstance3D] = []
var reactive_lights: Array[OmniLight3D] = []
var dancer_root: Node3D
var dancer_player: AnimationPlayer
var band_root: Node3D
var avatar_mesh: MeshInstance3D
var avatar_shape_indices: Dictionary = {}
var avatar_singing_strength := 0.0
var title_label: Label
var bpm := 0.0
var elapsed := 0.0
var camera_motion_enabled := true
var playback_driven := false
var timeline_frame := 0
var idle_clock := 0.0
var simulated_singing := false
var camera_travel := true
var camera_oscillation := 1.0
var camera_fov_reactivity := 1.0
var composition := "journey"
var lighting_reactivity := 1.0
var glow_amount := 1.0
var fog_amount := 1.0
var shared_illumination := 0.0
var shared_sun: DirectionalLight3D
var dance_section_assignments: Dictionary = {}
var clip_timing: Dictionary = {}
var offline_rendering := false
var dancer_animation_name := ""
var current_genre := "hip_hop"
var current_clip_index := -1
var next_dance_switch := 0.0
var scene_is_ready := false
var pulse_energy_base := 2.8
var pulse_energy_boost := 5.0
var music_analysis: Dictionary = {}
var visual_intensity := "balanced"
var camera_style := "cinematic"
var musicians_enabled := true
var base_fog_density := 0.0023
var base_background_energy := 0.72
var director_pulse := 0.18
var director_transition := 0.0
var last_director_section := -1

func _ready() -> void:
	_build_environment()
	_build_lights()
	_build_dancer()
	_build_band()
	_build_camera()
	_build_title_overlay()
	scene_is_ready = true
	_apply_genre_scene()

func _process(delta: float) -> void:
	if not offline_rendering and not playback_driven:
		idle_clock += delta
		sync_playback_time(idle_clock)

func advance_offline_frame() -> void:
	set_playback_time(float(timeline_frame + 1) / 30.0)

func sync_playback_time(value: float) -> void:
	set_playback_time(value)

func set_playback_time(value: float) -> void:
	# One 30 Hz simulation for preview, full export and segment warm-up.
	var target_frame := maxi(int(floor(value * 30.0 + 0.00001)), 0)
	if target_frame < timeline_frame:
		reset_motion()
	while timeline_frame < target_frame:
		timeline_frame += 1
		_advance_visuals(1.0 / 30.0)

func set_visual_controls(options: Dictionary) -> void:
	simulated_singing = bool(options.get("simulated_singing", false))
	camera_travel = bool(options.get("camera_travel", true))
	camera_oscillation = clampf(float(options.get("camera_oscillation", 1.0)), 0.0, 2.0)
	camera_fov_reactivity = clampf(float(options.get("camera_fov_reactivity", 1.0)), 0.0, 2.0)
	composition = String(options.get("composition", "journey"))
	lighting_reactivity = clampf(float(options.get("lighting_reactivity", 1.0)), 0.0, 2.0)
	glow_amount = clampf(float(options.get("glow", 1.0)), 0.0, 2.0)
	fog_amount = clampf(float(options.get("fog", 1.0)), 0.0, 2.0)
	shared_illumination = clampf(float(options.get("shared_illumination", 0.0)), 0.0, 1.0)
	dance_section_assignments = options.get("dance_sections", {}).duplicate(true)
	clip_timing = options.get("clip_timing", {}).duplicate(true)
	# Shared sun is opt-in; neutral face fill remains independently useful.
	if shared_sun == null:
		shared_sun = DirectionalLight3D.new()
		shared_sun.light_cull_mask = 2
		shared_sun.shadow_enabled = true
		add_child(shared_sun)
	shared_sun.rotation = sun.rotation
	shared_sun.light_color = sun.light_color
	shared_sun.light_energy = sun.light_energy * shared_illumination
	avatar_key_light.light_energy = 1.05 * (1.0 - shared_illumination * 0.7)
	if not simulated_singing:
		_reset_avatar_face()

func _advance_visuals(step: float) -> void:
	elapsed = float(timeline_frame) / 30.0
	_update_director_state(step)
	_update_dance_playlist()
	if dancer_player != null:
		dancer_player.advance(step)
	if band_root != null:
		band_root.advance_offline(step)
	for spinner in ambient_spinners:
		if is_instance_valid(spinner):
			spinner.rotate_y(step * 0.72)
	if camera_motion_enabled and camera != null:
		_update_camera_journey()
	_update_pulse()
	_update_scene_evolution()
	_update_avatar_face(step)

func set_bpm(value: float) -> void:
	bpm = maxf(value, 0.0)
	if band_root != null:
		band_root.set_bpm(bpm)

func set_music_analysis(value: Dictionary) -> void:
	music_analysis = value.duplicate(true)
	if not music_analysis.is_empty():
		bpm = float(music_analysis.get("bpm", 0.0))
	if band_root != null:
		band_root.set_bpm(bpm)

func set_visual_intensity(value: String) -> void:
	visual_intensity = value.to_lower()

func set_camera_style(value: String) -> void:
	camera_style = value.to_lower()

func set_musicians_enabled(value: bool) -> void:
	musicians_enabled = value
	if dancer_root != null:
		dancer_root.visible = value
	if band_root != null:
		band_root.visible = value
	if not value:
		_reset_avatar_face()

func set_genre(value: String) -> void:
	var normalized := value.to_lower().strip_edges().replace("-", "_").replace(" ", "_")
	if not GENRE_LABELS.has(normalized):
		normalized = "hip_hop"
	current_genre = normalized
	if scene_is_ready:
		_apply_genre_scene()

func get_genre_label() -> String:
	return String(GENRE_LABELS.get(current_genre, GENRE_LABELS["hip_hop"]))

func set_offline_rendering(value: bool) -> void:
	offline_rendering = value
	if dancer_player != null:
		dancer_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if band_root != null:
		band_root.set_offline_rendering(value)

func set_song_title(value: String) -> void:
	if title_label != null:
		title_label.text = value.strip_edges()
		title_label.visible = not title_label.text.is_empty()

func reset_motion() -> void:
	elapsed = 0.0
	timeline_frame = 0
	idle_clock = 0.0
	current_clip_index = -1
	next_dance_switch = 0.0
	director_transition = 0.0
	last_director_section = -1
	if dancer_player != null:
		dancer_player.stop()
	_update_dance_playlist()
	if dancer_player != null:
		dancer_player.advance(0.0)
	if band_root != null:
		band_root.reset_motion()
	_reset_avatar_face()
	_update_camera_journey()
	_update_pulse()

func _apply_genre_scene() -> void:
	if genre_root != null:
		genre_root.visible = false
		genre_root.queue_free()
	genre_root = Node3D.new()
	genre_root.name = "Genre_%s" % current_genre
	add_child(genre_root)
	pulse_rings.clear()
	pulse_ring_materials.clear()
	ambient_spinners.clear()
	animated_keys.clear()
	reactive_lights.clear()
	if dancer_root != null:
		dancer_root.visible = musicians_enabled
	if band_root != null:
		band_root.visible = musicians_enabled
	_apply_environment_palette()
	_apply_light_palette()
	match current_genre:
		"electronic": _build_electronic_scene(genre_root)
		"pop": _build_pop_scene(genre_root)
		"latin": _build_latin_scene(genre_root)
		"ballad": _build_ballad_scene(genre_root)
		"jazz": _build_jazz_scene(genre_root)
		"acoustic": _build_acoustic_scene(genre_root)
		"classical": _build_classical_scene(genre_root)
		"lofi": _build_lofi_scene(genre_root)
		"rock": _build_rock_scene(genre_root)
		_: _build_hip_hop_scene(genre_root)
	_update_avatar_transform()
	_update_band_transform()
	reset_motion()

func _build_environment() -> void:
	world_environment = WorldEnvironment.new()
	world_environment.name = "GenreEnvironment"
	scene_environment = Environment.new()
	scene_environment.background_mode = Environment.BG_SKY
	scene_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	scene_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	scene_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	scene_environment.tonemap_exposure = 0.82
	scene_environment.glow_enabled = true
	scene_environment.glow_intensity = 0.24
	scene_environment.glow_bloom = 0.04
	scene_environment.fog_enabled = true
	world_environment.environment = scene_environment
	add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.name = "GenreKeyLight"
	sun.rotation_degrees = Vector3(-38.0, -58.0, 0.0)
	sun.shadow_enabled = true
	sun.light_cull_mask = 1
	add_child(sun)

func _apply_environment_palette() -> void:
	var top := Color("#291c57")
	var horizon := Color("#ef7f78")
	var ground := Color("#100f2c")
	var ground_horizon := Color("#d85f79")
	var fog := Color("#c25d75")
	var energy := 0.72
	match current_genre:
		"electronic":
			top = Color("#020510"); horizon = Color("#17145d"); ground = Color("#01030a"); ground_horizon = Color("#100b39"); fog = Color("#26308a"); energy = 0.42
		"pop":
			top = Color("#405eb6"); horizon = Color("#c87eaa"); ground = Color("#403568"); ground_horizon = Color("#aa5c8d"); fog = Color("#bd7fa7"); energy = 0.44
		"latin":
			top = Color("#48223d"); horizon = Color("#ff9a5e"); ground = Color("#411b24"); ground_horizon = Color("#dc6f4b"); fog = Color("#dc7956"); energy = 0.78
		"ballad":
			top = Color("#120b18"); horizon = Color("#402035"); ground = Color("#08060c"); ground_horizon = Color("#2b1622"); fog = Color("#5b2838"); energy = 0.32
		"jazz":
			top = Color("#071018"); horizon = Color("#193548"); ground = Color("#07090b"); ground_horizon = Color("#132936"); fog = Color("#244654"); energy = 0.25
		"acoustic":
			top = Color("#26170f"); horizon = Color("#7a4225"); ground = Color("#120c08"); ground_horizon = Color("#4a2b1c"); fog = Color("#78482c"); energy = 0.48
		"classical":
			top = Color("#151224"); horizon = Color("#4c3b64"); ground = Color("#0a0911"); ground_horizon = Color("#332a43"); fog = Color("#625878"); energy = 0.44
		"lofi":
			top = Color("#071624"); horizon = Color("#17445b"); ground = Color("#050b11"); ground_horizon = Color("#123141"); fog = Color("#24576a"); energy = 0.34
		"rock":
			top = Color("#100507"); horizon = Color("#4f1014"); ground = Color("#070304"); ground_horizon = Color("#320b0e"); fog = Color("#5d181c"); energy = 0.36
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = top
	sky_material.sky_horizon_color = horizon
	sky_material.ground_bottom_color = ground
	sky_material.ground_horizon_color = ground_horizon
	sky_material.sun_angle_max = 24.0
	sky_material.sun_curve = 0.07
	sky.sky_material = sky_material
	scene_environment.sky = sky
	scene_environment.background_energy_multiplier = energy
	base_background_energy = energy
	scene_environment.ambient_light_energy = 0.18 if current_genre == "lofi" else (0.30 if current_genre == "pop" else (0.30 if current_genre == "jazz" else (0.34 if not DANCE_GENRES.has(current_genre) else 0.46)))
	scene_environment.fog_light_color = fog
	scene_environment.fog_light_energy = 0.32
	base_fog_density = 0.0032 if current_genre in ["electronic", "jazz", "lofi", "rock"] else 0.0023
	scene_environment.fog_density = base_fog_density
	scene_environment.adjustment_enabled = current_genre == "lofi"
	scene_environment.adjustment_brightness = 0.74 if current_genre == "lofi" else 1.0
	scene_environment.adjustment_contrast = 1.08 if current_genre == "lofi" else 1.0
	scene_environment.adjustment_saturation = 0.80 if current_genre == "lofi" else 1.0

func _build_lights() -> void:
	pulse_light = OmniLight3D.new()
	pulse_light.name = "BeatPulseLight"
	pulse_light.position = Vector3(0.0, 2.5, 0.4)
	pulse_light.omni_range = 11.5
	pulse_light.shadow_enabled = true
	pulse_light.light_cull_mask = 1
	add_child(pulse_light)
	side_light_left = OmniLight3D.new()
	side_light_left.position = Vector3(-5.5, 3.6, 2.2)
	side_light_left.omni_range = 12.0
	side_light_left.light_cull_mask = 1
	add_child(side_light_left)
	side_light_right = OmniLight3D.new()
	side_light_right.position = Vector3(5.5, 3.6, 2.2)
	side_light_right.omni_range = 12.0
	side_light_right.light_cull_mask = 1
	add_child(side_light_right)
	avatar_key_light = DirectionalLight3D.new()
	avatar_key_light.name = "AvatarNeutralKeyLight"
	avatar_key_light.rotation_degrees = Vector3(-34.0, -24.0, 0.0)
	avatar_key_light.light_color = Color("#fff3e8")
	avatar_key_light.light_energy = 1.05
	avatar_key_light.light_cull_mask = 2
	avatar_key_light.shadow_enabled = false
	add_child(avatar_key_light)

func _apply_light_palette() -> void:
	var pulse_color := Color("#ff4ac8")
	var left_color := Color("#36dfff")
	var right_color := Color("#ad54ff")
	var sun_color := Color("#ffd0a2")
	var sun_energy := 1.4
	pulse_energy_base = 1.15
	pulse_energy_boost = 1.9
	match current_genre:
		"electronic":
			pulse_color = Color("#34f6ff"); left_color = Color("#3568ff"); right_color = Color("#dd35ff"); sun_color = Color("#7898ff"); sun_energy = 0.65; pulse_energy_base = 3.4; pulse_energy_boost = 6.4
		"pop":
			pulse_color = Color("#ff4c9d"); left_color = Color("#52e2ff"); right_color = Color("#ffd64d"); sun_color = Color("#fff2dc"); sun_energy = 0.56; pulse_energy_base = 0.82; pulse_energy_boost = 1.15
		"latin":
			pulse_color = Color("#ff5b32"); left_color = Color("#ffbd4a"); right_color = Color("#e83c6d"); sun_color = Color("#ffd09a"); sun_energy = 1.55; pulse_energy_base = 3.0; pulse_energy_boost = 4.6
		"ballad":
			pulse_color = Color("#ffb06a"); left_color = Color("#ff8b62"); right_color = Color("#cf6b9e"); sun_color = Color("#ffd6a0"); sun_energy = 0.72; pulse_energy_base = 1.15; pulse_energy_boost = 1.3
		"jazz":
			pulse_color = Color("#42bdda"); left_color = Color("#e7a64a"); right_color = Color("#3a9fbd"); sun_color = Color("#f4c875"); sun_energy = 0.58; pulse_energy_base = 1.2; pulse_energy_boost = 1.7
		"acoustic":
			pulse_color = Color("#ffb45c"); left_color = Color("#f18a48"); right_color = Color("#d36b49"); sun_color = Color("#ffd49a"); sun_energy = 0.8; pulse_energy_base = 1.1; pulse_energy_boost = 1.25
		"classical":
			pulse_color = Color("#e8d5a8"); left_color = Color("#ffe2a8"); right_color = Color("#b69bd4"); sun_color = Color("#fff0ce"); sun_energy = 0.82; pulse_energy_base = 0.92; pulse_energy_boost = 0.9
		"lofi":
			pulse_color = Color("#4bb2ca"); left_color = Color("#ff9c65"); right_color = Color("#4e88b8"); sun_color = Color("#8abbd1"); sun_energy = 0.18; pulse_energy_base = 0.55; pulse_energy_boost = 0.62
		"rock":
			pulse_color = Color("#ff2c37"); left_color = Color("#ff342e"); right_color = Color("#ff9a38"); sun_color = Color("#ff765f"); sun_energy = 0.7; pulse_energy_base = 1.65; pulse_energy_boost = 2.7
	pulse_light.light_color = pulse_color
	side_light_left.light_color = left_color
	side_light_right.light_color = right_color
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	if shared_sun != null:
		shared_sun.light_color = sun_color
		shared_sun.light_energy = sun_energy * shared_illumination

func _build_hip_hop_scene(parent: Node3D) -> void:
	_add_box("Rooftop", Vector3(70.0, 0.45, 70.0), Vector3(0.0, -0.42, 0.0), _material(Color("#171727"), 0.82, 0.34), parent)
	var trim := _emissive_material(Color("#391c56"), Color("#8b3eb7"), 1.2)
	_add_box("NorthParapet", Vector3(70.0, 0.8, 0.45), Vector3(0.0, 0.08, -34.6), trim, parent)
	_add_box("SouthParapet", Vector3(70.0, 0.8, 0.45), Vector3(0.0, 0.08, 34.6), trim, parent)
	_add_box("EastParapet", Vector3(0.45, 0.8, 70.0), Vector3(34.6, 0.08, 0.0), trim, parent)
	_add_box("WestParapet", Vector3(0.45, 0.8, 70.0), Vector3(-34.6, 0.08, 0.0), trim, parent)
	_build_round_stage(parent, 3.55, Color("#222236"), Color("#ff48dc"), 0.31)
	_add_halo(parent, 3.35, 5.7, Color("#48e5ff"), 0.85)
	_add_halo(parent, 4.0, 6.15, Color("#ff4ca6"), 0.78)
	_build_skyline(parent)
	_build_stage_monitors(parent, Color("#9f48e8"))

func _build_electronic_scene(parent: Node3D) -> void:
	var venue: Node3D = VENUE_LOADER.add_fitted_glb(parent, TRON_STUDIO_PATH, 31.0, 9.5, -0.38, -10.5, 0.0, ["Cube dec*", "Cube light*", "house_*", "floor_*", "dec_*", "roof_*", "lighting_*"])
	if venue == null:
		_build_electronic_fallback(parent)
		return
	_add_box("TronPerformanceFloor", Vector3(31.0, 0.38, 28.0), Vector3(0.0, -0.35, -3.5), _material(Color("#050816"), 0.42, 0.7), parent)
	_add_box("TronRunway", Vector3(9.6, 0.20, 17.0), Vector3(0.0, -0.10, -3.6), _material(Color("#11162a"), 0.28, 0.82), parent)
	_build_round_stage(parent, 3.9, Color("#0d1328"), Color("#30f2ff"), 0.28)
	_add_halo(parent, 3.6, 5.5, Color("#2df6ff"), 3.0)
	_add_halo(parent, 4.4, 6.1, Color("#dc31ff"), 2.7)
	_add_omni(parent, Vector3(-7.2, 4.8, -7.5), Color("#28dfff"), 1.5, 12.0)
	_add_omni(parent, Vector3(7.2, 4.8, -7.5), Color("#d22eff"), 1.5, 12.0)

func _build_electronic_fallback(parent: Node3D) -> void:
	_add_box("TunnelFloor", Vector3(34.0, 0.38, 62.0), Vector3(0.0, -0.35, -7.0), _material(Color("#050816"), 0.42, 0.7), parent)
	_add_box("LaserRunway", Vector3(8.8, 0.28, 23.0), Vector3(0.0, -0.08, -4.5), _material(Color("#11162a"), 0.28, 0.82), parent)
	_build_round_stage(parent, 3.9, Color("#0d1328"), Color("#30f2ff"), 0.28)
	for z_value in range(-28, 17, 5):
		var color := Color("#2bf3ff") if abs(z_value / 5) % 2 == 0 else Color("#df35ff")
		var beam := _emissive_material(color.darkened(0.55), color, 4.0)
		_add_box("TunnelLeft", Vector3(0.16, 9.0, 0.16), Vector3(-9.5, 4.1, float(z_value)), beam, parent)
		_add_box("TunnelRight", Vector3(0.16, 9.0, 0.16), Vector3(9.5, 4.1, float(z_value)), beam, parent)
		_add_box("TunnelTop", Vector3(19.2, 0.16, 0.16), Vector3(0.0, 8.55, float(z_value)), beam, parent)
	for grid_x in range(-6, 7, 2):
		_add_box("FloorGrid", Vector3(0.035, 0.025, 54.0), Vector3(float(grid_x), -0.13, -7.0), _emissive_material(Color("#123248"), Color("#1acbe8"), 1.1), parent)
	for grid_z in range(-30, 18, 3):
		_add_box("FloorGrid", Vector3(14.0, 0.025, 0.035), Vector3(0.0, -0.12, float(grid_z)), _emissive_material(Color("#321346"), Color("#ba2eff"), 1.0), parent)
	_add_halo(parent, 3.6, 5.5, Color("#2df6ff"), 4.2)
	_add_halo(parent, 4.4, 6.1, Color("#dc31ff"), 4.0)

func _build_pop_scene(parent: Node3D) -> void:
	_add_box("StudioFloor", Vector3(48.0, 0.42, 42.0), Vector3(0.0, -0.4, 0.0), _material(Color("#8e668f"), 0.46, 0.12), parent)
	_add_box("Cyclorama", Vector3(34.0, 17.0, 0.7), Vector3(0.0, 7.4, -18.0), _material(Color("#a9508e"), 0.52, 0.08), parent)
	_build_round_stage(parent, 5.0, Color("#75627f"), Color("#e9489a"), 0.28)
	var colors := [Color("#42def6"), Color("#ff5bac"), Color("#ffcf45"), Color("#8c61ff")]
	for index in range(12):
		var x := -14.3 + float(index % 6) * 5.7
		var y := 2.4 + float(index / 6) * 6.0
		var color: Color = colors[index % colors.size()]
		_add_box("ColorPanel%02d" % index, Vector3(4.25, 4.3, 0.32), Vector3(x, y, -17.55), _emissive_material(color.darkened(0.48), color, 0.46), parent)
	for side in [-1.0, 1.0]:
		for level in range(3):
			var orb := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.7 + float(level) * 0.18
			sphere.height = sphere.radius * 2.0
			var orb_color: Color = colors[(level + (0 if side < 0 else 2)) % colors.size()]
			sphere.material = _emissive_material(orb_color.darkened(0.38), orb_color, 1.05)
			orb.mesh = sphere
			orb.position = Vector3(float(side) * (8.0 + level * 2.2), 1.4 + level * 2.0, -4.0 - level * 2.7)
			parent.add_child(orb)
	_add_halo(parent, 4.8, 6.3, Color("#ffe35d"), 1.15)

func _build_latin_scene(parent: Node3D) -> void:
	_add_box("PlazaFloor", Vector3(52.0, 0.42, 48.0), Vector3(0.0, -0.4, 0.0), _material(Color("#a84e3b"), 0.88, 0.04), parent)
	_add_box("PlazaBackWall", Vector3(40.0, 8.0, 0.7), Vector3(0.0, 3.35, -21.0), _material(Color("#e9a36f"), 0.9, 0.02), parent)
	_add_box("PlazaLeftWall", Vector3(0.7, 7.0, 23.0), Vector3(-19.7, 2.9, -9.5), _material(Color("#d47a58"), 0.92, 0.02), parent)
	_add_box("PlazaRightWall", Vector3(0.7, 7.0, 23.0), Vector3(19.7, 2.9, -9.5), _material(Color("#d47a58"), 0.92, 0.02), parent)
	_build_round_stage(parent, 4.8, Color("#9d3e35"), Color("#ff7438"), 0.29)
	for column_x in [-15.5, -10.3, 10.3, 15.5]:
		_add_box("CourtyardColumn", Vector3(0.85, 7.4, 0.85), Vector3(float(column_x), 3.35, -17.8), _material(Color("#f2c08e"), 0.86, 0.01), parent)
	for row in range(3):
		var z_value := -4.0 - float(row) * 5.0
		_add_box("StringCable", Vector3(28.0, 0.035, 0.035), Vector3(0.0, 6.3 - row * 0.25, z_value), _material(Color("#2a1720"), 0.85, 0.0), parent)
		for bulb_index in range(11):
			var bulb := MeshInstance3D.new()
			var bulb_mesh := SphereMesh.new()
			bulb_mesh.radius = 0.105
			bulb_mesh.height = 0.21
			bulb_mesh.material = _emissive_material(Color("#ffc56b"), Color("#ffb44a"), 4.2)
			bulb.mesh = bulb_mesh
			bulb.position = Vector3(-13.5 + bulb_index * 2.7, 6.2 - row * 0.25, z_value)
			parent.add_child(bulb)
	_add_halo(parent, 4.55, 6.8, Color("#ffb23e"), 2.6)

func _build_ballad_scene(parent: Node3D) -> void:
	_add_box("TheatreFloor", Vector3(42.0, 0.42, 34.0), Vector3(0.0, -0.4, -2.0), _material(Color("#1b1018"), 0.68, 0.1), parent)
	_add_box("TheatreBackWall", Vector3(30.0, 13.0, 0.6), Vector3(0.0, 5.7, -14.5), _material(Color("#3a1729"), 0.92, 0.02), parent)
	_add_box("BalladStage", Vector3(17.0, 0.5, 9.0), Vector3(0.0, -0.05, -2.5), _material(Color("#3a2026"), 0.62, 0.16), parent)
	var curtain_material := _material(Color("#6d1832"), 0.93, 0.02)
	for side in [-1.0, 1.0]:
		for fold in range(5):
			var x := float(side) * (10.1 + float(fold) * 0.72)
			_add_box("VelvetCurtain", Vector3(0.66, 11.8, 0.7), Vector3(x, 5.4, -13.85), curtain_material, parent)
	_add_box("ProsceniumTop", Vector3(25.0, 1.0, 1.0), Vector3(0.0, 11.4, -13.6), _material(Color("#7a4b28"), 0.52, 0.38), parent)
	if not musicians_enabled:
		_build_grand_piano(parent, Vector3(-2.1, 0.2, -3.4), -14.0, Color("#170f14"), 1.0)
		_build_piano_bench(parent, Vector3(-2.4, 0.0, -1.15), -14.0, Color("#4a202b"))
	for candle_index in range(12):
		var candle_x := -7.5 + float(candle_index % 6) * 3.0
		var candle_z := -6.6 if candle_index < 6 else 1.2
		_build_candle(parent, Vector3(candle_x, 0.25, candle_z))
	for side in [-1.0, 1.0]:
		_add_box("StageWing", Vector3(3.2, 10.8, 7.5), Vector3(float(side) * 10.8, 4.95, -9.9), _material(Color("#251018"), 0.88, 0.04), parent)
		_add_omni(parent, Vector3(float(side) * 5.2, 5.8, 0.8), Color("#ffad76") if side < 0.0 else Color("#cf6f9b"), 1.2, 13.0)
	_add_halo(parent, 6.8, 7.8, Color("#ffac74"), 1.05)
	_add_omni(parent, Vector3(-1.0, 6.0, 1.5), Color("#ffbd83"), 1.65, 15.0)

func _build_jazz_scene(parent: Node3D) -> void:
	# A compact, camera-ready club replaces the oversized empty room.  The
	# performers now occupy the visual centre and the set supplies depth without
	# putting large tables or lamps between the camera and the band.
	_add_box("ClubFloor", Vector3(30.0, 0.42, 27.0), Vector3(0.0, -0.4, -4.0), _material(Color("#111519"), 0.63, 0.22), parent)
	_add_box("BrickBackWall", Vector3(42.0, 11.0, 0.7), Vector3(0.0, 4.8, -15.0), _material(Color("#241d20"), 0.88, 0.04), parent)
	var side_wall_material := _material(Color("#151a20"), 0.86, 0.05)
	_add_box("ClubLeftWall", Vector3(0.7, 11.0, 25.0), Vector3(-15.0, 4.8, -3.0), side_wall_material, parent)
	_add_box("ClubRightWall", Vector3(0.7, 11.0, 25.0), Vector3(15.0, 4.8, -3.0), side_wall_material, parent)
	var brick_dark := _material(Color("#4a2926"), 0.93, 0.01)
	var brick_warm := _material(Color("#65362d"), 0.90, 0.01)
	for row in range(8):
		for column in range(16):
			var offset := 0.82 if row % 2 == 1 else 0.0
			var brick_color: Material = brick_warm if (row + column) % 5 == 0 else brick_dark
			_add_box("Brick", Vector3(1.48, 0.64, 0.045), Vector3(-11.8 + column * 1.58 + offset, 0.72 + row * 0.78, -14.62), brick_color, parent)
	_add_box("JazzStage", Vector3(16.5, 0.5, 8.0), Vector3(0.0, -0.03, -6.1), _material(Color("#38261d"), 0.52, 0.20), parent)
	_add_box("StageRug", Vector3(12.8, 0.04, 6.35), Vector3(0.0, 0.24, -5.8), _material(Color("#52272b"), 0.84, 0.03), parent)
	# Framing columns, brass trim and shallow acoustic panels break up the old
	# flat wall while remaining behind the performers.
	var column_material := _material(Color("#17181c"), 0.42, 0.55)
	var brass := _material(Color("#9d7135"), 0.30, 0.72)
	for side in [-1.0, 1.0]:
		var side_x := float(side) * 9.7
		_add_box("ClubColumn", Vector3(0.72, 9.0, 0.78), Vector3(side_x, 4.15, -14.35), column_material, parent)
		_add_box("ClubColumnTrim", Vector3(0.12, 8.2, 0.10), Vector3(side_x - float(side) * 0.43, 4.15, -13.88), brass, parent)
		_build_wall_sconce(parent, Vector3(float(side) * 7.8, 5.65, -14.20))
	for panel_x in [-5.6, -2.8, 2.8, 5.6]:
		_add_box("AcousticPanel", Vector3(2.05, 3.7, 0.16), Vector3(float(panel_x), 3.15, -14.12), _material(Color("#34252b"), 0.86, 0.02), parent)
		_add_box("PanelInset", Vector3(1.55, 3.15, 0.08), Vector3(float(panel_x), 3.15, -13.99), _material(Color("#171c21"), 0.78, 0.10), parent)
	_add_box("Proscenium", Vector3(20.2, 0.45, 0.55), Vector3(0.0, 8.55, -14.25), brass, parent)
	if not musicians_enabled:
		_build_grand_piano(parent, Vector3(-5.5, 0.15, -8.2), 18.0, Color("#101519"), 0.86)
		_build_drum_kit(parent, Vector3(4.8, 0.25, -9.1), Color("#1e5663"), 0.72)
		_build_guitar(parent, Vector3(0.5, 0.35, -7.8), -8.0, Color("#8f4f25"), 1.25)
	_add_omni(parent, Vector3(-4.8, 4.8, -4.2), Color("#e4a15b"), 1.05, 10.5)
	_add_omni(parent, Vector3(4.8, 4.6, -5.2), Color("#4e93aa"), 0.78, 10.0)
	_add_omni(parent, Vector3(0.0, 5.8, -9.5), Color("#ffd09a"), 0.82, 11.5)

func _build_acoustic_scene(parent: Node3D) -> void:
	_add_box("CoffeehouseFloor", Vector3(38.0, 0.42, 34.0), Vector3(0.0, -0.4, -2.0), _material(Color("#3b2518"), 0.9, 0.03), parent)
	_add_box("TimberWall", Vector3(31.0, 12.0, 0.65), Vector3(0.0, 5.2, -15.5), _material(Color("#5a321d"), 0.94, 0.01), parent)
	for plank in range(13):
		_add_box("WallPlank", Vector3(0.08, 10.5, 0.05), Vector3(-14.4 + plank * 2.4, 5.2, -15.14), _material(Color("#2f1c13"), 1.0, 0.0), parent)
	_add_box("WoodStage", Vector3(16.0, 0.5, 9.0), Vector3(0.0, -0.05, -5.0), _material(Color("#704226"), 0.82, 0.02), parent)
	_add_box("WovenRug", Vector3(9.5, 0.035, 6.0), Vector3(0.0, 0.23, -4.2), _material(Color("#873d30"), 0.98, 0.0), parent)
	if not musicians_enabled:
		_build_stool(parent, Vector3(-1.4, 0.23, -4.3), Color("#53331e"))
		_build_guitar(parent, Vector3(1.25, 0.38, -3.65), 12.0, Color("#b86c31"), 1.05)
	_build_string_lights(parent, 12.5, 6.7, -13.9, Color("#ffc976"))
	for side in [-1.0, 1.0]:
		_build_cafe_table(parent, Vector3(float(side) * 8.0, -0.1, 2.0), Color("#4b3021"))
	_add_omni(parent, Vector3(0.0, 5.5, -2.0), Color("#ffc27b"), 2.0, 16.0)

func _build_classical_scene(parent: Node3D) -> void:
	_add_box("RecitalFloor", Vector3(46.0, 0.42, 42.0), Vector3(0.0, -0.4, -4.0), _material(Color("#4a3429"), 0.58, 0.25), parent)
	_add_box("RecitalBackWall", Vector3(36.0, 15.0, 0.7), Vector3(0.0, 6.6, -18.5), _material(Color("#d2c5ad"), 0.88, 0.02), parent)
	_add_box("RecitalStage", Vector3(25.0, 0.58, 12.0), Vector3(0.0, 0.0, -7.5), _material(Color("#6b4b37"), 0.66, 0.16), parent)
	for x in [-15.2, -10.6, 10.6, 15.2]:
		_add_cylinder("MarbleColumn", 0.72, 0.82, 11.5, Vector3(float(x), 5.25, -17.7), _material(Color("#e2dac8"), 0.7, 0.06), parent)
		_add_box("ColumnCapital", Vector3(2.0, 0.42, 1.5), Vector3(float(x), 11.05, -17.7), _material(Color("#c6b58f"), 0.62, 0.14), parent)
	if not musicians_enabled:
		_build_grand_piano(parent, Vector3(-0.8, 0.28, -8.1), -12.0, Color("#0d0d12"), 1.08)
		_build_piano_bench(parent, Vector3(0.4, 0.08, -4.95), -12.0, Color("#1d1820"))
	for side in [-1.0, 1.0]:
		_build_wall_sconce(parent, Vector3(float(side) * 8.2, 6.2, -18.05))
	_build_chandelier(parent, Vector3(0.0, 9.7, -1.0))
	_add_halo(parent, 7.8, 10.4, Color("#f5dc9b"), 0.72)
	_add_omni(parent, Vector3(0.0, 7.0, -4.0), Color("#ffe1ab"), 1.7, 18.0)

func _build_lofi_scene(parent: Node3D) -> void:
	var venue := VENUE_LOADER.add_authored_glb(parent, LOFT_APARTMENT_PATH, 1.6, Vector3(1.04, 0.13, -0.44))
	if venue == null:
		_build_lofi_fallback(parent)
		return
	_add_omni(parent, Vector3(-4.2, 4.8, -2.8), Color("#ffad78"), 0.9, 10.0)
	_add_omni(parent, Vector3(5.5, 5.4, -4.5), Color("#65aeca"), 0.72, 11.0)

func _build_lofi_fallback(parent: Node3D) -> void:
	_add_box("MoonlightRooftop", Vector3(64.0, 0.45, 58.0), Vector3(0.0, -0.42, -2.0), _material(Color("#111a24"), 0.92, 0.12), parent)
	_build_round_stage(parent, 5.6, Color("#202c38"), Color("#55a6b7"), 0.31)
	_build_skyline(parent)
	_build_stage_monitors(parent, Color("#6da7b4"))
	_add_omni(parent, Vector3(-6.5, 4.6, -2.0), Color("#ffad78"), 1.35, 11.0)
	_add_omni(parent, Vector3(6.5, 4.8, -2.5), Color("#65aeca"), 1.1, 12.0)

func _build_rock_scene(parent: Node3D) -> void:
	_add_box("ArenaFloor", Vector3(48.0, 0.42, 42.0), Vector3(0.0, -0.4, -4.0), _material(Color("#111114"), 0.62, 0.48), parent)
	_add_box("RockStage", Vector3(28.0, 0.7, 15.0), Vector3(0.0, 0.02, -7.0), _material(Color("#24242a"), 0.54, 0.55), parent)
	_add_box("StageBack", Vector3(36.0, 12.0, 0.75), Vector3(0.0, 5.1, -19.5), _material(Color("#160d10"), 0.78, 0.24), parent)
	for x in [-13.5, 13.5]:
		_add_box("TrussTower", Vector3(0.38, 11.5, 0.38), Vector3(float(x), 5.3, -11.0), _material(Color("#38383e"), 0.35, 0.8), parent)
	_add_box("TrussTop", Vector3(27.4, 0.38, 0.38), Vector3(0.0, 10.85, -11.0), _material(Color("#38383e"), 0.35, 0.8), parent)
	if not musicians_enabled:
		_build_drum_kit(parent, Vector3(0.0, 0.45, -10.5), Color("#8e1821"), 1.15)
		_build_guitar(parent, Vector3(-4.9, 0.55, -5.5), -14.0, Color("#b51e28"), 1.1)
		_build_guitar(parent, Vector3(4.9, 0.55, -5.5), 14.0, Color("#20262d"), 1.1)
	for side in [-1.0, 1.0]:
		for stack in range(2):
			_build_amplifier(parent, Vector3(float(side) * (8.0 + stack * 2.5), 0.4, -8.0), Color("#19191c"))
	for light_index in range(7):
		var light_color := Color("#ff3038") if light_index % 2 == 0 else Color("#ff9638")
		_add_omni(parent, Vector3(-10.5 + light_index * 3.5, 8.8, -10.6), light_color, 2.4, 10.0)
	_add_halo(parent, 7.3, 8.7, Color("#ff2535"), 3.6)

func _build_grand_piano(parent: Node3D, position_value: Vector3, rotation_y: float, color_value: Color, scale_value: float) -> void:
	var piano := Node3D.new()
	piano.name = "GrandPiano"
	piano.position = position_value
	piano.rotation_degrees.y = rotation_y
	piano.scale = Vector3.ONE * scale_value
	parent.add_child(piano)
	var body_material := _material(color_value, 0.2, 0.62)
	_add_box("PianoBody", Vector3(3.65, 0.58, 2.65), Vector3(0.0, 1.72, -0.35), body_material, piano)
	var lid := _add_box("PianoLid", Vector3(3.8, 0.12, 2.78), Vector3(0.0, 2.26, -0.42), body_material, piano)
	lid.rotation_degrees.x = -7.5
	_add_box("KeyboardBed", Vector3(3.55, 0.34, 0.85), Vector3(0.0, 1.57, 1.28), body_material, piano)
	var white_key_count := 52
	var white_key_width := 0.059
	var keyboard_start := -0.5 * float(white_key_count - 1) * white_key_width
	for key_index in range(white_key_count):
		var piano_key := _add_box("PianoWhiteKey", Vector3(0.053, 0.025, 0.44), Vector3(keyboard_start + key_index * white_key_width, 1.755, 1.48), _material(Color("#f5efe5"), 0.42, 0.02), piano)
		piano_key.set_meta("base_y", piano_key.position.y)
		piano_key.set_meta("key_index", animated_keys.size())
		animated_keys.append(piano_key)
	for gap_index in range(white_key_count - 1):
		if gap_index % 7 in [0, 1, 3, 4, 5]:
			var black_key := _add_box("PianoBlackKey", Vector3(0.034, 0.045, 0.27), Vector3(keyboard_start + (float(gap_index) + 0.5) * white_key_width, 1.785, 1.38), _material(Color("#17151a"), 0.3, 0.08), piano)
			black_key.set_meta("base_y", black_key.position.y)
			black_key.set_meta("key_index", animated_keys.size())
			animated_keys.append(black_key)
	for leg_position in [Vector3(-1.35, 0.78, -0.9), Vector3(1.35, 0.78, -0.9), Vector3(-1.35, 0.78, 1.0), Vector3(1.35, 0.78, 1.0)]:
		_add_cylinder("PianoLeg", 0.12, 0.16, 1.55, leg_position, body_material, piano)

func _build_piano_bench(parent: Node3D, position_value: Vector3, rotation_y: float, color_value: Color) -> void:
	var bench := Node3D.new()
	bench.position = position_value
	bench.rotation_degrees.y = rotation_y
	parent.add_child(bench)
	_add_box("BenchSeat", Vector3(2.0, 0.3, 0.78), Vector3(0.0, 1.05, 0.0), _material(color_value, 0.74, 0.08), bench)
	for x in [-0.75, 0.75]:
		_add_box("BenchLeg", Vector3(0.18, 1.0, 0.18), Vector3(float(x), 0.5, 0.0), _material(Color("#171419"), 0.38, 0.52), bench)

func _build_microphone(parent: Node3D, position_value: Vector3, accent: Color) -> void:
	_add_cylinder("MicStand", 0.055, 0.07, 3.25, position_value + Vector3(0.0, 1.62, 0.0), _material(Color("#26262b"), 0.28, 0.8), parent)
	_add_cylinder("MicBase", 0.52, 0.62, 0.12, position_value + Vector3(0.0, 0.06, 0.0), _material(Color("#1b1b20"), 0.4, 0.72), parent)
	_add_sphere("Microphone", 0.19, position_value + Vector3(0.0, 3.26, 0.0), Vector3(0.8, 1.35, 0.8), _emissive_material(accent.darkened(0.6), accent, 0.65), parent)

func _build_guitar(parent: Node3D, position_value: Vector3, rotation_y: float, color_value: Color, scale_value: float, include_stand := true, horizontal := false) -> Node3D:
	var guitar := Node3D.new()
	guitar.name = "DisplayGuitar"
	guitar.position = position_value
	guitar.rotation_degrees = Vector3(-8.0, rotation_y, -67.0 if horizontal else -9.0)
	guitar.scale = Vector3.ONE * scale_value
	parent.add_child(guitar)
	var wood := _material(color_value, 0.48, 0.08)
	var soundboard := _material(color_value.lightened(0.18), 0.52, 0.05)
	_add_sphere("GuitarLowerBody", 0.78, Vector3(0.0, 1.0, 0.0), Vector3(0.82, 1.1, 0.34), wood, guitar)
	_add_sphere("GuitarUpperBody", 0.58, Vector3(0.0, 1.9, 0.0), Vector3(0.78, 1.0, 0.32), wood, guitar)
	_add_sphere("GuitarTopLower", 0.74, Vector3(0.0, 1.0, 0.70), Vector3(0.82, 1.08, 0.035), soundboard, guitar)
	_add_sphere("GuitarTopUpper", 0.54, Vector3(0.0, 1.88, 0.70), Vector3(0.77, 0.98, 0.035), soundboard, guitar)
	_add_sphere("SoundHole", 0.19, Vector3(0.0, 1.50, 0.76), Vector3(1.0, 1.0, 0.16), _material(Color("#17100d"), 0.9, 0.0), guitar)
	_add_box("GuitarBridge", Vector3(0.48, 0.10, 0.05), Vector3(0.0, 0.74, 0.76), _material(Color("#4a281a"), 0.48, 0.08), guitar)
	_add_box("GuitarNeck", Vector3(0.24, 2.55, 0.15), Vector3(0.0, 3.25, 0.0), _material(Color("#55301e"), 0.58, 0.06), guitar)
	_add_box("GuitarHead", Vector3(0.48, 0.58, 0.2), Vector3(0.0, 4.72, 0.0), wood, guitar)
	if include_stand:
		_add_box("GuitarStand", Vector3(1.25, 0.08, 0.75), Vector3(0.0, 0.04, -0.08), _material(Color("#1b1d20"), 0.42, 0.7), guitar)
	return guitar

func _build_violin_prop(parent: Node3D, position_value: Vector3, rotation_y: float, scale_value := 1.0) -> Dictionary:
	var violin := Node3D.new()
	violin.name = "PerformanceViolin"
	violin.position = position_value
	violin.rotation_degrees = Vector3(4.0, rotation_y, 72.0)
	violin.scale = Vector3.ONE * scale_value
	parent.add_child(violin)
	var wood := _material(Color("#9b4b24"), 0.38, 0.18)
	_add_sphere("ViolinBody", 0.38, Vector3(0.0, 0.0, 0.0), Vector3(0.68, 1.15, 0.24), wood, violin)
	_add_sphere("ViolinUpper", 0.28, Vector3(0.0, 0.54, 0.0), Vector3(0.7, 1.0, 0.22), wood, violin)
	_add_box("ViolinNeck", Vector3(0.12, 1.25, 0.1), Vector3(0.0, 1.3, 0.0), _material(Color("#4f2719"), 0.5, 0.12), violin)
	_add_box("Fingerboard", Vector3(0.10, 1.15, 0.055), Vector3(0.0, 0.98, 0.14), _material(Color("#211713"), 0.34, 0.12), violin)
	var bow := Node3D.new()
	bow.name = "PerformanceBow"
	bow.position = position_value + Vector3(-0.5, -0.15, 0.1)
	parent.add_child(bow)
	_add_box("BowStick", Vector3(0.045, 1.35, 0.045), Vector3(0.0, 0.5, 0.0), _material(Color("#5b2d1d"), 0.38, 0.2), bow)
	_add_box("BowHair", Vector3(0.016, 1.30, 0.018), Vector3(0.038, 0.5, 0.0), _material(Color("#eee2c8"), 0.5, 0.04), bow)
	_add_box("BowFrog", Vector3(0.12, 0.22, 0.10), Vector3(0.018, -0.17, 0.0), _material(Color("#201815"), 0.3, 0.12), bow)
	return {"violin": violin, "bow": bow}

func _build_drum_kit(parent: Node3D, position_value: Vector3, shell_color: Color, scale_value: float) -> void:
	var kit := Node3D.new()
	kit.name = "DrumKit"
	kit.position = position_value
	kit.scale = Vector3.ONE * scale_value
	parent.add_child(kit)
	var shell := _material(shell_color, 0.32, 0.62)
	var skin := _material(Color("#ddd5c5"), 0.72, 0.08)
	_add_cylinder("KickDrum", 1.05, 1.05, 1.55, Vector3(0.0, 1.08, 0.0), shell, kit, Vector3(90.0, 0.0, 0.0))
	_add_cylinder("KickSkin", 0.98, 0.98, 0.07, Vector3(0.0, 1.08, 0.82), skin, kit, Vector3(90.0, 0.0, 0.0))
	_add_cylinder("KickBadge", 0.13, 0.13, 0.08, Vector3(0.0, 1.08, 0.87), shell, kit, Vector3(90.0, 0.0, 0.0))
	for drum_data in [[Vector3(-1.2, 1.2, 0.25), 0.62], [Vector3(1.2, 1.2, 0.25), 0.62], [Vector3(0.0, 2.35, -0.2), 0.52]]:
		_add_cylinder("Drum", float(drum_data[1]), float(drum_data[1]), 0.72, drum_data[0], shell, kit)
	for cymbal_position in [Vector3(-1.8, 2.8, -0.15), Vector3(1.8, 3.05, -0.1)]:
		_add_cylinder("CymbalStand", 0.035, 0.05, 2.4, Vector3(cymbal_position.x, 1.2, cymbal_position.z), _material(Color("#393a40"), 0.25, 0.86), kit)
		_add_cylinder("Cymbal", 0.82, 0.88, 0.055, cymbal_position, _material(Color("#bf8d35"), 0.24, 0.82), kit)

func _build_candle(parent: Node3D, position_value: Vector3) -> void:
	_add_cylinder("Candle", 0.07, 0.08, 0.48, position_value + Vector3(0.0, 0.24, 0.0), _material(Color("#e7d8bd"), 0.9, 0.0), parent)
	_add_sphere("CandleFlame", 0.09, position_value + Vector3(0.0, 0.56, 0.0), Vector3(0.6, 1.3, 0.6), _emissive_material(Color("#ffc05a"), Color("#ff8b38"), 3.2), parent)

func _build_cafe_table(parent: Node3D, position_value: Vector3, color_value: Color) -> void:
	_add_cylinder("CafeTableTop", 1.45, 1.45, 0.18, position_value + Vector3(0.0, 1.48, 0.0), _material(color_value, 0.66, 0.24), parent)
	_add_cylinder("CafeTableStem", 0.11, 0.16, 1.45, position_value + Vector3(0.0, 0.74, 0.0), _material(Color("#202126"), 0.38, 0.68), parent)
	_add_cylinder("CafeTableBase", 0.58, 0.72, 0.12, position_value + Vector3(0.0, 0.06, 0.0), _material(Color("#202126"), 0.38, 0.68), parent)

func _build_table_lamp(parent: Node3D, position_value: Vector3, light_color: Color) -> void:
	_add_cylinder("LampStem", 0.045, 0.07, 0.75, position_value, _material(Color("#272329"), 0.32, 0.72), parent)
	_add_cylinder("LampShade", 0.42, 0.68, 0.72, position_value + Vector3(0.0, 0.65, 0.0), _emissive_material(light_color.darkened(0.55), light_color, 1.55), parent)

func _add_neon_wordmark(parent: Node3D, position_value: Vector3, color_value: Color) -> void:
	var neon := _emissive_material(color_value.darkened(0.62), color_value, 1.45)
	_add_box("NeonStem", Vector3(0.22, 3.4, 0.18), position_value + Vector3(-2.0, 0.0, 0.0), neon, parent)
	_add_box("NeonTop", Vector3(2.2, 0.22, 0.18), position_value + Vector3(-1.0, 1.55, 0.0), neon, parent)
	_add_box("NeonMiddle", Vector3(1.75, 0.22, 0.18), position_value + Vector3(-1.15, 0.15, 0.0), neon, parent)
	_add_box("NeonCurve", Vector3(0.22, 3.4, 0.18), position_value + Vector3(0.2, 0.0, 0.0), neon, parent)
	_add_box("NeonBar", Vector3(2.4, 0.22, 0.18), position_value + Vector3(1.35, 1.55, 0.0), neon, parent)
	_add_box("NeonBar", Vector3(2.4, 0.22, 0.18), position_value + Vector3(1.35, -1.55, 0.0), neon, parent)

func _build_stool(parent: Node3D, position_value: Vector3, color_value: Color) -> void:
	_add_cylinder("StoolSeat", 0.7, 0.7, 0.26, position_value + Vector3(0.0, 1.45, 0.0), _material(color_value, 0.78, 0.06), parent)
	for angle in [0.0, 120.0, 240.0]:
		var radians := deg_to_rad(angle)
		_add_cylinder("StoolLeg", 0.07, 0.1, 1.4, position_value + Vector3(cos(radians) * 0.42, 0.7, sin(radians) * 0.42), _material(Color("#2b2019"), 0.5, 0.42), parent)

func _build_string_lights(parent: Node3D, half_width: float, height: float, z_value: float, color_value: Color) -> void:
	_add_box("StringCable", Vector3(half_width * 2.0, 0.035, 0.035), Vector3(0.0, height, z_value), _material(Color("#201813"), 0.8, 0.05), parent)
	for bulb_index in range(12):
		var x := -half_width + (half_width * 2.0) * float(bulb_index) / 11.0
		_add_sphere("StringBulb", 0.1, Vector3(x, height - 0.12, z_value), Vector3.ONE, _emissive_material(color_value, color_value, 3.0), parent)

func _build_wall_sconce(parent: Node3D, position_value: Vector3) -> void:
	_add_box("SconceBack", Vector3(0.75, 1.25, 0.22), position_value, _material(Color("#9b793d"), 0.38, 0.64), parent)
	_add_sphere("SconceGlow", 0.25, position_value + Vector3(0.0, 0.12, 0.35), Vector3(0.8, 1.45, 0.8), _emissive_material(Color("#ffd98f"), Color("#ffd074"), 2.5), parent)

func _build_chandelier(parent: Node3D, position_value: Vector3) -> void:
	_add_cylinder("ChandelierDrop", 0.06, 0.06, 2.0, position_value + Vector3(0.0, 0.9, 0.0), _material(Color("#9c793c"), 0.28, 0.78), parent)
	var ring := _add_torus("ChandelierRing", 1.65, 1.82, position_value, _material(Color("#a98645"), 0.28, 0.8), parent)
	ambient_spinners.append(ring)
	for index in range(10):
		var angle := TAU * float(index) / 10.0
		_add_sphere("ChandelierLight", 0.15, position_value + Vector3(cos(angle) * 1.72, -0.1, sin(angle) * 1.72), Vector3(0.75, 1.4, 0.75), _emissive_material(Color("#ffe1a0"), Color("#ffd47d"), 2.4), parent)

func _build_rain(parent: Node3D, position_value: Vector3) -> void:
	var rain := GPUParticles3D.new()
	rain.name = "WindowRain"
	rain.amount = 420
	rain.lifetime = 2.8
	rain.preprocess = 2.8
	rain.position = position_value
	rain.visibility_aabb = AABB(Vector3(-7.0, -8.0, -2.0), Vector3(14.0, 16.0, 4.0))
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(4.8, 0.2, 0.2)
	process_material.direction = Vector3.DOWN
	process_material.spread = 4.0
	process_material.initial_velocity_min = 4.8
	process_material.initial_velocity_max = 7.2
	process_material.gravity = Vector3(0.0, -2.0, 0.0)
	process_material.color = Color(0.45, 0.82, 1.0, 0.58)
	rain.process_material = process_material
	var drop := BoxMesh.new()
	drop.size = Vector3(0.018, 0.42, 0.018)
	drop.material = _emissive_material(Color("#60a7c1"), Color("#4f94b2"), 0.7)
	rain.draw_pass_1 = drop
	parent.add_child(rain)

func _build_desk(parent: Node3D, position_value: Vector3) -> void:
	_add_box("DeskTop", Vector3(6.5, 0.32, 2.6), position_value + Vector3(0.0, 2.0, 0.0), _material(Color("#5a3b2c"), 0.82, 0.05), parent)
	for x in [-2.7, 2.7]:
		_add_box("DeskLeg", Vector3(0.3, 2.0, 2.2), position_value + Vector3(float(x), 1.0, 0.0), _material(Color("#302826"), 0.6, 0.34), parent)

func _build_turntable(parent: Node3D, position_value: Vector3) -> void:
	_add_box("TurntableBase", Vector3(2.7, 0.3, 2.1), position_value, _material(Color("#24252a"), 0.42, 0.54), parent)
	var record := _add_cylinder("VinylRecord", 0.82, 0.82, 0.05, position_value + Vector3(-0.35, 0.18, 0.0), _material(Color("#101014"), 0.24, 0.5), parent)
	ambient_spinners.append(record)
	_add_cylinder("RecordLabel", 0.18, 0.18, 0.06, position_value + Vector3(-0.35, 0.22, 0.0), _emissive_material(Color("#d05565"), Color("#e05d6d"), 0.45), parent)
	var arm := _add_box("ToneArm", Vector3(0.09, 0.09, 1.25), position_value + Vector3(0.75, 0.31, 0.0), _material(Color("#beb9ad"), 0.28, 0.68), parent)
	arm.rotation_degrees.y = 28.0

func _build_sofa(parent: Node3D, position_value: Vector3, color_value: Color) -> void:
	var fabric := _material(color_value, 0.96, 0.0)
	_add_box("SofaSeat", Vector3(6.4, 0.8, 2.5), position_value + Vector3(0.0, 1.0, 0.0), fabric, parent)
	_add_box("SofaBack", Vector3(6.4, 2.5, 0.75), position_value + Vector3(0.0, 2.3, -0.9), fabric, parent)
	for side in [-1.0, 1.0]:
		_add_box("SofaArm", Vector3(0.72, 1.55, 2.55), position_value + Vector3(float(side) * 3.0, 1.35, 0.0), fabric, parent)

func _build_amplifier(parent: Node3D, position_value: Vector3, color_value: Color) -> void:
	_add_box("Amplifier", Vector3(2.1, 2.7, 1.25), position_value + Vector3(0.0, 1.35, 0.0), _material(color_value, 0.72, 0.32), parent)
	for speaker_y in [0.85, 1.85]:
		_add_cylinder("AmpSpeaker", 0.58, 0.68, 0.06, position_value + Vector3(0.0, speaker_y, 0.66), _material(Color("#303037"), 0.56, 0.18), parent, Vector3(90.0, 0.0, 0.0))

func _add_omni(parent: Node3D, position_value: Vector3, color_value: Color, energy: float, range_value: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = position_value
	light.light_color = color_value
	light.light_energy = energy
	light.omni_range = range_value
	light.set_meta("base_energy", energy)
	parent.add_child(light)
	reactive_lights.append(light)
	return light

func _build_round_stage(parent: Node3D, radius: float, stage_color: Color, ring_color: Color, stage_y: float) -> void:
	var stage := MeshInstance3D.new()
	var stage_mesh := CylinderMesh.new()
	stage_mesh.top_radius = radius
	stage_mesh.bottom_radius = radius + 0.18
	stage_mesh.height = 0.5
	stage_mesh.radial_segments = 64
	stage_mesh.material = _material(stage_color, 0.64, 0.3)
	stage.mesh = stage_mesh
	stage.position.y = stage_y - 0.25
	parent.add_child(stage)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = radius - 0.12
	ring_mesh.outer_radius = radius + 0.18
	ring_mesh.rings = 64
	ring_mesh.ring_segments = 16
	var ring_material := _emissive_material(ring_color.darkened(0.42), ring_color, 0.72)
	ring_mesh.material = ring_material
	ring.mesh = ring_mesh
	ring.position.y = stage_y
	parent.add_child(ring)
	pulse_rings.append(ring)
	pulse_ring_materials.append(ring_material)

func _add_halo(parent: Node3D, radius: float, y_value: float, color: Color, energy: float) -> void:
	var halo := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.06
	mesh.outer_radius = radius + 0.06
	mesh.rings = 64
	mesh.ring_segments = 10
	mesh.material = _emissive_material(color, color, energy)
	halo.mesh = mesh
	halo.position = Vector3(0.0, y_value, 0.0)
	parent.add_child(halo)

func _build_skyline(parent: Node3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 24081991
	for index in range(34):
		var angle := TAU * float(index) / 34.0 + random.randf_range(-0.045, 0.045)
		var radius := random.randf_range(25.0, 37.0)
		var width := random.randf_range(2.2, 5.0)
		var depth := random.randf_range(2.2, 5.0)
		var height := random.randf_range(5.0, 16.0)
		var position := Vector3(cos(angle) * radius, height * 0.5 - 5.3, sin(angle) * radius)
		var building_color := Color.from_hsv(random.randf_range(0.62, 0.76), 0.42, random.randf_range(0.12, 0.23))
		_add_box("CityBuilding%02d" % index, Vector3(width, height, depth), position, _material(building_color, 0.9, 0.05), parent)
		var roof_color := Color.from_hsv(random.randf_range(0.78, 0.95), 0.72, 1.0)
		_add_box("CityLight%02d" % index, Vector3(width * 0.42, 0.09, depth * 0.42), position + Vector3(0.0, height * 0.5 + 0.08, 0.0), _emissive_material(roof_color, roof_color, 2.4), parent)

func _build_stage_monitors(parent: Node3D, cone_color: Color) -> void:
	for side in [-1.0, 1.0]:
		var x := float(side) * 5.25
		_add_box("StageMonitor", Vector3(1.55, 0.9, 1.2), Vector3(x, 0.25, -0.9), _material(Color("#10101a"), 0.58, 0.2), parent)
		var speaker := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.34
		cone.bottom_radius = 0.48
		cone.height = 0.11
		cone.material = _emissive_material(Color("#24213b"), cone_color, 0.8)
		speaker.mesh = cone
		speaker.rotation_degrees.x = 90.0
		speaker.position = Vector3(x, 0.34, -0.29)
		parent.add_child(speaker)

func _build_dancer() -> void:
	var dancer := MUSIC_AVATAR_SCENE.instantiate() as Node3D
	if dancer == null:
		push_error("The verified ActorCore music avatar could not be loaded.")
		return
	dancer.name = "MusicAvatar"
	dancer_root = dancer
	# The lead and band assets are already authored in metres. The old 2.1
	# multiplier made the dancer more than three metres tall.
	dancer.scale = Vector3.ONE
	add_child(dancer)
	var players := dancer.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_error("The ActorCore avatar contains no AnimationPlayer.")
		return
	dancer_player = players[0] as AnimationPlayer
	for mesh_node in dancer.find_children("*", "MeshInstance3D", true, false):
		var candidate := mesh_node as MeshInstance3D
		if candidate != null:
			candidate.layers = 2
		if candidate != null and candidate.mesh != null and candidate.mesh.get_blend_shape_count() > 0:
			avatar_mesh = candidate
	_cache_avatar_face_shapes()
	for animation_name in [AVATAR_IDLE, AVATAR_GRACEFUL]:
		if dancer_player.has_animation(animation_name):
			dancer_player.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR
	_build_dance_library()
	dancer_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_update_avatar_transform()

func _cache_avatar_face_shapes() -> void:
	avatar_shape_indices.clear()
	if avatar_mesh == null or avatar_mesh.mesh == null:
		return
	for index in range(avatar_mesh.mesh.get_blend_shape_count()):
		avatar_shape_indices[String(avatar_mesh.mesh.get_blend_shape_name(index))] = index

func _update_avatar_face(step: float) -> void:
	if avatar_mesh == null or avatar_shape_indices.is_empty():
		return
	var blink_phase := fposmod(elapsed, 4.7)
	var blink := clampf(1.0 - absf(blink_phase - 0.12) / 0.12, 0.0, 1.0)
	_set_avatar_shape("Eye_Blink_L", blink, step, 24.0)
	_set_avatar_shape("Eye_Blink_R", blink, step, 24.0)

	var effective_bpm := bpm if bpm > 0.0 else float(music_analysis.get("bpm", 0.0))
	if not simulated_singing or not musicians_enabled or effective_bpm <= 0.0 or music_analysis.is_empty():
		avatar_singing_strength = lerpf(avatar_singing_strength, 0.0, _response_blend(step, 9.0))
		_set_singing_shapes({}, step)
		return

	var beat_duration := 60.0 / effective_bpm
	var beat_offset := float(music_analysis.get("beat_offset", 0.0))
	var subdivision_position := (elapsed - beat_offset) / beat_duration * 2.0
	var syllable_index := maxi(int(floor(subdivision_position)), 0)
	var syllable_phase := fposmod(subdivision_position, 1.0)
	var syllable_envelope := pow(1.0 - syllable_phase, 2.25)
	var mid_value := _analysis_value("mid", 0.0)
	var energy_value := _analysis_value("energy", 0.0)
	var onset_value := _analysis_value("onset", 0.0)
	var simulated_presence := clampf((mid_value - 0.05) * 1.15 + energy_value * 0.22 + onset_value * 0.38, 0.0, 1.0)
	var jaw := clampf(simulated_presence * (0.08 + syllable_envelope * 0.48 + onset_value * 0.18), 0.0, 0.62)
	avatar_singing_strength = lerpf(avatar_singing_strength, jaw, _response_blend(step, 13.0))

	var vowel := syllable_index % 4
	var targets := {
		"Jaw_Open": jaw,
		"V_Open": jaw * (0.52 if vowel == 0 else 0.18),
		"V_Wide": jaw * (0.42 if vowel == 1 else 0.06),
		"Mouth_Pucker": jaw * (0.34 if vowel == 2 else 0.0),
		"Mouth_Funnel": jaw * (0.28 if vowel == 3 else 0.0),
		"Mouth_Smile_L": 0.035 + energy_value * 0.055,
		"Mouth_Smile_R": 0.035 + energy_value * 0.055,
	}
	_set_singing_shapes(targets, step)

func _set_singing_shapes(targets: Dictionary, step: float) -> void:
	for shape_name in ["Jaw_Open", "V_Open", "V_Wide", "Mouth_Pucker", "Mouth_Funnel", "Mouth_Smile_L", "Mouth_Smile_R"]:
		_set_avatar_shape(shape_name, float(targets.get(shape_name, 0.0)), step, 13.0)

func _set_avatar_shape(shape_name: String, target: float, step: float, response: float) -> void:
	if not avatar_shape_indices.has(shape_name):
		return
	var index := int(avatar_shape_indices[shape_name])
	var current := avatar_mesh.get_blend_shape_value(index)
	avatar_mesh.set_blend_shape_value(index, lerpf(current, clampf(target, 0.0, 1.0), _response_blend(step, response)))

func _response_blend(step: float, response: float) -> float:
	return 1.0 - exp(-response * maxf(step, 0.0))

func _reset_avatar_face() -> void:
	avatar_singing_strength = 0.0
	if avatar_mesh == null:
		return
	for shape_name in ["Jaw_Open", "V_Open", "V_Wide", "Mouth_Pucker", "Mouth_Funnel", "Mouth_Smile_L", "Mouth_Smile_R", "Eye_Blink_L", "Eye_Blink_R"]:
		if avatar_shape_indices.has(shape_name):
			avatar_mesh.set_blend_shape_value(int(avatar_shape_indices[shape_name]), 0.0)

func _update_dance_playlist() -> void:
	if dancer_player == null or not musicians_enabled:
		return
	var playlist := _current_dance_playlist()
	if playlist.is_empty():
		return
	var section_index := _current_section_index()
	var sections: Array = music_analysis.get("sections", [])
	var section_start := 0.0
	var label := ""
	if section_index < sections.size():
		section_start = float(sections[section_index].get("start", 0.0))
		label = String(sections[section_index].get("label", ""))
	var phrase := maxi(int(floor((elapsed - section_start + 0.00001) / _dance_phrase_seconds())), 0)
	var index := (section_index + phrase) % playlist.size()
	var assigned := String(dance_section_assignments.get(str(section_index), dance_section_assignments.get(label, "")))
	var clip := assigned if dancer_player.has_animation(assigned) else String(playlist[index])
	if clip != dancer_animation_name or current_clip_index < 0:
		_play_clip_name(clip, 0.0 if current_clip_index < 0 else _dance_blend_seconds())
	current_clip_index = index

func _play_clip_name(clip_name: String, blend_time: float) -> void:
	if dancer_player == null:
		return
	if dancer_player.has_animation(clip_name):
		dancer_animation_name = clip_name
		dancer_player.speed_scale = 1.0
		dancer_player.play(clip_name, blend_time, _clip_speed(clip_name))
		next_dance_switch = elapsed + _dance_phrase_seconds()

func _current_dance_playlist() -> Array:
	var configured: Array = GENRE_DANCE_PLAYLISTS.get(current_genre, [AVATAR_GRACEFUL])
	var available: Array = []
	for clip_name in configured:
		if dancer_player != null and dancer_player.has_animation(String(clip_name)):
			available.append(String(clip_name))
	return available

func _dance_phrase_seconds() -> float:
	var effective_bpm := bpm if bpm > 0.0 else 108.0
	return clampf(8.0 * 60.0 / effective_bpm, 4.0, DANCE_SWITCH_SECONDS)

func _dance_blend_seconds() -> float:
	var effective_bpm := bpm if bpm > 0.0 else 108.0
	return clampf(0.72 * 60.0 / effective_bpm, 0.32, 0.62)

func _build_dance_library() -> void:
	if dancer_player == null:
		return
	var library := AnimationLibrary.new()
	for motion in DANCE_MOTION_SCENES:
		var source_root := (motion["scene"] as PackedScene).instantiate()
		var source_player := _find_animation_player(source_root)
		var source_animation := _longest_authored_animation(source_player)
		if source_animation != null:
			var dance_animation := _copy_humanoid_tracks(source_animation)
			dance_animation.loop_mode = Animation.LOOP_LINEAR
			library.add_animation(StringName(motion["name"]), dance_animation)
		source_root.free()
	dancer_player.add_animation_library(DANCE_LIBRARY, library)

func _copy_humanoid_tracks(source: Animation) -> Animation:
	var result := Animation.new()
	result.length = source.length
	result.step = source.step
	for track_index in source.get_track_count():
		var track_path := source.track_get_path(track_index)
		if track_path.get_subname_count() != 1:
			continue
		var bone_name := StringName(track_path.get_subname(0))
		var track_type := source.track_get_type(track_index)
		if track_type == Animation.TYPE_SCALE_3D:
			continue
		if track_type == Animation.TYPE_POSITION_3D and bone_name not in [&"Root", &"Hips"]:
			continue
		if track_type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			continue
		source.copy_track(track_index, result)
	return result

func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var result := _find_animation_player(child)
		if result != null:
			return result
	return null

func _longest_authored_animation(player: AnimationPlayer) -> Animation:
	if player == null:
		return null
	var longest: Animation
	for animation_name in player.get_animation_list():
		if animation_name == &"RESET":
			continue
		var candidate := player.get_animation(animation_name)
		if longest == null or candidate.length > longest.length:
			longest = candidate
	return longest

func _desired_avatar_animation() -> String:
	var configured := String(GENRE_AVATAR_ANIMATIONS.get(current_genre, AVATAR_IDLE))
	if configured == AVATAR_GRACEFUL:
		return AVATAR_GRACEFUL
	if current_genre in ["jazz", "acoustic"] and _analysis_value("energy", 0.25) > 0.68:
		return AVATAR_GRACEFUL
	return AVATAR_IDLE

func _avatar_position() -> Vector3:
	match current_genre:
		"ballad": return Vector3(3.0, 0.26, -2.7)
		"jazz": return Vector3(0.0, 0.16, -5.4)
		"acoustic": return Vector3(0.0, 0.26, -4.2)
		"classical": return Vector3(3.1, 0.30, -4.7)
		"lofi": return Vector3(4.0, 0.12, 0.5)
		"rock": return Vector3(0.0, 0.38, -5.2)
	return Vector3(0.0, 0.31, 0.0)

func _update_avatar_transform() -> void:
	if dancer_root == null:
		return
	dancer_root.position = _avatar_position()
	dancer_root.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	dancer_root.visible = musicians_enabled

func _build_band() -> void:
	band_root = BAND_ENSEMBLE_SCRIPT.new() as Node3D
	band_root.name = "LiveBand"
	add_child(band_root)
	band_root.set_bpm(bpm)
	band_root.set_offline_rendering(offline_rendering)
	_update_band_transform()

func _update_band_transform() -> void:
	if band_root == null:
		return
	match current_genre:
		"electronic": band_root.position = Vector3(0.0, 0.0, -5.8)
		"pop": band_root.position = Vector3(0.0, 0.0, -5.4)
		"latin": band_root.position = Vector3(0.0, 0.0, -5.5)
		"ballad": band_root.position = Vector3(0.0, 0.24, -4.0)
		"jazz": band_root.position = Vector3(0.0, 0.2, -6.8)
		"acoustic": band_root.position = Vector3(0.0, 0.2, -5.4)
		"classical": band_root.position = Vector3(0.0, 0.25, -7.0)
		"lofi": band_root.position = Vector3(4.3, 0.0, -3.0)
		"rock": band_root.position = Vector3(0.0, 0.45, -7.4)
		_: band_root.position = Vector3(0.0, 0.0, -3.25)
	band_root.rotation_degrees = Vector3.ZERO
	band_root.visible = musicians_enabled

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.current = true
	camera.near = 0.08
	camera.far = 180.0
	add_child(camera)

func _update_camera_journey() -> void:
	if camera == null:
		return
	if composition != "journey":
		_update_held_composition()
		return
	var positions := _camera_positions()
	var targets := _camera_targets()
	var fovs := _camera_fovs()
	var shot_progress := elapsed / (_camera_shot_seconds() / _camera_speed_multiplier())
	var section_state := _current_section_state()
	if section_state.x >= 0.0:
		var shots_per_section := 1.0 if camera_style == "calm" else (3.0 if camera_style == "energetic" else 2.0)
		shot_progress = section_state.x * shots_per_section + section_state.y * shots_per_section
	var shot_index := int(floor(shot_progress)) % positions.size()
	var next_index := (shot_index + 1) % positions.size()
	var raw_blend := fmod(shot_progress, 1.0)
	if not camera_travel:
		shot_index = 0
		next_index = 0
		raw_blend = 0.0
	var blend := raw_blend * raw_blend * (3.0 - 2.0 * raw_blend)
	var position: Vector3 = positions[shot_index].lerp(positions[next_index], blend)
	var camera_movement := 0.035 if camera_style == "calm" else (0.15 if camera_style == "energetic" else 0.08)
	var energy_value := _analysis_value("energy", 0.35)
	var dynamics_value := _analysis_value("dynamics", 0.0)
	var onset_value := _analysis_value("onset", 0.0)
	camera_movement *= (0.72 + energy_value * 0.56 + dynamics_value * 0.32) * camera_oscillation
	position.y += sin(elapsed * 0.28) * camera_movement
	position.x += sin(elapsed * 0.17 + 1.2) * camera_movement * 0.5
	camera.position = position
	var base_fov := lerpf(float(fovs[shot_index]), float(fovs[next_index]), blend)
	var musical_push := (onset_value * 1.25 + director_transition * 1.8) * _intensity_multiplier() * camera_fov_reactivity
	camera.fov = clampf(base_fov - musical_push, 34.0, 62.0)
	camera.look_at(targets[shot_index].lerp(targets[next_index], blend), Vector3.UP)

func _update_held_composition() -> void:
	var base := _avatar_position()
	var positions := [base + Vector3(0.0, 1.45, 4.6), base + Vector3(0.0, 1.5, 2.7), base + Vector3(0.0, 3.2, 10.5)]
	var targets := [base + Vector3(0.0, 0.95, 0.0), base + Vector3(0.0, 1.35, 0.0), band_root.position + Vector3(0.0, 1.0, 0.0)]
	var index := {"full_body": 0, "medium": 1, "ensemble": 2}.get(composition, 0) as int
	var next := index
	var blend := 0.0
	if composition == "held_sequence" and camera_travel:
		var progress := elapsed / _camera_shot_seconds()
		index = int(floor(progress)) % 3
		next = (index + 1) % 3
		# Hold for 80% of the shot, then ease into the next composition.
		blend = smoothstep(0.8, 1.0, fposmod(progress, 1.0))
	camera.position = (positions[index] as Vector3).lerp(positions[next], blend)
	camera.position.y += sin(elapsed * 0.28) * 0.08 * camera_oscillation
	camera.fov = 42.0 - _analysis_value("onset", 0.0) * camera_fov_reactivity
	camera.look_at((targets[index] as Vector3).lerp(targets[next], blend), Vector3.UP)

func _camera_positions() -> Array:
	match current_genre:
		"electronic": return [Vector3(9.8, 3.5, 8.8), Vector3(-9.5, 2.7, 6.0), Vector3(0.0, 5.2, 13.0), Vector3(7.4, 6.0, -8.5)]
		"pop": return [Vector3(12.5, 4.2, 9.8), Vector3(-11.5, 3.2, 9.0), Vector3(-8.8, 6.6, -6.5), Vector3(8.6, 3.7, -5.0)]
		"latin": return [Vector3(11.5, 4.0, 9.6), Vector3(8.2, 2.8, -8.4), Vector3(-10.8, 5.2, -6.8), Vector3(-11.2, 3.4, 8.2)]
		"ballad": return [Vector3(6.2, 3.6, 5.4), Vector3(-5.8, 3.0, 4.6), Vector3(-0.5, 5.2, 6.2), Vector3(5.0, 3.1, -0.2)]
		"jazz": return [Vector3(4.7, 2.55, 1.5), Vector3(-3.7, 2.15, 0.0), Vector3(0.5, 3.25, 2.8), Vector3(4.1, 2.25, -0.9)]
		"acoustic": return [Vector3(6.2, 2.75, 2.0), Vector3(-4.2, 2.25, 0.5), Vector3(0.0, 3.4, 3.2), Vector3(4.6, 2.35, -0.4)]
		"classical": return [Vector3(8.8, 3.8, 5.8), Vector3(-7.8, 3.2, 4.0), Vector3(0.0, 5.8, 8.5), Vector3(6.4, 3.4, -1.2)]
		"lofi": return [Vector3(8.0, 3.4, 6.0), Vector3(-2.8, 2.8, 4.2), Vector3(3.0, 4.8, 7.0), Vector3(7.0, 2.8, -0.5)]
		"rock": return [Vector3(12.0, 4.0, 8.5), Vector3(-11.2, 3.2, 5.0), Vector3(0.0, 6.8, 10.8), Vector3(9.5, 3.8, -3.0)]
		_: return [Vector3(5.6, 2.75, 4.8), Vector3(4.7, 2.2, -2.4), Vector3(-5.2, 3.2, -2.7), Vector3(-5.0, 2.4, 4.35)]

func _camera_targets() -> Array:
	var base := _avatar_position()
	if current_genre == "hip_hop":
		return [
			Vector3(0.0, 1.52, -2.15),
			base + Vector3(0.0, 1.50, 0.0),
			Vector3(0.0, 1.62, -3.0),
			base + Vector3(0.0, 1.62, 0.0),
		]
	if current_genre == "jazz":
		return [
			Vector3(0.0, 1.55, -6.0),
			base + Vector3(0.0, 1.48, 0.0),
			Vector3(0.0, 1.62, -6.8),
			base + Vector3(0.0, 1.62, 0.0),
		]
	if current_genre == "acoustic":
		return [
			Vector3(0.0, 1.55, -5.5),
			base + Vector3(0.0, 1.48, 0.0),
			Vector3(0.0, 1.60, -6.2),
			base + Vector3(0.0, 1.62, 0.0),
		]
	return [
		base + Vector3(0.0, 1.85, 0.0),
		base + Vector3(0.0, 2.25, 0.0),
		base + Vector3(0.0, 1.55, 0.0),
		base + Vector3(0.0, 2.05, 0.0),
	]

func _camera_fovs() -> Array:
	match current_genre:
		"electronic": return [47.0, 40.0, 55.0, 43.0]
		"pop": return [50.0, 45.0, 57.0, 46.0]
		"latin": return [48.0, 42.0, 53.0, 45.0]
		"ballad": return [42.0, 38.0, 46.0, 40.0]
		"jazz": return [38.0, 34.0, 39.0, 35.0]
		"acoustic": return [39.0, 35.0, 40.0, 36.0]
		"classical": return [44.0, 39.0, 48.0, 41.0]
		"lofi": return [48.0, 41.0, 52.0, 43.0]
		"rock": return [49.0, 42.0, 55.0, 44.0]
		_: return [39.0, 35.0, 41.0, 37.0]

func _camera_shot_seconds() -> float:
	match current_genre:
		"electronic": return 6.5
		"pop": return 8.0
		"latin": return 9.0
		"ballad": return 15.0
		"jazz": return 12.5
		"acoustic": return 16.0
		"classical": return 18.0
		"lofi": return 20.0
		"rock": return 8.5
		_: return 10.0

func _update_pulse() -> void:
	var pulse := 0.18
	var downbeat := 0.0
	var effective_bpm := bpm if bpm > 0.0 else float(music_analysis.get("bpm", 0.0))
	if effective_bpm > 0.0:
		var beat_duration := 60.0 / effective_bpm
		var beat_offset := float(music_analysis.get("beat_offset", 0.0))
		var beat_phase := fposmod(elapsed - beat_offset, beat_duration) / beat_duration
		pulse = exp(-beat_phase * 7.0)
		var beat_index := maxi(int(floor((elapsed - beat_offset) / beat_duration)), 0)
		downbeat = 1.0 if beat_index % 4 == 0 else 0.0
	var low_value := _analysis_value("low", 0.0)
	var mid_value := _analysis_value("mid", 0.0)
	var high_value := _analysis_value("high", 0.0)
	var onset_value := _analysis_value("onset", 0.0)
	var brightness_value := _analysis_value("brightness", 0.45)
	var warmth_value := _analysis_value("warmth", 0.4)
	var intensity := _intensity_multiplier()
	pulse *= 1.0 + downbeat * 0.24
	pulse = maxf(maxf(pulse, low_value * 0.42), onset_value * 0.92)
	pulse = maxf(pulse, director_transition * 0.72) * intensity
	director_pulse = pulse
	if pulse_light != null:
		pulse_light.light_energy = pulse_energy_base + pulse * pulse_energy_boost * lighting_reactivity
	var side_base := 0.52 if current_genre == "pop" else 0.9
	var side_response := 0.58 if current_genre == "pop" else 1.0
	if side_light_left != null:
		side_light_left.light_energy = side_base + ((mid_value * 1.25 + warmth_value * 0.9) * intensity + pulse * 0.68) * side_response * lighting_reactivity
	if side_light_right != null:
		side_light_right.light_energy = side_base + ((high_value * 1.15 + brightness_value * 1.0) * intensity + pulse * 0.68) * side_response * lighting_reactivity
	for ring in pulse_rings:
		var scale_value := 1.0 + pulse * 0.045
		ring.scale = Vector3(scale_value, 1.0, scale_value)
	var ring_base := 0.62 if current_genre == "pop" else (0.68 if current_genre == "lofi" else 0.72)
	var ring_response := 0.72 if current_genre == "pop" else (0.55 if current_genre == "lofi" else 0.92)
	for material in pulse_ring_materials:
		material.emission_energy_multiplier = ring_base + pulse * ring_response

func _update_scene_evolution() -> void:
	var energy_value := _analysis_value("energy", 0.35)
	var low_value := _analysis_value("low", 0.25)
	var mid_value := _analysis_value("mid", 0.25)
	var high_value := _analysis_value("high", 0.2)
	var onset_value := _analysis_value("onset", 0.0)
	var brightness_value := _analysis_value("brightness", 0.45)
	var warmth_value := _analysis_value("warmth", 0.4)
	var dynamics_value := _analysis_value("dynamics", 0.0)
	var intensity := _intensity_multiplier()
	if scene_environment != null:
		scene_environment.background_energy_multiplier = base_background_energy * (0.78 + energy_value * 0.38 * intensity + director_transition * 0.08)
		var pop_glow_scale := 0.78 if current_genre == "pop" else 1.0
		scene_environment.glow_enabled = glow_amount > 0.0
		scene_environment.glow_intensity = glow_amount * (0.18 + (high_value * 0.08 + brightness_value * 0.10 + onset_value * 0.04) * intensity) * pop_glow_scale
		scene_environment.glow_bloom = glow_amount * (0.025 + (mid_value * 0.035 + dynamics_value * 0.045) * intensity) * pop_glow_scale
		scene_environment.fog_density = fog_amount * base_fog_density * (0.72 + low_value * 0.24 * intensity + warmth_value * 0.20)
	for light in reactive_lights:
		if is_instance_valid(light):
			var light_base := float(light.get_meta("base_energy", 1.0))
			light.light_energy = light_base * (0.60 + (energy_value * 0.48 * intensity + director_pulse * 0.22 + director_transition * 0.16) * lighting_reactivity)
	for piano_key in animated_keys:
		if is_instance_valid(piano_key):
			var base_y := float(piano_key.get_meta("base_y", piano_key.position.y))
			var key_index := int(piano_key.get_meta("key_index", 0))
			var effective_bpm := bpm if bpm > 0.0 else 72.0
			var beat_step := int(floor(elapsed * effective_bpm / 60.0 * 2.0))
			var active_key := 16 + (beat_step * 5) % 22
			var key_active: bool = absi(key_index - active_key) <= 1 and (onset_value > 0.16 or mid_value > 0.28)
			piano_key.position.y = lerpf(piano_key.position.y, base_y - (0.018 * intensity if key_active else 0.0), 0.42)
func _clip_speed(clip: String) -> float:
	# Duration alone does not establish recorded tempo or beat phase.
	var timing: Dictionary = clip_timing.get(clip, {})
	var source_bpm := float(timing.get("source_bpm", 0.0))
	if source_bpm <= 0.0 or String(timing.get("evidence", "")).is_empty() or bpm <= 0.0:
		return 1.0
	return bpm / source_bpm

func _update_director_state(step: float) -> void:
	var current_section := _current_section_index() if not music_analysis.is_empty() else -1
	if current_section != last_director_section:
		if last_director_section >= 0:
			director_transition = 1.0
		last_director_section = current_section
	director_transition = maxf(director_transition - step * 1.65, 0.0)

func _analysis_value(key: String, fallback: float) -> float:
	if music_analysis.is_empty():
		return fallback
	var values = music_analysis.get(key, [])
	if not values is Array or values.is_empty():
		return fallback
	var step := maxf(float(music_analysis.get("curve_step", 0.5)), 0.01)
	var position := clampf(elapsed / step, 0.0, float(values.size() - 1))
	var times: Array = music_analysis.get("curve_times", [])
	if times.size() == values.size():
		var lower := clampi(times.bsearch(elapsed, false) - 1, 0, times.size() - 1)
		var upper := mini(lower + 1, times.size() - 1)
		position = float(lower) + clampf((elapsed - float(times[lower])) / maxf(float(times[upper]) - float(times[lower]), 0.00001), 0.0, 1.0)
	position = clampf(position, 0.0, float(values.size() - 1))
	var index := int(floor(position))
	var next_index := mini(index + 1, values.size() - 1)
	return lerpf(float(values[index]), float(values[next_index]), position - float(index))

func _current_section_index() -> int:
	var state := _current_section_state()
	return maxi(int(state.x), 0)

func _current_section_state() -> Vector2:
	if music_analysis.is_empty():
		return Vector2(-1.0, 0.0)
	var sections = music_analysis.get("sections", [])
	if not sections is Array or sections.is_empty():
		return Vector2(-1.0, 0.0)
	for section_index in range(sections.size()):
		var section: Dictionary = sections[section_index]
		var start := float(section.get("start", 0.0))
		var end := float(section.get("end", start + 1.0))
		if elapsed < end or section_index == sections.size() - 1:
			return Vector2(float(section_index), clampf((elapsed - start) / maxf(end - start, 0.01), 0.0, 1.0))
	return Vector2(float(sections.size() - 1), 1.0)

func _intensity_multiplier() -> float:
	match visual_intensity:
		"subtle": return 0.62
		"powerful": return 1.42
		_: return 1.0

func _camera_speed_multiplier() -> float:
	match camera_style:
		"calm": return 0.68
		"energetic": return 1.45
		_: return 1.0

func _build_title_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	title_label = Label.new()
	layer.add_child(title_label)
	title_label.visible = false
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title_label.offset_top = 54.0
	title_label.offset_bottom = 118.0
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.add_theme_color_override("font_color", Color("#fff3fa"))
	title_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.0, 0.12, 0.82))
	title_label.add_theme_constant_override("shadow_offset_x", 2)
	title_label.add_theme_constant_override("shadow_offset_y", 3)

func _add_box(node_name: String, size_value: Vector3, position_value: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size_value
	mesh.material = material
	instance.mesh = mesh
	instance.position = position_value
	parent.add_child(instance)
	return instance

func _add_cylinder(node_name: String, top_radius: float, bottom_radius: float, height: float, position_value: Vector3, material: Material, parent: Node3D, rotation_value := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 32
	mesh.material = material
	instance.mesh = mesh
	instance.position = position_value
	instance.rotation_degrees = rotation_value
	parent.add_child(instance)
	return instance

func _add_sphere(node_name: String, radius: float, position_value: Vector3, scale_value: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	mesh.material = material
	instance.mesh = mesh
	instance.position = position_value
	instance.scale = scale_value
	parent.add_child(instance)
	return instance

func _add_torus(node_name: String, inner_radius: float, outer_radius: float, position_value: Vector3, material: Material, parent: Node3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = 48
	mesh.ring_segments = 12
	mesh.material = material
	instance.mesh = mesh
	instance.position = position_value
	parent.add_child(instance)
	return instance

func _material(color_value: Color, roughness_value: float, metallic_value: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color_value
	material.roughness = roughness_value
	material.metallic = metallic_value
	return material

func _emissive_material(color_value: Color, emission_value: Color, energy: float) -> StandardMaterial3D:
	var material := _material(color_value, 0.3, 0.22)
	material.emission_enabled = true
	material.emission = emission_value
	material.emission_energy_multiplier = energy
	return material
