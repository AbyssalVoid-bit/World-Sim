# WORLDSEED — Technical Design

## 1. Stack and repository map

- **Engine:** Godot 4.8 Stable, GDScript, GL Compatibility renderer, 2D.
- **Viewport:** 1440×900 logical, resizable, `canvas_items` stretch with `expand` aspect.
- **Entry scene:** `res://scenes/main/Main.tscn` (root `Control` with `scripts/ui/main.gd`).
- **41 GDScript files, ~20,500 lines**, plus JSON data packs and documentation.

```
scripts/
  core/
    game_data.gd          Loads JSON packs from res://data, validates references, helpers
    rng_streams.gd        (Named stream support)
  world/
    world_state.gd        Root state, indexes, RNG streams, events, serialization
    region_state.gd       Hex district data, terrain, deposits, anomalies
    settlement_state.gd   Population, cohorts, classes, buildings, inventory, services, history
    civilization_state.gd Realm state, ruler, notables, laws, techs, treaties, factions
    notable_person.gd     Named individuals with traits, skills and persona fields
    trade_route_state.gd  Visible trade flows
    war_state.gd          Wars and battle records
    name_gen.gd           Procedural names
    world_gen.gd          Deterministic generation pipeline
  civilizations/
    notable_factory.gd    Ruler, governor, courtier creation
  history/
    chronicle.gd          Event creation, cause/consequence linking, compaction, queries
  simulation/
    simulation.gd         Orchestrator, powers, snapshots, simulation_years
    environment_sim.gd    Seasons, climate, soil, forest, pollution, anomalies, disasters
    economy_sim.gd        Production, consumption, spoilage, trade, routes, prices, finance
    population_sim.gd     Needs, demography, classes, migration, annual structure
    technology_sim.gd     Research, completion, diffusion, eras, focus choice, mastery event
    progress_sim.gd       Late-game Great Works: costs, starts, monthly progress, completion
    politics_sim.gd       Administration, unrest, factions, laws, taxes, reforms, secession
    diplomacy_sim.gd      Relations, reasons, gifts, treaties, embargoes, unions, AI
    conflict_sim.gd       War declaration, battles, occupation, peace, elimination, AI
    construction_sim.gd   Building, infrastructure, founding, abandonment
    civilization_ai.gd    Quarterly/annual strategic decisions (buildings, research, expansion)
    effects.gd            Derived modifiers, costs, refresh (incl. culture/society/faith mods)
    development_sim.gd    Services, housing, workforce, jobs, admin, building costs
    culture_sim.gd        Living culture identities, drift, spread, contact, transformation
    religion_sim.gd       Faiths, doctrines, clergy, spread, reform, syncretism, schisms, laws
    society_sim.gd        Society types, class wealth/mobility, representative citizens
    government_sim.gd     Successions, elections, coups, revolutions, reforms, force_change
    god_mode.gd           Guarded God Mode actions: create/destroy, edit, terraform, events
  saving/
    save_manager.gd       Atomic saves, backups, recovery, rejection, settings
  map/
    world_map.gd          Custom-drawn organic painted map, twelve layers, animated features,
                          settlements, citizens, pan/zoom/focus/follow, tooltips
  ui/
    main.gd               WorldseedApp shell: loop, input, saves, toasts, modal state, follow
    hud.gd                Top bar (+10 Years, God Tools), 12-layer rail, ticker, inspector host
    inspector.gd          Inspector panels (world/citizen/building/religion/district/settlement/
                          realm/notable/war/route) and manage/diplomacy actions
    god_panel.gd          GodToolsPanel: complete God Mode modal
    overlays.gd           Title screen, modals (new world with God role, saves, settings, help,
                          powers, God Tools, chronicle, atlas, pause), shared modal shell
    ui_theme.gd           Colours, palette, fonts, accessibility flags, font scaling
    ui_kit.gd             Styleboxes, labels, buttons, chips, bars, layout helpers
    line_chart.gd         Custom-drawn multi-series chart
data/
  resources/resources.json, buildings/buildings.json, technologies/technologies.json,
  works/great_works.json, governments/governments.json, laws.json, cultures/cultures.json,
  leaders.json, events/world_events.json
```

