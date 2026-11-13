extends Node3D
class_name SVD_VFX

signal backfire_triggered(intensity: float)
signal impact_occurred(strength: float, position: Vector3)
signal damage_changed(damage: float)
signal landed(strength: float)
signal drift_started()
signal drift_score_changed(score: int, multiplier: float)
signal drift_ended(score: int, banked: bool)

@export var VFX_Enabled: bool = true
@export var VFX_Debug: bool = true
@export_enum("Low", "Medium", "High") var VFX_Quality: int = 1
@export var car_path: NodePath = NodePath("..")

@export_group("Advanced Visuals")
@export var FX_SmokeSheet: Texture2D
@export_range(1, 8) var FX_SmokeFramesH: int = 4
@export_range(1, 8) var FX_SmokeFramesV: int = 4
@export var FX_FlameTexture: Texture2D
@export_range(0.5, 10.0, 0.1) var FX_FlameAspect: float = 2.0
@export var FX_FlameGlow: bool = true
@export_range(0.2, 2.0, 0.05) var FX_FlameReach: float = 0.8
@export var FX_SparkTexture: Texture2D
@export_range(0.5, 12.0, 0.1) var FX_SparkAspect: float = 6.0
@export_range(1.0, 4.0, 0.05) var FX_HDRBoost: float = 1.5
@export var FX_SoftParticles: bool = true
@export var FX_Turbulence: bool = true
@export_range(0.0, 300.0, 5.0) var FX_MaxDistance: float = 80.0

@export_group("Anchors")
@export var VFX_ExhaustPositions: Array[NodePath] = []
@export var VFX_EngineBayPosition: NodePath
@export var VFX_ClutchPosition: NodePath

@export_group("Engine Overheat")
@export var OVERHEAT_Enabled: bool = true
@export var OVERHEAT_SteamColor: Color = Color(1.0, 1.0, 1.0, 0.45)
@export var OVERHEAT_SmokeColor: Color = Color(0.10, 0.10, 0.10, 0.85)
@export_range(0.1, 10.0, 0.1) var OVERHEAT_FadeInSpeed: float = 2.5
@export_range(0.1, 10.0, 0.1) var OVERHEAT_FadeOutSpeed: float = 1.0

@export_group("Clutch Burn Smoke")
@export var CLUTCHSMOKE_Enabled: bool = true
@export var CLUTCHSMOKE_Color: Color = Color(0.78, 0.78, 0.82, 0.40)
@export_range(0.1, 10.0, 0.1) var CLUTCHSMOKE_FadeInSpeed: float = 3.0
@export_range(0.1, 10.0, 0.1) var CLUTCHSMOKE_FadeOutSpeed: float = 0.8

@export_group("Exhaust Flames")
@export var FLAME_Enabled: bool = true
@export var FLAME_Lights: bool = true
@export_range(0.0, 10.0, 0.1) var FLAME_LightEnergy: float = 3.0
@export_range(0.0, 1.0, 0.01) var FLAME_BlowOffTriggerThreshold: float = 0.4
@export var AFTERFIRE_Enabled: bool = true
@export_range(0.0, 1.0, 0.01) var AFTERFIRE_MinRPMRatio: float = 0.55
@export_range(0.0, 1.0, 0.01) var AFTERFIRE_Chance: float = 0.7
@export_range(1, 6) var AFTERFIRE_MaxPops: int = 3
@export_range(0.0, 5.0, 0.05) var AFTERFIRE_Cooldown: float = 0.8
@export var LIMITER_Enabled: bool = true
@export_range(0.03, 0.6, 0.01) var LIMITER_PopInterval: float = 0.12

@export_group("Collision Sparks")
@export var SPARKS_Enabled: bool = true
## Minimum impact (m/s of speed change) for a spark burst.
@export_range(0.1, 10.0, 0.1) var SPARKS_MinImpactSpeed: float = 1.2
## Minimum scrape speed (m/s) for continuous sparks while sliding along a wall / the ground.
@export_range(0.5, 30.0, 0.5) var SPARKS_MinSlideSpeed: float = 4.0
@export_range(0.0, 1.0, 0.01) var SPARKS_BurstCooldown: float = 0.10
## Impact (m/s) needed to emit impact_occurred (camera shake etc.).
@export_range(0.5, 20.0, 0.5) var SPARKS_ShakeMinImpact: float = 2.5

@export_group("Tyre Smoke and Dust")
@export var TYRESMOKE_Enabled: bool = true
@export var TYRESMOKE_Color: Color = Color(0.86, 0.86, 0.90, 0.50)
@export_range(0.05, 3.0, 0.01) var TYRESMOKE_SlipStart: float = 0.30
@export_range(0.1, 3.0, 0.01) var TYRESMOKE_SlipFull: float = 0.90
@export_range(1.0, 3.0, 0.05) var TYRESMOKE_DriftBoost: float = 1.5
@export var DUST_Enabled: bool = true
@export_range(0.0, 100.0, 1.0) var DUST_MinSpeedKmh: float = 15.0
@export var DUST_SurfaceColors: Dictionary = {
	"dirt": Color(0.55, 0.42, 0.28, 0.55),
	"gravel": Color(0.62, 0.58, 0.52, 0.50),
	"sand": Color(0.82, 0.72, 0.50, 0.55),
	"grass": Color(0.38, 0.50, 0.26, 0.40),
	"wet": Color(0.78, 0.85, 0.92, 0.40),
	"mud": Color(0.28, 0.20, 0.13, 0.60),
	"snow": Color(0.96, 0.97, 1.0, 0.55),
}

@export_group("Drift Scoring")
@export var DRIFT_ScoreEnabled: bool = true
@export_range(10.0, 200.0, 1.0) var DRIFT_MinSpeedKmh: float = 35.0
@export_range(1.0, 60.0, 1.0) var DRIFT_MinAngleDeg: float = 12.0
@export_range(30.0, 150.0, 1.0) var DRIFT_MaxAngleDeg: float = 95.0
@export_range(0.0, 3.0, 0.05) var DRIFT_GraceTime: float = 0.8
@export var DRIFT_MinBankScore: int = 100
@export_range(0.1, 5.0, 0.1) var DRIFT_ScoreRate: float = 1.0

@export_group("Speed Feel")
@export var SPEEDFX_Enabled: bool = true
@export var SPEEDFX_CameraPath: NodePath
@export var SPEEDFX_FovEnabled: bool = false
@export_range(0.0, 30.0, 0.5) var SPEEDFX_MaxFovAdd: float = 8.0
@export var SPEEDFX_FovStartKmh: float = 80.0
@export var SPEEDFX_FovFullKmh: float = 250.0
@export var SPEEDFX_LinesEnabled: bool = true
@export var SPEEDFX_LinesStartKmh: float = 130.0
@export var SPEEDFX_LinesFullKmh: float = 260.0
@export_range(0.0, 1.0, 0.01) var SPEEDFX_LinesMaxIntensity: float = 0.8
@export var SPEEDFX_LinesColor: Color = Color(1.0, 1.0, 1.0, 0.35)
@export var SPEEDFX_CanvasLayer: int = 0
@export_range(0.5, 10.0, 0.1) var SPEEDFX_SmoothSpeed: float = 2.5

