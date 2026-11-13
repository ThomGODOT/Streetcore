extends Control
class_name Tachometer

@export var max_rpm: float = 9000.0
@export var redline_rpm: float = 7000.0
@export var major_tick_step: float = 1000.0
@export var ring_color: Color = Color(0.0, 0.83, 1.0)       # cyan
@export var redline_color: Color = Color(1.0, 0.15, 0.2)
@export var track_color: Color = Color(1.0, 1.0, 1.0, 0.1)
@export var needle_color: Color = Color(1.0, 1.0, 1.0)
@export var ring_width: float = 7.0
@export var start_angle_deg: float = 135.0
@export var end_angle_deg: float = 405.0     # 270 degree sweep
@export var needle_smoothing: float = 12.0   # higher = snappier, lower = floatier

var current_rpm: float = 0.0
var current_gear: String = "N"
var _display_rpm: float = 0.0   # smoothed so the needle doesn't jitter

func set_rpm(rpm: float) -> void:
	current_rpm = clamp(rpm, 0.0, max_rpm)

func set_gear(gear: String) -> void:
	current_gear = gear
	queue_redraw()

func _process(delta: float) -> void:
	_display_rpm = lerp(_display_rpm, current_rpm, clamp(delta * needle_smoothing, 0.0, 1.0))
	queue_redraw()

func _draw() -> void:
	var center: Vector2 = size / 2.0
	var radius: float = min(size.x, size.y) / 2.0 - ring_width - 14.0
	var start_rad: float = deg_to_rad(start_angle_deg)
	var end_rad: float = deg_to_rad(end_angle_deg)
	var redline_frac: float = clamp(redline_rpm / max_rpm, 0.0, 1.0)
	var rpm_frac: float = _display_rpm / max_rpm
	var font: Font = ThemeDB.fallback_font

	# soft outer glow + dark dial face
	for i in range(4, 0, -1):
		draw_circle(center, radius + ring_width * 0.5 + i * 3.0, Color(ring_color.r, ring_color.g, ring_color.b, 0.025))
	draw_circle(center, radius - ring_width * 0.5, Color(0.02, 0.04, 0.07, 0.65))

	# background track
	draw_arc(center, radius, start_rad, end_rad, 80, track_color, ring_width, true)

	# tick marks + numbers (0, 1, 2 ... in thousands, like a real tach)
	var tick_count: int = int(max_rpm / major_tick_step)
	for i in range(tick_count + 1):
		var t: float = float(i) / float(tick_count)
		var ang: float = lerp(start_rad, end_rad, t)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var outer: Vector2 = center + dir * (radius + ring_width * 0.5 + 2.0)
		var inner: Vector2 = center + dir * (radius - ring_width * 0.5 - 6.0)
		var tick_color: Color = redline_color if t >= redline_frac else Color(1, 1, 1, 0.6)
		draw_line(inner, outer, tick_color, 2.0, true)
		var label: String = str(i)
		var label_pos: Vector2 = center + dir * (radius - ring_width * 0.5 - 20.0)
		var lsize: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
		draw_string(font, label_pos - lsize / 2.0, label, HORIZONTAL_ALIGNMENT_CENTER, -1, 12, tick_color)

	# redline zone on the track
	var redline_start: float = lerp(start_rad, end_rad, redline_frac)
	draw_arc(center, radius, redline_start, end_rad, 32, redline_color, ring_width, true)

	# active fill: glow pass + crisp core, color-graded toward red near redline
	if rpm_frac > 0.0:
		var active_end: float = lerp(start_rad, end_rad, rpm_frac)
		var heat: float = clamp((rpm_frac - redline_frac * 0.7) / max(0.001, 1.0 - redline_frac * 0.7), 0.0, 1.0)
		var fill_color: Color = ring_color.lerp(redline_color, heat)
		draw_arc(center, radius, start_rad, active_end, 64, Color(fill_color.r, fill_color.g, fill_color.b, 0.25), ring_width + 6.0, true)
		draw_arc(center, radius, start_rad, active_end, 64, fill_color, ring_width, true)

	# needle: layered glow (wide+faint, then narrow+solid)
	var needle_angle: float = lerp(start_rad, end_rad, rpm_frac)
	var needle_len: float = radius - ring_width - 8.0
	var tip: Vector2 = center + Vector2(cos(needle_angle), sin(needle_angle)) * needle_len
	draw_line(center, tip, Color(needle_color.r, needle_color.g, needle_color.b, 0.15), 9.0, true)
	draw_line(center, tip, Color(needle_color.r, needle_color.g, needle_color.b, 0.4), 5.0, true)
	draw_line(center, tip, needle_color, 2.0, true)

	# hub
	draw_circle(center, 8.0, Color(0.02, 0.04, 0.07, 1.0))
	draw_circle(center, 8.0, needle_color, false, 1.5, true)

	# big gear letter, slightly above center
	var gear_font_size: int = int(radius * 0.42)
	var gear_size: Vector2 = font.get_string_size(current_gear, HORIZONTAL_ALIGNMENT_CENTER, -1, gear_font_size)
	draw_string(font, center - gear_size / 2.0 + Vector2(0, gear_size.y * 0.28) - Vector2(0, radius * 0.22),
		current_gear, HORIZONTAL_ALIGNMENT_CENTER, -1, gear_font_size, needle_color)

	# digital RPM readout under the gear letter
	var rpm_text: String = str(int(round(_display_rpm)))
	var rpm_font_size: int = int(radius * 0.16)
	var rpm_size: Vector2 = font.get_string_size(rpm_text, HORIZONTAL_ALIGNMENT_CENTER, -1, rpm_font_size)
	draw_string(font, center - rpm_size / 2.0 + Vector2(0, radius * 0.32),
		rpm_text, HORIZONTAL_ALIGNMENT_CENTER, -1, rpm_font_size, Color(ring_color.r, ring_color.g, ring_color.b, 0.85))
