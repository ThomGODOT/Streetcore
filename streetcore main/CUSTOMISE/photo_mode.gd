extends CanvasLayer
class_name PhotoMode

signal entered
signal exited
signal photo_saved(path: String)

const SETTINGS_PATH := "user://photo_mode.cfg"

const FX_SHADER := """
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float exposure = 0.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float temperature = 0.0;
uniform float vignette = 0.0;
uniform float grain = 0.0;
uniform float aberration = 0.0;
uniform float sharpen = 0.0;
uniform float bw = 0.0;
uniform float fade = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centre = uv - vec2(0.5);
	vec2 shift = centre * aberration * 0.015;
	vec3 col = vec3(
		texture(screen_tex, uv + shift).r,
		texture(screen_tex, uv).g,
		texture(screen_tex, uv - shift).b);
	if (sharpen > 0.0) {
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 blur = (texture(screen_tex, uv + vec2(px.x, 0.0)).rgb + texture(screen_tex, uv - vec2(px.x, 0.0)).rgb
			+ texture(screen_tex, uv + vec2(0.0, px.y)).rgb + texture(screen_tex, uv - vec2(0.0, px.y)).rgb) * 0.25;
		col += (col - blur) * sharpen * 1.6;
	}
	col *= exp2(exposure);
	col = (col - 0.5) * contrast + 0.5;
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, saturation);
	col = mix(col, vec3(luma), bw);
	col += vec3(temperature * 0.07, temperature * 0.01, -temperature * 0.07);
	col = mix(col, col * 0.88 + vec3(0.07), fade);
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float d = length(centre * vec2(aspect, 1.0));
	col *= 1.0 - vignette * smoothstep(0.3, 1.0, d) * 0.95;
	float n = fract(sin(dot(uv * vec2(1713.0, 1311.0) + fract(TIME), vec2(12.9898, 78.233))) * 43758.5453);
	col += (n - 0.5) * grain * 0.18;
	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
"""

const FX_DEFAULTS := {
	"exposure": 0.0, "contrast": 1.0, "saturation": 1.0, "temperature": 0.0, "vignette": 0.0,
	"grain": 0.0, "aberration": 0.0, "sharpen": 0.0, "bw": 0.0, "fade": 0.0,
}

const FX_SLIDERS := [
	["exposure", "Exposure", -2.0, 2.0, 0.05, "%+.2f"],
	["contrast", "Contrast", 0.6, 1.6, 0.01, "%.2f"],
	["saturation", "Saturation", 0.0, 2.0, 0.01, "%.2f"],
	["temperature", "Warmth", -1.0, 1.0, 0.02, "%+.2f"],
	["vignette", "Vignette", 0.0, 1.0, 0.01, "%.2f"],
	["grain", "Film grain", 0.0, 1.0, 0.01, "%.2f"],
	["aberration", "Lens fringe", 0.0, 1.0, 0.01, "%.2f"],
	["sharpen", "Sharpness", 0.0, 1.0, 0.01, "%.2f"],
	["bw", "Black and white", 0.0, 1.0, 0.01, "%.2f"],
	["fade", "Fade", 0.0, 1.0, 0.01, "%.2f"],
]

const FILTER_PRESETS := {
	"None": {},
	"Vivid": {"saturation": 1.35, "contrast": 1.1, "vignette": 0.15, "sharpen": 0.25},
	"Cinematic": {"contrast": 1.15, "saturation": 0.85, "temperature": -0.2, "vignette": 0.4, "grain": 0.12, "fade": 0.15, "sharpen": 0.1},
	"Golden": {"exposure": 0.1, "saturation": 1.15, "temperature": 0.55, "vignette": 0.25, "contrast": 1.05},
	"Cold": {"temperature": -0.55, "saturation": 0.9, "contrast": 1.08, "vignette": 0.2},
	"Street": {"contrast": 1.2, "saturation": 0.9, "temperature": 0.1, "aberration": 0.25, "vignette": 0.3, "grain": 0.1},
	"Vintage": {"saturation": 0.65, "temperature": 0.3, "contrast": 0.95, "fade": 0.55, "vignette": 0.45, "grain": 0.35},
	"Noir": {"bw": 1.0, "contrast": 1.35, "exposure": -0.15, "vignette": 0.6, "grain": 0.25},
}

const ASPECTS := [["Full", 0.0], ["16:9", 1.7778], ["21:9", 2.3333], ["4:3", 1.3333], ["1:1", 1.0], ["4:5", 0.8]]
const GRID_NAMES := ["Off", "Thirds", "Center", "Golden"]
const TIMER_OPTIONS := [0, 3, 10]
const MODE_NAMES := ["FREE", "ORBIT", "TRACK"]
const MODE_HINTS := [
	"Free cam: left stick move, right side look, 2 fingers up/down, pinch to dolly",
	"Orbit: drag to rotate, pinch to zoom, 2 fingers to change height",
	"Track: camera keeps the car framed, drag to reframe",
]

@export var free_camera: MobileFreeCamera
@export var hide_on_enter: Array[CanvasItem] = []
@export var hide_layers: Array[CanvasLayer] = []
@export var hide_groups: Array[StringName] = []
@export var ui_theme: Theme
@export var target: Node3D
@export var target_group: StringName = &"player_car"
@export var orbit_target: Node3D
@export var hide_other_canvas_layers := true
@export var save_as_jpg := true
@export_range(0.5, 1.0) var jpg_quality := 0.95
@export var default_mode: MobileFreeCamera.Mode = MobileFreeCamera.Mode.FREE
@export var save_folder := "Photos"
@export var file_prefix := "streetcore"
@export var watermark_text := "STREETCORE"
@export var fov_min := 30.0
@export var fov_max := 110.0
@export var accent_colour := Color(0.10, 0.85, 1.0)
@export var ui_scale := 1.0
@export_range(0.05, 1.0) var slowmo_min := 0.05

var active := false

