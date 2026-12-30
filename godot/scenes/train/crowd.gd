extends RefCounted
## Pasażerowie w scenie: rozmieszczenie w przedziałach, zachowania z własnym rytmem, wejścia i wyjścia.
## Postać składa się z części (nogi, tułów, ręce, głowa) z Sprites.fig_part, więc animacja to tylko dobór części.

const Art = preload("res://scenes/train/world_art.gd")

const DOOR_X := 23.0
const AISLE_HIP_Y := 204.0      # biodro osoby idącej przejściem (stopy na 226)
const WALK_SPEED := 64.0
## Odpowiedź autorki: pasażerowie siedzą, nie stoją. Autorka (18 grudnia): w wagonie 15 miejsc i każdego widać.
## Przy każdym z trzech stolików trzy osoby (z lewej i z prawej z profilu, trzecia za stolikiem twarzą do gracza),
## pod oknem bez przedziału ławka na sześć osób.
const SEATS := 15
const BAY_SEATS := [3, 6, 3, 3]
const BACK_MOD := Color(0.76, 0.76, 0.8)
const MID_MOD := Color(0.88, 0.88, 0.9)
const COAT := Color("#e8e5f0")      # fartuch naukowca


class Pax:
	var id := 0
	var look: Dictionary
	var hash := 0
	var seat := -1
	var state := "sit"           # sit | enter | sitdown | standup | leave | vanish | appear | photo | taken | fade
	var pos := Vector2.ZERO      # punkt zaczepienia (biodro), piksele logiczne
	var goal := Vector2.ZERO
	var orient := "S"            # S profil | F en face
	var facing := 1
	var back_row := false
	var depth := 2               # 0 przy oknie, 1 w środku, 2 od przejścia
	var standing := false
	var walk_dir := 1
	var walk_t := 0.0
	var t := 0.0
	var act := "idle"
	var act_t := 0.0
	var act_dur := 2.0
	var head := "fwd"            # fwd | viewer | window | left | right | down
	var home_head := "fwd"
	var blink := 2.0
	var breath := 0.0
	var breath_rate := 0.27
	var rng := RandomNumberGenerator.new()
	var need := false
	var shimmer := 0.0
	var changed_at := 0
	var flinch := 0.0
	var scared := 0.0
	var jitter := Vector2.ZERO
	var jitter_t := 0.0
	var partner := -1
	var talk_offset := 0.0
	var gesture := false
	var prop := ""
	var young := false
	var has_hat := false
	var has_glasses := false
	var tH := 15
	var seen := 0
	var lift := false
	var frozen := false
	var glance_t := 0.0
	# rozbudowa: bilety, gapowicze, incydenty, trop zwierzęcia
	var ticket := false
	var stow := false
	var drunk := false
	var fight := false
	var hint := false
	var fight_dir := 1
	var scientist := false        # naukowiec z 22. przystanku: biały fartuch
	var exclaim := false          # „!” nad głową: prośba albo chęć rozmowy (klik otwiera rozmowę)
	var shiny := false            # coś błyszczy przy piersi (zegarek mężczyzny w polarze): „?” obok zamiast „!”
	var lady := ""                # starsza pani z maścią: "use" smaruje ręce, "nap"/"napped" drzemie (torebka na kolanach)
	var glare := false            # po oskarżeniu niewinnego: krzywo patrzy na konduktora
	var avert := false            # sąsiad pani po kradzieży: odwraca wzrok, bo boi się konduktora
	var lady_k := 0.0             # postęp smarowania 0..1 (sucha skóra, kwiat nad głową)
	var hand_at := Vector2.ZERO   # gdzie ostatnio narysowano puszkę maści (dłonie)
	var stress := 0               # Prompt 12: pies wyczuwa stres (1 zwykły, 2 silny strach), 0 = nic
	var mad := false              # obłąkaniec (autorka, 25 grudnia: ma robić coś szalonego); zaślepka do jej animacji


var S: Node
var map := {}
var frame_no := 0
var first := true
var time := 0.0
var bags := {}                 # id starszej pani -> {pos, open}: torebka na kolanach, gdy pani drzemie
var particles: Callable        # spawn(x, y, n, kind, spd)


func _init() -> void:
	S = Engine.get_main_loop().root.get_node("Sprites")


# ---------- układ miejsc ----------


## Zatoka (pod którym oknem) i numer miejsca w niej; (-1, -1) poza wagonem.
static func seat_bay(seat: int) -> Vector2i:
	var s := seat
	if s < 0:
		return Vector2i(-1, -1)
	for b in BAY_SEATS.size():
		if s < int(BAY_SEATS[b]):
			return Vector2i(b, s)
		s -= int(BAY_SEATS[b])
	return Vector2i(-1, -1)


static func seat_info(seat: int, _id: int) -> Dictionary:
	var bk := seat_bay(seat)
	if bk.x < 0:
		return {}
	var bay := bk.x
	var k := bk.y
	var xc: int = Art.CENTERS[bay]
	if Art.BAYS[bay] == "front":
		return {"pos": Vector2(xc - 40 + k * 16, 198), "orient": "F", "facing": 0, "back": false, "depth": 2, "standing": false}
	if k == 2:
		# za stolikiem, twarzą do gracza (stolik rysuje się na nim: Art.table_fore)
		return {"pos": Vector2(xc + 1, 186), "orient": "F", "facing": 0, "back": false, "depth": 2, "standing": false}
	var side := -1 if k == 0 else 1
	return {"pos": Vector2(xc + side * 29, 195), "orient": "S", "facing": -side, "back": false, "depth": 2, "standing": false}


static func partner_seat(seat: int) -> int:
	var bk := seat_bay(seat)
	if bk.x < 0:
		return -1
	if Art.BAYS[bk.x] == "front":
		return seat + 1 if bk.y % 2 == 0 else seat - 1
	return seat - bk.y + [1, 0, 0][bk.y]


# ---------- synchronizacja z widokiem ----------


func sync(list: Array, phase: String, workers: Dictionary) -> void:
	frame_no += 1
	bags.clear()
	for p in list:
		var id := int(p.id)
		var seat := int(p.get("seat", -1))
		var info := seat_info(seat, id)
		var e: Pax = map.get(id)
		var lady := String(p.get("lady", ""))
		if e == null:
			if info.is_empty():
				continue
			e = _spawn(id, p.look, seat, info, phase)
			map[id] = e
		e.lady = lady
		e.lady_k = float(p.get("ladyK", 0.0))
		e.mad = bool(p.get("madman", false))
		if lady == "search" and not info.is_empty() and e.state == "sit":
			bags[id] = {"pos": info.pos, "open": true}
			if e.act == "doze":
				e.act = "idle"
				e.act_dur = 0.0
		if lady == "nap" or lady == "napped":
			# autorka, 18 grudnia: pani drzemie z otwartą torebką na kolanach (zamiast toalety)
			if not info.is_empty() and e.state == "sit":
				bags[id] = {"pos": info.pos, "open": lady == "nap"}
				e.act = "doze"
				e.act_t = 0.0
				e.act_dur = 999.0
		elif e.act == "doze" and e.act_dur >= 999.0:
			e.act_dur = 0.0
		e.seen = frame_no
		e.need = bool(p.get("need", false))
		e.ticket = bool(p.get("ticket", false))
		e.stow = bool(p.get("stow", false))
		e.drunk = bool(p.get("drunk", false))
		e.fight = bool(p.get("fight", false))
		e.hint = bool(p.get("traitorHint", false))
		e.scientist = bool(p.get("scientist", false))
		e.exclaim = bool(p.get("exclaim", false))
		e.shiny = bool(p.get("shiny", false))
		e.stress = int(p.get("stress", 0))
		if e.state in ["leave", "vanish", "photo", "taken", "fade"] and not info.is_empty():
			# wraca (np. po wczytaniu zapisu) — stawiamy na miejscu
			_place(e, seat, info)
			e.state = "sit"
		if seat != e.seat:
			if info.is_empty():
				e.seat = seat
				e.state = "fade"
				e.t = 0.0
			else:
				_move_to_seat(e, seat, info)
		var h: int = S.look_hash(p.look)
		if h != e.hash:
			e.hash = h
			e.look = p.look
			_read_look(e)
			e.shimmer = 0.9
		var ch := int(p.get("changedAt", 0))
		if ch != e.changed_at:
			e.changed_at = ch
			e.shimmer = 0.9
	for id in map.keys():
		var e: Pax = map[id]
		if e.seen != frame_no and not (e.state in ["leave", "vanish", "photo", "taken", "fade"]):
			_start_exit(e, phase, workers.has(id))
	# autorka, 18 grudnia: po kradzieży maści sąsiedzi pani odwracają wzrok (boją się konduktora), dlatego nikt
	# jej nie budzi ani nic nie mówi; trwa to do końca szukania w torebce
	var lady_at := []
	for id in map:
		if map[id].lady in ["napped", "search"] and map[id].state == "sit":
			lady_at.append(map[id].pos)
	# autorka, 30 grudnia: po oskarżeniu niewinnego wagon patrzy krzywo na konduktora, potem odwraca wzrok
	var gl := Cond.glare_now()
	for id in map:
		var e: Pax = map[id]
		e.glare = gl == "look" and e.lady == "" and not e.mad and e.state == "sit"
		e.avert = gl == "avert" and e.lady == "" and not e.mad and e.state == "sit"
		if e.lady != "" or e.state != "sit":
			continue
		for lp in lady_at:
			if absf(e.pos.x - lp.x) < 62.0:
				e.avert = true
	first = false


