# Remote: Rexx from one process to another

An application that embeds RexxAE can take Rexx from other processes: it
listens at a port on this computer, and whoever holds its key sends it scripts,
lines and commands, as ARexx scripts once did by a port's name. This folder has
both ends: the application's, and `rexx`, the one program that is every way in.

| You want to | Use | Rexx runs |
|---|---|---|
| Send an application a script, a line or a command | [`rexx send`](#rexx-send) | there |
| Let an LLM agent without a shell do that | [`rexx mcp`](#rexx-mcp) | there |
| Write a script that works several applications | [`rexx SCRIPT`](#rexx-script) | here, sending each a request at a time |

Two applications are reached this way, each with a page of its own:

- **[Vaector](../vaector/OUTSIDE.md)**, the diagramming example, which serves
  what this page describes. Start there to try it.
- **[Spraedsheet](SPRAEDSHEET.md)**, a sibling on another project's connection.

`make remote` builds `rexx` and Vaector. The examples below are Vaector's.

## `rexx send`

```sh
./build/rexx send --port:vaector script.rexx               # a script, run there
./build/rexx send --port:vaector do 'x = 6 * 7' do 'SAY x' # lines that share variables
```

`rexx send [--port:PORT] [--auth:REF]` takes a script alone, or any number of
these in turn, over one connection. `--port:` is `vaector` when not given.

| Operation | What it does |
|---|---|
| `run FILE` | A script on its own: no variables in, none kept |
| `load FILE` | A script into the session: its variables stay |
| `do LINE` | A line into the session |
| `value EXPR` | An expression, worked out with the session's variables, as JSON |
| `command TEXT` | One command and no Rexx: `RESULT` on stdout, or `ERRORTEXT` on stderr, with `RC` as the exit code |
| `reset` | The session's variables forgotten |
| `wait MS` | Stay connected, idle |
| `repl` | A prompt, for the rest of the session |

FILE may be `-` for stdin. A session lasts as long as its connection.

At the prompt each line is run in the session, and a line that fails is
reported and forgotten. `= EXPR` says a value, `:begin` ... `:run` sends several
lines as one script, `:value`, `:command`, `:load FILE` and `:reset` are the
operations above, and `:help` and `:quit` are what they say.

## `rexx mcp`

`rexx mcp [--port:PORT] [--auth:REF] [--allow-save]` is a Model Context Protocol
server on stdin and stdout, for an agent that has no shell. It is a front to
`rexx send`, and knows nothing of the application but its port's name:

| Tool | What it sends |
|---|---|
| `help` | The command `help`, for its `RESULT`: how to use the application |
| `run` | A script; and, if asked, the command `picture` afterwards |
| `picture` | The command `picture`, for its `RESULT`: a PNG in base64 |

An application is fit for an agent, by either way in, when it answers those two
commands and makes a script sent whole one step for undo. `rexx mcp` asks it to
refuse to save, unless started with `--allow-save`.

The application may be started after it, or stopped and started again; a request
in between says it is not there. It serves protocol versions 2024-11-05 to
2025-11-25, which open with `initialize`, and 2026-07-28, which does not.

## `rexx SCRIPT`

`rexx` also runs Rexx itself, on the RexxAE inside it. Such a script says which
applications it wants and gives each a name:

```rexx
ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
ADDRESS VAECTOR 'count'
SAY RC RESULT
```

```sh
./build/rexx SCRIPT              # a script (- for stdin)
./build/rexx do LINE run FILE    # lines and scripts, as many as wanted, one session
./build/rexx repl                # a prompt; may follow do and run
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

`rexx repl` and `rexx send repl` are opposite ways round. In the first the
variables are here and each `ADDRESS` command is a request, so one prompt can
work several applications. In the second every line, and its variables, are the
application's.

RexxAE only records a name's target and `AUTH`; what they mean is the host's to
decide (`rexxae_environment_target`, `rexxae_environment_auth`), here `rexx`'s. A
key reference means the connection on this page, kept open as long as `rexx`
runs; `AUTH "courier:<application>"` means [sae's](SPRAEDSHEET.md).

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
| [sheetbus.ae](sheetbus.ae), [courier.ae](courier.ae) | sae's control bus, and the file its key is in ([SPRAEDSHEET.md](SPRAEDSHEET.md)). |
