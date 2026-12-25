extends Control
## HUD wersji 0.2 nad sceną wagonu (V2.md §6): miejsca i wagony, cykl, choroba,
## sloty kasownika, autokliker, turbo, pech, skróty do dziennika, kartek, drona i handlu,
## nakładka QTE omdlenia oraz open(what) dla nakładek z treścią.
## Main dodaje go nad sceną: preload("res://scenes/ui/v2_hud.gd").new(main).

const K = preload("res://scenes/ui/theme_kit.gd")
const V = preload("res://scenes/ui/v2_kit.gd")
const S = preload("res://scenes/ui/v2_sections.gd")
const T = preload("res://scenes/ui/v2_tree.gd")
const QteScript = preload("res://scenes/ui/v2_qte.gd")
const SceneScript = preload("res://scenes/ui/v2_scene.gd")
const WakeLine = preload("res://scenes/ui/lobby_wake.gd")
const HandsScript = preload("res://scenes/ui/punch_hands.gd")
const TornNote = preload("res://scenes/ui/torn_note.gd")

const TITLES := {
	"mirror": "Lustro", "cabinet": "Apteczka", "journal": "Dziennik", "trade": "Handel", "tree": "Drzewko ulepszeń",
	"furnace": "Piec", "lab": "Laboratorium", "drone": "Dron", "notes": "Kartki", "monitor": "Monitor",
	"ally": "Sojusznik",
}
const LOC_NAMES := {"wagon": "Wagon", "pokoj": "Pokój", "toaleta": "Toaleta"}
const ROOM_TIP_OPEN := "Twój pokój: łóżko, dziennik, twój zwierzak"
const ROOM_TIP_LOCKED := "Pokój zamknięty"

var ui
var _t := 0.0

# miejsca
var _loc: PanelContainer
var _prev: Button
var _wagon_btn: Button
var _next: Button
var _room_btn: Button
var _room_open := true
var _worker := false
var _room_pulse := 0.0
static var _bed_tex: Texture2D
var _wc_btn: Button
var _ctx: HBoxContainer
var _ctx_key := ""
var _turbo_tag: Label
var _slow_tag: Label
var _status_row2: HBoxContainer
# stan
var _cycle_lbl: Label
var _energy_lbl: Label
var _energy_bar: Control
## autorka: przy 100 s na pasku fioletowe światło, potem pasek od 0
var _en_flash := 0.0
const EN_FLASH := 0.9
var _ill_btn: Button
var _pech_lbl: Label
# prawa kolumna
var _right: VBoxContainer
var _punch_chip: PanelContainer
var _punch_lbl: Label
var _punch_led: ColorRect
var _punch_slots: HBoxContainer
var _auto_btn: Button
var _turbo_btn: Button
var _quick: HFlowContainer
var _q_journal: Button
var _q_notes: Button
var _q_drone: Button
var _q_trade: Button
# Prompt 16: dziennik w prawym dolnym rogu (klik albo P)
var _book: Button
## Prompt 28: osobna grafika kasowania (ręce)
var hands: Control
var _hands_look := {}
static var _book_tex: Texture2D
var jcat := "fabula"
var ally_pid := -1
var _info_open := {}
# QTE i nakładki
var _qte_layer: CanvasLayer
var qte
var _modal := {}
var _fallback: Control
# scena fabularna (naukowiec) i karteczka z kieszeni
var _scene_layer: CanvasLayer
var scene_ov
var _pending_note := {}
var _ally_say := {}   # zdanie nowego sojusznika czeka, aż gracz zamknie dziennik (pasek mowy jest pod nakładką)
var note_root: Control
var _note_info := {}
var _note_step := ""
var _note_body: VBoxContainer
var _note_btns: HBoxContainer
var tut_lbl: Label


func _init(main = null) -> void:
	ui = main
	name = "V2Hud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build_loc()
	_build_right()
	_build_book()
	_build_hands()
	_build_tutorial()
	_qte_layer = CanvasLayer.new()
	_qte_layer.layer = 2
	add_child(_qte_layer)
	qte = QteScript.new()
	if ui is Control and ui.theme != null:
		qte.theme = ui.theme
	_qte_layer.add_child(qte)
	_scene_layer = CanvasLayer.new()
	_scene_layer.layer = 3
	add_child(_scene_layer)
	scene_ov = SceneScript.new()
	if ui is Control and ui.theme != null:
		scene_ov.theme = ui.theme
	_scene_layer.add_child(scene_ov)
	Bus.v2_event.connect(_on_v2)
	_update(true)


# ================================================================ budowa

## Prompt 22: napis na dole ekranu w jasnym morskim kolorze z czarną obwódką, dopóki gracz nie podniesie kartki 1.
func _build_tutorial() -> void:
	tut_lbl = K.lbl("", 18, Pal.MORSKI)
	tut_lbl.name = "TutorialCaption"
	tut_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tut_lbl.add_theme_color_override("font_outline_color", Pal.CZERN)
	tut_lbl.add_theme_constant_override("outline_size", 6)
	tut_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tut_lbl.offset_top = -46
	tut_lbl.offset_bottom = -18
	tut_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tut_lbl.visible = false
	add_child(tut_lbl)


func _tutorial_update(playing: bool) -> void:
	if tut_lbl == null:
		return
	var on := playing and Cond.tutorial_on()
	var sp_vis: bool = ui != null and ui.get("_speech") != null and ui._speech.visible
	# życie 0: napis, jak się co klika, zmienia się i stoi nad paskiem z czyimiś słowami (nie znika pod nim)
	var l0 := Cond.life0()
	tut_lbl.visible = on and (not sp_vis or l0)
	if on:
		var t := Cond.tutorial_text()
		if tut_lbl.text != t:
			tut_lbl.text = t
	var lift := 0.0
	if on and sp_vis and l0:
		lift = maxf(0.0, size.y - (ui._speech.get_global_rect().position.y - global_position.y)) + 6.0
	tut_lbl.offset_top = -46.0 - lift
	tut_lbl.offset_bottom = -18.0 - lift


## Górna tabliczka: miejsca (pokój ◄ wagony ► toaleta), pod nimi stan konduktora, potem przyciski miejsca.
func _build_loc() -> void:
	_loc = V.chip(6, 4)
	_loc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_loc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_loc.offset_top = 8
	_loc.mouse_filter = Control.MOUSE_FILTER_STOP
	var col := K.vbox(4)
	_loc.add_child(col)
	var row := K.hbox(3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	_prev = V.hbtn("◀", func(): _step_wagon(-1), "W lewo [Q]")
	_wagon_btn = V.hbtn("Wagon", func(): V.c("go", ["wagon"]), "Wagon pasażerów")
	_next = V.hbtn("▶", func(): _step_wagon(1), "W prawo [E]")
	_room_btn = V.hbtn("[%s]" % _key("pokoj", "K"), func(): V.c("go", ["pokoj"]), ROOM_TIP_OPEN)
	_room_btn.icon = bed_icon()
	_room_btn.expand_icon = false
	_room_btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_room_btn.add_theme_constant_override("h_separation", 5)
	_wc_btn = V.hbtn("Toaleta", func(): V.c("go", ["toaleta"]), "Lustro i apteczka [%s]" % _key("toaleta", "O"))
	for b in [_prev, _wagon_btn, _next, _room_btn, _wc_btn]:
		row.add_child(b)
	_ctx = K.hbox(3)
	_ctx.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_ctx)
	add_child(_loc)


## Stan: cykl, a pod spodem choroba, pech, energia i turbo.
func _build_status() -> Control:
	var chip := V.chip(7, 4)
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	var col := K.vbox(3)
	chip.add_child(col)
	var sr := K.hbox(6)
	col.add_child(sr)
	var sr2 := K.hbox(6)
	col.add_child(sr2)
	_cycle_lbl = K.lbl("Koniec cyklu", 16, Pal.KARTON_3, "dane")
	_cycle_lbl.tooltip_text = "Cykl"
	_cycle_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	_cycle_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sr.add_child(_cycle_lbl)
	_ill_btn = V.hbtn("", func(): open("cabinet"), "Choroba")
	_ill_btn.visible = false
	sr2.add_child(_ill_btn)
	_pech_lbl = K.lbl("", 11, Pal.ZLE, "maszyna_b")
	_pech_lbl.visible = false
	_pech_lbl.tooltip_text = "Pech"
	_pech_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	_pech_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sr2.add_child(_pech_lbl)
	# autorka: energia to pasek do 100 s
	var eb := K.hbox(5)
	eb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_energy_lbl = K.lbl("Energia", 11, Pal.LILIA, "maszyna_b")
	_energy_lbl.tooltip_text = "Energia"
	_energy_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
	_energy_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eb.add_child(_energy_lbl)
	_energy_bar = K.meter(0.0, Pal.FIOLET)
	_energy_bar.back = Pal.SCIANA_3
	_energy_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_energy_bar.custom_minimum_size = Vector2(72, 7)
	eb.add_child(_energy_bar)
	sr2.add_child(eb)
	_turbo_tag = K.lbl("×3", 13, Pal.KARTON_3, "maszyna_b")
	_turbo_tag.tooltip_text = "Przyspieszenie [T]"
	_turbo_tag.mouse_filter = Control.MOUSE_FILTER_STOP
	_turbo_tag.visible = false
	_turbo_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sr2.add_child(_turbo_tag)
	# Zwolnienie Z (autorka, 25 grudnia): sama litera klawisza, dopóki zwolnienie trwa
	_slow_tag = K.lbl("Z", 13, Pal.KARTON_3, "maszyna_b")
	_slow_tag.tooltip_text = "Zwolnienie [Z]"
	_slow_tag.mouse_filter = Control.MOUSE_FILTER_STOP
	_slow_tag.visible = false
	_slow_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sr2.add_child(_slow_tag)
	_status_row2 = sr2
	return chip


