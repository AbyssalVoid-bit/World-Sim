# Changelog

All notable changes to WORLDSEED are recorded here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions use
[Semantic Versioning](https://semver.org/).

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
