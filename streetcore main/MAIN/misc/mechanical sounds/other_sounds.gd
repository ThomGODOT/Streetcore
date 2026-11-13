extends Node3D

## Backfire + drivetrain-whine + turbo/supercharger layer for the SVD vehicle.

@export var CarPath: NodePath = NodePath("..")

@export_group("Backfire")
## Fuel builds up while you're on the throttle at high RPM, then burns off as
## pops when you lift. At full throttle / redline it settles around 30.
@export var backfire_FuelRichness = 2.0
## Fraction of the fuel trace that decays per 1/60s.
@export var backfire_FuelDecay = 0.06
## Below this throttle the car counts as "lifting off" (pops only happen here).
@export var backfire_OverrunThrottle = 0.25
## Minimum fuel trace before any pop can happen.
@export var backfire_BackfireThreshold = 3.0
## Pop frequency multiplier (higher = more pops per lift-off).
@export var backfire_BackfireRate = 3.0
## Shortest / longest gap between two pops, in seconds.
@export var backfire_MinInterval = 0.06
@export var backfire_MaxInterval = 0.22
@export var backfire_Volume = 0.5

@export_group("Drivetrain Whine")
@export var WhineMismatchScale: float = 3000.0

@export_group("Turbo / Supercharger")
@export var TurboSoundsEnabled: bool = true
## Supercharger whine pitch = RPM / 10000 * this (4 = about 2.8x pitch at a 7000 RPM redline)
@export var WhinePitch = 4.0
@export var WhineVolume = 0.4
## Use a generated blower whine (a dedicated, seamless looping tone) instead of the whine_high.ogg sample, which
## the drivetrain whine ("whigh") already uses and which then overlaps with it. Untick to compare.
@export var UseSynthBlowerWhine: bool = true
## Fundamental of the generated whine at pitch 1.0, in Hz (whole numbers only, so it loops seamlessly).
@export var SynthWhineBaseHz: int = 500
## How quiet the whine gets with the throttle closed (1 = always full volume, 0 = silent off-throttle).
@export_range(0.0, 1.0, 0.01) var WhineIdleLevel: float = 0.35
## How quickly the whine's volume follows throttle/boost (higher = snappier).
@export var WhineVolumeResponse: float = 12.0
## How quickly its pitch follows RPM (higher = tighter; 0 = jump instantly).
@export var WhinePitchResponse: float = 30.0
@export var BlowOffBounceSpeed = 0.0
@export var BlowOffWhineReduction = 1.0
@export var BlowDamping = 0.25
@export var BlowOffVolume = 0.5
@export var BlowOffVolume2 = 0.5
@export var BlowOffPitch1 = 0.5
@export var BlowOffPitch2 = 1.0
@export var MaxWhinePitch = 1.8
@export var SpoolVolume = 0.5
@export var SpoolPitch = 0.5
@export var BlowPitch = 1.0
@export var TurboNoiseRPMAffection = 0.25
@export var BlowOffDuration = 0.45
@export var BlowOffLiftRate = 2.0
@export var BlowOffMinBoost = 0.2

@export var engine_sound = NodePath("../engine_sound")
@export var exhaust_particles: Array[NodePath] = []

@export var volume = 0.25

var _car: Node
var blow_psi = 0.0
var blow_inertia = 0.0
var fueltrace = 0.0
var bov_env = 0.0
var _prev_throttle = 0.0
var backfire_cooldown = 0.0
var _wh_level: float = 0.0


func play():
	$blow.stop()
	$spool.stop()
	$whistle.stop()
	$scwhine.stop()
	$whigh.play()
	$wlow.play()
	if TurboSoundsEnabled:
		$blow.play()
		$spool.play()
		$whistle.play()
		$scwhine.play()


func stop():
	for i in get_children():
		if i is AudioStreamPlayer3D:
			i.stop()


func _ready():
	_car = get_node_or_null(CarPath)
	if _car == null:
		_car = get_parent()

	_ensure_looping()
	if UseSynthBlowerWhine:
		$scwhine.stream = _make_blower_stream()

	if not TurboSoundsEnabled:
		$blow.volume_db = -80.0
		$spool.volume_db = -80.0
		$whistle.volume_db = -80.0
		$scwhine.volume_db = -80.0

	play()

