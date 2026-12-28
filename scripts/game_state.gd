extends Node

signal state_changed
signal settings_changed
signal clue_collected(clue_data: Dictionary)

const SITE_SCENE := "res://scenes/investigation_site.tscn"
const OFFICE_SCENE := "res://scenes/detective_office.tscn"
const SETTINGS_PATH := "user://settings.cfg"
const SAVE_PATH := "user://save.cfg"

# Graphics presets: 0 = Performance (mobile default), 1 = Balanced, 2 = High
var quality: int = 0
var master_volume: float = 0.85
var muted: bool = false
var look_sensitivity: float = 1.0  # Multiplier on base sensitivity
var invert_y: bool = false
var show_waypoints: bool = true
var show_fps: bool = false
var seen_tutorial_card: bool = false

# Progress state
var has_started_game: bool = false
var current_area: String = "site"  # "site" or "office"
var has_key: bool = false
var has_scrap: bool = false
var has_folder: bool = false
var folder_dropped: bool = false
var board_inspected: bool = false
var scrap_pinned: bool = false
var chapter_done: bool = false
var clues: Array[Dictionary] = []

# Shared loaded noir fonts
var font_display: Font
var font_mono: Font
var font_mono_bold: Font
var font_body: Font

# Audio, loading & fade transition
var _sfx_player: AudioStreamPlayer
var _transition_layer: CanvasLayer
var _loading_root: Control
var _loading_bar: ColorRect
var _loading_title: Label
var _loading_quote: Label
var _is_transitioning: bool = false

# Tracked active objective node for subtle waypoint diamond
var active_waypoint_node: Node3D = null


func _ready() -> void:
	_load_fonts()
	_load_settings()
	_apply_audio_settings()
	_apply_graphics_settings()

	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	_build_loading_overlay()


func _load_fonts() -> void:
	if ResourceLoader.exists("res://assets/fonts/Cinzel-Regular.ttf"):
		var f := load("res://assets/fonts/Cinzel-Regular.ttf") as FontFile
		var fv := FontVariation.new()
		fv.base_font = f
		fv.spacing_glyph = 2
		fv.variation_opentype = {2003265652: 500}  # wght = 500 Medium
		font_display = fv
	if ResourceLoader.exists("res://assets/fonts/CourierPrime-Regular.ttf"):
		font_mono = load("res://assets/fonts/CourierPrime-Regular.ttf")
	if ResourceLoader.exists("res://assets/fonts/CourierPrime-Bold.ttf"):
		font_mono_bold = load("res://assets/fonts/CourierPrime-Bold.ttf")
	if ResourceLoader.exists("res://assets/fonts/SourceSans3.ttf"):
		var sf := load("res://assets/fonts/SourceSans3.ttf") as FontFile
		var sfv := FontVariation.new()
		sfv.base_font = sf
		sfv.variation_opentype = {2003265652: 500}  # wght = 500 readable on phones
		font_body = sfv


func _build_loading_overlay() -> void:
	_transition_layer = CanvasLayer.new()
	_transition_layer.layer = 95
	add_child(_transition_layer)

	_loading_root = Control.new()
	_loading_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_root.modulate.a = 0.0
	_loading_root.visible = false
	_transition_layer.add_child(_loading_root)

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.036, 0.048, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_root.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -280
	vbox.offset_right = 280
	vbox.offset_top = -54
	vbox.offset_bottom = 54
	vbox.add_theme_constant_override("separation", 12)
	_loading_root.add_child(vbox)

	_loading_title = Label.new()
	_loading_title.text = "LOADING CASE FILE..."
	_loading_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_title.add_theme_font_size_override("font_size", 14)
	_loading_title.add_theme_color_override("font_color", Color(0.80, 0.66, 0.40))
	if font_mono:
		_loading_title.add_theme_font_override("font", font_mono)
	vbox.add_child(_loading_title)

	var track := ColorRect.new()
	track.color = Color(0.92, 0.89, 0.82, 0.14)
	track.custom_minimum_size = Vector2(360, 2)
	track.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(track)

	_loading_bar = ColorRect.new()
	_loading_bar.color = Color(0.80, 0.65, 0.37)
	_loading_bar.size = Vector2(20, 2)
	track.add_child(_loading_bar)

	_loading_quote = Label.new()
	_loading_quote.text = "“Some photographs outlive the people who tore them.”"
	_loading_quote.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_quote.add_theme_font_size_override("font_size", 14)
	_loading_quote.add_theme_color_override("font_color", Color(0.72, 0.74, 0.78, 0.82))
	if font_body:
		_loading_quote.add_theme_font_override("font", font_body)
	vbox.add_child(_loading_quote)


