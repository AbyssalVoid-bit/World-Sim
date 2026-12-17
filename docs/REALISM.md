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

The "Checked against the code" table is read by `tests/run_tests.gd`
(`_test_realism_docs`). That test compares every row with the data packs and constants; if a
data pack or constant changes, the test fails until this document is updated. README content
counts and the version claims in `project.godot`, the title screen, `CHANGELOG.md` and this
guide are checked there too.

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
  short, and by `1 − 0.35 × crowd_pressure` where `crowd_pressure` runs from 0 at 95% housing
  occupancy to 1 at 145%. War subtracts 0.15; an epidemic subtracts `0.25 × severity`. The
  result is clamped to 0.22–1.65.
- **Deaths.** Monthly deaths are `0.0033 × children`, `0.0023 × adults`, and `0.0108 × elders`
  multiplied by a mortality factor. The factor is
  `1.0 + 4.0 × hunger + 2.2 × max(0, 0.55 − food) + 0.5 × water shortfall + 0.65 × health shortfall + 0.45 × crowd_pressure + 0.1 × war`,
  plus `0.8 + 1.5 × severity` during an epidemic, clamped to 0.75–4.8. Hunger is
  `max(0, 1 − food)`.
- **Life expectancy (display only).** The figure shown in settlement services is
  `27 + 28 × health + 10 × food + 4 × education − 7 × pollution + 4` for each of sanitation,
  anatomy, and germ theory, clamped to 22–84. It is an indicator; it does not drive the death
  rates above.
- **Migration.** Settlements of 40 or more people are migration candidates, checked every two
  months. A settlement pushes people out when satisfaction is below 0.5 or food coverage is
  below 0.72: monthly push is
  `clamp((0.5 − satisfaction) × 0.0075 + (0.72 − food) × 0.006, 0, 0.009)`; pushes of 0.0003 or
  less are ignored. A move is capped at 1.2% of the source population per step and requires a
  destination noticeably more attractive (the score weights satisfaction 0.48, food 0.24,
  employment 0.14, prosperity 0.10). Foreign destinations need open borders, no war or
  embargo, a distance of at most 10 districts, and move only 35% as many people.
- **Soft population limit.** Players may set a `population_limit` setting (default 0 = off).
  Above it, births are multiplied by `clamp(1 − 4 × (population − limit) / limit, 0.03, 1.0)`,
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
- **Spoilage.** Food loses 2.2% a month, reduced by up to 35% by the `food_reserve` modifier,
  plus up to 5.5% when stores exceed storage capacity. Durable goods lose 0.12% plus 0.12%
  overflow; other goods 0.3% plus 0.7% overflow. Spoilage is capped at 25% a month.
- **Prices.** Every month the target price is
  `base × clamp((demand / supply)^0.55, 0.45, 3.2) × stock_factor`, where
  `stock_factor = clamp(1.22 − 0.09 × min(stock / demand, 4), 0.86, 1.22)`. With demand but no
  supply the target is 3.6× base; with supply but no demand it is 0.72× base. The price moves
  20% of the way to the target, then 1.2% back toward base, and is clamped to 0.4–4.0× base.
  The 20 base prices run from 1.6 for clay to 14.0 for tools in the data pack.
- **Trade.** Settlements exchange real goods over routes; a foreign route needs a trade
  agreement and a land or sea connection, and a route becomes active when monthly flow reaches
  0.15 units. War and embargo stop trade.
- **Taxes.** A realm's default tax rate is 18%. The AI moves it in steps of at most 2 points
  toward its target within 8–34%; the manual and God Mode setter accepts 5–40%. The effective
  rate is `tax_rate × (1 + tax_efficiency) × admin_efficiency`, capped at 55%. Tax is taken
  from net production after maintenance, and law upkeep reduces it further.

**Honest deviations.** There is no central bank, credit, or wages market; prices are set by
the settlement's own supply and demand aggregates, not by bargaining agents. The tax bounds
and spoilage rates are calibrated for balance, not estimated from historical accounts.

**Later.** Wages and labour markets, credit and debt, land rents, price transmission between
distant markets, and household budgets by class.

## 3. Environment, climate, and disasters

**Evidence.** Secondary tropical forests need many decades to recover biomass (Poorter et al.,
2016: a median of about 66 years to regain 90% of biomass). Soils can degrade under intensive
cropping (Montgomery, 2007; Foley et al., 2005). Climate varies in multi-year to multi-decade
runs (IPCC, 2021). Crowded, unsanitary settlements were the normal setting for epidemic
disease (McNeill, 1976; Omran, 1971).

**Implemented.**

