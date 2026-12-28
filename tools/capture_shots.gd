extends SceneTree

var _out_dir := "/home/antigravity/the_torn_frame/tools/screenshots_v2"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run_all")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _save(name: String) -> void:
	await _wait_frames(6)
	var img := root.get_texture().get_image()
	var path := _out_dir.path_join(name)
	img.save_png(path)
	print("SHOT SAVED: " + path + " (%dx%d)" % [img.get_width(), img.get_height()])


func _run_all() -> void:
	# 1) Editorial Main Menu over live rainy Site 04 with moonlit sky & halos
	change_scene_to_file("res://scenes/investigation_site.tscn")
	await _wait_frames(18)
	await _save("01_main_menu.png")

	var site := current_scene
	# 2) How To Play Controls Guide
	site.hud._title_root.visible = false
	site.hud._howto_root.visible = true
	await _save("02_how_to_play.png")

	# 3) Settings Menu
	site.hud._howto_root.visible = false
	site.hud._settings_root.visible = true
	await _save("03_settings.png")

	# 4) Active gameplay at Site 04 with minimal HUD, waypoint, moonlit sky, halos
	site.hud._settings_root.visible = false
	site._on_play_pressed()
	await _wait_frames(14)
	await _save("04_site_gameplay.png")

	# 5) Inspecting Marker 02 damp scrap with Flashlight ON & sleek interact prompt
	site.player.set_flashlight_enabled(true, true)
	site.player.set_pose(Vector3(0.55, 0.05, 0.72), -46.0, -24.0)
	await _wait_frames(8)
	await _save("05_site_scrap_clue.png")

	# 6) Pause Menu
	site.hud._open_pause_menu()
	await _save("06_pause_menu.png")

	# 7) Detective Office entrance with refined markers, dust motes, lamp, Venetian blinds
	change_scene_to_file("res://scenes/detective_office.tscn")
	await _wait_frames(18)
	await _save("07_office_entrance.png")

	# 8) Bulletin board REVEAL with editorial Chapter 1 card
	var office := current_scene
	office._on_drop_folder()
	office._board_ia.set_beacon_visible(false)
	office._torn_scrap_plane.visible = true
	office._reveal_pin.visible = true
	office.hud.show_reveal_caption("The jagged tear... it matches pixel for pixel.")
	office.hud.show_chapter_complete()
	await office.player.cinematic_focus(Vector3(-0.22, 1.56, -1.24), Vector3(0.28, 1.54, -2.74), 0.05)
	await _save("08_board_reveal.png")

	print("ALL V2 SCREENSHOTS CAPTURED!")
	quit(0)
