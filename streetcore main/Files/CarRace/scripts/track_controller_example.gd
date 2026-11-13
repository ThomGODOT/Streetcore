extends Node

@onready var race_manager: RaceManager = $".."
@onready var results_screen: Control = $"../ResultsScreen"

@export var garage_menu_scene_path: String = "res://Files/CarOwnership/scenes/ui/Showroom.tscn"
@export var main_menu_scene_path: String = "res://Files/CarGameUI/scenes/ui/MainMenu.tscn"

func _ready() -> void:
	race_manager.add_to_group("race_manager")
	race_manager.race_finished.connect(_on_race_finished)
	results_screen.retry_pressed.connect(_on_retry)
	results_screen.garage_pressed.connect(_on_garage)
	results_screen.menu_pressed.connect(_on_menu)

func _on_race_finished(result: Dictionary) -> void:
	results_screen.show_results(result)

func _on_retry() -> void:
	get_tree().reload_current_scene()

func _on_garage() -> void:
	get_tree().change_scene_to_file(garage_menu_scene_path)

func _on_menu() -> void:
	get_tree().change_scene_to_file(main_menu_scene_path)
