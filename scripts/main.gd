extends Node
## Screen flow: title → nights (with level-up and pause overlays) → result.
## Owns the Sim and feeds it input; views only read from it.
##
## Debug flags (after "--" on the command line, or in the editor's
## Project Settings → Editor → Run → Main Run Args):
##   --autoplay           the autopilot plays (attract mode, captures)
##   --night=3            start at night 3
##   --cards=prism,...    start with these cards
##   --seed=42            fixed seed
##   --tutorial / --no-tutorial
##   --lang=zh_TW|en      override the language
##   --hp=5               start with this much health (to test defeat)
##   --night-length=20    seconds per night instead of 180

const D := preload("res://scripts/data/game_data.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Autopilot := preload("res://scripts/sim/autopilot.gd")
const InputSetup := preload("res://scripts/input_setup.gd")
const WorldView := preload("res://scripts/view/world_view.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const CardScreen := preload("res://scripts/ui/card_screen.gd")
const TitleScreen := preload("res://scripts/ui/title_screen.gd")
const PauseMenu := preload("res://scripts/ui/pause_menu.gd")
const ResultScreen := preload("res://scripts/ui/result_screen.gd")
const Sfx := preload("res://scripts/sfx.gd")

enum Screen { TITLE, GAME, RESULT }

const RESULT_DELAY := 1.8

var screen: int = Screen.TITLE
var sim
var paused := false

var _world_root: Node2D
var _world
var _sfx
var _hud
var _cards
var _title
var _pause
var _result
var _aim_with_pad := false
var _end_left := 0.0
var _auto_pick_left := 0.0
var _opts := {}


func _ready() -> void:
	InputSetup.register()
	_parse_args()
	if _opts.has("lang"):
		TranslationServer.set_locale(_opts["lang"])

	_world_root = Node2D.new()
	add_child(_world_root)
	_world = WorldView.new()
	_world_root.add_child(_world)
	_sfx = Sfx.new()
	_world_root.add_child(_sfx)

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 1
	add_child(hud_layer)
	_hud = Hud.new()
	hud_layer.add_child(_hud)

	var top := CanvasLayer.new()
	top.layer = 2
	add_child(top)
	_title = TitleScreen.new()
	top.add_child(_title)
	_cards = CardScreen.new()
	top.add_child(_cards)
	_result = ResultScreen.new()
	top.add_child(_result)
	_pause = PauseMenu.new()
	top.add_child(_pause)

	_title.start_pressed.connect(start_run)
	_cards.picked.connect(_on_card_picked)
	_cards.reroll_requested.connect(_on_reroll)
	_pause.resume_pressed.connect(_set_paused.bind(false))
	_pause.abandon_pressed.connect(_on_abandon)
	_result.retry_pressed.connect(start_run)
	_result.title_pressed.connect(show_title)

	if _opts.has("autoplay") or _opts.has("night") or _opts.has("skip_title"):
		start_run()
	else:
		show_title()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		_opts[parts[0].replace("-", "_")] = parts[1] if parts.size() > 1 else "1"


func show_title() -> void:
	screen = Screen.TITLE
	sim = Sim.new()
	sim.start_demo()
	_world.set_sim(sim)
	_hud.visible = false
	_hud.set_sim(null)
	_cards.close()
	_result.visible = false
	_pause.visible = false
	paused = false
	_sfx.set_hum(false, 0, false)
	_title.open()


func start_run() -> void:
	screen = Screen.GAME
	sim = Sim.new()
	var seed_value: int = int(_opts["seed"]) if _opts.has("seed") else randi()
	var tutorial: bool = not Loc.get_setting("tutorial_done", false)
	if _opts.has("tutorial"):
		tutorial = true
	if _opts.has("no_tutorial") or _opts.has("autoplay") or _opts.has("night"):
		tutorial = false
	var cards: Array = Array(_opts["cards"].split(",")) if _opts.has("cards") else []
	sim.start(seed_value, {
		"tutorial": tutorial,
		"night": int(_opts.get("night", "1")),
		"cards": cards,
		"night_length": float(_opts.get("night_length", str(D.NIGHT_LENGTH))),
	})
	if _opts.has("hp"):
		sim.hp = minf(sim.max_hp, float(_opts["hp"]))
	_world.set_sim(sim)
	_hud.set_sim(sim)
	_hud.visible = true
	_title.visible = false
	_result.visible = false
	_cards.close()
	_pause.visible = false
	paused = false
	_end_left = RESULT_DELAY


func _process(delta: float) -> void:
	var aim := _read_aim()
	var frozen := paused
	match screen:
		Screen.TITLE:
			sim.step(delta, aim, false)
		Screen.GAME:
			if not paused:
				_step_game(delta, aim)
			frozen = paused or sim.state == Sim.State.LEVEL_UP
		Screen.RESULT:
			pass
	_drain_events()
	_world.advance(delta, frozen)
	_hud.refresh(delta, frozen)
	var hum_on: bool = screen == Screen.GAME and not frozen and not sim.is_over() and sim.state != Sim.State.SUMMARY
	var lit := 0
	if hum_on:
		for e in sim.enemies:
			if e.lit:
				lit += 1
	_sfx.set_hum(hum_on, lit, sim.focus_active)


func _step_game(delta: float, aim: Vector2) -> void:
	var focus := Input.is_action_pressed("focus")
	if _opts.has("autoplay"):
		var a: Dictionary = Autopilot.decide(sim)
		aim = a["aim"]
		focus = a["focus"]
	sim.step(delta, aim, focus)

	if sim.state == Sim.State.LEVEL_UP:
		if not _cards.visible:
			_cards.open(sim, sim.tutorial and sim.levelups_seen == 1)
			_auto_pick_left = 0.9
		elif _opts.has("autoplay") and _cards.is_armed():
			_auto_pick_left -= delta
			if _auto_pick_left <= 0.0:
				_cards.try_pick(Autopilot.pick(sim))
	if sim.is_over():
		_end_left -= delta
		if _end_left <= 0.0:
			_show_result()


func _show_result() -> void:
	screen = Screen.RESULT
	_cards.close()
	_result.open(sim)
	if _opts.has("autoplay"):
		get_tree().create_timer(4.0).timeout.connect(func(): if screen == Screen.RESULT: start_run())


func _drain_events() -> void:
	if sim == null:
		return
	for ev in sim.events:
		_world.handle_event(ev)
		_hud.handle_event(ev)
		_sfx.handle_event(ev)
		if ev["type"] == "night_end" and ev["night"] == 1:
			Loc.set_setting("tutorial_done", true)
	sim.events.clear()


func _read_aim() -> Vector2:
	var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.2)
	if stick != Vector2.ZERO:
		_aim_with_pad = true
		return stick
	if _aim_with_pad:
		return Vector2.ZERO # stick released: the beam stays put
	return _world_root.get_global_mouse_position() - D.CENTER


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_aim_with_pad = false


func _unhandled_input(event: InputEvent) -> void:
	if screen != Screen.GAME:
		return
	if event.is_action_pressed("pause") and not sim.is_over():
		_set_paused(not paused)
		get_viewport().set_input_as_handled()
		return
	if paused or not _cards.visible:
		return
	for i in 3:
		if event.is_action_pressed("pick_%d" % (i + 1)):
			_cards.try_pick(i)
			get_viewport().set_input_as_handled()
	if event.is_action_pressed("reroll"):
		_on_reroll()
		get_viewport().set_input_as_handled()


func _on_card_picked(index: int) -> void:
	sim.choose(index)
	if sim.state == Sim.State.LEVEL_UP:
		_cards.open(sim, false)
		_auto_pick_left = 0.9
	else:
		_cards.close()


func _on_reroll() -> void:
	if _cards.is_armed() and sim.reroll():
		_cards.open(sim, false)


func _set_paused(value: bool) -> void:
	paused = value
	if paused:
		_pause.open()
	else:
		_pause.visible = false
		if _cards.visible and _cards.is_armed():
			_cards.open(sim, false)


func _on_abandon() -> void:
	sim.abandon()
	_set_paused(false)
	_end_left = 0.6
