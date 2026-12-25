extends RefCounted
## Napisy końcowe (autorka, 24 grudnia): łąka kończy się czarnym ekranem, potem napisy (sekcje autorki i część
## wymagana przez licencje), zwiastun (pusty pomijany), „Ciąg dalszy nastąpi” i „Koniec”. Licencje z data/licenses.json.

const CreditsScript = preload("res://scenes/ui/end_credits.gd")
const MeadowScript = preload("res://scenes/ui/ending_meadow.gd")


func run(t) -> void:
	_licenses(t)
	_rows(t)
	_trailer(t)
	_meadow(t)
	_credits_scene(t)


## licenses.json się wczytuje, noty fontów są dosłownie takie jak w fonts/OFL-*.txt, tekst licencji jest pełny.
func _licenses(t) -> void:
	var L: Dictionary = Data.licenses()
	var F: Dictionary = L.get("fonts", {})
	var list: Array = F.get("list", [])
	var ofl: Array = F.get("ofl", [])
	t.ok(not L.is_empty() and list.size() == 8 and ofl.size() > 50, "napisy: data/licenses.json się wczytuje (8 not fontów, pełny OFL 1.1)")
	t.ok(FileAccess.get_file_as_string("res://export_presets.cfg").contains("include_filter=\"data/*.json\""), "napisy: licenses.json trafia do eksportu (data/*.json)")
	# każdy font z res://fonts ma notę
	var covered := {}
	for f in list:
		for fn in f.get("files", []):
			covered[String(fn)] = true
	var missing := []
	for fn in DirAccess.get_files_at("res://fonts"):
		if String(fn).ends_with(".ttf") and not covered.has(String(fn)):
			missing.append(fn)
	t.ok(missing.is_empty() and covered.size() == 9, "napisy: nota dla każdego z 9 plików fontów %s" % str(missing))
	# noty i tekst OFL dosłownie z plików fonts/OFL-*.txt (te pliki nie trafiają do eksportu)
	var bad := []
	var notices := {}
	for f in list:
		notices["\n".join(PackedStringArray(f.get("notice", [])))] = true
	for fn in DirAccess.get_files_at("res://fonts"):
		if not (String(fn).begins_with("OFL-") and String(fn).ends_with(".txt")):
			continue
		var lines: PackedStringArray = FileAccess.get_file_as_string("res://fonts/" + fn).replace("\r", "").split("\n")
		var head := PackedStringArray()
		var at := -1
		for i in lines.size():
			if lines[i].begins_with("This Font Software is licensed"):
				break
			head.append(lines[i])
		for i in lines.size():
			if lines[i].begins_with("SIL OPEN FONT LICENSE Version 1.1"):
				at = i - 1
				break
		while head.size() > 0 and head[head.size() - 1] == "":
			head.remove_at(head.size() - 1)
		if not notices.has("\n".join(head)):
			bad.append(fn + ": nota")
		var body := lines.slice(at) if at >= 0 else PackedStringArray()
		while body.size() > 0 and body[body.size() - 1] == "":
			body.remove_at(body.size() - 1)
		if "\n".join(body) != "\n".join(PackedStringArray(ofl)):
			bad.append(fn + ": OFL")
	t.ok(bad.is_empty() and notices.size() == 8, "napisy: noty fontów i OFL 1.1 dosłownie z fonts/OFL-*.txt %s" % str(bad))
	var marck: Array = []
	for f in list:
		if String(f.get("name", "")) == "Marck Script":
			marck = f.get("notice", [])
	t.ok(marck.size() == 2 and String(marck[1]).begins_with("with Reserved Font Name"), "napisy: Marck Script ma notę w 2 liniach (Reserved Font Name)")
	# pełny tekst licencji
	var txt := Data.license_text()
	var all_notes := true
	for f in list:
		for l in f.get("notice", []):
			all_notes = all_notes and txt.contains(String(l))
	t.ok(txt.contains("This game uses Godot Engine, available under the following license:") and txt.contains(Engine.get_license_text().strip_edges()), "licencje: Godot Engine z pełną licencją MIT")
	t.ok(txt.contains("Portions of this software are copyright © 2023 The FreeType Project (www.freetype.org). All rights reserved."), "licencje: FreeType")
	t.ok(txt.contains("This Font Software is licensed under the SIL Open Font License, Version 1.1.") and txt.contains("Open Font License") and all_notes, "licencje: noty wszystkich fontów i SIL Open Font License 1.1")
	t.ok(txt.contains("SIL OPEN FONT LICENSE Version 1.1 - 26 February 2007") and txt.contains("OTHER DEALINGS IN THE FONT SOFTWARE."), "licencje: pełny tekst OFL 1.1")
	var info: Dictionary = Engine.get_license_info()
	var texts_ok := not info.is_empty()
	for k in info.keys():
		texts_ok = texts_ok and txt.contains(String(info[k]).strip_edges())
	t.ok(texts_ok, "licencje: pełne teksty licencji części silnika (Engine.get_license_info, %d)" % info.size())
	var parts_ok := true
	for c in Engine.get_copyright_info():
		parts_ok = parts_ok and txt.contains("- " + String(c.name))
		for p in c.parts:
			parts_ok = parts_ok and txt.contains("License: " + String(p.license))
			for cr in p.copyright:
				parts_ok = parts_ok and txt.contains("© " + String(cr))
	t.ok(parts_ok, "licencje: części silnika z Engine.get_copyright_info (nazwa, prawa autorskie, licencja)")
	var tag := Data.godot_tag()
	var v: Dictionary = Engine.get_version_info()
	t.ok(txt.contains("Godot Engine source code: https://github.com/godotengine/godot (%s)" % tag) and (int(v.minor) != 4 or int(v.patch) != 0 or tag == "4.4-stable"), "licencje: źródła Godota (%s)" % tag)


