@tool
extends EditorPlugin

var panel: Control
var dock_button: Button
var info_dialog: AcceptDialog

func _enter_tree():
	panel = Control.new()
	panel.custom_minimum_size = Vector2(0, 50)

	dock_button = Button.new()
	dock_button.text = "Generate Collision"
	dock_button.pressed.connect(_on_generate_pressed)
	dock_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.add_child(dock_button)

	add_control_to_bottom_panel(panel, "Auto Collision")

	info_dialog = AcceptDialog.new()
	info_dialog.title = "Auto Collision Generator"
	get_editor_interface().get_base_control().add_child(info_dialog)

func _exit_tree():
	if is_instance_valid(panel):
		remove_control_from_bottom_panel(panel)
		panel.queue_free()
	if is_instance_valid(info_dialog):
		info_dialog.queue_free()

func _on_generate_pressed():
	var root = get_editor_interface().get_edited_scene_root()
	if root == null:
		_show_info("No scene is currently open. Please open a scene first!")
		return

	var all_meshes = _find_all_meshes(root)
	var created_count = 0
	var skipped_count = 0

	var undo := get_undo_redo()
	undo.create_action("Generate Collision")

	for mesh_node in all_meshes:
		if _add_collision(mesh_node, root, undo):
			created_count += 1
		else:
			skipped_count += 1

	undo.commit_action()

	var message = "Done!\n\n"
	message += "✅ %d new collisions created\n" % created_count
	if skipped_count > 0:
		message += "⏭️ %d meshes skipped (already have collision)" % skipped_count

	_show_info(message)

func _show_info(message: String):
	if is_instance_valid(info_dialog):
		info_dialog.dialog_text = message
		info_dialog.popup_centered()
	print(message)

func _find_all_meshes(node):
	var result = []
	for child in node.get_children():
		if child is MeshInstance3D:
			result.append(child)
		else:
			result += _find_all_meshes(child)
	return result

func _set_owner_recursive(node: Node, owner: Node):
	node.owner = owner
	for child in node.get_children():
		_set_owner_recursive(child, owner)

func _add_collision(mesh_node, scene_root, undo: EditorUndoRedoManager) -> bool:
	for child in mesh_node.get_children():
		if child is StaticBody3D:
			return false

	if mesh_node.mesh == null:
		return false

	var shape = mesh_node.mesh.create_trimesh_shape()
	if shape == null:
		return false

	var collision_shape = CollisionShape3D.new()
	collision_shape.shape = shape

	var static_body = StaticBody3D.new()
	static_body.name = "Collision_" + mesh_node.name
	static_body.add_child(collision_shape)

	undo.add_do_method(mesh_node, "add_child", static_body)
	undo.add_do_method(self, "_set_owner_recursive", static_body, scene_root)
	undo.add_undo_method(mesh_node, "remove_child", static_body)

	return true
