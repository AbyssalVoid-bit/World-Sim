# WORLDSEED — Technical Design

## 1. Stack and repository map

- **Engine:** Godot 4.8 Stable, GDScript, GL Compatibility renderer, 2D.
- **Viewport:** 1440×900 logical, resizable, `canvas_items` stretch with `expand` aspect.
- **Entry scene:** `res://scenes/main/Main.tscn` (root `Control` with `scripts/ui/main.gd`).
- **GDScript files and line count:** the simulation, UI and tests are split into
  `scripts/world`, `scripts/simulation`, `scripts/saving`, `scripts/map` and `scripts/ui` (see
  the map below), plus JSON data packs and documentation.

```
scripts/
  core/
    game_data.gd          Loads JSON packs from res://data, validates references, helpers
    rng_streams.gd        (Named stream support)
  world/
    world_state.gd        Root state, indexes, RNG streams, events, serialization
    region_state.gd       Hex district data, terrain, deposits, anomalies
    settlement_state.gd   Population, cohorts, classes, buildings, inventory, services, history,
                          household_members, citizen_archive, neighborhoods
    civilization_state.gd Realm state, ruler, notables, laws, techs, treaties, factions
    notable_person.gd     Named individuals with traits, skills and persona fields
    trade_route_state.gd  Visible trade flows
    war_state.gd          Wars, battles, sieges, war score and exhaustion
    army_state.gd         First-class armies: strength, supply, path, commander, siege state
    battle_state.gd       On-map battles: sides, rounds, losses, morale, outcome
    revolt_state.gd       Civil wars and rebellions: cause, risk, rebel realm, outcome
    name_gen.gd           Procedural names
    world_gen.gd          Deterministic generation pipeline
  civilizations/
    notable_factory.gd    Ruler, governor, courtier creation
  history/
    chronicle.gd          Event creation, cause/consequence linking, compaction, queries
  simulation/
    simulation.gd         Orchestrator, powers, snapshots, simulation_years
    environment_sim.gd    Seasons, climate, soil, forest, pollution, anomalies, disasters
    planet_sim.gd         Snow, wind, weather, vegetation, erosion, water tables, wildlife, eco events
    economy_sim.gd        Production, consumption, spoilage, trade, routes, prices, finance
    population_sim.gd     Needs, demography, classes, migration, annual structure
    technology_sim.gd     Research, completion, diffusion, eras, focus choice, mastery event
    progress_sim.gd       Late-game Great Works: costs, starts, monthly progress, completion
    politics_sim.gd       Administration, unrest, factions, laws, taxes, reforms, secession
    diplomacy_sim.gd      Relations, reasons, gifts, treaties, embargoes, unions, AI
    conflict_sim.gd       War declaration, peace terms, occupation, elimination, AI; monthly ArmySim
    army_sim.gd           Army recruitment/upkeep, A* pathing, attrition, battles, sieges, captures
    civil_war_sim.gd      Revolt risk, breakaway realm/war creation, outcomes, annual/monthly updates
    construction_sim.gd   Building, infrastructure, founding, abandonment
    civilization_ai.gd    Quarterly/annual strategic decisions (buildings, research, expansion)
    effects.gd            Derived modifiers, costs, refresh (incl. culture/society/faith mods)
    development_sim.gd    Services, housing, workforce, jobs, admin, building costs
    culture_sim.gd        Living culture identities, drift, spread, contact, transformation
    religion_sim.gd       Faiths, doctrines, clergy, spread, reform, syncretism, schisms, laws
    society_sim.gd        Society types, class wealth/mobility, representative core citizens
    citizen_life.gd       Deep lives: household members, lifecycle, temperament, skills, needs,
                          opinions, homes, possessions, careers, routines, neighborhoods, bonds,
                          decisions, inheritance, archive, household migration
    government_sim.gd     Successions, elections, coups, revolutions, reforms, force_change
    god_mode.gd           Guarded God Mode actions: create/destroy, edit, terraform, events
  saving/
    save_manager.gd       Atomic saves, backups, recovery, rejection, settings
  map/
    world_map.gd          Custom-drawn organic painted map, twelve layers, animated features,
                          settlements, citizens, armies, battles, sieges, occupied/rebel
                          borders, pan/zoom/focus/follow, tooltips
  ui/
    main.gd               WorldseedApp shell: loop, input, saves, toasts, modal state, follow
    hud.gd                Top bar (+10 Years, God Tools), 12-layer rail, ticker, inspector host
    inspector.gd          Inspector panels (world/citizen/building/religion/district/settlement/
                          realm/notable/war/army/battle/revolt/route) and manage/diplomacy actions
    god_panel.gd          GodToolsPanel: complete God Mode modal (including army/civil-war card)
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
  `SettlementState.culture_mix`, `faith_mix`, `citizens`, `household_members`,
  `citizen_archive`, `neighborhoods`; `NotablePerson` persona fields
  (aspiration, personality, values, fears, loyalties, faith, culture, family). `WorldState.from_dict`
  tolerates absent fields; `CultureSim.ensure_world`, `ReligionSim.ensure_world` and
  `SocietySim.ensure_world` backfill old saves on load. `CitizenLife.link_roster` and
  `ensure_citizen_fields` upgrade legacy citizen dictionaries in place (schema version 2,
  links version 1) and build neighborhoods through `CitizenLife.ensure_neighborhoods`. Core
  citizens (`roster_tier = "core"`) stay in `SettlementState.citizens` with a 2–6 cap;
  household members (`roster_tier = "household"`) live in `household_members` with an 8 cap;
  dead residents move to `citizen_archive` (40 cap). Crown-ambition fields on
  `CivilizationState` (`ambition_id`, `ambition_ruler_id`, `ambition_start_year`,
  `ambition_start_value`, `ambition_target_value`, `ambition_progress`, `ambition_done`,
  `ambition_done_year`, `ambition_event_id`, `ambition_done_event_id`) round-trip through
  `to_dict`/`from_dict` and default cleanly in legacy saves; `AmbitionSim.monthly_step` adopts
  an ambition for a realm with no ambition or with a new ruler id, and
  `AmbitionSim.initialize_world` sets founding rulers' ambitions quietly during world
  generation. Great Work monuments are stored per place on `SettlementState.monuments` (an
  array of work ids) with a per-realm `CivilizationState.monuments_placed` flag; both serialize
  with safe legacy defaults. `ProgressSim.ensure_monuments(world)` backfills monuments for
  completed works once per realm into the capital and is called after `SocietySim.ensure_world`
  in `SaveManager.load_slot` and after `AmbitionSim.initialize_world` in
  `WorldGen._finish_foundation`; new realms created by God Mode or breakaway civil wars start
  with the flag set.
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
- Deep citizen rolls do not use `world.rng(...)`. `CitizenLife.rng_for(world, c, purpose, year)`
  hashes the world seed, purpose, citizen id, year and `look` seed into a local
  `RandomNumberGenerator`; monthly need targets, annual decisions, births, marriages and
  household mortality use only these local rolls. The macro `society` stream draws exactly as
  before, so the 400-year soak baseline is unchanged.
- Generation is a pure function of seed and options. `WorldGen.generate(seed, overrides)` begins
  from `WorldState.DEFAULT_SETTINGS`, applies the size preset for width/height/civ_count unless
  the caller overrides those keys explicitly, clamps options, and runs the generation pipeline.
- `RngStreams.seed_for(base_seed, stream_name)` mixes the seed with an FNV-style hash of 15
  named streams (`worldgen`, `names`, `climate`, `events`, `ai`, `diplomacy`, `war`,
  `technology`, `culture`, `economy`, `population`, `politics`, `disasters`, `trade`, `misc`).
  `_test_determinism` checks fresh-world equality before simulation, stream repeatability and
  separation, equality of twin worlds given the same Steward power, and exact saved
  continuation.

## 4. Tick pipeline

`Simulation.advance_month(world)`:

1. Advance calendar (`month`, `year` rollover, `tick_count`).
2. **Monthly:** `EnvironmentSim.monthly_step` → `PlanetSim.monthly_step` → `EconomySim.simulate_month` →
   `PopulationSim.simulate_month` → `TechnologySim.simulate_month` →
   `ProgressSim.simulate_month` → `ConflictSim.monthly_step` (which runs `ArmySim.monthly_step` and
   `CivilWarSim.monthly_step`) → `PoliticsSim.administer_month` → `DiplomacySim.simulate_month` →
   `SocietySim.monthly_step` → `AmbitionSim.monthly_step` (adopts a fresh ambition when a new
   ruler takes power or a legacy save has none) → food crisis response → abandoned-settlement
   checks.
3. **Quarterly (every 3rd tick):** inside `EnvironmentSim.quarterly_step`, `PlanetSim.quarterly_step`
   updates groundwater, erosion, forest cut, wildlife and cause-driven events before disasters;
   `CivilizationAI.quarterly_step` for each living realm;
   `DiplomacySim.quarterly_ai`; `ConflictSim.ai_quarterly`; then `CultureSim.spread_step` and
   `ReligionSim.spread_step`. Player-controlled realms in Manage mode are skipped by these AI
   loops (`Simulation.is_player_controlled`); in God Mode no realm is player-controlled and God
   actions are separate guarded calls.
4. **Annually (year rollover):** clear reach cache; `PopulationSim.annual_step`;
   `AmbitionSim.annual_step` (updates progress from the adoption baseline and fulfills the
   ambition once its metric reaches the target);
   `CivilizationAI.annual_step` (including slow frontier absorption `_claim_frontier`: one adjacent
   unoccupied land district every second year for an AI realm with two or more settlements, a
   working treasury and calm unrest); `PoliticsSim.annual_step`; `GovernmentSim.annual_step`;
   `CultureSim.annual_step`; `ReligionSim.annual_step`; `SocietySim.annual_step`;
   `TechnologySim.update_world_era`; `CivilWarSim.annual_step`; prune inactive trade routes older
   than two years; `capture_yearly_snapshot` (including total/active wars, battles and revolts).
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
  works and a six-work capstone with a large effort (6,600–9,000). Each exclusive branch work uses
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
  Completion (`ProgressSim._complete_work`) also places the work's id in the capital's
  `monuments` list unless it is already there, marks the realm's `monuments_placed` flag and adds
  a settlement-history line. `GodMode.raise_great_work(world, civ_id, wid)` (used by the God
  Tools "Great Works and monuments" card) validates God Mode, a living realm, a known work and
  an incomplete work, temporarily preserves any different active project, completes the work
  with `god_raised = true`, and reports where the monument stands (or that no capital exists).
  The God-raised event uses divine wording ("By divine command…") and never claims years of
  labour; normal completions keep their ordinary wording.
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
- **Citizen life (`CitizenLife`):** `SocietySim.monthly_step` calls `CitizenLife.monthly_step`,
  which updates neighborhood quality every third month and staggers each living citizen's needs,
  mood and opinions on a quarterly beat (one third of citizens per month, keyed by citizen id
  and month index). In `SocietySim.annual_step`, each settlement's `_life_step` keeps the
  original core roster loop, then calls `CitizenLife.annual_settlement_pass`: household members
  age and face local mortality rolls, core citizens and household members take their annual
  deep update (skills, education, work, income, possessions, career, courtship, children,
  neighborhood projects, public office, craft changes, home improvements, migration choices),
  pending spouses and children are appended up to the 8 cap, and household members with a
  migration target are collected. After all settlements, `CitizenLife.apply_migrations` moves
  those members to destination settlements of the same realm, appends arrival history, updates
  bonds, routine and neighborhood, and refreshes both towns. The core roster loop keeps its
  original random draws, fields and replacement path; core deaths are archived and their estate
  is inherited without touching macro fields.

### World powers

`Simulation.apply_power(world, power_id, selection)` validates role (must be Steward and mode set
accordingly), power id, cooldown (from `world.power_cooldowns` against tick count), and selection
compatibility. Target rules live in `Simulation.power_target_status(world, power_id, selection)`,
which both `apply_power` and the Powers dialog call; `_resolve_power_selection` turns a region,
settlement, civ, notable, war, or trade route selection into the affected region/settlement/civ.
`apply_power` then applies effects, records a
chronicle event with causes and immediate outcome, starts the cooldown, and returns a result
dictionary `{ok, message, event_id?, …}`. `power_cooldown_months` reports remaining months.

- **Armies and battles (`ArmySim.monthly_step`):** materializes one army per living realm
  (commander from notables with traits/personality/ambition), fills armies toward the target
  strength (`civilization.military × 0.45` at war, `× 0.18` in peace) by recruiting actual
  settlement population at 0.05 gold per soldier, deducts monthly upkeep
  (`strength × 0.0045` green from the treasury) with supply/morale recovery when paid and
  desertion when unpaid, refreshes war orders (intercept nearby enemy armies, otherwise march on
  the nearest enemy settlement), moves armies one weighted A* step, resolves active battles
  (2%–20% of the weaker side per round, modified by commander skill, technology, morale, terrain,
  river and fortification bonuses, with civilian losses), starts battles for co-located hostile
  armies, resolves sieges (progress from strength, siege technology, walls and supply; capture
  transfers the settlement and district and records `occupied_from`/`occupied_year` while the
  war continues), and cleans up destroyed/eliminated units. `ArmySim.on_war_ended` and
  `ConflictSim._eliminate_civ` clear occupation marks when a war ends, and indemnity districts
  ceded at peace are transferred without an occupation mark. All randomness uses the named
  `battle` RNG stream; path caches live in `WorldState._army_path_cache` and are cleared on load.
- **Civil wars (`CivilWarSim.monthly_step`):** updates active revolts (rebel territory loss,
  parent capital capture, war-score resolution), lifts/merges finished revolts, and handles
  autonomy/crushed reform application. Annual risk uses society/religion/culture/class/
  aspiration/stability/distance conditions; `start_revolt` builds the rebel `CivilizationState`,
  its `RevoltState` and a `WarState` with `is_civil_war = true` and `revolt_id`, and mustering
  uses the `revolt` RNG stream. Risk includes blocked citizen aspirations; a one-settlement realm
  can only rise naturally in a severe crisis (risk 0.88+) with a frontier district. Independent
  former breakaways keep `is_rebel` as a protected successor marker outside AI war pools, while
  `CivilWarSim.is_active_rebel` lets the inspector and God Mode treat them as sovereign realms.
  Successor states inherit the parent's technologies at secession and
  `TechnologySim.share_kin_knowledge` copies any later parent discoveries while the two remain at
  peace (and immediately on negotiated independence). `TechnologySim.update_world_era` opens the
  final Age of Great Works when all living realms are fully learned, or when at least two realms
  exist, one is fully learned, every living realm is within one science of full mastery, and the
  Great Works threshold (`2 × living realms`) is met; this keeps a small late-born successor
  state from blocking the final age while preserving the normal all-mastered rule.
- **Trade connectivity floor (`EconomySim._ensure_same_civ_routes`):** after normal trade flows, a
  living multi-settlement realm with no internal flow that month exchanges a small 0.15–0.20 unit
  shipment between its nearest reachable pair, so a self-sufficient two-town realm keeps a real
  active trade route. External trade and prices are otherwise unchanged.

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
  world, damaged metadata or binary-copy fields) fall back to `.bak` and mark `recovered`; reject
  cleanly when both fail. After decoding `world` (exact blob when its hash matches, readable JSON
  otherwise), `WorldState.validate_dict` checks the structure before any state is built, so a
  damaged save is refused with a readable message and `world: null` instead of half-loading.
  A hash-verified binary copy loads even when the readable world is missing or not an object.
  A structurally damaged primary also falls back to `.bak` when the backup world validates.
  Then `WorldState.from_dict` rebuilds typed fields; faction entries preserve both numeric fields
  and the text `interest`; `rebuild_civ_settlement_lists()` and `Effects.refresh()` run for
  derived indexes/modifiers. Saved service values are trusted as-is (no recalculation), which
  keeps loaded states bit-identical to the saved state and allows deterministic continuation
  from the restored RNG streams. Civilization Great Works fields (`mastery_event_id`,
  `great_works`, `active_great_work`, `great_work_progress`, `great_work_start_event`,
  `  last_great_work_event`) default safely when absent, so older saves load; a legacy full-tree
  realm gets its mastery event on the next monthly step. `SettlementState.monuments` and
  `CivilizationState.monuments_placed` default safely; `SaveManager.load_slot` calls
  `ProgressSim.ensure_monuments` so legacy saves backfill monuments for completed works once
  without duplicates or stray monuments for capital-less realms. Army, battle and revolt state fields
  (`is_rebel`, `parent_civ_id`, `revolt_cause`, `autonomy_level`, `autonomy_regions`,
  `rebellion_cooldown_year`, `last_revolt_id`, region `occupied_from`/`occupied_year`, war
  `is_civil_war`/`revolt_id`, `WorldState.armies/battles/revolts/next_*_id`) default safely when
  absent; loading an older save with no armies materializes them through `ArmySim._ensure_world`
  on the first monthly step, and `WorldState.from_dict` clears `_army_path_cache` and rebuilds
  indexes so post-load continuation follows the uninterrupted run.
- **Validation:** format name, integer version (`> SAVE_VERSION` rejected as newer, `< 1`
  rejected as too old), dictionary metadata, string binary-copy fields, and either a readable
  world with regions/civs arrays or a non-empty binary copy. `WorldState.validate_dict` (in
  `world_state.gd`, next to `to_dict`/`from_dict`) owns the world schema: whole-number width,
  height, year, month, tick count and seed; dimensions 8–512; calendar ranges (month 0–11,
  non-negative year and ticks); exactly `width × height` region records, each with matching id,
  consistent `x`/`y` coordinates, non-empty biome string, `land` bool, `neighbors` array and
  integer owner/settlement ids; at least one settlement with a unique id, non-empty name,
  in-map region, valid realm, whole-number `founded_year`, finite non-negative population and
  numeric satisfaction/wealth, dictionary cohorts (non-negative children/adults/elders) and
  numeric dictionaries for classes, buildings, inventory and services; at least one realm with
  id equal to its index, non-empty name, government present in the data pack, bool `alive`,
  numeric `capital_id`, array `settlement_ids`, finite core stats (treasury, tax rate,
  stability, legitimacy, capacity, military, exhaustion, prestige, satisfaction) and dictionaries
  for techs, research, laws, relations, classes and factions; region owner and settlement links
  must resolve; dictionary entries in any present events, world history, trade routes, wars,
  armies, battles, revolts and religions lists; dictionary settings, prices, market data,
  cooldowns, first buildings and RNG states, with stream states as signed or unsigned decimal
  strings (or whole numbers). Deep sections added after the first save format remain optional
  and are filled by `from_dict`. `load_slot` additionally checks for non-empty
  regions/civs/settlements after conversion.
- **Metadata:** world name, seed, year, month, population, settlements, living/total realms, era
  name, mode, player realm id, save timestamp, version, optional label.
- **Slot info:** `slot_info(key)` reports `exists`, `valid`, `corrupt` (primary unreadable or
  structurally damaged, backup valid), `backup_ok` (backup parses and its world validates), and
  metadata. `list_slots()` returns six numbered slots; `latest_key()`
  picks the newest valid save between autosave and slots; `delete_slot()` removes primary, backup,
  and temp files.
- **Settings:** `user://settings.json` (separate from worlds) with defaults for `high_contrast`,
  `colorblind`, `reduced_motion`, `font_scale`, and `speed`; unknown keys and bad values are
  dropped/clamped on load.