## Wiersze napisów: sekcje autorki (puste pomija), potem część obowiązkowa.
func _rows(t) -> void:
	var E: Dictionary = Data.story.ending
	var keep: Array = E.get("credits", [])
	var shaped := true
	for s in keep:
		shaped = shaped and typeof(s) == TYPE_DICTIONARY and s.has("head") and s.has("lines")
	t.ok(keep.size() > 0 and shaped, "napisy: miejsca na sekcje autorki (head, lines) w story_v2 ending.credits")
	E.credits = []
	var rows: Array = Data.credits_rows()
	var grids := rows.filter(func(r): return String(r.k) == "grid")
	var texts := ""
	for r in rows:
		texts += str(r.get("t", "")) + "\n"
	t.ok(not rows.is_empty() and String(rows[0].k) == "sub" and String(rows[0].t).contains("Godot Engine"), "napisy bez sekcji autorki zaczynają się od Godota")
	t.ok(grids.size() == 2 and (grids[0].items as Array).size() == 8 and (grids[1].items as Array).size() == Engine.get_copyright_info().size(), "napisy: noty 8 fontów i lista części silnika")
	t.ok(texts.contains("FreeType") and texts.contains("Open Font License") and texts.contains(Data.godot_source_line()) and texts.contains("Permission is hereby granted"), "napisy: FreeType, OFL, źródła Godota, licencja MIT")
	t.ok(rows.filter(func(r): return not ["gap", "grid"].has(String(r.k)) and str(r.get("t", "")) == "").is_empty(), "napisy: bez pustych wierszy")
	var logo := false
	for c in rows:
		if c.has("items"):
			for it in c.items:
				logo = logo or String(it.name) == "Godot Engine logo"
	t.ok(logo, "napisy: pełna lista części silnika (bez obrazka logo, tylko nota)")
	E.credits = [{"head": "", "lines": ["", "  "]}, {"head": "A", "lines": ["b", ""]}, {"head": "", "lines": ["c"]}]
	rows = Data.credits_rows()
	t.ok(rows.size() > 5 and String(rows[0].k) == "head" and String(rows[0].t) == "A" and String(rows[1].t) == "b" and String(rows[2].k) == "gap" and String(rows[3].t) == "c" and String(rows[4].k) == "gap" and bool(rows[4].get("big", false)) and String(rows[5].k) == "sub", "napisy: sekcje autorki przed licencjami, puste pominięte")
	E.credits = keep


func _trailer(t) -> void:
	var E: Dictionary = Data.story.ending
	var keep: Array = E.get("trailer", [])
	t.ok(E.has("trailer") and not E.has("teaser"), "zwiastun: miejsce story_v2 ending.trailer (bez starego teaser przed łąką)")
	E.trailer = ["", "  ", "x"]
	t.ok(Data.trailer_lines() == ["x"], "zwiastun: puste linie pominięte")
	E.trailer = keep


