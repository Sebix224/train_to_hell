extends PanelContainer
## Wspólna skorupa gry z demonem (port makeShell z minigames.js).
## Konkretne gry dziedziczą po tym skrypcie i nadpisują _start().
## Sygnał finished(win) idzie dopiero po kliknięciu "Dalej".

signal finished(win: bool)

const ST := preload("res://scenes/games/mg_style.gd")
const W := preload("res://scenes/games/mg_widgets.gd")
const M := preload("res://scenes/games/mg_models.gd")

var game_id := ""
var ctx: Dictionary
var perks: Dictionary
var rng
var model

var table: VBoxContainer
var status_label: Label
var odds_label: Label
var actions: HBoxContainer
var result_holder: VBoxContainer
var _done := false


func setup(id: String, raw_ctx: Dictionary) -> void:
	game_id = id
	ctx = raw_ctx
	perks = M.norm_perks(raw_ctx.get("perks", {}))
	rng = raw_ctx.get("rng", Rng)
	model = M.make_model(id, rng, perks)


func _ready() -> void:
	theme = ST.theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_theme_stylebox_override("panel", ST.felt_box())
	custom_minimum_size = Vector2(680, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_build()
	_start()


func _draw() -> void:
	var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
	draw_texture_rect(ST.noise_tex(), r, true)
	draw_texture_rect(ST.glow_tex(), r, false)
	draw_texture_rect(ST.vignette_tex(), r, false)


func _build() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	vb.add_child(head)
	var title := ST.label(M.NAMES.get(game_id, game_id), "gotyk", 30, Pal.LAMPA)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(title)
	head.add_child(W.StakeW.new(ctx.get("stake", {"kind": "limb", "label": "Nieznana"})))

	vb.add_child(ST.label(M.rule(game_id, perks), "maszyna", 15, Pal.KARTON, HORIZONTAL_ALIGNMENT_LEFT, true))

	var notes := M.perk_lines(game_id, perks)
	if not notes.is_empty():
		var pl := VBoxContainer.new()
		pl.add_theme_constant_override("separation", 2)
		for t in notes:
			pl.add_child(ST.label("+ " + t, "maszyna", 13, Pal.SNIEDZ, HORIZONTAL_ALIGNMENT_LEFT, true))
		vb.add_child(pl)

	var tbox := PanelContainer.new()
	tbox.add_theme_stylebox_override("panel", ST.table_box())
	tbox.custom_minimum_size = Vector2(0, 210)
	vb.add_child(tbox)
	table = VBoxContainer.new()
	table.alignment = BoxContainer.ALIGNMENT_CENTER
	table.add_theme_constant_override("separation", 12)
	tbox.add_child(table)

	odds_label = ST.label("", "maszyna", 13, Pal.SNIEDZ, HORIZONTAL_ALIGNMENT_CENTER, true)
	odds_label.visible = false
	vb.add_child(odds_label)

	status_label = ST.label("", "maszyna", 15, Pal.LAMPA, HORIZONTAL_ALIGNMENT_CENTER, true)
	status_label.custom_minimum_size = Vector2(0, 22)
	vb.add_child(status_label)

	result_holder = VBoxContainer.new()
	vb.add_child(result_holder)

	actions = HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 10)
	actions.custom_minimum_size = Vector2(0, 46)
	vb.add_child(actions)


## Do nadpisania przez konkretną grę.
func _start() -> void:
	pass


# ---------------------------------------------------------------- pomocnicze

func say(text: String) -> void:
	var f = ctx.get("say")
	if f is Callable and f.is_valid():
		f.call(text)


func sfx(name: String) -> void:
	var f = ctx.get("sfx")
	if f is Callable and f.is_valid():
		f.call(name)
	else:
		Audio.sfx(name)


func wait(ms: float) -> void:
	if not is_inside_tree():
		return
	var t := ms / 1000.0
	if ST.reduced():
		t = minf(t, 0.12)
	await get_tree().create_timer(t).timeout


func alive() -> bool:
	return is_inside_tree() and not is_queued_for_deletion()


func set_status(text: String) -> void:
	status_label.text = text


## Dokładne szanse (perk showOdds). Pusty tekst ukrywa linię.
func set_odds(text: String) -> void:
	if not perks.showOdds:
		return
	odds_label.text = text
	odds_label.visible = text != ""


func pick_line(arr: Array) -> String:
	return arr[randi() % arr.size()]


## list: [{label, fn: Callable, ghost: bool}]
func set_actions(list: Array) -> void:
	_clear_actions()
	var first: Button = null
	for a in list:
		var b := Button.new()
		b.text = a.label
		b.custom_minimum_size = Vector2(0, 44)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if a.get("ghost", false):
			b.theme_type_variation = "MgGhost"
		var fn: Callable = a.fn
		b.pressed.connect(func():
			_clear_actions()
			fn.call()
		)
		actions.add_child(b)
		if first == null:
			first = b
	if first:
		first.call_deferred("grab_focus")


func _clear_actions() -> void:
	for ch in actions.get_children():
		actions.remove_child(ch)
		ch.queue_free()


func end(win: bool, detail: String = "") -> void:
	if _done:
		return
	_done = true
	var box := PanelContainer.new()
	var rb := ST.result_box()
	# wygrana: gruba fioletowa ramka, przegrana: cienka szara
	rb.border_color = ST.WIN_GREEN if win else ST.LOSE_GREY
	rb.set_border_width_all(4 if win else 2)
	box.add_theme_stylebox_override("panel", rb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	box.add_child(vb)
	vb.add_child(ST.label("Wygrana" if win else "Przegrana", "gotyk", 30, ST.WIN_GREEN if win else ST.LOSE_GREY, HORIZONTAL_ALIGNMENT_CENTER))
	var stake_label := str(ctx.get("stake", {}).get("label", "Nieznana"))
	vb.add_child(ST.label(("Stawka zostaje przy tobie: " if win else "Demon zabiera stawkę: ") + stake_label + ".", "maszyna", 15, Pal.TUSZ, HORIZONTAL_ALIGNMENT_CENTER, true))
	if detail != "":
		vb.add_child(ST.label(detail, "maszyna", 13, Pal.TUSZ, HORIZONTAL_ALIGNMENT_CENTER, true))
	result_holder.add_child(box)
	status_label.text = ""
	set_odds("")
	sfx("good" if win else "bad")
	set_actions([{"label": "Dalej", "fn": func(): finished.emit(win)}])
	# odbicie stempla: wejście przez przezroczystość i lekki błysk
	if not ST.reduced():
		box.modulate = Color(1.4, 1.35, 1.6, 0.0)
		var tw := box.create_tween()
		tw.tween_property(box, "modulate", Color.WHITE, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func center_row(sep: int = 16) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", sep)
	return row
