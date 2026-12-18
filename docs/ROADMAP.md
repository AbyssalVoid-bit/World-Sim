# WORLDSEED — Roadmap

This roadmap is a direction, not a promise. Items are ordered by expected value.

## 0.10 — The living-world transformation (delivered)

**Goal:** turn the working simulation into a deep, interactive, painted world.

Delivered in this pass:

- **Painted living map:** organic coastlines and islands, layered biome shading, individual
  trees and vegetation, mountain relief, animated rivers, curved roads and bridges, fields,
  ports, animated caravans, boats, birds, smoke and weather clouds; settlement clusters that
  grow with population, tier, culture and buildings; animated citizens; tooltips, selection
  highlights, smooth zoom, focus on double-click, camera follow, quality presets and LOD.
- **Deep sims:** `CultureSim` (identity, traditions, architecture, language, values, evolution
  and spread), `ReligionSim` (emergence, founders and prophets, doctrines, texts, clergy, rituals,
  festivals, holy sites, spread, reform, syncretism, conflict, tolerance, secularism, state faiths
  and schisms), `SocietySim` (12 society types, class wealth, mobility and representative
  citizens with aspirations, personalities, values, fears, loyalties, beliefs and histories),
  `GovernmentSim` (successions, elections, coups, revolutions and reforms across 13 governments),
  plus persona fields on rulers, governors and notables.
- **God Mode:** a complete fourth role with a God Tools modal covering realm creation and
  destruction, founding settlements, claiming districts, population and resource editing,
  terrain and climate reshaping, planting and reforming faiths, transforming cultures, changing
  governments, shaping rulers, granting or revoking technology and laws, forcing treaties or wars,
  and triggering condition-driven events, with role guards, chronicle entries and saves.
- **Living UI:** Religion and Society layers (12 total), citizen/building/religion inspector
  panels, Follow camera, deep Culture/Faith/Society/citizens sections in realm and settlement
  inspectors, +10 Years, extended chronicle filters, help and settings.
- **Performance and compatibility:** graphics quality, citizen/weather toggles, soft population
  limits, deterministic saves with exact deep-state round-trips, and backfill of old saves.
- **Pacing and border life:** slow frontier growth absorbs unoccupied districts next to settled
  realms so neighbors meet and wars remain possible across long campaigns; dawn government picks
  keep the six founding constitutions; ruler elections stay anchored to realm temperament;
  capstone Great Works have diminishing returns on research points so final projects remain
  multi-decade efforts.
- **Verification:** deep-system tests, God UI smoke, existing tests and 400-year soak kept green.

## 0.11 — Living warfare and civil wars (delivered)

**Goal:** make war visible on the map and internal conflict a real system.

Delivered in this pass:

- **Armies:** first-class recruitable, movable `ArmyState` units with real population

  recruitment and returns, weighted A* land pathing, terrain/distance/supply attrition, treasury
  upkeep and desertion, named commanders with personalities and ambitions, and AI operational
  orders (intercept, march, siege, retire, reinforce).
- **Battles and sieges:** hostile armies intercept and fight seeded multi-round battles shaped by
  strength, command, technology, morale, terrain, rivers and fortifications; casualties update
  population, morale, war score and exhaustion. Sieges last months and succeed or fail; captured
  settlements transfer with their districts, stay changed in peace, and decisive war scores win
  frontier indemnities. Peace and truces use the existing diplomacy rules.
- **Civil wars:** condition-driven annual risk (class, faith, culture, distance, society,
  government, stability, autonomy) and crisis secessions share one system; revolts create real
  breakaway realms with territory, capital, ruler, army, colours and a civil war, resolving as
  independence, autonomy, reform or suppression and changing government, ruler, laws and borders.
- **Presentation and controls:** animated army banners/figures, battle clashes, siege rings,
  occupied hatching and rebel borders on the map; clickable armies, battles, revolts and rebel
  realms with inspectors; army camera follow. God Tools can spawn, strengthen, march, besiege,
  hold and disband armies and trigger, join or resolve civil wars live.
- **History, saves, tests:** chronicle and snapshots record wars, battles, conquests, revolts and
  outcomes; deterministic seeded battles; old-save backfill and post-load continuation tests; new
  fast-suite group and expanded God UI smoke; 400-year soak profiles kept green.

## 0.12 — Deeper simulation and emergent story (in progress)

Delivered in the 0.12 passes:

- **Realism dossier and verified persistence (part of making the simulation trustworthy):**
  `docs/REALISM.md` follows the Common Ground `REALISM.md` pattern: named sources, the exact
  numbers the code uses now, honest deviations, measured 400-year soak targets, and a "what
  comes later" list. A 47-row machine-checked table (67 stored samples), README content counts and version claims
  across the project, title screen, user guide and changelog are checked by the test suite.
  `WorldState.validate_dict` and `SaveManager` now refuse structurally damaged worlds instead
  of half-loading them, and determinism, save/resume-chain and corrupt-save tests were
  strengthened and proven to fail when their guarded behaviour is broken.
- **Great Work monuments (part of Economy and infrastructure depth):** completing a Great Work
  raises its monument in the realm's capital, stored on the settlement so it remains after
  conquest or the fall of the realm. Capitals show monuments on the map above the town —
  category-shaped marble-and-gold structures at detail zoom and category-coloured diamond
  markers at far zoom — with hover tooltips and click-to-open-settlement; the settlement
  inspector lists standing monuments under **Great Works**. Saves backfill monuments for
  completed works once, and God Tools can raise an unfinished Great Work by divine will from the
  **Great Works and monuments** card. Completion events, history and tests record the raising.
- **Find realm or settlement (part of Map readability):** the left-rail **Find…** button and
  `/` open a live-filtered directory of living realms and settlements. Realm rows match realm
  name, ruler name or culture; settlement rows match settlement name or owning realm name.
  Choosing **Show** (or Enter for the first match) selects the result, releases camera follow
  and moves the camera to the settlement or realm capital; live counts, a no-match message and
  a 50-row cap per group keep the list readable, and the last query is selected on reopen.
- **Crown ambitions (part of Better AI narratives):** every ruler adopts a defining aim for the
  realm from their persona and the realm's needs (a land of plenty, a full treasury, a wider
  realm, a lamp of learning, a monument for the ages, or a name for the age). Realm and ruler
  inspectors show the aim with a progress bar and concrete count; the aim appears among the
  realm inspector's goals while unfulfilled and each new ruler's adoption is recorded in the
  chronicle and the ruler's history (founding rulers adopt quietly); fulfillment records a
  linked chronicle entry, notes it in the realm's decisions and clears the goal; a new ruler
  brings a new aim. Ambitions are narrative arcs and leave realm stats and AI choices
  unchanged.
- **Deep living citizens (part of people with full lives):** each settlement now layers deep
  individual lives over its 2–6 representative core citizens, with up to 8 household members
  (spouses, children, relatives and newcomers) and an archive of up to 40 former residents.
  People have life stages, ten temperament axes, eight skills, education and literacy, careers
  and income, eight needs, mood, seven opinion axes, preferences, homes, possessions, six-part
  daily routines, seven neighborhoods, bonds, yearly choices and decision logs. They court,
  marry, raise children, work and study, change craft, seek local office, improve homes, join
  community projects, migrate between towns of their realm, inherit estates and enter town
  archives. Saves keep the new state and upgrade legacy saves. A rich citizen inspector links
  relatives, households and bonds; 3D crowds and map tooltips use real routines and life data.
  Local deterministic random streams preserve the core roster and the 400-year soak baseline.
  Verified by a 27-check citizen-life test group, the full 1048-check suite, deep tests, UI
  smokes and browser preview; see `docs/PLAYTESTING.md` section 14 and `docs/REALISM.md`
  section 12.
- **Climate moisture and spreading wildfire (part of Dynamic ecology and Climate-driven
  hazards):** every land district stores a 0–1 ground-moisture index fed each quarter by
  seasonal rain, heat, rivers, and tree cover; it survives saves and old saves derive it from
  rainfall. Moisture scales drought, flood, and wildfire chances. Wildfires can throw embers
  into dry neighbouring woodland, burning up to 3 more districts across 2 borders with linked
  causal events. The Environment layer tints moisture and its tooltip shows ground moisture
  and a bounded fire-danger index; burning districts show 3D flame and smoke columns; the God Mode Wildfire
  tool starts a real spreading fire.

Remaining for 0.12:

- **Economy and infrastructure depth:** guilds, credit, tolls, more visible trade goods and
  disruption events.
- **Conflict and diplomacy follow-ups:** a player-drafted peace-terms screen (cession,
  indemnity, truce length), naval warfare and blockades, and ruler war aims beyond the current
  war-score settlement.
- **Faith and culture on the map:** temples and cathedrals sized by congregation, pilgrim roads,
  festival crowds, and visible cultural architecture variants per settlement.
- **Dynamic ecology:** longer climate cycles, human deforestation and reforestation feedback,
  overfishing, soil exhaustion, conservation laws, and explicit environment-driven migration
  beyond the existing drought-to-hunger-to-migration chain.
