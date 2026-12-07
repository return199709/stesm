extends RefCounted
## The whole rules of one run, with no nodes and no rendering.
##
## Each frame the game calls step(dt, aim_dir, focus_held); the view reads the
## public state and drains `events`. Given the same seed and inputs a run plays
## out the same way, which is what tests/sim_test.gd relies on.

const D := preload("res://scripts/data/game_data.gd")
const Enemy := preload("res://scripts/sim/enemy.gd")
const Shard := preload("res://scripts/sim/shard.gd")

enum State { PLAYING, NIGHT_CLEAR, SUMMARY, LEVEL_UP, WON, LOST }

var rng := RandomNumberGenerator.new()
var state: int = State.PLAYING
## Per-run copies of the tables so islands (and tests) can modify them.
var nights: Array = D.NIGHTS.duplicate(true)
var enemy_table: Dictionary = D.ENEMIES.duplicate(true)
var new_enemy_weight := D.NEW_ENEMY_WEIGHT
var night_length := D.NIGHT_LENGTH # shortened by --night-length for testing
var demo := false # title screen: only the beam moves

# Lighthouse
var hp := D.LIGHTHOUSE_MAX_HP
var max_hp := D.LIGHTHOUSE_MAX_HP

# Beam
var beam_angle := 0.0
var fuel := D.FUEL_MAX
var focus_active := false
var focus_locked := false
var since_focus := 99.0
var sectors: Array = [] # beams this frame, see _sector()

# Night
var night := 1
var night_time_left := D.NIGHT_LENGTH
var spawning := true
var timer_paused := false
var threat_budget := 0.0
var next_kind := ""
var summary_left := 0.0

# Entities
var enemies: Array = []
var shards: Array = []

# Progression
var level := 1
var xp := 0
var pending_levelups := 0
var slowmo_left := 0.0
var offer: Array[String] = []
var stacks := {}
var picked: Array[String] = []
var rerolls := D.REROLLS_PER_RUN
var levelups_seen := 0
var _resume_state: int = State.PLAYING

# Stats
var kills := 0
var night_kills := 0
var night_shards := 0
var play_time := 0.0
var nights_survived := 0

# Tutorial (first run, night 1 only)
var tutorial := false
var hint := ""
var _tut_opening := false
var _tut_crab_spawned := false
var _tut_crab_alive := false
var _tut_shard_hint_done := false

var events: Array = []
var _tick_acc := 0.0


## opts: tutorial (bool); debug: night (int), cards (Array of ids),
## night_length (seconds)
func start(seed_value: int, opts: Dictionary = {}) -> void:
	rng.seed = seed_value
	night_length = opts.get("night_length", D.NIGHT_LENGTH)
	tutorial = opts.get("tutorial", false)
	for id in opts.get("cards", []):
		if D.CARDS.has(id):
			_apply_card(id)
	var first_night: int = clampi(opts.get("night", 1), 1, nights.size())
	nights_survived = first_night - 1
	_start_night(first_night)


func start_demo() -> void:
	demo = true
	state = State.PLAYING
	_rebuild_sectors()


func stack(id: String) -> int:
	return stacks.get(id, 0)


func is_over() -> bool:
	return state == State.WON or state == State.LOST


func xp_needed() -> int:
	return D.xp_to_next(level)


# --- Frame -------------------------------------------------------------------

## aim_dir: where the player points, relative to the lighthouse. Vector2.ZERO
## keeps the beam where it is (stick released).
func step(dt: float, aim_dir: Vector2, focus_held: bool) -> void:
	dt = minf(dt, 0.05)
	if demo:
		_update_beam(dt, aim_dir, false)
		return
	if state == State.LEVEL_UP or is_over():
		return

	if slowmo_left > 0.0:
		slowmo_left -= dt
		dt *= D.LEVELUP_SLOWMO_SCALE
		if slowmo_left <= 0.0:
			_open_offer()
			return

	if state == State.SUMMARY:
		_update_beam(dt, aim_dir, false)
		summary_left -= dt
		if summary_left <= 0.0:
			_start_night(night + 1)
		return

	play_time += dt
	_update_beam(dt, aim_dir, focus_held)
	_update_timer_and_spawns(dt)
	_update_enemies(dt)
	_tick_acc += dt
	while _tick_acc >= D.DAMAGE_TICK:
		_tick_acc -= D.DAMAGE_TICK
		_apply_beam_damage(D.DAMAGE_TICK)
	_update_shards(dt)
	_purge()
	_update_tutorial()
	if is_over():
		return
	_check_night_end()

	if pending_levelups > 0 and slowmo_left <= 0.0 and (state == State.PLAYING or state == State.NIGHT_CLEAR):
		slowmo_left = D.LEVELUP_SLOWMO
		events.append({"type": "levelup", "level": level})


