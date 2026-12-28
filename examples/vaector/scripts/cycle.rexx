/* Draw a circle of arrows, each pointing into the notch of the next: the
   steps of a cycle. It goes in the middle of the page, and its arrows are
   one group, named cycle when that name is free. Vaector's window asks for
   the five values below before it runs this; elsewhere they are as here. */
steps = 5              /* ask whole 1 to 24: How many arrows */
first = '#e7e8e9'      /* ask colour: First shade */
last = '#6d6e71'       /* ask colour: Last shade */
labels = ''            /* ask text: Words, with commas between */
way = 'clockwise'      /* ask clockwise or anticlockwise: Which way */
ADDRESS VAECTOR
'page'
size = RESULT
cx = WORD(size, 1) / 2
cy = WORD(size, 2) / 2
outer = MIN(cx, cy) * 0.93
inner = outer / 2
middle = (outer + inner) / 2
side = 1
IF way = 'anticlockwise' THEN side = -1
turn = 360 / steps
point = turn / 12                 /* how far a tip is ahead of its corners */

things = ''
words = labels
DO i = 1 TO steps
  from = (i - 1) * turn
  to = i * turn
  path = 'M' AT(from, outer) ARC(from, to, outer)
  path = path 'L' AT(to + point, middle) 'L' AT(to, inner)
  path = path ARC(to, from, inner) 'L' AT(from + point, middle) 'Z'
  'add path' path
  IF RC <> 0 THEN DO
    SAY 'no arrow' i':' ERRORTEXT
    EXIT 4
  END
  id = RESULT
  /* Its shade is as far from the first to the last as it is round. */
  along = 0
  IF steps > 1 THEN along = (i - 1) / (steps - 1)
  red = MIX(2)
  green = MIX(4)
  blue = MIX(6)
  'set' id 'fill #' || D2X(red, 2) || D2X(green, 2) || D2X(blue, 2)
  'set' id 'stroke none'
  things = things id
  /* Its word, if it has one, in the middle of it: light on a dark shade. */
  comma = INDEX(words, ',')
  IF comma = 0 THEN comma = LENGTH(words) + 1
  word = STRIP(LEFT(words, comma - 1))
  words = SUBSTR(words, comma + 1)
  IF word <> '' THEN DO
    'add text' cx cy word
    id = RESULT
    'move' id AT(from + turn / 2 + point, middle)
    IF red * 0.3 + green * 0.59 + blue * 0.11 < 140 THEN 'set' id 'fill #ffffff'
    things = things id
  END
END
IF WORDS(things) > 1 THEN DO
  'group' things
  'set' RESULT 'name cycle'
END
SAY 'a circle of' steps 'arrows'
EXIT

/* Red, green or blue (its digits start at `digit`) of this arrow. */
MIX:
ARG digit
RETURN MATH_ROUND(X2D(SUBSTR(first, digit, 2)) * (1 - along) + X2D(SUBSTR(last, digit, 2)) * along)

/* The place at an angle, from the top the way the arrows go, and a distance. */
AT: PROCEDURE EXPOSE cx cy side
ARG angle, radius
a = side * angle * 3.14159265358979 / 180
x = MATH_ROUND(cx + radius * MATH_SIN(a), 2)
y = MATH_ROUND(cy - radius * MATH_COS(a), 2)
RETURN x y

/* An arc from one angle to another, either way round, as curves of a
   quarter turn at most: a path has no arcs of its own. */
ARC: PROCEDURE EXPOSE cx cy side
ARG begin, finish, radius
pieces = MATH_CEIL(MATH_ABS(finish - begin) / 90)
each = (finish - begin) / pieces
bend = side * 3.14159265358979 / 180
handle = radius * 4 / 3 * MATH_TAN(each * bend / 4)
out = ''
DO k = 1 TO pieces
  a = (begin + (k - 1) * each) * bend
  b = (begin + k * each) * bend
  x1 = MATH_ROUND(cx + radius * MATH_SIN(a) + handle * MATH_COS(a), 2)
  y1 = MATH_ROUND(cy - radius * MATH_COS(a) + handle * MATH_SIN(a), 2)
  x2 = MATH_ROUND(cx + radius * MATH_SIN(b) - handle * MATH_COS(b), 2)
  y2 = MATH_ROUND(cy - radius * MATH_COS(b) - handle * MATH_SIN(b), 2)
  out = out 'C' x1 y1 x2 y2 AT(begin + k * each, radius)
END
RETURN out
