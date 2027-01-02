#!/bin/sh
# Vaector's window, driven as a person would: the icon strip, the menus and
# the canvases clicked and dragged through aether-ui's test driver, then
# the saved SVG read back. On Linux the window is on a virtual display
# (xvfb-run); on macOS and Windows it shows on the desktop while the checks
# run. Needs Vaector built with the driver (`make vaector-window-test` does that)
# and python3.
#   tools/test_vaector_window.sh build/vaector/vaector
# Exits 3 when it cannot run here, non-zero if any check differs. All seven
# starts run whatever the ones before did, and the last line is the total.
# VAECTOR_SHOTS=FOLDER keeps screenshots there, for looking at how it paints.
set -u
APP_ARG="${1:-build/vaector/vaector}"
APP="$(cd "$(dirname "$APP_ARG")" && pwd)/$(basename "$APP_ARG")"
[ -x "$APP" ] || { echo "run 'make vaector-window-test'"; exit 2; }
# Started by its name alone, as from PATH, so that it finds what is beside it
# by where it is and not by what it was called.
PATH="$(dirname "$APP"):$PATH"
# Linux needs a virtual display; macOS and Windows have a real one, where the
# window shows on the desktop while the checks run. (Over ssh to Windows the
# window lands in session 0 and never paints: start this in the logged-on
# user's session there.)
if command -v xvfb-run >/dev/null 2>&1; then
    on_display() { xvfb-run -a -s "-screen 0 1280x900x24" "$@"; }
else
    case "$(uname -s)" in
        # exec, so that $! is Vaector itself and the kill below reaches it: MSYS2
        # has no pkill, and a Vaector left running would answer the next start's
        # checks at the same port.
        Darwin|MINGW*|MSYS*) on_display() { exec "$@"; } ;;
        *) echo "skipped: no xvfb-run here"; exit 3 ;;
    esac
fi
command -v python3 >/dev/null 2>&1 || { echo "skipped: no python3 here"; exit 3; }

WORK="$(mktemp -d)"
HOME="$WORK"
export HOME
VAECTOR_KEY="a-key-for-the-window-test-$$"
export VAECTOR_KEY
PORT="${AETHER_UI_DRIVER_PORT:-9222}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
case "$(uname -s)" in
    Darwin) SETTINGS="$HOME/Library/Application Support/Vaector/settings.txt" ;;
    # Windows keeps application data under %APPDATA%, not HOME: point it at
    # the scratch folder too, so a setting does not leak into the next run
    # or into the person's own Vaector.
    MINGW*|MSYS*) APPDATA="$(cygpath -w "$WORK")\\AppData"; export APPDATA
        SETTINGS="$WORK/AppData/Vaector/settings.txt" ;;
    *) SETTINGS="$HOME/.local/share/Vaector/settings.txt" ;;
esac
export AETHER_UI_TEST_PORT="$PORT"
# The sites icons come from, stood in for.
ICONS_LOG="$WORK/icons.log"; : > "$ICONS_LOG"; export ICONS_LOG
python3 "$HERE/tools/icons_stand_in.py" "$ICONS_LOG" > "$WORK/icons.port" & ICONS_PID=$!
while [ ! -s "$WORK/icons.port" ]; do sleep 0.1; done
VAECTOR_ICONS_AT="http://127.0.0.1:$(cat "$WORK/icons.port")"; export VAECTOR_ICONS_AT
APP_PID=""
# xvfb-run is what $! names; Vaector is its child, found by this run's port name.
stop() { pkill -f "port:rexxae-window-test-$$" 2>/dev/null; [ -n "$APP_PID" ] && kill "$APP_PID" 2>/dev/null; [ -n "$APP_PID" ] && wait "$APP_PID" 2>/dev/null; }
trap 'stop; kill "$ICONS_PID" 2>/dev/null; rm -rf "$WORK"' EXIT
start() { on_display "$(basename "$APP")" --port:"rexxae-window-test-$$" --auth:vaector "$1" > "$WORK/app.log" 2>&1 & APP_PID=$!; }

# What each part below uses to drive the window. A command (menus.ae names
# them) is done as a person would: by its cell on the icon strip, or by
# its button in the rectangle its menu's button opens. What is painted on
# the strip, in the Objects table and among the icons is found by its name,
# as Vaector says it (names.ae), and then pressed where it says it is: so the
# press is a real one, and a thing said to be where it is not fails here.
cat > "$WORK/drive.py" <<'PY'
import json, os, re, sys, time, urllib.error, urllib.parse, urllib.request
base = "http://127.0.0.1:%s" % os.environ["AETHER_UI_TEST_PORT"]
STRIP, MAIN, TREE = 1, 2, 3     # the three canvases, in the order they are made

def get(path):
    return urllib.request.urlopen(base + path, timeout=10).read()

def post(path):
    req = urllib.request.Request(base + path, method="POST", data=b"")
    return urllib.request.urlopen(req, timeout=10).read().decode()

def up():
    for _ in range(100):
        try:
            get("/widgets"); return
        except Exception:
            time.sleep(0.1)
    print("  FAIL  Vaector's window did not come up"); sys.exit(1)

def widgets():
    return json.loads(get("/widgets"))

def buttons():
    return [w["text"] for w in widgets() if w["type"] == "button" and w["shown"]]

def press(label):
    # The button a person could press: one that shows.
    for w in widgets():
        if w["type"] == "button" and w["text"] == label and w["shown"]:
            return post("/widget/%d/click" % w["id"])
    raise SystemExit("FAIL: no button %r" % label)

_toolkit = []
def toolkit():
    # gtk4, appkit, win32, ... as the driver names the backend.
    if not _toolkit:
        _toolkit.append(json.loads(get("/system")).get("toolkit", ""))
    return _toolkit[0]

def popups_style_shows():
    # The popups style: the labels, and no bar.
    return (menus_shown(), bar_shown()) == ("popups", 0)

def popped():
    # The menu a label's press popped, as the driver records it (GET
    # /popup). AppKit and Win32 do not show it to a driven click; GTK does,
    # its popups not being ones that wait.
    return json.loads(get("/popup"))

def choose(menu, label):
    # A command from a menu, however the menus are: a button that opens a
    # rectangle of buttons, a label that pops a menu up (the driver records
    # it and picks from it), or the bar's own item.
    how = menus_shown()
    if how == "buttons":
        press(menu)
        return press(label)
    if how == "popups":
        press(menu)
        handle = popped()["menu"]
    else:
        handle = [m for m in json.loads(get("/menus")) if label in m["items"]][0]["handle"]
    return post("/menu/%d/activate?label=%s" % (handle, urllib.parse.quote(label, safe="")))

def until(so, seconds=3.0):
    # Wait for the window to be `so`. A toolkit lays out when it next gets a
    # turn (AppKit's is after the driver's next read), so a size just asked
    # for is waited for before anything reads or presses by it. If it never
    # comes the check that follows says so.
    end = time.time() + seconds
    while not so() and time.time() < end:
        time.sleep(0.05)

def inside():
    # Whether the bottom of the window is all there: Copy whole, above the
    # status line, and that within the window.
    ws = widgets()
    root = [w for w in ws if w["id"] == 1][0]
    copy = [w for w in ws if w["type"] == "button" and w["text"] == "Copy"][0]
    line = [w for w in ws if w["type"] == "text" and "shapes" in w["text"]][-1]
    fits = copy["h"] > 0 and copy["y"] + copy["h"] <= line["y"] and line["y"] + line["h"] <= root["y"] + root["h"]
    return fits, {k: (w["y"], w["h"]) for k, w in (("window", root), ("Copy", copy), ("status", line))}

def titled():
    # Whose properties the overlay shows.
    return [w["text"] for w in widgets() if w["text"].startswith("Properties of ")]

def canvas_box(n):
    return [w for w in widgets() if w["type"] == "canvas" and w["canvas"] == n][0]

def scaled(n, wide, high, x, y):
    # A point of a canvas's own units as the pixel the driver takes.
    box = canvas_box(n)
    k = min(box["w"] / wide, box["h"] / high)
    return ((box["w"] - wide * k) / 2 + x * k, (box["h"] - high * k) / 2 + y * k)

def gesture(n, x, y, dx=0.0, dy=0.0, mods=0):
    # A press at pixel (x, y) of canvas n, a drag by (dx, dy) and a release:
    # the drag gesture a mouse button and a finger both make, which is what
    # Vaector's canvases hear. With no drag it is a click, or a tap.
    extra = "&mods=%d" % mods if mods else ""
    return post("/widget/%d/drag?x=%s&y=%s&dx=%s&dy=%s%s" % (canvas_box(n)["id"], x, y, dx, dy, extra))

def at(x, y):        # a point of the 640 by 420 page, on the main canvas
    return scaled(MAIN, 640.0, 420.0, x, y)

def click(x, y, mods=0):
    px, py = at(x, y)
    gesture(MAIN, px, py, mods=mods)

def drag(x0, y0, x1, y1):
    a, b = at(x0, y0), at(x1, y1)
    gesture(MAIN, a[0], a[1], b[0] - a[0], b[1] - a[1])

source = open(os.path.join(os.environ["VAECTOR_SRC"], "menus.ae")).read()
MENUS = dict(re.findall(r'if menu == "(\w+)" \{\s*return "([^"]+)"', source))

def painted(n):
    # What Vaector says is painted on canvas n, in order.
    return json.loads(get("/canvas/%d/semantics" % n))["entries"]

def entry(n, id):
    return ([e for e in painted(n) if e["id"] == id] or [None])[0]

def place(n, id):
    # The middle of a thing painted on canvas n, in the pixels the driver takes.
    e = entry(n, id)
    if e is None:
        raise SystemExit("FAIL: nothing called %r on canvas %d" % (id, n))
    x, y, w, h = e["bounds"]
    return x + w / 2, y + h / 2

def ask(n, id, action="press", value="", via=""):
    # Ask it of the thing itself, with no press: what the driver answers.
    # With via="system", as a screen reader would have it done.
    try:
        post("/canvas/%d/semantics/action?id=%s&do=%s&value=%s%s" % (n, urllib.parse.quote(id, safe=""), action, urllib.parse.quote(value, safe=""), "&via=" + via if via else ""))
        return 200
    except urllib.error.HTTPError as e:
        return e.code

def do(cmd, label=None):
    """Carry a command out: by its cell on the strip, or its menu's button."""
    if entry(STRIP, cmd):
        return gesture(STRIP, *place(STRIP, cmd))
    for menu, items in MENUS.items():
        if cmd in items.split():
            return choose(menu, label)
    raise SystemExit("FAIL: no command %r" % cmd)

def wrongs(n):
    # What is wrong with what is said: a name missing, an id used twice.
    return json.loads(get("/canvas/%d/semantics" % n))["errors"]

def rows():
    # The Objects table's rows, top to bottom, by their objects' ids.
    return [e["id"] for e in painted(TREE) if e["role"] == "row"]

def tree_at(id, part=0.5):
    # A row's first column, where a press takes hold of the object, `part` of
    # the way down; or, of a cell ("sun/locked"), its middle.
    x, y = place(TREE, id)
    high = entry(TREE, id)["bounds"][3]
    return (x if "/" in id else 100.0, y + (part - 0.5) * high)

def tree_tap(id, mods=0):
    return gesture(TREE, *tree_at(id), mods=mods)

