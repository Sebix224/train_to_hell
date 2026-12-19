extends Node
## Dźwięk w całości syntezowany (port audio.js).
## Efekty i pętle tła są liczone raz w wątku roboczym jako PCM16 i odtwarzane z puli AudioStreamPlayer.
## Audio samo podpina się pod Bus i samo przełącza tło według Game.run.phase (patrz GODOT.md).

const Synth := preload("res://scenes/games/sfx_synth.gd")

const SFX_RATE := 44100
const AMB_RATE := 16000
const POOL := 10
## Autorka: dźwięki w tej wersji są wyłączone (dodamy je później). false włącza je z powrotem.
const SOUND_OFF := true
## Autorka (19 grudnia): gwizd przy odjeździe ma być, choć reszta dźwięków czeka; te grają mimo SOUND_OFF.
const SOUND_KEEP := ["whistle"]
const MASTER := 0.75
const SFX_GAIN := 0.7
const AMB_GAIN := 0.55
## Tło jest w buforze ściszone o tyle (zapas przed przesterowaniem PCM16), a szyna Ambient to oddaje.
const AMB_HEADROOM := 0.45
const FADE := 0.9

const COOLDOWN := {"click": 0.03, "loot": 0.05, "coin": 0.05, "kill": 0.04, "crit": 0.06, "whistle": 0.8, "demon": 0.8, "black": 0.8, "door": 0.25, "punch": 0.08, "tap": 0.04, "laugh": 0.05, "bell": 1.0, "heartbeat": 0.6}
## Losowanie wysokości przy odtwarzaniu (w JS losowane przy syntezie)
const PITCH := {"click": [0.93, 1.08], "crit": [0.97, 1.05], "loot": [0.95, 1.1], "kill": [0.9, 1.12], "coin": [0.97, 1.05], "pet": [0.92, 1.12], "card": [0.96, 1.05], "thunk": [0.95, 1.05], "punch": [0.94, 1.06], "tap": [0.9, 1.15], "laugh": [0.88, 1.08]}
const SFX_NAMES := ["click", "crit", "loot", "kill", "thunk", "pet", "door", "whistle", "photo", "coin", "build", "levelup", "bad", "good", "dice", "card", "demon", "black", "punch", "heartbeat", "faint", "bell", "laugh", "voice_wake", "tap", "whoosh"]
const AMB_NAMES := ["travel", "stop", "black", "demon", "tunnel"]
## Kolejność generowania: najpierw to, co słychać od razu po starcie.
const ORDER := ["s:click", "s:crit", "s:loot", "s:kill", "s:thunk", "s:pet", "s:door", "s:whistle", "a:travel", "s:photo", "s:coin", "s:build", "s:levelup", "s:bad", "s:good", "s:dice", "s:card", "a:stop", "s:demon", "s:black", "a:black", "a:demon", "a:tunnel", "s:punch", "s:tap", "s:heartbeat", "s:bell", "s:faint", "s:whoosh", "s:laugh", "s:voice_wake"]

var muted := false
var volume := 1.0
## Gdy true, tło wynika z fazy gry. ambient(kind) ustawia tło ręcznie, gdy auto_ambient == false.
var auto_ambient := true

var _disabled := false
var _mutex := Mutex.new()
var _pcm := {}          # "s:name" / "a:kind" -> {data, rate, loop}
var _streams := {}
var _task := -1
var _abort := [false]
var _players: Array[AudioStreamPlayer] = []
var _amb: Array[AudioStreamPlayer] = []
var _amb_idx := 0
var _amb_tweens := [null, null]
var _last := {}
var _wanted := "none"
var _current := ""
var _waiting := ""
var _settings_synced := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_disabled = (SOUND_OFF and SOUND_KEEP.is_empty()) or DisplayServer.get_name() == "headless"
	_setup_buses()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.bus = "Ambient"
		a.volume_db = -80.0
		add_child(a)
		_amb.append(a)
	_connect_bus()
	if not _disabled:
		if OS.has_feature("web") and (OS.has_feature("nothreads") or not OS.has_feature("threads")):
			# Przeglądarka bez wątków: synteza na głównym wątku, chwilę po pokazaniu ekranu tytułowego
			get_tree().create_timer(0.6).timeout.connect(_worker)
		else:
			_task = WorkerThreadPool.add_task(_worker, false, "Synteza dźwięku")


