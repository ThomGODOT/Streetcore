extends Control

@export_file("*.tscn") var main_menu_scene_path: String = "res://Files/CarGameUI/scenes/ui/MainMenu.tscn"
@export_file("*.tscn") var test_drive_scene_path: String = ""
@export_range(0.0, 60.0, 1.0) var auto_rotate_speed: float = 14.0
@export var print_material_names: bool = true
@export_range(0.0, 1.0, 0.01) var wheel_drop_ratio: float = 0.45

const CYAN: Color = Color(0.0, 0.83, 1.0)
const ORANGE: Color = Color(1.0, 0.62, 0.12)
const GREEN: Color = Color(0.35, 1.0, 0.5)
const RED: Color = Color(1.0, 0.42, 0.38)

const CATEGORY_LABELS: Dictionary = {
	"engine": "🔧  ENGINE",
	"transmission": "⚙  TRANSMISSION",
	"tires": "🛞  TIRES",
	"brakes": "🛑  BRAKES",
	"weight": "🪶  WEIGHT",
	"turbo": "🌀  TURBO",
}

const STAT_BARS: Array = [
	{"category": "engine", "key": "power_mult", "label": "POWER", "higher_is_better": true},
	{"category": "transmission", "key": "final_drive_mult", "label": "TOP SPEED", "higher_is_better": false},
	{"category": "tires", "key": "grip_mult", "label": "GRIP", "higher_is_better": true},
	{"category": "brakes", "key": "brake_mult", "label": "BRAKING", "higher_is_better": true},
	{"category": "weight", "key": "mass_mult", "label": "LIGHTNESS", "higher_is_better": false},
	{"category": "turbo", "key": "max_psi", "label": "BOOST", "higher_is_better": true},
]

const PI_WEIGHTS: Dictionary = {"engine": 40.0, "transmission": 10.0, "tires": 25.0, "brakes": 15.0, "weight": 10.0, "turbo": 20.0}

const PAINT_COLORS: Array = [
	{"name": "Stock", "color": null},
	{"name": "Race Red", "color": Color(0.80, 0.05, 0.06)},
	{"name": "Sunset", "color": Color(0.95, 0.38, 0.05)},
	{"name": "Gold", "color": Color(0.90, 0.68, 0.10)},
	{"name": "Lime", "color": Color(0.45, 0.85, 0.12)},
	{"name": "Emerald", "color": Color(0.03, 0.45, 0.28)},
	{"name": "Cyan", "color": Color(0.0, 0.70, 0.90)},
	{"name": "Royal", "color": Color(0.05, 0.14, 0.75)},
	{"name": "Violet", "color": Color(0.45, 0.12, 0.80)},
	{"name": "Hot Pink", "color": Color(0.95, 0.15, 0.55)},
	{"name": "Pearl", "color": Color(0.90, 0.90, 0.92)},
	{"name": "Graphite", "color": Color(0.20, 0.21, 0.24)},
	{"name": "Black", "color": Color(0.02, 0.02, 0.025)},
]

