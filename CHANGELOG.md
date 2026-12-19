# Changelog

All notable changes to WORLDSEED are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions use
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- **Dynamic planet, ecology, weather and natural world (Prompt 5):** a new `PlanetSim` layer
  adds local snow, wind, weather conditions and intensity, seasonal plant cover, groundwater
  tables, erosion, habitat health, wildlife populations (grazers, predators, birds, fish) with
  feeding, reproduction, predation, movement, bird migration, crowding and disease, forest
  regeneration and human deforestation, desertification, crop blight, wildlife plagues,
  severe blizzards and dust storms, and technology-linked resource discoveries. Weather, soil,
  plant cover, forage, hardship, migration appeal, construction pace and border scarcity now
  flow into real economy yields, food needs, development services, freight, opinion issues,
  diplomacy, Great Work monthly progress and religion (extreme environmental hardship turns a
  realm toward clergy and lowers secularism; blights, plagues, ecosystem strain and recovery
  record faith rites in the religion's environmental rites). The Inspector, climate and
  environment map tooltips, and
  God Mode (`Seed Wildlife`, `Restore Ecology`, raised-land ecology) expose the new state;
  legacy saves backfill every field. The City tier now starts at 1,200 people, AI courts rest
  45 months between Great Works, the 1.22 pace multiplier stays, and capstones at 90% or more
  built gain a 2.0 final-push multiplier; these keep late works completing while others stay
  active under the new environmental pressures; new focused tests cover weather,
  ecology, wildlife, events, integration, construction and religion links, save round-trip and God tools (45 checks).
- **Governments, politics, diplomacy and military systems (Prompt 4):** a new `StatecraftSim`
  layer runs beside the existing government, diplomacy, conflict and army systems with its own
  `statecraft` RNG stream. All 13 government types get distinct councils (weighted class seats,
  approval, agenda, petitions), institutions, succession laws, military doctrines and
  recruitment policies. Public opinion tracks eight issues; corruption, council approval,
  legitimacy, reforms, elections, coups, hereditary and disputed successions feed modifiers,
  decisions and emergent events (petitions, scandals, succession disputes, government
  transitions, rivalries, border disputes, diplomatic crises, trade conflicts, cultural
  movements, frontier expansion, reconstruction, subjection and independence movements).
  Diplomacy gains rivalries, territorial disputes, cultural relations, diplomatic influence,
  negotiation bonuses, tributary and vassal relationships, annual tribute, loyalty and
  independence. Military organization gains training, equipment, command and defense readiness,
  army quality, doctrine recruitment costs, garrison and fort bonuses, and post-war recovery.
  New Military category buildings `barracks` and `walls` (33 buildings total) make defense and
  training real construction choices. Inspector and God Mode expose the new state and allow
  player and God subjection actions; legacy saves backfill the new fields on load.
- **Culture, religion, traditions and civilization identity (Prompt 3):** a new identity layer
  (`scripts/simulation/identity_sim.gd`) works beside `CultureSim`, `ReligionSim` and
  `SocietySim` with local deterministic RNGs. Every realm now has a distinct language, dialect,
  script, traditions, holidays, customs, practices, cuisine, clothing palette and dress details,
  architecture style, art motifs, music, norms, family and learning customs, values, era,
  generation, historical memory and identity story. Local details come from capital biome,
  river, coast, resources, technology, faith and contact; generations refresh values, era and
  memory every 25 years and dialect every second generation; cultural exchange records
  loanwords, shared traditions and borrowed motifs. Realms founded mid-campaign get a full local
  identity at once; breakaway realms inherit it and diverge in dialect and story; AI building
  scoring lets theocratic realms choose and build temples.
  Religions gain sacred symbols (name, glyph, meaning, colour), oral traditions or written
  scripture, ceremonies, traditions, institutions, dress codes, moral values, leaders with
  succession history, communities and counted places of worship. A new Civic `temple` building
  (31 buildings total) becomes a real place of worship; devout realms build temples. Faith
  doctrine and clergy feed realm modifiers and AI law choices, and faith shapes architecture,
  dress, music, art, holidays and identity. Society types are now exactly twelve canonical,
  functioning systems — tribal, chiefdom, monarchy, republic, city state, feudal, merchant
  republic, theocratic, confederation, centralized empire, nomadic, industrial — each with
  authored institutions, power structure, laws, social relations, cultural traits, government
  affinity, mobility, class weights, law affinities and realm modifiers. Legacy save labels
  migrate automatically. A `clergy` notable role serves strong faiths, 3D buildings and
  characters use culture/faith architecture, colour and dress, the inspector shows the new
  culture, faith, temple and society details, and the God Mode society label bug is fixed.
  Great Work monthly progress gets a 1.22 pace multiplier after the new modifiers changed
  late-game timing, keeping completions after year 375 and active works at year 400.
- **Real economy, trade, industry and logistics:** the monthly economy is now a physical chain of
  production, storage, labor, freight and money. Each building is staffed from the settlement
  workforce (`staffing`, `sector_employment`, `labor_supply`, `labor_demand`, `labor_shortage`),
  and with scarce workers every trade shares them by priority instead of dropping whole
  industries. Production consumes real inputs and records `input_shortages` and
  `input_shortage_loss`; mines and workshops wear down `tools` and keep a small reserve; local
  prices (`local_prices`) vary with local stock around the global market price and drive
  production value and trade prices. Settlements now record `input_cost`, `wage_bill`,
  `production_cost`, `profit`, `avg_wage`, `cost_of_living`, `real_wage`, sector wages, exports
  and imports by good, trade partners and freight use. Trade runs through `LogisticsSim`:
  freight capacity from markets, warehouses, infrastructure and tier; route distance, capacity,
  freight cost and weather/war risk; 1-month shipments that physically leave the seller and
  arrive later (`world.shipments`, `incoming`); trade pacts (`world.trade_pacts`) tied to trade
  treaties with tariffs paid to both treasuries and monthly quotas; and route panels show
  distance, capacity, freight cost, tariff and risk plus shipments in transit. Settlements
  identify a specialization from their output mix with a small bonus (`specialization`,
  `specialization_goods`, `specialization_score`). Class wealth shares are tracked by social
  class with `gini` and `poverty_rate`; inequality and real wages move class satisfaction,
  prosperity and unrest. Disruptions from drought, flood, storm, epidemic, war, missing ore or
  coal and missing tools (`disruptions`) cut output and raise trade risk; military upkeep draws
  tools and iron from settlements (`military_supply`). Buildings and founding now require
  processed lumber and building materials in real costs, starter stores are larger, and
  sawmills/carpenters/smithies/forges have balanced recipes. The settlement inspector adds
  Economy, Labor and wages, Local market, Trade and transport, Economic disruptions and Wealth
  and inequality sections; realm and route panels show pacts, tariffs, output, inequality,
  military supply, route capacity and shipments. Prices settle at month end after all demand
  is recorded; workshops throttle output near the stock cap; research has a catch-up bonus;
  breakaway realms that win independence act as ordinary sovereign states again. Great Work
  gold costs use a 50% public-works discount scaled by settlement count, and the National
  University capstone effort is 6,600 (Grand Exchange 9,000 and National Steelworks 8,400 stay).
  Tests: new 32-check economy-systems group; full suite 1083 checks (1045 fast + 38 soak), 233
  deep checks, UI smokes 0 errors, 3D smoke PASS. Docs: REALISM section 2, GAME_DESIGN section
  4.3, PLAYTESTING section 15, README, MASTER_DIRECTIVE. Audit follow-up: shortage-driven
  disruptions now read the previous month's recorded shortages (ore/coal/copper or tools missing
  in at least 4 production runs; severities 0.18 industry and 0.15 extraction); specialization
  label and 5% bonus share the same 20% threshold; `dispatch_shipment` enforces alive realms,
  peace, no embargo, mutual trade treaty, active pact, quota, freight capacity, pact tariff and
  buyer funds; a short buyer gets a seller credit sale instead of creating money; `pact_for` no
  longer creates pacts and `prepare_month` closes missing trade pacts; cargo for a vanished
  buyer is lost and incoming cleared; the inspector poverty label says 45%; rebel founding
  bands are capped at 140; Great Work discount lowered to 50% to keep late works funded.
