extends Control
## Level-up pause: 60% black over the battlefield, 3 cards centred, reroll
## under them. Clicks in the first 0.3 s are ignored so a held click from
## battle cannot pick a card by accident.

signal picked(index: int)
signal reroll_requested

const P := preload("res://scripts/view/palette.gd")
const Kit := preload("res://scripts/ui/ui_kit.gd")
const CardView := preload("res://scripts/ui/card_view.gd")

const ARM_DELAY := 0.3

var _row: HBoxContainer
var _title: Label
var _level: Label
var _tutorial: Label
var _reroll: Button
var _keys: Label
var _views: Array = []
var _open_for := 0.0
var _armed := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Kit.theme()
	visible = false
	add_child(Kit.dim(0.6))

	var col := Kit.centered_column(26)
	add_child(col)
	_level = Kit.label("", 26, P.CORE, true)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_level)
	_title = Kit.label("LEVEL_UP_TITLE", 52, P.LIGHT, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_title)
	_tutorial = Kit.label("LEVEL_UP_TUTORIAL", 28, P.CORE)
	_tutorial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_tutorial)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 48)
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(_row)
	_reroll = Kit.button("", 28)
	_reroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reroll.pressed.connect(func(): if _armed: reroll_requested.emit())
	col.add_child(_reroll)
	_keys = Kit.label("PICK_KEYS", 20, P.TEXT_DIM)
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_keys)


func open(sim, show_tutorial_line: bool) -> void:
	visible = true
	for v in _views:
		v.queue_free()
	_views.clear()
	for i in sim.offer.size():
		var v := CardView.new()
		v.setup(sim.offer[i], sim.stack(sim.offer[i]))
		v.disabled = true
		var index: int = i
		v.pressed.connect(func(): try_pick(index))
		_row.add_child(v)
		_views.append(v)
	_level.text = Loc.f("LEVEL_SHORT", {"v": sim.level - sim.pending_levelups + 1})
	_tutorial.visible = show_tutorial_line
	if sim.rerolls > 0:
		_reroll.text = Loc.f("REROLL", {"v": sim.rerolls})
		_reroll.disabled = false
	else:
		_reroll.text = tr("REROLL_NONE")
		_reroll.disabled = true
	_open_for = 0.0
	_armed = false


func close() -> void:
	visible = false
	_armed = false


func is_armed() -> bool:
	return visible and _armed


func try_pick(index: int) -> void:
	if is_armed() and index >= 0 and index < _views.size():
		picked.emit(index)


func _process(dt: float) -> void:
	if not visible or _armed:
		return
	_open_for += dt
	if _open_for >= ARM_DELAY:
		_armed = true
		for v in _views:
			v.disabled = false
			v.queue_redraw()
		if not _views.is_empty():
			_views[0].grab_focus()
