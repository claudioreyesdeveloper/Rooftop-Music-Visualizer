extends Node

const VisualSceneScript := preload("res://Scripts/rooftop_scene.gd")
const RenderControllerScript := preload("res://Scripts/render_controller.gd")
const MusicDirectorScript := preload("res://Scripts/music_director.gd")

const COLOR_PANEL := Color(0.025, 0.018, 0.06, 0.93)
const COLOR_PANEL_SOFT := Color(0.075, 0.045, 0.12, 0.9)
const COLOR_TEXT := Color("#fff6fc")
const COLOR_MUTED := Color("#b9aabd")
const COLOR_ACCENT := Color("#ff58c7")
const COLOR_ACCENT_ALT := Color("#54e7ff")
const COLOR_ACCENT_DARK := Color("#742454")
const GENRE_KEYS := ["hip_hop", "electronic", "pop", "latin", "ballad", "jazz", "acoustic", "classical", "lofi", "rock"]
const GENRE_NAMES := ["Hip-Hop", "Electronic", "Pop", "Latin", "Ballad", "Jazz", "Acoustic", "Classical", "Lo-fi / Ambient", "Rock"]
const GENRE_CAPTIONS := [
	"SUNSET ROOFTOP  /  EXPRESSIVE MUSIC AVATAR",
	"LASER TUNNEL  /  HIGH-ENERGY MOTION",
	"COLOR STUDIO  /  EXPRESSIVE MOTION",
	"SUNSET PLAZA  /  WARM RHYTHMIC MOTION",
	"CANDLELIT THEATRE  /  GENTLE STAGE PRESENCE",
	"MIDNIGHT CLUB  /  RELAXED STAGE PRESENCE",
	"COFFEEHOUSE  /  INTIMATE STAGE PRESENCE",
	"RECITAL HALL  /  RESTRAINED STAGE PRESENCE",
	"RAINY STUDIO  /  QUIET STAGE PRESENCE",
	"INDUSTRIAL STAGE  /  HIGH-ENERGY MOTION",
]
const GENRE_COLORS := [
	Color("#dc4cbf"), Color("#2fd7ef"), Color("#ff6ba6"), Color("#ff814a"),
	Color("#d58865"), Color("#3fabc1"), Color("#c67a38"), Color("#d6c08e"),
	Color("#3a8ca8"), Color("#db3139"),
]

var visual_scene: Node3D
var audio_player: AudioStreamPlayer
var render_controller: Node
var music_director: Node
var music_analysis: Dictionary = {}
var analysis_ready := false
var selected_song_path := ""
var render_instance := false
var render_started := false
var render_duration := 0.0
var render_frame_count := 0
var render_target_frames := 0
var render_progress_path := ""

var song_value_label: Label
var genre_picker_button: Button
var genre_popup: PopupPanel
var bpm_input: LineEdit
var title_input: LineEdit
var intensity_selector: OptionButton
var camera_selector: OptionButton
var resolution_selector: OptionButton
var quality_selector: OptionButton
var musicians_toggle: CheckButton
var reveal_toggle: CheckButton
var preview_button: Button
var generate_button: Button
var progress_bar: ProgressBar
var status_label: Label
var open_dialog: FileDialog
var save_dialog: FileDialog
var scene_caption: Label
var selected_genre := "hip_hop"
var visual_controls: Dictionary = {}
var control_widgets: Dictionary = {}
var segment_start_input: SpinBox
var segment_end_input: SpinBox
var preview_time := 0.0
var preview_latency := 0.0
var preview_end := 0.0
var render_start := 0.0

func _ready() -> void:
	visual_scene = VisualSceneScript.new()
	visual_scene.name = "RooftopVisualScene"
	add_child(visual_scene)
	audio_player = AudioStreamPlayer.new()
	audio_player.name = "SongAudio"
	add_child(audio_player)
	var render_job := _render_job_argument()
	if not render_job.is_empty():
		render_instance = true
		_start_render_instance(render_job)
		return
	_build_interface()
	render_controller = RenderControllerScript.new()
	render_controller.name = "RenderController"
	add_child(render_controller)
	render_controller.status_changed.connect(_set_status)
	render_controller.progress_changed.connect(_on_render_progress)
	render_controller.completed.connect(_on_render_completed)
	render_controller.failed.connect(_on_render_failed)
	music_director = MusicDirectorScript.new()
	music_director.name = "SmartMusicDirector"
	add_child(music_director)
	music_director.analysis_started.connect(_on_analysis_started)
	music_director.analysis_completed.connect(_on_analysis_completed)
	music_director.analysis_failed.connect(_on_analysis_failed)
	audio_player.finished.connect(_on_preview_finished)

