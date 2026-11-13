extends Node3D

@export var wheel_nodes : Array[NodePath] = []
@export var compress_threshold : float = 0.82
@export var bump_threshold : float = 0.70
@export var spark_speed_min_kmh : float = 20.0

@onready var particles : GPUParticles3D = $GPUParticles3D

var _wheels : Array = []
var _car : RigidBody3D = null

# ─────────────────────────────────────────────
func _ready() -> void:
	_car = get_parent() as RigidBody3D
	for path in wheel_nodes:
		var w := get_node_or_null(path)
		if w: _wheels.append(w)

	if _wheels.is_empty() and is_instance_valid(_car):
		for child in _car.get_children():
			if "compress" in child and "ground_bump" in child:
				_wheels.append(child)

	particles.emitting = false
	particles.one_shot  = true

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_car): return

	var spd_kmh : float = abs(_car.velocity.z) * 3.6
	if spd_kmh < spark_speed_min_kmh:
		particles.emitting = false
		return

	var should_spark := false

	for wheel in _wheels:
		if not is_instance_valid(wheel): continue
		
		var comp : float = wheel.get("compress") if "compress" in wheel else 0.0
		
		var max_comp : float = wheel.get("S_MaxCompression") if "S_MaxCompression" in wheel else 0.5
		var comp_norm : float = clamp(comp / max_comp, 0.0, 1.0) if max_comp > 0 else 0.0
		
		var bump : float = wheel.get("ground_bump") if "ground_bump" in wheel else 0.0

		if comp_norm >= compress_threshold or bump >= bump_threshold:
			should_spark = true
			break

	if should_spark and not particles.emitting:
		particles.restart()
		particles.emitting = true
	elif not should_spark:
		particles.emitting = false
