class_name GameHUD
extends CanvasLayer

signal play_pressed
signal interact_pressed
signal modal_closed(modal_id: String)
signal replay_pressed
signal explore_pressed

const INK := Color(0.035, 0.042, 0.056, 0.88)
const INK_DEEP := Color(0.025, 0.030, 0.040, 0.94)
const IVORY := Color(0.93, 0.90, 0.83, 1.0)
const MUTED := Color(0.77, 0.79, 0.81, 0.96)
const BRASS := Color(0.80, 0.65, 0.37, 1.0)
const HAIRLINE := Color(0.93, 0.90, 0.83, 0.16)
const BRASS_LINE := Color(0.80, 0.65, 0.37, 0.42)

var player: PlayerController

# Overlays
var _title_root: Control
var _continue_btn: Button
var _hud_root: Control
var _pause_root: Control
var _settings_root: Control
var _howto_root: Control
var _files_drawer: Control
var _files_list: VBoxContainer
var _clue_modal: Control
var _chapter_panel: Control
var _reveal_banner: Control
var _intro_banner: Control

# Settings return target ("title" or "pause")
var _settings_caller: String = "title"
var _howto_caller: String = "title"
var _howto_from_start: bool = false

# HUD labels/widgets
var _obj_eyebrow: Label
var _obj_text: Label
var _obj_hint: Label
var _fps_label: Label
var _reticle_dot: ColorRect
var _reticle_diamond: NoirIcon
var _torch_btn: Button
var _torch_icon: NoirIcon
var _files_badge: Label
var _interact_card: Button
var _interact_verb: Label
var _interact_name: Label
var _waypoint_root: Control
var _waypoint_dist: Label

# Intro card
var _intro_eyebrow: Label
var _intro_title: Label

# Virtual joystick (subtle floating indicator)
var _joy_base: Panel
var _joy_knob: Panel
var _joy_default_pos: Vector2 = Vector2(54, -170)
var _joy_center: Vector2 = Vector2.ZERO
var _joy_radius: float = 56.0
var _joy_touch_idx: int = -1
var _look_touch_idx: int = -1
var _last_look_pos: Vector2 = Vector2.ZERO

# Clue modal controls
var _clue_title: Label
var _clue_sub: Label
var _clue_body: Label
var _clue_img: TextureRect
var _clue_btn: Button
var _active_modal_id: String = ""

# Reveal caption
var _reveal_label: Label

# Settings controls
var _vol_slider: HSlider
var _vol_val: Label
var _sens_slider: HSlider
var _sens_val: Label
var _mute_btn: Button
var _inv_btn: Button
var _wp_btn: Button
var _fps_btn: Button
var _qual_btns: Array[Button] = []


func _ready() -> void:
	layer = 20
	_build_title_menu()
	_build_hud()
	_build_pause_menu()
	_build_settings_menu()
	_build_howto_menu()
	_build_modals()
	GameState.state_changed.connect(refresh_objective)
	GameState.settings_changed.connect(_sync_settings_ui)
	refresh_objective()
	_sync_settings_ui()


func bind_player(p: PlayerController) -> void:
	player = p
	p.target_changed.connect(_on_target_changed)
	p.flashlight_changed.connect(func(on: bool) -> void:
		if _torch_icon:
			_torch_icon.set_active(on)
	)
	_torch_btn.visible = p.has_flashlight


func show_title_mode(show_title: bool) -> void:
	_title_root.visible = show_title
	_hud_root.visible = not show_title
	_pause_root.visible = false
	_settings_root.visible = false
	_howto_root.visible = false
	_files_drawer.visible = false
	if _continue_btn:
		_continue_btn.visible = GameState.has_save()
	if player:
		player.input_locked = show_title


func show_area_intro(eyebrow: String, title_text: String) -> void:
	if _title_root.visible:
		return
	_intro_eyebrow.text = eyebrow
	_intro_title.text = title_text
	_intro_banner.visible = true
	_intro_banner.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_intro_banner, "modulate:a", 1.0, 0.55)
	tw.tween_interval(2.0)
	tw.tween_property(_intro_banner, "modulate:a", 0.0, 0.85)
	tw.tween_callback(func() -> void:
		_intro_banner.visible = false
	)


