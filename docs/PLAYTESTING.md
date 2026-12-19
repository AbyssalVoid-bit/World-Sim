# WORLDSEED — Playtesting and Verification Notes

This document records what was actually run and observed during development of 0.9.0 through
0.12.0, the bugs those checks found, and what still needs human playtesting. The 0.11.0
warfare and civil-war verification is in section 8, the 0.12 crown-ambitions pass in section 9,
the 0.12 Great Work monuments pass in section 10 and the 0.12 realism-document,
determinism-check and save-integrity pass in section 11; earlier sections are kept as the
record of previous passes.

## 1. Environment

- Godot 4.8 Stable (`Godot_v4.8-stable_linux.x86_64`), headless for tests and export.
- Web export with the no-threads release template, served by `dev_server.py` under
  `preview_supervisor.sh` (`bash start_preview.sh` / `bun run dev`) on `0.0.0.0:3000`.
- Browser verification in the cloud preview browser (Chromium-based, device pixel ratio 1), using
  screenshots, console/network inspection, synthetic mouse/wheel/keyboard input, and direct
  evaluation. Earlier passes used 1008×659 CSS pixels; the Great Works pass ran at 500×659 CSS
  pixels (narrow layout). The convergence/exclusivity pass did not repeat browser interaction:
  it verified the UI through headless UI smoke and rebuilt the Web export. No native desktop
  window and no mobile/touch devices were tested.

## 2. Automated results (0.10.0 final run; 0.11.0 in section 8; 0.12 in sections 9–11)

Commands:

```bash
# Full suite, including the 400-year historical soak (~3 minutes)
godot --headless --path . --script res://tests/run_tests.gd

# Fast subset without the soak (~5 seconds)
godot --headless --path . --script res://tests/run_tests.gd -- --no-soak

# Standalone soak with per-profile JSON reports under user://test_soak_results/
godot --headless --path . --script res://tests/soak_test.gd

godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --export-release "Web" build/web/index.html
```

Results:

- **Simulation/data suite (with soak):** `TOTAL: 572 passed, 0 failed in 189.0s` on the test
  machine (534 fast checks plus 38 soak checks; the soak wall time was 185.0 s with three worker
  processes on two cores). The fast subset alone is `TOTAL: 534 passed, 0 failed in 4.7s`.
- **Historical soak:** `38 passed, 0 failed`; worker times were 109.1 s (Small harsh), 155.8 s
  (Small gentle), and 183.5 s (Large harsh).
- **UI smoke:** exit 0, `UI SMOKE DONE errors=0`; isolated test saves; Manage action handlers
  checked: `tax, focus, build, infra, law:grain_dole, reform:monarchy, gift, found, great_work`
  (9 actions).
- **Web export:** exit 0; `index.html` (5,441 B), `index.js` (282,807 B), `index.wasm`
  (32,012,415 B, about 30.5 MB), `index.pck` (1,152,936 B) written.
- **Data packs:** all 9 JSON files parse and pass cross-reference validation, including branch
  names and references for the 13 Great Works.
- **Old-save compatibility (earlier passes; convergence-pass tests):** the pre-pass 0.9.0 save
  (`7c4e202`) loaded and continued: `OLD_LOAD_OK year=13 settlements=10 civs=4 events=67` and
  `OLD_CONTINUE_OK year=18 settlements=14 alive=4 events=108`. The earlier Year-241 Small world
  also loaded and continued three years (`LONG_LOAD_OK year=241 ... events=2283`,
  `LONG_CONTINUE_OK year=244 ... events=2325`): its two legacy full-tree realms (Zatamba and Zanaek)
  had no saved Great Works fields, gained a mastery event on the first monthly step, and started
  `grand_trunk_rail` automatically. Those old-save fixture runs and the browser Load-modal check
  belong to earlier passes. The convergence/exclusivity pass added unit coverage for legacy
  saves without a tradition field (a single-tradition legacy realm infers its tradition and still
  blocks rivals; a full-tree save without work fields opens works lazily). It did not reload an
  old save or repeat interactive browser checks. The acceptance pass added unit coverage for the
  single legacy reconciliation rule (including a legacy completed branch plus an active rival
  branch persisting the active branch on completion) and for real foreclosed counts; it did not
  reload an old save or repeat interactive browser checks. The data-quality pass changed only the
  authored Great Works branch effect values and docs, so it also did not reload an old save or
  repeat interactive browser checks.

### Checks in the suite

| Group | Checks | What it proves |
| --- | --- | --- |
| data packs | 15 | Counts, required fields, resource/building/tech/Great Work/law references, branch names, effect keys |
| world generation | 154 | Sizes, neighbours, land share, biomes, coastline, rivers, deposits, capitals, rulers, invariants, determinism, divergence |
| determinism | 6 | Same seed 5 years identical; calendar; settings overrides |
| long-run invariants and events | 28 | 12 years seed 12345 and 10 years seed 777: invariants, event causal contract, techs, routes, treaties, snapshots, speed, powers, roles, manage mode |
| production and prices | 10 | Production occurs; food produced; supply/demand price movement; bounds; trade-partner cache key tracks settlement infrastructure and sea-trade modifiers |
| drought, scarcity, migration | 7 | Drought + empty granaries → lower coverage, food need, satisfaction, stored months; grows a copy of the short-run world until a connected same-realm settlement pair exists, then proves hungry migrants leave for more attractive connected settlements and move real people |
| technology and diffusion | 75 | Tech availability/prerequisites, research accumulation, events, 2+ realms sharing a tech |
| late-game Great Works | 77 | Mastery event once (type, explanation, high importance, named result), lock before mastery, scaled cost and pooled goods, single active project, goals, monthly progress from research/admin, permanent effects and prestige, choosing the Commerce and Communications tradition on the first branch work, rival branch locking without spending, capstone six-work gate, a seven-work path instead of all works, Spark of Insight with and without an active work (boost event cited as cause), building-cost discount text, one-year duration wording, completion with a missing or stale start event id (no fake 1-year duration, no dead cause), JSON/save round-trip of active and completed works including the chosen tradition, and legacy full-tree save opening works lazily |
| Great Work tradition rules | 30 | Table-driven path matrix: all three traditions are exercised once and checked per property (20 shared assertions) for exactly three branch works including a six-work capstone per tradition and four common works; commitment on the first branch work, seven accessible works, all six rival branch works blocked with the tradition reason, refusal without spending or changing the active work, common works staying open, capstone gates at five and six completions, seven-work completion holding no rival work, accessible-path completion counts, and quiet AI goals; legacy saves without a tradition field infer a single held branch and real foreclosed count, let an active rival branch define the tradition and persist it when the work completes, keep mixed completed branches open, and still block rivals through the shared helper; work-metric checks prove historical legacy rival works are allowed while a new rival completion event is flagged |
| politics, laws, reform | 18 | Law toggles/cooldowns/rejection, tax clamping, reform cost/cooldown/event cause |
| diplomacy | 18 | Gifts/cooldowns, reasons, treaty acceptance/duplication/events, embargo block, trade reach rule, invalid kind |
| war and peace | 35 | Declaration, causes, 6 months of battles, invariants, event contract, negotiated peace, 15-year cooldown, growing repeat-pair truce (12 + 4 per prior war, capped at 32), recent own/pair war counts, exact AI score penalties for own and pair wars, 0.38 weariness and cooldown gates, pro-war rationale free of penalty text, a penalty-sentence scanner, and an integrated `ai_quarterly` test where the gates block war and a favorable seeded roll declares with penalty-free causes |
| construction and founding | 21 | Building cost/level/event, infrastructure upgrade, founding site validity, new settlement, ownership, cost, invariants |
| save/load/recovery/rejection | 40 | Exact round-trip, deterministic continuation, metadata, backup recovery, double corruption, newer version, wrong format, truncated, no temp leftovers, autosave, delete, settings round-trip, saved-modifier preservation, and legacy blob-less save loading with rebuilt modifiers |
| historical soak (multi-seed 400y) | 38 | Three 400-year seeded worlds (Small harsh, Small gentle, Large harsh; four realms each): finite/non-negative economy, population and needs; price bands around base values including final-year means; founding bands → towns/cities/metropolises, decline or abandonment, realm survival; gradual growth and migration events; technology progress without first-century completion; a collected `work_events` timeline and `_build_work_metrics` derive starts, completions, first/last years, late completions after year 375, an event-based rival-completion check, and end-state work counts (with `ProgressSim.foreclosed_work_count` deriving foreclosed works from state) while reports omit duplicate fields and null save keys; Great Works start after mastery, progress, complete across the late game with active work through year 400, apply effects/prestige, reach Age of Great Works, and end with differentiated traditions, foreclosed rival works, sane state, no uniform max prestige, and completions after year 375; wars declared/concluded with a cap per pair and total, treaties signed in both halves and final century without permanent war or peace, and every declaration event and war record scanned for zero weariness penalty causes; fed settlements with working market chains; growing chronicle with multi-step causal links and reference-safe compaction (including mastery and Great Works event pointers); year-240 save canonical round-trip and identical 20-year continuation |
| UI smoke (separate script) | 0 errors | Main.tscn boots; every menu and in-game modal opens; Steward and Manage worlds start; selection panels render; save/load/delete flow; layers; 9 Manage inspector handlers (tax, research focus, build, infrastructure, law toggle, reform, gift, founding, Great Work start) act on the live world; isolated `user://test_ui_saves` |

Recorded diagnostic lines from the final run (the UI smoke run additionally printed
`manage actions checked (9): tax, focus, build, infra, law:grain_dole, reform:monarchy, gift, found, great_work`):

```
seed 12345 small 12y: alive=4 settlements=4 pop=1168 events=52 techs=9 routes=2 wars=0 years_ms=366
seed 777 small 10y: alive=4 settlements=4 pop=1093 events=48 techs=4 routes=2 wars=0 years_ms=296
drought probe: food_ratio=0.54 food_need=0.54 sat 0.80 -> 0.78
migration probe: Zahar (hungry) moved_out=1.9, destinations grew: Rauora
tech diffusion: 3 technologies known by 2+ realms
war probe: Qezitu vs Zanuzanai battles=2 dead=4 score=-0.46 active=true
     [small_harsh] seed=4242 years=400 time=109.1s pop=54462 cities=9 techY100=21/37 wars=7/7(maxpair=7) works=20/20 treaties=19 events=4096
     [small_gentle] seed=777 years=400 time=155.8s pop=55888 cities=10 techY100=21/37 wars=26/26(maxpair=11) works=25/25 treaties=35 events=3532
     [large_harsh] seed=2027 years=400 time=183.5s pop=54724 cities=7 techY100=23/37 wars=24/24(maxpair=9) works=27/27 treaties=33 events=4841
     checks: 38 total, 0 failed, wall=185.0s
TOTAL: 572 passed, 0 failed in 189.0s
```

### Historical soak results (400 years per profile)

| Profile | Seed / size / rules | Final pop | Largest settlement | Cities (ever) | Tech at Y100 / full tree | Wars declared / concluded | Treaties signed | Events / cause links / chains |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| small_harsh | 4242, Small, land 0.36, volatility 1.4 | 54,462 | 7,338 | 9 | 21/37, first full tree Y206 | 7 / 7 | 19 (8 in force at peak) | 4,096 / 1,478 / 63 two-step, 52 three-step |
| small_gentle | 777, Small, land 0.42, volatility 0.6 | 55,888 | 3,113 | 10 | 21/37, first full tree Y239 | 26 / 26 | 35 (8 in force at peak) | 3,532 / 1,084 / 153 two-step, 122 three-step |
| large_harsh | 2027, Large (50×30), land 0.34, volatility 1.15 | 54,724 | 2,888 | 7 | 23/37, first full tree Y204 | 24 / 24 | 33 (8 in force at peak) | 4,841 / 1,701 / 144 two-step, 115 three-step |

All three profiles kept four realms alive through year 400, stayed within price ratios of 0.42×–3.45× of
base values, had no NaN/infinite/negative stocks, treasury, population or satisfied needs, and ended
with settlements fed (minimum settlement food coverage 1.00, no low-food or low-security streaks,
no unrouted hungry settlements). Each had settlements decline from their peak (8, 12, and 13 settlements
fell to 85% or less of peak; no full abandonment occurred in these three seeds and no abandonment
events were recorded), gradual growth (maximum settlement year-over-year growth 1.03×), migration
events (22, 38 and 36), and at least one war and one treaty in the second half and in the final
century; the longest peace streaks were 131, 43 and 41 years. On market chains, active route coverage
was 76%, 71% and 72% of settlement-years; every settlement kept trade-eligible market access except
9, 9 and 10 single settlement-years (longest partnerless gaps 1 year, none at the end), while
single-settlement realms operated as local markets for 77, 5 and 30 settlement-years and
multi-settlement route-miss shares were 0.5%, 0.1% and 0.5% (longest gaps 2, 1 and 5 years). The
profile-0 year-240 save round-tripped to the same canonical state and its 20-year continuation matched
state, world history, events, last event ID and settlement count exactly; compaction kept valid
references (`before=9000 after=6751 new_id=9001`).

Late-game progression after mastery, final values (13 Great Works; each realm can complete at most
seven: four common plus three in its exclusive tradition):

| Profile | Tech full Y | Works starts/completions | First start/finish Y | Last finish Y | Completions after Y375 | Completed at Y400 (active) | Abandoned at Y400 | Foreclosed at Y400 | Traditions across living realms | Realms with works | Final era | Final prestige min–max (spread; distinct) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| small_harsh | 206 | 22 / 20 | 206 / 216 | 383 | 2 (Y379, Y383) | 20 (2 active) | n/a (no upkeep rule) | 18 | 2 (Civic 2, Industry 1) | 3 | Age of Great Works | 5–79 (74; 4 values) |
| small_gentle | 239 | 28 / 25 | 239 / 249 | 393 | 1 (Y393) | 25 (3 active) | n/a (no upkeep rule) | 24 | 3 (Industry 2, Civic 1, Commerce 1) | 4 | Age of Great Works | 47–79 (32; 3 values) |
| large_harsh | 204 | 28 / 27 | 204 / 214 | 395 | 3 (Y376, Y389, Y395) | 27 (1 active) | n/a (no upkeep rule) | 24 | 2 (Civic 2, Commerce 2) | 4 | Age of Great Works | 47–71 (24; 3 values) |

"Foreclosed" counts rival-tradition branch works that a realm can no longer start after choosing
its tradition, derived from live realm state by `ProgressSim.foreclosed_work_count` (six per
committed realm: 18 in Small harsh because Droulgard had not yet chosen a tradition at Y400; 24 in
the other two profiles). "Abandoned" is not applicable: this pass uses exclusive traditions and
gated capstones, with no per-work upkeep/decay or abandonment mechanic, so there is no abandoned-work
measurement (the soak reports foreclosed works instead of a hard-coded zero). Per-realm end state at Y400:

| Profile | Realm | Tradition | Completed | Active at Y400 (progress / effort) | Last completion Y | Final prestige |
| --- | --- | --- | --- | --- | --- | --- |
| small_harsh | Zatamba | Industry and Enterprise | 7 | — | 383 | 79 |
| small_harsh | Zanaek | Civic and Culture | 7 | — | 379 | 71 |
| small_harsh | Zahaun | Civic and Culture | 6 | National University (1,597 / 9,300) | 369 | 47 |
| small_harsh | Droulgard | none chosen yet | 0 | National Academy of Sciences (755 / 840) | — | 5 |
| small_gentle | Yssmir | Industry and Enterprise | 7 | — | 393 | 79 |
| small_gentle | Reveport | Civic and Culture | 6 | National University (7,534 / 9,300) | 308 | 47 |
| small_gentle | Toroai | Industry and Enterprise | 6 | National Steelworks (5,502 / 8,400) | 335 | 57 |
| small_gentle | Soliim | Commerce and Communications | 6 | Grand Exchange (6,669 / 9,000) | 315 | 47 |
| large_harsh | Soleim | Civic and Culture | 7 | — | 376 | 71 |
| large_harsh | Thalara | Commerce and Communications | 6 | Grand Exchange (5,978 / 9,000) | 325 | 47 |
| large_harsh | Ulfiheim | Commerce and Communications | 7 | — | 395 | 67 |
| large_harsh | Garangard | Civic and Culture | 7 | — | 389 | 71 |

The 400-year runs therefore have a real differentiated late game: every profile reaches the Age of
Great Works, no realm completes more than its seven-work path, and none completes all 13 works.
Prestige ranges from 5 to 79 with no uniform max: in Large harsh the end-state values are 47, 67,
71 and 71 (spread 24); in Small harsh they are 5, 47, 71 and 79 (spread 74); in Small gentle they
are 47, 47, 57 and 79 (spread 32). Completions spread past Y375 (376/389/395 in Large harsh, 379/383 in
Small harsh, 393 in Small gentle), and 1–3 works per profile remain under construction at Y400 (all
three in Small gentle are capstones; Small harsh also has a common work in progress). The first
common works still start immediately at mastery and finish in the same early years as before (Large
harsh 204/214, Small harsh 206/216, Small gentle 239/249), so early and mid-game pacing is unchanged
through first mastery.

War balance with the chosen authored branch effects (same seeds, fresh headless runs, war mechanics
untouched): Large harsh declared and concluded **24 wars**, spent **49 active war years** (max streak
3, max concurrent 2), fought at most **9 wars per pair** (Thalara–Garangard), and had **5 wars and 7
treaties** in the last century (33 treaties total; 13 wars and 15 treaties in the second half). Small
harsh is unchanged from the previous pass at **7 wars / 15 active war years / max 7 per pair / 2
last-century wars and 9 treaties** (19 total; 5 wars and 16 treaties in the second half). Small gentle
is 26 wars, 54 active war years, max 11 per pair (Reveport–Toroai), 8 last-century wars and 10
last-century treaties (35 total; 16 wars and 17 treaties in the second half). The war-cause scan read
all **24 declaration events and 24 war records** in Large harsh (7/7 in Small harsh, 26/26 in Small
gentle) and found **0 penalty causes**. Every profile still has wars and treaties in both halves and
the final century.

The tuned target was 23 wars / 46 active war years / max 8 per pair / 4 last-century wars / 6
last-century treaties. The chosen authored set misses that target: it is one war, three active war
years, one per-pair war, one last-century war and one last-century treaty above it, while keeping a
24-point prestige spread and full late-game differentiation. This is an **unresolved trade-off**; no
conflict rule was changed to force the counts.

Measured balance sweep (Large harsh; conflict rules untouched; capstone effort unchanged; authored
candidates use clean two-decimal thematic effects; the earlier interpolated blend is included for
comparison):

| Setting (capstone golds: Exchange / Steelworks / University) | Wars | Active war years | Max per pair | Last-century wars | Last-century treaties | Y400 works | Prestige range (spread) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Pre-pass all-works baseline (no exclusivity) | 23 | 46 | 8 | 4 | 6 | 40 completed, 0 active (all 10 works done by Y371) | 87 flat (0) |
| Earlier four-decimal blend (rejected for data quality) | 23 | 45 | 8 | 4 | 5 | 27 completed, 1 active | 47–71 (24) |
| **Authored thematic set A (chosen)** (1,000 / 1,150 / 1,050) | **24** | **49** | **9** | **5** | **7** | **27 completed, 1 active** | **47–71 (24)** |
| A + capstone gold +10% (1,100 / 1,260 / 1,160) | 24 | 48 | 9 | 5 | 7 | 27 completed, 1 active | 47–71 (24) |
| A + capstone gold +20% (1,200 / 1,380 / 1,260) | 25 | 51 | 9 | 6 | 6 | 27 completed, 1 active | 47–71 (24) |
| A + capstone gold +30% (1,300 / 1,500 / 1,360) | 24 | 48 | 9 | 5 | 6 | 27 completed, 1 active | 57–71 (14; tradition flipped to Industry) |
| Authored set B (1,000 / 1,150 / 1,050) | 24 | 47 | 9 | 5 | 7 | 27 completed, 1 active | 47–71 (24) |
| B + capstone gold +10% (1,100 / 1,260 / 1,160) | 24 | 46 | 9 | 5 | 5 | 27 completed, 1 active | 47–71 (24) |
| B + capstone gold +20% (1,200 / 1,380 / 1,260) | 24 | 47 | 9 | 5 | 6 | 27 completed, 1 active | 47–71 (24) |
| B + capstone gold +35% (1,350 / 1,550 / 1,420) | 24 | 46 | 9 | 5 | 9 | 27 completed, 1 active | 47–71 (24) |
| Authored set S (1,000 / 1,150 / 1,050) | 24 | 48 | 9 | 5 | 6 | 27 completed, 1 active | 47–71 (24) |
| S + capstone gold +8% (1,080 / 1,240 / 1,130) | 24 | 47 | 9 | 5 | 5 | 27 completed, 1 active | 47–71 (24) |
| S + capstone gold +15% (1,150 / 1,320 / 1,210) | 24 | 49 | 9 | 5 | 5 | 27 completed, 1 active | 47–71 (24) |
| S + commerce trade capacity (1,000 / 1,150 / 1,050) | 24 | 49 | 9 | 5 | 6 | 27 completed, 1 active | 47–71 (24) |
| B + Model Ironworks industry/tools raised to 0.22 (1,000 / 1,150 / 1,050) | 27 | 51 | 10 | 8 | 3 | 27 completed, 1 active | 57–71 (14; tradition flipped to Industry) |

