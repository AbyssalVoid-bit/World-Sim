# WORLDSEED — Playtesting and Verification Notes

This document records what was actually run and observed during development of 0.9.0, the bugs
those checks found, and what still needs human playtesting.

## 1. Environment

- Godot 4.8 Stable (`Godot_v4.8-stable_linux.x86_64`), headless for tests and export.
- Web export with the no-threads release template, served by `dev_server.py` on port 3000.
- Browser verification in the cloud preview browser (Chromium-based, device pixel ratio 1), using
  screenshots, console/network inspection, synthetic mouse/wheel/keyboard input, and direct
  evaluation. Earlier passes used 1008×659 CSS pixels; the current pass ran at 500×659 CSS pixels
  (narrow layout). No native desktop window and no mobile/touch devices were tested.

## 2. Automated results (final run)

Commands:

```bash
# Full suite, including the 400-year historical soak (~3 minutes)
godot --headless --path . --script res://tests/run_tests.gd

# Fast subset without the soak (~4 seconds)
godot --headless --path . --script res://tests/run_tests.gd -- --no-soak

# Standalone soak with per-profile JSON reports under user://test_soak_results/
godot --headless --path . --script res://tests/soak_test.gd

godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --export-release "Web" build/web/index.html
```

Results:

- **Simulation/data suite (with soak):** `TOTAL: 539 passed, 0 failed in 168.1s` on the test
  machine (501 fast checks plus 38 soak checks; the soak wall time was 164.3 s with three worker
  processes on two cores). The fast subset alone is `TOTAL: 501 passed, 0 failed in 3.8s`.
- **Historical soak:** `38 passed, 0 failed`; worker times were 100.9 s (Small harsh), 138.1 s
  (Small gentle), and 162.9 s (Large harsh).
- **UI smoke:** exit 0, `UI SMOKE DONE errors=0`; isolated test saves; Manage action handlers
  checked: `tax, focus, build, infra, law:grain_dole, reform:monarchy, gift, found, great_work`
  (9 actions).
- **Web export:** exit 0; `index.html`, `index.js` (277 KB), `index.wasm` (about 31 MB), `index.pck`
  (about 1.1 MB) written.
- **Data packs:** all 9 JSON files parse and pass cross-reference validation (including the new
  Great Works pack).
- **Old-save compatibility (final code):** the pre-pass 0.9.0 save (`7c4e202`) loaded and
  continued: `OLD_LOAD_OK year=13 settlements=10 civs=4 events=67` and `OLD_CONTINUE_OK year=18
  settlements=14 alive=4 events=108`. The earlier Year-241 Small world also loaded and continued
  three years (`LONG_LOAD_OK year=241 ... events=2283`, `LONG_CONTINUE_OK year=244 ... events=2325`):
  its two legacy full-tree realms (Zatamba and Zanaek) had no saved Great Works fields, gained a
  mastery event on the first monthly step, and started `grand_trunk_rail` automatically. Neither
  old save was re-loaded in the browser build during this pass: this pass re-checked both headlessly,
  earlier passes verified browser loading of old saves, and this pass covered the browser Load
  modal with the new Large fixture and unit-test legacy path.

### Checks in the suite

