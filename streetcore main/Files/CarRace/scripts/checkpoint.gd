extends Area3D
class_name RaceCheckpoint

@export var is_finish_line: bool = false
signal car_passed(car: RigidBody3D)

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	monitoring = true
	monitorable = false

func _on_body_entered(body: Node3D) -> void:
	if body is RigidBody3D and body.is_in_group("player_car"):
		car_passed.emit(body)
