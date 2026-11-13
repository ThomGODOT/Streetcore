extends Node
class_name CarUpgradeApplier

## Applies the purchased Garage upgrades to the car this node is a child of.

@export_group("Testing")
## TEMPORARY: weakens the stock car so upgrade effects are easy to feel. Turn OFF before release.
@export var test_detune_enabled: bool = true
## Stock engine power (EN_RevUpSpeed) is scaled by this while testing.
@export_range(0.2, 1.0, 0.05) var test_power_scale: float = 0.6
## Stock brake torque is scaled by this while testing.
@export_range(0.2, 1.0, 0.05) var test_brake_scale: float = 0.6
## Stock tire grip multiplier is scaled by this while testing (keep above ~0.8 or the car gets hard to drive).
@export_range(0.5, 1.0, 0.01) var test_grip_scale: float = 0.85
## Stock mass is scaled by this while testing (above 1.0 = heavier, so a weight upgrade is noticeable).
@export_range(1.0, 1.5, 0.05) var test_mass_scale: float = 1.15
## Let the Garage "turbo" category control forced induction: Stock tier = naturally aspirated,
## Turbo Kit / Bigger Turbo / Race Turbo = boost from the catalog. Turn off to leave the car scene's own turbo alone.
@export var manage_turbo: bool = true
## Prints the stock values and applied multipliers to the Output panel every time upgrades are applied.
@export var debug_print: bool = true

@onready var car: SVD_BODY = get_parent()

var car_id: String = ""

var _base_captured: bool = false
var _base_rev_up: float
var _base_max_rpm: float
var _base_final_drive: float
var _base_fi_type: int
var _base_spool_decay: float
var _base_mass: float
var _base_wheel_brake_torque: Array = []
var _base_wheel_friction_mult: Array = []

func _ready() -> void:
	if car_id.is_empty():
		car_id = PlayerCars.get_selected_car_id()
	call_deferred("capture_and_apply")
	Garage.upgrade_purchased.connect(_on_upgrade_purchased)

func _on_upgrade_purchased(purchased_car_id: String, _category: String, _tier: int) -> void:
	if purchased_car_id == car_id:
		apply_upgrades()

func capture_and_apply() -> void:
	if car == null:
		push_error("CarUpgradeApplier: parent node is not an SVD_BODY car.")
		return
	if car.wheels.is_empty():
		car.refresh_wheels()
	_capture_base_stats()
	apply_upgrades()

func _capture_base_stats() -> void:
	if _base_captured:
		return
	var power_scale: float = test_power_scale if test_detune_enabled else 1.0
	var brake_scale: float = test_brake_scale if test_detune_enabled else 1.0
	var grip_scale: float = test_grip_scale if test_detune_enabled else 1.0
	var mass_scale: float = test_mass_scale if test_detune_enabled else 1.0

	_base_rev_up = car.EN_RevUpSpeed * power_scale
	_base_max_rpm = car.EN_MaxRPM
	_base_final_drive = car.GB_FinalDriveRatio
	_base_mass = car.mass * mass_scale
	_base_fi_type = car.FI_Type
	_base_spool_decay = car.TURBO_SpoolDecay

	_base_wheel_brake_torque.clear()
	_base_wheel_friction_mult.clear()
	for w in car.wheels:
		# If the countdown has locked the wheels, the real value is stored in this meta key.
		var real_brake: float = float(w.get_meta("unlocked_brake_torque", w.DT_BrakeTorque))
		_base_wheel_brake_torque.append(real_brake * brake_scale)
		_base_wheel_friction_mult.append(w.TR_friction_multiplier * grip_scale)

	if test_detune_enabled:
		push_warning("CarUpgradeApplier: TEST DETUNE is ON (power x%.2f, brakes x%.2f, grip x%.2f, mass x%.2f). Turn it off in the 'car upgrade' node before release." % [test_power_scale, test_brake_scale, test_grip_scale, test_mass_scale])

	_base_captured = true

