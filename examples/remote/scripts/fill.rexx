/* A RexxJS program. `rexx at Spraedsheet fill.rexx` sends it whole to Spraedsheet. */
/* Nothing in it runs in the controller. */
DO row = 1 TO 4
  CALL SETCELL "D" || row, row * 25
END
CALL SETCELL "D5", "=SUM(D1:D4)"
SAY "column D filled, total" GETCELL("D5")
