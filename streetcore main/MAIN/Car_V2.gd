extends SVD_BODY

@export_group("Steering Physics")
@export var STEER_PhysicsEnabled: bool = true

## Rotational inertia of the steering system. Lower = snappier, higher = heavier.
@export_range(0.05, 5.0, 0.05) var STEER_SteeringInertia: float = 0.04
## How hard the "driver" pulls the wheels toward the requested angle (N*m per radian).
@export_range(20.0, 600.0, 5.0) var STEER_InputStiffness: float = 550.0
## Steering damping. Safe at any value now.
@export_range(0.0, 100.0, 1.0) var STEER_Damping: float = 18.0
## Multiplier on the tyre self-aligning torque (how strongly the wheel wants to straighten out).
@export_range(0.0, 30.0, 0.01) var STEER_SelfAlignStrength: float = 25.0
@export_range(0.0, 1200.0, 10.0) var STEER_MaxSelfAlignTorque: float = 320.0

@export_range(0.0, 0.50, 0.005) var STEER_MechanicalTrail: float = 0.05
@export_range(0.0, 0.25, 0.005) var STEER_PneumaticTrail: float = 0.035
@export_range(0.0, 15.0, 0.1) var STEER_CasterAngleDeg: float = 7.5
## Pneumatic trail fades to zero as lateral slip reaches this value (tyre near its limit).
@export_range(0.01, 1.0, 0.01) var STEER_PneumaticTrailFadeSlip: float = 0.28
@export_range(60.0, 1440.0, 30.0) var STEER_MaxRateDegPerSec: float = 900.0

## Below this speed the self-aligning torque is mostly faded out (parking-lot speeds).
@export_range(0.0, 30.0, 0.5) var STEER_MinSelfAlignSpeedKmh: float = 5.0
@export_range(0.0, 1.0, 0.01) var STEER_LowSpeedBlend: float = 0.05
@export_range(0.0, 2.0, 0.01) var STEER_SelfAlignSpeedScale: float = 1.15
## Converts the tyre impulse from the wheel solver into the force units the torque is tuned for.
@export_range(0.0, 1.0, 0.001) var STEER_ImpulseToForceScale: float = 1.0

var STEER_CurrentAngleRad: float = 0.0
var STEER_CurrentRateRadS: float = 0.0
var STEER_TargetAngleRad: float = 0.0
var STEER_AlignTorqueNm: float = 0.0
var STEER_FrontLateralForceN: float = 0.0
var STEER_FrontAverageSlip: float = 0.0
var STEER_Active: bool = false

var _steer_initialized: bool = false

const STEER_WHEEL_HZ_REF: float = 60.0


func _ready() -> void:
	super._ready()
	_reset_steering_state()


func _reset_steering_state() -> void:
	_steer_initialized = false
	STEER_CurrentAngleRad = 0.0
	STEER_CurrentRateRadS = 0.0
	STEER_TargetAngleRad = 0.0
	STEER_AlignTorqueNm = 0.0
	STEER_Active = false


func controls(d_scale) -> void:
	super.controls(d_scale)
	# d_scale is delta * 60. Clamp so one long frame can't cause a huge step.
	var delta: float = clampf(float(d_scale) / STEER_WHEEL_HZ_REF, 0.0001, 0.05)
	_update_steering_physics(delta)