class StatBar extends Control:
	var value: float = 0.0:
		set(v):
			value = v
			queue_redraw()
	var preview: float = -1.0:
		set(v):
			preview = v
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(0, 14)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _box(color: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.set_corner_radius_all(6)
		return sb

	func _draw() -> void:
		draw_style_box(_box(Color(1, 1, 1, 0.10)), Rect2(Vector2.ZERO, size))
		if preview > value:
			draw_style_box(_box(Color(0.35, 1.0, 0.5, 0.95)), Rect2(0, 0, maxf(size.x * preview, 8.0), size.y))
		if value > 0.0:
			draw_style_box(_box(Color(0.0, 0.83, 1.0, 1.0)), Rect2(0, 0, maxf(size.x * value, 8.0), size.y))

var _car_ids: Array[String] = []
var _index: int = 0
var _preview_category: String = ""
var _tab: int = 0

var _view: SubViewportContainer
var _viewport: SubViewport
var _pivot: Node3D
var _model: Node3D
var _camera: Camera3D
var _floor: MeshInstance3D
var _ring: MeshInstance3D
var _yaw: float = 30.0
var _yaw_velocity: float = 0.0
var _dragging: bool = false
var _idle: float = 0.0

var _loading_path: String = ""
var _loading_id: String = ""
var _discard_paths: Array[String] = []

var _currency_label: Label
var _name_label: Label
var _desc_label: Label
var _status_label: Label
var _class_badge: Label
var _pi_label: Label
var _counter_label: Label
var _loading_label: Label
var _stat_bars: Dictionary = {}
var _tab_buttons: Array[Button] = []
var _tabs: TabContainer
var _cars_list: VBoxContainer
var _car_rows: Dictionary = {}
var _upgrade_list: VBoxContainer
var _upgrade_rows: Dictionary = {}
var _upgrade_note: Label
var _paint_grid: GridContainer
var _paint_note: Label
var _primary_btn: Button
var _test_btn: Button

func _ready() -> void:
	for id: String in PlayerCars.CAR_CATALOG.keys():
		_car_ids.append(id)
	if _car_ids.is_empty():
		push_error("Showroom: PlayerCars.CAR_CATALOG is empty.")
		return
	_index = maxi(_car_ids.find(PlayerCars.get_selected_car_id()), 0)
	
	_build_background()
	_build_stage()
	_build_ui()

	Garage.currency_changed.connect(func(_c: int) -> void: _refresh_all())
	Garage.upgrade_purchased.connect(func(_id: String, _cat: String, _t: int) -> void: _refresh_all())
	PlayerCars.car_purchased.connect(func(_id: String) -> void: _refresh_all())
	PlayerCars.car_selected.connect(func(_id: String) -> void: _refresh_all())

	_show_car(_index)
	
	var root: Window = get_tree().root
	var start_tab: int = clampi(int(root.get_meta("showroom_start_tab", 0)), 0, _tab_buttons.size() - 1)
	_tab_buttons[start_tab].button_pressed = true
	_set_tab(start_tab)
	if root.has_meta("showroom_return_scene"):
		var back_scene: String = String(root.get_meta("showroom_return_scene"))
		if back_scene != "":
			main_menu_scene_path = back_scene
		root.remove_meta("showroom_return_scene")
	if root.has_meta("showroom_start_tab"):
		root.remove_meta("showroom_start_tab")

func _style(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 16, margin: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb

func _label(text: String, size: int = 16, color: Color = Color(1, 1, 1, 0.95)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l

func _button(text: String, min_size: Vector2, accent: Color = CYAN, filled: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", accent)
	b.add_theme_color_override("font_hover_color", accent)
	b.add_theme_color_override("font_pressed_color", Color(0.02, 0.05, 0.08))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	b.add_theme_stylebox_override("normal", _style(Color(accent, 0.22 if filled else 0.08), accent, 2, 14, 10))
	b.add_theme_stylebox_override("hover", _style(Color(accent, 0.32 if filled else 0.14), accent, 2, 14, 10))
	b.add_theme_stylebox_override("pressed", _style(accent, accent, 2, 14, 10))
	b.add_theme_stylebox_override("disabled", _style(Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.15), 1, 14, 10))
	return b

func _build_background() -> void:
	var bg := TextureRect.new()
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.09, 0.15, 0.25), Color(0.015, 0.025, 0.05)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.55)
	tex.fill_to = Vector2(1.0, 1.0)
	bg.texture = tex
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

func _build_stage() -> void:
	var low: bool = GraphicsSettings.quality_preset == GraphicsSettings.QualityPreset.LOW
	
	_view = SubViewportContainer.new()
	_view.stretch = true
	_view.stretch_shrink = 2 if low else 1
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.gui_input.connect(_on_view_input)
	add_child(_view)
	
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
	_viewport.handle_input_locally = true
	_view.add_child(_viewport)
	
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.34, 0.42)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if GraphicsSettings.reflections_enabled:
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.20, 0.40, 0.80)
		sky_mat.sky_horizon_color = Color(0.75, 0.80, 0.88)
		sky_mat.ground_bottom_color = Color(0.05, 0.06, 0.08)
		sky_mat.ground_horizon_color = Color(0.35, 0.38, 0.45)
		sky.sky_material = sky_mat
		env.sky = sky
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	
	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 32.0
	_viewport.add_child(_camera)
	
	var key := DirectionalLight3D.new()
	key.light_energy = 1.4
	key.light_color = Color(1.0, 0.97, 0.92)
	key.shadow_enabled = false
	_viewport.add_child(key)
	key.look_at_from_position(Vector3(5, 8, 7), Vector3.ZERO, Vector3.UP)
	
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.9
	rim.light_color = Color(0.45, 0.8, 1.0)
	rim.shadow_enabled = false
	_viewport.add_child(rim)
	rim.look_at_from_position(Vector3(-6, 4, -7), Vector3.ZERO, Vector3.UP)

	_pivot = Node3D.new()
	_viewport.add_child(_pivot)
	
	_floor = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.04
	disc.radial_segments = 48
	disc.rings = 1
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.05, 0.06, 0.09)
	floor_mat.roughness = 0.35
	floor_mat.metallic = 0.3
	disc.material = floor_mat
	_floor.mesh = disc
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(_floor)
	
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.985
	torus.outer_radius = 1.0
	torus.rings = 64
	torus.ring_segments = 6
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = CYAN
	torus.material = ring_mat
	_ring.mesh = torus
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(_ring)

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)
	
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)
	
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	
	var back := _button("‹  MENU", Vector2(150, 54))
	back.pressed.connect(_on_back_pressed)
	top.add_child(back)
	
	var title := _label("SHOWROOM", 30)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(title)
	
	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_spacer)
	
	var money := PanelContainer.new()
	money.add_theme_stylebox_override("panel", _style(Color(0, 0, 0, 0.45), Color(CYAN, 0.5), 1, 14, 12))
	_currency_label = _label("$ 0", 24, GREEN)
	money.add_child(_currency_label)
	top.add_child(money)
	
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 16)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mid)
	
	mid.add_child(_build_info_panel())
	
	var center := Control.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(center)
	_build_center(center)
	
	mid.add_child(_build_right_panel())

