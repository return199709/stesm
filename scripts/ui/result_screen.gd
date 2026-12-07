extends Control
## End of run (本局結算): 黎明已至 / 燈火熄滅, the run's numbers, the cards taken,
## and 再守一夜 pre-selected so a retry is one click away.

signal retry_pressed
signal title_pressed

const D := preload("res://scripts/data/game_data.gd")
const P := preload("res://scripts/view/palette.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Kit := preload("res://scripts/ui/ui_kit.gd")

var _title: Label
var _grid: GridContainer
var _cards: HFlowContainer
var _retry: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Kit.theme()
	visible = false
	add_child(Kit.dim(0.55))
	var col := Kit.centered_column(28)
	add_child(col)

	_title = Kit.label("", 96, P.LIGHT, true)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_constant_override("outline_size", 14)
	col.add_child(_title)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 56)
	_grid.add_theme_constant_override("v_separation", 4)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_grid)

	var cards_title := Kit.label("RESULT_CARDS", 24, P.TEXT_DIM)
	cards_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(cards_title)
	_cards = HFlowContainer.new()
	_cards.alignment = FlowContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("h_separation", 10)
	_cards.add_theme_constant_override("v_separation", 10)
	_cards.custom_minimum_size = Vector2(1100, 0)
	_cards.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_cards)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 80)
	col.add_child(buttons)
	_retry = Kit.button("RESULT_RETRY", 44)
	_retry.pressed.connect(func(): retry_pressed.emit())
	buttons.add_child(_retry)
	var back := Kit.button("RESULT_TO_TITLE", 30)
	back.pressed.connect(func(): title_pressed.emit())
	buttons.add_child(back)


func open(sim) -> void:
	visible = true
	var won: bool = sim.state == Sim.State.WON
	_title.text = tr("RESULT_WIN") if won else tr("RESULT_LOSE")
	_title.add_theme_color_override("font_color", P.LIGHT if won else P.TEXT_DIM)

	for c in _grid.get_children():
		c.queue_free()
	var stats := [
		["RESULT_NIGHTS", "%d / %d" % [sim.nights_survived, D.NIGHTS.size()]],
		["RESULT_TIME", Kit.format_time(sim.play_time)],
		["RESULT_KILLS", str(sim.kills)],
		["RESULT_LEVEL", "Lv %d" % sim.level],
	]
	for row in stats:
		var k := Kit.label(row[0], 24, P.TEXT_DIM)
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_grid.add_child(k)
	for row in stats:
		var v := Kit.label(row[1], 44, P.TEXT, true)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_grid.add_child(v)

	for c in _cards.get_children():
		c.queue_free()
	if sim.picked.is_empty():
		_cards.add_child(Kit.label("RESULT_NO_CARDS", 22, P.TEXT_DIM))
	for id in sim.picked:
		_cards.add_child(_chip(id))
	_retry.grab_focus()


func _chip(id: String) -> PanelContainer:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#0F1E33")
	box.border_color = P.rarity_color(D.CARDS[id]["rarity"])
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 4
	box.content_margin_bottom = 6
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", box)
	var l := Kit.label("CARD_%s_NAME" % id.to_upper(), 22, P.TEXT)
	l.add_theme_constant_override("outline_size", 0)
	chip.add_child(l)
	return chip
