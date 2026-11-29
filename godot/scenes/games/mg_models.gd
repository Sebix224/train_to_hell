extends RefCounted
## Logika gier z demonem, oddzielona od widoku (port Models, Bots i META z minigames.js).
## rng: obiekt z metodami irange(a, b), chance(p), pick(arr), shuffle(arr) — np. autoload Rng.

const SUITS := [
	{"sym": "♠", "name": "pik", "red": false},
	{"sym": "♥", "name": "kier", "red": true},
	{"sym": "♦", "name": "karo", "red": true},
	{"sym": "♣", "name": "trefl", "red": false},
]
const RANK_SHORT := {11: "W", 12: "D", 13: "K", 14: "A"}
const RANK_NAME := {
	2: "dwójka", 3: "trójka", 4: "czwórka", 5: "piątka", 6: "szóstka", 7: "siódemka", 8: "ósemka",
	9: "dziewiątka", 10: "dziesiątka", 11: "walet", 12: "dama", 13: "król", 14: "as",
}
const IDS := ["dice", "highlow", "oczko", "koperty", "bilety"]


# ---------------------------------------------------------------- karty

static func is_figure(c: Dictionary) -> bool:
	return int(c.r) >= 11


static func rank_short(c: Dictionary) -> String:
	return RANK_SHORT.get(int(c.r), str(int(c.r)))


static func card_name(c: Dictionary) -> String:
	return RANK_NAME[int(c.r)] + " " + SUITS[int(c.s)].name


static func make_deck(rng) -> Array:
	var out := []
	for s in 4:
		for r in range(2, 15):
			out.append({"r": r, "s": s})
	return rng.shuffle(out)


static func card_value(c: Dictionary) -> int:
	var r := int(c.r)
	if r == 14:
		return 11
	return 10 if r >= 11 else r


static func hand_info(hand: Array) -> Dictionary:
	var total := 0
	var aces := 0
	for c in hand:
		total += card_value(c)
		if int(c.r) == 14:
			aces += 1
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return {"total": total, "soft": aces > 0}


static func hand_total(hand: Array) -> int:
	return hand_info(hand).total


static func norm_perks(p) -> Dictionary:
	if typeof(p) != TYPE_DICTIONARY:
		p = {}
	return {
		"rerolls": int(p.get("rerolls", 0)),
		"peek": bool(p.get("peek", false)),
		"edge": float(p.get("edge", 0.0)),
		"showOdds": bool(p.get("showOdds", false)),
	}


# ---------------------------------------------------------------- modele

class DiceModel:
	var rng
	var perks: Dictionary
	var rerolls := 0
	var round_no := 0
	var me := [1, 1]
	var demon := [1, 1]
	var bonus := 0

	func _init(r, p: Dictionary) -> void:
		rng = r
		perks = p
		rerolls = p.rerolls

	func roll_me() -> void:
		me = [rng.irange(1, 6), rng.irange(1, 6)]
		bonus = 1 if rng.chance(perks.edge) else 0

	func throw_all() -> void:
		round_no += 1
		demon = [rng.irange(1, 6), rng.irange(1, 6)]
		roll_me()

	func reroll() -> void:
		rerolls -= 1
		roll_me()

	func me_sum() -> int:
		return me[0] + me[1] + bonus

	func demon_sum() -> int:
		return demon[0] + demon[1]

	func outcome() -> String:
		var a := me_sum()
		var b := demon_sum()
		if a == b:
			return "tie"
		return "win" if a > b else "lose"


class HighLowModel:
	var rng
	var perks: Dictionary
	var deck: Array
	var need := 3
	var streak := 0
	var saved := false
	var peek_left := 0
	var peek_info = null
	var offer: Array
	var current = null

	func _init(r, p: Dictionary) -> void:
		rng = r
		perks = p
		deck = M.make_deck(r)
		peek_left = 1 if p.peek else 0
		# Cztery karty do wyboru: bez tego najlepsza strategia daje tylko ok. 39%.
		offer = [deck.pop_back(), deck.pop_back(), deck.pop_back(), deck.pop_back()]

	func choose(i: int) -> void:
		current = offer[i]

	func use_peek() -> Dictionary:
		peek_left -= 1
		var nxt: Dictionary = deck.back()
		peek_info = {"figure": M.is_figure(nxt), "red": M.SUITS[int(nxt.s)].red}
		return peek_info

	func guess(dir: String) -> Dictionary:
		var prev: Dictionary = current
		var nxt: Dictionary = deck.pop_back()
		var tie := int(nxt.r) == int(prev.r)
		var correct := int(nxt.r) > int(prev.r) if dir == "up" else int(nxt.r) < int(prev.r)
		var res: String
		if correct or (tie and perks.edge > 0.0):
			res = "ok"
			streak += 1
		elif not saved and rng.chance(perks.edge):
			saved = true
			res = "saved"
		else:
			res = "bad"
		current = nxt
		peek_info = null
		return {"res": res, "prev": prev, "next": nxt, "tie": tie, "win": streak >= need, "done": res == "bad" or streak >= need}


