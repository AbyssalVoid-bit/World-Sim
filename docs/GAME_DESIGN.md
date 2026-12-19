# WORLDSEED — Game Design

## 1. Vision and pillars

WORLDSEED is a single-player, real-time-with-pause world simulation in the spirit of classic
god-sandbox games, built around one question: **what would a world look like if it actually kept
track of why things happened?**

Design pillars:

1. **Emergence over scripting.** No victory conditions, no scripted ages, no fixed story beats.
   Every realm, war, discovery, and migration is produced by the simulation from initial
   conditions and player interventions.
2. **Material realism.** Food is grown, stored, eaten, and spoiled. Buildings need real timber,
   stone, tools, and gold. Trade carries real cargo between real settlements. Taxes come from
   production and commerce, and treasuries pay for armies and administration. Prices respond to
   supply, demand, and stock coverage.
3. **People and institutions.** People are counted in cohorts and classes, have needs, move when
   life is better elsewhere, and follow named rulers and notables whose traits and skills influence
   decisions. Governments, laws, legitimacy, and factions shape what a realm can do.
4. **Explainable history.** Every event answers the questions *what, where, when, who, why, and
   what next*. Causes are stored as text and as links to earlier entries. Later entries link back
   through `followed_by`. Nothing is left as an unexplained number.
5. **A calm, legible strategy surface.** A hand-drawn-feeling dark interface, serif display type,
   one map with twelve ways of looking at it, and inspectors that reveal depth on demand.

## 2. Player roles

| Role | Who you are | What you can do | What the AI does |
| --- | --- | --- | --- |
| **Observer** | A witness | Read everything; no actions | All realms autonomous |
| **Steward** | A guardian spirit | Four world powers with cooldowns on valid targets; otherwise read-only | All realms autonomous |
| **Manage** | Ruler of one realm | Direct buildings, roads, pioneers, taxes, laws, research focus, government reform, and diplomacy for your realm | Your realm is skipped by AI decision loops; other realms stay autonomous |
| **God Mode** | Direct controller of the world | God Tools: create/destroy realms, found settlements, claim districts, edit population/resources/treasury, reshape terrain and climate, plant/reform faiths, transform cultures, change governments, shape rulers, grant/revoke technology and laws, force treaties/wars, trigger events | All realms stay autonomous; every intervention changes real state and continues the simulation |

World powers (Steward): Gentle Rains (land target, 24 months), Bountiful Harvest (settlement
target, 48 months), Spark of Insight (realm target, 36 months), Aid Caravan (settlement target,
18 months).
Powers are recorded as chronicle events, respect role restrictions, refuse invalid targets (one
shared validation function in `Simulation` drives both the action and the Powers dialog), and
cool down in proportion to their strength. Trade routes stand in for their first settlement and
wars for their selected side. In Manage mode, realm-level actions are available only on your own
realm's panels; other realms' panels are informational.

There is no "game over". Realms can be eliminated, and your managed realm can be conquered, but
the world continues and the chronicle remains.

Keyboard controls: `Space` pause/resume, `0`–`3` speed, `F` fit map, `T` chronicle, `G` God
Tools (God Mode), `Esc` closes an open window, otherwise returns to the world overview, otherwise
pauses or resumes time.

## 3. World

- **Map:** odd-r offset hex grid, 40×25 districts by default (Small 32×20, Large 50×30).
  Land share 32%–58%, world volatility 0.5×–1.5×, and 2–9 starting realms.
- **Generation (seeded):** value-noise elevation shaped into continents, sculpting for coasts and
  mountains, lakes and rivers carved downhill, climate classification (temperature by latitude,
  elevation, and noise; rainfall by latitude, moisture noise, rain shadows, and coastal boosts),
  biome assignment with fertility and forest cover, resource deposits (stone, clay, iron ore,
  copper ore, coal) and water, and starting-site scoring for realms by fertility, water, river,
  coast, and elevation. Every realm starts with one settlement, a ruler, a culture, a government,
  a legal code, a capital building set (houses, cropland, market garden, pasture, lumber camp,
  market, council hall, well), and stores.
- **Cultures (8 data families, plus living identities):** each has naming style, values, and
  starting dispositions that colour names, rulers, and AI personality. On top of those families,
  every realm develops a living `culture_identity` (language, traditions, customs, architecture,
  clothing, cuisine, norms, family structure, education, art, music, values and historical
  identity) that evolves and spreads over time.
- **Governments (13):** Monarchy, Republic, City-State, Theocracy, Oligarchy, Tribal
  Confederation, Feudal Monarchy, Merchant Republic, Clan Chiefdom, Centralized Empire,
  Federation, Democratic Republic and Dictatorship, each with succession rules,
  legitimacy/stability/tax/admin modifiers, and AI weights. Governments also change through
  condition-driven successions, elections, coups, revolutions and reforms.
- **Laws (13):** toggleable policies — Grain Dole, Public Schooling, Public Health, Open Borders,
  Tariff Walls, Guild Charters, Land Reform, Military Conscription, Toleration Edict, Communal
  Granaries, Free Cities, Forest Stewardship, and Debt Relief — with requirements (some need a
  technology), cooldowns, and effects on classes, economy, research, stability, and diplomacy.

## 4. Simulation systems

The detailed monthly, quarterly, and annual order is in `TECHNICAL_DESIGN.md`. This section
describes what each system means to the player.

### 4.1 Environment and climate

