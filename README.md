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

The result is not a generic animation placed behind a song. The visual direction evolves with the music. The avatar's singing is an expressive performance driven by beat and energy, rather than word-for-word lyric lip-sync.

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

This public repository deliberately does **not** contain downloaded ActorCore, Mixamo, bridge, or shader assets. Those files retain their original licenses and are not covered by this repository's MIT license.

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