func _render_job_argument() -> String:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--render-job")
	if index >= 0 and index + 1 < args.size():
		return args[index + 1]
	return ""

func _process(_delta: float) -> void:
	if render_instance and render_started:
		visual_scene.set_playback_time(render_start + float(render_frame_count) / 30.0)
		call_deferred("_draw_render_frame")
		return
	if not render_instance and audio_player != null and audio_player.playing and visual_scene != null:
		var audible := audio_player.get_playback_position() + AudioServer.get_time_since_last_mix() - preview_latency
		preview_time = maxf(preview_time, audible)
		visual_scene.sync_playback_time(preview_time)
		if preview_end > 0.0 and preview_time >= preview_end:
			audio_player.stop()
			_on_preview_finished()

func _start_render_instance(path: String) -> void:
	if not FileAccess.file_exists(path):
		push_error("Render job does not exist: %s" % path)
		get_tree().quit(2)
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("Render job is not valid JSON.")
		get_tree().quit(2)
		return
	var song_path := String(parsed.get("song_path", ""))
	if not FileAccess.file_exists(song_path):
		push_error("Selected MP3 does not exist: %s" % song_path)
		get_tree().quit(2)
		return
	var stream := AudioStreamMP3.load_from_file(song_path)
	if stream == null:
		push_error("Selected file could not be decoded as MP3.")
		get_tree().quit(2)
		return
	var parsed_analysis: Dictionary = parsed.get("analysis", {})
	visual_scene.set_music_analysis(parsed_analysis)
	var manual_bpm := float(parsed.get("bpm", 0.0))
	visual_scene.set_bpm(manual_bpm if manual_bpm > 0.0 else float(parsed_analysis.get("bpm", 0.0)))
	visual_scene.set_song_title(String(parsed.get("title", "")))
	visual_scene.set_visual_intensity(String(parsed.get("intensity", "balanced")))
	visual_scene.set_camera_style(String(parsed.get("camera_style", "cinematic")))
	visual_scene.set_musicians_enabled(bool(parsed.get("musicians", true)))
	visual_scene.set_genre(String(parsed.get("genre", "hip_hop")))
	visual_scene.set_visual_controls(parsed.get("visual_controls", {}))
	visual_scene.set_offline_rendering(true)
	visual_scene.reset_motion()
	render_duration = float(parsed.get("duration", stream.get_length()))
	if render_duration <= 0.0:
		render_duration = stream.get_length()
	render_start = float(parsed.get("segment_start", 0.0))
	visual_scene.set_playback_time(render_start)
	render_frame_count = 0
	render_target_frames = int(ceil(render_duration * 30.0))
	render_progress_path = String(parsed.get("progress_path", ""))
	# Offline rendering is intentionally silent. Playing the MP3 here would advance
	# in real time while Movie Maker can render slower than real time, producing
	# repeated frames. The original MP3 is muxed into the final MP4 afterward.
	audio_player.stream = null
	RenderingServer.render_loop_enabled = false
	render_started = true
	_write_render_progress()
	print("RENDER_STARTED mp3_length=%.3f target=%.3f frames=%d bpm=%.2f genre=%s animation=%s" % [stream.get_length(), render_duration, render_target_frames, float(parsed.get("bpm", 0.0)), String(parsed.get("genre", "hip_hop")), visual_scene.dancer_animation_name])

func _draw_render_frame() -> void:
	# MovieWriter still captures each fixed step when macOS occludes the window.
	# Force a fresh viewport image after deferred skeleton updates.
	RenderingServer.force_draw(false, 1.0 / 30.0)
	_finish_render_frame()

func _finish_render_frame() -> void:
	if not render_instance or not render_started:
		return
	render_frame_count += 1
	if render_frame_count % 10 == 0 or render_frame_count >= render_target_frames:
		_write_render_progress()
	if render_frame_count >= render_target_frames:
		render_started = false
		print("RENDER_TARGET_REACHED frames=%d target=%d duration=%.3f" % [render_frame_count, render_target_frames, render_duration])
		get_tree().quit()
		return

