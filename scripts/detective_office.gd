extends Node3D

var player: PlayerController
var hud: GameHUD

var _fan_node: Node3D
var _lamp_light: OmniLight3D
var _lamp_spot: SpotLight3D
var _lamp_on: bool = true
var _desk_folder: Node3D
var _desk_ia: Interactable
var _board_ia: Interactable
var _lamp_ia: Interactable
var _torn_scrap_plane: MeshInstance3D
var _poster_half_plane: MeshInstance3D
var _reveal_pin: MeshInstance3D


func _ready() -> void:
	GameState.current_area = "office"
	_setup_environment()
	_build_room()
	_build_furniture_and_board()
	_setup_ambience()
	_setup_player_and_hud()


func _make_pbr(albedo_path: String, normal_path: String = "", rough_path: String = "",
               uv_scale := Vector3(1, 1, 1), rough_val: float = 0.72) -> StandardMaterial3D:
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


func _add_static_box(size: Vector3, pos: Vector3, mat: Material = null) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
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
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.032, 0.048)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.25, 0.30)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_room() -> void:
	# Room interior: X in [-3.1, 3.1], Z in [-2.8, 2.8], Y in [0, 3.05]
	var floor_mat := _make_pbr(
		"res://assets/textures/walnut_wood_albedo.png",
		"res://assets/textures/walnut_wood_normal.png",
		"res://assets/textures/walnut_wood_rough.png",
		Vector3(3.0, 2.8, 1)
	)
	_add_static_box(Vector3(6.6, 0.2, 6.0), Vector3(0, -0.1, 0), floor_mat)

	var plaster := _make_pbr(
		"res://assets/textures/office_plaster_albedo.png",
		"res://assets/textures/office_plaster_normal.png",
		"res://assets/textures/office_plaster_rough.png",
		Vector3(2.8, 1.4, 1)
	)
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.11, 0.075, 0.05)
	trim_mat.roughness = 0.55

	# Walls
	_add_static_box(Vector3(6.6, 3.15, 0.2), Vector3(0, 1.55, -2.9), plaster)  # North focal wall (bulletin board)
	_add_static_box(Vector3(6.6, 3.15, 0.2), Vector3(0, 1.55, 2.9), plaster)   # South behind spawn
	_add_static_box(Vector3(0.2, 3.15, 6.0), Vector3(-3.2, 1.55, 0), plaster)  # West window wall
	_add_static_box(Vector3(0.2, 3.15, 6.0), Vector3(3.2, 1.55, 0), plaster)   # East storage wall

	# Ceiling
	var ceil_mat := StandardMaterial3D.new()
	ceil_mat.albedo_color = Color(0.22, 0.21, 0.19)
	ceil_mat.roughness = 0.92
	_add_static_box(Vector3(6.6, 0.2, 6.0), Vector3(0, 3.15, 0), ceil_mat)

	# Dark walnut baseboards around lower perimeter
	_add_static_box(Vector3(6.2, 0.16, 0.04), Vector3(0, 0.08, -2.78), trim_mat)
	_add_static_box(Vector3(0.04, 0.16, 5.6), Vector3(-3.08, 0.08, 0), trim_mat)
	_add_static_box(Vector3(0.04, 0.16, 5.6), Vector3(3.08, 0.08, 0), trim_mat)

	# Vintage Persian rug centered under desk
	var rug_mat := StandardMaterial3D.new()
	rug_mat.albedo_texture = load("res://assets/textures/vintage_rug.png")
	rug_mat.roughness = 0.92
	var rug := MeshInstance3D.new()
	var rm := PlaneMesh.new()
	rm.size = Vector2(3.6, 2.4)
	rm.material = rug_mat
	rug.mesh = rm
	rug.position = Vector3(0, 0.01, -0.35)
	add_child(rug)


