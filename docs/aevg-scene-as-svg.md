# Request: an AeVG scene written as SVG

For whoever works on `vg/` in ae2d (aether-ui's AeVG). Written 2026-12-31
against ae2d b4a3c05; not sent yet. Nothing in RexxAE waits for it.

**Wanted:** an AeVG scene written as SVG, its groups nested as they were made
(`<g><g>...</g></g>`). Today SVG goes in and does not come out.

## What is there already

- A deferred scene keeps what a writer needs. Each `VgPending` has the shape's
  kind, geometry and element, in drawing order, and the `VgGroup` it was made
  in; `VgGroup` has its parent, alpha, clip, blend, and the element with its
  style and transform.
- The transpiler carries nesting over. Given

  ```xml
  <g id="outer" transform="translate(5 5)">
    <g id="inner" opacity="0.5" fill="red"><rect id="r" x="1" y="2" width="30" height="20"/></g>
    <circle cx="50" cy="50" r="9"/>
  </g>
  ```

  it writes

  ```aether
  g() { transform("translate(5 5)")
      g() { fill("red") opacity(0.5)
          rect(1.0, 2.0, 30.0, 20.0)
      }
      circle(50.0, 50.0, 9.0)
  }
  ```

  and all that is lost is the three ids.
- `css_id(name)` gives a shape or a group an id.

## The ask

Three parts, each of use without the next.

1. **`scene_svg(scene)`**, or a better name. Walk the pending list in order;
   where a shape's group differs from the last one's, close to the common
   ancestor and open down to the new one. Each group's own style, transform,
   opacity, clip and blend go on its `<g>`, not folded into its shapes.
   `css_id` becomes `id`, `css_class` becomes `class`. It is an "Export as SVG"
   for every AeVG application, charts included.
2. **The transpiler writes `css_id("...")`** for whatever has an id, so that
   part 1 gives it back.
3. **A loader that builds a scene** and does not paint: `load_svg_into(node,
   svg)`, say, making `g()` and shape nodes under a node, with their ids. Then
   open, change and save are all library calls. `load_svg` stays as it is.

## Left to whoever does it

- What SVG cannot say (a live region, a raster, a binding, a handler). A
  suggestion: write a binding's present value, leave out handlers, and return
  `(svg, note)` with what was left out, so nothing goes missing silently.
- An empty `g()` is in the scene's groups and not in the pending list, so where
  it falls in the order is not known.
- `defs(markup)`: gradients and clips are to be written once, as given.

## How to tell that it works

Written, read back with part 3 and written again, the two texts are the same,
and both paint the same pixels offscreen. Cases worth having: groups three
deep, two sibling groups running, a shape after a group closes, a group's
opacity over shapes that overlap, a transform at two levels, an id on each.

Vaector would keep its own writer, which saves what SVG has no word for (a
connector's ends), but could use part 1 for charts and part 3 for reading.
