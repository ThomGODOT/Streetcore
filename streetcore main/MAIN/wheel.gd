extends RayCast3D
class_name SVD_WHEEL

@export var Camber: float: set = XCamber
func XCamber(val):
	Camber = val
	if is_node_ready() and has_node("hub"):
		if position.x > 0:
			$hub.rotation_degrees.z = -val
		else:
			$hub.rotation_degrees.z = val

@export var SUS_spring_stiffness: float = 40
@export var SUS_dampening: float = 4.5
@export var SUS_rest_length: float = 0.3

@export var SUS_tyre_stiffness: float
@export var SUS_tyre_damp: float
@export var SUS_tyre_height: float = 0.1

@export var WL_size: float = 0.55
@export var WL_weight: float = 1.0

@export var TR_Tire_Model: Resource: set = xtr_mdl
func xtr_mdl(val: SVD_TMODEL):
	TR_Tire_Model = val
	if val == null:
		return
	TR_MDL_peak_y = val.TR_MDL_peak_y
	TR_MDL_peak_x = val.TR_MDL_peak_x
	TR_MDL_aspect_ratio = val.TR_MDL_aspect_ratio
	TR_MDL_shape_x = val.TR_MDL_shape_x
	TR_MDL_shape_y = val.TR_MDL_shape_y
	TR_MDL_linear = val.TR_MDL_linear
	TR_MDL_friction = val.TR_MDL_friction

@export var TR_stiffness: float = 40
@export var TR_deform_factor: float = 4
@export var TR_deform_threshold: float = 1
@export var TR_spin_resistence_rate: float = 20
@export var TR_friction_multiplier: float = 0.98
@export var TR_height: float = 0.1
@export var TR_soft_tyre: bool
@export var TR_elasticity: float = 2500
@export var TR_dampening: float = 25

@export var Signals_ABS: bool
@export var Signals_ABS_Sensitivity: float = 2
@export var Signals_TCS: bool
@export_range(0.0, 0.5) var ABS_target_slip: float = 0.14
@export_range(0.0, 1.0) var ABS_strength: float = 0.68
@export_range(0.0, 1.0) var ABS_min_factor: float = 0.18
@export_range(0.0, 1.0) var ABS_recovery: float = 0.40
@export_range(0.0, 0.5) var TCS_target_slip: float = 0.10
@export_range(0.0, 1.0) var TCS_strength: float = 0.58
@export_range(0.0, 1.0) var TCS_min_factor: float = 0.28
@export_range(0.0, 1.0) var TCS_recovery: float = 0.28
@export var ASSIST_min_speed: float = 1.5
@export var TYRE_ambient_temperature: float = 20.0
@export var TYRE_heat_rate: float = 1.0
@export var TYRE_cooling_rate: float = 0.12
@export_range(0.0, 1.0) var TYRE_max_wear_grip_loss: float = 0.35
@export var TYRE_wear_rate: float = 0.000003

@export_group("Tyre Telemetry - Visual Wear")
@export var TYRE_VISUAL_WearEnabled: bool = true

@export var AN_tyre_meshes: Array
@export_range(0.0, 0.2, 0.005) var TYRE_VISUAL_MaxRadiusShrink: float = 0.05
@export_range(0.0, 0.2, 0.005) var TYRE_VISUAL_MaxWidthShrink: float = 0.02
@export var TYRE_VISUAL_WornTint: Color = Color(0.65, 0.6, 0.55, 1.0)
@export_range(0.0, 1.0, 0.01) var TYRE_VISUAL_CriticalWear: float = 0.85
@export var TYRE_VISUAL_CriticalTint: Color = Color(0.85, 0.25, 0.15, 1.0)
@export_range(0.0, 1.0, 0.01) var TYRE_VISUAL_MinRoughness: float = 0.35

var a_t_m: Array
var _wear_mats: Array

@export_group("Brake Temperature / Disc Glow")
@export var BRAKE_temp_enabled: bool = true
## Degrees C gained per second per (brake fraction x wheel rim speed in m/s).
@export var BRAKE_heat_rate: float = 7.0
## Base cooling per second (standing still).
@export var BRAKE_cooling_rate: float = 0.12
## Extra cooling per second per m/s of wheel rim speed (airflow).
@export var BRAKE_airflow_cooling: float = 0.004
@export var BRAKE_glow_start_temp: float = 350.0
@export var BRAKE_glow_full_temp: float = 800.0
## Creates a glowing disc behind the rim that shows through the spokes. No model changes needed.
@export var BRAKE_GLOW_Enabled: bool = true
@export_range(0.2, 0.95, 0.01) var BRAKE_GLOW_radius_ratio: float = 0.62
## Distance the disc sits inboard of the wheel centre (metres, along the axle).
@export var BRAKE_GLOW_inset: float = 0.06
@export var BRAKE_GLOW_ColdColor: Color = Color(0.9, 0.12, 0.02)
@export var BRAKE_GLOW_HotColor: Color = Color(1.0, 0.75, 0.30)

var BRAKE_temperature: float = 20.0
var BRAKE_glow: float = 0.0
var _brake_glow_mesh: MeshInstance3D
var _brake_glow_mat: StandardMaterial3D

# Surface under this wheel, for dust / effects. Set a StaticBody3D's group to "surface_dirt",
# "surface_gravel", "surface_sand" or "surface_grass" (or give it a meta "surface") to tag it.
var STATE_surface: StringName = &"asphalt"
var _surface_collider_id: int = 0

@export_group("")

var TR_MDL_peak_y: float = 1
var TR_MDL_peak_x: float = 1
var TR_MDL_aspect_ratio: float = 1
var TR_MDL_shape_x: float = 1
var TR_MDL_shape_y: float = 1
var TR_MDL_linear: float = 1
var TR_MDL_friction: float = 1

@export var DT_influence: float = 1
@export var DT_BrakeTorque: float = 4.7
@export var DT_HandbrakeBias: float = 0
@export var DT_BrakeBias: float = 1
@export var curb_step_behaviour = 1 # (int, "Bump", "Absorb")

