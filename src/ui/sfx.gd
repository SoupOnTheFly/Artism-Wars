## Placeholder sound effects for attacks. Every sound is synthesized at
## start from a small recipe in the presentation catalog (`sounds`), so the
## repository holds no audio files; a recipe can name a `file` (res://...
## .wav or .ogg) to replace the generated sound with a real one later.
##
## The view calls `play(id)` only for attacks the camera can see. Each sound
## is throttled (`gap_ms`, `voices`) so a big fight does not stack hundreds
## of copies, and every copy gets a slight random pitch so repeats do not
## sound like a machine gun. Purely cosmetic: the simulation never knows.
extends Node

const RATE := 22050
const TOTAL_VOICES := 14

var volume_db := -12.0
var _streams: Dictionary = {}      # id -> AudioStream
var _gain: Dictionary = {}         # id -> dB added to volume_db
var _gap: Dictionary = {}          # id -> seconds between starts
var _voices: Dictionary = {}       # id -> copies allowed at once
var _last: Dictionary = {}         # id -> time of the last start
var _players: Array = []           # [AudioStreamPlayer]
var _playing_id: Dictionary = {}   # player index -> id
var _rng := RandomNumberGenerator.new()


func setup(sounds: Dictionary) -> void:
	_rng.seed = 7
	volume_db = float(sounds.get("volume_db", -12.0))
	_streams = {}
	for group in ["attacks", "towers"]:
		var recipes: Dictionary = sounds.get(group, {})
		for kind in recipes:
			var r: Dictionary = recipes[kind]
			var id := "%s:%s" % [group, kind]
			var stream: AudioStream = null
			var file := str(r.get("file", ""))
			if file != "" and ResourceLoader.exists(file):
				stream = load(file)
			if stream == null:
				stream = synthesize(r)
			_streams[id] = stream
			_gain[id] = float(r.get("gain_db", 0.0))
			_gap[id] = float(r.get("gap_ms", 50)) / 1000.0
			_voices[id] = int(r.get("voices", 3))
	if _players.is_empty():
		for i in TOTAL_VOICES:
			var p := AudioStreamPlayer.new()
			p.bus = "Effects"   # made by user_settings.gd
			add_child(p)
			_players.append(p)


## Sound for a unit's attack type ("slashing", "piercing", "blunt", "siege")
## or a tower's ("towers:piercing"). Returns true if a copy started.
func play_attack(attack_type: String, tower: bool = false) -> bool:
	var id := ("towers:" if tower else "attacks:") + attack_type
	if tower and not _streams.has(id):
		id = "attacks:" + attack_type
	return play(id)


func play(id: String) -> bool:
	if not _streams.has(id):
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(id, -100.0)) < float(_gap[id]):
		return false
	var busy := 0
	var free := -1
	for i in _players.size():
		var p: AudioStreamPlayer = _players[i]
		if p.playing:
			if _playing_id.get(i, "") == id:
				busy += 1
		elif free < 0:
			free = i
	if busy >= int(_voices[id]) or free < 0:
		return false
	_last[id] = now
	var player: AudioStreamPlayer = _players[free]
	player.stream = _streams[id]
	player.volume_db = volume_db + float(_gain[id]) + _rng.randf_range(-1.5, 0.0)
	player.pitch_scale = _rng.randf_range(0.92, 1.08)
	_playing_id[free] = id
	player.play()
	return true


## A sound for the options menu, to hear how loud the game is now. There may
## not have been a match yet to make the sounds for.
func play_sample(sounds: Dictionary) -> void:
	if _streams.is_empty():
		setup(sounds)
	play("attacks:slashing")


func has_sound(id: String) -> bool:
	return _streams.has(id)


## Turns a recipe into 16-bit mono PCM: an optional tone gliding from
## `from_hz` to `to_hz` plus optional noise through a low-pass whose cutoff
## glides from `lp_from_hz` to `lp_to_hz`, shaped by a linear attack and a
## decay of power `curve`.
func synthesize(r: Dictionary) -> AudioStreamWAV:
	var n := maxi(int(float(r.get("ms", 120)) * RATE / 1000.0), 16)
	var atk := maxi(int(float(r.get("attack_ms", 3)) * RATE / 1000.0), 1)
	var curve := float(r.get("curve", 2.0))
	var tone: Dictionary = r.get("tone", {})
	var noise: Dictionary = r.get("noise", {})
	var t_level := float(tone.get("level", 0.0))
	var t_from := float(tone.get("from_hz", 220.0))
	var t_to := float(tone.get("to_hz", t_from))
	var wave := str(tone.get("wave", "sine"))
	var n_level := float(noise.get("level", 0.0))
	var lp_from := float(noise.get("lp_from_hz", 4000.0))
	var lp_to := float(noise.get("lp_to_hz", lp_from))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	var lp := 0.0
	var peak := 0.0001
	for i in n:
		var k := float(i) / float(n)
		var env := float(i) / atk if i < atk else pow(1.0 - float(i - atk) / float(n - atk), curve)
		var v := 0.0
		if t_level > 0.0:
			phase = fmod(phase + lerpf(t_from, t_to, k) / RATE, 1.0)
			match wave:
				"triangle":
					v += t_level * (4.0 * absf(phase - 0.5) - 1.0)
				"square":
					v += t_level * (1.0 if phase < 0.5 else -1.0) * 0.6
				_:
					v += t_level * sin(TAU * phase)
		if n_level > 0.0:
			var a := 1.0 - exp(-TAU * lerpf(lp_from, lp_to, k) / RATE)
			lp += a * (rng.randf_range(-1.0, 1.0) - lp)
			v += n_level * lp * 2.0
		v *= env
		samples[i] = v
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(n * 2)
	var scale := 0.8 / peak
	for i in n:
		data.encode_s16(i * 2, int(clampf(samples[i] * scale, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
