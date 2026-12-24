#!/usr/bin/env bash
# Lista plików z docs/AUDIO_SPEC.md: które są, których brak, i (gdy jest ffprobe) czy mają
# 44100 Hz, właściwą liczbę kanałów i dokładną liczbę próbek w pętlach.
#
#   tools/check_audio.sh            pełna lista
#   tools/check_audio.sh --brief    tylko braki, błędy i podsumowanie
#
# Kod wyjścia 1, gdy któryś istniejący plik ma zły format. Brak pliku to nie błąd (gra ma zapas).
# AUDIO_ROOT i AUDIO_SPEC pozwalają sprawdzić inny katalog.
set -u

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
AUDIO="${AUDIO_ROOT:-$ROOT/assets/audio}"
SPEC="${AUDIO_SPEC:-$ROOT/docs/AUDIO_SPEC.md}"
brief=0
[ "${1:-}" = "--brief" ] && brief=1
probe=1
command -v ffprobe >/dev/null 2>&1 || probe=0
[ "$probe" -eq 0 ] && echo "ffprobe nie znaleziony: sprawdzam tylko obecność plików"

# nazwa|katalog|warianty|kanały|próbki pętli (0 = nie pętla), prosto z tabel specyfikacji
rows="$(awk -F'|' '
	/^\|[ ]*`[a-z0-9_]+(\.ogg)?`[ ]*\|/ {
		name=$2; gsub(/[` ]/, "", name); sub(/\.ogg$/, "", name)
		variants=1; samples=0; len=$3
		if (name ~ /^(mus_|sting_)/) { dir="music"; ch=2 }
		else if (name ~ /^amb_/) { dir="ambience"; ch=2 }
		else { dir="sfx"; ch=1; variants=$3+0; len=$4 }
		if ((dir != "sfx" && name !~ /^sting_/ || name ~ /_loop$/) && index(len, "/")) {
			s=len; sub(/^.*\//, "", s); gsub(/[^0-9]/, "", s); samples=s+0 }
		print name "|" dir "|" variants "|" ch "|" samples
	}' "$SPEC")"

total=0 present=0 missing=0 bad=0

check_file() { # ścieżka kanały próbki
	[ "$probe" -eq 1 ] || return 0
	local info rate ch dur err=""
	info="$(ffprobe -v error -select_streams a:0 -show_entries stream=sample_rate,channels,duration_ts -of default=nw=1 "$1" 2>/dev/null)"
	rate="$(sed -n 's/^sample_rate=//p' <<<"$info")"
	ch="$(sed -n 's/^channels=//p' <<<"$info")"
	dur="$(sed -n 's/^duration_ts=//p' <<<"$info")"
	[ "$rate" = "44100" ] || err="$err próbkowanie=${rate:-?} (ma być 44100)"
	[ "$ch" = "$2" ] || err="$err kanały=${ch:-?} (ma być $2)"
	[ "$3" -eq 0 ] || [ "$dur" = "$3" ] || err="$err próbki=${dur:-?} (ma być $3)"
	[ -z "$err" ] && return 0
	echo "BŁĄD  ${1#"$AUDIO"/}:$err"
	return 1
}

while IFS='|' read -r name dir variants ch samples; do
	[ -n "$name" ] || continue
	files=()
	if [ -f "$AUDIO/$dir/$name.ogg" ]; then
		files=("$AUDIO/$dir/$name.ogg")
	else
		i=1
		while [ -f "$AUDIO/$dir/${name}_$i.ogg" ]; do
			files+=("$AUDIO/$dir/${name}_$i.ogg")
			i=$((i + 1))
		done
	fi
	total=$((total + 1))
	if [ "${#files[@]}" -eq 0 ]; then
		missing=$((missing + 1))
		echo "brak  $dir/$name (wariantów: $variants)"
		continue
	fi
	present=$((present + 1))
	if [ "${#files[@]}" -lt "$variants" ]; then
		echo "mało  $dir/$name: ${#files[@]} z $variants wariantów"
	elif [ "$brief" -eq 0 ]; then
		echo "jest  $dir/$name (${#files[@]})"
	fi
	for f in "${files[@]}"; do
		check_file "$f" "$ch" "$samples" || bad=$((bad + 1))
	done
done <<<"$rows"

echo "Razem $total nazw: jest $present, brak $missing, plików z błędem $bad"
[ "$bad" -eq 0 ]
