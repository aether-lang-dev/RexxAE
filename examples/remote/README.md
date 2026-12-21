# Remote: Rexx from one process to another

[Draw](../draw/README.md), an Aether application in one process, takes Rexx
from controllers in other processes: single commands, lines that share a
session, values and whole scripts. A controller that is itself a Rexx
application says in its script which applications it wants and gives each a
name of its own, as an ARexx script named a port. No script and no secret
passes through a file the script can see; the Rexx travels on a connection
whose every line is sealed.

```
 process 1                           process 2, started as
 drive: RexxAE runs the script         draw shapes.txt --port draw --auth draw
                                     Draw: RexxAE embedded, the drawing,
   ADDRESS "port:draw" ----------->  listening on 127.0.0.1:40406
     AUTH "draw" AS CANVAS           (PORT_FOR('draw'); both ends work it out)
   'add square 50 50 40'
   SAY RESULT     /* Draw's answer */
```

Draw listens only where it is told to: `--port draw` makes it listen on
40406, `--port 40406` does the same, and with no flags it listens on a port
the operating system picks and writes a courier file instead (both below).

## Two ways to reach an application

Both listen on 127.0.0.1 only, and both seal every line each way: one frame
a line, Ascon-AEAD128 under a key derived from the application's key, with
the time it was sealed inside ([secure_channel.ae](secure_channel.ae),
copied from sae, which copied it from aeo). A frame that does not open, was
sealed more than 30 seconds away from now, or has been seen before ends the
connection. What differs is how a controller learns the port and the key.

### At a port, with a key reference: nothing looked up

```rexx
ADDRESS "port:draw" AUTH "draw" AS CANVAS
ADDRESS "port:40406" AUTH "draw" AS CANVAS      /* the same */
```

```sh
DRAW_KEY=... ./build/draw/draw shapes.txt --port draw --auth draw
```

