class_name GameHUD
extends CanvasLayer

signal play_pressed
signal interact_pressed
signal modal_closed(modal_id: String)
signal replay_pressed
signal explore_pressed

var player: PlayerController

var _title_root: Control
var _hud_root: Control
var _obj_eyebrow: Label
var _obj_text: Label
var _obj_hint: Label
var _reticle_dot: ColorRect
var _reticle_ring: Panel
var _interact_btn: Button
var _files_btn: Button
var _sound_btn: Button

# Virtual joystick & touch look tracking
var _joy_base: Panel
var _joy_knob: Panel
var _joy_center: Vector2 = Vector2.ZERO
var _joy_radius: float = 64.0
var _joy_touch_idx: int = -1
var _look_touch_idx: int = -1
var _last_look_pos: Vector2 = Vector2.ZERO

# Modals
var _clue_modal: PanelContainer
var _clue_title: Label
var _clue_sub: Label
var _clue_body: Label
var _clue_img: TextureRect
var _clue_btn: Button
var _active_modal_id: String = ""

var _files_drawer: PanelContainer
var _files_list: VBoxContainer

var _chapter_panel: PanelContainer
var _reveal_banner: PanelContainer
var _reveal_label: Label


func _ready() -> void:
	layer = 20
	_build_ui()
	GameState.state_changed.connect(refresh_objective)
	refresh_objective()


func bind_player(p: PlayerController) -> void:
	player = p
	p.target_changed.connect(_on_target_changed)


func show_title_mode(show_title: bool) -> void:
	_title_root.visible = show_title
	_hud_root.visible = not show_title
	if player:
		player.input_locked = show_title