var _prev_camera: Camera3D
var _prev_visibility: Dictionary = {}
var _prev_time_scale := 1.0
var _prev_quit_on_go_back := true
var _busy := false
var _counting := false
var _cancel_countdown := false
var _asked_permissions := false
var _save_result := ""
var _photo_count := 0

var _fx: Dictionary = FX_DEFAULTS.duplicate()
var _grid_mode := 0
var _aspect_index := 0
var _timer_index := 0
var _format_png := true
var _jpg_quality := 0.92
var _watermark_on := false
var _saved_speed := -1.0
var _saved_smoothing := -1.0
var _time_scale := 1.0

var _dof_supported := false
var _attrs: CameraAttributesPractical
var _dof_on := false
var _dof_distance := 8.0
var _dof_amount := 0.08

var _fx_rect: ColorRect
var _frame_view: Control
var _watermark: Label
var _flash: ColorRect
var _ui: Control
var _grid_view: Control
var _joy_view: Control
var _joy_drawn := false
var _margin: MarginContainer
var _layout: Control
var _top_left: HBoxContainer
var _top_right: HBoxContainer
var _bottom_bar: HBoxContainer
var _mode_btn: Button
var _freeze_btn: Button
var _boost_btn: Button
var _tune_btn: Button
var _exit_btn: Button
var _timer_btn: Button
var _shutter: Button
var _thumb: TextureRect
var _toast_panel: PanelContainer
var _toast_label: Label
var _countdown_label: Label
var _panel: PanelContainer
var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
var _mode_segment: Array[Button] = []
var _aim_btn: Button
var _focus_car_btn: Button
var _collision_btn: Button
var _fov_slider: HSlider
var _roll_slider: HSlider
var _speed_slider: HSlider
var _smooth_slider: HSlider
var _time_slider: HSlider
var _dof_box: VBoxContainer
var _dof_toggle: Button
var _dof_distance_slider: HSlider
var _dof_amount_slider: HSlider
var _fx_sliders: Dictionary = {}
var _filter_buttons: Array[Button] = []
var _jpg_slider: HSlider
var _grab_texture: GradientTexture2D

var _toast_tween: Tween
var _flash_tween: Tween
var _thumb_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	visible = false
	set_process(false)
	set_process_unhandled_input(false)
	_dof_supported = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_format_png = not save_as_jpg
	_jpg_quality = jpg_quality
	_load_settings()
	_build_overlays()
	_build_ui()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()
	if free_camera:
		free_camera.boost_changed.connect(_on_boost_changed)
		free_camera.mode_changed.connect(_on_mode_changed)

func toggle() -> void:
	if active:
		exit()
	else:
		enter()

func enter() -> void:
	if active or free_camera == null:
		return

	if OS.get_name() == "Android" and not _asked_permissions:
		_asked_permissions = true
		OS.request_permissions()
	_prev_camera = get_viewport().get_camera_3d()
	if _prev_camera == null:
		push_warning("PhotoMode: no current Camera3D to start from")
		return

	_prev_visibility.clear()
	for item in hide_on_enter:
		_hide_node(item)
	for layer_node in hide_layers:
		_hide_node(layer_node)
	for group in hide_groups:
		for node in get_tree().get_nodes_in_group(group):
			_hide_node(node)

	free_camera.fov = _prev_camera.fov
	free_camera.near = _prev_camera.near
	free_camera.far = _prev_camera.far
	free_camera.cull_mask = _prev_camera.cull_mask
	free_camera.environment = _prev_camera.environment
	free_camera.keep_aspect = _prev_camera.keep_aspect
	free_camera.h_offset = _prev_camera.h_offset
	free_camera.v_offset = _prev_camera.v_offset
	_setup_attributes()
	if _saved_speed > 0.0:
		free_camera.move_speed = _saved_speed
	if _saved_smoothing >= 0.0:
		free_camera.look_smoothing = _saved_smoothing
	free_camera.snap_to_camera(_prev_camera)
	free_camera.roll_deg = 0.0
	free_camera.set_target(_resolve_target())

	_prev_time_scale = Engine.time_scale
	_prev_quit_on_go_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	free_camera.activate()
	free_camera.set_mode(default_mode)

	_refresh_ui_state()
	_ui.visible = true
	visible = true
	active = true
	set_process(true)
	set_process_unhandled_input(true)
	_update_fx()
	_update_watermark()
	_toast("%s · 3-finger tap: boost" % MODE_HINTS[free_camera.mode], 4.5)
	entered.emit()

func exit() -> void:
	if not active:
		return
	active = false
	_cancel_countdown = true
	set_process(false)
	set_process_unhandled_input(false)
	Engine.time_scale = _prev_time_scale
	free_camera.deactivate()
	var cam: Camera3D = _prev_camera if is_instance_valid(_prev_camera) else _find_fallback_camera()
	if cam != null:
		cam.make_current()
	else:
		free_camera.current = true
	free_camera.environment = null
	free_camera.attributes = null
	get_tree().quit_on_go_back = _prev_quit_on_go_back

	for node in _prev_visibility:
		if is_instance_valid(node):
			node.set("visible", _prev_visibility[node])
	_prev_visibility.clear()

	_panel.visible = false
	_tune_btn.set_pressed_no_signal(false)
	_countdown_label.visible = false
	_save_settings()
	visible = false
	exited.emit()

func capture() -> void:
	if _counting:
		_cancel_countdown = true
		return
	if _busy or not active:
		return
	_busy = true

	var seconds: int = TIMER_OPTIONS[_timer_index]
	if seconds > 0:
		_counting = true
		_cancel_countdown = false
		await _run_countdown(seconds)
		_counting = false
		if _cancel_countdown or not active:
			_busy = false
			if active:
				_toast("Timer cancelled", 1.5)
			return

	var image: Image = await _grab_frame()
	if image == null:
		_toast("Couldn't capture the frame", 4.0)
		_busy = false
		return

	var path: String = await _save_async(image)
	_play_flash()
	if haptics_enabled():
		Input.vibrate_handheld(30)
	if path == "":
		_toast("Couldn't save photo", 4.0)
	else:
		_show_thumbnail(image)
		if path.begins_with("user://"):
			_toast("Saved to private app storage only (not in gallery)", 6.0)
		else:
			var folder := path.get_base_dir()
			_toast("Saved to %s/%s" % [folder.get_base_dir().get_file(), folder.get_file()], 4.0)
		photo_saved.emit(path)
	_busy = false

