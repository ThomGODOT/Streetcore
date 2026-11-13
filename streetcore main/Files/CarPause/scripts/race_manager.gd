extends Node
class_name RaceManager

@export var checkpoints_parent: NodePath
@export var total_laps: int = 3
@export var track_id: String = ""

@export_group("HUD")
@export var hud_path: NodePath
@export var minimap_camera_path: NodePath
@export var minimap_marker_path: NodePath

var _car: SVD_BODY
var _hud: Control
var _minimap_camera: Camera3D
var _minimap_marker: Control

@export_group("Graphics")
@export var enviro: WorldEnvironment
@export var camer: Camera3D

@export_group("Medal Times (seconds, total race time)")
@export var gold_time: float = 90.0
@export var silver_time: float = 115.0
@export var bronze_time: float = 140.0

@export_group("Rewards")
@export var base_reward: int = 500
@export var gold_bonus: int = 1000
@export var silver_bonus: int = 500
@export var bronze_bonus: int = 200

enum RaceState {
	WAITING,
	RACING,
	FINISHED,
}

signal race_started
signal checkpoint_passed(index: int, total: int)
signal lap_completed(lap: int, lap_time: float, best_lap_time: float)
signal position_changed(position: int, total: int)
signal standings_changed(standings: Array)
signal race_finished(result: Dictionary)

var checkpoints: Array[RaceCheckpoint] = []
var next_checkpoint_index: int = 0
var current_lap: int = 0
var best_lap_time: float = INF
var lap_times: Array[float] = []
var race_active: bool = false
var race_finished_flag: bool = false
var race_state: RaceState = RaceState.WAITING

var _elapsed_race_time: float = 0.0
var _elapsed_lap_time: float = 0.0
var last_checkpoint_transform: Transform3D
var _has_checkpoint: bool = false

var _racer_states: Dictionary = {}
var _finish_order: Array[int] = []
var _last_reported_position: int = -1
var _last_reported_total: int = -1
var _last_standing_order: Array[int] = []

func _ready() -> void:
	add_to_group("race_manager")
	GraphicsSettings.register_scene_nodes(enviro, camer)
	_hud = get_node(hud_path) as Control if not hud_path.is_empty() else null
	if not _hud:
		push_error("RaceManager: set 'Hud Path' in the Inspector to your HUD instance.")
	_minimap_camera = get_node(minimap_camera_path) as Camera3D if not minimap_camera_path.is_empty() else null
	_minimap_marker = get_node(minimap_marker_path) as Control if not minimap_marker_path.is_empty() else null
	
	lap_completed.connect(_on_lap_completed)
	race_started.connect(_on_race_started)
	if checkpoints_parent.is_empty():
		push_error("RaceManager: set 'Checkpoints Parent' in the Inspector.")
		return
	if not has_node(checkpoints_parent):
		push_error("RaceManager: checkpoints_parent path '%s' does not exist." % checkpoints_parent)
		return
	var parent: Node = get_node(checkpoints_parent)
	for c in parent.get_children():
		if c is RaceCheckpoint:
			checkpoints.append(c)
			c.car_passed.connect(_on_checkpoint_passed.bind(checkpoints.size() - 1))
			
	if checkpoints.is_empty():
		push_error("RaceManager: no RaceCheckpoint children found under checkpoints_parent.")
	elif not checkpoints[-1].is_finish_line:
		push_warning("RaceManager: last checkpoint isn't marked as finish line - laps won't complete.")
		
	if total_laps < 1:
		push_warning("RaceManager: total_laps must be at least 1. Clamping to 1.")
		total_laps = 1
	if _hud:
		_hud.update_lap(1, total_laps)
		_hud.update_timer(0.0)
		_hud.update_best_lap(0.0)

func _process(_delta: float) -> void:
	_discover_ai_racers()
	if _car and _hud:
		_hud.update_speed(_car.speed_kmh, _car.rpm, _car.get_gear_string())
	if _hud:
		_hud.update_timer(get_elapsed_time())
	if race_active:
		_update_standings()