## 2. State model and conventions

- Simulation logic is **static functions on class_name scripts** operating on plain
  `RefCounted` state objects (`WorldState`, `CivilizationState`, `SettlementState`, `RegionState`,
  `WarState`, `TradeRouteState`, `NotablePerson`). There are no simulation autoloads.
- `GameData.load_all(force)` must run before simulation. It loads every JSON pack into static
  dictionaries and validates names, costs, recipe references, prerequisites, unlocks, and
  required technologies, setting a readable `load_error()` on failure. `Main._ready()` calls
  `GameData.load_all(true)`; tests call it explicitly.
- **WorldState** owns all mutable state: regions, settlements, civs, wars, trade routes, events,
  prices, supply/demand flows, history snapshots, settings, cooldowns, and per-stream RNG states.
  Lookup helpers (`region`, `region_at`, `settlement`, `civ`, `alive_civs`, `war_between`,
  `land_neighbors`, `is_coastal`, `hex_distance`, `land_distance`, `border_contact`, …) and caches
  (`_trade_partners`, `_reach_cache`) are rebuilt or invalidated when needed.
- **Deep state** is stored in backward-compatible fields: `WorldState.religions`,
  `next_religion_id`, `next_citizen_id`; `CivilizationState.culture_identity`, `religion_mix`,
  `religion_id`, `state_religion_id`, `denomination_id`, `society_type`, `class_wealth`,
  `social_mobility`, `religious_tension`, `religious_tolerance`, `secularism`, `clergy_power`;
  `SettlementState.culture_mix`, `faith_mix`, `citizens`; `NotablePerson` persona fields
  (aspiration, personality, values, fears, loyalties, faith, culture, family). `WorldState.from_dict`
  tolerates absent fields; `CultureSim.ensure_world`, `ReligionSim.ensure_world` and
  `SocietySim.ensure_world` backfill old saves on load.
- **Derived modifiers** (`civ.modifiers`) are computed by `Effects.refresh(civ)` from government,
  laws, technologies, completed Great Works, ruler traits, faction pressure, and culture,
  society-type and faith modifiers (`_apply_culture_mods`, `_apply_society_mods`,
  `_apply_faith_mods`). Costs and outputs read modifiers through Effects so balance changes to
  content flow through automatically.
- **Services** (water, health, education, research, commerce, order, admin, legitimacy,
  admin_efficiency, housing_ratio, plague_resistance, market_count, drought_hit) and derived
  settlement fields (housing_cap, storage_cap, workforce, jobs_total, unemployment) are recomputed
  by `DevelopmentSim.calculate_services(world, s)` when buildings change and during monthly
  simulation.

## 3. Determinism and randomness

- `WorldState.rng(stream_name)` returns a named `RandomNumberGenerator` seeded deterministically
  from the world seed and the stream name. Distinct streams (worldgen, environment, economy,
  diplomacy, technology, politics, conflict, names, …) prevent unrelated systems from perturbing
  each other's random sequences.
- `world.capture_rng_states()` stores each stream's state as a string; `to_dict()` includes these
  states and `from_dict()` restores them. Saves therefore resume the same random streams.
- Generation is a pure function of seed and options. `WorldGen.generate(seed, overrides)` begins
  from `WorldState.DEFAULT_SETTINGS`, applies the size preset for width/height/civ_count unless
  the caller overrides those keys explicitly, clamps options, and runs the generation pipeline.

## 4. Tick pipeline

`Simulation.advance_month(world)`:

1. Advance calendar (`month`, `year` rollover, `tick_count`).
2. **Monthly:** `EnvironmentSim.monthly_step` → `EconomySim.simulate_month` →
   `PopulationSim.simulate_month` → `SocietySim.monthly_step` → `TechnologySim.simulate_month` →
   `ProgressSim.simulate_month` → `ConflictSim.monthly_step` → `PoliticsSim.administer_month` →
   `DiplomacySim.simulate_month` → food crisis response → abandoned-settlement checks.
