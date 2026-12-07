extends Node2D
## Draws the sim: sea, island, beams, enemies, shards, the lighthouse and hit
## feedback. Everything is procedural placeholder art in the doc's palette, so
## the artist can swap in sprites later without touching the rules.
##
## Layers (children draw on top of the parent):
##   self    sea and island
##   beams   additive light
##   bodies  enemies, shards, lighthouse, fuel ring
##   glow    additive particles and rings
##   tint    full-screen dawn / blackout fades

const D := preload("res://scripts/data/game_data.gd")
const P := preload("res://scripts/view/palette.gd")
const Sim := preload("res://scripts/sim/sim.gd")

var sim
var time := 0.0
var shake_strength := 1.0
var dawn := 0.0 # 0..1 victory fade
var blackout := 0.0 # 0..1 defeat fade

var _shake_left := 0.0
var _shake_amp := 0.0
var _lamp_glow := 0.0
var _hurt_flash := 0.0
var _particles: Array = []
var _rings: Array = []
var _smoke: Array = []
var _waves: Array = []
var _debris: Array = []
var _island := PackedVector2Array()
var _island_rocks: Array = []

var _beams: Node2D
var _bodies: Node2D
var _glow: Node2D
var _tint: Node2D


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 56:
		var a := TAU * i / 56.0
		var r := 270.0 + rng.randf_range(-14.0, 16.0) + sin(a * 3.0) * 6.0
		_island.append(D.CENTER + Vector2.from_angle(a) * r)
	for i in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(110.0, 240.0)
		_island_rocks.append({"pos": D.CENTER + Vector2.from_angle(a) * r, "r": rng.randf_range(10.0, 26.0)})
	for i in 150:
		_waves.append({"pos": Vector2(rng.randf() * 2000.0 - 40.0, rng.randf() * 1160.0 - 40.0), "len": rng.randf_range(18.0, 46.0), "phase": rng.randf() * TAU})
	for i in 9:
		var a := rng.randf() * TAU
		var r := rng.randf_range(330.0, 520.0)
		_debris.append({"pos": D.CENTER + Vector2.from_angle(a) * r, "rot": rng.randf() * TAU, "kind": i % 3, "reveal": 0.0})

	_beams = _layer(true, _draw_beams)
	_bodies = _layer(false, _draw_bodies)
	_glow = _layer(true, _draw_glow)
	_tint = _layer(false, _draw_tint)


func _layer(additive: bool, painter: Callable) -> Node2D:
	var n := Node2D.new()
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = m
	n.draw.connect(painter)
	add_child(n)
	return n


func set_sim(s) -> void:
	sim = s
	_particles.clear()
	_rings.clear()
	_smoke.clear()
	dawn = 0.0
	blackout = 0.0


## Called every frame with real time. `frozen` stops world time (pause menu,
## card choice) but keeps drawing.
func advance(dt: float, frozen: bool) -> void:
	if not frozen:
		time += dt
		_advance_fx(dt)
	if sim != null:
		if sim.state == Sim.State.WON:
			dawn = minf(1.0, dawn + dt / 3.0)
		elif sim.state == Sim.State.LOST:
			blackout = minf(1.0, blackout + dt / 1.5)
	position = Vector2.ZERO
	if _shake_left > 0.0 and not frozen:
		_shake_left -= dt
		var amp := _shake_amp * shake_strength * clampf(_shake_left / 0.2, 0.0, 1.0)
		position = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	queue_redraw()
	_beams.queue_redraw()
	_bodies.queue_redraw()
	_glow.queue_redraw()
	_tint.queue_redraw()


func _advance_fx(dt: float) -> void:
	_lamp_glow = maxf(0.0, _lamp_glow - dt / 0.1)
	_hurt_flash = maxf(0.0, _hurt_flash - dt / 0.2)
	for p in _particles:
		p["life"] -= dt
		p["pos"] += p["vel"] * dt
		p["vel"] *= 0.9
	_particles = _particles.filter(func(p): return p["life"] > 0.0)
	for r in _rings:
		r["t"] += dt
	_rings = _rings.filter(func(r): return r["t"] < r["dur"])
	if sim != null and not sim.demo and sim.hp <= sim.max_hp * 0.3 and randf() < dt * 7.0:
		_smoke.append({"pos": D.CENTER + Vector2(randf_range(-10, 10), randf_range(-10, 10)), "life": 1.6, "r": randf_range(8, 14)})
	for s in _smoke:
		s["life"] -= dt
		s["pos"] += Vector2(18, -26) * dt
		s["r"] += 10.0 * dt
	_smoke = _smoke.filter(func(s): return s["life"] > 0.0)
	if sim == null:
		return
	for e in sim.enemies:
		e.anim += dt * 3.0
		e.reveal = move_toward(e.reveal, 1.0 if e.lit else 0.0, dt * (6.0 if e.lit else 1.5))
		e.flash_left -= dt
		e.flash_cooldown -= dt
	for d in _debris:
		var lit: bool = sim.in_any_beam(d["pos"])
		d["reveal"] = move_toward(d["reveal"], 1.0 if lit else 0.0, dt * (4.0 if lit else 2.0))


