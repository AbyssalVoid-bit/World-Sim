# WORLDSEED — Roadmap

This roadmap is a direction, not a promise. Items are ordered by expected value.

## 0.9.x — Hardening the first release

**Goal:** make the existing systems trustworthy under long and unusual play.

- Dedicated scenario tests for war outcomes (territory transfer, occupation, elimination,
  suing for peace as AI and player) and for secession/crisis paths.
- Expanded browser automation for every action button (build, found, laws, taxes, research,
  reform, diplomacy, war/peace, powers) with screenshots as regression checks.
- Balance pass on war frequency and event variety in Small/Standard early game; review disaster
  dominance in the ticker; add trade and construction milestone events.
- Load modal and delete flows in browser testing; optional "are you sure?" for overwriting or
  deleting occupied slots.
- Performance profiling on Large worlds (50×30, 8 realms) over 100+ years; optimise the hottest
  systems (quarterly AI, diplomacy, economy) and consider lazy evaluation for distant settlements.
- Save-format hardening: add a migration hook test and a documented upgrade path when
  `SAVE_VERSION` increments; optionally add export/import of a single save string.
- Clean up zero-value quirks (duplicate/unreachable branches in a few simulation helpers) and
  finish API docs on simulation modules.

## 0.10 — More living detail

**Goal:** deepen the stories the simulation can tell without diluting readability.

- **Religion and beliefs:** shrines/temples, faith communities, conversion, tolerance laws, and
  legitimacy effects; festivals and pilgrimages as cultural events.
- **Culture depth:** cultural traits that change over time through contact, art and architecture
  buildings, language shifts in names when cultures mix.
- **Trade caravans and shipping:** visible route pulses/animations on the Trade layer, blockade
  and piracy events, port buildings, and route disruption as a war aim.
- **Climate and ecology:** longer climate cycles, deforestation and reforestation feedback,
  overfishing, soil exhaustion and conservation laws, migration driven by environmental change.
- **Better AI narratives:** rulers with ambitions (unify a region, build a wonder, avenge a
  defeat), realm goals shown in the inspector, and AI decisions that reference those goals.
- **Map readability:** settlement label decluttering at low zoom, optional icon toggles, search
  for realm/settlement, clickable trade routes and war arrows.

## 0.11 — Interface, onboarding, and accessibility

- Guided first-world hints that explain layers, the ticker, and the chronicle without blocking.
- Full keyboard navigation (focus traversal, visible focus rings, shortcuts for every top-bar
  action) and a dedicated shortcuts sheet.
- Audio: gentle ambient bed, UI clicks, and opt-out volume controls; no music required to play.
- Localization-ready string extraction with at least one additional language.
- Colorblind simulation preview in Settings; UI scale presets beyond text size; reduced-motion
  coverage for map camera moves and chart transitions.
- Mobile/touch layout pass: larger hit targets, pinch zoom, and a compact inspector drawer.

## 1.0 — Complete, polished world sim

- Cloud saves / shareable world seeds and a seed browser with world summaries.
- Scenario starts ("island world", "dry continent", "many small realms") built from the same
  generation pipeline, plus optional world rules (harsh climate, no disasters, peaceful dawn).
- Mod support: documented data-pack schema, validation report UI, and loading extra packs from
  `user://mods`.
- Balance and performance guaranteed across all sizes for 200-year campaigns, with automated
  soak tests and regression benchmarks.
- Complete in-game encyclopedia generated from the data packs, so every building, resource,
  technology, law, and disaster can be looked up with its numbers and prerequisites.
- Verified builds for Web, Windows, macOS, and Linux, with signing/packaging documentation.

## Longer-term ideas

- Deeper institutions: councils/parliaments with named members, courts, corruption, taxation
  reforms, and civil wars.
- Epidemics with visible spread along routes and quarantine laws.
- Deeper economy: credit, guilds, insurance, merchant companies, and infrastructure tolls.
- Multi-map worlds (several continents/planets connected by sea lanes) and multiplayer shared
  worlds (one Steward plus several realm managers).
- Timeline replay: step through yearly snapshots with map layers reflecting each year.
- Procedural heraldry and flags per realm, generated deterministically from their culture and
  history.
