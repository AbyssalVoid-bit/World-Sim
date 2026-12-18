# WORLDSEED — User Guide

This guide explains how to start a world, read the interface, and act in it. It matches version
0.11.0.

## 1. Starting a world

When the game opens you see the title screen over a real, freshly generated backdrop world.

- **Continue** appears when a save already exists. It loads the newest save (autosave or slot).
- **New World** opens the world creation dialog.
- **Load World** lists the autosave and six slots, with load, restore, and delete actions.
- **How to Play** opens the in-game guide.
- **Settings** opens display and accessibility options.
- **Quit** is shown only in desktop builds.

### The New World dialog

1. **Seed** — type any number or word (words are hashed into a seed), or press **Random**. The same
   seed and options always produce the same world.
2. **World size** — Small (32×20 districts), Standard (40×25), or Large (50×30). Smaller worlds run
   faster; larger worlds hold more realms and longer trade routes.
3. **Land share** — how much of the map is land (32%–58%; default 44%).
4. **Realms** — how many civilizations to found at the dawn (2–9).
5. **World volatility** — scales the frequency and severity of disasters, epidemics, and crises
   (0.5×–1.5×).
6. **Your role** — Observer, Steward, Manage, or God Mode (see below). Choosing **Manage** opens a
   list of the realms in the preview so you can choose the one you will govern.
7. **Preview** — the right side shows the actual generated world: name, seed, district count, land
   districts, number of realms founded, starting people, biome counts, and the realms themselves
   with their culture, society type, government, faith, ruler, and starting population.

Press **Create World** to begin. Generation takes well under a second.

## 2. The four roles

### Observer

Watch only. Civilizations rule themselves, make war and peace, trade, research, and change
government without your hand. Armies march, fight, besiege and change hands on the map, and
disloyal provinces can rise in civil war. The world still runs on its own if you never press
anything; click any army, battle, revolt or breakaway realm to inspect it, and use **Follow**
in an army's inspector to track it with the camera.

### Steward

You cannot edit realms, but you can call four gentle **world powers** from the **Powers** window.
Select a valid target on the map first, then use a power. Powers are recorded as events in the
chronicle and have cooldowns measured in months:

| Power | Target | Cooldown | Effect |
| --- | --- | --- | --- |
| Gentle Rains | Land district (or a settlement or district with a settlement) | 24 months | Ends a drought if one is active; raises soil health (+0.07) and woodland (+0.015), lifts settlement satisfaction, and gives 4 months of disaster calm. |
| Bountiful Harvest | Settlement (or a district whose settlement it is) | 48 months | Adds grain, vegetables, and livestock scaled to the population to the granary, and raises soil health (+0.04). |
| Spark of Insight | Realm (or its settlement, an owned district, a notable, a trade route, or a war it fights) | 36 months | Adds 28 research points to the realm's current focus (choosing a focus first if none is set). After the realm masters every science, adds 50 progress to its active Great Work; refused without an active work. |
| Aid Caravan | Settlement (or a district whose settlement it is) | 18 months | Adds grain, vegetables, clothing, tools, timber, and stone to the settlement and 12 gold to its realm's treasury. |

The Powers window tells you whether each power is ready, recovering, or needs a different
selection.

### Manage

You rule **one realm**; all other realms remain autonomous. Select your capital or settlements to:

- **Build** new buildings and **upgrade** existing ones (costs are paid from the realm treasury and
  the settlement's real stock of goods).
- **Improve roads and bridges** to raise infrastructure (up to 100%).
- **Found a new settlement** at a suggested site within three land steps, if the treasury and the
  origin settlement hold the required pioneers' goods and food.
- Open your **realm panel** to change the **tax rate** (5%–40%), toggle **laws** (when requirements
  and cooldowns allow), choose **research focus**, **reform the government** (costs 30 gold, needs
  stability and a long cooldown), and conduct **diplomacy** with other realms: send gifts, propose
  non-aggression pacts, trade agreements, or alliances, impose or lift embargoes, propose unions,
  declare war, or sue for peace.
- After your realm has mastered all 37 known sciences, the **Great Works** section of the realm
  panel lets you start one long national project at a time. Each costs gold and pooled goods
  from your settlements, takes years, and gives a permanent bonus and prestige when finished.
  Four common works are open at mastery. Three exclusive traditions each offer three branch works:
  **Commerce and Communications**, **Industry and Enterprise**, and **Civic and Culture**. Starting
  the first branch work commits your realm to that tradition and locks the other two, so the realm
  can complete at most seven works. The final work of each tradition is a capstone that requires
  six earlier completions and takes many decades to build. Completing a work raises a monument
  in your capital: hover it on the map for its tooltip, click it to open the settlement, and find
  it listed under **Great Works** in the settlement panel.

### God Mode

Direct control of the living simulation without a reset. Open **God Tools** from the top bar or
press `G`. The panel pauses the world while it is open. Select a realm, settlement, district,
citizen, notable or building on the map first: the card at the top shows the current target.
Every action validates its target, changes real simulation state, records a chronicle event and
toasts the result. With nothing selected, cards that need a target show a hint instead of acting.

- **Create and destroy** — create a new realm on free land (name, culture, government, starting
  people), destroy the selected realm, found a settlement in the selected district, claim a free
  district for the selected realm, or build a settlement on free land.
- **Population, resources and treasury** — add or set people in the selected settlement, add or
  set any stored resource (grain, timber, stone, tools, and so on), or add to / set / take the
  selected realm's gold.
- **Terrain and climate** — with a district selected: raise mountains, level land, sink a bay,
  raise land, carve a river, plant a forest, bless soil, shift temperature or rainfall, or clear
  an anomaly. The 3D map refreshes the changed district in place (a carved river becomes a
  water channel between districts), while the God Tools window stays open; no save or load
  is needed.
- **Faith and culture** — plant a new faith (name, deity, doctrine, prophet, converted share, as
  minority or state religion), reform the majority faith (new doctrine, tolerance, secular turn),
  or transform the realm's culture (name, architecture, language).
- **Government and leaders** — change the constitution by decree, election, coup or revolution;
  replace the ruler with a chosen trait, inspire the current ruler, or grant charisma.
- **Technology and laws** — grant or revoke any science, or enact and repeal any law.
- **Diplomacy and war** — force or lift trade pacts, non-aggression pacts, alliances, embargoes
  and unions with another realm, and start or end wars.
- **Armies and civil wars** — the military card spawns an army in the selected district (choose
  owner and soldiers), strengthens, marches, besieges, holds or disbands the selected army, and
  triggers a rebellion or civil war in the selected realm with a cause and optional rebel name.
  A newly spawned army holds its post until you give it a new order. Select an army to pin it,
  then pick a **March / siege destination** in the list or select a district or settlement on the
  map; the pinned army stays selected while you choose the destination. **Hold Position** keeps
  the army in its district (and lifts any siege there), **Clear Pinned Army** releases the pin.
  When a civil war is active it can be resolved as independence, autonomy, reforms or suppression,
  and the selected realm can be made to join the rebels or the parent realm. All of it happens
  live without resetting the world.
- **Great Works and monuments** — pick any Great Work and raise it for the selected realm by
  divine will. The work completes at once, applies its effects and prestige, and places its
  monument in the realm's capital (or reports that no capital stands to hold it). Any project
  already under construction is left untouched, and a work that is already complete cannot be
  raised again.
- **Shape history** — trigger a golden age, plague, migration wave, religious revival, a general
  unrest crisis (labelled Rebellion) or a great discovery in the selected realm. These use the
  same condition-driven event pipeline and cause chains as natural events. For a real breakaway
  civil war with territory and armies, use **Armies and civil wars → Trigger Revolt** instead.

Every change appears immediately in the map, inspector, Atlas and chronicle. The simulation
resumes from the new state when the panel closes.

## 3. Reading the screen

### Top bar

- Left: world name and date line, including era, role, and people (or "Manage · your realm").
- Centre: **Pause** / speeds **1×**, **2×**, **3×**, **+ Month**, **+ Year**, **+ 10 Years**. Stepping
  time pauses automatic time so you can read the results; **+ 10 Years** simulates a decade at once.
- Right: **God Tools** (God Mode only), **Powers**, **Atlas**, **Save**, **Settings**, **Help**, **Menu**.

Keyboard: `Space` pauses or resumes, `0`–`3` set the speed, `F` fits the map, `T` opens the chronicle, `/` opens Find, `G` opens God Tools in God Mode, and `Esc` closes an open window; with no window it returns to the world overview, and on the overview it pauses or resumes time.

A trade route selected on the Trade layer counts as its first settlement for powers and inspection; selecting a war counts as the war's attacker for realm powers.

### Left rail — twelve map layers

| Layer | What it shows |
| --- | --- |
| Terrain | Biomes, rivers, lakes, relief, and unclaimed land. |
| Political | Realm territory tint and borders, settlement markers. |
| Population | Settlement population markers and empty districts. |
| Climate | Temperature and rainfall bands. |
| Resources | Resource deposits, fertility, and forest. |
| Economy | Production, wealth, and market activity. |
| Infrastructure | Road/administration quality and settlement infrastructure. |
| Trade | Active trade routes, animated caravans and boats, and their volume. |
| Culture | Cultural identities and their reach. |
| Religion | Faiths, state religions and local belief mixes. |
| Society | Society types, class structure and social character. |
| Environment | Soil health, forest cover, pollution, and active anomalies. |

Hover citizens, buildings and districts for layer-aware tooltips. Click a citizen, building,
settlement or district to inspect it. **Double-click** any of them to smoothly focus the camera.
**Find…** (below the rail, or the `/` key) opens a search dialog for living realms and
settlements. Type part of a realm, ruler or culture name to find realms, or part of a settlement
or realm name to find settlements. Choose **Show** (or press Enter for the first match) to close
the dialog, select that result, release any camera follow and move the camera to the settlement
or realm capital. Live counts show the matches, a no-match message names the query, and the last
query is selected when you reopen the dialog so typing replaces it, and one Escape closes the
dialog even while the search field has focus. **Fit Map** (below the rail) recentres the view;
drag to pan and use the wheel to zoom around the pointer. The lower-left hint lists the controls. The map itself is a painted, living view:
organic coastlines, textured biomes, individual trees, mountain relief, animated rivers, roads,
bridges, trade routes, caravans, boats, birds, smoke, fields, ports and settlement buildings that
grow with population, tier and culture. Completed Great Works stand above their capital as
monuments: marble-and-gold structures shaped by the work's kind at close zoom, or coloured diamond
markers at wide view; hover one for its name and click it to open the settlement. Citizens move
around their settlements at close zoom: core citizens and household members follow their daily
routine between home, work, market, fields, temple and square, and other townsfolk add life to
large settlements. Hover a person to see their life summary, current activity, mood and needs.
Zoom in further or select Follow to track one; zooming the map while following an army or
citizen cancels follow mode and shows a short notice.

### Inspector (right side)

Click a settlement marker to inspect the settlement, or click any district for its district panel.
The inspector always shows a world overview when nothing else is selected, and changes according
to the selection:

- **World overview** — totals, recent events with clickable entries, charts (people, grain price),
  and role hints.
- **Citizen** — life overview (age, life stage, household role, occupation, employment, home,
  income, wealth and living standard), eight need bars and preferences, aspiration, current
  seasonal activity, recent choices and reasons, personality and beliefs, eight skill bars,
  education, literacy, mentor and career history, possessions, six-part daily routine, clickable
  family, household and bond links (spouses, parents, children, siblings, household members,
  friends, rivals, neighbors, mentors and apprentices; dependents are listed by name), seven
  opinion bars, life history, and place/community links to the
  settlement, neighborhood and realm. Use **Follow** to track the person on the map and in the 3D
  town. Followed people walk and work on their real daily schedule; if they die, follow stops with
  a notice. The deep life layer covers representative citizens and their household members, not
  every inhabitant; the rest of the population stays in cohorts. Former residents are remembered
  in the settlement archive.
- **Building** — name, level, category, jobs, upkeep, effects, next-level cost, and buttons to open
  its settlement or realm.
- **Religion** — deity, founder and prophet, origin, doctrines, sacred text, clergy, rituals,
  festivals, holy sites, denominations, influence, tolerance, and realm/settlement distributions.
- **District** — biome, owner, terrain, fertility, deposits, anomalies, and local history.
- **Settlement** — population, housing, satisfaction, food coverage and months stored, clothing,
  infrastructure, workforce and unemployment, trade, treasury/wealth, income and taxes, governor,
  public services, buildings, **Great Works** monuments, stores, class satisfaction, local culture and faith mix,
  neighborhoods with quality, level, residents and projects, people (core citizens and household
  members) with the archive count, and local events. In Manage mode, your own settlements also show the
  action list (build, upgrade, roads, founding sites). In God Mode the God Tools modal can act on
  the selected settlement or district.
- **Realm** — population, settlements and districts, stability, average satisfaction, food
  security, legitimacy, treasury, income/expenses, tax rate, army, prestige, administration load,
  unrest, government and society type, ruler card, culture identity, faith mix and religious
  policy, social classes and mobility, representative citizens, current goals, settlements list,
  notables, laws, technology and research, **Great Works** (locked until mastery; then the chosen
  tradition, completed count, active project progress and gains, and start buttons in Manage mode
  with locked rival works explained), recent decisions, and relations with every other realm
  (score, bar, reasons, treaty/war status, and buttons for gifts, treaties, embargoes, unions,
  war, and peace where your role allows).
- **Notable person** — role, age, traits, skills, background, aspiration, personality, values,
  fear, loyalties, faith, culture, family, life history, and Follow where applicable.
- **War** — attacker, defender, start year, war score, exhaustion, casualties, battles, cause and
  linked causes, turning points, active armies and peace. Civil wars show their revolt cause,
  rebel realm and outcome.
- **Army** — name, realm (rebel realms included), commander with traits, personality and ambition,
  strength and morale bars, supply, status, region, home, target, path, casualties/kills, battles
  fought, and a **Follow army with camera** button. In God Mode the same panel's modal offers
  orders.
- **Battle** — place, district, terrain and fortification bonus, both armies and commanders,
  starting and current strength, rounds, losses, morale, status, outcome summary and linked
  chronicle entries, plus a button to open the war.
- **Revolt / breakaway realm** — cause, parent realm, rebel realm, ruler/leader, capital, districts,
  start year, war, risk at start, outcome, and summary text, with buttons to open the rebel realm,
  parent realm, war or capital settlement.
- **Trade route** — endpoints, realms, goods and volumes, value, and status.

Bars use green, amber, and red colours by health. Charts are drawn from yearly snapshots recorded
by the simulation. The inspector updates every month while time runs, so pause time (Space)
before scrolling through long building, diplomacy, or chronicle lists.

### Ticker

The bottom bar shows the latest important chronicle entry. Click the headline to open it in the
chronicle, or press **Timeline** to open the chronicle at the latest entry.

## 4. The chronicle

Open it from **T** or **Timeline**. Filter entries by type (All, Wars, Diplomacy, Politics, Economy,
Technology, Great Works, Settlement, Disaster, Environment, Culture, Religion, Society, Migration,
Founding). Select any entry on the left to read it on the right:

- **Where** — location text, with buttons for the settlement, district, and involved realms. Dead
  realms are shown as "(gone)".
- **Why it happened** — numbered causes and clickable earlier entries recorded in `cause_ids`.
- **What happened at once** — the immediate consequences.
- **What followed** — clickable later entries linked through `followed_by`.

Buttons for settlements and living realms close the chronicle and select that object so you can
continue exploring. If no cause or consequence was ever recorded, the panel says so plainly.

## 5. World Atlas

The **Atlas** collects the world's state in one scrollable window:

- **Great realms** — ranked by population with districts, towns, techs, Great Works completed,
  stability, treasury, and army. Click a realm name to inspect it.
- **Great Works** — each realm that has mastered all sciences, its chosen tradition, completed
  count, and its active project with progress. Before any realm reaches mastery, this section
  explains how Great Works unlock.
- **Wars** — active wars with start year, war score, battles, dead, and cause. **View** jumps to
  the war panel.
- **Diplomacy between realms** — every pair with mutual relation, treaty/embargo/war status.
- **Busiest trade routes** — top eight active routes with cargo and value.
- **Long trends** — charts for People, Grain price, Trade value, and Food coverage (population-
  weighted yearly averages).

Use the scrollbar or mouse wheel to move through the window; **Open Full Chronicle** is at the
bottom.

## 6. Late-game progression and war

- **Great Works:** when a realm masters all 37 sciences (about years 203–240; measured 204–239
  for the first realm in the soak profiles), research keeps its value: each month the active
  Great Work gains `0.6 + research points × 0.10 + average admin efficiency × 0.7` progress
  (capstone projects cap the research-point term at the equivalent of 50 points, so the final
  works stay multi-decade efforts even for very learned realms).
  Completion is permanent, grants prestige, applies modifiers to the whole realm, and records
  linked Great Works events in the Chronicle. Thirteen works exist: four common works open at
  mastery, plus three branch works in each of the exclusive traditions **Commerce and
  Communications** (Central Bank, Telegraph and Post Service, Grand Exchange), **Industry and
  Enterprise** (Model Ironworks, Grand Exposition, National Steelworks), and **Civic and Culture**
  (Civil Service College, National Museum, National University). Starting a branch work locks the
  realm into that tradition and closes the other two; rival branch works show the tradition reason
  instead of a Start button. Branch works unlock at 2 earlier completions, except the second
  Commerce and Industry works at 5 (both Civic branch works unlock at 2); each tradition's
  capstone unlocks at 6 completions and has a much larger effort (6,600–9,000), so it can take
  decades and remain under construction at year 400. Branch works carry small, tradition-specific
  effects (finance, trade and communications for Commerce; production and engineering for
  Industry; administration, culture and learning for Civic), and capstones keep different prestige
  and effects, so traditions finish on different paths and with different prestige totals rather
  than one uniform maximum (the latest 400-year soaks end with spreads of 24–74 prestige points).
  There is no upkeep or abandonment rule; a chosen tradition simply forecloses rival branch works.
  The panel counts completed works against the realm's accessible works (13 before choosing a
  tradition, 7 after), shows the full path as complete once all seven are done, and no longer offers
  a start button for closed branch works. The log of completed works is in the realm panel and the
  Atlas.
