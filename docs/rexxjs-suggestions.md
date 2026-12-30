# Suggestions for RexxJS

RexxJS and RexxAE track each other's language and functions as far as that
is possible ([rexxjs-tracking.md](rexxjs-tracking.md)). This page collects
behaviour in RexxJS that looks like a bug against classic (ANSI) Rexx, and
what RexxJS could take from RexxAE, each with a test program and where in
RexxJS's source (`core/src/`, at the commit in the Makefile's `REXXJS_GREEN`)
the change would go. Nothing here has been pushed to RexxJS; each item waits
for a decision on how it lands. Where an item is pinned by a test, its name in
`tests/known_differences.json` is given: when RexxJS changes, that entry fails
and the case moves into strict parity.

Each program runs under `python3 tools/probe.py build/librexxae.so ../RexxJS '<program>'`
(newlines as `\n`), which prints both engines' answers.

## Suspected RexxJS bugs

### 1. `**` binds more loosely than `*` and `/`

```rexx
LET a = 2 * 3 ** 2
SAY a          /* classic Rexx and RexxAE: 18; RexxJS: 36 */
```

Classic Rexx evaluates prefix operators, then `**`, then `* / % //`, then
`+ -`. RexxJS's multiplicative loop in `parser.js` (around line 2792) takes
`**` at the same level as `*` and `/`. Give `**` its own, tighter level.
`2 ** 3 ** 2` is already 64 in both (left to right). Pinned:
`power_binds_tighter_than_multiply`.

### 2. `SAY` does not evaluate operators

```rexx
LET n = 5
SAY n * 2      /* classic: 10; RexxJS: 5 * 2 */
```

`SAY` (`parser.js`, the `^SAY\s+(.*)` match near line 1285) evaluates function
calls and concatenation but leaves arithmetic and comparisons as text. SAY's
operand is an ordinary expression in classic Rexx.

### 3. Comparisons and `& | &&` in an assignment are left as text

```rexx
LET r = 'abc' \= 'abd'   /* classic: 1; RexxJS: abc' \= 'abd */
LET s = 1 & 0            /* classic: 0; RexxJS: 1 & 0 */
LET t = 'b' >> 'a'       /* classic: 1; RexxJS: b' >> 'a */
```

