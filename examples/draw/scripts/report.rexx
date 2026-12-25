/* What is in the drawing, by kind, read with SHAPES(): an array of
   {id, kind, x, y, size, ...}. Changes nothing. */
squares = 0
circles = 0
triangles = 0
DO s OVER SHAPES()
  SELECT
    WHEN s.kind = 'square' THEN squares = squares + 1
    WHEN s.kind = 'circle' THEN circles = circles + 1
    OTHERWISE triangles = triangles + 1
  END
END
SAY squares 'squares,' circles 'circles,' triangles 'triangles'
