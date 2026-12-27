# Aether stdlib requests

These requests arise from the engine and its example adapters (the HTTP and
URL ones from the calculator example, removed on 2026-12-20). They concern
public APIs; Rexx parsing, declarations and approval policy remain RexxAE's
responsibility. Last checked against the stdlib of Aether 0.1035.0
(2026-12-27), by reading each module's `exports`: the first four below
are still not there. None has been filed upstream. Requests of aether-ui are in
[integration status](aether-issues.md).

## A public sandbox permission check

`std.sandbox` exports the grant builders, `enforce`, `enter` and `leave`,
and no way to ask whether the effective sandbox permits something. A public
`sandbox.check(category, resource)` would let a host adapter validate a
destination before acting, without the internal runtime symbol
`aether_sandbox_check` the calculator's adapter used. (The other half of
this request, `std.http` checking the sandbox itself, came in 0.1034.0; see
Already supplied.)

## Owned JSON deep clone

`std/json/module.ae` exposes constructors, setters and parsing, but no public
owned deep copy. The C implementation contained `deep_copy_into_arena` at
Aether `7b48889a`.
RexxAE's value copying currently serializes and parses to obtain independence.

A clone should work on roots and parsed subtrees, survive freeing its source,
preserve integer and string contents including embedded NUL, and leave the
source unchanged on failure. This would reduce conversion overhead in routine
and session value copying.

## Whole-URL parsing and resolution

`std/url/module.ae` exposes component encoding and query parsing. A public
whole-URL parser and relative-reference resolver would let adapters share the
HTTP implementation's parsing rather than build independent grammars.

Expose scheme, normalized host, effective port, userinfo presence and path.
Cover default ports, bracketed IPv6, mixed-case hosts, malformed authorities
and relative references. Parsing supplies facts; application policy decides
which destinations are approved. The calculator example used a deliberately
restricted endpoint grammar and refused redirects.

## Optional terminal line editing

A `contrib` helper for cursor editing, completion and history would improve the
native REPL. It should distinguish input, EOF and interruption, fall back for
piped input, and make persistent history an explicit filesystem choice.
This is an ergonomics request, not a blocker.

## An exact power of ten

`math.pow(10.0, 23.0) == 1.0e23` and `math.pow(10.0, 210.0) == 1.0e210` are
false on glibc, and MinGW's `pow(10, 300)` is out. C allows it, so this is a
wish for a correctly rounded `pow10(int)`. RexxAE parses `1eN` instead
(`values.power`).

## A multi-value return passed straight on

With `two() -> (int, int)` and `add(a: int, b: int)`, `add(two())` is E0200,
"expects 2 argument(s), got 1"; `a, b = two()` first works.

## Already supplied

`std.http` under a sandbox (0.1034.0): a request needs `tcp` on the host
and port it connects to, checked before the connection pool and on each
redirect hop, and on the origin as well as the proxy. `make containment`
runs [a probe](../tests/repros/http_sandbox_gate.ae) of the direct case.

EOF-aware `io.fd_read_line_status(fd)` reads scripts from stdin in
`examples/remote/sender.ae`. HTTP deadlines, explicit CA files, proxy/redirect
controls, streaming reads, exact TCP grants and strict JSON parsing supported
the calculator example while it existed. See the
[archived review](archive/2026-10-19-stdlib-review.md) for the original EOF probe.