Tests cover round-trip equality, deterministic continuation, a two-stage save/load/resume chain
with exact state, armies and random streams, overwrite backups, primary corruption recovery,
double corruption, newer version, wrong format, missing world, damaged metadata, damaged binary
copy plus damaged readable world, a structurally damaged primary recovering from a valid backup
and being reported as corrupt by slot info, intact binary copy winning over damaged readable JSON,
an intact binary copy rescuing a badly damaged readable world, damaged binary copy falling back
to intact readable JSON, 17 damaged world shapes (truncated regions, wrong region coordinates,
sparse or malformed region, settlement and realm records, out-of-map or unknown-realm
settlements, bad populations, missing settlements, bad dimensions, calendar or month, bad event
entry, bad random-stream state), leftover temp files, autosave, deletion, settings
persistence, and legacy saves without Great Works fields. A 98-check realism-doc group checks
the 47-row number table, 67 stored formula samples and generated prose formulas in
`docs/REALISM.md`, README and `docs/GAME_DESIGN.md` counts and formulas, and version claims
across `project.godot`, the title screen, help credit, user guide and `CHANGELOG.md`.

## 7. UI architecture

- **`WorldseedApp` (`scripts/ui/main.gd`, class `WorldseedApp`)** owns the world, map, HUD,
  overlays, toast layer, settings, selection, layer, speed, and clock. Responsibilities:
  boot and showcase world generation, main menu state, starting/continuing/loading/saving/deleting
  worlds, modal routing (`open_modal`, `close_modal`, `open_chronicle`), stepping and pausing,
  layer switching, selection validation, power use, settings application (theme flags → theme
  refresh → HUD rebuild → overlays refresh), toasts, and keyboard input (`Esc`, `Space`, `0–3`,
  `F`, `T`).
