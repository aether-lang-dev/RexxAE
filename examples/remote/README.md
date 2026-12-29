# Remote: Rexx from one process to another

[Vaector](../vaector/README.md), an Aether application in one process, takes Rexx
from controllers in other processes, at a port it is given: single commands, lines that share a
session, values and whole scripts. A controller that is itself a Rexx
application says in its script which applications it wants and gives each a
name of its own, as an ARexx script named a port. No script and no secret
passes through a file the script can see; the Rexx travels on a connection
whose every line is sealed.

```
 process 1                           process 2, started as
 rexx: RexxAE runs the script          vaector --port:vaector shapes.txt
                                     Vaector: RexxAE embedded, the drawing,
   ADDRESS "port:vaector" ----------->  listening on 127.0.0.1:13728
     AUTH "vaector" AS VAECTOR           (PORT_FOR('vaector'); both ends work it out)
   'add square 50 50 40'
   SAY RESULT     /* Vaector's answer */
```

## Run it

```sh
make remote
export VAECTOR_KEY=$(openssl rand -hex 16)
./build/vaector/vaector --port:vaector shapes.txt
```

Vaector says where it listens, on stdout and on its status line:
`--port:vaector` is 127.0.0.1:13728. Every frame each way is sealed with the
key in `VAECTOR_KEY`; without one, the window still opens but does not listen.

In a second terminal, with the same `VAECTOR_KEY`:

```sh
# A whole script, sent to Vaector and run there.
./build/rexx send --port:vaector examples/vaector/scripts/row.rexx

# One command, as a script's ADDRESS VAECTOR 'add ...' sends it: Vaector's
# RESULT is printed, or its ERRORTEXT, with its RC as the exit code.
./build/rexx send --port:vaector command 'add circle 320 200 30'

# Lines. One connection is one session: variables carry from line to line,
# for as long as the controller stays connected.
./build/rexx send --port:vaector do 'x = 6 * 7' do "SAY 'x is' x"

# A value, worked out there, as JSON.
./build/rexx send --port:vaector value 'SHAPES()'

# A script run here, on RexxAE, that reaches Vaector at its port.
./build/rexx examples/remote/scripts/shapes.rexx
```

Or stay connected and type Rexx at a prompt, a line at a time, into one
session that keeps its variables until you leave:

```sh
./build/rexx send --port:vaector repl
```

```
rexx> ADDRESS VAECTOR
rexx> DO i = 1 TO 3; 'add square' i * 100 100 30; END
rexx> = RESULT
shape-4
rexx> :value SHAPE(RESULT)
{"id":"shape-4","kind":"square","x":300,"y":100,"size":30,"w":30,"h":30,"z":4,"fill":"#3b82f6","stroke":"#1e293b","width":1.5,"opacity":1,"angle":0}
```

`= EXPR` says a value; `:begin` ... `:run` sends several lines as one script;
`:value`, `:command`, `:load FILE` and `:reset` are the other operations above;
`:help` lists them and `:quit` (or end of input) leaves. A line that fails is
reported and the session carries on. Each line shows in Vaector's Script and Trace tabs as
it runs. RexxJS's variable names are case-sensitive, and so are RexxAE's:
`RESULT` is not `result`.