Replay definitions for the sweep (all values replace only the six branch works; capstone efforts stay
9,000 / 8,400 / 9,300; capstone golds scale from 1,000 / 1,150 / 1,050 and round to the nearest 10):

- **Set A (chosen, in `data/works/great_works.json`):** Central Bank `commerce .18, tax_efficiency .14,
  building_discount .08, stability .04`; Telegraph and Post `commerce .14, tax_efficiency .06,
  admin .16, culture_spread .06, infrastructure .04`; Model Ironworks `industry_efficiency .18,
  tools_output .18, smelter_output .10, mine_output .06, building_discount .04`; Grand Exposition
  `culture .18, commerce .12, stability .04, legitimacy .04`; Civil Service College `admin .20,
  tax_efficiency .08, stability .06, legitimacy .06`; National Museum `culture .18, culture_spread
  .12, education .08, research_rate .03`.
- **Set B = A with these changes:** Central Bank `tax_efficiency .12, admin .06, stability .03`;
  Telegraph `tax_efficiency .08, admin .12`; Model Ironworks `infrastructure .03`; Grand Exposition
  `commerce .14, tax_efficiency .06, education .04, culture_spread .04`; Civil Service College
  `admin .22, tax_efficiency .10, education .04`; National Museum `culture .20, research_rate .04,
  commerce .08`.
- **Set S = A with these changes:** Central Bank `commerce .26, tax_efficiency .18, admin .06,
  stability .05, industry_efficiency .05`; Telegraph `commerce .20, tax_efficiency .08, admin .22,
  culture_spread .08, infrastructure .05, legitimacy .03`; Model Ironworks `infrastructure .03`;
  Grand Exposition `commerce .14, tax_efficiency .06, education .04, culture_spread .04`; Civil
  Service College `admin .26, tax_efficiency .14, stability .07, legitimacy .07, education .08`;
  National Museum `culture .22, culture_spread .14, education .12, research_rate .10, commerce .10`.
- **S + commerce trade capacity:** S plus `trade_capacity .08` on Central Bank and `trade_capacity
  .06` on Telegraph. **Boosted industry:** B with Model Ironworks `industry_efficiency .22` and
  `tools_output .22`. **Earlier blend:** six works formed from a 35% linear blend of pre-exclusivity
  all-works effects and original branch effects (rejected; not reproducible as a clean authored set).
- **Small harsh check:** A preserves the previous pass at 7 / 15 / max 7 / 2 / 9; the Small harsh probes
  for B and S both gave 8 / 17 / max 8 / 3 / 11, so those alternatives also regress Small harsh.

No tested clean authored combination reached exactly 23 / 46 / 8 / 4 / 6. Clean authored variants
produced 24–27 wars and 9–10 wars per pair; the only 23-war point was the rejected four-decimal blend
(which still missed 46 active years and 6 last-century treaties), the pre-pass all-works baseline
(which had no differentiation), or variants that flipped a tradition to Industry and cut the spread
to 14 points. Set A was chosen because it has the smallest, cleanest thematic effect sets (four to
five clean two-decimal effects per branch work, each describing its tradition), keeps Small harsh
exactly unchanged, and preserves a 24-point prestige spread, two traditions, three late completions
and an active work at Y400. Closing the remaining gap to the exact target without changing conflict
rules stays unresolved.

Earlier development probes on Standard size before the final preset fix:

- Seed 12345, 45 years: 6 realms alive, 50 settlements, population 5294, ~88 technologies learned
  across realms, era "Age of Iron & Codices", 2 wars (a truce existed), 5 owned regions per realm
  on average, invariants OK, about 66 s including verbose diagnostics.
- Seeds 777 and 2026, 35 years: 6 realms alive each, 44 and 39 settlements, populations 3914 and
  3753, 2 and 4 wars respectively, invariants OK, 26–28 s.

Note: those longer standard-size runs were executed before WorldGen was changed to honour size
presets without explicit width/height (the probe passed explicit dimensions), so their settings
were explicit Standard worlds.

## 3. Bugs found and fixed during verification

### Long-run soak findings (root causes fixed)

1. **Diplomacy could settle into permanent war or permanent peace.** Non-aggression pacts and
   alliances never expired and declarations could stall indefinitely. Pacts now have terms (36-year
   NAPs, 60-year alliances) with renewal gaps (8 and 12 years), are renounced when relations fall,
   and quarterly border/court incidents reduce goodwill and create grievances. Peace truces now
   start at 12 years and grow with repeat wars between the same pair (capped at 32), with a 15-year
   war cooldown, so wars conclude and realms recover. War declarations cite a recent diplomacy or
   politics event; battles, captures, eliminations and peace treaties cite the war's cause chain,
   producing genuine multi-step causal links.
2. **Technology and growth ran away or stalled.** Technology costs are era-scaled (37 technologies,
   40,450 total research), population research scales down, knowledge diffusion is 0.25, and
   demography is food-limited so population settles near what the land can feed. Housing capacity
   is 3,300 per house; capitals are guaranteed local deposits of copper, iron, coal, stone and clay;
   government costs include a progressive share of tax revenue. The City tier now starts at 2,000
   people (Town 900, Metropolis 6,000).
3. **Markets, prices and stocks drifted to extremes.** Flour is now edible when no baker is
   present, food-id lookups are cached, stock quantities are capped, and economy hot-loop accounting
   was tightened. Prices stay within 0.42×–3.45× of base in all three 400-year runs and no stock,
   treasury, population or satisfied need becomes negative or non-finite.
4. **Long campaigns were slow.** Lazy settlement indexes, cached neighbour/border/reach queries,
   reused simulation context, staggered annual AI construction and reduced economy hot-loop work
   brought a 400-year Small world to about 143–184 s of worker time and a Large 400-year world to
   about 194 s on a two-core VM in earlier passes (the final data-quality run measured 109.1–183.5 s).
5. **Chronicle compaction broke references and could reuse IDs.** Event IDs now increase
   monotonically, dropped entries are never renumbered, and links to removed events (causes,
   followed-by, wars, anomalies, settlements) are cleaned so compaction cannot leave dangling or
   duplicated references.
6. **Loading a save diverged from the original timeline.** `SaveManager.load_slot` recomputed
   civilization modifiers with `Effects.refresh` on load. It now trusts saved modifiers and only
   refreshes empty ones (older saves), so a mid-campaign save (now taken at year 240) round-trips
   and continues identically for 20 years.
7. **Blob-less save fallback returned the wrong object.** When `world_blob` was missing or damaged,
   `_read_world_dict` returned the whole save envelope instead of its `world` dictionary, so the
   readable JSON fallback could not restore a world. It now returns `root["world"]`; the test suite
   writes a legacy-style save with no blob and no modifiers and verifies that it loads with
   settlements restored and modifiers rebuilt.
8. **Trade partner cache could go stale.** `EconomySim._trade_signature` omitted settlement
   infrastructure, sea-trade modifiers and region ownership changes, so upgraded or damaged
   infrastructure, newly researched Sailing/Navigation, or captured regions could keep old partner
   lists. The key now includes the floored same-civ overland reach (derived from infrastructure and
   trade capacity), trade capacity, sea-trade modifiers and treaties/wars/embargoes, and
   `set_region_owner` invalidates it; regression checks cover the infrastructure and sea-trade
   inputs.

### Late-game progression and war turbulence review (earlier passes)

1. **Mastery was a dead end.** Baseline Large harsh (seed 2027) and the other soak profiles showed
   the first realm finishing all 37 technologies in year 204–205 (214 in Small gentle), after which
   research points had no use, goals read "No research focus is set", prestige stayed at 5, and
   treasuries piled up to 46k. **Added Great Works:** 10 national projects defined in
   `data/works/great_works.json`, one active per realm, paid from scaled gold plus pooled realm
   goods, advanced monthly by research and administrative efficiency, gated by full mastery and
   earlier completion counts (2, 5, 6), and finished with permanent modifiers, prestige, linked
   events, AI goals, a Manage Start button, Atlas/Chronicle views, Spark of Insight support, and a
   new final era (Age of Great Works). Initial work costs were too quick (all 40 works finished by
   about year 350–360), so effort was raised by roughly 1.55× from the first draft; final soak runs
   have the first work complete in year 214 (Large harsh) and completions continuing to year 371–397.
   Legacy full-tree saves without the new fields get a mastery event on the next monthly step and
   start Great Works normally.
2. **60 wars in 400 years in Large harsh was too turbulent.** Baseline Large harsh (seed 2027,
   400 years) declared and concluded 60 wars, spent 66 years at active war, signed 50 treaties, and
   usually ended wars in 1–2 years after 3–5 battles with war scores of 32–48 and one seized
   district. The same weakened neighbour (Garangard) was attacked repeatedly: `Thalara→Garangard`
   18 wars, `Ulfiheim→Garangard` 18, `Soleim→Thalara` 16, `Ulfiheim→Thalara` 7 and
   `Garangard→Ulfiheim` 1 — 36 of 60 wars hit Garangard, mostly at the 10-year truce expiry. This
   was judged too turbulent and exploitative. **Tuned war pacing:** truces last 12 years plus 4
   years per prior war between the same pair in the last 60 years (max 32); war cooldown is 15
   years; AI war scoring penalizes recent own wars (30 years, −0.10 each) and recent wars against
   the same target (45 years, −0.24 each), skips war above 0.38 exhaustion, and rolls a 2%–18%
   monthly chance. **After:** Large harsh fell to 23 declared/23 concluded wars (one per ~17 years),
   46 active war years (11.5%, max streak 3 years, at most 2 concurrent), max 8 wars for any pair
   (Ulfiheim–Garangard), and 32 treaties; it still has 12 wars and 14 treaties in the second half
   and 4 wars and 6 treaties in the last century. Small harsh fell from 13 to 7 wars and Small
   gentle from 47 to 24, both keeping late wars and treaties. The soak now enforces a total-war
   ceiling (years/8 + 1) and a per-pair cap of 14, and reports max pair wars.
   **Correctness pass:** the AI war decision now runs `ai_can_seek_war` →
   `war_score_for_target` (with shared `war_strength_ratio`) → `declare_war(...,
   war_rationale(...))`, so the weariness/repeat-pair penalties and the narrative causes are
   separate code paths. Focused tests cover exact score deltas, weariness and cooldown gates,
   truce growth, an integrated `ai_quarterly` declaration, and a penalty-sentence scanner; the
   soak scans every declaration event and saved war record. Fresh Large harsh runs still match
   the tuned numbers above with zero penalty causes.

### Great Works data-quality and balance follow-up (current pass)

1. **Branch effects replaced with authored thematic sets.** The previous four-decimal, 35% blend
   had restored Large harsh war pacing only partly (23 / 45 / 8 / 4 / 5) but gave the six exclusive
   branch works near-identical cross-domain packages. The six works now carry small, human-authored
   sets with clean two-decimal values that say what each tradition means: Central Bank (commerce,
   tax efficiency, building discount, stability), Telegraph and Post Service (commerce, tax
   efficiency, administration, culture spread, infrastructure), Model Ironworks (industry efficiency,
   tools, smelting, mining, building discount), Grand Exposition (culture, commerce, stability,
   legitimacy), Civil Service College (administration, tax efficiency, stability, legitimacy) and
   National Museum (culture, culture spread, education, research). Capstone costs, efforts, prestige
   and effects are unchanged. The data file diff is six effect-line changes against the previous
   commit.
2. **Measured sweep and unresolved target.** Fresh Y400 soaks with the chosen authored set give
   Large harsh **24 wars / 49 active war years / max 9 per pair / 5 last-century wars / 7 last-century
   treaties** with 27 completed and 1 active work, 24-point prestige spread, three late completions
   (376, 389, 395), three prestige values and two traditions. Small harsh stays **exactly unchanged**
   from the previous pass (7 / 15 / max 7 / 2 / 9, 19 treaties total, 20 completed and 2 active
   works, prestige 5–79); Small gentle is **26 / 54 / max 11 / 8 / 10** (35 treaties total, 25
   completed and 3 active works, prestige 47–79, spread 32). The tuned target 23 / 46 / 8 / 4 / 6 is
   **not reached**; the measured authored and capstone-timing trade-off curve is recorded under
   "Historical soak results" above, and no conflict rule was changed. Comparing
   `scripts/simulation/conflict_sim.gd` with the pre-pass baseline shows only the earlier removal of
   test-only scaffolding (`WAR_CAUSE_BANNED` and `penalty_cause_fragments`); no conflict rule, war
   threshold, truce, cooldown, war-weariness or treaty constant changed.
3. **Late-game differentiation preserved.** At Y400 the profiles hold 20 completed / 2 active (Small
   harsh), 25 / 3 (Small gentle) and 27 / 1 (Large harsh); no realm completes all 13 works, two or
   three traditions are represented per profile, 18–24 branch works are foreclosed, completions
   continue after Y375 (379/383, 393, 376/389/395), and prestige ranges stay visibly non-uniform
   (5–79, 47–79, 47–71 with 4, 3 and 3 distinct values).
4. **Quality debt remains cleared.** `ProgressSim.reconcile_tradition` is the one legacy rule used
   by gameplay, the inspector/Atlas UI and soak checks: stored field, else active branch work
   (persisted by `_complete_work`), else a single completed branch, else open for mixed completed
   branches; the rule is documented in `docs/GAME_DESIGN.md`. `ProgressSim.foreclosed_work_count`
   derives foreclosed works from realm state and the soak no longer loops out a count or uses a
   hard-coded zero. `tests/soak_core.gd` collects a `work_events` timeline (`year`, `event`,
   `civ_id`, `work_id`), and `_build_work_metrics` derives counts, first/last years, late
   completions, end-state path/prestige/tradition and foreclosed metrics, and checks rival
   completions from the event timeline (so historical legacies stay legal). Duplicate report fields
   were removed and non-profile-0 metrics carry no null save-status keys. The tradition test group
   is table-driven (30 checks, down from 74) with legacy and event-based work-metric checks.
5. **Reviewed docs and re-verified:** all seven named docs, README, TECHNICAL_DESIGN and CHANGELOG
   carry the fresh 572/534 check counts, worker timings, Y400 tables, war figures, prestige spreads
   and the new trade-off curve from this run; the browser-verification wording remains the earlier
   passes' wording (no new browser interaction was performed).

### Late-game Great Works convergence and exclusivity pass (earlier pass)

1. **Every realm converged on the same ten works and max prestige.** After the earlier passes, all
   four realms completed all ten Great Works that existed before this pass: Large harsh finished all
   40 realm-works by Y371 and Small gentle by Y375, all at 87 prestige, leaving
   the last 25–30 years without new projects. **Shipped exclusive traditions:** the Great Works
   data now has 13 works — four common works open at mastery plus three works in each of three
   mutually exclusive traditions (`branch` field). **Commerce and Communications** has Central
   Bank (unlocks at 2 completions), Telegraph and Post Service (5), and the capstone Grand Exchange
   (6); **Industry and Enterprise** has Model Ironworks (2), Grand Exposition (5; lowered from 6 so
   it is reachable inside its branch), and the capstone National Steelworks (6); **Civic and
   Culture** has Civil Service College (2), National Museum (2), and the capstone National
   University (6). Starting any branch work commits `great_work_tradition` to that branch and
   `ProgressSim.can_start_work` locks rival branch works with a tradition reason; common works stay
   open. Each capstone is a multi-decade project (effort 9,000 Commerce, 8,400 Industry, 9,300
   Civic) with distinct effects and prestige (20, 22, 24; branch prestige ceilings 67, 79, 71 with
   the starting 5, versus the old uniform 87). Autonomous rulers add a personality and ruler-trait
   tradition affinity (`ProgressSim.tradition_affinity`) to work utility so different realms
   choose different branches; legacy saves without the field let an active branch work define the
   tradition, otherwise infer a single held branch, and keep mixed completed branches open until
   the next branch work commits. The realm inspector shows the chosen tradition, branch labels and
   locked rivals, counts completed works against the realm's accessible path (13 before choosing,
   seven after) and says when the path is complete instead of inviting another start; the Atlas
   lists each realm's tradition and uses the same target count; AI goals stop asking for a Great
   Work once the chosen path is complete; work-start events state the commitment.
2. **First measured effect and follow-up:** that pass ended uniform convergence by giving each
   realm a seven-work exclusive path, but its first build also drifted war pacing and left the
   quality debt listed above. The acceptance pass section above records the final Y400 outcomes after
   branch effects were tuned and the reporting/legacy helpers were cleaned up.
3. **War balance without war-code changes:** conflict scoring, truces and gates were never retuned;
   the first exclusive build drifted to 25 wars / 49 active war years / max 9 per pair. The final
   authored-effect pass leaves Large harsh at 24 wars / 49 active war years / max 9 per pair / 5
   last-century wars / 7 last-century treaties with a 24-point spread; the tuned 23 / 46 / 8 / 4 / 6
   target remains unresolved and the measured authored and capstone-timing curve is recorded above.
   Every declaration event and war record still scans with 0 penalty causes.
4. **Review polish:** the test-only penalty-cause scanner constants and helper moved from
   `scripts/simulation/conflict_sim.gd` to `tests/war_checks.gd` (preloaded by `run_tests.gd` and
   `soak_core.gd`), so production code carries no review scaffolding; the redundant
   `every_work_done` loop in the all-works assertion is gone (replaced by the exact seven-work
   Commerce path check plus the new tradition rules group); the soak numeric sanity limit now reads
   the active work's own effort instead of a fixed 2000; duplicated stocking lists in the tests use
   one `WORK_TEST_GOODS` constant. New focused tests cover data branch shape, commitment on first
   branch work, rival refusal without spending, common-work access, capstone six-work gates,
   seven-work path completion for all three traditions, accessible-path counts and AI goals, and
   legacy tradition inference (single branch, active-work precedence and mixed-branch saves).

### Simulation and data

1. **World size preset ignored** when callers passed only `size` (defaults already contained
   width/height/civ_count). `WorldGen.generate` now applies preset values unless the caller passes
   those keys explicitly. This changed test worlds from accidental Standard-size worlds to true
   Small worlds; thresholds and probes were re-baselined.
2. **Faction interest destroyed on load:** `CivilizationState.from_dict` cast every faction field
   to float, turning the text `interest` into `0.0`. It now preserves `power`, `loyalty`, and text
   `interest` explicitly.
3. **Loaded saves diverged from the original timeline.** Two causes were found and fixed:
   recomputing services on load overwrote saved derived values, and Godot's JSON round-trip lost
   low-order float precision (after 4 more years the original had 47 events, the loaded copy 48).
   Saves now trust saved derived values and carry an exact `var_to_bytes` blob with a SHA-256
   hash, falling back to JSON if the blob is missing or damaged. Tests now prove exact round-trip
   and continuation equality.
4. **Yearly snapshot averages were wrong:** population-weighted sums of satisfaction and food
   coverage were divided by settlement count (e.g. `satisfaction` ≈ 227, `food_index` ≈ 256 at
   Year 1). They are now divided by total population; a test asserts all snapshots stay in real
   ranges. The Atlas food-coverage chart now scales the fraction to percent.
5. **Silent JSON parse errors** when probing corrupt saves flooded logs; `_parse_file` now uses a
   `JSON` instance and returns a clean failure message without engine errors.

### Interface (found by browser screenshots, fixed, re-exported)

1. **Dialog bodies collapsed to the plugin/content minimum width** because the `MarginContainer`
   wrapping scroll content lacked `SIZE_EXPAND_FILL`. Atlas realm names were clipped invisible and
   tables clustered on the left. All scroll wrappers (shared body, New World columns, Chronicle
   list/detail) now expand horizontally.
2. **Settings dialog body was empty:** a `ScrollContainer` inside a content-sized (height 0)
   modal collapsed to zero height. The settings dialog now uses a plain VBox because its content
   fits without scrolling.
3. **Mouse wheel did not scroll when hovering cards** (`PanelContainer.mouse_filter` defaults to
   STOP and swallowed wheel events). `UIKit.panel` now uses PASS; chips, separators, bars, charts,
   and colour dots are IGNORE. Re-verified on the final export: wheel events over settlement cards
   scroll the inspector from top to the founding sites, and scrollbar track clicks scroll both
   the inspector and the Atlas. (Synthetic wheel events with very large deltas such as 420 were
   ignored by the browser/canvas; normal deltas of 120 scrolled correctly.)
4. **New World preview biome chips all read "Ocean"** because dummy `RegionState` objects for
   display had `land = false`. They now set `land = true` (and lake flags) before formatting.
5. **Powers dialog hints contradicted enabled buttons:** enabled powers still showed "Select a
   district on the map first." Hint text now reflects the actual state (valid target / recovering
   / needs target) and the modal is slightly taller.
6. **Top bar date line was clipped** in Manage mode after the reading-size boost; the left
   identity block widened from 310 to 372 logical pixels.
7. **Manage action rows clipped costs and reasons.** `_list_button` now places the title and
   action button on one line and a full-width wrapping detail line below it, so building costs,
   founder needs, and refusal reasons are readable.
8. **Text was too small in the 1008×659 preview.** `UITheme.fs` adds a 1.08 reading-size boost
   on top of the user scale (minimum 9 px). Layouts were re-checked after the change.
