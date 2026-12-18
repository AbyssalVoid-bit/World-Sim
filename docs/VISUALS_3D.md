# The 3D world

WORLDSEED's map is a genuine 3D scene rendered by Godot 4.8 (GL Compatibility renderer, the
same renderer on Windows and on the web build). The old 2D drawing code is still present as
a fallback (`WorldMap.use_2d_fallback`) and as the overlay layer, but the normal view is the
3D world described here.

![3D settlement](screenshots/3d-settlement.png)

## How it is put together

- `WorldView3D` (`scripts/world3d/world_view_3d.gd`) is a `SubViewportContainer` added as a
  child of `WorldMap` and drawn behind the map overlay (`show_behind_parent`). It owns its
  `SubViewport`, `Camera3D`, sun, sky, fog, materials and world nodes.
- `WorldMap` keeps its pan/zoom/selection/overlay contract. The 3D camera is derived from
  `pan`, `zoom` and the viewport size by plain math (`_cam_state_for`), so projected screen
  positions, ground picking and the overlay all agree.
- One map pixel is one metre. World X = map x - map_w/2, Z = map y - map_h/2, Y = height.
- No external assets are used: every mesh is built in code by the kits in `scripts/world3d/`
  and coloured by four small shaders. The project stays self-contained and offline.

## Terrain (`terrain_kit.gd`, `shaders/terrain.gdshader`)

- A heightfield built from the real districts: elevation, biome, forest cover, temperature,
  rainfall, lakes and coast. Neighbouring district heights are blended with a Gaussian kernel
  (sigma 17 px) so borders never look like sharp coloured hexes.
- Elevation drives hills and mountain ridges from two value-noise octaves; town sites are
  flattened around each settlement.
- The coastline is warped with noise near the land/water boundary, so bays, points and
  shallow shelves curve organically instead of stepping along the region grid. Sand beaches
  appear near the waterline, rock and snowcap colours appear on high ground, and the sea floor
  darkens with depth.
- Every vertex stores biome colours plus the four nearest districts and their weights, so
  `apply_layer_colors` can blend the surface with any of the twelve map layers (political,
  climate, culture, religion, society, resources, ...). The Terrain layer shows the natural
  biome colours.
- Mesh density: High 4 m grid, Medium 5 m, Low 6.5 m (a standard world is 86k / 55k / 33k
  triangles; a large world is 128k / 82k / 49k triangles).
- Build is staged (`begin_build` -> `step_heights` -> `step_flatten` -> `step_vertices` ->
  `finish_mesh`) and `WorldView3D` runs it in ~6-7 ms slices per frame, so the game never
  stalls for the whole build. A 1 m noise-texture detail layer adds close-up grain in the
  shader.

## Water (`shaders/water.gdshader`)

One subdivided plane at sea level with an animated procedural shader: scrolling noise
normals, depth-tinted colour, a soft Fresnel sky reflection, moving sparkle and a gentle
alpha. Lakes and rivers come from the district data. Layers dim the sparkle so tinted land
reads clearly.

## Vegetation (`nature_kit.gd`, `shaders/world_lit.gdshader`)

- Four tree kinds - broadleaf, conifer, palm, acacia - each with two mesh variants and
  per-instance rotation, scale and colour tint, so forests contain many different trees.
  Kind weights follow the biome (pines in taiga, palms in rainforest, acacias in savanna,
  bare land in desert).
- Bushes (3 variants), rocks (3 variants), grass tufts and three flower colours follow
  forest cover, fertility and biome.
- Everything is drawn with `MultiMeshInstance3D` chunks (200 px cells) per kind and variant,
  with wind sway in the vertex shader, distance visibility ranges per quality preset, and
  shadows only on trees when shadows are enabled. A large world has about 13,500 instances
  in about 400 chunk batches on High.
- Settlement footprints and crop fields are kept clear of wild trees, bushes and grass.

## Settlements and architecture (`building_kit.gd`)

Every settlement is merged into **one mesh** (one draw call per town) and rebuilt only when
its signature changes (buildings, tier, population bracket, monuments, wealth, infrastructure,
specialisation). Contents follow the real settlement data:

- Plaza with paving rings and dirt paths; a roofed civic well (bigger with Waterworks);
  market stalls with striped awnings and goods when a market exists or the town is large.
- Houses from `_house`: stone plinth, plastered/timber-framed/stone/adobe/cloth walls by
  culture and tech tier, corner posts, braces, floor band and jettied upper storey, doors with
  lintels and steps, warm glowing windows with frames, shutters and flower boxes, gabled or
  hipped roofs with ridge caps, dormers and chimneys.
- Functional buildings each have their own silhouette and props: barns and granaries, mills
  with rotating sail meshes, bakeries, smithies and forges with glowing fire and smoke,
  kilns, sawmills, mines, quarries, lumber camps, greenhouses, workshops, warehouses, market
  halls, civic halls (library, school, council, hospital), temples with columns and gold
  finials, waterworks with arches and spouts, docks, walls and towers where the simulation
  has them, plus Great Work monuments.
