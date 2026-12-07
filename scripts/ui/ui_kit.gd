extends RefCounted
## Shared UI theme and small builders, so every screen looks the same.

const P := preload("res://scripts/view/palette.gd")
const BOLD_FONT := preload("res://assets/fonts/NotoSansTC-Bold.ttf")

static var _theme: Theme


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		t.set_stylebox(s, "Button", empty)
	t.set_color("font_color", "Button", P.TEXT)
	t.set_color("font_hover_color", "Button", P.LIGHT)
	t.set_color("font_focus_color", "Button", P.LIGHT)
	t.set_color("font_pressed_color", "Button", P.CORE)
	t.set_color("font_hover_pressed_color", "Button", P.CORE)
	t.set_color("font_disabled_color", "Button", Color(P.TEXT_DIM, 0.6))
	t.set_color("font_outline_color", "Button", P.NIGHT)
	t.set_constant("outline_size", "Button", 8)
	t.set_font_size("font_size", "Button", 36)
	t.set_color("font_color", "Label", P.TEXT)
	t.set_color("font_outline_color", "Label", P.NIGHT)
	t.set_constant("outline_size", "Label", 8)
	t.set_font_size("font_size", "Label", 26)
	_theme = t
	return t


static func label(text: String, size: int, color: Color = P.TEXT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", BOLD_FONT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, size := 36) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_entered.connect(b.grab_focus)
	return b


static func dim(alpha: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


## A full-screen container whose child column is centred.
static func centered_column(separation: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", separation)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func format_time(seconds: float) -> String:
	var s := int(ceil(maxf(seconds, 0.0)))
	return "%02d:%02d" % [s / 60, s % 60]