Regions have soil health, forest cover, fertility, water, pollution, elevation, temperature, and
rainfall. Seasons modulate growing conditions. Soil health changes with farming and fallow
recovery; forest changes with logging and growth; pollution accumulates with industry and
population and decays over time. Climate cycles and anomalies (drought, flood, storm, and others)
affect productivity, infrastructure, and health. Each land district stores ground moisture fed by
seasonal rain, heat, rivers, and forest; dry ground raises drought and wildfire chances, wet
ground raises flood chance, and wildfire can spread by embers into dry neighbouring woodland.
The Environment tooltip shows ground moisture and a bounded fire-danger index.

PlanetSim adds the living layer on top. Every land district tracks snow, wind, current weather
and intensity, seasonal plant cover, a water table, erosion, habitat health and four wildlife
groups (grazers, predators, birds, fish). Snow, wind and erosion reduce crop yields, extraction,
freight capacity and Great Work pace; cold raises household food needs; heavy snow closes roads.
Rain, rivers, lakes and coasts recharge groundwater while people, drought and heat draw it down.
Bare slopes and heavy land use accelerate erosion and cut yield; plant cover, forest and soil
conservation heal it, and dry eroded grassland can become desert. Fuelwood and field clearing
cut forest while conservation and existing growth restore it. Wildlife feeds, reproduces, preys,
moves to better habitat, migrates with seasons and suffers disease when crowded; shortages can
draw bounded forage from fish, game and birds. Blizzards, dust storms, crop blight, wildlife
plague and geology- and technology-driven mineral discoveries record structured causes.
Environmental hardship feeds public opinion, border scarcity strains diplomacy, healthy land
attracts migrants and God Mode exposes wildlife and ecology tools.
Five disasters can strike regions and settlements;
epidemics spread and fade using data-driven parameters. Volatility scales these shocks.

### 4.2 Population, needs, and migration

Settlements track population in children, adults, and elders, split into seven social classes
(farmers, laborers, artisans, merchants, scholars, officials, landowners). Every month needs are
updated: food, clothing, comfort, employment, prosperity, and more; class satisfaction responds
differently to each need. Satisfaction drives natural growth, health, and unrest. When food
coverage or satisfaction falls too low, people migrate to more attractive connected settlements: within the
same realm along land or coastal sea corridors, or to a foreign realm that has the **Open
Borders** law, is not at war or under embargo, lies within ten districts, and is notably more
attractive (such moves are reduced to about a third and capped per month). The dead are recorded;
epidemics and hunger kill. Housing caps from buildings set crowding penalties.

### 4.3 Economy

- **Resources (20, four categories):** **Food** — grain, vegetables, fruit, livestock, bread;
  **Raw Materials** — timber, stone, clay, iron ore, copper ore, coal; **Refined Goods** — lumber,
  flour, iron, copper; **Crafted Goods** — tools, clothing, furniture, building materials, pottery.
  Each has a base price and category, and food resources add nutrition. Spoilage is applied by
  category: food loses about 2.2% a month (less with granary reserves) plus 5.5% of any amount
  above storage capacity; raw materials lose about 0.12% and other goods about 0.3%.
- **Buildings (33 across seven categories):** Housing, Food, Extraction, Industry, Trade & Storage,
  Civic, and Military. Each has levels (up to 3), per-level scaling and cost multipliers, costs in gold and
goods, workers, terrain requirements where relevant, optional technology requirements,
  inputs/outputs (recipes), and effects (housing, storage, health, water, education, research,
  commerce, order, legitimacy, admin, plague resistance). Starting buildings are cheap; advanced
  ones require refined materials and technologies. Civic works include wells, waterworks, schools,
  libraries, hospices, markets, council halls, and more; roads are improved as settlement
  infrastructure.
- **Production and labor:** each month every building with staff produces outputs from real
  inputs, scaled by its level, staffing, weather and fertility (for farming, herding, and
  forestry), technology and law modifiers, and season. Workers are shared by trade priority when
  the workforce is smaller than the jobs, so no industry is abandoned while workers exist.
  Buildings record staffing, shortages, input cost, wage bill, production cost, profit, average
  wage, real wage and sector wages. Workshops throttle output as their store fills. Mines and
  workshops wear down tools (2% of output, keeping a one-tool reserve); without tools, output
  falls.
- **Consumption and spoilage:** people eat from local food stocks by nutrition value; clothing
  and comfort goods are consumed too. Food spoils at the rate above; durable goods barely spoil.
- **Logistics and trade:** settlements have target stocks for each good and trade surpluses and
  deficits with reachable partners through physical shipments. Freight capacity comes from
  markets, warehouses, infrastructure and settlement tier; each route has distance, capacity,
  freight cost and weather or war risk. Dispatched goods leave the seller and arrive one month
  later. Same-realm routes move goods without a pact; cross-realm trade needs a trade agreement
  and an active trade pact with a tariff and monthly quota, and tariff gold is shared by both
  treasuries. Embargoes and war block trade. Settlement panels list local market signals and
  disruptions; route panels list distance, freight, tariff, risk and shipments in transit.
- **Prices and specialization:** twenty global markets track monthly supply and demand flows plus
  stock coverage, settled once at month end after production, trade, consumption, army supply and
  construction demand. Prices adjust toward a target and revert gently to base value within a
  floor and ceiling. Each settlement also has local prices that vary with its own stock and set
  production value, input cost and trade prices. A settlement's largest output share by local
  value names its specialty; above 20% share its specialty goods get a 5% output bonus.
