extends Node

signal settings_applied

const SAVE_PATH := "user://graphics_settings.cfg"

enum QualityPreset { LOW, MEDIUM, HIGH, ULTRA, CUSTOM }
enum ShadowQuality { OFF, LOW, MEDIUM, HIGH }
enum AAMode { OFF, FXAA, MSAA_2X, MSAA_4X, MSAA_8X, TAA }
enum WindowMode { WINDOWED, BORDERLESS, FULLSCREEN }
enum WeatherQuality { LOW, MEDIUM, HIGH, ULTRA } # WEATHER

var quality_preset: int = QualityPreset.HIGH
var window_mode: int = WindowMode.FULLSCREEN
var vsync_enabled: bool = true
var max_fps: int = 60
var resolution_scale: float = 1.0

var anti_aliasing: int = AAMode.FXAA
var shadow_quality: int = ShadowQuality.MEDIUM
var shadow_distance: float = 100.0
var view_distance: float = 500.0
var reflections_enabled: bool = true
var ssao_enabled: bool = true
var bloom_enabled: bool = true
var motion_blur_enabled: bool = false
var motion_blur_amount: float = 0.3
var fov: float = 75.0
var brightness: float = 1.0
var motion_blur_speed_scale: float = 1.0
var weather_quality: int = WeatherQuality.HIGH # WEATHER: clouds, rain/snow amount, stars, lightning bolts
var lightning_flashes_enabled: bool = true # WEATHER: off = no screen flashes (thunder sound still plays)

var last_hardware_report: String = ""

const PRESETS := {
	QualityPreset.LOW:    {"resolution_scale": 0.5, "aa": AAMode.OFF,   "shadow": ShadowQuality.OFF,    "shadow_dist": 40.0,  "view_dist": 200.0, "ssao": false, "bloom": false, "reflections": false, "weather": WeatherQuality.LOW},
	QualityPreset.MEDIUM: {"resolution_scale": 0.75,"aa": AAMode.FXAA,  "shadow": ShadowQuality.LOW,    "shadow_dist": 70.0,  "view_dist": 350.0, "ssao": false, "bloom": true,  "reflections": false, "weather": WeatherQuality.MEDIUM},
	QualityPreset.HIGH:   {"resolution_scale": 1.0, "aa": AAMode.FXAA,  "shadow": ShadowQuality.MEDIUM, "shadow_dist": 100.0, "view_dist": 500.0, "ssao": true,  "bloom": true,  "reflections": true, "weather": WeatherQuality.HIGH},
	QualityPreset.ULTRA:  {"resolution_scale": 1.0, "aa": AAMode.MSAA_4X,"shadow": ShadowQuality.HIGH,  "shadow_dist": 150.0, "view_dist": 800.0, "ssao": true,  "bloom": true,  "reflections": true, "weather": WeatherQuality.ULTRA},
}

var _world_environment: WorldEnvironment = null
var _camera: Camera3D = null

func _ready() -> void:
	_ensure_shader_globals()
	var first_launch: bool = not FileAccess.file_exists(SAVE_PATH)
	load_settings()
	if first_launch:
		apply_quality_preset(detect_recommended_preset())
		save_settings()
		print("GraphicsSettings (first launch): ", last_hardware_report)
	else:
		apply_all()
	get_tree().node_added.connect(_on_node_added)

func register_scene_nodes(world_environment: WorldEnvironment, camera: Camera3D = null) -> void:
	_world_environment = world_environment
	_camera = camera
	apply_all()

func apply_auto_preset() -> void:
	apply_quality_preset(detect_recommended_preset())
	save_settings()

func get_hardware_report() -> String:
	if last_hardware_report == "":
		detect_recommended_preset()
	return last_hardware_report

