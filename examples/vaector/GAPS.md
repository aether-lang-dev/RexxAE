# Vaector: gaps

What Vaector lacks as a diagramming tool that Rexx scripts, and what of it has
not been checked where. Add a gap when one is found; take it out in the change
that closes it. [README.md](README.md) says what Vaector does, and git what was
closed. Toolchain and aether-ui issues are in
[docs/aether-issues.md](../../docs/aether-issues.md).

Last gone through: 2027-01-02, Aether 0.1061.0 and aether-ui 243b42a.

## Not verified

On Windows and macOS nothing since b3c6a72 (round 10, 2026-12-29) has run.

- **Both, the layout first.** The canvas was squeezed to 200 on Windows, and on
  macOS did not take what a bigger window gives; changed since. Also on macOS:
  the Objects tab's label blank, a form cut off at its right edge with its
  first value not showing, the colour buttons cut off. On Windows, a window
  set for touch 15 too short for its status line.
- **Both, what is newer:** the Icons tab's HTTPS, an icon dragged to the page,
  trees, writing in place, Export as PNG, a script run on every change, locking
  and flipping, and what rests on the system's fonts (widths, faces, italics,
  turned text).
- **Both, by hand:** the buttons beside a properties field stay while pressed;
  a field written in place has the keyboard after a real double click and from
  the Edit menu. On Windows, the settings overlay.
- **macOS, by hand:** the window test whole; popup menus; a script's form;
  Command for cut, copy, paste and for letting go of snapping, and Command-C in
  the Script and Trace tabs; a trackpad's pan and pinch; a Retina display;
  VoiceOver reading and pressing the icon strip, the Objects table and the icons.
- **Touch** (the Chromebook): an on-screen keyboard comes up with a field and
  does not cover it. A second finger in the middle of a drag did nothing there
  (2027-01-02); with GTK's browser display and two emulated fingers it gives
  up the drag and zooms, so what differs is not known.
- **Closing with changes not saved**, by the window's own button, on a Mac (Quit
  too), Windows and a Chromebook.
- **`rexx mcp` with an agent's own program**, Claude Desktop or the like. The
  official Python SDK's client works it on Linux.
- **The engine:** `make parity` on Windows and Ubuntu 22.04 (no node),
  `make memcheck` but on Ubuntu (no Valgrind that runs), `make asan` on
  Windows (MinGW has no sanitizer).

## Drawing

- Gradients of more than two colours, and round ones. (An opened SVG's are kept.)
- A hand-drawn line smoothed into curves; it is a polyline.
- A path's points added and taken away; they are only moved.
- Faces by name: there are three families. Words of several looks in one
  object, but those kept whole from an SVG.
- Kept from an SVG and not painted: miter limits and `marker-mid`, which AeVG
  has; `vector-effect`, `paint-order`, a marker in its line's colour, stretched
  and vertical words, a `<foreignObject>` and motion, which it has not. Not kept: comments. Not applied:
  style rules but for a tag, a class or an id.
- Connectors to a turned object's outline, not its box; connectors that keep
  off each other; a different mark at each end, and hollow ones.

## Editing

- A pointer that shows what a handle does, and the size or angle said while
  one is dragged.
- A turned object sized with others is sized in its own directions; a true fit
  would shear it. Moving a point of one makes its angle read 0.
- Guides a person places, rulers, and a grid of another size than 10.
- Snapping to equal gaps, and to a turned object's own angles and middles.
- Layers by name. Order and groups stand in.
- A layout for a graph: a ring is laid out as a tree, and a tree wider than the
  largest page (4000) is refused.

## The window

- The icon strip, the Objects table and the icons by keyboard and screen reader.
  What is in them is said (`names.ae`), and aether-ui tells a screen reader on
  macOS only. What is on the page is not said.
- Zoom to the selection.
- The buttons beside a field held down to go on stepping, as one step for undo;
  a picker for a colour.
- A label written on more than one line, and in the drawing's own letters.
- Icons: a word with a letter wrong finds nothing; no size or colour chosen
  before one is placed; none fetched behind a proxy.

## Files

- Export as PDF; a PNG exported by a script, or bigger than 4000 either way.
- More than one page.

## Rexx

- A script asking for anything once it is running, or told what changed when
  run on a change.
- The view from a script: zoom, pan, fit.
- Accented letters in `ring.rexx`: the engine's SUBSTR refuses them.
- MCP over HTTP. Not wanted yet (Paul, 2026-12-29).

By design, not gaps: the file is the application's, so a script does not open,
save or export; and the plain text format holds four kinds of shape.
