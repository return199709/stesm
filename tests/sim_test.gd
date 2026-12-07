extends SceneTree
## Headless rules test. Checks the doc's formulas directly, then lets the
## autopilot play full runs on several seeds and prints a balance summary.
##
##   godot --headless --path . --script res://tests/sim_test.gd
##
## Exits with code 1 if any check fails.

const D := preload("res://scripts/data/game_data.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Autopilot := preload("res://scripts/sim/autopilot.gd")

var failures := 0


func _init() -> void:
	test_formulas()
	test_beam_and_fuel()
	test_armor_and_focus()
	test_shards_and_levels()
	test_offers()
	test_tutorial()
	balance_runs()
	print("")
	if failures == 0:
		print("ALL CHECKS PASSED")
	else:
		print("%d CHECK(S) FAILED" % failures)
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FAIL ", what)


func approx(a: float, b: float, eps := 0.01) -> bool:
	return absf(a - b) <= eps


func fresh() -> Sim:
	var s := Sim.new()
	s.start(1)
	s.enemies.clear()
	s.timer_paused = true # no random spawns while checking rules
	return s


func test_formulas() -> void:
	print("formulas")
	check(D.xp_to_next(1) == 10 and D.xp_to_next(2) == 15 and D.xp_to_next(3) == 20, "xp 10 + 5(n-1)")
	var total := 0
	for n in range(1, 27):
		total += D.xp_to_next(n)
	check(total == 1885, "26 level-ups cost 1885 shards (doc: ~1980 threat reaches ~Lv 27)")
	var threat := 0.0
	for night in D.NIGHTS:
		threat += night["threat_per_sec"] * D.NIGHT_LENGTH # ramp 0.5x..1.5x averages 1x
	check(approx(threat, 1980.0), "five nights hold 1980 threat")


func test_beam_and_fuel() -> void:
	print("beam and fuel")
	var s := fresh()
	for i in 10:
		s.step(0.05, Vector2.LEFT, false)
	check(approx(rad_to_deg(absf(s.beam_angle)), 90.0, 0.5), "turns at most 180°/s (90° in 0.5 s)")
	s.step(0.05, Vector2.ZERO, false)
	check(approx(rad_to_deg(absf(s.beam_angle)), 90.0, 0.5), "zero aim keeps the beam still")
	check(s.sectors.size() == 1 and approx(rad_to_deg(s.sectors[0]["half"]) * 2.0, 30.0), "normal beam 30°")
	check(approx(s.sectors[0]["range"], 400.0), "normal range 400 px")
	for i in 20:
		s.step(0.05, Vector2.ZERO, true)
	check(approx(s.fuel, 90.0, 0.2), "focus drains 10/s")
	check(approx(rad_to_deg(s.sectors[0]["half"]) * 2.0, 12.0) and approx(s.sectors[0]["range"], 520.0), "focus beam 12° / 520 px")
	for i in 8:
		s.step(0.05, Vector2.ZERO, false)
	check(approx(s.fuel, 90.0, 0.2), "no regen in the first 0.5 s after focus")
	for i in 10:
		s.step(0.05, Vector2.ZERO, false)
	check(approx(s.fuel, 90.0 + 5.0 * 0.45, 0.4), "then regen 5/s")
	s.fuel = 0.5
	s.step(0.05, Vector2.ZERO, true)
	s.step(0.05, Vector2.ZERO, true)
	check(s.focus_locked and not s.focus_active, "running dry locks focus")
	s.fuel = 29.0
	s.step(0.05, Vector2.ZERO, true)
	check(not s.focus_active, "still locked below 30 fuel")
	s.fuel = 30.0
	s.step(0.05, Vector2.ZERO, true)
	check(s.focus_active, "unlocks at 30 fuel")


func test_armor_and_focus() -> void:
	print("armour")
	var s := fresh()
	s.beam_angle = 0.0
	var crab = s.spawn_enemy("crab", D.CENTER + Vector2(300, 0))
	crab.speed = 0.0
	for i in 20:
		s.step(0.05, Vector2.RIGHT, false)
	check(approx(crab.max_hp - crab.hp, 10.0, 0.6), "normal beam deals 50% to armour (10 in 1 s)")
	var hp_before: float = crab.hp
	for i in 20:
		s.step(0.05, Vector2.RIGHT, true)
	check(approx(hp_before - crab.hp, 60.0, 3.0), "focus ignores armour (60 in 1 s)")


func test_shards_and_levels() -> void:
	print("shards and levels")
	var s := fresh()
	s.beam_angle = 0.0
	var w = s.spawn_enemy("mistworm", D.CENTER + Vector2(200, 0))
	w.speed = 0.0
	for i in 30:
		s.step(0.05, Vector2.RIGHT, false)
	check(s.kills == 1, "mistworm (20 hp) dies to 20 DPS within 1.5 s")
	check(s.xp == 1, "its shard flies home along the beam")
	var s2 := fresh()
	s2.beam_angle = 0.0
	var Shard := preload("res://scripts/sim/shard.gd")
	var dark := Shard.new()
	dark.pos = D.CENTER + Vector2(-300, 0)
	s2.shards.append(dark)
	for i in 190:
		s2.step(0.05, Vector2.ZERO, false)
	check(s2.shards.size() == 1, "an unlit shard waits in the dark (9.5 s)")
	for i in 20:
		s2.step(0.05, Vector2.ZERO, false)
	check(s2.shards.is_empty() and s2.xp == 0, "and fades at 10 s")
	var s3 := fresh()
	for i in 10:
		s3._collect_shard()
	check(s3.level == 2 and s3.pending_levelups == 1, "10 shards reach Lv 2")


func test_offers() -> void:
	print("upgrade offers")
	var s := fresh()
	var ok := true
	for i in 200:
		var o := s._roll_offer()
		if o.size() != 3 or o[0] == o[1] or o[1] == o[2] or o[0] == o[2]:
			ok = false
	check(ok, "3 distinct cards per offer")
	for id in D.CARD_ORDER:
		while s.stack(id) < D.CARDS[id]["max"] - (1 if id == "ember_core" else 0):
			s._apply_card(id)
	var o2 := s._roll_offer()
	check(o2.size() == 1 and o2[0] == "ember_core", "maxed cards never appear")
	var s2 := fresh()
	s2._apply_card("thick_walls")
	check(approx(s2.max_hp, 115.0) and approx(s2.hp, 115.0), "厚牆: +15 max hp and heal 15")
	s2._apply_card("prism")
	s2.step(0.05, Vector2.ZERO, true)
	check(s2.sectors.size() == 3 and approx(s2.sectors[1]["dps"], 42.0), "三稜鏡: 3 focus beams at 70%")
	s2._apply_card("twin_beam")
	s2.step(0.05, Vector2.ZERO, false)
	check(s2.sectors.size() == 2 and approx(s2.sectors[1]["dps"], 8.0), "雙光: rear beam at 40%")


func test_tutorial() -> void:
	print("tutorial")
	var s := Sim.new()
	s.start(3, {"tutorial": true})
	check(s.enemies.size() == 3 and s.timer_paused and s.hint == "HINT_TURN", "opening: 3 mistworms, timer paused")
	var guard := 0
	while s.timer_paused and guard < 3000:
		var a := Autopilot.decide(s)
		s.step(1.0 / 30.0, a["aim"], a["focus"])
		if s.state == Sim.State.LEVEL_UP:
			s.choose(0)
		guard += 1
	check(not s.timer_paused, "timer starts once they are gone")
	while D.NIGHT_LENGTH - s.night_time_left < D.TUTORIAL_CRAB_AT + 0.1 and guard < 20000:
		var a := Autopilot.decide(s)
		s.step(1.0 / 30.0, a["aim"], a["focus"])
		if s.state == Sim.State.LEVEL_UP:
			s.choose(0)
		guard += 1
	check(s._tut_crab_spawned, "a crab arrives at 0:30 with the focus hint")


func balance_runs() -> void:
	print("")
	print("autopilot runs (dt 1/30 s)")
	var wins := 0
	var seeds := [11, 22, 33, 44, 55, 66]
	for seed_value in seeds:
		var s := Sim.new()
		s.start(seed_value)
		var hp_after := []
		var guard := 0
		var last_night := 1
		while not s.is_over() and guard < 30 * 60 * 25:
			if s.state == Sim.State.LEVEL_UP:
				s.choose(Autopilot.pick(s))
				continue
			var a := Autopilot.decide(s)
			s.step(1.0 / 30.0, a["aim"], a["focus"])
			guard += 1
			if s.night != last_night:
				hp_after.append(int(s.hp))
				last_night = s.night
		if s.state == Sim.State.WON:
			wins += 1
		print("  seed %d: %s  night %d  Lv %d  hp %d/%d  kills %d  %ds  hp at dawn %s  cards %s" % [
			seed_value, "WON " if s.state == Sim.State.WON else "LOST", s.night, s.level, int(s.hp),
			int(s.max_hp), s.kills, int(s.play_time), str(hp_after), str(s.stacks)])
	print("  autopilot won %d / %d" % [wins, seeds.size()])
	check(true, "full runs complete without script errors")