func _exit_tree() -> void:
	_abort[0] = true
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _setup_buses() -> void:
	for spec in [["SFX", SFX_GAIN], ["Ambient", AMB_GAIN / AMB_HEADROOM]]:
		if AudioServer.get_bus_index(spec[0]) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, spec[0])
			AudioServer.set_bus_send(idx, "Master")
			AudioServer.set_bus_volume_db(idx, linear_to_db(spec[1]))
	var has_comp := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectCompressor:
			has_comp = true
	if not has_comp:
		var c := AudioEffectCompressor.new()
		c.threshold = -16.0
		c.ratio = 5.0
		c.attack_us = 3000.0
		c.release_ms = 250.0
		AudioServer.add_bus_effect(0, c)
	_apply_volume()


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, MASTER * volume)))
	AudioServer.set_bus_mute(0, muted)


func _connect_bus() -> void:
	Bus.gain.connect(_on_gain)
	Bus.hit.connect(func(_i): sfx("thunk"))
	Bus.petted.connect(func(): sfx("pet"))
	Bus.sfx.connect(sfx)
	Bus.arrived.connect(_on_arrived)
	Bus.departed.connect(func(_i): sfx("whistle"))


func _on_gain(g: Dictionary) -> void:
	match str(g.get("source", "")):
		"click":
			sfx("crit" if g.get("crit", false) else "click")
		"loot":
			sfx("loot")
		"kill":
			if g.get("byPlayer", false):
				sfx("kill")


func _on_arrived(info: Dictionary) -> void:
	var kind := str(info.get("kind", ""))
	if kind == "black":
		sfx("black")
	else:
		sfx("door")
	if kind == "demon":
		get_tree().create_timer(1.8).timeout.connect(func():
			var r = Game.get("run")
			if r is Dictionary and str(r.get("phase", "")) == "demon":
				sfx("demon")
		)


# ---------------------------------------------------------------- API

## Zostawione dla zgodności z wersją webową (tam wymagał gestu). Tu nic nie robi.
func init() -> void:
	pass


func sfx(name: String) -> void:
	if _disabled or muted or not SFX_NAMES.has(name) or (SOUND_OFF and not SOUND_KEEP.has(name)):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var cd: float = COOLDOWN.get(name, 0.02)
	if now - float(_last.get(name, -10.0)) < cd:
		return
	var st := _stream("s:" + name)
	if st == null:
		# Krótkie efekty liczymy od ręki, długie poczekają na wątek.
		if ["click", "loot", "card", "thunk", "pet", "kill", "coin", "crit", "punch", "tap"].has(name):
			_store("s:" + name, _make_sfx(name, [false]))
			st = _stream("s:" + name)
		if st == null:
			return
	var p: AudioStreamPlayer = null
	for pl in _players:
		if not pl.playing:
			p = pl
			break
	if p == null:
		return
	_last[name] = now
	p.stream = st
	var pr: Array = PITCH.get(name, [1.0, 1.0])
	p.pitch_scale = randf_range(pr[0], pr[1])
	p.play()


func ambient(kind: String) -> void:
	_wanted = kind
	if not auto_ambient:
		_apply_ambient(kind)


func set_muted(b: bool) -> void:
	muted = b
	_apply_volume()


func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	_apply_volume()


## true, gdy wszystkie dźwięki są już policzone (do testów).
func is_ready() -> bool:
	_mutex.lock()
	var n := _pcm.size()
	_mutex.unlock()
	return n >= (SOUND_KEEP.size() if SOUND_OFF else ORDER.size())


# ---------------------------------------------------------------- tło

func _auto_kind() -> String:
	var r = Game.get("run")
	if not (r is Dictionary) or r.get("over", false):
		return "none"
	var ph := str(r.get("phase", ""))
	match ph:
		"travel", "stop", "black", "demon", "tunnel":
			return ph
	return "none"


