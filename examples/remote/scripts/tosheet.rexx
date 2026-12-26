/* Runs on RexxAE, here (rexx tosheet.rexx). It names two applications:
   Vaector (RexxAE, in a second process) and Spraedsheet (RexxJS, in a third),
   each at its port. It reads the one, writes into the other, and
   checks Spraedsheet's total area against its own. */
ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET
shapes = ASK('vaector', 'SHAPES()')
row = 0
mine = 0
DO s OVER shapes
  row = row + 1
  mine = mine + s.size
  'SETCELL("A' || row || '", "' || s.kind || '")'
  'SETCELL("B' || row || '", "' || s.size || '")'
END
last = row + 1
'SETCELL("B' || last || '", "=SUM(B1:B' || row || ')")'
theirs = ASK('sheet', 'GETCELL("B' || last || '")')
SAY row 'shapes written to the sheet'
SAY 'total size worked out here:' mine
SAY 'total size worked out by the sheet:' theirs
IF mine = theirs THEN SAY 'they agree'
ELSE EXIT 1
