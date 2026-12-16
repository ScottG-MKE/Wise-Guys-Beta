extends Node
## Procedurally generated sound effects and simple visual effects (no audio files needed).

const RATE := 22050
var gunshot: AudioStreamWAV
var shotgun: AudioStreamWAV
var suppressed: AudioStreamWAV
var punch: AudioStreamWAV
var engine: AudioStreamWAV
var siren: AudioStreamWAV
var horn: AudioStreamWAV
var noise_loop: AudioStreamWAV
var click: AudioStreamWAV
var cash: AudioStreamWAV

func _ready() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 1978
	gunshot = _wav(_shot(rng, 0.55, 11.0, 70.0, 0.25), false)
	shotgun = _wav(_shot(rng, 0.8, 7.0, 55.0, 0.18), false)
	suppressed = _wav(_supp(rng), false)
	punch = _wav(_thud(rng), false)
	engine = _wav(_engine(rng), true)
	siren = _wav(_siren(), true)
	horn = _wav(_horn(), false)
	noise_loop = _wav(_noise(rng, 2.0), true)
	click = _wav(_click(), false)
	cash = _wav(_cash(), false)

func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clamp(samples[i], -1.0, 1.0) * 32000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

func _shot(rng: RandomNumberGenerator, length: float, decay: float, thump: float, lp: float) -> PackedFloat32Array:
	var n = int(RATE * length)
	var out = PackedFloat32Array(); out.resize(n)
	var y = 0.0
	for i in n:
		var t = float(i) / RATE
		var nz = rng.randf_range(-1, 1)
		y += (nz - y) * lp
		var env = exp(-t * decay)
		var crack = nz * exp(-t * 90.0) * 0.6
		var boom = sin(TAU * thump * t * (1.0 - t)) * exp(-t * 9.0)
		out[i] = (y * env * 1.6 + crack + boom * 0.9) * 0.8
	return out

func _supp(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n = int(RATE * 0.18)
	var out = PackedFloat32Array(); out.resize(n)
	var y = 0.0
	for i in n:
		var t = float(i) / RATE
		y += (rng.randf_range(-1, 1) - y) * 0.12
		out[i] = (y * 2.0 + sin(TAU * 140.0 * t) * 0.4) * exp(-t * 45.0) * 0.7
	return out

func _thud(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n = int(RATE * 0.15)
	var out = PackedFloat32Array(); out.resize(n)
	for i in n:
		var t = float(i) / RATE
		out[i] = (sin(TAU * 90.0 * t) + rng.randf_range(-0.3, 0.3)) * exp(-t * 35.0) * 0.8
	return out

func _engine(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n = RATE
	var out = PackedFloat32Array(); out.resize(n)
	var y = 0.0
	for i in n:
		var t = float(i) / RATE
		var saw = fmod(t * 50.0, 1.0) * 2.0 - 1.0
		var saw2 = fmod(t * 100.0, 1.0) * 2.0 - 1.0
		y += (rng.randf_range(-1, 1) - y) * 0.05
		var putt: float = 0.6 + 0.4 * sin(TAU * 25.0 * t)
		out[i] = (saw * 0.35 + saw2 * 0.15 + y * 0.6) * putt * 0.5
	return out

func _siren() -> PackedFloat32Array:
	var n = RATE * 4
	var out = PackedFloat32Array(); out.resize(n)
	var ph = 0.0
	for i in n:
		var t = float(i) / RATE
		var f = 650.0 + 600.0 * (0.5 - 0.5 * cos(TAU * t / 4.0))
		ph += f / RATE
		var s = sin(TAU * ph)
		out[i] = clamp(s * 1.6, -1.0, 1.0) * 0.35
	return out

func _horn() -> PackedFloat32Array:
	var n = int(RATE * 0.45)
	var out = PackedFloat32Array(); out.resize(n)
	for i in n:
		var t = float(i) / RATE
		var s = sign(sin(TAU * 349.0 * t)) * 0.5 + sign(sin(TAU * 440.0 * t)) * 0.5
		out[i] = s * 0.25 * min(1.0, (0.45 - t) * 30.0)
	return out

func _noise(rng: RandomNumberGenerator, secs: float) -> PackedFloat32Array:
	var n = int(RATE * secs)
	var out = PackedFloat32Array(); out.resize(n)
	var y = 0.0
	for i in n:
		y += (rng.randf_range(-1, 1) - y) * 0.5
		var crackle = rng.randf_range(-1, 1) if rng.randf() < 0.002 else 0.0
		out[i] = y * 0.5 + crackle
	return out

func _click() -> PackedFloat32Array:
	var n = int(RATE * 0.05)
	var out = PackedFloat32Array(); out.resize(n)
	for i in n:
		var t = float(i) / RATE
		out[i] = sin(TAU * 2000.0 * t) * exp(-t * 200.0) * 0.5
	return out

func _cash() -> PackedFloat32Array:
	var n = int(RATE * 0.6)
	var out = PackedFloat32Array(); out.resize(n)
	for i in n:
		var t = float(i) / RATE
		var bell = sin(TAU * 1568.0 * t) * exp(-t * 6.0) + sin(TAU * 2093.0 * t) * exp(-t * 8.0) * 0.6
		out[i] = bell * 0.3 * (1.0 if t > 0.08 else 0.0) + sin(TAU * 220.0 * t) * exp(-t * 40.0) * 0.3
	return out

# ---------------------------------------------------------------- playback
func play_at(stream: AudioStream, pos: Vector3, vol_db := 0.0, pitch := 1.0, max_dist := 120.0) -> void:
	var p = AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.max_distance = max_dist
	p.unit_size = 8.0
	Game.main.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)

func play_ui(stream: AudioStream, vol_db := -6.0) -> void:
	var p = AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = vol_db
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

# ---------------------------------------------------------------- visual fx
func tracer(from: Vector3, to: Vector3) -> void:
	var d = from.distance_to(to)
	if d < 0.5:
		return
	var mi = MeshInstance3D.new()
	var b = BoxMesh.new()
	b.size = Vector3(0.025, 0.025, d)
	mi.mesh = b
	mi.material_override = Game.mat(Color(1.0, 0.85, 0.4), 6.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.main.add_child(mi)
	mi.global_position = (from + to) * 0.5
	if not (to - from).normalized().is_equal_approx(Vector3.UP):
		mi.look_at(to, Vector3.UP)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)

func muzzle_flash(pos: Vector3) -> void:
	var l = OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.35)
	l.light_energy = 4.0
	l.omni_range = 6.0
	Game.main.add_child(l)
	l.global_position = pos
	get_tree().create_timer(0.05).timeout.connect(l.queue_free)

func blood(pos: Vector3) -> void:
	var mi = MeshInstance3D.new()
	var c = CylinderMesh.new()
	c.top_radius = randf_range(0.5, 0.8)
	c.bottom_radius = c.top_radius
	c.height = 0.01
	mi.mesh = c
	mi.material_override = Game.mat(Color(0.32, 0.02, 0.02), 0.0, 0.3)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Game.main.add_child(mi)
	mi.global_position = Vector3(pos.x, 0.1, pos.z)
	mi.add_to_group("blood")
