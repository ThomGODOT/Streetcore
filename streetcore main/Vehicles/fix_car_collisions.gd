@tool
extends EditorScript
## Gives every car scene a proper two-part collision shape (lower body + cabin) and crash-friendly physics.
##
## HOW TO USE
##  1. Put this file anywhere in your project and open it in the Script Editor.
##  2. Set SCAN_FOLDER below to the folder that holds your car scenes (it searches sub-folders too).
##  3. Leave DRY_RUN = true and run it: File > Run (Ctrl+Shift+X). The Output panel lists every car it finds and the
##     collision size it WOULD use. Check the numbers look right for each car.
##  4. Set DRY_RUN = false and run again to apply. Copies of the original scenes are saved first (BACKUP_DIR).
##  Running it again later is safe: cars that are already fixed come out the same.
##
## WHAT IT CHANGES on each car scene (only scenes whose root is a RigidBody3D using CAR_SCRIPT_NAME):
##  - Replaces the CollisionShape3D children with a lower-body hull and a narrower cabin hull, sized from the
##    wheel positions (wheelbase and track), so bumpers and roof are solid.
##  - Physics material: friction 0.15, bounce 0.1.  Continuous collision detection on.
##  - Handling is preserved: centre of mass and inertia are pinned to what the OLD shape produced (only when the
##    car still used automatic values).

const SCAN_FOLDER: String = "res://Vehicles/"
const CAR_SCRIPT_NAME: String = "Car_V2.gd"
const DRY_RUN: bool = false
const BACKUP_DIR: String = "user://car_collision_backups"
## If not empty, only these scenes are processed (ignores SCAN_FOLDER).
const ONLY_PATHS: Array[String] = []

const FRICTION: float = 0.15
const BOUNCE: float = 0.1
## Body proportions, relative to the wheels. Defaults match an RX-8 / typical sports coupe.
const LENGTH_PER_WHEELBASE: float = 1.64
const WIDTH_OVER_TRACK: float = 0.26
const LOWER_HEIGHT: float = 0.5
const CABIN_HEIGHT: float = 1.1


func _run() -> void:
	var files: Array[String] = []
	if ONLY_PATHS.is_empty():
		_scan(SCAN_FOLDER, files)
	else:
		files.append_array(ONLY_PATHS)
	print("fix_car_collisions: %d scene files to check (DRY_RUN = %s)" % [files.size(), str(DRY_RUN)])
	var cars: int = 0
	var applied: int = 0
	for path: String in files:
		var result: int = _process_scene(path)
		if result >= 0:
			cars += 1
		if result == 1:
			applied += 1
	print("fix_car_collisions: found %d car scenes, %s %d" % [cars, "changed" if not DRY_RUN else "would change", cars if DRY_RUN else applied])
	if not DRY_RUN:
		EditorInterface.get_resource_filesystem().scan()