func _build_furniture_and_board() -> void:
	# 1) Rotating colonial ceiling fan
	_fan_node = _spawn_glb("res://assets/models/ceiling_fan.glb", Vector3(0, 2.78, 0.0))

	# 2) Rainy night Venetian window on left wall (rot 90 deg puts frame & slats in front of rainy city backdrop!)
	_spawn_glb("res://assets/models/venetian_window.glb", Vector3(-2.98, 1.56, -0.25), Vector3(0, 90, 0))
	# Cool rainy moonlight streaming softly from window across desk & rug
	var moon_spot := SpotLight3D.new()
	moon_spot.position = Vector3(-2.55, 1.92, -0.25)
	moon_spot.look_at_from_position(Vector3(-2.55, 1.92, -0.25), Vector3(0.2, 0.72, -0.45), Vector3.UP)
	moon_spot.light_color = Color(0.45, 0.68, 0.98)
	moon_spot.light_energy = 1.9
	moon_spot.spot_range = 8.5
	moon_spot.spot_angle = 52.0
	moon_spot.spot_angle_attenuation = 1.6
	moon_spot.shadow_enabled = false
	add_child(moon_spot)

	# 3) Detective Desk + Chair (pushed naturally off-center so bulletin board poster is 100% unobstructed!)
	_spawn_glb("res://assets/models/office_desk.glb", Vector3(0, 0, -0.55), Vector3(0, 0, 0))
	_add_static_box(Vector3(1.72, 0.80, 0.88), Vector3(0, 0.40, -0.55))
	_spawn_glb("res://assets/models/office_chair.glb", Vector3(0.68, 0, -1.35), Vector3(0, -34, 0))

	# Banker's desk lamp (on left-back edge of desk)
	_spawn_glb("res://assets/models/desk_lamp.glb", Vector3(-0.56, 0.785, -0.68), Vector3(0, 28, 0))
	_lamp_light = OmniLight3D.new()
	_lamp_light.position = Vector3(-0.48, 1.12, -0.56)
	_lamp_light.light_color = Color(1.0, 0.74, 0.36)
	_lamp_light.light_energy = 1.65
	_lamp_light.omni_range = 4.8
	_lamp_light.omni_attenuation = 1.6
	_lamp_light.shadow_enabled = true
	add_child(_lamp_light)

	_lamp_spot = SpotLight3D.new()
	_lamp_spot.position = Vector3(-0.52, 1.12, -0.62)
	_lamp_spot.rotation_degrees = Vector3(-72, -18, 0)
	_lamp_spot.light_color = Color(1.0, 0.76, 0.38)
	_lamp_spot.light_energy = 2.0
	_lamp_spot.spot_range = 3.0
	_lamp_spot.spot_angle = 52.0
	add_child(_lamp_spot)

	_lamp_ia = Interactable.new()
	_lamp_ia.position = Vector3(-0.56, 1.05, -0.68)
	_lamp_ia.action_label = "TOGGLE LAMP"
	_lamp_ia.interact_id = "desk_lamp"
	_lamp_ia.interact_range = 2.8
	_lamp_ia.interacted.connect(_on_toggle_lamp)
	add_child(_lamp_ia)

	# Desk coffee mug + vintage rotary telephone
	_spawn_glb("res://assets/models/coffee_mug.glb", Vector3(0.56, 0.785, -0.44), Vector3(0, -40, 0))
	_spawn_glb("res://assets/models/vintage_phone.glb", Vector3(0.52, 0.785, -0.74), Vector3(0, 22, 0))

	# Desk Folder Drop Spot (Task 4) — subtle refined ring on leather blotter
	_desk_folder = _spawn_glb("res://assets/models/case_folder.glb", Vector3(-0.02, 0.788, -0.48), Vector3(0, -8, 0), Vector3(1.12, 1.12, 1.12))
	_desk_folder.visible = GameState.folder_dropped

	_desk_ia = Interactable.new()
	_desk_ia.position = Vector3(-0.02, 0.89, -0.46)
	_desk_ia.action_label = "PLACE CASE FOLDER"
	_desk_ia.interact_id = "drop_folder"
	_desk_ia.interact_range = 3.0
	_desk_ia.enabled = not GameState.folder_dropped
	_desk_ia.attach_beacon_ring(0.20, -0.09, Color(1.0, 0.76, 0.30, 0.65))
	_desk_ia.set_beacon_visible(not GameState.folder_dropped)
	_desk_ia.interacted.connect(_on_drop_folder)
	add_child(_desk_ia)

	# 4) Bookshelf & Filing Cabinets along side walls
	_spawn_glb("res://assets/models/bookshelf.glb", Vector3(-2.32, 0, -2.55), Vector3(0, 0, 0))
	_spawn_glb("res://assets/models/filing_cabinet.glb", Vector3(2.68, 0, -1.65), Vector3(0, 90, 0))
	_spawn_glb("res://assets/models/filing_cabinet.glb", Vector3(2.68, 0, -0.95), Vector3(0, 90, 0))
	_add_static_box(Vector3(0.7, 1.4, 1.5), Vector3(2.68, 0.7, -1.3))

	# 5) CENTERPIECE CORK BULLETIN BOARD on focal north wall (Z=-2.74, facing +Z!)
	var board_pos := Vector3(0.0, 1.62, -2.74)
	_spawn_glb("res://assets/models/bulletin_board.glb", board_pos, Vector3(0, 0, 0))

	# Balanced warm gallery spotlight — reveals map, memo, cork, and family portrait WITHOUT blowing highlights!
	var board_spot := SpotLight3D.new()
	board_spot.position = Vector3(0.0, 2.58, -0.82)
	board_spot.look_at_from_position(Vector3(0.0, 2.58, -0.82), Vector3(0.0, 1.58, -2.74), Vector3.UP)
	board_spot.light_color = Color(1.0, 0.90, 0.76)
	board_spot.light_energy = 1.25
	board_spot.spot_range = 5.2
	board_spot.spot_angle = 48.0
	board_spot.spot_angle_attenuation = 1.5
	board_spot.shadow_enabled = false
	add_child(board_spot)

	# HALF-TORN FAMILY POSTER mounted directly at center of the cork board!
	var poster_mat := StandardMaterial3D.new()
	poster_mat.albedo_texture = load("res://assets/textures/family_poster_half.png")
	poster_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	poster_mat.alpha_scissor_threshold = 0.5
	poster_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	poster_mat.roughness = 0.88
	_poster_half_plane = MeshInstance3D.new()
	var pq := PlaneMesh.new()
	pq.size = Vector2(0.72, 0.96)
	pq.material = poster_mat
	_poster_half_plane.mesh = pq
	_poster_half_plane.position = board_pos + Vector3(0.0, 0.0, 0.036)
	_poster_half_plane.rotation_degrees = Vector3(90, 0, 0)
	add_child(_poster_half_plane)

	# MATCHING TORN SCRAP FROM SITE 04 (exact pixel ratio aligned beside the jagged tear!)
	var scrap_mat := StandardMaterial3D.new()
	scrap_mat.albedo_texture = load("res://assets/textures/torn_scrap_clue.png")
	scrap_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	scrap_mat.alpha_scissor_threshold = 0.5
	scrap_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	scrap_mat.roughness = 0.85
	_torn_scrap_plane = MeshInstance3D.new()
	var sq := PlaneMesh.new()
	sq.size = Vector2(406.0 / 768.0 * 0.72, 480.0 / 1024.0 * 0.96)
	sq.material = scrap_mat
	_torn_scrap_plane.mesh = sq
	var exact_offset := Vector3(
		((346.0 + 752.0) * 0.5 - 384.0) / 768.0 * 0.72,
		(512.0 - (491.0 + 971.0) * 0.5) / 1024.0 * 0.96,
		0.042
	)
	_torn_scrap_plane.position = board_pos + exact_offset + Vector3(0.030, 0.0, 0.0)
	_torn_scrap_plane.rotation_degrees = Vector3(90, 0, -1.8)
	_torn_scrap_plane.visible = GameState.scrap_pinned
	add_child(_torn_scrap_plane)

	# Tiny red pushpin appearing when scrap is pinned
	var pin_mesh := CylinderMesh.new()
	pin_mesh.top_radius = 0.014
	pin_mesh.bottom_radius = 0.014
	pin_mesh.height = 0.022
	var pin_mat := StandardMaterial3D.new()
	pin_mat.albedo_color = Color(0.84, 0.14, 0.10)
	pin_mesh.material = pin_mat
	_reveal_pin = MeshInstance3D.new()
	_reveal_pin.mesh = pin_mesh
	_reveal_pin.position = board_pos + exact_offset + Vector3(0.06, 0.17, 0.052)
	_reveal_pin.rotation_degrees = Vector3(90, 0, 0)
	_reveal_pin.visible = GameState.scrap_pinned
	add_child(_reveal_pin)

	# Interactive trigger for Bulletin Board (no giant ring floating over poster!)
	_board_ia = Interactable.new()
	_board_ia.position = board_pos + Vector3(0.0, -0.04, 0.18)
	_board_ia.action_label = "EXAMINE POSTER"
	_board_ia.interact_id = "bulletin_board"
	_board_ia.interact_range = 3.8
	_board_ia.attach_beacon_ring(0.18, -0.58, Color(1.0, 0.74, 0.28, 0.70))
	_board_ia.set_beacon_visible(false)
	_board_ia.interacted.connect(_on_examine_board)
	add_child(_board_ia)