- **`HudLayer`** builds the top bar (world name/date, time controls, modal shortcuts), the
  twelve-layer left rail, and the ticker; it hosts `InspectorPanel` on the right. It is hidden in
  the menu and rebuilt on theme changes.
- **`InspectorPanel`** renders live panels per selection type (world, region, settlement, civ,
  notable, war, route) from real state. It includes charts, service bars, lists of buildings,
  stores, laws, techs,   Great Works, decisions, relations, and role-gated action controls wired to
  simulation functions (`ConstructionSim`, `PoliticsSim`, `TechnologySim`, `ProgressSim`,
  `DiplomacySim`, `ConflictSim`). Settlement panels also show a **Great Works** section listing
  standing monuments with their category and description. Action results are shown as toasts and
  trigger a UI refresh.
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
  boats, birds, smoke, clouds and waves. Draws the military layer over the map on every map
  layer: animated army banners/figure columns in realm or rebel colours with strength bars,
  commander/status labels, march trails, siege rings, battle clashes with side arrows and
  health bars, occupied-district hatching, rebel borders and distinct breakaway realm tints;
  hit-tests armies, battle clashes, revolts and rebel realms and shows tooltips for them.
  Completed Great Works are drawn after the military layer as monuments above their settlements
  (`_monument_positions`, `_draw_monuments`, `_draw_monument`, `_draw_monument_marker`):
  category-specific marble-and-gold structures at detail zoom or category-coloured diamond
  markers at far zoom, fanned along an arc (capped at 13, with spread and size adapting to the
  count). `_monument_at` hit-tests them; hover and click check monuments after battle core
  clashes but before armies, revolts, buildings and settlements, the tooltip names the work,
  its category and settlement, and clicking emits `settlement_clicked`. Supports
  camera pan (drag), wheel zoom around pointer, smooth focus, double-click focus, follow target
  (including army follow), hover tooltips, selection highlights for
  region/settlement/citizen/building/religion/army/battle/revolt, twelve layers, and chrome
  margins that keep the map clear of the HUD rail and inspector. `apply_settings` drives quality
  (`low`/`medium`/`high`), `show_citizens`, `show_weather`, `reduced_motion`, high contrast and
  colorblind palette. Emits `region_clicked`, `settlement_clicked`, `army_clicked(aid)`,
  `battle_clicked(bid)`, `revolt_clicked(rvid)`, `citizen_clicked(sid, cid)` and
  `building_clicked(sid, bid)`.
