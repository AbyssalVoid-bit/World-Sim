class_name Effects
extends RefCounted
## Recomputes every civilization modifier from government, ruler, laws,
## technologies, culture, religion and social structure. Effects are additive
## fractions (0.1 = +10%).

static var _refresh_cache: Dictionary = {}

const TRACKED_KEYS: Array[String] = [
	"farm_output", "orchard_output", "livestock_output", "soil_recovery",
	"drought_resistance", "mine_output", "tools_output", "smelter_output",
	"timber_output", "industry_efficiency", "health", "plague_resistance",
	"education", "research_rate", "admin", "tax_efficiency", "stability",
	"legitimacy", "military", "expansion", "commerce", "trade_capacity",
	"sea_trade", "lower_satisfaction", "merchant_satisfaction",
	"scholar_satisfaction", "landowner_satisfaction", "building_discount",
	"infrastructure", "culture", "culture_spread", "migration",
	"forest_recovery", "food_reserve", "water_efficiency", "workforce",
	"storage", "order"
]


static func empty_mods() -> Dictionary:
	var out: Dictionary = {}
	for key: String in TRACKED_KEYS:
		out[key] = 0.0
	return out


static func _map_equal(a: Dictionary, b: Variant) -> bool:
	if typeof(b) != TYPE_DICTIONARY:
		return false
	var bd: Dictionary = b
	if a.size() != bd.size():
		return false
	for k: Variant in a:
		if not bd.has(k) or a[k] != bd[k]:
			return false
	return true


static func _ordered_map_equal(a: Dictionary, b: Variant, keys: Variant) -> bool:
	if typeof(b) != TYPE_DICTIONARY or typeof(keys) != TYPE_ARRAY:
		return false
	var bd: Dictionary = b
	var ks: Array = keys
	if a.size() != bd.size() or ks.size() != a.size():
		return false
	var i: int = 0
	for k: Variant in a:
		if k != ks[i] or not bd.has(k) or a[k] != bd[k]:
			return false
		i += 1
	return true


static func _list_equal(a: Variant, b: Variant) -> bool:
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		return false
	var aa: Array = a
	var bb: Array = b
	if aa.size() != bb.size():
		return false
	for i: int in range(aa.size()):
		if aa[i] != bb[i]:
			return false
	return true


static func _effect_cache_hit(civ: CivilizationState, e: Dictionary) -> bool:
	if int(e["data_version"]) != GameData.data_version:
		return false
	if civ.government != str(e["gov"]):
		return false
	if not _ordered_map_equal(civ.techs, e["techs"], e["techs_keys"]):
		return false
	if not _ordered_map_equal(civ.laws, e["laws"], e["laws_keys"]):
		return false
	if not _ordered_map_equal(civ.great_works, e["great_works"], e["great_works_keys"]):
		return false
	var ruler: NotablePerson = civ.ruler
	var rnull: bool = ruler == null
	if rnull != bool(e["ruler_null"]):
		return false
	if not rnull:
		if ruler.id != int(e["ruler_id"]) or not _list_equal(ruler.traits, e["ruler_traits"]) or not _map_equal(ruler.skills, e["ruler_skills"]):
			return false
	var recs: Array = e["notables"]
	var idx: int = 0
	var seen: Dictionary = {}
	for n: NotablePerson in civ.notables:
		if not n.alive or seen.has(n.id):
			continue
		if idx >= recs.size():
			return false
		var rec: Array = recs[idx]
		if n.id != int(rec[0]) or n.role != str(rec[1]) or not _map_equal(n.skills, rec[2]):
			return false
		seen[n.id] = true
		idx += 1
	return idx == recs.size()


static func _store_effect_snapshot(civ: CivilizationState, e: Dictionary) -> void:
	e["data_version"] = GameData.data_version
	e["gov"] = civ.government
	e["techs"] = civ.techs.duplicate()
	e["techs_keys"] = civ.techs.keys()
	e["laws"] = civ.laws.duplicate()
	e["laws_keys"] = civ.laws.keys()
	e["great_works"] = civ.great_works.duplicate()
	e["great_works_keys"] = civ.great_works.keys()
	var ruler: NotablePerson = civ.ruler
	e["ruler_null"] = ruler == null
	if ruler != null:
		e["ruler_id"] = ruler.id
		e["ruler_traits"] = ruler.traits.duplicate()
		e["ruler_skills"] = ruler.skills.duplicate()
	var recs: Array = []
	var seen: Dictionary = {}
	for n: NotablePerson in civ.notables:
		if not n.alive or seen.has(n.id):
			continue
		seen[n.id] = true
		recs.append([n.id, n.role, n.skills.duplicate()])
	e["notables"] = recs


