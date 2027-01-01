extends RefCounted
## Pakiet A (Prompt 31: nic przed swoim etapem): „Oskarż” dopiero w życiu zdrajców, drzewko według etapów,
## talia i Atlas dopiero od fazy kart, złapany zdrajca bez wiedzy z przesłuchań, objawy i dziennik bez tunelu.

const PanelsScript = preload("res://scenes/ui/panels.gd")
const OverlaysScript = preload("res://scenes/ui/overlays.gd")

## Te węzły czekają na swój etap (po 1. życiu ich nie widać).
const STAGED := ["v_traitors", "x_prison", "x_lock", "v_traveler", "v_cards_dmg", "v_cards_hand", "v_d9", "v_dm_heal",
	"v_auto", "v_auto_rate", "v_auto_window", "a_pet", "a_gear", "a_tribute"]


## Zastępczy main dla nakładek (show_caught potrzebuje tylko tych metod).
class FakeUi:
	extends RefCounted
	var shown: Control = null

	func get_viewport_rect() -> Rect2:
		return Rect2(0, 0, 1280, 720)

	func show_overlay(c: Control) -> void:
		if shown != null:
			shown.free()
		shown = c

	func hide_overlay() -> void:
		pass

	func refresh_panel(_force: bool = false) -> void:
		pass


func _start(loops: int) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.loops = loops
	Game.start_run({"pet": "dog"})
	Ext.ensure()


func _ids() -> Array:
	return Prog.nodes().map(func(u): return String(u.id))


func _branch_ids() -> Array:
	return Prog.branches().map(func(b): return String(b.id))


## Wszystkie teksty (Label i Button) w drzewie węzłów.
func _texts(n: Node, out: Array) -> Array:
	if n is Label or n is Button:
		out.append(String(n.text))
	for ch in n.get_children():
		_texts(ch, out)
	return out


func run(t) -> void:
	var keep_phase := int(Demon.test_phase)
	Demon.test_phase = 0
	_accuse(t)
	_tree(t)
	_cards(t)
	_caught(t)
	_interrog(t)
	_tunnel(t)
	Demon.test_phase = keep_phase


# ---------------------------------------------------------------- 1. „Oskarż”

func _accuse(t) -> void:
	_start(1)
	var r = Game.run
	var p: Dictionary = {}
	for q in r.passengers:
		if not bool(q.get("bear", false)) and not bool(q.get("scientist", false)):
			p = q
			break
	t.ok(not p.is_empty(), "Pakiet A: jest zwykły pasażer do oskarżenia")
	if p.is_empty():
		return
	var pn = PanelsScript.new(null)
	var has_accuse := func() -> bool:
		var c: Control = pn._pax_entry({"pid": int(p.id), "present": true, "name": String(p.name), "text": ""})
		var found: bool = _texts(c, []).has("Oskarż")
		c.free()
		return found
	t.ok(not has_accuse.call(), "Pakiet A: w 2. życiu przy pasażerze nie ma „Oskarż” (zdrajcy są od 3. życia)")
	p.traitor = true
	t.ok(not Ext.accuse(p.id) and r.passengers.has(p) and Ext.caught().is_empty(),
		"Pakiet A: przed życiem zdrajców oskarżenie nic nie robi")
	Game.meta.loops = 2
	t.ok(has_accuse.call(), "Pakiet A: w 3. życiu „Oskarż” jest")
	t.ok(Ext.accuse(p.id) and not r.passengers.has(p) and Ext.caught().size() == 1, "Pakiet A: w życiu zdrajców złapany zdrajca")


# ---------------------------------------------------------------- 2. drzewko według etapów