class OczkoModel:
	var rng
	var perks: Dictionary
	var deck: Array
	var me: Array
	var demon: Array
	var rerolls := 0
	var drew := 0

	func _init(r, p: Dictionary) -> void:
		rng = r
		perks = p
		deck = M.make_deck(r)
		me = [deck.pop_back(), deck.pop_back()]
		demon = [deck.pop_back(), deck.pop_back()]
		rerolls = p.rerolls

	func hit() -> Dictionary:
		var card: Dictionary = deck.pop_back()
		me.append(card)
		drew += 1
		if M.hand_total(me) > 21:
			if rng.chance(perks.edge):
				me.pop_back()
				drew -= 1
				return {"card": card, "undone": true}
			return {"card": card, "bust": true}
		return {"card": card}

	func can_hit() -> bool:
		return deck.size() > 0

	func can_discard() -> bool:
		return rerolls > 0 and drew > 0

	func discard() -> Dictionary:
		rerolls -= 1
		drew -= 1
		return me.pop_back()

	func demon_draw():
		if M.hand_total(demon) >= 17 or deck.is_empty():
			return null
		var c: Dictionary = deck.pop_back()
		demon.append(c)
		return c

	func win() -> bool:
		var a := M.hand_total(me)
		var b := M.hand_total(demon)
		if a > 21:
			return false
		if b > 21:
			return true
		return a > b


class KopertyModel:
	var rng
	var perks: Dictionary
	var fatal := 0
	var opened := [false, false, false, false, false, false]
	var passes := 1
	var edge_used := false
	var safe := -1

	func _init(r, p: Dictionary) -> void:
		rng = r
		perks = p
		fatal = r.irange(0, 5)
		passes = 1 + p.rerolls
		if p.peek:
			var safe_options := []
			for i in 6:
				if i != fatal:
					safe_options.append(i)
			safe = r.pick(safe_options)

	func unopened() -> Array:
		var out := []
		for i in 6:
			if not opened[i]:
				out.append(i)
		return out

	func open(i: int, who: String) -> String:
		opened[i] = true
		if i != fatal:
			return "empty"
		var rest := unopened()
		if who == "me" and not edge_used:
			edge_used = true
			if rest.size() > 0 and rng.chance(perks.edge):
				fatal = rng.pick(rest)
				return "dodged"
		return "fatal"

	func demon_pick() -> int:
		return rng.pick(unopened())


class BiletyModel:
	var rng
	var perks: Dictionary
	var winning := 0
	var picked := -1
	var shown := -1
	var final_pick := -1
	var peeked := -1

	func _init(r, p: Dictionary) -> void:
		rng = r
		perks = p
		winning = r.irange(0, 2)
		if p.peek:
			var empties := []
			for i in 3:
				if i != winning:
					empties.append(i)
			peeked = r.pick(empties)

	func pick(i: int) -> void:
		picked = i
		# Znany pusty bilet demon odsłania zawsze jako pierwszy, żeby wybór odsłony nic nie zdradzał.
		if peeked >= 0 and peeked != i:
			shown = peeked
		else:
			var opts := []
			for x in 3:
				if x != i and x != winning:
					opts.append(x)
			shown = rng.pick(opts)

	func finish(swap: bool) -> Dictionary:
		if swap:
			for x in 3:
				if x != picked and x != shown:
					final_pick = x
		else:
			final_pick = picked
		var hit := final_pick == winning
		if not hit and rng.chance(perks.edge):
			return {"win": true, "flipped": true}
		return {"win": hit, "flipped": false}


## Wewnętrzne klasy odwołują się do statycznych funkcji pliku przez tę stałą.
const M := preload("res://scenes/games/mg_models.gd")


static func make_model(id: String, rng, perks: Dictionary):
	match id:
		"dice":
			return DiceModel.new(rng, perks)
		"highlow":
			return HighLowModel.new(rng, perks)
		"oczko":
			return OczkoModel.new(rng, perks)
		"koperty":
			return KopertyModel.new(rng, perks)
		"bilety":
			return BiletyModel.new(rng, perks)
	return null


# ---------------------------------------------------------------- boty do symulacji

static func _odds_cards(cur: Dictionary, cards: Array) -> Dictionary:
	var up := 0
	var down := 0
	for c in cards:
		if int(c.r) > int(cur.r):
			up += 1
		elif int(c.r) < int(cur.r):
			down += 1
	return {"up": up, "down": down}


