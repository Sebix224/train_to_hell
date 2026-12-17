extends Node
## Dane gry wyeksportowane 1:1 z wersji przeglądarkowej (data/game_data.json).
## Uwaga: JSON w Godocie zwraca wszystkie liczby jako float. Rzutuj int() tam, gdzie trzeba.

var items: Dictionary
var resource_bar: Array
var loot_tables: Dictionary
var jobs: Dictionary
var vermin: Dictionary
var body_parts: Dictionary
var pet_species: Dictionary
var pet_branches: Dictionary
var stations: Array
var gear: Array
var train_parts: Array
var crafts: Array
var meta_upgrades: Array
var tutorial_quests: Array
var quest_pool: Array
var quest_rewards: Array
var boons: Array
var challenges: Array
var daily_rewards: Array
var story: Dictionary
var events: Array
var omens: Array
var people: Dictionary
var odd_names: Array
## Rozbudowa: reguły (expansion_rules.json) + treść w x.c (expansion_content.json)
var x: Dictionary = {}
## Wersja 0.2: drzewko ulepszeń (tree.json) i reguły nowych systemów (v2_rules.json)
var tree: Dictionary = {}
var v2: Dictionary = {}


func _init() -> void:
	var text := FileAccess.get_file_as_string("res://data/game_data.json")
	var d = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Nie udało się wczytać data/game_data.json")
		return
	items = d.items
	resource_bar = d.resourceBar
	loot_tables = d.lootTables
	jobs = d.jobs
	vermin = d.vermin
	body_parts = d.bodyParts
	pet_species = d.petSpecies
	pet_branches = d.petBranches
	stations = d.stations
	gear = d.gear
	train_parts = d.trainParts
	crafts = d.crafts
	meta_upgrades = d.metaUpgrades
	tutorial_quests = d.tutorialQuests
	quest_pool = d.questPool
	quest_rewards = d.questRewards
	boons = d.boons
	challenges = d.challenges
	daily_rewards = d.dailyRewards
	story = d.story
	events = d.events
	omens = d.omens
	people = d.people
	odd_names = d.oddNames
	_load_expansion()
	_load_v2()


# ---------------------------------------------------------------- trasa (Prompt 32, 17 przystanków)
## Stałe przystanki 2–17 (v2_rules.route), pociąg jedzie od pierwszego do ostatniego i dalej, nagle znowu
## od ostatniego do pierwszego. 1 i 18 są tylko na urwanym rozkładzie. n to licznik przejechanych przystanków w pętli.
var route := {}


func _load_route() -> void:
	route.clear()
	for s in v2.get("route", {}).get("stops", []):
		route[int(s.no)] = s
	if route.is_empty():
		return
	var list := []
	for no in range(route_first(), route_last() + 1):
		list.append(stop_info(no))
	stations = list


func route_first() -> int:
	return int(v2.get("route", {}).get("first", 2))


func route_last() -> int:
	return int(v2.get("route", {}).get("last", 17))


## Dzień: od pierwszego przystanku do ostatniego i z powrotem.
func day_len() -> int:
	return maxi(2, 2 * (route_last() - route_first()))


## Numer przystanku na rozkładzie dla licznika n (pierwsza gra: 0 = 4., 1 = 3., 2 = 2., potem 3, 4, 5…).
## Odpowiedź autorki (17 grudnia): od drugiego przebudzenia pociąg rusza z przystanku, na którym konduktor zginął;
## licznik przystanków w życiu zostaje od 2, przesuwa się tylko numer na rozkładzie (run.stopOff).
func stop_off() -> int:
	return int(Game.run.get("stopOff", 0)) if Game != null and Game.run != null else 0


func stop_no(n: int) -> int:
	var a := route_first()
	var b := route_last()
	if n < a:
		return mini(b, a + (a - n))
	var k := (n + stop_off() - a) % day_len()
	return a + k if k <= b - a else a + day_len() - k


## 1: pociąg jedzie w stronę ostatniego przystanku, -1: z powrotem.
func route_dir(n: int) -> int:
	if n < route_first():
		return -1
	return 1 if (n + stop_off() - route_first()) % day_len() < route_last() - route_first() else -1


