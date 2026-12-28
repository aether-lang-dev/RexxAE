/* Draw a circle of arrows, each pointing into the notch of the next: a
   cycle of as many steps as there are shades. It goes in the middle of the
   page, and its arrows are one group, named cycle when that name is free. */
ADDRESS VAECTOR
shades = '#e7e8e9 #d1d2d4 #bcbdbf #939598 #6d6e71'

'page'
size = RESULT
cx = WORD(size, 1) / 2
cy = WORD(size, 2) / 2
outer = MIN(cx, cy) * 0.93
inner = outer / 2
middle = (outer + inner) / 2
steps = WORDS(shades)
turn = 360 / steps
point = turn / 12                 /* how far a tip is ahead of its corners */

arrows = ''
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
  'set' id 'fill' WORD(shades, i)
  'set' id 'stroke none'
  arrows = arrows id
END
IF steps > 1 THEN DO
  'group' arrows
  'set' RESULT 'name cycle'
END
SAY 'a circle of' steps 'arrows'
EXIT

/* The place at an angle, clockwise from the top, and a distance. */
AT: PROCEDURE EXPOSE cx cy
ARG angle, radius
a = angle * 3.14159265358979 / 180
x = MATH_ROUND(cx + radius * MATH_SIN(a), 2)
y = MATH_ROUND(cy - radius * MATH_COS(a), 2)
RETURN x y

/* An arc from one angle to another, either way round, as curves of a
   quarter turn at most: a path has no arcs of its own. */
ARC: PROCEDURE EXPOSE cx cy
ARG begin, finish, radius
pieces = MATH_CEIL(MATH_ABS(finish - begin) / 90)
each = (finish - begin) / pieces
handle = radius * 4 / 3 * MATH_TAN(each * 3.14159265358979 / 720)
out = ''
DO k = 1 TO pieces
  a = (begin + (k - 1) * each) * 3.14159265358979 / 180
  b = (begin + k * each) * 3.14159265358979 / 180
  x1 = MATH_ROUND(cx + radius * MATH_SIN(a) + handle * MATH_COS(a), 2)
  y1 = MATH_ROUND(cy - radius * MATH_COS(a) + handle * MATH_SIN(a), 2)
  x2 = MATH_ROUND(cx + radius * MATH_SIN(b) - handle * MATH_COS(b), 2)
  y2 = MATH_ROUND(cy - radius * MATH_COS(b) - handle * MATH_SIN(b), 2)
  out = out 'C' x1 y1 x2 y2 AT(begin + k * each, radius)
END
RETURN out