def tree_drop(id, onto, part):
    # Drag a row from its middle onto `part` of the way down another.
    a, b = tree_at(id), tree_at(onto, part)
    return gesture(TREE, a[0], a[1], b[0] - a[0], b[1] - a[1])

def menus_shown():
    # How the menus show in the window: "buttons" or "popups" by which of
    # the two rows of File, Edit, Arrange and View is not hidden (its own
    # visibility, which a window that is never mapped still reports; the
    # buttons' row is made first), "" when neither is.
    ws = widgets()
    rows = [w["parent"] for w in ws if w["type"] == "button" and w["text"] == "File" and w["parent"] != 0][:2]
    seen = [[w for w in ws if w["id"] == row][0]["visible"] for row in rows]
    if seen == [True, False]: return "buttons"
    if seen == [False, True]: return "popups"
    return "" if seen == [False, False] else "both"

def bar_shown():
    # The menu bar the window shows now, as the toolkit has it: 0 for none.
    return json.loads(get("/menubar?window=1"))["bar"]

def status():
    return [w["text"] for w in widgets() if w["type"] == "text" and " shapes" in w["text"]][0]

def field(label):
    # The properties overlay's field for a row, by its whole name, which is
    # what a screen reader has; beside it is a shorter one.
    return ([w for w in widgets() if w["type"] == "textfield" and w.get("a11y_name") == label] or [None])[0]

def type_in(label, value):
    f = field(label)
    if f is None:
        raise SystemExit("FAIL: no field %r" % label)
    post("/widget/%d/set_text?v=%s" % (f["id"], urllib.parse.quote(value, safe="")))
    post("/widget/%d/submit" % f["id"])

def ids(svg):
    return re.findall(r'<\w+ id="([\w.-]+)" data-kind="(\w+)"', svg)

fails = 0
def check(name, got, want, seen=None):
    # `seen` is what was measured, said when the check fails: a size where
    # the check itself only asks whether it grew.
    global fails, passed
    if got == want:
        passed += 1
        print("  ok    " + name)
    else:
        fails += 1
        print("  FAIL  %s\n        wanted: %r\n        got:    %r" % (name, want, got))
        if seen is not None:
            print("        seen:   %r" % (seen,))

def shot(name):
    # With VAECTOR_SHOTS=FOLDER, the window as it is now is kept there as a
    # PNG, for a person to look at: how it paints is not something a check
    # of widgets and files can tell.
    folder = os.environ.get("VAECTOR_SHOTS")
    if not folder:
        return
    os.makedirs(folder, exist_ok=True)
    n = len([f for f in os.listdir(folder) if f.endswith(".png")]) + 1
    try:
        open(os.path.join(folder, "%02d-%s.png" % (n, name)), "wb").write(get("/screenshot"))
    except Exception as e:
        print("  note  no screenshot %s: %s" % (name, e))

def tally(finished):
    # One line a start: checks passed, checks failed, and whether it ran to
    # its end. The script adds them up, so a failure in one start does not
    # hide the starts after it.
    with open(os.environ["VAECTOR_TALLY"], "a") as f:
        f.write("%d %d %d\n" % (passed, fails, finished))

def done():
    global finished
    finished = 1

import atexit
passed = 0
finished = 0
atexit.register(lambda: tally(finished))
PY
export VAECTOR_SRC="$HERE/examples/vaector"
export VAECTOR_TALLY="$WORK/tally"
: > "$VAECTOR_TALLY"
export VAECTOR_SETTINGS="$SETTINGS"
export PYTHONPATH="$WORK"

start "$WORK/pic.svg"
python3 - "$WORK/pic.svg" "$SETTINGS" <<'PY'
import os, re, sys
from drive import *
saved, settings = sys.argv[1], sys.argv[2]
up()
shot("start-1")

def file():
    do("save", "Save")
    return open(saved).read()

check("as it starts, the menus are popup menus: labels that pop their menus up", popups_style_shows(), True,
      seen=(toolkit(), menus_shown(), bar_shown(), [b for b in buttons() if b in MENUS]))
press("Arrange")
up_now = popped()
menu = [m for m in json.loads(get("/menus")) if m["handle"] == up_now["menu"]][0]
check("the menu a label pops up is under it, with its commands and separators", (menu["items"][0], len(menu["items"]), len(menu["separators"]), up_now.get("y")), ("Bring to front", 22, 6, 30))
view_menu = [m for m in json.loads(get("/menus")) if m["items"][0] == "Properties"][-1]
check("a setting that is on has its check mark there too", sorted(view_menu.get("checked", [])), ["Line up with other objects", "Show numbers"])

# The settings overlay: a switch a setting, and the menus' three styles.
do("settings", "Settings...")
def switch(label):
    return [w for w in widgets() if w["type"] == "toggle" and w["text"] == label][0]
check("Settings opens an overlay with a switch for each setting and the three styles",
      ([w["text"] for w in widgets() if w["type"] == "toggle" and w["shown"]], [b for b in buttons() if "Menu bar" in b or "Popup menus" in b or "Buttons" in b]),
      (["Line up with other objects", "Show a grid, and keep to it", "Draw shapes from their centre", "Keep proportions when sizing", "Show numbers", "Bigger targets, for touch", "Scripts may fetch icons"], ["Menu bar", "\u25cf Popup menus", "Buttons"]))
post("/widget/%d/toggle" % switch("Draw shapes from their centre")["id"])
check("a switch turns its setting over and keeps it", "centred=yes" in open(settings).read(), True)
do("set:centred", "Draw shapes from their centre")
check("and follows the setting when the menu changes it", ("centred=no" in open(settings).read(), switch("Draw shapes from their centre").get("value", switch("Draw shapes from their centre").get("active"))), (True, 0), seen=switch("Draw shapes from their centre"))
press("Buttons")
check("the Buttons style: each menu is a push button, at once, and it is kept",
      (menus_shown(), "The menus are buttons." in status(), "popups=no" in open(settings).read(), "\u25cf Buttons" in buttons()), ("buttons", True, True, True))
press("Arrange")
check("which opens its commands as a rectangle of buttons", ("Bring to front" in buttons(), "Spread down" in buttons()), (True, True))
press("Arrange")
check("and pressed again, closes it", "Bring to front" in buttons(), False)
do("properties"); do("properties")
press("Menu bar")
check("the Menu bar style, at once", (menus_shown(), bar_shown() != 0, "menu-bar=yes" in open(settings).read()), ("", True, True))
press("Popup menus")
check("and back to popup menus", (popups_style_shows(), "The menus are popup menus." in status(), "menu-bar=no" in open(settings).read(), "popups=yes" in open(settings).read()), (True, True, True, True),
      seen=(toolkit(), menus_shown(), bar_shown(), status()))
shot("settings-open")
press("Close settings")
check("closed, the overlay is gone", "Close settings" in buttons(), False)

do("tool:square"); click(100, 100)
do("tool:circle"); click(300, 100)
svg = file()
check("a cell of the icon strip chooses a tool, and a click places that shape", [kind for _, kind in ids(svg)], ["square", "circle"])
check("the status line counts them and says what is selected", ("2 shapes." in status(), "1 selected" in status(), "Tool: circle" in status()), (True, True, True))

strip = canvas_box(STRIP)["id"]
px, py = place(STRIP, "tool:square")
post("/widget/%d/hover" % strip); post("/canvas/%d/move?x=%s&y=%s" % (STRIP, px, py))
named = "[" in status()
post("/widget/0/hover")
check("the status line names the cell the pointer is over, and stops when it leaves the strip", (named, "[" in status()), (True, False), seen=status())

do("tool:rect"); drag(400, 250, 520, 310)
svg = file()
check("a drag draws a rect from corner to corner", 'data-kind="rect" x="400" y="250" width="120" height="60"' in svg, True)

do("set:centred", "Draw shapes from their centre")
drag(500, 100, 540, 120)
svg = file()
check("with the setting, a drag draws it from its centre", 'data-kind="rect" x="460" y="80" width="80" height="40"' in svg, True)
check("and the setting is kept", "centred=yes" in open(settings).read(), True)
do("set:centred", "Draw shapes from their centre")
check("until it is turned off again", ("centred=no" in open(settings).read(), "corner to corner" in status()), (True, True))
do("undo")

# A corner dragged with no shift: each way by itself, or with the strip's button
# for it on, both alike.
def rect3(): return re.search(r'id="shape-3"[^>]* width="([^"]*)" height="([^"]*)"', file()).groups()
do("tool:select"); click(460, 280); do("set:snap", "Line up with other objects")
drag(520, 310, 580, 320); loose = rect3(); do("undo")
do("set:even"); lit_even = entry(STRIP, "set:even")["states"]["checked"]
drag(520, 310, 580, 320); alike = rect3(); do("undo"); do("set:even"); do("set:snap", "Line up with other objects")
check("a corner sizes each way by itself, or with Keep proportions on, both alike", (loose, lit_even, alike), (("180", "70"), True, ("180", "90")))
click(600, 400)

do("tool:select"); drag(100, 100, 150, 200)
svg = file()
check("a drag with the select tool moves what is pressed", '<rect id="shape-1" data-kind="square" x="120" y="170"' in svg, True)

click(300, 100)
click(150, 200, mods=1)
check("a click with shift held adds to the selection", "2 selected" in status(), True)
click(300, 100, mods=1)
check("and on a selected object, takes it out", "1 selected" in status(), True)
do("fill:#ef4444")
check("so a colour cell paints only what is left selected", ('data-kind="square" x="120" y="170" width="60" height="60" fill="#ef4444"' in file(), 'data-kind="circle" cx="300" cy="100" rx="30" ry="30" fill="#f07333"' in file()), (True, True))
do("undo")

do("tool:connect"); drag(150, 200, 300, 100)
svg = file()
check("a drag with the connect tool joins two shapes", 'data-kind="connector" data-from="shape-1" data-to="shape-2"' in svg, True)
do("tool:select"); drag(300, 100, 300, 300)
svg2 = file()
m1 = re.search(r'data-route="straight" d="([^"]+)"', svg).group(1)
m2 = re.search(r'data-route="straight" d="([^"]+)"', svg2).group(1)
check("the connector follows a shape that is moved", m1 != m2, True)

# Line endings: the connector is selected through the Objects table, whose
# first row is the front-most object.
tree_tap(rows()[0])
check("a click on a row of the Objects table selects its object", "1 selected" in status(), True)
do("arrow:both")
check("<--> puts a head at both ends", 'data-arrow="both"' in file(), True)
do("arrow:start")
check("<-- at the start only", 'data-arrow="start"' in file(), True)
do("arrow:none")
check("a plain line has none", 'data-arrow="none"' in file(), True)
do("arrow:end")
check("--> at the end only", 'data-arrow="end"' in file(), True)
do("properties"); type_in("Their mark", "open")
check("its mark is another when the properties say so", 'data-head="open"' in file(), True)
type_in("Their mark", "triangle"); do("properties")
do("dash:dashed")
shot("dashed")
check("the dashed cell dashes its stroke", 'stroke-dasharray="8 5"' in file(), True)
do("dash:solid")
check("and the solid cell takes the dashes away", "stroke-dasharray" in file(), False)
do("route:elbow")
check("and the elbow cell turns the connector square", 'data-route="elbow"' in file(), True)
do("route:straight")
as_was = file()
do("layout:down", "Lay out as a tree")
laid = file()
shot("laid-out")
check("Lay out as a tree moves what is joined", laid != as_was, True)
do("undo")
check("and one undo puts it all back", file() == as_was, True)

