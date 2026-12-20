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
./build/draw/draw shapes.txt
```

The window has four buttons: Square, Circle and Triangle choose what a click
on the canvas places, and Save writes the drawing to the file named on the
command line. Drag a shape to move it. The status line says how many shapes
there are, whether they are saved, and the last thing a script said.

```
draw FILE [SCRIPT.rexx] [--port PORT_OR_NAME --auth KEY_REFERENCE] [--headless]
```

## Rexx in the drawing

Scripts reach the drawing as `ADDRESS CANVAS` and with two functions. The
same code serves a script run in the window and one sent from another
process ([session.ae](../remote/session.ae)).

| In a script | What happens |
|---|---|
| `'add square 120 80 40'` | A shape added: KIND, centre X and Y, SIZE. `RESULT` is its number. |
| `'move 3 200 150'` | Shape 3's centre moved. |
| `'resize 3 60'` | Shape 3's size changed. |
| `'delete 3'` | Shape 3 removed. Numbers are not reused. |
| `'get 3'` | `RESULT` is `KIND X Y SIZE`. |
| `'count'`, `'count circle'` | `RESULT` is how many shapes, or how many of a kind. |
| `'clear'` | Every shape removed. |
| `'save'` | Draw writes the drawing to its file once the request is done. |
| `SHAPES()` | Every shape, in drawing order, as an array of `{id, kind, x, y, size}`, for `DO s OVER SHAPES()`. |
| `SHAPE(n)` | One shape as an object, or null. |
| `ADDRESS SYSTEM 'id'`, or any other environment | Refused with `RC` 13. |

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
- **From another process, by name.** While it runs, Draw listens on a port
  the operating system picks and writes the port and a fresh key to a
  courier file only this user can read. `send` and `drive` in
  [examples/remote](../remote/README.md) find it there by its name, `Draw`:
  ```sh
  ./build/remote/send run examples/draw/scripts/report.rexx
  ./build/remote/send command 'add circle 320 200 30'
  ```
- **From another process, at a port.** `--port draw --auth draw` makes it
  listen on 40406 (`PORT_FOR('draw')`) with the key that `DRAW_KEY` holds;
  a script in `drive` then says `ADDRESS "port:draw" AUTH "draw" AS CANVAS`.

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
that does, and the checkout must have `tools/ui-flags` (aether-ui 2fc71537
or later). The Makefile asks `ui-flags` for this OS's backend sources and
passes them to `ae build` with `--extra`. It also asks for the compile and
link flags, which reach the compiler through [aether.toml](aether.toml); the
build runs from this folder so that the file is read.

- [tests/test_draw_doc.ae](../../tests/test_draw_doc.ae): the drawing
  itself, its commands, its file and hit-testing, with no window or Rexx.
- `make remote-test`: those specs, the remote session specs, and the
  process tests with Draw headless
  ([tools/test_remote.sh](../../tools/test_remote.sh)).
- The window: build with `AETHER_UI_WITH_DRIVER=1 make -B draw` and run with
  `AETHER_UI_TEST_PORT=9222`; aether-ui's test driver then clicks the
  buttons and canvas (`POST /widget/{id}/click`,
  `POST /canvas/1/click?x=&y=`), reads widgets (`GET /widgets`) and takes
  `GET /screenshot`.

| File | What it is |
|---|---|
| [draw.ae](draw.ae) | The application: the window, the pointer, Save, the in-app script and the remote listener's turn every 20 ms. |
| [doc.ae](doc.ae) | The drawing: shapes, commands, the saved text. Knows nothing of windows, sockets or Rexx. |
| [aether.toml](aether.toml) | Passes on the compile and link flags that aether-ui's `ui-flags` gives the Makefile. |