func _style_box(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 12, border_w: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


func _build_ui() -> void:
	# ----- TITLE SCREEN OVERLAY (floats cleanly over live 3D courtyard) -----
	_title_root = Control.new()
	_title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_title_root)

	# Dark left-side gradient scrim for clean readable title typography
	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.03, 0.05, 0.42)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title_root.add_child(scrim)

	var tbox := VBoxContainer.new()
	tbox.position = Vector2(72, 195)
	tbox.custom_minimum_size = Vector2(560, 320)
	tbox.add_theme_constant_override("separation", 14)
	_title_root.add_child(tbox)

	var badge := Label.new()
	badge.text = "CASE FILE 04-B  •  OLD BANYAN LANE"
	badge.add_theme_font_size_override("font_size", 15)
	badge.add_theme_color_override("font_color", Color(0.95, 0.72, 0.30, 0.95))
	tbox.add_child(badge)

	var title := Label.new()
	title.text = "THE TORN\nFRAME"
	title.add_theme_font_size_override("font_size", 68)
	title.add_theme_color_override("font_color", Color(0.96, 0.94, 0.89))
	title.add_theme_constant_override("line_spacing", -6)
	tbox.add_child(title)

	var sub := Label.new()
	sub.text = "One routine night call. One torn photograph.\nSome secrets were never meant to stay buried."
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", Color(0.78, 0.81, 0.85, 0.92))
	tbox.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	tbox.add_child(spacer)

	var play_btn := Button.new()
	play_btn.text = "  PLAY CASE  ▸  "
	play_btn.custom_minimum_size = Vector2(230, 58)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	play_btn.add_theme_font_size_override("font_size", 21)
	play_btn.add_theme_color_override("font_color", Color(0.06, 0.05, 0.03))
	play_btn.add_theme_stylebox_override("normal", _style_box(Color(0.93, 0.69, 0.25), Color(1, 0.86, 0.55), 10, 1))
	play_btn.add_theme_stylebox_override("hover", _style_box(Color(0.99, 0.77, 0.35), Color(1, 0.90, 0.65), 10, 1))
	play_btn.add_theme_stylebox_override("pressed", _style_box(Color(0.80, 0.57, 0.19), Color(1, 0.82, 0.45), 10, 1))
	play_btn.pressed.connect(func() -> void:
		show_title_mode(false)
		play_pressed.emit()
	)
	tbox.add_child(play_btn)

	# ----- ACTIVE GAMEPLAY HUD -----
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# Top-left minimal objective card
	var obj_panel := PanelContainer.new()
	obj_panel.position = Vector2(26, 22)
	obj_panel.custom_minimum_size = Vector2(360, 0)
	obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var osb := _style_box(Color(0.04, 0.05, 0.08, 0.72), Color(0.92, 0.68, 0.26, 0.55), 8, 1)
	osb.border_width_left = 4
	osb.content_margin_left = 14
	osb.content_margin_right = 16
	osb.content_margin_top = 10
	osb.content_margin_bottom = 10
	obj_panel.add_theme_stylebox_override("panel", osb)
	_hud_root.add_child(obj_panel)

	var obox := VBoxContainer.new()
	obox.add_theme_constant_override("separation", 3)
	obox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_panel.add_child(obox)

	_obj_eyebrow = Label.new()
	_obj_eyebrow.add_theme_font_size_override("font_size", 11)
	_obj_eyebrow.add_theme_color_override("font_color", Color(0.94, 0.72, 0.29))
	obox.add_child(_obj_eyebrow)

	_obj_text = Label.new()
	_obj_text.add_theme_font_size_override("font_size", 16)
	_obj_text.add_theme_color_override("font_color", Color(0.96, 0.94, 0.90))
	obox.add_child(_obj_text)

	_obj_hint = Label.new()
	_obj_hint.add_theme_font_size_override("font_size", 12)
	_obj_hint.add_theme_color_override("font_color", Color(0.70, 0.75, 0.82, 0.86))
	obox.add_child(_obj_hint)

	# Top-right utility pills (Files & Sound)
	var util := HBoxContainer.new()
	util.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	util.position = Vector2(-235, 22)
	util.add_theme_constant_override("separation", 10)
	_hud_root.add_child(util)

	_files_btn = Button.new()
	_files_btn.text = "FILES (0)"
	_files_btn.custom_minimum_size = Vector2(110, 40)
	_files_btn.add_theme_font_size_override("font_size", 13)
	_files_btn.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86))
	_files_btn.add_theme_stylebox_override("normal", _style_box(Color(0.05, 0.06, 0.09, 0.76), Color(0.92, 0.70, 0.28, 0.5), 8, 1))
	_files_btn.pressed.connect(_toggle_files_drawer)
	util.add_child(_files_btn)

	_sound_btn = Button.new()
	_sound_btn.text = "SFX ON"
	_sound_btn.custom_minimum_size = Vector2(92, 40)
	_sound_btn.add_theme_font_size_override("font_size", 13)
	_sound_btn.add_theme_color_override("font_color", Color(0.88, 0.90, 0.92))
	_sound_btn.add_theme_stylebox_override("normal", _style_box(Color(0.05, 0.06, 0.09, 0.76), Color(1, 1, 1, 0.22), 8, 1))
	_sound_btn.pressed.connect(func() -> void:
		GameState.set_muted(not GameState.muted)
		_sound_btn.text = "MUTED" if GameState.muted else "SFX ON"
	)
	util.add_child(_sound_btn)

	# Center reticle
	_reticle_dot = ColorRect.new()
	_reticle_dot.color = Color(1, 1, 1, 0.62)
	_reticle_dot.size = Vector2(6, 6)
	_reticle_dot.set_anchors_preset(Control.PRESET_CENTER)
	_reticle_dot.position = Vector2(-3, -3)
	_reticle_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_reticle_dot)

	_reticle_ring = Panel.new()
	_reticle_ring.size = Vector2(30, 30)
	_reticle_ring.set_anchors_preset(Control.PRESET_CENTER)
	_reticle_ring.position = Vector2(-15, -15)
	_reticle_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle_ring.add_theme_stylebox_override("panel", _style_box(Color(0, 0, 0, 0), Color(0.96, 0.74, 0.28, 0.92), 15, 2))
	_reticle_ring.visible = false
	_hud_root.add_child(_reticle_ring)

	# Bottom-left Virtual Joystick
	_joy_base = Panel.new()
	_joy_base.size = Vector2(138, 138)
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.position = Vector2(46, -182)
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.08, 0.12, 0.36), Color(1, 1, 1, 0.25), 69, 2))
	_hud_root.add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.size = Vector2(56, 56)
	_joy_knob.position = Vector2(41, 41)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", _style_box(Color(0.94, 0.72, 0.29, 0.72), Color(1, 0.90, 0.65, 0.85), 28, 2))
	_joy_base.add_child(_joy_knob)

	# Bottom-right Contextual Action Button
	_interact_btn = Button.new()
	_interact_btn.text = "INSPECT"
	_interact_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_interact_btn.position = Vector2(-248, -118)
	_interact_btn.custom_minimum_size = Vector2(204, 62)
	_interact_btn.add_theme_font_size_override("font_size", 18)
	_interact_btn.add_theme_color_override("font_color", Color(0.06, 0.05, 0.03))
	_interact_btn.add_theme_stylebox_override("normal", _style_box(Color(0.94, 0.70, 0.26, 0.95), Color(1, 0.88, 0.58), 31, 2))
	_interact_btn.add_theme_stylebox_override("pressed", _style_box(Color(0.80, 0.57, 0.19, 0.95), Color(1, 0.88, 0.58), 31, 2))
	_interact_btn.visible = false
	_interact_btn.pressed.connect(func() -> void:
		if player:
			player.interact_current()
		interact_pressed.emit()
	)
	_hud_root.add_child(_interact_btn)

	# Cinematic Reveal Banner (subtle bottom-center caption)
	_reveal_banner = PanelContainer.new()
	_reveal_banner.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_reveal_banner.offset_left = 180
	_reveal_banner.offset_right = -180
	_reveal_banner.offset_top = -124
	_reveal_banner.offset_bottom = -42
	var rsb := _style_box(Color(0.03, 0.04, 0.06, 0.86), Color(0.94, 0.70, 0.26, 0.5), 10, 1)
	rsb.content_margin_left = 24
	rsb.content_margin_right = 24
	rsb.content_margin_top = 14
	rsb.content_margin_bottom = 14
	_reveal_banner.add_theme_stylebox_override("panel", rsb)
	_reveal_banner.visible = false
	add_child(_reveal_banner)

	_reveal_label = Label.new()
	_reveal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reveal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reveal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reveal_label.add_theme_font_size_override("font_size", 20)
	_reveal_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	_reveal_banner.add_child(_reveal_label)

	# Clue Inspection Modal
	_clue_modal = PanelContainer.new()
	_clue_modal.set_anchors_preset(Control.PRESET_CENTER)
	_clue_modal.offset_left = -310
	_clue_modal.offset_right = 310
	_clue_modal.offset_top = -230
	_clue_modal.offset_bottom = 230
	var msb := _style_box(Color(0.05, 0.06, 0.09, 0.95), Color(0.92, 0.68, 0.26, 0.78), 14, 2)
	msb.content_margin_left = 24
	msb.content_margin_right = 24
	msb.content_margin_top = 20
	msb.content_margin_bottom = 20
	_clue_modal.add_theme_stylebox_override("panel", msb)
	_clue_modal.visible = false
	add_child(_clue_modal)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	_clue_modal.add_child(mv)

	_clue_sub = Label.new()
	_clue_sub.add_theme_font_size_override("font_size", 12)
	_clue_sub.add_theme_color_override("font_color", Color(0.95, 0.72, 0.30))
	mv.add_child(_clue_sub)

	_clue_title = Label.new()
	_clue_title.add_theme_font_size_override("font_size", 26)
	_clue_title.add_theme_color_override("font_color", Color(0.97, 0.94, 0.89))
	mv.add_child(_clue_title)

	_clue_img = TextureRect.new()
	_clue_img.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_clue_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_clue_img.custom_minimum_size = Vector2(0, 195)
	mv.add_child(_clue_img)

	_clue_body = Label.new()
	_clue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue_body.add_theme_font_size_override("font_size", 16)
	_clue_body.add_theme_color_override("font_color", Color(0.84, 0.86, 0.89))
	_clue_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(_clue_body)

	_clue_btn = Button.new()
	_clue_btn.text = "COLLECT & CONTINUE"
	_clue_btn.custom_minimum_size = Vector2(220, 48)
	_clue_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_clue_btn.add_theme_font_size_override("font_size", 16)
	_clue_btn.add_theme_color_override("font_color", Color(0.06, 0.05, 0.03))
	_clue_btn.add_theme_stylebox_override("normal", _style_box(Color(0.94, 0.70, 0.26), Color(1, 0.86, 0.56), 8, 1))
	_clue_btn.pressed.connect(func() -> void:
		_clue_modal.visible = false
		if player:
			player.input_locked = false
		var mid := _active_modal_id
		_active_modal_id = ""
		modal_closed.emit(mid)
	)
	mv.add_child(_clue_btn)

	# Files Drawer (top-right drop panel)
	_files_drawer = PanelContainer.new()
	_files_drawer.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_files_drawer.offset_left = -380
	_files_drawer.offset_right = -24
	_files_drawer.offset_top = 74
	_files_drawer.offset_bottom = 420
	var fsb := _style_box(Color(0.04, 0.05, 0.08, 0.94), Color(0.92, 0.68, 0.26, 0.6), 12, 1)
	fsb.content_margin_left = 18
	fsb.content_margin_right = 18
	fsb.content_margin_top = 14
	fsb.content_margin_bottom = 14
	_files_drawer.add_theme_stylebox_override("panel", fsb)
	_files_drawer.visible = false
	add_child(_files_drawer)

	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 10)
	_files_drawer.add_child(fv)
	var fhead := Label.new()
	fhead.text = "COLLECTED EVIDENCE"
	fhead.add_theme_font_size_override("font_size", 13)
	fhead.add_theme_color_override("font_color", Color(0.94, 0.72, 0.28))
	fv.add_child(fhead)
	_files_list = VBoxContainer.new()
	_files_list.add_theme_constant_override("separation", 8)
	fv.add_child(_files_list)

	# Chapter 1 Complete Card
	_chapter_panel = PanelContainer.new()
	_chapter_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_chapter_panel.offset_left = -430
	_chapter_panel.offset_right = -36
	_chapter_panel.offset_top = -150
	_chapter_panel.offset_bottom = 150
	var csb := _style_box(Color(0.04, 0.05, 0.08, 0.92), Color(0.95, 0.72, 0.28, 0.8), 14, 2)
	csb.content_margin_left = 24
	csb.content_margin_right = 24
	csb.content_margin_top = 20
	csb.content_margin_bottom = 20
	_chapter_panel.add_theme_stylebox_override("panel", csb)
	_chapter_panel.visible = false
	add_child(_chapter_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	_chapter_panel.add_child(cv)
	var cb := Label.new()
	cb.text = "END OF CHAPTER 1"
	cb.add_theme_font_size_override("font_size", 13)
	cb.add_theme_color_override("font_color", Color(0.95, 0.72, 0.30))
	cv.add_child(cb)
	var ct := Label.new()
	ct.text = "WHO WAS IN\nTHIS FAMILY?"
	ct.add_theme_font_size_override("font_size", 32)
	ct.add_theme_color_override("font_color", Color(0.97, 0.94, 0.89))
	ct.add_theme_constant_override("line_spacing", -4)
	cv.add_child(ct)
	var cd := Label.new()
	cd.text = "The damp scrap from Site 04 locks right onto the half-torn poster in your own office. The boy holds a brass compass."
	cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cd.add_theme_font_size_override("font_size", 15)
	cd.add_theme_color_override("font_color", Color(0.80, 0.83, 0.88))
	cv.add_child(cd)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	cv.add_child(btns)
	var exp_btn := Button.new()
	exp_btn.text = "EXPLORE OFFICE"
	exp_btn.custom_minimum_size = Vector2(165, 44)
	exp_btn.add_theme_stylebox_override("normal", _style_box(Color(0.94, 0.70, 0.26), Color(1, 0.86, 0.56), 8, 1))
	exp_btn.add_theme_color_override("font_color", Color(0.06, 0.05, 0.03))
	exp_btn.pressed.connect(func() -> void:
		_chapter_panel.visible = false
		_reveal_banner.visible = false
		_hud_root.visible = true
		explore_pressed.emit()
	)
	btns.add_child(exp_btn)
	var rep_btn := Button.new()
	rep_btn.text = "REPLAY"
	rep_btn.custom_minimum_size = Vector2(115, 44)
	rep_btn.add_theme_stylebox_override("normal", _style_box(Color(0.12, 0.14, 0.18), Color(1, 1, 1, 0.25), 8, 1))
	rep_btn.add_theme_color_override("font_color", Color(0.94, 0.92, 0.88))
	rep_btn.pressed.connect(func() -> void:
		replay_pressed.emit()
		GameState.reset_game()
	)
	btns.add_child(rep_btn)


func _on_target_changed(ia: Interactable) -> void:
	if ia != null:
		_interact_btn.text = ia.action_label
		_interact_btn.visible = true
		_reticle_ring.visible = true
		_reticle_dot.color = Color(1.0, 0.78, 0.30, 1.0)
	else:
		_interact_btn.visible = false
		_reticle_ring.visible = false
		_reticle_dot.color = Color(1, 1, 1, 0.62)


func refresh_objective() -> void:
	var obj := GameState.get_objective()
	_obj_eyebrow.text = obj.eyebrow
	_obj_text.text = obj.text
	_obj_hint.text = obj.hint
	_files_btn.text = "FILES (%d)" % GameState.clues.size()


func show_clue_modal(modal_id: String, eyebrow: String, title: String, body: String, tex_path: String = "", btn_text: String = "COLLECT & CONTINUE") -> void:
	_active_modal_id = modal_id
	_clue_sub.text = eyebrow
	_clue_title.text = title
	_clue_body.text = body
	_clue_btn.text = btn_text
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
		empty.add_theme_color_override("font_color", Color(0.66, 0.70, 0.76))
		_files_list.add_child(empty)
		return
	for c in GameState.clues:
		var card := PanelContainer.new()
		var csb := _style_box(Color(0.10, 0.12, 0.16, 0.85), Color(0.92, 0.70, 0.30, 0.25), 8, 1)
		csb.content_margin_left = 10
		csb.content_margin_right = 10
		csb.content_margin_top = 8
		csb.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", csb)
		var v := VBoxContainer.new()
		card.add_child(v)
		var t := Label.new()
		t.text = c.title
		t.add_theme_font_size_override("font_size", 14)
		t.add_theme_color_override("font_color", Color(0.96, 0.86, 0.62))
		v.add_child(t)
		var d := Label.new()
		d.text = c.description
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_font_size_override("font_size", 12)
		d.add_theme_color_override("font_color", Color(0.76, 0.80, 0.84))
		v.add_child(d)
		_files_list.add_child(card)


func _input(event: InputEvent) -> void:
	if not _hud_root.visible or _clue_modal.visible or not player or player.input_locked:
		return
	var vw := get_viewport().get_visible_rect().size.x
	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < vw * 0.42 and _joy_touch_idx == -1:
				_joy_touch_idx = event.index
				_joy_center = _joy_base.global_position + _joy_base.size * 0.5
				_update_joystick(event.position)
			elif event.position.x >= vw * 0.42 and _look_touch_idx == -1:
				_look_touch_idx = event.index
				_last_look_pos = event.position
		else:
			if event.index == _joy_touch_idx:
				_joy_touch_idx = -1
				_joy_knob.position = (_joy_base.size - _joy_knob.size) * 0.5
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
