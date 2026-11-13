extends Node
class_name UITheme

## Static style helpers shared by CarSelectScreen and GarageScreen.
## Everything here is flat colors + rounded corners - no blur/shaders,
## so it stays cheap on budget Mali GPUs.

const BG        := Color("0E1016")
const SURFACE   := Color("1A1E29")
const SURFACE_2 := Color("242938")
const STROKE    := Color("323A4E")
const ACCENT    := Color("4E7CFF")
const ACCENT_2  := Color("7B5CFA")
const SUCCESS   := Color("36D399")
const WARNING   := Color("FFB020")
const TEXT      := Color("F4F6FB")
const TEXT_DIM  := Color("8A93A8")

static func panel(bg: Color = SURFACE, radius: int = 20, border: Color = STROKE, border_w: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(border_w)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 16
	s.content_margin_bottom = 16
	return s

static func button(bg: Color, radius: int = 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	return s

static func pill(bg: Color, radius: int = 999) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s

static func bar_bg() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = SURFACE_2
	s.set_corner_radius_all(6)
	return s

static func bar_fill(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(6)
	return s

## Applies a big, bold, mobile-friendly font size to a Label/Button in code
## without needing custom font resources.
static func style_text(ctrl: Control, size: int, color: Color = TEXT, bold: bool = false) -> void:
	ctrl.add_theme_color_override("font_color", color)
	ctrl.add_theme_font_size_override("font_size", size)
	if ctrl is Button:
		ctrl.add_theme_color_override("font_hover_color", color)
		ctrl.add_theme_color_override("font_pressed_color", color)
		ctrl.add_theme_color_override("font_focus_color", color)

static func stat_bar(value_0_100: int, color: Color, width: float = 200.0, height: float = 10.0) -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(width, height)
	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", bar_bg())
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(bg)
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", bar_fill(color))
	fill.position = Vector2.ZERO
	fill.size = Vector2(width * clampf(value_0_100 / 100.0, 0.0, 1.0), height)
	wrap.add_child(fill)
	return wrap
