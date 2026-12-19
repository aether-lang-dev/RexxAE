#!/bin/sh
# The remote example as separate real processes: the stock room, and
# controllers (send, drive) that find it by its name, or at a port with a
# key reference, and send it Rexx over its sealed wire. Needs the binaries `make remote` builds. HOME is a
# scratch folder for every process here, so the stock room's courier file
# is written there and nowhere else. Exits non-zero if any check differs.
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
check "a line in clear is refused, in clear" 0 "REFUSED a frame that does not open with the stock room's key (malformed)" -- \
    python3 -c "
import socket,sys
s=socket.create_connection(('127.0.0.1',int(sys.argv[1])))
s.sendall(b'{\"op\":\"do\",\"text\":\"SAY 1\"}\n')
print(s.makefile().readline().strip())" "$PORT"
cp "$COURIER" "$WORK/courier.saved"
python3 -c "
import json,sys
p=sys.argv[1]; d=json.load(open(p)); d['key']='not-this-launch-key00'; open(p,'w').write(json.dumps(d))" "$COURIER"
check "a controller holding another key is refused" 1 "refused: a frame that does not open with the stock room's key (bad_key)" -- \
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
check "drive: a name the script never gave is refused, with how to give it" 0 "13 no environment named 'shop' here; name one with ADDRESS \"port:name\" AUTH \"ref\" AS SHOP" -- \
    "$DRIVE" do "ADDRESS SHOP 'count bolt'" do 'SAY RC ERRORTEXT'
check "drive: an application that is not running is RC 2, and the script carries on" 0 "2 no courier file at $DATA/Elsewhere/.control-bus: is Elsewhere running?" -- \
    "$DRIVE" do 'ADDRESS "Elsewhere" AS E' do "'x'" do 'SAY RC ERRORTEXT'
check "drive: a path is not an application name" 0 "2 '../Stockroom' is not an application name" -- \
    "$DRIVE" do 'ADDRESS "../Stockroom" AS E' do "'x'" do 'SAY RC ERRORTEXT'
check "drive: a URL, or AUTH with a name, is refused" 0 "2 this host reaches applications at a port or by name, not by URL
2 an application found by name needs no AUTH: its key is in its courier file" -- \
    "$DRIVE" do 'ADDRESS "http://127.0.0.1:2410/api/x" AS U' do "'x'" do 'SAY RC ERRORTEXT' do 'ADDRESS "Stockroom" AUTH "k" AS A' do "'x'" do 'SAY RC ERRORTEXT'

# Stopped: the courier file goes with it, and the key with the file.
kill "$APP_PID"; wait "$APP_PID" 2>/dev/null
check "stopped, the stock room removes its courier file" 0 "gone" -- \
    sh -c "[ -e \"$COURIER\" ] && echo there || echo gone"
check "and a controller is told it is not running" 1 "no courier file at $COURIER: is Stockroom running?" -- \
    "$SEND" do 'SAY 1'

# At a port, with a key the reference names: nothing written, nothing looked
# up. The port's name is this run's own, so two runs do not meet; its number
# is the port-calculator formula's, worked out here apart from the engine.
PNAME="rexxae-remote-test-$$"
P="$(python3 -c "
import sys
c=0
for b in sys.argv[1].lower().encode():
    c^=b
    for _ in range(8): c=(c>>1)^0xA001 if c&1 else c>>1
print(c+1024 if c<1024 else c)" "$PNAME")"
STOCKROOM_KEY="a-key-the-developer-chose-$$"
OTHER_KEY="another-key-entirely-$$"
SHORT_KEY="short"
export STOCKROOM_KEY OTHER_KEY SHORT_KEY
check "at a port: a key shorter than 16 characters is not taken" 1 "stockroom: the key in SHORT_KEY is shorter than 16 characters" -- \
    "$APP" --port "$PNAME" --auth short
check "at a port: an unset key is named, not guessed" 1 "stockroom: no key for 'unset': UNSET_KEY is not set" -- \
    "$APP" --port "$PNAME" --auth unset
"$APP" --port "$PNAME" --auth stockroom > "$WORK/port.log" 2>&1 &
APP_PID=$!
tries=0
while ! grep -q 'listening' "$WORK/port.log" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -gt 50 ] && { echo "FAIL: the stock room did not start at a port"; cat "$WORK/port.log"; exit 1; }
    sleep 0.1
done
check "at a port: it says where, and which reference its key came from" 0 "stockroom: listening on 127.0.0.1:$P, with the key 'stockroom' refers to" -- \
    cat "$WORK/port.log"
check "at a port: no courier file is written" 0 "none" -- \
    sh -c "[ -e \"$COURIER\" ] && echo there || echo none"