- **The port** is a number, or a name made a number by the
  [port-calculator](https://github.com/paul-hammant/port-calculator) formula:
  the CRC-16/ARC of the name's UTF-8 bytes, in NFC, lowered one code point
  at a time by Unicode's simple mapping, and in NFC again, plus 1024 when
  under 1024 ("draw" is 40406). Scripts have it as the RexxAE builtin `PORT_FOR`.
  Both ends work it out; neither asks anything where the other is.
- **`AUTH` names a key; it is not the key.** Where a reference leads is the
  decision of whoever builds the application, not of RexxAE: an environment
  variable, the login keychain, Azure Key Vault, whatever the security team
  has chosen. It is all in one function, [secrets.ae](secrets.ae)'s
  `key_for`, for a developer to replace. This example's choice is the
  simplest that keeps the secret out of the script: `AUTH "draw"` reads
  `DRAW_KEY` (16 characters at least), for Draw and its controllers alike. A host may as well take the AUTH text as the key itself,
  as RexxJS does; then the key is in the script.
- **Port numbers belong to the whole machine**, not to this user. If
  something else is on the port first Draw will not start. If
  something else takes it while Draw is not running, it cannot
  open a controller's frames, and its answers do not open with the key, so
  the controller says so (`an answer that does not open with the key`)
  rather than believing them. The key is the whole of the check, both ways.
  Two names can also land on one port; the formula has 64k values.

### By an application's name: sae's control bus scheme

```rexx
ADDRESS "Draw" AS CANVAS
```

```sh
./build/draw/draw shapes.txt
```

Each application, when it starts, writes a **courier file**: where it is
listening and a key made fresh for this launch. This is sae's control-bus
scheme ([sae docs/control-bus.md](https://github.com/aether-lang-dev/sae-it-aint-so/blob/main/docs/control-bus.md)),
and the way sae applications such as Spraedsheet are found too:

- **The courier file**, `<the application's data folder>/.control-bus`, JSON
  with `url` and `key`, readable by this user only (written empty, made
  0600, filled, then moved into place). The data folder is the usual place
  for an application of that name: `~/Library/Application Support/<name>` on
  macOS, `~/.local/share/<name>` elsewhere (sae's rule). It is removed when
  the application stops. `DRAW_APPDATA_DIR` and `SAE_APPDATA_DIR` move
  where an application writes it, but a controller looks only in the usual
  place, so a moved one is found by nobody.
- **A key per launch**, from the operating system's random source and never
  printed. No `AUTH`: the key is in the file.

This is a service locator, kept to one user: whoever can read this user's
files can drive the application, and a process running as this user could
write a courier file of its own where an application's would be. ARexx's
`ADDRESS 'PAGESTREAM'` looked a name up in a list the whole machine shared.

## Run it

```sh
make remote
./build/draw/draw shapes.txt
```

(or `DRAW_KEY=$(openssl rand -hex 16) ./build/draw/draw shapes.txt --port
draw --auth draw`, and the same `DRAW_KEY` with `send --port draw --auth
draw ...` below.)

In a second terminal:

```sh
# One command, as a script's ADDRESS CANVAS 'add ...' sends it: Draw's
# RESULT is printed, or its ERRORTEXT, with its RC as the exit code.
./build/remote/send command 'add circle 320 200 30'

# Lines. One connection is one session: variables carry from line to line,
# for as long as the controller stays connected.
./build/remote/send do 'x = 6 * 7' do "SAY 'x is' x"

# A whole script, read by the controller from stdin and sent over the wire.
./build/remote/send run - < examples/draw/scripts/row.rexx

# A value, worked out there, as JSON.
./build/remote/send value 'SHAPES()'
```

Or stay connected and type Rexx at a prompt, a line at a time, into one
session that keeps its variables until you leave:

```sh
./build/remote/send repl
```

```
rexx> ADDRESS CANVAS
rexx> DO i = 1 TO 3; 'add square' i * 100 100 30; END
rexx> = RESULT
4
rexx> :value SHAPE(4)
{"id":4,"kind":"square","x":300,"y":100,"size":30}
```

`= EXPR` says a value; `:begin` ... `:run` sends several lines as one script;
`:value`, `:command`, `:load FILE` and `:reset` are the other operations above;
`:help` lists them and `:quit` (or end of input) leaves. A line that fails is
reported and the session carries on. Each line shows in Draw's TRACE panel as
it runs. RexxJS's variable names are case-sensitive, and so are RexxAE's:
`RESULT` is not `result`.

The shapes appear in Draw's window as each request is served. What a
script sent to Draw can do is in [Draw's README](../draw/README.md#rexx-in-the-drawing).

`make remote-test` builds everything, runs the specs
([tests/test_draw_doc.ae](../../tests/test_draw_doc.ae) and
[tests/test_remote.ae](../../tests/test_remote.ae), no sockets), then starts
Draw headless with a scratch `HOME` and checks the conversation, both ways of
reaching it, the refusals and a squatter on its port
([tools/test_remote.sh](../../tools/test_remote.sh)).

## `drive`: a controller whose scripts name what they reach

[drive.ae](drive.ae) embeds RexxAE and runs Rexx itself. Its scripts name
applications with RexxJS's registration form, `ADDRESS "target" [AUTH
"..."] AS name`, the target being a port or an application's name:

```rexx
ADDRESS "port:draw" AUTH "draw" AS CANVAS   /* at a port, with a key reference */
ADDRESS "Draw" AS CANVAS                    /* by its name, through its courier file */
```

RexxAE records the name, its target and its AUTH and leaves their meaning to
the host (`rexxae_environment_target`, `rexxae_environment_auth`). `drive`
connects to the port with the key the reference leads to, or reads the
application's courier file and goes by what it names: the sealed wire
(`tcp://`), or sae's sealed control bus (`http://`, see
[below](#see-also-spraedsheet)). A wire connection is kept open for as long
as `drive` runs.

| In a script run by `drive` | What happens |
|---|---|
| `ADDRESS CANVAS 'add square 50 50 40'` | That one command goes to Draw. `RC`, `RESULT` and `ERRORTEXT` are Draw's answer; `RC` 2 when it cannot be reached. The script carries on. |
| `ASK('canvas', 'SHAPES()')` | An expression worked out there. The answer keeps its type, so an array goes straight into `DO ... OVER` here. A failure is an error at that line. |
| `RUN_AT('canvas', program)` | A whole program, as text or as an array of lines, run there on its own. Returns `{said: [...], result: ..., exit: n}`. |
| `ADDRESS SHOP 'x'` with no `ADDRESS "..." AS SHOP` | `RC` 13: no environment of that name. |
| `ADDRESS "port:..." AS P` with no `AUTH`, a reference with no key behind it, another key | `RC` 2, and `ERRORTEXT` says which. |
| `ADDRESS "http://..." AS U`, or a name with `AUTH "..."` | `RC` 2: this host reaches applications at a port or by name, and a name's key is in its courier file. |

```sh
./build/remote/drive run examples/remote/scripts/shapes.rexx
./build/remote/drive do 'ADDRESS "Draw" AS CANVAS' do "SAY ARRAY_LENGTH(ASK('canvas', 'SHAPES()'))"
./build/remote/drive at Draw examples/draw/scripts/report.rexx
```

`drive do`, `run` and `at` can be mixed in any order on one command line;
the `do` and `run` steps share one RexxAE session, so a long-running
controller alternates between single commands and whole scripts the same
way. `drive at NAME FILE` sends a whole program as it is, in that
application's dialect.

## See also: Spraedsheet

[Spraedsheet](https://github.com/aether-lang-dev/spraedsheet) is a compatible
sibling, not a RexxAE example: a sae application whose interpreter is
RexxJS. `drive` reaches it by its name over sae's sealed control bus
([sheetbus.ae](sheetbus.ae), the steps of sae's `sae-bus`; nothing else needs
to be installed), so one RexxAE script can read Draw and write into
Spraedsheet. [scripts/tosheet.rexx](scripts/tosheet.rexx) writes each shape's
kind and size into the sheet, has Spraedsheet total the sizes with a formula,
and compares that total with its own; [ledger.rexx](scripts/ledger.rexx),
[fill.rexx](scripts/fill.rexx) and [quotes.rexx](scripts/quotes.rexx) talk to
Spraedsheet alone.

`make remote-sheet-test` starts Spraedsheet without a window, and Draw
headless beside it, and checks these
([tools/test_remote_sheet.sh](../../tools/test_remote_sheet.sh)). It needs a
built sae and a spraedsheet checkout beside this one, and exits 3, not 0,
when they are missing.

The two answer differently, because they are different applications:

| | Draw (RexxAE) | Spraedsheet (RexxJS) |
|---|---|---|
| What `ADDRESS` sends | A command to the drawing | An expression: its value is the answer |
| `RESULT` after it | Draw's answer to the command | The expression's value |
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
| [server.ae](server.ae) | The application's side: listens at its port or writes its courier file, gives each connected controller its turn. Draw calls it from a window timer, or its own loop when headless. |
| [protocol.ae](protocol.ae) | One controller's conversation, without a socket: frames in, answers out. |
| [session.ae](session.ae) | Runs submitted Rexx on RexxAE against the drawing: the step loop, the mounted functions, the limits, and single commands. |
| [client.ae](client.ae) | A controller's connection, for any Aether program. |
| [send.ae](send.ae) | A controller that passes text along and does not link RexxAE. |
| [drive.ae](drive.ae) | A controller that embeds RexxAE; its scripts name what they reach. |
| [courier.ae](courier.ae) | The courier file: where it lives, writing it privately, reading it. |
| [portname.ae](portname.ae) | `port:` targets: a number, or a name by the port-calculator formula (as `PORT_FOR`). |
| [secrets.ae](secrets.ae) | Where an `AUTH` reference leads: the one function a developer replaces. |
| [sealed.ae](sealed.ae), [secure_channel.ae](secure_channel.ae) | Sealing and opening frames; refusing stale and replayed ones. |
| [wire.ae](wire.ae) | Lines on a TCP connection, for both ends. |
| [sheetbus.ae](sheetbus.ae) | sae's control bus, for reaching Spraedsheet. |
