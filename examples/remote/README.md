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
# Lines. One connection is one session: variables carry from line to line.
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

## The files

| File | What it is |
|---|---|
| [stockroom.ae](stockroom.ae) | Process 2: listens, checks the token, reads requests, owns the room. |
| [session.ae](session.ae) | Runs submitted Rexx on RexxAE: the step loop, the mounted functions, the limits. |
| [stock.ae](stock.ae) | The application's state and its three commands. Knows nothing of Rexx or sockets. |
| [wire.ae](wire.ae) | Reading and writing lines and counted blocks, shared by both ends. |
| [send.ae](send.ae) | Process 1: the controller. It does not link RexxAE. |
| [scripts/](scripts/) | Two Rexx scripts to send. |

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

- **One controller at a time.** The application serves a connection to its
  end before accepting the next, which is why the room needs no lock. A
  second controller waits. An idle connection is dropped after 30 seconds.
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
`SAY` can be sent as the script produces it, and a single-threaded accept
loop keeps the application's state free of locks. An HTTP server here runs
handlers on several threads, which would need a lock around the room.
