class_name UnderwaterVisualScene
extends Node3D

const BRIDGE_PATH := "res://ThirdParty/Bridge_TAK0YT0/bridge.glb"
const DANCER_PATH := "res://ThirdParty/Mixamo/Louise_Hip_Hop_Dancing.fbx"
const OCEAN_MATERIAL_PATH := "res://addons/boujie_water_shader/prefabs/deep_ocean_material.tres"
const CAMERA_SHOT_SECONDS := 10.0
const CAMERA_POSITIONS := [
	Vector3(12.6, 4.6, 6.5),
	Vector3(8.4, 3.0, -7.6),
	Vector3(-11.8, 5.8, -4.4),
	Vector3(-7.8, 3.2, 7.2),
]
const CAMERA_TARGETS := [
	Vector3(0.0, -0.35, -0.2),
	Vector3(0.0, -0.05, -0.2),
	Vector3(0.0, -0.55, -0.2),
	Vector3(0.0, -0.1, -0.2),
]
const CAMERA_FOVS := [52.0, 46.0, 55.0, 48.0]

var camera: Camera3D
var pulse_light: OmniLight3D
var fill_light: OmniLight3D
var title_label: Label
var bpm := 0.0
var elapsed := 0.0
var camera_motion_enabled := true
var dancer_animation_name := ""

func _ready() -> void:
	_build_environment()
	_build_floor()
	_build_ocean()
	_build_bridge()
	_build_dancer()
	_build_camera()
	_build_title_overlay()

func _process(delta: float) -> void:
	elapsed += delta
	if camera_motion_enabled and camera != null:
		_update_camera_journey()
	_update_pulse()

func _update_camera_journey() -> void:
	var shot_progress := elapsed / CAMERA_SHOT_SECONDS
	var shot_index := int(floor(shot_progress)) % CAMERA_POSITIONS.size()
	var next_index := (shot_index + 1) % CAMERA_POSITIONS.size()
	var raw_blend := fmod(shot_progress, 1.0)
	var smooth_blend := raw_blend * raw_blend * (3.0 - 2.0 * raw_blend)
	var base_position: Vector3 = CAMERA_POSITIONS[shot_index].lerp(CAMERA_POSITIONS[next_index], smooth_blend)
	var target: Vector3 = CAMERA_TARGETS[shot_index].lerp(CAMERA_TARGETS[next_index], smooth_blend)
	base_position.y += sin(elapsed * 0.32) * 0.12
	camera.position = base_position
	camera.fov = lerpf(CAMERA_FOVS[shot_index], CAMERA_FOVS[next_index], smooth_blend)
	camera.look_at(target, Vector3.UP)

func set_bpm(value: float) -> void:
	bpm = maxf(value, 0.0)

func set_song_title(value: String) -> void:
	if title_label == null:
		return
	title_label.text = value.strip_edges()
	title_label.visible = not title_label.text.is_empty()

func reset_motion() -> void:
	elapsed = 0.0

func _update_pulse() -> void:
	if pulse_light == null:
		return
	if bpm <= 0.0:
		pulse_light.light_energy = lerpf(pulse_light.light_energy, 2.2, 0.08)
		return
	var beat_duration := 60.0 / bpm
	var beat_phase := fmod(elapsed, beat_duration) / beat_duration
	var pulse := exp(-beat_phase * 7.5)
	pulse_light.light_energy = 2.2 + pulse * 1.4
	if fill_light != null:
		fill_light.light_energy = 1.35 + pulse * 0.45

func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "OpenAirEnvironment"
	var environment := Environment.new()
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#238dc0")
	sky_material.sky_horizon_color = Color("#78bed0")
	sky_material.ground_bottom_color = Color("#0a5368")
	sky_material.ground_horizon_color = Color("#5aa6b7")
	sky_material.sun_angle_max = 18.0
	sky_material.sun_curve = 0.08
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.background_energy_multiplier = 0.68
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.55
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = false
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "Sunlight"
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_color = Color("#fff3d0")
	sun.light_energy = 1.08
	sun.shadow_enabled = true
	add_child(sun)

	pulse_light = OmniLight3D.new()
	pulse_light.name = "BeatPulseLight"
	pulse_light.position = Vector3(0.0, 0.8, 0.0)
	pulse_light.light_color = Color("#34e7c8")
	pulse_light.light_energy = 2.2
	pulse_light.omni_range = 11.0
	pulse_light.shadow_enabled = true
	add_child(pulse_light)

	fill_light = OmniLight3D.new()
	fill_light.name = "BridgeFillLight"
	fill_light.position = Vector3(-7.0, 1.0, 5.0)
	fill_light.light_color = Color("#ffd7a0")
	fill_light.light_energy = 1.35
	fill_light.omni_range = 24.0
	add_child(fill_light)

