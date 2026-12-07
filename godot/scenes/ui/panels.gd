extends RefCounted
## Panele z prawej kolumny. Każdy zwraca listę specyfikacji wierszy dla row_list.gd.
## Wersja 0.2 (UI-GRA): drzewko ulepszeń w Pamięci, Dziennik od stacji 6, apteczka, piec, laboratorium, dron, handel.

const K = preload("res://scenes/ui/theme_kit.gd")
const X = preload("res://scenes/ui/x_widgets.gd")
const V = preload("res://scenes/ui/v2_kit.gd")
const S2 = preload("res://scenes/ui/v2_sections.gd")
const TreeScript = preload("res://scenes/ui/v2_tree.gd")

const TABS := [
	["wagon", "Wagon"], ["album", "Album"], ["pet", "Zwierzak"], ["work", "Warsztat"],
	["body", "Ciało"], ["quest", "Zadania"], ["mem", "Pamięć"], ["inv", "Ekwipunek"],
	["help", "Pomoc"],
]

var ui
var open_topics := {}


func _init(main) -> void:
	ui = main


## Czy zakładka ma być widoczna (main ukrywa niewidoczne). „Dziennik” dopiero od stacji 6.
static func tab_visible(id: String) -> bool:
	match id:
		"log":
			return V.cb("journal_unlocked", [], true)
	return true


## Nazwa zakładki zwierzaka: jego imię (Prompt 11: nadane po skasowaniu biletów, do tego czasu gatunek) albo „Zwierzak”.
static func pet_tab_name() -> String:
	var n := S2.pet_name()
	return n if n != "" else "Zwierzak"


## Drzewko ulepszeń ze złotymi napisami (zakładka Pamięć i ekran śmierci).
static func tree_view(notch: Color, after: Callable) -> Control:
	return TreeScript.build(notch, after)


func specs(tab: String) -> Array:
	match tab:
		"wagon": return _wagon()
		"album": return _album()
		"pet": return _pet()
		"work": return _work()
		"body": return _body()
		"quest": return _quest()
		"log": return _log()
		"mem": return _mem()
		"inv": return _inv()
		"help": return _help()
	return []


# ---------------------------------------------------------------- pomocnicze

func _do(f: Callable) -> Callable:
	return func():
		f.call()
		ui.refresh_panel(true)


func _note(key: String, text: String) -> Dictionary:
	return {"key": key, "sig": text, "make": func(): return K.lbl(text, 12, Pal.KARTON_2, "maszyna", true)}


func _section(key: String, text: String) -> Dictionary:
	return {"key": key, "sig": text, "make": func(): return K.title(text, 21)}


func _aff(cost: Dictionary) -> String:
	var items: Dictionary = Game.run.items
	var s := ""
	for k in cost.keys():
		s += "1" if float(items.get(k, 0)) >= float(cost[k]) else "0"
	return s


static func world_name(id) -> String:
	for w in Data.people.worlds:
		if w.id == id:
			return w.name
	return ""


func _cnt(id: String) -> float:
	return float(Game.run.items.get(id, 0))


