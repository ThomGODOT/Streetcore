class_name WeatherSystem
extends Node3D

signal weather_changed(new_weather: int)
signal thunder_struck(intensity: float, distance: float)

enum Weather { CLEAR, PARTLY_CLOUDY, OVERCAST, FOG, LIGHT_RAIN, RAIN, THUNDERSTORM, SNOW }

const WEATHER_NAMES: Array[String] = [
	"Clear", "Partly cloudy", "Overcast", "Fog", "Light rain", "Rain", "Thunderstorm", "Snow",
]

const P_COVER := 0
const P_THICK := 1
const P_DARK := 2
const P_RAIN := 3
const P_SNOW := 4
const P_FOG := 5
const P_STORM := 6
const P_WIND := 7
const P_CIRRUS := 8
const PARAM_COUNT := 9

const PRESETS: Dictionary = {
	Weather.CLEAR:        [0.10, 0.30, 0.00, 0.00, 0.00, 0.04, 0.00, 0.15, 0.35],
	Weather.PARTLY_CLOUDY:[0.45, 0.45, 0.05, 0.00, 0.00, 0.05, 0.00, 0.30, 0.25],
	Weather.OVERCAST:     [0.85, 0.65, 0.35, 0.00, 0.00, 0.12, 0.00, 0.35, 0.10],
	Weather.FOG:          [0.60, 0.40, 0.15, 0.00, 0.00, 1.00, 0.00, 0.05, 0.00],
	Weather.LIGHT_RAIN:   [0.80, 0.65, 0.45, 0.35, 0.00, 0.20, 0.00, 0.35, 0.00],
	Weather.RAIN:         [0.95, 0.80, 0.65, 0.75, 0.00, 0.30, 0.00, 0.50, 0.00],
	Weather.THUNDERSTORM: [1.00, 0.95, 0.95, 1.00, 0.00, 0.38, 1.00, 0.85, 0.00],
	Weather.SNOW:         [0.90, 0.60, 0.30, 0.00, 0.80, 0.45, 0.00, 0.25, 0.00],
}

# What can follow what when auto_weather is on (repeats = more likely).
const AUTO_NEXT: Dictionary = {
	Weather.CLEAR:         [Weather.PARTLY_CLOUDY, Weather.PARTLY_CLOUDY, Weather.OVERCAST, Weather.FOG],
	Weather.PARTLY_CLOUDY: [Weather.CLEAR, Weather.CLEAR, Weather.OVERCAST, Weather.LIGHT_RAIN],
	Weather.OVERCAST:      [Weather.PARTLY_CLOUDY, Weather.LIGHT_RAIN, Weather.LIGHT_RAIN, Weather.RAIN, Weather.FOG],
	Weather.FOG:           [Weather.CLEAR, Weather.PARTLY_CLOUDY, Weather.OVERCAST],
	Weather.LIGHT_RAIN:    [Weather.OVERCAST, Weather.RAIN, Weather.PARTLY_CLOUDY, Weather.PARTLY_CLOUDY],
	Weather.RAIN:          [Weather.LIGHT_RAIN, Weather.OVERCAST, Weather.THUNDERSTORM],
	Weather.THUNDERSTORM:  [Weather.RAIN, Weather.RAIN, Weather.LIGHT_RAIN],
	Weather.SNOW:          [Weather.OVERCAST, Weather.PARTLY_CLOUDY],
}

const ZENITH_KEYS: Array = [
	[-0.30, Color(0.005, 0.010, 0.030)],
	[-0.12, Color(0.015, 0.030, 0.090)],
	[-0.04, Color(0.080, 0.100, 0.260)],
	[0.02, Color(0.170, 0.240, 0.500)],
	[0.10, Color(0.180, 0.360, 0.720)],
	[0.30, Color(0.150, 0.380, 0.800)],
	[0.70, Color(0.120, 0.330, 0.780)],
]
const HORIZON_KEYS: Array = [
	[-0.30, Color(0.020, 0.030, 0.070)],
	[-0.12, Color(0.050, 0.060, 0.130)],
	[-0.04, Color(0.300, 0.200, 0.300)],
	[0.02, Color(1.000, 0.520, 0.250)],
	[0.10, Color(0.950, 0.720, 0.550)],
	[0.30, Color(0.700, 0.820, 0.950)],
	[0.70, Color(0.620, 0.780, 0.960)],
]
const AMBIENT_KEYS: Array = [
	[-0.30, Color(0.070, 0.090, 0.170)],
	[-0.12, Color(0.090, 0.110, 0.220)],
	[-0.04, Color(0.280, 0.240, 0.320)],
	[0.02, Color(0.450, 0.340, 0.300)],
	[0.10, Color(0.550, 0.540, 0.560)],
	[0.30, Color(0.620, 0.660, 0.720)],
	[0.70, Color(0.640, 0.680, 0.760)],
]

