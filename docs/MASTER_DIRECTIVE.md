# Master directive (saved memory)

The user's standing instruction for this project, saved so every session can pick it up.
Last updated: 2026-12-19.

## The request

Transform the existing game into a beautiful, detailed, immersive **3D civilization
simulation** while keeping every working gameplay and simulation system, and make it fast on
the target laptop (Intel Core i7-1165G7, Intel Iris Xe integrated graphics, 16 GB RAM,
1920 x 1080, Windows 11). The user saw about 22 FPS in some situations and wants a large
improvement, measured not pretended. Target: 60 FPS in normal play, at least 45 FPS in
demanding scenes, stable frame pacing, responsive UI, and automatic reduction of visual load
when frames get slow.

Non-negotiables from the directive:

1. Real 3D geometry and a real 3D pipeline (no 2D pretending to be 3D).
2. Detailed terrain (hills, coastlines, beaches, rivers and lakes, biomes that blend), with
   vegetation that looks like real forests: varied trees, bushes, rocks, grass, flowers, crops.
3. Recognisable architecture per building type, culture, wealth and tier; houses, workshops,
   temples, barns, monuments, smoke, entrances, foundations, roofs, windows and doors.
4. Proper modeled human beings: bodies, heads, limbs, hair, hats, layered clothing, shoes,
   accessories, tools; variety in hair, colour, build and age; clothing that reflects
   occupation, class, climate, culture, wealth, faith and technology; natural walk, idle and
   work animation; no sliding or teleporting.
5. A world that feels alive: people walking between buildings, farmers in fields, workers with
   tools, chimney smoke, gentle wind in trees, fields and paths that follow settlement growth.
6. Natural lighting, shadows, fog, materials and atmospheric depth; no plastic shine.
7. A proper 3D camera: smooth zoom and pan, angled overview, tilt and rotation, close
   inspection of people, readable at every zoom.
8. Low / Medium / High / Custom graphics presets plus automatic distance-based detail and an
   automatic performance governor; simulation independent of render frame rate; heavy work
   (terrain build, settlement updates, saves, loads) must not block the main thread.
9. Keep the Godot 4.8 / GDScript architecture and the simulation, saves, tests, roles and UI
   working. Do not replace the game with a visual demo. Preserve real data-driven systems;
   connect visuals to real simulation data, never fake it with cosmetics.
10. Test what can be tested, fix what is found, report honestly what could not be tested, and
    never claim 60 FPS without a measurement.

Workflow the user asked for:

- Keep this directive in memory (`docs/MASTER_DIRECTIVE.md`, linked from `AGENTS.md`) and
  keep it up to date.
