# Vaector: gaps

What Vaector lacks, as a vector diagramming tool that Rexx scripts, and what
of it has not been checked where. Tick an item in the change that closes
it, and move it to Closed with the pull request; add one when a gap is
found. [README.md](README.md) says what Vaector does; its Limits section keeps
only how present features behave. Toolchain and aether-ui issues are in
[docs/aether-issues.md](../../docs/aether-issues.md).

Last gone through: 2026-12-26, RexxAE main `6d5385c` and the change after it.

## Waiting on aether-ui

- [ ] **A text's true box.** The drawing estimates it, having no font
  metrics without a toolkit; selection frames and connectors to text use
  the estimate.
- [ ] **Two Win32 reports aether-ui could not reproduce:** the properties
  overlay not painting, and a popup's buttons not all repainting. A
  screenshot from the collaborator's next round settles each.
- [ ] **A clipped, masked or filtered image.** AeVG's loader paints an
  `<image>` but not those on one.

## Not verified

- [ ] **Touch under a real finger, properly.** On Paul's Chromebook
  (2026-12-26, aether-ui eb17c47) finger actions "superficially appear to
  work"; the seven checks were not gone through one by one. Since then
  Vaector reads aether-ui 4ca103c's `drag_cancelled()`: the pinch giving up
  the first finger's drag is the one to try again.
- [ ] **A real right click on Windows,** on aether-ui 155d688: the window
  test sends one there (`/canvas/N/rightclick?real=1`), a check that has
  never run, being Win32's alone.
- [ ] **This change on macOS and Windows:** Place an image, pictures
  painted, the right-click hook, typed text kept when the overlay closes,
  aether-ui 4ca103c. Linux only so far.
- [ ] **By hand on macOS:** everything. The collaborator cannot drive a
  window there (no Accessibility or Screen Recording grant), so the system
  menu bar, canvas keyboard focus, a trackpad's pan and pinch, a Retina
  display and the nine hand checks are Paul's to do.
- [ ] **`make vaector-window-test` on macOS.** At 6d5385c it failed one
  check, the Objects table's height for touch, and so ran 75 of 107 and
  never reached its second and third starts. That check now asks about the
  width, and the test now runs every start and totals them; not re-run.
- [ ] **How it paints on macOS and Windows.** `VAECTOR_SHOTS=FOLDER` makes
  the window test keep ten screenshots (each start, dashes, touch,
  properties, a gradient, SVG kept whole, a placed image, the menu bar)
  for the distance collaborator to look at; none taken there yet.
- [ ] **`number_text` on Windows.** A whole power of ten no longer goes
  through the C library's `pow` (MinGW's was out); passes on Linux, not
  re-run on Windows.
- [ ] **`make parity` on Windows and on Ubuntu 22.04,** which have no
  node; `make memcheck` on macOS, Windows and CachyOS, which cannot run
  Valgrind.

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

- [ ] Cut, copy and paste, within Vaector and through the clipboard. There is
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
- [ ] New engine grammar for Vaector. Asked about on 2026-12-25 and not
  answered: only Vaector's command language has grown; `src/` is untouched.

## Closed

- [x] Moved to aether-ui 155d688: a real right click on Windows through
  the one hook (the second is gone), an overlay that keeps its size, no
  driver banner on a plain build, a taller Objects table for touch on
  macOS; none of it run on Windows or macOS with Vaector yet (13)
- [x] A check mark on the menu item of a setting that is on; the page's
  edge drawn inside the page, which was the grey line across the canvas
  with a menu bar (13)

- [x] Renamed from Draw to Vaector: it is an SVG tool, not a painter's
  (11)

- [x] Place an image; an `<image>` in an opened SVG painted; a drag told
  it was called off; a real right click heard through the canvas's hook;
  text typed into the properties overlay kept when it closes (10, on
  aether-ui 4ca103c)
- [x] Verified at 6d5385c by the distance collaborator, 2026-12-26: the
  three Windows fixes (resource cleanup, courier path, menu bar without a
  timer); `make test`, `remote-test` and `containment` on macOS, CachyOS,
  Ubuntu 22.04 and Windows 11 (Windows fails only `number_text`); the
  window test 107 of 107 on both Linuxes and Windows; hand checks 1 to 6,
  8 and 9 on Win32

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
