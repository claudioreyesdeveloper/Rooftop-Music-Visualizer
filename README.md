# Rooftop Music Visualizer

A local macOS music visualizer built with Godot. It analyzes an MP3 and directs a cinematic 3D performance across ten genre worlds, with song-reactive lighting, cameras, motion, and facial animation.

## What the app does

1. You select an MP3 from your Mac.
2. The Smart Director analyzes its tempo, energy, musical sections, and changes in intensity locally.
3. The app selects—or lets you select—one of ten genre worlds.
4. The avatar, facial performance, lighting, environment, and cinematic cameras respond to the song.
5. The complete performance is rendered to an MP4 at up to 4K.

The avatar's singing is an expressive simulation driven by beat and energy. It is not word-for-word lyric lip-sync.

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
