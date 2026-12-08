#!/usr/bin/env bash
# Bot-4-Abnahme LUMO-Kart / Portal-Expedition. Nur Prüfung, kein Produktcode,
# keine Pipeline, kein APK. Aufruf im Repo-Wurzelverzeichnis:
#   scripts/tests/kart_abnahme_run.sh <OUT-DIR> [--drive-returns] [--no-render]
# Standard: Portal-Harness headless (30 Rennen), 30 Rückkehren (beschleunigt),
# Inventarvergleich, Lernmenümusik-Fingerabdruck, Stationsbilder per xvfb+llvmpipe.
# Headless/Software-Render ist kein Sicht- und kein Gerätebeleg (Fold7, Tab A11+ offen).
set -u
OUT="${1:?OUT-DIR fehlt}"; shift || true
DRIVE=""; RENDER=1
for a in "$@"; do
  case "$a" in --drive-returns) DRIVE="--drive-races";; --no-render) RENDER=0;; esac
done
BASE_SHA=ba27050035536370aea4e8576b8e28f601838df8
LEARNING_SHA256=bd97dc50b22ef16e73f3024a5ba2c60ba432a5aaf0a051eadbb9889845d22d74
SHA=$(git rev-parse HEAD)
rm -rf "$OUT/userdata"; mkdir -p "$OUT/userdata"
export XDG_DATA_HOME="$OUT/userdata"   # frisches eigenes user:// je Lauf (kein geteilter Spielstand)
G="godot --path ."
fail=0
echo "SHA $SHA" | tee "$OUT/summary.txt"
git status --porcelain --untracked-files=no | grep -q . && echo "WARNUNG: Arbeitsbaum geändert – Ergebnis gilt NICHT für $SHA" | tee -a "$OUT/summary.txt"

run() { local name="$1"; shift; "$@" > "$OUT/$name.log" 2>&1; local e=$?; echo "$name exit $e" | tee -a "$OUT/summary.txt"; [ $e -ne 0 ] && fail=1; }

run portal_headless timeout 3600 $G --headless --script res://scripts/tests/kart_portal_acceptance.gd -- --runs=30 --out="$OUT/portal"
run return30 timeout 3600 $G --headless --script res://scripts/tests/kart_return_30_acceptance.gd -- $DRIVE
grep -E '^\[KartReturn30\] \{"checks' "$OUT/return30.log" | tee -a "$OUT/summary.txt"
# Inventar: keine Strecke, kein Fahrzeug, kein Modus darf fehlen.
timeout 300 $G --headless --script res://scripts/tests/kart_catalog_inventory.gd 2>/dev/null | grep '^\[KartInventar\]' | sed 's/^\[KartInventar\] //' > "$OUT/inventar.json"
python3 - "$OUT/inventar.json" docs/qa/kart_abnahme_inventar_ba270500.json <<'PY' | tee -a "$OUT/summary.txt"
import json,sys
now=json.load(open(sys.argv[1])); base=json.load(open(sys.argv[2]))
ids=lambda d,k:[x["id"] if isinstance(x,dict) else x for x in d[k]]
bad=0
for k in ["tracks","karts","modes","difficulties"]:
    miss=sorted(set(ids(base,k))-set(ids(now,k)))
    print(f"inventar {k}: basis {len(ids(base,k))}, jetzt {len(ids(now,k))}, fehlen {miss}")
    bad|=bool(miss)
print("inventar exit", 1 if bad else 0)
PY
grep -q "inventar exit 1" "$OUT/summary.txt" && fail=1
# Ruhige Lernmenümusik unverändert (Datei + Lern-Mischung in game_soundscape.gd).
if [ "$(sha256sum assets/audio/klangwelt/music/learning.ogg | cut -d' ' -f1)" = "$LEARNING_SHA256" ] \
   && git diff --quiet "$BASE_SHA" HEAD -- assets/audio/klangwelt/music/learning.ogg assets/audio/kart/garage.ogg \
   && [ "$(git show "$BASE_SHA":scripts/systems/game_soundscape.gd | grep '^const LEARNING')" = "$(grep '^const LEARNING' scripts/systems/game_soundscape.gd)" ]; then
  echo "lernmenuemusik unveraendert exit 0" | tee -a "$OUT/summary.txt"
else
  echo "lernmenuemusik GEAENDERT exit 1" | tee -a "$OUT/summary.txt"; fail=1
fi
if [ $RENDER -eq 1 ]; then
  LIBGL_ALWAYS_SOFTWARE=1 run portal_render timeout 1800 xvfb-run -a -s "-screen 0 1280x720x24" \
    $G --rendering-driver opengl3 --resolution 1280x720 --script res://scripts/tests/kart_portal_acceptance.gd -- \
    --only=quality --capture --sha="$SHA" --out="$OUT/render"
fi
echo "GESAMT exit $fail (Geräte Fold7/Tab A11+: OFFEN)" | tee -a "$OUT/summary.txt"
exit $fail
