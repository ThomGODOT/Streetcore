@tool
extends EditorScript
## Smooths the AI race-path curves (Path, Path2) by auto-computing
## Catmull-Rom style in/out tangents for every point.
##
## HOW TO RUN:
## 1. Open world.tscn in the editor (it must be the active edited scene).
## 2. Open this script in the Script tab.
## 3. File > Run (or Ctrl+Shift+X).
## 4. Check the Output panel for confirmation, then save the scene.
##
## Run it again any time after adding/moving points to re-smooth.

const PATH_NAMES := ["Path", "Path2"]
const CLOSED_LOOP := true       # false if a path doesn't rejoin its own start
const TANGENT_STRENGTH := 0.25  # try 0.15-0.35; higher = looser/rounder corners

func _run() -> void:
	var root := get_scene()
	if root == null:
		push_error("Open world.tscn in the editor before running this.")
		return
	for path_name in PATH_NAMES:
		var node := root.get_node_or_null(path_name)
		if node == null or not (node is Path3D):
			push_warning("No Path3D node named '%s' found, skipping." % path_name)
			continue
		_smooth(node)
	print("Done smoothing paths. Remember to save the scene.")

func _smooth(path: Path3D) -> void:
	var curve := path.curve
	if curve == null or curve.point_count < 3:
		push_warning("%s has no curve or too few points, skipping." % path.name)
		return

	var count := curve.point_count
	var positions: Array[Vector3] = []
	for i in count:
		positions.append(curve.get_point_position(i))

	for i in count:
		var prev_i: int
		var next_i: int
		if CLOSED_LOOP:
			prev_i = (i - 1 + count) % count
			next_i = (i + 1) % count
		else:
			if i == 0 or i == count - 1:
				continue  # leave open-curve endpoints flat
			prev_i = i - 1
			next_i = i + 1

		var p_prev := positions[prev_i]
		var p_here := positions[i]
		var p_next := positions[next_i]

		var tangent := (p_next - p_prev) * TANGENT_STRENGTH

		# Clamp so the handle can't overshoot past a tight hairpin into a loop.
		var max_len: float = min(p_here.distance_to(p_prev), p_here.distance_to(p_next)) * 0.5
		if tangent.length() > max_len and max_len > 0.0:
			tangent = tangent.normalized() * max_len

		curve.set_point_in(i, -tangent)
		curve.set_point_out(i, tangent)

	print("  smoothed %d points on %s" % [count, path.name])
