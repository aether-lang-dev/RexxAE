"""Exercise the native ABI and compare supported programs with RexxJS."""
import argparse
import ctypes
import json
import os
from pathlib import Path
import subprocess
import threading
import time
import unittest

parser = argparse.ArgumentParser()
parser.add_argument('library')
parser.add_argument('--oracle')
parser.add_argument('--list-programs', action='store_true', help='print the parity programs as JSON and exit (tools/tracking.py reads them)')
args = parser.parse_args()
lib = ctypes.CDLL(str(Path(args.library).resolve()))
P = ctypes.c_void_p
I = ctypes.c_int32
S = ctypes.c_char_p
for name, parameters, result in [
    ('create', [S], P), ('destroy', [P], None),
    ('step', [P, I], I), ('reply', [P, I, S, S], I),
    ('text', [P], S), ('address', [P], S), ('error', [P], S),
    ('line', [P], I), ('exit_code', [P], I),
    ('register_function', [P, S, I, I], I), ('function', [P], S),
    ('arguments_json', [P], S), ('reply_value', [P, S, S], I),
    ('get_variable_json', [P, S], S), ('set_variable_json', [P, S, S], I),
    ('argument_text', [P, I], S), ('argument_type', [P, I], I),
    ('cancel', [P, S], I),
    ('set_log_level', [P, I], I), ('log_level', [P], I), ('log_tags_json', [P], S),
    ('set_log_name', [P, S], I), ('log_name', [P], S),
    ('set_trace', [P, S], I),
    ('environment_target', [P, S], S), ('environment_auth', [P, S], S),
]:
    fn = getattr(lib, 'aether_rexxae_' + name)
    fn.argtypes, fn.restype = parameters, result
    globals()[name] = fn


def run(source, budget=2):
    config = source if isinstance(source, dict) else {'source': source}
    source = config['source']
    ctx = create(source.encode())
    assert ctx
    answer = {'output': [], 'commands': [], 'exit': 0}
    replies = iter(config.get('replies', []))
    if 'functions' in config:
        answer['calls'] = []
        for name, minimum, maximum in config['functions']:
            assert register_function(ctx, name.encode(), minimum, maximum) == 0
    try:
        for _ in range(10000):
            status = step(ctx, budget)
            if status == -1:
                raise RuntimeError(f'line {line(ctx)}: {error(ctx).decode()}')
            if status == 0:
                answer['exit'] = exit_code(ctx)
                return answer
            if status == 1:
                answer['output'].append(text(ctx).decode())
            if status == 2:
                answer['commands'].append([address(ctx).decode(), text(ctx).decode()])
                assert reply(ctx, 0, b'host-result', b'') == 0
            if status == 4:
                name = function(ctx).decode()
                arguments = json.loads(arguments_json(ctx))
                answer['calls'].append([name, arguments])
                result = next(replies)
                assert reply_value(ctx, json.dumps(result).encode(), b'') == 0
        raise AssertionError('engine did not finish')
    finally:
        destroy(ctx)


