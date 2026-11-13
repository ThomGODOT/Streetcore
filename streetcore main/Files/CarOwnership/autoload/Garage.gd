extends Node

signal currency_changed(new_amount: int)
signal upgrade_purchased(car_id: String, category: String, new_tier: int)

const SAVE_PATH := "user://garage_save.cfg"

var currency: int = 5000
var owned_tiers: Dictionary = {}

const CATALOG: Dictionary = {
	"engine": [
		{"name": "Stock", "cost": 0, "power_mult": 1.0, "rpm_mult": 1.0, "desc": "Factory engine"},
		{"name": "Stage 1", "cost": 2500, "power_mult": 1.15, "rpm_mult": 1.05, "desc": "Intake + exhaust"},
		{"name": "Stage 2", "cost": 6000, "power_mult": 1.35, "rpm_mult": 1.10, "desc": "ECU tune + turbo"},
		{"name": "Stage 3", "cost": 12000, "power_mult": 1.60, "rpm_mult": 1.15, "desc": "Built internals"},
	],
	"transmission": [
		{"name": "Stock", "cost": 0, "final_drive_mult": 1.0, "desc": "Factory gearing"},
		{"name": "Sport", "cost": 3000, "final_drive_mult": 0.94, "desc": "Shorter shifts"},
		{"name": "Race", "cost": 7000, "final_drive_mult": 0.88, "desc": "Higher top speed"},
		{"name": "Pro", "cost": 14000, "final_drive_mult": 0.82, "desc": "Track final drive"},
	],
	"tires": [
		{"name": "Stock", "cost": 0, "grip_mult": 1.0, "desc": "Factory tires"},
		{"name": "Sport", "cost": 2000, "grip_mult": 1.12, "desc": "Sport compound"},
		{"name": "Semi-Slick", "cost": 5000, "grip_mult": 1.25, "desc": "Track-day rubber"},
		{"name": "Slick", "cost": 10000, "grip_mult": 1.40, "desc": "Max grip, rain not included"},
	],
	"brakes": [
		{"name": "Stock", "cost": 0, "brake_mult": 1.0, "desc": "Factory brakes"},
		{"name": "Sport Pads", "cost": 1800, "brake_mult": 1.15, "desc": "Better bite"},
		{"name": "Big Brake Kit", "cost": 4500, "brake_mult": 1.30, "desc": "Bigger rotors + calipers"},
		{"name": "Race Brakes", "cost": 9000, "brake_mult": 1.50, "desc": "Track-spec stopping power"},
	],
	"weight": [
		{"name": "Stock", "cost": 0, "mass_mult": 1.0, "desc": "Factory weight"},
		{"name": "Lightweight Panels", "cost": 4000, "mass_mult": 0.95, "desc": "Aluminum panels"},
		{"name": "Carbon Parts", "cost": 9000, "mass_mult": 0.88, "desc": "Carbon hood/trunk/splitter"},
		{"name": "Full Strip-Out", "cost": 16000, "mass_mult": 0.80, "desc": "Interior + sound deadening removed"},
	],
	"turbo": [
		{"name": "Stock", "cost": 0, "enabled": false, "max_psi": 0.0, "power_per_psi": 0.0, "spool_rate": 0.0, "bleed_rate": 4.0, "desc": "Naturally aspirated"},
		{"name": "Turbo Kit", "cost": 6000, "enabled": true, "max_psi": 10.0, "power_per_psi": 0.025, "spool_rate": 1.5, "bleed_rate": 4.0, "desc": "Basic bolt-on turbo"},
		{"name": "Bigger Turbo", "cost": 12000, "enabled": true, "max_psi": 15.0, "power_per_psi": 0.03, "spool_rate": 2.0, "bleed_rate": 4.5, "desc": "More boost, more lag"},
		{"name": "Race Turbo", "cost": 20000, "enabled": true, "max_psi": 20.0, "power_per_psi": 0.035, "spool_rate": 2.5, "bleed_rate": 5.0, "desc": "Track-spec forced induction"},
	],
}

func _ready() -> void:
	load_save()

func _tiers_for(car_id: String) -> Dictionary:
	if not owned_tiers.has(car_id):
		owned_tiers[car_id] = {}
	return owned_tiers[car_id]

func get_multiplier(car_id: String, category: String, key: String) -> float:
	var tier: Dictionary = get_tier_data(car_id, category)
	return tier.get(key, 1.0)


func get_owned_tier_index(car_id: String, category: String) -> int:
	return _tiers_for(car_id).get(category, 0)

func get_tier_data(car_id: String, category: String) -> Dictionary:
	if not CATALOG.has(category):
		return {}
	var idx: int = get_owned_tier_index(car_id, category)
	var tiers: Array = CATALOG[category]
	idx = clampi(idx, 0, tiers.size() - 1)
	return tiers[idx]

func get_next_tier_data(car_id: String, category: String) -> Variant:
	if not CATALOG.has(category):
		return null
	var idx: int = get_owned_tier_index(car_id, category)
	var tiers: Array = CATALOG[category]
	if idx + 1 >= tiers.size():
		return null
	return tiers[idx + 1]

func is_maxed(car_id: String, category: String) -> bool:
	return get_next_tier_data(car_id, category) == null

func can_afford_next(car_id: String, category: String) -> bool:
	var next: Variant = get_next_tier_data(car_id, category)
	if next == null:
		return false
	return currency >= int(next["cost"])

func purchase_next(car_id: String, category: String) -> bool:
	var next: Variant = get_next_tier_data(car_id, category)
	if next == null:
		return false
	var cost: int = int(next["cost"])
	if currency < cost:
		return false

	currency -= cost
	var tiers: Dictionary = _tiers_for(car_id)
	tiers[category] = get_owned_tier_index(car_id, category) + 1

	currency_changed.emit(currency)
	upgrade_purchased.emit(car_id, category, tiers[category])
	save_game()
	return true

func add_currency(amount: int) -> void:
	currency += amount
	currency_changed.emit(currency)
	save_game()

func spend_currency(amount: int) -> bool:
	if currency < amount:
		return false
	currency -= amount
	currency_changed.emit(currency)
	save_game()
	return true

func reset_upgrades_for_car(car_id: String) -> void:
	owned_tiers[car_id] = {}
	upgrade_purchased.emit(car_id, "all", 0)
	save_game()

func reset_all() -> void:
	currency = 5000
	owned_tiers = {}
	save_game()
	currency_changed.emit(currency)

func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("garage", "currency", currency)
	cfg.set_value("garage", "owned_tiers", owned_tiers)
	cfg.save(SAVE_PATH)

func load_save() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load(SAVE_PATH)
	if err != OK:
		return
	currency = cfg.get_value("garage", "currency", currency)
	var loaded: Variant = cfg.get_value("garage", "owned_tiers", owned_tiers)
	if loaded is Dictionary:
		var looks_old_format: bool = false
		for v in loaded.values():
			if not (v is Dictionary):
				looks_old_format = true
				break
		if looks_old_format:
			owned_tiers = {}
			if PlayerCars and not PlayerCars.get_selected_car_id().is_empty():
				owned_tiers[PlayerCars.get_selected_car_id()] = loaded
		else:
			owned_tiers = loaded