func haptics_enabled() -> bool:
	return free_camera != null and free_camera.haptics

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and active:
		exit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _panel.visible:
			_tune_btn.button_pressed = false
		else:
			exit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ENTER:
		capture()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	var moving: bool = free_camera != null and free_camera.has_move_touch()
	if moving or _joy_drawn:
		_joy_view.queue_redraw()
	_joy_drawn = moving

# ---------- Session helpers ----------

func _hide_node(node: Node) -> void:
	if not is_instance_valid(node) or _prev_visibility.has(node) or not ("visible" in node):
		return
	_prev_visibility[node] = node.get("visible")
	node.set("visible", false)

func _resolve_target() -> Node3D:
	if is_instance_valid(target):
		return target
	if is_instance_valid(orbit_target):
		return orbit_target
	if target_group == &"":
		return null
	return get_tree().get_first_node_in_group(target_group) as Node3D

func _setup_attributes() -> void:
	_attrs = null
	if not _dof_supported:
		return
	var base: CameraAttributes = _prev_camera.attributes
	if base == null:
		var world := get_viewport().world_3d
		if world != null:
			base = world.camera_attributes
	if base == null:
		_attrs = CameraAttributesPractical.new()
	elif base is CameraAttributesPractical:
		_attrs = base.duplicate() as CameraAttributesPractical
	if _attrs != null:
		free_camera.attributes = _attrs
	else:
		free_camera.attributes = _prev_camera.attributes

func _apply_dof() -> void:
	if _attrs == null:
		return
	_attrs.dof_blur_far_enabled = _dof_on
	_attrs.dof_blur_near_enabled = _dof_on
	_attrs.dof_blur_far_distance = _dof_distance * 1.15
	_attrs.dof_blur_far_transition = maxf(_dof_distance * 0.9, 1.0)
	_attrs.dof_blur_near_distance = maxf(_dof_distance * 0.6, 0.1)
	_attrs.dof_blur_near_transition = maxf(_dof_distance * 0.5, 0.5)
	_attrs.dof_blur_amount = _dof_amount

func _safe_insets() -> Vector4:
	return MenuStyle.get_safe_insets(get_viewport())

func _crop_rect(size: Vector2) -> Rect2:
	var aspect: float = ASPECTS[_aspect_index][1]
	if aspect <= 0.0 or size.x <= 0.0 or size.y <= 0.0:
		return Rect2(Vector2.ZERO, size)
	if aspect > size.x / size.y:
		var h := size.x / aspect
		return Rect2(0.0, (size.y - h) * 0.5, size.x, h)
	var w := size.y * aspect
	return Rect2((size.x - w) * 0.5, 0.0, w, size.y)

func _find_fallback_camera() -> Camera3D:
	for node in get_tree().root.find_children("*", "Camera3D", true, false):
		if node != free_camera:
			return node as Camera3D
	return null

func _hide_other_layers() -> Array[CanvasLayer]:
	var hidden: Array[CanvasLayer] = []
	if not hide_other_canvas_layers:
		return hidden
	for node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var layer_node := node as CanvasLayer
		if layer_node != null and layer_node != self and layer_node.visible:
			layer_node.visible = false
			hidden.append(layer_node)
	return hidden

# ---------- Capture ----------

func _run_countdown(seconds: int) -> void:
	for i in range(seconds, 0, -1):
		if _cancel_countdown or not active:
			break
		_countdown_label.text = str(i)
		_countdown_label.visible = true
		await get_tree().create_timer(1.0, true, false, true).timeout
	_countdown_label.visible = false

func _grab_frame() -> Image:
	var vp := get_viewport()
	var previous_scale := vp.scaling_3d_scale
	_ui.visible = false
	_frame_view.visible = false
	var hidden_layers := _hide_other_layers()
	vp.scaling_3d_scale = 1.0
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	vp.scaling_3d_scale = previous_scale
	for layer_node in hidden_layers:
		if is_instance_valid(layer_node):
			layer_node.visible = true
	_ui.visible = true
	_frame_view.visible = true
	if image == null or image.is_empty():
		return null
	image.convert(Image.FORMAT_RGB8)
	var size := Vector2(image.get_size())
	var crop := _crop_rect(size)
	if crop.size != size:
		image = image.get_region(Rect2i(Vector2i(crop.position.round()), Vector2i(crop.size.round())))
	return image

func _save_async(image: Image) -> String:
	_photo_count += 1
	var extension := "png" if _format_png else "jpg"
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var file_name := "%s_%s_%02d.%s" % [file_prefix, stamp, _photo_count % 100, extension]
	var task := WorkerThreadPool.add_task(_save_job.bind(image, _output_folders(), file_name, _jpg_quality))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	var path := _save_result
	if path != "":
		_scan_media(path)
	return path

func _output_folders() -> Array[String]:
	var folders: Array[String] = []
	for dir_type in [OS.SYSTEM_DIR_PICTURES, OS.SYSTEM_DIR_DCIM, OS.SYSTEM_DIR_DOWNLOADS]:
		var base := OS.get_system_dir(dir_type as OS.SystemDir)
		if base != "":
			folders.append(base.path_join(save_folder))
	folders.append("user://Photos")
	return folders

func _save_job(image: Image, folders: Array[String], file_name: String, quality: float) -> void:
	_save_result = ""
	for folder in folders:
		var err := DirAccess.make_dir_recursive_absolute(folder)
		if err != OK and err != ERR_ALREADY_EXISTS:
			continue
		var path := folder.path_join(file_name)
		var result := image.save_jpg(path, quality) if file_name.ends_with(".jpg") else image.save_png(path)
		if result == OK and FileAccess.file_exists(path):
			_save_result = path
			return

