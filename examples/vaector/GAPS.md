# Vaector: gaps

What Vaector lacks, as a vector diagramming tool that Rexx scripts, and what
of it has not been checked where. Tick an item in the change that closes
it, and move it to Closed with the pull request; add one when a gap is
found. [README.md](README.md) says what Vaector does; its Limits section keeps
only how present features behave. Toolchain and aether-ui issues are in
[docs/aether-issues.md](../../docs/aether-issues.md).

Last gone through: 2026-12-31, Aether 0.1055.0 and aether-ui 56928c9.

## Not verified

- [ ] **All since b3c6a72 on Windows and macOS** (2026-12-30): laying out a tree,
  labels and names written in place, Export as PNG and a name given it with no
  ending, pasting text and copied files, the new scripts, and above all what
  rests on each system's own fonts: how wide words measure, boxes growing for
  them, typefaces, and a made italic. Built and checked on Linux.
- [ ] **The window's layout on Windows and macOS.** Round 10 (b3c6a72,
  2026-12-29) found the canvas squeezed to 200 on Windows and not taking what
  a bigger window gives on macOS, since the layout began to follow the window:
  the panel's width was read off a divider not yet in its place. Changed
  since, and not run there. To look at again with it, on macOS: the Objects
  tab's label blank, a form's fields cut off at its right edge and its first
  value not showing, and the colour buttons cut off at the right; and on
  Windows, a window set for touch 15 too short for its status line.
- [ ] **Writing a label, or a name in the table, with an on-screen keyboard** (the Chromebook): that
  it comes up with the field, and does not cover it low on the page; and on
  Windows and macOS that the field has the keyboard after a real double click
  and from the Edit menu. On Linux real clicks and keys do.
- [ ] **`rexx mcp` with an agent's own program**, Claude Desktop or the like.
  The official MCP Python SDK's client (2.4.1) works it on Linux: all three
  tools, a script's error and an unknown tool (2026-12-29).
- [ ] **A script's form on macOS**, with the layout mended. The Scripts menu and
  its samples, and the form, are fine on Windows (round 10).
- [ ] **The buttons beside a properties field, on Windows and macOS, and under
  a finger:** that they stay while pressed, and a touch keyboard coming up
  with them.
- [ ] **Snapping on Windows and macOS:** Command held on macOS (Ctrl
  elsewhere) letting go of it.
- [ ] **Cut, copy and paste on macOS, by hand**, with Command. Seen on Windows
  (round 10): the canvas's keys, the system's clipboard, and a text field
  keeping its own.
- [ ] **The window test on macOS, whole.** Round 9 failed one check of 130
  there, three runs of three: it read the icon strip's size for touch
  before AppKit had laid it out. It waits for it now; not re-run.
- [ ] **The settings overlay by hand on Windows** since Aether 0.1035.0's
  manifest (the properties overlay paints).
- [ ] **Popup menus on macOS, by hand:** drawn under their labels, and an
  item chosen runs. Paul's, with the system menu bar, canvas keyboard
  focus, a trackpad's pan and pinch, a Retina display and the hand checks:
  the collaborator cannot drive a window there.
- [ ] **Touch, one thing at a time.** On Paul's Chromebook (2026-12-28,
  after pull request 26) Vaector was "great with fingers". Not reported on
  apart: a pinch giving up the first finger's drag.
- [ ] **`make parity` on Windows and Ubuntu 22.04** (no node);
  `make memcheck` on macOS, Windows and CachyOS (no Valgrind that runs);
  `make asan` on Windows (MinGW has no sanitizer).

## Drawing

- [ ] Filters other than a blur, in SVG kept whole: AeVG paints none of them.

- [ ] Gradients of more than two colours, and round ones. (Those in an
  opened SVG are kept whole.)
- [ ] A hand-drawn line smoothed into curves; today it is a polyline.
- [ ] A path's points added and taken away; today they are only moved.
- [ ] Faces by name; there are three families. Words of more than one face in
  one object.
- [ ] Kept from an SVG and not painted: miter limits, `vector-effect`,
  `paint-order`, `marker-mid`, a marker in its line's colour, stretched and
  vertical words, a `<foreignObject>`, motion. Comments are not kept.
- [ ] Style rules but for a tag, a class or an id: counted, and not applied.
- [ ] Words of several looks written over: they are kept whole. A group that is
  clipped keeps the words in it, and may put a `<tspan>`'s after its text's.
- [ ] Connectors to a turned object's outline, not its box.
- [ ] Connectors that keep off each other: two that take the same way lie one
  over the other, and must be parted by their sides.
- [ ] A different mark at each end, and hollow ones.

