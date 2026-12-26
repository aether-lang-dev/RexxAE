# Draw: gaps

What Draw lacks, as a vector diagramming tool that Rexx scripts, and what
of it has not been checked where. Tick an item in the change that closes
it, and move it to Closed with the pull request; add one when a gap is
found. [README.md](README.md) says what Draw does; its Limits section keeps
only how present features behave. Toolchain and aether-ui issues are in
[docs/aether-issues.md](../../docs/aether-issues.md).

Last gone through: 2026-12-26, RexxAE main `3afd83e`.

## Waiting on aether-ui

- [ ] **Place an image.** AeVG's SVG loader draws no `<image>`, so one
  would not be seen once placed; an `<image>` in an opened SVG is kept and
  saved but shows an empty box. (aether-issues: "AeVG's SVG loader draws
  no `<image>`".)
- [ ] **Canvas hooks that hear touch.** Draw works around it with the drag
  gesture and its own double tap; a drag called off by a second finger is
  inferred from the pinch, not told. (aether-issues: "a canvas's pointer
  hooks hear a mouse only".)
- [ ] **A text's true box.** The drawing estimates it, having no font
  metrics without a toolkit; selection frames and connectors to text use
  the estimate.

## Not verified

- [ ] **Touch under a real finger.** Driven through aether-ui's test
  driver on GTK only. The case to try: a pinch must give up the first
  finger's drag, not leave a small shape or a nudged object.
- [ ] **macOS and Windows since pull request 5.** Dashes, the live
  menu-bar switch, touch, the pen and hand, gradients, several rows dragged
  and Aether 0.1034.0 have run on Linux (Ubuntu 24.04, GTK 4.14) only.
- [ ] **Three Windows fixes never run on Windows:** the resource-cleanup
  test looking in the runtime's DLL, the courier's backslash paths, and
  the menu bar without its timer.
- [ ] **By hand on macOS:** the system menu bar, canvas keyboard focus, a
  trackpad's pan and pinch, a Retina display.

## Drawing

- [ ] Gradients of more than two colours, and round ones. (Those in an
  opened SVG are kept whole.)
- [ ] A hand-drawn line smoothed into curves; today it is a polyline.
- [ ] A path's points added and taken away; today they are only moved.
- [ ] Text edited in place on the canvas; today it is typed in the
  properties overlay.
- [ ] Font family, weight and slant. Stroke caps and joins, and fill
  rules. All are dropped, without a note, from shapes read as editable.
- [ ] `<style>` sheets applied to editable shapes, not only inside objects
  kept whole.
- [ ] Text on a path (left out on opening, and said).
- [ ] Arrow heads of more than one style.
- [ ] Connectors joined at any point along a side, and to a turned
  object's outline, not its box.

## Editing

- [ ] Cut, copy and paste, within Draw and through the clipboard. There is
  only duplicate.
- [ ] Flip and mirror.
- [ ] A handle on the canvas to turn an object; today it is the Arrange
  menu or the angle field.
- [ ] Resize from any corner or side, and of several objects at once;
  today one handle, bottom right, on one object.
- [ ] Snapping, a grid, guides and rulers.
- [ ] Locking and hiding objects.
- [ ] Layers by name. The back-to-front order and groups stand in.
- [ ] Moving one point of a turned shape keeps its angle; today the turn
  goes into the points and the angle reads 0.
- [ ] Adding to the selection by touch with no keyboard (shift is the only
  way; a band or Select all stand in).

## The window

- [ ] Names and labels edited in the Objects table itself; today the
  properties overlay, a double click away.
- [ ] A dialog asking about unsaved changes on Open; today it is asked by
  being asked twice.
- [ ] The icon strip reachable by keyboard and screen reader. It is one
  picture; the menus and shortcuts are the way in.
- [ ] Zoom to the selection.
- [ ] An Edit menu on macOS, so Command-C reaches the Script and Trace
  tabs (aether-ui gives the application none).

## Files

- [ ] Export as PNG or PDF. SVG only.
- [ ] More than one page.
- [ ] Gradients, images and curves in the plain text format: by design it
  holds four kinds of shape, and Save refuses anything else.

## Rexx

- [ ] The view from a script: zoom, pan, fit. They are the window's alone.
- [ ] Open, Save as and Export from a script. By design the file is the
  application's and a script is handed text (`SVG()`); listed so that the
  decision is visible, not as work agreed.
- [ ] A script told of what the person does (a selection changed, an
  object moved). Scripts run when started and are not called back.
- [ ] New engine grammar for Draw. Asked about on 2026-12-25 and not
  answered: only Draw's command language has grown; `src/` is untouched.

## Closed

- [x] SVG opened and saved, shapes, lines, paths, text, connectors,
  groups, back-to-front order, Rexx commands and queries (pull request 1)
- [x] Open, Save as, Export, `SVG('selection')` (2)
- [x] AeVG icon strip, menu bar or popups by setting, centred drawing,
  shift-click selection, line ends, properties overlay, enduring ids,
  the Objects table with drag and drop (3)
- [x] SVG the drawing has no words for kept whole, keys on the canvas,
  point editing, connector sides (4)
- [x] Points added and removed by double click, pan and zoom,
  group-inherited gradients kept whole (5)
- [x] Windows harness and menu bar, `<use>` order, Shift with the wheel (6)
- [x] Dashed strokes, the menu bar switched at once (7)
- [x] Touch, the pen, the hand that drags the page, two-colour gradients,
  several rows dragged at once (8)
