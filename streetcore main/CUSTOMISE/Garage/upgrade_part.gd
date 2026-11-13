extends Resource
class_name UpgradePart

## One purchasable upgrade tier. Make one .tres per tier
## (right click in FileSystem -> New Resource -> UpgradePart).

enum Category { ENGINE, TURBO, SUSPENSION, TIRES, BRAKES, GEARBOX }

@export var part_name: String = ""
@export var category: Category = Category.ENGINE
@export_range(1, 10) var tier: int = 1
@export var cost: int = 0
@export_multiline var description: String = ""

## Which node this part's stats get applied to:
## "car"    -> the SVD_BODY root (car.gd export vars)
## "wheels" -> every SVD_WHEEL child (wheel.gd export vars)
## "turbo"  -> a node in the "turbo" group under the car (your turbo script)
@export_enum("car", "wheels", "turbo") var target: String = "car"

## Absolute values to SET on the target's matching export vars.
## Keys must exactly match export var names, e.g.:
##   {"EN_DriveForce": 16.0, "EN_MaxRPM": 7800.0}
##   {"SUS_spring_stiffness": 48.0, "TR_stiffness": 44.0}
## Adjust the turbo keys to whatever your turbo script's export vars are named.
@export var stat_modifiers: Dictionary = {}

func category_name() -> String:
	return Category.keys()[category]
