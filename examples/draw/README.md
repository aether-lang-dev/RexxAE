# Draw: a drawing application that Rexx scripts

Draw is a small structured-drawing application, built with
[aether-ui](https://github.com/aether-lang-dev/aether-ui), that embeds the
compiled RexxAE library. It holds squares, circles and triangles on a canvas
and saves them as a plain text file. Rexx changes and queries the drawing
through the application's commands, as an ARexx script did PageStream's
document. The script is not stored in the drawing, and it draws nothing:
the window paints what the drawing holds.

```sh
make draw
export DRAW_KEY=$(openssl rand -hex 16)   # the key scripts in other processes use
./build/draw/draw --port:draw shapes.txt
```

The window has four buttons: Square, Circle and Triangle choose what a click
on the canvas places, and Save writes the drawing to the file named on the
command line. Drag a shape to move it. The status line says how many shapes
there are, whether they are saved, and the last thing a script said.

Beside the canvas, a panel with two tabs shows every script Draw runs, the
window's own or one sent from another process. **Script** lists each one as
it arrives, before it runs: a line typed into a session as it is, a whole
script under a heading with its lines numbered. **Trace** shows it running:
RexxAE traces it as `TRACE R` would, every clause with its line number and
the values it produced, once per pass of a loop, and Draw adds its reply to
each command or function, marked `<<<`: the RC and RESULT (or ERRORTEXT)
the script gets back. Here `add` replies with the new shape's id:

```
/* a script, on its own */
3 *-* ADDRESS DRAW
4 *-* DO i = 1 TO 4
5 *-* 'add triangle' i * 120 360 50
  >>>   "add triangle 120 360 50"
  <<< Draw: RC 0, RESULT "shape-2"
6 *-* SAY RESULT 'at' i * 120
  >>>   "shape-2 at 120"
5 *-* 'add triangle' i * 120 360 50
  >>>   "add triangle 240 360 50"
```

Both tabs number a script's lines only as wide as its longest line number
needs; RexxAE's own trace lines pad them to six places, as classic Rexx does.

A command sent with `rexx send command`, which runs no Rexx, shows as `---`.
Each tab keeps its last 500 lines, and the divider can be dragged. **Copy**
puts the showing tab's selection on the clipboard, or the whole tab when
nothing is selected (on macOS, aether-ui gives Draw no Edit menu, so
Command-C does not reach the tabs). Clicks
and drags in the window are not listed: they are not Rexx. A script's own
`TRACE` changes what the Trace tab shows from there on (`TRACE A` clauses
only, `TRACE OFF` nothing). The engine side is in the top-level README's Tracing section.

```
draw [--port:PORT] [--auth:REF] [--headless] FILE [SCRIPT.rexx]
```

## Rexx in the drawing

Scripts reach the drawing as `ADDRESS DRAW` and with two functions. The
same code serves a script run in the window and one sent from another
process ([session.ae](../remote/session.ae)).

| In a script | What happens |
|---|---|
| `'add square 120 80 40'` | A shape added: KIND, centre X and Y, SIZE. `RESULT` is its id, such as `shape-3`. |
| `'move shape-3 200 150'` | shape-3's centre moved. |
| `'resize shape-3 60'` | shape-3's size changed. |
| `'delete shape-3'` | shape-3 removed. Ids are not reused. |
| `'get shape-3'` | `RESULT` is `KIND X Y SIZE`. |
| `'count'`, `'count circle'` | `RESULT` is how many shapes, or how many of a kind. |
| `'clear'` | Every shape removed. |
| `'save'` | Draw writes the drawing to its file once the request is done. |
| `SHAPES()` | Every shape, in drawing order, as an array of `{id, kind, x, y, size}`, for `DO s OVER SHAPES()`. |
| `SHAPE(id)` | One shape as an object, or null. |
| `ADDRESS SYSTEM 'id'`, or any other environment | Refused with `RC` 13. |

A shape's id is `shape-` and the number the canvas shows on it; commands
and `SHAPE` also take the number alone (`'move 3 200 150'`).

A command the drawing refuses (no such shape, a centre off the 640 by 420
canvas, a size outside 4..400) sets `RC` 4 and `ERRORTEXT`, changes nothing,
and the script carries on. A command it does not understand is `RC` 8.
Everything else a script can call is a RexxAE builtin. The engine library
has no file, network or process access, so a script reaches the outside only
through the environment and the two functions above. A script is cancelled
after 200000 steps or 2 seconds.

[scripts/](scripts) has three:

- [row.rexx](scripts/row.rexx) adds a row of triangles and counts the shapes;
- [report.rexx](scripts/report.rexx) counts the shapes by kind with `SHAPES()`;
- [tidy.rexx](scripts/tidy.rexx) lays every shape out on a grid and saves.

## Three ways to run a script

- **In the window.** `./build/draw/draw shapes.txt examples/draw/scripts/row.rexx`
  runs the script once the window is up. What it says goes to stdout and the
  status line.
- **Sent from another process.** Draw listens on 127.0.0.1 at
  `--port:PORT`: a number, or a name made a number by the port-calculator
  formula (`PORT_FOR`), `draw` (40406) when not given. Every frame is sealed
  with a key: the one `--auth:REF` names, or without it the port's name,
  so `--port:draw` reads `DRAW_KEY`. Its status line says where it
  listens, or why it does not. `rexx send` in
  [examples/remote](../remote/README.md) sends it Rexx:
  ```sh
  ./build/rexx send --port:draw examples/draw/scripts/report.rexx
  ./build/rexx send --port:draw command 'add circle 320 200 30'
  ./build/rexx send --port:draw repl     # a prompt: Rexx line by line, one session
  ```
- **Run in another process, reaching Draw.** `./build/rexx SCRIPT` runs a
  script on RexxAE there; the script names Draw with
  `ADDRESS "port:draw" AUTH "draw" AS DRAW`.

`--headless` serves other processes with no window, until it is stopped;
the process tests use it.

## The saved file

One shape a line, in drawing order: `KIND X Y SIZE`, the centre then the
size. Blank lines and lines starting with `#` are ignored, and shapes are
numbered afresh when a file is read.

```
square 120 80 40
circle 200 150 30
triangle 300 100 50
```

## Building and testing

`make draw` needs an aether-ui checkout, beside this one by default
(`UI_DIR=/path/to/aether-ui` for another). It is the only part of RexxAE
that does. `import ui` brings aether-ui's native backend for this OS with
it (aether-ui fa1223f9 or later, on Aether 0.1007.0 or later), so the build
is one `ae build draw.ae --lib <aether-ui>`, with no backend files or flags.

- [tests/test_draw_doc.ae](../../tests/test_draw_doc.ae): the drawing
  itself, its commands, its file and hit-testing, with no window or Rexx.
- `make remote-test`: those specs, the remote session specs, and the
  process tests with Draw headless
  ([tools/test_remote.sh](../../tools/test_remote.sh)).
- The window: build with `AETHER_UI_WITH_DRIVER=1 make -B draw` (the
  Makefile turns that into `-DAETHER_UI_WITH_DRIVER`) and run with
  `AETHER_UI_TEST_PORT=9222`; aether-ui's test driver then clicks the
  buttons and canvas (`POST /widget/{id}/click`,
  `POST /canvas/1/click?x=&y=`), reads widgets (`GET /widgets`) and takes
  `GET /screenshot`.

| File | What it is |
|---|---|
| [draw.ae](draw.ae) | The application: the window, the pointer, Save, the in-app script and the remote listener's turn every 20 ms. |
| [doc.ae](doc.ae) | The drawing: shapes, commands, the saved text. Knows nothing of windows, sockets or Rexx. |
