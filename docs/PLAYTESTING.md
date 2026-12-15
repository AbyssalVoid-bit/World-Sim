# WORLDSEED — Playtesting and Verification Notes

This document records what was actually run and observed during development of 0.9.0, the bugs
those checks found, and what still needs human playtesting.

## 1. Environment

- Godot 4.8 Stable (`Godot_v4.8-stable_linux.x86_64`), headless for tests and export.
- Web export with the no-threads release template, served by `dev_server.py` on port 3000.
- Browser verification in the cloud preview browser (Chromium-based, 1008×659 CSS pixels, device
  pixel ratio 1), using screenshots, console/network inspection, synthetic mouse/wheel/keyboard
  input, and direct evaluation. No native desktop window and no mobile/touch devices were tested.

## 2. Automated results (final run)

Commands:

```bash
# Full suite, including the 400-year historical soak (~3–3.5 minutes)
godot --headless --path . --script res://tests/run_tests.gd

# Fast subset without the soak (~4 seconds)
godot --headless --path . --script res://tests/run_tests.gd -- --no-soak

# Standalone soak with per-profile JSON reports under user://test_soak_results/
godot --headless --path . --script res://tests/soak_test.gd

godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --export-release "Web" build/web/index.html
```

Results:

- **Simulation/data suite (with soak):** `TOTAL: 438 passed, 0 failed in 234.6s` on the test
  machine (406 fast checks plus 32 soak checks; the soak wall time was 229.3 s with three worker
  processes on two cores). The fast subset alone is `TOTAL: 406 passed, 0 failed in 5.4s`.
- **Historical soak:** `32 passed, 0 failed`; worker times were 150.5 s (Small harsh), 208.8 s
  (Small gentle), and 227.8 s (Large harsh).
- **UI smoke:** exit 0, `UI SMOKE DONE errors=0`; isolated test saves; Manage action handlers
  checked: `tax, focus, build, infra, law:grain_dole, reform:monarchy, gift, found` (8 actions).
- **Web export:** exit 0; `index.html`, `index.js`, `index.wasm` (about 32 MB), `index.pck`
  (about 1.1 MB) written.
- **Data packs:** all 8 JSON files parse and pass cross-reference validation.
- **Old-save compatibility:** a save created from the pre-pass 0.9.0 commit (`7c4e202`) loaded and
  continued on the final code: `OLD_LOAD_OK year=13 settlements=10 civs=4 events=67` and
  `OLD_CONTINUE_OK year=18 settlements=14 alive=4 events=108 bad=0`. The same old save was also
  loaded through the browser Load modal (see section 4).

### Checks in the suite

| Group | Checks | What it proves |
| --- | --- | --- |
| data packs | 14 | Counts, required fields, resource/building/tech/law references |
| world generation | 154 | Sizes, neighbours, land share, biomes, coastline, rivers, deposits, capitals, rulers, invariants, determinism, divergence |
| determinism | 6 | Same seed 5 years identical; calendar; settings overrides |
| long-run invariants and events | 28 | 12 years seed 12345 and 10 years seed 777: invariants, event causal contract, techs, routes, treaties, snapshots, speed, powers, roles, manage mode |
| production and prices | 10 | Production occurs; food produced; supply/demand price movement; bounds; trade-partner cache key tracks settlement infrastructure and sea-trade modifiers |
| drought, scarcity, migration | 7 | Drought + empty granaries → lower coverage, food need, satisfaction, stored months; grows a copy of the short-run world until a connected same-realm settlement pair exists, then proves hungry migrants leave for more attractive connected settlements and move real people |
| technology and diffusion | 75 | Tech availability/prerequisites, research accumulation, events, 2+ realms sharing a tech |
| politics, laws, reform | 18 | Law toggles/cooldowns/rejection, tax clamping, reform cost/cooldown/event cause |
| diplomacy | 18 | Gifts/cooldowns, reasons, treaty acceptance/duplication/events, embargo block, trade reach rule, invalid kind |
| war and peace | 15 | Declaration, causes, 6 months of battles, invariants, event contract, negotiated peace and truce |
| construction and founding | 21 | Building cost/level/event, infrastructure upgrade, founding site validity, new settlement, ownership, cost, invariants |
| save/load/recovery/rejection | 40 | Exact round-trip, deterministic continuation, metadata, backup recovery, double corruption, newer version, wrong format, truncated, no temp leftovers, autosave, delete, settings round-trip, saved-modifier preservation, and legacy blob-less save loading with rebuilt modifiers |
| historical soak (multi-seed 400y) | 32 | Three 400-year seeded worlds (Small harsh, Small gentle, Large harsh; four realms each): finite/non-negative economy, population and needs; price bands around base values including final-year means; founding bands → towns/cities/metropolises, decline or abandonment, realm survival; gradual growth and migration events; technology progress without first-century completion; wars declared/concluded and treaties signed in both halves and final century without permanent war or peace; fed settlements with working market chains (multi-settlement realms keep active routes; every settlement keeps trade-eligible market access, with single-settlement realms operating local markets); growing chronicle with multi-step causal links and reference-safe compaction; year-200 save canonical round-trip and identical 20-year continuation |
| UI smoke (separate script) | 0 errors | Main.tscn boots; every menu and in-game modal opens; Steward and Manage worlds start; selection panels render; save/load/delete flow; layers; 8 Manage inspector handlers (tax, research focus, build, infrastructure, law toggle, reform, gift, founding) act on the live world; isolated `user://test_ui_saves` |

