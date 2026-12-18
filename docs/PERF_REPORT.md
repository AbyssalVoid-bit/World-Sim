# Performance report: CPU threads, caches, and GPU-friendly rendering

Measured on Godot 4.8 Stable, Linux shared VM (AMD Ryzen 7 3800X, 4 logical cores visible,
8 GB RAM, headless for simulation benchmarks). The baseline is commit `f80bf50` (the build
before this pass), run from a clean `git worktree` with the same benchmark script and seeds.
Every benchmark ran with real monthly simulation, no skipped systems, and fixed seeds.

## What was slow

The built-in profiler (`scripts/simulation/sim_profiler.gd`, off by default) and the
per-system timings identified these main costs around years 100–102 of a standard world:

1. **Economy (about 43% of a month):** per-settlement production, service calculations,
   trade partner reachability recomputed from scratch, and a trade scan that rescanned all
   settlements for every good.
2. **Civilization AI (about 11%):** the quarterly building scan called `can_build` and
   rebuilt land-reach distances and two-ring region sets repeatedly, and built unused
   explanation strings for every candidate.
3. **Population (about 5%):** every settlement recomputed identical realm-level
   satisfaction terms and reallocated class dictionaries every month.
4. **Diplomacy, armies, and annual systems:** full border scans, dictionary-heavy
   context lookups, and ordered-pair reason strings allocated every month.
5. **Rendering and UI:** the live map layer rebuilt label strings, style boxes, text
   layouts, and route geometry on every 20 Hz redraw. The HUD restyled its buttons every
   month, and the map re-sorted settlement labels on every draw.

## What changed

- **Real CPU worker threads (`scripts/simulation/parallel_pool.gd`):** independent settlement
  production, population needs/demography, and AI building scans run on persistent-free
  per-phase `Thread` chunks plus the main thread. Results merge in the original settlement
  and recipe order. Web builds (which have thread support disabled) and single-core machines
  fall back to the sequential path automatically.
- **Exact-order arithmetic:** the parallel economy records each supply/demand addition as an
  ordered operation and replays it on the main thread, so floating-point rounding is
  bit-identical to sequential execution and to the baseline (verified by hashing the full
  serialized world after each month for 100 years, standard seed 4242, with threads on).
- **Metadata and plan caches:** static building/resource metadata tables in `GameData`;
  per-settlement building plans (service sums, upkeep, recipes) invalidated by a building
  revision counter; cached border counts, reach distances, two-ring sets, and land-distance
  tables, all invalidated on ownership or building changes.
- **Trade:** one scan over settlements per good, sorted compact buyer/seller arrays, integer
  pair keys, cached partners with a quantized reachability signature, and parallelizable
  production. Trade rules, prices, routes, and arithmetic order are unchanged.
- **AI and construction:** cached cost goods and reach sets, quiet build checks, lazy
  explanation strings, and an AI candidate scan that computes scores in parallel and replays
  the winning candidate, public works, and RNG draws in the original order.
- **Smaller hot-loop fixes:** in-place faction updates, cheaper class spread, integer
  diplomacy keys, cached diplomacy/border contexts, and in-place needs maps.
- **Rendering and UI:** the static map is already baked once into a GPU texture through
  GL Compatibility/WebGL 2. On top of that, the live layer now reuses cached label text and
  sizes, style boxes, measured text widths, route geometry, settlement ranking, and a shared
  ellipse mesh (`draw_set_transform` instead of rebuilding polygons). The HUD skips unchanged
  text and restyles buttons only when their state changes, and the total population is cached
  per simulation tick. Graphics quality settings and all visual elements are unchanged.

## Automated benchmark

`tests/perf_bench.gd` is a permanent headless benchmark. It measures real wall time per
month, worst month, static memory, and world entity counts. Run it with:

```bash
godot --headless --path . --script res://tests/perf_bench.gd
# Or select scenarios / write JSON:
godot --headless --path . --script res://tests/perf_bench.gd -- \
  --only=plus_1_month,plus_1_year,plus_10_years,plus_100_years \
  --out=/tmp/worldseed_perf.json
```

The full run also includes `large_population` (100-year warm-up, then 10 timed years),
`many_civs` (64x42 map, 9 civilizations), `large_history` (100-year world with about 1,950
events before the timed run), and `plus_1000_years` (12,000 months, small map, seed 4242).
The 1,000-year single run takes about 2.5 minutes on this VM.

### Results

| Scenario | Baseline ms/month | New ms/month | Speedup | Baseline worst month | New worst month |
|---|---:|---:|---:|---:|---:|
| +1 Month | 9.02 | 6.21 | 1.45x | 9.02 | 6.21 |
| +1 Year | 9.11 | 5.55 | 1.64x | 17.61 | 10.59 |
| +10 Years | 8.42 | 5.92 | 1.42x | 20.14 | 17.45 |
| +100 Years (standard, 1200 months) | 25.24 | 15.25 | 1.66x | 110.57 | 87.31 |
| Large population (4,188 → 4,665, 10 years) | 41.28 | 19.90 | 2.07x | 94.14 | 73.62 |
| Many civilizations (64x42, 9 civs) | 45.00 | 13.11 | 3.43x | 304.49 | 58.70 |
| Large history (2,003 events, 24 months) | 33.76 | 20.52 | 1.65x | 71.08 | 43.72 |
| +1,000 Years (small, 12,000 months, 140,276 pop) | 27.29 | 13.26 | 2.06x | 127.51 | 62.26 |

Baseline and new worlds match exactly in population, settlement, event, and route counts
at the end of every timed scenario, including the 1,000-year world (140,276 people, 8,863
events, 35 settlements, 241 routes, 2 surviving realms). Raw JSON results are stored in
`docs/perf_baseline_f80bf50.json` and `docs/perf_after.json`. Memory stayed flat in timed runs (static memory change
between -17 MB and +1.5 MB); the 1,000-year world had 8,863 events, 2 living civilizations,
35 settlements, and about 39 MB static memory growth over 12,000 months.

Worst months are annual settlement bookkeeping months, not random stalls in ordinary months.

## Rendering and interface check

The web export was rebuilt and checked in headless Chromium with Playwright at 1440x900.
The VM has no hardware GPU, so Chromium uses SwiftShader (software WebGL 2). Frame rate
numbers there are therefore a software-rasterizer floor, not a hardware GPU measurement:
title screen 13.8 FPS, live map 7.9 FPS (4.5–7.9 across repeated runs), paused map 8.1 FPS.
The title screen is the
heaviest relative map view because it redraws the whole backdrop page; this shows that the
software rasterizer itself is the limit in this VM. No page or script errors occurred, the
earlier `Thread must have been started` errors disappeared after the web fallback, and the
+10 Years step advanced the world from Year 1 to Year 11, updated the inspector and toast,
and produced clean screenshots. Hardware GPU performance was not tested in this VM. These
numbers come from the 2D map build before the 3D renderer pass; the 3D measurements are in
the last section.

## Correctness checks

- Determinism: threads on and threads off produce identical serialized worlds after 20 years.
- Baseline equivalence: full serialized state hashes match the original build at every year
  end through 100 simulated years on standard seed 4242 (with threads enabled), including
  identical final population, events, routes, and prices.
- `tests/run_tests.gd -- --no-soak`: 914 passed, 0 failed (includes the 94-check realism and
  documentation guard).
- `tests/run_tests.gd` (full, with 400-year soak): 952 passed, 0 failed.
- `tests/deep_sim_tests.gd`: 233 passed, 0 failed.
- `tests/ui_smoke.gd` and `tests/ui_god_smoke.gd`: 0 errors.

## 3D renderer pass (2026-12-18)

