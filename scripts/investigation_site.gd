extends Node3D

var player: PlayerController
var hud: GameHUD

var _moon: DirectionalLight3D
var _key_node: Node3D
var _scrap_node: Node3D
var _folder_node: Node3D
var _key_ia: Interactable
var _scrap_ia: Interactable
var _folder_ia: Interactable
var _car_ia: Interactable
var _title_cam: Camera3D
var _title_time: float = 0.0
var _rain_particles: CPUParticles3D


func _ready() -> void:
	GameState.current_area = "site"
	_setup_environment()
	_build_courtyard()
	_build_props_and_clues()
	_build_rain()
	_setup_ambience()
	_setup_player_and_hud()
	_apply_quality_lights()
	_update_waypoint()
	GameState.settings_changed.connect(_apply_quality_lights)


func _apply_quality_lights() -> void:
	if _moon:
		_moon.shadow_enabled = (GameState.quality >= 1)
	if _rain_particles:
		_rain_particles.amount = GameState.get_rain_amount()


func _make_pbr(albedo_path: String, normal_path: String = "", rough_path: String = "",
               uv_scale := Vector3(1, 1, 1), rough_val: float = 0.72, metal: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(albedo_path)
	if normal_path != "":
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path)
		mat.normal_scale = 0.85
	if rough_path != "":
		mat.roughness_texture = load(rough_path)
		mat.roughness = 1.0
	else:
		mat.roughness = rough_val
	mat.metallic = metal
	mat.uv1_scale = uv_scale
	return mat


func _spawn_glb(path: String, pos: Vector3, rot_deg := Vector3.ZERO, scale_val := Vector3.ONE) -> Node3D:
	var ps := load(path) as PackedScene
	if not ps:
		push_warning("Missing GLB: " + path)
		return Node3D.new()
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scale_val
	add_child(inst)
	return inst


func _add_static_box(size: Vector3, pos: Vector3, mat: Material = null, rot_deg := Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	sb.add_child(col)
	if mat != null:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = mat
		mi.mesh = bm
		sb.add_child(mi)
	add_child(sb)
	return sb


func _setup_environment() -> void:
	# Soft moonlit twilight gradient sky instead of flat black void
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.025, 0.040, 0.082)
	smat.sky_horizon_color = Color(0.095, 0.130, 0.195)
	smat.ground_bottom_color = Color(0.02, 0.025, 0.035)
	smat.ground_horizon_color = Color(0.06, 0.08, 0.12)
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.20, 0.26, 0.38)
	env.ambient_light_energy = 0.88

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.075, 0.105, 0.16)
	env.fog_density = 0.038
	env.fog_aerial_perspective = 0.35

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Single efficient moonlight directional fill (shadows scaled by graphics preset)
	_moon = DirectionalLight3D.new()
	_moon.light_color = Color(0.58, 0.72, 0.96)
	_moon.light_energy = 0.95
	_moon.rotation_degrees = Vector3(-42, -32, 0)
	_moon.shadow_enabled = (GameState.quality >= 1)
	add_child(_moon)