func _scan_media(path: String) -> void:
	if OS.get_name() != "Android" or path.begins_with("user://"):
		return
	if not Engine.has_singleton("AndroidRuntime"):
		return
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	var scanner = JavaClassWrapper.wrap("android.media.MediaScannerConnection")
	var mime := "image/png" if path.ends_with(".png") else "image/jpeg"
	if activity and scanner:
		scanner.scanFile(activity, PackedStringArray([path]), PackedStringArray([mime]), null)

func _show_thumbnail(image: Image) -> void:
	var longest := maxi(image.get_width(), image.get_height())
	if longest <= 0:
		return
	var factor := 240.0 / float(longest)
	image.resize(maxi(int(image.get_width() * factor), 1), maxi(int(image.get_height() * factor), 1), Image.INTERPOLATE_BILINEAR)
	_thumb.texture = ImageTexture.create_from_image(image)
	if _thumb_tween and _thumb_tween.is_valid():
		_thumb_tween.kill()
	_thumb.modulate.a = 1.0
	_thumb_tween = create_tween().set_ignore_time_scale(true)
	_thumb_tween.tween_interval(3.5)
	_thumb_tween.tween_property(_thumb, "modulate:a", 0.0, 0.5)

# ---------- Settings ----------

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	_format_png = bool(cfg.get_value("photo", "png", true))
	_jpg_quality = float(cfg.get_value("photo", "jpg_quality", 0.92))
	_grid_mode = clampi(int(cfg.get_value("photo", "grid", 0)), 0, GRID_NAMES.size() - 1)
	_aspect_index = clampi(int(cfg.get_value("photo", "aspect", 0)), 0, ASPECTS.size() - 1)
	_timer_index = clampi(int(cfg.get_value("photo", "timer", 0)), 0, TIMER_OPTIONS.size() - 1)
	_watermark_on = bool(cfg.get_value("photo", "watermark", false))
	_saved_speed = float(cfg.get_value("camera", "speed", -1.0))
	_saved_smoothing = float(cfg.get_value("camera", "smoothing", -1.0))

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("photo", "png", _format_png)
	cfg.set_value("photo", "jpg_quality", _jpg_quality)
	cfg.set_value("photo", "grid", _grid_mode)
	cfg.set_value("photo", "aspect", _aspect_index)
	cfg.set_value("photo", "timer", _timer_index)
	cfg.set_value("photo", "watermark", _watermark_on)
	if free_camera:
		cfg.set_value("camera", "speed", free_camera.move_speed)
		cfg.set_value("camera", "smoothing", free_camera.look_smoothing)
	cfg.save(SETTINGS_PATH)

# ---------- Callbacks ----------

func _on_boost_changed(on: bool) -> void:
	if _boost_btn:
		_boost_btn.set_pressed_no_signal(on)
	if active:
		_toast("Boost " + ("on" if on else "off"), 1.0)

func _on_mode_changed(new_mode: int) -> void:
	if _mode_btn:
		_mode_btn.text = MODE_NAMES[new_mode]
	for i in _mode_segment.size():
		_mode_segment[i].set_pressed_no_signal(i == new_mode)
	if active:
		_toast(MODE_HINTS[new_mode], 3.5)

func _on_fov_changed(value: float) -> void:
	if free_camera:
		free_camera.fov = value

func _on_roll_changed(value: float) -> void:
	if free_camera:
		free_camera.roll_deg = value

func _on_speed_changed(value: float) -> void:
	if free_camera:
		free_camera.move_speed = value

func _on_smooth_changed(value: float) -> void:
	if free_camera:
		free_camera.look_smoothing = value

func _on_collision_toggled(on: bool) -> void:
	if free_camera:
		free_camera.collision_enabled = on

func _on_time_changed(value: float) -> void:
	_time_scale = value
	if free_camera and not free_camera.is_world_paused():
		Engine.time_scale = value

func _on_freeze_toggled(on: bool) -> void:
	_freeze_btn.text = "FROZEN" if on else "LIVE"
	_time_slider.editable = not on
	if free_camera:
		free_camera.set_world_paused(on)
	Engine.time_scale = 1.0 if on else _time_scale
	if active:
		_toast("World frozen" if on else "World running", 1.2)

func _on_mode_pressed() -> void:
	var next := (free_camera.mode + 1) % 3
	if next != MobileFreeCamera.Mode.FREE and free_camera.target == null:
		next = MobileFreeCamera.Mode.FREE
	free_camera.set_mode(next as MobileFreeCamera.Mode)

func _on_mode_segment(index: int) -> void:
	if free_camera:
		free_camera.set_mode(index as MobileFreeCamera.Mode)

func _on_aim_pressed() -> void:
	if free_camera:
		free_camera.aim_at_target()

func _on_level_pressed() -> void:
	_set_slider(_roll_slider, 0.0)
	_on_roll_changed(0.0)

func _on_dof_toggled(on: bool) -> void:
	_dof_on = on
	_apply_dof()

func _on_dof_distance_changed(value: float) -> void:
	_dof_distance = value
	_apply_dof()

func _on_dof_amount_changed(value: float) -> void:
	_dof_amount = value
	_apply_dof()

func _on_focus_car_pressed() -> void:
	if free_camera == null:
		return
	var distance := free_camera.autofocus_distance()
	if distance <= 0.0:
		distance = free_camera.distance_to_target()
	if distance <= 0.0:
		_toast("Nothing to focus on", 1.5)
		return
	_dof_distance = clampf(distance, 1.0, 80.0)
	_toast("Focused at %.1f m" % _dof_distance, 1.5)
	_set_slider(_dof_distance_slider, _dof_distance)
	_dof_on = true
	_dof_toggle.set_pressed_no_signal(true)
	_update_toggle_text(_dof_toggle, true)
	_apply_dof()

