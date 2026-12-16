# WORLDSEED

**A living world that writes its own history.**

WORLDSEED is a 2D civilization simulation built with **Godot 4.8 Stable** and **GDScript**.
Nothing is scripted: every person, field, price, treaty, and feud comes from a deterministic
seeded simulation. Watch civilizations rise and fall as an **Observer**, nudge a troubled world
as a **Steward**, or govern a single realm as its ruler in **Manage** mode.

![WORLDSEED main menu](docs/screenshots/main-menu.png)

## Highlights

- **Real systems, not fake counters.** 20 resources with physical stocks; 30 buildings across
  production chains; food, clothing, and comfort consumed from real inventories; supply-and-demand
  prices; trade routes with cargo; taxes, treasuries, upkeep, and settlement wealth.
- **People with lives.** Population by age cohort, class structure, needs, satisfaction,
  migration, epidemics, named rulers, governors, and notables with traits, skills, and histories.
- **Politics that reacts.** 6 governments, 13 laws, legitimacy, stability, factions, reforms,
  secessions, taxes, and administration capacity.
- **Diplomacy with reasons.** Relations are explained line by line (borders, trade, culture,
  rulers, grudges). Gifts, non-aggression pacts, trade agreements, alliances, embargoes, unions,
  wars, truces, and absorption.
- **Knowledge grows and spreads.** 37 technologies across 4 eras, research focus, and diffusion
  through treaties and contact. After full mastery, 13 **Great Works** turn research, treasury,
  and stores into lasting national projects, prestige, and a final world age. Four common works
  are open to all realms, while three exclusive traditions — Commerce and Communications,
  Industry and Enterprise, and Civic and Culture — each offer two branch works with small
  tradition-specific effects and a long capstone, so different realms finish on different paths
  and prestige totals.
- **A causal chronicle.** Every event states what happened, where, when, who was involved, why
  it happened (with clickable earlier entries), what happened at once, and what followed.
- **Ten map layers:** Terrain, Political, Population, Climate, Resources, Economy, Infrastructure,
  Trade, Culture, and Environment.
- **Three roles:** Observer, Steward (four world powers with cooldowns), and Manage (rule one realm).
- **Reliable saves:** six slots plus autosave, atomic writes, automatic backup recovery,
  exact-precision binary world copy, version rejection, and deterministic continuation.
- **Accessibility:** high contrast, colorblind-safe realm palette, reduced motion, and text scaling.
- **Data-driven content:** resources, buildings, technologies, governments, laws, cultures,
  leader traits, disasters, and epidemic settings live in readable JSON under `data/`.

| New World | Chronicle |
| --- | --- |
| ![New World dialog](docs/screenshots/new-world.png) | ![Chronicle](docs/screenshots/chronicle.png) |

| Realm inspector (Manage) | World Atlas |
| --- | --- |
| ![Realm inspector](docs/screenshots/realm-inspector.png) | ![World Atlas](docs/screenshots/world-atlas.png) |

| Settlement management | Settings |
| --- | --- |
| ![Settlement management](docs/screenshots/settlement-actions.png) | ![Settings](docs/screenshots/settings.png) |

## Quick start

### Play in a browser (web export)

```bash
bun run dev        # or: python3 dev_server.py
```

The preview server listens on **0.0.0.0:3000** (`HOST` and `PORT` override it), serves
`build/web` from the repository root, answers `/healthz`, and automatically exports the Godot Web
build first when `build/web` is missing or older than the game sources. Put Godot 4.8 on `PATH`
(or in `GODOT_BIN`) with its Web export templates installed; if Godot is missing, the server
tries to download the official 4.8 Linux binary. To rebuild without serving:

```bash
bun run build:web  # or: python3 dev_server.py --build-only
```

Open `http://localhost:3000/` in a modern browser. The export uses Godot's no-threads web
template, so no special cross-origin isolation setup is required (the dev server sends the headers
anyway).