- **Deep living citizens:** every settlement now layers deep individual lives over its 2–6 core
  representative citizens, adding up to 8 household members (spouses, children, relatives and
  newcomers), an archive of up to 40 former residents and seven neighborhoods. People have life
  stages (child, youth, adult, elder), ten temperament axes, eight skills, education and literacy,
  a career and income, eight needs, mood, seven opinion axes, preferences, homes, possessions,
  six-part daily routines, bonds with family, friends, rivals and neighbors, and up to 16 recorded
  yearly choices with reasons. They court, marry, raise up to three children, study, work, change
  craft, seek local office, improve homes, join neighborhood projects, migrate between towns of
  their realm, inherit estates and die into the town archive. The citizen inspector is rebuilt
  with Life, Needs, Aspiration and decisions, Personality, Skills and career, Wealth and
  possessions, Routine, clickable Family and Bonds, Opinions, Life history and Place sections;
  the settlement inspector lists neighborhoods and all living people. 3D citizens and map
  tooltips follow real routines and life data, follow works for household members, and dead
  citizens release camera follow. Saves keep the new state and upgrade legacy saves. Local
  deterministic RNG streams keep the core roster and the 400-year soak baseline exactly
  unchanged. Tests: new 27-check citizen-life group (full suite 1048 checks: 1010 fast + 38
  soak; deep 233; UI smokes 0 errors). Docs: `docs/REALISM.md` section 12,
  `docs/PLAYTESTING.md` section 14, README, GAME_DESIGN, TECHNICAL_DESIGN, ROADMAP, USER_GUIDE,
  VISUALS_3D and MASTER_DIRECTIVE.
- **Climate moisture and spreading wildfire:** every land district stores a 0–1 ground-moisture
  index updated each quarter toward an equilibrium set by seasonal rain, temperature, rivers,
  and forest cover, and kept in saves. Drought, flood, and wildfire chances now scale with
  stored moisture. Wildfire can throw embers into dry neighbouring woodland, burning up to
  3 further districts across 2 borders with linked causal events, reduced severity, and shared
  cooldowns. The Environment layer tints dry and wet ground and its tooltip shows ground
  moisture and a bounded fire-danger index. Burning districts raise 3D flame and smoke columns, and the God
  Mode **Wildfire** tool now starts a real fire that can spread. `docs/REALISM.md` gains a
  47th checked number, four new formula samples (67 total) and generated prose guards (98
  checks); the suite passed 1021 checks at that point (now 1048 checks: 1010 fast plus 38 soak
  checks).

- **Real 3D world renderer (`scripts/world3d/`):** the flat map is replaced by a lit 3D scene
  drawn in a `SubViewport` behind the existing map overlay, so clicks, zoom anchoring, focus,
  follow, tools and every overlay keep working. A heightfield terrain is built from the real
  district data (elevation, biome, forest, temperature, rainfall, lakes) with Gaussian blending
  between districts, noise hills, flattened town sites, noisy organic coastlines, sand
  beaches, rock and snow caps, and per-vertex colours that blend with all twelve map layers.
  Water is an animated shader plane; vegetation is instanced with `MultiMesh` chunks: four
  tree kinds with two variants each (broadleaf, conifer, palm, acacia), bushes, rocks, grass
  and flowers, with per-instance tint and wind sway. Each settlement is one merged mesh built
  from its real buildings, tier, wealth, culture, infrastructure and monuments: houses with
  timber framing, doors, glowing mullioned windows, shutters, roofs and chimneys; barns,
  mills with turning sails, bakeries, forges with fire glow, kilns, sawmills, mines, quarries,
  greenhouses, workshops, warehouses, civic halls, temples, waterworks, market stalls, wells,
  crop fields with fences and livestock, and Great Work monuments. Chimney and forge smoke
  uses `CPUParticles3D`.
- **Modeled 3D people with layered clothing (`character_kit.gd`, `character.gdshader`):**
  eight human silhouettes (tunic, dress, robe, coat, apron, armor, elder, child) with heads,
  faces, hair, hats, hands, feet, belts, aprons, cloaks, armour and tools. One palette strip
  texture gives each person eight colours (skin, two cloth colours, hair, accent, dark, light
  cloth, hat), so a whole crowd is one draw call per silhouette. Appearance is deterministic
  and follows occupation, class, age, aspiration, culture, religion, wealth, technology,
  climate and biome. Walk, idle and tool-work animation runs in the vertex shader from
  per-instance phase, walk, palette and work data. Real selectable citizens and extra
  townsfolk walk between houses, the plaza, workshops and farm fields; the crowd only updates
  when visible.
- **3D camera and presentation:** perspective camera derived from the map's pan and zoom
  (0.72x to 26x fit), steeper overview easing to a lower angle up close, wheel zoom anchored
  under the cursor through ground ray intersection, drag panning, **Q / E** rotation and
  **Page Up / Page Down** tilt (plus HUD buttons), sun and sky fill with directional shadows,
  procedural sky, fog, filmic tonemapping, glow on High and sky ambient light. Citizens appear
  from 3.0x fit; territory outlines, labels, army badges and tooltips are projected from 3D.
- **Graphics presets and adaptive quality:** Low, Medium and High now drive 3D terrain
  resolution, foliage density, grass, shadows, fog, glow, render scale and smoke; a new
  **Custom** preset exposes Shadows, Foliage density, 3D render scale, Rich citizens and
  Automatic performance. The automatic performance governor averages real frame time and
  sheds load in order (render scale in 0.08 steps down to 0.55, then shadows, then foliage)
  when frames stay slower than about 49 FPS, and restores it when they stay faster than about
  80 FPS. The simulation is unchanged and frame-rate independent.
