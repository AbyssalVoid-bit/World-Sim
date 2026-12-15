# Changelog

All notable changes to WORLDSEED are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions use
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- **Historical soak test:** `tests/soak_core.gd`, `tests/soak_worker.gd`, and `tests/soak_test.gd`
  simulate three seeded 400-year worlds in parallel (Small harsh at volatility 1.4, Small gentle
  at volatility 0.6, and Large harsh at volatility 1.15, four realms each). They check finite and
  non-negative stocks, prices, treasuries, population and needs; price bands against base values;
  population survival, growth from founding bands into cities, decline or abandonment, and
  gradual growth without teleport booms; meaningful technology progress without finishing the
  tree in the first century; wars declared and concluded and treaties signed in both halves and
  the final century without permanent war or universal peace; every settlement fed and connected
  to a working market chain (multi-settlement realms keep active routes, every settlement keeps
  trade-eligible market access after the three-year warmup except short single-year gaps, and
  single-settlement realms operate their local market); chronicle growth, multi-step causal links,
  and reference-safe compaction; and a year-200 save that round-trips to the same state and
  continues identically for 20 years. The soak is part of `tests/run_tests.gd` (438 checks total,
  about 3.5–4 minutes) and CI; `-- --no-soak` skips it for quick development runs. Standalone
  reports are written under `user://test_soak_results/`.
- **Regression checks:** trade partner cache keys are tested against infrastructure and sea-trade
  changes; the migration probe now grows a copy of the short-run world until a connected
  same-realm settlement pair exists and proves real movement; save tests cover custom-modifier
  round-trips and legacy blob-less saves without saved modifiers.

### Changed

- **Long-run balance:** technology costs now scale by era (37 technologies, 40,450 total
  research), population research scales down with population size, and knowledge diffusion is
  slower; demography is food-limited so populations settle near what their land can feed;
  housing capacity is 3,300 per house; capitals are guaranteed local deposits of copper, iron,
  coal, stone and clay; government costs include a progressive share of tax revenue; the City
  tier now starts at 2,000 people (Metropolis at 6,000, Town at 900, Large Village at 300).
- **Diplomacy and war pacing:** non-aggression pacts and alliances have terms and renewal gaps,
  and expire or are renounced when relations fall; quarterly border and court incidents reduce
  goodwill and cite recent shared events; peace truces last 10 years and war cooldowns are longer,
  so wars end and realms recover instead of deadlocking into permanent global war.
- **Performance:** lazy settlement indexes, cached neighbours/borders/trade reach, reused context
  objects, staggered annual AI construction, stock caps, and reduced economy hot-loop work. The
  400-year soak profiles complete in roughly 148–225 seconds of worker time on a two-core VM
  (about 3.5–4 minutes wall time for the three parallel workers).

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
  settlements) are cleaned so compaction cannot break links or duplicate IDs.
- **War and peace events explain themselves:** declarations cite recent diplomacy or politics
  events, and battles, captures, eliminations and peace treaties cite the war's cause chain.
- **Diplomacy produced deadlocks:** mutable relations, missing pact renewals and non-expiring
  alliances could freeze a world into permanent war or permanent peace; pacts, incidents, and
  truces now evolve across the whole campaign.
- **Market and food accounting:** flour is edible when no baker is present, and economy
  accounting no longer leaves negative stocks or permanent zero prices.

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
  6 governments, 13 laws, legitimacy, factions, reforms, and secession;
  relations with explained reasons, gifts, treaties, embargoes, and unions;
  wars with battles, occupation, exhaustion, truces, and elimination; 5
  disasters plus epidemics and climate anomalies; named rulers, governors, and
  notables with traits and histories.
- **Causal chronicle**: every event records what happened, where, when, who,
  why (with linked earlier entries), what happened at once, and what followed.
  The chronicle can be filtered by type and traversed by cause and consequence.
- **Ten map layers**: Terrain, Political, Population, Climate, Resources,
  Economy, Infrastructure, Trade, Culture, and Environment, with hover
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
- **Content packs** under `data/`: 20 resources, 30 buildings, 37 technologies,
  6 governments, 13 laws, 8 cultures, 12 leader traits, 5 disasters, and
  epidemic parameters.
- **Automated checks**: 392 simulation/data checks and a headless UI smoke
  test, plus GitHub Actions CI.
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