**Cloud preview:** in the project menu, open **Project settings → Startup script** and set it to
`bash start_preview.sh` (use the full path to `start_preview.sh` if the project machine does not
start in the repository folder). Freebuff stops a chat's dev server after 30 idle minutes and
starts project services through this field when the project machine starts; the field is a
Freebuff project setting, not a repository file. Without it, a stopped server needs
`bun run dev` again. The automatic startup-script path itself has not been verified from this
chat because the setting can only be changed in the Freebuff UI.

### Run from source

Open the folder in **Godot 4.8** and press **F5**, or run:

```bash
godot --path . --editor   # then press F5
```

The main scene is `res://scenes/main/Main.tscn`.

### Controls

| Input | Action |
| --- | --- |
| Click settlement marker / district | Inspect that settlement or district |
| Drag / mouse wheel | Pan / zoom the map |
| `Space` | Pause or resume time |
| `0`, `1`, `2`, `3` | Pause, slow, normal, fast speed |
| `F` | Fit the map to the screen |
| `T` | Open the chronicle |
| `Esc` | Close an open window; otherwise return to the world overview; otherwise pause or resume time |
| Top bar | Pause/speeds, + Month, + Year, Powers, Atlas, Save, Settings, Help, Menu |
| Left rail | Switch between the ten map layers |

Full instructions are in the [User Guide](docs/USER_GUIDE.md) and inside the game's **How to Play**
window.

## Testing

The repository ships two headless Godot test entry points:

```bash
# 572 data, simulation, causality, economy, diplomacy, war, Great Works, save/load and 400-year soak checks
# (the soak runs three seeded 400-year worlds in parallel and takes about 3 minutes)
godot --headless --path . --script res://tests/run_tests.gd

# Quick run without the soak during development (about 5 seconds)
godot --headless --path . --script res://tests/run_tests.gd -- --no-soak

# Boots the real Main scene in an isolated test save folder, opens every dialog, switches roles,
# steps time, saves and loads, and invokes the Manage action handlers through the inspector
godot --headless --path . --script res://tests/ui_smoke.gd
```

Current result on Godot 4.8 Stable (Linux): **572 passed, 0 failed** (534 fast checks plus 38
soak checks, about 3 minutes), UI smoke exits with **0 errors**. The suite covers:

- data pack integrity and cross-references;
- world generation validity (4 seeds: sizes, neighbours, biomes, deposits, capitals, rulers);
- determinism of generation and of simulation over 5 years;
- multi-seed long-run invariants and the event causal contract;
- production, real inventories, and supply/demand price response;
- drought → empty granaries → lower food coverage and satisfaction → migration;
- technology research, prerequisites, discovery events, and knowledge diffusion;
- late-game Great Works after full mastery: locks, scaled costs and pooled goods, one active
  project, goals, monthly progress, permanent effects and prestige, min-work gates, Spark of
  Insight with and without an active work, causal event chains, and save/legacy-save round-trips;
- exclusive Great Work traditions: all three branch paths commit on their first branch work,
  block rival branch works without spending, keep common works open, gate capstones until six
  completions, finish exactly seven works, count accessible path works and stop AI goals once
  complete, and reconcile legacy traditions through one helper (`ProgressSim.reconcile_tradition`:
  stored field, else active branch work and its completion persistence, else a single completed
  branch, else open for mixed branches);
- laws, cooldowns, tax clamping, reforms, costs, and cooldowns;
- gifts, cooldowns, treaties, refusals, embargoes, and invalid kinds;
- war declaration, battles, invariants during war, negotiated peace and truces;
- building, infrastructure upgrade, and founding a new settlement;
- save/load round-trip equality, backup recovery, corruption/newer-version/truncated rejection,
  settings persistence, and deterministic continuation after loading;
