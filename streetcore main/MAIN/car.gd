extends RigidBody3D
class_name SVD_BODY
var readied: bool

signal telemetry_updated(speed_kmh: float, rpm: float, rpm_ratio: float, gear_label: String, is_reverse: bool, is_shifting: bool)
signal tyre_telemetry_updated(average_wear: float, max_wear: float)
signal assist_telemetry_updated(abs_active: bool, tcs_active: bool, esc_active: bool)

signal collision_detected(position: Vector3, normal: Vector3, impact_speed: float, slide_speed: float)
signal thermal_telemetry_updated(engine_temp: float, engine_overheat: float, clutch_temp: float, clutch_overheat: float, tyre_avg_temp: float)

@export_group("Debug & Other")
@export var debugs: bool = false

@export var PHYS_form_factor: float = 1
@export var DB_steer_disabled: bool
@export var DB_forces_visible: bool
@export var DB_force_scale: float = 0.05
var DB_force_mesh_instance: MeshInstance3D
var DB_force_mesh: ImmediateMesh
var _dbg_force_lines: PackedVector3Array = []
var engine_resistance: float
var runtime_engine_resistance: float
var rpm_speed: float
var rpm_windspeed: float
var rpm: float
var past_rpm: float

var wheels: Array
var wheels_count: int
var wheels_position: Vector3
var gear: int
var past_speed: float
var past_rpmspeed: float
var rt_dsweight: float
var speed_kmh: float

@export var Controls: Resource

@export var EN_DriveForce: float = 10.0
@export_enum("Wheels Synced", "Wheels Unsynced") var EN_DriveForceBehavior: int = 0
@export var EN_RevUpSpeed: float = 125
@export var EN_RevDownSpeed: float = 48
@export var EN_RevAlignmentRate: float = 45
@export var EN_IdleRPM: float = 800
@export var EN_MaxRPM: float = 6500
@export var EN_CanStall: bool = false
@export var EN_CanOverRev: bool = false
@export var EN_StallPrevention: float = 2
@export var EN_Torque_Curve: Curve
@export var EN_Decline_Curve: Curve
@export var EN_EngineBraking: float = 0.11
@export var EN_RevLimiterHysteresis: float = 120.0
@export var EN_LaunchControl: bool = true
@export var EN_LaunchRPM: float = 2800.0
@export var EN_LaunchSpeed: float = 2.5
@export_range(0.0, 1.0) var EN_LaunchStrength: float = 0.48

@export_group("Clutch Slip & Temperature")
@export var CLUTCH_Enabled: bool = true
@export_range(0.25, 3.0, 0.05) var CLUTCH_MaxTorqueMultiplier: float = 1.35
@export_range(0.50, 2.50, 0.05) var CLUTCH_EngagementCurve: float = 1.20
@export_range(0.5, 30.0, 0.5) var CLUTCH_RPMCouplingRate: float = 9.0
@export var CLUTCH_AutoLaunchSlip: bool = true
@export_range(0.0, 0.90, 0.01) var CLUTCH_LaunchSlipStrength: float = 0.45
@export_range(40.0, 140.0, 1.0) var CLUTCH_WarningTemperature: float = 105.0
@export_range(60.0, 180.0, 1.0) var CLUTCH_CriticalTemperature: float = 135.0
@export_range(80.0, 220.0, 1.0) var CLUTCH_MaxTemperature: float = 170.0
@export_range(0.05, 1.0, 0.05) var CLUTCH_CriticalCapacityFactor: float = 0.25
@export_range(0.01, 2.0, 0.01) var CLUTCH_HeatingRate: float = 0.32
@export_range(0.01, 1.0, 0.01) var CLUTCH_CoolingRate: float = 0.055

@export var GB_ShiftCooldown: float = 0.10
@export var GB_DirectionChangeSpeed: float = 1.25

@export_group("Drivetrain Inertia")
@export var DTI_Enabled: bool = true
@export_range(0.01, 0.50, 0.01) var DTI_TorqueResponseTime: float = 0.070
@export_range(0.01, 0.25, 0.01) var DTI_DisconnectResponseTime: float = 0.040
@export_range(0.01, 0.50, 0.01) var DTI_ShaftResponseTime: float = 0.055

@export_group("Shift Behavior")
@export var SHIFT_Enabled: bool = true
@export_range(0.08, 0.60, 0.01) var SHIFT_Duration: float = 0.24
@export_range(0.02, 0.30, 0.01) var SHIFT_ClutchOpenTime: float = 0.08
@export_range(0.03, 0.40, 0.01) var SHIFT_ClutchCloseTime: float = 0.12
@export_range(0.0, 1.0, 0.01) var SHIFT_TorqueCut: float = 0.68
@export_range(0.0, 1.0, 0.01) var SHIFT_RevMatchStrength: float = 0.76
@export_range(0.0, 1.0, 0.01) var SHIFT_MaxRevMatchThrottle: float = 0.65
@export_range(0.0, 1.0, 0.01) var SHIFT_ShockScale: float = 0.30
@export_range(0.0, 1.0, 0.01) var SHIFT_ShockMax: float = 0.55

@export_group("Launch & Low-Speed Drivetrain")
@export var Enabled: bool = true
@export_range(1000.0, 6500.0, 50.0) var LaunchTargetRPM: float = 2800.0
@export_range(1.0, 8.0, 0.25) var LaunchExitSpeed: float = 3.0 # m/s
@export_range(0.0, 0.40, 0.01) var TargetWheelSlip: float = 0.08
@export_range(0.10, 0.90, 0.01) var LaunchMaxClutchRelease: float = 0.36
@export_range(0.0, 0.50, 0.01) var LaunchMinClutchRelease: float = 0.04
@export_range(0.25, 3.0, 0.05) var LaunchProgressCurve: float = 1.20
@export_range(0.10, 1.0, 0.01) var LaunchMinTorqueFactor: float = 0.60
@export_range(0.0, 1.0, 0.01) var SlipTorqueReduction: float = 0.60
@export_range(0.0, 1.0, 0.01) var TCSInteraction: float = 0.55
@export_range(0.0, 1.0, 0.01) var HeatProtection: float = 0.65
@export_range(0.0, 2.0, 0.05) var LowSpeedDamping: float = 0.50
@export_range(0.5, 6.0, 0.25) var LowSpeedSpeed: float = 2.5 # m/s
@export_range(2.0, 30.0, 0.5) var WheelSlipResponse: float = 12.0

@export var ASSIST_TractionControl: bool = true
@export var ASSIST_ABS: bool = true

@export_group("Foundation - Chassis Telemetry")
@export var TEL_LoadTelemetry: bool = true
@export_range(0.1, 30.0, 0.1) var TEL_AccelSmoothing: float = 10.0
@export_range(0.2, 3.0, 0.05) var TEL_MaxLongitudinalG: float = 1.50
@export_range(0.2, 3.0, 0.05) var TEL_MaxLateralG: float = 1.50

@export_group("ESC And Others")
@export var ASSIST_ESC: bool = true
@export_range(2.0, 30.0, 0.5) var ESC_MinSpeedKmh: float = 15.0
@export_range(0.02, 1.5, 0.01) var ESC_YawErrorThreshold: float = 0.14
@export_range(0.1, 6.0, 0.05) var ESC_YawGain: float = 1.35
@export_range(0.0, 0.8, 0.01) var ESC_MaxBrakeFactor: float = 0.22
@export var DRIFT_Mode: bool = false
@export var COLLISION_Report: bool = true

@export_group("Crash Response")
@export var CRASH_Enabled: bool = true
@export_range(0.5, 20.0, 0.1) var CRASH_MinImpact: float = 3.0
@export_range(0.0, 2.0, 0.05) var CRASH_ThrottleCutTime: float = 0.45
@export_range(0.0, 0.8, 0.01) var CRASH_Crumple: float = 0.2
@export_range(1.0, 15.0, 0.1) var CRASH_MaxAngularSpeed: float = 4.5
@export_range(0.0, 3.0, 0.05) var CRASH_StabiliseTime: float = 1.0
@export_range(0.0, 20.0, 0.1) var CRASH_ScrapeDrag: float = 3.0
@export_range(0.0, 1.0, 0.01) var DRIFT_TCS_Bypass: float = 0.85
@export_range(0.0, 1.0, 0.01) var DRIFT_ESC_Strength: float = 0.10
@export_range(0.25, 2.0, 0.01) var DIFF_GlobalPowerMultiplier: float = 0.92
@export_range(0.25, 2.0, 0.01) var DIFF_GlobalCoastMultiplier: float = 0.82
@export_range(0.25, 3.0, 0.01) var DIFF_GlobalViscousMultiplier: float = 0.85
@export_range(0.25, 3.0, 0.01) var DIFF_DriftPowerMultiplier: float = 1.00
@export_range(0.25, 2.0, 0.01) var DIFF_DriftViscousMultiplier: float = 0.75

@export_group("Differential Refinement")
@export var DIFF_Enabled: bool = true
@export_range(1.0, 40.0, 0.5) var DIFF_LockResponse: float = 18.0
@export_range(1.0, 60.0, 0.5) var DIFF_UnlockResponse: float = 30.0
@export_range(0.0, 300.0, 5.0) var DIFF_SlipStartRPM: float = 20.0
@export_range(25.0, 600.0, 5.0) var DIFF_SlipFullRPM: float = 160.0
@export_range(0.0, 1.0, 0.01) var DIFF_TractionSensitivity: float = 0.60
@export_range(0.0, 1.0, 0.01) var DIFF_LowSpeedOpen: float = 0.45
@export_range(1.0, 40.0, 1.0) var DIFF_LowSpeedSpeedKmh: float = 18.0

@export_group("Final Drivetrain Integration")
@export var FINAL_IntegrationEnabled: bool = true
@export_range(0.0, 1.0, 0.01) var FINAL_ShiftHandoffBlend: float = 0.35
@export_range(0.0, 1.0, 0.01) var FINAL_LowSpeedCrawlBlend: float = 0.15

@export_group("Engine Thermal")
@export var ENGT_Enabled: bool = true
@export_range(0.0, 120.0, 1.0) var ENGT_AmbientTemperature: float = 25.0
@export_range(40.0, 140.0, 1.0) var ENGT_OperatingTemperature: float = 92.0
@export_range(60.0, 160.0, 1.0) var ENGT_WarningTemperature: float = 108.0
@export_range(70.0, 180.0, 1.0) var ENGT_CriticalTemperature: float = 125.0
@export_range(0.01, 2.0, 0.01) var ENGT_HeatingRate: float = 0.22
@export_range(0.01, 2.0, 0.01) var ENGT_CoolingRate: float = 0.075
@export_range(0.0, 0.5, 0.01) var ENGT_CriticalPowerLoss: float = 0.35
var ENGT_Temperature: float = 25.0
var ENGT_PowerFactor: float = 1.0

@export_group("Forced Induction")
@export_enum("None", "Turbo", "Supercharger", "Twincharged") var FI_Type: int = 0
@export var FI_Enabled: bool = false

@export_group("Turbo")
@export_range(0.0, 40.0, 0.1) var TURBO_MaxBoostPSI: float = 6.0
@export_range(0.01, 8.0, 0.01) var TURBO_SpoolRate: float = 1.20
@export_range(0.01, 8.0, 0.01) var TURBO_SpoolDecay: float = 0.90
@export_range(0.0, 12000.0, 50.0) var TURBO_MinSpoolRPM: float = 1800.0
@export_range(0.0, 18000.0, 50.0) var TURBO_FullSpoolRPM: float = 5000.0
@export_range(0.0, 1.0, 0.01) var TURBO_ThrottleThreshold: float = 0.18
@export_range(0.0, 1.0, 0.01) var TURBO_Response: float = 0.60
@export_range(0.0, 1.0, 0.01) var TURBO_WastegateStart: float = 0.92
@export_range(0.0, 1.0, 0.01) var TURBO_WastegateStrength: float = 0.75
@export_range(0.0, 10.0, 0.1) var TURBO_OverboostPSI: float = 1.0

@export_group("Supercharger")
@export_range(0.0, 30.0, 0.1) var SC_MaxBoostPSI: float = 4.0
@export_range(500.0, 18000.0, 50.0) var SC_FullBoostRPM: float = 5000.0
@export_range(0.0, 1.0, 0.01) var SC_ThrottleThreshold: float = 0.10
@export_range(0.0, 1.0, 0.01) var SC_Response: float = 0.85
@export_range(0.0, 0.30, 0.01) var SC_ParasiticLossAtFullBoost: float = 0.08

@export_group("Forced Induction - Thermal")
@export_range(0.0, 2.0, 0.01) var FI_MaxTorqueGain: float = 0.45
@export_range(0.0, 2.0, 0.01) var FI_HeatGain: float = 0.35
@export_range(0.0, 2.0, 0.01) var FI_HeatCoolRate: float = 0.08
@export_range(0.0, 1.0, 0.01) var FI_HeatPowerPenalty: float = 0.25
@export_range(20.0, 180.0, 1.0) var FI_HeatWarningC: float = 110.0
@export_range(40.0, 220.0, 1.0) var FI_HeatCriticalC: float = 140.0