click(300, 300)
do("fill:#ef4444")
check("a colour cell paints the selection", '<ellipse id="shape-2" data-kind="circle" cx="300" cy="300" rx="30" ry="30" fill="#ef4444"' in file(), True)
do("undo")
check("undo takes the colour back", 'cx="300" cy="300" rx="30" ry="30" fill="#f07333"' in file(), True)
do("redo")
check("redo paints it again", 'fill="#ef4444"' in file(), True)
do("target:stroke"); do("fill:#2ea666")
check("set to the stroke, a colour cell paints that", 'fill="#ef4444" stroke="#2ea666"' in file(), True)
do("target:fill")

do("back")
check("back sends the selection behind everything", ids(file())[0][0], "shape-2")
do("front")
check("front brings it before everything", ids(file())[-1][0], "shape-2")

# A long press, or a right click, on an object: it is selected and its
# properties shown. And the touch setting makes the targets bigger.
do("tool:select"); click(600, 400)
px, py = at(300, 300)
post("/widget/%d/secondary_click?x=%s&y=%s" % (canvas_box(MAIN)["id"], px, py))
check("a long press or right click on an object selects it and shows its properties",
      ("1 selected" in status(), field("Centre X") is not None, "Close properties" in buttons()), (True, True, True))
do("properties")
# On Win32 the driver can send the real message a mouse does, which is the
# path a driven click does not take.
if json.loads(get("/system")).get("toolkit") == "win32":
    do("tool:select"); click(600, 400)
    post("/canvas/%d/rightclick?real=1&x=%s&y=%s" % (MAIN, px, py))
    time.sleep(0.3)
    check("a real right click, as Windows sends one, selects the object and shows its properties",
          ("1 selected" in status(), field("Centre X") is not None), (True, True))
    do("properties")
wide = canvas_box(STRIP)["w"]
was = (canvas_box(TREE)["w"], canvas_box(MAIN)["w"], [(w["w"], w["h"]) for w in widgets() if w["id"] == 1][0])
do("set:touch", "Bigger targets, for touch")
until(lambda: canvas_box(STRIP)["w"] > wide * 1.2 and canvas_box(STRIP)["h"] > 60 * 1.2 and inside()[0])
check("the touch setting makes the icon strip bigger, and is kept",
      (canvas_box(STRIP)["w"] > wide * 1.2, canvas_box(STRIP)["h"] > 60 * 1.2, "touch=yes" in open(settings).read()), (True, True, True),
      seen={"strip": (canvas_box(STRIP)["w"], canvas_box(STRIP)["h"]), "strip was": (wide, 60)})
check("the Objects table and the canvas keep their width, and the window its size",
      (canvas_box(TREE)["w"], canvas_box(MAIN)["w"], [(w["w"], w["h"]) for w in widgets() if w["id"] == 1][0]), was,
      seen=inside()[1])
check("with Copy and the status line still whole in it", inside()[0], True, seen=inside()[1])
px, py = tree_at(rows()[1], 0.9)    # near the foot of the second row, 25 high; of the third at 20
gesture(TREE, px, py); do("properties"); by_finger = titled(); do("properties")
do("properties")
card = [w for w in widgets() if w["type"] == "button" and w["text"] == "Close properties"][0]
tab = canvas_box(TREE); bar = canvas_box(STRIP)
check("the properties overlay is on the canvas: clear of the icon strip and of the Objects table",
      (card["x"] + card["w"] <= tab["x"], card["y"] >= bar["y"] + bar["h"]), (True, True),
      seen={"its button": (card["x"], card["y"], card["w"], card["h"]), "table": tab["x"], "strip": (bar["y"], bar["h"])})
shot("touch-properties"); do("properties")
shot("touch-on")
do("tool:diamond")
check("and its cells are still where a press lands", "Tool: diamond" in status(), True)
do("set:touch", "Bigger targets, for touch")
until(lambda: canvas_box(STRIP)["w"] == wide)
do("tool:select")
check("turned off, they are their mouse size again", canvas_box(STRIP)["w"] == wide, True, seen=(canvas_box(STRIP)["w"], wide))
time.sleep(0.6)
gesture(TREE, px, py); do("properties"); third = titled(); time.sleep(0.6)
tree_tap(rows()[1]); second = titled(); do("properties")
check("set for touch the table's rows were a quarter taller, and pressed where they were painted",
      (by_finger == second, len(second), by_finger == third), (True, 1, False), seen=(by_finger, second, third))
click(300, 300)

# The properties overlay.
do("properties")
check("the properties overlay shows the selected object's rows, editable ones in fields",
      (field("Id") is not None, field("Centre X") is not None, field("Kind") is None, "Close properties" in buttons()), (True, True, True, True))
type_in("Id", "sun")
check("a name typed there is the object's id in the file", '<ellipse id="sun" data-kind="circle"' in file(), True)
type_in("Centre X", "500")
type_in("Label", "Sol")
svg = file()
check("and its position and label are changed the same way", ('id="sun" data-kind="circle" cx="500" cy="300"' in svg, 'data-label="Sol"' in svg, '<text data-part-of="sun"' in svg), (True, True, True))
check("the connector that joins it is written by that name", 'data-to="sun"' in svg, True)
type_in("Centre X", "9000")
check("a value the drawing refuses is said, and nothing changes", ("the centre must be on the canvas" in status(), 'cx="500"' in file()), (True, True))
click(150, 200)
check("select another object and the overlay shows that one", (field("Corner radius") is not None, "shape-1" in " ".join(w["text"] for w in widgets() if w["type"] == "text")), (True, True))
# What is typed and not entered is kept when the overlay closes, or the
# selection moves on: a touch keyboard may have no Return.
f = field("Corner radius")
post("/widget/%d/set_text?v=7" % f["id"])
check("typing alone changes nothing yet", ' rx="7"' in file(), False)
do("properties")
check("closing the overlay keeps what was typed", ' rx="7"' in file(), True)
do("properties")
f = field("Corner radius")
post("/widget/%d/set_text?v=9" % f["id"])
click(600, 400)
check("and so does selecting something else", ' rx="9"' in file(), True)
click(150, 200)
f = field("Centre X")
post("/widget/%d/set_text?v=9000" % f["id"])
do("properties")
check("typed text the drawing refuses is said, and changes nothing", ("the centre must be on the canvas" in status(), ' rx="9"' in file()), (True, True))
do("properties")
type_in("Corner radius", "0")
shot("properties-open")
check("the rows are in sections, named", [w["text"] for w in widgets() if w["type"] == "text" and w["text"] in ("Place", "Fill", "Line", "Words")], ["Place", "Fill", "Line", "Words"])
weighed = field("Line weight")["text"]
press("+"); press("+"); press("\u2212")
check("a line's weight has less and more beside it, at any time", (weighed, field("Line weight")["text"], 'stroke-width="2"' in file()), ("1.5", "2", True))
do("undo"); do("undo"); do("undo")
type_in("Fades to", "white 0")
shot("gradient")
check("a gradient is made there: the fill fades to a second colour", ('data-gradient="white 0"' in file(), "linearGradient" in file()), (True, True))
type_in("Fades to", "none")
check("and taken away again", "linearGradient" in file(), False)
# The buttons beside the field being edited.
def edit(label):
    post("/widget/%d/focus" % field(label)["id"]); time.sleep(0.2)
def aid():       # the overlay's own buttons left out
    return [b for b in buttons() if b in ("-10", "-1", "+1", "+10", "Done", "Solid", "Dashed", "Dotted", "None")]
edit("Width")
check("editing a number brings less and more up beside it", aid(), ["-10", "-1", "+1", "+10", "Done"])
was = float(field("Width")["text"])
at_first = field("Width")["id"]
press("+10"); press("+10"); press("-1")
check("each press is taken at once, and they stay for the next",
      (float(field("Width")["text"]) - was, field("Width")["id"] == at_first, len(aid()), 'width="%g"' % (was + 19) in file()), (19, True, 5, True))
post("/widget/%d/set_text?v=50" % at_first); press("+1")
check("a press goes on from what is typed there", (field("Width")["text"], 'width="51"' in file()), ("51", True))
shot("aid-number")
press("Done")
check("Done puts them away", aid(), [])
edit("Dashes")
check("a row with a few values offers those", aid(), ["Solid", "Dashed", "Dotted"])
press("Dashed")
check("and one chosen is taken, and they go", (field("Dashes")["text"], aid()), ("8 5", []))
edit("Line weight")
check("and the usual weights when it is edited", [b for b in buttons() if b in ("Fine", "Thin", "Medium", "Thick", "Heavy")], ["Fine", "Thin", "Medium", "Thick", "Heavy"])
press("Thick")
check("of which one is taken", (field("Line weight")["text"], 'stroke-width="4"' in file()), ("4", True))
do("undo")
edit("Fill"); shot("aid-colour")
check("a colour offers the strip's", (aid(), len([b for b in buttons() if b == ""])), (["None"], 8))
press("None")
check("and takes one", field("Fill")["text"], "none")
edit("Id")
check("a name has none", aid(), [])
for _ in range(6): do("undo")
# Several objects at once.
first_w = field("Width")["text"]
sun = [m for m in re.findall(r'id="sun" data-kind="circle" cx="([^"]*)" cy="([^"]*)"', file())][0]
click(float(sun[0]), float(sun[1]), mods=1)
def said_title():
    return [w["text"] for w in widgets() if w["type"] == "text" and w["text"].startswith("Properties of")]
check("with a second object selected the overlay is for both, with the rows they share",
      (said_title(), field("Id"), field("Corner radius"), field("Fill")["text"], field("Fill").get("placeholder")), (["Properties of 2 objects"], None, None, "", "various"))
edit("Fill"); press("None")
svg = file()
check("a colour chosen is given to both", (field("Fill")["text"], len(re.findall(r'data-kind="(?:square|circle)"[^>]* fill="none"', svg))), ("none", 2))
do("undo")
check("in one step for undo", (field("Fill")["text"], 'fill="none"' in re.search(r'<ellipse id="sun"[^>]*>', file()).group(0)), ("", False))
edit("Centre X"); press("+10")
moved = re.findall(r'id="sun" data-kind="circle" cx="([^"]*)"', file())[0]
check("and a number that differs is stepped from each one's own", (float(moved) - float(sun[0]), field("Centre X")["text"], len(aid())), (10, "", 5))
shot("several-properties")
do("undo")
click(600, 400); click(150, 200)
check("back to one, it is that one's", (said_title(), field("Width")["text"]), (["Properties of shape-1, a square"], first_w))
do("properties")
check("closed, it is gone", (field("Centre X"), "Close properties" in buttons()), (None, False))

