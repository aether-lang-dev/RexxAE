# Aether stdlib requests

These requests arise from the engine and its example adapters (the HTTP and
URL ones from the calculator example, removed on 2026-12-20). They concern
public APIs; Rexx parsing, declarations and approval policy remain RexxAE's
responsibility. Last checked against Aether 0.1038.0
(2026-12-27): the two below are still not there. Requests of aether-ui are
in [integration status](aether-issues.md).

## Optional terminal line editing

A `contrib` helper for cursor editing, completion and history would improve the
native REPL. It should distinguish input, EOF and interruption, fall back for
piped input, and make persistent history an explicit filesystem choice.
This is an ergonomics request, not a blocker.

## A multi-value return passed straight on

With `two() -> (int, int)` and `add(a: int, b: int)`, `add(two())` is E0200,
"expects 2 argument(s), got 1"; `a, b = two()` first works.

## Already supplied

Aether 0.1038.0 (its #4238), each tried here on Linux:

- `sandbox.check(category, resource)`: whether the sandbox in force allows
  something, for a host adapter that acts without std.
- `json.clone(value)`: an owned deep copy. The engine copies values with it
  (`values.clone`), where it encoded and parsed; no faster in a script,
  whose variables are kept as text.
- `url.parse` and `url.resolve` (RFC 3986). Nothing here reads URLs now.
- `math.pow` of ten to a whole power is exact, from a table (all 616 checked
  on Linux; `number_text` on Windows is the case to watch), so the engine's
  own `values.power` is gone.

`std.http` under a sandbox (0.1034.0): a request needs `tcp` on the host
and port it connects to, checked before the connection pool and on each
redirect hop, and on the origin as well as the proxy. `make containment`
runs [a probe](../tests/repros/http_sandbox_gate.ae) of the direct case.

EOF-aware `io.fd_read_line_status(fd)` reads scripts from stdin in
`examples/remote/sender.ae`. HTTP deadlines, explicit CA files, proxy/redirect
controls, streaming reads, exact TCP grants and strict JSON parsing supported
the calculator example while it existed. See the
[archived review](archive/2026-10-19-stdlib-review.md) for the original EOF probe.