- **Wealth, inequality, and disruptions:** wealth is tracked by social class with a Gini index and
  poverty rate; real wages, profit, inequality and poverty move class satisfaction, prosperity
  and unrest. Drought, flood, storm, epidemic, war, missing ore or coal and missing tools create
  timed disruptions that cut sector output and raise shipment risk. Armies draw tools and iron
  each month from realm stores, and `military_supply` tracks how well they are equipped.
- **Finance:** settlements earn income from production and trade, pay taxes to their realm, and
  keep wealth. Realm treasuries collect taxes and tariffs, pay building upkeep, administration
  and army costs, and fund construction, Great Works, gifts, pioneers, and reform. AI realms
  budget with the same rules.

### 4.4 Technology

- **37 technologies across 4 eras**, each with a cost, era, category, prerequisites, unlocks
  (buildings or laws), and effects (farm output, research rate, commerce, military, health,
  stability, admin, trade, building discounts, and more).
- Realms generate research points from population, education services, and modifiers. A research
  focus is chosen by AI weighting or set by a managing player; points accumulate until a
  technology completes.
- Completed technologies unlock content and are recorded as events with causes. Knowledge also
  diffuses: realms in contact (treaties, cultural proximity) can learn technologies others already
  hold. World eras advance when enough realms hold era-defining knowledge.
- **Mastery and Great Works:** mastering all 37 known sciences records a milestone event and opens
  thirteen Great Works across three mutually exclusive traditions. Four common works are open to
  every realm at mastery: Grand Trunk Railway, Agricultural College, Public Health Institute, and
  National Academy of Sciences. The three traditions each hold three branch works: **Commerce and
  Communications** (Central Bank, Telegraph and Post Service, and the capstone Grand Exchange),
  **Industry and Enterprise** (Model Ironworks, Grand Exposition, and the capstone National
  Steelworks), and **Civic and Culture** (Civil Service College, National Museum, and the capstone
  National University). Starting any branch work commits the realm to that tradition; rival branch
  works are then permanently locked, so a realm can complete at most seven works (four common plus
  three branch works). Branch works unlock after 2 earlier completions, except the second Commerce
  and Industry works at 5 (both Civic branch works unlock at 2); each capstone requires six earlier
  completions and has a multi-decade effort (9,000, 8,400, and 6,600 respectively). Each exclusive
  branch work carries a small authored effect set with clean two-decimal values matched to its
  tradition (finance and communications, production and engineering, or administration, culture and
  learning), not a shared cross-domain package.
  Research points keep their value after the last discovery: monthly progress on a realm's active
  Great Work comes from `0.6 + research points × 0.10 + admin_term × 0.7`, where
  `admin_term = (1 + sum of settlement admin_efficiency) / max(1, settlement count)`;
  the monthly rate is multiplied by 1.22 so late works stay in reach
  (capstones cap the research-point term at 5.0, and a capstone at 90% or more built gains a
  2.0 final-push multiplier). Each realm
  works on one project at a time. Starting costs gold (scaled by settlement count, with a 50% public-works cost discount)
  plus pooled goods from the realm's settlements. Completion applies permanent modifiers through
  `Effects.refresh`, grants prestige, records a linked event, and can chain to the next project.
  Autonomous rulers choose works by utility (research, health, food, commerce, industry, order,
  culture, and personality) plus a tradition affinity shaped by ruler traits and personality;
  `ProgressSim.reconcile_tradition` is the single reconciliation helper used by gameplay, the
  UI, and soak checks. It returns the stored tradition field when set; otherwise it returns the
  branch of an active branch work (and `_complete_work` persists that branch when the work
  finishes); otherwise it returns the shared branch when all completed branch works belong to one
  tradition; mixed legacy saves with completed works from rival branches and no active branch
  work return an open choice (`""`) until a new branch work is begun. A legacy save with a
  completed branch work and an active rival branch work is therefore treated as the active work's
  tradition consistently everywhere.
  Capstone completions remain possible after year 400, so late-game paths stay distinct instead of
  converging on one max-prestige finish. Capstone projects have diminishing returns on the
  research-point part of monthly progress (capped at the equivalent of 50 research points), so
  the final works remain multi-decade efforts even for very learned realms. The final world
  era, **Age of Great Works**, opens when every living realm has mastered all sciences and the
  living realms have completed at least twice as many Great Works as there are living realms. If
  late civil wars leave one small successor state a single science behind while at least two
  living realms exist, one is fully learned and every other living realm is within one science
  of mastery, the works threshold still opens the age; late-born breakaway realms also share their parent's
  later discoveries while at peace, so they are not stranded outside the learned world.
- **Monuments:** completing a Great Work raises its monument in the realm's capital. Monuments
  are stored on the settlement (`SettlementState.monuments`), belong to the place rather than the
  builder, and therefore remain after conquest or the realm's fall. Each capital's monuments
  appear on the map above the town: marble-and-gold structures shaped by category (viaduct arch,
  green-domed agricultural hall, observatory, ironworks, civic tower, amphitheatre, columned
  exchange or civic hall) at detail zoom, and category-coloured diamond markers at far zoom; up
  to thirteen fan out on an arc that widens as the collection grows, and sizes ease down for
  large collections at close zoom. Monuments draw over army markers, show a tooltip on hover,
  and clicking one opens its settlement. The settlement inspector has a **Great Works** section
  listing each standing monument with its category and description. In God Mode, the **Great
  Works and monuments** card raises any unfinished Great Work by divine will (a completed work is
  refused); the resulting chronicle entry and settlement history use truthful divine wording
  instead of claiming years of labour, and an active project is left untouched. Legacy saves
  backfill monuments for already completed works once per realm; a realm without a capital places
  no monument.