@export var AN_spinning_meshes: Array # (Array, NodePath)
@export var AN_fixed_meshes: Array # (Array, NodePath)
#export(Array, NodePath) var AN_steering_meshes: Array
var a_s_m: Array
var a_f_m: Array
#var a_s2_m: Array

@onready var car: RigidBody3D = get_parent()

var spin: float = 0
var total_w_weight: float
var prev_compressed: float
var predict_prev_compressed: float

var HUB_pos: float
var HUB_velocity: float
var HUB_thrust: float
var HUB_inertia_thrust: float
var HUB_inertia: float
var HUB_past_pos: float
@export var HUB_max_travel: float = 0.3
@export var HUB_min_travel: float = -10.1
@export var HUB_spring_rest: float = 0.45
@onready var AN_hub: Marker3D = $hub
@onready var AN_spin: Marker3D = $hub/spin
@onready var AN_steer: Marker3D = $hub/steer
@onready var AN_fixed: Marker3D = $hub/fixed

var TYRE_deflated: float
var TYRE_vertical_v: float
var TYRE_past_deflated: float
@export var TYRE_elasticity: float = 50.0
@export var TYRE_damp: float = 50.0
@export var WHEEL_weight: float = 14.0

var STATE_grounded: bool
var STATE_arm_limited: bool
var STATE_arm_limited2: bool
var STATE_brake_locked: bool
var MEASURE_aligning: float
var MEASURE_travelled: float
var MEASURE_travelled_awd: float

var dt_overdrive: float
var dt_torque: float
var dt_substantialtorque: float
var dt_braking: float

const newton: float = 0.0169946645619466

@onready var c_v: Marker3D = $c_v
@onready var p_p: MeshInstance3D = $c_v/patch_pos

var impulse: Array = [Vector3(),Vector3()]
var predict_impulse: Array = [Vector3(),Vector3()]

var patch_pos: Vector3

var OUTPUT_skidding: float
var OUTPUT_stressing: float
var OUTPUT_grip: float
var OUTPUT_compressed: float
var OUTPUT_longitudinal_slip: float
var OUTPUT_lateral_slip: float
var OUTPUT_combined_slip: float
var OUTPUT_abs_factor: float = 1.0
var OUTPUT_tcs_factor: float = 1.0
var OUTPUT_abs_active: bool
var OUTPUT_tcs_active: bool
var TYRE_temperature: float = 20.0
var TYRE_wear: float
var past_global_axle_pos: Vector3
var predicted_s_force: float

@export var DIFF_lock_to: NodePath
@export var DIFF_Locking_Preload: float
@export_range(0,1) var DIFF_Locking_Power: float
@export_range(0,1) var DIFF_Locking_Coast: float
@export var DIFF_Viscousity: float = 2.0

var DIFF_RuntimeLockingTorque: float = 0.0
var DIFF_RuntimeCentralLockTorque: float = 0.0
var df_lockto: SVD_WHEEL

@export_group("Anti-Roll (Sway) Bar")
## Wheel on the other side of the same axle (front-left <-> front-right, rear-left <-> rear-right).
## Set it on BOTH wheels of the axle. Empty = no sway bar on this wheel.
@export var AR_swaybar_link: NodePath
## Same units as SUS_spring_stiffness. Start around 20-60 % of it. 0 = off.
## A stiffer front bar adds understeer, a stiffer rear bar adds oversteer.
@export var AR_swaybar_stiffness: float = 0.0
## Same units as SUS_dampening. 0 = off.
@export var AR_swaybar_dampening: float = 0.0
@export_group("")
var rtAR_swaybar_link: SVD_WHEEL
var AR_hub_difference: float = 0.0
var AR_hub_difference_past: float = 0.0

@export_group("Surface Grip")
## Master switch. Off = every surface behaves like asphalt (the old behaviour).
@export var SURF_enabled: bool = true
## Grip multiplier per surface (1.0 = full tyre grip). Ground without a surface tag counts as asphalt.
## Tag a StaticBody3D with the group "surface_dirt" / "surface_grass" / "surface_sand" (or meta "surface").
@export_range(0.1, 1.5, 0.01) var SURF_grip_asphalt: float = 1.0
@export_range(0.1, 1.5, 0.01) var SURF_grip_dirt: float = 0.78
@export_range(0.1, 1.5, 0.01) var SURF_grip_grass: float = 0.62
@export_range(0.1, 1.5, 0.01) var SURF_grip_sand: float = 0.55
## Extra rolling resistance as a fraction of the wheel load (0.06 = about 0.06 g of slowdown per wheel).
@export_range(0.0, 0.5, 0.005) var SURF_roll_asphalt: float = 0.0
@export_range(0.0, 0.5, 0.005) var SURF_roll_dirt: float = 0.03
@export_range(0.0, 0.5, 0.005) var SURF_roll_grass: float = 0.06
@export_range(0.0, 0.5, 0.005) var SURF_roll_sand: float = 0.14
## How fast grip and resistance blend when the surface changes (higher = snappier).
@export_range(1.0, 30.0, 0.5) var SURF_blend_rate: float = 8.0
@export_group("")
var _surf_grip: float = 1.0
var _surf_roll: float = 0.0

@export_group("Bump Stop")
## Progressive extra stiffness at the end of suspension travel, so hard landings and big bumps
## don't slam the car into the ground. Off = the old behaviour.
@export var BUMP_enabled: bool = true
## Where it starts, as a fraction of SUS_rest_length of compression (0.8 = the last 20 % of travel).
@export_range(0.3, 0.98, 0.01) var BUMP_start: float = 0.8
## Extra force at full travel, as a multiple of the normal spring force there. Higher = harder stop.
@export_range(0.0, 10.0, 0.1) var BUMP_strength: float = 2.0
@export_group("")
## 0..1 while the bump stop is working (1 = at or beyond full travel). Handy for sound or effects.
var OUTPUT_bump_stop: float = 0.0

