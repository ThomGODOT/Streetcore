@icon("res://icon.svg")
class_name AICarMasterController2
extends VehicleBody3D

## Hunt mode events
signal hunt_phase_changed(new_phase: int)
signal hunt_target_hit(who: Node3D)
signal hunt_target_busted(who: Node3D)
signal hunt_target_lost

enum AIState {
	DRIVING_RACING,
	DRIVING_OVERTAKING,
	DRIVING_DEFENDING,
	DRIFTING_CORNER,
	SPIN_OUT_RECOVERY,
	RECOVERY_REVERSE,
	ESCAPE_OBSTACLE,
	AUTO_RESET
}

enum PersonalityProfile {
	BALANCED,
	AGGRESSIVE,
	DEFENSIVE,
	ERRATIC,
	APEX_HUNTER
}

enum SurfaceType {
	ASPHALT_DRY,
	ASPHALT_WET,
	GRAVEL,
	GRASS,
	ICE,
	OFFROAD
}

enum HuntPhase {
	DORMANT,
	PURSUE,
	SEARCH
}

enum HuntTactic {
	CHASE,
	INTERCEPT,
	FLANK_RIGHT,
	FLANK_LEFT,
	BLOCK,
	PIT,
	REPOSITION
}

## Every car that can hunt, so they can alert each other and split up (chase / flank / block).
static var _hunters: Array[AICarMasterController2] = []

# ------------------------------------------------------------------------------
# TUNING CONSTANTS (state machine / path search)
# ------------------------------------------------------------------------------
const PATH_SEARCH_BACK: float = 15.0 ## Windowed closest-offset search: meters behind the last known offset
const PATH_SEARCH_FORWARD: float = 45.0 ## ...and meters ahead of it
const PATH_SEARCH_STEP: float = 1.5
const PATH_REFINE_STEP: float = 0.25
const PATH_LOST_DISTANCE: float = 30.0 ## If the windowed search ends further than this, fall back to a full search

const DRIFT_MAX_DURATION: float = 2.2
const DRIFT_MIN_DURATION: float = 0.6
const DRIFT_COOLDOWN: float = 3.0

const REVERSE_MAX_DISTANCE: float = 4.0
const REVERSE_MAX_TIME: float = 1.8
const ESCAPE_MAX_TIME: float = 1.2
const LANE_HOLD_AFTER_ESCAPE: float = 2.5
const LANE_LOCK_OVERTAKE: float = 1.0

const WRONG_WAY_RESET_TIME: float = 4.0
const WRONG_WAY_MAX_SPEED: float = 10.0
const PLAYER_TARGET_RETRY_INTERVAL: float = 0.5 ## Retry briefly because the player is created by CarSpawner at runtime.

@export_group("Direction & Orientation")
@export var invert_forward_direction: bool = false
## DEPRECATED - no longer used. The path's direction of travel and its right-hand side are now computed from the
## path itself (it always runs toward increasing offset, so draw your Path3D in the direction of travel), so
## there is no sign convention left to flip. Kept only so existing scenes still load.
@export var invert_path_direction: bool = false
@export var spawn_grace_period: float = 3.0

@export_group("Performance & Specs")
@export_range(100.0, 5000.0, 10.0) var base_engine_force: float = 1800.0
@export_range(10.0, 300.0, 5.0) var base_brake_force: float = 80.0
@export_range(10.0, 120.0, 1.0) var max_speed_mps: float = 55.0 # ~198 km/h
@export_range(0.1, 1.0, 0.01) var max_steer_angle_rad: float = deg_to_rad(32.0)
@export_range(0.01, 0.5, 0.01) var steer_speed_interp: float = 0.08 ## Lower = smoother steering
@export_range(0.0, 5.0, 0.1) var steer_deadzone_degrees: float = 1.8 ## Deadzone angle to stop straight-line jitter
@export_range(0.1, 10.0, 0.1) var steering_pid_kp: float = 2.2
@export_range(0.0, 2.0, 0.01) var steering_pid_ki: float = 0.01
@export_range(0.0, 2.0, 0.01) var steering_pid_kd: float = 0.25

@export_group("Personality & Mistakes")
@export var driver_profile: PersonalityProfile = PersonalityProfile.BALANCED
@export_range(0.0, 1.0, 0.05) var aggression_factor: float = 0.5
## How often this driver makes a steering mistake (0 = never, 1 = constantly).
@export_range(0.0, 1.0, 0.05) var mistake_frequency: float = 0.2
@export_range(0.0, 0.2, 0.005) var max_mistake_steer_offset: float = deg_to_rad(5.0)
@export var noise_seed: int = 1337
## If true every AI car gets its own noise stream (seed is mixed with the node path) so cars don't all wobble in sync.
@export var randomize_noise_per_car: bool = true

@export_group("Navigation & Path Target")
@export var race_path: Path3D
@export var target_chase_vehicle: SVD_BODY

@export var chase_player_when_close: bool = true
@export_range(5.0, 80.0, 1.0) var base_look_ahead_distance: float = 25.0
@export_range(0.0, 10.0, 0.5) var track_width_meters: float = 8.0

@export_group("5. Dynamic Overtaking & Adaptive Cruise Control (ACC)")
@export_range(3.0, 20.0, 0.5) var min_following_gap_meters: float = 7.0
@export_range(1.0, 10.0, 0.5) var lane_change_smoothness: float = 3.5
## true = when the player is right behind, slide in front of him (block). false = old behaviour (move away from him).
@export var defend_blocks_attacker: bool = true

@export_group("6. Advanced Tactical Mechanics")
@export var enable_drs: bool = true
@export var enable_abs: bool = true
@export var enable_grudge_system: bool = true
## Connects body_entered so collisions with other cars feed the grudge system automatically.
@export var auto_detect_collisions: bool = true
@export var enable_blue_flag_yielding: bool = false
@export var allow_handbrake_drifts: bool = false
@export_range(0.0, 1.0, 0.05) var drift_min_aggression: float = 0.6
@export_range(0.05, 1.0, 0.05) var handbrake_friction_scale: float = 0.35

@export_group("Sensors & Raycasts")
@export var ray_front_center: RayCast3D
@export var ray_front_left_inner: RayCast3D
@export var ray_front_right_inner: RayCast3D
@export var ray_front_left_outer: RayCast3D
@export var ray_front_right_outer: RayCast3D
@export var ray_side_left: RayCast3D
@export var ray_side_right: RayCast3D
@export var ray_rear_center: RayCast3D
@export var ray_ground_sensor: RayCast3D
@export_range(5.0, 50.0, 1.0) var front_ray_length: float = 30.0

@export_group("Physics & Dynamic Grip")
@export_range(0.1, 2.0, 0.05) var dry_asphalt_grip: float = 1.0
@export_range(0.3, 3.0, 0.05) var cornering_grip_g: float = 1.0
@export_range(0.00001, 0.001, 0.00001) var wear_rate_per_meter: float = 0.00008
@export_range(1.0, 10.0, 0.5) var drift_wear_multiplier: float = 5.0
## Tires never wear below this fraction of full grip (1.0 = no wear loss). Keeps AI pace from collapsing in long races.
@export_range(0.1, 1.0, 0.05) var min_tire_grip_life: float = 0.4
@export_range(0.0, 1.0, 0.05) var tcs_slip_threshold: float = 0.25

@export_group("Pace & Rubberbanding")
@export var enable_rubberbanding: bool = true
@export_range(10.0, 200.0, 5.0) var rubberband_max_distance: float = 100.0
@export_range(0.5, 1.5, 0.05) var min_rubberband_scale: float = 0.8
@export_range(1.0, 2.0, 0.05) var max_rubberband_scale: float = 1.35

@export_group("Recovery")
@export_range(10.0, 200.0, 5.0) var off_track_reset_distance: float = 40.0
@export_range(1.0, 15.0, 0.5) var off_track_reset_time: float = 4.0
## A car/wall closer than this behind us blocks reversing.
@export_range(2.0, 10.0, 0.5) var reverse_clearance_meters: float = 4.0

@export_group("7. Hunt / Pursuit Mode")
## Master switch. When on, this car can hunt target_chase_vehicle (the player) instead of racing the path.
@export var enable_hunt_mode: bool = false
## true = hunt from the very start. false = race normally until the player is noticed.
@export var hunt_always_active: bool = false
@export_range(10.0, 400.0, 5.0) var hunt_detect_range: float = 120.0 ## Needs line of sight
@export_range(5.0, 100.0, 1.0) var hunt_hearing_range: float = 35.0 ## Notices the player through walls
@export_range(20.0, 600.0, 5.0) var hunt_lose_range: float = 220.0
@export_range(1.0, 20.0, 0.5) var hunt_lose_time: float = 6.0 ## Seconds out of range / sight before giving up the chase
@export_range(2.0, 60.0, 1.0) var hunt_search_time: float = 14.0 ## Seconds spent searching before going back to racing
@export_range(0.0, 400.0, 5.0) var hunt_alert_radius: float = 150.0 ## Other hunters this close join the chase
@export_flags_3d_physics var hunt_los_mask: int = 1
@export_range(0.0, 1.0, 0.05) var hunt_aggression: float = 0.7
@export_range(0.0, 0.1, 0.005) var hunt_escalation_per_second: float = 0.01 ## Gets angrier the longer the chase lasts
@export var hunt_allow_pit: bool = true
@export_range(5.0, 40.0, 1.0) var hunt_pit_range: float = 16.0
@export_range(1.0, 20.0, 0.5) var hunt_pit_cooldown: float = 5.0 ## After a hit it backs off, then goes again
@export_range(3.0, 25.0, 0.5) var hunt_reposition_gap: float = 9.0
@export_range(10.0, 150.0, 5.0) var hunt_intercept_distance: float = 45.0
@export_range(0.5, 5.0, 0.1) var hunt_max_lead_time: float = 2.5
@export_range(2.0, 20.0, 0.5) var hunt_flank_offset: float = 7.0
@export_range(5.0, 60.0, 1.0) var hunt_block_distance: float = 22.0
@export_range(0.5, 1.5, 0.05) var hunt_speed_scale: float = 1.0
@export_range(3.0, 40.0, 1.0) var hunt_corner_speed: float = 12.0
@export_range(2.0, 15.0, 0.5) var hunt_min_speed: float = 5.0
@export_range(10.0, 300.0, 5.0) var hunt_rubber_band_distance: float = 80.0
@export_range(0.0, 1.0, 0.05) var hunt_rubber_band_boost: float = 0.25
@export_range(2.0, 15.0, 0.5) var hunt_busted_range: float = 6.0
@export_range(0.5, 10.0, 0.5) var hunt_busted_speed: float = 4.0 ## Player slower than this and close = busted
@export_range(0.5, 10.0, 0.5) var hunt_busted_time: float = 3.0
## Path around walls with a NavigationAgent3D (needs a baked navmesh). Falls back to driving straight at the target.
@export var hunt_use_navigation: bool = false
@export_range(0.1, 2.0, 0.05) var hunt_nav_repath_time: float = 0.4

@export_group("Debug Visualizers")
@export var draw_debug_gizmos: bool = false
@export var debug_label_3d: Label3D

var handbrake: bool = false

