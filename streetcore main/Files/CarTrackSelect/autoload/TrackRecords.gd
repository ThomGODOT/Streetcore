extends Node

signal record_updated(track_id: String, new_best: float)

const SAVE_PATH := "user://track_records.cfg"

var best_times: Dictionary = {}

func _ready() -> void:
	load_records()

func report_result(track_id: String, total_time: float) -> bool:
	if track_id.is_empty():
		return false
	var current: float = best_times.get(track_id, INF)
	if total_time < current:
		best_times[track_id] = total_time
		record_updated.emit(track_id, total_time)
		save_records()
		return true
	return false

func get_best_time(track_id: String) -> float:
	return best_times.get(track_id, -1.0)

func reset_all() -> void:
	best_times = {}
	save_records()

func save_records() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("records", "best_times", best_times)
	cfg.save(SAVE_PATH)
 
func load_records() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		return
	best_times = cfg.get_value("records", "best_times", best_times)
