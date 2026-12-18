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
- Build is staged (`begin_build` -> `step_heights` -> `step_flatten` -> `step_rivers` ->
  `step_vertices` -> `finish_mesh`) and `WorldView3D` runs it in ~6-7 ms slices per frame, so
  the game never stalls for the whole build. A 1 m noise-texture detail layer adds close-up
  grain in the shader. Heights are kept three times: raw (before town flattening), flat
  (after flattening, before rivers) and final (after river carving), plus a per-cell
  `river_mask`.
- **Rivers:** every river district from the simulation draws a carved water channel. A curve
  runs from the district centre to the centre of its `flow_to` district, with the same bend
  as the legacy 2D map; a district with no flow target falls back to the first neighbouring
  non-lake sea district, or pools at its centre. The terrain is cut along the curve: the bed
  lies 2.2 m below the local flat ground inside a 3.8 m core, easing back to the bank over
  9.5 m, and a water ribbon 3.4 m wide sits 0.5 m above the bed, using a copy of the sea
  water shader. Carved cells get a gravel colour in the terrain vertex colours and no
  vegetation. Town sites stay dry: the channel fades out inside the flattened town footprint
  and resumes beyond it. A river mesh holds all ribbon strips (12 quad segments and 13
  points per river curve; 52 districts and 1,200 triangles on the large test world). The
  simulation data is not changed.
- **Live refresh after God Mode edits:** `GodMode.terraform` calls
  `WorldState.invalidate_terrain(rid)`, which bumps a terrain revision and lists the edited
  district. `WorldView3D` polls that revision every frame (also while the God Mode window
  pauses the world) and starts a patch with `TerrainKit3D.begin_patch`. A patch recomputes
  only the height rows and columns whose Gaussian blend samples an edited district (40 m
  cutoff plus a margin), flattens any town site that overlaps it again from the raw heights,
  rebuilds the river curves and their ribbon mesh, and then recomputes those vertices,
  normals, colours and the carved river bed in `step_patch` (4.2 ms slices) and uploads the
  terrain and river meshes in `finish_patch`. A patch also widens its recomputed rows to the
  river carve reach around every flow target that touches the edited district. On the large
  50 x 30 test world one district next to towns touches 2,280 of 64,584 vertex cells (676
  height cells) and 3 towns: `begin_patch` took 0.1 ms, then `step_patch` took 14 ms over
  three slices (longest 4.0 ms), with the mesh upload in its own final slice. A Carve River
  edit took 0.1 ms in `begin_patch` and 10 ms over two slices (longest 6.0 ms, the upload
  slice). The view then rebuilds the touched towns one per frame, refreshes vegetation on the
  new ground (which skips river channels) in 3.5 ms slices (19,706 instances in 491 chunks
  over 55 slices, longest 4.0 ms, in 199 ms total on the grown large world), reapplies the
  active map layer in the same surface upload and drops its cached camera target so picking
  and the camera use the new heights. During a multi-frame patch, picking, the camera and the
  crowd keep using the pre-patch heights until the new mesh uploads. Development checks and
  `tests/world3d_smoke.gd` compared patched terrain with a fresh full rebuild after sinking a
  bay, raising land, lifting mountains, carving a river, flooding a river district and
  carving a river through a town site: heights, vertices, colours, river mask and river
  ribbon vertices matched exactly (0.0 difference).

## Water (`shaders/water.gdshader`)

One subdivided sea plane at sea level plus one river ribbon mesh (`river_node`, own copy of
the water shader) use the same animated procedural water: scrolling noise normals,
depth-tinted colour, a soft Fresnel sky reflection, moving sparkle and a gentle alpha. The
sea plane fills the sea and every part of the heightfield below sea level (lakes, bays);
the river ribbon sits at local bed height along each river district's curve (see Rivers
above), so highland channels carry water above sea level while lowland channels sit just
below the bank and blend with the sea plane where the bed falls below sea level. Ribbon
triangles are wound clockwise seen from above (Godot front faces) with upward normals, so
`cull_back` keeps the water visible from the overhead camera. Both water materials share
one factory and follow the same layer sparkle and `time_scale` (`Reduced motion` stops their
animation); layers dim the sparkle so tinted land reads clearly.

## Vegetation (`nature_kit.gd`, `shaders/world_lit.gdshader`)

- Four tree kinds - broadleaf, conifer, palm, acacia - each with two mesh variants and
  per-instance rotation, scale and colour tint, so forests contain many different trees.
  Kind weights follow the biome (pines in taiga, palms in rainforest, acacias in savanna,
  bare land in desert).