func _build_courtyard() -> void:
	var cobble := _make_pbr(
		"res://assets/textures/wet_cobble_albedo.png",
		"res://assets/textures/wet_cobble_normal.png",
		"res://assets/textures/wet_cobble_rough.png",
		Vector3(6, 6, 1)
	)
	_add_static_box(Vector3(24, 0.2, 26), Vector3(0, -0.1, -2), cobble)

	# Soft radial wet rainwater puddles
	var pgrad := Gradient.new()
	pgrad.offsets = PackedFloat32Array([0.0, 0.55, 0.85, 1.0])
	pgrad.colors = PackedColorArray([
		Color(0.05, 0.07, 0.11, 0.50),
		Color(0.05, 0.07, 0.11, 0.36),
		Color(0.05, 0.07, 0.11, 0.10),
		Color(0.05, 0.07, 0.11, 0.0),
	])
	var pgtex := GradientTexture2D.new()
	pgtex.gradient = pgrad
	pgtex.fill = GradientTexture2D.FILL_RADIAL
	pgtex.fill_from = Vector2(0.5, 0.5)
	pgtex.fill_to = Vector2(0.98, 0.5)
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_texture = pgtex
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.roughness = 0.12
	puddle_mat.metallic = 0.25
	for pinfo in [
		[Vector3(-1.1, 0.008, 1.3), Vector2(3.1, 2.5), 18.0],
		[Vector3(1.5, 0.008, -1.5), Vector2(3.4, 2.6), -24.0],
		[Vector3(0.0, 0.008, -6.2), Vector2(4.8, 3.2), 6.0],
	]:
		var pm := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = pinfo[1]
		q.material = puddle_mat
		pm.mesh = q
		pm.position = pinfo[0]
		pm.rotation_degrees = Vector3(0, pinfo[2], 0)
		add_child(pm)

	# Brick compound walls
	var brick := _make_pbr(
		"res://assets/textures/aged_brick_albedo.png",
		"res://assets/textures/aged_brick_normal.png",
		"res://assets/textures/aged_brick_rough.png",
		Vector3(4.2, 1.15, 1)
	)
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.24, 0.23, 0.21)
	cap_mat.roughness = 0.85

	_add_static_box(Vector3(0.45, 3.2, 17.5), Vector3(-6.2, 1.6, -1.0), brick)
	_add_static_box(Vector3(0.60, 0.16, 17.6), Vector3(-6.2, 3.28, -1.0), cap_mat)
	_add_static_box(Vector3(0.45, 3.2, 17.5), Vector3(6.2, 1.6, -1.0), brick)
	_add_static_box(Vector3(0.60, 0.16, 17.6), Vector3(6.2, 3.28, -1.0), cap_mat)
	_add_static_box(Vector3(12.8, 3.2, 0.45), Vector3(0, 1.6, 7.6), brick)

	var brick_short := _make_pbr(
		"res://assets/textures/aged_brick_albedo.png",
		"res://assets/textures/aged_brick_normal.png",
		"res://assets/textures/aged_brick_rough.png",
		Vector3(1.8, 1.15, 1)
	)
	_add_static_box(Vector3(4.4, 3.0, 0.45), Vector3(-4.1, 1.5, -7.8), brick_short)
	_add_static_box(Vector3(4.4, 3.0, 0.45), Vector3(4.1, 1.5, -7.8), brick_short)
	_add_static_box(Vector3(4.6, 0.16, 0.62), Vector3(-4.1, 3.08, -7.8), cap_mat)
	_add_static_box(Vector3(4.6, 0.16, 0.62), Vector3(4.1, 3.08, -7.8), cap_mat)

	# Distant heritage building silhouettes + faint warm apartment windows for sky depth
	var dark_bldg := StandardMaterial3D.new()
	dark_bldg.albedo_color = Color(0.055, 0.068, 0.105)
	dark_bldg.roughness = 0.92
	_add_static_box(Vector3(14, 9, 4), Vector3(-7.5, 4.5, -18), dark_bldg)
	_add_static_box(Vector3(16, 11, 4), Vector3(8.5, 5.5, -19), dark_bldg)
	# Distant faint hazy apartment windows peeking through night fog
	var win_mat := StandardMaterial3D.new()
	win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	win_mat.albedo_color = Color(0.92, 0.72, 0.42, 0.28)
	for wp in [
		Vector3(-4.8, 5.8, -15.95), Vector3(-2.6, 5.8, -15.95),
		Vector3(4.5, 6.8, -16.95), Vector3(6.6, 5.2, -16.95),
	]:
		var wm := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.32, 0.44)
		q.material = win_mat
		wm.mesh = q
		wm.position = wp
		add_child(wm)

	_spawn_glb("res://assets/models/iron_gate.glb", Vector3(0, 0, -7.8))