func _tree(t) -> void:
	_start(1)
	Game.meta.echoes = 9999
	var ids := _ids()
	var early := []
	for id in STAGED:
		if ids.has(id) or Prog.can_buy(id).ok:
			early.append(id)
	t.ok(early.is_empty(), "Pakiet A: po 1. życiu w drzewku nie ma węzłów z późniejszych etapów (ani do kupienia) " + str(early))
	t.ok(not _branch_ids().has("automaty") and _branch_ids().has("kasownik"), "Pakiet A: bez gałęzi „Autokliker” przed jej etapem")
	t.ok(not Prog.unlocked("v_traitors"), "Pakiet A: ukrytego węzła nie da się odblokować")
	# każdy etap z pola "life" jest w tabeli żyć albo to faza kart
	var bad := []
	for u in Data.meta_upgrades:
		var k := String(u.get("life", ""))
		if k != "" and k != "cards" and not Data.v2.get("lives", {}).has(k):
			bad.append(String(u.id))
	t.ok(bad.is_empty(), "Pakiet A: etapy węzłów są w v2_rules.lives " + str(bad))
	t.ok(not String(Prog.node("v_traitors").get("desc", "")).contains("szybciej ich widać"), "Pakiet A: „Czujny wagon” nie obiecuje, że zdrajców szybciej widać")

	# ekran śmierci po 2. życiu: Game.die już zwiększył meta.loops, Cond.life_ok mówi o następnym życiu, ale etapu jeszcze nie było
	Game.die("tribute")
	t.ok(int(Game.meta.loops) == 2 and Cond.life_ok("traitors") and not _ids().has("v_traitors"), "Pakiet A: po 2. życiu (przed życiem zdrajców) bez „Czujnego wagonu”")
	# ekran śmierci po 3. życiu: etap zdrajców i podróżnika już był
	Game.meta.loops = 3
	ids = _ids()
	t.ok(ids.has("v_traitors") and ids.has("x_prison") and ids.has("x_lock") and ids.has("v_traveler") and Prog.can_buy("v_traitors").ok,
		"Pakiet A: po 3. życiu zdrajcy, więzienie, kłódka i podróżnik w drzewku")
	t.ok(not ids.has("v_cards_dmg") and not ids.has("v_auto"), "Pakiet A: karty i autokliker dalej czekają")

	# kupiony węzeł zostaje widoczny (stare zapisy)
	_start(1)
	Game.meta.upgrades["v_traveler"] = 1
	Game.meta.upgrades["v_auto"] = 1
	ids = _ids()
	t.ok(ids.has("v_traveler") and ids.has("v_auto") and ids.has("v_auto_rate") and _branch_ids().has("automaty"), "Pakiet A: kupiony węzeł widać zawsze (z jego dalszymi węzłami)")

	# faza kart: talia niepusta albo zapisane spotkanie z demonem w fazie kart
	_start(1)
	Ext.deck().append({"cid": 999, "name": "x", "look": {}, "age": 30, "home": "", "faction": "", "poison": 0})
	ids = _ids()
	t.ok(ids.has("v_cards_dmg") and ids.has("v_cards_hand") and ids.has("v_d9") and ids.has("v_dm_heal"), "Pakiet A: z talią węzły kart w drzewku")
	Ext.deck().clear()
	t.ok(not _ids().has("v_cards_dmg"), "Pakiet A: bez talii i bez fazy kart węzłów kart nie ma")
	Demon.test_phase = 3
	Game.run.station = 22
	Demon.on_meet({})
	Demon.test_phase = 0
	Game.run.station = 3
	t.ok(Demon.hp_visible() and _ids().has("v_cards_dmg"), "Pakiet A: po spotkaniu z demonem w fazie kart węzły kart zostają (trwale)")

	# autokliker po 5. rozmowie z demonem (razem z węzłami, które go wymagają)
	_start(1)
	Demon.st().scenes["s5"] = true
	ids = _ids()
	t.ok(ids.has("v_auto") and ids.has("v_auto_rate") and ids.has("v_auto_window") and _branch_ids().has("automaty"), "Pakiet A: autokliker po 5. rozmowie z demonem")

	# Warsztat: więzienie dopiero, gdy jego węzeł widać w drzewku
	_start(1)
	t.ok(not Cond.part_visible("wiezienie"), "Pakiet A: bez etapu zdrajców więzienia nie ma w Warsztacie")
	Game.meta.loops = 3
	t.ok(Cond.part_visible("wiezienie"), "Pakiet A: po 3. życiu więzienie w Warsztacie")

	# po wszystkich etapach widać całe drzewko (etap niczego nie chowa na zawsze)
	Demon.st().hpSeen = true
	Demon.st().scenes["s5"] = true
	ids = _ids()
	var missing := []
	for u in Data.meta_upgrades:
		if not bool(u.get("hidden", false)) and not Prog.late(u) and Prog.sci_ok(u) and not ids.has(String(u.id)):
			missing.append(String(u.id))
	t.ok(missing.is_empty() and _branch_ids().size() == Data.tree.get("branches", []).size(), "Pakiet A: po wszystkich etapach widać całe drzewko " + str(missing))