3. **Quarterly (every 3rd tick):** `CivilizationAI.quarterly_step` for each living realm;
   `DiplomacySim.quarterly_ai`; `ConflictSim.ai_quarterly`; then `CultureSim.spread_step` and
   `ReligionSim.spread_step`. Player-controlled realms in Manage mode are skipped by these AI
   loops (`Simulation.is_player_controlled`); in God Mode no realm is player-controlled and God
   actions are separate guarded calls.
4. **Annually (year rollover):** clear reach cache; `PopulationSim.annual_step`;
   `CivilizationAI.annual_step` (including slow frontier absorption `_claim_frontier`: one adjacent
   unoccupied land district every second year for an AI realm with two or more settlements, a
   working treasury and calm unrest); `PoliticsSim.annual_step`; `GovernmentSim.annual_step`;
   `CultureSim.annual_step`; `ReligionSim.annual_step`; `SocietySim.annual_step`;
   `TechnologySim.update_world_era`; prune inactive trade routes older than two years;
   `capture_yearly_snapshot`.
   `GovernmentSim.annual_step` adds elections, coups, revolutions and condition-driven
   constitutional change; elections rotate rulers and refresh effects but do not drift realm
   personality. Dawn worldgen (`WorldGen._pick_government`) picks among the six founding-era
   constitutions only, so adding modern government forms did not reshuffle early world history;
   the new forms arise through annual conditions and God Mode. Capstone Great Works cap the
   research-point portion of `ProgressSim.monthly_progress` at 5.0 so they stay multi-decade
   projects; common and branch works keep the uncapped formula.
   Deep-sim state consistency: religion emergence, syncretism and minority planting align each
   settlement's `faith_mix` with the new realm mix while preserving local variety;
   `SocietySim._populate_citizens` tops up or trims a 2–6 citizen roster instead of appending;
   former rulers are appended to `notables` only when absent; `Effects.refresh` deduplicates
   notables by id; `CivilizationState.from_dict` re-links a notable entry whose id matches the
   ruler to the `civ.ruler` object, preserving the live world's shared-object aging semantics after
   a load. `WorldMap` computes a settlement/building signature and rebuilds only
   `_settle_feat` (housing, structures, stalls, fields) when it changes, checked in `_process` and
   `refresh()`, so founded settlements and new buildings appear and stay clickable.

`Simulation.simulate_years(world, years)` simply runs 12 months per year. `WorldseedApp` advances
time in `_process` using per-speed intervals (speed 1: 1.6 s/month, 2: 0.6 s, 3: 0.2 s, paused: 0)
and steps manually via `step_months(n)`, which pauses automatic time.

### Monthly details

- **Economy** (`EconomySim.simulate_month`): resets flows; produces in every settlement by
  iterating buildings and running recipes with staffing and weather; consumes settlement needs
  from stocks; applies spoilage; runs trade (`_run_trade`) over cached partner links;
  updates/creates routes (`_update_routes`); updates prices (`_update_prices`); settles
  settlement/civ accounts and upkeep.
- **Population** (`PopulationSim.simulate_month`): updates needs and class satisfaction;
  demography (births, deaths, cohort aging); migration step; then annual structure update and
  class normalisation once per year.
- **Technology:** for each living realm, ensures a valid focus, accumulates research points, checks
  completion (which records a linked event), and diffuses knowledge quarterly. The completion that
  gives a realm all 37 technologies records a one-time mastery milestone event (high importance,
  linking to that final discovery) and opens Great Works.
