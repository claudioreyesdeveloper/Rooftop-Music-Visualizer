class_name RooftopBandEnsemble
extends Node3D

const CHARACTER_SCENES := {
	"guitar": preload("res://ThirdParty/MusicBandVol2/characters/f04/f04_casual_40_h.fbx"),
	"keyboard": preload("res://ThirdParty/MusicBandVol2/characters/f06/f06_casual_40_H.fbx"),
	"bass": preload("res://ThirdParty/MusicBandVol2/characters/m02/m02_casual_40_h.fbx"),
	"drums": preload("res://ThirdParty/MusicBandVol2/characters/m03/m03_casual_40_h.fbx"),
}
const MOTION_SCENES := {
	"guitar": [preload("res://ThirdParty/MusicBandVol2/animations/f04/guitar_f04.fbx")],
	"keyboard": [preload("res://ThirdParty/MusicBandVol2/animations/f06/keyboard_f06.fbx")],
	"bass": [
		preload("res://ThirdParty/MusicBandVol2/animations/m02/base_m02_01.fbx"),
		preload("res://ThirdParty/MusicBandVol2/animations/m02/base_m02_02.fbx"),
	],
	"drums": [
		preload("res://ThirdParty/MusicBandVol2/animations/m03/drum_m03_01.fbx"),
		preload("res://ThirdParty/MusicBandVol2/animations/m03/drum_m03_02.fbx"),
		preload("res://ThirdParty/MusicBandVol2/animations/m03/drum_m03_03.fbx"),
	],
}
const INSTRUMENT_SCENES := {
	"guitar": preload("res://ThirdParty/MusicBandVol2/instruments/Guitar.fbx"),
	"keyboard": preload("res://ThirdParty/MusicBandVol2/instruments/keyboard.fbx"),
	"bass": preload("res://ThirdParty/MusicBandVol2/instruments/base.fbx"),
	"drums": preload("res://ThirdParty/MusicBandVol2/instruments/Drum.fbx"),
}
const DRUM_STICK_SCENES := [
	preload("res://ThirdParty/MusicBandVol2/instruments/Drum_stick01.fbx"),
	preload("res://ThirdParty/MusicBandVol2/instruments/Drum_stick02.fbx"),
]
const GUITAR_PICK_SCENE := preload("res://ThirdParty/MusicBandVol2/instruments/Guitar_Pick.fbx")
const BASS_PICK_SCENE := preload("res://ThirdParty/MusicBandVol2/instruments/Base_Pick.fbx")

const MEMBER_LAYOUT := {
	"keyboard": {"position": Vector3(-4.45, 0.0, -1.15), "scale": 0.94},
	"guitar": {"position": Vector3(-2.05, 0.0, -0.35), "scale": 1.0},
	"bass": {"position": Vector3(2.15, 0.0, -0.55), "scale": 0.98},
	"drums": {"position": Vector3(0.25, 0.0, -2.05), "scale": 0.94},
}
const WARDROBE_COLORS := {
	"guitar": Color("6f203b"),
	"keyboard": Color("d4c8b3"),
	"bass": Color("163860"),
	"drums": Color("252932"),
}
const SKIN_COLORS := {
	"guitar": Color("a86542"),
	"keyboard": Color("e2b899"),
	"bass": Color("57331f"),
	"drums": Color("8c5437"),
}
const HAIR_COLORS := {
	"guitar": Color("421c15"),
	"keyboard": Color("c58b43"),
	"bass": Color("171310"),
	"drums": Color("2c211d"),
}