## Editing

- [ ] A pointer that shows what a handle does, and the size or angle said
  while one is dragged.
- [ ] A turned object sized with others, by a different amount each way, is
  sized in its own directions; a true fit would shear it.
- [ ] Guides a person places, and rulers. A grid of another size: it is 10
  units, a stronger line each 50.
- [ ] Snapping to equal gaps between objects, and to the angles and middles
  of a turned one: it goes by the upright box around it.
- [ ] Layers by name. The back-to-front order and groups stand in.
- [ ] Moving one point of a turned shape keeps its angle; today the turn
  goes into the points and the angle reads 0.
- [ ] A tree too wide for the largest page (4000) is refused: a level is never
  folded into rows. A ring, or a shape two lead to, is laid out as a tree,
  its other connectors crossing what they cross; there is no layout for a
  graph.

## The window

- [ ] A script cannot ask for anything once it is running.
- [ ] The buttons beside a properties field: held down to go on stepping, and
  several presses as one step for undo. A colour of one's own is typed.
- [ ] A label is written on one line, a line end as `\n`, and in the
  toolkit's letters and not the drawing's.
- [ ] A dialog asking about unsaved changes on Open; today it is asked by
  being asked twice.
- [ ] The icon strip reachable by keyboard and screen reader. It is one
  picture; the menus and shortcuts are the way in.
- [ ] Zoom to the selection.
- [ ] An Edit menu on macOS, so Command-C reaches the Script and Trace
  tabs (aether-ui gives the application none).

- [ ] Icons: a word with a letter wrong finds nothing; no choosing size or
  colour before one is placed; pressed and not dragged to its place; the cells
  are not reached by keyboard. Behind a proxy none are fetched.

## Files

- [ ] Export as PDF. SVG and PNG only.
- [ ] A PNG exported by a script, or bigger than 4000 pixels either way.
- [ ] More than one page.
- [ ] Gradients, images and curves in the plain text format: by design it
  holds four kinds of shape, and Save refuses anything else.

## Rexx

- [ ] MCP over HTTP, for an agent that takes only a web address: on this
  computer first, with a token and web pages kept out; from elsewhere it wants
  HTTPS and signing in. `rexx mcp` is stdio. Not wanted yet (Paul, 2026-12-29).
- [ ] Accented letters in `ring.rexx`: the engine's SUBSTR refuses them.
- [ ] The view from a script: zoom, pan, fit. They are the window's alone.
- [ ] Open, Save as and Export from a script. By design the file is the
  application's and a script is handed text (`SVG()`); listed so that the
  decision is visible, not as work agreed.
- [ ] A script run on a change is not told what changed, nor run for a
  selection. One at a time, and in the window only.
- [ ] New engine grammar for Vaector. Asked about on 2026-12-25 and not
  answered: only Vaector's command language has grown; `src/` is untouched.

## Closed

- [x] Icons and logos from Lucide, Feather, css.gg, Devicon, Simple Icons and Super Tiny Icons, found by a word and placed with their credit, in the window and by a script
- [x] What SVG says that Vaector has no property for: kept, painted where it can be, and a script's to read and set
- [x] Started by its name from PATH, it finds the scripts beside it
- [x] A script run on every change, kept out of the drawing: two samples, a tree kept tidy and a total kept
- [x] Objects locked, hidden and flipped, with an eye and a padlock in the Objects table
- [x] A picture pasted from the clipboard, and the drawing copied as one
- [x] The properties in sections, a line's weight with less and more beside it and the usual ones to choose from
- [x] Serif, sans and mono, bold and italic; an object's look copied to others
- [x] A box label's letter size kept in the file: it came back as 14, and is had back from files saved before
- [x] Elbow connectors that go round what is between, ends anywhere along a side, and five marks to end in
- [x] Words measured in the face they are drawn in: a text's box, where a label wraps, a box that grows for its label, and the SVG file asking for the same face
- [x] A turned text put back in its place when its file is opened
- [x] Turned text and labels, turned in the window and in pictures: they had stayed upright there, turned only in the SVG file
- [x] On Windows: the clipboard from the canvas, the Scripts menu's samples, `picture` and `rexx mcp` (round 10)
- [x] A tree from an indented list by one command, `outline`, for scripts and agents
- [x] Plain text pasted: a line, a list, or an indented list as a joined tree; and copied files
- [x] Export as PNG: the page or the selection, on white or on nothing
- [x] Names and labels written in the Objects table itself, cell to cell by key
- [x] Labels written where they are, by a double tap, Return or the Edit menu
- [x] Joined shapes laid out as a tree, down or across, by Rexx and from the Arrange menu
- [x] A label that fits its box, and elbow connectors joining a tree top to bottom, as two small models drawing org charts wanted
- [x] What an agent needs from outside: help, a picture back over the connection, a script as one step for undo, and MCP
- [x] Scripts run from a menu as one step for undo, and a form for what one asks for
- [x] Selecting several, keeping proportions and turning by steps with no shift key: the strip's Select several
- [x] Properties of several objects at once
- [x] Buttons beside a properties field: less and more, choices, colours
- [x] A command run while something is dragged leaves the drag its undo step
- [x] Snapping to other objects with guides, and a grid
- [x] SVG put into the drawing by a script: `paste`
- [x] Handles on every corner and side and one to turn by, for one object or several
- [x] Cut, copy and paste, within Vaector and through the clipboard as SVG