@export_group("Forced Induction - Automatic Transmission")
@export var FI_AutoShiftHoldEnabled: bool = false
@export_range(0.10, 1.00, 0.01) var FI_AutoShiftHoldTime: float = 0.35

var FI_has_turbo: bool = false
var FI_has_supercharger: bool = false
var FI_active: bool = false
var FI_boost_psi: float = 0.0
var FI_manifold_pressure_psi: float = 14.7
var FI_turbo_spool: float = 0.0
var FI_supercharger_load: float = 0.0
var FI_compressor_load: float = 0.0
var FI_blow_off_signal: float = 0.0
var FI_wastegate_signal: float = 0.0
var FI_induction_heat: float = 25.0
var FI_torque_multiplier: float = 1.0
var FI_boost_ratio: float = 1.0
var FI_previous_boost_psi: float = 0.0
var FI_AutoShiftHoldTimer: float = 0.0

var TurboEnabled: bool = false
var SuperchargerEnabled: bool = false
var turbopsi: float = 0.0
var MaxPSI: float = 17.0
var whinepitch: float = 0.0
var gearstress: float = 0.0
var GearGap: float = 1.0
var DeadRPM: float = 0.0

@export_group("Tyre Telemetry")
@export var TYRE_TelemetryEnabled: bool = true
var TYRE_AverageTemperature: float = 20.0
var TYRE_MaxTemperature: float = 20.0
var TYRE_AverageWear: float = 0.0
var TYRE_MaxWear: float = 0.0
var ASSIST_AbsActive: bool = false
var ASSIST_TcsActive: bool = false

@export_group("Aero")
@export_range(0.0, 1.0, 0.01) var AERO_DownforceFrontBias: float = 0.48
@export_range(20.0, 300.0, 1.0) var AERO_DownforceReferenceSpeedKmh: float = 110.0
@export_range(0.25, 2.0, 0.05) var AERO_DownforceProgressivity: float = 1.10
@export_range(0.0, 2.0, 0.01) var AERO_DragScale: float = 1.00

@export var AERO_Enabled: bool = true
@export_range(0.0, 2.0) var AERO_DragCoefficient: float = 0.30
@export_range(0.1, 5.0) var AERO_FrontalArea: float = 2.2
@export_range(0.0, 5.0) var AERO_DownforceCoefficient: float = 0.08
@export_range(0.1, 2.0) var AERO_AirDensity: float = 1.225

@export var GB_ForwardGearRatios: Array = [
	3.321,
	1.902,
	1.308,
	1.0,
	0.759,
]
@export var GB_FinalDriveRatio: float = 3.85
@export var GB_ReverseGearRatios: Array = [
	3.0,
]
@export var GB_clutch_needed: float = 0.25

#export(int, "Clutch-pack", "Viscous") var DIFF_Central_Differential_Behaviour: int
@export var DIFF_Central_Locking_Preload: float = 0
@export var DIFF_Central_Locking_Power: float = 0.0
@export var DIFF_Central_Locking_Coast: float = 0.0

@export var SR_pivot_point: float = -1.151
@export var SR_pivot_node: NodePath: set = XSR_pivot_node
func XSR_pivot_node(val):
	SR_pivot_node = val
	if not readied:
		await self.ready
	if get_node(val) is Node3D:
		SR_pivot_point = get_node(val).position.z
	else:
		printerr("SR_pivot_node is not a Node3D")
	
@export var SR_radius: float = 4.0
@export var SR_wheels: Array: set = XSR_wheels
var steer_wheels: Array
func XSR_wheels(val):
	SR_wheels = val
	if not readied:
		await self.ready
	steer_wheels = []
	for i in val:
		steer_wheels.append(get_node(i))
		MEASURE_est_max_steer = max(MEASURE_est_max_steer,abs(rad_to_deg(atan((-SR_pivot_point + get_node(i).position.z)/(SR_radius - get_node(i).position.x)))))

var throttle: float
var IP_throttle: float
var dt_dropping: float
var OUTPUT_total_compressed: float

const rads2rpm: float = 9.549297

func refresh_wheels():
	wheels_count = 0
	wheels = []
	for i in get_children():
		if i is SVD_WHEEL:
			wheels_count += 1
			wheels.append(i)

var PSDB: PhysicsDirectBodyState3D

var steer_input: float
var steer_output: float
var analog_accelerate: float
var analog_decelerate: float
var analog_handbrake: float
var analog_clutching: float

var MEASURE_est_max_steer: float
var MEASURE_assistance_factor: float
var MEASURE_driven_wheel_radius: float
var velocity: Vector3
var rvelocity: Vector3

var AST_clutch_delay: float
var AST_throttle_delay: float
var prev_gear_rpm_speed: float

var target_gear: int
var gear_shift_cooldown: float
var direction_change_pending: bool
var pending_gear_change: int

var DTI_TransmittedAcceleration: float = 0.0
var DTI_ShaftRPM: float = 0.0
var DTI_RawShaftRPM: float = 0.0
var DTI_RequestedAcceleration: float = 0.0

var CLUTCH_Engagement: float = 0.0
var CLUTCH_EffectiveEngagement: float = 0.0
var CLUTCH_SlipRPM: float = 0.0
var CLUTCH_TransmittedTorque: float = 0.0
var CLUTCH_TorqueCapacity: float = 0.0
var CLUTCH_Temperature: float = 25.0
var CLUTCH_HeatFactor: float = 1.0
var CLUTCH_ProtectionActive: bool = false

var SHIFT_State: int = 0
var SHIFT_Timer: float = 0.0
var SHIFT_GearChangeTime: float = 0.0
var SHIFT_Direction: int = 0
var SHIFT_FromGear: int = 0
var SHIFT_ToGear: int = 0
var SHIFT_TargetRPM: float = 0.0
var SHIFT_RPMError: float = 0.0
var SHIFT_Shock: float = 0.0
var SHIFT_Automatic: bool = false

var LaunchActive: bool = false
var LaunchTargetRPMRuntime: float = 0.0
var LaunchRPMError: float = 0.0
var LaunchClutchCommand: float = 0.0
var LaunchTorqueFactor: float = 1.0
var LaunchWheelSlip: float = 0.0
var LaunchTCSFactor: float = 1.0
var LowSpeedDampingFactor: float = 1.0

var on_reverse: bool

var plin: Vector3
var pain: Vector3

var prev_linear_velocity: Vector3 = Vector3.ZERO
var local_accel: Vector3 = Vector3.ZERO
var load_total: float = 0.0
var load_min: float = 0.0
var load_max: float = 0.0

var _esc_active: bool = false
var _esc_yaw_target: float = 0.0
var _esc_yaw_error: float = 0.0
var _esc_target_wheel: SVD_WHEEL = null

var _crash_cut: float = 0.0
var _crash_stabilise: float = 0.0
var _crash_cooldown: float = 0.0
var AERO_TotalDownforce: float = 0.0
var AERO_DragForce: float = 0.0
var AERO_FrontLoad: float = 0.0
var AERO_RearLoad: float = 0.0

func set_drift_mode(active: bool) -> void:
	DRIFT_Mode = active

func _toggle_optional_drift_input(event: InputEvent) -> void:
	if InputMap.has_action("kb_drift") and event.is_action_pressed("kb_drift"):
		DRIFT_Mode = not DRIFT_Mode

func _update_acceleration(delta: float) -> void:
	if delta <= 0.0:
		return
	var world_accel: Vector3 = (linear_velocity - prev_linear_velocity) / delta
	prev_linear_velocity = linear_velocity
	var b: Basis = global_transform.basis.orthonormalized()
	var local_accel := Vector3(
		world_accel.dot(b.x),
		world_accel.dot(b.y),
		world_accel.dot(b.z)
	)
	local_accel.x = clamp(local_accel.x / 9.81, -TEL_MaxLateralG, TEL_MaxLateralG) * 9.81
	local_accel.z = clamp(local_accel.z / 9.81, -TEL_MaxLongitudinalG, TEL_MaxLongitudinalG) * 9.81
	var blend: float = 1.0 - exp(-max(TEL_AccelSmoothing, 0.1) * delta)
	local_accel = local_accel.lerp(local_accel, blend)

func _update_load_telemetry(delta: float) -> void:
	load_total = 0.0
	load_min = INF
	load_max = 0.0
	if not TEL_LoadTelemetry or delta <= 0.0:
		return
	for other in wheels:
		var wheel: SVD_WHEEL = other as SVD_WHEEL
		if wheel == null or not wheel.STATE_grounded:
			continue
		var normal := wheel.get_collision_normal().normalized()
		if normal.length_squared() < 0.5:
			continue
			
		var normal_force: float = max(wheel.impulse[1].dot(normal) / max(delta, 0.0001), 0.0)
		load_total += normal_force
		load_min = min(load_min, normal_force)
		load_max = max(load_max, normal_force)
		
	if load_min == INF:
		load_min = 0.0

func _update_tyre_telemetry() -> void:
	TYRE_AverageTemperature = 0.0
	TYRE_MaxTemperature = 0.0
	TYRE_AverageWear = 0.0
	TYRE_MaxWear = 0.0
	if not TYRE_TelemetryEnabled or wheels_count <= 0:
		return
	var count: int = 0
	for other in wheels:
		var wheel: SVD_WHEEL = other as SVD_WHEEL
		if wheel == null:
			continue
		TYRE_AverageTemperature += wheel.TYRE_temperature
		TYRE_MaxTemperature = max(TYRE_MaxTemperature, wheel.TYRE_temperature)
		TYRE_AverageWear += wheel.TYRE_wear
		TYRE_MaxWear = max(TYRE_MaxWear, wheel.TYRE_wear)
		count += 1
	if count > 0:
		TYRE_AverageTemperature /= count
		TYRE_AverageWear /= count

func _get_vehicle_wheelbase() -> float:
	if wheels_count < 2:
		return 1.0
	var front_sum := 0.0
	var rear_sum := 0.0
	var front_count := 0
	var rear_count := 0
	for other in wheels:
		var w: SVD_WHEEL = other as SVD_WHEEL
		if w == null:
			continue
		if steer_wheels.has(w):
			front_sum += w.position.z
			front_count += 1
		else:
			rear_sum += w.position.z
			rear_count += 1
	if front_count > 0 and rear_count > 0:
		return max(abs(front_sum / front_count - rear_sum / rear_count), 0.5)
	var z_min := INF
	var z_max := -INF
	for other in wheels:
		var w: SVD_WHEEL = other as SVD_WHEEL
		if w == null:
			continue
		z_min = min(z_min, w.position.z)
		z_max = max(z_max, w.position.z)
	return max(abs(z_max - z_min), 0.5)

func _select_esc_wheel() -> SVD_WHEEL:
	if not _esc_active or abs(_esc_yaw_error) < ESC_YawErrorThreshold:
		return null
	var correction_side: float = -sign(_esc_yaw_error)
	if abs(correction_side) < 0.5:
		return null

	var best: SVD_WHEEL = null
	var best_score: float = -INF
	for other in wheels:
		var wheel: SVD_WHEEL = other as SVD_WHEEL
		if wheel == null or not wheel.STATE_grounded or abs(wheel.position.x) < 0.05:
			continue
		if sign(wheel.position.x) != correction_side:
			continue
		var rear_bonus: float = 100.0 if not steer_wheels.has(wheel) else 0.0
		var score: float = rear_bonus + abs(wheel.position.x) * 10.0
		if score > best_score:
			best_score = score
			best = wheel
	return best

func _update_esc_prediction() -> void:
	_esc_active = false
	_esc_yaw_target = 0.0
	_esc_yaw_error = 0.0
	_esc_target_wheel = null
	if not ASSIST_ESC or wheels_count < 2:
		return
	if DRIFT_Mode and DRIFT_ESC_Strength <= 0.0:
		return
	if gear <= 0:
		return
	if analog_handbrake > 0.2:
		return

	var b := global_transform.basis.orthonormalized()
	var forward_speed: float = linear_velocity.dot(b.z)
	var speed_kmh_abs: float = abs(forward_speed) * 3.6
	if speed_kmh_abs < ESC_MinSpeedKmh:
		return

	var steer_angle: float = 0.0
	var steer_count: int = 0
	for w in steer_wheels:
		var wheel: SVD_WHEEL = w as SVD_WHEEL
		if wheel == null:
			continue
		steer_angle += wheel.rotation.y
		steer_count += 1
	if steer_count > 0:
		steer_angle /= steer_count

	var wheelbase := _get_vehicle_wheelbase()
	_esc_yaw_target = (forward_speed * tan(clamp(steer_angle, -1.35, 1.35))) / wheelbase
	var actual_yaw: float = angular_velocity.dot(b.y)
	_esc_yaw_error = _esc_yaw_target - actual_yaw
	var strength: float = DRIFT_ESC_Strength if DRIFT_Mode else 1.0
	if abs(_esc_yaw_error) >= ESC_YawErrorThreshold and strength > 0.0:
		_esc_active = true
		_esc_target_wheel = _select_esc_wheel()
	
