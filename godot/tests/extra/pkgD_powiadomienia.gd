extends RefCounted
## Pakiet D: powiadomienie o nowym wpisie w dzienniku (Prompt 16), kartki w „Fabule” bez podwójnych stron
## (i stare liczniki), numery przystanków z rozkładu zamiast licznika, dron tylko na postoju (autorka, 18 grudnia).

const HudScript = preload("res://scenes/ui/v2_hud.gd")
const S = preload("res://scenes/ui/v2_sections.gd")


func run(t) -> void:
	_journal_double(t)
	_journal_old_counts(t)
	_journal_hud(t)
	_stop_numbers(t)
	_drone_stop(t)


## Świeża gra od 1. życia (bez życia 0), pociąg już zawrócił i jedzie.
func _start(upgrades: Dictionary = {}) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	for k in upgrades.keys():
		Game.meta.upgrades[k] = upgrades[k]
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"


## Id pierwszych n kartek poprzednich konduktorów (kn_*) z danych.
func _cnote_ids(n: int) -> Array:
	var out := []
	for c in Cond._cnotes():
		if out.size() < n:
			out.append(String(c.id))
	return out


func _fresh_cat(id: String) -> bool:
	for c in Cond.journal_cats():
		if String(c.id) == id:
			return bool(c.fresh)
	return false


func _texts(n: Node) -> Array:
	var out := []
	if n is Label or n is Button:
		out.append(String(n.text))
	for c in n.get_children():
		out.append_array(_texts(c))
	return out


func _find_btn(n: Node, txt: String) -> Button:
	if n is Button and String(n.text) == txt:
		return n
	for c in n.get_children():
		var b := _find_btn(c, txt)
		if b != null:
			return b
	return null


## Każda kartka kn_* jest w „Fabule” raz (dawniej dwa razy: notes() i druga pętla po kartkach).
func _journal_double(t) -> void:
	_start()
	Game.meta.v2.journalOpen = true
	var ids := _cnote_ids(3)
	t.ok(ids.size() == 3, "Pakiet D: są kartki konduktorów do testu")
	for id in ids:
		Game.meta.v2.found[id] = true
	var story: Array = Cond.journal_story()
	var bad := []
	for id in ids:
		var d: Dictionary = Cond._cnote(String(id), "wagon")
		var n := 0
		for pg in story:
			if String(pg.title) == String(d.title) and String(pg.text) == String(d.text):
				n += 1
		if n != 1:
			bad.append("%s×%d" % [id, n])
	t.ok(bad.is_empty(), "Dziennik, Fabuła: każda kartka raz %s" % str(bad))
	t.ok(story.size() == 1 + Cond.notes().size() and int(Cond.journal_counts().fabula) == story.size(), "Dziennik, Fabuła: pierwsza strona i kartki bez podwójnych (%d stron)" % story.size())


