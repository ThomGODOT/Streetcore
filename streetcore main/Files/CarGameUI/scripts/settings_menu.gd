extends Control

@onready var preset_option: OptionButton = %PresetOption
@onready var resolution_scale_slider: HSlider = %ResolutionScaleSlider
@onready var resolution_scale_value: Label = %ResolutionScaleValue
@onready var aa_option: OptionButton = %AAOption
@onready var shadow_option: OptionButton = %ShadowOption
@onready var view_distance_slider: HSlider = %ViewDistanceSlider
@onready var view_distance_value: Label = %ViewDistanceValue
@onready var vsync_toggle: CheckButton = %VSyncToggle
@onready var fps_option: OptionButton = %FPSOption
@onready var bloom_toggle: CheckButton = %BloomToggle
@onready var ssao_toggle: CheckButton = %SSAOToggle
@onready var reflections_toggle: CheckButton = %ReflectionsToggle
@onready var motion_blur_toggle: CheckButton = %MotionBlurToggle
@onready var fov_slider: HSlider = %FOVSlider
@onready var fov_value: Label = %FOVValue
@onready var brightness_slider: HSlider = %BrightnessSlider
@onready var back_button: Button = %BackButton
@onready var apply_button: Button = %ApplyButton
@onready var reset_button: Button = %ResetButton

@onready var reset_progress_button: Button = %ResetProgressButton
@onready var reset_confirm_overlay: Control = %ResetConfirmOverlay
@onready var reset_cancel_button: Button = %ResetCancelButton
@onready var reset_confirm_button: Button = %ResetConfirmButton
@onready var reset_done_label: Label = %ResetDoneLabel

@onready var tabs: TabContainer = %Tabs
@onready var nav_quality: Button = %NavQuality
@onready var nav_display: Button = %NavDisplay
@onready var nav_effects: Button = %NavEffects
@onready var nav_camera: Button = %NavCamera
@onready var nav_more: Button = %NavMore
@onready var fps_stat_label: Label = %FpsStatLabel
@onready var scale_stat_label: Label = %ScaleStatLabel
@onready var hardware_label: Label = %HardwareLabel
@onready var brightness_value: Label = %BrightnessValue
@onready var preset_pills: HBoxContainer = %PresetPills
@onready var fps_pills: HBoxContainer = %FPSPills
@onready var aa_prev: Button = %AAPrevButton
@onready var aa_next: Button = %AANextButton
@onready var aa_value: Label = %AAValueLabel
@onready var shadow_prev: Button = %ShadowPrevButton
@onready var shadow_next: Button = %ShadowNextButton
@onready var shadow_value: Label = %ShadowValueLabel

const FPS_OPTIONS := [0, 30, 60, 90, 120, 144]

signal back_pressed

var _stat_timer: float = 0.0
var _stat_color: Color = Color(0, 0, 0, 0)
var _apply_token: int = 0
var _fade_tween: Tween

# WEATHER: these rows are created in code next to the Bloom toggle (no .tscn edit needed).
var weather_option: OptionButton
var weather_pills: HBoxContainer
var lightning_toggle: CheckButton

func _ready() -> void:
	_populate_options()
	_load_current_into_ui()
	_connect_signals()
	_setup_nav()

	hardware_label.text = "Detected: " + GraphicsSettings.get_hardware_report()
	_update_stats()

	reset_confirm_overlay.visible = false
	reset_done_label.visible = false
	visibility_changed.connect(func() -> void:
		if visible:
			_fade_in(self, 0.22)
	)

func _fade_in(node: Control, time: float) -> void:
	if node == null:
		return
	if node == self and _fade_tween != null:
		_fade_tween.kill()
	node.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", 1.0, time)
	if node == self:
		_fade_tween = tw

func _setup_nav() -> void:
	var group := ButtonGroup.new()
	var buttons: Array[Button] = [nav_quality, nav_display, nav_effects, nav_camera, nav_more]
	for i in range(buttons.size()):
		var b: Button = buttons[i]
		b.toggle_mode = true
		b.button_group = group
		var idx: int = i
		b.pressed.connect(func() -> void:
			tabs.current_tab = idx
			_fade_in(tabs.get_current_tab_control(), 0.18)
		)
	nav_quality.button_pressed = true
	tabs.current_tab = 0

