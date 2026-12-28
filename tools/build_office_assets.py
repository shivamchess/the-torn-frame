"""Blender 4.0 headless builder for Detective Office 3D GLB assets."""
import math
import os
import bpy
import bmesh
from mathutils import Vector, Matrix

TEX_DIR = "/home/antigravity/the_torn_frame/assets/textures"
OUT_DIR = "/home/antigravity/the_torn_frame/assets/models"
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img(name: str):
    path = os.path.join(TEX_DIR, name)
    img = bpy.data.images.load(path, check_existing=True)
    return img


def make_pbr_mat(name: str, base_color=(0.5, 0.5, 0.5, 1.0), metallic=0.0, roughness=0.65,
                 albedo_tex=None, normal_tex=None, rough_tex=None, emission=None,
                 emission_strength=0.0, uv_scale=1.0, alpha_tex=None):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    if uv_scale != 1.0:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (uv_scale, uv_scale, 1.0)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        vec_out = mp.outputs["Vector"]
    else:
        vec_out = None

    if albedo_tex:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = load_img(albedo_tex)
        if vec_out:
            nt.links.new(vec_out, tex.inputs["Vector"])
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha_tex:
            nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])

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
    # Smart box UV projection in world meters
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


def add_cyl(name, radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), verts=20, mat=None, r2=None):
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


def build_desk():
    clear_scene()
    walnut = make_pbr_mat("Walnut", albedo_tex="walnut_wood_albedo.png",
                          normal_tex="walnut_wood_normal.png", rough_tex="walnut_wood_rough.png")
    brass = make_pbr_mat("Brass", base_color=(0.76, 0.56, 0.22, 1.0), metallic=0.92, roughness=0.28)
    leather = make_pbr_mat("Blotter", base_color=(0.06, 0.14, 0.10, 1.0), metallic=0.0, roughness=0.58)
    # Top desktop (height 0.78m, width 1.68m, depth 0.84m)
    add_box("Top", (1.68, 0.84, 0.045), (0, 0, 0.758), mat=walnut, bevel=0.01)
    add_box("TopTrim", (1.72, 0.88, 0.022), (0, 0, 0.772), mat=walnut, bevel=0.006)
    add_box("DeskBlotter", (0.76, 0.48, 0.006), (0, -0.06, 0.786), mat=leather, bevel=0.003)
    # Side pedestals
    for sx in (-0.58, 0.58):
        add_box(f"Pedestal_{sx}", (0.42, 0.74, 0.70), (sx, 0.0, 0.39), mat=walnut, bevel=0.008)
        # Base plinth
        add_box(f"Plinth_{sx}", (0.45, 0.77, 0.06), (sx, 0.0, 0.03), mat=walnut, bevel=0.005)
        # 3 drawer fronts facing -Y (toward detective seated? Wait: front of desk faces +Y toward player, player inspects from both sides)
        for i, dz in enumerate((0.20, 0.40, 0.59)):
            add_box(f"Drawer_{sx}_{i}", (0.36, 0.03, 0.16), (sx, -0.375, dz), mat=walnut, bevel=0.006)
            add_box(f"Handle_{sx}_{i}", (0.10, 0.028, 0.024), (sx, -0.398, dz), mat=brass, bevel=0.006)
    # Center drawer & modesty panel
    add_box("CenterDrawer", (0.72, 0.70, 0.10), (0, 0.02, 0.69), mat=walnut, bevel=0.006)
    add_box("CenterHandle", (0.11, 0.026, 0.022), (0, -0.34, 0.69), mat=brass, bevel=0.005)
    add_box("ModestyPanel", (0.78, 0.035, 0.54), (0, 0.28, 0.37), mat=walnut, bevel=0.005)
    export_glb("office_desk.glb")