func _on_reset_all_pressed() -> void:
	if free_camera == null:
		return
	if is_instance_valid(_prev_camera):
		free_camera.fov = _prev_camera.fov
		_set_slider(_fov_slider, _prev_camera.fov)
	_on_level_pressed()
	_on_reset_fx_pressed()
	_dof_on = false
	_dof_toggle.set_pressed_no_signal(false)
	_update_toggle_text(_dof_toggle, false)
	_apply_dof()
	_toast("Reset", 1.0)

func _on_fx_changed(value: float, key: String) -> void:
	_fx[key] = value
	for button in _filter_buttons:
		button.set_pressed_no_signal(false)
	_update_fx()

func _on_preset_pressed(index: int) -> void:
	var preset_name: String = FILTER_PRESETS.keys()[index]
	_fx = FX_DEFAULTS.duplicate()
	var preset: Dictionary = FILTER_PRESETS[preset_name]
	for key in preset:
		_fx[key] = preset[key]
	for key in _fx_sliders:
		_set_slider(_fx_sliders[key], _fx[key])
	_update_fx()

func _on_reset_fx_pressed() -> void:
	_on_preset_pressed(0)
	_filter_buttons[0].set_pressed_no_signal(true)

func _on_grid_chosen(index: int) -> void:
	_grid_mode = index
	_grid_view.queue_redraw()

func _on_aspect_chosen(index: int) -> void:
	_aspect_index = index
	_frame_view.queue_redraw()
	_grid_view.queue_redraw()
	_update_watermark()

func _on_format_chosen(index: int) -> void:
	_format_png = index == 0
	_jpg_slider.editable = not _format_png

func _on_jpg_quality_changed(value: float) -> void:
	_jpg_quality = value

func _on_timer_chosen(index: int) -> void:
	_timer_index = index
	_timer_btn.text = _timer_label()

func _on_timer_pressed() -> void:
	_timer_index = (_timer_index + 1) % TIMER_OPTIONS.size()
	_timer_btn.text = _timer_label()

func _on_watermark_toggled(on: bool) -> void:
	_watermark_on = on
	_update_watermark()

func _on_tune_toggled(on: bool) -> void:
	_panel.visible = on

func _on_tab_pressed(index: int) -> void:
	for i in _pages.size():
		_pages[i].visible = i == index

func _timer_label() -> String:
	var seconds: int = TIMER_OPTIONS[_timer_index]
	return "TIMER\nOFF" if seconds == 0 else "TIMER\n%ds" % seconds

func _update_fx() -> void:
	var material := _fx_rect.material as ShaderMaterial
	var neutral := true
	for key in FX_DEFAULTS:
		var value: float = _fx[key]
		material.set_shader_parameter(key, value)
		if not is_equal_approx(value, float(FX_DEFAULTS[key])):
			neutral = false
	_fx_rect.visible = not neutral

func _update_watermark() -> void:
	if _watermark == null:
		return
	_watermark.visible = _watermark_on
	_watermark.text = "%s  %s" % [watermark_text, Time.get_date_string_from_system()]
	_watermark.reset_size()
	var crop := _crop_rect(get_viewport().get_visible_rect().size)
	_watermark.position = crop.end - _watermark.size - Vector2(20.0, 14.0) * ui_scale

func _refresh_ui_state() -> void:
	_set_slider(_fov_slider, free_camera.fov)
	_set_slider(_roll_slider, free_camera.roll_deg)
	_set_slider(_speed_slider, free_camera.move_speed)
	_set_slider(_smooth_slider, free_camera.look_smoothing)
	_set_slider(_time_slider, _time_scale)
	_collision_btn.set_pressed_no_signal(free_camera.collision_enabled)
	_update_toggle_text(_collision_btn, free_camera.collision_enabled)
	var has_target := free_camera.target != null
	for i in range(1, _mode_segment.size()):
		_mode_segment[i].disabled = not has_target
	_aim_btn.disabled = not has_target
	_dof_box.visible = _attrs != null
	var frozen := free_camera.is_world_paused()
	_freeze_btn.set_pressed_no_signal(frozen)
	_freeze_btn.text = "FROZEN" if frozen else "LIVE"
	_time_slider.editable = not frozen
	_boost_btn.set_pressed_no_signal(free_camera.boost_active)
	_mode_btn.text = MODE_NAMES[free_camera.mode]
	for i in _mode_segment.size():
		_mode_segment[i].set_pressed_no_signal(i == free_camera.mode)

# ---------- Overlays ----------

func _make_overlay() -> Control:
	var control := Control.new()
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return control

func _build_overlays() -> void:
	var shader := Shader.new()
	shader.code = FX_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	_fx_rect = ColorRect.new()
	_fx_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_rect.material = material
	_fx_rect.visible = false
	add_child(_fx_rect)

	_frame_view = _make_overlay()
	_frame_view.draw.connect(_draw_frame)
	_frame_view.resized.connect(_frame_view.queue_redraw)
	add_child(_frame_view)

	_watermark = Label.new()
	_watermark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_watermark.add_theme_font_size_override("font_size", int(22.0 * ui_scale))
	_watermark.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_watermark.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_watermark.add_theme_constant_override("shadow_offset_x", 2)
	_watermark.add_theme_constant_override("shadow_offset_y", 2)
	_watermark.visible = _watermark_on
	add_child(_watermark)

func _draw_frame() -> void:
	var size := _frame_view.size
	var crop := _crop_rect(size)
	if crop.size == size:
		return
	var black := Color.BLACK
	_frame_view.draw_rect(Rect2(0.0, 0.0, size.x, crop.position.y), black)
	_frame_view.draw_rect(Rect2(0.0, crop.end.y, size.x, size.y - crop.end.y), black)
	_frame_view.draw_rect(Rect2(0.0, 0.0, crop.position.x, size.y), black)
	_frame_view.draw_rect(Rect2(crop.end.x, 0.0, size.x - crop.end.x, size.y), black)