func _process(delta: float) -> void:
	if not visible:
		return
	_stat_timer -= delta
	if _stat_timer > 0.0:
		return
	_stat_timer = 0.25
	_update_stats()

func _update_stats() -> void:
	var fps: int = int(Engine.get_frames_per_second())
	var target: float = float(GraphicsSettings.max_fps) if GraphicsSettings.max_fps > 0 else 60.0
	var c: Color = Color(0.4, 1.0, 0.5)
	if fps < target * 0.6:
		c = Color(1.0, 0.4, 0.35)
	elif fps < target * 0.9:
		c = Color(1.0, 0.8, 0.3)
	fps_stat_label.text = "%d FPS" % fps
	if c != _stat_color:
		_stat_color = c
		fps_stat_label.add_theme_color_override("font_color", c)
	scale_stat_label.text = "Render scale %d%%" % int(round(get_viewport().scaling_3d_scale * 100.0))

func _populate_options() -> void:
	preset_option.clear()
	preset_option.add_item("Low", GraphicsSettings.QualityPreset.LOW)
	preset_option.add_item("Mid", GraphicsSettings.QualityPreset.MEDIUM)
	preset_option.add_item("High", GraphicsSettings.QualityPreset.HIGH)
	preset_option.add_item("Ultra", GraphicsSettings.QualityPreset.ULTRA)
	preset_option.add_item("Custom", GraphicsSettings.QualityPreset.CUSTOM)

	aa_option.clear()
	var aa_names := {
		GraphicsSettings.AAMode.OFF: "Off",
		GraphicsSettings.AAMode.FXAA: "FXAA",
		GraphicsSettings.AAMode.MSAA_2X: "MSAA 2x",
		GraphicsSettings.AAMode.MSAA_4X: "MSAA 4x",
		GraphicsSettings.AAMode.MSAA_8X: "MSAA 8x",
		GraphicsSettings.AAMode.TAA: "TAA",
	}
	for mode: int in GraphicsSettings.supported_aa_modes():
		aa_option.add_item(aa_names[mode], mode)

	shadow_option.clear()
	shadow_option.add_item("Off", GraphicsSettings.ShadowQuality.OFF)
	shadow_option.add_item("Low", GraphicsSettings.ShadowQuality.LOW)
	shadow_option.add_item("Medium", GraphicsSettings.ShadowQuality.MEDIUM)
	shadow_option.add_item("High", GraphicsSettings.ShadowQuality.HIGH)

	fps_option.clear()
	for f in FPS_OPTIONS:
		fps_option.add_item("Unlimited" if f == 0 else str(f) + " FPS", f)

	_build_weather_rows() # WEATHER

# WEATHER ---------------------------------------------------------------
## The outermost VBoxContainer of the tab that holds the Bloom toggle (the Effects list).
func _find_effects_list() -> VBoxContainer:
	var found: VBoxContainer = null
	var n: Node = bloom_toggle.get_parent()
	while n != null and n != tabs:
		if n is VBoxContainer:
			found = n as VBoxContainer
		n = n.get_parent()
	return found

func _build_weather_rows() -> void:
	var host: VBoxContainer = _find_effects_list()
	if host == null:
		push_warning("SettingsMenu: could not find the Effects list, weather rows skipped.")
		return

	var header := Label.new()
	header.text = "WEATHER & SKY"
	header.add_theme_color_override("font_color", Color(0.0, 0.83, 1.0, 1.0))
	host.add_child(header)

	var title := Label.new()
	title.text = "Weather quality"
	host.add_child(title)

	# Hidden OptionButton holds the real state, the pills are just the look (same trick as the other rows).
	weather_option = OptionButton.new()
	weather_option.visible = false
	weather_option.add_item("Low", GraphicsSettings.WeatherQuality.LOW)
	weather_option.add_item("Mid", GraphicsSettings.WeatherQuality.MEDIUM)
	weather_option.add_item("High", GraphicsSettings.WeatherQuality.HIGH)
	weather_option.add_item("Ultra", GraphicsSettings.WeatherQuality.ULTRA)
	host.add_child(weather_option)

	weather_pills = HBoxContainer.new()
	weather_pills.add_theme_constant_override("separation", 8)
	host.add_child(weather_pills)

	var hint := Label.new()
	hint.text = "Clouds, rain, snow, storms and the night sky. Turn it down if rain makes the game stutter."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	host.add_child(hint)

	lightning_toggle = CheckButton.new()
	lightning_toggle.text = "Lightning flashes"
	host.add_child(lightning_toggle)

