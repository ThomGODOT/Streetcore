extends Control

@export var main_menu_scene_path: String = "res://Files/CarGameUI/scenes/ui/MainMenu.tscn"
@export var confirm_window: float = 2.0
@export var hide_quit_on_mobile: bool = true

signal pause_changed(is_paused: bool)

const CYAN: Color = Color(0.0, 0.83, 1.0)
const DARK: Color = Color(0.02, 0.06, 0.1, 1.0)
const DANGER: Color = Color(1.0, 0.42, 0.38)
const TEXT_DIM: Color = Color(1, 1, 1, 0.6)

var ui_buttons: Node
var pause_button: Button
var settings_panel: Control

var _panel: Control
var _card: PanelContainer
var _settings_button: Button
var _armed: Button = null
var _going: bool = false
var _tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ui_buttons = get_node_or_null("../mobile_ctrls")
	settings_panel = get_node_or_null("SettingsPanel") as Control
	if settings_panel != null:
		settings_panel.visible = false
		if settings_panel.has_signal("back_pressed"):
			settings_panel.connect("back_pressed", func() -> void: settings_panel.visible = false)
	
	_build_panel()
	_find_or_build_pause_button()
	pause_button.pressed.connect(_pause)

func _box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 14, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb

func _style_button(btn: Button, accent: Color, filled: bool, font_size: int = 18) -> void:
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	var pressed: StyleBoxFlat
	var text_color: Color
	if filled:
		normal = _box(accent, accent, 2, 14, 12)
		hover = _box(accent.lightened(0.2), accent.lightened(0.2), 2, 14, 12)
		pressed = _box(accent.darkened(0.25), accent.darkened(0.25), 2, 14, 12)
		text_color = DARK
	else:
		normal = _box(Color(accent, 0.08), accent, 2, 14, 12)
		hover = _box(Color(accent, 0.2), accent, 2, 14, 12)
		pressed = _box(Color(accent, 0.32), accent, 2, 14, 12)
		text_color = accent
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(c, text_color)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", pressed)
	btn.focus_mode = Control.FOCUS_NONE

func _make_button(text: String, accent: Color, filled: bool, parent: Control, height: float = 58.0) -> Button:
	var b := Button.new()
	b.text = text
	b.set_meta("label", text)
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(b, accent, filled)
	parent.add_child(b)
	return b

func _label(text: String, size: int, color: Color = Color(1, 1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _build_panel() -> void:
	_panel = Control.new()
	_panel.visible = false
	add_child(_panel)
	move_child(_panel, 0)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.05, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var accent := ColorRect.new()
	accent.color = Color(CYAN, 0.9)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent.custom_minimum_size = Vector2(0, 3)
	_panel.add_child(accent)
	accent.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	accent.offset_bottom = 3.0
	
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(460, 0)
	_card.add_theme_stylebox_override("panel", _box(Color(0.035, 0.075, 0.12, 0.97), Color(0.0, 0.83, 1.0, 0.55), 2, 24, 24))
	_card.resized.connect(func() -> void: _card.pivot_offset = _card.size * 0.5)
	center.add_child(_card)
	
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_card.add_child(col)
	
	var title := _label("PAUSED", 34)
	col.add_child(title)
	var sub := _label("Race is paused", 15, TEXT_DIM)
	col.add_child(sub)
	
	var line := ColorRect.new()
	line.color = Color(CYAN, 0.3)
	line.custom_minimum_size = Vector2(0, 2)
	col.add_child(line)
	
	var resume := _make_button("▶  RESUME", CYAN, true, col, 64.0)
	resume.add_theme_font_size_override("font_size", 22)
	resume.pressed.connect(_resume)
	
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	col.add_child(row1)
	var restart := _make_button("RESTART", CYAN, false, row1)
	_settings_button = _make_button("SETTINGS", CYAN, false, row1)
	
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	col.add_child(row2)
	var menu := _make_button("MAIN MENU", CYAN, false, row2)
	var quit := _make_button("QUIT GAME", DANGER, false, row2)
	
	_settings_button.pressed.connect(_on_settings_pressed)
	_settings_button.visible = settings_panel != null
	_confirmable(restart, _restart)
	_confirmable(menu, _to_menu)
	_confirmable(quit, _quit)
	if hide_quit_on_mobile and OS.has_feature("mobile"):
		quit.visible = false

func _find_or_build_pause_button() -> void:
	pause_button = get_node_or_null("%PauseButton") as Button
	if pause_button != null:
		return
	pause_button = Button.new()
	pause_button.text = "II"
	pause_button.custom_minimum_size = Vector2(64, 56)
	_style_button(pause_button, CYAN, false, 22)
	add_child(pause_button)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 24)

func _confirmable(btn: Button, action: Callable) -> void:
	btn.pressed.connect(func() -> void:
		if _armed == btn:
			_disarm()
			action.call()
		else:
			_disarm()
			_armed = btn
			btn.text = "TAP AGAIN"
			get_tree().create_timer(confirm_window, true, false, true).timeout.connect(func() -> void:
				if _armed == btn:
					_disarm()
			)
	)

func _disarm() -> void:
	if _armed != null and is_instance_valid(_armed):
		_armed.text = String(_armed.get_meta("label", _armed.text))
	_armed = null

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_handle_back()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back()

func _handle_back() -> void:
	if settings_panel != null and settings_panel.visible:
		settings_panel.visible = false
	elif get_tree().paused:
		_resume()
	else:
		_pause()

func _pause() -> void:
	if get_tree().paused or _going:
		return
	get_tree().paused = true
	pause_button.visible = false
	if ui_buttons != null:
		ui_buttons.set("visible", false)
	
	_panel.visible = true
	_card.modulate.a = 0.0
	_card.scale = Vector2(0.92, 0.92)
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_card, "modulate:a", 1.0, 0.18)
	_tween.tween_property(_card, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pause_changed.emit(true)

func _resume() -> void:
	_disarm()
	get_tree().paused = false
	_panel.visible = false
	if settings_panel != null:
		settings_panel.visible = false
	pause_button.visible = true
	if ui_buttons != null:
		ui_buttons.set("visible", true)
	pause_changed.emit(false)

func _on_settings_pressed() -> void:
	_disarm()
	if settings_panel != null:
		settings_panel.visible = true

func _restart() -> void:
	if _going:
		return
	_going = true
	get_tree().paused = false
	get_tree().reload_current_scene()

func _to_menu() -> void:
	if _going:
		return
	_going = true
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_scene_path)

func _quit() -> void:
	get_tree().quit()
