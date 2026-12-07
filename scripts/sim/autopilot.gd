extends RefCounted
## A simple bot that plays the sim. Used by the headless balance test and by the
## --autoplay flag (attract mode, screenshots). It is deliberately not optimal:
## it approximates an attentive first-time player.

const D := preload("res://scripts/data/game_data.gd")


## Returns {"aim": Vector2 (direction from the lighthouse), "focus": bool}.
static func decide(sim) -> Dictionary:
	var turn := deg_to_rad(D.TURN_SPEED_DEG)
	var best = null
	var best_score := INF
	for e in sim.enemies:
		var d: Vector2 = e.pos - D.CENTER
		var dist := d.length()
		if dist > D.FOCUS_RANGE + 200.0:
			continue
		var eta: float = (dist - D.LIGHTHOUSE_RADIUS) / e.speed
		var swing := absf(angle_difference(sim.beam_angle, d.angle())) / turn
		var score: float = eta + swing * 1.5 - e.threat * 0.4
		if score < best_score:
			best_score = score
			best = e

	var aim := Vector2.ZERO
	var focus := false
	if best != null:
		var d: Vector2 = best.pos - D.CENTER
		aim = d
		var dist := d.length()
		var normal_reach: float = D.NORMAL_RANGE + D.LONG_FOCUS_RANGE * sim.stack("long_focus")
		var lined_up := absf(angle_difference(sim.beam_angle, d.angle())) < deg_to_rad(5.0)
		if best.armored and dist < D.FOCUS_RANGE and lined_up:
			# Burn shells, but keep a reserve unless the crab is about to land.
			focus = sim.fuel > 15.0 or dist < 200.0 or sim.focus_active
		elif dist > normal_reach and dist < D.FOCUS_RANGE and sim.fuel > 70.0 and lined_up:
			focus = true

	# Nothing urgent: sweep up shards that are about to fade.
	if best == null or best_score > 7.0:
		var oldest = null
		for s in sim.shards:
			if not s.flying and (oldest == null or s.age > oldest.age):
				oldest = s
		if oldest != null:
			aim = oldest.pos - D.CENTER
			focus = false
	return {"aim": aim, "focus": focus}


## Picks the first offered card the bot likes best, by a fixed preference list.
static func pick(sim) -> int:
	var pref := ["prism", "ember_core", "twin_beam", "wide_lens", "hot_spot", "thick_walls", "long_focus", "fuel_saver"]
	var best := 0
	var best_rank := 999
	for i in sim.offer.size():
		var rank := pref.find(sim.offer[i])
		if rank >= 0 and rank < best_rank:
			best_rank = rank
			best = i
	return best
