extends Control

@export var tracks: Array[TrackEntry] = []
@export var main_menu_scene_path: String = "res://Files/CarGameUI/scenes/ui/MainMenu.tscn"
@export_file("*.jpg", "*.jpeg", "*.png", "*.webp") var background_path: String = "res://Files/Artworks and photos/night.png"

const CYAN: Color = Color(0.0, 0.83, 1.0)
const DARK: Color = Color(0.02, 0.04, 0.08, 1.0)
const TEXT_DIM: Color = Color(1, 1, 1, 0.6)

signal back_pressed

var _entries: Array[TrackEntry] = []
var _sel: int = 0
var _going: bool = false
var _press_x: float = -1.0
var _fallback_tex: Texture2D

const SAFE_BASE := Vector4(48, 24, 48, 24)

var _safe: MarginContainer
var _hero_base: ColorRect
var _hero_img: TextureRect
var _info: VBoxContainer
var _tag: Label
var _name: Label
var _laps_val: Label
var _best_val: Label
var _count: Label
var _race_btn: Button
var _strip: ScrollContainer
var _tiles: Array[Button] = []
var _tween_img: Tween
var _tween_base: Tween
var _tween_info: Tween

func _ready() -> void:
	for t in tracks:
		if t != null:
			_entries.append(t)

	if background_path != "" and ResourceLoader.exists(background_path):
		_fallback_tex = load(background_path) as Texture2D

	_build_hero()
	_build_ui()
	TrackRecords.record_updated.connect(_on_record_updated)

	if _entries.is_empty():
		_name.text = "NO TRACKS YET"
		_laps_val.text = "--"
		_best_val.text = "--:--.--"
		_race_btn.disabled = true
	else:
		_select(int(get_tree().root.get_meta("track_select_last", 0)), false)

func _exit_tree() -> void:
	if TrackRecords.record_updated.is_connected(_on_record_updated):
		TrackRecords.record_updated.disconnect(_on_record_updated)

func _box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 14, margin: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb

func _style_button(btn: Button, filled: bool, font_size: int = 18) -> void:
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
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", pressed)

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

func _accent(i: int) -> Color:
	return Color.from_hsv(fmod(0.55 + i * 0.12, 1.0), 0.55, 0.32)

func _build_hero() -> void:
	_hero_base = ColorRect.new()
	_hero_base.color = DARK
	_hero_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hero_base)
	_hero_base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_hero_img = TextureRect.new()
	_hero_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_hero_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hero_img)
	_hero_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var left := _gradient_rect(Vector2(0.0, 0.5), Vector2(0.8, 0.5), Color(DARK, 0.95), Color(DARK, 0.0))
	add_child(left)
	left.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bottom := _gradient_rect(Vector2(0.5, 1.0), Vector2(0.5, 0.4), Color(DARK, 0.95), Color(DARK, 0.0))
	add_child(bottom)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var swipe := Control.new()
	swipe.mouse_filter = Control.MOUSE_FILTER_STOP
	swipe.gui_input.connect(_on_swipe_input)
	add_child(swipe)
	swipe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _apply_safe_insets() -> void:
	if _safe == null:
		return
	var inset: Vector4 = MenuStyle.get_safe_insets(get_viewport())
	_safe.add_theme_constant_override("margin_left", int(SAFE_BASE.x + inset.x))
	_safe.add_theme_constant_override("margin_top", int(SAFE_BASE.y + inset.y))
	_safe.add_theme_constant_override("margin_right", int(SAFE_BASE.z + inset.z))
	_safe.add_theme_constant_override("margin_bottom", int(SAFE_BASE.w + inset.w))

func _ignore(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _build_ui() -> void:
	var safe := MarginContainer.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe = safe
	_apply_safe_insets()
	get_viewport().size_changed.connect(_apply_safe_insets)

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 14)
	safe.add_child(col)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 16)
	col.add_child(top)

	var back := Button.new()
	back.text = "‹  MENU"
	back.custom_minimum_size = Vector2(130, 52)
	back.focus_mode = Control.FOCUS_NONE
	_style_button(back, false)
	back.pressed.connect(_on_back_pressed)
	top.add_child(back)

	var title := Label.new()
	title.text = "SELECT TRACK"
	title.add_theme_font_size_override("font_size", 26)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(title)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 18)
	_count.modulate = TEXT_DIM
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_count)

	var mid := Control.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(mid)

	_info = VBoxContainer.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info.add_theme_constant_override("separation", 8)
	col.add_child(_info)

	_tag = Label.new()
	_tag.add_theme_font_size_override("font_size", 16)
	_tag.add_theme_color_override("font_color", CYAN)
	_info.add_child(_tag)

	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 56)
	_name.clip_text = true
	_info.add_child(_name)

	var chips := HBoxContainer.new()
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_theme_constant_override("separation", 12)
	_info.add_child(chips)
	_laps_val = _add_chip(chips, "LAPS")
	_best_val = _add_chip(chips, "BEST")

	_race_btn = Button.new()
	_race_btn.text = "▶  RACE NOW"
	_race_btn.custom_minimum_size = Vector2(300, 64)
	_race_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_race_btn.focus_mode = Control.FOCUS_NONE
	_style_button(_race_btn, true, 22)
	_race_btn.pressed.connect(_on_race_pressed)
	_info.add_child(_race_btn)

	_strip = ScrollContainer.new()
	_strip.custom_minimum_size = Vector2(0, 122)
	_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	col.add_child(_strip)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_strip.add_child(row)
	for i in _entries.size():
		var tile := _make_tile(_entries[i], i)
		row.add_child(tile)
		_tiles.append(tile)