- **God Tools (`god_panel.gd`):** `GodToolsPanel` builds the scrollable action cards from the
  current selection and a persistent draft (`overlay._god_draft`). It calls `GodMode` static
  actions; `WorldseedApp.god_result` validates, toasts, refreshes map/HUD and rebuilds the modal.
  The military card offers spawn army (owner + soldiers in the selected district), strengthen,
  march, besiege, hold, disband, trigger rebellion/civil war (cause + optional rebel name), resolve
  an active revolt as independence, autonomy, reforms or suppression, and join rebels or parent.
  The **Great Works and monuments** card calls `GodMode.raise_great_work` for the selected realm
  and lists every Great Work sorted by name, defaulting to the first unfinished work. God
  actions require `world.settings.mode == "god"`.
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
- Settlement rendering uses representative citizen dictionaries (2–6 core citizens plus up to 8
  household members per settlement) rather
  than every simulated person, keeping map cost independent of total population. Culture,
  religion and society update in staggered intervals (society monthly, spread quarterly, drift
  and institutions annually) so deep simulation adds little per-tick work. Simulation population
  limits scale fertility down above the chosen cap without removing people.
- Trade reachability and partner lists are cached on `WorldState` (`_trade_partners`,
  `_trade_partners_sig`, `_reach_cache`) and cleared annually or when settlements/founding change.
  Settlement lookup indexes are built lazily, neighbour/border/reach queries are cached, simulation
  context objects are reused, AI construction is staggered across the year, and stock quantities
  are capped. Historical full-run timings are recorded in `docs/PLAYTESTING.md` sections 8, 10
  and 11; the latest full run took 412.2 s (about 7 minutes, including soak) on this shared VM, so expect
  roughly 1.5–3 minutes depending on machine load. The parallel worker timeout is 600 seconds.