### 4.5 Politics, culture, religion and society

- **Living culture (`CultureSim` + `IdentitySim`):** every realm identity tracks language,
  dialect, script, traditions, holidays, customs, cultural practices, cuisine, clothing and
  dress palette, architecture and building style, art and motifs, music, norms, family life,
  learning, greeting, social values, openness, historical memory and an evolving identity story.
  Each culture data family (8) carries language, dress, foods, customs, norms, holidays and
  palette. New identities draw local details from capital biome, river, coast and resources:
  dishes, practices, holidays, architecture styles, motifs, values and temple style. Faith adds
  its festival, ceremonies, traditions, sacred architecture and dress, symbol motifs and moral
  values. Contact through trade, diplomacy, migration, faith, education and conquest spreads
  traits and foreign minorities and records loanwords, shared traditions and exchanged motifs;
  every 25 years a new generation refreshes values, era name and historical memory, dialect
  drifts every second generation, and knowledge of writing turns oral culture into a written script.
  God Mode realms founded mid-campaign receive a full local identity at founding; breakaway realms inherit it and diverge in dialect and story. Identities feed
  architecture, clothing and realm modifiers through `Effects`, and God Mode can transform them.
- **Living religion (`ReligionSim` + `IdentitySim`):** faiths emerge from world conditions with
  founders, prophets, deities, doctrines, sacred symbols (name, glyph, meaning, colour), oral
  traditions or written scripture, clergy titles, religious leaders and succession history,
  institutions (temple councils, orders, charity granaries, courts of sacred law and more),
  places of worship, temple settlements and holy sites, ceremonies, traditions, festivals,
  moral values, dress codes, communities and influence. Temples are a real building; they add
  places of worship, holy sites and faith communities, and devout realms build them. Faiths
  spread through trade, migration, diplomacy and conquest, reform, syncretise, enter conflict,
  gain or lose tolerance, become state religions or theocratic rule, push laws through
  `law_bias` (for example charity doctrine favours poor relief), and split into denominations
  that carry their own festival, tradition, ceremony and identity. Religious laws and policies
  feed into politics, culture, education and diplomacy.
- **Society and individuals (`SocietySim`):** twelve society types — tribal, chiefdom,
  monarchy, republic, city state, feudal, merchant republic, theocratic, confederation,
  centralized empire, nomadic and industrial — are real systems with their own institutions,
  power structure, laws, social relations, cultural traits, government affinity, mobility
  rules, class weights, law preferences and realm modifiers. Class power follows social
  structure; different types favour different laws in AI decisions and shape legitimacy,
  taxation, stability, trade, research and development. Legacy save labels map to canonical
  types. Each settlement keeps 2–6 representative core citizens with age, family, occupation,
  class, wealth, aspiration, personality, values, fear, loyalties, beliefs, culture, faith,
  relationships and personal history; rulers, governors, clergy and notables carry persona
  fields too. Aspirations cover wealth, leadership, family, scholarship, faith, exploration,
  land, military distinction, community and political influence.
- **Deep living citizens (`CitizenLife`):** next to the core roster, each settlement holds up to
  8 household members (`household_members`) and a bounded archive of former residents
  (`citizen_archive`, 40 entries) plus seven neighborhood records (`neighborhoods`). Every core
  citizen and household member has a life stage (Child under 13, Youth under 18, Adult under 60,
  Elder from 60), birth year, ten temperament axes (ambition, compassion, caution, curiosity,
  sociability, industry, piety, loyalty, thrift, boldness), eight skills (farming, craft, trade,
  learning, leadership, combat, care, faith), education and literacy, a job and career rank with
  history, income, wealth, home quality and living standard, possessions, eight needs (food,
  shelter, safety, belonging, esteem, purpose, leisure, faith), mood, seven opinion axes
  (government, ruler, taxes, faith, community, war effort, laws), preferences, a six-part daily
  routine (dawn, morning, midday, afternoon, evening, night), a home neighborhood, bonds with
  family, friends, rivals and neighbors, and up to 16 recorded yearly decisions with reasons.
  Ages 13, 18 and 60 bring coming-of-age, work, schooling, apprenticeship and retirement
  transitions; adults may court and marry, have up to three children, change craft, seek local
  office, join neighborhood projects, improve their home, or migrate within their realm.
  Household members age and face mortality from local rolls, inherit estates from parents or
  spouses, and move to the town archive on death. The deep layer uses local deterministic RNG
  streams, never draws from the macro society RNG, and never changes the macro fields of core
  citizens (`goal_progress`, `aspiration`, `class_id`, `age`, `alive`, core roster membership or
  the legacy `family` array). Therefore the 400-year cohort history stays exactly at its baseline.
  Needs and opinions settle quarterly; neighborhoods update quality from local infrastructure,
  services, satisfaction, residents' living standards and completed community projects.
- **Crown ambitions (`AmbitionSim`):** each ruler adopts a defining aim for the realm from
  their persona and the realm's needs — a land of plenty, a full treasury, a wider realm, a lamp
  of learning, a monument for the ages, or a name for the age. The aim is shown in the realm and
  ruler inspectors with a progress bar and a concrete count (people, gold, districts,
  technologies, Great Works or prestige), appears among the realm inspector's goals while
  unfulfilled, and (for each new ruler) records its adoption in the chronicle and the ruler's
  history; founding rulers adopt quietly. Fulfilling it records a high-importance chronicle
  entry linked to the adoption entry, notes it in the ruler's history and the realm's decisions,
  and clears the goal. A new ruler (succession, election, coup or decree) takes up a fresh
  ambition; aims the realm cannot reach (learning after full mastery, or a wonder with no
  accessible work) are not chosen. Ambitions are narrative arcs: they leave realm stats and AI
  choices unchanged.