# ---------------------------------------------------------------- 3. talia i Atlas

func _cards(t) -> void:
	_start(1)
	Game.run.x.invOpen = true
	Game.run.station = 3
	var pn = PanelsScript.new(null)
	var keys := func() -> Array:
		return pn._inv().map(func(s): return String(s.get("key", "")))
	var k: Array = keys.call()
	t.ok(not k.has("deck") and not k.has("atlas") and not k.has("inv_deck_t") and not k.has("inv_atlas_t"), "Pakiet A: przed fazą kart w ekwipunku nie ma talii ani Atlasu")
	Demon.test_phase = 3
	k = keys.call()
	t.ok(k.has("deck") and not k.has("atlas"), "Pakiet A: w fazie kart talia jest; Atlas dopiero, gdy gracz pozna pierwszą frakcję")
	var pls: Array = Data.x.c.get("places", [])
	Game.meta.x.places[pls[0].id] = true
	t.ok(keys.call().has("atlas") and pn._atlas_facs().size() == 1, "Pakiet A: Atlas z jedną poznaną frakcją")
	Demon.test_phase = 0
	Demon.st().hpSeen = true
	t.ok(keys.call().has("deck"), "Pakiet A: po fazie kart (zapisane) talia zostaje")
	Demon.st().hpSeen = false
	Ext.deck().append({"cid": 998, "name": "x", "look": {}, "age": 30, "home": "", "faction": "", "poison": 0})
	t.ok(keys.call().has("deck"), "Pakiet A: z niepustą talią talia jest")
	var c: Control = pn._deck_ticket([])
	var tx: Array = _texts(c, [])
	c.free()
	var old_line := false
	for s in tx:
		if String(s).contains("staje się kartą"):
			old_line = true
	t.ok(not old_line and tx.has("Talia jest pusta."), "Pakiet A: bez zdania o tym, że oddany pasażer staje się kartą")


# ---------------------------------------------------------------- 4. złapany zdrajca