@export_group("Engine Shudder and Camera Shake")
@export var SHUDDER_Enabled: bool = true
@export_range(0.0, 1.0, 0.01) var SHUDDER_StartRatio: float = 0.6
@export var SHUDDER_BodyTargets: Array[NodePath] = []
@export_range(0.0, 0.1, 0.001) var SHUDDER_BodyAmount: float = 0.012
@export_range(0.0, 3.0, 0.05) var SHUDDER_BodyRotationDeg: float = 0.5
@export_range(0.0, 1.0, 0.01) var SHUDDER_CameraTrauma: float = 0.35

@export_group("Damage State")
@export var DAMAGE_Enabled: bool = true
@export_range(0.5, 10.0, 0.1) var DAMAGE_MinImpact: float = 2.0
@export_range(0.005, 0.2, 0.001) var DAMAGE_PerImpactSpeed: float = 0.02
@export_range(0.05, 1.0, 0.01) var DAMAGE_MaxPerHit: float = 0.25
@export_range(0.0, 0.1, 0.001) var DAMAGE_SelfRepairPerSec: float = 0.0
@export_range(0.0, 1.0, 0.01) var DAMAGE_FlickerStart: float = 0.25
@export_range(0.0, 1.0, 0.01) var DAMAGE_SmokeStart: float = 0.5
@export_range(0.0, 1.0, 0.01) var DAMAGE_RoughStart: float = 0.65
@export var DAMAGE_SmokeColor: Color = Color(0.08, 0.08, 0.08, 0.75)

@export_group("Landing Feedback")
@export var LAND_Enabled: bool = true
@export_range(0.05, 2.0, 0.01) var LAND_MinAirTime: float = 0.2
@export_range(0.5, 20.0, 0.1) var LAND_MinImpact: float = 2.5
@export_range(1.0, 40.0, 0.5) var LAND_FullImpact: float = 12.0
@export var LAND_Dust: bool = true
@export var LAND_DefaultDustColor: Color = Color(0.72, 0.72, 0.72, 0.35)
@export_range(0.0, 1.0, 0.01) var LAND_CameraBump: float = 0.22
@export_range(0.0, 1.0, 0.01) var LAND_CameraTrauma: float = 0.3

@export_group("Lights - Emission Meshes")
@export var LIGHTS_BrakeMeshes: Array[NodePath] = []
@export var LIGHTS_ReverseMeshes: Array[NodePath] = []
@export var LIGHTS_HeadlightMeshes: Array[NodePath] = []

@export var LIGHTS_BrakeMaterialKeyword: String = ""
@export var LIGHTS_ReverseMaterialKeyword: String = ""
@export var LIGHTS_HeadlightMaterialKeyword: String = ""
@export var LIGHTS_BrakeColor: Color = Color(1.0, 0.05, 0.02)
@export var LIGHTS_ReverseColor: Color = Color(1.0, 1.0, 1.0)
@export var LIGHTS_HeadlightColor: Color = Color(1.0, 0.95, 0.80)

@export_group("Lights - Behaviour")
@export_range(0.0, 10.0, 0.1) var LIGHTS_BrakeEnergy: float = 4.0

@export_range(0.0, 5.0, 0.1) var LIGHTS_TailRunningEnergy: float = 0.8
@export_range(0.0, 10.0, 0.1) var LIGHTS_ReverseEnergy: float = 3.0
@export_range(0.0, 10.0, 0.1) var LIGHTS_HeadlightEnergy: float = 2.5
@export var LIGHTS_HeadlightNodes: Array[NodePath] = []
@export var LIGHTS_HeadlightsOn: bool = false: set = set_headlights
@export var LIGHTS_ToggleAction: StringName = &"kb_headlights"
@export var LIGHTS_EmergencyFlash: bool = true

var car: SVD_BODY
var _built: bool = false

var _steam: GPUParticles3D
var _steam_pm: ParticleProcessMaterial
var _steam_level: float = 0.0
var _steam_color_cache: Color = Color(0, 0, 0, 0)

var _clutch: GPUParticles3D
var _clutch_pm: ParticleProcessMaterial
var _clutch_level: float = 0.0
var _clutch_color_cache: Color = Color(0, 0, 0, 0)

var _exhausts: Array = []
var _blowoff_prev: float = 0.0
var _lift_armed: bool = false
var _backfire_cooldown: float = 0.0
var _pops_left: int = 0
var _pop_timer: float = 0.0
var _pop_intensity: float = 0.0
var _limiter_timer: float = 0.0

var _spark_burst: GPUParticles3D
var _spark_scrape: GPUParticles3D
var _scrape_timer: float = 0.0
var _last_burst_ms: int = 0

var _wheel_fx: Array = []

var _drift_active: bool = false
var _drift_score: float = 0.0
var _drift_chain_time: float = 0.0
var _drift_grace: float = 0.0
var _drift_emit_timer: float = 0.0

var _damage: float = 0.0
var _last_damage_ms: int = 0
var _dmg_smoke: GPUParticles3D
var _dmg_smoke_pm: ParticleProcessMaterial
var _dmg_smoke_level: float = 0.0
var _dmg_smoke_color_cache: Color = Color(0, 0, 0, 0)
var _headlight_flicker: float = 1.0
var _flicker_timer: float = 0.0
var _headlight_node_energy: Array[float] = []

var _land_fx: Array = []
var _air_time: float = 0.0
var _air_min_vy: float = 0.0

var _cam: Camera3D
var _cam_id: int = 0
var _speed_level: float = 0.0
var _fov_offset: float = 0.0
var _fov_base: float = 70.0
var _fov_rest: float = 70.0
var _fov_last_set: float = -1.0
var _lines_rect: ColorRect
var _lines_mat: ShaderMaterial

var _shudder_level: float = 0.0
var _jitter: Vector3 = Vector3.ZERO
var _jitter_target: Vector3 = Vector3.ZERO
var _jitter_timer: float = 0.0
var _last_shake_ms: int = 0
var _rig: CameraRig
var _shudder_bodies: Array = []
var _bodies_shaking: bool = false

const SPEED_LINES_SHADER: String = """
shader_type canvas_item;
uniform float intensity = 0.0;
uniform vec4 line_color : source_color = vec4(1.0, 1.0, 1.0, 0.35);
uniform float line_count = 64.0;
uniform float inner_radius = 0.38;
float hash(float n) { return fract(sin(n * 127.1) * 43758.5453); }
void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 uv = (UV - 0.5) * vec2(res.x / res.y, 1.0);
	float r = length(uv);
	float a = atan(uv.y, uv.x) / 6.2831853 + 0.5;
	float cell = a * line_count;
	float id = floor(cell);
	float h = hash(id);
	float t = floor(TIME * 12.0 + h * 10.0);
	float on = step(0.45, hash(id + t * 1.7));
	float w = mix(0.04, 0.16, h);
	float line = smoothstep(w, 0.0, abs(fract(cell) - 0.5));
	float reach = smoothstep(inner_radius + h * 0.25, inner_radius + 0.45 + h * 0.25, r);
	float alpha = line * on * reach * intensity * line_color.a;
	COLOR = vec4(line_color.rgb, alpha);
}
"""

var _brake_mats: Array = []
var _reverse_mats: Array = []
var _headlight_mats: Array = []
var _headlight_nodes: Array[Light3D] = []
var _brake_level: float = 0.0
var _reverse_level: float = 0.0
var _brake_energy_cache: float = -1.0
var _reverse_energy_cache: float = -1.0
var _headlight_energy_cache: float = -1.0

