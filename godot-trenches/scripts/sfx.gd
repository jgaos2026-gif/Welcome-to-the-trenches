class_name TrenchesSFX
extends Node






















signal scream_heard(pos: Vector3, radius: float)

const MIX_RATE: = 22050
const SFX_POOL_SIZE: = 12
const SCREAM_POOL_SIZE: = 6

var _streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer3D] = []
var _scream_players: Array[AudioStreamPlayer3D] = []

func _ready() -> void :
	for i in SFX_POOL_SIZE:
		var p: = AudioStreamPlayer3D.new()
		p.unit_size = 8.0
		p.max_distance = 60.0
		add_child(p)
		_sfx_players.append(p)
	for i in SCREAM_POOL_SIZE:
		var p: = AudioStreamPlayer3D.new()
		p.unit_size = 12.0
		p.max_distance = 80.0
		add_child(p)
		_scream_players.append(p)
	_build_streams()


func _to_16bit(samples: PackedFloat32Array) -> PackedByteArray:
	var bytes: = PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v: = clampf(samples[i], -1.0, 1.0)
		var s: = int(v * 32767.0)
		bytes[i * 2] = s & 255
		bytes[i * 2 + 1] = (s >> 8) & 255
	return bytes

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var w: = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	w.data = _to_16bit(samples)
	return w

func _noise_burst(dur: float, cutoff: float, decay: float) -> PackedFloat32Array:

	var n: = int(dur * MIX_RATE)
	var out: = PackedFloat32Array()
	out.resize(n)
	var alpha: = 1.0 - exp(-2.0 * PI * cutoff / MIX_RATE)
	var last: = 0.0
	for i in n:
		var t: = float(i) / MIX_RATE
		var env: = exp( - t * decay)
		var white: = randf() * 2.0 - 1.0
		last = last + alpha * (white - last)
		out[i] = last * env
	return out

func _tone(freq: float, dur: float, decay: float, harmonics: int = 1) -> PackedFloat32Array:
	var n: = int(dur * MIX_RATE)
	var out: = PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t: = float(i) / MIX_RATE
		var env: = exp( - t * decay)
		var v: = 0.0
		for h in harmonics:
			v += sin(2.0 * PI * freq * float(h + 1) * t) / float(h + 1)
		out[i] = v * env * 0.7
	return out

func _sweep(f0: float, f1: float, dur: float, decay: float) -> PackedFloat32Array:

	var n: = int(dur * MIX_RATE)
	var out: = PackedFloat32Array()
	out.resize(n)
	var phase: = 0.0
	for i in n:
		var t: = float(i) / MIX_RATE
		var f: = lerpf(f0, f1, t / dur)
		phase += 2.0 * PI * f / MIX_RATE
		out[i] = sin(phase) * exp( - t * decay)
	return out

func _scream_samples(voice: String, dur: float) -> PackedFloat32Array:



	var base: = 140.0
	var vib_rate: = 6.0
	var vib_depth: = 8.0
	match voice:
		"female":
			base = randf_range(200.0, 320.0)
			vib_rate = 7.0
			vib_depth = 15.0
		"kid":
			base = randf_range(300.0, 420.0)
			vib_rate = 8.0
			vib_depth = 20.0
		"old":
			base = randf_range(90.0, 130.0)
			vib_rate = 4.5
			vib_depth = 6.0
		_:
			base = randf_range(110.0, 160.0)
	var n: = int(dur * MIX_RATE)
	var out: = PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t: = float(i) / MIX_RATE
		var vib: = sin(2.0 * PI * vib_rate * t) * vib_depth
		var f: = base + vib
		var v: = sin(2.0 * PI * f * t) * 0.6 + sin(2.0 * PI * f * 2.0 * t) * 0.25 + sin(2.0 * PI * f * 3.0 * t) * 0.12
		var noise: = (randf() * 2.0 - 1.0) * 0.15
		var attack: = minf(t / 0.05, 1.0)
		var env: = attack * (1.0 - t / dur)
		out[i] = (v + noise) * env * 0.9
	return out

