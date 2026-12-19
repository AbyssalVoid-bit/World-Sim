# WORLDSEED — Realism: evidence, current model, and next steps

This document follows the style of Common Ground's `REALISM.md`. It separates what published
research measures, what WORLDSEED does now, what the automated tests enforce as targets, and
what is still missing.

WORLDSEED is a **macro-history simulation**, not an agent-level cognitive model and not a
predictive tool. One simulation step is one month; one model year is 12 months
(`Simulation.TICKS_PER_YEAR = 12`). Populations live in settlements as age cohorts and social
classes, with named representative citizens for colour and story rather than as individual
economic decision makers. Most constants below were chosen for pacing and calibrated against
each other, not fitted statistically. Evidence is cited where it anchors a direction or a
number; calibrated choices are labeled as such.

How to read this file:

- **Evidence** — findings from published work that guide the design.
- **Implemented** — exactly what the code does now, with the numbers it uses.
- **Targets** — checks in the 400-year soak and test suite that must keep passing.
- **Later** — known gaps, listed in "What comes later".

The "Checked against the code" table and the "Formula samples" block are read by
`tests/run_tests.gd` (`_test_realism_docs`). The table compares every row with the data packs
and constants; the samples call the implementing helper functions and compare their results;
and prose formulas below are built from the same code constants and must appear verbatim. If
a formula, data pack, or constant changes, the test fails until this document is updated.
README content counts and the version claims in `project.godot`, the title screen,
`CHANGELOG.md` and this guide are checked there too. The sample block is set apart by HTML
comments so the test can find it.

## 1. Demography and health

**Evidence.** Pre-industrial populations grew slowly because births and deaths both responded
to food, land, and disease (Malthus, 1798; Lee, 1973). Population pressure encouraged more
intensive farming rather than unlimited growth (Boserup, 1965). Life expectancy at birth was
roughly 30 years or lower in many pre-industrial societies and rose with sanitation, medicine,
and income (Riley, 2005; Cutler, Deaton & Lleras-Muney, 2006; Gurven & Kaplan, 2007).
Crowded settlements with poor water and sanitation carried a heavy disease load (Omran, 1971;
McNeill, 1976).

**Implemented.**

- **Age cohorts.** Each settlement holds children, adults, and elders. At founding they start
  at 29%, 61%, and 10% of the population. Each month children become adults at 1/168 of the
  child cohort (a 14-year childhood) and adults become elders at 1/480 of the adult cohort
  (a 40-year adult span).
- **Births.** Monthly births are `adults × 0.0055 × fertility`. Fertility is
  `0.42 + 0.62 × food + 0.24 × housing + 0.22 × health + 0.2 × (satisfaction − 0.5) + 0.1 × prosperity + 0.08 × community`,
  multiplied by `clamp((food − 0.68) / 0.32, 0.2, 1.0)` so births fall steeply when food is
  short, and by `1 − 0.35 × crowd_pressure` where
  `crowd_pressure = clamp((population / housing_cap − 0.95) / 0.5, 0, 1)` runs from 0 at 95%
  housing occupancy to 1 at 145%. War subtracts 0.15; an epidemic subtracts
  `0.25 × severity`. The result is clamped to 0.22–1.65, then multiplied by
  `max(0.05, growth_factor)` where `growth_factor` is 1 below the soft population limit.
- **Deaths.** Monthly deaths are `0.0033 × children`, `0.0023 × adults`, and `0.0108 × elders`,
  multiplied by a mortality factor. With `hunger = max(0, 1 − food)`,
  `water_shortfall = max(0, 0.85 − water)`, and
  `health_shortfall = max(0, 0.5 − health)`, the factor is
  `1.0 + 4.0 × hunger + 2.2 × max(0, 0.55 − food) + 0.5 × water_shortfall + 0.65 × health_shortfall + 0.45 × crowd_pressure + 0.1 × war`,
  plus `0.8 + 1.5 × severity` during an epidemic, clamped to 0.75–4.8. `war` is 1 during war
  and 0 otherwise.
- **Life expectancy (display only).** The figure shown in settlement services is
  `27.0 + 28.0 × health + 10.0 × food + 4.0 × education − 7.0 × pollution`, plus 4.0 for each
  of sanitation, anatomy, and germ theory, clamped to 22.0–84.0. It is an indicator; it does
  not drive the death rates above.
- **Migration.** Settlements of 40 or more people are migration candidates, checked every two
  months. A settlement pushes people out when satisfaction is below 0.5 or food coverage is
  below 0.72: monthly push is
  `clamp((0.5 − satisfaction) × 0.0075 + (0.72 − food) × 0.006, 0, 0.009)`; pushes of 0.0003 or
  less are ignored. A destination's score is
  `clamp(0.48 × satisfaction + 0.24 × food + 0.14 × employment + 0.1 × prosperity − 0.22 × max(0, occupancy − 1) + 0.04 × coastal − 0.12 × epidemic − 0.08 × war_exhaustion, 0, 1)`
  where `coastal` and `epidemic` are 1 or 0. A move needs a destination score at least 0.02
  above the source (0.16 for a foreign realm), chooses the best `score − 0.012 × distance`,
  is capped at 1.2% of the source population per step, leaves at least 30 people, and ignores
  moves under 0.5 people. Satisfied sources (satisfaction at least 0.5 and food at least 0.72)
  recover out-migration by 0.0006 of population per check. Foreign destinations need open
  borders, no war or embargo, a distance of at most 10 districts, and move only 35% as many
  people.
- **Soft population limit.** Players may set a `population_limit` setting (default 0 = off).
  Above it, births are multiplied by `clamp(1 − 4.0 × (population − limit) / limit, 0.03, 1.0)`,
  floored at 0.05. It is a game setting, not a claim about real carrying capacity.

**Honest deviations.** Births and deaths act on cohorts, not on individual age, sex, or
household schedules; named citizens have a display age but do not drive population. There is
no natural fertility schedule, lactational spacing, or age-specific hazard curve. The 14- and
40-year cohort spans and the death rates are calibrated so the 400-year soak keeps gradual
growth and viable cities; they are not fitted to a historical life table. Life expectancy is
a display formula only. Migration is a push-pull score, not a choice model.

**Later.** Individual-level demography with sex, age, and household structure; natural
fertility and lactational spacing; child mortality falling with sanitation and medicine;
epidemics with susceptible and recovered shares.

## 2. Economy, prices, and taxes

**Evidence.** In pre-modern economies food was the largest household need, markets cleared
slowly through prices, and harvest or weather shocks moved prices sharply (Allen, 2001;
Wrigley & Schofield, 1981). Price adjustment toward a closing gap between supply and demand is
the classic tâtonnement idea (Walras, 1874).

**Implemented.**

- **Household needs.** Each person needs 0.055 units of food nutrition per month (0.66 per
  year), 0.0035 clothing, 0.0016 pottery, and 0.00045 furniture. The food basket shares are
  grain 0.40, vegetables 0.20, fruit 0.08, livestock 0.17, and bread 0.15 (sum 1.00).
- **Spoilage.** With `preserve = clamp(food_reserve × 0.7, 0, 0.35)` and
  `overflow = clamp((stored − storage_capacity) / max(storage_capacity, 1.0), 0, 1)`, food
  spoils at `clamp(0.022 × (1 − preserve) + overflow × 0.055, 0, 0.25)`; durable goods at
  `clamp(0.0012 + overflow × 0.0012, 0, 0.25)`; other goods at
  `clamp(0.003 + overflow × 0.007, 0, 0.25)`. Thus food loses 2.2% a month, reduced by up to
  35% by the `food_reserve` modifier (via preserve), plus up to 5.5% overflow when stores
  exceed storage capacity; durable goods lose 0.12% plus 0.12% overflow; other goods 0.3%
  plus 0.7% overflow. Spoilage is capped at 25% a month.
