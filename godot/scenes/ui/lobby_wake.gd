extends Control
## Start nowej gry: ciemność i głos demona, przycisk do szybkiego klikania ze śmiechem, krótki opis gry,
## potem pokój (widać jego grafikę) i wybór zwierzaka. Kartek nie ma w kieszeni: pierwszą gracz
## znajduje w pokoju już po starcie (Cond.find_note). Na końcu sygnał `finished`; wybór w pick_pet / pick_name.

const K = preload("res://scenes/ui/theme_kit.gd")
const VOICE_FILE := "res://audio/demon_wake.ogg"
const VOICE_DEFAULT := "Wake up, wake up, time to surrender to fate."
const ROOM_PATH := "res://scenes/train/room_view.tscn"
const NEED := 15
const HOWTO_DEFAULT := [
	"Jesteś konduktorem. Pociąg jedzie sam i nigdy nie zatrzymuje się na dobre.",
	"Kasuj bilety: każdy to sekunda czyjegoś życia, bilet tam i z powrotem. Kasowanie trwa, a ulepszenia je przyspieszają.",
	"Klikaj to, co się pojawia: znaleziska, zwierzęta pod ławkami, biegające dzieci, wykrzykniki nad głowami. Klikanie byle czego nic nie daje.",
	"Co pięć stacji czeka demon. Bez ludzi i zapasów nie przetrwasz jego daniny.",
]
const ROOM_LOOK_DEFAULT := [
	"Budzisz się w roboczym ubraniu konduktora, w małym pokoju z łóżkiem. Nie wiesz, co się dzieje.",
	"Podchodzisz do okna. Za szybą przesuwa się świat, którego nie znasz, i powoli rozumiesz, że to teraz twoja rzeczywistość.",
]
const PET_KINDS := ["dog", "cat", "rabbit"]
const PET_NAMES_DEFAULT := {
	"dog": ["Burek", "Kruk", "Popiel", "Szron", "Węgiel"],
	"cat": ["Mgła", "Sadza", "Iskra", "Wrona", "Puch"],
	"rabbit": ["Kłębek", "Szept", "Popiół", "Ziarno", "Księżyc"],
}

signal finished

var ui
var step := "dark"
var clicks := 0
var _idle := 0.0
var _decay := 0.0
var _voice_text := ""
var _typed := 0.0
var _voice_lbl: Label
var _center: VBoxContainer
var _btn: Button
var _count_lbl: Label
var _meter_fill: ColorRect
var _flash: ColorRect
var _bg: ColorRect
var _room: Control
var _room_dim: ColorRect
var _player: AudioStreamPlayer
var _btn_base := Vector2.ZERO
## Wybór zwierzaka (czyta main po `finished`).
var pick_pet := "dog"
var pick_name := ""
var _name_edit: LineEdit
var _auto_name := ""
var _pet_cards := {}