static func refresh(civ: CivilizationState) -> Dictionary:
	if civ == null:
		return empty_mods()
	var inst: int = civ.get_instance_id()
	var hit: Variant = _refresh_cache.get(inst)
	if hit != null and _effect_cache_hit(civ, hit as Dictionary):
		var cached: Dictionary = (hit as Dictionary)["mods"]
		var copy: Dictionary = cached.duplicate()
		_apply_culture_mods(copy, civ)
		_apply_society_mods(copy, civ)
		_apply_faith_mods(copy, civ)
		_apply_statecraft_mods(copy, civ)
		if civ.stability < 0.3:
			copy["tax_efficiency"] = float(copy["tax_efficiency"]) - (0.3 - civ.stability) * 0.4
		if civ.war_exhaustion > 0.5:
			copy["stability"] = float(copy["stability"]) - (civ.war_exhaustion - 0.5) * 0.15
		civ.modifiers = copy
		return copy
	var mods: Dictionary = empty_mods()
	# Government structure.
	var gov: Dictionary = civ.government_def()
	_add_effects(mods, gov.get("modifiers", {}))
	# Technologies.
	for tid: String in civ.techs:
		if bool(civ.techs[tid]):
			var t: Dictionary = GameData.technologies.get(tid, {})
			_add_effects(mods, t.get("effects", {}))
	# Active laws.
	for lid: String in civ.laws:
		if bool(civ.laws[lid]):
			var law: Dictionary = GameData.laws.get(lid, {})
			_add_effects(mods, law.get("effects", {}))
	# Completed Great Works leave lasting improvements on the realm.
	for wid: String in civ.great_works:
		if bool(civ.great_works[wid]):
			var work: Dictionary = GameData.great_works.get(wid, {})
			_add_effects(mods, work.get("effects", {}))
	# Ruler traits and personal skills.
	if civ.ruler != null:
		for trait_id: String in civ.ruler.traits:
			var tr: Dictionary = GameData.leader_traits.get(trait_id, {})
			_add_effects(mods, tr.get("effects", {}))
		var statecraft: float = (civ.ruler.skill("statecraft") - 0.5) * 0.12
		var martial: float = (civ.ruler.skill("martial") - 0.5) * 0.12
		var learning: float = (civ.ruler.skill("learning") - 0.5) * 0.10
		var charm: float = (civ.ruler.skill("charm") - 0.5) * 0.08
		mods["admin"] += statecraft
		mods["tax_efficiency"] += statecraft * 0.6
		mods["military"] += martial
		mods["research_rate"] += learning
		mods["stability"] += charm
		mods["legitimacy"] += charm
	# Court scholars and merchants add small, characterful bonuses. Count each
	# notable once even if old-save or legacy roster data contains a duplicate.
	var seen_notables: Dictionary = {}
	for n: NotablePerson in civ.notables:
		if not n.alive:
			continue
		if seen_notables.has(n.id):
			continue
		seen_notables[n.id] = true
		if n.role == "scholar":
			mods["research_rate"] += (n.skill("learning") - 0.4) * 0.08
		elif n.role == "merchant":
			mods["commerce"] += (n.skill("statecraft") - 0.4) * 0.06
		elif n.role == "magistrate":
			mods["stability"] += (n.skill("statecraft") - 0.4) * 0.03
		elif n.role == "clergy":
			mods["legitimacy"] += (n.skill("learning") - 0.5) * 0.03
			mods["culture"] += (n.skill("charm") - 0.5) * 0.04
	# Living culture: values and openness shape learning, trade and cohesion.
	if _refresh_cache.size() > 512:
		_refresh_cache.clear()
	var entry: Dictionary = _refresh_cache.get(inst, {})
	_store_effect_snapshot(civ, entry)
	entry["mods"] = mods.duplicate()
	_refresh_cache[inst] = entry
	_apply_culture_mods(mods, civ)
	_apply_society_mods(mods, civ)
	_apply_faith_mods(mods, civ)
	_apply_statecraft_mods(mods, civ)
	if civ.stability < 0.3:
		mods["tax_efficiency"] -= (0.3 - civ.stability) * 0.4
	if civ.war_exhaustion > 0.5:
		mods["stability"] -= (civ.war_exhaustion - 0.5) * 0.15
	civ.modifiers = mods
	return mods


static func _apply_culture_mods(mods: Dictionary, civ: CivilizationState) -> void:
	if civ.culture_identity.is_empty():
		return
	var ident: Dictionary = civ.culture_identity
	var openness: float = clampf(float(ident.get("openness", 0.5)), 0.0, 1.0)
	mods["culture_spread"] += (openness - 0.5) * 0.35
	var values: Array = []
	if typeof(ident.get("values")) == TYPE_ARRAY:
		values = ident["values"] as Array
	if values.has("Learning") or values.has("Ingenuity") or values.has("Curiosity"):
		mods["research_rate"] += 0.04
		mods["education"] += 0.03
	if values.has("Enterprise") or values.has("Craft"):
		mods["commerce"] += 0.04
		mods["trade_capacity"] += 0.03
	if values.has("Order") or values.has("Harmony") or values.has("Stewardship"):
		mods["stability"] += 0.025
	if values.has("Resolve") or values.has("Endurance") or values.has("Courage"):
		mods["military"] += 0.03
	mods["culture"] += clampf(CultureSim.total_admixture(ident) * 0.22, 0.0, 0.10)


