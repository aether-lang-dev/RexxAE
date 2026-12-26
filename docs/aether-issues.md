# Aether integration status

See the [README](../README.md#build-and-test) for supported compiler versions
and validation totals. Select and check the executable, not just the source
checkout revision; rebuild libraries and consumers together when switching it.

Last gone through on 2026-12-26, against Aether 0.1034.0 and aether-ui
eb17c47. Two issues are open, both aether-ui's and both found by Draw;
neither has been filed upstream. What Draw itself still lacks is in
[its gaps list](../examples/draw/GAPS.md).

## Open: a canvas's pointer hooks hear a mouse only (GTK4)

Found by reading aether-ui eb17c47 while giving Draw touch support
(2026-12-26); not yet confirmed with a finger on a screen.

`canvas_on_click`, `canvas_on_release` and `canvas_on_double_click` are a
legacy event controller that passes `GDK_BUTTON_PRESS` and
`GDK_BUTTON_RELEASE` for button 1 (`on_canvas_button_legacy`,
backend/aether_ui_gtk4.c). A finger arrives as `GDK_TOUCH_BEGIN`,
`_UPDATE` and `_END`, which that test turns away, so a canvas that draws
with these hooks would not be drawn on by touch.

Draw now takes every press through `on_drag` on the canvas's widget, a
`GtkGestureDrag`, which a finger and a button both make, and pairs double
taps itself (pointer.ae's `tapped`). That works, but it leaves things an
application has to do for itself:

- a double tap, since `canvas_on_double_click` is mouse-only;
- hover (`canvas_on_move` with nothing pressed), which Draw uses only to
  name the icon under the pointer, and which a finger has none of anyway;
- knowing when a drag was called off by a second finger: the gesture's
  `cancel` is not passed on, so Draw infers it from the pinch that follows.

Asked for: the canvas hooks hearing touch as they hear button 1, and
`on_drag` reporting a cancelled gesture (a phase 3, say).

## Open: AeVG's SVG loader draws no `<image>`

Found 2026-12-26, aether-ui eb17c47. vg/svg/loader.ae has no case for an
`<image>` element, so `vg.icon_open` of markup holding one draws nothing
for it, embedded (`data:` href) or not. Draw keeps such elements whole and
saves them, but shows an empty box, and has no "place an image" command
because the image could not be seen once placed. `vg.image` with
`image_bytes` exists for an application's own pictures; what is missing is
the loader making one from an `<image href="data:image/png;base64,...">`.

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

### aether-ui, found by Draw (resolved in aether-ui eb17c47, 2026-12-26)

Five things Draw (examples/draw) ran into, reported from this file and
answered in aether-ui's `asks/REPLY-rexxae-draw-issues.md`. Draw now needs
aether-ui eb17c47 or later, and its workarounds are gone.

- **`attach_menu_bar(0, bar)` in a `window { }` block did nothing on
  Win32.** 0 now means "the application" on every backend. Draw's timer and
  `attach_menu_bar_to_window(1, bar)` on Windows were removed.
- **A `<use>` with both `transform` and `x`/`y` was placed wrongly** by
  AeVG's loader and transpiler. Fixed there; Draw no longer writes such a
  `<use>` with its transform on a `<g>` around it.
- **The sideways wheel never reached a canvas on Win32.** The canvas now
  takes `WM_MOUSEHWHEEL`. Draw keeps Shift with the wheel as sideways, for
  a mouse with no tilt wheel.
- **No way to take a menu bar away.** `detach_menu_bar(0)`,
  `detach_menu_bar_from_window(win)` and `menu_bar_shown(win)` exist on
  GTK4, AppKit, Win32 and Android, and `attach_menu_bar` works while the
  window is up. Draw's `menu-bar` setting now switches at once.
- **No dashed strokes in AeVG.** `vg.dash(node, "6 3")` and
  `vg.dash_offset`, and the loader reads `stroke-dasharray`. Draw has a
  `dash` property, and SVG it keeps whole is painted dashed.

Draw's use of all five has been run on Linux (GTK 4.14) only.