- Crop fields (wheat, vegetables, orchard rows, pasture fences and livestock) are placed
  around the town according to the settlement's farms, with rows that follow the terrain.
- Props: barrels, crates, sacks, hay bales, carts, benches, lanterns, fences, signposts.
- Chimney and forge smoke uses `CPUParticles3D` with a soft round sprite (works on every
  renderer, including WebGL 2). At most two vents per settlement, only on Medium/High, and
  off with Reduced motion.
- Materials are vertex-coloured matte surfaces through the shared lit shader; windows, fires
  and gold carry a small emission glow.

## People and clothing (`character_kit.gd`, `shaders/character.gdshader`)

![3D town close-up](screenshots/3d-town-closeup.png)

- **Eight body silhouettes**: `tunic`, `dress`, `robe`, `coat`, `apron`, `armor`, `elder` and
  `child`. Each is a modeled human built from lofted limbs, hands, feet, a neck, a head with
  face structure (nose, brow, eye sockets, eyes, mouth line), hair styles and headwear. A
  tunic body is roughly 760 triangles; all eight variants together are 6,226 triangles.
- **Layered clothing**, not recolours: tunics with belts and collars, long dresses with
  aprons, robes with stoles and wide sleeves, long coats with lapels and capes, work aprons
  with tool loops, plate armour with pauldrons, helmet and tabard, elder robes with cloaks and
  staves, children with short tunics. Hats include straw hats, caps, hoods, wimples, veils,
  turbans, crowns, wide-brimmed hats, helmets and winter fur caps; hair includes short, long,
  braided, bun, shaved and bald with beards and moustaches; accessories include satchels,
  pouches, belts, necklaces, amulets, crutches and tools (hoes, hammers, spears, staves,
  axes, sickles, baskets, books).
- **Materials by palette**: geometry stores material slots and one palette strip texture
  (4096 x 1 px, up to 512 characters) holds eight colours per person: skin, two cloth
  colours, hair, accent metal/leather, dark (boots, belts, eyes), light cloth and hat/hood.
  One draw call per body shape renders every person in it.
- **Appearance rules** (`CharacterKit3D.appearance(citizen, civ, region)`): deterministic
  from the citizen's `look` seed, age, class, occupation, aspiration and role, and from the
  realm's culture style, religion, wealth/technology level and the local climate and biome.
  Farmers get earth-toned tunics, aprons and straw hats; artisans and merchants get coats,
  caps and richer cloth in trade towns; soldiers and guards get armour and helmets; priests
  and scholars get robes and stoles in the faith's colours; elders get grey hair, robes,
  cloaks and walking staves; children get short, brighter clothes; cold climates add coats,
  cloaks and fur hats; hot climates use lighter, shorter clothes and head wraps; wealthy
  civilisations add jewellery, sashes and finer trims. The same person always looks the same.
- **Animation** runs in the vertex shader from per-instance data `(phase, walk, palette,
  work)`: hips swing each leg, arms counter-swing, the tool arm rises and strikes while
  working, heads look around when idle, skirts, robes and cloaks sway, and the body bobs with
  each step. Near people walk and work at full rate; `Reduced motion` freezes them; distant
  views skip the crowd entirely. A large, grown world shows about 206 modeled people in 7
  draw calls; per-frame crowd update on the CPU is under 1 ms.
- **Living streets**: real, selectable citizens (up to six per settlement) keep their
  citizen id and persona, and extra townsfolk fill larger towns. All of them walk between
  houses, the plaza, workshops and farm fields, face the direction they walk, pause to work
  with tools in fields or at workshops, then walk on. Their positions snap to terrain height.
  Clicking a person still selects the real citizen; double-clicking follows them.

## Lighting, atmosphere and materials

- A warm directional sun (2-split directional shadows, 2048 shadow atlas on High) and a cool
  sky fill light; a procedural sky, sky-sourced ambient and reflection, filmic tonemapping,
  mobile-style glow (High only), depth fog with aerial perspective and gentle colour
  adjustments.
- The camera never sinks below the terrain surface when rotated or tilted.
- Shaders avoid plastic looks: high roughness, low specular, vertex-mottled albedo on terrain
  and vegetation.

## Camera and controls

- Angled perspective camera (36 degree FOV, near 1 m, far 3600 m). It looks steeper at the
  world overview (56 degrees) and lowers to 41 degrees as you zoom in, with zoom range from
  0.72x fit to 26x fit.
- Mouse wheel zooms toward the cursor using ground ray intersection; dragging pans; the
  anchor math keeps the point under the cursor fixed while zooming.
