class_name MenuStyle
extends RefCounted

enum Kind { GLASS, ACCENT, DANGER }

static var accent: Color = Color(1.0, 0.47, 0.10)
static var haptics_enabled: bool = true
static var _texture_cache: Dictionary = {}

static func _box(background: Color, border: Color, shadow: bool = true) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(14)
	box.content_margin_left = 20.0
	box.content_margin_right = 20.0
	box.content_margin_top = 14.0
	box.content_margin_bottom = 14.0
	if shadow:
		box.shadow_color = Color(0, 0, 0, 0.35)
		box.shadow_size = 12
		box.shadow_offset = Vector2(0, 5)
	return box

static func apply_banner(panel: PanelContainer) -> void:
	var box := _box(Color(0.04, 0.05, 0.08, 0.55), Color(1, 1, 1, 0.18))
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", box)

static func apply_card(panel: PanelContainer, padding: float = 24.0) -> void:
	var box := _box(Color(0.04, 0.05, 0.08, 0.55), Color(1, 1, 1, 0.18))
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	panel.add_theme_stylebox_override("panel", box)

static func apply_progress_bar(bar: ProgressBar) -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = Color(1, 1, 1, 0.10)
	background.border_color = Color(1, 1, 1, 0.22)
	background.set_border_width_all(1)
	background.set_corner_radius_all(9)
	var fill := StyleBoxFlat.new()
	fill.bg_color = accent
	fill.set_corner_radius_all(9)
	fill.shadow_color = Color(accent, 0.45)
	fill.shadow_size = 8
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	bar.show_percentage = false

static func _circle_texture(diameter: int, fill: Color, ring: Color = Color(0, 0, 0, 0)) -> ImageTexture:
	var key: String = "circle_%d_%s_%s" % [diameter, fill.to_html(true), ring.to_html(true)]
	if _texture_cache.has(key):
		return _texture_cache[key]
	var image := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var center := Vector2(diameter, diameter) * 0.5
	var radius: float = diameter * 0.5 - 1.0
	for y in range(diameter):
		for x in range(diameter):
			var distance: float = Vector2(x + 0.5, y + 0.5).distance_to(center)
			var coverage: float = clampf(radius - distance + 0.5, 0.0, 1.0)
			if coverage <= 0.0:
				continue
			var color: Color = fill
			if ring.a > 0.0 and distance > radius - 4.0:
				color = ring
			color.a *= coverage
			image.set_pixel(x, y, color)
	var texture := ImageTexture.create_from_image(image)
	_texture_cache[key] = texture
	return texture

static func _switch_texture(is_on: bool) -> ImageTexture:
	var key: String = "switch_%s_%s" % [is_on, accent.to_html(true)]
	if _texture_cache.has(key):
		return _texture_cache[key]
	var width: int = 64
	var height: int = 34
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var track_color: Color = accent if is_on else Color(1, 1, 1, 0.22)
	var knob_center := Vector2(width - height * 0.5 if is_on else height * 0.5, height * 0.5)
	var track_radius: float = height * 0.5 - 1.0
	var knob_radius: float = height * 0.5 - 5.0
	for y in range(height):
		for x in range(width):
			var point := Vector2(x + 0.5, y + 0.5)
			var nearest_x: float = clampf(point.x, height * 0.5, width - height * 0.5)
			var track_distance: float = point.distance_to(Vector2(nearest_x, height * 0.5))
			var track_coverage: float = clampf(track_radius - track_distance + 0.5, 0.0, 1.0)
			var color := Color(track_color.r, track_color.g, track_color.b, track_color.a * track_coverage)
			var knob_coverage: float = clampf(knob_radius - point.distance_to(knob_center) + 0.5, 0.0, 1.0)
			if knob_coverage > 0.0:
				color = color.lerp(Color.WHITE, knob_coverage)
			image.set_pixel(x, y, color)
	var texture := ImageTexture.create_from_image(image)
	_texture_cache[key] = texture
	return texture

static func apply_row(panel: PanelContainer, background: Color = Color(1, 1, 1, 0.07), border: Color = Color(1, 1, 1, 0.12)) -> void:
	var box := _box(background, border, false)
	box.content_margin_left = 18.0
	box.content_margin_right = 18.0
	box.content_margin_top = 10.0
	box.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", box)

static func apply_section_title(label: Label) -> void:
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", accent)

static func apply_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.16)
	track.set_corner_radius_all(4)
	track.content_margin_top = 4.0
	track.content_margin_bottom = 4.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = accent
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 4.0
	fill.content_margin_bottom = 4.0
	var fill_highlight := StyleBoxFlat.new()
	fill_highlight.bg_color = accent.lightened(0.15)
	fill_highlight.set_corner_radius_all(4)
	fill_highlight.content_margin_top = 4.0
	fill_highlight.content_margin_bottom = 4.0
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_highlight)
	slider.add_theme_icon_override("grabber", _circle_texture(34, Color.WHITE, accent))
	slider.add_theme_icon_override("grabber_highlight", _circle_texture(34, Color.WHITE, accent.lightened(0.2)))
	slider.add_theme_icon_override("grabber_disabled", _circle_texture(34, Color(1, 1, 1, 0.4)))
	slider.custom_minimum_size.y = maxf(slider.custom_minimum_size.y, 40.0)
	slider.focus_mode = Control.FOCUS_NONE