# The Objects table: rows front-most first. Now: sun, connector, rect, square.
# In the file, back to front: the square, the rect, the connector, the sun.
check("the file is back to front; the table shows it the other way up", [n for n, _ in ids(file())], ["shape-1", "shape-3", "shape-4", "sun"])
tree_drop("sun", "shape-1", 0.9)
check("a row dragged to the bottom of another goes behind that object", [n for n, _ in ids(file())], ["sun", "shape-1", "shape-3", "shape-4"])
do("undo")
check("as one step for undo", [n for n, _ in ids(file())], ["shape-1", "shape-3", "shape-4", "sun"])
tree_tap("shape-4"); tree_tap("sun", mods=1)
check("shift on a row adds it to the selection", "2 selected" in status(), True)
tree_drop("shape-4", "shape-1", 0.9)
check("dragging one of several selected rows takes them all, in their order", [n for n, _ in ids(file())], ["shape-4", "sun", "shape-1", "shape-3"])
do("undo")
check("as one step for undo", [n for n, _ in ids(file())], ["shape-1", "shape-3", "shape-4", "sun"])
tree_tap("shape-1"); time.sleep(0.6); tree_tap("shape-1"); tree_tap("shape-1")
check("a double tap on a row shows its object's properties", (field("Corner radius") is not None, "Close properties" in buttons()), (True, True))
do("properties")
time.sleep(0.6)
tree_tap("shape-1"); tree_tap("shape-3", mods=1)
check("shift on another row", "2 selected" in status(), True)
do("group")
svg = file()
check("group, from the strip, groups them", ('<g id="shape-5">' in svg, "1 selected" in status()), (True, True))
tree_drop("sun", "shape-5", 0.5)
svg = file()
check("a row dropped on the middle of a group's row joins the group",
      svg.index('<g id="shape-5">') < svg.index('id="sun"') < svg.index("</g>"), True)
check("the table has the group's members under it", rows(), ["shape-4", "shape-5", "sun", "shape-3", "shape-1"])
tree_tap("sun")
do("properties")
check("a member's row, under its group's, selects the member", (field("Id") is not None, "sun" in [w["text"] for w in widgets() if w["type"] == "textfield"]), (True, True))
do("properties")
where = tree_at("sun")
tree_tap("shape-5/members")
check("a group's twisty hides its members", (rows(), entry(TREE, "shape-5")["states"]["expanded"]), (["shape-4", "shape-5"], False))
gesture(TREE, *where)
check("where the first was, there is no row", "0 selected" in status(), True)
tree_tap("shape-5/members")
tree_tap("sun")
check("and pressed again, shows them", "1 selected" in status(), True)

# What is painted, asked by its name and not pressed: the same comes of it.
check("nothing said of the strip or the table is wrong", (wrongs(STRIP), wrongs(TREE)), ([], []))
was = file()
check("a tool is chosen by its name, and is said to be on",
      (ask(STRIP, "tool:circle"), entry(STRIP, "tool:circle")["states"]["checked"], entry(STRIP, "tool:select")["states"]["checked"], "Tool: circle" in status()), (200, True, False, True))
ask(STRIP, "tool:select")
# The keyboard: a canvas with things to press is a stop for it, whose arrows go
# from one to the next; but pressed by the pointer, it hands it back.
def keyboard(): return json.loads(get("/focus"))
def type_key(name): post("/window/key?combo=%s" % urllib.parse.quote(name)); time.sleep(0.15)
strip_w, main_w = canvas_box(STRIP)["id"], canvas_box(MAIN)["id"]
held = []
for n, id in ((STRIP, "tool:select"), (TREE, "shape-3")):
    post("/widget/%d/focus" % canvas_box(n)["id"]); gesture(n, *(place(n, id) if n == STRIP else tree_at(id))); time.sleep(0.1)
    held.append(keyboard().get("handle"))
check("pressed, the strip and the table hand the keyboard back to the drawing", held, [main_w, main_w], seen=keyboard())
post("/widget/%d/focus" % strip_w); type_key("Home"); type_key("Right"); type_key("Right"); type_key("space")
check("the strip is worked by the keyboard alone", "Tool: square" in status(), True, seen=(status(), keyboard()))
ask(STRIP, "tool:select"); post("/widget/%d/focus" % main_w)
# Where aether-ui gives them to the system's accessibility (macOS, as yet), so
# that VoiceOver has them: what it was given, and told when it is changed.
def system(n): return get("/canvas/%d/semantics/system" % n).decode()
if toolkit() == "appkit" and json.loads(get("/canvas/%d/semantics" % STRIP)).get("told") == 1:
    check("a screen reader has the strip's cells and the table's rows",
          ("Draw a circle" in system(STRIP), '"id":"sun/locked"' in system(TREE)), (True, True), seen=(system(STRIP)[:600], system(TREE)[:600]))
    got = ask(STRIP, "tool:circle", via="system"); time.sleep(0.3); told = system(STRIP)
    check("works one of them, and is told that it changed", (got, "Tool: circle" in status(), "AXValueChanged tool:circle" in told), (200, True, True), seen=told[-600:])
    ask(STRIP, "tool:select")
check("a row is selected", (ask(TREE, "shape-3"), [r for r in rows() if entry(TREE, r)["states"]["selected"]]), (200, ["shape-3"]))
check("a group is shut and opened", (ask(TREE, "shape-5", "collapse"), rows(), ask(TREE, "shape-5", "collapse"), ask(TREE, "shape-5", "expand"), len(rows())), (200, ["shape-4", "shape-5"], 200, 200, 5))
check("an eye is shut", (ask(TREE, "sun/hidden"), entry(TREE, "sun/hidden")["states"]["checked"], 'data-hidden="yes"' in file()), (200, True, True))
ask(TREE, "sun/hidden")
check("a label is written", (ask(TREE, "shape-3/text", "set_value", "Plinth"), entry(TREE, "shape-3/text")["value"], ">Plinth</text>" in file()), (200, "Plinth", True))
check("an id that is taken is not, and the status line says why", (ask(TREE, "shape-3/id", "set_value", "sun"), "sun is already the id of" in status(), rows()[3]), (200, True, "shape-3"), seen=status())
check("and what is not there is not found", (ask(TREE, "nobody"), ask(STRIP, "undo", "expand")), (404, 409))
do("undo"); do("undo"); do("undo")
check("each was one step for undo", file() == was, True)
time.sleep(0.6); tree_tap("sun")    # not a double tap with the one before

# Names and labels written in the table: a double tap on the cell.
def cell_writer():
    return ([(w["placeholder"], w["text"]) for w in widgets() if w["type"] == "textfield" and w.get("placeholder") in ("Its id", "Its label")] or [None])[0]
def cell_tap2(cell):
    time.sleep(0.6); tree_tap(cell); tree_tap(cell); time.sleep(0.2)
def cell_type(text):
    f = [w for w in widgets() if w["type"] == "textfield" and w.get("placeholder") in ("Its id", "Its label")][0]
    post("/widget/%d/set_text?v=%s" % (f["id"], urllib.parse.quote(text, safe="")))
    return f["id"]
def cell_key(name):
    post("/window/key?combo=%s" % urllib.parse.quote(name)); time.sleep(0.2)
before_cells = file()
cell_tap2("shape-3/id")
check("a double tap on a row's name writes it, and not its properties", (cell_writer(), "Close properties" in buttons()), (("Its id", ""), False))
f = [w for w in widgets() if w.get("placeholder") == "Its id"][0]; box = canvas_box(TREE); over = entry(TREE, "shape-3/id")["bounds"]
check("over its cell", (abs(f["y"] + f["h"] / 2 - box["y"] - over[1] - over[3] / 2) < 12, abs(f["x"] - box["x"] - over[0]) < 20), (True, True), seen=(f, box, over))
cell_type("plinth"); shot("cell"); cell_key("Down")
check("Down keeps it and goes to the name below", (cell_writer(), 'id="plinth"' in file()), (("Its id", ""), True))
cell_tap2("plinth/id"); cell_key("Tab")
check("Tab goes on to its label", cell_writer(), ("Its label", ""))
cell_type("Base"); cell_key("Escape")
check("Escape leaves that as it was", (cell_writer(), "Base" in file()), (None, False))
cell_tap2("shape-1/id"); post("/widget/%d/submit" % cell_type("sun")); time.sleep(0.2)
check("a name that is taken stays in the field, and the status line says why", (cell_writer(), "sun is already the id of" in status()), (("Its id", "sun"), True))
cell_key("Escape")
x, _y = place(TREE, "sun/text"); _x, y = place(TREE, "shape-5")
time.sleep(0.6); gesture(TREE, x, y); gesture(TREE, x, y); time.sleep(0.2)
check("a group has no label: its properties show", (cell_writer(), "Close properties" in buttons()), (None, True))
do("properties"); do("undo")
check("a name is one step for undo", file() == before_cells, True)
tree_tap("sun")

# Keys on the canvas, and a line's points.
def key(name, mods=0):
    extra = "&mods=%d" % mods if mods else ""
    return post("/canvas/%d/key?name=%s%s" % (MAIN, name, extra))

do("tool:line"); drag(40, 380, 140, 380)
svg = file()
check("the line tool draws a line", 'x1="40" y1="380" x2="140" y2="380"' in svg, True)
do("tool:select")
key("Right"); key("Down", mods=1)
check("an arrow key nudges the selection by one, by ten with shift", 'x1="41" y1="390" x2="141" y2="390"' in file(), True)
drag(141, 390, 200, 340)
check("dragging the handle on a line's end moves that point alone", 'x1="41" y1="390" x2="200" y2="340"' in file(), True)
key("Escape")
check("Escape selects nothing", "0 selected" in status(), True)
key("Delete")
check("so Delete then deletes nothing", ("nothing is selected" in status(), 'data-kind="line"' in file()), (True, True))
click(41, 390)
px, py = at(120, 365)
gesture(MAIN, px, py); gesture(MAIN, px, py)     # two quick presses in one place: a double tap
check("a double click between a line's points puts one in there", 'data-kind="polyline" points="41,390 120,365 200,340"' in file(), True)
gesture(MAIN, px, py); gesture(MAIN, px, py)
check("and on a point, takes it away", 'points="41,390 200,340"' in file(), True)
key("Delete")
check("and with the line selected, Delete deletes it", 'data-kind="polyline"' in file(), False)

# A label written where it is: a double tap opens a field on the object.
def writer():
    return ([w for w in widgets() if w["type"] == "textfield" and w.get("placeholder") == "Its label"] or [None])[0]
def tap2(x, y):
    qx, qy = at(x, y)
    time.sleep(0.6)     # so that a press before is no part of it
    gesture(MAIN, qx, qy); gesture(MAIN, qx, qy); time.sleep(0.2)
def write(text):
    post("/widget/%d/set_text?v=%s" % (writer()["id"], urllib.parse.quote(text, safe="")))
do("tool:rect"); drag(300, 340, 420, 390); do("tool:select")
unwritten = file()
tap2(360, 365)
box, canvas = writer(), canvas_box(MAIN)
check("a double tap on a box opens a field on it", box is not None, True)
ex, ey = at(360, 365)
check("over its middle", (abs(box["x"] + box["w"] / 2 - canvas["x"] - ex) < 8, abs(box["y"] + box["h"] / 2 - canvas["y"] - ey) < 12), (True, True), seen=(box, canvas, ex, ey))
check("which has the keyboard", json.loads(get("/focus"))["handle"], box["id"])
write("Ann Bell"); shot("writing")
post("/widget/%d/submit" % writer()["id"]); time.sleep(0.2)
check("Return keeps what was typed, and the field goes", ('data-label="Ann Bell"' in file(), writer()), (True, None))
do("undo")
check("one undo takes it back", file() == unwritten, True)
do("redo")
tap2(360, 365); write("Someone else")
post("/window/key?combo=Escape"); time.sleep(0.2)
check("Escape leaves the label as it was", (writer(), 'data-label="Ann Bell"' in file()), (None, True))
tap2(360, 365); write("Cy Dunn")
click(600, 20)
check("a press elsewhere keeps it too", (writer(), 'data-label="Cy Dunn"' in file()), (None, True))
click(360, 365); key("Return"); time.sleep(0.2)
check("Return on the canvas writes the selected object's", (writer() or {}).get("text"), "Cy Dunn")
write("Di Eames"); do("undo")
check("undo while writing undoes the writing", (writer(), 'data-label="Cy Dunn"' in file()), (None, True))
time.sleep(0.6); click(360, 365); drag(360, 365, 380, 365)
check("a press and then a drag is a drag, not a double tap", (writer(), 'x="320" y="340"' in file()), (None, True))
do("undo")
click(360, 365); do("label", "Write its label"); time.sleep(0.2)
check("and the Edit menu has it", writer() is not None, True)
key("Delete")
check("deleting the object takes the field away", (writer(), "Cy Dunn" in file()), (None, False))
do("tool:text"); click(500, 380); time.sleep(0.2)
check("a text just placed is there to be written", (writer() or {}).get("text"), "Text")
write("A note"); do("tool:select")
check("and choosing a tool keeps it", ">A note</text>" in file(), True)
click(505, 385); key("Delete")