- **Prices.** Every month the target price is
  `base × clamp((demand / supply)^0.55, 0.45, 3.2) × stock_factor`, where
  `stock_factor = clamp(1.22 − 0.09 × min(stock / max(demand, 0.1), 4.0), 0.86, 1.22)`. With
  demand but no supply the target is 3.6× base; with supply but no demand it is 0.72× base.
  The price moves 20% of the way to the target, then 1.2% back toward base, and is clamped to
  0.4–4.0× base. The 20 base prices run from 1.6 for clay to 14.0 for tools in the data pack.
- **Trade.** Settlements exchange real goods over routes; a foreign route needs a trade
  agreement and a land or sea connection, and a route becomes active when monthly flow reaches
  0.15 units. War and embargo stop trade. Each cross-realm trade pact carries a tariff (6%
  base, 2–10% by relation) and a monthly quota (80 units base, 40–400 with trade capacity and
  relation). Trade is dispatched as physical shipments: goods leave the seller store at once,
  travel for one month, and enter the buyer store when they arrive. Freight capacity comes from
  a base of 16 units plus infrastructure, markets, warehouses and town tier; route capacity
  shrinks with distance and disruption; freight cost is 0.018 base plus 0.0045 per district,
  cut by average infrastructure, and raised up to 80% by route risk. Storms, floods, low
  infrastructure, closed trade disruption, war and embargo raise route risk. Tariffs are split
  evenly between both treasuries and recorded as `last_tariff_income`. `dispatch_shipment`
  enforces these rules itself: both realms must be alive, at peace, free of embargoes and
  bound by a trade treaty with an active pact; the quantity must fit the remaining monthly
  quota and freight capacity; the tariff comes from the pact; and the buyer must have the gold.
  If the buyer is short, the seller accepts a credit sale for the gap (tariff is capped to
  what the buyer paid), so no new money is created. Cargo bound for a realm or settlement that
  disappears in transit is lost and its incoming record is cleared.
- **Local markets.** Each settlement has a local price for every resource: the global price
  times `clamp(1.25 − 0.35 × coverage, 0.75, 1.5)`, where coverage is local stock plus incoming
  shipments over `max(1, population × 0.02)`. Local prices set production value, input costs
  and the base price in trade. Shortages are flagged below 55% of target stock and surpluses
  above 160%.
- **Production chains, costs and labor.** Every building draws inputs from the settlement store
  at its own level and staffing. Sawmills turn timber into lumber, carpenters make furniture,
  masons make building materials, smithies and forges make tools from copper or iron with
  lumber, and tools wear down in mines and workshops (2% of output, keeping a one-tool
  reserve). A workshop throttles output smoothly as its store nears the stock cap, so supply
  follows consumption instead of arriving in sharp bursts. Prices settle once at month end,
  after production, trade, consumption, army supply and construction demand are recorded.
  Workers are allocated to buildings by proportional priority when jobs exceed the workforce;
  no workshop is abandoned while workers remain. Production cost is input cost plus a wage bill of
  42% of production value plus building upkeep and freight; profit is production value minus
  cost. Average wage is the wage bill divided by the workforce, and real wage is average wage
  divided by half the local food cost-of-living index. A settlement's specialization is its
  largest output share by local value; a settlement above 20% share is labeled with its
  specialty and gets a 5% output bonus for its listed specialty goods (below 20% it is
  "Mixed").
- **Wealth and inequality.** Settlement wealth is split across the seven social classes by
  class shares and wealth multipliers (farmers 1.0, laborers 0.75, artisans 1.05, merchants 1.5,
  scholars 0.9, officials 1.1, landowners 1.7), then new kept income is added by fixed class
  weights and the shares are renormalized to total wealth. Gini is the weighted mean absolute
  difference of class wealth per person divided by twice mean wealth; poverty is the share of
  people in classes below 45% of mean wealth. Inequality, poverty, real wages and profit move
  class satisfaction and prosperity, and unrest rises above a Gini of 0.42 or unemployment
  above 14%.
- **Disruptions and military supply.** Drought, flood, storm, epidemic, war, missing ore or coal
  and missing tools create timed disruptions with a severity and cause. Recorded monthly
  shortages carry into the next month's check: ore, coal or copper shortages across at least 4
  production runs add an industry disruption of severity 0.18, and tools shortages across at
  least 4 runs add an extraction disruption of severity 0.15; shortages are cleared after the
  check, before new production records them. A disruption multiplies
  affected sector output by `1 − 0.35 × severity`, and labor disruptions also cut other work by
  `1 − 0.25 × severity`. Armies draw 0.012 tools and 0.008 iron per soldier each month from
  settlement stores (above the one-tool reserve); `military_supply` tracks how well the army is
  supplied.
- **Taxes.** A realm's default tax rate is 18%. The AI moves it in steps of at most 2 points
  toward its target within 8–34%; the manual and God Mode setter accepts 5–40%. The effective
  rate is `clamp(tax_rate × (1 + tax_efficiency) × clamp(admin_efficiency, 0.55, 1.2), 0, 0.55)`,
  capped at 55%. Tax is taken from net production after maintenance, and law upkeep reduces it
  further.

**Honest deviations.** There is no central bank or formal credit market; a seller accepts a
credit sale only when a shipment buyer lacks gold. Wages are a settlement-level wage bill
shared by sector, and prices are set from
supply, demand, stock coverage and local scarcity rather than bargaining agents. Freight is a
linear cost per unit per district, not a cartel or convoy model. The tax bounds, spoilage,
freight, tariff and inequality weights are calibrated for balance, not estimated from
historical accounts.

**Later.** Credit and debt, land rents, individual household budgets, transport firms and
seasonal labor migration.

## 3. Environment, climate, and disasters

**Evidence.** Secondary tropical forests need many decades to recover biomass (Poorter et al.,
2016: a median of about 66 years to regain 90% of biomass). Soils can degrade under intensive
cropping (Montgomery, 2007; Foley et al., 2005). Climate varies in multi-year to multi-decade
runs (IPCC, 2021). Crowded, unsanitary settlements were the normal setting for epidemic
disease (McNeill, 1976; Omran, 1971).

**Implemented.**

- **Seasonal cycle.** Slow environment work runs once per quarter on months 2, 5, 8, and 11
  (March, June, September, December). Seasonal temperature offsets are
  `[0.25, 1.0, 0.05, −1.0] × (2.0 + 10.0 × latitude)`; seasonal rain multipliers are
  `[1.18, 0.92, 1.0, 0.78]`; in the June quarter (`season_idx = 1`) rain is multiplied by
  `0.72` when the district's baseline temperature is above 26.0. Each quarter adds
  `0.55 × sin(TAU × year / 110.0 + 0.8)` to temperature and multiplies rain by
  `1.0 + 0.08 × sin(TAU × year / 95.0 + 1.7)`.
- **Forest.** Each quarter forest moves toward its climax by
  `0.032 + 0.085 × forest_recovery` of the gap, plus
  `0.0015 × min(1, 2 × forest_climax)`, clamped to 0.01–0.98; `forest_recovery` is clamped to
  0–1. At the base rate a fully cleared district closes 90% of its gap in 13.5 years at
  climax 0.5 and 15.25 years at climax 0.96; at the maximum recovery bonus those take 4.25
  and 4.5 years.