func _spawn(id: int, look: Dictionary, seat: int, info: Dictionary, phase: String) -> Pax:
	var e := Pax.new()
	e.id = id
	e.look = look
	e.hash = S.look_hash(look)
	e.rng.seed = id * 7919 + 17
	e.breath = e.rng.randf()
	e.breath_rate = 1.0 / e.rng.randf_range(3.0, 4.6)
	e.blink = e.rng.randf_range(0.5, 5.0)
	e.talk_offset = e.rng.randf()
	_read_look(e)
	_place(e, seat, info)
	e.act_dur = e.rng.randf_range(0.5, 4.0)
	if first:
		e.state = "sit"
	elif phase == "black" or phase == "tunnel" or phase == "demon":
		e.state = "appear"
		e.t = 0.0
	else:
		e.state = "enter"
		e.goal = Vector2(info.pos.x, AISLE_HIP_Y) if not info.standing else info.pos
		e.pos = Vector2(DOOR_X, AISLE_HIP_Y)
		e.walk_dir = 1
	return e


func _read_look(e: Pax) -> void:
	e.young = int(e.look.get("age", 1)) == 0
	e.has_hat = int(e.look.get("hat", -1)) >= 0
	e.has_glasses = int(e.look.get("glasses", 0)) == 1
	e.tH = 13 if e.young else 15


func _place(e: Pax, seat: int, info: Dictionary) -> void:
	e.seat = seat
	e.pos = info.pos
	e.orient = info.orient
	e.facing = info.facing
	e.back_row = info.back
	e.depth = int(info.get("depth", 2))
	e.standing = info.standing
	if e.orient == "F":
		e.home_head = ["left", "right", "fwd", "fwd"][e.id % 4]
	else:
		e.home_head = "fwd" if e.id % 3 else "viewer"
	e.head = e.home_head
	e.partner = -1


func _move_to_seat(e: Pax, seat: int, info: Dictionary) -> void:
	e.seat = seat
	if e.state == "sit" and not e.standing:
		e.state = "standup"
		e.t = 0.0
	else:
		e.state = "enter"
	e.goal = Vector2(info.pos.x, AISLE_HIP_Y) if not info.standing else info.pos
	if e.state == "enter" and not e.standing:
		e.pos = Vector2(e.pos.x, AISLE_HIP_Y)


func _start_exit(e: Pax, phase: String, photographed: bool) -> void:
	e.t = 0.0
	if photographed:
		e.state = "photo"
	elif phase == "black":
		e.state = "vanish"
	elif phase == "demon":
		e.state = "taken"
	elif phase == "stop":
		e.state = "standup" if not e.standing else "leave"
		e.goal = Vector2(DOOR_X, AISLE_HIP_Y)
		e.seat = -1
	else:
		e.state = "fade"


# ---------- aktualizacja ----------


## ctx: {phase, speed, beat_idx, reduced, demon, vermin_x: Array}
func update(dt: float, ctx: Dictionary) -> void:
	time += dt
	var phase: String = ctx.phase
	for id in map.keys():
		var e: Pax = map[id]
		e.t += dt
		match e.state:
			"enter", "leave":
				_walk(e, dt)
			"standup":
				if e.t > 0.25:
					var info := seat_info(e.seat, e.id) if e.seat >= 0 else {}
					e.state = "leave" if e.seat < 0 else "enter"
					e.pos = Vector2(e.pos.x, AISLE_HIP_Y)
					e.standing = false
					if not info.is_empty():
						e.goal = Vector2(info.pos.x, AISLE_HIP_Y) if not info.standing else info.pos
					e.t = 0.0
			"sitdown":
				if e.t > 0.22:
					var info2 := seat_info(e.seat, e.id)
					if info2.is_empty():
						e.state = "fade"
					else:
						_place(e, e.seat, info2)
						e.state = "sit"
						e.act = "idle"
						e.act_t = 0.0
						e.act_dur = e.rng.randf_range(1.0, 3.0)
			"vanish":
				if e.t > 0.7 and int(e.t * 10) % 3 == 0 and particles.is_valid():
					particles.call(e.pos.x + e.rng.randf_range(-6, 6), e.pos.y - e.rng.randf_range(0, 30), 1, "void", 22)
				if e.t > 1.6:
					map.erase(id)
					continue
			"appear":
				if e.t > 0.9:
					e.state = "sit"
			"photo":
				if e.t > 0.7:
					map.erase(id)
					continue
			"taken":
				e.pos.x += dt * 26.0
				if int(e.t * 12) % 4 == 0 and particles.is_valid():
					particles.call(e.pos.x, e.pos.y - e.rng.randf_range(0, 30), 1, "meat", 30)
				if e.t > 1.1:
					map.erase(id)
					continue
			"fade":
				if e.t > 0.5:
					map.erase(id)
					continue
			_:
				pass
		if e.state == "sit":
			_behave(e, dt, ctx)
		if e.shimmer > 0.0:
			e.shimmer -= dt
		if e.flinch > 0.0:
			e.flinch -= dt
		if e.scared > 0.0:
			e.scared -= dt
	_pair_fighters()
	if phase != "black":
		_leg_lift(ctx.get("vermin_x", []))


## Kłócący się zwracają się do najbliższego drugiego kłócącego.
func _pair_fighters() -> void:
	var fs: Array = []
	for id in map:
		var e: Pax = map[id]
		if e.fight and e.state == "sit":
			fs.append(e)
	for e in fs:
		var best: Pax = null
		var bd := 1e9
		for o in fs:
			if o == e:
				continue
			var d := absf(o.pos.x - e.pos.x) + absf(o.pos.y - e.pos.y) * 0.5
			if d < bd:
				bd = d
				best = o
		if best != null and absf(best.pos.x - e.pos.x) > 0.5:
			e.fight_dir = 1 if best.pos.x > e.pos.x else -1
		else:
			e.fight_dir = e.facing if e.facing != 0 else 1


func _walk(e: Pax, dt: float) -> void:
	var d := e.goal - e.pos
	var step := WALK_SPEED * dt
	e.walk_dir = 1 if d.x >= 0.0 else -1
	e.walk_t += dt
	if d.length() <= step:
		e.pos = e.goal
		if e.state == "leave":
			e.state = "fade"
			e.t = 0.0
		else:
			var info := seat_info(e.seat, e.id)
			if info.is_empty():
				e.state = "fade"
				e.t = 0.0
			elif info.standing:
				_place(e, e.seat, info)
				e.state = "sit"
			else:
				e.state = "sitdown"
				e.t = 0.0
	else:
		e.pos += d.normalized() * step


func _leg_lift(vx: Array) -> void:
	for id in map:
		var e: Pax = map[id]
		e.lift = false
		if e.state != "sit" or e.standing:
			continue
		var foot := e.pos.x + e.facing * 8.0
		for x in vx:
			if absf(float(x) - foot) < 13.0:
				e.lift = true
				break


