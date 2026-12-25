# Draw: a diagramming application that Rexx scripts

Draw is a vector diagramming tool, built with
[aether-ui](https://github.com/aether-lang-dev/aether-ui) and painted with
its vector graphics, AeVG, that embeds the compiled RexxAE library. It
holds shapes, lines, paths, text, connectors that follow the shapes they
join, and groups, kept back to front, and saves them as SVG. Rexx changes
and queries the drawing through the application's commands, as an ARexx
script did PageStream's document. The script is not stored in the drawing,
and it draws nothing: the window paints what the drawing holds.

```sh
make draw
export DRAW_KEY=$(openssl rand -hex 16)   # the key scripts in other processes use
./build/draw/draw --port:draw flow.svg examples/draw/scripts/flowchart.rexx
```

```
draw [--port:PORT] [--auth:REF] [--headless] FILE [SCRIPT.rexx]
```

`FILE` is read if it is there and written by Save; **Open** and **Save as**
change which file that is. Any SVG file can be
opened; [what comes in](#svg) is below.

## The window

| Row | Buttons |
|---|---|
| What the pointer does | **Select**; **Square Circle Triangle Diamond Rect Ellipse**; **Line**, **Text**, **Connect**; **Elbow** switches new and selected connectors between a straight route and a right-angled one. |
| What is done to the selection | **Undo Redo** (Ctrl+Z, Ctrl+Shift+Z), **Delete**, **Duplicate** (Ctrl+D), **Front Forward Backward Back**, **Group Ungroup** (Ctrl+G, Ctrl+Shift+G), **Turn** (15 degrees), **Save** (Ctrl+S), **Save as**, **Open**, **Export** (the selection alone, to an SVG file of its own). |
| Lining up and looking | **Left Center Right Top Middle Bottom** align; **Spread across**, **Spread down** space centres evenly; **All** selects everything; **Ids** shows or hides each object's number; **Smaller Larger Fit** zoom. |
| Paint | **Fill/Stroke** chooses which the colour buttons set; nine colours and **None**; **Thinner Thicker**; **Arrow** steps a line's or connector's arrow heads through end, both, start, none; the field sets the selection's label (a text's words) on Return. |

With **Select**, press an object to select it and drag to move it; a
member of a group selects the group. Drag on empty canvas for a band that
selects what it touches. One selected object shows a handle at its bottom
right: drag it to resize. With a shape tool, a click places a shape of
the usual size and a drag draws one from corner to corner; pressing an
existing object moves it instead. **Line** is a drag, **Text** a click,
**Connect** a drag from one object to another. Each gesture, and each
button, is one step for Undo (100 are kept).

**Open** reads another file, which becomes the one Save writes; a file
that is not a drawing is refused and the drawing left as it was, and the
steps kept for Undo are dropped, being another drawing's. **Save as**
writes under a new name, SVG for `.svg` and the plain text format
otherwise. **Export** writes the selection alone as SVG, a connector only
with both the objects it joins, and leaves the application's file alone.

The status line says how many objects there are, whether they are saved,
the tool, how many are selected, and the last thing a script or the
drawing said (why a button did nothing, what an opened SVG left out).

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

## Rexx in the drawing

Scripts reach the drawing as `ADDRESS DRAW` and with four functions. The
same code serves a script run in the window and one sent from another
process ([session.ae](../remote/session.ae)); the commands are
[command.ae](command.ae).

| In a script | What happens |
|---|---|
| `'add square 120 80 40'` | A square, circle, triangle or diamond: centre X and Y, SIZE. `RESULT` is its id, such as `shape-3`. |
| `'add rect 10 20 100 50'` | A rect: left, top, width, height. |
| `'add ellipse 300 200 60 30'` | An ellipse: centre and radii. |
| `'add line 10 10 110 60'`, `'add polyline X Y X Y ...'`, `'add polygon X Y X Y X Y ...'` | Lines through points. |
| `'add path M 10 200 C 40 150 80 250 110 200 Z'` | A path: SVG's absolute `M L C Q Z`, each with its letter. |
| `'add text 200 300 Hello, world'` | Text, its left and top at X Y. |
| `'connect shape-1 shape-2'`, `'connect 1 2 elbow'` | A connector between two objects, from edge to edge. It follows them, and goes when one of them is deleted. |
| `'move shape-3 200 150'`, `'nudge shape-3 10 -5'` | Its centre moved to X Y, or by DX DY. A group moves with its members. |
| `'resize shape-3 60'`, `'resize shape-3 120 60'` | One size both ways, or a width and height, about its centre. |
| `'rotate shape-3 45'` | Turned to that many degrees clockwise about its centre. |
| `'set shape-3 fill #ff8800'` | A property set: `fill` and `stroke` (`none`, `#rgb`, `#rrggbb` or a colour name), `width`, `opacity` (0..1), `text` (a label on a box or connector, a text's words), `font`, `rx` (rounded corners), `arrow` (`none start end both`), `route` (`straight elbow`), `angle`. |
| `'get shape-3'` | `RESULT` is `KIND X Y SIZE`, or `KIND X Y W H` when it is not one size both ways. |
| `'get shape-3 fill'` | One property; beside those `set` takes: `kind x y w h size bounds z parent from to points d`. |
| `'delete shape-3'`, `'duplicate shape-3'`, `'duplicate 3 40 0'` | Removed; copied (20 down and right, or by DX DY; `RESULT` is the copy). A group goes, and is copied, with its members. |
| `'front 3'`, `'back 3'`, `'forward 3'`, `'backward 3'` | Its place back to front: all the way, or past one neighbour. A group's member moves among the members. |
| `'group 1 2 4'`, `'ungroup 5'` | A group of objects (`RESULT` is its id); dissolved again. Groups nest. |
| `'align left 1 2 3'` | `left right top bottom center middle`, to the box around them. |
| `'distribute horizontal 1 2 3'` | Centres evenly spaced, `horizontal` or `vertical`. |
| `'select 1 3'`, `'select all'`, `'select none'`, `'selection'` | The window's selection, set and read. |
| `'ids'`, `'count'`, `'count circle'` | Every id, back to front; how many objects, or of one kind. |
| `'at 110 110'` | `RESULT` is the front-most object at that point, or nothing. |
| `'bounds'`, `'bounds 3'`, `'page'`, `'page 800 600'` | The box around everything, or one object; the page's size, read or set. |
| `'undo'`, `'redo'` | One command (or one of the window's gestures) at a time. |
| `'clear'`, `'save'` | Everything removed; Draw writes the drawing to its file once the request is done. |
| `SHAPES()` | Every object, back to front, as an array of `{id, kind, x, y, size, w, h, z, fill, stroke, width, opacity, angle}`, with `text`, `parent`, `from`, `to`, `route`, `arrow` and `selected` where they apply, for `DO s OVER SHAPES()`. |
| `SHAPE(id)` | One object, or null. |
| `SELECTION()` | The selected objects' ids, as an array. |
| `SVG()`, `SVG('selection')` | The drawing as SVG text; the selected objects alone, on a page that just holds them (empty when nothing is selected). |
| `ADDRESS SYSTEM 'id'`, or any other environment | Refused with `RC` 13. |

An object's id is `shape-` and the number the canvas shows on it; commands
and `SHAPE` also take the number alone (`'move 3 200 150'`). Ids are not
reused, except that undoing an `add` frees its number.

A command the drawing refuses (no such shape, a centre off the page, a
size outside its limits, a connector to itself) sets `RC` 4 and
`ERRORTEXT`, changes nothing, and the script carries on. A command it does
not understand is `RC` 8. The page is 640 by 420 until `page` or an opened
SVG says otherwise; a square's, circle's, triangle's or diamond's one size
is 4..400, other widths and heights 1..4000. Everything else a script can
call is a RexxAE builtin. The engine library has no file, network or
process access, so a script reaches the outside only through the
environment and the functions above: `SVG()` hands it text, and the file
stays the application's. A script is cancelled after 200000 steps or
2 seconds.

[scripts/](scripts) has five:

- [flowchart.rexx](scripts/flowchart.rexx) draws labelled boxes, connects and groups them, and saves;
- [row.rexx](scripts/row.rexx) adds a row of triangles and counts the shapes;
- [report.rexx](scripts/report.rexx) counts the shapes by kind with `SHAPES()`;
- [tidy.rexx](scripts/tidy.rexx) lays every shape out on a grid and saves;
- [scarlet.rexx](scripts/scarlet.rexx) turns every fill near pure red
  scarlet in one pipe, `SHAPES() |> ARRAY_FILTER(NEAR_RED) |> ARRAY_MAP(SCARLET)`,
  with internal routines as the filter and the painter (its comment says
  where it draws the line: red 192 or more, green and blue 80 or less), and
  says how many it changed.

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

## SVG

A file named `.svg` is saved as SVG 1.1 that any viewer shows
([svgout.ae](svgout.ae)): a `rect`, `ellipse`, `polygon`, `line`,
`polyline`, `path` or `text` for each object, a `<g>` for each group, a
turn as `transform="rotate(...)"`. What SVG has no word for rides in
`data-` attributes (`data-kind`, `data-label`, a connector's `data-from`,
`data-to`, `data-route`, `data-arrow`), and what Draw draws for another
object (its label, an arrow head) is marked `data-part-of`, so the file
reads back as the drawing it was, connectors still joined. Objects are
numbered afresh, in the file's order, when a file is read.

Any other SVG is read ([svgin.ae](svgin.ae)) with aether-ui's own SVG
parser, path normalizer and transform parser, the front of its SVG loader;
where that loader paints the elements, Draw makes objects of them:

- `rect`, `circle`, `ellipse`, `line`, `polyline`, `polygon`, `path` and
  `text` each become an object; a `<g>` holding two or more becomes a group;
- any path, relative commands and arcs included, comes down to `M L C Z`;
- `transform` is applied: a moved, scaled or turned shape stays a shape
  (the turn becomes its angle), a skewed or flipped one becomes a path;
- `fill`, `stroke`, `stroke-width` and `opacity` are read as attributes or
  from `style="..."`, and inherited from groups; the `viewBox` is fitted
  to the page.

Not kept, and said on stderr and the status line when a file has them
(`left out: 2 image, 1 use`): gradients and patterns (painted grey),
`<use>`, `<image>`, clipping, masks, filters, `<style>` sheets and text on
a path. Stroke dashes, caps and joins, fill rules and fonts are not kept
either, without a note. A text's box is estimated, since the drawing
cannot measure a font, and a text's own words come before its `<tspan>`s'.

## The plain text file

A file not named `.svg` is read and written in the format Draw had before
SVG, one shape a line, back to front: `KIND X Y SIZE`, the centre then
the size, for squares, circles, triangles and diamonds. Blank lines and
lines starting with `#` are ignored. Save refuses, and says which object
is in the way, when the drawing holds anything that format does not.

```
square 120 80 40
circle 200 150 30
triangle 300 100 50
```

## Limits

Not in this version: multi-select by shift-click (use a band, or **All**),
editing a path's or polygon's points with the pointer, freehand drawing,
panning (zoom is about the page's centre), dashed strokes, gradients,
images, and layers by name (the back-to-front order and groups stand in).
**Open** with changes not saved asks by being pressed twice, not with a
dialog. Connectors are attached to objects, not to chosen points
on them, and take the box of a turned object, not its outline.

## Building and testing

`make draw` needs an aether-ui checkout, beside this one by default
(`UI_DIR=/path/to/aether-ui` for another). It is the only part of RexxAE
that does. `import ui` brings aether-ui's native backend for this OS with
it (aether-ui fa1223f9 or later, on Aether 0.1007.0 or later), so the build
is one `ae build draw.ae --lib <aether-ui>`, with no backend files or flags.

- [tests/test_draw_doc.ae](../../tests/test_draw_doc.ae): the drawing and
  its commands, with no window or Rexx.
- [tests/test_draw_pointer.ae](../../tests/test_draw_pointer.ae): the
  pointer's gestures and the buttons' actions, with no window.
- [tests/test_draw_svg.ae](../../tests/test_draw_svg.ae): SVG written, read
  back, and read from other tools' files. Needs aether-ui on the module
  path, as the next does; neither needs a display.
- [tests/test_draw_paint.ae](../../tests/test_draw_paint.ae): the pixels a
  drawing is painted as, on a windowless AeVG surface.
- `make remote-test`: those specs, the remote session specs, and the
  process tests with Draw headless
  ([tools/test_remote.sh](../../tools/test_remote.sh)).
- `make draw-window-test`: the window itself, on a virtual display on
  Linux (`xvfb-run`) and the real one on macOS and Windows, through
  aether-ui's test driver: buttons pressed, shapes
  placed, dragged, connected, grouped and undone, and the saved SVG read
  back; then Open, Save as and Export, their file dialogs answered by the
  driver (`AETHER_UI_HEADLESS=1`, `POST /prompts/answer?kind=open|save&value=PATH`) ([tools/test_draw_window.sh](../../tools/test_draw_window.sh)).
  It rebuilds Draw with `AETHER_UI_WITH_DRIVER=1`; by hand, run that
  build with `AETHER_UI_TEST_PORT=9222` and use `POST /widget/{id}/click`,
  `POST /canvas/1/click|move|release?x=&y=`, `GET /widgets` and
  `GET /screenshot`.

| File | What it is |
|---|---|
| [draw.ae](draw.ae) | The application: the window, its buttons, the file, the in-app script and the remote listener's turn every 20 ms. |
| [doc.ae](doc.ae) | The drawing: objects, their order, groups, connectors, the selection, undo. Knows nothing of windows, sockets, SVG or Rexx. |
| [geom.ae](geom.ae) | Plain geometry and number text. |
| [command.ae](command.ae) | The command language `ADDRESS DRAW` speaks. |
| [pointer.ae](pointer.ae), [edit.ae](edit.ae) | What a press, drag and release do; what the buttons do to the selection. |
| [paint.ae](paint.ae) | The drawing painted as AeVG shapes. |
| [svgout.ae](svgout.ae), [svgin.ae](svgin.ae) | SVG written; SVG read, on AeVG's parser. |