- **Soil and pollution.** Soil health moves toward 1.0 by `0.028 + 0.08 × soil_recovery` of
  the gap plus 0.0015 per quarter (clamped to 0.3–1.08; floods add 0.035, capped at 1.12);
  `soil_recovery` is clamped to 0–1. A fully degraded district closes 90% of its gap in 14.5
  years at base rate and 4.5 years at the maximum bonus. Pollution decays 5% a quarter, or
  7.5% when rainfall is above 1100.0 mm.
- **Land use.** Each output unit of cropland, market garden, or orchard costs
  `0.00005 × (1 − clamp(0.55 × soil_recovery, 0, 0.7))` soil health; each output unit of lumber
  costs `0.00025 × (1 − clamp(0.35 × forest_recovery, 0, 0.45))` forest. Mining takes 0.00016
  from a district deposit per output unit (floor 0.03). Smelters, forges, smithies, and kilns
  add 0.0003 pollution per output unit; mines, quarries, and masons add 0.00012.
- **Ground moisture.** Each land district stores a 0–1 moisture index that survives saves.
  Every quarter it moves toward
  `clamp(rain_current / max(1, 60.0 + max(0, temp_current) × 2.5) + river_bonus + 0.08 × clamp(forest, 0, 1), 0.05, 1.0)`
  and moves 35% of the gap each quarter, where river_bonus is 0.18 for river districts and
  rain_current is the seasonal monthly rainfall. Drought checks multiply their chance by
  `0.7 + 0.55 × (1 − moisture)`, flood checks by `0.55 + 0.65 × moisture`, and wildfire checks by
  `0.55 + 0.7 × (1 − moisture)`. The Environment tooltip maps that wildfire multiplier to a
  bounded 0–1 index by dividing by its maximum 1.25, shown as `fire danger %d%%`. Floods also
  add silt to wet districts as before.
- **Wildfire spread.** Wind-borne embers can ignite neighbouring dry woodland. Each adjacent
  land district with enough fuel is tested once, even if several burning districts border it,
  in queue order with chance
  `0.6 × clamp((forest − 0.16) / 0.5, 0, 1) × clamp(1.4 − moisture, 0.1, 1.0)`.
  A fire spreads to at most 3 new ignitions and 2 district borders. Each new burn sets a
  district wildfire for one month with an 8-month cooldown, loses `0.18 + 0.3 × severity` of
  its forest cover, and deals reduced deaths and damage if a settlement stands there. Every
  spread event links to the fire that threw the embers; wildland fires also record a linked
  `eases in the wildlands` recovery entry when they end.
- **Disasters.** A settlement of 30 or more people faces one disaster check per quarter, with
  an 8-month cooldown after any disaster. Base chances per eligible quarter come from
  `data/events/world_events.json`: drought 0.012 (6–24 months, 0.35–0.9), flood 0.008
  (1–3 months, 0.3–0.8), coastal storm 0.01 (1–2 months, 0.3–0.85), wildfire 0.006 (1 month,
  0.4–0.9), and earthquake 0.002 (immediate, 0.3–0.8). Storm, wildfire, and earthquake deaths
  are 0.25%, 0.6%, and 1.2% of the settlement's people times severity; a single event cannot
  kill more than 50% of a settlement.
- **Epidemics.** Settlements of 156 or more people (60% of the 260 crowding threshold in the
  data pack) can start an epidemic each quarter. The chance is
  `0.0012 × volatility × max(1.0, population / 500.0)^1.15 × (1.0 + max(0, 0.85 − health) × 2.1 + max(0, 0.75 − water) × 1.2 + pollution × 1.5 + max(0, occupancy − 1.0) × 1.5) × (1.0 − 0.7 × clamp(plague_resistance, 0, 0.85))`,
  where occupancy is population divided by housing capacity. Epidemics last 4–12 months
  with severity 0.3–0.72.

**Honest deviations.** Forest and soil recover much faster here (13.5–15.25 years for forest
and 14.5 years for soil at base rate; 4.25–4.5 years for forest and 4.5 years for soil at the
maximum bonus) than the roughly 66-year tropical-forest median reported by Poorter et al.
(2016); this is a deliberate pacing choice for a game whose centuries pass in minutes. Moisture
is a single per-district index driven by seasonal rain, temperature, rivers, and tree cover,
not a physical water table. Disasters remain stochastic per-quarter hazards with a cooldown,
though their chances now follow stored moisture. Pollution is a single 0–1 index.

**Later.** Erosion and salinisation from continuous cropping; fallow cycles; multi-year
groundwater stores and seasonal forecasting; recovery times tied to measured biomass curves.

## 4. Knowledge, technology, and diffusion

**Evidence.** New techniques spread through trade, travel, and contact, and adoption depends
on the relationship between the people who carry them (Rogers, 1962; Mokyr, 2002). Economic
history also shows that useful knowledge accumulates faster when many people can exchange it.

**Implemented.**

- **Research.** A realm produces monthly research points equal to
  `(0.4 + sum of settlement research service) × (1 + research_rate modifier) × (0.72 + 0.28 × stability)`,
  where a settlement without a research service counts as 0.35 and stability is clamped to
  0–1. Raw research is first multiplied by 1.10, plus 10% for each technology the realm
  lacks behind the leader (up to +100%, so a trailing realm catches up through shared craft
  and teachers). Research completes a technology when accumulated points reach its cost from the data
  pack. There are 37 technologies grouped in 4 eras.
- **Diffusion.** Every quarter, a realm with contact with another realm gains
  `0.25 × contact × clamp(0.35 + relation / 140.0, 0.15, 0.95)` research points toward each
  technology the other knows and it does not. Here `relation` is the average of the two
  realms' relations clamped to -50.0–100.0. Contact adds 1.0 for a trade agreement, 0.8 for
  an alliance, 0.25 for non-aggression, 0.35 for a shared culture or language family, and 0.3
  for open borders; prerequisites must already be met. Knowledge never disappears once learned.
- **World ages.** Average known-tech share sets the era through thresholds 0.10, 0.28, 0.50,
  0.72, and 0.90 across 7 named ages. The final age, the Age of Great Works, opens when every
  living realm has mastered all 37 sciences and the living realms have completed at least 2
  Great Works per realm between them; or, with at least 2 living realms, when one has mastered
  all sciences, every other living realm is within one science, and the same Great Works
  threshold is met.

**Honest deviations.** Technologies are a fixed list of 37, not a generative design space.
Once learned, knowledge is never lost, even if no living person remembers it; there is no
"collective brain" decay. Diffusion is a passive quarterly trickle rather than a model of
teachers, migrants, or texts.

**Later.** Useful knowledge that decays without carriers or archives; generated regional
styles of technique; adoption curves with early adopters and laggards; research that depends
on the number of scholars rather than one aggregate service score.

## 5. Great Works and the late game

**Implemented.**

- **Content.** The data pack has 13 Great Works: 4 common works open to every realm, and 3
  traditions (commerce, industry, civic) of 3 works each — two branch works and one long
  capstone. A realm commits to one tradition through its first branch work. Capstone works
  are those with effort at least 6000.0.