func _box(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 2, bw: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	return sb


func _apply_font(lbl: Control, kind: String, size_px: int, col: Color) -> void:
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	var f: Font = null
	match kind:
		"display": f = GameState.font_display
		"mono": f = GameState.font_mono
		"mono_bold": f = GameState.font_mono_bold
		_: f = GameState.font_body
	if f:
		lbl.add_theme_font_override("font", f)


func _make_menu_item(text_str: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = "   " + text_str
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(280, 44)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.focus_mode = Control.FOCUS_NONE
	_apply_font(b, "display" if primary else "mono", 20 if primary else 15, IVORY if primary else Color(0.84, 0.82, 0.77, 0.88))

	var normal := _box(Color(0, 0, 0, 0), Color(BRASS.r, BRASS.g, BRASS.b, 0.75 if primary else 0.0), 0, 0)
	normal.border_width_left = 2 if primary else 0
	var hover := _box(Color(0.93, 0.90, 0.83, 0.06), BRASS, 0, 0)
	hover.border_width_left = 3
	var pressed := _box(Color(0.80, 0.65, 0.37, 0.14), BRASS, 0, 0)
	pressed.border_width_left = 3
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_color_override("font_hover_color", IVORY)
	b.add_theme_color_override("font_pressed_color", BRASS)
	return b


# ================= MAIN MENU (EDITORIAL, ZERO AI SLOP) =================
func _build_title_menu() -> void:
	_title_root = Control.new()
	_title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_title_root)

	# Smooth horizontal filmic gradient scrim — leaves right courtyard visible & moody!
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(0.025, 0.032, 0.045, 0.92),
		Color(0.025, 0.032, 0.045, 0.68),
		Color(0.025, 0.032, 0.045, 0.18),
		Color(0.025, 0.032, 0.045, 0.0),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(1.0, 0.5)
	var scrim := TextureRect.new()
	scrim.texture = gtex
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(scrim)

	var col := VBoxContainer.new()
	col.position = Vector2(76, 118)
	col.custom_minimum_size = Vector2(480, 480)
	col.add_theme_constant_override("separation", 10)
	_title_root.add_child(col)

	var eyebrow := Label.new()
	eyebrow.text = "VERMA INVESTIGATIONS  /  CASE 04-B"
	_apply_font(eyebrow, "mono", 12, BRASS)
	col.add_child(eyebrow)

	var title := Label.new()
	title.text = "THE TORN\nFRAME"
	_apply_font(title, "display", 60, IVORY)
	title.add_theme_constant_override("line_spacing", -8)
	col.add_child(title)

	var rule := ColorRect.new()
	rule.color = Color(BRASS.r, BRASS.g, BRASS.b, 0.65)
	rule.custom_minimum_size = Vector2(160, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(rule)

	var tag := Label.new()
	tag.text = "Old Banyan Lane  •  23:14 hrs"
	_apply_font(tag, "body", 16, MUTED)
	col.add_child(tag)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 22)
	col.add_child(gap)

	_continue_btn = _make_menu_item("CONTINUE CASE", true)
	_continue_btn.visible = GameState.has_save()
	_continue_btn.pressed.connect(func() -> void:
		GameState.continue_saved_game()
	)
	col.add_child(_continue_btn)

	var start_btn := _make_menu_item("NEW CASE", true)
	start_btn.pressed.connect(func() -> void:
		if not GameState.seen_tutorial_card:
			_howto_caller = "title"
			_howto_from_start = true
			_title_root.visible = false
			_howto_root.visible = true
		else:
			_begin_play()
	)
	col.add_child(start_btn)

	var how_btn := _make_menu_item("HOW TO PLAY", false)
	how_btn.pressed.connect(func() -> void:
		_howto_caller = "title"
		_howto_from_start = false
		_title_root.visible = false
		_howto_root.visible = true
	)
	col.add_child(how_btn)

	var set_btn := _make_menu_item("SETTINGS", false)
	set_btn.pressed.connect(func() -> void:
		_settings_caller = "title"
		_title_root.visible = false
		_settings_root.visible = true
	)
	col.add_child(set_btn)

	var quit_btn := _make_menu_item("QUIT", false)
	quit_btn.pressed.connect(func() -> void:
		get_tree().quit()
	)
	col.add_child(quit_btn)

	var ver := Label.new()
	ver.text = "CHAPTER I  •  v1.1"
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(76, -42)
	_apply_font(ver, "mono", 11, Color(0.75, 0.75, 0.75, 0.45))
	_title_root.add_child(ver)


func _begin_play() -> void:
	GameState.seen_tutorial_card = true
	GameState.save_settings()
	GameState.has_started_game = true
	show_title_mode(false)
	play_pressed.emit()


# ================= ACTIVE GAMEPLAY HUD =================
func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# Frameless editorial top-left objective (single 2px brass rule — NO heavy rounded box!)
	var owrap := HBoxContainer.new()
	owrap.position = Vector2(28, 22)
	owrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owrap.add_theme_constant_override("separation", 12)
	_hud_root.add_child(owrap)

	var tick := ColorRect.new()
	tick.color = Color(BRASS.r, BRASS.g, BRASS.b, 0.85)
	tick.custom_minimum_size = Vector2(2, 46)
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owrap.add_child(tick)

	var obox := VBoxContainer.new()
	obox.add_theme_constant_override("separation", 1)
	obox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	owrap.add_child(obox)

	_obj_eyebrow = Label.new()
	_apply_font(_obj_eyebrow, "mono", 10, Color(BRASS.r, BRASS.g, BRASS.b, 0.92))
	obox.add_child(_obj_eyebrow)

	_obj_text = Label.new()
	_apply_font(_obj_text, "body", 17, IVORY)
	obox.add_child(_obj_text)

	_obj_hint = Label.new()
	_apply_font(_obj_hint, "body", 12, Color(MUTED.r, MUTED.g, MUTED.b, 0.78))
	obox.add_child(_obj_hint)

	# Optional FPS label (controlled via Settings)
	_fps_label = Label.new()
	_fps_label.position = Vector2(28, 86)
	_apply_font(_fps_label, "mono", 11, Color(0.75, 0.82, 0.72, 0.78))
	_fps_label.visible = GameState.show_fps
	_hud_root.add_child(_fps_label)

	# Top-right minimalist vector icon buttons (Torch, Files, Pause)
	var util := HBoxContainer.new()
	util.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	util.position = Vector2(-178, 20)
	util.add_theme_constant_override("separation", 8)
	_hud_root.add_child(util)

	_torch_btn = _make_icon_btn("torch", func() -> void:
		if player:
			player.toggle_flashlight()
	)
	_torch_icon = _torch_btn.get_child(0) as NoirIcon
	util.add_child(_torch_btn)

	var fbtn := _make_icon_btn("files", _toggle_files_drawer)
	_files_badge = Label.new()
	_files_badge.text = ""
	_files_badge.position = Vector2(29, 4)
	_apply_font(_files_badge, "mono_bold", 10, BRASS)
	fbtn.add_child(_files_badge)
	util.add_child(fbtn)

	var pbtn := _make_icon_btn("pause", func() -> void:
		_open_pause_menu()
	)
	util.add_child(pbtn)

	# Center reticle: tiny quiet dot + thin diamond frame on target
	_reticle_dot = ColorRect.new()
	_reticle_dot.color = Color(IVORY.r, IVORY.g, IVORY.b, 0.45)
	_reticle_dot.size = Vector2(4, 4)
	_reticle_dot.set_anchors_preset(Control.PRESET_CENTER)
	_reticle_dot.position = Vector2(-2, -2)
	_reticle_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_reticle_dot)

	_reticle_diamond = NoirIcon.new()
	_reticle_diamond.icon_type = "diamond"
	_reticle_diamond.color = BRASS
	_reticle_diamond.size = Vector2(28, 28)
	_reticle_diamond.set_anchors_preset(Control.PRESET_CENTER)
	_reticle_diamond.position = Vector2(-14, -14)
	_reticle_diamond.visible = false
	_hud_root.add_child(_reticle_diamond)

	# World-space objective waypoint diamond
	_waypoint_root = Control.new()
	_waypoint_root.size = Vector2(64, 44)
	_waypoint_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waypoint_root.visible = false
	_hud_root.add_child(_waypoint_root)

	var wd := NoirIcon.new()
	wd.icon_type = "diamond"
	wd.color = Color(BRASS.r, BRASS.g, BRASS.b, 0.90)
	wd.size = Vector2(18, 18)
	wd.position = Vector2(23, 2)
	_waypoint_root.add_child(wd)

	_waypoint_dist = Label.new()
	_waypoint_dist.size = Vector2(64, 18)
	_waypoint_dist.position = Vector2(0, 22)
	_waypoint_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_waypoint_dist, "mono", 10, Color(IVORY.r, IVORY.g, IVORY.b, 0.85))
	_waypoint_root.add_child(_waypoint_dist)

	# Subtle Virtual Joystick (low opacity hairline ring + tiny brass pip!)
	_joy_base = Panel.new()
	_joy_base.size = Vector2(116, 116)
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.position = _joy_default_pos
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.modulate.a = 0.34
	_joy_base.add_theme_stylebox_override("panel", _box(Color(0.03, 0.04, 0.05, 0.18), Color(IVORY.r, IVORY.g, IVORY.b, 0.45), 58, 1))
	_hud_root.add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(28, 28)
	_joy_knob.position = Vector2(44, 44)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", _box(Color(BRASS.r, BRASS.g, BRASS.b, 0.85), Color(IVORY.r, IVORY.g, IVORY.b, 0.5), 14, 1))
	_joy_base.add_child(_joy_knob)

	# Architectural Contextual Interact Prompt (sharp dark ink card + brass left accent — NO yellow plastic pill!)
	_interact_card = Button.new()
	_interact_card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_interact_card.position = Vector2(-248, -110)
	_interact_card.custom_minimum_size = Vector2(204, 58)
	_interact_card.focus_mode = Control.FOCUS_NONE
	var inorm := _box(INK, BRASS_LINE, 2, 1)
	inorm.border_width_left = 3
	inorm.border_color = BRASS
	var ipress := _box(Color(0.10, 0.11, 0.14, 0.94), BRASS, 2, 1)
	ipress.border_width_left = 3
	_interact_card.add_theme_stylebox_override("normal", inorm)
	_interact_card.add_theme_stylebox_override("hover", ipress)
	_interact_card.add_theme_stylebox_override("pressed", ipress)
	_interact_card.visible = false
	_interact_card.pressed.connect(func() -> void:
		if player:
			player.interact_current()
		interact_pressed.emit()
	)
	_hud_root.add_child(_interact_card)

	var ih := HBoxContainer.new()
	ih.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ih.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ih.add_theme_constant_override("separation", 10)
	ih.offset_left = 14
	ih.offset_right = -12
	_interact_card.add_child(ih)

	var idia := NoirIcon.new()
	idia.icon_type = "diamond"
	idia.color = BRASS
	idia.custom_minimum_size = Vector2(20, 20)
	idia.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ih.add_child(idia)

	var iv := VBoxContainer.new()
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	iv.add_theme_constant_override("separation", -1)
	ih.add_child(iv)

	_interact_verb = Label.new()
	_interact_verb.text = "INSPECT"
	_apply_font(_interact_verb, "mono_bold", 10, BRASS)
	iv.add_child(_interact_verb)

	_interact_name = Label.new()
	_interact_name.text = "Brass Key"
	_apply_font(_interact_name, "body", 16, IVORY)
	iv.add_child(_interact_name)

	# Area intro banner (clean lower-center fade — keeps bulletin board & courtyard sightline clear)
	_intro_banner = Control.new()
	_intro_banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_intro_banner.offset_left = 200
	_intro_banner.offset_right = -200
	_intro_banner.offset_top = -126
	_intro_banner.offset_bottom = -52
	_intro_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_banner.visible = false
	_hud_root.add_child(_intro_banner)

	var ibox := VBoxContainer.new()
	ibox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ibox.alignment = BoxContainer.ALIGNMENT_CENTER
	_intro_banner.add_child(ibox)
	_intro_eyebrow = Label.new()
	_intro_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_intro_eyebrow, "mono", 11, BRASS)
	ibox.add_child(_intro_eyebrow)
	_intro_title = Label.new()
	_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_intro_title, "display", 26, IVORY)
	ibox.add_child(_intro_title)


