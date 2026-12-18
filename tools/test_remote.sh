#!/bin/sh
# The remote example as separate real processes: the stock room, and
# controllers (send, drive) that find it by its name and send it Rexx over
# its sealed wire. Needs the binaries `make remote` builds. HOME is a
# scratch folder for every process here, so the stock room's courier file
# is written there and nowhere else. Exits non-zero on the first difference.
set -u
DIR="$(cd "${1:-build/remote}" && pwd)"
APP="$DIR/stockroom"
SEND="$DIR/send"
DRIVE="$DIR/drive"
SCRIPTS="$(cd "$(dirname "$0")/../examples/remote/scripts" && pwd)"
[ -x "$APP" ] && [ -x "$SEND" ] && [ -x "$DRIVE" ] || { echo "run 'make remote' first"; exit 2; }

WORK="$(mktemp -d)"
HOME="$WORK"
export HOME
case "$(uname -s)" in
    Darwin) DATA="$HOME/Library/Application Support" ;;
    *) DATA="$HOME/.local/share" ;;
esac
COURIER="$DATA/Stockroom/.control-bus"
"$APP" > "$WORK/app.log" 2>&1 &
APP_PID=$!
trap 'kill "$APP_PID" 2>/dev/null; wait "$APP_PID" 2>/dev/null; rm -rf "$WORK"' EXIT

tries=0
while ! grep -q 'listening' "$WORK/app.log" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -gt 50 ] && { echo "FAIL: the stock room did not start"; cat "$WORK/app.log"; exit 1; }
    sleep 0.1
done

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

# The courier file, as sae's control bus writes its own.
mode="$(ls -l "$COURIER" | cut -c1-10)"
check "the courier file is readable by this user only" 0 "-rw-------" -- echo "$mode"
check "it names a loopback address and a key, and nothing else" 0 "key url tcp://127.0.0.1" -- \
    python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(' '.join(sorted(d)), d['url'].rsplit(':',1)[0])" "$COURIER"
check "a second stock room will not start beside it" 1 "stockroom: another stock room is running ($COURIER)" -- "$APP"

# send: a controller that passes text along.
check "lines in one connection share variables" 0 "x is 42" -- \
    "$SEND" do 'x = 6 * 7' do "SAY 'x is' x"
check "another connection does not see them" 0 "X" -- \
    "$SEND" do 'SAY x'
check "a whole script from stdin restocks the room" 0 "added 40 bolt - now 40
added 40 nut - now 40
added 100 washer - now 100
the room holds [\"bolt\",\"nut\",\"washer\"]" -- \
    sh -c "\"$SEND\" run - < \"$SCRIPTS/restock.rexx\""
check "a value comes back as JSON" 0 "40
[\"bolt\",\"nut\",\"washer\"]" -- \
    "$SEND" value "STOCK('bolt')" value 'ITEMS()'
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
check "a script cannot reach the system" 0 "13 no 'system' environment here; use ADDRESS STOCK" -- \
    "$SEND" do "ADDRESS SYSTEM 'id'" do 'SAY RC ERRORTEXT'

# Without the key: a line in clear, and a courier file with another key.
PORT="$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['url'].rsplit(':',1)[1])" "$COURIER")"
check "a line in clear is refused, in clear" 0 "REFUSED a frame that does not open with this launch's key (malformed)" -- \
    python3 -c "
import socket,sys
s=socket.create_connection(('127.0.0.1',int(sys.argv[1])))
s.sendall(b'{\"op\":\"do\",\"text\":\"SAY 1\"}\n')
print(s.makefile().readline().strip())" "$PORT"
cp "$COURIER" "$WORK/courier.saved"
python3 -c "
import json,sys
p=sys.argv[1]; d=json.load(open(p)); d['key']='not-this-launch-key00'; open(p,'w').write(json.dumps(d))" "$COURIER"
check "a controller holding another key is refused" 1 "refused: a frame that does not open with this launch's key (bad_key)" -- \
    "$SEND" do 'SAY 1'
cp "$WORK/courier.saved" "$COURIER"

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

# drive: a controller that embeds RexxAE. Its script names the stock room by
# its name; the quoted lines, ASK and RUN_AT run there, on one connection.
check "drive: lines sent across keep a session there; RC and RESULT come back here" 0 "0 6
1 line 1: expected expression" -- \
    "$DRIVE" do 'ADDRESS "Stockroom" AS STOCK' do "'n = 3'" do "'SAY n * 2'" do "SAY RC RESULT" do "'SAY 1 +'" do "SAY RC ERRORTEXT"
check "drive: ASK brings a value worked out there, typed, for arithmetic here" 0 "29" -- \
    "$DRIVE" do 'ADDRESS "Stockroom" AS STOCK' do "SAY ASK('stock', 'STOCK(''nut'')') + 1"
check "drive: RUN_AT sends a whole program; what it said and its exit code come back" 0 "said: hello
said: 15
exit 5" -- \
    "$DRIVE" do 'ADDRESS "Stockroom" AS STOCK' do "LET a = RUN_AT('stock', ['SAY ''hello''', 'ADDRESS STOCK ''add rivet 4''', 'SAY RESULT', 'EXIT 5'])" do "DO l OVER a.said; SAY 'said:' l; END" do "SAY 'exit' a.exit"
check "drive at: a whole script from stdin, sent as it is" 1 "picked 12 bolt - 16 left
picked 12 nut - 16 left
cannot pick gasket - only 0 gasket left" -- \
    sh -c "\"$DRIVE\" at Stockroom - < \"$SCRIPTS/pick.rexx\""
check "drive: a name the script never gave is refused, with how to give it" 0 "13 no environment named 'shop' here; name one with ADDRESS \"application\" AS SHOP" -- \
    "$DRIVE" do "ADDRESS SHOP 'count bolt'" do 'SAY RC ERRORTEXT'
check "drive: an application that is not running is RC 2, and the script carries on" 0 "2 no courier file at $DATA/Elsewhere/.control-bus: is Elsewhere running?" -- \
    "$DRIVE" do 'ADDRESS "Elsewhere" AS E' do "'x'" do 'SAY RC ERRORTEXT'
check "drive: a path is not an application name" 0 "2 '../Stockroom' is not an application name" -- \
    "$DRIVE" do 'ADDRESS "../Stockroom" AS E' do "'x'" do 'SAY RC ERRORTEXT'
check "drive: a URL or an AUTH value is refused: applications are found by name" 0 "2 this host reaches applications by name, not by URL
2 an application found by name needs no AUTH: its key is in its courier file" -- \
    "$DRIVE" do 'ADDRESS "http://127.0.0.1:2410/api/x" AS U' do "'x'" do 'SAY RC ERRORTEXT' do 'ADDRESS "Stockroom" AUTH "k" AS A' do "'x'" do 'SAY RC ERRORTEXT'

# Stopped: the courier file goes with it, and the key with the file.
kill "$APP_PID"; wait "$APP_PID" 2>/dev/null
check "stopped, the stock room removes its courier file" 0 "gone" -- \
    sh -c "[ -e \"$COURIER\" ] && echo there || echo gone"
check "and a controller is told it is not running" 1 "no courier file at $COURIER: is Stockroom running?" -- \
    "$SEND" do 'SAY 1'

if [ "$fails" -ne 0 ]; then echo "$fails failed"; exit 1; fi
echo "all passed: separate processes, the stock room found by its name"
