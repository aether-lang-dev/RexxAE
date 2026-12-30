/* A month's calendar over the page: a box a day, whose label is there to be
   written on. It is one group, named month when that name is free. */
month = 1              /* ask whole 1 to 12: Month */
year = 2027            /* ask whole 1800 to 2400: Year */
first = 'Monday'       /* ask Monday or Sunday: Weeks start on */
colour = '#dbeafe'     /* ask colour: Colour of the weekends */
ADDRESS VAECTOR
'page'
wide = WORD(RESULT, 1)
high = WORD(RESULT, 2)
names = 'January February March April May June July August September October November December'
days = WORD('31 28 31 30 31 30 31 31 30 31 30 31', month)
IF month = 2 & (year % 4 = 0 & (year % 100 <> 0 | year % 400 = 0)) THEN days = 29

/* The day of the week the first is, 0 for a Sunday (Sakamoto's way). */
y = year
IF month < 3 THEN y = y - 1
start = (y + MATH_FLOOR(y / 4) - MATH_FLOOR(y / 100) + MATH_FLOOR(y / 400) + WORD('0 3 2 5 0 3 5 1 4 6 2 4', month) + 1) % 7
heads = 'Sun Mon Tue Wed Thu Fri Sat'
IF first = 'Monday' THEN DO
  heads = 'Mon Tue Wed Thu Fri Sat Sun'
  start = (start + 6) % 7
END
rows = MATH_CEIL((start + days) / 7)
left = wide * 0.05
top = high * 0.2
w = wide * 0.9 / 7
h = high * 0.75 / rows
things = WORDS_AT(wide / 2, high * 0.08, 22, WORD(names, month) year)
DO i = 1 TO 7
  things = things WORDS_AT(left + (i - 0.5) * w, high * 0.165, 12, WORD(heads, i))
END
DO day = 1 TO days
  at = start + day - 1
  column = at % 7
  row = MATH_FLOOR(at / 7)
  'add rect' MATH_ROUND(left + column * w, 2) MATH_ROUND(top + row * h, 2) MATH_ROUND(w, 2) MATH_ROUND(h, 2)
  IF RC <> 0 THEN DO
    SAY 'no box for day' day':' ERRORTEXT
    EXIT 4
  END
  box = RESULT
  shade = '#ffffff'
  IF LEFT(WORD(heads, column + 1), 1) = 'S' THEN shade = colour
  'set' box 'fill' shade
  'set' box 'width 1'
  'set' box 'text' day
  things = things box
END
'group' things
'set' RESULT 'name month'
SAY WORD(names, month) year 'has' days 'days'
EXIT

/* Words with their middle at a place, as a text: its id. */
WORDS_AT: PROCEDURE
ARG x, y, font, text
'add text 0 0' text
id = RESULT
'set' id 'font' font
'move' id MATH_ROUND(x, 2) MATH_ROUND(y, 2)
RETURN id
