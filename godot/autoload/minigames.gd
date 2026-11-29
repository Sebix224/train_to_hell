extends Node
## Pięć gier z demonem (port minigames.js).
##
## var game := Minigames.create("dice", ctx)   # Control z sygnałem finished(win: bool)
## parent.add_child(game); var win: bool = await game.finished
## ctx = {perks: {rerolls, peek, edge, showOdds}, stake: {kind, label}, say: Callable(text), sfx: Callable(name)}
## Brak ctx.sfx = dźwięki idą prosto do Audio. Logika jest w scenes/games/mg_models.gd.

const M := preload("res://scenes/games/mg_models.gd")
const SCRIPTS := {
	"dice": preload("res://scenes/games/mg_dice.gd"),
	"highlow": preload("res://scenes/games/mg_highlow.gd"),
	"oczko": preload("res://scenes/games/mg_oczko.gd"),
	"koperty": preload("res://scenes/games/mg_koperty.gd"),
	"bilety": preload("res://scenes/games/mg_bilety.gd"),
}

var list: Array = []


func _init() -> void:
	for id in M.IDS:
		list.append({"id": id, "name": M.NAMES[id], "desc": M.DESCS[id]})


func create(id: String, ctx: Dictionary = {}) -> Control:
	if not SCRIPTS.has(id):
		push_error("Nieznana gra: " + id)
		id = "dice"
	var node: Control = SCRIPTS[id].new()
	node.setup(id, ctx)
	return node


## Szansa wygranej bota z rozsądną strategią (Monte Carlo).
func simulate(id: String, n: int, perks: Dictionary = {}, rng = null) -> float:
	return M.simulate(id, n, perks, rng if rng != null else Rng)
