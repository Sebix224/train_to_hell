extends RefCounted
## Pakiet B: historie gapowiczów i rozmowy z wersji 0.1 zgodne z decyzjami autorki: pociągu nikt nie prowadzi,
## jeden konduktor (tylko on kasuje), światy losowe przy każdej wizycie, bez nowych przystanków, trasa 2–17
## tam i z powrotem (1. przystanek urwany), nazwy przystanków po angielsku, bez narracji po wyrzuceniu pasażera.

## Historie wyłączone z losowania ("off": true); zostają w pliku dla starych zapisów.
const OFF := ["gap01", "gap02", "gap03", "gap06", "gap07", "gap08", "gap11", "gap12", "gap13", "gap15", "gap17", "gap19",
	"gap20", "gap21", "gap23", "gap26", "gap28", "gap29", "gap30", "gap31", "gap32", "gap34", "gap37", "gap38", "gap39", "gap40"]
## Polskie nazwy przystanków i wymyślone przystanki (zwykłe słowa, np. kości do gry, nie pasują do wzorca).
const PL_STOPS := "Bezimienn|Szklan(e|ych|ymi) Ogrod|Ogrod(ach|ów)|Odwrotn|Stacj(a|i|ę|ą) Kości|Zaułk|Zaułek|Zielon(a|ej) Przełęcz|Złot(y|ego) Dworz"