- **Great Works:** for each living realm that has mastered all sciences, ensures a mastery event
  exists (including for legacy full-tree saves), lets autonomous rulers start an affordable work
  on a separate `progress` RNG stream, advances the active project each month from research output
  and average admin efficiency, and completes it with permanent modifiers, prestige, a linked
  event, and a start event on the next project. Works are data-driven: four common works carry no
  `branch`, while three exclusive traditions (`commerce`, `industry`, `civic`) each have two branch
  works and a six-work capstone with a large effort (8,400–9,300). Each exclusive branch work uses
  a small human-authored effect set with clean two-decimal values matched to its tradition.
  Starting any branch work sets
  `CivilizationState.great_work_tradition`; `ProgressSim.can_start_work` rejects rival branch works
  with a tradition reason, and `ProgressSim.tradition_affinity` bends AI work utility toward a
  ruler's traits and personality. `ProgressSim.reconcile_tradition` is the single legacy rule
  shared by gameplay, UI and soak checks (stored field, else active branch work and its persisted
  completion branch, else completed branch works when they agree, else open for mixed branches).
  `ProgressSim.accessible_work_count` / `work_target_count` / `has_unfinished_accessible_work`
  and `ProgressSim.foreclosed_work_count` drive path counts, stopped AI goals and real
  foreclosed-work reporting.
  Player-controlled realms start works from the realm panel in Manage mode; Spark of Insight adds
  50 progress to an active work after mastery. Completion uses the saved start event for duration
  when it survives, omits that cause and says "After long effort" when compaction or a legacy save
  left no start event, and never invents a one-year build.
- **Conflict:** resolves battles for active wars, updates occupation and war score, checks for
  peace and elimination, and records linked events. Quarterly AI war decisions call
  `ai_can_seek_war` (at-war, 0.38 exhaustion, stability, treasury and cooldown gates),
  `war_score_for_target` (with recent own-war and pair-war penalties and the shared
  `war_strength_ratio`), and `war_rationale` separately, so penalty sentences affect only the
  score and never become declaration causes.
- **Politics:** monthly administration and updates of stability, legitimacy, unrest, military,
  and war exhaustion; annual step handles aging and ruler death/succession, factions, crises, and
  possible secession.
- **Diplomacy:** monthly relation updates from reasons, truce expiry, treaty and embargo effects;
  quarterly AI sends gifts, signs treaties, adjusts embargoes, and proposes unions.
- **Environment:** season progression, climate cycles, soil/forest/pollution updates, anomaly
  duration and expiry, disasters, and epidemics.

### World powers

`Simulation.apply_power(world, power_id, selection)` validates role (must be Steward and mode set
accordingly), power id, cooldown (from `world.power_cooldowns` against tick count), and selection
compatibility. Target rules live in `Simulation.power_target_status(world, power_id, selection)`,
which both `apply_power` and the Powers dialog call; `_resolve_power_selection` turns a region,
settlement, civ, notable, war, or trade route selection into the affected region/settlement/civ.
`apply_power` then applies effects, records a
chronicle event with causes and immediate outcome, starts the cooldown, and returns a result
dictionary `{ok, message, event_id?, …}`. `power_cooldown_months` reports remaining months.

## 5. History and event model

`WorldState.record_event(type, title, text, importance, opts)` delegates to
`Chronicle.add_event`. The event dictionary schema is:

```
id, year, month, type, title, text, importance, region_id, settlement_id,
civ_ids, causes, cause_ids, followed_by, immediate, location, icon
```

- `id = world.events.size() + 1` while below `MAX_EVENTS` (9000).
- On append, for each `cause_id` the referenced parent's `followed_by` receives the new id.
- Settlement-scoped events are also appended to `settlement.event_ids` (capped at 16).
- At 9000 entries `_compact_history` drops the oldest 25% of importance-1 entries, keeps
  importance 2–3, remaps ids sequentially, and rewrites `cause_ids`, `followed_by`, and
  settlement event id lists so no dangling links remain.
- Queries: `event_by_id` (fast path for sequential ids), `latest`, `filtered`,
  `events_for_settlement`, `events_for_civ`, plus type labels/colours and date formatting.
- A dedicated test verifies the causal contract across multiple seeds: required keys, valid
  months/years, non-empty titles/text/locations/immediate effects/causes, importance 1–3, known
  civ ids, strict ordering of causes (earlier) and consequences (later), and link existence
  (allowing references to entries condensed out of the record).

