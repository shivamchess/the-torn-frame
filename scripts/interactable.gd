class_name Interactable
extends Area3D

signal interacted

@export var action_label: String = "INSPECT"
@export var interact_id: String = ""
@export var interact_range: float = 3.2
@export var enabled: bool = true

var _ring_mesh: MeshInstance3D
var _pulse_time: float = 0.0


func _ready() -> void:
	add_to_group("interactable")
	collision_layer = 2
	collision_mask = 0


func attach_beacon_ring(radius: float = 0.28, y_offset: float = 0.02, color := Color(1.0, 0.72, 0.25, 0.85)) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.84
	torus.outer_radius = radius
	torus.rings = 24
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = Color(color.r, color.g, color.b)
	mat.emission_energy_multiplier = 2.0
	torus.material = mat
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.mesh = torus
	_ring_mesh.position = Vector3(0, y_offset, 0)
	add_child(_ring_mesh)


func set_beacon_visible(v: bool) -> void:
	if _ring_mesh:
		_ring_mesh.visible = v


func _process(delta: float) -> void:
	if _ring_mesh and _ring_mesh.visible:
		_pulse_time += delta * 2.4
		var s := 1.0 + 0.09 * sin(_pulse_time)
		_ring_mesh.scale = Vector3(s, 1.0, s)
		var mat := _ring_mesh.mesh.surface_get_material(0) as StandardMaterial3D
		if mat:
			mat.albedo_color.a = 0.48 + 0.36 * (0.5 + 0.5 * sin(_pulse_time))


func trigger() -> void:
	if enabled:
		interacted.emit()