class CustomPIDController:
	var kp: float = 0.0
	var ki: float = 0.0
	var kd: float = 0.0
	var integral: float = 0.0
	var previous_error: float = 0.0
	var output_min: float = -1.0
	var output_max: float = 1.0
	var filtered_derivative: float = 0.0
	var has_previous: bool = false

	func _init(p: float, i: float, d: float, min_val: float = -1.0, max_val: float = 1.0) -> void:
		kp = p
		ki = i
		kd = d
		output_min = min_val
		output_max = max_val

	func update(error: float, delta: float) -> float:
		if delta <= 0.0:
			return 0.0
		# FIX: after reset() previous_error was 0, so the first update produced a giant derivative kick.
		if not has_previous:
			previous_error = error
			has_previous = true
		var derivative: float = (error - previous_error) / delta
		previous_error = error

		filtered_derivative = lerpf(filtered_derivative, derivative, clampf(delta * 20.0, 0.0, 1.0))
		var unsaturated: float = kp * error + ki * integral + kd * filtered_derivative
		var pinned_high: bool = unsaturated >= output_max and error > 0.0
		var pinned_low: bool = unsaturated <= output_min and error < 0.0
		if not pinned_high and not pinned_low:
			integral += error * delta
		if ki > 0.0:
			var integral_limit: float = maxf(absf(output_min), absf(output_max)) / ki
			integral = clampf(integral, -integral_limit, integral_limit)
		else:
			integral = 0.0
		var output: float = kp * error + ki * integral + kd * filtered_derivative
		return clampf(output, output_min, output_max)

	func reset() -> void:
		integral = 0.0
		previous_error = 0.0
		filtered_derivative = 0.0
		has_previous = false

class DynamicTireModel:
	var wear_life: float = 1.0
	var min_wear_life: float = 0.4
	var temperature_celsius: float = 25.0
	var optimal_temp_celsius: float = 85.0
	var current_friction_coefficient: float = 1.0

	func reset() -> void:
		wear_life = 1.0
		temperature_celsius = maxf(temperature_celsius, 40.0)

	func update_tire_physics(distance_moved: float, slip_angle: float, surface_coeff: float, wear_rate: float, drift_mult: float, delta: float) -> void:
		if delta <= 0.0:
			return
		var distance_per_second: float = distance_moved / delta
		var heat_generated: float = (slip_angle * 30.0 + distance_per_second * 0.15) * delta
		var cooling: float = (temperature_celsius - 25.0) * 0.15 * delta
		temperature_celsius = clampf(temperature_celsius + heat_generated - cooling, 10.0, 180.0)

		var temp_efficiency: float = clampf(1.0 - absf(temperature_celsius - optimal_temp_celsius) * 0.004, 0.6, 1.1)
		var wear_factor: float = 1.0 + (slip_angle * drift_mult)
		wear_life = maxf(min_wear_life, wear_life - (distance_moved * wear_rate * wear_factor))
		current_friction_coefficient = surface_coeff * wear_life * temp_efficiency

var path_curve: Curve3D
var current_path_offset: float = 0.0
var path_total_length: float = 0.0
var target_lane_offset: float = 0.0
var current_lane_offset: float = 0.0
var apex_lateral_shift: float = 0.0

var current_state: AIState = AIState.DRIVING_RACING
var speed_pid: CustomPIDController = CustomPIDController.new(1.8, 0.05, 0.12, -1.0, 1.0)
var steering_pid: CustomPIDController = CustomPIDController.new(2.2, 0.01, 0.25, -1.0, 1.0)
var tire_model: DynamicTireModel = DynamicTireModel.new()
var wheel_base_friction: Dictionary = {}

var noise_generator: FastNoiseLite = FastNoiseLite.new()
var noise_time_accumulator: float = 0.0

var current_speed_mps: float = 0.0
var target_speed_mps: float = 0.0
var current_surface: SurfaceType = SurfaceType.ASPHALT_DRY
var surface_friction_coeff: float = 1.0
var calculated_slip_angle: float = 0.0
var calculated_sideslip: float = 0.0
var _path_distance: float = 0.0
var offtrack_timer: float = 0.0
var recovery_streak: int = 0
var recovery_streak_timer: float = 0.0
var _horizon_cache: float = 40.0
var _horizon_timer: float = 0.0
var _wheels: Array[VehicleWheel3D] = []
var _avoidance_sensors: Array[Dictionary] = []

var current_stress: float = 0.0
var is_drs_active: bool = false
var abs_pulse_timer: float = 0.0
var grudge_table: Dictionary = {}
var escape_clear_side: float = 1.0 ## +1 = the RIGHT side is clear (same convention as lane offsets), -1 = LEFT is clear
var smoothed_avoidance_steer: float = 0.0

var uptime_timer: float = 0.0
var upside_down_timer: float = 0.0
var stuck_timer: float = 0.0
var spin_out_timer: float = 0.0
var state_duration_timer: float = 0.0
var drift_timer: float = 0.0
var drift_cooldown_timer: float = 0.0
var lane_hold_timer: float = 0.0
var wrong_way_timer: float = 0.0
var recovery_start_position: Vector3 = Vector3.ZERO
var _player_target_retry_timer: float = 0.0

var is_tcs_active: bool = false
var is_drafting: bool = false
var is_boxed_in: bool = false
var is_wrong_way: bool = false

## Set false to hold the car on the grid (countdown). Use set_racing_enabled().
var racing_enabled: bool = true

# Path frame of THIS car, refreshed every physics frame
var path_center_global: Vector3 = Vector3.ZERO
var path_right_global: Vector3 = Vector3.RIGHT
var path_lateral_position: float = 0.0 ## + = right of the path center line
var _offset_hint_valid: bool = false

# Player position expressed in the path frame
var _player_path_offset: float = 0.0
var _player_hint_valid: bool = false
var player_gap_valid: bool = false
var track_gap_to_player: float = 0.0 ## along the track: + = player is ahead of us, - = behind us
var player_path_lateral: float = 0.0

var debug_path_samples: Array[Vector3] = []
var debug_target_pos: Vector3 = Vector3.ZERO
var debug_predicted_intercept: Vector3 = Vector3.ZERO
var debug_ray_hit_points: Array[Vector3] = []

# Hunt mode runtime state
var _hunt_phase: HuntPhase = HuntPhase.DORMANT
var _hunt_tactic: HuntTactic = HuntTactic.CHASE
var _hunt_top_speed: float = 40.0
var _hunt_nav: NavigationAgent3D
var _hunt_excepted_target: CollisionObject3D
var _hunt_last_known: Vector3 = Vector3.ZERO
var _hunt_last_t_pos: Vector3 = Vector3.ZERO
var _hunt_has_last_pos: bool = false
var _hunt_est_vel: Vector3 = Vector3.ZERO
var _hunt_t_vel: Vector3 = Vector3.ZERO
var _hunt_t_speed: float = 0.0
var _hunt_t_fwd: Vector3 = Vector3.FORWARD
var _hunt_t_right: Vector3 = Vector3.RIGHT
var _hunt_los: bool = false
var _hunt_next_los: float = 0.0
var _hunt_nav_direct: bool = true
var _hunt_next_nav_update: float = 0.0
var _hunt_chase_time: float = 0.0
var _hunt_lost_timer: float = 0.0
var _hunt_busted_timer: float = 0.0
var _hunt_pit_ready_time: float = 0.0
var _hunt_search_timer: float = 0.0
var _hunt_search_point: Vector3 = Vector3.ZERO
var _hunt_next_search_pick: float = 0.0

# ------------------------------------------------------------------------------
# PUBLIC API (call these from your RaceManager / countdown)
# ------------------------------------------------------------------------------
func set_racing_enabled(enabled: bool) -> void:
	racing_enabled = enabled

func set_race_path(new_path: Path3D) -> void:
	race_path = new_path
	_validate_and_cache_path()

func reset_tires() -> void:
	tire_model.reset()

# ------------------------------------------------------------------------------
# BASIC HELPERS
# ------------------------------------------------------------------------------
func _get_vehicle_forward() -> Vector3:
	var fwd: Vector3 = -global_transform.basis.z
	return -fwd if invert_forward_direction else fwd

func _get_vehicle_right() -> Vector3:
	var rgt: Vector3 = global_transform.basis.x
	return -rgt if invert_forward_direction else rgt

func _is_driving_state(state: AIState) -> bool:
	return state == AIState.DRIVING_RACING or state == AIState.DRIVING_OVERTAKING or state == AIState.DRIVING_DEFENDING

func _ray_distance(ray: RayCast3D) -> float:
	if not is_instance_valid(ray) or not ray.is_colliding():
		return INF
	return ray.global_position.distance_to(ray.get_collision_point())

func _get_wrapped_path_offset(raw_offset: float) -> float:
	if path_total_length <= 0.0:
		return 0.0
	return fmod(fmod(raw_offset, path_total_length) + path_total_length, path_total_length)

func _path_tangent_at_offset(offset: float) -> Vector3:
	if not path_curve or not race_path or path_total_length <= 0.0:
		return _get_vehicle_forward()
	var p0: Vector3 = path_curve.sample_baked(_get_wrapped_path_offset(offset))
	var p1: Vector3 = path_curve.sample_baked(_get_wrapped_path_offset(offset + 2.0))
	var local_dir: Vector3 = p1 - p0
	if local_dir.length_squared() < 0.0001:
		return _get_vehicle_forward()
	return (race_path.global_transform.basis * local_dir).normalized()

func _path_right_at_offset(offset: float) -> Vector3:
	var t: Vector3 = _path_tangent_at_offset(offset)
	t.y = 0.0
	if t.length_squared() < 0.0001:
		return global_transform.basis.x
	return t.normalized().cross(Vector3.UP).normalized()

# FIX (perf): Curve3D.get_closest_offset() scans every baked point. Doing that per car per physics frame is
# expensive on mobile, so we only look around the last known offset and fall back to the full search if lost.
# This also stops the car from snapping onto a neighbouring stretch of track in hairpins.
func _find_closest_offset(local_pos: Vector3, hint: float, use_hint: bool) -> float:
	if not use_hint:
		return path_curve.get_closest_offset(local_pos)

	var best_off: float = hint
	var best_d: float = INF
	var start: float = hint - PATH_SEARCH_BACK
	var steps: int = int((PATH_SEARCH_BACK + PATH_SEARCH_FORWARD) / PATH_SEARCH_STEP)
	for i in range(steps + 1):
		var off: float = _get_wrapped_path_offset(start + float(i) * PATH_SEARCH_STEP)
		var d: float = local_pos.distance_squared_to(path_curve.sample_baked(off))
		if d < best_d:
			best_d = d
			best_off = off

	var refine_start: float = best_off - PATH_SEARCH_STEP
	var refine_steps: int = int((PATH_SEARCH_STEP * 2.0) / PATH_REFINE_STEP)
	for i in range(refine_steps + 1):
		var off: float = _get_wrapped_path_offset(refine_start + float(i) * PATH_REFINE_STEP)
		var d: float = local_pos.distance_squared_to(path_curve.sample_baked(off))
		if d < best_d:
			best_d = d
			best_off = off

	if sqrt(best_d) > PATH_LOST_DISTANCE:
		return path_curve.get_closest_offset(local_pos)
	return best_off

# ------------------------------------------------------------------------------
# SETUP
# ------------------------------------------------------------------------------
func _ready() -> void:
	_auto_discover_scene_references()
	_setup_noise_generator()
	steering_pid = CustomPIDController.new(steering_pid_kp, steering_pid_ki, steering_pid_kd, -1.0, 1.0)
	tire_model.min_wear_life = min_tire_grip_life
	_validate_and_cache_path()
	_initialize_sensor_raycasts()
	_cache_wheel_friction()
	_apply_personality_profile()
	_setup_collision_monitoring()
	_setup_hunt_navigation()
	_run_spawn_diagnostics()

