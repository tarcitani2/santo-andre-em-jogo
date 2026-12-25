extends SceneTree
## Synthesises every sound of the game into client/sounds. No samples, so no third party rights.
## Run: .\dev.cmd art

const RATE := 22050
const FOLDER := "res://sounds/"

var _track := PackedFloat32Array()
var _random := RandomNumberGenerator.new()


func _init() -> void:
	_random.seed = 1553
	_dice()
	_step()
	_cash()
	_money_in()
	_money_out()
	_poster()
	_whistle()
	_tick()
	_stamp()
	_refused()
	_turn()
	_bankrupt()
	_victory()
	_hit()
	_card()
	_cell()
	_siren()
	quit()


func _dice() -> void:
	_start(0.75)
	for hit: float in [0.0, 0.07, 0.13, 0.2, 0.26, 0.36, 0.44, 0.5]:
		_noise(hit, 0.045, 0.5 * (1.0 - hit), 0.55)
		_tone(hit, 0.05, _random.randf_range(900.0, 1500.0), 0.25 * (1.0 - hit), 60.0)
	_save("dice")


func _step() -> void:
	_start(0.09)
	_noise(0.0, 0.05, 0.3, 0.2)
	_tone(0.0, 0.08, 190.0, 0.4, 55.0)
	_save("step")


## A drawer and two bells, like an old till.
func _cash() -> void:
	_start(0.9)
	_noise(0.0, 0.05, 0.4, 0.35)
	for strike: float in [0.05, 0.14]:
		for partial: Vector2 in [Vector2(1568, 0.3), Vector2(2093, 0.22), Vector2(3136, 0.14), Vector2(4710, 0.07)]:
			_tone(strike, 0.7, partial.x, partial.y, 7.0)
	_save("cash")


## Bright rising coin and register arpeggio for money entering the wallet.
func _money_in() -> void:
	_start(0.85)
	_noise(0.0, 0.04, 0.38, 0.65)
	for note: Vector2 in [Vector2(0.03, 1046.5), Vector2(0.10, 1318.5)]:
		for partial: Vector2 in [Vector2(1.0, 0.34), Vector2(2.0, 0.18), Vector2(3.0, 0.08)]:
			_tone(note.x, 0.42, note.y * partial.x, partial.y, 8.5)
	for partial: Vector2 in [Vector2(1.0, 0.36), Vector2(2.0, 0.19), Vector2(3.0, 0.09)]:
		_tone(0.18, 0.62, 1568.0 * partial.x, partial.y, 6.2)
	for partial: Vector2 in [Vector2(1.0, 0.22), Vector2(1.5, 0.11)]:
		_tone(0.18, 0.58, 2093.0 * partial.x, partial.y, 6.8)
	_tone(0.18, 0.26, 196.0, 0.28, 12.0)
	_save("money_in")


## Paper slip, soft wallet thump and descending brassy drop for money leaving.
func _money_out() -> void:
	_start(0.72)
	_noise(0.0, 0.06, 0.42, 0.58)
	for index: int in int(0.16 * RATE):
		var time := float(index) / RATE
		var sweep := lerpf(115.0, 60.0, time / 0.16)
		_mix(time, 0.42 * exp(-18.0 * time) * sin(TAU * sweep * time))
	var steps := [
		Vector3(0.06, 0.20, 311.0),
		Vector3(0.24, 0.44, 261.6),
	]
	for step_index: int in steps.size():
		var note: Vector3 = steps[step_index]
		var target_bend := 235.0 if step_index == 1 else 292.0
		for index: int in int(note.y * RATE):
			var time := float(index) / RATE
			var share := time / note.y
			var pitch := lerpf(note.z, target_bend, share)
			var wave := fposmod(pitch * time, 1.0) * 2.0 - 1.0
			var body := 0.26 * wave + 0.18 * sin(TAU * pitch * time)
			var env := minf(1.0, time * 70.0) * exp(-4.8 * time) * minf(1.0, (note.y - time) * 16.0)
			_mix(note.x + time, body * env)
	_soften(0.32)
	_save("money_out")