const COLOR_TEXTURE_SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D base_texture : source_color;
uniform vec3 target_color : source_color;
uniform float color_strength = 0.78;
void fragment() {
	vec4 source = texture(base_texture, UV);
	float value = dot(source.rgb, vec3(0.299, 0.587, 0.114));
	vec3 recolored = target_color * mix(0.42, 1.48, value);
	ALBEDO = mix(source.rgb, recolored, color_strength);
	ROUGHNESS = 0.56;
	METALLIC = 0.02;
	ALPHA = source.a;
}
"""

var bpm := 120.0
var offline_rendering := false
var elapsed := 0.0
var players: Array[AnimationPlayer] = []
var performances: Array[Dictionary] = []

func _ready() -> void:
	for role in ["keyboard", "guitar", "drums", "bass"]:
		_build_member(role)

func set_bpm(value: float) -> void:
	bpm = clampf(value if value > 0.0 else 120.0, 50.0, 220.0)
	for performance in performances:
		performance["speed"] = 1.0

func set_offline_rendering(value: bool) -> void:
	offline_rendering = value
	for player in players:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func reset_motion() -> void:
	elapsed = 0.0
	for performance in performances:
		performance["clip_index"] = 0
		performance["next_change"] = 16.0 * 60.0 / bpm
		var player := performance["player"] as AnimationPlayer
		player.play(&"band/take_01", 0.0, float(performance["speed"]))
		player.stop()
		player.play(&"band/take_01", 0.0, float(performance["speed"]))
		player.seek(0.0, true)
	for player in players:
		player.seek(0.0, true)

func advance_offline(step: float) -> void:
	_advance_timeline(step)
	for player in players:
		player.advance(step)

func _process(_delta: float) -> void:
	pass # Parent drives both preview and export from the same song timeline.

func _advance_timeline(step: float) -> void:
	elapsed += step
	for performance in performances:
		if elapsed < float(performance["next_change"]):
			continue
		var clip_count := int(performance["clip_count"])
		if clip_count > 1:
			var next_clip := (int(performance["clip_index"]) + 1) % clip_count
			var player := performance["player"] as AnimationPlayer
			player.play(StringName("band/take_%02d" % (next_clip + 1)), minf(0.28, 60.0 / bpm * 0.45), float(performance["speed"]))
			performance["clip_index"] = next_clip
		performance["next_change"] = float(performance["next_change"]) + 16.0 * 60.0 / bpm

func _build_member(role: String) -> void:
	var layout: Dictionary = MEMBER_LAYOUT[role]
	var member := Node3D.new()
	member.name = "%sPlayer" % role.capitalize()
	member.position = layout["position"]
	member.scale = Vector3.ONE * float(layout["scale"])
	add_child(member)

	var character := (CHARACTER_SCENES[role] as PackedScene).instantiate() as Node3D
	character.name = "%sCharacter" % role.capitalize()
	member.add_child(character)
	_apply_appearance(character, role)
	var skeleton := _find_skeleton(character)
	if skeleton == null:
		push_error("The packaged %s character has no skeleton." % role)
		return

	var performance_player := AnimationPlayer.new()
	performance_player.name = "%sPerformance" % role.capitalize()
	character.add_child(performance_player)
	var library := AnimationLibrary.new()
	var motion_scenes: Array = MOTION_SCENES[role]
	for motion_index in motion_scenes.size():
		var motion_root := (motion_scenes[motion_index] as PackedScene).instantiate()
		var source_player := _find_animation_player(motion_root)
		var source_animation := _first_authored_animation(source_player)
		if source_animation != null:
			var authored_animation := _copy_packaged_tracks(source_animation, skeleton)
			authored_animation.loop_mode = Animation.LOOP_LINEAR
			library.add_animation("take_%02d" % (motion_index + 1), authored_animation)
		motion_root.free()
	performance_player.add_animation_library("band", library)
	if library.get_animation_list().is_empty():
		push_error("The packaged %s performance has no usable animation." % role)
		return
	var playback_speed := 1.0
	performance_player.play(&"band/take_01", 0.0, playback_speed)
	players.append(performance_player)
	performances.append({
		"player": performance_player,
		"clip_count": library.get_animation_list().size(),
		"clip_index": 0,
		"next_change": 16.0 * 60.0 / bpm,
		"speed": playback_speed,
	})

	var instrument := (INSTRUMENT_SCENES[role] as PackedScene).instantiate() as Node3D
	instrument.name = "%sInstrument" % role.capitalize()
	member.add_child(instrument)
	_apply_instrument_materials(instrument)
	var instrument_player := _find_animation_player(instrument)
	if instrument_player != null:
		for animation_name in instrument_player.get_animation_list():
			if animation_name != &"RESET":
				instrument_player.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR
				instrument_player.play(animation_name)
				players.append(instrument_player)
				break
	if role == "drums":
		_attach_hand_prop(skeleton, "LeftHanditem_Null", DRUM_STICK_SCENES[0])
		_attach_hand_prop(skeleton, "RightHanditem_Null", DRUM_STICK_SCENES[1])
	elif role == "guitar":
		_attach_hand_prop(skeleton, "RightHandItem_Null", GUITAR_PICK_SCENE)
	elif role == "bass":
		_attach_hand_prop(skeleton, "RightHanditem_Null", BASS_PICK_SCENE)

func _apply_appearance(character: Node, role: String) -> void:
	for candidate in character.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in mesh_instance.mesh.get_surface_count():
			var source_material := mesh_instance.mesh.surface_get_material(surface_index)
			if source_material is not StandardMaterial3D:
				continue
			var material_name := source_material.resource_name.to_lower()
			var base_texture := (source_material as StandardMaterial3D).albedo_texture
			if base_texture == null:
				continue
			var target_color: Color
			var strength := 0.0
			if "casual_40" in material_name:
				target_color = WARDROBE_COLORS[role]
				strength = 0.82
			elif "face" in material_name or "body" in material_name:
				target_color = SKIN_COLORS[role]
				strength = 0.74
			elif "hair" in material_name:
				target_color = HAIR_COLORS[role]
				strength = 0.86
			if strength <= 0.0:
				continue
			var shader := Shader.new()
			shader.code = COLOR_TEXTURE_SHADER
			var replacement := ShaderMaterial.new()
			replacement.shader = shader
			replacement.set_shader_parameter("base_texture", base_texture)
			replacement.set_shader_parameter("target_color", Vector3(target_color.r, target_color.g, target_color.b))
			replacement.set_shader_parameter("color_strength", strength)
			mesh_instance.set_surface_override_material(surface_index, replacement)

func _copy_packaged_tracks(source: Animation, target_skeleton: Skeleton3D) -> Animation:
	var result := Animation.new()
	result.length = source.length
	result.step = source.step
	for track_index in source.get_track_count():
		var track_path := source.track_get_path(track_index)
		if track_path.get_subname_count() != 1:
			continue
		var bone_name := StringName(track_path.get_subname(0))
		if target_skeleton.find_bone(bone_name) < 0:
			continue
		var track_type := source.track_get_type(track_index)
		if track_type not in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			continue
		source.copy_track(track_index, result)
	return result

func _attach_hand_prop(skeleton: Skeleton3D, bone_name: String, prop_scene: PackedScene) -> void:
	if skeleton.find_bone(bone_name) < 0:
		return
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone_name
	skeleton.add_child(attachment)
	var prop := prop_scene.instantiate() as Node3D
	attachment.add_child(prop)
	_apply_instrument_materials(prop)

func _apply_instrument_materials(root: Node) -> void:
	var texture_by_material := {
		"M_Guitar_01": "T02_Guitar01_c.png", "M_Guitar_02": "T02_Guitar02_c.png",
		"M_Base_01": "T02_Base01_c.png", "M_Base_02": "T02_Base02_c.png",
		"M_keyboard": "T02_keyboard_c.png", "M_Drum01": "T02_Drum01_c.png",
		"M_Drum02": "T02_Drum02_c.png", "M_Drum03": "T02_Drum03_c.png",
		"M_Drum04": "T02_Drum04_c.png", "M_Drum05": "T02_Drum05_c.png",
		"M_Pick": "T02_Pick_c.png",
	}
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in mesh_instance.mesh.get_surface_count():
			var source_material := mesh_instance.mesh.surface_get_material(surface_index)
			if source_material is not StandardMaterial3D:
				continue
			var texture_name := String(texture_by_material.get(source_material.resource_name, ""))
			if texture_name.is_empty():
				continue
			var material := (source_material as StandardMaterial3D).duplicate(true) as StandardMaterial3D
			material.albedo_texture = load("res://ThirdParty/MusicBandVol2/instruments/Textures/%s" % texture_name)
			material.roughness = 0.48
			material.metallic = 0.12
			mesh_instance.set_surface_override_material(surface_index, material)

func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var result := _find_skeleton(child)
		if result != null:
			return result
	return null

func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child in root.get_children():
		var result := _find_animation_player(child)
		if result != null:
			return result
	return null

func _first_authored_animation(player: AnimationPlayer) -> Animation:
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
