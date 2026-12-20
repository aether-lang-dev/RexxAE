# Worker process

`worker/` runs a script in a **separate, sandboxed child process** for an
Aether host, so that a script, or a bug in the engine, is held by the
operating system as well as by the engine. It answers the review of
[aether#3503](https://github.com/aether-lang-dev/aether/issues/3503) by Adil
Alperen Çiftci: the worker locks itself down, and the host bounds every
exchange.

The protocol and both halves of it are Aether's: **`std.guest`** is the
host's side and **`std.guest.child`** the worker's, documented once in
Aether's `std/guest/README.md` (every message, both directions). Exported
labels (`READY` and `INVOKE`) let the host call the guest.

- `worker/worker.ae` builds `build/worker/rexxae-worker`, one binary with the
  engine compiled in, so the process sandbox needs to grant it nothing. It is
  the engine glue only: `std.guest.child` reads the mounts and the script,
  and `child.run` enters `sandbox.enforce` with no grants before the first
  `rexxae_step` (no platform paths). It mounts no `ADDRESS` environment:
  commands get RC 1. What its own sandbox refuses is reported to the host
  for the audit log.
- The host uses `std.guest`: `guest.launch(perms, prog, name, audit_log)`
  spawns with `sandbox.spawn_socket` and fails closed where the child cannot
  be contained (macOS, Windows; Linux without Landlock).
  `guest.launch_uncontained` is the explicit, by-name alternative for
  development.

In short, over `std.ipc` frames (at most 64 KiB): the host sends `MOUNT NAME
min max`, `PROBE`, `LOGLEVEL n` and `SCRIPT source`, then answers each
`CALL NAME [json args]` with `REPLY json`, `FAIL message` or `FILE` and a
descriptor (`{"granted":true,"text":...}`), and may send `CANCEL reason`; the
worker sends `SAY`, `LOG`, `CALL`, `AUDIT`, and ends with `DONE code` or
`ERROR message`.

`guest.log_level(&g, level)` sends `LOGLEVEL`; before `start` it holds from
the first step, later from the worker's next step (also while a `CALL`
waits for its answer). `guest.next` returns a `LOG` event with `code` the
level, `name` `TRACE`..`FATAL`, `text` the message and `tags` the JSON
object. The worker sends nothing for messages below the threshold.

**Exported labels.** A script names labels for the host to call once it has
ended with `EXPORT('label')` (the worker's own function; a host cannot mount a
function called `EXPORT`). A script that exported labels and ended with `EXIT
0` sends `READY ["label",...]` instead of `DONE` and serves: the host's
`guest.invoke(&g, "label", "[args]")` reaches the label through the engine's
`rexxae_call`, in the same context, so the label runs with the script's
variables as it left them and its arguments are the `INVOKE`'s, any number of
any JSON value. What it `RETURN`s (or `EXIT`s) goes back as `RETURN`; an error
in it is `RAISE` with RexxAE's message, and the worker serves on; `guest.end`
ends it with `DONE 0`; a `CANCEL` or deadline during an invocation ends it.
The names are fixed at `READY`. With a call of its own into the engine there
is no generated serving loop: nothing of the worker's is in the script's
namespace, and a failed label needs no recompile.

```rexx
seen = 0
LET ok = EXPORT('on_txn')         /* notify, then fetch: on_txn("123456")   */
LET ok = EXPORT('total')          /* a direct call: total(items, 0.2)        */
EXIT 0
ON_TXN:
  LET d = txn_details(ARG(1))     /* a mounted host function, mid-invocation */
  seen = seen + 1
  RETURN seen d.kind d.amount
TOTAL:
  RETURN ARG(1) * (1 + ARG(2))
```

**Deadlines.** `guest.next(&g)` waits at most `g.deadline_ms` (5 s by
default) for the worker's next frame. When that passes the host sends
`CANCEL`; the worker, which looks for one between steps of 1000
instructions (`child.poll`) and while it waits for a reply, calls
`rexxae_cancel`, so a script that loops forever or waits forever on the
host ends with `ERROR cancelled by host: deadline of N ms passed`. A worker
that does not answer within `g.grace_ms` (1 s) is hung up on and killed
(`KILLED`). A frame over the maximum, a malformed one or one that stalls part
way is refused the same way. Every spawn, GRANT, DENY, timeout, cancel and
kill goes to the one audit log, with what the worker reported.

`make worker-test` runs `tests/test_worker.ae`: a normal exchange, LOG
events at a threshold (off by default, changed while a call waits, a
malformed LOGLEVEL refused), a file granted and one denied, the lockdown
probes, a loop cancelled by the deadline, a script waiting on a reply
cancelled, a silent guest killed, an oversize frame refused, exported labels
served with the script's state (notify then fetch, ten typed arguments, a
host refusal as `RAISE`, `END`), `DONE` unchanged with no exports, `EXPORT` of
no label and inside an invocation refused, a loop in an export cancelled. `tests/test_call.ae` (`make spec`) holds
`rexxae_call` itself. `make worker-test` builds it with the release named
in the [README](../README.md#build-and-test) (`AE=` and `AETHER_HOME=` select another). On Linux the specs run contained; elsewhere
they check that `launch` refuses and run the rest uncontained.
