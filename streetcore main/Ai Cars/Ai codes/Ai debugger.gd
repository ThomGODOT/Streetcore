@icon("res://icon.svg")
class_name AIDebugMonitor
extends Node3D

@export_group("Target System")
@export var ai_controller: AICarMasterController2

@export_group("Debug Display Options")
@export var show_3d_gizmos: bool = true
@export var show_floating_hud: bool = true
@export var show_runtime_ui: bool = false # Default closed on mobile to prevent clutter
@export var toggle_key: Key = KEY_F3

# ------------------------------------------------------------------------------
# INTERNAL NODES & CACHE
# ------------------------------------------------------------------------------
var mesh_instance: MeshInstance3D
var immediate_mesh: ImmediateMesh
var floating_label: Label3D
var runtime_ui_canvas: CanvasLayer

# Mobile UI Controls
var mobile_toggle_button: Button
var panel_container: PanelContainer
var slider_aggression: HSlider
var slider_top_speed: HSlider
var label_telemetry_info: Label

var update_timer: float = 0.0
const UPDATE_INTERVAL: float = 0.10 # Update UI 10 times/sec instead of 60 FPS

func _ready() -> void:
	if not ai_controller:
		var parent = get_parent()
		if parent is AICarMasterController2:
			ai_controller = parent
		else:
			push_warning("AIDebugMonitor: No AICarMasterController assigned!")
			return

	_setup_3d_mesh_renderer()
	_setup_floating_3d_label()
	_setup_mobile_responsive_ui()

func _setup_3d_mesh_renderer() -> void:
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "AIDebugMeshRenderer"
	immediate_mesh = ImmediateMesh.new()
	mesh_instance.mesh = immediate_mesh
	
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.use_point_size = true
	mat.point_size = 6.0
	mesh_instance.material_override = mat
	add_child(mesh_instance)

func _setup_floating_3d_label() -> void:
	floating_label = Label3D.new()
	floating_label.name = "AITelemetryLabel3D"
	floating_label.pixel_size = 0.006 # Smaller scale for mobile screens
	floating_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	floating_label.position = Vector3(0, 2.2, 0)
	floating_label.no_depth_test = true
	floating_label.modulate = Color(0.2, 1.0, 0.8)
	add_child(floating_label)

func _setup_mobile_responsive_ui() -> void:
	runtime_ui_canvas = CanvasLayer.new()
	runtime_ui_canvas.name = "AITweakerCanvasMobile"
	add_child(runtime_ui_canvas)

	# 1. On-Screen Touch Button for Mobile (Top-Left)
	mobile_toggle_button = Button.new()
	mobile_toggle_button.text = "⚙️ AI Debug"
	mobile_toggle_button.position = Vector2(10, 60) # Positioned below main menu bar
	mobile_toggle_button.custom_minimum_size = Vector2(100, 36)
	mobile_toggle_button.pressed.connect(_toggle_ui_panel)
	runtime_ui_canvas.add_child(mobile_toggle_button)

	# 2. Compact Mobile Debug Panel
	panel_container = PanelContainer.new()
	panel_container.position = Vector2(10, 105)
	panel_container.custom_minimum_size = Vector2(240, 220) # Smaller footprint
	panel_container.visible = show_runtime_ui
	
	# Pass touch events through when collapsed
	panel_container.mouse_filter = Control.MOUSE_FILTER_PASS
	runtime_ui_canvas.add_child(panel_container)

	var margin_container = MarginContainer.new()
	margin_container.add_theme_constant_override("margin_top", 6)
	margin_container.add_theme_constant_override("margin_left", 8)
	margin_container.add_theme_constant_override("margin_right", 8)
	margin_container.add_theme_constant_override("margin_bottom", 6)
	panel_container.add_child(margin_container)

	var vbox = VBoxContainer.new()
	margin_container.add_child(vbox)

	var title = Label.new()
	title.text = "AI REALTIME DEBUG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 12)
	vbox.add_child(title)

	label_telemetry_info = Label.new()
	label_telemetry_info.text = "Metrics initializing..."
	label_telemetry_info.add_theme_font_size_override("font_size", 10)
	vbox.add_child(label_telemetry_info)

	vbox.add_child(HSeparator.new())

	# Compact Aggression Slider
	var lbl_agg = Label.new()
	lbl_agg.text = "Aggression Factor:"
	lbl_agg.add_theme_font_size_override("font_size", 10)
	vbox.add_child(lbl_agg)
	slider_aggression = HSlider.new()
	slider_aggression.min_value = 0.0
	slider_aggression.max_value = 1.0
	slider_aggression.step = 0.05
	slider_aggression.value = ai_controller.aggression_factor
	slider_aggression.value_changed.connect(func(val): ai_controller.aggression_factor = val)
	vbox.add_child(slider_aggression)

	# Compact Top Speed Slider
	var lbl_speed = Label.new()
	lbl_speed.text = "Max Speed (m/s):"
	lbl_speed.add_theme_font_size_override("font_size", 10)
	vbox.add_child(lbl_speed)
	slider_top_speed = HSlider.new()
	slider_top_speed.min_value = 10.0
	slider_top_speed.max_value = 100.0
	slider_top_speed.step = 1.0
	slider_top_speed.value = ai_controller.max_speed_mps
	slider_top_speed.value_changed.connect(func(val): ai_controller.max_speed_mps = val)
	vbox.add_child(slider_top_speed)