func _physics_process(delta: float) -> void:
	if not race_active:
		return
	_elapsed_race_time += delta
	_elapsed_lap_time += delta

func _on_checkpoint_passed(car: Node3D, idx: int) -> void:
	if race_finished_flag:
		return
	if car == null or not is_instance_valid(car):
		return
	if checkpoints.is_empty() or idx < 0 or idx >= checkpoints.size():
		return
	if not race_active:
		if car != _car or idx != 0:
			return
		_start_race()
	
	var state: Dictionary = _get_or_register_racer(car)
	var expected_checkpoint: int = int(state["next_checkpoint"])
	if idx != expected_checkpoint:
		return
	
	state["last_checkpoint"] = idx
	state["last_checkpoint_time"] = _elapsed_race_time
	
	if car == _car:
		checkpoint_passed.emit(idx, checkpoints.size())
		next_checkpoint_index += 1
		
		if checkpoints[idx].is_finish_line:
			_complete_lap()
		else:
			state["next_checkpoint"] = next_checkpoint_index
	else:
		if checkpoints[idx].is_finish_line:
			_complete_ai_lap(state)
		else:
			state["next_checkpoint"] = (idx + 1) % checkpoints.size()
	
	if car == _car:
		# _complete_lap()
		state["next_checkpoint"] = next_checkpoint_index
		
	last_checkpoint_transform = checkpoints[idx].global_transform
	_has_checkpoint = true if car == _car else _has_checkpoint

func _start_race() -> void:
	race_active = true
	race_finished_flag = false
	race_state = RaceState.RACING
	_elapsed_race_time = 0.0
	_elapsed_lap_time = 0.0
	current_lap = 0
	next_checkpoint_index = 0
	best_lap_time = INF
	lap_times.clear()
	_finish_order.clear()
	_last_reported_position = -1
	_last_reported_total = -1
	_last_standing_order.clear()
	
	_reset_racer_states()
	if _car:
		_get_or_register_racer(_car)
		var player_state: Dictionary = _get_or_register_racer(_car)
		player_state["next_checkpoint"] = 0
		player_state["completed_laps"] = 0
		player_state["last_checkpoint"] = -1
		player_state["finished"] = false
		
	_sync_ai_laps(1)
	
	race_started.emit()
	_update_standings(true)
	
func _complete_lap() -> void:
	var lap_time: float = _elapsed_lap_time
	lap_times.append(lap_time)
	best_lap_time = min(best_lap_time, lap_time)
	current_lap += 1
	_elapsed_lap_time = 0.0
	next_checkpoint_index = 0
	
	if _car:
		var player_state: Dictionary = _get_or_register_racer(_car)
		player_state["completed_laps"] = current_lap
		player_state["next_checkpoint"] = 0
		player_state["last_checkpoint"] = checkpoints.size() - 1
		if current_lap >= total_laps:
			player_state["finished"] = true
			_register_finish(_car)
			
	lap_completed.emit(current_lap, lap_time, best_lap_time)
	if current_lap >= total_laps:
		_update_standings(true)
		_finish_race(_elapsed_race_time)
	
func _complete_ai_lap(state: Dictionary) -> void:
	var completed: int = int(state["completed_laps"]) + 1
	state["completed_laps"] = completed
	state["next_checkpoint"] = 0
	state["last_checkpoint"] = checkpoints.size() - 1

	if completed >= total_laps:
		state["finished"] = true
		var racer: Node3D = state["car"] as Node3D
		if racer:
			_register_finish(racer)