func _build_floor() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(140.0, 140.0)
	floor_mesh.subdivide_width = 18
	floor_mesh.subdivide_depth = 18
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#806d4d")
	floor_material.roughness = 0.96
	floor_material.metallic = 0.05
	floor_mesh.material = floor_material
	var floor_instance := MeshInstance3D.new()
	floor_instance.name = "SeaFloor"
	floor_instance.mesh = floor_mesh
	floor_instance.position.y = -6.4
	add_child(floor_instance)

	for rock_position in [Vector3(-14.0, -5.2, -8.0), Vector3(15.0, -5.5, 6.0), Vector3(8.0, -5.7, -14.0), Vector3(-10.0, -5.6, 13.0)]:
		var rock := MeshInstance3D.new()
		var rock_mesh := SphereMesh.new()
		rock_mesh.radius = 1.8
		rock_mesh.height = 2.8
		rock_mesh.radial_segments = 16
		rock_mesh.rings = 8
		rock.mesh = rock_mesh
		rock.position = rock_position
		rock.scale = Vector3(1.7, 0.75, 1.15)
		var rock_material := StandardMaterial3D.new()
		rock_material.albedo_color = Color("#173e43")
		rock_material.roughness = 1.0
		rock.material_override = rock_material
		add_child(rock)

func _build_ocean() -> void:
	var ocean := Ocean.new()
	ocean.name = "BoujieOcean"
	ocean.position.y = -3.0
	ocean.outermost_resolution = 8
	ocean.levels_of_detail = 3
	ocean.unit_size = 1.5
	ocean.far_edge = 260.0
	var source_material := load(OCEAN_MATERIAL_PATH) as ShaderMaterial
	if source_material == null:
		push_error("Boujie Water Shader material could not be loaded.")
		return
	var ocean_material := source_material.duplicate(true) as ShaderMaterial
	ocean_material.set_shader_parameter("albedo", Color(0.025, 0.24, 0.42, 1.0))
	ocean_material.set_shader_parameter("albedo_fresnel", Color(0.08, 0.42, 0.56, 1.0))
	ocean_material.set_shader_parameter("albedo_snell", Color(0.01, 0.16, 0.28, 1.0))
	ocean_material.set_shader_parameter("color_deep", Color(0.02, 0.22, 0.38, 1.0))
	ocean_material.set_shader_parameter("color_shallow", Color(0.06, 0.42, 0.5, 1.0))
	ocean_material.set_shader_parameter("refraction_opacity", 0.28)
	ocean_material.set_shader_parameter("roughness", 0.2)
	ocean_material.set_shader_parameter("beers_law", 0.08)
	ocean_material.set_shader_parameter("depth_offset", -2.0)
	ocean_material.set_shader_parameter("FoamWaveSteepnesses", PackedFloat32Array([0.16, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]))
	ocean_material.set_shader_parameter("FoamWaveAmplitudes", PackedFloat32Array([0.35, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]))
	ocean_material.set_shader_parameter("distance_fade_min", 170.0)
	ocean_material.set_shader_parameter("distance_fade_max", 250.0)
	ocean_material.set_shader_parameter("foam_fade_min", 80.0)
	ocean_material.set_shader_parameter("foam_fade_max", 145.0)
	ocean_material.set_shader_parameter("shore_fade_min", 70.0)
	ocean_material.set_shader_parameter("shore_fade_max", 140.0)
	ocean_material.set_shader_parameter("vertex_wave_fade_min", 100.0)
	ocean_material.set_shader_parameter("vertex_wave_fade_max", 180.0)
	ocean_material.set_shader_parameter("depth_fog_fade_min", 110.0)
	ocean_material.set_shader_parameter("depth_fog_fade_max", 210.0)
	ocean.material = ocean_material
	add_child(ocean)

func _build_bridge() -> void:
	var packed := load(BRIDGE_PATH) as PackedScene
	if packed == null:
		push_error("Required TAK0YT0 bridge GLB could not be loaded.")
		return
	var bridge := packed.instantiate() as Node3D
	bridge.name = "TAK0YT0_Bridge"
	bridge.scale = Vector3.ONE * 0.035
	bridge.position = Vector3(0.0, -3.25, 0.0)
	_set_named_branch_visible(bridge, [&"Water", &"Earth", &"Bucket"], false)
	add_child(bridge)

func _build_dancer() -> void:
	var packed := load(DANCER_PATH) as PackedScene
	if packed == null:
		push_error("Required Mixamo dancer FBX could not be loaded.")
		return
	var dancer := packed.instantiate() as Node3D
	dancer.name = "Mixamo_Louise"
	dancer.position = Vector3(0.0, -1.78, -0.2)
	dancer.rotation_degrees.y = 18.0
	dancer.scale = Vector3.ONE * 2.4
	add_child(dancer)
	var players := dancer.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_error("The Mixamo FBX contains no AnimationPlayer.")
		return
	var player := players[0] as AnimationPlayer
	if player.has_animation("mixamo_com"):
		dancer_animation_name = "mixamo_com"
	elif player.has_animation("Take 001"):
		dancer_animation_name = "Take 001"
	else:
		var names := player.get_animation_list()
		if not names.is_empty():
			dancer_animation_name = String(names[0])
	if not dancer_animation_name.is_empty():
		var animation := player.get_animation(dancer_animation_name)
		animation.loop_mode = Animation.LOOP_LINEAR
		player.play(dancer_animation_name)

