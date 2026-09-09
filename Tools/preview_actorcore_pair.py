"""Combine an ActorCore character and motion and render verification frames."""

import json
import math
import os
import sys

import bpy
from mathutils import Vector


def arguments():
    values = sys.argv[sys.argv.index("--") + 1 :]
    if len(values) != 5:
        raise SystemExit("Expected ACTOR_FBX MOTION_FBX TEXTURE_DIR OUTPUT_DIR REPORT_JSON")
    return [os.path.abspath(value) for value in values]


def import_fbx(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path, use_anim=True, automatic_bone_orientation=False)
    return [value for value in bpy.data.objects if value not in before]


def look_at(camera, point):
    direction = Vector(point) - camera.location
    camera.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def apply_actorcore_textures(meshes, texture_dir):
    resolved = []
    replacements = {
        "diffuse": "Diffuse.jpg",
        "normal": "Normal.jpg",
        "opacity": "Opacity.jpg",
        "roughness": "Roughness.jpg",
        "metallic": "Metallic.jpg",
        "ao": "AO.jpg",
        "glow": "Glow.jpg",
    }
    for mesh in meshes:
        for slot in mesh.material_slots:
            material = slot.material
            if not material or not material.use_nodes:
                continue
            for node in material.node_tree.nodes:
                if node.type != "TEX_IMAGE" or not node.image:
                    continue
                identity = (node.name + " " + node.label + " " + node.image.name + " " + node.image.filepath).lower()
                for token, filename in replacements.items():
                    if token not in identity:
                        continue
                    path = os.path.join(texture_dir, filename)
                    if os.path.exists(path):
                        node.image = bpy.data.images.load(path, check_existing=True)
                        resolved.append(path)
                    break
    return sorted(set(resolved))


def world_bounds(meshes):
    points = [
        value.matrix_world @ Vector(corner)
        for value in meshes
        for corner in value.bound_box
    ]
    minimum = Vector((min(point.x for point in points), min(point.y for point in points), min(point.z for point in points)))
    maximum = Vector((max(point.x for point in points), max(point.y for point in points), max(point.z for point in points)))
    return minimum, maximum


def add_area(name, location, energy, size, color):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = energy
    data.shape = "DISK"
    data.size = size
    data.color = color
    value = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(value)
    value.location = location
    return value


def main():
    actor_path, motion_path, texture_dir, output_dir, report_path = arguments()
    os.makedirs(output_dir, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    actor_objects = import_fbx(actor_path)
    actor_armature = next(value for value in actor_objects if value.type == "ARMATURE")
    actor_meshes = [value for value in actor_objects if value.type == "MESH"]
    actor_bones = {bone.name for bone in actor_armature.data.bones}

    motion_objects = import_fbx(motion_path)
    motion_armature = next(value for value in motion_objects if value.type == "ARMATURE")
    motion_bones = {bone.name for bone in motion_armature.data.bones}
    motion_action = motion_armature.animation_data.action
    if motion_action is None:
        raise RuntimeError("The motion FBX has no active action")

    root_renamed = False
    if (
        actor_bones - motion_bones == {"RL_BoneRoot"}
        and motion_bones - actor_bones == {"CC_Base_BoneRoot"}
    ):
        actor_armature.data.bones["RL_BoneRoot"].name = "CC_Base_BoneRoot"
        actor_bones = {bone.name for bone in actor_armature.data.bones}
        root_renamed = True

    actor_armature.animation_data_create()
    actor_armature.animation_data.action = motion_action
    for value in motion_objects:
        bpy.data.objects.remove(value, do_unlink=True)

    resolved_textures = apply_actorcore_textures(actor_meshes, texture_dir)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 720
    scene.render.resolution_y = 900
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    if scene.world is None:
        scene.world = bpy.data.worlds.new("Preview World")
    scene.world.color = (0.012, 0.016, 0.028)

    start = int(math.floor(motion_action.frame_range[0]))
    end = int(math.ceil(motion_action.frame_range[1]))
    scene.frame_start = start
    scene.frame_end = end
    sample_frames = [
        start + int((end - start) * fraction)
        for fraction in (0.18, 0.50, 0.82)
    ]

    scene.frame_set(sample_frames[1])
    minimum, maximum = world_bounds(actor_meshes)
    center = (minimum + maximum) * 0.5
    height = max(maximum.z - minimum.z, 0.1)

    bpy.ops.mesh.primitive_plane_add(size=height * 5.0, location=(center.x, center.y, minimum.z - height * 0.012))
    floor = bpy.context.object
    floor.name = "Preview Floor"
    floor_material = bpy.data.materials.new("Preview Floor Material")
    floor_material.diffuse_color = (0.025, 0.035, 0.06, 1.0)
    floor.data.materials.append(floor_material)

    camera_data = bpy.data.cameras.new("Preview Camera")
    camera = bpy.data.objects.new("Preview Camera", camera_data)
    bpy.context.collection.objects.link(camera)
    camera.location = (center.x, center.y - height * 2.65, minimum.z + height * 0.52)
    camera_data.lens = 58
    look_at(camera, (center.x, center.y, minimum.z + height * 0.50))
    scene.camera = camera

    key = add_area(
        "Key", (center.x - height * 0.75, center.y - height * 1.05, minimum.z + height * 1.45),
        1050, height * 0.9, (1.0, 0.78, 0.62),
    )
    fill = add_area(
        "Fill", (center.x + height * 0.9, center.y - height * 0.5, minimum.z + height * 0.9),
        800, height * 1.1, (0.42, 0.60, 1.0),
    )
    rim = add_area(
        "Rim", (center.x, center.y + height * 0.9, minimum.z + height * 1.35),
        1200, height * 0.75, (0.7, 0.42, 1.0),
    )
    for light in (key, fill, rim):
        look_at(light, center)

    outputs = []
    for index, frame in enumerate(sample_frames, start=1):
        scene.frame_set(frame)
        path = os.path.join(output_dir, f"actorcore_preview_{index}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        outputs.append(path)

    report = {
        "actor": actor_path,
        "motion": motion_path,
        "actor_bones": len(actor_bones),
        "motion_bones": len(motion_bones),
        "common_bones": len(actor_bones & motion_bones),
        "exact_bone_match": actor_bones == motion_bones,
        "root_renamed": root_renamed,
        "actor_only_bones": sorted(actor_bones - motion_bones),
        "motion_only_bones": sorted(motion_bones - actor_bones),
        "frames": [start, end],
        "resolved_textures": resolved_textures,
        "previews": outputs,
    }
    os.makedirs(os.path.dirname(report_path), exist_ok=True)
    with open(report_path, "w", encoding="utf-8") as output_file:
        json.dump(report, output_file, indent=2)
    print("ACTORCORE_PAIR_REPORT=" + report_path)
    print(json.dumps(report, sort_keys=True))


if __name__ == "__main__":
    main()
