class_name StatecraftSim
extends RefCounted
## Political institutions, public opinion, corruption, succession, diplomacy
## beyond treaties (rivalries, disputes, subjects) and military readiness.
## All state is stored on CivilizationState with backward-compatible defaults.

const SUBJECT_TRIBUTE: float = 0.06
const SUBJECT_VASSAL: float = 0.10
const RIVALRY_EVENT_COOLDOWN_TICKS: int = 72
const DISPUTE_COOLDOWN_TICKS: int = 96
const CRISIS_COOLDOWN_TICKS: int = 60
const ECONOMIC_CONFLICT_COOLDOWN_TICKS: int = 72
const CULTURAL_MOVEMENT_COOLDOWN_TICKS: int = 144
const CORRUPTION_SCANDAL_COOLDOWN_TICKS: int = 96
const COUNCIL_PETITION_COOLDOWN_TICKS: int = 48
const SUBJECT_LOYALTY_COOLDOWN_TICKS: int = 48

const MILITARY_DOCTRINES: Dictionary = {
	"levy_host": {
		"name": "Levy Host", "recruitment": "Feudal levy", "command_structure": "Great lords raise retinues under Crown summons",
		"description": "Landed lords bring their retainers and peasant levies when the crown calls.",
		"training_base": 0.30, "equipment_base": 0.32, "command_base": 0.30, "defense_base": 0.42,
		"recruit_cost_mult": 0.96, "morale_bonus": 0.02
	},
	"crown_army": {
		"name": "Crown Army", "recruitment": "Royal volunteers", "command_structure": "Crown officers and household knights",
		"description": "A standing force paid by the crown and led by appointed officers.",
		"training_base": 0.40, "equipment_base": 0.38, "command_base": 0.42, "defense_base": 0.38,
		"recruit_cost_mult": 1.00, "morale_bonus": 0.03
	},
	"citizen_militia": {
		"name": "Citizen Militia", "recruitment": "Citizen militia", "command_structure": "Elected captains and civic guards",
		"description": "Free citizens drill and defend their own city and constitution.",
		"training_base": 0.36, "equipment_base": 0.34, "command_base": 0.34, "defense_base": 0.48,
		"recruit_cost_mult": 0.95, "morale_bonus": 0.05
	},
	"merchant_marines": {
		"name": "Merchant Marines", "recruitment": "Paid companies", "command_structure": "Admiralty boards and contract captains",
		"description": "Chartered houses fund drilled marines and hired specialists for trade and war.",
		"training_base": 0.42, "equipment_base": 0.44, "command_base": 0.38, "defense_base": 0.36,
		"recruit_cost_mult": 1.04, "morale_bonus": 0.02
	},
	"mercenary_companies": {
		"name": "Mercenary Companies", "recruitment": "Mercenary contracts", "command_structure": "Contract captains under a paymaster board",
		"description": "Wealth buys veteran companies with good equipment, but loyalty follows the purse.",
		"training_base": 0.46, "equipment_base": 0.46, "command_base": 0.32, "defense_base": 0.32,
		"recruit_cost_mult": 1.05, "morale_bonus": 0.0
	},
	"sacred_orders": {
		"name": "Sacred Orders", "recruitment": "Temple levies", "command_structure": "Military orders under the high clergy",
		"description": "Devoted fighters answer the faith's call with strong resolve and modest gear.",
		"training_base": 0.34, "equipment_base": 0.30, "command_base": 0.34, "defense_base": 0.46,
		"recruit_cost_mult": 0.95, "morale_bonus": 0.06
	},
	"clan_warband": {
		"name": "Clan Warband", "recruitment": "Clan muster", "command_structure": "War chiefs and kinship bands",
		"description": "Kin groups muster quickly for raids and defense under chosen war chiefs.",
		"training_base": 0.28, "equipment_base": 0.26, "command_base": 0.28, "defense_base": 0.40,
		"recruit_cost_mult": 0.94, "morale_bonus": 0.04
	},
	"imperial_legions": {
		"name": "Imperial Legions", "recruitment": "Professional levy", "command_structure": "Salaried generals and provincial commands",
		"description": "Drilled, equipped and salaried soldiers serve long terms under central command.",
		"training_base": 0.48, "equipment_base": 0.46, "command_base": 0.48, "defense_base": 0.44,
		"recruit_cost_mult": 1.05, "morale_bonus": 0.04
	},
	"praetorian_model": {
		"name": "Praetorian Model", "recruitment": "Conscripted ranks", "command_structure": "Strongman's guard and fearful officers",
		"description": "Conscripts fill the ranks while a well-paid guard watches the ruler and the generals.",
		"training_base": 0.38, "equipment_base": 0.42, "command_base": 0.34, "defense_base": 0.40,
		"recruit_cost_mult": 1.03, "morale_bonus": 0.01
	}
}

const GOVERNMENT_PROFILES: Dictionary = {
	"tribal_confederation": {
		"council_name": "Council of Elders", "council_type": "Clan council", "council_power": 0.58, "public_voice": 0.55,
		"corruption_base": 0.12, "succession_law": "council", "military_doctrine": "clan_warband", "diplomacy_style": "Customary envoys",
		"seats": {"farmers": 0.30, "landowners": 0.22, "artisans": 0.12, "merchants": 0.08, "officials": 0.10, "scholars": 0.08, "laborers": 0.10},
		"institutions": [
			{"id": "elder_council", "name": "Council of Elders", "role": "Settles custom and tribal disputes", "power": 0.75, "integrity": 0.70},
			{"id": "muster_ground", "name": "Muster Ground", "role": "Calls the clans to war", "power": 0.55, "integrity": 0.62},
			{"id": "custom_keepers", "name": "Keepers of Custom", "role": "Recalls law and lineage", "power": 0.40, "integrity": 0.68}
		]
	},
	"monarchy": {
		"council_name": "Royal Court", "council_type": "Privy council", "council_power": 0.34, "public_voice": 0.25,
		"corruption_base": 0.14, "succession_law": "hereditary", "military_doctrine": "crown_army", "diplomacy_style": "Dynastic courts",
		"seats": {"landowners": 0.38, "officials": 0.22, "farmers": 0.16, "merchants": 0.10, "artisans": 0.06, "scholars": 0.04, "laborers": 0.04},
		"institutions": [
			{"id": "crown", "name": "The Crown", "role": "Commands the realm and names ministers", "power": 0.90, "integrity": 0.78},
			{"id": "privy_council", "name": "Privy Council", "role": "Advises the sovereign and drafts decrees", "power": 0.55, "integrity": 0.70},
			{"id": "royal_courts", "name": "Royal Courts", "role": "Judge cases in the king's name", "power": 0.48, "integrity": 0.66}
		]
	},
	"republic": {
		"council_name": "Senate", "council_type": "Elected senate", "council_power": 0.80, "public_voice": 0.72,
		"corruption_base": 0.11, "succession_law": "election", "military_doctrine": "citizen_militia", "diplomacy_style": "Senatorial envoys",
		"seats": {"landowners": 0.24, "merchants": 0.20, "farmers": 0.18, "officials": 0.14, "artisans": 0.12, "scholars": 0.08, "laborers": 0.04},
		"institutions": [
			{"id": "senate", "name": "Senate", "role": "Passes laws and approves treaties", "power": 0.85, "integrity": 0.74},
			{"id": "consuls", "name": "Elected Magistrates", "role": "Execute the laws and command armies", "power": 0.65, "integrity": 0.72},
			{"id": "tribunal", "name": "Civic Tribunal", "role": "Hears appeals against officials", "power": 0.45, "integrity": 0.74}
		]
	},
	"oligarchy": {
		"council_name": "Council of Houses", "council_type": "Patrician council", "council_power": 0.72, "public_voice": 0.18,
		"corruption_base": 0.23, "succession_law": "patrician", "military_doctrine": "mercenary_companies", "diplomacy_style": "House interests",
		"seats": {"landowners": 0.42, "merchants": 0.34, "officials": 0.10, "artisans": 0.05, "scholars": 0.03, "farmers": 0.04, "laborers": 0.02},
		"institutions": [
			{"id": "great_houses", "name": "Assembly of Great Houses", "role": "Chooses the first councillor", "power": 0.88, "integrity": 0.58},
			{"id": "finance_board", "name": "Board of Finances", "role": "Collects taxes and public debts", "power": 0.62, "integrity": 0.55},
			{"id": "harbour_court", "name": "Harbour Court", "role": "Settles commercial disputes", "power": 0.42, "integrity": 0.62}
		]
	},
	"theocracy": {
		"council_name": "Synod", "council_type": "Council of clergy", "council_power": 0.68, "public_voice": 0.45,
		"corruption_base": 0.14, "succession_law": "clergy", "military_doctrine": "sacred_orders", "diplomacy_style": "Missionary courts",
		"seats": {"farmers": 0.26, "officials": 0.24, "landowners": 0.18, "artisans": 0.12, "merchants": 0.08, "scholars": 0.08, "laborers": 0.04},
		"institutions": [
			{"id": "synod", "name": "Synod", "role": "Interprets sacred law and chooses the ruler", "power": 0.84, "integrity": 0.72},
			{"id": "temple_treasury", "name": "Temple Treasury", "role": "Gathers tithes and charity", "power": 0.58, "integrity": 0.66},
			{"id": "inquisition", "name": "Censors of Doctrine", "role": "Guards orthodoxy and public morals", "power": 0.45, "integrity": 0.60}
		]
	},
	"city_state": {
		"council_name": "Assembly of Citizens", "council_type": "City assembly", "council_power": 0.76, "public_voice": 0.78,
		"corruption_base": 0.10, "succession_law": "election", "military_doctrine": "citizen_militia", "diplomacy_style": "Civic envoys",
		"seats": {"merchants": 0.28, "artisans": 0.24, "farmers": 0.16, "landowners": 0.12, "officials": 0.10, "scholars": 0.06, "laborers": 0.04},
		"institutions": [
			{"id": "assembly", "name": "Citizens' Assembly", "role": "Votes on war, taxes and laws", "power": 0.88, "integrity": 0.78},
			{"id": "archons", "name": "Board of Archons", "role": "Runs the city and its ports", "power": 0.62, "integrity": 0.76},
			{"id": "guild_courts", "name": "Guild Courts", "role": "Registers crafts and contracts", "power": 0.38, "integrity": 0.74}
		]
	},
	"feudal_monarchy": {
		"council_name": "Great Council of Lords", "council_type": "Feudal council", "council_power": 0.62, "public_voice": 0.15,
		"corruption_base": 0.18, "succession_law": "hereditary", "military_doctrine": "levy_host", "diplomacy_style": "Oaths and marriages",
		"seats": {"landowners": 0.58, "officials": 0.12, "farmers": 0.14, "merchants": 0.04, "artisans": 0.04, "scholars": 0.03, "laborers": 0.05},
		"institutions": [
			{"id": "crown", "name": "The Crown", "role": "Binds lords by oath of fealty", "power": 0.72, "integrity": 0.72},
			{"id": "great_council", "name": "Great Council of Lords", "role": "Consents to war taxes and succession", "power": 0.76, "integrity": 0.64},
			{"id": "manor_courts", "name": "Manor Courts", "role": "Keep local custom and rents", "power": 0.50, "integrity": 0.58}
		]
	},
	"merchant_republic": {
		"council_name": "Chamber of Commerce", "council_type": "Guild and house council", "council_power": 0.82, "public_voice": 0.42,
		"corruption_base": 0.17, "succession_law": "election", "military_doctrine": "merchant_marines", "diplomacy_style": "Trade legations",
		"seats": {"merchants": 0.48, "artisans": 0.16, "landowners": 0.12, "officials": 0.12, "farmers": 0.06, "scholars": 0.04, "laborers": 0.02},
		"institutions": [
			{"id": "chamber", "name": "Chamber of Commerce", "role": "Elects the doge and sets tariffs", "power": 0.90, "integrity": 0.68},
			{"id": "admiralty", "name": "Admiralty Board", "role": "Fits fleets and hires marines", "power": 0.60, "integrity": 0.66},
			{"id": "ledger_court", "name": "Court of Ledgers", "role": "Enforces contracts and bankruptcies", "power": 0.50, "integrity": 0.72}
		]
	},
	"clan_chiefdom": {
		"council_name": "Assembly of Chiefs", "council_type": "Clan assembly", "council_power": 0.60, "public_voice": 0.32,
		"corruption_base": 0.16, "succession_law": "council", "military_doctrine": "clan_warband", "diplomacy_style": "Kinship envoys",
		"seats": {"landowners": 0.34, "farmers": 0.22, "artisans": 0.14, "officials": 0.10, "merchants": 0.08, "scholars": 0.04, "laborers": 0.08},
		"institutions": [
			{"id": "chief_assembly", "name": "Assembly of Chiefs", "role": "Chooses the high chief", "power": 0.80, "integrity": 0.68},
			{"id": "war_band", "name": "War Band", "role": "Settles feuds and raids", "power": 0.62, "integrity": 0.64},
			{"id": "hearth_custom", "name": "Hearth Custom", "role": "Records kinship and inheritance", "power": 0.38, "integrity": 0.68}
		]
	},
	"centralized_empire": {
		"council_name": "Imperial Chancery", "council_type": "Bureaucratic council", "council_power": 0.50, "public_voice": 0.20,
		"corruption_base": 0.13, "succession_law": "hereditary", "military_doctrine": "imperial_legions", "diplomacy_style": "Imperial court",
		"seats": {"officials": 0.36, "landowners": 0.24, "farmers": 0.16, "merchants": 0.10, "artisans": 0.06, "scholars": 0.05, "laborers": 0.03},
		"institutions": [
			{"id": "throne", "name": "The Throne", "role": "Issues edicts and names governors", "power": 0.88, "integrity": 0.78},
			{"id": "chancery", "name": "Imperial Chancery", "role": "Runs salaried provinces and censuses", "power": 0.72, "integrity": 0.76},
			{"id": "legion_command", "name": "Legion Command", "role": "Directs standing legions and forts", "power": 0.62, "integrity": 0.74}
		]
	},
	"federation": {
		"council_name": "Federal Assembly", "council_type": "Delegates of provinces", "council_power": 0.84, "public_voice": 0.68,
		"corruption_base": 0.10, "succession_law": "election", "military_doctrine": "citizen_militia", "diplomacy_style": "Federal committee",
		"seats": {"farmers": 0.22, "merchants": 0.18, "landowners": 0.16, "officials": 0.16, "artisans": 0.12, "laborers": 0.10, "scholars": 0.06},
		"institutions": [
			{"id": "federal_assembly", "name": "Federal Assembly", "role": "Reconciles provincial laws and defense", "power": 0.86, "integrity": 0.78},
			{"id": "chancellor_office", "name": "Chancellor's Office", "role": "Coordinates common policy", "power": 0.58, "integrity": 0.76},
			{"id": "arbitration_court", "name": "Court of Arbitration", "role": "Settles disputes between provinces", "power": 0.44, "integrity": 0.78}
		]
	},
	"democratic_republic": {
		"council_name": "National Assembly", "council_type": "Elected assembly", "council_power": 0.86, "public_voice": 0.90,
		"corruption_base": 0.09, "succession_law": "election", "military_doctrine": "citizen_militia", "diplomacy_style": "Parliamentary envoys",
		"seats": {"farmers": 0.24, "laborers": 0.22, "artisans": 0.15, "merchants": 0.14, "officials": 0.11, "scholars": 0.08, "landowners": 0.06},
		"institutions": [
			{"id": "assembly", "name": "National Assembly", "role": "Makes law and holds ministers to account", "power": 0.92, "integrity": 0.82},
			{"id": "cabinet", "name": "Responsible Cabinet", "role": "Administers policy under the constitution", "power": 0.64, "integrity": 0.80},
			{"id": "constitutional_court", "name": "Constitutional Court", "role": "Protects civil rights and the charter", "power": 0.52, "integrity": 0.84}
		]
	},
	"dictatorship": {
		"council_name": "Inner Junta", "council_type": "Military junta", "council_power": 0.28, "public_voice": 0.10,
		"corruption_base": 0.27, "succession_law": "strongman", "military_doctrine": "praetorian_model", "diplomacy_style": "Fear and decree",
		"seats": {"officials": 0.32, "landowners": 0.22, "merchants": 0.14, "farmers": 0.14, "artisans": 0.08, "laborers": 0.07, "scholars": 0.03},
		"institutions": [
			{"id": "strongman", "name": "The Strongman", "role": "Rules by decree and controls the army", "power": 0.96, "integrity": 0.52},
			{"id": "junta", "name": "Inner Junta", "role": "Coordinates generals and secret police", "power": 0.74, "integrity": 0.46},
			{"id": "decree_courts", "name": "Decree Courts", "role": "Enforces orders without appeal", "power": 0.48, "integrity": 0.40}
		]
	}
}