- **Age of Great Works:** once every living realm has mastered all sciences (or, if late civil
  wars leave small successor states one science behind, while at least one realm is fully learned
  and every other realm is within one science) and the living realms have completed at least
  twice as many Great Works as there are living realms, the world era advances to
  **Age of Great Works**. Breakaway realms inherit known sciences at secession and share later
  discoveries with their parent while at peace.
- **Truces and war weariness:** peace now brings a truce of 12 years plus 4 years for each earlier
  war between the same pair in the last 60 years (maximum 32 years), with a 15-year war cooldown.
  Autonomous rulers also avoid new wars after recent campaigns and against recent targets, so
  wars are fewer and more decisive.
- **Living warfare on the map:** each realm recruits and maintains a field army from real
  population and pays its upkeep monthly. Armies march along terrain-weighted paths, take
  attrition, intercept hostile armies and fight multi-round battles decided by strength,
  commander, technology, morale, terrain, rivers and walls; they besiege settlements over months
  and capture them or withdraw. Captured settlements change hands, stay with the captor at peace,
  and a decisive war without occupied ground takes a frontier district as indemnity. Armies
  appear as animated banners and figures in realm or rebel colours with strength bars; battles
  show a clash animation and outcome; sieges, occupied districts and rebel borders are marked.
  In Observer, Steward and Manage worlds, field armies follow automatic operational orders
  (intercept, march, siege, retire, reinforce); their rulers still make the diplomatic choices.
  In Manage mode you direct your realm's building, research, laws and diplomacy while its
  generals handle field operations.
