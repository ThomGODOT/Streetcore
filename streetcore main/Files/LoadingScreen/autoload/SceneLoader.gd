extends Node

const LOADING_SCREEN_PATH: String = "res://Files/LoadingScreen/scenes/ui/LoadingScreen.tscn"
const CURTAIN_LAYER: int = 128
const CURTAIN_IN_TIME: float = 0.35

signal transition_started(path: String)
signal loading_screen_shown(path: String)
signal scene_committed(path: String)
signal transition_failed(path: String, reason: String)

var target_scene_path: String = ""
var loading_info: Dictionary = {}
var is_transitioning: bool = false
var _bailing_out: bool = false

var _curtain: ColorRect
var _curtain_tween: Tween
var _info_by_path: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_curtain()

func _build_curtain() -> void:
	var layer := CanvasLayer.new()
	layer.layer = CURTAIN_LAYER
	add_child(layer)

	_curtain = ColorRect.new()
	_curtain.color = Color(0, 0, 0, 0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_curtain)

func goto_scene(path: String, info: Dictionary = {}, fade_out: float = 0.2) -> void:
	if is_transitioning:
		push_warning("SceneLoader: transition already in progress to '%s'; ignored '%s'." % [target_scene_path, path])
		return
	if path.strip_edges().is_empty():
		push_error("SceneLoader.goto_scene(): scene path is empty.")
		transition_failed.emit(path, "Scene path is empty.")
		return
	if not ResourceLoader.exists(path):
		push_error("SceneLoader.goto_scene(): scene does not exist: %s" % path)
		transition_failed.emit(path, "Scene file does not exist.")
		return
	if not ResourceLoader.exists(LOADING_SCREEN_PATH):
		push_error("SceneLoader: loading screen is missing: %s" % LOADING_SCREEN_PATH)
		transition_failed.emit(path, "Loading screen scene is missing.")
		return
	if not is_instance_valid(_curtain):
		push_error("SceneLoader: transition curtain was not initialized. Check that SceneLoader is an Autoload.")
		transition_failed.emit(path, "SceneLoader is not initialized correctly.")
		return

	is_transitioning = true
	target_scene_path = path
	loading_info = _remember_info(path, info)
	transition_started.emit(path)
	_enter_loading_screen(fade_out)

func reload_last(fade_out: float = 0.2) -> void:
	var path := target_scene_path
	if path.is_empty():
		var current := get_tree().current_scene
		if current != null:
			path = current.scene_file_path
	if path.is_empty():
		push_error("SceneLoader.reload_last(): no previous/current scene path is available.")
		return
	goto_scene(path, {}, fade_out)

func reload_current(fade_out: float = 0.2) -> void:
	var current := get_tree().current_scene
	if current == null or current.scene_file_path.is_empty():
		push_error("SceneLoader.reload_current(): current scene has no file path.")
		return
	goto_scene(current.scene_file_path, {}, fade_out)

func commit_instance(instance: Node, fade_out: float = 0.25) -> void:
	if not is_instance_valid(instance):
		push_error("SceneLoader.commit_instance(): instance is null or has been freed.")
		_fail_transition(target_scene_path, "Loaded scene instance is invalid.")
		return
	if not is_instance_valid(_curtain):
		push_error("SceneLoader.commit_instance(): curtain is not initialized.")
		return

	var committed_path: String = target_scene_path
	if committed_path.is_empty():
		committed_path = instance.scene_file_path
	await _fade(1.0, fade_out, true)

	var tree := get_tree()
	var previous := tree.current_scene
	if instance.get_parent() == null:
		tree.root.add_child(instance)
	elif instance.get_parent() != tree.root:
		instance.reparent(tree.root)
	tree.current_scene = instance
	if previous != null and previous != instance:
		previous.queue_free()

	await tree.process_frame
	await tree.process_frame
	_fade(0.0, 0.25, false)
	is_transitioning = false
	target_scene_path = ""
	loading_info.clear()
	scene_committed.emit(committed_path)

func bail_to(path: String, fade_out: float = 0.2) -> void:
	# This method must be allowed to leave the loading screen while a track load
	# is active, so it guards against a second bail rather than is_transitioning.
	if _bailing_out:
		push_warning("SceneLoader.bail_to(): return-to-scene transition already running.")
		return
	if path.strip_edges().is_empty() or not ResourceLoader.exists(path):
		push_error("SceneLoader.bail_to(): destination scene does not exist: %s" % path)
		transition_failed.emit(path, "Destination scene does not exist.")
		return
	if not is_instance_valid(_curtain):
		push_error("SceneLoader.bail_to(): curtain is not initialized.")
		return

	_bailing_out = true
	is_transitioning = true
	await _fade(1.0, fade_out, true)
	var err: Error = get_tree().change_scene_to_file(path)
	if err != OK:
		_bailing_out = false
		_fail_transition(path, "change_scene_to_file() failed with error %s." % err)
		await _fade(0.0, 0.2, false)
		return
	await get_tree().process_frame
	await get_tree().process_frame
	_fade(0.0, 0.25, false)
	_bailing_out = false
	is_transitioning = false
	target_scene_path = ""
	loading_info.clear()
	scene_committed.emit(path)

func _remember_info(path: String, info: Dictionary) -> Dictionary:
	var stored: Dictionary = _info_by_path.get(path, {})
	for key: Variant in info:
		stored[key] = info[key]
	stored["path"] = path
	_info_by_path[path] = stored
	return stored

func _enter_loading_screen(fade_out: float) -> void:
	await _fade(1.0, fade_out, true)
	var err: Error = get_tree().change_scene_to_file(LOADING_SCREEN_PATH)
	if err != OK:
		_fail_transition(target_scene_path, "Could not open the loading screen (error %s)." % err)
		await _fade(0.0, 0.2, false)
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if get_tree().current_scene == null:
		_fail_transition(target_scene_path, "The loading screen did not become the current scene.")
		await _fade(0.0, 0.2, false)
		return
	_fade(0.0, CURTAIN_IN_TIME, false)
	loading_screen_shown.emit(target_scene_path)

func _fail_transition(path: String, reason: String) -> void:
	push_error("SceneLoader: %s" % reason)
	is_transitioning = false
	target_scene_path = ""
	loading_info.clear()
	if is_instance_valid(_curtain):
		if _curtain_tween != null and _curtain_tween.is_running():
			_curtain_tween.kill()
		_curtain.color = Color(0, 0, 0, 0)
		_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	transition_failed.emit(path, reason)

func _fade(alpha: float, duration: float, block: bool) -> void:
	if not is_instance_valid(_curtain):
		push_error("SceneLoader._fade(): curtain is not initialized.")
		return
	if _curtain_tween != null and _curtain_tween.is_running():
		_curtain_tween.kill()
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP if block else Control.MOUSE_FILTER_IGNORE
	_curtain_tween = create_tween()
	_curtain_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_curtain_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_curtain_tween.tween_property(_curtain, "color:a", alpha, maxf(duration, 0.001))
	await _curtain_tween.finished
	if alpha <= 0.0 and is_instance_valid(_curtain):
		_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