func _update_steering_physics(delta: float) -> void:
	STEER_Active = false
	STEER_AlignTorqueNm = 0.0
	STEER_FrontLateralForceN = 0.0
	STEER_FrontAverageSlip = 0.0

	var max_steer_rad: float = deg_to_rad(maxf(MEASURE_est_max_steer, 1.0))
	STEER_TargetAngleRad = clampf(steer_output, -1.0, 1.0) * max_steer_rad

	# Physics steering off: wheels simply follow the request, and the state stays in sync so switching it on
	# later doesn't snap.
	if not STEER_PhysicsEnabled or DB_steer_disabled:
		STEER_CurrentAngleRad = STEER_TargetAngleRad
		STEER_CurrentRateRadS = 0.0
		return

	if not _steer_initialized:
		STEER_CurrentAngleRad = STEER_TargetAngleRad
		STEER_CurrentRateRadS = 0.0
		_steer_initialized = true

	var chassis_basis: Basis = global_transform.basis.orthonormalized()
	var chassis_up: Vector3 = chassis_basis.y
	var forward_speed: float = linear_velocity.dot(chassis_basis.z)
	var speed_abs_kmh: float = absf(forward_speed) * 3.6

	# ---- Self-aligning torque from the front tyres -------------------------------------------------
	# Moment about the steering axis = -(sideways tyre force along the wheel's own axle) * trail.
	# Steering a wheel to the left of the travel direction makes the tyre push sideways, and that push acts
	# behind the steering axis, so it turns the wheel back toward the direction of travel.
	var impulse_to_force: float = STEER_ImpulseToForceScale / maxf(delta * STEER_WHEEL_HZ_REF, 0.0001)
	var sum_moment: float = 0.0
	var sum_force_abs: float = 0.0
	var sum_slip: float = 0.0
	var grounded_front: int = 0

	for other in steer_wheels:
		var wheel: SVD_WHEEL = other as SVD_WHEEL
		if wheel == null or not is_instance_valid(wheel) or not wheel.STATE_grounded:
			continue

		var lateral_axis: Vector3 = wheel.global_transform.basis.x
		lateral_axis -= chassis_up * lateral_axis.dot(chassis_up)
		if lateral_axis.length_squared() < 0.25:
			continue
		lateral_axis = lateral_axis.normalized()

		var tire_impulse: Vector3 = wheel.impulse[1]
		var lateral_force: float = tire_impulse.dot(lateral_axis) * impulse_to_force
		if not is_finite(lateral_force):
			continue

		var lateral_slip: float = float(wheel.OUTPUT_lateral_slip)
		if not is_finite(lateral_slip):
			lateral_slip = 0.0

		var slip_for_trail: float = clampf(absf(lateral_slip) / maxf(STEER_PneumaticTrailFadeSlip, 0.001), 0.0, 1.0)
		var caster_rad: float = deg_to_rad(STEER_CasterAngleDeg)
		var mechanical_trail: float = STEER_MechanicalTrail * cos(caster_rad)
		var pneumatic_trail: float = STEER_PneumaticTrail * (1.0 - slip_for_trail)
		var effective_trail: float = maxf(mechanical_trail + pneumatic_trail, 0.0)

		sum_moment += -lateral_force * effective_trail
		sum_force_abs += absf(lateral_force)
		sum_slip += lateral_slip
		grounded_front += 1

	if grounded_front > 0:
		STEER_FrontLateralForceN = sum_force_abs / grounded_front
		STEER_FrontAverageSlip = sum_slip / grounded_front

		# Trail geometry flips in reverse (the wheel would trail the other way and flutter), so there is no
		# self-aligning torque while reversing; the wheels just hold the requested angle.
		if forward_speed >= -0.25:
			var low_speed_end: float = maxf(STEER_MinSelfAlignSpeedKmh + 12.0, 12.0)
			var speed_blend: float = clampf(
				(speed_abs_kmh - STEER_MinSelfAlignSpeedKmh) / maxf(low_speed_end - STEER_MinSelfAlignSpeedKmh, 0.001),
				0.0, 1.0)
			speed_blend = lerpf(STEER_LowSpeedBlend, 1.0, speed_blend)

			var raw: float = (sum_moment / grounded_front) * speed_blend * maxf(STEER_SelfAlignSpeedScale, 0.0)
			var limit: float = absf(STEER_MaxSelfAlignTorque)
			STEER_AlignTorqueNm = clampf(raw * STEER_SelfAlignStrength, -limit, limit)
			STEER_Active = absf(STEER_AlignTorqueNm) > 0.001

	# ---- Steering dynamics -------------------------------------------------------------------------
	# Spring (driver) + damper + external torque on a rotating inertia, integrated IMPLICITLY so it stays
	# stable for any stiffness, damping, inertia or frame rate.
	var inertia: float = maxf(STEER_SteeringInertia, 0.01)
	var k: float = STEER_InputStiffness
	var c: float = STEER_Damping
	var theta: float = STEER_CurrentAngleRad
	var omega: float = STEER_CurrentRateRadS

	var numerator: float = omega + delta / inertia * (k * (STEER_TargetAngleRad - theta) + STEER_AlignTorqueNm)
	var denominator: float = 1.0 + delta * c / inertia + delta * delta * k / inertia
	omega = numerator / denominator

	var max_rate: float = deg_to_rad(STEER_MaxRateDegPerSec)
	omega = clampf(omega, -max_rate, max_rate)
	theta += omega * delta

	# Stops at the steering lock: no angle beyond it and no stored-up rate pushing against it.
	if theta > max_steer_rad:
		theta = max_steer_rad
		omega = minf(omega, 0.0)
	elif theta < -max_steer_rad:
		theta = -max_steer_rad
		omega = maxf(omega, 0.0)

	if not is_finite(theta) or not is_finite(omega):
		theta = STEER_TargetAngleRad
		omega = 0.0

	STEER_CurrentAngleRad = theta
	STEER_CurrentRateRadS = omega

	steer_output = clampf(theta / maxf(max_steer_rad, 0.001), -1.0, 1.0)
