extends RefCounted
## Synteza offline do bufora float: port tone/noise/loopOsc/loopNoise/lfo z audio.js.
## Wynik zamieniany na AudioStreamWAV (PCM16). Działa w wątku roboczym (bez dostępu do drzewa sceny).

const SINE := 0
const TRIANGLE := 1
const SQUARE := 2
const SAW := 3
const TYPES := {"sine": SINE, "triangle": TRIANGLE, "square": SQUARE, "sawtooth": SAW}

var rate := 44100
var buf := PackedFloat32Array()
var rng := RandomNumberGenerator.new()
## Wspólna flaga przerwania (np. przy zamykaniu gry): [false]
var abort: Array = [false]


func _init(sample_rate: int, seconds: float, seed_v: int = 0) -> void:
	rate = sample_rate
	buf.resize(int(ceil(seconds * rate)))
	buf.fill(0.0)
	if seed_v != 0:
		rng.seed = seed_v
	else:
		rng.randomize()


func rand(a: float, b: float) -> float:
	return a + rng.randf() * (b - a)


static func _blep(t: float, dt: float) -> float:
	if t < dt:
		t /= dt
		return t + t - t * t - 1.0
	if t > 1.0 - dt:
		t = (t - 1.0) / dt
		return t * t + t + t + 1.0
	return 0.0


static func _osc(typ: int, phase: float, dt: float) -> float:
	if typ == SINE:
		return sin(TAU * phase)
	if typ == TRIANGLE:
		return 1.0 - 4.0 * absf(phase - 0.5)
	if typ == SAW:
		return 2.0 * phase - 1.0 - _blep(phase, dt)
	var s := 1.0 if phase < 0.5 else -1.0
	var p2 := phase + 0.5
	if p2 >= 1.0:
		p2 -= 1.0
	return s + _blep(phase, dt) - _blep(p2, dt)


# ---------------------------------------------------------------- filtr biquad (RBJ)

class Biquad:
	var b0 := 1.0
	var b1 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var z1 := 0.0
	var z2 := 0.0
	var kind := "lowpass"
	var rate := 44100.0
	var q := 1.0

	func _init(k: String, sample_rate: float, quality: float) -> void:
		kind = k
		rate = sample_rate
		q = maxf(0.0001, quality)

	func set_freq(f: float) -> void:
		f = clampf(f, 10.0, rate * 0.45)
		var w0 := TAU * f / rate
		var cw := cos(w0)
		var alpha := sin(w0) / (2.0 * q)
		var a0 := 1.0 + alpha
		if kind == "bandpass":
			b0 = alpha / a0
			b1 = 0.0
			b2 = -alpha / a0
		elif kind == "highpass":
			b0 = (1.0 + cw) * 0.5 / a0
			b1 = -(1.0 + cw) / a0
			b2 = b0
		else:
			b0 = (1.0 - cw) * 0.5 / a0
			b1 = (1.0 - cw) / a0
			b2 = b0
		a1 = -2.0 * cw / a0
		a2 = (1.0 - alpha) / a0

	func process(x: float) -> float:
		var y := b0 * x + z1
		z1 = b1 * x - a1 * y + z2
		z2 = b2 * x - a2 * y
		return y


# ---------------------------------------------------------------- dźwięki krótkie (z obwiednią)

## Obwiednia jak w WebAudio: wykładniczo z 0.0001 do vol w attack, potem do 0.0001 w chwili dur.
func tone(freq: float, dur: float, opt: Dictionary = {}) -> void:
	var t0: float = opt.get("when", 0.0)
	var typ: int = TYPES.get(opt.get("type", "sine"), SINE)
	var vol: float = maxf(0.0002, opt.get("vol", 0.2))
	var attack: float = opt.get("attack", 0.004)
	var to: float = opt.get("to", 0.0)
	var start := int(t0 * rate)
	var n := int((dur + 0.03) * rate)
	var na := maxi(1, int(attack * rate))
	var nd := maxi(1, int((dur - attack) * rate))
	var ndur := maxi(1, int(dur * rate))
	var ka := pow(vol / 0.0001, 1.0 / na)
	var kd := pow(0.0001 / vol, 1.0 / nd)
	var kf := 1.0
	if to > 0.0:
		kf = pow(maxf(20.0, to) / freq, 1.0 / ndur)
	var e := 0.0001
	var f := freq
	var phase := 0.0
	var size := buf.size()
	for i in n:
		var idx := start + i
		if idx >= size:
			break
		var dt := f / rate
		phase += dt
		if phase >= 1.0:
			phase -= 1.0
		if i < na:
			e *= ka
		elif i < na + nd:
			e *= kd
		buf[idx] += _osc(typ, phase, dt) * e
		if i < ndur:
			f *= kf


