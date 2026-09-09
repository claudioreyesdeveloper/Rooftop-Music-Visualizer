"""Inspect a musician asset inside Blender and emit a machine-readable report.

Run with:
  Blender --background --python Tools/validate_performance_asset.py -- ASSET REPORT.json
"""

import json
import os
import sys

import bpy


INSTRUMENT_TERMS = (
    "piano", "keyboard", "guitar", "violin", "cello", "bass", "bow",
    "drum", "cymbal", "snare", "kick", "flute", "sax", "trumpet",
)
HAND_TERMS = ("lefthand", "left_hand", "hand_l", "righthand", "right_hand", "hand_r")


def script_arguments():
    arguments = sys.argv
    if "--" not in arguments:
        raise SystemExit("Expected ASSET_PATH and REPORT_PATH after --")
    values = arguments[arguments.index("--") + 1 :]
    if len(values) != 2:
        raise SystemExit("Expected ASSET_PATH and REPORT_PATH after --")
    return os.path.abspath(values[0]), os.path.abspath(values[1])


def import_asset(path):
    extension = os.path.splitext(path)[1].lower()
    if extension == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path, use_anim=True, automatic_bone_orientation=False)
    elif extension in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif extension == ".blend":
        bpy.ops.wm.open_mainfile(filepath=path)
    else:
        raise RuntimeError("Unsupported asset type: %s" % extension)


def has_animation(object_value):
    animation_data = object_value.animation_data
    return bool(animation_data and (animation_data.action or animation_data.nla_tracks))


def missing_material_texture_paths(object_value):
    paths = []
    if object_value.type != "MESH":
        return paths
    for material_slot in object_value.material_slots:
        material = material_slot.material
        if not material or not material.use_nodes:
            continue
        for node in material.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image and not node.image.packed_file:
                path = bpy.path.abspath(node.image.filepath)
                if path and not os.path.exists(path):
                    paths.append(path)
    return paths


def main():
    asset_path, report_path = script_arguments()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import_asset(asset_path)

    objects = list(bpy.context.scene.objects)
    armatures = [value for value in objects if value.type == "ARMATURE"]
    meshes = [value for value in objects if value.type == "MESH"]
    skinned_meshes = [
        value for value in meshes
        if any(modifier.type == "ARMATURE" for modifier in value.modifiers)
    ]
    instrument_objects = [
        value for value in objects
        if any(term in value.name.lower() for term in INSTRUMENT_TERMS)
    ]
    missing_textures = sorted({
        path
        for value in meshes
        for path in missing_material_texture_paths(value)
    })
    action_names = sorted({action.name for action in bpy.data.actions})
    bone_names = sorted({
        bone.name
        for armature in armatures
        for bone in armature.data.bones
    })
    hand_bones = [
        name for name in bone_names
        if any(term in name.lower().replace("mixamorig:", "") for term in HAND_TERMS)
    ]
    shape_keys = {
        value.name: [key.name for key in value.data.shape_keys.key_blocks]
        for value in meshes
        if value.data.shape_keys
    }
    instrument_bindings = []
    for value in instrument_objects:
        instrument_bindings.append({
            "name": value.name,
            "type": value.type,
            "parent": value.parent.name if value.parent else "",
            "parent_type": value.parent_type,
            "parent_bone": value.parent_bone,
            "animated": has_animation(value),
        })

    report = {
        "asset": asset_path,
        "object_count": len(objects),
        "mesh_count": len(meshes),
        "armatures": [{"name": value.name, "bones": len(value.data.bones)} for value in armatures],
        "skinned_meshes": [value.name for value in skinned_meshes],
        "actions": action_names,
        "hand_bones": hand_bones,
        "shape_keys": shape_keys,
        "instruments": instrument_bindings,
        "missing_textures": missing_textures,
        "checks": {
            "has_armature": bool(armatures),
            "has_skinned_character": bool(skinned_meshes),
            "has_animation": bool(action_names) or any(has_animation(value) for value in objects),
            "has_instrument_geometry": bool(instrument_objects),
            "has_hand_bones": len(hand_bones) >= 2,
            "has_facial_blend_shapes": sum(len(names) for names in shape_keys.values()) >= 10,
            "textures_resolve": not missing_textures,
        },
    }
    os.makedirs(os.path.dirname(report_path), exist_ok=True)
    with open(report_path, "w", encoding="utf-8") as report_file:
        json.dump(report, report_file, indent=2)
    print("PERFORMANCE_ASSET_REPORT=" + report_path)
    print(json.dumps(report["checks"], sort_keys=True))


if __name__ == "__main__":
    main()
