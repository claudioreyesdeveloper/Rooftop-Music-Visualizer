class_name MusicDirector
extends Node

signal analysis_started
signal analysis_completed(data: Dictionary)
signal analysis_failed(message: String)

const ANALYSIS_VERSION := 7
const SAMPLE_RATE := 4000
const FRAME_SIZE := 80
const TARGET_CURVE_STEP := 0.25
# Rounded analysis windows contain 13 * 80 samples, not 0.25 seconds.
const CURVE_FRAMES := int(round(TARGET_CURVE_STEP * SAMPLE_RATE / FRAME_SIZE))
const CURVE_STEP := float(CURVE_FRAMES * FRAME_SIZE) / SAMPLE_RATE

var _thread: Thread
var _raw_path := ""
var _cache_path := ""

func _ready() -> void:
	set_process(false)

func analyze(song_path: String) -> void:
	if is_busy():
		analysis_failed.emit("Music analysis is already running.")
		return
	var absolute_song_path := ProjectSettings.globalize_path(song_path)
	var cached := _load_cache(absolute_song_path)
	if not cached.is_empty():
		analysis_completed.emit(cached)
		return
	var analysis_dir := ProjectSettings.globalize_path("user://music_analysis")
	DirAccess.make_dir_recursive_absolute(analysis_dir)
	var identity := _song_identity(absolute_song_path)
	_raw_path = analysis_dir.path_join("analysis_%s.raw" % identity)
	_cache_path = analysis_dir.path_join("analysis_%s.json" % identity)
	_thread = Thread.new()
	var start_error := _thread.start(_analyze_in_thread.bind(absolute_song_path, _raw_path))
	if start_error != OK:
		_thread = null
		analysis_failed.emit("The local music analysis could not be started.")
		return
	analysis_started.emit()
	set_process(true)

func is_busy() -> bool:
	return _thread != null

func _process(_delta: float) -> void:
	if _thread == null or _thread.is_alive():
		return
	var result = _thread.wait_to_finish()
	_thread = null
	set_process(false)
	if not _raw_path.is_empty() and FileAccess.file_exists(_raw_path):
		DirAccess.remove_absolute(_raw_path)
	if not result is Dictionary or not bool(result.get("ok", false)):
		analysis_failed.emit(String(result.get("error", "The song could not be analyzed.")) if result is Dictionary else "The song could not be analyzed.")
		return
	var data: Dictionary = result.get("data", {})
	var cache_file := FileAccess.open(_cache_path, FileAccess.WRITE)
	if cache_file != null:
		cache_file.store_string(JSON.stringify(data))
		cache_file.close()
	analysis_completed.emit(data)

