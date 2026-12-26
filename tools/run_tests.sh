#!/usr/bin/env bash
# Uruchamia wszystkie testy tools/tests/*.tscn headless. Kod wyjścia 1, gdy którykolwiek test
# zwróci błąd, wypisze FAIL albo SCRIPT ERROR (skrypt, który się sypnie, potrafi zakończyć się kodem 0).
#
#   tools/run_tests.sh               wszystkie testy
#   tools/run_tests.sh Save Menu     tylko VerifySave i VerifyMenu
#
# Zmienne: GODOT (plik wykonywalny, domyślnie "godot"), TEST_DATA_DIR (katalog na user://,
# domyślnie tymczasowy, żeby nie ruszyć zapisu gracza), TEST_TIMEOUT (sekundy na test, 600),
# JOBS (ile testów naraz, domyślnie liczba rdzeni, najwyżej 4).
set -u

GODOT="${GODOT:-godot}"
TEST_TIMEOUT="${TEST_TIMEOUT:-600}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

if ! command -v "$GODOT" >/dev/null 2>&1; then
	echo "Nie znaleziono Godota: '$GODOT' (ustaw zmienną GODOT)" >&2
	exit 2
fi

if [ -n "${TEST_DATA_DIR:-}" ]; then
	DATA="$TEST_DATA_DIR"
	mkdir -p "$DATA"
else
	DATA="$(mktemp -d)"
	trap 'rm -rf "$DATA"' EXIT
fi

limit=()
command -v timeout >/dev/null 2>&1 && limit=(timeout "$TEST_TIMEOUT")

# świeży checkout nie ma .godot/, a bez importu nie ma klas ani tekstur
echo "== import"
XDG_DATA_HOME="$DATA/import" "$GODOT" --headless --path "$ROOT" --import >"$DATA/import.log" 2>&1 || {
	cat "$DATA/import.log"
	echo "Import projektu się nie udał" >&2
	exit 1
}

tests=()
if [ "$#" -gt 0 ]; then
	for name in "$@"; do tests+=("$ROOT/tools/tests/Verify$name.tscn"); done
else
	tests=("$ROOT"/tools/tests/*.tscn)
fi

# te testy mierzą czas, więc idą pojedynczo, zanim ruszy reszta
SOLO=" VerifyWater "

JOBS="${JOBS:-$(nproc 2>/dev/null || echo 1)}"
[ "$JOBS" -gt 4 ] && JOBS=4

run_one() {
	local path="$1" name log code
	name="$(basename "$path" .tscn)"
	log="$DATA/$name.log"
	# każdy test dostaje czyste user://
	XDG_DATA_HOME="$DATA/$name" ${limit[@]+"${limit[@]}"} "$GODOT" --headless --language en --path "$ROOT" \
		"res://tools/tests/$name.tscn" >"$log" 2>&1
	code=$?
	if [ "$code" -ne 0 ] || grep -qE "FAIL|SCRIPT ERROR" "$log"; then
		: >"$DATA/$name.failed"
		echo "FAIL $name (kod $code)"
		grep -E -A3 "FAIL|SCRIPT ERROR" "$log" | head -40
		[ "$code" -eq 124 ] && echo "  przekroczony limit ${TEST_TIMEOUT} s"
	else
		echo "ok   $name"
	fi
}

rm -f "$DATA"/*.failed
for path in "${tests[@]}"; do
	[[ "$SOLO" == *" $(basename "$path" .tscn) "* ]] && run_one "$path"
done
for path in "${tests[@]}"; do
	[[ "$SOLO" == *" $(basename "$path" .tscn) "* ]] && continue
	while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do sleep 0.2; done
	run_one "$path" &
done
wait

failed=()
for path in "${tests[@]}"; do
	name="$(basename "$path" .tscn)"
	[ -e "$DATA/$name.failed" ] && failed+=("$name")
done

if [ "${#failed[@]}" -gt 0 ]; then
	echo "Nie przeszło ${#failed[@]} z ${#tests[@]}: ${failed[*]}"
	exit 1
fi
echo "Przeszły wszystkie testy (${#tests[@]})"
