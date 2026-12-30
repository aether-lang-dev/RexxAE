/* Copies of what is selected, spaced evenly round the middle of the page and
   as far from it as that is: petals, a clock's marks, seats at a table. */
many = 8               /* ask whole 2 to 60: How many in all */
turned = 'yes'         /* ask yes or no: Turn each to face the middle */
ADDRESS VAECTOR
'selection'
chosen = RESULT
IF chosen = '' THEN DO
  SAY 'select something first: its copies go round the middle of the page'
  EXIT 4
END
/* Several go round as one. */
id = chosen
IF WORDS(chosen) > 1 THEN DO
  'group' chosen
  IF RC <> 0 THEN DO
    SAY 'they cannot go round together:' ERRORTEXT
    EXIT 4
  END
  id = RESULT
END
'page'
cx = WORD(RESULT, 1) / 2
cy = WORD(RESULT, 2) / 2
'bounds' id
box = RESULT
dx = WORD(box, 1) + WORD(box, 3) / 2 - cx
dy = WORD(box, 2) + WORD(box, 4) / 2 - cy
IF MATH_ABS(dx) < 1 & MATH_ABS(dy) < 1 THEN DO
  SAY 'it is in the middle of the page: move it out to where the circle is to go'
  EXIT 4
END
things = id
DO i = 1 TO many - 1
  a = i * 2 * 3.14159265358979 / many
  'duplicate' id '0 0'
  IF RC <> 0 THEN CALL FAILED
  copy = RESULT
  things = things copy
  x = cx + dx * MATH_COS(a) - dy * MATH_SIN(a)
  y = cy + dx * MATH_SIN(a) + dy * MATH_COS(a)
  'move' copy MATH_ROUND(x, 2) MATH_ROUND(y, 2)
  IF RC <> 0 THEN CALL FAILED
  IF turned = 'yes' THEN 'rotate' copy MATH_ROUND(i * 360 / many, 2)
END
'select' things
SAY many 'round the middle'
EXIT

FAILED:
SAY 'stopped at copy' i':' ERRORTEXT
EXIT 4