func _get_drift_tcs_factor(wheel: SVD_WHEEL) -> float:
	if wheel == null or not ASSIST_TractionControl or not wheel.Signals_TCS or not DRIFT_Mode:
		return clamp(wheel.OUTPUT_tcs_factor if wheel != null else 1.0, 0.0, 1.0)
	return lerp(clamp(wheel.OUTPUT_tcs_factor, 0.0, 1.0), 1.0, DRIFT_TCS_Bypass)

func _drift_power_multiplier() -> float:
	return DIFF_DriftPowerMultiplier if DRIFT_Mode else 1.0

func _drift_viscous_multiplier() -> float:
	return DIFF_DriftViscousMultiplier if DRIFT_Mode else 1.0

func _smooth_diff_lock(current: float, target: float, delta: float) -> float:
	if not DIFF_Enabled or delta <= 0.0:
		return max(target, 0.0)
	var rate: float = DIFF_LockResponse if target > current else DIFF_UnlockResponse
	var alpha: float = 1.0 - exp(-max(rate, 0.1) * delta)
	return lerp(max(current, 0.0), max(target, 0.0), alpha)

func _refine_axle_diff_lock(wheel: SVD_WHEEL, partner: SVD_WHEEL, base_lock_torque: float, delta: float) -> float:
	base_lock_torque = max(base_lock_torque, 0.0)
	if not DIFF_Enabled or wheel == null or partner == null:
		if wheel != null:
			wheel.DIFF_RuntimeLockingTorque = base_lock_torque
		return base_lock_torque

	var slip_rpm: float = abs(wheel.spin - partner.spin) * rads2rpm
	var slip_span: float = max(DIFF_SlipFullRPM - DIFF_SlipStartRPM, 1.0)
	var slip_demand: float = clamp((slip_rpm - DIFF_SlipStartRPM) / slip_span, 0.0, 1.0)

	var wheel_grip: float = wheel.OUTPUT_grip if wheel.STATE_grounded else 0.0
	var partner_grip: float = partner.OUTPUT_grip if partner.STATE_grounded else 0.0
	var grip_reference: float = max(max(wheel_grip, partner_grip), 1.0)
	var traction_imbalance: float = clamp(abs(wheel_grip - partner_grip) / grip_reference, 0.0, 1.0)
	var demand: float = max(slip_demand, traction_imbalance * DIFF_TractionSensitivity)

	var forward_speed_kmh: float = abs(linear_velocity.dot(global_transform.basis.z)) * 3.6
	var low_speed_amount: float = clamp(1.0 - forward_speed_kmh / max(DIFF_LowSpeedSpeedKmh, 1.0), 0.0, 1.0)
	var steer_amount: float = clamp(abs(steer_output), 0.0, 1.0)
	var corner_open: float = 1.0 - DIFF_LowSpeedOpen * low_speed_amount * steer_amount * (1.0 - slip_demand)

	var demand_multiplier: float = lerp(1.0, 1.0 + DIFF_TractionSensitivity, demand)
	var target_lock: float = base_lock_torque * demand_multiplier * clamp(corner_open, 0.10, 1.0)
	wheel.DIFF_RuntimeLockingTorque = _smooth_diff_lock(wheel.DIFF_RuntimeLockingTorque, target_lock, delta)
	
	return wheel.DIFF_RuntimeLockingTorque

func _refine_central_diff_lock(wheel: SVD_WHEEL, base_lock_torque: float, delta: float, central_slip_rpm: float) -> float:
	base_lock_torque = max(base_lock_torque, 0.0)
	if wheel == null:
		return base_lock_torque
	if not DIFF_Enabled:
		wheel.DIFF_RuntimeCentralLockTorque = base_lock_torque
		return base_lock_torque

	var span: float = max(DIFF_SlipFullRPM - DIFF_SlipStartRPM, 1.0)
	var demand: float = clamp((central_slip_rpm - DIFF_SlipStartRPM) / span, 0.0, 1.0)
	var target_lock: float = base_lock_torque * lerp(1.0, 1.0 + DIFF_TractionSensitivity * 0.50, demand)
	wheel.DIFF_RuntimeCentralLockTorque = _smooth_diff_lock(wheel.DIFF_RuntimeCentralLockTorque, target_lock, delta)
	
	return wheel.DIFF_RuntimeCentralLockTorque

func _update_engine_thermal(delta: float, engine_work: float) -> void:
	if not ENGT_Enabled or delta <= 0.0:
		ENGT_Temperature = ENGT_AmbientTemperature
		ENGT_PowerFactor = 1.0
		return
	var load: float = clamp(abs(engine_work) / max(EN_RevUpSpeed + EN_RevDownSpeed, 1.0), 0.0, 1.0)
	load = max(load, analog_accelerate * 0.25)
	var rpm_load: float = clamp((rpm - EN_IdleRPM) / max(EN_MaxRPM - EN_IdleRPM, 1.0), 0.0, 1.0)
	var heat_input: float = (0.20 + 0.80 * load) * (0.35 + 0.65 * rpm_load)
	var airflow: float = clamp(linear_velocity.length() / 35.0, 0.0, 1.0)
	var cooling: float = (ENGT_Temperature - ENGT_AmbientTemperature) * ENGT_CoolingRate * (0.30 + 0.70 * airflow)
	ENGT_Temperature += (heat_input * ENGT_HeatingRate - cooling) * delta * 60.0
	ENGT_Temperature = max(ENGT_Temperature, ENGT_AmbientTemperature)
	if ENGT_Temperature <= ENGT_WarningTemperature:
		ENGT_PowerFactor = 1.0
	else:
		var span: float = max(ENGT_CriticalTemperature - ENGT_WarningTemperature, 1.0)
		var overheat: float = clamp((ENGT_Temperature - ENGT_WarningTemperature) / span, 0.0, 1.0)
		ENGT_PowerFactor = 1.0 - overheat * ENGT_CriticalPowerLoss
	
	if debugs:
		_debug.queue["phase3/engine_temperature"] = ENGT_Temperature
		_debug.queue["phase3/engine_power_factor"] = ENGT_PowerFactor
		_debug.queue["phase3/engine_warning"] = ENGT_Temperature >= ENGT_WarningTemperature
		_debug.queue["phase3/engine_critical"] = ENGT_Temperature >= ENGT_CriticalTemperature
	else:
		pass

func _get_launch_wheel_slip() -> float:
	if wheels_count <= 0:
		return 0.0
	var b := global_transform.basis.orthonormalized()
	var vehicle_speed: float = abs(linear_velocity.dot(b.z))
	var total_slip: float = 0.0
	var total_weight: float = 0.0
	for other in wheels:
		var wheel: SVD_WHEEL = other as SVD_WHEEL
		if wheel == null or wheel.DT_influence <= 0.0 or not wheel.STATE_grounded:
			continue
		var radius: float = max(abs(wheel.WL_size), 0.01)
		var wheel_speed: float = abs(wheel.spin) * radius
		var reference_speed: float = max(vehicle_speed, 1.0)
		var slip_ratio: float = max((wheel_speed - vehicle_speed) / reference_speed, 0.0)
		slip_ratio = clamp(slip_ratio, 0.0, 1.5)
		total_slip += slip_ratio * wheel.DT_influence
		total_weight += wheel.DT_influence
	return total_slip / max(total_weight, 0.001)

func _get_tcs_factor() -> float:
	if not ASSIST_TractionControl:
		return 1.0
	var factor: float = 1.0
	var found: bool = false
	for other in wheels:
		var wheel: SVD_WHEEL = other as SVD_WHEEL
		if wheel == null or wheel.DT_influence <= 0.0 or not wheel.Signals_TCS:
			continue
		found = true
		factor = min(factor, clamp(wheel.OUTPUT_tcs_factor, 0.0, 1.0))
	return factor if found else 1.0

func _update_launch(raw_accelerate: float, delta: float, desired_clutching: float) -> float:
	LaunchTargetRPMRuntime = clamp(
		LaunchTargetRPM,
		EN_IdleRPM + 400.0,
		EN_MaxRPM - 300.0
	)
	LaunchRPMError = 0.0
	LaunchClutchCommand = 0.0
	LaunchTorqueFactor = 1.0
	LaunchTCSFactor = _get_tcs_factor()
	LowSpeedDampingFactor = 1.0

	var forward_speed: float = abs(linear_velocity.dot(global_transform.basis.z))
	var low_speed_amount: float = clamp(1.0 - forward_speed / max(LowSpeedSpeed, 0.1), 0.0, 1.0)
	LaunchActive = Enabled and gear == 1 and target_gear == 1 and SHIFT_State == 0 and not direction_change_pending and raw_accelerate > 0.05 and forward_speed < LaunchExitSpeed

	if LaunchActive:
		LaunchWheelSlip = move_toward(
			LaunchWheelSlip,
			_get_launch_wheel_slip(),
			WheelSlipResponse * max(delta, 0.0)
		)
		var speed_progress: float = clamp(forward_speed / max(LaunchExitSpeed, 0.1), 0.0, 1.0)
		speed_progress = pow(speed_progress, LaunchProgressCurve)
		var base_release: float = lerp(LaunchMaxClutchRelease, LaunchMinClutchRelease, speed_progress)
		LaunchRPMError = LaunchTargetRPMRuntime - rpm
		var rpm_need: float = clamp(
			LaunchRPMError / max(LaunchTargetRPMRuntime - EN_IdleRPM, 1.0),
			0.0,
			1.0
		)
		var rpm_release: float = rpm_need * 0.14
		var slip_excess: float = max(LaunchWheelSlip - TargetWheelSlip, 0.0)
		var slip_release: float = clamp(slip_excess / 0.30, 0.0, 1.0) * 0.28
		var tcs_release: float = (1.0 - LaunchTCSFactor) * TCSInteraction * 0.20
		var heat_release: float = (1.0 - CLUTCH_HeatFactor) * HeatProtection * 0.30
		LaunchClutchCommand = clamp(
			max(base_release, rpm_release + slip_release + tcs_release + heat_release),
			LaunchMinClutchRelease,
			0.95
		)
		
		var hook_factor: float = lerp(LaunchMinTorqueFactor, 1.0, speed_progress)
		var slip_factor: float = 1.0 - clamp(slip_excess * SlipTorqueReduction, 0.0, 0.85)
		var tcs_factor: float = lerp(1.0, LaunchTCSFactor, TCSInteraction)
		var heat_factor: float = lerp(1.0, CLUTCH_HeatFactor, HeatProtection)
		LaunchTorqueFactor = clamp(hook_factor * slip_factor * tcs_factor * heat_factor, 0.10, 1.0)
		
		if Controls != null and Controls.AST_shift_assistance > 0:
			desired_clutching = max(desired_clutching, LaunchClutchCommand)
		else:
			LaunchClutchCommand = analog_clutching
	else:
		LaunchWheelSlip = move_toward(LaunchWheelSlip, 0.0, WheelSlipResponse * max(delta, 0.0))

	if Enabled and not LaunchActive and gear > 0:
		var throttle_quiet: float = clamp(1.0 - analog_accelerate / 0.50, 0.0, 1.0)
		LowSpeedDampingFactor = 1.0 + LowSpeedDamping * low_speed_amount * throttle_quiet
	
	return desired_clutching

func get_engine_overheat_ratio() -> float:
	if not ENGT_Enabled:
		return 0.0
	var span: float = max(ENGT_CriticalTemperature - ENGT_WarningTemperature, 1.0)
	return clamp((ENGT_Temperature - ENGT_WarningTemperature) / span, 0.0, 1.0)

func get_clutch_overheat_ratio() -> float:
	if not CLUTCH_Enabled:
		return 0.0
	var span: float = max(CLUTCH_CriticalTemperature - CLUTCH_WarningTemperature, 1.0)
	return clamp((CLUTCH_Temperature - CLUTCH_WarningTemperature) / span, 0.0, 1.0)

func _get_clutch_heat_factor() -> float:
	if not CLUTCH_Enabled:
		return 1.0
	if CLUTCH_Temperature <= CLUTCH_WarningTemperature:
		return 1.0
	var span: float = max(CLUTCH_CriticalTemperature - CLUTCH_WarningTemperature, 1.0)
	var overheat: float = clamp((CLUTCH_Temperature - CLUTCH_WarningTemperature) / span, 0.0, 1.0)
	return lerp(1.0, CLUTCH_CriticalCapacityFactor, overheat)

