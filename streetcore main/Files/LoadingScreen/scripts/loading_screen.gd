extends Control

enum State { IDLE, LOADING, INSTANTIATING, READY, GOING, FAILED }

@export_group("Timing")
@export var minimum_display_time: float = 0.9
@export var require_tap_to_start: bool = true
@export var tip_interval: float = 4.0

@export_group("Progress")
@export_range(0.5, 1.0, 0.05) var load_share: float = 0.9
@export var creep_rate: float = 4.0
@export var bar_ease: float = 10.0

@export_group("Scenes")
@export var main_menu_scene_path: String = "res://Files/CarGameUI/scenes/ui/MainMenu.tscn"
@export_file("*.jpg", "*.jpeg", "*.png", "*.webp") var background_path: String = "res://Files/Artworks and photos/night.png"

const CYAN: Color = Color(0.0, 0.83, 1.0)
const DARK: Color = Color(0.02, 0.04, 0.08, 1.0)
const TEXT_DIM: Color = Color(1, 1, 1, 0.6)
const ERROR_COLOR: Color = Color(1.0, 0.42, 0.38)

const TIPS: Array = [
	"Checkpoints must be hit in order. No shortcuts.",
	"Upgrade your tires for better cornering grip.",
	"Drag the top of the screen to look around while driving.",
	"Flipped your car? Tap the reset button to recover instantly.",
	"Final Drive upgrades trade acceleration for top speed.",
	"Lift off the throttle before a corner to keep the front tires gripping.",
	"Short on cash? Replay a track you already know and beat your best time.",
]

var _state: State = State.IDLE
var _path: String = ""
var _polling: bool = false
var _load_finished: bool = false
var _min_time_elapsed: bool = false
var _loaded_scene: PackedScene
var _instance: Node
var _target: float = 0.0
var _shown: float = 0.0
var _dot_timer: float = 0.0
var _dot_count: int = 0
var _tip_index: int = -1
var _tip_bag: Array[int] = []
var _fallback_tex: Texture2D

var _hero_base: ColorRect
var _hero_img: TextureRect
var _tag: Label
var _name: Label
var _chips: HBoxContainer
var _tip: Label
var _status: Label
var _percent: Label
var _bar: ProgressBar
var _error_row: HBoxContainer
var _tip_timer: Timer
var _minimum_timer: Timer
var _pulse_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_path = SceneLoader.target_scene_path

	if background_path != "" and ResourceLoader.exists(background_path):
		_fallback_tex = load(background_path) as Texture2D

	_build_ui()
	_fill_info()
	_show_tip(false)

	_tip_timer = Timer.new()
	_tip_timer.wait_time = maxf(tip_interval, 0.1)
	_tip_timer.timeout.connect(_show_tip.bind(true))
	add_child(_tip_timer)
	_tip_timer.start()

	_minimum_timer = Timer.new()
	_minimum_timer.one_shot = true
	_minimum_timer.timeout.connect(_on_min_time)
	add_child(_minimum_timer)

	if _path.is_empty():
		_fail("No track selected.")
		push_error("LoadingScreen: SceneLoader.target_scene_path is empty.")
		return

	_start_load()

func _box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 14, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb

func _style_button(btn: Button, filled: bool) -> void:
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed: StyleBoxFlat
	var text_color: Color
	if filled:
		normal = _box(CYAN, CYAN, 2, 14, 12)
		hover = _box(CYAN.lightened(0.2), CYAN.lightened(0.2), 2, 14, 12)
		pressed = _box(CYAN.darkened(0.25), CYAN.darkened(0.25), 2, 14, 12)
		text_color = DARK
	else:
		normal = _box(Color(0.0, 0.83, 1.0, 0.08), CYAN, 2, 14, 12)
		hover = _box(Color(0.0, 0.83, 1.0, 0.2), CYAN, 2, 14, 12)
		pressed = _box(Color(0.0, 0.83, 1.0, 0.32), CYAN, 2, 14, 12)
		text_color = CYAN
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(c, text_color)
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", pressed)
	btn.focus_mode = Control.FOCUS_NONE

