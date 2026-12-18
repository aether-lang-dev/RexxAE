/* Runs on RexxAE, in the controller. It reads the stock room (RexxAE, in a
   second process), writes what it finds into Spraedsheet (RexxJS, in a
   third), and checks Spraedsheet's total against its own. */
items = STOCKROOM('ITEMS()')
row = 0
mine = 0
ADDRESS SPREADSHEET
DO name OVER items
  row = row + 1
  held = STOCKROOM('STOCK(''' || name || ''')')
  mine = mine + held
  'SETCELL("A' || row || '", "' || name || '")'
  'SETCELL("B' || row || '", "' || held || '")'
END
last = row + 1
'SETCELL("B' || last || '", "=SUM(B1:B' || row || ')")'
theirs = SHEET('GETCELL("B' || last || '")')
SAY row 'items written to the sheet'
SAY 'total worked out here:' mine
SAY 'total worked out by the sheet:' theirs
IF mine = theirs THEN SAY 'they agree'
ELSE EXIT 1