func _process(_dt: float) -> void:
	if not _settings_synced:
		var m = Game.get("meta")
		if m is Dictionary and m.has("settings"):
			_settings_synced = true
			var s: Dictionary = m.settings
			muted = bool(s.get("muted", muted))
			volume = float(s.get("volume", volume))
			_apply_volume()
	if _disabled or SOUND_OFF:
		return
	var desired := _auto_kind() if auto_ambient else _wanted
	if desired != _current:
		_apply_ambient(desired)
	elif _waiting != "" and _waiting == _current and _stream("a:" + _waiting) != null:
		var k := _waiting
		_waiting = ""
		_start_amb(k)


func _apply_ambient(kind: String) -> void:
	if kind == _current:
		return
	_current = kind
	_waiting = ""
	var old := _amb[_amb_idx]
	if old.playing:
		_fade(_amb_idx, 0.0, true)
	if not AMB_NAMES.has(kind):
		return
	if _stream("a:" + kind) == null:
		_waiting = kind
		return
	_start_amb(kind)


func _start_amb(kind: String) -> void:
	var cur := _amb[_amb_idx]
	if cur.playing:
		_fade(_amb_idx, 0.0, true)
	_amb_idx = 1 - _amb_idx
	var p := _amb[_amb_idx]
	var st: AudioStreamWAV = _stream("a:" + kind)
	p.stream = st
	p.volume_db = -80.0
	p.play(randf() * st.get_length())
	_fade(_amb_idx, 1.0, false)


func _fade(idx: int, to: float, stop_after: bool) -> void:
	var p := _amb[idx]
	if _amb_tweens[idx]:
		_amb_tweens[idx].kill()
	var from := db_to_linear(p.volume_db)
	var tw := create_tween()
	tw.tween_method(func(v: float): p.volume_db = linear_to_db(maxf(v, 0.0001)), from, to, FADE)
	if stop_after:
		tw.tween_callback(p.stop)
	_amb_tweens[idx] = tw


# ---------------------------------------------------------------- strumienie

func _store(key: String, entry: Dictionary) -> void:
	if entry.is_empty():
		return
	_mutex.lock()
	_pcm[key] = entry
	_mutex.unlock()


func _stream(key: String) -> AudioStreamWAV:
	if _streams.has(key):
		return _streams[key]
	_mutex.lock()
	var e = _pcm.get(key)
	_mutex.unlock()
	if e == null:
		return null
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = e.rate
	w.stereo = false
	w.data = e.data
	if e.loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = e.data.size() / 2
	_streams[key] = w
	return w


func _worker() -> void:
	for key in ORDER:
		if _abort[0]:
			return
		_mutex.lock()
		var have := _pcm.has(key)
		_mutex.unlock()
		if have:
			continue
		var kind: String = key.substr(2)
		if SOUND_OFF and not (key.begins_with("s:") and SOUND_KEEP.has(kind)):
			continue
		var entry := _make_sfx(kind, _abort) if key.begins_with("s:") else _make_amb(kind, _abort)
		if _abort[0]:
			return
		_store(key, entry)


# ---------------------------------------------------------------- efekty (port FX)

