extends Control
## Zastępczy „main” do testu UI-GRA: scena wagonu na cały ekran z V2Hud, panele w arkuszu na środku
## (jak w main.gd: bez zakładek po prawej, Prompt 27 i odpowiedź autorki), nakładki i tosty.
## Ma te same metody, których używają panels.gd, v2_hud.gd i demon_table.gd.

const K = preload("res://scenes/ui/theme_kit.gd")
const PanelsScript = preload("res://scenes/ui/panels.gd")
const RowListScript = preload("res://scenes/ui/row_list.gd")
const HudScript = preload("res://scenes/ui/v2_hud.gd")
const DemonScript = preload("res://scenes/ui/demon_table.gd")
const STAGE_PATH := "res://scenes/train/stage_view.tscn"

var panels
var hud
var demon
var stage
var ov = null
var tab := "wagon"
var _list
var _overlay: Control
var _slot: CenterContainer
var _toasts: VBoxContainer
var _tabs: HFlowContainer
var _sheet: Control
var use_stage := true


func _ready() -> void:
	theme = K.build_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Pal.SCIANA_2
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	panels = PanelsScript.new(self)

	var wrap := Control.new()
	wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.clip_contents = true
	add_child(wrap)
	if use_stage and ResourceLoader.exists(STAGE_PATH):
		stage = load(STAGE_PATH).instantiate()
	else:
		stage = ColorRect.new()
		stage.color = Pal.CZERN
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wrap.add_child(stage)
	hud = HudScript.new(self)
	wrap.add_child(hud)
	_toasts = K.vbox(5)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_toasts.offset_left = -240
	_toasts.offset_right = 240
	_toasts.offset_bottom = -12
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(_toasts)

	# arkusz na środku (jak main._build_sheet), widoczny tylko poza „wagon”
	_sheet = Control.new()
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.visible = false
	add_child(_sheet)
	var sdim := ColorRect.new()
	sdim.color = Color(Pal.CZERN, 0.72)
	sdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(sdim)
	var right := K.panel(Pal.SCIANA, 0, 0)
	right.set_anchors_preset(Control.PRESET_CENTER)
	right.offset_left = -340
	right.offset_right = 340
	right.offset_top = -330
	right.offset_bottom = 330
	_sheet.add_child(right)
	var col := K.vbox(0)
	right.add_child(col)
	_tabs = K.flow(0, 0)
	_tabs.visible = false
	col.add_child(_tabs)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(680, 640)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var mm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		mm.add_theme_constant_override("margin_" + side, 10)
	mm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(mm)
	_list = RowListScript.new()
	mm.add_child(_list)

	demon = DemonScript.new()
	demon.ui = self
	demon.visible = false
	add_child(demon)

	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.visible = false
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(Pal.CZERN, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	_slot = CenterContainer.new()
	_slot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(_slot)
	add_child(_overlay)


func _process(_d: float) -> void:
	if Game.run != null and not Game.run.over:
		refresh_panel(false)


func build_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	for t in PanelsScript.TABS:
		var id: String = t[0]
		var b := K.btn(t[1], "tab_on" if id == tab else "tab", func(): set_tab(id))
		b.visible = PanelsScript.tab_visible(id)
		_tabs.add_child(b)


func set_tab(id: String) -> void:
	tab = id
	_sheet.visible = id != "wagon"
	_list.clear_all()
	build_tabs()
	refresh_panel(true)


func refresh_panel(_force: bool = false) -> void:
	if Game.run == null:
		return
	_list.sync(panels.specs(tab))


func show_overlay(node: Control) -> void:
	for c in _slot.get_children():
		_slot.remove_child(c)
		c.queue_free()
	_slot.add_child(node)
	_overlay.visible = true


func hide_overlay() -> void:
	for c in _slot.get_children():
		_slot.remove_child(c)
		c.queue_free()
	_overlay.visible = false


func overlay_visible() -> bool:
	return _overlay.visible


func playing() -> bool:
	return Game.run != null and not Game.run.over and not _overlay.visible and not demon.visible and not _sheet.visible


func toast(text: String) -> void:
	var p := K.panel(Pal.CZERN, 10, 6, 1, Pal.LAMPA)
	var l := K.lbl(text, 13, Pal.KARTON_3, "maszyna", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 3:
		var c := _toasts.get_child(0)
		_toasts.remove_child(c)
		c.queue_free()
	print("TOAST ", text)


func show_demon() -> void:
	demon.visible = true
	demon.render()


func hide_demon() -> void:
	demon.visible = false
	demon.clear()


func claim_daily() -> void:
	pass


func ask_abandon() -> void:
	pass
