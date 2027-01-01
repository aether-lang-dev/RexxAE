#!/bin/sh
# The remote example as separate real processes: Vaector, headless, listening
# at a port with a key, and controllers (`rexx send`, which passes text
# along, and `rexx`, which runs Rexx here and reaches Vaector from it) that
# send it Rexx over its sealed wire. Needs the binaries `make remote`
# builds: tools/test_remote.sh build/rexx build/vaector/vaector. The port's name
# is this run's own, so two runs (or a Vaector already open) do not meet; its
# number is the port-calculator formula's, worked out here apart from the
# engine. HOME is a scratch folder for every process here. Exits non-zero
# if any check differs.
set -u
REXX_ARG="${1:-build/rexx}"
REXX="$(cd "$(dirname "$REXX_ARG")" && pwd)/$(basename "$REXX_ARG")"
APP_ARG="${2:-build/vaector/vaector}"
APP="$(cd "$(dirname "$APP_ARG")" && pwd)/$(basename "$APP_ARG")"
SCRIPTS="$(cd "$(dirname "$0")/../examples/vaector/scripts" && pwd)"
[ -x "$APP" ] && [ -x "$REXX" ] || { echo "run 'make remote' first"; exit 2; }

WORK="$(mktemp -d)"
HOME="$WORK"
# Under MSYS2 the programs are native Windows ones and print C:/... where
# this shell has /tmp/...: SHOWN is the scratch folder as they name it.
SHOWN="$WORK"
if command -v cygpath >/dev/null 2>&1; then SHOWN="$(cygpath -m "$WORK")"; fi
export HOME
# Where an application's data folder is, and the courier file of one that
# is not running, as the programs name them. Windows keeps application
# data under %APPDATA%, not HOME, and writes its paths with backslashes:
# it is pointed at the scratch folder too.
case "$(uname -s)" in
    Darwin) DATA="$HOME/Library/Application Support"; NO_COURIER="$DATA/Spraedsheet/.control-bus" ;;
    MINGW*|MSYS*) DATA="$WORK/AppData"; APPDATA="$(cygpath -w "$WORK")\\AppData"; export APPDATA
        NO_COURIER="$APPDATA\\Spraedsheet\\.control-bus" ;;
    *) DATA="$HOME/.local/share"; NO_COURIER="$DATA/Spraedsheet/.control-bus" ;;
esac
PNAME="rexxae-remote-test-$$"
P="$(python3 -c "
import sys
c=0
for b in sys.argv[1].lower().encode():
    c^=b
    for _ in range(8): c=(c>>1)^0xA001 if c&1 else c>>1
print(c+1024 if c<1024 else c)" "$PNAME")"
VAECTOR_KEY="a-key-the-developer-chose-$$"
OTHER_KEY="another-key-entirely-$$"
SHORT_KEY="short"
export VAECTOR_KEY OTHER_KEY SHORT_KEY
# `rexx send` at this run's port, with the key 'vaector' refers to; and `rexx`.
SEND="$WORK/send"
printf '#!/bin/sh\nexec "%s" send --port:%s --auth:vaector "$@"\n' "$REXX" "$PNAME" > "$SEND"
chmod +x "$SEND"
# The sites icons come from, stood in for; and a setting that lets scripts ask.
ICONS_LOG="$WORK/icons.log"; : > "$ICONS_LOG"
python3 "$(dirname "$0")/icons_stand_in.py" "$ICONS_LOG" > "$WORK/icons.port" & ICONS_PID=$!
while [ ! -s "$WORK/icons.port" ]; do sleep 0.1; done
VAECTOR_ICONS_AT="http://127.0.0.1:$(cat "$WORK/icons.port")"; export VAECTOR_ICONS_AT
PIC="$WORK/pic.txt"
printf 'square 100 100 40\n' > "$PIC"
"$APP" --port:"$PNAME" --auth:vaector --headless "$PIC" > "$WORK/app.log" 2>&1 &
APP_PID=$!
trap 'kill "$APP_PID" "${SVG_PID:-}" "$ICONS_PID" 2>/dev/null; wait "$APP_PID" 2>/dev/null; rm -rf "$WORK"' EXIT

tries=0
while ! grep -q 'listening' "$WORK/app.log" 2>/dev/null; do
    tries=$((tries + 1))
    [ "$tries" -gt 50 ] && { echo "FAIL: Vaector did not start"; cat "$WORK/app.log"; exit 1; }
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

# Where it listens: the port it was given, with the key its reference names.
check "it says where, and which reference its key came from" 0 "vaector: listening on 127.0.0.1:$P, with the key 'vaector' refers to" -- \
    cat "$WORK/app.log"
check "nothing is written in its data folder" 0 "none" -- \
    sh -c "[ -e \"$DATA/Vaector\" ] && echo there || echo none"
"$APP" --port:"$PNAME" --auth:vaector --headless "$WORK/port2.txt" > "$WORK/second.log" 2>&1
second=$?
check "a second Vaector cannot take the same port" 1 "vaector: cannot listen on 127.0.0.1:$P" -- \
    sh -c "cut -d: -f1-3 \"$WORK/second.log\"; exit $second"