func _load_current_into_ui() -> void:
	var gs := GraphicsSettings

	_select_by_id(preset_option, gs.quality_preset)
	_select_by_id(aa_option, gs.anti_aliasing)
	_select_by_id(shadow_option, gs.shadow_quality)
	fps_option.select(_fps_index(gs.max_fps))

	resolution_scale_slider.set_value_no_signal(gs.resolution_scale)
	view_distance_slider.set_value_no_signal(gs.view_distance)
	fov_slider.set_value_no_signal(gs.fov)
	brightness_slider.set_value_no_signal(gs.brightness)

	vsync_toggle.set_pressed_no_signal(gs.vsync_enabled)
	bloom_toggle.set_pressed_no_signal(gs.bloom_enabled)
	ssao_toggle.set_pressed_no_signal(gs.ssao_enabled)
	reflections_toggle.set_pressed_no_signal(gs.reflections_enabled)
	motion_blur_toggle.set_pressed_no_signal(gs.motion_blur_enabled)

	_refresh_labels()
	_build_segmented_pills(preset_option, preset_pills, true)
	_build_segmented_pills(fps_option, fps_pills)
	_sync_arrow_cycler(aa_option, aa_value)
	_sync_arrow_cycler(shadow_option, shadow_value)

	if weather_option != null: # WEATHER
		_select_by_id(weather_option, gs.weather_quality)
		lightning_toggle.set_pressed_no_signal(gs.lightning_flashes_enabled)
		_build_segmented_pills(weather_option, weather_pills)

func _select_by_id(option: OptionButton, id: int) -> void:
	option.select(maxi(option.get_item_index(id), 0))

func _fps_index(value: int) -> int:
	var exact: int = FPS_OPTIONS.find(value)
	if exact >= 0:
		return exact
	if value <= 0:
		return 0
	var best: int = 1
	var best_diff: int = 1000000
	for i in range(1, FPS_OPTIONS.size()):
		var f: int = FPS_OPTIONS[i]
		var diff: int = absi(f - value)
		if diff < best_diff:
			best = i
			best_diff = diff
	return best

func _connect_signals() -> void:
	preset_option.item_selected.connect(_on_preset_selected)
	resolution_scale_slider.value_changed.connect(_on_custom_value_changed)
	aa_option.item_selected.connect(_on_custom_value_changed)
	shadow_option.item_selected.connect(_on_custom_value_changed)
	# The arrow cyclers only showed the value from when the menu opened; keep their labels in step.
	aa_option.item_selected.connect(func(_i: int) -> void: _sync_arrow_cycler(aa_option, aa_value))
	shadow_option.item_selected.connect(func(_i: int) -> void: _sync_arrow_cycler(shadow_option, shadow_value))
	view_distance_slider.value_changed.connect(_on_custom_value_changed)
	vsync_toggle.toggled.connect(_on_pref_changed)
	fps_option.item_selected.connect(_on_pref_changed)
	bloom_toggle.toggled.connect(_on_custom_value_changed)
	ssao_toggle.toggled.connect(_on_custom_value_changed)
	reflections_toggle.toggled.connect(_on_custom_value_changed)
	motion_blur_toggle.toggled.connect(_on_pref_changed)
	fov_slider.value_changed.connect(_on_pref_changed)
	brightness_slider.value_changed.connect(_on_pref_changed)
	if weather_option != null: # WEATHER: quality is part of the presets, flashes are a personal preference
		weather_option.item_selected.connect(_on_custom_value_changed)
		lightning_toggle.toggled.connect(_on_pref_changed)

	back_button.pressed.connect(_on_back_pressed)
	apply_button.pressed.connect(_on_apply_pressed)
	reset_button.pressed.connect(_on_reset_pressed)

	reset_progress_button.pressed.connect(_on_reset_progress_pressed)
	reset_cancel_button.pressed.connect(_on_reset_cancel_pressed)
	reset_confirm_button.pressed.connect(_on_reset_confirm_pressed)

	aa_prev.pressed.connect(func() -> void: _cycle_option(aa_option, -1))
	aa_next.pressed.connect(func() -> void: _cycle_option(aa_option, 1))
	shadow_prev.pressed.connect(func() -> void: _cycle_option(shadow_option, -1))
	shadow_next.pressed.connect(func() -> void: _cycle_option(shadow_option, 1))

