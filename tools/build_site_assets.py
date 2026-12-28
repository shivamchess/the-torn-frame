"""Blender 4.0 headless builder for Investigation Site 04 (Old Banyan Lane) 3D GLB assets."""
import math
import os
import bpy
import bmesh

TEX_DIR = "/home/antigravity/the_torn_frame/assets/textures"
OUT_DIR = "/home/antigravity/the_torn_frame/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img(name: str):
    return bpy.data.images.load(os.path.join(TEX_DIR, name), check_existing=True)


def make_pbr_mat(name: str, base_color=(0.5, 0.5, 0.5, 1.0), metallic=0.0, roughness=0.68,
                 albedo_tex=None, normal_tex=None, rough_tex=None, emission=None,
                 emission_strength=0.0, uv_scale=1.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    vec_out = None
    if uv_scale != 1.0:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale, uv_scale, 1.0)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        vec_out = mp.outputs["Vector"]

    if albedo_tex:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = load_img(albedo_tex)
        if vec_out:
            nt.links.new(vec_out, tex.inputs["Vector"])
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    if rough_tex:
        rtex = nt.nodes.new("ShaderNodeTexImage")
        rtex.image = load_img(rough_tex)
        rtex.image.colorspace_settings.name = "Non-Color"
        if vec_out:
            nt.links.new(vec_out, rtex.inputs["Vector"])
        nt.links.new(rtex.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_tex:
        ntex = nt.nodes.new("ShaderNodeTexImage")
        ntex.image = load_img(normal_tex)
        ntex.image.colorspace_settings.name = "Non-Color"
        if vec_out:
            nt.links.new(vec_out, ntex.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.85
        nt.links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, bevel=0.008, uv_tile=1.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = min(bevel, min(size) * 0.25)
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier="Bevel")
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv_layer].uv = (co.x * uv_tile, co.y * uv_tile)
            elif ax >= ay:
                loop[uv_layer].uv = (co.y * uv_tile, co.z * uv_tile)
            else:
                loop[uv_layer].uv = (co.x * uv_tile, co.z * uv_tile)
    bm.to_mesh(obj.data)
    bm.free()
    if mat:
        obj.data.materials.append(mat)
    return obj


def add_cyl(name, radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), verts=18, mat=None, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def add_plane_uv(name, w, h, loc=(0, 0, 0), rot=(0, 0, 0), mat=None):
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (w, h, 1.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if mat:
        obj.data.materials.append(mat)
    return obj


def export_glb(filename: str):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"Exported {filename} ({os.path.getsize(path)//1024} KB)")


def build_wooden_crate():
    clear_scene()
    wood = make_pbr_mat("CrateWood", albedo_tex="crate_wood_albedo.png",
                        normal_tex="crate_wood_normal.png", rough_tex="crate_wood_rough.png")
    iron = make_pbr_mat("CornerIron", base_color=(0.14, 0.12, 0.11, 1.0), metallic=0.8, roughness=0.58)
    s = 0.86
    # Inner box
    add_box("Core", (s - 0.06, s - 0.06, s - 0.06), (0, 0, s / 2), mat=wood, bevel=0.004, uv_tile=1.2)
    # 12 edge frame battens
    t = 0.075
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"Post_{sx}_{sy}", (t, t, s), (sx * (s / 2 - t / 2), sy * (s / 2 - t / 2), s / 2), mat=wood, bevel=0.005)
    for sz in (t / 2, s - t / 2):
        for sx in (-1, 1):
            add_box(f"RailX_{sx}_{sz}", (t, s, t), (sx * (s / 2 - t / 2), 0, sz), mat=wood, bevel=0.005)
        for sy in (-1, 1):
            add_box(f"RailY_{sy}_{sz}", (s, t, t), (0, sy * (s / 2 - t / 2), sz), mat=wood, bevel=0.005)
    # Diagonal bracing on two sides
    for sy in (-1, 1):
        add_box(f"DiagY_{sy}", (s * 0.92, 0.025, 0.065), (0, sy * (s / 2 - 0.015), s / 2),
                rot=(0, 0.78 * sy, 0), mat=wood, bevel=0.004)
    # Metal corner brackets
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(f"Cap_{sx}_{sy}", (0.09, 0.09, 0.03), (sx * (s / 2 - 0.03), sy * (s / 2 - 0.03), s - 0.012),
                    mat=iron, bevel=0.003)
    export_glb("wooden_crate.glb")