- [x] The layout follows the window: the canvas takes what the window
  gains or loses and the page is fitted to it, on a grey surround where a
  blank band was; the Objects table fills its tab; the panel keeps the
  width it has or is dragged to

- [x] Verified at `ec9776c` by the distance collaborator's round 9: on
  Windows the window test passes whole (131, three runs of three) and
  `number_text` passes on Aether's own power of ten; by hand there, set
  for touch, Copy and the status line are whole and the properties overlay
  is clear of the strip and the Objects tab, the hover text goes, and a
  masked and a clipped picture paint as they should; `json.clone` is clean
  under Valgrind on Ubuntu 22.04

- [x] Masked, clipped and blurred SVG painted as it is, pictures and groups
  too (aether-ui 7c72d8c); the window test compares drags exactly again

- [x] Set for touch, the window needs no more room: the Objects table's
  rows are painted a quarter taller in the box it had, and the window is
  made with the icon strip's extra 15 pixels to spare. On Windows the
  status line had gone off the bottom; on Linux the window had grown by 98
  pixels and stayed so. The overlays start below the strip, on the canvas

- [x] The window test passes whole on Windows (126, three runs of three)
  and macOS (125) at `39d24c4` with aether-ui 79d1cde; after touch is
  turned off the canvas is 640 wide again, and on macOS the status line no
  longer widens the window (the collaborator's rerun, 2026-12-27)
- [x] Overlays on Windows no longer wait on Aether: 0.1035.0's manifest
  names the Windows versions it supports

- [x] Verified at `39d24c4` by the distance collaborator's round 8: on
  Windows a popup menu's items run by mouse and keyboard, the properties
  and settings overlays and the Buttons style's rectangles paint, no menu
  bar flashes, a real right click and both touch-size checks pass; the
  window test passes whole (125) on macOS, CachyOS and Ubuntu 22.04

- [x] Moved to aether-ui 880be9e: a popped menu's items run on Windows,
  so the popups style is popup menus there too; a driven click that pops
  a menu answers on macOS and Windows, so the window test presses the
  labels everywhere (17)

- [x] Moved to aether-ui 6782882: overlays and the Buttons style's
  rectangles paint on Windows; a menu bar switched on in a running GTK
  window is drawn, so the workaround and the bar seen for an instant at
  start are gone (seen here on the screen); Windows's file dialog is
  modal; the Objects table has room to grow for touch on Windows (16)

- [x] Verified at `471f23c` by the distance collaborator's round 7: on
  GTK with real clicks, the popup menus open under their labels with
  their check marks, the settings overlay paints and all three styles
  switch at once, a menu bar chosen in a running window appears; Escape
  calls a drag off on GTK and Win32 and the drawing stays saved;
  `make parity` passes on macOS and CachyOS, `make asan` on macOS; on the
  Mac the tab labels draw and Copy is clear of the status line
- [x] The popups style shown as a menu bar on Windows; no bar attached
  early except on GTK, so none flashes at start on Windows or macOS; the
  window test spared the clicks that never answer (16)

- [x] A settings overlay, and the menus in three styles: popup menus
  from flat labels (now how it starts), a menu bar, or the buttons (15)

- [x] Verified at `5615600` by the distance collaborator's round 6: on
  Windows `make test` passes whole (`number_text` included), a real right
  click selects and opens properties, Place an image paints and reopens
  for PNG, JPEG and GIF, an `<image>` in an opened SVG is painted, a drag
  called off by another window snaps back, typed overlay text is kept;
  on macOS the window test passes its three starts (116); `make asan` is
  clean on CachyOS and Ubuntu 22.04
- [x] Escape in the middle of a drag calls it off; a drawing that was
  saved is still saved after a called-off drag; the menu bar shows when
  switched on in a running window on GTK (14)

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
