# Vaector from outside

While Vaector runs, other programs on the computer can send it Rexx: a person at
a shell, a script working several applications, or an LLM agent. The shapes
appear in its window as each request is served, and the Rexx in its Script and
Trace tabs. How the connection works, and all that `rexx` does, is in
[examples/remote](../remote/README.md); this is what there is to know of Vaector.

## Start

```sh
make remote
export VAECTOR_KEY=$(openssl rand -hex 16)
./build/vaector/vaector --port:vaector shapes.txt
```

Vaector says where it listens, on stdout and on its status line (port 13728,
which is what the name `vaector` comes to). Without a key the window still
opens, but does not listen. `--headless` serves with no window, until it is
stopped.

Everything below is typed in a second terminal with the same `VAECTOR_KEY`.

## Send it Rexx

```sh
./build/rexx send examples/vaector/scripts/row.rexx       # a script
./build/rexx send command 'add circle 320 200 30'         # one command: prints RESULT
./build/rexx send command 'outline Ann\n Bob\n  Cy\n Di'   # a tree, laid out
./build/rexx send command help                            # every command there is
./build/rexx send repl                                    # type Rexx at a prompt
```

What a script can do is in [README.md](README.md#rexx-in-the-drawing).

**Undo.** A script sent whole (`run` or `load`) is one step for whoever is at
the window. A line (`do`) is a step for each of its commands, and a `command` is
one. A script may undo what was before it until it changes something, so one of
just `'undo'` takes back the last. What a script did before it failed stays, and
is one step too.

**Limits.** A script is stopped after 2 seconds or 200000 steps. It has no
files, processes or network. `save` writes the file that is open.

## Let an agent use it

An LLM agent works Vaector as anyone at a shell does: it sends a script and
reads what the script says. One script, with loops and routines, does what
would otherwise be a tool call for every shape. Three commands are there for it:

- **`help`**: `RESULT` is how to draw here, so the agent learns Vaector from
  Vaector.
- **`picture [page|numbers|selection] [WIDTH]`**: `RESULT` is a PNG in base64,
  so it can see what it did. It comes back over the connection, and no file is
  written.

- **`outline LINES`**: a box a line, joined as the lines are indented and laid
  out, so that an org chart is one command and nobody works out positions.

An agent with a shell needs nothing else:

```sh
./build/rexx send run - <<'REXX'
ADDRESS VAECTOR
'add rect 40 80 120 40'
'set' RESULT 'text Hello'
SAY RC ERRORTEXT
REXX
./build/rexx send command 'picture numbers 800' | base64 -d > look.png
./build/rexx send command undo                  # takes back the whole script
```

One without has the same through [`rexx mcp`](../remote/README.md#rexx-mcp).
Tell its MCP client:

```json
{"mcpServers": {"vaector": {
  "command": "/path/to/build/rexx",
  "args": ["mcp", "--port:vaector"],
  "env": {"VAECTOR_KEY": "the key Vaector was started with"}}}}
```

**What an agent can touch** is the drawing. The one command that reaches a file
is `save`, and through `rexx mcp` Vaector refuses it unless that is started with
`--allow-save`. That keeps an agent from saving unasked. It is no wall against a
program that holds the key, which can use `rexx send`.

## From a script that works several applications

```rexx
ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
ADDRESS VAECTOR 'add square 50 50 40'      /* one command, run there */
SAY RC RESULT                              /* its answer, here */
DO s OVER ASK('vaector', 'SHAPES()')       /* a value from there, its type kept */
  SAY s.id s.kind
END
```

```sh
./build/rexx examples/remote/scripts/shapes.rexx
```

[scripts/tosheet.rexx](../remote/scripts/tosheet.rexx) reads the drawing and
writes it into [Spraedsheet](../remote/SPRAEDSHEET.md).