- a deterministic historical soak: three seeded 400-year worlds (small harsh, small gentle, and
  large harsh; four realms each) checked for finite and non-negative stocks, prices, treasuries,
  populations and needs; price bands around base values; population growth from founding bands to
  cities and metropolises, decline or abandonment, and survival of realms; gradual growth with
  no teleport booms; migration events; technology progress without an early full tree; Great
  Works starting after mastery, following exclusive traditions, keeping capstones active through
  year 400, spreading prestige without a uniform maximum, and reaching the Age of Great Works;
  the soak derives work timing, completions, rival-completion checks, and foreclosed counts from
  its collected `work_events` timeline and live realm state;
  wars declared and concluded with a total-war and per-pair cap and treaties signed in
  every half and final century without permanent war or peace; every settlement fed and connected
  to a working market chain (active routes for multi-settlement realms, market access for every
  settlement, local markets for single-settlement realms); a growing chronicle with multi-step
  causal links and reference-safe compaction; and a year-240 save that round-trips to the same
  state and matches the original timeline 20 years after loading.

`tests/balance_probe.gd` and `tests/perf_probe.gd` are developer diagnostics for long campaigns
and performance profiling; `tests/smoke_check.gd` is a small early generation/simulation probe.
`tests/soak_test.gd` runs the historical soak alone and writes per-profile JSON reports under
`user://test_soak_results/`.

GitHub Actions runs both test entry points (including the soak) and validates every JSON data
pack on push and pull request (`.github/workflows/ci.yml`).

## Project layout

```
data/                  Data packs (resources, buildings, technologies, 13 Great Works, governments,
                       laws, cultures, leaders, disasters/epidemics)
assets/                Fonts (OFL) and icon
scenes/main/Main.tscn  Entry scene
scripts/
  core/                GameData loader/validator, RNG streams
  world/               State models and WorldGen (deterministic generation)
  history/             Chronicle (event records, causal links, compaction)
  civilizations/       Notable person factory
  simulation/          Simulation orchestrator + development, economy, population,
                       environment, technology, politics, diplomacy, conflict,
                       construction, civilization AI, effects
  saving/              SaveManager (atomic JSON + exact binary blob, slots, settings)
  map/                 WorldMap custom-drawn hex map with ten layers
  ui/                  App shell, HUD, inspector, overlays, theme, kit, charts
tests/                 Headless test suite, soak core/worker/entry, UI smoke test, developer probes
docs/                  Design, technical, inspiration, decisions, playtesting, roadmap, guide
dev_server.py          Preview server entry point: auto-builds and serves build/web on 0.0.0.0:3000
start_preview.sh       Working-directory-independent wrapper for dev_server.py
package.json           bun/npm scripts: dev, start, preview, build:web
export_presets.cfg     Web (no-threads) export preset
```

## Documentation

- [User Guide](docs/USER_GUIDE.md) — how to play, read, and govern a world.
- [Game Design](docs/GAME_DESIGN.md) — pillars, roles, systems, content, balance, UI, limits.
- [Technical Design](docs/TECHNICAL_DESIGN.md) — architecture, tick order, determinism, saves,
  event model, rendering, testing, and builds.
- [Game Inspiration](docs/GAME_INSPIRATION.md) — WorldBox and the eleven reference repositories,
  and what WORLDSEED borrowed (and did not).
- [Decisions](docs/DECISIONS.md) — architecture decision records and balance changes.
- [Playtesting](docs/PLAYTESTING.md) — automated results, browser verification notes, findings,
  balance probes, and a manual checklist.
- [Roadmap](docs/ROADMAP.md) — near- and long-term plans.
- [Changelog](CHANGELOG.md) — what is in 0.9.0 and what was fixed along the way.

## Design principles

1. **Nothing is scripted.** Events are generated by systems from state, not by a story timeline.
2. **Every number is real.** If the UI shows food months, prices, trade, or satisfaction, it is
   computed from the simulation state and used by it.
3. **History explains itself.** A player should always be able to ask "why?" and get an answer with
   evidence, or an honest "no deeper cause was recorded".
4. **Determinism.** The same seed and the same choices produce the same world. Saves preserve the
   timeline exactly.
5. **Data over code.** Content lives in JSON packs with validation at load.
6. **Calm, readable strategy.** Information density without clutter; dark, warm, legible visual
   language with accessibility options.

## License

Code and documentation are released under the [MIT License](LICENSE). Bundled fonts are under the
SIL Open Font License 1.1 (`assets/fonts/OFL-*.txt`). Built with the
[Godot Engine](https://godotengine.org) (MIT).
