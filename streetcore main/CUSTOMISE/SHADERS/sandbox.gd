extends CanvasLayer

enum FabCorner { TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }

#@export var sun_light_path: NodePath = NodePath("../DirectionalLight3D")
@export var car_path: NodePath = NodePath("../car")
@export var pause_game_when_open: bool = true
@export_range(0.0, 24.0, 0.25) var starting_time_hours: float = 14.0
@export var fab_corner: FabCorner = FabCorner.TOP_RIGHT:
	set(value):
		fab_corner = value
		_fab_ratio = Vector2(-1.0, -1.0)
		if is_node_ready():
			_place_fab()
@export var remember_settings: bool = true

const SETTINGS_PATH := "user://sandbox_settings.cfg"

const ACCENT := Color(1.0, 0.39, 0.07, 1.0)
const PANEL_BG := Color(0.035, 0.047, 0.065, 0.97)
const PANEL_BORDER := Color(1.0, 0.43, 0.12, 0.72)
const TEXT_MAIN := Color(0.94, 0.96, 0.99, 1.0)
const TEXT_MUTED := Color(0.62, 0.68, 0.75, 1.0)
const NIGHT_AMBIENT := Color(0.12, 0.17, 0.30, 1.0)
const WARM_SUN := Color(1.0, 0.60, 0.34, 1.0)
const MOON_TINT := Color(0.55, 0.68, 1.0, 1.0)
const CARD_BG := Color(0.085, 0.105, 0.145, 0.92)
const FAB_SIZE := Vector2(150.0, 44.0)
const FAB_MARGIN := 12.0
const FAB_DRAG_THRESHOLD := 10.0
const PANEL_MARGIN := 10.0

const POST_PROCESS_SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