## Paper slapped on a wall.
func _poster() -> void:
	_start(0.28)
	_noise(0.0, 0.05, 0.25, 0.7)
	_noise(0.05, 0.12, 0.85, 0.3)
	_tone(0.05, 0.12, 120.0, 0.6, 30.0)
	_save("poster")


## The whistle of a street market: a short call and a long one.
func _whistle() -> void:
	_start(0.75)
	for call: Vector2 in [Vector2(0.0, 0.14), Vector2(0.2, 0.5)]:
		for index: int in int(call.y * RATE):
			var time := float(index) / RATE
			var share := time / call.y
			var trill := 1.0 + 0.035 * sin(TAU * 28.0 * time)
			var volume := sin(PI * minf(share * 6.0, 1.0) / 2.0) * minf(1.0, (1.0 - share) * 5.0)
			_mix(call.x + time, 0.3 * volume * sin(TAU * 2350.0 * trill * time) + 0.05 * volume * _random.randf_range(-1, 1))
	_save("whistle")


func _tick() -> void:
	_start(0.12)
	_tone(0.0, 0.1, 1050.0, 0.55, 45.0)
	_tone(0.0, 0.1, 2650.0, 0.2, 70.0)
	_save("tick")


## Rubber stamp: the deal is done.
func _stamp() -> void:
	_start(0.5)
	_noise(0.0, 0.03, 0.4, 0.5)
	_tone(0.02, 0.3, 85.0, 0.95, 14.0)
	_noise(0.02, 0.1, 0.7, 0.12)
	for note: Vector2 in [Vector2(0.14, 1318.5), Vector2(0.21, 1760.0)]:
		_tone(note.x, 0.28, note.y, 0.2, 12.0)
	_save("stamp")


func _refused() -> void:
	_start(0.62)
	for note: Vector3 in [Vector3(0.0, 0.2, 311.0), Vector3(0.21, 0.4, 233.0)]:
		for index: int in int(note.y * RATE):
			var time := float(index) / RATE
			var bend := note.z * (1.0 - 0.1 * time / note.y)
			var wave := fposmod(bend * time, 1.0) * 2.0 - 1.0
			_mix(note.x + time, 0.24 * wave * minf(1.0, (note.y - time) * 14.0) * minf(1.0, time * 60.0))
	_soften(0.28)
	_save("refused")


func _turn() -> void:
	_start(0.7)
	for note: Vector2 in [Vector2(0.0, 659.3), Vector2(0.11, 987.8)]:
		_tone(note.x, 0.55, note.y, 0.34, 8.0)
		_tone(note.x, 0.4, note.y * 2.0, 0.1, 12.0)
	_save("turn")


func _bankrupt() -> void:
	_start(1.3)
	var notes := [392.0, 370.0, 349.2, 311.1]
	for index: int in notes.size():
		var long := 0.55 if index == 3 else 0.2
		for partial: Vector2 in [Vector2(1, 0.28), Vector2(2, 0.12), Vector2(3, 0.07)]:
			_tone(index * 0.23, long, notes[index] * partial.x, partial.y, 4.0)
	_save("bankrupt")


## A short samba break: melody, tambourine and surdo.
func _victory() -> void:
	_start(2.1)
	var melody := [Vector2(0.0, 523.3), Vector2(0.15, 659.3), Vector2(0.3, 784.0), Vector2(0.53, 659.3), Vector2(0.68, 784.0), Vector2(0.9, 1046.5)]
	for note: Vector2 in melody:
		for partial: Vector2 in [Vector2(1, 0.26), Vector2(2, 0.1), Vector2(3, 0.05)]:
			_tone(note.x, 0.9 if note.x == 0.9 else 0.24, note.y * partial.x, partial.y, 4.5)
	for beat: int in 14:
		_noise(beat * 0.113, 0.04, 0.3 if beat % 4 in [0, 3] else 0.14, 0.9)
	for beat: float in [0.0, 0.45, 0.9]:
		_tone(beat, 0.3, 78.0, 0.7, 11.0)
	_save("victory")


