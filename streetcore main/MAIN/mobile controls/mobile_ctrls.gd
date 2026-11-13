extends Node2D

@export var base_resolution = Vector2(1024,600)

enum SteeringMode { BUTTONS, TILT }

@export var steering_mode: SteeringMode = SteeringMode.BUTTONS:
	set(value):
		steering_mode = value
		_apply_steering_mode()

@export_group("Tilt Steering")
@export_range(10.0, 90.0, 1.0) var tilt_full_lock_deg: float = 30.0
@export_range(0.0, 15.0, 0.5) var tilt_deadzone_deg: float = 2.0
@export_range(1.0, 40.0, 0.5) var tilt_responsiveness: float = 14.0
@export var tilt_invert: bool = false
@export var calibrate_on_start: bool = true

@export_group("Buttons")
@export var hide_unused_buttons: bool = true
@export var car_path: NodePath
@export var haptics_enabled: bool = true
@export_group("")

var _tilt_neutral: Vector2 = Vector2.ZERO
var _tilt_has_neutral: bool = false
var _tilt_value: float = 0.0
var _calibrate_timer: float = -1.0
var _check_timer: float = 0.0
var _car: Node = null

func _ready() -> void:
	for button_name in ["shiftup", "shiftdown", "handbrake"]:
		var button := get_node_or_null(button_name) as TouchScreenButton
		if button != null:
			button.pressed.connect(_on_haptic_button)
	_apply_steering_mode()
	_update_button_visibility()

func _process(delta: float) -> void:
	_check_timer -= delta
	if _check_timer <= 0.0:
		_check_timer = 0.5
		_update_button_visibility()

func _physics_process(delta: float) -> void:
	if steering_mode != SteeringMode.TILT:
		return
	if _calibrate_timer >= 0.0:
		_calibrate_timer -= delta
		if _calibrate_timer < 0.0:
			calibrate_tilt()
	var g: Vector2 = _gravity_in_screen_plane()
	var target: float = 0.0
	if _tilt_has_neutral and g.length() > 3.0:
		var angle_deg: float = rad_to_deg(_tilt_neutral.angle_to(g))
		if tilt_invert:
			angle_deg = -angle_deg
		var span: float = maxf(tilt_full_lock_deg - tilt_deadzone_deg, 1.0)
		var amount: float = clampf((absf(angle_deg) - tilt_deadzone_deg)/span, 0.0, 1.0)
		target = signf(angle_deg)*amount
	_tilt_value = lerpf(_tilt_value, target, 1.0 - exp(-tilt_responsiveness*delta))
	_set_action_strength("kb_steer_right", maxf(_tilt_value, 0.0))
	_set_action_strength("kb_steer_left", maxf(-_tilt_value, 0.0))

func calibrate_tilt() -> void:
	var g: Vector2 = _gravity_in_screen_plane()
	if g.length() > 3.0:
		_tilt_neutral = g.normalized()
		_tilt_has_neutral = true

func _gravity_in_screen_plane() -> Vector2:
	var a: Vector3 = Input.get_accelerometer()
	return Vector2(a.x, a.y)

func _apply_steering_mode() -> void:
	if not is_node_ready():
		return
	var tilt: bool = steering_mode == SteeringMode.TILT
	for button_name in ["left", "right"]:
		var button := get_node_or_null(button_name) as CanvasItem
		if button != null:
			button.visible = not tilt
	_set_action_strength("kb_steer_left", 0.0)
	_set_action_strength("kb_steer_right", 0.0)
	_tilt_value = 0.0
	if tilt and calibrate_on_start:
		_tilt_has_neutral = false
		_calibrate_timer = 0.4

func _set_action_strength(action: StringName, strength: float) -> void:
	if not InputMap.has_action(action):
		return
	if strength > 0.01:
		Input.action_press(action, strength)
	elif Input.is_action_pressed(action):
		Input.action_release(action)

func _update_button_visibility() -> void:
	var clutch := get_node_or_null("clutch") as CanvasItem
	if clutch == null:
		return
	if not hide_unused_buttons:
		clutch.visible = true
		return
	if _car == null or not is_instance_valid(_car):
		_car = _find_car()
	if _car == null:
		return
	var controls: Variant = _car.get("Controls")
	if controls == null:
		return
	var assistance: Variant = controls.get("AST_shift_assistance")
	if assistance == null:
		return
	
	clutch.visible = int(assistance) <= 0

func _find_car() -> Node:
	if car_path != NodePath():
		return get_node_or_null(car_path)
	var scene: Node = get_tree().current_scene
	if scene == null:
		return null
	return _search_for_car(scene)


func _search_for_car(node: Node) -> Node:
	if node is SVD_BODY:
		return node
	for child in node.get_children():
		var found: Node = _search_for_car(child)
		if found != null:
			return found
	return null

func _on_haptic_button() -> void:
	if haptics_enabled and OS.has_feature("mobile"):
		Input.vibrate_handheld(18)