- **Progress.** Once a realm has mastered all sciences, its active Great Work gains monthly
  progress of `0.6 + research_points × 0.1 + admin_term × 0.7`, where
  `admin_term = (1.0 + sum of settlement admin_efficiency) / max(1, settlement count)`. The
  result is multiplied by 1.22 (`WORK_PROGRESS["monthly_pace"]`) so late campaigns still see
  completions after year 375 while keeping active works at year 400. On
  capstone works the research term is capped at 5.0 so the last works of a tradition remain
  long projects, and a capstone at 90% or more built gains a 2.0 final-push multiplier so its
  last tenth finishes while other long projects are still active. Completion costs gold and goods up front, adds prestige, applies the work's
  effects as realm modifiers, and raises a monument in the capital that stays with the place
  even if it changes hands.

## 6. War, peace, and state capacity

**Evidence.** War weariness grows with the length and cost of a conflict and pushes leaders
toward settlement (Gartner & Segura, 1998). Taxation and administration expand with the
realm's commitments (Tilly, 1990).

**Implemented.**

- **War.** A realm needs military strength of at least 3.0 to declare war. Declaring war sets
  the attacker's AI `war_cooldown` to 144 ticks (12 years); only the AI war-seeking check
  enforces `war_cooldown`, so the basic declaration check does not block a player or scripted
  war during that window. The AI also seeks war only when exhaustion is at most 0.38,
  stability at least 0.36, and treasury at least 22.0. Each month a war's exhaustion rises by
  `0.013` for each side, plus `0.006` for a side trailing on war score by more than `10.0`
  (`war_perspective < −10.0`), clamped to 1.2. A war ends in negotiated peace when both sides
  reach 0.95 exhaustion or after 12 years; otherwise it ends at once when the absolute war
  score reaches 92.0. Peace sets a truce of `clamp(12 + prior_wars × 4, 12, 32)` years and a
  180-tick AI `war_cooldown` on both sides, where `prior_wars` counts wars between the pair
  in the previous 60 years. Real armies also fight, siege, and capture districts on the map.
- **State costs.** Government upkeep per month is
  `0.7 × settlements + 0.006 × population + 0.35 × settlements + 0.8 × max(0, tax income − 30.0)`, plus
  `0.045 × military` for the army. An empty treasury cuts military strength by 6% a month
  (`× 0.94`) and lowers stability by `clamp(shortfall × 0.004, 0, 0.03)`.

**Honest deviations.** Exhaustion is a simple monthly clock with a losing-side penalty; it
does not read casualties or public opinion directly. Occupation, sieges, and battles are
abstracted to game rules on a hex-style district map.

**Later.** War weariness fed by casualties, war aims, and regime type; negotiated terms that
weigh the cost of continuing; veterans and war memory shaping later politics.

## 7. Determinism, saves, and integrity

- **Named random streams.** `RngStreams` derives one seed per system (16 streams: worldgen,
  names, climate, events, ai, diplomacy, war, technology, culture, economy, population,
  politics, disasters, trade, misc, statecraft) from the world seed with an FNV-style mix. Streams never
  draw from each other, so a change to one system does not shift another system's sequence.
  Ember spread rolls use the `climate` stream (wind and fuel luck), while the main drought,
  flood, storm, wildfire, and earthquake rolls use `disasters`.
- **Saves.** The outer format is `worldseed_save`, `SAVE_VERSION = 1`, and the world state
  carries `SIM_VERSION = 1`. A save holds readable JSON plus a base64 copy of the exact binary
  world with a SHA-256 hash. Loading prefers the exact binary copy when its hash matches and
  falls back to the readable world when the blob is missing or damaged; an intact blob still
  loads when the readable world is badly damaged. Before a world is built,
  `WorldState.validate_dict` checks its structure (dimensions and calendar, one complete
  region record per map cell with matching coordinates, settlements with names, cohorts,
  stocks and valid ids/regions/realms, realms with names, governments and core fields, list
  and dictionary types, random-stream states). A damaged save is refused with a readable
  message and returns no world; it is never half-loaded. When the primary save is unreadable
  or structurally damaged and its `.bak` backup has a valid world, loading recovers the backup
  and reports that recovery.
- **Atomic writes.** Saves are written to a temporary file, checked, and renamed; the
  previous good save is kept as `.bak` and restored when the primary file is unreadable or
  structurally damaged.

## 8. Checked against the code

The test `realism doc and version claims` reads this table, compares every row with the
live data packs and constants, calls the implementing helper functions on the stored
"Formula samples" below, and checks that the prose formulas above are built from the same
constants.

<!-- realism-check:start -->
| key | value |
| --- | --- |
| `ticks_per_year` | 12 |
| `save_version` | 1 |
| `sim_version` | 1 |
| `save_format` | worldseed_save |
| `rng_streams` | 16 |
| `world_sizes` | 3 |
| `biomes` | 10 |
| `resources` | 20 |
| `resource_categories` | 4 |
| `buildings` | 33 |
| `building_categories` | 7 |
| `technologies` | 37 |
| `tech_eras` | 4 |
| `world_ages` | 7 |
| `great_works` | 13 |
| `great_work_common` | 4 |
| `great_work_branches` | 3 |
| `great_work_capstones` | 3 |
| `governments` | 13 |
| `laws` | 13 |
| `classes` | 7 |
| `society_types` | 12 |
| `map_layers` | 12 |
| `cultures` | 8 |
| `disaster_types` | 5 |
| `leader_traits` | 12 |
| `needs_weight_sum` | 1.0 |
| `class_base_share_sum` | 1.0 |
| `food_basket_sum` | 1.0 |
| `food_need_per_person` | 0.055 |
| `clothing_need_per_person` | 0.0035 |
| `pottery_need_per_person` | 0.0016 |
| `furniture_need_per_person` | 0.00045 |
| `default_tax_rate` | 0.18 |
| `base_price_min` | 1.6 |
| `base_price_max` | 14.0 |
| `drought_base_chance` | 0.012 |
| `flood_base_chance` | 0.008 |
| `storm_base_chance` | 0.01 |
| `wildfire_base_chance` | 0.006 |
| `wildfire_spread_base` | 0.6 |
| `earthquake_base_chance` | 0.002 |
| `epidemic_base_chance` | 0.0012 |
| `epidemic_crowding_threshold` | 260 |
| `soak_years` | 400 |
| `soak_save_year` | 240 |
| `soak_continue_years` | 20 |
<!-- realism-check:end -->

**Formula samples.** Each line stores a helper function name (`fn`), its arguments (`args`),
and the result (`expected`) that the implementing helper must return. The test dispatches
every line to the live code; changing a formula or a stored result fails the check.

