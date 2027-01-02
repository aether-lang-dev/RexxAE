# Working on RexxAE

RexxAE is a C-linkable Rexx engine written in Aether, maintained by Paul and
Nic. The engine must run in native, OS-installable applications without a
JavaScript runtime. C examples and ABI tests are appropriate; implement the
language and builtins in `.ae` files.

## References and scope

- `../RexxJS/core/src/` is the primary dialect reference. Read actual
  registration, argument conversion and runtime behavior as well as docs.
  Metadata can be stale and converter helpers are not language functions.
- `../spraedsheet/` supplies formula and automation integration cases.
- `/home/paul/scm/sae/` supplies embedding, explicit host APIs and control-bus
  examples. The host owns effects and transport.
- `/home/paul/scm/aether/` contains the compiler, `std/` and `contrib/`.
  Prefer these facilities to new C code or an npm dependency. The dev-tree
  `build/ae` may differ from the installed `ae`; check the executable version.
  README.md is authoritative for supported toolchain versions and validation totals.
- Keep reference checkouts unchanged unless the user asks otherwise.
- The worked example is Vaector (`examples/vaector`): an aether-ui diagramming
  application, painted with AeVG and saved as SVG, that Rexx scripts in-app
  and, over `examples/remote`'s sealed wire, from other processes. It is the
  only part of this repo that needs an aether-ui checkout, with its `deps/ae2d` submodule (`UI_DIR`, a
  sibling by default); `make remote-test` runs its specs and the process
  tests with Vaector headless. Keep its layers apart: `doc.ae`, `detail.ae`, `iconset.ae`, `licences.ae`, `geom.ae`,
  `command.ae`, `guide.ae`, `layout.ae`, `jot.ae`, `wayround.ae` and `svgout.ae` import no aether-ui (the remote session and
  `build/rexx` use them), nor do `pointer.ae`, `handles.ae`, `snap.ae`, `ask.ae`, `edit.ae`, `menus.ae`,
  `settings.ae`, `props.ae`, `outline.ae`, `watch.ae`, `viewport.ae`, `carry.ae` and `picture.ae`; `svgin.ae`, `paint.ae`, `markers.ae`, `photo.ae`,
  `letters.ae`, `icons.ae`, `iconview.ae`, `treeview.ae` and `names.ae` use aether-ui's pure modules and are specified
  without a display; only `vaector.ae` opens a window, and only `fetch.ae`
  uses a network: its addresses are written there, what it brings is
  `iconset.ae`'s to check, and tests stand in for them
  (`tools/icons_stand_in.py`). Every command has a
  name in `menus.ae` and is carried out in `vaector.ae`'s `perform`: add one
  there, not a button of its own. A script's command is in `guide.ae`'s text too,
  which a spec holds it to: agents read it. `examples/remote/mcp.ae` stays a front
  to `rexx send`, knowing no application. Check
  the window through aether-ui's test driver (`make vaector-window-test`), not
  by compiling alone. What is painted to be pressed is said in `names.ae`, and the
  window test finds it there by name, then presses where it says. What Vaector lacks, and what of it is unverified where,
  is the checklist `examples/vaector/GAPS.md`: take an item out in the
  change that closes it, and add one when a gap is found; keep
  `docs/aether-issues.md` and `docs/aether-stdlib-wishes.md` current the
  same way, re-read against each new Aether or aether-ui. Spraedsheet is a compatible sibling (RexxJS), reached by
  `make remote-sheet-test`, not a RexxAE example.
- Preserve RexxJS compatibility where tested. Record unsupported features,
  semantic restrictions and proposed omissions explicitly. npm dependence
  alone does not decide whether a feature belongs in RexxAE.

## Tests are part of the implementation

We love tests. Use **Aether's `std.spec`** for native unit and execution
specifications. Keep them under `tests/test_*.ae`, runnable with `ae test`
or directly with `ae run`. Test observable behavior and important edge cases,
including invalid arguments, nesting, ownership and suspension/resumption.

Retain the other complementary layers:

- Python/ctypes tests exercise the public C ABI and independent contexts.
- Differential fixtures execute identical source on RexxAE and RexxJS and
  compare output, ADDRESS requests and exit status. A passing direct builtin
  test alone is not evidence of parser or function-call compatibility.
- Native C examples prove linking and application dispatch. Use Valgrind or
  an equivalent memory checker when allocation/lifetime paths change.
- Both **C and Aether binary consumers** are required. `tests/test_binary_import.ae`
  imports the compiled library with `import rexxae`, without an engine source
  import. Test self-contained and shared-runtime variants (`make binary-test`).
  Source-import specs do not substitute for this. Direct invocations need
  `--lib build` or `--lib build/aether`.
- Keep known compatibility differences in `tests/known_differences.json`, asserting
  both native and reference results. Do not count these cases as parity.
- RexxAE extensions (builtins RexxJS lacks: `CRON_*`, `LOG_*`, `PORT_FOR`, `X2D`, `D2X`) live in
  `EXTENSION_FUNCTIONS` (`src/evaluate.ae`), under `rexxae_extensions` in
  `tests/guest_functions.json`, and as `kind: rexxae_extension` entries in
  `tests/known_differences.json`. They are never parity; see
  docs/cron-and-logging.md.

Run the relevant specs while developing and `make test parity` before
finishing a change. Use `make -B test parity memcheck` to rebuild all consumers
against the supported compiler listed in `README.md`. When selecting another
compiler, check both `ae` and `aetherc` versions. Do not hide failing fixtures,
silently skip available tests, or describe untested functionality as parity.
Do not run builds and tests against a compiler being rebuilt concurrently.

## Engine boundaries

Keep the library build capability-empty (`--emit=lib`, no grants) unless an
explicitly separate host adapter requires effects. Scripts reach application
commands through the embedding API. Future native functions, modules and
typed values must preserve explicit host authority.

RexxJS's current `main` is the reference; the Makefile's `REXXJS_GREEN` names
the commit parity was last green against (README.md says how to move it). PROCEDURE/EXPOSE isolates script variables and
restores argv for PROCEDURE calls; plain calls still share. Never snapshot or
restore host registries, grants, program instructions or other private state
as procedure variables. Exercise CALL
frames with recursion, loop unwinding, suspended host requests and both binary
library variants whenever changing execution/cache ownership.

The console session API rexxae_create_next accepts only terminal contexts and
copies v:/h: entries plus ADDRESS selection and the env:/env_auth: entries that
`ADDRESS "target" [AUTH "secret"] AS name` records (names, not authority: the
host decides at each command what a target may reach). Never add pending requests, private
execution metadata or guest-controlled authority to that inheritance. Contexts
are independently owned; test both binary consumers and denial after reentry.

The ABI is currently experimental. Document changes in `include/rexxae.h`
and README. Inputs are copied; output payloads are borrowed. Context teardown
must free owned resources, including on errors and pending host operations.
Unsupported syntax or unavailable functions should produce useful errors.

Keep source analysis and the function disposition inventory reproducible.
Distinguish implemented, planned native, host-provided, optional and omitted
features. User decisions override provisional recommendations.

Use a small host harness to prove embedding contracts. Python/ctypes is a
valid host; recreating the spreadsheet is unnecessary. Existing applications
are integration references, not required implementation work.

## Cancellation

`rexxae_cancel(ctx, reason)` is the only thread-safe entry point. The public
handle is an immutable map holding the engine map and an `std.sync` atomic cell;
cancel publishes a heap copy of the reason there and never touches the engine
map. `core_step` polls the cell before each instruction and before returning a
pending COMMAND/FUNCTION. Internal engine functions are `core_*`; the public
`rexxae_*` exports are thin wrappers. `std.sync`, `std.mem` and `std.bytes` are
in the reviewed import list for this alone. See README "Cancellation".

## Worker process