func detect_recommended_preset() -> int:
	var mobile: bool = OS.has_feature("mobile")
	var ram_gb: float = _get_ram_gb()
	var cores: int = OS.get_processor_count()
	var gpu: String = RenderingServer.get_video_adapter_name()
	
	var tier: int
	if ram_gb < 0.0:
		tier = QualityPreset.MEDIUM if mobile else QualityPreset.HIGH
	elif ram_gb < 2.8:
		tier = QualityPreset.LOW
	elif ram_gb < 5.3:
		tier = QualityPreset.MEDIUM
	elif ram_gb < 9.0:
		tier = QualityPreset.HIGH
	else:
		tier = QualityPreset.ULTRA
	
	var notes: String = ""
	if mobile and cores < 6 and tier > QualityPreset.LOW:
		tier -= 1
		notes += " (few CPU cores: one step down)"
	var cap: int = _gpu_tier_cap(gpu)
	if tier > cap:
		tier = cap
		notes += " (limited by GPU)"

	last_hardware_report = "RAM %s, %d cores, GPU '%s' -> %s%s" % [
		("%.1f GB" % ram_gb) if ram_gb >= 0.0 else "unknown", cores, gpu,
		QualityPreset.keys()[tier], notes]
	return tier

func _get_ram_gb() -> float:
	var info: Dictionary = OS.get_memory_info()
	if info.has("physical") and int(info["physical"]) > 0:
		return float(info["physical"]) / 1073741824.0
	return -1.0

func _gpu_tier_cap(gpu_name: String) -> int:
	var n: String = gpu_name.to_lower()
	if n.contains("llvmpipe") or n.contains("swiftshader") or n.contains("software"):
		return QualityPreset.LOW
	if n.contains("adreno"):
		var m: RegExMatch = RegEx.create_from_string("adreno[^0-9]*(\\d+)").search(n)
		if m == null:
			return QualityPreset.HIGH
		var model: int = int(m.get_string(1))
		if model < 540:
			return QualityPreset.LOW
		if model < 640:
			return QualityPreset.MEDIUM
		if model < 730:
			return QualityPreset.HIGH
		return QualityPreset.ULTRA
	if n.contains("immortalis") or n.contains("apple"):
		return QualityPreset.ULTRA
	if n.contains("mali"):
		if n.contains("mali-t"):
			return QualityPreset.LOW
		var mm: RegExMatch = RegEx.create_from_string("g-?(\\d+)").search(n)
		if mm == null:
			return QualityPreset.MEDIUM
		var g: int = int(mm.get_string(1))
		if g >= 710:
			return QualityPreset.ULTRA
		if g >= 58:
			return QualityPreset.HIGH
		return QualityPreset.MEDIUM
	if n.contains("powervr"):
		return QualityPreset.LOW
	if n.contains("intel"):
		return QualityPreset.HIGH
	return QualityPreset.ULTRA

func apply_quality_preset(preset: int) -> void:
	quality_preset = preset
	if PRESETS.has(preset):
		var p: Dictionary = PRESETS[preset]
		resolution_scale = p["resolution_scale"]
		anti_aliasing = p["aa"]
		shadow_quality = p["shadow"]
		shadow_distance = p["shadow_dist"]
		view_distance = p["view_dist"]
		ssao_enabled = p["ssao"]
		bloom_enabled = p["bloom"]
		reflections_enabled = p["reflections"]
		weather_quality = p["weather"] # WEATHER
	apply_all()

func mark_custom() -> void:
	quality_preset = QualityPreset.CUSTOM

func supported_aa_modes() -> Array[int]:
	var modes: Array[int] = [AAMode.OFF, AAMode.FXAA, AAMode.MSAA_2X, AAMode.MSAA_4X]
	if not OS.has_feature("mobile"):
		modes.append(AAMode.MSAA_8X)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		modes.append(AAMode.TAA)
	return modes

func _sanitize() -> void:
	if not supported_aa_modes().has(anti_aliasing):
		anti_aliasing = AAMode.MSAA_4X if anti_aliasing == AAMode.MSAA_8X else AAMode.FXAA
	resolution_scale = clampf(resolution_scale, 0.3, 2.0)
	view_distance = clampf(view_distance, 100.0, 1000.0)
	fov = clampf(fov, 60.0, 110.0)
	brightness = clampf(brightness, 0.5, 1.5)
	weather_quality = clampi(weather_quality, WeatherQuality.LOW, WeatherQuality.ULTRA) # WEATHER
	max_fps = maxi(max_fps, 0)

func apply_all() -> void:
	_sanitize()
	_apply_window_settings()
	_apply_rendering_settings()
	_apply_environment_settings()
	_apply_shader_quality()
	settings_applied.emit()

func _apply_window_settings() -> void:
	if not OS.has_feature("mobile"):
		_apply_window_mode()
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	)
	Engine.max_fps = max_fps