The map now renders as a 3D scene (`docs/VISUALS_3D.md`). The simulation is untouched, so the
simulation results above still apply. The same headless VM (AMD Ryzen 7 3800X, 4 logical
cores visible, 8 GB RAM, no GPU) ran a new benchmark, `tests/perf_3d_probe.gd`, on a **large**
world (1399 x 731 m) after 60 simulated years (40 settlements, 3,739 people, 42 armies). Raw
output is in `docs/perf_3d_probe.txt`. All times are CPU wall time in milliseconds.

Columns: the first working 3D build, the pass before the audit follow-up (tree level of
detail, 30 head presets), and the latest run, which adds the 3D river channels, the Carve
River patch, the river build stage rows and the patch upload as its own slice. Absolute
times on this shared VM vary by up to about 2x between runs; compare rows within one run.
The terrain code now also keeps flat pre-river heights, carves river channels and patches
the ribbon mesh.

| Work item | First 3D build | Before follow-up | Latest run | Notes |
|---|---:|---:|---:|---|
| Terrain, standard world, High | 2057.9 | 439.2 | 276.2 | 85,986 triangles (was 112,350), includes rivers |
| Terrain, standard world, Medium / Low | 1366.0 / 701.3 | 294.4 / 175.0 | 180.1 / 106.9 | 55,350 / 32,870 triangles |
| Terrain, large world, High / Medium / Low | 3337.0 / 2261.3 / 1088.6 | 684.4 / 481.9 / 306.2 | 415.9 / 299.9 / 163.7 | 128,100 / 82,320 / 48,816 triangles |
| Large world build, frames / wall time | one blocking build | 87 frames / 1000 ms | 64 frames / 692 ms | staged in 6-7 ms slices; includes the river stage; no single frame stalls |
| Title backdrop build | - | 59 frame slices | 43 frame slices | |
| 40 settlement meshes total / worst town | - | 170.6 / 12.6 | 116.1 / 6.6 | one mesh per town, 75,605 triangles total |
| Character kit, 8 silhouettes (head 0 each) | 23.0 | 14.9 | 13.7 | 6,226 triangles for one of each; up to 30 head meshes are built on demand and cached |
| Palette strip for 512 people | 0.6 | 0.6 | 0.6 | 4096 x 1 texture |
| Appearance rules for 160 citizens | 3.1 | 3.0 | 2.7 | deterministic looks, including the head preset |
| Per-frame crowd update (206 people) | 0.78 | 0.94 | 0.52 | under 1 ms; 0 when citizens are hidden |
| Per-frame camera update (cached) / selection ring | 0.0 / 0.004 | 0.0 / 0.004 | 0.0 / 0.004 | camera math runs only when pan, zoom or yaw changes |
| Citizen pick / building pick | 0.70 / 0.60 | 1.03 / 0.46 | 0.53 / 0.36 | per click |
| Project all 1,500 districts onto the screen (large map 50 x 30) | 5.2 | 5.12 | 4.02 | only on selection passes, not every frame |
| 60 simulated years, large world | 11,410 | 10,534 | 7,786 | simulation code unchanged by the renderer; spread is VM load |
| Resync the 3D view after 60 years | 345 ms / 39 frames | 311 ms / 39 frames | 292.8 ms / 39 frames | one town rebuild per frame |
| River stage inside a large High terrain build | - | - | 39.2 | of 415.9 ms total: heights 297.0, flatten 1.7, rivers 39.2, vertices 64.1, finish 13.9 |
| God Mode terrain edit, one district next to towns (large world) | - | - | 14.0 | `begin_patch` 0.1 plus `step_patch` 2,280 of 64,584 vertex cells (676 height cells), 3 towns touched, 3 slices of 4.2 ms (longest 4.0 ms, upload in its own slice) |
| Carve River edit, one free district (large world) | - | - | 10.0 | `begin_patch` 0.1 plus `step_patch` adds 1 curve (52 to 53 districts, 1,200 to 1,224 ribbon triangles), 2 slices (longest 6.0 ms, upload slice), 1,309 of 64,584 cells carry river mask > 0.01 after the edit |
| Vegetation refresh after an edit (grown large world) | - | - | 199.0 | 19,706 instances in 491 chunks, 55 slices of 3.5 ms (longest 4.0 ms) |

