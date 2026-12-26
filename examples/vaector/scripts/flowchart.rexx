/* Draw a small flowchart: three labelled boxes, connectors that follow
   them, the first two grouped; then count what is there with SHAPES()
   and save. Run inside Vaector (vaector flow.svg flowchart.rexx) or sent to
   it (rexx send --port:vaector flowchart.rexx). */
ADDRESS VAECTOR
'clear'
'add rect 40 80 100 40'
start = RESULT
'set' start 'text Start'
'set' start 'rx 8'
'add diamond 280 100 100'
ask = RESULT
'set' ask 'text Ready?'
'add ellipse 500 100 60 25'
done = RESULT
'set' done 'text Done'
'set' done 'fill #2ea666'
'connect' start ask
'connect' ask done 'elbow'
'set' RESULT 'text yes'
'group' start ask
boxes = 0
connectors = 0
groups = 0
DO s OVER SHAPES()
  SELECT
    WHEN s.kind = 'connector' THEN connectors = connectors + 1
    WHEN s.kind = 'group' THEN groups = groups + 1
    OTHERWISE boxes = boxes + 1
  END
END
SAY boxes 'boxes,' connectors 'connectors,' groups 'group'
'save'
IF RC = 0 THEN SAY 'saved'