static var _tex_puff: ImageTexture
static var _tex_dot: ImageTexture

func _ready() -> void:
	if not VFX_Enabled:
		set_process(false)
		return
	car = get_node_or_null(car_path) as SVD_BODY
	if car == null:
		push_warning("CarVFX: car_path does not point at an SVD_BODY - effects disabled.")
		set_process(false)
		return
	_build.call_deferred()

func _build() -> void:
	if not is_instance_valid(car):
		return
	var q: float = [0.5, 1.0, 1.5][clampi(VFX_Quality, 0, 2)]
	_build_engine_steam(q)
	_build_clutch_smoke(q)
	_build_exhausts(q)
	_build_lights()
	_build_sparks(q)
	_build_wheel_effects(q)
	_build_speed_lines()
	_build_shudder_targets()
	_build_damage_smoke(q)
	_build_landing(q)
	if car.COLLISION_Report:
		car.collision_detected.connect(_on_collision)
	elif SPARKS_Enabled or DRIFT_ScoreEnabled:
		push_warning("CarVFX: COLLISION_Report is off on the car - collision sparks and crash-cancelled drifts won't work.")
	_built = true

func _resolve(path: NodePath) -> Node:
	if path.is_empty():
		return null
	var n: Node = get_node_or_null(path)
	if n == null and car != null:
		n = car.get_node_or_null(path)
	return n

func _anchor(path: NodePath) -> Node3D:
	return _resolve(path) as Node3D

func _local_dir(node: Node3D, world_dir: Vector3) -> Vector3:
	return (node.global_transform.basis.orthonormalized().inverse() * world_dir).normalized()

func _build_engine_steam(q: float) -> void:
	if not OVERHEAT_Enabled:
		return
	var bay: Node3D = _anchor(VFX_EngineBayPosition)
	if bay == null:
		if VFX_EngineBayPosition.is_empty():
			push_warning("CarVFX: VFX_EngineBayPosition is empty - engine overheat steam disabled.")
		else:
			push_warning("CarVFX: VFX_EngineBayPosition not found - engine overheat steam disabled.")
		return
	var up: Vector3 = _local_dir(bay, Vector3.UP)
	_steam = _make_particles(bay, {
		"amount": 18.0 * q, "lifetime": 1.6, "dir": up, "spread": 28.0,
		"vel_min": 0.4, "vel_max": 1.0, "gravity": Vector3(0, 0.25, 0),
		"size_min": 0.35, "size_max": 0.6, "scale_start": 0.5, "scale_end": 1.9,
		"ramp": _make_smoke_ramp(0.18), "tex": _get_puff_texture(), "smoke": true, "additive": false,
		"spin": 40.0, "damping": 0.3, "fixed_fps": 30,
	})
	_steam_pm = _steam.process_material as ParticleProcessMaterial

func _build_clutch_smoke(q: float) -> void:
	if not CLUTCHSMOKE_Enabled:
		return
	var anchor: Node3D = _anchor(VFX_ClutchPosition)
	if anchor == null:
		anchor = self
	var world_dir: Vector3 = (Vector3.UP - car.global_transform.basis.orthonormalized().z * 0.35).normalized()
	_clutch = _make_particles(anchor, {
		"amount": 12.0 * q, "lifetime": 1.3, "dir": _local_dir(anchor, world_dir), "spread": 35.0,
		"vel_min": 0.2, "vel_max": 0.6, "gravity": Vector3(0, 0.15, 0),
		"size_min": 0.18, "size_max": 0.32, "scale_start": 0.6, "scale_end": 1.7,
		"ramp": _make_smoke_ramp(0.2), "tex": _get_puff_texture(), "smoke": true, "additive": false,
		"spin": 30.0, "damping": 0.4, "fixed_fps": 30,
	})
	_clutch_pm = _clutch.process_material as ParticleProcessMaterial

func _build_exhausts(q: float) -> void:
	if not FLAME_Enabled:
		return
	var back: Vector3 = (-car.global_transform.basis.orthonormalized().z + Vector3.UP * 0.12).normalized()
	for path: NodePath in VFX_ExhaustPositions:
		var tip: Node3D = _anchor(path)
		if tip == null:
			push_warning("CarVFX: exhaust marker %s not found - skipped." % str(path))
			continue
		var streak_flame: bool = FX_FlameTexture != null
		var flame_dir: Vector3 = _local_dir(tip, back)
		var flame: GPUParticles3D = _make_particles(tip, {
			"amount": (14.0 if streak_flame else 22.0) * q, "lifetime": 0.3, "dir": flame_dir, "spread": 14.0,
			"vel_min": 2.5 * FX_FlameReach, "vel_max": 6.0 * FX_FlameReach, "gravity": Vector3(0, 0.4, 0),
			"size_min": 0.10 if streak_flame else 0.12, "size_max": 0.22 if streak_flame else 0.28,
			"scale_start": 1.0, "scale_end": 0.25,
			"ramp": _make_flame_ramp(), "tex": FX_FlameTexture if streak_flame else _get_dot_texture(), "additive": true,
			"streak": FX_FlameAspect if streak_flame else 0.0, "lead": true, "local": true,
			"one_shot": true, "explosiveness": 0.95, "spin": 0.0, "damping": 1.5,
		})
		var glow: GPUParticles3D = null
		if FX_FlameGlow:
			glow = _make_particles(tip, {
				"amount": 6.0 * q, "lifetime": 0.2, "dir": flame_dir, "spread": 20.0,
				"vel_min": 0.8 * FX_FlameReach, "vel_max": 2.0 * FX_FlameReach, "gravity": Vector3.ZERO, "local": true,
				"size_min": 0.35, "size_max": 0.6, "scale_start": 0.7, "scale_end": 1.4,
				"ramp": _make_glow_ramp(), "tex": _get_dot_texture(), "additive": true,
				"one_shot": true, "explosiveness": 0.95, "spin": 0.0, "damping": 1.0,
			})
		var light: OmniLight3D = null
		if FLAME_Lights:
			light = OmniLight3D.new()
			light.light_color = Color(1.0, 0.6, 0.2)
			light.light_energy = 0.0
			light.omni_range = 2.5
			light.shadow_enabled = false
			tip.add_child(light)
		_exhausts.append({"flame": flame, "glow": glow, "light": light})

func _build_lights() -> void:
	_brake_mats = _collect_light_materials(LIGHTS_BrakeMeshes, LIGHTS_BrakeMaterialKeyword, LIGHTS_BrakeColor)
	_reverse_mats = _collect_light_materials(LIGHTS_ReverseMeshes, LIGHTS_ReverseMaterialKeyword, LIGHTS_ReverseColor)
	_headlight_mats = _collect_light_materials(LIGHTS_HeadlightMeshes, LIGHTS_HeadlightMaterialKeyword, LIGHTS_HeadlightColor)
	_headlight_nodes.clear()
	_headlight_node_energy.clear()
	for path: NodePath in LIGHTS_HeadlightNodes:
		var l: Light3D = _resolve(path) as Light3D
		if l != null:
			_headlight_nodes.append(l)
			_headlight_node_energy.append(l.light_energy)
		else:
			push_warning("CarVFX: headlight node %s is not a Light3D - skipped." % str(path))
	_apply_headlight_nodes()
	if VFX_Debug:
		print("CarVFX lights -> brake surfaces: %d, reverse surfaces: %d, headlight surfaces: %d, headlight nodes: %d" % [
			_brake_mats.size(), _reverse_mats.size(), _headlight_mats.size(), _headlight_nodes.size()])