Scene complexity on the grown large world (High): 128,100 terrain triangles, 19,256
vegetation instances in 491 MultiMesh batches (19,706 after 60 years of forest growth),
40 settlement meshes plus 15 mill sail meshes, 24 character MultiMeshes (body shape x head
preset) for 206 people, 44 smoke particle nodes, 2 water meshes (sea plane and river
ribbon): the probe counts 617 draw batches, plus the river ribbon mesh (about 618 in the
whole world), of which only the part inside the camera frustum and visibility ranges is
drawn. Foliage chunks were merged from 716 to 402 batches before the follow-up, and GPU
particle smoke was replaced with CPU particles for WebGL 2 compatibility.

**In-place terrain refresh and 3D rivers (God Mode follow-ups):** sinking a bay, raising
land, lifting mountains or carving a river in God Mode no longer waits for a save and load.
`tests/perf_3d_probe.gd` sinks a free district next to towns with `GodMode.terraform` and
times the patch on the large 50 x 30 terrain: `begin_patch` took 0.1 ms, then `step_patch`
in 4.2 ms slices took 14.0 ms total over three slices (longest 4.0 ms, with the mesh upload
in its own final slice), covering 2,280 of 64,584 vertex cells (676 height cells) and 3
touched towns. A separate Carve River edit took 0.1 ms in `begin_patch` and 10.0 ms over two
slices (longest 6.0 ms, the upload slice), adding one river curve (52 to 53 districts, 1,200
to 1,224 ribbon triangles); 1,309 of 64,584 cells carry river mask > 0.01 after the edit
for all 53 curves. Development checks and `tests/world3d_smoke.gd` compared the patched
terrain with a fresh full build after sinking a bay, raising land, lifting mountains,
carving and flooding rivers, and carving a river through a town site: heights, vertices,
colours, river mask and ribbon vertices were identical (0.0 difference). On the large High
world the river stage took 39.2 ms inside the 415.9 ms build in the probe run (heights
297.0, flatten 1.7, rivers 39.2, vertices 64.1, finish 13.9 ms), staged in the same 6-7 ms
slices. The vegetation refresh that follows an edit is time-sliced too: on the grown large
world (19,706 instances in 491 chunks after 60 years of forest growth) it took 199.0 ms in
total over 55 slices with a longest slice of 4.0 ms, stepped at 3.5 ms per frame from
`_process`. Towns touched by the edit rebuild one per frame at the settlement rebuild cost
above. While a patch spans more than one frame, picking and the camera keep using the
pre-patch heights until the new mesh uploads. The river ribbon triangles are wound
clockwise from above (Godot front faces) with upward normals; an internal audit caught that
the first winding was reversed for `cull_back`, and the smoke test now enforces the
front-face direction.

**Tree level of detail** (follow-up): each tree chunk now also holds the low-detail tree
meshes for the same trees. Full trees (153-233 triangles, two variants per kind) draw only
within 320 m of the camera, cast shadows, and are replaced beyond that by low-detail trees
(24 triangles broadleaf, 42 conifer, 12 palm and acacia) up to 1,500 / 1,100 / 750 m on
High / Medium / Low. On the overview of a large world only low-detail trees are in the
frustum: roughly 0.3-0.5 million tree triangles instead of 2.5-3 million, in the same number
of chunk batches (near and far batches swap by visibility range). Bushes and rocks are
limited to 360 / 300 / 230 m and grass to 150 / 110 / 70 m. The crowd is now split into one
MultiMesh per (body shape, head preset): 24 draw calls for 206 people in the grown world
(was 7), a small cost for 30 distinct heads.