static func profile_of(civ: CivilizationState) -> Dictionary:
	if civ == null:
		return GOVERNMENT_PROFILES["monarchy"]
	return GOVERNMENT_PROFILES.get(civ.government, GOVERNMENT_PROFILES["monarchy"])


static func doctrine_of(civ: CivilizationState) -> Dictionary:
	if civ == null:
		return MILITARY_DOCTRINES["crown_army"]
	return MILITARY_DOCTRINES.get(civ.military_doctrine, MILITARY_DOCTRINES[str(profile_of(civ).get("military_doctrine", "crown_army"))])


static func military_doctrine_name(civ: CivilizationState) -> String:
	return str(doctrine_of(civ).get("name", "Army"))


static func initialize_world(world: WorldState) -> void:
	if world == null:
		return
	for civ: CivilizationState in world.civs:
		if civ.alive:
			initialize_civ(world, civ)
	# Cultural familiarity begins with shared heritage and contact.
	for a: CivilizationState in world.civs:
		if not a.alive:
			continue
		for b: CivilizationState in world.civs:
			if b.id == a.id or not b.alive:
				continue
			a.cultural_relations[str(b.id)] = _compute_cultural_relation(world, a, b)


static func ensure_world(world: WorldState) -> void:
	if world == null:
		return
	for civ: CivilizationState in world.civs:
		if civ.alive:
			ensure_civ(world, civ)


static func ensure_civ(world: WorldState, civ: CivilizationState) -> void:
	if civ == null:
		return
	var prof: Dictionary = profile_of(civ)
	if civ.council.is_empty() or not civ.council.has("seats") or str(civ.council.get("name", "")) == "":
		_build_council(civ, prof)
	if civ.institutions.is_empty():
		_build_institutions(civ, prof)
	if civ.succession.is_empty() or not civ.succession.has("law"):
		_init_succession(world, civ, prof)
	if civ.military_doctrine == "" or not MILITARY_DOCTRINES.has(civ.military_doctrine):
		civ.military_doctrine = str(prof.get("military_doctrine", "crown_army"))
	if civ.recruitment_policy == "":
		civ.recruitment_policy = str(doctrine_of(civ).get("recruitment", "Volunteers"))
	if civ.opinion_issues.is_empty():
		update_opinion_issues(world, civ)
	if civ.diplomatic_influence <= 0.0:
		civ.diplomatic_influence = clampf(8.0 + civ.prestige * 0.08 + civ.culture_influence * 0.10, 1.0, 60.0)
	if civ.military_training <= 0.0 and civ.military_equipment <= 0.0:
		_refresh_military_targets(world, civ, true)
	if civ.cultural_relations.is_empty():
		for other: CivilizationState in world.civs:
			if other.alive and other.id != civ.id:
				civ.cultural_relations[str(other.id)] = _compute_cultural_relation(world, civ, other)


static func register_new_civ(world: WorldState, civ: CivilizationState) -> void:
	# A realm created after world generation (God Mode, breakaway) receives the
	# full statecraft layer and a first cultural reading of every neighbour.
	if world == null or civ == null:
		return
	initialize_civ(world, civ)
	for other: CivilizationState in world.civs:
		if other.id == civ.id or not other.alive:
			continue
		var ab: float = _compute_cultural_relation(world, civ, other)
		var ba: float = _compute_cultural_relation(world, other, civ)
		civ.cultural_relations[str(other.id)] = ab
		other.cultural_relations[str(civ.id)] = ba
	_update_public_opinion(world, civ, true)
	_update_council_approval(world, civ, true)
	_refresh_military_targets(world, civ, true)


static func initialize_civ(world: WorldState, civ: CivilizationState) -> void:
	if civ == null:
		return
	var prof: Dictionary = profile_of(civ)
	_build_council(civ, prof)
	_build_institutions(civ, prof)
	civ.corruption = float(prof.get("corruption_base", 0.12))
	civ.public_opinion = clampf(0.40 + civ.avg_satisfaction * 0.35, 0.25, 0.85)
	civ.diplomatic_influence = clampf(8.0 + civ.prestige * 0.08 + civ.culture_influence * 0.10, 1.0, 60.0)
	civ.military_doctrine = str(prof.get("military_doctrine", "crown_army"))
	civ.recruitment_policy = str(doctrine_of(civ).get("recruitment", "Volunteers"))
	civ.war_recovery = 0.0
	civ.reconstruction_months = 0
	civ.reconstruction_total = 0
	_init_succession(world, civ, prof)
	update_opinion_issues(world, civ)
	_update_public_opinion(world, civ, true)
	_update_council_approval(world, civ, true)
	_refresh_corruption(world, civ, true)
	_refresh_military_targets(world, civ, true)
	civ.cultural_relations.clear()


static func _build_council(civ: CivilizationState, prof: Dictionary) -> void:
	var weights: Dictionary = prof.get("seats", {})
	var seats: Dictionary = {}
	var total: float = 0.0
	for cid: Variant in weights:
		var cs: float = float(civ.classes.get(str(cid), 0.0))
		var w: float = maxf(0.01, float(weights[cid])) * (cs if cs > 0.0 else 0.08)
		seats[str(cid)] = w
		total += w
	if total <= 0.0:
		for cid: Variant in weights:
			seats[str(cid)] = float(weights[cid])
			total += float(weights[cid])
	# Keep only classes that exist in the realm's social structure, but let
	# every government weight its own constituencies differently.
	var kept: Dictionary = {}
	var kept_total: float = 0.0
	for cid: Variant in seats:
		var share: float = float(seats[cid]) / maxf(total, 0.0001)
		if share >= 0.005:
			kept[str(cid)] = share
			kept_total += share
	if kept_total <= 0.0:
		kept = seats.duplicate()
		kept_total = total
	for cid: Variant in kept:
		kept[cid] = float(kept[cid]) / maxf(kept_total, 0.0001)
	civ.council = {
		"name": str(prof.get("council_name", "Council")),
		"type": str(prof.get("council_type", "Council")),
		"power": float(prof.get("council_power", 0.5)),
		"public_voice": float(prof.get("public_voice", 0.4)),
		"seats": kept,
		"approval": 0.52,
		"last_session_year": civ.founded_year - 1,
		"petitions": 0,
		"agenda": "The realm is newly founded.",
		"government": civ.government
	}


static func _build_institutions(civ: CivilizationState, prof: Dictionary) -> void:
	civ.institutions = {}
	var defs: Array = prof.get("institutions", [])
	for i: int in range(defs.size()):
		var d: Dictionary = defs[i]
		var integ: float = clampf(float(d.get("integrity", 0.7)) - civ.corruption * 0.45, 0.12, 0.98)
		civ.institutions[str(d.get("id", "office_%d" % i))] = {
			"name": str(d.get("name", "Office")),
			"role": str(d.get("role", "Serves the realm")),
			"power": float(d.get("power", 0.5)),
			"integrity": integ,
			"order": i
		}


static func _init_succession(world: WorldState, civ: CivilizationState, prof: Dictionary) -> void:
	var law: String = str(prof.get("succession_law", "council"))
	var rid: int = civ.ruler.id if civ.ruler != null else -1
	civ.succession = {
		"law": law, "ruler_id": rid, "heir_name": "", "heir_claim": 0.0,
		"disputed": false, "dispute_until": 0, "claimants": [], "rival_name": "",
		"rival_id": -1, "last_dispute_year": -999, "disputes": 0,
		"last_succession_year": civ.founded_year, "claim_strength": 0.7
	}
	_assign_heir(world, civ, law)


static func _assign_heir(world: WorldState, civ: CivilizationState, law: String) -> void:
	civ.succession["law"] = law
	civ.succession["heir_id"] = -1
	if civ.ruler == null:
		civ.succession["heir_name"] = ""
		civ.succession["heir_claim"] = 0.0
		return
	if law in ["election", "strongman"]:
		civ.succession["heir_name"] = ""
		civ.succession["heir_claim"] = 0.0
		return
	var rng: RandomNumberGenerator = world.rng("statecraft")
	var heir_name: String = ""
	var heir_id: int = -1
	if law == "hereditary":
		# Prefer an existing living relative or court notable with a claim.
		for n: NotablePerson in civ.notables:
			if n.alive and n.id != civ.ruler.id and n.role in ["courtier", "general", "magistrate"] and n.dynasty == civ.ruler.dynasty:
				heir_name = n.name
				heir_id = n.id
				break
		if heir_name == "":
			heir_name = NameGen.person_name(civ.culture_id, rng, civ.ruler.dynasty)
	else:
		for n: NotablePerson in civ.notables:
			if n.alive and n.id != civ.ruler.id and n.role in ["general", "magistrate", "merchant", "scholar", "clergy", "courtier"]:
				heir_name = n.name
				heir_id = n.id
				break
		if heir_name == "":
			heir_name = NameGen.person_name(civ.culture_id, rng, "")
	civ.succession["heir_name"] = heir_name
	civ.succession["heir_id"] = heir_id
	if law == "hereditary":
		civ.succession["heir_claim"] = clampf(0.68 + rng.randf() * 0.22 + (civ.legitimacy - 0.5) * 0.2, 0.35, 0.98)
	elif law == "strongman":
		civ.succession["heir_claim"] = 0.5
	else:
		civ.succession["heir_claim"] = clampf(0.42 + rng.randf() * 0.28, 0.25, 0.85)


# ----------------------------- RULERS / REFORM -----------------------------

static func on_ruler_death(world: WorldState, civ: CivilizationState, old_ruler: NotablePerson, new_ruler: NotablePerson, contested: bool, death_event: int = 0) -> void:
	if civ == null or new_ruler == null:
		return
	ensure_civ(world, civ)
	var prof: Dictionary = profile_of(civ)
	var law: String = str(prof.get("succession_law", "council"))
	civ.succession["law"] = law
	civ.succession["ruler_id"] = new_ruler.id
	civ.succession["last_succession_year"] = world.year
	civ.succession["disputed"] = false
	civ.succession["claimants"] = []
	civ.succession["rival_name"] = ""
	civ.succession["rival_id"] = -1
	var rng: RandomNumberGenerator = world.rng("statecraft")
	if contested:
		var rival: NotablePerson = null
		for n: NotablePerson in civ.notables:
			if n.alive and n.id != new_ruler.id and n.role in ["general", "magistrate", "merchant", "landowner", "clergy", "scholar", "courtier"]:
				rival = n
				break
		var rival_name: String = rival.name if rival != null else NameGen.person_name(civ.culture_id, rng, "")
		civ.succession["disputed"] = true
		civ.succession["dispute_until"] = world.year + 3
		civ.succession["claimants"] = [new_ruler.name, rival_name]
		civ.succession["rival_name"] = rival_name
		civ.succession["rival_id"] = rival.id if rival != null else -1
		civ.succession["last_dispute_year"] = world.year
		civ.succession["disputes"] = int(civ.succession.get("disputes", 0)) + 1
		civ.succession["claim_strength"] = 0.48
		civ.legitimacy = clampf(civ.legitimacy - 0.025, 0.0, 1.0)
		civ.stability = clampf(civ.stability - 0.02, 0.0, 1.0)
		civ.public_opinion = clampf(civ.public_opinion - 0.035, 0.0, 1.0)
		civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) - 0.06, 0.0, 1.0)
		var causes: Array[String] = []
		var cause_ids: Array[int] = []
		if old_ruler != null:
			causes.append("The death of %s left rival claimants to the %s." % [old_ruler.name, civ.ruler_title().to_lower()])
		else:
			causes.append("The old ruler died and rival claimants disputed the succession.")
		causes.append("%s is challenged by %s, who commands backing among officials and notables." % [new_ruler.name, rival_name])
		if death_event > 0:
			cause_ids.append(death_event)
		world.record_event("politics", "Succession dispute shakes %s" % civ.name,
			"Two claimants now press for the title of %s. %s holds the capital, while %s gathers supporters. Councillors and officers wait to see who prevails." % [civ.ruler_title(), new_ruler.name, rival_name],
			3, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
				"causes": causes, "cause_ids": cause_ids,
				"immediate": "Legitimacy and stability weaken until the dispute is settled.", "icon": "crown"})
		civ.ruler.add_history("Year %d — Took power amid a disputed succession against %s." % [world.year, rival_name])
	else:
		civ.succession["claim_strength"] = 0.78
		_assign_heir(world, civ, law)
		if new_ruler != old_ruler:
			new_ruler.add_history("Year %d — Succeeded as %s with the council's backing." % [world.year, civ.ruler_title()])
	Effects.refresh(civ)