def build_desk_lamp():
    clear_scene()
    brass = make_pbr_mat("LampBrass", base_color=(0.78, 0.58, 0.20, 1.0), metallic=0.92, roughness=0.25)
    shade_green = make_pbr_mat("BankerGreen", base_color=(0.06, 0.24, 0.13, 1.0), metallic=0.35, roughness=0.22)
    bulb = make_pbr_mat("LampBulb", base_color=(1.0, 0.88, 0.58, 1.0), roughness=0.1,
                        emission=(1.0, 0.78, 0.38), emission_strength=6.0)
    add_cyl("Base1", 0.095, 0.022, (0, 0, 0.011), mat=brass, r2=0.085)
    add_cyl("Base2", 0.070, 0.026, (0, 0, 0.034), mat=brass, r2=0.032)
    add_cyl("Stem", 0.014, 0.34, (0, 0.02, 0.21), rot=(0.12, 0, 0), mat=brass)
    add_cyl("Arm", 0.011, 0.14, (0, -0.03, 0.38), rot=(1.35, 0, 0), mat=brass)
    add_cyl("Shade", 0.125, 0.115, (0, -0.08, 0.36), rot=(0.18, 0, 0), mat=shade_green, r2=0.042)
    add_cyl("ShadeCap", 0.044, 0.026, (0, -0.072, 0.422), rot=(0.18, 0, 0), mat=brass)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.032, location=(0, -0.085, 0.32))
    sp = bpy.context.active_object
    sp.name = "Bulb"
    sp.data.materials.append(bulb)
    export_glb("desk_lamp.glb")


def build_office_chair():
    clear_scene()
    walnut = make_pbr_mat("WalnutChair", albedo_tex="walnut_wood_albedo.png", rough_tex="walnut_wood_rough.png")
    leather = make_pbr_mat("ChairLeather", base_color=(0.16, 0.07, 0.05, 1.0), roughness=0.45)
    brass = make_pbr_mat("ChairBrass", base_color=(0.45, 0.36, 0.20, 1.0), metallic=0.85, roughness=0.35)
    # 5 legs
    for i in range(5):
        ang = i * (2 * math.pi / 5)
        lx = math.cos(ang) * 0.18
        ly = math.sin(ang) * 0.18
        add_box(f"Leg_{i}", (0.34, 0.04, 0.04), (lx, ly, 0.07), rot=(0, 0, ang), mat=walnut, bevel=0.006)
        add_cyl(f"Caster_{i}", 0.022, 0.03, (math.cos(ang) * 0.31, math.sin(ang) * 0.31, 0.022),
                rot=(math.pi / 2, 0, ang), mat=brass, verts=12)
    add_cyl("Stem", 0.032, 0.36, (0, 0, 0.26), mat=brass)
    add_box("SeatBase", (0.50, 0.48, 0.06), (0, 0, 0.45), mat=walnut, bevel=0.01)
    add_box("SeatCushion", (0.46, 0.44, 0.075), (0, 0, 0.505), mat=leather, bevel=0.025)
    # Backrest slightly reclined
    add_box("BackWood", (0.48, 0.045, 0.56), (0, -0.22, 0.80), rot=(-0.10, 0, 0), mat=walnut, bevel=0.012)
    add_box("BackLeather", (0.40, 0.055, 0.46), (0, -0.205, 0.81), rot=(-0.10, 0, 0), mat=leather, bevel=0.02)
    # Armrests
    for sx in (-0.25, 0.25):
        add_box(f"ArmPost_{sx}", (0.045, 0.045, 0.20), (sx, 0.08, 0.58), mat=walnut, bevel=0.006)
        add_box(f"ArmTop_{sx}", (0.06, 0.38, 0.036), (sx, -0.02, 0.69), mat=walnut, bevel=0.008)
    export_glb("office_chair.glb")