func _build_props_and_clues() -> void:
	# 1) Streetlamps — UNSHADOWED OmniLights + cheap soft glowing billboard halo (massive mobile FPS win!)
	_spawn_glb("res://assets/models/street_lamp.glb", Vector3(-4.4, 0, 1.8), Vector3(0, 90, 0))
	_add_lamp_light(Vector3(-3.5, 3.25, 1.8), 4.6, 12.0)

	_spawn_glb("res://assets/models/street_lamp.glb", Vector3(4.4, 0, -3.5), Vector3(0, -90, 0))
	_add_lamp_light(Vector3(3.5, 3.25, -3.5), 4.8, 12.0)

	# 2) Wooden shipping crates & barricades
	_spawn_glb("res://assets/models/wooden_crate.glb", Vector3(2.8, 0, -0.8), Vector3(0, 18, 0))
	_add_static_box(Vector3(0.86, 0.86, 0.86), Vector3(2.8, 0.43, -0.8))
	_spawn_glb("res://assets/models/wooden_crate.glb", Vector3(3.65, 0, -1.35), Vector3(0, -12, 0))
	_add_static_box(Vector3(0.86, 0.86, 0.86), Vector3(3.65, 0.43, -1.35))
	_spawn_glb("res://assets/models/wooden_crate.glb", Vector3(3.15, 0.86, -1.0), Vector3(0, 38, 0))

	_spawn_glb("res://assets/models/wooden_crate.glb", Vector3(-3.5, 0, -4.1), Vector3(0, -24, 0))
	_add_static_box(Vector3(0.86, 0.86, 0.86), Vector3(-3.5, 0.43, -4.1))

	_spawn_glb("res://assets/models/barricade.glb", Vector3(-1.95, 0, -3.0), Vector3(0, 16, 0))
	_add_static_box(Vector3(1.68, 0.9, 0.35), Vector3(-1.95, 0.45, -3.0), null, Vector3(0, 16, 0))
	_spawn_glb("res://assets/models/barricade.glb", Vector3(3.6, 0, 2.2), Vector3(0, -28, 0))

	# Clean anchored caution tape from left wall post to barricade
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.14, 0.12, 0.10)
	_add_static_box(Vector3(0.08, 1.0, 0.08), Vector3(-5.9, 0.5, -2.05), post_mat)
	var tape_mat := StandardMaterial3D.new()
	tape_mat.albedo_texture = load("res://assets/textures/caution_tape.png")
	tape_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tape_mat.roughness = 0.48
	var tape_mi := MeshInstance3D.new()
	var tq := PlaneMesh.new()
	tq.size = Vector2(3.4, 0.10)
	tq.material = tape_mat
	tape_mi.mesh = tq
	tape_mi.position = Vector3(-4.25, 0.78, -2.45)
	tape_mi.rotation_degrees = Vector3(90, -14, -2)
	add_child(tape_mi)

	# 3) CLUE #1 — Marker 01 + Brass Locker Key
	_spawn_glb("res://assets/models/evidence_marker_01.glb", Vector3(-1.35, 0, 1.85), Vector3(0, 18, 0))
	_key_node = _spawn_glb("res://assets/models/brass_key.glb", Vector3(-1.02, 0.015, 2.02), Vector3(0, -28, 0), Vector3(1.25, 1.25, 1.25))
	_key_node.visible = not GameState.has_key
	_add_clue_spot_light(Vector3(-1.08, 1.15, 1.98), 1.35)
	_key_ia = Interactable.new()
	_key_ia.position = Vector3(-1.05, 0.18, 2.0)
	_key_ia.action_verb = "PICK UP"
	_key_ia.action_label = "Brass Key"
	_key_ia.interact_id = "brass_key"
	_key_ia.interact_range = 3.5
	_key_ia.enabled = not GameState.has_key
	_key_ia.attach_beacon_ring(0.28, -0.15)
	_key_ia.set_beacon_visible(not GameState.has_key)
	_key_ia.interacted.connect(_on_pickup_key)
	add_child(_key_ia)

	# 4) CLUE #2 — Marker 02 + Damp Torn Photo Scrap
	_spawn_glb("res://assets/models/evidence_marker_02.glb", Vector3(1.55, 0, -0.82), Vector3(0, -22, 0))
	_scrap_node = Node3D.new()
	_scrap_node.position = Vector3(1.88, 0.018, -0.58)
	_scrap_node.rotation_degrees = Vector3(0, -32, 0)
	var scrap_mat := StandardMaterial3D.new()
	scrap_mat.albedo_texture = load("res://assets/textures/torn_scrap_clue.png")
	scrap_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	scrap_mat.alpha_scissor_threshold = 0.5
	scrap_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	scrap_mat.roughness = 0.45
	var scrap_mi := MeshInstance3D.new()
	var sq := PlaneMesh.new()
	sq.size = Vector2(0.32, 0.38)
	sq.material = scrap_mat
	scrap_mi.mesh = sq
	_scrap_node.add_child(scrap_mi)
	_scrap_node.visible = not GameState.has_scrap
	add_child(_scrap_node)
	_add_clue_spot_light(Vector3(1.82, 1.2, -0.62), 1.45)

	_scrap_ia = Interactable.new()
	_scrap_ia.position = Vector3(1.85, 0.22, -0.62)
	_scrap_ia.action_verb = "INSPECT"
	_scrap_ia.action_label = "Torn Photo Scrap"
	_scrap_ia.interact_id = "torn_scrap"
	_scrap_ia.interact_range = 3.6
	_scrap_ia.enabled = not GameState.has_scrap
	_scrap_ia.attach_beacon_ring(0.30, -0.19)
	_scrap_ia.set_beacon_visible(not GameState.has_scrap)
	_scrap_ia.interacted.connect(_on_pickup_scrap)
	add_child(_scrap_ia)

	# 5) CLUE #3 — Marker 03 + Manila Case Folder
	_spawn_glb("res://assets/models/evidence_marker_03.glb", Vector3(-3.2, 0.86, -3.9), Vector3(0, 26, 0))
	_folder_node = _spawn_glb("res://assets/models/case_folder.glb", Vector3(-3.58, 0.86, -4.18), Vector3(0, -18, 0), Vector3(1.18, 1.18, 1.18))
	_folder_node.visible = not GameState.has_folder
	_add_clue_spot_light(Vector3(-3.42, 1.95, -4.05), 1.45)

	_folder_ia = Interactable.new()
	_folder_ia.position = Vector3(-3.42, 1.02, -4.05)
	_folder_ia.action_verb = "COLLECT"
	_folder_ia.action_label = "Field Folder"
	_folder_ia.interact_id = "case_folder"
	_folder_ia.interact_range = 3.8
	_folder_ia.enabled = not GameState.has_folder
	_folder_ia.attach_beacon_ring(0.28, -0.14)
	_folder_ia.set_beacon_visible(not GameState.has_folder)
	_folder_ia.interacted.connect(_on_pickup_folder)
	add_child(_folder_ia)

	# 6) Vintage Sedan parked right outside the ajar gate
	_spawn_glb("res://assets/models/vintage_sedan.glb", Vector3(-0.08, 0, -10.5), Vector3(0, 14, 0))
	# Single efficient merged headlight pool instead of two overlapping spots
	var beam := SpotLight3D.new()
	beam.position = Vector3(-0.08, 0.68, -8.5)
	beam.rotation_degrees = Vector3(-10, 166, 0)
	beam.light_color = Color(1.0, 0.84, 0.56)
	beam.light_energy = 7.5
	beam.spot_range = 12.5
	beam.spot_angle = 36.0
	beam.shadow_enabled = false
	add_child(beam)

	_car_ia = Interactable.new()
	_car_ia.position = Vector3(0.0, 0.9, -7.2)
	_car_ia.action_verb = "DRIVE"
	_car_ia.action_label = "Return to Office"
	_car_ia.interact_id = "leave_site"
	_car_ia.interact_range = 4.4
	_car_ia.enabled = GameState.site_clues_done()
	_car_ia.attach_beacon_ring(0.75, -0.86, Color(0.62, 0.82, 0.98, 0.55))
	_car_ia.set_beacon_visible(GameState.site_clues_done())
	_car_ia.interacted.connect(_on_leave_site)
	add_child(_car_ia)