func _draw_grid() -> void:
	if _grid_mode == 0:
		return
	var crop := _crop_rect(_grid_view.size)
	var colour := Color(1, 1, 1, 0.45)
	var fractions: Array[float] = []
	match _grid_mode:
		1:
			fractions = [1.0 / 3.0, 2.0 / 3.0]
		2:
			fractions = [0.5]
		3:
			fractions = [0.382, 0.618]
	for f in fractions:
		var x := crop.position.x + crop.size.x * f
		var y := crop.position.y + crop.size.y * f
		_grid_view.draw_line(Vector2(x, crop.position.y), Vector2(x, crop.end.y), colour, 2.0)
		_grid_view.draw_line(Vector2(crop.position.x, y), Vector2(crop.end.x, y), colour, 2.0)
	if _grid_mode == 2:
		_grid_view.draw_arc(crop.get_center(), 36.0 * ui_scale, 0.0, TAU, 48, colour, 2.0)

func _draw_joystick() -> void:
	if free_camera == null or not free_camera.has_move_touch():
		return
	var origin := free_camera.get_move_origin()
	var radius := free_camera.joystick_max_radius
	_joy_view.draw_circle(origin, radius, Color(1, 1, 1, 0.07))
	_joy_view.draw_arc(origin, radius, 0.0, TAU, 64, Color(accent_colour, 0.55), 3.0)
	_joy_view.draw_circle(free_camera.get_move_stick(), 34.0 * ui_scale, Color(accent_colour, 0.7))

# ---------- UI building ----------

func _glass(radius: int = 14, alpha: float = 0.78) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.06, 0.09, alpha)
	style.set_corner_radius_all(int(radius * ui_scale))
	style.set_border_width_all(1)
	style.border_color = Color(accent_colour, 0.45)
	style.content_margin_left = 12.0 * ui_scale
	style.content_margin_right = 12.0 * ui_scale
	style.content_margin_top = 8.0 * ui_scale
	style.content_margin_bottom = 8.0 * ui_scale
	return style

func _style_button(button: Button, radius: int = 14) -> void:
	var normal := _glass(radius)
	var hover := _glass(radius)
	hover.bg_color = Color(0.09, 0.13, 0.18, 0.85)
	var pressed := _glass(radius)
	pressed.bg_color = Color(accent_colour, 0.92)
	pressed.border_color = accent_colour
	var disabled := _glass(radius, 0.45)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var dark := Color(0.02, 0.05, 0.08)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", dark)
	button.add_theme_color_override("font_hover_pressed_color", dark)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))

func _make_button(text: String, min_size: Vector2, font_size: int = 22, toggle: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size * ui_scale
	button.focus_mode = Control.FOCUS_NONE
	button.toggle_mode = toggle
	button.add_theme_font_size_override("font_size", int(font_size * ui_scale))
	_style_button(button)
	return button

func _make_label(text: String, font_size: int = 18, colour: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", int(font_size * ui_scale))
	label.add_theme_color_override("font_color", colour)
	return label

func _place(control: Control, preset: Control.LayoutPreset) -> void:
	control.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)

func _add_header(parent: Control, text: String) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 6.0 * ui_scale)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)
	parent.add_child(_make_label(text, 16, accent_colour))

func _get_grabber() -> GradientTexture2D:
	if _grab_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.92, 1.0])
		gradient.colors = PackedColorArray([accent_colour, accent_colour, Color(accent_colour, 0.0)])
		_grab_texture = GradientTexture2D.new()
		_grab_texture.gradient = gradient
		_grab_texture.fill = GradientTexture2D.FILL_RADIAL
		_grab_texture.fill_from = Vector2(0.5, 0.5)
		_grab_texture.fill_to = Vector2(1.0, 0.5)
		_grab_texture.width = int(40.0 * ui_scale)
		_grab_texture.height = int(40.0 * ui_scale)
	return _grab_texture

func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.18)
	track.set_corner_radius_all(4)
	track.content_margin_top = 4.0
	track.content_margin_bottom = 4.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = accent_colour
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 4.0
	fill.content_margin_bottom = 4.0
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	for icon_name in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(icon_name, _get_grabber())

func _add_slider(parent: Control, title: String, min_value: float, max_value: float, step: float, value: float, on_change: Callable, format: String = "%.2f") -> HSlider:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	var name_label := _make_label(title, 17)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label := _make_label(format % value, 17, accent_colour)
	head.add_child(name_label)
	head.add_child(value_label)

	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.set_value_no_signal(value)
	slider.custom_minimum_size = Vector2(0.0, 40.0 * ui_scale)
	slider.focus_mode = Control.FOCUS_NONE
	_style_slider(slider)
	slider.set_meta("value_label", value_label)
	slider.set_meta("format", format)
	slider.value_changed.connect(_on_slider_value.bind(value_label, format))
	slider.value_changed.connect(on_change)

	row.add_child(head)
	row.add_child(slider)
	parent.add_child(row)
	return slider

func _on_slider_value(value: float, label: Label, format: String) -> void:
	label.text = format % value

func _set_slider(slider: HSlider, value: float) -> void:
	if slider == null:
		return
	slider.set_value_no_signal(value)
	var label := slider.get_meta("value_label") as Label
	label.text = (slider.get_meta("format") as String) % value

func _make_toggle(title: String, on: bool, on_change: Callable) -> Button:
	var button := _make_button("", Vector2(0.0, 52.0), 19, true)
	button.set_meta("title", title)
	button.set_pressed_no_signal(on)
	_update_toggle_text(button, on)
	button.toggled.connect(_on_toggle_changed.bind(button))
	button.toggled.connect(on_change)
	return button

func _on_toggle_changed(on: bool, button: Button) -> void:
	_update_toggle_text(button, on)

func _update_toggle_text(button: Button, on: bool) -> void:
	button.text = "%s: %s" % [button.get_meta("title"), "ON" if on else "OFF"]

func _add_action(parent: Control, text: String, on_press: Callable) -> Button:
	var button := _make_button(text, Vector2(0.0, 52.0), 19)
	button.pressed.connect(on_press)
	parent.add_child(button)
	return button