func _behave(e: Pax, dt: float, ctx: Dictionary) -> void:
	var phase: String = ctx.phase
	e.frozen = phase == "black"
	if e.frozen:
		return
	e.blink -= dt
	if e.blink < -0.13:
		e.blink = e.rng.randf_range(2.0, 6.5)
	e.breath += dt * e.breath_rate
	# reakcje na fazy mają pierwszeństwo
	if float(ctx.demon) > 0.3:
		if e.act != "fear":
			e.act = "fear"
			e.act_t = 0.0
			e.prop = ""
		e.jitter_t -= dt
		if e.jitter_t <= 0.0:
			e.jitter_t = 0.08
			e.jitter = Vector2(e.rng.randi_range(-1, 1), 0) if e.rng.randf() < 0.5 else Vector2.ZERO
		e.head = "right"
		return
	e.jitter = Vector2.ZERO
	if phase == "tunnel":
		if e.act != "grip":
			e.act = "grip"
			e.prop = ""
			e.glance_t = 0.0
		e.glance_t -= dt
		if e.glance_t <= 0.0:
			e.glance_t = e.rng.randf_range(0.4, 1.1)
			e.head = ["fwd", "viewer", "window", "left", "right"][e.rng.randi_range(0, 4)]
		return
	if e.act in ["fear", "grip"]:
		_end_action(e)
	if e.drunk or e.fight:
		var want := "drunk" if e.drunk else "fight"
		if e.act != want:
			_end_action(e)
			e.act = want
			e.act_t = 0.0
			e.act_dur = 999.0
		e.act_t += dt
		if e.fight:
			e.head = ("left" if e.fight_dir < 0 else "right") if e.orient == "F" else "fwd"
			e.jitter_t -= dt
			if e.jitter_t <= 0.0:
				e.jitter_t = 0.12
				e.jitter = Vector2(e.rng.randi_range(-1, 1), 0)
		else:
			e.head = "fwd" if e.orient == "S" else e.home_head
		return
	if e.act in ["drunk", "fight"]:
		_end_action(e)
	e.act_t += dt
	if e.act_t >= e.act_dur:
		_end_action(e)
		_pick_action(e, phase)


func _end_action(e: Pax) -> void:
	if e.partner >= 0 and map.has(e.partner):
		var p: Pax = map[e.partner]
		if p.act == "talk" and p.partner == e.id:
			p.act = "idle"
			p.partner = -1
			p.head = p.home_head
	e.act = "idle"
	e.partner = -1
	e.prop = ""
	e.gesture = false
	e.head = e.home_head
	e.act_t = 0.0
	e.act_dur = e.rng.randf_range(1.5, 4.5)


func _pick_action(e: Pax, phase: String) -> void:
	var opts := []
	if e.mad:
		# obłąkaniec: kołysze się, mamrocze do nikogo, wpatruje się w gracza (zaślepka do animacji autorki)
		opts = [["rock", 30], ["mutter", 26], ["stare", 18], ["window", 14], ["look", 12]]
	elif phase == "stop":
		opts = [["door", 30], ["window", 22], ["idle", 20], ["viewer", 10], ["talk", 10], ["watch", 8]]
	else:
		opts = [["idle", 22], ["look", 16], ["window", 12], ["viewer", 8], ["doze", 9], ["read", 10], ["talk", 12],
			["watch", 4], ["eat", 5], ["yawn", 4], ["stretch", 3], ["cross", 7]]
		if e.young:
			opts.append(["kick", 12])
		if e.has_hat:
			opts.append(["hat", 3])
		if e.has_glasses:
			opts.append(["glasses", 3])
	if e.standing:
		opts = opts.filter(func(o): return not (o[0] in ["doze", "stretch", "kick", "cross", "read"]))
	var total := 0.0
	for o in opts:
		total += o[1]
	var x := e.rng.randf() * total
	var pick := "idle"
	for o in opts:
		x -= o[1]
		if x <= 0.0:
			pick = o[0]
			break
	e.act = pick
	e.act_t = 0.0
	match pick:
		"idle":
			e.act_dur = e.rng.randf_range(2.0, 6.0)
		"look":
			e.head = "left" if e.rng.randf() < 0.5 else "right"
			e.act_dur = e.rng.randf_range(1.0, 2.6)
		"door":
			e.head = "left"
			e.act_dur = e.rng.randf_range(1.0, 2.5)
		"window":
			e.head = "window"
			e.act_dur = e.rng.randf_range(1.6, 4.5)
		"viewer":
			e.head = "viewer"
			e.act_dur = e.rng.randf_range(1.0, 2.6)
		"doze":
			e.act_dur = e.rng.randf_range(6.0, 14.0)
		"read":
			# odpowiedź autorki: pasażerowie dla zabicia czasu czytają gazety i książki albo oglądają filmy
			e.prop = ["paper", "book", "screen"][e.id % 3] if int(e.look.get("age", 1)) != 2 else ["paper", "book"][e.id % 2]
			e.head = "down"
			e.act_dur = e.rng.randf_range(6.0, 12.0)
		"talk":
			var pseat := partner_seat(e.seat)
			var p: Pax = null
			for id in map:
				var o: Pax = map[id]
				if o.seat == pseat and o.state == "sit" and o.act in ["idle", "look", "window", "viewer"]:
					p = o
					break
			if p == null:
				e.act = "idle"
				e.act_dur = e.rng.randf_range(1.0, 3.0)
				return
			e.act_dur = e.rng.randf_range(3.0, 7.0)
			e.partner = p.id
			p.act = "talk"
			p.act_t = 0.0
			p.act_dur = e.act_dur + 0.5
			p.partner = e.id
			p.prop = ""
			if e.orient == "F":
				e.head = "right" if pseat > e.seat else "left"
				p.head = "left" if pseat > e.seat else "right"
			else:
				e.head = "fwd"
				p.head = "fwd"
			e.gesture = e.rng.randf() < 0.6
			p.gesture = p.rng.randf() < 0.4
		"watch":
			e.head = "down"
			e.act_dur = e.rng.randf_range(1.2, 2.2)
		"eat":
			e.prop = "food" if e.id % 3 else "bread"
			e.act_dur = e.rng.randf_range(3.0, 5.0)
		"yawn":
			e.act_dur = 1.5
		"stretch":
			e.act_dur = 1.7
		"cross":
			e.act_dur = e.rng.randf_range(4.0, 8.0)
		"kick":
			e.act_dur = e.rng.randf_range(3.0, 6.0)
		"hat", "glasses":
			e.act_dur = 1.0
		"rock":
			e.act_dur = e.rng.randf_range(3.0, 7.0)
		"mutter":
			e.act_dur = e.rng.randf_range(2.5, 5.0)
		"stare":
			e.head = "viewer"
			e.act_dur = e.rng.randf_range(2.0, 4.0)
		_:
			e.act_dur = 2.0


func flinch_near(p: Vector2) -> void:
	for id in map:
		var e: Pax = map[id]
		if e.state == "sit" and absf(e.pos.x - p.x) < 44.0:
			e.flinch = 0.16
			e.scared = 0.45


# ---------- poza ----------


