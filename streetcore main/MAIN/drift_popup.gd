extends Label
class_name SVD_DriftPopup

@export var vfx_path: NodePath
@export var hold_time: float = 1.2
@export var banked_color: Color = Color(0.2, 1.0, 1.0)
@export var drifting_color: Color = Color(1.0, 1.0, 1.0)
@export var lost_color: Color = Color(1.0, 0.3, 0.25)

var _vfx: SVD_VFX
var _tween: Tween

func _ready() -> void:
	modulate.a = 0.0
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pivot_offset = size * 0.5
	if not vfx_path.is_empty():
		bind(get_node_or_null(vfx_path) as SVD_VFX)

func bind(vfx: SVD_VFX) -> void:
	if _vfx != null and is_instance_valid(_vfx):
		_vfx.drift_started.disconnect(_on_started)
		_vfx.drift_score_changed.disconnect(_on_score)
		_vfx.drift_ended.disconnect(_on_ended)
	_vfx = vfx
	if _vfx == null:
		return
	_vfx.drift_started.connect(_on_started)
	_vfx.drift_score_changed.connect(_on_score)
	_vfx.drift_ended.connect(_on_ended)

func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

func _on_started() -> void:
	_kill_tween()
	modulate = Color(drifting_color, 1.0)
	text = "DRIFT"

func _on_score(score: int, multiplier: float) -> void:
	text = "DRIFT  %d   x%.1f" % [score, multiplier]
	modulate = Color(drifting_color, 1.0)

func _on_ended(score: int, banked: bool) -> void:
	_kill_tween()
	if banked:
		text = "+%d" % score
		modulate = Color(banked_color, 1.0)
		scale = Vector2(1.35, 1.35)
	else:
		text = "LOST" if score > 0 else ""
		modulate = Color(lost_color, 1.0)
		scale = Vector2.ONE
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector2.ONE, 0.2)
	_tween.tween_interval(hold_time)
	_tween.tween_property(self, "modulate:a", 0.0, 0.4)