- Balance-only probes: a development build simulated 12 months at 32 settlements in ~0.9 s
  (quarterly AI and diplomacy dominated; caching reachability reduced diplomacy cost). In the
  automated suite, a 12-year Small (32×20, 4 realms) campaign runs in roughly 1.2–1.7 s including
  generation and invariant checks (~100–150 ms per simulated year). Headless performance varies
  by machine; the suite asserts a generous ceiling (< 5 s per year on Small).
- History arrays are trimmed (world 500, civ 300, settlement 260 years) to bound save size and
  memory; the chronicle keeps up to 9,000 events with compaction.

## 9. Testing and CI

- `tests/run_tests.gd` (SceneTree script, Godot headless): 1222 fast checks plus 38 soak checks
  (1260 total), including a 114-check `_test_statecraft` group for governments, councils,
  public opinion, corruption, succession, diplomacy, subjection and military readiness, a
  27-check `_test_citizen_life` group for households, schema, links,
  routines, neighborhoods, decisions, determinism, archives, save round-trips, legacy upgrade,
  archive lookup and migration, a 121-check `_test_military_and_revolts` group for on-map warfare
  and civil wars, a 75-check `_test_crown_ambitions` group for ruler ambitions, a 46-check
  `_test_monuments` group for Great Work monuments and God raising, a 77-check `_test_save_load`
  group (round-trip, continuation chain, recovery and damaged-save refusal), a 13-check
  `_test_determinism` group and a 98-check `_test_realism_docs` group.
  Tests use `SaveManager.configure_for_tests("user://test_saves")` and clean
  up files before and after. World-state hashing canonicalises ints/floats and sorts keys so exact
  JSON comparisons ignore numeric type representation.
