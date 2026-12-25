extends Node
## Zapisy gry: 4 sloty user://slot_N.json (na Windows: %APPDATA%\Godot\app_userdata\Train to Hell).
## save() to autozapis do bieżącego slotu. Stary user://save.json przechodzi do slotu 1.

const SLOTS := 4
const SLOT_PATH := "user://slot_%d.json"
const LEGACY_PATH := "user://save.json"
const PROFILE_PATH := "user://profile.cfg"
const INT_KEYS := {
	"id": true, "seat": true, "uid": true, "level": true, "age": true, "changedAt": true, "impost": true, "impFirst": true,
	"station": true, "journey": true, "cycles": true, "journeyCycles": true, "demonVisits": true,
	"target": true, "base": true, "tutorial": true, "loops": true, "echoes": true, "totalEchoes": true,
	"bestStation": true, "bestJourney": true, "loyalty": true, "favor": true, "lootPlan": true,
	"collect": true, "hunt": true, "watch": true, "bought": true, "trNext": true, "need": true, "short": true,
	"cid": true, "pt": true, "due": true, "until": true, "left": true, "asked": true, "cardsPlayed": true, "drunk": true, "fight": true, "talked": true,
	"wagon": true, "wagons": true, "cycle": true, "pid": true, "faints": true, "illNext": true, "done": true, "nom": true,
	"oid": true, "tvOid": true, "no": true, "back": true, "waitS": true, "trip": true, "tvPick": true, "boardS": true, "stopH": true, "stopW": true, "offAt": true, "worldSeed": true,
}
const LOOK_KEYS := {"look": true, "photoLook": true}

## Wyłączenie zapisu (symulacja balansu, testy).
var enabled := true
## Bieżący slot (1–4).
var current := 1


func _ready() -> void:
	_migrate_legacy()
	current = last_slot()


func path_for(i: int) -> String:
	return SLOT_PATH % clampi(i, 1, SLOTS)


func serialize() -> String:
	Game.meta.savedAt = Game.now_sec()
	var r = null
	if Game.run != null and not Game.run.over:
		r = Game.run.duplicate(true)
		r.vermin = []
		r.loot = []
		if r.demon != null and (r.demon.stage == "game" or r.demon.stage == "final_game"):
			r.demon.stage = "game_offer" if r.demon.stage == "game" else "final_between"
	return JSON.stringify({"meta": Game.meta, "run": r})


## Autozapis do bieżącego slotu.
func save() -> void:
	save_slot(current)


func save_slot(i: int = -1) -> void:
	if not enabled:
		return
	if i < 1:
		i = current
	var f := FileAccess.open(path_for(i), FileAccess.WRITE)
	if f == null:
		push_warning("Nie udało się zapisać gry: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(serialize())
	f.close()
	current = i
	_write_profile()


func has_save() -> bool:
	for i in range(1, SLOTS + 1):
		if FileAccess.file_exists(path_for(i)):
			return true
	return false


## Wczytuje ostatnio używany slot.
func load_game() -> bool:
	return load_slot(last_slot())


func load_slot(i: int) -> bool:
	var data = _read(i)
	if data == null:
		return false
	data = _normalize(data, "")
	var blank := Game.new_meta()
	for k in data.meta.keys():
		blank[k] = data.meta[k]
	for k in Game.new_meta().settings.keys():
		if not blank.settings.has(k):
			blank.settings[k] = Game.new_meta().settings[k]
	Game.meta = blank
	Game.run = data.get("run")
	if Game.run != null and Game.run.get("over", false):
		Game.run = null
	Game.death = null
	current = i
	_write_profile()
	return true


## Nowa gra w slocie i (nadpisuje go przy pierwszym zapisie).
func new_game(i: int) -> void:
	current = clampi(i, 1, SLOTS)
	Game.meta = Game.new_meta()
	Game.run = null
	Game.death = null
	_write_profile()


func delete_slot(i: int) -> void:
	if enabled and FileAccess.file_exists(path_for(i)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path_for(i)))


## Usuwa bieżący slot (stare API).
func wipe() -> void:
	delete_slot(current)


## [{slot, empty, summary}] dla ekranu „Zapisy”.
func slots() -> Array:
	var out := []
	for i in range(1, SLOTS + 1):
		var data = _read(i)
		if data == null:
			out.append({"slot": i, "empty": true, "summary": {}})
			continue
		var m: Dictionary = data.meta
		var r = data.get("run")
		var st := int(r.station) if r != null else 0
		var stop := stop_of(r)
		var cyc := 0
		if r != null and typeof(r.get("v2")) == TYPE_DICTIONARY:
			cyc = int(r.v2.get("cycle", 0))
		out.append({"slot": i, "empty": false, "summary": {
			"station": st, "stop": stop, "journey": int(r.journey) if r != null else 0, "cycle": cyc,
			"loops": int(m.get("loops", 0)), "savedAt": float(m.get("savedAt", 0)), "inRun": r != null,
			"bestStation": int(m.get("bestStation", 0)), "echoes": int(m.get("echoes", 0)),
			"done": bool(m.get("part1Done", false)),
		}})
	return out


## Numer przystanku z rozkładu (trasa 2–17, jak w pauzie) dla pętli z pliku zapisu, a nie licznik przejechanych
## przystanków. Zapisy sprzed run.stopOff liczą bez przesunięcia, tak jak gra (Data.stop_off). Bez pętli: 0.
func stop_of(r) -> int:
	if typeof(r) != TYPE_DICTIONARY:
		return 0
	return Data.stop_no(int(r.get("station", 0)), maxi(0, int(r.get("stopOff", 0))))


func last_slot() -> int:
	var cf := ConfigFile.new()
	if cf.load(PROFILE_PATH) == OK:
		return clampi(int(cf.get_value("profile", "last_slot", 1)), 1, SLOTS)
	return 1


func _write_profile() -> void:
	if not enabled:
		return
	var cf := ConfigFile.new()
	cf.load(PROFILE_PATH)
	cf.set_value("profile", "last_slot", current)
	cf.save(PROFILE_PATH)


func _read(i: int):
	var p := path_for(i)
	if not FileAccess.file_exists(p):
		return null
	var data = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("meta")) != TYPE_DICTIONARY:
		return null
	if int(data.meta.get("version", 0)) != 1:
		return null
	return data


func _migrate_legacy() -> void:
	if FileAccess.file_exists(LEGACY_PATH) and not FileAccess.file_exists(path_for(1)):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(LEGACY_PATH), ProjectSettings.globalize_path(path_for(1)))
		DirAccess.rename_absolute(ProjectSettings.globalize_path(LEGACY_PATH), ProjectSettings.globalize_path(LEGACY_PATH + ".bak"))


## JSON zwraca liczby jako float; pola identyfikatorów i liczniki zamieniamy z powrotem na int.
func _normalize(v, key: String, in_look: bool = false):
	match typeof(v):
		TYPE_DICTIONARY:
			var look_here := in_look or LOOK_KEYS.has(key)
			for k in v.keys():
				v[k] = _normalize(v[k], k, look_here)
			return v
		TYPE_ARRAY:
			for i in v.size():
				v[i] = _normalize(v[i], key, in_look)
			return v
		TYPE_FLOAT:
			if (in_look or INT_KEYS.has(key)) and v == floorf(v) and absf(v) < 9.0e15:
				return int(v)
			return v
		_:
			return v