## Zwraca {orient, flip, legs, arms, head, hflip, prop, dx, hdy, mod, upper_dx}
func pose(e: Pax, ctx: Dictionary) -> Dictionary:
	var o := {"orient": e.orient, "flip": e.facing < 0, "legs": "still", "arms": "rest", "head": "", "hflip": false,
		"prop": "", "dy": 0, "dx": 0, "hdy": 0, "upper_dx": 0, "mod": [BACK_MOD, MID_MOD, Color.WHITE][clampi(e.depth, 0, 2)]}
	var walking := e.state in ["enter", "leave"]
	if walking or e.state in ["standup", "sitdown"] or (e.state == "fade" and e.seat < 0):
		o.orient = "S"
		o.flip = e.walk_dir < 0
		if walking:
			var f := int(e.walk_t * 8.0) % 4
			o.legs = ["walkA", "stand", "walkC", "stand"][f]
			o.arms = ["swing", "rest", "swingB", "rest"][f]
			o.dy = -1 if f % 2 == 1 else 0
		else:
			o.legs = "stand"
			o.arms = "grip"
			o.dy = 3
		o.head = _head_key(e, "P_fwd", "o", "n", o)
		return o
	var eyes := "o"
	var mouth := "n"
	var reduced: bool = ctx.get("reduced", false)
	var act := e.act
	if not e.frozen:
		if e.blink < 0.0 and not reduced:
			eyes = "c"
	match act:
		"doze":
			eyes = "c"
			o.hdy = 1 if fmod(time * 0.55 + e.id * 0.37, 1.0) < 0.5 else 0
		"read":
			o.arms = "read"
			o.prop = e.prop
			if eyes != "c":
				eyes = "d"
		"talk":
			var speaking := int(e.act_t / 0.9 + (0.0 if e.partner > e.id else 1.0)) % 2 == 0
			if speaking:
				mouth = "o" if fmod(time * 7.0 + e.id * 0.3, 1.0) < 0.5 else "n"
				if e.gesture:
					o.arms = "wave"
		"watch":
			o.arms = "watch"
			if eyes != "c":
				eyes = "d"
		"eat":
			var chew := fmod(e.act_t * 1.6, 1.0)
			o.arms = "face" if chew < 0.45 else "rest"
			o.prop = e.prop if chew < 0.45 else ""
			mouth = "o" if fmod(e.act_t * 5.0, 1.0) < 0.5 else "n"
		"yawn":
			if e.act_t > 0.2 and e.act_t < 1.2:
				mouth = "y"
				eyes = "c"
				o.arms = "face"
		"stretch":
			if e.act_t > 0.15 and e.act_t < 1.5:
				o.arms = "stretch"
				eyes = "c"
				o.hdy = -1
		"cross":
			o.arms = "cross"
		"kick":
			if e.orient == "F":
				o.legs = "kickA" if fmod(e.act_t * 3.0, 1.0) < 0.5 else "kickB"
			else:
				o.legs = "kickA" if fmod(e.act_t * 3.0, 1.0) < 0.5 else "still"
		"hat":
			o.arms = "hat"
		"glasses":
			o.arms = "glasses"
		"drunk":
			var cyc := fmod(e.act_t * 0.33 + e.talk_offset, 1.0)
			if cyc < 0.28:
				o.arms = "face"
				o.prop = "bottle"
				mouth = "o"
				o.hdy = -1
			else:
				o.arms = "rest"
				o.prop = "bottleLap"
			if eyes != "c":
				eyes = "d"
			if not reduced:
				o.upper_dx = roundi(sin(time * 2.1 + e.id) * 1.6)
		"fight":
			var beat := int(e.act_t * 4.0 + e.talk_offset * 3.0) % 3
			o.arms = "wave" if beat != 2 else "cross"
			mouth = "o" if fmod(time * 9.0 + e.id * 0.7, 1.0) < 0.55 else "n"
			if eyes != "c":
				eyes = "w"
			if e.orient == "S":
				o.flip = e.fight_dir < 0
		"fear":
			o.arms = "grip"
			eyes = "w"
			mouth = "o" if fmod(time * 1.3 + e.id * 0.21, 1.0) < 0.3 else "n"
		"grip":
			o.arms = "grip"
			eyes = "w"
		"rock":
			eyes = "w"
			mouth = "o" if fmod(time * 5.0 + e.id * 0.3, 1.0) < 0.35 else "n"
			if not reduced:
				o.upper_dx = roundi(sin(time * 4.2 + e.id) * 2.0)
		"mutter":
			o.arms = "wave" if fmod(e.act_t * 1.3, 1.0) < 0.5 else "rest"
			mouth = "o" if fmod(time * 8.0 + e.id * 0.3, 1.0) < 0.5 else "n"
		"stare":
			eyes = "w"
	if e.lady == "use" and not e.frozen and e.state == "sit":
		# smaruje ręce maścią z kwiatem na wieczku
		o.arms = "read"
		o.prop = "masc"
		eyes = "d"
	var hd := e.head
	if e.mad and act == "mutter" and not e.frozen:
		# mówi raz w lewo, raz w prawo, choć obok nikogo nie ma
		hd = "left" if fmod(e.act_t, 1.2) < 0.6 else "right"
	if e.glare and not e.frozen:
		act = ""
		hd = "viewer"
		o.arms = "cross"
		o.prop = ""
		o.hdy = 0
		eyes = "d"
		mouth = "n"
	if e.avert and not e.frozen:
		# odwraca wzrok: w okno albo w podłogę, ręce zaciśnięte
		act = ""
		hd = "window" if e.id % 2 == 0 else "down"
		o.arms = "grip"
		o.prop = ""
		o.hdy = 0
		eyes = "d"
		mouth = "n"
	if e.lady == "search" and not e.frozen and e.state == "sit":
		# szuka maści w torebce i się rozgląda
		var ph := int(time * 1.4 + e.id) % 3
		hd = ["left", "down", "right"][ph]
		o.arms = "grip"
		o.prop = ""
		eyes = "w" if ph != 1 else "d"
	if e.scared > 0.0 and eyes != "c":
		eyes = "w"
	if e.flinch > 0.0:
		o.dy = -1
	if e.lift:
		o.legs = "lift"
	if e.standing:
		o.legs = "stand"
		if o.arms in ["rest", "cross", "grip"]:
			o.arms = "pole"
		var spd: float = ctx.get("speed", 0.0)
		if not reduced:
			o.upper_dx = roundi(sin(time * 1.3 + e.id * 0.7) * 1.3 * spd)
	# oddech: głowa w górę przy wdechu, gdy nie śpi
	if act != "doze" and not e.frozen and fmod(e.breath, 1.0) < 0.38 and not reduced:
		o.hdy -= 1
	# podskok na złączach szyn
	var beat: int = ctx.get("beat_idx", 0)
	if not reduced and float(ctx.get("speed", 0.0)) > 0.3 and (beat + max(e.seat, 0) * 7) % 5 == 0:
		o.dy += 1
	o.dx = e.jitter.x
	o.head = _head_key(e, hd, eyes, mouth, o)
	return o


## Klucz głowy. Głowy en face i od tyłu rysujemy bez odbicia, profil razem z ciałem.
func _head_key(e: Pax, dir: String, eyes: String, mouth: String, o: Dictionary) -> String:
	var em := eyes + ":" + mouth
	if o.orient == "F":
		match dir:
			"left":
				return "H:l:" + em
			"right":
				return "H:r:" + em
			"window":
				return "H:back:o:n"
			"down":
				return "H:front:" + ("c" if eyes == "c" else "d") + ":" + mouth
			_:
				return "H:front:" + em
	var f := -1 if o.flip else 1
	match dir:
		"viewer":
			return "H:r:" + em if f > 0 else "H:l:" + em
		"window":
			return "H:back:o:n"
		"left":
			if f < 0:
				o.hflip = true
				return "H:P:" + em
			return "H:l:" + em
		"right":
			if f > 0:
				return "H:P:" + em
			return "H:r:" + em
		"down":
			o.hflip = f < 0
			return "H:P:" + ("c" if eyes == "c" else "d") + ":" + mouth
		_:
			o.hflip = f < 0
			return "H:P:" + em


# ---------- rysowanie ----------


func _part(ci: CanvasItem, look: Dictionary, key: String, anchor: Vector2, flip: bool, mod: Color, mask: bool) -> void:
	var p: Dictionary = S.fig_part(look, key, mask)
	if flip:
		ci.draw_set_transform(anchor, 0.0, Vector2(-1, 1))
		ci.draw_texture(p.tex, p.off, mod)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_texture(p.tex, anchor + p.off, mod)