- **Civil wars and rebellions:** when class discontent, religious or cultural minority pressure,
  frontier distance, weak stability or a pretender's ambition pushes risk past the threshold, a
  real breakaway realm rises with territory, capital, ruler, army, colours and a civil war. The
  war is fought by the same armies and sieges. It ends in independence, autonomy, reform or
  suppression, changing borders, government, ruler, laws and autonomy; a realm that wins
  independence keeps its own government, ruler and laws and makes peace with its former parent,
  and its panel labels it an independent former breakaway. Watch for the red rebel standard above the
  rebel capital and the red rebel borders: click the standard, rebel-held land, or the breakaway
  realm's settlement or army to inspect it, and use the timeline's **Wars** filter to follow
  battles, captures, civil wars and outcomes. Occupation hatching lasts only while the war that
  caused it continues; captured districts stay with their holder after peace.

## 7. Saving and loading

- The game **autosaves once per year**, when you use **Menu → Autosave and Return to Main Menu**, and when you save manually from the game menu.
- **Save** opens six numbered slots plus the autosave. **Save Here** writes the current world into
  a slot. Overwriting a slot keeps the previous save as a backup.
- **Load** opens the same list. A slot whose main file is damaged or structurally incomplete is
  shown in amber and loads its backup automatically ("Restore Backup").