| Group | Checks | What it proves |
| --- | --- | --- |
| data packs | 15 | Counts, required fields, resource/building/tech/Great Work/law references, effect keys |
| world generation | 154 | Sizes, neighbours, land share, biomes, coastline, rivers, deposits, capitals, rulers, invariants, determinism, divergence |
| determinism | 6 | Same seed 5 years identical; calendar; settings overrides |
| long-run invariants and events | 28 | 12 years seed 12345 and 10 years seed 777: invariants, event causal contract, techs, routes, treaties, snapshots, speed, powers, roles, manage mode |
| production and prices | 10 | Production occurs; food produced; supply/demand price movement; bounds; trade-partner cache key tracks settlement infrastructure and sea-trade modifiers |
| drought, scarcity, migration | 7 | Drought + empty granaries → lower coverage, food need, satisfaction, stored months; grows a copy of the short-run world until a connected same-realm settlement pair exists, then proves hungry migrants leave for more attractive connected settlements and move real people |
| technology and diffusion | 75 | Tech availability/prerequisites, research accumulation, events, 2+ realms sharing a tech |
| late-game Great Works | 74 | Mastery event once (type, explanation, high importance, named result), lock before mastery, scaled cost and pooled goods, single active project, goals, monthly progress from research/admin, permanent effects and prestige, causal event chains, min-work gates at 2/5/6, Spark of Insight with and without an active work (boost event cited as cause), building-cost discount text, one-year duration wording, completion with a missing or stale start event id (no fake 1-year duration, no dead cause), JSON/save round-trip of active and completed works, and legacy full-tree save opening works lazily |
| politics, laws, reform | 18 | Law toggles/cooldowns/rejection, tax clamping, reform cost/cooldown/event cause |
| diplomacy | 18 | Gifts/cooldowns, reasons, treaty acceptance/duplication/events, embargo block, trade reach rule, invalid kind |
| war and peace | 35 | Declaration, causes, 6 months of battles, invariants, event contract, negotiated peace, 15-year cooldown, growing repeat-pair truce (12 + 4 per prior war, capped at 32), recent own/pair war counts, exact AI score penalties for own and pair wars, 0.38 weariness and cooldown gates, pro-war rationale free of penalty text, a penalty-sentence scanner, and an integrated `ai_quarterly` test where the gates block war and a favorable seeded roll declares with penalty-free causes |
| construction and founding | 21 | Building cost/level/event, infrastructure upgrade, founding site validity, new settlement, ownership, cost, invariants |
| save/load/recovery/rejection | 40 | Exact round-trip, deterministic continuation, metadata, backup recovery, double corruption, newer version, wrong format, truncated, no temp leftovers, autosave, delete, settings round-trip, saved-modifier preservation, and legacy blob-less save loading with rebuilt modifiers |
| historical soak (multi-seed 400y) | 38 | Three 400-year seeded worlds (Small harsh, Small gentle, Large harsh; four realms each): finite/non-negative economy, population and needs; price bands around base values including final-year means; founding bands → towns/cities/metropolises, decline or abandonment, realm survival; gradual growth and migration events; technology progress without first-century completion; Great Works start after mastery, progress, complete across the late game, apply effects/prestige, and reach Age of Great Works with sane saved state; wars declared/concluded with a cap per pair and total, treaties signed in both halves and final century without permanent war or peace, and every declaration event and war record scanned for zero weariness penalty causes; fed settlements with working market chains; growing chronicle with multi-step causal links and reference-safe compaction (including mastery and Great Works event pointers); year-240 save canonical round-trip and identical 20-year continuation |
| UI smoke (separate script) | 0 errors | Main.tscn boots; every menu and in-game modal opens; Steward and Manage worlds start; selection panels render; save/load/delete flow; layers; 9 Manage inspector handlers (tax, research focus, build, infrastructure, law toggle, reform, gift, founding, Great Work start) act on the live world; isolated `user://test_ui_saves` |

Recorded diagnostic lines from the final run (the UI smoke run additionally printed
`manage actions checked (9): tax, focus, build, infra, law:grain_dole, reform:monarchy, gift, found, great_work`):

```
seed 12345 small 12y: alive=4 settlements=4 pop=1168 events=52 techs=9 routes=2 wars=0 years_ms=392
seed 777 small 10y: alive=4 settlements=4 pop=1093 events=48 techs=4 routes=2 wars=0 years_ms=304
drought probe: food_ratio=0.54 food_need=0.54 sat 0.80 -> 0.78
migration probe: Zahar (hungry) moved_out=1.9, destinations grew: Rauora
tech diffusion: 3 technologies known by 2+ realms
war probe: Qezitu vs Zanuzanai battles=2 dead=4 score=-0.46 active=true
     [small_harsh] seed=4242 years=400 time=100.9s pop=53570 cities=8 techY100=21/37 wars=7/7(maxpair=7) works=27/27 treaties=19 events=4161
     [small_gentle] seed=777 years=400 time=138.1s pop=56300 cities=10 techY100=21/37 wars=24/24(maxpair=11) works=40/40 treaties=38 events=3523
     [large_harsh] seed=2027 years=400 time=162.9s pop=55475 cities=7 techY100=23/37 wars=23/23(maxpair=8) works=40/40 treaties=32 events=4761
     checks: 38 total, 0 failed, wall=164.3s
TOTAL: 539 passed, 0 failed in 168.1s
```