# ---------- SETTINGS PERSISTENCE ----------
func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	quality = clampi(int(cfg.get_value("graphics", "quality", 0)), 0, 2)
	master_volume = clampf(float(cfg.get_value("audio", "volume", 0.85)), 0.0, 1.0)
	muted = bool(cfg.get_value("audio", "muted", false))
	look_sensitivity = clampf(float(cfg.get_value("controls", "sensitivity", 1.0)), 0.4, 2.2)
	invert_y = bool(cfg.get_value("controls", "invert_y", false))
	show_waypoints = bool(cfg.get_value("ui", "waypoints", true))
	show_fps = bool(cfg.get_value("ui", "show_fps", false))
	seen_tutorial_card = bool(cfg.get_value("ui", "seen_tutorial", false))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", quality)
	cfg.set_value("audio", "volume", master_volume)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("controls", "sensitivity", look_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("ui", "waypoints", show_waypoints)
	cfg.set_value("ui", "show_fps", show_fps)
	cfg.set_value("ui", "seen_tutorial", seen_tutorial_card)
	cfg.save(SETTINGS_PATH)
	_apply_audio_settings()
	_apply_graphics_settings()
	settings_changed.emit()


func _apply_audio_settings() -> void:
	AudioServer.set_bus_mute(0, muted or master_volume <= 0.01)
	AudioServer.set_bus_volume_db(0, linear_to_db(max(master_volume, 0.001)))


func _apply_graphics_settings() -> void:
	var vp := get_viewport()
	if not vp:
		return
	match quality:
		0:  # Performance — smooth mobile default
			vp.scaling_3d_scale = 0.82
			vp.msaa_3d = Viewport.MSAA_DISABLED
		1:  # Balanced
			vp.scaling_3d_scale = 0.95
			vp.msaa_3d = Viewport.MSAA_DISABLED
		2:  # High
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X


func get_rain_amount() -> int:
	match quality:
		0: return 75
		1: return 130
		_: return 200


# ---------- SAVE / CONTINUE ----------
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state", "area", current_area)
	cfg.set_value("state", "has_key", has_key)
	cfg.set_value("state", "has_scrap", has_scrap)
	cfg.set_value("state", "has_folder", has_folder)
	cfg.set_value("state", "folder_dropped", folder_dropped)
	cfg.set_value("state", "board_inspected", board_inspected)
	cfg.set_value("state", "scrap_pinned", scrap_pinned)
	cfg.set_value("state", "chapter_done", chapter_done)
	cfg.set_value("state", "clues", clues)
	cfg.save(SAVE_PATH)


func load_progress() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	current_area = str(cfg.get_value("state", "area", "site"))
	has_key = bool(cfg.get_value("state", "has_key", false))
	has_scrap = bool(cfg.get_value("state", "has_scrap", false))
	has_folder = bool(cfg.get_value("state", "has_folder", false))
	folder_dropped = bool(cfg.get_value("state", "folder_dropped", false))
	board_inspected = bool(cfg.get_value("state", "board_inspected", false))
	scrap_pinned = bool(cfg.get_value("state", "scrap_pinned", false))
	chapter_done = bool(cfg.get_value("state", "chapter_done", false))
	var saved_clues = cfg.get_value("state", "clues", [])
	clues.clear()
	if saved_clues is Array:
		for c in saved_clues:
			if c is Dictionary:
				clues.append(c)
	return true


func continue_saved_game() -> void:
	if not load_progress():
		start_new_game()
		return
	has_started_game = true
	var scene := OFFICE_SCENE if current_area == "office" else SITE_SCENE
	transition_to(scene, current_area, "", "RESUMING FILE — " + ("OFFICE" if current_area == "office" else "OLD BANYAN LANE"))


func start_new_game() -> void:
	has_started_game = true
	current_area = "site"
	has_key = false
	has_scrap = false
	has_folder = false
	folder_dropped = false
	board_inspected = false
	scrap_pinned = false
	chapter_done = false
	clues.clear()
	save_progress()
	state_changed.emit()
	transition_to(SITE_SCENE, "site", "", "OPENING SITE 04 — 23:14 HRS")


func return_to_main_menu() -> void:
	save_progress()
	has_started_game = false
	transition_to(SITE_SCENE, "site", "", "RETURNING TO MENU")


func reset_game() -> void:
	start_new_game()


func set_muted(value: bool) -> void:
	muted = value
	save_settings()


func play_sfx(path: String, volume_db: float = -4.0) -> void:
	if muted or master_volume <= 0.01:
		return
	var stream := load(path) as AudioStream
	if stream:
		_sfx_player.stream = stream
		_sfx_player.volume_db = volume_db
		_sfx_player.play()


func add_clue(id: String, title: String, subtitle: String, description: String, tex_path: String = "") -> void:
	for c in clues:
		if c.id == id:
			return
	var entry := {
		"id": id,
		"title": title,
		"subtitle": subtitle,
		"description": description,
		"texture": tex_path,
	}
	clues.append(entry)
	save_progress()
	clue_collected.emit(entry)
	state_changed.emit()


func site_clues_done() -> bool:
	return has_key and has_scrap and has_folder


func get_objective() -> Dictionary:
	if current_area == "site":
		if not has_key:
			return {
				"eyebrow": "01 / 04  —  OLD BANYAN LANE",
				"text": "Retrieve the brass key at Marker 01",
				"hint": "Follow the diamond marker ahead-left",
			}
		if not has_scrap:
			return {
				"eyebrow": "02 / 04  —  OLD BANYAN LANE",
				"text": "Inspect the torn paper at Marker 02",
				"hint": "Near the stacked crates on the right",
			}
		if not has_folder:
			return {
				"eyebrow": "03 / 04  —  OLD BANYAN LANE",
				"text": "Collect the field folder at Marker 03",
				"hint": "On the wooden crate past the barricade",
			}
		return {
			"eyebrow": "04 / 04  —  WRAP UP",
			"text": "Return to your sedan at the gate",
			"hint": "Head toward the headlights",
		}
	else:
		if not folder_dropped:
			return {
				"eyebrow": "OFFICE  —  NIGHT HUB",
				"text": "Place the case folder on your desk",
				"hint": "Walk up to the green banker's lamp",
			}
		if not scrap_pinned:
			return {
				"eyebrow": "OFFICE  —  BOARD",
				"text": "Examine the bulletin board poster",
				"hint": "Look behind your desk at the half-torn photo",
			}
		return {
			"eyebrow": "CHAPTER I COMPLETE",
			"text": "Explore the office or inspect the board",
			"hint": "Check desk props & Files anytime",
		}


# Non-blocking threaded scene transition with minimal noir loading bar
func transition_to(scene_path: String, area_name: String, sfx_path: String = "res://assets/audio/car_transition.wav", label_text: String = "LOADING...") -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	active_waypoint_node = null
	if sfx_path != "":
		play_sfx(sfx_path, -2.0)

	_loading_title.text = label_text
	_loading_quote.text = "“Every torn frame hides a name.”" if area_name == "office" else "“23:14 hrs. Old Banyan Lane courtyard.”"
	_loading_bar.size.x = 18.0
	_loading_root.visible = true
	_loading_root.mouse_filter = Control.MOUSE_FILTER_STOP

	var tw := create_tween()
	tw.tween_property(_loading_root, "modulate:a", 1.0, 0.35)
	await tw.finished

	current_area = area_name
	var err := ResourceLoader.load_threaded_request(scene_path)
	if err == OK:
		var prog := []
		while true:
			var status := ResourceLoader.load_threaded_get_status(scene_path, prog)
			var pct: float = prog[0] if prog.size() > 0 else 0.3
			_loading_bar.size.x = max(24.0, 360.0 * clampf(pct, 0.1, 0.96))
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				break
			if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				break
			await get_tree().process_frame
		_loading_bar.size.x = 360.0
		var packed := ResourceLoader.load_threaded_get(scene_path) as PackedScene
		if packed:
			get_tree().change_scene_to_packed(packed)
		else:
			get_tree().change_scene_to_file(scene_path)
	else:
		get_tree().change_scene_to_file(scene_path)

	# Allow 2 warmup frames behind loading screen so Android GLES3 finishes shader bind cleanly
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	state_changed.emit()
	_apply_graphics_settings()

	var tw2 := create_tween()
	tw2.tween_property(_loading_root, "modulate:a", 0.0, 0.50)
	await tw2.finished
	_loading_root.visible = false
	_loading_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false