@export_group("Multi-Ray Contact")
## Off = the single ray your wheel always used. On = extra rays fan out across the front and back of the tyre,
## so curb edges, steps and bumps are felt before the centre ray reaches them (smoother over kerbs).
## Costs (Multi-Ray Count - 1) extra raycasts per wheel every physics tick: keep it off on weak phones.
@export var MR_enabled: bool = false
## Total rays per wheel, including the centre one. 5 is a good start.
@export_range(3, 9, 1) var MR_count: int = 5
## How far the outer rays reach around the tyre, in degrees from straight down.
@export_range(10.0, 80.0, 1.0) var MR_sweep_angle: float = 45.0
@export_group("Alignment")
## Static toe in degrees. Positive = toe-in (the fronts of the two wheels point toward each other).
## Changes the direction the tyre pushes, so it affects straight-line stability and turn-in, and tilts the wheel mesh.
## Typical values are small, 0.1 to 0.5.
@export_range(-10.0, 10.0, 0.05) var Toe: float = 0.0: set = XToe
@export_group("")
## Angle in degrees of the ray that currently decides the contact (0 = the centre ray). For tuning.
var OUTPUT_contact_ray_angle: float = 0.0
var _toe_rad: float = 0.0
var _mr_rays: Array[RayCast3D] = []
var _mr_angles: PackedFloat32Array = PackedFloat32Array()
var _mr_signature: int = -1
var _hit_grounded: bool = false
var _hit_normal: Vector3 = Vector3.UP
var _hit_point: Vector3 = Vector3.ZERO
var _hit_collider: Object = null

func _ready():
	HUB_pos = SUS_rest_length
	HUB_past_pos = SUS_rest_length
	predict_prev_compressed = 0.0
	prev_compressed = 0.0

	if DIFF_lock_to != NodePath():
		df_lockto = get_node_or_null(DIFF_lock_to) as SVD_WHEEL
	else:
		df_lockto = null
	if AR_swaybar_link != NodePath():
		rtAR_swaybar_link = get_node_or_null(AR_swaybar_link) as SVD_WHEEL
	else:
		rtAR_swaybar_link = null
	AR_hub_difference = 0.0
	AR_hub_difference_past = 0.0
	_surf_grip = SURF_grip_asphalt if SURF_enabled else 1.0
	_surf_roll = SURF_roll_asphalt if SURF_enabled else 0.0
	_update_toe()
	TYRE_temperature = TYRE_ambient_temperature
	for i in AN_spinning_meshes:
		a_s_m.append(get_node(i))
	for i in AN_fixed_meshes:
		a_f_m.append(get_node(i))
	for i in AN_tyre_meshes:
		a_t_m.append(get_node(i))
#	for i in AN_steering_meshes:
#		a_s2_m.append(get_node(i))

	for i in a_s_m:
		remove_child(i)
		AN_spin.add_child(i)

	for i in a_f_m:
		remove_child(i)
		AN_fixed.add_child(i)

	if a_t_m.is_empty():
		a_t_m = a_s_m
	_setup_tyre_wear_materials()
	_setup_brake_glow()
	BRAKE_temperature = TYRE_ambient_temperature

func _setup_tyre_wear_materials() -> void:
	for node in a_t_m:
		var mesh_inst := node as MeshInstance3D
		if mesh_inst == null or mesh_inst.mesh == null:
			continue
		for surf in range(mesh_inst.mesh.get_surface_count()):
			var src_mat: Material = mesh_inst.get_active_material(surf)
			if src_mat == null or not (src_mat is BaseMaterial3D):
				continue # custom/shader materials aren't auto-tinted; scale-shrink still applies
			var mat: BaseMaterial3D = src_mat.duplicate()
			mesh_inst.set_surface_override_material(surf, mat)
			_wear_mats.append({
				"material": mat,
				"base_albedo": mat.albedo_color,
				"base_roughness": mat.roughness,
			})

func _update_tyre_visual_wear() -> void:
	if not TYRE_VISUAL_WearEnabled or a_t_m.is_empty():
		return

	# AN_spin rotates around local X (see rotate_x below), so X is the tyre's
	# width and the Y/Z plane is its rolling radius.
	var radial_scale: float = 1.0 - TYRE_wear * TYRE_VISUAL_MaxRadiusShrink
	var width_scale: float = 1.0 - TYRE_wear * TYRE_VISUAL_MaxWidthShrink
	for node in a_t_m:
		node.scale = Vector3(width_scale, radial_scale, radial_scale)

	if _wear_mats.is_empty():
		return

	var wear_t: float = clamp(TYRE_wear / max(TYRE_VISUAL_CriticalWear, 0.01), 0.0, 1.0)
	var tint: Color = Color.WHITE.lerp(TYRE_VISUAL_WornTint, wear_t)
	if TYRE_wear > TYRE_VISUAL_CriticalWear:
		var crit_t: float = (TYRE_wear - TYRE_VISUAL_CriticalWear) / max(1.0 - TYRE_VISUAL_CriticalWear, 0.001)
		tint = tint.lerp(TYRE_VISUAL_CriticalTint, crit_t)

	for entry in _wear_mats:
		var mat: BaseMaterial3D = entry["material"]
		mat.albedo_color = entry["base_albedo"] * tint
		mat.roughness = lerp(entry["base_roughness"], TYRE_VISUAL_MinRoughness, TYRE_wear)

var tyre_density: float = 100.0
var tyre_elasticity: float = 30.0
var tyre_damp: float = 60.0
var tyre_v_velocity: float
var tyre_height: float = 0.5

var psdb: PhysicsDirectBodyState3D