func _build_info_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(350, 0)
	panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.05, 0.09, 0.82), Color(CYAN, 0.35), 1, 20, 18))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	_class_badge = _label("D", 34, Color(0.02, 0.05, 0.08))
	_class_badge.custom_minimum_size = Vector2(58, 58)
	_class_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_class_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_class_badge)
	var head_text := VBoxContainer.new()
	head_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_text.add_theme_constant_override("separation", 0)
	head.add_child(head_text)
	_pi_label = _label("PI 300", 22, CYAN)
	head_text.add_child(_pi_label)
	_status_label = _label("", 15, Color(1, 1, 1, 0.6))
	head_text.add_child(_status_label)
	
	_name_label = _label("", 30)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_name_label)
	_desc_label = _label("", 14, Color(1, 1, 1, 0.55))
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_desc_label)
	
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap)
	
	for stat: Dictionary in STAT_BARS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := _label(String(stat["label"]), 13, Color(1, 1, 1, 0.7))
		l.custom_minimum_size = Vector2(88, 0)
		row.add_child(l)
		var bar := StatBar.new()
		row.add_child(bar)
		var val := _label("0%", 13, CYAN)
		val.custom_minimum_size = Vector2(44, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(val)
		v.add_child(row)
		_stat_bars[stat["label"]] = {"bar": bar, "value": val}
	
	var legend := _label("Green = what the selected upgrade adds", 12, Color(GREEN, 0.8))
	v.add_child(legend)
	return panel

func _build_center(center: Control) -> void:
	_counter_label = _label("1 / 1", 16, Color(1, 1, 1, 0.55))
	_counter_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_counter_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_counter_label.offset_top = 6
	center.add_child(_counter_label)
	
	_loading_label = _label("LOADING…", 22, Color(CYAN, 0.9))
	_loading_label.set_anchors_preset(Control.PRESET_CENTER)
	_loading_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_loading_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	center.add_child(_loading_label)
	
	var prev := _button("‹", Vector2(64, 72))
	prev.add_theme_font_size_override("font_size", 38)
	prev.anchor_top = 0.5
	prev.anchor_bottom = 0.5
	prev.offset_left = 4
	prev.offset_right = 68
	prev.offset_top = -36
	prev.offset_bottom = 36
	prev.pressed.connect(func() -> void: _step(-1))
	center.add_child(prev)
	
	var next := _button("›", Vector2(64, 72))
	next.add_theme_font_size_override("font_size", 38)
	next.anchor_left = 1.0
	next.anchor_right = 1.0
	next.anchor_top = 0.5
	next.anchor_bottom = 0.5
	next.offset_left = -68
	next.offset_right = -4
	next.offset_top = -36
	next.offset_bottom = 36
	next.pressed.connect(func() -> void: _step(1))
	center.add_child(next)
	
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_top = -64
	bar.offset_bottom = 0
	center.add_child(bar)
	
	_primary_btn = _button("SELECT", Vector2(250, 60), CYAN, true)
	_primary_btn.add_theme_font_size_override("font_size", 22)
	_primary_btn.pressed.connect(_on_primary_pressed)
	bar.add_child(_primary_btn)

	_test_btn = _button("🏁  TEST DRIVE", Vector2(210, 60), ORANGE, true)
	_test_btn.pressed.connect(_on_test_drive_pressed)
	bar.add_child(_test_btn)

func _build_right_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(410, 0)
	panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.05, 0.09, 0.82), Color(CYAN, 0.35), 1, 20, 16))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	v.add_child(tab_row)
	var group := ButtonGroup.new()
	var names: Array[String] = ["CARS", "UPGRADES", "PAINT"]
	for i in range(names.size()):
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 50)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		b.add_theme_color_override("font_pressed_color", CYAN)
		b.add_theme_color_override("font_hover_color", Color(1, 1, 1, 0.9))
		b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, 12, 8))
		b.add_theme_stylebox_override("hover", _style(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 12, 8))
		b.add_theme_stylebox_override("pressed", _style(Color(CYAN, 0.16), CYAN, 2, 12, 8))
		b.add_theme_stylebox_override("hover_pressed", _style(Color(CYAN, 0.16), CYAN, 2, 12, 8))
		var idx: int = i
		b.pressed.connect(func() -> void: _set_tab(idx))
		tab_row.add_child(b)
		_tab_buttons.append(b)
	_tab_buttons[0].button_pressed = true
	
	_tabs = TabContainer.new()
	_tabs.tabs_visible = false
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	v.add_child(_tabs)

	# CARS
	var cars_scroll := ScrollContainer.new()
	cars_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(cars_scroll)
	_cars_list = VBoxContainer.new()
	_cars_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cars_list.add_theme_constant_override("separation", 8)
	cars_scroll.add_child(_cars_list)
	# UPGRADES
	var up_box := VBoxContainer.new()
	up_box.add_theme_constant_override("separation", 8)
	_tabs.add_child(up_box)
	_upgrade_note = _label("", 14, Color(ORANGE, 0.95))
	_upgrade_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	up_box.add_child(_upgrade_note)
	var up_scroll := ScrollContainer.new()
	up_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	up_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	up_box.add_child(up_scroll)
	_upgrade_list = VBoxContainer.new()
	_upgrade_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrade_list.add_theme_constant_override("separation", 8)
	up_scroll.add_child(_upgrade_list)
	# PAINT
	var paint_box := VBoxContainer.new()
	paint_box.add_theme_constant_override("separation", 12)
	_tabs.add_child(paint_box)
	_paint_note = _label("", 14, Color(1, 1, 1, 0.6))
	_paint_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paint_box.add_child(_paint_note)
	_paint_grid = GridContainer.new()
	_paint_grid.columns = 4
	_paint_grid.add_theme_constant_override("h_separation", 10)
	_paint_grid.add_theme_constant_override("v_separation", 10)
	paint_box.add_child(_paint_grid)

	_build_car_rows()
	_build_upgrade_rows()
	_build_paint_swatches()
	return panel