func _setup_ambience() -> void:
	var amb := AudioStreamPlayer.new()
	var st := load("res://assets/audio/office_ambience.wav") as AudioStreamWAV
	if st:
		st.loop_mode = AudioStreamWAV.LOOP_FORWARD
		st.loop_end = int(st.get_length() * st.mix_rate)
		amb.stream = st
		amb.volume_db = -7.0
		amb.autoplay = true
	add_child(amb)


func _setup_player_and_hud() -> void:
	player = PlayerController.new()
	player.footstep_sfx = "res://assets/audio/footstep_wood.wav"
	add_child(player)
	# Spawn facing directly at desk + bulletin board & half-torn family poster behind it!
	player.set_pose(Vector3(0.0, 0.05, 1.85), 0.0, -5.0)
	player.camera.current = true

	hud = GameHUD.new()
	add_child(hud)
	hud.bind_player(player)
	hud.show_title_mode(false)
	hud.explore_pressed.connect(func() -> void:
		player.release_cinematic(Vector3(0.0, 0.05, -0.05), 0.0, -2.0)
		hud.refresh_objective()
	)
	hud.refresh_objective()


func _process(delta: float) -> void:
	if _fan_node:
		_fan_node.rotate_y(delta * 1.15)


func _on_toggle_lamp() -> void:
	_lamp_on = not _lamp_on
	_lamp_light.visible = _lamp_on
	_lamp_spot.visible = _lamp_on
	GameState.play_sfx("res://assets/audio/lamp_click.wav", -2.0)


