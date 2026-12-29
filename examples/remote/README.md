# Remote: Rexx from one process to another

[Vaector](../vaector/README.md) listens at a port on this computer, and
programs in other processes send it Rexx. One program, `rexx`, is every way in:

| You want to | Use | Rexx runs |
|---|---|---|
| Send a script, a line or a command to Vaector | [`rexx send`](#send-rexx-to-vaector) | in Vaector |
| Let an LLM agent draw | [`rexx send`, or `rexx mcp`](#let-an-agent-use-it) | in Vaector |
| Write a script that works several applications | [`rexx SCRIPT`](#script-several-applications) | here, sending each a request at a time |

Everything goes over one connection to `127.0.0.1`, sealed with a key both ends
hold ([the port and the key](#the-port-and-the-key)). Nothing is written to a
file on the way, and nothing is looked up.

## Start

```sh
make remote
export VAECTOR_KEY=$(openssl rand -hex 16)
./build/vaector/vaector --port:vaector shapes.txt
```

Vaector says where it listens, on stdout and on its status line. Without a key
the window still opens, but does not listen. `--headless` serves with no window.

Everything below is typed in a second terminal with the same `VAECTOR_KEY`.
`--port:vaector` may be left out: it is what `rexx send` and `rexx mcp` use when
no port is given.

## Send Rexx to Vaector

```sh
./build/rexx send examples/vaector/scripts/row.rexx       # a script, run there
./build/rexx send command 'add circle 320 200 30'         # one command: prints RESULT
./build/rexx send do 'x = 6 * 7' do "SAY 'x is' x"        # lines that share variables
./build/rexx send value 'SHAPES()'                        # an expression's value, as JSON
./build/rexx send repl                                    # type Rexx at a prompt
```

What a script can do there is in
[Vaector's README](../vaector/README.md#rexx-in-the-drawing), or
`./build/rexx send command help`. The shapes appear in the window as each
request is served, and the Rexx in its Script and Trace tabs.

`rexx send [--port:PORT] [--auth:REF]` takes a script alone, or any number of
these in turn, over one connection:

| Operation | What it does | Undo in Vaector |
|---|---|---|
| `run FILE` | A script on its own: no variables in, none kept | one step |
| `load FILE` | A script into the session: its variables stay | one step |
| `do LINE` | A line into the session | a step for each command |
| `command TEXT` | One command and no Rexx: `RESULT` on stdout, or `ERRORTEXT` on stderr, with `RC` as the exit code | one step |
| `value EXPR` | An expression, worked out with the session's variables | |
| `reset` | The session's variables forgotten | |
| `wait MS` | Stay connected, idle | |
| `repl` | A prompt, for the rest of the session | |

FILE may be `-` for stdin. A session lasts as long as its connection.

At the prompt each line is run in the session, and a line that fails is
reported and forgotten:

```
rexx> ADDRESS VAECTOR
rexx> DO i = 1 TO 3; 'add square' i * 100 100 30; END
rexx> = RESULT
shape-3
```

`= EXPR` says a value, `:begin` ... `:run` sends several lines as one script,
`:value`, `:command`, `:load FILE` and `:reset` are the operations above, and
`:help` and `:quit` are what they say.

## Let an agent use it

An LLM agent works Vaector as anyone at a shell does: it sends a script and
reads what the script says. One script, with loops and routines, does what
would otherwise be a tool call for every shape. Two commands are there for it:

- **`help`**: `RESULT` is how to draw here, so the agent learns Vaector from
  Vaector.
- **`picture [page|numbers|selection] [WIDTH]`**: `RESULT` is a PNG in base64,
  so it can see what it did. It comes back over the connection, and no file is
  written.

### With a shell

```sh
./build/rexx send command help
./build/rexx send run - <<'REXX'
ADDRESS VAECTOR
'add rect 40 80 120 40'
'set' RESULT 'text Hello'
SAY RC ERRORTEXT
REXX
./build/rexx send command 'picture numbers 800' | base64 -d > look.png
./build/rexx send command undo                  # takes back the whole script
```

### With MCP

For an agent with no shell, `rexx mcp` is a Model Context Protocol server on
stdin and stdout. Tell the MCP client:

```json
{"mcpServers": {"vaector": {
  "command": "/path/to/build/rexx",
  "args": ["mcp", "--port:vaector"],
  "env": {"VAECTOR_KEY": "the key Vaector was started with"}}}}
```

It has three tools: `help`, `run` (a script, and a picture afterwards if
asked) and `picture`. It is a front to `rexx send` that knows nothing of
Vaector, so any application on this wire that answers `help` and `picture` will
do. Vaector may be started after it, or stopped and started again. It serves
protocol versions 2024-11-05 to 2025-11-25, and 2026-07-28.

### What an agent can touch

The drawing. A script has no files, processes or network. The one command that
reaches a file is `save`, which writes the one that is open, and through
`rexx mcp` it is refused unless that is started with `--allow-save`. That keeps
an agent from saving unasked. It is no wall against a program that holds the
key, which can use `rexx send`.

## Script several applications

`rexx` also runs Rexx itself, on the RexxAE inside it. Such a script says which
applications it wants and gives each a name, as an ARexx script named a port:

```rexx
ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
ADDRESS VAECTOR 'add square 50 50 40'      /* one command, run there */
SAY RC RESULT                              /* its answer, here */
DO s OVER ASK('vaector', 'SHAPES()')       /* a value from there, its type kept */
  SAY s.id s.kind
END
```

```sh
./build/rexx examples/remote/scripts/shapes.rexx   # a script (- for stdin)
./build/rexx do LINE run FILE ...                  # lines and scripts, one session
./build/rexx repl                                  # a prompt; may follow do and run
./build/rexx at Spraedsheet FILE                   # a script sent whole to a sae application
```

| In the script | What happens |
|---|---|
| `ADDRESS VAECTOR 'text'` | One command there. `RC`, `RESULT` and `ERRORTEXT` are its answer, and the script carries on whatever it is. |
| `ASK('vaector', expr)` | An expression worked out there; the answer keeps its type. A failure is an error at that line. |
| `RUN_AT('vaector', program)` | A program, as text or an array of lines, run there on its own: `{said: [...], result: ..., exit: n}`. |

A name that leads nowhere sets `RC` and says why in `ERRORTEXT`:

| `RC` | When |
|---|---|
| 13 | No `ADDRESS "..." AS` gave the name |
| 2 | The target is not `port:`; there is no `AUTH`, or no key behind it, or another key; nothing is listening; or a courier file names another port |

**`rexx repl` and `rexx send repl` are opposite ways round.** In the first the
variables are here and each `ADDRESS` command is a request, so one prompt can
work several applications; in the second every line, and its variables, are
Vaector's:

```
$ ./build/rexx repl
rexx> ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
rexx> ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET
rexx> ADDRESS VAECTOR 'count'
rexx> n = RESULT                        /* Vaector's answer, kept here */
rexx> ADDRESS SHEET 'SETCELL("A1", "' || n || '")'
rexx> = ASK('sheet', 'GETCELL("A1")') * 10
40
```

RexxAE only records a name's target and `AUTH`; what they mean is the host's
to decide (`rexxae_environment_target`, `rexxae_environment_auth`), here
`rexx`'s. A key reference means this wire, kept open as long as `rexx` runs; a
courier file means sae's, a request at a time ([Spraedsheet](#see-also-spraedsheet)).

## The port and the key

```sh
./build/vaector/vaector --port:vaector shapes.txt               # port 13728, key in VAECTOR_KEY
./build/vaector/vaector --port:13728 --auth:vaector shapes.txt  # the same
./build/vaector/vaector --port:sketch shapes.txt                # another port, key in SKETCH_KEY
./build/rexx send --port:sketch command count                   # and a way in to it
```

In a script the same are `"port:vaector" AUTH "vaector"` and
`"port:13728" AUTH "vaector"`.

**The port** is a number, or a name made a number by the
[port-calculator](https://github.com/paul-hammant/port-calculator) formula, so
both ends work it out and neither asks where the other is. (It is the CRC-16/ARC
of the name's UTF-8 bytes, in NFC, lowered one code point at a time by Unicode's
simple mapping, and in NFC again, plus 1024 when under 1024. RexxAE has it as
the builtin `PORT_FOR`.)

**`--auth:REF` and `AUTH` name a key; they are not the key.** Here the reference
`vaector` reads the environment variable `VAECTOR_KEY`, 16 characters at least.
Without `--auth:`, a port's name is its reference; a port given as a number
needs one. Where a reference leads is for whoever builds the application to
decide: a login keychain, Azure Key Vault, whatever the security team has
chosen. It is one function to replace, [secrets.ae](secrets.ae)'s `key_for`.

**The key is the whole of the check, both ways.** Each line is a frame sealed
with Ascon-AEAD128 under a key derived from it, with the time inside
([secure_channel.ae](secure_channel.ae), from sae, which has it from aeo). One
that does not open, was sealed more than 30 seconds away from now, or has been
seen before ends the connection.

**Port numbers belong to the whole machine**, not to this user, and two names
can land on one port. If something else has the port first, Vaector does not
listen, and says so. If something takes it while Vaector is not running, it
cannot open what is sent to it, and its answers are not believed (`an answer
that does not open with the key`).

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
| A program that fails part way | What it did to the drawing stays, as one step for undo | Taken back whole |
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

## Inside

`make remote-test` builds everything, runs the specs (no sockets), then starts
Vaector headless at a port of its own and checks the conversation, the
refusals, a squatter on its port and an MCP client
([tools/test_remote.sh](../../tools/test_remote.sh)).

| File | What it is |
|---|---|
| **In the application** | |
| [server.ae](server.ae) | Listens at its port and gives each controller its turn, from a window's timer or its own loop. |
| [protocol.ae](protocol.ae) | One controller's conversation, without a socket: frames in, answers out. |
| [session.ae](session.ae) | Runs the Rexx against the drawing: the step loop, the functions, the limits, single commands. |
| **In `rexx`** | |
| [rexx.ae](rexx.ae) | The command, and running Rexx here. |
| [sender.ae](sender.ae) | `rexx send`, and `rexx mcp`'s connection. |
| [mcp.ae](mcp.ae) | The Model Context Protocol, with no process or socket in it. |
| [client.ae](client.ae) | A controller's connection, for any Aether program. |
| **At both ends** | |
| [wire.ae](wire.ae) | Lines on a TCP connection. |
| [sealed.ae](sealed.ae), [secure_channel.ae](secure_channel.ae) | Sealing and opening frames; refusing stale and replayed ones. |
| [portname.ae](portname.ae), [secrets.ae](secrets.ae) | What `port:` and a key reference lead to. |
| **For Spraedsheet** | |
| [sheetbus.ae](sheetbus.ae), [courier.ae](courier.ae) | sae's control bus, and the file its key is in. |