# Source and expected results are intentionally explicit; these also run
# unchanged against the actual JS interpreter when --oracle is supplied.
CASES = [
    ('empty', '', [], [], 0),
    ('say', "SAY 'hello'", ['hello'], [], 0),
    ('empty_literal', "SAY ''", [''], [], 0),
    ('double_quote', 'SAY "hello"', ['hello'], [], 0),
    ('single_doubled_quote', "SAY 'it''s Rexx'", ["it's Rexx"], [], 0),
    ('double_doubled_quote', 'SAY "say ""hi"""', ['say "hi"'], [], 0),
    ('quoted_comments', "SAY '-- /* // ;'", ['-- /* // ;'], [], 0),
    ('comments', "-- hi\n/* comment */\nSAY 'ok' -- tail\n", ['ok'], [], 0),
    ('clauses', "LET X = 4; SAY X; EXIT 0", ['4'], [], 0),
    ('crlf', 'LET X = 7\r\nSAY X\r\n', ['7'], [], 0),
    ('assignment', 'LET X = 4\nSAY X', ['4'], [], 0),
    ('bare_assignment', 'X = 4\nSAY X', ['4'], [], 0),
    ('arithmetic', 'LET X = 2 + 3 * 4\nSAY X', ['14'], [], 0),
    ('parentheses', 'LET X = (2 + 3) * 4\nSAY X', ['20'], [], 0),
    ('left_associative', 'LET X = 12 - 4 - 3\nSAY X', ['5'], [], 0),
    ('division', 'LET X = 7 / 2\nSAY X', ['3.5'], [], 0),
    ('negative', 'LET X = -5\nSAY X', ['-5'], [], 0),
    ('concat', "LET X = 'a' || 'b'\nSAY X", ['ab'], [], 0),
    ('bare_concat', "X = 'a' || 'b'\nSAY X", ['ab'], [], 0),
    ('blank_concat', "SAY 'a' 'b'", ['a b'], [], 0),
    ('mixed_concat', 'LET RC = 0\nSAY "(RC" RC || ")"', ['(RC 0)'], [], 0),
    ('unset', 'SAY UNSET RC RESULT', ['UNSET RC RESULT'], [], 0),
    ('case', "let name = 'Rexx'\nsay name NAME", ['Rexx NAME'], [], 0),
    ('unset_case', 'SAY unset', ['UNSET'], [], 0),
    ('address_as_registers', "ADDRESS \"http://127.0.0.1:9/api/x\" AUTH \"t0k\" AS APP\nSAY 'named'", ['named'], [], 0),
    ('command', "ADDRESS COUNTER\n'VALUE'\nSAY RC RESULT", ['0 host-result'], [['counter', 'VALUE']], 0),
    ('inline_command', "ADDRESS COUNTER 'VALUE'\nSAY RC RESULT", ['0 host-result'], [['counter', 'VALUE']], 0),
    ('address_variable', "LET cmd = 'cell.get A1'\nADDRESS REC cmd", [], [['rec', 'cell.get A1']], 0),
    ('address_variable_keeps_environment', "LET cmd = 'one'\nADDRESS REC cmd\n' two'",
     [], [['rec', 'one'], ['rec', ' two']], 0),
    ('address_variable_concat', "LET cmd = 'get'\nLET ref = 'B2'\nADDRESS REC cmd 'cell' || ref",
     [], [['rec', 'get cellB2']], 0),
    ('address_compound_variable', "LET command.text = 'cell.get A1'\nADDRESS REC command.text",
     [], [['rec', 'cell.get A1']], 0),
    ('address_variable_reply', "LET cmd = 'one'\nADDRESS REC cmd\nSAY RC RESULT",
     ['0 host-result'], [['rec', 'one']], 0),
    ('address_empty_variable', "LET cmd = ''\nADDRESS REC cmd", [], [['rec', '']], 0),
    ('default', "ADDRESS DEFAULT\n'hello'", ['hello'], [], 0),
    ('exit', "SAY 'before'\nEXIT 7\nSAY 'after'", ['before'], [], 7),
    ('number_variable_type', 'LET ZERO = 0\nLET X = MATH_PERCENTAGE(25, ZERO)\nSAY X', ['25'], [], 0),
    ('string_variable_type', "LET ZERO = '0'\nLET X = MATH_PERCENTAGE(25, ZERO)\nSAY X", ['0'], [], 0),
    ('function_result_type', 'LET X = MATH_POWER(2, ABS(0))\nSAY X', ['2'], [], 0),
    ('literal_operator', "SAY 'a' '+' 'b'", ['a + b'], [], 0),
    ('array', "LET a = [1, 'two', false]\nSAY LENGTH(a) ARRAY_GET(a, 2)", ['3 two'], [], 0),
    ('object', "LET o = {\"a\": 1, \"b\": true}\nSAY LENGTH(o) JSON_GET(o, 'a')", ['2 1'], [], 0),
    ('typed_bool', "LET a = true\nLET b = 'true'\nSAY TYPEOF(a) TYPEOF(b)", ['boolean string'], [], 0),
    ('null_json', "LET n = JSON_PARSE('null')\nSAY JSON_STRINGIFY(n)", ['{}'], [], 0),
    ('array_clone', "LET a = [1, 2]\nLET b = ARRAY_PUSH(a, 3)\nSAY LENGTH(a) JOIN(b, '-')", ['2 1-2-1,2-3'], [], 0),
    ('comparison', "LET a = '02' = 2\nLET b = '02' == 2\nSAY a b", ['1 0'], [], 0),
    ('if_else', "IF 2 > 1 THEN SAY 'yes'\nELSE SAY 'no'\nIF 0 THEN SAY 'bad'\nELSE SAY 'good'", ['yes', 'good'], [], 0),
    ('nested_if', "IF 1 THEN DO\nIF 0 THEN SAY 'bad'\nELSE SAY 'inner'\nSAY 'outer'\nEND\nELSE SAY 'bad'", ['inner', 'outer'], [], 0),
    ('ranges', "DO i = 1 TO 3\nSAY i\nEND\nDO j = 3 TO 1 BY -2\nSAY j\nEND", ['1', '2', '3', '3', '1'], [], 0),
    ('restore_loop_var', "LET i = 'old'\nDO i = 1 TO 2\nSAY i\nEND\nSAY i", ['1', '2', 'old'], [], 0),
    ('loop_variants', "LET n = 0\nDO 2\nn = n + 1\nEND\nDO WHILE n < 4\nn = n + 1\nEND\nDO UNTIL n = 5\nn = n + 1\nEND\nDO item OVER [n, 6]\nSAY item\nEND", ['5', '6'], [], 0),
    ('inner_loop', "DO i = 1 TO 3\nDO FOREVER\nIF i = 2 THEN LEAVE\nSAY i\nLEAVE\nEND\nIF i = 2 THEN ITERATE\nSAY 'after'\nEND", ['1', 'after', '3', 'after'], [], 0),
    ('quoted_exit', "'EXIT'", ['EXIT'], [], 0),
    # Numbers print as JavaScript prints a double: the shortest text that
    # reads back the same, plain from 1e-6 to below 1e21.
    ('number_text', "LET a = 1 / 3\nSAY a\nLET a = 2 ** 64\nSAY a\nLET a = 1e21 * 1\nSAY a\nLET a = 1 / 10000000\nSAY a\n"
                    "LET a = 1 / 1000000\nSAY a\nLET a = -2 / 3\nSAY a\nLET a = 0.1 * 3\nSAY a\nLET a = 123.456 * 1\nSAY a\n"
                    "LET a = 10 ** 300 * 10\nSAY a\nLET a = 1 / 3 / 10000000000\nSAY a\nLET a = 100 * 1\nSAY a\nLET a = 1.005 * 1000\nSAY a",
     ['0.3333333333333333', '18446744073709552000', '1e+21', '1e-7', '0.000001', '-0.6666666666666666', '0.30000000000000004',
      '123.456', '1e+301', '3.3333333333333335e-11', '100', '1004.9999999999999'], [], 0),
    ('symbol_of_a_set_variable', "x = 1\nLET a = SYMBOL('x')\nLET b = SYMBOL('y')\nSAY a b", ['VAR LIT'], [], 0),
    ('queue_fifo_push_lifo', "QUEUE 'A'\nQUEUE 'B'\nPUSH 'C'\nPULL x\nPULL y\nPULL z\nSAY x y z", ['C A B'], [], 0),
    ('pull_empty_queue', "PULL x\nSAY '[' || x || ']'", ['[]'], [], 0),
    ('stack_functions', "LET a = STACK_PUSH('one')\nLET b = STACK_QUEUE('two')\nLET p = STACK_PEEK()\nLET c = STACK_PULL()\n"
                        "LET d = STACK_PULL()\nLET e = STACK_PULL()\nSAY a b p c d '[' || e || ']'", ['1 2 one one two []'], [], 0),
    ('stack_size_and_clear', "PUSH 'X'\nQUEUE 'Y'\nLET n = STACK_SIZE()\nLET c = STACK_CLEAR()\nLET m = STACK_SIZE()\nSAY n c m", ['2 2 0'], [], 0),
    ('exit_unless_false', "x = 5\nEXIT 3 UNLESS x > 9, 'too small'\nSAY 'not reached'", ['too small'], [], 3),
    ('exit_unless_true', "x = 50\nEXIT 3 UNLESS x > 9, 'too small'\nSAY 'went on'", ['went on'], [], 0),
    ('trace_accepted', "TRACE R\nTRACE O\nTRACE OFF\nSAY 'traced'", ['traced'], [], 0),
    ('power_groups_left_to_right', "LET a = 2 ** 3 ** 2\nSAY a", ['64'], [], 0),
]