## Prawy górny róg: kasownik, autokliker, turbo i skróty. Mały, żeby nie zasłaniać drzwi i pasażerów.
func _build_right() -> void:
	_right = K.vbox(4)
	_right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_right.offset_right = -10
	_right.offset_top = 80
	_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.custom_minimum_size = Vector2(150, 0)
	_right.add_child(_build_status())
	# kasownik
	_punch_chip = V.chip(7, 3)
	_punch_chip.mouse_filter = Control.MOUSE_FILTER_STOP
	_punch_chip.tooltip_text = "Kasownik"
	var pv := K.vbox(2)
	_punch_lbl = K.lbl("Kasownik 3,0 s", 11, Pal.KARTON_2)
	var prow := K.hbox(5)
	prow.add_child(_punch_lbl)
	# Prompt 7: dioda kasownika po skasowaniu biletu (czerwona / zielona / żółta)
	_punch_led = ColorRect.new()
	_punch_led.custom_minimum_size = Vector2(7, 7)
	_punch_led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_punch_led.color = Pal.SCIANA_3
	_punch_led.tooltip_text = "Dioda"
	_punch_led.mouse_filter = Control.MOUSE_FILTER_PASS
	prow.add_child(_punch_led)
	pv.add_child(prow)
	_punch_slots = K.hbox(3)
	pv.add_child(_punch_slots)
	_punch_chip.add_child(pv)
	_right.add_child(_punch_chip)
	_punch_chip.visible = false   # autorka: kasownik widać nad głowami pasażerów i na maszynce, nie w panelu
	# autokliker i turbo
	_auto_btn = V.hbtn("Auto", func():
		V.c("toggle_auto")
		_update(true), "Autokliker")
	_right.add_child(_auto_btn)
	_turbo_btn = V.hbtn("Przyspieszenie  [T]", func():
		V.c("toggle_turbo")
		_update(true), "Przyspieszenie [T]")
	_right.add_child(_turbo_btn)
	# skróty
	_quick = K.flow(3, 3)
	_q_journal = V.hbtn("Dziennik", func(): open("journal"), "Dziennik [P]")
	_q_notes = V.hbtn("Kartki", func(): open("notes"), "Znalezione kartki")
	_q_drone = V.hbtn("Dron", func(): open("drone"), "Zwiad następnych stacji")
	_q_trade = V.hbtn("Handlarz", func(): open("trade"), "Handlarz jest na tym postoju")
	for b in [_q_journal, _q_notes, _q_drone, _q_trade]:
		_quick.add_child(b)
	_right.add_child(_quick)
	for c in _right.get_children():
		c.size_flags_horizontal = Control.SIZE_FILL
	add_child(_right)


# ================================================================ aktualizacja

## Pasek energii przy 100 s: pełny z fioletowym światłem, które gaśnie; potem pasek liczy od 0.
func _tick_energy(delta: float) -> void:
	if _energy_bar == null or _en_flash <= 0.0:
		return
	_en_flash = maxf(0.0, _en_flash - delta)
	var k := _en_flash / EN_FLASH
	_energy_bar.glow = k
	if _en_flash <= 0.0:
		_t = 0.0
	else:
		_energy_bar.frac = 1.0
	_energy_bar.queue_redraw()


func _process(delta: float) -> void:
	_t -= delta
	var fd := V.cd("faint")
	if qte != null:
		var paused := get_tree().paused or _main_paused()
		if paused:
			qte.visible = false
		else:
			qte.set_state(fd if V.run_ok() else {})
	if scene_ov != null:
		var sc := V.cd("scene") if V.run_ok() else {}
		scene_ov.set_scene(sc)
		if get_tree().paused or _main_paused():
			scene_ov.visible = false
		if sc.is_empty() and not _pending_note.is_empty():
			var pn := _pending_note
			_pending_note = {}
			show_note(pn)
	_ally_say_flush()
	_update_punch()
	_pulse_room(delta)
	_tick_energy(delta)
	_bn_tick(delta)
	_jnew_tick(delta)
	if _t > 0.0:
		return
	_t = 0.2
	_update(false)
	_pet_watch()
	_refresh_modal(false)
	if not _modal.is_empty() and _modal.what in ["furnace", "lab"]:
		S.machine_update(_modal.content, "piec" if _modal.what == "furnace" else "lab")


## Zdanie nowego sojusznika na pasku mowy, gdy nic go nie zasłania (dziennik, pauza) i nie trwa rozmowa w okienku.
func _ally_say_flush() -> void:
	if _ally_say.is_empty():
		return
	if ui == null or not ui.has_method("show_speech") or not V.run_ok():
		_ally_say = {}
		return
	if (ui.has_method("overlay_visible") and ui.overlay_visible()) or (ui.has_method("dialog_open") and ui.dialog_open()) \
			or (is_inside_tree() and get_tree().paused) or _main_paused():
		return
	var s := _ally_say
	_ally_say = {}
	if Cond.journal_pax_open():
		s.save = true
	ui.show_speech(s)


func _main_paused() -> bool:
	if ui == null:
		return false
	if ui.has_method("is_paused"):
		return bool(ui.is_paused())
	var mode = ui.get("mode")
	if mode != null and str(mode) != "game":
		return true
	for k in ["pause", "_settings"]:
		var s = ui.get(k)
		if s is CanvasItem and is_instance_valid(s) and s.visible:
			return true
	return false


func _update(_force: bool) -> void:
	var ok := V.run_ok()
	var playing: bool = ok and Game.run.phase != "tunnel"
	_loc.visible = playing
	_right.visible = playing
	_tutorial_update(playing)
	if not ok:
		return
	var vv := V.v2view()
	var loc := str(V.c("location", [], vv.get("location", "wagon")))
	var w := int(V.c("wagon", [], vv.get("wagon", 0)))
	var n := maxi(1, int(V.c("wagons", [], vv.get("wagons", 1))))
	var in_wagon := loc == "wagon"
	# miejsca
	_prev.visible = true
	_next.visible = true
	_prev.disabled = loc == "pokoj"
	_next.disabled = loc == "toaleta"
	var info: Array = vv.get("wagonInfo", [])
	_prev.text = "◀" + _side_mark(info, 0, w - 1)
	_next.text = _side_mark(info, w + 1, n - 1) + "▶"
	_room_open = V.cb("room_open", [], bool(vv.get("roomOpen", true)))
	_worker = V.cb("worker_stop", [], bool(vv.get("workerStop", false)))
	var to_room := ("Pokój [Q]" if _room_open else "Pokój zamknięty do dłuższego postoju")
	_prev.tooltip_text = (to_room if in_wagon and w == 0 else "W lewo [Q]") + _side_tip(info, 0, w - 1)
	_set_text(_room_btn, "[%s]" % _key("pokoj", "K"))
	_room_btn.tooltip_text = ("%s [%s]" % [ROOM_TIP_OPEN, _key("pokoj", "K")]) if (_room_open or loc == "pokoj") else ROOM_TIP_LOCKED
	if _worker and loc != "pokoj":
		_room_btn.tooltip_text = "Pokój otwarty [%s]" % _key("pokoj", "K")
	_next.tooltip_text = ("Toaleta [E]" if in_wagon and w == n - 1 else "W prawo [E]") + _side_tip(info, w + 1, n - 1)
	if not in_wagon:
		_prev.text = "◀"
		_next.text = "▶"
	var wt := ("Wagon %d/%d" % [w + 1, n]) if n > 1 else "Wagon"
	_set_text(_wagon_btn, wt if in_wagon else "◀ Wagon")
	_mark(_wagon_btn, in_wagon)
	_mark(_room_btn, loc == "pokoj")
	_mark(_wc_btn, loc == "toaleta")
	_ctx_update(loc, vv)
	var turbo := V.cb("turbo", [], bool(vv.get("turbo", {}).get("on", false)) if typeof(vv.get("turbo")) == TYPE_DICTIONARY else false)
	_turbo_tag.visible = turbo
	# zwolnienie: przy stole demona czas i tak stoi
	var sl = vv.get("slow")
	var slow_on: bool = V.cb("slow_active", [], typeof(sl) == TYPE_DICTIONARY and bool(sl.get("on", false))) and str(Game.run.phase) != "demon"
	_slow_tag.visible = slow_on
	if slow_on:
		var zk := _key("zwolnienie", "Z")
		_set_lbl(_slow_tag, zk)
		_slow_tag.tooltip_text = "Zwolnienie [%s]" % zk
	# stan
	var cyc := int(V.c("cycle", [], vv.get("cycle", 0)))
	_set_lbl(_cycle_lbl, "Cykl %d" % cyc if cyc > 0 else "Koniec cyklu")
	# autorka, 18 grudnia: bez podpisanych stanów (cykl, choroba, pech) i bez kasownika w panelu
	_cycle_lbl.visible = false
	# paska „Siły” nie ma (autorka): zmęczenie widać tylko po rozmyciu ekranu
	var en := int(V.c("energy", [], vv.get("energy", 0)))
	_energy_lbl.tooltip_text = "Energia %d s" % en
	if _en_flash <= 0.0:
		_energy_bar.frac = float(en) / float(maxi(1, int(V.c("energy_full", [], 100))))
		_energy_bar.queue_redraw()
	var il := V.cd("illness")
	_ill_btn.visible = false
	if not il.is_empty():
		var nm := str(il.get("name", "Choroba")) if bool(il.get("known", false)) else "Coś ci jest"
		_set_text(_ill_btn, nm.get_slice(" ", 0) if bool(il.get("known", false)) else nm)
		_ill_btn.tooltip_text = "%s" % nm
		_ill_btn.add_theme_color_override("font_color", Pal.ZLE)
	var lk := V.cd("luck")
	var pech := float(lk.get("pech", vv.get("pech", 0.0)))
	_pech_lbl.visible = false
	if pech > 0.0:
		var pt := float(lk.get("pechT", 0.0))
		_set_lbl(_pech_lbl, "Pech" + (" %s" % V.sec(pt) if pt > 0.0 else ""))
		_pech_lbl.tooltip_text = "Pech: −%s" % V.pct(pech)
	_status_row2.visible = true   # energia z biletów jest zawsze widoczna
	# kasownik
	var slots := maxi(1, int(V.c("punch_slots", [], 1)))
	_set_lbl(_punch_lbl, "Kasownik %s%s" % [V.sec(V.cf("punch_dur", [], 3.0)), (" · ×%d" % slots) if slots > 1 else ""])
	if _punch_slots.get_child_count() != slots:
		for c in _punch_slots.get_children():
			_punch_slots.remove_child(c)
			c.queue_free()
		for i in slots:
			var m = K.meter(0.0, Pal.KARTON_3)
			m.back = Pal.SCIANA_3
			m.custom_minimum_size = Vector2(clampf(130.0 / slots, 18.0, 130.0), 6)
			m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_punch_slots.add_child(m)
	_punch_chip.visible = false
	var led := String(V.c("led_state", [], ""))
	var lc: Color = {"red": Color("#d8454f"), "green": Color("#5ccf7c"), "yellow": Color("#e7cf55")}.get(led, Pal.SCIANA_3)  # KEEP_COLOR: dioda
	if _punch_led.color != lc:
		_punch_led.color = lc
	# autokliker i turbo
	var au = vv.get("auto")
	var auto_unlocked := V.cb("auto_unlocked", [], V.cf("auto_rate") > 0.0 or (typeof(au) == TYPE_DICTIONARY and bool(au.get("unlocked", false))))
	_auto_btn.visible = auto_unlocked
	if auto_unlocked:
		var on := V.cb("auto_on")
		_set_text(_auto_btn, "Autoklik %s/s: %s" % [Pal.fmt(V.cf("auto_rate")), "wł." if on else "wył."])
		_mark(_auto_btn, on)
	var tu := V.cb("turbo_unlocked")
	_turbo_btn.visible = tu
	if tu:
		var tm := "×" + Pal.fmt(V.cf("turbo_mul"))
		_set_text(_turbo_btn, ("Przyspieszenie %s: wł.  [T]" % tm if turbo else "Przyspieszenie %s  [T]" % tm))
		_mark(_turbo_btn, turbo)
	# skróty
	# Prompt 16: dziennik otwiera się z prawego dolnego rogu; kartki przed dziennikiem mają własny skrót
	var has_j := V.cb("journal_unlocked", [], bool(vv.get("journal", false)))
	_q_journal.visible = false
	# Prompt 27: kartki przed dziennikiem czyta się w pokoju (przycisk „Kartki”), bez skrótu z boku
	_q_notes.visible = false
	_book.visible = has_j and playing and str(Game.run.phase) != "demon"
	if has_j:
		var fresh: bool = bool(V.c("journal_has_new", [], false))
		# Prompt 27: dziennik to ikona w prawym dolnym rogu (kropka = coś nowego)
		_set_text(_book, ("• %s" if fresh else "%s") % _key("dziennik", "P"))
		_book.tooltip_text = "Dziennik [%s]" % _key("dziennik", "P")
	# autorka: dron ma sens tylko, gdy pociąg stoi na peronie
	_q_drone.visible = V.cb("drone_unlocked") and str(Game.run.phase) == "stop"
	_q_drone.text = "Dron •" if V.cb("drone_ready") else "Dron"
	_q_trade.visible = V.cb("trade_open")