func _make_icon_btn(icon_kind: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _box(Color(0.035, 0.042, 0.056, 0.56), HAIRLINE, 2, 1))
	b.add_theme_stylebox_override("hover", _box(Color(0.09, 0.10, 0.13, 0.80), BRASS_LINE, 2, 1))
	b.add_theme_stylebox_override("pressed", _box(Color(0.80, 0.65, 0.37, 0.22), BRASS, 2, 1))
	var ic := NoirIcon.new()
	ic.icon_type = icon_kind
	ic.size = Vector2(44, 44)
	b.add_child(ic)
	b.pressed.connect(on_press)
	return b


# ================= PAUSE MENU =================
func _build_pause_menu() -> void:
	_pause_root = _make_dim_overlay()
	add_child(_pause_root)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -210
	card.offset_right = 210
	card.offset_top = -195
	card.offset_bottom = 195
	var sb := _box(INK_DEEP, HAIRLINE, 2, 1)
	sb.border_width_top = 2
	sb.border_color = BRASS
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 24
	sb.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", sb)
	_pause_root.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var eb := Label.new()
	eb.text = "CASE PAUSED"
	_apply_font(eb, "mono", 11, BRASS)
	v.add_child(eb)
	var tt := Label.new()
	tt.text = "THE TORN FRAME"
	_apply_font(tt, "display", 26, IVORY)
	v.add_child(tt)
	var div := ColorRect.new()
	div.color = HAIRLINE
	div.custom_minimum_size = Vector2(0, 1)
	v.add_child(div)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 4)
	v.add_child(sp)

	var res := _make_menu_item("RESUME", true)
	res.custom_minimum_size.x = 340
	res.pressed.connect(_close_pause_menu)
	v.add_child(res)

	var how := _make_menu_item("HOW TO PLAY", false)
	how.custom_minimum_size.x = 340
	how.pressed.connect(func() -> void:
		_howto_caller = "pause"
		_howto_from_start = false
		_pause_root.visible = false
		_howto_root.visible = true
	)
	v.add_child(how)

	var st := _make_menu_item("SETTINGS", false)
	st.custom_minimum_size.x = 340
	st.pressed.connect(func() -> void:
		_settings_caller = "pause"
		_pause_root.visible = false
		_settings_root.visible = true
	)
	v.add_child(st)

	var rst := _make_menu_item("RESTART CHAPTER", false)
	rst.custom_minimum_size.x = 340
	rst.pressed.connect(func() -> void:
		_pause_root.visible = false
		GameState.start_new_game()
	)
	v.add_child(rst)

	var mm := _make_menu_item("MAIN MENU", false)
	mm.custom_minimum_size.x = 340
	mm.pressed.connect(func() -> void:
		_pause_root.visible = false
		GameState.return_to_main_menu()
	)
	v.add_child(mm)


