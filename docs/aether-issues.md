# Aether integration status

What is open between RexxAE and its toolchain, and nothing else. See the
[README](../README.md#build-and-test) for supported versions and totals.
Last gone through on 2027-01-02: Aether 0.1062.0, aether-ui 0a8574c. Told to
the two projects' own sessions; nothing here has been filed upstream. What Vaector itself lacks is in
[its gaps list](../examples/vaector/GAPS.md); requests of the stdlib are in
[stdlib wishes](aether-stdlib-wishes.md).

## Open

**Aether, on Windows: `ae build` fails in a process with no console.** The
distance collaborator's round 9 (2026-12-27, 0.1038.0): run detached over
ssh (`setsid nohup`), the first compile failed twice, once with `fatal
error: error writing to -: Invalid argument` and once with `GCC not found.
Downloading MinGW-w64 GCC`, with gcc on PATH. The same build passes in the
foreground. Not reproduced here, where there is no Windows.

**Aether: a cross-build leaves an imported library off the link.** With
`ae build --target=aarch64-linux app.ae --lib DIR`, where `DIR/librexxae.so` is
the engine: one built for the target is not read at all ("unresolved import");
with this machine's own there, its interface is read, "unresolved import" is
printed all the same, and every function of it is undefined at the link.
`AETHER_LDFLAGS_EXTRA` is not passed on, so there is no way to name the right
one but a stand-in for `zig`. And a library made for a target has its `-o` path
for a soname, so a program linked to it looks for it there (0.1061.0, in
[Vaector on ARM](vaector-on-arm.md)).

**AeVG: `!important` in a style sheet does not tell over an element's own
`style`** (ae2d 76e75fe).

**aether-ui: what Vaector would use and did not find** (0a8574c): a colour
picker; a button that goes on while held; a scene written as a PDF.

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
| AeVG: text upright under a rotation; no scene as SVG; a `<tspan>`'s look, `<textPath>` and markers not painted; a parser that lost the order of mixed words; an arc's flags run together; two strings lost a style rule; masks over groups | aether-ui 181f7a7 (ae2d 9281d16), which Vaector needs. `runs.ae`, `geom.arcs_apart` and the reading of raw text are gone from Vaector, with no change in 477 logos drawn beside Chromium. |
| AeVG: gradients under a turn or in a box not square, blends, a path after `Z`, an italic with no face upright, a wide blur slow, a gradient that has more than its stops from another; no Edit menu on macOS | aether-ui c82fb61 (ae2d e2c1d91), which Vaector needs. |
| `string_array_get` on `map.keys_raw`'s keys read four bytes never set | Aether 0.1062.0. |
| What is painted told to no screen reader on GTK4, nor reached by keyboard; tabs some 130 wide; style rules by child, attribute or place, `vector-effect`, `context-stroke`, `paint-order`, `textLength`, `writing-mode` | aether-ui 0a8574c (ae2d 76e75fe), which Vaector needs: its own reading of style sheets is gone. |

The full text of the aether-ui issues and replies is
[archived](archive/2026-12-26-aether-ui-issues.md), with aether-ui's own
account in its `asks/REPLY-rexxae-draw-issues.md`. Older toolchain findings
are [archived](archive/2026-10-19-toolchain-findings.md) too.