## Wiersz ulepszenia: nazwa, poziom, opis, koszt, przycisk.
static func upgrade_row(name: String, lvl: int, mx: int, desc: String, cost_node: Control, button: Control, extras: Array = [], notch: Color = Pal.SCIANA, alt: bool = false) -> Control:
	var t := K.ticket(alt, notch)
	var row := K.hbox(10)
	t.add_child(row)
	var mid := K.vbox(3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lv := K.data_lbl("" if mx == 1 else "%d/%d" % [lvl, mx], 19)
	mid.add_child(K.spread(K.head(name), lv))
	if desc != "":
		mid.add_child(K.ink(desc))
	if cost_node != null:
		mid.add_child(cost_node)
	for e in extras:
		mid.add_child(e)
	row.add_child(mid)
	if button != null:
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
	return t


# ---------------------------------------------------------------- Wagon

func _wagon() -> Array:
	var r = Game.run
	var S: Dictionary = Game.S
	var out := []
	var cap := int(S.get("capacity", 24))
	var album_cap := int(S.get("albumCap", 3))
	var can_photo: bool = _cnt("film") >= 1.0 and r.workers.size() < album_cap and not r.flags.get("noPhotos", false)
	var rx := _rx()
	if not rx.is_empty():
		var resp := float(rx.get("respect", 30))
		var ptv := int(rx.get("pt", 0))
		out.append({"key": "w_resp", "sig": "%d|%d" % [int(resp), ptv], "make": func(): return _respect_ticket(resp, ptv)})
	if V.cb("trade_open"):
		out.append(_section("w_trade_t", "Handlarz na peronie"))
		out.append({"key": "w_trade", "sig": S2.trade_sig(), "make": func(): return S2.trade(func(): ui.refresh_panel(true))})
	var nw := maxi(1, int(V.c("wagons", [], 1)))
	var where := "W pociągu" if nw > 1 else "W wagonie"
	# Prompt 7: pasażerowie nie są wypisani obok gry. Wiesz o nich tyle, ile powiedzą pod wykrzyknikiem.
	out.append(_note("w_note", "%s %d z %d osób. Klisz: %s. Album: %d/%d." % [where, r.passengers.size(), cap, Pal.fmt(floorf(_cnt("film"))), r.workers.size(), album_cap]))
	var left := float(V.c("collect_left", [], 0.0))
	if left > 0.0:
		out.append(_note("w_block", "Tylko bilety: jeszcze %s." % V.sec(left)))
	var tr_on: bool = bool(V.c("trade_unlocked", [], false))
	out.append(_note("w_ptrade", "Handel z pasażerami: %s" % ("otwarty. Głodni kupią mięso i kanapki." if tr_on else "jeszcze nie. Ludzie nie ufają konduktorowi.")))
	if r.passengers.is_empty():
		out.append(_note("w_empty", "Wagon jest pusty. Demon tego nie doceni."))
	return out


# ---------------------------------------------------------------- Album

func _album() -> Array:
	var r = Game.run
	var S: Dictionary = Game.S
	var out := []
	_album_x(out)
	if r.workers.is_empty():
		out.append(_note("a_empty", "Album jest pusty."))
		_album_x_after(out)
		return out
	out.append(_note("a_note", "Czujność: %d%%." % int(round(float(S.get("vigil", 0)) * 100.0))))
	for w in r.workers:
		var wid := int(w.id)
		var c: Dictionary = Game.level_cost(w)
		var sig := "%d|%d|%d|%s|%s|%s|%d|%s%s|%s" % [wid, int(w.level), int(w.loyalty), str(w.get("hinted", false)), _aff(c), str(Game.has(c)), w.look.hash(), str(_cnt("ubrania") >= 3), str(_cnt("zloto") >= 1), _worker_xsig(w)]
		out.append({"key": "w%d" % wid, "sig": sig, "make": func(): return _worker_row(w)})
	_album_x_after(out)
	return out


func _worker_row(w: Dictionary) -> Control:
	var wid := int(w.id)
	var job: Dictionary = Data.jobs[w.job]
	var c: Dictionary = Game.level_cost(w)
	var t := K.ticket()
	var col := K.vbox(6)
	t.add_child(col)
	var row := K.hbox(10)
	col.add_child(row)
	var pair := K.hbox(6)
	for spec in [[w.photoLook, true, "zdjęcie"], [w.look, false, "teraz"]]:
		var fig := K.vbox(1)
		fig.add_child(K.portrait(spec[0], 44, spec[1]))
		var cap := K.ink(spec[2], 10, false, false)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fig.add_child(cap)
		pair.add_child(fig)
	row.add_child(pair)
	var mid := K.vbox(3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(K.spread(K.head(w.name), K.data_lbl("poz. %d" % int(w.level))))
	var tags := K.hbox(6)
	tags.add_child(K.tag(job.name, "job"))
	if w.get("hinted", false):
		tags.add_child(K.stamp("Zwierzę warczy"))
	mid.add_child(tags)
	mid.add_child(K.ink(job.desc))
	var loyal := float(w.loyalty)
	var m := K.meter(loyal / 100.0, Pal.KREW if loyal < 35.0 else Pal.SNIEDZ)
	m.tooltip_text = "Lojalność: %d" % int(loyal)
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	mid.add_child(m)
	row.add_child(mid)
	var bottom := K.flow(6, 6)
	var lv := K.btn("Awans", "", _do(func(): Game.level_worker(wid)), "+1 poziom, +15 lojalności")
	lv.disabled = not Game.has(c)
	bottom.add_child(lv)
	var g1 := K.btn("3 ubrania", "ghost", _do(func(): Game.gift_worker(wid, "ubrania")), "+12 lojalności")
	g1.disabled = _cnt("ubrania") < 3
	bottom.add_child(g1)
	var g2 := K.btn("1 złoto", "ghost", _do(func(): Game.gift_worker(wid, "zloto")), "+30 lojalności")
	g2.disabled = _cnt("zloto") < 1
	bottom.add_child(g2)
	bottom.add_child(K.btn("Zdemaskuj", "ghost", _do(func(): Game.expose(wid))))
	col.add_child(bottom)
	_worker_x(col, w)
	var cost_row := K.hbox(6)
	cost_row.add_child(K.ink("Awans kosztuje:", 12, false, false))
	cost_row.add_child(K.costs(c))
	col.add_child(cost_row)
	return t


# ---------------------------------------------------------------- Zwierzę

func _pet() -> Array:
	var r = Game.run
	var out := []
	if r.pet == null:
		match Cond.pet_find_state():
			"none":
				out.append(_note("pet_none", "W tym wyzwaniu jesteś sam."))
			"wait", "choose":
				out.append(_note("pet_wait", "Nie masz jeszcze zwierzęcia."))
			_:
				out.append(_note("pet_lost", "Nie masz już zwierzęcia."))
		_pet_mech_rows(out)
		return out
	var p: Dictionary = r.pet
	out.append({"key": "pet_head", "sig": p.kind + "|" + str(p.get("name", "")), "make": func(): return _pet_head(p.kind), "update": _pet_head_update})
	# Prompt 11: imię nadaje gracz po skasowaniu biletów (okno można zamknąć i wrócić tutaj)
	if Cond.pet_needs_name():
		out.append({"key": "pet_name_btn", "sig": "n", "make": func():
			var b := K.btn("Nadaj imię", "lamp", func():
				if ui != null and ui.get("hud") != null:
					ui.hud.open_pet_name())
			return b})
	# Prompt 11: umiejętności pojawiają się później; wcześniej gracz nie wie, co zwierzę umie
	if not Cond.pet_skills_open():
		return out
	out.append(_section("pet_base_t", "Podstawy"))
	for b in Data.pet_branches.keys():
		var d: Dictionary = Data.pet_branches[b]
		var c := int(Game.pet_cost(b))
		var ok: bool = float(p.bond) >= c
		var branch: String = b
		var sig := "%s|%d|%d|%s" % [b, int(p[b]), c, str(ok)]
		out.append({"key": "pb_" + b, "sig": sig, "make": func(): return _pet_branch_row(d, branch, int(p[branch]), c, ok)})
	out.append(_section("pet_sk_t", "Umiejętności"))
	var own := Cond.pet_own_branch()
	var order := [own]
	for b2 in ["watch", "hunt", "collect"]:
		if b2 != own:
			order.append(b2)
	for b3 in order:
		var br: String = b3
		var lvl := Cond.pet_skill(br)
		var mx := Cond.pet_skill_max(br)
		var cost := Cond.pet_skill_cost(br)
		var can: bool = lvl < mx and float(p.bond) >= cost
		var sig2 := "%s|%d|%d|%d|%s" % [br, lvl, mx, cost, str(can)]
		out.append({"key": "psk_" + br, "sig": sig2, "make": func(): return _pet_skill_row(br, lvl, mx, cost, can, br == own)})
	_pet_mech_rows(out)
	return out


## Gałąź umiejętności (Prompt 12): poziomy z opisu autorki; cudza gałąź tylko do 2. poziomu, za podwójny koszt.
func _pet_skill_row(branch: String, lvl: int, mx: int, cost: int, can: bool, own: bool) -> Control:
	var info: Dictionary = Data.story.get("petSkills", {}).get(branch, {})
	var levels: Array = info.get("levels", [])
	var t := K.ticket(own)
	var row := K.hbox(10)
	t.add_child(row)
	var mid := K.vbox(3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var owner := Cond.species_name(String(info.get("owner", "")))
	mid.add_child(K.spread(K.head("%s (%s)" % [str(info.get("name", branch)), owner.to_lower()]), K.data_lbl("%d/%d" % [lvl, mx])))
	for i in mini(mx, levels.size()):
		var mark := "■ " if i < lvl else "□ "
		mid.add_child(K.ink(mark + "%d) %s" % [i + 1, str(levels[i])], 12, i < lvl))
	if not own:
		mid.add_child(K.ink(str(Data.story.get("petSkills", {}).get("other", "")), 11))
	row.add_child(mid)
	var bt: Button
	if lvl >= mx:
		bt = K.btn("pełna", "", Callable())
		bt.disabled = true
	else:
		bt = K.btn("%s więzi" % Pal.fmt(cost), "", _do(func(): Cond.pet_skill_buy(branch)))
		bt.disabled = not can
	bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bt)
	return t


## Maszyna zamiast zwierzęcia (Prompt 12): słabsza wersja jednej umiejętności, wymaga części.
func _pet_mech_rows(out: Array) -> void:
	if not Cond.mech_available():
		return
	var need := int(Cond._pet_rule("mechParts", 3))
	var have := int(floor(float(Game.run.items.get("czesci", 0.0))))
	var kind := String(Game.run.pet.kind) if Game.run.pet != null else String(Game.run.get("petLost", ""))
	var br := Cond.pet_own_branch(kind)
	var bname := str(Data.story.get("petSkills", {}).get(br, {}).get("name", br))
	var lv1 := str(Data.story.get("petSkills", {}).get(br, {}).get("levels", [""])[0])
	var built := Cond.mech_built()
	var active := Cond.mech_active()
	var sig := "%s|%s|%s|%d" % [br, str(built), str(active), have]
	out.append({"key": "pet_mech", "sig": sig, "make": func():
		var t := K.ticket(true)
		var row := K.hbox(10)
		t.add_child(row)
		var mid := K.vbox(3)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.add_child(K.spread(K.head("Maszyna zamiast zwierzęcia"), K.data_lbl("działa" if active else ("gotowa" if built else "—"))))
		mid.add_child(K.ink("%s (słabsza wersja): %s Działa, gdy zwierzęcia nie ma przy tobie w wagonie." % [bname, lv1]))
		row.add_child(mid)
		if not built:
			var b := K.btn("%d części" % need, "", _do(func(): Cond.mech_build()))
			b.disabled = have < need
			b.tooltip_text = "Części zapasowe: masz %d" % have
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(b)
		return t})


func _pet_branch_row(d: Dictionary, branch: String, lvl: int, c: int, ok: bool) -> Control:
	var bt := K.btn("%s więzi" % Pal.fmt(c), "", _do(func(): Game.pet_buy(branch)))
	bt.disabled = not ok
	var t := K.ticket()
	var row := K.hbox(10)
	t.add_child(row)
	var mid := K.vbox(3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(K.spread(K.head(d.name), K.data_lbl("poz. %d" % lvl)))
	mid.add_child(K.ink(d.desc))
	row.add_child(mid)
	bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bt)
	return t


func _pet_head(kind: String) -> Control:
	var box := K.hbox(12)
	var pet_btn := Button.new()
	pet_btn.theme_type_variation = "ChoiceDark"
	pet_btn.add_theme_stylebox_override("normal", K.flat(Pal.SCIANA_2, 0, Color(0, 0, 0, 0), 6, 6))
	pet_btn.add_theme_stylebox_override("hover", K.flat(Pal.SCIANA_3, 0, Color(0, 0, 0, 0), 6, 6))
	pet_btn.add_theme_stylebox_override("pressed", K.flat(Pal.SCIANA_3, 0, Color(0, 0, 0, 0), 6, 6))
	pet_btn.icon = Sprites.pet(kind, 96, 0)
	pet_btn.expand_icon = false
	pet_btn.custom_minimum_size = Vector2(110, 110)
	pet_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pet_btn.tooltip_text = "Pogłaszcz (klik)"
	pet_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pet_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	pet_btn.focus_mode = Control.FOCUS_NONE
	pet_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pet_btn.pressed.connect(func():
		Game.click_pet()
		pet_btn.icon = Sprites.pet(kind, 96, 1)
		var tw := pet_btn.create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(func(): pet_btn.icon = Sprites.pet(kind, 96, 0))
		ui.refresh_panel(true))
	box.add_child(pet_btn)
	var col := K.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tr := K.hbox(8)
	tr.add_child(K.title(S2.pet_name_or(str(Data.pet_species[kind].name) if Data.pet_species.has(kind) else "Zwierzak"), 24))
	var sp := K.lbl(str(Data.pet_species[kind].name).to_lower() if Data.pet_species.has(kind) else "", 12, Pal.KARTON_2)
	sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.add_child(sp)
	col.add_child(tr)
	var bond := K.lbl("", 12, Pal.KARTON_2, "maszyna", true)
	bond.name = "Bond"
	col.add_child(bond)
	var feeds := K.hbox(6)
	feeds.name = "Feeds"
	for n in [10, 50, 250]:
		var amount: int = n
		var b := K.btn("Nakarm 10" if n == 10 else str(n), "lamp_dark", _do(func(): Game.pet_feed(amount)), "%d kawałków mięsa = %d więzi" % [n, int(n * 0.6)])
		b.set_meta("need", n)
		feeds.add_child(b)
	col.add_child(feeds)
	col.add_child(K.lbl("10 kawałków mięsa = 6 więzi. Mięso przyda się też demonowi.", 12, Pal.KARTON_2, "maszyna", true))
	box.add_child(col)
	return box


func _pet_head_update(node: Control) -> void:
	var r = Game.run
	if r == null or r.pet == null:
		return
	var bond: Label = node.find_child("Bond", true, false)
	if bond != null:
		var txt := "Więź: %s" % Pal.fmt(r.pet.bond)
		if bond.text != txt:
			bond.text = txt
	var feeds: Node = node.find_child("Feeds", true, false)
	if feeds != null:
		for b in feeds.get_children():
			b.disabled = _cnt("mieso") < float(b.get_meta("need"))


# ---------------------------------------------------------------- Warsztat

func _work() -> Array:
	var r = Game.run
	var out := []
	out.append(_section("t_gear", "Narzędzia"))
	for d in Data.gear:
		var lvl := int(r.gear.get(d.id, 0))
		var at_max := lvl >= int(d.max)
		var c: Dictionary = Game.gear_cost(d)
		var gid: String = d.id
		var sig := "%s|%d|%s|%s" % [gid, lvl, _aff(c), str(Game.has(c))]
		out.append({"key": "g_" + gid, "sig": sig, "make": func(): return _gear_row(d, lvl, at_max, c)})
	out.append(_section("t_train", "Pociąg"))
	for d in Data.train_parts:
		var pid: String = d.id
		# Ładunek pojawia się dopiero, gdy gracz wie, że wybuch jest możliwy (karteczka od naukowca)
		if not V.cb("part_visible", [pid], true) and not r.train.has(pid):
			continue
		var cur: Dictionary = r.train.get(pid, {"level": 0, "broken": false})
		var lvl := int(cur.level)
		var at_max := lvl >= int(d.max)
		var c: Dictionary = Game.part_cost(d)
		var block: String = Game.part_block(d)
		var broken: bool = cur.get("broken", false)
		var sig := "%s|%d|%s|%s|%s|%s" % [pid, lvl, str(broken), block, _aff(c), str(_cnt("czesci") >= 1)]
		out.append({"key": "t_" + pid, "sig": sig, "make": func(): return _part_row(d, lvl, at_max, c, block, broken)})
	out.append(_section("t_craft", "Rzemiosło"))
	for d in Data.crafts:
		var cid: String = d.id
		var c: Dictionary = Game.craft_cost(d)
		var sig := "%s|%d|%s" % [cid, int(_cnt(cid)), _aff(c)]
		out.append({"key": "c_" + cid, "sig": sig, "make": func(): return _craft_row(d, c)})
	_work_v2(out)
	return out


func _work_v2(out: Array) -> void:
	var rf := func(): ui.refresh_panel(true)
	# Prompt 19: maszyny odkryte od pasażerów; zbudowana pokazuje swoje przepisy
	var shown := ["lab"]
	for m in V.ca("machines_list"):
		var mid := str(m.get("id", ""))
		if bool(m.get("built", false)) or bool(m.get("ready", false)):
			shown.append(mid)
		if not bool(m.get("built", false)):
			out.append({"key": "mb_" + mid, "sig": "%s|%s|%s" % [mid, str(m.get("ok", false)), X.cost_sig(m.get("cost", {}))], "make": func(): return _machine_build_row(m)})
	if not shown.has("piec") and bool(V.c("machine_ready", ["piec"], false)):
		shown.append("piec")
	for mid in shown:
		out.append(_section("t_" + mid, str(V.c("machine_name", [mid], mid))))
		out.append({"key": "v2_" + mid, "sig": S2.machine_sig(mid), "make": func(): return S2.machine(mid, rf), "update": func(node): S2.machine_update(node, mid)})
	if V.cb("drone_unlocked"):
		out.append(_section("t_drone", "Dron"))
		out.append({"key": "v2_drone", "sig": S2.drone_sig(), "make": func(): return S2.drone(rf)})


func _machine_build_row(m: Dictionary) -> Control:
	var mid := str(m.get("id", ""))
	var b := K.btn("Zbuduj", "", _do(func(): V.c("machine_build", [mid])))
	b.disabled = not bool(m.get("ok", false))
	return upgrade_row(str(m.get("name", mid)), 0, 1, "", K.costs(m.get("cost", {})), b)


func _gear_row(d: Dictionary, lvl: int, at_max: bool, c: Dictionary) -> Control:
	var gid: String = d.id
	var b := K.btn("Maks." if at_max else "Kup", "", _do(func(): Game.buy_gear(gid)))
	b.disabled = at_max or not Game.has(c)
	return upgrade_row(d.name, lvl, int(d.max), d.desc, null if at_max else K.costs(c), b)


func _part_row(d: Dictionary, lvl: int, at_max: bool, c: Dictionary, block: String, broken: bool) -> Control:
	var pid: String = d.id
	var b: Button
	if broken:
		b = K.btn("Napraw", "lamp", _do(func(): Game.repair_part(pid)), "Zużywa 1 część zapasową")
		b.disabled = _cnt("czesci") < 1
	else:
		b = K.btn("Maks." if at_max else "Zbuduj", "", _do(func(): Game.buy_part(pid)))
		b.disabled = at_max or block != "" or not Game.has(c)
	var extras := []
	if block != "" and not at_max:
		extras.append(K.lbl(block, 12, Pal.KREW, "maszyna", true))
	if broken:
		extras.append(K.stamp("Uszkodzone"))
	return upgrade_row(d.name, lvl, int(d.max), d.desc, null if at_max else K.costs(c), b, extras)


func _craft_row(d: Dictionary, c: Dictionary) -> Control:
	var cid: String = d.id
	var b := K.btn("Zrób", "", _do(func(): Game.craft(cid)))
	b.disabled = not Game.has(c)
	var t := upgrade_row(d.name, 0, 1, "Masz: %s." % Pal.fmt(floorf(_cnt(cid))), K.costs(c), b)
	var head_row: HBoxContainer = t.get_child(0).get_child(0).get_child(0)
	head_row.add_child(K.icon(cid, 16))
	head_row.move_child(head_row.get_child(head_row.get_child_count() - 1), 0)
	return t


# ---------------------------------------------------------------- Ciało

func _body() -> Array:
	var r = Game.run
	var out := []
	var body: Dictionary = r.body
	var ill := not V.cd("illness").is_empty()
	if ill:
		out.append(_section("v2_med_t", "Choroba i apteczka"))
		out.append({"key": "v2_med", "sig": S2.cabinet_sig(), "make": func(): return S2.cabinet(func(): ui.refresh_panel(true))})
	var sig := "%d|%d|%d|%d" % [body.hash(), int(_cnt("proteza")), int(_cnt("organ")), int(_cnt("drugi_bilet"))]
	out.append({"key": "body_head", "sig": sig, "make": func(): return _body_head(body)})
	for k in Data.body_parts.keys():
		var d: Dictionary = Data.body_parts[k]
		var st: String = body[k]
		var part: String = k
		var item := "proteza" if d.kind == "limb" else "organ"
		var can_heal: bool = Game.has_job("lekarz") and _cnt("osobliwosci") >= 1
		var s2 := "%s|%s|%s|%s" % [k, st, str(_cnt(item) >= 1), str(can_heal)]
		out.append({"key": "bp_" + k, "sig": s2, "make": func(): return _body_row(part, d, st, item, can_heal)})
	_body_x(out)
	if not ill:
		out.append(_section("v2_med_t", "Zdrowie i apteczka"))
		out.append({"key": "v2_med", "sig": S2.cabinet_sig(), "make": func(): return S2.cabinet(func(): ui.refresh_panel(true))})
	return out


func _body_head(body: Dictionary) -> Control:
	var h := K.hbox(10)
	var bg := K.panel(Pal.SCIANA_2, 0, 0)
	bg.add_child(K.tex(Sprites.body(body, 260), 130))
	bg.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(bg)
	h.add_child(K.lbl("Protezę i organ zrobisz w Warsztacie. Użyte tuż po przegranej ratują stratę.\n\nProtezy: %s\nOrgany: %s\nDrugie bilety: %s" % [Pal.fmt(floorf(_cnt("proteza"))), Pal.fmt(floorf(_cnt("organ"))), Pal.fmt(floorf(_cnt("drugi_bilet")))], 12, Pal.KARTON_2, "maszyna", true))
	return h


func _body_row(part: String, d: Dictionary, st: String, item: String, can_heal: bool) -> Control:
	var STATE := {"ok": "Sprawne", "proteza": "Proteza", "lost": "Utracone"}
	var t := K.ticket()
	var row := K.hbox(10)
	t.add_child(row)
	var mid := K.vbox(3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right: Control = K.ink("Sprawne", 12, false, false) if st == "ok" else K.stamp(STATE[st])
	mid.add_child(K.spread(K.head(d.name), right))
	mid.add_child(K.ink("Wpływa na: " + d.effect))
	row.add_child(mid)
	if st == "lost":
		var b := K.btn("Zamontuj", "lamp", _do(func(): Game.fit_body(part)), "Zużywa: " + Data.items[item].name)
		b.disabled = _cnt(item) < 1
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	elif st == "proteza":
		var b2 := K.btn("Przywróć", "ghost", _do(func(): Game.heal_body(part)), "Wymaga lekarza i Osobliwości")
		b2.disabled = not can_heal
		b2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b2)
	return t


# ---------------------------------------------------------------- Zadania

func _quest() -> Array:
	var r = Game.run
	var out := []
	out.append(_section("q_t", "Zadania"))
	for i in r.quests.size():
		var q: Dictionary = r.quests[i]
		var p := float(Game.quest_progress(q))
		var target := float(q.target)
		var done := p >= target
		var idx: int = i
		var sig := "%d|%s|%d|%d" % [i, q.text, int(p), int(target)]
		out.append({"key": "q%d" % i, "sig": sig, "make": func(): return _quest_row(q, idx, p, target, done)})
	out.append(_section("d_t", "Przydział konduktora"))
	var st: Dictionary = Game.daily_status()
	var can: bool = st.can
	var streak := maxi(0, int(st.streak) + (0 if can else 1))
	var sig2 := "%s|%d|%d" % [str(can), int(st.day), streak]
	out.append({"key": "daily", "sig": sig2, "make": func(): return _daily_row(can, int(st.day), streak)})
	if r.get("challengeId") != null:
		var c: Dictionary = Data.find_by_id(Data.challenges, r.challengeId)
		if not c.is_empty():
			out.append(_section("c_t", "Wyzwanie"))
			out.append({"key": "chal", "sig": c.id, "make": func(): return _text_ticket(c.name, "%s Cel: stacja %d. Nagroda: %s." % [c.desc, int(c.goal), c.perkText], false)})
	_odds_rows(out)
	return out


func _quest_row(q: Dictionary, idx: int, p: float, target: float, done: bool) -> Control:
	var t := K.ticket()
	var col := K.vbox(4)
	t.add_child(col)
	var b := K.btn("Odbierz", "lamp" if done else "", _do(func(): Game.claim_quest(idx)))
	b.disabled = not done
	col.add_child(K.spread(K.head(q.text), b))
	col.add_child(K.spread(K.ink("%s / %d" % [Pal.fmt(floorf(p)), int(target)], 12, false, false), K.rewards(q.reward)))
	col.add_child(K.meter(p / maxf(1.0, target)))
	return t


func _daily_row(can: bool, day: int, streak: int) -> Control:
	var t := K.ticket()
	var col := K.vbox(4)
	t.add_child(col)
	var b := K.btn("Odbierz" if can else "Odebrano", "lamp" if can else "", func(): ui.claim_daily())
	b.disabled = not can
	col.add_child(K.spread(K.head("Seria: %d %s" % [streak, "zmiana" if streak == 1 else ("zmiany" if streak > 1 and streak < 5 else "zmian")]), b))
	for i in Data.daily_rewards.size():
		var rw: Dictionary = Data.daily_rewards[i]
		var row := K.hbox(8)
		var now: bool = i == day
		var dl := K.ink("Zmiana %d" % (i + 1), 12, now, false)
		dl.custom_minimum_size.x = 64
		row.add_child(dl)
		row.add_child(K.rewards(rw))
		if not now:
			row.modulate = Color(1, 1, 1, 0.7)
		col.add_child(row)
	return t


func _text_ticket(h: String, text: String, alt: bool) -> Control:
	var t := K.ticket(alt)
	var col := K.vbox(3)
	t.add_child(col)
	col.add_child(K.head(h))
	col.add_child(K.ink(text))
	return t


# ---------------------------------------------------------------- Dziennik

func _log() -> Array:
	var out := []
	if not V.cb("journal_unlocked", [], true):
		out.append(_note("j_lock", "Pusto."))
		return out
	out.append(_section("j_t", "Przystanki"))
	out.append({"key": "j_list", "sig": S2.journal_sig(), "make": func(): return S2.journal()})
	_pax_journal(out)
	out.append(_section("n_t", "Kartki z kieszeni"))
	out.append({"key": "j_notes", "sig": str(S2.notes_list().size()), "make": func(): return S2.notes()})
	_demon_journal(out)
	out.append(_section("s_t", "Wiedza"))
	for topic in Data.story.topics:
		var tid: String = topic.id
		var prog := _topic_progress(tid)
		var is_known: bool = Game.known(tid)
		var is_open: bool = open_topics.get(tid, false)
		var sig := "%s|%s|%s|%s" % [tid, str(prog), str(is_known), str(is_open)]
		out.append({"key": "tp_" + tid, "sig": sig, "make": func(): return _topic_row(topic, prog, is_known, is_open)})
	return out


## Prompt 16: wiersze kategorii dziennika w nakładce (v2_hud): „Pasażerowie” i „Opisy demona”, bez nagłówków.
func journal_specs(cat: String) -> Array:
	var out := []
	match cat:
		"pasazerowie":
			_pax_journal(out)
		"demon":
			_demon_journal(out)
	var keep := []
	for spec in out:
		if not str(spec.get("key", "")).ends_with("_t"):
			keep.append(spec)
	return keep


## Prompt 9: kategoria „Opisy demona” (obserwacje i wpisy „Zapisz w notatniku”).
func _demon_journal(out: Array) -> void:
	var jt: Dictionary = Data.story.get("demon", {}).get("journal", {})
	out.append(_section("dj_t", str(jt.get("title", "Opisy demona"))))
	var obs: Array = Demon.observations()
	var saved: Array = Demon.saved()
	if obs.is_empty() and saved.is_empty():
		out.append(_note("dj_none", str(jt.get("none", "Jeszcze nic o nim nie wiesz."))))
		return
	var sig := "%d|%d" % [obs.size(), saved.size()]
	out.append({"key": "dj_list", "sig": sig, "make": func(): return _demon_notes(obs, saved, str(jt.get("savedTitle", "Zapisane w notatniku")))})


func _demon_notes(obs: Array, saved: Array, saved_title: String) -> Control:
	var t := K.ticket()
	var col := K.vbox(4)
	t.add_child(col)
	for o in obs:
		col.add_child(K.lbl("• " + str(o), 13, Pal.INK, "maszyna", true))
	if not saved.is_empty():
		col.add_child(K.sep_line())
		col.add_child(K.head(saved_title, 13))
		var kinds: Dictionary = Data.story.get("demon", {}).get("savedKinds", {})
		for e in saved:
			var k := str(kinds.get(str(e.get("kind", "")), ""))
			col.add_child(K.lbl("„%s” · %s, stacja %d" % [str(e.get("text", "")), k, int(e.get("station", 0))], 12, Pal.INK_2, "maszyna", true))
	return t


## Postęp tematu: [znalezione, wszystkie] dla tematów z kartek i przesłuchań, [] dla tematów demona.
func _topic_progress(tid: String) -> Array:
	if tid == "zdrajcy":
		var got := 0
		var all := 0
		for f in Data.story.fragments:
			if str(f.get("topic", "")) == tid:
				all += 1
				if Game.meta.story.seen.get(f.id, false):
					got += 1
		return [got, all]
	var n := 0
	var have := 0
	for c in Data.story.get("conductorNotes", []):
		if str(c.get("topic", "")) == tid:
			n += 1
			if bool(Game.meta.get("v2", {}).get("found", {}).get(str(c.id), false)):
				have += 1
	if n > 0:
		return [have, n]
	if tid == "dziecinstwo":
		return [mini(int(Demon.st().laughs), 3), 3]
	return []


## Prompt 7: dziennik → Pasażerowie. Wpis pojawia się po kliknięciu wykrzyknika; w notesie można
## zaznaczyć kłamcę, zdrajcę albo przydatnego, a kłamcę i zdrajcę wyrzucić z pociągu.
func _pax_journal(out: Array) -> void:
	out.append(_section("jp_t", "Pasażerowie"))
	var entries: Array = V.ca("pax_log")
	var pat := str(V.c("liar_pattern", [], ""))
	if pat != "":
		out.append(_note("jp_pat", pat))
	if entries.is_empty():
		out.append(_note("jp_none", str(Data.story.get("pax", {}).get("logIntro", "Pusto."))))
		return
	var shown := 0
	for e in entries:
		if shown >= 40:
			out.append(_note("jp_more", "Starsze wpisy: %d. Notes ma swoje granice." % (entries.size() - shown)))
			break
		shown += 1
		var pid := int(e.get("pid", 0))
		var sig := "%d|%d|%s|%s|%s|%s|%s" % [pid, int(e.get("seq", 0)), str(e.get("present", false)), str(e.get("marks", {})), str(e.get("canThrow", false)), str(e.get("facts", [])), str(_cnt("film") >= 1.0)]
		out.append({"key": "jp%d" % pid, "sig": sig, "make": func(): return _pax_entry(e)})


func _pax_entry(e: Dictionary) -> Control:
	var pid := int(e.get("pid", 0))
	var present: bool = bool(e.get("present", false))
	var t := K.ticket()
	var col := K.vbox(4)
	t.add_child(col)
	var row := K.hbox(10)
	var por := K.portrait(e.get("look", {}), 40, not present, str(e.get("bg", "")))
	por.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(por)
	var mid := K.vbox(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := K.hbox(6)
	head.add_child(K.head(str(e.get("name", ""))))
	if bool(e.get("useful", false)):
		var star := K.tex(Sprites.star_tex(), 14)
		star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		star.tooltip_text = "Przydatny"
		head.add_child(star)
	if not present:
		head.add_child(K.tag("już nie jedzie", ""))
	mid.add_child(head)
	mid.add_child(K.ink(str(e.get("text", ""))))
	for f in e.get("facts", []):
		mid.add_child(K.lbl(str(f), 11, Pal.LAMPA, "maszyna_b", true))
	row.add_child(mid)
	col.add_child(row)
	if present:
		var fl := K.flow(6, 6)
		var marks: Dictionary = e.get("marks", {})
		for spec in [["liar", "Kłamca"], ["traitor", "Zdrajca"], ["useful", "Przydatny"]]:
			var mk: String = spec[0]
			var on: bool = bool(marks.get(mk, false))
			fl.add_child(K.btn(("[x] " if on else "[ ] ") + str(spec[1]), "lamp_dark" if on else "ghost", _do(func(): V.c("pax_mark", [pid, mk])), "Oznaczenie w notesie"))
		if bool(e.get("canThrow", false)):
			fl.add_child(K.btn("Wyrzuć z pociągu", "lamp", _do(func(): V.c("throw_off", [pid])), "Wyrzuć z pociągu"))
		var p := _pax_by_id(pid)
		if not p.is_empty() and bool(V.c("photo_ok", [p], false)):
			fl.add_child(K.btn("Zdjęcie", "ghost", _do(func(): Game.photo(pid)), "1 klisza"))
		if not p.is_empty() and not bool(p.get("bear", false)):
			fl.add_child(K.btn("Oskarż", "ghost", func(): ui.do_accuse(pid), "Oskarż"))
		# odpowiedź autorki: sojusznik z własnym hasłem (karta „Sojusznicy” w dzienniku)
		# przed pomysłem z hasłami sojusznik jest bez hasła (od razu na karcie), potem z hasłem
		if not p.is_empty() and (Cond.can_ally(p) or Cond.ally_needs_pw(p)) and ui != null and ui.hud != null and ui.hud.has_method("open_ally"):
			var AL: Dictionary = Data.story.get("allies", {})
			var need_pw := Cond.ally_needs_pw(p)
			var make := func():
				if Cond.ally_pw_open():
					ui.hud.open_ally(pid)
				elif Cond.ally_add(pid) == "" and ui.hud.has_method("open_journal"):
					ui.hud.open_journal("sojusznicy")
			var ab := K.btn(str(AL.get("ask", "Hasło")) if need_pw else str(AL.get("make", "Sojusznik")), "ghost", make, "Sojusznik")
			ab.name = "AllyMake"
			fl.add_child(ab)
		col.add_child(fl)
	return t


func _pax_by_id(pid: int) -> Dictionary:
	for p in Game.run.passengers:
		if int(p.id) == pid:
			return p
	return {}


## Omen, rachunek losu i statystyki pętli (w Zadaniach, bo Dziennik otwiera się dopiero na stacji 6).
func _odds_rows(out: Array) -> void:
	var r = Game.run
	var om: Dictionary = Game.omen()
	out.append(_section("om_t", "Omen"))
	out.append({"key": "omen", "sig": str(om.get("id", "")), "make": func(): return _text_ticket(str(om.get("name", "")), str(om.get("desc", "")), true)})
	out.append(_section("o_t", "Rachunek losu"))
	var odds: Array = Game.odds()
	var S: Dictionary = Game.S
	var lines := []
	for o in odds:
		var v := ""
		if o.fmt == "pct":
			v = "%d%%" % int(round(float(o.value) * 100.0))
		elif o.fmt == "num1":
			v = ("%.1f" % float(o.value)).replace(".", ",")
		else:
			v = str(int(o.value))
		lines.append([o.name, v])
	lines.append(["Siła kliknięcia", Pal.fmt(S.get("click", 1))])
	lines.append(["Samoczynne szperanie na sekundę", Pal.fmt(S.get("auto", 0))])
	var lk := V.cd("luck")
	if float(lk.get("pech", 0.0)) > 0.0:
		lines.append(["Pech (słabszy łup i krytyki)", "−" + V.pct(float(lk.pech))])
	if float(lk.get("traveler", 0.0)) > 0.0:
		lines.append(["Podróżnik przerzuca najwyższą kość", V.pct(float(lk.traveler))])
	out.append({"key": "odds", "sig": str(lines), "make": func(): return _kv_ticket(lines)})
	out.append(_section("l_t", "Ta pętla"))
	var st: Dictionary = r.stats
	var lines2 := [["Cykle", str(int(V.c("cycle", [], 0)))], ["Zabite zwierzęta", str(int(st.kills))], ["Oddani demonowi", str(int(st.tributePaid))], ["Wygrane gry", str(int(st.gamesWon))]]
	out.append({"key": "loopst", "sig": str(lines2), "make": func(): return _kv_ticket(lines2)})


func _kv_ticket(lines: Array) -> Control:
	var t := K.ticket()
	var col := K.vbox(2)
	t.add_child(col)
	for l in lines:
		col.add_child(K.spread(K.ink(l[0], 12, false, true), K.data_lbl(l[1], 19)))
	return t


func _topic_row(topic: Dictionary, prog: Array, is_known: bool, is_open: bool) -> Control:
	var tid: String = topic.id
	var started := is_known or (not prog.is_empty() and int(prog[0]) > 0)
	var t := K.ticket()
	var col := K.vbox(4)
	t.add_child(col)
	var head := Button.new()
	head.theme_type_variation = "BtnGhost"
	head.flat = true
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var count := ("    %d/%d" % [int(prog[0]), int(prog[1])]) if not prog.is_empty() else ""
	head.text = ("▾ " if is_open else "▸ ") + (str(topic.name) if started else "???") + count
	head.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	head.focus_mode = Control.FOCUS_NONE
	head.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	head.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	head.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	head.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	head.add_theme_color_override("font_disabled_color", Pal.INK_2)
	head.disabled = not started
	head.pressed.connect(func():
		open_topics[tid] = not open_topics.get(tid, false)
		ui.refresh_panel(true))
	col.add_child(head)
	if is_open and started:
		if str(topic.get("perkName", "")) != "":
			var perk := K.hbox(6)
			if is_known:
				perk.add_child(K.stamp("Wiedza"))
			perk.add_child(K.ink(("" if is_known else "Po poznaniu całości: ") + "%s. %s" % [topic.perkName, topic.perkDesc]))
			col.add_child(perk)
		if str(topic.get("how", "")) != "" and not is_known:
			col.add_child(K.lbl(str(topic.how), 12, Pal.INK_2, "maszyna", true))
	return t


# ---------------------------------------------------------------- Pamięć

## Wiersze ulepszeń Pamięci (stare API ekranu śmierci): teraz jeden wiersz z drzewkiem.
func memory_rows(notch: Color, after: Callable) -> Array:
	return [tree_view(notch, after)]


func _mem() -> Array:
	var m: Dictionary = Game.meta
	var out := []
	var sig := "%d|%d|%d" % [int(m.echoes), int(m.loops), int(m.bestStation)]
	out.append({"key": "echa", "sig": sig, "make": func(): return _echo_ticket()})
	out.append({"key": "tree", "sig": TreeScript.sig(), "make": func(): return tree_view(Pal.SCIANA, func(): ui.refresh_panel(true))})
	out.append(_section("ab_t", "Zakończ pętlę"))
	out.append({"key": "abandon", "sig": "a", "make": func(): return _abandon_row()})
	return out


func _echo_ticket() -> Control:
	var m: Dictionary = Game.meta
	var t := K.ticket(true)
	var col := K.vbox(3)
	t.add_child(col)
	col.add_child(K.spread(K.head("Punkty"), K.data_lbl(Pal.fmt(m.echoes), 28)))
	col.add_child(K.ink("To, co zostaje po każdej pętli. Pętle: %d. Najdalsza stacja: %d." % [int(m.loops), int(m.bestStation)]))
	return t


func _abandon_row() -> Control:
	var b := K.btn("Zakończ", "ghost", func(): ui.ask_abandon())
	return upgrade_row("Przerwij pętlę", 0, 1, "", null, b)


# ---------------------------------------------------------------- znaczki na zakładkach

func badge(id: String) -> int:
	var r = Game.run
	match id:
		"quest":
			var n := 0
			for q in r.quests:
				if float(Game.quest_progress(q)) >= float(q.target):
					n += 1
			if Game.daily_status().can:
				n += 1
			return n
		"help":
			return _helps().size()
		"album":
			var n3 := 0
			for w in r.workers:
				if w.get("hinted", false) and w.get("traitor", false):
					n3 += 1
			return n3
		"body":
			var n4 := 0
			for k in r.body.keys():
				if r.body[k] == "lost":
					n4 += 1
			if not V.cd("illness").is_empty():
				n4 += 1
			return n4
		"pet":
			if r.pet != null:
				for b in ["collect", "hunt", "watch"]:
					if float(r.pet.bond) >= float(Game.pet_cost(b)):
						return 1
		"inv":
			if not Ext.inv_unlocked():
				return 0
			var n5 := 0
			for rc in Ext.recipes_shown():
				if rc.get("ok", false):
					n5 += 1
			return n5
	return 0


## Dodatkowe znaczki rozbudowy (doliczane w main.gd).
func xbadge(id: String) -> int:
	match id:
		"album":
			return Ext.caught().size()
		"body":
			var n := 0
			for df in Ext.deficits():
				if str(df.get("state", "")) == "open":
					n += 1
			return n
		"wagon":
			var n2 := 0
			for p in Game.run.passengers:
				if p.get("stow") != null or int(p.get("drunk", 0)) != 0 or int(p.get("fight", 0)) != 0:
					n2 += 1
			return n2
	return 0


# ================================================================ ROZBUDOWA (EXPANSION.md)

func _rx() -> Dictionary:
	var r = Game.run
	if r == null:
		return {}
	var x = r.get("x")
	return x if typeof(x) == TYPE_DICTIONARY else {}


func _station() -> int:
	return int(Game.run.station) if Game.run != null else 0


# ---------------------------------------------------------------- Wagon

func _respect_ticket(resp: float, ptv: int) -> Control:
	var t := K.ticket(true)
	var col := K.vbox(3)
	t.add_child(col)
	col.add_child(K.spread(K.head("Szacunek pasażerów"), K.data_lbl("%d/100" % int(resp), 19)))
	var fill := Pal.SNIEDZ if resp >= 40.0 else (Pal.ZLE if resp < 20.0 else Pal.INK)
	var m := K.meter(resp / 100.0, fill)
	m.tooltip_text = "Szacunek"
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	col.add_child(m)
	var perks := ["bilety ×%s" % str(snappedf(1.0 + resp / 200.0, 0.01)).replace(".", ",")]
	if resp >= 40.0:
		perks.append("szepty o zdrajcach")
	if resp >= 60.0:
		perks.append("+1 wsiadający")
		perks.append("podpowiedzi, kto kłamie")
	if bool(V.c("trade_unlocked", [], false)):
		perks.append("ceny u pasażerów ×%s" % str(snappedf(0.8 + 0.5 * resp / 100.0, 0.01)).replace(".", ","))
	if resp < 25.0:
		perks.append("więcej zdrajców (najwyżej 6)")
	col.add_child(K.ink("Daje: %s. Rośnie za pomoc, spada za wyrzucanie i ignorowanie. Punkty trasy: %d." % [", ".join(perks), ptv]))
	return t


# ---------------------------------------------------------------- Album

func _worker_xsig(w: Dictionary) -> String:
	return "%d|%s|%d%d%d" % [int(w.get("rel", 0)), str(int(w.get("talked", -1)) == _station()), int(X.xcount("notes") >= 1), int(X.xcount("ksiazka") >= 1), int(X.xcount("herbata") >= 1)]


func _worker_x(col: VBoxContainer, w: Dictionary) -> void:
	if _rx().is_empty():
		return
	var wid := int(w.id)
	var rel := float(w.get("rel", 0))
	var rl := K.hbox(8)
	var cap := K.ink("Relacja", 12, false, false)
	cap.custom_minimum_size.x = 62
	rl.add_child(cap)
	var m := K.meter(rel / 100.0, Pal.LAMPA.darkened(0.2))
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.tooltip_text = "Relacja: %d/100" % int(rel)
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	rl.add_child(m)
	rl.add_child(K.data_lbl(str(int(rel)), 17))
	col.add_child(rl)
	var fl := K.flow(6, 6)
	var talked: bool = int(w.get("talked", -1)) == _station()
	var tb := K.btn("Rozmowa", "", func(): ui.do_talk_worker(wid), "Raz na stację. Buduje relację.")
	tb.disabled = talked
	fl.add_child(tb)
	for g in [["notes", "Notes", 8], ["ksiazka", "Książka", 20], ["herbata", "Herbata", 5]]:
		var item: String = g[0]
		var gb := K.btn(g[1], "ghost", _do(func(): Ext.gift(wid, item)), "Prezent: +%d relacji" % int(g[2]))
		gb.disabled = X.xcount(item) < 1.0
		fl.add_child(gb)
	col.add_child(fl)


func _album_x(out: Array) -> void:
	if _rx().is_empty():
		return
	var caught: Array = Ext.caught()
	if caught.is_empty():
		return
	out.append(_section("x_caught_t", "Złapani zdrajcy"))
	for c in caught:
		var cid := str(c.get("id", ""))
		out.append({"key": "xc_" + cid, "sig": cid + str(c.get("name", "")), "make": func(): return _caught_row(c)})


func _caught_row(c: Dictionary) -> Control:
	var t := K.ticket(true)
	var row := K.hbox(10)
	t.add_child(row)
	if typeof(c.get("look")) == TYPE_DICTIONARY:
		row.add_child(K.portrait(c.look, 44))
	var mid := K.vbox(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(K.head(str(c.get("name", "Zdrajca"))))
	mid.add_child(K.ink("Czeka na twoją decyzję: związać, zamknąć albo puścić."))
	row.add_child(mid)
	var b := K.btn("Zdecyduj", "lamp", func(): ui.ov.show_caught())
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	return t


func _album_x_after(out: Array) -> void:
	var rx := _rx()
	if rx.is_empty():
		return
	var bound: Array = rx.get("bound", [])
	if not bound.is_empty():
		out.append(_section("x_bound_t", "Związani · %d" % bound.size()))
		var names := []
		for b in bound:
			names.append(str(b.get("name", "")))
		out.append({"key": "x_bound", "sig": ",".join(names), "make": func(): return _people_ticket(bound, "")})
	var cap := int(Ext.prison_cap())
	var prison: Array = rx.get("prison", [])
	if cap > 0 or not prison.is_empty():
		out.append(_section("x_prison_t", "Więzienie · %d/%d" % [prison.size(), cap]))
		if prison.is_empty():
			out.append(_note("x_prison_empty", "Cela jest pusta."))
		for e in prison:
			var eid = e.get("id")
			var asked: bool = int(e.get("asked", -999)) == _station()
			var sig := "%s|%s|%s" % [str(eid), str(e.get("name", "")), str(asked)]
			out.append({"key": "xp_%s" % str(eid), "sig": sig, "make": func(): return _prisoner_row(e, asked)})


func _people_ticket(list: Array, note: String) -> Control:
	var t := K.ticket()
	var col := K.vbox(6)
	t.add_child(col)
	if note != "":
		col.add_child(K.ink(note))
	var fl := K.flow(8, 6)
	for e in list:
		var v := K.vbox(1)
		if typeof(e.get("look")) == TYPE_DICTIONARY:
			v.add_child(K.portrait(e.look, 40))
		var n := K.ink(str(e.get("name", "")), 10, false, false)
		n.custom_minimum_size.x = 64
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(n)
		fl.add_child(v)
	col.add_child(fl)
	return t


func _prisoner_row(e: Dictionary, asked: bool) -> Control:
	var eid = e.get("id")
	var t := K.ticket()
	var row := K.hbox(10)
	t.add_child(row)
	if typeof(e.get("look")) == TYPE_DICTIONARY:
		row.add_child(K.portrait(e.look, 44))
	var mid := K.vbox(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(K.head(str(e.get("name", "Więzień"))))
	mid.add_child(K.ink("Przesłuchanie raz na stację. Z czasem wyjdzie na jaw, kim są zdrajcy."))
	row.add_child(mid)
	var b := K.btn("Przesłuchaj", "", func(): ui.do_interrogate(eid), "Już dziś przesłuchany." if asked else "")
	b.disabled = asked
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	return t


# ---------------------------------------------------------------- Ciało: serce, ubytki, nauka

const HEART := {"ok": "Bije", "deficit": "Brak serca", "stasis": "W stazie", "mech": "Mechaniczne serce"}


func _body_x(out: Array) -> void:
	var rx := _rx()
	if rx.is_empty():
		return
	out.append(_section("x_body_t", "Serce i ubytki"))
	var heart := str(rx.get("heart", "ok"))
	out.append({"key": "x_heart", "sig": heart, "make": func(): return _heart_row(heart)})
	var defs: Array = Ext.deficits()
	if defs.is_empty():
		out.append(_note("x_def_none", "Brak ubytków."))
	for df in defs:
		var key := str(df.get("key", ""))
		var builds: Array = Ext.builds_for(key)
		var bsig := ""
		for b in builds:
			bsig += str(b.get("ok", false)) + str(b.get("why", "")) + X.cost_sig(b.get("def", {}).get("cost", {}))
		var sig := "%s|%s|%d|%s|%d" % [str(df), bsig, int(X.xcount("fiolka_stazy")), str(_station()), int(X.xcount("plyn"))]
		out.append({"key": "x_def_" + key, "sig": sig, "make": func(): return _deficit_row(df, builds)})
	var vs := "Fiolki stazy: %s. Szkło plus płyn od biologa." % Pal.fmt(floorf(X.xcount("fiolka_stazy")))
	out.append(_note("x_vials", vs))


func _heart_row(heart: String) -> Control:
	var t := K.ticket()
	var col := K.vbox(3)
	t.add_child(col)
	var right: Control = K.ink(HEART.get(heart, heart), 12, false, false) if heart == "ok" else K.stamp(HEART.get(heart, heart))
	col.add_child(K.spread(K.head("Serce"), right))
	var txt := "Demon może zabrać serce, gdy brakuje ludzi do daniny."
	match heart:
		"deficit":
			txt = "Bez serca nie dojedziesz dalej. Fiolka stazy albo mechaniczne serce."
		"stasis":
			txt = "Staza trzyma cię przy życiu. Czekasz na mechaniczne serce."
		"mech":
			txt = "Tyka zamiast bić. Działa."
	col.add_child(K.ink(txt))
	return t


func _deficit_kind(df: Dictionary) -> String:
	var t := str(df.get("target", df.get("kind", "")))
	if t == "heart" or t == "train":
		return t
	return "body"


func _deficit_name(df: Dictionary) -> String:
	if str(df.get("label", "")) != "":
		return str(df.label)
	var part := str(df.get("part", ""))
	match _deficit_kind(df):
		"heart":
			return "Serce"
		"train":
			var d: Dictionary = Data.find_by_id(Data.train_parts, part)
			return str(d.get("name", part))
		_:
			if Data.body_parts.has(part):
				return Data.body_parts[part].name
	return part


func _deficit_row(df: Dictionary, builds: Array) -> Control:
	var key := str(df.get("key", ""))
	var state := str(df.get("state", "open"))
	var t := K.ticket(true)
	var col := K.vbox(5)
	t.add_child(col)
	var left := int(df.get("stationsLeft", X.stations_left(df.get("until") if state == "stasis" else df.get("due"))))
	var st_txt := ("Staza: %d st." % left) if state == "stasis" else ("Termin: %s" % ("ta stacja" if left <= 0 else "%d st." % left))
	var kind_txt: String = {"train": "Pociąg", "heart": "Serce", "body": "Ciało"}.get(_deficit_kind(df), "")
	col.add_child(K.spread(K.head("Ubytek: " + _deficit_name(df)), K.stamp(st_txt)))
	var info := "%s. " % kind_txt
	if state == "open":
		info += "Do terminu zamroź ubytek fiolką stazy albo zbuduj zamiennik. Inaczej "
		match _deficit_kind(df):
			"heart":
				info += "czeka cię śmierć."
			"train":
				info += "element pociągu przepadnie."
			_:
				info += "część zostanie utracona (zostanie tylko proteza)."
	else:
		info += "Ubytek jest zamrożony. Naukowiec ma czas na zamiennik."
	col.add_child(K.ink(info))
	var build = df.get("build")
	if typeof(build) == TYPE_DICTIONARY:
		var bd: Dictionary = Data.find_by_id(X.xdata().get("builds", []), str(build.get("id", "")))
		col.add_child(K.ink("Budowa: %s, zostało %d st." % [str(bd.get("name", build.get("id", ""))), int(build.get("left", 0))], 12, true))
	var meds: Dictionary = Game.run.v2.get("meds", {}) if Game.run != null and Game.run.has("v2") else {}
	var limb := str(df.get("target", "")) == "limb"
	if state == "open":
		var sb := K.btn("Stabilizuj fiolką", "lamp", _do(func(): Ext.stabilize(key)), "1 fiolka stazy")
		sb.disabled = X.xcount("fiolka_stazy") < 1.0
		var r1 := K.hbox(8)
		r1.add_child(K.grow())
		# odpowiedź autorki: krwotok po kończynie zatrzymuje w czasie maść z czarnego kwiatu
		if limb:
			var mb := K.btn("Maść z czarnego kwiatu", "lamp", _do(func(): Cond.use_med("masc_czarna")))
			mb.disabled = int(meds.get("masc_czarna", 0)) < 1
			r1.add_child(mb)
		r1.add_child(sb)
		col.add_child(r1)
	elif limb and not bool(df.get("healed", false)):
		var r2 := K.hbox(8)
		r2.add_child(K.grow())
		var wb := K.btn("Maść z wyciągu z kwiatu", "lamp", _do(func(): Cond.use_med("wyciag")))
		wb.disabled = int(meds.get("wyciag", 0)) < 1
		r2.add_child(wb)
		col.add_child(r2)
	if typeof(build) != TYPE_DICTIONARY:
		for b in builds:
			col.add_child(K.sep_line())
			col.add_child(_build_line(key, b))
	return t


func _build_line(key: String, b: Dictionary) -> Control:
	var def: Dictionary = b.get("def", {})
	var bid := str(def.get("id", ""))
	var v := K.vbox(3)
	var needs := []
	var nd: Dictionary = def.get("needs", {})
	for job in nd.keys():
		var jn: String = Data.jobs[job].name if Data.jobs.has(job) else str(job)
		needs.append("%s ≥ %d" % [jn, int(nd[job])])
	var bt := K.btn("Buduj", "", _do(func(): Ext.start_build(key, bid)), str(b.get("why", "")))
	bt.disabled = not b.get("ok", false)
	v.add_child(K.spread(K.head("%s · %d st." % [str(def.get("name", bid)), int(def.get("stations", 1))], 13), bt))
	v.add_child(K.ink("Relacje: " + ", ".join(needs)))
	v.add_child(X.xcosts(def.get("cost", {})))
	if not b.get("ok", false) and str(b.get("why", "")) != "":
		v.add_child(K.lbl(str(b.why), 12, Pal.KREW, "maszyna", true))
	return v


# ---------------------------------------------------------------- Ekwipunek

func _inv() -> Array:
	var out := []
	# Prompt 27: bez półki pod grą; zapasy z dawnej półki są tutaj, także przed otwarciem ekwipunku
	var mats := {}
	for k in Data.resource_bar:
		if float(Game.run.items.get(k, 0)) >= 1.0:
			mats[k] = floorf(float(Game.run.items[k]))
	var open: bool = Ext.inv_unlocked()
	if open:
		# Prompt 18: materiały, jedzenie i części (bez miejsc w ekwipunku)
		for k in Data.x.get("materials", {}).keys():
			if float(Game.run.items.get(k, 0)) >= 1.0:
				mats[k] = floorf(float(Game.run.items[k]))
		var rx := _rx()
		var inv: Dictionary = rx.get("inv", {})
		var slots := int(Ext.inv_slots())
		out.append({"key": "inv_slots", "sig": "%s|%d" % [str(inv), slots], "make": func(): return _slots_ticket(inv, slots)})
	if not mats.is_empty():
		out.append(_section("inv_mat_t", "Zapasy"))
		out.append({"key": "inv_mats", "sig": str(mats), "make": func(): return _mats_ticket(mats)})
	if not open:
		return out
	out.append(_section("inv_rc_t", "Łączenie"))
	for rc in Ext.recipes_shown():
		var def: Dictionary = rc.get("def", {})
		var sig := "%s|%s|%s|%s" % [str(def.get("id", "")), str(rc.get("ok", false)), str(rc.get("why", "")), X.cost_sig(def.get("in", {}))]
		out.append({"key": "rc_" + str(def.get("id", "")), "sig": sig, "make": func(): return _recipe_row(rc)})
	var deck: Array = Ext.deck()
	out.append(_section("inv_deck_t", "Talia · %d/40" % deck.size()))
	out.append({"key": "deck", "sig": "%d|%d" % [deck.size(), deck.hash()], "make": func(): return _deck_ticket(deck)})
	var known: Array = Ext.places_known()
	out.append(_section("inv_atlas_t", "Atlas · %d miejsc" % known.size()))
	out.append({"key": "atlas", "sig": str(known.size()), "make": func(): return _atlas(known)})
	return out


func _slots_ticket(inv: Dictionary, slots: int) -> Control:
	var t := K.ticket(true)
	var col := K.vbox(6)
	t.add_child(col)
	var used := 0
	for k in inv.keys():
		if float(inv[k]) > 0.0:
			used += 1
	col.add_child(K.spread(K.head("Miejsca w ekwipunku"), K.data_lbl("%d/%d" % [used, slots], 19)))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	var shown := 0
	for k in inv.keys():
		if float(inv[k]) <= 0.0:
			continue
		var cell := K.panel(Pal.PAPIER_3, 2, 2, 1, Pal.INK_2)
		cell.custom_minimum_size = Vector2(66, 66)
		cell.tooltip_text = X.xname(k)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		var v := K.vbox(0)
		var ic := K.icon(k, 34)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var n := K.data_lbl(Pal.fmt(floorf(float(inv[k]))), 17)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		var nm := K.lbl(X.xname(k), 9, Pal.INK_2)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.custom_minimum_size.x = 60
		v.add_child(nm)
		cell.add_child(v)
		grid.add_child(cell)
		shown += 1
	for i in maxi(0, slots - shown):
		var empty := K.panel(Color(0, 0, 0, 0.06), 2, 2, 1, Color(Pal.TUSZ_2, 0.4))
		empty.custom_minimum_size = Vector2(66, 66)
		grid.add_child(empty)
	col.add_child(grid)
	return t


func _mats_ticket(mats: Dictionary) -> Control:
	var t := K.ticket(true)
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for k in mats.keys():
		var cell := K.panel(Pal.PAPIER_3, 2, 2, 1, Pal.INK_2)
		cell.custom_minimum_size = Vector2(56, 56)
		cell.tooltip_text = X.xname(k)
		cell.mouse_filter = Control.MOUSE_FILTER_STOP
		var v := K.vbox(0)
		if Data.items.has(k):
			var ic := K.icon(k, 18)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(ic)
		var n := K.data_lbl(Pal.fmt(mats[k]), 16)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		var nm := K.lbl(X.xname(k), 9, Pal.INK_2)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.custom_minimum_size.x = 52
		v.add_child(nm)
		cell.add_child(v)
		grid.add_child(cell)
	t.add_child(grid)
	return t


func _recipe_row(rc: Dictionary) -> Control:
	var def: Dictionary = rc.get("def", {})
	var rid := str(def.get("id", ""))
	var outs := []
	var o: Dictionary = def.get("out", {})
	for k in o.keys():
		outs.append("%s ×%d" % [X.xname(k), int(o[k])])
	var desc := "Daje: " + ", ".join(outs)
	var extras := []
	var nd = def.get("needs")
	if typeof(nd) == TYPE_DICTIONARY and nd.has("job"):
		var jn: String = Data.jobs[nd.job].name if Data.jobs.has(nd.job) else str(nd.job)
		extras.append(K.ink("Wymaga: %s w Albumie, relacja ≥ %d" % [jn, int(nd.get("rel", 0))], 12, true))
	if not rc.get("ok", false) and str(rc.get("why", "")) != "":
		extras.append(K.lbl(str(rc.why), 12, Pal.KREW, "maszyna", true))
	var b := K.btn("Połącz", "", _do(func(): Ext.combine(rid)), str(rc.get("why", "")))
	b.disabled = not rc.get("ok", false)
	var t := upgrade_row(str(def.get("name", rid)), 0, 1, desc, X.xcosts(def.get("in", {})), b, extras)
	var head_row: HBoxContainer = t.get_child(0).get_child(0).get_child(0)
	for k in o.keys():
		head_row.add_child(K.icon(k, 16))
		head_row.move_child(head_row.get_child(head_row.get_child_count() - 1), 0)
		break
	return t


func _deck_ticket(deck: Array) -> Control:
	var t := K.ticket()
	var col := K.vbox(8)
	t.add_child(col)
	col.add_child(K.ink("Oddany pasażer staje się kartą. Talia przetrwa śmierć (najwyżej 40)."))
	if deck.is_empty():
		col.add_child(K.ink("Talia jest pusta.", 12, true))
		return t
	var sorted := deck.duplicate()
	sorted.sort_custom(func(a, b): return str(a.get("faction", "")) < str(b.get("faction", "")))
	var fl := K.flow(6, 6)
	for c in sorted:
		fl.add_child(X.card_widget(c, Callable(), 96.0))
	col.add_child(fl)
	return t


func _atlas(known: Array) -> Control:
	var v := K.vbox(8)
	if known.is_empty():
		var t0 := K.ticket()
		t0.add_child(K.ink("Rozmawiaj z pasażerami, żeby poznać ich frakcje."))
		v.add_child(t0)
		return v
	var lore: Dictionary = X.content().get("factionLore", {})
	for f in X.xdata().get("factions", []):
		var mine := []
		for pl in known:
			var pd := X.place(pl)
			if str(pd.get("faction", "")) == f.id:
				mine.append(pd)
		if mine.is_empty():
			continue
		var t := K.ticket()
		var col := K.vbox(3)
		t.add_child(col)
		var hd := K.hbox(8)
		var sw := ColorRect.new()
		sw.color = Color(str(f.color))
		sw.custom_minimum_size = Vector2(14, 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hd.add_child(sw)
		hd.add_child(K.head("%s · %d" % [f.name, mine.size()]))
		var ab := X.ability(f.id)
		hd.tooltip_text = "Na kartach: %s. %s" % [ab.get("name", ""), ab.get("desc", "")]
		hd.mouse_filter = Control.MOUSE_FILTER_STOP
		col.add_child(hd)
		var ll: Array = lore.get(f.id, [])
		if not ll.is_empty():
			col.add_child(K.lbl(str(ll[0]), 12, Pal.INK, "maszyna", true))
		for pd in mine:
			var tp := "miasto" if str(pd.get("type", "")) == "miasto" else "wieś"
			col.add_child(K.ink("• %s (%s): %s" % [str(pd.get("name", "")), tp, str(pd.get("where", ""))]))
		v.add_child(t)
	return v



# ================================================================ POMOC (Prompt 5)

## Prośby pasażerów: z Cond.helps(), a dopóki go nie ma, z próśb w wagonie.
func _helps() -> Array:
	if V.cond() != null and V.cond().has_method("helps"):
		return V.ca("helps")
	var out := []
	var r = Game.run
	if r == null:
		return out
	for p in r.passengers:
		var need = p.get("need")
		if need == null:
			continue
		out.append({"pid": int(p.id), "name": str(p.name), "look": p.look, "wagon": int(p.get("wagon", 0)),
			"item": str(need.item), "itemName": V.item_name(str(need.item)), "n": int(need.n), "have": _cnt(str(need.item)),
			"line": str(p.get("needLine", "")), "t": float(need.get("t", 0.0))})
	return out


func _help() -> Array:
	var out := []
	out.append(_note("h_intro", "Prośby pasażerów."))
	var list := _helps()
	for h in list:
		var pid := int(h.get("pid", 0))
		var sig := "%d|%s|%d|%d|%d" % [pid, str(h.get("item", "")), int(h.get("n", 0)), int(floor(float(h.get("have", 0.0)))), int(float(h.get("t", 0.0)) / 5.0)]
		out.append({"key": "h%d" % pid, "sig": sig, "make": func(): return _help_row(h)})
	if list.is_empty():
		out.append(_note("h_empty", "Nikt o nic nie prosi."))
	return out


func _help_row(h: Dictionary) -> Control:
	var pid := int(h.get("pid", 0))
	var item := str(h.get("item", ""))
	var n := int(h.get("n", 0))
	var have := float(h.get("have", 0.0))
	var t := K.ticket()
	var row := K.hbox(10)
	t.add_child(row)
	if typeof(h.get("look")) == TYPE_DICTIONARY:
		var por := K.portrait(h.look, 44)
		por.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(por)
	var mid := K.vbox(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(K.head(str(h.get("name", ""))))
	var wtxt := "wagon %d" % (int(h.get("wagon", 0)) + 1)
	var tl := float(h.get("t", 0.0))
	if tl > 0.0:
		wtxt += " · czeka jeszcze %d s" % int(ceil(tl))
	mid.add_child(K.ink(wtxt))
	var nl := K.hbox(4)
	nl.add_child(K.tag("Prosi", "warn"))
	if item != "":
		nl.add_child(K.icon(item, 14))
	nl.add_child(K.ink("%s ×%d · masz %s" % [str(h.get("itemName", V.item_name(item))), n, Pal.fmt(floorf(have))]))
	mid.add_child(nl)
	if str(h.get("line", "")) != "":
		mid.add_child(K.ink("„%s”" % str(h.line)))
	row.add_child(mid)
	var btns := K.vbox(4)
	btns.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var give := K.btn("Daj", "lamp", _do(func(): Game.give_need(pid)), "Oddaj: %s ×%d" % [str(h.get("itemName", item)), n])
	give.disabled = have < float(n)
	btns.add_child(give)
	btns.add_child(K.btn("Porozmawiaj", "ghost", func(): ui.open_dialog(pid), "Rozmowa na dole ekranu."))
	row.add_child(btns)
	return t