func _open_pause_menu() -> void:
	_files_drawer.visible = false
	_pause_root.visible = true
	if player:
		player.input_locked = true
		player.set_joystick(Vector2.ZERO)


func _close_pause_menu() -> void:
	_pause_root.visible = false
	if player and not _clue_modal.visible and not _chapter_panel.visible:
		player.input_locked = false


# ================= SETTINGS MENU (PERSISTED) =================
func _build_settings_menu() -> void:
	_settings_root = _make_dim_overlay()
	add_child(_settings_root)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -280
	card.offset_right = 280
	card.offset_top = -245
	card.offset_bottom = 245
	var sb := _box(INK_DEEP, HAIRLINE, 2, 1)
	sb.border_width_top = 2
	sb.border_color = BRASS
	sb.content_margin_left = 28
	sb.content_margin_right = 28
	sb.content_margin_top = 22
	sb.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", sb)
	_settings_root.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var eb := Label.new()
	eb.text = "PREFERENCES  /  SAVED AUTOMATICALLY"
	_apply_font(eb, "mono", 10, BRASS)
	v.add_child(eb)
	var tt := Label.new()
	tt.text = "SETTINGS"
	_apply_font(tt, "display", 26, IVORY)
	v.add_child(tt)

	# Volume row
	var vh := HBoxContainer.new()
	v.add_child(vh)
	var vl := Label.new()
	vl.text = "MASTER VOLUME"
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_font(vl, "mono", 12, IVORY)
	vh.add_child(vl)
	_vol_val = Label.new()
	_apply_font(_vol_val, "mono", 12, BRASS)
	vh.add_child(_vol_val)

	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value_changed.connect(func(val: float) -> void:
		GameState.master_volume = val
		GameState.muted = val <= 0.01
		GameState.save_settings()
	)
	v.add_child(_vol_slider)

	# Look sensitivity row
	var sh := HBoxContainer.new()
	v.add_child(sh)
	var sl := Label.new()
	sl.text = "LOOK SENSITIVITY"
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_font(sl, "mono", 12, IVORY)
	sh.add_child(sl)
	_sens_val = Label.new()
	_apply_font(_sens_val, "mono", 12, BRASS)
	sh.add_child(_sens_val)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.4
	_sens_slider.max_value = 2.2
	_sens_slider.step = 0.1
	_sens_slider.value_changed.connect(func(val: float) -> void:
		GameState.look_sensitivity = val
		GameState.save_settings()
	)
	v.add_child(_sens_slider)

	# Graphics Quality selector
	var gl := Label.new()
	gl.text = "GRAPHICS QUALITY"
	_apply_font(gl, "mono", 12, IVORY)
	v.add_child(gl)

	var qh := HBoxContainer.new()
	qh.add_theme_constant_override("separation", 8)
	v.add_child(qh)
	_qual_btns.clear()
	for i in range(3):
		var names := ["PERFORMANCE", "BALANCED", "HIGH"]
		var qb := Button.new()
		qb.text = names[i]
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 36)
		qb.focus_mode = Control.FOCUS_NONE
		_apply_font(qb, "mono", 11, IVORY)
		var idx := i
		qb.pressed.connect(func() -> void:
			GameState.quality = idx
			GameState.save_settings()
		)
		qh.add_child(qb)
		_qual_btns.append(qb)

	# Toggle grid
	var tg := GridContainer.new()
	tg.columns = 2
	tg.add_theme_constant_override("h_separation", 12)
	tg.add_theme_constant_override("v_separation", 8)
	v.add_child(tg)

	_mute_btn = _make_toggle_btn(func() -> void:
		GameState.muted = not GameState.muted
		GameState.save_settings()
	)
	tg.add_child(_mute_btn)

	_inv_btn = _make_toggle_btn(func() -> void:
		GameState.invert_y = not GameState.invert_y
		GameState.save_settings()
	)
	tg.add_child(_inv_btn)

	_wp_btn = _make_toggle_btn(func() -> void:
		GameState.show_waypoints = not GameState.show_waypoints
		GameState.save_settings()
	)
	tg.add_child(_wp_btn)

	_fps_btn = _make_toggle_btn(func() -> void:
		GameState.show_fps = not GameState.show_fps
		GameState.save_settings()
	)
	tg.add_child(_fps_btn)

	var back := _make_menu_item("BACK", true)
	back.custom_minimum_size = Vector2(180, 42)
	back.pressed.connect(func() -> void:
		_settings_root.visible = false
		if _settings_caller == "title":
			_title_root.visible = true
		else:
			_pause_root.visible = true
	)
	v.add_child(back)