# Locked, hidden and flipped, by the menus and by the table's eye and padlock.
do("tool:rect"); drag(300, 340, 380, 380); do("tool:select"); click(340, 360)
do("lock", "Lock, or unlock")
drag(340, 360, 400, 300)
check("a locked object is not dragged", ('data-locked="yes"' in file(), 'x="300" y="340"' in file()), (True, True))
key("Escape"); click(340, 360)
check("nor selected by a click on it", "0 selected" in status(), True)
boxed = rows()[0]
tree_tap(boxed + "/locked")
check("its padlock in the table unlocks it", 'data-locked' in file(), False)
tree_tap(boxed + "/hidden")
shot("hidden")
check("and its eye hides it", 'data-hidden="yes"' in file(), True)
do("show-all", "Show what is hidden")
check("Show what is hidden brings it back", 'data-hidden' in file(), False)
click(340, 360); do("turn", "Turn 15 degrees"); do("flip:across", "Flip left to right")
check("flipped, its turn is the other way", "rotate(345 340 360)" in file(), True)
key("Delete")

# Bold and italic, and one object's look given to another.
do("tool:rect"); drag(300, 340, 380, 380); drag(420, 340, 500, 380); do("tool:select")
click(340, 360); do("fill:#ef4444"); do("bold", "Bold"); do("italic", "Italic")
check("Bold and Italic set the selected object's words", 'data-type="serif bold italic"' in file(), True)
do("copy-look", "Copy its look"); click(460, 360); do("give-look", "Give that look")
svg = file()
check("and its look is given to another", (svg.count('data-type="serif bold italic"'), len(re.findall(r'data-kind="rect"[^>]*fill="#ef4444"', svg))), (2, 2))
do("undo")
check("as one step for undo", file().count('data-type="serif bold italic"'), 1)
key("Delete"); click(340, 360); key("Delete")

# The selection's handles, dragged: a corner, a side with the corner across
# staying put, and the round one above that turns it.
do("tool:rect"); drag(300, 340, 360, 370); do("tool:select")
was = file()
drag(300, 340, 280, 330)
check("a handle at the top left sizes the object from there", 'x="280" y="330" width="80" height="40"' in file(), True)
drag(360, 350, 380, 350)
check("and one on the right side makes it wider", 'x="280" y="330" width="100" height="40"' in file(), True)
unit = 8.0 / (at(1, 0)[0] - at(0, 0)[0])      # a handle's side on the page
drag(330, 330 - unit * 2.875, 330 + 20 + unit * 2.875, 350)
check("the one above it turns it, a quarter round", "rotate(90 330 350)" in file(), True)
do("undo"); do("undo"); do("undo")
check("each one step for undo", file() == was, True)
key("Delete")

# Snapping: to another object, not while Ctrl (Command) is held, and to the
# grid. The rects are drawn away from everything else on the page.
def rects():
    return [tuple(float(v) for v in r) for r in re.findall(r'data-kind="rect" x="([^"]*)" y="([^"]*)" width="([^"]*)" height="([^"]*)"', file())]
do("set:snap", "Line up with other objects")
do("tool:rect"); drag(433, 333, 471, 352); drag(503, 373, 541, 392); do("tool:select")
check("without snapping a shape is drawn where it is dragged", rects()[-2:], [(433, 333, 38, 19), (503, 373, 38, 19)])
do("set:snap", "Line up with other objects")
check("and the setting says so", ("snap=yes" in open(settings).read(), "lines up with other objects" in status()), (True, True))
drag(522, 383, 455, 383)
check("dragged to within reach of another's edge, a shape lands on it", rects()[-1], (433, 373, 38, 19))
a, b = at(452, 383), at(455, 386)
gesture(MAIN, a[0], a[1], b[0] - a[0], b[1] - a[1], mods=8 if toolkit() == "appkit" else 2)
check("but not with Ctrl held", rects()[-1], (436, 376, 38, 19))
do("set:grid", "Show a grid, and keep to it")
drag(455, 386, 520, 386); drag(538, 399, 548, 406)
shot("grid")
check("with the grid shown, it lands on that, and is sized to it", rects()[-1], (500, 380, 50, 30), seen=rects())
do("set:grid", "Show a grid, and keep to it")
for _ in range(4): do("undo")
do("undo"); do("undo")

# Selecting several with no shift, as a finger must: the strip's button.
do("tool:rect"); drag(40, 340, 80, 370); drag(120, 340, 160, 370); drag(200, 340, 240, 370); do("tool:select")
click(600, 400)
do("several")
click(60, 355); click(140, 355); click(220, 355)
check("with Select several on, each object pressed is added", "3 selected" in status(), True, seen=status())
click(140, 355)
check("and pressed again, taken out", "2 selected" in status(), True, seen=status())
drag(60, 355, 60, 385)
check("a drag from one of them moves them all", [r[1] for r in rects()[-3:]], [370, 340, 370], seen=rects())
shot("several-on")
tree_tap(rows()[1])
check("a row pressed is added too", "3 selected" in status(), True, seen=status())
do("several"); click(600, 400); click(60, 385); click(140, 355)
check("off again, a press selects one", "1 selected" in status(), True, seen=status())
do("several"); do("tool:select"); click(60, 385)
check("choosing a tool turns it off", "1 selected" in status(), True, seen=status())
for _ in range(4): do("undo")

# The pen draws by hand; the hand drags the page.
do("tool:pen"); drag(40, 380, 140, 340)
svg = file()
check("the pen draws a line by hand", 'data-kind="polyline" points="40,380 140,340"' in svg, True)
do("undo")
check("and undo takes it away", "polyline" in file(), False)
do("tool:pan"); drag(300, 200, 340, 260)
check("the hand drags the page, and nothing on it", ("0 selected" in status(), "polyline" in file()), (True, False))
do("tool:triangle"); click(340, 260)
check("so the place under the pointer is another place on the page: 40 across and 60 down from where it was",
      'data-kind="triangle" points="300,170 330,230 270,230"' in file(), True,
      seen=re.findall(r'data-kind="triangle" points="([^"]*)"', file()))
do("undo")
do("fit", "Fit the page")
do("tool:select")

# The wheel pushes the page; a pinch zooms about the pointer; Fit undoes both.
post("/canvas/%d/scroll?dx=0&dy=2" % MAIN)
do("tool:triangle"); click(600, 20)
check("the wheel pushes the page: the same place on the canvas is further down it", 'data-kind="triangle" points="600,50' in file(), True)
do("undo")
do("fit", "Fit the page")
post("/canvas/%d/scroll?dx=0&dy=2&mods=1" % MAIN)
click(20, 200)
check("with shift, the wheel pushes it sideways", 'data-kind="triangle" points="80,170' in file(), True)
do("undo")
do("fit", "Fit the page")
box = canvas_box(MAIN)
cx, cy = at(100, 100)
post("/widget/%d/pinch?scale=2&x=%s&y=%s" % (box["id"], cx, cy))
click(100, 100)
check("a pinch zooms about the pointer: the page point under it stays under it", 'data-kind="triangle" points="100,70' in file(), True)
do("undo")
click(600, 20)
check("and the rest of the page is twice as far from it", 'data-kind="triangle" points="350,30' in file(), True)
do("undo")
do("fit", "Fit the page")
do("tool:select")

click(150, 200); drag(150, 200, 170, 220)
svg = file()
check("dragging a member on the canvas moves its whole group", ('x="140" y="190"' in svg, 'cx="520" cy="320"' in svg), (True, True))
do("ungroup")
check("ungroup dissolves it and selects its members", ("<g id=" in file(), "3 selected" in status()), (False, True))
do("delete")
check("delete removes the selection, and the connector that joined it", [kind for _, kind in ids(file())], [])
do("undo")
check("and undo brings all of it back", sorted(kind for _, kind in ids(file())), ["circle", "connector", "rect", "square"])

# The window made bigger, smaller and put back: the canvas has all of the
# change, and the panel beside it keeps its width.
def parts():
    ws = widgets()
    root = [w for w in ws if w["id"] == 1][0]
    return {"window": (root["w"], root["h"]), "canvas": (canvas_box(MAIN)["w"], canvas_box(MAIN)["h"]), "table": (canvas_box(TREE)["w"], canvas_box(TREE)["h"])}

def resize(w, h):
    post("/window/resize?w=%d&h=%d" % (w, h))
    until(lambda: abs(parts()["window"][0] - w) <= 2 and abs(sum(parts()[k][0] for k in ("canvas", "table")) - w) <= 40)
    time.sleep(0.3)
    return parts()

first = parts()
W, H = first["window"]
big = resize(W + 180, H + 90)
check("a bigger window gives its width to the canvas and its height to both",
      (abs(big["canvas"][0] - first["canvas"][0] - 180) <= 2, abs(big["table"][0] - first["table"][0]) <= 2, big["canvas"][1] > first["canvas"][1] + 80, big["table"][1] > first["table"][1] + 80),
      (True, True, True, True), seen=(first, big))
check("with Copy and the status line whole in it", inside()[0], True, seen=inside()[1])
do("tool:circle"); click(320, 210)
spot = re.findall(r'data-kind="circle" cx="([^"]*)" cy="([^"]*)"', file())
check("and the page fitted to the bigger canvas: a click on its middle is on its middle",
      any(abs(float(x) - 320) < 1 and abs(float(y) - 210) < 1 for x, y in spot), True, seen=(spot, big))
shot("bigger-window")
do("undo"); do("tool:select")
small = resize(W - 100, H)
check("a smaller one takes it from the canvas", (abs(first["canvas"][0] - small["canvas"][0] - 100) <= 2, abs(small["table"][0] - first["table"][0]) <= 2), (True, True), seen=(first, small))
divider = [w["id"] for w in widgets() if w["type"] == "splitview"][0]
resize(W, H)
post("/widget/%d/split_position?px=%d" % (divider, first["canvas"][0] - 80))
until(lambda: parts()["canvas"][0] <= first["canvas"][0] - 70); time.sleep(0.3)
dragged = parts(); wider = resize(W + 100, H)
check("a panel dragged wider stays as wide when the window grows",
      (dragged["table"][0] > first["table"][0] + 60, abs(wider["table"][0] - dragged["table"][0]) <= 2), (True, True), seen=(dragged, wider))
post("/widget/%d/split_position?px=%d" % (divider, first["canvas"][0] + 100)); time.sleep(0.3)
check("and everything is as it was, put back", resize(W, H), first)