def build_bulletin_board():
    clear_scene()
    cork = make_pbr_mat("Cork", albedo_tex="corkboard_albedo.png", normal_tex="corkboard_normal.png",
                        rough_tex="corkboard_rough.png", uv_scale=1.0)
    walnut = make_pbr_mat("FrameWalnut", albedo_tex="walnut_wood_albedo.png",
                          normal_tex="walnut_wood_normal.png", rough_tex="walnut_wood_rough.png")
    pin_red = make_pbr_mat("PinRed", base_color=(0.76, 0.11, 0.09, 1.0), roughness=0.35)
    pin_brass = make_pbr_mat("PinBrass", base_color=(0.82, 0.62, 0.22, 1.0), metallic=0.9, roughness=0.25)
    string_mat = make_pbr_mat("RedString", base_color=(0.68, 0.08, 0.07, 1.0), roughness=0.75)

    map_mat = make_pbr_mat("VintageMap", albedo_tex="vintage_map.png", roughness=0.88)
    memo_mat = make_pbr_mat("CaseMemo", albedo_tex="case_memo.png", roughness=0.88)
    sticky_mat = make_pbr_mat("StickyNote", albedo_tex="sticky_note.png", roughness=0.90)
    polaroid_mat = make_pbr_mat("PolaroidGate", albedo_tex="polaroid_gate.png", roughness=0.65)

    # Board facing +Y (so in Godot we rotate to face room!) — wait, facing +Z or +Y?
    # Blender exports -Y/+Y -> Godot +Z/-Z. Let's build the board front facing -Y in Blender, which becomes +Z in Godot!
    W, H = 2.20, 1.28
    add_box("CorkBacking", (W, 0.04, H), (0, 0.0, 0), mat=cork, bevel=0.004, uv_tile=0.8)
    # Walnut mitered frame
    t = 0.075
    add_box("FrameTop", (W + 2 * t, 0.068, t), (0, -0.012, H / 2 + t / 2), mat=walnut, bevel=0.008)
    add_box("FrameBot", (W + 2 * t, 0.085, t), (0, -0.020, -H / 2 - t / 2), mat=walnut, bevel=0.008)
    add_box("FrameL", (t, 0.068, H), (-W / 2 - t / 2, -0.012, 0), mat=walnut, bevel=0.008)
    add_box("FrameR", (t, 0.068, H), (W / 2 + t / 2, -0.012, 0), mat=walnut, bevel=0.008)

    # Note helper oriented facing -Y (normal = (0,-1,0)) -> plane rotated +pi/2 around X
    def pin_card(name, w, h, x, z, y_off=-0.026, roll=0.0, mat=None, pin_mat=pin_red):
        p = add_plane_uv(name, w, h, (x, y_off, z), rot=(math.pi / 2, 0, roll), mat=mat)
        # Pushpin at top-center
        add_cyl(f"Pin_{name}", 0.012, 0.018, (x, y_off - 0.010, z + h * 0.42),
                rot=(math.pi / 2, 0, 0), verts=12, mat=pin_mat)
        return p

    # Left: Vintage city district map
    pin_card("MapCard", 0.56, 0.42, -0.68, 0.24, y_off=-0.026, roll=0.04, mat=map_mat, pin_mat=pin_brass)
    # Bottom-left: Polaroid of Banyan Lane Gate
    pin_card("PolaroidCard", 0.25, 0.30, -0.78, -0.26, y_off=-0.030, roll=-0.08, mat=polaroid_mat, pin_mat=pin_red)
    # Bottom-mid-left: Yellow sticky note
    pin_card("StickyNote", 0.20, 0.20, -0.45, -0.24, y_off=-0.032, roll=0.09, mat=sticky_mat, pin_mat=pin_brass)
    # Right: Case Memo #04-B
    pin_card("MemoCard", 0.36, 0.45, 0.72, 0.20, y_off=-0.027, roll=-0.04, mat=memo_mat, pin_mat=pin_red)
    # Extra lower right blank aged card
    aged_note = make_pbr_mat("AgedNote", base_color=(0.82, 0.76, 0.64, 1.0), roughness=0.92)
    pin_card("IndexCard", 0.28, 0.18, 0.68, -0.29, y_off=-0.028, roll=0.06, mat=aged_note, pin_mat=pin_brass)

    # Extra pins holding the center half-torn family poster spot (poster itself placed in Godot with alpha cutout!)
    for px, pz in ((-0.26, 0.42), (0.04, 0.43), (-0.28, -0.34)):
        add_cyl(f"PosterPin_{px}_{pz}", 0.013, 0.020, (px, -0.038, pz),
                rot=(math.pi / 2, 0, 0), verts=12, mat=pin_red)

    # Red yarn strings connecting clues to the half-torn family poster
    def add_string(a, b, name):
        va = Vector(a)
        vb = Vector(b)
        mid = (va + vb) * 0.5
        d = vb - va
        dist = d.length
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.0035, depth=dist, location=mid)
        obj = bpy.context.active_object
        obj.name = name
        obj.rotation_mode = "QUATERNION"
        obj.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
        obj.data.materials.append(string_mat)

    add_string((-0.68, -0.036, 0.41), (-0.26, -0.040, 0.42), "String1")
    add_string((-0.78, -0.038, -0.13), (-0.28, -0.040, -0.34), "String2")
    add_string((0.04, -0.040, 0.43), (0.72, -0.037, 0.39), "String3")
    add_string((-0.45, -0.040, -0.16), (-0.28, -0.040, -0.34), "String4")

    export_glb("bulletin_board.glb")


