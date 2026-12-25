extends RefCounted
## Pakiet C: banknoty (autorka, SCHEMATY.md pkt 9, 17 grudnia): bardzo rzadkie, ale przez całą grę (mniej więcej
## jeden na 40 minut); znaleziony banknot widać wyraźnie; bez historii władców i bez opisów, liczy się tylko wygląd.

const HudScript = preload("res://scenes/ui/v2_hud.gd")
const CollScript = preload("res://scenes/ui/menu_collection.gd")


## Zastępczy „main” dla HUD-u: zbiera tosty.
class FakeUi:
	var toasts: Array = []

	func toast(text: String) -> void:
		toasts.append(text)


func run(t) -> void:
	t._fresh()
	# częstość: ok. 1/8 dawnej szansy 0.025 (symulacja: ok. 1,5 banknotu na godzinę gry)
	var ch := float(Data.v2.get("banknotes", {}).get("chance", 1.0))
	t.ok(ch > 0.0 and ch <= 0.004, "banknoty: bardzo rzadkie (szansa %s, dawniej 0.025)" % ch)
	# lore zostaje w danych (pusta lista dałaby dzielenie modulo 0 przy dalekich światach)
	t.ok(not (Data.story.get("farWorlds", {}).get("lore", []) as Array).is_empty(), "banknoty: dane lore dalekich światów zostają")

	var evs: Array = []
	var logs: Array = []
	var on_ev := func(kind: String, info: Dictionary) -> void:
		if kind == "banknote":
			evs.append(info)
	var on_log := func(text: String, _kind: String) -> void:
		logs.append(text)
	Bus.v2_event.connect(on_ev)
	Bus.log_msg.connect(on_log)
	var keep_far = Data.v2.banknotes.get("farChance")
	Data.v2.banknotes.farChance = 0.0   # pierwszy na pewno z przystanku
	Cond.maybe_banknote("mosiadz", 1000.0)
	Data.v2.banknotes.farChance = keep_far
	Cond.maybe_banknote("", 1000.0)   # bez świata: daleki świat „far…”
	Bus.v2_event.disconnect(on_ev)
	Bus.log_msg.disconnect(on_log)
	t.ok(evs.size() == 2, "banknoty: dwa zdarzenia znalezienia")
	if evs.size() < 2:
		return
	var far: Dictionary = evs[1]
	t.ok(String(far.get("id", "")).begins_with("far") and String(far.get("name", "")) != "" and not String(far.name).begins_with("far"),
		"banknoty: zdarzenie z dalekiego świata ma nazwę, nie surowe id (%s)" % str(far))
	t.ok(far.get("nominal") != null, "banknoty: zdarzenie ma nominał")
	var bad_log := false
	for l in logs:
		if String(l).begins_with("Znajdujesz banknot") and (String(l).find("nikt go nie przyjmie") >= 0 or String(l).find("kolekcji") >= 0):
			bad_log = true
	t.ok(not bad_log and logs.size() >= 2, "banknoty: w logu tylko nazwa i nominał, bez zdania-opisu %s" % str(logs))

	# HUD: nazwa z info.name (dawniej „far482113_5 5”), tost dziennika bez nazwy świata, kolejka poza drzewem
	var ui := FakeUi.new()
	var hud = HudScript.new(ui)
	var lb: Dictionary = hud.banknote_label(far)
	t.ok(String(lb.name) == String(far.name) and String(lb.nominal) == str(int(far.nominal)), "HUD: nazwa i nominał banknotu z dalekiego świata ze zdarzenia")
	var lb2: Dictionary = hud.banknote_label({"id": "far482113_5"})
	t.ok(not String(lb2.name).begins_with("far") and String(lb2.name) == String(Cond.banknote_world("far482113").name) and String(lb2.nominal) == "5",
		"HUD: banknot „far…” bez nazwy w zdarzeniu dostaje nazwę świata z Cond (%s)" % str(lb2))
	hud._on_v2("banknote", far)
	var tb := String(ui.toasts.back()) if not ui.toasts.is_empty() else ""
	t.ok(tb.find(String(far.name)) >= 0 and tb.find("far") < 0, "HUD: tost banknotu bez surowego id (%s)" % tb)
	t.ok(hud.bn_queue.size() == 1 and not hud.bn_showing(), "HUD: banknot czeka w kolejce, gdy nie da się go pokazać")
	# po śmierci albo wczytaniu innego zapisu (nowe Game.run) czekający banknot już się nie pokazuje
	var keep_run = Game.run
	Game.run = (Game.run as Dictionary).duplicate(true)
	hud._bn_tick(0.0)
	t.ok(hud.bn_queue.is_empty(), "HUD: banknot z poprzedniego życia albo innego zapisu nie czeka w kolejce")
	Game.run = keep_run
	var worlds: Array = Data.v2.get("route", {}).get("worlds", ["mosiadz"])
	hud._on_v2("journal", {"world": String(worlds[0]), "frags": 1, "total": 5})
	var tj := String(ui.toasts.back()) if not ui.toasts.is_empty() else ""
	var wn := String(Data.v2.get("route", {}).get("worldNames", {}).get(String(worlds[0]), "?"))
	t.ok(tj == "Nowy fragment w dzienniku." and tj.find(wn) < 0, "HUD: tost dziennika bez nazwy świata (%s)" % tj)
	hud.free()

	# Kolekcja: dymek to sama nazwa i nominał, bez historii
	var coll = CollScript.new()
	var ids: Array = coll.known_banknotes()
	var mos := ""
	for id in ids:
		if String(id).begins_with("mosiadz_"):
			mos = String(id)
	t.ok(mos != "", "kolekcja: banknot z przystanku jest znany")
	if mos != "":
		var cell: Control = coll._note_cell(mos, 1)
		var d: Dictionary = coll._defs[mos]
		var lore := String(d.get("lore", ""))
		t.ok(cell.tooltip_text == "%s · %s" % [String(d.name), str(int(d.nominal))] and (lore == "" or cell.tooltip_text.find(lore) < 0),
			"kolekcja: dymek bez opisu, tylko nazwa i nominał (%s)" % cell.tooltip_text)
		cell.free()
	coll.free()