static func on_ruler_changed(world: WorldState, civ: CivilizationState, new_ruler: NotablePerson, method: String = "election") -> void:
	if civ == null or new_ruler == null:
		return
	ensure_civ(world, civ)
	var prof: Dictionary = profile_of(civ)
	var law: String = str(prof.get("succession_law", "council"))
	civ.succession["law"] = law
	civ.succession["ruler_id"] = new_ruler.id
	civ.succession["last_succession_year"] = world.year
	civ.succession["disputed"] = false
	civ.succession["claimants"] = []
	civ.succession["rival_name"] = ""
	civ.succession["rival_id"] = -1
	civ.succession["claim_strength"] = 0.72
	_assign_heir(world, civ, law)
	if method == "election":
		civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) + 0.04, 0.0, 1.0)
	elif method == "coup":
		civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) - 0.10, 0.0, 1.0)
		civ.public_opinion = clampf(civ.public_opinion - 0.03, 0.0, 1.0)


static func on_government_changed(world: WorldState, civ: CivilizationState, old_government: String, announce: bool = true) -> void:
	if civ == null or not civ.alive:
		return
	if not civ.council.is_empty() and str(civ.council.get("government", "")) == civ.government and old_government != civ.government:
		return
	var prof: Dictionary = profile_of(civ)
	_build_council(civ, prof)
	_build_institutions(civ, prof)
	civ.military_doctrine = str(prof.get("military_doctrine", "crown_army"))
	civ.recruitment_policy = str(doctrine_of(civ).get("recruitment", "Volunteers"))
	var law: String = str(prof.get("succession_law", "council"))
	civ.succession["law"] = law
	civ.succession["ruler_id"] = civ.ruler.id if civ.ruler != null else -1
	civ.succession["disputed"] = false
	civ.succession["claimants"] = []
	_assign_heir(world, civ, law)
	civ.council["approval"] = clampf(0.48 + civ.public_opinion * 0.12, 0.25, 0.8)
	civ.public_opinion = clampf(civ.public_opinion + 0.02, 0.0, 1.0)
	civ.corruption = clampf(lerpf(civ.corruption, float(prof.get("corruption_base", 0.12)), 0.35), 0.02, 0.8)
	_refresh_military_targets(world, civ, false)
	if announce:
		var old_name: String = GameData.government_name(old_government) if old_government != "" else "old order"
		var new_name: String = GameData.government_name(civ.government)
		var causes: Array[String] = [
			"The constitution changed from %s to %s." % [old_name, new_name],
			"Public opinion stood at %d%% and legitimacy at %d%%." % [int(round(civ.public_opinion * 100.0)), int(round(civ.legitimacy * 100.0))],
			"The new %s is drawn from the realm's leading classes." % str(prof.get("council_name", "council"))
		]
		world.record_event("politics", "New government takes shape in %s" % civ.name,
			"%s now governs as a %s. The %s takes office, and a new %s guides the army. Old offices are dissolved or remade." % [civ.ruler.name if civ.ruler != null else "The new ruler", new_name, str(prof.get("council_name", "council")), str(doctrine_of(civ).get("name", "army"))],
			2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
				"causes": causes, "immediate": "A new council and institutions take power; military doctrine shifts to %s." % str(doctrine_of(civ).get("name", "army")), "icon": "crown"})
	Effects.refresh(civ)


static func _sync_ruler(world: WorldState, civ: CivilizationState) -> void:
	if civ.ruler == null:
		return
	if civ.succession.is_empty():
		ensure_civ(world, civ)
		return
	var rid: int = int(civ.succession.get("ruler_id", -1))
	if rid >= 0 and rid != civ.ruler.id:
		on_ruler_changed(world, civ, civ.ruler, "election")
	# Catch any government edit that bypassed a direct hook.
	if not civ.council.is_empty() and str(civ.council.get("government", "")) != civ.government:
		on_government_changed(world, civ, str(civ.council.get("government", "")), true)


static func resolve_succession(world: WorldState, civ: CivilizationState) -> Dictionary:
	if civ == null or civ.succession.is_empty():
		return {"ok": false, "outcome": ""}
	if not bool(civ.succession.get("disputed", false)):
		return {"ok": false, "outcome": ""}
	if world.year < int(civ.succession.get("dispute_until", 0)):
		return {"ok": false, "outcome": "pending"}
	var rival_id: int = int(civ.succession.get("rival_id", -1))
	var rival_name: String = str(civ.succession.get("rival_name", "the rival claimant"))
	var rival: NotablePerson = null
	for n: NotablePerson in civ.notables:
		if n.alive and (n.id == rival_id or n.name == rival_name) and n.id != (civ.ruler.id if civ.ruler != null else -2):
			rival = n
			break
	var incumbent_wins: bool = civ.legitimacy >= 0.40 and (civ.military >= 8.0 or rival == null)
	civ.succession["disputed"] = false
	civ.succession["claimants"] = []
	civ.succession["rival_name"] = ""
	civ.succession["rival_id"] = -1
	var prof: Dictionary = profile_of(civ)
	var law: String = str(prof.get("succession_law", "council"))
	var title: String = civ.ruler_title()
	var event_title: String = ""
	var text: String = ""
	var immediate: String = ""
	if not incumbent_wins and rival != null:
		var old_ruler: NotablePerson = civ.ruler
		if old_ruler != null:
			if old_ruler.alive:
				old_ruler.role = "magistrate"
				old_ruler.background = "Former " + title
			else:
				# Never revive a ruler who died while the dispute was open.
				old_ruler.role = "late ruler"
		rival.role = "ruler"
		civ.ruler = rival
		civ.succession["ruler_id"] = rival.id
		civ.legitimacy = clampf(civ.legitimacy - 0.04, 0.0, 1.0)
		civ.stability = clampf(civ.stability - 0.03, 0.0, 1.0)
		civ.succession["claim_strength"] = 0.70
		event_title = "%s takes power in %s after succession dispute" % [rival.name, civ.name]
		text = "%s gathers enough support in the %s and among officers to force out %s. The dispute ends with a new ruler and a wary court." % [rival.name, str(civ.council.get("name", "council")), old_ruler.name if old_ruler != null else "the incumbent"]
		immediate = "The rival claimant wins; the former ruler steps aside."
		if rival != old_ruler:
			rival.add_history("Year %d — Won a disputed succession against %s." % [world.year, old_ruler.name if old_ruler != null else "the incumbent"])
			civ.succession["last_succession_year"] = world.year
	else:
		civ.legitimacy = clampf(civ.legitimacy + 0.04, 0.0, 1.0)
		civ.stability = clampf(civ.stability + 0.025, 0.0, 1.0)
		civ.succession["claim_strength"] = 0.82
		event_title = "%s secures the succession in %s" % [civ.ruler.name if civ.ruler != null else "The ruler", civ.name]
		text = "The rival claim of %s fades as councillors, officers and officials close ranks behind the government. The realm settles into a single line of authority." % rival_name
		immediate = "The succession dispute ends with the incumbent confirmed."
	_assign_heir(world, civ, law)
	var eid: int = world.record_event("politics", event_title, text, 2, {
		"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
		"causes": ["Three years of disputed succession divided the council and officer corps.",
			"Legitimacy stood at %d%% when the deciding council met." % int(round(civ.legitimacy * 100.0))],
		"immediate": immediate, "icon": "crown"
	})
	Effects.refresh(civ)
	return {"ok": true, "outcome": "rival_wins" if not incumbent_wins else "incumbent_wins", "event_id": eid}


# ---------------------- OPINION / COUNCIL / CORRUPTION ----------------------

static func _at_war_count(world: WorldState, cid: int) -> int:
	var n: int = 0
	for w: WarState in world.wars:
		if w.active and (w.attacker == cid or w.defender == cid):
			n += 1
	return n


static func update_opinion_issues(world: WorldState, civ: CivilizationState) -> Dictionary:
	if civ == null:
		return {}
	var war_n: int = _at_war_count(world, civ.id)
	var r: NotablePerson = civ.ruler
	var ruler_score: float = 0.50
	if r != null:
		ruler_score += (r.skill("charm") - 0.5) * 0.55 + (r.skill("statecraft") - 0.5) * 0.30
		if r.traits.has("just"):
			ruler_score += 0.10
		if r.traits.has("charismatic"):
			ruler_score += 0.10
		if r.traits.has("cruel"):
			ruler_score -= 0.14
		if r.traits.has("greedy"):
			ruler_score -= 0.09
		if r.traits.has("ailing"):
			ruler_score -= 0.05
	if bool(civ.succession.get("disputed", false)):
		ruler_score -= 0.08
	ruler_score -= civ.corruption * 0.25
	var issues: Dictionary = {
		"taxes": clampf(1.0 - (civ.tax_rate - 0.10) * 2.3, 0.05, 1.0),
		"war": clampf(1.0 - civ.war_exhaustion * 0.55 - float(war_n) * 0.16 - civ.war_recovery * 0.25, 0.05, 1.0) if war_n > 0 else clampf(0.76 - civ.war_exhaustion * 0.35, 0.2, 1.0),
		"ruler": clampf(ruler_score, 0.05, 0.96),
		"order": clampf(0.42 + civ.stability * 0.48 - civ.unrest * 0.35, 0.05, 1.0),
		"faith": clampf(0.62 + civ.religious_tolerance * 0.18 - civ.religious_tension * 0.55 + (0.06 if civ.state_religion_id >= 0 and civ.state_religion_id == civ.religion_id else 0.0), 0.05, 1.0),
		"corruption": clampf(1.0 - civ.corruption * 1.55, 0.03, 1.0),
		"economy": clampf(0.28 + civ.avg_satisfaction * 0.55 + civ.food_security * 0.22 - civ.poverty_rate * 0.35, 0.05, 1.0),
		"reform": clampf(0.55 - civ.corruption * 0.35 + (0.10 if world.year - civ.last_constitutional_year <= 3 else 0.0), 0.05, 0.95)
	}
	if bool(civ.succession.get("disputed", false)):
		issues["order"] = clampf(float(issues["order"]) - 0.10, 0.05, 1.0)
		issues["ruler"] = clampf(float(issues["ruler"]) - 0.08, 0.05, 0.96)
	if civ.war_recovery > 0.05:
		issues["economy"] = clampf(float(issues["economy"]) - civ.war_recovery * 0.18, 0.05, 1.0)
	# Erosion, dirty water and lost plant cover press on daily life and public opinion.
	var env_hardship: float = maxf(0.0, PlanetSim.civ_environmental_hardship(world, civ) - 0.30)
	if env_hardship > 0.01:
		issues["economy"] = clampf(float(issues["economy"]) - env_hardship * 0.12, 0.05, 1.0)
		issues["order"] = clampf(float(issues["order"]) - env_hardship * 0.04, 0.05, 1.0)
	civ.opinion_issues = issues.duplicate(true)
	return issues


static func _update_public_opinion(world: WorldState, civ: CivilizationState, snap: bool = false) -> void:
	var issues: Dictionary = update_opinion_issues(world, civ)
	civ.opinion_issues = issues
	var weights: Dictionary = {"taxes": 0.16, "war": 0.14, "ruler": 0.12, "order": 0.15, "faith": 0.07, "corruption": 0.12, "economy": 0.20, "reform": 0.04}
	var total: float = 0.0
	var acc: float = 0.0
	for k: String in weights:
		var w: float = float(weights[k])
		acc += float(issues.get(k, 0.5)) * w
		total += w
	var target: float = clampf(acc / maxf(total, 0.001), 0.05, 0.95)
	# War weariness and recovery press directly on the public mood.
	if _at_war_count(world, civ.id) > 0:
		target -= civ.war_exhaustion * 0.08
	target -= civ.war_recovery * 0.06
	target = clampf(target, 0.03, 0.97)
	if snap:
		civ.public_opinion = target
	else:
		civ.public_opinion = clampf(civ.public_opinion + (target - civ.public_opinion) * 0.22, 0.0, 1.0)


static func _council_class_score(world: WorldState, civ: CivilizationState, cid: String) -> float:
	var sat: float = float(civ.class_satisfaction.get(cid, civ.avg_satisfaction))
	# Classes that are not tracked directly (such as clergy in a theocracy)
	# lean on legitimacy, faith and piety instead.
	if not civ.class_satisfaction.has(cid):
		sat = lerpf(sat, clampf(0.35 + civ.legitimacy * 0.45, 0.0, 1.0), 0.5)
	if civ.factions.has(cid):
		sat = sat * 0.65 + float(civ.factions[cid].get("loyalty", 0.5)) * 0.35
	return clampf(sat, 0.0, 1.0)


static func _update_council_approval(world: WorldState, civ: CivilizationState, snap: bool = false) -> void:
	if civ.council.is_empty():
		return
	var seats: Dictionary = civ.council.get("seats", {})
	var weighted: float = 0.0
	var total: float = 0.0
	var worst_cid: String = ""
	var worst_score: float = 2.0
	for cid: Variant in seats:
		var w: float = float(seats[cid])
		var score: float = _council_class_score(world, civ, str(cid))
		weighted += score * w
		total += w
		if w >= 0.08 and score < worst_score:
			worst_score = score
			worst_cid = str(cid)
	if total <= 0.0:
		weighted = civ.avg_satisfaction
		total = 1.0
	var base: float = weighted / total
	var avg_integrity: float = 0.0
	var ic: int = 0
	for ikey: Variant in civ.institutions:
		avg_integrity += float((civ.institutions[ikey] as Dictionary).get("integrity", 0.6))
		ic += 1
	avg_integrity = avg_integrity / maxf(1.0, float(ic))
	var ruler_state: float = (civ.ruler.skill("statecraft") - 0.5) * 0.12 if civ.ruler != null else 0.0
	var target: float = base + (civ.public_opinion - 0.5) * 0.20 + (avg_integrity - 0.58) * 0.14 + ruler_state - civ.corruption * 0.16 - civ.war_exhaustion * 0.08 - civ.war_recovery * 0.06
	if civ.ruler != null and civ.ruler.traits.has("charismatic"):
		target += 0.05
	if bool(civ.succession.get("disputed", false)):
		target -= 0.08
	target = clampf(target, 0.02, 0.98)
	if snap:
		civ.council["approval"] = target
	else:
		civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) + (target - float(civ.council.get("approval", 0.5))) * 0.20, 0.0, 1.0)
	if worst_cid != "":
		var voice: float = float(civ.council.get("public_voice", 0.4))
		if worst_score < 0.42:
			civ.council["agenda"] = "%s demand a hearing on their grievances." % GameData.class_display(worst_cid)
		elif float(civ.council.get("approval", 0.5)) < 0.40:
			civ.council["agenda"] = "%s press the ruler for a change of course." % str(civ.council.get("name", "Councillors"))
		elif civ.public_opinion > 0.58 or voice > 0.6:
			civ.council["agenda"] = "The chamber debates taxes, defense and the next reform."
		else:
			civ.council["agenda"] = "The council attends to routine business."