# --- Beam --------------------------------------------------------------------

func _update_beam(dt: float, aim_dir: Vector2, focus_held: bool) -> void:
	if aim_dir.length_squared() > 0.0001:
		beam_angle = rotate_toward(beam_angle, aim_dir.angle(), deg_to_rad(D.TURN_SPEED_DEG) * dt)
	beam_angle = wrapf(beam_angle, -PI, PI)

	if focus_locked and fuel >= D.FUEL_UNLOCK:
		focus_locked = false
	var was_focus := focus_active
	focus_active = focus_held and not focus_locked and fuel > 0.0
	if focus_active:
		since_focus = 0.0
		fuel -= D.FUEL_DRAIN * maxf(0.0, 1.0 - D.FUEL_SAVER_CUT * stack("fuel_saver")) * dt
		if fuel <= 0.0:
			fuel = 0.0
			focus_active = false
			focus_locked = true
			events.append({"type": "fuel_out"})
	else:
		since_focus += dt
		if since_focus >= D.FUEL_REGEN_DELAY:
			fuel = minf(D.FUEL_MAX, fuel + D.FUEL_REGEN * dt)
	if focus_active and not was_focus:
		events.append({"type": "focus_on"})
	_rebuild_sectors()


func _rebuild_sectors() -> void:
	sectors.clear()
	var dps_mult := 1.0 + D.EMBER_CORE_DPS * stack("ember_core")
	var range_bonus := D.LONG_FOCUS_RANGE * stack("long_focus")
	var n_half := deg_to_rad(D.NORMAL_ANGLE_DEG + D.WIDE_LENS_DEG * stack("wide_lens")) * 0.5
	var n_range := D.NORMAL_RANGE + range_bonus
	var n_dps := D.NORMAL_DPS * dps_mult
	if focus_active:
		var f_half := deg_to_rad(D.FOCUS_ANGLE_DEG) * 0.5
		var f_range := D.FOCUS_RANGE + range_bonus
		var f_dps := D.FOCUS_DPS * dps_mult
		if stack("prism") > 0:
			for k in [-1, 0, 1]:
				sectors.append(_sector(beam_angle + k * deg_to_rad(D.PRISM_SPREAD_DEG), f_half, f_range, f_dps * D.PRISM_DPS, true))
		else:
			sectors.append(_sector(beam_angle, f_half, f_range, f_dps, true))
	else:
		sectors.append(_sector(beam_angle, n_half, n_range, n_dps, false))
	if stack("twin_beam") > 0:
		# "反方向多一道一般光束，DPS 為主光束的 40%，不會聚焦": read as 40% of the normal beam.
		var s := _sector(beam_angle + PI, n_half, n_range, n_dps * D.TWIN_BEAM_DPS, false)
		s["twin"] = true
		sectors.append(s)


func _sector(angle: float, half: float, reach: float, dps: float, focus: bool) -> Dictionary:
	return {"angle": wrapf(angle, -PI, PI), "half": half, "range": reach, "dps": dps, "focus": focus, "twin": false}


## Angular distance from the sector's centre line, or -1 if p is outside it.
static func sector_offset(s: Dictionary, p: Vector2) -> float:
	var d := p - D.CENTER
	if d.length_squared() > s["range"] * s["range"]:
		return -1.0
	var off := absf(angle_difference(s["angle"], d.angle()))
	return off if off <= s["half"] else -1.0


func in_any_beam(p: Vector2) -> bool:
	for s in sectors:
		if sector_offset(s, p) >= 0.0:
			return true
	return false


func _apply_beam_damage(t: float) -> void:
	var hot := stack("hot_spot") > 0
	var hot_half := deg_to_rad(D.HOT_SPOT_DEG)
	for e in enemies:
		if e.dead:
			continue
		var dmg := 0.0
		for s in sectors:
			var off := sector_offset(s, e.pos)
			if off < 0.0:
				continue
			var d: float = s["dps"] * t
			if e.armored and not s["focus"]:
				d *= 1.0 - D.ARMOR_REDUCTION
			if hot and off <= hot_half:
				d *= D.HOT_SPOT_MULT
			dmg += d
		if dmg > 0.0:
			_damage_enemy(e, dmg)


func _damage_enemy(e, amount: float) -> void:
	e.hp -= amount
	events.append({"type": "hit", "enemy": e})
	if e.hp <= 0.0:
		e.dead = true
		kills += 1
		night_kills += 1
		for i in e.threat:
			var sh := Shard.new()
			sh.pos = e.pos + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * D.SHARD_SCATTER
			sh.spin = rng.randf() * TAU
			shards.append(sh)
		events.append({"type": "death", "pos": e.pos, "kind": e.kind, "threat": e.threat})


