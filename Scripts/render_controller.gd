class_name RenderController
extends Node

signal status_changed(message: String)
signal progress_changed(value: float, message: String)
signal completed(output_path: String)
signal failed(message: String)

var render_pid := -1
var avi_path := ""
var mp4_path := ""
var job_path := ""
var progress_path := ""
var ffmpeg_path := ""
var ffprobe_path := ""
var source_song_path := ""
var job_duration := 0.0
var job_start := 0.0
var render_started_ticks := 0
var render_last_progress_ticks := 0
var render_last_frame := -1
var output_width := 1920
var output_height := 1080
var output_crf := 18
var output_preset := "medium"
var output_audio_bitrate := "192k"
var conversion_thread: Thread
var _conversion_result: Dictionary = {}

func _init() -> void:
	set_process(false)

func start_job(song_path: String, bpm: float, title: String, output_path: String, genre: String = "hip_hop", analysis: Dictionary = {}, intensity: String = "balanced", camera_style: String = "cinematic", musicians: bool = true, resolution: String = "1080p", quality: String = "balanced", segment_start: float = 0.0, segment_end: float = 0.0, visual_controls: Dictionary = {}) -> void:
	if render_pid > 0 or (conversion_thread != null and conversion_thread.is_alive()):
		failed.emit("A video is already being generated.")
		return
	ffmpeg_path = _find_ffmpeg()
	if ffmpeg_path.is_empty():
		failed.emit("FFmpeg was not found. Install it with Homebrew and try again.")
		return
	ffprobe_path = _find_ffprobe(ffmpeg_path)
	if ffprobe_path.is_empty():
		failed.emit("FFprobe was not found beside FFmpeg or on the system PATH.")
		return
	source_song_path = song_path
	job_duration = _validated_analysis_duration(song_path, analysis)
	if job_duration <= 0.0:
		job_duration = _probe_audio_duration(song_path)
	if job_duration <= 0.0:
		failed.emit("The exact MP3 duration could not be read.")
		return
	job_start = snappedf(maxf(segment_start, 0.0), 1.0 / 30.0)
	var end := segment_end if segment_end > 0.0 else job_duration
	if job_start >= job_duration or end <= job_start or end > job_duration + 0.05:
		failed.emit("Segment %.3f–%.3f seconds is outside this song (%.3f seconds). Set End to 0 for the whole song." % [job_start, end, job_duration])
		return
	job_duration = minf(end, job_duration) - job_start
	_configure_output(resolution, quality)
	mp4_path = output_path
	if not mp4_path.to_lower().ends_with(".mp4"):
		mp4_path += ".mp4"
	avi_path = mp4_path.get_basename() + ".intermediate.avi"
	if FileAccess.file_exists(avi_path):
		var stale_cleanup_error := DirAccess.remove_absolute(avi_path)
		if stale_cleanup_error != OK:
			failed.emit("An older intermediate AVI could not be replaced. Close any app using it and try again.")
			return
	var jobs_dir := ProjectSettings.globalize_path("user://render_jobs")
	var mkdir_error := DirAccess.make_dir_recursive_absolute(jobs_dir)
	if mkdir_error != OK and mkdir_error != ERR_ALREADY_EXISTS:
		failed.emit("Could not create the local render workspace.")
		return
	job_path = jobs_dir.path_join("job_%d.json" % Time.get_ticks_msec())
	progress_path = jobs_dir.path_join("progress_%d.json" % Time.get_ticks_msec())
	var job := {
		"song_path": song_path,
		"bpm": bpm,
		"title": title,
		"genre": genre,
		"analysis": analysis,
		"intensity": intensity,
		"camera_style": camera_style,
		"musicians": musicians,
		"resolution": resolution,
		"quality": quality,
		"width": output_width,
		"height": output_height,
		"duration": job_duration,
		"segment_start": job_start,
		"visual_controls": visual_controls,
		"output_path": mp4_path,
		"avi_path": avi_path,
		"progress_path": progress_path,
	}
	var job_file := FileAccess.open(job_path, FileAccess.WRITE)
	if job_file == null:
		failed.emit("Could not create the local render job.")
		return
	job_file.store_string(JSON.stringify(job))
	job_file.close()

	var executable := OS.get_executable_path()
	var arguments := PackedStringArray()
	if OS.has_feature("editor"):
		arguments.append("--path")
		arguments.append(ProjectSettings.globalize_path("res://"))
	arguments.append("--windowed")
	arguments.append("--position")
	arguments.append("-32000,-32000")
	arguments.append("--write-movie")
	arguments.append(avi_path)
	arguments.append("--fixed-fps")
	arguments.append("30")
	arguments.append("--resolution")
	arguments.append("%dx%d" % [output_width, output_height])
	arguments.append("--")
	arguments.append("--render-job")
	arguments.append(job_path)
	render_pid = OS.create_process(executable, arguments, false)
	if render_pid <= 0:
		failed.emit("The offline render process could not be started.")
		return
	render_started_ticks = Time.get_ticks_msec()
	render_last_progress_ticks = render_started_ticks
	render_last_frame = -1
	progress_changed.emit(0.0, "Starting the %s Smart Director render…" % resolution.to_upper())
	set_process(true)