## Stary zapis: liczniki przeczytanych stron i powiadomień liczyły kartki dwa razy. Po wczytaniu są raz
## przycięte, więc nowa strona dalej dostaje „•” i powiadomienie.
func _journal_old_counts(t) -> void:
	_start()
	var m: Dictionary = Game.meta.v2
	t.ok(bool(m.get("jFabFix", false)), "Nowa gra: znacznik poprawki liczników od razu (bez przycinania)")
	m.journalOpen = true
	var ids := _cnote_ids(3)
	m.found[ids[0]] = true
	m.found[ids[1]] = true
	var now := int(Cond.journal_counts().fabula)
	# zapis sprzed poprawki: obie kartki liczone dwa razy, wszystko przeczytane, bez znacznika
	var old: Dictionary = Cond.journal_counts().duplicate()
	old.fabula = now + 2
	m.erase("jFabFix")
	m.jSeen = old.duplicate()
	m.jCount = old
	Cond._ensure_meta()
	t.ok(int(m.jSeen.fabula) == now and int(m.jCount.fabula) == now and bool(m.get("jFabFix", false)), "Stary zapis: liczniki Fabuły przycięte do nowej liczby stron (%d)" % now)
	t.ok(not _fresh_cat("fabula") and not Cond.journal_has_new(), "Stary zapis: przeczytana Fabuła bez „•”")
	Cond._ensure_meta()
	t.ok(int(m.jSeen.fabula) == now and int(m.jCount.fabula) == now, "Stary zapis: poprawka tylko raz")
	var got := []
	var cb := func(kind, info):
		if kind == "journal_new":
			got.append(info)
	Bus.v2_event.connect(cb)
	Cond.journal_counts_sync()
	var quiet := got.is_empty()
	m.found[ids[2]] = true
	Cond.journal_counts_sync()
	var after_new := got.duplicate()
	# ciche liczenie (podniesienie dziennika) nie daje powiadomienia
	m.jCount.fabula = 0
	Cond.journal_counts_sync(true)
	Bus.v2_event.disconnect(cb)
	var cat := String(Data.story.get("journal", {}).get("cats", {}).get("fabula", ""))
	t.ok(quiet and got.size() == after_new.size(), "Dziennik: bez nowego wpisu i przy cichym liczeniu nie ma powiadomienia")
	t.ok(_fresh_cat("fabula") and Cond.journal_has_new(), "Stary zapis: nowa kartka dostaje „•”")
	t.ok(after_new.size() == 1 and String(after_new[0].get("id", "")) == "fabula" and String(after_new[0].get("cat", "")) == cat and cat != "", "Stary zapis: nowa kartka dostaje powiadomienie (%s)" % str(after_new))
	# zapis sprzed poprawki z nieprzeczytaną kartką: „•” zostaje
	_start()
	m = Game.meta.v2
	m.journalOpen = true
	m.found[ids[0]] = true
	m.found[ids[1]] = true
	now = int(Cond.journal_counts().fabula)
	m.erase("jFabFix")
	m.jSeen = {"fabula": 3}   # przeczytane, gdy była jedna kartka (dawniej 1 + 2×1)
	Cond._ensure_meta()
	t.ok(int(m.jSeen.fabula) < now and _fresh_cat("fabula"), "Stary zapis: nieprzeczytana kartka dalej ma „•”")


## Napis „Dziennik: nowy wpis (…)” przy ikonie dziennika: kilka sekund, nie przy stole demona ani w trakcie
## sceny (czeka i pokazuje się po zamknięciu), bez kategorii już przeczytanej.
func _journal_hud(t) -> void:
	_start()
	Game.meta.v2.journalOpen = true
	Game.meta.v2.found[String(_cnote_ids(1)[0])] = true
	var tpl := String(Data.story.get("journal", {}).get("new", ""))
	var cat := String(Data.story.get("journal", {}).get("cats", {}).get("fabula", ""))
	var hud = HudScript.new(null)
	hud._build_book()
	hud._book.visible = true
	hud._on_v2("journal_new", {"cat": cat, "id": "fabula"})
	hud._jnew_tick(0.1)
	t.ok(tpl != "" and hud._jnew.visible and String(hud._jnew.text) == tpl.replace("{cat}", cat), "Napis o nowym wpisie: tekst autorki z nazwą kategorii (%s)" % String(hud._jnew.text))
	t.ok(hud._jnew.get_parent() == hud._book, "Napis o nowym wpisie stoi przy ikonie dziennika")
	Game.run.phase = "demon"
	hud._jnew_tick(0.1)
	t.ok(not hud._jnew.visible, "Napis o nowym wpisie: nie przy stole demona")
	Game.run.phase = "travel"
	hud._jnew_tick(0.1)
	t.ok(hud._jnew.visible, "Napis o nowym wpisie: wraca po stole demona")
	hud._jnew_tick(HudScript.JNEW_SEC + 1.0)
	hud._jnew_tick(0.1)
	t.ok(not hud._jnew.visible, "Napis o nowym wpisie znika po kilku sekundach")
	hud._on_v2("journal_new", {"cat": cat, "id": "fabula"})
	Cond.journal_seen("fabula")
	hud._jnew_tick(0.1)
	t.ok(not hud._jnew.visible, "Napis o nowym wpisie: kategoria przeczytana, zanim się pokazał, bez napisu")
	hud.free()


