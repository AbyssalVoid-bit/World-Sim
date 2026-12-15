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
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/ui_smoke.gd
godot --headless --path . --export-release "Web" build/web/index.html
```

Results:

- **Simulation/data suite:** `TOTAL: 392 passed, 0 failed` (about 7–9 s on the test machine).
- **UI smoke:** exit 0, `UI SMOKE DONE errors=0`; isolated test saves; Manage action handlers
  checked: `tax, focus, build, infra, law:grain_dole, reform:monarchy, gift, found` (8 actions).
- **Web export:** exit 0; `index.html`, `index.js`, `index.wasm`, `index.pck` written.
- **Data packs:** all 8 JSON files parse and pass cross-reference validation.

### Checks in the suite

| Group | Checks | What it proves |
| --- | --- | --- |
| data packs | 14 | Counts, required fields, resource/building/tech/law references |
| world generation | 154 | Sizes, neighbours, land share, biomes, coastline, rivers, deposits, capitals, rulers, invariants, determinism, divergence |
| determinism | 6 | Same seed 5 years identical; calendar; settings overrides |
| long-run invariants and events | 28 | 12 years seed 12345 and 10 years seed 777: invariants, event causal contract, techs, routes, treaties, snapshots, speed, powers, roles, manage mode |
| production and prices | 8 | Production occurs; food produced; supply/demand price movement; bounds |
| drought, scarcity, migration | 6 | Drought + empty granaries → lower coverage, food need, satisfaction, stored months; hungry settlement sends migrants to more attractive connected settlements |
| technology and diffusion | 70 | Tech availability/prerequisites, research accumulation, events, 2+ realms sharing a tech |
| politics, laws, reform | 18 | Law toggles/cooldowns/rejection, tax clamping, reform cost/cooldown/event cause |
| diplomacy | 18 | Gifts/cooldowns, reasons, treaty acceptance/duplication/events, embargo block, trade reach rule, invalid kind |
| war and peace | 15 | Declaration, causes, 6 months of battles, invariants, event contract, negotiated peace and truce |
| construction and founding | 21 | Building cost/level/event, infrastructure upgrade, founding site validity, new settlement, ownership, cost, invariants |
| save/load/recovery/rejection | 34 | Exact round-trip, deterministic continuation, metadata, backup recovery, double corruption, newer version, wrong format, truncated, no temp leftovers, autosave, delete, settings round-trip |
| UI smoke (separate script) | 0 errors | Main.tscn boots; every menu and in-game modal opens; Steward and Manage worlds start; selection panels render; save/load/delete flow; layers; 8 Manage inspector handlers (tax, research focus, build, infrastructure, law toggle, reform, gift, founding) act on the live world; isolated `user://test_ui_saves` |

Recorded diagnostic lines from the final run (the UI smoke run additionally printed
`manage actions checked (8): tax, focus, build, infra, law:grain_dole, reform:monarchy, gift, found`):

```
seed 12345 small 12y: alive=4 settlements=10 pop=1554 events=67 techs=8 routes=6 wars=0 years_ms=1685
events: with_causes=67 with_cause_ids=8 with_followed=8 types={ "civ": 4, "disaster": 7, "diplomacy": 4, "politics": 26, "tech": 8, "environment": 6, "settlement": 6, "migration": 6 }
seed 777 small 10y: alive=4 settlements=6 pop=1410 events=53 techs=5 routes=6 wars=0 years_ms=1043
drought probe: food_ratio=0.54 food_need=0.54 sat 0.80 -> 0.77
migration probe: Ulfi (hungry) moved_out=0.7, destinations grew: Veyoar
tech diffusion: 3 technologies known by 2+ realms
war probe: Qezitu vs Zanuzanai battles=2 dead=4 score=-0.44 active=true
```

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

What was actually seen in the preview browser (after final fixes unless noted):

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
  actions, all passing), and simulation logic for the rest is covered by the 392-check suite. The
  auditor also upgraded a marketplace and founded a settlement with real browser clicks. Treaty
  proposals, embargo, war/peace buttons, and power-use buttons were not clicked in the browser.
- Load modal layout and clicking Load / Restore Backup / Delete in the browser (save flow was
  verified; load/recovery is covered by automated tests and headless UI smoke).
- Delete confirmation (there is no confirmation dialog; Delete acts immediately and the list
  refreshes).
- Whether the monthly inspector refresh while unpaused feels disruptive when the panel is
  scrolled far down (observed once while testing; pause before reading long lists).
- Colorblind palette and Small/Large text sizes visually (toggles exist; only High Contrast was
  toggled on/off in the browser).
- Chronicle cause/consequence jump buttons on an event that actually has `cause_ids` or
  `followed_by` in the browser (the data and button code are tested headlessly; the early save
  opened had only uncaused later entries).
- Native desktop window at 1440×900 and above, window resizing, minimum size 1050×680, high-DPI
  displays, touch input, Firefox/Safari, and mobile browsers.
- Long browser sessions, very large worlds in the browser, and browser storage quota limits.

## 5. Balance observations and open concerns

- **Small short campaigns are stable but quiet:** 10–12 year Small games produced routes, techs,
  treaties, disasters, politics, and migration, but no wars. Standard-size 35–45 year probes
  produced 2–4 wars per world. Early-game Small worlds may feel too peaceful for players who want
  conflict quickly; consider lowering the war threshold slightly for small maps or adding a
  "turbulent" volatility option.
- **Event mix is dominated by politics and disasters** in short runs; economy events are
  under-represented because player/AI construction events of importance 1–2 are infrequent early.
  More "great building" and trade milestones could balance the ticker.
- **Food coverage sits near 100%** for most settlements most of the time; droughts and empty
  granaries reliably create scarcity (0.54 in the probe), but natural famines are rare in short
  games. Volatility controls this partly.
- **AI expansion and construction** were tuned to be active: bootstrap building costs were
  reduced, founding requirements made achievable, and local-vs-global material availability is
  considered. Continued playtesting should confirm that small realms do not stall after the first
  decade.
- **War outcomes** in the forced test were indecisive after six months (battles=2, dead=4,
  score −0.44, still active), which is realistic for a short war but means the test does not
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