static func _corruption_target(world: WorldState, civ: CivilizationState) -> float:
	var prof: Dictionary = profile_of(civ)
	var target: float = float(prof.get("corruption_base", 0.12))
	var over: float = 0.0
	if world != null and civ.id >= 0:
		over = PoliticsSim.overstretch(world, civ)
	target += clampf(over, 0.0, 1.2) * 0.28
	target += maxf(0.0, civ.tax_rate - 0.18) * 0.55
	var off_sat: float = float(civ.class_satisfaction.get("officials", 0.5))
	target += maxf(0.0, 0.48 - off_sat) * 0.30
	target += civ.war_exhaustion * 0.10
	if civ.ruler != null:
		target -= (civ.ruler.skill("statecraft") - 0.5) * 0.14
		if civ.ruler.traits.has("just"):
			target -= 0.05
		if civ.ruler.traits.has("greedy") or civ.ruler.traits.has("cruel"):
			target += 0.07
	if civ.has_tech("record_keeping"):
		target -= 0.03
	if civ.has_tech("codified_law"):
		target -= 0.04
	if civ.has_tech("bureaucracy"):
		target -= 0.06
	if civ.has_tech("printing_press"):
		target -= 0.02
	if civ.has_law("guild_charters"):
		target -= 0.01
	if float(civ.council.get("public_voice", 0.4)) > 0.7 and civ.public_opinion > 0.5:
		target -= 0.02
	if bool(civ.succession.get("disputed", false)):
		target += 0.05
	return clampf(target, 0.02, 0.78)


static func _refresh_corruption(world: WorldState, civ: CivilizationState, snap: bool = false) -> void:
	var target: float = _corruption_target(world, civ)
	if snap:
		civ.corruption = target
	else:
		civ.corruption = clampf(civ.corruption + (target - civ.corruption) * 0.14, 0.0, 0.85)
	# Institutions decay with corruption and recover with a watchful public.
	for ikey: Variant in civ.institutions:
		var inst: Dictionary = civ.institutions[ikey]
		var prof: Dictionary = profile_of(civ)
		var base_integrity: float = 0.66
		for d: Variant in prof.get("institutions", []):
			if str((d as Dictionary).get("id", "")) == str(ikey):
				base_integrity = float((d as Dictionary).get("integrity", 0.66))
				break
		var target_integrity: float = clampf(base_integrity - civ.corruption * 0.50 + (civ.public_opinion - 0.5) * 0.10 + (float(civ.council.get("approval", 0.5)) - 0.5) * 0.08, 0.10, 0.98)
		inst["integrity"] = clampf(float(inst.get("integrity", target_integrity)) + (target_integrity - float(inst.get("integrity", target_integrity))) * 0.25, 0.05, 1.0)


static func _check_council_petition(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> int:
	if civ.council.is_empty():
		return 0
	var approval: float = float(civ.council.get("approval", 0.5))
	if approval >= 0.37:
		return 0
	if float(civ.law_cooldowns.get("council_petition", 0.0)) > float(world.tick_count):
		return 0
	var voice: float = float(civ.council.get("public_voice", 0.4))
	if rng.randf() > 0.35 + (0.37 - approval) * 1.8 + voice * 0.15:
		return 0
	civ.law_cooldowns["council_petition"] = float(world.tick_count + COUNCIL_PETITION_COOLDOWN_TICKS)
	var demand: String = "relief from taxes"
	var issue_key: String = "taxes"
	var low: float = 2.0
	for k: String in ["taxes", "war", "corruption", "economy", "order"]:
		var val: float = float(civ.opinion_issues.get(k, 0.5))
		if val < low:
			low = val
			issue_key = k
	match issue_key:
		"taxes": demand = "lower taxes and lighter dues"
		"war": demand = "peace or a clear end to the war"
		"corruption": demand = "honest officers and an end to graft"
		"economy": demand = "grain relief and steady work"
		"order": demand = "stronger protection and firmer justice"
	var title: String = "%s petitions %s" % [str(civ.council.get("name", "Council")), civ.name]
	var causes: Array[String] = [
		"Council approval stands at only %d%%." % int(round(approval * 100.0)),
		"Public opinion stands at %d%%." % int(round(civ.public_opinion * 100.0)),
		"Members demand %s." % demand
	]
	if float(civ.corruption) > 0.25:
		causes.append("Corruption is estimated at %d%%." % int(round(civ.corruption * 100.0)))
	civ.council["petitions"] = int(civ.council.get("petitions", 0)) + 1
	civ.legitimacy = clampf(civ.legitimacy - 0.015, 0.0, 1.0)
	civ.stability = clampf(civ.stability - 0.012, 0.0, 1.0)
	var eid: int = world.record_event("politics", title, "Gathered in the %s, councillors present a formal petition. They warn that the realm's course is losing their confidence and call for %s." % [str(civ.council.get("name", "council")), demand], 2, {
		"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
		"causes": causes, "immediate": "Legitimacy and stability slip slightly as the council records its protest.", "icon": "scroll"
	})
	if civ.ruler != null:
		civ.ruler.add_history("Year %d — The %s petitioned for %s." % [world.year, str(civ.council.get("name", "council")), demand])
	return eid


static func _check_corruption_scandal(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> int:
	if civ.corruption < 0.42:
		return 0
	if float(civ.law_cooldowns.get("corruption_scandal", 0.0)) > float(world.tick_count):
		return 0
	if rng.randf() > 0.20 + civ.corruption * 0.35:
		return 0
	civ.law_cooldowns["corruption_scandal"] = float(world.tick_count + CORRUPTION_SCANDAL_COOLDOWN_TICKS)
	var weak_inst: String = "the treasury"
	var weakest: float = 2.0
	for ikey: Variant in civ.institutions:
		var inst: Dictionary = civ.institutions[ikey]
		var integ: float = float(inst.get("integrity", 0.5))
		if integ < weakest:
			weakest = integ
			weak_inst = str(inst.get("name", "an office"))
	var causes: Array[String] = [
		"Corruption has reached %d%% of official business." % int(round(civ.corruption * 100.0)),
		"Watchdogs judge %s only %d%% honest." % [weak_inst, int(round(maxf(0.0, weakest) * 100.0))],
		"Tax farming and court favouritism feed public anger."
	]
	civ.legitimacy = clampf(civ.legitimacy - 0.035, 0.0, 1.0)
	civ.stability = clampf(civ.stability - 0.02, 0.0, 1.0)
	civ.public_opinion = clampf(civ.public_opinion - 0.045, 0.0, 1.0)
	if not civ.council.is_empty():
		civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) - 0.07, 0.0, 1.0)
	var eid: int = world.record_event("politics", "Corruption scandal grips %s" % civ.name,
		"Letters and ledgers expose graft reaching into %s. Clerks sold offices, tax collectors kept a share of the levies, and well-connected houses escaped dues. Crowds demand answers." % weak_inst,
		2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": causes, "immediate": "Legitimacy, public opinion and council approval fall.", "icon": "scroll"})
	if civ.ruler != null:
		civ.ruler.add_history("Year %d — A corruption scandal shook the court." % world.year)
	return eid


# ---------------------------- MILITARY SYSTEM ------------------------------

static func _building_levels(world: WorldState, civ: CivilizationState, ids: Array) -> int:
	var total: int = 0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s == null or s.civ_id != civ.id:
			continue
		for bid: String in ids:
			total += int(s.buildings.get(bid, 0))
	return total


static func _refresh_military_targets(world: WorldState, civ: CivilizationState, snap: bool = false) -> void:
	var doc: Dictionary = doctrine_of(civ)
	var barracks: int = _building_levels(world, civ, ["barracks"])
	var walls: int = _building_levels(world, civ, ["walls", "stone_walls", "fortifications", "castle", "watchtower"])
	var schools: int = _building_levels(world, civ, ["school", "library"])
	var smiths: int = _building_levels(world, civ, ["smithy", "forge", "iron_smelter", "copper_smelter"])
	var law_edu: float = 0.0
	if civ.has_tech("codified_law"):
		law_edu += 0.05
	if civ.has_tech("bureaucracy"):
		law_edu += 0.04
	var metal: float = 0.0
	for tid: String in ["bronze_working", "iron_working", "blast_furnace", "steelmaking", "mechanics", "steam_power"]:
		if civ.has_tech(tid):
			metal += 0.035
	var conscription: float = 0.06 if civ.has_law("military_conscription") else 0.0
	var ruler_martial: float = (civ.ruler.skill("martial") - 0.5) if civ.ruler != null else 0.0
	var ruler_state: float = (civ.ruler.skill("statecraft") - 0.5) if civ.ruler != null else 0.0
	var approval: float = float(civ.council.get("approval", 0.5))
	var t_train: float = float(doc.get("training_base", 0.35)) + conscription + minf(0.10, float(schools) * 0.012) + minf(0.20, float(barracks) * 0.045) + law_edu + ruler_martial * 0.12 + approval * 0.06 - civ.corruption * 0.09
	var t_equip: float = float(doc.get("equipment_base", 0.35)) + minf(0.22, metal) + clampf(civ.military_supply, 0.0, 1.3) * 0.14 + minf(0.15, float(smiths) * 0.025) + minf(0.08, float(barracks) * 0.015) + clampf(civ.treasury / 700.0, 0.0, 0.07) - civ.corruption * 0.12 - civ.war_exhaustion * 0.06 - civ.war_recovery * 0.05
	var t_cmd: float = float(doc.get("command_base", 0.35)) + law_edu + ruler_state * 0.16 + ruler_martial * 0.08 + approval * 0.08 + _avg_integrity(civ) * 0.06 - civ.corruption * 0.12 - civ.war_exhaustion * 0.05
	var masonry: float = 0.04 if civ.has_tech("masonry") else 0.0
	if civ.has_tech("architecture"):
		masonry += 0.04
	if civ.has_tech("iron_working"):
		masonry += 0.02
	var t_def: float = float(doc.get("defense_base", 0.38)) + minf(0.20, float(walls) * 0.035) + masonry + civ.public_opinion * 0.08 + approval * 0.04 - civ.corruption * 0.06 - civ.war_exhaustion * 0.03
	t_train = clampf(t_train, 0.08, 0.95)
	t_equip = clampf(t_equip, 0.08, 0.95)
	t_cmd = clampf(t_cmd, 0.08, 0.95)
	t_def = clampf(t_def, 0.08, 0.95)
	if snap:
		civ.military_training = t_train
		civ.military_equipment = t_equip
		civ.military_command = t_cmd
		civ.military_defense = t_def
	else:
		civ.military_training = clampf(civ.military_training + (t_train - civ.military_training) * 0.22, 0.05, 0.95)
		civ.military_equipment = clampf(civ.military_equipment + (t_equip - civ.military_equipment) * 0.20, 0.05, 0.95)
		civ.military_command = clampf(civ.military_command + (t_cmd - civ.military_command) * 0.22, 0.05, 0.95)
		civ.military_defense = clampf(civ.military_defense + (t_def - civ.military_defense) * 0.22, 0.05, 0.95)


static func _avg_integrity(civ: CivilizationState) -> float:
	var total: float = 0.0
	var n: int = 0
	for ikey: Variant in civ.institutions:
		total += float((civ.institutions[ikey] as Dictionary).get("integrity", 0.6))
		n += 1
	return total / maxf(1.0, float(n))


static func army_quality(civ: CivilizationState) -> float:
	if civ == null:
		return 1.0
	var q: float = 1.0 + (civ.military_training - 0.35) * 0.05 + (civ.military_equipment - 0.35) * 0.06 + (civ.military_command - 0.35) * 0.05
	q -= civ.corruption * 0.02
	q += civ.war_recovery * -0.015
	if civ.ruler != null and civ.ruler.traits.has("martial"):
		q += 0.008
	return clampf(q, 0.94, 1.06)


static func garrison_bonus(world: WorldState, r: RegionState) -> float:
	if r == null or r.settlement_id < 0:
		return 0.0
	var s: SettlementState = world.settlement(r.settlement_id)
	if s == null or s.civ_id < 0:
		return 0.0
	var civ: CivilizationState = world.civ(s.civ_id)
	if civ == null or not civ.alive:
		return 0.0
	return clampf(civ.military_defense * 0.035, 0.0, 0.05)


static func recruit_cost_mult(civ: CivilizationState) -> float:
	if civ == null:
		return 1.0
	return float(doctrine_of(civ).get("recruit_cost_mult", 1.0))


static func on_recruit(world: WorldState, civ: CivilizationState, army: ArmyState, recruited: float) -> void:
	# Recruitment quality and doctrine leave a small mark on the new ranks:
	# a well-drilled realm fields steadier soldiers, while a corrupt one wastes
	# part of the muster.
	if army == null or recruited <= 0.0:
		return
	var morale_shift: float = (civ.military_training - 0.35) * 0.02 + float(doctrine_of(civ).get("morale_bonus", 0.0)) * 0.15 - civ.corruption * 0.01
	army.morale = clampf(army.morale + morale_shift, 0.15, 1.0)


static func on_war_declared(world: WorldState, attacker: CivilizationState, defender: CivilizationState) -> void:
	# War resolves disputes into open conflict and hardens rivalries.
	for c: CivilizationState in [attacker, defender]:
		if c == null or not c.alive:
			continue
		ensure_civ(world, c)
		var other: CivilizationState = defender if c.id == attacker.id else attacker
		if other == null:
			continue
		if not c.rivalries.has(str(other.id)):
			c.rivalries[str(other.id)] = {"level": 2, "since": world.year, "cause": "Open war with %s" % other.name}
		else:
			var rv: Dictionary = c.rivalries[str(other.id)]
			rv["level"] = clampi(int(rv.get("level", 1)) + 1, 1, 3)
		if c.opinion_issues.has("war"):
			c.opinion_issues["war"] = clampf(float(c.opinion_issues["war"]) - 0.10, 0.05, 1.0)


static func on_peace_made(world: WorldState, war: WarState, peace_event: int = 0, by_player: bool = false) -> void:
	if war == null or war.is_civil_war:
		return
	var attacker: CivilizationState = world.civ(war.attacker)
	var defender: CivilizationState = world.civ(war.defender)
	if attacker == null or defender == null:
		return
	var years: int = maxi(1, world.year - war.start_year)
	var casualties: int = war.casualties_att + war.casualties_def
	for c: CivilizationState in [attacker, defender]:
		if c == null or not c.alive:
			continue
		ensure_civ(world, c)
		var enemy: CivilizationState = defender if c.id == attacker.id else attacker
		var months: int = clampi(8 + years * 3 + int(float(casualties) / 500.0), 8, 48)
		var rec: float = clampf(0.15 + float(years) * 0.04 + float(casualties) / 2000.0 + c.war_exhaustion * 0.18, 0.12, 0.65)
		c.reconstruction_months = maxi(c.reconstruction_months, months)
		c.reconstruction_total = maxi(c.reconstruction_total, months)
		c.war_recovery = clampf(maxf(c.war_recovery, rec), 0.0, 1.0)
		c.public_opinion = clampf(c.public_opinion + 0.035, 0.0, 1.0)
		if not c.council.is_empty():
			c.council["approval"] = clampf(float(c.council.get("approval", 0.5)) + 0.035, 0.0, 1.0)
		# A hard peace settles the border dispute or leaves a cold rivalry.
		if enemy != null:
			if c.territorial_disputes.has(str(enemy.id)):
				var disp: Dictionary = c.territorial_disputes[str(enemy.id)]
				if not bool(disp.get("resolved", false)):
					disp["resolved"] = true
					disp["resolved_year"] = world.year
					disp["outcome"] = "Settled by the peace treaty."
		var causes: Array[String] = [
			"The peace treaty ended fighting that lasted %d years." % years,
			"About %d soldiers and civilians died in the war." % casualties,
			"War exhaustion stands at %d%%." % int(round(c.war_exhaustion * 100.0))
		]
		var cause_ids: Array[int] = []
		if peace_event > 0:
			cause_ids.append(peace_event)
		world.record_event("politics", "Reconstruction begins in %s" % c.name,
			"Fields, workshops and frontier villages in %s begin to recover from the war. For the next %d years the realm will rebuild roads, walls and stores while veterans return home." % [c.name, int(ceil(float(months) / 12.0))],
			1, {"civ_ids": [c.id], "settlement_id": c.capital_id, "location": c.name,
				"causes": causes, "cause_ids": cause_ids,
				"immediate": "Post-war recovery begins; taxes and stability feel the strain until rebuilding is done.", "icon": "hammer"})
		Effects.refresh(c)
	# The peace agreement is a treaty in its own right: record the formal pact
	# alongside the end of hostilities so diplomacy and history both carry it.
	if peace_event > 0:
		var truce_until: float = float(attacker.truces.get(str(defender.id), 0.0))
		var truce_years: int = maxi(1, int(round(truce_until - float(world.year))))
		world.record_event("diplomacy", "Peace pact signed between %s and %s" % [attacker.name, defender.name],
			"Envoys of %s and %s have signed a formal peace pact ending %d years of war. The sworn truce runs for %d years, until year %d, while both courts rebuild." % [attacker.name, defender.name, years, truce_years, int(round(truce_until))],
			3, {"civ_ids": [attacker.id, defender.id], "settlement_id": defender.capital_id,
				"causes": ["The war ended after %d years and about %d dead." % [years, casualties],
					"The sworn truce binds both realms for %d years." % truce_years],
				"cause_ids": [peace_event],
				"immediate": "The treaty is signed; the truce is recorded and post-war recovery begins in both realms.",
				"location": "%s & %s" % [attacker.name, defender.name], "icon": "handshake"})


static func monthly_step(world: WorldState) -> void:
	if world == null:
		return
	for civ: CivilizationState in world.alive_civs():
		if civ.reconstruction_months > 0:
			civ.reconstruction_months -= 1
			civ.war_recovery = maxf(0.0, civ.war_recovery - 0.006)
			if civ.reconstruction_months <= 0:
				civ.reconstruction_months = 0
				civ.war_recovery = 0.0
				civ.prestige += 1.5
				civ.public_opinion = clampf(civ.public_opinion + 0.03, 0.0, 1.0)
				if not civ.council.is_empty():
					civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) + 0.03, 0.0, 1.0)
				world.record_event("politics", "Reconstruction completes in %s" % civ.name,
					"Roads, walls and workshops damaged in the last war are restored. Veterans have returned to fields and trades, and the realm looks forward again.",
					1, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
						"causes": ["The post-war rebuilding programme finished its course.", "Treasury and local labour restored the damaged districts."],
						"immediate": "Recovery ends; stability, prestige and public confidence improve.", "icon": "hammer"})
				civ.reconstruction_total = 0
				Effects.refresh(civ)