func _update_punch() -> void:
	if _punch_slots == null or not V.run_ok():
		return
	var list := V.ca("punching")
	var i := 0
	for m in _punch_slots.get_children():
		var fr := 0.0
		if i < list.size():
			var e: Dictionary = list[i]
			if e.has("frac"):
				fr = float(e.frac)
			else:
				fr = float(e.get("t", 0.0)) / maxf(0.001, float(e.get("dur", 1.0)))
		fr = clampf(fr, 0.0, 1.0)
		if absf(m.frac - fr) > 0.001:
			m.frac = fr
			m.queue_redraw()
		i += 1
	# Prompt 28: ręce przy kasowaniu; po skasowaniu chwilę widać dziurkę i diodę
	if hands != null:
		var led := String(V.c("led_state", [], ""))
		var show: bool = (not list.is_empty() or led != "") and str(V.c("location", [], "wagon")) == "wagon" and Game.run.phase != "tunnel"
		hands.visible = show
		if show:
			var f := 1.0
			if not list.is_empty():
				var e0: Dictionary = list[0]
				f = float(e0.frac) if e0.has("frac") else float(e0.get("t", 0.0)) / maxf(0.001, float(e0.get("dur", 1.0)))
				var pp: Dictionary = Ext._passenger(e0.get("pid", -1))
				if not pp.is_empty():
					_hands_look = pp.get("look", {})
			if hands.no_device != Cond.device_apart():
				hands.no_device = Cond.device_apart()
				hands.queue_redraw()
			hands.set_state(f, led if list.is_empty() else "", list.is_empty(), _hands_look)


func _ctx_update(loc: String, vv: Dictionary) -> void:
	var resting := V.cb("resting", [], bool(vv.get("resting", false)))
	var key := "%s|%s|%s|%s|%s|%s" % [loc, str(resting), str(V.cb("journal_unlocked")), S.pet_name_or("-") if Game.run != null and Game.run.get("pet") != null else "",
		Cond.body_item("hunger"), Cond.body_item("thirst")] + "|" + str(V.cb("quiet_ok"))
	if key == _ctx_key:
		return
	_ctx_key = key
	for c in _ctx.get_children():
		_ctx.remove_child(c)
		c.queue_free()
	match loc:
		"pokoj":
			var b := V.hbtn("Wstań" if resting else "Połóż się", func():
				V.c("rest")
				_ctx_key = ""
				_update(true), "Odpoczynek")
			_ctx.add_child(b)
			# autorka (24 grudnia): chwila ciszy na dłuższym postoju
			if V.cb("quiet_ok"):
				_ctx.add_child(V.hbtn("Popatrz przez okno", _quiet, "Chwila ciszy"))
			# Prompt 27: zwierzak (dawna zakładka) jest w pokoju
			if Game.run != null and Game.run.get("pet") != null:
				_ctx.add_child(V.hbtn(S.pet_name_or("Zwierzak"), func():
					if ui != null and ui.has_method("set_tab"):
						ui.set_tab("pet"), "Zwierzak"))
			if not V.cb("journal_unlocked"):
				_ctx.add_child(V.hbtn("Kartki", func(): open("notes")))
			# autorka (18 grudnia): głód i pragnienie; jedzenie i picie z ekwipunku
			if Cond.body_on() and Cond.body_item("hunger") != "":
				_ctx.add_child(V.hbtn("Zjedz", _body_use.bind("hunger"), Data.item_name(Cond.body_item("hunger"))))
			if Cond.body_on() and Cond.body_item("thirst") != "":
				_ctx.add_child(V.hbtn("Wypij", _body_use.bind("thirst"), Data.item_name(Cond.body_item("thirst"))))
		"toaleta":
			_ctx.add_child(V.hbtn("Lustro", func(): open("mirror")))
			_ctx.add_child(V.hbtn("Apteczka", func(): open("cabinet")))
			if Cond.cold_open():
				_ctx.add_child(V.hbtn("Chłodnia", func():
					Cond.cold_found()
					Cond.curio_try("cold")
					ui.ov.show_cold()))
	_ctx.visible = _ctx.get_child_count() > 0


## Chwila ciszy: gra stoi, interfejs znika, zostaje widok; po czasie interfejs wraca.
func _quiet() -> void:
	var sec := float(V.c("quiet_use", [], 0.0))
	_ctx_key = ""
	if sec <= 0.0 or ui == null or not ui.has_method("hold_game"):
		return
	ui.hold_game(sec)
	visible = false
	get_tree().create_timer(sec).timeout.connect(func():
		if is_instance_valid(self):
			visible = true
			_update(true))


func _body_use(need: String) -> void:
	Cond.body_use(need)
	_ctx_key = ""
	_update(true)


func _side_mark(info: Array, a: int, b: int) -> String:
	var t := 0
	var alert := false
	for i in range(maxi(0, a), mini(info.size() - 1, b) + 1):
		var e = info[i]
		if typeof(e) != TYPE_DICTIONARY:
			continue
		t += int(e.get("tickets", 0))
		alert = alert or bool(e.get("alert", false))
	if alert:
		return " !"
	if t > 0:
		return " %d" % t
	return ""


func _side_tip(info: Array, a: int, b: int) -> String:
	var lines := []
	for i in range(maxi(0, a), mini(info.size() - 1, b) + 1):
		var e = info[i]
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var s := "\nWagon %d: %d os., biletów %d" % [i + 1, int(e.get("people", 0)), int(e.get("tickets", 0))]
		if bool(e.get("alert", false)):
			s += ", kłopoty"
		lines.append(s)
	return "".join(lines)


## Pociąg w linii: pokój ◄ wagon 1 … wagon N ► toaleta (Cond.door, jak klawisze Q/E w main).
func _step_wagon(d: int) -> void:
	var o = V.cond()
	if o != null and o.has_method("door"):
		o.door(d)
	else:
		var w := int(V.c("wagon", [], 0))
		var n := maxi(1, int(V.c("wagons", [], 1)))
		V.c("set_wagon", [clampi(w + d, 0, n - 1)])
	_update(true)


