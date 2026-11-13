extends Node
## Verbindet car.gd (SVD_BODY) mit dem Bungee-Motorsound (BungeeEngineAudio).
##
## Setup: Dieses Node irgendwo unter das Auto (SVD_BODY) haengen. Das BungeeEngineAudio-Node
## kann ein Kind dieses Nodes sein oder unten im Inspector zugewiesen werden.
## Auto und Audio werden automatisch gefunden, wenn nichts zugewiesen ist.

@export var car: SVD_BODY
@export var engine_audio: BungeeEngineAudio

@export_group("Top Speed")
@export var max_speed_override_kmh: float = 0.0

@export_group("Skid / Wheelspin")
@export var skid_from_wheel_slip: bool = true
@export_range(0.0, 1.0, 0.01) var slip_start: float = 0.12
@export_range(0.1, 3.0, 0.05) var slip_full: float = 0.60
@export_range(1.0, 60.0, 0.5) var slip_attack: float = 18.0
@export_range(1.0, 60.0, 0.5) var slip_release: float = 5.0

@export_group("Forced Induction")
@export var use_car_boost: bool = true

@export_group("Limiter")
@export var use_limiter_cut: bool = true
@export_range(0.0, 500.0, 5.0) var limiter_margin_rpm: float = 130.0

var _configured: bool = false
var _slip: float = 0.0


func _ready() -> void:
	if car == null:
		car = _find_car()
	if engine_audio == null:
		engine_audio = _find_audio(self)
		if engine_audio == null and car != null:
			engine_audio = _find_audio(car)
	if car == null or engine_audio == null:
		push_error("car_engine_bridge: SVD_BODY und/oder BungeeEngineAudio nicht gefunden. Im Inspector zuweisen.")
		set_physics_process(false)
		return
	engine_audio.live_input_mode = BungeeEngineAudio.LiveInputMode.EXTERNAL
	engine_audio.number_of_gears = maxi(car.GB_ForwardGearRatios.size(), 1)
	engine_audio.start_engine()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(car) or not is_instance_valid(engine_audio):
		return
	# Die Raeder von car.gd sind erst nach dessen _ready() da, daher spaet konfigurieren.
	if not _configured:
		_configure()
		if not _configured:
			return

	var rpm_norm: float = clampf(car.rpm / maxf(car.EN_MaxRPM, 1.0), 0.0, 1.0)
	var throttle: float = clampf(car.analog_accelerate, 0.0, 1.0)
	var shifting: bool = car.SHIFT_State > 0 or car.AST_clutch_delay > 0.0 or car.AST_throttle_delay > 0.0
	engine_audio.update_live_inputs(rpm_norm, throttle, car.speed_kmh, maxi(car.gear, 1), shifting)
	engine_audio.is_reversing = car.gear < 0 or car.on_reverse
	engine_audio.handbrake = clampf(car.analog_handbrake, 0.0, 1.0)

	if skid_from_wheel_slip:
		var target: float = _wheel_slip_amount()
		# Stillstand mit wenig Gas: kein Quietschen durch Messrauschen.
		if car.speed_kmh < 3.0 and throttle < 0.3:
			target = 0.0
		var rate: float = slip_attack if target > _slip else slip_release
		_slip = move_toward(_slip, target, rate * delta)
		engine_audio.wheelspin = _slip

	if use_car_boost:
		engine_audio.turbo_enabled = car.FI_has_turbo
		engine_audio.supercharger_enabled = car.FI_has_supercharger
		if car.FI_has_turbo:
			engine_audio.automatic_turbo_boost = false
			var max_boost: float = maxf(car.TURBO_MaxBoostPSI + car.TURBO_OverboostPSI, 0.1)
			engine_audio.turbo_boost = clampf(car.FI_boost_psi / max_boost, 0.0, 1.0)
		else:
			engine_audio.automatic_turbo_boost = true

	if use_limiter_cut:
		engine_audio.external_limiter_cut_active = (
			not car.EN_CanOverRev
			and car.gear != 0
			and throttle > 0.5
			and car.rpm >= car.EN_MaxRPM - limiter_margin_rpm
		)


func _configure() -> void:
	if car.wheels_count <= 0:
		return
	var top_kmh: float = max_speed_override_kmh
	if top_kmh <= 0.0:
		top_kmh = _estimate_top_speed_kmh()
	engine_audio.max_speed_kmh = top_kmh
	_configured = true


## Theoretische Hoechstgeschwindigkeit im letzten Gang bei Max-RPM (wie in car.gd gerechnet,
## inklusive des dortigen Faktors 2 in der Uebersetzung).
func _estimate_top_speed_kmh() -> float:
	var gears: Array = car.GB_ForwardGearRatios
	if gears.is_empty():
		return 250.0
	var total_ratio: float = absf(float(gears[gears.size() - 1]) * car.GB_FinalDriveRatio * 2.0)
	var radius_sum: float = 0.0
	var weight_sum: float = 0.0
	for w in car.wheels:
		var wheel := w as SVD_WHEEL
		if wheel == null or wheel.DT_influence <= 0.0:
			continue
		radius_sum += absf(wheel.WL_size) * wheel.DT_influence
		weight_sum += wheel.DT_influence
	if weight_sum <= 0.0 or total_ratio <= 0.001:
		return 250.0
	var radius: float = radius_sum / weight_sum
	var wheel_rad_s: float = (car.EN_MaxRPM / SVD_BODY.rads2rpm) / total_ratio
	return clampf(wheel_rad_s * radius * 3.6, 40.0, 600.0)


## Staerkster Reifenschlupf aller Raeder am Boden, auf 0..1 skaliert.
func _wheel_slip_amount() -> float:
	var worst: float = 0.0
	for w in car.wheels:
		var wheel := w as SVD_WHEEL
		if wheel == null or not wheel.STATE_grounded:
			continue
		worst = maxf(worst, wheel.OUTPUT_combined_slip)
	return clampf((worst - slip_start) / maxf(slip_full - slip_start, 0.01), 0.0, 1.0)


func _find_car() -> SVD_BODY:
	var node: Node = get_parent()
	while node != null:
		if node is SVD_BODY:
			return node as SVD_BODY
		node = node.get_parent()
	return null


func _find_audio(root: Node) -> BungeeEngineAudio:
	for child in root.get_children():
		if child is BungeeEngineAudio:
			return child as BungeeEngineAudio
		var nested := _find_audio(child)
		if nested != null:
			return nested
	return null
