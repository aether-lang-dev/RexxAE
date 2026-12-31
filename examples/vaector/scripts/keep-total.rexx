/* Keep a total: for Vaector to run on every change. It adds the number each
   label ends in, "Rent 900" and "Food 350", and says it in a box of its own,
   with the id total, which it makes the first time. */
called = 'Total'       /* ask text: What it is called */
ADDRESS VAECTOR
sum = 0
there = 0
DO s OVER SHAPES()
  IF s.id = 'total' THEN there = 1
  ELSE DO
    words = s.text
    /* An object with no label has none to look at. */
    IF words <> 'S.TEXT' THEN DO
      last = WORD(words, WORDS(words))
      IF DATATYPE(last) = 'NUM' THEN sum = sum + last
    END
  END
END
IF there = 0 THEN DO
  'page'
  'add rect' WORD(RESULT, 1) - 170 WORD(RESULT, 2) - 70 '150 50'
  'set' RESULT 'id total'
  'set total fill #fef08a'
END
'get total text'
now = STRIP(called sum)
IF RESULT <> now THEN 'set total text' now
