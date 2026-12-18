#!/bin/sh
# The controller (drive, RexxAE) reaching Spraedsheet (RexxJS, a sae
# application) by its name, through Spraedsheet's courier file and sealed
# control bus, and then the stock room beside it: three processes. Needs
# `make remote`, a built sae and a spraedsheet checkout:
#   SAE_DIR          sae's checkout (default ../sae), with target/build/bin/sae
#   SPRAEDSHEET_DIR  spraedsheet's checkout (default ../spraedsheet)
# Exits 3, having checked nothing, when those are not there: that is not a
# pass. HOME is a scratch folder for drive and the stock room, and
# Spraedsheet's data folder is the one drive looks in under it, so no
# courier file is written anywhere else. Spraedsheet has no window
# (AETHER_UI_HEADLESS=1).
set -u
DIR="$(cd "${1:-build/remote}" && pwd)"
DRIVE="$DIR/drive"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SAE_DIR="$(cd "${SAE_DIR:-$HERE/../sae}" 2>/dev/null && pwd)"
SPRAEDSHEET_DIR="$(cd "${SPRAEDSHEET_DIR:-$HERE/../spraedsheet}" 2>/dev/null && pwd)"
SCRIPTS="$HERE/examples/remote/scripts"
[ -x "$DRIVE" ] || { echo "run 'make remote' first"; exit 2; }
if [ -z "$SAE_DIR" ] || [ -z "$SPRAEDSHEET_DIR" ] || [ ! -x "$SAE_DIR/target/build/bin/sae" ] || [ ! -d "$SPRAEDSHEET_DIR/app" ]; then
    echo "NOT RUN: needs a built sae (SAE_DIR) and a spraedsheet checkout (SPRAEDSHEET_DIR)"
    exit 3
fi

WORK="$(mktemp -d)"
HOME="$WORK"
export HOME
case "$(uname -s)" in
    Darwin) DATA="$HOME/Library/Application Support" ;;
    *) DATA="$HOME/.local/share" ;;
esac
mkdir -p "$DATA/Spraedsheet"
( cd "$SPRAEDSHEET_DIR" && SAE_APPDATA_DIR="$DATA/Spraedsheet" AETHER_UI_HEADLESS=1 exec "$SAE_DIR/target/build/bin/sae" --app app --control-bus ) > "$WORK/app.log" 2>&1 &
APP_PID=$!
ROOM_PID=""
trap 'kill $APP_PID $ROOM_PID 2>/dev/null; wait $APP_PID $ROOM_PID 2>/dev/null; rm -rf "$WORK"' EXIT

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

check "one command there, the application named by the script; RC and RESULT here" 0 "0 7
42" -- \
    "$DRIVE" do 'ADDRESS "Spraedsheet" AS SHEET' do "'SETCELL(\"A9\", \"7\")'" do 'SAY RC RESULT' do "SAY ASK('sheet', 'GETCELL(\"A9\")') * 6"
check "a RexxAE script that sends commands and a whole program" 0 "total, as RESULT: 42
total plus one, worked out by RexxAE: 43
RC 1 - Function NOSUCH is not available: See https://rexxjs.org/functions/missing/ for help with missing functions and REQUIRE.
spraedsheet said: squares written
the program came to 9" -- \
    "$DRIVE" run "$SCRIPTS/ledger.rexx"
check "a whole RexxJS program from stdin, sent as it is" 0 "column D filled, total 250" -- \
    sh -c "\"$DRIVE\" at Spraedsheet - < \"$SCRIPTS/fill.rexx\""
check "the sheet kept what that program wrote" 0 "250" -- \
    "$DRIVE" do 'ADDRESS "Spraedsheet" AS SHEET' do "SAY ASK('sheet', 'GETCELL(\"D5\")')"
check "quotes and backslashes in a program arrive as written" 0 "it's \"a\\b\"
don't" -- \
    "$DRIVE" at Spraedsheet "$SCRIPTS/quotes.rexx"
check "a program that fails part way is refused whole" 1 "Subroutine 'BOGUS' not found (nothing it did was kept)" -- \
    sh -c "printf 'CALL SETCELL \"E1\", 5\nCALL BOGUS\n' | \"$DRIVE\" at Spraedsheet -"
check "and left nothing behind" 0 "[]" -- \
    "$DRIVE" do 'ADDRESS "Spraedsheet" AS SHEET' do "SAY '[' || ASK('sheet', 'GETCELL(\"E1\")') || ']'"
check "a failed ASK is an error at its line" 1 "line 1: Function NOSUCH is not available: See https://rexxjs.org/functions/missing/ for help with missing functions and REQUIRE." -- \
    "$DRIVE" do 'ADDRESS "Spraedsheet" AS SHEET' do "SAY ASK('sheet', 'NOSUCH(1)')"

# Three processes: the stock room (RexxAE) is started too, and one script in
# the controller names both, reads the one and writes into the other.
"$DIR/stockroom" > "$WORK/room.log" 2>&1 &
ROOM_PID=$!
tries=0
while ! grep -q 'listening' "$WORK/room.log" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -gt 50 ] && { echo "FAIL: the stock room did not start"; exit 1; }
    sleep 0.1
done
check "the stock room is filled by a program sent to it" 0 "added 40 bolt - now 40
added 40 nut - now 40
added 100 washer - now 100
the room holds [\"bolt\",\"nut\",\"washer\"]" -- \
    "$DRIVE" at Stockroom "$SCRIPTS/restock.rexx"
check "one script names both, reads the stock room and writes Spraedsheet; the totals agree" 0 "3 items written to the sheet
total worked out here: 180
total worked out by the sheet: 180
they agree" -- \
    "$DRIVE" run "$SCRIPTS/stocktake.rexx"
check "what it wrote is in the sheet" 0 "washer 100" -- \
    "$DRIVE" do 'ADDRESS "Spraedsheet" AS SHEET' do "SAY ASK('sheet', 'GETCELL(\"A3\")') ASK('sheet', 'GETCELL(\"B3\")')"

if [ "$fails" -ne 0 ]; then echo "$fails failed"; exit 1; fi
echo "all passed: RexxAE in the controller and the stock room, RexxJS in Spraedsheet, each found by its name"
