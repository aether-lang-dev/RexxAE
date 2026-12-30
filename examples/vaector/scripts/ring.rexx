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

/* How long the words are, letter by letter: a blank between two is about
   a third of the letter size, an m three times an i. */
long = 0
DO i = 1 TO letters
  long = long + WIDTH(SUBSTR(words, i, 1)) * font
END
circle = 2 * 3.14159265358979
radius = across / 2
most = MIN(cx, cy) - font * 0.7
IF long / circle / 0.98 > most THEN DO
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
  letter = SUBSTR(words, i, 1)
  wide = WIDTH(letter) * font
  angle = (gone + wide / 2) / radius
  gone = gone + wide + spare
  IF letter <> ' ' THEN DO
    /* Along the bottom the words run the other way, and stand on it. */
    side = -1
    tilt = angle
    IF where = 'bottom' THEN DO
      side = 1
      tilt = 0 - angle
    END
    x = cx + radius * MATH_SIN(angle)
    y = cy + side * radius * MATH_COS(angle)
    /* A letter starts at the left of its box, which is as wide as it is
       tall: the box goes over by what the letter leaves of it. */
    over = (font - wide) / 2
    'add text' MATH_ROUND(cx, 2) MATH_ROUND(cy, 2) letter
    IF RC <> 0 THEN CALL FAILED
    id = RESULT
    'set' id 'font' font
    'set' id 'fill' colour
    'move' id MATH_ROUND(x + over * MATH_COS(tilt), 2) MATH_ROUND(y + over * MATH_SIN(tilt), 2)
    IF RC <> 0 THEN CALL FAILED
    'set' id 'angle' MATH_ROUND(tilt * 360 / circle, 1)
    things = things id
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

/* About how wide a letter is, in letter sizes. */
WIDTH: PROCEDURE
ARG c
IF INDEX(" ijl.,:;'!|", c) > 0 THEN RETURN 0.32
IF INDEX('frtI()[]-*"/', c) > 0 THEN RETURN 0.42
IF INDEX('mwMW@%', c) > 0 THEN RETURN 0.9
IF INDEX('ABCDEFGHJKLNOPQRSTUVXYZ&', c) > 0 THEN RETURN 0.7
RETURN 0.58
