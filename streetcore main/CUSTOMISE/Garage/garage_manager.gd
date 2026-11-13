extends Node

## Add this as an Autoload named "Garage" (Project Settings -> Autoload).
## Central source of truth for money, car ownership, and installed upgrades.

signal money_changed(new_amount: int)
signal car_purchased(car_id: String)
signal car_selected(car_id: String)
signal part_installed(car_id: String, part: UpgradePart)

@export var money: int = 5000:
	set(val):
		money = max(val, 0)
		money_changed.emit(money)

var owned_car_ids: Array[String] = []
var selected_car_id: String = ""

# car_id -> { UpgradePart.Category -> UpgradePart }
var installed_parts: Dictionary = {}

func is_owned(car_id: String) -> bool:
	return owned_car_ids.has(car_id)

func can_afford(cost: int) -> bool:
	return money >= cost

func buy_car(car: CarData) -> bool:
	if is_owned(car.car_id) or not can_afford(car.price):
		return false
	money -= car.price
	owned_car_ids.append(car.car_id)
	installed_parts[car.car_id] = {}
	car_purchased.emit(car.car_id)
	select_car(car.car_id)
	return true

func select_car(car_id: String) -> void:
	if not is_owned(car_id):
		return
	selected_car_id = car_id
	car_selected.emit(car_id)

func get_installed(car_id: String, category: int) -> UpgradePart:
	if not installed_parts.has(car_id):
		return null
	return installed_parts[car_id].get(category, null)

func current_tier(car_id: String, category: int) -> int:
	var p: UpgradePart = get_installed(car_id, category)
	return p.tier if p else 0

func buy_upgrade(car_id: String, part: UpgradePart) -> bool:
	if not can_afford(part.cost):
		return false
	if current_tier(car_id, part.category) >= part.tier:
		return false # already own this tier or better
	money -= part.cost
	if not installed_parts.has(car_id):
		installed_parts[car_id] = {}
	installed_parts[car_id][part.category] = part
	part_installed.emit(car_id, part)
	return true

## Call this once after a car scene is spawned/instantiated to push all
## purchased upgrades onto its live physics export vars.
func apply_upgrades(car_node: Node, car_id: String) -> void:
	if not installed_parts.has(car_id):
		return
	for category in installed_parts[car_id]:
		var part: UpgradePart = installed_parts[car_id][category]
		_apply_part(car_node, part)

func _apply_part(car_node: Node, part: UpgradePart) -> void:
	match part.target:
		"car":
			_set_all(car_node, part.stat_modifiers)
		"wheels":
			for child in car_node.get_children():
				if child is SVD_WHEEL:
					_set_all(child, part.stat_modifiers)
		"turbo":
			var turbo_node: Node = _find_turbo(car_node)
			if turbo_node:
				_set_all(turbo_node, part.stat_modifiers)
			else:
				push_warning("GarageManager: no node in group 'turbo' found under %s" % car_node.name)

func _set_all(target: Object, modifiers: Dictionary) -> void:
	for key in modifiers:
		target.set(key, modifiers[key])

func _find_turbo(car_node: Node) -> Node:
	for child in car_node.get_children():
		if child.is_in_group("turbo"):
			return child
	return null