func _write_render_progress() -> void:
	if render_progress_path.is_empty():
		return
	var temporary_path := render_progress_path + ".tmp"
	var progress_file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if progress_file == null:
		return
	progress_file.store_string(JSON.stringify({
		"frame": render_frame_count,
		"total": render_target_frames,
		"updated": Time.get_unix_time_from_system(),
	}))
	progress_file.close()
	if FileAccess.file_exists(render_progress_path):
		DirAccess.remove_absolute(render_progress_path)
	DirAccess.rename_absolute(temporary_path, render_progress_path)

func _build_interface() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "ApplicationUI"
	canvas.layer = 10
	add_child(canvas)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(root)

	var left_shade := ColorRect.new()
	left_shade.color = Color(0.04, 0.01, 0.07, 0.36)
	left_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(left_shade)

	var brand := _make_label("GENRE WORLDS / LIVE VISUAL", 18, COLOR_ACCENT_ALT)
	brand.position = Vector2(72.0, 48.0)
	brand.size = Vector2(260.0, 32.0)
	brand.add_theme_constant_override("outline_size", 4)
	brand.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.04, 0.7))
	root.add_child(brand)

	var format_badge := _make_label("SMART DIRECTOR  •  UP TO 4K  •  LOCAL", 15, COLOR_MUTED)
	format_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	format_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	format_badge.position = Vector2(-430.0, 48.0)
	format_badge.size = Vector2(355.0, 30.0)
	root.add_child(format_badge)

	var panel := PanelContainer.new()
	panel.position = Vector2(72.0, 92.0)
	panel.size = Vector2(620.0, 900.0)
	panel.add_theme_stylebox_override("panel", _panel_style(COLOR_PANEL, 24, Color(1.0, 0.28, 0.72, 0.34)))
	root.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(540, 650)
	var outer := VBoxContainer.new()
	margin.add_child(outer)
	outer.add_child(scroll)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)

	column.add_child(_make_label("MUSIC VISUALIZER  /  10 GENRE WORLDS", 14, COLOR_ACCENT))
	var heading := _make_label("Turn one song into\na complete dance video.", 36, COLOR_TEXT)
	heading.custom_minimum_size.y = 94.0
	column.add_child(heading)
	heading.text = "Turn one song into\na cinematic music video."
	var description := _make_label("A lead dancer and four musicians use authored animation loops. Lighting and camera cues follow the music; instrumental notes are not transcribed.", 16, COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.y = 48.0
	column.add_child(description)
	var feature_badge := _make_label("10 WORLDS   •   DIVERSE LIVE BAND   •   CINEMATIC CAMERAS", 12, COLOR_ACCENT_ALT)
	feature_badge.custom_minimum_size.y = 22.0
	column.add_child(feature_badge)

	column.add_child(_field_label("SONG"))
	var song_row := HBoxContainer.new()
	song_row.add_theme_constant_override("separation", 12)
	column.add_child(song_row)
	var select_button := _make_button("Select MP3", false)
	select_button.custom_minimum_size = Vector2(144.0, 54.0)
	select_button.pressed.connect(_on_select_song_pressed)
	song_row.add_child(select_button)
	song_value_label = _make_label("No song selected", 16, COLOR_MUTED)
	song_value_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	song_value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	song_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	song_row.add_child(song_value_label)

	var settings_row := HBoxContainer.new()
	settings_row.add_theme_constant_override("separation", 12)
	column.add_child(settings_row)
	var genre_column := VBoxContainer.new()
	genre_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	genre_column.add_theme_constant_override("separation", 5)
	genre_column.add_child(_field_label("GENRE WORLD"))
	genre_picker_button = _make_button("Hip-Hop  •  DANCE", false)
	genre_picker_button.pressed.connect(_on_genre_picker_pressed)
	genre_column.add_child(genre_picker_button)
	settings_row.add_child(genre_column)
	var bpm_column := VBoxContainer.new()
	bpm_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bpm_column.add_theme_constant_override("separation", 5)
	bpm_column.add_child(_field_label("MUSIC SYNC"))
	bpm_input = _make_input("Auto BPM")
	bpm_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	bpm_column.add_child(bpm_input)
	settings_row.add_child(bpm_column)

	var director_row := HBoxContainer.new()
	director_row.add_theme_constant_override("separation", 10)
	column.add_child(director_row)
	intensity_selector = _make_labeled_select(director_row, "VISUAL INTENSITY", ["Subtle", "Balanced", "Powerful"], 1)
	camera_selector = _make_labeled_select(director_row, "CAMERA", ["Calm", "Cinematic", "Energetic"], 1)
	intensity_selector.item_selected.connect(_on_director_setting_changed)
	camera_selector.item_selected.connect(_on_director_setting_changed)

	var option_row := HBoxContainer.new()
	option_row.add_theme_constant_override("separation", 10)
	column.add_child(option_row)
	resolution_selector = _make_labeled_select(option_row, "RESOLUTION", ["720p", "1080p", "4K Upscaled"], 1)
	resolution_selector.tooltip_text = "The scene is rendered at the project viewport size (currently 1080p), then resized for the selected output."
	quality_selector = _make_labeled_select(option_row, "QUALITY", ["Compact", "Balanced", "High"], 1)
	musicians_toggle = CheckButton.new()
	musicians_toggle.text = "Dancer + live band"
	musicians_toggle.button_pressed = true
	musicians_toggle.tooltip_text = "Show the life-size dancer and four animated musicians."
	musicians_toggle.add_theme_font_size_override("font_size", 14)
	musicians_toggle.toggled.connect(_on_musicians_toggled)
	option_row.add_child(musicians_toggle)

	column.add_child(_field_label("TITLE  /  OPTIONAL"))
	title_input = _make_input("Shown subtly in the finished video")
	title_input.text_changed.connect(_on_title_changed)
	column.add_child(title_input)
	reveal_toggle = CheckButton.new()
	reveal_toggle.text = "Reveal finished video in Finder"
	reveal_toggle.button_pressed = true
	reveal_toggle.add_theme_font_size_override("font_size", 13)
	column.add_child(reveal_toggle)
	_build_visual_controls(column)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	actions.custom_minimum_size.y = 62.0
	outer.add_child(actions)
	preview_button = _make_button("Preview", false)
	preview_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_button.pressed.connect(_on_preview_pressed)
	actions.add_child(preview_button)
	generate_button = _make_button("Generate Video", true)
	generate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	generate_button.pressed.connect(_on_generate_pressed)
	actions.add_child(generate_button)

	progress_bar = ProgressBar.new()
	progress_bar.visible = false
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size.y = 7.0
	progress_bar.add_theme_stylebox_override("background", _panel_style(Color(0.05, 0.17, 0.18, 0.8), 4, Color.TRANSPARENT))
	progress_bar.add_theme_stylebox_override("fill", _panel_style(COLOR_ACCENT, 4, Color.TRANSPARENT))
	outer.add_child(progress_bar)
	status_label = _make_label("Ready. Everything stays on this Mac.", 15, COLOR_MUTED)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size.y = 42.0
	outer.add_child(status_label)

	scene_caption = _make_label(GENRE_CAPTIONS[0], 14, Color(0.95, 0.76, 0.92, 0.9))
	scene_caption.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	scene_caption.position = Vector2(-515.0, -78.0)
	scene_caption.size = Vector2(440.0, 28.0)
	scene_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(scene_caption)

	open_dialog = FileDialog.new()
	open_dialog.title = "Select an MP3"
	open_dialog.access = FileDialog.ACCESS_FILESYSTEM
	open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	open_dialog.filters = PackedStringArray(["*.mp3 ; MP3 audio"])
	open_dialog.use_native_dialog = true
	open_dialog.file_selected.connect(_on_song_selected)
	root.add_child(open_dialog)
	save_dialog = FileDialog.new()
	save_dialog.title = "Save the finished MP4"
	save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	save_dialog.filters = PackedStringArray(["*.mp4 ; MPEG-4 video"])
	save_dialog.use_native_dialog = true
	save_dialog.file_selected.connect(_on_output_selected)
	root.add_child(save_dialog)
	_build_genre_picker(root)

func _build_visual_controls(column: VBoxContainer) -> void:
	column.add_child(_field_label("SEGMENT / SECONDS (END 0 = WHOLE SONG)"))
	var segment_row := HBoxContainer.new()
	column.add_child(segment_row)
	for label_text in ["Start", "End"]:
		segment_row.add_child(_make_label(label_text, 14, COLOR_MUTED))
		var field := SpinBox.new()
		field.min_value = 0.0
		field.max_value = 86400.0
		field.step = 0.1
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment_row.add_child(field)
		if label_text == "Start": segment_start_input = field
		else: segment_end_input = field
	var shot_row := HBoxContainer.new()
	column.add_child(shot_row)
	var shots := _make_labeled_select(shot_row, "COMPOSITION", ["Moving journey", "Full body", "Medium dancer", "Wide ensemble", "Held sequence"], 0)
	control_widgets["composition"] = shots
	shots.item_selected.connect(func(index: int):
		visual_controls["composition"] = ["journey", "full_body", "medium", "ensemble", "held_sequence"][index]
		visual_scene.set_visual_controls(visual_controls))
	for item in [["camera_travel", "Camera travel / transitions", true], ["simulated_singing", "Simulated singing (not lip sync)", false]]:
		var toggle := CheckButton.new()
		toggle.text = item[1]
		toggle.button_pressed = item[2]
		column.add_child(toggle)
		control_widgets[item[0]] = toggle
		toggle.toggled.connect(func(value: bool):
			visual_controls[item[0]] = value
			visual_scene.set_visual_controls(visual_controls))
	for item in [["camera_oscillation", "Camera oscillation", 1.0], ["camera_fov_reactivity", "Audio zoom", 1.0], ["lighting_reactivity", "Reactive lights", 1.0], ["glow", "Glow", 1.0], ["fog", "Fog", 1.0], ["shared_illumination", "Shared sun / reduced face fill", 0.0]]:
		var row := HBoxContainer.new()
		column.add_child(row)
		row.add_child(_make_label(item[1], 14, COLOR_MUTED))
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0 if item[0] == "shared_illumination" else 2.0
		slider.step = 0.05
		slider.value = item[2]
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slider)
		control_widgets[item[0]] = slider
		slider.value_changed.connect(func(value: float):
			visual_controls[item[0]] = value
			visual_scene.set_visual_controls(visual_controls))

	column.add_child(_field_label("DANCE CLIPS BY SECTION / AUTO = GENRE PLAYLIST"))
	for section_label in ["INTRO", "QUIET", "LIFT", "PEAK", "OUTRO"]:
		var row := HBoxContainer.new()
		column.add_child(row)
		var names: Array = ["Auto"]
		for clip in visual_scene.dancer_player.get_animation_list(): names.append(String(clip))
		var select := _make_labeled_select(row, section_label, names, 0)
		control_widgets["dance_" + section_label] = select
		select.item_selected.connect(func(index: int):
			var assignments: Dictionary = visual_controls.get("dance_sections", {})
			assignments[section_label] = "" if index == 0 else names[index]
			visual_controls["dance_sections"] = assignments
			visual_scene.set_visual_controls(visual_controls))

