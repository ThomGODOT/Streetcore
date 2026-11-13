extends Node

signal car_selected(car_id: String)
signal car_purchased(car_id: String)
signal car_color_changed(car_id: String)

const SAVE_PATH := "user://player_cars.cfg"

const CAR_CATALOG: Dictionary = {
	"starter_mazda": {
		"name": "Mazda RX Street",
		"price": 0,
		"scene_path": "res://Vehicles/mazda_rx-8_special_edition/mazda.tscn",
		"paint_materials": ["Material.001"],
		"base_rating": 120,
		"description": "Your first car. Reliable, drift-ready.",
	},
	"bmm 2001": {
		"name": "Bmm 2001",
		"price": 0,
		"scene_path": "res://Vehicles/2001_bmw_m3_gtr/bmw.tscn",
		"thumbnail": null,
		"description": "Higher base power, pricier upgrades.",
	},
	"ford matsang": {
		"name": "Ford Matsang",
		"price": 0,
		"scene_path": "res://Vehicles/2015_ford_mustang_gt/Ford must.tscn",
		"thumbnail": null,
		"description": "Higher base power, pricier upgrades.",
	},
		"nesan skylite": {
		"name": "Nesan Sky",
		"price": 0,
		"scene_path": "res://Vehicles/nissan_skyline_gt-r_r34_special_edition/nisan.tscn",
		"thumbnail": null,
		"description": "Higher base power, pricier upgrades.",
	},
	# Add more cars here, e.g.:
	# "supra": {
	# 	"name": "Turbo Supra",
	# 	"price": 15000,
	# 	"scene_path": "res://cars/supra/car.tscn",
	# 	"thumbnail": null,
	# 	"description": "Higher base power, pricier upgrades.",
	# },
}

# Optional per-car catalog keys used by the Showroom:
#   "paint_materials": ["Material.002"]   names of the body-paint materials that the Paint tab recolours
#                                          (turn on print_material_names in showroom.gd to list them)
#   "base_rating": 300                    starting Performance Index (default 300); upgrades add up to +120

var owned_car_ids: Array = []
var selected_car_id: String = ""
var car_colors: Dictionary = {}

func _ready() -> void:
	load_data()
	if owned_car_ids.is_empty():
		_grant_starter_car()

func _grant_starter_car() -> void:
	for id in CAR_CATALOG.keys():
		if int(CAR_CATALOG[id].get("price", 0)) == 0:
			owned_car_ids.append(id)
			selected_car_id = id
			save_data()
			return
	push_warning("PlayerCars: no price:0 car found in CAR_CATALOG to grant as a starter.")

func is_owned(car_id: String) -> bool:
	return owned_car_ids.has(car_id)

func get_car_data(car_id: String) -> Dictionary:
	return CAR_CATALOG.get(car_id, {})

func get_selected_car_id() -> String:
	return selected_car_id

func get_selected_car_data() -> Dictionary:
	return get_car_data(selected_car_id)

func buy_car(car_id: String) -> bool:
	if not CAR_CATALOG.has(car_id):
		return false
	if is_owned(car_id):
		return false

	var price: int = int(CAR_CATALOG[car_id].get("price", 0))
	if not Garage.spend_currency(price):
		return false

	owned_car_ids.append(car_id)
	car_purchased.emit(car_id)
	save_data()
	return true

func select_car(car_id: String) -> bool:
	if not is_owned(car_id):
		return false
	selected_car_id = car_id
	car_selected.emit(car_id)
	save_data()
	return true

func reset_all() -> void:
	owned_car_ids = []
	selected_car_id = ""
	car_colors = {}
	_grant_starter_car()

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("cars", "owned_car_ids", owned_car_ids)
	cfg.set_value("cars", "selected_car_id", selected_car_id)
	cfg.set_value("cars", "car_colors", car_colors)
	cfg.save(SAVE_PATH)

func load_data() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		return
	owned_car_ids = cfg.get_value("cars", "owned_car_ids", owned_car_ids)
	selected_car_id = cfg.get_value("cars", "selected_car_id", selected_car_id)
	var loaded_colors: Variant = cfg.get_value("cars", "car_colors", car_colors)
	if loaded_colors is Dictionary:
		car_colors = loaded_colors

# ---------------------------------------------------------------------------
# Paint (cosmetic). Colours are saved per car. The Showroom's Paint tab sets them; call
# PlayerCars.apply_paint(car_id, car_node) right after you spawn the real car so the race matches.
# ---------------------------------------------------------------------------

func has_paint_support(car_id: String) -> bool:
	var names: Array = get_car_data(car_id).get("paint_materials", [])
	return not names.is_empty()

func get_car_color(car_id: String) -> Variant:
	if car_colors.has(car_id):
		return Color.html(String(car_colors[car_id]))
	return null

func set_car_color(car_id: String, color: Color) -> void:
	car_colors[car_id] = color.to_html(false)
	car_color_changed.emit(car_id)
	save_data()

func clear_car_color(car_id: String) -> void:
	car_colors.erase(car_id)
	car_color_changed.emit(car_id)
	save_data()

## Recolours the paint materials of a car (or a preview copy of it). Does nothing for "Stock".
func apply_paint(car_id: String, root: Node) -> void:
	var color: Variant = get_car_color(car_id)
	var names: Array = get_car_data(car_id).get("paint_materials", [])
	if color == null or names.is_empty() or root == null:
		return
	_paint_node(root, names, color)

func _paint_node(node: Node, names: Array, color: Color) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat: BaseMaterial3D = mi.get_active_material(s) as BaseMaterial3D
				if mat == null or not names.has(mat.resource_name):
					continue
				var painted: BaseMaterial3D = mat.duplicate() as BaseMaterial3D
				painted.albedo_color = color
				mi.set_surface_override_material(s, painted)
	for child in node.get_children():
		_paint_node(child, names, color)