## Rysuje jedną osobę. mask_color != null → sylwetka w tym kolorze.
func draw_pax(ci: CanvasItem, e: Pax, ctx: Dictionary, mask_color = null, extra_off := Vector2.ZERO) -> void:
	var o := pose(e, ctx)
	var anchor := (e.pos + Vector2(o.dx, o.dy) + extra_off).round()
	var mod: Color = o.mod
	var mask := mask_color != null
	if mask:
		mod = mask_color
	var a := 1.0
	match e.state:
		"appear":
			a = floorf(clampf(e.t / 0.9, 0.0, 1.0) * 4.0) / 4.0
		"vanish":
			a = 1.0 if e.t < 0.7 else floorf(clampf(1.0 - (e.t - 0.7) / 0.9, 0.0, 1.0) * 4.0) / 4.0
		"fade":
			a = clampf(1.0 - e.t / 0.5, 0.0, 1.0)
		"taken":
			a = clampf(1.0 - e.t / 1.1, 0.0, 1.0)
	if a <= 0.0:
		return
	mod.a *= a
	var standing_legs: bool = o.legs in ["stand", "walkA", "walkC"]
	var legs_key: String = ("FL:" if o.orient == "F" else "SL:") + o.legs
	var torso_key := "FT" if o.orient == "F" else "ST"
	var arm_key: String = ("FA:" if o.orient == "F" else "SA:") + o.arms
	var flip: bool = o.flip and o.orient == "S"
	var up := anchor + Vector2(o.upper_dx, 0)
	var head_at := up + Vector2(0, o.hdy)
	if e.state == "photo":
		var k := clampf(e.t / 0.7, 0.0, 1.0)
		var sc := 1.0 - k * 0.85
		var tf := Transform2D(0.0, Vector2(sc, sc), 0.0, anchor + Vector2(-k * 60.0, -k * 90.0))
		var white := Color(1, 1, 1, 1.0 - k * 0.6)
		_part_tf(ci, e.look, legs_key, tf, flip, white)
		_part_tf(ci, e.look, torso_key, tf, flip, white)
		_part_tf(ci, e.look, o.head, tf, o.hflip, white)
		ci.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	if e.standing and e.state == "sit":
		var px := anchor.x + (6 if not o.flip else -7)
		ci.draw_rect(Rect2(px, 31, 1, anchor.y + 22 - 31), Color("#4f425a") if not mask else mod)
		ci.draw_rect(Rect2(px + 1, 31, 1, anchor.y + 22 - 31), Color("#6c558a") if not mask else mod)
		ci.draw_rect(Rect2(px - 1, 31, 4, 2), Color("#372e3f") if not mask else mod)
	_part(ci, e.look, legs_key, anchor, flip, mod, mask)
	if not mask and int(e.look.get("gear", 0)) == 1:
		_draw_pack(ci, e, o, up, mod)
	var bag := bag_kind(e.look)
	# Prompt 30: duży plecak w drodze na plecach, na siedzeniu stoi przy nogach
	var walking := e.state in ["enter", "leave"] or standing_legs
	if not mask and bag == 2 and walking and int(e.look.get("gear", 0)) != 1:
		_draw_bigpack_back(ci, e, o, up, mod)
	_part(ci, e.look, torso_key, up, flip, mod, mask)
	var coat := e.scientist and not mask
	if coat:
		_part(ci, e.look, torso_key, up, flip, Color(COAT, 0.86 * mod.a), true)
	if o.orient == "F":
		_part(ci, e.look, arm_key, up, false, mod, mask)
		if coat:
			_part(ci, e.look, arm_key, up, false, Color(COAT, 0.72 * mod.a), true)
		_part(ci, e.look, o.head, head_at, o.hflip, mod, mask)
	else:
		_part(ci, e.look, o.head, head_at, o.hflip, mod, mask)
		_part(ci, e.look, arm_key, up, flip, mod, mask)
		if coat:
			_part(ci, e.look, arm_key, up, flip, Color(COAT, 0.72 * mod.a), true)
	if not mask and bag > 0 and e.state in ["sit", "enter", "leave"] and not (bag == 2 and walking):
		_draw_bag(ci, e, o, anchor, mod, standing_legs, bag)
	if o.prop != "" and not mask:
		_draw_prop(ci, e, o, up, mod)
	if e.state == "taken" and not mask:
		var red := Color(0.42, 0.2, 0.72, 0.5 * a)
		_part(ci, e.look, torso_key, up, flip, red, true)
	if e.act == "doze" and e.state == "sit" and not mask and not ctx.get("reduced", false):
		_draw_z(ci, e, up)
	if e.lady == "use" and e.state == "sit" and not mask and e.hand_at != Vector2.ZERO:
		_draw_lady_hint(ci, e, up, bool(ctx.get("reduced", false)))


## Plecak podróżnika ze zwiniętym kocem (rysowany za tułowiem).
func _draw_pack(ci: CanvasItem, e: Pax, o: Dictionary, up: Vector2, mod: Color) -> void:
	var tH := e.tH
	var back := 0 if o.orient == "F" else (5 if o.flip else -5)
	var x := up.x - 8 + back
	var y := up.y - tH - 1
	var body := Color("#6d6577") * mod
	var dark := Color("#211f23") * mod
	var roll := Color("#cfc8d8") * mod
	# plecak wystaje zza ramion, karimata na górze szersza od barków
	ci.draw_rect(Rect2(x - 1, y + 1, 18, tH), dark)
	ci.draw_rect(Rect2(x, y + 2, 16, tH - 2), body)
	ci.draw_rect(Rect2(x - 3, y - 4, 22, 6), dark)
	ci.draw_rect(Rect2(x - 2, y - 3, 20, 4), roll)
	ci.draw_rect(Rect2(x + 4, y - 3, 1, 4), dark)
	ci.draw_rect(Rect2(x + 12, y - 3, 1, 4), dark)
	# menażka i zwinięta lina po bokach
	ci.draw_rect(Rect2(x + (16 if o.flip else -3), y + tH - 8, 3, 4), Color("#b9b4bf") * mod)
	ci.draw_rect(Rect2(x + (-3 if o.flip else 16), y + 4, 3, 5), Color("#9f97a8") * mod)


## Prompt 30: bagaż pasażera. 1 walizka, 2 duży plecak, 3 czarna walizka na sprzęt z kolorową opaską.
## Stare zapisy: look.suitcase = 1 to okuta walizka.
static func bag_kind(look: Dictionary) -> int:
	return int(look.get("bag", 1 if int(look.get("suitcase", 0)) == 1 else 0))


## Odcienie walizek i plecaków (paleta gry) i kolory opasek zawodu (wyjątek od palety, Prompt 30).
const SUIT_C := [Color("#3d3446"), Color("#4b4a53"), Color("#5a4a6e"), Color("#2c2a31"), Color("#6c6677")]
const PACK_C := [Color("#5d566a"), Color("#454950"), Color("#6a5a7c"), Color("#3a3640"), Color("#77707f")]
const BAND_C := [Color("#3f9a58"), Color("#3e70d6"), Color("#dcb53a"), Color("#c83d3d"), Color("#8e5a2c"), Color("#e9e6ee"), Color("#d872a8"), Color("#e0883a")]


func _draw_bag(ci: CanvasItem, e: Pax, o: Dictionary, anchor: Vector2, mod: Color, standing: bool, bag: int) -> void:
	var f := -1 if o.flip else 1
	var bottom := anchor.y + (22.0 if standing or e.standing else 15.0)
	var v := int(e.look.get("bagV", 0))
	var tone := int(e.look.get("bagC", 0))
	var dark := Color("#141317") * mod
	var metal := Color("#c9c6d6") * mod
	if bag == 3:
		_draw_work_case(ci, anchor, bottom, f, v, int(e.look.get("band", 0)), mod)
		return
	if bag == 2:
		_draw_floor_pack(ci, anchor, bottom, f, v, Color(PACK_C[tone % PACK_C.size()]) * mod, mod)
		return
	var body := Color(SUIT_C[tone % SUIT_C.size()]) * mod
	var hi := body.lightened(0.18)
	match v:
		1:  # wysoka i wąska, dwa pasy
			var x := anchor.x + (7 if f > 0 else -14)
			var y := bottom - 11
			ci.draw_rect(Rect2(x - 1, y - 1, 9, 12), dark)
			ci.draw_rect(Rect2(x, y, 7, 10), body)
			ci.draw_rect(Rect2(x + 2, y - 3, 3, 2), dark)
			ci.draw_rect(Rect2(x + 1, y, 1, 10), hi)
			ci.draw_rect(Rect2(x + 5, y, 1, 10), hi)
			ci.draw_rect(Rect2(x, y + 4, 7, 1), dark)
		2:  # miękka torba z zamkiem i dwoma uszami
			var x := anchor.x + (6 if f > 0 else -18)
			var y := bottom - 6
			ci.draw_rect(Rect2(x, y - 1, 12, 7), dark)
			ci.draw_rect(Rect2(x - 1, y, 14, 5), dark)
			ci.draw_rect(Rect2(x, y, 12, 5), body)
			ci.draw_rect(Rect2(x + 1, y, 10, 1), hi)
			ci.draw_rect(Rect2(x + 3, y - 3, 1, 2), dark)
			ci.draw_rect(Rect2(x + 8, y - 3, 1, 2), dark)
			ci.draw_rect(Rect2(x + 3, y - 4, 6, 1), dark)
			ci.draw_rect(Rect2(x + 11, y + 1, 1, 1), metal)
		3:  # mały kuferek z zapięciem
			var x := anchor.x + (7 if f > 0 else -14)
			var y := bottom - 6
			ci.draw_rect(Rect2(x - 1, y - 1, 9, 7), dark)
			ci.draw_rect(Rect2(x, y, 7, 5), body)
			ci.draw_rect(Rect2(x, y + 1, 7, 1), dark)
			ci.draw_rect(Rect2(x + 3, y + 1, 1, 2), metal)
			ci.draw_rect(Rect2(x + 2, y - 3, 3, 2), dark)
		4:  # stara, szeroka, z dwoma pasami i klamrami
			var x := anchor.x + (6 if f > 0 else -17)
			var y := bottom - 9
			ci.draw_rect(Rect2(x - 1, y - 1, 13, 10), dark)
			ci.draw_rect(Rect2(x, y, 11, 8), body)
			ci.draw_rect(Rect2(x + 2, y, 1, 8), Color("#211d26") * mod)
			ci.draw_rect(Rect2(x + 8, y, 1, 8), Color("#211d26") * mod)
			ci.draw_rect(Rect2(x + 2, y + 3, 1, 1), metal)
			ci.draw_rect(Rect2(x + 8, y + 3, 1, 1), metal)
			ci.draw_rect(Rect2(x + 4, y - 3, 3, 2), dark)
		5:  # z naklejkami z podróży
			var x := anchor.x + (7 if f > 0 else -16)
			var y := bottom - 8
			ci.draw_rect(Rect2(x - 1, y - 1, 11, 9), dark)
			ci.draw_rect(Rect2(x, y, 9, 7), body)
			ci.draw_rect(Rect2(x + 1, y + 1, 3, 2), Color("#d6d0de") * mod)
			ci.draw_rect(Rect2(x + 5, y + 3, 3, 3), Color("#9b86b8") * mod)
			ci.draw_rect(Rect2(x + 2, y + 4, 2, 2), Color("#8d8a94") * mod)
			ci.draw_rect(Rect2(x + 3, y - 3, 3, 2), dark)
		_:  # okuta (pierwsza gra: walizka lekarza)
			var x := anchor.x + (7 if f > 0 else -16)
			var y := bottom - 8
			ci.draw_rect(Rect2(x - 1, y - 1, 11, 9), dark)
			ci.draw_rect(Rect2(x, y, 9, 7), body)
			ci.draw_rect(Rect2(x + 3, y - 3, 3, 2), dark)
			for c in [Vector2(0, 0), Vector2(7, 0), Vector2(0, 5), Vector2(7, 5)]:
				ci.draw_rect(Rect2(x + c.x, y + c.y, 2, 2), metal)
			ci.draw_rect(Rect2(x + 2, y + 3, 5, 1), hi)