# Index = GraphicsSettings.WeatherQuality (Low, Medium, High, Ultra).
const QUALITY_TIERS: Array = [
	{"octaves": 2, "cloud_light": false, "cirrus": false, "milky": false, "bolt": false,
		"rain": 500, "snow": 400, "turbulence": false, "radiance": Sky.RADIANCE_SIZE_32, "hz": 10.0},
	{"octaves": 3, "cloud_light": true, "cirrus": true, "milky": false, "bolt": true,
		"rain": 1100, "snow": 700, "turbulence": false, "radiance": Sky.RADIANCE_SIZE_64, "hz": 15.0},
	{"octaves": 4, "cloud_light": true, "cirrus": true, "milky": true, "bolt": true,
		"rain": 2200, "snow": 1400, "turbulence": true, "radiance": Sky.RADIANCE_SIZE_128, "hz": 20.0},
	{"octaves": 5, "cloud_light": true, "cirrus": true, "milky": true, "bolt": true,
		"rain": 3600, "snow": 2200, "turbulence": true, "radiance": Sky.RADIANCE_SIZE_256, "hz": 30.0},
]

const RAIN_RADIUS := 13.0
const RAIN_HEIGHT := 9.0
const RAIN_LIFETIME := 0.95
const SNOW_RADIUS := 12.0
const SNOW_HEIGHT := 6.0
const SNOW_LIFETIME := 7.5

@export_group("References (auto-detected if empty)")
@export var world_environment: WorldEnvironment
@export var sun: DirectionalLight3D

@export_group("Time of day")
@export_range(0.0, 24.0, 0.01) var time_of_day: float = 15.5
## Real minutes for one full 24h cycle. 0 freezes time.
@export var day_length_minutes: float = 0.0
## Turns the sun's path around the vertical axis (where it rises/sets).
@export_range(-180.0, 180.0, 1.0) var sun_yaw_degrees: float = 30.0
## 0 = sun passes straight overhead at noon, higher = lower sun at noon.
@export_range(0.0, 70.0, 1.0) var sun_tilt_degrees: float = 35.0
## Angle between sun and moon. 180 = full moon, 0 = new moon.
@export_range(0.0, 360.0, 1.0) var moon_elongation_degrees: float = 165.0
@export var sun_energy: float = 1.5
@export var moon_energy: float = 0.25

@export_group("Weather")
@export var weather: Weather = Weather.CLEAR:
	set(value):
		set_weather(value)
	get:
		return _preset
@export var transition_seconds: float = 12.0
@export var auto_weather: bool = false
@export var auto_weather_min_minutes: float = 2.0
@export var auto_weather_max_minutes: float = 6.0
@export_range(0.0, 360.0, 1.0) var wind_heading_degrees: float = 40.0
@export var cloud_speed: float = 1.0

@export_group("Quality fallback")
## Used only when there is no GraphicsSettings autoload (0 Low .. 3 Ultra).
@export_range(0, 3) var default_quality: int = 2

@export_group("Audio (optional)")
@export var rain_loop: AudioStream
@export var thunder_sounds: Array[AudioStream] = []
@export var audio_bus: StringName = &"Master"
@export_range(0.0, 1.0) var rain_volume: float = 0.8

@export_group("Debug")
@export var debug_keys: bool = true

var _ready_done := false
var _dir := ""
var _gs = null                       # GraphicsSettings autoload (looked up dynamically)
var _env: Environment
var _sky: Sky
var _sky_mat: ShaderMaterial

var _preset: int = Weather.CLEAR
var _cur := PackedFloat32Array()
var _tgt := PackedFloat32Array()
var _tau := 4.0

var _quality := 2
var _tier: Dictionary = {}
var _tick_interval := 0.05
var _tick_timer := 0.0
var _flash_scale := 1.0

var _sun_dir := Vector3.UP
var _moon_dir := Vector3.DOWN
var _light_dir := Vector3.UP
var _moon_lit := 1.0
var _star_basis := Basis()
var _base_light_energy := 1.0
var _amb_energy := 1.0
var _precip_tint := Color(0.8, 0.85, 0.95)
var _snow_tint := Color(0.95, 0.97, 1.0)

var _cloud_offset := Vector2.ZERO
var _cirrus_offset := Vector2.ZERO
var _star_time := 0.0

var _wet := 0.0
var _wet_applied := -1.0
var _auto_timer := 0.0

# lightning
var _flash := 0.0
var _flash_applied := 0.0
var _strike_active := false
var _strike_near := false
var _strike_time := 0.0
var _strike_strength := 1.0
var _strike_pulses: Array[Vector2] = []
var _next_strike := 6.0
var _thunder_queue: Array[Dictionary] = []