func handle_event(ev: Dictionary) -> void:
	match ev["type"]:
		"hit":
			var e = ev["enemy"]
			if e.flash_cooldown <= 0.0:
				e.flash_left = 2.0 / 60.0 # 2 frames
				e.flash_cooldown = 0.3
		"death":
			var n := clampi(6 + ev["threat"] * 3, 8, 16)
			for i in n:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(90.0, 260.0)
				_particles.append({"pos": ev["pos"], "vel": v, "life": 0.4, "max": 0.4, "size": randf_range(2.5, 4.5), "color": P.LIGHT})
			if ev["threat"] >= 6:
				_rings.append({"pos": ev["pos"], "r0": 10.0, "r1": 90.0, "t": 0.0, "dur": 0.3, "color": P.CORE, "width": 4.0})
				shake(3.0, 0.15)
		"hurt":
			_hurt_flash = 1.0
			shake(clampf(4.0 + ev["amount"] * 0.5, 4.0, 8.0), 0.2)
		"collect":
			_lamp_glow = 1.0
		"levelup":
			_rings.append({"pos": D.CENTER, "r0": 60.0, "r1": 560.0, "t": 0.0, "dur": 0.55, "color": P.LIGHT, "width": 10.0})
		"fuel_out":
			_rings.append({"pos": D.CENTER, "r0": 80.0, "r1": 100.0, "t": 0.0, "dur": 0.3, "color": P.DANGER, "width": 4.0})
		"night_end", "won":
			_rings.append({"pos": D.CENTER, "r0": 60.0, "r1": 900.0, "t": 0.0, "dur": 1.2, "color": P.CORE, "width": 6.0})


func shake(amp: float, dur: float) -> void:
	_shake_amp = maxf(amp, _shake_amp if _shake_left > 0.0 else 0.0)
	_shake_left = maxf(_shake_left, dur)


# --- Sea and island ------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2(-40, -40), D.SCREEN + Vector2(80, 80)), P.NIGHT)
	for w in _waves:
		var p: Vector2 = w["pos"]
		var x := fposmod(p.x + time * 9.0, 2040.0) - 60.0
		var y: float = p.y + sin(time * 0.7 + w["phase"]) * 4.0
		var lit: bool = sim != null and sim.in_any_beam(Vector2(x, y))
		var col := Color(P.CORE, 0.22) if lit else Color(P.DEEP.lightened(0.12), 0.75)
		var pts := PackedVector2Array()
		var l: float = w["len"]
		for k in 6:
			var u := k / 5.0
			pts.append(Vector2(x + u * l, y - sin(u * PI) * 4.0))
		draw_polyline(pts, col, 2.0)

	var surf := PackedVector2Array()
	var pulse := 1.035 + sin(time * 1.3) * 0.008
	for v in _island:
		surf.append(D.CENTER + (v - D.CENTER) * pulse)
	surf.append(surf[0])
	draw_polyline(surf, Color(P.ISLAND_RIM.lightened(0.15), 0.35), 6.0)
	draw_colored_polygon(_island, P.ISLAND)
	var rim := _island.duplicate()
	rim.append(_island[0])
	draw_polyline(rim, P.ISLAND_RIM, 3.0)
	for r in _island_rocks:
		draw_circle(r["pos"], r["r"], P.ISLAND.darkened(0.25))
		draw_arc(r["pos"], r["r"], PI * 1.1, PI * 1.9, 8, P.ISLAND_RIM, 2.0)
	# The 4 lamp sockets (燈座) at r 220; lamps arrive in a later phase.
	for deg in [45.0, 135.0, 225.0, 315.0]:
		var sp := D.CENTER + Vector2.from_angle(deg_to_rad(deg)) * 220.0
		draw_circle(sp, 17.0, P.STONE)
		draw_circle(sp, 11.0, P.ISLAND.darkened(0.35))
		draw_arc(sp, 17.0, 0.0, TAU, 20, P.STONE_RIM, 2.0)