func _analyze_in_thread(song_path: String, raw_path: String) -> Dictionary:
	var ffmpeg := _find_ffmpeg()
	if ffmpeg.is_empty():
		return {"ok": false, "error": "FFmpeg is required for automatic music analysis."}
	var command_output: Array = []
	var exit_code := OS.execute(ffmpeg, PackedStringArray([
		"-hide_banner", "-loglevel", "error", "-y",
		"-i", song_path,
		"-vn", "-ac", "1", "-ar", str(SAMPLE_RATE),
		"-f", "s16le", raw_path,
	]), command_output, true)
	if exit_code != 0 or not FileAccess.file_exists(raw_path):
		return {"ok": false, "error": "The MP3 audio could not be prepared for analysis."}
	var audio_file := FileAccess.open(raw_path, FileAccess.READ)
	if audio_file == null:
		return {"ok": false, "error": "The prepared audio could not be read."}
	var total_samples := int(audio_file.get_length() / 2)
	var frame_count := int(ceil(float(total_samples) / float(FRAME_SIZE)))
	if frame_count < 2:
		audio_file.close()
		return {"ok": false, "error": "The selected song is too short to analyze."}
	var energy := PackedFloat32Array()
	var low_band := PackedFloat32Array()
	var mid_band := PackedFloat32Array()
	var high_band := PackedFloat32Array()
	energy.resize(frame_count)
	low_band.resize(frame_count)
	mid_band.resize(frame_count)
	high_band.resize(frame_count)
	var low_state := 0.0
	var mid_state := 0.0
	var low_alpha := 1.0 - exp(-TAU * 180.0 / float(SAMPLE_RATE))
	var mid_alpha := 1.0 - exp(-TAU * 1100.0 / float(SAMPLE_RATE))
	var max_energy := 0.000001
	var max_low := 0.000001
	var max_mid := 0.000001
	var max_high := 0.000001
	for frame_index in range(frame_count):
		var sum_energy := 0.0
		var sum_low := 0.0
		var sum_mid := 0.0
		var sum_high := 0.0
		var samples_in_frame := mini(FRAME_SIZE, total_samples - frame_index * FRAME_SIZE)
		for sample_index in range(samples_in_frame):
			var raw_sample := audio_file.get_16()
			if raw_sample > 32767:
				raw_sample -= 65536
			var sample := float(raw_sample) / 32768.0
			low_state += low_alpha * (sample - low_state)
			mid_state += mid_alpha * (sample - mid_state)
			var low_value := low_state
			var mid_value := mid_state - low_state
			var high_value := sample - mid_state
			sum_energy += absf(sample)
			sum_low += absf(low_value)
			sum_mid += absf(mid_value)
			sum_high += absf(high_value)
		var divisor := maxf(float(samples_in_frame), 1.0)
		energy[frame_index] = sum_energy / divisor
		low_band[frame_index] = sum_low / divisor
		mid_band[frame_index] = sum_mid / divisor
		high_band[frame_index] = sum_high / divisor
		max_energy = maxf(max_energy, energy[frame_index])
		max_low = maxf(max_low, low_band[frame_index])
		max_mid = maxf(max_mid, mid_band[frame_index])
		max_high = maxf(max_high, high_band[frame_index])
	audio_file.close()
	for frame_index in range(frame_count):
		energy[frame_index] = clampf(energy[frame_index] / max_energy, 0.0, 1.0)
		low_band[frame_index] = clampf(low_band[frame_index] / max_low, 0.0, 1.0)
		mid_band[frame_index] = clampf(mid_band[frame_index] / max_mid, 0.0, 1.0)
		high_band[frame_index] = clampf(high_band[frame_index] / max_high, 0.0, 1.0)
	var onsets := PackedFloat32Array()
	onsets.resize(frame_count)
	var rolling := energy[0]
	var max_onset := 0.000001
	for frame_index in range(1, frame_count):
		rolling = lerpf(rolling, energy[frame_index], 0.08)
		var energy_jump := maxf(energy[frame_index] - rolling, 0.0)
		var bass_jump := maxf(low_band[frame_index] - low_band[frame_index - 1], 0.0)
		onsets[frame_index] = energy_jump * 0.72 + bass_jump * 0.28
		max_onset = maxf(max_onset, onsets[frame_index])
	for frame_index in range(frame_count):
		onsets[frame_index] = clampf(onsets[frame_index] / max_onset, 0.0, 1.0)
	var frames_per_second := float(SAMPLE_RATE) / float(FRAME_SIZE)
	var tempo := _estimate_tempo(onsets, frames_per_second)
	var beat_interval := 60.0 / tempo
	var beat_lag := maxi(int(round(beat_interval * frames_per_second)), 1)
	var beat_offset_frame := 0
	var strongest_onset := -1.0
	for frame_index in range(mini(beat_lag * 2, frame_count)):
		if onsets[frame_index] > strongest_onset:
			strongest_onset = onsets[frame_index]
			beat_offset_frame = frame_index
	var curve_frames := CURVE_FRAMES
	var curve_count := int(ceil(float(frame_count) / float(curve_frames)))
	var curve_times: Array = []
	var energy_curve: Array = []
	var low_curve: Array = []
	var mid_curve: Array = []
	var high_curve: Array = []
	var onset_curve: Array = []
	var brightness_curve: Array = []
	var warmth_curve: Array = []
	for curve_index in range(curve_count):
		var start_frame := curve_index * curve_frames
		var end_frame := mini(start_frame + curve_frames, frame_count)
		curve_times.append(float(start_frame * FRAME_SIZE) / SAMPLE_RATE)
		var curve_energy := _average_range(energy, start_frame, end_frame)
		var curve_low := _average_range(low_band, start_frame, end_frame)
		var curve_mid := _average_range(mid_band, start_frame, end_frame)
		var curve_high := _average_range(high_band, start_frame, end_frame)
		var spectral_total := maxf(curve_low + curve_mid + curve_high, 0.000001)
		energy_curve.append(curve_energy)
		low_curve.append(curve_low)
		mid_curve.append(curve_mid)
		high_curve.append(curve_high)
		onset_curve.append(_maximum_range(onsets, start_frame, end_frame))
		brightness_curve.append(clampf((curve_high + curve_mid * 0.28) / spectral_total, 0.0, 1.0))
		warmth_curve.append(clampf((curve_low + curve_mid * 0.18) / spectral_total, 0.0, 1.0))
	var dynamics_curve: Array = []
	for curve_index in range(curve_count):
		var local_start := maxi(curve_index - 4, 0)
		var local_end := mini(curve_index + 5, curve_count)
		var local_average := _average_variant_range(energy_curve, local_start, local_end)
		var energy_delta := absf(float(energy_curve[curve_index]) - float(energy_curve[maxi(curve_index - 1, 0)]))
		dynamics_curve.append(clampf(absf(float(energy_curve[curve_index]) - local_average) * 1.7 + energy_delta * 1.4, 0.0, 1.0))
	var duration := float(total_samples) / float(SAMPLE_RATE)
	var accents := _detect_accents(onsets, frames_per_second, duration)
	var section_starts := _detect_sections(energy_curve, low_curve, mid_curve, duration)
	var sections: Array = []
	for section_index in range(section_starts.size()):
		var section_start := float(section_starts[section_index])
		var section_end := float(section_starts[section_index + 1]) if section_index + 1 < section_starts.size() else duration
		var curve_start := clampi(int(floor(section_start / CURVE_STEP)), 0, energy_curve.size() - 1)
		var curve_end := clampi(int(ceil(section_end / CURVE_STEP)), curve_start + 1, energy_curve.size())
		var section_energy := _average_variant_range(energy_curve, curve_start, curve_end)
		var section_low := _average_variant_range(low_curve, curve_start, curve_end)
		var section_mid := _average_variant_range(mid_curve, curve_start, curve_end)
		var section_high := _average_variant_range(high_curve, curve_start, curve_end)
		var section_brightness := _average_variant_range(brightness_curve, curve_start, curve_end)
		var section_warmth := _average_variant_range(warmth_curve, curve_start, curve_end)
		var section_dynamics := _average_variant_range(dynamics_curve, curve_start, curve_end)
		var section_label := _section_label(section_index, section_starts.size(), section_energy)
		sections.append({
			"start": section_start,
			"end": section_end,
			"energy": section_energy,
			"low": section_low,
			"mid": section_mid,
			"high": section_high,
			"brightness": section_brightness,
			"warmth": section_warmth,
			"dynamics": section_dynamics,
			"label": section_label,
		})
	return {
		"ok": true,
		"data": {
			"version": ANALYSIS_VERSION,
			"song_path": song_path,
			"file_size": _file_size(song_path),
			"modified": FileAccess.get_modified_time(song_path),
			"duration": duration,
			"bpm": tempo,
			"beat_interval": beat_interval,
			"beat_offset": float(beat_offset_frame) / frames_per_second,
			"curve_step": CURVE_STEP,
			"curve_times": curve_times,
			"energy": energy_curve,
			"low": low_curve,
			"mid": mid_curve,
			"high": high_curve,
			"onset": onset_curve,
			"brightness": brightness_curve,
			"warmth": warmth_curve,
			"dynamics": dynamics_curve,
			"accents": accents,
			"sections": sections,
		}
	}

