@tool
extends Node
class_name SVD_FORCED_INDUCTION

@export_category("Forced Induction")
@export_enum("None", "Turbo", "Supercharger", "Twincharged") var FI_Type: int = 0
@export var FI_Enabled: bool = false

@export_category("Turbocharger")
@export_range(0.0, 40.0, 0.1) var TURBO_MaxBoostPSI: float = 16.0
@export_range(0.01, 8.0, 0.01) var TURBO_SpoolRate: float = 2.2
@export_range(0.01, 8.0, 0.01) var TURBO_SpoolDecay: float = 0.9
@export_range(0.0, 12000.0, 50.0) var TURBO_MinSpoolRPM: float = 1400.0
@export_range(0.0, 18000.0, 50.0) var TURBO_FullSpoolRPM: float = 6500.0
@export_range(0.0, 1.0, 0.01) var TURBO_ThrottleThreshold: float = 0.18
@export_range(0.0, 1.0, 0.01) var TURBO_Response: float = 0.72
@export_range(0.25, 2.0, 0.01) var TURBO_BoostTorqueExponent: float = 0.92
@export_range(0.0, 1.0, 0.01) var TURBO_WastegateStart: float = 0.92
@export_range(0.0, 1.0, 0.01) var TURBO_WastegateStrength: float = 0.75
@export_range(0.0, 60.0, 0.1) var TURBO_OverboostPSI: float = 1.0

@export_category("Supercharger")
@export_range(0.0, 30.0, 0.1) var SC_MaxBoostPSI: float = 9.0
@export_range(500.0, 18000.0, 50.0) var SC_FullBoostRPM: float = 4500.0
@export_range(0.0, 1.0, 0.01) var SC_ThrottleThreshold: float = 0.10
@export_range(0.0, 1.0, 0.01) var SC_Response: float = 0.95
@export_range(0.0, 1.0, 0.01) var SC_ParasiticLossAtFullBoost: float = 0.08
@export_range(0.0, 1.0, 0.01) var SC_BoostTorqueExponent: float = 0.88

@export_category("Engine / Thermal")
@export_range(0.0, 1.0, 0.01) var FI_MaxTorqueGain: float = 1.20
@export_range(0.0, 1.0, 0.01) var FI_HeatGain: float = 0.35
@export_range(0.0, 1.0, 0.01) var FI_HeatCoolRate: float = 0.08
@export_range(0.0, 2.0, 0.01) var FI_HeatPowerPenalty: float = 0.25
@export_range(20.0, 180.0, 1.0) var FI_HeatWarningC: float = 110.0
@export_range(40.0, 220.0, 1.0) var FI_HeatCriticalC: float = 140.0

var boost_psi: float = 0.0
var manifold_pressure_psi: float = 14.7
var turbo_spool: float = 0.0
var supercharger_load: float = 0.0
var compressor_load: float = 0.0
var blow_off_signal: float = 0.0
var wastegate_signal: float = 0.0
var induction_heat: float = 25.0
var torque_multiplier: float = 1.0
var boost_ratio: float = 1.0
var active: bool = false
var has_turbo: bool = false
var has_supercharger: bool = false

const ATMOSPHERIC_PSI := 14.7
const EPS := 0.000001

func _ready() -> void:
	_refresh_modes()

func _refresh_modes() -> void:
	has_turbo = FI_Enabled and (FI_Type == 1 or FI_Type == 3)
	has_supercharger = FI_Enabled and (FI_Type == 2 or FI_Type == 3)
	active = has_turbo or has_supercharger