# precipitation
var _rain: GPUParticles3D
var _snow: GPUParticles3D
var _rain_pm: ParticleProcessMaterial
var _snow_pm: ParticleProcessMaterial
var _rain_mat: ShaderMaterial
var _snow_mat: ShaderMaterial
var _last_wind := -1.0
var _last_cam_pos := Vector3.ZERO
var _has_cam := false
var _cam_vel := Vector3.ZERO

# audio
var _rain_player: AudioStreamPlayer
var _thunder_player: AudioStreamPlayer

static var _noise_texture: ImageTexture


func _init() -> void:
	_cur.resize(PARAM_COUNT)
	_tgt.resize(PARAM_COUNT)
	var arr: Array = PRESETS[Weather.CLEAR]
	for i in PARAM_COUNT:
		_cur[i] = arr[i]
		_tgt[i] = arr[i]


func _ready() -> void:
	add_to_group("weather_system")
	_dir = (get_script() as Script).resource_path.get_base_dir()
	_ensure_globals()
	_find_nodes()
	if world_environment == null or world_environment.environment == null:
		push_warning("WeatherSystem: no WorldEnvironment with an Environment found, weather disabled.")
		set_process(false)
		set_process_unhandled_input(false)
		return
	_env = world_environment.environment
	_build_sky()
	_build_precipitation()
	_build_audio()

	_gs = get_node_or_null("/root/GraphicsSettings")
	if _gs != null and _gs.has_signal("settings_applied"):
		_gs.settings_applied.connect(_on_graphics_settings_applied)

	_tau = maxf(transition_seconds, 0.01) / 3.0
	_read_quality()
	_apply_quality()
	_ready_done = true
	snap_to_target()
	_auto_timer = randf_range(auto_weather_min_minutes, auto_weather_max_minutes) * 60.0
	_next_strike = randf_range(2.0, 6.0)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

func set_weather(preset: int, transition: float = -1.0) -> void:
	preset = clampi(preset, 0, Weather.size() - 1)
	var changed: bool = preset != _preset
	_preset = preset
	var arr: Array = PRESETS[preset]
	for i in PARAM_COUNT:
		_tgt[i] = arr[i]
	var t: float = transition if transition >= 0.0 else transition_seconds
	_tau = maxf(t, 0.01) / 3.0
	if _ready_done and changed:
		weather_changed.emit(preset)


## Jump straight to the current target weather (no blending).
func snap_to_target() -> void:
	for i in PARAM_COUNT:
		_cur[i] = _tgt[i]
	_wet = clampf(_eff_rain() * 0.9 + _eff_snow() * 0.4, 0.0, 1.0)
	_update_environment()
	_update_precip_params(true)
	if _rain != null:
		_rain.emitting = _eff_rain() > 0.02
		_snow.emitting = _eff_snow() > 0.02
		_rain.restart()
		_snow.restart()


## distance: 0 = overhead (bright, loud, bolt visible), 1 = far away (dim flicker, late rumble).
func force_lightning(distance: float = 0.2) -> void:
	distance = clampf(distance, 0.0, 1.0)
	_strike_active = true
	_strike_time = 0.0
	_strike_strength = lerpf(1.0, 0.35, distance)
	_strike_near = distance < 0.7
	_strike_pulses.clear()
	_strike_pulses.append(Vector2(0.0, 1.0))
	_strike_pulses.append(Vector2(randf_range(0.07, 0.13), randf_range(0.3, 0.6)))
	_strike_pulses.append(Vector2(randf_range(0.18, 0.30), randf_range(0.7, 1.0)))
	if randf() < 0.5:
		_strike_pulses.append(Vector2(randf_range(0.34, 0.45), randf_range(0.3, 0.6)))
	_sky_mat.set_shader_parameter(&"bolt_azimuth", randf_range(-PI, PI))
	_sky_mat.set_shader_parameter(&"bolt_seed", randf() * 50.0)
	_thunder_queue.append({"t": lerpf(0.4, 6.0, distance), "i": _strike_strength, "d": distance})


func get_weather_name() -> String:
	return WEATHER_NAMES[_preset]


func get_wetness() -> float:
	return _wet


func is_night() -> bool:
	return _sun_dir.y < -0.05


# ---------------------------------------------------------------------------
# Setup
# ---------------------------------------------------------------------------

func _ensure_globals() -> void:
	if not RenderingServer.global_shader_parameter_get_list().has(&"weather_wetness"):
		RenderingServer.global_shader_parameter_add(&"weather_wetness", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)


func _find_nodes() -> void:
	if world_environment == null:
		world_environment = get_parent() as WorldEnvironment
	if world_environment == null:
		for n: Node in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			world_environment = n as WorldEnvironment
			break
	if sun == null and world_environment != null:
		for n: Node in world_environment.find_children("*", "DirectionalLight3D", true, false):
			sun = n as DirectionalLight3D
			break
	if sun == null:
		for n: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
			sun = n as DirectionalLight3D
			break


