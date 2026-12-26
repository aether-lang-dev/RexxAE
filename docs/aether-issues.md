# Aether integration status

What is open between RexxAE and its toolchain, and nothing else. See the
[README](../README.md#build-and-test) for supported versions and totals.
Last gone through on 2026-12-26: Aether 0.1034.0, aether-ui 155d688. Nothing
here has been filed upstream. What Vaector itself lacks is in
[its gaps list](../examples/vaector/GAPS.md); requests of the stdlib are in
[stdlib wishes](aether-stdlib-wishes.md).

## Open

All aether-ui's, on 155d688. The Windows and macOS ones are the distance
collaborator's, from real input and screenshots (round 7, 2026-12-26); the
GTK one is reproduced here.

- **Win32: an item chosen from a popped menu does nothing.**
  `menu_popup_at` shows the menu, painted and with its check marks, and the
  chosen item's command never runs. `w32_menu_track` gives the menu the
  label's container as its owner, so `WM_COMMAND` goes to
  `stack_wnd_proc`, which handles only control notifications; only
  `app_wnd_proc` passes a menu id to `menu_dispatch_command`. The
  top-level window as owner, or `TPM_RETURNCMD`, would do it. Vaector
  shows its popups style as a menu bar on Windows until then.
- **Win32: an overlay and a popup of buttons never paint.** Vaector's
  properties and settings overlays and its Buttons style's rectangles
  exist, visible and top of the z-order, and nothing of them shows, though
  they take clicks and typing. Likely cause: the overlay and the content
  stack are siblings without `WS_CLIPSIBLINGS` (`0x52000000`) under a
  top-level without `WS_CLIPCHILDREN` (`0x14CF0000`).
- **AppKit and Win32: a driven click that pops a menu never answers.** The
  driver records a popped menu without showing it only for its secondary
  clicks (`aeui_popup_note`); a plain `/widget/N/click` whose closure calls
  `menu_popup` shows the real menu, whose own loop holds the main thread
  until a person dismisses it. GTK's does not wait. Vaector's window test
  does not press a label on those two.
- **GTK4: a menu bar first attached to a window already showing is not
  drawn,** while `menu_bar_shown(1)` and `GET /menubar` say it is. One
  attached before the window shows comes off and goes back on at will; one
  attached and detached before it shows does not. Vaector attaches it
  early and detaches it a tick later, at the cost of a bar seen for an
  instant at start.
- **The driver's `/screenshot` with a menu bar** is offset by the bar's
  height (GTK, and it seems AppKit): a blank strip at the top and the
  bottom cut off, where a capture of the screen is right.
- **Win32: the native file dialog is not modal.** Clicks still land on the
  canvas while it is open.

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
