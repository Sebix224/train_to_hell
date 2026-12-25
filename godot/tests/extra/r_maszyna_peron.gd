extends RefCounted
## Pakiet B (autorka, 25 grudnia). „Napraw maszynę” (karteczka naukowca: „Odpalić tylko na Bone Station.”): Ładunek
## pokazuje się demonowi tylko przy stole na Bone Station, na Forgotten Acts stół działa jak zwykle.
## „Z przystanku z demonem z kolei żaden pasażer nie może wysiąść”: przyjazd do stołu demona nikogo nie zabiera (poza
## daniną przy stole) i nikogo nie dodaje; kto miał tam wysiąść, wysiada na pierwszym zwykłym przystanku po nim.


func run(t) -> void:
	var keep_meta = Game.meta
	var keep_run = Game.run
	var keep_death = Game.death
	var keep_retire = Data.v2.route.get("retire")
	# bez losowego „przestaje jeździć” (8%), żeby sprawdzić, gdzie kto wysiada
	Data.v2.route.retire = 0.0
	_route(t)
	_charge(t)
	_next_off(t)
	_talks(t)
	_arrive_demon(t)
	_bear(t)
	Data.v2.route.retire = keep_retire
	Game.meta = keep_meta
	Game.run = keep_run
	Game.death = keep_death


## Świeża gra w życiu loops + 1, rozkład przesunięty o off (jak po śmierci na innym przystanku), pociąg w drodze.
func _start(loops: int, off: int) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = loops
	Game.start_run({"pet": "dog"})
	Game.run.stopOff = off
	Game.run.turn = false
	Game.run.phase = "travel"


## Licznik przyjazdu (od 2) na przystanek no w kierunku dir (1: w stronę 17., -1: z powrotem) przy bieżącym przesunięciu.
func _at(no: int, dir: int) -> int:
	for n in range(2, 2 + Data.day_len()):
		if Data.stop_no(n) == no and Data.route_dir(n) == dir:
			return n
	return -1


func _ids() -> Array:
	var out := []
	for p in Game.run.passengers:
		out.append(int(p.id))
	out.sort()
	return out


func _aboard(p: Dictionary) -> bool:
	return not Cond._passenger(p.id).is_empty()


func _waiting(p: Dictionary) -> bool:
	for q in Game.run.get("offTrain", []):
		if int(q.id) == int(p.id):
			return true
	return false


## Pasażer z rozmową (naukowiec, kobieta z baru) tuż przed ostatnim zdaniem.
func _talker(flag: String, step_key: String, lines: Array, job: String) -> Dictionary:
	var p: Dictionary = Game.make_passenger(job, false)
	p[flag] = true
	p[step_key] = maxi(0, lines.size() - 1)
	p.chat = true
	p.traitor = false
	p.stow = null
	p.need = null
	Cond.place(p)
	Game.run.passengers.append(p)
	return p


func _route(t) -> void:
	t.ok(int(Data.v2.ending.get("fireStop", -1)) == 5 and String(Data.stop_info(5).get("name", "")) == "Bone Station" and Cond.demon_stop(5),
		"Ładunek: przystanek odpalenia to 5., Bone Station (przystanek demona)")
	var demons := []
	for no in range(Data.route_first(), Data.route_last() + 1):
		if Cond.demon_stop(no):
			demons.append(no)
	t.ok(demons == [5, 10] and String(Data.stop_info(10).get("name", "")) == "Forgotten Acts", "Przystanki demona: 5. Bone Station i 10. Forgotten Acts %s" % str(demons))