func _build_streams() -> void :

	_streams["gun_pistol"] = _wav(_noise_burst(0.09, 3000.0, 40.0))
	_streams["gun_shotgun"] = _wav(_noise_burst(0.28, 1200.0, 18.0))
	_streams["gun_rifle"] = _wav(_noise_burst(0.14, 2500.0, 30.0))
	_streams["gun_sniper"] = _wav(_noise_burst(0.35, 2000.0, 12.0))
	_streams["gun_smg"] = _wav(_noise_burst(0.07, 3500.0, 45.0))
	_streams["gun_bazooka"] = _wav(_sweep(200.0, 1200.0, 0.5, 6.0))
	_streams["reload"] = _wav(_tone(1200.0, 0.05, 60.0))
	_streams["dry_fire"] = _wav(_tone(900.0, 0.03, 80.0))
	_streams["explosion"] = _wav(_noise_burst(1.2, 400.0, 5.0))
	_streams["fire_crackle"] = _wav(_noise_burst(2.0, 5000.0, 2.0))
	_streams["ricochet"] = _wav(_sweep(2000.0, 4500.0, 0.15, 20.0))
	_streams["melee_swing"] = _wav(_sweep(800.0, 200.0, 0.25, 10.0))
	_streams["melee_impact"] = _wav(_tone(100.0, 0.15, 25.0))
	_streams["sticky_beep"] = _wav(_tone(880.0, 0.1, 20.0))
	_streams["pain_grunt"] = _wav(_tone(120.0, 0.3, 10.0, 2))


func _vol() -> float:
	return float(Game.settings.get("master_volume", 1.0)) * float(Game.settings.get("sfx_volume", 1.0))

func _play(pool: Array[AudioStreamPlayer3D], stream: AudioStreamWAV, pos: Vector3, volume: float = 1.0, pitch: float = 1.0) -> void :
	if not bool(Game.settings.get("sound", true)):
		return
	for p in pool:
		if not p.playing:
			p.stream = stream
			p.global_position = pos
			p.volume_db = linear_to_db(maxf(0.001, volume * _vol()))
			p.pitch_scale = pitch
			p.play()
			return



func play_gunshot(weapon_id: String, pos: Vector3) -> void :
	var key: = "gun_pistol"
	match weapon_id:
		"shotgun", "sawn_shotgun":
			key = "gun_shotgun"
		"rifle", "ak47", "ak74":
			key = "gun_rifle"
		"sniper":
			key = "gun_sniper"
		"smg", "uzi":
			key = "gun_smg"
		"bazooka":
			key = "gun_bazooka"
	_play(_sfx_players, _streams[key], pos, 1.0, randf_range(0.92, 1.08))

func play_reload(pos: Vector3) -> void :
	_play(_sfx_players, _streams["reload"], pos, 0.6, randf_range(0.95, 1.05))

func play_dry_fire(pos: Vector3) -> void :
	_play(_sfx_players, _streams["dry_fire"], pos, 0.5, 1.0)

func play_explosion(pos: Vector3) -> void :
	_play(_sfx_players, _streams["explosion"], pos, 1.0, randf_range(0.9, 1.1))

func play_fire_crackle(pos: Vector3) -> void :
	_play(_sfx_players, _streams["fire_crackle"], pos, 0.5, randf_range(0.9, 1.1))

func play_ricochet(pos: Vector3) -> void :
	_play(_sfx_players, _streams["ricochet"], pos, 0.4, randf_range(0.9, 1.2))

func play_melee_swing(pos: Vector3) -> void :
	_play(_sfx_players, _streams["melee_swing"], pos, 0.7, randf_range(0.9, 1.1))

func play_melee_impact(pos: Vector3) -> void :
	_play(_sfx_players, _streams["melee_impact"], pos, 0.8, randf_range(0.9, 1.1))

func play_sticky_beep(pos: Vector3) -> void :
	_play(_sfx_players, _streams["sticky_beep"], pos, 0.5, 1.0)

func play_pain(pos: Vector3) -> void :
	_play(_sfx_players, _streams["pain_grunt"], pos, 0.6, randf_range(0.85, 1.15))


func scream(pos: Vector3, voice: String = "male", kind: String = "pain") -> void :




	var vol: = float(Game.settings.get("scream_volume", 0.8))
	if vol <= 0.0:
		return
	var dur: = 0.8
	match kind:
		"death":
			dur = 1.2
		"panic":
			dur = 1.0
		"bystander":
			dur = 0.9
	var stream: = _wav(_scream_samples(voice, dur))
	if kind == "death":

		_play(_scream_players, stream, pos, vol, randf_range(0.6, 0.75))
	else:
		_play(_scream_players, stream, pos, vol, randf_range(0.9, 1.15))


	emit_signal("scream_heard", pos, 30.0)

func scream_count_playing() -> int:
	var n: = 0
	for p in _scream_players:
		if p.playing:
			n += 1
	return n
