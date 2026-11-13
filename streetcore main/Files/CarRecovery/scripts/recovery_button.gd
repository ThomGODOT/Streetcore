extends Button

@export var car_recovery_path: NodePath
@export var hold_time: float = 0.4

const CYAN: Color = Color(0.0, 0.83, 1.0)

var _recovery: CarRecovery
var _held: float = 0.0
var _holding: bool = false

func _ready() -> void:
	if not car_recovery_path.is_empty():
		_recovery = get_node_or_null(car_recovery_path) as CarRecovery
	if _recovery == null:
		_recovery = get_tree().get_first_node_in_group("car_recovery") as CarRecovery
	if _recovery == null:
		push_warning("RecoveryButton: no CarRecovery found - set car_recovery_path.")

	_apply_style()
	button_down.connect(_on_down)
	button_up.connect(_reset)
	set_process(false)

func _apply_style() -> void:
	var normal := _box(Color(0.0, 0.83, 1.0, 0.1))
	var hover := _box(Color(0.0, 0.83, 1.0, 0.2))
	var pressed := _box(Color(0.0, 0.83, 1.0, 0.32))
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", pressed)
	add_theme_stylebox_override("focus", pressed)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		add_theme_color_override(c, CYAN)
	focus_mode = Control.FOCUS_NONE

func _box(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = CYAN
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	return sb

func _on_down() -> void:
	if hold_time <= 0.0:
		_fire()
		return
	_holding = true
	_held = 0.0
	set_process(true)

func _process(delta: float) -> void:
	if not _holding:
		return
	_held += delta
	queue_redraw()
	if _held >= hold_time:
		_fire()
		_reset()

func _reset() -> void:
	_holding = false
	_held = 0.0
	set_process(false)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED or what == NOTIFICATION_VISIBILITY_CHANGED:
		_reset()

func _fire() -> void:
	if _recovery != null:
		_recovery.recover()

func _draw() -> void:
	if _held > 0.0 and hold_time > 0.0:
		var radius: float = minf(size.x, size.y) * 0.5 - 3.0
		draw_arc(size * 0.5, radius, -PI / 2.0, -PI / 2.0 + TAU * clampf(_held / hold_time, 0.0, 1.0), 32, CYAN, 4.0, true)