func _build_car_rows() -> void:
	for i in range(_car_ids.size()):
		var id: String = _car_ids[i]
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.add_child(h)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_theme_constant_override("separation", 0)
		texts.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(texts)
		var name_l := _label(String(PlayerCars.get_car_data(id).get("name", id)), 19)
		texts.add_child(name_l)
		var sub_l := _label("", 14, Color(1, 1, 1, 0.55))
		texts.add_child(sub_l)
		var tag := _label("", 16, CYAN)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(tag)
		var idx: int = i
		panel.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_show_car(idx)
		)
		_cars_list.add_child(panel)
		_car_rows[id] = {"panel": panel, "sub": sub_l, "tag": tag}

func _build_upgrade_rows() -> void:
	for category: String in Garage.CATALOG.keys():
		var panel := PanelContainer.new()
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.add_child(v)

		var head := HBoxContainer.new()
		head.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(head)
		var title := _label(String(CATEGORY_LABELS.get(category, category.capitalize())), 18)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		var pips := _label("", 16, CYAN)
		head.add_child(pips)

		var current := _label("", 14, Color(1, 1, 1, 0.6))
		current.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(current)

		var bottom := HBoxContainer.new()
		bottom.add_theme_constant_override("separation", 10)
		bottom.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(bottom)
		var next_l := _label("", 14, Color(1, 1, 1, 0.9))
		next_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		next_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bottom.add_child(next_l)
		var buy := _button("BUY", Vector2(120, 46), GREEN, true)
		var cat: String = category
		buy.pressed.connect(func() -> void: Garage.purchase_next(_viewed_id(), cat))
		bottom.add_child(buy)

		panel.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_preview_category = cat
				_refresh_upgrades()
				_refresh_stats()
		)
		_upgrade_list.add_child(panel)
		_upgrade_rows[category] = {"panel": panel, "pips": pips, "current": current, "next": next_l, "buy": buy}