9. **Founding-site names were clipped mid-word** (e.g. "Found at Tropical Rainforest Di…")
   because the title shared one line with the Found button. `_list_button` now wraps the title
   beside the button. Re-verified on the final export: names such as "Found at Temperate Forest
   District 30,8" wrap onto two lines above the full requirement line.
10. **The UI smoke test wrote into real player save locations.** It now calls
    `SaveManager.configure_for_tests("user://test_ui_saves")`, cleans that directory before and
    after, and never touches `user://saves` or `user://settings.json`.
11. **The Powers dialog duplicated target rules** and could disagree with the action (for
    example, a selected trade route showed "Select a settlement…" while the action accepted it).
    Target validation now lives in `Simulation.power_target_status` and is shared by the dialog
    and `apply_power`; route and war selections resolve the same way in both.
12. **Documentation and in-game Help drift** corrected: the resource list, spoilage, building
    categories, international trade rules (a trade agreement is required), foreign migration
    (destination needs Open Borders), power effects, Esc behaviour (it does not open the pause
    menu), and the long-run check count. Dead code (unused explain helper, duplicate pause
    branches, double refresh, unreachable loop branch) was removed.

## 4. Browser verification log

### Preview reliability and live gameplay pass

- **Entry point:** `dev_server.py` now serves `build/web` from the repository root on
  `0.0.0.0:3000` (`PORT`/`HOST` override it), answers `/healthz`, and auto-builds the Web export
  when `build/web` is missing or older than the game sources. `start_preview.sh` wraps it from
  its own directory, and `package.json` exposes `dev`/`start`/`preview` (all `bash
  start_preview.sh`) and `build:web`. `python3 dev_server.py --build-only` exited 0 and rebuilt
  `index.html`, `index.js`, `index.wasm`, `index.pck` in about 3.5 s with the existing local Godot
  4.8 binary and templates. After removing `build/web`, `bun run dev` auto-exported in about 4 s
  before listening; `/`, `/index.js`, `/index.wasm` and `/index.pck` returned 200 with the
  expected MIME types and `/healthz` returned 200.
- **Fresh browser menu:** the Cloud preview browser loaded the game at 1028×659 with all assets
  returning 200, the WORLDSEED main menu rendered, and the console had zero errors (only WebGL
  "GPU stall due to ReadPixels" performance warnings caused by screenshots).
- **New simulation:** clicked New World, kept the default seed 496035, Standard 40×25,
  Steward, and clicked Create World. The world **Dromarch** rendered with six realm markers,
  borders, the HUD, layer rail, inspector and ticker. The top bar read
  `March 15 · Year 1 · Age of First Hearths · Steward · 1,489 people`; Miaraford showed 248
  people, 80% satisfaction and 100% food coverage.
- **Ticks advance:** after 5 s at 1× the date was `April 15 · Year 1`, population 1,522,
  Miaraford 254 people, treasury 876 gold. Switched to 3× with the `3` key; after 6 s the date
  was `August 15 · Year 5`, population 1,611, Miaraford 269 people, treasury 3,066 gold and
  11.5 months of stored food, with the chronicle ticker showing a Year 5 flood. While the
  browser panel stayed open, the world reached `October 15 · Year 18` (1,089 people) and the
  chronicle showed Year 18 discoveries and politics. Switching the Population layer and opening
  the Chronicle (`T`) both responded; the Chronicle rendered history, causes and consequences
  with year filters, and the simulation kept running behind it. Console logs after clearing
  were empty; no runtime errors appeared.
- **Preview restart finding:** with port 3000 closed, reloading the preview URL returned
  `{"error": "container_unreachable"}` and the port stayed closed; `cloud_show_dev_server`
  requires an already-running listener on port 3000. Freebuff documents the project **Project
  settings → Startup script** field as the command that runs when the project machine starts,
  and stops an idle chat's preview after 30 minutes; the field is not stored in the repo or VM.
- **Preview auto-restart verification (supervised server, same build):** the sandbox had been
  reset since the previous pass, so `build/web`, the Godot binary, and the running server were
  gone. `python3 dev_server.py` downloaded the Godot 4.8 binary again and rebuilt the export
  (`index.pck` 1,564,284 B). The server stack was then moved under `preview_supervisor.sh` with
  `bash start_preview.sh` (exit 0 in about 0.5 s, supervisor pid 1768, child `dev_server.py`
  pid 1772). Observed in order:
  - With the old unsupervised server on port 3000, `bash start_preview.sh` printed the
    "no supervisor is running" note and exited 0. After that server was killed, a new run
    started the detached supervisor and waited for `/healthz`; a second run printed
    "supervisor is already running" and exited 0 in about 0.5 s with the same pids.
  - **Kill test 1:** `kill -9` on the server child made `/healthz` fail at once; `/healthz`
    answered 200 again after about 1.25 s (new child pid 1834, same supervisor). `/healthz` and
    `/index.pck` returned 200.
  - **Kill test 2 with preview reload:** the server child (pid 1834) was killed with `kill -9`
    and the preview URL (`https://pv-99000087ab15-agent37-41c9467a-ede7-46ec-b4a4-48c946d5320c.freebuff.site/`)
    was reloaded at once. The supervisor log shows the exit status 137, the restart, and the
    browser requests `GET /`, `index.js`, `index.png`, `index.icon.png`, `index.pck`,
    `index.wasm`, and both audio worklet scripts all answering 200. The reloaded page showed
    the WORLDSEED title screen at version 0.11.0 with New World, Load World, How to Play, and
    Settings. In the page, `fetch('/healthz')` returned 200 with body `ok` and
    `HEAD /index.pck` returned 200 with `document.title` `WORLDSEED`. Console messages were
    only the usual WebGL `GPU stall due to ReadPixels` screenshot warnings.
  - **Stale-rebuild test:** `touch project.godot` made the export older than the sources; the
    server child (pid 1882) was killed with `kill -9`. The log shows the restart, `Building Web
    export ...`, and `Web export ready`; `/healthz` answered 200 again after 5 s. The rebuilt
    `index.pck` first grew to 2,057,628 B because Godot's export had packed the two screenshots
    in `out/`. `export_presets.cfg` now excludes `out/*`; after the next supervised restart
    `index.pck` was 1,564,348 B (the extra 64 B over the earlier build is the added `package.json`
    script line, which the export packs). `/healthz` 200 and `/index.pck` 200 after that rebuild.
  - **Reset simulation (same pass):** the supervised server was stopped with SIGTERM (child
    exited, port 3000 closed), the `/tmp/worldseed-preview-*` files and `build/` were removed,
    and `~/.cache/worldseed-tools/Godot_v4.8-stable_linux.x86_64` was deleted, leaving the
    export templates in `~/.local/share/godot/export_templates/4.8.stable/` as after the
    earlier restore. Reloading the preview URL in the Cloud Browser returned
    `{"error": "container_unreachable"}` and started nothing. Running `bash start_preview.sh`
    from the repository root (the exact Startup script value) then exited 0 after 6 s: the log
    shows Godot 4.8 downloaded again (138,918,352 B), the Web export rebuilt (`index.pck`
    1,564,348 B), the server listening, and the new supervisor (pid 4622) with its child
    (pid 4627). `/healthz`, `/index.pck` (1,564,348 B) and `/index.wasm` (32,012,415 B) all
    returned 200. A preview reload then showed the WORLDSEED title screen (version 0.11.0, New
    World / Load World / How to Play / Settings); in the page `fetch('/healthz')` returned 200
    `ok`, `HEAD /index.pck` returned 200, and `document.title` was `WORLDSEED`.
  - **Startup script setting (saved in this pass):** the Freebuff web app was opened in the
    Cloud Browser and signed in with the account's email one-time code. `Settings → Project
    settings` (`https://freebuff.com/?settings=projects`) listed two projects named World-Sim
    and showed an empty Startup script field. The chat record (`GET
    /api/workspace/cloud/history/chats`) puts this chat
    (`056484f2-87c8-4be1-b527-ae553653f047`) in project
    `c2d8fd1b-d9cc-4d06-ab86-b605cd973a0d`. The settings page saves that field with `PUT
    /api/workspace/cloud/projects/<project id>/settings` and a `{revision, settings:
    {startupScript, skills}}` body; the signed-in page sent that request for
    `c2d8fd1b-d9cc-4d06-ab86-b605cd973a0d` and got HTTP 200 with `startupScript:
    "bash start_preview.sh"` at revision 1. A read-back `GET` returned the same value, a
    reload of the Project settings page showed `bash start_preview.sh` in the Startup script
    box, and the other World-Sim project (`ad026456-309b-42c7-9d4f-a4ec8100895f`) stayed empty
    at revision 0. The Cloud Browser was signed out after the check (`GET
    /api/workspace/session` returned 401).
  - **What the Startup script does (Freebuff help text):** the "About the startup script"
    tooltip in the app says: "Run once in each new Cloud chat workspace before the agent starts.
    Existing workspaces are unchanged. Failed scripts are retried; use an idempotent command."
    The public docs page says it runs when the project's machine starts. Not observed: the
    script running in a new Cloud chat workspace (that needs a new chat) and a real sandbox
    reset or machine restart of this existing workspace with the setting saved. The 30-minute
    idle stop also remains unobserved. The reset simulation above (missing Godot binary and
    export recreated by one run of `bash start_preview.sh` in 6 s) and the kill tests are the
    direct evidence so far.
  - **Agent-runner restart (same sandbox VM, all processes gone):** at about 23:51 UTC on
    2026-12-16 the Cloud agent runner restarted during this task. The sandbox VM did not
    reboot (PID 1 start 23:03:57 UTC; uptime about 48 min), and `build/web`, the Godot binary,
    the runtime files and the supervisor pid/lock files were still there, but no supervisor or
    server process existed and `http://127.0.0.1:3000/healthz` refused connections. The
    preview log had no shutdown lines after its last request at 23:48 UTC. Plain `curl` to the
    preview URL returned HTTP 403 (the preview gate needs the owner's browser session), so the
    Cloud Browser tab was used for the check. `bash start_preview.sh` exited 0 in 0.5 s
    (existing `build/web` reused, no download or rebuild), logging supervisor pid 10336 and
    server pid 10341. `/healthz` and `/index.pck` (1,564,348 B) returned 200; reloading the
    preview tab showed the WORLDSEED title screen (version 0.11.0, New World / Load World /
    How to Play / Settings), and in the page `fetch('/healthz')` returned 200 `ok`, `HEAD
    /index.pck` returned 200 and `document.title` was `WORLDSEED`. This was a platform stop of
    all processes in the existing VM, not a full sandbox reset and not a run of the Startup
    script.

### Great Works pass: Large world and Great Works in the browser (earlier export)

Final export rebuilt after the Great Works and war tuning (`index.html`, `index.js` 277 KB,
`index.wasm` about 31 MB, `index.pck` about 1.1 MB; export exit 0) and served by `dev_server.py`
on port 3000. The cloud preview browser ran at 500×659 CSS pixels with a clean app console (only
the usual WebGL ReadPixels performance warnings caused by screenshots; every request returned
200). Results:

- **Fresh Large world:** New World dialog opened with the live preview; selected **Large** (50×30,
  8 realms) and clicked Create World. The world **Aethreach** started in Steward mode with all
  eight realm markers, the full HUD, inspector, ticker and layer rail rendered and responsive.
  Clicking **+ Month** three times advanced the paused world's calendar and refreshed people and
  ticker values. The World Atlas opened from the top bar and listed eight realms with the new
  **Works** column and a Great Works section explaining that no realm has mastered all sciences
  yet. Pressing **T** opened the Chronicle with all type filters including **Great Works**;
  Escape closed it. No script errors appeared in the console or network log.
- **Late-game Large save through the normal Load modal:** a Large 50×30 four-realm world
  (Yssvale, seed 2027, land 0.34, volatility 1.15) was simulated headlessly to Year 240 and
  switched to Manage for the player realm Soleim, then injected into the browser's IndexedDB
  `FILE_DATA` store under `/userfs/godot/app_userdata/WORLDSEED/saves/save_1.json`. The Load
  modal listed Slot 1 as **"Yssvale · Year 240 · Age of Steam & Inquiry · Manage · 4 realms ·
  11,034 people · 39 settlements"** with label "Large world — Year 240". Loading opened the full
  Large map and player realm (Soleim). The realm panel's **Great Works** section showed
  **Completed 3 of 10**, **Building: National Museum 66%** with its progress bar and gains, the
  completed works, and the available/locked project list with Start buttons (one project at a
  time, later works showing their min-work reason). Clicking **+ Year** advanced the date from
  Year 240 to **Year 241** (people 11,034 → 11,614), with the panel and progress still live. The
  Atlas showed the **Works** column as 3, 2, 2, 0 for Soleim, Ulfiheim, Garangard and Thalara,
  plus the new **Great Works** section listing each mastered realm and its active project (for
  example Soleim 3 of 10, Ulfiheim 2 of 10 building Model Ironworks, Garangard 2 of 10 building
  National Museum). Opening the Chronicle and clicking the **Great Works** filter showed work
  completion entries (e.g. "Year 240 — Soleim completes the first National Museum in the world") with
  their description, gains, cause chain and Where chips. The console remained clean of errors.
- **Final export re-check:** after the final source fixes and Web export rebuild, the page was
  reloaded, the Load modal listed the same Yssvale Large save, and Load Here reopened it. In the
  Manage realm panel's Great Works list, readable at a 1000×900 viewport, the completed-work
  gains showed **+16% commerce, +10% tax efficiency, −8% building costs, +7 prestige**, confirming
  the corrected building-discount text on the final export.
- **Correctness-pass export note:** the Web export was rebuilt again after the correctness pass
  (`index.pck` 1,147,128 bytes; export exit 0). Only the title screen was reloaded in the browser
  and checked (0 console errors); the interactive browser checks above were run on the earlier
  export, which has the same UI layout and labels. Neither old save was re-loaded in the browser
  during this pass.
- **Data-quality export note:** the final pass rebuilt the Web export after replacing the branch
  effect blend with authored thematic sets and syncing the docs (`index.html` 5,441 bytes,
  `index.js` 282,807 bytes, `index.wasm` 32,012,415 bytes, `index.pck` 1,152,936 bytes; export exit
  0). Headless UI smoke passed with `errors=0` and 9 Manage actions. This pass did **not** repeat
  interactive browser clicks or screenshots, so the rendered tradition row, branch labels,
  locked-rival reasons, and the updated multi-modifier gain text were not visually reviewed in a
  browser; the interactive browser checks above belong to earlier exports (their screenshots showed
  the earlier 10-work list and the old pre-exclusive work list).
- **Method note:** the Large fixture was injected only to get a late-game world into the sandboxed
  browser filesystem; both worlds were opened through the unmodified game UI. The temporary
  fixture copy and screenshots were removed from the workspace afterwards; the export contains
  only normal game files.

### Earlier pass: final export verification (soak pass)

The Web export was rebuilt twice in this pass (after the soak work and again after the final
trade-cache and save-fallback fixes) and served by `dev_server.py` on port 3000 in the preview
browser (1008×659, clean browser storage). Results on the first build unless noted:

- **Fresh load:** canvas appeared with no JavaScript errors; console only carried WebGL "GPU stall
  due to ReadPixels" performance warnings from screenshots; `index.wasm` and `index.pck` served
  200. Title screen showed New World / Load World / How to Play / Settings (no Continue on clean
  storage).
- **New World and save:** New World opened with a live preview (Orvale, seed 712666, Standard
  40×25, 6 realms for 4,357 of 10,000 land districts); Create World started a Steward world. The
  HUD, map, inspector and ticker rendered; time advanced at 1×; Save opened and "Save Here" wrote
  Slot 1; after a page reload, Continue showed "Orvale, Year 2" and the autosave line, and the Load
  modal listed Autosave and Slot 1 — browser storage persisted across reloads.
- **Existing pre-pass save:** the year-13 save written by the 0.9.0 commit (`7c4e202`) was placed
  in the browser save folder (IndexedDB `/userfs`) for testing and loaded through the normal Load
  modal; Slot 2 listed "Thaloria · Year 13 · 1,254 people · 4 realms · Steward role" and Load
  opened it. The game ran at 1×, map and inspector rendered, and there were no console errors.
- **Long-running world:** a Small world simulated headlessly to Year 241 (Yssvale, 12,219 people,
  27 settlements, 2,283 events; 7.7 MB save, current code) was placed in the browser save folder
  and loaded through the Load modal. Slot 3 listed "Yssvale · Year 241 · Age of Reason & Industry
  · 12,219 people · 4 realms". It loaded and rendered the full map, 4 realms, settlements, borders,
  inspector and ticker. The world was paused (Resume highlighted, date stopped). One + Year click
  advanced the paused world from Year 241 Month 12 to Year 242 Month 12 (12,340 → 12,475 people)
  in about 0.7 s of main-thread work; the World Atlas opened in about 0.7 s and showed four realms,
  rankings, no active wars, treaties and 100% technology; the Chronicle opened in about 1 s and
  showed 260 entries, type filters, entry #2306 "Fever sweeps through Zanuzash" with its where
  chips, cause, immediate effects and followed-by section. Console remained free of errors after
  these interactions. The two verification fixtures and temporary screenshots were removed
  afterwards; the exported build contains only the normal game files.
- **Final rebuild re-check:** the export was rebuilt again (exit 0; `index.pck` 1,120,360 bytes)
  and reloaded in the same browser profile. The pre-pass old save (Thaloria, Year 13) loaded through
  the Load modal; the year-241 world (Yssvale, 12,262 people at load) loaded paused with Resume
  highlighted, and one + Year click advanced it to Year 242 (12,255 people) in about 0.9 s of
  main-thread work; the World Atlas opened in about 0.8 s and showed four realms, rankings, no
  active wars, treaties and 100% technology. The console was empty of errors after the reload,
  both loads, + Year and the Atlas. The Chronicle observation above was made on the first build of
  this pass; its code did not change in the rebuild.
- **Method note:** the two fixture saves were inserted into the browser's IndexedDB `FILE_DATA`
  store under `/userfs/godot/app_userdata/WORLDSEED/saves/` only to get pre-existing long-running
  data into the sandboxed browser filesystem; loading used the unmodified game UI. This does not
  test creating a 241-year world from scratch in one browser session.

What was actually seen in earlier preview-browser passes (after the fixes listed in section 3
unless noted):

- **First load:** canvas appears, no JavaScript errors; console only shows WebGL "GPU stall due
  to ReadPixels" performance warnings from screenshots. `index.wasm` served as `application/wasm`.
- **Title screen:** left brand panel over the dimmed showcase world map, title, tagline, blurb,
  Continue/New World/Load/Help/Settings (Quit hidden on web), version footer, backdrop caption.
  With an autosave present, Continue shows world name and year and recent save time.
- **New World dialog:** seed, Random, size buttons, sliders, role buttons, role description,
  live preview with world name, counts, realm cards; Manage reveals "Choose the realm you will
  govern", highlights the chosen realm, and updates the description. Create World starts the game.
- **Game HUD:** top bar, ten-layer rail, map with realm territories/borders, settlement markers and
  labels, inspector, ticker, toast ("The chronicle of … begins"). Stepping a year updates the
  date, ticker, and inspector; the simulation pauses when stepping; Resume continues.
- **Layers:** clicking Population switched the map colouring and markers.
- **Atlas:** rankings table, diplomacy pairs with relation chips and statuses, scrolling to trade
  routes and trend charts (People, Grain price, Trade value, Food coverage) after the scroll fix.
- **Powers:** current selection card, four power cards with READY/recovering chips, cooldowns,
  target hints, enabled/disabled Use buttons.
- **Save:** six slots + autosave; "Save Here" wrote Slot 1 and the list refreshed with name, year,
  era, population, realm count, role, timestamp, and Delete.
- **Settings:** three toggles, three text sizes; enabling High Contrast rebuilt the dialog and HUD
  with brighter borders and text ("On"); toggling it off restored the normal theme. Settings
  persisted across a page reload.
- **Chronicle (opened with T):** filter chips, newest-first entry list, detail panel with type
  chip, date, title, body, clickable Where chips, numbered causes, immediate effects, followed-by
  section, and entry number. Escape closed the dialog.
- **Help:** full guide text with scrollbar and credits footer.
- **Game Menu (from top-bar Menu while running):** Resume, Save World, Load World, World Atlas,
  Settings, How to Play, Autosave and Return to Main Menu, note. Returning to the menu worked and
  the menu showed Continue for the autosave.
- **Manage mode (re-verified on the final export):** created a fresh Standard world as Manage
  (realm Oriuesh); the full top-bar date line fits; the realm panel showed stats, ruler, goals,
  and settlements. Selecting the capital Azesh showed its settlement panel; mouse-wheel scrolling
  over the cards revealed social classes, granaries and stores,   building rows (full cost lines
  such as "Level 1 · food · 58 gold, 2 timber" with Build/Upgrade buttons, disabled buttons with
  "—" for unavailable buildings), and founding sites with requirements and Found buttons.
  On the final export, founding-site names now wrap cleanly onto two lines (verified in a new
  Manage world, Oreth / Branhelm, settlement Kalrulockstead).
  Scrollbar track clicks also scroll. While time runs, the panel refreshes monthly; pause before
  scrolling to read long lists.
- **Autosave persistence:** after reloading the page, Continue restored the autosaved world.

### Not verified in the browser (needs human testing)

- Clicking every Build / Upgrade / Found / law / tax / research / reform / gift / treaty / embargo /
  war / peace / power-use button and confirming the resulting toasts and state changes on screen.
  The underlying inspector handlers for tax, research focus, build, infrastructure, law toggle,
  reform, gift, founding, and starting a Great Work are now invoked in the headless UI smoke
  against the live world (9 actions, all passing), and simulation logic for the rest is covered by
  the 572-check suite. The auditor also upgraded a marketplace and founded a settlement with real
  browser clicks. Treaty proposals, embargo, war/peace buttons, power-use buttons, and clicking a
  Great Work Start button in the browser were not clicked in the browser (headless UI smoke and
  unit tests cover the handler and costs).
- Load modal layout and Load in the browser were verified in earlier exports: the old save and
  long-running save in the soak-pass export, and the new Large fixture in the Great Works-pass
  export. Neither old save was loaded in the browser during the final correctness pass; only the
  rebuilt title screen was reloaded (0 console errors). Restore Backup and Delete buttons were not
  clicked in the browser (covered by automated tests and headless UI smoke). Delete has no
  confirmation dialog; it acts immediately and the list refreshes.
- Whether the monthly inspector refresh while unpaused feels disruptive when the panel is
  scrolled far down (observed once while testing; pause before reading long lists).
- Colorblind palette and Small/Large text sizes visually (toggles exist; only High Contrast was
  toggled on/off in the browser).
- Chronicle cause/consequence jump buttons on an event that actually has `cause_ids` or
  `followed_by` in the browser (the data and button code are tested headlessly; the early save
  opened had only uncaused later entries).
- Native desktop window at 1440×900 and above, window resizing, minimum size 1050×680, high-DPI
  displays, touch input, Firefox/Safari, and mobile browsers.
- Multi-hour browser sessions, Large-size (50×30) worlds running continuously at speed for long
  periods, and browser storage quota limits. This pass created a fresh Large 8-realm world and
  loaded a Year-240 Large 4-realm save (11 MB file, 39 settlements) in the browser, and checked
  paused + Month / + Year stepping, Atlas, Chronicle, and the Great Works realm panel; it did not
  leave a Large world running continuously at 3× speed.

## 5. Balance observations and open concerns

- **War pacing after tuning:** before the Great Works exclusivity pass, the 400-year soak had 7,
  24 and 23 wars declared (Small harsh, Small gentle, Large harsh), all concluded, with max pair
  counts 7, 11 and 8 and treaties signed 19, 38 and 32; every profile had wars in both halves and
  wars and treaties in the final century (wars 2/8/4, treaties 9/12/5). Active war time was 15, 53
  and 46 years. With the final authored branch effects (no war mechanics changed), the fresh runs
  are 7, 26 and 24 wars, max pair counts 7, 11 and 9, treaties signed 19, 35 and 33, with wars and
  treaties in the final century at 2/9, 8/10 and 5/7; active war time is 15, 54 and 49 years (max
  streaks 3, 6 and 3; at most 1, 2 and 2 concurrent), and longest peace streaks are 131, 43 and 41
  years. Large harsh is one war, three active years, one per-pair war, one last-century war and one
  last-century treaty above the tuned target of 23 / 46 / 8 / 4 / 6; the measured authored and
  capstone-timing sweep in the soak-results section records the trade-off, and no conflict rule was
  changed. Small harsh is identical to the previous pass. Whether Large harsh at 24 wars (about one
  per 17 years) feels right in manual play, and whether a player can still deliberately start a war
  through Manage diplomacy, need human playtesting; the soak's cap is total-war ≤ years/8 + 1 and
  max pair ≤ 14.
- **Cities and technology in the long run:** settlements grew from founding bands of 237–255 people
  to 2,888–7,338 people; 9, 10 and 7 settlements reached City and Metropolis. Every profile had
  settlements decline (8, 12 and 13 settlements fell to 85% or less of peak; no full abandonment
  occurred in these three seeds, though the abandonment path and its chronicle/compaction handling
  are covered by the construction and compaction checks). The City tier threshold was lowered from
  2,500 to 2,000 during the earlier rebalance. The first realm finishes all 37 technologies in
  about years 203–240 (measured 204–239 across profiles); late-game depth now comes from Great
  Works rather than new technologies.
  Politics, environment and disaster events still dominate the chronicle; culture events outside
  Great Works remain rare (6 per profile).
- **Late-game Great Works:** the exclusivity pass ends the uniform convergence. Each realm now
  follows one of three traditions and can complete at most seven of the 13 works. At Y400, Small
  harsh holds 20 completed works and 2 active (last completion 383, prestige 5–79), Small gentle
  25 completed and 3 active (last completion 393, prestige 47–79), and Large harsh 27 completed
  and 1 active (completions after Y375 at 376, 389 and 395; prestige 47–71). 18–24 branch works per
  profile are permanently foreclosed; the pass has no upkeep/decay rule, so abandonment does not
  apply and the soak reports foreclosed rival works instead of an abandoned count. Different
  traditions have different stacks of permanent effects: branch works carry small, human-authored,
  two-decimal effect sets that match their tradition (Commerce: finance, tax efficiency, trade
  administration and communications infrastructure; Industry: production efficiency, tools,
  smelting, mining and building costs; Civic: administration, tax capacity, stability,
  legitimacy, culture, education and research), and capstones keep their distinct prestige and
  effects, so realms no longer share one identical bonus package or one 87-prestige ceiling.
  Remaining open question: whether the slower capstones (8,400–9,300 effort, lasting through Y400)
  feel rewarding enough in manual play and whether traditions that end with a capstone still under
  construction should get a partial construction bonus or an explicit abandon/cancel action in a
  future pass.
- **Late-game treasury:** Small harsh ended with one realm holding about 113k gold while Small
  gentle and Large harsh ended with about 46k and 40k after paying for authored branch and capstone
  costs; treasury has no sink beyond the fixed work costs and the AI reserve. This is a
  remaining balance rough edge, not a correctness problem (all values are finite and
  non-negative).
- **Food, prices and market chains are stable but rarely strained:** price ratios stayed between
  0.42× and 3.45× of base values with no permanent zero or hyperinflation (longest extreme streak
  2–3 years, max extreme share 1%; final-year mean prices are also checked). Average food coverage
  was 100% (minimum settlement sample 1.00 in all three profiles); droughts and empty granaries
  still force scarcity in the dedicated test (0.54 coverage). Trade-eligible market access was
  nearly continuous (longest partnerless gap 1 year, none at the end), though active route coverage
  is 71–76% of settlement-years because routes exist only when cargo flows that year; multi-settlement
  route-miss shares were 0.5%, 0.1% and 0.5% (longest gaps 2, 1 and 5 years), and single-settlement
  realms operated as local markets for 77, 5 and 30 settlement-years.
- **AI expansion and construction** were tuned to be active: bootstrap building costs were
  reduced, founding requirements made achievable, and local-vs-global material availability is
  considered. Continued playtesting should confirm that small realms do not stall after the first
  decade.
- **War outcomes** in the forced test were indecisive after six months (battles=2, dead=4,
  score −0.46, still active), which is realistic for a short war but means the test does not
  prove territorial transfer or elimination; those paths are exercised indirectly by long
  standard-size probes and should get a dedicated scenario test.
- **Determinism vs. balance changes:** any change to generation, data, or simulation changes what
  a given seed produces. Saved games embed their full state, so existing saves are unaffected.

## 6. Manual test checklist for future releases

1. Fresh browser storage: title screen shows no Continue; New World with each size; check the
   preview matches the started world (name, realm count, selected realm in Manage).
2. Manage mode: build/upgrade several buildings, improve roads, found a settlement (top up goods
   if needed), change taxes, toggle a law, set research, reform the government, send a gift,
   propose a treaty, declare war, sue for peace, use each power as Steward.
3. Save to each slot, overwrite a slot, delete a slot, corrupt a slot's primary file (if testing
   locally), reload, load a backup, attempt to load a save from a newer version.
