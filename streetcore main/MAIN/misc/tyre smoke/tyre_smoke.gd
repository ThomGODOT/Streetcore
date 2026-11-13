extends Node3D
class_name TyreSmoke
## Tyre smoke for SVD_WHEEL. Instance smoke.tscn as a child of the wheel's "hub" node.
## Reads everything from the wheel, nothing needs wiring up.

## Master switch for every tyre smoke in the game (hook this to a graphics setting).
static var global_enabled: bool = true

@export_group("Trigger (wheel OUTPUT_skidding units)")
## Watch the "wheel_<name>/skidding" debug value in a hard slide and tune these.
@export var skid_level1: float = 8.0
@export var skid_level2: float = 20.0
@export var skid_level3: float = 40.0

@export_group("Wheelspin side puffs")
## Positive longitudinal slip (wheel faster than the ground) above this shows side puffs.
@export var side_puff_slip: float = 0.35
@export var tyre_width: float = 0.22

@export_group("Motion")
## How much of the car's velocity the ground smoke inherits when it is emitted.
@export var inherit_velocity: float = 0.75

var wheel: SVD_WHEEL
var _level: int = 0
var _side_level: int = 0
var _spin_dir: int = 0

@onready var _ground: Node3D = $ground
@onready var _side_l: Node3D = $side_l
@onready var _side_r: Node3D = $side_r
@onready var _ground_emitters: Array = [$ground/lvl1, $ground/lvl2, $ground/lvl3]
@onready var _left_emitters: Array = [$side_l/lvl1, $side_l/lvl2, $side_l/lvl3]
@onready var _right_emitters: Array = [$side_r/lvl1, $side_r/lvl2, $side_r/lvl3]


func _ready() -> void:
	wheel = _find_wheel()
	if wheel == null:
		push_warning("TyreSmoke: no SVD_WHEEL found in the parent chain, disabling.")
		set_physics_process(false)
		return

	# Ground smoke lives in world space and is moved to the contact point each tick.
	_ground.top_level = true

	# Side puffs hug the bottom of the tyre wall on both sides.
	var r: float = wheel.WL_size * 0.5
	var pts := PackedVector3Array([Vector3(0.0, -r, 0.0)])
	for e in _left_emitters + _right_emitters:
		(e as CPUParticles3D).emission_points = pts
	_side_l.position.x = tyre_width * 0.5
	_side_r.position.x = -tyre_width * 0.5


func _physics_process(_delta: float) -> void:
	if not global_enabled or not wheel.STATE_grounded:
		_set_level(0)
		_set_side_level(0)
		return

	var skid: float = wheel.OUTPUT_skidding
	var level: int = 0
	if skid >= skid_level3:
		level = 3
	elif skid >= skid_level2:
		level = 2
	elif skid >= skid_level1:
		level = 1

	if level > 0:
		_ground.global_position = wheel.c_v.global_position
		_aim_ground_emitter(level)
	_set_level(level)

	var spinning: bool = level > 0 and wheel.OUTPUT_longitudinal_slip > side_puff_slip
	if spinning:
		var dir: int = 1 if wheel.spin > 0.0 else -1
		if dir != _spin_dir:
			_spin_dir = dir
			_apply_orbit(dir)
	_set_side_level(level if spinning else 0)


# Direction/speed only matter at the moment particles are born, so only the
# emitter that is about to be active gets updated.
func _aim_ground_emitter(level: int) -> void:
	var e: CPUParticles3D = _ground_emitters[level - 1]
	var vel: Vector3 = wheel.car.linear_velocity * inherit_velocity
	vel.y = 0.0
	var speed: float = vel.length()
	e.direction = vel / speed if speed > 0.1 else Vector3.UP
	e.initial_velocity_min = speed
	e.initial_velocity_max = speed


func _apply_orbit(dir: int) -> void:
	for e in _left_emitters + _right_emitters:
		var p := e as CPUParticles3D
		p.orbit_velocity_min = float(dir)
		p.orbit_velocity_max = float(dir)


# Only touch `emitting` when the level actually changes, never every frame.
func _set_level(new_level: int) -> void:
	if new_level == _level:
		return
	if _level > 0:
		(_ground_emitters[_level - 1] as CPUParticles3D).emitting = false
	if new_level > 0:
		(_ground_emitters[new_level - 1] as CPUParticles3D).emitting = true
	_level = new_level


func _set_side_level(new_level: int) -> void:
	if new_level == _side_level:
		return
	if _side_level > 0:
		(_left_emitters[_side_level - 1] as CPUParticles3D).emitting = false
		(_right_emitters[_side_level - 1] as CPUParticles3D).emitting = false
	if new_level > 0:
		(_left_emitters[new_level - 1] as CPUParticles3D).emitting = true
		(_right_emitters[new_level - 1] as CPUParticles3D).emitting = true
	_side_level = new_level


func _find_wheel() -> SVD_WHEEL:
	var n: Node = get_parent()
	while n != null:
		if n is SVD_WHEEL:
			return n
		n = n.get_parent()
	return null