func _add_segment(parent: Control, options: Array, current: int, on_choose: Callable) -> Array[Button]:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", int(6.0 * ui_scale))
	row.add_theme_constant_override("v_separation", int(6.0 * ui_scale))
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	for i in options.size():
		var button := _make_button(str(options[i]), Vector2(0.0, 48.0), 18, true)
		button.button_group = group
		button.set_pressed_no_signal(i == current)
		button.pressed.connect(on_choose.bind(i))
		row.add_child(button)
		buttons.append(button)
	parent.add_child(row)
	return buttons

func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ui_theme:
		_ui.theme = ui_theme
	add_child(_ui)

	_grid_view = _make_overlay()
	_grid_view.draw.connect(_draw_grid)
	_grid_view.resized.connect(_grid_view.queue_redraw)
	_ui.add_child(_grid_view)
	_joy_view = _make_overlay()
	_joy_view.draw.connect(_draw_joystick)
	_ui.add_child(_joy_view)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_margin)
	_layout = Control.new()
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(_layout)

	_build_top_bars()
	_build_bottom_bar()
	_build_panel()

	_toast_panel = PanelContainer.new()
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", _glass(12, 0.8))
	_toast_panel.modulate.a = 0.0
	_toast_label = _make_label("", 20)
	_toast_label.custom_minimum_size = Vector2(520.0 * ui_scale, 0.0)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_panel.add_child(_toast_label)
	_layout.add_child(_toast_panel)
	_place(_toast_panel, Control.PRESET_CENTER_TOP)

	_countdown_label = _make_label("", 160)
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_countdown_label.add_theme_constant_override("shadow_offset_x", 4)
	_countdown_label.add_theme_constant_override("shadow_offset_y", 4)
	_countdown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_countdown_label.visible = false
	_ui.add_child(_countdown_label)

	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	add_child(_flash)

func _build_top_bars() -> void:
	_top_right = HBoxContainer.new()
	_top_right.add_theme_constant_override("separation", int(10.0 * ui_scale))
	_tune_btn = _make_button("TUNE", Vector2(120.0, 76.0), 22, true)
	_tune_btn.toggled.connect(_on_tune_toggled)
	_exit_btn = _make_button("X", Vector2(76.0, 76.0), 30)
	_exit_btn.pressed.connect(exit)
	_top_right.add_child(_tune_btn)
	_top_right.add_child(_exit_btn)
	_layout.add_child(_top_right)
	_place(_top_right, Control.PRESET_TOP_RIGHT)

	_top_left = HBoxContainer.new()
	_top_left.add_theme_constant_override("separation", int(10.0 * ui_scale))
	_mode_btn = _make_button("FREE", Vector2(112.0, 76.0), 20)
	_mode_btn.pressed.connect(_on_mode_pressed)
	_freeze_btn = _make_button("FROZEN", Vector2(128.0, 76.0), 20, true)
	_freeze_btn.toggled.connect(_on_freeze_toggled)
	_boost_btn = _make_button("BOOST", Vector2(112.0, 76.0), 20, true)
	_boost_btn.toggled.connect(_on_boost_toggled)
	_top_left.add_child(_mode_btn)
	_top_left.add_child(_freeze_btn)
	_top_left.add_child(_boost_btn)
	_layout.add_child(_top_left)
	_place(_top_left, Control.PRESET_TOP_LEFT)

func _on_boost_toggled(on: bool) -> void:
	if free_camera and free_camera.boost_active != on:
		free_camera.toggle_boost()

func _build_bottom_bar() -> void:
	_bottom_bar = HBoxContainer.new()
	_bottom_bar.add_theme_constant_override("separation", int(24.0 * ui_scale))
	_bottom_bar.alignment = BoxContainer.ALIGNMENT_CENTER

	_timer_btn = _make_button(_timer_label(), Vector2(120.0, 84.0), 18)
	_timer_btn.pressed.connect(_on_timer_pressed)
	_bottom_bar.add_child(_timer_btn)

	_shutter = Button.new()
	_shutter.custom_minimum_size = Vector2(120.0, 120.0) * ui_scale
	_shutter.focus_mode = Control.FOCUS_NONE
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color(1, 1, 1, 0.96)
	ring.set_corner_radius_all(int(60.0 * ui_scale))
	ring.set_border_width_all(int(10.0 * ui_scale))
	ring.border_color = Color(0.02, 0.05, 0.08, 0.45)
	var ring_pressed := ring.duplicate() as StyleBoxFlat
	ring_pressed.bg_color = accent_colour
	_shutter.add_theme_stylebox_override("normal", ring)
	_shutter.add_theme_stylebox_override("hover", ring)
	_shutter.add_theme_stylebox_override("pressed", ring_pressed)
	_shutter.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_shutter.pressed.connect(capture)
	_bottom_bar.add_child(_shutter)

	_thumb = TextureRect.new()
	_thumb.custom_minimum_size = Vector2(120.0, 84.0) * ui_scale
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thumb.modulate.a = 0.0
	_bottom_bar.add_child(_thumb)

	_layout.add_child(_bottom_bar)
	_place(_bottom_bar, Control.PRESET_CENTER_BOTTOM)

func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _glass(18, 0.86))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	_layout.add_child(_panel)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(8.0 * ui_scale))
	_panel.add_child(box)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", int(6.0 * ui_scale))
	var tab_group := ButtonGroup.new()
	for i in 3:
		var tab := _make_button(["CAMERA", "LOOK", "FRAME"][i], Vector2(0.0, 52.0), 17, true)
		tab.button_group = tab_group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.set_pressed_no_signal(i == 0)
		tab.pressed.connect(_on_tab_pressed.bind(i))
		tab_row.add_child(tab)
		_tab_buttons.append(tab)
	box.add_child(tab_row)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)

	var pages_box := VBoxContainer.new()
	pages_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages_box)
	for i in 3:
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", int(6.0 * ui_scale))
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.visible = i == 0
		pages_box.add_child(page)
		_pages.append(page)

	_build_camera_page(_pages[0] as VBoxContainer)
	_build_look_page(_pages[1] as VBoxContainer)
	_build_frame_page(_pages[2] as VBoxContainer)

	var reset_all := _make_button("RESET ALL", Vector2(0.0, 52.0), 19)
	reset_all.pressed.connect(_on_reset_all_pressed)
	box.add_child(reset_all)

