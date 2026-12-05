class_name Sfx
extends Node
## The prototype's synthesized sounds, rendered once into AudioStreamWAV at start.
## No asset files: same recipes (tone/noise envelopes) as the HTML version.

const RATE := 22050
const GAP := {"shoot": 0.08, "hit": 0.05, "boom": 0.07, "zap": 0.07, "gem": 0.045, "kill": 0.04}
const JITTER := {"hit": 0.2, "kill": 0.3, "gem": 0.2}  # random pitch range, replaces the prototype's random freq

var streams := {}
var last := {}
var players: Array = []
var next := 0


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	var b := {}
	b["shoot"] = _tone([], 0, 900, 0.05, "square", 0.01, 0.5)
	b["hit"] = _tone([], 0, 265, 0.05, "triangle", 0.03, 0.6)
	b["kill"] = _tone([], 0, 680, 0.06, "square", 0.018, 1.8)
	b["boom"] = _tone(_noise([], 0, 0.35, 0.16, 1700), 0, 90, 0.3, "sine", 0.1, 0.4)
	b["zap"] = _tone([], 0, 1500, 0.08, "saw", 0.025, 0.3)
	b["gem"] = _tone([], 0, 1450, 0.05, "sine", 0.025, 1.5)
	b["hurt"] = _tone([], 0, 140, 0.2, "saw", 0.07, 0.5)
	var lvl := []
	for i in 4:
		lvl = _tone(lvl, i * 0.06, [523, 659, 784, 1047][i], 0.18, "square", 0.045, 1.0)
	b["lvl"] = lvl
	b["pick"] = _tone([], 0, 660, 0.12, "triangle", 0.08, 2)
	var leg := _noise([], 0, 0.6, 0.08, 4000)
	for i in 6:
		leg = _tone(leg, i * 0.055, [392, 523, 659, 784, 1047, 1319][i], 0.4, "saw", 0.03, 1.0)
	b["leg"] = leg
	b["nova"] = _tone(_noise([], 0, 0.8, 0.2, 900), 0, 60, 0.7, "sine", 0.18, 0.5)
	b["combo"] = _tone([], 0, 1046, 0.12, "square", 0.045, 1.5)
	b["boss"] = _tone(_tone([], 0, 70, 1.2, "saw", 0.1, 0.6), 0, 73, 1.2, "saw", 0.1, 0.6)
	for k in b:
		streams[k] = _wav(b[k])


func play(k: String) -> void:
	if not streams.has(k):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - last.get(k, -1.0) < GAP.get(k, 0.0):
		return
	last[k] = now
	var p: AudioStreamPlayer = players[next]
	next = (next + 1) % players.size()
	p.stream = streams[k]
	var j: float = JITTER.get(k, 0.0)
	p.pitch_scale = 1.0 + randf_range(-j, j)
	p.play()


# --- synthesis: mix into a float buffer at `at` seconds ---
static func _tone(buf: Array, at: float, f: float, d: float, type: String, vol: float, slide: float) -> Array:
	var n := int(d * RATE)
	var o := int(at * RATE)
	if buf.size() < o + n:
		buf.resize(o + n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		var fr := f * pow(maxf(slide, 0.01), k)
		ph = fmod(ph + fr / RATE, 1.0)
		var s := 0.0
		match type:
			"square": s = 1.0 if ph < 0.5 else -1.0
			"triangle": s = 4.0 * absf(ph - 0.5) - 1.0
			"saw": s = 2.0 * ph - 1.0
			_: s = sin(ph * TAU)
		var g := vol * pow(0.0001 / vol, k)  # exponential decay to silence
		buf[o + i] = (buf[o + i] if buf[o + i] != null else 0.0) + s * g
	return buf


static func _noise(buf: Array, at: float, d: float, vol: float, freq: float) -> Array:
	var n := int(d * RATE)
	var o := int(at * RATE)
	if buf.size() < o + n:
		buf.resize(o + n)
	var y := 0.0
	for i in n:
		var k := float(i) / n
		var cut := freq * pow(80.0 / freq, k)
		var a := 1.0 - exp(-TAU * cut / RATE)  # one-pole low-pass
		y += a * (randf() * 2 - 1 - y)
		var g := vol * pow(0.0001 / vol, k)
		buf[o + i] = (buf[o + i] if buf[o + i] != null else 0.0) + y * g
	return buf


static func _wav(buf: Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		var v: float = buf[i] if buf[i] != null else 0.0
		data.encode_s16(i * 2, clampi(int(v * 2.5 * 32767), -32768, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