The same operators work after `IF`. The assignment path (`parser.js`, the
`name = expression` match near line 1348, and
`interpreter-expression-value-resolution.js`) does not reach the comparison
and logical operators when an operand is a quoted string, nor `&`, `|`, `&&`,
`>>`, `<<`, `\<`, `\>` at all. In `IF`, `\` as a prefix (`IF \ (1 = 2)`) is
reported as an unknown comparison operator, and `&&` is read as and, where
classic Rexx has exclusive or.

### 4. `DO i = a TO b FOR n`, `... WHILE` and `... UNTIL`

```rexx
DO i = 1 TO 10 FOR 2; SAY i; END      /* classic: 1 2; RexxJS: 1 .. 10 */
DO i = 1 TO 5 WHILE i < 3; SAY i; END /* classic: 1 2; RexxJS: 1 .. 5 */
DO i = 1 TO 5 UNTIL i = 2; SAY i; END /* classic: 1 2; RexxJS: 1 0 */
```

`parser.js` (the controlled-loop matches near lines 1918 and 1939) takes
everything after `TO` (or `BY`) as one expression, so `FOR` and `WHILE` are
lost and `UNTIL i = 2` becomes part of the bound. Classic Rexx allows `TO`,
`BY` and `FOR` in any order, each once, then one `WHILE` or `UNTIL`. RexxAE's
`do_statement` in `src/program.ae` is a model. Pinned: `do_for_count`,
`do_range_while`, `do_range_until`.

### 5. `SIGNAL label` runs on into the clauses it skipped

```rexx
SIGNAL done
SAY 'skipped'
done:
SAY 'here'      /* classic: here; RexxJS: here, then skipped */
```

`SIGNAL` (`interpreter.js` near line 1291, `interpreter-error-handling.js`
near line 165) runs the label's clauses and returns to the clause after the
`SIGNAL`; classic `SIGNAL` transfers control and does not come back.

### 6. `PULL` keeps the case, and takes one variable only

```rexx
PUSH 'b'
PULL x
SAY x           /* classic and RexxAE: B; RexxJS: b */
```

Classic `PULL template` is `PARSE UPPER PULL template`.
`interpreter-variable-stack.js` `executePull` (line 356) assigns the line to
one variable as it is; `parser.js` (`^PULL\s+(\w+)`, line 619) takes one
name. Uppercase, and parse a template as PARSE does. Pinned: `pull_uppercases`.

### 7. `PARSE VALUE 'a b c' WITH x y` splits the literal wrongly

```rexx
PARSE VALUE 'a b c' WITH x y
SAY x '|' y     /* classic and RexxAE: a | b c; RexxJS: b | c' */
```

The match in `parser.js` (`^PARSE\s+VALUE\s+(.+?)\s+...`, line 565) is not
aware of quotes and splits inside the string. Positional templates
(`PARSE VAR s 1 a 3 b`) and variable patterns (`(d)`) also give empty fields
in RexxJS; RexxAE does not have them yet either (see the tracking table).

### 8. `DATATYPE`: classic option letters, and JavaScript number syntax

```rexx
LET a = DATATYPE('12', 'W')   /* classic and RexxAE: 1; RexxJS: false */
LET b = DATATYPE('0x1F')      /* classic and RexxAE: CHAR; RexxJS: NUM */
```

`validation-functions.js` `DATATYPE` (line 469) compares the option with its
own type names (`NUM`, `CHAR`, ...) and so answers false for every classic
letter (A B L M N S U W X); `getDataType` (line 27) uses `isFinite`, which
accepts `0x1F`, `0b11` and `0o7`. RexxAE keeps RexxJS's type-name form and
adds the letters (answered 1 or 0); `classic_number_` and `datatype_` in
`src/library.ae` are a model. Pinned: `datatype_classic_option`,
`datatype_hex_text`.

### 9. `SYMBOL('12')` is `BAD`

```rexx
LET a = SYMBOL('12')    /* classic and RexxAE: LIT; RexxJS: BAD */
```

`interpreter-builtin-functions.js` `SYMBOL` (line 1110) accepts only names
starting with a letter or underscore. Classic Rexx answers `LIT` for a
constant symbol (one starting with a digit or a point), and allows `!` and
`?` in symbols. Pinned: `symbol_constant`.

### 10. The positional argument converter loses arguments

```rexx
LET a = JSON_PARSE('[3,1,2,4]')
LET r = ARRAY_SLICE(a, 1, 3)      /* RexxAE: [1,2]; RexxJS: [3,1,2,4] */
LET i = ARRAY_INDEXOF(a, 1)       /* RexxAE: 1; RexxJS: -1 */
LET u = ARRAY_UNSHIFT(a, 0)       /* RexxJS: [[3,1,2,4],0,3,1,2,4] */
```

`parameter-converter.js` (the cases near lines 455 to 500) reads
`params.start || 0` and `params.item || ... || null` after the positional
arguments have been named, and the names do not match, so the bounds and the
item are lost; for `ARRAY_PUSH` and `ARRAY_UNSHIFT` the array is added again
as an item. The named forms (`start=`, `end=`, `item=`) work. Pinned:
`array_slice_positional`, `array_includes_positional`.

### 11. `EXIT UNLESS`'s message is not evaluated

```rexx
x = 5
EXIT UNLESS x > 9, 'x is' x     /* RexxAE: x is 5; RexxJS: 'x is' x */
```

`interpreter-exit-unless.js` evaluates the message only when it contains
`||`, and otherwise prints its source text. Evaluate it as an expression.
Pinned: `exit_unless_message_expression`.

### 12. Smaller ones

- `SAY '0A'X` prints `0AX`: the hexadecimal string of classic Rexx is taken
  for a string and an unset variable `X`. Neither engine has such strings;
  RexxAE says so (`'0A'X is a hexadecimal string, which is not supported`),
  and where a variable `X` is set joins it, as RexxJS does.
- Nested comments: `SAY 'a' /* x /* y */ z */ 'b'` gives `a Z */ b`; classic
  comments nest.
- A comma at the end of a line continues the clause in classic Rexx;
  RexxJS prints the two lines separately (`SAY 'a',` then `'b'`).
- `NUMERIC DIGITS 5` is accepted and ignored (`2 / 3` stays
  `0.6666666666666666`). Either implement it (TODO.md proposes decimal
  arithmetic as a later opt-in in both engines) or reject it, so a script that
  depends on it fails visibly.
- `ARRAY_POP` and `ARRAY_SHIFT` of an empty array give JavaScript's
  `undefined`, which prints as `undefined`; RexxAE gives the empty string.
- `AND('1', 1)` is false: text counts as true only when it reads `true`.
  Rexx programs write truth as `1`; consider counting `'1'` as true.
- `push = 3` (an instruction keyword followed by `=`) runs the instruction
  instead of assigning; classic Rexx assigns.
- `BASE64_ENCODE` throws on a character above U+00FF (node's `btoa`);
  encoding the UTF-8 bytes, as RexxAE does, would accept any text.

### 13. The pipe `|>` outside LET

```rexx
IF 'ab' |> LENGTH = 2 THEN SAY 'yes'   /* RexxAE: yes; RexxJS: nothing (false) */
CALL work 'ab' |> UPPER                /* RexxAE: one argument, AB; RexxJS: three, ab |> UPPER */
```

`parseCondition` in `parser.js` (around line 2062) splits a condition at its
first comparison operator by regular expression, and its character class
takes the `>` of `|>`, so the pipe is cut in two (parenthesized or not);
skip `|>` there as `splitTopLevelLogical` already does. Blank-separated CALL
arguments do not count `|>` as an operator, so the pipe and its function name
become arguments. And `mergePipeContinuationLines` joins a `|>` line to the
text of the line before it before comments are read: a comment line between
two pipe lines ends the chain (the `|>` line after it is dropped), and a
trailing `--` comment on the line before swallows the pipe. RexxAE reads
comments as blanks there. Pinned: `pipe_in_if_condition`,
`pipe_call_blank_arguments`, `pipe_comment_line`, `pipe_trailing_comment`
(and `pipe_in_say`, item 2).

### 14. A parenthesis after another term, outside an assignment

```rexx
a = 6
LET r = a (a + 4)
SAY r                  /* both: 6 10 */
SAY a (a + 4)          /* classic and RexxAE: 6 10; RexxJS: 6 (a + 4) */
IF a (1) = '6 1' THEN SAY 'yes'       /* RexxAE: yes; RexxJS: nothing */
LET r = (1 + 2)(3 + 4)
SAY r                  /* classic and RexxAE: 37; RexxJS: (1 + 2)(3 + 4) */
```

Two terms with a blank between them are joined with one, and a
parenthesized expression is a term. RexxJS joins them in an assignment, but
`SAY` prints the parenthesis as text and a condition sends `A(1)` to the
default ADDRESS environment. It is
part of item 2 (`SAY` does not evaluate operators), and worth its own test:
`'move' id (x + 10)` is how a command is most often built. Give `SAY` and
conditions the expression parser assignments use, and let two parentheses
abut as a string and one do (`'a'(1+2)` is `a3`).

RexxAE took any name before a parenthesis for a function until 2026-12-28.
Now, after a blank, only a builtin or a label of the program is called
(`LENGTH ('abc')` is 3 in both), and anything else is joined. Pinned:
`join_parenthesis_in_say`, `join_parenthesis_in_condition`,
`join_parentheses_abutted`; the assignments are parity
(`tests/join_cases.json`).

### 15. A comma that ends a line

```rexx
SAY 'a',
    'b'                /* classic and RexxAE: a b; RexxJS: 'a', then b */