func _build_paint_swatches() -> void:
	for entry: Dictionary in PAINT_COLORS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(80, 80)
		b.tooltip_text = String(entry["name"])
		var c: Variant = entry["color"]
		if c == null:
			b.text = "STOCK"
			b.add_theme_font_size_override("font_size", 13)
			b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.3), 2, 40, 4))
			b.add_theme_stylebox_override("hover", _style(Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.5), 2, 40, 4))
			b.add_theme_stylebox_override("pressed", _style(Color(1, 1, 1, 0.2), CYAN, 3, 40, 4))
		else:
			b.add_theme_stylebox_override("normal", _style(c, Color(1, 1, 1, 0.25), 2, 40, 4))
			b.add_theme_stylebox_override("hover", _style(c.lightened(0.15), Color(1, 1, 1, 0.6), 2, 40, 4))
			b.add_theme_stylebox_override("pressed", _style(c, CYAN, 4, 40, 4))
		var color_entry: Variant = c
		b.pressed.connect(func() -> void: _on_paint_pressed(color_entry))
		_paint_grid.add_child(b)

func _viewed_id() -> String:
	return _car_ids[_index]

func _step(direction: int) -> void:
	_show_car(wrapi(_index + direction, 0, _car_ids.size()))

func _show_car(index: int) -> void:
	_index = index
	_preview_category = ""
	_counter_label.text = "%d / %d" % [_index + 1, _car_ids.size()]
	_request_preview(_viewed_id())
	_refresh_all()

func _refresh_all() -> void:
	if _car_ids.is_empty():
		return
	var id: String = _viewed_id()
	var data: Dictionary = PlayerCars.get_car_data(id)
	_currency_label.text = "$ %s" % _format_number(Garage.currency)
	_name_label.text = String(data.get("name", id))
	_desc_label.text = String(data.get("description", ""))
	_refresh_stats()
	_refresh_cars_list()
	_refresh_upgrades()
	_refresh_paint()
	_refresh_action()

func _refresh_action() -> void:
	var id: String = _viewed_id()
	var owned: bool = PlayerCars.is_owned(id)
	var selected: bool = PlayerCars.get_selected_car_id() == id
	var price: int = int(PlayerCars.get_car_data(id).get("price", 0))
	if not owned:
		_primary_btn.text = "BUY  $%s" % _format_number(price)
		_primary_btn.disabled = Garage.currency < price
		if _primary_btn.disabled:
			_primary_btn.text = "NEED  $%s" % _format_number(price)
		_status_label.text = "LOCKED  ·  $%s" % _format_number(price)
	elif selected:
		_primary_btn.text = "✓  SELECTED"
		_primary_btn.disabled = true
		_status_label.text = "IN USE"
	else:
		_primary_btn.text = "SELECT"
		_primary_btn.disabled = false
		_status_label.text = "OWNED"
	_test_btn.visible = owned and test_drive_scene_path != ""

func _on_primary_pressed() -> void:
	var id: String = _viewed_id()
	if PlayerCars.is_owned(id):
		PlayerCars.select_car(id)
	else:
		PlayerCars.buy_car(id)

func _on_test_drive_pressed() -> void:
	var id: String = _viewed_id()
	if not PlayerCars.is_owned(id) or test_drive_scene_path == "":
		return
	PlayerCars.select_car(id)
	get_tree().change_scene_to_file(test_drive_scene_path)

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(main_menu_scene_path)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back_pressed()
	elif event.is_action_pressed("ui_left"):
		_step(-1)
	elif event.is_action_pressed("ui_right"):
		_step(1)

func _set_tab(idx: int) -> void:
	_tab = idx
	_tabs.current_tab = idx

func _stock_value(category: String, key: String) -> float:
	var tiers: Array = Garage.CATALOG[category]
	return float(tiers[0].get(key, 1.0))