- **Seasonal cycle.** Slow environment work runs once per quarter (March, June, September,
  December). Seasonal temperature offsets are `[0.25, 1.0, 0.05, −1.0] × (2 + 10 × absolute latitude)`;
  seasonal rain multipliers are `[1.18, 0.92, 1.0, 0.78]`; the June quarter's rain is cut by
  0.72 when the district's baseline temperature is above 26°C. A temperature wave of
  amplitude 0.55 over a 110-year period and a rain wave of amplitude ±8% over a 95-year
  period sit on top.
- **Forest.** Each quarter forest moves toward its climax by
  `0.032 + 0.085 × forest_recovery` of the gap, plus
  `0.0015 × min(1, 2 × forest_climax)`, clamped to 0.01–0.98. At the base rate a fully
  cleared district closes 90% of its gap in roughly 14–15 years depending on climax; at the
  maximum bonus it takes about 4.5 years.
- **Soil and pollution.** Soil health moves toward 1.0 by `0.028 + 0.08 × soil_recovery` of
  the gap plus 0.0015 per quarter (clamped to 0.3–1.08; floods add 0.035). A fully degraded
  district closes 90% of its gap in roughly 16 years at base rate and about 5 years at the
  maximum bonus. Pollution decays 5% a quarter, or 7.5% when rainfall is above 1,100 mm.
- **Land use.** Each output unit of cropland, market garden, or orchard costs 0.00005 soil
  health (reduced by up to 70% by `soil_recovery`); each output unit of lumber costs 0.00025
  forest (reduced by up to 45% by `forest_recovery`). Mining takes 0.00016 from a district
  deposit per output unit (floor 0.03). Smelters, forges, smithies, and kilns add 0.0003
  pollution per output unit; mines, quarries, and masons add 0.00012.
- **Disasters.** A settlement of 30 or more people faces one disaster check per quarter, with
  an 8-month cooldown after any disaster. Base chances per eligible quarter come from
  `data/events/world_events.json`: drought 0.012 (6–24 months, severity 0.35–0.9), flood 0.008
  (1–3 months, 0.3–0.8), coastal storm 0.01 (1–2 months, 0.3–0.85), wildfire 0.006 (1 month,
  0.4–0.9), and earthquake 0.002 (immediate, 0.3–0.8). Storm, wildfire, and earthquake deaths
  are 0.25%, 0.6%, and 1.2% of the settlement's people times severity; a single event cannot
  kill more than half of a settlement.
- **Epidemics.** Settlements of 156 or more people (60% of the 260 crowding threshold in the
  data pack) can start an epidemic each quarter. The chance is
  `0.0012 × volatility × max(1, population / 500)^1.15 × (1 + max(0, 0.85 − health) × 2.1 + max(0, 0.75 − water) × 1.2 + pollution × 1.5 + max(0, occupancy − 1) × 1.5) × (1 − 0.7 × clamp(plague_resistance, 0, 0.85))`,
  where occupancy is population divided by housing capacity. Epidemics last 4–12 months
  with severity 0.3–0.72.

**Honest deviations.** Forest and soil recover much faster here (about 14–15 years for forest
and 16 years for soil at base rate; about 5 years at the maximum bonus) than the roughly
66-year tropical-forest median reported by Poorter et al. (2016); this is a
deliberate pacing choice for a game whose centuries pass in minutes. Disasters are independent
per-quarter hazards with a cooldown, not driven by a physical climate model. Pollution is a
single 0–1 index.

**Later.** Erosion and salinisation from continuous cropping; fallow cycles; droughts and
floods arising from the climate state itself; fire spread across districts; recovery times
tied to measured biomass curves.

## 4. Knowledge, technology, and diffusion

**Evidence.** New techniques spread through trade, travel, and contact, and adoption depends
on the relationship between the people who carry them (Rogers, 1962; Mokyr, 2002). Economic
history also shows that useful knowledge accumulates faster when many people can exchange it.

**Implemented.**

- **Research.** A realm produces monthly research points equal to
  `(0.4 + sum of settlement research service) × (1 + research_rate modifier) × (0.72 + 0.28 × stability)`.
  Research completes a technology when accumulated points reach its cost from the data pack.
  There are 37 technologies grouped in 4 eras.
- **Diffusion.** Every quarter, a realm with contact with another realm gains
  `0.25 × contact × clamp(0.35 + relation / 140, 0.15, 0.95)` research points toward each
  technology the other knows and it does not. Contact adds 1.0 for a trade agreement, 0.8 for
  an alliance, 0.25 for non-aggression, 0.35 for a shared culture or language family, and 0.3
  for open borders; prerequisites must already be met. Knowledge never disappears once learned.
- **World ages.** Average known-tech share sets the era through thresholds 0.10, 0.28, 0.50,
  0.72, and 0.90 across 7 named ages. The final age, the Age of Great Works, opens when every
  living realm has mastered all 37 sciences (or, after a late civil war, one has mastered all
  and every other living realm is within one science) and the living realms have completed at
  least 2 Great Works per realm between them.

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
  capstone. A realm commits to one tradition through its first branch work.
