#!/bin/sh
# The controller (rexx, RexxAE) reaching Spraedsheet (RexxJS, a sae
# application) at the port its control bus's name stands for (14919 for
# "spreadsheet"), with the key from Spraedsheet's courier file, over sae's
# sealed control bus, and then Vaector beside it, headless, at a port: three
# processes. Needs `make remote` (tools/test_remote_sheet.sh build/rexx build/vaector/vaector),
# a built sae and a spraedsheet checkout:
#   SAE_DIR          sae's checkout (default ../sae), with target/build/bin/sae
#   SPRAEDSHEET_DIR  spraedsheet's checkout (default ../spraedsheet)
# Exits 3, having checked nothing, when those are not there: that is not a
# pass. HOME is a scratch folder for rexx and Vaector, and
# Spraedsheet's data folder is the one rexx looks in under it, so no
# courier file is written anywhere else. Spraedsheet has no window
# (AETHER_UI_HEADLESS=1).
set -u
REXX_ARG="${1:-build/rexx}"
REXX="$(cd "$(dirname "$REXX_ARG")" && pwd)/$(basename "$REXX_ARG")"
APP_ARG="${2:-build/vaector/vaector}"
VAECTOR="$(cd "$(dirname "$APP_ARG")" && pwd)/$(basename "$APP_ARG")"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
SAE_DIR="$(cd "${SAE_DIR:-$HERE/../sae}" 2>/dev/null && pwd)"
SPRAEDSHEET_DIR="$(cd "${SPRAEDSHEET_DIR:-$HERE/../spraedsheet}" 2>/dev/null && pwd)"
SCRIPTS="$HERE/examples/remote/scripts"
[ -x "$REXX" ] && [ -x "$VAECTOR" ] || { echo "run 'make remote' first"; exit 2; }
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
    "$REXX" do 'ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET' do "'SETCELL(\"A9\", \"7\")'" do 'SAY RC RESULT' do "SAY ASK('sheet', 'GETCELL(\"A9\")') * 6"
check "a RexxAE script that sends commands and a whole program" 0 "total, as RESULT: 42
total plus one, worked out by RexxAE: 43
RC 1 - Function NOSUCH is not available: See https://rexxjs.org/functions/missing/ for help with missing functions and REQUIRE.
spraedsheet said: squares written
the program came to 9" -- \
    "$REXX" run "$SCRIPTS/ledger.rexx"
check "a whole RexxJS program from stdin, sent as it is" 0 "column D filled, total 250" -- \
    sh -c "\"$REXX\" at Spraedsheet - < \"$SCRIPTS/fill.rexx\""
check "the sheet kept what that program wrote" 0 "250" -- \
    "$REXX" do 'ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET' do "SAY ASK('sheet', 'GETCELL(\"D5\")')"
check "quotes and backslashes in a program arrive as written" 0 "it's \"a\\b\"
don't" -- \
    "$REXX" at Spraedsheet "$SCRIPTS/quotes.rexx"
check "a program that fails part way is refused whole" 1 "Subroutine 'BOGUS' not found (nothing it did was kept)" -- \
    sh -c "printf 'CALL SETCELL \"E1\", 5\nCALL BOGUS\n' | \"$REXX\" at Spraedsheet -"
check "and left nothing behind" 0 "[]" -- \
    "$REXX" do 'ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET' do "SAY '[' || ASK('sheet', 'GETCELL(\"E1\")') || ']'"
check "Spraedsheet listens at the port its bus name stands for" 0 "14919" -- \
    "$REXX" do "SAY PORT_FOR('spreadsheet')"
cat > "$WORK/repl.in" <<'EOF'
ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET
x = 6
ADDRESS SHEET 'SETCELL("F1", "' || x || '")'
SAY RC RESULT
y = x * 2
= y
ADDRESS SHEET 'SETCELL("F2", "' || y || '")'
SAY RC RESULT
= ASK('sheet', 'GETCELL("F1")') + ASK('sheet', 'GETCELL("F2")')
EOF
check "rexx repl: variables stay here; each command is one request whose RC and RESULT come back" 0 "0 6
12
0 12
18" -- \
    sh -c "\"$REXX\" repl < \"$WORK/repl.in\""
check "a courier file whose port is not the one named is refused" 0 "2 Spraedsheet's control bus is at http://127.0.0.1:14919/api/spreadsheet, not port 14920" -- \
    "$REXX" do 'ADDRESS "port:14920" AUTH "courier:Spraedsheet" AS SHEET' do "'x'" do 'SAY RC ERRORTEXT'
check "a failed ASK is an error at its line" 1 "line 1: Function NOSUCH is not available: See https://rexxjs.org/functions/missing/ for help with missing functions and REQUIRE." -- \
    "$REXX" do 'ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET' do "SAY ASK('sheet', 'NOSUCH(1)')"

# Three processes: Vaector (RexxAE) is started too, headless, and one script in
# the controller names both, reads the one and writes into the other.
printf 'square 100 100 40\ncircle 200 150 30\ntriangle 300 100 50\n' > "$WORK/pic.txt"
# At this run's own port, so a Vaector already open is not met.
PNAME="rexxae-sheet-test-$$"
VAECTOR_KEY="a-key-the-developer-chose-$$"
export VAECTOR_KEY
"$VAECTOR" --port:"$PNAME" --auth:vaector --headless "$WORK/pic.txt" > "$WORK/vaector.log" 2>&1 &
ROOM_PID=$!
tries=0
while ! grep -q 'listening' "$WORK/vaector.log" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -gt 50 ] && { echo "FAIL: Vaector did not start"; exit 1; }
    sleep 0.1
done
check "Vaector takes a program sent to it" 0 "1 squares, 1 circles, 1 triangles" -- \
    "$REXX" send --port:"$PNAME" --auth:vaector "$HERE/examples/vaector/scripts/report.rexx"
check "one script names both, reads Vaector and writes Spraedsheet; the totals agree" 0 "3 shapes written to the sheet
total size worked out here: 120
total size worked out by the sheet: 120
they agree" -- \
    sh -c "sed 's/port:vaector/port:$PNAME/' \"$SCRIPTS/tosheet.rexx\" | \"$REXX\" -"
check "what it wrote is in the sheet" 0 "triangle 50" -- \
    "$REXX" do 'ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET' do "SAY ASK('sheet', 'GETCELL(\"A3\")') ASK('sheet', 'GETCELL(\"B3\")')"

if [ "$fails" -ne 0 ]; then echo "$fails failed"; exit 1; fi
echo "all passed: RexxAE in the controller and in Vaector, RexxJS in Spraedsheet, each at its port"