func _update_tire_assists(delta: float) -> void:
	var speed_ok = abs(OUTPUT_longitudinal_slip) > 0.01 or abs(OUTPUT_lateral_slip) > 0.01
	var slip_amount = abs(OUTPUT_longitudinal_slip)
	var braking_active := dt_braking > 0.01
	var braking_slip = slip_amount if braking_active else 0.0
	var drive_slip = slip_amount if not braking_active and abs(dt_torque) > 0.01 else 0.0

	if Signals_ABS and speed_ok and braking_active:
		if braking_slip > ABS_target_slip and abs(OUTPUT_longitudinal_slip) > 0.01:
			var error = clamp((braking_slip - ABS_target_slip) / max(ABS_target_slip, 0.01), 0.0, 1.0)
			OUTPUT_abs_factor = max(ABS_min_factor, OUTPUT_abs_factor - error * ABS_strength * delta * 60.0)
			OUTPUT_abs_active = true
		else:
			OUTPUT_abs_factor = min(1.0, OUTPUT_abs_factor + ABS_recovery * delta * 60.0)
			OUTPUT_abs_active = false
	else:
		OUTPUT_abs_factor = min(1.0, OUTPUT_abs_factor + ABS_recovery * delta * 60.0)
		OUTPUT_abs_active = false

	if Signals_TCS and speed_ok:
		if drive_slip > TCS_target_slip:
			var error = clamp((drive_slip - TCS_target_slip) / max(TCS_target_slip, 0.01), 0.0, 1.0)
			OUTPUT_tcs_factor = max(TCS_min_factor, OUTPUT_tcs_factor - error * TCS_strength * delta * 60.0)
			OUTPUT_tcs_active = true
		else:
			OUTPUT_tcs_factor = min(1.0, OUTPUT_tcs_factor + TCS_recovery * delta * 60.0)
			OUTPUT_tcs_active = false
	else:
		OUTPUT_tcs_factor = min(1.0, OUTPUT_tcs_factor + TCS_recovery * delta * 60.0)
		OUTPUT_tcs_active = false

	# Tire heat/wear are deliberately slow processes; they never change grip abruptly.
	var stress = clamp(OUTPUT_skidding * 0.002 + OUTPUT_stressing * 0.0005, 0.0, 4.0)
	TYRE_temperature += (stress * TYRE_heat_rate - (TYRE_temperature - TYRE_ambient_temperature) * TYRE_cooling_rate) * delta
	TYRE_temperature = max(TYRE_ambient_temperature, TYRE_temperature)
	TYRE_wear = clamp(TYRE_wear + stress * TYRE_wear_rate * delta, 0.0, 1.0)
	_update_tyre_visual_wear()
	_update_brake_temperature(delta)
	_update_surface()

func _update_brake_temperature(delta: float) -> void:
	if not BRAKE_temp_enabled:
		return
	var brake_fraction: float = clamp(dt_braking / max(DT_BrakeTorque, 0.01), 0.0, 1.5)
	# spin rotates the mesh at spin*2 rad/s (see rotate_x in _physics_process); rim speed = omega * radius.
	var rim_speed: float = abs(spin) * 2.0 * WL_size * 0.5
	var cooling: float = BRAKE_cooling_rate + rim_speed * BRAKE_airflow_cooling
	BRAKE_temperature += (brake_fraction * rim_speed * BRAKE_heat_rate - (BRAKE_temperature - TYRE_ambient_temperature) * cooling) * delta
	BRAKE_temperature = max(TYRE_ambient_temperature, BRAKE_temperature)
	BRAKE_glow = clamp(inverse_lerp(BRAKE_glow_start_temp, BRAKE_glow_full_temp, BRAKE_temperature), 0.0, 1.0)
	_update_brake_glow_visual()

func _setup_brake_glow() -> void:
	if not BRAKE_GLOW_Enabled:
		return
	var disc := CylinderMesh.new()
	var radius: float = WL_size * 0.5 * BRAKE_GLOW_radius_ratio
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.012
	disc.radial_segments = 24
	disc.rings = 1
	_brake_glow_mat = StandardMaterial3D.new()
	_brake_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brake_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brake_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_brake_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_brake_glow_mat.albedo_color = Color(BRAKE_GLOW_ColdColor, 0.0)
	disc.material = _brake_glow_mat
	_brake_glow_mesh = MeshInstance3D.new()
	_brake_glow_mesh.mesh = disc
	_brake_glow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A cylinder's axis is local Y; the wheel axle is local X, so lay it on its side.
	_brake_glow_mesh.rotation_degrees = Vector3(0, 0, 90)
	# Inboard = toward the middle of the car. Left wheels (x < 0) sit at -x, so inboard is +x.
	var inboard: float = -sign(position.x)
	_brake_glow_mesh.position = Vector3(inboard * BRAKE_GLOW_inset, 0, 0)
	_brake_glow_mesh.visible = false
	AN_fixed.add_child(_brake_glow_mesh)

func _update_brake_glow_visual() -> void:
	if _brake_glow_mesh == null:
		return
	var glowing: bool = BRAKE_glow > 0.02
	if _brake_glow_mesh.visible != glowing:
		_brake_glow_mesh.visible = glowing
	if not glowing:
		return
	var c: Color = BRAKE_GLOW_ColdColor.lerp(BRAKE_GLOW_HotColor, BRAKE_glow)
	c.a = BRAKE_glow * 0.9
	_brake_glow_mat.albedo_color = c

func _update_surface() -> void:
	if not STATE_grounded:
		return
	var col: Object = _hit_collider
	if col == null or not is_instance_valid(col):
		return
	var id: int = col.get_instance_id()
	if id == _surface_collider_id:
		return
	_surface_collider_id = id
	STATE_surface = &"asphalt"
	if col.has_meta("surface"):
		STATE_surface = StringName(str(col.get_meta("surface")))
		return
	if col is Node:
		for g: StringName in (col as Node).get_groups():
			var gs: String = String(g)
			if gs.begins_with("surface_"):
				STATE_surface = StringName(gs.substr(8))
				return

func XToe(val: float) -> void:
	Toe = val
	_update_toe()