# --------------------------- DIPLOMATIC LANDSCAPE --------------------------

static func _compute_cultural_relation(world: WorldState, civ: CivilizationState, other: CivilizationState) -> float:
	if civ == null or other == null or civ.id == other.id:
		return 0.0
	var score: float = 20.0
	if civ.culture_id == other.culture_id:
		score += 22.0
	elif civ.language_family == other.language_family:
		score += 12.0
	if civ.religion_id >= 0 and civ.religion_id == other.religion_id:
		score += 8.0
	if civ.has_law("open_borders") and other.has_law("open_borders"):
		score += 8.0
	if civ.culture_identity.size() > 0 and other.culture_identity.size() > 0:
		# Shared values create readers and travellers who carry ideas.
		var va: Array = civ.culture_identity.get("values", []) if typeof(civ.culture_identity.get("values", [])) == TYPE_ARRAY else []
		for v: Variant in va:
			if other.culture_identity.get("values", []).has(v):
				score += 2.0
				break
	score += minf(10.0, minf(civ.culture_influence, other.culture_influence) * 0.08)
	if civ.treaty_with(other.id, "trade"):
		score += 8.0
	if civ.treaty_with(other.id, "alliance"):
		score += 8.0
	if civ.overlord_id == other.id or other.overlord_id == civ.id:
		score += 6.0
	if civ.rivalries.has(str(other.id)):
		score -= 6.0 * float(civ.rivalries[str(other.id)].get("level", 1))
	if civ.embargoes.has(other.id) or other.embargoes.has(civ.id):
		score -= 10.0
	if world.at_war(civ.id, other.id):
		score -= 25.0
	return clampf(score, 0.0, 100.0)


static func cultural_relation(civ: CivilizationState, other: CivilizationState, world: WorldState = null) -> float:
	if civ == null or other == null:
		return 0.0
	var key: String = str(other.id)
	if civ.cultural_relations.has(key):
		return float(civ.cultural_relations[key])
	if world != null:
		return _compute_cultural_relation(world, civ, other)
	# Pure fallback used when no world is passed (tests and relation previews).
	var score: float = 20.0
	if civ.culture_id == other.culture_id:
		score += 22.0
	elif civ.language_family == other.language_family:
		score += 12.0
	if civ.religion_id >= 0 and civ.religion_id == other.religion_id:
		score += 8.0
	score += minf(10.0, minf(civ.culture_influence, other.culture_influence) * 0.08)
	return clampf(score, 0.0, 100.0)


static func _refresh_cultural_relations(world: WorldState) -> void:
	for a: CivilizationState in world.alive_civs():
		for b: CivilizationState in world.alive_civs():
			if a.id >= b.id:
				continue
			var ab: float = _compute_cultural_relation(world, a, b)
			var ba: float = _compute_cultural_relation(world, b, a)
			a.cultural_relations[str(b.id)] = clampf(lerpf(float(a.cultural_relations.get(str(b.id), ab)), ab, 0.25), 0.0, 100.0)
			b.cultural_relations[str(a.id)] = clampf(lerpf(float(b.cultural_relations.get(str(a.id), ba)), ba, 0.25), 0.0, 100.0)


static func negotiation_bonus(from_civ: CivilizationState, to_civ: CivilizationState) -> float:
	if from_civ == null or to_civ == null:
		return 0.0
	var inf: float = from_civ.diplomatic_influence * 0.055 - to_civ.diplomatic_influence * 0.035
	var cult: float = (cultural_relation(from_civ, to_civ) - 32.0) * 0.035
	return clampf(inf + cult, -4.0, 7.0)


static func rivalry_level(civ: CivilizationState, other_id: int) -> int:
	if civ == null:
		return 0
	return int((civ.rivalries.get(str(other_id), {}) as Dictionary).get("level", 0))


static func has_dispute(civ: CivilizationState, other_id: int) -> bool:
	if civ == null:
		return false
	var d: Dictionary = civ.territorial_disputes.get(str(other_id), {})
	return not d.is_empty() and not bool(d.get("resolved", false))


static func rival_pair(a: CivilizationState, b: CivilizationState) -> bool:
	return rivalry_level(a, b.id) > 0 or rivalry_level(b, a.id) > 0


static func relation_terms(civ: CivilizationState, other: CivilizationState) -> Dictionary:
	var score: float = 0.0
	var reasons: Array[String] = []
	var lvl: int = rivalry_level(civ, other.id)
	if lvl > 0:
		score -= float(lvl) * 6.0
		reasons.append("Rivalry with %s (%s) (−%d)" % [other.name, ["", "wary", "bitter", "sworn"][clampi(lvl, 1, 3)], int(round(float(lvl) * 6.0))])
	var disp: Dictionary = civ.territorial_disputes.get(str(other.id), {})
	if not disp.is_empty() and not bool(disp.get("resolved", false)):
		score -= 8.0
		reasons.append("Territorial dispute over %d border districts (−8)" % maxi(1, (disp.get("regions", []) as Array).size()))
	if civ.overlord_id == other.id or other.overlord_id == civ.id:
		var bonus: float = 8.0 if (civ.subject_type == "vassal" or other.subject_type == "vassal") else 6.0
		score += bonus
		if civ.overlord_id == other.id:
			reasons.append("%s oath to %s (+%d)" % ["Vassal" if civ.subject_type == "vassal" else "Tributary", other.name, int(bonus)])
		else:
			reasons.append("%s binds %s (+%d)" % ["Vassalage" if other.subject_type == "vassal" else "Tributary tie", other.name, int(bonus)])
	var cult: float = cultural_relation(civ, other)
	var cmod: float = clampf((cult - 32.0) * 0.06, -2.0, 4.0)
	if absf(cmod) >= 0.3:
		score += cmod
		var word: String = "Cultural familiarity" if cmod > 0.0 else "Cultural distance"
		reasons.append("%s (%s%d)" % [word, "+" if cmod > 0.0 else "−", int(round(absf(cmod)))])
	return {"score": clampf(score, -40.0, 20.0), "reasons": reasons}


static func update_diplomatic_influence(world: WorldState, civ: CivilizationState) -> void:
	var treaty_count: int = 0
	for k: Variant in civ.treaties:
		var td: Dictionary = civ.treaties[k]
		if bool(td.get("trade", false)):
			treaty_count += 1
		if bool(td.get("non_aggression", false)):
			treaty_count += 1
		if bool(td.get("alliance", false)):
			treaty_count += 2
	var subj_count: int = 0
	for sk: Variant in civ.subjects:
		var sub: Dictionary = civ.subjects[sk]
		if world.civ(int(str(sk))) != null and world.civ(int(str(sk))).alive:
			subj_count += 1
	var wars: int = _at_war_count(world, civ.id)
	var target: float = 6.0 + civ.prestige * 0.09 + civ.culture_influence * 0.12 + float(treaty_count) * 1.4 + float(subj_count) * 2.0
	if civ.ruler != null:
		target += (civ.ruler.skill("charm") - 0.5) * 8.0
	if civ.has_law("open_borders"):
		target += 2.0
	target -= float(civ.rivalries.size()) * 1.2 + float(wars) * 3.2 + float(civ.embargoes.size()) * 1.4 + civ.corruption * 4.0
	target = clampf(target, 0.0, 100.0)
	civ.diplomatic_influence = clampf(civ.diplomatic_influence + (target - civ.diplomatic_influence) * 0.16, 0.0, 100.0)


static func on_treaty_signed(world: WorldState, a: CivilizationState, b: CivilizationState, kind: String) -> void:
	for c: CivilizationState in [a, b]:
		if c == null or not c.alive:
			continue
		ensure_civ(world, c)
		c.diplomatic_influence = clampf(c.diplomatic_influence + (3.0 if kind == "alliance" else 1.5), 0.0, 100.0)
		c.public_opinion = clampf(c.public_opinion + 0.012, 0.0, 1.0)
		if not c.council.is_empty():
			c.council["approval"] = clampf(float(c.council.get("approval", 0.5)) + 0.02, 0.0, 1.0)
	if a != null and b != null:
		a.cultural_relations[str(b.id)] = clampf(cultural_relation(a, b) + 4.0, 0.0, 100.0)
		b.cultural_relations[str(a.id)] = clampf(cultural_relation(b, a) + 4.0, 0.0, 100.0)


static func on_treaty_ended(world: WorldState, civ: CivilizationState, other: CivilizationState, kind: String, broken: bool = true) -> void:
	if civ == null or other == null:
		return
	for c: CivilizationState in [civ, other]:
		ensure_civ(world, c)
		# Breaking a pledge costs more standing than letting its term run out.
		c.diplomatic_influence = clampf(c.diplomatic_influence - (2.5 if broken else 1.0), 0.0, 100.0)
	if broken:
		if not civ.council.is_empty():
			civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) - 0.025, 0.0, 1.0)
		# A broken treaty can crystallise into a wider diplomatic crisis.
		if kind == "alliance" or kind == "non_aggression":
			if rivalry_level(civ, other.id) == 0 and not civ.rivalries.has(str(other.id)):
				civ.rivalries[str(other.id)] = {"level": 1, "since": world.year, "cause": "Broken %s" % str(kind).replace("_", " ")}
				other.rivalries[str(civ.id)] = {"level": 1, "since": world.year, "cause": "Broken %s" % str(kind).replace("_", " ")}
	Effects.refresh(civ)


# ------------------------------ SUBJECTION --------------------------------

static func _civ_army_strength(world: WorldState, civ: CivilizationState) -> float:
	if civ == null:
		return 0.0
	return maxf(civ.military, 1.0)


