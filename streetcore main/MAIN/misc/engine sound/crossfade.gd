extends Node3D

var pitch = 0.0
var volume = 0.0
var fade = 0.0

var vacuum = 0.0
var maxfades = 0.0

@export var pitch_calibrate = 7000.0
@export var auto_calibrate = true
@export var vacuum_crossfade = 0.7
@export var vacuum_loudness = 4.0

@export var crossfade_response = 6.0
@export var crossfade_throttle = 0.0
@export var overall_volume = 1.0

var pitch_influence = 1.0

func play():
	for i in get_children():
		i.play()

func stop():
	for i in get_children():
		i.stop()

var childcount = 0
var _layer_pitches: Array = []

func _ready():
	if auto_calibrate:
		var car = get_parent()
		if car != null and car.get("EN_MaxRPM") != null:
			pitch_calibrate = maxf(float(car.EN_MaxRPM), 1000.0)
	play()
	childcount = get_child_count()
	maxfades = float(childcount - 1.0)
	_layer_pitches.clear()
	for i in get_children():
		var maxpitch: float = float(str(i.name)) / 100000.0
		_layer_pitches.append(1.0 / max(maxpitch, 0.0001))

func _pitch_to_fade_index(p: float) -> float:
	if childcount <= 1:
		return 0.0

	var lower_idx := 0
	for i in range(childcount):
		if p >= _layer_pitches[i]:
			lower_idx = i

	if lower_idx >= childcount - 1:
		return maxfades

	var p_lo: float = _layer_pitches[lower_idx]
	var p_hi: float = _layer_pitches[lower_idx + 1]
	var span: float = max(p_hi - p_lo, 0.0001)
	return float(lower_idx) + clamp((p - p_lo) / span, 0.0, 1.0)

func _physics_process(delta):
	var car = get_parent()

	pitch = abs(car.rpm * pitch_influence) / pitch_calibrate

	volume = 0.5 + car.throttle * 0.5
	vacuum = (car.analog_accelerate - car.throttle) * 4.0
	vacuum = clamp(vacuum, 0.0, 1.0)

	var sfk = 1.0 - (vacuum * car.throttle)
	sfk = max(sfk, vacuum_crossfade)

	volume += (1.0 - sfk) * vacuum_loudness

	var target_fade: float = clamp(_pitch_to_fade_index(pitch) + car.throttle * crossfade_throttle, 0.0, maxfades)
	var fade_alpha: float = clamp(crossfade_response * delta, 0.0, 1.0)
	fade = lerp(fade, target_fade, fade_alpha)
	fade *= sfk

	for i in get_children():
		var maxvol = float(str(i.get_child(0).name)) / 100.0
		var maxpitch = float(str(i.name)) / 100000.0

		var index = float(i.get_index())
		var dist = abs(index - fade)

		dist *= abs(dist)

		var vol = 1.0 - dist
		if vol < 0.0:
			vol = 0.0
		elif vol > 1.0:
			vol = 1.0
		var db = linear_to_db((vol * maxvol) * (volume * overall_volume))
		if db < -60.0:
			db = -60.0

		i.volume_db = db
		i.max_db = i.volume_db
		var pit = abs(pitch * maxpitch)
		if pit > 5.0:
			pit = 5.0
		elif pit < 0.01:
			pit = 0.01
		i.pitch_scale = pit
