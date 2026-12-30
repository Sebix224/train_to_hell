extends Node
## Drzewko ulepszeń (wersja 0.2). Węzły = Data.meta_upgrades z gałęzią, wymaganiami i warunkiem odblokowania
## (data/tree.json). Punkty (w zapisie: echoes) liczy Cond.run_points() po przegranej (Prompt 20).


## Węzły drzewka (bez ukrytych: m_offline, a_loot, v_auto_tickets, v_auto_kids po Prompcie 5).
func nodes() -> Array:
	refund_hidden()
	var out := []
	for u in Data.meta_upgrades:
		if not bool(u.get("hidden", false)) and (not late(u) or Cond.explosion_known()) and sci_ok(u) and stage_ok(u):
			out.append(u)
	return out


## Prompt 31: węzeł z etapu gry widać (i można kupić) dopiero, gdy ten etap już był, albo gdy jest już kupiony.
## Etap węzła: pole "life" (stage_seen), rozmowa z demonem z unlock.scene i etapy węzłów, których wymaga
## (np. „Szybszy autokliker” czeka razem z „Autoklikerem”).
func stage_ok(u: Dictionary, depth: int = 0) -> bool:
	if u.is_empty() or Game.mu(String(u.get("id", ""))) >= 1:
		return true
	if not stage_seen(String(u.get("life", ""))):
		return false
	var sc := String(u.get("unlock", {}).get("scene", ""))
	if sc != "" and not Demon.seen(sc):
		return false
	if depth < 8:
		for r in u.get("requires", []):
			if not stage_ok(node(String(r)), depth + 1):
				return false
	return true


## Czy etap już był. Klucz z v2_rules.lives: życie z tym etapem już się skończyło (meta.loops = skończone życia;
## Game.die zwiększa je przed ekranem śmierci, więc Cond.life_ok mówi tam już o następnym życiu, nie o tym, co było).
## Klucza nie ma w tabeli: bez ograniczenia (jak Cond.life_ok). "cards": gracz doszedł już do gry w karty (Ext.cards_seen).
func stage_seen(key: String) -> bool:
	if key == "":
		return true
	if key == "cards":
		return Ext.cards_seen()
	# Zwolnienie Z (autorka, 25 grudnia) to nie etap fabuły, tylko pomoc na swoje życie (lives.slow): węzeł widać już
	# na ekranie śmierci przed tym życiem (tam Cond.life_ok mówi o następnym życiu), żeby gracz mógł go użyć w tym życiu.
	if key == "slow":
		return Cond.life_ok(key)
	var need = Cond._rule(["lives", key])
	return need == null or int(Game.meta.get("loops", 0)) >= int(need)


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


## Gałęzie z choć jednym widocznym węzłem (Prompt 31: sama nazwa pustej gałęzi „Autokliker” zdradzałaby autokliker przed jego etapem).
func branches() -> Array:
	var used := {}
	for u in nodes():
		used[String(u.get("branch", ""))] = true
	var out := []
	for b in Data.tree.get("branches", []):
		if used.has(String(b.get("id", ""))):
			out.append(b)
	return out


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
		return "Odblokuje się w kolejnej pętli albo po dotarciu do przystanku 30"
	if u.has("sci") and not Cond.sci_learned():
		return "Jeszcze nie"
	if u.has("explosion") and not Cond.explosion_known():
		return "Jeszcze nie"
	if u.has("station") and int(Game.meta.get("bestStation", 0)) < int(u.station):
		return "Odblokuje się na przystanku %d" % int(u.station)
	# Prompt 31: węzła z etapu, który jeszcze nie był, nie widać, więc nie da się go też kupić
	if not stage_ok(d):
		return "Jeszcze nie"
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
