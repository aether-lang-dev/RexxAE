/* A star in the middle of the page, with as many points as you like: few
   and deep for a star, many and shallow for a seal or a burst. */
points = 5             /* ask whole 3 to 60: How many points */
deep = 60              /* ask whole 0 to 95: How deep between them, of 100 */
across = 220           /* ask whole 10 to 2000: How wide */
colour = '#facc15'     /* ask colour: Colour */
ADDRESS VAECTOR
'page'
cx = WORD(RESULT, 1) / 2
cy = WORD(RESULT, 2) / 2
outer = MIN(across / 2, cx, cy)      /* no bigger than the page */
inner = outer * (1 - deep / 100)
corners = ''
DO i = 0 TO points * 2 - 1
  radius = outer
  IF i % 2 = 1 THEN radius = inner
  angle = i * 3.14159265358979 / points
  corners = corners MATH_ROUND(cx + radius * MATH_SIN(angle), 2) MATH_ROUND(cy - radius * MATH_COS(angle), 2)
END
'add polygon' corners
IF RC <> 0 THEN DO
  SAY 'no star:' ERRORTEXT
  EXIT 4
END
id = RESULT
'set' id 'fill' colour
'select' id
SAY 'a star of' points 'points'