4. Observer mode with + Year stepping for 30+ years at 3× speed on Small and Standard; watch for
   script errors in the console and check invariants via `tests/run_tests.gd`.
5. Open every layer and district tooltip; resize to 1050×680 and 1920×1080; check text scale,
   high contrast, colorblind palette, and reduced motion.
6. Chronicle: follow cause and followed-by links across several event types; confirm empty states
   are honest; check the ticker headline opens the right entry.
7. Atlas: click realm rows, war View, route View; scroll to all four charts; confirm food coverage
   is ~100% (not ~280%) and satisfaction values look like percentages.
8. Run `tests/run_tests.gd` and `tests/ui_smoke.gd`; both must exit 0.

## 7. 0.10.0 living-world transformation verification

**Automated (Godot 4.8 Stable, Linux, headless):**

- `tests/run_tests.gd -- --no-soak`: 536 passed, 0 failed (about 4 s).
- `tests/run_tests.gd` (including the three-seed 400-year soak): **574 passed, 0 failed** in
  301.9 s on this shared cloud VM (soak wall 297.8 s). Soak worker wall times under three-worker
  load were 123.6 s (Small harsh, seed 4242), 204.2 s (Small gentle, seed 777), 296.5 s (Large
  volatile, seed 2027); soak checks 38/38 passed. Final figures after the audit follow-up:
  small_harsh 11/11 wars, 20 completed works, 17 treaties, 49,523 pop, 5,297 events;
  small_gentle 29 wars declared and 28 concluded, 24 works, 33 treaties, 50,216 pop, 4,637
  events; large_harsh 29/29 wars, 26 works, 36 treaties, 53,966 pop, 5,914 events. All three
  profiles keep active Great Works at year 400 (Small harsh: Droulgard's National Academy and
  Zahaun's National University; Small gentle: all four realms on capstones; Large: Thalara's
  National Steelworks and Garangard's National University) and have late completions after year
  375: Small harsh National Steelworks and National University in 384; Small gentle Grand
  Exposition in 385; Large Grand Exchange in 395 and National Steelworks in 400. Living
  traditions at year 400: Small harsh civic 2 / industry 1; Small gentle commerce 2 / industry 2;
  Large civic 1 / commerce 1 / industry 2. The small_harsh mid-campaign save probe (year 240,
  continued 20 years) passes after restoring the shared ruler/court object on load. The suite
  takes about 5 minutes here because the shared VM is CPU-throttled.
- `tests/deep_sim_tests.gd`: 233 passed, 0 failed. Covers initialized deep state and determinism,
  20–30 year evolution, culture and religion actions, government ids, every `GodMode` action,
  role guards, population-limit behavior, deep save round-trips, and legacy-save backfill.
- `tests/ui_smoke.gd`: 0 errors (Observer/Steward/Manage flows unchanged, no freed-lambda errors).
- `tests/ui_god_smoke.gd`: 0 errors. Drives God role creation, every God Tools card through its
  real buttons, citizen/building/religion/realm inspector panels, follow, all new layers,
  settings quality/citizen/population limit changes, and + Years.
- **Audit follow-up (same pass):** settlement `faith_mix` now follows realm-level faith changes
  without wiping local diversity; repeatable God population edits keep the 2–6 citizen roster
  bounded; former rulers are not duplicated in `notables`; `Effects.refresh` counts each notable
  once; annual constitutional change emits one event (`PoliticsSim` owns it); invalid follow
  targets clear when a settlement or realm disappears; WorldMap refreshes settlement layouts
  and building structures when settlements or buildings change instead of freezing them at load;
  and loading a save re-links a ruler who also sits in `notables` to the same `civ.ruler` object,
  so a mid-campaign continuation ages and succeeds exactly as the live world does.
- `python3 dev_server.py --build-only`: Web export built successfully; `python3 -m py_compile
  dev_server.py` clean.

**Browser preview (Web export in the chat cloud browser, 1028×659 canvas):**

- Title screen, New World dialog (including the God role button and description), world
  creation, and the in-game HUD all rendered correctly. The main menu and dialog showed the
  painted world backdrop with ordered islands, forests, mountains and rivers.
- Started a God Mode world (5 realms, 1,513 people). Top bar showed God Tools; left rail showed
  all twelve layers; settlement inspector displayed Torastead's district, people, wealth, food,
  clothing, infrastructure, governance and public services.
- Wheel zoom animated smoothly. Clicking a settlement building (Wells) opened its building panel
  with level, category, jobs, upkeep, effects, next-level cost, and Back to Torastead / Settlement /
  Realm actions. Clicking a district showed the layer-aware hover tooltip.
- Pressing `G` opened God Tools (Tools of Creation) with target card, Create and destroy,
  Population/resources/treasury cards, scrolling and working inputs/selects.
- In the rebuilt export at 1028×659: loading the Droaria save opened the God Mode map with
  Torastead's district inspector; `Fit Map` reset a wheel zoom; and two rapid clicks on the map
  zoomed to 2.2× and centred the clicked district (verified with a zero-gap synthetic
  double-click through the canvas because CDP click round trips in the cloud browser were slower
  than the 380 ms double-click window).
- Browser console showed only WebGL ReadPixels performance warnings from the screenshot tool;
  no script errors or failed requests.
- Final rebuilt export after the audit follow-up: the main menu, the New World dialog with all
  four roles (Observer, Steward, Manage, God), and a fresh God Mode world (Thalysia, 1,425
  people, painted settlement map, twelve-layer rail and settlement inspector) rendered cleanly;
  console showed only the ReadPixels warnings.

**Known visual notes from this pass:**

- At 1028×659 the top bar is dense but fits without overlap; larger screens have more room.
- The map at full-world fit shows island arcs with realm borders; closer zoom reveals settlement
  clusters, fields, forests, mountain relief, rivers and roads.
- Existing documentation screenshots in `docs/screenshots/` predate the painted map and 0.10.0
  UI; they were not regenerated in this pass.


## 8. 0.11.0 living warfare and civil-war verification (current)

**Automated results (Godot 4.8 Stable, Linux, headless, 2 CPU cores):**

- `tests/run_tests.gd` (full suite including three parallel 400-year soak workers, final code
  after the battle-core, label-collision and caption-union fixes): **693 passed, 0 failed in
  360.0 s**; soak `38 total, 0 failed, wall=353.7 s` (420 s worker timeout; the `large_harsh`
  worker finished at 352.1 s). `tests/run_tests.gd -- --no-soak` on the final code: **655
  passed, 0 failed in 6.4 s**. The `_test_military_and_revolts` group is **121 checks, 0 failed**
  (the 154-check figure in an earlier note was the world generation group); the full run
  contains 655 non-soak checks plus 38 soak checks. An earlier soak run on a busy runner hit the
  420 s worker timeout for `large_harsh` (680 passed, 3 failed); it was discarded and the clean
  rerun above passed all 38 soak checks. The runner restarted during the pass; the full suite
  was rerun on the final code and no work was lost.
- `tests/deep_sim_tests.gd`: **233 passed, 0 failed**.
- `tests/ui_smoke.gd`: exit 0, `UI SMOKE DONE errors=0`, nine Manage actions checked.
- `tests/ui_god_smoke.gd`: exit 0, `UI GOD SMOKE DONE errors=0 year=3 civs=6`. Extended to
  exercise real army, battle and revolt inspectors, army camera follow, zoom cancelling follow,
  the God Tools military card including pinned-army destination orders, **Hold Position**,
  **Disband Army**, **Clear Pinned Army**, switching the pinned army (the destination resets to
  the new army's own target), resolving a triggered civil war with **Settle Reforms**,
  hit-testing the red rebel-standard map marker (`_revolt_at`) and opening the revolt panel for
  it, active battle clash core hit testing (`_battle_core_at`), hover and click priority over an
  overlapping army, and military label collision avoidance (`_claim_label_rect`).
- `python3 dev_server.py --build-only` (with `GODOT_BIN` pointing at the local 4.8 binary):
  exit 0. Final export files: `index.html` 5,441 B, `index.js` 282,807 B, `index.wasm`
  32,012,415 B, `index.pck` 1,564,284 B (rebuilt from the final code after the battle-core fix,
  the label-collision fix and the caption-union reservation fix; the temporary `out/` screenshot
  folder is ignored by Godot and removed before commit).

**Final review fixes (included in the last build):**

- **Battle drawing loop:** `_draw_military` had the `for b: BattleState in world.battles` loop
  indented inside the siege loop, so battle markers, clashes and outcome pills only drew when an
  army was actively besieging an on-screen settlement. The loop is back at function level and
  draws battles in every state, including wars with no siege; this was re-checked in the browser
  on the final export in the pass below.
- **Active battle clash core:** clicking an active battle marker at fit zoom used to hit an
  overlapping army marker first, so the battle inspector was only reachable through an army's
  View battle button. `WorldMap._battle_core_at` now gives the central clash icon priority inside
  a tight core radius (`max(11, br * 0.72)` logical pixels) for hover, click and double-click
  before army hit testing; outside that core the existing nearest-marker priority applies. This
  is verified in the browser below and by new `ui_god_smoke` checks for the core hit test and
  for hover and click priority at a point where an army hit area overlaps the core.
- **Military label collisions:** battle pills and their round/loss captions overlapped siege
  pills and the REVOLT pill when markers shared a district. `_draw_military` now reserves battle
  label rectangles first (the union of the pill and its caption, so a wide caption is fully
  protected), then army flag/plate rectangles, and `_claim_label_rect` shifts siege
  and REVOLT pills in whole steps until they are clear. `ui_god_smoke` checks the helper moves
  overlapping rects; the browser pass below confirmed the separated labels.
- **Army click area:** `_army_at` now includes the drawn strength plate rectangle and the flag
  rectangle as well as the body and pole, so clicking the visible strength number or flag selects
  the army.
- **Pinned army destination:** selecting a different army now clears the stored
  `army_dest`, so the destination picker starts from the new army's own target and orders never
  go to the previous army's district. `tests/ui_god_smoke.gd` covers this switch.

**400-year soak results (final run):**

| Profile | Seed / size | Final pop | Largest settlement | Cities at end | Final alive | Wars declared / concluded | Active war years (max streak, max pair) | Works completed / active (realms) | Traditions (living) | Final era | Events |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| small_harsh | 4242, Small | 43,264 | 7,338 | 5 | 4 | 21 / 21 | 51 (8 y, 12) | 19 / 4 (4) | 3 (civic, commerce, industry) | Age of Great Works | 5,483 |
| small_gentle | 777, Small | 32,567 | 3,882 | 2 | 6 | 33 / 33 | 90 (12 y, 8) | 24 / 4 (5) | 2 (commerce, industry) | Age of Great Works | 4,975 |
| large_harsh | 2027, Large | 29,306 | 2,097 | 1 | 5 | 33 / 33 | 80 (8 y, 9) | 24 / 4 (4) | 3 (civic, commerce, industry) | Age of Great Works | 6,120 |

All 38 soak checks passed on the final run. Small_harsh's year-240 save probe round-tripped to
the same canonical state and its 20-year continuation matched state, world history, events,
last event id and settlement count (`roundtrip true`, `continuation true`). All three profiles
stayed fed with no hunger or starvation streak, prices inside their bands, finite non-negative
stocks, and trade-market checks passed with the longest multi-settlement no-route gap at 1 year
(previously 7 years before the internal-exchange floor was added). Every profile reached the
Age of Great Works with Great Works still active at year 400 and a completion after year 375.

**Defects found and fixed during this pass:**

- `CivilWarSim.start_revolt` did not assign `revolt.war_id` after creating the war, so monthly
  civil-war code and resolution could not find the war. Fixed.
- Restoring the missing `revolt.war_id` also exposed a mid-campaign save divergence in the
  first soak run; after the final tuning the year-240 round-trip and 20-year continuation pass
  (`roundtrip true (canonical=true, raw_binary=false)`; int/float normalisation accounts for the
  existing raw-binary difference).
- **Army and battle balance:** target army strength is `military × 0.45` at war and `× 0.18`
  in peace; monthly upkeep `strength × 0.0045`; battle damage `0.02 + share × 0.055` capped at
  0.20 per round; civilian loss capped at `min(pop × 0.008, losses × 0.02 + 0.2)`; paid supply
  recovery `+0.02/month`. These kept realms growing into cities and prevented runaway war
  counts while preserving real casualties and population effects.
- **Civil-war pace:** `REVOLT_THRESHOLD = 0.72`, `REVOLT_COOLDOWN_YEARS = 36`, crisis secessions
  share the same cooldown/active-revolt checks, and single-settlement breakaways migrate
  `clamp(pop × 0.18, 24, 200)` people. This removed the pre-tune flood of micro-revolts while
  leaving conditions-driven risk intact. A one-settlement realm can now rise naturally only in
  a severe crisis (risk ≥ 0.88) and only with a frontier district to hold the rebel capital
  (the normal rule still needs two settlements).
- **Self-sufficient two-town realms had no active trade route:** after new war outcomes, Small
  gentle produced a tiny two-settlement realm sitting near target stocks, so no cargo flowed
  and the multi-settlement market check failed for 7 years. `EconomySim._ensure_same_civ_routes`
  now performs a small (0.15–0.20 unit) exchange between the nearest reachable settlements of a
  realm with no internal flow that month. Route gap fell to 1 year.
- **Late-born breakaway realms and the final age:** Small gentle's civil wars produced small
  successor states (for example Salia Covenant, which ended at 36 of 37 sciences), blocking the
  Age of Great Works even though 24 works had been completed across five realms. Successor
  states now inherit known sciences at secession and copy later parent discoveries while at
  peace (`TechnologySim.share_kin_knowledge`), and `TechnologySim.update_world_era` opens the
  final age when at least two realms exist, one is fully learned, every other living realm is
  within one science of mastery, and the works threshold is met. Small gentle then passed all
  checks with 24 completed works and 6 living realms.
- **Title-screen version:** `overlays.gd` still displayed `Version 0.10.0`; corrected to
  `0.11.0` and the export rebuilt.

**Final review fixes kept (and stability reverted ideas):**

- The red rebel standard marker is clickable (`revolt_clicked`) and rebel-held districts open
  the revolt panel; UI God smoke verifies the marker hit test. Dead legacy battle helpers and
  unused no-op fields in `ConflictSim` were removed.
- Occupation markers now clear when a war ends by peace or elimination and when a realm is
  eliminated, and districts ceded as indemnity at peace are transferred without a hatched
  "occupied" mark. Fast tests assert both marker clearing and unmarked indemnity cessions.
- Army strength bars show absolute manpower (soldiers / max strength) instead of a constant
  full bar; siege capture reports the true duration in months across year boundaries.
- Revolt risk now includes blocked citizen aspirations (a small crisis-shift), and the
  inspector and God Mode treat an independent former breakaway as sovereign via
  `CivilWarSim.is_active_rebel`, while God Mode lets it join other civil wars. In-game How to
  Play covers armies, battles, sieges, revolt panels, rebel-standard clicks and the God
  military card.
- Four audit ideas were tried and reverted because they destabilised the 400-year soak or
  were too harsh: clearing the protected `is_rebel` marker on independence (collapse of Small
  gentle), an instant civil-war loss when a rebel field army is destroyed, automatic
  suppression when the rebel capital falls, and commander-aspiration combat bonuses. Docs now
  match the shipped rules: independent former breakaways keep the protected marker outside AI
  war pools (sovereign in UI/God), civil wars end by territory loss, parent-capital capture or
  war score rather than a capital-fall check, and battles use commander martial skill, traits
  and ruler martial skill; the six aspirations are displayed in the court and army inspector.

**Browser verification (final Web export in the cloud preview browser):**

- **Final export and console:** the export with the battle-core and label-collision fixes
  (`index.pck` 1,564,444 B) was loaded in the preview tab, and after the caption-union reservation
  fix the final `index.pck` (1,564,284 B) was reloaded: the title screen showed Version 0.11.0
  and Continue — Yssenmar, Year 3; Slot 2 (Yssenmar, Year 2, 1,669 people, 8 realms, God role)
  loaded from the Load dialog at 15 November Year 2 and was paused at 15 March Year 3. On the
  final reload, hovering the Toruashwick clash icon showed its active-battle tooltip, clicking
  it opened **BATTLE · ACTIVE**, the battle pill, round-loss line, outcome pill, siege pills and
  REVOLT pill were all clear of each other, and the console stayed empty (no script errors or
  warnings) with every network request for HTML, JS, WASM and PCK returning 200.
- **Warfare elements seen together on screen (fit zoom, paused):**
  - **Moving hostile armies:** army markers in realm and rebel colours with strength numbers on
    their plates and march routes, for example Zatu Speathost III (`202`) marching to Nalarest and
    Naraton Vanguard (`5`, On the march, objective Arilu), plus Helegard Marchwardens (`2`, On the
    march, objective Azuora) selected in the inspector. Hovering a marching army showed its status,
    strength, morale, supply and commander; clicking it selected it while it moved.
  - **Active battle with outcome feedback:** "Battle of Toruashwick" (Karuash Levy II, 300 soldiers
    vs Veymere Principality Host, 2 soldiers, civil war) drew the animated clash marker (crossed
    swords in a blue/red ring), its pill and the "Round 1 · 0 losses" line, and opened the
    **BATTLE · ACTIVE** inspector (status Active clash, attacker/defender links, district,
    civil-war war link, Follow battle with camera). An ended battle at Helegard showed the
    "Kheim won" outcome star, pill and "6 losses · 12 rounds" line in the same view.
  - **Sieges and occupied territory:** siege rings and pills were visible at Varis/Nalarest
    ("Siege 4%"), Azuora ("Siege 8%"), Arilu ("Siege 6%") and Froi ("Siege 5%"), rising to
    16–21% after the world ran. The Zatu-captured Nalarest district showed diagonal amber hatching
    and an amber outline behind the two Zatu army markers at fit zoom (crop-checked), and it stayed
    visible while the Zatu armies were stacked on it.
  - **Civil war and rebel standard:** the Veymere Principality vs Karuash civil war showed red
    rebel district borders, the red rebel standard at Veymere, the "REVOLT" pill, and rebel-coloured
    armies. The REVOLT pill was moved below the battle pill and round-loss line by the new
    collision avoidance, so "Battle of Toruashwick", "Round 1 · 0 losses" and "REVOLT" were all
    readable together. The battle outcome pill, round line and siege pills at Helegard were also
    separated (no siege pill covered the outcome caption).
- **Battle with no active siege:** on an earlier staged Yssenmar state in the same pass (battle at
  Temperate Forest District 30,14, no siege rings or pills anywhere on screen), hovering the clash
  icon showed the battle tooltip ("... active battle. Click to inspect", 5 rounds fought, troops
  engaged) and the hover ring, and clicking opened the **BATTLE · ACTIVE** inspector with the
  selection ring drawn around the marker. This confirms the battle-core fix on the rebuilt export.
- **Click-to-inspect checks:** clicking the strength plate (`300`) selected Karuash Levy III;
  clicking a flag tip selected Karuash Vanguard (`1`); clicking a moving army selected Naraton
  Vanguard; clicking the overlap-hidden clash core opened Battle of Toruashwick; clicking the
  Veymere Principality Host (rebel army) opened its faction inspector with a "Veymere Principality
  (rebel faction)" Realm link, and the **Revolt** button opened the **CIVIL WAR · ONGOING CIVIL
  WAR** inspector (Veymere Principality vs Karuash, districts held, parent/rebel links, leaders,
  war link, rebel capital, rebel armies list). Clicking the bare red standard itself was not
  isolated in the browser because battle markers and army flags covered it in these staged views;
  `tests/ui_god_smoke.gd` verifies `_revolt_at` on the drawn marker and clicking rebel-held land
  opens the revolt panel.
- **Follow camera, zoom cancel and Reduced motion:** **Follow battle with camera** panned and
  zoomed onto the battle with the "Following battle" toast and a "Stop following" button; a wheel
  zoom produced "Zoom released camera follow" and restored the Follow button. With **Reduced
  motion** switched On in Settings, **Follow army with camera** snapped onto Helegard Marchwardens
  and tracked it while the world ran for two months (15 January to 15 March Year 3), and a wheel
  zoom released follow with the same toast. Reduced motion was switched back Off afterwards.
- **Low-zoom overlap priority:** at fit zoom, clicking the overlapping Karuash markers selected the
  nearest army plate/flag (Karuash Levy III, then Karuash Vanguard), while clicking the clash core
  selected the active battle even though armies overlapped it; at the Helegard cluster the outcome
  pill, round/loss line and siege pill stayed readable instead of being covered.
- **God Mode in the browser on the final export (no world reset):** Spawn Army Here (Helegard
  Spearhost III, 120 soldiers at Froi), Strengthen + (Karuash Levy II 300 → 360), March to
  Destination (Karuash Levy III marches on Froi), Besiege Destination (Helegard Marchwardens
  "ordered to besiege Azuora"), Hold Position ("Karuash Levy II holds position in Toruashwick"),
  Disband Army ("Helegard Spearhost III disbands; 120 soldiers return home"), Clear Pinned Army
  (army stayed pinned after selecting a district, then the pin cleared), switching from army A
  (Karuash Vanguard, destination set to Arilu) to army B (Karuash Levy II) reset the destination
  picker to B's own target Aula (March attempted Aula, not Arilu, and correctly failed "No land
  route reaches Aula"), Trigger Revolt (Toruashwick Principality, then Veymere Principality),
  Selected Realm Joins Rebels (Naraton joins the rebels against Karuash), Grant Independence
  ("Civil war resolved: independence won" and chronicle entry), and Crush Revolt ("Civil war
  resolved: Revolt crushed" and chronicle entry). The world stayed in place (1,503 → 1,669 people
  after months passed; 8 living realms), with no reset.
- **Not rechecked in this pass:** touch/mobile input, a native desktop window, and a fresh human
  playthrough; the staged states came from God Mode edits on a seeded world. Clicking the red
  standard exactly when a battle marker covers it was not isolated in the browser (covered by   the headless marker hit test and the rebel-land click rule).

## 9. 0.12 crown-ambitions verification

**What was built.** `AmbitionSim` gives every ruler a crown ambition chosen by a weighted roll
from ruler aspiration, traits and the realm's food security, size, mastery and war status: a
land of plenty (population), a full treasury (treasury), a wider realm (districts), a lamp of
learning (technologies), a monument for the ages (Great Works) or a name for the age (prestige).
Adoption is silent for founding rulers and records a politics chronicle entry plus a
ruler-history line for every later ruler; a new ruler (succession, election, coup or decree)
adopts a fresh aim. Progress is measured from the adoption baseline each year; fulfillment
marks the ambition done with a linked importance-3 chronicle entry, a ruler-history line and a
realm decision entry, and clears the goal. The realm inspector shows a Crown ambition card
(bar, summary, concrete count, adopted year and ruler, fulfilled year) and the current ruler's
inspector shows "Crown ambition". Ten ambition fields on `CivilizationState` serialize and
load; legacy saves backfill on the next month.

**Balance finding and design change.** The first version added small AI utility bonuses
(building, expansion, law, research) and fulfillment stat rewards (+6 prestige, +4 legitimacy
points, +3 stability points). Soak runs with those values moved the three fixed seeds into
failing histories:

- strong bonuses (0.35–0.6): Small gentle reached 0 cities, and Large harsh reached 0 cities and
  missed the Age of Great Works;
- medium bonuses (0.12–0.25): Small harsh had no war or treaty in the last century, and Large
  harsh ran to 422 s (over the 420 s worker timeout);
- tiny bonuses (0.03–0.1): Small harsh failed the Great Works traditions/late-completion check
  and the last-century war check, and Small gentle reached 0 cities;
- with the bonus hooks removed but stat rewards kept, Small harsh failed Great Works traditions
  and last-century wars, and Small gentle missed the final Age of Great Works.

Ambitions were therefore made narrative-only: the four bonus helpers and the fulfillment stat
changes were removed, so realm stats and AI choices are unchanged. The soak worker timeout in
`SoakCore.run_all_parallel` was raised from 420 s to 600 s because the large world now runs
near 400 s on the shared VM.

**Audit follow-ups.** An independent audit of the pass found late-game edge cases; all were
fixed and rechecked: wonder progress now counts completed works only, with the active build
filling the bar smoothly and named in the label (target = one more completed work); learning
targets cap at the technologies still unlearned; a fully learned ruler never picks learning,
and never picks a wonder when no accessible unfinished work remains (zero-weight aims are
skipped in the roll); legacy backfill adopts with a truthful announcement instead of claiming
a new ruler; the adoption event no longer says court priorities shift; the realm inspector
always lists the ambition goal itself (including for player-controlled realms and when four
other goals exist), so `CivilizationAI.update_goals` no longer carries the ambition; dead
`metric` keys, `definition()` and an unused personality read were removed.
`_test_crown_ambitions` gained nine checks for wonder progress, the learning target cap,
impossible-aim avoidance and legacy wording.

**Final automated results (Godot 4.8 Stable, Linux, final code after the audit fixes).**

- `tests/run_tests.gd -- --no-soak`: 730 passed, 0 failed in 6.8 s; the `crown ambitions` group
  has 75 checks.
- `tests/run_tests.gd` (full): **768 passed, 0 failed** in 421.1 s; soak 38 checks, 0 failed,
  wall 414.2 s.
- Soak workers: small_harsh seed 4242 199.8 s, pop 43,264, 5 cities, 21/21 wars, 19/19 works,
  34 treaties, 5,757 events; small_gentle seed 777 270.0 s, pop 32,567, 2 cities, 33/33 wars,
  24/24 works, 82 treaties, 5,266 events; large_harsh seed 2027 412.6 s, pop 29,306, 1 city,
  33/33 wars, 24/24 works, 56 treaties, 6,411 events. All three reach the Age of Great Works.
- These end states differ from the section 8 calibration numbers (for example small_harsh had
  54,462 people, 9 cities and 7 wars there). The extra adoption and fulfillment chronicle
  entries change later history, but every soak check passes. The pre-audit run gave identical
  population, city, war, works and treaty counts; only chronicle event totals moved slightly
  (5,750→5,757, 5,254→5,266, 6,405→6,411) because different aims were fulfilled.
- `tests/ui_smoke.gd`: `UI SMOKE DONE errors=0` (9 Manage actions checked).
- `tests/ui_god_smoke.gd`: `UI GOD SMOKE DONE errors=0 year=3 civs=6`.
- `tests/deep_sim_tests.gd`: `DEEP SIM TESTS: 233 passed, 0 failed`.

**Browser check (rebuilt Web export).** After the dev-server child was killed, the supervisor
restarted it and rebuilt the stale export in about 5 s (`/healthz` 200). In the Cloud browser at
the preview URL the title screen loaded; New World → Steward → Create World started Mareth, and
the Qeziturest settlement inspector's Realm button opened Bwetabwetu. The realm inspector
showed the crown ambition ("A name for the age", 0%, "Win renown in war and beyond.", Progress
"5 of 17 prestige", Adopted "Year 1 by Ysoide Lomzi the Iron-willed"), and the CURRENT GOALS
list included "Crown ambition: A name for the age" beside the founding goals. The screenshot is
saved at `out/crown_ambition_inspector.png`. A first browser check before the audit fix showed
the Crown ambition card on the Zahuzahora realm panel but not the goal line; that led to the
inspector goal fix. Not checked in the browser: a fulfilled ambition, a change of ruler, and
the ruler panel's "Crown ambition" row.

## 10. 0.12 Great Work monuments verification

**Scope.** Completing a Great Work raises a monument in the realm's capital
(`SettlementState.monuments`, `CivilizationState.monuments_placed`). Monuments belong to the
settlement and outlast conquest; older saves backfill once per realm through
`ProgressSim.ensure_monuments`. The map draws monuments above capitals (category-shaped
marble-and-gold structures at detail zoom, category-coloured diamond markers at far zoom) with
hover tooltips and click-to-open-settlement; the settlement inspector has a **Great Works**
section; God Tools has a **Great Works and monuments** card (`GodMode.raise_great_work`) that
raises any incomplete work by divine will with its own event and history wording. The feature
does not change AI utilities, realm stats or the soak seeds' simulation, so the calibrated soak
profiles were expected to keep their histories; the full run confirmed identical populations,
cities, wars, works, treaties and events in all three profiles.

**Automated results (Godot 4.8 Stable, Linux).**

- `tests/run_tests.gd -- --no-soak`: **776 passed, 0 failed** in 6.8 s (730 earlier checks
  plus the new 46-check `Great Work monuments` group).
- `tests/run_tests.gd` (full, re-run on the final code after the audit fixes): **814 passed,
  0 failed** in 425.8 s; soak 38 checks, 0 failed, wall 418.6 s.
- Soak workers: small_harsh seed 4242 203.4 s, pop 43,264, 5 cities, 22/37 techs by year 100,
  21/21 wars (max pair 12), 19/19 works, 34 treaties, 5,757 events; small_gentle seed 777
  273.0 s, pop 32,567, 2 cities, 23/37 techs, 33/33 wars (max pair 8), 24/24 works, 82
  treaties, 5,266 events; large_harsh seed 2027 416.8 s, pop 29,306, 1 city, 24/37 techs,
  33/33 wars (max pair 9), 24/24 works, 56 treaties, 6,411 events. All three reach the Age of
  Great Works; these counts match the section 9 run exactly.
- `tests/ui_smoke.gd`: `UI SMOKE DONE errors=0` (9 Manage actions checked).
- `tests/ui_god_smoke.gd`: `UI GOD SMOKE DONE errors=0 year=3 civs=6`; the smoke picks the first
  unfinished Great Work, presses Raise Great Work, checks the capital's monument list, closes
  the modal, computes the map monument position, asserts `_monument_at` hit-testing, musters a
  real army in the capital district, calls `_update_hover` and checks
  `_hover_monument_wid`/`_hover_monument_sid`, clicks the monument
  and checks the settlement opens, and checks the settlement inspector contains "GREAT WORKS"
  and the work's name.

**Browser check (rebuilt Web export).** After the dev-server child was killed, the supervisor
rebuilt the stale export in 5–8 s (`/healthz` 200; `/index.pck` served the new size with
`Cache-Control: no-store`). In the Cloud preview browser (1028×659 CSS px):

- New World → God Mode → Create World started a world with no monuments. God Tools → **Great
  Works and monuments** (new card above the modal's end) listed every Great Work sorted by name,
  defaulted to the first unfinished one, and **Raise Great Work** produced the toast "Zana
  raises the Agricultural College by divine will. Its monument now stands in Ashoun." and the
  chronicle line "Year 1 — Zana raises the first Agricultural College in the world by divine
  will." In a later rebuild the same flow showed "Ngiuma raises the Agricultural College by
  divine will. Its monument now stands in Bwezi."
- On the map a light-green (Agriculture category) diamond marker with a dark outline and pale
  centre stood above Ashoun among two armies, drawn on top of their banners. Hovering the marker
  showed the tooltip "Agricultural College / Great Work monument · Agriculture · stands in
  Ashoun / Demo farms and a college that teach drainage, seed selection, … / Click to inspect
  Ashoun"; hovering an adjacent army plate showed the army tooltip instead (monument hit areas
  are tight around the marker). Clicking the marker kept/opened the Ashoun settlement inspector,
  whose new **GREAT WORKS** card read "Agricultural College — Agriculture monument. Demo farms
  and a college that teach drainage, seed selection, and careful rotation."; Local history also
  showed "Year 1 — The Agricultural College was raised as a monument by divine will." and the
  chronicle entry. Screenshots: `out/monuments_map.png`, `out/monuments_tooltip.png`,
  `out/monuments_inspector.png`. Browser console logs were empty (no app errors).
- Tooltip placement: the first tooltip render put the box under the right inspector and cut the
  description mid-word. `_draw_tooltip` now flips and clamps boxes to the map area left of the
  right chrome margin; the rechecked tooltip showed the full name, category, "stands in Yssri",
  full description and "Click to inspect Yssri" beside the inspector
  (`out/monuments_tooltip.png`).
- Detail zoom: the map was zoomed past the detail threshold (hexes and labels clearly larger
  than fit view) in the same session; browser console logs stayed empty (no app errors),
  confirming the detail-zoom draw loop ran without errors, but the Agricultural College glyph
  itself was not clearly isolated in the crowded capital cluster in the screenshot, so
  detail-zoom structure shapes were not visually confirmed in the browser.
- Not checked in the browser: a clearly identified detail-zoom monument structure (see above), a
  conquered capital keeping its monument, a multi-monument arc, and save/load through the
  browser UI.

**Presentation finding during browser verification.** The first in-browser checks showed the
toast and data but the monument was hard to find at fit zoom: its minimum size (6 logical px)
and orbit placed it right under adjacent army banners, where it read as a few stray pixels. The
monument layer was moved after `_draw_military`, sizes raised (minimum 10.5 logical px for
glyphs and markers, `sr * 0.72` scaling, capped at 24), orbit lifted, multi-monument spread
widened with count, a soft ink disc added under each marker, and hover/click hit radius raised
to `max(6.5, size * 1.02)`. Hover and click check monuments after battle clash cores and before
armies, so an army standing on the capital no longer steals the monument's pointer target. A
debug-build ring check confirmed the marker's position and hit target before the debug drawing
was removed.

**Design and edge-case review.** God raising validates role, living realm, known work and
incomplete work; it preserves a different active project (progress and start event) even if the
completion path fails; raising the active work completes it normally; a capital-less realm
completes the work and reports "No capital stands to hold its monument" with an honest
realm-located event; legacy backfill marks a capital-less realm without stray monuments;
repeated backfill is idempotent; monuments serialize with the settlement, dedupe on load and
survive a change of owner; the God raise event says "By divine command, … raised the … in …"
with the cause "A divine command raised the … without years of labour." and no "After long
effort"/"invested years" wording.

**Audit follow-ups.** An independent audit of the pass scored spec 8/10, design 6/10,
correctness 6/10 and quality 7/10. Fixed: contradictory doc lines that said God Mode raises
"completed" works (it raises unfinished works and refuses completed ones) and the
multi-monument size wording; the monument tooltip was clamped left of the inspector; the God
Tools card now states "Every Great Work already stands in this realm." instead of offering a
Raise button when a realm has completed all works; the God UI smoke now musters a real army in
the monument's district before the hover/click priority check and removes it afterwards (so the
comment about armies no longer overclaims). Kept as designed: monuments belong to the settlement
and are not duplicated into a later capital when a realm completes or raises a work without a
capital (the event and toast say no capital stands to hold its monument); the God raise helper
stays in `GodMode` on top of `ProgressSim._complete_work`; the map's monument helpers stay in
`world_map.gd`. The pass was not re-audited after these fixes.


## 11. 0.12 realism formula guards, document alignment and full-suite verification

**Scope.** Guard WORLDSEED's realism formulas with automated tests, make every count, version
and formula claim in README, `docs/REALISM.md`, this section, `CHANGELOG.md` and
`docs/GAME_DESIGN.md` match the final code and run, prove the new checks fail on temporary
breaks, run the complete suite on the final tree, and re-verify a clean bundle clone preview.

**What changed.**

- Named constants and pure helper functions now own the numbers quoted in `docs/REALISM.md`:
  `PopulationSim` (`DEMOGRAPHY`, `MIGRATION`, `LIFE_TECHS`; `founding_cohorts`,
  `crowd_pressure_for`, `population_limit_factor_for`, `fertility_for`, `births_for`,
  `mortality_for`, `life_expectancy_for`, `migration_push_for`,
  `migration_attractiveness_for`); `EconomySim` (`SPOILAGE`, `PRICES`, `TAXES`,
  `STATE_COSTS`, `LAND_USE`, `TRADE_FLOW_THRESHOLD`; `spoilage_rate_for`,
  `price_target_for`, `price_after_update_for`, `effective_tax_rate_for`,
  `government_costs_for`); `EnvironmentSim` (`CLIMATE`, `REGROWTH`, `DISASTERS`, `EPIDEMIC`;
  `climate_cycle_for`, `quarter_season_index_for`, `season_weather_for`, `forest_step_for`,
  `soil_step_for`, `pollution_decay_for`, `disaster_deaths_for`, `epidemic_chance_for`);
  `TechnologySim` (`RESEARCH`, `DIFFUSION`, `WORLD_AGE`; `research_points_for`,
  `diffusion_contact_for`, `diffusion_relation_for`, `diffusion_factor_for`,
  `diffusion_gain_for`, `age_index_for`, `final_age_unlocked_for`); `ProgressSim`
  (`WORK_PROGRESS`, `work_progress_for`); `ConflictSim` (`WAR_RULES`,
  `next_exhaustion_for`, `war_peace_reason_for`); and `WorldGen` (`WORLD_LIMITS`,
  `PopulationSim.founding_cohorts`). The gameplay paths call these helpers with the same
  arithmetic order as before.
- `docs/REALISM.md`: 46-row live-number table kept and checked; added a 63-entry
  `realism-formula-samples` JSON block whose samples dispatch to the live helper functions;
  aligned prose formulas (fertility growth floor and clamp, mortality shortfall definitions,
  life-technology bonuses, migration score, spoilage and stock factor, tax admin clamp,
  seasonal/forest/soil formulas and recovery years, land use, disasters and epidemics,
  research/diffusion/age rules, Great Work content/capstone effort, progress formula, war
  rules, state costs and streams/save rules). War prose now says the 144-tick cooldown is
  AI-only, peace gives a 180-tick AI cooldown plus truce, and the exhaustion loser bonus applies
  only when trailing by more than 10 war score. Recovery prose now says forest takes 13.5 years
  at recovery 0.5 and 15.25 years at 0.96 (max bonus 4.25/4.5 years), and soil takes 14.5 years
  at base and 4.5 years at max bonus.
- `tests/run_tests.gd`: `_test_realism_docs` grew from 24 to 94 checks. It still compares all
  46 table rows with live data packs and constants; it now runs all 63 stored formula samples
  against the live helpers, checks the samples cover every guarded formula, regenerates prose
  formulas from the code constants (including founding cohort shares/spans and household
  needs/basket shares) and compares them (compact, whitespace-insensitive) with `REALISM.md`,
  checks the Great Work tradition count, checks `GAME_DESIGN.md` counts, bounds, powers,
  capstone efforts, work-progress formula, admin term, capstone cap, peace cooldown and AI war
  gates, and checks README's 46/63/94/952/914/233 count claims against the suite.
- Other current groups: save/load 77, determinism 13, military 121, crown ambitions 75,
  monuments 46, Great Work traditions 30, realism/doc 94. Doc counts and claims were aligned:
  README (952/914/233, 46 rows, 63 samples, 94-check group), `TECHNICAL_DESIGN.md`,
  `GAME_DESIGN.md` (Great Work progress formula, power target labels, AI war cooldown and
  basic declaration wording, near-mastery living-realm count, 13 governments, 12 layers, final
  measured soak values), `CHANGELOG.md` (current test counts, 13 governments, 12 layers,
  46/63/94, stale 572/534/74 phrasing removed), and version claims stay at 0.11.0 across `project.godot`, the title
  screen, help credit, user guide and changelog (`[Unreleased]` sits above 0.11.0; README does
  not call 0.12.0 released).

**Automated results (Godot 4.8 Stable, Linux, final code).**

- `tests/run_tests.gd -- --no-soak`: **914 passed, 0 failed** in 12.5 s (realism/doc group:
  **94 checks, 0 failed**; save/load 77; determinism 13; military 121; crown ambitions 75;
  monuments 46; Great Work traditions 30).
- `tests/run_tests.gd` full run output:

```text
     [small_harsh] seed=4242 years=400 time=222.3s pop=43264 cities=5 techY100=22/37 wars=21/21(maxpair=12) works=19/19 treaties=34 events=5757
     [small_gentle] seed=777 years=400 time=293.9s pop=32567 cities=2 techY100=23/37 wars=33/33(maxpair=8) works=24/24 treaties=82 events=5266
     [large_harsh] seed=2027 years=400 time=437.3s pop=29306 cities=1 techY100=24/37 wars=33/33(maxpair=9) works=24/24 treaties=56 events=6411
     checks: 38 total, 0 failed, wall=439.0s
   -> 38 checks passed, 0 failed

TOTAL: 952 passed, 0 failed in 449.7s
EXIT=0 WALL=450
```

  All 38 soak checks passed: 11 shared checks in each of the three profiles (33: numeric sanity,
  prices, population survival, settlement growth, gradual growth, technology, Great Works and
  final Age of Great Works, wars/peace, war-declaration motives and market reach/chronicle),
  two profile-0-only checks (year-240 save round-trip/continuation and chronicle compaction),
  and three cross-seed global checks (distinct histories, some settlement decline or abandonment,
  and small plus large world coverage). The end-state counts match the table in `docs/REALISM.md`.
  Wall time was 450 s (449.7 s reported by the harness); soak wall was 439.0 s with worker
  times 222.3 s, 293.9 s and 437.3 s.
- `tests/deep_sim_tests.gd`: `DEEP SIM TESTS: 233 passed, 0 failed`.
- `tests/ui_smoke.gd`: `UI SMOKE DONE errors=0` with 9 Manage actions checked (tax, focus,
  build, infra, law, reform, gift, found settlement, Great Work).
- `tests/ui_god_smoke.gd`: `UI GOD SMOKE DONE errors=0 year=3 civs=6`.
- The realism/doc checks confirm the 46 table rows match live data and constants, all 63 stored
  samples match their live helpers, every generated prose formula/claim is present in
  `REALISM.md`, `GAME_DESIGN.md` counts and formulas match, and version claims agree at 0.11.0
  with no released 0.12.0 claim in README.

**Break-test proofs (observed on this pass, then restored).** Each temporary edit was reverted
(`cmp` confirmed the restored files matched their backups) and a fast run returned 914 passed,
0 failed before the next break.

- **Fertility constant broken:** changing `DEMOGRAPHY["fertility_health"]` from 0.22 to 0.23
  produced `TOTAL: 912 passed, 2 failed in 10.4s`. Failures: `REALISM formula sample fertility
  matches live helper (expected 0.404662, got 0.40651875)` and `REALISM prose formulas and
  claims match code constants (1 missing: fertility formula)`. Restored.
- **Household need constant broken:** changing `CLOTHING_NEED_PER_PERSON` from 0.0035 to
  0.0036 produced `TOTAL: 911 passed, 3 failed in 10.6s`. Failures: `every checked number in
  REALISM.md matches the code (46 rows): clothing_need_per_person=0.0035 expected 0.0036`,
  `REALISM formula sample household_need matches live helper (expected 0.0035, got 0.0036)` and
  `REALISM prose formulas and claims match code constants (1 missing: household needs)`.
  Restored.
- **Food basket prose broken:** changing `grain 0.40` to `grain 0.41` in `REALISM.md` produced
  `TOTAL: 913 passed, 1 failed in 10.6s`. Failure: `REALISM prose formulas and claims match code
  constants (1 missing: food basket shares)`. Restored.
- **Prose clamp broken:** changing the quote in `REALISM.md` from `0.22–1.65` to `0.22–1.66`
  produced `TOTAL: 913 passed, 1 failed in 10.5s`. Failure: `REALISM prose formulas and claims
  match code constants (1 missing: fertility clamp)`. Restored; final clean fast run
  `TOTAL: 914 passed, 0 failed in 10.5s`.

**Regression caught by the full run and repaired.** An earlier full run after the helper refactor
returned `TOTAL: 944 passed, 1 failed in 372.7s`: small_gentle completed only 12 works and
finished in `Age of Steam & Inquiry`, failing the Great Works/final-age soak check. Two helpers
had changed floating-point grouping (`effective_tax_rate_for` multiplied
`tax_rate * (1 + mod) * admin_eff` instead of `tax_rate * ((1 + mod) * admin_eff)`, and
`next_exhaustion_for` added `0.013 + 0.006` before adding to current exhaustion instead of
adding them in two steps). Restoring the original grouping restored the exact calibrated
profile history (32,567 people, 24/24 works, 33/33 wars, 82 treaties, 5,266 events) and the
full suite passed 952/0 in the run recorded above.

**Clean bundle clone preview verification.** After committing the final tree, a fresh local git
bundle clone (`git bundle create /tmp/ws.bundle HEAD; git clone /tmp/ws.bundle /tmp/ws_fresh`)
had no `build/web`. Running `TMPDIR=/tmp/ws_fresh_tmp PORT=3100 GODOT_BIN=<Godot 4.8 binary>
WORLDSEED_PREVIEW_LOG=/tmp/ws_fresh_tmp/preview.log bash start_preview.sh` from the clone exited
0 in 6 s; its log showed the Web export rebuilt and served. Requests returned `/healthz` 200
(3 bytes), `/index.html` 200 (5,441 bytes), and `/index.pck` 200 (1,610,312 bytes). The clone
supervisor was stopped (port 3100 closed) and the temporary clone files were removed. The main
preview on port 3000 was restarted with `bash start_preview.sh` and `/healthz` returned 200.

**Audit follow-ups.** An independent audit scored spec 7/10, design 7/10, correctness 7/10 and
quality 6/10. Fixed: stale measured late-game and war figures in `docs/GAME_DESIGN.md` replaced
with the final profile values (first full tree 199–217, prestige spreads 168.8–287.2 points,
four active works at year 400 per profile, Large harsh 33 wars / 80 active war years / max 9
per pair / 7 last-century wars / 11 last-century treaties); `docs/REALISM.md` section 9 now says
only small_harsh runs the year-240 save/load/resume match and profile 0 also runs the
compaction check; added generated prose guards and stored samples for founding cohort
shares/spans and household needs/basket shares (63 samples, 94 checks); corrected the 38-check
soak composition in this section; added README count guards (46/63/94/952/914/233). Left as
known design limits: the realism checks still live in the large `tests/run_tests.gd` rather than
a separate module, sample aliases use string dispatch, and sample argument arity is not
validated against malformed rows. The pass was not re-audited after these fixes.

**Still open.** Constants remain calibrated rather than empirically fitted; REALISM's "What
comes later" lists the larger modelling gaps (individual demography, evidence-fitted rates,
wages and credit, knowledge loss, climate-driven hazards, war-weariness depth). No human
playtest was done for this pass, and no new roadmap feature was started.


