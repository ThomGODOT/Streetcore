extends Control
## Heading arrow drawn in the middle of the minimap.
## Heading-up map (default): the map rotates, so the arrow stays pointing up.
## North-up map: the arrow rotates with the car. It reads `heading_up` from minimap_camera.gd.
## Target is set by RaceManager once the car spawns.

@export var marker_color: Color = Color(0.0, 0.83, 1.0)
@export var outline_color: Color = Color(0.0, 0.08, 0.16, 0.9)
@export var marker_size: float = 9.0
## Your car's front axle is at +Z. Set false if a car faces -Z.
@export var forward_is_plus_z: bool = true
@export var rotation_smoothing: float = 12.0

var target: Node3D
var _angle: float = 0.0


func set_target(car: Node3D) -> void:
	target = car


func _process(delta: float) -> void:
	var cam := get_tree().get_first_node_in_group("minimap_camera")
	var heading_up: bool = cam == null or bool(cam.get("heading_up"))
	if heading_up or target == null:
		_angle = 0.0
	else:
		var f: Vector3 = target.global_transform.basis.z if forward_is_plus_z else -target.global_transform.basis.z
		# 0 = arrow up (north). Positive = clockwise on screen.
		_angle = lerp_angle(_angle, atan2(f.x, -f.z), 1.0 - exp(-rotation_smoothing * delta))
	queue_redraw()


func _draw() -> void:
	# Rotate the drawing around the centre instead of rotating the Control (its pivot isn't known inside a container).
	draw_set_transform(size / 2.0, _angle, Vector2.ONE)
	var tip := Vector2(0.0, -marker_size)
	var left := Vector2(-marker_size * 0.6, marker_size * 0.6)
	var right := Vector2(marker_size * 0.6, marker_size * 0.6)
	draw_colored_polygon(PackedVector2Array([tip, left, right]), marker_color)
	draw_polyline(PackedVector2Array([tip, left, right, tip]), outline_color, 2.0)
