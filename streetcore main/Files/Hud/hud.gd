extends Control
class_name HUD

@export var race_manager_path: NodePath
@export_range(2.0, 30.0, 1.0) var minimap_fps: float = 15.0

@onready var tachometer: Tachometer = %Tachometer
@onready var speed_label: Label = %SpeedLabel
@onready var lap_label: Label = %LapLabel
@onready var pos_label: Label = %PosLabel
@onready var timer_label: Label = %TimerLabel
@onready var best_lap_label: Label = %BestLapLabel
@onready var nitro_bar: ProgressBar = %NitroBar
@onready var tyre_wear_bar: ProgressBar = %TyreWearBar
@onready var abs_label: Label = %AbsLabel
@onready var tcs_label: Label = %TcsLabel
@onready var esc_label: Label = %EscLabel
@onready var _minimap_viewport: SubViewport = %MinimapViewport

const ASSIST_DIM_COLOR := Color(1, 1, 1, 0.4)
const ABS_ACTIVE_COLOR := Color(1, 0.75, 0.1, 1.0)
const TCS_ACTIVE_COLOR := Color(1, 0.75, 0.1, 1.0)
const ESC_ACTIVE_COLOR := Color(1, 0.3, 0.25, 1.0)
const WEAR_LOW_COLOR := Color(0, 0.83, 1, 1.0)
const WEAR_HIGH_COLOR := Color(1, 0.3, 0.2, 1.0)

var race_manager: RaceManager
var _minimap_timer: float = 0.0

func _ready() -> void:
	if not race_manager_path.is_empty():
		race_manager = get_node_or_null(race_manager_path) as RaceManager
	if race_manager == null:
		var candidates := get_tree().get_nodes_in_group("race_manager")
		if not candidates.is_empty():
			race_manager = candidates[0] as RaceManager
	
	%BottomCenterBox.visible = false
	%PosPanel.visible = false
	set_assist_active(false, false, false)
	
	_minimap_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_minimap_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_minimap_viewport.use_taa = false
	_minimap_viewport.positional_shadow_atlas_size = 0
	_minimap_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE  # first frame, so it isn't empty
	%MinimapDisplay.texture = _minimap_viewport.get_texture()

func _process(delta: float) -> void:
	_minimap_timer += delta
	if _minimap_timer >= 1.0 / minimap_fps:
		_minimap_timer = 0.0
		_minimap_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func update_speed(kmh: float, rpm: float, gear: String) -> void:
	speed_label.text = str(int(round(kmh)))
	tachometer.set_rpm(rpm)
	tachometer.set_gear(gear)

func update_lap(current_lap: int, total_laps: int) -> void:
	lap_label.text = "LAP %d / %d" % [current_lap, total_laps]

func update_position(place: int, total_racers: int) -> void:
	%PosPanel.visible = true
	pos_label.text = "%d/%d\nPOS" % [place, total_racers]

func update_timer(seconds: float) -> void:
	timer_label.text = _format_time(seconds)

func update_best_lap(seconds: float) -> void:
	var has_time: bool = seconds > 0.0 and seconds != INF
	best_lap_label.text = "BEST LAP: %s" % (_format_time(seconds) if has_time else "--:--")

func set_nitro(value_0_to_1: float) -> void:
	%BottomCenterBox.visible = true
	nitro_bar.value = clamp(value_0_to_1, 0.0, 1.0) * nitro_bar.max_value

func set_tyre_wear(average_wear: float, max_wear: float) -> void:
	var w: float = clamp(max_wear, 0.0, 1.0)
	tyre_wear_bar.value = (1.0 - w) * tyre_wear_bar.max_value
	var fill := tyre_wear_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill:
		fill.bg_color = WEAR_LOW_COLOR.lerp(WEAR_HIGH_COLOR, w)

func set_assist_active(abs_active: bool, tcs_active: bool, esc_active: bool) -> void:
	abs_label.modulate = ABS_ACTIVE_COLOR if abs_active else ASSIST_DIM_COLOR
	tcs_label.modulate = TCS_ACTIVE_COLOR if tcs_active else ASSIST_DIM_COLOR
	esc_label.modulate = ESC_ACTIVE_COLOR if esc_active else ASSIST_DIM_COLOR

func _format_time(seconds: float) -> String:
	var whole: int = int(seconds)
	var mins: int = whole / 60
	var secs: int = whole % 60
	var ms: int = int((seconds - whole) * 100)
	return "%02d:%02d.%02d" % [mins, secs, ms]

# Call this function to connect the HUD to your physics script's signals
func set_car(car: SVD_BODY) -> void:
	if car == null:
		return
	
	# Connect drivetrain, engine, and gear telemetry
	if not car.telemetry_updated.is_connected(self.update_speed):
		car.telemetry_updated.connect(self.update_speed)
		
	# Connect ABS, TCS, and ESC assistance telemetry
	if not car.assist_telemetry_updated.is_connected(self.set_assist_active):
		car.assist_telemetry_updated.connect(self.set_assist_active)
		
	# Connect tyre wear and tyre telemetry
	if not car.tyre_telemetry_updated.is_connected(self.set_tyre_wear):
		car.tyre_telemetry_updated.connect(self.set_tyre_wear)