func _update_toe() -> void:
	# Positive toe = toe-in: right-hand wheels (x > 0) yaw one way, left-hand wheels the other.
	var side_sign: float = -1.0 if position.x > 0.0 else 1.0
	_toe_rad = deg_to_rad(Toe*side_sign)
	if is_node_ready() and has_node("hub"):
		$hub.rotation_degrees.y = rad_to_deg(_toe_rad)

func _clear_multi_rays() -> void:
	for ray in _mr_rays:
		if is_instance_valid(ray):
			ray.queue_free()
	_mr_rays.clear()
	_mr_angles.clear()
	_mr_signature = -1

func _build_multi_rays() -> void:
	_clear_multi_rays()
	var n: int = maxi(MR_count, 3)
	var step: float = 2.0*MR_sweep_angle/float(n - 1)
	for k in range(n):
		var ang: float = -MR_sweep_angle + step*float(k)
		if absf(ang) < 0.5:
			continue # the centre ray is the wheel's own ray
		var ray := RayCast3D.new()
		ray.enabled = false # we update these by hand, once per physics tick
		ray.exclude_parent = false
		ray.collision_mask = collision_mask
		ray.collide_with_areas = collide_with_areas
		ray.collide_with_bodies = collide_with_bodies
		ray.hit_from_inside = hit_from_inside
		add_child(ray, false, Node.INTERNAL_MODE_BACK)
		ray.add_exception(car)
		_mr_rays.append(ray)
		_mr_angles.append(deg_to_rad(ang))
	_mr_signature = n*1000 + int(MR_sweep_angle)

## Finds where the tyre touches the ground this tick. With multi-ray off this is exactly the old single ray.
## With it on, every ray is turned into "how high would the wheel have to sit to touch this point";
## the highest ground wins, and its surface normal is used (so a curb face pushes the car up and over).
func _update_contact() -> void:
	if MR_enabled:
		if _mr_rays.is_empty() or _mr_signature != MR_count*1000 + int(MR_sweep_angle):
			_build_multi_rays()
	elif not _mr_rays.is_empty():
		_clear_multi_rays()

	OUTPUT_contact_ray_angle = 0.0
	_hit_grounded = is_colliding()
	var best_drop: float = INF
	if _hit_grounded:
		_hit_normal = get_collision_normal()
		_hit_point = get_collision_point()
		_hit_collider = get_collider()
		best_drop = global_position.distance_to(_hit_point)
	if _mr_rays.is_empty():
		return

	var radius: float = WL_size*0.5
	var reach: float = SUS_rest_length + radius
	var down_basis: Basis = global_transform.basis.orthonormalized()
	for i in range(_mr_rays.size()):
		var ray: RayCast3D = _mr_rays[i]
		var a: float = _mr_angles[i]
		var cos_a: float = maxf(cos(a), 0.2)
		ray.target_position = Vector3(0.0, -cos_a, sin(a))*(reach/cos_a)
		ray.force_raycast_update()
		if not ray.is_colliding():
			continue
		var lp: Vector3 = to_local(ray.get_collision_point())
		var z_off: float = lp.z
		if absf(z_off) >= radius*0.98:
			continue # too far in front of / behind the axle for the tyre to touch it
		var drop: float = -lp.y
		var eff: float = drop - sqrt(radius*radius - z_off*z_off) + radius
		if eff < best_drop and eff <= reach:
			best_drop = eff
			_hit_grounded = true
			_hit_normal = ray.get_collision_normal()
			_hit_point = global_position + down_basis*Vector3(0.0, -eff, 0.0)
			_hit_collider = ray.get_collider()
			OUTPUT_contact_ray_angle = rad_to_deg(a)

func _surface_grip_target() -> float:
	match STATE_surface:
		&"dirt":
			return SURF_grip_dirt
		&"grass":
			return SURF_grip_grass
		&"sand":
			return SURF_grip_sand
	return SURF_grip_asphalt

func _surface_roll_target() -> float:
	match STATE_surface:
		&"dirt":
			return SURF_roll_dirt
		&"grass":
			return SURF_roll_grass
		&"sand":
			return SURF_roll_sand
	return SURF_roll_asphalt