- Bushes (3 variants), rocks (3 variants), grass tufts and three flower colours follow
  forest cover, fertility and biome.
- Everything is drawn with `MultiMeshInstance3D` chunks (200 px cells) per kind and variant,
  with wind sway in the vertex shader, distance visibility ranges per quality preset, and
  shadows only on full trees when shadows are enabled. A large world has 19,256
  vegetation instances in the first build and 19,706 after 60 years of forest growth, in 491
  chunk batches on High; river channels get no vegetation.
- **Tree level of detail:** every chunk also holds a second MultiMesh of cheap tree meshes
  (`NatureKit3D.tree_lod_mesh`: 24 triangles for broadleaf, 42 for conifer, 12 for palm and
  acacia, against 153-233 triangles for the full trees). Full trees are shown within 320 m
  of the camera; beyond that they are hidden and the low-detail trees of the same chunk take
  their place up to 1,500 / 1,100 / 750 m (High / Medium / Low). At the world overview only
  the low-detail trees are drawn, which cuts the tree triangle count by roughly four to
  thirteen times depending on kind.
- Bushes and rocks are shown up to 360 / 300 / 230 m and grass and flowers up to 150 / 110 /
  70 m (High / Medium / Low); grass and flowers do not exist on Low.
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
  axes, sickles, baskets, books). The exact styles the code builds are: hats `straw`, `cap`,
  `scholar` (wide-brimmed scholar hat), `merchant` (tall brimmed hat), `helmet`, `hood`,
  `scarf` (head wrap) and `crown`; hair `short`, `long`, `bun`, `topknot`, `braid` and
  `bald`; full beards on scholars, officers and elders; and per-variant tools and a walking
  staff for elders.
- **Head presets:** each of the eight body shapes has 3-4 head presets (`CharacterKit3D.HEADS`,
  30 in total): `[hair, hat, beard]`. Examples: tunic (`short` + straw, `short` + cap, `short`
  + hood, `bald` + scarf), dress (`long` + scarf, `braid` + cap, `bun` + straw, `long` +
  hood), robe (scholar hat, hooded bearded scholar, braid + scarf, topknot), coat (merchant
  hat, long hair + cap, hooded, crown for rulers), armor (helmet with or without beard, bald
  + helmet), elder (hood, cap or scarf with a grey beard), child (cap, straw or scarf). The
  preset follows role first (rulers wear the crown), then climate (cold regions prefer hoods
  and wraps, hot regions light hats, scarves or bare heads) and otherwise a seeded pick, so
  a town mixes many heads instead of cloning one per silhouette.
- **Materials by palette**: geometry stores material slots and one palette strip texture
  (4096 x 1 px) holds eight colours per person: skin, two cloth colours, hair, accent
  metal/leather, dark (boots, belts, eyes), light cloth and hat/hood. The strip holds up to
  512 entries; in a world with more palette entries, later people reuse the nearest entry,
  so a few people share a colour set. People are grouped into one MultiMesh per
  (body shape, head preset) bucket, so a large grown world shows about 206 modeled people
  in 24 draw calls (earlier 7 when every silhouette had one fixed head).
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
  views skip the crowd entirely. A large, grown world shows about 206 modeled people in 24
  draw calls; per-frame crowd update on the CPU is under 1 ms.
- **Living streets**: real, selectable citizens (the 2–6 core citizens plus up to 8 household
  members per settlement, 14 at most) keep their citizen id and deep life data, and extra
  townsfolk fill larger towns. Real citizens follow their simulated six-part daily routine:
  dawn at home, morning and afternoon at work, midday rest at home, evening at the square or a
  social place, and night at home, with seasonal work places such as fields. All people walk
  between houses, the plaza, workshops and farm fields, face the direction they walk, pause to
  work with tools in fields or at workshops, then walk on. Their positions snap to terrain
  height. Clicking a person still selects the real citizen; double-clicking follows them, and
  dead citizens are removed from the living crowd.

## Lighting, atmosphere and materials

