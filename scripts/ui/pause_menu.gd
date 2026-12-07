extends Control
## Pause (Esc / Start): resume or abandon. Abandoning counts as a loss.

signal resume_pressed
signal abandon_pressed

const P := preload("res://scripts/view/palette.gd")
const Kit := preload("res://scripts/ui/ui_kit.gd")

var _resume: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Kit.theme()
	visible = false
	add_child(Kit.dim(0.65))
	var col := Kit.centered_column(18)
	add_child(col)
	var title := Kit.label("PAUSE_TITLE", 64, P.LIGHT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_resume = Kit.button("PAUSE_RESUME", 38)
	_resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_resume.pressed.connect(func(): resume_pressed.emit())
	col.add_child(_resume)
	var abandon := Kit.button("PAUSE_ABANDON", 30)
	abandon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	abandon.pressed.connect(func(): abandon_pressed.emit())
	col.add_child(abandon)


func open() -> void:
	visible = true
	_resume.grab_focus()