func is_busy() -> bool:
	return render_pid > 0 or (conversion_thread != null and conversion_thread.is_alive())

func cancel_job() -> void:
	if render_pid <= 0 or not OS.is_process_running(render_pid):
		return
	OS.kill(render_pid)
	render_pid = -1
	set_process(false)
	if FileAccess.file_exists(avi_path):
		DirAccess.remove_absolute(avi_path)
	if FileAccess.file_exists(job_path):
		DirAccess.remove_absolute(job_path)
	if FileAccess.file_exists(progress_path):
		DirAccess.remove_absolute(progress_path)
	failed.emit("Render cancelled. The incomplete temporary file was removed.")

func _process(_delta: float) -> void:
	if render_pid <= 0:
		return
	_report_render_progress()
	if OS.is_process_running(render_pid):
		if Time.get_ticks_msec() - render_last_progress_ticks > 300000:
			OS.kill(render_pid)
			render_pid = -1
			set_process(false)
			failed.emit("The renderer stopped advancing for five minutes, so it was safely stopped. Try again after closing other heavy apps.")
		return
	var exit_code := OS.get_process_exit_code(render_pid)
	render_pid = -1
	set_process(false)
	if exit_code != 0:
		failed.emit("Godot could not finish the movie render (exit code %d)." % exit_code)
		return
	if not FileAccess.file_exists(avi_path):
		failed.emit("The render process finished without producing an AVI file.")
		return
	var rendered_video_duration := _probe_video_duration(avi_path)
	if rendered_video_duration <= 0.0:
		failed.emit("The rendered AVI could not be verified. It was preserved for inspection.")
		return
	if rendered_video_duration + 0.08 < job_duration:
		failed.emit("The rendered video ended early at %.2f seconds instead of %.2f seconds. The AVI was preserved." % [rendered_video_duration, job_duration])
		return
	progress_changed.emit(92.0, "Rendering complete. Finalizing the MP4…")
	conversion_thread = Thread.new()
	var thread_error := conversion_thread.start(_convert_to_mp4.bind(avi_path, mp4_path, ffmpeg_path, source_song_path, job_duration, output_width, output_height, output_crf, output_preset, output_audio_bitrate, job_start))
	if thread_error != OK:
		failed.emit("The MP4 conversion could not be started.")

func _convert_to_mp4(source_avi: String, destination_mp4: String, converter: String, source_song: String, duration: float, width: int, height: int, crf: int, preset: String, audio_bitrate: String, start: float) -> void:
	var output: Array = []
	var arguments := PackedStringArray([
		"-y",
		"-i", source_avi,
		"-ss", "%.9f" % start,
		"-i", source_song,
		"-map", "0:v:0",
		"-map", "1:a:0",
		"-t", "%.6f" % duration,
		"-vf", "scale=%d:%d:flags=lanczos,unsharp=5:5:0.28:5:5:0.0,fps=30" % [width, height],
		"-c:v", "libx264",
		"-preset", preset,
		"-crf", str(crf),
		"-pix_fmt", "yuv420p",
		"-c:a", "aac",
		"-b:a", audio_bitrate,
		"-movflags", "+faststart",
		destination_mp4,
	])
	var exit_code := OS.execute(converter, arguments, output, true)
	_conversion_result = {"exit_code": exit_code, "output": "\n".join(output)}
	call_deferred("_finish_conversion")

func _configure_output(resolution: String, quality: String) -> void:
	match resolution.to_lower():
		"720p":
			output_width = 1280
			output_height = 720
		"4k":
			output_width = 3840
			output_height = 2160
		_:
			output_width = 1920
			output_height = 1080
	match quality.to_lower():
		"compact":
			output_crf = 22
			output_preset = "fast"
			output_audio_bitrate = "160k"
		"high":
			output_crf = 14
			output_preset = "slow"
			output_audio_bitrate = "256k"
		_:
			output_crf = 17
			output_preset = "medium"
			output_audio_bitrate = "192k"