func _make_toggle_btn(cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(230, 36)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	_apply_font(b, "mono", 11, IVORY)
	b.pressed.connect(cb)
	return b


func _sync_settings_ui() -> void:
	if not _vol_slider:
		return
	_vol_slider.set_value_no_signal(GameState.master_volume)
	_vol_val.text = "%d%%" % int(round(GameState.master_volume * 100.0))
	_sens_slider.set_value_no_signal(GameState.look_sensitivity)
	_sens_val.text = "%.1fx" % GameState.look_sensitivity
	_mute_btn.text = "AUDIO: " + ("MUTED" if GameState.muted else "ON")
	_inv_btn.text = "INVERT Y: " + ("ON" if GameState.invert_y else "OFF")
	_wp_btn.text = "WAYPOINTS: " + ("ON" if GameState.show_waypoints else "OFF")
	_fps_btn.text = "FPS COUNTER: " + ("ON" if GameState.show_fps else "OFF")
	_fps_label.visible = GameState.show_fps

	for b in [_mute_btn, _inv_btn, _wp_btn, _fps_btn]:
		b.add_theme_stylebox_override("normal", _box(Color(0.08, 0.09, 0.12, 0.85), HAIRLINE, 2, 1))
	for i in range(_qual_btns.size()):
		var active := (GameState.quality == i)
		_qual_btns[i].add_theme_stylebox_override(
			"normal",
			_box(Color(0.80, 0.65, 0.37, 0.20) if active else Color(0.08, 0.09, 0.12, 0.80), BRASS if active else HAIRLINE, 2, 1)
		)
		_qual_btns[i].add_theme_color_override("font_color", BRASS if active else MUTED)


# ================= HOW TO PLAY / CONTROLS GUIDE =================
func _build_howto_menu() -> void:
	_howto_root = _make_dim_overlay()
	add_child(_howto_root)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -390
	card.offset_right = 390
	card.offset_top = -220
	card.offset_bottom = 220
	var sb := _box(INK_DEEP, HAIRLINE, 2, 1)
	sb.border_width_top = 2
	sb.border_color = BRASS
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 24
	sb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", sb)
	_howto_root.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)

	var eb := Label.new()
	eb.text = "FIELD BRIEFING  /  CONTROLS"
	_apply_font(eb, "mono", 11, BRASS)
	v.add_child(eb)
	var tt := Label.new()
	tt.text = "HOW TO PLAY"
	_apply_font(tt, "display", 26, IVORY)
	v.add_child(tt)

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 16)
	v.add_child(grid)

	for item in [
		["pad", "MOVE", "Touch & drag anywhere on the lower-left side to walk."],
		["swipe", "LOOK AROUND", "Swipe across the right side to turn the camera."],
		["diamond", "INTERACT", "Walk toward diamond markers. Tap the prompt to inspect."],
		["torch", "TOOLS", "Top-right icons toggle flashlight, open Files, or pause."],
	]:
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var psb := _box(Color(0.06, 0.07, 0.09, 0.8), HAIRLINE, 2, 1)
		psb.content_margin_left = 14
		psb.content_margin_right = 14
		psb.content_margin_top = 16
		psb.content_margin_bottom = 16
		pc.add_theme_stylebox_override("panel", psb)
		var iv := VBoxContainer.new()
		iv.add_theme_constant_override("separation", 8)
		pc.add_child(iv)
		var ic := NoirIcon.new()
		ic.icon_type = item[0]
		ic.color = BRASS
		ic.custom_minimum_size = Vector2(44, 44)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		iv.add_child(ic)
		var hd := Label.new()
		hd.text = item[1]
		hd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_apply_font(hd, "mono_bold", 12, IVORY)
		iv.add_child(hd)
		var ds := Label.new()
		ds.text = item[2]
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_apply_font(ds, "body", 13, MUTED)
		iv.add_child(ds)
		grid.add_child(pc)

	var note := Label.new()
	note.text = "Follow the small diamond marker to investigate all 3 Site 04 clues, then return to your sedan."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(note, "body", 14, Color(IVORY.r, IVORY.g, IVORY.b, 0.86))
	v.add_child(note)

	var ok_btn := _make_menu_item("BEGIN INVESTIGATION", true)
	ok_btn.custom_minimum_size = Vector2(260, 44)
	ok_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok_btn.pressed.connect(func() -> void:
		_howto_root.visible = false
		if _howto_from_start:
			_howto_from_start = false
			_begin_play()
		elif _howto_caller == "title":
			_title_root.visible = true
		else:
			_pause_root.visible = true
	)
	v.add_child(ok_btn)


