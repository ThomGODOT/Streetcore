extends Control

@export var camera_rig_path: NodePath
@export var rotation_sensitivity: float = 0.01  # radians per pixel of drag

@onready var toggle_button: Button = %ToggleButton
@onready var drag_area: Control = %DragArea

var _rig: CameraRig
var _dragging: bool = false
var _last_x: float = 0.0

func _ready() -> void:
	_rig = get_node(camera_rig_path)
	toggle_button.toggled.connect(_on_toggled)
	drag_area.gui_input.connect(_on_drag_area_input)
	_set_manual(false)

func _on_toggled(pressed: bool) -> void:
	_set_manual(pressed)

func _set_manual(active: bool) -> void:
	drag_area.mouse_filter = Control.MOUSE_FILTER_STOP if active else Control.MOUSE_FILTER_IGNORE
	if _rig:
		_rig.set_manual_mode(active)

func _on_drag_area_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_dragging = true
			_last_x = event.position.x
		else:
			_dragging = false
	elif event is InputEventScreenDrag:
		var delta_x: float = event.position.x - _last_x
		_last_x = event.position.x
		if _rig:
			_rig.apply_manual_rotation(-delta_x * rotation_sensitivity)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_last_x = event.position.x
	elif event is InputEventMouseMotion and _dragging:
		if _rig:
			_rig.apply_manual_rotation(-event.relative.x * rotation_sensitivity)
