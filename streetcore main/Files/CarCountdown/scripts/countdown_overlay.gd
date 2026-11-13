extends Control

@export var car_path: NodePath
@export var counts: Array[String] = ["3", "2", "1", "GO!"]
@export var seconds_per_count: float = 1.0
@export var hide_delay_after_go: float = 0.5

@export var lock_brake_torque: float = 50000.0
@export var fps_lab: Label
@export var haptics: bool = true

const CYAN: Color = Color(0.0, 0.83, 1.0)
const GO_COLOR: Color = Color(0.4, 1.0, 0.5)
## Wheel meta key shared with CarUpgradeApplier: the brake torque the wheel should have once released.
const UNLOCKED_BRAKE_META: String = "unlocked_brake_torque"

signal countdown_finished

@onready var label: Label = %CountdownLabel

var _car: SVD_BODY
var _running: bool = false
var _fps_timer: float = 0.0

func _ready() -> void:
	label.add_theme_font_size_override("font_size", 150)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.08, 0.16, 0.9))
	label.add_theme_constant_override("outline_size", 14)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.resized.connect(func() -> void: label.pivot_offset = label.size * 0.5)
	label.modulate.a = 0.0

	if not car_path.is_empty():
		var node := get_node_or_null(car_path) as SVD_BODY
		if node != null:
			begin(node)
		else:
			push_warning("CountdownOverlay: car_path does not point to an SVD_BODY car.")

func begin(car_node: SVD_BODY) -> void:
	if car_node == null:
		push_error("CountdownOverlay.begin(): car is null.")
		return
	if _running:
		return
	_running = true
	_car = car_node
	visible = true
	_lock_wheels()
	_run_countdown()

func _lock_wheels() -> void:
	if _car.wheels.is_empty():
		_car.refresh_wheels()
	for w in _car.wheels:
		if not w.has_meta(UNLOCKED_BRAKE_META):
			w.set_meta(UNLOCKED_BRAKE_META, w.DT_BrakeTorque)
		w.DT_BrakeTorque = lock_brake_torque

func _unlock_wheels() -> void:
	for w in _car.wheels:
		if w.has_meta(UNLOCKED_BRAKE_META):
			w.DT_BrakeTorque = float(w.get_meta(UNLOCKED_BRAKE_META))
			w.remove_meta(UNLOCKED_BRAKE_META)

func _run_countdown() -> void:
	for i in counts.size():
		var is_go: bool = i == counts.size() - 1
		label.text = counts[i]
		_pulse(is_go)
		await get_tree().create_timer(seconds_per_count, false).timeout

	if is_instance_valid(_car):
		_unlock_wheels()
	countdown_finished.emit()

	await get_tree().create_timer(hide_delay_after_go, false).timeout
	visible = false
	_running = false

func _pulse(is_go: bool) -> void:
	label.scale = Vector2(0.6, 0.6)
	label.modulate = Color(GO_COLOR if is_go else Color(1, 1, 1), 0.0)
	if haptics:
		Input.vibrate_handheld(150 if is_go else 40)

	var life: float = hide_delay_after_go if is_go else seconds_per_count
	var t := create_tween()
	t.tween_property(label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(label, "modulate:a", 1.0, 0.12)
	t.tween_interval(maxf(life - 0.35 - 0.2, 0.0))
	t.tween_property(label, "modulate:a", 0.0, 0.2)

func _process(delta: float) -> void:
	if fps_lab == null:
		return
	_fps_timer += delta
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		fps_lab.text = str(Engine.get_frames_per_second())
