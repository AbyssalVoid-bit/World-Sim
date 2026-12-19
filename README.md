# WORLDSEED

**A living world that writes its own history.**

WORLDSEED is a 3D civilization simulation built with **Godot 4.8 Stable** and **GDScript**.
Nothing is scripted: every person, field, price, treaty, and feud comes from a deterministic
seeded simulation. Watch civilizations rise and fall as an **Observer**, nudge a troubled world
as a **Steward**, govern a single realm as its ruler in **Manage** mode, or reshape land, faith,
culture, governments and history directly in **God Mode**.

## Download and play (Windows, no install)

**[Download WORLDSEED for Windows (ZIP, about 38 MB)](https://github.com/AbyssalVoid-bit/World-Sim/raw/main/Worldseed-Windows-x64.zip)**
([SHA-256 checksum](Worldseed-Windows-x64.zip.sha256)) — the file `Worldseed-Windows-x64.zip` is also in the
repository root.

1. Click the download link above and save `Worldseed-Windows-x64.zip` anywhere.
2. Right-click the ZIP and choose **Extract All...**, then open the extracted folder.
3. Double-click **`Worldseed.exe`** (or **`Play Worldseed.bat`**).
4. If Windows shows the blue "Windows protected your PC" box, click **More info**, then
   **Run anyway**. The build is not code-signed.
5. Click **New World**, pick a seed and a role, then click **Create World**.

The ZIP holds one complete game file for Windows 10/11 (64-bit), plus a launcher, a readme,
the full user guide and the licenses. You do **not** need Python, Godot, WSL, a browser or
an internet connection. Keep the files together in one folder.

![WORLDSEED main menu](docs/screenshots/main-menu.png)

## Highlights

- **Real systems, not fake counters.** 20 resources with physical stocks; 33 buildings across
  production chains; food, clothing, and comfort consumed from real inventories; supply-and-demand
  prices; trade routes with cargo; taxes, treasuries, upkeep, and settlement wealth.
- **Living politics, diplomacy and war.** 13 government types now run distinct councils, institutions,
  succession laws, military doctrines and recruitment policies. Council approval, public opinion,
  corruption, petitions, scandals, reforms, elections, coups and disputed successions feed real
  modifiers and chronicle events. Realms form rivalries, press border disputes, negotiate
  tributary and vassal ties, pay annual tribute, face independence movements, expand frontiers,
  and recover from war through reconstruction. Military training, equipment, command, defense
  and upkeep connect to technology, buildings (`barracks`, `walls`), treasury and population.
- **People with lives.** Population by age cohort, class structure, needs, satisfaction,
  migration, epidemics, named rulers, governors, and notables with traits, skills, and histories.
  Representative citizens and their household members carry names, ages and life stages,
  families, jobs and careers, education, skills, needs, mood, opinions, personalities, values,
  fears, loyalties, beliefs, homes, possessions, routines, neighborhoods and personal histories.
  They court, marry, raise children, work, learn, change craft, take community roles, migrate
  between towns of their realm, inherit estates, die and enter a town archive. Follow one person
  through years of choices and watch their routine in the 3D street life and map tooltips.
- **Living cultures.** Every realm develops its own language, dialect, traditions, holidays, customs,
  cultural practices, architecture, clothing, cuisine, norms, family structure, education, art, music,
  values and historical identity. Geography, resources, technology, faith, society and contact shape
  each culture. Cultures evolve over generations and exchange foods, customs, holidays, loanwords and
  styles through trade, diplomacy, migration, faith and conquest, with visible architecture and dress.
- **Religions that grow and split.** Faiths emerge from real conditions with founders, prophets,
  deities, doctrines, sacred symbols, oral traditions or written scripture, clergy, leaders,
  institutions, temples and holy sites, ceremonies, traditions, festivals and communities. They spread
  through trade, migration, diplomacy and conquest, shape architecture, dress, laws and identity, and
  can reform, syncretise, clash, tolerate minorities or split into denominations. State faiths,
  theocracies and secular societies are all modeled.
- **Deep societies.** Twelve society types — tribal, chiefdom, monarchy, republic,
  city-state, feudal, merchant republic, theocracy, confederation, empire, nomadic and industrial —
  each with its own institutions, power structure, laws, social relations and cultural traits that
  shape class power, wealth, mobility, taxation, stability and development.
- **Politics that reacts.** 13 governments, 13 laws, legitimacy, stability, factions, reforms,
  elections, coups, revolutions, successions, secessions, taxes, and administration capacity.
- **Rulers with ambitions.** Every ruler adopts a crown ambition from persona and realm needs —
  a land of plenty, a full treasury, a wider realm, a lamp of learning, a monument for the ages,
  or a name for the age. Realm and ruler inspectors show the aim with a progress bar and count,
  and the realm inspector lists it among the goals while unfulfilled. Founding rulers choose
  quietly; each new ruler brings a fresh aim recorded in the chronicle and ruler history, and
  fulfillment records a linked chronicle entry.
- **Living warfare on the map.** Real armies are raised from actual population, march along
  weighted land routes, eat, desert and draw upkeep from the treasury, and are led by named
  commanders with personalities and ambitions. Hostile armies fight animated battles decided by
  strength, command, technology, morale, terrain, rivers and fortifications; sieges run for
  months and can succeed or fail; captured settlements and districts change hands and stay
  changed in the peace. War score, exhaustion, casualties, population, diplomacy and truces
  follow what happened on the map.
- **Civil wars and rebellions.** Disloyal classes, religious or cultural minorities, frontier
  districts and rival pretenders can break away into a real rebel realm with its own territory,
  capital, ruler, army and war. Civil wars can end in independence, autonomy, reform or a
  crushing victory, changing borders, governments, rulers, laws and autonomy; risk grows from
  society, faith, culture, class satisfaction, aspirations, distance and stability.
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
- **Great Works leave monuments on the map.** Completing a Great Work raises a marble-and-gold
  monument in the realm's capital, shaped by the work's category at close zoom and shown as a
  coloured diamond marker at world view. Monuments belong to the place and remain after conquest
  or the fall of the realm; hover one for a tooltip and click it to open the settlement, whose
  inspector lists its **Great Works** monuments. God Mode can raise any unfinished Great Work
  without years of labour from the **Great Works and monuments** card.
- **Climate shapes hazards.** Every land district stores a ground-moisture index fed by
  seasonal rain, heat, rivers, and tree cover, and it survives saves. Dry districts face more
  drought and wildfire, wet districts face more floods, and the Environment layer tints
  moisture and reports a bounded fire-danger index. Wildfire can throw embers into dry neighbouring
  woodland, burning up to 3 more districts and 2 borders with linked causal events; burning
  districts carry flame and smoke columns in the 3D world. God Mode's **Wildfire** tool
  ignites a real spreading fire.
- **A living planet of weather, wildlife and ecosystems.** Seasons, rain and temperature now
  drive local snow, wind and weather conditions that cut farm yields, raise winter food needs,
  slow extraction, freight and Great Works, and close snowbound roads. Every district carries
  seasonal plant cover, groundwater, erosion and habitat health; forests regrow and are cut for
  fuel and fields, bare slopes wash away, dry overworked grassland can turn to desert, and
  recovery is recorded in the chronicle. Grazers, predators, birds and fish feed, breed, hunt,
  spread to neighbouring habitat, migrate with the seasons and suffer crowding plagues;
  wildlife softens food shortages through bounded forage. Blizzards, dust storms, crop blight,
  wildlife disease and technology-linked mineral discoveries arise from real conditions and
  name their causes. Environmental hardship lowers opinion and turns realms toward clergy,
  scarcity strains shared borders, blights and plagues draw recorded faith rites, and God Mode
  can seed wildlife, restore ecology or raise living land.
- **A causal chronicle.** Every event states what happened, where, when, who was involved, why
  it happened (with clickable earlier entries), what happened at once, and what followed.
- **A living 3D world.** The map is a real lit 3D scene: terrain built from district data
  with hills, curved beaches, lakes, sea and carved water channels for the simulation's river
  districts; instanced forests of broadleaf, conifer, palm and acacia trees, bushes, rocks,
  grass and flowers that sway in the wind, with low-detail tree meshes for distant views;
  and one merged mesh per settlement with distinct houses,
  workshops, temples, barns, mills with turning sails, chimney smoke, crop fields, fences,
  livestock and Great Work monuments. People are modeled 3D humans with individual faces,
  several hair styles, hats and beards, layered clothing and tools, dressed from their
  occupation, class, climate and culture, walking, working and gathering in real time. Q / E
  rotate the camera, Page Up / Page Down tilt it, and the wheel zooms from the world overview
  down to individual people. God Mode terrain edits (mountains, bays, raised land, rivers,
  forests, climate) refresh the affected 3D terrain, river channels, towns and vegetation in
  place. See
  [docs/VISUALS_3D.md](docs/VISUALS_3D.md).
- **A living map overlay.** Over the 3D scene the overlay draws projected settlement labels,
  territory borders, army banners, selection and follow rings, tooltips and the twelve map
  layers. The legacy 2D painted map (rivers, roads, bridges, animated caravans, boats and
  birds) stays in the code as an optional fallback (`WorldMap.use_2d_fallback`), not as the
  default view. Smooth zoom, pan, focus and follow camera. Click or double-click citizens,
  buildings, settlements or districts to inspect or focus; follow a citizen or settlement.
  Use the left rail's **Find…** button or `/` to search realms, settlements, rulers and
  cultures, then select a result to move the camera there.
- **Twelve map layers:** Terrain, Political, Population, Climate, Resources, Economy, Infrastructure,
  Trade, Culture, Religion, Society, and Environment. Armies, battles, sieges, occupied districts,
  rebel borders and breakaway realms are drawn over the map on every layer.
- **Four roles:** Observer, Steward (four world powers with cooldowns), Manage (rule one realm),
  and God Mode (direct creation and editing of realms, settlements, borders, populations,
  resources, terrain, climate, faith, culture, governments, leaders, technology, laws, treaties,
  wars and historical events without resetting the world; in God Mode, spawn, strengthen, move,
  besiege, hold and disband armies, trigger civil wars and resolve them as independence, autonomy,
  reform or suppression).
- **Condition-driven world events.** Schisms, new faiths, cultural movements, charismatic leaders,
  dynasties ending, rebellions, government changes, golden ages, plagues, migrations, revivals,
  discoveries and new realms from ruins all arise from simulation state and appear in the causal
  chronicle.
- **Deep living citizens.** Each settlement keeps its 2–6 representative core citizens and up to
  8 household members (spouses, children, relatives and newcomers). Every person has a life stage
  (child, youth, adult, elder), ten temperament axes, eight skills, education and literacy, a
  career and income, eight needs, mood, seven opinion axes, preferences, a home and possessions,
  a six-part daily routine, a neighborhood, bonds with family and friends, and a bounded decision
  log. Yearly choices cover work, study, social life, prayer, courtship, starting a family,
  community projects, public office, craft changes, home improvements and migration. Households
  inherit estates, remember the dead in a town archive and appear on the map, in the 3D crowd, in
  hover tooltips and in a rich inspector with clickable family, household and bond links.
  Household members can move to another town of the same realm when life there is better. The
  deep layer uses its own deterministic random streams and leaves the core roster and the
  400-year macro history unchanged.
- **Reliable saves:** six slots plus autosave, atomic writes, automatic backup recovery,
  exact-precision binary world copy, version rejection, deterministic continuation, and
  backward-compatible loading of older saves (new deep systems are populated on load).
- **Performance and accessibility:** graphics quality presets, adjustable simulation population
  limits, animated-citizen and weather toggles, distance culling and tree level-of-detail
  rendering, background work kept
  off the draw path, high contrast, colorblind-safe realm palette, reduced motion and text scaling.
- **Grounded and honest about limits.** [Realism](docs/REALISM.md) names the sources behind the
  model, lists the exact numbers the code uses now, reports where the simulation deliberately
  departs from the evidence, and sets out what comes later. Automated checks compare its
  47-row number table, 67 stored formula samples, prose formulas built from code constants,
  the README and design content counts, and the version claims with the live code in a
  98-check realism-doc group.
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

![Find realm or settlement dialog](docs/screenshots/find-dialog.png)

### The 3D world

| 3D title backdrop | 3D settlement |
| --- | --- |
| ![3D title backdrop](docs/screenshots/3d-title.png) | ![3D settlement](docs/screenshots/3d-settlement.png) |

![3D town close-up](docs/screenshots/3d-town-closeup.png)

These screenshots were rendered from the web export in headless Chromium with software
WebGL 2 (no GPU is available in the build sandbox). See [docs/VISUALS_3D.md](docs/VISUALS_3D.md)
for the full description of the 3D world, characters, clothing, settings and limits.

## Quick start

### Play in a browser (web export)

```bash
bash start_preview.sh   # also: bun run dev
```

This one command is idempotent and safe to run from any directory at any time. It starts
`preview_supervisor.sh` in its own session, which runs `dev_server.py` and starts it again
within about a second if the server process exits or is killed. Each server start downloads
Godot 4.8 only when no binary is found (put Godot on `PATH` or in `GODOT_BIN` to use your own
copy) and rebuilds `build/web` only when the export is missing or older than the game sources.
Running the command again reports the running server and waits for `/healthz`.
`bash start_preview.sh --foreground` (or `bun run preview:foreground`) runs the supervisor in
the terminal. The log is `$TMPDIR/worldseed-preview.log` (by default
`/tmp/worldseed-preview.log`). `python3 dev_server.py` still runs a single unsupervised
server in the foreground when you want that.

The preview server listens on **0.0.0.0:3000** (`HOST` and `PORT` override it), serves
`build/web` from the repository root, and answers `/healthz`. To rebuild without serving:

```bash
bun run build:web  # or: python3 dev_server.py --build-only
```

Open `http://localhost:3000/` in a modern browser. The export uses Godot's no-threads web
template, so no special cross-origin isolation setup is required (the dev server sends the headers
anyway).

**Cloud preview — Startup script:** this project's **Project settings → Startup script** is
set to `bash start_preview.sh` (project id `c2d8fd1b-d9cc-4d06-ab86-b605cd973a0d`; a second
project named World-Sim exists in the same account, so check the id before you edit). The
setting is stored with Freebuff, not in this repository or the sandbox; change it in the
Freebuff app under **Settings → Project settings** (use the full path to `start_preview.sh` if
the startup shell does not start in the repository folder). Freebuff's in-app help says the
script runs once in each new Cloud chat workspace before the agent starts; existing
workspaces are unchanged, and failed scripts are retried (so the command must be idempotent,
which `start_preview.sh` is). The command downloads Godot only when it is missing, rebuilds
`build/web` only when it is missing or older than the sources, starts the supervisor and exits
once `/healthz` answers (6 s from a clean post-reset state in the last test). The script must
exist in the workspace that runs it: each Cloud chat has its own copy of the project, and the
preview commits so far exist only on this chat's local branch, so push or merge them to the
default branch before you rely on the Startup script in a new chat. After a full sandbox reset, or a platform stop that kills every
process in this existing workspace, run `bash start_preview.sh` once and reload the preview
(0.5 s with an existing build, 6 s from a clean state in the last tests); a real machine
restart was not observed.
A killed or crashed server process needs no help: the supervisor brings it back in about one
second and a preview reload shows the game again. See `docs/PLAYTESTING.md` section 4 for the
setting record and the exact help text.

### Run from source

Open the folder in **Godot 4.8** and press **F5**, or run:

```bash
godot --path . --editor   # then press F5
```

The main scene is `res://scenes/main/Main.tscn`.

Maintainers can rebuild the Windows ZIP and its checksum with `python3 tools/package_windows.py`
(needs Godot 4.8 and its Windows export template; see the script's docstring).

### Controls

| Input | Action |
| --- | --- |
| Click citizen / building / settlement marker / district | Inspect that individual, structure, settlement or district |
| Click army banner / battle clash / rebel realm or revolt marker | Inspect the army, battle, breakaway realm or civil war |
| Double-click citizen, building, settlement or district | Smoothly focus the camera there |
| Follow button in an inspector | Track a citizen, settlement, notable or army with the camera |
| Drag / mouse wheel | Pan / zoom the map |
| `G` | Open God Tools (God Mode only) |
| `Space` | Pause or resume time |
| `0`, `1`, `2`, `3` | Pause, slow, normal, fast speed |
| `/` | Open Find to search for a realm or settlement |
| `F` | Fit the map to the screen |
| `T` | Open the chronicle |
| `Esc` | Close an open window; otherwise return to the world overview; otherwise pause or resume time |
| Top bar | Pause/speeds, + Month, + Year, + 10 Years, God Tools (God Mode), Powers, Atlas, Save, Settings, Help, Menu |
| Left rail | Switch between the twelve map layers; Find… searches realms and settlements; Fit Map recentres the view |

Full instructions are in the [User Guide](docs/USER_GUIDE.md) and inside the game's **How to Play**
window.

## Testing

The repository ships five headless Godot test entry points:

```bash
# 1308 data, simulation, causality, economy, diplomacy, war, armies, civil wars, Great Works,
# monuments, crown ambitions, citizen life, determinism, save integrity, realism-doc, save/load
# and 400-year soak checks (the soak runs three seeded 400-year worlds in parallel and took about
# about 6 minutes on the shared VM)
godot --headless --path . --script res://tests/run_tests.gd

# Quick run without the soak during development (about 30–40 seconds)
godot --headless --path . --script res://tests/run_tests.gd -- --no-soak

# Boots the real Main scene in an isolated test save folder, opens every dialog, switches roles,
# steps time, saves and loads, and invokes the Manage action handlers through the inspector
godot --headless --path . --script res://tests/ui_smoke.gd

# Deep-system tests: culture, religion, society, citizens, government, every God Mode
# action, role guards, population limits, and deep/legacy save round-trips
godot --headless --path . --script res://tests/deep_sim_tests.gd

# God Mode UI smoke: God role/world creation, every God Tools card, citizen/building/religion
# inspection, new layers, follow camera, settings, + Years
godot --headless --path . --script res://tests/ui_god_smoke.gd

# Performance benchmark: +1 month, +1 year, +10 years, +100 years, large population, many
# civilizations, large history, and a 1,000-year stress run (about 4 minutes for a full run;
# add `-- --only=plus_100_years` or `-- --out=/tmp/perf.json` to select scenarios or save JSON)
godot --headless --path . --script res://tests/perf_bench.gd
```

See `docs/PERF_REPORT.md` for measured before/after results and the profiling method.

Current result on Godot 4.8 Stable (Linux): **1308 passed, 0 failed** (1267 fast checks plus 41
soak checks, about 6–7 minutes on the shared VM), deep-system tests pass (**233 checks**), UI smoke
and God UI smoke exit with **0 errors**. The suite covers:

- data pack integrity and cross-references;
- world generation validity (4 seeds: sizes, neighbours, biomes, deposits, capitals, rulers);
- determinism of generation and of simulation over 5 years, fresh-world equality from the same
  seed, repeatable and separate named random streams, and identical twin worlds given the same
  Steward power;
- multi-seed long-run invariants and the event causal contract;
- production, real inventories, and supply/demand price response;
- interconnected economy systems: local market prices, production costs and profit, per-building
  labor staffing and sector wages, freight capacity and costs, in-transit shipments, trade pacts
  with tariffs and quotas, specialization, class wealth, Gini and poverty, input shortages,
  tool wear, disruptions, military supply, and save round-trips for all new state;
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
- Great Work monuments: completion raises a monument in the capital and records history, God
  Mode raising and its divine wording, already-complete/unknown/dead/non-God guards, active
  project preservation, ordering, save round-trips and ownership transfer, capital-less and
  legacy backfill without duplicates, and the God UI smoke's raise → map hover/click →
  inspector GREAT WORKS flow;
- save integrity: a two-stage save/load/resume chain, 17 damaged world shapes refused instead
  of half-loaded (truncated regions, wrong region coordinates, sparse or malformed region,
  settlement and realm records, missing settlements, bad dimensions, calendar or month,
  out-of-map or unknown-realm settlements, bad populations, malformed event entries, damaged
  random-stream state, damaged metadata, tampered binary copy), recovery from a valid backup
  when the primary save is structurally damaged, an intact binary copy rescuing a badly
  damaged readable world, binary-copy precedence and readable-JSON fallback;
- the 47-row number table, 67 stored formula samples and generated prose formulas in
  `docs/REALISM.md`, README and `docs/GAME_DESIGN.md` content counts and formulas, and version
  claims across `project.godot`, the title screen, help credit, user guide and changelog;
- laws, cooldowns, tax clamping, reforms, costs, and cooldowns;
- gifts, cooldowns, treaties, refusals, embargoes, and invalid kinds;
- war declaration, battles, invariants during war, negotiated peace and truces;
- on-map armies, battles and civil wars: seeded army materialization and battles, named
  commanders with traits and ambitions, ruler and population effects on army size, recruitment
  and disband population flows, upkeep and desertion, A* pathing and march attrition, battle
  outcomes and civilian losses, sieges, capture and occupation, every revolt cause and outcome
  (independence, autonomy, reform, crushed and negotiated), God Mode spawn/command/join/resolve
  actions and guards, save/load continuation and legacy-save backfill, snapshots and chronicle
  entries;
- crown ambitions: aim definitions and labels, adoption, ruler-change replacement, wonder and
  learning progress edge cases, impossible-aim avoidance after full mastery, fulfillment with
  linked chronicle entries, goal text, unchanged realm stats on fulfillment, save round-trips
  and legacy-save backfill;
- building, infrastructure upgrade, and founding a new settlement;
- save/load round-trip equality, backup recovery, corruption/newer-version/truncated rejection,
  settings persistence, and deterministic continuation after loading;
- culture identity, spread and transformation; religion founding, state faiths, reform, conversion,
  syncretism, schisms and long-run religious evolution; society types, class wealth, citizens'
  aspirations and personas; government changes; every God Mode action and role guard; population
  limit behavior; deep save round-trips and legacy-save backfill; God Mode UI flows and panels;
- identity, culture, religion and society (58 checks): all 8 culture data families complete; every
  living realm carries a full distinct identity with dialect, script, local foods, holidays,
  practices, traditions, norms, values, dress palette, architecture style, art motifs, music and
  geography tags; no two realms share the same profile; cultural borrowing adds loanwords and
  shared traditions; generations refresh historical memory, values and era; knowledge of writing
  turns oral culture into written script; every faith has symbols, institutions, ceremonies,
  traditions, scripture mode, leaders and communities; faith shapes holidays, architecture,
  clothing, music, art and values; a temple is a real place of worship, holy site, community
  anchor and named clergy post; charity doctrine and tolerance push laws; schisms create
  denominations with their own festival, tradition and ceremony reflected in identity; all ten
  requested society types plus nomadic and industrial exist with distinct institutions, laws,
  class power, modifiers, mobility and law preferences; legacy labels migrate; integrated annual
  simulation advances an identity generation and keeps a coherent story;
- citizen life and society (27 checks): household schema and links, six-part routines, seven
  neighborhoods, bounded decisions, deterministic 22-year life runs, estate inheritance and
  archives, save round-trips, legacy-save upgrade, archive lookup, household migration, local
  office persistence, widowed remarriage and newborn children with no income or possessions;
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
                       construction, civilization AI, effects, culture, religion,
                       society, citizen_life, government, God Mode
  saving/              SaveManager (atomic JSON + exact binary blob, slots, settings)
  map/                 WorldMap custom-drawn organic painted map with twelve layers,
                       animated features, settlements, citizens and camera focus/follow
  ui/                  App shell, HUD, inspector, overlays, theme, kit, charts
tests/                 Headless test suite, soak core/worker/entry, UI smoke test, developer probes
docs/                  Design, technical, inspiration, decisions, playtesting, roadmap, guide
dev_server.py          Preview server entry point: auto-builds and serves build/web on 0.0.0.0:3000
preview_supervisor.sh  Keeps one dev_server.py child alive and restarts it when it exits
start_preview.sh       Idempotent one-command start: detached supervisor + health wait
package.json           bun/npm scripts: dev, start, preview, preview:foreground, build:web
export_presets.cfg     Web (no-threads) export preset
```

## Documentation

- [User Guide](docs/USER_GUIDE.md) — how to play, read, and govern a world.
- [Game Design](docs/GAME_DESIGN.md) — pillars, roles, systems, content, balance, UI, limits.
- [Realism](docs/REALISM.md) — named sources, the numbers the code uses now, the 400-year soak
  targets it is calibrated against, and what comes later.
- [Technical Design](docs/TECHNICAL_DESIGN.md) — architecture, tick order, determinism, saves,
  event model, rendering, testing, and builds.
- [Game Inspiration](docs/GAME_INSPIRATION.md) — WorldBox and the eleven reference repositories,
  and what WORLDSEED borrowed (and did not).
- [Decisions](docs/DECISIONS.md) — architecture decision records and balance changes.
- [Playtesting](docs/PLAYTESTING.md) — automated results, browser verification notes, findings,
  balance probes, and a manual checklist.
- [Roadmap](docs/ROADMAP.md) — near- and long-term plans.
- [Changelog](CHANGELOG.md) — what is new in the unreleased 0.12 additions, 0.11.0, 0.10.0 and 0.9.0 and what was fixed along the way.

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