func _auto_discover_scene_references() -> void:
	if not race_path:
		var found_path = get_tree().get_first_node_in_group("race_path")
		if found_path and found_path is Path3D:
			race_path = found_path

	_try_acquire_player_target()


func _try_acquire_player_target() -> void:
	# Preserve an explicitly assigned Inspector target while it remains valid.
	if is_instance_valid(target_chase_vehicle):
		return
	target_chase_vehicle = null

	# CarSpawner registers the player as "player_car"; "player" is also
	# supported for compatibility with scenes that use the older group name.
	var candidates: Array[Node] = get_tree().get_nodes_in_group("player_car")
	candidates.append_array(get_tree().get_nodes_in_group("player"))
	for candidate: Node in candidates:
		if candidate == self or not is_instance_valid(candidate):
			continue
		if candidate is SVD_BODY:
			target_chase_vehicle = candidate as SVD_BODY
			return

func _run_spawn_diagnostics() -> void:
	print("========================================")
	print("🚗 AI CAR SPAWN DIAGNOSTICS FOR: ", name)

	if not race_path:
		push_error("❌ ERROR: race_path is NULL! Add your Path3D to group 'race_path'!")
	elif not race_path.curve or race_path.curve.get_baked_length() <= 0.0:
		push_error("❌ ERROR: Path3D has NO Curve points!")
	else:
		print("✅ Path Found! Total Length: %.1f meters" % path_total_length)

	var traction_wheels: int = 0
	var wheel_list: Array[VehicleWheel3D] = _get_vehicle_wheels()
	var configured: bool = false
	for w in wheel_list:
		if w.use_as_traction:
			configured = true
			break

	if not configured and not wheel_list.is_empty():
		var forward_local_z: float = 1.0 if invert_forward_direction else -1.0
		var zs: Array[float] = []
		for w in wheel_list:
			zs.append(w.position.z * forward_local_z)
		var z_mid: float = (zs.min() + zs.max()) * 0.5
		for i in range(wheel_list.size()):
			if zs[i] >= z_mid:
				wheel_list[i].use_as_steering = true
			else:
				wheel_list[i].use_as_traction = true
	for w in wheel_list:
		if w.use_as_traction:
			traction_wheels += 1

	if traction_wheels == 0:
		push_error("❌ ERROR: NO WHEELS HAVE 'use_as_traction = true'!")
	else:
		print("✅ Traction Wheels Active: ", traction_wheels)

	freeze = false
	sleeping = false
	print("========================================")

func _setup_noise_generator() -> void:
	# FIX: every AI used seed 1337 and started at t=0, so they all wobbled identically.
	var seed_value: int = noise_seed
	if randomize_noise_per_car:
		seed_value = hash(str(get_path())) ^ noise_seed
	noise_generator.seed = seed_value
	noise_generator.frequency = 0.08
	noise_generator.noise_type = FastNoiseLite.TYPE_PERLIN
	noise_generator.fractal_octaves = 2
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	noise_time_accumulator = rng.randf_range(0.0, 500.0)

func _validate_and_cache_path() -> void:
	_offset_hint_valid = false
	_player_hint_valid = false
	if race_path and race_path.curve:
		path_curve = race_path.curve
		path_total_length = path_curve.get_baked_length()
	else:
		path_curve = null
		path_total_length = 0.0
		push_warning("AICarMasterController: No valid Path3D or Curve3D assigned to " + name)

func _initialize_sensor_raycasts() -> void:
	if not ray_front_center:
		ray_front_center = _create_helper_raycast("RayFrontCenter", Vector3(0, 0.5, -1.0), Vector3(0, 0, -front_ray_length))
	if not ray_front_left_inner:
		ray_front_left_inner = _create_helper_raycast("RayFrontLeftInner", Vector3(-0.8, 0.5, -1.0), Vector3(-3.0, 0, -front_ray_length * 0.8))
	if not ray_front_right_inner:
		ray_front_right_inner = _create_helper_raycast("RayFrontRightInner", Vector3(0.8, 0.5, -1.0), Vector3(3.0, 0, -front_ray_length * 0.8))
	if not ray_front_left_outer:
		ray_front_left_outer = _create_helper_raycast("RayFrontLeftOuter", Vector3(-1.0, 0.5, -0.5), Vector3(-8.0, 0, -front_ray_length * 0.5))
	if not ray_front_right_outer:
		ray_front_right_outer = _create_helper_raycast("RayFrontRightOuter", Vector3(1.0, 0.5, -0.5), Vector3(8.0, 0, -front_ray_length * 0.5))
	if not ray_side_left:
		ray_side_left = _create_helper_raycast("RaySideLeft", Vector3(-1.1, 0.5, 0.0), Vector3(-4.0, 0, 0))
	if not ray_side_right:
		ray_side_right = _create_helper_raycast("RaySideRight", Vector3(1.1, 0.5, 0.0), Vector3(4.0, 0, 0))
	if not ray_rear_center:
		ray_rear_center = _create_helper_raycast("RayRearCenter", Vector3(0, 0.5, 1.0), Vector3(0, 0, 15.0))
	if not ray_ground_sensor:
		ray_ground_sensor = _create_helper_raycast("RayGroundSensor", Vector3(0, 0.5, 0), Vector3(0, -2.5, 0))

	# FIX: rays placed by hand in the scene had no self-exception and could report the car's own body.
	var all_rays: Array = [
		ray_front_center, ray_front_left_inner, ray_front_right_inner, ray_front_left_outer,
		ray_front_right_outer, ray_side_left, ray_side_right, ray_rear_center, ray_ground_sensor
	]
	for ray_variant in all_rays:
		var ray: RayCast3D = ray_variant
		if ray:
			ray.add_exception(self)

	# Built once instead of allocating 6 dictionaries every physics frame.
	_avoidance_sensors = [
		{"ray": ray_front_left_outer, "weight": 0.9, "side": 1.0},
		{"ray": ray_front_left_inner, "weight": 0.6, "side": 1.0},
		{"ray": ray_front_right_inner, "weight": 0.6, "side": -1.0},
		{"ray": ray_front_right_outer, "weight": 0.9, "side": -1.0},
		{"ray": ray_side_left, "weight": 0.4, "side": 0.5},
		{"ray": ray_side_right, "weight": 0.4, "side": -0.5}
	]

func _create_helper_raycast(ray_name: String, pos_offset: Vector3, target_offset: Vector3) -> RayCast3D:
	var new_ray: RayCast3D = RayCast3D.new()
	new_ray.name = ray_name
	new_ray.position = pos_offset
	new_ray.target_position = target_offset
	new_ray.enabled = true
	new_ray.add_exception(self)
	add_child(new_ray)
	return new_ray

func _apply_personality_profile() -> void:
	match driver_profile:
		PersonalityProfile.AGGRESSIVE:
			aggression_factor = 0.95
			mistake_frequency = 0.35
			base_engine_force *= 1.10
		PersonalityProfile.DEFENSIVE:
			aggression_factor = 0.20
			mistake_frequency = 0.05
			base_brake_force *= 1.20
		PersonalityProfile.ERRATIC:
			aggression_factor = 0.60
			mistake_frequency = 0.60
			max_mistake_steer_offset = deg_to_rad(9.0)
		PersonalityProfile.APEX_HUNTER:
			aggression_factor = 0.70
			mistake_frequency = 0.10
			base_look_ahead_distance = 32.0

func _setup_collision_monitoring() -> void:
	# FIX: register_collision_impact() was never called from anywhere, so the grudge system never filled up.
	var wants_grudges: bool = auto_detect_collisions and enable_grudge_system
	if not wants_grudges and not enable_hunt_mode:
		return
	contact_monitor = true
	max_contacts_reported = maxi(max_contacts_reported, 4)
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node) -> void:
	if body == target_chase_vehicle and _is_hunting():
		_hunt_pit_ready_time = uptime_timer + hunt_pit_cooldown
		hunt_target_hit.emit(target_chase_vehicle)
	if auto_detect_collisions and enable_grudge_system and body is RigidBody3D:
		var other: RigidBody3D = body
		var relative_speed: float = (linear_velocity - other.linear_velocity).length()
		register_collision_impact(other, relative_speed)

func _get_vehicle_wheels() -> Array[VehicleWheel3D]:
	if _wheels.is_empty():
		# FIX: only direct children were found, so wheels nested under a "Wheels" node were ignored.
		for child in find_children("*", "VehicleWheel3D", true, false):
			_wheels.append(child as VehicleWheel3D)
	return _wheels

func _get_average_wheel_skidinfo() -> float:
	var wheels: Array[VehicleWheel3D] = _get_vehicle_wheels()
	if wheels.is_empty():
		return 1.0
	var total: float = 0.0
	var count: int = 0
	for wheel in wheels:
		total += clampf(wheel.get_skidinfo(), 0.0, 1.0)
		count += 1
	return total / float(maxi(count, 1))

func _get_average_traction_wheel_slip() -> float:
	var wheels: Array[VehicleWheel3D] = _get_vehicle_wheels()
	var total_slip: float = 0.0
	var count: int = 0
	var forward_speed: float = absf(linear_velocity.dot(_get_vehicle_forward()))
	for wheel in wheels:
		if not wheel.use_as_traction:
			continue
		var wheel_speed: float = absf(wheel.get_rpm()) * TAU * maxf(wheel.wheel_radius, 0.01) / 60.0
		var denominator: float = maxf(forward_speed, 3.0)
		var slip: float = maxf(0.0, (wheel_speed - forward_speed) / denominator)
		total_slip += slip
		count += 1
	if count == 0:
		return 0.0
	return total_slip / float(count)

# ------------------------------------------------------------------------------
# MAIN LOOP
# ------------------------------------------------------------------------------
func _physics_process(delta: float) -> void:
	# Player is spawned with call_deferred() by CarSpawner, so it may not exist
	# when this AI's _ready() runs. Retry periodically and reacquire after a reset.
	if not is_instance_valid(target_chase_vehicle):
		_player_target_retry_timer -= delta
		if _player_target_retry_timer <= 0.0:
			_player_target_retry_timer = PLAYER_TARGET_RETRY_INTERVAL
			_try_acquire_player_target()

	# Path may be assigned after _ready() (spawned by a manager) - pick it up lazily.
	if not path_curve and race_path:
		_validate_and_cache_path()

	if not racing_enabled:
		_hold_on_grid()
		return

	uptime_timer += delta
	state_duration_timer += delta
	noise_time_accumulator += delta

	var horizontal_velocity: Vector3 = Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	current_speed_mps = horizontal_velocity.length()

	_detect_ground_surface_and_materials()
	_update_dynamic_tire_physics(delta)
	_update_path_telemetry()
	_update_driver_stress(delta)
	_update_grudges(delta)
	if enable_hunt_mode:
		_update_hunt_awareness(delta)
	elif _hunt_phase != HuntPhase.DORMANT:
		_set_hunt_phase(HuntPhase.DORMANT)
	_evaluate_state_machine_transitions(delta)

	match current_state:
		AIState.DRIVING_RACING, AIState.DRIVING_OVERTAKING, AIState.DRIVING_DEFENDING:
			_process_driving_state(delta)
		AIState.DRIFTING_CORNER:
			_process_drifting_state(delta)
		AIState.SPIN_OUT_RECOVERY:
			_process_spin_out_recovery_state(delta)
		AIState.RECOVERY_REVERSE:
			_process_recovery_reverse_state(delta)
		AIState.ESCAPE_OBSTACLE:
			_process_escape_obstacle_state(delta)
		AIState.AUTO_RESET:
			_process_auto_reset_state()

	_apply_abs_and_brake_bias(delta)
	_apply_traction_control_system()

	if draw_debug_gizmos:
		_update_debug_visuals()