What is **not** measured: GPU frame time and FPS. The VM has no GPU, display, OpenGL or
Vulkan driver, so shaders never run on hardware here. The rebuilt web export was rendered in
headless Chromium with software WebGL 2 (SwiftShader) at 1440 x 900: the title screen ran at
3 FPS and a live world at about 1.6 FPS. Those numbers reflect a CPU rasterizer at 1.3
megapixels and say nothing about an Iris Xe. The claim of 60 FPS on the target laptop is a
design target, not a measurement; the adaptive governor exists to protect frame rate on
slower hardware. The 3D river channels added in this pass were checked by headless geometry
and mesh tests only; this VM has no display or browser for a rendered frame check, so the
channels have not been looked at on hardware or in the web export yet.

The browser pass did verify real rendering: shaders compile and draw, terrain, water, trees,
flowers, buildings, windows, fields, fences, livestock and coloured people all appear, zoom
and camera rotation work, and there are no script or page errors. That browser pass was
before the 3D rivers were added. It also exposed three bugs that headless tests could not
see, all fixed: black vertex colours on MultiMeshes in the Compatibility renderer, the civic
well drawn at the world origin, and stair-stepped coastlines.

## Late-game simulation pass (2026-12-18)

A second profiling pass targeted large late-game worlds. Two saved 64 x 42 snapshots were
measured with real monthly simulation on the same headless VM, single simulation thread
(`--threads=1`), 24 months, fixed profile seed, and the full canonical world digest before
and after each run. Year 200 has 16,870 people; year 320 has 43,914 people, 107 settlements,
13 living realms, 85 wars and 122 armies. The baseline was commit `41a1577`, the tree before
this pass. Each month was profiled with `scripts/simulation/sim_profiler.gd` after one
skipped warm-up month.

To reduce load bias on the shared VM, the baseline commit and the new build were also run
back-to-back in the same session using the same profiler script. The earlier (separate
session) baseline measurements and multiple new-build runs are included to show the spread:

| Snapshot and run | Baseline avg | New avg | Baseline p50 | New p50 | Baseline worst | New worst |
|---|---:|---:|---:|---:|---:|---:|
| Year 200, earlier session | 43.39 ms | 23.83 - 27.29 ms | 37.71 ms | 21.40 - 24.73 ms | 89.20 ms | 48.21 - 58.09 ms |
| Year 200, interleaved | 37.60 ms | 28.71 ms | 33.32 ms | 23.54 ms | 76.31 ms | 57.51 ms |
| Year 320, earlier session | 58.39 ms | 31.94 - 32.69 ms | 49.89 ms | 26.98 - 29.23 ms | 108.07 ms | 55.40 - 56.95 ms |
| Year 320, interleaved | 54.37 ms | 35.18 ms | 46.12 ms | 30.89 ms | 97.65 ms | 62.09 ms |

Shared-VM wall times vary substantially between runs: a later rerun of the same committed
new build measured 42.68 ms average (36.45 ms p50, 101.86 ms worst) on year 320. The
interleaved back-to-back pairs are the least load-confounded comparison: year 320 fell from
54.37 to 35.18 ms average (35% lower, 1.55x; worst 97.65 to 62.09 ms, 36% lower) and year
200 from 37.60 to 28.71 ms (24% lower, 1.31x; worst 76.31 to 57.51 ms, 25% lower). Earlier
session runs showed larger drops, up to about 45% (1.8x). Exact results were stable in every
run: the canonical digest matched the baseline after 24 months on both snapshots, so
population, events, routes, and saved world state are unchanged.

### What was still slow at year 320

Baseline profile rows (average per month): economy 24.44 ms (trade 13.24 ms, of which
partner reach 7.24 ms and partner BFS recomputation 6.52 ms; production/services/desires
4.62 ms), conflict/armies 8.75 ms (orders 5.26 ms, sync 1.68 ms), AI 4.41 ms (scan 3.86 ms),
population 3.25 ms, diplomacy 2.99 ms, environment 2.76 ms, annual systems 2.65 ms, culture
2.27 ms, religion 2.12 ms.

