# WORLDSEED — Game Inspiration

WORLDSEED was designed after reviewing **WorldBox** as the main inspiration and eleven public
civilization-simulation repositories. Public project descriptions and design notes were read for
ideas; **no code, assets, data, or text were copied** from any of these projects. WORLDSEED is an
original GDScript implementation with its own simulation model, data packs, interface, and
documentation.

## Primary inspiration: WorldBox

**WorldBox — God Simulator** (Maxim Karpenko) is the reference point for the feel of the game:

- A living pixel/world sandbox seen from above, where civilizations grow, build, trade, fight, and
  collapse without a scripted campaign.
- The pleasure of watching tiny realms expand and interact, then poking the world with powers and
  watching consequences ripple.
- Clear visual identity: territory colours, settlement markers, small readable labels, and a
  world that is legible at a glance.
- A light, calm tone even while disasters and wars happen; the player is not forced into a
  fail-state.

**What WORLDSEED borrowed conceptually:** the god-sandbox fantasy, top-down 2D map with coloured
realms and settlement markers, role-based interaction (watch vs. intervene), world powers with
cooldowns, and procedural worlds from seeds.

**Where WORLDSEED deliberately differs:**

- **Model-first realism:** WorldBox favours fast, readable sandbox rules. WORLDSEED tries to let
  every visible number stand on a material chain: real inventories for 20 goods, 30 buildings with
  inputs/outputs, supply-and-demand prices, trade routes carrying cargo, taxes and upkeep,
  food coverage and spoilage, class structure, need satisfaction, migration, and named rulers.
- **A causal record instead of a leaderboard:** every event explains what happened, where, when,
  who, why (with linked earlier entries), and what followed. The chronicle is a first-class
  window, not a toast feed.
- **Ten analytical map layers** instead of one political/terrain view, so the same world can be
  read through demographics, climate, resources, economy, infrastructure, trade, culture, and
  environment.
- **A strategy-detail inspector and atlas** for players who want to understand the numbers behind
  the map, while keeping the steward/observer experience calm.
- **Web-first delivery** with a no-threads build, plus deterministic seeded worlds and exact
  save/load continuation.

## Reference repositories

These eleven projects were reviewed for inspiration. They fall into a few broad schools of
civilization simulation. The "Borrowed" column lists design ideas, not code.

### 1. Common Ground — `fraferra/agents-world`

A multi-agent world project exploring how autonomous agents with their own goals and memories
inhabit a shared world. **Inspiration:** treating each actor as having persistent memory and
goals rather than reacting only to a global script. **Borrowed:** named individuals with
histories and role-specific goals (rulers, governors, notables); "goals" shown on realm panels.
**Not borrowed:** LLM-driven agents (WORLDSEED is fully deterministic and offline).

### 2. CYMONIA — `SignalLayerLabs/CYMONIA`

A civilization-simulation project in the autonomous-agent tradition, focused on emergent
societal behaviour arising from many interacting decisions. **Inspiration:** systems should
produce stories nobody typed in advance. **Borrowed:** quarterly strategic AI with personality,
material needs, and opportunity costs; decision logs that make AI choices inspectable.
**Not borrowed:** any specific agent architecture or external model calls.

### 3. Agent-Based Civilization Simulation — `acarbayk/agent-based-civilization-simulation`

An explicitly agent-based approach to civilization dynamics: populations of agents interacting
through local rules generate macro patterns. **Inspiration:** macro statistics (prices,
migrations, wars) should be traceable to individual decisions and material conditions.
**Borrowed:** individual settler/agent reasoning inside a supply-and-demand economy; local
interaction on a hex map; showing decisions and their causes in the chronicle. **Not borrowed:**
per-person agent pools (WORLDSEED uses cohorts, classes, and named individuals for performance).

### 4. AI Civilization Simulation — `onederlnd/ai-simulation`

An experiment in simulating civilizations with AI-directed decision-making. **Inspiration:**
leaders' personalities should visibly bend policy — cautious realms recover differently from
reckless ones. **Borrowed:** ruler traits and skills feeding research focus, building utility,
war scores, succession, and diplomacy charm; personality vectors on realms.
**Not borrowed:** generative AI for events; all events arise from simulation rules.

### 5. AgentCiv — `agentciv/agentciv`

A framework for agent civilizations, emphasizing modular roles and interactions. **Inspiration:**
clear role separation and inspectable state. **Borrowed:** separation of rulers, governors,
officials, scholars, merchants, and other notables, each with skills and effects (for example,
governors affecting admin efficiency); role-gated player actions. **Not borrowed:** its agent
framework, message-passing design, or code.