static func bot_dice(rng, perks: Dictionary) -> bool:
	var m := DiceModel.new(rng, perks)
	while true:
		m.throw_all()
		while m.outcome() == "lose" and m.rerolls > 0:
			m.reroll()
		var o := m.outcome()
		if o != "tie":
			return o == "win"
	return false


static func bot_highlow(rng, perks: Dictionary) -> bool:
	var m := HighLowModel.new(rng, perks)
	var best := -1
	var best_i := 0
	for i in m.offer.size():
		var o := _odds_cards(m.offer[i], m.deck)
		var sc: int = max(o.up, o.down)
		if sc > best:
			best = sc
			best_i = i
	m.choose(best_i)
	while true:
		var deck: Array = m.deck
		var o := _odds_cards(m.current, deck)
		if m.peek_left > 0 and float(min(o.up, o.down)) / deck.size() > 0.25:
			var info := m.use_peek()
			var filtered := []
			for c in deck:
				if is_figure(c) == info.figure:
					filtered.append(c)
			o = _odds_cards(m.current, filtered)
		var r := m.guess("up" if o.up >= o.down else "down")
		if r.done:
			return r.win
	return false


static func bot_oczko(rng, perks: Dictionary) -> bool:
	var m := OczkoModel.new(rng, perks)
	var up := card_value(m.demon[0])
	while true:
		var info := hand_info(m.me)
		var should := false
		var decided := false
		if perks.peek:
			var d := hand_total(m.demon)
			if d >= 17:
				should = info.total <= d
				decided = true
		if not decided:
			if info.soft:
				should = info.total < 18 or (info.total == 18 and up >= 9)
			elif info.total <= 11:
				should = true
			elif info.total == 12:
				should = up < 4 or up >= 7
			elif info.total <= 16:
				should = up >= 7
			else:
				should = false
		if not should:
			break
		var r := m.hit()
		if r.get("bust", false):
			if m.can_discard():
				m.discard()
			else:
				return false
			break
	while m.demon_draw() != null:
		pass
	return m.win()


static func bot_koperty(rng, perks: Dictionary) -> bool:
	var m := KopertyModel.new(rng, perks)
	while true:
		if m.passes > 0:
			m.passes -= 1
			if m.open(m.demon_pick(), "demon") == "fatal":
				return true
			if m.open(m.demon_pick(), "demon") == "fatal":
				return true
			continue
		var free := m.unopened()
		var choice: int = m.safe if (m.safe >= 0 and free.has(m.safe)) else rng.pick(free)
		if m.open(choice, "me") == "fatal":
			return false
		if m.open(m.demon_pick(), "demon") == "fatal":
			return true
	return false


static func bot_bilety(rng, perks: Dictionary) -> bool:
	var m := BiletyModel.new(rng, perks)
	m.pick(m.peeked if m.peeked >= 0 else 0)
	return m.finish(true).win


static func simulate(id: String, n: int, perks, rng) -> float:
	var p := norm_perks(perks)
	var wins := 0
	for i in n:
		var w := false
		match id:
			"dice":
				w = bot_dice(rng, p)
			"highlow":
				w = bot_highlow(rng, p)
			"oczko":
				w = bot_oczko(rng, p)
			"koperty":
				w = bot_koperty(rng, p)
			"bilety":
				w = bot_bilety(rng, p)
		if w:
			wins += 1
	return float(wins) / maxf(1.0, n)


# ---------------------------------------------------------------- dokładne szanse (perk showOdds)

## Rozkład sumy 2k6: indeks = suma, wartość = prawdopodobieństwo.
static func dist_2d6() -> Array:
	var out := []
	out.resize(13)
	out.fill(0.0)
	for a in range(1, 7):
		for b in range(1, 7):
			out[a + b] += 1.0 / 36.0
	return out


## Szansa wygranej, remisu i przegranej świeżego rzutu (z przewagą +1 z prawdopodobieństwem edge).
static func dice_round_odds(edge: float) -> Dictionary:
	var d := dist_2d6()
	var win := 0.0
	var tie := 0.0
	for a in range(2, 13):
		for b in range(2, 13):
			var pab: float = d[a] * d[b]
			for bonus in [0, 1]:
				var pb := edge if bonus == 1 else 1.0 - edge
				var s: int = a + bonus
				if s > b:
					win += pab * pb
				elif s == b:
					tie += pab * pb
	return {"win": win, "tie": tie, "lose": 1.0 - win - tie}


## Szansa, że przerzut własnych kości przebije znaną sumę demona.
static func dice_reroll_odds(demon_sum: int, edge: float) -> Dictionary:
	var d := dist_2d6()
	var win := 0.0
	var tie := 0.0
	for a in range(2, 13):
		for bonus in [0, 1]:
			var pb := edge if bonus == 1 else 1.0 - edge
			var s: int = a + bonus
			if s > demon_sum:
				win += d[a] * pb
			elif s == demon_sum:
				tie += d[a] * pb
	return {"win": win, "tie": tie}


