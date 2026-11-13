extends Node
## Reiner GDScript-Ersatz fuer die native Klasse BungeeEngineNode.
## Laeuft auf jeder Plattform (Android, iOS, Web, Linux, macOS, Windows),
## braucht keine GDExtension und keine DLL.
##
## Gleiche Schnittstelle wie das native Original:
##   load_sound(sound, sample_rate), pitch, speed,
##   get_playback_position(), set_playback_position(seconds),
##   render_audio_frames(frame_count) -> PackedVector2Array
##
## Verfahren: einfache Granularsynthese mit zwei ueberlappenden Grains.
##  - "speed"  = Cursorgeschwindigkeit durch die Aufnahme (WAV-Sekunden pro Sekunde),
##               wie beim Original zusaetzlich mit "pitch" multipliziert.
##  - "pitch"  = Wiedergaberate der Grains (Tonhoehe).
## Alle 20 ms startet ein neuer Grain an der aktuellen Cursorposition und wird
## ueber den auslaufenden Grain geblendet. Klang und Leistungsaufnahme sind
## bewusst einfacher als beim nativen Phase-Vocoder-Original.

const GRAIN_HOP_SECONDS: float = 0.020
## Nachlauf aus Stille hinter der Aufnahme, damit der Innenloop ohne Grenzpruefung
## laufen kann (Grains duerfen kurz ueber das Dateiende hinauslesen).
const TAIL_PAD_FRAMES: int = 65536
const MAX_CACHE_ENTRIES: int = 6

static var _decode_cache: Dictionary = {}
static var _decode_order: Array = []
static var _fade_cache: Dictionary = {}

## Tonhoehenfaktor der Grains. 1.0 = Originaltonhoehe.
var pitch: float = 1.0:
	set(value):
		if is_finite(value):
			pitch = clampf(value, 0.05, 4.0)

## Cursorgeschwindigkeit in WAV-Sekunden pro Sekunde (negativ = rueckwaerts).
var speed: float = 0.0:
	set(value):
		if is_finite(value):
			speed = value

var _left: PackedFloat32Array = PackedFloat32Array()
var _right: PackedFloat32Array = PackedFloat32Array()
var _stereo: bool = false
var _frames: int = 0
var _src_rate: float = 44100.0
var _out_rate: float = 44100.0
var _length: float = 0.0
var _cursor: float = 0.0
var _hop: int = 882
var _fade_in: PackedFloat32Array = PackedFloat32Array()
var _fade_out: PackedFloat32Array = PackedFloat32Array()
var _hop_pos: int = 0
var _pos_old: float = 0.0
var _pos_new: float = 0.0
var _loaded: bool = false


func load_sound(sound: AudioStreamWAV, sample_rate: int) -> void:
	_loaded = false
	if sound == null or sound.mix_rate <= 0:
		return
	var decoded := _decode(sound)
	if decoded.is_empty():
		return
	_left = decoded.left
	_right = decoded.right
	_stereo = decoded.stereo
	_frames = decoded.frames
	_src_rate = float(sound.mix_rate)
	_out_rate = float(maxi(sample_rate, 8000))
	_length = float(_frames) / _src_rate
	_hop = maxi(int(_out_rate * GRAIN_HOP_SECONDS), 64)
	var fades := _get_fades(_hop)
	_fade_in = fades[0]
	_fade_out = fades[1]
	_cursor = 0.0
	_hop_pos = 0
	_pos_old = 0.0
	_pos_new = 0.0
	_loaded = _frames > 1


func get_playback_position() -> float:
	return _cursor


func set_playback_position(seconds: float) -> void:
	if not is_finite(seconds):
		return
	_cursor = clampf(seconds, 0.0, _max_cursor())
	var frame_pos := clampf(_cursor * _src_rate, 0.0, float(maxi(_frames - 1, 0)))
	_pos_old = frame_pos
	_pos_new = frame_pos


