class_name PlayerController
extends CharacterBody3D

signal target_changed(interactable: Interactable)
signal flashlight_changed(is_on: bool)

@export var move_speed: float = 3.2
@export var base_look_sensitivity: float = 0.0046
@export var gravity: float = 14.0
@export var footstep_sfx: String = "res://assets/audio/footstep_wet.wav"

var camera: Camera3D
var flashlight: SpotLight3D
var has_flashlight: bool = false
var flashlight_on: bool = false
var input_locked: bool = true
var cinematic_mode: bool = false
var bob_enabled: bool = true

var _yaw: float = 0.0
var _pitch: float = 0.0
var _eye_height: float = 1.62
var _bob_time: float = 0.0
var _step_accum: float = 0.0
var _step_player: AudioStreamPlayer
var _current_target: Interactable = null
var _joystick_vec: Vector2 = Vector2.ZERO
var _mouse_dragging: bool = false


func _ready() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.68
	col.shape = cap
	col.position = Vector3(0, 0.84, 0)
	add_child(col)

	camera = Camera3D.new()
	camera.name = "PlayerCamera"
	camera.position = Vector3(0, _eye_height, 0)
	camera.fov = 62.0
	camera.near = 0.05
	camera.far = 90.0
	add_child(camera)

	# Lightweight unshadowed detective torch attached to camera
	flashlight = SpotLight3D.new()
	flashlight.position = Vector3(0.18, -0.14, -0.1)
	flashlight.light_color = Color(1.0, 0.90, 0.72)
	flashlight.light_energy = 3.2
	flashlight.spot_range = 11.5
	flashlight.spot_angle = 30.0
	flashlight.spot_angle_attenuation = 1.5
	flashlight.shadow_enabled = false
	flashlight.visible = false
	camera.add_child(flashlight)

	_step_player = AudioStreamPlayer.new()
	_step_player.volume_db = -10.0
	add_child(_step_player)

	_yaw = rotation.y


func set_flashlight_enabled(allowed: bool, default_on: bool = false) -> void:
	has_flashlight = allowed
	flashlight_on = allowed and default_on
	flashlight.visible = flashlight_on
	flashlight_changed.emit(flashlight_on)


func toggle_flashlight() -> void:
	if not has_flashlight:
		return
	flashlight_on = not flashlight_on
	flashlight.visible = flashlight_on
	GameState.play_sfx("res://assets/audio/lamp_click.wav", -5.0)
	flashlight_changed.emit(flashlight_on)


func set_pose(pos: Vector3, yaw_deg: float, pitch_deg: float = -4.0) -> void:
	global_position = pos
	_yaw = deg_to_rad(yaw_deg)
	_pitch = deg_to_rad(pitch_deg)
	rotation = Vector3(0, _yaw, 0)
	camera.rotation = Vector3(_pitch, 0, 0)
	camera.position = Vector3(0, _eye_height, 0)


func set_joystick(vec: Vector2) -> void:
	_joystick_vec = vec


func add_look_delta(dx: float, dy: float) -> void:
	if input_locked or cinematic_mode:
		return
	var sens := base_look_sensitivity * GameState.look_sensitivity
	var y_sign := -1.0 if GameState.invert_y else 1.0
	_yaw -= dx * sens
	_pitch = clamp(_pitch - dy * sens * y_sign, deg_to_rad(-62.0), deg_to_rad(58.0))
	rotation.y = _yaw
	camera.rotation.x = _pitch


func _unhandled_input(event: InputEvent) -> void:
	if input_locked or cinematic_mode:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_dragging = event.pressed
	elif event is InputEventMouseMotion and _mouse_dragging:
		add_look_delta(event.relative.x, event.relative.y)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			toggle_flashlight()
		elif event.keycode == KEY_E:
			interact_current()


func _physics_process(delta: float) -> void:
	if cinematic_mode:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var move_2d := _joystick_vec
	if not input_locked:
		var kb := Vector2.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			kb.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			kb.y += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			kb.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			kb.x += 1.0
		if kb.length_squared() > 0.01:
			move_2d = kb.normalized()
	else:
		move_2d = Vector2.ZERO

	if move_2d.length() > 1.0:
		move_2d = move_2d.normalized()

	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var dir := (right * move_2d.x + forward * (-move_2d.y))
	dir.y = 0.0
	if dir.length_squared() > 0.001:
		velocity.x = lerp(velocity.x, dir.x * move_speed, 10.0 * delta)
		velocity.z = lerp(velocity.z, dir.z * move_speed, 10.0 * delta)
	else:
		velocity.x = lerp(velocity.x, 0.0, 12.0 * delta)
		velocity.z = lerp(velocity.z, 0.0, 12.0 * delta)

	move_and_slide()

	var speed := Vector2(velocity.x, velocity.z).length()
	if bob_enabled and speed > 0.25 and is_on_floor():
		_bob_time += delta * (speed * 2.55)
		camera.position.y = _eye_height + sin(_bob_time * 2.0) * 0.028
		_step_accum += speed * delta
		if _step_accum >= 1.25:
			_step_accum = 0.0
			if not GameState.muted and GameState.master_volume > 0.01:
				var st := load(footstep_sfx) as AudioStream
				if st:
					_step_player.stream = st
					_step_player.pitch_scale = randf_range(0.92, 1.08)
					_step_player.play()
	else:
		camera.position.y = lerp(camera.position.y, _eye_height, 8.0 * delta)
		_step_accum = 0.65

	_update_interact_target()


func _update_interact_target() -> void:
	if input_locked or cinematic_mode:
		if _current_target != null:
			_current_target = null
			target_changed.emit(null)
		return

	var cam_pos := camera.global_position
	var cam_fwd := -camera.global_transform.basis.z
	var best: Interactable = null
	var best_score: float = -999.0

	for node in get_tree().get_nodes_in_group("interactable"):
		var ia := node as Interactable
		if not ia or not ia.enabled or not ia.is_visible_in_tree():
			continue
		var to_obj := ia.global_position - cam_pos
		var dist := to_obj.length()
		if dist > ia.interact_range or dist < 0.05:
			continue
		var dot := cam_fwd.dot(to_obj.normalized())
		if dot < 0.58:
			continue
		var score := dot * 2.0 - dist * 0.26
		if score > best_score:
			best_score = score
			best = ia

	if best != _current_target:
		_current_target = best
		target_changed.emit(_current_target)


func interact_current() -> void:
	if _current_target and _current_target.enabled:
		_current_target.trigger()


func cinematic_focus(target_cam_pos: Vector3, look_at_world: Vector3, duration: float = 1.15) -> void:
	cinematic_mode = true
	input_locked = true
	_joystick_vec = Vector2.ZERO
	target_changed.emit(null)

	var target_xf := Transform3D(Basis.IDENTITY, target_cam_pos).looking_at(look_at_world, Vector3.UP)
	var start_xf := camera.global_transform
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(t: float) -> void:
		camera.global_transform = start_xf.interpolate_with(target_xf, t)
	, 0.0, 1.0, duration)
	await tw.finished


func release_cinematic(return_pos: Vector3, yaw_deg: float, pitch_deg: float = -4.0) -> void:
	cinematic_mode = false
	input_locked = false
	set_pose(return_pos, yaw_deg, pitch_deg)