func _on_preset_selected(_index: int) -> void:
	var preset: int = preset_option.get_selected_id()
	if preset == GraphicsSettings.QualityPreset.CUSTOM:
		return
	GraphicsSettings.apply_quality_preset(preset)
	_load_current_into_ui()

## FPS limit, VSync, FOV, brightness and motion blur are not part of any preset, so they must not flip it to Custom
## (Custom changes shadow distance and shader quality).
func _on_pref_changed(_v = null) -> void:
	_refresh_labels()

func _on_custom_value_changed(_v = null) -> void:
	GraphicsSettings.mark_custom()
	_select_by_id(preset_option, GraphicsSettings.QualityPreset.CUSTOM)
	_sync_pills(preset_option, preset_pills)
	_refresh_labels()

func _refresh_labels() -> void:
	resolution_scale_value.text = "%d%%" % round(resolution_scale_slider.value * 100)
	view_distance_value.text = "%dm" % int(view_distance_slider.value)
	fov_value.text = "%d°" % int(fov_slider.value)
	brightness_value.text = "%d%%" % int(round(brightness_slider.value * 100.0))

# ---------------------------------------------------------------------------
# Segmented-pill / arrow-cycler visuals (purely cosmetic - real state stays
# in the hidden OptionButtons, so all of _apply_ui_to_settings() etc. above
# needed zero changes).
# ---------------------------------------------------------------------------

func _pill_style(active: bool, hover: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(16)
	sb.set_border_width_all(1)
	if active:
		sb.bg_color = Color(0.0, 0.83, 1.0, 0.9)
		sb.border_color = Color(0.0, 0.83, 1.0, 1.0)
	else:
		sb.bg_color = Color(1, 1, 1, 0.09 if hover else 0.04)
		sb.border_color = Color(1, 1, 1, 0.25 if hover else 0.15)
	return sb

func _auto_pill_style(pressed: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.corner_radius_top_left = 18
	sb.corner_radius_top_right = 18
	sb.corner_radius_bottom_left = 18
	sb.corner_radius_bottom_right = 18
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(1.0, 0.62, 0.12, 1.0)
	sb.bg_color = Color(1.0, 0.62, 0.12, 0.45 if pressed else 0.16)
	return sb

func _build_segmented_pills(option: OptionButton, container: HBoxContainer, with_auto: bool = false) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
	if with_auto:
		# AUTO is an action, not a stored setting: it detects this phone and applies the best preset.
		var auto_btn := Button.new()
		auto_btn.text = "⚡ AUTO"
		auto_btn.focus_mode = Control.FOCUS_NONE
		auto_btn.custom_minimum_size = Vector2(0, 44)
		auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		auto_btn.add_theme_stylebox_override("normal", _auto_pill_style(false))
		auto_btn.add_theme_stylebox_override("hover", _auto_pill_style(false))
		auto_btn.add_theme_stylebox_override("pressed", _auto_pill_style(true))
		auto_btn.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3, 1.0))
		auto_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.85, 0.5, 1.0))
		auto_btn.pressed.connect(func() -> void:
			GraphicsSettings.apply_auto_preset()
			_load_current_into_ui()
			hardware_label.text = "Detected: " + GraphicsSettings.get_hardware_report()
		)
		container.add_child(auto_btn)
	var group := ButtonGroup.new()
	var dark := Color(0.02, 0.05, 0.08, 1)
	for i in option.item_count:
		var btn := Button.new()
		btn.text = option.get_item_text(i)
		btn.toggle_mode = true
		btn.button_group = group
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0, 44)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.set_meta("idx", i)
		btn.add_theme_stylebox_override("normal", _pill_style(false))
		btn.add_theme_stylebox_override("hover", _pill_style(false, true))
		btn.add_theme_stylebox_override("pressed", _pill_style(true))
		btn.add_theme_stylebox_override("hover_pressed", _pill_style(true))
		btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 0.9))
		btn.add_theme_color_override("font_pressed_color", dark)
		btn.add_theme_color_override("font_hover_pressed_color", dark)
		btn.set_pressed_no_signal(i == option.selected)
		var idx := i
		btn.pressed.connect(func() -> void:
			option.select(idx)
			option.item_selected.emit(idx)
		)
		container.add_child(btn)

