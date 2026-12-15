class_name Effects
extends RefCounted
## Recomputes every civilization modifier from government, ruler, laws, and
## technologies. All modifiers are additive fractions (0.1 = +10%).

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


static func refresh(civ: CivilizationState) -> Dictionary:
	var mods: Dictionary = empty_mods()
	if civ == null:
		return mods
	# Government structure
	var gov: Dictionary = civ.government_def()
	_add_effects(mods, gov.get("modifiers", {}))
	# Technologies
	for tid: String in civ.techs:
		if bool(civ.techs[tid]):
			var t: Dictionary = GameData.technologies.get(tid, {})
			_add_effects(mods, t.get("effects", {}))
	# Active laws
	for lid: String in civ.laws:
		if bool(civ.laws[lid]):
			var law: Dictionary = GameData.laws.get(lid, {})
			_add_effects(mods, law.get("effects", {}))
	# Completed Great Works leave lasting improvements on the realm.
	for wid: String in civ.great_works:
		if bool(civ.great_works[wid]):
			var work: Dictionary = GameData.great_works.get(wid, {})
			_add_effects(mods, work.get("effects", {}))
	# Ruler traits and personal skills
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
	# Court scholars and merchants add small, characterful bonuses.
	for n: NotablePerson in civ.notables:
		if not n.alive:
			continue
		if n.role == "scholar":
			mods["research_rate"] += (n.skill("learning") - 0.4) * 0.08
		elif n.role == "merchant":
			mods["commerce"] += (n.skill("statecraft") - 0.4) * 0.06
		elif n.role == "magistrate":
			mods["stability"] += (n.skill("statecraft") - 0.4) * 0.03
	if civ.stability < 0.3:
		mods["tax_efficiency"] -= (0.3 - civ.stability) * 0.4
	if civ.war_exhaustion > 0.5:
		mods["stability"] -= (civ.war_exhaustion - 0.5) * 0.15
	civ.modifiers = mods
	return mods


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