func _apply_window_mode() -> void:
	match window_mode:
		WindowMode.WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		WindowMode.BORDERLESS:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		WindowMode.FULLSCREEN:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _apply_resolution() -> void:
	var res: float = clampf(resolution_scale, 0.3, 2.0)
	if not is_equal_approx(get_viewport().scaling_3d_scale, res):
		get_viewport().scaling_3d_scale = res

func _apply_rendering_settings() -> void:
	_apply_resolution()

	var vp: Viewport = get_viewport()
	var msaa: Viewport.MSAA = Viewport.MSAA_DISABLED
	var ssaa: Viewport.ScreenSpaceAA = Viewport.SCREEN_SPACE_AA_DISABLED
	var taa: bool = false
	match anti_aliasing:
		AAMode.FXAA:
			ssaa = Viewport.SCREEN_SPACE_AA_FXAA
		AAMode.MSAA_2X:
			msaa = Viewport.MSAA_2X
		AAMode.MSAA_4X:
			msaa = Viewport.MSAA_4X
		AAMode.MSAA_8X:
			msaa = Viewport.MSAA_8X
		AAMode.TAA:
			taa = true
	if vp.msaa_3d != msaa:
		vp.msaa_3d = msaa
	if vp.screen_space_aa != ssaa:
		vp.screen_space_aa = ssaa
	if vp.use_taa != taa:
		vp.use_taa = taa

	_apply_shadow_settings()

	if is_instance_valid(_camera):
		_camera.far = view_distance
		_camera.fov = fov

func _shadow_profile() -> Dictionary:
	var p := {
		"enabled": true,
		"atlas": 2048,
		"filter": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"distance": 100.0,
	}
	match shadow_quality:
		ShadowQuality.OFF:
			p["enabled"] = false
			p["atlas"] = 0
		ShadowQuality.LOW:
			p["atlas"] = 1024
			p["filter"] = RenderingServer.SHADOW_QUALITY_HARD
			p["mode"] = DirectionalLight3D.SHADOW_ORTHOGONAL
			p["distance"] = 60.0
		ShadowQuality.MEDIUM:
			pass
		ShadowQuality.HIGH:
			p["atlas"] = 4096
			p["filter"] = RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
			p["mode"] = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			p["distance"] = 150.0
	
	if quality_preset != QualityPreset.CUSTOM and shadow_distance > 0.0:
		p["distance"] = shadow_distance
	return p

func _apply_shadow_settings() -> void:
	var p: Dictionary = _shadow_profile()
	get_viewport().positional_shadow_atlas_size = p["atlas"]
	if p["enabled"]:
		RenderingServer.directional_shadow_atlas_set_size(p["atlas"], true)
		RenderingServer.directional_soft_shadow_filter_set_quality(p["filter"])
		RenderingServer.positional_soft_shadow_filter_set_quality(p["filter"])
	for n: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_apply_shadow_to_light(n as DirectionalLight3D, p)

func _apply_shadow_to_light(l: DirectionalLight3D, p: Dictionary) -> void:
	if not is_instance_valid(l) or l.has_meta("shadow_locked"):
		return
	l.shadow_enabled = p["enabled"]
	if p["enabled"]:
		l.directional_shadow_mode = p["mode"]
		l.directional_shadow_max_distance = p["distance"]

func _on_node_added(n: Node) -> void:
	if n is DirectionalLight3D:
		_apply_shadow_to_light.call_deferred(n as DirectionalLight3D, _shadow_profile())

func _ensure_shader_globals() -> void:
	if not RenderingServer.global_shader_parameter_get_list().has(&"shader_quality"):
		RenderingServer.global_shader_parameter_add(&"shader_quality", RenderingServer.GLOBAL_VAR_TYPE_INT, 2)
	if not RenderingServer.global_shader_parameter_get_list().has(&"weather_wetness"):
		RenderingServer.global_shader_parameter_add(&"weather_wetness", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)

func get_shader_quality() -> int:
	match quality_preset:
		QualityPreset.LOW:
			return 0
		QualityPreset.MEDIUM:
			return 1
		QualityPreset.HIGH, QualityPreset.ULTRA:
			return 2
	return 2 if reflections_enabled else 1

func _apply_shader_quality() -> void:
	RenderingServer.global_shader_parameter_set(&"shader_quality", get_shader_quality())

