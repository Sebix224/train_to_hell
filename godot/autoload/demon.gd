extends Node
## Prompt 9 i 15: demon losu (Unmei). Życie, sceny bez wyborów, komentarze w tle, opisy w dzienniku.
## Stan trwały w Game.meta.v2.dm, teksty w data/story_v2.json → "demon" i "lines", liczby w v2_rules.json → "demon".
## Demon mówi tylko kwestie ze scen autorki; reszta to narracja (śmiech, gesty).

const SCENES := ["s1", "s2", "s3", "s4", "s5", "s6a", "s7"]
## Sceny, które odblokowują tematy (ulepszenia dawnych fragmentów)
const SCENE_TOPIC := {"s2": "przeszlosc", "s3": "ukochana", "s4": "powstanie", "s5": "demon"}
const OUTFITS := ["suit", "golf", "hawaii"]


func _rule(key: String, fb):
	var r = Data.v2.get("demon", {})
	if typeof(r) != TYPE_DICTIONARY:
		return fb
	return r.get(key, fb)


func _txt() -> Dictionary:
	var t = Data.story.get("demon", {})
	return t if typeof(t) == TYPE_DICTIONARY else {}


func st() -> Dictionary:
	var m: Dictionary = Game.meta
	if not m.has("v2") or typeof(m.v2) != TYPE_DICTIONARY:
		m.v2 = {}
	if not m.v2.has("dm") or typeof(m.v2.dm) != TYPE_DICTIONARY:
		m.v2.dm = {}
	var dm: Dictionary = m.v2.dm
	var defs := {
		"hp": hp_max(), "hpSeen": false, "scenes": {}, "meet": 0, "since": 0, "since5": 0,
		"s4Loop": -1, "s6Left": 0, "s6Now": false, "s6Said": {}, "s6T": 30.0, "s8Said": [], "laughs": 0,
		"saved": [], "outfits": {}, "nbT": 0.0,
	}
	# stary zapis miał 1000 życia: przelicza się raz na nową skalę
	if dm.has("hp") and int(dm.get("hpTop", 1000)) != int(hp_max()):
		dm.hp = float(dm.hp) * hp_max() / float(dm.get("hpTop", 1000))
	dm.hpTop = int(hp_max())
	for k in defs.keys():
		if not dm.has(k):
			dm[k] = defs[k]
	return dm


# ================================================================ życie

func hp() -> float:
	return float(st().hp)


func hp_max() -> float:
	return float(_rule("hpMax", 10000.0))


## Życie widać dopiero, gdy pojawi się gra w karty (talia oddanych ludzi przy daninie).
func hp_visible() -> bool:
	return bool(st().hpSeen)


func on_cards_seen() -> void:
	var dm := st()
	if not bool(dm.hpSeen):
		dm.hpSeen = true
		dm.hp = hp_max()


## Leczenie jedną sekundą energii: 1 minuta = 100 pkt, drzewko (v_dm_heal) zmniejsza to procentowo.
func heal_per_second() -> float:
	var cut := clampf(float(_rule("healCut", 0.1)) * Game.mu("v_dm_heal"), 0.0, 0.9)
	return float(_rule("hpPerMinute", 100.0)) / 60.0 * (1.0 - cut)


func _heal(n: float, over: bool) -> float:
	var dm := st()
	var before := float(dm.hp)
	var cap := float(_rule("hpOver", 10500.0)) if over else hp_max()
	if before >= cap:
		return 0.0
	dm.hp = minf(cap, before + n)
	return float(dm.hp) - before


## Wywoływane przy każdej zebranej sekundzie (Cond.add_energy).
func on_energy(n: int) -> void:
	if n <= 0 or not hp_visible():
		return
	_heal(heal_per_second() * n, false)


## Losowa karta z talii zjedzona (gdy demon składa się z powrotem po zerze życia).
func eat_card() -> Dictionary:
	if not hp_visible():
		return {}
	var deck: Array = Ext.deck()
	if deck.is_empty():
		return {}
	var c: Dictionary = Rng.pick(deck)
	deck.erase(c)
	var got := _heal(float(_rule("eatHeal", 200.0)), true)
	return {"name": String(c.get("name", "")), "heal": int(round(got))}