func _add_lamp_light(pos: Vector3, energy: float, range_m: float) -> void:
	# ZERO shadow cubemap passes on mobile GPU — blazing fast!
	var omni := OmniLight3D.new()
	omni.position = pos
	omni.light_color = Color(1.0, 0.72, 0.34)
	omni.light_energy = energy
	omni.omni_range = range_m
	omni.omni_attenuation = 1.45
	omni.shadow_enabled = false
	add_child(omni)

	# Warm amber bulb core inside lantern glass
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.095
	sm.height = 0.18
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 0.80, 0.42)
	sm.material = bm
	bulb.mesh = sm
	bulb.position = pos + Vector3(0, 0.36, 0)
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bulb)

	# Cheap soft volumetric-style radial rain mist halo sprite (billboard quad)
	var hgrad := Gradient.new()
	hgrad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	hgrad.colors = PackedColorArray([
		Color(1.0, 0.74, 0.35, 0.30),
		Color(1.0, 0.68, 0.28, 0.10),
		Color(1.0, 0.65, 0.25, 0.0),
	])
	var hg := GradientTexture2D.new()
	hg.gradient = hgrad
	hg.fill = GradientTexture2D.FILL_RADIAL
	hg.fill_from = Vector2(0.5, 0.5)
	hg.fill_to = Vector2(0.98, 0.5)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.albedo_texture = hg
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var hq := QuadMesh.new()
	hq.size = Vector2(2.6, 2.6)
	hq.material = hm
	var halo := MeshInstance3D.new()
	halo.mesh = hq
	halo.position = pos + Vector3(0, 0.34, 0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)


