extends Control

signal retry_pressed
signal garage_pressed
signal menu_pressed

@export var button_lockout: float = 0.8

const CYAN: Color = Color(0.0, 0.83, 1.0)
const GREEN: Color = Color(0.4, 1.0, 0.5)
const DARK: Color = Color(0.02, 0.06, 0.1, 1.0)
const TEXT_DIM: Color = Color(1, 1, 1, 0.6)

const MEDAL_DISPLAY: Dictionary = {
	"gold": {"icon": "🥇", "text": "GOLD", "color": Color(1.0, 0.84, 0.2)},
	"silver": {"icon": "🥈", "text": "SILVER", "color": Color(0.78, 0.8, 0.85)},
	"bronze": {"icon": "🥉", "text": "BRONZE", "color": Color(0.85, 0.52, 0.22)},
	"none": {"icon": "🏁", "text": "FINISHED", "color": Color(0.0, 0.83, 1.0)},
}

var _tag: Label
var _medal_text: Label
var _record: Label
var _badge: PanelContainer
var _badge_icon: Label
var _time_label: Label
var _best_label: Label
var _position_row: HBoxContainer
var _position_value: Label
var _laps_box: VBoxContainer
var _reward_label: Label
var _wallet_label: Label
var _retry_button: Button
var _garage_button: Button
var _menu_button: Button
var _buttons: Array[Button] = []
var _tween: Tween

func _ready() -> void:
	visible = true
	_build_ui()
	Garage.currency_changed.connect(_on_currency_changed)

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
	var disabled: StyleBoxFlat
	var text_color: Color
	if filled:
		normal = _box(CYAN, CYAN, 2, 14, 12)
		hover = _box(CYAN.lightened(0.2), CYAN.lightened(0.2), 2, 14, 12)
		pressed = _box(CYAN.darkened(0.25), CYAN.darkened(0.25), 2, 14, 12)
		disabled = _box(Color(CYAN, 0.35), Color(CYAN, 0.35), 2, 14, 12)
		text_color = DARK
	else:
		normal = _box(Color(0.0, 0.83, 1.0, 0.08), CYAN, 2, 14, 12)
		hover = _box(Color(0.0, 0.83, 1.0, 0.2), CYAN, 2, 14, 12)
		pressed = _box(Color(0.0, 0.83, 1.0, 0.32), CYAN, 2, 14, 12)
		disabled = _box(Color(0.0, 0.83, 1.0, 0.04), Color(CYAN, 0.35), 2, 14, 12)
		text_color = CYAN
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(c, text_color)
	btn.add_theme_color_override("font_disabled_color", Color(text_color, 0.45))
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.focus_mode = Control.FOCUS_NONE