- `tests/deep_sim_tests.gd`: 233 checks covering initialized culture/religion/society/citizen
  state (including the 2–6 core roster guard) and determinism, 20–30 year evolution invariants and deep events, culture and religion
  actions (creation, state faith, reform, conversion, long spread runs), all government ids and
  elections/revolutions, every GodMode action and role guard, population-limit behavior, exact
  deep save round-trips, and legacy-save backfill.
- `tests/perf_bench.gd`: permanent headless benchmark for +1 month, +1 year, +10 years,
  +100 years, +1,000 years, large population, many civilizations, and large history. It records
  average/worst month times, static memory, and entity counts; see `docs/PERF_REPORT.md`.
- `tests/ui_god_smoke.gd`: boots `Main.tscn`, checks the God role in New World, starts a God Mode
  world, opens God Tools, presses every card's core buttons against the live world (technology,
  law, resources, population, faith, culture, government, ruler, treaties, war/peace, golden age,
  Great Work monuments via Raise Great Work → map `_monument_at`/hover/click → settlement inspector
  **Great Works** section, realm creation, terraforming), opens
  citizen/building/religion/realm inspector panels, tests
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
  int/float and sorted-key digest as the main suite. The coordinator waits up to 600 s for the
  three workers on slower VMs. Run `-- --no-soak` to skip the soak during quick development.
- `tests/ui_smoke.gd`: instantiates `res://scenes/main/Main.tscn` using an isolated save
  directory (`user://test_ui_saves`, configured with `SaveManager.configure_for_tests` and cleaned
  up afterwards, so player saves are never touched), opens every menu modal, starts Steward and
  Manage worlds, steps time, exercises selection variants, saves/loads/deletes, returns to the
  menu, opens all in-game modals, switches layers, invokes the Manage inspector action handlers
  (tax, research focus, build, infrastructure, law toggle, reform, gift, founding, Great Work
  start) against the live world, and reports errors via exit code. `tests/ui_god_smoke.gd` covers
  God Mode, army/battle/revolt inspectors, army follow and God military/civil-war actions.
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
  `docs/`, `build/`, `tools/`, `out/`, and `dev_server.py` are excluded, so temporary screenshots in
  `out/` and the preview scripts never enter the `.pck`. `assets/new_upload/*` (the GitHub drop
  folder for new asset uploads, with its own `README.md` and `.gdignore`) is also excluded from
  both presets and from the preview rebuild check in `dev_server.py` (`IGNORED_SOURCE_PATHS`)
  until its files are wired in. `build/` is git-ignored; the export is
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
- `preview_supervisor.sh` is a foreground bash loop that holds an exclusive `flock` on
  `$TMPDIR/worldseed-preview-supervisor.lock` (so only one supervisor runs), writes its pid to
  `$TMPDIR/worldseed-preview-supervisor.pid`, and runs `python3 dev_server.py` as a child. When
  the child exits or is killed, the supervisor logs the exit status, waits about one second and
  starts it again; when the supervisor itself gets INT/TERM/HUP or exits, it stops its child.
- `start_preview.sh` is the idempotent one-command entry point: it checks the lock and
  `/healthz`; if no supervisor runs it starts `preview_supervisor.sh` detached with `nohup
  setsid` (its own session, output appended to `$TMPDIR/worldseed-preview.log`); if a
  supervisor already runs it only waits for `/healthz`; if an unsupervised server already answers
  it tells the user to stop it before enabling auto-restart. It then polls `/healthz` until the
  server answers 200 or exits 1 after `WORLDSEED_PREVIEW_TIMEOUT` seconds (default 240) with the
  last log lines. `--foreground` runs the supervisor in the terminal instead. `package.json`
  exposes it as `bun run dev`, `bun run start`, `bun run preview`, `bun run
  preview:foreground`, and `bun run build:web`. `dev_server.py --build-only` takes the same
  export lock as the server's automatic build. Because the supervisor runs `dev_server.py`
  again on every restart, the stale-export check and the Godot download fallback also run only
  when needed on each start.
- In Freebuff Cloud, the project's **Project settings → Startup script** is stored by Freebuff,
  not in the repository or the sandbox. The World-Sim project
  (`c2d8fd1b-d9cc-4d06-ab86-b605cd973a0d`) has `bash start_preview.sh` saved at revision 1; the
  settings page saves it with `PUT /api/workspace/cloud/projects/<project id>/settings` and
  the value reads back from `GET` on the same path. Freebuff's in-app help says the script
  runs once in each new Cloud chat workspace before the agent starts and that existing
  workspaces are unchanged; its public docs page instead says it runs when the project
  machine starts. The setting record, the exact help text and what was not observed are in
  `docs/PLAYTESTING.md` section 4. `bash start_preview.sh` was verified from a clean
  post-reset state (no `build/`, no Godot binary, no runtime files, no processes). A full
  sandbox reset or restart kills the supervisor too, so this existing workspace needs one
  manual `bash start_preview.sh`; a dead server process is restarted by the supervisor
  without help. The script must be in the workspace that runs it: the preview scripts exist
  only on local branches so far and still have to reach the shared default branch.

## 11. Known technical limitations

- Saving relies on Godot's `var_to_bytes`/`bytes_to_var` format for the exact blob; a save
  written by a different Godot major version may not decode, in which case the loader falls back
  to the readable JSON world (with minor float rounding).
- The chronicle condenses oldest routine entries at 9,000 events; high-importance entries are
  kept, but some very old low-importance links disappear and are reported as condensed.
