/* Every filled shape whose fill is near pure red turns scarlet (#ff2400),
   in one pipe: the drawing's shapes, filtered, then each one painted.

   Near red: the fill's red channel is 192 or more and its green and blue
   are 80 or less (out of 255; an alpha channel is ignored). So Vaector's own
   Red (#ef4444), red, #f00 and crimson are near red; tomato and coral
   (green 99 and 127: reddish oranges), pink, salmon, and the dark reds
   (darkred, maroon: red under 192) are not. A fill is #rgb, #rrggbb,
   #rrggbbaa or one of the colour names Vaector paints (any other name is
   not red); none is no fill at all. Lines, polylines, connectors, text
   and groups are skipped: what colours them is a stroke or a text's
   colour, not a fill. */
changed = SHAPES() |> ARRAY_FILTER(NEAR_RED) |> ARRAY_MAP(SCARLET) |> ARRAY_SUM
SAY changed 'shapes turned scarlet'
EXIT

/* 1 when shape s has a fill near pure red, else 0. */
NEAR_RED: PROCEDURE
  PARSE ARG s
  IF WORDPOS('line polyline connector text group', s.kind) > 0 THEN RETURN 0
  rgb = RGB_OF(s.fill)
  IF rgb = '' THEN RETURN 0
  PARSE VAR rgb r g b
  RETURN r >= 192 & g <= 80 & b <= 80

/* Paints shape s scarlet: 1 when its fill changed, 0 when it was already. */
SCARLET: PROCEDURE
  PARSE ARG s
  IF s.fill = '#ff2400' THEN RETURN 0
  ADDRESS VAECTOR 'set' s.id 'fill #ff2400'
  IF RC <> 0 THEN DO
    SAY s.id 'stays' s.fill':' ERRORTEXT
    RETURN 0
  END
  RETURN 1

/* A colour as 'R G B' (0..255 each), or '' when it is none or unknown.
   The names and values are those of the painter Vaector uses (AeVG). */
RGB_OF: PROCEDURE
  PARSE ARG c
  IF LEFT(c, 1) = '#' THEN DO
    h = SUBSTR(c, 2)
    IF LENGTH(h) = 3 THEN h = COPIES(SUBSTR(h, 1, 1), 2) || COPIES(SUBSTR(h, 2, 1), 2) || COPIES(SUBSTR(h, 3, 1), 2)
    IF LENGTH(h) = 8 THEN h = LEFT(h, 6)
    IF LENGTH(h) <> 6 THEN RETURN ''
    RETURN X2D(SUBSTR(h, 1, 2)) X2D(SUBSTR(h, 3, 2)) X2D(SUBSTR(h, 5, 2))
  END
  names = 'black white red green blue yellow cyan magenta orange gray grey silver maroon olive lime aqua teal navy fuchsia purple'
  names = names 'darkred darkgreen darkblue lightgray lightgrey dimgray dimgrey coral crimson gold indigo khaki lavender pink plum salmon sienna tan tomato turquoise violet wheat'
  hexes = '000000 ffffff ff0000 008000 0000ff ffff00 00ffff ff00ff ffa500 808080 808080 c0c0c0 800000 808000 00ff00 00ffff 008080 000080 ff00ff 800080'
  hexes = hexes '8b0000 006400 00008b d3d3d3 d3d3d3 696969 696969 ff7f50 dc143c ffd700 4b0082 f0e68c e6e6fa ffc0cb dda0dd fa8072 a0522d d2b48c ff6347 40e0d0 ee82ee f5deb3'
  i = WORDPOS(names, c)  /* data first, as POS */
  IF i = 0 THEN RETURN ''
  RETURN RGB_OF('#' || WORD(hexes, i))