func _collect_light_materials(paths: Array[NodePath], keyword: String, color: Color) -> Array:
	var result: Array = []
	var key: String = keyword.strip_edges().to_lower()
	for path: NodePath in paths:
		var mi: MeshInstance3D = _resolve(path) as MeshInstance3D
		if mi == null or mi.mesh == null:
			push_warning("CarVFX: light mesh %s is not a MeshInstance3D with a mesh - skipped." % str(path))
			continue
		var found: int = 0
		for s: int in range(mi.mesh.get_surface_count()):
			var src: Material = mi.get_active_material(s)
			if key != "" and (src == null or not src.resource_name.to_lower().contains(key)):
				continue
			var mat: BaseMaterial3D
			if src is BaseMaterial3D:
				mat = src.duplicate() as BaseMaterial3D
			elif src == null:
				# Test/primitive meshes often have no material at all - give them one.
				mat = StandardMaterial3D.new()
				mat.albedo_color = Color(0.15, 0.15, 0.15)
			else:
				push_warning("CarVFX: %s surface %d uses a %s - only StandardMaterial3D / ORMMaterial3D can glow." % [str(path), s, src.get_class()])
				continue
			if not mat.emission_enabled:
				mat.emission_enabled = true
				mat.emission = color
			mat.emission_energy_multiplier = 0.0
			if mi.material_override != null:
				# material_override beats surface overrides, so replace that instead.
				mi.material_override = mat
				result.append({"mat": mat})
				found += 1
				break
			mi.set_surface_override_material(s, mat)
			result.append({"mat": mat})
			found += 1
		if found == 0:
			push_warning("CarVFX: no glowing surfaces found on %s (check the material keyword / material type)." % str(path))
	return result

func _build_sparks(q: float) -> void:
	if not SPARKS_Enabled:
		return
	var streak: bool = FX_SparkTexture != null
	_spark_burst = _make_particles(self, {
		"amount": 30.0 * q, "lifetime": 0.5, "dir": Vector3.UP, "spread": 65.0,
		"vel_min": 3.0, "vel_max": 9.0, "gravity": Vector3(0, -9.8, 0),
		"size_min": 0.03 if streak else 0.04, "size_max": 0.06 if streak else 0.09, "scale_start": 1.0, "scale_end": 0.2,
		"ramp": _make_spark_ramp(), "tex": FX_SparkTexture if streak else _get_dot_texture(), "additive": true,
		"streak": FX_SparkAspect if streak else 0.0,
		"one_shot": true, "explosiveness": 1.0, "spin": 0.0, "damping": 0.5,
	})
	_spark_scrape = _make_particles(self, {
		"amount": 26.0 * q, "lifetime": 0.35, "dir": Vector3.UP, "spread": 35.0,
		"vel_min": 2.0, "vel_max": 7.0, "gravity": Vector3(0, -9.8, 0),
		"size_min": 0.025 if streak else 0.03, "size_max": 0.05 if streak else 0.07, "scale_start": 1.0, "scale_end": 0.2,
		"ramp": _make_spark_ramp(), "tex": FX_SparkTexture if streak else _get_dot_texture(), "additive": true,
		"streak": FX_SparkAspect if streak else 0.0,
		"spin": 0.0, "damping": 0.5,
	})
	
	_spark_burst.top_level = true
	_spark_scrape.top_level = true

func _build_wheel_effects(q: float) -> void:
	_wheel_fx.clear()
	if not (TYRESMOKE_Enabled or DUST_Enabled):
		return
	for w in car.wheels:
		var wheel: SVD_WHEEL = w as SVD_WHEEL
		if wheel == null:
			continue
		var p: GPUParticles3D = _make_particles(self, {
			"amount": 14.0 * q, "lifetime": 1.1, "dir": Vector3.UP, "spread": 40.0,
			"vel_min": 0.5, "vel_max": 1.6, "gravity": Vector3(0, 0.3, 0),
			"size_min": 0.30, "size_max": 0.55, "scale_start": 0.6, "scale_end": 2.2,
			"ramp": _make_smoke_ramp(0.12), "tex": _get_puff_texture(), "smoke": true, "additive": false,
			"spin": 50.0, "damping": 0.4, "fixed_fps": 30,
		})
		
		p.top_level = true
		_wheel_fx.append({
			"wheel": wheel, "p": p, "pm": p.process_material as ParticleProcessMaterial,
			"level": 0.0, "color": Color(0, 0, 0, 0),
		})
	if VFX_Debug:
		print("CarVFX wheels -> tyre smoke / dust emitters: %d" % _wheel_fx.size())

func _build_damage_smoke(q: float) -> void:
	if not DAMAGE_Enabled:
		return
	var bay: Node3D = _anchor(VFX_EngineBayPosition)
	if bay == null:
		return
	_dmg_smoke = _make_particles(bay, {
		"amount": 16.0 * q, "lifetime": 1.8, "dir": _local_dir(bay, Vector3.UP), "spread": 22.0,
		"vel_min": 0.5, "vel_max": 1.3, "gravity": Vector3(0, 0.3, 0),
		"size_min": 0.30, "size_max": 0.55, "scale_start": 0.5, "scale_end": 2.0,
		"ramp": _make_smoke_ramp(0.15), "tex": _get_puff_texture(), "smoke": true, "additive": false,
		"spin": 35.0, "damping": 0.3, "fixed_fps": 30,
	})
	_dmg_smoke_pm = _dmg_smoke.process_material as ParticleProcessMaterial

func _build_landing(q: float) -> void:
	_land_fx.clear()
	if not (LAND_Enabled and LAND_Dust):
		return
	for w in car.wheels:
		var wheel: SVD_WHEEL = w as SVD_WHEEL
		if wheel == null:
			continue
		var p: GPUParticles3D = _make_particles(self, {
			"amount": 10.0 * q, "lifetime": 0.9, "dir": Vector3.UP, "spread": 85.0,
			"vel_min": 1.0, "vel_max": 3.5, "gravity": Vector3(0, 0.1, 0),
			"size_min": 0.25, "size_max": 0.5, "scale_start": 0.5, "scale_end": 2.0,
			"ramp": _make_smoke_ramp(0.1), "tex": _get_puff_texture(), "smoke": true, "additive": false,
			"one_shot": true, "explosiveness": 0.9, "spin": 40.0, "damping": 1.8, "fixed_fps": 30,
		})
		p.top_level = true
		_land_fx.append({"wheel": wheel, "p": p, "pm": p.process_material as ParticleProcessMaterial})

func _build_speed_lines() -> void:
	if not (SPEEDFX_Enabled and SPEEDFX_LinesEnabled):
		return
	var layer := CanvasLayer.new()
	layer.layer = SPEEDFX_CanvasLayer
	add_child(layer)
	var shader := Shader.new()
	shader.code = SPEED_LINES_SHADER
	_lines_mat = ShaderMaterial.new()
	_lines_mat.shader = shader
	_lines_mat.set_shader_parameter("line_color", SPEEDFX_LinesColor)
	_lines_mat.set_shader_parameter("intensity", 0.0)
	_lines_rect = ColorRect.new()
	_lines_rect.material = _lines_mat
	_lines_rect.color = Color.WHITE
	_lines_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines_rect.visible = false
	layer.add_child(_lines_rect)