## Ikonka pokoju: przygaszona, gdy pokój zamknięty; pulsuje na dłuższym postoju.
func _pulse_room(delta: float) -> void:
	if _room_btn == null or not V.run_ok():
		return
	var loc := str(V.c("location", [], "wagon"))
	var a := 1.0
	if loc == "pokoj":
		a = 1.0
	elif _worker and _room_open:
		_room_pulse += delta * (0.0 if Game.reduced_motion else 3.2)
		a = 0.72 + 0.28 * (0.5 + 0.5 * sin(_room_pulse))
		_room_btn.self_modulate = Color(1.0, 1.0, 1.0).lerp(Pal.LILIA, 0.35 + 0.25 * sin(_room_pulse))
	elif not _room_open:
		a = 0.42
	if not (_worker and _room_open and loc != "pokoj"):
		_room_btn.self_modulate = Color(1, 1, 1)
	_room_btn.modulate.a = a


## Nazwa klawisza akcji (Settings), z zapasową literą.
func _key(action: String, fallback: String) -> String:
	if Settings != null and Settings.has_method("key_text"):
		var k := str(Settings.key_text(action))
		if k != "" and k != "—":
			return k
	return fallback


## Ikonka pokoju: piksele łóżka z poduszką i kocem (w palecie HUD-u), raz na grę.
static func bed_icon() -> Texture2D:
	if _bed_tex != null:
		return _bed_tex
	var w := 14
	var h := 9
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var frame := Pal.KARTON_2
	var sheet := Pal.KARTON_3
	var blanket := Pal.LILIA
	var pillow := Pal.BIEL
	# wezgłowie i nogi
	for y in range(1, 9):
		img.set_pixel(0, y, frame)
	for y in range(5, 9):
		img.set_pixel(13, y, frame)
	# materac
	for x in range(1, 13):
		img.set_pixel(x, 6, frame)
		img.set_pixel(x, 5, sheet)
	# poduszka
	for x in range(1, 4):
		for y in range(3, 5):
			img.set_pixel(x, y, pillow)
	# koc
	for x in range(4, 13):
		img.set_pixel(x, 4, blanket)
		img.set_pixel(x, 3, blanket.darkened(0.15) if x % 3 == 0 else blanket)
	img.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
	_bed_tex = ImageTexture.create_from_image(img)
	return _bed_tex


func _mark(b: Button, on: bool) -> void:
	var want := "BtnLampDark" if on else "BtnDark"
	if b.theme_type_variation != want:
		b.theme_type_variation = want


func _set_text(b: Button, t: String) -> void:
	if b.text != t:
		b.text = t