- **No-stall world building:** terrain generation is staged and time-sliced over frames
  (after optimisation it costs 0.44 s for a standard High world and 0.68 s for a large High
  world of 128k triangles on the test VM, versus 2.1 s and 3.3 s before), together with the
  shared `MeshKit3D`, noise texture and shaders. `tests/world3d_smoke.gd` checks projection,
  picking, zoom anchoring, rotation, crowd animation, layers, presets, custom settings and
  world growth; `tests/perf_3d_probe.gd` measures the 3D CPU costs. The web export was checked
  in headless Chromium with software WebGL 2 (screenshots `docs/screenshots/3d-title.png`,
  `3d-settlement.png`, `3d-town-closeup.png`); that check found and fixed black MultiMesh
  vertex colours in the Compatibility renderer (godotengine/godot#125906), a misplaced civic
  well and grid-shaped coastlines. Details, numbers and limits are in `docs/VISUALS_3D.md`
  and `docs/PERF_REPORT.md`; the Windows ZIP and web export were rebuilt and the master
  directive is saved in `docs/MASTER_DIRECTIVE.md`.
- **3D follow-up after the audit:** distant tree level of detail (low-detail tree meshes
  beyond 320 m, cutting overview tree triangles several-fold); 30 head presets across the
  eight body silhouettes (hair, hats, beards, crowns for rulers, climate and role picks) so
  crowds mix many heads instead of one per shape; real directional shadow atlas sizes
  (2048 / 1024 / 512 px) instead of an unused viewport property; smoke tied to `Reduced
  motion` and to Low; selection ring and pending town/crowd rebuilds kept in step while a
  dialog pauses the world; the adaptive governor limited to render scale and shadows (no
  foliage shedding with a synchronous rebuild hitch). Documentation corrected to match the
  code: no 3D rivers, exact hat/hair/tool lists, fixed Custom choices, 1,500-district
  projection row, legacy Clouds option, and the real limits of live preset changes (God Mode
  terrain edits were limited at that point and are lifted by the next bullet).
- **Live 3D terrain refresh after God Mode terraforming:** `WorldState.invalidate_terrain(rid)`
  now records a terrain revision and the changed districts. `WorldView3D` picks them up every
  frame (also while the God Mode window pauses the world) and `TerrainKit3D` patches only the
  height, vertex and colour cells that blend an edited district, re-flattens overlapping
  town sites from saved raw heights, and rebuilds touched towns, vegetation and the active
  layer tint in place. Sinking a bay, raising land, lifting mountains, planting forests and
  changing climate now show up in the 3D view in place instead of after a save and load. A
  patched heightfield matches a fresh full rebuild; one district next to towns on the large
  test world takes 9 ms in two 4.2 ms slices (1,410 of 64,584 cells, 3 towns touched), and
  the vegetation refresh is time-sliced too: 188 ms total over 52 slices, longest 4.0 ms, for
  20,326 instances in the headless VM. While a patch runs, picking and the camera stay on the
  old heights until the new mesh uploads. Covered by checks in `tests/world3d_smoke.gd`
  (including a town district, two chained edits and the political layer) and
  `tests/ui_god_smoke.gd` (two edits in the open modal); `tests/perf_3d_probe.gd` measures
  the patch and the staged vegetation refresh.
- **3D rivers carved from simulation data:** river districts now carve a water channel into
  the 3D terrain and draw its water ribbon. Each river district gets a bent curve from its
  centre to its `flow_to` neighbour's centre (same bend as the legacy 2D map; fallback to a
  sea neighbour or a centre pool), cut into the heightfield as a bed 2.2 m below the local
  flat ground with a 3.4 m water ribbon using a copy of the sea water shader. Town sites stay
  dry and vegetation skips channels. The ribbon mesh is rebuilt with terrain patches, so God
  Mode Carve River, bay and land edits update channels in place without a save and load. On
  the large test world 52 river districts draw 1,200 ribbon triangles; the river stage costs
  39 ms of a 416 ms High terrain build, a terrain patch takes 0.1 ms begin plus 14 ms over
  three slices, and a Carve River patch takes 0.1 ms begin plus 10 ms over two slices in the
  headless VM. Ribbon triangles use clockwise-from-above front faces with upward normals
  (an audit caught and fixed reversed winding), the water shader now honours `time_scale`
  for both sea and rivers, and the patch upload runs in its own slice.
  `tests/world3d_smoke.gd` checks channel depth, front-face winding and normals, town-dry
  suppression, the Carve River edit and exact patched-vs-fresh equality (including a river
  through a town site); `tests/ui_god_smoke.gd` adds Carve River to its modal edits and
  checks channel strength and ribbon growth; `tests/perf_3d_probe.gd` adds river build,
  begin-patch and patch timings.
- **Find a realm or settlement (`/` or the left-rail Find… button):** a new directory dialog
  searches living realms and settlements as you type. Realm results match the realm name,
  ruler name or culture; settlement results match the settlement name or realm name. Each row
  shows the realm, government, ruler or people, and live counts cover results and the no-match
  message. Choose **Show** (or press Enter for the first match) to close the dialog, select the
  result, release any camera follow and move the camera to the settlement or realm capital. Each
  group lists at most 50 rows and adds a hint to narrow the search when it cuts the list. The
  last query stays selected when the dialog reopens, and one Escape closes the dialog even
  while the search field has focus (this also lets one Escape close other dialogs with a
  focused field). The saved query clears when the world closes or another opens. Long row
  titles are clipped with hover tooltips, a stale capital falls back to the realm's first
  settlement, and Enter reuses the listed matches. `tests/ui_smoke.gd` sends `/` and Escape key
  events and checks focus, single-Escape close, query select-all on reopen, live filtering,
  no-match and empty-query counts, the Show buttons for a settlement and a realm, follow
  release, the camera zoom target, Enter selecting the first match, and query reset. The web
  build was checked in the browser (`docs/screenshots/find-dialog.png`).
- **Download and play on Windows:** the repository root now holds
  `Worldseed-Windows-x64.zip` (about 37 MiB), a complete single-file Windows 64-bit build of
  0.11.0 with its embedded game data, `Play Worldseed.bat`, `README.txt`, `USER-GUIDE.md`,
  the project and Godot/font license texts, and a SHA-256 checksum file. `export_presets.cfg`
  gained a `Windows Desktop` preset (embedded PCK, `assets/icons/icon.ico`, product and
  version metadata), and `tools/package_windows.py` rebuilds the ZIP and checksum from the
  sources with Godot 4.8. Verified by extracting the PCK from the built `Worldseed.exe` and
  running `ui_smoke.gd` and `ui_god_smoke.gd` against it with Godot 4.8 headless (0 errors
  each); the ZIP was also unpacked into a fresh folder and checked. It was not launched on a
  real Windows machine in this sandbox; `.github/workflows/windows-smoke.yml` verifies the
  checksum, extracts the committed ZIP and launches the exe headless on `windows-latest`.
- **Realism dossier and checked documentation (`docs/REALISM.md`):** a reviewable realism guide
  in the style of Common Ground's `REALISM.md`, with named sources, what the code does now and
  the exact numbers it uses, honest deviations, 400-year soak targets with observed results,
  and a "What comes later" list. A machine-checked table of 46 numbers, 63 stored formula
  samples and prose formulas built from code constants are compared with the live helpers, data
  packs and constants by the 94-check `realism doc and version claims` test; the same test checks
  README and `docs/GAME_DESIGN.md` counts and formulas, and that version claims agree between
  `project.godot` (0.11.0), the title screen, the help credit, the user guide and `CHANGELOG.md`.
  Fixed doc contradictions
  found on the way: README called 0.12.0 a released version, `CHANGELOG.md` listed
  `[Unreleased]` below 0.11.0, `GAME_DESIGN.md` said "ten ways of looking at" the twelve-layer
  map, and `TECHNICAL_DESIGN.md` gave a stale military-check count. An independent audit then
  found prose formulas that had drifted from the code (Great Work admin term, epidemic chance,
  population-limit floor, forest and soil recovery, June rain cut), and those paragraphs now
  match the implementation. The document is linked from README.
- **Stronger determinism and save/resume checks:** determinism tests now also compare two
  fresh worlds from the same seed before simulation, check that named random streams repeat
  and are seeded apart, and confirm identical histories when the same Steward power is used
  on twin worlds. Save tests add a two-stage save/load/resume chain with exact state, army and
  random-stream equality, and check that a damaged binary copy falls back to an intact readable
  save while an intact binary copy wins over damaged JSON.
- **Great Work monuments on the map and in the settlement panel:** completing a Great Work now
  raises its monument in the realm's capital (`SettlementState.monuments`), and realms mark
  `CivilizationState.monuments_placed` so each realm is backfilled once. Monuments belong to the
  settlement where they stand, so they survive conquest and the fall of the realm that raised
  them. Capitals show their monuments above the town on the map: an arc of marble-and-gold
  structures shaped by category (viaduct arch, green-domed agricultural hall, observatory,
  ironworks, civic tower, amphitheatre, columned exchange or hall) at detail zoom, and
  category-coloured diamond markers at far zoom; monuments draw over army markers, show a tooltip
  on hover, and a click opens their settlement. The settlement inspector gained a **Great Works**
  section listing each monument with its category and description, and settlement history and
  the chronicle record each raising. Older saves backfill monuments for completed works once via
  `ProgressSim.ensure_monuments`; a capital-less realm places no stray monument, repeated
  backfill adds no duplicates, and a new world starts with none. The God Tools card **Great Works
  and monuments** raises any unfinished Great Work by divine will without years of labour, with its own
  truthful event and history wording ("By divine command…"), leaving any active project
  untouched. Automated coverage adds a 46-check `Great Work monuments` group plus map
  hover/click/inspector checks in the God UI smoke.
