# Atlas Gleccser — saját grafikák (asset-jegyzék)

Kísérlet `mezo-r36n9.430`. Keret: a tulajdonos döntése szerint **legfeljebb 0,50 USD** (2026-12-13).
Elköltve: **0,108 USD** (12 kép × 0,009 USD). A fal.ai egyenleg a futás előtt és után pontosan ennyivel csökkent
(a futtató naplózza: `manifest/ledger.json`). Hátralévő keret: 0,392 USD.

## Hogyan készült

- **Futtató:** `scripts/fal.mjs` — a korábbi kreatív labor költségkorlátos futtatójának másolata 0,50 / 0,45 USD
  plafonnal; minden munkát lefoglal az ára alapján, mielőtt elküldené, és semmit nem próbál újra magától.
- **Modell:** `blackforestlabs/flux-3/klein/text-to-image`, 1024×1024 (1 megapixel), 0,009 USD / kép, PNG.
- **Kör 1** (`batches/kor-1.json`): hat tárgy, mindegyik két maggal (4301, 4302) → 12 jelölt (`raw/`, JPEG-ben tárolva).
- **Kivágás:** helyben, a Mac saját képfelismerőjével (Apple Vision, előtér-maszk) — fizetős háttéreltávolítás nélkül;
  a tárgy a négyzet 84 %-át tölti ki, középen, 600×600 átlátszó PNG.
- **Utasítások:** nincs bennük termék-, személy- vagy projektnév, sem egészségügyi adat.
- **Színmód:** egy kép mindkét módban működik (fehér porcelán, halvány jégkék máz); sötétben a tárgy alatti fényfolt,
  világosban a hideg árnyék adja a kontrasztot.
- **Tartalék:** ha egy kép hiányzik, a kit rajzolt porcelán gyöngyöt tesz a helyére ugyanabban a méretben.
- **Szabály:** az emberi alak díszítés, nem funkcionális izomtérkép (az izomterhelést az Edzés oldal rajzolt sávjai mutatják).

## Közös stílus-utasítás (minden tárgy eleje)

> Studio product photograph of one single small sculptural object made of glossy white porcelain with a very faint pale ice-blue glaze, smooth glazed surface with soft specular highlights, soft diffuse light from the upper left and a thin cool cyan rim light on the right edge. The object stands alone in the exact centre and fills about sixty percent of the frame. Plain pure white seamless background filling the whole frame, no floor line, no cast shadow, no text, no logo, no other objects. Calm, minimal, precise, high detail, three-quarter view.

## A kiválasztott tárgyak

| Kép | Hol | Jelölt | Modell · méret | Ár (USD) | Fájl |
|---|---|---|---|---|---|
| `gl-globe` | Ma — a pillantás-mondat mellett | `gl-globe-a` (mag 4301) | klein · 1024×1024 | 0.009 | `ios/BoopKit/Sources/BoopDesign/Resources/Gleccser.xcassets/gl-globe.imageset` (600×600 PNG, átlátszó) |
| `gl-pear` | Étel — a pillantás-mondat mellett | `gl-pear-b` (mag 4302) | klein · 1024×1024 | 0.009 | `ios/BoopKit/Sources/BoopDesign/Resources/Gleccser.xcassets/gl-pear.imageset` (600×600 PNG, átlátszó) |
| `gl-feather` | Napló — a négy bejelentkezés mondata mellett | `gl-feather-b` (mag 4302) | klein · 1024×1024 | 0.009 | `ios/BoopKit/Sources/BoopDesign/Resources/Gleccser.xcassets/gl-feather.imageset` (600×600 PNG, átlátszó) |
| `gl-kettlebell` | Edzés — a mai edzés neve mellett | `gl-kettlebell-a` (mag 4301) | klein · 1024×1024 | 0.009 | `ios/BoopKit/Sources/BoopDesign/Resources/Gleccser.xcassets/gl-kettlebell.imageset` (600×600 PNG, átlátszó) |
| `gl-torso-m` | Test — Egészségfigyelő, ha a profil neme férfi vagy nincs megadva | `gl-torso-m-a` (mag 4301) | klein · 1024×1024 | 0.009 | `ios/BoopKit/Sources/BoopDesign/Resources/Gleccser.xcassets/gl-torso-m.imageset` (600×600 PNG, átlátszó) |
| `gl-torso-f` | Test — Egészségfigyelő, ha a profil neme nő | `gl-torso-f-b` (mag 4302) | klein · 1024×1024 | 0.009 | `ios/BoopKit/Sources/BoopDesign/Resources/Gleccser.xcassets/gl-torso-f.imageset` (600×600 PNG, átlátszó) |

## Tárgy-utasítások (a stílus után)

- `gl-globe-a`: a small porcelain globe of the Earth on a slim curved porcelain stand, continents in very low relief, no lettering.
- `gl-pear-a`: a single ripe pear with a short stem and one small leaf, all in porcelain.
- `gl-feather-a`: a single long quill feather lying diagonally, delicate porcelain barbs.
- `gl-kettlebell-a`: a compact kettlebell with a rounded handle, porcelain.
- `gl-torso-m-a`: a classical sculpted athletic male torso bust, shoulders and chest only, no head, arms cut above the elbows, calm museum statue style.
- `gl-torso-f-a`: a classical sculpted athletic female torso bust wearing a smooth fitted sports top, shoulders and chest only, no head, arms cut above the elbows, calm museum statue style.

## Elvetett jelöltek

`gl-globe-b` (a talp túl nehéz), `gl-pear-a` (nagyobb levél, zajosabb körvonal), `gl-feather-a` (rojtos szár),
`gl-kettlebell-b` (lapos fogantyú), `gl-torso-m-b` (túl hangsúlyos hasizom), `gl-torso-f-a` (kevésbé tiszta vonal).
Mind a `raw/` mappában maradt.