uniform float speed_blur : hint_range(0.0, 1.0) = 0.0;
uniform float chromatic_aberration : hint_range(0.0, 1.0) = 0.0;
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform float contrast : hint_range(0.5, 1.5) = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 center_vec = uv - vec2(0.5);
	float dist = length(center_vec);

	vec2 ca_offset = center_vec * chromatic_aberration * 0.05;
	float r = texture(screen_texture, uv - ca_offset).r;
	float g = texture(screen_texture, uv).g;
	float b = texture(screen_texture, uv + ca_offset).b;
	vec3 col = vec3(r, g, b);

	if (speed_blur > 0.01) {
		vec3 blur_col = vec3(0.0);
		for(int i = 0; i < 6; i++) {
			float step_f = float(i) / 6.0;
			vec2 blur_uv = uv - center_vec * step_f * speed_blur * 0.15;
			blur_col += texture(screen_texture, blur_uv).rgb;
		}
		blur_col /= 6.0;
		float edge_mask = smoothstep(0.0, 0.6, dist);
		col = mix(col, blur_col, speed_blur * edge_mask);
	}

	col = (col - 0.5) * contrast + 0.5;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, saturation);

	COLOR = vec4(col, 1.0);
}
"""

const FI_TYPE_NAMES: Array[String] = ["NONE", "TURBO", "SUPERCHARGER", "TWINCHARGED"]

# WEATHER: button label + WeatherSystem.Weather id (same order as the enum)
const WEATHER_BUTTONS: Array = [
	["CLEAR", 0], ["CLOUDY", 1], ["OVERCAST", 2], ["FOG", 3],
	["DRIZZLE", 4], ["RAIN", 5], ["STORM", 6], ["SNOW", 7],
]
const WEATHER_LABELS: Array[String] = [
	"Clear", "Partly cloudy", "Overcast", "Fog", "Light rain", "Rain", "Thunderstorm", "Snow",
]
const TIME_PRESETS: Array = [["DAWN", 6.3], ["NOON", 12.0], ["SUNSET", 17.6], ["NIGHT", 23.0]]
const WEATHER_SAVE_KEYS: Array[String] = [
	"weather", "time_of_day", "day_length_minutes", "wind_heading_degrees", "cloud_speed",
	"transition_seconds", "auto_weather", "moon_elongation_degrees", "sun_yaw_degrees",
]

const CAR_TUNING_PROPS: Array[String] = [
	"EN_DriveForce", "EN_RevUpSpeed", "EN_RevDownSpeed", "EN_IdleRPM", "EN_MaxRPM", "EN_EngineBraking",
	"EN_CanStall", "EN_CanOverRev", "EN_LaunchControl", "EN_LaunchRPM", "EN_LaunchStrength",
	"CLUTCH_Enabled", "CLUTCH_MaxTorqueMultiplier", "CLUTCH_EngagementCurve", "CLUTCH_HeatingRate", "CLUTCH_CoolingRate",
	"SHIFT_Enabled", "SHIFT_Duration", "SHIFT_TorqueCut", "SHIFT_RevMatchStrength", "GB_FinalDriveRatio", "GB_ShiftCooldown",
	"DIFF_Enabled", "DIFF_GlobalPowerMultiplier", "DIFF_GlobalCoastMultiplier", "DIFF_GlobalViscousMultiplier",
	"FI_Enabled", "FI_Type", "TURBO_MaxBoostPSI", "SC_MaxBoostPSI", "TURBO_SpoolRate", "TURBO_FullSpoolRPM",
	"ENGT_Enabled", "ENGT_AmbientTemperature", "ENGT_HeatingRate", "ENGT_CoolingRate",
	"ASSIST_ABS", "ASSIST_TractionControl", "ASSIST_ESC", "DRIFT_Mode",
	"AERO_Enabled", "AERO_DragCoefficient", "AERO_DownforceCoefficient", "CRASH_Enabled", "CRASH_MinImpact",
]
const WHEEL_TUNING_PROPS: Array[String] = [
	"TR_MDL_friction", "TR_elasticity", "TR_dampening", "TR_spin_resistence_rate", "SUS_spring_stiffness", "SUS_dampening", "SUS_rest_length", "DT_BrakeTorque",
]

# -------------------------------------------------------------
const TUNING_PRESET_NAMES: Array[String] = ["STOCK", "STREET", "SPORT", "RACE", "DRIFT"]

# Values are multipliers of the car's captured initial value.
# Booleans / ints (enums) are applied as absolute values.
const TUNING_PRESETS: Dictionary = {
	"STOCK": {},  # empty -> restores every prop to its captured initial
	"STREET": {
		"EN_DriveForce": 1.15,
		"EN_RevUpSpeed": 1.10,
		"EN_RevDownSpeed": 1.05,
		"EN_MaxRPM": 1.08,
		"CLUTCH_MaxTorqueMultiplier": 1.10,
		"SHIFT_Duration": 0.85,
		"SHIFT_TorqueCut": 0.85,
		"DIFF_GlobalPowerMultiplier": 1.15,
		"TR_MDL_friction": 1.15,
		"SUS_spring_stiffness": 1.10,
		"SUS_dampening": 1.10,
		"ASSIST_ABS": true,
		"ASSIST_TractionControl": true,
		"ASSIST_ESC": true,
		"DRIFT_Mode": false,
	},
	"SPORT": {
		"EN_DriveForce": 1.35,
		"EN_RevUpSpeed": 1.25,
		"EN_RevDownSpeed": 1.15,
		"EN_MaxRPM": 1.15,
		"EN_EngineBraking": 0.75,
		"EN_CanOverRev": true,
		"CLUTCH_MaxTorqueMultiplier": 1.25,
		"SHIFT_Duration": 0.60,
		"SHIFT_TorqueCut": 0.70,
		"SHIFT_RevMatchStrength": 1.30,
		"DIFF_GlobalPowerMultiplier": 1.30,
		"DIFF_GlobalCoastMultiplier": 1.15,
		"TURBO_MaxBoostPSI": 1.40,
		"TURBO_SpoolRate": 1.30,
		"TR_MDL_friction": 1.30,
		"SUS_spring_stiffness": 1.20,
		"SUS_dampening": 1.20,
		"SUS_rest_length": 0.90,
		"ASSIST_ABS": true,
		"ASSIST_TractionControl": true,
		"ASSIST_ESC": true,
		"DRIFT_Mode": false,
		"AERO_Enabled": true,
		"AERO_DownforceCoefficient": 1.50,
	},
	"RACE": {
		"EN_DriveForce": 1.55,
		"EN_RevUpSpeed": 1.40,
		"EN_RevDownSpeed": 1.25,
		"EN_MaxRPM": 1.25,
		"EN_EngineBraking": 0.50,
		"EN_CanOverRev": true,
		"CLUTCH_MaxTorqueMultiplier": 1.50,
		"SHIFT_Duration": 0.45,
		"SHIFT_TorqueCut": 0.50,
		"SHIFT_RevMatchStrength": 1.50,
		"DIFF_GlobalPowerMultiplier": 1.55,
		"DIFF_GlobalCoastMultiplier": 1.30,
		"TURBO_MaxBoostPSI": 1.80,
		"TURBO_SpoolRate": 1.50,
		"TR_MDL_friction": 1.55,
		"SUS_spring_stiffness": 1.45,
		"SUS_dampening": 1.35,
		"SUS_rest_length": 0.85,
		"ASSIST_ABS": false,
		"ASSIST_TractionControl": false,
		"ASSIST_ESC": false,
		"DRIFT_Mode": false,
		"AERO_Enabled": true,
		"AERO_DownforceCoefficient": 2.50,
	},
	"DRIFT": {
		"EN_DriveForce": 1.30,
		"EN_RevUpSpeed": 1.30,
		"EN_RevDownSpeed": 1.10,
		"EN_MaxRPM": 1.15,
		"CLUTCH_MaxTorqueMultiplier": 1.30,
		"SHIFT_Duration": 0.55,
		"SHIFT_TorqueCut": 0.60,
		"DIFF_GlobalPowerMultiplier": 1.70,
		"DIFF_GlobalCoastMultiplier": 1.60,
		"DIFF_GlobalViscousMultiplier": 1.80,
		"TR_MDL_friction": 0.85,
		"TR_spin_resistence_rate": 0.70,
		"SUS_spring_stiffness": 0.95,
		"SUS_dampening": 1.10,
		"ASSIST_ABS": false,
		"ASSIST_TractionControl": false,
		"ASSIST_ESC": false,
		"DRIFT_Mode": true,
		"AERO_Enabled": false,
	},
}

var _ui_root: Control
var _backdrop: ColorRect
var _panel: PanelContainer
var _quick_button: Button
var _fab_ratio := Vector2(-1.0, -1.0)
var _fab_active := false
var _fab_moved := false
var _fab_press := Vector2.ZERO
var _fab_grab := Vector2.ZERO
var _status_label: Label
var _scroll: ScrollContainer
var _scroll_content: Control
var _touch_scrollbar: VScrollBar

var _fx_layer: CanvasLayer
var _fx_rect: ColorRect
var _fx_shader: ShaderMaterial

var _pages: Array[VBoxContainer] = []
var _tab_buttons: Array[Button] = []

var _car_controls: Array[Control] = []
var _wheel_controls: Array[Control] = []
var _car_sliders: Dictionary = {}
var _car_toggles: Dictionary = {}
var _wheel_sliders: Dictionary = {}
var _fi_buttons: Array[Button] = []
var _chassis_gravity_slider: HSlider

# Tuning presets state
var _preset_buttons: Array[Button] = []
var _active_preset: String = ""

# Graphics tab UI
var _blur_slider: HSlider
var _chroma_slider: HSlider
var _sat_slider: HSlider
var _contrast_slider: HSlider
var _auto_blur_toggle: CheckButton

var _auto_blur_enabled: bool = true
var _blur_amount: float = 0.0
var _chroma_amount: float = 0.15
var _sat_amount: float = 1.1
var _contrast_amount: float = 1.05

# Wet Weather Physics
var _enable_wet_grip: bool = true
var _base_wheel_friction: float = 1.0
var _current_grip_mult: float = 1.0

var _environment: Environment
var _car_node: Node3D
var _car_rigid_body: RigidBody3D
var _car_start_transform: Transform3D
var _original_gravity_scale: float = 1.0
var _car_tuning_initial: Dictionary = {}
# Preserve wheel baselines independently so front/rear settings survive STOCK/reset.
var _wheel_tuning_initial: Array[Dictionary] = []
var _base_wheel_friction_by_index: Array[float] = []
var _expansion_node: Node

var _knob_texture: Texture2D
var _panel_tween: Tween
var _menu_open: bool = false
var _was_tree_paused: bool = false
var _changed_pause_state: bool = false

var _fx_root: Node3D
var _rain: CPUParticles3D
var _snow: CPUParticles3D
var _lightning_boost: float = 0.0
var _lightning_dirty: bool = false
var _lightning_cooldown: float = 6.0
var _lightning_tween: Tween

# WEATHER (talks to the WeatherSystem node found through the "weather_system" group)
var _weather: Node
var _weather_applied: bool = false
var _saved_weather: Dictionary = {}
var _weather_controls: Array[Control] = []
var _weather_sliders: Dictionary = {}
var _weather_buttons: Array[Button] = []
var _weather_note: Label
var _auto_weather_toggle: CheckButton
var _time_slider: HSlider
var _time_dragging: bool = false
var _last_weather_id: int = -1
var _wet_toggle: CheckButton
var _wet_label: Label
var _grip_was_applied: bool = false
var _readout_timer: float = 0.0

# TOUCH
var _syncing_touch_bar: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	_build_fx_overlay()
	_resolve_scene_references()
	_load_settings()
	_build_ui()
	_attach_expansion()
	get_viewport().size_changed.connect(_layout_ui)
	_update_car_controls()
	_set_tab(0)
	_set_menu_open(false)
	call_deferred("_sync_car_ui")
	call_deferred("_update_fx_shader")
	call_deferred("_try_find_weather")

func _exit_tree() -> void:
	_save_settings()
	if _changed_pause_state and get_tree() != null:
		get_tree().paused = false
	_changed_pause_state = false
	Engine.time_scale = 1.0
	Engine.set_meta("sandbox_game_speed", 1.0)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F6:
			_set_menu_open(not _menu_open)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and _menu_open:
			_set_menu_open(false)
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _menu_open:
		_set_menu_open(false)

func _process(delta: float) -> void:
	if _car_node == null or not is_instance_valid(_car_node):
		_car_node = null
		_try_find_car()

	if _auto_blur_enabled and _car_node != null and is_instance_valid(_car_node) and _has_property(_car_node, "speed_kmh"):
		var current_speed: Variant = _car_node.get("speed_kmh")
		if current_speed != null:
			var target_blur: float = clampf(absf(float(current_speed)) / 220.0, 0.0, 0.85)
			_blur_amount = lerpf(_blur_amount, target_blur, clampf(delta * 5.0, 0.0, 1.0))
			_update_fx_shader()

	_update_wet_grip(delta)
	_update_weather_readouts(delta)

func _update_wet_grip(delta: float) -> void:
	var target: float = 1.0
	if _enable_wet_grip and _weather != null and is_instance_valid(_weather):
		var wet: float = 0.0
		var snow: float = 0.0
		if _weather.has_method("get_wetness"):
			wet = clampf(float(_weather.call("get_wetness")), 0.0, 1.0)
		if _weather.has_method("get_snow_amount"):
			snow = clampf(float(_weather.call("get_snow_amount")), 0.0, 1.0)
		target = clampf(1.0 - 0.32 * wet - 0.30 * snow, 0.4, 1.0)

	_current_grip_mult = lerpf(_current_grip_mult, target, clampf(delta * 2.0, 0.0, 1.0))
	if absf(_current_grip_mult - target) < 0.001:
		_current_grip_mult = target

	if _car_node == null or not is_instance_valid(_car_node):
		return
	if not _has_property(_car_node, "wheels"):
		return
	var wheels_value: Variant = _car_node.get("wheels")
	if not (wheels_value is Array):
		return
	var wheels: Array = wheels_value
	var active: bool = absf(_current_grip_mult - 1.0) > 0.001
	if not active and not _grip_was_applied:
		return

	for i in range(wheels.size()):
		var wheel: Variant = wheels[i]
		if wheel == null or not is_instance_valid(wheel):
			continue
		if not _has_property(wheel, "TR_MDL_friction"):
			continue
		var base_friction: float = 1.0
		if i < _base_wheel_friction_by_index.size():
			base_friction = _base_wheel_friction_by_index[i]
		else:
			var current_value: Variant = wheel.get("TR_MDL_friction")
			if current_value != null:
				base_friction = float(current_value)
			while _base_wheel_friction_by_index.size() <= i:
				_base_wheel_friction_by_index.append(1.0)
			_base_wheel_friction_by_index[i] = base_friction
		var desired_friction: float = base_friction * _current_grip_mult
		var actual_value: Variant = wheel.get("TR_MDL_friction")
		if actual_value == null or absf(float(actual_value) - desired_friction) > 0.001:
			wheel.set("TR_MDL_friction", desired_friction)

	_grip_was_applied = active


# ------------------------------------------------------------------ FX Overlay
func _build_fx_overlay() -> void:
	_fx_layer = CanvasLayer.new()
	_fx_layer.name = "FXLayer"
	_fx_layer.layer = 1
	add_child(_fx_layer)

	_fx_rect = ColorRect.new()
	_fx_rect.name = "FXOverlay"
	_fx_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	var shader := Shader.new()
	shader.code = POST_PROCESS_SHADER
	_fx_shader = ShaderMaterial.new()
	_fx_shader.shader = shader
	_fx_rect.material = _fx_shader
	
	_fx_layer.add_child(_fx_rect)

func _update_fx_shader() -> void:
	if _fx_shader == null: return
	_fx_shader.set_shader_parameter("speed_blur", _blur_amount)
	_fx_shader.set_shader_parameter("chromatic_aberration", _chroma_amount)
	_fx_shader.set_shader_parameter("saturation", _sat_amount)
	_fx_shader.set_shader_parameter("contrast", _contrast_amount)

func _resolve_scene_references() -> void:
	_try_find_car()

func _has_property(object: Object, property_name: String) -> bool:
	if object == null or not is_instance_valid(object):
		return false
	for entry in object.get_property_list():
		if String(entry.get("name", "")) == property_name:
			return true
	return false

func get_sandbox_car() -> Node3D:
	return _car_node if _car_node != null and is_instance_valid(_car_node) else null

func get_sandbox_rigid_body() -> RigidBody3D:
	return _car_rigid_body if _car_rigid_body != null and is_instance_valid(_car_rigid_body) else null

func recover_sandbox_car() -> void:
	_on_reset_car_spawn_pressed()

func _attach_expansion() -> void:
	var own_script: Script = get_script() as Script
	if own_script == null or own_script.resource_path.is_empty():
		_set_status("Sandbox expansion couldn't resolve its script folder.")
		return
	var expansion_path: String = own_script.resource_path.get_base_dir().path_join("sandbox_expansion.gd")
	var expansion_script: Script = load(expansion_path) as Script
	if expansion_script == null:
		_set_status("Optional sandbox_expansion.gd not found beside sandbox.gd.")
		return
	_expansion_node = Node.new()
	_expansion_node.name = "SandboxExpansion"
	_expansion_node.set_script(expansion_script)
	add_child(_expansion_node)
	if _expansion_node.has_method("setup") and not _pages.is_empty():
		_expansion_node.call("setup", self, _pages[0])

func _try_find_car() -> void:
	var candidate := get_node_or_null(car_path) as Node3D
	if candidate == null:
		candidate = get_tree().get_first_node_in_group("player_car") as Node3D
	if candidate != null and is_instance_valid(candidate) and candidate == _car_node:
		return

	_car_node = candidate
	_car_rigid_body = _car_node as RigidBody3D if _car_node != null else null
	_car_tuning_initial.clear()
	_wheel_tuning_initial.clear()
	_base_wheel_friction = 1.0
	_base_wheel_friction_by_index.clear()
	_current_grip_mult = 1.0
	_grip_was_applied = false

	if _car_node == null:
		_car_start_transform = Transform3D.IDENTITY
		_update_car_controls()
		return

	if _car_rigid_body != null:
		_original_gravity_scale = _car_rigid_body.gravity_scale
	else:
		_original_gravity_scale = 1.0
	_car_start_transform = _car_node.global_transform
	_capture_car_initial()
	_update_car_controls()
	_sync_car_ui()
	_set_status("Vehicle systems connected.")

func _capture_car_initial() -> void:
	if _car_node == null or not is_instance_valid(_car_node):
		return
	_car_tuning_initial.clear()
	_wheel_tuning_initial.clear()
	_base_wheel_friction_by_index.clear()

	for prop in CAR_TUNING_PROPS:
		if _has_property(_car_node, prop):
			_car_tuning_initial[prop] = _car_node.get(prop)
	if _car_rigid_body != null:
		_car_tuning_initial["gravity_scale"] = _car_rigid_body.gravity_scale

	var wheels_value: Variant = _car_node.get("wheels") if _has_property(_car_node, "wheels") else null
	if wheels_value is Array:
		for wheel in wheels_value:
			var wheel_initial: Dictionary = {}
			for prop in WHEEL_TUNING_PROPS:
				if wheel != null and is_instance_valid(wheel) and _has_property(wheel, prop):
					wheel_initial[prop] = wheel.get(prop)
			_wheel_tuning_initial.append(wheel_initial)
			var initial_friction: float = float(wheel_initial.get("TR_MDL_friction", 1.0))
			_base_wheel_friction_by_index.append(initial_friction)
			if _base_wheel_friction_by_index.size() == 1:
				_base_wheel_friction = initial_friction

func _load_settings() -> void:
	if not remember_settings: return
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK: return
	_auto_blur_enabled = bool(cfg.get_value("fx", "auto_blur", true))
	_blur_amount = float(cfg.get_value("fx", "blur", 0.0))
	_chroma_amount = float(cfg.get_value("fx", "chroma", 0.15))
	_sat_amount = float(cfg.get_value("fx", "sat", 1.1))
	_contrast_amount = float(cfg.get_value("fx", "contrast", 1.05))
	
	_enable_wet_grip = bool(cfg.get_value("fx", "wet_grip", true))

	for key: String in WEATHER_SAVE_KEYS:
		if cfg.has_section_key("weather", key):
			_saved_weather[key] = cfg.get_value("weather", key)

	if int(cfg.get_value("fab", "corner", -1)) == int(fab_corner):
		_fab_ratio = Vector2(float(cfg.get_value("fab", "x", -1.0)), float(cfg.get_value("fab", "y", -1.0)))

func _save_settings() -> void:
	if not remember_settings:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("fx", "auto_blur", _auto_blur_enabled)
	cfg.set_value("fx", "blur", _blur_amount)
	cfg.set_value("fx", "chroma", _chroma_amount)
	cfg.set_value("fx", "sat", _sat_amount)
	cfg.set_value("fx", "contrast", _contrast_amount)
	cfg.set_value("fx", "wet_grip", _enable_wet_grip)
	var weather_data: Dictionary = _weather_snapshot()
	for key in weather_data:
		cfg.set_value("weather", key, weather_data[key])
	cfg.set_value("fab", "corner", int(fab_corner))
	cfg.set_value("fab", "x", _fab_ratio.x)
	cfg.set_value("fab", "y", _fab_ratio.y)
	cfg.save(SETTINGS_PATH)

func _car_float(prop: String, fallback: float) -> float:
	if _car_node == null or not is_instance_valid(_car_node) or not _has_property(_car_node, prop):
		return fallback
	var value: Variant = _car_node.get(prop)
	return float(value) if value != null else fallback

func _car_bool(prop: String, fallback: bool) -> bool:
	if _car_node == null or not is_instance_valid(_car_node) or not _has_property(_car_node, prop):
		return fallback
	var value: Variant = _car_node.get(prop)
	return bool(value) if value != null else fallback

func _wheel_float(prop: String, fallback: float) -> float:
	if _car_node == null or not is_instance_valid(_car_node):
		return fallback
	if prop == "TR_MDL_friction" and not _base_wheel_friction_by_index.is_empty():
		return _base_wheel_friction_by_index[0]
	var wheels_value: Variant = _car_node.get("wheels") if _has_property(_car_node, "wheels") else null
	if not (wheels_value is Array) or wheels_value.is_empty():
		return fallback
	var wheel: Variant = wheels_value[0]
	if wheel == null or not is_instance_valid(wheel) or not _has_property(wheel, prop):
		return fallback
	var value: Variant = wheel.get(prop)
	return float(value) if value != null else fallback

func _set_wheel_property(index: int, prop: String, value: Variant) -> void:
	if _car_node == null or not is_instance_valid(_car_node):
		return
	var wheels_value: Variant = _car_node.get("wheels") if _has_property(_car_node, "wheels") else null
	if not (wheels_value is Array) or index < 0 or index >= wheels_value.size():
		return
	var wheel: Variant = wheels_value[index]
	if wheel == null or not is_instance_valid(wheel) or not _has_property(wheel, prop):
		return
	if prop == "TR_MDL_friction":
		while _base_wheel_friction_by_index.size() <= index:
			_base_wheel_friction_by_index.append(1.0)
		_base_wheel_friction_by_index[index] = float(value)
		if index == 0:
			_base_wheel_friction = float(value)
		wheel.set(prop, float(value) * _current_grip_mult)
	else:
		wheel.set(prop, value)

func _wheel_set(prop: String, value: Variant) -> void:
	if _car_node == null or not is_instance_valid(_car_node):
		return
	var wheels_value: Variant = _car_node.get("wheels") if _has_property(_car_node, "wheels") else null
	if not (wheels_value is Array):
		return
	for i in range(wheels_value.size()):
		_set_wheel_property(i, prop, value)

func _on_car_prop_float(value: float, prop: String) -> void:
	if _car_node != null and is_instance_valid(_car_node) and _has_property(_car_node, prop):
		_car_node.set(prop, value)
	_clear_active_preset()

func _on_car_prop_bool(value: bool, prop: String) -> void:
	if _car_node != null and is_instance_valid(_car_node) and _has_property(_car_node, prop):
		_car_node.set(prop, value)
	_clear_active_preset()

func _on_wheel_prop_float(value: float, prop: String) -> void:
	_wheel_set(prop, value)
	_clear_active_preset()

func _add_car_slider(parent: Control, prop: String, title: String, mn: float, mx: float, st: float, fmt: String) -> HSlider:
	var initial = _car_float(prop, mn)
	var s := _add_slider(parent, title, mn, mx, st, initial, fmt, _on_car_prop_float.bind(prop))
	_car_sliders[prop] = s
	_car_controls.append(s)
	return s

func _add_car_toggle(parent: Control, prop: String, title: String) -> CheckButton:
	var initial = _car_bool(prop, false)
	var t := _add_toggle(parent, title, initial, _on_car_prop_bool.bind(prop))
	_car_toggles[prop] = t
	_car_controls.append(t)
	return t

func _add_wheel_slider(parent: Control, prop: String, title: String, mn: float, mx: float, st: float, fmt: String) -> HSlider:
	var initial = _wheel_float(prop, mn)
	var s := _add_slider(parent, title, mn, mx, st, initial, fmt, _on_wheel_prop_float.bind(prop))
	_wheel_sliders[prop] = s
	_wheel_controls.append(s)
	return s

func _sync_car_ui() -> void:
	if _car_node != null and is_instance_valid(_car_node):
		for prop in _car_sliders:
			if not _has_property(_car_node, prop):
				continue
			var v: Variant = _car_node.get(prop)
			if v != null:
				_set_slider(_car_sliders[prop], float(v))
		for prop in _car_toggles:
			if not _has_property(_car_node, prop):
				continue
			var v: Variant = _car_node.get(prop)
			if v != null:
				_car_toggles[prop].set_pressed_no_signal(bool(v))
	for prop in _wheel_sliders:
		var v: float = _wheel_float(prop, NAN)
		if not is_nan(v):
			_set_slider(_wheel_sliders[prop], v)
	if _car_rigid_body != null and is_instance_valid(_car_rigid_body):
		_set_slider(_chassis_gravity_slider, _car_rigid_body.gravity_scale)
	_refresh_fi_buttons()
	_refresh_preset_buttons()

# ------------------------------------------------------------------ Tuning presets
func _apply_tuning_preset(preset_name: String) -> void:
	if _car_node == null or not is_instance_valid(_car_node):
		_set_status("No vehicle connected — preset not applied.")
		return
	if not TUNING_PRESETS.has(preset_name):
		return

	# Restore the captured car-level baseline.
	for prop in CAR_TUNING_PROPS:
		if _car_tuning_initial.has(prop) and _has_property(_car_node, prop):
			_car_node.set(prop, _car_tuning_initial[prop])
	if _car_rigid_body != null and is_instance_valid(_car_rigid_body) and _car_tuning_initial.has("gravity_scale"):
		_car_rigid_body.gravity_scale = float(_car_tuning_initial["gravity_scale"])

	# Restore each wheel independently; front/rear values may differ.
	for wheel_index in range(_wheel_tuning_initial.size()):
		var initial_values: Dictionary = _wheel_tuning_initial[wheel_index]
		for prop in WHEEL_TUNING_PROPS:
			if initial_values.has(prop):
				_set_wheel_property(wheel_index, prop, initial_values[prop])

	# Apply preset multipliers relative to each wheel's own captured baseline.
	var preset: Dictionary = TUNING_PRESETS[preset_name]
	for prop in preset:
		var value: Variant = preset[prop]
		if prop in WHEEL_TUNING_PROPS:
			for wheel_index in range(_wheel_tuning_initial.size()):
				var wheel_baseline: Dictionary = _wheel_tuning_initial[wheel_index]
				if wheel_baseline.has(prop):
					_set_wheel_property(wheel_index, prop, float(wheel_baseline[prop]) * float(value))
		else:
			if not _has_property(_car_node, prop):
				continue
			if typeof(value) == TYPE_BOOL or typeof(value) == TYPE_INT:
				_car_node.set(prop, value)
			else:
				var initial: Variant = _car_tuning_initial.get(prop, 1.0)
				if initial is bool:
					_car_node.set(prop, value)
				else:
					_car_node.set(prop, float(initial) * float(value))

	_active_preset = preset_name
	_sync_car_ui()
	_refresh_preset_buttons()
	_set_status("Preset applied: " + preset_name.capitalize() + ".")

func _clear_active_preset() -> void:
	if _active_preset == "":
		return
	_active_preset = ""
	_refresh_preset_buttons()

func _refresh_preset_buttons() -> void:
	for i in range(_preset_buttons.size()):
		var preset_name: String = TUNING_PRESET_NAMES[i]
		_apply_tab_style(_preset_buttons[i], preset_name == _active_preset)

func _build_ui() -> void:
	_ui_root = Control.new()
	_ui_root.name = "SandboxUI"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui_root)

	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.0, 0.0, 0.0, 0.38)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	_ui_root.add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.name = "SandboxPanel"
	_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.clip_contents = true
	_panel.visible = false
	_ui_root.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	outer.add_child(header)

	var title_stack := VBoxContainer.new()
	title_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_stack.add_theme_constant_override("separation", 0)
	title_stack.add_child(_make_label("SANDBOX", 17, TEXT_MAIN))
	title_stack.add_child(_make_label("car tuning · weather · fx", 10, TEXT_MUTED))
	header.add_child(title_stack)

	var close_button := _make_button("✕", false)
	close_button.custom_minimum_size = Vector2(38, 34)
	close_button.pressed.connect(func() -> void: _set_menu_open(false))
	header.add_child(close_button)

	var tab_bar := PanelContainer.new()
	var tab_bg := StyleBoxFlat.new()
	tab_bg.bg_color = Color(0.03, 0.04, 0.06, 0.9)
	tab_bg.set_corner_radius_all(11)
	tab_bg.set_content_margin_all(3)
	tab_bar.add_theme_stylebox_override("panel", tab_bg)
	outer.add_child(tab_bar)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 3)
	tab_bar.add_child(tabs)
	var tab_names: Array[String] = ["WORLD", "ENGINE", "DRIVETRAIN", "CHASSIS", "FX"]
	for i in range(tab_names.size()):
		var tab := _make_button(tab_names[i], false)
		tab.custom_minimum_size = Vector2(0, 32)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_set_tab.bind(i))
		tabs.add_child(tab)
		_tab_buttons.append(tab)

	var scroll_row := HBoxContainer.new()
	scroll_row.name = "ScrollRow"
	scroll_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_row.add_theme_constant_override("separation", 7)
	outer.add_child(scroll_row)

	_scroll = ScrollContainer.new()
	_scroll.name = "ControlsScroll"
	_scroll.custom_minimum_size = Vector2(0, 80)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 12          # TOUCH: a small finger wobble on a button is a tap, not a scroll
	scroll_row.add_child(_scroll)

	_touch_scrollbar = VScrollBar.new()
	_touch_scrollbar.name = "TouchScrollBar"
	_touch_scrollbar.custom_minimum_size = Vector2(36, 0)
	_touch_scrollbar.size_flags_horizontal = Control.SIZE_SHRINK_END
	_touch_scrollbar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_touch_scrollbar.value_changed.connect(_on_touch_scrollbar_changed)
	scroll_row.add_child(_touch_scrollbar)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_content = body
	_scroll.add_child(body)

	for i in range(tab_names.size()):
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 8)
		page.visible = false
		body.add_child(page)
		_pages.append(page)

	_build_world_page(_pages[0])
	_build_engine_page(_pages[1])
	_build_drivetrain_page(_pages[2])
	_build_chassis_page(_pages[3])
	_build_fx_page(_pages[4])
	_make_touch_friendly(_scroll_content)
	_connect_scroll_signals()

	_status_label = _make_label("Ready.", 10, TEXT_MUTED)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(_status_label)

	_quick_button = _make_button("☼  MENU", true)
	_quick_button.custom_minimum_size = FAB_SIZE
	_quick_button.add_theme_font_size_override("font_size", 12)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var fab_color: Color = ACCENT
		if state == "hover": fab_color = Color(1.0, 0.47, 0.17, 1.0)
		elif state == "pressed": fab_color = Color(0.82, 0.28, 0.035, 1.0)
		_quick_button.add_theme_stylebox_override(state, _make_fab_style(fab_color))
	_quick_button.z_index = 10
	_quick_button.mouse_filter = Control.MOUSE_FILTER_STOP
	_quick_button.gui_input.connect(_on_fab_gui_input)
	_ui_root.add_child(_quick_button)
	_place_fab()
	_layout_ui()
	call_deferred("_style_touch_scrollbar")
	call_deferred("_sync_touch_scrollbar")

func _style_touch_scrollbar() -> void:
	if _touch_scrollbar == null: return
	_touch_scrollbar.custom_minimum_size = Vector2(36.0, 0.0)
	_touch_scrollbar.custom_step = 42.0
	_touch_scrollbar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_touch_scrollbar.add_theme_constant_override("padding_left", 7)
	_touch_scrollbar.add_theme_constant_override("padding_right", 7)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.07, 0.085, 0.115, 0.92)
	track.set_corner_radius_all(14)
	track.content_margin_left = 4.0
	track.content_margin_right = 4.0
	var thumb := StyleBoxFlat.new()
	thumb.bg_color = Color(0.78, 0.31, 0.10, 1.0)
	thumb.set_corner_radius_all(12)
	thumb.content_margin_left = 4.0
	thumb.content_margin_right = 4.0
	var thumb_hot := thumb.duplicate() as StyleBoxFlat
	thumb_hot.bg_color = ACCENT
	var thumb_pressed := thumb.duplicate() as StyleBoxFlat
	thumb_pressed.bg_color = Color(1.0, 0.62, 0.32, 1.0)
	_touch_scrollbar.add_theme_stylebox_override("scroll", track)
	_touch_scrollbar.add_theme_stylebox_override("grabber", thumb)
	_touch_scrollbar.add_theme_stylebox_override("grabber_highlight", thumb_hot)
	_touch_scrollbar.add_theme_stylebox_override("grabber_pressed", thumb_pressed)

## TOUCH: let a finger drag the page. ScrollContainer only sees a touch if nothing under the finger
## swallows it, and cards / labels / buttons are MOUSE_FILTER_STOP by default. PASS lets the drag bubble
## up (the ScrollContainer then cancels the button press by itself). Sliders keep STOP so dragging a
## slider still moves the slider - use the big scrollbar on the right, or drag on the labels / card edges.
func _make_touch_friendly(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			var c := child as Control
			if c is Slider:
				c.mouse_filter = Control.MOUSE_FILTER_STOP
			else:
				c.mouse_filter = Control.MOUSE_FILTER_PASS
		_make_touch_friendly(child)

func _connect_scroll_signals() -> void:
	var vbar: VScrollBar = _scroll.get_v_scroll_bar()
	vbar.value_changed.connect(func(_v: float) -> void: _sync_touch_scrollbar())
	vbar.changed.connect(_sync_touch_scrollbar)
	_scroll.resized.connect(_sync_touch_scrollbar)
	_scroll_content.minimum_size_changed.connect(_sync_touch_scrollbar)
	_scroll_content.resized.connect(_sync_touch_scrollbar)

func _sync_touch_scrollbar() -> void:
	if _scroll == null or _scroll_content == null or _touch_scrollbar == null: return
	if not is_instance_valid(_scroll) or not is_instance_valid(_scroll_content): return
	var content_height := maxf(_scroll_content.size.y, _scroll_content.get_combined_minimum_size().y)
	var viewport_height := _scroll.size.y
	var max_scroll := maxf(0.0, content_height - viewport_height)
	_syncing_touch_bar = true
	if viewport_height <= 1.0 or max_scroll <= 1.0:
		# Nothing to scroll. Keep the bar in place (dimmed) so hiding it never changes the layout width.
		_touch_scrollbar.min_value = 0.0
		_touch_scrollbar.page = 1.0
		_touch_scrollbar.max_value = 1.0
		_touch_scrollbar.set_value_no_signal(0.0)
		_touch_scrollbar.modulate.a = 0.25
		_syncing_touch_bar = false
		return
	_touch_scrollbar.modulate.a = 1.0
	var track_height := maxf(_touch_scrollbar.size.y, 1.0)
	var desired_thumb_height := minf(82.0, track_height * 0.72)
	var thumb_fraction := clampf(desired_thumb_height / track_height, 0.08, 0.72)
	var page_for_thumb := (thumb_fraction / maxf(1.0 - thumb_fraction, 0.01)) * max_scroll
	var page_size := maxf(viewport_height, page_for_thumb)
	_touch_scrollbar.min_value = 0.0
	_touch_scrollbar.page = page_size
	_touch_scrollbar.max_value = max_scroll + page_size
	_touch_scrollbar.set_value_no_signal(clampf(float(_scroll.scroll_vertical), 0.0, max_scroll))
	_syncing_touch_bar = false

func _on_touch_scrollbar_changed(value: float) -> void:
	if _syncing_touch_bar: return
	if _scroll != null: _scroll.scroll_vertical = int(round(value))


# ------------------------------------------------------------------ UI Builders

func _build_world_page(page: VBoxContainer) -> void:
	# ---- weather ----
	var weather_card := _add_card(page, "WEATHER")
	_weather_note = _make_label("", 11, TEXT_MUTED)
	_weather_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	weather_card.add_child(_weather_note)
	var weather_grid := _make_grid(weather_card, 3)
	for entry: Array in WEATHER_BUTTONS:
		var wb := _make_button(String(entry[0]), false)
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.pressed.connect(_on_weather_pressed.bind(int(entry[1])))
		weather_grid.add_child(wb)
		_weather_buttons.append(wb)
		_weather_controls.append(wb)
	_auto_weather_toggle = _add_toggle(weather_card, "Auto weather (changes by itself)", false, _on_auto_weather_toggled)
	_weather_controls.append(_auto_weather_toggle)
	_add_weather_slider(weather_card, "Blend time", 1.0, 60.0, 1.0, 12.0, "%.0f s", "transition_seconds")

	var strike_grid := _make_grid(weather_card, 2)
	var strike_near := _make_button("⚡ STRIKE NEAR", true)
	strike_near.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strike_near.pressed.connect(_on_strike_pressed.bind(0.1))
	strike_grid.add_child(strike_near)
	_weather_controls.append(strike_near)
	var strike_far := _make_button("⚡ STRIKE FAR", false)
	strike_far.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strike_far.pressed.connect(_on_strike_pressed.bind(0.9))
	strike_grid.add_child(strike_far)
	_weather_controls.append(strike_far)

	# ---- time of day ----
	var time_card := _add_card(page, "TIME OF DAY")
	_time_slider = _add_weather_slider(time_card, "Time", 0.0, 24.0, 0.1, starting_time_hours, "%.1f h", "time_of_day")
	_time_slider.drag_started.connect(func() -> void: _time_dragging = true)
	_time_slider.drag_ended.connect(func(_changed: bool) -> void: _time_dragging = false)
	var time_grid := _make_grid(time_card, 4)
	for entry: Array in TIME_PRESETS:
		var tb := _make_button(String(entry[0]), false)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(_on_time_preset_pressed.bind(float(entry[1])))
		time_grid.add_child(tb)
		_weather_controls.append(tb)
	_add_weather_slider(time_card, "Day length (0 = frozen)", 0.0, 30.0, 1.0, 0.0, "%.0f min", "day_length_minutes")
	_add_weather_slider(time_card, "Moon phase (180° = full)", 0.0, 360.0, 5.0, 165.0, "%.0f°", "moon_elongation_degrees")
	_add_weather_slider(time_card, "Sun path rotation", -180.0, 180.0, 5.0, 30.0, "%.0f°", "sun_yaw_degrees")

	# ---- sky ----
	var sky_card := _add_card(page, "SKY")
	_add_weather_slider(sky_card, "Wind direction", 0.0, 360.0, 5.0, 40.0, "%.0f°", "wind_heading_degrees")
	_add_weather_slider(sky_card, "Cloud speed", 0.0, 5.0, 0.1, 1.0, "×%.1f", "cloud_speed")

	# ---- road ----
	var road_card := _add_card(page, "ROAD CONDITIONS")
	_wet_toggle = _add_toggle(road_card, "Wet / snowy road reduces grip", _enable_wet_grip, _on_wet_grip_toggled)
	_wet_label = _make_label("Road wetness 0%  ·  grip ×1.00", 11, TEXT_MUTED)
	road_card.add_child(_wet_label)

	# ---- game ----
	var game_card := _add_card(page, "GAME")
	var reset_weather := _make_button("RESET WEATHER", false)
	reset_weather.pressed.connect(_on_reset_weather_pressed)
	game_card.add_child(reset_weather)
	_weather_controls.append(reset_weather)
	var reset_world := _make_button("RESET WORLD", false)
	reset_world.pressed.connect(_on_reset_world_pressed)
	game_card.add_child(reset_world)

	_update_weather_controls()


# ------------------------------------------------------------------ Weather glue
func _try_find_weather() -> void:
	if _weather != null and is_instance_valid(_weather):
		return
	_weather = get_tree().get_first_node_in_group("weather_system")
	if _weather != null:
		_weather_applied = false
		_weather.process_mode = Node.PROCESS_MODE_ALWAYS
		_apply_saved_weather()
		_sync_weather_ui()
		_set_status("Weather system connected.")
	_update_weather_controls()

func _apply_saved_weather() -> void:
	if _weather_applied or _weather == null or not is_instance_valid(_weather):
		return
	_weather_applied = true
	if _saved_weather.is_empty():
		if _has_property(_weather, "time_of_day"):
			_weather.set("time_of_day", starting_time_hours)
		return
	for key: String in WEATHER_SAVE_KEYS:
		if key != "weather" and _saved_weather.has(key) and _has_property(_weather, key):
			_weather.set(key, _saved_weather[key])
	if _saved_weather.has("weather") and _weather.has_method("set_weather"):
		_weather.call("set_weather", int(_saved_weather["weather"]), 0.01)
		if _weather.has_method("snap_to_target"):
			_weather.call("snap_to_target")

func _weather_snapshot() -> Dictionary:
	if _weather == null or not is_instance_valid(_weather):
		return _saved_weather
	var data: Dictionary = {}
	for key: String in WEATHER_SAVE_KEYS:
		if not _has_property(_weather, key):
			continue
		var v: Variant = _weather.get(key)
		if v != null:
			data[key] = v
	return data

func _update_weather_controls() -> void:
	var has_weather: bool = _weather != null and is_instance_valid(_weather)
	for control in _weather_controls:
		_set_control_enabled(control, has_weather)
	if _weather_note != null:
		_weather_note.visible = not has_weather
		_weather_note.text = "No weather system in this scene. Add the Weather node from lighting.tscn to use these controls."

func _sync_weather_ui() -> void:
	if _weather == null or not is_instance_valid(_weather): return
	for prop in _weather_sliders:
		if not _has_property(_weather, prop):
			continue
		var value: Variant = _weather.get(prop)
		if value != null:
			_set_slider(_weather_sliders[prop], float(value))
	if _auto_weather_toggle != null and _has_property(_weather, "auto_weather"):
		_auto_weather_toggle.set_pressed_no_signal(bool(_weather.get("auto_weather")))
	if _has_property(_weather, "weather"):
		_last_weather_id = int(_weather.get("weather"))
	_refresh_weather_buttons()

func _refresh_weather_buttons() -> void:
	var current: int = -1
	if _weather != null and is_instance_valid(_weather) and _has_property(_weather, "weather"):
		current = int(_weather.get("weather"))
	for i in range(_weather_buttons.size()):
		_apply_tab_style(_weather_buttons[i], i == current)

func _update_weather_readouts(delta: float) -> void:
	if not _menu_open: return
	_readout_timer -= delta
	if _readout_timer > 0.0: return
	_readout_timer = 0.25
	if _weather != null and not is_instance_valid(_weather):
		_weather = null
		_update_weather_controls()
	if _weather == null or not is_instance_valid(_weather):
		return
	if not _time_dragging and _time_slider != null and _has_property(_weather, "time_of_day"):
		_set_slider(_time_slider, float(_weather.get("time_of_day")))
	if _has_property(_weather, "weather"):
		var id: int = int(_weather.get("weather"))
		if id != _last_weather_id:
			_last_weather_id = id
			_refresh_weather_buttons()
	if _wet_label != null:
		var wet: float = float(_weather.call("get_wetness")) if _weather.has_method("get_wetness") else 0.0
		_wet_label.text = "Road wetness %d%%  ·  grip ×%.2f" % [int(round(wet * 100.0)), _current_grip_mult]

func _add_weather_slider(parent: Control, title: String, mn: float, mx: float, st: float, initial: float, fmt: String, prop: String) -> HSlider:
	var s := _add_slider(parent, title, mn, mx, st, initial, fmt, _on_weather_prop_float.bind(prop))
	_weather_sliders[prop] = s
	_weather_controls.append(s)
	return s

func _on_weather_prop_float(value: float, prop: String) -> void:
	if _weather != null and is_instance_valid(_weather) and _has_property(_weather, prop):
		_weather.set(prop, value)

func _on_weather_pressed(id: int) -> void:
	if _weather == null or not is_instance_valid(_weather) or not _weather.has_method("set_weather"): return
	_weather.call("set_weather", id)
	_last_weather_id = id
	_refresh_weather_buttons()
	_set_status("Weather: " + WEATHER_LABELS[id] + ".")

func _on_auto_weather_toggled(enabled: bool) -> void:
	if _weather != null and is_instance_valid(_weather) and _has_property(_weather, "auto_weather"):
		_weather.set("auto_weather", enabled)
	_set_status("Auto weather " + ("on." if enabled else "off."))

func _on_strike_pressed(distance: float) -> void:
	if _weather != null and is_instance_valid(_weather) and _weather.has_method("force_lightning"):
		_weather.call("force_lightning", distance)

func _on_time_preset_pressed(hours: float) -> void:
	if _weather == null or not is_instance_valid(_weather) or not _has_property(_weather, "time_of_day"): return
	_weather.set("time_of_day", hours)
	_set_slider(_time_slider, hours)

func _on_wet_grip_toggled(enabled: bool) -> void:
	_enable_wet_grip = enabled
	_save_settings()
	_set_status("Wet road grip " + ("on." if enabled else "off."))

func _on_reset_weather_pressed() -> void:
	_reset_weather()
	_set_status("Weather reset.")

func _reset_weather() -> void:
	if _weather == null or not is_instance_valid(_weather): return
	if _weather.has_method("set_weather"):
		_weather.call("set_weather", 0)
	var defaults: Dictionary = {
		"time_of_day": starting_time_hours,
		"day_length_minutes": 0.0,
		"auto_weather": false,
		"cloud_speed": 1.0,
		"wind_heading_degrees": 40.0,
		"transition_seconds": 12.0,
		"moon_elongation_degrees": 165.0,
		"sun_yaw_degrees": 30.0,
	}
	for property_name: String in defaults:
		if _has_property(_weather, property_name):
			_weather.set(property_name, defaults[property_name])
	_sync_weather_ui()


func _build_fx_page(page: VBoxContainer) -> void:
	var cam_card := _add_card(page, "CAMERA EFFECTS")
	_auto_blur_toggle = _add_toggle(cam_card, "Speed Blur (Auto)", _auto_blur_enabled, _on_auto_blur_toggled)
	_blur_slider = _add_slider(cam_card, "Speed Blur Override", 0.0, 100.0, 5.0, _blur_amount * 100.0, "%.0f%%", _on_blur_changed)
	_chroma_slider = _add_slider(cam_card, "Chromatic Aberration", 0.0, 100.0, 5.0, _chroma_amount * 100.0, "%.0f%%", _on_chroma_changed)
	
	var color_card := _add_card(page, "COLOR GRADING")
	_sat_slider = _add_slider(color_card, "Saturation", 0.0, 200.0, 5.0, _sat_amount * 100.0, "%.0f%%", _on_sat_changed)
	_contrast_slider = _add_slider(color_card, "Contrast", 50.0, 150.0, 1.0, _contrast_amount * 100.0, "%.0f%%", _on_contrast_changed)

	var preset_btn := _make_button("CINEMATIC PRESET", true)
	preset_btn.pressed.connect(_on_preset_fx_pressed)
	color_card.add_child(preset_btn)

func _on_auto_blur_toggled(enabled: bool) -> void:
	_auto_blur_enabled = enabled
	if not enabled:
		_update_fx_shader()
	_save_settings()

func _on_blur_changed(value: float) -> void:
	_blur_amount = value / 100.0
	if not _auto_blur_enabled:
		_update_fx_shader()
	_save_settings()

func _on_chroma_changed(value: float) -> void:
	_chroma_amount = value / 100.0
	_update_fx_shader()
	_save_settings()

func _on_sat_changed(value: float) -> void:
	_sat_amount = value / 100.0
	_update_fx_shader()
	_save_settings()

func _on_contrast_changed(value: float) -> void:
	_contrast_amount = value / 100.0
	_update_fx_shader()
	_save_settings()

func _on_preset_fx_pressed() -> void:
	_auto_blur_enabled = true
	_auto_blur_toggle.set_pressed_no_signal(true)
	_chroma_amount = 0.15
	_sat_amount = 1.1
	_contrast_amount = 1.05
	_set_slider(_chroma_slider, 15.0)
	_set_slider(_sat_slider, 110.0)
	_set_slider(_contrast_slider, 105.0)
	_update_fx_shader()
	_save_settings()

func _build_engine_page(page: VBoxContainer) -> void:
	var preset_card := _add_card(page, "TUNING PRESETS")
	preset_card.add_child(_make_label(
		"One-tap full car setup. STOCK restores the car's original values.",
		11, TEXT_MUTED))
	var preset_grid := _make_grid(preset_card, 3)
	for preset_name: String in TUNING_PRESET_NAMES:
		var preset_btn := _make_button(preset_name, false)
		preset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		preset_btn.pressed.connect(_apply_tuning_preset.bind(preset_name))
		preset_grid.add_child(preset_btn)
		_preset_buttons.append(preset_btn)

	var engine_card := _add_card(page, "ENGINE")
	_add_car_slider(engine_card, "EN_DriveForce", "Drive force", 1.0, 40.0, 0.5, "%.1f")
	_add_car_slider(engine_card, "EN_RevUpSpeed", "Rev-up speed", 20.0, 400.0, 5.0, "%.0f")
	_add_car_slider(engine_card, "EN_RevDownSpeed", "Rev-down speed", 10.0, 200.0, 2.0, "%.0f")
	_add_car_slider(engine_card, "EN_IdleRPM", "Idle RPM", 400.0, 2000.0, 50.0, "%.0f")
	_add_car_slider(engine_card, "EN_MaxRPM", "Max RPM", 3000.0, 12000.0, 100.0, "%.0f")
	_add_car_slider(engine_card, "EN_EngineBraking", "Engine braking", 0.0, 1.0, 0.01, "%.2f")
	_add_car_toggle(engine_card, "EN_CanStall", "Engine can stall")
	_add_car_toggle(engine_card, "EN_CanOverRev", "Engine can over-rev")

	var launch_card := _add_card(page, "LAUNCH CONTROL")
	_add_car_toggle(launch_card, "EN_LaunchControl", "Launch control")
	_add_car_slider(launch_card, "EN_LaunchRPM", "Launch RPM", 1000.0, 6500.0, 50.0, "%.0f")
	_add_car_slider(launch_card, "EN_LaunchStrength", "Launch strength", 0.0, 1.0, 0.05, "%.2f")

	var fi_card := _add_card(page, "FORCED INDUCTION")
	_add_car_toggle(fi_card, "FI_Enabled", "Forced induction enabled")
	fi_card.add_child(_make_label("TYPE", 10, ACCENT))
	var type_grid := _make_grid(fi_card, 2)
	for i in range(FI_TYPE_NAMES.size()):
		var b := _make_button(FI_TYPE_NAMES[i], false)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_fi_type_pressed.bind(i))
		type_grid.add_child(b)
		_fi_buttons.append(b)
		_car_controls.append(b)
	_add_car_slider(fi_card, "TURBO_MaxBoostPSI", "Turbo max boost (PSI)", 0.0, 40.0, 0.5, "%.1f psi")
	_add_car_slider(fi_card, "SC_MaxBoostPSI", "Supercharger max boost (PSI)", 0.0, 30.0, 0.5, "%.1f psi")
	_add_car_slider(fi_card, "TURBO_SpoolRate", "Turbo spool rate", 0.01, 8.0, 0.05, "%.2f")
	_add_car_slider(fi_card, "TURBO_FullSpoolRPM", "Turbo full-spool RPM", 500.0, 12000.0, 100.0, "%.0f")

	var thermal_card := _add_card(page, "THERMAL")
	_add_car_toggle(thermal_card, "ENGT_Enabled", "Engine temperature simulation")
	_add_car_slider(thermal_card, "ENGT_AmbientTemperature", "Ambient temp (°C)", 0.0, 120.0, 1.0, "%.0f°C")
	_add_car_slider(thermal_card, "ENGT_HeatingRate", "Heating rate", 0.01, 2.0, 0.01, "%.2f")
	_add_car_slider(thermal_card, "ENGT_CoolingRate", "Cooling rate", 0.01, 2.0, 0.01, "%.2f")

func _build_drivetrain_page(page: VBoxContainer) -> void:
	var gearbox_card := _add_card(page, "GEARBOX")
	_add_car_slider(gearbox_card, "GB_FinalDriveRatio", "Final drive ratio", 1.0, 8.0, 0.05, "%.2f")
	_add_car_slider(gearbox_card, "GB_ShiftCooldown", "Shift cooldown", 0.0, 1.0, 0.01, "%.2f s")

	var clutch_card := _add_card(page, "CLUTCH")
	_add_car_toggle(clutch_card, "CLUTCH_Enabled", "Clutch simulation")
	_add_car_slider(clutch_card, "CLUTCH_MaxTorqueMultiplier", "Max torque multiplier", 0.25, 3.0, 0.05, "×%.2f")
	_add_car_slider(clutch_card, "CLUTCH_EngagementCurve", "Engagement curve", 0.5, 2.5, 0.05, "%.2f")
	_add_car_slider(clutch_card, "CLUTCH_HeatingRate", "Heating rate", 0.01, 2.0, 0.01, "%.2f")
	_add_car_slider(clutch_card, "CLUTCH_CoolingRate", "Cooling rate", 0.01, 1.0, 0.005, "%.3f")

	var shift_card := _add_card(page, "SHIFT BEHAVIOR")
	_add_car_toggle(shift_card, "SHIFT_Enabled", "Shift simulation")
	_add_car_slider(shift_card, "SHIFT_Duration", "Shift duration", 0.08, 0.6, 0.01, "%.2f s")
	_add_car_slider(shift_card, "SHIFT_TorqueCut", "Torque cut during shift", 0.0, 1.0, 0.01, "%.2f")
	_add_car_slider(shift_card, "SHIFT_RevMatchStrength", "Rev-match strength", 0.0, 1.0, 0.01, "%.2f")

	var diff_card := _add_card(page, "DIFFERENTIAL")
	_add_car_toggle(diff_card, "DIFF_Enabled", "Differential simulation")
	_add_car_slider(diff_card, "DIFF_GlobalPowerMultiplier", "Power lock multiplier", 0.25, 2.0, 0.01, "×%.2f")
	_add_car_slider(diff_card, "DIFF_GlobalCoastMultiplier", "Coast lock multiplier", 0.25, 2.0, 0.01, "×%.2f")
	_add_car_slider(diff_card, "DIFF_GlobalViscousMultiplier", "Viscous multiplier", 0.25, 3.0, 0.01, "×%.2f")

func _build_chassis_page(page: VBoxContainer) -> void:
	var tyre_card := _add_card(page, "TYRES (ALL WHEELS)")
	_add_wheel_slider(tyre_card, "TR_MDL_friction", "Tyre friction", 0.5, 2.0, 0.05, "%.2f")
	_add_wheel_slider(tyre_card, "TR_elasticity", "Tyre elasticity", 100.0, 5000.0, 50.0, "%.0f")
	_add_wheel_slider(tyre_card, "TR_dampening", "Tyre dampening", 5.0, 100.0, 1.0, "%.0f")
	_add_wheel_slider(tyre_card, "TR_spin_resistence_rate", "Spin resistance", 5.0, 50.0, 1.0, "%.0f")
	_add_wheel_slider(tyre_card, "DT_BrakeTorque", "Brake torque", 1.0, 20.0, 0.5, "%.1f")

	var susp_card := _add_card(page, "SUSPENSION (ALL WHEELS)")
	_add_wheel_slider(susp_card, "SUS_spring_stiffness", "Spring stiffness", 5.0, 200.0, 1.0, "%.0f")
	_add_wheel_slider(susp_card, "SUS_dampening", "Dampening", 0.5, 20.0, 0.25, "%.2f")
	_add_wheel_slider(susp_card, "SUS_rest_length", "Rest length", 0.1, 0.6, 0.01, "%.2f m")

	var assists_card := _add_card(page, "ASSISTS")
	_add_car_toggle(assists_card, "ASSIST_ABS", "Anti-lock brakes (ABS)")
	_add_car_toggle(assists_card, "ASSIST_TractionControl", "Traction control (TCS)")
	_add_car_toggle(assists_card, "ASSIST_ESC", "Stability control (ESC)")
	_add_car_toggle(assists_card, "DRIFT_Mode", "Drift mode")

	var aero_card := _add_card(page, "AERO")
	_add_car_toggle(aero_card, "AERO_Enabled", "Aerodynamics")
	_add_car_slider(aero_card, "AERO_DragCoefficient", "Drag coefficient", 0.0, 2.0, 0.01, "%.2f")
	_add_car_slider(aero_card, "AERO_DownforceCoefficient", "Downforce coefficient", 0.0, 5.0, 0.01, "%.2f")

	var crash_card := _add_card(page, "CRASH RESPONSE")
	_add_car_toggle(crash_card, "CRASH_Enabled", "Crash simulation")
	_add_car_slider(crash_card, "CRASH_MinImpact", "Min impact", 0.5, 20.0, 0.1, "%.1f")

	var physics_card := _add_card(page, "CHASSIS PHYSICS")
	_chassis_gravity_slider = _add_slider(physics_card, "Chassis gravity", 0.0, 2.0, 0.05, _original_gravity_scale, "×%.2f", _on_gravity_changed)
	_car_controls.append(_chassis_gravity_slider)

	var action_grid := _make_grid(physics_card, 2)
	var reset_spawn := _make_button("RESET TO SPAWN", true)
	reset_spawn.pressed.connect(_on_reset_car_spawn_pressed)
	action_grid.add_child(reset_spawn)
	_car_controls.append(reset_spawn)
	var reset_tuning := _make_button("RESET TUNING", false)
	reset_tuning.pressed.connect(_on_reset_car_tuning_pressed)
	action_grid.add_child(reset_tuning)
	_car_controls.append(reset_tuning)

func _place_fab() -> void:
	if _quick_button == null: return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var btn_size: Vector2 = _quick_button.get_combined_minimum_size().max(FAB_SIZE)
	var pos := Vector2(FAB_MARGIN, FAB_MARGIN)
	if _fab_ratio.x >= 0.0 and _fab_ratio.y >= 0.0:
		pos = _fab_ratio * vp - btn_size * 0.5
	else:
		match fab_corner:
			FabCorner.TOP_RIGHT: pos.x = vp.x - btn_size.x - FAB_MARGIN
			FabCorner.BOTTOM_LEFT: pos.y = vp.y - btn_size.y - FAB_MARGIN
			FabCorner.BOTTOM_RIGHT: pos = vp - btn_size - Vector2(FAB_MARGIN, FAB_MARGIN)
	_quick_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_quick_button.size = btn_size
	_move_fab_to(pos)

func _move_fab_to(pos: Vector2) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var btn_size: Vector2 = _quick_button.size
	pos.x = clampf(pos.x, FAB_MARGIN, maxf(vp.x - btn_size.x - FAB_MARGIN, FAB_MARGIN))
	pos.y = clampf(pos.y, FAB_MARGIN, maxf(vp.y - btn_size.y - FAB_MARGIN, FAB_MARGIN))
	_quick_button.position = pos

func _on_fab_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT: return
		if event.pressed:
			_fab_active = true
			_fab_moved = false
			_fab_press = event.global_position
			_fab_grab = event.global_position - _quick_button.global_position
		elif _fab_active:
			_fab_active = false
			if _fab_moved:
				var vp: Vector2 = get_viewport().get_visible_rect().size
				_fab_ratio = (_quick_button.position + _quick_button.size * 0.5) / vp
				_save_settings()
			else:
				_set_menu_open(true)
	elif event is InputEventMouseMotion and _fab_active:
		if not _fab_moved and event.global_position.distance_to(_fab_press) < FAB_DRAG_THRESHOLD: return
		_fab_moved = true
		_move_fab_to(event.global_position - _fab_grab)

func _layout_ui() -> void:
	_place_fab()
	if _panel == null: return
	var viewport_size := get_viewport().get_visible_rect().size
	var width: float = minf(clampf(viewport_size.x * 0.46, 300.0, 460.0), viewport_size.x - PANEL_MARGIN * 2.0)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -width - PANEL_MARGIN
	_panel.offset_right = -PANEL_MARGIN
	_panel.offset_top = PANEL_MARGIN
	_panel.offset_bottom = -PANEL_MARGIN

func _set_tab(index: int) -> void:
	for i in range(_pages.size()):
		_pages[i].visible = i == index
		_apply_tab_style(_tab_buttons[i], i == index)
	if _scroll != null: _scroll.scroll_vertical = 0
	if index == 1: _refresh_fi_buttons()
	call_deferred("_sync_touch_scrollbar")

func _set_menu_open(open: bool) -> void:
	if _panel == null: return
	if open == _menu_open: return
	_menu_open = open
	if _quick_button != null: _quick_button.visible = not open
	if _panel_tween != null and _panel_tween.is_valid(): _panel_tween.kill()
	var slide: float = _panel.size.x + PANEL_MARGIN * 2.0
	if open:
		_try_find_weather()
		_sync_weather_ui()
		_sync_car_ui()
		_layout_ui()
		call_deferred("_sync_touch_scrollbar")
		_panel.visible = true
		_backdrop.visible = true
		_backdrop.modulate.a = 0.0
		_panel.modulate.a = 0.0
		var rest_x: float = _panel.position.x
		_panel.position.x = rest_x + slide
		_panel_tween = create_tween().set_parallel(true)
		_panel_tween.tween_property(_panel, "position:x", rest_x, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_panel_tween.tween_property(_panel, "modulate:a", 1.0, 0.15)
		_panel_tween.tween_property(_backdrop, "modulate:a", 1.0, 0.2)
		_was_tree_paused = get_tree().paused
		_changed_pause_state = pause_game_when_open and not _was_tree_paused
		if _changed_pause_state: get_tree().paused = true
	else:
		if _changed_pause_state: get_tree().paused = false
		_changed_pause_state = false
		_save_settings()
		_panel_tween = create_tween().set_parallel(true)
		_panel_tween.tween_property(_panel, "position:x", _panel.position.x + slide, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		_panel_tween.tween_property(_backdrop, "modulate:a", 0.0, 0.16)
		_panel_tween.chain().tween_callback(_finish_close)

func _finish_close() -> void:
	if _menu_open: return
	_panel.visible = false
	_backdrop.visible = false
	_layout_ui()

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_set_menu_open(false)
	elif event is InputEventScreenTouch and event.pressed:
		_set_menu_open(false)

func _on_speed_changed(value: float) -> void:
	Engine.set_meta("sandbox_game_speed", value)
	Engine.time_scale = value
	_set_status("Game speed ×%.2f." % value)

func _dusk_factor(hours: float) -> float:
	var h: float = fposmod(hours, 24.0)
	var dawn: float = 1.0 - clampf(absf(h - 6.0) / 2.4, 0.0, 1.0)
	var sunset: float = 1.0 - clampf(absf(h - 18.0) / 2.4, 0.0, 1.0)
	return smoothstep(0.0, 1.0, maxf(dawn, sunset))

func _refresh_fi_buttons() -> void:
	var current: int = 0
	if _car_node != null and is_instance_valid(_car_node) and _has_property(_car_node, "FI_Type"):
		var value: Variant = _car_node.get("FI_Type")
		if value != null: current = int(value)
	current = clampi(current, 0, FI_TYPE_NAMES.size() - 1)
	for i in range(_fi_buttons.size()):
		_apply_tab_style(_fi_buttons[i], i == current)

func _on_fi_type_pressed(type_index: int) -> void:
	if _car_node == null or not is_instance_valid(_car_node) or not _has_property(_car_node, "FI_Type"): return
	if type_index < 0 or type_index >= FI_TYPE_NAMES.size(): return
	_car_node.set("FI_Type", type_index)
	_clear_active_preset()
	_refresh_fi_buttons()
	_set_status("Forced induction: " + FI_TYPE_NAMES[type_index] + ".")

func _make_soft_circle() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 32
	texture.height = 32
	return texture

func _on_gravity_changed(value: float) -> void:
	if _car_rigid_body != null and is_instance_valid(_car_rigid_body):
		_car_rigid_body.gravity_scale = value
	_clear_active_preset()

func _on_reset_car_spawn_pressed() -> void:
	if _car_node == null or not is_instance_valid(_car_node) or _car_rigid_body == null or not is_instance_valid(_car_rigid_body): return
	_car_rigid_body.freeze = false
	_teleport_car(_car_start_transform, false)
	if _has_property(_car_node, "EN_IdleRPM") and _has_property(_car_node, "rpm"):
		var idle: Variant = _car_node.get("EN_IdleRPM")
		if idle != null: _car_node.set("rpm", float(idle))
	_set_status("Car reset to spawn.")

func _on_reset_car_tuning_pressed() -> void:
	if _car_node == null or not is_instance_valid(_car_node): return
	_apply_tuning_preset("STOCK")
	_set_status("Car tuning reset to defaults.")

func _teleport_car(target: Transform3D, keep_linear_velocity: bool) -> void:
	if _car_rigid_body == null: return
	var body_rid: RID = _car_rigid_body.get_rid()
	var linear: Vector3 = _car_rigid_body.linear_velocity if keep_linear_velocity else Vector3.ZERO
	PhysicsServer3D.body_set_state(body_rid, PhysicsServer3D.BODY_STATE_TRANSFORM, target)
	PhysicsServer3D.body_set_state(body_rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, linear)
	PhysicsServer3D.body_set_state(body_rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	_car_rigid_body.sleeping = false

func _update_car_controls() -> void:
	var has_car := _car_node != null and is_instance_valid(_car_node)
	var has_wheels := false
	if has_car and _has_property(_car_node, "wheels"):
		var wheels_arr: Variant = _car_node.get("wheels")
		if wheels_arr is Array and wheels_arr.size() > 0: has_wheels = true
	for control in _car_controls: _set_control_enabled(control, has_car)
	for control in _wheel_controls: _set_control_enabled(control, has_wheels)

func _set_control_enabled(control: Control, enabled: bool) -> void:
	if control is BaseButton: (control as BaseButton).disabled = not enabled
	elif control is Slider: (control as Slider).editable = enabled
	control.modulate.a = 1.0 if enabled else 0.45

func _on_reset_world_pressed() -> void:
	Engine.time_scale = 1.0
	Engine.set_meta("sandbox_game_speed", 1.0)
	_reset_weather()
	_set_status("World settings returned to their defaults.")

func _add_card(parent: Control, title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = CARD_BG
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.border_color = Color(1.0, 1.0, 1.0, 0.05)
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 11)
	margin.add_theme_constant_override("margin_right", 11)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_bottom", 10)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)
	if title != "": box.add_child(_make_label(title, 10, ACCENT))
	return box

func _make_grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(grid)
	return grid

func _add_preset_button(parent: GridContainer, title: String, hour: float) -> void:
	var button := _make_button(title, false)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)

func _add_toggle(parent: Control, text_value: String, initial: bool, on_toggle: Callable) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = text_value
	toggle.button_pressed = initial
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.add_theme_font_size_override("font_size", 13)
	toggle.add_theme_color_override("font_color", TEXT_MAIN)
	toggle.toggled.connect(on_toggle)
	parent.add_child(toggle)
	return toggle

func _add_slider(parent: Control, title: String, minimum: float, maximum: float, step_value: float, initial: float, fmt: String, on_change: Callable) -> HSlider:
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 2)
	parent.add_child(block)
	var head := HBoxContainer.new()
	block.add_child(head)
	var name_label := _make_label(title, 13, TEXT_MAIN)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var value_label := _make_label(fmt % initial, 13, ACCENT)
	head.add_child(value_label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step_value
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.scrollable = false          # mouse wheel over a slider scrolls the page instead of changing the value
	slider.set_meta("value_label", value_label)
	slider.set_meta("fmt", fmt)
	_style_slider(slider)
	slider.value_changed.connect(func(value: float) -> void:
		value_label.text = fmt % value
		on_change.call(value)
	)
	block.add_child(slider)
	return slider

func _set_slider(slider: HSlider, value: float) -> void:
	if slider == null: return
	slider.set_value_no_signal(value)
	if slider.has_meta("value_label"):
		var value_label := slider.get_meta("value_label") as Label
		value_label.text = (slider.get_meta("fmt") as String) % value

func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.16, 0.19, 0.25, 1.0)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 3.0
	fill.content_margin_bottom = 3.0
	var fill_hot := fill.duplicate() as StyleBoxFlat
	fill_hot.bg_color = Color(1.0, 0.5, 0.2, 1.0)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hot)
	if _knob_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.86, 1.0])
		gradient.colors = PackedColorArray([Color(1.0, 0.93, 0.86, 1.0), Color(1.0, 0.93, 0.86, 1.0), Color(1.0, 0.93, 0.86, 0.0)])
		var knob := GradientTexture2D.new()
		knob.gradient = gradient
		knob.fill = GradientTexture2D.FILL_RADIAL
		knob.fill_from = Vector2(0.5, 0.5)
		knob.fill_to = Vector2(1.0, 0.5)
		knob.width = 28
		knob.height = 28
		_knob_texture = knob
	slider.add_theme_icon_override("grabber", _knob_texture)
	slider.add_theme_icon_override("grabber_highlight", _knob_texture)
	slider.add_theme_icon_override("grabber_disabled", _knob_texture)
	slider.custom_minimum_size = Vector2(0, 32)   # a bit taller: easier to hit with a thumb

func _make_label(text_value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _make_button(text_value: String, accent: bool) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(0.0, 38.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", TEXT_MAIN)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", TEXT_MUTED)
	_apply_button_style(button, accent)
	return button

func _apply_button_style(button: Button, accent: bool) -> void:
	var normal := _make_button_style(ACCENT if accent else Color(0.13, 0.16, 0.21, 1.0), 9, false)
	var hover := _make_button_style(Color(1.0, 0.47, 0.17, 1.0) if accent else Color(0.19, 0.23, 0.30, 1.0), 9, true)
	var pressed := _make_button_style(Color(0.82, 0.28, 0.035, 1.0) if accent else Color(0.08, 0.10, 0.14, 1.0), 9, true)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("disabled", _make_button_style(Color(0.08, 0.10, 0.13, 0.9), 9, false))

func _apply_tab_style(button: Button, active: bool) -> void:
	_apply_button_style(button, active)
	if not active:
		var idle := StyleBoxFlat.new()
		idle.bg_color = Color(0, 0, 0, 0)
		idle.set_corner_radius_all(9)
		button.add_theme_stylebox_override("normal", idle)

func _make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.075, 0.96)
	style.border_color = PANEL_BORDER
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(18)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.5)
	style.shadow_size = 18
	return style

func _make_button_style(background: Color, radius: int, bordered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_corner_radius_all(radius)
	if bordered:
		style.border_color = Color(1.0, 0.48, 0.19, 0.55)
		style.set_border_width_all(1)
	return style

func _make_fab_style(background: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_corner_radius_all(22)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style

func _set_status(message: String) -> void:
	if _status_label != null:
		_status_label.text = message
