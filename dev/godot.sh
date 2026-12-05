#!/usr/bin/env bash
# Godot 4.4 (Linux) dla Claude Code w chmurze: przy pierwszym użyciu pobiera oficjalnego Godota
# z github.com/godotengine/godot-builds, potem uruchamia testy projektu z folderu godot/.
#
#   bash dev/godot.sh test               # testy logiki i kompilacji (to samo co CI)
#   bash dev/godot.sh tour <folder>      # testy ze zrzutami (ui_tour, ui_v2_tour i ui_v2_tour --main) w wirtualnym ekranie
#   bash dev/godot.sh sim [argumenty]    # symulacja balansu (domyślnie --loops=8 --seed=7 --cps=4)
#   bash dev/godot.sh import             # import zasobów
#
# Na Windowsie testy uruchamia się jak w CLAUDE.md (Godot_v4.4-stable_win64_console.exe).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
V="4.4-stable"
DIR="${GODOT_HOME:-$HOME/.cache/godot-$V}"
BIN="$DIR/Godot_v${V}_linux.x86_64"

if [ ! -x "$BIN" ]; then
	echo "Pobieram Godota $V..."
	mkdir -p "$DIR"
	curl -fsSL -o "$DIR/godot.zip" "https://github.com/godotengine/godot-builds/releases/download/$V/Godot_v${V}_linux.x86_64.zip" || { echo "Nie udało się pobrać Godota"; exit 1; }
	unzip -q -o "$DIR/godot.zip" -d "$DIR" && rm -f "$DIR/godot.zip"
	chmod +x "$BIN"
fi

cd "$ROOT/godot" || exit 1

import_once() {
	if [ ! -d .godot/imported ]; then
		echo "Import zasobów..."
		timeout 600 "$BIN" --headless --import --path . >/dev/null 2>&1
	fi
}

# Uruchamia jeden test bez okna i sprawdza „WYNIK: OK”. Zwraca 1 przy błędzie albo zawieszeniu.
run_test() {
	local scene="$1"
	local out
	out="$(timeout 300 "$BIN" --headless --path . "res://tests/$scene.tscn" 2>&1)"
	local code=$?
	echo "$out" | grep -E "WYNIK|BŁĄD|SCRIPT ERROR|Parse Error|  at: " | head -60
	if [ $code -eq 124 ]; then
		echo "$scene: ZAWIESZONY (limit czasu)"
		return 1
	fi
	echo "$out" | grep -q "WYNIK: OK" || { echo "$scene: BŁĘDY"; return 1; }
	return 0
}

case "${1:-test}" in
	import)
		rm -rf .godot/imported
		import_once
		echo "Import gotowy."
		;;
	test)
		import_once
		fail=0
		for t in ext_selftest v2_selftest compile_check; do
			echo "== $t"
			run_test "$t" || fail=1
		done
		[ $fail -eq 0 ] && echo "TESTY: OK" || echo "TESTY: BŁĘDY"
		exit $fail
		;;
	tour)
		import_once
		shots="${2:-$ROOT/../shots}"
		mkdir -p "$shots/ui_tour" "$shots/ui_v2_tour"
		echo "== ui_tour → $shots/ui_tour"
		timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" --rendering-driver opengl3 --path . res://tests/ui_tour.tscn -- --shot="$shots/ui_tour" --tour > "$shots/ui_tour.log" 2>&1
		echo "kod: $?, zrzutów: $(ls "$shots/ui_tour" | wc -l), TOUR_ERR: $(grep -c TOUR_ERR "$shots/ui_tour.log")"
		grep -E "TOUR_ERR|SCRIPT ERROR" "$shots/ui_tour.log" | head -30
		echo "== ui_v2_tour → $shots/ui_v2_tour"
		timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" --rendering-driver opengl3 --path . res://tests/ui_v2_tour.tscn -- --shot="$shots/ui_v2_tour" > "$shots/ui_v2_tour.log" 2>&1
		echo "kod: $?, zrzutów: $(ls "$shots/ui_v2_tour" | wc -l)"
		grep -E "V2TOUR_DONE|BŁĄD|FAIL|SCRIPT ERROR" "$shots/ui_v2_tour.log" | head -30
		mkdir -p "$shots/ui_v2_main"
		echo "== ui_v2_tour --main → $shots/ui_v2_main"
		timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" --rendering-driver opengl3 --path . res://tests/ui_v2_tour.tscn -- --shot="$shots/ui_v2_main" --main > "$shots/ui_v2_main.log" 2>&1
		echo "kod: $?, zrzutów: $(ls "$shots/ui_v2_main" | wc -l)"
		grep -E "V2TOUR_DONE|V2TOUR_ERR|SCRIPT ERROR" "$shots/ui_v2_main.log" | head -30
		;;
	sim)
		import_once
		shift
		[ $# -eq 0 ] && set -- --loops=8 --seed=7 --cps=4
		timeout 900 "$BIN" --headless --path . res://tests/sim.tscn -- "$@" 2>&1 | tail -40
		;;
	*)
		echo "Użycie: bash dev/godot.sh test | tour [folder] | sim [argumenty] | import"
		exit 2
		;;
esac
