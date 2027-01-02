# Vaector: a diagramming application that Rexx scripts

Vaector is a vector diagramming tool, built with
[aether-ui](https://github.com/aether-lang-dev/aether-ui) and painted with
its vector graphics, AeVG, that embeds the compiled RexxAE library. It
holds shapes, lines, paths, text, connectors that follow the shapes they
join, and groups, kept back to front, and saves them as SVG. Rexx changes
and queries the drawing through the application's commands, as an ARexx
script did PageStream's document. The script is not stored in the drawing,
and it draws nothing: the window paints what the drawing holds.

```sh
make vaector
export VAECTOR_KEY=$(openssl rand -hex 16)   # the key scripts in other processes use
./build/vaector/vaector --port:vaector flow.svg examples/vaector/scripts/flowchart.rexx
```

```
vaector [--port:PORT] [--auth:REF] [--headless] FILE [SCRIPT.rexx]
```

Vaector was called Draw until 2026-12-26. The name changed, and with it
the environment scripts address (`ADDRESS VAECTOR`), the default port's
name and so its number (`vaector`, 13728; `draw` was 40406), the key's
variable (`VAECTOR_KEY`) and the settings folder (`Vaector`; settings kept
under `Draw` are not carried over). Files did not: a drawing saved by Draw
opens as it was, and the `data-draw` mark on a saved SVG keeps its name.

`FILE` is read if it is there and written by Save; **Open** and **Save as**
change which file that is. Any SVG file can be
opened; [what comes in](#svg) is below.

## The window

**The icon strip** runs across the top: two rows of icons drawn with AeVG
([icons.ae](icons.ae)), a cell a command. The cell that is on is lit, and
the status line names the cell the pointer is over.

| Row | Cells |
|---|---|
| Tools and the selection | Select, hand; square, circle, triangle, diamond, rect, ellipse; line, pen, text, connect. Then undo, redo; delete, duplicate; to the front, forward, backward, to the back; group, ungroup; properties. |
| Paint and lines | Whether colours set the fill or the stroke; nine colours and none; a thinner or thicker stroke; a line's or connector's ends: plain, `-->`, `<--`, `<-->`; a solid, dashed or dotted stroke; connectors straight or right-angled. Last, Select several (below). |

**The menus**, File, Edit, Arrange, View and Scripts, hold what a menu classically
does: Open, Place an image, Save, Save as, Export, Export as PNG; undo, redo, cut,
copy, copy as a picture, paste, delete, duplicate, write a label, bold, italic, copy a look and give it, select all; the back-to-front order, grouping, aligning,
spreading, laying out as a tree, making room for words, turning, flipping, locking; properties, numbers on or off, zoom, and the settings.
They are the same commands ([menus.ae](menus.ae)), carried out in one
place, in whichever of three styles is chosen:

| Style | What the four names are |
|---|---|
| Popup menus (as it starts) | Flat labels across the top; each pops up a menu of its own beneath it, with check marks on the settings that are on. |
| Menu bar | The window's menu bar (the system's, on macOS). |
| Buttons | Push buttons; each opens its commands as a rectangle of buttons below it, which closes when one is pressed or the button is pressed again. |

**Settings** are kept between runs, as `key=yes` lines in `settings.txt`
in Vaector's data folder (`~/.local/share/Vaector`,
`~/Library/Application Support/Vaector`, `%APPDATA%/Vaector`). The View
menu has each as an item, and **Settings...** there opens an overlay with
a switch for each and the three styles of menus as three buttons, the one
in use marked. Either changes them at once.

| Setting | When it is on |
|---|---|
| `menu-bar` | The menus are a menu bar. |
| `popups` | Without a menu bar, the menus are popup menus; off, they are buttons. On as it starts. |
| `snap` | What is dragged lines up with other objects and the page. On as it starts. |
| `grid` | A grid is shown, a line each 10 of the page's units and a stronger one each 50, and what is dragged lands on it. It is no part of the drawing, and is not saved or exported. |
| `centred` | A shape is drawn from its centre: the press is its middle and the release a corner. Off, the press and the release are opposite corners. |
| `even` | A handle dragged keeps the proportions of what it sizes. |
| `ids` | Each object's number is shown on the canvas. |
| `touch` | Bigger targets, for a finger: the icon strip and the Objects table's rows are a quarter bigger, and handles are 22 pixels across and caught from as far. The table keeps its box, showing fewer rows, and the window its size. |

**The window's size** goes to the canvas: the panel beside it keeps its
width, or the width it is dragged to by the divider between them, and the
page is fitted to the canvas, however big that is, on a grey surround. The
Objects table shows as many rows as its tab has room for.

**On the canvas**, with the select tool, press an object to select it and
drag to move it; a member of a group selects the group. With shift held, a
press adds an object to the selection, and a drag from there moves them all;
one that is selected is taken out if it is let go where it was pressed. The
strip's last cell, **Select several**, does what shift does there, in the
Objects table and on the handles, for as long as it is on, which is for a
finger; choosing a tool turns it off. Drag on empty
canvas for a band that selects what it touches (with shift, adds it). What
is selected has eight handles about it, on the corners and the sides: drag
one to size it, the corner or side across staying where it is. The round
one above (below, when above is off the page) turns it about its middle, by
whole degrees. Shift held during the drag keeps the proportions, or turns
by steps of 15; the strip's **Keep proportions**, or the View menu's, does
the first with no key held, until it is turned off. Several objects have one set about them all, which sizes
the space between them too; a turned object has its handles turned with
it. A square, a circle and a text always keep their proportions, a line is
sized by its ends, and a side too short for a handle has none. The middle
of an object is never a handle's, however small it is, and a click on a
handle selects what is under it. A
selected line, polyline, polygon or path also shows a round handle on each
of its points: drag one to move that point alone. A double click on the
stretch between two points of a line, polyline or polygon puts a point in
there, and a double click on a point takes it away. A selected connector
shows one at each end: drag an end onto another shape to join it there
instead, or to another part of the same shape to choose the side it uses.

