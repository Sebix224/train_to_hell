extends Node
## Zapis gry w user://save.json (na Windows: %APPDATA%\Godot\app_userdata\Train to Hell).

const PATH := "user://save.json"
const INT_KEYS := {
	"id": true, "seat": true, "uid": true, "level": true, "age": true, "changedAt": true,
	"station": true, "journey": true, "cycles": true, "journeyCycles": true, "demonVisits": true,
	"target": true, "base": true, "tutorial": true, "loops": true, "echoes": true, "totalEchoes": true,
	"bestStation": true, "bestJourney": true, "loyalty": true, "favor": true, "lootPlan": true,
	"collect": true, "hunt": true, "watch": true, "bought": true, "need": true, "short": true,
	"cid": true, "pt": true, "due": true, "until": true, "left": true, "asked": true, "cardsPlayed": true, "drunk": true, "fight": true, "talked": true,
}
const LOOK_KEYS := {"look": true, "photoLook": true}

## Wyłączenie zapisu (symulacja balansu).
var enabled := true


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


func save() -> void:
	if not enabled:
		return
	var text := serialize()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Nie udało się zapisać gry: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(text)
	f.close()


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


## Wczytuje zapis do Game.meta i Game.run. Zwraca false, gdy nie ma zapisu albo jest uszkodzony.
func load_game() -> bool:
	if not FileAccess.file_exists(PATH):
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("meta")) != TYPE_DICTIONARY:
		return false
	if int(data.meta.get("version", 0)) != 1:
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
	return true


func wipe() -> void:
	if enabled and FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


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