"$APP" --port "$PNAME" --auth stockroom > "$WORK/second.log" 2>&1
second=$?
check "at a port: a second one cannot take the same port" 1 "stockroom: cannot listen on 127.0.0.1:$P" -- \
    sh -c "cut -d: -f1-3 \"$WORK/second.log\"; exit $second"
check "send: at the port by its name, then by its number, with the key reference" 0 "x is 42
5" -- \
    sh -c "\"$SEND\" --port \"$PNAME\" --auth stockroom do 'x = 6 * 7' do \"SAY 'x is' x\" && \"$SEND\" --port $P --auth stockroom do \"ADDRESS STOCK 'add bolt 5'\" do \"SAY STOCK('bolt')\""
check "drive: PORT_FOR gives the number the stock room is listening on" 0 "$P" -- \
    "$DRIVE" do "SAY PORT_FOR('$PNAME')"
check "drive: ADDRESS \"port:name\" AUTH \"ref\" AS STOCK reaches it; ASK and RUN_AT too" 0 "0 5
6
said: from the port" -- \
    "$DRIVE" do "ADDRESS \"port:$PNAME\" AUTH \"stockroom\" AS STOCK" do "'SAY STOCK(''bolt'')'" do 'SAY RC RESULT' \
        do "SAY ASK('stock', 'STOCK(''bolt'')') + 1" \
        do "LET a = RUN_AT('stock', 'SAY ''from the port''')" do "DO l OVER a.said; SAY 'said:' l; END"
check "drive: the port as a number reaches the same room" 0 "5" -- \
    "$DRIVE" do "ADDRESS \"port:$P\" AUTH \"stockroom\" AS STOCK" do "'SAY STOCK(''bolt'')'" do 'SAY RESULT'
check "drive: another key is refused by the stock room" 0 "2 refused: a frame that does not open with the stock room's key (bad_key)" -- \
    "$DRIVE" do "ADDRESS \"port:$PNAME\" AUTH \"other\" AS STOCK" do "'SAY 1'" do 'SAY RC ERRORTEXT'
check "drive: a port without AUTH, a key not set, a bad reference and a bad port are RC 2" 0 "2 a port needs AUTH and a key reference: ADDRESS \"port:$PNAME\" AUTH \"ref\" AS S
2 no key for 'nokey': NOKEY_KEY is not set
2 'two words' is not a key reference (a letter, then letters, digits and '_')
2 port 70000 is not between 1 and 65535" -- \
    "$DRIVE" do "ADDRESS \"port:$PNAME\" AS S" do "'x'" do 'SAY RC ERRORTEXT' \
        do 'ADDRESS "port:1" AUTH "nokey" AS S' do "'x'" do 'SAY RC ERRORTEXT' \
        do 'ADDRESS "port:1" AUTH "two words" AS S' do "'x'" do 'SAY RC ERRORTEXT' \
        do 'ADDRESS "port:70000" AUTH "stockroom" AS S' do "'x'" do 'SAY RC ERRORTEXT'
kill "$APP_PID"; wait "$APP_PID" 2>/dev/null

# Something else takes the port while the stock room is not running. It
# cannot read the controller's frame, and its answer does not open with the
# key, so the controller is told so rather than fooled.
python3 -c '
import socket,sys
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
s.bind(("127.0.0.1",int(sys.argv[1]))); s.listen(1)
open(sys.argv[2],"w").write("up")
s.settimeout(10)
c,_=s.accept(); got=c.makefile().readline()
open(sys.argv[3],"w").write("in clear: " + ("yes" if "secret" in got else "no"))
c.sendall(b"AE1:00:00\n"); c.close()' "$P" "$WORK/squat.up" "$WORK/squat.saw" &
SQUAT_PID=$!
tries=0
while [ ! -e "$WORK/squat.up" ]; do
    tries=$((tries + 1)); [ "$tries" -gt 50 ] && break; sleep 0.1
done
check "a squatter on the port gets an answer to nothing: its own does not open with the key" 0 "2 an answer that does not open with the key (bad_key)" -- \
    "$DRIVE" do "ADDRESS \"port:$PNAME\" AUTH \"stockroom\" AS STOCK" do "'SAY ''secret plans'''" do 'SAY RC ERRORTEXT'
wait "$SQUAT_PID" 2>/dev/null
check "and the squatter saw no Rexx in clear" 0 "in clear: no" -- cat "$WORK/squat.saw"

if [ "$fails" -ne 0 ]; then echo "$fails failed"; exit 1; fi
echo "all passed: separate processes, the stock room found by its name and at a port"
