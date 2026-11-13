extends Node3D
class_name TyreMarks
## Skid marks for SVD_WHEEL. Instance tyremark.tscn as a direct child of the wheel node.
##
## How it stays cheap:
##  - one MeshInstance3D and one draw call per wheel (no node spawning/duplicating)
##  - a fixed-size ring buffer of quads, nothing is allocated while driving
##  - fading is done in the shader (per-vertex birth time), so old marks cost zero CPU
##  - the mesh is only re-uploaded when a new segment is added, not every frame

## Master switch for every tyre mark in the game (hook this to a graphics setting).
static var global_enabled: bool = true

@export_group("Trigger (wheel OUTPUT_skidding units)")
@export var skid_start: float = 8.0
@export var skid_full: float = 40.0

@export_group("Mark shape")
@export var tyre_width: float = 0.22
## Distance the wheel must travel before a new segment is laid down.
@export_range(0.05, 1.0, 0.01) var segment_distance: float = 0.25
## Never add segments faster than this (caps mesh uploads at high speed).
@export_range(0.01, 0.2, 0.005) var min_interval: float = 0.033
## Ring buffer size per wheel: older marks get overwritten once this is full.
@export_range(16, 400, 1) var max_segments: int = 120
@export_range(0.0, 1.0, 0.01) var max_alpha: float = 0.55
@export_range(0.5, 60.0, 0.5) var fade_time: float = 12.0
## Lift above the road along the surface normal to avoid z-fighting.
@export var lift: float = 0.02

var _wheel: SVD_WHEEL
var _mesh: ArrayMesh
var _mat: ShaderMaterial

var _verts := PackedVector3Array()
var _cols := PackedColorArray()
var _uvs := PackedVector2Array()
var _idx := PackedInt32Array()

var _head: int = 0
var _last_slot: int = -1
var _last_pos: Vector3
var _last_time: float = -1000.0
var _dirty: bool = false
var _initialised: bool = false

@onready var _mi: MeshInstance3D = $trail


func _ready() -> void:
	_wheel = _find_wheel()
	if _wheel == null:
		push_warning("TyreMarks: no SVD_WHEEL found in the parent chain, disabling.")
		set_physics_process(false)
		return

	# Each wheel builds its own ArrayMesh in code, so meshes are never shared between wheels.
	_mesh = ArrayMesh.new()
	_mi.mesh = _mesh
	_mi.top_level = true
	_mi.global_transform = Transform3D.IDENTITY
	_mi.visible = false
	_mat = _mi.material_override as ShaderMaterial

	max_segments = maxi(max_segments, 3)
	_verts.resize(max_segments * 2)
	_cols.resize(max_segments * 2)
	_uvs.resize(max_segments * 2)
	_idx.resize(max_segments * 6) # zero-filled = degenerate triangles = nothing drawn


func _physics_process(_delta: float) -> void:
	var now: float = Time.get_ticks_msec() * 0.001

	if global_enabled and _wheel.STATE_grounded and _wheel.OUTPUT_skidding >= skid_start:
		var basis_c: Basis = _wheel.c_v.global_transform.basis
		var normal: Vector3 = basis_c.y
		var right: Vector3 = _wheel.global_transform.basis.x
		right -= normal * right.dot(normal)
		if right.length_squared() > 0.0001:
			var pos: Vector3 = _wheel.c_v.global_position + normal * lift
			var far_enough: bool = pos.distance_squared_to(_last_pos) >= segment_distance * segment_distance
			if _last_slot < 0 or (far_enough and now - _last_time >= min_interval):
				var span: float = maxf(skid_full - skid_start, 0.001)
				var strength: float = clampf((_wheel.OUTPUT_skidding - skid_start) / span, 0.0, 1.0)
				_add_segment(pos, right.normalized() * tyre_width * 0.5, max_alpha * lerpf(0.4, 1.0, strength), now)
				_last_pos = pos
				_last_time = now
				_dirty = true
	else:
		_last_slot = -1 # skid ended: the next skid starts a fresh, unconnected strip

	if _dirty:
		_dirty = false
		_flush()

	# Hide the whole thing once every mark has faded, and only feed the shader clock while visible.
	var active: bool = now - _last_time < fade_time
	if active:
		if _mat:
			_mat.set_shader_parameter("now", now)
	if _mi.visible != active:
		_mi.visible = active


func _add_segment(pos: Vector3, half: Vector3, alpha: float, now: float) -> void:
	if not _initialised:
		_verts.fill(pos) # unused slots sit on the first point so the mesh AABB stays tight
		_initialised = true

	var s: int = _head
	_head = (_head + 1) % max_segments
	var i: int = s * 2

	_verts[i] = pos + half
	_verts[i + 1] = pos - half
	var c := Color(1.0, 1.0, 1.0, alpha)
	_cols[i] = c
	_cols[i + 1] = c
	var uv := Vector2(now, fade_time) # x = birth time, y = lifetime (read by the shader)
	_uvs[i] = uv
	_uvs[i + 1] = uv

	# Index block k joins slot k-1 to slot k. Rebuild the block for this slot...
	var q: int = s * 6
	if _last_slot >= 0:
		var a: int = _last_slot * 2
		_idx[q] = a
		_idx[q + 1] = a + 1
		_idx[q + 2] = i
		_idx[q + 3] = a + 1
		_idx[q + 4] = i + 1
		_idx[q + 5] = i
	else:
		_zero_block(q)
	# ...and kill the next slot's block, which used to join the segment we just overwrote.
	_zero_block(((s + 1) % max_segments) * 6)

	_last_slot = s


func _zero_block(q: int) -> void:
	for k in range(6):
		_idx[q + k] = 0


func _flush() -> void:
	_mesh.clear_surfaces()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_COLOR] = _cols
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_INDEX] = _idx
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _find_wheel() -> SVD_WHEEL:
	var n: Node = get_parent()
	while n != null:
		if n is SVD_WHEEL:
			return n
		n = n.get_parent()
	return null