- Commit work at milestones and **push to GitHub each time** ("constanly update github every
  time").
- Final report must include: visual summary, character and clothing summary, performance
  summary, before/after benchmarks, tested features, remaining limitations, and exact
  Windows launch steps.

## Where the work lives

- `docs/VISUALS_3D.md` - what the 3D world contains, how characters, clothing, buildings,
  environment, camera, presets and the adaptive governor work, what was verified and what was
  not (no hardware GPU exists in the cloud VM).
- `docs/PERF_REPORT.md` - simulation and 3D CPU measurements, including the 2026-12-18 late-game and bookkeeping-spike passes (year-200 and year-320 snapshots, exact result digests, 998/998 tests then). The later 2026-12-18 climate-moisture and wildfire-spread pass changes simulation results and passed 1021/1021 checks; see `docs/PLAYTESTING.md` section 13. The deep living-citizen pass keeps those 400-year results unchanged and passes 1048/1048 checks; see section 14.
- `docs/REALISM.md` section 2 and `docs/PLAYTESTING.md` section 15 - real economy, industry,
  logistics and trade: physical stock production chains with real inputs, labor allocation,
  tool wear, production cost/profit and wages; local and global prices settled at month end;
  freight capacity, route distance/cost/risk, one-month shipments, trade treaties with tariffs
  and quotas, warehouses, relief and disruption events; class wealth, Gini, poverty, unrest
  and military supply; specialized settlements and expansion pacing; detailed settlement,
  realm and route inspector sections. New `scripts/simulation/logistics_sim.gd`; largest
  changes in `economy_sim.gd`, `development_sim.gd`, `inspector.gd` and `tests/run_tests.gd`.
  Final counts: **1083/1083** full tests (1045 fast + 38 soak), 233 deep checks, UI smokes 0
  errors, 3D smoke PASS; see `docs/PLAYTESTING.md` section 15 for measured soak details. Audit
  follow-up fixed shortage-disruption ordering, specialization threshold consistency, enforced
  trade rules and quota/freight/affordability in `dispatch_shipment` (seller credit sale, no
  money created), read-only `pact_for`, lost cargo for vanished buyers, inspector 45% poverty
  wording, rebel founding cap 140, and moved the Great Work discount to 50%; see section 15
  "Audit follow-up" and the final measured checks.
- `docs/REALISM.md` (section 12) and `docs/PLAYTESTING.md` section 14 - deep living citizens:
  identities, life stages, temperament, skills, education, careers, needs, mood, opinions, homes,
  possessions, routines, neighborhoods, bonds, marriages, children, inheritance, archives and
  household migration. `scripts/simulation/citizen_life.gd` holds the deep layer; each settlement
  keeps its 2–6 core citizens in `citizens` and adds up to 8 `household_members`. The deep layer
  uses local deterministic RNG streams and never changes core macro fields or the core roster, so
  the 400-year soak history and its numbers stay exactly on the baseline. Final counts:
  **1048/1048** full tests (1010 fast + 38 soak), 233 deep checks, UI smokes 0 errors.
- `docs/REALISM.md` and `docs/PLAYTESTING.md` section 13 - stored ground moisture, moisture-driven drought/flood/wildfire chances, cross-district wildfire spread, 3D fire effects and God Mode Wildfire tool; final 400-year soak numbers and preview evidence.
- `scripts/world3d/` - renderer (`world_view_3d.gd`), kits (`terrain_kit.gd`,
  `nature_kit.gd`, `building_kit.gd`, `character_kit.gd`, `mesh_kit.gd`) and shaders.
  District rivers from the simulation are carved into the 3D terrain as water channels that
  follow each river district's flow. God Mode terrain edits refresh the 3D heightfield
  patches, river channels, touched towns and vegetation in place while the God Mode window
  is open (no save and load is needed).
- `tests/world3d_smoke.gd`, `tests/perf_3d_probe.gd` - 3D correctness and CPU benchmark.
- `docs/REALISM.md` (section 13) and `docs/PLAYTESTING.md` section 16 - culture, religion,
  traditions and civilization identity: a new `scripts/simulation/identity_sim.gd` layer adds
  languages/dialects/scripts, local foods, holidays, customs, practices, traditions, dress
  palettes and details, architecture styles, art motifs, music, values, generations, historical
  memory, identity stories, loanwords/shared traditions and faith-shaped daily life. Religions
  gain sacred symbols, oral traditions or written scripture, ceremonies, traditions,
  institutions, dress codes, moral values, named leaders and succession, communities, places of
  worship and a real `temple` building (31 buildings total); faith shapes architecture, dress,
  art, music, law bias and identity, and schisms create denominations with their own festival,
  tradition and ceremony. Exactly twelve canonical society types (tribal, chiefdom, monarchy,
  republic, city state, feudal, merchant republic, theocratic, confederation, centralized
  empire, nomadic, industrial) carry authored institutions, power structures, laws, social
  relations, cultural traits, government affinity, mobility, class weights, law affinities and
  realm modifiers; legacy labels migrate. Inspector, 3D building/character kits and God Mode are
  wired to the new fields, and Great Work pace is multiplied by 1.22 to keep late completions
  after year 375 with active works at year 400. Audit follow-up: theocratic realms build temples
  through normal AI construction, God Mode realms get full identity enrichment at founding,
  breakaways diverge in dialect and story, society profiles steer AI government reform, and
  legacy faith backfill handles empty community keys. Final counts: **1145/1145** full tests (1107 fast + 38 soak), 233 deep checks, UI smoke and God UI smoke 0 errors, 3D smoke PASS; Web export and Windows ZIP rebuilt (37.8 MiB, SHA-256 `9a7c1888e67ea2b466bef509a412252eb91acb618964928ca2980b54f2016182`); see section 16.

- `docs/REALISM.md` (section 14) and `docs/PLAYTESTING.md` section 17 - governments, politics, diplomacy and military systems: a new `scripts/simulation/statecraft_sim.gd` layer adds government-specific councils, institutions, taxation/administration feedback, eight public-opinion issues, corruption, reforms, succession and disputed succession, council petitions and scandals, rivalries, border disputes, cultural relations, diplomatic influence, negotiation, tributary and vassal relationships with tribute and independence movements, nine military doctrines, training/equipment/command/defense readiness, army quality, garrison and fort bonuses, post-war recovery and reconstruction. Two Military buildings (`barracks`, `walls`) raise the data pack to 33 buildings across 7 categories. Inspector and God Mode expose the statecraft fields and player/God subjection actions, and legacy saves backfill all statecraft fields on load. AI courts spend a 12-year planning interval after mastery before commissioning their first Great Work, and each peace agreement records a formal "Peace pact signed" diplomacy event. Final counts: **1260/1260** full tests (1222 fast + 38 soak), 114-check statecraft group, 233 deep checks, UI smoke and God UI smoke 0 errors, 3D smoke PASS; Web export and Windows ZIP rebuilt (37.9 MiB, 39,746,836 bytes, SHA-256 `ddcb98346c7458e2c901fb836404b4dbbb9996d740a430917b6ffecb637925bd`); see `docs/PLAYTESTING.md` section 17. Audit follow-up fixed succession revival, level-3 rivalry preservation, live pact renunciation hooks, subject autonomy loyalty, Inspector issue/doctrine fields and added three regression checks.

- `docs/REALISM.md` (section 15) and `docs/PLAYTESTING.md` section 18 - dynamic planet, ecology, weather and natural world: `scripts/simulation/planet_sim.gd` adds local snow, wind, weather conditions, seasonal vegetation, erosion, water tables, habitat quality, wildlife (grazers, predators, birds, fish) with feeding, reproduction, predation, movement and migration, forest regeneration and human deforestation, desertification, crop blight, wildlife plague, severe blizzards, dust storms and technology-linked resource discoveries. Weather, soil, plant cover, forage, hardship, migration quality, construction slowdown and border scarcity feed economy yields, food needs, development services, freight, opinion, diplomacy, Great Work monthly pace and religion (extreme hardship turns a realm toward clergy; blights, plagues and ecosystem strain/recovery add faith rites); Inspector, map tooltips and God Mode expose the state. Uses deterministic hash rolls (no new RNG stream). To keep late campaigns healthy under the new pressures, the City tier now starts at 1,200 people, AI courts rest 45 months between completed Great Works, and capstones at 90% or more built gain a 2.0 final-push multiplier (the 12-year mastery interval and 1.22 pace multiplier stay). Final counts: **1308/1308** full tests (1267 fast + 41 soak), 45-check planet group, 233 deep checks, UI smoke and God UI smoke 0 errors, 3D smoke PASS; Web export and Windows ZIP rebuilt (37.9 MiB, 39,792,417 bytes, SHA-256 `530e64ce1117771975df85244a4e83e3be910b26dcdfd0cceb80b693f22da5c4`); see `docs/PLAYTESTING.md` section 18.
