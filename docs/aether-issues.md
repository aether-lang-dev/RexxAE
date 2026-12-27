# Aether integration status

What is open between RexxAE and its toolchain, and nothing else. See the
[README](../README.md#build-and-test) for supported versions and totals.
Last gone through on 2026-12-26: Aether 0.1034.0, aether-ui 8cfbef9. Nothing
here has been filed upstream. What Vaector itself lacks is in
[its gaps list](../examples/vaector/GAPS.md); requests of the stdlib are in
[stdlib wishes](aether-stdlib-wishes.md).

## Open

**Aether: its Windows manifest names no Windows version.** Every program
`ae build` makes on Windows links `runtime/windows/aether.manifest`, which
sets the code page and long paths and no `supportedOS`. Windows then runs
the program as for Vista and withholds layered child windows, which is
what aether-ui's overlays, modals, scrims and toasts are: built with
0.1034.0 they were there and showed nothing (Vaector's properties and
settings overlays; built with 0.1020.0, which has no manifest, they show).
aether-ui 6782882 works round it with plain child windows, at the cost of
dimming and fades. Asked of Aether in aether-ui's
`asks/aether-manifest-supported-os.md`; not seen fixed in a release.

**aether-ui, not taken up:** the driver's `/screenshot` with a menu bar
attached is offset by the bar's height, where a capture of the screen is
right (GTK, and it seems AppKit).

**aether-ui: the driver cuts a drag to whole pixels.**
`/widget/N/drag` reads `dx` and `dy` with `atoi`
(backend/aether_ui_test_server.c), though `x` and `y` with `atof`, so on a
canvas that is not one pixel to a unit a driven drag lands up to a pixel
short. Reproduced here with a canvas 1.2% over size. Vaector's window test
sends whole pixels and allows one unit where the canvas is scaled.

**aether-ui, fixed in 00fae1e and not yet on its main** (its session's
word, 2026-12-27; found by the distance collaborator's round 8):

- Win32: the Objects table, asking for a little more than its pane had,
  took the room from the canvas (640 became 632) and the divider kept it.
  With the drag above, that was all eight of round 8's Windows failures.
- AppKit: a label with `text_truncate` widened the window to fit its text.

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
| A grey line across the canvas with a menu bar | Vaector's own: the page's edge was half off the page. Drawn inside it now. |
| No check mark on a setting's menu item | aether-ui had `menu_item_set_checked`; Vaector now calls it. |

The full text of the aether-ui issues and replies is
[archived](archive/2026-12-26-aether-ui-issues.md), with aether-ui's own
account in its `asks/REPLY-rexxae-draw-issues.md`. Older toolchain findings
are [archived](archive/2026-10-19-toolchain-findings.md) too.