## 6. Save system

`SaveManager` (static) manages numbered slots `1..6` and `auto` under `user://saves` (or a test
directory via `configure_for_tests`).

- **File format:** JSON root `{format: "worldseed_save", save_version: 1, meta: {...}, world:
  {...readable world state...}, world_blob: "<base64>", world_blob_hash: "<sha256>"}`.
- **Exact binary copy:** `world.to_dict()` is serialized with `var_to_bytes` and base64-encoded.
  Because Godot's JSON round-trip loses low-order float precision (which can change simulation
  outcomes over time), loading prefers the blob when its SHA-256 hash matches and it decodes to
  a dictionary with world regions. Otherwise the readable JSON `world` is used as a fallback.
- **Atomic write:** capture RNG states → build payload → write `.tmp` → parse the temporary file
  back and verify format → if the real save exists, copy it to `.bak` → rename `.tmp` over the
  slot. No `.tmp` files are left behind.
- **Load:** parse primary; on failure (missing, damaged, wrong format, newer version, incomplete
  world) fall back to `.bak` and mark `recovered`; reject cleanly when both fail. After decode,
  `WorldState.from_dict` rebuilds typed fields; faction entries preserve both numeric fields
  and the text `interest`; `rebuild_civ_settlement_lists()` and `Effects.refresh()` run for
  derived indexes/modifiers. Saved service values are trusted as-is (no recalculation), which
  keeps loaded states bit-identical to the saved state and allows deterministic continuation
  from the restored RNG streams. Civilization Great Works fields (`mastery_event_id`,
  `great_works`, `active_great_work`, `great_work_progress`, `great_work_start_event`,
  `last_great_work_event`) default safely when absent, so older saves load; a legacy full-tree
  realm gets its mastery event on the next monthly step.
- **Validation:** format name, integer version (`> SAVE_VERSION` rejected as newer, `< 1`
  rejected as too old), presence of world data, regions and civs arrays; `load_slot` additionally
  checks for non-empty regions/civs/settlements.
- **Metadata:** world name, seed, year, month, population, settlements, living/total realms, era
  name, mode, player realm id, save timestamp, version, optional label.
- **Slot info:** `slot_info(key)` reports `exists`, `valid`, `corrupt` (primary bad, backup
  valid), `backup_ok`, and metadata. `list_slots()` returns six numbered slots; `latest_key()`
  picks the newest valid save between autosave and slots; `delete_slot()` removes primary, backup,
  and temp files.
- **Settings:** `user://settings.json` (separate from worlds) with defaults for `high_contrast`,
  `colorblind`, `reduced_motion`, `font_scale`, and `speed`; unknown keys and bad values are
  dropped/clamped on load.

Tests cover round-trip equality, deterministic continuation, overwrite backups, primary
corruption recovery, double corruption, newer version, wrong format, missing world, leftover temp
files, autosave, deletion, settings persistence, and legacy saves without Great Works fields.

## 7. UI architecture

- **`WorldseedApp` (`scripts/ui/main.gd`, class `WorldseedApp`)** owns the world, map, HUD,
  overlays, toast layer, settings, selection, layer, speed, and clock. Responsibilities:
  boot and showcase world generation, main menu state, starting/continuing/loading/saving/deleting
  worlds, modal routing (`open_modal`, `close_modal`, `open_chronicle`), stepping and pausing,
  layer switching, selection validation, power use, settings application (theme flags → theme
  refresh → HUD rebuild → overlays refresh), toasts, and keyboard input (`Esc`, `Space`, `0–3`,
  `F`, `T`).
- **`HudLayer`** builds the top bar (world name/date, time controls, modal shortcuts), the
  ten-layer left rail, and the ticker; it hosts `InspectorPanel` on the right. It is hidden in
  the menu and rebuilt on theme changes.