func _init(main) -> void:
	ui = main
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = ColorRect.new()
	_bg.color = Color(0, 0, 0, 1)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	_center = K.vbox(22)
	_center.alignment = BoxContainer.ALIGNMENT_CENTER
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(_center)
	_flash = ColorRect.new()
	_flash.color = Color(Pal.KARTON_3, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	var wake = Data.story.get("wake", {})
	_voice_text = str(wake.get("voice", VOICE_DEFAULT)) if typeof(wake) == TYPE_DICTIONARY else VOICE_DEFAULT
	var lp = Cond.call("last_pet") if Cond.has_method("last_pet") else {}
	if typeof(lp) == TYPE_DICTIONARY and str(lp.get("kind", "")) in PET_KINDS:
		pick_pet = str(lp.kind)


func _ready() -> void:
	get_tree().create_timer(0.9 if not Game.reduced_motion else 0.2).timeout.connect(_start_voice)


func _clear() -> void:
	for c in _center.get_children():
		_center.remove_child(c)
		c.queue_free()


# ---------------------------------------------------------------- 1. głos w ciemności

func _start_voice() -> void:
	if step != "dark":
		return
	step = "voice"
	_clear()
	_voice_lbl = K.lbl("", 40, Pal.KARTON_3, "gotyk", true)
	_voice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_voice_lbl.custom_minimum_size = Vector2(minf(900.0, get_viewport_rect().size.x - 80.0), 0)
	_voice_lbl.add_theme_color_override("font_shadow_color", Pal.SUKNO)
	_voice_lbl.add_theme_constant_override("shadow_offset_y", 3)
	_center.add_child(_voice_lbl)
	_typed = 0.0
	if ResourceLoader.exists(VOICE_FILE):
		_player = AudioStreamPlayer.new()
		_player.stream = load(VOICE_FILE)
		_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
		add_child(_player)
		_player.play()
	else:
		Audio.sfx("voice_wake")


func _process(dt: float) -> void:
	match step:
		"voice":
			_typed += dt * (60.0 if Game.reduced_motion else 22.0)
			var n := mini(int(_typed), _voice_text.length())
			if _voice_lbl.text.length() != n:
				_voice_lbl.text = _voice_text.substr(0, n)
			if n >= _voice_text.length() and _typed > _voice_text.length() + 18.0:
				_start_clicker()
		"click":
			_idle += dt
			if _idle > 0.8 and clicks > 0:
				_decay += dt
				if _decay >= 0.35:
					_decay = 0.0
					clicks -= 1
					_update_clicker()
			var tint := float(clicks) / float(NEED)
			_bg.color = Color(0, 0, 0).lerp(Pal.SUKNO_2, tint * 0.9)
			if _btn != null and not Game.reduced_motion:
				var j := 1.5 + tint * 5.0
				_btn.position = _btn_base + Vector2(randf_range(-j, j), randf_range(-j, j)) * (1.0 if _idle < 0.3 else 0.2)


func skip_voice() -> void:
	if step == "voice":
		_voice_lbl.text = _voice_text
		_typed = _voice_text.length() + 18.0


# ---------------------------------------------------------------- 2. szybkie klikanie

func _start_clicker() -> void:
	step = "click"
	clicks = 0
	var sub := K.lbl("Klikaj. Szybko.", 16, Pal.KARTON_2)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.add_child(sub)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(260, 96)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center.add_child(holder)
	_btn = K.btn("KLIKAJ", "lamp_big", func(): click())
	_btn.add_theme_font_override("font", Pal.font("gotyk"))
	_btn.add_theme_font_size_override("font_size", 44)
	_btn.custom_minimum_size = Vector2(260, 96)
	_btn.size = Vector2(260, 96)
	holder.add_child(_btn)
	_btn_base = Vector2.ZERO
	var bar := ColorRect.new()
	bar.color = Pal.SCIANA_3
	bar.custom_minimum_size = Vector2(260, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter_fill = ColorRect.new()
	_meter_fill.color = Pal.LAMPA
	_meter_fill.size = Vector2(0, 6)
	_meter_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_meter_fill)
	var bc := CenterContainer.new()
	bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc.add_child(bar)
	_center.add_child(bc)
	_count_lbl = K.lbl("0 / %d" % NEED, 18, Pal.KARTON_2, "dane")
	_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.add_child(_count_lbl)


func click() -> void:
	if step != "click":
		return
	clicks += 1
	_idle = 0.0
	_decay = 0.0
	Audio.sfx("laugh")
	if not Game.reduced_motion:
		_flash.color.a = 0.08
		create_tween().tween_property(_flash, "color:a", 0.0, 0.18)
		if _btn != null:
			_btn.pivot_offset = _btn.size * 0.5
			_btn.scale = Vector2(1.12, 1.12)
			create_tween().tween_property(_btn, "scale", Vector2.ONE, 0.12)
	_update_clicker()
	if clicks >= NEED:
		step = "flash"
		_flash.color.a = 0.9
		var tw := create_tween()
		tw.tween_property(_flash, "color:a", 0.0, 0.2 if Game.reduced_motion else 0.9)
		tw.tween_callback(_show_howto)


func _update_clicker() -> void:
	if _count_lbl != null:
		_count_lbl.text = "%d / %d" % [clicks, NEED]
	if _meter_fill != null:
		_meter_fill.size = Vector2(260.0 * float(clicks) / float(NEED), 6)


# ---------------------------------------------------------------- 3. jak grać

func _show_howto() -> void:
	step = "howto"
	_clear()
	_bg.color = Pal.CZERN
	var p := K.panel(Pal.CZERN, 26, 22, 1, Pal.KARTON_2)
	p.custom_minimum_size = Vector2(minf(640.0, get_viewport_rect().size.x - 40.0), 0)
	var v := K.vbox(10)
	p.add_child(v)
	v.add_child(K.title("Jak grać", 34, Pal.KARTON))
	var wake = Data.story.get("wake", {})
	var lines: Array = HOWTO_DEFAULT
	if typeof(wake) == TYPE_DICTIONARY and typeof(wake.get("howto")) == TYPE_ARRAY and not wake.howto.is_empty():
		lines = wake.howto
	for l in lines:
		var lb := K.lbl("·  " + str(l), 15, Pal.KARTON, "maszyna", true)
		lb.add_theme_constant_override("line_spacing", 4)
		v.add_child(lb)
	v.add_child(K.lbl("Klawisze: %s skasuj bilet · %s/%s wagony · %s pokój · %s toaleta · %s pauza" % [
		Settings.key_text("szukaj"), Settings.key_text("wagon_lewo"), Settings.key_text("wagon_prawo"),
		Settings.key_text("pokoj"), Settings.key_text("toaleta"), Settings.key_text("pauza")], 12, Pal.KARTON_2, "maszyna", true))
	var h := K.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(K.btn("Otwórz oczy", "lamp_dark", func(): show_room()))
	v.add_child(h)
	_center.add_child(p)


# ---------------------------------------------------------------- 4. pokój: widać jego grafikę

func show_room() -> void:
	if step == "room" or step == "pet" or step == "done":
		return
	step = "room"
	_clear()
	if _room == null:
		if ResourceLoader.exists(ROOM_PATH):
			_room = load(ROOM_PATH).instantiate()
		else:
			_room = ColorRect.new()
			(_room as ColorRect).color = Pal.SCIANA
		_room.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_room)
		move_child(_room, 1)
		if _room.has_method("set_pet"):
			_room.call("set_pet", "none")   # zwierzaka gracz dopiero wybierze
		_room_dim = ColorRect.new()
		_room_dim.color = Color(0, 0, 0, 1)
		_room_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_room_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_room_dim)
		move_child(_room_dim, 2)
		create_tween().tween_property(_room_dim, "color:a", 0.25, 0.2 if Game.reduced_motion else 1.6)
	_bg.color = Color(0, 0, 0, 0)
	var wake = Data.story.get("wake", {})
	var lines: Array = ROOM_LOOK_DEFAULT
	if typeof(wake) == TYPE_DICTIONARY and typeof(wake.get("roomLook")) == TYPE_ARRAY and not wake.roomLook.is_empty():
		lines = wake.roomLook
	var p := K.panel(Color(Pal.CZERN, 0.86), 24, 18, 1, Color(Pal.KARTON_2, 0.6))
	p.custom_minimum_size = Vector2(minf(620.0, get_viewport_rect().size.x - 40.0), 0)
	var v := K.vbox(8)
	p.add_child(v)
	v.add_child(K.title("Pokój w pociągu", 30, Pal.KARTON))
	for l in lines:
		var lb := K.lbl(str(l), 15, Pal.KARTON, "maszyna", true)
		lb.add_theme_constant_override("line_spacing", 4)
		v.add_child(lb)
	v.add_child(K.lbl("Do wagonu prowadzą drzwi po prawej albo klawisz %s. Do pokoju wrócisz (%s) dopiero na dłuższym postoju dla pracowników, co 10 przystanków. %s prowadzi do toalety." % [
		Settings.key_text("wagon_prawo"), Settings.key_text("pokoj"), Settings.key_text("toaleta")], 12, Pal.KARTON_2, "maszyna", true))
	var h := K.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(K.btn("Rozejrzyj się", "lamp_dark", func(): show_pet_pick()))
	v.add_child(h)
	p.modulate.a = 0.0
	_center.add_child(p)
	p.create_tween().tween_property(p, "modulate:a", 1.0, 0.2 if Game.reduced_motion else 0.9)


