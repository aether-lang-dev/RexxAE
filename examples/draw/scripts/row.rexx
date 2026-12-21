/* Run inside Draw (draw FILE row.rexx), or sent to it (rexx send --port:draw row.rexx):
   a row of triangles along the bottom of the canvas. */
ADDRESS DRAW
DO i = 1 TO 4
  'add triangle' i * 120 360 50
  SAY RESULT 'at' i * 120
END
'count'
SAY 'the drawing has' RESULT 'shapes'