func run(t) -> void:
	var all: Array = Ext._lines(["stowaways"])
	var pool: Array = Ext.stow_pool()
	var pool_ids := []
	for s in pool:
		pool_ids.append(String(s.id))
	t.ok(all.size() == 40 and String(all[0].id) == "gap01", "Pakiet B: wszystkie 40 historii zostają w pliku (gap01 pierwsza, dla starych testów i zapisów)")
	t.ok(pool.size() == all.size() - OFF.size() and pool.size() == 14, "Pakiet B: w losowaniu zostaje 14 historii gapowiczów (%d)" % pool.size())
	var off_ok := true
	for s in all:
		if OFF.has(String(s.id)) != bool(s.get("off", false)) or OFF.has(String(s.id)) == pool_ids.has(String(s.id)):
			off_ok = false
	t.ok(off_ok, "Pakiet B: wyłączone historie mają \"off\": true i nie trafiają do losowania")
	var liars := 0
	for s in pool:
		if not bool(s.get("honest", true)):
			liars += 1
	t.ok(liars > 0 and liars < pool.size(), "Pakiet B: w losowaniu są i prawdziwe historie, i kłamstwa (%d kłamstw)" % liars)

	# --- losowanie: nowy gapowicz (przy wejściu i z czerwonej diody) nigdy nie dostaje wyłączonej historii
	t._fresh()
	var r = Game.run
	var drawn := {}
	for i in 60:
		var q := {"id": 90000 + i, "name": "X", "stow": null}
		if Cond.stow_from_ticket(q):
			drawn[String(q.stow)] = true
	for p in r.passengers:
		p.stow = null
		p.ticket = false
		p.gapa = not Cond.pax_special(p)
	for i in 40:
		r.x.timers.stow = 0.0
		Ext._tick_travel(0.001)
	var from_tick := 0
	for p in r.passengers:
		if p.get("stow") != null:
			drawn[String(p.stow)] = true
			from_tick += 1
	var drawn_ok := true
	for id in drawn.keys():
		if OFF.has(String(id)) or not pool_ids.has(String(id)):
			drawn_ok = false
	t.ok(from_tick > 0 and drawn.size() >= 5 and drawn_ok, "Pakiet B: losują się tylko historie z puli (%d różnych, %d z wejścia)" % [drawn.size(), from_tick])

	# --- stary zapis: gapowicz z wyłączoną historią dalej mówi i da się go ocenić
	t._fresh()
	r = Game.run
	var old: Dictionary = r.passengers[3]
	old.stow = "gap02"
	var st: Dictionary = Ext.stow_story(old.id)
	t.ok(String(st.get("id", "")) == "gap02" and String(st.get("story", "")) != "", "Pakiet B: stary zapis z wyłączoną historią dalej ją pokazuje")
	var jr: Dictionary = Ext.judge(old.id, true)
	t.ok(not jr.is_empty() and old.get("stow") == null, "Pakiet B: stary zapis: decyzja przy wyłączonej historii działa")
	r.v2.noCollect = 0.0

	# --- bez narracji po wyrzuceniu pasażera: ani „prawdy”, ani zdania o pieniądzach (pieniądze zostają)
	var liar_id := ""
	var honest_id := ""
	for s in pool:
		if not bool(s.get("honest", true)) and liar_id == "":
			liar_id = String(s.id)
		if bool(s.get("honest", true)) and honest_id == "":
			honest_id = String(s.id)
	var p1: Dictionary = r.passengers[0]
	p1.stow = liar_id
	var cash0 := float(r.items.get("pieniadze", 0))
	var res: Dictionary = Ext.judge(p1.id, false)
	t.ok(String(res.get("text", "")) == "" and not res.has("truth") and not r.passengers.has(p1), "Pakiet B: wyrzucony kłamca: bez prawdy i bez zdania o pieniądzach")
	t.ok(float(r.items.get("pieniadze", 0)) > cash0, "Pakiet B: pieniądze od wyrzuconego kłamcy zostają")
	var p2: Dictionary = r.passengers[0]
	p2.stow = honest_id
	res = Ext.judge(p2.id, false)
	t.ok(String(res.get("text", "")) == "" and not res.has("truth"), "Pakiet B: wyrzucony uczciwy gapowicz: bez narracji")
	# po „Przepuść” zostaje tylko układ z demonem (Prompt 7), bez prawdy
	var p3: Dictionary = r.passengers[0]
	p3.stow = honest_id
	r.items.mieso = 100.0
	res = Ext.judge(p3.id, true)
	t.ok(String(res.get("deal", "")) != "" and String(res.get("text", "")) == String(res.deal) and not res.has("truth"), "Pakiet B: po „Przepuść” tylko układ z demonem")
	r.v2.noCollect = 0.0

	# --- teksty: nazwy przystanków po angielsku, bez wymyślonych przystanków
	var talk: Dictionary = Data.x.c.get("talk", {})
	var threat: Dictionary = Data.x.c.get("window", {}).get("threat", {})
	var texts := []
	for s in pool:
		texts.append(String(s.get("story", "")))
		texts.append(String(s.get("truth", "")))
	for k in ["chatter", "rumor", "rumorVague", "evasive", "home"]:
		for l in talk.get(k, []):
			texts.append(String(l))
	for w in threat.values():
		for l in w:
			texts.append(String(l))
	for l in Data.people.get("needLines", []):
		texts.append(String(l))
	for w in Data.story.get("journal", {}).get("stations", {}).values():
		for l in w:
			texts.append(String(l))
	for l in Data.story.get("chat", {}).get("lines", []):
		texts.append(String(l))
	texts.append(String(Data.story.get("scientist", {}).get("note", {}).get("front", "")))
	var re := RegEx.new()
	re.compile(PL_STOPS)
	var bad := []
	for tx in texts:
		if re.search(String(tx)) != null:
			bad.append(String(tx).substr(0, 40))
	t.ok(bad.is_empty(), "Pakiet B: nazwy przystanków po angielsku %s" % str(bad))

	# --- zagrożenie za oknem losuje się według świata (trafia przed każdy przystanek), więc nie nazywa przystanku
	var named := []
	for s in Data.v2.get("route", {}).get("stops", []):
		for w in threat.values():
			for l in w:
				if String(l).find(String(s.get("name", "?"))) >= 0:
					named.append(String(l).substr(0, 40))
	t.ok(named.is_empty(), "Pakiet B: zagrożenia za oknem bez nazw przystanków %s" % str(named))

	# --- bez maszynisty (mówi o nim tylko obłąkaniec), jeden konduktor, bez urwanego przystanku jako miejsca pracy
	var said := []
	for s in pool:
		said.append(String(s.get("story", "")))
	for l in talk.get("chatter", []):
		said.append(String(l))
	# słowo „konduktor” sprawdzane tylko w tekstach z wersji 0.1 (gapowicze, odpowiedzi po „Porozmawiaj”);
	# w rozmowach w tle pasażerowie mogą mówić o jedynym konduktorze (graczu)
	var n_old := said.size()
	for l in Data.story.get("chat", {}).get("lines", []):
		said.append(String(l))
	var wrong := []
	for i in said.size():
		var tx := String(said[i])
		var low := tx.to_lower()
		if low.find("maszynist") >= 0 or (i < n_old and low.find("konduktor") >= 0) or tx.find("Brass Alley") >= 0:
			wrong.append(tx.substr(0, 40))
	t.ok(wrong.is_empty(), "Pakiet B: gapowicze i rozmowy bez maszynisty, drugiego konduktora i Brass Alley %s" % str(wrong))