func _set_lbl(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t


# ================================================================ klawisze (gdy main ich nie obsłużył)

func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if scene_ov != null and scene_ov.active():
		get_viewport().set_input_as_handled()
		return
	if e.keycode == KEY_ESCAPE and note_open():
		close()
		get_viewport().set_input_as_handled()
		return
	if qte != null and qte.visible and qte.state == "warning" and e.keycode != KEY_ESCAPE:
		# Prompt 6: przycisk (Spacja, Enter), litera albo strzałka; inne klawisze nic nie robią
		var inp := qte_input_for(e.keycode)
		if inp != "":
			qte.click(inp)
		get_viewport().set_input_as_handled()
		return
	if e.keycode == KEY_ESCAPE and is_modal_open():
		close()
		get_viewport().set_input_as_handled()


static func qte_input_for(code: int) -> String:
	match code:
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			return "space"
		KEY_LEFT:
			return "arrow:left"
		KEY_RIGHT:
			return "arrow:right"
		KEY_UP:
			return "arrow:up"
		KEY_DOWN:
			return "arrow:down"
	if code >= KEY_A and code <= KEY_Z:
		return "key:" + char(code)
	return "wrong"


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if not V.run_ok() or (ui != null and ui.has_method("playing") and not ui.playing()):
		return
	if V.cb("scene_active"):
		return
	if e.is_action_pressed("turbo") and V.cb("turbo_unlocked"):
		V.c("toggle_turbo")
	elif e.is_action_pressed("zwolnienie") and V.cb("slow_unlocked"):
		V.c("slow_start")
	elif e.is_action_pressed("wagon_lewo"):
		_step_wagon(-1)
	elif e.is_action_pressed("wagon_prawo"):
		_step_wagon(1)
	elif e.is_action_pressed("pokoj"):
		V.c("go", ["wagon" if str(V.c("location", [], "wagon")) == "pokoj" else "pokoj"])
	elif e.is_action_pressed("toaleta"):
		V.c("go", ["wagon" if str(V.c("location", [], "wagon")) == "toaleta" else "toaleta"])
	elif e.is_action_pressed("dziennik"):
		if not _modal.is_empty() and str(_modal.get("what", "")) == "journal":
			close()
		else:
			open_journal("")
	elif e.is_action_pressed("krafting"):
		open_journal("maszyny")
	elif e.is_action_pressed("ekwipunek"):
		if ui != null and ui.has_method("set_tab"):
			ui.set_tab("inv")
	else:
		return
	_update(true)
	get_viewport().set_input_as_handled()


# ================================================================ nakładki

## what: mirror | cabinet | journal | trade | tree | furnace | lab | drone | notes
func open(what: String) -> void:
	if not TITLES.has(what):
		return
	if what == "journal" and not V.cb("journal_unlocked"):
		return
	var vw := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	var vh := get_viewport_rect().size.y if is_inside_tree() else 720.0
	if what == "monitor":
		Cond.monitor_open(true)
	var width := 560.0 if what in ["mirror", "notes", "cabinet", "monitor", "ally"] else (700.0 if what == "journal" else 620.0)
	var sh := V.sheet(TITLES[what], width, vw)
	var content := K.vbox(8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body: VBoxContainer = sh.body
	if what == "mirror":
		body.add_child(content)
	else:
		body.add_child(V.scroll(content, clampf(vh - 220.0, 200.0, 520.0)))
	var btns: HBoxContainer = sh.buttons
	match what:
		"mirror":
			btns.add_child(K.btn("Apteczka", "ghost_light", func(): open("cabinet")))
			# Prompt 27: stan ciała (dawna zakładka) ogląda się w lustrze
			btns.add_child(K.btn("Ciało", "ghost_light", func():
				close()
				if ui != null and ui.has_method("set_tab"):
					ui.set_tab("body")))
		"cabinet":
			btns.add_child(K.btn("Lustro", "ghost_light", func(): open("mirror")))
			if V.cb("lab_open", [], true):
				btns.add_child(K.btn("Laboratorium", "ghost_light", func(): open("lab")))
		"notes":
			if V.cb("journal_unlocked"):
				btns.add_child(K.btn("Dziennik", "ghost_light", func(): open("journal")))
		"furnace":
			if V.cb("lab_open", [], true):
				btns.add_child(K.btn("Laboratorium", "ghost_light", func(): open("lab")))
		"lab":
			# P31: przed sojusznikami (laboratorium tylko z tabletkami z kartki) bez przejścia do pieca
			if V.cb("ally_open", [], true):
				btns.add_child(K.btn("Piec", "ghost_light", func(): open("furnace")))
		"ally":
			btns.add_child(K.btn("Dziennik", "ghost_light", func(): open_journal("pasazerowie")))
	btns.add_child(K.btn("Zamknij  [Esc]", "lamp", func(): close()))
	_modal = {"what": what, "content": content, "sig": ""}
	_refresh_modal(true)
	_show(sh.root)


func is_modal_open() -> bool:
	if note_open():
		return true
	if _modal.is_empty():
		return false
	var c = _modal.get("content")
	return c != null and is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree()


func close() -> void:
	if str(_modal.get("what", "")) == "monitor":
		Cond.monitor_open(false)
	_modal = {}
	note_root = null
	_note_step = ""
	if _fallback != null and is_instance_valid(_fallback):
		_fallback.queue_free()
		_fallback = null
		return
	if ui != null and ui.has_method("hide_overlay"):
		ui.hide_overlay()


func _show(node: Control) -> void:
	if ui != null and ui.has_method("show_overlay"):
		ui.show_overlay(node)
		return
	if _fallback != null and is_instance_valid(_fallback):
		_fallback.queue_free()
	_fallback = Control.new()
	_fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fallback.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(Pal.CZERN, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fallback.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.add_child(node)
	_fallback.add_child(cc)
	add_child(_fallback)


func _sig(what: String) -> String:
	match what:
		"mirror":
			return S.cabinet_sig()
		"cabinet":
			return S.cabinet_sig()
		"journal":
			return "%s|%s|%s|%s" % [jcat, str(V.c("journal_counts", [], {})), str(V.c("pax_log_sig", [], "")), str(V.c("journal_can_sew", [], false))]
		"trade":
			return S.trade_sig()
		"tree":
			return T.sig()
		"furnace":
			return S.machine_sig("piec")
		"lab":
			return S.machine_sig("lab")
		"drone":
			return S.drone_sig()
		"notes":
			return "%d|%d" % [S.notes_list().size(), V.ca("found_notes").size()]
		"monitor":
			return "%s|%s|%s" % [str(Cond.monitor_now()), str(Cond.monitor_can_read()), str(Cond.monitor_can_print())]
		"ally":
			return "%d|%d" % [ally_pid, Cond.allies().size()]
	return ""


## Odpowiedź autorki: sojusznik dostaje hasło. Wybiera się je z listy albo wpisuje własne (dwa zdania).
func open_ally(pid: int) -> void:
	ally_pid = pid
	open("ally")


func _ally_view() -> Control:
	var box := K.vbox(10)
	var A: Dictionary = Data.story.get("allies", {})
	var p: Dictionary = {}
	for q in Game.run.passengers:
		if int(q.id) == ally_pid:
			p = q
	if p.is_empty() or not (Cond.can_ally(p) or Cond.ally_needs_pw(p)) or not Cond.ally_pw_open():
		return box
	var head := K.hbox(10)
	var por := K.portrait(p.get("look", {}), 48, false, Cond.portrait_bg(p))
	head.add_child(por)
	var nm := K.lbl(Cond.speaker(p), 15, Pal.KARTON, "maszyna_b", true)
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(nm)
	box.add_child(head)
	var err := K.lbl("", 12, Pal.KARTON_2, "maszyna", true)
	var done := func(a: String, b: String):
		var e := Cond.ally_add(ally_pid, a, b)
		if e == "":
			open_journal("sojusznicy")
		else:
			err.text = Cond.ally_err_text(e)
	var free: Array = Cond.ally_pairs_free()
	if not free.is_empty():
		box.add_child(K.lbl(str(A.get("pick", "Hasło")), 14, Pal.KARTON, "maszyna_b"))
		for pr in free:
			var a := str(pr.get("a", ""))
			var b := str(pr.get("b", ""))
			var pb := K.btn("„%s” — „%s”" % [a, b], "ghost_light", func(): done.call(a, b))
			pb.name = "AllyPair"
			pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			box.add_child(pb)
	box.add_child(K.lbl(str(A.get("own", "Własne hasło")), 14, Pal.KARTON, "maszyna_b"))
	var ea := LineEdit.new()
	ea.name = "AllyA"
	ea.placeholder_text = str(A.get("placeA", ""))
	ea.max_length = 60
	box.add_child(ea)
	var eb := LineEdit.new()
	eb.name = "AllyB"
	eb.placeholder_text = str(A.get("placeB", ""))
	eb.max_length = 60
	box.add_child(eb)
	var sv := K.btn(str(A.get("save", "Zapisz")), "lamp_dark", func(): done.call(ea.text, eb.text))
	sv.name = "AllySave"
	sv.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	eb.text_submitted.connect(func(_t): done.call(ea.text, eb.text))
	box.add_child(sv)
	box.add_child(err)
	return box


## Karta „Sojusznicy”: jak wpisy pasażerów, ale z hasłem.
func _ally_row(e: Dictionary, rf: Callable = Callable()) -> Control:
	var t := K.ticket()
	var row := K.hbox(10)
	t.add_child(row)
	var present := bool(e.get("present", false))
	# odpowiedź autorki: bez zdjęcia postać z pytajnikiem, potem wklejone zdjęcie
	var por := K.photo_slot(e.get("photo", {}), 40, not present, str(e.get("photoBg", "")))
	por.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(por)
	var mid := K.vbox(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hd := K.hbox(6)
	hd.add_child(K.head(str(e.get("name", ""))))
	if not present:
		hd.add_child(K.tag("już nie jedzie", ""))
	mid.add_child(hd)
	if str(e.get("a", "")) != "":
		mid.add_child(K.ink("„%s”" % str(e.get("a", ""))))
		mid.add_child(K.lbl("„%s”" % str(e.get("b", "")), 13, Pal.GRACZ, "maszyna", true))
	elif bool(e.get("needPw", false)) and present:
		# sojusznik sprzed pomysłu z hasłami: teraz można się z nim umówić
		var pid := int(e.get("pid", -1))
		var pw := K.btn(str(Data.story.get("allies", {}).get("ask", "Hasło")), "ghost_light", func(): open_ally(pid))
		pw.name = "AllyPw"
		pw.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mid.add_child(pw)
	row.add_child(mid)
	# autorka: limit sojuszników naraz; z niepotrzebnym można się pożegnać i wziąć kogoś innego
	var dpid := int(e.get("pid", -1))
	var out := K.btn(str(Data.story.get("allies", {}).get("bye", "Pożegnaj się")), "ghost_light", func():
		Cond.ally_drop(dpid)
		if rf.is_valid():
			rf.call())
	out.name = "AllyDrop"
	out.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(out)
	return t


## Odpowiedź autorki: monitor konduktora. Krótko: nagłówek, najwyżej trzy zdania, dziwne zdjęcie.
func _monitor_view(rf: Callable) -> Control:
	var box := K.vbox(8)
	var scr := K.panel(Color("#0e0d14"), 10, 6, 1, Pal.FIOLET_2)
	scr.custom_minimum_size = Vector2(0, 150)
	var inner := K.vbox(4)
	scr.add_child(inner)
	var it: Dictionary = Cond.monitor_now()
	var M: Dictionary = Data.story.get("monitor", {})
	if not it.is_empty():
		if str(it.get("head", "")) != "":
			inner.add_child(K.lbl(str(it.head), 16, Pal.KARTON_3, "maszyna_b", true))
		for l in it.get("lines", []).slice(0, 3):
			inner.add_child(K.lbl(str(l), 14, Pal.KARTON_2, "maszyna", true))
		if str(it.get("photo", "")) != "":
			var ph := K.panel(Color("#2a2733"), 6, 4, 1, Pal.FIOLET_2)
			ph.add_child(K.lbl(str(it.photo), 12, Pal.KARTON_2, "maszyna", true))
			inner.add_child(ph)
	box.add_child(scr)
	var row := K.hbox(8)
	var rd := K.btn(str(M.get("read", "Patrz (1 s życia)")), "ghost_light", func():
		Cond.monitor_read()
		rf.call())
	rd.disabled = not Cond.monitor_can_read()
	rd.visible = Cond.monitor_has()
	row.add_child(rd)
	if Cond.machine_built("drukarka"):
		var pr := K.btn(str(M.get("print", "Drukuj")), "ghost_light", func():
			Cond.monitor_print()
			rf.call())
		pr.disabled = not Cond.monitor_can_print()
		row.add_child(pr)
	box.add_child(row)
	return box


func _make(what: String) -> Control:
	var rf := func(): _after_action()
	match what:
		"monitor":
			return _monitor_view(rf)
		"mirror":
			return S.mirror()
		"cabinet":
			return S.cabinet(rf)
		"journal":
			return _journal_view(rf)
		"trade":
			return S.trade(rf)
		"tree":
			return T.build(Pal.CZERN, rf)
		"furnace":
			return S.machine("piec", rf)
		"lab":
			return S.machine("lab", rf)
		"drone":
			return S.drone(rf)
		"notes":
			return S.notes()
		"ally":
			return _ally_view()
	return Control.new()


func _after_action() -> void:
	_refresh_modal(true)
	if ui != null and ui.has_method("refresh_panel"):
		ui.refresh_panel(true)
	_update(true)


func _refresh_modal(force: bool) -> void:
	if _modal.is_empty():
		return
	var content = _modal.get("content")
	if content == null or not is_instance_valid(content):
		_modal = {}
		return
	if not force and not content.is_inside_tree():
		_modal = {}
		return
	var what: String = _modal.what
	var s := _sig(what)
	if not force and s == _modal.sig:
		return
	_modal.sig = s
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	content.add_child(_make(what))


# ================================================================ karteczka z kieszeni

## info: {id, title, front, back, pocket | found}. Kroki: znalezienie → przód (Odwróć) → tył (Zamknij).
## Kartka bez tyłu (kartki poprzedniego konduktora) zamyka się od razu z przodu.
func show_note(info: Dictionary) -> void:
	_modal = {}
	_note_info = info
	var vw := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	var sh := V.sheet(str(info.get("title", "Karteczka")), 560, vw)
	note_root = sh.root
	_note_body = sh.body
	_note_btns = sh.buttons
	_note_go("pocket" if _note_intro(info) != "" else "front")
	_show(sh.root)


func _note_intro(info: Dictionary) -> String:
	var t := str(info.get("found", ""))
	return t if t != "" else str(info.get("pocket", ""))


func note_open() -> bool:
	return note_root != null and is_instance_valid(note_root) and note_root.is_inside_tree() and note_root.is_visible_in_tree()


func note_step() -> String:
	return _note_step if note_open() else ""


func _note_go(step: String) -> void:
	_note_step = step
	for c in _note_body.get_children():
		_note_body.remove_child(c)
		c.queue_free()
	for c in _note_btns.get_children():
		_note_btns.remove_child(c)
		c.queue_free()
	var info := _note_info
	match step:
		"pocket":
			var l := K.lbl(_note_intro(info), 16, Pal.KARTON, "maszyna", true)
			l.add_theme_constant_override("line_spacing", 4)
			_note_body.add_child(l)
			var take := "Weź kartkę" if str(info.get("found", "")) != "" else "Wyjmij kartkę"
			_note_btns.add_child(K.btn(take, "lamp", func(): _note_go("front")))
		"front", "back":
			# Prompt 26: kartka urwana z notesu (każda trochę inna), ciemny tusz na jasnym papierze
			var key := str(info.get("id", info.get("title", "")))
			var paper: Control
			if step == "front":
				paper = TornNote.make(key, "", str(info.get("front", "")))
			else:
				paper = TornNote.make(key + "_b", "", "", str(info.get("back", "")))
			paper.custom_minimum_size = Vector2(480, 0)
			paper.modulate.a = 0.0
			_note_body.add_child(paper)
			paper.create_tween().tween_property(paper, "modulate:a", 1.0, 0.2)
			if str(info.get("back", "")) != "":
				_note_btns.add_child(K.btn("Odwróć", "ghost_light", func(): _note_go("back" if _note_step == "front" else "front")))
			if step == "back" or str(info.get("back", "")) == "":
				_note_btns.add_child(K.btn("Zamknij  [Esc]", "lamp", func(): close()))


# ================================================================ zdarzenia v2 → tosty

func _toast(text: String) -> void:
	if text == "" or ui == null or not ui.has_method("toast"):
		return
	ui.toast(text)


func _on_v2(kind: String, info: Dictionary) -> void:
	var txt := str(info.get("text", ""))
	match kind:
		"energy_full":
			_en_flash = EN_FLASH
			_t = 0.0
		"pet_find":
			open_pet_find()
		"pet_name":
			# inne okno (np. kartka) zostaje; imię poczeka, aż się zamknie
			_pet_name_wait = true
			_pet_watch()
		"echoes":
			# Prompt 24: w trakcie gry żadnych komunikatów o punktach; zwrot za ulepszenie widać tylko w drzewku
			if str(info.get("why", "")) == "refund":
				_toast("+%d pkt" % int(info.get("n", 0)))
		"faint":
			var st := str(info.get("state", ""))
			# odpowiedź autorki: słowa gracza („Boli mnie głowa.”, zdania po przebudzeniu) jego kolorem
			if str(info.get("say", "")) != "" and ui != null and ui.has_method("show_speech"):
				ui.show_speech({"text": str(info.say), "kind": "player"})
				if st == "woke":
					return
			if st == "saved":
				_toast(txt if txt != "" else "Ocucony.")
			elif st == "fainted":
				_toast(txt if txt != "" else "Zemdlałeś.")
			elif st == "woke":
				_toast(txt)
		"illness":
			_toast(txt if txt != "" else "Coś cię bierze.")
		"ally_pw", "ally_pw_wait":
			# odpowiedź autorki: po zdradzie kogoś, kto wyglądał jak sojusznik, konduktor wymyśla hasła (jego słowa, jego kolor)
			if str(info.get("say", "")) != "" and ui != null and ui.has_method("show_speech"):
				ui.show_speech({"text": str(info.say), "kind": "player"})
		"ally":
			# autorka (24 grudnia): moment zaufania; zdanie mówi ten pasażer (pasek na dole, jak rozmowa w tle)
			if str(info.get("say", "")) != "":
				_ally_say = {"who": str(info.get("who", "")), "text": str(info.say), "kind": "pax", "pid": int(info.get("pid", -1)), "talk": true}
				_ally_say_flush()
		"pstate":
			if txt != "":
				_toast(txt)
		"med":
			_toast(txt if txt != "" else ("Lek zadziałał." if bool(info.get("ok", true)) else "Ten lek nic nie dał."))
		"theory":
			_toast(txt if txt != "" else "Ktoś zdradził ci sposób na chorobę.")
		"journal":
			# autorka: światy nie mają nazw ani opisów
			_toast("Nowy fragment w dzienniku.")
		"banknote":
			_toast("Banknot do kolekcji: " + _banknote_name(info))
			bn_push(info)
		"pech":
			pass   # autorka, 19 grudnia: o pechu gracz się nie dowiaduje
		"cycle":
			_toast(txt if txt != "" else "„Nowy dzień.”")
		"machine":
			if bool(info.get("done", false)):
				var mn := str(V.c("machine_name", [str(info.get("machine", ""))], ""))
				_toast("%s: gotowe." % mn + (" " + txt if txt != "" else ""))
		"machine_found":
			# Prompt 19: osiągnięcie przy odkryciu maszyny
			if ui != null and ui.has_method("banner") and is_inside_tree():
				# po banerze z nazwą stacji, żeby się nie nałożyły
				get_tree().create_timer(2.6).timeout.connect(func():
					if ui != null and is_instance_valid(ui):
						ui.banner("Osiągnięcie", txt))
			else:
				_toast(txt)
		"drone":
			if txt != "":
				_toast(txt)
		"journal_new":
			# Prompt 16: nowy wpis w dzienniku, mały napis przy ikonie dziennika (kolejka: _jnew_tick)
			_jnew_add(str(info.get("id", "")), str(info.get("cat", "")))
		"worker_stop":
			if bool(info.get("on", false)):
				var sub := txt if txt != "" else "Dłuższy postój. Możesz zajrzeć do swojego pokoju [%s]." % _key("pokoj", "K")
				if ui != null and ui.has_method("banner") and is_inside_tree():
					# po banerze z nazwą stacji (przyjazd), żeby się nie nałożyły
					get_tree().create_timer(2.6).timeout.connect(func():
						if ui != null and is_instance_valid(ui) and V.cb("worker_stop"):
							ui.banner("Dłuższy postój", "Pokój otwarty [%s]" % _key("pokoj", "K")))
				_toast(sub)
			else:
				var sub2 := txt if txt != "" else "Koniec postoju. Pokój zamknięty."
				if ui != null and ui.has_method("banner"):
					ui.banner("Odjazd", sub2)
				_toast(sub2)
			_update(true)
		"room_locked":
			_toast(txt if txt != "" else ROOM_TIP_LOCKED + ".")
		"scientist":
			var sst := str(info.get("stage", ""))
			if sst == "aboard" or sst == "gone":
				_toast(txt)
		"note":
			if bool(info.get("again", false)):
				# kartkę gracz już zna z poprzedniej pętli: krótki tost zamiast całej nakładki
				var again := str(info.get("againText", ""))
				if again == "":
					again = V.line(["notesAgain"], int(Time.get_ticks_msec()), "")
				_toast(again if again != "" else "Na stoliku znowu leży ta sama kartka. Znasz ją na pamięć.")
			elif V.cb("scene_active"):
				_pending_note = info
			else:
				show_note(info)
		"demon_say":
			# Prompt 9: kto mówi, pojawia się na dole ekranu (imię i tekst), nigdy na całym ekranie
			if ui != null and ui.has_method("show_speech"):
				ui.show_speech(info)
		_:
			if txt != "" and kind not in ["trade", "autoclick", "turbo", "location", "unlock", "worker_stop", "room_locked", "demon_scene", "demon_saved"]:
				_toast(txt)
	if not _modal.is_empty():
		_refresh_modal(false)


## Nazwa i nominał banknotu ze zdarzenia: nazwę dokleja Cond (info.name, też dla dalekich światów „far…”);
## bez niej pyta Cond.banknote_world o świat z id („świat_nominał”).
func banknote_label(info: Dictionary) -> Dictionary:
	var id := str(info.get("id", ""))
	var cut := id.rfind("_")
	var world := str(info.get("world", id.substr(0, cut) if cut > 0 else id))
	var nominal := id.substr(cut + 1) if cut > 0 else ""
	if info.get("nominal") != null:
		nominal = str(int(info.nominal))
	var nm := str(info.get("name", ""))
	if nm == "":
		nm = str(V.cd("banknote_world", [world]).get("name", ""))
	if nm == "":
		nm = world
	return {"id": id, "name": nm, "nominal": nominal}


func _banknote_name(info: Dictionary) -> String:
	var b := banknote_label(info)
	return str(b.name) + (" " + str(b.nominal) if str(b.nominal) != "" else "")

# ================================================================ znaleziony banknot (SCHEMATY.md pkt 9)

## Autorka (17 grudnia): znaleziony banknot widać wyraźnie, nie da się go przeoczyć; bez opisów, liczy się
## tylko wygląd. Obraz z nazwą i nominałem przez BN_SHOW s, gra się nie zatrzymuje, kliknięcie zamyka.
## W czasie rozmowy, sceny i stołu demona (a także pauzy, nakładki, okienka na środku i omdlenia, które by go
## zasłoniły) banknot czeka w kolejce i pokazuje się po ich zamknięciu.
const BN_SHOW := 2.5
const BN_IN := 0.25
var bn_queue: Array = []
var bn_view: Control
var _bn_cur := {}
var _bn_left := 0.0


func bn_push(info: Dictionary) -> void:
	var b := banknote_label(info)
	if str(b.id) == "":
		return
	b["run"] = Game.run
	bn_queue.append(b)
	_bn_tick(0.0)


## Banknot z poprzedniego życia albo z innego zapisu (śmierć, wyjście do menu, wczytanie) już się nie pokazuje.
func _bn_stale(b: Dictionary) -> bool:
	return not is_same(b.get("run"), Game.run)


## Czy banknot musi poczekać (rozmowa, scena, stół demona, pauza, nakładka, okienko, omdlenie, brak gry).
func bn_wait() -> bool:
	# HUD schowany (np. chwila ciszy) albo poza drzewem
	if not V.run_ok() or not is_inside_tree() or not is_visible_in_tree():
		return true
	if get_tree().paused or _main_paused():
		return true
	if V.cb("scene_active") or (scene_ov != null and scene_ov.visible):
		return true
	if qte != null and qte.visible:
		return true
	if str(Game.run.get("phase", "")) == "demon":
		return true
	if ui != null:
		var d = ui.get("demon")
		if is_instance_valid(d) and d is CanvasItem and d.visible:
			return true
		if ui.has_method("dialog_open") and bool(ui.dialog_open()):
			return true
		if ui.has_method("overlay_visible") and bool(ui.overlay_visible()):
			return true
		# okienko na środku (Pamięć, Warsztat, Ekwipunek) też by go zasłoniło
		if ui.has_method("sheet_open") and bool(ui.sheet_open()):
			return true
	return false


func bn_showing() -> bool:
	return bn_view != null and is_instance_valid(bn_view) and bn_view.is_inside_tree()


func _bn_tick(delta: float) -> void:
	while not bn_queue.is_empty() and _bn_stale(bn_queue[0]):
		bn_queue.pop_front()
	if bn_showing():
		if _bn_stale(_bn_cur):
			_bn_close(false)
			return
		if bn_wait():
			# coś zasłania banknot (np. stół demona albo rozmowa): wraca na początek kolejki
			bn_queue.push_front(_bn_cur)
			_bn_close(true)
			return
		_bn_left -= delta
		if _bn_left <= 0.0:
			_bn_close(false)
		return
	if bn_queue.is_empty() or bn_wait():
		return
	_bn_open(bn_queue.pop_front())


func _bn_open(b: Dictionary) -> void:
	_bn_cur = b
	_bn_left = BN_SHOW
	var p := K.panel(Color(Pal.CZERN, 0.9), 16, 12, 1, Pal.KARTON_2)
	p.name = "BanknoteFind"
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var v := K.vbox(8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var tex: Texture2D = Sprites.banknote(str(b.id), 192) if Sprites.has_method("banknote") else null
	if tex != null:
		var tr := K.tex(tex, 96)
		tr.custom_minimum_size = Vector2(192, 96)
		v.add_child(tr)
	var l := K.lbl(str(b.name) + (" · " + str(b.nominal) if str(b.nominal) != "" else ""), 14, Pal.KARTON_3, "maszyna_b")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	p.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_bn_close(false))
	# na środku sceny, nad banerem z nazwą przystanku (rośnie w obie strony od punktu zaczepienia)
	p.anchor_left = 0.5
	p.anchor_right = 0.5
	p.anchor_top = 0.3
	p.anchor_bottom = 0.3
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(p)
	bn_view = p
	if Game.reduced_motion:
		return
	p.modulate.a = 0.0
	p.scale = Vector2(0.9, 0.9)
	p.pivot_offset = p.get_combined_minimum_size() * 0.5
	var tw := p.create_tween().set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, BN_IN)
	tw.tween_property(p, "scale", Vector2.ONE, BN_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## again: banknot wraca do kolejki (zniknie od razu i pokaże się jeszcze raz w całości).
func _bn_close(again: bool) -> void:
	var p = bn_view
	bn_view = null
	if not again:
		_bn_cur = {}
	if p == null or not is_instance_valid(p):
		return
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if again or Game.reduced_motion or not p.is_inside_tree():
		p.queue_free()
		return
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 0.0, 0.2)
	tw.tween_callback(p.queue_free)

# ================================================================ Prompt 11: zwierzę z 2. przystanku i jego imię

var _pet_sheet: Control
var _pet_name_wait := false
var _pet_name_edit: LineEdit
var _pet_ok: Button


## Okno wyboru wraca, jeśli ktoś je zamknął, zanim wybrał (pociąg czeka na peronie).
func _pet_watch() -> void:
	if not V.run_ok():
		return
	var find := Cond.pet_holds()
	var name_now := _pet_name_wait and Cond.pet_needs_name()
	if not find and not name_now:
		_pet_name_wait = _pet_name_wait and Cond.pet_needs_name()
		return
	if _pet_sheet != null and is_instance_valid(_pet_sheet) and _pet_sheet.is_inside_tree():
		return
	if ui != null and ui.has_method("overlay_visible") and ui.overlay_visible():
		return
	if find:
		open_pet_find()
	else:
		_pet_name_wait = false
		open_pet_name()


func _pet_txt(key: String, def: String) -> String:
	var d = Data.story.get("petFind", {})
	return str(d.get(key, def)) if typeof(d) == TYPE_DICTIONARY else def


## Wołasz, na peronie pojawiają się zwierzęta (pies, kot, królik). Bez opisów: gracz nie wie, co które umie.
func open_pet_find() -> void:
	if not Cond.pet_holds():
		return
	var vw := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	var sh := V.sheet(_pet_txt("title", "Zwierzę"), 640.0, vw)
	var body: VBoxContainer = sh.body
	body.add_child(K.lbl(_pet_txt("call", "Zawołaj"), 15, Pal.KARTON, "maszyna", true))
	var row := K.hbox(10)
	for kind in ["dog", "cat", "rabbit"]:
		var k: String = kind
		var card := K.btn("", "choice", func(): _pet_pick(k))
		card.name = "Pet_" + k
		card.custom_minimum_size = Vector2(170, 170)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := K.vbox(6)
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cv.offset_top = 14
		cv.offset_bottom = -10
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pic := K.tex(Sprites.pet(k, 96, 0), 96)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(pic)
		var nl := K.lbl(Cond.species_name(k), 16, Pal.INK, "maszyna_b")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(nl)
		card.add_child(cv)
		row.add_child(card)
	body.add_child(row)
	_modal = {}
	_pet_sheet = sh.root
	_show(sh.root)


func _pet_pick(kind: String) -> void:
	if Cond.pet_choose(kind):
		_pet_sheet = null
		close()


## Imię po skasowaniu biletów: własne, z listy sugestii albo graficzny przycisk „losuj”. Bez domyślnego imienia.
func open_pet_name() -> void:
	if not Cond.pet_needs_name():
		return
	var vw := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	var sh := V.sheet(_pet_txt("nameTitle", "Imię"), 660.0, vw)
	var body: VBoxContainer = sh.body
	var top := K.hbox(14)
	var pic := K.tex(Sprites.pet(Cond.pet_kind(), 72, 0), 72)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pic)
	var col := K.vbox(4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(K.lbl(_pet_txt("nameAsk", "Jak nazwiesz zwierzę?"), 15, Pal.KARTON, "maszyna", true))
	col.add_child(K.lbl(_pet_txt("nameHint", ""), 12, Pal.KARTON_2, "maszyna", true))
	top.add_child(col)
	body.add_child(top)
	var nr := K.hbox(8)
	_pet_name_edit = WakeLine.make_line_edit()
	_pet_name_edit.name = "PetName"
	_pet_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pet_name_edit.text = ""
	_pet_name_edit.text_changed.connect(func(_t): _pet_ok_state())
	_pet_name_edit.text_submitted.connect(func(_t): _pet_name_done())
	nr.add_child(_pet_name_edit)
	var dice := Button.new()
	dice.name = "Losuj"
	dice.icon = _dice_icon(26)
	dice.text = " losuj"
	dice.theme_type_variation = "ChoiceDark"
	dice.tooltip_text = "Wylosuj imię z listy"
	dice.custom_minimum_size = Vector2(0, 36)
	dice.focus_mode = Control.FOCUS_NONE
	dice.pressed.connect(func():
		_pet_name_edit.text = Cond.pet_random_name()
		_pet_ok_state())
	nr.add_child(dice)
	body.add_child(nr)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	for n in Cond.pet_name_suggestions():
		var nm := str(n)
		var b := K.btn(nm, "ghost_light", func():
			_pet_name_edit.text = nm
			_pet_ok_state())
		flow.add_child(b)
	body.add_child(flow)
	_pet_ok = K.btn("Nadaj imię", "lamp", func(): _pet_name_done())
	sh.buttons.add_child(_pet_ok)
	_modal = {}
	_pet_sheet = sh.root
	_show(sh.root)
	_pet_ok_state()
	_pet_name_edit.call_deferred("grab_focus")


func _pet_ok_state() -> void:
	if _pet_ok != null and is_instance_valid(_pet_ok) and _pet_name_edit != null and is_instance_valid(_pet_name_edit):
		_pet_ok.disabled = _pet_name_edit.text.strip_edges() == ""


func _pet_name_done() -> void:
	if _pet_name_edit == null or not is_instance_valid(_pet_name_edit):
		return
	if Cond.pet_set_name(_pet_name_edit.text):
		_pet_sheet = null
		close()


## Fioletowa kostka do gry (graficzny przycisk „losuj”).
static func _dice_icon(px: int) -> ImageTexture:
	var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var face := Color("#7d55c7")
	var edge := Color("#2a1b45")
	var pip := Color("#f4efff")
	for y in px:
		for x in px:
			var e := x == 0 or y == 0 or x == px - 1 or y == px - 1
			var corner := (x < 2 or x > px - 3) and (y < 2 or y > px - 3)
			if corner:
				continue
			img.set_pixel(x, y, edge if e else face)
	var c := px / 2
	var o := px / 4
	for d in [Vector2i(-o, -o), Vector2i(o, -o), Vector2i(0, 0), Vector2i(-o, o), Vector2i(o, o)]:
		for yy in range(-1, 2):
			for xx in range(-1, 2):
				img.set_pixel(c + d.x + xx, c + d.y + yy, pip)
	return ImageTexture.create_from_image(img)


# ================================================================ Prompt 16: dziennik

## Przycisk dziennika w prawym dolnym rogu sceny (klik albo P). Kropka: nowy wpis.
func _build_hands() -> void:
	hands = HandsScript.new()
	hands.name = "PunchHands"
	var sz: Vector2 = hands.custom_minimum_size
	hands.anchor_left = 0.0
	hands.anchor_right = 0.0
	hands.anchor_top = 1.0
	hands.anchor_bottom = 1.0
	hands.offset_left = 10.0
	hands.offset_right = 10.0 + sz.x
	hands.offset_bottom = -10.0
	hands.offset_top = -10.0 - sz.y
	hands.visible = false
	add_child(hands)


func _build_book() -> void:
	_book = V.hbtn("Dziennik  [P]", func(): open_journal(""), "Dziennik [P]")
	_book.name = "JournalBook"
	_book.icon = book_icon()
	_book.expand_icon = false
	_book.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_book.add_theme_constant_override("h_separation", 6)
	_book.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_book.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_book.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_book.offset_right = -10
	_book.offset_bottom = -10
	_book.visible = false
	add_child(_book)
	# Prompt 16: „Dziennik: nowy wpis (kategoria).” małym napisem tuż obok ikony dziennika, z lewej, na jej wysokości
	# (nie na środku ekranu; nad ikoną na postoju stoi „Odjazd”, main._depart); dziecko przycisku, więc zawsze stoi
	# przy nim i znika razem z nim
	_jnew = K.lbl("", 12, Pal.LILIA, "maszyna_b")
	_jnew.name = "JournalNew"
	_jnew.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_jnew.add_theme_color_override("font_outline_color", Pal.CZERN)
	_jnew.add_theme_constant_override("outline_size", 4)
	_jnew.anchor_left = 0.0
	_jnew.anchor_right = 0.0
	_jnew.anchor_top = 0.5
	_jnew.anchor_bottom = 0.5
	_jnew.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_jnew.grow_vertical = Control.GROW_DIRECTION_BOTH
	_jnew.offset_left = -8.0
	_jnew.offset_right = -8.0
	_jnew.offset_top = 0.0
	_jnew.offset_bottom = 0.0
	_jnew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jnew.visible = false
	_book.add_child(_jnew)


# ---------------------------------------------------------------- Prompt 16: powiadomienie o nowym wpisie

## Ile sekund widać napis o nowym wpisie.
const JNEW_SEC := 4.0
var _jnew: Label
## kategorie czekające na napis, po kolei: [{id, cat}]
var _jnew_q: Array = []
var _jnew_left := 0.0
var _jnew_id := ""
## napis przerwany rozmową, sceną albo okienkiem (po powrocie sprawdzamy, czy wpis nie jest już przeczytany)
var _jnew_held := false


func _jnew_add(id: String, cat: String) -> void:
	if cat == "":
		return
	if id == _jnew_id and _jnew_left > 0.0:
		_jnew_left = JNEW_SEC
		return
	for e in _jnew_q:
		if str(e.get("id", "")) == id:
			return
	_jnew_q.append({"id": id, "cat": cat})


## Nie w trakcie rozmowy (okno rozmowy albo pasek z czyimiś słowami), sceny, przy stole demona, w pauzie
## ani pod okienkiem: wtedy napis czeka i pokazuje się po zamknięciu (nie przepada).
func _jnew_wait() -> bool:
	if not V.run_ok() or _book == null or not _book.visible or _main_paused() or is_modal_open():
		return true
	if str(Game.run.phase) == "demon" or V.cb("scene_active") or (scene_ov != null and scene_ov.visible) or (qte != null and qte.visible):
		return true
	if ui == null:
		return false
	if ui.has_method("dialog_open") and ui.dialog_open():
		return true
	if ui.has_method("overlay_visible") and ui.overlay_visible():
		return true
	if ui.has_method("sheet_open") and ui.sheet_open():
		return true
	for k in ["_speech", "demon"]:
		var n = ui.get(k)
		if n is CanvasItem and is_instance_valid(n) and n.visible:
			return true
	return false


## Kategoria ma jeszcze nieprzeczytane wpisy (gracz mógł ją otworzyć, zanim napis się pokazał).
func _jnew_fresh(id: String) -> bool:
	for c in V.ca("journal_cats"):
		if str(c.get("id", "")) == id:
			return bool(c.get("fresh", false))
	return false


func _jnew_next() -> void:
	_jnew_id = ""
	# tekst autorki (story_v2.journal.new); pusty = bez napisu
	var tpl := V.line(["journal", "new"], 0, "")
	while not _jnew_q.is_empty():
		var e: Dictionary = _jnew_q.pop_front()
		if tpl == "" or not _jnew_fresh(str(e.id)):
			continue
		_jnew.text = tpl.replace("{cat}", str(e.cat))
		_jnew_id = str(e.id)
		_jnew_left = JNEW_SEC
		return


func _jnew_tick(delta: float) -> void:
	if _jnew == null:
		return
	if _jnew_left <= 0.0 and _jnew_q.is_empty():
		if _jnew.visible:
			_jnew.visible = false
		return
	if _jnew_wait():
		_jnew.visible = false
		_jnew_held = _jnew_left > 0.0
		return
	if _jnew_held:
		_jnew_held = false
		if not _jnew_fresh(_jnew_id):
			_jnew_left = 0.0
	if _jnew_left <= 0.0:
		_jnew_next()
	_jnew.visible = _jnew_left > 0.0
	if _jnew.visible:
		_jnew_left -= delta


static func book_icon() -> Texture2D:
	if _book_tex != null:
		return _book_tex
	var w := 12
	var h := 10
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cover := Pal.FIOLET
	var page := Pal.KARTON_3
	for y in h:
		for x in w:
			if x == 0 or y == 0 or y == h - 1 or x == w - 1:
				img.set_pixel(x, y, cover.darkened(0.25))
			elif x < 2:
				img.set_pixel(x, y, cover.darkened(0.1))
			else:
				img.set_pixel(x, y, cover)
	# brzegi kartek po prawej
	for y in range(2, h - 2):
		img.set_pixel(w - 2, y, page)
	img.set_pixel(5, 3, page)
	img.set_pixel(6, 3, page)
	img.set_pixel(7, 3, page)
	img.resize(w * 3, h * 3, Image.INTERPOLATE_NEAREST)
	_book_tex = ImageTexture.create_from_image(img)
	return _book_tex


func is_journal_open() -> bool:
	return is_modal_open() and str(_modal.get("what", "")) == "journal"


## Otwiera dziennik na kategorii (pusta = ostatnio oglądana).
func open_journal(cat: String) -> void:
	if not V.cb("journal_unlocked"):
		return
	if cat != "":
		jcat = cat
	var ok := false
	for c in V.ca("journal_cats"):
		if str(c.get("id", "")) == jcat:
			ok = true
	if not ok:
		jcat = "fabula"
	V.c("journal_seen", [jcat])
	open("journal")
	if ui != null and ui.has_method("hold_game"):
		ui.hold_game(float(Data.v2.get("journalPause", 5.0)))


func _journal_view(rf: Callable) -> Control:
	var col := K.vbox(8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar := K.flow(4, 4)
	for c in V.ca("journal_cats"):
		var cid := str(c.get("id", ""))
		var label := str(c.get("name", cid)) + (" •" if bool(c.get("fresh", false)) and cid != jcat else "")
		var b := K.btn(label, "lamp_dark" if cid == jcat else "ghost_light", func():
			jcat = cid
			V.c("journal_seen", [cid])
			_refresh_modal(true))
		b.name = "JCat_" + cid
		bar.add_child(b)
	col.add_child(bar)
	col.add_child(K.sep_line())
	var items: Array = []
	match jcat:
		"fabula":
			for pg in V.ca("journal_story"):
				items.append(_jpage(str(pg.get("title", "")), str(pg.get("text", ""))))
		"sojusznicy":
			# koniec gry: co naukowcy kazali teraz zebrać
			var ej: Dictionary = Cond.end_journal()
			if not ej.is_empty():
				var t := K.ticket()
				var c := K.vbox(4)
				c.name = "EndNeeds"
				c.add_child(K.lbl(str(ej.title), 14, Pal.LAMPA, "maszyna", true))
				for row in ej.rows:
					var ok := int(row.have) >= int(row.n)
					c.add_child(K.lbl("%s  %d/%d" % [str(row.name), mini(int(row.have), int(row.n)), int(row.n)], 13, Pal.KARTON_3 if ok else Pal.KARTON_2, "maszyna", true))
				# pomysł autorki: po umiejętności „bez maszynki” rozbiera się ją z inżynierem i naukowcem
				if Cond.device_can_apart():
					var ab := K.btn(str(Data.story.get("endMachine", {}).get("apartBtn", "Rozbierz maszynkę")), "ghost_light", func():
						Cond.device_take_apart()
						_refresh_modal(true))
					ab.name = "DeviceApart"
					c.add_child(ab)
				t.add_child(c)
				items.append(t)
			for e in Cond.ally_list():
				items.append(_ally_row(e, rf))
		"pasazerowie", "demon":
			if ui != null and "panels" in ui and ui.panels != null and ui.panels.has_method("journal_specs"):
				for spec in ui.panels.journal_specs(jcat):
					items.append(spec.make.call())
		"frakcje":
			for f in V.ca("journal_factions"):
				var lines := PackedStringArray()
				# odpowiedź autorki: bez miejsc; opis to moda frakcji
				var fashion := str(Data.story.get("factionFashion", {}).get(str(f.get("id", "")), ""))
				if fashion != "":
					lines.append(fashion)
				if int(f.get("liars", 0)) > 0:
					lines.append("Kłamcy: %d." % int(f.liars))
				if int(f.get("traitors", 0)) > 0:
					lines.append("Zdrajcy: %d." % int(f.traitors))
				items.append(_jpage(str(f.get("name", "")), " ".join(lines)))
		"informacje":
			# odpowiedź autorki: gracz klika znak zapytania i czyta jedno krótkie zdanie, swój komentarz (kolor gracza)
			for e in V.ca("info_list"):
				items.append(_info_row(e, rf))
		"maszyny":
			for m in V.ca("journal_machines"):
				items.append(_jpage("%s · %s" % [str(m.get("name", "")), str(m.get("where", ""))], str(m.get("need", ""))))
		"przystanki":
			items.append(S.journal())
	if items.is_empty():
		items.append(K.lbl(str(Data.story.get("journal", {}).get("empty", "Pusto.")), 13, Pal.KARTON_2, "maszyna", true))
	for it in items:
		col.add_child(it)
	# doszywanie stron z papieru
	var jt: Dictionary = Data.story.get("journal", {})
	var row := K.hbox(8)
	var pages := 1 + int(V.c("journal_sewn", [], 0))
	row.add_child(K.lbl(str(jt.get("pages", "Strony: {n}.")).replace("{n}", str(pages)), 12, Pal.KARTON_2, "maszyna"))
	var cost: Dictionary = V.c("journal_sew_cost", [], {})
	var sew := K.btn(str(jt.get("sewBtn", "Doszyj stronę")), "ghost_light", func():
		V.c("journal_sew")
		rf.call())
	sew.name = "JournalSew"
	sew.disabled = not bool(V.c("journal_can_sew", [], false))
	row.add_child(sew)
	if not cost.is_empty():
		row.add_child(K.costs(cost, true))
	col.add_child(row)
	return col


func _info_row(e: Dictionary, rf: Callable) -> Control:
	var id := str(e.get("id", ""))
	var t := K.ticket()
	var c := K.vbox(4)
	t.add_child(c)
	var row := K.hbox(10)
	var q := K.btn("?", "lamp_dark" if bool(_info_open.get(id, false)) else "ghost_light", func():
		_info_open[id] = not bool(_info_open.get(id, false))
		rf.call())
	q.name = "Info_" + id
	q.custom_minimum_size = Vector2(34, 0)
	row.add_child(q)
	var topic := K.lbl(str(e.get("topic", "")), 15, Pal.KARTON_3, "maszyna_b")
	topic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(topic)
	c.add_child(row)
	if bool(_info_open.get(id, false)):
		var l := K.lbl(str(e.get("text", "")), 15, Pal.GRACZ, "maszyna", true)
		c.add_child(l)
	return t


func _jpage(title: String, text: String) -> Control:
	var t := K.ticket()
	var c := K.vbox(4)
	t.add_child(c)
	if title != "":
		c.add_child(K.head(title))
	if text != "":
		var l := K.ink(text)
		c.add_child(l)
	return t