func _hold_on_grid() -> void:
	engine_force = 0.0
	brake = base_brake_force * 0.6
	steering = 0.0
	handbrake = false

func _cache_wheel_friction() -> void:
	wheel_base_friction.clear()
	for wheel in _get_vehicle_wheels():
		wheel_base_friction[wheel.get_instance_id()] = maxf(wheel.wheel_friction_slip, 0.1)

func _apply_dynamic_wheel_grip() -> void:
	var grip_multiplier: float = clampf(tire_model.current_friction_coefficient, 0.12, 1.10)
	for wheel in _get_vehicle_wheels():
		var base_grip: float = float(wheel_base_friction.get(wheel.get_instance_id(), wheel.wheel_friction_slip))
		var final_grip: float = base_grip * grip_multiplier
		if handbrake and wheel.use_as_traction:
			final_grip *= handbrake_friction_scale
		wheel.wheel_friction_slip = clampf(final_grip, 0.05, 20.0)

func _detect_ground_surface_and_materials() -> void:
	current_surface = SurfaceType.ASPHALT_DRY
	surface_friction_coeff = dry_asphalt_grip

	if ray_ground_sensor and ray_ground_sensor.is_colliding():
		var collider: Object = ray_ground_sensor.get_collider()
		if collider == null:
			return
		if collider.has_meta("surface_type"):
			var st_name: String = String(collider.get_meta("surface_type")).to_upper()
			match st_name:
				"WET_ASPHALT":
					current_surface = SurfaceType.ASPHALT_WET
					surface_friction_coeff = dry_asphalt_grip * 0.75
				"GRAVEL":
					current_surface = SurfaceType.GRAVEL
					surface_friction_coeff = dry_asphalt_grip * 0.55
				"GRASS":
					current_surface = SurfaceType.GRASS
					surface_friction_coeff = dry_asphalt_grip * 0.40
				"ICE":
					current_surface = SurfaceType.ICE
					surface_friction_coeff = dry_asphalt_grip * 0.15
				"OFFROAD":
					current_surface = SurfaceType.OFFROAD
					surface_friction_coeff = dry_asphalt_grip * 0.45
		elif collider is Node and (collider as Node).is_in_group("offroad_terrain"):
			current_surface = SurfaceType.OFFROAD
			surface_friction_coeff = dry_asphalt_grip * 0.45
		if current_surface == SurfaceType.ASPHALT_DRY:
			_apply_surface_from_groups(collider)

func _apply_surface_from_groups(collider: Object) -> void:
	if not (collider is Node):
		return
	for g in (collider as Node).get_groups():
		var group_name: String = String(g)
		if not group_name.begins_with("surface_"):
			continue
		match group_name.substr(8):
			"wet":
				current_surface = SurfaceType.ASPHALT_WET
				surface_friction_coeff = dry_asphalt_grip * 0.75
			"gravel":
				current_surface = SurfaceType.GRAVEL
				surface_friction_coeff = dry_asphalt_grip * 0.55
			"grass":
				current_surface = SurfaceType.GRASS
				surface_friction_coeff = dry_asphalt_grip * 0.40
			"dirt", "sand", "mud":
				current_surface = SurfaceType.OFFROAD
				surface_friction_coeff = dry_asphalt_grip * 0.45
			"snow", "ice":
				current_surface = SurfaceType.ICE
				surface_friction_coeff = dry_asphalt_grip * 0.25
		return

func _update_dynamic_tire_physics(delta: float) -> void:
	var fwd_vector: Vector3 = _get_vehicle_forward()
	var horizontal_velocity: Vector3 = Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var move_vector: Vector3 = horizontal_velocity.normalized() if horizontal_velocity.length() > 0.5 else fwd_vector
	var cross_y: float = fwd_vector.cross(move_vector).y
	calculated_slip_angle = atan2(cross_y, clampf(fwd_vector.dot(move_vector), -1.0, 1.0))

	var local_vel: Vector3 = global_transform.basis.inverse() * linear_velocity
	calculated_sideslip = atan2(absf(local_vel.x), maxf(absf(local_vel.z), 0.5))

	var dist_moved: float = current_speed_mps * delta
	var is_currently_drifting: bool = (current_state == AIState.DRIFTING_CORNER)

	tire_model.update_tire_physics(
		dist_moved,
		calculated_sideslip,
		surface_friction_coeff,
		wear_rate_per_meter,
		drift_wear_multiplier if is_currently_drifting else 1.0,
		delta
	)
	_apply_dynamic_wheel_grip()

func _update_path_telemetry() -> void:
	player_gap_valid = false
	if not path_curve or not race_path or path_total_length <= 0.0:
		path_lateral_position = 0.0
		return

	var local_pos: Vector3 = race_path.to_local(global_position)
	current_path_offset = _find_closest_offset(local_pos, current_path_offset, _offset_hint_valid)
	_offset_hint_valid = true

	path_center_global = race_path.to_global(path_curve.sample_baked(current_path_offset))
	_path_distance = global_position.distance_to(path_center_global)
	path_right_global = _path_right_at_offset(current_path_offset)
	path_lateral_position = (global_position - path_center_global).dot(path_right_global)

	var global_path_fwd: Vector3 = _path_tangent_at_offset(current_path_offset)
	var vehicle_fwd: Vector3 = _get_vehicle_forward()
	var alignment_dot: float = vehicle_fwd.dot(global_path_fwd)

	if uptime_timer > spawn_grace_period and not _is_hunting():
		is_wrong_way = (alignment_dot < -0.35)
	else:
		is_wrong_way = false

	_update_player_track_gap()

# Where is the player along the track relative to us? Euclidean distance + a forward dot-product is wrong on
# hairpins (the player can be "behind" us in space but ahead on the track), which made rubberbanding invert itself.
func _update_player_track_gap() -> void:
	if not target_chase_vehicle or not is_instance_valid(target_chase_vehicle):
		_player_hint_valid = false
		return
	var player_local: Vector3 = race_path.to_local(target_chase_vehicle.global_position)
	_player_path_offset = _find_closest_offset(player_local, _player_path_offset, _player_hint_valid)
	_player_hint_valid = true

	var gap: float = _player_path_offset - current_path_offset
	var half_len: float = path_total_length * 0.5
	track_gap_to_player = fposmod(gap + half_len, path_total_length) - half_len

	var player_center: Vector3 = race_path.to_global(path_curve.sample_baked(_player_path_offset))
	var player_right: Vector3 = _path_right_at_offset(_player_path_offset)
	player_path_lateral = (target_chase_vehicle.global_position - player_center).dot(player_right)
	player_gap_valid = true

func _update_driver_stress(delta: float) -> void:
	var stress_accumulator: float = 0.0

	if is_boxed_in:
		stress_accumulator += 0.35
	if current_speed_mps > 35.0 and surface_friction_coeff < 0.7:
		stress_accumulator += 0.40
	if calculated_sideslip > deg_to_rad(25.0):
		stress_accumulator += 0.30
	current_stress = lerpf(current_stress, clampf(stress_accumulator, 0.0, 1.0), delta * 0.8)

func _update_grudges(delta: float) -> void:
	if not enable_grudge_system or grudge_table.is_empty():
		return
	for partner in grudge_table.keys():
		if not is_instance_valid(partner):
			grudge_table.erase(partner)
			continue
		grudge_table[partner] = maxf(0.0, float(grudge_table[partner]) - delta * 0.015)
		if grudge_table[partner] <= 0.001:
			grudge_table.erase(partner)

# ------------------------------------------------------------------------------
# STATE MACHINE
# ------------------------------------------------------------------------------
func _evaluate_state_machine_transitions(delta: float) -> void:
	var up_vector_dot: float = global_transform.basis.y.dot(Vector3.UP)
	if recovery_streak > 0:
		recovery_streak_timer -= delta
		if recovery_streak_timer <= 0.0:
			recovery_streak = 0

	if up_vector_dot < 0.25:
		upside_down_timer += delta
		if upside_down_timer > 2.0:
			_transition_to_state(AIState.AUTO_RESET)
			return
	else:
		upside_down_timer = 0.0

	var angular_vel_magnitude: float = angular_velocity.length()
	if current_speed_mps > 6.0 and calculated_sideslip > deg_to_rad(55.0) and angular_vel_magnitude > 2.8:
		if current_state != AIState.SPIN_OUT_RECOVERY:
			_transition_to_state(AIState.SPIN_OUT_RECOVERY)
			return

	if _is_hunting():
		offtrack_timer = 0.0
		wrong_way_timer = 0.0
	elif path_total_length > 0.0 and uptime_timer > spawn_grace_period:
		if _path_distance > off_track_reset_distance:
			offtrack_timer += delta
			if offtrack_timer > off_track_reset_time:
				offtrack_timer = 0.0
				_transition_to_state(AIState.AUTO_RESET)
				return
		else:
			offtrack_timer = 0.0

		# FIX: a car facing the wrong way used to loop reverse -> escape -> reverse. It now tries to U-turn
		# (speed is capped while wrong-way) and gets reset if that doesn't work.
		if is_wrong_way:
			wrong_way_timer += delta
		else:
			wrong_way_timer = maxf(0.0, wrong_way_timer - delta * 2.0)
		if wrong_way_timer > WRONG_WAY_RESET_TIME:
			wrong_way_timer = 0.0
			_transition_to_state(AIState.AUTO_RESET)
			return

	if _is_driving_state(current_state) and uptime_timer > spawn_grace_period:
		# FIX: the 30 m front ray is "colliding" with almost anything - only count it as blocked when it's close.
		var front_blocked: bool = _ray_distance(ray_front_center) < 5.0

		if _hunt_near_target():
			stuck_timer = maxf(0.0, stuck_timer - delta * 2.0)
		elif front_blocked and current_speed_mps < 2.2 and absf(engine_force) > 30.0:
			stuck_timer += delta * 2.0
		elif current_speed_mps < 1.0 and absf(engine_force) > 50.0:
			stuck_timer += delta
		else:
			stuck_timer = maxf(0.0, stuck_timer - delta * 2.0)

		if stuck_timer > 0.85:
			stuck_timer = 0.0
			recovery_streak += 1
			recovery_streak_timer = 15.0
			if recovery_streak >= 3:
				recovery_streak = 0
				_transition_to_state(AIState.AUTO_RESET)
				return
			_prepare_obstacle_escape_strategy()
			_transition_to_state(AIState.RECOVERY_REVERSE)
			return

func _prepare_obstacle_escape_strategy() -> void:
	# escape_clear_side: +1 = RIGHT is clear, -1 = LEFT is clear (matches lane-offset sign: + = right).
	var left_clearance: float = minf(minf(_ray_distance(ray_front_left_outer), _ray_distance(ray_front_left_inner)), _ray_distance(ray_side_left))
	var right_clearance: float = minf(minf(_ray_distance(ray_front_right_outer), _ray_distance(ray_front_right_inner)), _ray_distance(ray_side_right))

	if absf(left_clearance - right_clearance) > 0.5:
		escape_clear_side = 1.0 if right_clearance > left_clearance else -1.0
	else:
		# Nothing to tell the sides apart: head back toward the middle of the track.
		escape_clear_side = -1.0 if path_lateral_position > 0.0 else 1.0

	target_lane_offset = escape_clear_side * (track_width_meters * 0.45)
	current_lane_offset = target_lane_offset
	lane_hold_timer = LANE_HOLD_AFTER_ESCAPE

