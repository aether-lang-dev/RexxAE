/* Runs on RexxAE, in the controller (drive run shapes.rexx). It names Draw,
   in another process, at its port with a key reference; each quoted line is
   then a command to Draw, and RC and RESULT are Draw's answer. */
ADDRESS "port:draw" AUTH "draw" AS CANVAS
'add circle 320 210 60'
SAY 'circle' RESULT
'move' RESULT 100 100
SAY 'moved, RC' RC
'get 99'
SAY 'RC' RC '-' ERRORTEXT

/* An expression worked out there, typed, usable here. */
all = ASK('canvas', 'SHAPES()')
SAY 'Draw holds' ARRAY_LENGTH(all) 'shapes'
