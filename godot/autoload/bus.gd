extends Node
## Szyna zdarzeń. Odpowiednik TTH.bus z wersji przeglądarkowej, payloady są te same.

signal log_msg(text: String, kind: String)      # kind: info | good | bad
signal gain(info: Dictionary)                   # {item, n, x, y, kind, crit, u, v, source: click|loot|kill, byPlayer}
signal hit(info: Dictionary)                    # {x, y}
signal petted()
signal sfx(name: String)
signal arrived(info: Dictionary)                # {station, st, kind}
signal departed(info: Dictionary)               # {station}
signal demon_changed(d: Dictionary)
signal death(info: Dictionary)
signal event_started(ev: Dictionary)
signal tunnel(info: Dictionary)
signal knowledge(topic: Dictionary)
signal challenge_done(c: Dictionary)
signal black_summary(s: Dictionary)             # {gone, came, changed, traitors, rot}
signal exposed(info: Dictionary)                # {ok, name}
signal escaped(info: Dictionary)                # {u, v}
signal ending()
signal x_event(kind: String, info: Dictionary)   # rozbudowa, patrz EXPANSION.md §10
signal v2_event(kind: String, info: Dictionary)   # wersja 0.2, patrz V2.md §4