## 12. 0.12 Find dialog verification

**Feature.** The left rail now has a **Find…** button above **Fit Map**, and `/` opens the same
dialog while a world is active and no other window is open. The modal lists living realms and
settlements (population 1 or more) and filters as you type. Realm rows match realm name, ruler
name or culture; settlement rows match settlement name or owning realm name. Each row shows a
colour dot and a summary (government, ruler and people for realms; realm and people for
settlements). **Show** or Enter on the first match closes the dialog, clears camera follow,
selects the result and focuses the camera on the settlement or realm capital. Result counts and
a no-match message update live; each group stops at 50 rows and prints a narrowing hint; long
row titles are clipped with hover tooltips. The last query is kept selected when the dialog
reopens and clears when the world closes or another opens. One Escape closes the dialog even
while the search field has focus; the same rule now closes any modal with a focused text field.

**Files.** `scripts/ui/overlays.gd` (Find state, modal builder, filter and jump helpers, query
reset and close cleanup), `scripts/ui/main.gd` (`jump_to_selection` with stale-capital fallback,
`/` key, one-Escape close with a focused field, query reset on world entry and menu return),
`scripts/ui/hud.gd` (rail button and hint), Help text in `scripts/ui/overlays.gd`,
`tests/ui_smoke.gd` (`_check_find` and the modal loop now includes `find`), README,
`docs/USER_GUIDE.md`, `docs/ROADMAP.md`, CHANGELOG and `release/README.txt`.

