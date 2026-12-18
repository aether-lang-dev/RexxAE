/* Pick an order. A line the room cannot fill is reported, not fatal:
   the room answers with RC 4 and the script carries on. */
order = ['bolt 12', 'nut 12', 'gasket 3']
missed = 0
ADDRESS STOCK
DO line OVER order
  name = WORD(line, 1)
  'take' name WORD(line, 2)
  IF RC = 0 THEN SAY 'picked' WORD(line, 2) name '-' RESULT 'left'
  ELSE DO
    SAY 'cannot pick' name '-' ERRORTEXT
    missed = missed + 1
  END
END
EXIT missed
