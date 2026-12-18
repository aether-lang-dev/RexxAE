# Remote: Rexx from one process to another, applications found by name

An Aether application in one process takes Rexx from controllers in other
processes: single lines, values, and whole scripts. A controller that is
itself a Rexx application names the applications it wants, as an ARexx
script named a port, and reaches each by that name. No script and no secret
passes through a file the script can see; the Rexx travels on a connection
whose every line is sealed.

```
 process 1                                  process 2
 drive: RexxAE runs the script     --->     stockroom: RexxAE, embedded
   ADDRESS "Stockroom" AS STOCK               the stock room's state
   ADDRESS "Spraedsheet" AS SHEET  --->     process 3
                                            Spraedsheet: RexxJS, embedded
```

## How an application is found, and who may reach it

Each application, when it starts, writes a **courier file**: where it is
listening and a key made fresh for this launch. This is sae's control-bus
scheme ([sae docs/control-bus.md](https://github.com/aether-lang-dev/sae-it-aint-so/blob/main/docs/control-bus.md)),
which Spraedsheet already uses, applied to the stock room too:

- **Loopback only.** It listens on 127.0.0.1, on a port the operating system
  picks at launch. Nothing announces the port; the courier file says.
- **A key per launch.** Made from the operating system's random source and
  never printed. It lasts until the application stops.
- **The courier file**, `<the application's data folder>/.control-bus`, JSON
  with `url` and `key`, readable by this user only (written empty, made
  0600, filled, then moved into place). The data folder is the usual place
  for an application of that name: `~/Library/Application Support/<name>` on
  macOS, `~/.local/share/<name>` elsewhere (sae's rule). It is removed when
  the application stops. `STOCKROOM_APPDATA_DIR` and `SAE_APPDATA_DIR` move
  where an application writes it, but a controller looks only in the usual
  place, so a moved one is found by nobody.
- **Every line sealed.** Each line each way is one frame: Ascon-AEAD128 under
  a key derived from the courier key, with the time it was sealed inside
  ([secure_channel.ae](secure_channel.ae), copied from sae, which copied it
  from aeo). A frame that does not open, was sealed more than 30 seconds
  away from now, or has been seen before ends the connection.

So whoever can read this user's files can drive the application, and nobody
else; a script names an application and holds neither port nor key. A
second stock room will not start while one is answering.

This is ARexx's `ADDRESS 'PAGESTREAM'` with the global port list taken
away: a name is looked up only in this user's own courier files.

## Run it

```sh
make remote
./build/remote/stockroom
```

In a second terminal:

```sh
# Lines. One connection is one session: variables carry from line to line,
# for as long as the controller stays connected.
./build/remote/send do 'x = 6 * 7' do "SAY 'x is' x"

# A whole script, read by the controller from stdin and sent over the wire.
./build/remote/send run - < examples/remote/scripts/restock.rexx

# A value, worked out there, as JSON.
./build/remote/send value "STOCK('bolt')"

# A script whose EXIT code becomes the controller's exit code.
./build/remote/send run examples/remote/scripts/pick.rexx; echo "exit $?"
```

`restock.rexx` prints, on a new room:

```
added 40 bolt - now 40
added 40 nut - now 40
added 100 washer - now 100
the room holds ["bolt","nut","washer"]
```

`make remote-test` builds everything, runs the specs
([tests/test_remote.ae](../../tests/test_remote.ae), no sockets), then starts
the processes with a scratch `HOME` and checks the conversation, the courier
file and the refusals ([tools/test_remote.sh](../../tools/test_remote.sh)).

## What a script sent to the stock room can do

| In the script | What happens in the stock room |
|---|---|
| `ADDRESS STOCK 'add bolt 5'` | 5 bolts go in. `RC` is 0, `RESULT` the new quantity. |
| `'take' name n` after `ADDRESS STOCK` | Taken if held. If not, `RC` is 4, `ERRORTEXT` says why, and the script carries on. |
| `'count bolt'` | `RESULT` is the quantity. |
| `STOCK('bolt')` | The quantity, as a number, usable in an expression. |
| `ITEMS()` | The item names as an array, for `DO name OVER ITEMS()`. |
| `SAY`, `EXIT n` | A line sent back as it is produced; the exit code sent at the end. |
| `ADDRESS SYSTEM 'id'`, or any other environment | Refused with `RC` 13. |

Everything else a script can call is a RexxAE builtin. The engine library is
built with no file, network or process access, so a script reaches the
outside only through the two functions and the one environment above.

## `drive`: a controller whose scripts name what they reach

[drive.ae](drive.ae) embeds RexxAE and runs Rexx itself. Its scripts name
applications with RexxJS's registration form, `ADDRESS "target" AS name`,
the target being an application's name:

```rexx
ADDRESS "Stockroom" AS STOCK          /* an Aether application, RexxAE inside */
ADDRESS "Spraedsheet" AS SHEET        /* a sae application, RexxJS inside */
```

RexxAE records the name and its target and leaves their meaning to the host
(`rexxae_environment_target`). `drive` reads the application's courier file
and goes by what it names: the stock room's sealed wire (`tcp://`), kept open
for as long as `drive` runs, or sae's sealed control bus (`http://`), a
request at a time. `drive` reaches sae's bus itself ([sheetbus.ae](sheetbus.ae),
the steps of sae's `sae-bus`); nothing else needs to be installed.

| In a script run by `drive` | What happens |
|---|---|
| `ADDRESS STOCK 'n = 3'` | That one line runs there. `RC` 0 and `RESULT`, or `RC` 1 and `ERRORTEXT` when it fails there, or `RC` 2 when the application cannot be reached. The script carries on. |
| `ASK('stock', 'n + 1')` | An expression worked out there. The answer keeps its type, so a number goes straight into arithmetic here. A failure is an error at that line. |
| `RUN_AT('sheet', program)` | A whole program, as text or as an array of lines, run there on its own. Returns `{said: [...], result: ..., exit: n}`. |
| `ADDRESS SHOP 'x'` with no `ADDRESS "..." AS SHOP` | `RC` 13: no environment of that name. |
| `ADDRESS "http://..." AS U`, or `AUTH "..."` | `RC` 2: this host finds applications by name, and their keys are in their courier files. |

```sh
./build/remote/drive do 'ADDRESS "Stockroom" AS STOCK' do "SAY ASK('stock', 'ITEMS()')"
./build/remote/drive run examples/remote/scripts/stocktake.rexx
./build/remote/drive at Spraedsheet - < examples/remote/scripts/fill.rexx
```

`drive do`, `run` and `at` can be mixed in any order on one command line;
the `do` and `run` steps share one RexxAE session, so a long-running
controller alternates between single commands and whole scripts the same
way. `drive at NAME FILE` sends a whole program as it is, in that
application's dialect.

[scripts/stocktake.rexx](scripts/stocktake.rexx) names both applications,
so three processes take part: it reads each quantity from the stock room,
writes it into Spraedsheet, has Spraedsheet total the column with a
formula, and compares that total with its own.

```
3 items written to the sheet
total worked out here: 180
total worked out by the sheet: 180
they agree
```

`make remote-sheet-test` starts Spraedsheet without a window, and the stock
room beside it, and checks this
([tools/test_remote_sheet.sh](../../tools/test_remote_sheet.sh)). It needs a
built sae and a spraedsheet checkout beside this one, and exits 3, not 0,
when they are missing.

### Where the two applications differ

The calls are shaped alike on purpose, and the scheme that finds and seals
them is the same. The differences that remain are real ones between the two
applications:

| | Stock room (RexxAE) | Spraedsheet (RexxJS) |
|---|---|---|
| What `ADDRESS` sends | A line: any statement | An expression: its value is the answer |
| `RESULT` after it | The last line the stock room said | The expression's value |
| Variables there, between requests | Kept, for this controller's connection | None: each request starts clean |
| A whole program's answer | What it said, and its `EXIT` code (`result` is null) | What it said, and its `RESULT` (`exit` is 0) |
| A program that fails part way | What it did to the room stays | Taken back whole |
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
| [stockroom.ae](stockroom.ae) | Process 2: writes the courier file, gives each connected controller its turn, owns the room. |
| [protocol.ae](protocol.ae) | One controller's conversation, without a socket: frames in, answers out. |
| [session.ae](session.ae) | Runs submitted Rexx on RexxAE: the step loop, the mounted functions, the limits. |
| [stock.ae](stock.ae) | The application's state and its three commands. Knows nothing of Rexx or sockets. |
| [courier.ae](courier.ae) | The courier file: where it lives, writing it privately, reading it. |
| [sealed.ae](sealed.ae), [secure_channel.ae](secure_channel.ae) | Sealing and opening frames; refusing stale and replayed ones. |
| [wire.ae](wire.ae) | Lines on a TCP connection, for both ends. |
| [client.ae](client.ae) | A controller's connection to the stock room, for any Aether program. |
| [send.ae](send.ae) | Process 1: a controller that passes text along. It does not link RexxAE. |
| [drive.ae](drive.ae) | Process 1 as a Rexx application: runs RexxAE scripts that name what they reach. |
| [sheetbus.ae](sheetbus.ae) | One request to a sae application's control bus. |
| [scripts/](scripts/) | `restock`, `pick` for the stock room; `ledger` (RexxAE) and `fill`, `quotes` (RexxJS) for Spraedsheet; `stocktake` for both. |

## The stock room's wire

Each line is one sealed frame. The plaintext of a request is
`{"op": ..., "text": ...}`:

| op | text |
|---|---|
| `do` | one line, run in the session |
| `load` | a whole script, run in the session; its variables stay |
| `run` | a whole script, run on its own: no variables in, none kept |
| `value` | one expression, worked out with the session's variables, which it leaves as they were |
| `reset` | (none) the session started again, empty |
| `quit` | (none) the connection closed |

The answers to one request are any number of `{"say": text}`, then one of
`{"ok": exit_code}`, `{"value": json}` or `{"err": message, "line": n}`,
each sealed. A frame that is refused gets one line in clear,
`REFUSED <why>`, and the connection is closed: a controller without the key
could not open anything sealed.

A session moves on only when a submission ends normally. After an `err` the
session's variables are as they were before that submission.

## Limits, and what this does not protect against

- **Anyone who can read this user's files can drive the stock room.** The
  courier file is the whole of the access check, as it is for sae's bus.
  Another user on the machine cannot read it; a process running as this
  user can.
- **There are no per-controller or per-script grants.** Every controller
  holding the key has the same authority, and `drive` reaches any
  application whose courier file it finds.
- **Replies are sealed but not checked for replay by the controller.** On
  loopback no other process can write into an established connection.
- **Several controllers, one at a time.** Up to 16 may stay connected, each
  with its own session, with no idle limit once a frame has opened (a
  connection that has not sent one within 5 seconds is dropped). One thread
  serves them in turn, a whole request at a time, which is why the room
  needs no lock. A submission that runs for its full 2 seconds holds the
  others up for that long.
- **A submission is cancelled** after 200000 engine steps or 2 seconds
  (`rexxae_cancel`). A single long builtin call is not interrupted part way.
- **A script is at most 65536 bytes**; a frame at most 1 MiB.
- **Memory is not bounded per script** beyond what the step limit implies.
- **The stock room removes its courier file on SIGINT or SIGTERM.** Killed
  harder, it leaves the file; a controller is then told nothing is
  listening, and the next stock room replaces it.
- **`secure_channel.ae` is a third copy** of aeo's module (sae has the
  second). sae's note says they are to become one shared module.

Why its own wire and not sae's HTTP bus: a connection is a session without
any session id, each `SAY` can be sent as the script produces it, and one
thread taking the connections in turn keeps the application's state free of
locks. The key, the courier file and the frames are sae's.
