extends RefCounted
## Pakiet D (autorka, 25 grudnia): po odkryciu maszyny nie ma napisu „Brawo, odkryłeś…” ani banera „Osiągnięcie”
## (maszyna dalej trafia do dziennika, „Maszyny”); omeny bez tłoku i pustych ławek (zostaje 5), a stary zapis
## z jednym z tych omenów wczytuje się bez błędu i bez działania omenu.

const HudScript = preload("res://scenes/ui/v2_hud.gd")
## omeny, które zostają (autorka, 25 grudnia); losowania sprawdzamy względem tej listy, nie względem Data.omens
const OMENS5 := ["mgla", "zima", "pospiech", "cisza", "peknienie"]


## Udaje główną scenę: zapisuje banery, tosty i wypowiedzi, które HUD chciałby pokazać.
class FakeUi extends Node:
	var calls: Array = []

	func banner(title: String, sub: String) -> void:
		calls.append("banner: %s | %s" % [title, sub])

	func toast(text: String) -> void:
		calls.append("toast: " + text)

	func show_speech(info: Dictionary) -> void:
		calls.append("speech: " + str(info.get("text", "")))


func run(t) -> void:
	var keep_meta = Game.meta
	var keep_run = Game.run
	var keep_death = Game.death
	_machine_quiet(t)
	_omens(t)
	_old_save(t)
	Game.meta = keep_meta
	Game.run = keep_run
	Game.death = keep_death


## Świeża gra od 1. życia (bez życia 0), pociąg już zawrócił i jedzie.
func _start() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"


func _fresh_cat(id: String) -> bool:
	for c in Cond.journal_cats():
		if String(c.id) == id:
			return bool(c.fresh)
	return false


## Odkrycie maszyny: bez komunikatu, banera, tostu i dźwięku; maszyna jest w dzienniku i w Warsztacie,
## a o nowym wpisie mówi tylko zwykły napis przy ikonie dziennika.
func _machine_quiet(t) -> void:
	_start()
	var r = Game.run
	Game.meta.v2.journalOpen = true
	Game.meta.v2.mKnown = {}
	r.station = 7
	r.v2.erase("mFoundAt")
	r.v2.erase("mFoundS")
	Cond.allies().clear()
	t._ally_with("kowal")
	Cond.journal_counts_sync(true)
	t.ok(not Cond.machine_known("piec") and not _fresh_cat("maszyny"), "Pakiet D: przed odkryciem pieca nie ma go w dzienniku")
	var evs: Array = []
	var logs: Array = []
	var sounds: Array = []
	var cb_ev := func(kind, info): evs.append([String(kind), info])
	var cb_log := func(text, _k): logs.append(String(text))
	var cb_sfx := func(id): sounds.append(String(id))
	Bus.v2_event.connect(cb_ev)
	Bus.log_msg.connect(cb_log)
	Bus.sfx.connect(cb_sfx)
	var found: bool = Cond.machine_discover()
	var mf: Array = evs.filter(func(e): return String(e[0]) == "machine_found")
	var logs_found: Array = logs.duplicate()
	var sounds_found: Array = sounds.duplicate()
	Cond.journal_counts_sync()
	Bus.v2_event.disconnect(cb_ev)
	Bus.log_msg.disconnect(cb_log)
	Bus.sfx.disconnect(cb_sfx)
	t.ok(found and Cond.machine_known("piec"), "Pakiet D: sojusznik kowal, piec odkryty")
	t.ok(mf.size() == 1 and String((mf[0][1] as Dictionary).get("id", "")) == "piec" and not (mf[0][1] as Dictionary).has("text"),
		"Odkrycie maszyny: zdarzenie bez napisu (autorka, 25 grudnia) %s" % str(mf))
	t.ok(logs_found.is_empty() and not sounds_found.has("good"), "Odkrycie maszyny: bez komunikatu „Brawo, odkryłeś…” i bez dźwięku %s" % str(logs_found))
	# HUD: ani baner „Osiągnięcie”, ani tost (dawniej poza drzewem sceny był tost z tym samym zdaniem)
	var ui := FakeUi.new()
	var hud = HudScript.new(ui)
	for e in mf:
		hud._on_v2(String(e[0]), e[1])
	t.ok(ui.calls.is_empty(), "Odkrycie maszyny: bez banera „Osiągnięcie” i bez tostu %s" % str(ui.calls))
	# maszyna zostaje: dziennik „Maszyny”, Warsztat
	var jm: Array = Cond.journal_machines().filter(func(e): return String(e.id) == "m_piec")
	t.ok(jm.size() == 1 and String(jm[0].name) == Cond.machine_name("piec"), "Odkrycie maszyny: piec w dzienniku („Maszyny”)")
	t.ok(Cond.machines_list().any(func(m): return String(m.id) == "piec"), "Odkrycie maszyny: piec do zbudowania w Warsztacie")
	t.ok(_fresh_cat("maszyny") and Cond.journal_has_new(), "Odkrycie maszyny: „•” przy nowym wpisie w dzienniku")
	# zwykły napis przy ikonie dziennika („Dziennik: nowy wpis (Maszyny).”)
	var jn: Array = evs.filter(func(e): return String(e[0]) == "journal_new" and String((e[1] as Dictionary).get("id", "")) == "maszyny")
	var tpl := String(Data.story.get("journal", {}).get("new", ""))
	var cat := String(Data.story.get("journal", {}).get("cats", {}).get("maszyny", ""))
	hud._build_book()
	hud._book.visible = true
	for e in jn:
		hud._on_v2(String(e[0]), e[1])
	hud._jnew_tick(0.1)
	t.ok(jn.size() == 1 and tpl != "" and cat != "" and hud._jnew.visible and String(hud._jnew.text) == tpl.replace("{cat}", cat),
		"Odkrycie maszyny: tylko napis o nowym wpisie przy dzienniku (%s)" % (String(hud._jnew.text) if hud._jnew != null else "-"))
	t.ok(ui.calls.is_empty(), "Odkrycie maszyny: napis przy dzienniku bez banera i tostu %s" % str(ui.calls))
	hud.free()
	ui.free()
	# pole z nazwą do napisu (achv) nie jest już potrzebne
	var with_achv: Array = Cond.machine_defs().filter(func(d): return (d as Dictionary).has("achv"))
	t.ok(with_achv.is_empty(), "Maszyny: bez pola achv (nazwy do napisu) %s" % str(with_achv.map(func(d): return String(d.id))))