func _detect_accents(onsets: PackedFloat32Array, frames_per_second: float, duration: float) -> Array:
	var accents: Array = []
	var minimum_gap_frames := maxi(int(round(frames_per_second * 0.18)), 1)
	var last_accent_frame := -minimum_gap_frames
	for frame_index in range(1, onsets.size() - 1):
		var strength := float(onsets[frame_index])
		if strength < 0.42 or strength < onsets[frame_index - 1] or strength < onsets[frame_index + 1]:
			continue
		if frame_index - last_accent_frame < minimum_gap_frames:
			if not accents.is_empty() and strength > float(accents[-1].get("strength", 0.0)):
				accents[-1] = {"time": float(frame_index) / frames_per_second, "strength": strength}
				last_accent_frame = frame_index
			continue
		var accent_time := float(frame_index) / frames_per_second
		if accent_time <= duration:
			accents.append({"time": accent_time, "strength": strength})
			last_accent_frame = frame_index
		if accents.size() >= 1024:
			break
	return accents

func _estimate_tempo(onsets: PackedFloat32Array, frames_per_second: float) -> float:
	var minimum_lag := maxi(int(floor(frames_per_second * 60.0 / 200.0)), 2)
	var maximum_lag := mini(int(ceil(frames_per_second * 60.0 / 50.0)), onsets.size() / 3)
	if maximum_lag <= minimum_lag:
		return 120.0
	var scores := PackedFloat32Array()
	scores.resize(maximum_lag + 2)
	var best_lag := minimum_lag
	var best_adjusted_score := -1.0
	for lag in range(minimum_lag, maximum_lag + 1):
		var score := _tempo_correlation(onsets, lag)
		scores[lag] = score
		var candidate_bpm := frames_per_second * 60.0 / float(lag)
		var tempo_preference := 1.0
		if candidate_bpm > 168.0:
			tempo_preference = 0.86
		elif candidate_bpm < 62.0:
			tempo_preference = 0.88
		var adjusted_score := score * tempo_preference
		if adjusted_score > best_adjusted_score:
			best_adjusted_score = adjusted_score
			best_lag = lag
	var best_bpm := frames_per_second * 60.0 / float(best_lag)
	# Strong backbeats often look like twice the real musical pulse. Prefer the
	# half-time grid when it remains well supported by the onset correlation.
	if best_bpm > 168.0 and best_lag * 2 <= maximum_lag:
		var half_time_lag := best_lag * 2
		if scores[half_time_lag] >= scores[best_lag] * 0.48:
			best_lag = half_time_lag
			best_bpm *= 0.5
	# Conversely, only promote a very slow grid when its double-time evidence is
	# decisively stronger. This keeps genuine ballads in the 60–80 BPM range.
	elif best_bpm < 62.0 and best_lag / 2 >= minimum_lag:
		var double_time_lag := int(round(float(best_lag) * 0.5))
		if scores[double_time_lag] > scores[best_lag] * 1.28:
			best_lag = double_time_lag
	if best_lag > minimum_lag and best_lag < maximum_lag:
		var left := float(scores[best_lag - 1])
		var center := float(scores[best_lag])
		var right := float(scores[best_lag + 1])
		var denominator := left - 2.0 * center + right
		if absf(denominator) > 0.000001:
			var offset := clampf(0.5 * (left - right) / denominator, -0.5, 0.5)
			best_bpm = frames_per_second * 60.0 / (float(best_lag) + offset)
		else:
			best_bpm = frames_per_second * 60.0 / float(best_lag)
	else:
		best_bpm = frames_per_second * 60.0 / float(best_lag)
	return snappedf(clampf(best_bpm, 50.0, 200.0), 0.1)

