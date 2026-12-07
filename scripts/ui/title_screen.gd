extends Control
## Title (標題畫面): the lighthouse sits in the middle and its beam follows the
## cursor across the menu, so the core verb is felt before the first night.

signal start_pressed

const P := preload("res://scripts/view/palette.gd")
const Kit := preload("res://scripts/ui/ui_kit.gd")

var _start: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Kit.theme()

	var title := Kit.label("GAME_TITLE", 110, P.LIGHT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(1920, 150)
	title.position = Vector2(0, 60)
	title.add_theme_constant_override("outline_size", 14)
	add_child(title)
	var sub := Kit.label("GAME_SUBTITLE", 30, P.TEXT_DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.size = Vector2(1920, 50)
	sub.position = Vector2(0, 205)
	add_child(sub)

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 6)
	menu.size = Vector2(600, 210)
	menu.position = Vector2(660, 830)
	add_child(menu)
	_start = Kit.button("MENU_START", 44)
	_start.pressed.connect(func(): start_pressed.emit())
	menu.add_child(_start)
	var lang := Kit.button("MENU_LANGUAGE", 28)
	lang.pressed.connect(Loc.toggle_language)
	menu.add_child(lang)
	var quit := Kit.button("MENU_QUIT", 28)
	quit.pressed.connect(func(): get_tree().quit())
	menu.add_child(quit)

	var tag := Kit.label("PROTOTYPE_TAG", 20, P.TEXT_DIM)
	tag.position = Vector2(32, 1036)
	add_child(tag)
	var controls := Kit.label("CONTROLS_HINT", 20, P.TEXT_DIM)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	controls.size = Vector2(1000, 30)
	controls.position = Vector2(888, 1036)
	add_child(controls)


func open() -> void:
	visible = true
	_start.grab_focus()