# ================= MODALS (FILES, CLUE INSPECT, REVEAL) =================
func _build_modals() -> void:
	# Reveal caption (bottom subtle hairline bar)
	_reveal_banner = PanelContainer.new()
	_reveal_banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_reveal_banner.offset_left = 200
	_reveal_banner.offset_right = -200
	_reveal_banner.offset_top = -104
	_reveal_banner.offset_bottom = -36
	var rsb := _box(Color(0.025, 0.030, 0.042, 0.86), HAIRLINE, 2, 1)
	rsb.content_margin_left = 24
	rsb.content_margin_right = 24
	rsb.content_margin_top = 12
	rsb.content_margin_bottom = 12
	_reveal_banner.add_theme_stylebox_override("panel", rsb)
	_reveal_banner.visible = false
	add_child(_reveal_banner)

	_reveal_label = Label.new()
	_reveal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reveal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reveal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_reveal_label, "body", 18, IVORY)
	_reveal_banner.add_child(_reveal_label)

	# Clue Inspection Modal
	_clue_modal = PanelContainer.new()
	_clue_modal.set_anchors_preset(Control.PRESET_CENTER)
	_clue_modal.offset_left = -310
	_clue_modal.offset_right = 310
	_clue_modal.offset_top = -230
	_clue_modal.offset_bottom = 230
	var msb := _box(INK_DEEP, HAIRLINE, 2, 1)
	msb.border_width_top = 2
	msb.border_color = BRASS
	msb.content_margin_left = 28
	msb.content_margin_right = 28
	msb.content_margin_top = 22
	msb.content_margin_bottom = 20
	_clue_modal.add_theme_stylebox_override("panel", msb)
	_clue_modal.visible = false
	add_child(_clue_modal)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	_clue_modal.add_child(mv)

	_clue_sub = Label.new()
	_apply_font(_clue_sub, "mono", 11, BRASS)
	mv.add_child(_clue_sub)
	_clue_title = Label.new()
	_apply_font(_clue_title, "display", 26, IVORY)
	mv.add_child(_clue_title)
	_clue_img = TextureRect.new()
	_clue_img.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_clue_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_clue_img.custom_minimum_size = Vector2(0, 195)
	mv.add_child(_clue_img)
	_clue_body = Label.new()
	_clue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_font(_clue_body, "body", 16, Color(0.84, 0.84, 0.82))
	mv.add_child(_clue_body)

	_clue_btn = _make_menu_item("LOG EVIDENCE", true)
	_clue_btn.custom_minimum_size = Vector2(210, 42)
	_clue_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_clue_btn.pressed.connect(func() -> void:
		_clue_modal.visible = false
		if player:
			player.input_locked = false
		var mid := _active_modal_id
		_active_modal_id = ""
		modal_closed.emit(mid)
	)
	mv.add_child(_clue_btn)

	# Files Drawer
	_files_drawer = PanelContainer.new()
	_files_drawer.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_files_drawer.offset_left = -360
	_files_drawer.offset_right = -24
	_files_drawer.offset_top = 74
	_files_drawer.offset_bottom = 430
	var fsb := _box(INK_DEEP, HAIRLINE, 2, 1)
	fsb.border_width_top = 2
	fsb.border_color = BRASS
	fsb.content_margin_left = 18
	fsb.content_margin_right = 18
	fsb.content_margin_top = 16
	fsb.content_margin_bottom = 16
	_files_drawer.add_theme_stylebox_override("panel", fsb)
	_files_drawer.visible = false
	add_child(_files_drawer)

	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 10)
	_files_drawer.add_child(fv)
	var fhead := Label.new()
	fhead.text = "LOGGED EVIDENCE"
	_apply_font(fhead, "mono_bold", 11, BRASS)
	fv.add_child(fhead)
	_files_list = VBoxContainer.new()
	_files_list.add_theme_constant_override("separation", 8)
	fv.add_child(_files_list)

	# Chapter 1 Complete Card
	_chapter_panel = PanelContainer.new()
	_chapter_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_chapter_panel.offset_left = -415
	_chapter_panel.offset_right = -36
	_chapter_panel.offset_top = -155
	_chapter_panel.offset_bottom = 145
	var csb := _box(INK_DEEP, HAIRLINE, 2, 1)
	csb.border_width_left = 3
	csb.border_color = BRASS
	csb.content_margin_left = 26
	csb.content_margin_right = 24
	csb.content_margin_top = 22
	csb.content_margin_bottom = 22
	_chapter_panel.add_theme_stylebox_override("panel", csb)
	_chapter_panel.visible = false
	add_child(_chapter_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	_chapter_panel.add_child(cv)
	var cb := Label.new()
	cb.text = "CHAPTER I  —  COMPLETE"
	_apply_font(cb, "mono", 11, BRASS)
	cv.add_child(cb)
	var ct := Label.new()
	ct.text = "WHO WAS IN\nTHIS FAMILY?"
	_apply_font(ct, "display", 30, IVORY)
	ct.add_theme_constant_override("line_spacing", -4)
	cv.add_child(ct)
	var cd := Label.new()
	cd.text = "The damp scrap from Site 04 locks onto the half-torn poster on your wall. The boy holds a brass compass."
	cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(cd, "body", 15, MUTED)
	cv.add_child(cd)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	cv.add_child(sp)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 10)
	cv.add_child(btns)
	var exp_btn := _make_menu_item("EXPLORE", true)
	exp_btn.custom_minimum_size = Vector2(142, 40)
	exp_btn.pressed.connect(func() -> void:
		_chapter_panel.visible = false
		_reveal_banner.visible = false
		_hud_root.visible = true
		explore_pressed.emit()
	)
	btns.add_child(exp_btn)
	var mm_btn := _make_menu_item("MENU", false)
	mm_btn.custom_minimum_size = Vector2(118, 40)
	mm_btn.pressed.connect(func() -> void:
		_chapter_panel.visible = false
		_reveal_banner.visible = false
		GameState.return_to_main_menu()
	)
	btns.add_child(mm_btn)