func _gradient_rect(from: Vector2, to: Vector2, c0: Color, c1: Color) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_LINEAR
	gt.fill_from = from
	gt.fill_to = to
	gt.width = 256
	gt.height = 256
	var tr := TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func _build_ui() -> void:
	_hero_base = ColorRect.new()
	_hero_base.color = Color(0.04, 0.09, 0.15, 1.0)
	_hero_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hero_base)
	_hero_base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	_hero_img = TextureRect.new()
	_hero_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hero_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hero_img)
	_hero_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hero_img.resized.connect(func() -> void: _hero_img.pivot_offset = _hero_img.size * 0.5)
	
	var left := _gradient_rect(Vector2(0.0, 0.5), Vector2(0.8, 0.5), Color(DARK, 0.95), Color(DARK, 0.0))
	add_child(left)
	left.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bottom := _gradient_rect(Vector2(0.5, 1.0), Vector2(0.5, 0.35), Color(DARK, 0.97), Color(DARK, 0.0))
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var safe := MarginContainer.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_theme_constant_override("margin_left", 48)
	safe.add_theme_constant_override("margin_right", 48)
	safe.add_theme_constant_override("margin_top", 24)
	safe.add_theme_constant_override("margin_bottom", 28)
	add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 10)
	safe.add_child(col)
	
	var mid := Control.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(mid)
	
	_tag = Label.new()
	_tag.text = "NOW LOADING"
	_tag.add_theme_font_size_override("font_size", 16)
	_tag.add_theme_color_override("font_color", CYAN)
	col.add_child(_tag)
	
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 56)
	_name.clip_text = true
	col.add_child(_name)
	
	_chips = HBoxContainer.new()
	_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips.add_theme_constant_override("separation", 12)
	col.add_child(_chips)
	
	_tip = Label.new()
	_tip.add_theme_font_size_override("font_size", 16)
	_tip.modulate = TEXT_DIM
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.custom_minimum_size = Vector2(0, 48)
	col.add_child(_tip)
	
	var status_row := HBoxContainer.new()
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(status_row)
	
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 22)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(_status)
	
	_percent = Label.new()
	_percent.add_theme_font_size_override("font_size", 22)
	_percent.add_theme_color_override("font_color", CYAN)
	status_row.add_child(_percent)
	
	_bar = ProgressBar.new()
	_bar.max_value = 100.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 0, 5))
	_bar.add_theme_stylebox_override("fill", _box(CYAN, Color(0, 0, 0, 0), 0, 5))
	col.add_child(_bar)
	
	_error_row = HBoxContainer.new()
	_error_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_error_row.add_theme_constant_override("separation", 12)
	_error_row.visible = false
	col.add_child(_error_row)
	var retry := Button.new()
	retry.text = "RETRY"
	retry.custom_minimum_size = Vector2(160, 52)
	_style_button(retry, true)
	retry.pressed.connect(_on_retry_pressed)
	_error_row.add_child(retry)
	var back := Button.new()
	back.text = "<  MENU"
	back.custom_minimum_size = Vector2(160, 52)
	_style_button(back, false)
	back.pressed.connect(_on_back_pressed)
	_error_row.add_child(back)

func _add_chip(caption: String, value: String) -> void:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", _box(Color(0.02, 0.05, 0.09, 0.7), Color(0.0, 0.83, 1.0, 0.5), 1, 12, 10))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	chip.add_child(h)
	var cap := Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", 14)
	cap.modulate = TEXT_DIM
	h.add_child(cap)
	var val := Label.new()
	val.text = value
	val.add_theme_font_size_override("font_size", 18)
	val.add_theme_color_override("font_color", CYAN)
	h.add_child(val)
	_chips.add_child(chip)

func _read_info() -> Dictionary:
	var info: Dictionary = SceneLoader.loading_info
	if not info.is_empty() and String(info.get("path", "")) == _path:
		return info
	if Engine.has_meta("loading_info"):
		var d: Variant = Engine.get_meta("loading_info")
		if d is Dictionary and String(d.get("path", "")) == _path:
			return d
	return {}