func _make_sfx(name: String, abort: Array) -> Dictionary:
	var lens := {"click": 0.12, "crit": 0.3, "loot": 0.2, "kill": 0.2, "photo": 0.32, "coin": 0.28, "build": 0.4, "levelup": 0.55, "bad": 0.42, "good": 0.4, "dice": 0.36, "card": 0.12, "thunk": 0.25, "demon": 1.25, "black": 1.3, "whistle": 1.25, "door": 0.6, "pet": 0.2, "punch": 0.22, "tap": 0.08, "heartbeat": 0.9, "faint": 1.6, "bell": 2.6, "laugh": 1.3, "voice_wake": 3.9, "whoosh": 0.7}
	var s := Synth.new(SFX_RATE, lens.get(name, 0.5) + 0.05)
	s.abort = abort
	match name:
		"click":
			s.noise(0.05, {"freq": 1500, "q": 1.6, "vol": 0.07})
			s.tone(170, 0.05, {"type": "triangle", "vol": 0.09})
		"crit":
			s.noise(0.08, {"freq": 2800, "q": 1, "vol": 0.14})
			s.tone(420, 0.2, {"type": "square", "vol": 0.06, "to": 840})
			s.tone(630, 0.2, {"type": "triangle", "vol": 0.09, "to": 1200, "when": 0.02})
		"loot":
			s.tone(780, 0.09, {"type": "triangle", "vol": 0.09})
			s.tone(1170, 0.1, {"type": "triangle", "vol": 0.07, "when": 0.04})
		"kill":
			s.noise(0.12, {"freq": 480, "q": 0.8, "vol": 0.2, "to": 150})
			s.tone(120, 0.12, {"type": "square", "vol": 0.06, "to": 50})
		"photo":
			s.noise(0.03, {"freq": 3400, "q": 2, "vol": 0.18})
			s.noise(0.04, {"freq": 2000, "q": 2, "vol": 0.18, "when": 0.08})
			s.tone(2400, 0.16, {"type": "sine", "vol": 0.04, "to": 500, "when": 0.1})
		"coin":
			s.tone(1320, 0.09, {"type": "square", "vol": 0.04})
			s.tone(1980, 0.17, {"type": "square", "vol": 0.04, "when": 0.06})
		"build":
			for i in 3:
				s.noise(0.05, {"freq": 1100 - i * 160, "q": 3, "vol": 0.2, "when": i * 0.1})
				s.tone(150 - i * 18, 0.07, {"type": "square", "vol": 0.06, "when": i * 0.1})
		"levelup":
			var fs := [392, 494, 587, 784]
			for i in fs.size():
				s.tone(fs[i], 0.18, {"type": "triangle", "vol": 0.1, "when": i * 0.08})
		"bad":
			s.tone(180, 0.36, {"type": "sawtooth", "vol": 0.09, "to": 70})
			s.tone(187, 0.36, {"type": "sawtooth", "vol": 0.06, "to": 62})
		"good":
			s.tone(523, 0.16, {"type": "triangle", "vol": 0.1})
			s.tone(698, 0.26, {"type": "triangle", "vol": 0.1, "when": 0.1})
		"dice":
			for i in 6:
				s.noise(0.025, {"freq": s.rand(1800, 3600), "q": 5, "vol": 0.2 - i * 0.02, "when": i * 0.052 + s.rand(0, 0.012)})
		"card":
			s.noise(0.07, {"freq": 4200, "q": 0.7, "vol": 0.09, "to": 1400})
		"thunk":
			s.tone(90, 0.2, {"type": "sine", "vol": 0.3, "to": 42})
			s.noise(0.05, {"freq": 400, "q": 1, "vol": 0.16})
		"demon":
			for f in [55.0, 58.3, 82.4]:
				s.tone(f, 1.15, {"type": "sawtooth", "vol": 0.09, "attack": 0.18, "to": f * 0.8})
			s.noise(1.1, {"freq": 300, "q": 0.6, "vol": 0.09, "attack": 0.3, "to": 90})
		"black":
			s.noise(1.2, {"freq": 900, "q": 0.5, "vol": 0.14, "attack": 0.02, "to": 60})
			s.tone(46, 1.2, {"type": "sine", "vol": 0.3, "attack": 0.05, "to": 30})
		"whistle":
			for f in [587.0, 740.0, 880.0]:
				s.tone(f, 1.15, {"type": "sawtooth", "vol": 0.028, "attack": 0.08, "to": f * 0.985})
			s.noise(1.1, {"freq": 1500, "q": 3, "vol": 0.04, "attack": 0.1})
		"door":
			s.noise(0.5, {"freq": 700, "q": 2, "vol": 0.09, "attack": 0.03, "to": 240})
			s.noise(0.05, {"freq": 300, "q": 1.4, "vol": 0.2, "when": 0.5})
		"pet":
			s.tone(340, 0.14, {"type": "triangle", "vol": 0.08, "to": 480})
		"punch":
			# kasownik: metaliczny szczęk i krótki syk „energii”
			s.noise(0.03, {"freq": 3800, "q": 4, "vol": 0.2})
			s.tone(210, 0.06, {"type": "square", "vol": 0.07, "to": 90})
			s.noise(0.14, {"freq": 900, "q": 1.2, "vol": 0.05, "when": 0.05, "to": 2400})
		"tap":
			s.tone(520, 0.05, {"type": "triangle", "vol": 0.07, "to": 700})
		"heartbeat":
			s.tone(55, 0.18, {"type": "sine", "vol": 0.6, "to": 36})
			s.tone(52, 0.22, {"type": "sine", "vol": 0.45, "to": 32, "when": 0.28})
		"faint":
			s.tone(330, 1.5, {"type": "sine", "vol": 0.12, "attack": 0.05, "to": 70})
			s.tone(333, 1.5, {"type": "sine", "vol": 0.08, "attack": 0.05, "to": 66})
			s.noise(1.4, {"freq": 2400, "q": 0.6, "vol": 0.05, "attack": 0.2, "to": 200})
		"bell":
			# dzwon starego zegara: niharmoniczne alikwoty i długie wybrzmienie
			for pr in [[1.0, 0.16], [2.0, 0.07], [2.76, 0.06], [5.4, 0.03], [0.5, 0.05]]:
				s.tone(392.0 * pr[0], 2.5, {"type": "sine", "vol": pr[1], "attack": 0.004})
			s.noise(0.02, {"freq": 3000, "q": 2, "vol": 0.08})
		"whoosh":
			s.noise(0.6, {"freq": 400, "q": 1.2, "vol": 0.12, "attack": 0.2, "to": 2600})
		"laugh":
			# „ha-ha-ha” demona: opadające pulsy piłokształtne z szumem oddechu
			var t := 0.0
			for i in 6:
				var f := 150.0 - i * 9.0
				s.tone(f, 0.13, {"type": "sawtooth", "vol": 0.12, "attack": 0.015, "to": f * 0.82, "when": t})
				s.tone(f * 1.5, 0.12, {"type": "square", "vol": 0.03, "attack": 0.015, "to": f * 1.2, "when": t})
				s.noise(0.12, {"freq": 1200, "q": 1.5, "vol": 0.05, "when": t})
				t += 0.19 - i * 0.008
		"voice_wake":
			# Melodyjny, rozbawiony śpiew demona: „Wake up, wake up, time to surrender to fate.”
			# Sylaby: [start, długość, ton od, ton do, spółgłoska na początku]
			var syl := [
				[0.00, 0.30, 165.0, 196.0, true], [0.34, 0.22, 196.0, 175.0, false],
				[0.70, 0.30, 147.0, 185.0, true], [1.04, 0.26, 185.0, 156.0, false],
				[1.46, 0.26, 175.0, 208.0, true], [1.75, 0.14, 208.0, 196.0, true],
				[1.92, 0.18, 220.0, 233.0, false], [2.12, 0.12, 208.0, 196.0, true],
				[2.28, 0.18, 247.0, 262.0, true], [2.50, 0.16, 220.0, 208.0, false],
				[2.70, 0.55, 196.0, 131.0, true],
			]
			for e in syl:
				var w: float = e[0]
				var d: float = e[1]
				var f0: float = e[2]
				var f1: float = e[3]
				s.tone(f0, d, {"type": "sawtooth", "vol": 0.07, "attack": 0.03, "to": f1, "when": w})
				s.tone(f0 * 2.0, d, {"type": "triangle", "vol": 0.045, "attack": 0.03, "to": f1 * 2.0, "when": w})
				s.tone(f0 * 3.01, d * 0.9, {"type": "sine", "vol": 0.02, "attack": 0.04, "to": f1 * 3.01, "when": w})
				s.noise(d, {"freq": 900.0, "q": 3, "vol": 0.03, "attack": 0.03, "when": w})
				if e[4]:
					s.noise(0.04, {"freq": 3200.0, "q": 4, "vol": 0.08, "when": maxf(0.0, w - 0.02)})
			# śmieszek na końcu: „he-he-he”
			for i in 3:
				var t := 3.35 + i * 0.13
				s.tone(240.0 - i * 18.0, 0.09, {"type": "sawtooth", "vol": 0.06, "attack": 0.01, "to": 200.0 - i * 18.0, "when": t})
				s.noise(0.08, {"freq": 1400, "q": 1.5, "vol": 0.04, "when": t})
		_:
			return {}
	return {"data": s.to_pcm16(), "rate": SFX_RATE, "loop": false}