func _transition_to_state(new_state: AIState) -> void:
	if current_state == new_state:
		return

	var old_state: AIState = current_state
	current_state = new_state
	state_duration_timer = 0.0

	# FIX: handbrake stayed latched if a drift was interrupted by any other state.
	if old_state == AIState.DRIFTING_CORNER:
		handbrake = false
		drift_cooldown_timer = DRIFT_COOLDOWN

	# FIX: switching between racing / overtaking / defending is only a tactical change - resetting the PIDs
	# there made the throttle, brake and steering jump every time an overtake started or ended.
	if not (_is_driving_state(old_state) and _is_driving_state(new_state)):
		speed_pid.reset()
		steering_pid.reset()

	match new_state:
		AIState.SPIN_OUT_RECOVERY:
			spin_out_timer = 0.0
		AIState.RECOVERY_REVERSE:
			recovery_start_position = global_position

	_refresh_debug_label()

# ------------------------------------------------------------------------------
# DRIVING (RACING / OVERTAKING / DEFENDING)
# ------------------------------------------------------------------------------
func _process_driving_state(delta: float) -> void:
	var hunting: bool = _is_hunting()
	var optimized_steering_target: Vector3
	var horizon_safe_speed: float = max_speed_mps

	if hunting:
		optimized_steering_target = _hunt_update(delta)
	else:
		_update_lane_tactics_strategy(delta)

		var chase_target_pos: Vector3 = _predict_target_chase_position()
		optimized_steering_target = _calculate_apex_and_lane_navigation(chase_target_pos)

		_horizon_timer -= delta
		if _horizon_timer <= 0.0:
			_horizon_timer = 0.05
			_horizon_cache = _estimate_multisample_braking_horizon()
		horizon_safe_speed = _horizon_cache
		target_speed_mps = _calculate_dynamic_adaptive_pace(horizon_safe_speed)
		if is_wrong_way:
			target_speed_mps = minf(target_speed_mps, WRONG_WAY_MAX_SPEED)

	var base_steer_angle: float = _calculate_steering_angle_towards(optimized_steering_target)
	if hunting:
		target_speed_mps = _hunt_target_speed(base_steer_angle)

	var raw_avoidance: float = _calculate_raycast_vector_obstacle_avoidance()
	smoothed_avoidance_steer = lerpf(smoothed_avoidance_steer, raw_avoidance, clampf(delta * 8.0, 0.0, 1.0))

	var mistake_steer_offset: float = _generate_fastnoise_mistake_offset()
	var desired_total_steer: float = base_steer_angle + smoothed_avoidance_steer + mistake_steer_offset

	var deadzone_rad: float = deg_to_rad(steer_deadzone_degrees)
	desired_total_steer = signf(desired_total_steer) * maxf(absf(desired_total_steer) - deadzone_rad, 0.0)

	var speed_ratio: float = clampf(current_speed_mps / max_speed_mps, 0.0, 1.0)
	var dynamic_max_steer: float = lerpf(max_steer_angle_rad, max_steer_angle_rad * 0.35, speed_ratio)

	var normalized_steer_error: float = clampf(desired_total_steer / maxf(max_steer_angle_rad, 0.001), -1.0, 1.0)
	var pid_steer: float = steering_pid.update(normalized_steer_error, delta)
	var pid_target: float = pid_steer * dynamic_max_steer

	var dynamic_interp: float = 1.0 - exp(-maxf(steer_speed_interp, 0.01) * 12.0 * (1.0 - speed_ratio * 0.45) * delta * 10.0)
	steering = lerpf(steering, clampf(pid_target, -dynamic_max_steer, dynamic_max_steer), clampf(dynamic_interp, 0.01, 1.0))

	if not hunting:
		_evaluate_handbrake_and_drifting(base_steer_angle, horizon_safe_speed, delta)
	_apply_smooth_speed_control_loop(delta)

# ------------------------------------------------------------------------------
# LANE TACTICS (overtake / defend)
# ------------------------------------------------------------------------------
func _update_lane_tactics_strategy(delta: float) -> void:
	lane_hold_timer = maxf(0.0, lane_hold_timer - delta)

	# FIX: the old lockouts `return`ed before the lane lerp, so the car sat still sideways for 1 s (overtake) or
	# 2.5 s (defend / after recovery). Now the lock only freezes the DECISION - the car always keeps moving
	# toward its lane target.
	var decision_locked: bool = lane_hold_timer > 0.0
	if current_state == AIState.DRIVING_OVERTAKING and state_duration_timer < LANE_LOCK_OVERTAKE:
		decision_locked = true
	if not decision_locked:
		_decide_lane_target()

	var blend: float = 1.0 - exp(-lane_change_smoothness * delta)
	current_lane_offset = lerpf(current_lane_offset, target_lane_offset, blend)

func _decide_lane_target() -> void:
	# Blue flag: only yield to real cars behind us, not to walls.
	if enable_blue_flag_yielding and ray_rear_center and ray_rear_center.is_colliding() and ray_rear_center.get_collider() is RigidBody3D:
		target_lane_offset = track_width_meters * 0.40
		_transition_to_state(AIState.DRIVING_RACING)
		return

	if not player_gap_valid or not target_chase_vehicle or not is_instance_valid(target_chase_vehicle):
		target_lane_offset = 0.0
		_transition_to_state(AIState.DRIVING_RACING)
		return

	var to_player: Vector3 = target_chase_vehicle.global_position - global_position
	var player_dist: float = to_player.length()
	var forward_dot: float = 0.0
	if player_dist > 0.01:
		forward_dot = _get_vehicle_forward().dot(to_player / player_dist)
	var is_player_ahead: bool = forward_dot > 0.2
	var is_player_behind: bool = forward_dot < -0.15
	# FIX: lateral comparison is now done in ONE frame (path frame). Before, the player's car-local X was
	# compared with the path-relative lane offset. Positive = player is to our right.
	var player_rel: float = player_path_lateral - path_lateral_position

	# --- DEFENDING: one defensive move, then hold the line (like real racing) ---
	var defend_hold: bool = current_state == AIState.DRIVING_DEFENDING and is_player_behind and player_dist < 26.0
	if defend_hold:
		return
	if current_state == AIState.DRIVING_DEFENDING:
		# FIX: DEFENDING had no exit and stayed active forever.
		_transition_to_state(AIState.DRIVING_RACING)

	if current_state != AIState.DRIVING_OVERTAKING and is_player_behind and player_dist < 18.0:
		var max_defend_lane: float = track_width_meters * 0.28
		if defend_blocks_attacker:
			target_lane_offset = clampf(player_path_lateral, -max_defend_lane, max_defend_lane)
		else:
			target_lane_offset = -signf(player_rel) * max_defend_lane
		_transition_to_state(AIState.DRIVING_DEFENDING)
		return

	# --- OVERTAKING ---
	if current_state == AIState.DRIVING_OVERTAKING and state_duration_timer > 8.0:
		_transition_to_state(AIState.DRIVING_RACING)

	if is_player_ahead and player_dist < 35.0:
		var left_open: bool = not (ray_front_left_inner and ray_front_left_inner.is_colliding())
		var right_open: bool = not (ray_front_right_inner and ray_front_right_inner.is_colliding())
		target_lane_offset = 0.0

		if absf(player_rel) < 2.2:
			if right_open and player_rel < 0.6:
				target_lane_offset = track_width_meters * 0.42
				_transition_to_state(AIState.DRIVING_OVERTAKING)
			elif left_open and player_rel > -0.6:
				target_lane_offset = -track_width_meters * 0.42
				_transition_to_state(AIState.DRIVING_OVERTAKING)
		else:
			if player_rel > 0.0 and left_open:
				target_lane_offset = -track_width_meters * 0.35
			elif player_rel < 0.0 and right_open:
				target_lane_offset = track_width_meters * 0.35
		return

	if current_state == AIState.DRIVING_OVERTAKING:
		# Player is no longer ahead. Keep the passing lane until we're clear of him, otherwise we'd
		# swing straight back into the car we just passed.
		var finished: bool = player_dist > 35.0 or (is_player_behind and player_dist > 10.0)
		if not finished:
			return
		_transition_to_state(AIState.DRIVING_RACING)

	target_lane_offset = 0.0

# ------------------------------------------------------------------------------
# SMOOTHED WRAPPED PATH LOOK-AHEAD
# ------------------------------------------------------------------------------
func _predict_target_chase_position() -> Vector3:
	if not path_curve or path_total_length <= 0.0:
		return global_position + (_get_vehicle_forward() * base_look_ahead_distance)

	var corner_factor: float = clampf(_horizon_cache / maxf(max_speed_mps, 1.0), 0.0, 1.0)
	var dynamic_look_ahead: float = (base_look_ahead_distance + (current_speed_mps * 0.4)) * lerpf(0.55, 1.0, corner_factor)
	var target_offset: float = _get_wrapped_path_offset(current_path_offset + dynamic_look_ahead)

	var raw_path_pos: Vector3 = race_path.to_global(path_curve.sample_baked(target_offset))
	if chase_player_when_close and target_chase_vehicle and is_instance_valid(target_chase_vehicle):
		var distance_to_chase: float = global_position.distance_to(target_chase_vehicle.global_position)
		if distance_to_chase < 40.0:
			var target_velocity: Vector3 = Vector3.ZERO
			if target_chase_vehicle is RigidBody3D:
				target_velocity = target_chase_vehicle.linear_velocity

			var lead_time: float = clampf(distance_to_chase / maxf(current_speed_mps, 5.0), 0.1, 1.8)
			debug_predicted_intercept = target_chase_vehicle.global_position + (target_velocity * lead_time)
			return debug_predicted_intercept

	debug_predicted_intercept = raw_path_pos
	return raw_path_pos

func _calculate_apex_and_lane_navigation(chase_pos: Vector3) -> Vector3:
	if not path_curve or not race_path or path_total_length <= 0.0:
		return chase_pos

	var off1: float = _get_wrapped_path_offset(current_path_offset)
	var off2: float = _get_wrapped_path_offset(current_path_offset + 12.0)
	var off3: float = _get_wrapped_path_offset(current_path_offset + 24.0)
	# FIX: samples are taken in GLOBAL space so a rotated Path3D can't flip the apex direction.
	var sample_p1: Vector3 = race_path.to_global(path_curve.sample_baked(off1))
	var sample_p2: Vector3 = race_path.to_global(path_curve.sample_baked(off2))
	var sample_p3: Vector3 = race_path.to_global(path_curve.sample_baked(off3))

	var dir_a: Vector3 = (sample_p2 - sample_p1).normalized()
	var dir_b: Vector3 = (sample_p3 - sample_p2).normalized()
	var cross_y: float = dir_a.cross(dir_b).y

	var active_aggression: float = aggression_factor
	if target_chase_vehicle and grudge_table.has(target_chase_vehicle):
		active_aggression = clampf(active_aggression + float(grudge_table[target_chase_vehicle]), 0.0, 1.0)

	var lane_limit: float = track_width_meters * 0.45
	apex_lateral_shift = clampf(-cross_y * 14.0 * active_aggression, -lane_limit, lane_limit)

	# FIX: apex shift + lane offset could add up to 2x the limit and aim past the track edge.
	var combined_lateral_offset: float = clampf(apex_lateral_shift + current_lane_offset, -lane_limit, lane_limit)
	var path_right_vector: Vector3 = _path_right_at_offset(current_path_offset + base_look_ahead_distance)

	debug_target_pos = chase_pos + (path_right_vector * combined_lateral_offset)
	return debug_target_pos