func _physics_process(delta):
	if not car.PSDB:
		return
	psdb = car.PSDB
	_update_tire_assists(delta)
	MEASURE_aligning = 0
	$c_v.visible = car.DB_forces_visible
		
	var hz_scale: float = delta*60.0
	spin += dt_torque/(dt_overdrive +1.0)
	spin += dt_substantialtorque
	MEASURE_aligning += dt_substantialtorque
	if dt_braking>0:
		spin -= spin/max(abs(spin)/(dt_braking/(dt_overdrive +1.0)),1)
		MEASURE_aligning -= spin/max(abs(spin)/(dt_braking/(dt_overdrive +1.0)),1)
		
	var thing: float = 1.0/(dt_overdrive +1.0)
	
	var real_wheelsize: float = WL_size/2.0
	
	target_position.y = -(SUS_rest_length + WL_size*0.5)
	
	var velocity: Vector3 = car.PSDB.get_velocity_at_local_position(global_position - car.global_position)
	var local_velocity: Vector3 = velocity*global_transform.basis.orthonormalized()
	
	total_w_weight = WL_weight*1.0
	
	var c_normal: Vector3
	var c_point: Vector3 = global_position +global_transform.basis.orthonormalized() * target_position
	var c_axis: Basis


	_update_contact()
	STATE_grounded = _hit_grounded
	if STATE_grounded:
		c_normal = _hit_normal
		c_point = _hit_point
		var wheel_fwd: Vector3 = global_transform.basis.z
		var wheel_side: Vector3 = global_transform.basis.x
		if _toe_rad != 0.0:
			var toe_basis := Basis(global_transform.basis.y.normalized(), _toe_rad)
			wheel_fwd = toe_basis*wheel_fwd
			wheel_side = toe_basis*wheel_side
		c_axis = Basis(c_normal.cross(wheel_fwd),c_normal,wheel_side.cross(c_normal)).orthonormalized()
		
		var world_offsetted: Vector3 = c_v.global_position - car.global_position
		var patch_global_velocity: Vector3 = car.PSDB.get_velocity_at_local_position(world_offsetted)
		var ppatch_global_velocity: Vector3 = car.predict_velocity_at_position(world_offsetted)
		
		var patch_velocity: Vector3 = patch_global_velocity*c_axis.orthonormalized()
		var ppatch_velocity: Vector3 = ppatch_global_velocity*c_axis.orthonormalized()
		
		c_v.global_position = c_point
		c_v.global_transform.basis = c_axis
		
		HUB_past_pos = HUB_pos
		
		var spring_force: float
		var t_stiff_y: float = TR_elasticity
		var t_damp_y: float = TR_dampening
		var t_stiff_x: float = t_stiff_y*TR_MDL_aspect_ratio
		var t_damp_x: float = t_damp_y*TR_MDL_aspect_ratio

		var travel_angle: float = min(abs(patch_velocity.x)/(abs(spin*WL_size) +1),1)

		var compressed: float = max(SUS_rest_length - HUB_pos,0.0)

		var axle_vel: float = HUB_past_pos - HUB_pos

		OUTPUT_compressed = compressed

		var damp: float = SUS_dampening*1000.0
		var stiff: float = SUS_spring_stiffness*newton*1000.0
		var t_vstiff: float = max(SUS_tyre_stiffness*newton*1000.0,0.0001)
		var t_vdamp: float = SUS_tyre_damp*1000.0
		
		var t_strength: float = 1
		var t_dampmod: float = 1
		
		if t_vstiff>0 and stiff>0:
			t_strength = t_vstiff/(stiff + t_vstiff)
			t_dampmod = max(t_vdamp/(damp + t_vdamp),delta)

		var t_t: float = WL_size/2.0 - global_position.distance_to(c_point)
		
		var HUB_target: float = lerp(SUS_rest_length,-t_t,t_strength)
		
		HUB_pos = lerp(HUB_pos,HUB_target,t_dampmod)

		var tyre_fell: float = max(t_t + HUB_pos -SUS_tyre_height,0)
		
		HUB_pos -= tyre_fell

		HUB_pos = max(HUB_pos,-t_t)


		compressed = max(SUS_rest_length - HUB_pos,0.0)
		axle_vel = HUB_past_pos - HUB_pos

		# Sway bar: the more compressed wheel (lower HUB_pos) gets extra force, its partner gets less.
		var ar_force: float = 0.0
		if rtAR_swaybar_link != null and (AR_swaybar_stiffness > 0.0 or AR_swaybar_dampening > 0.0):
			AR_hub_difference = HUB_pos - rtAR_swaybar_link.HUB_pos
			var ar_diff_vel: float = AR_hub_difference - AR_hub_difference_past
			ar_force = -AR_hub_difference*AR_swaybar_stiffness*newton*1000.0 - AR_swaybar_dampening*1000.0*ar_diff_vel
		else:
			AR_hub_difference = 0.0

		# Bump stop: extra force that grows with the square of how far into the last part of the travel we are.
		var bump_force: float = 0.0
		OUTPUT_bump_stop = 0.0
		if BUMP_enabled and BUMP_strength > 0.0 and SUS_rest_length > 0.0:
			var bump_x: float = max((compressed/SUS_rest_length - BUMP_start)/max(1.0 - BUMP_start, 0.05), 0.0)
			bump_force = stiff*SUS_rest_length*BUMP_strength*bump_x*bump_x
			OUTPUT_bump_stop = clampf(bump_x, 0.0, 1.0)

		var raw_spring_force: float = compressed*stiff + damp*axle_vel + ar_force + bump_force
		var max_spring_force: float = max(stiff*SUS_rest_length*2.5, 0.0) + bump_force
		spring_force = clamp(raw_spring_force, 0.0, max_spring_force)

		var byproduct: float
		# LOOHAHEAD
		
		var Agrip: float = INF
		
		if SUS_tyre_height>0:
			byproduct = (stiff/t_vstiff)/SUS_tyre_height
			var Amaxextends: float = SUS_rest_length
			
			var APOS = lerp(0.0,Amaxextends,t_strength)
			
			var Atyre_fell: float = max(Amaxextends - APOS + -SUS_tyre_height,0.0)
			APOS += Atyre_fell
			
			var As_compressed: float = max(APOS,0.0)
			var As_force: float = max(As_compressed*stiff,0.0)
			
			var Abyproduct: float = (stiff/t_vstiff)/SUS_tyre_height
			Agrip = As_force/(Atyre_fell*Abyproduct +1)

		# END

		var wheel_surface_speed: float = spin * WL_size
		var slip_denominator: float = max(max(abs(patch_velocity.z), abs(wheel_surface_speed)), ASSIST_min_speed)
		OUTPUT_longitudinal_slip = clamp((wheel_surface_speed - patch_velocity.z) / slip_denominator, -3.0, 3.0)
		OUTPUT_lateral_slip = clamp(patch_velocity.x / max(abs(patch_velocity.z), ASSIST_min_speed), -3.0, 3.0)
		OUTPUT_combined_slip = min(Vector2(OUTPUT_longitudinal_slip, OUTPUT_lateral_slip).length(), 3.0)

		var frict_mod: float = -ppatch_velocity.y
		#if name == "rl" or name == "fl":
			#_debug.queue[" %s friction_mod" % name] = frict_mod
		var wear_grip_factor: float = 1.0 - TYRE_wear * TYRE_max_wear_grip_loss
		var heat_grip_factor: float = 1.0
		var hot_excess: float = max(TYRE_temperature - 95.0, 0.0)
		if hot_excess > 0.0:
			heat_grip_factor = 1.0 - min(hot_excess / 120.0, 0.25)
		var surface_grip_factor: float = 1.0
		if SURF_enabled:
			var surf_blend: float = 1.0 - exp(-SURF_blend_rate*delta)
			_surf_grip = lerpf(_surf_grip, _surface_grip_target(), surf_blend)
			_surf_roll = lerpf(_surf_roll, _surface_roll_target(), surf_blend)
			surface_grip_factor = _surf_grip
		var grip: float = min(spring_force*max(1.0 +frict_mod,0.001) ,Agrip)*TR_MDL_friction*TR_friction_multiplier*wear_grip_factor*heat_grip_factor*surface_grip_factor
		OUTPUT_grip = grip
		var curved_grip_y: float = grip*(TR_MDL_peak_y*(1.0-TR_MDL_linear) +TR_MDL_linear)
		var peaked_grip_y: float = (grip*TR_MDL_peak_y)/TR_MDL_peak_y
		var curved_grip_x: float = grip*(TR_MDL_peak_x*(1.0-TR_MDL_linear) +TR_MDL_linear)
		var peaked_grip_x: float = (grip*TR_MDL_peak_x)/TR_MDL_peak_x

		var TR_MDL_shape: float = lerp(TR_MDL_shape_y,TR_MDL_shape_x,travel_angle)
		var TR_MDL_peak: float = lerp(TR_MDL_peak_y,TR_MDL_peak_x,travel_angle)
		
		var peaked_grip: float = lerp(peaked_grip_y,peaked_grip_x,travel_angle)
		var curved_grip: float = lerp(curved_grip_y,curved_grip_x,travel_angle)
		
		# WHEEL
		var w_dist: float = (spin - patch_velocity.z/WL_size)
		var predict_dist_x: float = patch_velocity.x
		var predict_slip: float

		STATE_brake_locked = dt_braking>(grip*((TR_spin_resistence_rate*delta)*(dt_overdrive +1.0)))
		if grip>0:
			var modifier: float = ((TR_spin_resistence_rate*delta)/(dt_overdrive +1.0))

			predict_slip = max((Vector2(w_dist,predict_dist_x).length()/modifier)/curved_grip_y -1,0)

			var predict_peaked: float = 1.0 -(1.0/(max(sqrt(pow(abs(w_dist),2.0) + pow(abs(predict_dist_x),2.0))/peaked_grip_y/modifier -1,0) +1.0))
			if not STATE_brake_locked:
				var p: float = predict_slip*((predict_peaked/TR_MDL_shape_y)*TR_MDL_peak_y*(1.0-TR_MDL_linear) + TR_MDL_linear) +1.0
				spin -= w_dist/p
				MEASURE_aligning -= w_dist/p
				
		var t_stiff: float = lerp(t_stiff_y,t_stiff_x,pow(travel_angle,0.5))
		var t_damp: float = lerp(t_damp_y,t_damp_x,pow(travel_angle,0.5))
		
		# GROUND
		var b_force: float = (dt_braking/(t_stiff*delta))/(TR_spin_resistence_rate)
		var t_force: float = (dt_torque/(t_stiff*delta))/(TR_spin_resistence_rate)

		# y
		patch_pos.x -= patch_global_velocity.x*delta
		patch_pos.z -= patch_global_velocity.z*delta
		patch_pos -= c_axis.y*(patch_pos*c_axis).y

		var patch_dist: Vector3 = patch_pos*c_axis

		var standstill: float = 1.0
		
		if spring_force>0:
			standstill /= abs(spin*TR_deform_factor/1.5)/40.0 +1
			
		standstill += frict_mod/WL_size
		standstill = clamp(standstill,delta,1)

		patch_pos -= c_axis[0]*patch_dist.x*(1.0 -standstill)

		var patch_slip: float
		var patch_peaked: float

		if not STATE_brake_locked:
			var patch_clamp_z_amount: float = b_force
			var patch_clamp_z: float = max(abs(patch_dist.z) -patch_clamp_z_amount,0)
			if patch_dist.z<0:
				patch_pos += c_axis[2]*patch_clamp_z
			else:
				patch_pos -= c_axis[2]*patch_clamp_z
		
		if grip>0:
			patch_slip = max(patch_pos.length()/(curved_grip_y/t_stiff) -1,0)
			patch_peaked = 1.0 -(1.0/(max(patch_pos.length()/(peaked_grip/t_stiff) -1,0) +1.0))
		
		patch_pos /= patch_slip*((patch_peaked/TR_MDL_shape)*TR_MDL_peak*(1.0-TR_MDL_linear) + TR_MDL_linear) +1

		if not STATE_brake_locked:
			patch_pos += c_axis.z*t_force
		
		var patch_dist_global: Vector3 = patch_pos*c_axis

		var p_v_off: Vector3 = patch_velocity
		
		var dist: Vector3 = Vector3(
			p_v_off.x*t_damp*standstill -patch_dist_global.x*t_stiff,
			0,
			(p_v_off.z - spin*WL_size)*t_damp*standstill  -patch_dist_global.z*t_stiff
#			yd*t_damp -patch_dist_global.z*t_stiff
			)

		if grip>0:
			if STATE_brake_locked:
				spin -= w_dist/(predict_slip +1)
				MEASURE_aligning -= w_dist/(predict_slip +1)

		var slip: float
		var peaked: float
		if grip>0:
			slip = max(dist.length()/curved_grip -1,0)
			peaked = 1.0 -(1.0/(max(dist.length()/peaked_grip -1,0) +1.0))
			
			OUTPUT_skidding = max((slip*curved_grip)*0.025*grip + (patch_slip*curved_grip)*0.05*grip,0)
			OUTPUT_stressing = dist.length()*min(abs(spin),1)

		dist /= slip*((peaked/TR_MDL_shape)*TR_MDL_peak*(1.0-TR_MDL_linear) + TR_MDL_linear) +1

		if grip>0:
			$c_v/lateral.scale.y = dist.x/40.0
			if $c_v/lateral.scale.y>0:
				$c_v/lateral.rotation_degrees.x = 91
			else:
				$c_v/lateral.rotation_degrees.x = 89
			if slip>0:
				$c_v/lateral.modulate = Color(1,0,0)
			else:
				var debug_effective: float = 1.0 +((dist.length() -curved_grip)/(curved_grip))
				var green: float = debug_effective
				var blue: float = 1.0 - debug_effective
				$c_v/lateral.modulate = Color(0,green,blue)
			
			$c_v/longitudinal.scale.y = dist.z/40.0
			if $c_v/longitudinal.scale.y>0:
				$c_v/longitudinal.rotation_degrees.x = 91
			else:
				$c_v/longitudinal.rotation_degrees.x = 89
			if slip>0:
				$c_v/longitudinal.modulate = Color(1,0,0)
			else:
				var debug_effective: float = 1.0 +((dist.length() -curved_grip)/(curved_grip))
				var green: float = debug_effective
				var blue: float = 1.0 - debug_effective
				$c_v/longitudinal.modulate = Color(0,green,blue)

		$c_v/suspforce.scale.y = spring_force/40.0

