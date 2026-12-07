extends Node2D
## Placeholder sound, synthesised at startup so the prototype has feedback
## without audio assets (the doc's real score and SFX are phase-3 work).
## Players are 2D, so sounds pan by where they happen (doc: 左右聲道定位).

const D := preload("res://scripts/data/game_data.gd")

const RATE := 22050
const VOICES := 12
const MAX_POOFS := 6

var volume_db := -4.0
var _streams := {}
var _players: Array[AudioStreamPlayer2D] = []
var _hum: AudioStreamPlayer
var _ding_step := 0
var _last_ding := -10.0
var _clock := 0.0


func _ready() -> void:
	_streams["ding"] = _make(_ding())
	_streams["poof"] = _make(_poof())
	_streams["hurt"] = _make(_hurt())
	_streams["bell"] = _make(_bell())
	_streams["flip"] = _make(_flip())
	_streams["focus"] = _make(_chirp())
	_streams["hum"] = _make(_hum_loop(), true)
	for i in VOICES:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = 4000.0
		p.attenuation = 0.0
		p.panning_strength = 1.2
		add_child(p)
		_players.append(p)
	_hum = AudioStreamPlayer.new()
	_hum.stream = _streams["hum"]
	_hum.volume_db = -80.0
	add_child(_hum)


func _process(dt: float) -> void:
	_clock += dt


func _exit_tree() -> void:
	# Stop playbacks so they are released before the engine shuts down.
	_hum.stop()
	_hum.stream = null
	for p in _players:
		p.stop()
		p.stream = null


func play(sound: String, at: Vector2 = D.CENTER, pitch := 1.0, db := 0.0) -> void:
	if sound == "poof":
		var busy := 0
		for p in _players:
			if p.playing and p.stream == _streams["poof"]:
				busy += 1
		if busy >= MAX_POOFS:
			return
	var player: AudioStreamPlayer2D = null
	for p in _players:
		if not p.playing:
			player = p
			break
	if player == null:
		player = _players[0]
	player.stream = _streams[sound]
	player.position = at
	player.pitch_scale = pitch
	player.volume_db = volume_db + db
	player.play()


## The beam's drone: louder with more enemies in the light (up to +6 dB),
## two octaves up while focusing.
func set_hum(active: bool, lit_count: int, focus: bool) -> void:
	if not active:
		if _hum.playing:
			_hum.stop()
		return
	if not _hum.playing:
		_hum.play()
	_hum.volume_db = volume_db - 20.0 + minf(6.0, lit_count * 1.0) - (6.0 if focus else 0.0)
	_hum.pitch_scale = 4.0 if focus else 1.0


func handle_event(ev: Dictionary) -> void:
	match ev["type"]:
		"death":
			play("poof", ev["pos"], pow(2.0, randf_range(-3.0, 3.0) / 12.0), -2.0)
		"collect":
			if _clock - _last_ding > 0.5:
				_ding_step = 0
			else:
				_ding_step = mini(_ding_step + 1, 8)
			_last_ding = _clock
			play("ding", D.CENTER, pow(2.0, _ding_step / 12.0), -8.0)
		"hurt":
			play("hurt", ev["pos"], 1.0, 2.0 if ev["amount"] >= 15.0 else 0.0)
		"levelup":
			play("bell", D.CENTER, 1.0, -2.0)
		"focus_on":
			play("focus", D.CENTER, 1.0, -10.0)
		"night_end", "won":
			play("bell", D.CENTER, 0.75, -4.0)
		"picked", "reroll":
			play("flip", D.CENTER, 1.0, -4.0)
		"lost":
			play("hurt", D.CENTER, 0.6, 2.0)


# --- Synthesis -----------------------------------------------------------------

func _make(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


func _buffer(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


func _ding() -> PackedFloat32Array:
	var b := _buffer(0.35)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = 0.5 * sin(TAU * 1568.0 * t) * exp(-t * 14.0) + 0.2 * sin(TAU * 3136.0 * t) * exp(-t * 22.0)
	return b


func _poof() -> PackedFloat32Array:
	var b := _buffer(0.24)
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.18
		b[i] = lp * 1.6 * exp(-t * 16.0) + 0.12 * sin(TAU * 2093.0 * t) * exp(-t * 26.0) * smoothstep(0.0, 0.03, t)
	return b


func _hurt() -> PackedFloat32Array:
	var b := _buffer(0.4)
	var phase := 0.0
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		phase += TAU * lerpf(120.0, 45.0, minf(1.0, t / 0.3)) / RATE
		lp += (randf_range(-1.0, 1.0) - lp) * 0.3
		b[i] = 0.8 * sin(phase) * exp(-t * 8.0) + 0.5 * lp * exp(-t * 22.0)
	return b


func _bell() -> PackedFloat32Array:
	var b := _buffer(1.8)
	var partials := [[523.25, 0.5, 2.2], [1046.5, 0.25, 3.0], [1444.0, 0.15, 4.5], [2093.0, 0.1, 6.0]]
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for p in partials:
			v += p[1] * sin(TAU * p[0] * t) * exp(-t * p[2])
		b[i] = v * minf(1.0, t / 0.004)
	return b


func _flip() -> PackedFloat32Array:
	var b := _buffer(0.09)
	var prev := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := randf_range(-1.0, 1.0)
		b[i] = (n - prev) * 0.35 * exp(-t * 55.0)
		prev = n
	return b


func _chirp() -> PackedFloat32Array:
	var b := _buffer(0.12)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		phase += TAU * lerpf(300.0, 1200.0, t / 0.12) / RATE
		b[i] = 0.4 * sin(phase) * sin(PI * t / 0.12)
	return b


func _hum_loop() -> PackedFloat32Array:
	var b := _buffer(1.0) # 110 Hz fits exactly, so the loop is seamless
	for i in b.size():
		var t := float(i) / RATE
		b[i] = 0.45 * sin(TAU * 110.0 * t) + 0.25 * sin(TAU * 220.0 * t) + 0.1 * sin(TAU * 330.0 * t + 0.6)
	return b