- A warm directional sun (2-split directional shadows; directional shadow atlas 2048 px on
  High and Custom with shadows, 1024 px on Medium, 512 px and disabled on Low) and a cool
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
- **Medium**: 5 m terrain, 72% foliage, 1024 px shadow atlas, 0.9 render scale.
- **High**: 4 m terrain, full foliage, 2048 px shadow atlas, glow, fog, 1.0 render scale.
- **Custom**: separate **Shadows**, **Foliage density** (Light 42%, Medium 72%, Full 100%),
  **3D render scale** (Fast 78%, Balanced 90%, Full 100%), **Rich citizens** (extra townsfolk
  and detail) and **Automatic performance scaling** switches, saved with the other settings.
  Every change is saved at once. Render scale, shadows, fog, glow, foliage density, rich
  citizens, smoke for vents already built and wind/motion switches apply immediately. Terrain
  grid detail and town detail (house count and smoke vents) are read when a world is built,
  so a preset change reaches them the next time a world is loaded or started.
- **Adaptive governor** (on by default, never on Low): it averages real frame time over one
  second. If average frame time stays above 20.5 ms (under ~49 FPS) for two windows in a row
  it sheds load in order: 3D render scale down by 0.08 steps to 0.55, then directional
  shadows off. When frames stay faster than 12.5 ms (over 80 FPS) for three windows it
  restores the same two steps in reverse (shadows, then render scale). Foliage is never
  changed by the governor while a world is running. The simulation never changes with it.
- **Distance detail:** full trees within 320 m, low-detail trees up to 1,500 / 1,100 / 750 m,
  bushes and rocks up to 360 / 300 / 230 m and grass and flowers up to 150 / 110 / 70 m
  (High / Medium / Low) through `visibility_range_begin` / `visibility_range_end` and
  per-chunk culling boxes; the crowd only updates when citizens are visible.
- `Reduced motion` stops wind, water animation, mill sails, cloud drift and smoke emission
  and freezes crowd walking. `Clouds and drifting weather` is a legacy 2D-map option and has
  no effect on the 3D scene.
- Frame-rate independence: simulation months advance from elapsed time in `Main`, not from
  render frames; the 3D view only reacts to simulation data through `sync_world`.

## Responsiveness

- Terrain, vegetation, settlements and people are built over successive frames (terrain in
  6-7 ms slices, two towns per frame, one settlement rebuild per frame, crowds rebuilt once
  after all towns have their anchors).
- Settlement rebuilds: 40 towns took about 100-150 ms total, worst single town 6-9 ms, in
  probe runs on the test VM.
- God Mode terrain edits refresh in place: on the large test world `begin_patch` takes
  0.1 ms and the heightfield patch takes 14 ms over three slices (longest 4.0 ms, with the
  upload in its own slice), touched towns rebuild one per frame, and the vegetation refresh
  runs in 3.5 ms slices (199 ms total over 55 slices for 19,706 instances on the grown large
  test world, longest slice 4.0 ms). A Carve River edit took 0.1 ms begin plus 10 ms over two
  slices (longest 6.0 ms, the upload slice).
- A large High terrain build costs about 416 ms in the probe run; the river stage is 39 ms
  of that, still split into 6-7 ms frame slices.
- Saves, loads and the simulation are unchanged from the previous pass.

## What was verified, and how

There is no hardware GPU or display in the cloud VM, so no real FPS measurement on the
target Iris Xe laptop was possible, and that is not claimed. What was done:

1. **Headless correctness suite** `tests/world3d_smoke.gd` (Godot 4.8 headless): projection
   round trips, ground ray error under 0.03 px, zero zoom-anchor drift, citizen, building and
   region picking, click-to-inspect, camera rotation round trip, crowd walk and work poses,
   all map layers, Low/Medium/High/Custom presets, settings UI labels, and 36 months of world
   growth with crowd and town rebuilds. River checks: the small test world draws its 16
   river districts (372 ribbon triangles), a carved channel lowers the ground 2.26 m below
   the bank, and every ribbon triangle is a clockwise-from-above front face with an upward
   normal; it sinks a free district, raises a sea district, edits a town district
   (re-flattening the site and rebuilding the town mesh), runs two chained edits on the
   political layer, carves a river (`Carve River`: a new curve, channel and ribbon appear in
   place) and floods a river district, checking that the 3D heightfield, mesh vertices,
   colours, vegetation, active layer tint, ground picking and far terrain respond correctly
   in place and that a river district with a town keeps its town centre dry. It also
   compares a patched terrain with river carve, flood removal and a river carved through a
   town site against a fresh full rebuild: vertices, colours, river mask and ribbon vertices
   match exactly. `tests/ui_god_smoke.gd` presses Raise Mountains, Grow Forest and Carve River
   in the open God Mode window (time paused, political layer active) and checks that the 3D
   terrain height rises, a channel with strength 1.0 is carved and the river curve and water
   mesh grow. Result: PASS.
