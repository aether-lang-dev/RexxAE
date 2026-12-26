/* Runs on RexxAE, here (rexx shapes.rexx). It names Vaector,
   in another process, at its port with a key reference; each quoted line is
   then a command to Vaector, and RC and RESULT are Vaector's answer. */
ADDRESS "port:vaector" AUTH "vaector" AS VAECTOR
'add circle 320 210 60'
SAY 'circle' RESULT
'move' RESULT 100 100
SAY 'moved, RC' RC
'get 99'
SAY 'RC' RC '-' ERRORTEXT

/* An expression worked out there, typed, usable here. */
all = ASK('vaector', 'SHAPES()')
SAY 'Vaector holds' ARRAY_LENGTH(all) 'shapes'