## Numer przystanku z rozkładu (trasa 2–17 i z powrotem) zamiast licznika przejechanych przystanków.
func _stop_numbers(t) -> void:
	_start({"v_drone": 1})
	var r = Game.run
	t.ok(Data.stop_no(37, 0) == 7 and Data.stop_no(37, 10) == 17 and Data.stop_no(37, 11) == 16, "Rozkład: licznik 37 to przystanek 7 (przesunięcie 10: 17, 11: 16)")
	r.stopOff = 11
	t.ok(Data.stop_no(37) == 16 and Data.stop_no(37, -1) == 16, "Rozkład: bez przesunięcia w wywołaniu liczy bieżąca pętla")
	r.stopOff = 0
	t.ok(Save.stop_of({"station": 37.0, "stopOff": 11.0}) == 16 and Save.stop_of({"station": 37.0}) == 7 and Save.stop_of(null) == 0, "Zapisy: numer przystanku z rozkładu (stary zapis bez przesunięcia: jak w grze)")
	# zapisane zdanie demona pamięta numer przystanku
	Game.meta.v2.journalOpen = true
	r.station = 37
	t.ok(Demon.save_note("test", "comment") and int(Demon.saved().back().get("stop", 0)) == 7 and int(Demon.saved().back().get("station", 0)) == 37, "Zapisane zdanie demona: przystanek 7, nie licznik 37")
	# raport drona: numery z rozkładu
	r.station = 40
	r.phase = "stop"
	Cond._drone_compute()
	var node: Control = S.drone()
	var want := "Przystanek %d · " % Data.stop_no(41)
	var tx := _texts(node)
	t.ok(tx.any(func(s): return String(s).begins_with(want)) and not tx.any(func(s): return String(s).begins_with("Przystanek 41 ")), "Raport drona: %s, nie licznik 41" % want)
	node.free()
	r.station = 42
	node = S.drone()
	tx = _texts(node)
	t.ok(tx.any(func(s): return String(s).contains("przystanku %d." % Data.stop_no(40))), "Raport drona sprzed kilku przystanków: numer z rozkładu (%d)" % Data.stop_no(40))
	node.free()


## Dron tylko na postoju: bez startu w czasie jazdy, na czarnym przystanku i przy demonie; nie startuje sam.
func _drone_stop(t) -> void:
	_start({"v_drone": 1})
	var r = Game.run
	var v = Cond._v()
	v.drone.cd = 0.0
	v.drone.anim = 0.0
	var off := []
	for ph in ["travel", "black", "demon", "tunnel"]:
		r.phase = ph
		if Cond.drone_ready() or Cond.drone_launch():
			off.append(ph)
	t.ok(off.is_empty(), "Dron: nie startuje poza postojem %s" % str(off))
	r.phase = "travel"
	var node: Control = S.drone()
	var btn := _find_btn(node, "Wyślij drona")
	t.ok(btn != null and btn.disabled and not _texts(node).any(func(s): return String(s).contains("Możesz go wysłać")), "Warsztat, Dron: w czasie jazdy przycisk nieaktywny")
	node.free()
	r.phase = "stop"
	node = S.drone()
	btn = _find_btn(node, "Wyślij drona")
	t.ok(Cond.drone_ready() and btn != null and not btn.disabled, "Warsztat, Dron: na postoju przycisk aktywny")
	node.free()
	Game.depart()
	t.ok(String(r.phase) == "travel" and float(v.drone.anim) <= 0.0 and (Cond.drone_scan().get("stations", []) as Array).is_empty(), "Dron: nie startuje sam przy odjeździe")
	r.station = 5
	Game.arrive()
	t.ok(String(r.phase) == "stop" and float(v.drone.anim) <= 0.0 and Cond.drone_ready(), "Dron: na postoju czeka na gracza")
	t.ok(Cond.drone_launch() and bool(Cond.drone_scan().get("busy", false)), "Dron: gracz wysyła go na postoju")