- **Crown ambitions (`AmbitionSim`):** every ruler adopts a defining aim for the realm from
  their persona and the realm's situation: a land of plenty (population), a full treasury
  (treasury), a wider realm (districts), a lamp of learning (technologies), a monument for
  the ages (Great Works) or a name for the age (prestige). The choice is a weighted roll
  shaped by aspiration, traits, food security, realm size, mastery and war; a new ruler
  (succession, election, coup or decree) picks a fresh aim. Founding rulers adopt quietly; each
  later adoption records a chronicle entry and a line in the ruler's history. The realm
  inspector and ruler inspector show the aim, a progress bar and a concrete count (people,
  gold, districts, technologies, Great Works or prestige), and the realm inspector lists the
  aim among its goals while unfulfilled. Fulfillment
  records a high-importance chronicle entry linked to the adoption entry, notes it in the
  ruler's history and the realm's decisions, and clears the goal. Ambitions are narrative
  arcs: they leave realm stats and AI choices unchanged. Ten ambition fields on
  `CivilizationState` save and load with legacy backfill; old saves adopt an ambition on
  their next month.

### Changed

- **Bookkeeping spike pass:** cached full land-distance components with exact per-depth
  truncation and terrain invalidation, cached coastal checks, and incremental region-count
  updates; cached annual law metadata/context, shared law utility evaluator with the restored
  `tax_efficiency` weight, cached settlement life bonuses and faith context, fresh canonical
  class dictionaries, in-place history trimming, and cheaper religion, politics, culture and
  civil-war annual work. Results and RNG order stay identical. Regression tests cover
  `land_distance` depth limits, the top-bar population cache, God Mode terrain invalidation,
  law-weight coverage and ownership counts (960 fast / 998 full checks).
- **Performance pass: CPU threads, exact-order caches, and lower draw cost:**
  - Settlement production, population needs/demography, and quarterly AI building scans now
    run on independent worker threads on desktop builds (`scripts/simulation/parallel_pool.gd`),
    with main-thread merges in the original order. Web builds fall back to the sequential path
    because the web preset has threads disabled. Ordered supply/demand operations make the
    parallel economy bit-identical to sequential execution.
  - New caches: static building/resource metadata, per-settlement building plans (services,
    upkeep, recipes) keyed by a building revision, border tables, reach distances, two-ring
    region sets, and land-distance tables; each is invalidated on the matching ownership or
    building change. Trade uses compact sorted buyer/seller arrays, cached partners with a
    quantized reachability signature, and integer pair keys; AI and construction reuse cost
    goods and reach sets and build explanation strings only for the chosen candidate.
  - Rendering and HUD: the live map reuses label text/sizes, style boxes, measured text widths,
    route geometry, settlement ranking, and a shared ellipse mesh; the top bar skips unchanged
    text, caches total population per tick, and restyles buttons only when their state changes.
    No visual elements or graphics quality settings were reduced.
  - Added a permanent benchmark `tests/perf_bench.gd` and a full report in
    `docs/PERF_REPORT.md`. Against commit `f80bf50`, average month time fell from 25.24 ms to
    15.25 ms over +100 years (1.66x), from 41.28 ms to 19.90 ms with a large population
    (2.07x), from 45.00 ms to 13.11 ms with 9 civilizations on a 64x42 map (3.43x), and from
    33.76 ms to 20.52 ms with a 100-year event history (1.65x), and from 27.29 ms to 13.26 ms
    over +1,000 years (2.06x). Serialized world state stays bit-identical to the baseline
    through 100 years. Raw results: `docs/perf_baseline_f80bf50.json`, `docs/perf_after.json`.
  - Correctness hardening: `land_distance()` now clips cached deeper tables to the caller's
    `max_depth`; terrain edits from God Mode clear every geometry, reach, border, trade-partner
    and army-path cache through one `WorldState.invalidate_terrain()` helper; abandoned
    settlements drop their plan cache; and forced HUD refreshes clear the cached population so
    God Mode population edits update the top bar at once.
  - Verified: 914 fast checks, 952 full checks including the 400-year soak, 233 deep checks,
    and both UI smokes pass; determinism with threads on/off matches and a 1,200-month
    standard-seed state hash still matches the baseline after the hardening fixes.
- **Visual clarity and responsiveness overhaul:**
  - **Sharp rendering:** the world map now draws static terrain, settlements and borders into
    a crisp native-resolution baked texture (SubViewport, redrawn on pan/zoom settle and content
    changes) and keeps only labels, units, selection, citizens, trade traffic, atmosphere and
    the tooltip on the live layer. Fonts use explicit `FontVariation` weights (body 520, display
    560) instead of the raw variable-font defaults (200/300) that made text look thin and fuzzy;
    dim/faint text and panel borders gained contrast; 2D MSAA is off (unsupported by WebGL).
    Hover monolith glow, capital-star and settlement-label spacing, army-name collision
    skipping, and soft elliptical mist replace the old overlapping cloud discs.
  - **Simulation speed:** trade reachability now uses shared cached BFS land-distance tables,
    cached owned-land reach sets, partner-set dictionaries and reused same-civilization route
    data, invalidated when region ownership changes. A year-101 test month fell from about
    99 ms to about 25 ms (economy 1520 ms to 256 ms over 24 months); all trade rules and
    deterministic results are unchanged.
  - **Instant interface:** clicking a month or year button now starts a single bulk step
    instead of rebuilding the inspector and queueing UI nodes every month. Multi-month and
    +10 Years steps run asynchronously in `_process` (12 ms slices, first slice 7 ms) with
    "Advancing history… N / M months" progress in the top bar and the map bake paused during
    steps. Live inspector refreshes are throttled to 350 ms while actions, selection, pause and
    modal close refresh immediately; ticking UI slices are capped at 120 ms; modals pause map
    animation; save-slot listing validates readable world data first and caches metadata by
    file size and modification time. Click handlers measured 22–62 ms natively instead of
    seconds-long freezes. Opening a modal, changing speed or returning to the title screen
    cleanly ends an active step; extra step clicks extend it. Trade routes bake under
    settlements with live flow glints, and light river glints and smoke stay on the live
    overlay, while the bake signature also tracks forest, soil, infrastructure and
    denomination changes.

### Fixed

- **Preview startup on a fresh checkout:** `start_preview.sh` now gives a newly launched
  supervisor five seconds to take its lock before treating a missing lock as a failed start.
  Without this, a clean checkout could print "did not become healthy in time" immediately
  while the supervisor was still starting, and the preview came up a moment later.
- **Damaged saves are refused instead of half-loaded:** `SaveManager` calls
  `WorldState.validate_dict` before building state, so the schema sits beside
  `to_dict`/`from_dict`. It requires whole world dimensions, calendar and seed; complete region
  records with matching ids and coordinates; settlements with names, unique ids, in-map regions,
  valid realms, non-negative populations, age cohorts and numeric stock/buildings/services
  dictionaries; realms with names, data-pack governments, core stats and dictionary sections;
  resolved region owner/settlement links; dictionary entries in event/history/trade/war/army/
  battle/revolt/religion lists; and random-stream states as signed decimal strings or whole
  numbers. Sparse
  records that would otherwise be filled with defaults are refused. Saves with non-object
  metadata or non-string binary-copy fields are rejected at parse time. An intact hash-verified
  binary copy now loads even when the readable `world` is missing or not an object. A damaged
  save returns a readable message and no world, never a partial world; refused loads leave no
  temporary files. A structurally damaged primary save falls back to a validated `.bak`
  backup, and slot info marks it corrupt with a usable backup. Legacy saves without newer deep
  sections still load.