for name, source, output in json.loads(Path(__file__).with_name('routine_cases.json').read_text()):
    CASES.append(('routine_' + name, source, output, [], 0))

for name, source, output in json.loads(Path(__file__).with_name('select_cases.json').read_text()):
    CASES.append(('select_' + name, source, output, [], 0))

for name, source, output in json.loads(Path(__file__).with_name('parse_cases.json').read_text()):
    CASES.append(('parse_' + name, source, output, [], 0))

for name, source, output in json.loads(Path(__file__).with_name('pipe_cases.json').read_text()):
    CASES.append(('pipe_' + name, source, output, [], 0))

for row in json.loads(Path(__file__).with_name('reference_migration.json').read_text()):
    CASES.append(('migration_' + row['name'], row['source'], row['latest_output'], row.get('latest_commands', []), 0))

HOST_CASES = [
    ('parse_command_reply', dict(source="ADDRESS APP 'line'\nPARSE VAR RESULT first '-' rest\nSAY first rest", functions=[], replies=[])),
    ('compound_host_reply', dict(source="LET data.reply = TESTHOST()\nSAY data.reply.ok\nCALL TESTHOST data.reply", functions=[['TESTHOST', 0, 1]], replies=[{'ok': True}, None])),
    ('select_first_host_match', dict(source="SELECT\nWHEN TESTHOST(1) THEN SAY 'bad'\nWHEN TESTHOST(2) THEN CALL TESTHOST 3\nWHEN TESTHOST(4) THEN SAY 'bad'\nOTHERWISE CALL TESTHOST 5\nEND\nSAY RESULT",
                                   functions=[['TESTHOST', 1, 1]], replies=[False, True, {'ok': True}])),
    ('select_condition_expression', dict(source="SELECT\nWHEN TESTHOST(1) < TESTHOST(2) THEN SAY 'match'\nOTHERWISE SAY 'bad'\nEND",
                                        functions=[['TESTHOST', 1, 1]], replies=[2, 3])),
    ('select_default_host', dict(source="SELECT\nWHEN TESTHOST(1) THEN SAY 'bad'\nOTHERWISE\nLET data = TESTHOST(2)\nSAY JSON_STRINGIFY(data)\nEND",
                               functions=[['TESTHOST', 1, 1]], replies=[False, {'data': [True, None]}])),
    ('select_routine_host', dict(source="CALL work\nSAY RESULT\nEXIT\nwork:\nSELECT\nWHEN TESTHOST(1) THEN CALL inner\nOTHERWISE RETURN 0\nEND\nLET answer = RESULT\nRETURN answer\ninner:\nCALL TESTHOST 2\nLET answer = RESULT\nRETURN answer",
                               functions=[['TESTHOST', 1, 1]], replies=[True, 7])),
    ('select_commands', dict(source="SELECT\nWHEN 1 THEN ADDRESS APP 'selected'\nOTHERWISE ADDRESS APP 'bad'\nEND\nSAY RC RESULT",
                           functions=[], replies=[])),
    ('routine_host_arguments', dict(source="CALL outer TESTHOST(1), TESTHOST(2)\nSAY RESULT\nEXIT\nouter:\nARG a,b\nCALL inner a + b\nLET answer = RESULT\nRETURN answer\ninner:\nARG n\nCALL TESTHOST n\nLET answer = RESULT\nRETURN answer",
                                    functions=[['TESTHOST', 1, 1]], replies=[2, 3, 10])),
    ('assigned_host_call', dict(source="LET x = CALL TESTHOST 0 'text'\nSAY JSON_STRINGIFY(x)",
                                functions=[['TESTHOST', 2, 2]], replies=[{'ok': True}])),
    ('recursive_host', dict(source="CALL down 3\nSAY RESULT\nEXIT\ndown:\nARG n\nIF n = 0 THEN RETURN 'done'\nCALL TESTHOST n\nCALL down n - 1\nRETURN 'done'",
                            functions=[['TESTHOST', 1, 1]], replies=[1, 2, 3])),
    ('routine_commands', dict(source="CALL work 2\nSAY RESULT\nEXIT\nwork:\nARG count\nDO i = 1 TO count\nADDRESS APP 'work'\nEND\nRETURN 7",
                              functions=[], replies=[])),
    ('host_nested', dict(source='LET n = ABS(TESTHOST(1)) + TESTHOST(2)\nSAY n',
                         functions=[['TESTHOST', 1, 1]], replies=[-3, 4])),
    ('host_typed', dict(source="LET a = [1, true]\nLET input = {\"key\": \"value\"}\nLET o = TESTHOST(a, input)\nSAY JSON_STRINGIFY(o)",
                        functions=[['TESTHOST', 2, 2]], replies=[{'ok': True, 'empty': None}])),
    ('host_lazy_if', dict(source='LET n = IF(1, 7, TESTHOST())\nSAY n',
                          functions=[['TESTHOST', 0, 0]], replies=[])),
    ('host_loop', dict(source='DO i = 1 TO 3\nLET n = TESTHOST(i)\nSAY n\nEND',
                       functions=[['TESTHOST', 1, 1]], replies=[10, 20, 30])),
    ('host_control', dict(source="LET a = [1, true]\nLET input = {\"ready\": true}\nLET config = TESTHOST(a, input)\nIF JSON_GET(config, 'continue') THEN DO\nDO i = 1 TO 2\nLET n = TESTHOST(i)\nSAY n\nEND\nEND",
                         functions=[['TESTHOST', 1, 2]], replies=[{'continue': True}, 10, 20])),
    ('pipe_host_bare', dict(source="LET r = 'ab' |> TESTHOST\nSAY r", functions=[['TESTHOST', 1, 3]], replies=['X'])),
    ('pipe_host_arguments', dict(source="LET r = 'ab' |> TESTHOST(1)\nSAY r", functions=[['TESTHOST', 1, 3]], replies=['X'])),
    ('pipe_host_placeholders', dict(source="LET r = 'ab' |> testhost(_, 'c', _)\nSAY r", functions=[['TESTHOST', 1, 3]], replies=['X'])),
    ('pipe_host_both_sides', dict(source="LET r = TESTHOST(0) |> TESTHOST(TESTHOST(1), _)\nSAY r",
                                  functions=[['TESTHOST', 1, 3]], replies=['a', 'b', 'c'])),
    ('pipe_host_then_builtin', dict(source="LET r = 'ab' |> TESTHOST |> UPPER\nSAY r", functions=[['TESTHOST', 1, 3]], replies=['x'])),
    ('python_host_harness', dict(source=Path(__file__).resolve().parents[1].joinpath('examples/host.rexx').read_text(),
                                functions=[['TESTHOST', 2, 2], ['TESTADD', 2, 2], ['TESTREPORT', 0, 0]],
                                replies=[{'continue': True, 'echo': [[1, True], {'message': 'hello'}]}, 3, 4, 5,
                                         {'calls': 5, 'ready': True, 'empty': None}])),
]