func _scan(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		if not name.begins_with("."):
			var full: String = dir_path.path_join(name)
			if dir.current_is_dir():
				if name != "addons":
					_scan(full, out)
			elif name.ends_with(".tscn"):
				out.append(full)
		name = dir.get_next()
	dir.list_dir_end()

## Returns -1 = not a car, 0 = car but nothing applied (dry run / skipped), 1 = changed and saved.
func _process_scene(path: String) -> int:
	var scene: PackedScene = load(path) as PackedScene
	if scene == null:
		return -1
	var root: Node = scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	if root == null:
		return -1
	if not (root is RigidBody3D) or root.get_script() == null \
			or not String((root.get_script() as Script).resource_path).ends_with(CAR_SCRIPT_NAME):
		root.free()
		return -1
	var body: RigidBody3D = root as RigidBody3D

	# Wheels: direct children that carry a WL_size property.
	var wheels: Array[Node3D] = []
	for c: Node in body.get_children():
		if c is Node3D and c.get("WL_size") != null:
			wheels.append(c as Node3D)
	if wheels.size() < 2:
		print("  SKIP %s (found %d wheels)" % [path, wheels.size()])
		body.free()
		return 0

	var zmin: float = INF
	var zmax: float = -INF
	var xmin: float = INF
	var xmax: float = -INF
	for w: Node3D in wheels:
		zmin = minf(zmin, w.position.z)
		zmax = maxf(zmax, w.position.z)
		xmin = minf(xmin, w.position.x)
		xmax = maxf(xmax, w.position.x)
	var wheelbase: float = zmax - zmin
	var track: float = xmax - xmin
	if wheelbase < 0.5 or track < 0.5:
		print("  SKIP %s (wheel layout looks wrong: wheelbase %.2f, track %.2f)" % [path, wheelbase, track])
		body.free()
		return 0

	# Old collision (to keep handling the same and to keep the ground clearance you tuned).
	var old_shapes: Array[CollisionShape3D] = []
	for c: Node in body.get_children():
		if c is CollisionShape3D:
			old_shapes.append(c as CollisionShape3D)
	var old_aabb: AABB = AABB()
	var have_old: bool = false
	for cs: CollisionShape3D in old_shapes:
		if cs.shape == null:
			continue
		var local: AABB = cs.shape.get_debug_mesh().get_aabb()
		var moved: AABB = cs.transform * local
		old_aabb = moved if not have_old else old_aabb.merge(moved)
		have_old = true

	var bottom: float = old_aabb.position.y if have_old else -0.15
	var zc: float = (zmax + zmin) * 0.5
	var length: float = wheelbase * LENGTH_PER_WHEELBASE
	var width: float = track + WIDTH_OVER_TRACK
	print("  CAR %s: wheelbase %.2f, track %.2f -> body %.2f long x %.2f wide, bottom y %.2f" % [path, wheelbase, track, length, width, bottom])

	if DRY_RUN:
		body.free()
		return 0

	_backup(path)

	# Keep current handling: pin COM / inertia to what the old shape gave (only if they were automatic).
	if have_old:
		if body.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_AUTO:
			body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
			body.center_of_mass = old_aabb.get_center()
		if body.inertia == Vector3.ZERO:
			var s: Vector3 = old_aabb.size
			var m: float = body.mass
			body.inertia = Vector3(
				m / 12.0 * (s.y * s.y + s.z * s.z),
				m / 12.0 * (s.x * s.x + s.z * s.z),
				m / 12.0 * (s.x * s.x + s.y * s.y))

	# New collision shapes.
	for cs: CollisionShape3D in old_shapes:
		body.remove_child(cs)
		cs.free()
	var hw: float = width * 0.5
	var hl: float = length * 0.5
	var y0: float = bottom
	var y1: float = bottom + LOWER_HEIGHT
	var y2: float = bottom + CABIN_HEIGHT
	var lower := PackedVector3Array([
		Vector3(-(hw - 0.08), y0, zc - (hl - 0.15)), Vector3(hw - 0.08, y0, zc - (hl - 0.15)),
		Vector3(-(hw - 0.08), y0, zc + (hl - 0.15)), Vector3(hw - 0.08, y0, zc + (hl - 0.15)),
		Vector3(-hw, y1, zc - hl), Vector3(hw, y1, zc - hl),
		Vector3(-hw, y1, zc + hl), Vector3(hw, y1, zc + hl)])
	var cabin := PackedVector3Array([
		Vector3(-(hw - 0.08), y1, zc - 0.30 * length), Vector3(hw - 0.08, y1, zc - 0.30 * length),
		Vector3(-(hw - 0.08), y1, zc + 0.18 * length), Vector3(hw - 0.08, y1, zc + 0.18 * length),
		Vector3(-(hw - 0.22), y2, zc - 0.18 * length), Vector3(hw - 0.22, y2, zc - 0.18 * length),
		Vector3(-(hw - 0.22), y2, zc + 0.07 * length), Vector3(hw - 0.22, y2, zc + 0.07 * length)])
	_add_hull(body, "CollisionShape", lower)
	_add_hull(body, "CollisionShapeCabin", cabin)

	# Physics settings for crashes.
	var pm := PhysicsMaterial.new()
	pm.friction = FRICTION
	pm.bounce = BOUNCE
	body.physics_material_override = pm
	body.continuous_cd = true

	var err: int = scene.pack(body)
	if err != OK:
		push_error("fix_car_collisions: could not pack %s (error %d); nothing was saved." % [path, err])
		body.free()
		return 0
	err = ResourceSaver.save(scene, path)
	body.free()
	if err != OK:
		push_error("fix_car_collisions: could not save %s (error %d)." % [path, err])
		return 0
	print("    saved.")
	return 1


func _add_hull(body: RigidBody3D, node_name: String, points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var cs := CollisionShape3D.new()
	cs.name = node_name
	cs.shape = shape
	body.add_child(cs)
	cs.owner = body

func _backup(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(BACKUP_DIR)
	var stamp: String = path.replace("res://", "").replace("/", "__")
	var dest: String = BACKUP_DIR.path_join(stamp + ".bak")
	if not FileAccess.file_exists(dest):
		DirAccess.copy_absolute(path, dest)