check "a key shorter than 16 characters is not taken" 1 "vaector: the key in SHORT_KEY is shorter than 16 characters" -- \
    "$APP" --port:"$PNAME" --auth:short --headless "$WORK/port.txt"
check "an unset key is named, not guessed" 1 "vaector: no key for 'unset': UNSET_KEY is not set" -- \
    "$APP" --port:"$PNAME" --auth:unset --headless "$WORK/port.txt"
check "without --auth, the port's name is the key's reference" 1 "vaector: no key for 'nokey_here': NOKEY_HERE_KEY is not set" -- \
    "$APP" --port:nokey-here --headless "$WORK/port.txt"
check "a port given as a number needs --auth" 2 "vaector: --port:$P needs --auth:REF, the reference its key is found by" -- \
    "$APP" --port:"$P" --headless "$WORK/port.txt"
check "the old --port NAME form is refused with the usage" 2 "usage: vaector [--port:PORT] [--auth:REF] [--headless] FILE [SCRIPT.rexx]" -- \
    "$APP" --port vaector --headless "$WORK/port.txt"

# send: a controller that passes text along.
check "lines in one connection share variables" 0 "x is 42" -- \
    "$SEND" do 'x = 6 * 7' do "SAY 'x is' x"
check "another connection does not see them" 0 "X" -- \
    "$SEND" do 'SAY x'
check "a whole script from stdin adds a row of shapes" 0 "shape-2 at 120
shape-3 at 240
shape-4 at 360
shape-5 at 480
the drawing has 5 shapes" -- \
    sh -c "\"$SEND\" run - < \"$SCRIPTS/row.rexx\""
check "a value comes back as JSON" 0 '5
{"id":"shape-1","kind":"square","x":100,"y":100,"size":40,"w":40,"h":40,"z":1,"fill":"#3b82f6","stroke":"#1e293b","width":1.5,"opacity":1,"angle":0}' -- \
    "$SEND" value 'ARRAY_LENGTH(SHAPES())' value 'SHAPE(1)'
check "a script reads the drawing through SHAPES()" 0 "1 squares, 0 circles, 4 triangles" -- \
    "$SEND" run "$SCRIPTS/report.rexx"
check "a command comes back with Vaector's RESULT" 0 "shape-6" -- \
    "$SEND" command 'add circle 320 200 30'
check "a command Vaector refuses comes back with its RC and ERRORTEXT" 4 "no shape-99" -- \
    "$SEND" command 'get 99'
check "a script's EXIT code comes back" 3 "" -- \
    "$SEND" do 'EXIT 3'
check "a loaded script leaves its variables in the session" 0 "3" -- \
    sh -c "printf 'a = 1\nb = 2\n' | \"$SEND\" load - do 'SAY a + b'"
check "reset forgets them" 0 "A" -- \
    "$SEND" do 'a = 1' reset do 'SAY a'
check "a syntax error names its line and stops the controller" 1 "line 2: expected expression" -- \
    sh -c "printf 'SAY 1\nSAY 1 +\n' | \"$SEND\" run -"
# By whichever limit this machine reaches first: 200000 steps take under the
# 2 seconds on most, and over them on a slow one.
check "a script that does not end is cancelled" 1 "line 1: cancelled by host: more than its limit" -- \
    sh -c "out=\$(\"$SEND\" do 'DO FOREVER; x = 1; END' 2>&1); code=\$?; printf '%s\n' \"\$out\" | sed -e 's/more than 200000 steps\$/more than its limit/' -e 's/more than 2000 ms\$/more than its limit/'; exit \$code"
check "the drawing still answers after that" 0 "6" -- \
    "$SEND" command 'count'
# send repl: Rexx typed line by line into one session (piped here).
check "repl: lines typed one at a time share variables, loops included" 0 "6
12" -- \
    sh -c "printf 'n = 0\ndo i = 1 to 3; n = n + i; end\n= n\n:value n * 2\n' | \"$SEND\" repl"
check "repl: a block runs as one script; a failing line does not end the session" 0 "1
2
error: line 1: expected expression
6
3" -- \
    sh -c "printf ':begin\ndo k = 1 to 2\n  SAY k\nend\n:run\nx = (\n:command count\n= k\n' | \"$SEND\" repl"
check "repl: :reset forgets the session's variables, :quit ends it" 0 "A" -- \
    sh -c "printf 'a = 1\n:reset\n= a\n:quit\n= 2\n' | \"$SEND\" repl"
check "a script cannot reach the system" 0 "13 no 'system' environment here; use ADDRESS VAECTOR" -- \
    "$SEND" do "ADDRESS SYSTEM 'id'" do 'SAY RC ERRORTEXT'
