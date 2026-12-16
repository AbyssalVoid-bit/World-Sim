# WORLDSEED — Architecture and Design Decisions

This file records significant decisions in a short ADR style: context, decision, and
consequences. Dates are 2026-12 unless noted.

## ADR-01 — Godot 4.8 Stable with GDScript

**Context:** The brief requires Godot 4.8 Stable and GDScript, a 2D strategy map, and a web-
playable build. **Decision:** Build the game as a single Godot project with GDScript only, no C#,
no plugins, and no external runtime dependencies. The Web export uses the no-threads template so
the build works on ordinary static hosting without SharedArrayBuffer constraints.
**Consequences:** Fast iteration and readable code; single-threaded CPU-bound simulation; web
file sizes are dominated by the Godot WASM runtime (~32 MB).

## ADR-02 — Custom-drawn hex map rather than TileMap

**Context:** The world is a 40×25 odd-r offset hex grid with ten analytical layers, realm borders,
trade arcs, markers, hover tooltips, and zoom. **Decision:** Draw the map in a single custom
`Control` (`WorldMap`) using `_draw()` primitives and manual camera math (pan, zoom around
pointer, pick region/settlement).
**Consequences:** Full control over layer colouring, performance, and input; no editor-authored
scene; map geometry must stay in sync with HUD chrome margins (left rail 156 px, top bar 74 px,
inspector 404 px, ticker 42 px when visible).

## ADR-03 — Programmatic UI with a shared kit/theme

**Context:** Most screens are information-dense inspectors and dialogs whose layout depends on
live state. **Decision:** Build all UI in GDScript using `UIKit` and `UITheme` helpers instead of
authoring many `.tscn` files. Only the main scene is a `.tscn`.
**Consequences:** UI is version-controlled as code and easy to generate per state; layout bugs
must be caught by headless smoke tests and visual browser review; theme changes rebuild the HUD
and active overlay.

## ADR-04 — Static simulation modules over plain state objects

**Context:** Many systems read and write shared world state each month. **Decision:** Represent
state as `RefCounted` classes with `class_name`; implement simulation as static functions on
`*Sim` classes orchestrated by `Simulation`. Avoid autoloads and hidden singletons. Data is
loaded into static dictionaries on `GameData`.
**Consequences:** Easy to instantiate multiple worlds in tests; `GameData.load_all()` must be
called before any simulation; no scene-tree dependency in simulation.

## ADR-05 — Named RNG streams and deterministic simulation

**Context:** The brief requires a deterministic seeded simulation and save/load continuation.
**Decision:** Derive a named `RandomNumberGenerator` per system from the world seed
(`world.rng("technology")`, etc.). Save the state of every stream. Simulation must not consult
global RNG functions.
**Consequences:** Systems cannot accidentally perturb each other's random draws; saving and
restoring gives identical future random sequences. Tests compare canonical state hashes after
5 years from the same seed and after loading a save.

## ADR-06 — Data-driven JSON packs with load-time validation

**Context:** Content (20 resources, 30 buildings, 37 technologies, 6 governments, 13 laws, 8
cultures, 12 traits, disasters/epidemics) should be editable without touching logic.
**Decision:** Store content in `data/**/*.json`; `GameData.load_all()` reads and validates
cross-references (resource ids in recipes/costs, technology prerequisites and unlocks, law
requirements, building requirements) and exposes helper accessors.
**Consequences:** Content changes cannot silently reference missing ids; web exports must
explicitly include JSON files (`include_filter`). Numbers in data are the single source of truth
for building costs, recipes, effects, and tech costs.

## ADR-07 — Three roles with AI skipping only for the player's realm