func _build_shudder_targets() -> void:
	_shudder_bodies.clear()
	for path: NodePath in SHUDDER_BodyTargets:
		var n: Node3D = _resolve(path) as Node3D
		if n == null:
			push_warning("CarVFX: shudder target %s not found - skipped." % str(path))
			continue
		_shudder_bodies.append({"node": n, "pos": n.position, "rot": n.rotation})

func _make_particles(parent: Node3D, o: Dictionary) -> GPUParticles3D:
	var is_smoke: bool = bool(o.get("smoke", false))
	var streak: float = float(o.get("streak", 0.0))
	var high: bool = VFX_Quality >= 2
	var tex: Texture2D = o.get("tex", null)
	var use_sheet: bool = is_smoke and FX_SmokeSheet != null
	if use_sheet:
		tex = FX_SmokeSheet

	var pm := ParticleProcessMaterial.new()
	pm.direction = o.get("dir", Vector3.UP)
	pm.spread = o.get("spread", 25.0)
	pm.initial_velocity_min = o.get("vel_min", 0.5)
	pm.initial_velocity_max = o.get("vel_max", 1.0)
	pm.gravity = o.get("gravity", Vector3.ZERO)
	pm.scale_min = o.get("size_min", 0.3)
	pm.scale_max = o.get("size_max", 0.5)
	pm.damping_min = o.get("damping", 0.0)
	pm.damping_max = o.get("damping", 0.0)
	var spin: float = o.get("spin", 0.0)
	if streak > 0.0:
		spin = 0.0
		pm.angle_min = 0.0
		pm.angle_max = 0.0
	else:
		pm.angle_min = -180.0
		pm.angle_max = 180.0
	pm.angular_velocity_min = -spin
	pm.angular_velocity_max = spin
	pm.color = Color.WHITE
	pm.color_ramp = o.get("ramp", null)
	
	if use_sheet:
		pm.anim_speed_min = 0.5
		pm.anim_speed_max = 0.8
		pm.anim_offset_min = 0.0
		pm.anim_offset_max = 0.4
	if is_smoke and high and FX_Turbulence:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.9
		pm.turbulence_noise_scale = 3.0
		pm.turbulence_noise_speed = Vector3(0.0, 0.25, 0.0)
		pm.turbulence_influence_min = 0.04
		pm.turbulence_influence_max = 0.10
		
	var curve := Curve.new()
	curve.min_value = 0.0
	curve.max_value = 4.0
	curve.add_point(Vector2(0.0, float(o.get("scale_start", 1.0))))
	curve.add_point(Vector2(1.0, float(o.get("scale_end", 1.0))))
	var curve_tex := CurveTexture.new()
	curve_tex.curve = curve
	pm.scale_curve = curve_tex

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if o.get("additive", false) else BaseMaterial3D.BLEND_MODE_MIX
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if streak > 0.0:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	else:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
	if use_sheet:
		mat.particles_anim_h_frames = maxi(1, FX_SmokeFramesH)
		mat.particles_anim_v_frames = maxi(1, FX_SmokeFramesV)
		mat.particles_anim_loop = false
	if is_smoke and high and FX_SoftParticles:
		mat.proximity_fade_enabled = true
		mat.proximity_fade_distance = 0.6
		
	var quad := QuadMesh.new()
	if streak > 0.0:
		quad.size = Vector2(1.0, streak)
		quad.center_offset = Vector3(0.0, streak * (0.5 if o.get("lead", false) else -0.5), 0.0)
	else:
		quad.size = Vector2.ONE
	quad.material = mat

	var p := GPUParticles3D.new()
	p.amount = maxi(1, int(round(float(o.get("amount", 12.0)))))
	p.lifetime = o.get("lifetime", 1.0)
	p.randomness = 0.3
	p.one_shot = o.get("one_shot", false)
	p.explosiveness = o.get("explosiveness", 0.0)
	p.fixed_fps = int(o.get("fixed_fps", 0))
	p.local_coords = bool(o.get("local", false))
	p.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH if not o.get("additive", false) else GPUParticles3D.DRAW_ORDER_INDEX
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if streak > 0.0:
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	if FX_MaxDistance > 0.0:
		p.visibility_range_end = FX_MaxDistance
		p.visibility_range_end_margin = FX_MaxDistance * 0.1
	p.process_material = pm
	p.draw_pass_1 = quad
	p.emitting = false
	parent.add_child(p)
	return p

func _hdr(c: Color) -> Color:
	return Color(c.r * FX_HDRBoost, c.g * FX_HDRBoost, c.b * FX_HDRBoost, c.a)

func _make_smoke_ramp(fade_in: float) -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, fade_in, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

