extends RefCounted
## Autorka, 25 grudnia: części pociągu z wersji 0.1 wyrzucone (zostają Chłodnia, Więzienie i Ładunek); stary zapis je gubi.


func run(t) -> void:
	var ids: Array = Data.train_parts.map(func(d): return String(d.id))
	t.ok(ids == ["chlodnia", "klucz", "wiezienie"], "Części pociągu: zostają tylko chłodnia, Ładunek i więzienie (%s)" % str(ids))
	Game.meta = Game.new_meta()
	Game.meta.v2 = {}
	Cond._ensure_meta()
	Game.meta.v2.life0Done = true
	Game.start_run({"pet": "dog"})
	var r = Game.run
	r.train = {"siedzenia": {"level": 2, "broken": false}, "lampy": {"level": 1, "broken": true}, "chlodnia": {"level": 1, "broken": false}}
	r.x.deficits["train:lampy"] = {"key": "train:lampy", "part": "lampy", "target": "train", "label": "Lampy", "state": "open", "due": 9, "until": 0, "build": null}
	Game.resume()
	t.ok(r.train.keys() == ["chlodnia"] and not r.x.deficits.has("train:lampy"), "Stary zapis: usunięte części i ich naprawa znikają")
	t.ok(Game.built_parts() == ["chlodnia"], "Demon może oderwać tylko to, co jest w pociągu")