After the pass, the same y320 profile rows are: economy 14.39 ms (trade 6.29 ms with partner
compute 1.18 ms now amortised over 5 recomputations in 24 months, scan 1.24 ms, match
0.89 ms, routes 0.89 ms; production/services/desires 3.99 ms), conflict 4.00 ms (orders
1.81 ms, sync 1.06 ms), AI 2.24 ms (scan 1.91 ms), population 2.16 ms, diplomacy 1.64 ms,
environment 1.47 ms, annual systems 1.54 ms. Culture and religion dropped below the top 30
profile rows. All changes preserve arithmetic order, RNG draws, and output order.

### Changes in this pass

- **Trade and reach:** queue-based array breadth-first tables with cached neighbor lookups
  and source/depth caching until terrain changes; cached owned-region floods and partner
  sets; route indexing, trade signature floors, and transport/desire calculations were made
  cheaper without changing thresholds.
- **Economy and population:** cached food nutrition, per-plan scaled inputs and job mixes,
  settlement plan reuse, inlined spoilage arithmetic, and flattened class-term lists for
  monthly needs with the same term order.
- **Armies and AI:** reusable A* workspace and integer path-cache keys, precomputed move-cost
  lookups, cached settlement/AI context and building metadata, quiet law checks, cached
  government-fit and claim-frontier inputs, and cheaper expansion scans.
- **World, society, politics and diplomacy:** cached owned-region sets and owned reach,
  annual/quarterly timers for society life, government AI, culture, religion, environment
  and diplomacy, and lighter annual history trimming and civil-war capital searches.
- **Effects refresh:** a validated per-realm cache now keeps the static government, tech,
  law, great-work, ruler and notable modifier base; key order and `GameData.data_version`
  are checked, and culture, society, faith and crisis adjustments are still applied in the
  exact original order every month.
- **Audit hardening:** bounds guards for civil-war capital distance rows, cache
  invalidation on game-data reloads, restored depth-limited distance-table semantics, and
  removal of unused caches and helpers.

### Checks for this pass

- `tests/run_tests.gd -- --no-soak`: 914 passed, 0 failed (8.2 s after the audit fixes).
- `tests/run_tests.gd` (full, with 400-year soak): 952 passed, 0 failed (68.0 s after the
  audit fixes).
- Saved-world digests after 24 simulated months matched the pre-pass baseline exactly for
  both the year-200 and year-320 snapshots, including the interleaved runs.

## Bookkeeping spike pass (2026-12-18)

This pass targets the remaining yearly bookkeeping work that still made late-game year-end
months spike. The baseline is commit `f649e29` (the build after the late-game pass above).
All optimizations keep the original arithmetic order, RNG draw order, and canonical output.

### What changed

- **Distance and map caches (`world_state.gd`):** `land_distances_fast` caches the full
  connected land component for each source and builds exact per-depth truncated copies, so a
  deeper request does not change a shallower result. Negative depths return the source-only
  row, an invalid source returns a full all-`-1` row, and both caches clear on terrain edits
  and save loads. `is_coastal` is cached until the next terrain edit. Ownership changes now
  adjust cached per-realm region counts by one instead of clearing every realm count.
- **Annual AI (`civilization_ai.gd`):** law metadata, per-realm law context and lazy weights
  are cached, and one shared evaluator serves the annual law loop and the public law-utility
  helper. The restored `tax_efficiency` weight and explicit default-weight keys keep every
  law effect covered. Goal updates use one war scan and direct settlement totals.
- **Annual society and population:** settlement life bonuses are built once per settlement,
  per-realm faith context is shared by new citizens, and annual population aggregation uses
  per-realm arrays then writes a fresh canonical class dictionary in `GameData.CLASS_IDS`
  order. Dead helper code was removed.
