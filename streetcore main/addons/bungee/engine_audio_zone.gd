class_name EngineAudioZone
extends Area3D

@export_group("Inside this zone")
@export_enum("Tunnel", "Garage", "Outdoor", "Underpass") var reverb_preset: int = 0
@export_range(0.0, 1.0, 0.01) var reverb_amount: float = 0.7
@export var change_fade_speed: bool = false
@export_range(0.1, 20.0, 0.1) var fade_speed: float = 4.0

@export_group("Cabin (optional)")
@export var override_cabin: bool = false
@export var cabin_enabled: bool = false
@export_range(0.0, 1.0, 0.01) var cabin_amount: float = 0.0

@export_group("When leaving")
@export var exit_reverb_enabled: bool = false
@export_range(0.0, 1.0, 0.01) var exit_reverb_amount: float = 0.0
@export_enum("Tunnel", "Garage", "Outdoor", "Underpass") var exit_reverb_preset: int = 2

@export var engine_audio: BungeeEngineAudio

var _audio_cache: Dictionary = {}

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node3D) -> void:
	if not body is SVD_BODY:
		return
	var audio := _get_audio(body)
	if audio == null:
		return
	audio.set_meta("_audio_zone", self)
	audio.reverb_preset = reverb_preset
	audio.reverb_amount = reverb_amount
	audio.reverb_enabled = true
	if change_fade_speed:
		audio.reverb_fade_speed = fade_speed
	if override_cabin:
		audio.cabin_enabled = cabin_enabled
		audio.cabin_amount = cabin_amount

func _on_body_exited(body: Node3D) -> void:
	if not body is SVD_BODY:
		return
	var audio := _get_audio(body)
	if audio == null:
		return
	if audio.get_meta("_audio_zone", null) != self:
		return
	audio.remove_meta("_audio_zone")
	audio.reverb_preset = exit_reverb_preset
	audio.reverb_amount = exit_reverb_amount
	audio.reverb_enabled = exit_reverb_enabled
	if override_cabin:
		audio.cabin_enabled = false
		audio.cabin_amount = 0.0

func _get_audio(car: Node) -> BungeeEngineAudio:
	if is_instance_valid(engine_audio):
		return engine_audio
	var id := car.get_instance_id()
	if _audio_cache.has(id) and is_instance_valid(_audio_cache[id]):
		return _audio_cache[id]
	var found := _find_audio(car)
	if found == null:
		push_warning("EngineAudioZone: kein BungeeEngineAudio unter %s gefunden." % car.name)
	_audio_cache[id] = found
	return found

func _find_audio(root: Node) -> BungeeEngineAudio:
	for child in root.get_children():
		if child is BungeeEngineAudio:
			return child as BungeeEngineAudio
		var nested := _find_audio(child)
		if nested != null:
			return nested
	return null
