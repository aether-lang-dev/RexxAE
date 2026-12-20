/* Lay every shape out on a grid, five to a row, in drawing order, and
   save. A command the drawing refuses sets RC and ERRORTEXT; it does not
   stop the script. */
ADDRESS CANVAS
col = 0
row = 0
n = 0
DO s OVER SHAPES()
  'move' s.id 80 + col * 120 70 + row * 100
  IF RC <> 0 THEN SAY 'shape' s.id 'stays:' ERRORTEXT
  n = n + 1
  col = col + 1
  IF col = 5 THEN DO
    col = 0
    row = row + 1
  END
END
'save'
SAY 'tidied' n 'shapes'
