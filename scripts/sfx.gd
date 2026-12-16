class_name Sfx
extends Node
## Placeholder sounds, built from math so there are no audio files to lose.
## To use a real recording: sounds["jingle"] = load("res://jingle.ogg")

const RATE := 22050
var sounds := {}


func _ready() -> void:
	# Supermarket fanfare: [semitones from A4, beats]
	sounds.jingle = _tune([[3, 1], [7, 1], [10, 1], [15, 2], [12, 1], [15, 3], [-99, 1],
		[14, 1], [12, 1], [10, 1], [12, 2], [7, 1], [3, 3]], 0.17)
	sounds.catch = _tune([[3, 1], [7, 1], [10, 1], [15, 3]], 0.1)
	sounds.wrong = _tune([[-2, 2], [-3, 2], [-4, 2], [-5, 5]], 0.14)
	sounds.miss = _slide(700, 250, 0.18)
	sounds.squeak = _slide(900, 1500, 0.07)
	sounds.start = _tune([[10, 1], [10, 1], [15, 3]], 0.13)


func play(sound: String, volume := -8.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = sounds[sound]
	p.volume_db = volume
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1, 1) * 30000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


func _tune(notes: Array, beat: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	for n in notes:
		var length := int(n[1] * beat * RATE)
		var f := 440.0 * pow(2.0, n[0] / 12.0) if n[0] > -90 else 0.0
		for i in length:
			var t := float(i) / RATE
			var fade := exp(-3.0 * t) * minf(1.0, i / 80.0) * minf(1.0, (length - i) / 200.0)
			out.append((sin(TAU * f * t) * 0.5 + sin(TAU * f * 2 * t) * 0.2 + sin(TAU * f * 3 * t) * 0.1) * fade)
	return _wav(out)


func _slide(from: float, to: float, seconds: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	var n := int(seconds * RATE)
	var phase := 0.0
	for i in n:
		var u := float(i) / n
		phase += TAU * lerpf(from, to, u) / RATE
		out.append(sin(phase) * 0.5 * sin(PI * u))
	return _wav(out)