func _estimate_multisample_braking_horizon() -> float:
	if not path_curve or path_total_length <= 0.0:
		return max_speed_mps

	if draw_debug_gizmos:
		debug_path_samples.clear()
	var lowest_horizon_speed: float = max_speed_mps
	var sample_distances: Array[float] = [8.0, 20.0, 38.0, 60.0, 90.0]

	for dist in sample_distances:
		var check_offset: float = _get_wrapped_path_offset(current_path_offset + dist)
		var p_start: Vector3 = path_curve.sample_baked(check_offset)
		var p_mid: Vector3 = path_curve.sample_baked(_get_wrapped_path_offset(check_offset + 6.0))
		var p_end: Vector3 = path_curve.sample_baked(_get_wrapped_path_offset(check_offset + 12.0))

		if draw_debug_gizmos:
			debug_path_samples.append(race_path.to_global(p_start))

		var vec1: Vector3 = (p_mid - p_start).normalized()
		var vec2: Vector3 = (p_end - p_mid).normalized()
		var curve_angle_rad: float = vec1.angle_to(vec2)

		var estimated_radius: float = 6.0 / maxf(curve_angle_rad, 0.0001)
		var effective_friction: float = tire_model.current_friction_coefficient * cornering_grip_g
		var max_safe_corner_speed: float = sqrt(effective_friction * 9.81 * estimated_radius)

		var max_decel_rate: float = 9.81 * effective_friction * 0.8
		var required_braking_dist: float = (pow(current_speed_mps, 2) - pow(max_safe_corner_speed, 2)) / (2.0 * max_decel_rate)

		if dist <= required_braking_dist or dist <= 12.0:
			lowest_horizon_speed = minf(lowest_horizon_speed, max_safe_corner_speed)

	return clampf(lowest_horizon_speed, 8.0, max_speed_mps)

func _calculate_dynamic_adaptive_pace(base_safe_speed: float) -> float:
	var final_speed: float = base_safe_speed
	var bonus_mult: float = 1.0
	var corner_limited: bool = base_safe_speed < max_speed_mps - 1.0
	var has_player: bool = target_chase_vehicle != null and is_instance_valid(target_chase_vehicle)

	# FIX: "boxed in" used to trigger whenever the 30 m front ray saw ANY wall and a side ray saw a wall,
	# which is permanent on a walled track. Now it needs a car close ahead and something right beside us.
	is_boxed_in = false
	var front_dist: float = _ray_distance(ray_front_center)
	var front_is_car: bool = front_dist < 15.0 and ray_front_center.get_collider() is RigidBody3D
	var side_blocked: bool = _ray_distance(ray_side_left) < 3.5 or _ray_distance(ray_side_right) < 3.5
	if front_is_car and side_blocked:
		is_boxed_in = true
		final_speed *= 0.65

	if is_boxed_in:
		return final_speed

	# FIX: rubberbanding uses the distance ALONG THE TRACK. The old Euclidean + forward-dot test inverted
	# itself in hairpins (AI slowed down when it was actually behind).
	if enable_rubberbanding and has_player:
		var gap: float
		if player_gap_valid:
			gap = track_gap_to_player
		else:
			var to_p: Vector3 = target_chase_vehicle.global_position - global_position
			gap = to_p.length() * (1.0 if _get_vehicle_forward().dot(to_p) > 0.0 else -1.0)

		var dist_ratio: float = clampf(absf(gap) / rubberband_max_distance, 0.0, 1.0)
		var rubberband_factor: float
		if gap < 0.0:
			rubberband_factor = lerpf(1.0, min_rubberband_scale, dist_ratio) # player behind -> we are ahead -> ease off
		else:
			rubberband_factor = lerpf(1.0, max_rubberband_scale, dist_ratio) # player ahead -> catch up
		bonus_mult *= rubberband_factor

	is_drafting = false
	is_drs_active = false
	if has_player:
		var to_player: Vector3 = target_chase_vehicle.global_position - global_position
		var distance_to_player: float = to_player.length()
		if distance_to_player > 0.01:
			var forward_dot: float = _get_vehicle_forward().dot(to_player / distance_to_player)
			if forward_dot > 0.92 and distance_to_player < 25.0:
				is_drafting = true
				bonus_mult *= 1.12
				if enable_drs and current_speed_mps > 28.0 and distance_to_player < 20.0:
					is_drs_active = true
	if is_drs_active:
		bonus_mult *= 1.15
	bonus_mult *= (0.90 + (aggression_factor * 0.20))
	if corner_limited:
		bonus_mult = clampf(bonus_mult, 0.8, 1.04)
	final_speed *= bonus_mult

	# Adaptive cruise control behind the player
	if has_player:
		var to_player_acc: Vector3 = target_chase_vehicle.global_position - global_position
		var player_dist: float = to_player_acc.length()
		var is_player_ahead: bool = player_dist > 0.01 and _get_vehicle_forward().dot(to_player_acc / player_dist) > 0.3

		if is_player_ahead and player_dist < 22.0:
			var local_player_pos: Vector3 = global_transform.affine_inverse() * target_chase_vehicle.global_position
			if invert_forward_direction:
				local_player_pos = -local_player_pos

			# While overtaking we only brake if we'd actually hit him, not while we're changing lane.
			var overlap_limit: float = 1.4 if current_state == AIState.DRIVING_OVERTAKING else 2.0
			if absf(local_player_pos.x) < overlap_limit:
				var player_speed: float = 0.0
				if target_chase_vehicle is RigidBody3D:
					player_speed = target_chase_vehicle.linear_velocity.length()

				var safe_gap: float = min_following_gap_meters + (current_speed_mps * 0.25)
				if player_dist < safe_gap:
					var gap_factor: float = clampf(player_dist / safe_gap, 0.15, 1.0)
					var match_speed: float = maxf(player_speed * 0.95, 2.0)
					final_speed = minf(final_speed, match_speed * gap_factor)

	return clampf(final_speed, 5.0, max_speed_mps * 1.30)

func _calculate_raycast_vector_obstacle_avoidance() -> float:
	var avoidance_steering_force: float = 0.0
	if draw_debug_gizmos:
		debug_ray_hit_points.clear()

	for sensor in _avoidance_sensors:
		var r: RayCast3D = sensor["ray"]
		if r and r.is_colliding():
			var hit_pos: Vector3 = r.get_collision_point()
			if draw_debug_gizmos:
				debug_ray_hit_points.append(hit_pos)
			var dist: float = r.global_position.distance_to(hit_pos)
			var max_dist: float = maxf(r.target_position.length(), 0.01)
			var proximity_factor: float = 1.0 - clampf(dist / max_dist, 0.0, 1.0)

			var side_mult: float = sensor["side"]
			if invert_forward_direction:
				side_mult = -side_mult

			# FIX (sign): in Godot positive steering = LEFT. "side" is +1 for obstacles on the LEFT, so the
			# correction has to be NEGATIVE (steer right). It used to be added, steering INTO the obstacle.
			avoidance_steering_force -= proximity_factor * float(sensor["weight"]) * side_mult * max_steer_angle_rad

	return clampf(avoidance_steering_force, -max_steer_angle_rad, max_steer_angle_rad)

func _generate_fastnoise_mistake_offset() -> float:
	if mistake_frequency <= 0.0:
		return 0.0

	# FIX: mistake_frequency used to only change how fast the noise scrolled (a constant sway). Now it sets how
	# often the noise crosses a threshold, so mistakes are short, occasional events and the car runs clean in between.
	var noise_val: float = noise_generator.get_noise_1d(noise_time_accumulator * 8.0)
	var gate: float = lerpf(0.55, 0.05, clampf(mistake_frequency, 0.0, 1.0))
	var strength: float = clampf((absf(noise_val) - gate) / maxf(0.7 - gate, 0.05), 0.0, 1.0)
	var dynamic_mistake_limit: float = max_mistake_steer_offset * (1.0 + current_stress * 1.5)
	return signf(noise_val) * strength * dynamic_mistake_limit

# ------------------------------------------------------------------------------
# DRIFTING
# ------------------------------------------------------------------------------
func _evaluate_handbrake_and_drifting(current_steer: float, corner_safe_speed: float, delta: float) -> void:
	drift_cooldown_timer = maxf(0.0, drift_cooldown_timer - delta)
	if not allow_handbrake_drifts or aggression_factor < drift_min_aggression:
		return
	if drift_cooldown_timer > 0.0:
		return
	if absf(current_steer) > max_steer_angle_rad * 0.80 and current_speed_mps > 20.0 and corner_safe_speed < 25.0:
		drift_timer = DRIFT_MAX_DURATION
		_transition_to_state(AIState.DRIFTING_CORNER)

func _process_drifting_state(delta: float) -> void:
	handbrake = true
	drift_timer -= delta
	_horizon_timer -= delta
	if _horizon_timer <= 0.0:
		_horizon_timer = 0.05
		_horizon_cache = _estimate_multisample_braking_horizon()
	target_speed_mps = _calculate_dynamic_adaptive_pace(_horizon_cache)
	_apply_smooth_speed_control_loop(delta)
	engine_force = minf(engine_force, base_engine_force * 0.85)

	# FIX: the drift used to be pure counter-steer. With no sideslip yet, "straightened" was true on the very
	# first frame, so the drift ended instantly. Now the car keeps turning toward the path (partially) while
	# counter-steering, and can't be declared "straightened" before DRIFT_MIN_DURATION.
	var nav_target: Vector3 = _calculate_apex_and_lane_navigation(_predict_target_chase_position())
	var path_steer: float = _calculate_steering_angle_towards(nav_target)

	var local_vel: Vector3 = global_transform.basis.inverse() * linear_velocity
	var counter_steer_angle: float = -atan2(local_vel.x, absf(local_vel.z))
	if invert_forward_direction:
		counter_steer_angle = -counter_steer_angle

	var desired_steer: float = path_steer * 0.35 + counter_steer_angle * 1.2
	steering = lerpf(steering, clampf(desired_steer, -max_steer_angle_rad, max_steer_angle_rad), clampf(delta * 10.0, 0.0, 1.0))

	var straightened: bool = absf(counter_steer_angle) < deg_to_rad(8.0) and angular_velocity.length() < 0.5
	var min_time_passed: bool = state_duration_timer > DRIFT_MIN_DURATION
	if drift_timer <= 0.0 or current_speed_mps < 10.0 or (min_time_passed and straightened):
		_transition_to_state(AIState.DRIVING_RACING) # also releases the handbrake

func _apply_smooth_speed_control_loop(delta: float) -> void:
	var error: float = target_speed_mps - current_speed_mps
	var pid_output: float = speed_pid.update(error, delta)
	if pid_output > 0.0:
		engine_force = pid_output * base_engine_force
		brake = 0.0
	else:
		engine_force = 0.0
		brake = absf(pid_output) * base_brake_force

func _apply_abs_and_brake_bias(delta: float) -> void:
	if not enable_abs or brake <= 0.0 or current_speed_mps < 3.0:
		return

	var skidinfo: float = _get_average_wheel_skidinfo()
	if skidinfo < 0.65:
		abs_pulse_timer += delta * 18.0
		var pulse: float = 0.30 + 0.70 * (0.5 + 0.5 * sin(abs_pulse_timer))
		brake *= clampf(pulse, 0.25, 0.85)
	else:
		abs_pulse_timer = maxf(0.0, abs_pulse_timer - delta * 8.0)