def build_filing_cabinet():
    clear_scene()
    metal = make_pbr_mat("OliveMetal", base_color=(0.14, 0.17, 0.16, 1.0), metallic=0.65, roughness=0.42)
    chrome = make_pbr_mat("Chrome", base_color=(0.74, 0.76, 0.78, 1.0), metallic=0.92, roughness=0.22)
    add_box("CabinetBody", (0.52, 0.64, 1.38), (0, 0, 0.69), mat=metal, bevel=0.01)
    for i in range(4):
        dz = 0.19 + i * 0.33
        add_box(f"DrawerFront_{i}", (0.46, 0.03, 0.28), (0, -0.325, dz), mat=metal, bevel=0.006)
        add_box(f"LabelFrame_{i}", (0.12, 0.015, 0.055), (0, -0.345, dz + 0.06), mat=chrome, bevel=0.003)
        add_box(f"Pull_{i}", (0.14, 0.032, 0.024), (0, -0.352, dz - 0.02), mat=chrome, bevel=0.005)
    export_glb("filing_cabinet.glb")


def build_bookshelf():
    clear_scene()
    walnut = make_pbr_mat("ShelfWalnut", albedo_tex="walnut_wood_albedo.png",
                          normal_tex="walnut_wood_normal.png", rough_tex="walnut_wood_rough.png")
    book_mats = [
        make_pbr_mat("BookCrimson", base_color=(0.38, 0.09, 0.08, 1.0), roughness=0.72),
        make_pbr_mat("BookNavy", base_color=(0.08, 0.13, 0.24, 1.0), roughness=0.70),
        make_pbr_mat("BookOlive", base_color=(0.16, 0.22, 0.12, 1.0), roughness=0.74),
        make_pbr_mat("BookOchre", base_color=(0.48, 0.36, 0.14, 1.0), roughness=0.68),
        make_pbr_mat("BookBox", base_color=(0.56, 0.48, 0.34, 1.0), roughness=0.88),
    ]
    W, D, H = 1.15, 0.34, 2.05
    add_box("Back", (W, 0.03, H), (0, D / 2 - 0.015, H / 2), mat=walnut, bevel=0.004)
    add_box("SideL", (0.04, D, H), (-W / 2 + 0.02, 0, H / 2), mat=walnut, bevel=0.006)
    add_box("SideR", (0.04, D, H), (W / 2 - 0.02, 0, H / 2), mat=walnut, bevel=0.006)
    shelves = [0.06, 0.48, 0.90, 1.32, 1.72, 2.03]
    for sz in shelves:
        add_box(f"Shelf_{sz}", (W - 0.04, D, 0.035), (0, 0, sz), mat=walnut, bevel=0.005)
    # Archive boxes on bottom shelf
    add_box("ArchiveBox1", (0.36, 0.28, 0.26), (-0.28, -0.01, 0.21), mat=book_mats[4], bevel=0.006)
    add_box("ArchiveBox2", (0.36, 0.28, 0.26), (0.24, -0.01, 0.21), mat=book_mats[4], bevel=0.006)
    # Varied books on middle shelves
    import random
    rng = random.Random(17)
    for si, sz in enumerate(shelves[1:4]):
        cx = -W / 2 + 0.09
        bi = 0
        while cx < W / 2 - 0.14:
            if rng.random() < 0.12:
                cx += 0.11
                continue
            bw = rng.uniform(0.035, 0.062)
            bh = rng.uniform(0.24, 0.32)
            bd = rng.uniform(0.20, 0.25)
            mat = book_mats[(si + bi + rng.randint(0, 2)) % 4]
            tilt = rng.uniform(-0.08, 0.08) if bi % 7 == 5 else 0.0
            add_box(f"Book_{si}_{bi}", (bw, bd, bh), (cx + bw / 2, -0.01, sz + 0.018 + bh / 2),
                    rot=(0, tilt, 0), mat=mat, bevel=0.003)
            cx += bw + 0.005
            bi += 1
    export_glb("bookshelf.glb")