## Czarna walizka na sprzęt: dziwny, prostokątny kształt, okute rogi i opaska w kolorze zawodu.
func _draw_work_case(ci: CanvasItem, anchor: Vector2, bottom: float, f: int, v: int, band: int, mod: Color) -> void:
	var black := Color("#18171c") * mod
	var edge := Color("#050506") * mod
	var sheen := Color("#2e2c35") * mod
	var metal := Color("#b9b6c4") * mod
	var bc := Color(BAND_C[clampi(band, 0, BAND_C.size() - 1)]) * mod
	match v:
		1:  # długa i niska, z mniejszą skrzynką na wierzchu
			var x := anchor.x + (6 if f > 0 else -19)
			var y := bottom - 6
			ci.draw_rect(Rect2(x - 1, y - 1, 15, 7), edge)
			ci.draw_rect(Rect2(x + 3, y - 5, 7, 5), edge)
			ci.draw_rect(Rect2(x, y, 13, 5), black)
			ci.draw_rect(Rect2(x + 4, y - 4, 5, 4), black)
			ci.draw_rect(Rect2(x, y + 2, 13, 1), bc)
			ci.draw_rect(Rect2(x + 4, y - 4, 5, 1), sheen)
			ci.draw_rect(Rect2(x, y, 1, 1), metal)
			ci.draw_rect(Rect2(x + 12, y, 1, 1), metal)
			ci.draw_rect(Rect2(x, y + 4, 1, 1), metal)
			ci.draw_rect(Rect2(x + 12, y + 4, 1, 1), metal)
		2:  # wysoka, z wystającym bokiem
			var x := anchor.x + (7 if f > 0 else -15)
			var y := bottom - 12
			ci.draw_rect(Rect2(x - 1, y - 1, 8, 13), edge)
			ci.draw_rect(Rect2(x + (6 if f > 0 else -3), y + 3, 4, 7), edge)
			ci.draw_rect(Rect2(x, y, 6, 11), black)
			ci.draw_rect(Rect2(x + (6 if f > 0 else -2), y + 4, 2, 5), black)
			ci.draw_rect(Rect2(x, y + 5, 6, 2), bc)
			ci.draw_rect(Rect2(x + 1, y, 1, 11), sheen)
			ci.draw_rect(Rect2(x + 2, y - 3, 2, 2), edge)
			ci.draw_rect(Rect2(x, y, 1, 1), metal)
			ci.draw_rect(Rect2(x + 5, y + 10, 1, 1), metal)
		_:  # schodkowa: jeden bok wyższy
			var x := anchor.x + (7 if f > 0 else -17)
			var y := bottom - 10
			var hi_x := x + (0 if f > 0 else 5)
			ci.draw_rect(Rect2(x - 1, y + 2, 12, 9), edge)
			ci.draw_rect(Rect2(hi_x - 1, y - 2, 6, 5), edge)
			ci.draw_rect(Rect2(x, y + 3, 10, 7), black)
			ci.draw_rect(Rect2(hi_x, y - 1, 4, 4), black)
			ci.draw_rect(Rect2(x, y + 5, 10, 2), bc)
			ci.draw_rect(Rect2(hi_x, y - 1, 4, 1), sheen)
			ci.draw_rect(Rect2(x + (6 if f > 0 else 1), y + 1, 3, 2), edge)
			for c in [Vector2(0, 3), Vector2(9, 3), Vector2(0, 9), Vector2(9, 9)]:
				ci.draw_rect(Rect2(x + c.x, y + c.y, 1, 1), metal)


## Duży plecak oparty o siedzenie.
func _draw_floor_pack(ci: CanvasItem, anchor: Vector2, bottom: float, f: int, v: int, body: Color, mod: Color) -> void:
	var dark := Color("#141317") * mod
	var x := anchor.x + (7 if f > 0 else -15)
	var y := bottom - 12
	ci.draw_rect(Rect2(x - 1, y, 10, 12), dark)
	ci.draw_rect(Rect2(x, y + 1, 8, 10), body)
	ci.draw_rect(Rect2(x, y + 1, 8, 4), body.darkened(0.2))
	ci.draw_rect(Rect2(x, y + 5, 8, 1), dark)
	ci.draw_rect(Rect2(x + 2, y + 7, 4, 3), body.lightened(0.12))
	match v:
		1:  # zwinięty koc na górze
			ci.draw_rect(Rect2(x - 1, y - 3, 10, 4), dark)
			ci.draw_rect(Rect2(x, y - 2, 8, 2), Color("#b7afc2") * mod)
		2:  # stelaż wystający nad plecak
			ci.draw_rect(Rect2(x - 1, y - 3, 1, 15), Color("#8f8a98") * mod)
			ci.draw_rect(Rect2(x + 8, y - 3, 1, 15), Color("#8f8a98") * mod)
			ci.draw_rect(Rect2(x - 1, y - 3, 10, 1), Color("#8f8a98") * mod)


## Duży plecak na plecach w drodze (bez karimaty: ta należy do podróżnika).
func _draw_bigpack_back(ci: CanvasItem, e: Pax, o: Dictionary, up: Vector2, mod: Color) -> void:
	var tH := e.tH
	var back := 0 if o.orient == "F" else (5 if o.flip else -5)
	var x := up.x - 7 + back
	var y := up.y - tH
	var body := Color(PACK_C[int(e.look.get("bagC", 0)) % PACK_C.size()]) * mod
	var dark := Color("#141317") * mod
	ci.draw_rect(Rect2(x - 1, y - 2, 16, tH + 3), dark)
	ci.draw_rect(Rect2(x, y - 1, 14, tH + 1), body)
	ci.draw_rect(Rect2(x, y - 1, 14, 3), body.darkened(0.2))


func _part_tf(ci: CanvasItem, look: Dictionary, key: String, tf: Transform2D, flip: bool, mod: Color) -> void:
	var p: Dictionary = S.fig_part(look, key, true)
	ci.draw_set_transform_matrix(tf * Transform2D(0.0, Vector2(-1, 1), 0.0, Vector2.ZERO) if flip else tf)
	ci.draw_texture(p.tex, p.off, mod)