static func subjection_result(world: WorldState, senior: CivilizationState, junior: CivilizationState, kind: String) -> Dictionary:
	if kind != "vassal" and kind != "tributary":
		return {"ok": false, "reason": "Unknown subject relationship."}
	if senior == null or junior == null or not senior.alive or not junior.alive:
		return {"ok": false, "reason": "One of the realms no longer exists."}
	if senior.id == junior.id:
		return {"ok": false, "reason": "A realm cannot subject itself."}
	if world.at_war(senior.id, junior.id):
		return {"ok": false, "reason": "Two warring states cannot swear subjection."}
	if junior.overlord_id >= 0:
		return {"ok": false, "reason": "%s already answers to %s." % [junior.name, world.civ(junior.overlord_id).name if world.civ(junior.overlord_id) != null else "another overlord"]}
	if senior.overlord_id >= 0:
		return {"ok": false, "reason": "%s is itself a subject and cannot take subjects." % senior.name}
	if junior.subjects.size() > 0:
		return {"ok": false, "reason": "%s still has its own subjects and will not kneel." % junior.name}
	var s_pow: float = _civ_army_strength(world, senior)
	var j_pow: float = _civ_army_strength(world, junior)
	var ratio_needed: float = 1.25 if kind == "tributary" else 1.45
	var s_pop: float = ArmySim.total_pop_cap(world, senior)
	var j_pop: float = ArmySim.total_pop_cap(world, junior)
	var pop_ratio_ok: bool = s_pop >= j_pop * (1.3 if kind == "tributary" else 1.6) and s_pop > 1.0
	if s_pow < j_pow * ratio_needed and not pop_ratio_ok:
		return {"ok": false, "reason": "%s does not look strong enough to protect %s (military %.0f against %.0f)." % [senior.name, junior.name, s_pow, j_pow]}
	var relation: float = DiplomacySim.mutual_relation(senior, junior) + negotiation_bonus(senior, junior)
	var threshold: float = 15.0 if kind == "tributary" else 32.0
	var junior_war: bool = ConflictSim.civ_at_war(world, junior.id)
	if junior_war:
		threshold -= 9.0
	if kind == "tributary" and ConflictSim.civ_at_war(world, senior.id):
		threshold -= 3.0
	if relation < threshold:
		return {"ok": false, "reason": "%s decline %s (relations %d, need about %d)." % [junior.name, "tributary status" if kind == "tributary" else "vassalage", int(round(relation)), int(round(threshold))]}
	return {"ok": true, "reason": ""}


static func propose_subjection(world: WorldState, senior: CivilizationState, junior: CivilizationState, kind: String = "tributary", player: bool = false) -> Dictionary:
	if senior == null or junior == null:
		return {"ok": false, "accepted": false, "reason": "No such realm."}
	ensure_world(world)
	var res: Dictionary = subjection_result(world, senior, junior, kind)
	if not bool(res["ok"]):
		return {"ok": false, "accepted": false, "reason": str(res["reason"])}
	var eid: int = _set_subject(world, senior, junior, kind, player)
	return {"ok": true, "accepted": true, "reason": "%s accepts %s." % [junior.name, "tributary status" if kind == "tributary" else "vassalage"], "event_id": eid}


static func _set_subject(world: WorldState, senior: CivilizationState, junior: CivilizationState, kind: String, player: bool) -> int:
	ensure_civ(world, senior)
	ensure_civ(world, junior)
	var rate: float = SUBJECT_TRIBUTE if kind == "tributary" else SUBJECT_VASSAL
	junior.overlord_id = senior.id
	junior.subject_type = kind
	junior.overlord_tribute_rate = rate
	senior.subjects[str(junior.id)] = {
		"type": kind, "since": world.year, "tribute_rate": rate,
		"loyalty": 0.62 if kind == "tributary" else 0.55, "last_tribute": 0.0,
		"tribute_paid_ratio": 0.0,
		"autonomy": 0.45 if kind == "tributary" else 0.22
	}
	junior.public_opinion = clampf(junior.public_opinion - 0.04, 0.0, 1.0)
	junior.legitimacy = clampf(junior.legitimacy - 0.025, 0.0, 1.0)
	if not junior.council.is_empty():
		junior.council["approval"] = clampf(float(junior.council.get("approval", 0.5)) - 0.05, 0.0, 1.0)
	if not senior.council.is_empty():
		senior.council["approval"] = clampf(float(senior.council.get("approval", 0.5)) + 0.035, 0.0, 1.0)
	senior.prestige += 2.5
	senior.diplomatic_influence = clampf(senior.diplomatic_influence + 2.0, 0.0, 100.0)
	var title: String = "%s becomes a tributary of %s" % [junior.name, senior.name] if kind == "tributary" else "%s swears vassalage to %s" % [junior.name, senior.name]
	var text: String = "Envoys of %s have agreed to pay %d%% of their taxes to %s in return for protection. The overlord's envoys will be received at court and its armies are bound to defend the junior realm." % [junior.name, int(round(rate * 100.0)), senior.name]
	if kind == "vassal":
		text = "The ruler of %s has sworn fealty to %s. The vassal will pay %d%% of its taxes, follow the overlord's wars, and keep its own laws under the overlord's protection." % [junior.name, senior.name, int(round(rate * 100.0))]
	var causes: Array[String] = [
		"%s fields %.0f soldiers against %s's %.0f." % [senior.name, _civ_army_strength(world, senior), junior.name, _civ_army_strength(world, junior)],
		"Relations stood at %d and %s judged the offer worth accepting." % [int(round(DiplomacySim.mutual_relation(senior, junior))), junior.name]
	]
	if ConflictSim.civ_at_war(world, junior.id):
		causes.append("War pressure made protection urgent for %s." % junior.name)
	if player:
		causes.append("Envoys of the player realm pressed the offer in person.")
	var eid: int = world.record_event("diplomacy", title, text, 3, {
		"civ_ids": [senior.id, junior.id], "settlement_id": junior.capital_id, "location": "%s & %s" % [senior.name, junior.name],
		"causes": causes, "immediate": "%s will pay annual tribute and may be called to arms; %s gains prestige and a defensive obligation." % [junior.name, senior.name], "icon": "flag"
	})
	senior.log_decision("Accepted %s as a %s." % [junior.name, kind], world.year)
	junior.log_decision("Became a %s of %s." % [kind, senior.name], world.year)
	DiplomacySim.update_relation(world, senior, junior, false)
	DiplomacySim.update_relation(world, junior, senior, false)
	Effects.refresh(senior)
	Effects.refresh(junior)
	return eid


static func release_subject(world: WorldState, senior: CivilizationState, junior: CivilizationState, reason: String = "release", player: bool = false) -> Dictionary:
	if senior == null or junior == null:
		return {"ok": false, "reason": "No such realm."}
	ensure_world(world)
	if junior.overlord_id != senior.id:
		return {"ok": false, "reason": "%s does not answer to %s." % [junior.name, senior.name]}
	var kind: String = junior.subject_type
	var independent: bool = reason == "independence"
	var since_year: int = int((senior.subjects.get(str(junior.id), {}) as Dictionary).get("since", world.year))
	senior.subjects.erase(str(junior.id))
	junior.overlord_id = -1
	junior.subject_type = ""
	junior.overlord_tribute_rate = 0.0
	junior.goodwill[str(senior.id)] = float(junior.goodwill.get(str(senior.id), 0.0)) - (14.0 if independent else 2.0)
	senior.goodwill[str(junior.id)] = float(senior.goodwill.get(str(junior.id), 0.0)) - (14.0 if independent else 2.0)
	if independent:
		senior.prestige = maxf(0.0, senior.prestige - 4.0)
		senior.legitimacy = clampf(senior.legitimacy - 0.03, 0.0, 1.0)
		junior.prestige += 3.0
		junior.legitimacy = clampf(junior.legitimacy + 0.05, 0.0, 1.0)
		junior.public_opinion = clampf(junior.public_opinion + 0.07, 0.0, 1.0)
		if not junior.council.is_empty():
			junior.council["approval"] = clampf(float(junior.council.get("approval", 0.5)) + 0.06, 0.0, 1.0)
		if not senior.council.is_empty():
			senior.council["approval"] = clampf(float(senior.council.get("approval", 0.5)) - 0.05, 0.0, 1.0)
	var title: String = "%s breaks free from %s" % [junior.name, senior.name] if independent else "%s releases %s from %s" % [senior.name, junior.name, "tribute" if kind == "tributary" else "vassalage"]
	var text: String = "The people and council of %s have thrown off their %s obligations to %s. Tribute will no longer be paid, and the overlord's envoys have been sent home." % [junior.name, kind, senior.name] if independent else "By agreement, %s renounces its %s claims over %s. Tribute ends and the junior realm resumes full independence." % [senior.name, kind, junior.name]
	var causes: Array[String] = [
		"The bond of %s had lasted %d years." % [kind, maxi(1, world.year - since_year)],
		"Relations between the two courts had cooled." if independent else "Both courts agreed the relationship had run its course."
	]
	if independent:
		causes.append("Weak overlord protection and heavy tribute fed an independence movement.")
	if player:
		causes.append("The player realm's ruler issued the decree in person.")
	var eid: int = world.record_event("diplomacy", title, text, 3 if independent else 2, {
		"civ_ids": [senior.id, junior.id], "settlement_id": junior.capital_id, "location": "%s & %s" % [senior.name, junior.name],
		"causes": causes, "immediate": "Tribute ends and %s regains full independence." % junior.name if independent or reason != "release" else "The bond ends peacefully.", "icon": "flag"
	})
	senior.log_decision("Released %s from %s." % [junior.name, kind] if not independent else "Lost %s as a %s." % [junior.name, kind], world.year)
	junior.log_decision("Ended %s ties with %s." % [kind, senior.name], world.year)
	DiplomacySim.update_relation(world, senior, junior, false)
	DiplomacySim.update_relation(world, junior, senior, false)
	Effects.refresh(senior)
	Effects.refresh(junior)
	return {"ok": true, "event_id": eid, "reason": title + "."}


static func annual_tribute(world: WorldState, senior: CivilizationState, junior: CivilizationState, sub: Dictionary) -> float:
	var rate: float = float(sub.get("tribute_rate", SUBJECT_TRIBUTE))
	var annual_income: float = maxf(1.0, junior.last_tax_income) * 12.0
	var amount: float = clampf(annual_income * rate, 1.0, 60.0 if junior.subject_type == "vassal" else 35.0)
	var paid: float = minf(maxf(0.0, junior.treasury), amount)
	junior.treasury = maxf(0.0, junior.treasury - paid)
	senior.treasury += paid
	sub["last_tribute"] = paid
	sub["tribute_paid_ratio"] = paid / maxf(amount, 0.001)
	if paid > 0.0:
		senior.log_decision("Received %d gold in tribute from %s." % [int(round(paid)), junior.name], world.year)
		junior.log_decision("Paid %d gold in tribute to %s." % [int(round(paid)), senior.name], world.year)
	return paid


static func check_subject_loyalty(world: WorldState, senior: CivilizationState, junior: CivilizationState) -> Dictionary:
	if senior == null or junior == null or junior.overlord_id != senior.id:
		return {"ok": false, "outcome": ""}
	var key: String = str(junior.id)
	if not senior.subjects.has(key):
		return {"ok": false, "outcome": ""}
	var sub: Dictionary = senior.subjects[key]
	var cool_key: String = "subject_%d_%d" % [senior.id, junior.id]
	if float(senior.law_cooldowns.get(cool_key, 0.0)) > float(world.tick_count):
		return {"ok": false, "outcome": ""}
	var loyalty: float = float(sub.get("loyalty", 0.6))
	# Update loyalty from protection, tribute burden, local autonomy and shared identity.
	var delta: float = 0.0
	if float(sub.get("tribute_paid_ratio", 1.0)) >= 0.95:
		delta += 0.02
	else:
		delta -= 0.05
	delta += (float(sub.get("autonomy", 0.30)) - 0.30) * 0.05
	var s_pow: float = _civ_army_strength(world, senior)
	var j_pow: float = _civ_army_strength(world, junior)
	if senior.war_exhaustion > 0.35 or ConflictSim.civ_at_war(world, senior.id):
		delta -= 0.035
	if j_pow > s_pow * 0.8:
		delta -= 0.06
	if senior.culture_id == junior.culture_id:
		delta += 0.025
	if senior.religion_id < 0 or senior.religion_id != junior.religion_id:
		delta -= 0.015
	delta -= maxf(0.0, float(sub.get("tribute_rate", SUBJECT_TRIBUTE)) - 0.06) * 0.55
	delta -= senior.corruption * 0.08
	delta += (junior.public_opinion - 0.5) * 0.05
	if senior.ruler != null and senior.ruler.traits.has("diplomatic"):
		delta += 0.015
	if senior.legitimacy < 0.4:
		delta -= 0.03
	loyalty = clampf(loyalty + delta, 0.0, 1.0)
	sub["loyalty"] = loyalty
	if loyalty >= 0.36:
		return {"ok": false, "outcome": "", "loyalty": loyalty}
	var can_break: bool = loyalty < 0.25 and (senior.war_exhaustion > 0.25 or ConflictSim.civ_at_war(world, senior.id) or s_pow < j_pow * 1.15 or senior.stability < 0.42)
	if can_break:
		var indent_event: int = 0
		var title: String = "Independence movement rises in %s" % junior.name
		var text: String = "Loyalty to %s has collapsed. Councillors, merchants and militia captains in %s now demand full independence, and the overlord's envoys have been driven from the capital." % [senior.name, junior.name]
		var causes: Array[String] = [
			"Loyalty stood at only %d%%." % int(round(loyalty * 100.0)),
			"Tribute took %d%% of the junior realm's tax income." % int(round(float(sub.get("tribute_rate", SUBJECT_TRIBUTE)) * 100.0))
		]
		if senior.war_exhaustion > 0.25 or ConflictSim.civ_at_war(world, senior.id):
			causes.append("The overlord is distracted by war and cannot enforce its claim.")
		if j_pow >= s_pow * 0.8:
			causes.append("%s now fields %.0f soldiers against the overlord's %.0f." % [junior.name, j_pow, s_pow])
		world.record_event("politics", title, text, 3, {
			"civ_ids": [senior.id, junior.id], "settlement_id": junior.capital_id, "location": "%s & %s" % [senior.name, junior.name],
			"causes": causes, "immediate": "The independence movement defies the overlord; the bond is breaking.", "icon": "flag"
		})
		var res: Dictionary = release_subject(world, senior, junior, "independence", false)
		senior.law_cooldowns[cool_key] = float(world.tick_count + SUBJECT_LOYALTY_COOLDOWN_TICKS)
		return {"ok": true, "outcome": "independence", "event_id": int(res.get("event_id", 0)), "loyalty": 0.0}
	# Too weak to break free yet: the movement forces concessions.
	senior.law_cooldowns[cool_key] = float(world.tick_count + SUBJECT_LOYALTY_COOLDOWN_TICKS)
	var old_rate: float = float(sub.get("tribute_rate", SUBJECT_TRIBUTE))
	var new_rate: float = maxf(0.03, old_rate - 0.02)
	sub["tribute_rate"] = new_rate
	sub["loyalty"] = clampf(loyalty + 0.14, 0.0, 1.0)
	junior.overlord_tribute_rate = new_rate
	var movement_title: String = "Independence movement shakes %s" % senior.name
	var movement_text: String = "A petition and public protests in %s demand an end to %s tribute. Fearing worse unrest, %s lowers the tribute from %d%% to %d%% and promises to respect local customs." % [junior.name, senior.name, senior.name, int(round(old_rate * 100.0)), int(round(new_rate * 100.0))]
	var eid: int = world.record_event("politics", movement_title, movement_text, 2, {
		"civ_ids": [senior.id, junior.id], "settlement_id": junior.capital_id, "location": "%s & %s" % [senior.name, junior.name],
		"causes": ["Loyalty in %s fell to %d%%." % [junior.name, int(round(loyalty * 100.0))], "Protesters demanded lower tribute and local autonomy."],
		"immediate": "The overlord grants concessions and reduces tribute; the movement quiets for now.", "icon": "scroll"
	})
	senior.log_decision("Granted %s a lower tribute after protests." % junior.name, world.year)
	return {"ok": true, "outcome": "concessions", "event_id": eid, "loyalty": float(sub.get("loyalty", 0.0))}