- **`InspectorPanel`** renders live panels per selection type (world, region, settlement, civ,
  notable, war, route) from real state. It includes charts, service bars, lists of buildings,
  stores, laws, techs, Great Works, decisions, relations, and role-gated action controls wired to
  simulation functions (`ConstructionSim`, `PoliticsSim`, `TechnologySim`, `ProgressSim`,
  `DiplomacySim`, `ConflictSim`).
  Action results are shown as toasts and trigger a UI refresh.
- **`OverlayLayer`** owns the title screen and all modal dialogs. Shared `_modal_shell` provides
  dimming, centering, header, Close button, and Escape/close handling. Helpers `_scroll_body`
  wrap scrollable content in an expanding margin so dialogs use the full panel width. Modals:
  new world (with live preview and Manage realm picker), save/load, settings, help, powers,
  chronicle (filter chips, entry list, detail with clickable causes/consequences/locations),
  world atlas, pause menu. `refresh_theme()` and `refresh_current()` rebuild the active
  menu/modal after settings changes or state mutations.
- **`WorldMap`** is a custom-drawn `Control` over the logical odd-r hex district graph, rendered
  as organic jittered blob polygons: painted biome shading, shallow-water halos, individual
  trees/relief/fields, animated rivers, curved roads and bridges, settlements whose building
  clusters depend on tier, population, culture and owned buildings, moving citizens, caravans,
  boats, birds, smoke, clouds and waves. Supports camera pan (drag), wheel zoom around pointer,
  smooth focus, double-click focus, follow target, hover tooltips, selection highlights for
  region/settlement/citizen/building/religion, twelve layers, and chrome margins that keep the
  map clear of the HUD rail and inspector. `apply_settings` drives quality (`low`/`medium`/`high`),
  `show_citizens`, `show_weather`, `reduced_motion`, high contrast and colorblind palette. Emits
  `region_clicked`, `settlement_clicked`, `citizen_clicked(sid, cid)` and
  `building_clicked(sid, bid)`.
- **God Tools (`god_panel.gd`):** `GodToolsPanel` builds the scrollable action cards from the
  current selection and a persistent draft (`overlay._god_draft`). It calls `GodMode` static
  actions; `WorldseedApp.god_result` validates, toasts, refreshes map/HUD and rebuilds the modal.
  God actions require `world.settings.mode == "god"`.
- **`UIKit` / `UITheme`** centralize visual tokens and building blocks. `UITheme.fs(size)` applies
  a 1.08 reading-size boost times the user font scale (clamped to a minimum of 9). Realm colours
  come from `UITheme.civ_color` (normal or colorblind-safe palette). All cards/panels created by
  `UIKit.panel` use `MOUSE_FILTER_PASS` so scroll containers receive wheel input; chips, bars,
  separators, spacers, and charts are mouse-transparent so they never block scrolling or clicks.
- **`LineChart`** draws framed multi-series line charts with grid, y labels, start/end year
  labels, and a legend, fed by yearly snapshot fields.
- **Toasts** appear top-center in a dedicated overlay layer; with reduced motion they do not use
  fade tweens.

### Input and coordinate details

World logic uses logical 1440×900 units (expanded vertically on wider aspect ratios). On the web,
the canvas is 1008×659 CSS pixels at scale 0.7 in the preview browser, so logical positions map
to CSS by multiplying by 0.7 (viewport width / 1440).

## 8. Rendering and performance

- The map is drawn with one `_draw()` pass of canvas primitives (polygons, polylines, circles,
  text) rather than thousands of nodes; features and settlement data are cached per world and
  rebuilt only on state changes. Static terrain geometry is precomputed into per-region blob
  polygons; dynamic layers reuse cached settlement features. Level of detail uses quality presets
  (low/medium/high), zoom thresholds, citizen/weather toggles and reduced motion; Low simplifies
  terrain and skips animated details, High adds full shading, animated citizens and weather.
- Settlement rendering uses representative citizen dictionaries (2–6 per settlement) rather
  than every simulated person, keeping map cost independent of total population. Culture,
  religion and society update in staggered intervals (society monthly, spread quarterly, drift
  and institutions annually) so deep simulation adds little per-tick work. Simulation population
  limits scale fertility down above the chosen cap without removing people.
