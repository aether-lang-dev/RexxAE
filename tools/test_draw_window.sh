#!/bin/sh
# Draw's window, driven as a person would: buttons pressed and the canvas
# clicked and dragged through aether-ui's test driver, on a virtual
# display, then the saved SVG read back. Needs Draw built with the driver
# (`make draw-window-test` does that), xvfb-run and python3.
#   tools/test_draw_window.sh build/draw/draw
# Exits 3 when it cannot run here, non-zero if any check differs.
set -u
APP_ARG="${1:-build/draw/draw}"
APP="$(cd "$(dirname "$APP_ARG")" && pwd)/$(basename "$APP_ARG")"
[ -x "$APP" ] || { echo "run 'make draw-window-test'"; exit 2; }
command -v xvfb-run >/dev/null 2>&1 || { echo "skipped: no xvfb-run here"; exit 3; }
command -v python3 >/dev/null 2>&1 || { echo "skipped: no python3 here"; exit 3; }

WORK="$(mktemp -d)"
HOME="$WORK"
export HOME
DRAW_KEY="a-key-for-the-window-test-$$"
export DRAW_KEY
PORT="${AETHER_UI_DRIVER_PORT:-9222}"
AETHER_UI_TEST_PORT="$PORT" xvfb-run -a -s "-screen 0 1280x900x24" \
    "$APP" --port:"rexxae-window-test-$$" --auth:draw "$WORK/pic.svg" > "$WORK/app.log" 2>&1 &
APP_PID=$!
# xvfb-run is what $! names; Draw is its child, found by this run's port name.
trap 'pkill -f "port:rexxae-window-test-$$" 2>/dev/null; kill "$APP_PID" 2>/dev/null; wait "$APP_PID" 2>/dev/null; rm -rf "$WORK"' EXIT

python3 - "$PORT" "$WORK/pic.svg" <<'PY'
import json, re, sys, time, urllib.request
base = "http://127.0.0.1:%s" % sys.argv[1]
saved = sys.argv[2]

def get(path):
    return urllib.request.urlopen(base + path, timeout=10).read()

def post(path):
    req = urllib.request.Request(base + path, method="POST", data=b"")
    return urllib.request.urlopen(req, timeout=10).read().decode()

for _ in range(100):
    try:
        get("/widgets"); break
    except Exception:
        time.sleep(0.1)
else:
    print("FAIL: Draw's window did not come up"); sys.exit(1)

def widgets():
    return json.loads(get("/widgets"))

def press(label):
    for w in widgets():
        if w["type"] == "button" and w["text"] == label:
            return post("/widget/%d/click" % w["id"])
    raise SystemExit("FAIL: no button %r" % label)

def canvas(what, x, y):
    return post("/canvas/1/%s?x=%s&y=%s" % (what, x, y))

def click(x, y):
    canvas("click", x, y); canvas("release", x, y)

def drag(x0, y0, x1, y1):
    canvas("click", x0, y0)
    canvas("move", (x0 + x1) / 2, (y0 + y1) / 2)
    canvas("move", x1, y1)
    canvas("release", x1, y1)

def status():
    return [w["text"] for w in widgets() if w["type"] == "text" and ".svg:" in w["text"]][0]

def file():
    press("Save")
    return open(saved).read()

def ids(svg):
    return re.findall(r'<\w+ id="shape-(\d+)" data-kind="(\w+)"', svg) + re.findall(r'<g id="shape-(\d+)"()', svg)

fails = 0
def check(name, got, want):
    global fails
    if got == want:
        print("  ok    " + name)
    else:
        fails += 1
        print("  FAIL  %s\n        wanted: %r\n        got:    %r" % (name, want, got))

# The canvas is 640 by 420 page units; the driver's points are in its
# pixels, so scale by what it is showing.
cv = [w for w in widgets() if w["type"] == "canvas"][0]
k = min(cv["w"] / 640.0, cv["h"] / 420.0)
ox = (cv["w"] - 640 * k) / 2
oy = (cv["h"] - 420 * k) / 2
def at(x, y): return (ox + x * k, oy + y * k)

press("Square"); click(*at(100, 100))
press("Circle"); click(*at(300, 100))
svg = file()
check("a click with a shape tool places that shape", [kind for _, kind in ids(svg)], ["square", "circle"])
check("the status line counts them and says what is selected", ("2 shapes." in status(), "1 selected" in status()), (True, True))

press("Rect"); drag(*at(400, 250), *at(520, 310))
svg = file()
check("a drag draws a rect from corner to corner", 'data-kind="rect" x="400" y="250" width="120" height="60"' in svg, True)

press("Select"); drag(*at(100, 100), *at(150, 200))
svg = file()
check("a drag with Select moves what is pressed", '<rect id="shape-1" data-kind="square" x="120" y="170"' in svg, True)

press("Connect"); drag(*at(150, 200), *at(300, 100))
svg = file()
check("a drag with Connect joins two shapes", 'data-kind="connector" data-from="shape-1" data-to="shape-2"' in svg, True)
press("Select"); drag(*at(300, 100), *at(300, 300))
svg2 = file()
m1 = re.search(r'data-route="straight" d="([^"]+)"', svg).group(1)
m2 = re.search(r'data-route="straight" d="([^"]+)"', svg2).group(1)
check("the connector follows a shape that is moved", m1 != m2, True)

press("Red")
check("a colour button paints the selection", '<ellipse id="shape-2" data-kind="circle" cx="300" cy="300" rx="30" ry="30" fill="#ef4444"' in file(), True)
press("Undo")
check("Undo takes the colour back", 'cx="300" cy="300" rx="30" ry="30" fill="#f07333"' in file(), True)
press("Redo")
check("Redo paints it again", 'fill="#ef4444"' in file(), True)

press("Back")
check("Back sends the selection behind everything", [n for n, _ in ids(file())][0], "2")
press("Front")
check("Front brings it before everything", [n for n, kind in ids(file()) if kind][-1], "2")

drag(*at(60, 60), *at(330, 330))     # a band around the square and the circle
press("Group")
svg = file()
check("a band selects what it touches, and Group groups it", ('<g id="shape-5">' in svg, "1 selected" in status()), (True, True))
drag(*at(150, 200), *at(170, 220))
svg = file()
check("dragging a member moves its whole group", ('x="140" y="190"' in svg, 'cx="320" cy="320"' in svg), (True, True))
press("Ungroup")
check("Ungroup dissolves it and selects its members, the connector among them", ("<g id=" in file(), "3 selected" in status()), (False, True))

press("Delete")
check("Delete removes the selection, and the connector that joined it", [kind for _, kind in ids(file())], ["rect"])
press("Undo")
check("and Undo brings all three back", sorted(kind for _, kind in ids(file())), ["circle", "connector", "rect", "square"])

shot = get("/screenshot")
check("the window paints: a screenshot is a PNG of some size", (shot[:8] == b"\x89PNG\r\n\x1a\n", len(shot) > 5000), (True, True))
if fails:
    print("%d failed" % fails); sys.exit(1)
print("all passed: Draw's window, through aether-ui's test driver")
PY