**Type and looks.** Words are in a serif, sans or mono face, bold and italic or
not, and at a size: in the properties, by Bold (Ctrl+B) and Italic in the Edit
menu, or by a script (`family`, `bold`, `italic`, `font`). The machine's own
faces are used, so words measure a little differently on another;
where one has no italic, the upright letters are leant over. **Copy its
look** and **Give that look** pass on an object's colours, stroke, type,
corners, marks and route, as far as each takes them: a box's colours are not
given to a line or a text. A script says `like 3 5 6`: 5 and 6 to look like 3.

**Locked and hidden.** At the end of an object's row in the Objects table are
an eye and a padlock, faint until they are used; the Arrange and View menus
have them too, with Unlock everything and Show what is hidden. A **locked**
object is seen and cannot be taken hold of: a press goes to what is under it,
a band passes over it, and moving, turning, flipping or deleting it is
refused, though its colours and words may be changed. A script may change
it. A **hidden** one is not drawn, here, in a picture or by a program that
opens the file, is not pressed or gone round, and a connector to it is hidden
with it; it is in the file, and in the table to bring back. A group's go for
all in it.

**Flipping** mirrors what is selected over its own middle, left to right or
top to bottom: places, points, turns, fades, and the sides connectors join. Words
are moved and never turned about. Kept SVG and pictures are mirrored whole.

**Connectors.** A right-angled one goes round what is between its shapes:
boxes, polygons, texts and pictures, but not lines, paths, or a panel that
lies behind either end. Left to itself it leaves and arrives by whichever
sides make the shortest way with fewest turns. With no way round it goes
straight through, as a straight one always does. Connectors do not keep off
each other. An end joins a side's middle, or anywhere along it: drag the end
there, or give the side and how far along in hundredths, from the top or the
left (`set 3 to-side left 25`). On a circle, ellipse, diamond or triangle it
meets the outline; a turned shape is met at its box. The marks a line,
polyline or connector may end in are a triangle, an open arrow, a diamond, a
circle or a bar (`head`), the same at both ends.

**Writing a label.** A double click on a box, a text or a connector opens a
field on it with its label; so do Return, and Write its label in the Edit menu,
for the one selected. Return keeps what is typed, and so does a press or a
command anywhere else; Escape leaves the label as it was. `\n` in it starts a
new line. A text just placed with the text tool is there to be written. In a
group it is the member under the pointer that is written on. Zooming or
pushing the page keeps what is typed and closes the field.

**Snapping.** Something moved lands with an edge on a line with an edge of
another object or the page, or its middle with a middle, when it is within
6 of the screen's pixels (16 set for touch); a side being sized, a point
being dragged, and the corners a shape or line is drawn between line up with
edges and middles alike. A pink guide shows what with. With the grid on,
whatever has lined up with nothing lands on the grid. Ctrl held (Command on
macOS) leaves a drag where the pointer has it. The arrow keys, the pen,
turning, and sizing a turned object do not snap.

While the canvas has the keyboard, Delete removes the selection, the arrow
keys nudge it by one (by ten with shift), Escape selects nothing, and Return writes a label. The
wheel pushes the page up and down, and sideways with shift; a pinch, or
Ctrl with the wheel, zooms about
the pointer; the zoom commands zoom about the canvas's middle, and Fit
puts the whole page back.
With a shape tool, a click places a shape of the usual size and a drag
draws one, corner to corner or from its centre as the setting says;
pressing an existing object moves it instead. The line tool is a drag, the
text tool a click, the connect tool a drag from one object to another.
The pen draws a line by hand: a polyline of the points that shape it (a
point within 1.5 of the line between its neighbours is left out), whose
points are then moved, added and taken away like any other's. The hand
drags the page about.
Each gesture, and each command, is one step for undo (100 are kept).
A script may run while something is being dragged: when it only reads, the
drag is still one step; when it changes something, the drag so far, the
command and the rest of the drag are three. A script run from the window is one step
for all it did, even when it fails part-way; so
is one sent whole from another process, and each line or command sent alone.
A script may undo what was before it until it changes something, and after
that only its own commands.

**With a finger**, on a touch screen, a press, drag and release are what
they are with a mouse, on the canvas, the icon strip and the Objects
table: Vaector hears them through aether-ui's drag gesture, which a finger
and a mouse button both make. A double tap is a double click. A long
press on an object (a right click, with a mouse) selects it and opens its
properties. Two fingers pinch to zoom about the point between them, and
moved together they push the page; the drag the first finger had begun is
given up, with nothing kept of it (aether-ui says when a drag is called
off). The `touch` setting makes the targets
bigger. Shift for adding to the selection needs a keyboard: without one,
drag a band, or use Select all. This is driven through aether-ui's test
driver on GTK, which plays the same gestures. Under a real finger, on a
Chromebook, it "superficially appears to work"; it has not been gone
through gesture by gesture.