## Prompt 13: demon zjada jedną losową postać z tych, które właśnie dostał: leczy się albo dodaje sobie życia
## (życie widać dopiero w fazie 3). Zwraca {name, heal}; pusty, gdy nikogo nie dostał.
func eat_given(given: Array) -> Dictionary:
	if given.is_empty():
		return {}
	var p: Dictionary = Rng.pick(given)
	var got := _heal(float(_rule("eatHeal", 200.0)), true) if hp_visible() else 0.0
	return {"name": String(p.get("name", "")), "heal": int(round(got))}


## Oddani ludzie też go leczą (mocno).
func on_tribute(given: Array) -> int:
	if not hp_visible() or given.is_empty():
		return 0
	return int(round(_heal(float(_rule("paxHeal", 10.0)) * given.size(), true)))


## Karta zadaje obrażenia (najwyżej hitMax). Autorka, 1 stycznia: demona nigdy się nie zabija. Ma 10 000 życia, a gdy
## spadnie do 35% (hpLow), zjada ludzi i wraca do 9027 (hpBack). Liczby tak dobrane, żeby pierwszy raz było to ok. 4.–5.
## życia. Gra nie mówi, że nie da się go pokonać. low: ile pokazać na pasku, zanim się napełni.
func card_hit(dmg: float, value: float) -> Dictionary:
	if not hp_visible() or dmg <= 0.0:
		return {"hp": 0}
	var dm := st()
	var n := mini(int(_rule("hitMax", 2500)), int(round(dmg / maxf(1.0, value) * float(_rule("cardHp", 2800.0)))))
	var out := {"hp": n, "reform": false, "before": float(dm.hp)}
	dm.hp = float(dm.hp) - n
	if float(dm.hp) <= hp_max() * float(_rule("hpLow", 0.35)):
		out.reform = true
		out.low = float(dm.hp)
		out.eaten = []
		for i in int(_rule("reformEat", 3)):
			var e := eat_card()
			if e.is_empty():
				break
			out.eaten.append(e.name)
		dm.hp = float(_rule("hpBack", 9027.0))
	return out


# ================================================================ sceny

func seen(id: String) -> bool:
	return bool(st().scenes.get(id, false))


## Suma kupionych poziomów drzewka (bez ukrytych węzłów).
func tree_levels() -> int:
	var n := 0
	var up: Dictionary = Game.meta.get("upgrades", {})
	for u in Data.meta_upgrades:
		if bool(u.get("hidden", false)) or Prog.late(u):
			continue
		n += int(up.get(u.id, 0))
	return n


func _need(id: String) -> int:
	var s = _rule("scenes", {})
	return int(s.get(id, 999)) if typeof(s) == TYPE_DICTIONARY else 999


## Imię w dolnym pasku: „Demon losu”, a od sceny 3 „Unmei”.
func speaker() -> String:
	var n: Dictionary = _txt().get("names", {})
	return String(n.get("after", "Unmei")) if seen("s3") else String(n.get("before", "Demon losu"))


func player_name() -> String:
	return String(_txt().get("names", {}).get("player", "Ty"))


## Faza charakteru: 0 na początku (śmiech nieszczery), 1 po scenie 1 (emocje), 2 po scenie 7 (wspomnienia).
func phase() -> int:
	if seen("s7"):
		return 2
	return 1 if seen("s1") else 0


## Tylko dla testów: wymuszona faza (0 = liczona z przystanku).
var test_phase := 0


## Faza gry liczona w numerze przystanku w pętli (odpowiedź autorki na raport z Promptu 13):
## 1: 5. przystanek, kości mówią, ile trzeba oddać; 2: od 10. minigry z demonem (kolejne dochodzą później);
## 3: od 20. gra w karty, ale tylko gdy gracz ma już dziennik (życie demona, obrażenia, leczenie).
func game_phase() -> int:
	if test_phase > 0:
		return test_phase
	var ph = _rule("phases", {})
	if typeof(ph) != TYPE_DICTIONARY:
		ph = {}
	var stn := int(Game.run.station) if Game.run != null else 0
	if stn >= int(ph.get("cards", 20)) and Cond.journal_unlocked():
		return 3
	if stn >= int(ph.get("games", 10)):
		return 2
	return 1


## Minigry otwarte na tym przystanku (v2_rules.demon.games: od którego przystanku każda gra).
func games_open() -> Array:
	var g = _rule("games", {})
	if typeof(g) != TYPE_DICTIONARY:
		g = {}
	var stn := int(Game.run.station) if Game.run != null else 0
	var out := []
	for m in Minigames.list:
		if stn >= int(g.get(String(m.id), 999)):
			out.append(String(m.id))
	if out.is_empty():
		out.append("dice")
	return out


