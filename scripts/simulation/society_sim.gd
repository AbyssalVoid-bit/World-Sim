class_name SocietySim
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
## Social structure and individual lives. Tracks society types, class wealth and
## power, and representative citizens with names, families, occupations,
## personalities, fears, loyalties, beliefs and aspirations that shape events.

const SOCIETY_NAMES: Dictionary = {
	"tribal": "Tribal Society", "chiefdom": "Chiefdom", "monarchy": "Monarchy",
	"republic": "Republic", "city_state": "City-State", "feudal": "Feudal Society",
	"merchant_republic": "Merchant Republic", "theocratic": "Theocracy",
	"confederation": "Confederation", "centralized_empire": "Empire",
	"nomadic": "Nomadic Society", "industrial": "Industrial Society"
}
const SOCIETY_ORDER: Array[String] = [
	"tribal", "chiefdom", "monarchy", "republic", "city_state", "feudal",
	"merchant_republic", "theocratic", "confederation", "centralized_empire", "nomadic", "industrial"
]
const SOCIETY_DESCRIPTIONS: Dictionary = {
	"tribal": "Custom and kinship bind villages together; councils of elders hold authority.",
	"chiefdom": "A paramount chief rules through hereditary headmen and a council of leading families.",
	"monarchy": "A crowned sovereign rules through a royal court, appointed officers and a standing household.",
	"republic": "Citizens elect magistrates and pass laws in an assembly checked by courts and a public treasury.",
	"city_state": "A walled city and its hinterland are ruled by a council of leading families, guilds and magistrates.",
	"feudal": "Landed lords owe military service to a crown, and peasants work their estates under manorial custom.",
	"merchant_republic": "Chartered merchant houses and guilds steer a wealthy, urban commonwealth.",
	"theocratic": "Clergy and sacred law stand above secular magistrates and interpret the divine will.",
	"confederation": "Self-governing provinces or cities share a charter, a common assembly and a weak centre.",
	"centralized_empire": "A sovereign and salaried bureaucracy govern provinces through uniform taxes and a standing army.",
	"nomadic": "Herding bands move with the seasons, carrying their law, herds and gods with them.",
	"industrial": "Mills, mines, finance and organised wage labour transform classes, cities and politics."
}
const LEGACY_TYPES: Dictionary = {"clan": "chiefdom", "federation": "confederation", "democratic": "republic", "aristocratic": "monarchy", "agricultural": "monarchy"}
const SOCIETY_PROFILES: Dictionary = {
	"tribal": {
		"institutions": ["Village councils", "Elder assembly", "Kinship war bands", "Hearth shrines"],
		"power_structure": "Elders and clan heads govern by custom and open council; chiefs persuade rather than command.",
		"laws": ["Custom and elder precedent", "Shared land and kin obligation", "Blood-price and oath settlement"],
		"social_relations": "Kin ties bind households; strangers join through adoption, marriage or guest-right.",
		"cultural_traits": ["Oral memory", "Consensus rule", "Hospitality law"],
		"class_weights": {"landowners": 0.92, "merchants": 0.88, "officials": 0.9, "farmers": 1.12, "laborers": 1.08, "artisans": 1.0, "scholars": 0.92},
		"government_affinity": ["tribal_confederation"], "mobility_mod": -0.08,
		"modifiers": {"stability": 0.03, "research_rate": -0.04, "expansion": 0.05},
		"law_affinity": {"communal_granaries": 0.12, "open_borders": 0.05, "land_reform": -0.08, "military_conscription": -0.05},
		"wealth_bias": {"farmers": 0.02, "laborers": 0.01, "merchants": -0.02}
	},
	"chiefdom": {
		"institutions": ["Chief's court", "Hereditary headmen", "Moot of kinsmen", "Tribute storehouse"],
		"power_structure": "A paramount chief rules with hereditary headmen and a council of leading families.",
		"laws": ["Chief's edict and kin custom", "Tribute owed to the chief", "Rank fixed by birth and gift"],
		"social_relations": "Rank follows lineage and generosity; commoners owe tribute, labour and warrior service.",
		"cultural_traits": ["Chiefly gift-giving", "Rank by lineage", "Headman councils"],
		"class_weights": {"landowners": 1.06, "merchants": 0.9, "officials": 0.88, "farmers": 1.04, "laborers": 0.98, "artisans": 0.98, "scholars": 0.9},
		"government_affinity": ["clan_chiefdom", "tribal_confederation"], "mobility_mod": -0.05,
		"modifiers": {"legitimacy": 0.01, "landowner_satisfaction": 0.01, "research_rate": -0.01},
		"law_affinity": {"communal_granaries": 0.06, "grain_dole": 0.04, "land_reform": -0.05},
		"wealth_bias": {"landowners": 0.025, "merchants": -0.01}
	},
	"monarchy": {
		"institutions": ["Royal court", "Crown council", "Appointed sheriffs", "Royal household guard"],
		"power_structure": "A crowned sovereign rules through a court, appointed officers and a standing household.",
		"laws": ["Royal decree and charter", "Tax levied by the crown", "Nobles hold court office"],
		"social_relations": "The crown stands above nobles and commons, granting privilege in return for service and loyalty.",
		"cultural_traits": ["Court ceremony", "Hereditary succession", "Patronage and honour"],
		"class_weights": {"landowners": 1.4, "merchants": 0.95, "officials": 1.28, "farmers": 0.98, "laborers": 0.95, "artisans": 0.96, "scholars": 0.98},
		"government_affinity": ["monarchy", "feudal_monarchy", "centralized_empire", "oligarchy"], "mobility_mod": -0.04,
		"modifiers": {"admin": 0.015, "legitimacy": 0.01, "landowner_satisfaction": 0.01, "lower_satisfaction": -0.005},
		"law_affinity": {"tariff_walls": 0.05, "military_conscription": 0.05, "land_reform": -0.05, "free_cities": -0.03},
		"wealth_bias": {"landowners": 0.02, "officials": 0.02}
	},
	"republic": {
		"institutions": ["Elected assembly", "Magistrate colleges", "Citizen courts", "Public treasury"],
		"power_structure": "Propertied citizens elect magistrates and pass laws in an assembly checked by courts.",
		"laws": ["Written constitution and civic rights", "Elected magistrates on fixed terms", "Public treasury audited by council"],
		"social_relations": "Citizenship makes legal equals among the propertied; clients, women and outsiders remain dependants.",
		"cultural_traits": ["Public debate", "Civic office", "Rule of law"],
		"class_weights": {"landowners": 0.88, "merchants": 1.28, "officials": 1.02, "farmers": 1.1, "laborers": 1.1, "artisans": 1.04, "scholars": 1.08},
		"government_affinity": ["republic", "democratic_republic", "merchant_republic"], "mobility_mod": 0.12,
		"modifiers": {"research_rate": 0.015, "education": 0.01, "lower_satisfaction": 0.015, "commerce": 0.01, "tax_efficiency": -0.005},
		"law_affinity": {"public_schooling": 0.1, "religious_toleration": 0.08, "open_borders": 0.05, "free_cities": 0.06, "military_conscription": -0.05},
		"wealth_bias": {"merchants": 0.02, "scholars": 0.02, "laborers": 0.02}
	},
	"city_state": {
		"institutions": ["Citadel and walls", "Citizens' council", "Guild courts", "Harbour or market board"],
		"power_structure": "A walled city and its hinterland are ruled by a council of leading families, guilds and magistrates.",
		"laws": ["City charter and market law", "Guild privileges and tolls", "Citizen militia duty"],
		"social_relations": "Urban citizenship and guild membership decide status; farmers and labourers depend on the city market.",
		"cultural_traits": ["Urban pride", "Market law", "Civic militia"],
		"class_weights": {"landowners": 0.96, "merchants": 1.32, "officials": 1.04, "farmers": 0.98, "laborers": 0.98, "artisans": 1.12, "scholars": 1.04},
		"government_affinity": ["city_state", "merchant_republic", "republic", "oligarchy"], "mobility_mod": 0.04,
		"modifiers": {"commerce": 0.03, "trade_capacity": 0.02, "culture": 0.015, "research_rate": 0.01, "expansion": -0.01},
		"law_affinity": {"guild_charters": 0.1, "free_cities": 0.08, "open_borders": 0.05, "tariff_walls": 0.02},
		"wealth_bias": {"merchants": 0.025, "artisans": 0.02}
	},
	"feudal": {
		"institutions": ["Landed manors", "Lord's court", "Knightly retinues", "Parish and castle"],
		"power_structure": "Landed lords hold estates, courts and armed retinues, bound to a crown by oaths of service.",
		"laws": ["Manorial custom and lord's court", "Service owed in exchange for land", "Tithes and labour dues"],
		"social_relations": "Lords, vassals and peasants are tied by land and homage; commoners rarely leave their manor.",
		"cultural_traits": ["Land and honour", "Vassalage", "Local justice"],
		"class_weights": {"landowners": 1.5, "merchants": 0.82, "officials": 0.96, "farmers": 0.96, "laborers": 0.9, "artisans": 0.92, "scholars": 0.9},
		"government_affinity": ["feudal_monarchy", "monarchy", "oligarchy"], "mobility_mod": -0.08,
		"modifiers": {"military": 0.05, "landowner_satisfaction": 0.05, "lower_satisfaction": -0.03, "commerce": -0.03},
		"law_affinity": {"land_reform": -0.12, "military_conscription": 0.06, "guild_charters": -0.04, "communal_granaries": -0.03},
		"wealth_bias": {"landowners": 0.04, "farmers": -0.01, "laborers": -0.015}
	},
	"merchant_republic": {
		"institutions": ["Chartered guilds", "Merchant senate", "Exchange and mint", "Company fleets"],
		"power_structure": "Chartered merchant houses and guilds steer the state through a senate, courts and trading companies.",
		"laws": ["Guild charters and commercial code", "Contracts enforced by city courts", "Tolls and trade treaties"],
		"social_relations": "Wealth and guild standing open power; waged artisans and sailors serve the trading houses.",
		"cultural_traits": ["Contract law", "Commercial ambition", "Urban patronage"],
		"class_weights": {"landowners": 0.8, "merchants": 1.45, "officials": 1.02, "farmers": 0.88, "laborers": 0.94, "artisans": 1.08, "scholars": 1.0},
		"government_affinity": ["merchant_republic", "merchant_commonwealth", "city_state", "republic", "oligarchy"], "mobility_mod": 0.12,
		"modifiers": {"commerce": 0.08, "trade_capacity": 0.06, "merchant_satisfaction": 0.06, "sea_trade": 0.03},
		"law_affinity": {"guild_charters": 0.11, "free_cities": 0.08, "open_borders": 0.08, "tariff_walls": -0.06, "land_reform": -0.04},
		"wealth_bias": {"merchants": 0.035, "artisans": 0.02, "laborers": 0.01}
	},
	"theocratic": {
		"institutions": ["High temple council", "Priestly courts", "Seminary and scriptorium", "Charity houses"],
		"power_structure": "Clergy and sacred law stand above secular magistrates; the high priest or council interprets divine will.",
		"laws": ["Sacred law and canon court", "Tithes and temple estates", "Feast and fast days kept by law"],
		"social_relations": "Clergy hold the highest rank; the faithful form one community under priestly guidance, while heretics stand outside protection.",
		"cultural_traits": ["Sacred law", "Clerical hierarchy", "Pilgrimage and charity"],
		"class_weights": {"landowners": 1.0, "merchants": 0.9, "officials": 1.32, "farmers": 0.96, "laborers": 0.94, "artisans": 0.95, "scholars": 1.18},
		"government_affinity": ["theocracy", "monarchy", "oligarchy"], "mobility_mod": 0.0,
		"modifiers": {"legitimacy": 0.04, "research_rate": -0.03, "culture": 0.03, "education": 0.01},
		"law_affinity": {"religious_toleration": -0.08, "public_schooling": -0.03, "grain_dole": 0.08, "communal_granaries": 0.06, "tariff_walls": 0.03},
		"wealth_bias": {"landowners": 0.015, "merchants": -0.02}
	},
	"confederation": {
		"institutions": ["Common assembly", "Provincial estates", "Charter of union", "Boundary and arbitration council"],
		"power_structure": "Self-governing provinces or cities send delegates to a common assembly with limited central powers.",
		"laws": ["Charter of union and provincial rights", "Delegates bound by local mandates", "Shared defence and tariff rules"],
		"social_relations": "Local citizenship and estate assemblies hold real power; central offices are weak and decisions come by compromise.",
		"cultural_traits": ["Local autonomy", "Charter and compromise", "Militia defence"],
		"class_weights": {"landowners": 1.0, "merchants": 1.2, "officials": 0.96, "farmers": 1.04, "laborers": 0.98, "artisans": 0.98, "scholars": 0.96},
		"government_affinity": ["federation", "tribal_confederation", "republic"], "mobility_mod": 0.02,
		"modifiers": {"stability": 0.02, "culture": 0.02, "tax_efficiency": -0.015, "admin": -0.01},
		"law_affinity": {"free_cities": 0.1, "religious_toleration": 0.06, "open_borders": 0.05, "land_reform": -0.03},
		"wealth_bias": {"farmers": 0.025, "merchants": 0.015, "laborers": 0.015}
	},
	"centralized_empire": {
		"institutions": ["Imperial chancery", "Salaried provinces", "Standing army", "Census and post roads"],
		"power_structure": "A sovereign and salaried bureaucracy govern provinces through appointed governors, uniform taxes and a standing army.",
		"laws": ["Imperial code and uniform taxes", "Appointed governors and censuses", "Standing army and garrison duty"],
		"social_relations": "All subjects answer to the emperor; local elites are absorbed as officials, and military rank opens power.",
		"cultural_traits": ["Bureaucratic order", "Imperial citizenship", "Roads and garrisons"],
		"class_weights": {"landowners": 1.42, "merchants": 1.0, "officials": 1.34, "farmers": 0.98, "laborers": 0.96, "artisans": 0.98, "scholars": 1.0},
		"government_affinity": ["centralized_empire", "monarchy", "dictatorship"], "mobility_mod": 0.0,
		"modifiers": {"admin": 0.08, "military": 0.04, "tax_efficiency": 0.04},
		"law_affinity": {"military_conscription": 0.1, "tariff_walls": 0.04, "free_cities": -0.05, "land_reform": -0.03, "religious_toleration": 0.03},
		"wealth_bias": {"officials": 0.025, "merchants": 0.01, "laborers": 0.005}
	},
	"nomadic": {
		"institutions": ["Herd bands", "Riding council", "Blood-brotherhoods", "Seasonal camp law"],
		"power_structure": "Herding bands and their captains follow pasture, water and customary law under a movable council.",
		"laws": ["Camp law and pasture rights", "Blood-price and hospitality", "Military service of every rider"],
		"social_relations": "Households and bands are mobile and armed; wealth is counted in herds and the loyalty of riders.",
		"cultural_traits": ["Mobility", "Hospitality", "Horse-archer service"],
		"class_weights": {"landowners": 1.0, "merchants": 0.92, "officials": 0.8, "farmers": 0.88, "laborers": 0.96, "artisans": 0.92, "scholars": 0.82},
		"government_affinity": ["clan_chiefdom", "tribal_confederation", "monarchy"], "mobility_mod": 0.02,
		"modifiers": {"migration": 0.06, "livestock_output": 0.06},
		"law_affinity": {"open_borders": 0.08, "military_conscription": 0.06, "land_reform": -0.06},
		"wealth_bias": {"landowners": 0.01, "farmers": 0.01}
	},
	"industrial": {
		"institutions": ["Joint-stock companies", "Factory boards", "Trades unions", "Municipal commissions"],
		"power_structure": "Mill and mine owners, financiers and organised wage workers contend through parliaments, boards and unions.",
		"laws": ["Factory acts and limited liability", "Wage contracts and company charters", "Public utilities and health boards"],
		"social_relations": "Owners, managers and wage earners form new classes; organised labour and shareholders both press the state.",
		"cultural_traits": ["Industrial time", "Public societies", "Urban spectacle"],
		"class_weights": {"landowners": 0.9, "merchants": 1.25, "officials": 1.04, "farmers": 0.85, "laborers": 1.12, "artisans": 1.08, "scholars": 1.04},
		"government_affinity": ["republic", "democratic_republic", "oligarchy", "monarchy", "merchant_republic"], "mobility_mod": 0.12,
		"modifiers": {"industry_efficiency": 0.10, "research_rate": 0.05, "lower_satisfaction": -0.04, "health": -0.03},
		"law_affinity": {"guild_charters": 0.06, "public_schooling": 0.08, "public_health": 0.08, "land_reform": 0.04, "tariff_walls": 0.03},
		"wealth_bias": {"merchants": 0.03, "laborers": 0.015, "artisans": 0.015}
	}
}
const ASPIRATIONS: Dictionary = {
	"wealth": {"name": "Become wealthy", "desc": "Build a fortune through trade, craft or land."},
	"leader": {"name": "Become a respected leader", "desc": "Earn the trust of neighbours and seek office."},
	"family": {"name": "Raise a family", "desc": "Marry, raise children and secure their future."},
	"scholar": {"name": "Become a scholar", "desc": "Master letters, numbers and the secrets of the world."},
	"faith": {"name": "Become a religious leader", "desc": "Serve the faith and guide the community's morals."},
	"explore": {"name": "Explore the world", "desc": "Travel trade routes and map distant lands."},
	"land": {"name": "Acquire land", "desc": "Own fields, groves or pastures of one's own."},
	"military": {"name": "Achieve military distinction", "desc": "Win honour and rank through service in arms."},
	"community": {"name": "Improve their community", "desc": "Build wells, schools, roads and better homes."},
	"influence": {"name": "Gain political influence", "desc": "Win a voice in council, guild or court."}
}
const ASPIRATION_BY_CLASS: Dictionary = {
	"farmers": ["land", "family", "community", "wealth"],
	"laborers": ["wealth", "family", "community", "leader"],
	"artisans": ["wealth", "community", "influence", "family"],
	"merchants": ["wealth", "influence", "explore", "leader"],
	"scholars": ["scholar", "influence", "community", "leader"],
	"officials": ["leader", "influence", "wealth", "community"],
	"landowners": ["land", "influence", "leader", "military"]
}
const TRAITS: Array[String] = ["ambitious", "compassionate", "cautious", "curious", "loyal", "proud", "pious", "practical", "restless", "stubborn", "generous", "shrewd", "brave", "patient"]
const FEARS: Array[String] = ["failing their family", "poverty in old age", "dishonour", "the anger of the gods", "war taking their children", "losing their land", "being forgotten", "disease and famine", "the ruler's displeasure", "foreign conquest"]
const LOYALTIES: Array[String] = ["family", "clan and neighbours", "the ruler", "the faith", "their guild or trade", "the realm", "the village", "the old customs"]
const BELIEF_SNIPPETS: Dictionary = {
	"faith": ["The clergy keep the calendar of festivals", "Prayer and offering bring good harvests", "The sacred text guides daily choices"],
	"work": ["Honest work earns respect", "A full storehouse is the safest wealth", "A good name outlives gold"],
	"family": ["Children carry the family's name", "Elders deserve a seat by the fire", "Marriage joins two households"],
	"realm": ["The ruler's justice should protect the weak", "Every district owes service to the realm", "Laws bind noble and commoner alike"]
}
const OCCUPATIONS_BY_CLASS: Dictionary = {
	"farmers": ["Tenant farmer", "Freeholder", "Orchard keeper", "Herder"],
	"laborers": ["Dock hand", "Well digger", "Road mender", "Mill hand"],
	"artisans": ["Potter", "Weaver", "Carpenter", "Blacksmith"],
	"merchants": ["Caravan trader", "Shopkeeper", "Ship broker", "Money changer"],
	"scholars": ["Scribe", "Temple teacher", "Star reader", "Physician's student"],
	"officials": ["Tax clerk", "Court scribe", "Reeve", "Magistrate's assistant"],
	"landowners": ["Lesser squire", "Estate holder", "Grove lord", "Patrician"]
}


