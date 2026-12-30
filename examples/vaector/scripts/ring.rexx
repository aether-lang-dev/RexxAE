/* Words set round a circle, in the middle of the page: right round it, or
   along its top or its bottom. Each letter is a text of its own, turned to
   the circle, and together they are one group, named ring when that name is
   free. A circle too small for its words is made bigger, and one too big for
   the page smaller. */
words = 'Round and round the words go * '  /* ask text: Words */
where = 'round'        /* ask round or top or bottom: Where on the circle */
across = 300           /* ask whole 40 to 2000: How wide the circle is */
font = 26              /* ask whole 6 to 150: Letter size */
colour = '#1f2937'     /* ask colour: Colour */
ADDRESS VAECTOR
'page'
cx = WORD(RESULT, 1) / 2
cy = WORD(RESULT, 2) / 2
IF where <> 'round' THEN words = STRIP(words)
letters = LENGTH(words)
IF STRIP(words) = '' THEN DO
  SAY 'there are no words to set'
  EXIT 4
END

/* The letters, all in one place for now, to be asked how wide each is. A
   blank between two is about a third of the letter size. */
long = 0
DO i = 1 TO letters
  letter = SUBSTR(words, i, 1)
  wide.i = font * 0.32
  id.i = ''
  IF letter <> ' ' THEN DO
    'add text' MATH_ROUND(cx - font, 2) MATH_ROUND(cy - font, 2) letter
    IF RC <> 0 THEN CALL FAILED
    id.i = RESULT
    'set' id.i 'font' font
    'set' id.i 'fill' colour
    'get' id.i 'w'
    wide.i = RESULT * 1.04
  END
  long = long + wide.i
END
circle = 2 * 3.14159265358979
radius = across / 2
most = MIN(cx, cy) - font * 0.7
IF long / circle / 0.98 > most THEN DO
  DO i = 1 TO letters
    IF id.i <> '' THEN 'delete' id.i
  END
  SAY 'the words are too long to go round on this page: make the letters smaller'
  EXIT 4
END
radius = MIN(most, MAX(radius, long / circle / 0.98))
fitted = ''
IF MATH_ABS(radius * 2 - across) > 1 THEN fitted = ', the circle made' MATH_ROUND(radius * 2) 'wide to fit'
/* Right round, what is over is shared out between the letters. */
spare = 0
IF where = 'round' THEN spare = (circle * radius - long) / letters
begin = 0 - long / 2
IF where = 'round' THEN begin = 0

things = ''
gone = begin
DO i = 1 TO letters
  angle = (gone + wide.i / 2) / radius
  gone = gone + wide.i + spare
  IF id.i <> '' THEN DO
    /* Along the bottom the words run the other way, and stand on it. */
    side = -1
    tilt = angle
    IF where = 'bottom' THEN DO
      side = 1
      tilt = 0 - angle
    END
    'move' id.i MATH_ROUND(cx + radius * MATH_SIN(angle), 2) MATH_ROUND(cy + side * radius * MATH_COS(angle), 2)
    IF RC <> 0 THEN CALL FAILED
    'set' id.i 'angle' MATH_ROUND(tilt * 360 / circle, 1)
    things = things id.i
  END
END
IF WORDS(things) > 1 THEN DO
  'group' things
  'set' RESULT 'name ring'
END
SAY WORDS(things) 'letters set round' || fitted
EXIT

FAILED:
SAY 'stopped at letter' i':' ERRORTEXT
EXIT 4