**Context:** The brief asks for Observer, Steward, and Manage modes. **Decision:** Store role in
`world.settings["mode"]` and the managed realm in `player_civ_id`. `CivilizationAI`,
`DiplomacySim.quarterly_ai`, and `ConflictSim.ai_quarterly` skip realms where
`Simulation.is_player_controlled(world, civ)` is true. World powers check the Steward role.
**Consequences:** A managed realm only acts when the player acts; the rest of the world runs
normally. Manage worlds behave like Observer worlds for AI realms, which keeps tests simple. A
player who does nothing will watch their realm stagnate rather than be AI-managed.

## ADR-08 — Causal event schema

**Context:** History must never show unexplained outcomes. **Decision:** Every event carries
`id, year, month, type, title, text, importance, location, region_id, settlement_id, civ_ids,
causes, cause_ids, immediate, followed_by, icon`. `Chronicle.add_event` links a new event into
each referenced parent's `followed_by`; the chronicle UI presents causes, linked earlier entries,
immediate effects, and linked later entries, and states explicitly when none were recorded.
Events are written by simulation systems (not by the UI), including power uses.
**Consequences:** The chronicle is a graph, not a flat log; tests enforce the contract on all
events for multiple seeds. Systems that forget to attach causes to a dramatic outcome will fail
the event-contract test.

## ADR-09 — Chronicle compaction preserves chains

**Context:** Long campaigns could grow the event list without bound. **Decision:** Cap at 9,000
events; when full, drop the oldest 25% of importance-1 entries, keep importance-2/3 events,
renumber ids sequentially, and remap `cause_ids`, `followed_by`, and settlement event ids.
**Consequences:** Memory and save size stay bounded; some old routine entries vanish but chains
stay consistent. Tests accept links to ids below the retained range as condensed history.

## ADR-10 — Save format: atomic JSON plus exact binary world blob

**Context:** JSON is readable and robust for metadata, but Godot's JSON round-trip did not preserve
double precision exactly; tests showed a loaded 3-year save diverging from the original timeline
within 4 more years (47 vs 48 events). **Decision:** Keep a readable JSON world as fallback, but
add `world_blob` (base64 of `var_to_bytes(world.to_dict())`) with a SHA-256 hash. On load, use the
blob if its hash matches and it decodes; otherwise fall back to JSON. Writes go to `.tmp`, are
parsed back, the previous save is copied to `.bak`, and the temp file is renamed into place.
**Consequences:** Exact round-trip and deterministic continuation were achieved and are tested.
Save files are larger (roughly 0.8–1 MB for a mature small world) because they contain both
representations. Cross-engine-major blob incompatibility falls back to slightly rounded JSON.

## ADR-11 — Trust saved derived values on load

**Context:** `SaveManager.load_slot` originally recomputed services on load, which changed
health, housing ratio, admin efficiency, and dropped extra service fields, making the loaded
world diverge from the saved one. **Decision:** Do not recalculate services on load. Trust saved
stocks, services, caps, and caches that are serialized; only rebuild index-like structures
(`rebuild_civ_settlement_lists`, `Effects.refresh`, clearing trade partner/reach caches).
**Consequences:** Exact state equality and deterministic continuation; older future save formats
must include all derived fields they rely on or add migrations.

## ADR-12 — Test strategy: headless simulation suite + UI smoke + CI

**Context:** A simulation with many interacting systems regresses easily, and the UI is
programmatic. **Decision:** Maintain `tests/run_tests.gd` (data, worldgen, determinism, long-run
invariants, event contract, economy, drought/migration, technology, politics, diplomacy, war,
construction, saves) and `tests/ui_smoke.gd` (boots the real main scene and walks modals/roles).
Run both in GitHub Actions. Browser visual checks are done during development and recorded in
`PLAYTESTING.md`.
**Consequences:** 534 fast simulation/data checks run in about five seconds headlessly (572 with
the 400-year soak, which takes about three minutes); UI layout and pixel correctness are not fully
covered by CI and require browser review.

## ADR-13 — Balance changes during implementation

These were applied after simulation probes and recorded in the changelog/playtesting notes:

- **Food consumption:** the coverage ratio originally divided available food by need; corrected
  to need/available. Spoilage now barely affects durable goods and uses a base food rate plus
  overflow above storage.
- **Trade volume:** inter-realm trade read a non-existent dictionary key; fixed to use the
  intended volume field.
- **Bootstrap building costs:** lumber camps cost 42 gold and no tools; sawmills take 10 timber;
  quarry/clay pit/copper mine/copper smelter/mason drop tools costs; waterworks require 2 tools.
  AI building utility accounts for local vs. globally available goods, and lumber camps are
  prioritised so early construction does not stall.
- **Expansion:** AI founding requires 58 gold plus 16 timber, 1 tool, 10 grain, 5 vegetables from
  the origin settlement. Terrain buffer and border restrictions in construction were removed so
  realms can create contiguous borders.
- **Diplomacy:** treaty thresholds set at trade 14, non-aggression 36, alliance 60, union 82,
  with a +4 courtesy baseline. Friction is 0.8 per bordering district. Land trade reach is
  12 + capacity×8. AI gifts are quiet (not chronicled), only sent when there is no trade pact and
  relations are cool, with a 72-tick cooldown. Trade reach checks are cached on WorldState and
  invalidated yearly/when founding occurs.
- **War:** war score considers ruler traits, relations, exhaustion, and luck; AI declaration
  threshold requires a score above 0.14, with monthly chance `(score − 0.14) × 0.32` clamped to
  2%–22%. A dedicated war test forces a conflict, checks invariants and events, and negotiates
  peace.
- **Budget/army upkeep:** AI prioritises keeping food security, housing, and a positive treasury
  before expansion or war.

## ADR-14 — Typography and accessibility

**Context:** Default Godot fonts look generic and text in dense inspectors can become tiny in a
scaled web canvas. **Decision:** Bundle Cormorant Garamond (display) and Manrope (body) under
OFL; centralize font sizing in `UITheme.fs(size)` with a 1.08 reading boost and user font scale
(0.9, 1.0, 1.15); provide high-contrast, colorblind-safe palette, and reduced-motion settings;
make decorative controls mouse-transparent so scrolling is never blocked.
**Consequences:** Clear visual identity and better readability in the 1008×659 browser preview;
very long labels must wrap or clip with tooltips, and dense rows use a title/action line plus a
full-width detail line.

## ADR-15 — Web build served by a small Python dev server

**Context:** The preview environment serves the game through a port; Godot web exports must be
served over HTTP with correct MIME types for `.wasm` and `.pck`. **Decision:** Ship
`dev_server.py` as the single preview entry point (threaded static server bound to `0.0.0.0` with
injected `PORT` support, correct MIME types, no-store caching, `/healthz`, COOP/COEP/CORP headers,
and automatic Godot Web export when `build/web` is missing or stale), plus a `package.json` whose
`dev`/`start`/`preview` scripts call it and `build:web` rebuilds. Provide an
`export_presets.cfg` targeting `build/web/index.html`.
**Consequences:** A fresh or restored workspace can start the game with one command and no
prebuilt files; `build/` stays out of git. A killed server process is restarted by the
supervisor. For new Cloud chat workspaces the Freebuff project Startup script is set to
`bash start_preview.sh`; that setting lives in Freebuff, not the repository, and Freebuff's
in-app help says it runs once in each new Cloud chat workspace before the agent starts, with
existing workspaces unchanged (see `docs/PLAYTESTING.md` section 4). A clean-state run of the
command recreated the missing Godot binary and export in 6 s; a real project-machine restart
with the setting saved has not been observed, and new chat workspaces still need the preview
scripts on the shared default branch. The no-threads build does not require cross-origin isolation, but headers are harmless and
help if a threaded build is used later.

## ADR-16 — No audio, English only, no cloud saves in 0.9.0