func _finish_race(total_time: float) -> void:
	race_active = false
	race_finished_flag = true
	race_state = RaceState.FINISHED
	
	var medal: String = "none"
	var bonus: int = 0
	if total_time <= gold_time:
		medal = "gold"
		bonus = gold_bonus
	elif total_time <= silver_time:
		medal = "silver"
		bonus = silver_bonus
	elif total_time <= bronze_time:
		medal = "bronze"
		bonus = bronze_bonus
		
	var reward: int = base_reward + bonus
	var player_position: int = get_race_position()
	var total_racers: int = _get_active_racer_count()
	
	var result: Dictionary = {
		"total_time": total_time,
		"best_lap": best_lap_time,
		"lap_times": lap_times.duplicate(),
		"medal": medal,
		"reward": reward,
		"laps": total_laps,
		"position": player_position,
		"total_racers": total_racers,
		"standings": get_standings(),
	}
	
	Garage.add_currency(reward)
	var new_record: bool = false
	if not track_id.is_empty():
		# Check against the old best BEFORE reporting this run (no record yet counts as a record).
		var previous_best: float = TrackRecords.get_best_time(track_id)
		new_record = previous_best <= 0.0 or total_time < previous_best
		TrackRecords.report_result(track_id, total_time)
	result["new_record"] = new_record
	race_finished.emit(result)

func _on_lap_completed(lap: int, _lap_time: float, best_time: float) -> void:
	if _hud:
		if lap < total_laps:
			_hud.update_lap(lap + 1, total_laps)
		else:
			_hud.update_lap(total_laps, total_laps)
		_hud.update_best_lap(best_time)
		
	var active_lap: int = clampi(lap + 1, 1, total_laps)
	_sync_ai_laps(active_lap)

## Broadcasts the current lap and race length to every AI in the group.
## Called on race start and on every lap completion.
func _sync_ai_laps(active_lap: int) -> void:
	for ai in get_tree().get_nodes_in_group("ai_racer"):
		if ai.has_method("sync_race_lap"):
			ai.sync_race_lap(active_lap, total_laps)

func _on_race_started() -> void:
	if _hud:
		_hud.update_lap(1, total_laps)
		_hud.update_timer(0.0)
		if _hud.has_method("update_position"):
			_hud.update_position(1, _get_active_racer_count())

func set_car(car: SVD_BODY) -> void:
	_car = car
	_get_or_register_racer(car)
	if _minimap_camera:
		_minimap_camera.set_target(car)
	if _minimap_marker:
		_minimap_marker.set_target(car)

func get_elapsed_time() -> float:
	return _elapsed_race_time

func get_current_lap_time() -> float:
	return _elapsed_lap_time

func has_checkpoint() -> bool:
	return _has_checkpoint

func get_last_checkpoint_transform() -> Transform3D:
	return last_checkpoint_transform

func get_race_position() -> int:
	if not _car:
		return 0
	var standings: Array = _build_standings()
	for entry in standings:
		if entry["car"] == _car:
			return int(entry["position"])
	return 0

func get_total_racers() -> int:
	_discover_ai_racers()
	return _get_active_racer_count()

func get_standings() -> Array:
	var result: Array = []
	for entry in _build_standings():
		var racer: Node3D = entry["car"] as Node3D
		result.append({
			"name": racer.name if racer else "Unknown",
			"position": entry["position"],
			"progress": entry["progress"],
			"finished": entry["finished"],
		})
	return result

func reset_race() -> void:
	race_active = false
	race_finished_flag = false
	race_state = RaceState.WAITING
	next_checkpoint_index = 0
	current_lap = 0
	lap_times.clear()
	best_lap_time = INF
	_elapsed_race_time = 0.0
	_elapsed_lap_time = 0.0
	_has_checkpoint = false
	last_checkpoint_transform = Transform3D()
	_finish_order.clear()
	_last_reported_position = -1
	_last_reported_total = -1
	_last_standing_order.clear()
	_reset_racer_states()
	if _hud:
		_hud.update_lap(1, total_laps)
		_hud.update_timer(0.0)
		_hud.update_best_lap(0.0)
		if _hud.has_method("update_position"):
			_hud.update_position(1, _get_active_racer_count())
	_sync_ai_laps(1)

func _discover_ai_racers() -> void:
	for ai in get_tree().get_nodes_in_group("ai_racer"):
		if ai is Node3D and is_instance_valid(ai):
			_get_or_register_racer(ai as Node3D)

func _get_or_register_racer(racer: Node3D) -> Dictionary:
	var id: int = racer.get_instance_id()
	if not _racer_states.has(id):
		_racer_states[id] = {
			"car": racer,
			"next_checkpoint": 0,
			"last_checkpoint": -1,
			"completed_laps": 0,
			"finished": false,
			"finish_order": -1,
			"last_checkpoint_time": 0.0,
		}
	return _racer_states[id]