- **God Mode army orders persist:** armies spawned with Spawn Army now carry a manual hold order, so automatic surplus disbanding and automatic war orders no longer remove or redirect them on the next month. Hold Position now keeps an army in quarters even in an enemy district and clears its target. The God military card pins the last selected army while a district, settlement, building or citizen is selected for a destination, adds a **March / siege destination** picker and a **Clear Pinned Army** control, and resets the picked destination when a different army is selected so orders never go to the previous army's target.
- **Title screen, seed preview and camera follow:** closing a dialog from the title menu restores the title menu instead of leaving a bare map. Typing a New World seed waits 0.45 s before regenerating the preview, so typing no longer freezes the page. Zooming the map cancels follow mode with a toast. Camera follow and easing now snap correctly under Reduced motion and keep redrawing while the camera moves.
- **Map legibility for warfare:** army strength numbers now sit inside the dark strength plate above the morale and strength bars, so they stay readable at every zoom. Army markers, flags, strength plates, rebel standards and hit areas are larger, and a click on an army's strength plate or flag now selects it. Click priority first tests the central clash icon of an active battle (`WorldMap._battle_core_at`) inside its tight core radius so a battle is clickable even when army plates overlap it; outside that core it prefers armies, then revolts and battles, then buildings, settlements, citizens and districts. Battle markers, clash animations and outcome feedback draw in every state, including wars with no active siege. Ended battles show their outcome pill for two months and then shrink to a quiet ring; older outcome markers are skipped unless selected. Occupied-district hatching is wider and bolder so it remains visible around settlement, army and battle markers. Military pills use rectangle collision avoidance: battle pills and their round/loss captions are reserved first, army flags and strength plates are reserved next, and siege and REVOLT pills shift down (or up if needed) so overlapping markers in one district stay readable.

- **Toast fade callbacks:** toast notifications now capture only the panel instance id and kill
  any replaced toast's tween, removing freed-lambda errors during rapid God Mode and Manage actions.
- **Settlement faith and culture mixes at dawn:** `CultureSim.initialize_world` and
  `ReligionSim.initialize_world` populate local settlement mixes immediately, so new worlds and
  their saved copies match exactly from year 1.
- **Preview server entry point:** `dev_server.py` now serves the Web export as the project's single
  preview command. It binds `0.0.0.0` (honoring `PORT`/`HOST`), resolves paths from the repository
  root, answers `/healthz`, and auto-exports `build/web` when it is missing or older than the game
  sources, downloading the official Godot 4.8 Linux binary if needed. `start_preview.sh` is a
  working-directory-independent wrapper, and `package.json` adds `dev`, `start`, `preview`, and
  `build:web` scripts. README, technical design, decisions and playtesting notes document the
  Freebuff project Startup script (`bash start_preview.sh`) that starts the server in new Cloud
  chat workspaces; that Freebuff UI setting is not stored in the repo and is now set for the
  World-Sim project (see the Added entry below).

### Added

- **Preview auto-restart supervisor:** `preview_supervisor.sh` keeps one `dev_server.py` child alive under an exclusive lock and restarts it after about one second when the child exits or is killed. `start_preview.sh` is now the idempotent one-command entry point: it starts the supervisor detached in its own session, waits for `http://127.0.0.1:3000/healthz`, and on later runs reuses the running stack; `--foreground` runs the supervisor in the terminal, and `package.json` adds `preview:foreground`. Each start still downloads Godot only when missing and rebuilds `build/web` only when the export is missing or older than the sources. The Web export preset now excludes `out/*` so temporary screenshots never enter the `.pck`. Observed: after `kill -9` of the server, `/healthz` answered 200 again after about 1.25 s; a preview reload during a second kill once more showed the WORLDSEED title screen (version 0.11.0, New World / Load World / How to Play / Settings) with `/healthz` and `/index.pck` both 200 and no app console errors; touching `project.godot` plus killing the server made the supervisor rebuild the stale export in about 5 s. In a reset simulation (server and supervisor stopped; runtime files, `build/` and the Godot binary removed), the preview URL returned `container_unreachable`, and one run of `bash start_preview.sh` restored `/healthz` 200 and the title screen in 6 s. The project's Freebuff Startup script is now `bash start_preview.sh` (set from the signed-in Freebuff web app, revision 1, read back and seen in the settings page). Freebuff's in-app help says it runs once in each new Cloud chat workspace before the agent starts and that existing workspaces are unchanged; a real machine restart, or a run in a new workspace, was not observed. After a platform runner restart killed all sandbox processes, one run of the command brought the preview back in 0.5 s (existing build reused).
- **Living-world transformation (0.10.0):**
  - **Painted living map:** `WorldMap` was rebuilt as a custom-drawn organic world: blob-polygon
    islands and coastlines with shallow-water halos, biome shading, individual trees, mountain
    relief, hills, snow, wetlands, agricultural fields, animated rivers, curved roads and
    bridges, trade routes, caravans, boats, birds, smoke, weather clouds and ocean waves.
    Settlements render distinct clusters for tribal camps, villages, towns, cities, capitals,
    fortified, coastal, industrial, scholarly and religious centers, with architecture tinted
    by culture and visible growth from housing, walls, temples, markets, workshops, civic keeps,
    barracks, docks and mills. Animated representative citizens move around settlements.
    Smooth zoom, pan, focus on double-click, focus/follow camera, tooltips, selection highlights,
    quality presets, LOD, reduced motion and animated-citizen/weather toggles.
  - **Deep culture simulation (`CultureSim`):** realm culture identities track language,
    traditions, customs, architecture, clothing, cuisine, norms, family structure, education,
    art, music, values and historical identity, evolve over generations and spread through trade,
    diplomacy, migration, faith, education and conquest. Cultures can be transformed in God Mode.
  - **Deep religion simulation (`ReligionSim`):** natural emergence with founders, prophets,
    deities, doctrines, texts, clergy, rituals, festivals, holy sites and influence; spread via
    trade, migration, diplomacy and conquest; reforms, tolerance, secularism, state religions,
    theocracies, syncretism, religious conflict, conversion and denominational schisms.
  - **Society and individuals (`SocietySim`):** twelve society types (tribal, feudal, clan,
    merchant republic, agricultural, nomadic, industrial, centralized empire, federation,
    theocratic, democratic, aristocratic), class wealth, social mobility, and representative
    citizens with names, ages, families, occupations, class, wealth, aspirations, personalities,
    values, fears, loyalties, beliefs, culture, faith, relationships and personal histories.
    Rulers, governors and notables gain personas independent of the original worldgen stream.
  - **Government evolution (`GovernmentSim`):** thirteen governments (six original plus feudal
    monarchy, merchant republic, clan chiefdom, centralized empire, federation, democratic
    republic, dictatorship), with successions, elections, coups, revolutions and reforms driven
    by stability, ruler traits, society and faith. `effects.gd` applies culture, society and
    faith modifiers, and religious institutions influence laws and politics.
  - **Complete God Mode:** fourth role `god` with guarded `GodMode` actions and a `GodToolsPanel`
    modal covering realm creation/destruction, settlement founding, district claims, population
    and resource editing, terrain and climate reshaping, planting/reforming faiths, transforming
    cultures, government changes by decree/election/coup/revolution, ruler replacement,
    inspiration and charisma, technology and law granting/repealing, forced treaties and wars,
    and triggered golden age, plague, migration wave, revival, rebellion and discovery events.
    Actions record chronicle entries and validate targets; God Tools button, `G` shortcut and
    draft state that persists while the modal is rebuilt.
  - **Living UI:** Religion and Society layers (twelve total) with layer swatches, legend and
    tooltips; citizen, building and religion inspector panels; Follow buttons; deep Culture,
    Faith, Society, classes and citizens sections in realm and settlement inspectors; notable
    persona display; `+ 10 Years`; chronicle Religion/Society filters; rewritten Help; new
    settings for graphics quality, animated citizens/traffic, clouds/weather and soft population
    limits; version bumped to 0.10.0.
  - **Compatibility and safety:** deep fields are serialized and normalized, old saves gain
    cultures, faiths, societies and citizens on load via `ensure_world`, population limits slow
    births without removing people, and save round-trips preserve the exact state hash.
  - **Simulation pacing and stability:** frontier growth (`CivilizationAI._claim_frontier`)
    absorbs adjacent unoccupied districts slowly once a realm is settled, so long campaigns keep
    living borders; dawn government selection keeps the six founding-era constitutions so older
    deterministic worldgen expectations hold while new constitutions emerge in play and God Mode;
    elections no longer drift realm personality toward one temperament; capstone Great Works use
    diminishing returns on research points so final projects remain multi-decade efforts.
  - **State-consistency fixes:** settlement faith mixes follow realm faith changes; God
    population edits keep citizen rosters at 2–6; former rulers are not duplicated in notables;
    constitutional change records one event; follow targets clear when their target disappears;
    settlement layouts and buildings refresh on the painted map when settlements or buildings
    change; loaded saves re-link a ruler's court entry to the ruler object so mid-campaign
    continuation stays deterministic.
  - **Tests:** new `tests/deep_sim_tests.gd` (233 checks) and `tests/ui_god_smoke.gd`; README,
    User Guide, Roadmap and Changelog updated.
