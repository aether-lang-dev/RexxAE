# RexxAE

RexxAE is a Rexx interpreter for applications to embed. It is a scripting and
macro language an application offers its own users, and a way for one
application's scripts to drive another. ARexx played that part on the Amiga:
applications opened a port, and a script could `ADDRESS` them, so that a
PageStream user could place, move and query frames in a document from a
script. The script acted on the document through the application's commands;
it was not stored in the document and did no rendering. RexxAE keeps that
division. The host application owns the state and every effect, scripts name
the applications they reach, and the host decides what each command does and
whether it may run. It does so for native applications, without a JavaScript
runtime. Today's nearest relative is an MCP server, but MCP is a protocol
between programs; RexxAE is the language a user writes the script in.

It is written in Aether and ships as a **C library and an Aether binary
library**. The default library has no fs/net/os/extern capability grants:
applications supply effects through explicit host requests. RexxJS is the
dialect reference.

**Status:** a working slice of the language, not a complete port: 106 RexxJS
builtins with limited profiles, eleven RexxAE extensions, routines, SELECT and
DO loops that suspend and resume across host calls. The ABI is experimental.
Tested on macOS (arm64) and Linux (x86_64); Windows is untested. MIT licensed
([LICENSE](LICENSE)).

## What it looks like

A script drives an application by sending it commands. This one lays out
every shape in [Vaector](examples/vaector/README.md), the example application, on
a grid and saves the drawing ([tidy.rexx](examples/vaector/scripts/tidy.rexx)):

```rexx
ADDRESS VAECTOR
col = 0
row = 0
DO s OVER SHAPES()
  'move' s.id 80 + col * 120 70 + row * 100
  IF RC <> 0 THEN SAY 'shape' s.id 'stays:' ERRORTEXT
  col = col + 1
  IF col = 5 THEN DO
    col = 0
    row = row + 1
  END
END
'save'
```

Each quoted line goes to the host as a command, and `SHAPES()` is a
function the host mounted. The host answers with RC, RESULT and ERRORTEXT,
and the script carries on. The engine performs no effect of its own: Vaector
owns the drawing, its file and its window, and the same script runs inside
Vaector or is sent to it from another process.

The host steps the engine and answers what it asks for. In C
(abridged from [examples/counter.c](examples/counter.c)):

```c
RexxAE ctx = aether_rexxae_create(source);
for (;;) {
    int status = aether_rexxae_step(ctx, 100);      /* at most 100 instructions */
    if (status == REXXAE_DONE || status == REXXAE_ERROR) break;
    if (status == REXXAE_SAY) puts(aether_rexxae_text(ctx));
    if (status == REXXAE_COMMAND) {
        const char *address = aether_rexxae_address(ctx);   /* e.g. "counter" */
        const char *command = aether_rexxae_text(ctx);      /* e.g. "INCREMENT" */
        /* ... do it, then reply with RC, RESULT and ERRORTEXT ... */
        aether_rexxae_reply(ctx, 0, "", "");
    }
}
aether_rexxae_destroy(ctx);
```

From Aether, the compiled library is imported through its catalog:

```aether
import std.string
import rexxae

main() {
    ctx = rexxae.rexxae_create("LET n = 6 * 7\nSAY n")
    defer rexxae.rexxae_destroy(ctx)
    status = rexxae.rexxae_step(ctx, 100)
    if status == 1 {
        println(string.from_cstr(rexxae.rexxae_text(ctx)))
    }
}
```

## Build and test

Targets Aether **0.1062.0**, which is also the floor (the current release;
nothing older is supported). Requires a C compiler and make. Tests require
Python 3; differential tests and inventory generation also need Node.js and a
RexxJS checkout. No npm install is required.

```sh
make                            # self-contained library and C counter host
make aether-lib                 # shared-runtime variant for Aether consumers
make test                       # std.spec, binary linkage, ctypes, host harness
make repl                       # console session; = expression, :help, :begin / :run
make parity REXXJS=../RexxJS    # strict comparison with the selected checkout
make reference-audit            # characterize standalone and vendored targets
make binary-test                # both Aether binary-library variants
make containment                # runtime escape probes and compiler guards
make memcheck                   # requires Valgrind
make asan                       # AddressSanitizer over the native specs; an extra lane
make remote-memcheck UI_DIR=...   # Valgrind over the specs of Vaector and the wire, but those that paint
make inventory check-inventory  # function/dependency analysis
```