func _segment_range() -> Vector2:
	var duration := audio_player.stream.get_length() if audio_player.stream != null else 0.0
	var start := snappedf(segment_start_input.value, 1.0 / 30.0)
	var end := segment_end_input.value if segment_end_input.value > 0.0 else duration
	if start >= duration or end <= start or end > duration + 0.05:
		_set_status("Choose a segment within the song, with end after start.")
		return Vector2(-1.0, -1.0)
	return Vector2(start, minf(end, duration))

func _build_genre_picker(root: Control) -> void:
	genre_popup = PopupPanel.new()
	genre_popup.name = "GenreWorldGallery"
	genre_popup.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.018, 0.06, 0.985), 24, Color(0.32, 0.8, 0.92, 0.55)))
	root.add_child(genre_popup)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	genre_popup.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	column.add_child(_make_label("CHOOSE A GENRE WORLD", 25, COLOR_TEXT))
	column.add_child(_make_label("Active performances", 14, COLOR_ACCENT))
	var dance_grid := GridContainer.new()
	dance_grid.columns = 2
	dance_grid.add_theme_constant_override("h_separation", 12)
	dance_grid.add_theme_constant_override("v_separation", 12)
	column.add_child(dance_grid)
	for index in range(4):
		dance_grid.add_child(_make_genre_card(index))
	column.add_child(_make_label("Subtle performances and atmosphere", 14, COLOR_ACCENT_ALT))
	var atmosphere_grid := GridContainer.new()
	atmosphere_grid.columns = 2
	atmosphere_grid.add_theme_constant_override("h_separation", 12)
	atmosphere_grid.add_theme_constant_override("v_separation", 12)
	column.add_child(atmosphere_grid)
	for index in range(4, GENRE_KEYS.size()):
		atmosphere_grid.add_child(_make_genre_card(index))
	var close_button := _make_button("Close", false)
	close_button.pressed.connect(genre_popup.hide)
	column.add_child(close_button)

