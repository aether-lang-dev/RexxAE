# Remote: Rexx sent from one process to another

An Aether application runs in one process. A controller in another process
connects to it over TCP on the loopback address and sends it Rexx: single
lines, or whole scripts. The application runs them on RexxAE and sends the
output back. No script is passed through a file or a folder; it travels on
the connection.

```
 process 1                         process 2
 send (controller)  -- 127.0.0.1 --> stockroom (application)
   Rexx text  ------------------->     RexxAE engine, embedded
   SAY lines, exit code  <--------     the stock room's state
```

The application is a stock room: items and how many of each. A script
changes it with `ADDRESS STOCK` commands and reads it with two functions the
application mounts.

## Run it

```sh
make remote
export STOCKROOM_TOKEN=$(head -c 24 /dev/urandom | base64)
STOCKROOM_PORT=4700 ./build/remote/stockroom
```

In a second terminal, with the same `STOCKROOM_TOKEN` and
`STOCKROOM_PORT=4700`:

```sh
# Lines. One connection is one session: variables carry from line to line,
# for as long as the controller stays connected.
./build/remote/send do 'x = 6 * 7' do "SAY 'x is' x"

# A whole script, read by the controller from stdin and sent over the wire.
./build/remote/send run - < examples/remote/scripts/restock.rexx

# A script whose EXIT code becomes the controller's exit code.
./build/remote/send run examples/remote/scripts/pick.rexx; echo "exit $?"

# A whole script loaded into the session, then a line that uses its variables.
printf 'a = 1\nb = 2\n' | ./build/remote/send load - do 'SAY a + b'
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
both processes and checks the conversation
([tools/test_remote.sh](../../tools/test_remote.sh)).

## What a script can do

| In the script | What happens in the application |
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

## A controller that is itself a Rexx application: `drive`

`send` only passes text along. [drive.ae](drive.ae) is a controller that
embeds RexxAE: it runs Rexx itself, and that Rexx reaches a second
application in another process. It reaches two: the stock room above, and
[Spraedsheet](https://github.com/aether-lang-dev/spraedsheet), whose
embedded interpreter is RexxJS, not RexxAE. Spraedsheet first:

```
 process 1                              process 2
 drive: RexxAE runs the script   --->   Spraedsheet: RexxJS runs each request
   RC, RESULT, typed values      <---     cells, formulas, what a program said
```

The transport is sae's control bus, reached by running sae's `sae-bus`
program for each request. `sae-bus` finds the key Spraedsheet wrote for this
launch and seals the request, so `drive` handles no key. Spraedsheet must be
started with `--control-bus`.

```sh
export SAE_BUS=../sae/target/sae-bus

# One command there; RC and RESULT here.
./build/remote/drive do "ADDRESS SPREADSHEET 'SETCELL(\"A1\", \"100\")'" do 'SAY RC RESULT'

# A RexxAE script, run here, that sends commands and a whole program.
./build/remote/drive run examples/remote/scripts/ledger.rexx