The library is `build/librexxae.dylib` on macOS and `build/librexxae.so` on
Linux; below, `librexxae.<ext>` means whichever your platform builds.

Install and select the release with `ae version install 0.1062.0` and
`ae version use 0.1062.0`, then confirm both `ae` and `aetherc` in `ae version`.
Alternatively, an official release extracted to
`build/toolchains/aether-0.1062.0` is selected automatically by Make; it sets
`AETHER_HOME` to keep that compiler and stdlib together. `AE=/path/to/ae`
overrides the executable; an extracted installation also needs its matching
`AETHER_HOME=/path/to/release`. Installed and development executables can
differ, so check `ae version` before testing, and use `make -B` when switching
compilers to rebuild libraries and consumers together. Make keeps its Aether
cache under `build/cache`. Static/object packaging is a follow-up.

## Examples

- **Console REPL.** `make repl` starts a Python console around the native
  engine; variables persist from entry to entry, `:begin` / `:run` take
  multiline Rexx, `:reset` clears the session. It mounts no effect services
  and vetoes application commands. See [repl.md](docs/repl.md).

  ```text
  rexx> LET total = 10
  rexx> = total * 2
  20
  ```

- **Vaector: an application that Rexx scripts.** [examples/vaector](examples/vaector/README.md)
  is a vector diagramming tool (shapes, lines, paths, text, connectors
  that follow what they join, groups, a back-to-front order, undo; any SVG
  opened, what it has no words for kept whole, SVG saved; an icon strip, a
  properties overlay and a tree-table of the objects), built with aether-ui and painted with its AeVG, that
  embeds the compiled library. Scripts query and change all of it.
  `vaector --port:vaector flow.svg` opens it,
  listening for Rexx at port `vaector` (13728) with the key in `VAECTOR_KEY`;
  `vaector flow.svg flowchart.rexx` also runs a script in it. `make vaector` needs an
  aether-ui checkout beside this one, with its `deps/ae2d` submodule.

- **Remote: Rexx from one process to another.** While Vaector runs, scripts in
  other processes reach it at its port, as ARexx scripts reached an
  application's port ([Vaector from outside](examples/vaector/OUTSIDE.md); [how it works](examples/remote/README.md)), every
  line each way sealed with a key. `rexx send --port:vaector` passes commands,
  lines and scripts along (and `repl` is a prompt); `rexx SCRIPT` runs a
  script on RexxAE that names what it reaches
  (`ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR`). `make remote-test` runs the
  specs and the processes, with Vaector headless.

- **C and Python hosts.** [examples/counter.c](examples/counter.c) handles
  ADDRESS commands; [examples/logging.c](examples/logging.c) handles log
  events with a host clock; [examples/host.py](examples/host.py) is a
  ctypes harness that registers functions, passes arrays and objects and runs
  nested CALL/RETURN and SELECT/DO
  (`python3 examples/host.py build/librexxae.<ext>`).

