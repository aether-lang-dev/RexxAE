# RexxAE

RexxAE is a Rexx interpreter for applications to embed. It is a scripting and
macro language an application offers its own users, and a way for one
application's scripts to drive another. ARexx played that part on the Amiga:
applications opened a port, and any script could `ADDRESS` them. RexxAE gives
native applications the same thing without a JavaScript runtime. Scripts name
the applications they reach, and the host application decides what each
command does and whether it may run.

It is written in Aether and ships as a **C library and an Aether binary
library**. The default library has no fs/net/os/extern capability grants:
applications supply effects through explicit host requests. RexxJS is the
dialect reference; spraedsheet and sae supply integration examples.

This is a working implementation slice, not a complete port. It has typed
values, 104 RexxJS builtins with limited profiles, nine RexxAE extensions
(static logging, cron and `PORT_FOR`, not in RexxJS), registered application functions, labeled routines with CALL/RETURN,
comparisons, IF/ELSE, SELECT and DO loops that suspend and resume across host calls.

Current references are RexxJS `30fce5c` and spreadsheet `9358453`
(vendoring `30fce5c`). Strict differential fixtures match both reference
engines. Combined ADDRESS clauses support quoted and variable-led commands.
`LET x = CALL f ...` gives f's RETURN value, as RexxJS has since `5d96050`;
assigned CALL with comma or expression arguments remains unsupported. Its
unsupported boundary cases are not counted as passing parity. See
[the reference report](docs/reference-update.md) for the concrete gaps.

## Build and test

Targets Aether **0.1002.0**, which is also the floor (the current release; nothing older is supported); requires a C compiler and make. Tests require Python 3; differential
tests and inventory generation also need Node.js and a RexxJS checkout.
No npm install is required.

```sh
make                            # self-contained library and C counter host
make aether-lib                 # shared-runtime variant for Aether consumers
make test                       # std.spec, binary linkage, ctypes, host harness
make repl                       # console session; = expression, :help, :begin / :run
make parity REXXJS=../RexxJS     # strict comparison with the selected checkout
make reference-audit             # characterize standalone and vendored targets
make binary-test                # both Aether binary-library variants
make containment                # runtime escape probes and compiler guards
make memcheck                   # requires Valgrind
make inventory check-inventory  # function/dependency analysis
```

Install and select the release with `ae version install 0.1002.0` and
`ae version use 0.1002.0`, then confirm both `ae` and `aetherc` in `ae version`.
Alternatively, an official release extracted to
`build/toolchains/aether-0.1002.0` is selected automatically by Make; it sets
`AETHER_HOME` to keep that compiler and stdlib together. `AE=/path/to/ae`
overrides the executable; an extracted installation also needs its matching
`AETHER_HOME=/path/to/release`.
Check `ae version` before testing; installed and development executables can
differ. Use `make -B` when switching compilers to rebuild libraries and
consumers together. Make keeps its Aether cache under
`build/cache`.