func _add_clue_spot_light(pos: Vector3, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.82, 0.50)
	l.light_energy = energy
	l.omni_range = 3.2
	l.omni_attenuation = 1.6
	l.shadow_enabled = false
	add_child(l)


func _build_rain() -> void:
	# Lightweight QuadMesh drops (6× fewer triangles than BoxMesh!) scaled by quality preset
	_rain_particles = CPUParticles3D.new()
	_rain_particles.position = Vector3(0, 7.2, -1.0)
	_rain_particles.amount = GameState.get_rain_amount()
	_rain_particles.lifetime = 0.85
	_rain_particles.preprocess = 0.8
	_rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_particles.emission_box_extents = Vector3(8.5, 0.4, 9.5)
	_rain_particles.direction = Vector3(0.05, -1.0, 0.02)
	_rain_particles.spread = 2.0
	_rain_particles.initial_velocity_min = 12.0
	_rain_particles.initial_velocity_max = 15.0
	_rain_particles.gravity = Vector3.ZERO

	var drop := QuadMesh.new()
	drop.size = Vector2(0.016, 0.46)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = Color(0.68, 0.80, 0.96, 0.25)
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = dmat
	_rain_particles.mesh = drop
	add_child(_rain_particles)


func _setup_ambience() -> void:
	var amb := AudioStreamPlayer.new()
	var st := load("res://assets/audio/rain_ambience.wav") as AudioStreamWAV
	if st:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
		amb.stream = st
		amb.volume_db = -9.0
		amb.autoplay = true
	add_child(amb)


func _setup_player_and_hud() -> void:
	player = PlayerController.new()
	player.footstep_sfx = "res://assets/audio/footstep_wet.wav"
	add_child(player)
	player.set_pose(Vector3(0.0, 0.05, 5.2), 0.0, -7.0)
	player.set_flashlight_enabled(true, false)

	_title_cam = Camera3D.new()
	_title_cam.fov = 55.0
	add_child(_title_cam)
	_title_cam.look_at_from_position(Vector3(-2.6, 2.35, 5.8), Vector3(0.4, 1.0, -2.5), Vector3.UP)

	hud = GameHUD.new()
	add_child(hud)
	hud.bind_player(player)
	hud.play_pressed.connect(_on_play_pressed)
	hud.modal_closed.connect(_on_modal_closed)

	if GameState.has_started_game:
		_title_cam.current = false
		player.camera.current = true
		hud.show_title_mode(false)
		hud.show_area_intro("23:14 HRS  —  SITE 04", "OLD BANYAN LANE")
	else:
		_title_cam.current = true
		hud.show_title_mode(true)


func _process(delta: float) -> void:
	if _title_cam and _title_cam.current:
		_title_time += delta
		var x := -2.1 + sin(_title_time * 0.22) * 0.78
		var y := 2.22 + cos(_title_time * 0.16) * 0.12
		_title_cam.position = Vector3(x, y, 5.65)
		_title_cam.look_at(Vector3(0.35, 0.85, -2.4), Vector3.UP)


