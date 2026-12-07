extends Button
## One 320x440 upgrade card (升級選卡畫面). Border colour = rarity; top to
## bottom: icon, name, effect, stack progress. A Button, so mouse, keyboard and
## gamepad focus all work.

const D := preload("res://scripts/data/game_data.gd")
const P := preload("res://scripts/view/palette.gd")
const Kit := preload("res://scripts/ui/ui_kit.gd")

const SIZE := Vector2(320, 440)

var card_id := ""
var rarity := "common"


func setup(id: String, owned: int) -> void:
	card_id = id
	rarity = D.CARDS[id]["rarity"]
	custom_minimum_size = SIZE
	focus_mode = FOCUS_ALL
	text = ""
	var key := "CARD_%s" % id.to_upper()
	var col := P.rarity_color(rarity)

	var r := Kit.label("RARITY_%s" % rarity.to_upper(), 18, col)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.size = Vector2(SIZE.x, 30)
	r.position = Vector2(0, 18)
	add_child(r)

	var n := Kit.label(key + "_NAME", 36, P.TEXT, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size = Vector2(SIZE.x, 50)
	n.position = Vector2(0, 204)
	add_child(n)

	var d := Kit.label(key + "_DESC", 22, P.TEXT)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.size = Vector2(SIZE.x - 48, 120)
	d.position = Vector2(24, 266)
	d.add_theme_constant_override("outline_size", 0)
	add_child(d)

	var s := Kit.label(Loc.f("STACK", {"a": owned + 1, "b": D.CARDS[id]["max"]}), 20, P.TEXT_DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.size = Vector2(SIZE.x, 30)
	s.position = Vector2(0, 392)
	add_child(s)

	for sig in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		sig.connect(queue_redraw)
	mouse_entered.connect(grab_focus)


func _draw() -> void:
	var hot := (has_focus() or is_hovered()) and not disabled
	var col := P.rarity_color(rarity)
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color("#0F1E33"))
	draw_rect(Rect2(0, 0, size.x, 186), Color(col, 0.07 if not hot else 0.14))
	draw_rect(r.grow(-2.0), col if hot else col.darkened(0.3), false, 5.0 if hot else 3.0)
	_draw_icon(Vector2(size.x * 0.5, 120), col)


func _draw_icon(c: Vector2, col: Color) -> void:
	draw_circle(c, 58.0, P.NIGHT)
	draw_arc(c, 58.0, 0.0, TAU, 48, Color(col, 0.5), 2.0)
	var amber := P.LIGHT
	var origin := c + Vector2(-34, 0)
	match card_id:
		"wide_lens":
			_fan(origin, 0.0, 34.0, 76.0, Color(amber, 0.85))
		"long_focus":
			_fan(origin + Vector2(-8, 0), 0.0, 12.0, 92.0, Color(amber, 0.85))
			draw_line(c + Vector2(30, -10), c + Vector2(44, 0), P.CORE, 3.0)
			draw_line(c + Vector2(30, 10), c + Vector2(44, 0), P.CORE, 3.0)
		"ember_core":
			draw_colored_polygon(_teardrop(c + Vector2(0, 8), 20.0, 46.0), amber)
			draw_colored_polygon(_teardrop(c + Vector2(0, 14), 9.0, 22.0), P.CORE)
		"fuel_saver":
			draw_colored_polygon(_teardrop(c + Vector2(0, 8), 22.0, 44.0), Color(amber, 0.9))
			draw_line(c + Vector2(-10, 10), c + Vector2(10, 10), P.NIGHT, 4.0)
		"thick_walls":
			draw_circle(c, 32.0, P.STONE_RIM)
			draw_circle(c, 25.0, P.TOWER_RED)
			draw_circle(c, 18.0, P.TOWER_WHITE)
			draw_circle(c, 10.0, amber)
			draw_arc(c, 38.0, 0.0, TAU, 40, P.CORE, 4.0)
		"twin_beam":
			_fan(c, 0.0, 26.0, 50.0, Color(amber, 0.85))
			_fan(c, PI, 26.0, 50.0, Color(amber, 0.45))
			draw_circle(c, 8.0, P.CORE)
		"hot_spot":
			_fan(origin, 0.0, 30.0, 76.0, Color(amber, 0.5))
			draw_line(origin, origin + Vector2(76, 0), P.CORE, 4.0)
			draw_circle(origin + Vector2(52, 0), 6.0, P.CORE)
		"prism":
			var tri := PackedVector2Array([c + Vector2(-14, -22), c + Vector2(-14, 22), c + Vector2(14, 0)])
			draw_line(c + Vector2(-46, 0), c + Vector2(-6, 0), P.CORE, 3.0)
			for k in [-1, 0, 1]:
				draw_line(c + Vector2(8, 0), c + Vector2(8, 0) + Vector2.from_angle(k * 0.45) * 40.0, amber, 3.0)
			draw_colored_polygon(tri, Color(P.TIDE, 0.85))
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), P.CORE, 2.0)


## A drop shape pointing up: a circle of radius r at `centre`, and a tip
## `height` above the centre, joined along the tangents.
func _teardrop(centre: Vector2, r: float, height: float) -> PackedVector2Array:
	var pts := PackedVector2Array([centre + Vector2(0, -height)])
	var off := PI * 0.5 - asin(r / height)
	var a0 := -PI * 0.5 + off
	var a1 := -PI * 0.5 - off + TAU
	for k in 17:
		pts.append(centre + Vector2.from_angle(lerpf(a0, a1, k / 16.0)) * r)
	return pts


func _fan(at: Vector2, angle: float, width_deg: float, reach: float, col: Color) -> void:
	var pts := PackedVector2Array([at])
	var half := deg_to_rad(width_deg) * 0.5
	for k in 9:
		pts.append(at + Vector2.from_angle(angle - half + 2.0 * half * k / 8.0) * reach)
	draw_colored_polygon(pts, col)
