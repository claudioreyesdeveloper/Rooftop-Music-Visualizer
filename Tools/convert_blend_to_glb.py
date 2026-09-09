"""Convert one locally owned Blender scene into a Godot-ready GLB."""

import os
import sys

import bpy


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("Expected INPUT_BLEND OUTPUT_GLB")
    source = os.path.abspath(sys.argv[1])
    destination = os.path.abspath(sys.argv[2])
    bpy.ops.wm.open_mainfile(filepath=source)
    os.makedirs(os.path.dirname(destination), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=destination,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
    )
    print(f"CONVERTED_GLTF={destination}")
    # Blender's pip module can crash while destroying legacy UI regions from old
    # .blend files on macOS. The export is fully flushed at this point, so skip
    # that unsafe library teardown.
    sys.stdout.flush()
    os._exit(0)


if __name__ == "__main__":
    main()