**The properties overlay** (its cell on the strip, the View menu, or
Ctrl+I) floats over the canvas and lists the selected object's properties
([props.ae](props.ae)): its number and kind, fields for its id and label, and
then sections. **Place** is its centre, width, height, angle and corners;
**Fill** its colour, what that fades to and its opacity; **Line** the colour,
dashes and weight, and for a line or connector its ends, mark, route and what
it joins; **Words** their size, face, bold and italic. Type in a field and press Return to change it;
a value the drawing refuses is said on the status line. What is typed and
not entered is taken when the overlay closes or the selection moves on,
so nothing typed is lost. It follows the
selection. With several objects selected it has the rows they all have, but
for id and what cannot be typed over; one whose values differ is empty and
says *various*. A value typed or chosen there is given to all of them, and
a number that differs is stepped from each one's own, as one step for undo;
when the drawing refuses it for one, none is changed.

Press a field and buttons that help with it come up beside it: less and
more for a number (`-10 -1 +1 +10` for a place or size, smaller steps for an
opacity, 15 for an angle), the few values there are for line
ends, a route, a connector's side, dashes and a fade, and the strip's
colours for a fill or a stroke. A line's weight has less and more (− and +, half
a unit) beside it all the time, and offers the usual ones, Fine to Heavy. A press is taken at once, and is one step
for undo. A number's stay for the next press, until **Done**, another field
or the canvas is pressed; choosing a value or a colour puts them away. `+1`
goes to the next whole number. Anything can still be typed. The overlay
opens on the side of the canvas the object is not, and is brought up to
date in place after a drag or a script's change.

An object's **id** is `shape-N` until it is given one of your own, such as `start`: a
letter or `_`, then letters, digits, `_`, `.` and `-`. It is saved as the
element's `id` in the SVG, read back from it, and kept for the ids another
tool's SVG came with, whether or not the numbers are shown. Groups have
one too. Scripts take it wherever they take `shape-N`.

**Icons** that others publish are in the second tab, and in File > Insert an
icon.... Type a word, and those whose name or tags have it are shown as it is
typed; press one, and it is on the page as one object, 72 across, to be sized
and coloured like any group; or drag it from the tab to where it is to go,
where it lines up as anything dragged does. Under each is its source, and
pointed at, the status line has that and its terms. **Who makes them** lists the
sources, each with its site and, for the four whose own pages ask for money,
where to give it; both open in your browser. Back, More and the wheel turn the page.