- Trade reachability and partner lists are cached on `WorldState` (`_trade_partners`,
  `_trade_partners_sig`, `_reach_cache`) and cleared annually or when settlements/founding change.
  Settlement lookup indexes are built lazily, neighbour/border/reach queries are cached, simulation
  context objects are reused, AI construction is staggered across the year, and stock quantities
  are capped. In the final run the 400-year soak profiles took 109.1, 155.8 and 183.5 seconds of
  worker time (185.0 s wall, three workers in parallel) on a two-core VM; earlier passes took
  101–231 seconds of worker time, so expect roughly 2.5–4.5 minutes depending on machine load.
- Balance-only probes: a development build simulated 12 months at 32 settlements in ~0.9 s
  (quarterly AI and diplomacy dominated; caching reachability reduced diplomacy cost). In the
  automated suite, a 12-year Small (32×20, 4 realms) campaign runs in roughly 1.2–1.7 s including
  generation and invariant checks (~100–150 ms per simulated year). Headless performance varies
  by machine; the suite asserts a generous ceiling (< 5 s per year on Small).
- History arrays are trimmed (world 500, civ 300, settlement 260 years) to bound save size and
  memory; the chronicle keeps up to 9,000 events with compaction.

## 9. Testing and CI

- `tests/run_tests.gd` (SceneTree script, Godot headless): 536 fast checks plus 38 soak checks
  (574 total).
  Tests use `SaveManager.configure_for_tests("user://test_saves")` and clean
  up files before and after. World-state hashing canonicalises ints/floats and sorts keys so exact
  JSON comparisons ignore numeric type representation.
- `tests/deep_sim_tests.gd`: 233 checks covering initialized culture/religion/society/citizen
  state and determinism, 20–30 year evolution invariants and deep events, culture and religion
  actions (creation, state faith, reform, conversion, long spread runs), all government ids and
  elections/revolutions, every GodMode action and role guard, population-limit behavior, exact
  deep save round-trips, and legacy-save backfill.
- `tests/ui_god_smoke.gd`: boots `Main.tscn`, checks the God role in New World, starts a God Mode
  world, opens God Tools, presses every card's core buttons against the live world (technology,
  law, resources, population, faith, culture, government, ruler, treaties, war/peace, golden age,
  realm creation, terraforming), opens citizen/building/religion/realm inspector panels, tests
  follow, layers, settings and + Years, and asserts 0 errors.
- `tests/soak_core.gd`, `tests/soak_worker.gd`, and `tests/soak_test.gd`: the deterministic
  historical soak. Three profiles (Small harsh seed 4242 land 0.36 volatility 1.4; Small gentle
  seed 777 land 0.42 volatility 0.6; Large harsh seed 2027 land 0.34 volatility 1.15) each run
  400 simulated years with four realms. The coordinator launches three headless worker processes
  concurrently, collects JSON reports under `user://test_soak_results/`, adds three cross-seed
  checks, and integrates every check into `run_tests.gd`. Each profile collects a `work_events`
  timeline and derives work counts, timing, late completions, rival-completion checks from the
  event timeline, and end-state metrics in `_build_work_metrics` (with
  `ProgressSim.foreclosed_work_count` for foreclosed works), while omitting duplicate fields and
  null save-status keys. Each profile checks Great Works starts and completions after mastery,
  state/prestige/effects, exclusive traditions (at least two chosen, rival branch works foreclosed,
  no rival completion, work active at year 400, a completion after year 375, and at least two
  distinct end-state prestige values), war totals and per-pair caps, and
  the final Age of Great Works era; every war declaration event and saved war record is scanned with
  the test-only `tests/war_checks.gd` helper (`WarChecks.penalty_cause_fragments`) to prove no
  weariness penalty text appears in a cause. The save probe runs at year 240 so it covers active and
  completed works. Save round-trip and 20-year continuation comparisons use the same canonical
  int/float and sorted-key digest as the main suite. Run `-- --no-soak` to skip the soak during
  quick development.