def build_street_lamp():
    clear_scene()
    iron = make_pbr_mat("CastIron", base_color=(0.08, 0.09, 0.10, 1.0), metallic=0.82, roughness=0.44)
    glass = make_pbr_mat("AmberGlass", base_color=(1.0, 0.78, 0.36, 1.0), roughness=0.18,
                         emission=(1.0, 0.68, 0.25), emission_strength=6.5)
    add_cyl("BasePlinth", 0.24, 0.26, (0, 0, 0.13), mat=iron, r2=0.19, verts=8)
    add_cyl("BaseCollar", 0.17, 0.50, (0, 0, 0.51), mat=iron, r2=0.10, verts=12)
    add_cyl("Pole", 0.078, 3.30, (0, 0, 2.38), mat=iron, r2=0.052, verts=16)
    add_cyl("Neck", 0.092, 0.10, (0, 0, 4.02), mat=iron, verts=16)
    # Bracket arm reaching toward -Y (courtyard center)
    add_box("ArmHoriz", (0.07, 0.92, 0.07), (0, -0.46, 3.92), mat=iron, bevel=0.01)
    add_box("ArmStrut", (0.04, 0.64, 0.04), (0, -0.26, 3.72), rot=(0.64, 0, 0), mat=iron, bevel=0.006)
    # Heritage lantern housing
    add_cyl("LanternCap", 0.26, 0.14, (0, -0.88, 3.84), mat=iron, r2=0.06, verts=6)
    add_cyl("LanternGlass", 0.15, 0.28, (0, -0.88, 3.63), mat=glass, r2=0.18, verts=6)
    add_cyl("LanternBot", 0.16, 0.06, (0, -0.88, 3.47), mat=iron, r2=0.08, verts=6)
    export_glb("street_lamp.glb")


def build_barricade():
    clear_scene()
    wood = make_pbr_mat("BarrWood", albedo_tex="crate_wood_albedo.png", rough_tex="crate_wood_rough.png")
    tape = make_pbr_mat("BarrTape", albedo_tex="caution_tape.png", roughness=0.45)
    metal = make_pbr_mat("BarrSteel", base_color=(0.18, 0.18, 0.20, 1.0), metallic=0.78, roughness=0.48)
    for sx in (-0.65, 0.65):
        add_box(f"LegF_{sx}", (0.05, 0.05, 0.98), (sx, -0.18, 0.48), rot=(-0.22, 0, 0), mat=metal, bevel=0.005)
        add_box(f"LegB_{sx}", (0.05, 0.05, 0.98), (sx, 0.18, 0.48), rot=(0.22, 0, 0), mat=metal, bevel=0.005)
        add_box(f"Cross_{sx}", (0.04, 0.34, 0.05), (sx, 0, 0.38), mat=metal, bevel=0.004)
    add_box("TopBoard", (1.68, 0.045, 0.18), (0, -0.05, 0.78), mat=wood, bevel=0.006)
    add_box("LowBoard", (1.68, 0.04, 0.14), (0, -0.08, 0.50), mat=wood, bevel=0.005)
    # Caution tape face strip on front (-Y)
    add_plane_uv("TapeStrip", 1.66, 0.12, (0, -0.076, 0.78), rot=(math.pi / 2, 0, 0), mat=tape)
    export_glb("barricade.glb")