func _tempo_correlation(onsets: PackedFloat32Array, lag: int) -> float:
	var product_sum := 0.0
	var current_power := 0.0
	var delayed_power := 0.0
	for index in range(lag, onsets.size()):
		var current := float(onsets[index])
		var delayed := float(onsets[index - lag])
		product_sum += current * delayed
		current_power += current * current
		delayed_power += delayed * delayed
	var normalization := sqrt(maxf(current_power * delayed_power, 0.0000000001))
	return product_sum / normalization

func _detect_sections(energy_curve: Array, low_curve: Array, mid_curve: Array, duration: float) -> Array:
	var starts: Array = [0.0]
	var window := maxi(int(round(4.0 / CURVE_STEP)), 2)
	var last_start := 0.0
	var candidates: Array = []
	for index in range(window, energy_curve.size() - window):
		var time := float(index) * CURVE_STEP
		if time < 10.0 or duration - time < 10.0:
			continue
		var before_energy := _average_variant_range(energy_curve, index - window, index)
		var after_energy := _average_variant_range(energy_curve, index, index + window)
		var before_low := _average_variant_range(low_curve, index - window, index)
		var after_low := _average_variant_range(low_curve, index, index + window)
		var before_mid := _average_variant_range(mid_curve, index - window, index)
		var after_mid := _average_variant_range(mid_curve, index, index + window)
		var change := absf(after_energy - before_energy) + absf(after_low - before_low) * 0.45 + absf(after_mid - before_mid) * 0.25
		if change > 0.16:
			candidates.append({"time": time, "strength": change})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.strength) > float(b.strength))
	for candidate in candidates:
		var candidate_time := float(candidate.time)
		var clear := true
		for existing in starts:
			if absf(float(existing) - candidate_time) < 12.0:
				clear = false
				break
		if clear:
			starts.append(candidate_time)
			last_start = candidate_time
		if starts.size() >= 7:
			break
	if starts.size() < 4 and duration >= 48.0:
		for fraction in [0.25, 0.5, 0.75]:
			var fallback := duration * float(fraction)
			var clear := true
			for existing in starts:
				if absf(float(existing) - fallback) < 8.0:
					clear = false
					break
			if clear:
				starts.append(fallback)
	starts.sort()
	return starts