## Pill look is driven by each button's pressed state, so just move the pressed flag.
func _sync_pills(option: OptionButton, container: HBoxContainer) -> void:
	for child in container.get_children():
		var b := child as Button
		if b != null and b.has_meta("idx"):
			b.set_pressed_no_signal(int(b.get_meta("idx")) == option.selected)

func _sync_arrow_cycler(option: OptionButton, value_label: Label) -> void:
	if option.selected >= 0:
		value_label.text = option.get_item_text(option.selected)

func _cycle_option(option: OptionButton, direction: int) -> void:
	if option.item_count == 0:
		return
	var idx: int = wrapi(option.selected + direction, 0, option.item_count)
	option.select(idx)
	option.item_selected.emit(idx)

func _apply_ui_to_settings() -> void:
	var gs := GraphicsSettings
	gs.resolution_scale = resolution_scale_slider.value
	gs.anti_aliasing = aa_option.get_selected_id()
	gs.shadow_quality = shadow_option.get_selected_id()
	gs.view_distance = view_distance_slider.value
	gs.vsync_enabled = vsync_toggle.button_pressed
	gs.max_fps = FPS_OPTIONS[fps_option.selected]
	gs.bloom_enabled = bloom_toggle.button_pressed
	gs.ssao_enabled = ssao_toggle.button_pressed
	gs.reflections_enabled = reflections_toggle.button_pressed
	gs.motion_blur_enabled = motion_blur_toggle.button_pressed
	gs.fov = fov_slider.value
	gs.brightness = brightness_slider.value
	if weather_option != null: # WEATHER
		gs.weather_quality = weather_option.get_selected_id()
		gs.lightning_flashes_enabled = lightning_toggle.button_pressed

func _on_apply_pressed() -> void:
	_apply_ui_to_settings()
	GraphicsSettings.apply_all()
	GraphicsSettings.save_settings()

	apply_button.text = "Applied ✓"
	_apply_token += 1
	var token: int = _apply_token
	await get_tree().create_timer(1.0).timeout
	if token == _apply_token and is_inside_tree():
		apply_button.text = "SAVE & APPLY"

func _on_reset_pressed() -> void:
	GraphicsSettings.reset_to_defaults()
	_load_current_into_ui()

func _on_back_pressed() -> void:
	_apply_ui_to_settings()
	GraphicsSettings.apply_all()
	GraphicsSettings.save_settings()
	_apply_token += 1
	apply_button.text = "SAVE & APPLY"
	back_pressed.emit()
	visible = false

func _on_reset_progress_pressed() -> void:
	reset_confirm_overlay.visible = true
	reset_done_label.visible = false

func _on_reset_cancel_pressed() -> void:
	reset_confirm_overlay.visible = false

func _on_reset_confirm_pressed() -> void:
	Garage.reset_all()
	PlayerCars.reset_all()
	TrackRecords.reset_all()
	
	reset_confirm_overlay.visible = false
	reset_done_label.visible = true
	await get_tree().create_timer(1.5).timeout
	if is_inside_tree():
		reset_done_label.visible = false
