extends Node
class_name DemoData

static func get_sample_cars() -> Array[CarData]:
	var cars: Array[CarData] = []

	var c1 := CarData.new()
	c1.car_id = "starter_hatch"
	c1.display_name = "Comet GT"
	c1.category = "Starter"
	c1.price = 0
	c1.accent_color = Color("4E7CFF")
	c1.stat_speed = 40; c1.stat_acceleration = 45; c1.stat_handling = 60
	cars.append(c1)

	var c2 := CarData.new()
	c2.car_id = "sport_coupe"
	c2.display_name = "Falcon RX"
	c2.category = "Sport"
	c2.price = 8500
	c2.accent_color = Color("36D399")
	c2.stat_speed = 65; c2.stat_acceleration = 68; c2.stat_handling = 62
	cars.append(c2)

	var c3 := CarData.new()
	c3.car_id = "muscle_v8"
	c3.display_name = "Warhawk 8"
	c3.category = "Muscle"
	c3.price = 16000
	c3.accent_color = Color("FFB020")
	c3.stat_speed = 78; c3.stat_acceleration = 72; c3.stat_handling = 45
	cars.append(c3)

	var c4 := CarData.new()
	c4.car_id = "super_x"
	c4.display_name = "Vantis X1"
	c4.category = "Super"
	c4.price = 32000
	c4.accent_color = Color("7B5CFA")
	c4.stat_speed = 95; c4.stat_acceleration = 90; c4.stat_handling = 80
	cars.append(c4)

	return cars

## Returns the full upgrade tree for a car: Category -> Array[UpgradePart] (tier 1..3)
static func get_sample_upgrades(_car_id: String) -> Dictionary:
	var tree := {}
	
	tree[UpgradePart.Category.ENGINE] = [
		_part("Stage 1 Engine", UpgradePart.Category.ENGINE, 1, 1200,
			"Reworked intake and ECU map.", "car",
			{"EN_DriveForce": 14.0, "EN_MaxRPM": 7200.0}),
		_part("Stage 2 Engine", UpgradePart.Category.ENGINE, 2, 3200,
			"Forged internals, higher redline.", "car",
			{"EN_DriveForce": 17.0, "EN_MaxRPM": 7600.0}),
		_part("Stage 3 Engine", UpgradePart.Category.ENGINE, 3, 6800,
			"Full built race engine.", "car",
			{"EN_DriveForce": 21.0, "EN_MaxRPM": 8200.0}),
	]

	tree[UpgradePart.Category.TURBO] = [
		_part("Turbo Kit", UpgradePart.Category.TURBO, 1, 1800,
			"Single-turbo conversion, mild spool lag.", "turbo",
			{"BOOST_max_psi": 8.0, "BOOST_spool_time": 0.9}),
		_part("Big Turbo", UpgradePart.Category.TURBO, 2, 4200,
			"Higher peak boost, more lag.", "turbo",
			{"BOOST_max_psi": 14.0, "BOOST_spool_time": 1.3}),
	]

	tree[UpgradePart.Category.SUSPENSION] = [
		_part("Sport Suspension", UpgradePart.Category.SUSPENSION, 1, 900,
			"Stiffer springs, sharper turn-in.", "wheels",
			{"SUS_spring_stiffness": 48.0, "SUS_dampening": 5.2}),
		_part("Race Suspension", UpgradePart.Category.SUSPENSION, 2, 2600,
			"Track-tuned coilovers.", "wheels",
			{"SUS_spring_stiffness": 58.0, "SUS_dampening": 6.0}),
	]

	tree[UpgradePart.Category.TIRES] = [
		_part("Grip Tires", UpgradePart.Category.TIRES, 1, 700,
			"Softer compound, more mechanical grip.", "wheels",
			{"TR_stiffness": 46.0, "TR_friction_multiplier": 1.15}),
		_part("Slick Tires", UpgradePart.Category.TIRES, 2, 2100,
			"Track slicks. Grippy but wear fast in the wet.", "wheels",
			{"TR_stiffness": 52.0, "TR_friction_multiplier": 1.3}),
	]

	tree[UpgradePart.Category.BRAKES] = [
		_part("Sport Brakes", UpgradePart.Category.BRAKES, 1, 650,
			"Bigger rotors, better bite.", "wheels",
			{"DT_BrakeTorque": 6.5}),
		_part("Race Brakes", UpgradePart.Category.BRAKES, 2, 1800,
			"Track-spec braking system.", "wheels",
			{"DT_BrakeTorque": 8.0}),
	]

	tree[UpgradePart.Category.GEARBOX] = [
		_part("Close Ratio Gearbox", UpgradePart.Category.GEARBOX, 1, 1500,
			"Tighter gear spacing for faster shifts.", "car",
			{"GB_FinalDriveRatio": 4.3}),
	]

	return tree

static func _part(name: String, cat: int, tier: int, cost: int, desc: String, target: String, mods: Dictionary) -> UpgradePart:
	var p := UpgradePart.new()
	p.part_name = name
	p.category = cat
	p.tier = tier
	p.cost = cost
	p.description = desc
	p.target = target
	p.stat_modifiers = mods
	return p