func _max_tier_value(category: String, key: String) -> float:
	var tiers: Array = Garage.CATALOG[category]
	return float(tiers[tiers.size() - 1].get(key, 1.0))

func _stat_ratio(stat: Dictionary, tier: Dictionary) -> float:
	var category: String = stat["category"]
	var key: String = stat["key"]
	var value: float = float(tier.get(key, 1.0))
	var stock: float = _stock_value(category, key)
	var best: float = _max_tier_value(category, key)
	var ratio: float
	if stat["higher_is_better"]:
		ratio = (value - stock) / maxf(best - stock, 0.0001)
	else:
		ratio = (stock - value) / maxf(stock - best, 0.0001)
	return clampf(ratio, 0.0, 1.0)

func _performance_index(id: String, extra_category: String = "") -> float:
	var total: float = float(PlayerCars.get_car_data(id).get("base_rating", 300))
	for category: String in Garage.CATALOG.keys():
		var tier_count: int = Garage.CATALOG[category].size()
		if tier_count <= 1:
			continue
		var idx: int = Garage.get_owned_tier_index(id, category)
		if category == extra_category:
			idx = mini(idx + 1, tier_count - 1)
		total += float(PI_WEIGHTS.get(category, 10.0)) * float(idx) / float(tier_count - 1)
	return total

func _class_for(pi: float) -> Dictionary:
	if pi < 340.0:
		return {"letter": "D", "color": Color(0.55, 0.65, 0.78)}
	if pi < 400.0:
		return {"letter": "C", "color": Color(0.40, 0.90, 0.45)}
	if pi < 460.0:
		return {"letter": "B", "color": CYAN}
	if pi < 520.0:
		return {"letter": "A", "color": ORANGE}
	return {"letter": "S", "color": Color(1.0, 0.35, 0.55)}

func _refresh_stats() -> void:
	var id: String = _viewed_id()
	var pi: float = _performance_index(id)
	var cls: Dictionary = _class_for(pi)
	_class_badge.text = String(cls["letter"])
	_class_badge.add_theme_stylebox_override("normal", _style(cls["color"], Color(0, 0, 0, 0), 0, 14, 0))
	var pi_text: String = "PI %d" % int(round(pi))
	if _preview_category != "" and Garage.get_next_tier_data(id, _preview_category) != null:
		pi_text += "  →  %d" % int(round(_performance_index(id, _preview_category)))
	_pi_label.text = pi_text
	
	for stat: Dictionary in STAT_BARS:
		var category: String = stat["category"]
		var current_ratio: float = _stat_ratio(stat, Garage.get_tier_data(id, category))
		var preview_ratio: float = -1.0
		if category == _preview_category:
			var next: Variant = Garage.get_next_tier_data(id, category)
			if next != null:
				preview_ratio = _stat_ratio(stat, next)
		var refs: Dictionary = _stat_bars[stat["label"]]
		var bar: StatBar = refs["bar"]
		bar.preview = preview_ratio
		create_tween().tween_property(bar, "value", current_ratio, 0.25)
		var text: String = "%d%%" % int(round(current_ratio * 100.0))
		if preview_ratio > current_ratio:
			text = "+%d" % int(round((preview_ratio - current_ratio) * 100.0))
		(refs["value"] as Label).text = text
		(refs["value"] as Label).add_theme_color_override("font_color", GREEN if preview_ratio > current_ratio else CYAN)

func _refresh_cars_list() -> void:
	var viewed: String = _viewed_id()
	for id: String in _car_rows.keys():
		var refs: Dictionary = _car_rows[id]
		var owned: bool = PlayerCars.is_owned(id)
		var selected: bool = PlayerCars.get_selected_car_id() == id
		var price: int = int(PlayerCars.get_car_data(id).get("price", 0))
		var pi: float = _performance_index(id)
		(refs["sub"] as Label).text = "%s  ·  PI %d" % [String(_class_for(pi)["letter"]), int(round(pi))]
		var tag: Label = refs["tag"]
		if selected:
			tag.text = "✓ IN USE"
			tag.add_theme_color_override("font_color", GREEN)
		elif owned:
			tag.text = "OWNED"
			tag.add_theme_color_override("font_color", CYAN)
		else:
			tag.text = "🔒 $%s" % _format_number(price)
			tag.add_theme_color_override("font_color", ORANGE)
		var is_viewed: bool = id == viewed
		(refs["panel"] as PanelContainer).add_theme_stylebox_override("panel",
			_style(Color(CYAN, 0.14) if is_viewed else Color(1, 1, 1, 0.04), CYAN if is_viewed else Color(0, 0, 0, 0), 2 if is_viewed else 0, 14, 12))

