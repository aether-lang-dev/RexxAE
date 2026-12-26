# Aether integration status

What is open between RexxAE and its toolchain, and nothing else. See the
[README](../README.md#build-and-test) for supported versions and totals.
Last gone through on 2026-12-26: Aether 0.1034.0, aether-ui 4ca103c. Nothing
here has been filed upstream. What Vaector itself lacks is in
[its gaps list](../examples/vaector/GAPS.md); requests of the stdlib are in
[stdlib wishes](aether-stdlib-wishes.md).

## Open

**Fixed in aether-ui 155d688, not yet on its main** (the aether-ui session's
third-round reply, 2026-12-26, from real input on Windows 11). Vaector's
pin stays at 4ca103c until it is; then re-read this section.

| Issue | Vaector today |
|---|---|
| Win32: `on_secondary_click` on a canvas's widget never fired for a real right click (the canvas's own hook returned before `WM_CONTEXTMENU` was made). | Registers `canvas_on_right_click` as well. Once 155d688 is in, both fire on Win32 as on GTK4, and one can go. Never run on Windows with the second hook. |
| Win32: an overlay stretched over the whole window when the window was resized, which switching the menu bar does. | Nothing done here. |
| Every backend: "Under Remote Control" showed on a build with no driver when `AETHER_UI_TEST_PORT` was set. | Nothing done here. |
| AppKit: a canvas in a split view's pane given a taller `style_height` grew 6 px. | The window test asks about the table's width, not its height. |

**Reported and not reproduced by aether-ui** on 4ca103c; a screenshot from
the distance collaborator would settle each (`VAECTOR_SHOTS`):

- Win32: the properties overlay did not paint over the canvases, only a
  caret. (It may have been the stretching above.)
- Win32: a popup's buttons did not all repaint after another window
  covered them.

## Resolved

| Issue | How |
|---|---|
| Trusted sandbox-call lifetime | Fixed by the toolchain. [Reproducer](../tests/repros/trusted_service_repeat.ae) and [regressions](../tests/test_trusted_service.ae); `make containment memcheck`. |
| Compiler/stdlib `@heap` annotation mismatch | Fixed by the toolchain; library builds exercise it. |
| EOF-aware line input | `io.fd_read_line_status`; `examples/remote/sender.ae` uses it. |
| `std.http` ignored the sandbox | Aether 0.1034.0 (#4230). [Probe](../tests/repros/http_sandbox_gate.ae) in `make containment`; it proves a direct request is refused, not pooled reuse, redirects or proxies. |
| aether-ui: menu bar on Win32, `<use>` order, sideways wheel, a menu bar that comes off, dashed strokes | aether-ui eb17c47. |
| aether-ui: canvas hooks deaf to touch, no word that a drag was called off, no `<image>` in the SVG loader | aether-ui 4ca103c. |
| A grey line across the canvas with a menu bar | Vaector's own: the page's edge was half off the page. Drawn inside it now. |
| No check mark on a setting's menu item | aether-ui had `menu_item_set_checked`; Vaector now calls it. |

The full text of the aether-ui issues and replies is
[archived](archive/2026-12-26-aether-ui-issues.md), with aether-ui's own
account in its `asks/REPLY-rexxae-draw-issues.md`. Older toolchain findings
are [archived](archive/2026-10-19-toolchain-findings.md) too.