| Source | What | Terms |
|---|---|---|
| [Lucide](https://lucide.dev/) | 2,200 icons drawn in lines | ISC, part MIT |
| [Feather](https://feathericons.com/) | 287, which Lucide grew from | MIT |
| [css.gg](https://css.gg/) | 700 icons, of its version 2.1.1, found by their names alone | MIT |
| [Devicon](https://devicon.dev/) | 650 logos of tools, each in up to six versions (original, plain, line, with its name in words) | MIT |
| [Simple Icons](https://simpleicons.org/) | 3,400 logos of brands, in one colour | CC0; some logos have terms of their own |
| [Super Tiny Icons](https://edent.github.io/SuperTinyIcons/) | 470 logos in full colour | MIT |

A logo may be its owner's trademark, whatever the licence of its drawing. Each
icon has in it, as `<desc>`, what it is, the page it is from, the day it was
fetched, and its terms; a logo from Simple Icons has where it was taken from
and its owner's guidelines too. The notice a licence asks for is in the file
once, as `<metadata>`, and goes along when an icon is copied to another
drawing.

Vaector asks no one for anything until the tab is opened. Then it fetches the
sources' lists (about 4 MB), keeps them in its data folder, and asks again when
they are a day old; without a network, those it has are used. A logo's shapes
are fetched when it is first shown. The words looked for are not sent. What
comes is held to plain drawing ([iconset.ae](iconset.ae)): one with a script
in it, or an address outside itself, is left out.

css.gg is held to 2.1.1: since 2.1.2 its licence allows neither commercial use
nor changed versions without leave.

**The Objects table**, the first tab beside the canvas, is every object in
a tree-table drawn with AeVG ([treeview.ae](treeview.ae)): the front-most
first, a group's members indented under it, each row with its kind's icon,
what it is, its id and its label. Click a row to select its object, with
shift to add or take out; double click it for its properties, or its id or
label to write that there; click a
group's twisty to hide or show its
members; turn the wheel to scroll. Drag a row onto another to move its
object in the order, and every other selected object with it, keeping
their own order, as one step for undo: onto the top third of a row to go just above that
object, the bottom third to go just behind it, and the middle of a group's
row to join the group. Dropping by a group's member joins that group at
that place, and dropping by something outside takes an object out of its
group.

An id or a label is written in a field over its cell, with Return, Escape and
a press elsewhere as for a label on the page. Down and Up keep it and go on to
the same column of the next row or the one before, and Tab to the next cell
(with shift, the one before), passing a row that can have no label; so a whole
drawing is named without leaving the keyboard. An id the drawing will not take
stays in the field, with the reason on the status line.

**Place an image** asks for a PNG, JPEG or GIF file (8 MiB at most) and
puts it in the middle of the page, at its own size or as big as fits in
half the page. The picture's bytes go into the drawing, as an `<image>`
with a `data:` href inside an svg object, so the saved file needs no
other beside it; it is moved, sized, turned, ordered and grouped like any
object kept whole.

**Open** reads another file, which becomes the one Save writes; a file
that is not a drawing is refused and the drawing left as it was, and the
steps kept for undo are dropped, being another drawing's. **Save as**
writes under a new name, SVG for `.svg` and the plain text format
otherwise. **Export** writes the selection alone as SVG, a connector only
with both the objects it joins, and leaves the application's file alone.
**Cut, Copy and Paste** use the clipboard, as SVG, so they work between
two Vaectors and with other programs that take SVG as text. A group, a
label, a gradient and a connector between copied objects come along; a
connector alone is not copied. Vaector's own goes back 20 further down and
right at each paste (where it was, after a cut), keeping its id when no
object has it; another program's SVG goes in the middle of the page, read
as Open reads it. Ctrl+X, Ctrl+C and Ctrl+V (Command on macOS) do this
while the canvas has the keyboard, which a click on it or on the Objects
table gives it; in a text field they are the field's own.

**Pasting from other programs.** Plain text of one line is a text in the
middle of the page, or the label of the one box selected if it has none. Of
several lines, up to 200, each is a box, below what is there, the page
growing if it must; bullets are left out. When some are indented, by blanks or
tabs, each is joined to the line it is under and they are laid out as a tree:
an org chart typed as an outline is pasted as a chart. Picture and SVG files
copied in a file manager are placed. A picture
itself, a screenshot or one copied from a browser, is placed too, when there
are no words beside it. All of it is one step for undo.

**Copy as a picture** puts a PNG of the selection, or of the page when nothing
is selected, on the clipboard, on white and twice its size, for a program that
takes no SVG.

**Export as PNG** asks what (the page, or the selection alone as Export has
it), how many times its size, 1 to 4, and whether on white or on nothing
(`clear`), then for an id. Only the objects are in it: not the page's own
colour and edge, the grid, numbers or selection frames. Neither side is over
4000 pixels; a bigger one is made smaller, and the status line says the size
written.

Shortcuts: Ctrl+Z and Ctrl+Shift+Z undo and redo, Ctrl+D duplicate, Ctrl+G
and Ctrl+Shift+G group and ungroup, Ctrl+S save, Ctrl+O open, Ctrl+I
properties, and Ctrl+Shift+M turns the menu-bar setting over, which is the
way back if a menu bar does not show.

The status line says how many objects there are, whether they are saved,
the tool, how many are selected, and the last thing a script or the
drawing said (why a command did nothing, what an opened SVG left out).

Beside the canvas, a panel with two tabs shows every script Vaector runs, the
window's own or one sent from another process. **Script** lists each one as
it arrives, before it runs: a line typed into a session as it is, a whole
script under a heading with its lines numbered. **Trace** shows it running:
RexxAE traces it as `TRACE R` would, every clause with its line number and
the values it produced, once per pass of a loop, and Vaector adds its reply to
each command or function, marked `<<<`: the RC and RESULT (or ERRORTEXT)
the script gets back. Here `add` replies with the new shape's id:

```
/* a script, on its own */
3 *-* ADDRESS VAECTOR
4 *-* DO i = 1 TO 4
5 *-* 'add triangle' i * 120 360 50
  >>>   "add triangle 120 360 50"
  <<< Vaector: RC 0, RESULT "shape-2"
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
nothing is selected (on macOS, aether-ui gives Vaector no Edit menu, so
Command-C does not reach the tabs). Clicks
and drags in the window are not listed: they are not Rexx. A script's own
`TRACE` changes what the Trace tab shows from there on (`TRACE A` clauses
only, `TRACE OFF` nothing). The engine side is in the top-level README's Tracing section.

## Rexx in the drawing

Scripts reach the drawing as `ADDRESS VAECTOR` and with four functions. The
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
| `'add svg 100 200 80 40 0 0 20 10 <circle cx="5" cy="5" r="5"/>'` | SVG kept as it is: a box on the page (left, top, width, height), the markup's viewBox, then the markup. `'get 4 markup'` and `'get 4 view'` read it back. |
| `'connect shape-1 shape-2'`, `'connect 1 2 elbow'` | A connector between two objects, from edge to edge. It follows them, and goes when one of them is deleted. |
| `'move shape-3 200 150'`, `'nudge shape-3 10 -5'` | Its centre moved to X Y, or by DX DY. A group moves with its members. |
| `'resize shape-3 60'`, `'resize shape-3 120 60'` | One size both ways, or a width and height, about its centre. |
| `'rotate shape-3 45'` | Turned to that many degrees clockwise about its centre. |
| `'point shape-3 2'`, `'point shape-3 2 100 20'` | A line's, polyline's, polygon's or path's second point: `RESULT` is `X Y`, or with X Y it is moved there. A path's curve control points count. |
| `'point 3 add 60 60'`, `'point 3 insert 2 30 0'`, `'point 3 1 delete'` | A point appended, put in before the second, or taken away (a line with a third point becomes a polyline; a path's points are only moved). |
| `'set shape-3 fill #ff8800'` | A property set: `fill` and `stroke` (`none`, `#rgb`, `#rrggbb` or a colour name), `gradient` (`none`, or the colour the fill fades to and the angle it runs at, in degrees clockwise from left-to-right: `white 90` fades downwards, as a colour alone does; not for text or a connector), `width`, `dash` (`none`, or up to 8 lengths of dash and gap in turn, such as `6 3`), `opacity` (0..1), `text` (a label on a box or connector, a text's words; a box's label is dark or white, whichever is read better on its fill, and wraps to the box's width; writing one, or giving it bigger letters, makes the box grow to hold it, about its middle and never smaller; `\n` in it starts a new line), `font`, `rx` (rounded corners), `arrow` (`none start end both`), `route` (`straight elbow`), `from-side` and `to-side` (a connector's: `auto left right top bottom center`), `angle`, `name` (the object's id; `'set shape-3 name'` takes it away). |
| `'get shape-3'` | `RESULT` is `KIND X Y SIZE`, or `KIND X Y W H` when it is not one size both ways. |
| `'get shape-3 fill'` | One property; beside those `set` takes: `kind x y w h size bounds z parent from to points d`. |
| `'delete shape-3'`, `'duplicate shape-3'`, `'duplicate 3 40 0'` | Removed; copied (20 down and right, or by DX DY; `RESULT` is the copy). A group goes, and is copied, with its members. |
| `'icons ambul'`, `'icons devicon:react'` | The names of icons that a word fits, best first; from one of `lucide`, `feather`, `cssgg`, `devicon`, `simple` and `tiny`. |
| `'icon ambulance 300 200 48'` | One of them, its middle at 300 200 and 48 across: with no size 72, with no place in the middle of the page. `RESULT` is its id. What is not on this machine yet is refused, unless the setting *Scripts may fetch icons* is on (`fetch=yes`; it is off at first). |
| `'paste' part`, `'paste 300 200' part`, `'paste <svg>...</svg>'` | The objects in SVG text put into the drawing, in front and selected: what `SVG('selection')` gave goes back where it was, other SVG in the middle of the page, and with X Y the middle of it goes there. `RESULT` is the new ids; `ERRORTEXT`, with `RC` 0, says what was left out. An id is kept when no object has it. |
| `'front 3'`, `'back 3'`, `'forward 3'`, `'backward 3'` | Its place back to front: all the way, or past one neighbour. A group's member moves among the members. |
| `'place 3 behind 5'`, `'place 3 above 5'`, `'place 3 into 7'` | Next to another object, joining its group if it is in one; or into a group, in front of its members. A group left with no member goes. |
| `'group 1 2 4'`, `'ungroup 5'` | A group of objects (`RESULT` is its id); dissolved again. Groups nest. |
| `'align left 1 2 3'` | `left right top bottom center middle`, to the box around them. |
| `'distribute horizontal 1 2 3'` | Centres evenly spaced, `horizontal` or `vertical`. |
| `'fit 1 2'` | Grown, if they must be, to hold their labels. Setting `text` or `font` does this by itself; a box resized smaller afterwards, or opened from a file, keeps its size. |
| `'outline Ann\n Bob\n  Cy\n Di'` | A box a line, joined to the line it is indented under and laid out as a tree, below what is there. `RESULT` is the boxes' ids, in the lines' order. |
| `'flip across 1 2'` | Mirrored over their middle, `across` (left to right) or `down`. |
| `'layout tree'` | Sets everything joined by connectors out as a tree, each shape over the middle of those below it; `layout tree across` runs it left to right. With one shape after it, that and all below it; with several, those. The page grows if it must. |
| `'select 1 3'`, `'select all'`, `'select none'`, `'selection'` | The window's selection, set and read. |
| `'ids'`, `'count'`, `'count circle'` | Every id, back to front; how many objects, or of one kind. |
| `'at 110 110'` | `RESULT` is the front-most object at that point, or nothing. |
| `'bounds'`, `'bounds 3'`, `'page'`, `'page 800 600'` | The box around everything, or one object; the page's size, read or set. |
| `'picture'`, `'picture numbers 800'`, `'picture selection'` | `RESULT` is a PNG in base64: the page, the page with each object's number, or what is around the selection; as many pixels across as is said (16 to 2000), or one to a unit. One that would not go over the remote wire is refused. |
| `'help'` | `RESULT` is how to draw here, all of it, for an agent or a person at another machine's shell ([guide.ae](guide.ae)). |
| `'undo'`, `'redo'` | One command (or one of the window's gestures) at a time. |
| `'clear'`, `'save'` | Everything removed; Vaector writes the drawing to its file once the request is done. |
| `SHAPES()` | Every object, back to front, as an array of `{id, kind, x, y, size, w, h, z, fill, stroke, width, opacity, angle}`, with `text`, `parent`, `from`, `to`, `route`, `arrow` and `selected` where they apply, for `DO s OVER SHAPES()`. |
| `SHAPE(id)` | One object, or null. |
| `SELECTION()` | The selected objects' ids, as an array. |
| `SVG()`, `SVG('selection')` | The drawing as SVG text; the selected objects alone, on a page that just holds them (empty when nothing is selected). |
| `ADDRESS SYSTEM 'id'`, or any other environment | Refused with `RC` 13. |

An object is `shape-` and the number the canvas shows on it; commands
and `SHAPE` also take the number alone (`'move 3 200 150'`), or the id
it was given (`'set 3 id start'`, then `'move start 200 150'`). `RESULT`
and `SHAPES()` give the id it was given, and `shape-N` when it has none;
`shape-N` finds it either way. Ids are not
reused, except that undoing an `add` frees its number.

A command the drawing refuses (no such shape, a centre off the page, a
size outside its limits, a connector to itself) sets `RC` 4 and
`ERRORTEXT`, changes nothing, and the script carries on. A command it does
not understand is `RC` 8. The page is 640 by 420 until `page` or an opened
SVG says otherwise; a square's, circle's, triangle's or diamond's one size
is 4..400, other widths and heights 1..4000. Everything else a script can
call is a RexxAE builtin. The engine library has no file, network or
process access, so a script reaches the outside only through the
environment and the functions above: `SVG()` hands it text, `paste` takes
text, and the file stays the application's. A script is cancelled after 200000 steps or
2 seconds.

[scripts/](scripts) has fourteen:

- [flowchart.rexx](scripts/flowchart.rexx) draws labelled boxes, connects and groups them, and saves;
- [row.rexx](scripts/row.rexx) adds a row of triangles and counts the shapes;
- [report.rexx](scripts/report.rexx) counts the shapes by kind with `SHAPES()`;
- [tidy.rexx](scripts/tidy.rexx) lays every shape out on a grid and saves;
- [ring.rexx](scripts/ring.rexx) sets words round a circle, or along its top or
  bottom, each letter turned to it; plain letters only, for the engine's
  `SUBSTR` takes no accented ones yet;
- [star.rexx](scripts/star.rexx) draws a star or a seal,
  [bars.rexx](scripts/bars.rexx) a bar chart from names and numbers, and
  [month.rexx](scripts/month.rexx) a month's calendar, a box a day;
- [around.rexx](scripts/around.rexx) sets copies of what is selected round the
  middle of the page;
- [cycle.rexx](scripts/cycle.rexx) draws a circle of arrows, each pointing
  into the notch of the next: how many, between which two shades, with what
  words and which way round is asked for (below);
- [keep-tree.rexx](scripts/keep-tree.rexx) and
  [keep-total.rexx](scripts/keep-total.rexx) are to be run on every change
  (below): joined shapes kept laid out as a tree, and the numbers labels end
  in added up in a box of their own;
- [recolour.rexx](scripts/recolour.rexx) takes the selection as SVG, changes
  its fills as text and pastes the result below;
- [scarlet.rexx](scripts/scarlet.rexx) turns every fill near pure red
  scarlet in one pipe, `SHAPES() |> ARRAY_FILTER(NEAR_RED) |> ARRAY_MAP(SCARLET)`,
  with internal routines as the filter and the painter (its comment says
  where it draws the line: red 192 or more, green and blue 80 or less), and
  says how many it changed.

## A script run on every change

**Run a script on every change...** in the Scripts menu takes a script, asks
what it asks for once, runs it, and from then on runs it again each time the
drawing has been changed: by a person, or by a script from anywhere. It is one
script at a time, named on the status line, until **Stop running on every
change** or the end of the program. It is kept nowhere: neither the drawing nor
the settings says that there was one.

It runs when a change is over, not in the middle of a drag or of a label being
written. What it changes is one step for undo with the change it answers, and
is no change to run for itself; undoing, redoing and opening a file are none
either. What is selected stays selected. It is told nothing of what changed: it
looks at the drawing. One that fails, or takes longer than a script may (2
seconds, 200000 steps), is stopped, and the status line says why. The window
waits for it, so one that is slow is felt at every change.

`--headless` runs none.

## What a script asks for

A line of a script that sets a name to a plain value may say, in a comment
beside it, what the value is for:

```rexx
steps = 5          /* ask whole 1 to 24: How many arrows */
first = '#e7e8e9'  /* ask colour: First shade */
labels = ''        /* ask text: Words, with commas between */
way = 'clockwise'  /* ask clockwise or anticlockwise: Which way */
```

`ask` takes `whole` or `number` (each perhaps with `A to B`), `colour`
(`#rrggbb`), `text`, or words with `or` between them; what follows the colon
is what the form says. Vaector's window shows a form before it runs such a
script: a field each, in the script's order, with the buttons beside it that
the properties have, then **Run** and **Cancel**. An answer that will not do
is said in the form. The answers take the place of the values in those lines
of the text that is run, always as a number or a quoted string, so nothing
typed is run as Rexx; the file is not changed.

To Rexx they are comments, so the script runs anywhere with the values it
has: with `--headless`, sent from another process, or on another Rexx. An
`ask` beside anything but a name and a plain value, or of a kind there is
not, is said with its line and the script is not run from the window. At
most 12 things are asked for. [ask.ae](ask.ae) reads them and knows nothing
of windows.

## Three ways to run a script

- **In the window.** The Scripts menu has the samples that neither clear the
  drawing nor save it, **Run a script...** for any other, and **Run it
  again**, which asks again with the last answers. A sample is looked for in
  `scripts` in Vaector's own folder (where its settings are), beside the
  program, and in the sources. Or, as it starts:
  `./build/vaector/vaector shapes.txt examples/vaector/scripts/row.rexx`
  runs the script once the window is up. What it says goes to stdout and the
  status line.
- **Sent from another process**, by a person at a shell or an LLM agent:
  `./build/rexx send command 'add circle 320 200 30'`.
- **Run in another process, reaching Vaector**: a script on RexxAE there that
  works this and other applications.

[OUTSIDE.md](OUTSIDE.md) is about the last two: starting Vaector so that it
listens, sending it Rexx, and letting an agent draw.

## SVG

A file named `.svg` is saved as SVG 1.1 that any viewer shows
([svgout.ae](svgout.ae)): a `rect`, `ellipse`, `polygon`, `line`,
`polyline`, `path` or `text` for each object, a `<g>` for each group, a
turn as `transform="rotate(...)"`. What SVG has no word for rides in
`data-` attributes (`data-kind`, `data-label`, a connector's `data-from`,
`data-to`, `data-route`, `data-arrow`, `data-from-side`, `data-to-side`), and what Vaector draws for another
object (its label, an arrow head) is marked `data-part-of`, so the file
reads back as the drawing it was, connectors still joined. A fill that
fades is a `<linearGradient>` written just before its shape, which is
filled by it; the colour and the gradient as Vaector keeps them ride beside
it (`data-fill`, `data-gradient`), and those, not the definition, are what
Vaector reads back. An element's
`id` is the object's id: the one it was given, or `shape-N`.
Objects are numbered afresh, in the file's order, when a file is read;
the ids they were given stay.

Any other SVG is read ([svgin.ae](svgin.ae)) with aether-ui's own SVG
parser, path normalizer and transform parser, the front of its SVG loader;
where that loader paints the elements, Vaector makes objects of them:

- `rect`, `circle`, `ellipse`, `line`, `polyline`, `polygon`, `path` and
  `text` each become an object that is edited; a `<g>` holding two or more becomes a group;
- any path, relative commands and arcs included, comes down to `M L C Z`;
- `transform` is applied: a moved, scaled or turned shape stays a shape
  (the turn becomes its angle), a skewed or flipped one becomes a path;
- `fill`, `stroke`, `stroke-width` and `opacity` are read as attributes or
  from `style="..."`, and inherited from groups; the `viewBox` is fitted
  to the page;
- an element's `id` becomes the object's (of two with one id, the
  first keeps it).

What the drawing has no words for is **kept whole**, as an `svg` object:
an `<image>`, a `<use>`, and any element painted with a gradient or
pattern (its own, or one handed down by its group), clipped, masked or
filtered. The object holds that element's
markup with the definitions it uses and the transform and paint it
inherited, in a box on the page where AeVG's bounds put it. It is painted
by AeVG's own SVG loader, and it is moved, sized (keeping its
proportions), turned, ordered, grouped, connected, given an id and made fainter
like any object; its inside is not edited, and it keeps its own look. It
is saved as a nested `<svg>` with its own `viewBox`, so the file reads back
the same and other viewers show it. Opening says how many
(`2 kept whole, not editable inside`).

**What Vaector has no property for** is kept too, on the shape that said it,
and written back: how lines end and join, an opacity of the fill or the
stroke alone, fill rules, blend modes, markers, letter spacing and
underlines, a face by name, a class, a link, a `<title>` or an `<animate>`
inside. A group's opacity is over all of it together. The canvas shows what
it can, and no menu or panel has them: a script does, by SVG's names.

```rexx
'set 3 stroke-linecap round'      /* set; with nothing after it, taken away */
'get 3 fill-opacity'              /* RESULT is empty when it has none */
'get 3 details'                   /* the names of all it has */
'set 3 inside <title>A tip</title>'
'set 3 href https://example.com'  /* a link, round it in the file */
```

A script may give an object the names in [detail.ae](detail.ae), those that
begin `aria-`, and notes of its own that begin `data-x-`; it may change any
that came in a file. A name that draws takes only what SVG has for it. On a
group, one that SVG hands down is given to each in it.

A text of several looks (a `<tspan>` with a colour of its own), along a path,
stretched, down the page, or with its outline under its fill, is kept whole,
and painted as it is. The file's definitions, its
`<title>`, `<desc>` and `<metadata>` and what its `<svg>` says are written
back. A style sheet is put into the shapes it is about, and not written. What is not drawn (`display: none`) is hidden.

Opening says, on stderr and the status line:

- `kept, not shown here:` with the names: miter limits, `vector-effect`,
  `marker-mid`, and what is in a `<foreignObject>`;
- `comments left out:`, which its parser does not read;
- `left out:` what cannot be placed (an `<image>` with no size, a `<use>` of
  nothing, a group with nothing in it), and a paint it cannot read (`lab()`),
  painted grey.

A face by name is written back and drawn in the nearest of the three. An
`<image>` is painted when its picture is inside it (a `data:` href) or in a
file at its path; one whose picture is not found shows nothing, and is still
placed, selected by its box and saved. A text's box is as wide as its words in
the face they are drawn in (estimated where that cannot be read).

## The plain text file

A file not named `.svg` is read and written in the format Vaector had before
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

What Vaector does not do yet, and what of it has not been checked where,
is in [GAPS.md](GAPS.md). How what is here behaves at its
edges:

A window closed with changes not saved, or Open then, asks: Save, Don't save
or Cancel. Ended by a signal it does not. The icon strip, the Objects table and the icons are each one
stop for Tab, whose arrows go from one thing in it to the next, with Return or
Space to press it; a screen reader has what is in them on Linux and macOS, and not
on Windows yet. What is on the page neither reaches. The Objects table cuts a
long id or label to its column, by estimated widths. Connectors take
the box of a turned object, not its outline. Moving one point of a turned
shape puts the turn into its points: it looks the same, and its angle
reads 0.

## Building and testing

For 64-bit ARM Linux, with all it needs in one folder:
[Vaector on ARM](../../docs/vaector-on-arm.md).

`make vaector` needs an aether-ui checkout, beside this one by default
(`UI_DIR=/path/to/aether-ui` for another), with its submodule there:

```sh
git -C ../aether-ui submodule update --init   # ae2d, aether-ui's 2D core
```

It is the only part of RexxAE that needs one. `import ui` brings
aether-ui's native backend for this OS with it (aether-ui 0a8574c or
later, on Aether 0.1007.0 or later), so the build is one
`ae build vaector.ae --lib <aether-ui> --lib <aether-ui>/deps/ae2d`, with
no backend files or flags.

- [tests/test_vaector_doc.ae](../../tests/test_vaector_doc.ae): the drawing and
  its commands, with no window or Rexx.
- [tests/test_vaector_pointer.ae](../../tests/test_vaector_pointer.ae): the
  pointer's gestures and the buttons' actions, with no window.
- [tests/test_vaector_panels.ae](../../tests/test_vaector_panels.ae): the
  settings, the properties' rows and the Objects table's rows and drops,
  with no window.
- [tests/test_vaector_svg.ae](../../tests/test_vaector_svg.ae): SVG written, read
  back, and read from other tools' files. Needs aether-ui on the module
  path, as the next does; neither needs a display.
- [tests/test_vaector_paint.ae](../../tests/test_vaector_paint.ae): the pixels a
  drawing is painted as, on a windowless AeVG surface.
- [tests/test_vaector_icons.ae](../../tests/test_vaector_icons.ae): the command
  lists, and the icons, icon strip and Objects table as painted pixels.
- `make remote-test`: those specs, the remote session specs, and the
  process tests with Vaector headless
  ([tools/test_remote.sh](../../tools/test_remote.sh)).
- `make vaector-window-test`: the window itself through aether-ui's test
  driver, on a virtual display on Linux (`xvfb-run`) and the real one on
  macOS and Windows ([tools/test_vaector_window.sh](../../tools/test_vaector_window.sh)).
  Seven starts: the icon strip, popups, pointer, shift-click, centred
  drawing, line ends, the properties overlay and the Objects table; then
  Open, Save as and Export, their file dialogs answered by the driver
  (`AETHER_UI_HEADLESS=1`, `POST /prompts/answer`); then the menu bar. It
  rebuilds Vaector with `AETHER_UI_WITH_DRIVER=1`. By hand, run that build
  with `AETHER_UI_TEST_PORT=9222`: canvas 1 is the strip, 2 the drawing, 3
  the Objects table (`POST /canvas/N/click|move|release?x=&y=&mods=1`),
  `GET /widgets`, `GET /menus`, `GET /screenshot`.

| File | What it is |
|---|---|
| [vaector.ae](vaector.ae) | The application: the window, every command carried out, the file, the settings file, the in-app script and the remote listener's turn every 20 ms. |
| [doc.ae](doc.ae) | The drawing: objects, their order, groups, connectors, the selection, undo. Knows nothing of windows, sockets, SVG or Rexx. |
| [geom.ae](geom.ae) | Plain geometry and number text. |
| [ask.ae](ask.ae) | What a script's comments ask for, and the script with the answers in it. |
| [guide.ae](guide.ae), [photo.ae](photo.ae) | What `help` says; the drawing as a PNG, painted in memory, for a script or a file. |
| [handles.ae](handles.ae) | Where the selection's handles are, which one a press is on, and what dragging one does to its size. |
| [snap.ae](snap.ae) | Where a drag lands: in line with another object, or on the grid. |
| [command.ae](command.ae) | The command language `ADDRESS VAECTOR` speaks. |
| [pointer.ae](pointer.ae), [edit.ae](edit.ae) | What a press, drag and release do; what commands do to the selection. |
| [picture.ae](picture.ae) | A picture file measured from its first bytes, and the `<image>` that holds it. |
| [menus.ae](menus.ae), [settings.ae](settings.ae), [viewport.ae](viewport.ae) | The commands by name, their menus and their cells on the strip; the settings as text; where the page is on the canvas. |
| [props.ae](props.ae), [outline.ae](outline.ae) | The properties overlay's rows and edits; the Objects table's rows and what a drop does. |
| [watch.ae](watch.ae) | When a script run on every change is due, and its part in undo. |
| [layout.ae](layout.ae), [jot.ae](jot.ae), [wayround.ae](wayround.ae) | Joined shapes laid out as a tree; pasted text made into shapes; a right-angled way round boxes. |
| [letters.ae](letters.ae) | How wide words are in the face they are drawn in, lent to the drawing. |
| [icons.ae](icons.ae), [treeview.ae](treeview.ae) | The icons and the icon strip, and the Objects table, painted as AeVG shapes. |
| [iconset.ae](iconset.ae), [licences.ae](licences.ae) | Icons that others publish: reading what each serves, finding one, writing it with its credit; and the notices. |
| [fetch.ae](fetch.ae) | Getting them: all of Vaector that uses a network. |
| [iconview.ae](iconview.ae) | Those found, as a grid. |
| [names.ae](names.ae) | What is in those three pictures, said by name, role, state and place: for the window test, and for a screen reader, on macOS as yet. |
| [carry.ae](carry.ae) | One dragged from there to the page: where it lands. |
| [detail.ae](detail.ae) | What SVG says of a shape beside its properties: the names, and what they take. |
| [paint.ae](paint.ae) | The drawing painted as AeVG shapes. |
| [markers.ae](markers.ae) | A line's ends from another program, found in SVG for painting. |
| [svgout.ae](svgout.ae), [svgin.ae](svgin.ae) | SVG written; SVG read, on AeVG's parser. |