shot = get("/screenshot")
check("the window paints: a screenshot is a PNG of some size", (shot[:8] == b"\x89PNG\r\n\x1a\n", len(shot) > 5000), (True, True))
done()
PY
stop

# Open, Save as and Export ask the toolkit for a file. With
# AETHER_UI_HEADLESS no dialog opens: each takes the answer the driver
# queued, so the commands' own work is checked without a person.
printf '<svg width="300" height="200"><rect id="box" x="10" y="10" width="50" height="30" fill="red"/><circle cx="200" cy="100" r="20"/><image href="a.png"/></svg>' > "$WORK/other.svg"
printf 'not a drawing\n' > "$WORK/bad.svg"
printf '<svg width="300" height="200"><defs><linearGradient id="g"><stop offset="0" stop-color="#f00"/><stop offset="1" stop-color="#00f"/></linearGradient></defs><rect id="sky" x="20" y="20" width="200" height="100" fill="url(#g)"/><rect x="20" y="140" width="40" height="40"/></svg>' > "$WORK/kept.svg"
export AETHER_UI_HEADLESS=1
start "$WORK/first.svg"
python3 - "$WORK" <<'PY'
import json, os, sys
from drive import *
work = sys.argv[1]
up()
shot("start-2")

def answer(kind, path):
    post("/prompts/answer?kind=%s&value=%s" % (kind, urllib.parse.quote(path, safe="")))

def read(name):
    path = os.path.join(work, name)
    return open(path).read() if os.path.exists(path) else None

def page(x, y):     # a point of other.svg's 300 by 200 page, fitted 2.1 to 1
    click(5 + x * 2.1, y * 2.1)

other = os.path.join(work, "other.svg")
answer("open", other); do("open", "Open...")
check("Open reads the chosen file, makes it the application's, and says what it left out",
      (status().startswith(other + ": 2 shapes."), "left out: 1 image" in status()), (True, True))
do("undo")
check("the file opened is not a step to undo", "Nothing to undo." in status(), True)

do("tool:circle"); page(50, 70)
answer("open", other); do("open", "Open...")
def asks():
    # The question about changes not saved: what it offers, [] when it is not up.
    return [b for b in buttons() if b in ("Save", "Don't save", "Cancel")]
check("Open with changes not saved asks first, and opens nothing",
      (asks(), "3 shapes, not saved" in status(), [w["text"] for w in widgets() if w["text"] == other]), (["Save", "Don't save", "Cancel"], True, [other]))
shot("not-saved")
press("Cancel")
check("Cancel leaves it as it was", (asks(), "3 shapes, not saved" in status()), ([], True))
do("open", "Open..."); press("Don't save")
check("Don't save discards the changes and opens the file", (asks(), status().startswith(other + ": 2 shapes.")), ([], True))

answer("open", os.path.join(work, "bad.svg")); do("open", "Open...")
check("a file that is not a drawing is refused, and this drawing is left as it was",
      (status().startswith(other + ": 2 shapes."), "bad.svg is not an SVG file" in status()), (True, True))
do("open", "Open...")
check("a cancelled Open changes nothing", status().startswith(other + ": 2 shapes."), True)

copy = os.path.join(work, "copy.svg")
answer("save", copy); do("save-as", "Save as...")
check("Save as writes the drawing under the new name, which becomes the application's file",
      (status().startswith(copy + ": 2 shapes."), '<rect id="box" data-kind="rect" x="10" y="10" width="50" height="30" fill="red"' in (read("copy.svg") or "")), (True, True))
check("an id the opened file gave an element is kept as the object's name", 'id="box"' in read("copy.svg"), True)
do("tool:circle"); page(120, 25); do("save", "Save")
check("and Save now writes there", ((read("copy.svg") or "").count("<ellipse"), "<image" in read("other.svg")), (2, True))

answer("save", os.path.join(work, "notes.txt")); do("save-as", "Save as...")
check("Save as a plain text file is refused when it cannot hold the drawing; the file stays the one it was",
      (read("notes.txt"), status().startswith(copy + ":"), "name the file .svg" in status()), (None, True, True))

do("tool:select"); page(25, 25)
part = os.path.join(work, "part.svg")
answer("save", part); do("export", "Export selection...")
out = read("part.svg") or ""
check("Export writes the selection alone, on a page that just holds it",
      ('viewBox="2 2 66 46"' in out, out.count(" data-kind="), '<rect id="box"' in out), (True, 1, True))
check("and the application's file is still the drawing's", status().startswith(copy + ":"), True)
do("select-all", "Select all"); do("delete"); do("export", "Export selection...")
check("with nothing selected, Export says so and asks for no file",
      ("nothing is selected" in status(), [p["title"] for p in json.loads(get("/prompts"))].count("Export the selection as")), (True, 1))
# What SVG says that there is no button for is kept, shown, said and saved.
open(os.path.join(work, "detail.svg"), "w").write("""<svg xmlns="http://www.w3.org/2000/svg" width="640" height="420"><!-- by hand -->
<defs><marker id="dot" refX="2" refY="2" markerWidth="4" markerHeight="4"><circle cx="2" cy="2" r="2"/></marker></defs>
<line x1="60" y1="60" x2="200" y2="60" stroke="black" stroke-width="12" stroke-linecap="round" stroke-miterlimit="3" marker-end="url(#dot)"/>
<rect class="warm" x="60" y="120" width="90" height="50"><title>Tip</title></rect>
<text x="60" y="260" font-size="24">Two <tspan fill="red">colours</tspan></text></svg>""")
answer("open", os.path.join(work, "detail.svg")); do("open", "Open...")
if asks(): press("Don't save")
shot("details")
check("Open says what it keeps and cannot show", ("kept, not shown here: stroke-miterlimit" in status(), "comments left out: 1" in status()), (True, True), seen=status())
do("save", "Save"); kept = read("detail.svg") or ""
check("and Save writes all of it back", [w for w in ('stroke-linecap="round"', 'stroke-miterlimit="3"', 'marker-end="url(#dot)"', '<marker id="dot"', 'class="warm"', "<title>Tip</title>", '<tspan fill="red">colours</tspan>') if w not in kept], [])
do("select-all", "Select all"); do("delete")
# SVG the drawing has no words for is kept whole, and saved as it came.
# (The deleting above is not saved: Open asks, and is told to discard it.)
answer("open", os.path.join(work, "kept.svg")); do("open", "Open..."); press("Don't save")
shot("svg-kept-whole")
check("a gradient-filled shape opens as an object kept whole, beside one that is edited",
      (status().split(": ")[1].startswith("2 shapes."), "1 kept whole, not editable inside" in status()), (True, True))
page(100, 60)
do("properties")
check("its properties are where it is, not a fill to change", (field("Centre X") is not None, field("Fill"), field("Opacity") is not None), (True, None, True))
type_in("Centre X", "170")
do("properties")
do("fill:#ef4444")
check("a colour cell says why it does not paint it", "keeps its own look" in status(), True)
kept = os.path.join(work, "kept-out.svg")
answer("save", kept); do("save-as", "Save as...")
out = read("kept-out.svg") or ""
check("saved, it is a nested <svg> with its gradient, moved to where it was put",
      ('<svg id="sky" data-kind="svg" x="70" y="20" width="200" height="100" viewBox="20 20 200 100" overflow="visible">' in out, '<linearGradient id="g">' in out, 'fill="url(#g)"' in out), (True, True, True))
# Place an image: a picture file, kept in the drawing with its bytes inside.
import base64, struct, zlib
def png(w, h):
    raw = b"".join(b"\x00" + b"\xff\x00\x00" * w for _ in range(h))
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b"")
pic = os.path.join(work, "red.png")
data = png(40, 20)
open(pic, "wb").write(data)
count = int(re.search(r"(\d+) shapes", status()).group(1))
answer("open", pic); do("place", "Place an image...")
shot("image-placed")
check("Place an image puts a picture file on the page, selected", ("%d shapes" % (count + 1) in status(), "1 selected" in status()), (True, True))
with_pic = os.path.join(work, "with-picture.svg")
answer("save", with_pic); do("save-as", "Save as...")
kept = re.search(r'<svg id="[^"]*" data-kind="svg" x="([^"]*)" y="([^"]*)" width="40" height="20" viewBox="0 0 40 20" overflow="visible"><image width="40" height="20" href="data:image/png;base64,([^"]*)"/></svg>', read("with-picture.svg") or "")
check("it is saved inside the drawing, at its own size, its bytes whole",
      (kept is not None, kept is not None and base64.b64decode(kept.group(3)) == data), (True, True))
answer("open", os.path.join(work, "bad.svg")); do("place", "Place an image...")
check("a file that is no picture is refused", ("not a picture Vaector can place" in status(), "%d shapes" % (count + 1) in status()), (True, True))
# Icons that others publish: found by a word, and put on the page with their credit.
asked = lambda: open(os.environ["ICONS_LOG"]).read().split()
check("no site is asked for anything until icons are wanted", asked(), [])
do("insert-icon", "Insert an icon...")
look = [w for w in widgets() if w.get("placeholder") == "Find an icon"][0]
def find(word):
    post("/widget/%d/set_text?v=%s" % (look["id"], word))
def note():
    return [w["text"] for w in widgets() if w["type"] == "text" and w["visible"] and (" icon" in w["text"] or "licence" in w["text"] or "None fits" in w["text"] or "trademark" in w["text"])]
find("ambul"); until(lambda: "2 icons" in note(), 8)
check("icons are found as a word is typed", note(), ["2 icons"])
check("the word is not sent to anyone", [p for p in asked() if "ambul" in p], [])
ICONS = json.loads(get("/find?role=list&name=Icons%20found"))[0]["canvas"]
def put(icon):
    gesture(ICONS, *place(ICONS, icon)); time.sleep(0.3)
before = int(re.search(r"(\d+) shapes", status()).group(1))
check("each found is said by its name, and nothing said is wrong",
      ([(e["id"], e["name"]) for e in painted(ICONS) if e["role"] == "button"], wrongs(ICONS)),
      ([("lucide:ambulance", "ambulance, from Lucide"), ("lucide:siren", "siren, from Lucide")], []))
px, py = place(ICONS, "lucide:siren")
post("/widget/%d/hover" % canvas_box(ICONS)["id"]); post("/canvas/%d/move?x=%s&y=%s" % (ICONS, px, py))
over = status(); post("/widget/0/hover")
check("pointed at, one is said on the status line with its source and terms", ("[siren, from Lucide (ISC licence)]" in over, "[" in status()), (True, False), seen=over)
# Who makes them, and where they ask for support: in the browser.
def opened(): return get("/opened_urls").decode()
def named(a11y): return [w for w in widgets() if w["type"] == "button" and w.get("a11y_name") == a11y]
press("Who makes them"); shot("makers")
check("each source is named, and those that ask for support have a button for it",
      (len([w for w in widgets() if w["type"] == "button" and w["text"] == "Its site" and w["shown"]]), [n for n in ("Lucide", "Feather", "css.gg", "Devicon", "Simple Icons", "Super Tiny Icons") if named("Support " + n)]),
      (6, ["Lucide", "css.gg", "Simple Icons", "Super Tiny Icons"]))