func _draw_prop(ci: CanvasItem, e: Pax, o: Dictionary, up: Vector2, mod: Color) -> void:
	var tH := e.tH
	var ey := -tH - 7
	var f := -1 if o.flip else 1
	var id: String = o.prop
	var at := Vector2.ZERO
	if o.orient == "F":
		match id:
			"paper":
				at = Vector2(-7, -13)
			"book", "screen", "masc":
				at = Vector2(-3, -9)
			"bottleLap":
				at = Vector2(1, -5)
			_:
				at = Vector2(0, ey + 2)
	else:
		match id:
			"paper":
				id = "paperS"
				at = Vector2(7, -tH - 3)
			"book":
				id = "bookS"
				at = Vector2(7, -tH + 2)
			"screen":
				id = "screenS"
				at = Vector2(7, -tH + 2)
			"bottleLap":
				at = Vector2(4, -5)
			"masc":
				at = Vector2(6, -tH + 3)
			_:
				at = Vector2(4, ey + 2)
		if f < 0:
			var tx: Texture2D = S.prop(id)
			at.x = -at.x - tx.get_width()
	ci.draw_texture(S.prop(id), (up + at).round(), mod)
	if id == "masc":
		e.hand_at = (up + at).round()
	if id == "masc" and fmod(time * 1.5 + e.id * 0.3, 1.0) < 0.25:
		ci.draw_rect(Rect2((up + at).round() + Vector2(4, 0), Vector2.ONE), Color(1, 1, 1, 0.9))


func _draw_z(ci: CanvasItem, e: Pax, up: Vector2) -> void:
	var z: Texture2D = S.prop("z")
	for i in 2:
		var k := fmod(time * 0.45 + e.id * 0.13 + i * 0.5, 1.0)
		var x := up.x + (5 if e.facing >= 0 else -8) + roundi(sin(k * 6.0) * 1.5) + i * 2
		var y := up.y - e.tH - 18 - roundi(k * 10.0)
		ci.draw_texture(z, Vector2(x, y), Color(1, 1, 1, 1.0 - k))


func _bob_y(e: Pax) -> int:
	return 0


## Osoby na miejscach siedzących (za aktorami na podłodze).
func seated() -> Array:
	var out: Array = []
	for id in map:
		var e: Pax = map[id]
		if _is_seated_layer(e):
			out.append(e)
	out.sort_custom(func(a, b): return a.pos.y < b.pos.y if a.pos.y != b.pos.y else a.pos.x < b.pos.x)
	return out


## Osoby w przejściu (stoją, idą) — sortowane razem z aktorami po wysokości stóp.
func walkers() -> Array:
	var out: Array = []
	for id in map:
		var e: Pax = map[id]
		if not _is_seated_layer(e):
			out.append(e)
	return out


func _is_seated_layer(e: Pax) -> bool:
	if e.standing:
		return false
	return e.state in ["sit", "appear", "vanish", "photo", "taken"] or (e.state == "fade" and e.seat >= 0)


func foot_y(e: Pax) -> float:
	return e.pos.y + 22.0


func draw_bubbles(ci: CanvasItem, bubble: Texture2D, reduced: bool) -> void:
	for id in map:
		var e: Pax = map[id]
		if not e.need or e.state != "sit" or e.exclaim:
			continue
		var by := e.pos.y - 38 + (0 if reduced else roundi(sin(time * 4.0 + e.seat) * 1.4))
		ci.draw_texture(bubble, Vector2(e.pos.x + 3, by).round())


func draw_shimmer(ci: CanvasItem) -> void:
	var col := Color("#f0eaf7")
	for id in map:
		var e: Pax = map[id]
		if e.shimmer <= 0.0 or int(e.shimmer * 16.0) % 2 != 0:
			continue
		var y := e.pos.y - 40
		for d in [Vector2(-9, 14), Vector2(9, 20), Vector2(-3, 8), Vector2(5, 10)]:
			ci.draw_rect(Rect2(Vector2(e.pos.x, y) + d, Vector2.ONE), col)


## Sylwetki w ciemności czarnej stacji: obrys + czerń + świecące oczy.
func draw_silhouettes(ci: CanvasItem, ctx: Dictionary) -> void:
	var rim := Color("#40434a")
	var black := Color("#040404")
	var eye := Color("#eae6ef")
	for id in map:
		var e: Pax = map[id]
		if e.state == "appear" and e.t < 0.35:
			continue
		draw_pax(ci, e, ctx, rim, Vector2(-1, 0))
		draw_pax(ci, e, ctx, black)
		var ey := e.pos.y - e.tH - 7
		if e.orient == "F" and not e.standing:
			ci.draw_rect(Rect2(e.pos.x - 3, ey, 1, 1), eye)
			ci.draw_rect(Rect2(e.pos.x + 3, ey, 1, 1), eye)
		else:
			ci.draw_rect(Rect2(e.pos.x + (4 if e.facing >= 0 else -5), ey, 1, 1), eye)


## Ikony rozbudowy nad głowami: bilet, gapowicz, trop zwierzęcia, gniew w kłótni, czkawka pijącego.
func draw_flags(ci: CanvasItem, icons: Dictionary, reduced: bool) -> void:
	for id in map:
		var e: Pax = map[id]
		if e.state != "sit":
			continue
		var bob := 0 if reduced else roundi(sin(time * 4.0 + e.seat * 0.7) * 1.4)
		if e.ticket:
			ci.draw_texture(icons.ticket, Vector2(e.pos.x - 14, e.pos.y - 36 + bob).round())
		if e.scientist and (reduced or int(time * 2.5) % 3 != 0):
			# naukowiec: słaby liliowy blask nad głową
			var hy := e.pos.y - e.tH - 19 + bob
			for d in [Vector2(-4, 1), Vector2(0, -1), Vector2(4, 1)]:
				ci.draw_rect(Rect2(Vector2(e.pos.x, hy) + d, Vector2.ONE), Color("#c3aef0"))
		if e.stow:
			ci.draw_texture(icons.stow, Vector2(e.pos.x - 6, e.pos.y - 51 + bob).round())
		if e.shiny:
			_draw_shiny(ci, e, icons, bob, reduced)
		elif e.exclaim:
			_draw_exclaim(ci, e, icons, bob, reduced)
		if e.stress > 0:
			_draw_stress(ci, e, bob, reduced)
		# autorka (9 i 11 grudnia): bez znaku nad zdrajcą („gracz ma go stawiać sam, nic na tacy”); e.hint się nie rysuje
		if e.fight:
			var jump := 0 if reduced else (-2 if int(time * 5.0 + id) % 2 == 0 else 0)
			ci.draw_texture(icons.angry, Vector2(e.pos.x - 5 + e.fight_dir * 5, e.pos.y - e.tH - 31 + jump).round())
		if e.drunk and not reduced:
			for i in 3:
				var k := fmod(time * 0.6 + i * 0.33 + id * 0.11, 1.0)
				var bx := e.pos.x + (5 if e.facing >= 0 else -6) + roundi(sin(k * 7.0 + i) * 2.0)
				var by := e.pos.y - e.tH - 18 - roundi(k * 12.0)
				var s := 2 if i == 1 else 1
				ci.draw_rect(Rect2(bx, by, s, s), Color(0.94, 0.9, 0.8, 1.0 - k))


## Prompt 12 i odpowiedź autorki: co wyczuwa zwierzę. Jedna szara fala nad głową spiętej osoby; nie mówi,
## czego ktoś się boi (kłamca i zdrajca wyglądają tak samo jak ktoś, kto boi się o życie).
func _draw_stress(ci: CanvasItem, e: Pax, bob: int, reduced: bool) -> void:
	var x := e.pos.x + (-15.0 if e.facing >= 0 else 9.0)
	var y := e.pos.y - e.tH - 15.0 + bob
	var col := Color("#b9b3c4")
	var ph := 0.0 if reduced else time * 6.0
	for i in 7:
		var dy := roundi(sin(ph + i * 1.1) * 1.2)
		ci.draw_rect(Rect2(x + i, y + dy, 1, 2), col)


## Torebka na kolanach drzemiącej starszej pani; błyszczy, dopóki maść jest w środku.
func draw_bags(ci: CanvasItem, reduced: bool) -> void:
	for id in bags:
		var b: Dictionary = bags[id]
		var at: Vector2 = (b.pos as Vector2).round() + Vector2(-4, -7)
		ci.draw_rect(Rect2(at + Vector2(1, -3), Vector2(6, 1)), Color("#2c2a31"))
		ci.draw_rect(Rect2(at + Vector2(1, -2), Vector2(1, 2)), Color("#2c2a31"))
		ci.draw_rect(Rect2(at + Vector2(6, -2), Vector2(1, 2)), Color("#2c2a31"))
		ci.draw_rect(Rect2(at, Vector2(8, 6)), Color("#4a3a5a"))
		ci.draw_rect(Rect2(at + Vector2(0, 5), Vector2(8, 1)), Color("#352a42"))
		ci.draw_rect(Rect2(at + Vector2(3, 1), Vector2(2, 1)), Color("#b8b0c4"))
		if bool(b.open):
			var k := 1.0 if reduced else 0.5 + 0.5 * sin(time * 5.0)
			var g := at + Vector2(7, -1)
			ci.draw_rect(Rect2(g, Vector2(1, 1)), Color(1, 1, 1, 0.5 + 0.5 * k))
			if k > 0.6:
				for d in [Vector2(0, -2), Vector2(0, 2), Vector2(-2, 0), Vector2(2, 0)]:
					ci.draw_rect(Rect2(g + d, Vector2.ONE), Color(1, 1, 1, k))