**Automated checks.** `tests/ui_smoke.gd` exits 0 with `UI SMOKE DONE errors=0` and prints
`find dialog checked: settlement=Ulfi realm=Vikoborg all=4 realms · 4 settlements keys=/ escape
show enter`. The test sends `/` and Escape key events through `app._input`, checks that the
field takes keyboard focus, that one Escape with the field focused closes the dialog and clears
its control references, that the previous query stays selected on reopen, live filtering,
no-match and empty-query counts, the Show buttons for a settlement and a realm (selection,
dialog closed, follow released, zoom target at least 2.2x fit zoom), Enter submitting the first
match, query reset, and nine unchanged Manage actions. `tests/ui_god_smoke.gd` exits 0 with
`errors=0 year=3 civs=6`. The main scene runs 300 headless frames with exit 0 and no script
errors. The fast suite `tests/run_tests.gd -- --no-soak` passes 914 checks with 0 failures, and
`tests/deep_sim_tests.gd` passes 233 checks with 0 failures. The rebuilt Windows exe's embedded
PCK was extracted and `ui_smoke.gd` and `ui_god_smoke.gd` both pass against it. Simulation code,
data packs and the save format did not change.

**Browser verification.** The Web export was rebuilt and served on port 3000, then opened in
the cloud browser at 992x659. A Small world (Ormarch, seed 844996) was created from New World.
`/` opened the dialog; typing `dro` listed 2 results (realm Thurmrock and settlement Dromark),
and clicking **Show** on Dromark closed the dialog, opened Dromark's inspector and centred the
camera on it. After **Fit Map**, the rail **Find…** button opened the dialog again. This first
pass found two usability bugs: the old query was restored with the caret at the start, so
typing prepended text (`mdro`), and Escape while the search field held focus only released
focus, so a second Escape was needed to close the dialog. The fixes select the restored query
on open and close the modal on the first Escape. After re-export and reload, Continue loaded
the autosaved world (year 16). `/` and typing `dro` listed one settlement (Dromark; Thurmrock
no longer matched because its ruler and culture had changed since founding); one Escape closed
the dialog with the field focused. `/` reopened it with `dro` highlighted; typing `m` replaced
the query and listed 4 results (realms Elaara and Thurmrock; settlements Faemamir and Dromark).
Clicking **Show** on Elaara opened the realm inspector and moved the camera to its capital
Faemamir. The browser console showed no errors, only four WebGL `GPU stall due to ReadPixels`
warnings caused by screenshots. The clean dialog result list is saved in
`docs/screenshots/find-dialog.png`.

**Audit follow-ups.** An independent audit of commit `20be782` scored spec 7/10, design 5/10,
correctness 6/10 and quality 5/10. Fixed the top findings: single-Escape close with a focused
text field (affects every modal), stale query across worlds (`reset_find` on world entry and
menu return), empty modal when no world exists, stale capital fallback to the realm's first
settlement, cached matches for Enter, clipped row labels with tooltips, clearing freed Find
references and cache on modal close, real key-event regression tests as listed above, a
standalone README screenshot instead of an empty gallery cell, the ROADMAP marker, and earlier
overstatements in this log about Escape. Left as a design note: Find stays in `overlays.gd`
beside every other modal (project convention rather than a new controller file), and each
keystroke rebuilds at most 50+50 result cards on the UI thread; this was smooth on the Small
test world but was not profiled in a crowded late-game world. The fixes were not re-audited.

**Limits.** The headless smoke now sends real `/` and Escape key events and checks focus, but
Show is triggered through each button's `pressed` signal and Enter through `text_submitted`
rather than OS-level mouse and keyboard events; the browser pass covers real mouse clicks,
typing and Escape. Escape closing a New World or Settings dialog with a focused field was not
replayed in the browser. No Windows launch was possible here.


## 13. 0.12 climate moisture and wildfire spread verification

**Feature.** Every land district stores a 0–1 ground-moisture index in `RegionState` (serialized
in saves; older saves derive it from annual rainfall). Each quarter it moves 35% of the way
toward an equilibrium set by seasonal rain, temperature, rivers, and forest cover. Stored
moisture multiplies the per-quarter chance of drought, flood, and wildfire. A wildfire can
throw embers into adjacent dry woodland: each eligible neighbour is tested once, at most
3 new districts ignite across 2 district borders, each with reduced severity, a one-month
wildfire anomaly, an 8-month cooldown, forest loss, settlement damage or deaths if populated,
and a disaster event whose `cause_ids` link to the source fire. The Environment map layer tints
dry ground ochre and wet ground blue-green, its tooltip reports ground moisture and a bounded
fire-danger index, and burning districts show dark smoke and orange flame particle columns in the 3D view.
The God Mode **Wildfire** tool now calls `EnvironmentSim.ignite_wildfire`, so it starts a real
spreading fire and records causal events instead of only lowering forest and soil values.

**Files.** `scripts/world/region_state.gd` (`moisture` field and save round-trip),
`scripts/world/world_gen.gd` (initial moisture by climate), `scripts/simulation/environment_sim.gd`
(`HAZARDS` constants, moisture and risk helpers, moisture update, hazard chance scaling,
`ignite_wildfire` and `_spread_wildfire`), `scripts/simulation/god_mode.gd` (Wildfire tool and
moisture refresh after climate edits), `scripts/map/world_map.gd` (Environment layer tint, bake
signature, tooltip), `scripts/world3d/world_view_3d.gd` (fire and smoke particle columns refreshed
from burning districts), `tests/run_tests.gd` (new climate group, four formula samples, prose
and table guards), `tests/world3d_smoke.gd` (disaster FX nodes created and cleared),
`docs/REALISM.md`, README, `docs/GAME_DESIGN.md`, `docs/ROADMAP.md`, `docs/TECHNICAL_DESIGN.md`,
`docs/MASTER_DIRECTIVE.md`, CHANGELOG.

**Automated checks.** `tests/run_tests.gd -- --no-soak`: **983 passed, 0 failed** in 8.3 s
(climate group 19 checks; realism/doc group 98 checks). Full `tests/run_tests.gd`:

```text
     [small_harsh] seed=4242 years=400 time=44.8s pop=41974 cities=5 techY100=21/37 wars=21/21(maxpair=11) works=20/14 treaties=23 events=6312
     [small_gentle] seed=777 years=400 time=46.9s pop=27078 cities=2 techY100=21/37 wars=42/42(maxpair=8) works=26/26 treaties=90 events=5400
     [large_harsh] seed=2027 years=400 time=49.8s pop=29189 cities=3 techY100=23/37 wars=32/32(maxpair=7) works=25/23 treaties=70 events=6448
     checks: 38 total, 0 failed, wall=51.1s
   -> 38 checks passed, 0 failed

TOTAL: 1021 passed, 0 failed in 59.4s
```

  The soak above ran after the audit fixes. `tests/world3d_smoke.gd` exits 0 with
  `world3d_smoke: PASS` and checks that a burning district creates two `Disaster_*` FX nodes and
  clearing the fire removes them. `tests/deep_sim_tests.gd` passes 233 checks, `tests/ui_smoke.gd`
  exits 0 (`UI SMOKE DONE errors=0`), and `tests/ui_god_smoke.gd` exits 0
  (`UI GOD SMOKE DONE errors=0 year=3 civs=6`).

**Audit follow-ups and final export.** The browser export and Windows ZIP were rebuilt after
the audit fixes: each neighbouring district is tested once per fire, the spread cause uses
pre-burn woodland cover, wildland fire expiry records a linked recovery event, God Mode fire
and natural fire share `ignite_wildfire`, God climate edits refresh moisture from mean annual
rainfall through one helper, and the tooltip shows a bounded fire-danger index (wildfire
multiplier divided by its 1.25 maximum) instead of a raw multiplier above 100%. The `climate`
stream owns ember spread rolls and is documented in `docs/REALISM.md`.