post("/widget/%d/click" % named("Support Lucide")[0]["id"]); post("/widget/%d/click" % named("The site of Feather")[0]["id"])
check("it opens in the browser", ("https://opencollective.com/lucide-icons" in opened(), "https://feathericons.com/" in opened()), (True, True), seen=opened())
press("Close")
check("closed, it is gone", named("Support Lucide"), [])
put("lucide:ambulance")
check("one that is tapped is on the page, selected, as one object", ("%d shapes" % (before + 4) in status(), "1 selected" in status(), "Placed ambulance, from Lucide (ISC licence)" in status()), (True, True, True), seen=status())
find("github"); until(lambda: len([p for p in asked() if "github.svg" in p or "original" in p or p.endswith("org/github")]) == 3, 8); time.sleep(0.5)
shot("icons")
put("simple:github")
check("a logo is, when its shapes have come, and may be a trademark", ("GitHub, from Simple Icons" in status(), "trademark" in status()), (True, True), seen=status())
find("gone"); time.sleep(0.8)
check("one whose shapes are not here is said to be disabled, and refuses to be asked", (entry(ICONS, "simple:gone")["states"]["disabled"], ask(ICONS, "simple:gone")), (True, 409))
put("simple:gone")
check("and one that is not to be had says so", "not here yet, or not to be had" in status(), True, seen=status())
# Taken from the tab to the page, it is put where it is let go.
find("ambul"); time.sleep(0.5); do("set:snap", "Line up with other objects")
page_box = canvas_box(MAIN)
pw, ph = [float(n) for n in re.search(r'viewBox="0 0 ([0-9.]+) ([0-9.]+)"', read(os.path.basename(status().split(": ")[0]))).groups()]
held = int(re.search(r"(\d+) shapes", status()).group(1))
def carry(x, y):
    px, py = scaled(MAIN, pw, ph, x, y)
    fx, fy = place(ICONS, "lucide:ambulance"); grid = canvas_box(ICONS)
    gesture(ICONS, fx, fy, page_box["x"] + px - grid["x"] - fx, page_box["y"] + py - grid["y"] - fy); time.sleep(0.3)
carry(pw / 4, ph / 2); do("properties")
middle = [float(field(k)["text"]) for k in ("Centre X", "Centre Y")]; do("properties")
check("an icon dragged to the page is where it was let go", ("%d shapes" % (held + 4) in status(), abs(middle[0] - pw / 4) < 2, abs(middle[1] - ph / 2) < 2), (True, True, True), seen=(middle, pw, ph, status()))
do("undo")
gesture(ICONS, *place(ICONS, "lucide:ambulance"), 60, 60); time.sleep(0.3)
check("and let go short of it, nowhere", ("%d shapes" % held in status(), "Not placed" in status()), (True, True), seen=status())
check("asked for by name, one is placed as by a tap", (ask(ICONS, "lucide:siren"), "%d shapes" % held not in status(), "Placed siren" in status()), (200, True, True), seen=status())
do("undo")
do("set:snap", "Line up with other objects")
iconed = os.path.join(work, "iconed.svg")
answer("save", iconed); do("save-as", "Save as...")
out = read("iconed.svg") or ""
check("the file has each one's credit, and Lucide's notice once",
      ("https://lucide.dev/icons/ambulance" in out, "https://simpleicons.org/?q=github" in out, out.count('<metadata id="licence-lucide">ISC License'), '<g id="ambulance"' in out), (True, True, 1, True))
do("undo"); do("undo"); answer("save", with_pic); do("save-as", "Save as...")
do("place", "Place an image...")
check("a cancelled Place changes nothing", "%d shapes" % (count + 1) in status(), True)

# Cut, copy and paste, by the menu and by the canvas's keys. Headless, the
# clipboard is the driver's own, not this machine's.
KEYMOD = 8 if toolkit() == "appkit" else 2
def key(name):
    post("/canvas/%d/key?name=%s&mods=%d" % (MAIN, name, KEYMOD)); time.sleep(0.1)
def many():
    return int(re.search(r"(\d+) shapes?", status()).group(1))
def circles():
    do("save", "Save")
    return sorted((float(x), float(y)) for x, y in re.findall(r'data-kind="circle" cx="([^"]*)" cy="([^"]*)"', read(os.path.basename(status().split(": ")[0]))))
do("tool:circle"); click(100, 60); do("tool:select")
n, had = many(), circles()
do("copy", "Copy")
check("Copy puts the selection on the clipboard as SVG, and leaves the drawing", (get("/clipboard").decode().count("<ellipse"), many()), (1, n))
do("paste", "Paste"); do("paste", "Paste")
new = [c for c in circles() if c not in had]
check("Paste puts it back 20 further down and right each time, selected", (many(), len(new) == 2 and abs(new[1][0] - new[0][0] - 20) < 0.1 and abs(new[1][1] - new[0][1] - 20) < 0.1, "1 selected" in status()), (n + 2, True, True), seen=(had, new))
here = circles()
key("x")
gone = circles()
key("v")
check("by the keys on the canvas: cut takes it away, and paste puts it back where it was", (len(gone) == len(here) - 1, circles()), (True, here), seen=(gone, circles()))
post("/clipboard?text=%s" % urllib.parse.quote('<svg width="40" height="20"><rect width="40" height="20" fill="lime"/></svg>', safe=""))
do("paste", "Paste")
do("save", "Save")
page_w, page_h = [float(v) for v in re.search(r'<svg [^>]*width="([^"]*)" height="([^"]*)"', read(os.path.basename(status().split(": ")[0]))).groups()]
check("another program's SVG goes in the middle of the page", 'x="%g" y="%g" width="40" height="20" fill="lime"' % (page_w / 2 - 20, page_h / 2 - 10) in read(os.path.basename(status().split(": ")[0])), True, seen=(page_w, page_h))
def clip(text):
    post("/clipboard?text=%s" % urllib.parse.quote(text, safe=""))
clip("Hello from elsewhere"); before = many()
do("paste", "Paste")
check("plain text is the label of the one box selected, which had none", (many(), "Pasted as its label" in status()), (before, True), seen=status())
do("undo"); post("/canvas/%d/key?name=Escape" % MAIN)
do("paste", "Paste")
check("and with nothing selected, a text", (many(), "Pasted as a text" in status()), (before + 1, True))
do("undo")
clip("Priya\n\tTom\n\tLena\n\t\tKim\n")
do("paste", "Paste"); shot("pasted-tree")
check("an indented list as boxes joined as a tree, all selected", (many(), "Pasted 4 boxes, joined" in status(), "4 selected" in status()), (before + 7, True, True), seen=status())
do("undo")
check("in one step for undo", many(), before)
post("/clipboard/files?paths=%s" % urllib.parse.quote(os.path.join(work, "red.png") + "\n" + os.path.join(work, "part.svg"), safe=""))
do("paste", "Paste")
check("files copied in a file manager are placed: a picture and a drawing", many(), before + 2, seen=status())
do("undo")
check("as one step too", many(), before)
post("/clipboard/files?paths=%s" % urllib.parse.quote(os.path.join(work, "bad.svg"), safe=""))
do("paste", "Paste")
check("and one that is neither is refused, and said", (many(), "bad.svg is not an SVG file" in status()), (before, True), seen=status())
clip("")
clip(""); before = many()
post("/clipboard/picture?file=%s" % urllib.parse.quote(os.path.join(work, "red.png"), safe=""))
do("paste", "Paste")
check("a picture on the clipboard, a screenshot say, is placed", (many(), "Pasted the picture" in status(), "1 selected" in status()), (before + 1, True, True), seen=status())
do("save", "Save")
check("its own pixels, inside the drawing", len(re.findall(r'<image width="40" height="20" href="data:image/png;base64,', read(os.path.basename(status().split(": ")[0])))), 2)
do("undo")
clip("Words, and a picture of them"); post("/canvas/%d/key?name=Escape" % MAIN)
do("copy-picture", "Copy as a picture")
page_w, page_h = (int(float(v)) for v in re.search(r'width="([\d.]+)" height="([\d.]+)"', read(os.path.basename(status().split(": ")[0]))).groups())
copied = get("/clipboard/picture")
check("Copy as a picture puts the page there, twice its size", (struct.unpack(">II", copied[16:24]), "Copied a picture of the page" in status()), ((page_w * 2, page_h * 2), True), seen=status())
clip("")

# The Scripts menu: a script that asks for nothing runs at once; one that
# does is run from a form.
def form_field(label):
    ws = widgets()
    for i, w in enumerate(ws):
        if w["type"] == "text" and w["text"] == label and ws[i + 1]["type"] == "textfield":
            return ws[i + 1]
    return None
def fill(label, value):
    post("/widget/%d/set_text?v=%s" % (form_field(label)["id"], urllib.parse.quote(value, safe="")))
def paths():
    do("save", "Save")
    return read(os.path.basename(status().split(": ")[0]))
n = many()
do("script:row", "Row of triangles")
check("a sample that asks for nothing runs at once, and what it says is on the status line", (many(), "Script: the drawing has" in status()), (n + 4, True), seen=status())
n = many()
do("script:cycle", "Circle of arrows...")
check("one that asks shows its form first, with the script's own values, and has drawn nothing",
      ([form_field(l)["text"] for l in ("How many arrows", "First shade", "Last shade", "Words, with commas between", "Which way")], many(), "asks for 5 things" in status()),
      (["5", "#e7e8e9", "#6d6e71", "", "clockwise"], n, True))
def beside(label):
    post("/widget/%d/focus" % form_field(label)["id"]); time.sleep(0.2)
beside("How many arrows"); press("-1"); press("-1")
check("its number has less and more beside it", form_field("How many arrows")["text"], "3")
shot("form")
beside("Which way"); press("anticlockwise")
check("its choice has the choices", form_field("Which way")["text"], "anticlockwise")
fill("How many arrows", "99"); press("Run")
check("an answer that will not do is said in the form, and nothing is run",
      (len([w for w in widgets() if w["text"] == "How many arrows: a whole number, 1 to 24" and w["shown"]]), many()), (1, n))
fill("How many arrows", "3"); fill("First shade", "#ff0000"); fill("Last shade", "#0000ff"); fill("Words, with commas between", "It's, a, cycle"); press("Run")
told = status()
svg = paths()
check("run, it draws what was asked for: three arrows, a word on each, red to blue", (many(), svg.count('data-kind="path"'), "It&apos;s" in svg or "It's" in svg or "It&#39;s" in svg, 'fill="#ff0000"' in svg, 'fill="#0000ff"' in svg),
      (n + 7, 3, True, True, True), seen=status())
check("and the form is gone", (form_field("How many arrows"), "a circle of 3 arrows" in told), (None, True), seen=told)
do("undo")
check("one undo takes back all the script did", (many(), read(os.path.basename(status().split(": ")[0])).count('data-kind="path"') and paths().count('data-kind="path"')), (n, 0))
do("redo")
check("and one redo does it again", (many(), paths().count('data-kind="path"')), (n + 7, 3))
do("run-again", "Run it again")
check("Run it again asks again, with the last answers", (form_field("How many arrows")["text"], form_field("Words, with commas between")["text"]), ("3", "It's, a, cycle"))
press("Cancel")
check("Cancel puts the form away and runs nothing", (form_field("How many arrows"), many()), (None, n + 7))
do("script:ring", "Circle of text...")
check("Circle of text asks for its words and where they go", [form_field(l)["text"] for l in ("Where on the circle", "Letter size")], ["round", "26"])
fill("Words", "Up and over"); fill("Where on the circle", "top"); press("Run"); told = status(); shot("ring")     # the page is 300 by 200 here
check("and sets them, a text a letter, as one group", (many() - n - 7, "9 letters set round, the circle made 164 wide to fit" in told), (10, True), seen=told)
do("undo")
# A script run on every change: a total kept, and a tree kept tidy.
def total():
    time.sleep(0.4)
    return re.findall(r'data-label="Sum ([0-9.]+)"', paths())
