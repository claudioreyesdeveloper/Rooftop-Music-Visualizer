"""Build one Godot-ready GLB from an ActorCore actor and compatible motions."""

import json
import os
import sys

import bpy


def arguments():
    values = sys.argv[sys.argv.index("--") + 1 :]
    if len(values) != 6:
        raise SystemExit(
            "Expected ACTOR_FBX IDLE_FBX DANCE_FBX TEXTURE_DIR OUTPUT_GLB REPORT_JSON"
        )
    return [os.path.abspath(value) for value in values]


def import_fbx(path):
    before_objects = set(bpy.data.objects)
    before_actions = set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=path, use_anim=True, automatic_bone_orientation=False)
    objects = [value for value in bpy.data.objects if value not in before_objects]
    actions = [value for value in bpy.data.actions if value not in before_actions]
    return objects, actions


def motion_action(path):
    objects, actions = import_fbx(path)
    armature = next(value for value in objects if value.type == "ARMATURE")
    action = armature.animation_data.action if armature.animation_data else None
    if action is None and actions:
        action = actions[0]
    if action is None:
        raise RuntimeError("No animation action in %s" % path)
    action.use_fake_user = True
    for value in objects:
        bpy.data.objects.remove(value, do_unlink=True)
    return action


def image_texture(nodes, path, colorspace, label):
    image = bpy.data.images.load(path, check_existing=True)
    image.colorspace_settings.name = colorspace
    node = nodes.new("ShaderNodeTexImage")
    node.name = label
    node.label = label
    node.image = image
    return node


def build_clean_material(actor_meshes, texture_dir):
    assigned = {slot.material for mesh in actor_meshes for slot in mesh.material_slots if slot.material}
    if len(assigned) != 1 or any(not mesh.data.uv_layers.active for mesh in actor_meshes):
        raise RuntimeError("Atlas rebuild requires one verified source material and UVs; preserve multi-material actors separately.")
    texture_paths = {
        "diffuse": os.path.join(texture_dir, "Diffuse.jpg"),
        "normal": os.path.join(texture_dir, "Normal.jpg"),
        "roughness": os.path.join(texture_dir, "Roughness.jpg"),
        "metallic": os.path.join(texture_dir, "Metallic.jpg"),
    }
    missing = [path for path in texture_paths.values() if not os.path.isfile(path)]
    if missing:
        raise RuntimeError("Missing ActorCore material textures: %s" % missing)

    material = bpy.data.materials.new("MusicAvatarMaterial")
    material.use_nodes = True
    material.use_backface_culling = True
    material.diffuse_color = (1.0, 1.0, 1.0, 1.0)
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    nodes.clear()

    output = nodes.new("ShaderNodeOutputMaterial")
    output.location = (720.0, 0.0)
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.location = (400.0, 0.0)
    shader.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    shader.inputs["Metallic"].default_value = 0.0
    shader.inputs["Roughness"].default_value = 0.68
    if shader.inputs.get("Specular IOR Level") is not None:
        shader.inputs["Specular IOR Level"].default_value = 0.5
    links.new(shader.outputs["BSDF"], output.inputs["Surface"])

    diffuse = image_texture(nodes, texture_paths["diffuse"], "sRGB", "BaseColor")
    diffuse.location = (-620.0, 220.0)
    links.new(diffuse.outputs["Color"], shader.inputs["Base Color"])

    roughness = image_texture(nodes, texture_paths["roughness"], "Non-Color", "Roughness")
    roughness.location = (-620.0, -180.0)
    links.new(roughness.outputs["Color"], shader.inputs["Roughness"])

    metallic = image_texture(nodes, texture_paths["metallic"], "Non-Color", "Metallic")
    metallic.location = (-620.0, -380.0)
    links.new(metallic.outputs["Color"], shader.inputs["Metallic"])

    normal_texture = image_texture(nodes, texture_paths["normal"], "Non-Color", "Normal")
    normal_texture.location = (-620.0, -600.0)
    normal_map = nodes.new("ShaderNodeNormalMap")
    normal_map.location = (80.0, -520.0)
    normal_map.inputs["Strength"].default_value = 0.25
    links.new(normal_texture.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], shader.inputs["Normal"])

    # This actor has an all-white opacity map, but future atlas actors may not.
    opacity_path = os.path.join(texture_dir, "Opacity.jpg")
    if os.path.isfile(opacity_path):
        opacity = image_texture(nodes, opacity_path, "Non-Color", "Opacity")
        if min(list(opacity.image.pixels)[0::4]) < 0.999:
            links.new(opacity.outputs["Color"], shader.inputs["Alpha"])
            if hasattr(material, "surface_render_method"):
                material.surface_render_method = "DITHERED"
            elif hasattr(material, "blend_method"):
                material.blend_method = "HASHED"
        texture_paths["opacity"] = opacity_path

    for mesh in actor_meshes:
        mesh.data.materials.clear()
        mesh.data.materials.append(material)
    return material, texture_paths


def main():
    actor_path, idle_path, dance_path, texture_dir, output_path, report_path = arguments()
    os.makedirs(os.path.dirname(output_path), exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    actor_objects, original_actions = import_fbx(actor_path)
    actor_armature = next(value for value in actor_objects if value.type == "ARMATURE")
    actor_meshes = [value for value in actor_objects if value.type == "MESH"]
    clean_material, texture_paths = build_clean_material(actor_meshes, texture_dir)
    if actor_armature.data.bones.get("RL_BoneRoot") is not None:
        actor_armature.data.bones["RL_BoneRoot"].name = "CC_Base_BoneRoot"

    idle_action = motion_action(idle_path)
    idle_action.name = "Idle"
    dance_action = motion_action(dance_path)
    dance_action.name = "DanceGraceful"

    for action in original_actions:
        if action not in (idle_action, dance_action):
            bpy.data.actions.remove(action)

    actor_armature.animation_data_create()
    actor_armature.animation_data.action = idle_action

    for value in bpy.context.selected_objects:
        value.select_set(False)
    actor_armature.select_set(True)
    for mesh in actor_meshes:
        mesh.select_set(True)
    bpy.context.view_layer.objects.active = actor_armature

    bpy.ops.export_scene.gltf(
        filepath=output_path,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_nla_strips=False,
        export_force_sampling=True,
        export_skins=True,
        export_morph=True,
        export_morph_normal=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_cameras=False,
        export_lights=False,
    )

    report = {
        "output": output_path,
        "size": os.path.getsize(output_path),
        "actor_bones": len(actor_armature.data.bones),
        "meshes": [value.name for value in actor_meshes],
        "shape_keys": {
            value.name: len(value.data.shape_keys.key_blocks)
            for value in actor_meshes
            if value.data.shape_keys
        },
        "actions": {
            idle_action.name: list(idle_action.frame_range),
            dance_action.name: list(dance_action.frame_range),
        },
        "material": clean_material.name,
        "textures": texture_paths,
        "normal_strength": 0.25,
        "specular_ior_level": 0.5,
    }
    os.makedirs(os.path.dirname(report_path), exist_ok=True)
    with open(report_path, "w", encoding="utf-8") as output_file:
        json.dump(report, output_file, indent=2)
    print("ACTORCORE_BUILD_REPORT=" + report_path)
    print(json.dumps(report, sort_keys=True))


if __name__ == "__main__":
    main()