- **Late-game Great Works with exclusive traditions:** mastering all 37 sciences records a
  mastery milestone event and opens 13 Great Works (`data/works/great_works.json`): four common
  works (Grand Trunk Railway, Agricultural College, Public Health Institute, National Academy of
  Sciences) and three mutually exclusive traditions. **Commerce and Communications** offers
  Central Bank, Telegraph and Post Service, and the capstone Grand Exchange; **Industry and
  Enterprise** offers Model Ironworks, Grand Exposition, and National Steelworks; **Civic and
  Culture** offers Civil Service College, National Museum, and National University. Starting the
  first branch work locks the realm to that tradition and forecloses rival branch works, so each
  realm completes at most seven works. Branch works unlock at 2 completions, except the second
  Commerce and Industry works at 5 (both Civic branch works unlock at 2); capstones
  require 6 completions and have multi-decade efforts (9,000, 8,400, 9,300) with different
  prestige (20, 22, 24) and effects, so paths remain distinct and can stay under construction at
  year 400. AI rulers weigh a ruler-trait/personality tradition affinity. Legacy saves are
  reconciled by one helper, `ProgressSim.reconcile_tradition`, used by gameplay, UI and soak
  checks: the stored tradition wins; otherwise an active branch work defines the tradition and
  its branch is persisted when it completes; otherwise a single completed branch is inferred;
  mixed completed branches with no active branch work stay open. `great_work_tradition` persists
  in saves. Each
  realm builds one at a time from scaled treasury and pooled settlement goods; monthly progress
  comes from research output and administrative efficiency; completion applies permanent modifiers,
  grants prestige, and records causally linked `work` events. The Manage realm panel gets a Great
  Works section with the chosen tradition, accessible-path completed count (13 before choosing,
  seven after), branch labels, locked-rival reasons and Start buttons; completed paths show an
  all-complete message and AI goals stop asking for another work; the Atlas gets a Works column
  with the same path count, tradition line and Great Works section; the Chronicle gets a
  Great Works filter; AI goals name the active work; and a new final era (Age of Great Works)
  opens once every living realm has mastered all sciences and the living realms have completed at
  least twice as many Great Works as there are living realms. Existing saves without the new
  fields load normally; legacy full-tree saves gain their mastery event on the next monthly step
  and legacy realms with works from one branch infer that tradition.
- **Spark of Insight after mastery:** once a realm has mastered every science, Spark of Insight
  adds 50 progress to its active Great Work (and can complete it), and refuses cleanly when no
  work is active instead of reporting that all research is done.
- **Historical soak test:** `tests/soak_core.gd`, `tests/soak_worker.gd`, and `tests/soak_test.gd`
  simulate three seeded 400-year worlds in parallel (Small harsh at volatility 1.4, Small gentle
  at volatility 0.6, and Large harsh at volatility 1.15, four realms each). They check finite and
  non-negative stocks, prices, treasuries, population and needs; price bands against base values;
  population survival, growth from founding bands into cities, decline or abandonment, and
  gradual growth without teleport booms; meaningful technology progress without finishing the
  tree in the first century; Great Works starts and completions after mastery with exclusive
  traditions, foreclosed rival works, active works at year 400, completions after year 375,
  non-uniform end-state prestige, and the final Age of Great Works era; wars declared and
  concluded with a total-war ceiling and per-pair cap and
  treaties signed in both halves and the final century without permanent war or universal peace;
  every settlement fed and connected to a working market chain (multi-settlement realms keep
  active routes, every settlement keeps trade-eligible market access after the three-year warmup
  except short single-year gaps, and single-settlement realms operate their local market);
  chronicle growth, multi-step causal links, and reference-safe compaction; and a year-240 save
  that round-trips to the same state and continues identically for 20 years. Work timing,
  completions, late years, rival-completion checks and foreclosed counts are derived by a small
  metrics builder from the collected `work_events` timeline and live state
  (`ProgressSim.foreclosed_work_count`), with duplicate fields and null placeholder save keys
  removed from reports. The soak is part of `tests/run_tests.gd` (914 fast checks plus 38 soak
  checks, 952 total) and CI; `-- --no-soak` skips it for quick development runs.
  Standalone reports are written under `user://test_soak_results/`.
- **Regression checks:** trade partner cache keys are tested against infrastructure and sea-trade
  changes; the migration probe now grows a copy of the short-run world until a connected
  same-realm settlement pair exists and proves real movement; save tests cover custom-modifier
  round-trips, legacy blob-less saves without saved modifiers, and legacy full-tree saves without
  the new Great Works fields; the UI smoke test starts a Great Work through the Manage realm panel
  handler; table-driven tradition checks cover all three branch paths, rival refusals without
  spending, capstone gates, seven-work completion, accessible-path counts, AI goals on a completed
  path, and legacy reconciliation (single branch, active rival branch precedence, mixed completed
  branches staying open, completion persisting the active branch, and real foreclosed counts).

### Changed

- **Long-run balance:** technology costs now scale by era (37 technologies, 40,450 total
  research), population research scales down with population size, and knowledge diffusion is
  slower; demography is food-limited so populations settle near what their land can feed;
  housing capacity is 3,300 per house; capitals are guaranteed local deposits of copper, iron,
  coal, stone and clay; government costs include a progressive share of tax revenue; the City
  tier now starts at 2,000 people (Metropolis at 6,000, Town at 900, Large Village at 300).
- **Diplomacy and war pacing:** non-aggression pacts and alliances have terms and renewal gaps,
  and expire or are renounced when relations fall; quarterly border and court incidents reduce
  goodwill and cite recent shared events; peace truces start at 12 years, grow by 4 years for each
  earlier war between the same pair in the last 60 years (capped at 32), and war cooldowns are 15
  years. AI war scoring penalizes recent own wars (30 years) and recent wars against the same
  target (45 years), requires war exhaustion at or below 0.38, and rolls at 2%–18% monthly chance,
  so wars end, realms recover, and one weakened neighbour is no longer raided every decade.
