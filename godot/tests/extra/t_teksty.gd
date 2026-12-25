extends RefCounted
## Teksty autorki z 25 grudnia: 3 rozmowy w tle (jedna na trzy osoby, jedna o kapeluszu), zdania zaufania,
## obłąkaniec i zdjęcie pociągu bez dachu.


func run(t) -> void:
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.start_run({"pet": "dog"})
	var ps: Array = Game.run.passengers
	var a: Dictionary = ps[0]
	var b: Dictionary = ps[1]
	var c: Dictionary = ps[2]
	for x in [a, b, c]:
		x.look.hat = -1
	a.look.gender = "m"
	b.look.gender = "f"
	c.look.gender = "f"
	Game.run.v2.talkSeen = []
	var three := Cond._authored_talk(a, [b, c])
	t.ok(three.get("parts", []).size() == 3 and three.has("B") and three.has("C") and int(three.B) != int(three.C), "Rozmowa na trzy osoby: B i C to dwie różne kobiety")
	t.ok(Cond._authored_talk(a, [b, c]).is_empty(), "Usłyszana rozmowa się nie powtarza, gdy nie ma innej")
	Game.run.v2.talkSeen = []
	t.ok(Cond._authored_talk(a, [b]).is_empty(), "Bez trzeciej osoby tej rozmowy nie ma")
	# kapelusz: mówi do mężczyzny w kapeluszu, a nie do kogokolwiek
	a.look.gender = "f"
	b.look.gender = "m"
	c.look.gender = "m"
	c.look.hat = 1
	var hat_ok := true
	var hat_seen := false
	for i in 40:
		Game.run.v2.talkSeen = []
		var h := Cond._authored_talk(a, [b, c])
		if not h.is_empty() and String(h.parts[0][1]).contains("kapelusz"):
			hat_seen = true
			hat_ok = hat_ok and int(h.B) == int(c.id)
	t.ok(hat_seen and hat_ok, "Rozmowa o kapeluszu: tylko z mężczyzną, który ma kapelusz")
	Game.run.v2.talk = {"who": {"A": int(a.id), "B": int(b.id), "C": int(c.id)}, "parts": three.parts, "i": 2}
	t.ok(int(Cond.talk_now().get("pid", -1)) == int(c.id), "Trzecie zdanie mówi trzecia osoba")
	Cond.talk_leave()
	t.ok((Data.story.allies.yes as Array).size() == 3 and Data.story.allies.yes == Data.story.allies.yesF, "Zdania zaufania: 3, takie same dla kobiety i mężczyzny")
	t.ok((Data.story.madman as Array).size() == 9 and String(Data.story.madman[0]).begins_with("Wszyscy już umarliśmy"), "Obłąkaniec: 9 zdań autorki, stare zostaje pierwsze")
	var z: Array = (Data.story.curios.list as Array).filter(func(x): return String(x.id) == "c_z7")
	Cond.curios_found()["c_z7"] = true
	t.ok(z.size() == 1 and Cond.curios().size() == 1 and String(Cond.curios()[0].art) == "dach", "Zdjęcie bez dachu: w Kolekcji, z rysunkiem")
	Cond.curios_found().erase("c_z7")
	# zdanie ducha pada raz na całą grę: żadna myśl nie może go zasłonić
	var said := []
	var hear := func(kind, info): if kind == "self_say": said.append(String(info.text))
	Bus.v2_event.connect(hear)
	var v: Dictionary = Game.run.v2
	v.thinkQ = ["Myśl."]
	v.thinkT = 0.0
	v.ghost2T = 5.0
	Cond._tick_think(0.1)
	t.ok(said.is_empty(), "Myśl czeka, gdy mówi duch")
	v.ghost2T = 0.0
	Cond.think_hold(1.0)
	Cond._tick_think(0.1)
	t.ok(said.is_empty(), "Myśl czeka na koniec zdania sojusznika")
	Cond._tick_think(1.0)
	t.ok(said == ["Myśl."], "Potem myśl pada")
	Bus.v2_event.disconnect(hear)
