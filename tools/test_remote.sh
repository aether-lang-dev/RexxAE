#!/bin/sh
# The remote example as separate real processes: the stock room, and
# controllers (send, drive) that connect to it over loopback TCP and send it
# Rexx. Needs the
# binaries `make remote` builds. Exits non-zero on the first difference.
set -u
DIR="${1:-build/remote}"
APP="$DIR/stockroom"
SEND="$DIR/send"
DRIVE="$DIR/drive"
SCRIPTS="$(dirname "$0")/../examples/remote/scripts"
[ -x "$APP" ] && [ -x "$SEND" ] && [ -x "$DRIVE" ] || { echo "run 'make remote' first"; exit 2; }

WORK="$(mktemp -d)"
STOCKROOM_TOKEN="test-$$-0123456789abcdef"
STOCKROOM_PORT=0
export STOCKROOM_TOKEN STOCKROOM_PORT
"$APP" > "$WORK/app.log" 2>&1 &
APP_PID=$!
trap 'kill "$APP_PID" 2>/dev/null; wait "$APP_PID" 2>/dev/null; rm -rf "$WORK"' EXIT

# The app chose its port; read it from its first line.
tries=0
while ! grep -q 'listening on' "$WORK/app.log" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -gt 50 ] && { echo "FAIL: the stock room did not start"; cat "$WORK/app.log"; exit 1; }
    sleep 0.1
done
STOCKROOM_PORT="$(sed -n 's/.*127\.0\.0\.1:\([0-9]*\).*/\1/p' "$WORK/app.log" | head -1)"

fails=0
# check NAME EXPECTED_EXIT EXPECTED_OUTPUT -- command...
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

check "lines in one connection share variables" 0 "x is 42" -- \
    "$SEND" do 'x = 6 * 7' do "SAY 'x is' x"
check "another connection does not see them" 0 "X" -- \
    "$SEND" do 'SAY x'
check "a whole script from stdin restocks the room" 0 "added 40 bolt - now 40
added 40 nut - now 40
added 100 washer - now 100
the room holds [\"bolt\",\"nut\",\"washer\"]" -- \
    sh -c "\"$SEND\" run - < \"$SCRIPTS/restock.rexx\""
check "the room kept that for the next controller" 0 "40" -- \
    "$SEND" do "SAY STOCK('bolt')"
check "a script's EXIT code comes back; a refused command is not fatal" 1 "picked 12 bolt - 28 left
picked 12 nut - 28 left
cannot pick gasket - only 0 gasket left" -- \
    "$SEND" run "$SCRIPTS/pick.rexx"
check "a loaded script leaves its variables in the session" 0 "3" -- \
    sh -c "printf 'a = 1\nb = 2\n' | \"$SEND\" load - do 'SAY a + b'"
check "reset forgets them" 0 "A" -- \
    "$SEND" do 'a = 1' reset do 'SAY a'
check "a syntax error names its line and stops the controller" 1 "line 2: expected expression" -- \
    sh -c "printf 'SAY 1\nSAY 1 +\n' | \"$SEND\" run -"
check "a script that does not end is cancelled" 1 "line 1: cancelled by host: more than 200000 steps" -- \
    "$SEND" do 'DO FOREVER; x = 1; END'
check "the room still answers after that" 0 "28" -- \
    "$SEND" do "SAY STOCK('nut')"
check "the wrong token is refused" 1 "not authorised" -- \
    env STOCKROOM_TOKEN=not-the-token-0000000 "$SEND" do 'SAY 1'
check "a script cannot reach the system" 0 "13 no 'system' environment here; use ADDRESS STOCK" -- \
    "$SEND" do "ADDRESS SYSTEM 'id'" do 'SAY RC ERRORTEXT'

# Two controllers connected at once: the first stays connected, idle, while
# the second comes and goes; each has its own variables, both see the room.
"$SEND" do "mine = 'first'" do "ADDRESS STOCK 'add rivet 1'" wait 1500 do "SAY mine STOCK('rivet')" > "$WORK/first.out" 2>&1 &
FIRST_PID=$!
sleep 0.5
check "a second controller is served while the first stays connected" 0 "MINE
11" -- \
    "$SEND" do 'SAY mine' do "ADDRESS STOCK 'add rivet 10'" do "SAY STOCK('rivet')"
wait "$FIRST_PID"
check "the first kept its variables and sees what the second did" 0 "first 11" -- \
    cat "$WORK/first.out"

# drive: a controller that embeds RexxAE. Its script runs here; the quoted
# lines and the STOCKROOM calls run in the stock room, on one connection.
check "drive: lines sent across keep a session there; RC and RESULT come back here" 0 "0 6
1 line 1: expected expression" -- \
    "$DRIVE" do "ADDRESS STOCKROOM" do "'n = 3'" do "'SAY n * 2'" do "SAY RC RESULT" do "'SAY 1 +'" do "SAY RC ERRORTEXT"
check "drive: a value worked out there arrives typed, for arithmetic here" 0 "29" -- \
    "$DRIVE" do "SAY STOCKROOM('STOCK(''nut'')') + 1"
check "drive: a whole program sent across; what it said and its exit code come back" 0 "said: hello
said: 15
exit 5" -- \
    "$DRIVE" do "LET a = STOCKROOM_RUN(['SAY ''hello''', 'ADDRESS STOCK ''add rivet 4''', 'SAY RESULT', 'EXIT 5'])" do "DO l OVER a.said; SAY 'said:' l; END" do "SAY 'exit' a.exit"
check "drive stock: a whole script from stdin, sent as it is" 1 "picked 12 bolt - 16 left
picked 12 nut - 16 left
cannot pick gasket - only 0 gasket left" -- \
    sh -c "\"$DRIVE\" stock - < \"$SCRIPTS/pick.rexx\""
check "drive: with no stock room to reach, RC is 2 and the script carries on" 0 "2 cannot connect to the stock room on port 1: connection failed" -- \
    env STOCKROOM_PORT=1 "$DRIVE" do "ADDRESS STOCKROOM 'SAY 1'" do 'SAY RC ERRORTEXT'

if [ "$fails" -ne 0 ]; then echo "$fails failed"; exit 1; fi
echo "all passed: separate processes, 127.0.0.1:$STOCKROOM_PORT"