check "a script lays the drawing out and saves it to Vaector's file" 0 "tidied 6 shapes
square 80 70 40
triangle 200 70 50
triangle 320 70 50
triangle 440 70 50
triangle 560 70 50
circle 80 170 30" -- \
    sh -c "\"$SEND\" run \"$SCRIPTS/tidy.rexx\" && sleep 0.3 && cat \"$PIC\""

# A second Vaector whose file is SVG: a script draws a diagram there, saves
# it, and a third Vaector opens what was saved.
SVGNAME="rexxae-remote-svg-$$"
SVGPIC="$WORK/flow.svg"
"$APP" --port:"$SVGNAME" --auth:vaector --headless "$SVGPIC" > "$WORK/svg.log" 2>&1 &
SVG_PID=$!
tries=0
while ! grep -q 'listening' "$WORK/svg.log" 2>/dev/null; do
    tries=$((tries + 1)); [ "$tries" -gt 50 ] && break; sleep 0.1
done
SVGSEND="$WORK/svgsend"
printf '#!/bin/sh\nexec "%s" send --port:%s --auth:vaector "$@"\n' "$REXX" "$SVGNAME" > "$SVGSEND"
chmod +x "$SVGSEND"
check "a script draws a flowchart: boxes, labels, connectors, a group, and saves it" 0 "3 boxes, 2 connectors, 1 group
saved" -- \
    "$SVGSEND" run "$SCRIPTS/flowchart.rexx"
check "connectors follow a shape a script moves; back to front is a script's to change" 0 "140,100 230,100
128,120 230,173.68
shape-3 shape-4 shape-5 shape-6 shape-1 shape-2" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'get 4 points'" do 'SAY RESULT' do "'move 2 280 200'" do "'get 4 points'" do 'SAY RESULT' do "'undo'" do "'front 6'" do "'ids'" do 'SAY RESULT'
check "SVG() gives a script the drawing as SVG text" 0 "an svg document
with the label
and a connector" -- \
    "$SVGSEND" do 'svg = SVG()' do "IF INDEX(svg, '<svg xmlns=') > 0 & INDEX(svg, '</svg>') > 0 THEN SAY 'an svg document'" do "IF INDEX(svg, 'data-label=\"Ready?\"') > 0 THEN SAY 'with the label'" do "IF INDEX(svg, 'data-kind=\"connector\"') > 0 THEN SAY 'and a connector'"
check "an object takes an id, which commands and SHAPE() take as they take shape-N" 0 "rect 90 100 100 40
start rect
4 no shape with the id nobody
null" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'set 1 id start'" do "'get start'" do 'SAY RESULT' do "s = SHAPE('start')" do 'SAY s.id s.kind' do "'get nobody'" do 'SAY RC ERRORTEXT' do "SAY SHAPE('nobody')"
check "a script sets and reads what SVG says that is no property" 0 "round
class stroke-linecap
8 stroke-linecap takes butt, round, square" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'set 2 stroke-linecap round'" do "'set 2 class warm'" do "'get 2 stroke-linecap'" do 'SAY RESULT' do "'get 2 details'" do 'SAY RESULT' do "'set 2 stroke-linecap big'" do 'SAY RC ERRORTEXT' do "'undo'" do "'undo'"
check "a script gets no icons fetched until the settings let it" 0 "4 there are no icons here yet: open Vaector's Icons tab once, or let scripts fetch them in its Settings
0" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'icons ambul'" do 'SAY RC ERRORTEXT' do "'icon ambulance'" do 'SAY RESULT <> ""'
check "place puts one object behind, above or into another" 0 "shape-3 shape-6 start shape-2 shape-4 shape-5
shape-6 start shape-2 shape-3 shape-4 shape-5" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'place 6 above 3'" do "'ids'" do 'SAY RESULT' do "'place 3 into 6'" do "'ids'" do 'SAY RESULT' do "'undo'" do "'undo'"
check "SVG('selection') gives the selected objects alone" 0 "the ellipse alone" -- \
    "$SVGSEND" do "ADDRESS VAECTOR 'select 3'" do "part = SVG('selection')" do "IF INDEX(part, '<ellipse') > 0 & INDEX(part, '<rect') = 0 THEN SAY 'the ellipse alone'"
check "a script takes the selection as SVG, changes it, and pastes it: in its place, joined, and one step for undo" 0 "shape-7 shape-8 shape-9
connector shape-9 shape-7
in its place
6" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'select 2 3 5'" do "part = SVG('selection')" do "'paste' part" do 'SAY RESULT' \
        do "'get 8 kind'" do 'k = RESULT' do "'get 8 from'" do 'f = RESULT' do "'get 8 to'" do 'SAY k f RESULT' \
        do "'bounds 2'" do 'b = RESULT' do "'bounds 9'" do "IF RESULT = b THEN SAY 'in its place'; ELSE SAY b 'and' RESULT" \
        do "'undo'" do "'count'" do 'SAY RESULT'