func _refresh_upgrades() -> void:
	var id: String = _viewed_id()
	var owned: bool = PlayerCars.is_owned(id)
	_upgrade_note.text = "" if owned else "🔒  Buy this car to upgrade it."
	_upgrade_note.visible = not owned
	
	for category: String in _upgrade_rows.keys():
		var refs: Dictionary = _upgrade_rows[category]
		var tier_count: int = Garage.CATALOG[category].size()
		var idx: int = Garage.get_owned_tier_index(id, category)
		var pip_text: String = ""
		for i in range(tier_count):
			pip_text += "●" if i <= idx else "○"
		(refs["pips"] as Label).text = pip_text
		
		var current: Dictionary = Garage.get_tier_data(id, category)
		(refs["current"] as Label).text = "%s — %s" % [String(current.get("name", "?")), String(current.get("desc", ""))]
		
		var next: Variant = Garage.get_next_tier_data(id, category)
		var buy: Button = refs["buy"]
		if next == null:
			(refs["next"] as Label).text = "MAXED OUT"
			(refs["next"] as Label).add_theme_color_override("font_color", GREEN)
			buy.text = "MAXED"
			buy.disabled = true
		else:
			var cost: int = int(next["cost"])
			(refs["next"] as Label).text = "Next: %s  ($%s)" % [String(next["name"]), _format_number(cost)]
			(refs["next"] as Label).add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
			buy.text = "BUY"
			buy.disabled = (not owned) or (Garage.currency < cost)
		
		var focused: bool = category == _preview_category
		(refs["panel"] as PanelContainer).add_theme_stylebox_override("panel",
			_style(Color(GREEN, 0.10) if focused else Color(1, 1, 1, 0.04), GREEN if focused else Color(0, 0, 0, 0), 2 if focused else 0, 14, 12))

func _refresh_paint() -> void:
	var id: String = _viewed_id()
	var supported: bool = PlayerCars.has_paint_support(id)
	var owned: bool = PlayerCars.is_owned(id)
	_paint_grid.visible = supported and owned
	if not owned:
		_paint_note.text = "🔒  Buy this car to paint it."
	elif not supported:
		_paint_note.text = "Paint isn't set up for this car yet.\nAdd \"paint_materials\": [\"<material name>\"] to its entry in PlayerCars.CAR_CATALOG (turn on print_material_names in showroom.gd to see the names)."
	else:
		_paint_note.text = "Tap a colour. It's saved for this car."

func _on_paint_pressed(color: Variant) -> void:
	var id: String = _viewed_id()
	if not PlayerCars.is_owned(id) or not PlayerCars.has_paint_support(id):
		return
	if color == null:
		PlayerCars.clear_car_color(id)
	else:
		PlayerCars.set_car_color(id, color)
	_request_preview(id)

func _request_preview(car_id: String) -> void:
	var path: String = String(PlayerCars.get_car_data(car_id).get("scene_path", ""))
	if path == "" or not ResourceLoader.exists(path):
		_loading_label.text = "Preview unavailable"
		_loading_label.visible = true
		_clear_model()
		return
	if _loading_path != "" and _loading_path != path:
		_discard_paths.append(_loading_path)
	_loading_path = path
	_loading_id = car_id
	_loading_label.text = "LOADING…"
	_loading_label.visible = true
	ResourceLoader.load_threaded_request(path)

func _process(delta: float) -> void:
	_update_turntable(delta)
	_poll_loading()

func _poll_loading() -> void:
	for i in range(_discard_paths.size() - 1, -1, -1):
		var p: String = _discard_paths[i]
		var st: int = ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(p)
			_discard_paths.remove_at(i)
		elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_discard_paths.remove_at(i)
	
	if _loading_path == "":
		return
	var status: int = ResourceLoader.load_threaded_get_status(_loading_path)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var scene: PackedScene = ResourceLoader.load_threaded_get(_loading_path) as PackedScene
		var id: String = _loading_id
		_loading_path = ""
		if scene != null:
			_build_preview(scene, id)
		else:
			_loading_label.text = "Preview unavailable"
	elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_loading_path = ""
		_loading_label.text = "Preview unavailable"

func _clear_model() -> void:
	if _model != null:
		_model.queue_free()
		_model = null