## Ładunek gotowy i wszystkie tematy znane: przycisk tylko na Bone Station, w obu kierunkach i przy każdym przesunięciu.
func _charge(t) -> void:
	var bad := []
	for off in range(0, Data.day_len(), 5):
		_start(10, off)
		var r = Game.run
		Cond._endg().done = true
		for tp in Game.BASE_TOPICS:
			Game.meta.knowledge[tp] = true
		for no in [5, 10]:
			for dir in [1, -1]:
				r.station = _at(no, dir)
				r.demon = null
				Game.enter_demon()
				if bool(r.demon.canFinal) != (no == 5):
					bad.append("przesunięcie %d, przystanek %d, kierunek %d" % [off, no, dir])
	t.ok(bad.is_empty(), "Ładunek: przy gotowym Ładunku do pokazania tylko na Bone Station (oba kierunki, przesunięcia rozkładu) %s" % str(bad))
	_start(10, 0)
	var r = Game.run
	Cond._endg().done = true
	for tp in Game.BASE_TOPICS:
		Game.meta.knowledge[tp] = true
	# Forgotten Acts: stół jak zwykle; akcja „final” wywołana mimo to nic nie robi
	r.station = _at(10, 1)
	Game.enter_demon()
	t.ok(not bool(r.demon.canFinal) and String(r.demon.stage) == "greet", "Ładunek: na Forgotten Acts bez przycisku, stół jak zwykle")
	r.demon.canFinal = true
	Game.demon_act("final")
	t.ok(String(r.demon.stage) == "greet" and not bool(Game.meta.part1Done) and not bool(r.get("ended", false)), "Ładunek: poza Bone Station akcja „final” nic nie robi")
	# stary zapis przy stole Forgotten Acts z przyciskiem: po wczytaniu przycisku już nie ma
	Game.resume()
	t.ok(not bool(r.demon.canFinal), "Ładunek: stary zapis przy stole Forgotten Acts traci przycisk po wczytaniu")
	Game.demon_act("continue")
	t.ok(r.demon != null and String(r.demon.stage) != "victory" and not bool(Game.meta.part1Done), "Ładunek: na Forgotten Acts dalej zwykły stół demona")
	# Bone Station (z powrotem): Ładunek kończy grę jak dotąd
	r.demon = null
	r.station = _at(5, -1)
	Game.enter_demon()
	Game.resume()
	t.ok(bool(r.demon.canFinal), "Ładunek: na Bone Station przycisk zostaje (też po wczytaniu)")
	Game.demon_act("final")
	t.ok(String(r.demon.stage) == "victory" and bool(Game.meta.part1Done) and bool(r.get("ended", false)), "Ładunek: na Bone Station pokazany Ładunek kończy grę")


## Pierwszy przystanek, na którym da się wysiąść: następny, a gdy to przystanek demona, pierwszy zwykły po nim.
func _next_off(t) -> void:
	_start(1, 0)
	var r = Game.run
	r.phase = "stop"
	var cases := [[_at(4, 1), 6], [_at(9, 1), 11], [_at(11, -1), 9], [_at(6, -1), 4], [_at(3, 1), 4], [_at(12, -1), 11]]
	var bad := []
	for c in cases:
		r.station = int(c[0])
		var got: int = Cond.next_off_stop()
		if got != int(c[1]):
			bad.append("z %d: %d zamiast %d" % [Data.stop_no(int(c[0])), got, int(c[1])])
	t.ok(bad.is_empty(), "Następny przystanek do wysiadania: Bone Station i Forgotten Acts pominięte w obu kierunkach %s" % str(bad))
	var bad2 := []
	for off in range(Data.day_len()):
		r.stopOff = off
		for n in range(2, 2 + Data.day_len()):
			r.station = n
			var got2: int = Cond.next_off_stop()
			var nxt: int = Data.stop_no(n + 1)
			var want: int = Data.stop_no(n + 2) if Cond.demon_stop(nxt) else nxt
			if got2 != want or Cond.demon_stop(got2):
				bad2.append("przesunięcie %d, licznik %d" % [off, n])
	t.ok(bad2.is_empty(), "Następny przystanek do wysiadania: przy każdym przesunięciu nigdy przystanek demona %s" % str(bad2.slice(0, 3)))