func _on_play_pressed() -> void:
	GameState.has_started_game = true
	_title_cam.current = false
	player.camera.current = true
	player.set_pose(Vector3(0.0, 0.05, 5.2), 0.0, -7.0)
	hud.show_title_mode(false)
	hud.refresh_objective()
	hud.show_area_intro("23:14 HRS  —  SITE 04", "OLD BANYAN LANE")
	_update_waypoint()


func _update_waypoint() -> void:
	if not GameState.has_key:
		GameState.active_waypoint_node = _key_ia
	elif not GameState.has_scrap:
		GameState.active_waypoint_node = _scrap_ia
	elif not GameState.has_folder:
		GameState.active_waypoint_node = _folder_ia
	else:
		GameState.active_waypoint_node = _car_ia


func _on_pickup_key() -> void:
	GameState.has_key = true
	GameState.play_sfx("res://assets/audio/clue_pickup.wav", -3.0)
	_key_node.visible = false
	_key_ia.enabled = false
	_key_ia.set_beacon_visible(false)
	GameState.add_clue(
		"brass_key",
		"Heavy Brass Key",
		"EVIDENCE 01  •  SITE 04",
		"Found half-buried near Marker 01. Teeth wiped clean—no rust despite the rain.",
		""
	)
	hud.show_clue_modal(
		"brass_key",
		"EVIDENCE 01  •  MARKER 01",
		"Heavy Brass Key",
		"A tarnished locker key left just inside the courtyard gate. Whoever dropped this left in a hurry—minutes ago, not hours.",
		""
	)


func _on_pickup_scrap() -> void:
	GameState.has_scrap = true
	GameState.play_sfx("res://assets/audio/clue_pickup.wav", -2.5)
	_scrap_node.visible = false
	_scrap_ia.enabled = false
	_scrap_ia.set_beacon_visible(false)
	GameState.add_clue(
		"torn_scrap",
		"Damp Torn Photo Scrap",
		"EVIDENCE 02  •  SITE 04",
		"Thick matte heirloom print. Woman in maroon silk saree & boy holding a brass compass. Jagged rip down the left edge.",
		"res://assets/textures/torn_scrap_clue.png"
	)
	hud.show_clue_modal(
		"torn_scrap",
		"EVIDENCE 02  •  MARKER 02",
		"Damp Torn Photo Scrap",
		"Heavy matte paper—older than any modern print. Half of an older woman's silk saree and a smiling boy holding a brass compass.\n\nWhy was this dumped at a routine break-in?",
		"res://assets/textures/torn_scrap_clue.png"
	)


func _on_pickup_folder() -> void:
	GameState.has_folder = true
	GameState.play_sfx("res://assets/audio/clue_pickup.wav", -3.0)
	_folder_node.visible = false
	_folder_ia.enabled = false
	_folder_ia.set_beacon_visible(false)
	GameState.add_clue(
		"case_folder",
		"Site 04 Field Folder",
		"EVIDENCE 03  •  SITE 04",
		"Routine dispatch log signed at 23:14 hrs. Side gate forced open, nothing reported stolen.",
		"res://assets/textures/case_memo.png"
	)
	hud.show_clue_modal(
		"case_folder",
		"EVIDENCE 03  •  MARKER 03",
		"Site 04 Field Folder",
		"Your night-shift dispatch log. Everything looks like a dead-end break-in—except that torn photograph.\n\nReturn to your sedan by the gate to head back to the office.",
		"res://assets/textures/case_memo.png"
	)


func _on_modal_closed(_mid: String) -> void:
	if GameState.site_clues_done():
		_car_ia.enabled = true
		_car_ia.set_beacon_visible(true)
	_update_waypoint()
	hud.refresh_objective()


func _on_leave_site() -> void:
	_car_ia.enabled = false
	GameState.save_progress()
	GameState.transition_to(GameState.OFFICE_SCENE, "office", "res://assets/audio/car_transition.wav", "RETURNING TO OFFICE — 00:08 HRS")