# ---------------------------------------------------------------- 5. wybór zwierzaka

func _pet_pick_data() -> Dictionary:
	var pp = Data.story.get("petPick", {})
	return pp if typeof(pp) == TYPE_DICTIONARY else {}


func _kind_info(kind: String) -> Dictionary:
	var kinds = _pet_pick_data().get("kinds", {})
	var nm := str(Data.pet_species[kind].name) if Data.pet_species.has(kind) else kind
	var desc := str(Data.pet_species[kind].get("desc", "")) if Data.pet_species.has(kind) else ""
	if typeof(kinds) == TYPE_DICTIONARY and typeof(kinds.get(kind)) == TYPE_DICTIONARY:
		nm = str(kinds[kind].get("name", nm))
		desc = str(kinds[kind].get("desc", desc))
	return {"name": nm, "desc": desc}


func _name_pool(kind: String) -> Array:
	var names = _pet_pick_data().get("names", null)
	if typeof(names) == TYPE_DICTIONARY and typeof(names.get(kind)) == TYPE_ARRAY and not names[kind].is_empty():
		return names[kind]
	if typeof(names) == TYPE_ARRAY and not names.is_empty():
		return names
	return PET_NAMES_DEFAULT.get(kind, ["Zwierzak"])


func _suggest_name(kind: String) -> String:
	var pool := _name_pool(kind)
	return str(pool[randi() % pool.size()])