func apply_upgrades() -> void:
	if not _base_captured or car == null:
		return

	var power_mult: float = Garage.get_multiplier(car_id, "engine", "power_mult")
	var rpm_mult: float = Garage.get_multiplier(car_id, "engine", "rpm_mult")
	var final_drive_mult: float = Garage.get_multiplier(car_id, "transmission", "final_drive_mult")
	var mass_mult: float = Garage.get_multiplier(car_id, "weight", "mass_mult")
	var brake_mult: float = Garage.get_multiplier(car_id, "brakes", "brake_mult")
	var grip_mult: float = Garage.get_multiplier(car_id, "tires", "grip_mult")

	car.EN_RevUpSpeed = _base_rev_up * power_mult
	car.EN_MaxRPM = _base_max_rpm * rpm_mult
	car.GB_FinalDriveRatio = _base_final_drive * final_drive_mult
	car.mass = _base_mass * mass_mult

	for i in car.wheels.size():
		if i >= _base_wheel_brake_torque.size():
			break
		var w: SVD_WHEEL = car.wheels[i]
		var target_brake: float = _base_wheel_brake_torque[i] * brake_mult
		if w.has_meta("unlocked_brake_torque"):
			w.set_meta("unlocked_brake_torque", target_brake)  # wheels are locked by the countdown; applied on release
		else:
			w.DT_BrakeTorque = target_brake
		w.TR_friction_multiplier = _base_wheel_friction_mult[i] * grip_mult

	if manage_turbo:
		_apply_turbo(Garage.get_tier_data(car_id, "turbo"))

	if debug_print:
		print("[Upgrades] car=%s | engine power x%.2f -> RevUp %.0f | rpm x%.2f -> MaxRPM %.0f | final drive x%.2f -> %.3f | weight x%.2f -> %.0f kg | brakes x%.2f -> %.1f | tires grip x%.2f -> %.3f | turbo %s %.1f psi (max +%.0f%% torque)" % [
			car_id,
			power_mult, car.EN_RevUpSpeed,
			rpm_mult, car.EN_MaxRPM,
			final_drive_mult, car.GB_FinalDriveRatio,
			mass_mult, car.mass,
			brake_mult, float(car.wheels[0].get_meta("unlocked_brake_torque", car.wheels[0].DT_BrakeTorque)) if not car.wheels.is_empty() else 0.0,
			grip_mult, car.wheels[0].TR_friction_multiplier if not car.wheels.is_empty() else 0.0,
			"ON" if (car.FI_Enabled and car.FI_Type != 0) else "OFF", car.TURBO_MaxBoostPSI, car.FI_MaxTorqueGain * 100.0,
		])

## Maps the Garage turbo tier onto car.gd's forced induction.
## max_psi -> TURBO_MaxBoostPSI, spool_rate -> TURBO_SpoolRate, bleed_rate -> TURBO_SpoolDecay (relative to the car's own value).
## power_per_psi -> FI_MaxTorqueGain (max_psi * power_per_psi = the most extra torque the turbo can add, e.g. 10 psi * 0.025 = +25%).
func _apply_turbo(tier: Dictionary) -> void:
	var has_supercharger: bool = _base_fi_type == 2 or _base_fi_type == 3
	if not bool(tier.get("enabled", false)):
		# Naturally aspirated (keep a supercharger if the car has one).
		car.FI_Type = 2 if has_supercharger else 0
		car.FI_Enabled = has_supercharger
		return
	var max_psi: float = float(tier.get("max_psi", car.TURBO_MaxBoostPSI))
	car.FI_Type = 3 if has_supercharger else 1
	car.FI_Enabled = true
	car.TURBO_MaxBoostPSI = max_psi
	car.TURBO_SpoolRate = float(tier.get("spool_rate", car.TURBO_SpoolRate))
	car.TURBO_SpoolDecay = _base_spool_decay * float(tier.get("bleed_rate", 4.0)) / 4.0
	car.FI_MaxTorqueGain = max_psi * float(tier.get("power_per_psi", 0.03))

func get_natural_rev_up() -> float:
	if not _base_captured:
		return 0.0
	return _base_rev_up * Garage.get_multiplier(car_id, "engine", "power_mult")

func get_natural_max_rpm() -> float:
	if not _base_captured:
		return 0.0
	return _base_max_rpm * Garage.get_multiplier(car_id, "engine", "rpm_mult")
