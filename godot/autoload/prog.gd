extends Node
## Drzewko ulepszeń (wersja 0.2). Węzły = Data.meta_upgrades z gałęzią, wymaganiami i warunkiem odblokowania
## (data/tree.json). Punkty (w zapisie: echoes) liczy Cond.run_points() po przegranej (Prompt 20).


## Węzły drzewka (bez ukrytych: m_offline, a_loot, v_auto_tickets, v_auto_kids po Prompcie 5).
func nodes() -> Array:
	refund_hidden()
	var out := []
	for u in Data.meta_upgrades:
		if not bool(u.get("hidden", false)) and (not late(u) or Cond.explosion_known()) and sci_ok(u):
			out.append(u)
	return out


## Węzeł końca gry (unlock.explosion): niewidoczny przed skrawkiem o wybuchu i poza liczeniem 75% drzewka.
func late(u: Dictionary) -> bool:
	return bool(u.get("unlock", {}).get("explosion", false))


## Węzeł wynalazku naukowca (unlock.sci, np. zielony lek): niewidoczny, dopóki naukowiec-sojusznik go nie wynajdzie.
func sci_ok(u: Dictionary) -> bool:
	return not bool(u.get("unlock", {}).get("sci", false)) or Cond.sci_learned()


## Echa wydane na ukryte już węzły wracają do gracza (raz).
func refund_hidden() -> void:
	var m: Dictionary = Game.meta
	if not m.has("upgrades"):
		return
	for u in Data.meta_upgrades:
		if not bool(u.get("hidden", false)):
			continue
		var lvl := int(m.upgrades.get(u.id, 0))
		if lvl <= 0:
			continue
		var back := 0
		for l in lvl:
			back += int(ceil(float(u.base) * pow(float(u.growth), l)))
		m.echoes = int(m.echoes) + back
		m.upgrades.erase(u.id)
		Bus.v2_event.emit("echoes", {"n": back, "why": "refund"})


func branches() -> Array:
	return Data.tree.get("branches", [])


func node(id: String) -> Dictionary:
	return Data.find_by_id(Data.meta_upgrades, id)


func level(id: String) -> int:
	return Game.mu(id)


func cost(id: String) -> int:
	var d := node(id)
	return Game.meta_cost(d) if not d.is_empty() else 0


## Wymagania i warunek odblokowania spełnione (koszt nie gra roli).
func unlocked(id: String) -> bool:
	return _why_locked(node(id)) == ""


func _why_locked(d: Dictionary) -> String:
	if d.is_empty():
		return "Nie ma takiego ulepszenia"
	for r in d.get("requires", []):
		if Game.mu(r) < 1:
			return "Najpierw: " + node(r).get("name", r)
	var u: Dictionary = d.get("unlock", {})
	var st: Dictionary = Game.meta.get("stats", {})
	if u.has("demonVisits") and int(st.get("demonVisits", 0)) < int(u.demonVisits):
		var need := int(u.demonVisits)
		return "Odblokuje się po pierwszym spotkaniu z demonem" if need <= 1 else "Odblokuje się po %d. spotkaniu z demonem (masz %d)" % [need, int(st.get("demonVisits", 0))]
	# Prompt 15: autokliker dopiero po scenie 5 z demonem (bez zdradzania treści sceny)
	if u.has("scene") and not Demon.seen(String(u.scene)):
		return "Odblokuje się po jednej z rozmów z demonem"
	if u.has("loops") and int(Game.meta.get("loops", 0)) < int(u.loops) and int(Game.meta.get("bestStation", 0)) < 30:
		return "Odblokuje się w kolejnej pętli albo po dotarciu do stacji 30"
	if u.has("sci") and not Cond.sci_learned():
		return "Jeszcze nie"
	if u.has("explosion") and not Cond.explosion_known():
		return "Jeszcze nie"
	if u.has("station") and int(Game.meta.get("bestStation", 0)) < int(u.station):
		return "Odblokuje się na stacji %d" % int(u.station)
	return ""


func can_buy(id: String) -> Dictionary:
	var d := node(id)
	var why := _why_locked(d)
	if why != "":
		return {"ok": false, "why": why}
	if Game.mu(id) >= int(d.max):
		return {"ok": false, "why": "Maksymalny poziom"}
	if int(Game.meta.echoes) < cost(id):
		return {"ok": false, "why": "Za mało punktów"}
	return {"ok": true, "why": ""}


func buy(id: String) -> bool:
	if not can_buy(id).ok:
		return false
	var ok := Game.buy_meta(id)
	if ok:
		Bus.v2_event.emit("unlock", {"what": id})
	return ok