func _fill_info() -> void:
	var info: Dictionary = _read_info()
	
	var track_name: String = String(info.get("name", ""))
	if track_name == "":
		track_name = _path.get_file().get_basename().capitalize() if _path != "" else "Track"
	_name.text = track_name.to_upper()
	
	var laps: int = int(info.get("laps", 0))
	if laps > 0:
		_add_chip("LAPS", str(laps))
	
	var extra: Variant = info.get("chips", null)
	if extra is Array:
		for entry: Variant in extra:
			if entry is Dictionary and entry.has("label") and entry.has("value"):
				_add_chip(String(entry["label"]), String(entry["value"]))
	
	var thumb: Texture2D = info.get("thumbnail", null) as Texture2D
	if thumb != null:
		_hero_img.texture = thumb
		_hero_img.modulate.a = 0.0
		create_tween().tween_property(_hero_img, "modulate:a", 1.0, 0.5)
	else:
		_hero_img.texture = _fallback_tex
		_hero_img.modulate.a = 0.3
		
	_hero_img.pivot_offset = _hero_img.size * 0.5
	create_tween().tween_property(_hero_img, "scale", Vector2(1.06, 1.06), 14.0)

func _show_tip(animate: bool = true) -> void:
	if TIPS.is_empty():
		return
	var next: int = _draw_tip_index()
	_tip_index = next
	var text: String = "Tip: " + String(TIPS[next])
	if not animate:
		_tip.text = text
		return
	var tw := create_tween()
	tw.tween_property(_tip, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void: _tip.text = text)
	tw.tween_property(_tip, "modulate:a", 0.6, 0.3)

func _draw_tip_index() -> int:
	if _tip_bag.is_empty():
		for i in TIPS.size():
			_tip_bag.append(i)
		_tip_bag.shuffle()
		if _tip_bag.size() > 1 and _tip_bag[_tip_bag.size() - 1] == _tip_index:
			var last: int = _tip_bag.size() - 1
			var swap: int = _tip_bag[0]
			_tip_bag[0] = _tip_bag[last]
			_tip_bag[last] = swap
	return _tip_bag.pop_back()

func _on_min_time() -> void:
	_min_time_elapsed = true

func _start_load() -> void:
	if _path.is_empty():
		_fail("No track selected.")
		return
	if not ResourceLoader.exists(_path):
		_fail("Track file not found.")
		push_error("LoadingScreen: scene does not exist: %s" % _path)
		return

	_min_time_elapsed = false
	_minimum_timer.start(maxf(minimum_display_time, 0.0))

	var err: Error = ResourceLoader.load_threaded_request(_path)
	if err != OK and err != ERR_BUSY:
		_minimum_timer.stop()
		_fail("Failed to start loading.")
		push_error("LoadingScreen: load_threaded_request failed (%s) for %s" % [err, _path])
		return
	if err == ERR_BUSY:
		var existing_status: int = ResourceLoader.load_threaded_get_status(_path)
		if existing_status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_minimum_timer.stop()
			_fail("Could not begin loading this track.")
			push_error("LoadingScreen: request was busy but no active threaded load exists for %s" % _path)
			return
	
	_state = State.LOADING
	_polling = true
	_load_finished = false
	_target = 0.0
	_shown = 0.0
	_bar.value = 0.0
	_percent.text = "0%"
	_status.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_error_row.visible = false

func _fail(message: String) -> void:
	_state = State.FAILED
	_polling = false
	_status.text = message
	_status.add_theme_color_override("font_color", ERROR_COLOR)
	_percent.text = ""
	_error_row.visible = true

func _process(delta: float) -> void:
	if _state == State.LOADING:
		_dot_timer += delta
		if _dot_timer >= 0.4:
			_dot_timer = 0.0
			_dot_count = (_dot_count + 1) % 4
		_status.text = "LOADING" + ".".repeat(_dot_count)
		_poll_load()
		_creep(delta)
		
	if _state == State.LOADING or _state == State.INSTANTIATING:
		_advance_bar(delta)
	
	if _state == State.LOADING and _load_finished and _min_time_elapsed \
			and _shown >= load_share * 100.0 - 0.5:
		_start_instantiate()

func _creep(delta: float) -> void:
	var cap: float = load_share * 100.0
	if _target < cap:
		_target = minf(cap, _target + creep_rate * delta)