func _update_clutch_transfer(engine_torque: float, peak_engine_torque: float) -> void:
	CLUTCH_Engagement = clamp(1.0 - analog_clutching, 0.0, 1.0)
	if not CLUTCH_Enabled:
		CLUTCH_EffectiveEngagement = 1.0
		CLUTCH_HeatFactor = 1.0
		CLUTCH_TorqueCapacity = max(abs(engine_torque), 0.0)
		CLUTCH_TransmittedTorque = engine_torque if gear != 0 else 0.0
		return
	
	var effective_engagement: float = CLUTCH_Engagement
	if CLUTCH_AutoLaunchSlip and EN_LaunchControl and gear == 1 and not Enabled:
		var launch_speed: float = abs(linear_velocity.dot(global_transform.basis.z))
		if analog_accelerate > 0.85 and launch_speed < EN_LaunchSpeed and rpm > EN_IdleRPM + 250.0:
			var launch_span: float = max(EN_LaunchRPM - (EN_IdleRPM + 250.0), 1.0)
			var launch_rpm_mix: float = clamp((rpm - (EN_IdleRPM + 250.0)) / launch_span, 0.0, 1.0)
			effective_engagement = min(effective_engagement, 1.0 - CLUTCH_LaunchSlipStrength * launch_rpm_mix)
	
	CLUTCH_EffectiveEngagement = clamp(effective_engagement, 0.0, 1.0)
	CLUTCH_HeatFactor = _get_clutch_heat_factor()
	var engagement_capacity: float = pow(CLUTCH_EffectiveEngagement, CLUTCH_EngagementCurve)
	CLUTCH_TorqueCapacity = max(peak_engine_torque, 1.0) * CLUTCH_MaxTorqueMultiplier * engagement_capacity * CLUTCH_HeatFactor
	
	if gear == 0 or CLUTCH_EffectiveEngagement <= 0.001:
		CLUTCH_TransmittedTorque = 0.0
	else:
		CLUTCH_TransmittedTorque = clamp(engine_torque, -CLUTCH_TorqueCapacity, CLUTCH_TorqueCapacity)

func _update_clutch_thermal(delta: float, peak_engine_torque: float) -> void:
	if delta <= 0.0:
		return
	if not CLUTCH_Enabled:
		CLUTCH_Temperature = ENGT_AmbientTemperature
		CLUTCH_HeatFactor = 1.0
		CLUTCH_ProtectionActive = false
		return
	
	CLUTCH_SlipRPM = abs(rpm - DTI_ShaftRPM) if gear != 0 else 0.0
	var slip_ratio: float = clamp(CLUTCH_SlipRPM / max(EN_MaxRPM, 1.0), 0.0, 1.0)
	var torque_ratio: float = clamp(abs(CLUTCH_TransmittedTorque) / max(peak_engine_torque, 1.0), 0.0, 1.0)
	var heat_load: float = torque_ratio * slip_ratio * CLUTCH_EffectiveEngagement
	var heat_input: float = heat_load * CLUTCH_HeatingRate
	var airflow: float = clamp(linear_velocity.length() / 35.0, 0.0, 1.0)
	var cooling: float = max(CLUTCH_Temperature - ENGT_AmbientTemperature, 0.0) * CLUTCH_CoolingRate * (0.35 + 0.65 * airflow)

	CLUTCH_Temperature += (heat_input - cooling) * delta * 60.0
	CLUTCH_Temperature = clamp(CLUTCH_Temperature, ENGT_AmbientTemperature, CLUTCH_MaxTemperature)
	CLUTCH_HeatFactor = _get_clutch_heat_factor()
	CLUTCH_ProtectionActive = CLUTCH_Temperature >= CLUTCH_WarningTemperature

func predict_velocity_at_position(vp: Vector3) -> Vector3:
	vp += PSDB.transform.origin
	var centerOfMass = to_global(PSDB.center_of_mass)
	var velocityAtPosition = plin +pain.cross(vp - centerOfMass)
	return velocityAtPosition

func predict_impulse(p_position: Vector3, p_impulse: Vector3) -> void:
	var _inv_mass: float = PSDB.inverse_mass
	var _inv_inertia_tensor: Basis = get_inverse_inertia_tensor()
	var COM: Vector3 = PSDB.center_of_mass*global_transform.basis
	
	plin += p_impulse * _inv_mass
	pain += _inv_inertia_tensor*((p_position - COM).cross(p_impulse))

func _ready():
	add_to_group("player")
	if COLLISION_Report:
		contact_monitor = true
		max_contacts_reported = 6
	readied = true
	refresh_wheels()
	plin = Vector3.ZERO
	pain = Vector3.ZERO
	prev_linear_velocity = linear_velocity
	local_accel = Vector3.ZERO
	gear = clampi(gear, -GB_ReverseGearRatios.size(), GB_ForwardGearRatios.size())
	target_gear = gear
	ENGT_Temperature = ENGT_AmbientTemperature
	ENGT_PowerFactor = 1.0
	CLUTCH_Temperature = ENGT_AmbientTemperature
	CLUTCH_HeatFactor = 1.0
	CLUTCH_ProtectionActive = false
	CLUTCH_Engagement = 0.0
	CLUTCH_EffectiveEngagement = 0.0
	CLUTCH_SlipRPM = 0.0
	CLUTCH_TransmittedTorque = 0.0
	CLUTCH_TorqueCapacity = 0.0
	_refresh_forced_induction_modes()
	FI_induction_heat = ENGT_AmbientTemperature
	DeadRPM = EN_IdleRPM * 0.80
	rpm = clamp(max(rpm, EN_IdleRPM), EN_IdleRPM, EN_MaxRPM)
	DTI_TransmittedAcceleration = 0.0
	DTI_ShaftRPM = rpm
	DTI_RawShaftRPM = rpm
	DTI_RequestedAcceleration = 0.0
#	XSR_wheels(SR_wheels)
	_setup_debug_force_mesh()
	
func _setup_debug_force_mesh() -> void:
	DB_force_mesh = ImmediateMesh.new()
	DB_force_mesh_instance = MeshInstance3D.new()
	DB_force_mesh_instance.mesh = DB_force_mesh
	DB_force_mesh_instance.top_level = true
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	DB_force_mesh_instance.material_override = mat
	DB_force_mesh_instance.visible = DB_forces_visible
	add_child(DB_force_mesh_instance)

func _draw_debug_force_lines(lines: PackedVector3Array, colors: Array) -> void:
	DB_force_mesh.clear_surfaces()
	if lines.is_empty():
		return
	DB_force_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(0, lines.size(), 2):
		var color: Color = colors[i / 2]
		DB_force_mesh.surface_set_color(color)
		DB_force_mesh.surface_add_vertex(lines[i])
		DB_force_mesh.surface_set_color(color)
		DB_force_mesh.surface_add_vertex(lines[i + 1])
	DB_force_mesh.surface_end()

func _get_shift_ratio(gear_index: int) -> float:
	if gear_index > 0 and gear_index <= GB_ForwardGearRatios.size():
		return abs(float(GB_ForwardGearRatios[gear_index - 1]) * GB_FinalDriveRatio * 2.0)
	if gear_index < 0 and abs(gear_index) <= GB_ReverseGearRatios.size():
		return abs(float(GB_ReverseGearRatios[abs(gear_index) - 1]) * GB_FinalDriveRatio * 2.0)
	return 0.0

func _get_current_engine_revup_rate() -> float:
	var rpm_progress: float = clamp(
		(rpm - EN_IdleRPM) / max(EN_MaxRPM - EN_IdleRPM, 1.0),
		0.0,
		1.0
	)
	var torque_curve_factor: float = 1.0
	if EN_Torque_Curve:
		torque_curve_factor = EN_Torque_Curve.sample_baked(rpm_progress)
	return max(EN_RevUpSpeed * torque_curve_factor, 0.001)

func _reset_step3_shift_state() -> void:
	SHIFT_State = 0
	SHIFT_Timer = 0.0
	SHIFT_Direction = 0
	SHIFT_FromGear = 0
	SHIFT_ToGear = 0
	SHIFT_TargetRPM = 0.0
	SHIFT_RPMError = 0.0
	SHIFT_GearChangeTime = 0.0
	SHIFT_Shock = 0.0
	SHIFT_Automatic = false

func _calculate_shift_target_rpm(from_gear: int, to_gear: int) -> float:
	var from_ratio: float = _get_shift_ratio(from_gear)
	var to_ratio: float = _get_shift_ratio(to_gear)
	var shaft_rpm: float = max(abs(DTI_RawShaftRPM), EN_IdleRPM)
	if from_ratio <= 0.0 or to_ratio <= 0.0:
		return clamp(rpm, EN_IdleRPM, EN_MaxRPM)
	var target: float = shaft_rpm * to_ratio / from_ratio
	return clamp(target, EN_IdleRPM + 100.0, EN_MaxRPM - 150.0)

func _begin_step3_shift(requested: int) -> bool:
	if not SHIFT_Enabled or requested == 0 or target_gear == 0:
		return false
	if SHIFT_State != 0:
		return false
	if requested < 0 or target_gear < 0:
		return false

	var projected_target_rpm: float = _calculate_shift_target_rpm(target_gear, requested)

	if requested < target_gear and projected_target_rpm >= EN_MaxRPM - 175.0:
		return false

	SHIFT_State = 1
	SHIFT_Timer = 0.0
	SHIFT_Direction = sign(requested - target_gear)
	SHIFT_FromGear = target_gear
	SHIFT_ToGear = requested
	SHIFT_TargetRPM = projected_target_rpm
	SHIFT_RPMError = SHIFT_TargetRPM - rpm
	SHIFT_Shock = 0.0
	SHIFT_Automatic = Controls != null and Controls.AST_shift_assistance > 0

	if SHIFT_Automatic:
		AST_clutch_delay = max(Controls.AST_shifting_clutch_out_time, SHIFT_ClutchOpenTime)
		AST_throttle_delay = max(Controls.AST_shifting_off_throttle_time, 0.04)

	return true

func _update_step3_shift(delta: float) -> void:
	if not SHIFT_Enabled:
		if SHIFT_State != 0:
			_reset_step3_shift_state()
		return
	if SHIFT_State == 0:
		SHIFT_RPMError = 0.0
		SHIFT_Shock = 0.0
		return

	SHIFT_Timer += max(delta, 0.0)
	var open_time: float = min(max(SHIFT_ClutchOpenTime, 0.02), max(SHIFT_Duration - 0.03, 0.03))
	var gear_change_time: float = clamp(
		SHIFT_Duration * 0.42,
		open_time,
		max(SHIFT_Duration - 0.04, open_time)
	)
	SHIFT_GearChangeTime = gear_change_time

	if SHIFT_State == 1 and SHIFT_Timer >= open_time:
		SHIFT_State = 2
	elif SHIFT_State == 2 and SHIFT_Timer >= gear_change_time:
		SHIFT_State = 3
	elif SHIFT_State == 3 and SHIFT_Timer >= max(SHIFT_Duration, gear_change_time + 0.04):
		_reset_step3_shift_state()
		return

	SHIFT_RPMError = SHIFT_TargetRPM - rpm
	if SHIFT_State == 3:
		var close_progress: float = clamp(
			(SHIFT_Timer - gear_change_time) / max(SHIFT_ClutchCloseTime, 0.01),
			0.0,
			1.0
		)
		SHIFT_Shock = clamp(
			abs(SHIFT_RPMError) / max(EN_MaxRPM, 1.0) * SHIFT_ShockScale * close_progress,
			0.0,
			SHIFT_ShockMax
		)
	else:
		SHIFT_Shock = 0.0

func _apply_step3_clutch_override(delta: float) -> void:
	if not SHIFT_Enabled or SHIFT_State == 0 or not SHIFT_Automatic:
		return

	if SHIFT_State <= 2:
		var open_rate: float = 1.0 / max(SHIFT_ClutchOpenTime, 0.02)
		analog_clutching = move_toward(analog_clutching, 1.0, open_rate * delta)
	else:
		var close_rate: float = 1.0 / max(SHIFT_ClutchCloseTime, 0.03)
		analog_clutching = move_toward(analog_clutching, 0.0, close_rate * delta)

func torque_factor() -> float:
	if not SHIFT_Enabled or SHIFT_State == 0:
		return 1.0
	var base_factor: float = 1.0 - clamp(SHIFT_TorqueCut, 0.0, 1.0)
	if SHIFT_State <= 2:
		return base_factor
	var close_progress: float = clamp(
		(SHIFT_Timer - SHIFT_GearChangeTime) / max(SHIFT_ClutchCloseTime, 0.01),
		0.0,
		1.0
	)
	return lerp(base_factor, 1.0, close_progress)

func _get_rev_match_torque(c_revup: float) -> float:
	if not SHIFT_Enabled or SHIFT_State == 0 or SHIFT_Direction >= 0:
		return 0.0
	if SHIFT_TargetRPM <= rpm:
		return 0.0
	var rpm_need: float = clamp(
		(SHIFT_TargetRPM - rpm) / max(EN_MaxRPM - rpm, 1.0),
		0.0,
		1.0
	)
	return c_revup * rpm_need * clamp(SHIFT_RevMatchStrength, 0.0, 1.0)