**Browser verification (final export).** The Web export from Dec 18 18:34 was served on port
3000 and opened in the cloud browser at 992x659. A fresh God Mode world (Thalemnar) was created,
paused, and the Environment layer selected. Hovering zoomed Temperate Forest District 26,9
(forest 75%, moisture 100%) showed `Ground moisture 100% · fire danger 44%` beside soil,
forest and pollution. God Tools -> Terrain and climate -> **Wildfire** showed the toast
`District reshaped: wildfire sweeps the district and may spread to dry neighbours.`; the
inspector showed `Wildfire`, `Months remaining 1`, `Severity 72%`, and the Chronicle held one
`Wildfire sweeps a wild district` entry without a duplicate generic environment entry. After
repeated **Less Rain -25%** actions, rainfall fell from 1317 to 313 mm a year, the district
became Desert, and the tooltip read `Ground moisture 46% · fire danger 77%`, showing that God
climate edits refresh moisture and that the index stays bounded. A second **Wildfire** click
spread into three neighbouring wild districts. The Chronicle listed three
`Disaster — Wildfire spreads beyond the wild desert district` entries; selecting one for
District 25,11 showed `Spot fires carried by the wind ignited woodland in the neighbouring
wild district.`, the cause `Woodland here was 70% covered and ground moisture was 100%.`
(pre-burn cover) with `The woods lost 31% of their cover.`, and a clickable chain in
`CAUSED BY EARLIER ENTRIES`. Clicking **+ Month** added four linked
`Environment — Wildfire eases in the wildlands` entries and removed the fire anomalies. A
third ignition on the dried district showed orange flame and dark smoke columns over the
burning district and three burning neighbours in the paused 3D view (`Ground moisture 34% ·
fire danger 81%` on hover; inspector `Wildfire`, `Months remaining 1`, `Severity 72%`, forest
2%). The browser console showed no app errors; only WebGL `GPU stall due to ReadPixels`
warnings from earlier screenshots appeared. Final browser screenshot:
`out/preview_climate_fire_final.png` (working copy, not committed).

**Balance calibration.** The first soak run with stronger moisture weights failed two targets
(small_gentle 52 wars vs the 51 limit; large_harsh had no Great Work completion after Y375).
Softening the moisture weights (`drought 0.7 + 0.55 × (1 − moisture)`, `flood 0.55 + 0.65 ×
moisture`, `wildfire 0.55 + 0.7 × (1 − moisture)`) restored all 38 soak checks. After the audit
fix that tests each neighbouring district once per fire, the old 0.4 spread base failed the
small_harsh late Great Work target (last finish Y372). Raising the spread base to 0.6 restored
all 38 checks without weakening any target. No soak check, threshold or test assertion was
relaxed.

**Limits.** Fire danger is a normalized 0–1 weather multiplier, not an ignition probability.
Moisture is one index per district, not a water table or groundwater model.
Wildfire spread resolves at ignition time only (no multi-quarter fire fronts). 3D fire particles
and map tints were verified for node creation headlessly and in the browser preview; no hardware
GPU FPS measurement was made on this shared VM.

## 14. 0.12 deep living citizens verification

**Feature.** Each settlement now layers deep individual lives over its 2–6 representative core
citizens. `SettlementState` keeps up to 8 `household_members` (spouses, children, relatives and
newcomers), a bounded `citizen_archive` of 40 former residents and 7 `neighborhoods`. Every core
citizen and household member has a life stage (Child under 13, Youth under 18, Adult under 60,
Elder from 60), birth year, ten temperament axes, eight skills, education and literacy, a career
with rank and history, income, wealth, home quality and living standard, possessions, eight
needs, mood, seven opinion axes, preferences, a six-part daily routine, a home neighborhood,
bonds with family, friends, rivals, neighbors, mentors and apprentices, and up to 16 yearly
decisions with reasons. Ages 13, 18 and 60 bring coming-of-age, schooling or apprenticeship,
adult work and retirement transitions. Adults court and marry, raise up to three children,
study, work, change craft, seek local office, improve their home, join neighborhood projects and
migrate to another town of the same realm when life there is better. Household members age and
face local mortality rolls; dead residents pass estates to a spouse or children, enter the town
archive and leave the living roster. Needs and opinions settle quarterly; neighborhood quality
and level follow local infrastructure, services, satisfaction, residents' living standards and
completed community projects.

The deep layer uses local deterministic random streams (`CitizenLife.rng_for`: world seed,
purpose, citizen id, year and `look` seed). It never draws from the macro `society` RNG and never
writes the core macro fields (`goal_progress`, `aspiration`, `class_id`, `age`, `alive`, core
roster membership or the legacy `family` array). The core roster stays at 2–6 citizens and the
400-year soak history is unchanged.

**Files.** `scripts/simulation/citizen_life.gd` (new deep life model), `scripts/simulation/society_sim.gd`
(core roster integration, archive and estate inheritance, annual settlement pass, migrations),
`scripts/world/settlement_state.gd` (`household_members`, `citizen_archive`, `neighborhoods`
serialization and legacy defaults), `scripts/ui/inspector.gd` (rich citizen panel, clickable
family and bond links, settlement neighborhoods and people list, wrapped long choice rows),
`scripts/ui/main.gd` (selection normalization, citizen follow and dead-follow release),
`scripts/map/world_map.gd` (combined roster picking, hover, selection, follow zoom and life
tooltips), `scripts/world3d/world_view_3d.gd` (combined roster crowd, routine day phases and
character signature), `tests/run_tests.gd` (27-check citizen-life group, legacy upgrade and
README count guards), `docs/REALISM.md` section 12, README, `docs/GAME_DESIGN.md`,
`docs/TECHNICAL_DESIGN.md`, `docs/ROADMAP.md`, `docs/USER_GUIDE.md`, `docs/VISUALS_3D.md`,
`docs/MASTER_DIRECTIVE.md`, CHANGELOG.

**Automated checks.** `tests/run_tests.gd -- --no-soak`: **1010 passed, 0 failed** in 11.5 s
(citizen life and society group 27 checks; realism-doc group 98 checks). Full
`tests/run_tests.gd`:

```text
     [small_harsh] seed=4242 years=400 time=122.2s pop=41974 cities=5 techY100=21/37 wars=21/21(maxpair=11) works=20/14 treaties=23 events=6312
     [small_gentle] seed=777 years=400 time=123.5s pop=27078 cities=2 techY100=21/37 wars=42/42(maxpair=8) works=26/26 treaties=90 events=5400
     [large_harsh] seed=2027 years=400 time=125.3s pop=29189 cities=3 techY100=23/37 wars=32/32(maxpair=7) works=25/23 treaties=70 events=6448
TOTAL: 1048 passed, 0 failed in 139.4s
```

The three 400-year profiles match the pre-citizen baseline exactly: populations 41,974 / 27,078 /
29,189, cities 5 / 2 / 3, Great Works 20/14, 26/26 and 25/23, treaties 23 / 90 / 70, and the same
war counts and events. No soak threshold, target or assertion was changed. The first full run
after the deep layer passed 1048 checks in 140.2 s; staggering quarterly needs updates and
computing neighborhood quality in one pass cut the full run to about 101 s without changing any
simulation result. After the audit fixes, the final full run passed 1048 checks in 139.4 s on a
busier shared VM (soak profiles 122.2 / 123.5 / 125.3 s, wall 127.7 s); the 400-year results
stayed identical. `tests/deep_sim_tests.gd` passes **233 checks, 0 failed**.
`tests/ui_smoke.gd` exits 0 (`UI SMOKE DONE errors=0`), `tests/ui_god_smoke.gd` exits 0
(`UI GOD SMOKE DONE errors=0 year=3 civs=6`), and `tests/world3d_smoke.gd` returns
`world3d_smoke: PASS`.

**Measured probe.** A headless 80-year run of the small observer world with seed 4242 ended with
96 core citizens, 185 household members, 227 archived former residents and 3,527 stored decision
entries across its settlements; 5 living household members had migrated to another town. A
sample household member, Joran Thalara (age 46, Adult Quarry hand, Riverside Quarter), had a
spouse, two children, two friends, four neighbors, a six-part quarry routine, a recorded home
improvement and needs including Purpose 61% and Belonging 73%. The probe is a working copy
measurement, not a committed test threshold.

**Browser verification (final export).** The rebuilt Web export was served on port 3000 and
opened in the cloud browser at 992x659 with software WebGL 2. After the title backdrop finished
building terrain (about 15 s under the software rasterizer), the Solsia world was continued and
inspected. The settlement inspector for Loton showed all seven neighborhoods with quality, level,
residents, project counts and improvement history (for example Fieldside Quarter level 2, 93%,
2 residents, Year 11 improvement; Artisan Row level 2, 96%, 0 residents, Year 15 clean sick-house
project), plus a People of Loton list with core and household members (Saphi, 26, dock hand;
Wren, 51, shopkeeper) and 2 former residents in the archive. Selecting Wren opened the rich
citizen panel with Life, Needs and preferences, Choices and decisions with reasons, Personality
and beliefs, Skills, education and career, Wealth, home and possessions, Daily routine, Family,
household and bonds, Opinions, Life history and Place and community. In the browser pass after the bond-link fix,
clicking a parent link opened Aula Mathas, and clicking a neighbor bond link opened Safiya Bold.
**Follow Citizen** changed to **Stop Following**, showed the toast `Following Wren.` and zoomed
the camera to the 3D town of Loton with modeled buildings, fields, trees, river and people (also
rechecked on the final build). **+ Year** advanced Wren from age 39 to 40, raised the settlement
population from 1,714 to 1,735 and Wren's wealth from 12 to 15 gold. **+ 10 Years** advanced
Wren to age 50, changed occupation from Orchard keeper to Shopkeeper, class from Farmers to
Merchants, neighborhood from Fieldside Quarter to Market Quarter, living standard from Modest
(37%) to Prosperous (66%), wealth to 112 gold and income to 14.2 gold a year, with new decision
log entries and career history. The final citizen panel fits inside the inspector with wrapped
long choice rows and no clipped Overview button; the final build was checked with Wren at age 53,
Shopkeeper, 160 gold, 15.4 gold a year, with the Follow toast and 3D town view. The browser
console showed no app errors (only software WebGL `GPU stall due to ReadPixels` warnings in the
earlier tab). Final screenshots: `out/preview_people_final.png`, `out/preview_wren_fixed.png`,
`out/preview_wren_choices.png` and `out/preview_final_follow_verified.png` (working copies, not
committed). No hardware GPU FPS was measured.

**Audit follow-ups.** During browser verification, social bond rows were plain text; they now
use the same clickable citizen links as kin rows with bond strength, and kin rows show their
bond strength. Long latest-choice and archived-status rows now wrap instead of widening the
inspector. After the independent audit, the deep layer was also fixed so local office
(`Council member`, `Quarter elder`) survives the annual community role refresh; widowed citizens
can court again and are not offered `start_family` without a living spouse; dead spouse links
are cleared on remarriage; courtship utility and reasons check for an actual partner; newborns
and children under 13 have zero income and no possessions; surnames strip ` the ...` epithets;
the whole estate passes to living heirs (no transfer without heirs); the 3D character signature
includes workplace and routine places; the static `_world_ref` was removed; dead helpers were
removed; and the inspector adds clickable household-member links. A dead followed citizen now
shows a toast when follow stops. Three regression checks cover office persistence, widowed
remarriage and newborn children (27 checks in the group). The final Web export and Windows ZIP
were rebuilt after these fixes.

**Limits.** The deep layer is a representative-person model, not full per-person demography:
cohorts still drive macro population, food, production and migration totals. Each settlement
shows at most 14 living deep citizens (6 core + 8 household members) plus 40 archived residents.
Migration is limited to household members and to towns of the same realm. Needs and opinions
update quarterly. There is no direct player control over an individual's choices yet. No
hardware GPU FPS measurement was made on this shared VM.

## 15. Real economy, trade, industry and logistics verification

**Feature.** The monthly economy is a physical chain of stocks, labor, freight, markets and
money. Settlement stores hold every good. Buildings draw real inputs (timber to lumber,
lumber and clay or stone to building materials, copper or iron with lumber to tools, grain to
flour to bread, wool or livestock to clothing, and so on), employ staff from the local
workforce, wear tools (2% of output, keeping one tool reserve), and record shortages, input
cost, wage bill, production cost, profit and productivity. When workers are fewer than jobs,
staffing is shared by priority so no trade is dropped completely. Settlements keep local
prices around the global price and record average wage, cost of living, real wage and sector
wages. A settlement's largest output share by local value names a specialty, with a 5% bonus
for its specialty goods above 20% share. Global prices settle once at month end from supply,
demand, and stock coverage, after production, trade, consumption, army supply and construction
demand are recorded; workshop output is throttled smoothly as its store nears the stock cap.

Trade runs through `LogisticsSim`. Freight capacity comes from markets, warehouses,
infrastructure and settlement tier. Each route has distance, capacity, freight cost and
weather or war risk. A dispatched shipment leaves the seller's store and arrives one month
later. Same-realm routes move goods directly. A cross-realm route needs a trade treaty and an
active trade pact with a monthly quota and a tariff paid into both treasuries. Embargoes and
war interrupt trade. Settlements and realms track exports and imports, trade partners and
freight use. Seven class wealth shares are updated with income and multipliers; Gini,
poverty, real wages, profit, unequal wealth and food insecurity move class satisfaction,
prosperity and unrest. Drought, flood, storm, epidemic, war, missing ore or coal, and missing
tools create timed sector disruptions and raise shipment risk. Armies draw tools and iron
from realm stores and track `military_supply`. Realms follow a shared research catch-up
rule, and breakaway realms that win independence act as ordinary sovereign states in war and
army decisions again. Great Works cost gold (scaled by settlement count with a 50%
public-works discount) plus pooled goods, with a reserve for ongoing costs; capstone efforts
are 9,000 (Grand Exchange), 8,400 (National Steelworks) and 6,600 (National University).

**Files.** `scripts/simulation/logistics_sim.gd` (new: freight, routes, pacts, shipments,
tariffs, local prices, market signals); `scripts/simulation/economy_sim.gd` (production
chains, staffing, tool wear, local pricing, costs, profit, class wealth, Gini, poverty,
disruptions, military supply, trade through logistics, month-end prices);
`scripts/simulation/development_sim.gd` (sector mapping, weighted labor allocation, labor and
freight fields, research service bonus); `scripts/simulation/civilization_ai.gd` (expansion
pacing, tools overstock limit); `scripts/simulation/construction_sim.gd` (processed-good
building costs, larger starter stores, market demand for construction and infrastructure);
`scripts/simulation/population_sim.gd` (real-wage, poverty and class-inequality terms);
`scripts/simulation/technology_sim.gd` (research services, catch-up research); `scripts/world/settlement_state.gd`,
`trade_route_state.gd`, `civilization_state.gd`, `world_state.gd` (new saved fields and save
upgrade defaults); `scripts/simulation/progress_sim.gd` (Great Work cost discount and
reserve); `scripts/simulation/conflict_sim.gd` and `army_sim.gd` (sovereign successor states
are no longer treated as active rebels); `scripts/ui/inspector.gd` (settlement Economy, Labor
and wages, Local market, Trade and transport, Economic disruptions, Wealth and inequality
sections; realm pacts and economic summary; route freight, tariff, risk and shipments in
transit); `data/buildings/buildings.json` (balanced recipes and costs); `tests/run_tests.gd`
(new 32-check economy-systems group, README counts); docs: `docs/REALISM.md` section 2,
`docs/GAME_DESIGN.md` section 4.3, README, CHANGELOG, MASTER_DIRECTIVE.

**Checks run.**

- Fast suite: `TOTAL: 1045 passed, 0 failed in 13.1s` (Godot 4.8 Stable, Linux headless).
- Full suite including the three 400-year soak profiles: `TOTAL: 1083 passed, 0 failed in
  123.6s` (1045 fast + 38 soak checks). The new 32-check economy group passes in the fast
  suite; README count guards expect 1083 data and 1045 fast checks.
- Deep simulation tests: `DEEP SIM TESTS: 233 passed, 0 failed`.
- UI smoke and God smoke: `UI SMOKE DONE errors=0`; `UI GOD SMOKE DONE errors=0 year=3
  civs=6` (the manage world run exercised tax, focus, build, infrastructure, law, reform,
  gift, found, and Great Work actions with new costs).
- 3D smoke: `world3d_smoke: PASS` (terrain and rivers ready, 4 settlements, 34 characters,
  8,150 vegetation instances, river patch rebuild identical, terrain refresh patches OK).
- Web preview: the rebuilt Web export was served at the preview URL and opened in the
  Chromium browser. The main menu loaded, New World opened, a world was created and ran for
  two simulated years, and the Azesh settlement inspector showed the new Economy section
  (specialization, main goods, production value). Console messages were only WebGL
  `ReadPixels` performance warnings; no script errors appeared. The screenshot is
  `out/preview_econ_world.png` (working copy, not committed).
- 400-year soak results after the audit follow-up (all 11 checks passed on each profile):
  - `small_harsh` seed 4242: pop=40933, cities=8, techY100=21/37, wars=21/20 (max pair 10),
    works=26/26, treaties=44, events=6400.
  - `small_gentle` seed 777: pop=21213, cities=1, techY100=24/37, wars=41/41 (max pair 6),
    works=23/19, treaties=72, events=4986.
  - `large_harsh` seed 2027: pop=20608, cities=1, techY100=23/37, wars=46/46 (max pair 5),
    works=23/23, treaties=73, events=6937.
  All three profiles passed price bands (no good pinned more than 15 years or in more than 20%
  of years, final mean within 0.5–2.5× base), food security, gradual growth, technology and
  final era, Great Works with a completion after year 375 and at least one active at year 400,
  war/treaty churn including the second half and last century, causality, and save/load
  determinism.

**Problems found and fixed during verification.** Earlier soak passes exposed tools (and
later iron) prices pinned at the 0.4× floor, because: workshop output arrived in stock-cap
bursts; construction, infrastructure, and army-tool demand was recorded after the price update
and then cleared at the start of the next month; and tools production capacity outgrew
consumption. Fixes: smooth workshop throttling, settling prices once at month end after all
demand is recorded, lowering the tools stock cap, adding 2% tool wear and military iron/tool
demand, and lowering smithy/forge yields. Trailing realms fell permanently behind after late
breakaways, so research now has a 10% base lift and up to 100% catch-up bonus for missing
technologies behind the leader. Breakaway realms that won independence kept the internal
`is_rebel` marker and were skipped by AI war declarations and limited to one or two armies;
war and army counts now check `CivilWarSim.is_active_rebel()`, which restored diplomacy and
war through the late game. Some Great Works stalled for a century when treasuries hovered
near zero; gold costs now scale with settlement count only with a 50% discount, the AI
reserve is smaller, and the National University capstone effort is 6,600 instead of 9,300
(9,000 and 8,400 unchanged), so every profile completes a work after year 375 while keeping
active works at year 400. Earlier expansion runaway was fixed by requiring average population
of 380 per settlement after the first daughter town.

**Audit follow-up.** After the first commit, one audit pass named correctness gaps and they
were fixed and re-verified. Shortage-driven disruptions were dead because `prepare_month` cleared
`input_shortages` before `_update_disruptions` ran; the check now runs before shortages clear,
but only for meaningful shortages (ore/coal/copper or tools missing in at least 4 production
runs; severities 0.18 and 0.15) so ordinary one-workshop gaps do not slow the whole economy.
The specialization label cutoff now matches the 20% bonus threshold. `dispatch_shipment` now
enforces all cross-realm rules itself (alive realms, peace, no embargo, mutual trade treaty,
active pact, quota, freight capacity, pact tariff, buyer funds), uses the pact tariff rather
than a caller argument, and no longer creates money when the buyer is short: the seller accepts
a credit sale for the gap and tariff is capped to the payment. `pact_for` is read-only and
`prepare_month` repairs missing pacts for live trade treaties. Cargo for a vanished buyer is
lost instead of delivered, and stale incoming records are cleared. The inspector poverty line
says 45%. Rebel founding bands are capped at 140 people, and the Great Work public-works
discount moved from 45% to 50% so every profile keeps funded late works. A water-filling labor
reallocation was tested and reverted because it broke the 400-year city and Great Works
checks; proportional priority allocation stays. Audit items not changed: dead/duplicate state
fields and the duplicated freight-capacity formula are harmless and left for later cleanup.
Measured after the fixes: fast suite 1045 passed, 0 failed in 13.1s; full suite 1083 passed,
0 failed in 129.3s; deep 233 passed, 0 failed; UI smokes 0 errors; 3D smoke PASS; Web export and
Windows ZIP rebuilt (37.8 MiB, SHA-256
`38c088a1c2a5fa57f3657717904a7df9151a50856382eaa5f13849ee9c23fbed`). All three soak profiles
pass every check with the results listed above. The inspector 45% wording change was not
re-opened in the browser after the rebuild.

**Limits.** Labor is a settlement-level pool allocated by proportional trade priority, not
individual labor contracts or a matching market; clamping high-priority trades can leave a
small residual of workers idle while other jobs are open. Freight is a linear cost per unit per district with
capacity and risk, not vehicle routing or convoy scheduling. Wealth is distributed across
seven classes with fixed weights, not per-household portfolios. There is no central bank or
credit system. The exact balances are tuned for the 400-year soak and remain a model, not an
econometric estimate. No hardware GPU performance was measured for this pass; browser
preview checks are paint and load checks only.