# --- Spawning ----------------------------------------------------------------

func _update_timer_and_spawns(dt: float) -> void:
	if timer_paused or not spawning:
		return
	night_time_left -= dt
	var frac := clampf(1.0 - night_time_left / night_length, 0.0, 1.0)
	var rate: float = nights[night - 1]["threat_per_sec"] * lerpf(D.SPAWN_RAMP_START, D.SPAWN_RAMP_END, frac)
	threat_budget += rate * dt
	if next_kind == "":
		next_kind = _pick_kind()
	while threat_budget >= enemy_table[next_kind]["threat"]:
		threat_budget -= enemy_table[next_kind]["threat"]
		spawn_enemy(next_kind, _edge_point())
		next_kind = _pick_kind()
	if night_time_left <= 0.0:
		night_time_left = 0.0
		spawning = false
		events.append({"type": "timer_done"})


func _pick_kind() -> String:
	var kinds: Array[String] = []
	var weights: Array[float] = []
	for n in night:
		for k in nights[n]["new"]:
			kinds.append(k)
			weights.append(new_enemy_weight if n == night - 1 else 1.0)
	return kinds[rng.rand_weighted(PackedFloat32Array(weights))]


func _edge_point() -> Vector2:
	var m := D.SPAWN_MARGIN
	var w := D.SCREEN.x + 2.0 * m
	var h := D.SCREEN.y + 2.0 * m
	var u := rng.randf() * 2.0 * (w + h)
	if u < w:
		return Vector2(-m + u, -m)
	u -= w
	if u < h:
		return Vector2(D.SCREEN.x + m, -m + u)
	u -= h
	if u < w:
		return Vector2(D.SCREEN.x + m - u, D.SCREEN.y + m)
	u -= w
	return Vector2(-m, D.SCREEN.y + m - u)


func spawn_enemy(kind: String, at: Vector2):
	var t: Dictionary = enemy_table[kind]
	var e := Enemy.new()
	e.kind = kind
	e.pos = at
	e.max_hp = t["hp"] * nights[night - 1]["hp_mult"]
	e.hp = e.max_hp
	e.speed = t["speed"]
	e.contact = t["contact"]
	e.threat = t["threat"]
	e.radius = t["radius"]
	e.armored = t["armored"]
	e.flying = t["flying"]
	e.anim = rng.randf() * TAU
	enemies.append(e)
	return e


# --- Enemies & shards ----------------------------------------------------------

func _update_enemies(dt: float) -> void:
	for e in enemies:
		if e.dead:
			continue
		var to_c: Vector2 = D.CENTER - e.pos
		var dist := to_c.length()
		var reach: float = D.LIGHTHOUSE_RADIUS + e.radius * 0.5
		var move: float = e.speed * dt
		if dist - move <= reach:
			_hurt_lighthouse(e)
			if is_over():
				return
			continue
		e.pos += to_c / dist * move
		e.lit = in_any_beam(e.pos)


func _hurt_lighthouse(e) -> void:
	e.dead = true
	hp -= e.contact
	events.append({"type": "hurt", "amount": e.contact, "pos": e.pos})
	if hp <= 0.0:
		hp = 0.0
		state = State.LOST
		events.append({"type": "lost"})


func _update_shards(dt: float) -> void:
	for s in shards:
		if s.done:
			continue
		s.spin += dt * 3.0
		if s.flying:
			var to_c: Vector2 = D.CENTER - s.pos
			var dist := to_c.length()
			var move: float = D.SHARD_FLY_SPEED * dt
			if dist <= move + D.SHARD_COLLECT_RADIUS:
				s.done = true
				_collect_shard()
			else:
				s.pos += to_c / dist * move
		else:
			s.age += dt
			if in_any_beam(s.pos):
				s.flying = true
			elif s.age >= D.SHARD_LIFETIME:
				s.done = true
				events.append({"type": "shard_lost", "pos": s.pos})


func _collect_shard() -> void:
	xp += 1
	night_shards += 1
	if tutorial and not _tut_shard_hint_done:
		_tut_shard_hint_done = true
		if hint == "HINT_SHARD":
			hint = ""
	events.append({"type": "collect"})
	while xp >= D.xp_to_next(level):
		xp -= D.xp_to_next(level)
		level += 1
		pending_levelups += 1


func _purge() -> void:
	enemies = enemies.filter(func(e): return not e.dead)
	shards = shards.filter(func(s): return not s.done)


# --- Nights ------------------------------------------------------------------