func _label(text: String, size: int, color: Color = Color(1, 1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.05, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(0.035, 0.075, 0.12, 0.96), Color(0.0, 0.83, 1.0, 0.55), 2, 24, 28))
	center.add_child(card)
	
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 32)
	card.add_child(row)
	
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(left)
	_badge = PanelContainer.new()
	_badge.custom_minimum_size = Vector2(170, 170)
	_badge.pivot_offset = Vector2(85, 85)
	left.add_child(_badge)
	_badge_icon = _label("🏁", 80)
	_badge_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_badge.add_child(_badge_icon)
	left.add_theme_constant_override("separation", 14)
	_laps_box = VBoxContainer.new()
	_laps_box.add_theme_constant_override("separation", 2)
	_laps_box.custom_minimum_size = Vector2(170, 0)
	left.add_child(_laps_box)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(440, 0)
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)

	_tag = _label("RACE COMPLETE", 16, CYAN)
	right.add_child(_tag)
	_medal_text = _label("FINISHED", 46)
	right.add_child(_medal_text)
	_record = _label("★  NEW RECORD", 16, Color(1.0, 0.84, 0.2))
	_record.visible = false
	right.add_child(_record)
	right.add_child(_caption("TOTAL TIME"))
	_time_label = _label("00:00.00", 40)
	right.add_child(_time_label)
	
	var best_row := HBoxContainer.new()
	best_row.add_theme_constant_override("separation", 10)
	right.add_child(best_row)
	best_row.add_child(_caption("BEST LAP"))
	_best_label = _label("00:00.00", 20, CYAN)
	best_row.add_child(_best_label)
	_position_row = HBoxContainer.new()
	_position_row.add_theme_constant_override("separation", 10)
	_position_row.visible = false
	right.add_child(_position_row)
	_position_row.add_child(_caption("POSITION"))
	_position_value = _label("", 20, CYAN)
	_position_row.add_child(_position_value)

	var line := ColorRect.new()
	line.color = Color(0.0, 0.83, 1.0, 0.3)
	line.custom_minimum_size = Vector2(0, 2)
	right.add_child(line)

	right.add_child(_caption("REWARD"))
	_reward_label = _label("+ $0", 34, GREEN)
	right.add_child(_reward_label)

	_wallet_label = _label("BALANCE  $ 0", 18, TEXT_DIM)
	right.add_child(_wallet_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	right.add_child(buttons)

	_retry_button = _make_button("RETRY", true, buttons)
	_garage_button = _make_button("GARAGE", false, buttons)
	_menu_button = _make_button("MENU", false, buttons)
	_retry_button.pressed.connect(func() -> void: retry_pressed.emit())
	_garage_button.pressed.connect(func() -> void: garage_pressed.emit())
	_menu_button.pressed.connect(func() -> void: menu_pressed.emit())

func _caption(text: String) -> Label:
	var l := _label(text, 14, TEXT_DIM)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _make_button(text: String, filled: bool, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 58)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(b, filled)
	parent.add_child(b)
	_buttons.append(b)
	return b

func show_results(result: Dictionary) -> void:
	var medal: String = String(result.get("medal", "none"))
	var display: Dictionary = MEDAL_DISPLAY.get(medal, MEDAL_DISPLAY["none"])
	var color: Color = display["color"]
	var total_time: float = float(result.get("total_time", 0.0))
	var best_lap: float = float(result.get("best_lap", 0.0))
	var reward: int = int(result.get("reward", 0))

	_badge.add_theme_stylebox_override("panel", _box(Color(color, 0.12), color, 4, 85, 0))
	_badge_icon.text = String(display["icon"])
	_medal_text.text = String(display["text"])
	_medal_text.add_theme_color_override("font_color", color)
	_record.visible = bool(result.get("new_record", false))

	var track_name: String = String(result.get("track_name", ""))
	_tag.text = "RACE COMPLETE" if track_name == "" else "RACE COMPLETE  ·  " + track_name.to_upper()

	_best_label.text = _format_time(best_lap) if (best_lap > 0.0 and best_lap < 1.0e9) else "--:--.--"
	_time_label.text = _format_time(0.0)
	_reward_label.text = "+ $0"
	
	var place: int = int(result.get("position", 0))
	var racers: int = int(result.get("total_racers", 0))
	_position_row.visible = place > 0
	if place > 0:
		_position_value.text = "%d / %d" % [place, racers] if racers > 0 else str(place)
	_fill_laps(result.get("lap_times", []), best_lap)
	var wallet_end: int = Garage.currency
	var wallet_start: int = maxi(wallet_end - reward, 0)
	_set_wallet(wallet_start)
	
	visible = true
	modulate.a = 0.0
	_badge.scale = Vector2.ZERO
	for b in _buttons:
		b.disabled = true
	
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.3)
	_tween.tween_property(_badge, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_method(func(v: float) -> void: _time_label.text = _format_time(v), 0.0, total_time, 0.7)
	_tween.tween_method(func(v: float) -> void: _reward_label.text = "+ $%s" % _format_number(int(v)), 0.0, float(reward), 0.6)
	_tween.parallel().tween_method(func(v: float) -> void: _set_wallet(int(v)), float(wallet_start), float(wallet_end), 0.6)
	get_tree().create_timer(button_lockout).timeout.connect(_unlock_buttons)
	
func _fill_laps(lap_times: Variant, best_lap: float) -> void:
	for child in _laps_box.get_children():
		_laps_box.remove_child(child)
		child.queue_free()
	if not (lap_times is Array) or (lap_times as Array).size() < 2:
		return  # a single lap is already shown as the total time
	var times: Array = lap_times
	for i in mini(times.size(), 6):
		var t: float = float(times[i])
		var is_best: bool = absf(t - best_lap) < 0.0005
		var row := HBoxContainer.new()
		var name_label := _label("LAP %d" % (i + 1), 14, CYAN if is_best else TEXT_DIM)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		row.add_child(_label(_format_time(t), 14, CYAN if is_best else Color(1, 1, 1, 0.85)))
		_laps_box.add_child(row)

func _unlock_buttons() -> void:
	for b in _buttons:
		b.disabled = false

func _on_currency_changed(new_amount: int) -> void:
	_set_wallet(new_amount)

func _set_wallet(amount: int) -> void:
	_wallet_label.text = "BALANCE  $ %s" % _format_number(amount)

func _format_time(t: float) -> String:
	var whole: int = int(t)
	var minutes: int = whole / 60
	var seconds: int = whole % 60
	var millis: int = int((t - whole) * 100)
	return "%02d:%02d.%02d" % [minutes, seconds, millis]

func _format_number(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i != 0:
			out = "," + out
	return out
