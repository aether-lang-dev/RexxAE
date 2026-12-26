# Aether integration status

What is open between RexxAE and its toolchain, and nothing else. See the
[README](../README.md#build-and-test) for supported versions and totals.
Last gone through on 2026-12-26: Aether 0.1034.0, aether-ui 155d688. Nothing
here has been filed upstream. What Vaector itself lacks is in
[its gaps list](../examples/vaector/GAPS.md); requests of the stdlib are in
[stdlib wishes](aether-stdlib-wishes.md).

## Open

All aether-ui's. The Windows and macOS ones are the distance collaborator's,
from real input and screenshots on aether-ui 4ca103c (round 6, 2026-12-26),
not re-run on 155d688; the GTK one is reproduced here on 155d688.

- **GTK4: a menu bar first attached to a window already showing is not
  drawn.** `attach_menu_bar(0, bar)` after the window is up leaves no bar
  on the screen, while `menu_bar_shown(1)` and `GET /menubar` say there is
  one (they read what was asked, not what is drawn). A bar attached before
  the window shows can then be detached and attached again at will.
  Reproduced with a capture of the X display (GTK 4.14, also the
  collaborator's 4.24 and 4.6). Vaector works around it: it attaches the
  bar before the window shows and detaches it just after when the setting
  is off. The driver's `/screenshot` seems to leave the menu bar out too.
- **Win32: an overlay and a popup of buttons never paint.** Vaector's
  properties overlay exists at its size, visible and top of the z-order,
  and nothing of it shows; its View popup shows only the buttons the
  pointer passes over. Likely cause, by the collaborator's reading of the
  window styles: the overlay and the content stack are sibling children
  without `WS_CLIPSIBLINGS`, and the top-level window has no
  `WS_CLIPCHILDREN`, so the content paints over them. aether-ui did not
  reproduce this on its own Windows desktop; 155d688's fix is for an
  overlay stretching on resize, which is another thing.
- **Win32: the native file dialog is not modal.** Clicks still land on the
  canvas while it is open.
- **AppKit: a tab strip's labels.** At a fresh start Vaector's three tabs
  show a blank white pill; later the selected tab's label is white on
  white. Vaector styles nothing there.

## Resolved

| Issue | How |
|---|---|
| Trusted sandbox-call lifetime | Fixed by the toolchain. [Reproducer](../tests/repros/trusted_service_repeat.ae) and [regressions](../tests/test_trusted_service.ae); `make containment memcheck`. |
| Compiler/stdlib `@heap` annotation mismatch | Fixed by the toolchain; library builds exercise it. |
| EOF-aware line input | `io.fd_read_line_status`; `examples/remote/sender.ae` uses it. |
| `std.http` ignored the sandbox | Aether 0.1034.0 (#4230). [Probe](../tests/repros/http_sandbox_gate.ae) in `make containment`; it proves a direct request is refused, not pooled reuse, redirects or proxies. |
| aether-ui: menu bar on Win32, `<use>` order, sideways wheel, a menu bar that comes off, dashed strokes | aether-ui eb17c47. |
| aether-ui: canvas hooks deaf to touch, no word that a drag was called off, no `<image>` in the SVG loader | aether-ui 4ca103c. |
| aether-ui: a real right click on Win32 never reached `on_secondary_click`; an overlay stretched when the window was resized; "Under Remote Control" on a build with no driver; an AppKit split pane held to a canvas's height | aether-ui 155d688, which Vaector needs. Seen fixed by aether-ui on Windows; Vaector on it has run on Linux only. |
| A grey line across the canvas with a menu bar | Vaector's own: the page's edge was half off the page. Drawn inside it now. |
| No check mark on a setting's menu item | aether-ui had `menu_item_set_checked`; Vaector now calls it. |

The full text of the aether-ui issues and replies is
[archived](archive/2026-12-26-aether-ui-issues.md), with aether-ui's own
account in its `asks/REPLY-rexxae-draw-issues.md`. Older toolchain findings
are [archived](archive/2026-10-19-toolchain-findings.md) too.