## Naukowiec i kobieta z baru kończą rozmowę tuż przed przystankiem demona: wysiadają na pierwszym zwykłym po nim.
func _talks(t) -> void:
	# 2. życie: bez zdrajców (od 3. życia), żeby nikt z testu nie przeszedł na drugą stronę
	_start(1, 0)
	var r = Game.run
	r.station = _at(4, 1)
	var sci := _talker("sciTalk", "sciStep", Data.story.get("sciTalk", {}).get("lines", []), "inzynier")
	Cond.dialog_choose(sci.id, "sci_next")
	t.ok(bool(sci.get("sciDone", false)) and bool(sci.get("toWork", false)) and int(sci.get("stopW", -1)) == 6,
		"Naukowiec: po rozmowie przed Bone Station wysiada na 6. przystanku (%d)" % int(sci.get("stopW", -1)))
	Game.arrive()
	t.ok(String(r.phase) == "demon" and Data.stop_no(int(r.station)) == 5 and _aboard(sci), "Naukowiec: na Bone Station nie wysiada")
	Game.leave_demon()
	Game.arrive()
	t.ok(Data.stop_no(int(r.station)) == 6 and not _aboard(sci) and _waiting(sci), "Naukowiec: wysiada na 6. przystanku, pierwszym zwykłym po Bone Station")

	_start(1, 0)
	r = Game.run
	r.station = _at(9, 1)
	var bar := _talker("barTalk", "barStep", Data.story.get("barTalk", {}).get("lines", []), "")
	Cond.dialog_choose(bar.id, "bar_next")
	t.ok(bool(bar.get("barDone", false)) and bool(bar.get("toWork", false)) and int(bar.get("stopW", -1)) == 11,
		"Kobieta z baru: po rozmowie przed Forgotten Acts wysiada na 11. przystanku (%d)" % int(bar.get("stopW", -1)))
	Game.arrive()
	t.ok(String(r.phase) == "demon" and Data.stop_no(int(r.station)) == 10 and _aboard(bar), "Kobieta z baru: na Forgotten Acts nie wysiada")
	Game.leave_demon()
	Game.arrive()
	t.ok(Data.stop_no(int(r.station)) == 11 and not _aboard(bar) and _waiting(bar), "Kobieta z baru: wysiada na 11. przystanku, pierwszym zwykłym po Forgotten Acts")


## Przyjazd do stołu demona: nikt nie wysiada (też obłąkaniec po swoich przystankach i ktoś, kto miał tam wysiąść ze
## starego zapisu) i nikt nie wsiada. Na następnym przystanku wysiadają; przystanek ze starego zapisu się poprawia.
func _arrive_demon(t) -> void:
	var bad := []
	var bad_next := []
	for off in [0, 4, 9, 13, 18, 26]:
		for no in [5, 10]:
			for dir in [1, -1]:
				# 2. życie: bez zdrajców (od 3. życia), którzy nie wysiadają
				_start(1, off)
				var r = Game.run
				r.station = _at(no, dir) - 1
				var now := int(r.stats.get("stations", 0))
				var mad: Dictionary = Game.make_passenger("", false)
				mad.madman = true
				mad.noPool = true
				mad.madOff = now
				Cond.place(mad)
				r.passengers.append(mad)
				var work: Dictionary = r.passengers[0]
				work.toWork = true
				work.stopW = no
				work.traitor = false
				var home: Dictionary = r.passengers[1]
				home.toWork = false
				home.stopH = no
				home.traitor = false
				var before := _ids()
				Game.arrive()
				var where := "przesunięcie %d, przystanek %d, kierunek %d" % [off, no, dir]
				if String(r.phase) != "demon" or Data.stop_no(int(r.station)) != no or _ids() != before:
					bad.append(where)
				# następny przystanek: tu wysiadają (na czarnym dopiero, gdy wróci światło)
				Game.leave_demon()
				Game.arrive()
				var here: int = Data.stop_no(int(r.station))
				if String(r.phase) == "black":
					Game.apply_black()
				var ok_next: bool = not Cond.demon_stop(here) and not _aboard(mad) and not _aboard(work) and not _aboard(home) \
						and _waiting(work) and int(work.stopW) == here and _waiting(home) and int(home.stopH) == here
				if not ok_next:
					bad_next.append(where)
	t.ok(bad.is_empty(), "Przyjazd do stołu demona: nikt nie wysiada (też obłąkaniec i ktoś, kto miał tam wysiąść) i nikt nie wsiada %s" % str(bad))
	t.ok(bad_next.is_empty(), "Na pierwszym zwykłym przystanku po stole demona wysiadają; ich przystanek to teraz ten %s" % str(bad_next))
	# danina przy stole dalej zabiera ludzi
	_start(1, 0)
	var r2 = Game.run
	r2.station = _at(5, 1) - 1
	Game.arrive()
	var n0: int = r2.passengers.size()
	var d: Dictionary = r2.demon
	d.mode = "tribute"
	d.need = 2
	d.stage = "tribute"
	var pay := []
	for p in r2.passengers:
		if not Cond.pax_special(p) and pay.size() < 2:
			pay.append(p.id)
	Game.demon_act("pay", {"ids": pay, "meat": 0, "bound": 0})
	t.ok(r2.passengers.size() == n0 - 2, "Danina przy stole demona dalej zabiera ludzi (to nie wysiadanie)")
	# obłąkaniec przy stole demona zostaje także przy bezpośrednim wywołaniu
	_start(1, 0)
	var r3 = Game.run
	var m2: Dictionary = Game.make_passenger("", false)
	m2.madman = true
	m2.madOff = int(r3.stats.get("stations", 0))
	r3.passengers.append(m2)
	Cond.madman_tick(false, true)
	var stays := _aboard(m2)
	Cond.madman_tick(false)
	t.ok(stays and not _aboard(m2), "Obłąkaniec: przy stole demona zostaje, na zwykłym przystanku wysiada")


