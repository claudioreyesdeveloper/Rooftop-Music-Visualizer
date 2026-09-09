"""Render a neutral preview of a GLB/GLTF/FBX asset in Blender."""

import math
import os
import sys

import bpy
from mathutils import Vector


def arguments():
    values = sys.argv[sys.argv.index("--") + 1 :]
    if len(values) != 2:
        raise SystemExit("Expected ASSET_PATH and OUTPUT_PNG after --")
    return os.path.abspath(values[0]), os.path.abspath(values[1])


def import_asset(path):
    extension = os.path.splitext(path)[1].lower()
    if extension == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path, use_anim=True)
    elif extension in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif extension == ".blend":
        bpy.ops.wm.open_mainfile(filepath=path)
    else:
        raise RuntimeError("Unsupported asset type: %s" % extension)


def look_at(object_value, target):
    object_value.rotation_euler = (target - object_value.location).to_track_quat("-Z", "Y").to_euler()


def main():
    asset_path, output_path = arguments()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import_asset(asset_path)
    meshes = [value for value in bpy.context.scene.objects if value.type == "MESH"]
    if not meshes:
        raise RuntimeError("Asset contains no mesh.")
    corners = [value.matrix_world @ Vector(corner) for value in meshes for corner in value.bound_box]
    minimum = Vector((min(c.x for c in corners), min(c.y for c in corners), min(c.z for c in corners)))
    maximum = Vector((max(c.x for c in corners), max(c.y for c in corners), max(c.z for c in corners)))
    center = (minimum + maximum) * 0.5
    extent = max((maximum - minimum).length, 0.5)

    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.018, 0.022, 0.035, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.28
    bpy.context.scene.world = world

    camera_data = bpy.data.cameras.new("PreviewCamera")
    camera = bpy.data.objects.new("PreviewCamera", camera_data)
    bpy.context.collection.objects.link(camera)
    camera.location = center + Vector((1.25, -1.75, 1.0)).normalized() * extent * 1.25
    camera.data.lens = 58
    look_at(camera, center)
    bpy.context.scene.camera = camera

    for name, energy, color, direction in (
        ("Key", 900.0, (1.0, 0.74, 0.5), Vector((-1.2, -1.4, 2.0))),
        ("Fill", 650.0, (0.35, 0.62, 1.0), Vector((1.6, 0.8, 1.0))),
        ("Rim", 800.0, (0.8, 0.4, 1.0), Vector((-0.8, 1.5, 1.5))),
    ):
        light_data = bpy.data.lights.new(name, type="AREA")
        light_data.energy = energy
        light_data.color = color
        light_data.shape = "DISK"
        light_data.size = extent * 0.8
        light = bpy.data.objects.new(name, light_data)
        bpy.context.collection.objects.link(light)
        light.location = center + direction.normalized() * extent
        look_at(light, center)

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 720
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.film_transparent = False
    scene.render.filepath = output_path
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print("ASSET_PREVIEW=" + output_path)


if __name__ == "__main__":
    main()
