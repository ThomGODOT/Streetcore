extends Camera3D
## Top-down orthographic camera that renders the minimap SubViewport.
## RaceManager calls set_target(car) once the car spawns (via its "Minimap Camera Path" export).

@export var height: float = 100.0       # how high above the car to hover (must be above the tallest thing near the track)
@export var view_size: float = 90.0     # metres of world shown across the minimap - smaller = more zoomed in
@export var follow_offset: Vector3 = Vector3.ZERO
## true  = the map rotates so the car always drives "up" the screen (what racing games use; the arrow stays fixed).
## false = north-up map that never rotates (the arrow rotates instead).
@export var heading_up: bool = true
## Your car's front axle is at +Z (see the wheel positions in mazda.tscn). Set false if a car faces -Z.
@export var forward_is_plus_z: bool = true
## Higher = the map follows the car's rotation more tightly, lower = smoother.
@export var rotation_smoothing: float = 12.0

var target: Node3D
var _yaw: float = 0.0


func _ready() -> void:
	add_to_group("minimap_camera")  # player_marker.gd reads heading_up from here
	projection = PROJECTION_ORTHOGONAL
	size = view_size
	near = 0.5
	far = height + 300.0
	rotation = Vector3(-PI / 2.0, 0.0, 0.0)  # straight down


func set_target(car: Node3D) -> void:
	target = car
	if target != null:
		_yaw = _target_yaw()


func _target_yaw() -> float:
	var f: Vector3 = target.global_transform.basis.z if forward_is_plus_z else -target.global_transform.basis.z
	# Camera yaw that puts the car's forward direction at the top of the screen.
	return atan2(-f.x, -f.z)


func _process(delta: float) -> void:
	if target == null:
		return
	global_position = target.global_position + Vector3(0.0, height, 0.0) + follow_offset
	if heading_up:
		_yaw = lerp_angle(_yaw, _target_yaw(), 1.0 - exp(-rotation_smoothing * delta))
		rotation = Vector3(-PI / 2.0, _yaw, 0.0)
	else:
		rotation = Vector3(-PI / 2.0, 0.0, 0.0)
