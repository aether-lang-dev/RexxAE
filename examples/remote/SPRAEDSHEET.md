# Spraedsheet, from `rexx`

[Spraedsheet](https://github.com/aether-lang-dev/spraedsheet) is a compatible
sibling, not a RexxAE example: a sae application whose interpreter is
RexxJS. `rexx` reaches it at the port its control bus's name stands for
(`spreadsheet`: 14919; sae listens there since 2026-12-21) over sae's sealed
control bus
([sheetbus.ae](sheetbus.ae), the steps of sae's `sae-bus`; nothing else needs
to be installed), so one RexxAE script can read Vaector and write into
Spraedsheet.

```rexx
ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET
ADDRESS SHEET 'SETCELL("A1", "4")'
SAY ASK('sheet', 'GETCELL("A1")') * 10
```

```sh
./build/rexx SCRIPT                     # a script run here, naming what it reaches
./build/rexx at Spraedsheet FILE        # a script sent whole, and run there
```

A `rexx repl` can work both, keeping its variables here:

```
rexx> ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
rexx> ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET
rexx> ADDRESS VAECTOR 'count'
rexx> n = RESULT
rexx> ADDRESS SHEET 'SETCELL("A1", "' || n || '")'
rexx> = ASK('sheet', 'GETCELL("A1")') * 10
40
```

What `rexx` is, and `ASK` and `RUN_AT`, are in [README.md](README.md).

## Its key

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

## The samples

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

## How it differs from Vaector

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