[Validation results](#verification-and-references) cover Linux and macOS, both
library variants and containment. [Aether integration status](docs/aether-issues.md)
records open transport concerns and resolved toolchain regressions.
Tested on macOS (arm64) and Linux (x86_64, Ubuntu 22.04, with Valgrind);
Windows remains untested. Static/object packaging is a follow-up.

## Console REPL

`make repl` starts a Python console around the native Aether engine. Variables
persist without replaying earlier entries:

```text
rexx> LET total = 10
rexx> = total * 2
20
rexx> :show total
10
```

Use `:begin` / `:run` for multiline Rexx, `:reset` to clear session state and
`:quit` to exit. The default console mounts no effect services and vetoes
application commands. [repl.md](docs/repl.md) describes ownership, error recovery,
cancellation and session behavior.

## Remote example: Rexx from one process to another

In [examples/remote](examples/remote/README.md) an Aether application (a
stock room) embeds the compiled library and takes Rexx from controllers in
other processes: single lines that share a session, values, and whole
scripts, every line each way sealed with a key. It is reached at a port
(a number, or a name by the port-calculator formula, `PORT_FOR`) with a key
that an `AUTH` reference leads to, by whatever means the application's
developer chooses; or, as sae's control bus finds a sae application, by its
name, through a courier file only this user can read. Several controllers
may stay connected at once, each with its own session.

Its controller `drive` embeds RexxAE, and its scripts name what they reach:
`ADDRESS "port:stockroom" AUTH "stockroom" AS STOCK` and
`ADDRESS "Spraedsheet" AS SHEET` (RexxJS's registration form, with a port or
an application's name as the target). Spraedsheet is a sae application whose
interpreter is RexxJS; one script can read the stock room and write into
Spraedsheet. `make remote-test` runs its specs and the processes;
`make remote-sheet-test` adds Spraedsheet and needs sae and spraedsheet
checkouts.

## TinyWeb calculator demo

The optional [calculator demo](docs/calculator.md) adds a native Aether console,
an explicitly imported Rexx `CALC` function, and a TinyWeb HTTPS endpoint using
pure-Aether TLS 1.3. It uses the same released compiler and stdlib as the core
engine, including EOF-aware terminal input.

The [calculator script](examples/calculator/calculator.rexx) explicitly imports
its API before calling it:

```rexx
/* @seeks http.post https://localhost:8443/calculate */
/* @purpose Remote calculator operations */
/* @seeks http.get /static/calculator.rexx */
REQUIRE "/static/calculator.rexx"
SAY CALC('add', '0.1', '0.2')
```

`REQUIRE "/static/calculator.rexx" AS remote` instead exports `remote_CALC`, matching
RexxJS's prefix semantics. Permission approval and module import are separate.
See [importing the calculator API](docs/calculator.md#importing-the-calculator-api)
for alias rules, URL resolution and separate GET/POST permissions.
The function is defined in the [served Rexx module](examples/calculator/static/calculator.rexx).

### Local integration checks

```sh
make calculator-test
python3 tools/test_calculator_tls.py
```

The terminal runner writes `build/calculator/tls-report.json` and logs. Offline
specs cover protocol validation, endpoint policy, enclosing sandbox restrictions,
native EOF/session behavior and TLS keypair validation. Live TLS checks need
sockets: run the integration runner above. Deployment templates
under `deploy/calculator` are not installed or provisioned automatically.

For local testing without SSL, start the Aether server in one terminal:

```sh
make calculator
CALC_HTTP=1 ./build/calculator/calculator-service
```

In a second terminal, run the native REPL and the local test script:

```sh
CALC_ENDPOINT=http://localhost:8080/calculate \
CALC_PROGRAM=examples/calculator/calculator-local.rexx ./build/calculator/calculator-console
```

The native console asks separately for the exact calculator POST and module GET.
After an explicit `y` or `yes` for each of the POST and module GET requests, the script prints `0.3`; then try
`SAY CALC('mul', '6', '7')`. No certificates,
CA file or Python are needed. Plain HTTP is restricted to `localhost` and
`127.0.0.1`; HTTPS remains required for remote endpoints.

### Always-on GCP calculator through the native REPL

**Public GCP URL: to be announced.** In this mode the TinyWeb calculator runs
continuously on a GCP VM. Your local Aether console runs the test Rexx script
and sends `CALC` requests to that service. The client path uses the compiled
RexxAE library and Aether TLS 1.3. It requires no Python or local server.

Once the URL is announced, replace `calculator.example.com:8443` below with
its hostname and explicit port. The CA file shown is the usual Debian/Ubuntu
trust bundle; use an absolute path to the appropriate CA bundle on your OS.

```sh
make build/calculator/calculator-console
calc_endpoint='https://calculator.example.com:8443/calculate'

# Give the test script the exact endpoint the host will approve.
printf '/* @seeks http.post %s */\n' "$calc_endpoint" > build/calculator/gcp-calculator.rexx
tail -n +2 examples/calculator/calculator.rexx >> build/calculator/gcp-calculator.rexx

CALC_ENDPOINT="$calc_endpoint" \
CALC_CA=/etc/ssl/certs/ca-certificates.crt \
CALC_PROGRAM=build/calculator/gcp-calculator.rexx ./build/calculator/calculator-console
```

The script requests HTTP access in its first-line declaration. The host checks
that declaration against `CALC_ENDPOINT` and asks for session approval before
execution. The prompt labels the script's purpose as **self-claimed** and
**unverified**; trust in a parent domain or sibling subdomain is never inherited.
After an explicit `y` or `yes` for each of the POST and module GET requests, `REQUIRE "/static/calculator.rexx"` loads `CALC` for that exact endpoint.
The startup calculation should print `0.3`. The native REPL
then waits for input; try:

```text
SAY CALC('mul', '6', '7')
42
LET fraction = CALC('div', '1', '8')
SAY fraction
0.125
:quit
```

Each `CALC` call reaches the GCP service. Variables remain local to the Rexx
session. See [GCP client and service setup](docs/calculator.md#always-on-gcp-service-and-native-repl)
for the deployment model and endpoint configuration.

Enter, denial or EOF prevents the script from running. Piped input cannot
approve requests; automation must explicitly set `CALC_APPROVE_ENDPOINT` to
exactly `CALC_ENDPOINT` and `CALC_APPROVE_MODULE_URL` to the complete module URL.
See [permission approval](docs/calculator.md#permission-approval-in-the-native-repl)
for the prompt and the host policy contract.

## Embed through the C interface

Include [rexxae.h](include/rexxae.h) and link `librexxae`.
[examples/counter.c](examples/counter.c) demonstrates ADDRESS commands.
[examples/host.py](examples/host.py) is a Python/ctypes host harness running
[host.rexx](examples/host.rexx):

```sh
python3 examples/host.py build/librexxae.so
```

It registers three functions, passes arrays/objects, accepts typed replies,
executes nested CALL/RETURN and SELECT/DO and asserts the resulting host-call sequence. It does not
replicate a spreadsheet.

Create a context, register function names and arities, optionally seed typed
variables, then call `aether_rexxae_step(ctx, instruction_budget)`:

| Status | Host action |
|---|---|
| `REXXAE_SAY` | Read text, display/capture it, then step again. |
| `REXXAE_COMMAND` | Read address/text; reply with RC, RESULT and ERRORTEXT. |
| `REXXAE_FUNCTION` | Read function name/JSON arguments; reply with JSON or an error. |
| `REXXAE_LOG` | Read level, text and tags JSON, then step again; no reply. Only once the host sets a threshold. |
| `REXXAE_RUNNABLE` | The instruction budget was used; schedule another step. |
| `REXXAE_DONE` | Read the exit code, then destroy the context. |
| `REXXAE_ERROR` | Read the error and source line, then destroy the context. |

Use `aether_rexxae_register_function`, `aether_rexxae_function`,
`aether_rexxae_arguments_json` and `aether_rexxae_reply_value` for application
functions. Names are case-insensitive; implemented builtins cannot be replaced.
Host functions currently take positional arguments.

A script may name an environment itself with RexxJS's form,
`ADDRESS "target" [AUTH "secret"] AS name`, which records the target and
AUTH text and selects the name; whether the AUTH text is a secret or a
reference to one is the host's to say. Its commands then arrive as
`REXXAE_COMMAND` with that name as the address, and `aether_rexxae_environment_target(ctx,
name)` and `aether_rexxae_environment_auth(ctx, name)` read what was recorded
(NULL for a name the script never gave). The engine reaches nothing: the host
decides what a target means (RexxJS takes an http(s) URL; examples/remote
takes `port:` with AUTH naming a key, or an application's name) and whether
this script may reach it. A host that never reads these sees only a command to an environment it does not
have. Names carry to `rexxae_create_next` as the ADDRESS selection does.

Typed arguments/replies use JSON numbers, strings, booleans, null, arrays and
objects. Variable getters/setters use the same representation. Convenience
argument getters expose JSON type codes and Rexx display text. JSON excludes
nonfinite numbers: those remain internal numeric values and cannot be
exported as typed host arguments.

`REXXAE_LOG` (5) comes from the static logging builtins `LOG_TRACE` ..
`LOG_FATAL`, a RexxAE extension. Logging is off until the host calls
`aether_rexxae_set_log_level(ctx, level)` (-1 off, 0 trace .. 5 fatal);
messages below the threshold produce no event, so existing hosts see no
change. `aether_rexxae_log_level`, `aether_rexxae_log_tags_json` and
`aether_rexxae_text` read the event; `aether_rexxae_set_log_name` /
`aether_rexxae_log_name` keep a host-side label for the context that
scripts cannot see. [examples/logging.c](examples/logging.c) is a C host;
[cron-and-logging.md](docs/cron-and-logging.md) has the details.

Pending events repeat until answered. Expression results are memoized until
an instruction completes, so resumption does not repeat an earlier host
effect. Malformed JSON replies leave the call pending for correction; an
accepted application error terminates the script. Registry/variable mutation
is rejected while a request is pending.

### Cancellation

`aether_rexxae_cancel(ctx, reason)` (Aether: `rexxae.rexxae_cancel(ctx, reason)`)
is the one call that is safe from any thread, while another thread is inside
`aether_rexxae_step` or while the context is suspended on a COMMAND/FUNCTION
reply. A host deadline (for example around a guest blocked in a mounted
function such as a HEAR) can therefore abort the engine rather than hang it.
It returns 0 when recorded, 1 if already cancelled (the first reason is kept)
and -1 for NULL. The reason is copied and truncated to 1024 bytes.

The call only publishes the reason through one atomic cell; it never touches
engine state. `aether_rexxae_step` loads that cell before every instruction
and before honouring a pending request, so the next (or current) step returns
`REXXAE_ERROR` within one instruction (a single long builtin is not
interrupted mid-call). `aether_rexxae_error` then reads
`cancelled by host: <reason>`. Loop and routine frames are unwound, a pending
request is discarded (a late reply returns -1) and further steps keep
returning the error. A context that is already DONE or in ERROR is unchanged.
Cancellation is not catchable by the script: RexxJS has no `SIGNAL ON HALT`
equivalent, so none is offered. Do not race `aether_rexxae_destroy` against
`cancel`; destroy after a cancel frees everything. Tests: the cancel specs in
`tests/test_binary_import.ae` and `CancelTests` in `tests/test_engine.py`.

Inputs are copied. Getter payloads are borrowed; copy them before retaining
across another context call. A context belongs to one host thread, apart from
`aether_rexxae_cancel`; other concurrent use is not established. Destruction releases pending expressions and loop
state. This ABI is experimental.

## Link from Aether

An Aether application imports the compiled library through its catalog:

```aether
import std.string
import rexxae

main() {
    ctx = rexxae.rexxae_create("LET n = 6 * 7\nSAY n")
    defer rexxae.rexxae_destroy(ctx)
    status = rexxae.rexxae_step(ctx, 100)
    if status == 1 {
        println(string.copy(rexxae.rexxae_text(ctx)))
    }
}
```

After `make aether-lib`, compile with:

```sh
ae build consumer.ae --lib /path/to/RexxAE/build/aether -o consumer
```

`build/aether/librexxae.so` uses `--shared-runtime`, allowing an Aether host
and its libraries to share one runtime. The self-contained `build/librexxae.so`
can also be imported; it is the default C/ctypes artifact. Both use the same
engine and API. Aether's importer supplies native link/rpath wiring.

[test_binary_import.ae](tests/test_binary_import.ae) tests both variants using
`import rexxae`, with no engine source import. Source-import std.spec tests
are a separate layer.

## Worker process

`worker/` runs a script in a **separate, sandboxed child process** for an
Aether host, so that a script, or a bug in the engine, is held by the
operating system as well as by the engine. It answers the review of
[aether#3503](https://github.com/aether-lang-dev/aether/issues/3503) by Adil
Alperen Çiftci: the worker locks itself down, and the host bounds every
exchange.

The protocol and both halves of it are Aether's: **`std.guest`** is the
host's side and **`std.guest.child`** the worker's, documented once in
Aether's `std/guest/README.md` (every message, both directions). Exported
labels (`READY` and `INVOKE`) let the host call the guest.

- `worker/worker.ae` builds `build/worker/rexxae-worker`, one binary with the
  engine compiled in, so the process sandbox needs to grant it nothing. It is
  the engine glue only: `std.guest.child` reads the mounts and the script,
  and `child.run` enters `sandbox.enforce` with no grants before the first
  `rexxae_step` (no platform paths). It mounts no `ADDRESS` environment:
  commands get RC 1. What its own sandbox refuses is reported to the host
  for the audit log.
- The host uses `std.guest`: `guest.launch(perms, prog, name, audit_log)`
  spawns with `sandbox.spawn_socket` and fails closed where the child cannot
  be contained (macOS, Windows; Linux without Landlock).
  `guest.launch_uncontained` is the explicit, by-name alternative for
  development.

In short, over `std.ipc` frames (at most 64 KiB): the host sends `MOUNT NAME
min max`, `PROBE`, `LOGLEVEL n` and `SCRIPT source`, then answers each
`CALL NAME [json args]` with `REPLY json`, `FAIL message` or `FILE` and a
descriptor (`{"granted":true,"text":...}`), and may send `CANCEL reason`; the
worker sends `SAY`, `LOG`, `CALL`, `AUDIT`, and ends with `DONE code` or
`ERROR message`.

`guest.log_level(&g, level)` sends `LOGLEVEL`; before `start` it holds from
the first step, later from the worker's next step (also while a `CALL`
waits for its answer). `guest.next` returns a `LOG` event with `code` the
level, `name` `TRACE`..`FATAL`, `text` the message and `tags` the JSON
object. The worker sends nothing for messages below the threshold.

**Exported labels.** A script names labels for the host to call once it has
ended with `EXPORT('label')` (the worker's own function; a host cannot mount a
function called `EXPORT`). A script that exported labels and ended with `EXIT
0` sends `READY ["label",...]` instead of `DONE` and serves: the host's
`guest.invoke(&g, "label", "[args]")` reaches the label through the engine's
`rexxae_call`, in the same context, so the label runs with the script's
variables as it left them and its arguments are the `INVOKE`'s, any number of
any JSON value. What it `RETURN`s (or `EXIT`s) goes back as `RETURN`; an error
in it is `RAISE` with RexxAE's message, and the worker serves on; `guest.end`
ends it with `DONE 0`; a `CANCEL` or deadline during an invocation ends it.
The names are fixed at `READY`. With a call of its own into the engine there
is no generated serving loop: nothing of the worker's is in the script's
namespace, and a failed label needs no recompile.

```rexx
seen = 0
LET ok = EXPORT('on_txn')         /* notify, then fetch: on_txn("123456")   */
LET ok = EXPORT('total')          /* a direct call: total(items, 0.2)        */
EXIT 0
ON_TXN:
  LET d = txn_details(ARG(1))     /* a mounted host function, mid-invocation */
  seen = seen + 1
  RETURN seen d.kind d.amount
TOTAL:
  RETURN ARG(1) * (1 + ARG(2))
```

**Deadlines.** `guest.next(&g)` waits at most `g.deadline_ms` (5 s by
default) for the worker's next frame. When that passes the host sends
`CANCEL`; the worker, which looks for one between steps of 1000
instructions (`child.poll`) and while it waits for a reply, calls
`rexxae_cancel`, so a script that loops forever or waits forever on the
host ends with `ERROR cancelled by host: deadline of N ms passed`. A worker
that does not answer within `g.grace_ms` (1 s) is hung up on and killed
(`KILLED`). A frame over the maximum, a malformed one or one that stalls part
way is refused the same way. Every spawn, GRANT, DENY, timeout, cancel and
kill goes to the one audit log, with what the worker reported.

`make worker-test` runs `tests/test_worker.ae`: a normal exchange, LOG
events at a threshold (off by default, changed while a call waits, a
malformed LOGLEVEL refused), a file granted and one denied, the lockdown
probes, a loop cancelled by the deadline, a script waiting on a reply
cancelled, a silent guest killed, an oversize frame refused, exported labels
served with the script's state (notify then fetch, ten typed arguments, a
host refusal as `RAISE`, `END`), `DONE` unchanged with no exports, `EXPORT` of
no label and inside an invocation refused, a loop in an export cancelled. `tests/test_call.ae` (`make spec`) holds
`rexxae_call` itself. `make worker-test` builds it with the release named
above (`AE=` and `AETHER_HOME=` select another). On Linux the specs run contained; elsewhere
they check that `launch` refuses and run the rest uncontained.

## Coverage and limits

Supported now:

- Assignments, arithmetic, signs, parentheses and concatenation.
- Script-derived compound tails, nested property assignment, uppercase unset
  symbols, zero-based array reads and literal host property access.
- PARSE VAR word/literal-delimiter templates and explicit PARSE VALUE
  expressions WITH templates, including suspended host input; PARSE UPPER and
  LOWER; PARSE PULL.
- The external data queue: PUSH, QUEUE, PULL (uppercasing, as in classic
  Rexx) and RexxJS's STACK_ functions, one queue per context.
- TRACE (accepted and checked; no trace output) and RexxJS's
  EXIT [code] UNLESS condition, message.
- Typed numbers, strings, booleans, arrays, objects and JSON/host nulls.
- 60 scalar functions plus JSON_PARSE, JSON_STRINGIFY, JSON_GET, JSON_KEYS,
  ARRAY_GET, ARRAY_LENGTH, ARRAY_PUSH, JOIN, TYPEOF, lazy IF and ARG, and in
  `src/library.ae` DATATYPE (with the classic option letters), SYMBOL, AND,
  OR, IFS, the STACK_ functions, twelve ARRAY_ functions, six JSON_ document
  functions, URL_ENCODE/URL_DECODE and BASE64_ENCODE/BASE64_DECODE.
- Numbers print as JavaScript prints a double (the shortest text that reads
  back the same), as RexxJS does; `**` groups left to right.
- Positional/nested calls and recognized named scalar arguments.
- Labeled routines with optional PROCEDURE/EXPOSE, CALL (including dynamic targets), RETURN,
  RESULT, ARG() and simple ARG/PARSE ARG argument binding. Routine calls
  preserve pending expressions across host requests and cooperative yields.
- Comparisons, IF/THEN/ELSE, conditional DO blocks, and SELECT/WHEN/OTHERWISE
  with nested branches and first-match execution.
- DO ranges with TO, BY and FOR in any order and a trailing WHILE or UNTIL,
  repeat, WHILE, UNTIL, FOREVER and array/object OVER;
  innermost LEAVE/ITERATE, with existing loop variables restored as in RexxJS.
- RexxAE extensions, not in RexxJS and not counted as parity
  ([cron-and-logging.md](docs/cron-and-logging.md)):
  - static logging, `LOG_TRACE` `LOG_DEBUG` `LOG_INFO` `LOG_WARN` `LOG_ERROR`
    `LOG_FATAL` (message [, tags]), delivered as `REXXAE_LOG` events at a
    host-set threshold, off by default;
  - `CRON_VALID(expr)` and `CRON_NEXT(expr, after)`: five- or six-field cron
    expressions and `@daily`-style shorthands, the next activation strictly
    after an ISO 8601 UTC instant or epoch milliseconds, `""` if none within
    five years. UTC only: no time zones or daylight saving, and no clock in
    the engine (the host mounts one). Ported from Toit's cron
    ([provenance](docs/provenance-toit.md)).
  - `PORT_FOR(name)`: a port number from a name, by the formula of
    [port-calculator](https://github.com/paul-hammant/port-calculator): the
    CRC-16/ARC of the UTF-8 bytes of the name in Unicode NFC, lowered one
    code point at a time by Unicode's simple mapping, then NFC again, plus
    1024 when under 1024 (`PORT_FOR('servirtium')` is 61417; `'café'` and
    `'CAFÉ'` are both 26027, however the é was typed).
    The remote example takes `ADDRESS "port:stockroom" AUTH "stockroom" AS STOCK`.
- REQUIRE with a quoted reference and optional literal AS prefix, dispatched
  to an explicitly mounted resolver; the calculator supplies a relative HTTP resolver.
- SAY, ADDRESS/quoted commands, integer EXIT, clause separators, comments,
  CRLF and doubled quotes. Keywords/functions ignore case; variables retain it.

Still needed: positional PARSE templates, classic stem defaults, interpolation,
double-quoted escapes, INTERPRET, language error handlers, general module
resolution and many remaining functions. Missing symbols return their derived
uppercase names;
ARRAY_GET/JSON_GET missing properties still error rather than returning JS
undefined. Nested writes through arrays are diagnosed as unsupported. JSON_GET supports direct object keys, not full paths.
Named typed/host arguments are incomplete. Text functions remain ASCII-only
except UTF-16-aware LENGTH; numeric coercion/formatting has tested profiles,
not full JS equivalence.

Bare `null` resolves to the unset symbol `NULL`; typed null comes
from JSON_PARSE or a host. Twenty-four differences are pinned in
[known_differences.json](tests/known_differences.json), not counted as parity:
twenty compatibility differences and four RexxAE extensions (`kind`
`rexxae_extension`), which RexxJS sends to the default ADDRESS environment.
For shared syntax, assign composite values to variables before function
calls and use double-quoted JSON object keys. Copy RESULT into another variable before
RETURN; the reference parses RETURN RESULT as a function call. Assign compound
function arithmetic before WHEN for shared condition syntax. See
[routines.md](docs/routines.md) for CALL forms, PROCEDURE scopes and
argument-list behavior. [select.md](docs/select.md) explains SELECT forms,
including the reference's THEN DO marker and closing END behavior.
[parse-and-compounds.md](docs/parse-and-compounds.md) records PARSE input
quirks, explicit WITH behavior and owned values versus reference aliases.

The complete program parses before execution, so syntax errors precede host
dispatch. Runtime failures do not roll back earlier application effects.
Budgets count instructions, including control flow, not elapsed time or
memory; initial parsing is not budgeted.

Containment is an explicit host/guest service boundary. Engine entry points
are @pure, its reviewed imports contain no fs/net/os module, and no Rexx
syntax reaches native symbols. Hosts mount selected functions, validate typed
arguments and veto unmounted ADDRESS environments. The Aether host example
combines seal except, sandbox.enforce, trusted service injection and a
service-specific file grant. Its escape probes run against both compiled
library variants. See [containment.md](docs/containment.md), including the
std.file library-gate gap closed in Aether 0.859.0 and the distinction between this boundary
and OS containment of a memory-safety failure.

## Verification and references

On the supported core compiler, `make test` runs 542 native std.spec cases
in `make spec` (including 27 in each binary variant, 23 cron, 20 logging and
9 PORT_FOR specs) and 45 containment specs, ctypes protocol checks, twelve Python
session/console tests, both C examples (commands; logging with a host clock) and the Python host harness. `make parity`
compares 588 programs, including host-call arguments/results, with RexxJS
`30fce5c`, RexxJS's current `main`. RexxAE tracks RexxJS's current head:
`make parity` prints the RexxJS commit it compared against, and the Makefile's
`REXXJS_GREEN` records the commit it was last green against. To move it:
`git -C ../RexxJS pull --ff-only && make parity`, then record the printed
commit in `REXXJS_GREEN` and here. The dated standalone/vendor audit records the same results; its
additional 28 boundary probes match 16 and remain separate from strict parity.
Twenty-four documented differences (twenty compatibility differences, most
of them suspected RexxJS bugs listed in docs/rexxjs-suggestions.md, and four
RexxAE extensions) remain separately asserted and are not counted as parity. The same 183 function fixtures run natively, through ctypes and on RexxJS. Valgrind covers
the C examples and the native spec executables. Twelve compiler
rejection probes and the pinned guest/import surfaces protect the containment
contract. The optional calculator's 29 native specs and 30 Python console tests
also pass using the same release. Module execution passes Valgrind.
Live HTTP/TLS verification needs sockets: run the terminal integration runner
above (`make calculator-integration`) to collect that evidence. It needs a
python3 with TLS 1.3; it hands over to a python3.N on PATH when the default
one (Xcode's, LibreSSL) has none. All 17 live checks passed on 0.923.0, macOS.

See [design.md](docs/design.md), [compatibility-baseline.md](docs/compatibility-baseline.md),
[function-policy.md](docs/function-policy.md) and the generated
[function inventory](docs/function-inventory.md). The inventory covers 386
core functions, 119 converter helpers and 42 optional manifests.
[rexxjs-tracking.md](docs/rexxjs-tracking.md) sets RexxJS and RexxAE against
each other, function by function and language feature by feature, each
feature probe run on both engines when it is generated (`make tracking`;
`make parity` fails when it is stale). [rexxjs-suggestions.md](docs/rexxjs-suggestions.md)
lists what RexxJS could take from RexxAE, and suspected RexxJS bugs.
[Documentation index](docs/README.md) links the usage guides, contracts and
archived investigations. [AGENTS.md](AGENTS.md) records contributor and testing rules.