Recorded diagnostic lines from the final run (the UI smoke run additionally printed
`manage actions checked (8): tax, focus, build, infra, law:grain_dole, reform:monarchy, gift, found`):

```
seed 12345 small 12y: alive=4 settlements=4 pop=1168 events=52 techs=9 routes=2 wars=0 years_ms=622
seed 777 small 10y: alive=4 settlements=4 pop=1093 events=48 techs=4 routes=2 wars=0 years_ms=497
drought probe: food_ratio=0.54 food_need=0.54 sat 0.80 -> 0.78
migration probe: Zahar (hungry) moved_out=1.9, destinations grew: Rauora
tech diffusion: 3 technologies known by 2+ realms
war probe: Qezitu vs Zanuzanai battles=2 dead=4 score=-0.46 active=true
     [small_harsh] seed=4242 years=400 time=150.5s pop=47772 cities=5 techY100=21/37 wars=13/13 treaties=20 events=4097
     [small_gentle] seed=777 years=400 time=208.8s pop=47526 cities=5 techY100=21/37 wars=47/46 treaties=48 events=3649
     [large_harsh] seed=2027 years=400 time=227.8s pop=47532 cities=8 techY100=23/37 wars=60/60 treaties=50 events=4855
     checks: 32 total, 0 failed, wall=229.3s
TOTAL: 438 passed, 0 failed in 234.6s
```

### Historical soak results (400 years per profile)

| Profile | Seed / size / rules | Final pop | Largest settlement | Cities (ever) | Tech at Y100 / full tree | Wars declared / concluded | Treaties signed | Events / cause links / chains |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| small_harsh | 4242, Small, land 0.36, volatility 1.4 | 47,772 | 7,258 | 5 | 21/37, first full tree Y205 | 13 / 13 | 20 (9 in force at peak) | 4,097 / 1,442 / 30 two-step, 19 three-step |
| small_gentle | 777, Small, land 0.42, volatility 0.6 | 47,526 | 2,539 | 5 | 21/37, first full tree Y214 | 47 / 46 | 48 (8 in force at peak) | 3,649 / 1,135 / 199 two-step, 156 three-step |
| large_harsh | 2027, Large (50×30), land 0.34, volatility 1.15 | 47,532 | 2,404 | 8 | 23/37, first full tree Y204 | 60 / 60 | 50 (8 in force at peak) | 4,855 / 1,821 / 330 two-step, 269 three-step |