func _build_sky() -> void:
	var shader := load(_dir.path_join("sky_weather.gdshader")) as Shader
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = shader
	_sky_mat.set_shader_parameter(&"cloud_noise", _get_noise_texture())
	_sky = Sky.new()
	_sky.sky_material = _sky_mat
	_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_env.sky = _sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.fog_enabled = true
	_env.fog_sky_affect = 0.0          # the sky shader blends into the fog itself
	_env.fog_aerial_perspective = 0.0
	_env.fog_light_energy = 1.0


## Seamless noise, rank-normalised so every grey level is equally common. That makes the
## cloud coverage slider behave predictably. Built once and cached for the whole session.
func _get_noise_texture() -> ImageTexture:
	if _noise_texture != null:
		return _noise_texture
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.015
	noise.seed = 1337
	var img: Image = noise.get_seamless_image(256, 256)
	img.convert(Image.FORMAT_L8)
	var data: PackedByteArray = img.get_data()
	var hist := PackedInt32Array()
	hist.resize(256)
	for i in data.size():
		hist[data[i]] += 1
	var lut := PackedByteArray()
	lut.resize(256)
	var cum := 0
	var total := float(data.size())
	for v in 256:
		lut[v] = int(255.0 * (float(cum) + float(hist[v]) * 0.5) / total)
		cum += hist[v]
	for i in data.size():
		data[i] = lut[data[i]]
	var out := Image.create_from_data(256, 256, false, Image.FORMAT_L8, data)
	out.generate_mipmaps()
	_noise_texture = ImageTexture.create_from_image(out)
	return _noise_texture


func _fade_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.08, 0.85, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var tex := GradientTexture1D.new()
	tex.gradient = g
	tex.width = 16
	return tex


func _make_particles(pm: ParticleProcessMaterial, mat: ShaderMaterial, lifetime: float, aabb: AABB) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.top_level = true
	p.local_coords = false
	p.lifetime = lifetime
	p.explosiveness = 0.0
	p.randomness = 0.0
	p.visibility_aabb = aabb
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	p.draw_pass_1 = quad
	p.emitting = false
	add_child(p)
	return p


func _build_precipitation() -> void:
	var shader := load(_dir.path_join("precip_particles.gdshader")) as Shader

	# ---- rain ----
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = shader
	_rain_mat.set_shader_parameter(&"snow", 0.0)
	_rain_mat.set_shader_parameter(&"size", Vector2(0.018, 0.55))
	_rain_mat.set_shader_parameter(&"opacity", 0.35)
	_rain_pm = ParticleProcessMaterial.new()
	_rain_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_rain_pm.emission_box_extents = Vector3(RAIN_RADIUS, 0.5, RAIN_RADIUS)
	_rain_pm.direction = Vector3.DOWN
	_rain_pm.spread = 0.0
	_rain_pm.gravity = Vector3.ZERO
	_rain_pm.initial_velocity_min = 16.0
	_rain_pm.initial_velocity_max = 18.0
	_rain_pm.scale_min = 0.7
	_rain_pm.scale_max = 1.3
	_rain_pm.color_ramp = _fade_ramp()
	_rain = _make_particles(_rain_pm, _rain_mat, RAIN_LIFETIME,
		AABB(Vector3(-20, -26, -20), Vector3(40, 34, 40)))
		
	_snow_mat = ShaderMaterial.new()
	_snow_mat.shader = shader
	_snow_mat.set_shader_parameter(&"snow", 1.0)
	_snow_mat.set_shader_parameter(&"size", Vector2(0.07, 0.07))
	_snow_mat.set_shader_parameter(&"opacity", 0.85)
	_snow_pm = ParticleProcessMaterial.new()
	_snow_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_snow_pm.emission_box_extents = Vector3(SNOW_RADIUS, 0.5, SNOW_RADIUS)
	_snow_pm.direction = Vector3.DOWN
	_snow_pm.spread = 12.0
	_snow_pm.gravity = Vector3.ZERO
	_snow_pm.initial_velocity_min = 1.3
	_snow_pm.initial_velocity_max = 2.1
	_snow_pm.scale_min = 0.5
	_snow_pm.scale_max = 1.4
	_snow_pm.turbulence_noise_strength = 0.7
	_snow_pm.turbulence_noise_scale = 4.0
	_snow_pm.color_ramp = _fade_ramp()
	_snow = _make_particles(_snow_pm, _snow_mat, SNOW_LIFETIME,
		AABB(Vector3(-18, -18, -18), Vector3(36, 28, 36)))


func _build_audio() -> void:
	if rain_loop != null:
		_rain_player = AudioStreamPlayer.new()
		_rain_player.stream = rain_loop
		_rain_player.bus = audio_bus
		_rain_player.volume_db = -60.0
		add_child(_rain_player)
		_rain_player.finished.connect(func() -> void:
			if _eff_rain() > 0.02:
				_rain_player.play()
		)
	if not thunder_sounds.is_empty():
		_thunder_player = AudioStreamPlayer.new()
		_thunder_player.bus = audio_bus
		add_child(_thunder_player)