**Context:** Time and scope were focused on simulation depth, causality, correctness, and a
coherent UI. **Decision:** Ship 0.9.0 without sound, localization, or cloud storage, and say so
in the docs and roadmap instead of stubbing non-functional controls.
**Consequences:** Every visible control does real work; missing features are explicit roadmap
items.

## ADR-17 — Great Works follow-up: authored branch effects, one legacy rule and quality debt

**Context:** Exclusive traditions and long capstones ended the old uniform convergence, but the
first exclusive build moved Large harsh war pacing from the tuned 23 wars / 46 active war years /
max 8 per pair / 4 wars and 6 final-century treaties to 25/49/9/5/6. A temporary fix blended each
tradition's two branch works 35% toward the old all-works package with four-decimal values and a
near-identical cross-domain effect list; the follow-up review rejected that data quality. The
legacy path also left quality debt: mixed saves had no single rule, the soak counted foreclosed
works with a loop instead of state, and duplicate or null-looking report fields obscured results.
**Decision:** Replace the blend with small, human-authored, thematic effect sets for the six
exclusive branch works, using clean two-decimal values (Central Bank: commerce/tax/building cost/
stability; Telegraph: commerce/tax/administration/culture spread/infrastructure; Model Ironworks:
industry/tools/smelting/mining/building cost; Grand Exposition: culture/commerce/stability/
legitimacy; Civil Service College: administration/tax/stability/legitimacy; National Museum:
culture/culture spread/education/research). Leave capstones and every conflict, war, truce,
cooldown, weariness and treaty constant untouched (`conflict_sim.gd` differs from the pre-pass
baseline only by test-scaffolding deletions). Sweep capstone gold timing and thematic effect
strengths in Large harsh; the measured curve is recorded in `docs/PLAYTESTING.md`.
`ProgressSim.reconcile_tradition` owns the legacy rule everywhere (stored field, else active
branch work, else a single completed branch, else open), and `_complete_work` persists an active
branch's tradition on completion. `soak_core.gd` collects a `work_events` timeline and derives
work counts, timing, late completions, rival-completion checks and end-state metrics in
`_build_work_metrics`, using `ProgressSim.foreclosed_work_count` for real foreclosed counts and
omitting duplicate or null fields.
**Consequences:** Fresh 400-year soaks give Large harsh 24 wars / 49 active war years / max 9 per
pair / 5 last-century wars / 7 last-century treaties with a 24-point prestige spread, three late
completions (376, 389, 395) and one active work at Y400; Small harsh is exactly unchanged from the
previous pass (7/15/7/2/9) and Small gentle is 26 / 54 / max 11 / 8 / 10 with a 32-point spread.
No tested clean authored effect set or capstone-gold timing reached the exact 23 / 46 / 8 / 4 / 6
target; clean variants gave 24–27 wars, the only 23-war point was the rejected four-decimal blend
(still 45 active years and 5 treaties), and more aggressive variants flipped a tradition to
Industry and cut the spread to 14. The exact target stays **unresolved** without changing conflict
rules, and the measured trade-off is recorded in `docs/PLAYTESTING.md`. The tradition test group
is table-driven (30 checks, down from 74 repeated loops) with the same per-branch coverage plus
legacy mixed-completion and event-based work-metrics checks.

## ADR-18 — Living-world transformation architecture and pacing (0.10.0)

**Context:** The 0.10 transformation added deep culture, religion, society, government and God
Mode systems, a rewritten painted map, and new UI without discarding the deterministic 0.9
simulation. Adding seven governments to the data pack initially changed the weighted dawn
government picks, which diverted long seeded histories; new deep effects and annual elections
also shifted Great Work pacing and frontier borders.