static func apply_toggle(check: CheckButton, font_size: int = 22) -> void:
	check.add_theme_icon_override("checked", _switch_texture(true))
	check.add_theme_icon_override("unchecked", _switch_texture(false))
	check.add_theme_icon_override("checked_disabled", _switch_texture(true))
	check.add_theme_icon_override("unchecked_disabled", _switch_texture(false))
	var normal := _box(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.12), false)
	var hover := _box(Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.16), false)
	check.add_theme_stylebox_override("normal", normal)
	check.add_theme_stylebox_override("pressed", normal)
	check.add_theme_stylebox_override("hover", hover)
	check.add_theme_stylebox_override("hover_pressed", hover)
	check.add_theme_stylebox_override("disabled", normal)
	check.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	check.add_theme_font_size_override("font_size", font_size)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		check.add_theme_color_override(color_name, Color.WHITE)
	check.add_theme_constant_override("h_separation", 16)
	check.focus_mode = Control.FOCUS_NONE

static func apply_option(option: OptionButton, font_size: int = 22) -> void:
	apply_tile(option, Kind.GLASS, font_size)
	option.alignment = HORIZONTAL_ALIGNMENT_LEFT
	option.add_theme_constant_override("h_separation", 12)
	var popup := option.get_popup()
	var panel := _box(Color(0.06, 0.07, 0.10, 0.97), Color(1, 1, 1, 0.25))
	panel.content_margin_left = 8.0
	panel.content_margin_right = 8.0
	panel.content_margin_top = 8.0
	panel.content_margin_bottom = 8.0
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(accent, 0.35)
	hover.set_corner_radius_all(8)
	popup.add_theme_stylebox_override("panel", panel)
	popup.add_theme_stylebox_override("hover", hover)
	popup.add_theme_font_size_override("font_size", font_size)
	popup.add_theme_constant_override("v_separation", 16)
	popup.add_theme_color_override("font_color", Color.WHITE)
	popup.add_theme_color_override("font_hover_color", Color.WHITE)

static func apply_tile(button: Button, kind: Kind = Kind.GLASS, font_size: int = 30) -> void:
	var normal_bg: Color
	var hover_bg: Color
	var pressed_bg: Color
	var border: Color
	match kind:
		Kind.ACCENT:
			normal_bg = accent
			hover_bg = accent.lightened(0.12)
			pressed_bg = accent.darkened(0.2)
			border = accent.lightened(0.4)
		Kind.DANGER:
			normal_bg = Color(0.95, 0.25, 0.22, 0.30)
			hover_bg = Color(0.95, 0.25, 0.22, 0.45)
			pressed_bg = Color(0.95, 0.25, 0.22, 0.60)
			border = Color(1.0, 0.5, 0.45, 0.55)
		_:
			normal_bg = Color(1, 1, 1, 0.16)
			hover_bg = Color(1, 1, 1, 0.26)
			pressed_bg = Color(1, 1, 1, 0.36)
			border = Color(1, 1, 1, 0.32)

	button.add_theme_stylebox_override("normal", _box(normal_bg, border))
	button.add_theme_stylebox_override("hover", _box(hover_bg, border))
	button.add_theme_stylebox_override("pressed", _box(pressed_bg, border))
	button.add_theme_stylebox_override("hover_pressed", _box(pressed_bg, border))
	button.add_theme_stylebox_override("disabled", _box(Color(1, 1, 1, 0.07), Color(1, 1, 1, 0.12), false))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_font_size_override("font_size", font_size)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	button.focus_mode = Control.FOCUS_NONE
	_connect_press_feedback(button)

static func _connect_press_feedback(button: Button) -> void:
	button.resized.connect(func() -> void:
		button.pivot_offset = button.size * 0.5
	)
	button.button_down.connect(func() -> void:
		var tween := button.create_tween()
		tween.tween_property(button, "scale", Vector2(0.96, 0.96), 0.07).set_trans(Tween.TRANS_SINE)
		if haptics_enabled and OS.has_feature("mobile"):
			Input.vibrate_handheld(18)
	)
	button.button_up.connect(func() -> void:
		var tween := button.create_tween()
		tween.tween_property(button, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)

static func fade_in_stagger(controls: Array, first_delay: float = 0.0, step: float = 0.07) -> void:
	var index: int = 0
	for item in controls:
		var control := item as Control
		if control == null or not control.is_inside_tree() or not control.visible:
			continue
		control.modulate.a = 0.0
		control.pivot_offset = control.size * 0.5
		control.scale = Vector2(0.94, 0.94)
		var delay: float = first_delay + step * float(index)
		var tween := control.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(control, "modulate:a", 1.0, 0.35).set_delay(delay)
		tween.tween_property(control, "scale", Vector2.ONE, 0.45).set_delay(delay)
		index += 1

static func shake(control: Control) -> void:
	control.pivot_offset = control.size * 0.5
	var tween := control.create_tween()
	tween.tween_property(control, "rotation", 0.035, 0.05)
	tween.tween_property(control, "rotation", -0.035, 0.08)
	tween.tween_property(control, "rotation", 0.0, 0.05)

static func get_safe_insets(viewport: Viewport) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var window_size := Vector2(DisplayServer.window_get_size())
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return Vector4.ZERO
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var view_size: Vector2 = viewport.get_visible_rect().size
	var scale_x: float = view_size.x / window_size.x
	var scale_y: float = view_size.y / window_size.y
	var left: float = maxf(safe.position.x, 0.0) * scale_x
	var top: float = maxf(safe.position.y, 0.0) * scale_y
	var right: float = maxf(window_size.x - safe.end.x, 0.0) * scale_x
	var bottom: float = maxf(window_size.y - safe.end.y, 0.0) * scale_y
	return Vector4(left, top, right, bottom)
