# Local asset setup

The public repository excludes downloaded 3D characters, textures, and animation files. Do not commit those files unless you independently have redistribution rights.

## Runtime asset

The active visual scene loads this Godot-ready asset:

```text
ThirdParty/ActorCore/MusicAvatar.glb
```

It must contain:

- an `Idle` animation
- a `DanceGraceful` animation
- the character mesh and skeleton
- embedded base-colour, normal, metallic, and roughness textures
- facial blend shapes used by the beat-reactive performance system

## Rebuild it locally

`Tools/build_actorcore_avatar.py` creates the GLB in Blender from six arguments:

```text
ACTOR_FBX IDLE_FBX DANCE_FBX TEXTURE_DIR OUTPUT_GLB REPORT_JSON
```

Example Blender invocation:

```sh
blender --background --python Tools/build_actorcore_avatar.py -- \
  /path/to/actor.fbx \
  /path/to/idle.fbx \
  /path/to/dance.fbx \
  /path/to/actor/textures \
  ThirdParty/ActorCore/MusicAvatar.glb \
  work/actorcore_build_report.json
```

The texture directory must contain `Diffuse.jpg`, `Normal.jpg`, `Roughness.jpg`, and `Metallic.jpg`.

Use assets obtained under terms that allow your intended use. The MIT license in the repository applies only to the repository's original source code; it does not apply to locally supplied assets.