func shiftgear(direction: int):
	if direction == 0 or gear_shift_cooldown > 0.0 or Controls == null:
		return
	if SHIFT_Enabled and SHIFT_State != 0:
		return
	var requested: int = clampi(target_gear + int(sign(direction)), -GB_ReverseGearRatios.size(), GB_ForwardGearRatios.size())
	if requested == target_gear:
		return
	
	var local_speed := linear_velocity.dot(global_transform.basis.z)
	var moving_against_request := (requested > 0 and local_speed < -GB_DirectionChangeSpeed) or (requested < 0 and local_speed > GB_DirectionChangeSpeed)
	if requested != 0 and moving_against_request:
		direction_change_pending = true
		pending_gear_change = requested
		target_gear = 0
		gear = 0
		return

	if Controls.AST_shift_assistance > 0 or analog_clutching > GB_clutch_needed:
		var step3_started: bool = false
		if SHIFT_Enabled and target_gear > 0 and requested > 0 and SHIFT_State == 0:
			step3_started = _begin_step3_shift(requested)
			if not step3_started:
				return
		if not SHIFT_Enabled or step3_started or SHIFT_State != 0:
			target_gear = requested
		else:
			if target_gear != 0:
				AST_clutch_delay = Controls.AST_shifting_clutch_out_time
				AST_throttle_delay = Controls.AST_shifting_off_throttle_time
			target_gear = requested
		gear_shift_cooldown = GB_ShiftCooldown

func get_gear_string() -> String:
	if gear == 0:
		return "N"
	elif gear < 0:
		return "R"
	else:
		return str(gear)

func _input(event):
	_toggle_optional_drift_input(event)
	
	if event.is_action_pressed("kb_shiftup"):
		shiftgear(1)
	elif event.is_action_pressed("kb_shiftdown"):
		shiftgear(-1)
	
	if event.is_action_pressed("debug_key"):
		DB_forces_visible = not DB_forces_visible
		if has_node("placeholder"):
			$placeholder.visible = not DB_forces_visible
		if DB_force_mesh_instance:
			DB_force_mesh_instance.visible = DB_forces_visible
			
	if event.is_action_pressed("toggle_steering") and Controls != null:
		Controls = Controls as ControlSettings
		Controls.UseMouseSteering = not Controls.UseMouseSteering
		

var prev_g_ratio: float

func gearbox(dt) -> float:
	gear_shift_cooldown = max(gear_shift_cooldown - dt, 0.0)
	if not FI_Enabled or FI_Type == 0:
		FI_AutoShiftHoldTimer = 0.0
	else:
		FI_AutoShiftHoldTimer = max(FI_AutoShiftHoldTimer - dt, 0.0)
	var rat: float = 1.0
	if Controls == null:
		return rat

	var longitudinal_speed = abs(linear_velocity.dot(global_transform.basis.z))
	if direction_change_pending:
		if longitudinal_speed <= GB_DirectionChangeSpeed:
			target_gear = pending_gear_change
			pending_gear_change = 0
			direction_change_pending = false
		else:
			gear = 0

	if Controls.AST_shift_assistance > 0:
		if analog_clutching > GB_clutch_needed or gear == 0:
			if not (SHIFT_Enabled and SHIFT_State == 1 and gear != target_gear):
				gear = target_gear
				if gear == 0:
					AST_clutch_delay = -1.0
					AST_throttle_delay = -1.0
		if AST_throttle_delay <= 0.0:
			on_reverse = gear < 0
	else:
		if not (SHIFT_Enabled and SHIFT_State == 1 and gear != target_gear):
			gear = target_gear
		on_reverse = gear < 0

	gear = clampi(gear, -GB_ReverseGearRatios.size(), GB_ForwardGearRatios.size())
	target_gear = clampi(target_gear, -GB_ReverseGearRatios.size(), GB_ForwardGearRatios.size())

	prev_g_ratio = 0.001
	if gear > 0:
		rat = float(GB_ForwardGearRatios[gear - 1])
		if gear > 1:
			prev_g_ratio = float(GB_ForwardGearRatios[gear - 2]) * GB_FinalDriveRatio * 2.0
	elif gear < 0:
		rat = float(GB_ReverseGearRatios[abs(gear) - 1])
		if abs(gear) > 1:
			prev_g_ratio = float(GB_ReverseGearRatios[abs(gear) - 2]) * GB_FinalDriveRatio * 2.0

	return rat * GB_FinalDriveRatio

func _refresh_forced_induction_modes() -> void:
	FI_has_turbo = FI_Enabled and (FI_Type == 1 or FI_Type == 3)
	FI_has_supercharger = FI_Enabled and (FI_Type == 2 or FI_Type == 3)
	FI_active = FI_has_turbo or FI_has_supercharger
	TurboEnabled = FI_has_turbo
	SuperchargerEnabled = FI_has_supercharger
	MaxPSI = max(TURBO_MaxBoostPSI + TURBO_OverboostPSI, 1.0)

func _update_forced_induction(delta: float, engine_rpm: float, engine_throttle: float, engine_load: float) -> void:
	_refresh_forced_induction_modes()
	var dt: float = max(delta, 0.000001)
	var r: float = max(engine_rpm, 0.0)
	var t: float = clamp(engine_throttle, 0.0, 1.0)
	var load: float = clamp(engine_load, 0.0, 1.0)
	FI_previous_boost_psi = FI_boost_psi

	if not FI_active:
		FI_boost_psi = move_toward(FI_boost_psi, 0.0, max(TURBO_SpoolDecay, 0.01) * dt * 5.0)
		FI_turbo_spool = move_toward(FI_turbo_spool, 0.0, max(TURBO_SpoolDecay, 0.01) * dt)
		FI_supercharger_load = 0.0
		FI_compressor_load = 0.0
		FI_blow_off_signal = 0.0
		FI_wastegate_signal = 0.0
		FI_induction_heat = move_toward(FI_induction_heat, ENGT_AmbientTemperature, max(FI_HeatCoolRate, 0.01) * 25.0 * dt)
		FI_torque_multiplier = 1.0
		FI_boost_ratio = 1.0
		FI_manifold_pressure_psi = 14.7
		turbopsi = 0.0
		whinepitch = abs(rpm_windspeed)
		gearstress = 0.0
		return

	var turbo_boost: float = 0.0
	if FI_has_turbo:
		var rpm_blend: float = inverse_lerp(
			TURBO_MinSpoolRPM,
			max(TURBO_FullSpoolRPM, TURBO_MinSpoolRPM + 1.0),
			r
		)
		rpm_blend = smoothstep(0.0, 1.0, clamp(rpm_blend, 0.0, 1.0))

		var demand: float = 0.0
		if t > TURBO_ThrottleThreshold:
			demand = (t - TURBO_ThrottleThreshold) / max(1.0 - TURBO_ThrottleThreshold, 0.000001)
			demand *= max(load, 0.15)
			demand *= rpm_blend
		else:
			demand = rpm_blend * load * 0.05
			
		var target_spool: float = clamp(demand * TURBO_Response, 0.0, 1.0)
		var spool_rate: float = TURBO_SpoolRate if target_spool >= FI_turbo_spool else TURBO_SpoolDecay
		FI_turbo_spool = move_toward(FI_turbo_spool, target_spool, max(spool_rate, 0.01) * dt)
		
		var overboost_margin: float = max(TURBO_OverboostPSI, 0.0)
		var natural_target: float = TURBO_MaxBoostPSI * FI_turbo_spool
		natural_target += overboost_margin * demand * 0.5
		
		if natural_target > TURBO_MaxBoostPSI * TURBO_WastegateStart:
			var gate: float = clamp(
				(natural_target / max(TURBO_MaxBoostPSI, 0.000001) - TURBO_WastegateStart)
				/ max(1.0 - TURBO_WastegateStart, 0.000001),
				0.0,
				1.0
			)
			FI_wastegate_signal = gate
			natural_target -= gate * TURBO_WastegateStrength * (
				natural_target - TURBO_MaxBoostPSI * TURBO_WastegateStart
			)
		else:
			FI_wastegate_signal = 0.0

		turbo_boost = clamp(natural_target, 0.0, TURBO_MaxBoostPSI + overboost_margin)
	else:
		FI_turbo_spool = move_toward(FI_turbo_spool, 0.0, max(TURBO_SpoolDecay, 0.01) * dt)
		FI_wastegate_signal = 0.0

	var sc_boost: float = 0.0
	if FI_has_supercharger:
		var rpm_ratio: float = clamp(r / max(SC_FullBoostRPM, 1.0), 0.0, 1.0)
		var sc_demand: float = clamp(
			(t - SC_ThrottleThreshold) / max(1.0 - SC_ThrottleThreshold, 0.000001),
			0.0,
			1.0
		)
	
		sc_boost = SC_MaxBoostPSI * rpm_ratio * sc_demand * SC_Response
		FI_supercharger_load = clamp(sc_boost / max(SC_MaxBoostPSI, 0.000001), 0.0, 1.0)
	else:
		FI_supercharger_load = 0.0

	var pressure_ratio: float = 1.0
	if FI_has_turbo:
		pressure_ratio *= (14.7 + turbo_boost) / 14.7
	if FI_has_supercharger:
		pressure_ratio *= (14.7 + sc_boost) / 14.7

	FI_manifold_pressure_psi = max(14.7 * pressure_ratio, 14.7)
	FI_boost_psi = max(FI_manifold_pressure_psi - 14.7, 0.0)
	FI_boost_ratio = FI_manifold_pressure_psi / 14.7
	FI_compressor_load = clamp(
		FI_boost_psi / max(TURBO_MaxBoostPSI + SC_MaxBoostPSI, 1.0),
		0.0,
		1.0
	)

	var raw_gain: float = pow(max(FI_boost_ratio, 1.0), 0.90) - 1.0
	var positive_gain: float = clamp(raw_gain, 0.0, FI_MaxTorqueGain)

	var parasitic_loss: float = 0.0
	if FI_has_supercharger:
		parasitic_loss = SC_ParasiticLossAtFullBoost * FI_supercharger_load

	var heat_target: float = ENGT_AmbientTemperature \
		+ FI_compressor_load * 55.0 \
		+ load * 45.0
	var heat_rate: float = FI_HeatGain if heat_target > FI_induction_heat else FI_HeatCoolRate
	FI_induction_heat = move_toward(
		FI_induction_heat,
		heat_target,
		max(heat_rate, 0.01) * 40.0 * dt
	)

	var heat_penalty: float = 1.0
	if ENGT_Temperature > FI_HeatWarningC:
		var heat_norm: float = clamp(
			(ENGT_Temperature - FI_HeatWarningC)
			/ max(FI_HeatCriticalC - FI_HeatWarningC, 1.0),
			0.0,
			1.0
		)
		heat_penalty -= FI_HeatPowerPenalty * heat_norm

	FI_torque_multiplier = max(
		0.05,
		(1.0 + positive_gain - parasitic_loss) * heat_penalty
	)

	# This signal is deliberately normalized for the supplied blow-off sound.
	FI_blow_off_signal = clamp(
		max(FI_previous_boost_psi - FI_boost_psi, 0.0)
		/ max(TURBO_MaxBoostPSI + SC_MaxBoostPSI, 1.0),
		0.0,
		1.0
	)

	turbopsi = FI_boost_psi
	whinepitch = abs(rpm_windspeed)
	gearstress = abs(engine_rpm * max(abs(get_gearbox_safe_ratio()), 0.01))
	GearGap = 1.0

func get_gearbox_safe_ratio() -> float:
	if gear > 0 and gear <= GB_ForwardGearRatios.size():
		return float(GB_ForwardGearRatios[gear - 1]) * GB_FinalDriveRatio
	if gear < 0 and abs(gear) <= GB_ReverseGearRatios.size():
		return float(GB_ReverseGearRatios[abs(gear) - 1]) * GB_FinalDriveRatio
	return 0.0

func get_forced_induction_boost_psi() -> float:
	return FI_boost_psi

func get_forced_induction_torque_multiplier() -> float:
	return FI_torque_multiplier