func _add_chip(parent: Control, caption: String) -> Label:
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
	val.add_theme_font_size_override("font_size", 18)
	val.add_theme_color_override("font_color", CYAN)
	h.add_child(val)
	parent.add_child(chip)
	return val

func _make_tile(entry: TrackEntry, i: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(190, 108)
	b.focus_mode = Control.FOCUS_NONE
	b.clip_contents = true
	b.pressed.connect(_select.bind(i, true))

	if entry.thumbnail:
		var t := TextureRect.new()
		t.texture = entry.thumbnail
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	else:
		var c := ColorRect.new()
		c.color = _accent(i)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		var num := Label.new()
		num.text = "%02d" % (i + 1)
		num.add_theme_font_size_override("font_size", 40)
		num.add_theme_color_override("font_color", Color(1, 1, 1, 0.25))
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(num)
		num.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(shade)
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_left = 3.0
	shade.offset_right = -3.0
	shade.offset_top = -32.0
	shade.offset_bottom = -3.0

	var lbl := Label.new()
	lbl.text = entry.display_name.to_upper()
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(lbl)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return b

func _select(i: int, animate: bool = true) -> void:
	if _entries.is_empty():
		return
	var new_sel: int = clampi(i, 0, _entries.size() - 1)
	if animate and new_sel == _sel:
		return
	_sel = new_sel
	get_tree().root.set_meta("track_select_last", _sel)
	var e: TrackEntry = _entries[_sel]

	_count.text = "%d / %d" % [_sel + 1, _entries.size()]
	_tag.text = "TRACK %02d" % (_sel + 1)
	_name.text = e.display_name.to_upper()
	_laps_val.text = str(e.laps)
	_refresh_best()
	_refresh_tiles()
	_set_hero(e, animate)

	if animate:
		if _tween_info != null:
			_tween_info.kill()
		_info.modulate.a = 0.0
		_tween_info = create_tween()
		_tween_info.tween_property(_info, "modulate:a", 1.0, 0.3)

	_strip.ensure_control_visible.call_deferred(_tiles[_sel])

func _refresh_tiles() -> void:
	for n in _tiles.size():
		var selected: bool = n == _sel
		var sb: StyleBoxFlat = _box(Color(0, 0, 0, 0), CYAN if selected else Color(1, 1, 1, 0.2), 3 if selected else 2, 12)
		for state in ["normal", "hover", "pressed", "focus"]:
			_tiles[n].add_theme_stylebox_override(state, sb)
		_tiles[n].modulate = Color(1, 1, 1, 1) if selected else Color(1, 1, 1, 0.75)

func _refresh_best() -> void:
	var best: float = TrackRecords.get_best_time(_entries[_sel].id)
	_best_val.text = _format_time(best) if best >= 0.0 else "--:--.--"

func _set_hero(e: TrackEntry, animate: bool) -> void:
	var tex: Texture2D = e.thumbnail if e.thumbnail else _fallback_tex
	var alpha: float = 1.0 if e.thumbnail else 0.3
	var accent: Color = _accent(_sel)
	if _tween_img != null:
		_tween_img.kill()
	if _tween_base != null:
		_tween_base.kill()
	if not animate:
		_hero_img.texture = tex
		_hero_img.modulate.a = alpha
		_hero_base.color = accent
		return
	_tween_img = create_tween()
	_tween_img.tween_property(_hero_img, "modulate:a", 0.0, 0.12)
	_tween_img.tween_callback(func() -> void: _hero_img.texture = tex)
	_tween_img.tween_property(_hero_img, "modulate:a", alpha, 0.3)
	_tween_base = create_tween()
	_tween_base.tween_property(_hero_base, "color", accent, 0.4)

func _on_swipe_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_press_x = mb.position.x
		elif _press_x >= 0.0:
			var dx: float = mb.position.x - _press_x
			_press_x = -1.0
			if absf(dx) > 90.0:
				_select(_sel + (1 if dx < 0.0 else -1), true)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_press_x = st.position.x
		elif _press_x >= 0.0:
			var dx: float = st.position.x - _press_x
			_press_x = -1.0
			if absf(dx) > 90.0:
				_select(_sel + (1 if dx < 0.0 else -1), true)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_right"):
		_select(_sel + 1, true)
	elif event.is_action_pressed("ui_left"):
		_select(_sel - 1, true)

func _on_record_updated(_id: Variant, _time: float) -> void:
	if not _entries.is_empty():
		_refresh_best()

func _on_back_pressed() -> void:
	if _going:
		return
	_going = true
	back_pressed.emit()
	SceneLoader.bail_to(main_menu_scene_path)

func _on_race_pressed() -> void:
	if _going or _entries.is_empty():
		return
	var entry: TrackEntry = _entries[_sel]
	if entry.scene_path.is_empty() or not ResourceLoader.exists(entry.scene_path):
		push_error("TrackSelect: scene_path for '%s' is missing or invalid: %s" % [entry.display_name, entry.scene_path])
		return
	_going = true
	SceneLoader.goto_scene(entry.scene_path, {
		"name": entry.display_name,
		"laps": entry.laps,
		"thumbnail": entry.thumbnail,
	})

@warning_ignore("integer_division")
func _format_time(t: float) -> String:
	var whole: int = int(t)
	var minutes: int = whole / 60
	var seconds: int = whole % 60
	var millis: int = int((t - whole) * 100)
	return "%02d:%02d.%02d" % [minutes, seconds, millis]
