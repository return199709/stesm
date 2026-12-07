extends Control
## Battle HUD (戰鬥 HUD): health bar top-left, night and timer top-centre, XP
## bar along the bottom, tutorial hints above the lighthouse, night banners and
## the 3-second night summary. The fuel ring is drawn by the world view.

const D := preload("res://scripts/data/game_data.gd")
const P := preload("res://scripts/view/palette.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Kit := preload("res://scripts/ui/ui_kit.gd")

const HP_RECT := Rect2(40, 36, 300, 24)
const XP_RECT := Rect2(0, 1072, 1920, 8)

var sim
var _ghost_from := 1.0
var _ghost_left := 0.0
var _last_hp_frac := 1.0
var _vignette := 0.0
var _banner_left := 0.0
var _toast_left := 0.0
var _time := 0.0

var _hp_label: Label
var _timer_label: Label
var _sub_timer_label: Label
var _level_label: Label
var _hint_label: Label
var _banner: Label
var _banner_sub: Label
var _toast: Label
var _summary: VBoxContainer
var _summary_title: Label
var _summary_lines: Label
var _vignette_rect: TextureRect


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Kit.theme()

	var g := Gradient.new()
	g.set_color(0, Color(P.DANGER, 0.0))
	g.set_color(1, Color(P.DANGER, 0.8))
	g.add_point(0.6, Color(P.DANGER, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.15, 0.5)
	_vignette_rect = TextureRect.new()
	_vignette_rect.texture = tex
	_vignette_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = MOUSE_FILTER_IGNORE
	_vignette_rect.modulate.a = 0.0
	add_child(_vignette_rect)

	_hp_label = _place(Kit.label("", 22), Vector2(HP_RECT.end.x + 14, HP_RECT.position.y - 4))
	_timer_label = Kit.label("", 40, P.TEXT, true)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.size = Vector2(800, 70)
	_place(_timer_label, Vector2(560, 18))
	_sub_timer_label = Kit.label("", 22, P.TEXT_DIM)
	_sub_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_timer_label.size = Vector2(800, 40)
	_place(_sub_timer_label, Vector2(560, 86))
	_level_label = _place(Kit.label("", 22, P.CORE, true), Vector2(16, 1030))

	_hint_label = Kit.label("", 30, P.CORE)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.size = Vector2(1200, 50)
	_place(_hint_label, Vector2(360, 540 - 160))

	_banner = Kit.label("", 76, P.LIGHT, true)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.size = Vector2(1200, 110)
	_place(_banner, Vector2(360, 200))
	_banner_sub = Kit.label("NIGHT_BANNER_SUB", 28, P.TEXT_DIM)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.size = Vector2(1200, 50)
	_place(_banner_sub, Vector2(360, 304))

	_toast = Kit.label("", 28, P.CORE)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.size = Vector2(1200, 50)
	_place(_toast, Vector2(360, 700))

	_summary = VBoxContainer.new()
	_summary.alignment = BoxContainer.ALIGNMENT_CENTER
	_summary.add_theme_constant_override("separation", 8)
	_summary.size = Vector2(1200, 220)
	_summary.position = Vector2(360, 140)
	_summary.mouse_filter = MOUSE_FILTER_IGNORE
	_summary_title = Kit.label("", 60, P.LIGHT, true)
	_summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_lines = Kit.label("", 30, P.TEXT)
	_summary_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary.add_child(_summary_title)
	_summary.add_child(_summary_lines)
	add_child(_summary)
	_summary.visible = false


func _place(c: Control, pos: Vector2) -> Control:
	c.position = pos
	add_child(c)
	return c


func set_sim(s) -> void:
	sim = s
	_last_hp_frac = 1.0
	_ghost_left = 0.0
	_vignette = 0.0
	_banner_left = 0.0
	_toast_left = 0.0
	_summary.visible = false


func handle_event(ev: Dictionary) -> void:
	match ev["type"]:
		"hurt":
			_vignette = 1.0
		"night_start":
			_banner.text = Loc.f("NIGHT_BANNER", {"n": ev["night"]})
			_banner_left = 2.4
		"night_end":
			_summary_title.text = Loc.f("NIGHT_END_TITLE", {"n": ev["night"]})
			_summary_lines.text = "%s    %s    %s" % [
				Loc.f("SUMMARY_KILLS", {"v": ev["kills"]}),
				Loc.f("SUMMARY_SHARDS", {"v": ev["shards"]}),
				Loc.f("SUMMARY_HEAL", {"v": int(ev["healed"])})]
		"maxed_heal":
			_toast.text = Loc.f("MAXED_HEAL", {"v": int(ev["healed"])})
			_toast_left = 2.0
		"timer_done":
			if not sim.enemies.is_empty():
				_toast.text = tr("TIMER_DONE")
				_toast_left = 2.5


func refresh(dt: float, frozen: bool) -> void:
	if sim == null:
		return
	if not frozen:
		_time += dt
		_vignette = maxf(0.0, _vignette - dt / 0.35)
		_banner_left = maxf(0.0, _banner_left - dt)
		_toast_left = maxf(0.0, _toast_left - dt)
		_ghost_left = maxf(0.0, _ghost_left - dt)

	var hp_frac: float = sim.hp / sim.max_hp
	if hp_frac < _last_hp_frac - 0.0001:
		_ghost_from = _current_ghost(_last_hp_frac)
		_ghost_left = 0.4
	_last_hp_frac = hp_frac
	_hp_label.text = "%d / %d" % [ceili(sim.hp), int(sim.max_hp)]

	var low_hp: bool = sim.hp <= 30.0 and not sim.is_over()
	var pulse := (0.18 + 0.12 * sin(_time * TAU * 1.2)) if low_hp else 0.0
	_vignette_rect.modulate.a = maxf(_vignette * 0.9, pulse)

	var last10: bool = sim.spawning and sim.night_time_left <= 10.0 and sim.state == Sim.State.PLAYING
	_timer_label.text = Loc.f("NIGHT_TIMER", {"n": sim.night, "t": Kit.format_time(sim.night_time_left)})
	_timer_label.add_theme_font_size_override("font_size", 54 if last10 else 40)
	_timer_label.add_theme_color_override("font_color", P.LIGHT if last10 else P.TEXT)
	_sub_timer_label.text = ""
	_level_label.text = Loc.f("LEVEL_SHORT", {"v": sim.level})

	_hint_label.text = tr(sim.hint) if sim.hint != "" else ""
	_hint_label.modulate.a = 0.75 + 0.25 * sin(_time * 4.0)

	var b := clampf(minf(_banner_left / 0.5, (2.4 - _banner_left) / 0.3), 0.0, 1.0)
	_banner.modulate.a = b
	_banner_sub.modulate.a = b
	_toast.modulate.a = clampf(_toast_left / 0.4, 0.0, 1.0)
	_summary.visible = sim.state == Sim.State.SUMMARY
	queue_redraw()


func _current_ghost(target: float) -> float:
	if _ghost_left <= 0.0:
		return target
	return lerpf(target, _ghost_from, _ghost_left / 0.4)


func _draw() -> void:
	if sim == null:
		return
	var hp_frac: float = clampf(sim.hp / sim.max_hp, 0.0, 1.0)
	var ghost := clampf(_current_ghost(hp_frac), 0.0, 1.0)
	draw_rect(HP_RECT.grow(3), Color(P.NIGHT, 0.8))
	draw_rect(HP_RECT, Color(P.DEEP, 1.0))
	draw_rect(Rect2(HP_RECT.position, Vector2(HP_RECT.size.x * ghost, HP_RECT.size.y)), Color(P.CORE, 0.85))
	draw_rect(Rect2(HP_RECT.position, Vector2(HP_RECT.size.x * hp_frac, HP_RECT.size.y)), P.DANGER)
	draw_rect(HP_RECT.grow(3), P.STONE_RIM, false, 2.0)

	var xp_frac := float(sim.xp) / float(sim.xp_needed())
	draw_rect(XP_RECT, Color(P.DEEP, 0.95))
	draw_rect(Rect2(XP_RECT.position, Vector2(XP_RECT.size.x * xp_frac, XP_RECT.size.y)), P.CORE)