- **Late-game pacing:** after the technology tree finishes, research points and administrative
  capacity keep shaping the realm through Great Works; world eras can advance to Age of Great
  Works. The realm inspector and Atlas report completed works against the realm's accessible path
  count (13 before choosing a tradition, seven after), show an all-complete message when the path
  is done, and AI goals stop asking for another Great Work once nothing remains accessible.
- **Shared helpers and dead-code cleanup:** `ProgressSim` now uses `ConflictSim.total_pop` as its
  single realm population total, `war_strength_ratio` is shared by scoring and rationale, and the
  unused `available_works` helper was removed. `ProgressSim.reconcile_tradition` is the single
  legacy-save rule shared by gameplay, inspector, Atlas and soak checks, with
  `ProgressSim.foreclosed_work_count` deriving foreclosed works from realm state. `soak_core.gd`
  collects a `work_events` timeline and uses `_build_work_metrics` for derived work metrics and
  the event-based rival-completion check, so reports omit duplicated aliases/last-element copies
  and non-profile-0 profiles omit save status keys instead of writing `null`; the soak scans every
  war declaration and war record for penalty causes and checks exclusive traditions, foreclosed
  works, active works at year 400, late completions after year 375 and non-uniform end-state
  prestige. The test-only war penalty-cause scanner now lives in `tests/war_checks.gd` instead of
  production `conflict_sim.gd`, and redundant all-works test scaffolding was replaced by exact
  seven-work path checks. The tradition test group is table-driven (30 checks, with the same
  per-branch assertions plus legacy mixed-completion coverage); the
  main suite adds focused checks for score penalties, weariness/cooldown gates, pro-war rationale,
  an integrated `ai_quarterly` declaration, and lost-start-event completion text.
- **Great Works branch data and balance follow-up:** replaced the temporary four-decimal, 35%
  interpolated branch package with small human-authored two-decimal effect sets for the six
  exclusive works (Central Bank, Telegraph and Post Service, Model Ironworks, Grand Exposition,
  Civil Service College, National Museum), leaving capstones and every conflict, truce, cooldown,
  weariness and treaty rule untouched. Fresh 400-year soaks show Large harsh at 24 wars / 49 active
  war years / max 9 per pair / 5 last-century wars and 7 last-century treaties with a 24-point
  prestige spread, three late completions and one active work at Y400; Small harsh is exactly
  unchanged from the previous pass (7 / 15 / max 7 / 2 / 9), and Small gentle is 26 / 54 / max 11
  / 8 / 10 with a 32-point spread. The tuned target of 23 / 46 / 8 / 4 / 6 was not reached; the
  measured authored-effect and capstone-timing trade-off curve is recorded in
  docs/PLAYTESTING.md.
- **Performance:** lazy settlement indexes, cached neighbours/borders/trade reach, reused context
  objects, staggered annual AI construction, stock caps, and reduced economy hot-loop work. The
  performance pass was measured on a two-core VM; the latest full-suite timings are recorded in
  `docs/PLAYTESTING.md` section 11.

### Fixed

- **Save loading preserved modifiers:** `SaveManager.load_slot` trusts saved civilization
  modifiers and only refreshes empty ones, so loaded worlds continue on the exact saved timeline.
- **Save JSON fallback works:** when the exact binary blob is missing or damaged, the loader now
  returns the readable `world` dictionary instead of the whole save envelope, so blob-less saves
  (including older or repaired files) load and empty modifiers are refreshed.
- **Trade partner cache stays current:** the partner-list cache key now includes settlement
  infrastructure (as the floored same-civ overland reach), trade capacity and sea-trade modifiers,
  and region ownership changes invalidate it, so infrastructure upgrades, disasters, sailing and
  captures cannot leave stale market partners.
- **Chronicle compaction kept IDs stable:** event IDs increase monotonically, dropped entries are
  never renumbered, and references to removed events (causes, followed-by, wars, anomalies,
  settlements, and civilization mastery and Great Works pointers) are cleaned so compaction
  cannot break links or duplicate IDs.
- **War decisions and causes are separate:** AI target gating and scoring are pure helpers
  (`ai_can_seek_war`, `war_score_for_target`, shared `war_strength_ratio`; including the own-war
  and repeat-pair weariness penalties and the 0.38 exhaustion/cooldown gates), while
  `war_rationale` builds the pro-war cause text passed to `declare_war`. Declaration events and
  saved war records cite only those motives; no weariness penalty sentence can leak into a cause.
- **Great Works report honest durations:** a completion whose start event was lost says "After
  long effort" and omits the dead cause id instead of inventing a one-year build; one-year
  completions read "After 1 year". AI war declarations cite recent diplomacy or politics events
  when present, and battles, captures, eliminations and peace treaties cite the war's cause chain.
- **Diplomacy produced deadlocks:** mutable relations, missing pact renewals and non-expiring
  alliances could freeze a world into permanent war or permanent peace; pacts, incidents, and
  truces now evolve across the whole campaign.
- **Market and food accounting:** flour is edible when no baker is present, and economy
  accounting no longer leaves negative stocks or permanent zero prices.

## [0.11.0] - 2026-12-16

### Added

- **On-map armies (`ArmyState`, `ArmySim`):** living realms raise armies by recruiting real
  people from their settlements (0.05 gold per soldier, paid from the treasury as available;
  unpaid levies arrive with lower spirits), maintain them with monthly treasury upkeep, and
  return disbanded soldiers to the population. Army target strength scales with the realm's military, ruler traits and
  population; war raises it to about 45% of military power and peace lowers it to about 18%.
  Armies path across land with weighted A* routing (mountains, wetlands, forests and deserts
  cost more), suffer terrain and distance attrition, recover or lose supply by pay, desert when
  the treasury cannot pay, and have distinct strengths, morale, supply, status, home region and
  a named notable commander with personality, traits and one of six personal ambitions (shown
  in the court and inspector; commander martial skill, traits and the ambition trait shape
  battle power). Armies reinforce from home, retreat after defeat, are cleaned up when a realm
  falls, and are
  serialized with old-save backfill and deterministic continuation.
- **On-map battles (`BattleState`):** hostile armies in the same district intercept each other
  and fight multi-round battles. Each round weighs strength, commander martial skill, technology,
  morale, terrain defence, river crossings, walls and fortifications, with bounded damage and
  civilian losses. Results update casualties (soldiers and civilians), population, morale, war
  score, war exhaustion and realm military power; losing armies retreat or are destroyed; every
  battle is a linked chronicle entry with place, terrain, generals, losses and outcome.
- **Sieges and occupation:** armies march on enemy settlements, besiege them over months with
  progress driven by strength, siege craft, fortifications and supply, and either breach the
  walls or withdraw. Captured settlements and their districts transfer to the captor, record
  `occupied_from`/`occupied_year` markers and a capture event, and remain with their holder at
  peace; a decisive war score without occupied ground takes a frontier district as indemnity,
  and indemnity districts are ceded outright rather than hatched as occupied. Occupation marks
  clear when peace is signed, a realm is eliminated, or a war otherwise ends, and the capture
  chronicle reports the true siege duration across year boundaries. Peace and truce outcomes,
  cooldowns and exhaustion now reflect the map result, and regular peace goes through the
  existing diplomacy/truce system. Eliminated realms have their armies removed cleanly.
