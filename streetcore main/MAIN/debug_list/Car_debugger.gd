extends CanvasLayer
var queue: Dictionary = {}

@export var enabled: bool = false
@export var font_size: int = 20
@export var header_font_size: int = 22
@export var graph_height: int = 90
@export var history_len: int = 150
@export var panel_width: int = 300
@export var panel_max_height_fraction: float = 0.55 # cap vs. screen height so it never runs off-screen
@export var top_margin: int = 12
@export var right_margin: int = 12

var collapsed: bool = true

var _panel: PanelContainer
var _scroll: ScrollContainer
var _scroll_vbox: VBoxContainer
var _label: RichTextLabel
var _graphs: Dictionary = {} # key -> Control
var _history: Dictionary = {} # key -> Array[float]
var _collapse_btn: Button
var _scroll_max_height: float = 400.0

var graphed_keys: Array = [
	"rpm", "speed_kmh", "g_force",
	"chassis/slip_angle_deg", "chassis/yaw_rate_rad_s",
	"esc_yaw_error",
	"engine_temperature", "phase3/tyre_average_temperature", "phase3/tyre_max_wear",
	"aero_downforce_n",
]

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	#_build_ui()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.modulate = Color(1, 1, 1, 0.92)
	_panel.custom_minimum_size = Vector2(panel_width, 0)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	_panel.add_child(vbox)

	# Header row: title + collapse toggle (big enough to tap on a phone)
	var header := HBoxContainer.new()
	vbox.add_child(header)
	var title := Label.new()
	title.text = "DEBUG"
	title.add_theme_font_size_override("font_size", header_font_size)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_collapse_btn = Button.new()
	_collapse_btn.text = "–"
	_collapse_btn.custom_minimum_size = Vector2(48, 48) # touch target
	_collapse_btn.pressed.connect(_toggle_collapsed)
	header.add_child(_collapse_btn)

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(_scroll)

	# --- Expand Scrollbar for Mobile ---
	_customize_scrollbar()

	_scroll_vbox = VBoxContainer.new()
	_scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_scroll_vbox)

	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.custom_minimum_size = Vector2(panel_width - 36, 0) # Adjusted width for thicker scrollbar
	_label.add_theme_font_size_override("normal_font_size", font_size)
	_label.add_theme_font_size_override("bold_font_size", font_size)
	_scroll_vbox.add_child(_label)

	var graph_col := VBoxContainer.new()
	_scroll_vbox.add_child(graph_col)
	for key in graphed_keys:
		var g := _GraphControl.new()
		g.custom_minimum_size = Vector2(panel_width - 36, graph_height) # Adjusted width
		g.title = key
		graph_col.add_child(g)
		_graphs[key] = g
		_history[key] = []

func _customize_scrollbar() -> void:
	# Get vertical scrollbar instance
	var v_scroll: VScrollBar = _scroll.get_v_scroll_bar()
	
	# Increase minimum width for easier thumb dragging
	v_scroll.custom_minimum_size.x = 28.0
	
	# Create StyleBoxes for a wider scrollbar thumb (Grabber)
	var grabber_style := StyleBoxFlat.new()
	grabber_style.bg_color = Color(0.8, 0.8, 0.8, 0.8)
	grabber_style.corner_radius_top_left = 6
	grabber_style.corner_radius_top_right = 6
	grabber_style.corner_radius_bottom_left = 6
	grabber_style.corner_radius_bottom_right = 6
	
	var grabber_pressed_style := StyleBoxFlat.new()
	grabber_pressed_style.bg_color = Color(1.0, 1.0, 1.0, 1.0)
	grabber_pressed_style.corner_radius_top_left = 6
	grabber_pressed_style.corner_radius_top_right = 6
	grabber_pressed_style.corner_radius_bottom_left = 6
	grabber_pressed_style.corner_radius_bottom_right = 6

	# Apply custom styles to the vertical scrollbar
	v_scroll.add_theme_stylebox_override("grabber", grabber_style)
	v_scroll.add_theme_stylebox_override("grabber_highlight", grabber_pressed_style)
	v_scroll.add_theme_stylebox_override("grabber_pressed", grabber_pressed_style)

func _on_viewport_resized() -> void:
	if not _panel:
		return
	var vp_size := get_viewport().get_visible_rect().size
	_panel.position = Vector2(vp_size.x - panel_width - right_margin, top_margin)
	_scroll_max_height = vp_size.y * panel_max_height_fraction
	_apply_collapsed_state()

func _apply_collapsed_state() -> void:
	if collapsed:
		_scroll.visible = false
		_collapse_btn.text = "+"
	else:
		_scroll.visible = true
		_collapse_btn.text = "–"
		var content_h: float = _scroll_vbox.get_combined_minimum_size().y
		_scroll.custom_minimum_size.y = min(content_h, _scroll_max_height)

func _toggle_collapsed() -> void:
	collapsed = not collapsed
	_apply_collapsed_state()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_key"):
		enabled = not enabled
		_panel.visible = enabled

func _process(_delta: float) -> void:
	if Input.is_action_pressed("debug2"):
		enabled = not enabled
		_panel.visible = enabled
		
	if not enabled:
		return
	_render_text()
	_update_graphs()
	if not collapsed:
		var content_h: float = _scroll_vbox.get_combined_minimum_size().y
		_scroll.custom_minimum_size.y = min(content_h, _scroll_max_height)

func _render_text() -> void:
	var groups: Dictionary = {}
	var keys: Array = queue.keys()
	keys.sort()
	for k in keys:
		var group_name := "general"
		var display_key: String = k
		if "/" in k:
			var parts: PackedStringArray = k.split("/", true, 1)
			group_name = parts[0]
			display_key = parts[1]
		if not groups.has(group_name):
			groups[group_name] = []
		groups[group_name].append([display_key, queue[k]])

	var text := ""
	var group_names: Array = groups.keys()
	group_names.sort()
	for gname in group_names:
		text += "[b][color=#ffcc66]%s[/color][/b]\n" % gname.to_upper()
		for entry in groups[gname]:
			text += "  %s: [color=#aaffaa]%s[/color]\n" % [entry[0], _fmt(entry[1])]
	_label.text = text

func _fmt(v) -> String:
	if v is float:
		return "%.3f" % v
	elif v is int:
		return str(v)
	elif v is Vector3:
		return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]
	elif v is bool:
		return "true" if v else "false"
	else:
		return str(v)

func _update_graphs() -> void:
	for key in graphed_keys:
		if not queue.has(key):
			continue
		var val: float = float(queue[key])
		var h: Array = _history[key]
		h.append(val)
		if h.size() > history_len:
			h.pop_front()
		_graphs[key].values = h
		_graphs[key].queue_redraw()


class _GraphControl:
	extends Control
	var title: String = ""
	var values: Array = []

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
		if values.is_empty():
			return
		var vmax: float = values[0]
		var vmin: float = values[0]
		for v in values:
			vmax = max(vmax, v)
			vmin = min(vmin, v)
		if is_equal_approx(vmax, vmin):
			vmax += 1.0
			vmin -= 1.0
		var step_x: float = size.x / max(values.size() - 1, 1)
		var prev_point: Vector2
		for i in values.size():
			var t: float = (values[i] - vmin) / (vmax - vmin)
			var p := Vector2(i * step_x, size.y - t * size.y)
			if i > 0:
				draw_line(prev_point, p, Color(0.3, 1.0, 0.5), 1.5)
			prev_point = p
		draw_string(ThemeDB.fallback_font, Vector2(4, 14), "%s  %.1f" % [title, values[-1]],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1))
