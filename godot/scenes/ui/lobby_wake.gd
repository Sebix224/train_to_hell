extends Control
## Start nowej gry: ciemność i głos demona, przycisk do szybkiego klikania ze śmiechem,
## krótki opis gry i dwie kartki z kieszeni. Na końcu sygnał `finished`.

const K = preload("res://scenes/ui/theme_kit.gd")
const VOICE_FILE := "res://audio/demon_wake.ogg"
const VOICE_DEFAULT := "Wake up, wake up, time for you to click their fate."
const NEED := 15
const HOWTO_DEFAULT := [
	"Jesteś konduktorem. Pociąg jedzie sam i nigdy nie zatrzymuje się na dobre.",
	"Klikaj pasażerów z biletem, żeby je skasować. Kasowanie trwa, a ulepszenia je przyspieszają.",
	"Klikaj w wagonie, żeby szperać. Zbieraj złom, mięso i pieniądze.",
	"Co pięć stacji czeka demon. Bez ludzi i zapasów nie przetrwasz jego daniny.",
]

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
var _note_i := 0
var _notes: Array = []
var _player: AudioStreamPlayer
var _btn_base := Vector2.ZERO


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
	_notes = _load_notes()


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
	v.add_child(K.lbl("Klawisze: %s szperaj · %s/%s wagony · %s pokój · %s toaleta · %s pauza" % [
		Settings.key_text("szukaj"), Settings.key_text("wagon_lewo"), Settings.key_text("wagon_prawo"),
		Settings.key_text("pokoj"), Settings.key_text("toaleta"), Settings.key_text("pauza")], 12, Pal.KARTON_2, "maszyna", true))
	var h := K.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(K.btn("Sięgnij do kieszeni" if not _notes.is_empty() else "Otwórz oczy", "lamp_dark", func(): _after_howto()))
	v.add_child(h)
	_center.add_child(p)


func _after_howto() -> void:
	if _notes.is_empty():
		_finish()
	else:
		_note_i = 0
		_show_note()


# ---------------------------------------------------------------- 4. kartki z kieszeni

func _load_notes() -> Array:
	var n = null
	if Cond.has_method("notes"):
		n = Cond.notes()
	if typeof(n) != TYPE_ARRAY or n.is_empty():
		n = Data.story.get("notes", [])
	return n if typeof(n) == TYPE_ARRAY else []


func _show_note() -> void:
	step = "notes"
	_clear()
	var note = _notes[_note_i]
	var title := ""
	var text := ""
	if typeof(note) == TYPE_DICTIONARY:
		title = str(note.get("title", ""))
		text = str(note.get("text", ""))
	else:
		text = str(note)
	var p := K.panel(Pal.KARTON, 30, 26)
	p.custom_minimum_size = Vector2(minf(600.0, get_viewport_rect().size.x - 40.0), 0)
	p.rotation = deg_to_rad(-1.2 if _note_i % 2 == 0 else 0.9)
	var v := K.vbox(12)
	p.add_child(v)
	v.add_child(K.lbl("Kartka %d z %d" % [_note_i + 1, _notes.size()], 12, Pal.TUSZ_2))
	if title != "":
		v.add_child(K.title(title, 26, Pal.TUSZ))
	var body := K.lbl(text, 16, Pal.TUSZ, "maszyna", true)
	body.add_theme_constant_override("line_spacing", 5)
	v.add_child(body)
	v.add_child(K.lbl("To twoje pismo. Nie pamiętasz, żebyś to pisał.", 12, Pal.TUSZ_2, "maszyna", true))
	var h := K.hbox(8)
	h.alignment = BoxContainer.ALIGNMENT_END
	var last := _note_i >= _notes.size() - 1
	h.add_child(K.btn("Schowaj kartki" if last else "Następna kartka", "", func():
		if last:
			_finish()
		else:
			_note_i += 1
			_show_note()))
	v.add_child(h)
	_center.add_child(p)


func _finish() -> void:
	if step == "done":
		return
	step = "done"
	finished.emit()


## Klik w tło pomija pisanie głosu.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		skip_voice()