## Mężczyzna w niedźwiedzim polarze (3. przejechany przystanek, przed pierwszym demonem): gdy w następnym życiu ten przystanek wypada u demona, nie
## wsiada przy stole, tylko na następnym przystanku.
func _bear(t) -> void:
	var off_d := -1
	var off_s := -1
	for o in range(Data.day_len()):
		if Cond.demon_stop(Data.stop_no(3, o)):
			if off_d < 0:
				off_d = o
		elif off_s < 0:
			off_s = o
	t.ok(off_d >= 0 and off_s >= 0, "Polar: są rozkłady z 3. przystankiem u demona i bez")
	_start(3, off_d)
	var r = Game.run
	r.station = 2
	var before := _ids()
	Game.arrive()
	t.ok(String(r.phase) == "demon" and int(r.v2.get("bearPid", 0)) == 0 and _ids() == before, "Polar: przy stole demona nie wsiada")
	Game.leave_demon()
	Game.arrive()
	var bear := Cond._passenger(int(r.v2.get("bearPid", 0)))
	t.ok(int(r.station) == 4 and not bear.is_empty() and bool(bear.get("bear", false)), "Polar: wsiada na następnym przystanku")
	_start(3, off_s)
	r = Game.run
	r.station = 2
	Game.arrive()
	t.ok(int(r.v2.get("bearPid", 0)) != 0, "Polar: gdy 3. przystanek nie jest u demona, wsiada na nim")
	# 1. życie: 4 → 3 → 2 → 3 → 4 → 5; polar jest w pociągu, zanim gracz pierwszy raz siądzie do stołu
	_start(0, 0)
	r = Game.run
	r.station = 0
	r.turn = false
	var met := -1
	for i in 6:
		Game.arrive()
		if met < 0 and int(r.v2.get("bearPid", 0)) != 0:
			met = Data.stop_no(int(r.station))
		if String(r.phase) == "demon":
			break
		if String(r.phase) == "black":
			Game.apply_black()
	t.ok(met == 3 and String(r.phase) == "demon" and Data.stop_no(int(r.station)) == 5, "Polar: w 1. życiu wsiada na 3. przystanku, przed Bone Station (%d)" % met)