func _make_genre_card(index: int) -> Button:
	var button := Button.new()
	var category := "ACTIVE PERFORMANCE" if index < 4 or index == 9 else "SUBTLE PERFORMANCE"
	button.text = "%s\n%s  •  %s" % [GENRE_NAMES[index], category, GENRE_CAPTIONS[index].get_slice("  /  ", 0)]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(376.0, 68.0)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_stylebox_override("normal", _panel_style(GENRE_COLORS[index].darkened(0.72), 14, GENRE_COLORS[index]))
	button.add_theme_stylebox_override("hover", _panel_style(GENRE_COLORS[index].darkened(0.52), 14, COLOR_TEXT))
	button.pressed.connect(_on_genre_card_pressed.bind(index))
	return button

func _on_genre_picker_pressed() -> void:
	genre_popup.popup_centered(Vector2i(820, 680))

func _on_genre_card_pressed(index: int) -> void:
	genre_popup.hide()
	_on_genre_selected(index)

func _on_director_setting_changed(_index: int) -> void:
	_apply_director_settings()

func _on_musicians_toggled(enabled: bool) -> void:
	visual_scene.set_musicians_enabled(enabled)
	_set_status("Dancer and live band enabled." if enabled else "Atmosphere-only mode enabled.")

func _apply_director_settings() -> void:
	var intensity_values := ["subtle", "balanced", "powerful"]
	var camera_values := ["calm", "cinematic", "energetic"]
	visual_scene.set_visual_intensity(String(intensity_values[intensity_selector.selected]))
	visual_scene.set_camera_style(String(camera_values[camera_selector.selected]))
	visual_scene.set_musicians_enabled(musicians_toggle.button_pressed)
	visual_scene.set_visual_controls(visual_controls)