func _make_dim_overlay() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.visible = false
	var d := ColorRect.new()
	d.color = Color(0.015, 0.018, 0.026, 0.72)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.add_child(d)
	return c


func _on_target_changed(ia: Interactable) -> void:
	if ia != null:
		_interact_verb.text = ia.action_verb
		_interact_name.text = ia.action_label
		_interact_card.visible = true
		_reticle_diamond.visible = true
		_reticle_dot.visible = false
	else:
		_interact_card.visible = false
		_reticle_diamond.visible = false
		_reticle_dot.visible = true


func refresh_objective() -> void:
	var obj := GameState.get_objective()
	_obj_eyebrow.text = obj.eyebrow
	_obj_text.text = obj.text
	_obj_hint.text = obj.hint
	_files_badge.text = str(GameState.clues.size()) if GameState.clues.size() > 0 else ""


func show_clue_modal(modal_id: String, eyebrow: String, title: String, body: String, tex_path: String = "", btn_text: String = "LOG EVIDENCE") -> void:
	_active_modal_id = modal_id
	_clue_sub.text = eyebrow
	_clue_title.text = title
	_clue_body.text = body
	_clue_btn.text = "   " + btn_text
	if tex_path != "" and ResourceLoader.exists(tex_path):
		_clue_img.texture = load(tex_path)
		_clue_img.visible = true
	else:
		_clue_img.visible = false
	_clue_modal.visible = true
	if player:
		player.input_locked = true