func update_state(rpm: float, throttle: float, engine_load: float, delta: float, engine_temperature_c: float = 25.0) -> void:
	_refresh_modes()
	if not active:
		boost_psi = move_toward(boost_psi, 0.0, max(TURBO_SpoolDecay, 0.01) * delta * 5.0)
		turbo_spool = move_toward(turbo_spool, 0.0, max(TURBO_SpoolDecay, 0.01) * delta)
		supercharger_load = 0.0
		compressor_load = 0.0
		blow_off_signal = 0.0
		wastegate_signal = 0.0
		induction_heat = move_toward(induction_heat, 25.0, FI_HeatCoolRate * 25.0 * delta)
		torque_multiplier = 1.0
		boost_ratio = 1.0
		manifold_pressure_psi = ATMOSPHERIC_PSI
		return

	var rpm_safe: float = max(rpm, 0.0)
	var throttle_safe: float = clamp(throttle, 0.0, 1.0)
	var load_safe: float = clamp(engine_load, 0.0, 1.0)

	# A rapid throttle lift is useful for blow-off/wastegate audio and for
	# closing the compressor side without introducing a fake wheel force.
	var previous_boost: float = boost_psi

	var turbo_boost: float = 0.0
	if has_turbo:
		var rpm_blend: float = inverse_lerp(TURBO_MinSpoolRPM, max(TURBO_FullSpoolRPM, TURBO_MinSpoolRPM + 1.0), rpm_safe)
		rpm_blend = smoothstep(0.0, 1.0, clamp(rpm_blend, 0.0, 1.0))
		var demand: float = 0.0
		if throttle_safe > TURBO_ThrottleThreshold:
			demand = ((throttle_safe - TURBO_ThrottleThreshold) / max(1.0 - TURBO_ThrottleThreshold, EPS))
			demand *= max(load_safe, 0.15)
			demand *= rpm_blend
		else:
			demand = rpm_blend * load_safe * 0.05

		var target_spool: float = clamp(demand * TURBO_Response, 0.0, 1.0)
		var spool_rate: float = TURBO_SpoolRate if target_spool >= turbo_spool else TURBO_SpoolDecay
		turbo_spool = move_toward(turbo_spool, target_spool, max(spool_rate, 0.01) * delta)

		var overboost_margin: float = max(TURBO_OverboostPSI, 0.0)
		var natural_target: float = TURBO_MaxBoostPSI * turbo_spool
		natural_target += overboost_margin * demand * 0.5
		if natural_target > TURBO_MaxBoostPSI * TURBO_WastegateStart:
			var gate = clamp((natural_target / max(TURBO_MaxBoostPSI, EPS) - TURBO_WastegateStart) / max(1.0 - TURBO_WastegateStart, EPS), 0.0, 1.0)
			wastegate_signal = gate
			natural_target -= gate * TURBO_WastegateStrength * (natural_target - TURBO_MaxBoostPSI * TURBO_WastegateStart)
		else:
			wastegate_signal = 0.0
		turbo_boost = clamp(natural_target, 0.0, TURBO_MaxBoostPSI + overboost_margin)
	else:
		turbo_spool = move_toward(turbo_spool, 0.0, max(TURBO_SpoolDecay, 0.01) * delta)
		wastegate_signal = 0.0

	var sc_boost: float = 0.0
	if has_supercharger:
		var rpm_ratio: float = clamp(rpm_safe / max(SC_FullBoostRPM, 1.0), 0.0, 1.25)
		var sc_demand: float = max(0.0, throttle_safe - SC_ThrottleThreshold) / max(1.0 - SC_ThrottleThreshold, EPS)
		sc_boost = SC_MaxBoostPSI * clamp(rpm_ratio, 0.0, 1.0) * (0.25 + 0.75 * sc_demand) * SC_Response
		supercharger_load = clamp((sc_boost / max(SC_MaxBoostPSI, EPS)), 0.0, 1.0)
	else:
		supercharger_load = 0.0

	# Twincharged pressure is not a simple sum: the second compressor acts on
	# already-compressed air, so combine pressure ratios.
	var combined_ratio: float = 1.0
	if has_turbo:
		combined_ratio *= (ATMOSPHERIC_PSI + turbo_boost) / ATMOSPHERIC_PSI
	if has_supercharger:
		combined_ratio *= (ATMOSPHERIC_PSI + sc_boost) / ATMOSPHERIC_PSI

	manifold_pressure_psi = max(ATMOSPHERIC_PSI * combined_ratio, ATMOSPHERIC_PSI)
	boost_psi = max(manifold_pressure_psi - ATMOSPHERIC_PSI, 0.0)
	boost_ratio = manifold_pressure_psi / ATMOSPHERIC_PSI
	compressor_load = clamp(boost_psi / max(TURBO_MaxBoostPSI + SC_MaxBoostPSI, 1.0), 0.0, 1.0)

	# Blend a modest air-charge gain from pressure ratio, preserving a bounded
	# inspector control rather than allowing uncontrolled torque explosions.
	var raw_gain: float = pow(boost_ratio, 0.85) - 1.0
	if has_turbo:
		raw_gain = pow(max(boost_ratio, 1.0), TURBO_BoostTorqueExponent) - 1.0
	if has_supercharger and not has_turbo:
		raw_gain = pow(max(boost_ratio, 1.0), SC_BoostTorqueExponent) - 1.0
	var positive_gain: float = clamp(raw_gain, 0.0, FI_MaxTorqueGain)

	var parasitic_loss: float = 0.0
	if has_supercharger:
		parasitic_loss = SC_ParasiticLossAtFullBoost * supercharger_load

	# Protect power as induction/engine temperature becomes excessive.
	var heat_target: float = 25.0 + compressor_load * 55.0 + load_safe * 45.0
	induction_heat = move_toward(induction_heat, heat_target, max(FI_HeatGain if heat_target > induction_heat else FI_HeatCoolRate, 0.01) * 40.0 * delta)
	var heat_penalty: float = 1.0
	if engine_temperature_c > FI_HeatWarningC:
		var heat_norm: float = clamp((engine_temperature_c - FI_HeatWarningC) / max(FI_HeatCriticalC - FI_HeatWarningC, 1.0), 0.0, 1.0)
		heat_penalty = 1.0 - FI_HeatPowerPenalty * heat_norm

	torque_multiplier = max(0.05, (1.0 + positive_gain - parasitic_loss) * heat_penalty)
	blow_off_signal = max(0.0, previous_boost - boost_psi) / max(TURBO_MaxBoostPSI + SC_MaxBoostPSI, 1.0)

func get_torque_multiplier() -> float:
	return torque_multiplier

func get_boost_psi() -> float:
	return boost_psi
