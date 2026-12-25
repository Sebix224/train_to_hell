extends RefCounted
## Pakiet C (autorka, 25 grudnia): „Usuń licznik szacunku”. Nie ma licznika, wpływu na grę ani słowa o nim:
## bilety ze stałym mnożnikiem (v2_rules.pax.fareFlat), bez dodatkowego pasażera, plotki bez imienia zdrajcy,
## bez podpowiedzi o kłamcach, zdrajcy jak przy dawnym średnim szacunku, ceny u pasażerów bez mnożnika,
## węzeł „Zaufanie” ukryty (kupione poziomy wracają jako punkty), stary zapis z licznikiem się wczytuje.

const PanelsScript = preload("res://scenes/ui/panels.gd")
const OverlaysScript = preload("res://scenes/ui/overlays.gd")
const MainScript = preload("res://scenes/main.gd")


## Zastępczy main dla nakładek (show_stow potrzebuje tylko tych metod).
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


var _kinds: Array = []


func _on_event(kind: String, _info: Dictionary) -> void:
	_kinds.append(kind)


func _start() -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.meta.v2.firstTestDone = true
	# 4. życie: zdrajcy już są (v2_rules.lives.traitors)
	Game.meta.loops = 3
	Game.start_run({"pet": "dog"})
	Game.run.turn = false
	Game.run.phase = "travel"


## Wszystkie teksty (Label, Button i dymki przycisków) w drzewie węzłów.
func _texts(n: Node, out: Array) -> Array:
	if n is Label or n is Button:
		out.append(String(n.text))
	if n is Control and String(n.tooltip_text) != "":
		out.append(String(n.tooltip_text))
	for ch in n.get_children():
		_texts(ch, out)
	return out


func _szacun(list: Array) -> Array:
	return list.filter(func(s): return String(s).to_lower().contains("szacun"))


