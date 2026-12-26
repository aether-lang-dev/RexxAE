# Aether integration status

See the [README](../README.md#build-and-test) for supported compiler versions
and validation totals. Select and check the executable, not just the source
checkout revision; rebuild libraries and consumers together when switching it.

Last gone through on 2026-12-26, against Aether 0.1034.0 and aether-ui
4ca103c. What is open is aether-ui's on Win32 and AppKit, found by Vaector's
hand checks; none has been filed upstream. What Vaector itself still lacks is in
[its gaps list](../examples/vaector/GAPS.md).

## Open: Win32 differences found by Vaector's hand checks

Reported by the distance collaborator on 2026-12-26, with real input
(SendInput) on Windows 11, against aether-ui eb17c47; not reproduced here,
where there is no Windows, and not re-run against 4ca103c. None is caught
by the window test, which the driver plays.

- **`on_secondary_click` on a canvas's widget never fires for a real right
  click.** `canvas_wnd_proc`'s `WM_RBUTTONUP` acts only for the canvas's own
  `on_right_click` and `on_right_release`; the widget's hook waits on a
  `WM_CONTEXTMENU` that does not arrive (where it is lost is not
  confirmed). The driver's `/widget/{id}/secondary_click` calls the closure
  directly, so a driven test passes. Vaector now registers
  `canvas_on_right_click` as well, which that `WM_RBUTTONUP` does serve;
  that has not been run on Windows.
- **An overlay over canvases does not paint.** Vaector's properties overlay
  (`ui.overlay` of a card, top-end of the window) shows only a caret: its
  fields are under the canvas and the Objects panel, though they take
  clicks and typing. It looks like z-order among sibling windows.
- **A popup's buttons do not all repaint** after another window covered
  them: only the one under the pointer does (Vaector's View menu as buttons).
- **"Under Remote Control" shows on a build without the driver** whenever
  `AETHER_UI_TEST_PORT` is in the environment.
- **A grey line crosses the canvas** above the page while a menu bar is
  attached.
- **A menu item that turns a setting over shows no check mark** in the
  native bar. Vaector gives it none: whether aether-ui can is not looked into.

And one on AppKit, from the same run: a canvas in a tab's panel given a
taller `style_height` grows 6 px, not the 95 asked (GTK and Win32 grow
it), so Vaector's Objects table is wider but no taller when set for touch.

## Resolved issues

| Issue | Status and retained check |
|---|---|
| Trusted sandbox-call lifetime | Fixed by the tested toolchain. [Standalone reproducer](../tests/repros/trusted_service_repeat.ae) and [regressions](../tests/test_trusted_service.ae) cover repeated calls, restored authority and outer denial. Run `make containment memcheck`. |
| Compiler/stdlib `@heap` annotation mismatch | Resolved; no engine workaround required. Library builds exercise the declarations. |
| HTTP requests under a sandbox | Fixed in Aether 0.1034.0 (#4230, credited to this file): `std.http` asks the sandbox for `tcp` on the host and port it connects to, through a proxy on the origin too, before the pool is looked at and on every redirect hop; `http_ws_connect` likewise. Until then a request in a `sandbox.enforce` block with no tcp grant went out. [Standalone probe](../tests/repros/http_sandbox_gate.ae), run by `make containment`: refused on 0.1034.0, and it fails on 0.1023.0 as it should. It proves the refusal of a direct request; pooled reuse, redirects and proxies are the fix's own claim, not probed here. No RexxAE code makes HTTP requests (the calculator example that fenced this itself went on 2026-12-20). The public permission-check API asked for beside it is still a [wish](aether-stdlib-wishes.md). |
| EOF-aware line input | `io.fd_read_line_status(fd)` supplies `(line, eof, err)`; `examples/remote/sender.ae` reads scripts from stdin with it. The calculator console's tests of blank lines, EOF, CRLF and partial final lines went with that example on 2026-12-20. |

Old compiler versions, failure traces and standalone reproduction commands are
in the [archived toolchain findings](archive/2026-10-19-toolchain-findings.md).
Remaining API requests are in [stdlib wishes](aether-stdlib-wishes.md).

### aether-ui, found by Vaector (resolved in aether-ui eb17c47, 2026-12-26)

Five things Vaector (examples/vaector) ran into, reported from this file and
answered in aether-ui's `asks/REPLY-rexxae-draw-issues.md`. Vaector now needs
aether-ui eb17c47 or later, and its workarounds are gone.

- **`attach_menu_bar(0, bar)` in a `window { }` block did nothing on
  Win32.** 0 now means "the application" on every backend. Vaector's timer and
  `attach_menu_bar_to_window(1, bar)` on Windows were removed.
- **A `<use>` with both `transform` and `x`/`y` was placed wrongly** by
  AeVG's loader and transpiler. Fixed there; Vaector no longer writes such a
  `<use>` with its transform on a `<g>` around it.
- **The sideways wheel never reached a canvas on Win32.** The canvas now
  takes `WM_MOUSEHWHEEL`. Vaector keeps Shift with the wheel as sideways, for
  a mouse with no tilt wheel.
- **No way to take a menu bar away.** `detach_menu_bar(0)`,
  `detach_menu_bar_from_window(win)` and `menu_bar_shown(win)` exist on
  GTK4, AppKit, Win32 and Android, and `attach_menu_bar` works while the
  window is up. Vaector's `menu-bar` setting now switches at once.
- **No dashed strokes in AeVG.** `vg.dash(node, "6 3")` and
  `vg.dash_offset`, and the loader reads `stroke-dasharray`. Vaector has a
  `dash` property, and SVG it keeps whole is painted dashed.

Vaector's use of all five has been run on Linux (GTK 4.14) only.

### aether-ui, second round (resolved in aether-ui 4ca103c, 2026-12-26)

Answered in the same reply file. Vaector now needs aether-ui 4ca103c or later.

- **A canvas's pointer hooks heard a mouse only (GTK4).** Confirmed there
  with real touch events and fixed: `canvas_on_click`, `_release`,
  `_double_click` and `_move` hear the first finger. A drag called off
  (a second finger, the toolkit taking the touch, capture lost on Windows)
  ends with its one phase 2, where `drag_cancelled()` reads 1. Vaector keeps
  `on_drag` for its presses, as it works on every backend, and now reads
  `drag_cancelled()` to give a gesture up; it still gives one up when a
  pinch begins with a drag under way, for a toolkit that does not say.
  aether-ui checked this with touch events over GTK's Broadway backend, not
  a finger; Paul's Chromebook, on eb17c47, "superficially appears to work".
- **AeVG's SVG loader drew no `<image>`.** It now draws one from a `data:`
  href or a file's path, decoded once. An `<image>` in an opened SVG is
  painted, and Vaector has Place an image. Not in the loader: `clip-path` and
  filters on an image, alignments other than the middle.