func engine(dt: float, c_revup: float, c_revdown: float) -> Array:
	
	var hz_scale: float = dt*60.0
	IP_throttle = analog_accelerate
	
	throttle -= (throttle - IP_throttle)*0.5
	
	var midpoint: float = c_revdown / max(c_revup + c_revdown, 0.001)
	var from_idle: float = 1.0 - rpm / max(EN_IdleRPM, 1.0)
	
	if rpm<EN_IdleRPM+c_revdown:
		if EN_CanStall:
			throttle = max(throttle,min(midpoint*min(EN_StallPrevention,1) +from_idle*max(EN_StallPrevention-1,0),1))
		else:
			rpm = EN_IdleRPM +c_revdown*hz_scale
	elif rpm>EN_MaxRPM-c_revup:
		if EN_CanOverRev:
			throttle = 0.0
		else:
			rpm = EN_MaxRPM -c_revup*hz_scale
	var torque_measure: float = throttle * c_revup - c_revdown * (1.0 - throttle)
	if gear != 0 and throttle < 0.05 and rpm > EN_IdleRPM:
		torque_measure -= EN_EngineBraking * clamp((rpm - EN_IdleRPM) / max(EN_MaxRPM - EN_IdleRPM, 1.0), 0.0, 1.0) * c_revdown

	var fi_load: float = clamp(
		max(
			throttle,
			max(torque_measure, 0.0) / max(c_revup, 0.001)
		),
		0.0,
		1.0
	)
	_update_forced_induction(dt, rpm, throttle, fi_load)
	if torque_measure > 0.0:
		torque_measure *= FI_torque_multiplier

	if SHIFT_Enabled and SHIFT_State > 0:
		if torque_measure > 0.0:
			torque_measure *= torque_factor()
		var rev_match_torque: float = _get_rev_match_torque(c_revup)
		if SHIFT_Direction < 0 and rev_match_torque > 0.0:
			torque_measure = max(torque_measure, rev_match_torque)

	if Enabled and LaunchActive and torque_measure > 0.0:
		torque_measure *= LaunchTorqueFactor
	elif EN_LaunchControl and gear == 1 and analog_accelerate > 0.85 and abs(linear_velocity.dot(global_transform.basis.z)) < EN_LaunchSpeed and rpm < EN_LaunchRPM:
		var launch_limit: float = max((EN_LaunchRPM - rpm) / max(hz_scale, 0.001), 0.0)
		torque_measure = lerp(torque_measure, min(torque_measure, launch_limit), EN_LaunchStrength)

	if not EN_CanOverRev and rpm >= EN_MaxRPM:
		torque_measure = min(torque_measure, -c_revdown * 0.5)
		throttle = 0.0
	elif not EN_CanOverRev and rpm > EN_MaxRPM - EN_RevLimiterHysteresis:
		torque_measure = min(torque_measure, c_revup * 0.10)

	rpm += torque_measure * hz_scale
	if not EN_CanStall and rpm<=EN_IdleRPM:
		torque_measure *= 0
		
	if debugs:
		_debug.queue["engine/rpm"] = rpm
		_debug.queue["engine/torque_measure"] = torque_measure
		_debug.queue["engine/throttle"] = throttle
		_debug.queue["engine/revup"] = c_revup
		_debug.queue["engine/revdown"] = c_revdown
		_debug.queue["engine/rpm_progress"] = clamp((rpm - EN_IdleRPM) / max(EN_MaxRPM - EN_IdleRPM, 0.001), 0.0, 1.0)
		_debug.queue["rpm"] = rpm # graphed
	else:
		pass

	whinepitch = abs(rpm_windspeed)
	gearstress = abs(torque_measure * max(abs(get_gearbox_safe_ratio()), 0.001))
	return [
		torque_measure / rads2rpm,
		max(c_revup, c_revdown) / rads2rpm * FI_torque_multiplier,
		torque_measure
	]

func controls(d_scale):
	if Controls == null:
		return

	var steer_desired: float = Input.get_action_strength("kb_steer_left") -Input.get_action_strength("kb_steer_right")
	var desired_accelerate: float
	var desired_decelerate: float
	var desired_handbrake: float
	var desired_clutching: float
	
	var raw_accelerate: float
	var raw_decelerate: float
		
	if Controls.UseMouseSteering:
		desired_accelerate = min(Input.get_action_strength("m_accelerate"),1)
		desired_decelerate = min(Input.get_action_strength("m_decelerate"),1)

		raw_accelerate = desired_accelerate
		raw_decelerate = desired_decelerate

		if Controls.AST_shift_assistance == 2 and on_reverse:
			desired_accelerate = min(Input.get_action_strength("m_decelerate"),1)
			desired_decelerate = min(Input.get_action_strength("m_accelerate"),1)

		desired_handbrake = min(Input.get_action_strength("m_handbrake"),1)
		if Controls.AST_shift_assistance>0:
			desired_clutching += Input.get_action_strength("m_handbrake")
		else:
			desired_clutching = Input.get_action_strength("m_clutch")
	else:
		desired_accelerate = min(Input.get_action_strength("kb_accelerate"),1)
		desired_decelerate = min(Input.get_action_strength("kb_decelerate"),1)

		raw_accelerate = desired_accelerate
		raw_decelerate = desired_decelerate

		if Controls.AST_shift_assistance == 2 and on_reverse:
			desired_accelerate = min(Input.get_action_strength("kb_decelerate"),1)
			desired_decelerate = min(Input.get_action_strength("kb_accelerate"),1)
			
		desired_handbrake = min(Input.get_action_strength("kb_handbrake"),1)
		if Controls.AST_shift_assistance>0:
			desired_clutching += Input.get_action_strength("kb_handbrake")
		else:
			desired_clutching = Input.get_action_strength("kb_clutch")
		
	var engagement_rpm: float = EN_IdleRPM + Controls.AST_clutch_in_rpm_offset
	var engagement_range: float = max(engagement_rpm - EN_IdleRPM, 1.0)
	var dist_from_engagement_rpm: float = (engagement_rpm - rpm) / engagement_range
		
	if Controls.AST_shift_assistance>0:
		desired_clutching += clamp(dist_from_engagement_rpm,0,1)
		
	desired_clutching = min(desired_clutching,1)

	desired_clutching = _update_launch(raw_accelerate, d_scale / 60.0, desired_clutching)

	if AST_throttle_delay>0:
		if rpm<rpm_speed:
			desired_accelerate = 1
			AST_clutch_delay = AST_throttle_delay
		else:
			desired_accelerate = 0
			AST_throttle_delay -= d_scale
	if AST_clutch_delay>0:
		desired_clutching = 1
		AST_clutch_delay -= d_scale

	if SHIFT_Enabled and SHIFT_State > 0 and SHIFT_Direction < 0:
		var c_revup: float = _get_current_engine_revup_rate()
		var rev_match_torque: float = _get_rev_match_torque(c_revup)
		var rev_match_throttle: float = clamp(rev_match_torque / c_revup, 0.0, SHIFT_MaxRevMatchThrottle)
		desired_accelerate = max(desired_accelerate, rev_match_throttle)

	if analog_accelerate<desired_accelerate -Controls.OnThrottleRate*d_scale:
		analog_accelerate += Controls.OnThrottleRate*d_scale
	elif analog_accelerate>desired_accelerate +Controls.OffThrottleRate*d_scale:
		analog_accelerate -= Controls.OffThrottleRate*d_scale
	else:
		analog_accelerate = desired_accelerate

	if analog_decelerate<desired_decelerate -Controls.OnBrakeRate*d_scale:
		analog_decelerate += Controls.OnBrakeRate*d_scale
	elif analog_decelerate>desired_decelerate +Controls.OffBrakeRate*d_scale:
		analog_decelerate -= Controls.OffBrakeRate*d_scale
	else:
		analog_decelerate = desired_decelerate
	
	if analog_handbrake<desired_handbrake -Controls.OnHandbrakeRate*d_scale:
		analog_handbrake += Controls.OnHandbrakeRate*d_scale
	elif analog_handbrake>desired_handbrake +Controls.OffHandbrakeRate*d_scale:
		analog_handbrake -= Controls.OffHandbrakeRate*d_scale
	else:
		analog_handbrake = desired_handbrake

	if analog_clutching<desired_clutching -Controls.OnClutchRate*d_scale:
		analog_clutching += Controls.OnClutchRate*d_scale
	elif analog_clutching>desired_clutching +Controls.OffClutchRate*d_scale:
		analog_clutching -= Controls.OffClutchRate*d_scale
	else:
		analog_clutching = desired_clutching

	if Controls.UseMouseSteering:
		var mouseposx = 0.0
		var aspect = (get_viewport().size.x / get_viewport().size.y) - (1.0 / 0.75)
		if get_viewport().size.x > 0.0:
			mouseposx = get_viewport().get_mouse_position().x / (aspect * 0.75 + 1.0)
			mouseposx /= 800.0
			mouseposx -= 0.5
			mouseposx *= 2.0
			
		steer_input = -mouseposx
		steer_input *= Controls.SteerSensitivity
		steer_input = clamp(steer_input, - 1.0, 1.0)
		
		var s = abs(steer_input) * 1.0 + 0.5
		if s > 1:
			s = 1
		
		steer_input *= s
	elif Controls.UseAccelerometreSteering:
		steer_input = -Input.get_accelerometer().x / 10.0
		steer_input *= Controls.SteerSensitivity
		steer_input = clamp(steer_input, - 1.0, 1.0)
		
		var s = abs(steer_input) * 1.0 + 0.5
		if s > 1:
			s = 1
		
		steer_input *= s
	else:
		
		# testing
#		var mouseposx: float = 0.0
#		var aspect: float = (get_viewport().size.x / get_viewport().size.y) - (1.0 / 0.75)
#		if get_viewport().size.x > 0.0:
#			mouseposx = get_viewport().get_mouse_position().x / (aspect * 0.75 + 1.0)
#			mouseposx /= 800.0
#			mouseposx -= 0.5
#			mouseposx *= 2.0
#
#		steer_desired = -mouseposx
#		steer_desired *= Controls.SteerSensitivity
#		steer_desired = clamp(steer_desired, - 1.0, 1.0)
		# end test
		
		var s_dist: float = steer_input - steer_desired
		
		var s_force: float
		if steer_desired>Controls.KeyboardSteerSpeed:
			if steer_input>steer_desired:
				s_force = Controls.KeyboardReturnSpeed
			elif abs(s_dist)>1:
				s_force = Controls.KeyboardCompensateSpeed
			else:
				s_force = Controls.KeyboardSteerSpeed
		elif steer_desired<-Controls.KeyboardSteerSpeed:
			if steer_input<steer_desired:
				s_force = Controls.KeyboardReturnSpeed
			elif abs(s_dist)>1:
				s_force = Controls.KeyboardCompensateSpeed
			else:
				s_force = Controls.KeyboardSteerSpeed
		else:
			s_force = Controls.KeyboardReturnSpeed
		
		s_force *= d_scale
		
		if s_force>0:
			steer_input -= s_dist/(abs(s_dist)/s_force +1)
		
		steer_input = clamp(steer_input, - 1.0, 1.0)

	velocity = linear_velocity * global_transform.basis.orthonormalized() 
	rvelocity = angular_velocity * global_transform.basis.orthonormalized()

	var siding = abs(velocity.x)

	if velocity.x > 0 and steer_input<0 or velocity.x < 0 and steer_input>0:
		siding = 0.0
		
	MEASURE_assistance_factor = 90.0/max(MEASURE_est_max_steer,1)
	var assist_commence = clamp((linear_velocity.length() -Controls.SteerAssistThreshold)/max(Controls.SteerAssistThreshold,1),0,1)
	
	var going = max(velocity.z / (siding + 1.0), 0)
	var maxsteer = 1.0 / (going*assist_commence * (Controls.SteerAmountDecay / MEASURE_assistance_factor) + 1.0)
	steer_output = clamp(steer_input*maxsteer +(velocity.normalized().x*assist_commence)*(Controls.SteeringAssistance*MEASURE_assistance_factor) -rvelocity.y*(Controls.SteeringAssistanceAngular*MEASURE_assistance_factor*assist_commence),-1,1)
	
	_update_step3_shift(d_scale / 60.0)
	_apply_step3_clutch_override(d_scale / 60.0)

	if Controls.AST_shift_assistance == 2:
		# Automatic transmission state machine.
		var max_forward_gear: int = GB_ForwardGearRatios.size()
		if max_forward_gear <= 0:
			return

		var local_speed: float = linear_velocity.dot(global_transform.basis.z)
		var abs_speed: float = abs(local_speed)
		var standstill_speed: float = max(GB_DirectionChangeSpeed, 0.15)
		var stopped_enough: bool = abs_speed <= standstill_speed
		var request_forward: bool = raw_accelerate > 0.5
		var request_reverse: bool = raw_decelerate > 0.5

		# Neutral: select a direction only from the driver's request.
		if target_gear == 0:
			if request_reverse and not request_forward and stopped_enough:
				if Controls.AST_instant_reverse:
					target_gear = -1
					gear = -1
				else:
					shiftgear(-1)
					AST_throttle_delay = Controls.AST_reverse_delay
					AST_clutch_delay = Controls.AST_reverse_delay
			elif request_forward and not request_reverse:
				target_gear = 1

		elif target_gear < 0:
			if request_forward and not request_reverse:
				if Controls.AST_instant_reverse:
					target_gear = 1
					gear = 1
				else:
					target_gear = 0
					gear = 0
					AST_throttle_delay = Controls.AST_reverse_delay
					AST_clutch_delay = Controls.AST_reverse_delay

		# Forward gears: sequential automatic shifting.
		else:
			if request_reverse and not request_forward and stopped_enough:
				if Controls.AST_instant_reverse:
					target_gear = -1
					gear = -1
				else:
					target_gear = 0
					gear = 0
					AST_throttle_delay = Controls.AST_reverse_delay
					AST_clutch_delay = Controls.AST_reverse_delay
			else:
				if target_gear > 0 and gear_shift_cooldown <= 0.0 and AST_clutch_delay <= 0.0:
					var upshift_rpm: float = clamp(
						EN_MaxRPM + Controls.AST_upshift_threshold,
						EN_IdleRPM + 600.0,
						EN_MaxRPM - 50.0
					)
					var downshift_rpm: float = clamp(
						EN_MaxRPM + Controls.AST_downshift_threshold,
						EN_IdleRPM + 300.0,
						upshift_rpm - 400.0
					)
					var engine_rpm_for_shift: float = clamp(rpm, EN_IdleRPM, EN_MaxRPM)

					if engine_rpm_for_shift >= upshift_rpm and target_gear < max_forward_gear:
						var fi_hold_clear: bool = (
							not FI_Enabled
							or FI_Type == 0
							or not FI_AutoShiftHoldEnabled
							or FI_AutoShiftHoldTimer <= 0.0
						)
						if fi_hold_clear:
							var target_before_shift: int = target_gear
							shiftgear(1)
							if FI_Enabled and FI_Type != 0 and target_gear > target_before_shift:
								FI_AutoShiftHoldTimer = FI_AutoShiftHoldTime
					elif target_gear > 1 and engine_rpm_for_shift <= downshift_rpm:
						var current_ratio: float = float(GB_ForwardGearRatios[target_gear - 1]) * GB_FinalDriveRatio * 2.0
						var lower_ratio: float = float(GB_ForwardGearRatios[target_gear - 2]) * GB_FinalDriveRatio * 2.0
						var projected_lower_rpm: float = engine_rpm_for_shift
						if current_ratio > 0.0 and lower_ratio > 0.0:
							projected_lower_rpm = engine_rpm_for_shift * lower_ratio / current_ratio
						if projected_lower_rpm < EN_MaxRPM - 250.0:
							shiftgear(-1)

		gear = clampi(gear, -GB_ReverseGearRatios.size(), GB_ForwardGearRatios.size())
		target_gear = clampi(target_gear, -GB_ReverseGearRatios.size(), GB_ForwardGearRatios.size())


