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


## Stacja o numerze absolutnym n (1, 2, 3...). Cykl pięciu stacji.
func station_at(n: int) -> Dictionary:
	return stations[((n - 1) % 5 + 5) % 5]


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
	for k in v2.get("jobs", {}).keys():
		jobs[k] = v2.jobs[k]
	# Nowa fabuła zastępuje całą starą (łącznie z tematami z rozbudowy), gdy plik istnieje
	var st = _read_json("res://data/story_v2.json")
	if typeof(st) == TYPE_DICTIONARY and st.has("fragments") and st.has("topics"):
		story = st