## Łąka kończy się czarnym ekranem: bez napisu i bez przycisku, sama przechodzi dalej.
func _meadow(t) -> void:
	var m = MeadowScript.new()
	t.add_child(m)
	var fired := [0]
	m.finished.connect(func(): fired[0] += 1)
	m.t = m.T_END - 0.05
	m._process(0.01)
	t.ok(fired[0] == 0, "łąka: przed końcem animacji nic się nie dzieje")
	m._process(0.1)
	m._process(0.1)
	var btns := m.get_children().filter(func(c): return c is Button)
	t.ok(fired[0] == 1 and btns.is_empty() and m.T_END > m.T_FADE + 1.2, "łąka: kończy się czarnym ekranem, sama i bez przycisku „Koniec”")
	m.queue_free()


func _credits_scene(t) -> void:
	var E: Dictionary = Data.story.ending
	var keep_tr: Array = E.get("trailer", [])
	var keep_rm := bool(Game.reduced_motion)
	Game.reduced_motion = false
	# przewijanie i przyspieszenie kliknięciem
	var c = CreditsScript.new()
	t.add_child(c)
	t.ok(c.phase == "credits" and c._list.position.y >= c._vs().y - 1.0, "napisy: najpierw czarny ekran (napisy pod dolną krawędzią)")
	c._process(c.WAIT + 0.01)
	var y0: float = c._y
	c._process(0.1)
	var slow: float = c._y - y0
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	c._gui_input(ev)
	var y1: float = c._y
	c._process(0.1)
	var fast: float = c._y - y1
	t.ok(c._list.visible and slow > 0.0 and fast > slow * 4.0, "napisy: przewijają się, kliknięcie przyspiesza (%.1f → %.1f)" % [slow, fast])
	# Esc: od razu „Ciąg dalszy nastąpi”, potem „Koniec”
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	c._input(esc)
	t.ok(c.phase == "next" and String(c._mid.text) == String(E.next) and c._btn == null, "napisy: Esc przeskakuje do „Ciąg dalszy nastąpi”")
	c._process(c.BTN_T + 0.1)
	var fired := [0]
	c.finished.connect(func(): fired[0] += 1)
	t.ok(c._btn != null and String(c._btn.text) == String(E.end), "napisy: przycisk „Koniec” po „Ciąg dalszy nastąpi”")
	if c._btn != null:
		c._btn.emit_signal("pressed")
		c._btn.emit_signal("pressed")
	t.ok(fired[0] == 1, "napisy: „Koniec” kończy raz")
	c.queue_free()
	# pusty zwiastun jest pomijany
	E.trailer = []
	c = CreditsScript.new()
	t.add_child(c)
	c._after_credits()
	t.ok(c.phase == "next", "napisy: pusty zwiastun pominięty")
	c.queue_free()
	# zwiastun z liniami: po kolei, potem „Ciąg dalszy nastąpi”
	E.trailer = ["Raz.", "Dwa."]
	c = CreditsScript.new()
	t.add_child(c)
	c._after_credits()
	var first := String(c._mid.text)
	c._process(30.0)
	var second := String(c._mid.text)
	c._process(30.0)
	t.ok(first == "Raz." and second == "Dwa." and c.phase == "next", "zwiastun: linie po kolei, potem „Ciąg dalszy nastąpi”")
	c.queue_free()
	E.trailer = keep_tr
	# bez animacji: strony zamiast płynięcia, bez rozjaśniania
	Game.reduced_motion = true
	c = CreditsScript.new()
	t.add_child(c)
	c._process(c.WAIT_CALM + 0.01)
	var p0: int = c._page
	c._gui_input(ev)
	c._process(0.01)
	t.ok(c.reduced and c._y == 0.0 and c._page == p0 + 1 and c.pages() > 1, "napisy bez animacji: kliknięcie to następna strona")
	c.skip()
	c._process(0.01)
	t.ok(c.phase == "next" and c._mid.modulate.a == 1.0, "napisy bez animacji: „Ciąg dalszy nastąpi” bez rozjaśniania")
	c.queue_free()
	Game.reduced_motion = keep_rm