x = 'one' || ,
    'two'              /* classic and RexxAE: onetwo */
SAY MAX(1,
        2)             /* RexxAE: 2; RexxJS: 0 */
```

In classic Rexx a comma at the end of a line, but for blanks and comments, is
how a clause carries on to the next: the comma and the line end are a blank.
RexxJS runs the two lines apart and reports nothing, so a script written the
classic way does something else.

RexxAE does this since 2026-12-29, with one departure. Classic Rexx makes the
comma a blank between arguments too, so that `MAX(1,` carried on is `MAX(1 2)`
and a list needs `,,`. There RexxAE keeps it a comma, as those used to other
languages mean it, and takes `,,` as well; the same goes for the members of
`[...]` and `{...}`. A comma with an empty line or nothing after it is an error.
Pinned: `comma_carries_say`, `comma_carries_expression`,
`comma_ends_argument_line`.

## What RexxJS could take from RexxAE

- **Internal routines as functions** (classic Rexx, TRL 4.3): `f(x)` in an
  expression runs label `f` and takes its RETURN value, searching internal
  labels, then builtins, then external functions; a pipe's right side
  (`x |> f`) is the same call. RexxJS sends such a clause to the default
  ADDRESS environment. In `interpreter-expression-value-resolution.js`, a
  FUNCTION_CALL (and PIPE_OP's RPC branch) could look the name up among the
  program's labels before the builtins, and run it as `CALL` does, taking
  RETURN's value instead of setting RESULT. Pinned:
  `internal_function_call`, `pipe_to_internal_routine`.
- **ARRAY_FILTER and ARRAY_MAP taking a routine name** beside RexxJS's
  JavaScript arrow text: `SHAPES() |> ARRAY_FILTER(NEAR_RED) |>
  ARRAY_MAP(SCARLET)`, with `NEAR_RED:` and `SCARLET:` labels in the script
  (a builtin's or host function's name works too). RexxAE cannot run
  JavaScript and refuses arrow text; if `interpreter-array-functions.js`
  treated an argument that is a bare name (`/^[A-Za-z_][\w.!?]*$/`) as a
  routine or function to call with each item, keeping items it answers 1
  for, one script would run on both. Pinned: `array_filter_routine_name`,
  `array_map_routine_name`, `array_map_builtin_name`.
- `X2D` and `D2X` (classic, TRL 4.4), RexxAE extensions now (`kind`
  `rexxae_extension`): to add to RexxJS with the same length-argument
  two's complement, if it wants them.

- `PARSE UPPER`, `PARSE LOWER` and `PARSE PULL` (classic): RexxJS sends these
  clauses to the default ADDRESS environment. Pinned: `parse_pull`,
  `parse_upper_var`.
- `DATATYPE`'s classic option letters, and `DO ... FOR / WHILE / UNTIL` (above).
- `TRACE` with the `?` and `!` prefixes (RexxJS sends `TRACE ?R` to the
  default environment).
- The RexxAE extensions `LOG_TRACE` .. `LOG_FATAL`, `CRON_VALID` and
  `CRON_NEXT` (docs/cron-and-logging.md), if RexxJS wants the same static
  logging and cron (already recorded as `rexxae_extension` differences).
- The RexxAE extension `PORT_FOR(name)` (README.md), the port-calculator
  formula, if RexxJS wants it beside an app-name ADDRESS target (already
  recorded as a `rexxae_extension` difference).
- Classic builtins neither engine has yet, to add to both together: the
  tracking table's "Classic Rexx builtin functions" lists them (`LASTPOS`,
  `CHANGESTR`, `COUNTSTR`, `INSERT`, `OVERLAY`, `DELSTR`, `WORDINDEX`,
  `WORDLENGTH`, `JUSTIFY`, `COMPARE`, `XRANGE`, `FORMAT`, `TRUNC`, `SIGN`,
  `QUEUED`, `DIGITS`, ...). `QUEUED()` would be `STACK_SIZE()` under its
  classic name.
- `ADDRESS "target" AS name` with a target that is not an http(s) URL,
  such as an application's name: RexxJS sends the clause to the default
  environment. RexxAE records any quoted target and its host decides what it
  means; RexxAE's examples/remote takes an application's name and finds the
  application through its courier file (a port chosen at launch and a key
  in a file only this user can read, as sae's control bus does), so the
  script holds no secret and no port. RexxJS could do the same, and its
  remote ADDRESS would then reach sae's sealed control bus directly, which
  today needs `sae-bus` and spraedsheet's `spreadsheet-address.js`.
- A whole power of ten depends on the node that runs RexxJS: `10 ** -5`
  is `0.000009999999999999999` on node 22 (Linux x86_64), which is one
  place out for 69 of `10 ** -307` to `10 ** 308`; node 26.14 on CachyOS is
  out only at `10 ** 23` and `10 ** 210`; node 26.15 on macOS is exact.
  RexxAE gives the double nearest the power on every platform, as the
  literal `1e-5` is read. RexxJS could do the same with `Number('1e' + n)`
  when the base is 10 and the exponent whole. Not pinned as a known
  difference, since RexxJS's side is not one answer; RexxAE's is specified
  in tests/test_functions.ae.