func _on_drop_folder() -> void:
	GameState.folder_dropped = true
	GameState.play_sfx("res://assets/audio/clue_pickup.wav", -5.0)
	_desk_folder.visible = true
	_desk_ia.enabled = false
	_desk_ia.set_beacon_visible(false)
	_board_ia.set_beacon_visible(true)
	_board_ia.action_label = "EXAMINE BOARD"
	hud.refresh_objective()


func _on_examine_board() -> void:
	if GameState.scrap_pinned:
		hud.show_clue_modal(
			"board_revisit",
			"BULLETIN BOARD  •  ARCHIVED PHOTO",
			"The Torn Family Poster",
			"Both torn edges share the exact same grain and jagged diagonal fiber rip. Whoever removed this half left the boy holding a brass compass behind at Site 04.",
			"res://assets/textures/family_poster_half.png",
			"CLOSE"
		)
		return

	_board_ia.enabled = false
	_board_ia.set_beacon_visible(false)
	GameState.board_inspected = true

	# Cinematic slow push-in toward the half-torn family poster on the bulletin board
	await player.cinematic_focus(Vector3(-0.18, 1.56, -1.28), Vector3(0.06, 1.54, -2.74), 1.25)
	hud.show_reveal_caption("Wait... that half-torn poster has been on my wall for months.")
	await get_tree().create_timer(1.75).timeout

	# Pin the damp torn scrap from Site 04 smoothly right next to the tear seam!
	GameState.scrap_pinned = true
	GameState.chapter_done = true
	GameState.play_sfx("res://assets/audio/paper_pin.wav", -1.0)
	_torn_scrap_plane.visible = true
	_reveal_pin.visible = true

	var target_pos := _torn_scrap_plane.position
	_torn_scrap_plane.position = target_pos + Vector3(0.28, -0.05, 0.22)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_torn_scrap_plane, "position", target_pos, 0.85)
	await tw.finished

	GameState.play_sfx("res://assets/audio/mystery_sting.wav", -1.5)
	hud.show_reveal_caption("The jagged tear... it matches pixel for pixel.")
	await get_tree().create_timer(0.8).timeout

	hud.refresh_objective()
	hud.show_chapter_complete()
	_board_ia.enabled = true
	_board_ia.action_label = "INSPECT POSTER"