def build_evidence_markers():
    for num in ("01", "02", "03"):
        clear_scene()
        mat = make_pbr_mat(f"Marker_{num}", albedo_tex=f"evidence_marker_{num}.png", roughness=0.38)
        yellow = make_pbr_mat("MarkerYellow", base_color=(0.86, 0.68, 0.12, 1.0), roughness=0.38)
        # Tent A-frame folded card
        add_plane_uv("Front", 0.16, 0.20, (0, -0.052, 0.092), rot=(math.pi / 2 - 0.46, 0, 0), mat=mat)
        add_plane_uv("Back", 0.16, 0.20, (0, 0.052, 0.092), rot=(math.pi / 2 + 0.46, 0, math.pi), mat=mat)
        add_cyl("Ridge", 0.005, 0.16, (0, 0, 0.181), rot=(0, math.pi / 2, 0), mat=yellow, verts=8)
        export_glb(f"evidence_marker_{num}.glb")


def build_vintage_sedan():
    clear_scene()
    paint = make_pbr_mat("SedanPaint", base_color=(0.07, 0.10, 0.14, 1.0), metallic=0.65, roughness=0.22)
    chrome = make_pbr_mat("SedanChrome", base_color=(0.78, 0.80, 0.82, 1.0), metallic=0.95, roughness=0.18)
    rubber = make_pbr_mat("Tire", base_color=(0.04, 0.04, 0.045, 1.0), roughness=0.85)
    glass = make_pbr_mat("CarGlass", base_color=(0.06, 0.09, 0.12, 1.0), metallic=0.2, roughness=0.08)
    headlight = make_pbr_mat("Headlight", base_color=(1.0, 0.90, 0.66, 1.0), emission=(1.0, 0.82, 0.46), emission_strength=9.0)
    taillight = make_pbr_mat("Taillight", base_color=(0.95, 0.12, 0.10, 1.0), emission=(1.0, 0.10, 0.08), emission_strength=5.5)

    # Lower body (faces -Y forward)
    add_box("Chassis", (1.76, 4.30, 0.54), (0, 0, 0.54), mat=paint, bevel=0.07)
    add_box("HoodBump", (1.58, 1.25, 0.10), (0, -1.42, 0.83), mat=paint, bevel=0.04)
    # Cabin greenhouse
    add_box("Cabin", (1.56, 2.02, 0.52), (0, 0.14, 1.04), mat=paint, bevel=0.08)
    # Windshield & rear glass
    add_box("Windshield", (1.42, 0.08, 0.46), (0, -0.82, 1.04), rot=(-0.48, 0, 0), mat=glass, bevel=0.01)
    add_box("RearGlass", (1.40, 0.08, 0.44), (0, 1.08, 1.04), rot=(0.45, 0, 0), mat=glass, bevel=0.01)
    for sx in (-0.79, 0.79):
        add_box(f"SideGlassF_{sx}", (0.04, 0.72, 0.36), (sx, -0.26, 1.06), mat=glass, bevel=0.005)
        add_box(f"SideGlassR_{sx}", (0.04, 0.68, 0.36), (sx, 0.56, 1.06), mat=glass, bevel=0.005)
        add_box(f"Mirror_{sx}", (0.14, 0.08, 0.07), (sx * 1.16, -0.78, 0.86), mat=paint, bevel=0.01)
    # Chrome bumpers & grille
    add_box("BumperF", (1.84, 0.18, 0.14), (0, -2.18, 0.36), mat=chrome, bevel=0.03)
    add_box("BumperR", (1.84, 0.18, 0.14), (0, 2.18, 0.38), mat=chrome, bevel=0.03)
    add_box("Grille", (0.96, 0.06, 0.24), (0, -2.14, 0.56), mat=chrome, bevel=0.015)
    # Headlights & taillights
    for sx in (-0.64, 0.64):
        add_cyl(f"Headlight_{sx}", 0.11, 0.08, (sx, -2.15, 0.59), rot=(math.pi / 2, 0, 0), mat=headlight)
        add_box(f"Taillight_{sx}", (0.30, 0.06, 0.12), (sx, 2.15, 0.62), mat=taillight, bevel=0.015)
    # 4 Wheels
    for sx in (-0.86, 0.86):
        for sy in (-1.32, 1.32):
            add_cyl(f"Tire_{sx}_{sy}", 0.32, 0.22, (sx, sy, 0.32), rot=(0, math.pi / 2, 0), mat=rubber, verts=20)
            add_cyl(f"Rim_{sx}_{sy}", 0.18, 0.24, (sx, sy, 0.32), rot=(0, math.pi / 2, 0), mat=chrome, verts=16)
    export_glb("vintage_sedan.glb")