func _apply_aero(delta: float) -> void:
	AERO_TotalDownforce = 0.0
	AERO_DragForce = 0.0
	AERO_FrontLoad = 0.0
	AERO_RearLoad = 0.0
	if not AERO_Enabled:
		return
	var speed: float = linear_velocity.length()
	if speed < 0.5:
		return
	var dynamic_pressure: float = 0.5 * AERO_AirDensity * speed * speed
	var drag_force: float = dynamic_pressure * AERO_DragCoefficient * AERO_FrontalArea * max(AERO_DragScale, 0.0)
	apply_central_impulse((-linear_velocity).normalized() * drag_force * delta)
	AERO_DragForce = drag_force
	if AERO_DownforceCoefficient > 0.0 and speed > 5.0:
		var ref_speed_ms: float = max(AERO_DownforceReferenceSpeedKmh / 3.6, 1.0)
		var ratio: float = speed / ref_speed_ms
		var progress: float = pow(max(ratio, 0.0), max(AERO_DownforceProgressivity, 0.25))
		var downforce: float = dynamic_pressure * AERO_DownforceCoefficient * AERO_FrontalArea * progress
		downforce = min(downforce, mass * 3.5 * 9.81)
		AERO_TotalDownforce = downforce
		AERO_FrontLoad = downforce * clamp(AERO_DownforceFrontBias, 0.0, 1.0)
		AERO_RearLoad = downforce - AERO_FrontLoad
		apply_central_impulse(-global_transform.basis.y.normalized() * downforce * delta)

func _report_contacts(state: PhysicsDirectBodyState3D) -> void:
	var count: int = state.get_contact_count()
	if count == 0:
		return
	var best: int = -1
	var best_impulse: float = -1.0
	for i: int in range(count):
		var imp: float = state.get_contact_impulse(i).length()
		if imp > best_impulse:
			best_impulse = imp
			best = i
	var pos: Vector3 = state.get_contact_local_position(best)
	var normal: Vector3 = state.get_contact_local_normal(best)
	var rel_vel: Vector3 = state.get_contact_local_velocity_at_position(best) - state.get_contact_collider_velocity_at_position(best)
	var slide: float = (rel_vel - normal * rel_vel.dot(normal)).length()
	var impact: float = best_impulse / max(mass, 1.0)
	collision_detected.emit(pos, normal, impact, slide)
	if CRASH_Enabled:
		_crash_response(state, impact, normal, slide)

func _crash_response(state: PhysicsDirectBodyState3D, impact: float, normal: Vector3, slide: float) -> void:
	if impact >= CRASH_MinImpact and _crash_cooldown <= 0.0:
		_crash_cooldown = 0.25
		var strength: float = clamp(impact / 15.0, 0.0, 1.0)
		_crash_cut = max(_crash_cut, CRASH_ThrottleCutTime * (0.4 + 0.6 * strength))
		_crash_stabilise = CRASH_StabiliseTime
		if CRASH_Crumple > 0.0:
			state.linear_velocity *= (1.0 - CRASH_Crumple * strength)
	# Scraping along a wall (near-vertical surface) should cost speed.
	if CRASH_ScrapeDrag > 0.0 and abs(normal.y) < 0.6 and slide > 3.0:
		var v: Vector3 = state.linear_velocity
		if v.length() > 1.0:
			apply_central_impulse(-v.normalized() * CRASH_ScrapeDrag * mass * state.step)

func _integrate_forces(state: PhysicsDirectBodyState3D):
	PSDB = state
	if COLLISION_Report:
		_report_contacts(state)
	var delta: float = state.step
	if CRASH_Enabled:
		_crash_cooldown = max(_crash_cooldown - delta, 0.0)
		if _crash_stabilise > 0.0:
			_crash_stabilise -= delta
			var av: Vector3 = state.angular_velocity
			if av.length() > CRASH_MaxAngularSpeed:
				state.angular_velocity = av.normalized() * CRASH_MaxAngularSpeed
	apply_central_impulse(PSDB.total_gravity * mass * delta)
	_update_acceleration(delta)
	_update_load_telemetry(delta)

	var hz_scale: float = delta*60.0
	var ds_weight: float
	_dbg_force_lines.clear()
	var _dbg_line_colors: Array = []
	controls(hz_scale)
	if _crash_cut > 0.0:
		_crash_cut -= delta
		analog_accelerate = 0.0
	if wheels_count == 0:
		speed_kmh = linear_velocity.length() * 3.6
		return
	
	rpm_speed = 0
	prev_gear_rpm_speed = 0
	
	var rpm_progress: float = clamp((rpm - EN_IdleRPM) / max(EN_MaxRPM - EN_IdleRPM, 1.0), 0.0, 1.0)
	var _tq = 1
	var _dc = 1
	
	if EN_Torque_Curve:
		_tq = EN_Torque_Curve.sample_baked(rpm_progress)
	if EN_Decline_Curve:
		_dc = EN_Decline_Curve.sample_baked(rpm_progress)
	
	var c_revup: float = EN_RevUpSpeed*_tq
	var c_revdown: float = EN_RevDownSpeed*_dc
	
	var g_ratio: float = gearbox(delta)*2.0
	
	
	var test_maxtorque: float = 10.0 / max(abs(g_ratio), 0.001)
	
	var test_drive_torque: float = 0.2
	test_drive_torque *= g_ratio
	
	var test_overdrive: float = max(test_drive_torque / max(test_maxtorque, 0.001) - 1.0, 0.0)
	var test_cgrip: float = max(EN_RevUpSpeed,EN_RevDownSpeed) + EN_RevAlignmentRate
	if gear == 0:
		test_cgrip = 0
	else:
		test_cgrip *= 1.0 -analog_clutching
	
	test_cgrip *= hz_scale
	var test_cstab: float = 1
	var test_cstab_rads: float = test_cstab*rads2rpm
	var test_cgrip_rads: float = test_cgrip/rads2rpm
	var test_dsweight: float = EN_RevUpSpeed / max(EN_DriveForce * hz_scale, 0.001)
	
	past_speed = linear_velocity.length()/max(hz_scale, 0.001)
	var cs_rads: float = rpm/rads2rpm
	var torque_data: Array = engine(delta,c_revup,c_revdown)
	_update_engine_thermal(delta, torque_data[2])
	torque_data[0] *= ENGT_PowerFactor
	
	var engine_torque_for_clutch: float = torque_data[2] * ENGT_PowerFactor
	_update_clutch_transfer(engine_torque_for_clutch, max(c_revup + c_revdown, 1.0))
	
	DTI_RequestedAcceleration = torque_data[0]
	var clutch_drive_acceleration: float = CLUTCH_TransmittedTorque / rads2rpm
	if DTI_Enabled:
		var clutch_fully_open: bool = CLUTCH_EffectiveEngagement <= 0.01
		var desired_drive_acceleration: float = clutch_drive_acceleration if gear != 0 and not clutch_fully_open else 0.0
		var response_time: float = DTI_DisconnectResponseTime if clutch_fully_open or gear == 0 else DTI_TorqueResponseTime
		if Enabled and gear > 0 and SHIFT_State == 0:
			response_time *= max(LowSpeedDampingFactor, 1.0)
		if FINAL_IntegrationEnabled and gear > 0 and SHIFT_State == 0:
			var crawl_speed: float = abs(linear_velocity.dot(global_transform.basis.z))
			var crawl_amount: float = clamp(1.0 - crawl_speed / max(LowSpeedSpeed, 0.1), 0.0, 1.0)
			response_time *= 1.0 + FINAL_LowSpeedCrawlBlend * crawl_amount
		var response_alpha: float = 1.0 - exp(-delta / max(response_time, 0.001))
		if SHIFT_Enabled and SHIFT_State == 3:
			var handoff_blend: float = clamp(FINAL_ShiftHandoffBlend if FINAL_IntegrationEnabled else 1.0, 0.0, 1.0)
			response_alpha = clamp(response_alpha + SHIFT_Shock * handoff_blend, 0.0, 1.0)
		DTI_TransmittedAcceleration = lerp(DTI_TransmittedAcceleration, desired_drive_acceleration, response_alpha)
	else:
		DTI_TransmittedAcceleration = clutch_drive_acceleration

	rt_dsweight = max(rt_dsweight,1)
	
	
	
	# steering
	var steer: float = steer_output
	var turnradius: float = SR_radius

	if abs(steer)>0 and not DB_steer_disabled:
		turnradius /= abs(steer)
		if steer<0:
			turnradius *= -1.0
		for w in steer_wheels:
			w.rotation_degrees.y = rad_to_deg(atan((-SR_pivot_point + w.position.z)/(turnradius - w.position.x)))
	else:
		for w in steer_wheels:
			w.rotation.y = 0

	_update_esc_prediction()
	_apply_aero(delta)

	var drive_median: float
	var central_median: float
	var central_travel_median: float
	var fastest_wheel: float
	
	var count: float
	for wheel in wheels:
		wheel = wheel as SVD_WHEEL
		count += wheel.DT_influence
		drive_median += wheel.spin*wheel.DT_influence
		central_median += wheel.spin
		central_travel_median += wheel.MEASURE_travelled_awd
		fastest_wheel = max(fastest_wheel,abs(wheel.spin))
	
	central_median /= max(wheels_count, 1)
	drive_median /= max(count, 0.001)
	central_travel_median /= max(wheels_count, 1)
	
	var DB_SLIP: float = 0.0

	OUTPUT_total_compressed = 0
	ASSIST_AbsActive = false
	ASSIST_TcsActive = false

	MEASURE_driven_wheel_radius = 0
	wheels_position = Vector3.ZERO

	var rev_down_difference: float = c_revdown / max(c_revup, 0.001)
	plin = Vector3.ZERO
	pain = Vector3.ZERO
	for wheel in wheels:
		wheel = wheel as SVD_WHEEL # cast placeholder
		
		ds_weight += wheel.DT_influence
		rpm_speed += wheel.spin*wheel.DT_influence
		var w_torque_est: float = (torque_data[1]*wheel.DT_influence*g_ratio/rt_dsweight)/test_dsweight
		w_torque_est = min(w_torque_est,test_cgrip_rads*test_dsweight)
		
		var w_overdrive: float = max(w_torque_est/(torque_data[1]/(g_ratio/hz_scale)) -1.0,0)

		var weighed_grip: float = (test_cgrip_rads*wheel.DT_influence*g_ratio/rt_dsweight)/test_dsweight

		var c_grip_od: float = test_cgrip_rads/(1.0/(w_overdrive/wheel.TR_spin_resistence_rate +1))
		var drive_acceleration: float = DTI_TransmittedAcceleration if DTI_Enabled else torque_data[0]
		var acceleration: float = clamp(drive_acceleration,-c_grip_od,c_grip_od)

		var dt_dist: float
		if EN_DriveForceBehavior == 1:
			var predicted_spin: float
			if gear<0:
				predicted_spin = drive_median +acceleration/g_ratio -wheel.MEASURE_aligning
				dt_dist = ((cs_rads/g_ratio + predicted_spin)/test_cstab)
			else:
				predicted_spin = drive_median -acceleration/g_ratio -wheel.MEASURE_aligning
				dt_dist = ((cs_rads/g_ratio - predicted_spin)/test_cstab)
		else:
			var predicted_spin: float
		
			if gear<0:
				predicted_spin = wheel.spin +acceleration/g_ratio -wheel.MEASURE_aligning
				dt_dist = ((cs_rads/g_ratio + predicted_spin)/test_cstab)
			else:
				predicted_spin = wheel.spin -acceleration/g_ratio -wheel.MEASURE_aligning
				dt_dist = ((cs_rads/g_ratio - predicted_spin)/test_cstab)

		if not EN_CanStall and rpm<=EN_IdleRPM:
			dt_dist *= 0
			
		var align_t: float = clamp(dt_dist*min(g_ratio -1.0,rads2rpm) +acceleration,-c_grip_od,c_grip_od)
		
		var od_red: float = max(abs(align_t/rads2rpm) -w_torque_est/rads2rpm,0.0)
		
		wheel.dt_overdrive = w_overdrive

		var w_torque: float = (align_t * wheel.DT_influence * g_ratio / max(rt_dsweight, 0.001)) / max(test_dsweight, 0.001)
		if ASSIST_TractionControl and wheel.Signals_TCS and analog_accelerate > 0.05 and gear != 0:
			w_torque *= _get_drift_tcs_factor(wheel)

		if gear < 0:
			wheel.dt_torque = -w_torque
		else:
			wheel.dt_torque = w_torque
			
		if wheel.df_lockto:
			var diff_median: float = (wheel.spin + wheel.df_lockto.spin)/2.0
			var diff_wheel_travel_distance: float = (wheel.MEASURE_travelled - wheel.df_lockto.MEASURE_travelled)
			var diff_dampening_torque: float = wheel.spin - diff_median
			var neighbour_diference: float = wheel.spin - wheel.df_lockto.spin
			var diff_stabilise: float = (1.0 -(1.0/(abs(diff_median*delta*wheel.WL_size) +1)))
			
			var power_diff_mult: float = DIFF_GlobalPowerMultiplier * _drift_power_multiplier()
			var coast_diff_mult: float = DIFF_GlobalCoastMultiplier
			var viscous_diff_mult: float = DIFF_GlobalViscousMultiplier * _drift_viscous_multiplier()
			var locking_torque: float = wheel.DIFF_Locking_Preload/60.0
			if w_torque>0:
				locking_torque += w_torque*wheel.DIFF_Locking_Power*power_diff_mult*wheel.DT_influence#*(w_overdrive +1)
			else:
				locking_torque -= w_torque*wheel.DIFF_Locking_Coast*coast_diff_mult*rev_down_difference*wheel.DT_influence#*(w_overdrive +1)

			locking_torque = _refine_axle_diff_lock(wheel, wheel.df_lockto, locking_torque, delta)
			diff_wheel_travel_distance = clamp(diff_wheel_travel_distance,-locking_torque,locking_torque)
			diff_dampening_torque = clamp(diff_dampening_torque,-locking_torque,locking_torque)
		
			wheel.MEASURE_travelled -= diff_wheel_travel_distance*diff_stabilise
			wheel.dt_torque -= diff_wheel_travel_distance
			wheel.dt_torque -= diff_dampening_torque
			wheel.dt_torque -= neighbour_diference*wheel.DIFF_Viscousity*viscous_diff_mult*delta*(w_overdrive +1)
			
			var awd_diff_dampening_torque: float = diff_median - central_median
			var awd_diff_central_travelled: float = (wheel.MEASURE_travelled_awd + wheel.df_lockto.MEASURE_travelled_awd)/2.0
			var awd_diff_wheel_travel_distance: float = awd_diff_central_travelled - central_travel_median
			var awd_diff_stabilise: float = (1.0 -(1.0/(abs(central_median*delta*wheel.WL_size) +1)))

			var awd_power_mult: float = DIFF_GlobalPowerMultiplier * _drift_power_multiplier()
			var awd_coast_mult: float = DIFF_GlobalCoastMultiplier
			var awd_locking_torque: float = DIFF_Central_Locking_Preload/60.0
			if w_torque>0:
				awd_locking_torque += w_torque*DIFF_Central_Locking_Power*awd_power_mult#*(w_overdrive +1)
			else:
				awd_locking_torque -= w_torque*DIFF_Central_Locking_Coast*awd_coast_mult*rev_down_difference#*(w_overdrive +1)

			var central_slip_rpm: float = abs(diff_median - central_median) * rads2rpm
			awd_locking_torque = _refine_central_diff_lock(wheel, awd_locking_torque, delta, central_slip_rpm)
			awd_diff_wheel_travel_distance = clamp(awd_diff_wheel_travel_distance,-awd_locking_torque,awd_locking_torque)
			awd_diff_dampening_torque = clamp(awd_diff_dampening_torque,-awd_locking_torque,awd_locking_torque)

			wheel.MEASURE_travelled_awd -= awd_diff_wheel_travel_distance*awd_diff_stabilise
			wheel.dt_torque -= awd_diff_wheel_travel_distance
			wheel.dt_torque -= awd_diff_dampening_torque