## Spotkanie z demonem (Game.enter_demon).
func on_meet(d: Dictionary) -> void:
	var dm := st()
	dm.meet = int(dm.meet) + 1
	# Prompt 13: za portalem po lewej za każdym razem inny krajobraz, losowo według frakcji
	var facs: Array = Data.x.get("factions", [])
	d.portal = String(Rng.pick(facs).id) if not facs.is_empty() else "ziemia"
	# Prompt 13: życie, obrażenia i leczenie demona pojawiają się razem z grą w karty (faza 3)
	if game_phase() >= 3:
		on_cards_seen()
	var w: Dictionary = _rule("outfits", {"golf": 0.12, "hawaii": 0.12})
	var o := "suit"
	var roll := Rng.next()
	if roll < float(w.get("golf", 0.12)):
		o = "golf"
	elif roll < float(w.get("golf", 0.12)) + float(w.get("hawaii", 0.12)):
		o = "hawaii"
	d.outfit = o
	dm.outfits[o] = true
	# Scena 8: po scenie 7 przy kolejnych spotkaniach jedno wspomnienie naraz (bez powtórek, dopóki są nowe)
	d.memory = ""
	# od połowy 9. części demon nie mówi (odpowiedź autorki), więc i nie wspomina
	if seen("s7") and not Cond.demon_absent():
		var groups: Array = _txt().get("s8", [])
		if not groups.is_empty():
			var said: Array = dm.s8Said
			var left := []
			for i in groups.size():
				if not said.has(i) and not said.has(float(i)):
					left.append(i)
			if left.is_empty():
				said.clear()
				for i in groups.size():
					left.append(i)
			var gi: int = int(Rng.pick(left))
			said.append(gi)
			d.memory = String(Rng.pick(groups[gi]))


## Koniec spotkania bez sceny: licznik spotkań „bez rozmowy” rośnie.
func on_leave(d: Dictionary) -> void:
	var dm := st()
	if String(d.get("sceneDone", "")) == "":
		dm.since = int(dm.since) + 1
		if seen("s5"):
			dm.since5 = int(dm.since5) + 1


## Czy w tym miejscu spotkania wypada scena. point: "after" (po transakcji), "roll" (przy rzucie kośćmi).
func scene_due(point: String) -> String:
	var r = Game.run
	if r == null or r.demon == null or String(r.demon.get("sceneDone", "")) != "" or Cond.life0():
		return ""
	var dm := st()
	var gap := int(_rule("gap", 3))
	var since := int(dm.since)
	var lv := tree_levels()
	# Rozmowy fabularne (od sceny 3) dopiero od 25. przystanku w pętli, po grze w karty
	var story := int(r.station) >= int(_rule("storyFrom", 25))
	# odpowiedź autorki: sceny rozłożone na życia (v2_rules.lives: s3, s4, s5, s6a, s7)
	if point == "after":
		if not seen("s1"):
			return "s1"
		if not seen("s2"):
			return "s2" if int(r.station) >= 10 and since >= gap else ""
		if not seen("s3"):
			return "s3" if story and Cond.life_ok("s3") and lv >= _need("s3") and since >= gap else ""
		if not seen("s4"):
			return "s4" if story and Cond.life_ok("s4") and lv >= _need("s4") and since >= gap else ""
		if not seen("s5"):
			return "s5" if story and Cond.life_ok("s5") and lv >= _need("s5") and since >= gap and int(Game.meta.loops) > int(dm.s4Loop) else ""
		if not seen("s6a"):
			return "s6a" if story and Cond.life_ok("s6a") and lv >= _need("s6a") and since >= gap and int(dm.s6Left) <= 0 and not bool(dm.s6Now) else ""
	elif point == "roll":
		if seen("s6a") and not seen("s7"):
			return "s7" if story and Cond.life_ok("s7") and lv >= _need("s7") and since >= gap and int(dm.since5) >= int(_rule("gap57", 6)) else ""
	return ""


func pages(id: String) -> Array:
	var s: Dictionary = _txt().get("scenes", {}).get(id, {})
	return s.get("pages", [])