**See also.** [Spraedsheet](https://github.com/aether-lang-dev/spraedsheet),
a compatible sibling: a sae application whose interpreter is RexxJS. `rexx`
reaches it at its port over sae's control bus, so one RexxAE script, or a
`rexx repl` keeping its variables locally, can read Vaector and write into
Spraedsheet ([its page](examples/remote/SPRAEDSHEET.md);
`make remote-sheet-test`, which needs sae and spraedsheet checkouts).

## Worker process

`worker/` runs a script in a **separate, sandboxed child process** for an
Aether host, so that a script, or a bug in the engine, is held by the
operating system as well as by the engine. The protocol and both its halves
are Aether's `std.guest` (the host) and `std.guest.child` (the worker); the
worker is engine glue only, and enters `sandbox.enforce` with no grants
before the first step. The host's `guest.launch` fails closed where the child
cannot be contained (macOS, Windows, Linux without Landlock); every exchange
has a deadline, then CANCEL, then a kill. A script can `EXPORT` labels for
the host to call afterwards with the script's state intact.
[worker.md](docs/worker.md) has the exchange, exported labels, deadlines and
what `make worker-test` covers.

## Embedding reference

Include [rexxae.h](include/rexxae.h) and link `librexxae`, or `import rexxae`
from Aether after `make aether-lib`:

```sh
ae build consumer.ae --lib /path/to/RexxAE/build/aether -o consumer
```

`build/aether/librexxae.<ext>` uses `--shared-runtime`, allowing an Aether
host and its libraries to share one runtime. The self-contained
`build/librexxae.<ext>` can also be imported; it is the default C/ctypes
artifact. Both use the same engine and API, and Aether's importer supplies
native link/rpath wiring.

### Stepping

Create a context, register function names and arities, optionally seed typed
variables, then call `aether_rexxae_step(ctx, instruction_budget)`:

| Status | Host action |
|---|---|
| `REXXAE_SAY` | Read text, display/capture it, then step again. |
| `REXXAE_COMMAND` | Read address/text; reply with RC, RESULT and ERRORTEXT. |
| `REXXAE_FUNCTION` | Read function name/JSON arguments; reply with JSON or an error. |
| `REXXAE_LOG` | Read level, text and tags JSON, then step again; no reply. Only once the host sets a threshold. |
| `REXXAE_TRACE` | Read the trace line (text) and its line, then step again; no reply. Only once the host calls `set_trace`. |
| `REXXAE_RUNNABLE` | The instruction budget was used; schedule another step. |
| `REXXAE_DONE` | Read the exit code, then destroy the context. |
| `REXXAE_ERROR` | Read the error and source line, then destroy the context. |

Pending events repeat until answered. Expression results are memoized until
an instruction completes, so resumption does not repeat an earlier host
effect. Malformed JSON replies leave the call pending for correction; an
accepted application error terminates the script. Registry/variable mutation
is rejected while a request is pending. The complete program parses before
execution, so syntax errors precede host dispatch. Runtime failures do not
roll back earlier application effects. Budgets count instructions, including
control flow, not elapsed time or memory; initial parsing is not budgeted.

### Functions and values

Use `aether_rexxae_register_function`, `aether_rexxae_function`,
`aether_rexxae_arguments_json` and `aether_rexxae_reply_value` for application
functions. Names are case-insensitive; implemented builtins cannot be replaced.
Host functions currently take positional arguments.

Typed arguments/replies use JSON numbers, strings, booleans, null, arrays and
objects. Variable getters/setters use the same representation. Convenience
argument getters expose JSON type codes and Rexx display text. JSON excludes
nonfinite numbers: those remain internal numeric values and cannot be
exported as typed host arguments.

### Environments a script names

A script may name an environment itself with RexxJS's form,
`ADDRESS "target" [AUTH "secret"] AS name`, which records the target and
AUTH text and selects the name; whether the AUTH text is a secret or a
reference to one is the host's to say. Its commands then arrive as
`REXXAE_COMMAND` with that name as the address, and
`aether_rexxae_environment_target(ctx, name)` and
`aether_rexxae_environment_auth(ctx, name)` read what was recorded (NULL for a
name the script never gave). The engine reaches nothing: the host decides what
a target means (RexxJS takes an http(s) URL; examples/remote takes `port:` with
AUTH naming a key, or an application's name) and whether this script may reach
it. A host that never reads these sees only a command to an environment it
does not have. Names carry to `rexxae_create_next` as the ADDRESS selection
does.

### Tracing

`REXXAE_TRACE` (6) carries a script's TRACE output, a line at a time, in
classic Rexx form:

```
     3 *-* n = n + 1
       >>>   "2"
     5 *-* 'add triangle' i*120 360 50
       >>>   "add triangle 120 360 50"
       +++ RC(4)
```

Tracing is off until the host calls `aether_rexxae_set_trace(ctx, option)`
with a starting mode (A C E F I L N O R, OFF or NORMAL; `""` turns it off
again), so existing hosts see no change. The script's own `TRACE` then
changes the mode as it runs. `aether_rexxae_text` and `aether_rexxae_line`
read each line, and no reply is wanted. The lines come before what the
clause does: a SAY, COMMAND, FUNCTION or LOG behind them waits for the step
after the last one. `include/rexxae.h` has what each mode shows. RexxJS
keeps a trace buffer of its own and never outputs it, so this is a RexxAE
extension in form; with tracing off nothing differs. Not traced: the
intermediate values of `TRACE I`, and clauses that run no instruction (END,
ELSE, SELECT, OTHERWISE). `?` (interactive tracing) is accepted and ignored.

### Logging

`REXXAE_LOG` (5) comes from the static logging builtins `LOG_TRACE` ..
`LOG_FATAL`, a RexxAE extension. Logging is off until the host calls
`aether_rexxae_set_log_level(ctx, level)` (-1 off, 0 trace .. 5 fatal);
messages below the threshold produce no event, so existing hosts see no
change. `aether_rexxae_log_level`, `aether_rexxae_log_tags_json` and
`aether_rexxae_text` read the event; `aether_rexxae_set_log_name` /
`aether_rexxae_log_name` keep a host-side label for the context that
scripts cannot see. [cron-and-logging.md](docs/cron-and-logging.md) has the
details.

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

### Ownership and threads

Inputs are copied. Getter payloads are borrowed; copy them before retaining
across another context call. A context belongs to one host thread, apart from
`aether_rexxae_cancel`; other concurrent use is not established. Destruction
releases pending expressions and loop state.

### Containment

Containment is an explicit host/guest service boundary. Engine entry points
are @pure, its reviewed imports contain no fs/net/os module, and no Rexx
syntax reaches native symbols. Hosts mount selected functions, validate typed
arguments and veto unmounted ADDRESS environments. The Aether host example
combines seal except, sandbox.enforce, trusted service injection and a
service-specific file grant. Its escape probes run against both compiled
library variants. See [containment.md](docs/containment.md), including the
std.file library-gate gap closed in Aether 0.859.0 and the distinction between
this boundary and OS containment of a memory-safety failure (for that, the
[worker process](#worker-process)).

## Coverage and limits

Supported now:

- Assignments, arithmetic, signs, parentheses and concatenation. `f(x)` is a
  call; after a blank, `f (x)` is one only when `f` is a builtin or a label of
  the program, and otherwise joins the two (`'move' id (x + 10)`). A host's
  function needs its parenthesis straight after its name, and says so.
- Script-derived compound tails, nested property assignment, uppercase unset
  symbols, zero-based array reads and literal host property access.
- PARSE VAR word/literal-delimiter templates and explicit PARSE VALUE
  expressions WITH templates, including suspended host input; PARSE UPPER and
  LOWER; PARSE PULL.
- The external data queue: PUSH, QUEUE, PULL (uppercasing, as in classic
  Rexx) and RexxJS's STACK_ functions, one queue per context.
- TRACE, with its output in classic form handed to a host that asks for it
  (REXXAE_TRACE events; see [Tracing](#tracing)), and RexxJS's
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
- `ARRAY_FILTER(array, f)` and `ARRAY_MAP(array, f)` with `f` the name of
  a routine, builtin or host function (`SHAPES() |> ARRAY_FILTER(NEAR_RED)
  |> ARRAY_MAP(SCARLET)`): called with each item in order, FILTER keeps an
  item when f answers 1 (or true) and drops it for 0 (or false), anything
  else is an error naming the item; MAP gives the answers. A callback may
  issue commands or call the host; each item is asked once. Without `f`
  they behave as RexxJS's (non-null, non-empty items; a copy). RexxJS's
  JavaScript arrow text is refused: a known difference.
- RexxJS's pipe: `value |> F(args)` is `F(value, args)`, `value |> F` is
  `F(value)`, and a bare `_` argument takes the value in its place instead
  (`'na' |> POS('banana', _)`); named arguments stay named. It binds more
  loosely than arithmetic and more tightly than concatenation and
  comparisons, groups left to right, and a line starting `|>` continues the
  clause. The right side is a routine, builtin or host function, as for
  `f(x)`; anything else is an error when evaluated. Data-first builtins such as `POS(string, needle)` exist so that
  this composes.
- Labeled routines with optional PROCEDURE/EXPOSE, CALL (including dynamic
  targets), RETURN, RESULT, ARG() and simple ARG/PARSE ARG argument binding.
  Routine calls preserve pending expressions across host requests and
  cooperative yields. `LET x = CALL f ...` gives f's RETURN value, as RexxJS
  has since `5d96050`; assigned CALL with comma or expression arguments
  remains unsupported. As in classic Rexx (TRL 4.3), `f(x)` in an expression
  calls label `f` and takes its RETURN value, searching internal labels,
  then builtins, then host functions; the routine may issue commands and
  call the host before it returns, and the expression resumes where it
  was (RexxJS sends such a clause to ADDRESS; a known difference). A
  routine that ends without a value gives what `LET x = CALL f` gives,
  rather than classic Rexx's error.
- Comparisons, IF/THEN/ELSE, conditional DO blocks, and SELECT/WHEN/OTHERWISE
  with nested branches and first-match execution.
- DO ranges with TO, BY and FOR in any order and a trailing WHILE or UNTIL,
  repeat, WHILE, UNTIL, FOREVER and array/object OVER;
  innermost LEAVE/ITERATE, with existing loop variables restored as in RexxJS.
- REQUIRE with a quoted reference and optional literal AS prefix, dispatched
  to an explicitly mounted resolver (none of the examples mounts one).
- a comma that ends its line carries the clause on to the next, as in classic
  Rexx; between arguments, or in `[...]` and `{...}`, it parts them still, and
  `,,` carries on after it. RexxJS does not (a known difference)
- SAY, ADDRESS and quoted commands (combined ADDRESS clauses take quoted and
  variable-led commands), integer EXIT, clause separators, comments, CRLF and
  doubled quotes. Keywords/functions ignore case; variables retain it.

RexxAE extensions, not in RexxJS and not counted as parity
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
  The remote example takes `ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR`.
- `X2D(hex [, n])` and `D2X(whole [, n])`, classic Rexx's (TRL 4.4)
  conversions, with the length argument's two's complement
  (`X2D('81', 2)` is -127, `D2X(-127, 4)` is `FF81`). Whole numbers up to
  2**53 in magnitude, since there is no NUMERIC DIGITS. (`C2X` and `X2C`
  would need strings that hold any byte; RexxAE's are UTF-8 text.)

Still needed: positional PARSE templates, classic stem defaults, interpolation,
double-quoted escapes, INTERPRET, language error handlers, general module
resolution and many remaining functions. Missing symbols return their derived
uppercase names; ARRAY_GET/JSON_GET missing properties still error rather than
returning JS undefined. Nested writes through arrays are diagnosed as
unsupported. JSON_GET supports direct object keys, not full paths. Named
typed/host arguments are incomplete. Text functions remain ASCII-only except
UTF-16-aware LENGTH; numeric coercion/formatting has tested profiles, not full
JS equivalence. Bare `null` resolves to the unset symbol `NULL`; typed null
comes from JSON_PARSE or a host.

Writing scripts that also run on RexxJS: assign composite values to variables
before function calls and use double-quoted JSON object keys. Copy RESULT into
another variable before RETURN; the reference parses RETURN RESULT as a
function call. Assign compound function arithmetic before WHEN for shared
condition syntax. See [routines.md](docs/routines.md) for CALL forms,
PROCEDURE scopes and argument-list behavior, [select.md](docs/select.md) for
SELECT forms, including the reference's THEN DO marker and closing END
behavior, and [parse-and-compounds.md](docs/parse-and-compounds.md) for PARSE
input quirks, explicit WITH behavior and owned values versus reference aliases.

## Verification and references

This section is for contributors; [AGENTS.md](AGENTS.md) records contributor
and testing rules.

**References.** RexxAE tracks RexxJS's current `main`, now `30fce5c`;
spraedsheet `9358453` vendors the same commit. `make parity` prints the
RexxJS commit it compared against, and the Makefile's `REXXJS_GREEN` records
the commit it was last green against. To move it:
`git -C ../RexxJS pull --ff-only && make parity`, then record the printed
commit in `REXXJS_GREEN` and here. Boundary cases that are unsupported are
not counted as passing parity; [the reference report](docs/reference-update.md)
lists the concrete gaps.

**Totals.** On the supported core compiler, `make test` runs 597 native
std.spec cases in `make spec` (including 28 in each binary variant, 23 cron,
20 logging, 17 trace and 9 PORT_FOR specs) and 45 containment specs, ctypes protocol
checks, twelve Python session/console tests, both C examples (commands;
logging with a host clock) and the Python host harness. `make parity`
compares 651 programs, including host-call arguments/results and 42 pipe cases, with RexxJS
`30fce5c`. The dated standalone/vendor audit records the same results; its
additional 28 boundary probes match 16 and remain separate from strict parity.
Forty-two documented differences are pinned in
[known_differences.json](tests/known_differences.json) and asserted
separately, not counted as parity: thirty-six compatibility differences, most of
them suspected RexxJS bugs listed in
[rexxjs-suggestions.md](docs/rexxjs-suggestions.md), and six RexxAE
extensions (`kind` `rexxae_extension`), which RexxJS sends to the default
ADDRESS environment. The same 185 function fixtures run natively, through
ctypes and on RexxJS. Valgrind covers the C examples and the native spec
executables. Twelve compiler rejection probes and the pinned guest/import
surfaces protect the containment contract. `make asan` runs fifteen of the native spec
executables under AddressSanitizer and LeakSanitizer, an extra lane for a
host where Valgrind cannot start; it instruments the generated C, not the
prebuilt runtime. On 0.1062.0, `make test`,
`make parity`, `make containment`, `make memcheck` and `make asan` pass on Linux x86_64
(Ubuntu 24.04, with Valgrind); `make test`, `make parity` and
`make containment` last passed on macOS arm64 on 0.1055.0 (cdc0bf6).
Neither has been run elsewhere,
where 0.1034.0 passed (the table below).

**Examples.** `make remote-test` runs Vaector's 326 specs (82 for the drawing
and its commands, 46 for the pointer, 29 for pictures, settings, the view,
properties and the Objects table's rows, 54 for SVG, 29 for the painted
pixels, 11 for the commands, icons and tree-table as painted, 6 for what a
script asks for, 11 for setting out a tree, 11 for text made into
shapes, 7 for ways round, 5 for a script
run on every change, 9 for SVG's own details,
10 for the icons others publish, 4 for one carried to the page,
12 for what is painted said by name), 22 remote
session and protocol specs, 9 for MCP, and 84 process checks with Vaector headless;
`make vaector-window-test` drives Vaector's window through aether-ui's test
driver, 286 checks over seven starts (one more on Windows, a real right click; two on macOS, VoiceOver's side) (the icon strip, the menus in their three styles and the settings overlay; presses,
drags, double taps, a long press and a right click; keys, wheel and
pinch, the pen and the hand, the properties overlay and Objects table;
Open, Place an image, cut, copy and paste, Save as, Export, SVG kept whole and the menu bar
switched on; the menu bar, and switched off again). These pass on
0.1062.0, Linux x86_64 (Ubuntu 24.04, GTK 4.14, under Xvfb), against
aether-ui 0a8574c (2027-01-02, with its `deps/ae2d` submodule; Vaector
needs 0a8574c or later), and have run nowhere else.

The version before (main `ec9776c`: 147 specs, 130 window checks, on aether-ui
bddfdc7) was run on 0.1038.0 by the distance collaborator on 2026-12-27:

| Where | Result |
|---|---|
| macOS (arm64, AppKit) | `make test`, `parity`, `containment`, `remote-test` and `asan` pass. Window test 129 of 130, three runs of three: one check read a size before AppKit had laid it out, and now waits (not re-run). Nothing by hand: no window can be driven there. |
| CachyOS (GTK 4) | Everything passes, window test 130 of 130. Valgrind cannot start on that host. |
| Ubuntu 22.04 (GTK 4.6) | Everything passes, window test 130 of 130, `memcheck` included. No node, so no parity. |
| Windows 11 (MSYS2 MINGW64, Win32) | `make test` (`number_text` included), `containment` and `remote-test` pass; window test 131 of 131, three runs of three. No node, Valgrind or sanitizer. |

By hand on Win32, with real input: set for touch, Copy and the status line
are whole in the window and the properties overlay is clear of what is
beside it; masked and clipped pictures in an opened SVG paint as they
should. Not yet checked by hand on macOS:
anything. On a
Chromebook's touch screen, finger actions "superficially appear to work". With
sae and spraedsheet built beside this checkout, `make remote-sheet-test`
adds 11, last run on 0.1020.0, macOS arm64, before Vaector became a
diagramming tool.

**Documents.** [design.md](docs/design.md),
[compatibility-baseline.md](docs/compatibility-baseline.md),
[function-policy.md](docs/function-policy.md) and the generated
[function inventory](docs/function-inventory.md), which covers 386 core
functions, 119 converter helpers and 42 optional manifests.
[rexxjs-tracking.md](docs/rexxjs-tracking.md) sets RexxJS and RexxAE against
each other, function by function and language feature by feature, each
feature probe run on both engines when it is generated (`make tracking`;
`make parity` fails when it is stale). [Aether integration status](docs/aether-issues.md)
records open transport concerns and resolved toolchain regressions. The
[documentation index](docs/README.md) links the usage guides, contracts and
archived investigations.