func _apply_traction_control_system() -> void:
	is_tcs_active = false
	# TCS must not fight a deliberate handbrake drift.
	if current_state == AIState.DRIFTING_CORNER or engine_force <= 0.0 or current_speed_mps < 2.0:
		return

	var current_slip: float = _get_average_traction_wheel_slip()
	if current_slip > tcs_slip_threshold:
		is_tcs_active = true
		var excess: float = current_slip - tcs_slip_threshold
		var tcs_reduction: float = clampf(1.0 - excess * 1.8, 0.10, 1.0)
		engine_force *= tcs_reduction

func register_collision_impact(impact_partner: Node3D, impact_force: float) -> void:
	if not enable_grudge_system or not impact_partner:
		return

	if not grudge_table.has(impact_partner):
		grudge_table[impact_partner] = 0.0

	var added_grudge: float = clampf(impact_force * 0.02, 0.05, 0.4)
	grudge_table[impact_partner] = clampf(float(grudge_table[impact_partner]) + added_grudge, 0.0, 1.0)

# ------------------------------------------------------------------------------
# RECOVERY STATES
# ------------------------------------------------------------------------------
func _process_spin_out_recovery_state(delta: float) -> void:
	engine_force = 0.0
	brake = base_brake_force * 0.8
	handbrake = false

	var local_move_dir: Vector3 = global_transform.basis.inverse() * linear_velocity.normalized()
	var steer_mult: float = -local_move_dir.x
	if invert_forward_direction:
		steer_mult = -steer_mult

	steering = clampf(steer_mult * max_steer_angle_rad, -max_steer_angle_rad, max_steer_angle_rad)

	spin_out_timer += delta
	if spin_out_timer > 1.8 or (angular_velocity.length() < 0.4 and current_speed_mps < 4.0):
		spin_out_timer = 0.0
		brake = 0.0
		_transition_to_state(AIState.DRIVING_RACING)

func _process_recovery_reverse_state(_delta: float) -> void:
	# FIX: the rear ray is 15 m long and ANY hit (even a far wall) blocked reversing. Only the space we actually
	# need counts, and we stop reversing once we've gained enough room instead of using a blind timer.
	var rear_safe: bool = _ray_distance(ray_rear_center) > reverse_clearance_meters
	var traveled: float = global_position.distance_to(recovery_start_position)

	if rear_safe and traveled < REVERSE_MAX_DISTANCE and state_duration_timer < REVERSE_MAX_TIME:
		engine_force = -base_engine_force * 0.75
		brake = 0.0

		# FIX (sign): while reversing the nose swings toward the clear side when we steer LEFT (+) for a clear
		# RIGHT side (+1). The old code used the opposite sign and swung the nose into the obstacle.
		var escape_steer: float = escape_clear_side * max_steer_angle_rad
		if invert_forward_direction:
			escape_steer = -escape_steer
		steering = lerpf(steering, escape_steer, 0.25)
		return

	engine_force = 0.0
	brake = base_brake_force * 0.5
	# FIX: `ray_front_center.is_colliding()` (30 m ray) was almost always true, so this ALWAYS went to ESCAPE.
	if _ray_distance(ray_front_center) < 8.0:
		_transition_to_state(AIState.ESCAPE_OBSTACLE)
	else:
		_transition_to_state(AIState.DRIVING_RACING)

func _process_escape_obstacle_state(delta: float) -> void:
	engine_force = base_engine_force * 0.5
	brake = 0.0

	# FIX (sign): escape_clear_side +1 = RIGHT is clear, and Godot steering is + = LEFT, so steer with the
	# negative. The old code steered into the blocked side.
	var escape_steer: float = -escape_clear_side * max_steer_angle_rad
	steering = lerpf(steering, escape_steer, clampf(delta * 5.0, 0.0, 1.0))

	var path_clear: bool = state_duration_timer > 0.4 and _ray_distance(ray_front_center) > 10.0
	if state_duration_timer > ESCAPE_MAX_TIME or path_clear:
		_transition_to_state(AIState.DRIVING_RACING)

func _process_auto_reset_state() -> void:
	var reset_pos: Vector3 = global_position
	var fwd: Vector3 = _get_vehicle_forward()

	if race_path and path_curve and path_total_length > 0.0 and not _is_hunting():
		var closest_offset: float = path_curve.get_closest_offset(race_path.to_local(global_position))
		reset_pos = race_path.to_global(path_curve.sample_baked(closest_offset))
		fwd = _path_tangent_at_offset(closest_offset)
		current_path_offset = closest_offset
		_offset_hint_valid = true

	# FIX: without a path the old code never un-flipped the car. We now always re-orient it upright.
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var look_dir: Vector3 = -fwd if invert_forward_direction else fwd
	global_transform = Transform3D(Basis.looking_at(look_dir, Vector3.UP), reset_pos + Vector3.UP * 1.2)

	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	engine_force = 0.0
	brake = 0.0
	steering = 0.0
	upside_down_timer = 0.0
	offtrack_timer = 0.0
	stuck_timer = 0.0
	wrong_way_timer = 0.0
	recovery_streak = 0
	handbrake = false
	# FIX: lane / avoidance state survived the reset and sent the car sideways right after respawning.
	target_lane_offset = 0.0
	current_lane_offset = 0.0
	lane_hold_timer = 0.0
	smoothed_avoidance_steer = 0.0
	speed_pid.reset()
	steering_pid.reset()
	_transition_to_state(AIState.DRIVING_RACING)

func _calculate_steering_angle_towards(target_global_pos: Vector3) -> float:
	var local_target: Vector3 = global_transform.affine_inverse() * target_global_pos
	if invert_forward_direction:
		local_target = -local_target
	var angle: float = atan2(-local_target.x, -local_target.z)
	return angle

func _update_debug_visuals() -> void:
	var debug_mesh_instance: MeshInstance3D = get_node_or_null("DebugGizmoMesh") as MeshInstance3D

	if not debug_mesh_instance:
		debug_mesh_instance = MeshInstance3D.new()
		debug_mesh_instance.name = "DebugGizmoMesh"
		var im_mesh: ImmediateMesh = ImmediateMesh.new()
		debug_mesh_instance.mesh = im_mesh
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		debug_mesh_instance.material_override = mat
		add_child(debug_mesh_instance)

	var im: ImmediateMesh = debug_mesh_instance.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	im.surface_set_color(Color.GREEN)
	im.surface_add_vertex(to_local(global_position + Vector3.UP * 0.5))
	im.surface_add_vertex(to_local(debug_target_pos))
	im.surface_set_color(Color.YELLOW)
	for sample in debug_path_samples:
		im.surface_add_vertex(to_local(sample))
		im.surface_add_vertex(to_local(sample + Vector3.UP * 2.0))
	im.surface_set_color(Color.RED)
	for hit in debug_ray_hit_points:
		im.surface_add_vertex(to_local(hit))
		im.surface_add_vertex(to_local(hit + Vector3.UP * 1.5))
	im.surface_end()

# ------------------------------------------------------------------------------
# HUNT / PURSUIT MODE
# Reuses this script's own steering PID, speed PID, rays, recovery and grudge system.
# While hunting, the car ignores the race path (no wrong-way / off-track resets,
# no lane tactics, no drifting) and drives at target_chase_vehicle instead.
# ------------------------------------------------------------------------------
func _enter_tree() -> void:
	if not _hunters.has(self):
		_hunters.append(self)

func _exit_tree() -> void:
	_hunters.erase(self)

## Start hunting right now (also enables hunt mode).
func start_hunt() -> void:
	enable_hunt_mode = true
	if is_instance_valid(target_chase_vehicle):
		_hunt_last_known = target_chase_vehicle.global_position
		_set_hunt_phase(HuntPhase.PURSUE)
	else:
		hunt_always_active = true

## Stop hunting and go back to racing the path.
func stop_hunt() -> void:
	hunt_always_active = false
	_set_hunt_phase(HuntPhase.DORMANT)

## Called on other hunters when one of them spots the player. You can also call it yourself (sirens, events...).
func hunt_alert(who: Node3D) -> void:
	if not enable_hunt_mode or who == null:
		return
	if who is SVD_BODY and who != target_chase_vehicle:
		target_chase_vehicle = who as SVD_BODY
	_hunt_last_known = who.global_position
	_set_hunt_phase(HuntPhase.PURSUE)

func get_debug_text() -> String:
	var text: String = "State: " + AIState.keys()[current_state]
	if enable_hunt_mode:
		text += "\nHunt: " + HuntPhase.keys()[_hunt_phase] + " / " + HuntTactic.keys()[_hunt_tactic]
		if is_instance_valid(target_chase_vehicle):
			text += " | dist %.0f" % global_position.distance_to(target_chase_vehicle.global_position)
	return text

func _refresh_debug_label() -> void:
	if debug_label_3d:
		debug_label_3d.text = get_debug_text()

func _is_hunting() -> bool:
	return enable_hunt_mode and _hunt_phase != HuntPhase.DORMANT

func _hunt_near_target() -> bool:
	if _hunt_phase != HuntPhase.PURSUE or not is_instance_valid(target_chase_vehicle):
		return false
	return global_position.distance_to(target_chase_vehicle.global_position) < hunt_busted_range * 1.5

func _setup_hunt_navigation() -> void:
	if not enable_hunt_mode or not hunt_use_navigation:
		return
	for node in find_children("*", "NavigationAgent3D", true, false):
		_hunt_nav = node as NavigationAgent3D
		break
	if _hunt_nav == null:
		_hunt_nav = NavigationAgent3D.new()
		_hunt_nav.name = "HuntNavigationAgent"
		add_child(_hunt_nav)
	_hunt_nav.path_desired_distance = 4.0
	_hunt_nav.target_desired_distance = 4.0
	_hunt_nav.avoidance_enabled = false

func _hunt_has_los(to: Vector3) -> bool:
	var lift: Vector3 = Vector3.UP * 0.6
	var exclude: Array[RID] = [get_rid()]
	var col: CollisionObject3D = target_chase_vehicle as CollisionObject3D
	if col:
		exclude.append(col.get_rid())
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position + lift, to + lift, hunt_los_mask, exclude)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _hunt_exception_rays() -> Array[RayCast3D]:
	var rays: Array[RayCast3D] = []
	for sensor in _avoidance_sensors:
		var r: RayCast3D = sensor["ray"]
		if r:
			rays.append(r)
	if ray_front_center and not rays.has(ray_front_center):
		rays.append(ray_front_center)
	return rays

# The avoidance rays must not steer us away from the car we are trying to hit.
func _set_hunt_ray_exceptions(active: bool) -> void:
	var rays: Array[RayCast3D] = _hunt_exception_rays()
	if is_instance_valid(_hunt_excepted_target):
		for r in rays:
			r.remove_exception(_hunt_excepted_target)
	_hunt_excepted_target = null
	if not active:
		return
	var col: CollisionObject3D = target_chase_vehicle as CollisionObject3D
	if col:
		for r in rays:
			r.add_exception(col)
		_hunt_excepted_target = col

