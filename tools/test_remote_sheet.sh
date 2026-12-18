#!/bin/sh
# The controller (RexxAE) driving Spraedsheet (RexxJS) in another process,
# over sae's control bus. Needs `make remote`, a built sae and a spraedsheet
# checkout:
#   SAE_DIR          sae's checkout (default ../sae), with target/build/bin/sae
#                    and target/sae-bus built
#   SPRAEDSHEET_DIR  spraedsheet's checkout (default ../spraedsheet)
# Exits 3, having checked nothing, when those are not there: that is not a
# pass. The app is started without a window (AETHER_UI_HEADLESS=1).
set -u
DIR="${1:-build/remote}"
DRIVE="$DIR/drive"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SAE_DIR="${SAE_DIR:-$HERE/../sae}"
SPRAEDSHEET_DIR="${SPRAEDSHEET_DIR:-$HERE/../spraedsheet}"
SCRIPTS="$HERE/examples/remote/scripts"
[ -x "$DRIVE" ] || { echo "run 'make remote' first"; exit 2; }
if [ ! -x "$SAE_DIR/target/build/bin/sae" ] || [ ! -x "$SAE_DIR/target/sae-bus" ] || [ ! -d "$SPRAEDSHEET_DIR/app" ]; then
    echo "NOT RUN: needs a built sae at $SAE_DIR and spraedsheet at $SPRAEDSHEET_DIR"
    exit 3
fi

WORK="$(mktemp -d)"
SAE_APPDATA_DIR="$WORK/appdata"
SAE_BUS="$SAE_DIR/target/sae-bus"
export SAE_APPDATA_DIR SAE_BUS
mkdir -p "$SAE_APPDATA_DIR"
( cd "$SPRAEDSHEET_DIR" && AETHER_UI_HEADLESS=1 exec "$SAE_DIR/target/build/bin/sae" --app app --control-bus ) > "$WORK/app.log" 2>&1 &
APP_PID=$!
trap 'kill "$APP_PID" 2>/dev/null; wait "$APP_PID" 2>/dev/null; rm -rf "$WORK"' EXIT

tries=0
while ! grep -q 'control bus: listening' "$WORK/app.log" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -gt 300 ] && { echo "FAIL: Spraedsheet's control bus did not start"; cat "$WORK/app.log"; exit 1; }
    sleep 0.1
done

fails=0
check() {
    name="$1"; want_code="$2"; want="$3"; shift 4
    got="$("$@" 2>&1)"; code=$?
    if [ "$got" = "$want" ] && [ "$code" = "$want_code" ]; then
        echo "  ok    $name"
    else
        echo "  FAIL  $name"
        echo "        wanted (exit $want_code): $want"
        echo "        got    (exit $code): $got"
        fails=$((fails + 1))
    fi
}

check "one command there; RC and RESULT here; a typed value in an expression here" 0 "0 7
42" -- \
    "$DRIVE" do "ADDRESS SPREADSHEET 'SETCELL(\"A9\", \"7\")'" do 'SAY RC RESULT' do "SAY SHEET('GETCELL(\"A9\")') * 6"
check "a RexxAE script that sends commands and a whole program" 0 "total, as RESULT: 42
total plus one, worked out by RexxAE: 43
RC 1 - Function NOSUCH is not available: See https://rexxjs.org/functions/missing/ for help with missing functions and REQUIRE.
spraedsheet said: squares written
the program came to 9" -- \
    "$DRIVE" run "$SCRIPTS/ledger.rexx"
check "a whole RexxJS program from stdin, sent as it is" 0 "column D filled, total 250" -- \
    sh -c "\"$DRIVE\" sheet - < \"$SCRIPTS/fill.rexx\""
check "the sheet kept what that program wrote" 0 "250" -- \
    "$DRIVE" do "SAY SHEET('GETCELL(\"D5\")')"
check "quotes and backslashes in a program arrive as written" 0 "it's \"a\\b\"
don't" -- \
    "$DRIVE" sheet "$SCRIPTS/quotes.rexx"
check "a program that fails part way is refused whole" 1 "Subroutine 'BOGUS' not found (nothing it did was kept)" -- \
    sh -c "printf 'CALL SETCELL \"E1\", 5\nCALL BOGUS\n' | \"$DRIVE\" sheet -"
check "and left nothing behind" 0 "[]" -- \
    "$DRIVE" do "SAY '[' || SHEET('GETCELL(\"E1\")') || ']'"
check "a failed SHEET call is an error at its line" 1 "line 1: Function NOSUCH is not available: See https://rexxjs.org/functions/missing/ for help with missing functions and REQUIRE." -- \
    "$DRIVE" do "SAY SHEET('NOSUCH(1)')"
check "with no app to ask, RC is 2 and the script carries on" 0 "sae-bus: no courier file at /nonexistent/.control-bus: is the app running with --control-bus?
2 no answer from Spraedsheet: is it running with --control-bus?" -- \
    env SAE_APPDATA_DIR=/nonexistent "$DRIVE" do "ADDRESS SPREADSHEET 'GETCELL(\"A1\")'" do 'SAY RC ERRORTEXT'

# Three processes: the stock room (RexxAE) is started as well, and one
# script in the controller reads it and writes into Spraedsheet (RexxJS).
STOCKROOM_TOKEN="trio-$$-0123456789abcdef"
STOCKROOM_PORT=0
export STOCKROOM_TOKEN STOCKROOM_PORT
"$DIR/stockroom" > "$WORK/room.log" 2>&1 &
ROOM_PID=$!
trap 'kill "$APP_PID" "$ROOM_PID" 2>/dev/null; wait "$APP_PID" "$ROOM_PID" 2>/dev/null; rm -rf "$WORK"' EXIT
tries=0
while ! grep -q 'listening on' "$WORK/room.log" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -gt 50 ] && { echo "FAIL: the stock room did not start"; exit 1; }
    sleep 0.1
done
STOCKROOM_PORT="$(sed -n 's/.*127\.0\.0\.1:\([0-9]*\).*/\1/p' "$WORK/room.log" | head -1)"
check "the stock room is filled by a program sent to it" 0 "added 40 bolt - now 40
added 40 nut - now 40
added 100 washer - now 100
the room holds [\"bolt\",\"nut\",\"washer\"]" -- \
    "$DRIVE" stock "$SCRIPTS/restock.rexx"
check "one script here reads the stock room and writes Spraedsheet; the totals agree" 0 "3 items written to the sheet
total worked out here: 180
total worked out by the sheet: 180
they agree" -- \
    "$DRIVE" run "$SCRIPTS/stocktake.rexx"
check "what it wrote is in the sheet" 0 "washer 100" -- \
    "$DRIVE" do "SAY SHEET('GETCELL(\"A3\")') SHEET('GETCELL(\"B3\")')"

if [ "$fails" -ne 0 ]; then echo "$fails failed"; exit 1; fi
echo "all passed: RexxAE in the controller and the stock room, RexxJS in Spraedsheet"