# ---------------------------------------------------------------- tło (port BUILD i scheduler)

func _make_amb(kind: String, abort: Array) -> Dictionary:
	var cross := 1.0
	var length := 12.0
	match kind:
		"travel":
			length = 8.0 * 1.07
		"demon":
			length = 9.0 * 1.78
		"black", "tunnel":
			length = 16.0
	var s := Synth.new(AMB_RATE, length + cross)
	s.abort = abort
	var total := length + cross
	match kind:
		"travel":
			s.loop_noise(150, 0.7, "lowpass", 0.5)
			s.loop_noise(650, 0.5, "bandpass", 0.05)
			s.loop_osc(58, "sawtooth", 0.05, 180)
			# dwa wózki: ta-tam ... ta-tam
			var gaps := [0.17, 0.46, 0.17, 0.27]
			var t := 0.15
			var i := 0
			while t < total:
				var accent := 1.0 if i % 2 == 0 else 0.72
				var p := s.rand(0.96, 1.04)
				s.noise(0.05, {"freq": 260 * p, "q": 1.2, "vol": 0.5 * accent, "when": t})
				s.tone(66 * p, 0.075, {"type": "sine", "vol": 0.75 * accent, "to": 40, "when": t})
				s.noise(0.02, {"freq": 2500, "q": 3, "vol": 0.05 * accent, "when": t + 0.004})
				t += gaps[i % 4]
				i += 1
		"stop":
			s.loop_osc(120, "sawtooth", 0.016, 3000, [7.25, 0.007])
			s.loop_noise(380, 0.4, "lowpass", 0.09)
			var t2 := 0.15
			while t2 < total:
				if s.rng.randf() < 0.3:
					s.noise(0.02, {"freq": 3400, "q": 6, "vol": 0.05, "when": t2})
				t2 += s.rand(0.6, 2.4)
		"black":
			s.loop_osc(36.7, "sine", 0.42, 0.0, [0.3125, 0.09])
			s.loop_osc(37.4, "sine", 0.32)
			s.loop_osc(55.4, "triangle", 0.1)
			s.loop_noise(240, 1.3, "bandpass", 0.12, [0.125, 110])
			s.loop_osc(1244, "sine", 0.0045)
			s.loop_osc(1318, "sine", 0.0045)
		"demon":
			s.loop_osc(49, "sawtooth", 0.13, 260)
			s.loop_osc(49.7, "sawtooth", 0.13, 260)
			s.loop_osc(73.4, "sawtooth", 0.06, 340, [1.0 / length, 0.035])
			s.loop_noise(180, 0.9, "bandpass", 0.14, [1.0 / length, 70])
			# bicie serca
			var gaps2 := [0.28, 1.5]
			var t3 := 0.15
			var j := 0
			while t3 < total:
				s.tone(52, 0.2, {"type": "sine", "vol": 0.8, "to": 34, "when": t3})
				t3 += gaps2[j % 2]
				j += 1
		"tunnel":
			s.loop_noise(800, 2.2, "bandpass", 0.5, [0.4375, 620])
			s.loop_noise(280, 3, "bandpass", 0.3, [0.6875, 190])
			s.loop_osc(110, "triangle", 0.05, 0.0, [], [0.25, 34])
		_:
			return {}
	if s.is_aborted():
		return {}
	s.make_loop(length, cross)
	s.scale(AMB_HEADROOM)
	return {"data": s.to_pcm16(), "rate": AMB_RATE, "loop": true}