<!-- realism-formula-samples:start -->
```json
[
{"fn":"crowd_pressure","args":[120.0,100.0],"expected":0.5},
{"fn":"population_limit_factor","args":[1100.0,1000],"expected":0.6},
{"fn":"fertility","args":[0.8,0.7,0.6,0.55,0.5,0.4,0.5,false,false,0.0,1.0],"expected":0.404662},
{"fn":"fertility_stress","args":[0.8,0.7,0.6,0.55,0.5,0.4,0.5,true,true,0.4,0.8],"expected":0.176},
{"fn":"births","args":[1000.0,0.8],"expected":4.4},
{"fn":"mortality","args":[0.8,0.8,0.6,0.3,false,false,0.0],"expected":1.96},
{"fn":"mortality_stress","args":[0.4,0.6,0.3,0.5,true,true,0.6],"expected":4.8},
{"fn":"life_expectancy","args":[0.7,0.8,0.5,0.2,2],"expected":63.2},
{"fn":"founding_cohorts","args":[1000.0],"expected":{"children":290.0,"adults":610.0,"elders":100.0}},
{"fn":"migration_push","args":[0.35,0.6],"expected":0.001845},
{"fn":"migration_attractiveness","args":[0.5,0.8,0.6,0.5,1.2,true,true,0.4],"expected":0.41},
{"fn":"spoilage_food","args":[true,false,0.4,0.5],"expected":0.0363},
{"fn":"spoilage_durable","args":[false,true,0.5,0.0],"expected":0.0018},
{"fn":"spoilage_other","args":[false,false,0.2,0.0],"expected":0.0044},
{"fn":"price_target","args":[10.0,10.0,20.0,50.0],"expected":14.567653},
{"fn":"price_target_no_supply","args":[10.0,0.0,5.0,0.0],"expected":36.0},
{"fn":"price_target_no_demand","args":[10.0,5.0,0.0,0.0],"expected":7.2},
{"fn":"price_update","args":[10.0,14.0,10.0],"expected":10.7904},
{"fn":"effective_tax_rate","args":[0.18,0.2,1.0],"expected":0.216},
{"fn":"effective_tax_rate_cap","args":[0.4,1.0,1.2],"expected":0.55},
{"fn":"government_costs","args":[4,10000.0,100.0,200.0],"expected":{"admin":120.2,"army":9.0,"total":129.2}},
{"fn":"climate_cycle","args":[50.0],"expected":{"temperature":-0.270607,"rain":0.923445}},
{"fn":"season_weather","args":[1,0.5,0.1,1.0,20.0,1200.0],"expected":{"temperature":27.1,"rainfall":92.0}},
{"fn":"season_weather_hot","args":[1,0.5,0.1,1.02,28.0,1200.0],"expected":{"temperature":35.1,"rainfall":67.5648}},
{"fn":"forest_step","args":[0.2,0.8,0.5],"expected":0.2462},
{"fn":"forest_step_max","args":[0.2,0.8,1.0],"expected":0.2717},
{"fn":"soil_step","args":[0.4,0.5,false],"expected":0.4423},
{"fn":"soil_step_flood","args":[1.06,0.0,true],"expected":1.09482},
{"fn":"pollution_decay","args":[1000.0],"expected":0.05},
{"fn":"pollution_decay_rain","args":[1200.0],"expected":0.075},
{"fn":"moisture_step","args":[0.4,70.0,18.0,true,0.5],"expected":0.570333},
{"fn":"moisture_step_dry","args":[0.25,12.0,32.0,false,0.1],"expected":0.1953},
{"fn":"wildfire_spread_chance","args":[0.5,0.35],"expected":0.408},
{"fn":"wildfire_danger","args":[0.35],"expected":0.804},
{"fn":"disaster_deaths","args":["storm",1000.0,0.5],"expected":1.25},
{"fn":"disaster_deaths","args":["wildfire",1000.0,0.5],"expected":3.0},
{"fn":"disaster_deaths","args":["earthquake",1000.0,0.5],"expected":6.0},
{"fn":"epidemic_chance","args":[1000.0,0.5,0.5,0.2,1.5,0.2,1.0],"expected":0.007065},
{"fn":"research_points","args":[1.0,0.8,0.25],"expected":1.18},
{"fn":"diffusion_contact","args":[true,true,true,true,true],"expected":2.7},
{"fn":"diffusion_relation","args":[30.0,-10.0],"expected":10.0},
{"fn":"diffusion_relation_clamp","args":[-80.0,-60.0],"expected":-50.0},
{"fn":"diffusion_factor","args":[2.0,30.0],"expected":1.128571},
{"fn":"diffusion_gain","args":[1.0,0.0],"expected":0.0875},
{"fn":"age_index","args":[0.55],"expected":3},
{"fn":"age_index_high","args":[0.95],"expected":5},
{"fn":"final_age_unlocked","args":[3,false,true,true,6],"expected":true},
{"fn":"final_age_locked","args":[3,true,true,true,5],"expected":false},
{"fn":"work_progress","args":[12.0,1.1,false],"expected":2.57},
{"fn":"work_progress_capstone","args":[80.0,1.1,true],"expected":6.37},
{"fn":"next_exhaustion_trailing","args":[0.5,-20.0],"expected":0.519},
{"fn":"next_exhaustion_leading","args":[0.5,20.0],"expected":0.513},
{"fn":"next_exhaustion_edge","args":[0.5,-10.0],"expected":0.513},
{"fn":"next_exhaustion_cap","args":[1.19,-50.0],"expected":1.2},
{"fn":"war_peace_reason","args":[0.95,0.95,1,0.0],"expected":"exhausted"},
{"fn":"war_peace_reason_long","args":[0.2,0.3,12,0.0],"expected":"exhausted"},
{"fn":"war_peace_reason_broken","args":[0.2,0.3,5,-92.0],"expected":"broken"},
{"fn":"war_peace_reason_none","args":[0.2,0.3,5,20.0],"expected":""},
{"fn":"truce_length","args":[0],"expected":12},
{"fn":"truce_length_prior","args":[2],"expected":20},
{"fn":"truce_length_cap","args":[10],"expected":32},
{"fn":"cohort_spans","args":[],"expected":{"child_years":168.0,"adult_years":480.0}},
{"fn":"household_need","args":["food"],"expected":0.055},
{"fn":"household_need","args":["clothing"],"expected":0.0035},
{"fn":"household_need","args":["pottery"],"expected":0.0016},
{"fn":"household_need","args":["furniture"],"expected":0.00045},
{"fn":"food_basket","args":[],"expected":{"grain":0.4,"vegetables":0.2,"fruit":0.08,"livestock":0.17,"bread":0.15}}
]
```
<!-- realism-formula-samples:end -->

## 9. Validation targets: the 400-year soak

Three profiles run in parallel for 400 simulated years each and must pass every check in
`tests/soak_core.gd`: numeric sanity (prices, stocks, treasury, population, class shares,
needs); prices ending near base values (mean 0.5–2.5× base, no extreme pinned for more than 15
years, at most 20% of years at an extreme); population survival; at least one settlement ever
reaching City, with founded settlements starting at 160 people or fewer and initial capitals at
300 or fewer; settlement growth of at most 1.8× in a year and total growth of at most 1.6× in a
year, with migration events; technology progress by year 100 (at least 8 of 37 but not all 37)
and at least 15 at the end; Great Works that begin only after mastery and keep a tradition,
prestige spread, and the final age alive; wars that are declared and concluded, no pair
fighting more than 14 wars, no war lasting more than 40 continuous years and no peace lasting
more than 200, with at least one war and treaty in the last century; average food coverage of
at least 0.88 with no settlement below 0.6 for more than 3 years; and causal links in the
chronicle. At year 240 the small_harsh world saves, loads, and continues for 20 more years
with an exact match; profile 0 also runs a chronicle-compaction reference check.

| Profile | Seed | Size | Land fraction | Volatility | Measured end population | Cities | Techs at year 100 | Wars declared / concluded | Works | Treaties | Events |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Small harsh frontiers | 4242 | small | 0.36 | 1.4 | 41,974 | 5 | 21/37 | 21 / 21 | 20 / 14 | 23 | 6,312 |
| Small gentle basin | 777 | small | 0.42 | 0.6 | 27,078 | 2 | 21/37 | 42 / 42 | 26 / 26 | 90 | 5,400 |
| Large volatile continents | 2027 | large | 0.34 | 1.15 | 29,189 | 3 | 23/37 | 32 / 32 | 25 / 23 | 70 | 6,448 |