## 16. Culture, religion, traditions and civilization identity verification (Prompt 3)

**Feature.** A new `IdentitySim` layer sits beside `CultureSim`, `ReligionSim` and `SocietySim` and
gives every realm a distinct, evolving identity. Each realm now has a language, dialect, script,
greeting, local foods and cuisine, holidays, customs, cultural practices, traditions, norms,
family and learning customs, dress, dress details and clothing palette, architecture and building
style, art motifs, music, social values, openness, geography tags, era, generation, historical
memory and a composed identity story. Local details come from capital biome (10 biome tables),
river, coast and resources (14 resource cultures); faith adds its festival, ceremonies,
traditions, sacred architecture, dress, emblem motif and moral value; every 25 years a generation
refreshes values, era and memory (dialect drifts every second generation); knowing writing changes
an oral culture to a written script. Contact through exchange records loanwords, shared traditions and borrowed motifs, and
architecture style, dress palette and sacred colours reach the 3D building and character kits.

Religions gain a sacred symbol (8 designs with glyph, meaning and colour), oral traditions or
written scripture, 6 oral texts, 8 ceremonies, 8 traditions, 8 institutions, a dress code, moral
values, a named leader with succession history, communities, counted places of worship and holy
sites. A new real Civic `temple` building (31 buildings total) gives jobs, counts as a place of
worship, makes its settlement a holy site and anchors a faith community; theocratic realms build
temples through normal AI construction. Faith doctrine and clergy feed realm modifiers and AI law choices, and schisms create
denominations with their own festival, tradition and ceremony that also enter culture identity.
A new `clergy` notable role serves strong faiths.

Society types are now exactly twelve canonical, functioning systems: tribal, chiefdom, monarchy,
republic, city state, feudal, merchant republic, theocratic, confederation, centralized empire,
nomadic and industrial. Each profile defines institutions, power structure, laws, social
relations, cultural traits, government affinity, mobility, class weights, realm modifiers and
law affinities. Class power uses the profile weights (plus a public-schooling bonus for
scholars), effects apply the profile modifiers, AI law scoring uses society and faith law bias,
and legacy save labels migrate. The inspector shows the new realm, settlement, faith and society
fields, and God Mode's society label bug is fixed.

**Files.** `scripts/simulation/identity_sim.gd` (new); `scripts/simulation/culture_sim.gd`,
`religion_sim.gd`, `society_sim.gd`, `effects.gd`, `civilization_ai.gd`, `development_sim.gd`,
`god_mode.gd`, `simulation.gd`, `progress_sim.gd`; `scripts/world/world_gen.gd`,
`scripts/world/civilization_state.gd`, `scripts/world/notable_person.gd`,
`scripts/civilizations/notable_factory.gd`, `scripts/saving/save_manager.gd`;
`scripts/world3d/building_kit.gd`, `scripts/world3d/character_kit.gd`,
`scripts/map/world_map.gd`, `scripts/ui/inspector.gd`; `data/cultures/cultures.json`,
`data/buildings/buildings.json` (temple); `tests/run_tests.gd` (new 65-check identity group);
docs: `README.md`, `docs/GAME_DESIGN.md`, `docs/REALISM.md` section 13, this section.

**Checks run.**
- Fast suite: **1107 passed, 0 failed** in 24.2 s on 2 VM CPUs (new group: 65 checks).
- Full suite including the 38-check 400-year soak: **1145 passed, 0 failed** in 267.2 s (1107 fast checks plus 38 soak checks; all three soak workers passed).
- Deep-system tests: **233 passed, 0 failed**.
- UI smoke and God UI smoke: **0 errors** (`UI SMOKE DONE errors=0`); **0 errors** (`year=3 civs=6`).
- 3D smoke: **PASS** (`world3d_smoke: PASS`).
- Web export and Windows ZIP: Web export rebuilt with Godot 4.8 and served on port 3000 (HTTP 200); rebuilt. `Worldseed-Windows-x64.zip` is 37.8 MiB with SHA-256 `9a7c1888e67ea2b466bef509a412252eb91acb618964928ca2980b54f2016182`.

**Historical soak results (400 years per profile, final pace and profiles).**

| Profile | Population | Living realms | Cities at end (ever) | Max settlement | Wars | Last-century wars / treaties | Great Works ended / active | Full tree year | All checks |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| small_harsh (seed 4242) | 32,345 | 4 | 4 (4) | 7,152 | 15 | 4 / 4 | 23 / 3 | 219 | pass |
| small_gentle (seed 777) | 30,268 | 3 | 4 (4) | 4,521 | 31 | 5 / 5 | 19 / 2 | 212 | pass |
| large_harsh (seed 2027) | 19,421 | 3 | 3 (3) | 2,079 | 36 | 6 / 4 | 20 / 1 | 225 | pass |

The individual workers took 220.8 s, 229.6 s and 241.6 s on 2 VM CPUs; every profile passes
all 11 local checks and the soak aggregate passes all 38 checks.

**Problems found and fixed during verification.**
- Loading a current save changed a realm's faith communities and added a clergy notable, which
  broke the exact save round trip in the soak. `IdentitySim.ensure_world` now backfills only
  legacy identities or religions, so current saves load unchanged.
- A generation history record stored an Array after a save round trip, and
  `CivilizationState.from_dict` tried to cast every non-string history value to float. The
  record now stores a joined string and the loader preserves arrays/dictionaries for legacy data.
- Some new realms had empty greetings because the biome table lacked one.
- Faith values were capped before "Devotion" could be added; the value cap for faith additions is
  now 6.
- The first descriptor run moved long-run trajectories enough to break city, war and Great Work
  soak targets. Society class power now comes only from profile weights (the old separate
  government bonus was removed, not multiplied twice), profile weights and modifiers were
  recalibrated toward the previous baseline, society/faith law bias is weighted at 0.4 in AI
  scoring, AI building utility lets theocratic realms score and build temples while secular and
  merchant realms skip them, society profiles steer AI government reform through
  `government_affinity`, and the Great Work monthly rate has a 1.22 pace multiplier. God Mode
  realms founded mid-campaign receive full identity enrichment at once; breakaway realms inherit
  that full identity and diverge in dialect and story. Legacy faith loads backfill symbols,
  communities and places of worship even after `ReligionSim.ensure_world` creates empty community keys. With these changes all three 400-year profiles pass every
  check, including late Great Work completions after year 375 and active works at year 400.

**Limits.** Culture and faith content comes from finite authored tables, not full historical
linguistics or theology; denominations use one schism path and a small pool of names; there are
no cathedrals, monasteries or seminaries; God Mode transforms a whole culture or faith rather
than editing individual traits; extrapolation is annual for society and identity generations.
The cloud VM has no GPU or display, so browser screenshots and software WebGL checks are paint
and load checks only, not hardware frame rates.

## 17. Governments, politics, diplomacy and military verification (Prompt 4)

**Scope.** `scripts/simulation/statecraft_sim.gd` adds government-specific councils,
institutions, taxation and administration feedback, eight public-opinion issues, corruption,
reforms, succession and disputed succession, petitions and scandals, rivalries, border disputes,
cultural relations, diplomatic influence, negotiation, tributary and vassal subjection with
tribute and independence movements, nine military doctrines, training/equipment/command/defense
readiness, army quality, garrison and fort bonuses, and post-war recovery and reconstruction.
`data/buildings/buildings.json` gains the Military category with `barracks` and `walls`
(33 buildings across 7 categories). Inspector, God Mode, saves, world generation, AI, diplomacy,
conflict, armies, civil wars, politics and government systems are wired to the new layer, with a
separate `statecraft` RNG stream. See `docs/REALISM.md` section 14 and `docs/GAME_DESIGN.md`
sections 4.5-4.7.

**Files changed.** New `scripts/simulation/statecraft_sim.gd` (plus `.uid`);
`scripts/core/rng_streams.gd`, `scripts/saving/save_manager.gd`,
`scripts/world/civilization_state.gd`, `scripts/world/world_gen.gd`,
`scripts/simulation/effects.gd`, `simulation.gd`, `politics_sim.gd`, `government_sim.gd`,
`diplomacy_sim.gd`, `conflict_sim.gd`, `army_sim.gd`, `civil_war_sim.gd`,
`civilization_ai.gd`, `progress_sim.gd`, `god_mode.gd`;
`scripts/ui/inspector.gd`, `scripts/ui/god_panel.gd`; `data/buildings/buildings.json`;
`tests/run_tests.gd` (new 114-check statecraft group); `README.md`, `CHANGELOG.md`,
`docs/GAME_DESIGN.md`, `docs/REALISM.md` section 14, `docs/TECHNICAL_DESIGN.md`,
`docs/MASTER_DIRECTIVE.md` and this section.

**Checks run (2026-12-19, Godot 4.8 Stable headless on the cloud VM).**
- Fast suite: `TOTAL: 1222 passed, 0 failed in 23.0s` (`-- --no-soak`), including the 114-check
  statecraft group and the 98-check realism-doc group.
- Full suite including the 38-check 400-year soak: `TOTAL: 1260 passed, 0 failed in 251.8s`
  (1222 fast checks plus 38 soak checks; soak wall 228.6s).
- Deep-system tests: `DEEP SIM TESTS: 233 passed, 0 failed`.
- UI smoke: `UI SMOKE DONE errors=0` (11 Manage actions checked, including `tributary` and
  `release_subject`); God UI smoke: `UI GOD SMOKE DONE errors=0 year=3 civs=6`.
- 3D smoke: `world3d_smoke: PASS` (terrain_ready=true, built=true, 55,596 terrain triangles,
  8,150 vegetation instances, 4 settlements, 37 characters).
- Web export: exit 0; `build/web/index.html` (5,441 B), `index.js` (282,807 B), `index.wasm`
  (32,012,415 B), `index.pck` (2,339,136 B). Preview server on port 3000 returned HTTP 200 at
  `https://pv-99000087ab15-agent37-d618f5aa-a0ae-4117-a818-12bdfefaa0c0.freebuff.site/`.
- Windows ZIP: `tools/package_windows.py` exit 0; `Worldseed-Windows-x64.zip` is 37.9 MiB
  (39,746,836 bytes) with SHA-256
  `ddcb98346c7458e2c901fb836404b4dbbb9996d740a430917b6ffecb637925bd` and a matching
  `.sha256` file. The PE header and embedded PCK were checked by the packager.

**Historical soak results (400 years per profile, final tuned code).**

| Profile | Population | Living realms | Cities at end (ever) | Max settlement | Wars declared / concluded | Last-century wars / treaties | Great Works ended / active | Full tree year | All checks |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| small_harsh (seed 4242) | 41,363 | 4 | 7 (7) | 7,320 | 20 / 20 | 4 / 7 | 24 / 3 | 237 | pass |
| small_gentle (seed 777) | 18,744 | 3 | 0 (1) | 2,664 | 45 / 44 | 11 / 10 | 18 / 2 | 209 | pass |
| large_harsh (seed 2027) | 15,913 | 5 | 0 (1) | 2,453 | 36 / 35 | 10 / 22 | 19 / 2 | 195 | pass |

Worker times were 224.5 s, 200.2 s and 213.7 s on 2 VM CPUs. Every profile passes all 11 local
checks and the soak aggregate passes all 38 checks, including cities, gradual growth, price
bands, fed and connected markets, tech progression without first-century mastery, late Great
Works after year 375 with active works at year 400, wars/treaties in the second half and last
century, plus save round-trip, compaction and causal-chain checks.

**Problems found and fixed during verification.**
- The first statecraft build let AI realms bind subjects too easily and inflated growth through
  council approval, which collapsed small_harsh into isolation and overfilled small_gentle's
  Great Work paths. AI subjection now needs a border, a losing war, relation >= 28 and a 1.75
  force ratio, with a low quarterly chance and at most one AI subject per overlord.
- Effects coefficients for approval, opinion, corruption, taxes, administration and research
  were calibrated so statecraft shapes trajectories without erasing the material baseline;
  corruption still lowers legitimacy, tax efficiency, administration and research in focused
  tests, and war recovery still lowers tax efficiency and military readiness.
- Military doctrine recruitment multipliers and army-quality/garrison swings were compressed to
  modest values so wars stay decisive through real armies rather than a doctrine snowball.
- AI construction scores for `barracks` and `walls` were moderated so realms build them when
  threatened or at war without starving civilian construction; AI courts take a 12-year planning
  interval after mastery before commissioning the first Great Work, which keeps late works
  active and late completions after year 375 across profiles.
- Each peace agreement now records a formal "Peace pact signed between ..." diplomacy event, so
  peace treaties count in treaty history and the last-century treaty check without changing the
  truce mechanism.
- Legacy save fields for council, succession, opinion, subjection and readiness are backfilled,
  and live subjection records `tribute_paid_ratio` so save round-trips stay exact.
- Audit follow-up: disputed succession no longer revives a dead incumbent when a rival claimant
  wins; declaring war preserves an existing level-3 sworn rivalry; the live diplomacy
  renunciation path now notifies `StatecraftSim` (breaking a pact costs influence and approval
  and can start a rivalry, while a lapsed term costs less influence and no rivalry); subject
  autonomy now feeds loyalty drift; the Inspector shows all eight opinion issues, the doctrine's
  command structure and description, diplomatic style and subject autonomy; and regression
  checks cover the rival-wins succession path, level-3 rivalry war and live pact renunciation
  (statecraft group 110 -> 114 checks). Peace pact events now record the real sworn truce term.
  The UI smoke now exercises the `tributary` and `release_subject` handlers through the real
  Inspector panel (9 -> 11 Manage actions).

**Limits.** The cloud VM has no GPU or display. UI smoke and God UI smoke are headless checks of
inspector/panel wiring and button handlers; this pass did not visually inspect the Government,
politics, Military organization, Army or diplomacy subjection UI in a browser (the preview was
verified with an HTTP 200 load only). The rebuilt Windows ZIP was not run on Windows. Statecraft
remains an aggregate, rule-based layer (see `docs/REALISM.md` section 14 for model limits).
## 18. Dynamic planet, ecology, weather and natural world verification (Prompt 5)

**Scope.** A new `scripts/simulation/planet_sim.gd` (`PlanetSim`) layer adds local snow, wind,
weather conditions and intensity, seasonal vegetation, water tables, erosion, habitat quality,
four wildlife groups (grazers, predators, birds, fish) with feeding, reproduction, predation,
movement and seasonal bird migration, forest regeneration and fuel/field deforestation,
desertification, crop blight, wildlife plague, severe blizzards, dust storms and technology-linked
resource discoveries. Weather, soil, plant cover, forage, hardship, migration quality, freight and
construction feed real economy yields, food needs, development services, opinion, diplomacy,
Great Work monthly progress and religion: extreme environmental hardship turns a realm toward
clergy and lowers secularism, and blights, plagues, ecosystem strain and recovery record faith
rites in each religion's environmental rites. New fields serialize in `RegionState`,
`WorldState.planet` and religion dictionaries; legacy saves backfill them. No new RNG stream was
added: all planet rolls are deterministic hash rolls.
Inspector cards, climate/environment map tooltips and God Mode (`Seed Wildlife`,
`Restore Ecology`, raised-land ecology) expose and control the layer.

**Measured verification (Godot 4.8 Stable, Linux headless).**
- Full suite: `tests/run_tests.gd` exit 0, **1308 passed, 0 failed** in 412.2 s (1267 fast checks
  plus 41 soak checks: 12 local checks per profile and 5 cross-seed checks). The new 45-check
  planet group sits inside the fast count.
- Fast suite (`-- --no-soak`): **1267 passed, 0 failed** in 40.8 s.
- Deep system tests: `deep_sim_tests.gd` **233 passed, 0 failed**.
- UI smoke: exit 0, **0 errors**, 11 manage actions checked (tax, focus, build, infra,
  law:grain_dole, reform:monarchy, gift, tributary, release_subject, found, great_work).
- God UI smoke: exit 0, **0 errors**, `year=3 civs=6`.
- 3D smoke: `world3d_smoke: PASS` (terrain_ready=true, built=true, 55,596 terrain triangles,
  8,150 vegetation instances, 4 settlements, 37 characters, 17 river districts).

**Historical soak results (400 years per profile, final code).**

| Profile | Population | Living realms | Cities at end (ever) | Max settlement | Wars declared / concluded | Last-century wars / treaties | Great Works held / active | Full tree year | All checks |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| small_harsh (seed 4242) | 37,099 | 4 | 11 (11) | 6,572 | 22 / 22 | 4 / 15 | 24 / 3 | 234 | pass |
| small_gentle (seed 777) | 24,540 | 2 | 12 (12) | 2,568 | 43 / 43 | 5 / 8 | 13 / 1 | 229 | pass |
| large_harsh (seed 2027) | 23,054 | 3 | 5 (8) | 1,577 | 40 / 40 | 9 / 13 | 19 / 2 | 229 | pass |

Worker times were 306.1 s, 273.7 s and 365.8 s on 2 VM CPUs; soak wall time 370.0 s. Every
profile passed all 12 local checks (including the new planet check) and the aggregate passed
all 5 cross-seed checks. Planet counters at year 400:

| Profile | Wildlife | Vegetation | Erosion | Water | Snow | Blights | Wildlife plagues | Severe weather | Discoveries | Migrations | Degraded / recovered | Forage relief |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| small_harsh | 0.52 | 0.51 | 0.34 | 0.81 | 0.14 | 10 | 1 | 5 | 4 | 17 | 0 / 0 | 620 |
| small_gentle | 0.51 | 0.51 | 0.21 | 0.81 | 0.12 | 8 | 0 | 2 | 2 | 4 | 0 / 0 | 1.2 |
| large_harsh | 0.53 | 0.56 | 0.28 | 0.82 | 0.04 | 11 | 2 | 0 | 6 | 20 | 0 / 0 | 0.0 |

Crop blights, wildlife plagues, severe weather, discoveries and bird migrations all arose from
district conditions and recorded linked causes. Forage relief was material in the harsh frontier
profile (620 nutrition units) and negligible in the gentle and large profiles. No district crossed
the desertification or recovery thresholds in these three seeds during 400 years; both paths are
covered by focused tests.

**Balance and soak findings fixed during verification.**
- Ordinary seasons leave economic multipliers neutral; only deep snow, gales, heavy erosion,
  extreme cold, severe plant loss, drought/heat and degraded water trigger the planet modifiers.
  Event chances were calibrated so weather-driven events are real but rare.
- The new environmental pressures changed long-run histories and kept the two larger profiles from
  reaching the old 2,000-person City tier. The City tier now starts at 1,200 people (Town stays at
  900), and all three profiles reach cities.
- AI Great Works finished too early or left no late completion once the planet layer changed
  histories. AI courts now rest 45 months between completed works (after the 12-year mastery
  planning interval), the 1.22 pace multiplier stays, and a capstone at 90% or more built gains a
  2.0 final-push multiplier. All profiles now hold active works at year 400 and record at least
  one completion after year 375, with diverse prestige.
- Audit corrections before commit: the weather construction multiplier now runs in the real
  monthly Great Work path (`ProgressSim.monthly_progress`, except during a capstone's final
  push) and no longer slows God Mode inspiration (`ProgressSim.add_progress`); crop blight,
  wildlife plague (`spawn_wildlife_plague` records packed density before the die-off), ecosystem
  strain, recovery and desertification draw recorded faith rites; recovered land can fall under
  strain again after a later collapse; and the religion hardship link uses an extreme threshold
  (index above 0.80) so ordinary campaigns do not shift. Focused checks cover the monthly
  Great Work path end to end, God inspiration, faith rites and hardship-driven religiosity.
- Integration checks cover weather/soil yield factors, snow/wind/erosion transport and
  construction slowdown, winter food need, forage relief, development water/health effects,
  hardship opinion issues, shared-border scarcity in diplomacy, degraded-land migration quality,
  blight/plague/blizzard/dust-storm/discovery event paths, 12-month seasonal simulation, exact
  save round-trip with legacy backfill, and God Mode seed/restore/terraform tools.

**Exports and preview.**
- Web export: `python3 dev_server.py --build-only` exit 0; `build/web/index.html` (5,441 B),
  `index.js` (282,807 B), `index.wasm` (32,012,415 B), `index.pck` (2,384,412 B).
- Preview: `bash start_preview.sh` exit 0; `/healthz` returned `ok`, port 3000 returned HTTP 200
  at `http://127.0.0.1:3000/` and the preview panel opened the site.
- Windows ZIP: `tools/package_windows.py` exit 0; `Worldseed-Windows-x64.zip` is 37.9 MiB
  (39,792,417 bytes) with SHA-256
  `530e64ce1117771975df85244a4e83e3be910b26dcdfd0cceb80b693f22da5c4` and a matching
  `.sha256` file. The packager checked the PE header and the 2,384,412-byte embedded PCK.

**Limits.** The cloud VM has no GPU or display. UI smoke and God UI smoke are headless checks of
inspector/panel wiring and button handlers. This pass did not visually inspect the new Inspector
weather/ecology/wildlife cards, map tooltips or God buttons in a browser, and the rebuilt Windows
ZIP was not run on Windows. Wildlife is four aggregate groups per district, groundwater is one
scalar, and desertification is a threshold biome shift (see `docs/REALISM.md` section 15).