- **Government evolution (`GovernmentSim`):** annual conditions drive successions, elections,
  coups, revolutions, reforms and constitutional change, with legacies inherited by secessions.
  Dawn worldgen still picks among the six founding-era constitutions; the newer forms (feudal
  monarchy, merchant republic, clan chiefdom, centralized empire, federation, democratic
  republic, dictatorship) arise through play and God Mode.
- **Frontier growth:** an AI realm with at least two settlements, a working treasury and public
  calm absorbs one adjacent unoccupied land district every second year. Newly founded settlements
  claim their own district and immediate neighbors as before. Long campaigns therefore keep
  living borders: neighbors eventually meet, trade and friction follow, and no realm stays walled
  off by an empty strip of land.
- Each realm has a ruler, government, stability, legitimacy, admin capacity, prestige, treasury,
  military, war exhaustion, classes, class satisfaction, factions (power, loyalty, interest),
  unrest, laws, law cooldowns, reform cooldown, and decision log.
- Faction power derives from class shares, influence weights, and government/law bonuses; faction
  loyalty follows class satisfaction. Low food security, high taxes, war exhaustion, and class
  grievances push unrest; unrest and low stability can trigger crises, riots, reforms,
  secessions, or a change of government.
- Managing players can change taxes (5%–40%), toggle available laws (subject to prerequisites and
  a cooldown), and reform the government (30 gold, stability ≥ 0.28, no active cooldown). Reform
  lowers legitimacy and stability slightly, can change the ruler under non-hereditary systems,
  and starts a long cooldown.
- Rulers and notables age, gain history entries, and die; succession rules differ by government.
  Governors provide admin efficiency; officials and scholars contribute to services.

- **Statecraft, councils and internal politics (`StatecraftSim`):** every government type has its
  own council name, class seat weights, council power, public voice, institutions and succession
  law, so a monarchy, republic, theocracy, merchant republic, tribal confederation and empire do
  not behave alike. Council approval weights class satisfaction by seats, public opinion,
  institutional integrity, ruler statecraft and corruption. Public opinion tracks taxes, war,
  ruler, order, faith, corruption, economy and reform. Corruption is driven by tax pressure,
  institutional integrity, officials and oversight technology, and lowers legitimacy, research,
  administration and tax efficiency. Government changes rebuild the council, institutions,
  succession rules and military doctrine. Petitions, corruption scandals, succession disputes,
  government transitions, cultural movements and frontier expansion emerge as causal events.

### 4.6 Diplomacy

- Each pair of realms has mutual relations and an explicit list of **reasons** (borders, distance,
  trade value, treaties, culture, ruler traits, gifts, past wars, truces, and more).
- Actions: send a gift (20 gold, cooldown), propose non-aggression pact, trade agreement (needs
  reachability), or alliance (needs high trust; softened by shared enemies); impose or lift an
  embargo; propose a union when one realm is much weaker and trust is high; declare war; sue for
  peace. AI realms use the same actions quarterly based on personality, needs, and relations.
- Treaties are stored by both sides. Breaking a treaty or embargo harms relations and goodwill.

