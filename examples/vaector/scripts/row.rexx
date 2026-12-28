/* Run inside Vaector (vaector FILE row.rexx), or sent to it (rexx send --port:vaector row.rexx):
   a row of triangles along the bottom of the canvas. */
ADDRESS VAECTOR
'page'
across = MATH_ROUND(WORD(RESULT, 1) * 3 / 16, 2)
down = MATH_ROUND(WORD(RESULT, 2) * 6 / 7, 2)
DO i = 1 TO 4
  'add triangle' i * across down 50
  SAY RESULT 'at' i * across
END
'count'
SAY 'the drawing has' RESULT 'shapes'