# --- Beams -------------------------------------------------------------------

func _draw_beams() -> void:
	if sim == null or sim.state == Sim.State.LOST:
		return
	for k in 16:
		_beams.draw_circle(D.CENTER, 30.0 + k * 8.0, Color(P.LIGHT, 0.016))
	for s in sim.sectors:
		_draw_sector(s)
	if sim.stack("hot_spot") > 0:
		for s in sim.sectors:
			var hs: Dictionary = s.duplicate()
			hs["half"] = deg_to_rad(D.HOT_SPOT_DEG)
			_draw_fan(hs, 0.18, 6)


func _draw_sector(s: Dictionary) -> void:
	var intensity := 0.95 if s["focus"] else 0.6
	if s["twin"]:
		intensity *= 0.55
	_draw_fan(s, intensity, 14)
	if s["focus"]:
		var dir := Vector2.from_angle(s["angle"])
		_beams.draw_line(D.CENTER + dir * 40.0, D.CENTER + dir * s["range"] * 0.92, Color(P.CORE, 0.28), 3.0)


func _draw_fan(s: Dictionary, intensity: float, segs: int) -> void:
	var reach: float = s["range"]
	var half: float = s["half"]
	var radii := [42.0, reach * 0.3, reach * 0.65, reach]
	for i in segs:
		var u0 := float(i) / segs
		var u1 := float(i + 1) / segs
		var a0: float = s["angle"] - half + 2.0 * half * u0
		var a1: float = s["angle"] - half + 2.0 * half * u1
		var e0 := 1.0 - pow(absf(u0 * 2.0 - 1.0), 3.0)
		var e1 := 1.0 - pow(absf(u1 * 2.0 - 1.0), 3.0)
		var d0 := Vector2.from_angle(a0)
		var d1 := Vector2.from_angle(a1)
		for j in radii.size() - 1:
			var r0: float = radii[j]
			var r1: float = radii[j + 1]
			var pts := PackedVector2Array([D.CENTER + d0 * r0, D.CENTER + d1 * r0, D.CENTER + d1 * r1, D.CENTER + d0 * r1])
			var cols := PackedColorArray([
				_beam_color(r0 / reach, e0, intensity, s["focus"]),
				_beam_color(r0 / reach, e1, intensity, s["focus"]),
				_beam_color(r1 / reach, e1, intensity, s["focus"]),
				_beam_color(r1 / reach, e0, intensity, s["focus"]),
			])
			_beams.draw_polygon(pts, cols)


func _beam_color(t: float, edge: float, intensity: float, focus: bool) -> Color:
	# Amber body, with a cream core near the lamp and along the centre line.
	var core := clampf((1.0 - t * (0.8 if focus else 1.6)) * edge * edge, 0.0, 1.0)
	var base := P.LIGHT.lerp(P.CORE, core * (0.9 if focus else 0.6))
	return Color(base, intensity * pow(1.0 - t, 0.5) * edge)


# --- Bodies ------------------------------------------------------------------

func _draw_bodies() -> void:
	for d in _debris:
		if d["reveal"] > 0.01:
			_draw_debris(d)
	if sim == null:
		return
	for e in sim.enemies:
		_draw_enemy(e)
	for s in sim.shards:
		_draw_shard(s)
	_draw_lighthouse()
	if not sim.demo:
		_draw_fuel_ring()
	for s in _smoke:
		_bodies.draw_circle(s["pos"], s["r"], Color(0.55, 0.58, 0.64, 0.35 * s["life"] / 1.6))


func _draw_debris(d: Dictionary) -> void:
	var a: float = d["reveal"] * 0.45
	var p: Vector2 = d["pos"] + Vector2(sin(time * 0.6 + d["rot"]) * 3.0, 0)
	var dir := Vector2.from_angle(d["rot"] + sin(time * 0.4) * 0.05)
	var col := Color(P.TOWER_WHITE.darkened(0.45), a)
	match d["kind"]:
		0: # driftwood
			_bodies.draw_line(p - dir * 26.0, p + dir * 26.0, col, 7.0)
			_bodies.draw_line(p + dir * 6.0, p + dir * 14.0 + dir.orthogonal() * 10.0, col, 4.0)
		1: # crate
			var pts := PackedVector2Array()
			for k in 4:
				pts.append(p + dir.rotated(PI / 4.0 + k * PI / 2.0) * 14.0)
			_bodies.draw_colored_polygon(pts, col)
		_: # a wreck's ribs
			for k in 4:
				var o := p + dir * (k - 1.5) * 10.0
				_bodies.draw_arc(o, 14.0, dir.angle() + 0.4, dir.angle() + PI - 0.4, 8, col, 3.0)


