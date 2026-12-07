extends SceneTree
## Balance sweep: the autopilot plays full runs under several rule variants and
## prints how far it got. Edit VARIANTS to try a change before touching
## game_data.gd. Takes a few minutes.
##
##   godot --headless --path . --script res://tests/balance_sweep.gd

const Sim := preload("res://scripts/sim/sim.gd")
const Autopilot := preload("res://scripts/sim/autopilot.gd")

const SEEDS := [1, 2, 3, 4, 5, 6, 7, 8]


func _init() -> void:
	run_variant("current tuning", func(_s): pass)
	run_variant("doc crab hp 90", func(s): s.enemy_table["crab"]["hp"] = 90.0)
	run_variant("threat x1.15", func(s):
		for n in s.nights:
			n["threat_per_sec"] *= 1.15)
	run_variant("new-enemy weight 1", func(s): s.new_enemy_weight = 1.0)
	quit()


func run_variant(label: String, modify: Callable) -> void:
	var nights := []
	var hp := []
	var wins := 0
	for seed_value in SEEDS:
		var s := Sim.new()
		modify.call(s)
		s.start(seed_value)
		var guard := 0
		while not s.is_over() and guard < 30 * 60 * 25:
			if s.state == Sim.State.LEVEL_UP:
				s.choose(Autopilot.pick(s))
				continue
			var a := Autopilot.decide(s)
			s.step(1.0 / 30.0, a["aim"], a["focus"])
			guard += 1
		nights.append(s.night)
		hp.append(int(s.hp))
		if s.state == Sim.State.WON:
			wins += 1
	print("%-22s won %d/%d   night reached %s   hp left %s" % [label, wins, SEEDS.size(), str(nights), str(hp)])