2. **CPU benchmark** `tests/perf_3d_probe.gd`: see `docs/PERF_REPORT.md`.
3. **Real rendering in headless Chromium with software WebGL 2 (SwiftShader)** on the rebuilt
   web export at 1440 x 900: the title backdrop, a new world, Find focus, mouse-wheel zoom,
   close town views and camera rotation with Q/E. No script or shader errors. Screenshots
   saved as `docs/screenshots/3d-title.png`, `3d-settlement.png` and `3d-town-closeup.png`.
   At 1-3 FPS under the software rasterizer these screenshots are a paint check, not a
   performance measurement. Those screenshots predate the river channels: the 3D rivers
   added in this pass have headless geometry and mesh checks only, because this VM has no
   display or browser; a rendered look at the channels on hardware or in the web export is
   still open. An internal audit caught that the first ribbon winding was back-facing for
   `cull_back`; the strip and pool triangles were reversed, and the smoke test now enforces
   the clockwise-from-above front-face winding and upward normals.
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

## 2026-12-18 deep citizen pass

Household members now join core citizens in the 3D crowd and in map picking, hover, selection
and follow. Real citizens use their scheduled routine places and six day phases instead of only
random wandering; character signatures include both rosters, occupation, class and age bucket.
`tests/world3d_smoke.gd` returns `world3d_smoke: PASS`, `tests/ui_smoke.gd` and
`tests/ui_god_smoke.gd` exit with 0 errors, and the preview browser pass is recorded in
`docs/PLAYTESTING.md` section 14. No hardware GPU FPS was measured.

## Known limitations

- **No hardware GPU here**: frame rate on the target laptop and on real Windows PCs was not
  measured. The design targets it (low batch counts, one mesh per town, palette crowds,
  tree level of detail, render-scale governor, distance culling), but 60 FPS remains a goal
  to confirm on hardware.
- **Rivers are district-to-district curves, not a water simulation**: each river district
  draws one bent curve from its centre to its flow target's centre (a centre pool when it
  has no target, or a neighbouring sea district); the terrain around it is carved to a
  2.2 m deep bed with a 3.4 m water ribbon 0.5 m above the bed. Town sites stay dry, so a
  river fades out inside a town footprint and resumes beyond it. There is no flow animation,
  foam, bridge model or erosion; the ribbon shares the sea water shader, and where a channel
  bed falls below sea level the sea plane covers the same water.
- **God Mode terrain edits** refresh the 3D view in place: the districts whose blend samples
  an edited district (and the river curves that touch it) are recomputed in staged slices,
  overlapping town sites are flattened again and rebuilt, river channels and the ribbon mesh
  are rebuilt, and vegetation is scattered again on the new ground in staged slices (199 ms
  total, longest slice 4.0 ms on the grown large test world in the headless VM). The
  vegetation refresh replaces all vegetation chunks over about 55 frames, so new plants
  appear in waves rather than all in one frame. A raised district becomes hills or mountains,
  a sunk one becomes sea, and carving a river draws a channel with a water ribbon between
  district centres. Ownership changes repaint the 3D terrain only when the layer is
  re-applied (layer buttons do this; a God Mode ownership change alone does not repaint the
  3D terrain immediately).
- **Palette limit**: 512 palette entries on the 4096 px strip; in very large worlds a few
  people beyond that share the nearest entry.
- **Live preset changes**: terrain grid detail and town detail use the preset that was active
  when the world or town was built (see Graphics settings above).
- **Smoke** appears only on Medium, High and Custom towns and is off with `Reduced motion`.
- `Animated citizens` hides the 3D crowd; `Clouds and drifting weather` applies to the legacy
  2D map only.
- The screenshots in this document come from software WebGL 2; shadows, glow and fog may
  look somewhat different on real GPUs.
- The title backdrop build takes about 40-65 frame slices depending on VM load; on a
  software rasterizer (1-3 FPS) the backdrop appears after tens of seconds, while on a normal
  GPU it is about one second.
- Terrain is 4-6.5 m resolution; very close to the ground individual grid faces can be seen.
- Characters are stylised, low-poly humans with painted materials, not photorealistic people;
  faces are modeled in geometry but have no textures or facial animation.
- Water is a shader approximation without real reflections or shore foam meshes.
- Buildings are merged per settlement, so they do not have individual damage states or
  interior views; change comes from rebuilding the town when its simulation data changes.
- The Fallback 2D renderer remains for `use_2d_fallback` but is no longer the default.
