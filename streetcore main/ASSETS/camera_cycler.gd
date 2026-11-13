@tool
extends Node

signal camera_changed(camera: Camera3D)

@export_group("Setti")
@export var cameras: Array[NodePath]
@export var cycle: int: set = xc
@export var change_cam_key: String

func xc(val: int) -> void:
	if cameras.is_empty():
		cycle = 0
		return
	cycle = wrapi(val, 0, cameras.size())
	
	if not is_inside_tree():
		return
	var target := get_node_or_null(cameras[cycle]) as Camera3D
	if target == null:
		return
	target.make_current()
	camera_changed.emit(target)

func next_camera() -> void:
	xc(cycle + 1)

func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not InputMap.has_action(change_cam_key):
		return
	if event.is_action_pressed(change_cam_key):
		next_camera()
