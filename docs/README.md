# RexxAE documentation

Start with the [project README](../README.md) for building, embedding,
supported toolchains and validation status.

## Using RexxAE

- [Console REPL](repl.md): submissions, persistent variables and cancellation.
- [Calculator](calculator.md): relative Rexx imports, separate permissions,
  local HTTP, TLS and deployment.
- [Routines](routines.md): CALL, arguments, PROCEDURE and EXPOSE.
- [SELECT](select.md): branches and reference parser restrictions.
- [PARSE and compound values](parse-and-compounds.md): templates and data paths.
- [Cron and static logging](cron-and-logging.md): the RexxAE extensions
  CRON_VALID/CRON_NEXT (UTC, host clock) and LOG_TRACE .. LOG_FATAL
  (REXXAE_LOG events); [provenance](provenance-toit.md) of the cron port.
- [Function policy](function-policy.md) and generated
  [inventory](function-inventory.md): available profiles and remaining functions.

## Embedding and compatibility

- [Design](design.md): execution, ownership and both binary-library consumers.
- [Containment](containment.md): authority boundaries, escape probes and limits.
- [Worker process](worker.md): a script in a sandboxed child process over
  Aether's std.guest; exported labels, deadlines and cancellation.
- [Compatibility baseline](compatibility-baseline.md) and
  [current gaps](reference-update.md): references and supported behavior.
- [RexxJS tracking](rexxjs-tracking.md) (generated): every function and
  language feature of the two engines, probed on both; and
  [suggestions for RexxJS](rexxjs-suggestions.md).
- [Aether integration status](aether-issues.md) and
  [stdlib requests](aether-stdlib-wishes.md): open dependencies and regressions.

[Dated investigations](archive/README.md) retain superseded findings and plans.