### Historical soak results (400 years per profile)

| Profile | Seed / size / rules | Final pop | Largest settlement | Cities (ever) | Tech at Y100 / full tree | Wars declared / concluded | Treaties signed | Events / cause links / chains |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| small_harsh | 4242, Small, land 0.36, volatility 1.4 | 53,570 | 7,301 | 8 | 21/37, first full tree Y206 | 7 / 7 | 19 (8 in force at peak) | 4,161 / 1,513 / 74 two-step, 63 three-step |
| small_gentle | 777, Small, land 0.42, volatility 0.6 | 56,300 | 3,068 | 10 | 21/37, first full tree Y239 | 24 / 24 | 38 (9 in force at peak) | 3,523 / 1,086 / 161 two-step, 133 three-step |
| large_harsh | 2027, Large (50×30), land 0.34, volatility 1.15 | 55,475 | 2,710 | 7 | 23/37, first full tree Y204 | 23 / 23 | 32 (8 in force at peak) | 4,761 / 1,672 / 171 two-step, 144 three-step |

All three profiles kept four realms alive through year 400, stayed within price ratios of 0.42×–3.45× of
base values, had no NaN/infinite/negative stocks, treasury, population or satisfied needs, and ended
with settlements fed (minimum settlement food coverage 1.00, no low-food or low-security streaks,
no unrouted hungry settlements). Each had settlements decline from their peak (8, 12, and 13 settlements
fell to 85% or less of peak; no full abandonment occurred in these three seeds and no abandonment
events were recorded), gradual growth (maximum settlement year-over-year growth 1.03×), migration
events (22, 38 and 36), and at least one war and one treaty in the second half and in the final
century; the longest peace streak was 131 years. On market chains, active route coverage was 75%,
71% and 72% of settlement-years; every settlement kept trade-eligible market access except 9, 9 and
10 single settlement-years (longest gaps 1–2 years, none at the end), while single-settlement realms
operated as local markets for 77, 5 and 30 settlement-years. The profile-0 year-240 save round-tripped
to the same canonical state and its 20-year continuation matched state, world history, events, last
event ID and settlement count exactly; compaction kept valid references (`before=9000 after=6751
new_id=9001`).

Late-game progression after mastery, final values:

| Profile | Tech full Y | Works starts/completions | First start/finish Y | Last finish Y | Completed at end (active) | Realms with works | Final era | Max prestige |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| small_harsh | 206 | 29 / 27 | 206 / 216 | 397 | 27 (2 active) | 3 | Age of Great Works | 87 |
| small_gentle | 239 | 40 / 40 | 239 / 249 | 375 | 40 (0) | 4 | Age of Great Works | 87 |
| large_harsh | 204 | 40 / 40 | 204 / 214 | 371 | 40 (0) | 4 | Age of Great Works | 87 |

The 400-year runs therefore have a real late game: in Large harsh, the first Great Work starts the
same year the last technology falls (204), the first finishes in 214, and completions continue to
371; in Small harsh, work continues to the final years (last finish 397, two projects still under
construction at year 400). Every profile reaches the new Age of Great Works and every completed
work is reflected in prestige (max 87 vs starting 5).

