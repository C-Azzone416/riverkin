# Riverkin · a warm place to return to

Original pixel-art direction for the first phone proof of concept. Aunt Sylvie
gives the family her old inn, garden, and guestbook. The first shared choice is
**restore the garden OR repair the crossing**. The other project stays available;
there is no failure, decay, deadline, or lost opportunity. The both-done study is
the later possibility, not the first choice.

The mood is a quiet mountain-and-river village, with an inviting terracotta inn,
rounded trees, warm timber, and space to breathe. Japanese Rural Life Adventure
and Stardew Valley are mood references only. No sprites, layouts, palettes, or
other assets were taken from either game. All shapes here are authored in the
included drawing script. No external images, fonts, models, or packages are used.

## Phone samples

Each scene is **180 × 320 logical pixels**, exported at **2× integer scale** to
**360 × 640 PNG pixels**. Inspect singles at 360 CSS pixels wide / 100% image size,
without smoothing. This is a portrait art study, not an implemented game screen.
There is no embedded text or control overlay obscuring the state changes.

| Before · both projects available | Garden restored · crossing remains available |
| --- | --- |
| ![Quiet lawn, inn, two avatars, and uninterrupted river](before.png) | ![Staggered soil beds, leafy greens, tall flowers, and low squash vines replace the lawn](garden-restored.png) |

| Crossing repaired · garden remains available | Both done · later possibility |
| --- | --- |
| ![An amber timber bridge reaches a far-bank path that turns upward within the scene](crossing-repaired.png) | ![The ground garden and complete river crossing together](both-done.png) |

The side-by-side is **368 × 320 logical pixels at 2×**, or **736 × 640 PNG pixels**:
before on the left, both done on the right, with an 8-logical-pixel neutral gutter.
Use the individual images for phone-size judgments; a narrow Markdown table can
shrink the pair.

![Before and both done, side by side](before-after.png)

## Palette and light

The complete, fixed **35-color palette** is `PALETTE` in [generate.py](generate.py)
(cloud and cream share one color).
There is no random texture, antialiasing, transparency, or gradient interpolation.

| Role | Swatches | Direction |
| --- | --- | --- |
| Warm air and cloud | `#f3dfb4` `#fff0ce` | Cream daylight, never stark white |
| Mountain layers | `#b6c3a0` `#8fa68a` `#738c76` | Muted distance, lower contrast |
| Grass and foliage | `#a9bd79` `#bfd18b` `#819d68` `#3e6854` `#62875b` `#8faa63` | Connected color masses, a shaded underside |
| River | `#477f87` `#69a5a5` `#a5d1bd` | One readable teal ribbon, sparse long ripples |
| Path and bank | `#d3ca91` `#e7d3a0` `#f2dfb3` | Light paths separate feet from terrain |
| Timber and contour | `#493d3b` `#725043` `#a27351` `#c99a67` | Warm outlines, darker lower faces |
| Plaster and roof | `#f0d6a2` `#d8b880` `#985146` `#c26c4b` `#df925e` | The inn is the warm anchor |
| Glass, lamplight, soil, flowers | `#537278` `#f8c875` `#8f664c` `#e7a44d` `#ae5c67` | A few broad accents |
| Cosmetic avatars | `#cf946b` `#98694f` `#6fabb0` `#d68c82` | Two skin tones, teal and rose clothes |

## Pixel scale, angle, and readability

- Use a shallow top-down, slightly angled view: visible roofs and ground planes,
  short front walls, and small lower-right ground shadows. The mountains are a
  scenic horizon; this is an art composition rather than a camera specification.
- Work on the 180 × 320 grid. Export with nearest-neighbor integer replication;
  keep display dimensions at integer multiples whenever possible. Keep contact
  shadows and contours 1–3 logical pixels thick.
- Notice the change before reading: the garden changes from an open light oval
  into three staggered earth plots with broad green/amber planting and a small
  leafy shade trellis. Exposed soil, skewed footprints, and wide pale walking gaps
  establish ground beds. Low leafy greens, taller flowers, and a sprawling squash
  vine have different silhouettes; avoid repeated horizontal tiers or tall timber
  fronts that can read as shelving.
- The crossing changes uninterrupted teal water into a wide amber bridge with
  rails and cloth flags. The complete far-bank landing has a path turning upward
  to a rounded lookout inside the scene. The outermost bridge post ends at logical
  x=152, leaving 27 logical pixels of visible bank before the right frame edge.
  Both choices change a large silhouette as well as color.
- Keep foliage and crops in broad connected groups. No speckle, seed fields,
  honeycombs, clustered holes, or noisy tile textures. Detail comes from planes,
  roof courses, timber, window frames, shadows, and the open porch guestbook.
- The starting garden is a mown lawn with a bench. The two river banks are grassy
  lookouts, not broken bridge ends. Avoid rubble, wilt, cracks, or failure cues.
- Cosmetic test avatars **Miroo** (teal shirt, straw hat) and **Velli** (rose shirt,
  dark tied hair) have identical scale and capabilities. Names are invented test
  labels. Both figures retain hands, two separate boots, and ground contact.
- Keep the full silhouette of props and characters within the scene. Natural
  terrain may continue beyond the viewport; roofs, crowns, benches, signs,
  lanterns, bridge ends, hands, and feet must not terminate at a frame edge.
  Natural occlusion by another object is allowed. There are no animals in this
  study; any future animal must have anatomically appropriate visible feet.
- Reserve calm space for future touch controls. These images establish art only;
  they do not demonstrate touch targets, accessibility, animation, or navigation.

## Reproduce

From the repository root, using an already available Python 3:

```sh
python3 docs/art/generate.py
```

The script uses only `pathlib`, `struct`, and `zlib` from the Python standard
library. It writes the five adjacent PNGs, uses a fixed palette and deterministic
coordinates, and performs exact 2× replication. No installation, downloads, cache
files, or external services are required.

## Review limits

All five final PNGs were opened and visually inspected in the image viewer at
their native exported dimensions, including the side-by-side. Regeneration and
PNG structure / palette / integer-scale / state-isolation checks were run. The
garden and bridge changes are immediately visible in that viewer. This has **not
been viewed on a real phone** or tested with players. An independent review of the
first version identified a shelving-like garden and a bridge too close to the
frame. These images revise both: ground plots replace the tiers, and the bridge
ends on a visible far bank with an inward-turning path. Independent re-review and
real-device acceptance remain pending.

The scene is still deliberately simple: the garden species are stylized (leafy
greens, flowers, and squash) rather than botanically detailed, the guestbook is a
small silhouette, and the scenic mountain horizon needs a camera decision before
gameplay work.
Future UI may cover important shapes, so repeat the phone-size check when controls
exist. These samples are direction studies, not a finished tile set.
