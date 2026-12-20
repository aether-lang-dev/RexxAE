/* Run inside Draw (draw FILE row.rexx), or sent to it (send run row.rexx):
   a row of triangles along the bottom of the canvas. */
ADDRESS CANVAS
DO i = 1 TO 4
  'add triangle' i * 120 360 50
  SAY 'triangle' RESULT 'at' i * 120
END
'count'
SAY 'the drawing has' RESULT 'shapes'