- Simulation is single-threaded and CPU-bound on large worlds; no incremental sleeping of distant
  settlements yet.
- Armies are operational map units with monthly turns, not tactical squads; there is no
  real-time battlefield control, naval warfare or separate unit-type roster (infantry/cavalry/
  artillery). Battles resolve from army stats, commander, technology, morale and terrain.
- Peace terms are settled by war score, exhaustion and occupation through the existing
  sue-for-peace/AI peace flow; there is no player-drafted treaty-terms editor yet (God Mode can
  end wars or resolve civil wars directly).
- UI is built programmatically; there are no `.tscn` files per screen, so layout changes are
  code changes and headless tests do not verify pixel-level appearance. Browser verification was
  done manually through screenshots and synthetic input (see `PLAYTESTING.md`).
- The web preview relies on the browser's storage for `user://` saves.
- Localization and right-to-left layout are not implemented; all text is English.
- The 3D renderer cannot be measured for GPU frame time in the GPU-less cloud VM; FPS on
  real hardware is a target, not a recorded number (see `PERF_REPORT.md`).

## 12. 3D world renderer

`WorldView3D` (`scripts/world3d/world_view_3d.gd`) is a `SubViewportContainer` child of
`WorldMap` drawn behind the overlay. It owns a `SubViewport` with its own 3D world: camera,
sun, fill light, sky, fog, materials and content nodes. `WorldMap` still owns pan, zoom,
selection, layers and overlays; the 3D camera is computed from those values by
`_cam_state_for(pan, zoom, vc, vsz, fit_z)` and shared with projection and ground picking, so
overlay positions and clicks match the picture in 3D and in headless tests.

- Coordinates: 1 map pixel = 1 m; world X = map x - map_w/2, Z = map y - map_h/2, Y = height.
  `TerrainKit3D.height_at` interpolates the heightfield.
- `terrain_kit.gd`: staged heightfield build (`begin_build`, `step_heights`, `step_flatten`,
  `step_rivers`, `step_vertices`, `finish_mesh`, plus synchronous `build`). Per-district tables
  replace object lookups in the hot loop, a 1024-entry exponential lookup table replaces
  `exp()` per neighbour, and noise comes from a cached permutation table. Grid step is 4 / 5 /
  6.5 m for High / Medium / Low. `apply_layer_colors` blends biome colours with layer colours
  stored per vertex as the four nearest districts and weights. Heights are kept in
  `raw_heights` (before town flattening), `flat_heights` (after flattening, before rivers)
  and `heights` (final carved ground), with a per-cell `river_mask`. `step_rivers` builds
  `river_paths` from the simulation river districts (`RegionState.river`): one quadratic
  Bezier curve per river district from its centre to its `flow_to` neighbour's centre with the
  same bend as `WorldMap._draw_rivers` (12 segments, 13 sampled points; fallback to the first
  non-lake sea neighbour, else a single-point centre pool), samples the flat ground along it
  (`hs`), carves the channel (`RIVER_CORE` 3.8 m flat bed at `hs - 2.2 m`, `RIVER_BANK`
  9.5 m falloff, stored in `river_mask` and collapsing to the bed colour in vertex colours)
  and suppresses carving inside town flatten footprints. `_rebuild_river_mesh` builds
  `river_mesh`: a ribbon `RIVER_RIBBON_HALF` 3.4 m wide at `hs - 0.5 m` with upward normals,
  12 quads per curve. God Mode edits use the staged patch path (`begin_patch`, `step_patch`,
  `finish_patch`, `patch_settlement_ids`): `begin_patch` refreshes the per-district tables for
  the edited districts, computes the height-cell box within the 40 m blend cutoff (plus a
  margin) and unions the footprints of town sites whose flatten radius overlaps it;
  `step_patch` recomputes those height cells, re-flattens the touched towns from raw heights,
  unions the river carve reach of every river path whose flow touches the patch
  (`_p_cgx0.._p_cgy1`), resets and re-carves those rows, rebuilds the ribbon mesh, and
  recomputes vertices, normals and density colours over the expanded rect
  (`_p_gx0.._p_gy1`); the mesh upload runs as its own final stage (`_p_stage == 4`) so row
  work stays inside the 4.2 ms slice budget; `finish_patch` uploads both meshes.
  `WorldState.invalidate_terrain(rid)`
  (called by `GodMode.terraform`) bumps `_terrain_rev` and records the district in
  `_terrain_dirty_regions` (or `_terrain_dirty_all` when no district is named);
  `take_terrain_edits()` hands the list to the 3D view.
- River rendering: `WorldView3D` owns a `river_node` (`MeshInstance3D`) with `mat_river`, a
  river variant of `water.gdshader` (wave height 0.035, alpha 0.9, lighter tint), built and
  synced from `TerrainKit3D.river_mesh` after each terrain build or patch. Ribbon strip and
  pool triangles are wound clockwise seen from above (Godot front faces) with upward
  normals, so `cull_back` keeps them visible from the overhead camera. Both water materials
  come from `_make_water_material(is_river)` and share `_set_water_time` and
  `_set_water_sparkle`; `water.gdshader` multiplies `TIME` by `time_scale` so `Reduced
  motion` stops sea and river animation and data layers dim both sparkle values. Vegetation
  scatter skips cells with `river_strength_at > 0.15`; stats report `river_districts` and
  `river_mesh_tris`.