func noise(dur: float, opt: Dictionary = {}) -> void:
	var t0: float = opt.get("when", 0.0)
	var vol: float = maxf(0.0002, opt.get("vol", 0.2))
	var attack: float = opt.get("attack", 0.003)
	var freq: float = opt.get("freq", 1000.0)
	var to: float = opt.get("to", 0.0)
	var flt := Biquad.new(opt.get("type", "bandpass"), rate, opt.get("q", 1.0))
	flt.set_freq(freq)
	var start := int(t0 * rate)
	var n := int((dur + 0.03) * rate)
	var na := maxi(1, int(attack * rate))
	var nd := maxi(1, int((dur - attack) * rate))
	var ndur := maxi(1, int(dur * rate))
	var ka := pow(vol / 0.0001, 1.0 / na)
	var kd := pow(0.0001 / vol, 1.0 / nd)
	var kf := 1.0
	if to > 0.0:
		kf = pow(to / freq, 1.0 / ndur)
	var e := 0.0001
	var f := freq
	var size := buf.size()
	for i in n:
		var idx := start + i
		if idx >= size:
			break
		if to > 0.0 and i < ndur:
			f *= kf
			if (i & 15) == 0:
				flt.set_freq(f)
		if i < na:
			e *= ka
		elif i < na + nd:
			e *= kd
		buf[idx] += flt.process(rng.randf() * 2.0 - 1.0) * e


# ---------------------------------------------------------------- źródła ciągłe (tło)

## Szum filtrowany przez cały bufor. freq_lfo/gain_lfo: [częstotliwość Hz, głębokość].
func loop_noise(freq: float, q: float, ftype: String, vol: float, freq_lfo: Array = [], gain_lfo: Array = []) -> void:
	var flt := Biquad.new(ftype, rate, q)
	flt.set_freq(freq)
	var fl_r: float = freq_lfo[0] if freq_lfo.size() == 2 else 0.0
	var fl_d: float = freq_lfo[1] if freq_lfo.size() == 2 else 0.0
	var gl_r: float = gain_lfo[0] if gain_lfo.size() == 2 else 0.0
	var gl_d: float = gain_lfo[1] if gain_lfo.size() == 2 else 0.0
	var size := buf.size()
	var inv := 1.0 / rate
	for i in size:
		if (i & 4095) == 0 and abort[0]:
			return
		if fl_d != 0.0 and (i & 31) == 0:
			flt.set_freq(freq + fl_d * sin(TAU * fl_r * i * inv))
		var g := vol
		if gl_d != 0.0:
			g += gl_d * sin(TAU * gl_r * i * inv)
		buf[i] += flt.process(rng.randf() * 2.0 - 1.0) * g


## Oscylator przez cały bufor, opcjonalnie z filtrem dolnoprzepustowym (cutoff) i LFO.
func loop_osc(freq: float, type_name: String, vol: float, cutoff: float = 0.0, gain_lfo: Array = [], freq_lfo: Array = []) -> void:
	var typ: int = TYPES.get(type_name, SINE)
	var flt: Biquad = null
	if cutoff > 0.0:
		flt = Biquad.new("lowpass", rate, 0.707)
		flt.set_freq(cutoff)
	var gl_r: float = gain_lfo[0] if gain_lfo.size() == 2 else 0.0
	var gl_d: float = gain_lfo[1] if gain_lfo.size() == 2 else 0.0
	var fl_r: float = freq_lfo[0] if freq_lfo.size() == 2 else 0.0
	var fl_d: float = freq_lfo[1] if freq_lfo.size() == 2 else 0.0
	var size := buf.size()
	var inv := 1.0 / rate
	var phase := rng.randf()
	for i in size:
		if (i & 4095) == 0 and abort[0]:
			return
		var f := freq
		if fl_d != 0.0:
			f += fl_d * sin(TAU * fl_r * i * inv)
		var dt := f * inv
		phase += dt
		if phase >= 1.0:
			phase -= 1.0
		var s := _osc(typ, phase, dt)
		if flt:
			s = flt.process(s)
		var g := vol
		if gl_d != 0.0:
			g += gl_d * sin(TAU * gl_r * i * inv)
		buf[i] += s * g


## Bezszwowa pętla: koniec bufora (cross sekund za długością loop_sec) wtapia się w początek.
func make_loop(loop_sec: float, cross_sec: float) -> void:
	var n := int(loop_sec * rate)
	var c := mini(int(cross_sec * rate), buf.size() - n)
	for i in c:
		var w := float(i) / c
		var a := sqrt(w)
		var b := sqrt(1.0 - w)
		buf[i] = buf[i] * a + buf[n + i] * b
	buf.resize(n)


func scale(k: float) -> void:
	for i in buf.size():
		buf[i] *= k


func is_aborted() -> bool:
	return abort[0]


## PCM16 mono.
func to_pcm16() -> PackedByteArray:
	var n := buf.size()
	var out := PackedByteArray()
	out.resize(n * 2)
	for i in n:
		out.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	return out
