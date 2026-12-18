/* Runs on RexxAE, in the controller. It names two applications by their
   names: the stock room (RexxAE, in a second process) and Spraedsheet
   (RexxJS, in a third). It reads the one, writes into the other, and
   checks Spraedsheet's total against its own. */
ADDRESS "Stockroom" AS STOCK
ADDRESS "Spraedsheet" AS SHEET
items = ASK('stock', 'ITEMS()')
row = 0
mine = 0
DO name OVER items
  row = row + 1
  held = ASK('stock', 'STOCK(''' || name || ''')')
  mine = mine + held
  'SETCELL("A' || row || '", "' || name || '")'
  'SETCELL("B' || row || '", "' || held || '")'
END
last = row + 1
'SETCELL("B' || last || '", "=SUM(B1:B' || row || ')")'
theirs = ASK('sheet', 'GETCELL("B' || last || '")')
SAY row 'items written to the sheet'
SAY 'total worked out here:' mine
SAY 'total worked out by the sheet:' theirs
IF mine = theirs THEN SAY 'they agree'
ELSE EXIT 1