func _on_analysis_started() -> void:
	analysis_ready = false
	preview_button.disabled = true
	generate_button.disabled = true
	_set_status("Smart Director is listening to the song…")

func _on_analysis_completed(data: Dictionary) -> void:
	music_analysis = data
	analysis_ready = true
	visual_scene.set_music_analysis(music_analysis)
	preview_button.disabled = false
	generate_button.disabled = false
	var detected_bpm := float(data.get("bpm", 0.0))
	var sections: Array = data.get("sections", [])
	var accents: Array = data.get("accents", [])
	bpm_input.placeholder_text = "Auto: %.1f BPM" % detected_bpm
	_set_status("Smart Director ready  •  %.1f BPM  •  %d sections  •  %d accents" % [detected_bpm, sections.size(), accents.size()])

func _on_analysis_failed(message: String) -> void:
	music_analysis = {}
	analysis_ready = true
	preview_button.disabled = false
	generate_button.disabled = false
	_set_status("%s Manual BPM remains available." % message)

func _on_select_song_pressed() -> void:
	open_dialog.popup_centered_ratio(0.75)

func _on_song_selected(path: String) -> void:
	if not path.to_lower().ends_with(".mp3"):
		_set_status("Please choose an MP3 file.")
		return
	var stream := AudioStreamMP3.load_from_file(path)
	if stream == null:
		_set_status("That file could not be decoded as MP3.")
		return
	selected_song_path = path
	audio_player.stream = stream
	song_value_label.text = path.get_file()
	if title_input.text.strip_edges().is_empty():
		title_input.text = path.get_file().get_basename()
		visual_scene.set_song_title(title_input.text)
	music_analysis = {}
	analysis_ready = false
	music_director.analyze(path)

func _on_genre_selected(index: int) -> void:
	if index < 0 or index >= GENRE_KEYS.size():
		return
	selected_genre = String(GENRE_KEYS[index])
	visual_scene.set_genre(selected_genre)
	if genre_picker_button != null:
		genre_picker_button.text = "%s  •  %s" % [GENRE_NAMES[index], "ACTIVE" if index < 4 or index == 9 else "SUBTLE"]
	if scene_caption != null:
		scene_caption.text = String(GENRE_CAPTIONS[index])
	if selected_genre in ["hip_hop", "electronic", "pop", "latin", "rock"]:
		_set_status("%s ready with the expressive avatar performance." % String(GENRE_NAMES[index]))
	else:
		_set_status("%s ready with a restrained avatar performance." % String(GENRE_NAMES[index]))

