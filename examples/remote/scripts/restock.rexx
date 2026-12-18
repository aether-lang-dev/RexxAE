/* Bring each item up to its target and report what was done. */
targets = ['bolt 40', 'nut 40', 'washer 100']
ADDRESS STOCK
DO target OVER targets
  name = WORD(target, 1)
  short = WORD(target, 2) - STOCK(name)
  IF short > 0 THEN DO
    'add' name short
    SAY 'added' short name '- now' RESULT
  END
  ELSE SAY name 'is at target'
END
SAY 'the room holds' JSON_STRINGIFY(ITEMS())