func _draw_enemy(e) -> void:
	var to_c: Vector2 = D.CENTER - e.pos
	var dir := to_c.normalized()
	var side := dir.orthogonal()
	var body := P.MIST.lerp(P.LIT_MIST, e.reveal)
	if e.flash_left > 0.0:
		body = P.CORE
	var eye := Color(P.PHOSPHOR, 0.7 + 0.3 * e.reveal)
	var p: Vector2 = e.pos
	match e.kind:
		"mistworm":
			var radii := [10.0, 13.0, 11.0]
			for k in 3:
				var off: Vector2 = dir * (8.0 - k * 8.0) + side * sin(e.anim + k * 1.3) * 3.0
				_bodies.draw_circle(p + off, radii[k], body)
			_bodies.draw_circle(p + dir * 11.0 + side * 4.0, 2.4, eye)
			_bodies.draw_circle(p + dir * 11.0 - side * 4.0, 2.4, eye)
		"crow":
			var flap := 0.55 + 0.45 * sin(e.anim * 3.0)
			var tip := p + dir * 17.0
			var wing_l := p - dir * 8.0 + side * 17.0 * flap
			var wing_r := p - dir * 8.0 - side * 17.0 * flap
			var tail := p - dir * 2.0
			_bodies.draw_colored_polygon(PackedVector2Array([tip, wing_l, tail, wing_r]), body)
			_bodies.draw_circle(p + dir * 8.0, 2.4, eye)
		"crab":
			var leg := body.darkened(0.25)
			for sgn in [-1.0, 1.0]:
				for k in 3:
					var base: Vector2 = p + side * sgn * 12.0 + dir * (k - 1) * 8.0
					var foot: Vector2 = base + side * sgn * (10.0 + sin(e.anim * 2.0 + k) * 2.5) - dir * 3.0
					_bodies.draw_line(base, foot, leg, 3.0)
			var shell := PackedVector2Array()
			for k in 8:
				var a := TAU * k / 8.0 + PI / 8.0
				var v := Vector2(cos(a) * 17.0, sin(a) * 14.0)
				shell.append(p + dir * v.x + side * v.y)
			_bodies.draw_colored_polygon(shell, body)
			_bodies.draw_line(p - side * 12.0 - dir * 2.0, p + side * 12.0 - dir * 2.0, body.darkened(0.35), 2.0)
			_bodies.draw_line(p - dir * 13.0, p + dir * 9.0, body.darkened(0.2), 2.0)
			for sgn in [-1.0, 1.0]:
				var stalk: Vector2 = p + dir * 15.0 + side * sgn * 6.0
				_bodies.draw_line(p + dir * 10.0 + side * sgn * 4.0, stalk, body, 2.0)
				_bodies.draw_circle(stalk, 2.7, eye)
			if e.hp < e.max_hp:
				var frac: float = clampf(e.hp / e.max_hp, 0.0, 1.0)
				_bodies.draw_arc(p, 27.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 24, Color(P.CORE, 0.45), 2.0)
	if e.reveal > 0.05:
		# The beam "burns open" the side that faces the light.
		_bodies.draw_arc(p, e.radius + 1.0, dir.angle() - 1.1, dir.angle() + 1.1, 12, Color(P.CORE, 0.6 * e.reveal), 2.5)


func _draw_shard(s) -> void:
	var a := 1.0
	if not s.flying and s.age > D.SHARD_LIFETIME - 3.0:
		a = 1.0 if fmod(time * 6.0, 1.0) < 0.5 else 0.35
	var pts := PackedVector2Array()
	for k in 4:
		var r := 6.5 if k % 2 == 0 else 4.0
		pts.append(s.pos + Vector2.from_angle(s.spin + k * PI / 2.0) * r)
	if s.flying:
		var back: Vector2 = (s.pos - D.CENTER).normalized()
		_bodies.draw_line(s.pos, s.pos + back * 20.0, Color(P.CORE, 0.45), 3.0)
	_bodies.draw_colored_polygon(pts, Color(P.CORE, a))