Re-verified after the correctness pass (same seeds, fresh headless runs): Large harsh again
declared/concluded **23 wars**, spent **46 active war years** (max streak 3, max concurrent 2),
fought at most **8 wars per pair** (Ulfiheim–Garangard), and had **4 wars and 6 treaties** in the
last century (32 treaties total); its 40 Great Works again ran from Y204 to **Y371**. Small harsh
again ended with 27 completed and 2 active works, last completion **Y397**. The new war-cause scan
read all **23 declaration events and all 23 war records** in Large harsh (and 7/7 in Small harsh,
24/24 in Small gentle) and found **0 penalty causes**.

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
   about 194 s on a two-core VM.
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

### Late-game progression and war turbulence review (current pass)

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

### Current pass: Large world and Great Works in the browser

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
  the 539-check suite. The auditor also upgraded a marketplace and founded a settlement with real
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

- **War pacing after tuning:** the 400-year soak now has 7, 24 and 23 wars declared (Small harsh,
  Small gentle, Large harsh), all concluded, with max pair counts 7, 11 and 8 and treaties signed
  19, 38 and 32; every profile still has wars in both halves and wars and treaties in the final
  century (wars 2/6/4, treaties 9/13/6). Active war time is 15, 53 and 46 years (max streaks 3, 6
  and 3 years; at most 2 concurrent), and longest peace streaks are 131, 43 and 41 years. Large
  harsh dropped from 60 wars to 23 and from 18 wars for one pair to 8, so the previous "raid the
  weakened neighbour every decade" pattern is much reduced without freezing diplomacy. Whether
  Large harsh at 23 wars (about one per 17 years) feels right in manual play, and whether a player
  can still deliberately start a war through Manage diplomacy, need human playtesting; the
  soak's cap is total-war ≤ years/8 + 1 and max pair ≤ 14.
- **Cities and technology in the long run:** settlements grew from founding bands of 237–255 people
  to 2,710–7,301 people; 8, 10 and 7 settlements reached City and Metropolis. Every profile had
  settlements decline (8, 12 and 13 settlements fell to 85% or less of peak; no full abandonment
  occurred in these three seeds, though the abandonment path and its chronicle/compaction handling
  are covered by the construction and compaction checks). The City tier threshold was lowered from
  2,500 to 2,000 during the earlier rebalance. The first realm finishes all 37 technologies in
  about years 203–240 (measured 204–239 across profiles); late-game depth now comes from Great
  Works rather than new technologies.
  Politics, environment and disaster events still dominate the chronicle; culture events outside
  Great Works remain rare (6 per profile).
- **Late-game Great Works:** after the effort increase, Small harsh completes 27 works (3 of 4
  realms hold completed works and 2 more projects are active at year 400), Small gentle and Large
  harsh each complete all 40 works with
  last completions in year 375 and 371, and all profiles reach Age of Great Works with max
  prestige 87. Great Works effects stack: a realm that completes all ten gains sizable permanent
  bonuses across infrastructure, food, health, research, commerce, industry, administration and
  culture. In Small gentle and Large harsh there are no unstarted works left after year 375/371,
  so the last 25–30 years of a 400-year campaign have no new project to start; more works, higher
  late-tier effort, or repeatable upkeep projects would extend that tail.
- **Late-game treasury:** Small harsh ended with one realm holding about 125k gold while the other
  profiles ended with 36k–38k, even after building most works; treasury has no sink beyond the
  fixed work costs and the AI reserve. This is a remaining balance rough edge, not a correctness
  problem (all values are finite and non-negative).
- **Food, prices and market chains are stable but rarely strained:** price ratios stayed between
  0.42× and 3.45× of base values with no permanent zero or hyperinflation (longest extreme streak
  2–4 years, max extreme share 1%; final-year mean prices are also checked). Average food coverage
  was 100% with occasional dips (worst settlement sample 0.74 in Small harsh); droughts and empty
  granaries still force scarcity in the dedicated test (0.54 coverage). Trade-eligible market access
  was nearly continuous (longest partnerless gap 1 year, none at the end), though active route
  coverage is 70–78% of settlement-years because routes exist only when cargo flows that year; an
  isolated single-settlement island realm (Zahaun in Small harsh) operated as a local market for its
  first 35 years until it founded a second settlement.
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