func _start_night(n: int) -> void:
	night = n
	night_time_left = night_length
	spawning = true
	threat_budget = 0.0
	next_kind = ""
	night_kills = 0
	night_shards = 0
	state = State.PLAYING
	events.append({"type": "night_start", "night": n})
	if tutorial and n == 1:
		_tut_opening = true
		timer_paused = true
		hint = "HINT_TURN"
		for i in 3:
			var e = spawn_enemy("mistworm", Vector2(D.SCREEN.x + D.SPAWN_MARGIN, D.CENTER.y + (i - 1) * 90.0))
			e.tutorial = true


func _check_night_end() -> void:
	if state == State.PLAYING and not spawning and enemies.is_empty():
		state = State.NIGHT_CLEAR
		for s in shards:
			s.flying = true # dawn sweeps the leftover shards home
	if state == State.NIGHT_CLEAR and shards.is_empty() and pending_levelups == 0 and slowmo_left <= 0.0:
		nights_survived = night
		if tutorial:
			tutorial = false
			hint = ""
		if night >= nights.size():
			state = State.WON
			events.append({"type": "won"})
		else:
			var healed := minf(D.NIGHT_END_HEAL, max_hp - hp)
			hp += healed
			state = State.SUMMARY
			summary_left = D.SUMMARY_TIME
			events.append({"type": "night_end", "night": night, "kills": night_kills, "shards": night_shards, "healed": healed})


func _update_tutorial() -> void:
	if not tutorial:
		return
	if _tut_opening:
		var left := enemies.filter(func(e): return e.tutorial)
		if left.is_empty():
			_tut_opening = false
			timer_paused = false
			if hint == "HINT_TURN":
				hint = ""
	if not _tut_shard_hint_done and hint == "" and not shards.is_empty():
		hint = "HINT_SHARD"
	if not _tut_crab_spawned and not _tut_opening and night_length - night_time_left >= D.TUTORIAL_CRAB_AT:
		_tut_crab_spawned = true
		_tut_crab_alive = true
		var crab = spawn_enemy("crab", Vector2(D.SCREEN.x + D.SPAWN_MARGIN, D.CENTER.y - 120.0))
		crab.tutorial = true
		hint = "HINT_FOCUS"
	if _tut_crab_alive and enemies.filter(func(e): return e.tutorial and e.kind == "crab").is_empty():
		_tut_crab_alive = false
		if hint == "HINT_FOCUS":
			hint = ""


# --- Level-ups -----------------------------------------------------------------

func _open_offer() -> void:
	slowmo_left = 0.0
	offer = _roll_offer()
	if offer.is_empty():
		var healed := minf(D.MAXED_LEVELUP_HEAL * pending_levelups, max_hp - hp)
		hp += healed
		pending_levelups = 0
		events.append({"type": "maxed_heal", "healed": healed})
		return
	_resume_state = state
	state = State.LEVEL_UP
	levelups_seen += 1


func _roll_offer() -> Array[String]:
	var result: Array[String] = []
	for i in D.CARD_CHOICES:
		var pools := {}
		for id in D.CARD_ORDER:
			if stack(id) < D.CARDS[id]["max"] and not result.has(id):
				var r: String = D.CARDS[id]["rarity"]
				if not pools.has(r):
					pools[r] = []
				pools[r].append(id)
		if pools.is_empty():
			break
		var rarities: Array = pools.keys()
		var weights := PackedFloat32Array()
		for r in rarities:
			weights.append(D.RARITY_WEIGHTS[r])
		var pool: Array = pools[rarities[rng.rand_weighted(weights)]]
		result.append(pool[rng.randi() % pool.size()])
	return result


func choose(index: int) -> void:
	if state != State.LEVEL_UP or index < 0 or index >= offer.size():
		return
	var id := offer[index]
	_apply_card(id)
	picked.append(id)
	pending_levelups -= 1
	events.append({"type": "picked", "card": id})
	if pending_levelups > 0:
		offer = _roll_offer()
		if not offer.is_empty():
			levelups_seen += 1
			return
		pending_levelups = 0
	offer = []
	state = _resume_state


func reroll() -> bool:
	if state != State.LEVEL_UP or rerolls <= 0:
		return false
	rerolls -= 1
	offer = _roll_offer()
	events.append({"type": "reroll"})
	return true


func _apply_card(id: String) -> void:
	stacks[id] = stack(id) + 1
	if id == "thick_walls":
		max_hp += D.THICK_WALLS_HP
		hp = minf(max_hp, hp + D.THICK_WALLS_HP)
	_rebuild_sectors()


## Abandoning counts as a loss (pause menu → 放棄本局).
func abandon() -> void:
	if not is_over():
		state = State.LOST
		events.append({"type": "lost"})