- **Better AI narratives (partly delivered with crown ambitions):** still open are an explicit
  avenge-a-defeat aim, spreading the faith as a crown ambition, and ambitions that directly
  steer AI priorities rather than only display goals.
- **Map readability:** settlement label decluttering at low zoom, optional icon toggles and
  clickable trade routes and war arrows.

## 0.9.x — Hardening the first release

**Goal:** make the existing systems trustworthy under long and unusual play.

- Dedicated scenario tests for war outcomes (territory transfer, occupation, elimination,
  suing for peace as AI and player) and for secession/crisis paths.
- Expanded browser automation for every action button (build, found, laws, taxes, research,
  reform, diplomacy, war/peace, powers) with screenshots as regression checks.
- Balance pass on war frequency and event variety in Small/Standard early game; review disaster
  dominance in the ticker; add trade and construction milestone events.
- Load modal and delete flows in browser testing; optional "are you sure?" for overwriting or
  deleting occupied slots.
- Performance profiling on Large worlds (50×30, 8 realms) over 100+ years; optimise the hottest
  systems (quarterly AI, diplomacy, economy) and consider lazy evaluation for distant settlements.
- Save-format hardening: add a migration hook test and a documented upgrade path when
  `SAVE_VERSION` increments; optionally add export/import of a single save string.
- Clean up zero-value quirks (duplicate/unreachable branches in a few simulation helpers) and
  finish API docs on simulation modules.

## 0.10 — More living detail

**Goal:** deepen the stories the simulation can tell without diluting readability.

- **Religion and beliefs (foundation delivered in 0.10):** further expansion with pilgrimage
  routes on the map, holy site control as a war aim, and more clergy/education interactions.
- **Culture depth (foundation delivered in 0.10):** further expansion with language shifts in
  names when cultures mix, art and music traditions visible in buildings and festivals.
- **Trade caravans and shipping:** visible route pulses/animations on the Trade layer, blockade
  and piracy events, port buildings, and route disruption as a war aim.
- **Climate and ecology:** longer climate cycles, deforestation and reforestation feedback,
  overfishing, soil exhaustion and conservation laws, migration driven by environmental change.
- **Better AI narratives:** rulers with ambitions (unify a region, build a wonder, avenge a
  defeat), realm goals shown in the inspector, and AI decisions that reference those goals.
- **Map readability:** settlement label decluttering at low zoom, optional icon toggles and
  clickable trade routes and war arrows (Find, delivered in 0.12, covers search).

## 0.13 — Interface, onboarding, and accessibility

- Guided first-world hints that explain layers, the ticker, and the chronicle without blocking.
- Full keyboard navigation (focus traversal, visible focus rings, shortcuts for every top-bar
  action) and a dedicated shortcuts sheet.
- Audio: gentle ambient bed, UI clicks, and opt-out volume controls; no music required to play.
- Localization-ready string extraction with at least one additional language.
- Colorblind simulation preview in Settings; UI scale presets beyond text size; reduced-motion
  coverage for map camera moves and chart transitions.
- Mobile/touch layout pass: larger hit targets, pinch zoom, and a compact inspector drawer.

## 1.0 — Complete, polished world sim

- Cloud saves / shareable world seeds and a seed browser with world summaries.
- Scenario starts ("island world", "dry continent", "many small realms") built from the same
  generation pipeline, plus optional world rules (harsh climate, no disasters, peaceful dawn).
- Mod support: documented data-pack schema, validation report UI, and loading extra packs from
  `user://mods`.
- Balance and performance guaranteed across all sizes for 200-year campaigns, with automated
  soak tests and regression benchmarks.
- Complete in-game encyclopedia generated from the data packs, so every building, resource,
  technology, law, and disaster can be looked up with its numbers and prerequisites.
- Verified builds for Web, Windows, macOS, and Linux, with signing/packaging documentation.

## Longer-term ideas

- Deeper institutions: councils/parliaments with named members, courts, corruption, taxation
  reforms, and richer constitutional bargaining after civil wars.
- Epidemics with visible spread along routes and quarantine laws.
- Deeper economy: credit, guilds, insurance, merchant companies, and infrastructure tolls.
- Multi-map worlds (several continents/planets connected by sea lanes) and multiplayer shared
  worlds (one Steward plus several realm managers).
- Timeline replay: step through yearly snapshots with map layers reflecting each year.
- Procedural heraldry and flags per realm, generated deterministically from their culture and
  history.