func run(t) -> void:
	var keep_meta = Game.meta
	var keep_run = Game.run
	_start()
	var r = Game.run

	# --- nie ma licznika
	t.ok(not Ext.has_method("respect") and not Ext.has_method("_respect"), "Szacunek: Ext nie ma licznika szacunku")
	t.ok(not r.x.has("respect") and not Ext.view_x().has("respect"), "Szacunek: nie ma go w stanie przejazdu ani w widoku")
	t.ok(not Cond.has_method("liar_hint") and not Cond.has_method("pax_price_mul"), "Szacunek: bez podpowiedzi o kłamcach i bez cen od szacunku")
	var pax_txt: Dictionary = Data.story.get("pax", {})
	t.ok(not pax_txt.has("liarHint") and not pax_txt.has("liarHintF"), "Szacunek: bez zdań podpowiadających, kto kłamie")
	t.ok(is_equal_approx(Cond.traitor_mul(), 0.5), "Szacunek: zdrajców zawsze tyle co dawniej przy pełnym szacunku (mnożnik 0,5)")

	# --- bilety: stały mnożnik zamiast szacunku
	Game.calc()
	var flat := float(Cond.pax_rule("fareFlat", 0.0))
	var fare0 := float(Game.S.fareMul)
	var want: float = Game.om("fare", 1.0) * (1.0 + 0.4 * Game.part_l("automat")) * flat
	t.ok(flat > 0.0 and is_equal_approx(fare0, want), "Szacunek: bilety ze stałym mnożnikiem fareFlat (%s)" % str(fare0))

	# --- Przepuść, Wyrzuć, wyrzucenie z notesu, oskarżenie, zignorowane sprawy: nic o szacunku
	_kinds.clear()
	Bus.x_event.connect(_on_event)
	Bus.v2_event.connect(_on_event)
	var honest_id = null
	var liar_id = null
	for s in Ext._lines(["stowaways"]):
		if bool(s.get("honest", true)) and honest_id == null:
			honest_id = s.id
		elif not bool(s.get("honest", true)) and liar_id == null:
			liar_id = s.id
	var ps: Array = r.passengers.filter(func(q): return not Cond.pax_special(q))
	t.ok(ps.size() >= 14 and honest_id != null and liar_id != null, "Szacunek: są pasażerowie i gapowicze do sprawdzenia")
	if ps.size() < 14 or honest_id == null or liar_id == null:
		_end(keep_meta, keep_run)
		return
	ps[0].stow = honest_id
	Ext.judge(ps[0].id, true)
	ps[1].stow = honest_id
	Ext.judge(ps[1].id, false)
	ps[2].stow = liar_id
	Ext.judge(ps[2].id, false)
	ps[3].liar = false
	ps[3].traitor = false
	Cond.pax_mark(ps[3].id, "liar")
	Cond.throw_off(ps[3].id)
	ps[4].traitor = true
	Ext.accuse(ps[4].id)
	ps[5].traitor = false
	Ext.accuse(ps[5].id)
	ps[6].need = {"item": "pieniadze", "n": 3, "t": 0.05}
	Game.update_needs(0.1)
	ps[7].chat = true
	ps[7].chatT = 0.01
	ps[7].erase("impFirst")
	Cond._tick_chat(0.1)
	Ext._ignored({"id": 9001, "kind": "drunk", "pids": [ps[8].id], "t": 0.0, "maxT": 1.0})
	Ext._ignored({"id": 9002, "kind": "fight", "pids": [ps[9].id, ps[10].id], "t": 0.0, "maxT": 1.0})
	Ext._ignored({"id": 9003, "kind": "kids", "pids": [], "t": 0.0, "maxT": 1.0})
	Ext._resolve({"id": 9004, "kind": "fight", "pids": [ps[11].id, ps[12].id], "t": 0.0, "maxT": 1.0}, null, null)
	ps[13].ticket = true
	Ext.punch(ps[13].id, null, null)
	var n_stop: int = r.passengers.size()
	Ext.on_stop(10.0)
	Bus.x_event.disconnect(_on_event)
	Bus.v2_event.disconnect(_on_event)
	t.ok(not _kinds.has("respect") and not r.x.has("respect"),
		"Szacunek: Przepuść, Wyrzuć, oskarżenie i zignorowane sprawy nie ruszają szacunku %s" % str(_kinds.filter(func(k): return k == "respect")))
	t.ok(ps[6].need == null and r.passengers.size() == n_stop, "Szacunek: zignorowana prośba po prostu mija, na przystanku nikt nie dosiada się za szacunek")
	Game.calc()
	t.ok(is_equal_approx(float(Game.S.fareMul), fare0), "Szacunek: mnożnik biletów się nie zmienia")
	var T: Dictionary = Cond.pax_rule("trade", {})
	t.ok(Cond.food_price({}, true) == int(round(float(T.get("sandwichPrice", 9)))), "Szacunek: ceny u pasażerów bez mnożnika (kanapka)")

	# --- plotki nigdy nie podają imienia zdrajcy (dawniej przy szacunku od 40)
	_start()
	r = Game.run
	var traitors := []
	for i in 3:
		r.passengers[i].traitor = true
		r.passengers[i].traitorHint = false
		traitors.append(String(r.passengers[i].name))
	var rumors := 0
	var named := []
	for k in 12:
		r.station = int(r.station) + 1
		for p in r.passengers:
			if bool(p.get("traitor", false)):
				continue
			var res: Dictionary = Ext.talk(p.id)
			if String(res.get("kind", "")) != "rumor":
				continue
			rumors += 1
			for nm in traitors:
				if String(res.get("text", "")).contains(nm):
					named.append(nm)
	var hinted: Array = r.passengers.slice(0, 3).filter(func(q): return bool(q.get("traitorHint", false)))
	t.ok(rumors > 0 and named.is_empty() and hinted.is_empty(), "Szacunek: plotki bez imienia zdrajcy (%d plotek)" % rumors)

	# --- interfejs: górny pasek, karta wagonu, dymki „Wyrzuć” i „Przepuść”
	var m = MainScript.new()
	var hud: Control = m._build_hud()
	var hud_txt := _texts(hud, [])
	var pt_ok: bool = m._stat_labels.size() == 4 and _texts(m._stat_labels[3].get_parent(), []).has("PT")
	t.ok(_szacun(hud_txt).is_empty() and pt_ok, "Szacunek: górny pasek bez szacunku, punkty trasy na swoim miejscu %s" % str(hud_txt))
	hud.free()
	m.free()
	var pn = PanelsScript.new(null)
	var bad := []
	for tab in ["wagon", "help"]:
		for sp in pn.specs(tab):
			if String(sp.get("key", "")) == "w_resp" or String(sp.get("sig", "")).to_lower().contains("szacun"):
				bad.append(String(sp.get("key", "")))
	t.ok(bad.is_empty(), "Szacunek: karta wagonu i pomoc bez szacunku %s" % str(bad))
	var ui := FakeUi.new()
	var ov = OverlaysScript.new(ui)
	var g: Dictionary = r.passengers.filter(func(q): return not Cond.pax_special(q))[0]
	g.stow = honest_id
	ov.show_stow(int(g.id))
	var stow_txt: Array = _texts(ui.shown, []) if ui.shown != null else []
	t.ok(not stow_txt.is_empty() and _szacun(stow_txt).is_empty() and stow_txt.has("Demon nic za to nie chce. Trafnie: łup."),
		"Szacunek: dymki „Wyrzuć” i „Przepuść” bez szacunku %s" % str(_szacun(stow_txt)))
	if ui.shown != null:
		ui.shown.free()
		ui.shown = null

	# --- drzewko: „Zaufanie” ukryte, nie liczy się do drzewka, kupione poziomy wracają jako punkty
	var node: Dictionary = Prog.node("v_respect")
	t.ok(not node.is_empty() and bool(node.get("hidden", false)), "Szacunek: węzeł „Zaufanie” ukryty")
	Game.meta.upgrades = {"v_respect": 3}
	t.ok(Demon.tree_levels() == 0 and is_zero_approx(Cond.tree_frac()), "Szacunek: ukryte „Zaufanie” nie liczy się do drzewka")
	Game.meta.echoes = 5
	var back := 0
	for l in 3:
		back += int(ceil(float(node.base) * pow(float(node.growth), l)))
	var ids: Array = Prog.nodes().map(func(u): return String(u.id))
	t.ok(not ids.has("v_respect") and not Game.meta.upgrades.has("v_respect") and int(Game.meta.echoes) == 5 + back,
		"Szacunek: kupione poziomy „Zaufania” wracają jako punkty (%d)" % back)

	# --- stary zapis z licznikiem szacunku wczytuje się bez błędu, a licznik znika
	r.x["respect"] = 77.0
	var data = JSON.parse_string(Save.serialize())
	data = Save._normalize(data, "")
	Game.run = data.get("run")
	Game.resume()
	t.ok(Game.run != null and not Game.run.x.has("respect") and Ext.view_x().has("pt") and float(Game.S.fareMul) > 0.0,
		"Szacunek: stary zapis z licznikiem wczytuje się, licznik znika")
	_end(keep_meta, keep_run)


func _end(keep_meta, keep_run) -> void:
	if Bus.x_event.is_connected(_on_event):
		Bus.x_event.disconnect(_on_event)
	if Bus.v2_event.is_connected(_on_event):
		Bus.v2_event.disconnect(_on_event)
	Game.meta = keep_meta
	Game.run = keep_run
	if keep_run != null:
		Game.calc()