# ---------------------------------------------------------------------------
# Quality
# ---------------------------------------------------------------------------

func _read_quality() -> void:
	_quality = default_quality
	_flash_scale = 1.0
	if _gs != null:
		var q = _gs.get("weather_quality")
		if q != null:
			_quality = int(q)
		var f = _gs.get("lightning_flashes_enabled")
		if f != null:
			_flash_scale = 1.0 if bool(f) else 0.0
	_quality = clampi(_quality, 0, QUALITY_TIERS.size() - 1)


func _apply_quality() -> void:
	_tier = QUALITY_TIERS[_quality]
	_tick_interval = 1.0 / float(_tier["hz"])
	_sky.radiance_size = int(_tier["radiance"]) as Sky.RadianceSize
	_sky_mat.set_shader_parameter(&"cloud_octaves", int(_tier["octaves"]))
	_sky_mat.set_shader_parameter(&"cloud_lighting", bool(_tier["cloud_light"]))
	_sky_mat.set_shader_parameter(&"cirrus_enabled", bool(_tier["cirrus"]))
	_sky_mat.set_shader_parameter(&"milky_way_enabled", bool(_tier["milky"]))
	_sky_mat.set_shader_parameter(&"bolt_enabled", bool(_tier["bolt"]))
	var rain_n: int = int(_tier["rain"])
	if _rain.amount != rain_n:
		_rain.amount = rain_n
	var snow_n: int = int(_tier["snow"])
	if _snow.amount != snow_n:
		_snow.amount = snow_n
	_snow_pm.turbulence_enabled = bool(_tier["turbulence"])


func _on_graphics_settings_applied() -> void:
	if not _ready_done:
		return
	_read_quality()
	_apply_quality()
	_update_environment()


# ---------------------------------------------------------------------------
# Per-frame
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _ready_done:
		return
	delta = minf(delta, 0.25)
	_advance_time(delta)
	_blend_weather(delta)
	_advance_clouds(delta)
	_update_auto_weather(delta)
	_update_lightning(delta)
	_update_wetness(delta)
	_update_precipitation_follow(delta)
	_update_audio()

	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = _tick_interval
		_update_environment()
	if _flash > 0.0005 or _flash_applied > 0.0005:
		_apply_flash()


func _unhandled_input(event: InputEvent) -> void:
	if not debug_keys or not OS.is_debug_build():
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_KP_1: set_weather(Weather.CLEAR)
		KEY_KP_2: set_weather(Weather.PARTLY_CLOUDY)
		KEY_KP_3: set_weather(Weather.OVERCAST)
		KEY_KP_4: set_weather(Weather.FOG)
		KEY_KP_5: set_weather(Weather.LIGHT_RAIN)
		KEY_KP_6: set_weather(Weather.RAIN)
		KEY_KP_7: set_weather(Weather.THUNDERSTORM)
		KEY_KP_8: set_weather(Weather.SNOW)
		KEY_KP_ADD: time_of_day = fposmod(time_of_day + 1.0, 24.0)
		KEY_KP_SUBTRACT: time_of_day = fposmod(time_of_day - 1.0, 24.0)
		KEY_KP_MULTIPLY: force_lightning(0.15)


func _advance_time(delta: float) -> void:
	if day_length_minutes > 0.0:
		time_of_day = fposmod(time_of_day + delta * 24.0 / (day_length_minutes * 60.0), 24.0)


func _blend_weather(delta: float) -> void:
	var k: float = 1.0 - exp(-delta / _tau)
	for i in PARAM_COUNT:
		var v: float = _cur[i]
		var t: float = _tgt[i]
		_cur[i] = t if absf(t - v) < 0.0005 else lerpf(v, t, k)


func _advance_clouds(delta: float) -> void:
	var rad: float = deg_to_rad(wind_heading_degrees)
	var dir := Vector2(sin(rad), cos(rad))
	var speed: float = (0.004 + 0.03 * _cur[P_WIND]) * cloud_speed
	# Wrapping at 1.0 is seamless because the noise texture repeats every 1.0.
	_cloud_offset += dir * speed * delta
	_cloud_offset = Vector2(fposmod(_cloud_offset.x, 1.0), fposmod(_cloud_offset.y, 1.0))
	_cirrus_offset += dir.rotated(0.5) * speed * 0.45 * delta
	_cirrus_offset = Vector2(fposmod(_cirrus_offset.x, 1.0), fposmod(_cirrus_offset.y, 1.0))
	_star_time = fmod(_star_time + delta, 3600.0)


func _update_auto_weather(delta: float) -> void:
	if not auto_weather:
		return
	_auto_timer -= delta
	if _auto_timer > 0.0:
		return
	_auto_timer = randf_range(auto_weather_min_minutes, auto_weather_max_minutes) * 60.0
	var options: Array = AUTO_NEXT[_preset]
	set_weather(options[randi() % options.size()])


