# Aether integration status

What is open between RexxAE and its toolchain, and nothing else. See the
[README](../README.md#build-and-test) for supported versions and totals.
Last gone through on 2026-12-26: Aether 0.1034.0, aether-ui 155d688. Nothing
here has been filed upstream. What Vaector itself lacks is in
[its gaps list](../examples/vaector/GAPS.md); requests of the stdlib are in
[stdlib wishes](aether-stdlib-wishes.md).

## Open

Two reports from Windows that aether-ui could not reproduce on 4ca103c. A
screenshot from the distance collaborator settles each (`VAECTOR_SHOTS`):

- The properties overlay did not paint over the canvases, only a caret.
  It may have been the overlay stretching on a resize, since fixed.
- A popup's buttons did not all repaint after another window covered them.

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