func _make_flame_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([_hdr(Color(1.0, 0.92, 0.45, 1.0)), _hdr(Color(1.0, 0.45, 0.10, 0.85)), Color(0.35, 0.05, 0.0, 0.0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	t.use_hdr = true
	return t

func _make_glow_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.55, 0.15, 0.40), Color(0.8, 0.2, 0.0, 0.0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

func _make_spark_ramp() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	g.colors = PackedColorArray([_hdr(Color(1.0, 1.0, 0.80, 1.0)), _hdr(Color(1.0, 0.60, 0.15, 1.0)), Color(0.8, 0.2, 0.0, 0.0)])
	var t := GradientTexture1D.new()
	t.gradient = g
	t.use_hdr = true
	return t

static func _get_puff_texture() -> ImageTexture:
	if _tex_puff != null:
		return _tex_puff
	var size: int = 64
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 1337
	noise.frequency = 0.05
	noise.fractal_octaves = 3
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c: float = size * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var d: float = Vector2(x - c, y - c).length() / c
			var falloff: float = clampf(1.0 - d, 0.0, 1.0)
			falloff = falloff * falloff * (3.0 - 2.0 * falloff)
			var n: float = noise.get_noise_2d(x, y) * 0.5 + 0.5
			var a: float = clampf(falloff * (0.45 + 0.75 * n), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_tex_puff = ImageTexture.create_from_image(img)
	return _tex_puff

static func _get_dot_texture() -> ImageTexture:
	if _tex_dot != null:
		return _tex_dot
	var size: int = 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c: float = size * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var d: float = Vector2(x - c, y - c).length() / c
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_tex_dot = ImageTexture.create_from_image(img)
	return _tex_dot

func _process(delta: float) -> void:
	if not _built or not is_instance_valid(car):
		return
	_update_engine_steam(delta)
	_update_clutch_smoke(delta)
	_update_flames(delta)
	_update_lights(delta)
	_update_sparks(delta)
	_update_wheel_effects(delta)
	_update_drift(delta)
	_update_speed_feel(delta)
	_update_damage(delta)
	_update_landing(delta)
	_update_shake(delta)

func _update_engine_steam(delta: float) -> void:
	if _steam == null:
		return
	var target: float = car.get_engine_overheat_ratio()
	var rate: float = OVERHEAT_FadeInSpeed if target > _steam_level else OVERHEAT_FadeOutSpeed
	_steam_level = move_toward(_steam_level, target, rate * delta)
	
	var on: bool = _steam_level > 0.005
	if _steam.emitting != on:
		_steam.emitting = on
	if not on:
		return
	_steam.speed_scale = lerpf(0.5, 1.6, _steam_level)
	_steam.amount_ratio = lerpf(0.15, 1.0, _steam_level)
	
	var c: Color = OVERHEAT_SteamColor.lerp(OVERHEAT_SmokeColor, smoothstep(0.55, 1.0, _steam_level))
	c.a *= lerpf(0.35, 1.0, _steam_level)
	if not c.is_equal_approx(_steam_color_cache):
		_steam_color_cache = c
		_steam_pm.color = c

func _update_clutch_smoke(delta: float) -> void:
	if _clutch == null:
		return
		
	var slip: float = clampf(car.CLUTCH_SlipRPM / 1200.0, 0.0, 1.0)
	var target: float = car.get_clutch_overheat_ratio() * lerpf(0.5, 1.0, slip)
	var rate: float = CLUTCHSMOKE_FadeInSpeed if target > _clutch_level else CLUTCHSMOKE_FadeOutSpeed
	_clutch_level = move_toward(_clutch_level, target, rate * delta)

	var on: bool = _clutch_level > 0.01
	if _clutch.emitting != on:
		_clutch.emitting = on
	if not on:
		return
	_clutch.amount_ratio = lerpf(0.2, 1.0, _clutch_level)
	var c: Color = CLUTCHSMOKE_Color
	c.a *= lerpf(0.3, 1.0, _clutch_level)
	if not c.is_equal_approx(_clutch_color_cache):
		_clutch_color_cache = c
		_clutch_pm.color = c

func _update_flames(delta: float) -> void:
	if _exhausts.is_empty():
		return
	
	for e: Dictionary in _exhausts:
		var l: OmniLight3D = e["light"]
		if l != null and l.light_energy > 0.0:
			l.light_energy = maxf(l.light_energy - delta * 8.0 * maxf(FLAME_LightEnergy, 0.1) / 3.0, 0.0)
	
	var acc: float = car.analog_accelerate
	var rpm_ratio: float = clampf((car.rpm - car.EN_IdleRPM) / maxf(car.EN_MaxRPM - car.EN_IdleRPM, 1.0), 0.0, 1.0)
	_backfire_cooldown = maxf(_backfire_cooldown - delta, 0.0)
	
	var bo: float = car.FI_blow_off_signal
	if bo > FLAME_BlowOffTriggerThreshold and _blowoff_prev <= FLAME_BlowOffTriggerThreshold:
		_fire_exhausts(clampf(bo, 0.4, 1.0))
	_blowoff_prev = bo
	
	if AFTERFIRE_Enabled:
		if acc > 0.6:
			_lift_armed = true
		elif acc < 0.15 and _lift_armed:
			_lift_armed = false
			if car.gear != 0 and rpm_ratio >= AFTERFIRE_MinRPMRatio and _backfire_cooldown <= 0.0 and randf() < minf(AFTERFIRE_Chance + _damage * 0.3, 1.0):
				_pops_left = randi_range(1, AFTERFIRE_MaxPops)
				_pop_timer = 0.0
				_pop_intensity = lerpf(0.5, 1.0, rpm_ratio)
				_backfire_cooldown = AFTERFIRE_Cooldown
	
	if _pops_left > 0:
		_pop_timer -= delta
		if _pop_timer <= 0.0:
			_fire_exhausts(_pop_intensity)
			_pops_left -= 1
			_pop_timer = randf_range(0.05, 0.14)
	
	if LIMITER_Enabled and car.gear != 0 and acc > 0.8 and rpm_ratio > 0.985:
		_limiter_timer += delta
		if _limiter_timer >= LIMITER_PopInterval:
			_limiter_timer = randf_range(0.0, LIMITER_PopInterval * 0.4)
			_fire_exhausts(0.55)
	else:
		_limiter_timer = 0.0

func _fire_exhausts(intensity: float) -> void:
	for e: Dictionary in _exhausts:
		var flame: GPUParticles3D = e["flame"]
		flame.amount_ratio = clampf(intensity, 0.3, 1.0)
		flame.restart()
		flame.emitting = true
		var glow: GPUParticles3D = e["glow"]
		if glow != null:
			glow.amount_ratio = clampf(intensity, 0.3, 1.0)
			glow.restart()
			glow.emitting = true
		var l: OmniLight3D = e["light"]
		if l != null:
			l.light_energy = FLAME_LightEnergy * clampf(intensity, 0.3, 1.0)
	backfire_triggered.emit(intensity)

func _update_lights(delta: float) -> void:
	_update_headlight_flicker(delta)
	if LIGHTS_ToggleAction != &"" and InputMap.has_action(LIGHTS_ToggleAction) and Input.is_action_just_pressed(LIGHTS_ToggleAction):
		set_headlights(not LIGHTS_HeadlightsOn)
	
	if not _brake_mats.is_empty():
		# analog_decelerate is the real brake pedal (it stays correct even with the reverse pedal swap).
		var brake_target: float = clampf(car.analog_decelerate, 0.0, 1.0)
		_brake_level = move_toward(_brake_level, brake_target, delta * 20.0)
		var running: float = LIGHTS_TailRunningEnergy if LIGHTS_HeadlightsOn else 0.0
		var energy: float = lerpf(running, LIGHTS_BrakeEnergy, _brake_level)
		if LIGHTS_EmergencyFlash and _brake_level > 0.8 and car.speed_kmh > 50.0 and car.ASSIST_AbsActive:
			if Time.get_ticks_msec() % 200 >= 100:
				energy *= 0.25
		if not is_equal_approx(energy, _brake_energy_cache):
			_brake_energy_cache = energy
			_set_energy(_brake_mats, energy)
	
	if not _reverse_mats.is_empty():
		var rev_target: float = 1.0 if car.gear < 0 else 0.0
		_reverse_level = move_toward(_reverse_level, rev_target, delta * 15.0)
		var rev_energy: float = LIGHTS_ReverseEnergy * _reverse_level
		if not is_equal_approx(rev_energy, _reverse_energy_cache):
			_reverse_energy_cache = rev_energy
			_set_energy(_reverse_mats, rev_energy)
	
func set_headlights(on: bool) -> void:
	LIGHTS_HeadlightsOn = on
	if not _built:
		return
	_apply_headlight_nodes()
	_brake_energy_cache = -1.0

func _apply_headlight_nodes() -> void:
	for l: Light3D in _headlight_nodes:
		l.visible = LIGHTS_HeadlightsOn
	_apply_headlight_energy(true)

func _apply_headlight_energy(force: bool) -> void:
	var factor: float = _headlight_flicker if LIGHTS_HeadlightsOn else 0.0
	var energy: float = LIGHTS_HeadlightEnergy * factor
	if not force and is_equal_approx(energy, _headlight_energy_cache):
		return
	_headlight_energy_cache = energy
	_set_energy(_headlight_mats, energy)
	for i: int in range(_headlight_nodes.size()):
		_headlight_nodes[i].light_energy = _headlight_node_energy[i] * (factor if LIGHTS_HeadlightsOn else 1.0)

func _update_headlight_flicker(delta: float) -> void:
	if not LIGHTS_HeadlightsOn:
		return
	var severity: float = smoothstep(DAMAGE_FlickerStart, 1.0, _damage) if DAMAGE_Enabled else 0.0
	if severity <= 0.0:
		if _headlight_flicker != 1.0:
			_headlight_flicker = 1.0
			_apply_headlight_energy(false)
		return
	_flicker_timer -= delta
	if _flicker_timer <= 0.0:
		_flicker_timer = randf_range(0.04, 0.35)
		if randf() < severity * 0.7:
			_headlight_flicker = 0.0 if (severity > 0.8 and randf() < 0.5) else randf_range(0.05, 0.35)
		else:
			_headlight_flicker = 1.0
		_apply_headlight_energy(false)

func _set_energy(entries: Array, energy: float) -> void:
	for e: Dictionary in entries:
		var m: BaseMaterial3D = e["mat"]
		m.emission_energy_multiplier = energy

func _on_collision(pos: Vector3, normal: Vector3, impact_speed: float, slide_speed: float) -> void:
	if not is_instance_valid(car):
		return
	if normal.dot(car.global_position - pos) < 0.0:
		normal = -normal
	
	if _drift_active and impact_speed > 3.0:
		_end_drift(false)
	
	var dmg_now: int = Time.get_ticks_msec()
	if DAMAGE_Enabled and impact_speed >= DAMAGE_MinImpact and dmg_now - _last_damage_ms >= 150:
		_last_damage_ms = dmg_now
		_set_damage(_damage + minf(impact_speed * DAMAGE_PerImpactSpeed, DAMAGE_MaxPerHit))
	
	var shake_now: int = Time.get_ticks_msec()
	if impact_speed >= SPARKS_ShakeMinImpact and shake_now - _last_shake_ms >= 150:
		_last_shake_ms = shake_now
		impact_occurred.emit(clampf(impact_speed / 10.0, 0.1, 1.0), pos)
	
	if not SPARKS_Enabled or _spark_burst == null:
		return
	
	var vel: Vector3 = car.linear_velocity
	var along: Vector3 = vel - normal * vel.dot(normal)
	var along_dir: Vector3 = along.normalized() if along.length() > 0.1 else Vector3.ZERO
	
	var now: int = Time.get_ticks_msec()
	if impact_speed >= SPARKS_MinImpactSpeed and float(now - _last_burst_ms) >= SPARKS_BurstCooldown * 1000.0:
		_last_burst_ms = now
		_aim_emitter(_spark_burst, pos, (normal * 0.8 + along_dir * 0.4).normalized())
		_spark_burst.amount_ratio = clampf(impact_speed / 8.0, 0.25, 1.0)
		_spark_burst.restart()
		_spark_burst.emitting = true
	
	if slide_speed >= SPARKS_MinSlideSpeed:
		_scrape_timer = 0.12
		_aim_emitter(_spark_scrape, pos, (normal * 0.6 + along_dir * 0.5).normalized())
		_spark_scrape.amount_ratio = clampf(slide_speed / 20.0, 0.3, 1.0)

func _aim_emitter(p: GPUParticles3D, pos: Vector3, world_dir: Vector3) -> void:
	p.global_position = pos
	(p.process_material as ParticleProcessMaterial).direction = world_dir

func _update_sparks(delta: float) -> void:
	if _spark_scrape == null:
		return
	var on: bool = false
	if _scrape_timer > 0.0:
		_scrape_timer -= delta
		on = true
	if _spark_scrape.emitting != on:
		_spark_scrape.emitting = on

func _update_wheel_effects(delta: float) -> void:
	if _wheel_fx.is_empty():
		return
	var speed: float = car.speed_kmh
	var drift_boost: float = TYRESMOKE_DriftBoost if car.DRIFT_Mode else 1.0
	
	for fx: Dictionary in _wheel_fx:
		var w: SVD_WHEEL = fx["wheel"]
		var p: GPUParticles3D = fx["p"]
		var target: float = 0.0
		var tint: Color = TYRESMOKE_Color
		
		if w.STATE_grounded:
			var slip_level: float = 0.0
			if TYRESMOKE_Enabled:
				slip_level = smoothstep(TYRESMOKE_SlipStart / drift_boost, TYRESMOKE_SlipFull, w.OUTPUT_combined_slip)
				if w.STATE_brake_locked and speed > 15.0:
					slip_level = maxf(slip_level, 0.8)
			target = slip_level
			var surface: String = String(w.STATE_surface)
			if DUST_Enabled and DUST_SurfaceColors.has(surface):
				tint = DUST_SurfaceColors[surface]
				var dust_level: float = maxf(smoothstep(DUST_MinSpeedKmh, 90.0, speed) * 0.7, slip_level)
				target = maxf(target, dust_level)
			elif not TYRESMOKE_Enabled:
				target = 0.0
		
		var level: float = fx["level"]
		level = move_toward(level, target, (4.0 if target > level else 2.5) * delta)
		fx["level"] = level
	
		var on: bool = level > 0.03
		if p.emitting != on:
			p.emitting = on
		if not on:
			continue
		var cw: Node3D = w.c_v
		p.global_position = cw.global_position + Vector3(0, 0.04, 0)
		p.amount_ratio = lerpf(0.2, 1.0, level)
		var c: Color = tint
		c.a = clampf(c.a * lerpf(0.3, 1.0, level) * (1.0 + (drift_boost - 1.0) * 0.6), 0.0, 1.0)
		if not c.is_equal_approx(fx["color"]):
			fx["color"] = c
			(fx["pm"] as ParticleProcessMaterial).color = c

func _update_drift(delta: float) -> void:
	if not DRIFT_ScoreEnabled:
		return
	var car_basis: Basis = car.global_transform.basis.orthonormalized()
	var local_vel: Vector3 = car.linear_velocity * car_basis
	var angle_deg: float = absf(rad_to_deg(atan2(local_vel.x, maxf(absf(local_vel.z), 0.5))))
	
	var grounded: int = 0
	for w in car.wheels:
		var sw: SVD_WHEEL = w as SVD_WHEEL
		if sw != null and sw.STATE_grounded:
			grounded += 1
	
	var drifting: bool = car.speed_kmh >= DRIFT_MinSpeedKmh and angle_deg >= DRIFT_MinAngleDeg \
			and angle_deg <= DRIFT_MaxAngleDeg and grounded >= 2 and local_vel.z > 0.0
	
	if drifting:
		if not _drift_active:
			_drift_active = true
			_drift_score = 0.0
			_drift_chain_time = 0.0
			_drift_emit_timer = 0.0
			drift_started.emit()
		_drift_grace = DRIFT_GraceTime
		_drift_chain_time += delta
		var mult: float = 1.0 + minf(_drift_chain_time / 3.0, 4.0)
		_drift_score += car.speed_kmh * clampf(angle_deg / 45.0, 0.3, 1.5) * 0.6 * mult * DRIFT_ScoreRate * delta
		_drift_emit_timer -= delta
		if _drift_emit_timer <= 0.0:
			_drift_emit_timer = 0.1
			drift_score_changed.emit(int(_drift_score), mult)
	elif _drift_active:
		if angle_deg > DRIFT_MaxAngleDeg:
			_end_drift(false)
			return
		_drift_grace -= delta
		if _drift_grace <= 0.0:
			_end_drift(true)

func _end_drift(banked: bool) -> void:
	if not _drift_active:
		return
	_drift_active = false
	var total: int = int(_drift_score)
	_drift_score = 0.0
	_drift_chain_time = 0.0
	drift_ended.emit(total, banked and total >= DRIFT_MinBankScore)

func _get_camera() -> Camera3D:
	var c: Camera3D = null
	if not SPEEDFX_CameraPath.is_empty():
		c = _resolve(SPEEDFX_CameraPath) as Camera3D
	if c == null:
		c = get_viewport().get_camera_3d()
	if c != null and c.get_instance_id() != _cam_id:
		_cam_id = c.get_instance_id()
		_fov_last_set = -1.0
		_fov_offset = 0.0
		_rig = null
	_cam = c
	return c

func _update_speed_feel(delta: float) -> void:
	if not SPEEDFX_Enabled:
		return
	var speed: float = car.speed_kmh
	var k: float = 1.0 - exp(-delta * SPEEDFX_SmoothSpeed)
	
	if SPEEDFX_FovEnabled:
		var cam: Camera3D = _get_camera()
		if cam != null:
			var target: float = SPEEDFX_MaxFovAdd * smoothstep(SPEEDFX_FovStartKmh, SPEEDFX_FovFullKmh, speed)
			_fov_offset = lerpf(_fov_offset, target, k)
			if not is_equal_approx(cam.fov, _fov_last_set):
				_fov_base = cam.fov
			if speed < SPEEDFX_FovStartKmh:
				_fov_rest = _fov_base
				
			var f: float = minf(_fov_base + _fov_offset, _fov_rest + SPEEDFX_MaxFovAdd)
			cam.fov = f
			_fov_last_set = f
	
	if _lines_mat != null:
		var target_lines: float = SPEEDFX_LinesMaxIntensity * smoothstep(SPEEDFX_LinesStartKmh, SPEEDFX_LinesFullKmh, speed)
		_speed_level = lerpf(_speed_level, target_lines, k)
		var show_lines: bool = _speed_level > 0.01
		if _lines_rect.visible != show_lines:
			_lines_rect.visible = show_lines
		if show_lines:
			_lines_mat.set_shader_parameter("intensity", _speed_level)

func _find_rig() -> CameraRig:
	if is_instance_valid(_rig):
		return _rig
	var cam: Camera3D = _get_camera()
	if cam == null:
		return null
	var n: Node = cam.get_parent()
	while n != null:
		if n is CameraRig:
			_rig = n as CameraRig
			return _rig
		n = n.get_parent()
	return null

func _update_shake(delta: float) -> void:
	var target: float = 0.0
	if SHUDDER_Enabled:
		target = smoothstep(SHUDDER_StartRatio, 1.0, car.get_engine_overheat_ratio())
		if DAMAGE_Enabled:
			target = maxf(target, smoothstep(DAMAGE_RoughStart, 1.0, _damage) * 0.6)
	_shudder_level = move_toward(_shudder_level, target, delta * 2.0)
	
	_jitter_timer -= delta
	if _jitter_timer <= 0.0:
		_jitter_timer = 0.04
		_jitter_target = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	_jitter = _jitter.lerp(_jitter_target, 1.0 - exp(-delta * 40.0))
	
	if _shudder_level > 0.001 and SHUDDER_CameraTrauma > 0.0:
		var rig: CameraRig = _find_rig()
		if rig != null:
			var floor_trauma: float = SHUDDER_CameraTrauma * _shudder_level
			if rig.trauma < floor_trauma:
				rig.add_trauma(floor_trauma - rig.trauma)
	
	if not _shudder_bodies.is_empty():
		if _shudder_level > 0.001:
			var rot_amt: float = deg_to_rad(SHUDDER_BodyRotationDeg) * _shudder_level
			for e: Dictionary in _shudder_bodies:
				var n: Node3D = e["node"]
				if not is_instance_valid(n):
					continue
				n.position = (e["pos"] as Vector3) + _jitter * SHUDDER_BodyAmount * _shudder_level
				n.rotation = (e["rot"] as Vector3) + Vector3(_jitter.y, 0.0, _jitter.x) * rot_amt
			_bodies_shaking = true
		elif _bodies_shaking:
			for e: Dictionary in _shudder_bodies:
				var n: Node3D = e["node"]
				if is_instance_valid(n):
					n.position = e["pos"]
					n.rotation = e["rot"]
			_bodies_shaking = false

func _exit_tree() -> void:
	if is_instance_valid(_cam) and _fov_last_set >= 0.0 and is_equal_approx(_cam.fov, _fov_last_set):
		_cam.fov = _fov_base

func get_damage() -> float:
	return _damage

func repair() -> void:
	_set_damage(0.0)

func set_damage(value: float) -> void:
	_set_damage(value)

func _set_damage(value: float) -> void:
	var v: float = clampf(value, 0.0, 1.0)
	if is_equal_approx(v, _damage):
		return
	_damage = v
	damage_changed.emit(_damage)

func _update_damage(delta: float) -> void:
	if not DAMAGE_Enabled:
		return
	if DAMAGE_SelfRepairPerSec > 0.0 and _damage > 0.0:
		_set_damage(_damage - DAMAGE_SelfRepairPerSec * delta)
	if _dmg_smoke == null:
		return
	var target: float = smoothstep(DAMAGE_SmokeStart, 1.0, _damage)
	_dmg_smoke_level = move_toward(_dmg_smoke_level, target, delta * 1.5)
	var on: bool = _dmg_smoke_level > 0.01
	if _dmg_smoke.emitting != on:
		_dmg_smoke.emitting = on
	if not on:
		return
	_dmg_smoke.amount_ratio = lerpf(0.25, 1.0, _dmg_smoke_level)
	var c: Color = DAMAGE_SmokeColor
	c.a *= lerpf(0.4, 1.0, _dmg_smoke_level)
	if not c.is_equal_approx(_dmg_smoke_color_cache):
		_dmg_smoke_color_cache = c
		_dmg_smoke_pm.color = c

func _update_landing(delta: float) -> void:
	if not LAND_Enabled:
		return
	var grounded: int = 0
	for w in car.wheels:
		var sw: SVD_WHEEL = w as SVD_WHEEL
		if sw != null and sw.STATE_grounded:
			grounded += 1
	if grounded == 0:
		_air_time += delta
		_air_min_vy = minf(_air_min_vy, car.linear_velocity.y)
		return
	if _air_time >= LAND_MinAirTime:
		var down: float = -_air_min_vy
		if down >= LAND_MinImpact:
			_on_landed(clampf(inverse_lerp(LAND_MinImpact, maxf(LAND_FullImpact, LAND_MinImpact + 0.1), down), 0.0, 1.0))
	_air_time = 0.0
	_air_min_vy = 0.0

func _on_landed(strength: float) -> void:
	landed.emit(strength)
	for fx: Dictionary in _land_fx:
		var w: SVD_WHEEL = fx["wheel"]
		var p: GPUParticles3D = fx["p"]
		var tint: Color = LAND_DefaultDustColor
		var surface: String = String(w.STATE_surface)
		if DUST_SurfaceColors.has(surface):
			tint = DUST_SurfaceColors[surface]
		tint.a = clampf(tint.a * lerpf(0.6, 1.2, strength), 0.0, 1.0)
		(fx["pm"] as ParticleProcessMaterial).color = tint
		p.global_position = (w.c_v as Node3D).global_position + Vector3(0, 0.05, 0)
		p.amount_ratio = lerpf(0.4, 1.0, strength)
		p.restart()
		p.emitting = true
	var rig: CameraRig = _find_rig()
	if rig != null:
		if rig.has_method("add_bump"):
			rig.call("add_bump", LAND_CameraBump * strength)
		if LAND_CameraTrauma > 0.0:
			rig.add_trauma(LAND_CameraTrauma * strength)