static func _rng_for(world: WorldState, stream: String) -> RandomNumberGenerator:
	return world.rng(stream)


static func _pick(rng: RandomNumberGenerator, arr: Array) -> Variant:
	if arr.is_empty():
		return ""
	return arr[rng.randi_range(0, arr.size() - 1)]


static func _pick_str(rng: RandomNumberGenerator, arr: Array) -> String:
	return str(_pick(rng, arr))


static func _str_array(src: Variant) -> Array:
	var out: Array = []
	if typeof(src) == TYPE_ARRAY:
		for v: Variant in src:
			out.append(str(v))
	return out


static func aspiration_name(aid: String) -> String:
	return str((ASPIRATIONS.get(aid, {}) as Dictionary).get("name", aid.capitalize()))


static func society_name(sid: String) -> String:
	return str(SOCIETY_NAMES.get(sid, sid.capitalize()))


static func society_desc(sid: String) -> String:
	var canon: String = canonical_type(sid)
	return str(SOCIETY_DESCRIPTIONS.get(canon, ""))


static func canonical_type(sid: String) -> String:
	var c: String = str(LEGACY_TYPES.get(sid, sid))
	if SOCIETY_NAMES.has(c):
		return c
	return sid


static func profile_of(sid: String) -> Dictionary:
	var c: String = canonical_type(sid)
	var v: Variant = SOCIETY_PROFILES.get(c, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func society_institutions(sid: String) -> Array:
	return _profile_list(sid, "institutions")


static func society_laws(sid: String) -> Array:
	return _profile_list(sid, "laws")


static func society_traits(sid: String) -> Array:
	return _profile_list(sid, "cultural_traits")


static func _profile_list(sid: String, key: String) -> Array:
	var p: Dictionary = profile_of(sid)
	var v: Variant = p.get(key, [])
	return v if typeof(v) == TYPE_ARRAY else []


static func power_structure(sid: String) -> String:
	return str(profile_of(sid).get("power_structure", ""))


static func social_relations(sid: String) -> String:
	return str(profile_of(sid).get("social_relations", ""))


static func law_bias(civ: CivilizationState, lid: String) -> float:
	if civ == null:
		return 0.0
	var aff: Variant = profile_of(civ.society_type).get("law_affinity", {})
	if typeof(aff) == TYPE_DICTIONARY:
		return float((aff as Dictionary).get(lid, 0.0))
	return 0.0


static func make_citizen(world: WorldState, civ: CivilizationState, s: SettlementState, rng: RandomNumberGenerator, age_range: Vector2i = Vector2i(18, 62), faith_cache: Dictionary = {}) -> Dictionary:
	var cid: int = world.next_citizen_id
	world.next_citizen_id += 1
	var class_id: String = _weighted_class(s.classes, rng)
	var asp_pool: Array = ASPIRATION_BY_CLASS.get(class_id, ["community", "family", "wealth"]) as Array
	var aspiration: String = str(asp_pool[rng.randi_range(0, asp_pool.size() - 1)])
	var age: int = rng.randi_range(age_range.x, age_range.y)
	var dynasty: String = ""
	if class_id == "landowners" or rng.randf() < 0.3:
		dynasty = NameGen.dynasty_name(civ.culture_id, rng)
	var full_name: String = NameGen.person_name(civ.culture_id, rng, dynasty)
	full_name = full_name.strip_edges()
	var ident: Dictionary = CultureSim.ensure_identity(civ)
	var traits: Array = []
	for _i: int in range(3):
		var t: String = TRAITS[rng.randi_range(0, TRAITS.size() - 1)]
		if not traits.has(t):
			traits.append(t)
	var job_pool: Array = OCCUPATIONS_BY_CLASS.get(class_id, ["Villager"]) as Array
	var job: String = str(job_pool[rng.randi_range(0, job_pool.size() - 1)])
	var fctx: Dictionary = faith_cache.get(civ.id, {})
	if fctx.is_empty():
		var base_faith: int = civ.religion_id
		var base_maj_share: float = 1.0
		var rel_mix: Dictionary = civ.religion_mix
		if not rel_mix.is_empty():
			var best: float = -1.0
			base_maj_share = 0.0
			for rk: Variant in rel_mix:
				var rv: float = float(rel_mix[rk])
				if rv > best:
					best = rv
					base_faith = int(str(rk))
				base_maj_share = maxf(base_maj_share, rv)
			base_maj_share = clampf(base_maj_share, 0.0, 1.0)
		var base_rels: Array[Dictionary] = ReligionSim.faith_breakdown(world, rel_mix)
		var second_id: int = -1
		if base_rels.size() > 1:
			second_id = int(base_rels[1]["id"])
		var base_rel: Dictionary = ReligionSim.religion_by_id(world, base_faith)
		fctx = {
			"faith_id": base_faith,
			"maj_share": base_maj_share,
			"second_id": second_id,
			"has_second": base_rels.size() > 1,
			"name": str(base_rel.get("name", "Unknown faith")) if not base_rel.is_empty() else "No faith",
			"deity": str(base_rel.get("deity", "the divine")),
		}
		faith_cache[civ.id] = fctx
	var faith_id: int = int(fctx["faith_id"])
	var second_id: int = int(fctx["second_id"])
	var has_second: bool = bool(fctx["has_second"])
	var chosen_name: String = str(fctx["name"])
	var chosen_deity: String = str(fctx["deity"])
	if has_second and rng.randf() < (1.0 - float(fctx["maj_share"])) * 1.4:
		faith_id = second_id
		var chosen_rel: Dictionary = ReligionSim.religion_by_id(world, faith_id)
		chosen_name = str(chosen_rel.get("name", "Unknown faith")) if not chosen_rel.is_empty() else "No faith"
		chosen_deity = str(chosen_rel.get("deity", "the divine"))
	var family: Array = []
	if age >= 24 and rng.randf() < 0.7:
		family.append("Spouse: " + NameGen.person_name(civ.culture_id, rng, dynasty).get_slice(" ", 0))
	if age >= 30 and rng.randf() < 0.75:
		var kids: int = rng.randi_range(1, 3)
		for _k: int in range(kids):
			family.append("Child: " + NameGen.person_name(civ.culture_id, rng, dynasty).get_slice(" ", 0))
	if family.is_empty():
		family.append("Kin: " + NameGen.person_name(civ.culture_id, rng, dynasty).get_slice(" ", 0))
	var loyal: String = LOYALTIES[rng.randi_range(0, LOYALTIES.size() - 1)]
	var belief_groups: Array = ["work", "family", "realm"]
	if float(civ.personality.get("piety", 0.5)) > 0.35 or rng.randf() < 0.5:
		belief_groups.append("faith")
	var beliefs: Array = []
	beliefs.append("Believes in %s (%s)" % [chosen_deity, chosen_name])
	for _b: int in range(2):
		beliefs.append(_pick_str(rng, BELIEF_SNIPPETS[_pick_str(rng, belief_groups)] as Array))
	var wealth: float = float(s.wealth / maxf(1.0, s.population)) * rng.randf_range(0.35, 1.6) * (1.8 if class_id in ["landowners", "merchants"] else 1.0)
	var seed_val: int = rng.randi_range(1, 9999)
	var citizen: Dictionary = {
		"id": cid, "name": full_name, "age": age, "class_id": class_id, "occupation": job,
		"aspiration": aspiration, "personality": traits, "fear": FEARS[rng.randi_range(0, FEARS.size() - 1)],
		"loyalty": loyal, "beliefs": beliefs, "religion_id": faith_id, "religion_name": chosen_name,
		"culture": str(ident.get("name", civ.culture_name)), "wealth": wealth, "family": family,
		"settlement_id": s.id, "civ_id": civ.id, "alive": true, "goal_progress": rng.randf_range(0.05, 0.3),
		"history": ["Born in %s in Year %d." % [s.name, maxi(1, world.year - age)]],
		"look": seed_val, "roster_tier": "core"
	}
	citizen["relationships"] = _relationships_for(world, civ, s, class_id, rng)
	CitizenLife.ensure_citizen_fields(world, civ, s, citizen)
	return citizen


static func _relationships_for(world: WorldState, civ: CivilizationState, s: SettlementState, class_id: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	if civ.ruler != null and rng.randf() < 0.35:
		out.append("%s — ruler of %s" % [civ.ruler.name, civ.name])
	if s.governor != null and rng.randf() < 0.5:
		out.append("%s — governor of %s" % [s.governor.name, s.name])
	for n: NotablePerson in civ.notables:
		if n.alive and rng.randf() < 0.22 and out.size() < 3:
			out.append("%s — %s" % [n.name, n.role_display().to_lower()])
	if out.is_empty():
		var peer: String = NameGen.person_name(civ.culture_id, rng).get_slice(" ", 0)
		out.append("%s — %s neighbour" % [peer, s.name])
	out.append("%s — %s" % [str(ASPIRATIONS.get(str(_pick_str(rng, ["community", "faith", "leader"])), {}).get("name", "community")), "personal circle"])
	return out


static func _weighted_class(classes: Dictionary, rng: RandomNumberGenerator) -> String:
	var ids: Array = GameData.CLASS_IDS
	var total: float = 0.0
	for cid: String in ids:
		total += maxf(0.0, float(classes.get(cid, 0.0)))
	if total <= 0.0:
		return "farmers"
	var roll: float = rng.randf() * total
	var acc: float = 0.0
	for cid2: String in ids:
		acc += maxf(0.0, float(classes.get(cid2, 0.0)))
		if roll <= acc:
			return cid2
	return "farmers"


static func initialize_world(world: WorldState) -> void:
	var rng: RandomNumberGenerator = world.rng("society")
	for civ: CivilizationState in world.civs:
		if civ.alive:
			if civ.society_type != "":
				civ.society_type = canonical_type(civ.society_type)
			_update_society_type(world, civ, true, rng)
			if civ.social_mobility <= 0.0:
				civ.social_mobility = 0.35
			if civ.class_wealth.is_empty():
				civ.class_wealth = _base_class_wealth()
	for s: SettlementState in world.settlements:
		var civ2: CivilizationState = world.civ(s.civ_id)
		if s.population >= 1.0 and s.citizens.is_empty() and civ2 != null and civ2.alive:
			_populate_citizens(world, civ2, s, rng)
		CitizenLife.ensure_neighborhoods(s)
		if civ2 != null and civ2.alive and not s.citizens.is_empty():
			CitizenLife.link_roster(world, civ2, s)


static func ensure_world(world: WorldState) -> void:
	if world == null:
		return
	var rng: RandomNumberGenerator = world.rng("society")
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		if civ.society_type != "":
			civ.society_type = canonical_type(civ.society_type)
		if civ.society_type == "" or not SOCIETY_NAMES.has(civ.society_type):
			_update_society_type(world, civ, true, rng)
		if civ.social_mobility <= 0.0:
			civ.social_mobility = 0.35
		if civ.class_wealth.is_empty():
			civ.class_wealth = _base_class_wealth()
	for s: SettlementState in world.settlements:
		var c: CivilizationState = world.civ(s.civ_id)
		if s.population >= 1.0 and s.citizens.is_empty() and c != null and c.alive:
			_populate_citizens(world, c, s, rng)
		# Keep the representative roster bounded.
		_trim_citizens(s)
		CitizenLife.ensure_neighborhoods(s)
		if c != null and c.alive and not s.citizens.is_empty():
			CitizenLife.link_roster(world, c, s)


static func _base_class_wealth() -> Dictionary:
	return {"farmers": 0.7, "laborers": 0.45, "artisans": 1.0, "merchants": 2.6, "scholars": 1.1, "officials": 1.7, "landowners": 3.2}


static func _citizen_target(s: SettlementState) -> int:
	if s.population < 40.0:
		return 2
	if s.population >= 2500.0:
		return 6
	if s.population >= 900.0:
		return 5
	return 4


static func _populate_citizens(world: WorldState, civ: CivilizationState, s: SettlementState, rng: RandomNumberGenerator) -> void:
	# Keep a bounded roster of 2-6 representatives: top up missing citizens and
	# trim excess instead of appending on every population edit or annual pass.
	var want: int = _citizen_target(s)
	var kept: Array = []
	if s.citizens is Array:
		for c: Variant in s.citizens:
			if typeof(c) == TYPE_DICTIONARY and kept.size() < want:
				kept.append(c)
	s.citizens = kept
	while s.citizens.size() < want:
		s.citizens.append(make_citizen(world, civ, s, rng))
	CitizenLife.link_roster(world, civ, s)


static func _trim_citizens(s: SettlementState) -> void:
	if s.citizens.size() <= 6:
		return
	s.citizens.resize(6)


static func find_citizen(world: WorldState, citizen_id: int) -> Dictionary:
	if world == null:
		return {}
	for s: SettlementState in world.settlements:
		for c: Variant in s.citizens:
			if typeof(c) == TYPE_DICTIONARY and int((c as Dictionary).get("id", -1)) == citizen_id:
				return c
		for hm: Variant in s.household_members:
			if typeof(hm) == TYPE_DICTIONARY and int((hm as Dictionary).get("id", -1)) == citizen_id:
				return hm
	for s2: SettlementState in world.settlements:
		for a: Variant in s2.citizen_archive:
			if typeof(a) == TYPE_DICTIONARY and int((a as Dictionary).get("id", -1)) == citizen_id:
				return a
	return {}


static func citizen_settlement(world: WorldState, citizen_id: int) -> SettlementState:
	if world == null:
		return null
	for s: SettlementState in world.settlements:
		for c: Variant in s.citizens:
			if typeof(c) == TYPE_DICTIONARY and int((c as Dictionary).get("id", -1)) == citizen_id:
				return s
		for hm: Variant in s.household_members:
			if typeof(hm) == TYPE_DICTIONARY and int((hm as Dictionary).get("id", -1)) == citizen_id:
				return s
	for s2: SettlementState in world.settlements:
		for a: Variant in s2.citizen_archive:
			if typeof(a) == TYPE_DICTIONARY and int((a as Dictionary).get("id", -1)) == citizen_id:
				return s2
	return null


static func government_fit_bonus(civ: CivilizationState, gid: String) -> float:
	if civ == null or gid == "":
		return 0.0
	var aff: Variant = profile_of(canonical_type(civ.society_type)).get("government_affinity", [])
	if typeof(aff) == TYPE_ARRAY and (aff as Array).has(gid):
		return 0.08
	return 0.0


static func class_power(civ: CivilizationState, class_id: String) -> float:
	# Power blends population share, wealth, and the realm's social structure:
	# who owns land, offices, guilds or votes. Weights live in SOCIETY_PROFILES.
	var share: float = float(civ.classes.get(class_id, 0.0))
	var wealth_factor: float = float(FACTION_WEALTH.get(class_id, 1.0))
	var wmap: Variant = profile_of(civ.society_type).get("class_weights", {})
	var sw: float = 1.0
	if typeof(wmap) == TYPE_DICTIONARY:
		sw = float((wmap as Dictionary).get(class_id, 1.0))
	if class_id == "scholars" and civ.has_law("public_schooling"):
		sw += 0.12
	return clampf(share * wealth_factor * sw * 1.4, 0.0, 1.0)


const FACTION_WEALTH: Dictionary = {"farmers": 0.8, "laborers": 0.6, "artisans": 0.95, "merchants": 1.75, "scholars": 1.05, "officials": 1.35, "landowners": 1.8}


static func _update_society_type(world: WorldState, civ: CivilizationState, silent: bool, rng: RandomNumberGenerator) -> void:
	var old: String = canonical_type(civ.society_type) if civ.society_type != "" else ""
	var total_pop: float = 0.0
	var urban_pop: float = 0.0
	var edu_sum: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s == null or s.civ_id != civ.id:
			continue
		total_pop += s.population
		if s.tier in ["Town", "City", "Metropolis"]:
			urban_pop += s.population
		edu_sum += float(s.services.get("education", 0.3)) * s.population
	var techs: int = _tech_count(civ)
	var chem: bool = civ.has_tech("currency")
	var gov: String = civ.government
	var n_set: int = civ.settlement_ids.size()
	var landowner: float = float(civ.classes.get("landowners", 0.0))
	var merchant: float = float(civ.classes.get("merchants", 0.0))
	var avg_edu: float = edu_sum / maxf(1.0, total_pop)
	var sector: String = ""
	if gov == "tribal_confederation":
		if n_set <= 2 and techs < 7:
			sector = "tribal"
		elif n_set <= 4 and techs < 14:
			sector = "chiefdom"
		else:
			sector = "confederation"
	elif gov == "clan_chiefdom":
		sector = "tribal" if (n_set <= 1 and techs < 5) else "chiefdom"
	elif gov == "theocracy":
		sector = "theocratic"
	elif gov == "centralized_empire":
		sector = "centralized_empire"
	elif gov == "dictatorship":
		sector = "centralized_empire" if (world.region_count(civ.id) >= 12 and techs >= 16) else "monarchy"
	elif gov in ["merchant_republic", "merchant_commonwealth"]:
		sector = "merchant_republic"
	elif gov == "city_state":
		sector = "merchant_republic" if (merchant > 0.085 and chem and urban_pop >= total_pop * 0.45) else "city_state"
	elif gov == "federation":
		sector = "confederation"
	elif gov in ["republic", "democratic_republic"]:
		sector = "republic"
	elif gov == "oligarchy":
		if merchant > landowner and merchant > 0.1 and chem:
			sector = "merchant_republic"
		elif landowner > 0.13:
			sector = "feudal"
		else:
			sector = "monarchy"
	elif gov == "feudal_monarchy":
		sector = "feudal" if (landowner > 0.06 or n_set >= 3 or techs < 12) else "monarchy"
	elif gov == "monarchy":
		if world.region_count(civ.id) >= 15 and techs >= 18:
			sector = "centralized_empire"
		elif landowner > 0.14 and techs < 12:
			sector = "feudal"
		elif techs >= 14 and (civ.has_tech("steam_power") or (civ.has_tech("steelmaking") and civ.has_tech("joint_stock"))):
			sector = "industrial"
		else:
			sector = "monarchy"
	if sector == "":
		if civ.has_tech("steam_power") or (civ.has_tech("steelmaking") and civ.has_tech("joint_stock")):
			sector = "industrial"
		elif urban_pop > total_pop * 0.55 and techs >= 20:
			sector = "merchant_republic"
		elif old != "" and SOCIETY_NAMES.has(old):
			sector = old
		elif avg_edu > 0.45 and techs >= 14:
			sector = "republic"
		elif techs < 7:
			sector = "tribal" if (old == "" or old == "tribal") else "chiefdom"
		else:
			sector = "monarchy"
	# A nomadic label fits herding cultures with tiny settlement footprints.
	if sector in ["tribal", "chiefdom", "monarchy", "feudal"] and civ.culture_id == "veyari" and n_set <= 2:
		sector = "nomadic"
	if sector == "":
		sector = "monarchy"
	if sector == old:
		civ.society_type = sector
		return
	civ.society_type = sector
	if old == "":
		return
	# Society type changes have real institutional effects.
	var prof: Dictionary = profile_of(sector)
	var mob_mod: float = float(prof.get("mobility_mod", 0.0))
	civ.social_mobility = clampf(civ.social_mobility + mob_mod * 0.6, 0.1, 0.9)
	civ.stability = clampf(civ.stability - 0.035, 0.0, 1.0)
	if not silent:
		world.record_event("society", "%s becomes a %s" % [civ.name, society_name(sector)],
			"Slow changes in work, wealth and law have reshaped %s into a %s. %s Its key institutions are: %s." % [civ.name, society_name(sector).to_lower(), society_desc(sector), ", ".join(_profile_list(sector, "institutions"))],
			3, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
				"causes": ["Urban population, technology, class structure and the form of government shifted enough to change the realm's social order.",
					"The realm is now ruled as a %s." % GameData.government_name(civ.government)],
				"immediate": "A new social structure changes class power, mobility and politics; stability dips during the transition.", "icon": "society"})


static func civilian_techs(civ: CivilizationState) -> int:
	return _tech_count(civ)


static func _tech_count(civ: CivilizationState) -> int:
	var n: int = 0
	for k: Variant in civ.techs:
		if bool(civ.techs[k]):
			n += 1
	return n


static func monthly_step(world: WorldState) -> void:
	# Cheap monthly upkeep: class wealth drifts with production and inequality,
	# and the hidden unrest from religious/social tension feeds back into civs.
	for civ: CivilizationState in world.alive_civs():
		if civ.class_wealth.is_empty():
			civ.class_wealth = _base_class_wealth()
		civ.religious_tension = ReligionSim.tension(civ)
		if civ.religious_tension > 0.18 and int(world.tick_count) % 6 == 0:
			civ.unrest = clampf(civ.unrest + civ.religious_tension * 0.008, 0.0, 1.0)
		# Class power updates feed the existing faction system.
		var total_power: float = 0.0
		var powers: Dictionary = {}
		for cid: String in GameData.CLASS_IDS:
			var p: float = class_power(civ, cid)
			powers[cid] = p
			total_power += p
		if total_power > 0.0:
			for cid2: String in GameData.CLASS_IDS:
				var existing: Dictionary = civ.factions.get(cid2, {})
				if existing.is_empty():
					continue
				var share_power: float = float(powers[cid2]) / total_power
				existing["power"] = clampf(float(existing.get("power", share_power)) * 0.85 + share_power * 0.15, 0.0, 1.0)
				civ.factions[cid2] = existing
	CitizenLife.monthly_step(world)


static func annual_step(world: WorldState) -> void:
	var rng: RandomNumberGenerator = world.rng("society")
	var _tciv: int = Time.get_ticks_usec() if Prof.enabled else 0
	for civ: CivilizationState in world.alive_civs():
		_update_society_type(world, civ, false, rng)
		_update_mobility(world, civ)
		_update_class_wealth(world, civ, rng)
	if Prof.enabled: Prof.add("society.civ_update", _tciv)
	var _tlife: int = Time.get_ticks_usec() if Prof.enabled else 0
	var war_civs: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			war_civs[w.attacker] = true
			war_civs[w.defender] = true
	var faith_cache: Dictionary = {}
	var moves: Array = []
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ2: CivilizationState = world.civ(s.civ_id)
		if civ2 == null or not civ2.alive:
			continue
		_life_step(world, civ2, s, rng, war_civs.has(civ2.id), faith_cache, moves)
	CitizenLife.apply_migrations(world, moves)
	if Prof.enabled: Prof.add("society.life", _tlife)


static func _update_mobility(world: WorldState, civ: CivilizationState) -> void:
	var edu: float = 0.0
	var pop: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			edu += float(s.services.get("education", 0.3)) * s.population
			pop += s.population
	edu /= maxf(1.0, pop)
	var target: float = 0.28 + edu * 0.40 + (0.12 if civ.laws.get("public_schooling", false) else 0.0) + (0.10 if civ.has_tech("printing_press") else 0.0)
	var stype: String = canonical_type(civ.society_type)
	target += float(profile_of(stype).get("mobility_mod", 0.0))
	if civ.laws.get("land_reform", false):
		target += 0.06
	civ.social_mobility = clampf(civ.social_mobility + (clampf(target, 0.08, 0.88) - civ.social_mobility) * 0.10, 0.05, 0.95)


static func _update_class_wealth(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	if civ.class_wealth.is_empty():
		civ.class_wealth = _base_class_wealth()
	var production: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			production += s.production_value
	# Prosperity lifts all boats, but merchant and landowning fortunes rise faster
	# in unequal societies; progressive taxation and mobility flatten the curve.
	var inequality: float = 1.0 - civ.social_mobility
	var base_wealth: Dictionary = _base_class_wealth()
	var upper_cut: bool = bool(civ.laws.get("land_reform", false)) or bool(civ.laws.get("debt_relief", false))
	var lower_boost: bool = bool(civ.laws.get("grain_dole", false)) or bool(civ.laws.get("public_health", false))
	var stype: String = canonical_type(civ.society_type)
	var merchant_rep: bool = stype == "merchant_republic"
	var mobile: bool = civ.social_mobility > 0.5
	var wal: Dictionary = civ.class_wealth
	var wbias_v: Variant = profile_of(stype).get("wealth_bias", {})
	var wbias: Dictionary = wbias_v if typeof(wbias_v) == TYPE_DICTIONARY else {}
	for cid: String in GameData.CLASS_IDS:
		var base: float = float(base_wealth.get(cid, 1.0))
		var drift: float = (rng.randf() - 0.5) * 0.03
		var trend: float = float(wbias.get(cid, 0.0)) * 0.6
		if cid == "merchants" or cid == "landowners":
			trend = 0.035 * inequality + (0.03 if merchant_rep else 0.0)
			if upper_cut:
				trend -= 0.04
		elif cid == "laborers" or cid == "farmers":
			trend = -0.025 * inequality + (0.035 if mobile else 0.0)
			if lower_boost:
				trend += 0.03
		wal[cid] = clampf(float(wal.get(cid, base)) + trend + drift, 0.2, 6.0)
	if production > 0.0 and world.year % 5 == 0 and rng.randf() < 0.25:
		# A wealthy class funds something visible.
		if float(civ.class_wealth.get("merchants", 1.0)) > 2.2:
			var host: SettlementState = world.settlement(civ.capital_id)
			if host != null and host.has_building("market"):
				host.wealth += host.population * 0.12
				host.add_history("Year %d — Merchant houses endowed a new market hall." % world.year)
				civ.add_history({"year": world.year, "merchant_wealth": float(civ.class_wealth["merchants"])})


static func _life_bonuses(s: SettlementState, civ: CivilizationState, at_war: bool, has_school_or_library: bool, has_cropland: bool, has_sailing: bool, education_service: float, order_service: float, wealth_ratio_ok: bool, stability_gt_05: bool, stability_gt_045: bool, clergy_gt: bool, landowners_low: bool) -> Dictionary:
	return {
		"wealth": 0.05 if wealth_ratio_ok else 0.0,
		"leader": 0.04 if stability_gt_05 and civ.legitimacy > 0.5 else 0.0,
		"family": 0.06 if s.satisfaction > 0.5 and s.last_food_ratio > 0.85 else 0.0,
		"scholar": 0.06 if education_service > 0.4 or has_school_or_library else 0.0,
		"faith": 0.045 if clergy_gt or civ.religious_tolerance < 0.5 else 0.0,
		"explore": 0.05 if s.trade_volume > 5.0 or has_sailing else 0.0,
		"land": 0.035 if landowners_low or has_cropland else 0.0,
		"military": 0.05 if civ.military > 0.0 and (at_war or civ.military > 30.0) else 0.0,
		"community": 0.045 if s.satisfaction > 0.48 or s.infrastructure > 35.0 else 0.0,
		"influence": 0.04 if stability_gt_045 and order_service > 0.4 else 0.0,
	}


static func _life_step(world: WorldState, civ: CivilizationState, s: SettlementState, rng: RandomNumberGenerator, at_war: bool, faith_cache: Dictionary = {}, moves: Array = []) -> void:
	if s.citizens.is_empty():
		_populate_citizens(world, civ, s, rng)
	var has_school_or_library: bool = s.has_building("school") or s.has_building("library")
	var has_cropland: bool = s.has_building("cropland")
	var has_sailing: bool = civ.has_tech("sailing")
	var education_service: float = float(s.services.get("education", 0.3))
	var order_service: float = float(s.services.get("order", 0.4))
	var wealth_ratio_ok: bool = s.production_value / maxf(1.0, s.population) > 0.05
	var epidemic_active: bool = s.epidemic_months > 0
	var hardship_food_war: bool = at_war or s.last_food_ratio < 0.6
	var stability_gt_05: bool = civ.stability > 0.5
	var stability_gt_045: bool = civ.stability > 0.45
	var clergy_gt: bool = civ.clergy_power > 0.3
	var landowners_low: bool = float(civ.classes.get("landowners", 0.0)) < 0.2
	var unrest_high: bool = civ.unrest > 0.55
	var asp_bonus: Dictionary = _life_bonuses(s, civ, at_war, has_school_or_library, has_cropland, has_sailing, education_service, order_service, wealth_ratio_ok, stability_gt_05, stability_gt_045, clergy_gt, landowners_low)
	var hardship_now: bool = s.satisfaction < 0.38 or s.last_food_ratio < 0.7 or unrest_high
	var year_now: int = world.year
	var s_name: String = s.name
	var s_pop_den: float = maxf(1.0, s.population)
	var civ_culture: String = civ.culture_id
	var mobility_roll: float = 0.08 * civ.social_mobility
	var keep: Array = []
	for entry: Variant in s.citizens:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var c: Dictionary = entry as Dictionary
		if not bool(c.get("alive", true)):
			continue
		var age: int = int(c.get("age", 30)) + 1
		c["age"] = age
		# Mortality and aging out of the representative roster.
		var death_chance: float = 0.0
		if age >= 55:
			death_chance = clampf((float(age) - 52.0) * 0.012, 0.0, 0.55)
		if epidemic_active:
			death_chance += 0.05
		if hardship_food_war:
			death_chance += 0.02
		if rng.randf() < death_chance:
			CitizenLife.archive_citizen(world, s, c, "Died at age %d in %s." % [age, s_name], year_now, false)
			# A younger relative or neighbour takes their place in the roster.
			var newcomer: Dictionary = make_citizen(world, civ, s, rng, Vector2i(18, 62), faith_cache)
			newcomer["family"] = (c.get("family", []) as Array).duplicate() if typeof(c.get("family")) == TYPE_ARRAY else []
			keep.append(newcomer)
			continue
		# Aspiration progress responds to real settlement conditions. The bonus
		# table is cached per settlement and refreshed after a milestone can alter
		# local conditions.
		var prog: float = float(c.get("goal_progress", 0.1))
		var asp: String = str(c.get("aspiration", "community"))
		var gain: float = 0.02 + rng.randf() * 0.04
		gain += float(asp_bonus.get(asp, 0.0))
		if asp == "wealth":
			c["wealth"] = float(c.get("wealth", 0.0)) + maxf(0.0, float(s.wealth) / s_pop_den) * 0.08
		# Hardship stalls or reverses progress.
		if hardship_now:
			gain -= 0.07
		prog = clampf(prog + gain, 0.0, 1.0)
		c["goal_progress"] = prog
		# Keep family and relationships alive as the world changes.
		if rng.randf() < 0.12:
			var fam_v: Variant = c.get("family", [])
			var fam: Array = fam_v if typeof(fam_v) == TYPE_ARRAY else []
			if fam.size() < 4 and age >= 22 and age <= 44 and asp == "family":
				fam.append("Child: " + NameGen.person_name(civ_culture, rng, "").get_slice(" ", 0))
				c["family"] = fam
				_append_citizen_history(c, "Year %d — Welcomed a new child." % year_now)
		# Aspiration milestone: a life event grounded in the citizen's goal.
		var asp_done: bool = bool(c.get("aspiration_done", false))
		if prog >= 1.0 and not asp_done:
			c["aspiration_done"] = true
			asp_done = true
			_citizen_fulfilled(world, civ, s, c, rng)
			asp_bonus = _life_bonuses(s, civ, at_war, has_school_or_library, has_cropland, has_sailing, education_service, order_service, wealth_ratio_ok, stability_gt_05, stability_gt_045, clergy_gt, landowners_low)
			hardship_now = s.satisfaction < 0.38 or s.last_food_ratio < 0.7 or unrest_high
		# Ambition can shift after a milestone or after long frustration.
		if asp_done and rng.randf() < 0.15:
			var new_asp: String = _pick_str(rng, ASPIRATION_BY_CLASS.get(str(c.get("class_id", "farmers")), ["community"]) as Array)
			if new_asp != asp:
				c["aspiration"] = new_asp
				c["goal_progress"] = 0.0
				c["aspiration_done"] = false
				_append_citizen_history(c, "Year %d — Turned from %s to a new aim: %s." % [year_now, aspiration_name(asp), aspiration_name(new_asp)])
		# Rare upward mobility or office for high-achieving citizens.
		if float(c.get("goal_progress", 0.1)) > 0.7 and rng.randf() < mobility_roll and str(c.get("class_id", "")) in ["farmers", "laborers", "artisans"]:
			var from_cls: String = str(c["class_id"])
			var to_cls: String = "merchants" if from_cls == "artisans" else "artisans" if from_cls == "laborers" else "officials" if asp in ["leader", "influence"] else from_cls
			if to_cls != from_cls:
				c["class_id"] = to_cls
				var occ: Array = OCCUPATIONS_BY_CLASS.get(to_cls, ["Villager"]) as Array
				c["occupation"] = str(occ[rng.randi_range(0, occ.size() - 1)])
				c["neighborhood"] = CitizenLife.neighborhood_for_class(to_cls)
				c["routine"] = CitizenLife.build_schedule(c, s)
				_append_citizen_history(c, "Year %d — Rose from %s to %s through %s." % [year_now, GameData.class_display(from_cls).to_lower(), GameData.class_display(to_cls).to_lower(), aspiration_name(asp).to_lower()])
				civ.add_history({"year": year_now, "mobility": 1.0, "mobility_rate": civ.social_mobility})
		keep.append(c)
	# Keep roster bounded; living citizens first.
	if keep.size() > 6:
		keep.resize(6)
	s.citizens = keep
	# Deep citizen life runs on core citizens and household members with local
	# deterministic rolls, leaving macro society streams untouched.
	CitizenLife.annual_settlement_pass(world, civ, s, moves)


static func _append_citizen_history(c: Dictionary, text: String) -> void:
	var hist_v: Variant = c.get("history", [])
	var hist: Array = hist_v if typeof(hist_v) == TYPE_ARRAY else []
	hist.append(text)
	while hist.size() > 24:
		hist.pop_front()
	c["history"] = hist


static func _citizen_fulfilled(world: WorldState, civ: CivilizationState, s: SettlementState, c: Dictionary, rng: RandomNumberGenerator) -> void:
	var asp: String = str(c.get("aspiration", "community"))
	var cname: String = str(c.get("name", "A citizen"))
	var label: String = aspiration_name(asp)
	_append_citizen_history(c, "Year %d — Achieved a life's aim: %s." % [world.year, label])
	match asp:
		"wealth":
			c["wealth"] = float(c.get("wealth", 0.0)) * 1.6 + 25.0
			if str(c.get("class_id", "")) == "farmers" or str(c.get("class_id", "")) == "laborers":
				c["class_id"] = "merchants"
				c["occupation"] = "Shopkeeper"
				c["neighborhood"] = CitizenLife.neighborhood_for_class("merchants")
			s.wealth += 12.0
		"leader", "influence":
			civ.legitimacy = clampf(civ.legitimacy + 0.012, 0.0, 1.0)
			if s.governor != null:
				_append_citizen_history(c, "Year %d — Served on the council beside Governor %s." % [world.year, s.governor.name])
		"family":
			s.satisfaction = clampf(s.satisfaction + 0.008, 0.0, 1.0)
		"scholar":
			if rng.randf() < 0.35 and civ.research_focus != "":
				civ.research[civ.research_focus] = float(civ.research.get(civ.research_focus, 0.0)) + 6.0
				_append_citizen_history(c, "Year %d — Presented a treatise to the court scholars." % world.year)
		"faith":
			civ.religious_tolerance = clampf(civ.religious_tolerance + 0.015, 0.05, 0.98)
			civ.legitimacy = clampf(civ.legitimacy + 0.01, 0.0, 1.0)
		"explore":
			s.trade_volume += 2.0
			civ.prestige += 0.6
		"land":
			s.wealth += 8.0
		"military":
			civ.military += 4.0
			civ.prestige += 0.5
		"community":
			s.infrastructure = minf(100.0, s.infrastructure + 2.0)
			s.satisfaction = clampf(s.satisfaction + 0.012, 0.0, 1.0)
	# Milestones of ordinary people appear in local history and occasionally as chronicle events.
	s.add_history("Year %d — %s, %s, achieved a life's aim: %s." % [world.year, cname, str(c.get("occupation", "citizen")).to_lower(), label])
	if int(world.year) % 3 == 0 and rng.randf() < 0.30:
		world.record_event("society", "%s: %s" % [civ.name, _citizen_headline(cname, asp, s.name)],
			"%s, a %s of %s, has %s. Their story reflects the ambitions of ordinary people in %s." % [cname, str(c.get("occupation", "citizen")).to_lower(), s.name, label.to_lower(), civ.name],
			1, {"civ_ids": [civ.id], "settlement_id": s.id, "region_id": s.region_id, "location": s.name,
				"causes": ["Aspiration: %s" % str((ASPIRATIONS.get(asp, {}) as Dictionary).get("desc", "")),
					"Personality: %s; loyalty to %s." % [", ".join(_str_array(c.get("personality", []))), str(c.get("loyalty", "family"))]],
				"immediate": _citizen_outcome(asp), "icon": "citizen"})


static func _citizen_headline(cname: String, asp: String, place: String) -> String:
	match asp:
		"wealth": return "%s builds a fortune in %s" % [cname, place]
		"leader": return "%s wins the respect of %s" % [cname, place]
		"family": return "%s's household flourishes in %s" % [cname, place]
		"scholar": return "%s's learning is honoured in %s" % [cname, place]
		"faith": return "%s is acclaimed a spiritual guide in %s" % [cname, place]
		"explore": return "%s returns to %s with tales of distant roads" % [cname, place]
		"land": return "%s acquires a holding in %s" % [cname, place]
		"military": return "%s wins distinction in the service of %s" % [cname, place]
		"influence": return "%s gains a voice in the council of %s" % [cname, place]
		_: return "%s helps improve life in %s" % [cname, place]


static func _citizen_outcome(asp: String) -> String:
	match asp:
		"wealth": return "Local trade and household wealth rise."
		"leader", "influence": return "Public trust in the realm's institutions grows."
		"family": return "The settlement's households grow more content."
		"scholar": return "Local scholars advance the realm's learning."
		"faith": return "Religious life becomes more tolerant and respected."
		"explore": return "Trade ties and the realm's name spread farther."
		"land": return "Local estates and harvests prosper."
		"military": return "The realm's army and prestige grow."
		_: return "Roads, services and daily life improve."


static func describe_citizen(world: WorldState, c: Dictionary) -> String:
	if c.is_empty():
		return "Unknown citizen"
	var age: int = int(c.get("age", 30))
	var cls: String = GameData.class_display(str(c.get("class_id", "farmers")))
	return "%s, %d, %s (%s)" % [str(c.get("name", "Citizen")), age, str(c.get("occupation", "Villager")).to_lower(), cls.to_lower()]


static func lifestyle_summary(c: Dictionary) -> String:
	return "Aims to %s. Loyal to %s; fears %s." % [aspiration_name(str(c.get("aspiration", "community"))).to_lower(), str(c.get("loyalty", "family")), str(c.get("fear", "hard times"))]


static func social_summary(civ: CivilizationState) -> String:
	if civ == null:
		return ""
	return "%s · mobility %d%% · class wealth spreads from %.1f to %.1f" % [society_name(civ.society_type), int(round(civ.social_mobility * 100.0)), _min_wealth(civ), _max_wealth(civ)]


static func _min_wealth(civ: CivilizationState) -> float:
	var v: float = 99.0
	for cid: String in GameData.CLASS_IDS:
		if float(civ.classes.get(cid, 0.0)) > 0.02:
			v = minf(v, float(civ.class_wealth.get(cid, 1.0)))
	return 0.0 if v > 90.0 else v


static func _max_wealth(civ: CivilizationState) -> float:
	var v: float = 0.0
	for cid: String in GameData.CLASS_IDS:
		if float(civ.classes.get(cid, 0.0)) > 0.02:
			v = maxf(v, float(civ.class_wealth.get(cid, 1.0)))
	return v


static func top_citizens(world: WorldState, civ: CivilizationState, limit: int = 6) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s == null or s.civ_id != civ.id:
			continue
		for entry: Variant in s.citizens:
			if typeof(entry) == TYPE_DICTIONARY and bool((entry as Dictionary).get("alive", true)):
				out.append(entry as Dictionary)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.get("goal_progress", 0.0)) > float(b.get("goal_progress", 0.0)))
	if out.size() > limit:
		out.resize(limit)
	return out


static func spawn_citizens(world: WorldState, s: SettlementState, count: int) -> int:
	var civ: CivilizationState = world.civ(s.civ_id)
	if civ == null or not civ.alive or s == null:
		return 0
	var rng: RandomNumberGenerator = world.rng("society")
	var added: int = 0
	for _i: int in range(count):
		if s.citizens.size() >= 8:
			break
		s.citizens.append(make_citizen(world, civ, s, rng))
		added += 1
	if added > 0:
		CitizenLife.link_roster(world, civ, s)
	return added


static func citizen_headline(c: Dictionary) -> String:
	return _citizen_headline(str(c.get("name", "A citizen")), str(c.get("aspiration", "community")), "the realm")


static func summarize_family(c: Dictionary) -> String:
	var fam_v: Variant = c.get("family", [])
	var fam: Array = fam_v if typeof(fam_v) == TYPE_ARRAY else []
	return ", ".join(_str_array(fam)) if not fam.is_empty() else "No close kin recorded"