func _build_preview(scene: PackedScene, car_id: String) -> void:
	var instance: Node = scene.instantiate()
	var holder := Node3D.new()
	_collect_meshes(instance, Transform3D.IDENTITY, holder)
	instance.free()
	
	if print_material_names:
		_print_materials(holder, car_id)
		
	PlayerCars.apply_paint(car_id, holder)
	
	_clear_model()
	_model = holder
	_pivot.add_child(_model)
	_frame_model(holder)
	_loading_label.visible = false

func _collect_meshes(node: Node, parent_xf: Transform3D, out: Node3D) -> void:
	var xf: Transform3D = parent_xf
	if node is Node3D:
		var n3: Node3D = node as Node3D
		if not n3.visible:
			return
		xf = parent_xf * n3.transform
		if "SUS_rest_length" in node:
			var rest: float = float(node.get("SUS_rest_length"))
			xf.origin.y -= rest * wheel_drop_ratio
	if node is MeshInstance3D:
		var src: MeshInstance3D = node as MeshInstance3D
		if src.mesh != null:
			var copy := MeshInstance3D.new()
			copy.mesh = src.mesh
			copy.material_override = src.material_override
			for s in range(src.mesh.get_surface_count()):
				var override_mat: Material = src.get_surface_override_material(s)
				if override_mat != null:
					copy.set_surface_override_material(s, override_mat)
			copy.transform = xf
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.add_child(copy)
	for child in node.get_children():
		_collect_meshes(child, xf, out)

func _frame_model(holder: Node3D) -> void:
	var have: bool = false
	var box := AABB()
	for c in holder.get_children():
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var a: AABB = mi.transform * mi.mesh.get_aabb()
		box = a if not have else box.merge(a)
		have = true
	if not have:
		return
	holder.position = Vector3(-(box.position.x + box.size.x * 0.5), -box.position.y, -(box.position.z + box.size.z * 0.5))
	
	var radius: float = maxf(box.size.x, box.size.z) * 0.5
	var height: float = box.size.y
	var dist: float = (radius * 1.25) / tan(deg_to_rad(_camera.fov) * 0.5)
	_camera.position = Vector3(0, height * 0.8 + 0.3, dist)
	_camera.look_at(Vector3(0, height * 0.38, 0), Vector3.UP)
	
	var floor_radius: float = radius * 1.7
	_floor.scale = Vector3(floor_radius, 1.0, floor_radius)
	_floor.position.y = -0.02
	_ring.scale = Vector3(floor_radius * 0.92, 0.03, floor_radius * 0.92)
	_ring.position.y = 0.01

func _print_materials(holder: Node3D, car_id: String) -> void:
	print("--- Showroom: materials of '%s' (use these names in \"paint_materials\") ---" % car_id)
	var seen: Dictionary = {}
	for c in holder.get_children():
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var m: Material = mi.get_active_material(s)
			if m == null:
				continue
			var key: String = "%s|%s" % [m.resource_name, mi.mesh.resource_name]
			if seen.has(key):
				continue
			seen[key] = true
			var info: String = ""
			if m is BaseMaterial3D:
				info = "  colour %s%s" % [str((m as BaseMaterial3D).albedo_color), "  (textured)" if (m as BaseMaterial3D).albedo_texture != null else ""]
			print("  material '%s'  mesh '%s'%s" % [m.resource_name, mi.mesh.resource_name, info])

func _update_turntable(delta: float) -> void:
	if _dragging:
		_idle = 0.0
	else:
		_idle += delta
		_yaw += _yaw_velocity * delta
		_yaw_velocity = lerpf(_yaw_velocity, 0.0, clampf(delta * 3.0, 0.0, 1.0))
		if _idle > 2.0 and auto_rotate_speed > 0.0:
			_yaw += auto_rotate_speed * delta
	_pivot.rotation_degrees.y = _yaw


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if not event.pressed:
			_idle = 0.0
	elif event is InputEventMouseMotion and _dragging:
		_yaw += event.relative.x * 0.45
		_yaw_velocity = event.relative.x * 0.45 * 60.0
	elif event is InputEventScreenDrag and not ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true):
		_yaw += event.relative.x * 0.45
		_yaw_velocity = event.relative.x * 0.45 * 60.0

func _format_number(n: int) -> String:
	var s: String = str(n)
	var result: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		result = s[i] + result
		count += 1
		if count % 3 == 0 and i != 0:
			result = "," + result
	return result