- `tests/ui_smoke.gd`: instantiates `res://scenes/main/Main.tscn` using an isolated save
  directory (`user://test_ui_saves`, configured with `SaveManager.configure_for_tests` and cleaned
  up afterwards, so player saves are never touched), opens every menu modal, starts Steward and
  Manage worlds, steps time, exercises selection variants, saves/loads/deletes, returns to the
  menu, opens all in-game modals, switches layers, invokes the Manage inspector action handlers
  (tax, research focus, build, infrastructure, law toggle, reform, gift, founding, Great Work
  start) against the live world, and reports errors via exit code. `tests/ui_god_smoke.gd` covers
  God Mode and the new panels separately.
- Developer probes: `tests/balance_probe.gd` accepts `-- seed1,seed2 years` and prints campaign
  diagnostics and invariants; `tests/perf_probe.gd` profiles systems; `tests/smoke_check.gd`
  performs an early generation/simulation sanity check. Not run in CI.
- CI: `.github/workflows/ci.yml` runs on push and pull request with Godot 4.8.0 via
  `chickensoft-games/setup-godot@v2`: import, simulation/data/400-year soak tests, UI smoke test,
  and a Python JSON sanity check of all data packs.

## 10. Export and deployment

- `export_presets.cfg` defines a single **Web** preset using the no-threads template
  (`variant/thread_support=false`), exporting to `build/web/index.html`. Data packs and fonts are
  included via `include_filter` (`data/*.json`, `data/*/*.json`, fonts and OFL texts); `tests/`,
  `docs/`, `build/`, and `dev_server.py` are excluded. `build/` is git-ignored; the export is
  reproducible with:
  `godot --headless --path . --export-release "Web" build/web/index.html`.
- `dev_server.py` is the project's preview entry point: a threaded static server with correct
  `.wasm`/`.pck` MIME types, no-store caching, `/healthz`, and COOP/COEP/CORP headers. It binds
  `0.0.0.0` by default (Cloud preview edge reaches the sandbox from another address) and uses
  `PORT`/`HOST` when injected, defaulting to port 3000. Paths resolve from the script's repository
  root, not the caller's working directory. When `build/web` is missing or older than the game
  sources, it runs the Godot Web export before listening (with a lock to serialize concurrent
  starts); Godot is found via `GODOT_BIN`, `PATH`, or known local paths, with a download fallback
  for the official 4.8 Linux binary. `--build-only` forces a rebuild and `--no-build` serves the
  existing export.
- `start_preview.sh` changes to its own directory and runs `dev_server.py`, and `package.json`
  exposes the entry point as `bun run dev`, `bun run start`, `bun run preview`, and
  `bun run build:web`. `dev_server.py --build-only` takes the same export lock as the server's
  automatic build. In Freebuff Cloud, the project's **Project settings → Startup script** should be
  set to `bash start_preview.sh` (with its full path if the startup shell is not in the repository
  folder) so the project machine starts the server when it starts; this is a platform setting,
  cannot be stored in the repository, and was not verified from this chat.

## 11. Known technical limitations

- Saving relies on Godot's `var_to_bytes`/`bytes_to_var` format for the exact blob; a save
  written by a different Godot major version may not decode, in which case the loader falls back
  to the readable JSON world (with minor float rounding).
- The chronicle condenses oldest routine entries at 9,000 events; high-importance entries are
  kept, but some very old low-importance links disappear and are reported as condensed.
- Simulation is single-threaded and CPU-bound on large worlds; no incremental sleeping of distant
  settlements yet.
- UI is built programmatically; there are no `.tscn` files per screen, so layout changes are
  code changes and headless tests do not verify pixel-level appearance. Browser verification was
  done manually through screenshots and synthetic input (see `PLAYTESTING.md`).
- The web preview relies on the browser's storage for `user://` saves.
- Localization and right-to-left layout are not implemented; all text is English.