## Koniec sceny: zapis, temat, autokliker po scenie 5, licznik spotkań od zera.
func finish(id: String) -> void:
	var dm := st()
	if seen(id):
		return
	dm.scenes[id] = true
	dm.since = 0
	# Prompt 20: scena z demonem to część fabularna (1 punkt)
	Cond.story_point(true)
	var r = Game.run
	if r != null and r.demon != null:
		r.demon.sceneDone = id
		r.favor = clampi(int(r.favor) + 1, -5, 5)
	if SCENE_TOPIC.has(id):
		learn(SCENE_TOPIC[id])
	match id:
		"s4":
			dm.s4Loop = int(Game.meta.loops)
		"s5":
			dm.since5 = 0
			dm.s6Left = int(_rule("s6Stops", 4))
			Bus.log_msg.emit(String(_txt().get("autoUnlock", "W drzewku ulepszeń można już kupić Autokliker.")), "good")
			Bus.v2_event.emit("unlock", {"what": "v_auto_scene"})
	Bus.v2_event.emit("demon_scene", {"id": id})
	if id == "s8":
		Cond.think("t40")


func learn(topic: String) -> void:
	if Game.known(topic):
		return
	Game.meta.knowledge[topic] = true
	for t in Data.story.topics:
		if t.id == topic:
			Bus.knowledge.emit(t)
	Game.calc()


## Kwestia narracyjna przy stole: wersja z emocjami po scenie 1, jeśli istnieje.
func line(key: String) -> String:
	var L: Dictionary = Data.story.get("lines", {})
	var k := key
	if phase() >= 1 and L.has(key + "1"):
		k = key + "1"
	var l = L.get(k)
	if typeof(l) == TYPE_ARRAY and not l.is_empty():
		return String(Rng.pick(l))
	if typeof(l) == TYPE_STRING:
		return l
	return ""


# ================================================================ komentarze w tle (inne przystanki)

## Jedna wypowiedź w dolnym pasku ekranu. save: czy można ją zapisać w notatniku.
func _say(text: String, kind: String, save: bool) -> void:
	if text == "" or Cond.demon_quiet():
		return
	var can := save and Cond.journal_unlocked()
	Bus.v2_event.emit("demon_say", {"who": speaker(), "text": text, "kind": kind, "save": can, "station": int(Game.run.station) if Game.run != null else 0})


func laugh_text() -> String:
	var l: Array = _txt().get("laugh", ["Ha, ha, ha."])
	return String(Rng.pick(l)) if not l.is_empty() else "Ha, ha, ha."


func _s6_line(kind: String) -> String:
	var l: Array = _txt().get("s6", {}).get(kind, [])
	return String(Rng.pick(l)) if not l.is_empty() else ""


## Przyjazd na przystanek bez demona.
func on_arrive(kind: String) -> void:
	var r = Game.run
	if r == null or kind == "demon":
		return
	var dm := st()
	if int(dm.meet) <= 0:
		return
	# Scena 6: cztery kolejne przystanki po scenie 5
	if int(dm.s6Left) > 0:
		dm.s6Left = int(dm.s6Left) - 1
		dm.s6Now = true
		dm.s6Said = {}
		dm.s6T = 20.0 + Rng.next() * 15.0
		var w: Array = _txt().get("watched", [])
		if not w.is_empty():
			Bus.log_msg.emit(String(Rng.pick(w)), "info")
		if kind == "safe" and Rng.chance(float(_rule("s6Clothes", 0.6))):
			_s6_say("clothes")
			return
	else:
		dm.s6Now = false
	if Rng.chance(float(_rule("bgLaugh", 0.18))):
		_say(laugh_text(), "laugh", true)


func _s6_say(kind: String) -> bool:
	var dm := st()
	if not bool(dm.s6Now) or bool(dm.s6Said.get(kind, false)):
		return false
	dm.s6Said[kind] = true
	_say(_s6_line(kind), "comment", true)
	return true


## Gracz używa notesu (otwiera dziennik, zaznacza coś, zapisuje): komentarz tylko w scenie 6.
func on_notebook() -> void:
	var dm := st()
	if not bool(dm.s6Now) or Game.run == null or Game.run.phase == "demon":
		return
	_s6_say("notebook")