The shapes appear in Vaector's window as each request is served. What a
script sent to Vaector can do is in [Vaector's README](../vaector/README.md#rexx-in-the-drawing).

`make remote-test` builds everything, runs the specs
(Vaector's own, `tests/test_vaector_*.ae`, and
[tests/test_remote.ae](../../tests/test_remote.ae), no sockets), then starts
Vaector headless at a port of its own and checks the conversation, the
refusals and a squatter on its port
([tools/test_remote.sh](../../tools/test_remote.sh)).

## For an agent

An LLM agent works an application the way anyone at a shell does: it sends
Rexx, and reads what the script says. One verb does everything, with loops
and routines where a tool call for each step would otherwise be. Three things
make an application fit for it, and Vaector has them:

- **`help`**, a command whose `RESULT` says how to use it: commands,
  functions, an example, and what this Rexx is like. The agent learns the
  application from the application.
- **`picture`**, a command whose `RESULT` is a PNG in base64, so it can see
  what it did. It comes over the same sealed connection; no file is written,
  and it is painted with `--headless` too.
- **A script sent whole is one step for undo**, for whoever is at the window.

```sh
S="./build/rexx send --port:vaector"
$S command help
$S run - <<'REXX'
ADDRESS VAECTOR
'add rect 40 80 120 40'
'set' RESULT 'text Hello'
SAY 'drew' RESULT
REXX
$S command 'picture numbers 800' | base64 -d > look.png   # to a file only because you ask
$S command undo
```

**An agent that speaks MCP and has no shell** has the same through
`rexx mcp` ([mcp.ae](mcp.ae)), a Model Context Protocol server on stdin and
stdout. It has three tools, `help`, `run` (a script, and a picture afterwards
if asked) and `picture`, and knows nothing of Vaector: they are the two
commands above and a script, for any application on this wire. The JSON is
MCP's envelope; what is in it is Rexx, text and the picture. An MCP client is
told of it like this:

```json
{"mcpServers": {"vaector": {
  "command": "/path/to/build/rexx",
  "args": ["mcp", "--port:vaector"],
  "env": {"VAECTOR_KEY": "the key Vaector was started with"}}}}
```

It serves protocol versions 2024-11-05 to 2025-11-25, which open with
`initialize`, and 2026-07-28, which does not. Vaector may be started after it,
or stopped and started again; a request in between says it is not there.

**What an agent can touch** is the drawing: a script has no files, processes
or network. `save` is the one command that reaches a file, the one that is
open, and Vaector refuses it to `rexx mcp` unless that is given
`--allow-save`. That keeps an agent from saving unasked; it is not a wall
against a program that holds the key, which can use `rexx send`.

## The port and the key

Vaector listens on 127.0.0.1 only, and every line each way is sealed: one
frame a line, Ascon-AEAD128 under a key derived from the application's key,
with the time it was sealed inside ([secure_channel.ae](secure_channel.ae),
copied from sae, which copied it from aeo). A frame that does not open, was
sealed more than 30 seconds away from now, or has been seen before ends the
connection.

```sh
./build/vaector/vaector --port:vaector shapes.txt              # 13728, key in VAECTOR_KEY
./build/vaector/vaector --port:13728 --auth:vaector shapes.txt # the same
./build/vaector/vaector --port:sketch shapes.txt            # another port, key in SKETCH_KEY
./build/rexx send --port:sketch ...                   # and a controller for it
```

```rexx
ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
ADDRESS "port:13728" AUTH "vaector" AS VAECTOR      /* the same */
```

- **The port** is a number, or a name made a number by the
  [port-calculator](https://github.com/paul-hammant/port-calculator) formula:
  the CRC-16/ARC of the name's UTF-8 bytes, in NFC, lowered one code point
  at a time by Unicode's simple mapping, and in NFC again, plus 1024 when
  under 1024 ("vaector" is 13728). Scripts have it as the RexxAE builtin `PORT_FOR`.
  Both ends work it out; neither asks anything where the other is. Vaector and
  `rexx send` use `vaector` when no `--port:` is given.
- **`--auth:REF` and `AUTH` name a key; they are not the key.** Without
  `--auth:`, the port's name is the reference (`--port:vaector` is
  `--auth:vaector`); a port given as a number needs `--auth:`. Where a
  reference leads is the decision of whoever builds the application, not of
  RexxAE: an environment variable, the login keychain, Azure Key Vault,
  whatever the security team has chosen. It is all in one function,
  [secrets.ae](secrets.ae)'s `key_for`, for a developer to replace. This
  example's choice is the simplest that keeps the secret out of the script:
  the reference `vaector` reads `VAECTOR_KEY` (16 characters at least), for Vaector
  and its controllers alike. A host may as well take the AUTH text as the
  key itself, as RexxJS does; then the key is in the script.
- **Port numbers belong to the whole machine**, not to this user. If
  something else is on the port first Vaector will not listen (a second Vaector
  on the same port opens its window and says so). If something else takes
  the port while Vaector is not running, it cannot open a controller's frames,
  and its answers do not open with the key, so the controller says so (`an
  answer that does not open with the key`) rather than believing them. The
  key is the whole of the check, both ways. Two names can also land on one
  port; the formula has 64k values.

Nothing is written anywhere and nothing is looked up: ARexx's
`ADDRESS 'PAGESTREAM'` looked a name up in a list the whole machine shared;
here both ends agree on the port's name.

## `rexx`: run Rexx here, reach applications from it

[rexx.ae](rexx.ae) embeds RexxAE and runs Rexx itself; `rexx send`
([sender.ae](sender.ae)) passes Rexx to an application to run there and
does not run any here.

```sh
./build/rexx SCRIPT                           # a script, run here (- for stdin)
./build/rexx do LINE run FILE ...             # lines and scripts, run here, one session
./build/rexx repl                             # type Rexx at a prompt, run here, line by line
./build/rexx at Spraedsheet FILE              # a whole script sent to a sae application by name
./build/rexx send [--port:PORT] [--auth:REF] SCRIPT      # a script, run there
./build/rexx send [--port:PORT] [--auth:REF] OPERATION...
```

`rexx send`'s operations are `do LINE`, `run FILE`, `load FILE` (a script
into the session), `value EXPR`, `command TEXT`, `reset`, `wait MS` and
`repl`; FILE may be `-` for stdin. `rexx do` and `run` steps share one
RexxAE session, so a long-running controller alternates between single
commands and whole scripts.