def build_ceiling_fan():
    clear_scene()
    bronze = make_pbr_mat("Bronze", base_color=(0.24, 0.18, 0.12, 1.0), metallic=0.80, roughness=0.35)
    wood = make_pbr_mat("BladeWood", albedo_tex="walnut_wood_albedo.png", rough_tex="walnut_wood_rough.png")
    add_cyl("Canopy", 0.09, 0.05, (0, 0, 0.26), mat=bronze, r2=0.04)
    add_cyl("Rod", 0.018, 0.28, (0, 0, 0.12), mat=bronze)
    add_cyl("Hub", 0.14, 0.075, (0, 0, -0.02), mat=bronze)
    for i in range(4):
        ang = i * (math.pi / 2)
        bx = math.cos(ang) * 0.48
        by = math.sin(ang) * 0.48
        add_box(f"BladeBracket_{i}", (0.18, 0.05, 0.012), (math.cos(ang) * 0.20, math.sin(ang) * 0.20, -0.02),
                rot=(0, 0, ang), mat=bronze, bevel=0.003)
        add_box(f"Blade_{i}", (0.64, 0.14, 0.012), (bx, by, -0.02),
                rot=(0.14, 0, ang), mat=wood, bevel=0.004)
    export_glb("ceiling_fan.glb")


def build_venetian_window():
    clear_scene()
    frame_mat = make_pbr_mat("WinFrame", base_color=(0.12, 0.10, 0.09, 1.0), roughness=0.65)
    slat_mat = make_pbr_mat("BlindSlats", base_color=(0.28, 0.24, 0.19, 1.0), roughness=0.55)
    view_mat = make_pbr_mat("NightView", albedo_tex="night_window_view.png", roughness=0.9)
    # Emissive night view backdrop behind blinds so it glows softly
    nt = view_mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex_node = [n for n in nt.nodes if n.type == "TEX_IMAGE"][0]
    nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 1.6

    W, H = 1.75, 1.48
    # Backdrop plane slightly recessed (+Y in Blender -> -Z in Godot behind blinds)
    add_plane_uv("CityBackdrop", W + 0.10, H + 0.10, (0, 0.14, 0), rot=(math.pi / 2, 0, 0), mat=view_mat)
    # Outer frame
    add_box("Top", (W + 0.14, 0.18, 0.09), (0, 0.0, H / 2 + 0.04), mat=frame_mat, bevel=0.008)
    add_box("Sill", (W + 0.24, 0.28, 0.075), (0, -0.05, -H / 2 - 0.03), mat=frame_mat, bevel=0.01)
    add_box("L", (0.09, 0.18, H), (-W / 2 - 0.04, 0.0, 0), mat=frame_mat, bevel=0.008)
    add_box("R", (0.09, 0.18, H), (W / 2 + 0.04, 0.0, 0), mat=frame_mat, bevel=0.008)
    add_box("MullionV", (0.045, 0.08, H), (0, 0.06, 0), mat=frame_mat, bevel=0.004)
    # Partial Venetian blinds tilted open in upper 2/3 so rainy city street peeks dramatically through!
    for i in range(13):
        sz = H / 2 - 0.05 - i * 0.078
        add_box(f"Slat_{i}", (W - 0.03, 0.062, 0.008), (0, -0.03, sz), rot=(0.48, 0, 0), mat=slat_mat, bevel=0.002)
    export_glb("venetian_window.glb")