# A whole RexxJS program from stdin, sent to Spraedsheet as it is.
./build/remote/drive sheet - < examples/remote/scripts/fill.rexx
```

| In a script run by `drive` | What happens |
|---|---|
| `ADDRESS SPREADSHEET 'GETCELL("B3")'` | Spraedsheet runs that one REXX expression. `RC` 0 and `RESULT`; `RC` 1 and `ERRORTEXT` when Spraedsheet refuses it; `RC` 2 when there is no app to ask. The script carries on either way. |
| `SHEET('GETCELL("B3")')` | The same request as a function. The answer keeps its type, so a number can go straight into an expression. A refusal is an error at that line. |
| `SHEET_RUN(program)` | A whole program, as text or as an array of lines, run in Spraedsheet in one request. Returns `{said: [...], result: ...}`: its `SAY` lines and its `RESULT`. |

`drive` reaches the stock room the same way, over the wire above, on one
connection that stays open for as long as `drive` runs:

| In a script run by `drive` | What happens |
|---|---|
| `ADDRESS STOCKROOM 'n = 3'` | The stock room runs that one line in this controller's session there. `RC` 0 and `RESULT` the last line it said; `RC` 1 and `ERRORTEXT` when the line fails; `RC` 2 when the stock room cannot be reached. |
| `STOCKROOM('STOCK(''bolt'')')` | An expression worked out there. The answer keeps its type. |
| `STOCKROOM_RUN(program)` | A whole program, run there on its own. Returns `{said: [...], exit: n}`. |

`drive stock FILE` sends a whole RexxAE program to the stock room as it
is, as `drive sheet FILE` sends a RexxJS one to Spraedsheet.

[scripts/stocktake.rexx](scripts/stocktake.rexx) uses both in one script,
so three processes take part: `drive` reads each quantity from the stock
room, writes it into Spraedsheet, has Spraedsheet total the column with a
formula, and compares that total with its own.

```
3 items written to the sheet
total worked out here: 180
total worked out by the sheet: 180
they agree
```

`drive do`, `run`, `stock` and `sheet` can be mixed in any order on one
command line; the `do` and `run` steps share one RexxAE session here, so a
long-running controller alternates between single commands and whole
scripts the same way.

### Where the two targets differ

The calls are shaped alike on purpose, and the differences that remain are
real ones between the two applications:

| | Stock room (RexxAE) | Spraedsheet (RexxJS) |
|---|---|---|
| What `ADDRESS` sends | A line: any statement | An expression: its value is the answer |
| `RESULT` after it | The last line the stock room said | The expression's value |
| Variables there, between requests | Kept, for this controller's connection | None: each request starts clean |
| A whole program's answer | What it said, and its `EXIT` code | What it said, and its `RESULT` |
| A program that fails part way | What it did to the room stays | Taken back whole |
| How a typed value comes back | The line `SAY JSON_STRINGIFY(expr)`, read as JSON | The bus's answer is JSON already |
| Transport | One TCP connection, kept open | A `sae-bus` process for each request |
| Who may connect | Whoever holds the token | Whoever can read this launch's key file |
| Time allowed | 2 seconds or 200000 steps | 10 seconds |

What the two interpreters share is what crosses: text in, and a JSON value
out. The dialects differ, so a line is written for the interpreter that
will run it. A double-quoted string with a backslash in it, for one, is
plain text to RexxJS and refused by RexxAE. A request runs in Spraedsheet and sees
Spraedsheet's names, not the controller's variables: put values into the
request text.

Spraedsheet treats one request as one step: a program that fails part way
is taken back whole, and a request still running at 10 seconds is answered
as failed.

`make remote-test` covers `drive` with the stock room.
`make remote-sheet-test` starts Spraedsheet without a window, and the stock
room beside it, and checks the rest ([tools/test_remote_sheet.sh](../../tools/test_remote_sheet.sh)).
It needs a built sae and a spraedsheet checkout beside this one, and exits
3, not 0, when they are missing. It has been run on macOS only.

## The files

| File | What it is |
|---|---|
| [stockroom.ae](stockroom.ae) | Process 2: listens, gives each connected controller its turn, owns the room. |
| [protocol.ae](protocol.ae) | One controller's conversation, without a socket: bytes in, reply lines out. |
| [session.ae](session.ae) | Runs submitted Rexx on RexxAE: the step loop, the mounted functions, the limits. |
| [stock.ae](stock.ae) | The application's state and its three commands. Knows nothing of Rexx or sockets. |
| [wire.ae](wire.ae) | Reading and writing lines and counted blocks, shared by both ends. |
| [client.ae](client.ae) | A controller's connection to the stock room, for any Aether program. |
| [send.ae](send.ae) | Process 1: the controller. It does not link RexxAE. |
| [drive.ae](drive.ae) | Process 1 as a Rexx application: runs RexxAE scripts that reach the stock room and Spraedsheet. |
| [sheetbus.ae](sheetbus.ae) | One request to a sae app's control bus, through `sae-bus`. |
| [scripts/](scripts/) | Rexx scripts: `restock` and `pick` for the stock room; `ledger` (RexxAE) and `fill`, `quotes` (RexxJS) for Spraedsheet; `stocktake` for both. |

## The wire

Text lines over one TCP connection. The controller sends:

| Request | Meaning |
|---|---|
| `AUTH token` | First line. Anything else, or the wrong token, ends the connection. |
| `DO line` | Run one line in the session. |
| `LOAD n` then `n` bytes | Run a whole script in the session; its variables stay. |
| `RUN n` then `n` bytes | Run a whole script on its own: no variables in, none kept. |
| `RESET` | Start the session again, empty. |
| `QUIT` | End the connection. |

The application answers each request with zero or more `SAY text` lines,
then one `OK exitcode` or `ERR line message`. A backslash or a line end
inside `text` or `message` is escaped (`\\`, `\n`, `\r`). Because the
requests are lines, `nc 127.0.0.1 4700` works as a controller for `AUTH`
and `DO`.

A session moves on only when a submission ends normally. After an `ERR` the
session's variables are as they were before that submission.

## Limits, and what this does not protect against

- **Several controllers, one at a time.** Up to 16 may stay connected,
  each with its own session, for as long as they like: there is no idle
  limit once the token has been given (a connection that has not given it
  within 5 seconds is dropped). One thread serves them in turn, a whole
  request at a time, which is why the room needs no lock. A submission that
  runs for its full 2 seconds holds the others up for that long.
- **A submission is cancelled** after 200000 engine steps or 2 seconds,
  whichever comes first (`rexxae_cancel`). A single long builtin call is not
  interrupted part way.
- **A script is at most 65536 bytes**, a line 4096.
- **The token is the only thing between a local process and the room.** The
  listener is bound to 127.0.0.1, so nothing off the machine reaches it, but
  any local process that knows the token can send scripts. The token is
  passed in the environment and sent in clear on the loopback connection.
  There is no TLS here; the calculator example shows RexxAE with TLS.
- **Scripts from any holder of the token run with the same authority.**
  There are no per-controller grants.
- **Memory is not bounded per script** beyond what the step limit implies.

Why TCP and not HTTP: a connection is a session without any session id, each
`SAY` can be sent as the script produces it, and one thread taking the
connections in turn keeps the application's state free of locks. An HTTP server here runs
handlers on several threads, which would need a lock around the room.