**Decision:** Keep one seeded simulation and add deep state in backward-compatible fields on
existing state classes. Deep modules use independent RNG streams (`culture`, `religion`,
`society`, `government`, `god`), so old streams keep their sequences. Worldgen dawn picks stay
limited to the six founding constitutions (`WorldGen.DAWN_GOVERNMENTS`); the new constitutions
arise from annual conditions and God Mode. Elections change rulers and refresh effects but do not
drift realm personality. AI realms with two or more settlements, a working treasury and calm
unrest absorb one adjacent unoccupied land district every second year (`CivilizationAI._claim_frontier`),
so long campaigns keep living borders and wars remain reachable. Capstone Great Works cap the
research-point term of monthly progress at 5.0, keeping final projects multi-decade efforts while
common and branch works keep the original formula.

**Consequences:** All 400-year soak profiles pass again with living borders (11–28 wars declared
and concluded), all three traditions chosen in Small profiles, 2–3 traditions in Large, late
Great Work completions after year 375, and active capstones through year 400. Older saves load
with deep state backfilled by `ensure_world`; exact canonical save hashes round-trip. The four
roles, twelve layers, God Tools and painted map stay presentation/control layers over the same
simulation.


## ADR-19 — First-class on-map warfare and civil wars (0.11.0)

**Context:** War in 0.10 was resolved by monthly abstract strength rolls and secession was an
event-log entry; the map showed borders, not armies, battles, sieges or rebel realms. Adding
living warfare risked save incompatibility, nondeterministic pathing/battle rolls, runaway
armies starving economies, and civil-wars-as-noise in 400-year soaks.

**Decision:** Add backward-compatible state objects (`ArmyState`, `BattleState`, `RevoltState`,
plus fields on `CivilizationState`, `RegionState` and `WarState`) and two static modules:
`ArmySim` (recruitment from real population, monthly upkeep, weighted A* land pathing cached in
`WorldState._army_path_cache`, attrition, seeded multi-round battles on a `battle` RNG stream,
sieges, captures, retreats, cleanup) and `CivilWarSim` (condition-driven annual risk, breakaway
realm and civil war creation, outcomes, monthly collapse/resolution). `ConflictSim` owns monthly
orchestration and peace terms; existing `DiplomacySim` truces/cooldowns are reused. Civil-war
tuning uses a 0.72 risk threshold and 36-year realm cooldown; army war/peace target strengths are
45%/18% of military power, battle damage is 2%–20% per round with civilian loss capped at
min(0.8% of population, 2% of casualties + 0.2), and paid supply recovers 0.02/month. God Mode
actions remain guarded and all new state is serialized with defaults/backfill for old saves.
A small internal-trade floor (`EconomySim._ensure_same_civ_routes`) keeps a real route alive for
self-sufficient multi-settlement realms, which the new war outcomes exposed in Small gentle.
Successor states inherit their parent's sciences at secession and share later parent discoveries
while at peace (`TechnologySim.share_kin_knowledge`); the final era also opens when one of at
least two living realms is fully learned, every other living realm is within one science, and
the works threshold is met, because new civil-war states can otherwise strand the world one
science short of its final age. After review, the pass also ties risk to blocked citizen
aspirations, lets one-settlement realms with a frontier district rise only in a severe crisis
(risk 0.88+), marks independent former breakaways as sovereign in the inspector and God Mode
while retaining their protected `is_rebel` marker outside AI war pools (clearing it made
successor realms get conquered in civil-war-heavy seeds and broke the 400-year soak
demographics), clears occupation marks when a war ends (indemnity districts are ceded, not
occupied), and adds a clickable red rebel standard plus rebel-held-land revolt clicks on the
map.

**Consequences:** Seeded army materialization, battles, saves and 20-year post-load continuation
are deterministic and covered by a new fast-suite group and UI smoke checks. Existing 0.10
features and saves remain compatible (old saves gain armies on load/first step). Soak outcomes
are recorded in `docs/PLAYTESTING.md`; remaining gaps (naval war, tactical battles, player-drafted
peace terms) stay explicitly listed in the roadmap and out-of-scope section.