- **Civil wars and rebellions (`CivilWarSim`, `RevoltState`):** annual risk is computed from
  class satisfaction and faction power/loyalty, religious minority share and toleration, culture
  minority share, distance from the capital and government type, unrest and stability, plus
  blocked personal aspirations among the settlement's citizens; existing crisis secession events
  now delegate to the same cooldown-aware system. Above the threshold (0.72, with a 36-year
  cooldown per realm) a breakaway `CivilizationState` forms with `is_rebel`, parent realm, cause,
  government, ruler, capital, territory, population, army, colours and a real civil war
  (`WarState.is_civil_war`, `revolt_id`). Causes are autonomy, class, religious and pretender
  revolts; a one-settlement realm can also split when it holds a frontier district for the
  rebel capital and the crisis is severe (risk 0.88+). Active revolts collapse when their last
  district is lost; capturing the parent capital wins independence. A war resolution settles them as independence,
  autonomy, reform or suppression, changing borders, government type, ruler, constitution, laws,
  autonomy regions/level and realm statistics. A won independence leaves the breakaway state
  alive with its own government, ruler and laws, under a mutual 18-year truce with its parent;
  `parent_civ_id` keeps the kin link for scholarship sharing. The realm inspector and God Mode
  treat an independent former breakaway as sovereign rather than an active rebel faction, while
  its protected `is_rebel` marker keeps it outside AI war pools so 400-year successor
  demographics stay stable. Negotiation picks autonomy or reform by war score. Successor states
  inherit the parent's sciences at secession and share later discoveries while at peace, and the
  Age of Great Works still opens when a tiny late-born successor trails by a single science
  while the other living realms are fully learned and the works threshold is met, so late civil
  wars cannot permanently strand the world outside its final age.
- **Map presentation and interaction (`WorldMap`):** animated army banners and moving figures in
  realm or rebel colours with strength bars, commander/status labels and march/siege/retreat
  states; animated battle clashes with side arrows, health bars and outcome flash; distinct
  siege rings, occupied-district hatching and rebel realm borders/territory; a clickable red
  rebel standard marks the capital of each active civil war, rebel-held districts open the
  revolt panel, and army strength bars now show absolute manpower rather than a constant
  fraction; tooltips and clickable selection for armies, battles, revolts and rebel realms;
  camera follow for armies. The in-game How to Play now covers armies, battles, sieges, revolt
  panels, rebel-standard clicks and the God military card, and the title screen/help credit
  show 0.11.0.
- **Inspectors and God Mode:** new army, battle and revolt/rebel panels (clickable links,
  commanders, orders, casualty summaries, outcome causes) and extended realm, war and world
  overview sections. `GodMode` and the God Tools panel gained a military card: spawn, strengthen,
  march, besiege, hold and disband armies, and trigger, join (rebels or parent), name and resolve
  civil wars as independence, autonomy, reform or suppression, all without resetting the world.
- **History and statistics:** wars, battles, sieges, captures, revolts, civil wars and outcomes
  record typed `war` chronicle entries with causes and consequences, readable in the existing
  timeline/chronicle filters and detail view; world snapshots add war, battle and revolt counts.
- **Tests and verification:** the `_test_military_and_revolts` group (121 checks now) covers
  determinism of army materialization and seeded battles, commanders/ambitions, population and
  ruler effects, recruitment/disband/upkeep, pathing and attrition, battle outcomes and events,
  sieges, capture and occupation (including occupation marks clearing at peace and elimination),
  every civil-war cause/outcome, God actions, save/load continuation and legacy-save backfill,
  snapshots and chronicle entries; UI God smoke now exercises army, battle and revolt
  inspectors, army follow, God military/civil-war controls and the clickable rebel-standard map
  marker. Web export rebuilt (0 script errors on load; the full suite is now 952 checks).

## [0.9.0] — 2026-12-15

First complete playable release: a deterministic, data-driven living-world
simulation built with Godot 4.8 Stable and GDScript, playable in the browser
and on desktop.

### Added

- **World generation** from a seed: hex worlds in three sizes (32×20, 40×25,
  50×30), land-share and volatility controls, continents, climate, biomes,
  rivers, lakes, resource deposits, starting cultures, realms, rulers, and
  capitals.
- **Three roles**: Observer (watch only), Steward (four world powers with
  cooldowns), and Manage (govern one realm: build, upgrade, found settlements,
  set taxes, pass laws, choose research, reform the government, and conduct
  diplomacy).
- **Living simulation** with interlocked systems: seasonal food production and
  real inventories for 20 resources; 30 buildings across production chains;
  supply-and-demand prices; inter-settlement and inter-realm trade routes;
  taxes, treasuries, and government costs; class structure, needs, and
  migration; 37 technologies in 4 eras with research and knowledge diffusion;
  13 governments, 13 laws, legitimacy, factions, reforms, and secession;
  relations with explained reasons, gifts, treaties, embargoes, and unions;
  wars with battles, occupation, exhaustion, truces, and elimination; 5
  disasters plus epidemics and climate anomalies; named rulers, governors, and
  notables with traits and histories.
- **Causal chronicle**: every event records what happened, where, when, who,
  why (with linked earlier entries), what happened at once, and what followed.
  The chronicle can be filtered by type and traversed by cause and consequence.
- **Twelve map layers**: Terrain, Political, Population, Climate, Resources,
  Economy, Infrastructure, Trade, Culture, Religion, Society, and Environment, with hover
  tooltips, pan, zoom, markers, borders, routes, and selection.
- **Interface**: main menu with live world backdrop, New World dialog with a
  real generated preview, realm/settlement/district/notable/war/route
  inspectors, world atlas with rankings, diplomacy, trade leaders and charts,
  world powers, settings, help, game menu, toasts, and a live ticker.
- **Saves**: six slots plus autosave, atomic writes, automatic backup and
  recovery from a damaged primary file, version rejection, exact binary world
  copy with a readable JSON fallback, and deterministic continuation after
  loading.
- **Accessibility**: high-contrast mode, colorblind-safe realm palette,
  reduced motion, and three text sizes.
- **Content packs** under `data/`: 20 resources, 30 buildings, 37 technologies, 13 Great Works,
  13 governments, 13 laws, 8 cultures, 12 leader traits, 5 disasters, and
  epidemic parameters.
- **Automated checks**: 914 fast simulation/data checks plus 38 soak checks (952 total) and a
  headless UI smoke test, plus GitHub Actions CI.
- **Documentation**: game design, technical design, inspiration notes,
  decisions, playtesting notes, user guide, roadmap, and this changelog.
- **Web export** preset (no threads) and a small local static server
  (`dev_server.py`).

### Fixed during development

- Food consumption ratio used `available / need`; it now uses `need / available`.
- Spoilage now distinguishes durable goods from food and overflow stocks.
- Inter-realm trade volume was being read from the wrong dictionary key.
- World size presets were ignored unless width/height were passed explicitly.
- Faction `interest` text was destroyed by save/load (cast to a number).
- Recomputing services on load made loaded games diverge from the saved world;
  saved values are now trusted, and an exact binary copy prevents JSON float
  drift so loaded saves continue deterministically.
- Yearly snapshot satisfaction and food coverage were divided by settlement
  count instead of population.
- Scrollable dialogs shrank to their minimum width; cards blocked mouse-wheel
  scrolling; the settings dialog body collapsed to zero height.
- New World preview biome chips showed "Ocean" for every land biome.
- Top-bar date line was clipped in Manage mode.
- Founding-site titles were clipped mid-word; titles now wrap beside the action button.
- The Powers dialog and the action code each validated targets separately and could disagree;
  both now use one `Simulation.power_target_status` function, including trade-route and war
  selections.
- The UI smoke test wrote into real player save locations; it now uses an isolated test directory.
- Unused helper code and a duplicated inspector refresh were removed.

### Known limitations

- English only; no audio; keyboard shortcuts are limited to gameplay keys
  (Space, 0–3, F, T, Esc).
- Saves live in the browser/device local storage only; there is no cloud sync.
- Very long campaigns eventually condense the oldest routine chronicle entries
  (importance 1) once the archive passes 9,000 entries.