func render_audio_frames(frame_count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if frame_count <= 0:
		return out
	out.resize(frame_count)
	if not _loaded:
		return out
	var step: float = pitch * _src_rate / _out_rate
	var cursor_velocity: float = speed * pitch
	var max_cursor := _max_cursor()
	var last_frame := float(_frames - 1)
	var left := _left
	var right := _right
	var fade_in := _fade_in
	var fade_out := _fade_out
	var hop := _hop
	var pa := _pos_old
	var pb := _pos_new
	var hp := _hop_pos
	var produced := 0
	while produced < frame_count:
		var seg := mini(hop - hp, frame_count - produced)
		if _stereo:
			for j in range(seg):
				var gi: float = fade_in[hp + j]
				var go: float = fade_out[hp + j]
				var ia := int(pa)
				var fa := pa - ia
				var ib := int(pb)
				var fb := pb - ib
				var la: float = left[ia]
				var lb: float = left[ib]
				var ra: float = right[ia]
				var rb: float = right[ib]
				out[produced + j] = Vector2(
					(la + (left[ia + 1] - la) * fa) * go + (lb + (left[ib + 1] - lb) * fb) * gi,
					(ra + (right[ia + 1] - ra) * fa) * go + (rb + (right[ib + 1] - rb) * fb) * gi
				)
				pa += step
				pb += step
		else:
			for j in range(seg):
				var gi: float = fade_in[hp + j]
				var go: float = fade_out[hp + j]
				var ia := int(pa)
				var fa := pa - ia
				var ib := int(pb)
				var fb := pb - ib
				var la: float = left[ia]
				var lb: float = left[ib]
				var mono: float = (la + (left[ia + 1] - la) * fa) * go + (lb + (left[ib + 1] - lb) * fb) * gi
				out[produced + j] = Vector2(mono, mono)
				pa += step
				pb += step
		hp += seg
		produced += seg
		# Cursor integriert die Geschwindigkeit exakt, unabhaengig von der Grain-Latenz.
		_cursor = clampf(_cursor + cursor_velocity * float(seg) / _out_rate, 0.0, max_cursor)
		if hp >= hop:
			hp = 0
			# Der eingeblendete Grain wird zum auslaufenden und liest nahtlos weiter.
			pa = pb
			pb = clampf(_cursor * _src_rate, 0.0, last_frame)
	_pos_old = pa
	_pos_new = pb
	_hop_pos = hp
	return out


func _max_cursor() -> float:
	if _frames <= 1:
		return 0.0
	# Wie das native Original: Cursor endet auf dem letzten Sampleframe.
	return maxf(_length - 1.0 / _src_rate, 0.0)


static func _get_fades(hop: int) -> Array:
	if _fade_cache.has(hop):
		return _fade_cache[hop]
	var fade_in := PackedFloat32Array()
	var fade_out := PackedFloat32Array()
	fade_in.resize(hop)
	fade_out.resize(hop)
	for i in range(hop):
		var f := 0.5 - 0.5 * cos(PI * float(i) / float(hop))
		# Mischung aus linearer (kohaerent) und Equal-Power-Ueberblendung
		# (inkohaerent): hoechstens ca. +/-1.5 dB Pegelabweichung in der Mitte.
		fade_in[i] = 0.5 * f + 0.5 * sin(0.5 * PI * f)
		fade_out[i] = 0.5 * (1.0 - f) + 0.5 * cos(0.5 * PI * f)
	var result: Array = [fade_in, fade_out]
	_fade_cache[hop] = result
	return result


static func _decode(sound: AudioStreamWAV) -> Dictionary:
	var eight := sound.format == AudioStreamWAV.FORMAT_8_BITS
	if not eight and sound.format != AudioStreamWAV.FORMAT_16_BITS:
		push_warning("BungeeEngineNodeGD: nur PCM-WAV (8/16 Bit) wird unterstuetzt.")
		return {}
	var cache_key: Variant = sound.resource_path if not sound.resource_path.is_empty() else sound.get_instance_id()
	if _decode_cache.has(cache_key):
		return _decode_cache[cache_key]
	var data := sound.data
	var stereo := sound.stereo
	var bytes_per_frame := (1 if eight else 2) * (2 if stereo else 1)
	@warning_ignore("integer_division")
	var frames := data.size() / bytes_per_frame
	if frames < 2:
		return {}
	var left := PackedFloat32Array()
	var right := PackedFloat32Array()
	left.resize(frames + TAIL_PAD_FRAMES)
	if stereo:
		right.resize(frames + TAIL_PAD_FRAMES)
	if eight:
		var inv8 := 1.0 / 128.0
		if stereo:
			for i in range(frames):
				left[i] = data.decode_s8(i * 2) * inv8
				right[i] = data.decode_s8(i * 2 + 1) * inv8
		else:
			for i in range(frames):
				left[i] = data.decode_s8(i) * inv8
	else:
		var inv16 := 1.0 / 32768.0
		if stereo:
			for i in range(frames):
				var offset := i * 4
				left[i] = data.decode_s16(offset) * inv16
				right[i] = data.decode_s16(offset + 2) * inv16
		else:
			for i in range(frames):
				left[i] = data.decode_s16(i * 2) * inv16
	var result := {"left": left, "right": right, "stereo": stereo, "frames": frames}
	_decode_cache[cache_key] = result
	_decode_order.append(cache_key)
	while _decode_order.size() > MAX_CACHE_ENTRIES:
		_decode_cache.erase(_decode_order.pop_front())
	return result