func _build_camera_page(page: VBoxContainer) -> void:
	_add_header(page, "CAMERA MODE")
	_mode_segment = _add_segment(page, MODE_NAMES, 0, _on_mode_segment)
	_aim_btn = _add_action(page, "AIM AT CAR", _on_aim_pressed)

	_add_header(page, "LENS")
	_fov_slider = _add_slider(page, "Field of view", fov_min, fov_max, 1.0, 75.0, _on_fov_changed, "%.0f°")
	_roll_slider = _add_slider(page, "Roll", -45.0, 45.0, 0.5, 0.0, _on_roll_changed, "%+.1f°")
	_add_action(page, "LEVEL HORIZON", _on_level_pressed)

	_add_header(page, "MOVEMENT")
	_speed_slider = _add_slider(page, "Speed", 2.0, 60.0, 1.0, 12.0, _on_speed_changed, "%.0f")
	_smooth_slider = _add_slider(page, "Look smoothing", 0.0, 30.0, 1.0, 16.0, _on_smooth_changed, "%.0f")
	_collision_btn = _make_toggle("Collision", true, _on_collision_toggled)
	page.add_child(_collision_btn)

	_add_header(page, "TIME")
	_time_slider = _add_slider(page, "Slow motion (when live)", slowmo_min, 1.0, 0.05, 1.0, _on_time_changed, "%.2fx")

	_dof_box = VBoxContainer.new()
	_dof_box.add_theme_constant_override("separation", int(6.0 * ui_scale))
	page.add_child(_dof_box)
	_add_header(_dof_box, "DEPTH OF FIELD")
	_dof_toggle = _make_toggle("Depth of field", false, _on_dof_toggled)
	_dof_box.add_child(_dof_toggle)
	_dof_distance_slider = _add_slider(_dof_box, "Focus distance", 1.0, 80.0, 0.5, _dof_distance, _on_dof_distance_changed, "%.1f m")
	_dof_amount_slider = _add_slider(_dof_box, "Blur amount", 0.01, 0.3, 0.005, _dof_amount, _on_dof_amount_changed, "%.3f")
	_focus_car_btn = _add_action(_dof_box, "AUTO FOCUS", _on_focus_car_pressed)
	_dof_box.visible = false

func _build_look_page(page: VBoxContainer) -> void:
	_add_header(page, "FILTERS")
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", int(6.0 * ui_scale))
	chips.add_theme_constant_override("v_separation", int(6.0 * ui_scale))
	var group := ButtonGroup.new()
	var names: Array = FILTER_PRESETS.keys()
	for i in names.size():
		var chip := _make_button(str(names[i]), Vector2(0.0, 48.0), 18, true)
		chip.button_group = group
		chip.set_pressed_no_signal(i == 0)
		chip.pressed.connect(_on_preset_pressed.bind(i))
		chips.add_child(chip)
		_filter_buttons.append(chip)
	page.add_child(chips)

	_add_header(page, "ADJUST")
	for row in FX_SLIDERS:
		var key: String = row[0]
		_fx_sliders[key] = _add_slider(page, row[1], row[2], row[3], row[4], _fx[key], _on_fx_changed.bind(key), row[5])
	_add_action(page, "RESET LOOK", _on_reset_fx_pressed)

func _build_frame_page(page: VBoxContainer) -> void:
	_add_header(page, "GUIDES")
	_add_segment(page, GRID_NAMES, _grid_mode, _on_grid_chosen)

	_add_header(page, "ASPECT RATIO")
	var aspect_names: Array = []
	for entry in ASPECTS:
		aspect_names.append(entry[0])
	_add_segment(page, aspect_names, _aspect_index, _on_aspect_chosen)

	_add_header(page, "OUTPUT")
	_add_segment(page, ["PNG", "JPG"], 0 if _format_png else 1, _on_format_chosen)
	_jpg_slider = _add_slider(page, "JPG quality", 0.5, 1.0, 0.01, _jpg_quality, _on_jpg_quality_changed, "%.2f")
	_jpg_slider.editable = not _format_png
	_add_segment(page, ["No timer", "3 sec", "10 sec"], _timer_index, _on_timer_chosen)
	page.add_child(_make_toggle("Watermark", _watermark_on, _on_watermark_toggled))

func _on_viewport_resized() -> void:
	if _margin == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var insets := _safe_insets()
	var pad := int(16.0 * ui_scale)
	_margin.add_theme_constant_override("margin_left", pad + int(insets.x))
	_margin.add_theme_constant_override("margin_top", pad + int(insets.y))
	_margin.add_theme_constant_override("margin_right", pad + int(insets.z))
	_margin.add_theme_constant_override("margin_bottom", pad + int(insets.w))
	_panel.offset_left = -minf(400.0 * ui_scale, viewport_size.x * 0.45)
	_panel.offset_right = 0.0
	_panel.offset_top = _top_right.get_combined_minimum_size().y + 12.0 * ui_scale
	_panel.offset_bottom = 0.0
	_frame_view.queue_redraw()
	_grid_view.queue_redraw()
	_update_watermark()

# ---------- Feedback ----------

func _toast(text: String, seconds: float) -> void:
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_label.text = text
	_toast_panel.reset_size()
	_place(_toast_panel, Control.PRESET_CENTER_TOP)
	_toast_panel.modulate.a = 1.0

	_toast_tween = create_tween().set_ignore_time_scale(true)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.4)

func _play_flash() -> void:
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()

	_flash.modulate.a = 0.6

	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, 0.25)
