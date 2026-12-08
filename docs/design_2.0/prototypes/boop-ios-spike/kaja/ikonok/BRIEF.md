# Kaja 3D icon set — drawing brief (mezo-r36n9.298)

The owner approved the style of the three samples in `../ikon-minta-3d.html` (Víz drop, carrot, clock) and asked for
the full set. Every icon is drawn by hand as SVG in that exact style: a small glossy 3D object, lit from the top-left,
with a soft contact shadow under it, on a dark ground (#202125). No circle or badge behind the object.

## Style (copy it from the samples)
- One clear object per icon, a recognisable silhouette that still reads at **34 × 34 px** (check: no detail thinner
  than ~3 units of the 120 viewBox carries meaning; at most 2–3 main parts).
- Body: a radial or linear gradient light → base colour → deep shade (light at top-left).
- A white gloss highlight (gradient white 0.9 → 0) on the upper-left of the body, plus one small specular dot or
  streak; a lighter rim/reflection near the bottom edge where it helps.
- Contact shadow: an ellipse under the object filled with a **radialGradient** (black, opacity 0.5 centre → 0 edge).
  No blur filter.
- Natural colours for real things (a carrot is orange, a fish blue-silver); for abstract ideas use the factor colour
  given below as the main colour.
- Fill the 120 viewBox well: the object spans about 80–96 units, the shadow sits around y 104–112.

## Technical rules (the app's image renderer is strict — break one and the icon disappears)
- File: `<name>.svg`, root `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120" width="120" height="120">`.
- Allowed: `g path circle ellipse rect polygon line linearGradient radialGradient stop`, `transform`, `opacity`,
  `fill-opacity`, `stroke*` attributes, gradients in `<defs>`.
- **Forbidden:** `filter`, `feGaussianBlur`, `mask`, `clipPath`, `symbol`, `use`, `text`, `image`, `style` elements or
  CSS classes, `href`, `mix-blend-mode`, `currentColor`.
- Every gradient id is prefixed with the icon name (`omega3-body`, `omega3-gloss`), so all icons can sit on one page.
- Write gradient units explicitly when you use absolute coordinates (`gradientUnits="userSpaceOnUse"`), otherwise
  use the default objectBoundingBox with x1/y1/x2/y2 or cx/cy/r in 0–1 or %.

## Check before you hand back
Open nothing in a browser. Instead re-read each file once against the forbidden list and confirm the root tag and
id prefixes. Report one line per icon: file name — what it shows.

## Factor colours (r, g, b in 0–1)
fiber 0.55 0.80 0.22 · plants 0.30 0.78 0.45 · legumes 0.85 0.62 0.35 · unprocessed 0.25 0.75 0.75 ·
protein / protein-spread 0.95 0.38 0.52 · post-workout 0.98 0.52 0.13 · macro-balance 0.98 0.72 0.20 ·
water 0.36 0.70 0.98 · regularity 0.62 0.52 0.98 · veg-fruit 0.30 0.78 0.45 · wholegrain 0.86 0.70 0.42 ·
omega3 0.40 0.66 0.92 · micros 0.72 0.56 0.95 · sugar 0.98 0.45 0.65 · salt 0.70 0.78 0.86 · satfat 0.98 0.75 0.30 ·
upf 0.93 0.36 0.27 · glucose-spike 0.98 0.55 0.20 · late-eating 0.70 0.62 1.00 · alcohol 0.80 0.35 0.55 ·
sensitivity 0.93 0.36 0.27 · processed-meat 0.93 0.36 0.27 · fried 0.98 0.55 0.20 ·
meals and search: Kaja green 0.55 0.80 0.22 / light 0.84 0.95 0.48; recipe 0.98 0.72 0.20; pantry 0.85 0.62 0.35.

## Non-Kaja set (mezo-r36n9.288.23)
33 more icons for the other pages, same style and rules, files `ikon-<name>.svg` (ids `ikon-<name>-…`), gallery
`nem-kaja-galeria.html` (120 and 34 pt). Generated from one script so every icon shares the shadow/gloss recipe;
area colours: alvás #6E5CF2/#B39EFF, terhelés #FA8521, regeneráció #21B880, natural colours otherwise. Shipped as
`Assets.xcassets/Ikon/kaja-ikon-<name>.imageset`, called with `art: "ikon-<name>"`. List and reuse rules: spec
§12.6 „Non-Kaja icons”.