static func _apply_society_mods(mods: Dictionary, civ: CivilizationState) -> void:
	# Each society type carries its own institutions, power structure and
	# trade-offs. Profiles live in SocietySim.SOCIETY_PROFILES.
	var prof: Dictionary = SocietySim.profile_of(civ.society_type)
	_add_effects(mods, prof.get("modifiers", {}))
	mods["lower_satisfaction"] += clampf((civ.social_mobility - 0.35) * 0.06, -0.02, 0.03)


static func _apply_faith_mods(mods: Dictionary, civ: CivilizationState) -> void:
	if civ.religion_mix.is_empty():
		return
	var unity: float = clampf(ReligionSim.majority_share(civ), 0.0, 1.0)
	mods["stability"] += clampf((unity - 0.72) * 0.10, -0.045, 0.03)
	mods["lower_satisfaction"] += clampf((0.45 - civ.religious_tolerance) * 0.10, -0.02, 0.05)
	mods["research_rate"] += clampf((civ.religious_tolerance - 0.5) * 0.08, -0.04, 0.04)
	mods["legitimacy"] += clampf((civ.clergy_power - 0.25) * 0.08, -0.02, 0.05)
	mods["research_rate"] -= clampf(civ.clergy_power * 0.06, 0.0, 0.05)
	mods["culture"] += clampf(civ.religious_tolerance * 0.04, 0.0, 0.04)
	# An official faith and active temples strengthen the government's claim.
	if civ.state_religion_id >= 0 and civ.state_religion_id == civ.religion_id:
		mods["legitimacy"] += 0.008
	if civ.religious_tolerance > 0.55 and civ.religious_tension < 0.15:
		mods["stability"] += 0.005


static func _apply_statecraft_mods(mods: Dictionary, civ: CivilizationState) -> void:
	# Council confidence, public opinion and corruption shape legitimacy,
	# research and administrative honesty. Stability pressure from these forces
	# is applied through petitions, elections and scandals rather than here, so
	# the local economy stays driven by material conditions.
	if civ.council.is_empty():
		return
	var approval: float = clampf(float(civ.council.get("approval", 0.5)), 0.0, 1.0)
	var power: float = clampf(float(civ.council.get("power", 0.5)), 0.0, 1.0)
	var opinion: float = clampf(civ.public_opinion, 0.0, 1.0)
	# Positive confidence effects stay small so the material economy keeps its
	# original trajectory; corruption and foreign subjection carry real costs.
	mods["legitimacy"] = float(mods.get("legitimacy", 0.0)) + (approval - 0.50) * 0.10 * power + (opinion - 0.50) * 0.04 - civ.corruption * 0.07
	mods["research_rate"] = float(mods.get("research_rate", 0.0)) - civ.corruption * 0.10
	mods["tax_efficiency"] = float(mods.get("tax_efficiency", 0.0)) - civ.corruption * 0.10
	mods["admin"] = float(mods.get("admin", 0.0)) - civ.corruption * 0.08
	if bool(civ.succession.get("disputed", false)):
		mods["legitimacy"] = float(mods.get("legitimacy", 0.0)) - 0.025
	if civ.war_recovery > 0.0:
		mods["tax_efficiency"] = float(mods.get("tax_efficiency", 0.0)) - civ.war_recovery * 0.05
		mods["military"] = float(mods.get("military", 0.0)) - civ.war_recovery * 0.04
	if civ.overlord_id >= 0:
		mods["legitimacy"] = float(mods.get("legitimacy", 0.0)) - 0.02
		mods["tax_efficiency"] = float(mods.get("tax_efficiency", 0.0)) - civ.overlord_tribute_rate * 0.25


static func _add_effects(mods: Dictionary, effects: Variant) -> void:
	if typeof(effects) != TYPE_DICTIONARY:
		return
	for key: Variant in effects:
		var k: String = str(key)
		if not mods.has(k):
			mods[k] = 0.0
		mods[k] = float(mods[k]) + float(effects[key])


static func mod(civ: CivilizationState, key: String) -> float:
	if civ == null:
		return 0.0
	if civ.modifiers.is_empty():
		refresh(civ)
	return float(civ.modifiers.get(key, 0.0))


static func law_upkeep_pct(civ: CivilizationState) -> float:
	var pct: float = 0.0
	for lid: String in civ.laws:
		if bool(civ.laws[lid]):
			pct += float(GameData.laws.get(lid, {}).get("upkeep_pct", 0.0))
	return clampf(pct, 0.0, 0.45)


static func ai_bias(civ: CivilizationState, key: String) -> float:
	# Ruler traits add explicit weights for AI priorities.
	var total: float = 0.0
	if civ == null or civ.ruler == null:
		return total
	for trait_id: String in civ.ruler.traits:
		var ai: Dictionary = GameData.leader_traits.get(trait_id, {}).get("ai", {})
		total += float(ai.get(key, 0.0))
	return total


static func has_sea_trade(civ: CivilizationState) -> bool:
	return mod(civ, "sea_trade") >= 0.5


static func sea_trade_range(civ: CivilizationState) -> float:
	var level: float = mod(civ, "sea_trade")
	if level < 0.5:
		return 0.0
	return 16.0 if level < 1.5 else 26.0