func show_pet_pick() -> void:
	if step == "pet" or step == "done":
		return
	step = "pet"
	_clear()
	if _room_dim != null:
		create_tween().tween_property(_room_dim, "color:a", 0.55, 0.3)
	var p := K.panel(Pal.KARTON, 26, 20)
	p.custom_minimum_size = Vector2(minf(680.0, get_viewport_rect().size.x - 40.0), 0)
	var v := K.vbox(10)
	p.add_child(v)
	v.add_child(K.title("Zwierzak", 30, Pal.TUSZ))
	var prompt := str(_pet_pick_data().get("prompt", "Na łóżku czeka transporter. Coś w środku się porusza. Kogo zabierzesz w podróż?"))
	var pl := K.lbl(prompt, 15, Pal.TUSZ, "maszyna", true)
	pl.add_theme_constant_override("line_spacing", 4)
	v.add_child(pl)
	var row := K.hbox(10)
	_pet_cards = {}
	for kind in PET_KINDS:
		var k: String = kind
		var info := _kind_info(k)
		var card := K.btn("", "choice", func(): _pick_kind(k))
		card.custom_minimum_size = Vector2(190, 0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv := K.vbox(4)
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cv.offset_left = 10
		cv.offset_right = -10
		cv.offset_top = 8
		cv.offset_bottom = -8
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pic := K.tex(Sprites.pet(k, 72, 0), 72)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(pic)
		var nl := K.lbl(str(info.name), 16, Pal.TUSZ, "maszyna_b")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(nl)
		var dl := K.lbl(str(info.desc), 12, Pal.TUSZ_2, "maszyna", true)
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.add_child(dl)
		card.add_child(cv)
		card.custom_minimum_size.y = 190
		row.add_child(card)
		_pet_cards[k] = card
	v.add_child(row)
	var nr := K.hbox(10)
	var nlbl := K.lbl("Imię:", 15, Pal.TUSZ, "maszyna_b")
	nlbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nr.add_child(nlbl)
	_name_edit = make_line_edit()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_submitted.connect(func(_t): _take())
	nr.add_child(_name_edit)
	nr.add_child(K.btn("Inne imię", "ghost", func():
		_auto_name = _suggest_name(pick_pet)
		_name_edit.text = _auto_name))
	v.add_child(nr)
	var h := K.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(K.btn("Zabierz", "lamp_big", func(): _take()))
	v.add_child(h)
	_center.add_child(p)
	_auto_name = _suggest_name(pick_pet)
	_name_edit.text = _auto_name
	_pick_kind(pick_pet)


## Pole tekstowe w stylu kartki (motyw gry nie ma własnego LineEdit).
static func make_line_edit() -> LineEdit:
	var e := LineEdit.new()
	e.max_length = 18
	e.custom_minimum_size = Vector2(200, 36)
	e.add_theme_font_override("font", Pal.font("maszyna_b"))
	e.add_theme_font_size_override("font_size", 16)
	e.add_theme_color_override("font_color", Pal.TUSZ)
	e.add_theme_color_override("caret_color", Pal.TUSZ)
	e.add_theme_color_override("selection_color", Color(Pal.LAMPA, 0.4))
	for st in ["normal", "focus", "read_only"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Pal.KARTON_3
		sb.border_color = Pal.TUSZ if st == "focus" else Pal.TUSZ_2
		sb.set_border_width_all(2)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		e.add_theme_stylebox_override(st, sb)
	return e


func _pick_kind(kind: String) -> void:
	var was := pick_pet
	pick_pet = kind
	for k in _pet_cards.keys():
		_pet_cards[k].theme_type_variation = "ChoiceOn" if k == kind else "Choice"
	if _name_edit != null and (was != kind or _name_edit.text.strip_edges() == "") and (_name_edit.text == _auto_name or _name_edit.text.strip_edges() == ""):
		_auto_name = _suggest_name(kind)
		_name_edit.text = _auto_name
	if _room != null and _room.has_method("set_pet"):
		_room.call("set_pet", kind)


func _take() -> void:
	if step != "pet":
		return
	var nm := _name_edit.text.strip_edges() if _name_edit != null else ""
	pick_name = nm if nm != "" else _suggest_name(pick_pet)
	if _room != null and _room.has_method("set_pet"):
		_room.call("set_pet", pick_pet)
	_finish()


## Testy: wybór bez klikania kart.
func choose_pet(kind: String, pet_name: String = "") -> void:
	if step != "pet":
		show_pet_pick()
	_pick_kind(kind)
	if pet_name != "" and _name_edit != null:
		_name_edit.text = pet_name
	_take()


func _finish() -> void:
	if step == "done":
		return
	if pick_name == "":
		pick_name = _suggest_name(pick_pet)
	step = "done"
	finished.emit()


## Klik w tło pomija pisanie głosu.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		skip_voice()
