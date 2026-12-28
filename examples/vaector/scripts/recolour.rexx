/* Take the selected objects as SVG, change it as text, and put the result
   back below them: what a script can do with SVG that has no command of
   its own. Every plain fill becomes amber. The copies end up selected, so
   running it again goes on from them. */
ADDRESS VAECTOR
part = SVG('selection')
IF part = '' THEN DO
  SAY 'select something first'
  EXIT 4
END
at = INDEX(part, ' fill="#')
DO WHILE at > 0
  part = LEFT(part, at + 6) || '#f59e0b' || SUBSTR(part, at + 14)
  at = INDEX(part, ' fill="#', at + 14)
END
/* The middle of what is selected, and 120 further down. */
low = 0
left = 100000
right = 0
top = 100000
DO id OVER SELECTION()
  'bounds' id
  box = RESULT
  left = MIN(left, WORD(box, 1))
  right = MAX(right, WORD(box, 1) + WORD(box, 3))
  top = MIN(top, WORD(box, 2))
  low = MAX(low, WORD(box, 2) + WORD(box, 4))
END
x = (left + right) / 2
y = (top + low) / 2 + 120
'paste' x y part
IF RC <> 0 THEN SAY 'not pasted:' ERRORTEXT
ELSE SAY 'pasted' RESULT