`worker/worker.ae` (the child) runs a script in a sandboxed child process
for a host using Aether's `std.guest`; the protocol and the worker's half of
it are `std.guest.child` (Aether's `std/guest/README.md`), so the worker is
engine glue only. Keep it that way: a protocol change belongs in std.guest,
not here. The worker compiles the engine in from source, so it needs no
grants, and runs its script inside `child.run`, which enters
`sandbox.enforce` with no grants before the first step;
`tools/check_containment.py` holds that and the worker's own import
allowance, which is separate from the engine's and must not widen it.
The host spawns with `sandbox.spawn_socket` (fail
closed); `guest.launch_uncontained` stays the only uncontained path, by
name. Every exchange has a host deadline, then CANCEL (the worker uses
`rexxae_cancel`), then a kill after the grace. `make worker-test` needs an
Aether with `std.guest`, newer than the pinned release; do not move the pin
for it. Containment can only be exercised on Linux; macOS proves the
fail-closed refusal and the protocol.

## Containment is a required contract

Read `/home/paul/scm/aether/docs/containment-sandbox.md`; sae's
`docs/architecture.md`, `docs/page-services.md`, `services/files/module.ae`,
`tests/check_layers.sh` and `tests/spec_globals.ae` are embedding references.
Keep all public engine entry points @pure. Engine stdlib imports and the guest
builtin surface are deliberately pinned by `tools/check_containment.py` and
`tests/guest_functions.json`; widening them is an explicit capability review.
Do not rely on --emit=lib alone: the inspected compilers permit std.file
without an fs grant, while @pure rejects calls into it, including transitively.

Run `make containment` for the trusted-service lifetime regressions, both
actual binary-library variants and compiler
rejection probes. Guest services must be absent unless mounted, validate
argument types/resources, and fail closed. ADDRESS is a request, never an
implicit shell. Aether service adapters should retain a service-specific
sandbox fence beneath their own validation; a trusted service cannot widen
an outer container's grants. Keep deny-all, nested grants, frozen grants,
registry isolation, dynamic-name/typed-argument spoofing and suspension tests.
Add a regression probe whenever introducing an effect-capable builtin or
adapter. Do not claim in-process containment covers native memory corruption,
complete resource quotas, or an end-to-end network path that was not tested.

Future INTERPRET, module loading and script callbacks must retain the original
context's mounted services and containment on every entry and resume. Never
inherit ambient host authority or run generated native/JS code to implement
those language features. Keep sae's completed boundaries distinct from its
roadmap when citing it as a precedent.

## Updated reference audit

RexxJS's current `main` is the target (`REXXJS_GREEN` in the Makefile);
spraedsheet vendors RexxJS through a `../RexxJS` link, so the shared core
source files match. docs/reference-update.md records current
gaps; docs/reference-audit.json retains the dated measurements. README.md
contains validation totals. Variable-led ADDRESS clauses use the normal host
request path. Assigned CALL expressions need a reference
semantics decision; do not copy surprising reference parser output silently.
`make reference-audit` characterizes both pins using
tests/reference_update_20261019.json; it is not a compatibility pass.
`make parity` stays strict. Keep script-derived tail substitution distinct
from literal host JSON/property access. Do not move migration failures into
known differences or weaken containment to make a newer reference compatible.

Current toolchain issues and a standalone trusted-service reproducer are in
docs/aether-issues.md. Record failures honestly; do not modify read-only
reference/toolchain checkouts to hide them.

REQUIRE has a capability-empty parser profile: a quoted module reference and
an optional literal AS alias are passed to an explicitly mounted REQUIRE
resolver as FUNCTION arguments. Preserve RexxJS prefix semantics and the
function/ADDRESS distinction. Relative references are not automatic network
grants. No example mounts a resolver now (the calculator's went with it on
2026-12-20); a future one must bound what it downloads and runs, refuse
redirects and proxies, and never widen an enclosing sandbox. Test both
binary consumers and unmounted-loader denial.

## Documentation maintenance

Keep main guides focused on current usage, contracts and limitations. Put dated
investigations and superseded plans in docs/archive with an explicit historical
label. README.md owns supported toolchain versions and validation totals;
other guides link there rather than duplicating counts. Keep generated function
inventories reproducible through their generator.