func _section_label(index: int, total: int, energy_value: float) -> String:
	if index == 0:
		return "INTRO"
	if index == total - 1:
		return "OUTRO"
	if energy_value >= 0.67:
		return "PEAK"
	if energy_value >= 0.46:
		return "LIFT"
	return "QUIET"

func _average_range(values: PackedFloat32Array, start: int, end: int) -> float:
	var total := 0.0
	var safe_end := mini(end, values.size())
	for index in range(maxi(start, 0), safe_end):
		total += values[index]
	return total / maxf(float(safe_end - maxi(start, 0)), 1.0)

func _maximum_range(values: PackedFloat32Array, start: int, end: int) -> float:
	var result := 0.0
	var safe_start := maxi(start, 0)
	var safe_end := mini(end, values.size())
	for index in range(safe_start, safe_end):
		result = maxf(result, values[index])
	return result

func _average_variant_range(values: Array, start: int, end: int) -> float:
	var total := 0.0
	var safe_start := maxi(start, 0)
	var safe_end := mini(end, values.size())
	for index in range(safe_start, safe_end):
		total += float(values[index])
	return total / maxf(float(safe_end - safe_start), 1.0)

func _load_cache(song_path: String) -> Dictionary:
	var identity := _song_identity(song_path)
	var cache_path := ProjectSettings.globalize_path("user://music_analysis").path_join("analysis_%s.json" % identity)
	if not FileAccess.file_exists(cache_path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(cache_path))
	if not parsed is Dictionary:
		return {}
	if int(parsed.get("version", 0)) != ANALYSIS_VERSION:
		return {}
	if int(parsed.get("file_size", -1)) != _file_size(song_path):
		return {}
	if int(parsed.get("modified", -1)) != FileAccess.get_modified_time(song_path):
		return {}
	return parsed

func _song_identity(song_path: String) -> String:
	return "%s_%s_%s" % [abs(song_path.hash()), _file_size(song_path), FileAccess.get_modified_time(song_path)]

func _file_size(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return -1
	var size := file.get_length()
	file.close()
	return size

func _find_ffmpeg() -> String:
	for candidate in ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"]:
		if FileAccess.file_exists(candidate):
			return candidate
	return ""

func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