- **Rivalries, disputes and subjection:** rivalry levels (wary, bitter, sworn), territorial
  border disputes and cultural familiarity enter both relations and war motives. Diplomatic
  influence grows with prestige, treaties and court ties, and weakens negotiation difficulty
  for treaties. Embargoes and tariffs can trigger economic conflict events. A stronger realm
  can offer a weaker neighbour tributary status (annual tribute, overlord defense) or vassalage
  (higher tribute, vassal joins the overlord's defensive wars). Subjects cannot war their
  overlord or each other. Low loyalty from weak protection or high tribute leads first to
  concessions and then to an independence movement that can break the bond. Rivalries, border
  disputes, diplomatic crises and subjection appear in the inspector, diplomacy cards and God
  Mode.

### 4.7 War, armies, and civil conflict

#### 4.7.1 Armies on the map

- Every living realm fields one or more first-class `ArmyState` units. They recruit real people
  from their settlements (0.05 gold per soldier, paid from the treasury as available; unpaid
  levies arrive with lower spirits), so mustering lowers population; disbanding returns
  soldiers to their home settlement, while battle, attrition and desertion deaths do not.
- Desired field strength scales with realm military power, ruler traits and population: about 45%
  of military power while at war and 18% in peace. Each army has a named notable commander with
  traits, personality and one of six aspirations (glory, conquest, duty, legacy, wealth,
  security) shown in the court and army inspector. Commander martial skill, traits (martial,
  cautious, reckless, ambitious) and ruler martial skill shape battle power.
- Armies march with weighted A* land pathing (mountains, wetlands, forests and deserts cost more
  movement than plains). Each month a marching army advances along its path, suffers terrain and
  distance attrition, and checks supply. Monthly upkeep is `strength × 0.0045` gold; paid months
  recover supply and morale, while an empty treasury causes supply loss, morale loss and
  desertion. Armies also forage poorly in hostile or devastated land and recover slowly when
  idle at home.
- Army strength is real people, not an abstract counter. Recruitment draws from settlements,
  battles and attrition kill soldiers and civilians, and captured or destroyed units are removed
  from the map and the world.

#### 4.7.2 Battles and sieges

- War declaration requires a living attacker, no existing war, no active truce and sufficient
  military; only the AI war-seeking check enforces the attacker's 144-tick AI war cooldown, so
  the basic declaration check does not block a player or scripted war. Declaring tears up
  treaties and records a linked war event with its causes (relations, border friction, ambition,
  old grudges). Diplomacy, alliances, guarantees and peace all go through the existing
  `ConflictSim` and `DiplomacySim` rules.
- Hostile armies that occupy the same district intercept each other and begin a `BattleState`.
  Battles last up to several monthly rounds. Each round compares effective strength: raw
  strength, morale, commander martial skill, technology, terrain defence (biomes, rivers),
  fortification bonus (walls, capital, settlement size) and a seeded luck roll. Damage is
  bounded per round (2%–20% of the weaker side) so battles are decisive without instantly
  erasing armies. Casualties reduce army strength, kill civilians in the district, and update
  the war's casualties, war score, exhaustion and both realms' morale and military power.
- A broken army retreats toward its home region; a destroyed army is disbanded. Each battle
  records a linked chronicle entry with place, terrain, generals, losses and outcome, plus the
  war's turning-point list.
- Armies march on enemy settlements and besiege them. Siege progress depends on besieger
  strength, siege technology, fortifications and supply; a siege that stalls or whose army
  leaves is lifted, one that succeeds captures the settlement and transfers its district.
  Captured settlements keep their new owner at peace and are marked as occupied only while the
  war continues: peace, elimination or another war ending clears the occupation marks, and
  districts ceded as indemnity at peace are not marked occupied.
- A realm whose settlements are all lost is eliminated; its armies are removed and its remaining
  regions released. Peace can be negotiated by AI or the player (suing for peace) or forced by
  exhaustion; the map result stands, and a decisive war score (≥45) with no occupied ground
  takes a frontier district as indemnity. Peace records truces that last 12 years plus 4 years
  for each earlier war between the same pair in the last 60 years (capped at 32), and both sides
  get a 180-tick (15-year) AI war cooldown. AI war scoring penalizes recent own wars and wars
  against the same target and declines to start wars above 0.38 war exhaustion, below 0.36
  stability or below 22.0 gold.

#### 4.7.3 Civil wars, rebellions and coups

- Internal conflict is a real system (`CivilWarSim`, `RevoltState`), not only an event. Annual
  risk is computed from conditions: lowest class satisfaction and faction power/loyalty,
  religious minority share against toleration and religious tension, cultural minority share,
  distance from the capital, unrest, stability/legitimacy, government type, existing autonomy
  and blocked personal aspirations among the seed settlement's citizens (stalled aims for land,
  office, learning, military honour or advancement). Existing crisis secession events delegate
  to the same system, so there is one path.
- When risk exceeds 0.72 and the realm is off its 36-year revolt cooldown, a disloyal settlement
  (the most discontented non-capital) rises. A one-settlement realm can also split when it holds
  a frontier district for the new rebel capital and risk is severe (0.88+), so tiny successor
  states do not endlessly fracture. The cause is chosen from the dominant pressure: `autonomy`
  (frontier/cultural distance), `class` (disaffected lower classes or blocked aspirations),
  `religious` (minority faith) or `pretender` (dynastic claimant). A real breakaway
  `CivilizationState` is created with `is_rebel`, parent realm, cause, government, ruler,
  capital, territory (the seed settlement and nearby districts of the same class/faith/culture
  cluster), population (migrated from the parent), army, colours and a `WarState` with
  `is_civil_war` and `revolt_id`.
- The war is fought by the same on-map armies, battles and sieges. If the rebel realm loses its
  last district or its government collapses, the revolt ends crushed; if the old parent capital
  falls to the rebels, they win independence. Active revolts can also
  resolve through war score or negotiation. Outcomes are `independent` (breakaway realm keeps
  its territory), `autonomy` (rebel districts return with a raised autonomy level/regions),
  `reform` (parent keeps territory but changes government/laws/ruler concessions and stability),
  or `crushed` (parent restores control, territory returns and the rebellion is suppressed).
  Independence leaves the breakaway state alive with its own government, ruler and laws under a
  mutual 18-year truce with its parent; `parent_civ_id` keeps the historical kin link for
  scholarship sharing. The inspector and God Mode treat an independent former breakaway as a
  sovereign realm, while its protected `is_rebel` marker keeps it out of AI war pools so
  400-year successor demographics remain stable.
  Outcomes change borders, government type, ruler, laws, autonomy, legitimacy, stability and
  realm statistics, record linked civil-war events, and can spawn follow-up claims/revolts.
  Breakaway realms keep their parent's scholarship: they inherit known sciences at secession and
  share later parent discoveries while at peace, so an independent successor is not permanently
  stranded outside the learned world.
- God Mode can trigger a civil war in a selected realm with a chosen cause and name, and can
  resolve an active one as independence, autonomy, reform or suppression, or make the selected
  realm join the rebels or the parent.

#### 4.7.5 Military organization, readiness and recovery

- Every government adopts one of nine military doctrines (levy host, crown army, citizen militia,
  merchant marines, mercenary companies, sacred orders, clan warband, imperial legions,
  praetorian model) with distinct recruitment costs, quality modifiers and recruitment policy.
  Training, equipment, command and defense readiness respond to technology, military supply,
  treasury, barracks and walls; the Military building category adds `barracks` (training) and
  `walls` (defense and fortification bonus). Army quality multiplies battle power, garrison
  readiness adds a district fortification bonus, and recruitment cost follows the doctrine.