func _finish_conversion() -> void:
	if conversion_thread != null:
		conversion_thread.wait_to_finish()
		conversion_thread = null
	var exit_code := int(_conversion_result.get("exit_code", -1))
	if exit_code != 0 or not FileAccess.file_exists(mp4_path):
		var details := String(_conversion_result.get("output", "Unknown FFmpeg error"))
		failed.emit("MP4 conversion failed. The AVI was preserved.\n\n%s" % details)
		return
	DirAccess.remove_absolute(avi_path)
	if not job_path.is_empty():
		DirAccess.remove_absolute(job_path)
	if not progress_path.is_empty() and FileAccess.file_exists(progress_path):
		DirAccess.remove_absolute(progress_path)
	progress_changed.emit(100.0, "Video complete.")
	completed.emit(mp4_path)

func _report_render_progress() -> void:
	if progress_path.is_empty() or not FileAccess.file_exists(progress_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(progress_path)) != OK:
		return
	var parsed = json.data
	if not parsed is Dictionary:
		return
	var frame := int(parsed.get("frame", 0))
	var total := maxi(int(parsed.get("total", 1)), 1)
	if frame == render_last_frame:
		return
	render_last_frame = frame
	render_last_progress_ticks = Time.get_ticks_msec()
	var fraction := clampf(float(frame) / float(total), 0.0, 1.0)
	var message := "Rendering video… %d%%" % int(round(fraction * 100.0))
	var elapsed_seconds := float(Time.get_ticks_msec() - render_started_ticks) / 1000.0
	if frame >= 30 and elapsed_seconds > 0.0:
		var frames_per_second := float(frame) / elapsed_seconds
		if frames_per_second > 0.01:
			var remaining_seconds := float(total - frame) / frames_per_second
			message += "  •  about %s remaining" % _format_eta(remaining_seconds)
	progress_changed.emit(fraction * 90.0, message)

func _format_eta(seconds: float) -> String:
	var rounded := maxi(int(round(seconds)), 0)
	if rounded < 60:
		return "%d sec" % rounded
	var minutes := rounded / 60
	var remainder := rounded % 60
	return "%d min %02d sec" % [minutes, remainder]

func _find_ffmpeg() -> String:
	for candidate in ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]:
		if FileAccess.file_exists(candidate):
			return candidate
	var output: Array = []
	if OS.execute("/usr/bin/which", PackedStringArray(["ffmpeg"]), output, true) == 0 and not output.is_empty():
		var discovered := String(output[0]).strip_edges()
		if FileAccess.file_exists(discovered):
			return discovered
	return ""

func _find_ffprobe(converter: String) -> String:
	var sibling := converter.get_base_dir().path_join("ffprobe")
	if FileAccess.file_exists(sibling):
		return sibling
	for candidate in ["/opt/homebrew/bin/ffprobe", "/usr/local/bin/ffprobe"]:
		if FileAccess.file_exists(candidate):
			return candidate
	var output: Array = []
	if OS.execute("/usr/bin/which", PackedStringArray(["ffprobe"]), output, true) == 0 and not output.is_empty():
		var discovered := String(output[0]).strip_edges()
		if FileAccess.file_exists(discovered):
			return discovered
	return ""

func _validated_analysis_duration(song_path: String, analysis: Dictionary) -> float:
	# Analysis measures decoded PCM samples; MP3 container estimates can disagree.
	# Only reuse measurements for the exact, unchanged source file.
	if String(analysis.get("song_path", "")) != ProjectSettings.globalize_path(song_path):
		return -1.0
	if int(analysis.get("modified", -1)) != FileAccess.get_modified_time(song_path):
		return -1.0
	var source := FileAccess.open(song_path, FileAccess.READ)
	if source == null or int(analysis.get("file_size", -1)) != source.get_length():
		return -1.0
	return float(analysis.get("duration", -1.0))

func _probe_audio_duration(path: String) -> float:
	return _probe_duration(PackedStringArray([
		"-v", "error",
		"-show_entries", "format=duration",
		"-of", "default=noprint_wrappers=1:nokey=1",
		path,
	]))

func _probe_video_duration(path: String) -> float:
	return _probe_duration(PackedStringArray([
		"-v", "error",
		"-select_streams", "v:0",
		"-show_entries", "stream=duration",
		"-of", "default=noprint_wrappers=1:nokey=1",
		path,
	]))

func _probe_duration(arguments: PackedStringArray) -> float:
	var output: Array = []
	if OS.execute(ffprobe_path, arguments, output, true) != 0 or output.is_empty():
		return -1.0
	var raw := "\n".join(output).strip_edges().get_slice("\n", 0)
	if not raw.is_valid_float():
		return -1.0
	return raw.to_float()

func _exit_tree() -> void:
	if render_pid > 0 and OS.is_process_running(render_pid):
		OS.kill(render_pid)
		render_pid = -1
	if conversion_thread != null and conversion_thread.is_started():
		conversion_thread.wait_to_finish()