## Klik w torebkę starszej pani (tylko gdy drzemie, a maść jeszcze jest w torebce): id pani albo -1.
func pick_bag(p: Vector2) -> int:
	for id in bags:
		var b: Dictionary = bags[id]
		if bool(b.open) and Rect2((b.pos as Vector2) + Vector2(-7, -12), Vector2(14, 14)).has_point(p):
			return int(id)
	return -1


## Podpowiedź przy smarowaniu (autorka, 18 grudnia: subtelnie, bez słów): przez pierwszą połowę z dłoni sypią się
## jasne łuski suchej skóry, potem dłonie dwa razy błyskają (skóra się poprawia); nad głową pani unosi się i znika
## mały fioletowy kwiat z żółtym środkiem, taki jak na wieczku maści.
func _draw_lady_hint(ci: CanvasItem, e: Pax, up: Vector2, reduced: bool) -> void:
	var k := e.lady_k
	var h := e.hand_at + Vector2(2, 1)
	if k < 0.55:
		for i in 3:
			var f := fmod(time * 0.9 + i * 0.33 + e.id * 0.07, 1.0)
			if reduced:
				f = 0.3 + i * 0.2
			var a := (1.0 - f * 0.7) * (1.0 - 0.6 * k / 0.55)
			var fl := h + Vector2(-2 + i * 2, 2 + roundf(f * 8.0))
			ci.draw_rect(Rect2(fl + Vector2(1, 1), Vector2.ONE), Color(0, 0, 0, 0.35 * a))
			ci.draw_rect(Rect2(fl, Vector2.ONE), Color(0.96, 0.95, 0.93, 0.95 * a))
	elif k < 0.9:
		var g := fmod((k - 0.55) / 0.35 * 2.0, 1.0)
		if g < 0.5 or reduced:
			ci.draw_rect(Rect2(h + Vector2(-1, 0), Vector2.ONE), Color(1, 1, 1, 0.85))
			ci.draw_rect(Rect2(h + Vector2(3, -1), Vector2.ONE), Color(0.95, 0.9, 1.0, 0.7))
	if k > 0.1 and k < 0.85:
		var u := (k - 0.1) / 0.75
		var fa := sin(u * PI) * 0.85
		var c := Vector2(up.x - 2, up.y - e.tH - 15 - roundf(u * 6.0)).round()
		var pet := Color(0.6, 0.39, 0.79, fa)
		for d in [Vector2(1, 0), Vector2(-1, 1), Vector2(3, 1), Vector2(0, 2), Vector2(2, 2)]:
			ci.draw_rect(Rect2(c + d, Vector2.ONE), pet)
		ci.draw_rect(Rect2(c + Vector2(1, 1), Vector2.ONE), Color(0.91, 0.77, 0.28, fa))


## Lewy górny róg ikony „!” (obok „?” gapowicza, gdy oba naraz).
func exclaim_pos(e: Pax) -> Vector2:
	if e.shiny:
		return Vector2(e.pos.x - 19, e.pos.y - 24)
	return Vector2(e.pos.x - 4 + (9 if e.stow else 0), e.pos.y - 53)


## Błyszczący zegarek przy piersi i „?” obok niego (klik otwiera rozmowę).
func _draw_shiny(ci: CanvasItem, e: Pax, icons: Dictionary, bob: int, reduced: bool) -> void:
	var wx := e.pos.x - 4.0
	var wy := e.pos.y - 10.0
	var k := 1.0 if reduced else 0.5 + 0.5 * sin(time * 5.0)
	ci.draw_rect(Rect2(wx, wy, 2, 2), Color(1, 1, 1, 0.6 + 0.4 * k))
	if k > 0.6:
		ci.draw_rect(Rect2(wx + 0.5, wy - 2, 1, 1), Color(1, 1, 1, k))
		ci.draw_rect(Rect2(wx + 0.5, wy + 3, 1, 1), Color(1, 1, 1, k))
		ci.draw_rect(Rect2(wx - 2, wy + 0.5, 1, 1), Color(1, 1, 1, k))
		ci.draw_rect(Rect2(wx + 3, wy + 0.5, 1, 1), Color(1, 1, 1, k))
	ci.draw_texture(icons.stow, (exclaim_pos(e) + Vector2(0, bob)).round())


func _draw_exclaim(ci: CanvasItem, e: Pax, icons: Dictionary, bob: int, reduced: bool) -> void:
	var p := exclaim_pos(e) + Vector2(0, bob)
	# lekkie pulsowanie: co ~1,2 s liliowa obwódka rozbłyska
	var k := 0.0 if reduced else fmod(time * 0.85 + float(e.seat) * 0.17, 1.0)
	if k < 0.35:
		var a := (1.0 - k / 0.35) * 0.8
		var r := Rect2(p - Vector2(1, 1), Vector2(11, 15))
		ci.draw_rect(Rect2(r.position.x + 1, r.position.y, r.size.x - 2, 1), Color(0.76, 0.68, 0.94, a))
		ci.draw_rect(Rect2(r.position.x + 1, r.end.y - 3, r.size.x - 2, 1), Color(0.76, 0.68, 0.94, a))
		ci.draw_rect(Rect2(r.position.x, r.position.y + 1, 1, r.size.y - 4), Color(0.76, 0.68, 0.94, a))
		ci.draw_rect(Rect2(r.end.x - 1, r.position.y + 1, 1, r.size.y - 4), Color(0.76, 0.68, 0.94, a))
	ci.draw_texture(icons.exclaim, p.round())


func entry(id: int):
	return map.get(id)


# ---------- trafienia ----------


## „!” nad głową: rozmowa albo prośba. Pierwszeństwo przed biletem i postacią.
func pick_exclaim(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for id in map:
		var e: Pax = map[id]
		if not e.exclaim or e.state != "sit":
			continue
		var c := exclaim_pos(e) + Vector2(4.5, 6.5)
		var dx := absf(p.x - c.x)
		var dy := absf(p.y - c.y)
		if dx <= 8.0 and dy <= 10.0 and dx + dy < bd:
			bd = dx + dy
			best = id
	return best


func pick_need(p: Vector2) -> int:
	for id in map:
		var e: Pax = map[id]
		if e.need and e.state == "sit" and absf(p.x - (e.pos.x + 9)) <= 11 and absf(p.y - (e.pos.y - 32)) <= 12:
			return id
	return -1


func pick_ticket(p: Vector2) -> int:
	for id in map:
		var e: Pax = map[id]
		if e.ticket and e.state == "sit" and absf(p.x - (e.pos.x - 8.5)) <= 8.5 and absf(p.y - (e.pos.y - 32)) <= 7:
			return id
	return -1


func pick_stow(p: Vector2) -> int:
	for id in map:
		var e: Pax = map[id]
		if e.stow and e.state == "sit" and absf(p.x - (e.pos.x + 0.5)) <= 9 and absf(p.y - (e.pos.y - 44)) <= 10:
			return id
	return -1


## Pijący albo kłócący się: klik w postać (lub gniewny dymek nad nią).
func pick_incident(p: Vector2) -> Dictionary:
	var best := -1
	var best_y := -1e9
	var kind := ""
	for id in map:
		var e: Pax = map[id]
		if e.state != "sit" or not (e.drunk or e.fight):
			continue
		if absf(p.x - e.pos.x) <= 11 and p.y >= e.pos.y - e.tH - 32 and p.y <= e.pos.y + (22 if e.standing else 16):
			if e.pos.y > best_y:
				best_y = e.pos.y
				best = id
				kind = "drunk" if e.drunk else "fight"
	if best < 0:
		return {}
	return {"type": kind, "id": best}


func hover(p: Vector2) -> int:
	var best := -1
	var best_y := -1e9
	for id in map:
		var e: Pax = map[id]
		if e.state != "sit":
			continue
		if absf(p.x - e.pos.x) <= 10 and p.y >= e.pos.y - e.tH - 13 and p.y <= e.pos.y + (22 if e.standing else 16):
			if e.pos.y > best_y:
				best_y = e.pos.y
				best = id
	return best
