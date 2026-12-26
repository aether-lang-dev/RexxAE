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

## Resolved issues

| Issue | Status and retained check |
|---|---|
| Trusted sandbox-call lifetime | Fixed by the tested toolchain. [Standalone reproducer](../tests/repros/trusted_service_repeat.ae) and [regressions](../tests/test_trusted_service.ae) cover repeated calls, restored authority and outer denial. Run `make containment memcheck`. |
| Compiler/stdlib `@heap` annotation mismatch | Resolved; no engine workaround required. Library builds exercise the declarations. |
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