check "and SVG of its own, at a place; what is left out is told in ERRORTEXT" 0 "0 shape-7
left out
590 395 20 10
4 not an SVG file: it has no <svg>" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'paste 600 400 <svg><rect width=\"20\" height=\"10\"/><image href=\"x.png\"/></svg>'" \
        do 'SAY RC RESULT' do 'SAY LEFT(ERRORTEXT, 8)' do "'bounds 7'" do 'SAY RESULT' do "'undo'" do "'paste <p/>'" do 'SAY RC ERRORTEXT'
check "recolour.rexx puts an amber copy of the selection below it" 0 "pasted shape-7
#f59e0b" -- \
    sh -c "\"$SVGSEND\" do \"ADDRESS VAECTOR 'select 3'\" && \"$SVGSEND\" run \"$SCRIPTS/recolour.rexx\" && \"$SVGSEND\" do \"ADDRESS VAECTOR 'get 7 fill'\" do 'SAY RESULT' do \"'undo'\""
check "outline draws a tree from one command, its indents kept on the way" 0 "4 boxes
Cy under Bob
undone" -- \
    sh -c "\"$SVGSEND\" do \"ADDRESS VAECTOR 'outline Ann\\\\n Bob\\\\n  Cy\\\\n Di'\" do \"SAY WORDS(RESULT) 'boxes'\" do \"cy = SHAPE(WORD(RESULT, 3))\" do \"DO s OVER SHAPES(); IF s.kind = 'connector' THEN IF s.to = cy.id THEN DO; b = SHAPE(s.from); SAY cy.text 'under' b.text; END; END\" do \"'undo'\" do \"SAY 'undone'\""
check "help says how to draw, from outside" 0 "VAECTOR: a drawing of shapes, connectors and text, scripted in Rexx." -- \
    sh -c "\"$SVGSEND\" command help | head -1"
check "a picture comes back over the connection, a PNG as wide as was asked for" 0 "png 500 328" -- \
    sh -c "\"$SVGSEND\" command 'picture numbers 500' | python3 -c 'import sys,base64,struct