- **Q / E** rotate the camera (+/- 20 degrees); **Page Up / Page Down** tilt it; the HUD rail
  has rotate buttons too. **F** fits the map, **/** opens Find and moves the camera to a
  result, double-clicking a settlement, citizen or army focuses and zooms in on it.
- Citizens appear and animate from 3.0x fit; Close detail (fields, fences, props, smoke) from
  3.2x fit. Labels, territory outlines, army badges, tooltips and rings are drawn by the
  existing overlay in screen space, projected from 3D.

## Graphics settings and adaptive quality

- **Low**: 6.5 m terrain grid, 42% foliage, no grass or flowers, no shadows, no fog or glow,
  0.78 render scale, simpler towns with fewer houses, no smoke.
- **Medium**: 5 m terrain, 72% foliage, 1024 shadows, 0.9 render scale.
- **High**: 4 m terrain, full foliage, 2048 shadows, glow, fog, 1.0 render scale.
- **Custom**: separate **Shadows**, **Foliage density** (20-100%), **3D render scale**
  (55-100%), **Rich citizens** (extra townsfolk and detail) and **Automatic performance**
  toggles, all saved with the other settings.
- **Adaptive governor** (on by default, never on Low): it averages real frame time over one
  second. If average frame time stays above 20.5 ms (under ~49 FPS) for two windows in a row
  it sheds load in order: 3D render scale down by 0.08 steps to 0.55, then shadows off, then
  foliage density down. When frames stay faster than 12.5 ms (over 80 FPS) it restores the
  same steps in reverse. The simulation never changes with it.
- **Distance detail**: trees, bushes, rocks and grass have `visibility_range_end` per quality
  (for example trees 2200 / 1500 / 1000 m, grass 150 / 110 / 70 m) and per-chunk culling
  boxes; the crowd only updates when citizens are visible.
- Frame-rate independence: simulation months advance from elapsed time in `Main`, not from
  render frames; the 3D view only reacts to simulation data through `sync_world`.

## Responsiveness

- Terrain, vegetation, settlements and people are built over successive frames (terrain in
  6-7 ms slices, two towns per frame, one settlement rebuild per frame, crowds rebuilt once
  after all towns have their anchors).
- Settlement rebuilds: 40 towns took 171 ms total, worst single town 12.6 ms on the test VM.
- Saves, loads and the simulation are unchanged from the previous pass.

## What was verified, and how

There is no hardware GPU or display in the cloud VM, so no real FPS measurement on the
target Iris Xe laptop was possible, and that is not claimed. What was done:

1. **Headless correctness suite** `tests/world3d_smoke.gd` (Godot 4.8 headless): projection
   round trips, ground ray error under 0.03 px, zero zoom-anchor drift, citizen, building and
   region picking, click-to-inspect, camera rotation round trip, crowd walk and work poses,
   all map layers, Low/Medium/High/Custom presets, settings UI labels, and 36 months of world
   growth with crowd and town rebuilds. Result: PASS.
2. **CPU benchmark** `tests/perf_3d_probe.gd`: see `docs/PERF_REPORT.md`.
3. **Real rendering in headless Chromium with software WebGL 2 (SwiftShader)** on the rebuilt
   web export at 1440 x 900: the title backdrop, a new world, Find focus, mouse-wheel zoom,
   close town views and camera rotation with Q/E. No script or shader errors. Screenshots
   saved as `docs/screenshots/3d-title.png`, `3d-settlement.png` and `3d-town-closeup.png`.
   At 1-3 FPS under the software rasterizer these screenshots are a paint check, not a
   performance measurement.
4. **Existing suites** after the 3D changes: `tests/run_tests.gd -- --no-soak` (914 passed),
   `tests/deep_sim_tests.gd` (233 passed), `tests/ui_smoke.gd` and `tests/ui_god_smoke.gd`
   (0 errors each).

The first browser check caught three real bugs that the headless tests could not see, all
fixed and re-checked in the browser:

- **Black trees and people**: Godot 4.8 Compatibility renders mesh vertex colours black on a
  `MultiMesh` that uses custom data without instance colours (godotengine/godot#125906). The
  vegetation and character MultiMeshes now enable instance colours with white, which leaves
  vertex colours intact.
- **Well at the world origin**: the civic well was placed relative to the map origin instead
  of its town. Fixed and confirmed in the software raster preview and the browser.
- **Grid-shaped coastlines**: the heightfield clamped land to a flat shelf, so shorelines
  followed grid cells in right-angle steps. Coast weights are now warped with noise near the
  shore, giving curved beaches.

## Known limitations

- **No hardware GPU here**: frame rate on the target laptop and on real Windows PCs was not
  measured. The design targets it (low batch counts, one mesh per town, palette crowds,
  render-scale governor, distance culling), but 60 FPS remains a goal to confirm on hardware.
- The screenshots in this document come from software WebGL 2; shadows, glow and fog may
  look somewhat different on real GPUs.
- The title backdrop build takes about 60 frame slices; on a software rasterizer (1-3 FPS)
  the backdrop appears after tens of seconds, while on a normal GPU it is about one second.
- Terrain is 4-6.5 m resolution; very close to the ground individual grid faces can be seen.
- Characters are stylised, low-poly humans with painted materials, not photorealistic people;
  faces are modeled in geometry but have no textures or facial animation.
- Water is a shader approximation without real reflections or shore foam meshes.
- Buildings are merged per settlement, so they do not have individual damage states or
  interior views; change comes from rebuilding the town when its simulation data changes.
- The Fallback 2D renderer remains for `use_2d_fallback` but is no longer the default.