def build_iron_gate():
    clear_scene()
    iron = make_pbr_mat("GateIron", base_color=(0.07, 0.07, 0.08, 1.0), metallic=0.86, roughness=0.52)
    stone = make_pbr_mat("PillarBrick", albedo_tex="aged_brick_albedo.png",
                         normal_tex="aged_brick_normal.png", rough_tex="aged_brick_rough.png")
    cap = make_pbr_mat("PillarCap", base_color=(0.30, 0.29, 0.27, 1.0), roughness=0.85)
    # Two stone gate pillars
    for sx in (-1.65, 1.65):
        add_box(f"Pillar_{sx}", (0.58, 0.58, 2.65), (sx, 0, 1.325), mat=stone, bevel=0.015, uv_tile=0.7)
        add_box(f"Cap_{sx}", (0.72, 0.72, 0.16), (sx, 0, 2.70), mat=cap, bevel=0.02)
    # Left leaf closed, right leaf swung slightly ajar
    for leaf_idx, (hx, ang) in enumerate(((-1.32, 0.0), (1.32, 0.42))):
        dir_x = 1.0 if leaf_idx == 0 else -1.0
        for i in range(7):
            lx = dir_x * (0.14 + i * 0.18)
            wx = hx + lx * math.cos(ang)
            wy = lx * math.sin(ang)
            add_cyl(f"Bar_{leaf_idx}_{i}", 0.016, 2.25, (wx, wy, 1.18), mat=iron, verts=10)
            add_cyl(f"Tip_{leaf_idx}_{i}", 0.026, 0.12, (wx, wy, 2.34), mat=iron, r2=0.002, verts=8)
        for hz in (0.35, 1.18, 2.02):
            mx = hx + dir_x * 0.65 * math.cos(ang)
            my = dir_x * 0.65 * math.sin(ang)
            add_box(f"Rail_{leaf_idx}_{hz}", (1.30, 0.045, 0.055), (mx, my, hz), rot=(0, 0, ang), mat=iron, bevel=0.004)
    export_glb("iron_gate.glb")


def build_brass_key():
    clear_scene()
    brass = make_pbr_mat("KeyBrass", base_color=(0.86, 0.65, 0.22, 1.0), metallic=0.94, roughness=0.22)
    # Laid flat on ground along X axis, scaled slightly heroic (~0.20m) so visible and satisfying in 3D mobile view!
    bpy.ops.mesh.primitive_torus_add(major_radius=0.042, minor_radius=0.010, location=(-0.068, 0, 0.012))
    bow = bpy.context.active_object
    bow.name = "KeyBow"
    bow.data.materials.append(brass)
    add_cyl("Shaft", 0.009, 0.15, (0.042, 0, 0.012), rot=(0, math.pi / 2, 0), mat=brass, verts=12)
    add_cyl("Collar", 0.015, 0.014, (-0.016, 0, 0.012), rot=(0, math.pi / 2, 0), mat=brass, verts=12)
    add_box("Tooth1", (0.018, 0.036, 0.012), (0.078, -0.018, 0.012), mat=brass, bevel=0.002)
    add_box("Tooth2", (0.022, 0.046, 0.012), (0.104, -0.022, 0.012), mat=brass, bevel=0.002)
    export_glb("brass_key.glb")


if __name__ == "__main__":
    build_wooden_crate()
    build_street_lamp()
    build_barricade()
    build_evidence_markers()
    build_vintage_sedan()
    build_iron_gate()
    build_brass_key()
    print("All investigation site GLB models built successfully!")