b=base64.b64decode(sys.stdin.read()); print(b[1:4].decode().lower(), *struct.unpack(\">II\", b[16:24]))'"
# An agent that speaks MCP: rexx mcp, its messages on stdin and stdout.
cat > "$WORK/mcp.py" <<'PY'
import base64, json, subprocess, sys
sys.stdout.reconfigure(newline="\n")    # Windows' Python would end lines with \r\n
p = subprocess.Popen(sys.argv[1:], stdin=subprocess.PIPE, stdout=subprocess.PIPE, encoding="utf-8")
def ask(method, params):
    p.stdin.write(json.dumps({"jsonrpc": "2.0", "id": 1, "method": method, "params": params}) + "\n"); p.stdin.flush()
    return json.loads(p.stdout.readline())["result"]
def use(name, **args):
    r = ask("tools/call", {"name": name, "arguments": args})
    return r["isError"], [c.get("text") or c["mimeType"] for c in r["content"]], r
print(ask("initialize", {"protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "t", "version": "1"}})["protocolVersion"])
print(" ".join(t["name"] for t in ask("tools/list", {})["tools"]))
print(use("help")[1][0].split(":")[0])
wrong, said, r = use("run", script="ADDRESS VAECTOR\n'count'\nn = RESULT\n'add rect 500 300 80 40'\nid = RESULT\n'set' id 'text Caf\u00e9'\n'get' id 'text'\nSAY RESULT\n'count'\nSAY RESULT - n\n'save'\nSAY RC ERRORTEXT", picture=True)
print(wrong, said); print(base64.b64decode(r["content"][1]["data"])[1:4])
print(use("run", script="SAY 'so far'\nSAY NOSUCH(1)")[:2])
use("run", script="ADDRESS VAECTOR 'undo'"); p.stdin.close(); print(p.wait(10))
PY
check "rexx mcp: an agent reads the help, draws, sees it, and is not let save" 0 "2025-11-25
help run picture
VAECTOR
False ['Caf\xe9\n1\n4 saving is not allowed from here\n', 'image/png']
b'PNG'
(True, ['so far\nThe script failed, line 2: unknown or unavailable function: NOSUCH'])
0" -- env PYTHONIOENCODING=ascii:backslashreplace python3 "$WORK/mcp.py" "$REXX" mcp --port:"$SVGNAME" --auth:vaector
check "rexx mcp says so when nothing is listening, and is ready when something is" 0 "nobody was not reached: nothing listening on 127.0.0.1" -- \
    sh -c "printf '%s\n%s\n' '{\"jsonrpc\":\"2.0\",\"id\":0,\"method\":\"initialize\",\"params\":{}}' '{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"tools/call\",\"params\":{\"name\":\"help\"}}' | \"$REXX\" mcp --port:nobody --auth:vaector | tail -1 | grep -o 'nobody was not reached: nothing listening on 127.0.0.1'"
cat > "$WORK/five.sh" <<'SH'
count() { "$1" command count; }
before="$(count "$1")"
for s in ring star bars month; do "$1" run "$2/$s.rexx"; done
"$1" do "ADDRESS VAECTOR 'add rect 300 20 30 30'" do "'select' RESULT"
"$1" run "$2/around.rexx"
"$1" do "ADDRESS VAECTOR" do "'count rect'" do "SAY RESULT"
for k in 1 2 3 4 5 6; do "$1" command undo; done
[ "$(count "$1")" = "$before" ] && echo "all undone"
SH
RECTS=$("$SVGSEND" command 'count rect')
check "ring, star, bars, month and around each draw what they say, each one step for undo" 0 "24 letters set round
a star of 5 points
a chart of 4
January 2027 has 31 days
8 round the middle
$((RECTS + 43))
all undone" -- \
    sh -c "sh \"$WORK/five.sh\" \"$SVGSEND\" \"$SCRIPTS\" | grep -v '^\$'"
check "cycle.rexx draws a circle of arrows, each one's point in the notch of the next, as one group" 0 "a circle of 5 arrows
cycle group 6
shape-11 shape-7 #6d6e71 none
6" -- \
    sh -c "\"$SVGSEND\" run \"$SCRIPTS/cycle.rexx\" && \"$SVGSEND\" do 'ADDRESS VAECTOR' do \"'get cycle id'\" do 'n = RESULT' do \"'get cycle kind'\" do 'k = RESULT' do \"'count path'\" do 'SAY n k RESULT + 1' \
        do \"'at 327.7 63.7'\" do 'a = RESULT' do \"'at 343 65'\" do 'b = RESULT' do \"'get 11 fill'\" do 'f = RESULT' do \"'get 11 stroke'\" do 'SAY a b f RESULT' do \"'undo'\" do \"'count'\" do 'SAY RESULT'"
check "what a script said before an error comes out before the error" 1 "said first
line 1: SVG takes nothing, or 'selection'" -- \
    "$SVGSEND" do "SAY 'said first'" do "x = SVG('everything')"
check "SVG of anything else is refused, and ends the script" 1 "line 1: SVG takes nothing, or 'selection'" -- \
    "$SVGSEND" do "x = SVG('everything')" do "SAY 'not reached'"
check "the selection is a script's to set and read" 0 "2
shape-3
start" -- \
    "$SVGSEND" do "ADDRESS VAECTOR 'select 1 3'" do 'SAY ARRAY_LENGTH(SELECTION())' do 'DO s OVER SELECTION(); SAY s; END'
sleep 0.3
check "the saved file is SVG any viewer shows" 0 "1
1
2" -- \
    sh -c "grep -c '<svg xmlns=\"http://www.w3.org/2000/svg\"' \"$SVGPIC\"; grep -c '<rect id=' \"$SVGPIC\"; grep -c 'data-kind=\"connector\"' \"$SVGPIC\""
kill "$SVG_PID" 2>/dev/null; wait "$SVG_PID" 2>/dev/null
mkdir -p "$DATA/Vaector"; printf 'fetch=yes\n' > "$DATA/Vaector/settings.txt"
"$APP" --port:"$SVGNAME" --auth:vaector --headless "$SVGPIC" > "$WORK/svg2.log" 2>&1 &
SVG_PID=$!
tries=0
while ! grep -q 'listening' "$WORK/svg2.log" 2>/dev/null; do
    tries=$((tries + 1)); [ "$tries" -gt 50 ] && break; sleep 0.1
done
check "opened again, the drawing is what was saved: kinds, labels, connectors still joined" 0 "6 rect Start connector shape-1 shape-2
group" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'count'" do 'n = RESULT' do "'get 1 kind'" do 'k = RESULT' do "'get 1 text'" do 't = RESULT' do "'get 5 kind'" do 'c = RESULT' do "'get 5 from'" do 'f = RESULT' do "'get 5 to'" do 'SAY n k t c f RESULT' do "'get 3 kind'" do 'SAY RESULT'
check "and with it let, a script finds one, places it, and the drawing says where it is from" 0 "lucide:ambulance lucide:siren
ambulance group
1" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'icons ambul'" do 'SAY RESULT' do "'icon ambulance 300 200 48'" do 'i = RESULT' do "'get' i 'kind'" do 'SAY i RESULT' do "'get' i 'inside'" do 'SAY INDEX(RESULT, "https://lucide.dev/icons/ambulance") > 0' do "'undo'"
check "a logo is fetched when it is asked for, and one that is not there is refused" 0 "github
4 there is no icon nobody
4 gone could not be fetched" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" do "'icon simple:github'" do 'SAY RESULT' do "'undo'" do "'icon nobody'" do 'SAY RC ERRORTEXT' do "'icon gone'" do 'SAY RC ERRORTEXT'
kill "$SVG_PID" 2>/dev/null; wait "$SVG_PID" 2>/dev/null
printf '<svg width="100" height="80"><rect x="10" y="10" width="30" height="20" fill="red"/><image href="a.png"/></svg>' > "$WORK/other.svg"
"$APP" --port:"$SVGNAME" --auth:vaector --headless "$WORK/other.svg" > "$WORK/svg3.log" 2>&1 &
SVG_PID=$!
tries=0
while ! grep -q 'listening' "$WORK/svg3.log" 2>/dev/null; do
    tries=$((tries + 1)); [ "$tries" -gt 50 ] && break; sleep 0.1
done
check "any SVG file opens: its shapes become objects, and Vaector says what it left out" 0 "rect 25 20 30 20 red 100 80
vaector: $SHOWN/other.svg: left out: 1 image" -- \
    sh -c "\"$SVGSEND\" do \"ADDRESS VAECTOR\" do \"'get 1'\" do 'g = RESULT' do \"'get 1 fill'\" do 'f = RESULT' do \"'page'\" do 'SAY g f RESULT'; grep 'left out' \"$WORK/svg3.log\""
kill "$SVG_PID" 2>/dev/null; wait "$SVG_PID" 2>/dev/null
# scarlet.rexx: SHAPES() |> ARRAY_FILTER(NEAR_RED) |> ARRAY_MAP(SCARLET), on
# a fresh drawing with clearly red, near-red, orange, blue, unfilled, line
# and text objects. Exactly the near-red fills become #ff2400.
"$APP" --port:"$SVGNAME" --auth:vaector --headless "$WORK/red.txt" > "$WORK/red.log" 2>&1 &
SVG_PID=$!
tries=0
while ! grep -q 'listening' "$WORK/red.log" 2>/dev/null; do
    tries=$((tries + 1)); [ "$tries" -gt 50 ] && break; sleep 0.1
done
check "a drawing to paint: thirteen objects" 0 "13" -- \
    "$SVGSEND" do "ADDRESS VAECTOR" \
        do "'add square 60 60 40'; 'set 1 fill red'" \
        do "'add rect 120 40 60 40'; 'set 2 fill #ef4444'" \
        do "'add circle 240 60 25'; 'set 3 fill crimson'" \
        do "'add ellipse 330 60 30 20'; 'set 4 fill #f00'" \
        do "'add square 420 60 40'; 'set 5 fill #ff0000cc'" \
        do "'add diamond 60 160 40'" \
        do "'add triangle 140 160 40'; 'set 7 fill tomato'" \
        do "'add square 220 160 40'" \
        do "'add rect 280 140 60 40'; 'set 9 fill none'" \
        do "'add line 380 140 460 180'; 'set 10 stroke red'" \
        do "'add text 60 240 Red words'; 'set 11 fill red'" \
        do "'add polygon 200 220 260 220 230 270'; 'set 12 fill darkred'" \
        do "'add rect 300 220 60 40'; 'set 13 fill #ff2400'" \
        do "'count'" do 'SAY RESULT'
check "scarlet.rexx paints the five near-red fills and nothing else" 0 "5 shapes turned scarlet
shape-1 square #ff2400
shape-2 rect #ff2400
shape-3 circle #ff2400
shape-4 ellipse #ff2400
shape-5 square #ff2400
shape-6 diamond #a855f7
shape-7 triangle tomato
shape-8 square #3b82f6
shape-9 rect none
shape-10 line none red
shape-11 text red
shape-12 polygon darkred
shape-13 rect #ff2400" -- \
    sh -c "\"$SVGSEND\" run \"$SCRIPTS/scarlet.rexx\" && \"$SVGSEND\" do 'DO s OVER SHAPES(); IF s.kind = \"line\" THEN SAY s.id s.kind s.fill s.stroke; ELSE SAY s.id s.kind s.fill; END'"
check "get fill agrees, and a second run changes nothing" 0 "#ff2400 tomato
0 shapes turned scarlet" -- \
    sh -c "\"$SVGSEND\" do \"ADDRESS VAECTOR 'get 3 fill'\" do 'a = RESULT' do \"ADDRESS VAECTOR 'get 7 fill'\" do 'SAY a RESULT' && \"$SVGSEND\" run \"$SCRIPTS/scarlet.rexx\""
kill "$SVG_PID" 2>/dev/null; wait "$SVG_PID" 2>/dev/null
printf '<svg width="300" height="200"><defs><linearGradient id="g"><stop offset="0" stop-color="#f00"/></linearGradient></defs><rect id="sky" x="20" y="20" width="200" height="100" fill="url(#g)"/><use href="#sky" x="0" y="60"/></svg>' > "$WORK/kept.svg"
"$APP" --port:"$SVGNAME" --auth:vaector --headless "$WORK/kept.svg" > "$WORK/svg4.log" 2>&1 &
SVG_PID=$!
tries=0
while ! grep -q 'listening' "$WORK/svg4.log" 2>/dev/null; do
    tries=$((tries + 1)); [ "$tries" -gt 50 ] && break; sleep 0.1
done
check "SVG the drawing has no words for is kept whole: a script moves it, reads its markup, and saves it as it came" 0 "svg 120 70 200 100
svg 120 130 200 100
its gradient is with it
vaector: $SHOWN/kept.svg: 2 kept whole, not editable inside
2" -- \
    sh -c "\"$SVGSEND\" do \"ADDRESS VAECTOR\" do \"'get sky'\" do 'SAY RESULT' do \"'get 2'\" do 'SAY RESULT' do \"'get sky markup'\" do \"IF INDEX(RESULT, '<linearGradient') > 0 THEN SAY 'its gradient is with it'\" do \"'nudge sky 10 0'\" do \"'save'\"; grep 'kept whole' \"$WORK/svg4.log\"; sleep 0.3; grep -c 'data-kind=\"svg\"' \"$WORK/kept.svg\""
kill "$SVG_PID" 2>/dev/null; wait "$SVG_PID" 2>/dev/null
printf 'not a drawing\n' > "$WORK/bad.svg"
check "a .svg file that is not SVG is refused, by name" 1 "vaector: $SHOWN/bad.svg is not an SVG file: it has no <svg>" -- \
    "$APP" --port:"$SVGNAME" --auth:vaector --headless "$WORK/bad.svg"
check "a plain text file cannot keep what only SVG holds; Vaector says so and leaves the file" 0 "0
square 80 70 40" -- \
    sh -c "\"$SEND\" do \"ADDRESS VAECTOR 'add rect 10 10 50 30'\" do \"'save'\" do 'SAY RC'; sleep 0.3; head -1 \"$PIC\""
check "and its log names the shape and the way out" 0 "1" -- \
    sh -c "grep -c 'name the file .svg to keep shape-7, a rect' \"$WORK/app.log\""
check "undone, it saves as before" 0 "6" -- \
    sh -c "\"$SEND\" do \"ADDRESS VAECTOR 'undo'\" do \"'save'\" do \"'count'\" do 'SAY RESULT'"

# Without the key: a line in clear, and a controller holding another key.
check "a line in clear is refused, in clear" 0 "REFUSED a frame that does not open with the application's key (malformed)" -- \
    python3 -c "
import socket,sys
s=socket.create_connection(('127.0.0.1',int(sys.argv[1])))
s.sendall(b'{\"op\":\"do\",\"text\":\"SAY 1\"}\n')
print(s.makefile().readline().strip())" "$P"
check "a controller holding another key is refused" 1 "refused: a frame that does not open with the application's key (bad_key)" -- \
    "$REXX" send --port:"$PNAME" --auth:other do 'SAY 1'
check "rexx send: the port by its number reaches the same drawing" 0 "x is 42" -- \
    "$REXX" send --port:"$P" --auth:vaector do 'x = 6 * 7' do "SAY 'x is' x"
check "rexx send: a script given alone runs there" 0 "1 squares, 1 circles, 4 triangles" -- \
    "$SEND" "$SCRIPTS/report.rexx"

# Two controllers connected at once: the first stays connected, idle, while
# the second comes and goes; each has its own variables, both see the drawing.
"$SEND" do "mine = 'first'" command 'clear' wait 1500 do "ADDRESS VAECTOR 'count'" do "SAY mine RESULT" > "$WORK/first.out" 2>&1 &
FIRST_PID=$!
sleep 0.5
check "a second controller is served while the first stays connected" 0 "MINE
shape-1
shape-2" -- \
    "$SEND" do 'SAY mine' command 'add square 10 10 10' command 'add square 20 20 10'
wait "$FIRST_PID"
check "the first kept its variables and sees what the second did" 0 "
first 2" -- \
    cat "$WORK/first.out"

# rexx: runs Rexx here, on RexxAE. Its script names Vaector at its port with
# a key reference; each quoted line is then a command to Vaector, and ASK and
# RUN_AT run Rexx there, on one connection.
AT_VAECTOR="ADDRESS \"port:$PNAME\" AUTH \"vaector\" AS VAECTOR"
check "rexx: a command to Vaector; Vaector's RC and RESULT come back here" 0 "0 shape-3
4 no shape-99" -- \
    "$REXX" do "$AT_VAECTOR" do "'add circle 300 200 40'" do "SAY RC RESULT" do "'get 99'" do "SAY RC ERRORTEXT"
check "rexx: ASK brings a value worked out there, typed, for arithmetic here" 0 "4" -- \
    "$REXX" do "$AT_VAECTOR" do "SAY ARRAY_LENGTH(ASK('vaector', 'SHAPES()')) + 1"
check "rexx: RUN_AT sends a whole program; what it said and its exit code come back" 0 "said: hello
said: shape-4
exit 5" -- \
    "$REXX" do "$AT_VAECTOR" do "LET a = RUN_AT('vaector', ['SAY ''hello''', 'ADDRESS VAECTOR ''add square 50 50 20''', 'SAY RESULT', 'EXIT 5'])" do "DO l OVER a.said; SAY 'said:' l; END" do "SAY 'exit' a.exit"
printf '%s\n%s\n%s\n' "$AT_VAECTOR" "'count'" "SAY RESULT 'shapes there'" > "$WORK/count.rexx"
check "rexx: a script given alone runs here, from stdin too" 0 "4 shapes there
4 shapes there" -- \
    sh -c "\"$REXX\" \"$WORK/count.rexx\" && \"$REXX\" - < \"$WORK/count.rexx\""
check "rexx: PORT_FOR gives the number Vaector is listening on" 0 "$P" -- \
    "$REXX" do "SAY PORT_FOR('$PNAME')"
check "rexx: the port as a number reaches the same drawing" 0 "4" -- \
    "$REXX" do "ADDRESS \"port:$P\" AUTH \"vaector\" AS VAECTOR" do "'count'" do 'SAY RESULT'
check "rexx repl: lines typed here keep their variables here; each command's RC and RESULT come back" 0 "0 4
5" -- \
    sh -c "printf '%s\\n' '$AT_VAECTOR' \"ADDRESS VAECTOR 'count'\" 'SAY RC RESULT' 'n = RESULT + 1' '= n' | \"$REXX\" repl"
check "rexx repl: after do steps, in their session" 0 "4 shapes there" -- \
    sh -c "printf '%s\\n' \"ADDRESS VAECTOR 'count'\" \"SAY RESULT what\" | \"$REXX\" do '$AT_VAECTOR' do \"what = 'shapes there'\" repl"
check "rexx: another key is refused by Vaector" 0 "2 refused: a frame that does not open with the application's key (bad_key)" -- \
    "$REXX" do "ADDRESS \"port:$PNAME\" AUTH \"other\" AS VAECTOR" do "'count'" do 'SAY RC ERRORTEXT'
check "rexx: a port without AUTH, a key not set, a bad reference and a bad port are RC 2" 0 "2 a port needs AUTH and a key reference: ADDRESS \"port:$PNAME\" AUTH \"ref\" AS S
2 no key for 'nokey': NOKEY_KEY is not set
2 'two words' is not a key reference (a letter, then letters, digits and '_')
2 port 70000 is not between 1 and 65535" -- \
    "$REXX" do "ADDRESS \"port:$PNAME\" AS S" do "'x'" do 'SAY RC ERRORTEXT' \
        do 'ADDRESS "port:1" AUTH "nokey" AS S' do "'x'" do 'SAY RC ERRORTEXT' \
        do 'ADDRESS "port:1" AUTH "two words" AS S' do "'x'" do 'SAY RC ERRORTEXT' \
        do 'ADDRESS "port:70000" AUTH "vaector" AS S' do "'x'" do 'SAY RC ERRORTEXT'
check "rexx: a name the script never gave is refused, with how to give it" 0 "13 no environment named 'shop' here; name one with ADDRESS \"port:name\" AUTH \"ref\" AS SHOP" -- \
    "$REXX" do "ADDRESS SHOP 'count'" do 'SAY RC ERRORTEXT'
check "rexx: an application is not found by its name; the script carries on" 0 "2 'Vaector' is not a port: name an application at its port, ADDRESS \"port:name\" AUTH \"ref\" AS E (a sae application: AUTH \"courier:<its name>\")" -- \
    "$REXX" do 'ADDRESS "Vaector" AS E' do "'x'" do 'SAY RC ERRORTEXT'
check "rexx: a courier key from a path is refused" 0 "2 '../Vaector' is not an application name" -- \
    "$REXX" do 'ADDRESS "port:vaector" AUTH "courier:../Vaector" AS E' do "'x'" do 'SAY RC ERRORTEXT'
check "rexx: a key from a courier file that is not there" 0 "2 no courier file at $NO_COURIER: is Spraedsheet running with --control-bus?" -- \
    "$REXX" do 'ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS A' do "'x'" do 'SAY RC ERRORTEXT'
check "rexx: a URL is refused" 0 "2 this host reaches applications at a port, not by URL" -- \
    "$REXX" do 'ADDRESS "http://127.0.0.1:2410/api/x" AS U' do "'x'" do 'SAY RC ERRORTEXT'

# Stopped: nothing listens at the port any more.
kill "$APP_PID"; wait "$APP_PID" 2>/dev/null
check "stopped, a controller is told nothing is listening" 0 "nothing listening on 127.0.0.1:$P" -- \
    sh -c "\"$SEND\" do 'SAY 1' 2>&1 | cut -d' ' -f1-4"

# Something else takes the port while Vaector is not running. It cannot read
# the controller's frame, and its answer does not open with the key, so the
# controller is told so rather than fooled.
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
    "$REXX" do "ADDRESS \"port:$PNAME\" AUTH \"vaector\" AS VAECTOR" do "'add square 1 1 10 secret plans'" do 'SAY RC ERRORTEXT'
wait "$SQUAT_PID" 2>/dev/null
check "and the squatter saw no Rexx in clear" 0 "in clear: no" -- cat "$WORK/squat.saw"

if [ "$fails" -ne 0 ]; then echo "$fails failed"; exit 1; fi
echo "all passed: separate processes, Vaector at a port, rexx and rexx send"