func stop_info(no: int) -> Dictionary:
	return route.get(no, {"no": no, "name": "P%d" % no, "kind": "safe"})


## Przystanek dla licznika n: zawsze ten sam, świat wokół losowy (stały w obrębie jednej wizyty).
func station_at(n: int) -> Dictionary:
	if route.is_empty():
		return stations[((n - 1) % 5 + 5) % 5]
	var no := stop_no(n)
	var s: Dictionary = stop_info(no).duplicate()
	s.no = no
	s.world = world_at(n, s)
	s.table = String(v2.route.get("tables", {}).get(s.world, s.world)) if String(s.kind) == "safe" else null
	return s


func world_at(n: int, s: Dictionary) -> String:
	if s.has("world"):
		return String(s.world)
	var pool: Array = v2.get("route", {}).get("worlds", ["mosiadz"])
	var seed_v := 0
	var r = Game.get("run")
	if typeof(r) == TYPE_DICTIONARY:
		seed_v = int(r.get("worldSeed", 0))
	return String(pool[posmod(hash("%d:%d" % [seed_v, n]), pool.size())])


## Przystanki, na których ludzie wsiadają i wysiadają (bez stołów demona).
func commute_stops() -> Array:
	var out := []
	for no in range(route_first(), route_last() + 1):
		if String(stop_info(no).kind) != "demon":
			out.append(no)
	return out


func find_by_id(arr: Array, id: String) -> Dictionary:
	for el in arr:
		if el.id == id:
			return el
	return {}


func _read_json(path: String):
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Dokleja dane rozbudowy do istniejących zbiorów (nic nie zastępuje).
func _load_expansion() -> void:
	var rules = _read_json("res://data/expansion_rules.json")
	if typeof(rules) != TYPE_DICTIONARY:
		push_error("Brak data/expansion_rules.json")
		return
	x = rules
	var c = _read_json("res://data/expansion_content.json")
	x.c = c if typeof(c) == TYPE_DICTIONARY else {}
	for u in rules.metaUpgrades:
		meta_upgrades.append(u)
	for tp in rules.trainParts:
		train_parts.append(tp)
	for k in rules.jobs.keys():
		jobs[k] = rules.jobs[k]
	# Prompt 18: materiały, jedzenie i części leżą na półce (bez miejsc w ekwipunku)
	for k in rules.get("materials", {}).keys():
		items[k] = rules.materials[k]
	var st = x.c.get("story", {})
	for t in st.get("topics", []):
		story.topics.append(t)
	for f in st.get("fragments", []):
		story.fragments.append(f)
	x.place_index = {}
	for pl in x.c.get("places", []):
		x.place_index[pl.id] = pl


## Nazwa przedmiotu z półki albo z ekwipunku.
func item_name(id: String) -> String:
	if items.has(id):
		return items[id].name
	if x.has("items") and x.items.has(id):
		return x.items[id].name
	return id


## Wersja 0.2: drzewko (dokleja gałęzie do istniejących ulepszeń i dodaje nowe), reguły i nowa fabuła.
func _load_v2() -> void:
	var t = _read_json("res://data/tree.json")
	if typeof(t) == TYPE_DICTIONARY:
		tree = t
		var place: Dictionary = t.get("place", {})
		for u in meta_upgrades:
			if place.has(u.id):
				for k in place[u.id].keys():
					u[k] = place[u.id][k]
		var have := {}
		for u in meta_upgrades:
			have[u.id] = true
		for n in t.get("nodes", []):
			if not have.has(n.id):
				meta_upgrades.append(n)
	var r = _read_json("res://data/v2_rules.json")
	v2 = r if typeof(r) == TYPE_DICTIONARY else {}
	_load_route()
	for k in v2.get("jobs", {}).keys():
		jobs[k] = v2.jobs[k]
	# Nowa fabuła zastępuje całą starą (łącznie z tematami z rozbudowy), gdy plik istnieje
	var st = _read_json("res://data/story_v2.json")
	if typeof(st) == TYPE_DICTIONARY and st.has("fragments") and st.has("topics"):
		story = st
