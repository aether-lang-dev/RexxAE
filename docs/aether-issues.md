# Aether integration status

See the [README](../README.md#build-and-test) for supported compiler versions
and validation totals. Select and check the executable, not just the source
checkout revision; rebuild libraries and consumers together when switching it.

## Open: HTTP transport sandbox checks

Inspection of Aether's `std/net/aether_http.c` at commit `7b48889a` found that
its C dial/pool paths lack the sandbox gate used by the TCP connector. This is
source evidence; a live HTTP escape has not been reproduced in this workspace.

No RexxAE code makes HTTP requests now. The calculator example, whose adapter
worked around this (exact destinations, no redirects or proxies, and the
internal `aether_sandbox_check_slow` inside an installed enforcement block
before transport), was removed on 2026-12-20; it is in git history before
then. The finding still applies to any host adapter that would use
`std.http`.

The upstream request is to gate HTTP sends, pooled reuse and every redirect or
proxy destination under the effective sandbox. A public permission-check API
would also remove the adapter's dependency on an internal runtime symbol.
No upstream issue has been filed for this follow-up.

## Open: aether-ui differences found by Draw on Windows

Found on Windows 11 (MSYS2) against aether-ui 25f41a2, on 2026-12-25. Draw
works around the first two; none has been filed upstream.

- **`attach_menu_bar(0, bar)` in a `window { }` block does nothing on
  Win32.** `aether_ui_menu_bar_attach` returns when `app_handle < 1`, and
  inside the block no application exists yet; GTK and AppKit ignore the
  handle, and aether-ui's own `command_demo` passes 0. Draw also calls
  `attach_menu_bar_to_window(1, bar)` from a timer on Windows. The request
  is for the three backends to agree on what 0 means.
- **A `<use>` with both `transform` and `x`/`y` is placed wrongly by AeVG's
  SVG loader** (`walk_use`): it composes `translate(x y)` before the
  transform, where SVG has the transform outside. Draw writes such a
  `<use>` with its transform on a `<g>` around it (svgin.ae's `markup_of`).
- **The sideways wheel never reaches a canvas on Win32:**
  `canvas_wnd_proc` handles `WM_MOUSEWHEEL` and not `WM_MOUSEHWHEEL`, so
  `canvas_on_scroll`'s dx is always 0. Draw takes Shift with the wheel as
  sideways on every backend.

## Open: aether-ui has no way to take a menu bar away

Draw's `menu-bar` setting (examples/draw) chooses between a menu bar and
buttons that open rectangles of buttons. It takes effect at the next start
because aether-ui (ef0f45c) can attach a menu bar (`attach_menu_bar`,
`attach_menu_bar_to_window`) and cannot detach or hide one: there is no
`detach_menu_bar`, and the bar's widget handle is not given back, so
`set_hidden` cannot reach it. On GTK4 the bar is a `GtkPopoverMenuBar`
packed above the window's content, on Win32 `SetMenu`, on macOS the
application's menu.

The upstream request is a `detach_menu_bar(app)` (and the per-window form)
that works while the window is up, on all three backends, with
`attach_menu_bar` usable again afterwards. With it Draw's setting would
switch at once. No upstream issue has been filed. Confirmed against
25f41a2 on GTK4, AppKit and Win32.

## Open: AeVG has no dashed strokes

Draw (examples/draw) keeps `stroke-dasharray` only inside SVG it keeps
whole; it has no dash property of its own, because aether-ui's AeVG
(ef0f45c) has no verb for one: `vg.stroke` takes a colour and a width, and
`linecap` and `linejoin` are the only other stroke settings. Dashes could
be faked by cutting each path into pieces, but a curve's pieces need
arc-length sampling that belongs in AeVG's flattener, not in an example.

AeVG's SVG loader ignores `stroke-dasharray` as well, so dashes inside SVG
that Draw keeps whole are painted solid (they are still saved).

The upstream request is a `vg.dash(node, "6 3")` (and an offset), honoured
by the GTK, pixel and recording backends and by the loader. No upstream
issue has been filed. Confirmed against 25f41a2.

## Resolved issues

| Issue | Status and retained check |
|---|---|
| Trusted sandbox-call lifetime | Fixed by the tested toolchain. [Standalone reproducer](../tests/repros/trusted_service_repeat.ae) and [regressions](../tests/test_trusted_service.ae) cover repeated calls, restored authority and outer denial. Run `make containment memcheck`. |
| Compiler/stdlib `@heap` annotation mismatch | Resolved; no engine workaround required. Library builds exercise the declarations. |
| EOF-aware line input | `io.fd_read_line_status(fd)` supplies `(line, eof, err)`; `examples/remote/sender.ae` reads scripts from stdin with it. The calculator console's tests of blank lines, EOF, CRLF and partial final lines went with that example on 2026-12-20. |

Old compiler versions, failure traces and standalone reproduction commands are
in the [archived toolchain findings](archive/2026-10-19-toolchain-findings.md).
Remaining API requests are in [stdlib wishes](aether-stdlib-wishes.md).