static func highlow_odds(cur: Dictionary, cards: Array) -> Dictionary:
	var up := 0
	var down := 0
	var tie := 0
	for c in cards:
		if int(c.r) > int(cur.r):
			up += 1
		elif int(c.r) < int(cur.r):
			down += 1
		else:
			tie += 1
	var n := maxf(1.0, cards.size())
	return {"up": up / n, "down": down / n, "tie": tie / n}


## Szansa przebicia przy dobraniu, liczona z kart niewidocznych dla gracza.
static func oczko_bust_odds(me: Array, unseen: Array) -> float:
	if unseen.is_empty():
		return 0.0
	var bust := 0
	for c in unseen:
		var h := me.duplicate()
		h.append(c)
		if hand_total(h) > 21:
			bust += 1
	return float(bust) / unseen.size()


static func pct(x: float) -> String:
	return str(roundi(x * 100.0)) + "%"


static func pct1(x: float) -> String:
	return (str(snappedf(x * 100.0, 0.1)) + "%").replace(".", ",")


# ---------------------------------------------------------------- opisy gier

const NAMES := {
	"dice": "Pojedynek kości",
	"highlow": "Wyżej, niżej",
	"oczko": "Oczko",
	"koperty": "Sześć kopert",
	"bilety": "Trzy bilety",
}
const DESCS := {
	"dice": "Dwie kości na głowę. Wyższa suma zabiera wszystko.",
	"highlow": "Trzy trafienia z rzędu przeciw talii.",
	"oczko": "Dobierasz do dwudziestu jeden. Remis należy do demona.",
	"koperty": "W jednej jest twoje imię. Otwieracie na zmianę.",
	"bilety": "Dwa puste, jeden ważny. Demon proponuje zamianę.",
}


static func rule(id: String, p: Dictionary) -> String:
	match id:
		"dice":
			return "Każdy rzuca dwiema kośćmi, wyższa suma wygrywa, remis to dogrywka."
		"highlow":
			return "Zgadnij, czy następna karta będzie wyższa, trzy trafienia z rzędu wygrywają, as jest najwyższy, " + ("a równa wartość liczy się na twoją korzyść." if p.edge > 0.0 else "a równa wartość oznacza przegraną.")
		"oczko":
			return "Zbliż się do 21 i nie przekrocz, as to 1 lub 11, demon dobiera do 17, a remis należy do niego."
		"koperty":
			return "Otwieracie koperty na zmianę, a kto otworzy tę z twoim imieniem, przegrywa."
		"bilety":
			return "Wybierz bilet, demon odsłoni pusty i zaproponuje zamianę, a wygrywa tylko bilet ważny."
	return ""


static func perk_lines(id: String, p: Dictionary) -> Array:
	var out := []
	match id:
		"dice":
			if p.rerolls > 0:
				out.append("Przerzuty: %d. Możesz przerzucić swoje kości po zobaczeniu wyniku." % p.rerolls)
			if p.edge > 0.0:
				out.append("Przewaga %s: tyle wynosi szansa na +1 do twojej sumy przy każdym rzucie." % pct(p.edge))
		"highlow":
			if p.peek:
				out.append("Podgląd: raz sprawdzisz, czy następna karta jest figurą, i poznasz jej kolor.")
			if p.edge > 0.0:
				out.append("Przewaga %s: tyle wynosi szansa, że jedna błędna odpowiedź w partii ci się upiecze." % pct(p.edge))
		"oczko":
			if p.peek:
				out.append("Podgląd: widzisz zakrytą kartę demona.")
			if p.rerolls > 0:
				out.append("Odrzucenia: %d. Możesz wyrzucić ostatnio dobraną kartę." % p.rerolls)
			if p.edge > 0.0:
				out.append("Przewaga %s: tyle wynosi szansa, że przy przebiciu ostatnia karta się cofnie." % pct(p.edge))
		"koperty":
			if p.rerolls > 0:
				out.append("Dodatkowe przekazania ruchu: %d." % p.rerolls)
			if p.peek:
				out.append("Podgląd: jedna koperta jest oznaczona jako bezpieczna.")
			if p.edge > 0.0:
				out.append("Przewaga %s: tyle wynosi szansa, że twoja pierwsza fatalna koperta okaże się pusta." % pct(p.edge))
		"bilety":
			if p.peek:
				out.append("Podgląd: przed wyborem wiesz, który jeden bilet jest pusty.")
			if p.edge > 0.0:
				out.append("Przewaga %s: tyle wynosi szansa, że przegrany bilet jednak wygra." % pct(p.edge))
	if p.showOdds:
		out.append("Rachunek: przy każdej decyzji widzisz dokładne szanse.")
	return out