func _advance_bar(delta: float) -> void:
	_shown = lerpf(_shown, _target, 1.0 - exp(-bar_ease * delta))
	if _target >= 100.0 and _shown > 99.9:
		_shown = 100.0
	_bar.value = _shown
	_percent.text = "%d%%" % int(_shown)

func _poll_load() -> void:
	if not _polling:
		return
	var progress: Array = []
	var status: int = ResourceLoader.load_threaded_get_status(_path, progress)
	match status:
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if progress.size() > 0:
				_target = maxf(_target, float(progress[0]) * load_share * 100.0)
		ResourceLoader.THREAD_LOAD_LOADED:
			_polling = false
			_loaded_scene = ResourceLoader.load_threaded_get(_path) as PackedScene
			if _loaded_scene == null:
				_fail("Track failed to load.")
				return
			_target = maxf(_target, load_share * 100.0)
			_load_finished = true
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_polling = false
			_fail("Track failed to load.")
			push_error("LoadingScreen: load failed for %s" % _path)

func _start_instantiate() -> void:
	_state = State.INSTANTIATING
	_status.text = "PREPARING"
	_status.add_theme_color_override("font_color", CYAN)
	
	await get_tree().process_frame
	if _loaded_scene == null:
		_fail("Track scene is not available.")
		push_error("LoadingScreen: attempted to instantiate a null PackedScene for %s" % _path)
		return

	_instance = _loaded_scene.instantiate()
	_loaded_scene = null
	if not is_instance_valid(_instance):
		_fail("Could not prepare this track.")
		push_error("LoadingScreen: instantiate() failed for %s" % _path)
		return
	_target = 100.0

	await get_tree().create_timer(0.15).timeout
	if is_instance_valid(self) and _state == State.INSTANTIATING:
		_become_ready()

func _become_ready() -> void:
	_state = State.READY
	_target = 100.0
	_shown = 100.0
	_bar.value = 100.0
	_percent.text = "100%"
	_tag.text = "READY"
	_tip_timer.stop()
	
	if not require_tap_to_start:
		_go()
		return
	_status.text = "TAP TO START"
	_status.add_theme_color_override("font_color", CYAN)
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_pulse_tween.tween_property(_status, "modulate:a", 0.35, 0.7)
	_pulse_tween.tween_property(_status, "modulate:a", 1.0, 0.7)

func _input(event: InputEvent) -> void:
	if _state == State.FAILED:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_on_back_pressed()
		return
	
	if _state != State.READY:
		return
	
	var tapped: bool = false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		tapped = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventScreenTouch:
		tapped = (event as InputEventScreenTouch).pressed
	elif event is InputEventKey:
		var k := event as InputEventKey
		tapped = k.pressed and not k.echo
	
	if tapped:
		get_viewport().set_input_as_handled()
		_go()

func _go() -> void:
	if _state == State.GOING:
		return
	if not is_instance_valid(_instance):
		_fail("Track is not ready. Please retry.")
		return
	_state = State.GOING
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_tip_timer.stop()
	set_process(false)
	SceneLoader.commit_instance(_instance)

func _on_retry_pressed() -> void:
	if _state == State.GOING:
		return
	if _minimum_timer != null:
		_minimum_timer.stop()
	_instance = null
	_loaded_scene = null
	_dot_count = 0
	_dot_timer = 0.0
	_tag.text = "NOW LOADING"
	_status.text = "PREPARING"
	_status.modulate.a = 1.0
	_percent.text = "0%"
	_bar.value = 0.0
	set_process(true)
	_start_load()

func _on_back_pressed() -> void:
	if _state == State.GOING:
		return
	if main_menu_scene_path.is_empty() or not ResourceLoader.exists(main_menu_scene_path):
		_status.text = "MENU SCENE NOT FOUND"
		_status.add_theme_color_override("font_color", ERROR_COLOR)
		push_error("LoadingScreen: configured main menu scene does not exist: %s" % main_menu_scene_path)
		return
	_state = State.GOING
	_tip_timer.stop()
	_minimum_timer.stop()
	set_process(false)
	SceneLoader.bail_to(main_menu_scene_path)
