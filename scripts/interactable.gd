class_name Interactable
extends Area3D

signal interacted

@export var action_verb: String = "INSPECT"
@export var action_label: String = "CLUE"
@export var interact_id: String = ""
@export var interact_range: float = 3.4
@export var enabled: bool = true

var _marker_root: Node3D
var _ring_mesh: MeshInstance3D
var _pulse_time: float = 0.0
var _base_y: float = 0.0


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0


func attach_beacon_ring(radius: float = 0.24, y_offset: float = 0.02, color := Color(0.84, 0.69, 0.40, 0.34)) -> void:
	# Minimal thin brass contact ring on ground (clean, zero floating box artifact!)
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.94
	torus.outer_radius = radius
	torus.rings = 24
	torus.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	torus.material = mat
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = torus
	_ring_mesh.position = Vector3(0, y_offset, 0)
	add_child(_ring_mesh)


func set_beacon_visible(v: bool) -> void:
	if _ring_mesh:
		_ring_mesh.visible = v
	if _marker_root:
		_marker_root.visible = v


func _process(delta: float) -> void:
	if not enabled:
		return
	_pulse_time += delta * 2.1
	if _ring_mesh and _ring_mesh.visible:
		var s := 1.0 + 0.05 * sin(_pulse_time)
		_ring_mesh.scale = Vector3(s, 1.0, s)
	if _marker_root and _marker_root.visible:
		_marker_root.position.y = _base_y + sin(_pulse_time * 1.15) * 0.045


func trigger() -> void:
	if enabled:
		interacted.emit()