func _apply_environment_settings() -> void:
	if _world_environment == null or _world_environment.environment == null:
		return
	
	var env: Environment = _world_environment.environment
	env.ssao_enabled = ssao_enabled
	env.glow_enabled = bloom_enabled
	if reflections_enabled:
		env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	else:
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	
	if not env.has_meta("gs_adjust_authored"):
		env.set_meta("gs_adjust_authored", env.adjustment_enabled)
	env.adjustment_enabled = bool(env.get_meta("gs_adjust_authored")) or not is_equal_approx(brightness, 1.0)
	env.adjustment_brightness = brightness

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality_preset", quality_preset)
	cfg.set_value("graphics", "window_mode", window_mode)
	cfg.set_value("graphics", "vsync_enabled", vsync_enabled)
	cfg.set_value("graphics", "max_fps", max_fps)
	cfg.set_value("graphics", "resolution_scale", resolution_scale)
	cfg.set_value("graphics", "anti_aliasing", anti_aliasing)
	cfg.set_value("graphics", "shadow_quality", shadow_quality)
	cfg.set_value("graphics", "shadow_distance", shadow_distance)
	cfg.set_value("graphics", "view_distance", view_distance)
	cfg.set_value("graphics", "reflections_enabled", reflections_enabled)
	cfg.set_value("graphics", "ssao_enabled", ssao_enabled)
	cfg.set_value("graphics", "bloom_enabled", bloom_enabled)
	cfg.set_value("graphics", "motion_blur_enabled", motion_blur_enabled)
	cfg.set_value("graphics", "motion_blur_amount", motion_blur_amount)
	cfg.set_value("graphics", "fov", fov)
	cfg.set_value("graphics", "brightness", brightness)
	cfg.set_value("graphics", "weather_quality", weather_quality) # WEATHER
	cfg.set_value("graphics", "lightning_flashes_enabled", lightning_flashes_enabled) # WEATHER
	cfg.save(SAVE_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var g := "graphics"
	quality_preset = int(cfg.get_value(g, "quality_preset", quality_preset))
	window_mode = int(cfg.get_value(g, "window_mode", window_mode))
	vsync_enabled = bool(cfg.get_value(g, "vsync_enabled", vsync_enabled))
	max_fps = int(cfg.get_value(g, "max_fps", max_fps))
	resolution_scale = float(cfg.get_value(g, "resolution_scale", resolution_scale))
	anti_aliasing = int(cfg.get_value(g, "anti_aliasing", anti_aliasing))
	shadow_quality = int(cfg.get_value(g, "shadow_quality", shadow_quality))
	shadow_distance = float(cfg.get_value(g, "shadow_distance", shadow_distance))
	view_distance = float(cfg.get_value(g, "view_distance", view_distance))
	reflections_enabled = bool(cfg.get_value(g, "reflections_enabled", reflections_enabled))
	ssao_enabled = bool(cfg.get_value(g, "ssao_enabled", ssao_enabled))
	bloom_enabled = bool(cfg.get_value(g, "bloom_enabled", bloom_enabled))
	motion_blur_enabled = bool(cfg.get_value(g, "motion_blur_enabled", motion_blur_enabled))
	motion_blur_amount = float(cfg.get_value(g, "motion_blur_amount", motion_blur_amount))
	fov = float(cfg.get_value(g, "fov", fov))
	brightness = float(cfg.get_value(g, "brightness", brightness))
	if not cfg.has_section_key(g, "weather_quality") and PRESETS.has(quality_preset):
		weather_quality = PRESETS[quality_preset]["weather"] # WEATHER: old save file, follow the saved preset
	else:
		weather_quality = int(cfg.get_value(g, "weather_quality", weather_quality)) # WEATHER
	lightning_flashes_enabled = bool(cfg.get_value(g, "lightning_flashes_enabled", lightning_flashes_enabled)) # WEATHER
	_sanitize()

func reset_to_defaults() -> void:
	apply_quality_preset(detect_recommended_preset())
	window_mode = WindowMode.FULLSCREEN
	vsync_enabled = true
	max_fps = 60
	motion_blur_enabled = false
	motion_blur_amount = 0.3
	fov = 75.0
	brightness = 1.0
	lightning_flashes_enabled = true # WEATHER
	apply_all()
	save_settings()