func _on_preview_pressed() -> void:
	if selected_song_path.is_empty():
		_set_status("Select an MP3 before starting the preview.")
		return
	if audio_player.playing:
		audio_player.stop()
		preview_button.text = "Preview"
		_set_status("Preview stopped.")
		return
	var bpm_value := _validated_bpm()
	if bpm_value < 0.0:
		return
	visual_scene.set_music_analysis(music_analysis)
	visual_scene.set_bpm(bpm_value if bpm_value > 0.0 else float(music_analysis.get("bpm", 0.0)))
	_apply_director_settings()
	visual_scene.set_genre(selected_genre)
	visual_scene.set_song_title(title_input.text)
	var segment := _segment_range()
	if segment.x < 0.0:
		return
	visual_scene.playback_driven = true
	visual_scene.reset_motion()
	visual_scene.set_playback_time(segment.x)
	preview_latency = AudioServer.get_output_latency()
	preview_time = segment.x
	preview_end = segment.y
	audio_player.play(segment.x)
	preview_button.text = "Stop Preview"
	var sync_bpm := bpm_value if bpm_value > 0.0 else float(music_analysis.get("bpm", 0.0))
	_set_status("Smart preview  •  %.1f BPM  •  %s camera" % [sync_bpm, camera_selector.get_item_text(camera_selector.selected)])

func _on_preview_finished() -> void:
	if preview_button != null:
		preview_button.text = "Preview"
	_set_status("Preview finished.")

func _on_generate_pressed() -> void:
	if render_controller != null and render_controller.is_busy():
		_set_status("Stopping the current render…")
		render_controller.cancel_job()
		return
	if selected_song_path.is_empty():
		_set_status("Select an MP3 before generating a video.")
		return
	if music_director != null and music_director.is_busy():
		_set_status("Please wait a moment for Smart Director analysis to finish.")
		return
	if _validated_bpm() < 0.0:
		return
	var base_name := title_input.text.strip_edges()
	if base_name.is_empty():
		base_name = selected_song_path.get_file().get_basename()
	save_dialog.current_file = _safe_filename(base_name) + ".mp4"
	save_dialog.popup_centered_ratio(0.75)

func _on_output_selected(path: String) -> void:
	var segment := _segment_range()
	if segment.x < 0.0:
		return
	var bpm_value := _validated_bpm()
	if bpm_value < 0.0:
		return
	if audio_player.playing:
		audio_player.stop()
		preview_button.text = "Preview"
	_set_busy(true)
	var intensity_values := ["subtle", "balanced", "powerful"]
	var camera_values := ["calm", "cinematic", "energetic"]
	var resolution_values := ["720p", "1080p", "4k"]
	var quality_values := ["compact", "balanced", "high"]
	render_controller.start_job(
		selected_song_path,
		bpm_value,
		title_input.text.strip_edges(),
		path,
		selected_genre,
		music_analysis,
		String(intensity_values[intensity_selector.selected]),
		String(camera_values[camera_selector.selected]),
		musicians_toggle.button_pressed,
		String(resolution_values[resolution_selector.selected]),
		String(quality_values[quality_selector.selected]),
		segment.x, segment_end_input.value, visual_controls
	)

func _on_render_completed(path: String) -> void:
	_set_busy(false)
	_set_status("Finished: %s" % path)
	if reveal_toggle.button_pressed:
		OS.shell_show_in_file_manager(path, true)

func _on_render_progress(value: float, message: String) -> void:
	if progress_bar != null:
		progress_bar.value = clampf(value, 0.0, 100.0)
	_set_status(message)

func _on_render_failed(message: String) -> void:
	_set_busy(false)
	_set_status(message)

func _on_title_changed(value: String) -> void:
	visual_scene.set_song_title(value)

func _validated_bpm() -> float:
	var raw := bpm_input.text.strip_edges()
	if raw.is_empty():
		return 0.0
	if not raw.is_valid_float():
		_set_status("BPM must be a number, or left blank.")
		return -1.0
	var value := raw.to_float()
	if value < 20.0 or value > 400.0:
		_set_status("Enter a BPM between 20 and 400, or leave it blank.")
		return -1.0
	return value