- `nature_kit.gd`: tree (broadleaf, conifer, palm, acacia, two variants each), bush, rock,
  grass and flower meshes with vertex colours and wind weights in `UV2.x`, plus
  `tree_lod_mesh(kind)` (24 / 42 / 12 / 12 triangles) for distant trees.
- `building_kit.gd`: `build_settlement(world, s, feat, terrain, quality)` returns one merged
  `ArrayMesh`, mill flag records (hub, yaw, radius, speed), smoke vent positions, building
  footprints for picking and a triangle count. It reads the settlement's buildings, tier,
  wealth, infrastructure, specialisation, culture style and monuments.
- `character_kit.gd`: `VARIANTS` (8), `HEADS` (3-4 head presets `[hair, hat, beard]` per
  silhouette, 30 in total), `head_count(name)`, `build_variant(name, head_idx = 0)`
  (palette-mode `MeshKit3D`), `appearance(cit, civ, region)` -> `{variant, colors[8], role,
  head}` (role first, then cold/hot climate preference, else seeded), `variant_index`, and
  `build_palette_texture(palettes)`.
- Crowd batching: `_build_characters` groups states into one MultiMesh per
  `variant|head` bucket (`_char_mms`, `_char_nodes`; each state stores `mm_bucket` and its
  `variant_name` / `head`), while `_char_variant_counts` still counts the 8 body shapes.
  Meshes are cached per `variant|head` in `_char_meshes`.
- Vegetation LOD: `_build_vegetation` fills `tree_buckets` (`kind|variant|chunk`, full
  trees) and `tree_lod_buckets` (`kind|chunk`, `tree_lod_mesh`) in the same pass;
  `_add_chunk_multimesh` tags nodes with `tree` / `tree_lod` / `grass` / `small` metadata and
  sets `visibility_range_begin` / `visibility_range_end` (full trees within `TREE_LOD_DIST`
  = 320 m, low-detail trees to `_tree_lod_end()`, props to `_small_end()`, grass per
  preset). `_apply_veg_quality` updates shadow casting and ranges for all of them.
- `mesh_kit.gd`: flat/smooth quad, box, cylinder, tube, sphere, loft and gable helpers that
  append to packed vertex arrays; `commit()` builds a non-indexed `ArrayMesh`.
- Shaders in `scripts/world3d/shaders/`: `world_lit` (vertex colours, emission, wind sway,
  per-instance tint), `terrain` (vertex colours plus tiling noise detail), `water` (animated
  procedural surface with a `time_scale` multiplier for sea and rivers), `character` (palette
  lookup and limb animation from `INSTANCE_CUSTOM`).
- `MultiMesh` vegetation and crowds enable `use_colors` with white instance colours because
  Godot 4.8 Compatibility renders vertex colours black when custom data is used without
  instance colours (godotengine/godot#125906).
- Settings: `apply_settings` maps Low / Medium / High / Custom to quality fields, render scale,
  shadows, foliage density, rich citizens and `auto_performance`. `_apply_quality_now` sets
  the directional shadow atlas through `RenderingServer.directional_shadow_atlas_set_size`
  (2048 px on High or Custom with shadows, 1024 on Medium, 512 on Low), fog, glow, shadow
  distance, render scale, wind and material speeds, then calls `_apply_veg_quality()` and
  `_apply_smoke_flags()` (smoke emitters stop on Low or with `Reduced motion`).
  `_update_governor` averages frame time in one-second windows and calls `_shed_load` /
  `_restore_load`, which only step `_dyn_scale` (0.55-1.0) and toggle `_dyn_shadows_off`.
- Runtime: `_process` advances crowd behaviour (`_update_characters`, skipped when citizens are
  hidden), rotates mill sails, updates the selection ring, runs the governor and rebuilds at
  most one dirty settlement per frame (`_settle_dirty`), then rebuilds the crowd once all towns
  have anchors. While a dialog pauses the world it still finishes pending settlement and crowd
  rebuilds and moves the selection ring. `sync_world` compares settlement signatures and the
  crowd signature. `_poll_terrain_edits` runs in `_process` (before the paused branch) and in
  `sync_world`; when `world._terrain_rev` changes it starts a `TerrainKit3D` patch and advances
  it with `_step_terrain_patch` in 4.2 ms slices.   `_finish_terrain_patch` reassigns the terrain mesh
  (on a non-terrain layer it re-applies that layer's colours in the same upload), syncs the
  river ribbon mesh, clears the cached camera target, queues touched towns in `_settle_dirty`,
  starts `_start_vegetation_refresh` once no more edits are pending and restarts the patch if
  more districts were queued meanwhile. The vegetation refresh is also staged: `_step_vegetation(3500)` scatters regions
  in slices, then builds the MultiMesh buckets one at a time; `_process` steps it before the
  paused branch, so it also runs while the God Mode window pauses the world. While a patch is
  active, `TerrainKit3D.height_at` keeps returning the pre-patch heights (a snapshot of the
  old grid) until `finish_patch` uploads the new mesh. `tests/world3d_smoke.gd` covers
  in-place heightfield, mesh, colour, vegetation, layer, picking and far-terrain checks,
  plus a town-district edit, two chained edits on the political layer, a Carve River edit,
  a town river centre staying dry and a patched-with-rivers-vs-fresh-rebuild equality check;
  `tests/ui_god_smoke.gd` covers Raise Mountains, Grow Forest and Carve River from the open
  God Mode window while time is paused.
- Verification: `tests/world3d_smoke.gd` and `tests/perf_3d_probe.gd`; software WebGL 2
  screenshots through the web export and headless Chromium. See `VISUALS_3D.md`.
