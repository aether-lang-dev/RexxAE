/* A bar chart from a line of names and numbers. It fills the middle of the
   page, and is one group, named bars when that name is free. */
title = 'Fruit sold'                         /* ask text: Title */
given = 'Apples 12, Pears 7, Plums 18, Figs 4'   /* ask text: Names and numbers, with commas between */
way = 'up'             /* ask up or across: Which way the bars go */
colour = '#3b82f6'     /* ask colour: Colour */
ADDRESS VAECTOR
'page'
wide = WORD(RESULT, 1)
high = WORD(RESULT, 2)

/* Each is a name, which may be several words, and then its number. */
n = 0
most = 0
rest = given
DO WHILE STRIP(rest) <> ''
  comma = INDEX(rest, ',')
  IF comma = 0 THEN comma = LENGTH(rest) + 1
  one = STRIP(LEFT(rest, comma - 1))
  rest = SUBSTR(rest, comma + 1)
  IF one <> '' THEN DO
    value = WORD(one, WORDS(one))
    IF WORDS(one) < 2 | DATATYPE(value) <> 'NUM' THEN DO
      SAY '"'one'" is not a name and a number'
      EXIT 4
    END
    IF value < 0 THEN DO
      SAY one 'is less than nothing: a bar cannot be'
      EXIT 4
    END
    n = n + 1
    name.n = DELWORD(one, WORDS(one))
    size.n = value
    most = MAX(most, value)
  END
END
IF n = 0 | n > 40 THEN DO
  SAY 'give 1 to 40 names and numbers, not' n
  EXIT 4
END
IF most = 0 THEN most = 1

left = wide * 0.1
top = high * 0.18
room = wide * 0.8
depth = high * 0.66
things = ''
IF STRIP(title) <> '' THEN things = WORDS_AT(wide / 2, high * 0.09, 20, STRIP(title))
DO i = 1 TO n
  IF way = 'up' THEN DO
    each = room / n
    tall = MAX(1, depth * size.i / most)
    middle = left + (i - 0.5) * each
    CALL BAR middle - each * 0.36, top + depth - tall, each * 0.72, tall
    things = things WORDS_AT(middle, top + depth - tall - 11, 13, size.i)
    things = things WORDS_AT(middle, top + depth + 13, 13, name.i)
  END
  ELSE DO
    each = depth / n
    start = left + room * 0.18
    run = MAX(1, room * 0.74 * size.i / most)
    middle = top + (i - 0.5) * each
    CALL BAR start, middle - each * 0.36, run, each * 0.72
    things = things WORDS_AT(start + run + 18, middle, 13, size.i)
    things = things WORDS_AT(left + room * 0.08, middle, 13, name.i)
  END
END
'group' things
'set' RESULT 'name bars'
SAY 'a chart of' n
EXIT

BAR:
ARG bx, by, bw, bh
'add rect' MATH_ROUND(bx, 2) MATH_ROUND(by, 2) MATH_ROUND(bw, 2) MATH_ROUND(bh, 2)
IF RC <> 0 THEN DO
  SAY 'no bar for' name.i':' ERRORTEXT
  EXIT 4
END
bar = RESULT
'set' bar 'fill' colour
'set' bar 'stroke none'
things = things bar
RETURN

/* Words with their middle at a place, as a text: its id. */
WORDS_AT: PROCEDURE
ARG x, y, font, text
'add text 0 0' text
id = RESULT
'set' id 'font' font
'move' id MATH_ROUND(x, 2) MATH_ROUND(y, 2)
RETURN id