func show_reveal_caption(msg: String) -> void:
	_reveal_label.text = msg
	_reveal_banner.visible = true


func hide_reveal_caption() -> void:
	_reveal_banner.visible = false


func show_chapter_complete() -> void:
	_hud_root.visible = false
	_chapter_panel.visible = true


func _toggle_files_drawer() -> void:
	_files_drawer.visible = not _files_drawer.visible
	if not _files_drawer.visible:
		return
	for ch in _files_list.get_children():
		ch.queue_free()
	if GameState.clues.is_empty():
		var empty := Label.new()
		empty.text = "No evidence logged yet."
		_apply_font(empty, "body", 14, MUTED)
		_files_list.add_child(empty)
		return
	for c in GameState.clues:
		var card := PanelContainer.new()
		var csb := _box(Color(0.06, 0.07, 0.09, 0.9), HAIRLINE, 2, 1)
		csb.border_width_left = 2
		csb.border_color = BRASS
		csb.content_margin_left = 10
		csb.content_margin_right = 10
		csb.content_margin_top = 8
		csb.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", csb)
		var v := VBoxContainer.new()
		card.add_child(v)
		var t := Label.new()
		t.text = c.title
		_apply_font(t, "mono_bold", 12, IVORY)
		v.add_child(t)
		var d := Label.new()
		d.text = c.description
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_apply_font(d, "body", 12, MUTED)
		v.add_child(d)
		_files_list.add_child(card)


func _process(_delta: float) -> void:
	if _hud_root.visible and _fps_label.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	_update_waypoint()


func _update_waypoint() -> void:
	if not _hud_root.visible or not GameState.show_waypoints or not player or player.cinematic_mode:
		_waypoint_root.visible = false
		return
	var target := GameState.active_waypoint_node
	if not target or not is_instance_valid(target) or not target.is_visible_in_tree():
		_waypoint_root.visible = false
		return
	var world_pos := target.global_position + Vector3(0, 0.55, 0)
	var dist := player.camera.global_position.distance_to(world_pos)
	if dist < 1.8:
		_waypoint_root.visible = false
		return

	var cam := player.camera
	var vp := get_viewport().get_visible_rect().size
	var to_t := world_pos - cam.global_position
	var behind := (-cam.global_transform.basis.z).dot(to_t) < 0.0
	var sp := cam.unproject_position(world_pos)
	if behind:
		sp.x = vp.x - sp.x
		sp.y = vp.y * 0.5
	sp.x = clampf(sp.x, 48.0, vp.x - 48.0)
	sp.y = clampf(sp.y, 92.0, vp.y - 120.0)
	_waypoint_root.position = sp - _waypoint_root.size * 0.5
	_waypoint_dist.text = "%.1fm" % dist
	_waypoint_root.visible = true


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _hud_root.visible:
			if _pause_root.visible:
				_close_pause_menu()
			elif not _clue_modal.visible and not _settings_root.visible and not _howto_root.visible:
				_open_pause_menu()
		return

	if not _hud_root.visible or _clue_modal.visible or _pause_root.visible or _settings_root.visible or _howto_root.visible or not player or player.input_locked:
		return
	var vw := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vw * 0.44 and _joy_touch_idx == -1:
				_joy_touch_idx = event.index
				_joy_center = event.position
				_joy_base.position = event.position - _joy_base.size * 0.5
				_joy_base.modulate.a = 0.78
				_update_joystick(event.position)
			elif event.position.x >= vw * 0.44 and _look_touch_idx == -1:
				_look_touch_idx = event.index
				_last_look_pos = event.position
		else:
			if event.index == _joy_touch_idx:
				_joy_touch_idx = -1
				_joy_knob.position = (_joy_base.size - _joy_knob.size) * 0.5
				var vh := get_viewport().get_visible_rect().size.y
				_joy_base.set_anchors_preset(Control.PRESET_TOP_LEFT)
				_joy_base.position = Vector2(54.0, vh - 170.0)
				_joy_base.modulate.a = 0.34
				player.set_joystick(Vector2.ZERO)
			elif event.index == _look_touch_idx:
				_look_touch_idx = -1
	elif event is InputEventScreenDrag:
		if event.index == _joy_touch_idx:
			_update_joystick(event.position)
		elif event.index == _look_touch_idx:
			var delta: Vector2 = event.position - _last_look_pos
			_last_look_pos = event.position
			player.add_look_delta(delta.x, delta.y)


func _update_joystick(touch_pos: Vector2) -> void:
	var off := touch_pos - _joy_center
	if off.length() > _joy_radius:
		off = off.normalized() * _joy_radius
	_joy_knob.position = (_joy_base.size - _joy_knob.size) * 0.5 + off
	player.set_joystick(off / _joy_radius)
