extends SceneTree

var _out_dir := "/home/antigravity/the_torn_frame/tools/screenshots"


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
	# 1) Live Title Screen over Investigation Site 04
	change_scene_to_file("res://scenes/investigation_site.tscn")
	await _wait_frames(18)
	await _save("01_title_screen.png")

	# 2) Active gameplay view at Site 04 looking at Marker 01, 02, 03, crates, rain & sedan
	var site := current_scene
	site._on_play_pressed()
	await _wait_frames(10)
	await _save("02_site_gameplay.png")

	# 3) Move closer to Marker 02 damp torn scrap clue + show interaction prompt!
	site.player.set_pose(Vector3(0.55, 0.05, 0.72), -46.0, -24.0)
	await _wait_frames(8)
	await _save("03_site_scrap_clue.png")

	# 4) Detective Office Entrance view showing desk, lamp, rug, window, fan & half-torn poster board
	change_scene_to_file("res://scenes/detective_office.tscn")
	await _wait_frames(18)
	await _save("04_office_entrance.png")

	# 5) Bulletin board close-up BEFORE pinning scrap (subtle half-torn hook)
	var office := current_scene
	office._on_drop_folder()
	office._board_ia.set_beacon_visible(false)
	await office.player.cinematic_focus(Vector3(0.0, 1.62, -1.12), Vector3(0.0, 1.60, -2.74), 0.05)
	await _save("05_board_half_torn.png")

	# 6) Bulletin board REVEAL after pinning Site 04 torn scrap + Chapter 1 Complete card!
	office._torn_scrap_plane.visible = true
	office._reveal_pin.visible = true
	office.hud.show_reveal_caption("The jagged tear... it matches pixel for pixel.")
	office.hud.show_chapter_complete()
	await office.player.cinematic_focus(Vector3(-0.22, 1.56, -1.24), Vector3(0.28, 1.54, -2.74), 0.05)
	await _save("06_board_reveal.png")

	print("ALL SCREENSHOTS CAPTURED!")
	quit(0)