- Making peace starts war recovery and a reconstruction period: tax efficiency and military
  readiness fall while recovery lasts, and monthly reconstruction work ends with a completion
  event; the agreement also records a formal "Peace pact signed" diplomacy event. War
  exhaustion, casualties, rivalry and peace terms therefore leave lasting economic,
  demographic, political and diplomatic effects instead of resetting at peace. After mastery,
  an AI court takes a 12-year planning interval before breaking ground on its first Great Work
  and rests 45 months between completed projects.

### 4.8 History and causality

Every recorded event contains: unique sequential `id`, `year`, `month`, `type` (settlement, civ,
tech, work, environment, disaster, diplomacy, war, politics, economy, culture, migration, misc),
`title`, `text`, `importance` (1–3), `location`, `region_id`, `settlement_id`, `civ_ids`,
`causes` (text list), `cause_ids` (earlier event ids), `immediate`, `followed_by` (later event
ids), and `icon`. Adding an event automatically appends its id to each referenced parent's
`followed_by`, so causal chains are bidirectional. When the archive grows beyond 9,000 entries,
the oldest quarter of routine (importance 1) entries is condensed and all remaining ids and links
are remapped while preserving chains. The UI explains missing links honestly.

### 4.9 World powers

Steward powers modify state directly with bounds:

- **Gentle Rains** (land target, 24 months) ends an active drought, raises soil health by 0.07 and
  woodland by 0.015, gives 4 months of disaster calm, and lifts a settlement's satisfaction by
  0.035.
- **Bountiful Harvest** (settlement target, 48 months) adds grain (0.16 per person), vegetables
  (0.07), and livestock (0.025) to stores and raises soil health by 0.04.
- **Spark of Insight** (realm target, 36 months) adds 28 research points to the realm's current
  focus, choosing one first if none is set. After the realm has mastered every science, it adds 50
  progress to the active Great Work and can complete it; if no Great Work is active, the power is
  refused with a clear message and keeps its cooldown ready.
- **Aid Caravan** (settlement target, 18 months) adds grain, vegetables, clothing, tools, timber,
  and stone, plus 12 gold to the realm's treasury.

Each use validates role, target type, and cooldown through the same functions that render the
Powers dialog, records a linked event, and starts its cooldown. Powers are refused in Observer
and Manage worlds.

## 5. Map layers and interface

- **Layers (12):** Terrain, Political, Population, Climate, Resources, Economy, Infrastructure,
  Trade, Culture, Religion, Society, Environment. Each has its own colour logic, overlays,
  markers, and tooltip text. The Political layer tints owned districts by realm colour, draws
  realm borders, and labels settlements; Trade draws active routes weighted by value; Religion
  and Society show faith and social character.
- **Painted living map:** organic blob-polygon terrain and coastlines, shallow-water halos,
  biome shading, individual trees, mountain relief, animated rivers, curved roads, bridges,
  caravans, boats, birds, smoke, fields, ports, weather clouds and settlement clusters that grow
  with population, tier, culture and buildings. Citizens visibly move near their homes at close
  zoom. Armies appear as animated banners and moving figure columns in realm or rebel colours
  with strength and health bars, march/siege/retreat labels and commander names; battles show
  an animated clash, side arrows, both health bars and a victor flash; besieged settlements show
  a siege ring; occupied districts are hatched; breakaway realms and civil-war borders use rebel
  colours. Armies, battle clashes, revolts and rebel realms are clickable (inspect) and armies
  can be followed by the camera. Smooth zoom, pan, focus on double-click, camera follow, hover
  tooltips and selection highlights. Completed Great Works stand as monuments above their
  capitals: category-shaped marble-and-gold structures at detail zoom and coloured diamond
  markers at far zoom, drawn over armies, with hover tooltips and click-to-open-settlement.
  Graphics quality presets, LOD, reduced motion and citizen/weather toggles.
- **Top bar:** identity and date, time controls (+ Month, + Year, + 10 Years), God Tools in God
  Mode, and modal shortcuts.
- **Left rail:** twelve-layer selector and fit-map button; control hints.
- **Inspector:** world, citizen, building, religion, district, settlement, realm, notable, war,
  army, battle, revolt/breakaway realm, and route panels, with charts, lists, deep
  culture/faith/society/citizen sections, Follow controls, and role-appropriate action controls.
  The citizen panel shows life overview, needs and preferences, aspiration and current activity,
  choices and decisions with reasons, personality and beliefs, skills, education and career,
  wealth, home and possessions, daily routine, clickable family/household/bonds, opinion bars,
  life history and place/community links. The settlement panel adds neighborhood bars and a
  people list of core and household members with the town archive count.
- **Ticker:** latest important event and a Timeline shortcut.
- **Overlays:** title screen over a live generated showcase world; New World dialog with a real
  preview and four roles; Save/Load; Settings; How to Play; Powers; God Tools (including army,
  civil-war and Great Work monument controls); Chronicle (with Religion and Society filters; wars, battles, sieges,
  conquests, revolts and civil wars are `war` entries); World Atlas; pause menu.
- **Theme:** deep blue-slate surfaces, warm gold accent, Cormorant Garamond display type, Manrope
  body type, realm colour palette (plus a colorblind-safe alternative), high-contrast option,
  text scaling, reduced motion, graphics quality, animation toggles and soft population limits.
  No audio is included in this release.