- Writes are atomic: the game writes a temporary file, verifies it, then replaces the slot.
- Saves from a newer version, unknown formats, truncated files, structurally damaged worlds,
  and doubly damaged slots are refused with a readable message instead of being half-loaded.
- Display settings are saved separately and never affect worlds.

On the web, saves live in the browser's local storage for this site. Clearing site data removes
them.

## 8. Settings and accessibility

- **High contrast** — brighter text and borders, stronger map outlines, darker title backdrop.
- **Colorblind-safe realm palette** — replaces realm colours with a palette that stays distinct for
  the most common forms of colour blindness, everywhere realm colours appear.
- **Graphics quality** — Low, Medium, High, or Custom. Low uses a coarser 3D terrain, fewer
  trees, no grass, shadows, fog or smoke and a lower render scale; Medium balances detail and
speed; High adds finer terrain, full foliage, larger shadows, glow, fog and more townsfolk.
Custom exposes separate **Shadows**, **Foliage density** (Light, Medium, Full), **3D render
scale** (Fast 78%, Balanced 90%, Full 100%), **Rich citizens** and **Automatic performance
scaling** switches. With Automatic performance scaling on, the game lowers the 3D render
scale in steps, then turns shadows off, when frames stay slow, and restores them when frames
are fast again.
- **3D camera** — drag to pan, scroll to zoom toward the cursor, Q / E (or the rail buttons)
to rotate, Page Up / Page Down to tilt. Click a settlement, building or citizen to inspect
it; double-click to focus and zoom onto it.
- **Animated citizens and traffic** — show or hide moving citizens in settlements, plus caravans
  and boats.