- **Progress.** Once a realm has mastered all sciences, its active Great Work gains monthly
  progress of `0.6 + research_points × 0.10 + admin_term × 0.7`, where
  `admin_term = (1 + sum of settlement admin_efficiency) / max(1, settlement count)`; on
  capstone works the research term is capped at 5.0 so the last works of a tradition remain
  long projects. Completion costs gold and goods up front, adds prestige, applies the work's
  effects as realm modifiers, and raises a monument in the capital that stays with the place
  even if it changes hands.

## 6. War, peace, and state capacity

**Evidence.** War weariness grows with the length and cost of a conflict and pushes leaders
toward settlement (Gartner & Segura, 1998). Taxation and administration expand with the
realm's commitments (Tilly, 1990).

**Implemented.**

- **War.** A realm needs military strength of at least 3.0 to declare war, and then cannot
  declare again for 144 ticks (12 years). Each month a war's exhaustion rises by 0.013 for
  each side, plus 0.006 for the side losing on war score. A war ends in negotiated peace when
  both sides reach 0.95 exhaustion or after 12 years, and ends at once when the absolute war
  score reaches 92. Real armies also fight, siege, and capture districts on the map.
- **State costs.** Government upkeep per month is
  `0.7 × settlements + 0.006 × population + 0.35 × settlements + 0.8 × max(0, tax income − 30)`, plus
  `0.045 × military` for the army. An empty treasury cuts military strength by 6% a month and
  lowers stability.

**Honest deviations.** Exhaustion is a simple monthly clock with a losing-side penalty; it
does not read casualties or public opinion directly. Occupation, sieges, and battles are
abstracted to game rules on a hex-style district map.

**Later.** War weariness fed by casualties, war aims, and regime type; negotiated terms that
weigh the cost of continuing; veterans and war memory shaping later politics.

## 7. Determinism, saves, and integrity

- **Named random streams.** `RngStreams` derives one seed per system (15 streams: worldgen,
  names, climate, events, ai, diplomacy, war, technology, culture, economy, population,
  politics, disasters, trade, misc) from the world seed with an FNV-style mix. Streams never
  draw from each other, so a change to one system does not shift another system's sequence.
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

The test `realism doc and version claims` reads this table and compares every row with the
live data packs and constants.

<!-- realism-check:start -->
| key | value |
| --- | --- |
| `ticks_per_year` | 12 |
| `save_version` | 1 |
| `sim_version` | 1 |
| `save_format` | worldseed_save |
| `rng_streams` | 15 |
| `world_sizes` | 3 |
| `biomes` | 10 |
| `resources` | 20 |
| `resource_categories` | 4 |
| `buildings` | 30 |
| `building_categories` | 6 |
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
| `earthquake_base_chance` | 0.002 |
| `epidemic_base_chance` | 0.0012 |
| `epidemic_crowding_threshold` | 260 |
| `soak_years` | 400 |
| `soak_save_year` | 240 |
| `soak_continue_years` | 20 |
<!-- realism-check:end -->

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
chronicle. At year 240 each world saves, loads, and continues for 20 more years with an exact
match.

| Profile | Seed | Size | Land fraction | Volatility | Measured end population | Cities | Techs at year 100 | Wars declared / concluded | Works | Treaties | Events |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Small harsh frontiers | 4242 | small | 0.36 | 1.4 | 43,264 | 5 | 22/37 | 21 / 21 | 19/19 | 34 | 5,757 |
| Small gentle basin | 777 | small | 0.42 | 0.6 | 32,567 | 2 | 23/37 | 33 / 33 | 24/24 | 82 | 5,266 |
| Large volatile continents | 2027 | large | 0.34 | 1.15 | 29,306 | 1 | 24/37 | 33 / 33 | 24/24 | 56 | 6,411 |

Numbers above are the observed results of the full test suite on the final code of this pass
(Godot 4.8 Stable, Linux; see `docs/PLAYTESTING.md` section 11). The soak checks stay green
when these counts are unchanged.

## 10. What comes later

- **People, not only cohorts.** Ages, sexes, households, natural fertility, lactational
  spacing, and child mortality falling with sanitation and medicine.
- **Evidence-fitted rates.** Replace calibrated death, birth, spoilage, and disaster constants
  with estimates from historical and ethnographic sources once the systems can support them.
- **A living economy.** Wages, rents, credit, household budgets, and price transmission.
- **Knowledge that can be lost.** Techniques that fade when no one carries them and no school
  or archive preserves them.
- **Climate-driven hazards.** Droughts and floods that emerge from the climate state and
  spread fire and disease across districts.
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