func _draw_lighthouse() -> void:
	var c := D.CENTER
	var dark: bool = sim.state == Sim.State.LOST
	_bodies.draw_circle(c + Vector2(6, 9), 63.0, Color(0, 0, 0, 0.35))
	_bodies.draw_circle(c, 60.0, P.STONE)
	for k in 24:
		var d := Vector2.from_angle(k * TAU / 24.0)
		_bodies.draw_line(c + d * 53.0, c + d * 60.0, P.STONE_RIM, 2.0)
	_bodies.draw_arc(c, 59.0, 0.0, TAU, 48, P.STONE_RIM, 2.0)
	_bodies.draw_circle(c, 51.0, P.TOWER_RED)
	_bodies.draw_circle(c, 42.0, P.TOWER_WHITE)
	_bodies.draw_circle(c, 33.0, P.TOWER_RED)
	_bodies.draw_circle(c, 25.0, P.LAMP_FRAME)
	var lamp := P.LIGHT.lerp(P.CORE, _lamp_glow * 0.6)
	if dark:
		lamp = P.LAMP_FRAME.lightened(0.15)
	_bodies.draw_circle(c, 21.0, lamp)
	for k in 6:
		var d := Vector2.from_angle(sim.beam_angle + k * TAU / 6.0)
		_bodies.draw_line(c + d * 9.0, c + d * 24.0, P.LAMP_FRAME, 2.0)
	_bodies.draw_circle(c, 9.0, P.CORE if not dark else P.STONE)
	if not sim.demo and sim.hp < sim.max_hp * 0.5:
		var crack := Color(0.1, 0.06, 0.06, 0.8)
		_bodies.draw_polyline(PackedVector2Array([c + Vector2(-48, -10), c + Vector2(-38, -4), c + Vector2(-33, -14), c + Vector2(-26, -10)]), crack, 2.0)
		_bodies.draw_polyline(PackedVector2Array([c + Vector2(30, 34), c + Vector2(26, 26), c + Vector2(34, 20), c + Vector2(30, 12)]), crack, 2.0)
		_bodies.draw_polyline(PackedVector2Array([c + Vector2(8, -50), c + Vector2(12, -42), c + Vector2(6, -36)]), crack, 2.0)
	if _hurt_flash > 0.0:
		_bodies.draw_circle(c, 60.0, Color(P.DANGER, 0.55 * _hurt_flash))


func _draw_fuel_ring() -> void:
	var c := D.CENTER
	_bodies.draw_arc(c, 80.0, 0.0, TAU, 72, Color(P.DEEP, 0.9), 8.0)
	var frac: float = sim.fuel / D.FUEL_MAX
	if frac <= 0.0:
		return
	var col := P.LIGHT
	if sim.focus_locked:
		col = P.LIGHT.darkened(0.5)
	if sim.fuel < D.FUEL_UNLOCK and fmod(time * 2.0, 1.0) < 0.5: # 2 Hz blink below 30
		col = Color(col, 0.35)
	_bodies.draw_arc(c, 80.0, -PI / 2.0, -PI / 2.0 + TAU * frac, maxi(4, int(72 * frac)), col, 6.0)
	var notch := c + Vector2.from_angle(-PI / 2.0 + TAU * D.FUEL_UNLOCK / D.FUEL_MAX) * 80.0
	_bodies.draw_circle(notch, 2.5, Color(P.CORE, 0.6))


# --- Glow & tint ---------------------------------------------------------------

func _draw_glow() -> void:
	if sim != null:
		for s in sim.shards:
			_glow.draw_circle(s.pos, 13.0, Color(P.LIGHT, 0.16))
		if _lamp_glow > 0.0:
			_glow.draw_circle(D.CENTER, 30.0, Color(P.CORE, 0.25 * _lamp_glow))
	for p in _particles:
		var k: float = p["life"] / p["max"]
		_glow.draw_circle(p["pos"], p["size"] * (0.4 + 0.6 * k), Color(p["color"], k))
	for r in _rings:
		var k: float = r["t"] / r["dur"]
		var radius: float = lerpf(r["r0"], r["r1"], 1.0 - pow(1.0 - k, 2.0))
		_glow.draw_arc(r["pos"], radius, 0.0, TAU, 96, Color(r["color"], 0.8 * (1.0 - k)), r["width"] * (1.0 - k * 0.6))


func _draw_tint() -> void:
	var full := Rect2(Vector2(-40, -40), D.SCREEN + Vector2(80, 80))
	if dawn > 0.0:
		_tint.draw_rect(full, Color(P.DAWN, 0.45 * dawn))
	if blackout > 0.0:
		_tint.draw_rect(full, Color(0, 0, 0, 0.55 * blackout))