## Co jakiś czas w podróży: nudna trasa albo rozmowa pasażerów o zwykłych sprawach i komentarz.
func tick(dt: float) -> void:
	var r = Game.run
	if r == null or r.over:
		return
	_absent_check()
	var dm := st()
	if not bool(dm.s6Now) or not (r.phase == "travel" or r.phase == "stop"):
		return
	dm.s6T = float(dm.s6T) - dt
	if float(dm.s6T) > 0.0:
		return
	dm.s6T = 30.0 + Rng.next() * 25.0
	if not bool(dm.s6Said.get("asked", false)) and small_talk():
		_s6_say("asked")
	elif not bool(dm.s6Said.get("boring", false)):
		_s6_say("boring")


## Zdarzenie dla symulacji i testów: chwila, od której demon jest nieobecny (raz na grę).
func _absent_check() -> void:
	var dm := st()
	if bool(dm.get("absentSeen", false)) or not Cond.demon_absent():
		return
	dm.absentSeen = true
	Bus.v2_event.emit("demon_absent", {})


## Dwoje pasażerów rozmawia o zwykłych sprawach (wpis w pasku zdarzeń). Zwraca true, gdy rozmowa się odbyła.
func small_talk() -> bool:
	var r = Game.run
	var here := []
	for p in r.passengers:
		if int(p.get("wagon", 0)) == Cond.wagon():
			here.append(p)
	if here.size() < 2:
		return false
	var two: Array = Rng.shuffle(here).slice(0, 2)
	var l: Array = _txt().get("smallTalk", [])
	if l.is_empty():
		return false
	var pair: Array = Rng.pick(l)
	Bus.log_msg.emit("%s: „%s”" % [String(two[0].name), String(pair[0])], "info")
	Bus.log_msg.emit("%s: „%s”" % [String(two[1].name), String(pair[1])], "info")
	return true


# ================================================================ notatnik i dziennik

## „Zapisz w notatniku”: śmiech demona albo jego komentarz. Trzy zapisane śmiechy to temat „Śmiech”.
func save_note(text: String, kind: String) -> bool:
	if text == "" or not Cond.journal_unlocked():
		return false
	var dm := st()
	for s in dm.saved:
		if String(s.get("text", "")) == text and String(s.get("kind", "")) == kind and int(s.get("station", -1)) == (int(Game.run.station) if Game.run != null else 0):
			return false
	# station: licznik (porównanie wyżej); stop: numer przystanku z rozkładu do wpisu w dzienniku
	var sn := int(Game.run.station) if Game.run != null else 0
	dm.saved.append({"text": text, "kind": kind, "station": sn, "stop": Data.stop_no(sn)})
	if kind == "laugh":
		dm.laughs = int(dm.laughs) + 1
		if int(dm.laughs) >= int(_rule("laughTopic", 3)):
			learn("dziecinstwo")
	on_notebook()
	Bus.v2_event.emit("demon_saved", {"kind": kind})
	return true


func saved() -> Array:
	return st().saved


## Opisy demona w dzienniku: pojawiają się, gdy gracz obserwuje ludzi (dziennik otwarty) i spotkał demona.
func observations() -> Array:
	var out := []
	if not Cond.journal_unlocked():
		return out
	var dm := st()
	if int(dm.meet) <= 0 and int(Game.meta.get("stats", {}).get("demonVisits", 0)) <= 0:
		return out
	# Prompt 16: obserwuje się go dopiero z dziennikiem, po dwa opisy na każde kolejne spotkanie
	var budget := (int(dm.meet) - int(dm.get("jMeet", 0))) * 2
	if budget <= 0:
		return out
	var ok := {
		"look": true, "eyes": true, "laugh": true, "g117": true,
		"suit": true,
		"golf": bool(dm.outfits.get("golf", false)), "hawaii": bool(dm.outfits.get("hawaii", false)),
		"s1": seen("s1"), "emotions": seen("s1") and int(dm.meet) >= 3, "s3": seen("s3"),
		"watch": seen("s5"), "s7": seen("s7"),
	}
	for o in _txt().get("obs", []):
		if bool(ok.get(String(o.id), false)) and out.size() < budget:
			out.append(String(o.text))
	return out


func t(key: String, fb: String = "") -> String:
	var v = _txt().get(key, fb)
	return String(v) if typeof(v) == TYPE_STRING else fb


func hp_text(key: String, fb: String) -> String:
	var h: Dictionary = _txt().get("hp", {})
	return String(h.get(key, fb))