#		wheel.spin = 20
		var requested_brake: float = clamp(wheel.DT_BrakeBias * analog_decelerate + wheel.DT_HandbrakeBias * analog_handbrake, 0.0, 1.0)
		var abs_factor: float = 1.0
		if ASSIST_ABS and wheel.Signals_ABS and analog_decelerate > 0.01 and analog_handbrake < 0.2:
			abs_factor = clamp(wheel.OUTPUT_abs_factor, 0.0, 1.0)
		wheel.dt_braking = wheel.DT_BrakeTorque * requested_brake * abs_factor

		if _esc_active and wheel == _esc_target_wheel:
			var esc_strength: float = clamp(abs(_esc_yaw_error) * ESC_YawGain, 0.0, ESC_MaxBrakeFactor)
			if DRIFT_Mode:
				esc_strength *= DRIFT_ESC_Strength
			var esc_brake = wheel.DT_BrakeTorque * esc_strength
			wheel.dt_braking = min(wheel.dt_braking + esc_brake, wheel.DT_BrakeTorque)

		apply_impulse(wheel.impulse[1],wheel.impulse[0])
		predict_impulse(wheel.predict_impulse[0],wheel.predict_impulse[1]/wheels_count)
		
		OUTPUT_total_compressed += wheel.OUTPUT_compressed
		MEASURE_driven_wheel_radius += wheel.WL_size*wheel.DT_influence
		
		wheels_position += wheel.AN_hub.global_position

		if wheel.Signals_ABS:
			if wheel.OUTPUT_abs_active:
				ASSIST_AbsActive = true
		if wheel.Signals_TCS:
			if wheel.OUTPUT_tcs_active:
				ASSIST_TcsActive = true
		
		if DB_forces_visible:
			var hub_pos: Vector3 = wheel.AN_hub.global_position
			var force_vec: Vector3 = wheel.impulse[1] * DB_force_scale
			_dbg_force_lines.append(hub_pos)
			_dbg_force_lines.append(hub_pos + force_vec)
			_dbg_line_colors.append(Color(0.2, 1.0, 0.2) if wheel.dt_torque >= 0 else Color(1.0, 0.3, 0.2))
			# slip vector: difference between wheel surface speed and chassis-relative wheel speed
			var slip_vec: Vector3 = global_transform.basis.z * (wheel.spin - cs_rads/g_ratio) * DB_force_scale
			_dbg_force_lines.append(hub_pos + Vector3.UP * 0.05)
			_dbg_force_lines.append(hub_pos + Vector3.UP * 0.05 + slip_vec)
			_dbg_line_colors.append(Color(1.0, 1.0, 0.2))
	
	_update_tyre_telemetry()

	if wheels_count > 0:
		wheels_position /= wheels_count
	else:
		wheels_position = global_position
	
	MEASURE_driven_wheel_radius /= max(ds_weight, 0.001)
	if DB_forces_visible:
		_draw_debug_force_lines(_dbg_force_lines, _dbg_line_colors)
	
	prev_gear_rpm_speed = abs(linear_velocity.dot(global_transform.basis.z)) * prev_g_ratio / max(MEASURE_driven_wheel_radius, 0.001) * rads2rpm
	OUTPUT_total_compressed /= max(wheels_count, 1)
	
	#$DB_clutchslip.volume_db = max(linear_to_db(DB_SLIP*0.5),-80)
	rt_dsweight = max(ds_weight, 0.001)
	rpm_speed *= (rads2rpm / rt_dsweight) * g_ratio
	rpm_windspeed = abs(rpm_speed)
	rpm_speed = (central_median*rads2rpm)*g_ratio
	if gear<0:
		rpm_speed = -rpm_speed

	DTI_RawShaftRPM = abs(rpm_speed) if gear != 0 else 0.0
	if gear != 0 and not EN_CanStall:
		DTI_RawShaftRPM = max(DTI_RawShaftRPM, EN_IdleRPM)
	if not EN_CanOverRev:
		DTI_RawShaftRPM = min(DTI_RawShaftRPM, EN_MaxRPM)
	if DTI_Enabled:
		var shaft_alpha: float = 1.0 - exp(-delta / max(DTI_ShaftResponseTime, 0.001))
		DTI_ShaftRPM = lerp(DTI_ShaftRPM, DTI_RawShaftRPM, shaft_alpha)
	else:
		DTI_ShaftRPM = DTI_RawShaftRPM

	var engine_coupling_target: float = DTI_ShaftRPM if DTI_Enabled else abs(rpm_speed)
	var rpm_dist: float = rpm - engine_coupling_target
	CLUTCH_SlipRPM = abs(rpm_dist) if gear != 0 else 0.0

	if gear != 0:
		var coupling_shape: float = pow(CLUTCH_EffectiveEngagement, CLUTCH_EngagementCurve)
		var coupling_rate: float = CLUTCH_RPMCouplingRate * coupling_shape * CLUTCH_HeatFactor
		var rpm_alpha: float = 1.0 - exp(-max(coupling_rate, 0.0) * delta)
		var max_rpm_step: float = max(test_cgrip * hz_scale, 1.0)
		var rpm_step: float = clamp(-rpm_dist * rpm_alpha, -max_rpm_step, max_rpm_step)
		rpm += rpm_step
		if rpm_step < -0.01:
			dt_dropping = 1
		elif rpm_step > 0.01:
			dt_dropping = -1
		else:
			dt_dropping = 0
	else:
		dt_dropping = 0

	if not EN_CanOverRev and rpm_speed>EN_MaxRPM:
		rpm_speed = EN_MaxRPM
	elif not EN_CanStall and rpm_speed<EN_IdleRPM:
		rpm_speed = EN_IdleRPM

	_update_clutch_thermal(delta, max(c_revup + c_revdown, 1.0))

#	rpm = 20000
	
	speed_kmh = linear_velocity.length() * 3.6
	var chassis_basis := global_transform.basis.orthonormalized()
	var local_velocity := Vector3(
		linear_velocity.dot(chassis_basis.x),
		linear_velocity.dot(chassis_basis.y),
		linear_velocity.dot(chassis_basis.z)
	)
	var slip_angle_rad: float = atan2(local_velocity.x, max(abs(local_velocity.z), 0.5))
	
	var g_force: float = ((linear_velocity.length() / max(hz_scale, 0.001)) - past_speed) / 9.8 / max(delta, 0.0001)
	var rpm_ratio: float = clamp((rpm - EN_IdleRPM) / max(EN_MaxRPM - EN_IdleRPM, 1.0), 0.0, 1.0)
	var is_shifting: bool = SHIFT_State > 0 or AST_clutch_delay > 0.0 or AST_throttle_delay > 0.0
	telemetry_updated.emit(speed_kmh, rpm, rpm_ratio, get_gear_string(), on_reverse, is_shifting)
	tyre_telemetry_updated.emit(TYRE_AverageWear, TYRE_MaxWear)
	assist_telemetry_updated.emit(ASSIST_AbsActive, ASSIST_TcsActive, _esc_active)
	thermal_telemetry_updated.emit(ENGT_Temperature, get_engine_overheat_ratio(), CLUTCH_Temperature, get_clutch_overheat_ratio(), TYRE_AverageTemperature)
	
	past_rpm = rpm
	#$enon.volume_db = max(linear_to_db(throttle),-80.0)
	#$enoff.volume_db = max(linear_to_db(1.0 -throttle),-80.0)
	#$enon.max_db = $enon.volume_db
	#$enoff.max_db = $enoff.volume_db
	
	#$enon.pitch_scale = max(rpm,800)/8000.0
	#$enoff.pitch_scale = max(rpm,800)/8000.0
#	print(rpm_speed)