- **Annual religion, culture, politics, government and civil war:** alive-realm lists and
  capital distance rows are reused, single-faith sorting and empty cooldown work are skipped,
  the politics RNG stream is created only when an eligible governor exists, and culture mix
  templates are duplicated per settlement with the original blend order.
- **History, diplomacy and names:** yearly snapshot history trimming is in place and keeps
  the exact entries in the exact order; trade reachability scans use flat arrays in the same
  settlement order with cached coastal checks; name generation caches syllable arrays and
  builds names without `%` formatting.
- **Regression group (`tests/run_tests.gd`):** the 46-check bookkeeping group covers the
  `land_distance` depth limit and cache edge cases (including negative depths and invalid
  sources), the top-bar population cache across refreshes and ticks, God Mode terrain
  invalidation for both distance caches, law-weight coverage, and ownership region counts.

### Measurements

Shared-VM wall times drift with host load. Use the interleaved pairs for the relative effect
and the quiet-session run for absolute numbers. Both snapshots ran 24 months after one
warm-up month with `--threads=1` and the full canonical digest before and after.

Final build, quiet session (load average about 0.6):

| Snapshot or benchmark | Average | p50 | p95 | Worst month |
|---|---:|---:|---:|---:|
| Year 200 snapshot | 25.82 ms | 23.97 ms | 46.07 ms | 46.86 ms (index 10) |
| Year 320 snapshot | 31.81 ms | 27.04 ms | 49.17 ms | 53.35 ms (index 22) |
| `+10 Years` (`perf_bench`) | 3.141 ms/month | - | - | 7.966 ms (month 12) |
| `+100 Years` (`perf_bench`) | 7.393 ms/month | - | - | 23.882 ms (month 1188) |

The `+10 Years` run ended at population 1700, 6 realms, 6 settlements, 110 events and 8
routes. The `+100 Years` run ended at population 4188, 9 realms, 39 settlements, 1957 events
and 309 routes, the same counts as the baseline and earlier runs.

Interleaved `HEAD` (`f649e29`) and new build, two rounds each in the same session:

- Year 320 p95 was 64.50 / 65.09 ms before and 58.66 / 58.05 ms after; worst was 66.95 ms
  before and 62.45 ms after in round 1, and 65.28 vs 66.81 ms in round 2 while host load
  rose. Average was 37.10 / 36.20 ms before and 36.73 / 36.86 ms after.
- `+100 Years` worst month was 37.754 / 37.746 ms before and 33.263 / 30.076 ms after;
  average was 9.210 / 10.637 ms per month before and 9.211 / 9.513 ms after.
- In the first paired year-320 worst month, yearly bookkeeping (`sim.annual`) fell from
  18.43 to 15.19 ms: annual AI 4.36 to 3.30 ms, religion 2.56 to 1.98 ms, population 2.07
  to 1.29 ms, society 4.62 to 4.34 ms, snapshot 1.17 to 1.21 ms. A louder-load run measured
  the yearly block at 21.13 to 16.12 ms.

### Checks for this pass

- Standard seed 4242 digests after 10 and 100 years are unchanged:
  `std_at_10=2a25e52b62094f267166db54ff608509e608fe2e1c40edde710736a45b1bb94b` and
  `std_at_100=9e0630083c56898cb2c05dc248e16026e407e3165bb7c38d1d97416b3e1f43ce`.
- Year-200 digest after 24 months: `6b9018500c423145d0dffb43908aa643230c252b964a92a2ce6f27bae27fafc0`.
- Year-320 digest after 24 months: `f5be87d3b3301dd3448bdcc1048002e6ace4ab91163cfc5c54e6f991de939f49`.
  Both match the baseline exactly, including every interleaved run.
- `tests/run_tests.gd -- --no-soak`: 960 passed, 0 failed (8.4 s).
- `tests/run_tests.gd` (full, with 400-year soak): 998 passed, 0 failed (58.2 s).