## The whines and turbo sounds are started once in play() and must keep running. If an .ogg was imported without
## looping, it would simply end after its length and the whine would go silent, so force looping here.
## (The stream is duplicated first so other nodes sharing the same file are not affected.)
func _ensure_looping() -> void:
	for n: String in ["wlow", "whigh", "scwhine", "spool", "whistle", "blow"]:
		var p: AudioStreamPlayer3D = get_node_or_null(n) as AudioStreamPlayer3D
		if p == null or p.stream == null:
			continue
		if p.stream is AudioStreamOggVorbis:
			var d: AudioStreamOggVorbis = (p.stream as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
			d.loop = true
			p.stream = d


## A seamless one-second loop: a fundamental plus harmonics with a little rotor-lobe flutter. Every component
## has a whole number of cycles in the one second, so there is no click at the loop point. Pitch is set by
## pitch_scale, so the tone sweeps with RPM like a Roots / twin-screw blower.
func _make_blower_stream() -> AudioStreamWAV:
	var rate: int = 22050
	var count: int = rate
	var f0: float = float(maxi(SynthWhineBaseHz, 50))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in range(count):
		var t: float = float(i) / float(rate)
		var v: float = sin(TAU * f0 * t)
		v += 0.55 * sin(TAU * 2.0 * f0 * t + 0.6)
		v += 0.30 * sin(TAU * 3.0 * f0 * t + 1.7)
		v += 0.16 * sin(TAU * 5.0 * f0 * t + 0.3)
		v += 0.08 * sin(TAU * 7.0 * f0 * t + 2.1)
		v *= 1.0 + 0.10 * sin(TAU * 24.0 * t)
		v *= 0.38
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = count
	return w

func _physics_process(delta):
	if _car == null:
		return

	var rpm: float = _car.rpm
	var throttle: float = _car.throttle
	var lift_rate: float = (_prev_throttle - throttle) / maxf(delta, 0.0001)
	_prev_throttle = throttle

	# --- Backfire ---
	var idle_rpm: float = _car.EN_IdleRPM
	var max_rpm: float = _car.EN_MaxRPM
	var rpm_load: float = clampf((rpm - idle_rpm) / maxf(max_rpm - idle_rpm, 1.0), 0.0, 1.0)
	var tick: float = 60.0 * delta # keeps the tuning frame-rate independent

	# Only real throttle (above the lift-off threshold) builds fuel, so holding a
	# light throttle never stacks up pops - they only come from lifting off.
	var fuel_throttle: float = clampf((throttle - backfire_OverrunThrottle) / maxf(1.0 - backfire_OverrunThrottle, 0.01), 0.0, 1.0)
	fueltrace += fuel_throttle * rpm_load * backfire_FuelRichness * tick
	fueltrace -= fueltrace * (1.0 - pow(1.0 - backfire_FuelDecay, tick))
	backfire_cooldown -= delta

	if has_node(engine_sound):
		get_node(engine_sound).pitch_influence -= (get_node(engine_sound).pitch_influence - 1.0) * 0.5

	var popped := false
	var lifting: bool = throttle < backfire_OverrunThrottle
	if lifting and rpm > idle_rpm + 800.0 and backfire_cooldown <= 0.0 and fueltrace > backfire_BackfireThreshold:
		var chance: float = clampf(backfire_BackfireRate * fueltrace * 0.5 * delta, 0.0, 1.0)
		if randf() < chance:
			popped = true
			var ft: float = clampf(fueltrace, 6.0, 20.0)
			$backfire.play()
			var yed: float = maxf(1.5 - ft * 0.1, 1.0)
			$backfire.pitch_scale = randf_range(yed * 1.25, yed * 1.5)
			$backfire.volume_db = linear_to_db((ft * backfire_Volume) * 0.1 * randf_range(0.7, 1.0))
			$backfire.max_db = $backfire.volume_db
			if has_node(engine_sound):
				get_node(engine_sound).pitch_influence = 0.5
			fueltrace *= 0.7 # each pop burns off some of the unburnt fuel
			backfire_cooldown = randf_range(backfire_MinInterval, backfire_MaxInterval)

	for i in exhaust_particles:
		get_node(i).emitting = popped

	# --- Drivetrain whine ---
	# Scale the RPM-based numbers to this car's redline (7000 RPM = unchanged),
	# so cars with a different EN_MaxRPM get the same whine behaviour.
	var rs: float = maxf(max_rpm, 1000.0) / 7000.0
	var mismatch: float = absf(rpm - _car.rpm_speed)
	var treble_bias: float = clampf(rpm / (8000.0 * rs), 0.5, 1.0)

	var wlow_db = linear_to_db(clampf((mismatch / (WhineMismatchScale * rs)) * (1.0 - treble_bias) * 0.5, 0.0, 1.0))
	if wlow_db < -60.0:
		wlow_db = -60.0
	$wlow.volume_db = wlow_db
	$wlow.max_db = $wlow.volume_db
	$wlow.pitch_scale = clampf(rpm / (4000.0 * rs), 0.3, 2.0)

	var whigh_db = linear_to_db(clampf((mismatch / (WhineMismatchScale * rs * 0.5)) * 0.5, 0.0, 1.0))
	if whigh_db < -60.0:
		whigh_db = -60.0
	$whigh.volume_db = whigh_db
	$whigh.max_db = $whigh.volume_db
	$whigh.pitch_scale = clampf(rpm / (8000.0 * rs), 0.3, 2.0)

	# --- Turbo / supercharger hookup ---
	if TurboSoundsEnabled and _car.get("turbopsi") != null:
		var turbopsi: float = _car.turbopsi
		var turbo_spool: float = _car.get("FI_turbo_spool")

		if _car.SuperchargerEnabled:
			# A blower is spun straight off the crank, so its whine is always there
			# and its pitch follows engine RPM continuously (rises as you rev, falls
			# on every shift) - that's the Mustang-style whine. Same as the original
			# Vita script. Scaled to the car's redline so every car sweeps the same range.
			var wh: float = absf(rpm / (10000.0 * rs)) * WhinePitch
			if wh > 0.01:
				# Louder with throttle / blower load and with revs, quieter when you lift (like a real blower),
				# and smoothed so it never zippers.
				var sc_load: float = float(_car.get("FI_supercharger_load")) if _car.get("FI_supercharger_load") != null else 0.0
				var demand: float = maxf(throttle, sc_load)
				var rev: float = clampf((rpm - idle_rpm) / maxf(max_rpm - idle_rpm, 1.0), 0.0, 1.0)
				var target_level: float = lerpf(WhineIdleLevel, 1.0, demand) * lerpf(0.6, 1.0, rev)
				_wh_level = lerpf(_wh_level, target_level, 1.0 - exp(-delta * WhineVolumeResponse))
				$scwhine.volume_db = maxf(linear_to_db(WhineVolume * volume * _wh_level), -80.0)
				$scwhine.max_db = $scwhine.volume_db
				var target_pitch: float = clampf(wh, 0.05, 4.0)
				if WhinePitchResponse > 0.0:
					$scwhine.pitch_scale = lerpf($scwhine.pitch_scale, target_pitch, 1.0 - exp(-delta * WhinePitchResponse))
				else:
					$scwhine.pitch_scale = target_pitch
			else:
				$scwhine.volume_db = -80.0
		else:
			$scwhine.volume_db = -80.0

		if _car.TurboEnabled:
			# On a twincharged car the combined boost can exceed MaxPSI (which only
			# counts the turbo), so include the supercharger's boost in the ceiling.
			var max_psi: float = maxf(_car.MaxPSI, 1.0)
			if _car.SuperchargerEnabled and _car.get("SC_MaxBoostPSI") != null:
				max_psi += float(_car.SC_MaxBoostPSI)

			var dist = blow_psi - turbopsi
			blow_psi -= (blow_psi - turbopsi) * BlowOffWhineReduction
			blow_inertia += blow_psi - turbopsi
			blow_inertia -= (blow_inertia - (blow_psi - turbopsi)) * BlowDamping
			blow_psi -= blow_inertia * BlowOffBounceSpeed

			if blow_psi > max_psi:
				blow_psi = max_psi

			# The per-frame pressure drop above only lasts a few frames, which sounds like
			# a click. Lifting off while boosted also triggers a short decaying envelope,
			# so the valve vents for BlowOffDuration like a real BOV.
			var boost_frac: float = clampf(turbopsi / max_psi, 0.0, 1.0)
			if BlowOffDuration > 0.0:
				if lift_rate > BlowOffLiftRate and boost_frac > BlowOffMinBoost:
					bov_env = maxf(bov_env, boost_frac)
				bov_env = move_toward(bov_env, 0.0, delta / BlowOffDuration)
			else:
				bov_env = 0.0
			var blowvol = maxf(clampf(dist, 0.0, 1.0), bov_env)
			var spoolvol = clampf(turbo_spool, 0.0, 1.0)
			# turbo whoosh gets louder the higher the engine revs (as in the original script)
			spoolvol += (absf(rpm) / rs) * (TurboNoiseRPMAffection / 1000.0) * spoolvol

			var blow = linear_to_db(volume * (blowvol * BlowOffVolume2))
			if blow < -60.0:
				blow = -60.0
			var spool = linear_to_db(volume * (spoolvol * SpoolVolume))
			if spool < -60.0:
				spool = -60.0

			$blow.volume_db = blow
			$spool.volume_db = spool
			$blow.max_db = $blow.volume_db
			$spool.max_db = $spool.volume_db

			var yes = clampf(blowvol * BlowOffVolume, 0.0, 1.0)
			var whistle = linear_to_db(yes)
			if whistle < -60.0:
				whistle = -60.0
			$whistle.volume_db = whistle
			$whistle.max_db = $whistle.volume_db

			var wps = 1.0
			if turbopsi > 0.0:
				wps = blowvol * BlowOffPitch2 + boost_frac * 0.8 + BlowOffPitch1
			else:
				wps = blowvol * BlowOffPitch2 + BlowOffPitch1
			if wps > MaxWhinePitch:
				wps = MaxWhinePitch
			$whistle.pitch_scale = wps
			$spool.pitch_scale = SpoolPitch + spoolvol * 0.5
			$blow.pitch_scale = BlowPitch
		else:
			$blow.volume_db = -80.0
			$spool.volume_db = -80.0
			$whistle.volume_db = -80.0
