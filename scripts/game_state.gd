extends Node

signal state_changed
signal clue_collected(clue_data: Dictionary)

const SITE_SCENE := "res://scenes/investigation_site.tscn"
const OFFICE_SCENE := "res://scenes/detective_office.tscn"

var has_started_game: bool = false
var current_area: String = "site"  # "site" or "office"

# Site 04 tutorial progress
var has_key: bool = false
var has_scrap: bool = false
var has_folder: bool = false

# Office progress
var folder_dropped: bool = false
var board_inspected: bool = false
var scrap_pinned: bool = false
var chapter_done: bool = false

# Audio preference
var muted: bool = false

# Collected clue journal records
var clues: Array[Dictionary] = []

var _sfx_player: AudioStreamPlayer
var _transition_layer: CanvasLayer
var _fade_rect: ColorRect
var _is_transitioning: bool = false


func _ready() -> void:
	_sfx_player = AudioStreamPlayer.new()
	add_child(_sfx_player)

	_transition_layer = CanvasLayer.new()
	_transition_layer.layer = 90
	add_child(_transition_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.01, 0.015, 0.025, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_layer.add_child(_fade_rect)


func reset_game() -> void:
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
	state_changed.emit()
	transition_to(SITE_SCENE, "site", "")


func set_muted(value: bool) -> void:
	muted = value
	AudioServer.set_bus_mute(0, muted)
	state_changed.emit()


func play_sfx(path: String, volume_db: float = -4.0) -> void:
	if muted:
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
	clue_collected.emit(entry)
	state_changed.emit()


func site_clues_done() -> bool:
	return has_key and has_scrap and has_folder


func get_objective() -> Dictionary:
	if current_area == "site":
		if not has_key:
			return {
				"eyebrow": "TASK 1 / 4  •  OLD BANYAN LANE",
				"text": "Inspect Marker 01 — retrieve the brass key",
				"hint": "Drag left pad to walk • Swipe right to look",
			}
		if not has_scrap:
			return {
				"eyebrow": "TASK 2 / 4  •  OLD BANYAN LANE",
				"text": "Inspect Marker 02 — examine the torn paper",
				"hint": "Follow the crate light & tap the action button",
			}
		if not has_folder:
			return {
				"eyebrow": "TASK 3 / 4  •  OLD BANYAN LANE",
				"text": "Inspect Marker 03 — collect the field folder",
				"hint": "Past the caution barricade ahead",
			}
		return {
			"eyebrow": "TASK 4 / 4  •  WRAP UP",
			"text": "Return to your sedan at the gate",
			"hint": "Walk toward the headlights to head back to the office",
		}
	else:
		if not folder_dropped:
			return {
				"eyebrow": "OFFICE  •  NIGHT HUB",
				"text": "Place the case folder onto your desk",
				"hint": "Walk to the glowing green lamp",
			}
		if not scrap_pinned:
			return {
				"eyebrow": "OFFICE  •  MYSTERY HOOK",
				"text": "Check the bulletin board behind your desk",
				"hint": "Look closely at the half-torn family poster",
			}
		return {
			"eyebrow": "CHAPTER 1 COMPLETE",
			"text": "The torn scrap matches the family poster",
			"hint": "Explore freely or open Files to review clues",
		}


func transition_to(scene_path: String, area_name: String, sfx_path: String = "res://assets/audio/car_transition.wav") -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if sfx_path != "":
		play_sfx(sfx_path, -2.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.75)
	await tw.finished
	current_area = area_name
	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame
	await get_tree().process_frame
	state_changed.emit()
	var tw2 := create_tween()
	tw2.tween_property(_fade_rect, "color:a", 0.0, 0.85)
	await tw2.finished
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false