func _build_air_dome() -> void:
	var floor := MeshInstance3D.new()
	floor.name = "DryStageFloor"
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 3.0
	floor_mesh.bottom_radius = 3.0
	floor_mesh.height = 0.16
	floor_mesh.radial_segments = 48
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color("#17363b")
	floor_material.metallic = 0.72
	floor_material.roughness = 0.24
	floor_material.emission_enabled = true
	floor_material.emission = Color("#166d69")
	floor_material.emission_energy_multiplier = 0.72
	floor_mesh.material = floor_material
	floor.mesh = floor_mesh
	floor.position = Vector3(0.0, -1.86, -0.2)
	add_child(floor)

	var glass := MeshInstance3D.new()
	glass.name = "AirFilledObservationDome"
	var glass_mesh := SphereMesh.new()
	glass_mesh.radius = 3.15
	glass_mesh.height = 6.3
	glass_mesh.radial_segments = 64
	glass_mesh.rings = 32
	var glass_material := StandardMaterial3D.new()
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_material.albedo_color = Color(0.48, 0.92, 1.0, 0.13)
	glass_material.metallic = 0.16
	glass_material.roughness = 0.08
	glass_material.emission_enabled = true
	glass_material.emission = Color("#166a72")
	glass_material.emission_energy_multiplier = 0.2
	glass_mesh.material = glass_material
	glass.mesh = glass_mesh
	glass.position = Vector3(0.0, 1.23, -0.2)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)

	var seal_ring := MeshInstance3D.new()
	seal_ring.name = "DomeSealRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.86
	ring_mesh.outer_radius = 3.22
	ring_mesh.rings = 48
	ring_mesh.ring_segments = 16
	ring_mesh.material = floor_material
	seal_ring.mesh = ring_mesh
	seal_ring.position = Vector3(0.0, -1.73, -0.2)
	add_child(seal_ring)

	var air_light := OmniLight3D.new()
	air_light.name = "DryStageWarmLight"
	air_light.position = Vector3(0.0, 1.0, -0.2)
	air_light.light_color = Color("#ffd9a0")
	air_light.light_energy = 2.35
	air_light.omni_range = 7.0
	air_light.shadow_enabled = true
	add_child(air_light)

func _build_bubbles() -> void:
	_add_bubble_field(Vector3(-9.0, -4.8, 0.0))
	_add_bubble_field(Vector3(9.0, -4.8, 0.0))

func _add_bubble_field(field_position: Vector3) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "SuspendedBubbles"
	particles.amount = 90
	particles.lifetime = 11.0
	particles.preprocess = 11.0
	particles.position = field_position
	particles.visibility_aabb = AABB(Vector3(-8.0, -2.0, -8.0), Vector3(16.0, 18.0, 16.0))
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(5.0, 1.0, 6.5)
	process_material.direction = Vector3.UP
	process_material.spread = 18.0
	process_material.initial_velocity_min = 0.25
	process_material.initial_velocity_max = 0.75
	process_material.gravity = Vector3(0.0, 0.42, 0.0)
	process_material.scale_min = 0.35
	process_material.scale_max = 1.35
	process_material.color = Color(0.55, 0.93, 1.0, 0.5)
	particles.process_material = process_material
	var bubble_mesh := SphereMesh.new()
	bubble_mesh.radius = 0.045
	bubble_mesh.height = 0.09
	bubble_mesh.radial_segments = 8
	bubble_mesh.rings = 4
	var bubble_material := StandardMaterial3D.new()
	bubble_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_material.albedo_color = Color(0.65, 0.94, 1.0, 0.48)
	bubble_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bubble_mesh.material = bubble_material
	particles.draw_pass_1 = bubble_mesh
	add_child(particles)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	camera.near = 0.08
	camera.far = 240.0
	camera.fov = 52.0
	camera.position = Vector3(12.6, 4.6, 6.5)
	add_child(camera)
	camera.look_at(Vector3(0.0, -0.35, -0.2), Vector3.UP)

func _build_title_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SongTitleOverlay"
	layer.layer = 2
	add_child(layer)
	title_label = Label.new()
	layer.add_child(title_label)
	title_label.visible = false
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title_label.offset_top = 54.0
	title_label.offset_bottom = 118.0
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.add_theme_color_override("font_color", Color("#e8feff"))
	title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.08, 0.12, 0.8))
	title_label.add_theme_constant_override("shadow_offset_x", 2)
	title_label.add_theme_constant_override("shadow_offset_y", 3)

func _set_named_branch_visible(root: Node, names: Array[StringName], value: bool) -> void:
	if root is Node3D and root.name in names:
		(root as Node3D).visible = value
		return
	for child in root.get_children():
		_set_named_branch_visible(child, names, value)
