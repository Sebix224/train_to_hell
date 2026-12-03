extends Control
## Tło lobby: pokój konduktora w pociągu (łóżko, krzesło, stół z dziennikiem, kosz, śpiący zwierzak gracza).
## Wnętrze stoi nieruchomo; rusza się tylko widok za oknem, który co kilkanaście sekund przechodzi w inny świat.

const TrainView = preload("res://scenes/train/train_view.gd")
const LOGICAL := Vector2i(480, 270)
const WORLDS := ["mosiadz", "szklo", "czern2", "kosci", "czern1"]
const WORLD_SEC := 14.0
## Niebo każdego świata w lobby: [słońce?, x, y, rozbite?, księżyc?]
const SKIES := {
	"mosiadz": [true, 0.62, 0.25, false, false],
	"szklo": [false, 0.5, 0.3, false, true],
	"czern2": [true, 0.4, 0.2, false, false],
	"kosci": [true, 0.55, 0.22, true, false],
	"czern1": [false, 0.5, 0.3, false, true],
}

var vp: SubViewport
var train
var screen: TextureRect
var t := 0.0
var world_i := -1
var view := {}
var _offset := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color("#0a090d")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	vp = SubViewport.new()
	vp.size = LOGICAL
	vp.disable_3d = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.snap_2d_transforms_to_pixel = true
	add_child(vp)
	train = TrainView.new()
	train.still = true
	vp.add_child(train)
	screen = TextureRect.new()
	screen.texture = vp.get_texture()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen)
	view = {
		"phase": "travel", "stationKind": "safe", "worldId": WORLDS[0], "travelT": 0.5, "dayT": 0.3,
		"blackout": 0.0, "demon": 0.0, "tension": 0.0, "passengers": [], "vermin": [], "loot": [], "pet": null,
		"dim": false, "reduced": false,
		"v2": {"location": "pokoj", "wagon": 0, "wagons": 1, "punching": [], "sky": {}, "faint": 0.0, "illness": "", "ill": 0.0,
			"petKind": "dog", "mech": false, "drone": 0.0},
	}
	set_pet(_last_pet_kind())
	_apply(0)


## Gatunek śpiącego zwierzaka w tle lobby: cat | dog | rabbit.
## kind: cat|dog|rabbit, albo "none" (pokój przed wyborem zwierzaka: posłanie jest puste).
func set_pet(kind: String) -> void:
	view.v2.petKind = kind if kind in ["cat", "dog", "rabbit", "none"] else "dog"


## Ostatni zwierzak gracza (Cond.last_pet, gdy główny ją dopisze); inaczej pies.
func _last_pet_kind() -> String:
	var c = get_node_or_null("/root/Cond")
	if c != null and c.has_method("last_pet"):
		var lp = c.last_pet()
		if typeof(lp) == TYPE_DICTIONARY:
			return String(lp.get("kind", "dog"))
		if typeof(lp) == TYPE_STRING:
			return lp
	return "dog"


## Ustawia świat za oknem (indeks w WORLDS, zawija się); dalej światy zmieniają się same.
func set_world(i: int) -> void:
	_offset = i - int(t / WORLD_SEC)
	_apply(i)


func _apply(i: int) -> void:
	world_i = posmod(i, WORLDS.size())
	var id: String = WORLDS[world_i]
	view.worldId = id
	var sk: Array = SKIES.get(id, SKIES["mosiadz"])
	view.v2.sky = {
		"sun": {"x": sk[1], "y": sk[2], "on": sk[0], "broken": sk[3]},
		"moon": {"x": 1.0 - float(sk[1]), "y": 0.18, "on": sk[4]},
	}


func _process(dt: float) -> void:
	t += dt
	var k := posmod(int(t / WORLD_SEC) + _offset, WORLDS.size())
	if k != world_i:
		_apply(k)
	if Game.get("reduced_motion") != null:
		view.reduced = bool(Game.reduced_motion)
	train.frame(dt, view, {})