# Rain / snow / storm only start once the clouds have mostly built up.
func _eff_rain() -> float:
	return _cur[P_RAIN] * smoothstep(0.5, 0.85, _cur[P_COVER])


func _eff_snow() -> float:
	return _cur[P_SNOW] * smoothstep(0.5, 0.85, _cur[P_COVER])


func _eff_storm() -> float:
	return _cur[P_STORM] * smoothstep(0.6, 0.95, _cur[P_COVER])


func _update_wetness(delta: float) -> void:
	var rain: float = _eff_rain()
	var snow: float = _eff_snow()
	if rain > 0.05:
		_wet = minf(_wet + delta * 0.045 * rain, 1.0)       # ~22 s of heavy rain to soak
	elif snow > 0.05:
		_wet = move_toward(_wet, 0.45, delta * 0.01)
	else:
		_wet = maxf(_wet - delta * 0.008, 0.0)              # ~2 min to dry
	if absf(_wet - _wet_applied) > 0.002:
		_wet_applied = _wet
		RenderingServer.global_shader_parameter_set(&"weather_wetness", _wet)


# ---------------------------------------------------------------------------
# Lightning + thunder
# ---------------------------------------------------------------------------

func _update_lightning(delta: float) -> void:
	var storm: float = _eff_storm()
	if storm > 0.3 and not _strike_active:
		_next_strike -= delta
		if _next_strike <= 0.0:
			force_lightning(randf())
			_next_strike = randf_range(3.0, 11.0) / maxf(storm, 0.3)

	_flash = 0.0
	if _strike_active:
		_strike_time += delta
		var last_start := 0.0
		for p in _strike_pulses:
			last_start = maxf(last_start, p.x)
			var dt: float = _strike_time - p.x
			if dt >= 0.0:
				_flash = maxf(_flash, p.y * exp(-dt * 11.0))
		_flash *= _strike_strength
		if _strike_time > last_start + 0.7:
			_strike_active = false

	var i := _thunder_queue.size() - 1
	while i >= 0:
		var th: Dictionary = _thunder_queue[i]
		th["t"] = float(th["t"]) - delta
		if float(th["t"]) <= 0.0:
			_on_thunder(float(th["i"]), float(th["d"]))
			_thunder_queue.remove_at(i)
		i -= 1


func _on_thunder(intensity: float, distance: float) -> void:
	thunder_struck.emit(intensity, distance)
	if _thunder_player != null and not thunder_sounds.is_empty():
		_thunder_player.stream = thunder_sounds[randi() % thunder_sounds.size()]
		_thunder_player.volume_db = linear_to_db(clampf(intensity, 0.05, 1.0))
		_thunder_player.play()


# ---------------------------------------------------------------------------
# Precipitation + audio
# ---------------------------------------------------------------------------