## Omeny: 5 (mgła, szron, pośpiech, cisza, pęknięcie), bez tłoku i pustych ławek; nowe życie i nowa podróż
## losują tylko z tych pięciu.
func _omens(t) -> void:
	var ids: Array = []
	for o in Data.omens:
		ids.append(String(o.id))
	t.ok(ids.size() == 5 and not ids.has("tlok") and not ids.has("puste_lawki"), "Omeny: 5, bez tłoku i pustych ławek (autorka, 25 grudnia) %s" % str(ids))
	t.ok(OMENS5.all(func(x): return ids.has(x)), "Omeny: zostają mgła, szron, pośpiech, cisza i pęknięcie")
	var bad: Array = []
	for i in 12:
		_start()
		if not OMENS5.has(String(Game.run.omenId)):
			bad.append(String(Game.run.omenId))
		Game.enter_tunnel()
		if not OMENS5.has(String(Game.run.omenId)):
			bad.append(String(Game.run.omenId))
	t.ok(bad.is_empty(), "Omeny: nowe życie i nowa podróż losują tylko z pięciu %s" % str(bad))


## Stary zapis z omenem tłoku albo pustych ławek: wczytuje się (jak Save.load_slot, bez dysku), omen nie działa
## i nie ma znaku na szybach; gra toczy się dalej, a następna podróż losuje jeden z pięciu omenów.
func _old_save(t) -> void:
	for oid in ["tlok", "puste_lawki"]:
		_start()
		Game.run.omenId = "mgla"
		var ctrl: bool = not Cond.life0() and Game.om("vanish") == 1.0
		Game.run.omenId = oid
		var data = Save._normalize(JSON.parse_string(Save.serialize()), "")
		var blank: Dictionary = Game.new_meta()
		for k in data.meta.keys():
			blank[k] = data.meta[k]
		Game.meta = blank
		Game.run = data.get("run")
		Game.death = null
		Game.resume()
		t.ok(ctrl and Game.run != null and String(Game.run.omenId) == oid, "Stary zapis z omenem %s: wczytany" % oid)
		t.ok(Game.om("board") == 0.0 and Game.om("vanish") == 0.0 and Game.om("loot", 1.0) == 1.0,
			"Stary zapis z omenem %s: omen nie działa (board %s, vanish %s, loot %s)" % [oid, Game.om("board"), Game.om("vanish"), Game.om("loot", 1.0)])
		t.ok(String(Game.omen().get("id", "")) == "" and String(Game.view().get("omen", "?")) == "", "Stary zapis z omenem %s: bez znaku na szybach" % oid)
		t._tick(2.0)
		var safe := -1
		for k in range(int(Game.run.station), int(Game.run.station) + 40):
			if safe < 0 and Game.kind_of(Data.station_at(k + 1)) == "safe" and not Cond.long_stop_at(k + 1):
				safe = k
		Game.run.station = safe
		Game.run.phase = "travel"
		Game.arrive()
		t.ok(safe >= 0 and String(Game.run.phase) == "stop", "Stary zapis z omenem %s: przystanek z wsiadaniem działa" % oid)
		Game.enter_tunnel()
		t.ok(OMENS5.has(String(Game.run.omenId)), "Stary zapis z omenem %s: następna podróż losuje jeden z pięciu (%s)" % [oid, String(Game.run.omenId)])