func _caught(t) -> void:
	_start(2)
	var r = Game.run
	Ext.caught().append({"id": 9902, "name": "x", "look": {}, "from": "passenger", "asked": -1})
	var ui := FakeUi.new()
	var ov = OverlaysScript.new(ui)
	ov.show_caught()
	t.ok(ui.shown != null, "Pakiet A: okno złapanego zdrajcy")
	if ui.shown == null:
		return
	var all := " ".join(_texts(ui.shown, []))
	t.ok(not all.contains("nie jest pasażerem") and not all.contains("spotkał demona"), "Pakiet A: okno zdrajcy nie mówi, kim są zdrajcy")
	t.ok(all.contains("Zwiąż") and not all.contains("Zamknij w więzieniu"), "Pakiet A: w 3. życiu okno zdrajcy nie odsyła do Więzienia, którego jeszcze nie ma w drzewku")
	ui.shown.free()
	ui.shown = null
	Game.meta.loops = 3
	ov.show_caught()
	all = " ".join(_texts(ui.shown, [])) if ui.shown != null else ""
	t.ok(all.contains("Zamknij w więzieniu") and all.contains("Najpierw odblokuj"), "Pakiet A: po 3. życiu (Więzienie już w drzewku) okno zdrajcy je podpowiada")
	if ui.shown != null:
		ui.shown.free()
		ui.shown = null
	Game.meta.loops = 2
	Game.meta.upgrades["x_prison"] = 1
	r.train["wiezienie"] = {"level": 1, "broken": false}
	ov.show_caught()
	all = " ".join(_texts(ui.shown, [])) if ui.shown != null else ""
	t.ok(all.contains("Wolne miejsca") and not all.contains("Przesłuchania"), "Pakiet A: więzienie: tylko miejsca i koszt, bez obietnicy przesłuchań")
	if ui.shown != null:
		ui.shown.free()
		ui.shown = null
	var wz := Data.find_by_id(Data.train_parts, "wiezienie")
	t.ok(not String(wz.get("desc", "")).contains("Przesłuchania"), "Pakiet A: opis więzienia bez przesłuchań")
	var pr: Control = PanelsScript.new(null)._prisoner_row({"id": 9903, "name": "x"})
	var ptx := " ".join(_texts(pr, []))
	pr.free()
	t.ok(ptx.contains("Przesłuchanie raz na przystanek") and not ptx.contains("Przesłuchaj") and not ptx.contains("kim są zdrajcy"), "Pakiet A: więzień w więzieniu bez obietnicy, że przesłuchania odsłonią, kim są zdrajcy")
	Ext.caught().clear()


# ---------------------------------------------------------------- 4. przesłuchania

func _interrog(t) -> void:
	_start(2)
	var r = Game.run
	r.x.prison = [{"id": 9911, "name": "x", "look": {}, "from": "", "asked": -1}]
	Game.meta.x.asked = 0
	var lines: Array = Ext._lines(["traitor", "interrogate"])
	t.ok(lines.size() > 2, "Pakiet A: kwestie z przesłuchań są")
	if lines.size() <= 2:
		return
	r.station = 3
	var a := Ext.interrogate(9911)
	r.station = 4
	var b := Ext.interrogate(9911)
	t.ok(String(a.get("text", "")).begins_with(String(lines[0])) and String(b.get("text", "")).begins_with(String(lines[0])) and int(Game.meta.x.asked) == 0,
		"Pakiet A: przed życiem przesłuchań zdrajca mówi tylko kwestię 0")
	Game.meta.loops = int(Data.v2.lives.interrog) - 1
	r.station = 5
	var c := Ext.interrogate(9911)
	r.station = 6
	var d := Ext.interrogate(9911)
	t.ok(String(c.get("text", "")).begins_with(String(lines[0])) and String(d.get("text", "")).begins_with(String(lines[1])),
		"Pakiet A: w życiu przesłuchań kwestie idą po kolei od początku")


# ---------------------------------------------------------------- 5–6. tunel

func _tunnel(t) -> void:
	var bad := []
	var ill: Dictionary = Data.story.get("illness", {})
	for id in ill.keys():
		for s in ill[id].get("symptom", []):
			if String(s).to_lower().contains("tunel"):
				bad.append(String(s))
		if String(ill[id].get("cure", "")).to_lower().contains("tunel"):
			bad.append(String(ill[id].cure))
	t.ok(bad.is_empty(), "Pakiet A: objawy chorób nie mówią o tunelu " + str(bad))
	var cz: Array = Data.story.get("journal", {}).get("stations", {}).get("czern1", [])
	t.ok(cz.has("W ciemności Nameless czuć ciąg.") and not " ".join(cz).contains("tunel"), "Pakiet A: dziennik Nameless bez tunelu (pozycja zostaje)")