do("keep:total", "Keep a total..."); fill("What it is called", "Sum"); press("Run")
check("a script for every change runs at once, after what it asks", (total(), "On every change: keep-total.rexx." in status()), (["0"], True), seen=status())
clip("Rent 900"); do("paste", "Paste"); had = total()
clip("Food 350.5"); do("paste", "Paste")
check("and again at each change", (had, total()), (["900"], ["1250.5"]))
do("undo")
check("one undo takes back a change and what answered it, and sets off nothing", (total(), "Food" in paths()), (["900"], False))
do("redo")
check("and one redo does both again", (total(), "Food" in paths()), (["1250.5"], True))
do("keep-stop", "Stop running on every change"); do("undo"); do("undo")
check("stopped, it is not run", ("On every change" in status(), "runs on every change no longer" in status()), (False, False))
clip("Ann\n Bob\n Cy"); do("paste", "Paste"); do("keep:tree", "Keep the tree tidy"); time.sleep(0.3)
def ann():
    time.sleep(0.4)
    return re.findall(r' x="([^"]*)" y="([^"]*)"[^>]* data-label="(?:Ann|Bob|Cy)"', paths())
tidy = ann()
do("spread:vertical", "Spread down")
check("a tree kept tidy is laid out again when it is disturbed", (len(tidy), ann()), (3, tidy))
do("keep-stop", "Stop running on every change"); do("spread:vertical", "Spread down")
check("and left as it is put when that is stopped", ann() != tidy, True)
open(os.path.join(work, "wrong.rexx"), "w").write("SAY NOSUCH(1)\n")
answer("open", os.path.join(work, "wrong.rexx")); do("keep-script", "Run a script on every change...")
check("one that fails is not kept", ("NOSUCH" in status(), "On every change" in status()), (True, False), seen=status())
while many() > n + 7: do("undo")
open(os.path.join(work, "bad.rexx"), "w").write("a = 1\nb = a + 1 /* ask number: Sum */\nADDRESS VAECTOR 'add square 50 50 20'\n")
answer("open", os.path.join(work, "bad.rexx")); do("run-script", "Run a script...")
check("a chosen script whose ask cannot be used is not run, and says which line", ("bad.rexx is not run: line 2: ask goes after a name" in status(), many()), (True, n + 7), seen=status())

# Export as PNG, from the same form.
def png_size(name):
    data = open(os.path.join(work, name), "rb").read() if os.path.exists(os.path.join(work, name)) else b""
    return struct.unpack(">II", data[16:24]) if data[:8] == b"\x89PNG\r\n\x1a\n" and data[-8:-4] == b"IEND" else None
do("save", "Save")
page_w, page_h = (int(float(v)) for v in re.search(r'width="([\d.]+)" height="([\d.]+)"', open(status().split(": ")[0]).read()).groups())
do("select-all", "Select all"); do("export-png", "Export as PNG...")
check("Export as PNG asks what, how big and on what, the selection first when there is one",
      [form_field(l)["text"] for l in ("What", "Times its size", "Background")], ["selection", "2", "white"])
shot("export-png")
press("Cancel")
post("/canvas/%d/key?name=Escape" % MAIN); time.sleep(0.1)
do("export-png", "Export as PNG...")
check("and the page when there is none", form_field("What")["text"], "page")
fill("Times its size", "9"); press("Export")
check("a size that will not do is said, and the form stays", form_field("Times its size") is not None, True)
fill("Times its size", "1"); fill("Background", "clear")
answer("save", os.path.join(work, "whole.png")); press("Export")
check("the page is written as a PNG of its size", (png_size("whole.png"), "Exported" in status(), form_field("What")), ((page_w, page_h), True, None), seen=status())
do("export-png", "Export as PNG..."); answer("save", os.path.join(work, "bare")); press("Export")
check("a name with no ending has one put on, and this one is twice the size", png_size("bare.png"), (page_w * 2, page_h * 2))
was_png = open(os.path.join(work, "bare.png"), "rb").read()
do("export-png", "Export as PNG..."); fill("Times its size", "1"); answer("save", os.path.join(work, "bare")); press("Export")
check("but not over a file nobody was asked about", ("is there already" in status(), open(os.path.join(work, "bare.png"), "rb").read() == was_png), (True, True))
do("export-png", "Export as PNG..."); fill("What", "selection"); press("Export")
check("with nothing selected it says so", "nothing is selected" in status(), True)
do("export-png", "Export as PNG..."); press("Export")
check("and a cancelled name writes nothing", "Exported" in status(), False)

check("before the setting, the menus are in the popups style", popups_style_shows(), True, seen=(toolkit(), menus_shown(), bar_shown()))
do("set:touch", "Bigger targets, for touch")
do("set:menu-bar", "Use a menu bar")
shot("menu-bar-on")
check("the menu bar setting takes effect at once: the bar is on, the labels hidden, and it is kept",
      ("The menus are a menu bar." in status(), bar_shown() != 0, menus_shown(), "menu-bar=yes" in open(os.environ["VAECTOR_SETTINGS"]).read()), (True, True, "", True))
done()
PY
stop

# Started again, the setting has taken: the same commands are a menu bar.
start "$WORK/kept-out.svg"
python3 - "$SETTINGS" <<'PY'
import json, sys
from drive import *
up()
shot("start-3")
check("the settings file says a menu bar", "menu-bar=yes" in open(sys.argv[1]).read(), True)
check("started with the setting, the window has the bar and neither row of menus", (bar_shown() != 0, menus_shown()), (True, ""))
cell_w = lambda: entry(STRIP, "tool:select")["bounds"][2]
until(lambda: cell_w() > 36 and inside()[0])
check("and started set for touch, the icon strip is bigger, with Copy and the status line whole in the window",
      (cell_w() > 36, inside()[0]), (True, True), seen=inside()[1])
# Every menu is made twice: for the bar, and to pop up from its label. The
# bar's are the ones the bar holds.
held = json.loads(get("/menubar?window=1")).get("menus")
bar = [m for m in json.loads(get("/menus")) if held is None or m["handle"] in held]
bar = bar[::2] if held is None else bar
titles = {tuple(m["items"][:2]): m["handle"] for m in bar}
check("and the bar has the five menus, each with its commands",
      sorted(m["items"][0] for m in bar), ["Bring to front", "Circle of arrows...", "Open...", "Properties", "Undo"])
arrange = [m for m in bar if m["items"][0] == "Bring to front"][0]
check("separators and all", (len(arrange["items"]), len(arrange["separators"])), (22, 6))
edit = [m for m in bar if m["items"][0] == "Undo"][0]
view = [m for m in bar if m["items"][0] == "Properties"][0]
check("a setting that is on has a check mark on its item, and one that is off has none",
      sorted(view.get("checked", [])), ["Bigger targets, for touch", "Line up with other objects", "Show numbers", "Use a menu bar"],
      seen=view)
# kept-out.svg was saved with two objects, one of them SVG kept whole.
check("a file with SVG kept whole opens again as it was saved", status().split(": ")[1].startswith("2 shapes."), True)
do("tool:square"); click(600, 400)
check("the icon strip is there either way", "3 shapes, not saved" in status(), True)
post("/menu/%d/activate?label=Undo" % edit["handle"])
check("a menu item does what its button did", status().split(": ")[1].startswith("2 shapes"), True)
post("/menu/%d/activate?label=%s" % (view["handle"], urllib.parse.quote("Use a menu bar")))
check("and the setting is turned back from the menu, at once: the popups style is back",
      ("menu-bar=no" in open(sys.argv[1]).read(), "The menus are popup menus." in status(), popups_style_shows()), (True, True, True),
      seen=(toolkit(), menus_shown(), bar_shown(), status()))
press("Edit")
again = popped()["menu"]
check("and the labels pop their menus up again", [m for m in json.loads(get("/menus")) if m["handle"] == again][0]["items"][0], "Undo")
if toolkit() == "gtk4":
    press("Edit")    # GTK shows the menu, which would take the key that follows
post("/window/key?combo=%s" % urllib.parse.quote("Primary+Shift+M"))
check("and by a key, for a window whose menu bar does not show", "menu-bar=yes" in open(sys.argv[1]).read(), True)
done()
PY
stop

# Closed by a person, as its own close button does it: a drawing with changes
# not saved asks first. Each of these starts ends by closing.
closing() {
    start "$WORK/closing.svg"
    python3 - "$WORK/closing.svg" "$1" <<'PY'
import os, sys, urllib.error
from drive import *
saved, way = sys.argv[1], sys.argv[2]
up()
def asks(): return [b for b in buttons() if b in ("Save", "Don't save", "Cancel")]
def close():
    try: post("/window/1/close")
    except (urllib.error.URLError, ConnectionError): pass    # gone before it answered
    time.sleep(0.3)
def gone():
    for _ in range(50):
        try: get("/widgets")
        except Exception: return True
        time.sleep(0.1)
    return False
def kept(): return len(ids(open(saved).read())) if os.path.exists(saved) else 0
if way == "save":
    do("tool:square"); click(100, 100); close()
    check("closed with changes not saved, the window asks, and says of what", (asks(), saved in [w["text"] for w in widgets()]), (["Save", "Don't save", "Cancel"], True))
    shot("closing")
    close()
    check("closed again while it asks, it asks once", asks(), ["Save", "Don't save", "Cancel"])
    press("Cancel"); time.sleep(0.3)
    check("Cancel: the window stays, and nothing is saved", (asks(), "1 shapes, not saved" in status(), kept()), ([], True, 0))
    close(); press("Save")
    check("Save: it is saved, and the window closes", (gone(), kept()), (True, 1))
elif way == "lose":
    do("tool:square"); click(300, 100); close(); press("Don't save")
    check("Don't save: the window closes, and the file is as it was", (gone(), kept()), (True, 1))
elif way == "nowhere":
    # Where it is to be saved has gone: it is not closed, which would lose it.
    do("tool:square"); click(300, 100); os.remove(saved); os.mkdir(saved); close(); press("Save"); time.sleep(0.5)
    check("one that cannot be saved is not closed, and says why", ("cannot save" in status(), "2 shapes, not saved" in status()), (True, True), seen=status())
    os.rmdir(saved); close(); press("Don't save"); gone()
else:
    close()
    check("with nothing changed, it closes and asks nothing", gone(), True)
done()
PY
    stop
}
closing save
closing lose
closing unchanged
closing nowhere

# Every start is counted, whatever the ones before it did.
python3 - "$VAECTOR_TALLY" <<'PY'
import sys
rows = [tuple(int(v) for v in line.split()) for line in open(sys.argv[1]) if line.strip()]
passed = sum(r[0] for r in rows)
failed = sum(r[1] for r in rows)
broke = [i + 1 for i, r in enumerate(rows) if not r[2]]
STARTS = 7
missing = STARTS - len(rows)
if failed or broke or missing:
    print("%d checks passed, %d failed, over %d of %d starts%s" % (passed, failed, len(rows) - len(broke), STARTS,
          "; start %s did not run to its end" % ", ".join(str(b) for b in broke) if broke else ""))
    sys.exit(1)
print("all passed: Vaector's window, through aether-ui's test driver (%d checks, %d starts)" % (passed, STARTS))
PY