func _set_hunt_phase(new_phase: HuntPhase) -> void:
	if _hunt_phase == new_phase:
		return
	_hunt_phase = new_phase
	match new_phase:
		HuntPhase.PURSUE:
			_hunt_lost_timer = 0.0
			_hunt_busted_timer = 0.0
			_set_hunt_ray_exceptions(true)
			if current_state == AIState.DRIVING_OVERTAKING or current_state == AIState.DRIVING_DEFENDING:
				_transition_to_state(AIState.DRIVING_RACING)
		HuntPhase.SEARCH:
			_hunt_search_timer = 0.0
			_hunt_search_point = _hunt_last_known
			_hunt_next_search_pick = uptime_timer + 6.0
		HuntPhase.DORMANT:
			_hunt_chase_time = 0.0
			_set_hunt_ray_exceptions(false)
			_offset_hint_valid = false
			target_lane_offset = 0.0
			current_lane_offset = 0.0
			lane_hold_timer = 0.0
	_refresh_debug_label()
	hunt_phase_changed.emit(int(new_phase))

func _hunt_can_detect(dist: float) -> bool:
	if hunt_always_active:
		return true
	return dist <= hunt_hearing_range or (dist <= hunt_detect_range and _hunt_los)

func _update_hunt_target_info(delta: float, has_target: bool) -> void:
	if not has_target:
		_hunt_t_vel = Vector3.ZERO
		_hunt_t_speed = 0.0
		_hunt_has_last_pos = false
		return
	var pos: Vector3 = target_chase_vehicle.global_position
	if not _hunt_has_last_pos:
		_hunt_last_t_pos = pos
		_hunt_est_vel = Vector3.ZERO
		_hunt_has_last_pos = true
	var raw: Vector3 = (pos - _hunt_last_t_pos) / maxf(delta, 0.0001)
	if raw.length() > 120.0:
		raw = Vector3.ZERO
	_hunt_est_vel = _hunt_est_vel.lerp(raw, 0.35)
	_hunt_last_t_pos = pos
	var body: RigidBody3D = target_chase_vehicle as RigidBody3D
	_hunt_t_vel = body.linear_velocity if body else _hunt_est_vel
	_hunt_t_vel.y = 0.0
	_hunt_t_speed = _hunt_t_vel.length()
	if _hunt_t_speed > 2.0:
		_hunt_t_fwd = _hunt_t_vel / _hunt_t_speed
	else:
		var to_t: Vector3 = pos - global_position
		to_t.y = 0.0
		_hunt_t_fwd = to_t.normalized()
	_hunt_t_right = _hunt_t_fwd.cross(Vector3.UP)

# Runs every physics frame (even while racing normally) so the car can notice the player.
func _update_hunt_awareness(delta: float) -> void:
	var has_target: bool = is_instance_valid(target_chase_vehicle)
	_update_hunt_target_info(delta, has_target)

	if uptime_timer >= _hunt_next_los:
		_hunt_next_los = uptime_timer + 0.15
		_hunt_los = has_target and _hunt_has_los(target_chase_vehicle.global_position)

	# The player can be respawned (new node) while we are hunting: re-point the ray exceptions.
	if _is_hunting() and has_target and _hunt_excepted_target != (target_chase_vehicle as CollisionObject3D):
		_set_hunt_ray_exceptions(true)

	var dist: float = INF
	if has_target:
		dist = global_position.distance_to(target_chase_vehicle.global_position)

	match _hunt_phase:
		HuntPhase.DORMANT:
			if has_target and _hunt_can_detect(dist):
				_hunt_last_known = target_chase_vehicle.global_position
				_set_hunt_phase(HuntPhase.PURSUE)
				_alert_nearby_hunters()
		HuntPhase.PURSUE:
			if not has_target:
				_set_hunt_phase(HuntPhase.SEARCH)
				return
			_hunt_chase_time += delta
			_hunt_last_known = target_chase_vehicle.global_position
			var lost: bool = dist > hunt_lose_range or (dist > hunt_detect_range and not _hunt_los)
			if lost and not hunt_always_active:
				_hunt_lost_timer += delta
				if _hunt_lost_timer >= hunt_lose_time:
					hunt_target_lost.emit()
					_set_hunt_phase(HuntPhase.SEARCH)
					return
			else:
				_hunt_lost_timer = 0.0
			if dist < hunt_busted_range and _hunt_t_speed < hunt_busted_speed:
				_hunt_busted_timer += delta
				if _hunt_busted_timer >= hunt_busted_time:
					_hunt_busted_timer = 0.0
					hunt_target_busted.emit(target_chase_vehicle)
			else:
				_hunt_busted_timer = maxf(_hunt_busted_timer - delta * 2.0, 0.0)
		HuntPhase.SEARCH:
			_hunt_search_timer += delta
			if has_target and _hunt_can_detect(dist):
				_hunt_last_known = target_chase_vehicle.global_position
				_set_hunt_phase(HuntPhase.PURSUE)
				_alert_nearby_hunters()
			elif _hunt_search_timer >= hunt_search_time:
				_set_hunt_phase(HuntPhase.DORMANT)

func _alert_nearby_hunters() -> void:
	for c in _hunters:
		if c == self or not is_instance_valid(c) or not c.enable_hunt_mode:
			continue
		if c._hunt_phase == HuntPhase.PURSUE:
			continue
		if global_position.distance_to(c.global_position) <= hunt_alert_radius:
			c.hunt_alert(target_chase_vehicle)

# x = this hunter's slot among the cars pursuing the same target, y = how many are pursuing.
func _hunt_slot_info() -> Vector2i:
	var slot: int = 0
	var count: int = 0
	for c in _hunters:
		if not is_instance_valid(c) or c._hunt_phase != HuntPhase.PURSUE or c.target_chase_vehicle != target_chase_vehicle:
			continue
		if c == self:
			slot = count
		count += 1
	return Vector2i(slot, count)

func _hunt_aggression_now() -> float:
	var agg: float = hunt_aggression + _hunt_chase_time * hunt_escalation_per_second
	if enable_grudge_system and is_instance_valid(target_chase_vehicle) and grudge_table.has(target_chase_vehicle):
		agg += float(grudge_table[target_chase_vehicle])
	return clampf(agg, 0.0, 1.0)

func _hunt_pick_tactic(dist: float, agg: float, info: Vector2i) -> HuntTactic:
	var cooling: bool = uptime_timer < _hunt_pit_ready_time
	if dist < hunt_pit_range:
		if cooling:
			return HuntTactic.REPOSITION if dist < hunt_pit_range * 0.8 else HuntTactic.CHASE
		if hunt_allow_pit and agg >= 0.4 and _hunt_t_speed > 5.0:
			return HuntTactic.PIT
		return HuntTactic.CHASE
	if info.y > 1 and info.x > 0:
		match info.x % 3:
			1:
				return HuntTactic.FLANK_RIGHT
			2:
				return HuntTactic.FLANK_LEFT
			_:
				return HuntTactic.BLOCK if _hunt_t_speed > 8.0 else HuntTactic.FLANK_RIGHT
	if dist > hunt_intercept_distance and _hunt_t_speed > 5.0:
		return HuntTactic.INTERCEPT
	return HuntTactic.CHASE

func _hunt_aim_point(tpos: Vector3, dist: float) -> Vector3:
	var lead_t: float = clampf(dist / maxf(current_speed_mps, 8.0), 0.0, hunt_max_lead_time)
	var led: Vector3 = tpos + _hunt_t_vel * lead_t
	match _hunt_tactic:
		HuntTactic.INTERCEPT:
			return led
		HuntTactic.FLANK_RIGHT:
			return led + _hunt_t_right * minf(hunt_flank_offset, dist * 0.35)
		HuntTactic.FLANK_LEFT:
			return led - _hunt_t_right * minf(hunt_flank_offset, dist * 0.35)
		HuntTactic.BLOCK:
			return led + _hunt_t_fwd * hunt_block_distance
		HuntTactic.PIT:
			var lateral: float = (global_position - tpos).dot(_hunt_t_right)
			var side: float = 1.0 if lateral >= 0.0 else -1.0
			return tpos - _hunt_t_fwd * 1.4 + _hunt_t_right * side * 0.7 + _hunt_t_vel * 0.15
		HuntTactic.REPOSITION:
			return tpos - _hunt_t_fwd * hunt_reposition_gap
	return tpos + _hunt_t_vel * minf(lead_t, 0.4)

func _hunt_pursuit_top_speed(dist: float, agg: float) -> float:
	var top: float = max_speed_mps * hunt_speed_scale * lerpf(0.8, 1.0, agg)
	top *= 1.0 + hunt_rubber_band_boost * clampf((dist - 40.0) / hunt_rubber_band_distance, 0.0, 1.0)
	match _hunt_tactic:
		HuntTactic.REPOSITION:
			top = minf(top, _hunt_t_speed * 1.05 + 2.0)
		HuntTactic.CHASE, HuntTactic.PIT:
			if dist < 30.0:
				top = minf(top, maxf(_hunt_t_speed * 1.2 + 6.0, 12.0))
	return top

func _hunt_route_to(dest: Vector3) -> Vector3:
	if _hunt_nav == null:
		return dest
	if uptime_timer >= _hunt_next_nav_update:
		_hunt_next_nav_update = uptime_timer + hunt_nav_repath_time
		_hunt_nav_direct = _hunt_has_los(dest)
		if not _hunt_nav_direct:
			_hunt_nav.target_position = dest
	if _hunt_nav_direct:
		return dest
	var map: RID = _hunt_nav.get_navigation_map()
	if NavigationServer3D.map_get_iteration_id(map) == 0 or _hunt_nav.is_navigation_finished():
		return dest
	var next_pos: Vector3 = _hunt_nav.get_next_path_position()
	if next_pos.distance_to(global_position) < 1.5:
		return dest
	return next_pos

func _hunt_search_aim() -> Vector3:
	_hunt_top_speed = max_speed_mps * 0.45
	if uptime_timer >= _hunt_next_search_pick or global_position.distance_to(_hunt_search_point) < 10.0:
		var ang: float = randf() * TAU
		_hunt_search_point = _hunt_last_known + Vector3(cos(ang), 0.0, sin(ang)) * randf_range(15.0, 45.0)
		_hunt_next_search_pick = uptime_timer + 7.0
	return _hunt_route_to(_hunt_search_point)

# Returns the point the car should steer at this frame and sets _hunt_top_speed.
func _hunt_update(_delta: float) -> Vector3:
	if _hunt_phase == HuntPhase.SEARCH or not is_instance_valid(target_chase_vehicle):
		return _hunt_search_aim()
	var tpos: Vector3 = target_chase_vehicle.global_position
	var dist: float = global_position.distance_to(tpos)
	var agg: float = _hunt_aggression_now()
	var tactic: HuntTactic = _hunt_pick_tactic(dist, agg, _hunt_slot_info())
	if tactic != _hunt_tactic:
		_hunt_tactic = tactic
		_refresh_debug_label()
	_hunt_top_speed = _hunt_pursuit_top_speed(dist, agg)
	return _hunt_route_to(_hunt_aim_point(tpos, dist))

func _hunt_target_speed(steer_angle: float) -> float:
	var turn: float = clampf(absf(steer_angle) / deg_to_rad(75.0), 0.0, 1.0)
	var v: float = lerpf(_hunt_top_speed, hunt_corner_speed, turn)
	var front_clear: float = clampf(_ray_distance(ray_front_center) / 18.0, 0.0, 1.0)
	v *= lerpf(0.35, 1.0, front_clear)
	return clampf(maxf(v, hunt_min_speed), 5.0, max_speed_mps * 1.30)