for name, expression, expected in json.loads(Path(__file__).with_name('function_cases.json').read_text()):
    CASES.append(('function_' + name, 'LET ANSWER = ' + expression + '\nSAY ANSWER', [expected], [], 0))


# Pipes both engines refuse: RexxJS's "Pipe operator |> expects a function on
# the right side, but got ...", RexxAE's "pipe operator |> expects a function
# on the right side", raised when the pipe is evaluated.
PIPE_ERRORS = [
    "LET r = 'abc' |> 5\nSAY r",
    "LET r = 'ab' |> LENGTH * 2\nSAY r",
    "LET r = -3 |> ABS + 1\nSAY r",
    "LET r = 'ab' |> LENGTH + 'cd' |> LENGTH\nSAY r",
]


def reference_revision(root):
    """The RexxJS commit compared against, and how it stands to the last green one."""
    try:
        head = subprocess.run(['git', '-C', root, 'rev-parse', 'HEAD'], capture_output=True, text=True, check=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return '(not a git checkout: commit unknown)'
    dirty = subprocess.run(['git', '-C', root, 'status', '--porcelain', '--untracked-files=no'],
                           capture_output=True, text=True).stdout.strip()
    note = head + (' with local changes' if dirty else '')
    green = os.environ.get('REXXJS_GREEN', '')
    if green and green != head:
        note += f' (last green: {green[:7]}; record the new commit in the Makefile when this passes)'
    return note


def parity_programs():
    programs = [(c[0], c[1]) for c in CASES] + HOST_CASES
    # A deterministic boundary matrix supplements the named golden cases.
    # Expected answers come from executing the reference engine, not from
    # reproducing the native implementation in the test.
    for fn in ['SUBSTR', 'SUBSTRING']:
        for start in [-3, 0, 1, 3, 9]:
            for length in [-3, 0, 1, 3, 9]:
                expression = f"{fn}('abcd', {start}, {length})"
                programs.append((expression, 'LET X = ' + expression + '\nSAY X'))
    for fn in ['POS', 'INDEX', 'INDEXOF']:
        for needle in ['', 'a', 'bc', 'z']:
            for start in [-2, 0, 1, 3, 9]:
                expression = f"{fn}('abcabc', '{needle}', {start})"
                programs.append((expression, 'LET X = ' + expression + '\nSAY X'))
    for fn in ['LEFT', 'RIGHT', 'CENTER', 'PAD_START', 'PAD_END']:
        for size in [-2, 0, 1, 3, 7]:
            for pad in [' ', 'xy']:
                expression = f"{fn}('abc', {size}, '{pad}')"
                programs.append((expression, 'LET X = ' + expression + '\nSAY X'))
    for fn in ['INT', 'MATH_FLOOR', 'MATH_CEIL', 'MATH_ROUND']:
        for value in [-3.5, -2.5, -1.1, -0.5, 0, 0.5, 1.1, 2.5, 3.5]:
            expression = f'{fn}({value})'
            programs.append((expression, 'LET X = ' + expression + '\nSAY X'))
    return programs


class EngineTests(unittest.TestCase):
    def test_borrowed_c_strings_include_empty_and_unicode_payloads(self):
        # Read raw addresses: c_char_p would copy and hide payload ABI mistakes.
        raw_text = ctypes.CFUNCTYPE(P, P)(('aether_rexxae_text', lib))
        ctx = create("SAY ''; SAY 'héllo'".encode())
        self.assertTrue(ctx)
        try:
            self.assertEqual(step(ctx, 100), 1)
            empty = raw_text(ctx)
            self.assertTrue(empty, 'empty output still has a C string address')
            self.assertEqual(ctypes.string_at(empty), b'')
            self.assertEqual(raw_text(ctx), empty, 'getter borrows stable storage')
            self.assertEqual(step(ctx, 100), 1)
            payload = raw_text(ctx)
            self.assertEqual(ctypes.string_at(payload), 'héllo'.encode())
            self.assertEqual(line(ctx), 1)
            self.assertEqual(raw_text(ctx), payload, 'inspection retains the payload')
            self.assertIsNone(get_variable_json(ctx, b'missing'))
            self.assertEqual(step(ctx, 100), 0)
        finally:
            destroy(ctx)

    def test_documented_parser_differences(self):
        differences = json.loads(Path(__file__).with_name('known_differences.json').read_text())
        for case in differences:
            with self.subTest(name=case['name']):
                native = run(case['source'])
                self.assertEqual(native['output'], case['native_output'])
                self.assertEqual(native['commands'], case.get('native_commands', []))
        if args.oracle:
            result = subprocess.run(
                ['node', str(Path(__file__).with_name('oracle.cjs')), args.oracle],
                input=json.dumps([c['source'] for c in differences]), text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            for case, reference in zip(differences, json.loads(result.stdout)):
                with self.subTest(reference=case['name']):
                    self.assertEqual(reference['output'], case['reference_output'])
                    self.assertEqual(reference['commands'], case.get('reference_commands', []))

    def test_programs(self):
        for name, source, output, commands, code in CASES:
            with self.subTest(name=name):
                self.assertEqual(run(source), dict(output=output, commands=commands, exit=code))

    def test_do_conditions_wait_on_the_host_once_each(self):
        # A WHILE or UNTIL that calls the host suspends the loop's step and
        # resumes it without stepping the counter twice or asking twice.
        for budget in [1, 2, 100]:
            with self.subTest(budget=budget):
                answer = run(dict(source="DO i = 1 TO 5 WHILE TESTHOST(i)\nSAY i\nEND\nSAY 'after' i",
                                  functions=[['TESTHOST', 1, 1]], replies=[True, True, False]), budget)
                self.assertEqual(answer['output'], ['1', '2', 'after 3'])
                self.assertEqual(answer['calls'], [['TESTHOST', [1]], ['TESTHOST', [2]], ['TESTHOST', [3]]])
                answer = run(dict(source="DO i = 1 TO 5 UNTIL TESTHOST(i)\nSAY i\nEND",
                                  functions=[['TESTHOST', 1, 1]], replies=[False, True]), budget)
                self.assertEqual(answer['output'], ['1', '2'])
                self.assertEqual(answer['calls'], [['TESTHOST', [1]], ['TESTHOST', [2]]])

    def test_environment_a_script_names_through_the_c_abi(self):
        ctx = create(b"ADDRESS \"Stockroom\" AUTH \"k\" AS STOCK\n'count bolt'")
        try:
            self.assertEqual(step(ctx, 10), 2)
            self.assertEqual(address(ctx), b'stock')
            self.assertEqual(environment_target(ctx, b'STOCK'), b'Stockroom')
            self.assertEqual(environment_auth(ctx, b'stock'), b'k')
            self.assertIsNone(environment_target(ctx, b'other'))
            self.assertIsNone(environment_target(None, b'stock'))
        finally:
            destroy(ctx)

    def test_reply_and_pending_command(self):
        ctx = create(b"LET cmd = 'work'\nADDRESS APP cmd\nSAY RC RESULT ERRORTEXT")
        try:
            self.assertEqual(reply(ctx, 0, b'', b''), -1)
            self.assertEqual(step(ctx, 0), 3)
            self.assertEqual(step(ctx, 10), 2)
            self.assertEqual(text(ctx), b'work')
            self.assertEqual(step(ctx, 10), 2)
            self.assertEqual(reply(ctx, 2, b'failed', b'missing app'), 0)
            self.assertEqual(step(ctx, 10), 1)
            self.assertEqual(text(ctx), b'2 failed missing app')
            self.assertEqual(step(ctx, 10), 0)
            self.assertEqual(step(ctx, 10), 0)
        finally:
            destroy(ctx)

    def test_error_is_terminal_and_located(self):
        for source in [b'\nLET X = (1 + 2', b"\nSAY 'oops", b'\nDO I = 1 TO 2',
                       b'\nLET X = 1 / 0', b'\nREQUIRE "file.js"', b'\nLET X = MISSING(1,2)',
                       b'\nSAY "hello {NAME}"', b'\n/* unfinished', b'\nPARSE SOURCE input',
                       b'\nSAY', b'\nADDRESS APP cmd + 1', b'\nADDRESS APP (cmd)',
                       b"\nADDRESS APP\n'hello {NAME}'"]:
            with self.subTest(source=source):
                ctx = create(source)
                try:
                    self.assertEqual(step(ctx, 100), -1)
                    self.assertTrue(error(ctx))
                    self.assertEqual(line(ctx), 3 if source.startswith(b"\nADDRESS APP\n") else 2)
                    self.assertEqual(step(ctx, 100), -1)
                finally:
                    destroy(ctx)

    def test_independent_contexts(self):
        a = create(b"LET X = 'first'\nSAY X")
        b = create(b"LET X = 'second'\nSAY X")
        try:
            self.assertEqual(step(a, 1), 3)
            self.assertEqual(step(b, 1), 3)
            self.assertEqual(step(b, 1), 1)
            self.assertEqual(step(a, 1), 1)
            self.assertEqual(text(a), b'first')
            self.assertEqual(text(b), b'second')
        finally:
            destroy(a)
            destroy(b)

    def test_typed_variable_boundary(self):
        ctx = create(b'LET result = input')
        try:
            self.assertEqual(set_variable_json(ctx, b'input', b'{"a":[1,true,null,"a\\u0000b"]}'), 0)
            self.assertEqual(step(ctx, 100), 0)
            self.assertEqual(json.loads(get_variable_json(ctx, b'result')), {'a': [1, True, None, 'a\0b']})
            self.assertIsNone(get_variable_json(ctx, b'unset'))
            self.assertEqual(set_variable_json(ctx, b'input', b'{}'), -1)  # done is terminal
        finally:
            destroy(ctx)

    def test_host_reply_protocol_and_arguments(self):
        ctx = create(b'LET result = TESTHOST("cell", 42, true, JSON_PARSE("null"))')
        try:
            self.assertEqual(register_function(ctx, b'testhost', 4, 4), 0)
            self.assertEqual(step(ctx, 100), 4)
            self.assertEqual([argument_type(ctx, i) for i in range(5)], [3, 2, 1, 0, -1])
            self.assertEqual(argument_text(ctx, 0), b'cell')
            self.assertEqual(argument_text(ctx, 1), b'42')
            self.assertIsNone(argument_text(ctx, -1))
            self.assertEqual(reply_value(ctx, b'not-json', b''), -1)
            self.assertEqual(step(ctx, 100), 4)
            self.assertEqual(reply_value(ctx, b'{"ok":true}', b''), 0)
            self.assertEqual(step(ctx, 100), 0)
            self.assertEqual(json.loads(get_variable_json(ctx, b'result')), {'ok': True})
        finally:
            destroy(ctx)

    def test_host_error_is_terminal(self):
        ctx = create(b'\nLET n = TESTHOST()')
        try:
            self.assertEqual(register_function(ctx, b'TESTHOST', 0, 0), 0)
            self.assertEqual(step(ctx, 100), 4)
            self.assertEqual(reply_value(ctx, b'null', b'application refused'), 0)
            self.assertEqual(step(ctx, 100), -1)
            self.assertEqual(error(ctx), b'application refused')
            self.assertEqual(line(ctx), 2)
        finally:
            destroy(ctx)

    @unittest.skipUnless(args.oracle, 'pass --oracle /path/to/RexxJS for differential tests')
    def test_rexxjs_parity(self):
        programs = parity_programs()
        result = subprocess.run(
            ['node', str(Path(__file__).with_name('oracle.cjs')), args.oracle],
            input=json.dumps([source for _, source in programs]), text=True, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        reference = json.loads(result.stdout)
        self.assertEqual(len(reference), len(programs))
        for (name, source), expected in zip(programs, reference):
            with self.subTest(name=name):
                self.assertEqual(run(source), expected)
        print(f'Compared {len(programs)} programs against RexxJS {reference_revision(args.oracle)}')


    def test_pipe_errors(self):
        for source in PIPE_ERRORS:
            with self.subTest(source=source):
                with self.assertRaisesRegex(RuntimeError, 'pipe operator \\|> expects a function on the right side'):
                    run(source)
        if args.oracle:
            result = subprocess.run(
                ['node', str(Path(__file__).with_name('oracle.cjs')), args.oracle, '--capture-errors'],
                input=json.dumps(PIPE_ERRORS), text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            for source, reference in zip(PIPE_ERRORS, json.loads(result.stdout)):
                with self.subTest(reference=source):
                    self.assertIn('Pipe operator |> expects a function on the right side', reference.get('error', ''))

    def test_pipe_to_an_internal_routine_calls_neither(self):
        # Neither engine calls a label as a function (docs/rexxjs-tracking.md,
        # "Internal function call of a label"), and a pipe is a function call:
        # RexxAE refuses the unknown function; RexxJS sends the clause to the
        # default ADDRESS environment. The routine runs in neither.
        source = "LET r = 'ab' |> twice\nSAY r\nEXIT\ntwice:\nSAY 'routine ran'\nRETURN 'no'"
        with self.assertRaisesRegex(RuntimeError, 'unknown or unavailable function: TWICE'):
            run(source)
        if args.oracle:
            result = subprocess.run(
                ['node', str(Path(__file__).with_name('oracle.cjs')), args.oracle],
                input=json.dumps([source]), text=True, capture_output=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(json.loads(result.stdout)[0], dict(output=['host-result'], commands=[['default', None]], exit=0))


class CancelTests(unittest.TestCase):
    def test_cancel_from_another_thread_interrupts_one_long_step(self):
        ctx = create(b'DO i = 1 TO 2000000000\nx = i\nEND\nSAY "done"')
        self.addCleanup(destroy, ctx)
        timer = threading.Timer(0.3, lambda: self.assertEqual(cancel(ctx, b'wall-clock deadline'), 0))
        started = time.monotonic()
        timer.start()
        # ctypes drops the GIL, so the timer fires while this one step runs.
        self.assertEqual(step(ctx, 2000000000), -1)
        timer.join()
        self.assertLess(time.monotonic() - started, 10)
        self.assertEqual(error(ctx), b'cancelled by host: wall-clock deadline')
        self.assertEqual(step(ctx, 10), -1)
        self.assertEqual(error(ctx), b'cancelled by host: wall-clock deadline')

    def test_cancel_from_another_thread_while_suspended_on_function(self):
        ctx = create(b'LET v = HOSTWAIT(1)\nSAY v')
        self.addCleanup(destroy, ctx)
        self.assertEqual(register_function(ctx, b'HOSTWAIT', 1, 1), 0)
        self.assertEqual(step(ctx, 100), 4)
        worker = threading.Thread(target=lambda: cancel(ctx, b'abandon wait'))
        worker.start()
        worker.join()
        self.assertEqual(step(ctx, 100), -1)
        self.assertIn(b'abandon wait', error(ctx))
        self.assertEqual(reply_value(ctx, b'1', b''), -1)
        self.assertEqual(step(ctx, 100), -1)

    def test_many_concurrent_cancels_keep_one_reason_and_free_cleanly(self):
        ctx = create(b'DO i = 1 TO 2000000000\nEND')
        threads = [threading.Thread(target=lambda n=n: cancel(ctx, b'r%d' % n)) for n in range(16)]
        for t in threads: t.start()
        for t in threads: t.join()
        self.assertEqual(step(ctx, 100), -1)
        self.assertTrue(error(ctx).startswith(b'cancelled by host: r'))
        destroy(ctx)

    def test_destroy_after_cancel_with_pending_command(self):
        ctx = create(b'ADDRESS APP\n"go"')
        self.assertEqual(step(ctx, 100), 2)
        self.assertEqual(cancel(ctx, b'x'), 0)
        destroy(ctx)


LOG = 5


class TraceTests(unittest.TestCase):
    """TRACE lines through the C ABI (a RexxAE extension in form, not parity)."""

    def test_unheard_until_asked_then_classic_lines_before_the_command(self):
        source = b"ADDRESS canvas\nTRACE R\nn = 2\n'add' n"
        ctx = create(source)
        self.addCleanup(destroy, ctx)
        self.assertEqual(step(ctx, 100), 2)
        self.assertEqual(text(ctx), b'add 2')
        ctx = create(source)
        self.addCleanup(destroy, ctx)
        self.assertEqual(set_trace(ctx, b'N'), 0)
        seen = []
        while True:
            status = step(ctx, 100)
            if status == 6:
                seen.append((line(ctx), text(ctx).decode()))
            elif status == 2:
                seen.append(('CMD', text(ctx).decode()))
                self.assertEqual(reply(ctx, 4, b'', b'no'), 0)
            elif status == 0:
                break
            else:
                self.fail(f'status {status}: {error(ctx)}')
        self.assertEqual(seen, [
            (3, '     3 *-* n = 2'), (3, '       >>>   "2"'),
            (4, "     4 *-* 'add' n"), (4, '       >>>   "add 2"'),
            ('CMD', 'add 2'), (4, '       +++ RC(4)')])

    def test_pipe_continuation_is_one_clause(self):
        ctx = create(b"TRACE R\nr = 'ab'\n  |> UPPER\n\n  -- a note\n  |> REVERSE /* c */\nSAY r")
        self.addCleanup(destroy, ctx)
        self.assertEqual(set_trace(ctx, b'N'), 0)
        seen = []
        while True:
            status = step(ctx, 100)
            if status == 6:
                seen.append((line(ctx), text(ctx).decode()))
            elif status == 1:
                seen.append(('SAY', text(ctx).decode()))
            elif status == 0:
                break
            else:
                self.fail(f'status {status}: {error(ctx)}')
        self.assertEqual(seen, [
            (2, "     2 *-* r = 'ab' |> UPPER |> REVERSE"), (2, '       >>>   "BA"'),
            (7, '     7 *-* SAY r'), (7, '       >>>   "BA"'), ('SAY', 'BA')])

    def test_options_checked(self):
        ctx = create(b'SAY 1')
        self.addCleanup(destroy, ctx)
        for good in (b'A', b'?r', b'off', b'Normal', b'results', b''):
            self.assertEqual(set_trace(ctx, good), 0, good)
        for bad in (b'Q', b'?', b'1'):
            self.assertEqual(set_trace(ctx, bad), -1, bad)
        self.assertEqual(set_trace(None, b'A'), -1)


class LogTests(unittest.TestCase):
    """Static logging through the C ABI (a RexxAE extension, not parity)."""

    def events(self, source, level, budget=100):
        ctx = create(source.encode())
        self.addCleanup(destroy, ctx)
        self.assertEqual(set_log_level(ctx, level), 0)
        seen = []
        for _ in range(1000):
            status = step(ctx, budget)
            if status == LOG:
                seen.append(('LOG', log_level(ctx), text(ctx).decode(), json.loads(log_tags_json(ctx))))
            elif status == 1:
                seen.append(('SAY', text(ctx).decode()))
            elif status == 0:
                return seen
            else:
                self.fail(f'status {status}: {error(ctx)}')
        self.fail('did not finish')

    def test_off_by_default_gives_no_event(self):
        ctx = create(b"CALL LOG_FATAL 'x'\nSAY 'y'")
        self.addCleanup(destroy, ctx)
        self.assertEqual(step(ctx, 100), 1)
        self.assertEqual(log_level(ctx), -1)
        self.assertIsNone(log_tags_json(ctx))
        self.assertEqual(log_name(ctx), b'')

    def test_threshold_levels_and_tags(self):
        source = "LET t.k = 'v'\nLET t.n = 2\nLET t.b = JSON_PARSE('true')\nCALL LOG_TRACE 'a'\nCALL LOG_INFO 'b', t\nCALL LOG_FATAL 'c'\nSAY 'end'"
        self.assertEqual(self.events(source, 2), [
            ('LOG', 2, 'b', {'k': 'v', 'n': 2, 'b': True}), ('LOG', 5, 'c', {}), ('SAY', 'end')])
        self.assertEqual(len(self.events(source, 0)), 4)
        self.assertEqual(self.events(source, -1), [('SAY', 'end')])

    def test_invalid_levels_and_names(self):
        ctx = create(b'SAY 1')
        self.addCleanup(destroy, ctx)
        for level in (-2, 6, 1000):
            self.assertEqual(set_log_level(ctx, level), -1)
        self.assertEqual(set_log_level(None, 1), -1)
        self.assertEqual(set_log_name(ctx, 'wörker'.encode()), 0)
        self.assertEqual(log_name(ctx).decode(), 'wörker')
        self.assertEqual(set_log_name(ctx, b'x' * 257), -1)
        self.assertEqual(set_log_name(ctx, b'x' * 256), 0)

    def test_log_between_host_calls_resumes_once(self):
        ctx = create(b"LET v = TESTA() || LOG_WARN('w') || TESTB()\nSAY v")
        self.addCleanup(destroy, ctx)
        set_log_level(ctx, 0)
        for name in (b'TESTA', b'TESTB'):
            self.assertEqual(register_function(ctx, name, 0, 0), 0)
        seen = []
        while True:
            status = step(ctx, 1)
            if status == 4:
                seen.append(function(ctx).decode())
                self.assertEqual(reply_value(ctx, json.dumps(seen[-1]).encode(), b''), 0)
            elif status == LOG:
                seen.append('LOG ' + text(ctx).decode())
                self.assertEqual(reply_value(ctx, b'1', b''), -1, 'LOG takes no reply')
            elif status == 1:
                seen.append('SAY ' + text(ctx).decode())
            elif status == 0:
                break
            elif status != 3:
                self.fail(error(ctx))
        self.assertEqual(seen, ['TESTA', 'LOG w', 'TESTB', 'SAY TESTATESTB'])

    def test_cancel_while_log_pending_from_another_thread(self):
        ctx = create(b"CALL LOG_INFO 'pending'\nSAY 'never'")
        self.addCleanup(destroy, ctx)
        set_log_level(ctx, 2)
        self.assertEqual(step(ctx, 100), LOG)
        worker = threading.Thread(target=lambda: cancel(ctx, b'stop'))
        worker.start()
        worker.join()
        self.assertEqual(step(ctx, 100), -1)
        self.assertEqual(error(ctx), b'cancelled by host: stop')
        self.assertEqual(log_level(ctx), -1)

    def test_cron_with_a_host_clock(self):
        ctx = create(b"LET t = HOSTNOW()\nSAY CRON_NEXT('0 */15 * * * *', t)\nSAY CRON_VALID('nope')")
        self.addCleanup(destroy, ctx)
        self.assertEqual(register_function(ctx, b'HOSTNOW', 0, 0), 0)
        self.assertEqual(step(ctx, 100), 4)
        self.assertEqual(reply_value(ctx, b'1793724572123', b''), 0)
        self.assertEqual(step(ctx, 100), 1)
        self.assertEqual(text(ctx), b'1793725200000')
        self.assertEqual(step(ctx, 100), 1)
        self.assertEqual(text(ctx), b'0')
        self.assertEqual(step(ctx, 100), 0)


if __name__ == '__main__':
    if args.list_programs:
        print(json.dumps(parity_programs()))
        raise SystemExit(0)
    unittest.main(argv=['test_engine.py'], verbosity=2)
