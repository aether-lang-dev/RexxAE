/* Runs on RexxAE, in the controller. It names Spraedsheet at the port its
   control bus's name stands for, its key in Spraedsheet's courier file;
   each quoted line and each ASK is then run by Spraedsheet, in another
   process, on its RexxJS. */
ADDRESS "port:spreadsheet" AUTH "courier:Spraedsheet" AS SHEET
'SETCELL("A1", "Widgets")'
'SETCELL("B1", "12")'
'SETCELL("A2", "Gadgets")'
'SETCELL("B2", "30")'
'SETCELL("B3", "=SUM(B1:B2)")'
'GETCELL("B3")'
SAY 'total, as RESULT:' RESULT

/* The same answer as a typed value, usable in an expression here. */
total = ASK('sheet', 'GETCELL("B3")')
SAY 'total plus one, worked out by RexxAE:' total + 1

/* A request Spraedsheet refuses is not fatal: RC and ERRORTEXT say why. */
'NOSUCH("A1")'
SAY 'RC' RC '-' ERRORTEXT

/* A whole program, written here and run there in one request. */
answer = RUN_AT('sheet', ['DO i = 1 TO 3', '  CALL SETCELL "C" || i, i * i', 'END', 'SAY "squares written"', 'RESULT = GETCELL("C3")'])
DO line OVER answer.said
  SAY 'spraedsheet said:' line
END
SAY 'the program came to' answer.result
