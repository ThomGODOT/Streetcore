extends Control

@export var race_manager_path: NodePath

@onready var timer_label: Label = %TimerLabel
@onready var lap_label: Label = %LapLabel
@onready var best_lap_label: Label = %BestLapLabel

var race_manager: RaceManager

func _ready() -> void:

	if race_manager == null:
		push_error("RaceHUD: no RaceManager assigned/found. Set 'race_manager_path' or add your RaceManager to the 'race_manager' group.")
		return

	race_manager.lap_completed.connect(_on_lap_completed)
	_update_lap_label(0)

func _process(_delta: float) -> void:
	if race_manager == null:
		return
	timer_label.text = _format_time(race_manager.get_elapsed_time())

func _on_lap_completed(lap: int, _lap_time: float, best: float) -> void:
	_update_lap_label(lap)
	best_lap_label.text = "Best Lap: %s" % _format_time(best)

func _update_lap_label(lap: int) -> void:
	lap_label.text = "Lap %d / %d" % [lap, race_manager.total_laps]

func _format_time(t: float) -> String:
	var minutes: int = int(t) / 60
	var seconds: int = int(t) % 60
	var millis: int = int((t - int(t)) * 100)
	return "%02d:%02d.%02d" % [minutes, seconds, millis]
