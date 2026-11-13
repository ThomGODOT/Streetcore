extends Node3D
class_name EngineSoundBridge

@export var forced_induction_path: NodePath

@onready var car: SVD_BODY = get_parent()
var _forced_induction: SVD_FORCED_INDUCTION #ForcedInductionSystem

var rpm: float = 0.0
var throttle: float = 0.0

var vvt: bool = false
var TurboEnabled: bool = false
var SuperchargerEnabled: bool = false
var turbopsi: float = 0.0
var MaxPSI: float = 1.0

var gaspedal: float = 0.0
var DeadRPM: float = 100.0

var gearstress: float = 0.0
var whinepitch: float = 0.0
@export var GearGap: float = 60000.0


func _ready() -> void:
	DeadRPM = car.EN_IdleRPM * 0.125
	if not forced_induction_path.is_empty():
		_forced_induction = get_node(forced_induction_path)


## Called by CarSpawner once it creates the car's ForcedInductionSystem node.
func set_forced_induction(fi:SVD_FORCED_INDUCTION) -> void: #ForcedInductionSystem
	_forced_induction = fi


func _physics_process(_delta: float) -> void:
	rpm = car.rpm
	throttle = car.throttle
	gaspedal = car.analog_accelerate

	gearstress = abs(car.engine_resistance)
	whinepitch = abs(car.rpm_speed - car.rpm)

	if _forced_induction:
		TurboEnabled = _forced_induction.TurboEnabled
		SuperchargerEnabled = _forced_induction.SuperchargerEnabled
		turbopsi = _forced_induction.turbopsi
		MaxPSI = _forced_induction.MaxPSI
		vvt = _forced_induction.vvt