## 6. Content summary (current development)

| Content | Count |
| --- | --- |
| Resources | 20 (4 categories) |
| Buildings | 33 (7 categories, up to 3 levels each) |
| Technologies | 37 across 4 eras |
| Great Works | 13 (four common works, three per exclusive tradition; branch works at 2 completions, or 5 for the second Commerce/Industry work; capstones at 6) |
| Governments | 13 |
| Laws | 13 |
| Social classes | 7 |
| Cultures | 8 data families plus per-realm living identities |
| Society types | 12 |
| Citizen aspirations | 10 (plus personalities, values, fears, loyalties, beliefs) |
| Citizen temperament axes | 10 |
| Citizen skills | 8 |
| Citizen needs, opinion axes | 8 needs, 7 opinions |
| Household members per settlement | up to 8 (beside 2–6 core citizens) |
| Neighborhoods per settlement | 7 |
| Leader traits | 12 (with 47 given names, 20 epithets, 8 backgrounds, plus personas) |
| Disasters | 5 plus configurable epidemics |
| Map layers | 12 |
| World powers | 4 (Steward) plus full God Tools |
| Civil war causes | 4 (autonomy, class, religious, pretender) |
| Civil war outcomes | 4 (independence, autonomy, reform, crushed) |
| Candidate roles | 4 (Observer, Steward, Manage, God Mode) |
| Save slots | 6 + autosave |

## 7. Balance intent

- **Early game:** every realm can feed itself; food coverage near 100% with several months stored
  once farms mature. Early buildings cost mostly gold plus small amounts of timber and stone so
  settlements can bootstrap.
- **Expansion:** founding costs 58 gold plus timber, tools, grain, and vegetables from the origin
  settlement; sites must be within three land steps and not crowd neighbours. AI weighs food,
  housing, materials, and growth when choosing buildings.
- **Trade and diplomacy:** relations start neutral with a courtesy baseline; friction comes from
  borders and distance; trade pacts need around 14 trust once routes can physically reach, then
  trade and gifts build toward non-aggression (≈36), alliance (≈60), and union (≈82). AI gifts are
  quiet and only happen when relations are cool and no trade pact exists, to avoid event spam.
- **War:** AI war declarations require a meaningful score advantage, are gated by truces and
  war cooldowns, and have a modest monthly chance once conditions are met (roughly 2%–18%).
  Recent wars make another campaign less attractive, and truces lengthen for repeat pairs so a
  victor cannot return every decade to take one more district. War score is driven by ruler
  traits, relative strength, exhaustion, and luck; peace follows exhaustion or negotiated
  settlement.
- **Armies and civil wars:** army target strength is tuned to about 45% of military power in
  war and 18% in peace, battle damage to 2%–20% of the weaker side per round, civilian loss to
  at most 0.8% of district population per battle round (bounded by casualties), and monthly
  upkeep to 0.0045 gold per soldier. Paid months recover 0.02 supply; unpaid months cost supply,
  morale and deserters. Civil war risk triggers at 0.72 with a 36-year cooldown per realm, so
  civil wars are serious crises rather than frequent noise. The 400-year soak profiles were
  re-measured after these values were set; results are in `docs/PLAYTESTING.md`.
- **Late game:** after full mastery (measured 190–202 for the first realm across the soak
  profiles), Great Works turn surplus treasury, stores, and research into national projects that
  take years and leave permanent effects on the realm. Exclusive traditions and long capstones
  make realms follow different paths through year 400 instead of all finishing the same list;
  measured soak profiles end with different traditions, prestige spreads of 337.9–366.2 points,
  and three or four works still under construction at year 400 in each profile (see
  `docs/PLAYTESTING.md`). Branch works carry
  small, human-authored, two-decimal effect sets that state what each tradition means (finance,
  tax and communications for Commerce; production, tools and building costs for Industry;
  administration, culture, education and research for Civic), and capstones keep their distinct
  prestige and effects. The final data changes only those six branch effect sets and leaves
  capstone cost, effort, gold, prestige and effects unchanged (capstone gold timing was swept and
  rejected); every conflict, truce, cooldown, weariness and treaty rule stayed unchanged. The
  measured Large harsh profile ends with 33 wars / 80 active war years / max 9 per pair / 7
  last-century wars / 11 last-century treaties (see `docs/PLAYTESTING.md` section 11).
- **Volatility:** scales shock frequency and severity without changing core economic rules.

Balance is checked with `tests/balance_probe.gd` and the headless test suite; see
`docs/PLAYTESTING.md` for measured outcomes and known rough edges.

## 8. Out of scope for 0.11.0

- Full per-person simulation of every inhabitant: population is simulated by cohorts and classes,
  while 2–6 named representative core citizens plus up to 8 household members per settlement
  carry deep individual lives, aspirations and histories; rulers, governors, generals and
  notables are individually simulated. Neighborhood migration is limited to household members
  and to towns of the same realm.
- Navies and naval warfare (sea lanes affect trade, migration and visible boats only).
- Tactical battle control: armies are simulated units with operational orders (march, besiege,
  hold, retreat), not a real-time tactical battlefield; battles resolve automatically each month.
- A player-drafted peace-terms screen: peace is mediated by war score, exhaustion and the
  existing sue-for-peace/AI-peace system (occupation and decisive war results are already
  reflected), with God Mode able to end wars and resolve civil wars directly.
- Multiple planets or maps in one world, mod browser, multiplayer, cloud saves, localisation, and
  audio.
