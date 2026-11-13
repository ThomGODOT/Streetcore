extends Resource
class_name CarData

@export var car_id: String = ""
@export var display_name: String = "Unnamed"
@export_enum("Starter", "Sport", "Muscle", "Super") var category: String = "Starter"

@export var scene_path: String = ""
@export var thumbnail: Texture2D
@export var accent_color: Color = Color(0.35, 0.55, 1.0)

@export var price: int = 0

@export_range(0, 100) var stat_speed: int = 50
@export_range(0, 100) var stat_acceleration: int = 50
@export_range(0, 100) var stat_handling: int = 50