## The blow under a large face.
func _hit() -> void:
	_start(0.6)
	_noise(0.0, 0.04, 0.8, 0.6)
	for index: int in int(0.5 * RATE):
		var time := float(index) / RATE
		_mix(time, 0.95 * exp(-8.0 * time) * sin(TAU * (46.0 + 90.0 * exp(-26.0 * time)) * time))
	_noise(0.03, 0.22, 0.5, 0.1)
	_save("hit")


## A card leaves the pile and turns over.
func _card() -> void:
	_start(0.34)
	_noise(0.0, 0.09, 0.5, 0.75)
	_noise(0.17, 0.03, 0.9, 0.9)
	_noise(0.2, 0.09, 0.4, 0.45)
	_save("card")


## Iron door.
func _cell() -> void:
	_start(1.1)
	_noise(0.0, 0.05, 0.7, 0.4)
	for strike: Vector2 in [Vector2(0.0, 1.0), Vector2(0.16, 0.55)]:
		for partial: Vector2 in [Vector2(147, 0.5), Vector2(389, 0.3), Vector2(631, 0.24), Vector2(1013, 0.16), Vector2(1687, 0.1)]:
			_tone(strike.x, 0.9, partial.x, partial.y * strike.y, 5.0)
	_save("cell")


## Something happened to the whole city.
func _siren() -> void:
	_start(1.2)
	var turn := 0.0
	for index: int in int(1.15 * RATE):
		var time := float(index) / RATE
		turn += TAU * (620.0 + 230.0 * sin(TAU * 1.7 * time - PI / 2.0)) / RATE
		var volume := minf(1.0, time * 9.0) * minf(1.0, (1.15 - time) * 4.0)
		_mix(time, volume * (0.3 * sin(turn) + 0.12 * sin(turn * 2.0) + 0.06 * sin(turn * 3.0)))
	_save("siren")


func _start(seconds: float) -> void:
	_track = PackedFloat32Array()
	_track.resize(int(seconds * RATE))


func _mix(time: float, value: float) -> void:
	var index := int(time * RATE)
	if index < _track.size():
		_track[index] += value


## `decay` is how fast the note dies, per second.
func _tone(start: float, seconds: float, pitch: float, volume: float, decay: float) -> void:
	for index: int in int(seconds * RATE):
		var time := float(index) / RATE
		var attack := minf(1.0, time * 400.0)
		_mix(start + time, volume * attack * exp(-decay * time) * sin(TAU * pitch * time))


## `brightness` near 1 is a hiss, near 0 a thud.
func _noise(start: float, seconds: float, volume: float, brightness: float) -> void:
	var smooth := 0.0
	for index: int in int(seconds * RATE):
		smooth = lerpf(smooth, _random.randf_range(-1.0, 1.0), brightness)
		var fade := 1.0 - float(index) / (seconds * RATE)
		_mix(start + float(index) / RATE, volume * smooth * fade * fade)


func _soften(amount: float) -> void:
	var smooth := 0.0
	for index: int in _track.size():
		smooth = lerpf(smooth, _track[index], amount)
		_track[index] = smooth


func _save(title: String) -> void:
	var peak := 0.001
	for value: float in _track:
		peak = maxf(peak, absf(value))
	var data := PackedByteArray()
	data.resize(_track.size() * 2)
	for index: int in _track.size():
		data.encode_s16(index * 2, int(_track[index] / peak * 0.8 * 32767.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = data
	wave.save_to_wav(FOLDER + title + ".wav")
	print("%s%s.wav: %.2f s" % [FOLDER, title, float(_track.size()) / RATE])