static func subject_call_reason(world: WorldState, answering: CivilizationState, defender: CivilizationState, attacker: CivilizationState = null) -> String:
	if answering == null or defender == null:
		return ""
	if defender.overlord_id == answering.id:
		var sub: Dictionary = answering.subjects.get(str(defender.id), {})
		var kind: String = str(sub.get("type", defender.subject_type))
		return "The %s obligation bound %s to defend %s." % [kind, answering.name, defender.name]
	if answering.overlord_id == defender.id and answering.subject_type == "vassal":
		return "The vassal oath bound %s to answer %s's call to arms." % [answering.name, defender.name]
	return ""


# ------------------------- RIVALRIES AND DISPUTES --------------------------

static func latest_pair_event_id(world: WorldState, a: CivilizationState, b: CivilizationState) -> int:
	# Prefer the most recent war start between the two realms as a cause link.
	for i: int in range(world.wars.size() - 1, -1, -1):
		var w: WarState = world.wars[i]
		if (w.attacker == a.id and w.defender == b.id) or (w.attacker == b.id and w.defender == a.id):
			if w.start_event_id > 0:
				return w.start_event_id
	return 0


static func _set_rivalry(world: WorldState, a: CivilizationState, b: CivilizationState, cause: String, level: int = 1) -> void:
	for pair: Array in [[a, b], [b, a]]:
		var c: CivilizationState = pair[0]
		var o: CivilizationState = pair[1]
		if c.rivalries.has(str(o.id)):
			var rv: Dictionary = c.rivalries[str(o.id)]
			rv["level"] = clampi(maxi(int(rv.get("level", 1)), level), 1, 3)
			rv["cause"] = cause
		else:
			c.rivalries[str(o.id)] = {"level": clampi(level, 1, 3), "since": world.year, "cause": cause}


static func _update_rivalries(world: WorldState, a: CivilizationState, b: CivilizationState, rng: RandomNumberGenerator) -> int:
	var mut: float = DiplomacySim.mutual_relation(a, b)
	var at_war: bool = world.at_war(a.id, b.id)
	var subject_tie: bool = a.overlord_id == b.id or b.overlord_id == a.id
	var eid: int = 0
	if not subject_tie and (at_war or mut <= -34.0 or (has_dispute(a, b.id) and mut < -8.0)):
		var level: int = 1
		if at_war or mut <= -55.0:
			level = 2
		if mut <= -75.0:
			level = 3
		var had: bool = rivalry_level(a, b.id) > 0 or rivalry_level(b, a.id) > 0
		var cause: String = "Open war" if at_war else ("Territorial dispute" if has_dispute(a, b.id) else "Clashing interests and hostile opinion")
		_set_rivalry(world, a, b, cause, level)
		if not had:
			var cool_key: String = "rivalry_%d" % (mini(a.id, b.id) * 100000 + maxi(a.id, b.id))
			if float(a.law_cooldowns.get(cool_key, 0.0)) <= float(world.tick_count):
				a.law_cooldowns[cool_key] = float(world.tick_count + RIVALRY_EVENT_COOLDOWN_TICKS)
				b.law_cooldowns[cool_key] = float(world.tick_count + RIVALRY_EVENT_COOLDOWN_TICKS)
				var causes: Array[String] = [
					"Relations between the two courts have fallen to %d." % int(round(mut)),
					"%s now regard %s as a %s." % [a.name, b.name, ["", "wary rival", "bitter rival", "sworn enemy"][level]]
				]
				if has_dispute(a, b.id):
					causes.append("A border dispute keeps frontier districts in contention.")
				if at_war:
					causes.append("The two realms are at war.")
				var cid_ids: Array[int] = []
				var war_eid: int = latest_pair_event_id(world, a, b)
				if war_eid > 0:
					cid_ids.append(war_eid)
				eid = world.record_event("diplomacy", "Rivalry takes hold between %s and %s" % [a.name, b.name],
					"Envoys exchange sharp words and the courts prepare for trouble. From now on, %s and %s will weigh each other's gain as their own loss." % [a.name, b.name],
					2, {"civ_ids": [a.id, b.id], "settlement_id": a.capital_id, "location": "%s & %s" % [a.name, b.name],
						"causes": causes, "cause_ids": cid_ids,
						"immediate": "Relations sour further; hostility feeds war planning and alliance caution.", "icon": "sword"})
	elif not at_war and mut > 14.0:
		a.rivalries.erase(str(b.id))
		b.rivalries.erase(str(a.id))
	return eid


static func form_dispute(world: WorldState, a: CivilizationState, b: CivilizationState, cause: String = "") -> int:
	if a == null or b == null or not a.alive or not b.alive or a.id == b.id:
		return 0
	if has_dispute(a, b.id) or a.overlord_id == b.id or b.overlord_id == a.id:
		return 0
	if a.treaty_with(b.id, "non_aggression") or a.treaty_with(b.id, "alliance"):
		return 0
	if not world.border_contact(a.id, b.id):
		return 0
	var shared: Array[int] = world.shared_border_regions(a.id, b.id)
	if shared.is_empty():
		return 0
	var claimed: Array[int] = []
	for rid: int in shared:
		claimed.append(rid)
		if claimed.size() >= 3:
			break
	var since: int = world.year
	var why: String = cause
	if why == "":
		if a.personality.get("expansive", 0.5) >= 0.6:
			why = "%s's expanding ambitions press against the frontier." % a.name
		elif b.personality.get("expansive", 0.5) >= 0.6:
			why = "%s's expanding ambitions press against the frontier." % b.name
		else:
			why = "Farmland, tolls and old boundary markers are in dispute."
	for pair: Array in [[a, b], [b, a]]:
		var c: CivilizationState = pair[0]
		var o: CivilizationState = pair[1]
		c.territorial_disputes[str(o.id)] = {"regions": claimed.duplicate(), "since": since, "cause": why, "resolved": false, "resolved_year": 0, "outcome": ""}
	var mut: float = DiplomacySim.mutual_relation(a, b)
	var causes: Array[String] = [why, "The two realms share %d frontier districts and relations stand at %d." % [shared.size(), int(round(mut))]]
	if a.ruler != null and a.ruler.traits.has("ambitious"):
		causes.append("The ambitious ruler %s presses the claim." % a.ruler.name)
	elif b.ruler != null and b.ruler.traits.has("ambitious"):
		causes.append("The ambitious ruler %s presses the claim." % b.ruler.name)
	var eid: int = world.record_event("diplomacy", "Border dispute between %s and %s" % [a.name, b.name],
		"Surveyors and settlers from %s and %s clash along their shared frontier. Each court now claims up to %d border districts, and neither will yield without a price." % [a.name, b.name, claimed.size()],
		2, {"civ_ids": [a.id, b.id], "settlement_id": a.capital_id, "region_id": claimed[0], "location": "%s & %s" % [a.name, b.name],
			"causes": causes, "immediate": "Relations cool; the dispute becomes a lasting war motive and a barrier to pacts.", "icon": "flag"})
	a.log_decision("Pressed a border dispute against %s." % b.name, world.year)
	b.log_decision("%s pressed a border dispute against us." % a.name, world.year)
	DiplomacySim.update_relation(world, a, b, false)
	DiplomacySim.update_relation(world, b, a, false)
	return eid


static func clear_dispute(world: WorldState, a: CivilizationState, b: CivilizationState, outcome: String = "Settled by negotiation.") -> int:
	if a == null or b == null:
		return 0
	if not has_dispute(a, b.id) and not has_dispute(b, a.id):
		return 0
	for pair: Array in [[a, b], [b, a]]:
		var c: CivilizationState = pair[0]
		var o: CivilizationState = pair[1]
		var d: Dictionary = c.territorial_disputes.get(str(o.id), {})
		if not d.is_empty():
			d["resolved"] = true
			d["resolved_year"] = world.year
			d["outcome"] = outcome
			c.territorial_disputes[str(o.id)] = d
	var eid: int = world.record_event("diplomacy", "%s and %s settle border dispute" % [a.name, b.name],
		"After talks, %s and %s accept a joint boundary commission. The disputed frontier districts remain with their present holders, and the claim is set aside." % [a.name, b.name],
		2, {"civ_ids": [a.id, b.id], "settlement_id": a.capital_id, "location": "%s & %s" % [a.name, b.name],
			"causes": ["Both governments judged the dispute too costly to keep alive.", outcome],
			"immediate": "The dispute ends; a lasting source of friction is removed.", "icon": "handshake"})
	DiplomacySim.update_relation(world, a, b, false)
	DiplomacySim.update_relation(world, b, a, false)
	return eid


static func _consider_disputes(world: WorldState, a: CivilizationState, b: CivilizationState, rng: RandomNumberGenerator) -> int:
	if has_dispute(a, b.id) or has_dispute(b, a.id):
		# Old disputes end when pacts or warm relations bury them.
		if a.treaty_with(b.id, "non_aggression") or a.treaty_with(b.id, "alliance") or DiplomacySim.mutual_relation(a, b) > 22.0 or not world.border_contact(a.id, b.id):
			return clear_dispute(world, a, b, "Pacts and warmer relations settled the claim.")
		return 0
	if a.overlord_id == b.id or b.overlord_id == a.id:
		return 0
	if a.treaty_with(b.id, "non_aggression") or a.treaty_with(b.id, "alliance"):
		return 0
	if not world.border_contact(a.id, b.id):
		return 0
	var mut: float = DiplomacySim.mutual_relation(a, b)
	if mut > 8.0 or world.at_war(a.id, b.id):
		return 0
	var cool_key: String = "dispute_%d" % (mini(a.id, b.id) * 100000 + maxi(a.id, b.id))
	if float(a.law_cooldowns.get(cool_key, 0.0)) > float(world.tick_count):
		return 0
	var expansion: float = maxf(float(a.personality.get("expansive", 0.5)), float(b.personality.get("expansive", 0.5)))
	var ambitious: bool = (a.ruler != null and a.ruler.traits.has("ambitious")) or (b.ruler != null and b.ruler.traits.has("ambitious"))
	var chance: float = 0.05 + maxf(0.0, expansion - 0.50) * 0.55 + (0.10 if ambitious else 0.0) + (0.06 if mut < -10.0 else 0.0)
	if rng.randf() > chance:
		return 0
	a.law_cooldowns[cool_key] = float(world.tick_count + DISPUTE_COOLDOWN_TICKS)
	b.law_cooldowns[cool_key] = float(world.tick_count + DISPUTE_COOLDOWN_TICKS)
	return form_dispute(world, a, b)


static func check_diplomatic_crisis(world: WorldState) -> int:
	if world == null:
		return 0
	var best: int = 0
	for a: CivilizationState in world.alive_civs():
		for b: CivilizationState in world.alive_civs():
			if a.id >= b.id:
				continue
			var mut: float = DiplomacySim.mutual_relation(a, b)
			var lvl: int = maxi(rivalry_level(a, b.id), rivalry_level(b, a.id))
			if lvl < 2 or mut > -42.0 or world.at_war(a.id, b.id):
				continue
			var cool_key: String = "crisis_%d" % (mini(a.id, b.id) * 100000 + maxi(a.id, b.id))
			if float(a.law_cooldowns.get(cool_key, 0.0)) > float(world.tick_count):
				continue
			a.law_cooldowns[cool_key] = float(world.tick_count + CRISIS_COOLDOWN_TICKS)
			b.law_cooldowns[cool_key] = float(world.tick_count + CRISIS_COOLDOWN_TICKS)
			a.goodwill[str(b.id)] = float(a.goodwill.get(str(b.id), 0.0)) - 3.0
			b.goodwill[str(a.id)] = float(b.goodwill.get(str(a.id), 0.0)) - 3.0
			if not a.council.is_empty():
				a.council["approval"] = clampf(float(a.council.get("approval", 0.5)) - 0.025, 0.0, 1.0)
			if not b.council.is_empty():
				b.council["approval"] = clampf(float(b.council.get("approval", 0.5)) - 0.025, 0.0, 1.0)
			var causes: Array[String] = [
				"Relations stand at %d and rivalry is %s." % [int(round(mut)), ["", "wary", "bitter", "sworn"][clampi(lvl, 1, 3)]],
				"An insult to envoys and a fresh quarrel in the border districts brought the courts to the brink."
			]
			if has_dispute(a, b.id):
				causes.append("The unresolved border dispute makes compromise harder.")
			if a.embargoes.has(b.id) or b.embargoes.has(a.id):
				causes.append("An embargo already poisons trade between them.")
			var cid_ids: Array[int] = []
			var weid: int = latest_pair_event_id(world, a, b)
			if weid > 0:
				cid_ids.append(weid)
			var eid: int = world.record_event("diplomacy", "Diplomatic crisis between %s and %s" % [a.name, b.name],
				"%s withdraws its envoys from %s and both courts put their guards on alert. Neighbouring realms watch to see whether the quarrel ends in concessions or war." % [a.name, b.name],
				3, {"civ_ids": [a.id, b.id], "settlement_id": a.capital_id, "location": "%s & %s" % [a.name, b.name],
					"causes": causes, "cause_ids": cid_ids,
					"immediate": "Relations cool further and both councils grow anxious.", "icon": "scroll"})
			_aid_crisis_mediation(world, a, b)
			best = eid
			if best > 0:
				return best
	return best


