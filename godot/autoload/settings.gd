extends Node
## Globalne ustawienia gracza, niezależne od zapisów: dźwięk, ekran, klawisze. Plik user://settings.cfg.

const PATH := "user://settings.cfg"
const DEFAULTS := {"volume": 0.8, "muted": false, "fullscreen": false, "reduced": false}
const LABELS := {
	"szukaj": "Skasuj bilet",
	"okno": "Okno",
	"odjazd": "Odjazd z postoju",
	"dzwiek": "Dźwięk włącz/wyłącz",
	"pelny_ekran": "Pełny ekran",
	"pauza": "Pauza",
	"turbo": "Przyspieszenie",
	"zapisz": "Zapisz grę",
	"wagon_lewo": "Poprzedni wagon",
	"wagon_prawo": "Następny wagon",
	"pokoj": "Pokój (na dłuższym postoju)",
	"toaleta": "Toaleta",
	"dziennik": "Dziennik",
	"ekwipunek": "Ekwipunek",
	"krafting": "Opis kraftingu (dziennik: maszyny)",
	"tab_1": "Zakładka 1", "tab_2": "Zakładka 2", "tab_3": "Zakładka 3", "tab_4": "Zakładka 4", "tab_5": "Zakładka 5",
	"tab_6": "Zakładka 6", "tab_7": "Zakładka 7", "tab_8": "Zakładka 8", "tab_9": "Zakładka 9",
}

## Polskie nazwy klawiszy specjalnych (litery i cyfry zostają bez zmian).
const KEY_PL := {
	"Escape": "Esc", "Space": "Spacja", "Enter": "Enter", "Backspace": "Backspace", "Tab": "Tab",
	"Left": "Strzałka w lewo", "Right": "Strzałka w prawo", "Up": "Strzałka w górę", "Down": "Strzałka w dół",
	"Delete": "Del", "Insert": "Ins", "Home": "Home", "End": "End", "PageUp": "PgUp", "PageDown": "PgDn",
	"Shift": "Shift", "Ctrl": "Ctrl", "Alt": "Alt", "CapsLock": "Caps Lock", "Comma": ",", "Period": ".",
	"Slash": "/", "Semicolon": ";", "Apostrophe": "'", "BracketLeft": "[", "BracketRight": "]", "Minus": "-", "Equal": "=",
}

var values := {}
var _default_keys := {}
## false w testach: nic nie trafia do user://settings.cfg.
var persist := true


func _ready() -> void:
	for a in LABELS.keys():
		if InputMap.has_action(a):
			_default_keys[a] = InputMap.action_get_events(a).duplicate()
	load_cfg()
	apply.call_deferred()


func get_value(key: String):
	return values.get(key, DEFAULTS.get(key))


func set_value(key: String, v) -> void:
	values[key] = v
	save_cfg()
	apply()


func apply() -> void:
	if has_node("/root/Audio"):
		Audio.set_volume(float(get_value("volume")))
		Audio.set_muted(bool(get_value("muted")))
	Game.reduced_motion = bool(get_value("reduced"))
	var fs: bool = bool(get_value("fullscreen"))
	var mode := DisplayServer.window_get_mode()
	if fs and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fs and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


## [{action, label, key}] do ekranu zmiany klawiszy.
func actions() -> Array:
	var out := []
	for a in LABELS.keys():
		if InputMap.has_action(a):
			out.append({"action": a, "label": LABELS[a], "key": key_text(a)})
	return out


func key_text(action: String) -> String:
	if not InputMap.has_action(action):
		return ""
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var raw: String = ev.as_text_physical_keycode() if ev.physical_keycode != 0 else ev.as_text()
			var parts := raw.split("+")
			for i in parts.size():
				parts[i] = KEY_PL.get(parts[i], parts[i])
			return "+".join(parts)
	return "—"


func rebind(action: String, ev: InputEventKey) -> void:
	if not InputMap.has_action(action):
		return
	var k := InputEventKey.new()
	k.physical_keycode = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
	k.ctrl_pressed = ev.ctrl_pressed
	k.shift_pressed = ev.shift_pressed
	k.alt_pressed = ev.alt_pressed
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, k)
	save_cfg()


func reset_keys() -> void:
	for a in _default_keys.keys():
		InputMap.action_erase_events(a)
		for ev in _default_keys[a]:
			InputMap.action_add_event(a, ev)
	save_cfg()


## Wersja zestawu klawiszy: 2 = pokój pod K (Prompt 4), 3 = toaleta pod O, bo U to opis kraftingu (Prompt 16).
const KEYS_VERSION := 3


func save_cfg() -> void:
	if not persist:
		return
	var cf := ConfigFile.new()
	cf.set_value("meta", "keysVersion", KEYS_VERSION)
	for k in values.keys():
		cf.set_value("game", k, values[k])
	for a in LABELS.keys():
		if not InputMap.has_action(a):
			continue
		for ev in InputMap.action_get_events(a):
			if ev is InputEventKey:
				cf.set_value("keys", a, [ev.physical_keycode, ev.ctrl_pressed, ev.shift_pressed, ev.alt_pressed])
				break
	cf.save(PATH)


func load_cfg() -> void:
	values = DEFAULTS.duplicate()
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in cf.get_section_keys("game") if cf.has_section("game") else []:
		values[k] = cf.get_value("game", k)
	var kv := int(cf.get_value("meta", "keysVersion", 1))
	if cf.has_section("keys"):
		for a in cf.get_section_keys("keys"):
			var v = cf.get_value("keys", a)
			if not InputMap.has_action(a) or typeof(v) != TYPE_ARRAY or v.size() < 4:
				continue
			if kv < 2 and a == "pokoj":
				continue   # dawniej R, teraz domyślnie K
			if kv < 3 and a == "toaleta":
				continue   # dawniej U, teraz domyślnie O
			var k := InputEventKey.new()
			k.physical_keycode = int(v[0])
			k.ctrl_pressed = bool(v[1])
			k.shift_pressed = bool(v[2])
			k.alt_pressed = bool(v[3])
			InputMap.action_erase_events(a)
			InputMap.action_add_event(a, k)
