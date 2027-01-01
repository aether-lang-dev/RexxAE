# Aether integration status

What is open between RexxAE and its toolchain, and nothing else. See the
[README](../README.md#build-and-test) for supported versions and totals.
Last gone through on 2026-12-31: Aether 0.1055.0, aether-ui 56928c9. Nothing
here has been filed upstream. What Vaector itself lacks is in
[its gaps list](../examples/vaector/GAPS.md); requests of the stdlib are in
[stdlib wishes](aether-stdlib-wishes.md).

## Open

**Aether, on Windows: `ae build` fails in a process with no console.** The
distance collaborator's round 9 (2026-12-27, 0.1038.0): run detached over
ssh (`setsid nohup`), the first compile failed twice, once with `fatal
error: error writing to -: Invalid argument` and once with `GCC not found.
Downloading MinGW-w64 GCC`, with gcc on PATH. The same build passes in the
foreground. Not reproduced here, where there is no Windows.

**aether-ui: AeVG's text stays upright under a rotation.** `vg.transform(t,
"rotate(...)")` on a `text` moves where it starts and draws it level, in a
window and offscreen (seen at 1c9e006; `shape_text` is the same in ae2d
b4a3c05), where
SVG turns it. The canvas can draw turned text (`canvas_fill_text_turned`).
Vaector paints turned words as outlines (`text_path_in`) meanwhile.

**Aether: `string_array_get` on what `map.keys_raw` gives reads four bytes
never set.** `MapKeys` counts in an `int` and `AetherStringArray` in a
`size_t`, so the bound an index is held to has rubbish in its upper half.
An index inside the array is read rightly; one outside may not be refused.
Valgrind says so of AeVG's `flatpath._generation_free`, at each picture
Vaector takes (0.1055.0, ae2d b4a3c05).

**AeVG: nothing writes a scene as SVG.** `load_svg` paints and keeps no
groups or ids; there is no way back. The scene has the group tree already.
[The request](aevg-scene-as-svg.md) is written and not sent. Vaector does not
wait for it: `svgout.ae` is its own.

**AeVG: two strings lost for each rule of a style sheet.**
`vg/grammar/css.ae`'s `register_css_style` calls `string_retain` on the
selector and the body it copied, and releases neither (ae2d b4a3c05, seen
with Valgrind). Vaector reads the rules it applies itself.

**AeVG: what its SVG loader reads and does not paint:** a `<tspan>`'s own
colour, face and weight (all are its text's), a `<textPath>`, a `<marker>`,
`stroke-miterlimit`. And its parser puts an element's words together before
what is inside it, so `a <b>c</b> d` cannot be told from `a d <b>c</b>`.
Vaector paints the first three itself (`runs.ae`, `markers.ae`).

**AeVG: an arc's flags run together are read as one number.**
`a192 192 90 00162 295` is `0 0 162 295` to SVG 1.1's grammar; the pattern in
`vg/svg/normalizer.ae` takes `00162` whole, and the rest of the path is wrong
or dropped (ae2d b4a3c05). Minified icons are full of it: Super Tiny Icons'
Chrome and Firefox. Vaector puts blanks in as it reads (`geom.arcs_apart`).

**AeVG: masks, filters and a `<use>` of a `<use>` in the SVG loader.** Of Super
Tiny Icons' 477 logos drawn by Vaector and by Chromium (2026-12-31), 464 look
the same. The others: `google_maps` (a `mask` over a group) and
`google_maps_old` (a `clipPath` of a `<use>`) are blank; `parrotos` has a stop
of `#0000`, four digits, painted black; `rclone` and `glitch` have CSS filter
functions.

## Resolved

| Issue | How |
|---|---|
| Trusted sandbox-call lifetime | Fixed by the toolchain. [Reproducer](../tests/repros/trusted_service_repeat.ae) and [regressions](../tests/test_trusted_service.ae); `make containment memcheck`. |
| Compiler/stdlib `@heap` annotation mismatch | Fixed by the toolchain; library builds exercise it. |
| EOF-aware line input | `io.fd_read_line_status`; `examples/remote/sender.ae` uses it. |
| `std.http` ignored the sandbox | Aether 0.1034.0 (#4230). [Probe](../tests/repros/http_sandbox_gate.ae) in `make containment`; it proves a direct request is refused, not pooled reuse, redirects or proxies. |
| aether-ui: menu bar on Win32, `<use>` order, sideways wheel, a menu bar that comes off, dashed strokes | aether-ui eb17c47. |
| aether-ui: canvas hooks deaf to touch, no word that a drag was called off, no `<image>` in the SVG loader | aether-ui 4ca103c. |
| aether-ui: a real right click on Win32 never reached `on_secondary_click`; an overlay stretched when the window was resized; "Under Remote Control" on a build with no driver; an AppKit split pane held to a canvas's height | aether-ui 155d688, which Vaector needs. Seen fixed in Vaector on Windows (round 8). |
| aether-ui: overlays and popups of buttons that never painted on Win32; a menu bar first attached to a showing window not drawn on GTK4; Win32's native file dialog not modal; a size pinned in a Win32 split pane not given room | aether-ui 6782882, which Vaector needs. Seen fixed in Vaector on Windows and GTK (round 8). |
| aether-ui: an item chosen from a popped menu did nothing on Win32; a driven click that pops a menu never answered on AppKit and Win32 | aether-ui 880be9e, which Vaector needs. Vaector's two workarounds are out: its popups style is popup menus on Windows, and its window test presses the labels everywhere. Seen fixed in Vaector on Windows and macOS (round 8). |
| Aether's Windows manifest named no Windows version, so aether-ui's overlays, being layered child windows, never showed | Aether 0.1035.0 (#4234). aether-ui had worked round it without dimming or fades; it has seen its own dialog dim again on Windows 11. |
| aether-ui: a Win32 split pane took room from the canvas beside it and kept it; an AppKit truncated label widened the window | aether-ui 00fae1e, which Vaector needs. Vaector's window test passes whole on Windows (126, three runs) and macOS (125) with it. |
| aether-ui: the SVG loader ignored `mask`, and clips and filters on an image or a group; the driver cut a drag to whole pixels, sent Escape past an open menu to the overlay under it (GTK4), and left the menu bar out of a headless screenshot | aether-ui 7c72d8c, which Vaector needs. All four retested here on Linux; masked, clipped and blurred SVG opened in Vaector is a pixel spec. Filters other than a blur are still not painted. |
| A grey line across the canvas with a menu bar | Vaector's own: the page's edge was half off the page. Drawn inside it now. |
| No check mark on a setting's menu item | aether-ui had `menu_item_set_checked`; Vaector now calls it. |
| aether-ui: an offscreen surface could not be given back; no picture could be read from the clipboard or put on it | aether-ui 1d6408d and 4995cd7. Vaector frees each picture it makes, and pastes and copies pictures; its memory stays level over 30 of them. |

The full text of the aether-ui issues and replies is
[archived](archive/2026-12-26-aether-ui-issues.md), with aether-ui's own
account in its `asks/REPLY-rexxae-draw-issues.md`. Older toolchain findings
are [archived](archive/2026-10-19-toolchain-findings.md) too.
