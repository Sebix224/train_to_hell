extends Node
## Symulacja Monte Carlo szans minigier. Uruchom: --headless --path . res://tests/mg_sim.tscn
## Argument opcjonalny: -- --n=40000

const M := preload("res://scenes/games/mg_models.gd")
const JS_BASE := {"dice": 49.9, "highlow": 42.2, "oczko": 43.0, "koperty": 66.8, "bilety": 66.9}


func _ready() -> void:
	var n := 40000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
	Rng.set_seed(20261110)
	var rows := [
		["bez perków", {}],
		["przerzut 1", {"rerolls": 1}],
		["podgląd", {"peek": true}],
		["przewaga 10%", {"edge": 0.1}],
		["przewaga 40%", {"edge": 0.4}],
	]
	print("Minigry: %d partii na komórkę" % n)
	for row in rows:
		var line := "%-14s" % row[0]
		for id in M.IDS:
			var t0 := Time.get_ticks_msec()
			var p := M.simulate(id, n, row[1], Rng)
			line += "  %s %5.1f%%" % [id, p * 100.0]
			if row[0] == "bez perków":
				line += " (JS %.1f)" % JS_BASE[id]
		print(line)
	var d := M.dice_round_odds(0.0)
	print("dokładnie dice runda: wygrana %.4f remis %.4f -> mecz %.4f" % [d.win, d.tie, d.win / (d.win + d.lose)])
	if OS.get_cmdline_user_args().has("--oczko"):
		print("oczko 200k: %.2f%%" % (M.simulate("oczko", 200000, {}, Rng) * 100.0))
	if OS.get_cmdline_user_args().has("--audio"):
		_audio_check()
	get_tree().quit()


## Poziomy i czas syntezy każdego dźwięku (Audio w trybie bez okna nic nie generuje samo).
func _audio_check() -> void:
	var total := 0
	for n in Audio.SFX_NAMES:
		var t0 := Time.get_ticks_msec()
		var e: Dictionary = Audio._make_sfx(n, [false])
		total += Time.get_ticks_msec() - t0
		print("sfx %-8s %s" % [n, _levels(e, Time.get_ticks_msec() - t0)])
	for k in Audio.AMB_NAMES:
		var t1 := Time.get_ticks_msec()
		var e2: Dictionary = Audio._make_amb(k, [false])
		total += Time.get_ticks_msec() - t1
		print("tło %-8s %s" % [k, _levels(e2, Time.get_ticks_msec() - t1)])
	print("razem synteza: %d ms" % total)


func _levels(e: Dictionary, ms: int) -> String:
	var d: PackedByteArray = e.data
	var n := d.size() / 2
	var peak := 0.0
	var sum := 0.0
	var bad := 0
	for i in n:
		var v := d.decode_s16(i * 2) / 32767.0
		peak = maxf(peak, absf(v))
		sum += v * v
		if absf(v) >= 0.999:
			bad += 1
	var seam := 0.0
	if e.loop:
		seam = absf(d.decode_s16(0) - d.decode_s16((n - 1) * 2)) / 32767.0
	return "%5.2fs szczyt %.2f RMS %.3f przesterowane %d%s  %d ms" % [float(n) / e.rate, peak, sqrt(sum / maxf(1, n)), bad, ("  szew %.3f" % seam) if e.loop else "", ms]