#		dist = dist.limit_length(grip)
		
		# Surface rolling resistance: drag against the travel direction, scaled by wheel load.
		# Fades out near standstill so the car does not jitter or creep, and never exceeds the available grip.
		if SURF_enabled and grip > 0.0 and _surf_roll > 0.0:
			var roll_gate: float = clampf(abs(patch_velocity.z)/2.0, 0.0, 1.0)
			dist.z += signf(patch_velocity.z)*minf(spring_force*_surf_roll*roll_gate, grip)

		var forces: Vector3
		forces += c_axis.y*spring_force
		var pforces: Vector3
		if grip>0:
			forces -= c_axis.x*dist.x
			forces -= c_axis.z*dist.z
			pforces -= c_axis.z*dist.z
		
#		var point: Vector3 = c_point-car.global_position
		var point: Vector3 = psdb.center_of_mass
		
		point -= (point - (c_point-car.global_position))/car.PHYS_form_factor
		
		predict_impulse = [point,pforces*hz_scale]
		impulse = [point,forces*hz_scale]

		var _dbg: String = "wheel_%s/" % name
		_debug.queue[_dbg + "grounded"] = STATE_grounded
		_debug.queue[_dbg + "brake_locked"] = STATE_brake_locked
		_debug.queue[_dbg + "spin"] = spin
		_debug.queue[_dbg + "grip"] = grip
		_debug.queue[_dbg + "slip"] = slip
		_debug.queue[_dbg + "patch_slip"] = patch_slip
		_debug.queue[_dbg + "skidding"] = OUTPUT_skidding
		_debug.queue[_dbg + "stressing"] = OUTPUT_stressing
		_debug.queue[_dbg + "suspension_travel"] = compressed
		_debug.queue[_dbg + "spring_force"] = spring_force
		_debug.queue[_dbg + "dt_torque"] = dt_torque
		_debug.queue[_dbg + "dt_braking"] = dt_braking
		_debug.queue[_dbg + "overdrive"] = dt_overdrive
		_debug.queue[_dbg + "longitudinal_slip"] = OUTPUT_longitudinal_slip
		_debug.queue[_dbg + "lateral_slip"] = OUTPUT_lateral_slip
		_debug.queue[_dbg + "combined_slip"] = OUTPUT_combined_slip
		_debug.queue[_dbg + "abs_factor"] = OUTPUT_abs_factor
		_debug.queue[_dbg + "tcs_factor"] = OUTPUT_tcs_factor
		_debug.queue[_dbg + "abs_active"] = OUTPUT_abs_active
		_debug.queue[_dbg + "tcs_active"] = OUTPUT_tcs_active
		_debug.queue[_dbg + "tyre_temperature"] = TYRE_temperature
		_debug.queue[_dbg + "tyre_wear"] = TYRE_wear
	else:
		var _dbg: String = "wheel_%s/" % name
		_debug.queue[_dbg + "grounded"] = false
		_debug.queue[_dbg + "brake_locked"] = false
		_debug.queue[_dbg + "spin"] = spin
		_debug.queue[_dbg + "grip"] = 0.0
		_debug.queue[_dbg + "slip"] = 0.0
		_debug.queue[_dbg + "patch_slip"] = 0.0
		_debug.queue[_dbg + "skidding"] = 0.0
		_debug.queue[_dbg + "stressing"] = 0.0
		_debug.queue[_dbg + "suspension_travel"] = 0.0
		_debug.queue[_dbg + "spring_force"] = 0.0
		_debug.queue[_dbg + "dt_torque"] = dt_torque
		_debug.queue[_dbg + "dt_braking"] = dt_braking
		_debug.queue[_dbg + "overdrive"] = dt_overdrive
		
		OUTPUT_compressed = 0
		OUTPUT_skidding = 0
		OUTPUT_grip = 0
		OUTPUT_stressing = 0
		TYRE_deflated = 0
		TYRE_vertical_v = 0
		OUTPUT_longitudinal_slip = 0.0
		OUTPUT_lateral_slip = 0.0
		OUTPUT_combined_slip = 0.0
		OUTPUT_abs_active = false
		OUTPUT_tcs_active = false
		c_v.global_position = c_point
		impulse = [Vector3(),Vector3()]
		predict_impulse = [Vector3(),Vector3()]
		patch_pos *= 0
		HUB_pos = SUS_rest_length
		AR_hub_difference = 0.0
		OUTPUT_bump_stop = 0.0
		
	p_p.position.x = patch_pos.x*c_axis[0].x + patch_pos.y*c_axis[0].z
	p_p.position.z = patch_pos.x*c_axis[2].x + patch_pos.y*c_axis[2].z

#	HUB_pos = min(HUB_pos,SUS_rest_length)
	
	# vv 2.0
	past_global_axle_pos = global_position
	# end
	
	AN_hub.position.y = -HUB_pos
	if not STATE_brake_locked:
		AN_spin.rotate_x(spin*delta*2.0)

	AR_hub_difference_past = AR_hub_difference

	MEASURE_travelled += spin
	MEASURE_travelled_awd += spin