`rexx repl` is the other way round from `rexx send ... repl`: each line is
run **here**, so its variables stay here for as long as the prompt does, and
each `ADDRESS` command is one request to the application, whose `RC`,
`RESULT` and `ERRORTEXT` come back here, as an ARexx script's did. Neither
Vaector nor a sae application keeps anything between the requests, so the same
lines work against both. It may follow `do` and `run` steps, in their
session (`rexx do 'ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR' repl`);
`:begin ... :run`, `:load FILE`, `= EXPR`, `:reset`, `:help` and `:quit` as
in `rexx send`'s.

```
$ ./build/rexx repl
rexx> ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
rexx> ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET
rexx> ADDRESS VAECTOR 'count'
rexx> n = RESULT                        /* Vaector's answer, kept here */
rexx> ADDRESS SHEET 'SETCELL("A1", "' || n || '")'
rexx> SAY RC RESULT
0 4
rexx> = ASK('sheet', 'GETCELL("A1")') * 10
40
```

A script run by `rexx` names applications with RexxJS's registration form,
`ADDRESS "port:..." AUTH "..." AS name`, every application at its port:

```rexx
ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR                           /* Vaector, its key in VAECTOR_KEY */
ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET    /* a sae application, its key in its courier file */
```

RexxAE records the name, its target and its AUTH and leaves their meaning to
the host (`rexxae_environment_target`, `rexxae_environment_auth`). `rexx`
connects to the port with the key the reference leads to, kept open for as
long as it runs; or, for `AUTH "courier:<application>"`, takes the key from
that sae application's courier file, checks the file names the same port,
and uses sae's sealed control bus, a request at a time
([below](#see-also-spraedsheet)). Where the key comes from says which wire:
a reference, the remote wire; a courier file, sae's bus.

| In a script run by `rexx` | What happens |
|---|---|
| `ADDRESS VAECTOR 'add square 50 50 40'` | That one command goes to Vaector. `RC`, `RESULT` and `ERRORTEXT` are Vaector's answer; `RC` 2 when it cannot be reached. The script carries on. |
| `ASK('vaector', 'SHAPES()')` | An expression worked out there. The answer keeps its type, so an array goes straight into `DO ... OVER` here. A failure is an error at that line. |
| `RUN_AT('vaector', program)` | A whole program, as text or as an array of lines, run there on its own. Returns `{said: [...], result: ..., exit: n}`. |
| `ADDRESS SHOP 'x'` with no `ADDRESS "..." AS SHOP` | `RC` 13: no environment of that name. |
| `ADDRESS "port:..." AS P` with no `AUTH`, a reference with no key behind it, another key | `RC` 2, and `ERRORTEXT` says which. |
| `ADDRESS "Spraedsheet" AS S`, a name and no port | `RC` 2: an application is reached at its port; the message says how. |
| `AUTH "courier:Spraedsheet"` at another port than its courier file names | `RC` 2, naming both. |
| `ADDRESS "http://..." AS U` | `RC` 2: this host reaches applications at a port, not by URL. |

## See also: Spraedsheet

[Spraedsheet](https://github.com/aether-lang-dev/spraedsheet) is a compatible
sibling, not a RexxAE example: a sae application whose interpreter is
RexxJS. `rexx` reaches it at the port its control bus's name stands for
(`spreadsheet`: 14919; sae listens there since 2026-12-21) over sae's sealed
control bus
([sheetbus.ae](sheetbus.ae), the steps of sae's `sae-bus`; nothing else needs
to be installed), so one RexxAE script can read Vaector and write into
Spraedsheet.

A sae application, when it starts, writes a **courier file**: where its
control bus listens and a key made fresh for this launch; `rexx` reads it for
the key (`AUTH "courier:Spraedsheet"`), the port it works out from the name
([sae docs/control-bus.md](https://github.com/aether-lang-dev/sae-it-aint-so/blob/main/docs/control-bus.md)).
It is `<the application's data folder>/.control-bus`
(`~/Library/Application Support/<name>` on macOS, `~/.local/share/<name>`
elsewhere), JSON with `url` and `key`, readable by this user only, and
removed when the application stops. The key is never in a script or the
environment. The file is a key courier kept to one user: whoever can read this user's files
can drive the application. Vaector writes none; it is reached at its port.

[scripts/tosheet.rexx](scripts/tosheet.rexx) writes each shape's
kind and size into the sheet, has Spraedsheet total the sizes with a formula,
and compares that total with its own; [ledger.rexx](scripts/ledger.rexx),
[fill.rexx](scripts/fill.rexx) and [quotes.rexx](scripts/quotes.rexx) talk to
Spraedsheet alone.

`make remote-sheet-test` starts Spraedsheet without a window, and Vaector
headless beside it, and checks these
([tools/test_remote_sheet.sh](../../tools/test_remote_sheet.sh)). It needs a
built sae and a spraedsheet checkout beside this one, and exits 3, not 0,
when they are missing.

The two answer differently, because they are different applications:

| | Vaector (RexxAE) | Spraedsheet (RexxJS) |
|---|---|---|
| What `ADDRESS` sends | A command to the drawing | An expression: its value is the answer |
| `RESULT` after it | Vaector's answer to the command | The expression's value |
| Variables there, between requests | Kept, for this controller's connection | None: each request starts clean |
| A whole program's answer | What it said, and its `EXIT` code (`result` is null) | What it said, and its `RESULT` (`exit` is 0) |
| A program that fails part way | What it did to the drawing stays | Taken back whole |
| Connection | One, kept open, a frame a line | One per request, an HTTP POST |
| Time allowed | 2 seconds or 200000 steps | 10 seconds |

The dialects differ too, so a line is written for the interpreter that will
run it. A double-quoted string with a backslash in it, for one, is plain
text to RexxJS and refused by RexxAE. A request sees the names where it
runs, not the controller's variables: put values into the request text.

RexxJS accepts `ADDRESS "target" AS name` only with an http(s) URL as the
target, and reaches the URL itself; that cannot open sae's sealed bus, which
is why Spraedsheet's own REXX scripts go through `sae-bus`. An application's
name as the target is a RexxAE addition, suggested for RexxJS in
[docs/rexxjs-suggestions.md](../../docs/rexxjs-suggestions.md).

## The files

| File | What it is |
|---|---|
| [server.ae](server.ae) | The application's side: listens at its port, gives each connected controller its turn. Vaector calls it from a window timer, or its own loop when headless. |
| [protocol.ae](protocol.ae) | One controller's conversation, without a socket: frames in, answers out. |
| [session.ae](session.ae) | Runs submitted Rexx on RexxAE against the drawing: the step loop, the mounted functions, the limits, and single commands. |
| [client.ae](client.ae) | A controller's connection, for any Aether program. |
| [rexx.ae](rexx.ae) | `rexx`: embeds RexxAE and runs scripts here; they name what they reach. |
| [sender.ae](sender.ae) | `rexx send`: passes Rexx along to an application at a port, and runs none here. |
| [courier.ae](courier.ae) | A sae application's courier file: where it lives, reading it. |
| [portname.ae](portname.ae) | `port:` targets: a number, or a name by the port-calculator formula (as `PORT_FOR`). |
| [secrets.ae](secrets.ae) | Where an `AUTH` reference leads: the one function a developer replaces. |
| [sealed.ae](sealed.ae), [secure_channel.ae](secure_channel.ae) | Sealing and opening frames; refusing stale and replayed ones. |
| [wire.ae](wire.ae) | Lines on a TCP connection, for both ends. |
| [sheetbus.ae](sheetbus.ae) | sae's control bus, for reaching Spraedsheet. |
