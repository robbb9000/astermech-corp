extends Node
## Tiny synthesised sound effects, so the playtest needs no audio files. play("bolt") etc.

const RATE := 22050
var muted := false
var _bank := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	#                    seconds  pitch from/to  noise  volume
	_bank = {
		"bolt": _make(0.14, 900.0, 420.0, 0.1, 0.35),
		"jump": _make(0.12, 260.0, 520.0, 0.05, 0.3),
		"hop": _make(0.2, 420.0, 980.0, 0.1, 0.35),
		"land": _make(0.07, 160.0, 70.0, 0.7, 0.3),
		"petal": _make(0.22, 780.0, 1170.0, 0.0, 0.35),
		"light": _make(0.9, 220.0, 440.0, 0.15, 0.6),
		"talk": _make(0.05, 330.0, 300.0, 0.0, 0.25),
		"beam": _make(3.6, 95.0, 160.0, 0.25, 0.5),
		"dash": _make(0.22, 500.0, 180.0, 0.7, 0.4),
		"puff": _make(0.35, 300.0, 60.0, 0.75, 0.45),
		"ouch": _make(0.25, 520.0, 240.0, 0.1, 0.4),
		"swap": _make(0.25, 440.0, 880.0, 0.0, 0.35),
		"fire": _make(0.35, 160.0, 90.0, 0.8, 0.5),
		"water": _make(0.45, 260.0, 420.0, 0.65, 0.4),
		"stone": _make(0.3, 120.0, 55.0, 0.6, 0.6),
		"arrow": _make(0.14, 1400.0, 700.0, 0.35, 0.3),
		"holy": _make(0.5, 523.0, 784.0, 0.05, 0.4),
		"boom": _make(1.0, 110.0, 30.0, 0.7, 0.9)}
	for i in 14:
		var v := AudioStreamPlayer.new()
		v.volume_db = -8.0
		add_child(v)
		_voices.append(v)


func play(sound: String) -> void:
	if muted:
		return
	var v := _voices[_next]
	_next = (_next + 1) % _voices.size()
	v.stream = _bank[sound]
	v.pitch_scale = randf_range(0.92, 1.08)
	v.play()


func _make(seconds: float, from: float, to: float, noise: float, volume: float) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var held := 0.0
	for i in count:
		var t := float(i) / count
		phase += lerpf(from, to, t) / RATE
		if i % 5 == 0:
			held = randf_range(-1.0, 1.0)
		var tone := 0.6 * sin(phase * TAU) + 0.25 * signf(sin(phase * TAU))
		var env := minf(t * 40.0, 1.0) * pow(1.0 - t, 1.6)
		data.encode_s16(i * 2, int(clampf(lerpf(tone, held, noise) * env * volume, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