def build_desk_props():
    # Coffee mug
    clear_scene()
    ceramic = make_pbr_mat("Ceramic", base_color=(0.82, 0.78, 0.70, 1.0), roughness=0.25)
    coffee = make_pbr_mat("Coffee", base_color=(0.06, 0.03, 0.015, 1.0), roughness=0.08)
    add_cyl("MugBody", 0.042, 0.095, (0, 0, 0.047), mat=ceramic)
    add_cyl("CoffeeTop", 0.036, 0.005, (0, 0, 0.084), mat=coffee)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.025, minor_radius=0.006,
                                     location=(0.046, 0, 0.05), rotation=(math.pi / 2, 0, 0))
    h = bpy.context.active_object
    h.name = "MugHandle"
    h.data.materials.append(ceramic)
    export_glb("coffee_mug.glb")

    # Vintage desk telephone
    clear_scene()
    bakelite = make_pbr_mat("Bakelite", base_color=(0.06, 0.06, 0.07, 1.0), roughness=0.22)
    dial_brass = make_pbr_mat("DialBrass", base_color=(0.76, 0.68, 0.48, 1.0), metallic=0.6, roughness=0.35)
    add_box("PhoneBase", (0.17, 0.16, 0.08), (0, 0, 0.04), mat=bakelite, bevel=0.018)
    add_box("PhoneSlope", (0.15, 0.12, 0.06), (0, 0.01, 0.085), rot=(-0.38, 0, 0), mat=bakelite, bevel=0.014)
    add_cyl("Dial", 0.042, 0.012, (0, -0.045, 0.095), rot=(1.15, 0, 0), mat=dial_brass)
    add_cyl("HandsetBar", 0.018, 0.21, (0, 0.025, 0.145), rot=(0, math.pi / 2, 0), mat=bakelite)
    add_cyl("EarL", 0.028, 0.035, (-0.095, 0.025, 0.132), mat=bakelite)
    add_cyl("EarR", 0.028, 0.035, (0.095, 0.025, 0.132), mat=bakelite)
    export_glb("vintage_phone.glb")

    # Manila Case Folder (used at Site 04 & on desk tray!)
    clear_scene()
    manila = make_pbr_mat("Manila", base_color=(0.76, 0.62, 0.36, 1.0), roughness=0.82)
    paper = make_pbr_mat("PaperWhite", base_color=(0.90, 0.87, 0.80, 1.0), roughness=0.90)
    stamp = make_pbr_mat("RedStamp", base_color=(0.68, 0.12, 0.10, 1.0), roughness=0.72)
    add_box("FolderBot", (0.31, 0.23, 0.008), (0, 0, 0.004), mat=manila, bevel=0.002)
    add_box("FolderTab", (0.10, 0.03, 0.008), (-0.07, 0.122, 0.004), mat=manila, bevel=0.002)
    add_box("Papers", (0.28, 0.21, 0.014), (0.01, -0.005, 0.013), rot=(0, 0, 0.04), mat=paper, bevel=0.001)
    add_box("FolderTop", (0.31, 0.23, 0.007), (0, 0, 0.023), mat=manila, bevel=0.002)
    add_box("StampSeal", (0.08, 0.04, 0.002), (0.06, -0.04, 0.027), rot=(0, 0, -0.22), mat=stamp, bevel=0.0)
    export_glb("case_folder.glb")


if __name__ == "__main__":
    build_desk()
    build_desk_lamp()
    build_office_chair()
    build_bulletin_board()
    build_filing_cabinet()
    build_bookshelf()
    build_ceiling_fan()
    build_venetian_window()
    build_desk_props()
    print("All office GLB models built successfully!")