func _set_busy(value: bool) -> void:
	visual_scene.process_mode = Node.PROCESS_MODE_DISABLED if value else Node.PROCESS_MODE_INHERIT
	get_viewport().disable_3d = value
	segment_start_input.editable = not value
	segment_end_input.editable = not value
	for widget in control_widgets.values():
		if widget is BaseButton: widget.disabled = value
		elif widget is Slider: widget.editable = not value
	preview_button.disabled = value
	generate_button.disabled = false
	generate_button.text = "Cancel Render" if value else "Generate Video"
	bpm_input.editable = not value
	title_input.editable = not value
	genre_picker_button.disabled = value
	intensity_selector.disabled = value
	camera_selector.disabled = value
	resolution_selector.disabled = value
	quality_selector.disabled = value
	musicians_toggle.disabled = value
	progress_bar.visible = value
	if value:
		progress_bar.value = 0.0

func _set_status(message: String) -> void:
	if status_label != null:
		status_label.text = message
	print("STATUS ", message)

func _format_duration(seconds: float) -> String:
	var total := int(round(seconds))
	return "%d:%02d" % [total / 60, total % 60]

func _safe_filename(value: String) -> String:
	var output := value
	for character in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]:
		output = output.replace(character, "-")
	return output.strip_edges()

func _make_label(text_value: String, size_value: int, color_value: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size_value)
	label.add_theme_color_override("font_color", color_value)
	return label

func _field_label(text_value: String) -> Label:
	var label := _make_label(text_value, 13, COLOR_MUTED)
	label.custom_minimum_size.y = 24.0
	return label

func _make_input(placeholder: String) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = placeholder
	input.custom_minimum_size.y = 54.0
	input.add_theme_font_size_override("font_size", 17)
	input.add_theme_color_override("font_color", COLOR_TEXT)
	input.add_theme_color_override("font_placeholder_color", Color(0.68, 0.57, 0.7, 0.78))
	input.add_theme_stylebox_override("normal", _panel_style(COLOR_PANEL_SOFT, 12, Color(0.55, 0.25, 0.58, 0.45)))
	input.add_theme_stylebox_override("focus", _panel_style(Color(0.12, 0.045, 0.15, 0.96), 12, COLOR_ACCENT))
	return input

func _make_select() -> OptionButton:
	var select := OptionButton.new()
	select.custom_minimum_size.y = 54.0
	select.add_theme_font_size_override("font_size", 16)
	select.add_theme_color_override("font_color", COLOR_TEXT)
	select.add_theme_color_override("font_hover_color", Color.WHITE)
	select.add_theme_stylebox_override("normal", _panel_style(COLOR_PANEL_SOFT, 12, Color(0.55, 0.25, 0.58, 0.45)))
	select.add_theme_stylebox_override("hover", _panel_style(Color(0.13, 0.07, 0.18, 0.97), 12, COLOR_ACCENT_ALT))
	select.add_theme_stylebox_override("pressed", _panel_style(Color(0.12, 0.045, 0.15, 0.96), 12, COLOR_ACCENT))
	select.add_theme_stylebox_override("disabled", _panel_style(Color(0.1, 0.2, 0.21, 0.72), 12, Color.TRANSPARENT))
	return select

func _make_labeled_select(parent: HBoxContainer, label_text: String, items: Array, selected_index: int) -> OptionButton:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	column.add_child(_field_label(label_text))
	var select := _make_select()
	select.custom_minimum_size.y = 48.0
	for item in items:
		select.add_item(String(item))
	select.select(clampi(selected_index, 0, items.size() - 1))
	column.add_child(select)
	parent.add_child(column)
	return select

func _make_button(text_value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size.y = 54.0
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color("#25051b") if primary else Color("#fff2fc"))
	button.add_theme_color_override("font_hover_color", Color("#170210") if primary else Color.WHITE)
	var normal_color := COLOR_ACCENT if primary else COLOR_PANEL_SOFT
	var hover_color := Color("#ff85d7") if primary else Color(0.13, 0.07, 0.18, 0.97)
	button.add_theme_stylebox_override("normal", _panel_style(normal_color, 12, COLOR_ACCENT_DARK if primary else Color(0.55, 0.25, 0.58, 0.45)))
	button.add_theme_stylebox_override("hover", _panel_style(hover_color, 12, COLOR_ACCENT_ALT))
	button.add_theme_stylebox_override("pressed", _panel_style(COLOR_ACCENT_DARK, 12, COLOR_ACCENT))
	button.add_theme_stylebox_override("disabled", _panel_style(Color(0.1, 0.2, 0.21, 0.72), 12, Color.TRANSPARENT))
	return button

func _panel_style(color_value: Color, radius: int, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color_value
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.border_color = border_color
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style
