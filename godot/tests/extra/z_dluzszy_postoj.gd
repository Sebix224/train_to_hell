extends RefCounted
## Dłuższy postój (Prompt 4): dokładnie jeden na 10 przejechanych przystanków i zawsze na zwykłym przystanku,
## także gdy licznik 11, 21, 31… wypada na czarnym przystanku albo przy stole demona (każde przesunięcie rozkładu).


func run(t) -> void:
	_every_offset(t)
	_real_arrival(t)


func _start(off: int) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = 1
	Game.start_run({"pet": "dog"})
	Game.run.stopOff = off
	Game.run.turn = false
	Game.run.phase = "travel"


func _kind(n: int) -> String:
	return Game.kind_of(Data.station_at(n))


func _every_offset(t) -> void:
	var bad := []
	var moved := 0
	for off in range(Data.day_len()):
		_start(off)
		var longs := []
		for n in range(2, 72):
			Game.run.station = n
			var kind := _kind(n)
			Cond.long_stop_arrive(kind)
			if kind == "safe" and Cond.long_stop_at(n):
				longs.append(n)
		for n in longs:
			if n < Cond.WORKER_FIRST:
				bad.append("przesunięcie %d: dłuższy postój na %d" % [off, n])
			elif not Cond.is_worker_station(n):
				moved += 1
		for w in range(Cond.WORKER_FIRST, 62, Cond.WORKER_EVERY):
			var c := 0
			for n in longs:
				if n >= w and n < w + Cond.WORKER_EVERY:
					c += 1
			if c != 1:
				bad.append("przesunięcie %d, przystanki %d–%d: %d" % [off, w, w + Cond.WORKER_EVERY - 1, c])
	t.ok(bad.is_empty(), "Dłuższy postój: dokładnie jeden na 10 przystanków, na zwykłym przystanku, dla każdego przesunięcia rozkładu %s" % str(bad.slice(0, 3)))
	t.ok(moved > 0, "Dłuższy postój: test obejmuje postój przeniesiony z czarnego przystanku albo od demona (%d)" % moved)


## Prawdziwy przyjazd: licznik 11 wypada na czarnym przystanku (albo u demona), dłuższy postój jest na następnym zwykłym,
## a „Koniec postoju” pada tylko po nim.
func _real_arrival(t) -> void:
	var off := -1
	for o in range(Data.day_len()):
		_start(o)
		if _kind(11) == "black" and _kind(12) == "safe":
			off = o
			break
	if off < 0:
		for o in range(Data.day_len()):
			_start(o)
			if _kind(11) != "safe" and _kind(12) == "safe":
				off = o
				break
	t.ok(off >= 0, "Dłuższy postój: jest rozkład, w którym licznik 11 nie jest zwykłym przystankiem")
	if off < 0:
		return
	_start(off)
	var evs := []
	var cb := func(kind, info): if kind == "worker_stop": evs.append(bool(info.get("on", false)))
	Bus.v2_event.connect(cb)
	var r = Game.run
	r.station = 10
	r.phase = "travel"
	r.eventId = null
	r.demon = null
	r.t = 999.0
	t._tick(0.2)
	var at11: bool = int(r.station) == 11 and r.phase != "stop" and not Cond.worker_stop()
	r.demon = null
	r.eventId = null
	Game.depart()
	var no_end := not evs.has(false)
	r.eventId = null
	r.t = 999.0
	t._tick(0.2)
	var long12: bool = int(r.station) == 12 and r.phase == "stop" and Cond.worker_stop() and Cond.room_open() \
		and float(r.stopDur) >= float(Game.S.stopDur) * 2.9 and evs.has(true)
	var quiet_on := Cond.quiet_ok()
	r.v2.faint.state = "fall"
	var quiet_faint := Cond.quiet_ok()
	r.v2.faint.state = "none"
	Game.depart()
	var end12 := evs.count(false) == 1
	Bus.v2_event.disconnect(cb)
	t.ok(at11 and no_end, "Dłuższy postój: na liczniku 11 (czarny przystanek albo demon) nie ma postoju ani „Koniec postoju”")
	t.ok(long12, "Dłuższy postój: przeniesiony na następny zwykły przystanek (pokój otwarty, dłuższy czas)")
	t.ok(end12, "Dłuższy postój: „Koniec postoju” raz, po prawdziwym dłuższym postoju")
	t.ok(quiet_on and not quiet_faint, "Chwila ciszy: na przeniesionym postoju jest, w czasie omdlenia nie")