- **Clouds and drifting weather** — show or hide slow cloud shadows and drifting sea mist on
  the legacy 2D map view. It does not change the 3D scene.
- **World population limit** — soft simulation cap: No limit, or 5,000 / 20,000 / 60,000 people.
  Above the cap, births slow sharply and growth eases toward it; nobody is removed. Use a lower
  cap on slow machines for faster long campaigns.
- **Reduced motion** — removes toast fades, camera/effect motion, map animation and drifting
  clouds, keeping interface changes abrupt. Camera follow still tracks its target: it snaps the
  view instead of easing, and keeps redrawing while the target moves. In 3D it also stops
  wind, water motion, mill sails, smoke and crowd walking.
- **Text size** — Small (90%), Normal (100%), Large (115%).
- **Restore Defaults** returns all display settings to their defaults.

Settings are saved on the device at once. Render scale, shadows, foliage density, rich
citizens, smoke, motion and wind changes apply immediately. Terrain detail (grid size) and
town detail (house count and smoke vents) use the chosen graphics quality the next time a
world is loaded or started.

## 9. Tips for new players

- Start as **Observer** on Standard size with 6 realms to watch the world develop, then try
  **Steward** powers on a district that is suffering a drought or a settlement that is hungry.
- In **Manage** mode, check **Food coverage** and **Food months stored** first. Build or upgrade
  cropland, market gardens, wells, and storehouses before expanding. Watch the **treasury** and the
  real goods in your capital: buildings cost both gold and materials.
- Read the **relations reasons** in the realm panel before proposing a treaty. Gifts raise goodwill
  but have a cooldown; an embargo blocks new treaties.
- In the chronicle, follow "What followed" links from a disaster or a bad harvest to see how one
  shock moves prices, migration, and politics.
- Use **+ Year** or **+ 10 Years** while paused to advance time and compare the Atlas charts.
- Try **God Mode** to test a what-if: plant a minority faith in a stable realm, reform it into a
  secular society, reshape a district into mountains or a river, change a government, then close
  God Tools, resume time and watch the consequences in the chronicle and on the map.

## 10. Troubleshooting

- **The web build shows a blank page** — make sure you are serving the exported folder over HTTP
  (for example with `bun run dev` or `python3 dev_server.py`), not opening `index.html` from disk. Check that
  `index.wasm` and `index.pck` are served next to `index.html`.
- **Keyboard shortcuts do nothing** — click once on the game canvas so the browser gives it focus.
- **A modal closed when I clicked outside it** — click inside the dialog to keep it open; click
  Close or press Esc to leave.
- **Performance on large worlds** — Small worlds simulate several times faster than Large worlds.
  Reduce the speed or use + Month / + Year stepping, choose a lower **Graphics quality**, turn off
  **Animated citizens** or **Clouds**, or set a **Population limit** in Settings.
- **A save will not load** — read the message in the dialog. A damaged primary file automatically
  falls back to its backup; if both are damaged, the slot is refused and can be deleted.

## 11. Credits

Game design, code, data packs, and documentation: WORLDSEED contributors. Fonts: Cormorant Garamond
by Christian Thalmann and Manrope by Mikhail Sharanda, both under the SIL Open Font License 1.1.
Engine: Godot Engine (MIT).
