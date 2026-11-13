extends Node
class_name CarRecovery

@export var race_manager_path: NodePath

@export var flip_dot_threshold: float = 0.2
@export var flip_hold_time: float = 1.5
@export var respawn_height_offset: float = 1.0
@export var cooldown: float = 1.0
@export var respawn_heading_offset_degrees: float = 0.0

signal recovered

var _car: SVD_BODY
var _spawn_transform: Transform3D
var _race_manager: RaceManager
var _flip_timer: float = 0.0
var _cooldown_left: float = 0.0

func _ready() -> void:
	add_to_group("car_recovery")
	_find_race_manager()

func _find_race_manager() -> void:
	if _race_manager != null:
		return
	if not race_manager_path.is_empty():
		_race_manager = get_node_or_null(race_manager_path) as RaceManager
	if _race_manager == null:
		_race_manager = get_tree().get_first_node_in_group("race_manager") as RaceManager

func set_car(car_node: SVD_BODY, spawn_transform: Transform3D) -> void:
	_car = car_node
	_spawn_transform = spawn_transform
	_flip_timer = 0.0

func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	if _car == null:
		return
	
	var up_dot: float = _car.global_transform.basis.y.dot(Vector3.UP)
	if up_dot < flip_dot_threshold:
		_flip_timer += delta
		if _flip_timer >= flip_hold_time:
			recover()
			_flip_timer = 0.0
	else:
		_flip_timer = 0.0

func recover() -> void:
	if _car == null or _cooldown_left > 0.0:
		return
	_cooldown_left = cooldown
	
	var target: Transform3D = _get_recovery_transform()
	target.basis = target.basis.orthonormalized()
	if respawn_heading_offset_degrees != 0.0:
		target.basis = Basis(Vector3.UP, deg_to_rad(respawn_heading_offset_degrees)) * target.basis
	target.origin += Vector3.UP * respawn_height_offset
	
	_car.global_transform = target
	_car.linear_velocity = Vector3.ZERO
	_car.angular_velocity = Vector3.ZERO
	recovered.emit()

func _get_recovery_transform() -> Transform3D:
	_find_race_manager()
	if _race_manager != null and _race_manager.has_checkpoint():
		return _race_manager.get_last_checkpoint_transform()
	return _spawn_transform