static func _aid_crisis_mediation(world: WorldState, a: CivilizationState, b: CivilizationState) -> void:
	# Friendly powers with influence may quietly urge restraint.
	for m: CivilizationState in world.alive_civs():
		if m.id == a.id or m.id == b.id:
			continue
		if m.diplomatic_influence < 25.0:
			continue
		if DiplomacySim.mutual_relation(m, a) > 20.0 and DiplomacySim.mutual_relation(m, b) > 20.0:
			a.goodwill[str(m.id)] = float(a.goodwill.get(str(m.id), 0.0)) + 1.0
			b.goodwill[str(m.id)] = float(b.goodwill.get(str(m.id), 0.0)) + 1.0
			m.prestige += 1.0
			m.log_decision("Mediated the crisis between %s and %s." % [a.name, b.name], world.year)
			break


static func check_economic_conflicts(world: WorldState) -> int:
	if world == null:
		return 0
	for a: CivilizationState in world.alive_civs():
		for b: CivilizationState in world.alive_civs():
			if a.id >= b.id:
				continue
			var cool_key: String = "econ_%d" % (mini(a.id, b.id) * 100000 + maxi(a.id, b.id))
			if float(a.law_cooldowns.get(cool_key, 0.0)) > float(world.tick_count):
				continue
			var embargo: bool = a.embargoes.has(b.id) or b.embargoes.has(a.id)
			var tariff_clash: bool = (a.has_law("tariff_walls") != b.has_law("tariff_walls")) and (a.treaty_with(b.id, "trade") or b.treaty_with(a.id, "trade") or DiplomacySim.trade_reachable(world, a, b))
			var disputed_trade: bool = (a.treaty_with(b.id, "trade") or DiplomacySim.mutual_relation(a, b) > 15.0) and (a.has_law("guild_charters") != b.has_law("guild_charters") and float(a.tariff_rate) > 0.08 and float(b.tariff_rate) > 0.08)
			if not embargo and not tariff_clash and not disputed_trade:
				continue
			a.law_cooldowns[cool_key] = float(world.tick_count + ECONOMIC_CONFLICT_COOLDOWN_TICKS)
			b.law_cooldowns[cool_key] = float(world.tick_count + ECONOMIC_CONFLICT_COOLDOWN_TICKS)
			var title: String = ""
			var text: String = ""
			var cause_line: String = ""
			if embargo:
				title = "Trade war deepens between %s and %s" % [a.name, b.name]
				text = "Merchants in %s and %s count their losses as the embargo hardens into a wider economic quarrel. Guilds demand protection and councils demand retaliation." % [a.name, b.name]
				cause_line = "An embargo has closed the markets between the two realms."
			elif tariff_clash:
				title = "Tariff dispute between %s and %s" % [a.name, b.name]
				text = "High tariffs in one realm and open markets in the other spark angry protests from carriers and traders. Border markets grow tense as customs officers seize goods." % []
				cause_line = "One realm raised tariff walls while the other keeps its markets open."
			else:
				title = "Merchants clash over dues in %s and %s" % [a.name, b.name]
				text = "Guilds and tax farmers in %s and %s quarrel over tolls, charters and the price of goods. Each side accuses the other of unfair advantage." % [a.name, b.name]
				cause_line = "Guild charters and differing tariff rates favour one side's merchants over the other's."
			for c: CivilizationState in [a, b]:
				ensure_civ(world, c)
				if c.classes.has("merchants"):
					c.class_satisfaction["merchants"] = clampf(float(c.class_satisfaction.get("merchants", 0.5)) - 0.035, 0.0, 1.0)
				if not c.council.is_empty():
					c.council["approval"] = clampf(float(c.council.get("approval", 0.5)) - 0.02, 0.0, 1.0)
				c.public_opinion = clampf(c.public_opinion - 0.015, 0.0, 1.0)
			var eid: int = world.record_event("economy", title, text, 2, {
				"civ_ids": [a.id, b.id], "settlement_id": a.capital_id, "location": "%s & %s" % [a.name, b.name],
				"causes": [cause_line, "Relations stand at %d and merchants on both sides press their governments." % int(round(DiplomacySim.mutual_relation(a, b)))],
				"immediate": "Merchants grow dissatisfied and relations cool further.", "icon": "cart"
			})
			return eid
	return 0


static func trigger_cultural_movement(world: WorldState, civ: CivilizationState) -> int:
	if civ == null or not civ.alive:
		return 0
	ensure_civ(world, civ)
	var cool_key: String = "cultural_movement"
	if float(civ.law_cooldowns.get(cool_key, 0.0)) > float(world.tick_count):
		return 0
	civ.law_cooldowns[cool_key] = float(world.tick_count + CULTURAL_MOVEMENT_COOLDOWN_TICKS)
	var styles: Array[String] = ["A revival of old songs and crafts", "A new school of painting and letters", "A popular movement for temperance and plain living", "A youth fashion for foreign ideas and dress", "A movement to purify the faith and reform manners", "A flowering of theatre and public debate"]
	var rng: RandomNumberGenerator = world.rng("statecraft")
	var style: String = styles[rng.randi_range(0, styles.size() - 1)]
	if civ.religious_tension > 0.35 and civ.clergy_power > 0.4:
		style = styles[4]
	if civ.culture_identity.size() > 0:
		var vals: Array = civ.culture_identity.get("values", []) if typeof(civ.culture_identity.get("values", [])) == TYPE_ARRAY else []
		if vals.has("Learning") or vals.has("Ingenuity"):
			style = styles[5]
		elif vals.has("Craft") or vals.has("Order"):
			style = styles[1]
	civ.culture_influence += 2.5
	civ.public_opinion = clampf(civ.public_opinion + 0.03, 0.0, 1.0)
	if not civ.council.is_empty():
		civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) + 0.025, 0.0, 1.0)
	var causes: Array[String] = [
		"Cultural influence stands at %.1f and the realm has absorbed ideas from trade and travel." % civ.culture_influence,
		"Openness to new ideas and a growing reading public gave the movement room."
	]
	if civ.culture_identity.size() > 0:
		var value_text: String = ""
		var raw_vals: Variant = civ.culture_identity.get("values", [])
		if typeof(raw_vals) == TYPE_ARRAY:
			for vv: Variant in (raw_vals as Array):
				if value_text != "":
					value_text += ", "
				value_text += str(vv)
		if value_text != "":
			causes.append("The realm's values of %s shaped its tone." % value_text)
	var eid: int = world.record_event("culture", "Cultural movement stirs %s" % civ.name,
		"%s spreads from the towns of %s into the countryside. Songs, pamphlets and public gatherings give the realm a fresh sense of its own character." % [style, civ.name],
		2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": causes, "immediate": "Cultural influence rises, and public confidence grows.", "icon": "book"})
	civ.log_decision("A cultural movement took hold: %s." % style.to_lower(), world.year)
	return eid


static func _check_cultural_movement(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> int:
	if civ.culture_influence < 18.0:
		return 0
	if world.year - civ.founded_year < 4:
		return 0
	var openness: float = 0.5
	if civ.culture_identity.size() > 0:
		openness = float(civ.culture_identity.get("openness", 0.5))
	if rng.randf() > 0.05 + minf(0.20, civ.culture_influence * 0.004) + openness * 0.05:
		return 0
	return trigger_cultural_movement(world, civ)


static func _check_territorial_expansion(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> int:
	# Peaceful growth is noticed by the chronicle when a realm's district count
	# rises while it is not at war.
	if civ.council.is_empty():
		return 0
	var count: int = 0
	for r: RegionState in world.regions:
		if r.owner == civ.id:
			count += 1
	var recent_war: bool = false
	for w: WarState in world.wars:
		if w.active and (w.attacker == civ.id or w.defender == civ.id):
			recent_war = true
			break
	if recent_war:
		civ.council["last_region_count"] = count
		return 0
	var last: int = int(civ.council.get("last_region_count", count))
	civ.council["last_region_count"] = count
	if count <= last:
		return 0
	if float(civ.law_cooldowns.get("territorial_expansion", 0.0)) > float(world.tick_count):
		return 0
	if rng.randf() > 0.45:
		return 0
	civ.law_cooldowns["territorial_expansion"] = float(world.tick_count + 96)
	civ.prestige += 1.5
	if not civ.council.is_empty():
		civ.council["approval"] = clampf(float(civ.council.get("approval", 0.5)) + 0.03, 0.0, 1.0)
	var gained: int = count - last
	var causes: Array[String] = [
		"%s added %d district%s beyond its old frontier." % [civ.name, gained, "" if gained == 1 else "s"],
		"A growing population and a full treasury encouraged settlers and surveyors.",
		"Rival neighbours watch the expansion with concern."
	]
	return world.record_event("politics", "%s expands its frontier" % civ.name,
		"New homesteads, roads and mills spread across %d newly settled district%s of %s. The realm's reach grows, along with its appetite for more." % [gained, "" if gained == 1 else "s", civ.name],
		2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": causes, "immediate": "Prestige and council confidence rise; neighbours grow warier.", "icon": "flag"})


static func _check_subject_ai(world: WorldState, rng: RandomNumberGenerator) -> void:
	for senior: CivilizationState in world.alive_civs():
		if Simulation.is_player_controlled(world, senior):
			continue
		# AI realms only take a single client, and only when a hard-pressed
		# neighbour actually needs protection. This keeps subjection a real but
		# uncommon outcome instead of replacing ordinary diplomacy and war.
		if senior.overlord_id >= 0 or senior.subjects.size() >= 1:
			continue
		if senior.military < 18.0:
			continue
		for junior: CivilizationState in world.alive_civs():
			if junior.id == senior.id or junior.overlord_id >= 0 or junior.subjects.size() > 0:
				continue
			if Simulation.is_player_controlled(world, junior):
				continue
			if world.at_war(senior.id, junior.id):
				continue
			if not world.border_contact(senior.id, junior.id):
				continue
			if not ConflictSim.civ_at_war(world, junior.id) or junior.war_exhaustion < 0.15:
				continue
			var rel: float = DiplomacySim.mutual_relation(senior, junior)
			if rel < 28.0:
				continue
			if _civ_army_strength(world, senior) < _civ_army_strength(world, junior) * 1.75:
				continue
			if rng.randf() > 0.02:
				continue
			var res: Dictionary = propose_subjection(world, senior, junior, "tributary", false)
			if bool(res.get("accepted", false)):
				break


static func on_civ_removed(world: WorldState, civ: CivilizationState, successor: CivilizationState = null) -> void:
	# Clean subject bonds, rivalries and disputes that point at a vanished realm.
	if world == null or civ == null:
		return
	var key: String = str(civ.id)
	for other: CivilizationState in world.civs:
		if other.id == civ.id:
			continue
		if other.subjects.has(key):
			other.subjects.erase(key)
		if other.overlord_id == civ.id:
			other.overlord_id = -1
			other.subject_type = ""
			other.overlord_tribute_rate = 0.0
		other.rivalries.erase(key)
		other.territorial_disputes.erase(key)
		other.cultural_relations.erase(key)
	# A successor inherits the vanished realm's subjects where possible.
	if successor != null and successor.alive:
		for sk: Variant in civ.subjects.keys():
			var sub: CivilizationState = world.civ(int(str(sk)))
			if sub != null and sub.alive and sub.overlord_id == civ.id:
				sub.overlord_id = successor.id
				successor.subjects[str(sub.id)] = (civ.subjects[sk] as Dictionary).duplicate(true)
		for rk: Variant in civ.rivalries.keys():
			var rival: CivilizationState = world.civ(int(str(rk)))
			if rival != null and rival.alive and not successor.rivalries.has(str(rival.id)):
				successor.rivalries[str(rival.id)] = (civ.rivalries[rk] as Dictionary).duplicate(true)
	civ.subjects.clear()
	civ.rivalries.clear()
	civ.territorial_disputes.clear()
	civ.cultural_relations.clear()
	civ.overlord_id = -1
	civ.subject_type = ""


# ---------------------------- MAIN TIME STEPS ------------------------------

static func quarterly_step(world: WorldState) -> void:
	if world == null:
		return
	ensure_world(world)
	# Clean up subject references to dead realms.
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		for sk: Variant in civ.subjects.keys():
			var sub_civ: CivilizationState = world.civ(int(str(sk)))
			if sub_civ == null or not sub_civ.alive:
				civ.subjects.erase(sk)
	for civ: CivilizationState in world.alive_civs():
		_sync_ruler(world, civ)
		_refresh_corruption(world, civ, false)
		_update_public_opinion(world, civ, false)
		_update_council_approval(world, civ, false)
		_refresh_military_targets(world, civ, false)
		update_diplomatic_influence(world, civ)
	_refresh_cultural_relations(world)
	var rng: RandomNumberGenerator = world.rng("statecraft")
	for ia: int in range(world.civs.size()):
		var a: CivilizationState = world.civs[ia]
		if not a.alive:
			continue
		if a.institutions.is_empty():
			ensure_civ(world, a)
		for ib: int in range(ia + 1, world.civs.size()):
			var b: CivilizationState = world.civs[ib]
			if not b.alive:
				continue
			if a.succession.is_empty() or b.succession.is_empty():
				ensure_civ(world, a)
				ensure_civ(world, b)
			_update_rivalries(world, a, b, rng)
			_consider_disputes(world, a, b, rng)
	check_economic_conflicts(world)
	_check_subject_ai(world, rng)


static func annual_step(world: WorldState) -> void:
	if world == null:
		return
	ensure_world(world)
	var rng: RandomNumberGenerator = world.rng("statecraft")
	var alive: Array[CivilizationState] = world.alive_civs()
	for civ: CivilizationState in alive:
		_sync_ruler(world, civ)
		_refresh_corruption(world, civ, false)
		_update_public_opinion(world, civ, false)
		_update_council_approval(world, civ, false)
		_refresh_military_targets(world, civ, false)
		if bool(civ.succession.get("disputed", false)):
			resolve_succession(world, civ)
		_check_council_petition(world, civ, rng)
		_check_corruption_scandal(world, civ, rng)
		_check_cultural_movement(world, civ, rng)
		_check_territorial_expansion(world, civ, rng)
	# Subjects pay tribute and test their loyalty.
	var seniors: Array[CivilizationState] = []
	for civ: CivilizationState in alive:
		if civ.subjects.size() > 0:
			seniors.append(civ)
	for senior: CivilizationState in seniors:
		if not senior.alive:
			continue
		for sk: Variant in senior.subjects.keys():
			var junior: CivilizationState = world.civ(int(str(sk)))
			if junior == null or not junior.alive or junior.overlord_id != senior.id:
				senior.subjects.erase(sk)
				continue
			var sub: Dictionary = senior.subjects[sk]
			annual_tribute(world, senior, junior, sub)
			senior.subjects[sk] = sub
			check_subject_loyalty(world, senior, junior)
	check_diplomatic_crisis(world)
	# Refresh effects so the annual snapshot reflects statecraft modifiers.
	for civ: CivilizationState in alive:
		Effects.refresh(civ)