Numbers above are the observed results of the full test suite on the final code of this pass
(Godot 4.8 Stable, Linux; see `docs/PLAYTESTING.md` section 13). In the Works column the first
number is completions during the run and the second is works held at the end. The soak checks
stay green when these counts are unchanged.

## 10. What comes later

- **Full per-person demography.** The deep citizen layer covers representative core citizens and
  their household members; the rest of the population stays in cohorts. Later work can extend
  individual lives to every inhabitant, with full sex and household demography, while keeping
  performance.
- **Evidence-fitted rates.** Replace calibrated death, birth, spoilage, and disaster constants
  with estimates from historical and ethnographic sources once the systems can support them.
- **A living economy.** Wages, rents, credit, household budgets, and price transmission.
- **Knowledge that can be lost.** Techniques that fade when no one carries them and no school
  or archive preserves them.
- **Deeper climate hazards.** Multi-year groundwater and reservoir stores, storm surges,
  and seasonal forecasts that let rulers prepare for drought and flood.
- **War and peace depth.** Weariness driven by casualties and aims, negotiated terms,
  and post-war memory.

## 11. Sources

- Allen, R. C. (2001). The great divergence in European wages and prices from the Middle
  Ages to the First World War. *Explorations in Economic History*, 38(4), 411–447.
- Boserup, E. (1965). *The Conditions of Agricultural Growth: The Economics of Agrarian Change
  under Population Pressure*. Aldine.
- Cutler, D., Deaton, A., & Lleras-Muney, A. (2006). The determinants of mortality. *Journal
  of Economic Perspectives*, 20(3), 97–120.
- Foley, J. A., et al. (2005). Global consequences of land use. *Science*, 309(5734), 570–574.
- Gartner, S. S., & Segura, G. M. (1998). War, casualties, and public opinion. *Journal of
  Conflict Resolution*, 42(3), 278–300.
- Gurven, M., & Kaplan, H. (2007). Longevity among hunter-gatherers: a cross-cultural
  examination. *Population and Development Review*, 33(2), 321–365.
- IPCC (2021). *Climate Change 2021: The Physical Science Basis*. Contribution of Working
  Group I to the Sixth Assessment Report of the Intergovernmental Panel on Climate Change.
- Lee, R. D. (1973). Population in preindustrial England: an econometric analysis. *Quarterly
  Journal of Economics*, 87(4), 581–607.
- Malthus, T. R. (1798). *An Essay on the Principle of Population*. J. Johnson.
- McNeill, W. H. (1976). *Plagues and Peoples*. Anchor Press.
- Mokyr, J. (2002). *The Gifts of Athena: Historical Origins of the Knowledge Economy*.
  Princeton University Press.
- Montgomery, D. R. (2007). *Dirt: The Erosion of Civilizations*. University of California
  Press.
- Omran, A. R. (1971). The epidemiologic transition: a theory of the epidemiology of population
  change. *Milbank Memorial Fund Quarterly*, 49(4), 509–538.
- Poorter, L., et al. (2016). Biomass resilience of Neotropical secondary forests. *Nature*,
  530, 211–214.
- Riley, J. C. (2005). Estimates of regional and global life expectancy, 1800–2001.
  *Population and Development Review*, 31(3), 537–543.
- Rogers, E. M. (1962). *Diffusion of Innovations*. Free Press.
- Tilly, C. (1990). *Coercion, Capital, and European States, AD 990–1990*. Blackwell.
- Walras, L. (1874). *Éléments d'économie politique pure*. L. Corbaz.
- Wrigley, E. A., & Schofield, R. S. (1981). *The Population History of England 1541–1871: A
  Reconstruction*. Edward Arnold.


## 12. Deep living citizens

**What the code models now.** `["scripts/simulation/citizen_life.gd"](scripts/simulation/citizen_life.gd)`
adds a deep personal layer over the 2–6 representative core citizens of each settlement, without
changing the cohort model that feeds the 400-year soak. The core roster keeps its original
fields, random draws, replacement rules and macro effects. Beside it, `SettlementState` stores up
to 8 `household_members` (spouses, children, relatives and newcomers), up to 40 archived former
residents in `citizen_archive`, and 7 neighborhood records in `neighborhoods`. All three
serialize and legacy saves backfill them on load through `CitizenLife.link_roster`.

Every living core citizen and household member has a life stage (Child under 13, Youth under 18,
Adult under 60, Elder from 60), birth year, ten temperament axes, eight skills, education and
literacy, a career, rank and work history, income, wealth, home quality, living standard,
possessions, eight needs, mood, seven opinion axes, preferences, a six-part routine, a
neighborhood, bonds and up to 16 yearly decisions with reasons.

**Life cycle and choices.** Ages 13, 18 and 60 trigger coming-of-age, schooling or apprenticeship,
adult work and retirement transitions. Needs and opinions settle toward targets set by settlement
food coverage, housing, security, community, satisfaction, class satisfaction, realm stability,
legitimacy, tax rate, war exhaustion, neighborhood quality and temperament. Each year a citizen
picks from eligible actions by utility: work, study, socialize, leisure, pray, community project,
courtship, start a family, seek local office, change craft, improve home or migrate. Adults may
marry and have up to three children; the household cap is 8 living members. Household members age
each year; from age 55 the local mortality chance rises by 1.2% per year of age over 52 (capped at
55%), plus 5% during an epidemic and 2% in hardship. On death, estates pass to a spouse or
children when present; with no living heirs no transfer is made. Migration is available only to household
members, only to another town of the same realm with a satisfaction or food gain of at least
0.06, and never to a town already at the household cap.

