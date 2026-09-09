# Rooftop Music Visualizer

A local macOS music visualizer built with Godot. It analyzes an MP3 and directs a cinematic 3D performance across ten genre worlds, with song-reactive lighting, cameras, motion, and facial animation.

## Why I created it

Most music visualizers show the same bars, waves, or particles regardless of what a song is trying to express. Music has mood, structure, tension, release, and its own sense of movement. I created Rooftop Music Visualizer because I wanted those qualities to shape the visual experience too.

The goal is to make each song feel like a small performance directed especially for that piece of music. Instead of forcing a character to pretend to play a specific instrument, the app translates the musical context into a coherent world: the performer, facial expression, lighting, movement, atmosphere, and camera direction all belong to the same experience.

I also wanted the process to remain private and practical. The song is analyzed and rendered locally on the Mac rather than uploaded to an online service.

## What the app does

1. Choose an MP3 from your Mac.
2. The Smart Director studies its tempo, energy, musical sections, and changes in intensity.
3. Let the app choose a visual world or select one of ten genre worlds yourself.
4. Preview a performance in which the avatar, expressions, lighting, environment, and cinematic cameras respond to the music.
5. Generate a finished MP4 at up to 4K resolution.

The visual direction combines authored animation loops with estimated musical cues. Simulated singing is optional and disabled initially; it is beat-driven mouth movement, not lyric or phoneme synchronization.

## Features

- Ten genre-specific procedural scenes
- Local MP3 analysis and BPM-aware direction
- Beat- and energy-reactive avatar expressions
- Cinematic camera sequencing
- Offline MP4 rendering at up to 4K
- Local processing: the selected song is not uploaded

## Requirements

- macOS
- [Godot Engine 4.7](https://godotengine.org/)
- [FFmpeg](https://ffmpeg.org/) with `ffprobe`
- Blender, only when rebuilding the local avatar asset

## Third-party assets

This public repository deliberately does **not** contain downloaded ActorCore, Mixamo, Music Band Pack Vol.2, venue, bridge, or shader assets. Those files retain their original licenses and are not covered by this repository's MIT license.

The current scene expects a locally generated file at:

```text
ThirdParty/ActorCore/MusicAvatar.glb
```

See [ThirdParty/README.md](ThirdParty/README.md) for the verified local asset workflow and expected inputs.

## Run locally

1. Install Godot 4.7 and FFmpeg.
2. Prepare `ThirdParty/ActorCore/MusicAvatar.glb` as described in the asset guide.
3. Open `project.godot` in Godot.
4. Run the project.

## Export for macOS

Use the included `macOS` export preset. The generated app is written to:

```text
outputs/Rooftop Music Visualizer.app
```

Generated apps, videos, caches, and local licensed assets are excluded from Git.

## License

The original source code in this repository is available under the [MIT License](LICENSE). Third-party assets are excluded and remain subject to their respective owners' terms.

## Iteration controls

- Start and End select the preview/export range in seconds; End 0 uses the song end. Start snaps to the nearest 30 fps frame. Segment export simulates the preceding timeline without rendering it, then trims the source audio to the same start.
- Composition offers the existing moving journey, full-body dancer, medium dancer, wide ensemble, and a held sequence. The sequence holds for 80% of each shot and eases through the remaining 20%. These are optional artistic choices; check framing in each venue.
- Camera travel, oscillation, audio zoom, reactive lights, glow, fog and shared sunlight have separate controls. Simulated singing does not affect body animation. Export disables the preview's 3D rendering and processing while preserving interface updates.
- Dance selectors assign imported clips to INTRO, QUIET, LIFT, PEAK and OUTRO. Auto uses the existing genre playlist. These section labels are heuristic estimates, not verified musical annotations.

The imported nine-clip inventory includes Idle, DanceGraceful and seven Mixamo dances. All play at native speed by default: clip duration does not establish recorded BPM. Advanced render-job `visual_controls.clip_timing` entries may specify `source_bpm` and an `evidence` string for a verified clip; the ratio then controls speed independently of audio energy. This does not supply foot-contact choreography or calibrated beat phase. `visual_controls.dance_sections` also accepts zero-based section-number keys, which take precedence over labels.

The band uses existing Music Band Pack Vol.2 character, prop and performance assets. Authored playing gestures do not reproduce the notes in an arbitrary MP3. The remaining procedural monitors, amplifiers, stages and skyline can be replaced when suitable authored assets are available.

Godot 4.7.1 Compatibility was tested on Apple M1. Its supported glow controls are retained; no Forward+-only volumetric fog or GI was added. The current project renders internally at 1920×1080 and FFmpeg resizes the output, so 4K is explicitly labeled upscaled and 720p is not claimed to reduce scene rendering cost. Offline frames are explicitly redrawn, including when the render window is hidden. Movie Maker's automatic-draw summary can report zero frames with this manual redraw path; verify the resulting file with FFprobe instead.

Local regression tools: `Tools/review_timing.gd` checks sample-derived analysis times, imported track targets and identical animation states for preview/continuous/segment timelines; it expects the existing `work/click_120.mp3` diagnostic fixture. `Tools/review_ui.gd` checks independent controls and preview suspension and takes a screenshot path after `--`. `Tools/review_export.gd` exports seconds 4–12 of that fixture and takes an MP4 destination after `--`.
