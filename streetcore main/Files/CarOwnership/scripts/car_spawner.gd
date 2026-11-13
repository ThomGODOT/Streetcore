extends Marker3D
class_name CarSpawner

@export var camera_rig_path: NodePath
@export var countdown_overlay_path: NodePath
@export var tacho_path: NodePath
@export var recovery_path: NodePath
@export var hud_path: NodePath

@onready var race_mng = get_parent()

var spawned_car: SVD_BODY

func _ready() -> void:
	call_deferred("_spawn")

func _spawn() -> void:
	if spawned_car != null:
		return
		
	var car_id: String = PlayerCars.get_selected_car_id()
	var car_data: Dictionary = PlayerCars.get_car_data(car_id)
	if car_data.is_empty():
		push_error("CarSpawner: no car selected, or '%s' isn't in PlayerCars.CAR_CATALOG." % car_id)
		return
		
	var scene_path: String = car_data.get("scene_path", "")
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_error("CarSpawner: scene_path for '%s' is missing or invalid: %s" % [car_id, scene_path])
		return
		
	var packed: PackedScene = load(scene_path)
	var instance: Node = packed.instantiate()
	
	if not (instance is SVD_BODY):
		push_error("CarSpawner: '%s' scene root isn't an SVD_BODY." % car_id)
		instance.queue_free()
		return
		
	for child in instance.get_children():
		if child is CarUpgradeApplier:
			child.free()
		
	spawned_car = instance
	spawned_car.add_to_group("player_car")
	spawned_car.add_to_group("player")
	get_tree().current_scene.add_child(spawned_car)
	spawned_car.global_transform = global_transform
	
	var applier := CarUpgradeApplier.new()
	applier.name = "UpgradeApplier"
	applier.car_id = car_id
	spawned_car.add_child(applier)
	applier.capture_and_apply()
	
	var camera_rig := _get_node_as(camera_rig_path) as CameraRig
	if camera_rig != null:
		camera_rig.set_car(spawned_car)
		
	var countdown := _get_node_as(countdown_overlay_path)
	if countdown != null:
		countdown.begin(spawned_car)
		
	var tacho := _get_node_as(tacho_path)
	if tacho != null:
		tacho.set_car(spawned_car)

	var recovery := _get_node_as(recovery_path) as CarRecovery
	if recovery != null:
		recovery.set_car(spawned_car, global_transform)
		
	race_mng.set_car(spawned_car)

	# ... (your existing code inside _spawn() near the bottom)
	#var tacho = _get_node_as(tacho_path)
	#if tacho != null:
		#tacho.set_car(spawned_car)
	
	var hud_node := _get_node_as(hud_path) as HUD
	if hud_node != null:
		hud_node.set_car(spawned_car)
	
	#var recovery = _get_node_as(recovery_path) as CarRecovery
	if recovery != null:
		recovery.set_car(spawned_car, global_transform)
		
	race_mng.set_car(spawned_car)

func _get_node_as(path: NodePath) -> Node:
	if path.is_empty():
		return null
	var n := get_node_or_null(path)
	if n == null:
		push_warning("CarSpawner: node path '%s' does not exist." % path)
	return n