func _update_precipitation_follow(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var pos: Vector3 = cam.global_position
	if _has_cam:
		var moved: Vector3 = pos - _last_cam_pos
		if moved.length() > 40.0:
			_cam_vel = Vector3.ZERO                          # teleport / respawn
		else:
			_cam_vel = _cam_vel.lerp(moved / maxf(delta, 0.0001), 1.0 - exp(-delta * 6.0))
	_last_cam_pos = pos
	_has_cam = true
	# Spawn the box a little ahead of a fast camera so there is always rain in front of the car.
	var lead := Vector3(_cam_vel.x, 0.0, _cam_vel.z) * 0.4
	lead = lead.limit_length(RAIN_RADIUS)
	_rain.global_position = pos + lead + Vector3(0.0, RAIN_HEIGHT, 0.0)
	_snow.global_position = pos + lead + Vector3(0.0, SNOW_HEIGHT, 0.0)


func _update_precip_params(force: bool = false) -> void:
	var wind: float = _cur[P_WIND]
	if force or absf(wind - _last_wind) > 0.01:
		_last_wind = wind
		var rad: float = deg_to_rad(wind_heading_degrees)
		var wdir := Vector2(sin(rad), cos(rad))
		var side: float = wind * 7.0
		var v := Vector3(wdir.x * side, -17.0, wdir.y * side)
		var speed: float = v.length()
		var dir: Vector3 = v / speed
		_rain_pm.direction = dir
		_rain_pm.initial_velocity_min = speed * 0.92
		_rain_pm.initial_velocity_max = speed * 1.08
		_rain_mat.set_shader_parameter(&"fall_dir", dir)
		_snow_pm.gravity = Vector3(wdir.x * wind * 1.2, 0.0, wdir.y * wind * 1.2)

	var rain: float = _eff_rain()
	var snow: float = _eff_snow()
	var rain_on: bool = rain > 0.02
	var snow_on: bool = snow > 0.02
	if _rain.emitting != rain_on:
		_rain.emitting = rain_on
	if _snow.emitting != snow_on:
		_snow.emitting = snow_on
	_rain.amount_ratio = clampf(rain, 0.05, 1.0)
	_snow.amount_ratio = clampf(snow, 0.05, 1.0)
	_rain_mat.set_shader_parameter(&"opacity", lerpf(0.22, 0.45, rain))


func _update_audio() -> void:
	if _rain_player == null:
		return
	var r: float = _eff_rain()
	if r > 0.02:
		_rain_player.volume_db = linear_to_db(maxf(r * rain_volume, 0.0001))
		if not _rain_player.playing:
			_rain_player.play()
	elif _rain_player.playing:
		_rain_player.stop()


# ---------------------------------------------------------------------------
# Sun, moon, colours, fog (runs at the quality's tick rate)
# ---------------------------------------------------------------------------

func _compute_sun_moon() -> void:
	var h: float = (time_of_day - 12.0) / 24.0 * TAU
	var base := Basis(Vector3.UP, deg_to_rad(sun_yaw_degrees)) * Basis(Vector3.RIGHT, deg_to_rad(sun_tilt_degrees))
	var rot: Basis = base * Basis(Vector3.BACK, -h)
	_sun_dir = (rot * Vector3.UP).normalized()
	var orbit_axis: Vector3 = (base * Vector3.BACK).normalized()
	var moon_axis: Vector3 = orbit_axis.rotated(Vector3.UP, deg_to_rad(8.0)).normalized()
	_moon_dir = _sun_dir.rotated(moon_axis, deg_to_rad(moon_elongation_degrees)).normalized()
	_moon_lit = 0.5 * (1.0 - _sun_dir.dot(_moon_dir))
	_star_basis = rot.inverse()


func _scale(c: Color, f: float) -> Color:
	return Color(c.r * f, c.g * f, c.b * f, 1.0)


func _sample_keys(keys: Array, x: float) -> Color:
	var first: Array = keys[0]
	if x <= float(first[0]):
		return first[1]
	for i in range(1, keys.size()):
		var b: Array = keys[i]
		if x <= float(b[0]):
			var a: Array = keys[i - 1]
			var t: float = (x - float(a[0])) / (float(b[0]) - float(a[0]))
			return (a[1] as Color).lerp(b[1] as Color, t)
	var last: Array = keys[keys.size() - 1]
	return last[1]


func _update_environment() -> void:
	_compute_sun_moon()
	_update_precip_params()

	var s: float = _sun_dir.y
	var cover: float = _cur[P_COVER]
	var thick: float = _cur[P_THICK]
	var dark: float = _cur[P_DARK]
	var fog: float = _cur[P_FOG]
	var rain: float = _eff_rain()
	var snow: float = _eff_snow()
	var overcast: float = smoothstep(0.35, 0.95, cover) * (0.5 + 0.5 * thick)
	var daylight: float = smoothstep(-0.12, 0.30, s)

	# ---- sky colours: time of day first, then greyed and darkened by cloud / storm ----
	var zen: Color = _sample_keys(ZENITH_KEYS, s)
	var hor: Color = _sample_keys(HORIZON_KEYS, s)
	var amb: Color = _sample_keys(AMBIENT_KEYS, s)
	var zl: float = zen.get_luminance()
	var hl: float = hor.get_luminance()
	var al: float = amb.get_luminance()
	zen = zen.lerp(_scale(Color(zl, zl, zl * 1.05), 1.5), overcast * 0.9)
	hor = hor.lerp(_scale(Color(hl, hl, hl), 1.15), overcast * 0.9)
	zen = _scale(zen, 1.0 - 0.52 * dark)
	hor = _scale(hor, 1.0 - 0.52 * dark)
	amb = amb.lerp(Color(al, al, al), overcast * 0.8)
	amb = _scale(amb, (1.0 + 0.1 * overcast + 0.2 * snow) * (1.0 - 0.45 * dark))

	# ---- fog ----
	var fl: float = hor.get_luminance()
	var fog_col: Color = hor.lerp(Color(fl, fl, fl), clampf(fog, 0.0, 1.0) * 0.5)
	fog_col = _scale(fog_col, 1.0 + 0.25 * fog * daylight)
	var fog_density: float = 0.0005 + 0.024 * pow(clampf(fog, 0.0, 1.0), 2.2)

	# ---- light: sun by day, moon by night, blended by strength ----
	var direct_mul: float = lerpf(1.0, 0.16, overcast) * (1.0 - 0.35 * dark)
	var sun_amt: float = smoothstep(-0.03, 0.22, s)
	var sun_e: float = sun_energy * sun_amt * direct_mul
	var moon_amt: float = smoothstep(-0.03, 0.2, _moon_dir.y)
	var moon_e: float = moon_energy * moon_amt * _moon_lit * (1.0 - 0.6 * overcast)
	var total: float = sun_e + moon_e
	if total > 0.0005:
		_light_dir = ((_sun_dir * sun_e + _moon_dir * moon_e) / total).normalized()

	var sun_col: Color = Color(1.0, 0.42, 0.18).lerp(Color(1.0, 0.95, 0.86), smoothstep(0.0, 0.32, s))
	sun_col = sun_col.lerp(Color(0.85, 0.9, 1.0), overcast * 0.6)
	var light_col: Color = sun_col
	if total > 0.0005:
		light_col = sun_col.lerp(Color(0.55, 0.65, 1.0), moon_e / total)
	_base_light_energy = total
	_amb_energy = 1.0

	# ---- cloud colours ----
	var sun_v := Vector3(sun_col.r, sun_col.g, sun_col.b)
	var lit_v: Vector3 = sun_v * (0.05 + sun_amt * 1.05) + Vector3(0.45, 0.55, 0.9) * (0.25 * moon_amt * _moon_lit)
	lit_v *= 1.0 - 0.6 * dark
	var cloud_lit := Color(lit_v.x, lit_v.y, lit_v.z)
	var cloud_shadow: Color = _scale(zen.lerp(Color.WHITE, 0.2), 0.55 * (1.0 - 0.55 * dark))

	# ---- push to the sky shader ----
	var m := _sky_mat
	m.set_shader_parameter(&"sun_dir", _sun_dir)
	m.set_shader_parameter(&"moon_dir", _moon_dir)
	m.set_shader_parameter(&"light_dir", _light_dir)
	m.set_shader_parameter(&"sun_color", sun_col)
	m.set_shader_parameter(&"zenith_color", zen)
	m.set_shader_parameter(&"horizon_color", hor)
	m.set_shader_parameter(&"fog_color", fog_col)
	m.set_shader_parameter(&"ground_color", _scale(fog_col, 0.55))
	m.set_shader_parameter(&"cloud_lit_color", cloud_lit)
	m.set_shader_parameter(&"cloud_shadow_color", cloud_shadow)
	m.set_shader_parameter(&"sun_visibility", smoothstep(-0.05, 0.05, s) * (1.0 - overcast * 0.8) * (1.0 - fog * 0.7))
	m.set_shader_parameter(&"night_amount", 1.0 - smoothstep(-0.20, 0.0, s))
	m.set_shader_parameter(&"sky_fog", smoothstep(0.25, 0.9, fog))
	m.set_shader_parameter(&"cloud_cover", cover)
	m.set_shader_parameter(&"cloud_thickness", thick)
	m.set_shader_parameter(&"cloud_darkness", dark)
	m.set_shader_parameter(&"cirrus_amount", _cur[P_CIRRUS] * (1.0 - overcast))
	m.set_shader_parameter(&"cloud_offset", _cloud_offset)
	m.set_shader_parameter(&"cirrus_offset", _cirrus_offset)
	m.set_shader_parameter(&"star_matrix", _star_basis)
	m.set_shader_parameter(&"star_time", _star_time)

	# ---- environment ----
	_env.ambient_light_color = amb
	_env.fog_light_color = fog_col
	_env.fog_density = fog_density
	_env.fog_sun_scatter = (1.0 - overcast) * daylight * 0.12

	# ---- sun light node ----
	if sun != null:
		var up: Vector3 = Vector3.UP if absf(_light_dir.y) < 0.995 else Vector3.RIGHT
		sun.global_basis = Basis.looking_at(-_light_dir, up)
		sun.light_color = light_col

	# ---- precipitation tint follows the light ----
	var pt: float = 0.16 + 0.84 * daylight
	_precip_tint = Color(0.78 * pt, 0.84 * pt, 0.95 * pt)
	_snow_tint = Color(0.95 * pt, 0.97 * pt, 1.0 * pt)
	_apply_flash()


# Cheap, runs every frame while lightning is active (and once per tick otherwise).
func _apply_flash() -> void:
	var f: float = _flash * _flash_scale
	_flash_applied = _flash
	_sky_mat.set_shader_parameter(&"flash", minf(f, 2.0))
	_sky_mat.set_shader_parameter(&"bolt", clampf(f * 1.4, 0.0, 1.0) if _strike_near else 0.0)
	if sun != null:
		sun.light_energy = _base_light_energy + f * 1.8
		sun.visible = _base_light_energy > 0.004 or f > 0.01
	_env.ambient_light_energy = _amb_energy + f * 1.2
	var boost: float = f * 0.7
	_rain_mat.set_shader_parameter(&"tint",
		Color(minf(_precip_tint.r + boost, 1.0), minf(_precip_tint.g + boost, 1.0), minf(_precip_tint.b + boost, 1.0)))
	_snow_mat.set_shader_parameter(&"tint",
		Color(minf(_snow_tint.r + boost, 1.0), minf(_snow_tint.g + boost, 1.0), minf(_snow_tint.b + boost, 1.0)))