**Routines, neighborhoods and UI.** Each person has six daily periods (dawn, morning, midday,
afternoon, evening, night) tied to their home, workplace or seasonal field, market, temple,
square and social places; `WorldView3D` moves living characters by period and `WorldMap` uses the
same data in hover text. Seven named neighborhoods track residents, quality (local infrastructure,
services, satisfaction, residents' living standards and completed community projects), level and
up to 10 history lines. Only household members can migrate, so moving people do not alter any
realm's macro population. The inspector shows the main deep fields with clickable family,
household and bond links; the settlement panel lists neighborhoods, all living people and the archive
count. Decisions, bonds, decisions history and the archive are bounded so state stays small.

**Determinism and measured effect.** All deep rolls use `CitizenLife.rng_for`: a local
`RandomNumberGenerator` seeded from a hash of the world seed, purpose, citizen id, year and `look`
seed. Deep code never draws from `WorldSim`'s shared RNG streams and never writes the core
fields `goal_progress`, `aspiration`, `class_id`, `age`, `alive`, core roster membership or the
legacy `family` array. The 400-year soak results after this pass are identical to the pre-citizen
baseline: 41,974 / 27,078 / 29,189 people, 5 / 2 / 3 cities, 20 / 26 / 25 Great Works completions,
23 / 90 / 70 treaties and identical war counts on the three profiles. No soak threshold, formula
constant, table row or assertion was changed.

**Observed probe.** A headless 80-year run of the small observer world with seed 4242 ended with
96 core citizens, 185 household members, 227 archived former residents and 3,527 stored decision
entries across its settlements; 5 living household members had migrated to another town. A sample
household member, Joran Thalara (age 46, Adult Quarry hand), had a spouse, two children, two
friends, four neighbors, skills averaging about 0.32 per skill, a six-part work routine, a
recorded home improvement and needs including Purpose 61% and Belonging 73%. These are measured
probe values, not target thresholds.

**Where the model departs from reality.** It is a representative-person layer, not full
per-person demography: the remaining tens of thousands of inhabitants stay in age cohorts, and
household members do not feed back into macro birth, death, consumption or production totals.
Sex is not modeled separately from occupation and household role. Marriage and childbearing are
simplified to partner choice and caps, without fertility timing, divorce, remarriage or
multi-generational household structure beyond the 8-member cap. Needs and opinions update
quarterly rather than continuously. Neighborhood quality is a normalized composite index, not a
rent or land-market model, and community projects are abstract local works without building
footprints. Estates are split by a simple formula without courts, debts or primogeniture rules.
The deep layer is calibrated for play and narrative clarity, not fitted to historical
household-level data.

**Limits.** Deep lives cover at most 14 living people per settlement (6 core + 8 household
members) plus 40 archived residents; migration is limited to household members within one realm;
there is no player action that directly steers an individual's choices yet.


## 13. Culture, religion and social organization

**Implemented.** Prompt 3 adds an interconnected identity layer beside the existing culture,
religion and society systems. All new rolls use local deterministic RNGs seeded from the world
seed and purpose strings, so the shared RNG streams and old save counts do not change.

- **Culture (`IdentitySim`, `CultureSim`, `data/cultures/cultures.json`).** The 8 culture data
  families each carry language, clothing, foods, customs, norms, practices, holidays, family,
  education, art, music, historical identity, sacred symbol and a colour palette. Every realm's
  living identity adds dialect, script (oral tradition, then written script after knowledge of
  writing), local foods, holidays, practices, traditions, customs, greeting, norms, family and
  learning customs, cuisine, dress details, clothing palette, architecture and building style,
  art and motifs, music, social values, openness, era name, generation, geography tags,
  historical memory and a generated identity story. New identities enrich from capital biome
  (10 biome culture tables plus coast and river details and 14 resource cultures), religion
  and history. Every 25 simulated years a generation refreshes values, era name and historical
  memory; dialect drifts every second generation (about 50 years). Realms founded by God Mode
  get a full local identity at founding; breakaway realms inherit that full identity and diverge
  with their own dialect and story. Cultural exchange records loanwords, shared traditions and borrowed
  motifs. Architecture style and dress palette feed 3D buildings and clothing, and values and
  openness feed realm modifiers through `Effects`.
- **Religion (`ReligionSim`, `IdentitySim`).** Faith records gain a sacred symbol (8 symbol
  designs with glyph, meaning and colour), text mode (oral tradition or written scripture),
  6 oral tradition texts, 8 ceremonies, 8 religious traditions, 8 institutions, dress code,
  moral values, a leader name and succession history (`leaders`), communities and places of
  worship. Temples are real Civic buildings (`data/buildings/buildings.json`, 33 buildings,
  up to level 3, 6 jobs): each temple adds places of worship, marks the settlement as a holy
  site and is tracked in the faith's community list. AI building scoring lets theocratic
  realms choose and build temples while secular and merchant realms skip them. Faith
  festivals, ceremonies, traditions, sacred architecture, dress and emblem enter each realm's
  culture identity. Faith `law_bias` lets doctrine and clergy nudge AI law choices (for
  example charity doctrine supports poor relief; tolerant faith supports toleration).
  Denominations created by schisms carry their own festival, tradition, ceremony and name in
  identity.
- **Social organization (`SocietySim`).** Exactly 12 canonical society types: `tribal`,
  `chiefdom`, `monarchy`, `republic`, `city_state`, `feudal`, `merchant_republic`,
  `theocratic`, `confederation`, `centralized_empire`, `nomadic`, `industrial`. Each
  `SOCIETY_PROFILES` entry defines institutions, power structure, laws, social relations,
  cultural traits, government affinity, mobility modifier, class weights, realm modifiers and
  law affinities. Class power uses the profile class weights (with a public-schooling bonus for
  scholars), mobility uses the profile modifier, effects apply profile modifiers, the AI adds
  society law bias to law choices, and society type follows government, land, urbanisation,
  technology and settlement size. Legacy save labels (`clan`, `federation`, `democratic`,
  `aristocratic`, `agricultural`) map to canonical types. A new `clergy` notable role exists
  for realms whose faith has a strong share.

**Where the model departs from reality.** Cultures and faiths are generated from finite
authored tables (10 biomes, 2 water features, 14 resources, 8 culture families, 8 symbol
designs and smaller pools) rather than a full historical simulation of language change or
theology. The identity story is a composed summary, not a per-year chronicle. Temples are one
building type; there are no cathedrals, monasteries or seminaries. Denominations arise through
one schism path with a small pool of names. Society profiles are authored balance profiles,
not emergent constitutions; a realm changes type only when government, class or technology
thresholds move. The 1.22 Great Work pace multiplier and the 1,200-person City tier are balance adjustments
made after the new society and living-planet modifiers changed long-run trajectories; they
keep cities and late work completions with active works at year 400 across the three soak
profiles.

**Limits.** Cultural exchange is a trait-level borrow with a small cap on stored loanwords and
shared traditions. God Mode can transform a culture and a faith, not edit individual traits.
Religion has no separate scripture text corpus beyond the stored text plus oral tradition
titles. Society types change only at annual steps. The 400-year soak passes with the new
systems; hardware GPU rendering of the updated dress and architecture accents is not measured
here.


## 14. Governments, politics, diplomacy and military

- **Statecraft layer (`StatecraftSim`).** Every living realm has a council with weighted class
  seats, a named governing institution, and at least three institutions (each with power, role
  and integrity). Councils constrain the ruler by government type: monarchies keep a royal
  court, republics and merchant republics give merchants and towns a stronger voice, theocracies
  seat clergy and sacred law, tribal and clan realms rely on custom and elders, and imperial or
  dictatorial regimes centralize command. Council approval weights class satisfaction by seats,
  public opinion, institutional integrity, ruler statecraft and corruption.
- **Public opinion, corruption and succession.** Opinion tracks eight issues (taxes, war,
  ruler, order, faith, corruption, economy and reform) that update from real tax rates, war
  exhaustion, stability, ruler traits, faith tension and material conditions. Corruption drifts
  toward a target set by taxation, extraction pressure, institutional integrity, officials and
  oversight technology; it lowers legitimacy, research, administrative capacity and tax
  efficiency through `Effects`. Government types set succession law: hereditary realms name an
  heir, elective realms clear the heir and hold elections, and weak legitimacy or a contested
  court can open a two-claimant succession dispute that resolves after a term and records its
  outcome.
- **Reforms and political events.** Government changes through reform, election, coup or
  revolution rebuild the council, institutions, succession rules, military doctrine and
  recruitment policy. Petitions, corruption scandals, succession disputes, government
  transitions, rivalries, border disputes, diplomatic crises, trade conflicts, cultural
  movements, frontier expansion and reconstruction appear as causal chronicle events generated
  from live simulation state.
- **Diplomacy.** Relations combine treaties, border friction, trade, culture, ruler traits and
  statecraft terms: rivalries (wary, bitter, sworn), unresolved territorial disputes, vassalage
  and tribute ties, and cultural familiarity. Diplomatic influence and cultural relations feed
  negotiation bonuses. Rivalries and disputes become explicit war motives. Breaking a pact
  costs diplomatic influence and council approval and can start a rivalry; a term that simply
  lapses costs less influence and starts no rivalry. A peace agreement is recorded as a formal
  "Peace pact signed" diplomacy event that names the sworn truce term alongside the end of
  hostilities.
  Embargoes and tariffs can escalate into economic conflict events. A stronger realm may bind a weaker neighbour as a
  tributary (6% annual tribute, defensive protection) or vassal (10% tribute, joins the
  overlord's wars); loyalty falls with weak protection or heavy tribute and rises with local
  autonomy, leading to concessions
  or an independence movement and breakaway. Subjects and overlords cannot declare war on each
  other.
- **Military organization.** Nine doctrines (levy host, crown army, citizen militia, merchant
  marines, mercenary companies, sacred orders, clan warband, imperial legions, praetorian model)
  set recruitment cost, quality and upkeep tendencies by government. Readiness tracks training,
  equipment, command and defense from barracks, walls, technology, supply, treasury and war
  recovery. Army quality multiplies battle power, garrison readiness adds a fortification bonus,
  and recruitment spends real treasury and draws real people. Peace starts a war-recovery period
  and reconstruction works that lower tax efficiency and military readiness until completed.
- **Where the model departs from reality.** Councils and institutions are authored per
  government profile, not emergent parliaments; public opinion is eight aggregate issue scores
  rather than individual polling; corruption is a realm-level target, not a network of
  officials; subjection and secession use rule-based thresholds and event rolls rather than
  multi-year court intrigue. Military equipment is a readiness scalar tied to technology and
  supply rather than per-soldier loadouts.
- **Limits.** Statecraft changes use a separate `statecraft` RNG stream for determinism.
  Existing saves load and are backfilled with councils, institutions, succession, opinion and
  readiness. An AI court takes a 12-year planning interval after mastery before commissioning
  its first Great Work, then rests 45 months after each completed project. The 400-year soak,
  UI smokes and export checks are reported in `docs/PLAYTESTING.md`.

## 15. Dynamic planet, ecology, weather and natural world

`scripts/simulation/planet_sim.gd` (`PlanetSim`) is a deterministic layer
over `EnvironmentSim`'s seasons, temperature, rain, moisture, drought, flood, wildfire and
epidemic model. It adds local weather, plant cover, erosion, groundwater, wildlife and
cause-driven natural events, and wires them into production, household needs, development,
migration, public opinion, diplomacy, construction and God Mode. It uses hash rolls keyed by
world seed, year, month, region and salt, not a new RNG stream, so the save/continue timeline
stays exact and the named RNG stream count remains 16.

- **Weather and seasons.** Every land district now tracks snow (0–1, builds when the current
  temperature is at or below 0.8 °C from rain and cold, melts above 1.5 °C), wind (0.05–1.0,
  set by latitude, coast, mountains, season, terrain noise, and raised by storms and drought),
  current weather label (clear, rain, snow, heat, windy, storm, drought, flood, wildfire smoke),
  and weather intensity. Temperature, rain and seasons continue to come from the existing
  `EnvironmentSim` climate cycle. Deep snow, gales and heavy erosion reduce agricultural output (min 0.82x),
  raise household food need (up to 1.08x), slow extraction (min 0.84x), freight capacity
  (min 0.90x) and Great Work construction (min 0.95x per settled district in the monthly
  progress path, except during a capstone's final push), and very deep snow adds a real
  `Snowbound roads` trade disruption.
- **Ecology.** Each district has a biome climate climax, dynamic plant cover that grows toward
  a seasonal target set by water, temperature, snow, forest shade, erosion, pollution and land
  use, and a water table fed by rain, rivers, lakes and coasts and drawn down by population,
  farmland, drought and heat. Bare, steep, rainy or heavily used ground erodes faster; plant
  cover, forest and soil conservation slow erosion. Erosion above a 50% background cuts soil yield through
  `soil_factor` (up to 25% at full erosion), and the Inspector and environment map tooltip
  expose plant cover, erosion, water table, habitat and wildlife.
- **Wildlife.** Grazers, predators, birds and fish live in every land district with biome
  capacities limited by plant cover, forest, water, erosion, pollution, snow and human land
  use. Each quarter they feed (grazers crop vegetation), reproduce logistically, prey on each
  other, move to neighbouring habitat with room, and birds migrate toward snow-free warmer
  districts in cold seasons; movement can produce a recorded migration event. Crowded wildlife
  loses health and can trigger a wildlife plague. Wildlife gives a bounded forage share
  (0.4–4% of food need) only when a settlement falls short, and improves migration appeal.
- **Environmental change.** Deforestation comes from fuelwood use and field clearing; forest
  regenerates through the existing environment step. When habitat quality falls below 0.27 a
  district records an `Ecosystem under strain` event with its plant cover, forest, erosion, water
  and pollution causes; recovery above 0.55 records an `Ecosystem recovers` event, and restored
  land can fall under strain again after a later collapse. Grassland,
  savanna and Mediterranean districts that become severely eroded, dry and bare convert to
  desert (lower fertility, dry climax, 10-year cooldown) with a recorded event. Legacy saves
  load with new fields backfilled.
- **Natural events with causes.** Severe blizzards need cold (≤ 1 °C), snow ≥ 0.32 and wind
  ≥ 0.46; dust storms need dry (moisture < 0.24), bare (plant cover < 0.32) land with wind
  ≥ 0.55. Both damage infrastructure, kill people through the existing disaster death helper
  and set the district storm anomaly. Crop blight needs cultivated fields, warmth (> 8 °C) and
  damp weather; it adds a multi-month `Crop blight` farm disruption and reduces soil and plant
  cover. Wildlife plague needs crowded populations at > 92% of capacity in warm conditions;
  its recorded density cause is measured before the die-off.
  Resource discoveries come from prospecting linked to rock potential, elevation, technology
  and mining modifiers, add real deposits up to 0.96 richness, and raise the owner's prestige
  and diplomatic influence. Every event records structured causes and follows existing
  cause-driven event chains.
- **Integration.** Weather/soil/plant factors multiply real recipe yields in `EconomySim`
  (both plan and recipe paths); forage relief enters food consumption; weather disruptions and
  freight capacity affect trade. `DevelopmentSim` adjusts water and health services from water
  availability, erosion and snow. `PlanetSim.civ_environmental_hardship` lowers the economy and
  order opinion issues in `StatecraftSim`; scarcity across a shared border lowers relations in
  `DiplomacySim` with a stated reason; degraded land lowers migration attractiveness in
  `PopulationSim`; snow and wind reduce Great Work monthly progress in `ProgressSim`; extreme
  environmental hardship (index above 0.80) turns a realm toward clergy and lowers secularism in `ReligionSim`,
  while blights, plagues, ecosystem strain and recovery draw a recorded faith rite that joins
  the religion's environmental rites; and the Inspector, climate/environment map tooltips and God Mode
  (`Seed Wildlife`, `Restore Ecology`, and raised land initialisation) expose the system.
- **Where the model departs from reality.** Wildlife is four aggregate functional groups per
  district rather than individual animals or species; blights and plagues are rule-based
  hazard events driven by real weather, density and land-use state rather than pathogen
  models; groundwater is one scalar per district; desertification is a threshold biome shift,
  not a continuous soil model; wind is a local scalar, not atmospheric circulation.
- **Limits.** No new RNG streams; events use deterministic hash rolls. The 400-year soak
  metrics, focused 45-check planet group, UI smokes and export results are reported in
  `docs/PLAYTESTING.md` section 18.