func _toggle_ui_panel() -> void:
	show_runtime_ui = not show_runtime_ui
	panel_container.visible = show_runtime_ui

# ------------------------------------------------------------------------------
# INPUT HANDLER (HARDWARE KEYBOARD BACKUP)
# ------------------------------------------------------------------------------
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == toggle_key:
			_toggle_ui_panel()

# ------------------------------------------------------------------------------
# PROCESS LOOP WITH PERFORMANCE THROTTLING
# ------------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not ai_controller:
		return

	update_timer += delta

	# Performance throttling: Update text UI 10 times/sec to save mobile CPU
	if update_timer >= UPDATE_INTERVAL:
		update_timer = 0.0

		if show_floating_hud and floating_label:
			_update_floating_3d_hud()

		if show_runtime_ui and label_telemetry_info:
			_update_2d_telemetry_hud()

	if show_3d_gizmos and immediate_mesh:
		_render_3d_gizmo_overlays()

# ------------------------------------------------------------------------------
# HUD METRICS UPDATERS
# ------------------------------------------------------------------------------
func _update_floating_3d_hud() -> void:
	var state_name = ai_controller.AIState.keys()[ai_controller.current_state]
	var cur_speed = ai_controller.current_speed_mps * 3.6
	var tgt_speed = ai_controller.target_speed_mps * 3.6
	
	var hud_text = "%s\n" % state_name
	hud_text += "%d / %d km/h\n" % [cur_speed, tgt_speed]
	hud_text += "Grip: %.0f%% | Stress: %.0f%%\n" % [ai_controller.tire_model.current_friction_coefficient * 100.0, ai_controller.current_stress * 100.0]
	
	var flags = ""
	if ai_controller.is_tcs_active: flags += "[TCS] "
	if ai_controller.is_drs_active: flags += "[DRS] "
	if ai_controller.is_drafting: flags += "[DRAFT] "
	if ai_controller.is_boxed_in: flags += "[BOX] "
	hud_text += flags

	floating_label.text = hud_text

func _update_2d_telemetry_hud() -> void:
	var text = ""
	text += "State: %s\n" % ai_controller.AIState.keys()[ai_controller.current_state]
	text += "Surface: %s (%.2f)\n" % [ai_controller.SurfaceType.keys()[ai_controller.current_surface], ai_controller.surface_friction_coeff]
	text += "Tire Wear: %.1f%% | Temp: %.0f°C\n" % [ai_controller.tire_model.wear_life * 100.0, ai_controller.tire_model.temperature_celsius]
	text += "Slip Angle: %.1f°\n" % rad_to_deg(ai_controller.calculated_slip_angle)
	text += "Steer: %.1f°\n" % rad_to_deg(ai_controller.steering)
	text += "Engine: %.0f N | Brake: %.0f N\n" % [ai_controller.engine_force, ai_controller.brake]
	
	label_telemetry_info.text = text

# ------------------------------------------------------------------------------
# 3D GIZMO ENGINE RENDERING
# ------------------------------------------------------------------------------
func _render_3d_gizmo_overlays() -> void:
	immediate_mesh.clear_surfaces()
	immediate_mesh.surface_begin(Mesh.PRIMITIVE_LINES)

	var car_pos = ai_controller.global_position
	var fwd_dir = ai_controller._get_vehicle_forward()

	# 1. Facing Vector (Green) vs Velocity Vector (Blue)
	_draw_line_3d(car_pos + Vector3.UP, car_pos + Vector3.UP + (fwd_dir * 5.0), Color.GREEN)
	if ai_controller.current_speed_mps > 0.5:
		var vel_dir = ai_controller.linear_velocity.normalized()
		_draw_line_3d(car_pos + Vector3.UP, car_pos + Vector3.UP + (vel_dir * 5.0), Color.DODGER_BLUE)

	# 2. Target Crosshairs
	_draw_cross_3d(ai_controller.debug_predicted_intercept, 1.2, Color.MAGENTA)
	_draw_cross_3d(ai_controller.debug_target_pos, 1.0, Color.CYAN)
	_draw_line_3d(car_pos + Vector3.UP, ai_controller.debug_target_pos, Color.CYAN)

	# 3. Horizon Points & Ray Hits
	for sample_pos in ai_controller.debug_path_samples:
		var speed_ratio = ai_controller.target_speed_mps / ai_controller.max_speed_mps
		_draw_cross_3d(sample_pos, 0.6, Color.GREEN.lerp(Color.RED, 1.0 - speed_ratio))

	for hit_pos in ai_controller.debug_ray_hit_points:
		_draw_line_3d(hit_pos, hit_pos + Vector3.UP * 1.5, Color.ORANGE)

	immediate_mesh.surface_end()

# ------------------------------------------------------------------------------
# GIZMO DRAWING HELPERS
# ------------------------------------------------------------------------------
func _draw_line_3d(start: Vector3, end: Vector3, color: Color) -> void:
	immediate_mesh.surface_set_color(color)
	immediate_mesh.surface_add_vertex(to_local(start))
	immediate_mesh.surface_add_vertex(to_local(end))

func _draw_cross_3d(pos: Vector3, size: float, color: Color) -> void:
	var h = size * 0.5
	_draw_line_3d(pos - Vector3(h, 0, 0), pos + Vector3(h, 0, 0), color)
	_draw_line_3d(pos - Vector3(0, h, 0), pos + Vector3(0, h, 0), color)
	_draw_line_3d(pos - Vector3(0, 0, h), pos + Vector3(0, 0, h), color)
