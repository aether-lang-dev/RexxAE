# Aether integration status

What is open between RexxAE and its toolchain, and nothing else. See the
[README](../README.md#build-and-test) for supported versions and totals.
Last gone through on 2026-12-27: Aether 0.1035.0, aether-ui 79d1cde. Nothing
here has been filed upstream. What Vaector itself lacks is in
[its gaps list](../examples/vaector/GAPS.md); requests of the stdlib are in
[stdlib wishes](aether-stdlib-wishes.md).

## Open

Nothing of Aether's own. These are aether-ui's, each reproduced here on
Linux on 79d1cde:

- **AeVG's SVG loader ignores `mask` on every element, and `clip-path`
  and `filter` on an `<image>`** (a clipped `<g>` around an image too).
  By pixels, offscreen: a rect clips and blurs as it should, a masked rect
  is painted whole, and an image is painted whole with any of the three.
  Vaector keeps such SVG whole and saves it as it came, so it only looks
  wrong in the window.
- **The driver cuts a drag to whole pixels:** `/widget/N/drag` reads `dx`
  and `dy` with `atoi` and `x` and `y` with `atof`
  (backend/aether_ui_test_server.c:1446). It shows only on a canvas that is
  not one pixel to a unit. Vaector's window test sends whole pixels.
- **A driven Escape goes to an overlay under a popped menu (GTK4).** With
  Vaector's settings overlay up and a menu popped over it,
  `/window/key?combo=Escape` closes the overlay. Not tried with a real key.
- **The driver's `/screenshot` of a window never presented**
  (`AETHER_UI_HEADLESS=1`, GTK4) has a blank strip where its menu bar is.
  In a window that is showing it is right, whether the bar was there at
  the start or came later.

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
| Aether's Windows manifest named no Windows version, so aether-ui's overlays, being layered child windows, never showed | Aether 0.1035.0 (#4234), which RexxAE is pinned to. aether-ui had worked round it without dimming or fades; that they are back is not yet seen on Windows. |
| aether-ui: a Win32 split pane took room from the canvas beside it and kept it; an AppKit truncated label widened the window | aether-ui 00fae1e, which Vaector needs. Vaector's window test passes whole on Windows (126, three runs) and macOS (125) with it. |
| A grey line across the canvas with a menu bar | Vaector's own: the page's edge was half off the page. Drawn inside it now. |
| No check mark on a setting's menu item | aether-ui had `menu_item_set_checked`; Vaector now calls it. |

The full text of the aether-ui issues and replies is
[archived](archive/2026-12-26-aether-ui-issues.md), with aether-ui's own
account in its `asks/REPLY-rexxae-draw-issues.md`. Older toolchain findings
are [archived](archive/2026-10-19-toolchain-findings.md) too.