func _reset_racer_states() -> void:
	_racer_states.clear()
	_discover_ai_racers()
	if _car:
		_get_or_register_racer(_car)

func _register_finish(racer: Node3D) -> void:
	if not racer or not is_instance_valid(racer):
		return
	var id: int = racer.get_instance_id()
	if _finish_order.has(id):
		return
	_finish_order.append(id)
	var state: Dictionary = _get_or_register_racer(racer)
	state["finish_order"] = _finish_order.size()

func _build_standings() -> Array:
	_prune_invalid_racers()
	_discover_ai_racers()

	var entries: Array = []
	for state in _racer_states.values():
		var racer: Node3D = state["car"] as Node3D
		if not racer or not is_instance_valid(racer):
			continue
		entries.append({
			"car": racer,
			"state": state,
			"progress": _calculate_progress(state),
			"finished": bool(state["finished"]),
		})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_finished: bool = bool(a["finished"])
		var b_finished: bool = bool(b["finished"])
		if a_finished and b_finished:
			return int(a["state"]["finish_order"]) < int(b["state"]["finish_order"])
		if a_finished != b_finished:
			return a_finished
		if is_equal_approx(float(a["progress"]), float(b["progress"])):
			return a["car"].get_instance_id() < b["car"].get_instance_id()
		return float(a["progress"]) > float(b["progress"])
	)
	
	for i in range(entries.size()):
		entries[i]["position"] = i + 1
	return entries

func _calculate_progress(state: Dictionary) -> float:
	if checkpoints.is_empty():
		return float(state["completed_laps"])
		
	var completed_laps: int = int(state["completed_laps"])
	if bool(state["finished"]):
		return float(total_laps * checkpoints.size())
		
	var next_idx: int = clampi(int(state["next_checkpoint"]), 0, checkpoints.size() - 1)
	var last_idx: int = int(state["last_checkpoint"])
	if last_idx < 0:
		return float(completed_laps * checkpoints.size())
		
	var racer: Node3D = state["car"] as Node3D
	var passed_score: float = float(completed_laps * checkpoints.size() + last_idx + 1)
	if not racer or not is_instance_valid(racer):
		return passed_score

	var next_checkpoint: RaceCheckpoint = checkpoints[next_idx]
	var previous_checkpoint: RaceCheckpoint = checkpoints[last_idx]
	var segment_length: float = previous_checkpoint.global_position.distance_to(next_checkpoint.global_position)
	if segment_length <= 0.01:
		return passed_score
		
	var distance_to_next: float = racer.global_position.distance_to(next_checkpoint.global_position)
	var fraction: float = clampf(1.0 - (distance_to_next / segment_length), 0.0, 0.999)
	return passed_score + fraction

func _update_standings(force_emit: bool = false) -> void:
	var standings: Array = _build_standings()
	var order: Array[int] = []
	for entry in standings:
		order.append(int(entry["car"].get_instance_id()))
		
	var order_changed: bool = order != _last_standing_order
	if force_emit or order_changed:
		_last_standing_order = order.duplicate()
		standings_changed.emit(get_standings())
		
	if not _car:
		return
	var player_position: int = 0
	for entry in standings:
		if entry["car"] == _car:
			player_position = int(entry["position"])
			break
	
	var total: int = standings.size()
	if force_emit or player_position != _last_reported_position or total != _last_reported_total:
		_last_reported_position = player_position
		_last_reported_total = total
		position_changed.emit(player_position, total)
		if _hud and _hud.has_method("update_position"):
			_hud.update_position(player_position, total)

func _get_active_racer_count() -> int:
	return _build_standings().size()

func _prune_invalid_racers() -> void:
	var remove_ids: Array[int] = []
	for id in _racer_states.keys():
		var state: Dictionary = _racer_states[id]
		var racer: Node3D = state["car"] as Node3D
		if not racer or not is_instance_valid(racer):
			remove_ids.append(int(id))
	for id in remove_ids:
		_racer_states.erase(id)