### 6. Project Doxa — `SpaceCypher/doxa`

A civilization/world simulation project exploring ideas, beliefs, and societal dynamics.
**Inspiration:** culture and ideas are more than decoration — they should shape diplomacy and
research. **Borrowed:** cultures (8) with naming styles and value profiles; knowledge diffusion
through treaties and contact; "spread of ideas" reflected in technology diffusion events and
policy choices. **Not borrowed:** any belief-system simulation (religion is explicitly out of
scope for 0.9.0).

### 7. Aurelia — `ousiaresearch/aurelia`

A civilization simulation project exploring long-run societal development and institutional
change. **Inspiration:** institutions should evolve over long timelines. **Borrowed:**
governments with different succession/modifiers, reforms, legitimacy and stability, laws,
factions, crisis handling, and possible secession; technology eras. **Not borrowed:** its specific
world model or code.

### 8. Manyworld — `manyai-labs/manyworld`

A multi-world simulation project experimenting with many simulated worlds and scenarios.
**Inspiration:** worlds should be cheap to generate, comparable, and reproducible. **Borrowed:**
seeded deterministic generation, three world sizes and option ranges, a "New World" dialog with a
real generated preview, and a showcase seed for the title backdrop. **Not borrowed:** LLM-based
world generation or its engine/tooling.

### 9. Earth Civilization Chronicle — `jasonmayg/earth-civilization`

A chronicle-style project presenting civilization history as a readable record of events.
**Inspiration:** history should be presented as connected entries, not an undifferentiated log.
**Borrowed:** the causal chronicle format — every entry has what/where/when/who, causes, immediate
effects, and clickable "caused by" / "followed by" links; compaction that preserves chains; the
ticker and Timeline entry points. **Not borrowed:** any dataset, Earth timeline content, or code.

### 10. Prosperity Wars — `Nashet/Prosperity-Wars`

A grand-strategy simulation project combining economies, prosperity, and warfare. **Inspiration:**
economy and war must be one system; armies need funding and wars have material costs and
exhaustion. **Borrowed:** war exhaustion, military upkeep, treasuries paying for war and peace,
war score and occupation, truces, and economy-driven war decisions; trade routes that war and
embargoes disrupt. **Not borrowed:** its map engine, UI, or code.

### 11. CivSim — `v0id-core/civilization-sim`

A compact civilization simulation project focused on core systems: growth, resources, expansion,
and interaction. **Inspiration:** a small set of interlocking systems can carry a surprising
amount of emergent behaviour; readable code and data matter. **Borrowed:** the plan to keep the
simulation as small static GDScript systems with data-driven content and a formal headless test
suite that checks invariants over multiple seeds. **Not borrowed:** its architecture or code.

## What WORLDSEED took from each tradition

| Theme | Inspiring references | WORLDSEED expression |
| --- | --- | --- |
| God-sandbox feel and readability | WorldBox | 2D hex map, realm colours, settlement markers, roles, world powers, calm dark-gold UI |
| Autonomous actors with memory/goals | Common Ground, AgentCiv, ai-simulation | Rulers and notables with traits, skills, histories, and goals; decision logs |
| Emergent macro patterns from local rules | CYMONIA, agent-based simulation, CivSim | Material economy, needs, migration, trade, social classes, AI quarterly decisions |
| Institutions over long timelines | Aurelia, Doxa | Governments, laws, legitimacy, factions, reforms, secession, technology eras, diffusion, exclusive Great Works traditions with authored effects |
| Reproducible many-world scenarios | Manyworld | Deterministic seeded generation, preview dialog, sizes/volatility controls, showcase world |
| History as connected record | Earth Civilization Chronicle | Causal chronicle with `cause_ids`/`followed_by`, cause detail panel, linked event tests |
| Economy and war as one system | Prosperity Wars | Budgets, upkeep, war exhaustion, occupation, truces, trade route disruption |
| Small readable systems + tests | CivSim | Static simulation modules, JSON data packs, 572 automated checks plus UI smoke test |

## Attribution and independence

WORLDSEED is an independent work. Names, descriptions, and project goals of the repositories above
belong to their authors. No repository was forked, vendored, or copied. The only third-party
assets in this repository are the two SIL Open Font License font families in `assets/fonts/` and
the Godot Engine itself (MIT).