All three profiles kept four realms alive through year 400, stayed within price ratios of 0.42×–3.45× of
base values, had no NaN/infinite/negative stocks, treasury, population or satisfied needs, and ended
with settlements fed (minimum settlement food coverage 0.74–1.00, no low-food or low-security streaks,
no unrouted hungry settlements). Each had settlements decline from their peak (9, 13, and 9 settlements fell to 85% or less of peak;
no full abandonment occurred in these three seeds and no abandonment events were recorded), gradual
growth (maximum settlement year-over-year growth 1.03×), migration events (23, 39 and 33), and at
least one war and one treaty in the second half and in the final century; the longest peace streak
was 131 years. On market chains, multi-settlement realms had active trade routes in 99.2%, 99.9%
and 99.5% of eligible post-warmup realm-years (longest gap 4, 1 and 5 years); every settlement kept
trade-eligible market access except 9, 9 and 10 single settlement-years (longest gap 1 year each,
none at the end), while single-settlement realms operated as local markets for 77, 5 and 30
settlement-years. Active route coverage was 78%, 70% and 73% of settlement-years (a route exists
when cargo actually flows that year); there were no unrouted hungry or isolated unfed
settlement-years. The profile-0 year-200 save round-tripped to the same canonical state and its
20-year continuation matched state, world history, events, last event ID and settlement count
exactly; compaction kept valid references (`before=9000 after=6751 new_id=9001`).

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
   and quarterly border/court incidents reduce goodwill and create grievances. Peace truces last 10
   years and war cooldowns are 10–12 years, so wars conclude and realms recover. War declarations
   cite a recent diplomacy or politics event; battles, captures, eliminations and peace treaties
   cite the war's cause chain, producing genuine multi-step causal links.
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
   refreshes empty ones (older saves), so a year-200 save round-trips and continues identically for
   20 years.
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

### Final export verification (soak pass)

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
  reform, gift, and founding are now invoked in the headless UI smoke against the live world (8
  actions, all passing), and simulation logic for the rest is covered by the 438-check suite. The
  auditor also upgraded a marketplace and founded a settlement with real browser clicks. Treaty
  proposals, embargo, war/peace buttons, and power-use buttons were not clicked in the browser.
- Load modal layout and Load in the browser were verified on the final export (old save and
  long-running save). Restore Backup and Delete buttons were not clicked in the browser (covered
  by automated tests and headless UI smoke). Delete has no confirmation dialog; it acts
  immediately and the list refreshes.
- Whether the monthly inspector refresh while unpaused feels disruptive when the panel is
  scrolled far down (observed once while testing; pause before reading long lists).
- Colorblind palette and Small/Large text sizes visually (toggles exist; only High Contrast was
  toggled on/off in the browser).
- Chronicle cause/consequence jump buttons on an event that actually has `cause_ids` or
  `followed_by` in the browser (the data and button code are tested headlessly; the early save
  opened had only uncaused later entries).
- Native desktop window at 1440×900 and above, window resizing, minimum size 1050×680, high-DPI
  displays, touch input, Firefox/Safari, and mobile browsers.
- Multi-hour browser sessions, Large-size (50×30) worlds running continuously in the browser, and
  browser storage quota limits. A Year-241 Small world (7.7 MB save) loaded and stayed responsive
  for paused stepping and all panels.

## 5. Balance observations and open concerns

- **400-year worlds are active without deadlock:** every soak profile had wars in both halves and
  the final century (13, 47 and 60 declared over 400 years) and treaties in the final century (11,
  14 and 8 signed), with longest peace streaks of 131, 43 and 41 years. Wars are short (longest
  active streak 3–6 years, at most 2 concurrent) and all concluded or were still active at the
  end. The Small harsh world has far fewer wars (13) than Small gentle (47) and Large harsh (60),
  reflecting how its realms and borders are distributed; monitor whether players find 60 wars in
  400 years too turbulent.
- **Cities and technology in the long run:** settlements grew from founding bands of 237–255 people
  to 2,404–7,258 people; 5, 5 and 8 settlements reached City and Metropolis. Every profile had
  settlements decline (9, 13 and 9 settlements fell to 85% or less of peak; no full abandonment
  occurred in these three seeds, though the abandonment path and its chronicle/compaction handling
  are covered by the construction and compaction checks). The City tier threshold was lowered from
  2,500 to 2,000 during this rebalance; the Large harsh profile's largest settlement peaked at
  2,404, so that boundary is load-bearing for that seed. The first realm finished all 37
  technologies in year 204–214, so nobody finishes in the first century, but after about year 215
  research has no new technologies to unlock; future eras or repeatable research would give the
  late game more depth. Politics, environment and disaster events dominate the chronicle; culture
  events are rare (5 per profile).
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
