class_name TechnologySim
extends RefCounted
## Research, technology discovery, knowledge diffusion, and world ages.

const AGE_NAMES: Array[String] = [
	"Age of First Hearths", "Age of Bronze & Letters", "Age of Iron & Codices",
	"Age of Sail & Scholars", "Age of Reason & Industry", "Age of Steam & Inquiry",
	"Age of Great Works"
]
const AGE_THRESHOLDS: Array[float] = [0.10, 0.28, 0.50, 0.72, 0.90]
# Numbers quoted in docs/REALISM.md. Refactored code reads these keys.
const RESEARCH: Dictionary = {
	"base": 0.4, "service_default": 0.35, "stability_base": 0.72, "stability_span": 0.28,
}
const DIFFUSION: Dictionary = {
	"trade": 1.0, "alliance": 0.8, "non_aggression": 0.25, "culture": 0.35, "open_borders": 0.3,
	"relation_mid": 0.5, "relation_floor": -50.0, "relation_cap": 100.0,
	"factor_base": 0.35, "factor_divisor": 140.0, "factor_min": 0.15, "factor_max": 0.95,
	"gain": 0.25, "every_ticks": 3,
}
const WORLD_AGE: Dictionary = {
	"final_works_per_realm": 2, "near_mastery_min_alive": 2, "within_one_tech": 1,
}
const EFFECT_LABELS: Dictionary = {
	"farm_output": "farm output", "orchard_output": "orchard output",
	"livestock_output": "livestock output", "soil_recovery": "soil recovery",
	"drought_resistance": "drought resistance", "mine_output": "mine output",
	"tools_output": "tool output", "smelter_output": "smelter output",
	"timber_output": "timber output", "industry_efficiency": "workshop efficiency",
	"health": "public health", "plague_resistance": "plague resistance",
	"education": "education", "research_rate": "research speed", "admin": "administration",
	"tax_efficiency": "tax efficiency", "stability": "stability",
	"legitimacy": "legitimacy", "military": "military strength",
	"expansion": "expansion", "commerce": "commerce", "trade_capacity": "trade reach",
	"culture": "cultural influence", "building_discount": "building costs",
	"infrastructure": "infrastructure", "culture_spread": "cultural spread",
	"migration": "migration", "forest_recovery": "forest recovery",
	"food_reserve": "food reserves", "water_efficiency": "water efficiency",
	"workforce": "workforce", "storage": "storage", "order": "public order",
	"scholar_satisfaction": "scholar contentment", "merchant_satisfaction": "merchant contentment",
	"landowner_satisfaction": "landowner contentment"
}


static func research_points_for(raw: float, stability: float, research_rate_mod: float) -> float:
	var r: Dictionary = RESEARCH
	var stability_factor: float = float(r["stability_base"]) + float(r["stability_span"]) * clampf(stability, 0.0, 1.0)
	return raw * (1.0 + research_rate_mod) * stability_factor


static func diffusion_contact_for(trade: bool, alliance: bool, non_aggression: bool, shared_culture: bool, open_borders: bool) -> float:
	var d: Dictionary = DIFFUSION
	var contact: float = 0.0
	if trade:
		contact += float(d["trade"])
	if alliance:
		contact += float(d["alliance"])
	if non_aggression:
		contact += float(d["non_aggression"])
	if shared_culture:
		contact += float(d["culture"])
	if open_borders:
		contact += float(d["open_borders"])
	return contact


static func diffusion_relation_for(relation_a: float, relation_b: float) -> float:
	var d: Dictionary = DIFFUSION
	return clampf((relation_a + relation_b) * float(d["relation_mid"]), float(d["relation_floor"]), float(d["relation_cap"]))


static func diffusion_factor_for(contact: float, relation: float) -> float:
	var d: Dictionary = DIFFUSION
	return contact * clampf(float(d["factor_base"]) + relation / float(d["factor_divisor"]), float(d["factor_min"]), float(d["factor_max"]))


static func diffusion_gain_for(contact: float, relation: float) -> float:
	return float(DIFFUSION["gain"]) * diffusion_factor_for(contact, relation)


static func age_index_for(progress: float) -> int:
	var new_idx: int = 0
	for i: int in range(AGE_THRESHOLDS.size()):
		if progress >= AGE_THRESHOLDS[i]:
			new_idx = i + 1
	return clampi(new_idx, 0, AGE_NAMES.size() - 1)


static func final_age_unlocked_for(alive_count: int, all_mastered: bool, any_mastered: bool, all_within_one: bool, total_works: int) -> bool:
	var w: Dictionary = WORLD_AGE
	var near_mastery: bool = alive_count >= int(w["near_mastery_min_alive"]) and any_mastered and all_within_one
	return (all_mastered or near_mastery) and total_works >= alive_count * int(w["final_works_per_realm"])


static func known_count(civ: CivilizationState) -> int:
	var n: int = 0
	if civ == null:
		return 0
	for tid: String in GameData.technologies:
		if civ.has_tech(tid):
			n += 1
	return n


static func is_fully_learned(civ: CivilizationState) -> bool:
	if civ == null or GameData.technologies.is_empty():
		return false
	for tid: String in GameData.technologies:
		if not civ.has_tech(tid):
			return false
	return true


static func record_mastery_event(world: WorldState, civ: CivilizationState, last_tech_event: int = 0, last_tech_name: String = "") -> int:
	if civ.mastery_event_id > 0:
		return civ.mastery_event_id
	var cap: SettlementState = world.settlement(civ.capital_id)
	var loc: String = cap.name if cap != null else civ.name
	var region_id: int = cap.region_id if cap != null else -1
	var cause_ids: Array[int] = []
	if last_tech_event > 0:
		cause_ids.append(last_tech_event)
	var causes: Array[String] = ["Every known field of study now has a school and a master in %s." % civ.name]
	if last_tech_event > 0:
		var final_name: String = last_tech_name if last_tech_name != "" else "its final discovery"
		causes.append("Mastery of %s completed the realm's grasp of all %d known sciences." % [final_name, GameData.technologies.size()])
	var eid: int = world.record_event("tech", "Scholars of %s master all known sciences" % civ.name,
		"With every field of study now taught in %s, the realm enters an age of mastery. Its academies can plan Great Works that will take years to finish and will change the realm for centuries." % civ.name,
		3, {"civ_ids": [civ.id], "settlement_id": cap.id if cap != null else -1, "region_id": region_id,
		"causes": causes, "cause_ids": cause_ids,
		"immediate": "Great Works are now open to %s. Research points will speed work on the realm's active Great Work." % civ.name,
		"location": loc, "icon": "sun"})
	civ.mastery_event_id = eid
	civ.log_decision("Mastered all known sciences — Great Works are now open to the realm.", world.year)
	if civ.ruler != null:
		civ.ruler.add_history("Year %d — Scholars mastered every known science." % world.year)
	return eid


static func available_techs(civ: CivilizationState) -> Array[String]:
	var out: Array[String] = []
	for tid: String in GameData.technologies:
		if civ.has_tech(tid):
			continue
		var prereqs: Array = GameData.technologies[tid].get("prereqs", [])
		var ok: bool = true
		for p: String in prereqs:
			if not civ.has_tech(p):
				ok = false
				break
		if ok:
			out.append(tid)
	return out


static func research_points(world: WorldState, civ: CivilizationState) -> float:
	var raw: float = float(RESEARCH["base"])
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s == null or s.civ_id != civ.id or s.population < 1.0:
			continue
		raw += float(s.services.get("research", float(RESEARCH["service_default"])))
	# Realms behind the learned leader catch up faster through shared craft and
	# borrowed teachers, so no small successor falls permanently behind.
	var own_techs: int = 0
	for tid: String in GameData.technologies:
		if civ.has_tech(tid):
			own_techs += 1
	var leader_techs: int = own_techs
	for other: CivilizationState in world.civs:
		if not other.alive or other.id == civ.id:
			continue
		var k: int = 0
		for tid2: String in GameData.technologies:
			if other.has_tech(tid2):
				k += 1
		leader_techs = maxi(leader_techs, k)
	var behind: int = maxi(0, leader_techs - own_techs)
	raw *= 1.10 * (1.0 + clampf(float(behind) * 0.10, 0.0, 1.0))
	# Stability and war affect how well scholars can work.
	return research_points_for(raw, civ.stability, civ.modifier("research_rate"))


static func share_kin_knowledge(world: WorldState, learner: CivilizationState, teacher: CivilizationState) -> int:
	# Breakaway successor states retain the parent realm's scholarly apparatus.
	# While the two are at peace, any discovery the parent has made and the
	# successor lacks crosses over instead of leaving a small late-born state
	# permanently outside the learned world.
	if learner == null or teacher == null or learner.id == teacher.id:
		return 0
	var gained: int = 0
	for tid: String in GameData.technologies:
		if teacher.has_tech(tid) and not learner.has_tech(tid):
			learner.techs[tid] = true
			learner.research.erase(tid)
			gained += 1
	if gained > 0:
		Effects.refresh(learner)
		if learner.research_focus != "" and learner.has_tech(learner.research_focus):
			learner.research_focus = ""
		if learner.research_focus == "" and available_techs(learner).is_empty():
			learner.research_focus = ""
		if is_fully_learned(learner) and learner.mastery_event_id == 0:
			record_mastery_event(world, learner)
	return gained


static func simulate_month(world: WorldState) -> void:
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		if civ.parent_civ_id >= 0:
			var kin: CivilizationState = world.civ(civ.parent_civ_id)
			if kin != null and kin.alive and not world.at_war(civ.id, kin.id):
				share_kin_knowledge(world, civ, kin)
		var available: Array[String] = available_techs(civ)
		if available.is_empty():
			civ.research_focus = ""
			continue
		if civ.research_focus == "" or not available.has(civ.research_focus):
			civ.research_focus = choose_research_focus(world, civ)
		var rp: float = research_points(world, civ)
		var focus: String = civ.research_focus
		if focus != "" and available.has(focus):
			civ.research[focus] = float(civ.research.get(focus, 0.0)) + rp
			_check_completion(world, civ, focus, "")
		# Knowledge diffuses through treaties and cultural contact (quarterly).
		if world.tick_count % int(DIFFUSION["every_ticks"]) == 0:
			_diffuse_knowledge(world, civ)


static func _check_completion(world: WorldState, civ: CivilizationState, tid: String, source_name: String) -> bool:
	if civ.has_tech(tid):
		return false
	var tdef: Dictionary = GameData.technologies.get(tid, {})
	var cost: float = float(tdef.get("cost", 100.0))
	if float(civ.research.get(tid, 0.0)) < cost:
		return false
	civ.techs[tid] = true
	civ.research.erase(tid)
	Effects.refresh(civ)
	var owner_settlements: Array[SettlementState] = world.civ_settlements(civ.id)
	var capital: SettlementState = world.settlement(civ.capital_id)
	var loc_region: int = capital.region_id if capital != null else (owner_settlements[0].region_id if not owner_settlements.is_empty() else -1)
	var loc_name: String = capital.name if capital != null else civ.name
	var summary: String = effects_summary(tdef.get("effects", {}))
	var unlocks: Array = tdef.get("unlocks", [])
	var unlock_text: String = ""
	if not unlocks.is_empty():
		var names: Array[String] = []
		for bid: String in unlocks:
			names.append(GameData.building_name(bid))
		unlock_text = " New works unlocked: %s." % ", ".join(names)
	var completion_event: int = 0
	if source_name != "":
		completion_event = world.record_event("tech", "Knowledge of %s reaches %s" % [str(tdef.get("name", tid)), civ.name],
			"Merchants and scholars carried the art of %s from %s to %s." % [str(tdef.get("name", tid)).to_lower(), source_name, civ.name],
			1, {"region_id": loc_region, "settlement_id": capital.id if capital != null else -1,
			"civ_ids": [civ.id], "causes": ["Trade and travel carried new techniques across borders."],
			"immediate": summary + ".", "location": loc_name, "icon": "book"})
	else:
		var causes: Array[String] = ["Years of study and experiment, supported by %d research points a month." % int(round(research_points(world, civ)))]
		if civ.ruler != null and civ.ruler.traits.has("scholarly"):
			causes.append("The scholarly ruler %s took a personal interest in the work." % civ.ruler.name)
		var cause_ids: Array[int] = []
		if not owner_settlements.is_empty():
			var lib: SettlementState = owner_settlements[0]
			if lib.has_building("library") or lib.has_building("school"):
				causes.append("Schools and libraries in %s gave the idea a home." % lib.name)
		completion_event = world.record_event("tech", "Scholars of %s master %s" % [civ.name, str(tdef.get("name", tid))],
			"%s has discovered %s. %s" % [civ.name, str(tdef.get("name", tid)), str(tdef.get("description", ""))],
			2, {"region_id": loc_region, "settlement_id": capital.id if capital != null else -1,
			"civ_ids": [civ.id], "causes": causes, "cause_ids": cause_ids,
			"immediate": "%s.%s" % [summary, unlock_text], "location": loc_name, "icon": "book"})
	world.first_buildings["tech_" + tid] = true
	# Choose the next focus automatically; the player may override it later.
	var remaining: Array[String] = available_techs(civ)
	if not remaining.is_empty():
		civ.research_focus = choose_research_focus(world, civ)
	else:
		civ.research_focus = ""
	if is_fully_learned(civ) and civ.mastery_event_id == 0:
		record_mastery_event(world, civ, completion_event, GameData.tech_name(tid))
	update_world_era(world, true)
	if civ.ruler != null:
		civ.ruler.add_history("Year %d — Scholars mastered %s." % [world.year, str(tdef.get("name", tid))])
	return true


static func _diffuse_knowledge(world: WorldState, learner: CivilizationState) -> void:
	for other: CivilizationState in world.civs:
		if other.id == learner.id or not other.alive:
			continue
		if world.at_war(learner.id, other.id):
			continue
		var trade: bool = learner.treaty_with(other.id, "trade") and other.treaty_with(learner.id, "trade")
		var alliance: bool = learner.treaty_with(other.id, "alliance") or other.treaty_with(learner.id, "alliance")
		var non_aggression: bool = learner.treaty_with(other.id, "non_aggression") and other.treaty_with(learner.id, "non_aggression")
		var shared_culture: bool = learner.culture_id == other.culture_id or learner.language_family == other.language_family
		var open_borders: bool = learner.has_law("open_borders") or other.has_law("open_borders")
		var contact: float = diffusion_contact_for(trade, alliance, non_aggression, shared_culture, open_borders)
		if contact <= 0.0:
			continue
		var relation: float = diffusion_relation_for(learner.relation_with(other.id), other.relation_with(learner.id))
		var factor: float = diffusion_factor_for(contact, relation)
		for tid: String in other.techs:
			if not bool(other.techs[tid]) or learner.has_tech(tid):
				continue
			# Only diffuses if the learner has the prerequisites.
			var prereqs: Array = GameData.technologies.get(tid, {}).get("prereqs", [])
			var ok: bool = true
			for p: String in prereqs:
				if not learner.has_tech(p):
					ok = false
					break
			if not ok:
				continue
			learner.research[tid] = float(learner.research.get(tid, 0.0)) + float(DIFFUSION["gain"]) * factor
			_check_completion(world, learner, tid, other.name)


static func effects_summary(effects: Dictionary) -> String:
	var parts: Array[String] = []
	for key: String in effects:
		var v: float = float(effects[key])
		if key == "sea_trade":
			parts.append("opens sea lanes")
			continue
		if key == "building_discount":
			var pct: int = int(round(absf(v) * 100.0))
			parts.append(("−%d%% building costs" if v >= 0.0 else "+%d%% building costs") % pct)
			continue
		var label: String = str(EFFECT_LABELS.get(key, key.replace("_", " ")))
		if absf(v) < 1.0 and key in ["research_rate", "farm_output", "orchard_output", "livestock_output", "soil_recovery", "drought_resistance", "mine_output", "tools_output", "smelter_output", "timber_output", "industry_efficiency", "health", "plague_resistance", "education", "tax_efficiency", "stability", "legitimacy", "military", "expansion", "commerce", "trade_capacity", "culture", "building_discount", "infrastructure", "culture_spread", "migration", "forest_recovery", "food_reserve", "water_efficiency", "workforce", "storage", "lower_satisfaction", "merchant_satisfaction", "scholar_satisfaction", "landowner_satisfaction"]:
			var sign_txt: String = "+" if v >= 0.0 else "−"
			parts.append("%s%d%% %s" % [sign_txt, int(round(absf(v) * 100.0)), label])
		else:
			var sign_txt2: String = "+" if v >= 0.0 else "−"
			parts.append("%s%s %s" % [sign_txt2, str(snappedf(absf(v), 0.01)), label])
	return ", ".join(parts)


static func choose_research_focus(world: WorldState, civ: CivilizationState) -> String:
	var available: Array[String] = available_techs(civ)
	if available.is_empty():
		return ""
	var rng: RandomNumberGenerator = world.rng("technology")
	var at_war: bool = ConflictSim.civ_at_war(world, civ.id)
	var food_need: float = clampf(0.9 - civ.food_security, 0.0, 0.8)
	var health_need: float = 0.0
	var pop_total: float = 0.0
	var health_sum: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			health_sum += float(s.services.get("health", 0.5))
			pop_total += s.population
	if pop_total > 0.0:
		health_need = clampf(0.55 - health_sum / float(maxi(1, civ.settlement_ids.size())), 0.0, 0.5)
	var best: String = available[0]
	var best_score: float = -9999.0
	for tid: String in available:
		var tdef: Dictionary = GameData.technologies[tid]
		var score: float = 1.0 - float(tdef.get("cost", 100.0)) * 0.0010 + float(tdef.get("era", 1)) * 0.08
		score += rng.randf_range(-0.25, 0.25)
		for ek: String in tdef.get("effects", {}):
			var v: float = float(tdef["effects"][ek])
			match ek:
				"farm_output", "livestock_output", "soil_recovery", "drought_resistance", "food_reserve":
					score += v * (1.0 + food_need * 4.0) * 1.6
				"research_rate", "education":
					score += v * (1.2 + float(civ.personality.get("scholarly", 0.5)) * 2.2)
				"commerce", "trade_capacity", "tax_efficiency":
					score += v * (0.9 + (1.0 - civ.treasury / 300.0) * 0.6 + float(civ.personality.get("industrious", 0.5)) * 1.2)
				"military":
					score += v * (0.6 + (1.5 if at_war else 0.0) + float(civ.personality.get("martial", 0.5)) * 1.6)
				"health", "plague_resistance":
					score += v * (1.0 + health_need * 5.0)
				"admin", "stability", "legitimacy":
					score += v * (1.3 + clampf(0.65 - civ.stability, 0.0, 0.5) * 4.0) + (0.12 if v > 0.0 else 0.0)
				"sea_trade":
					score += 0.35 + float(civ.personality.get("diplomatic", 0.5)) * 0.25
				"industry_efficiency", "mine_output", "tools_output", "smelter_output":
					score += v * (1.1 + float(civ.personality.get("industrious", 0.5)) * 1.4)
				"mine_output":
					score += 0.0
				"building_discount":
					score += v * 1.3
				"culture":
					score += v * (0.7 + float(civ.personality.get("piety", 0.5)) * 1.2)
				_:
					score += v * 0.7
		# Ruler biases.
		score += Effects.ai_bias(civ, "research") * (0.8 if tid in ["writing", "scholasticism", "astronomy", "printing_press", "scientific_method", "enlightenment"] else 0.15)
		score += Effects.ai_bias(civ, "science") * (0.6 if str(tdef.get("category", "")) == "Science" else 0.08)
		score += Effects.ai_bias(civ, "wealth") * (0.6 if str(tdef.get("category", "")) == "Commerce" else 0.05)
		score += Effects.ai_bias(civ, "culture") * (0.55 if str(tdef.get("category", "")) == "Education" else 0.05)
		score += Effects.ai_bias(civ, "military") * (0.45 if str(tdef.get("category", "")) == "Metallurgy" else 0.03)
		if score > best_score:
			best_score = score
			best = tid
	return best


static func update_world_era(world: WorldState, log_event: bool = true) -> void:
	var alive: Array[CivilizationState] = world.alive_civs()
	if alive.is_empty():
		return
	var total_techs: int = maxi(1, GameData.technologies.size())
	var known: float = 0.0
	var total_works: int = 0
	var all_mastered: bool = true
	var any_mastered: bool = false
	var all_within_one: bool = true
	for c: CivilizationState in alive:
		known += float(c.techs.size())
		var wcount: int = 0
		for wid: String in c.great_works:
			if bool(c.great_works[wid]) and GameData.great_works.has(wid):
				wcount += 1
		total_works += wcount
		var kc: int = 0
		for tid: String in GameData.technologies:
			if c.has_tech(tid):
				kc += 1
		if kc >= total_techs:
			any_mastered = true
		else:
			all_mastered = false
			if kc < total_techs - int(WORLD_AGE["within_one_tech"]):
				all_within_one = false
	var progress: float = known / float(alive.size() * total_techs)
	var new_idx: int = age_index_for(progress)
	# The final age opens when every living realm has mastered all sciences and
	# the living realms have completed at least two Great Works per realm between
	# them. After late civil wars a small successor state can trail by a single
	# science while the rest of the learned world has mastered everything; if at
	# least two realms exist, one is fully learned, every other realm is within
	# one science, and the Great Works threshold is met, the age still opens.
	if final_age_unlocked_for(alive.size(), all_mastered, any_mastered, all_within_one, total_works):
		new_idx = AGE_NAMES.size() - 1
	if new_idx != world.era_index:
		var old_name: String = world.era_name
		world.era_index = new_idx
		world.era_name = AGE_NAMES[new_idx]
		if log_event and new_idx > 0:
			var era_cause: String = "Living civilizations have mastered %d of the world's %d known arts and sciences between them." % [int(round(known)), total_techs]
			var era_next: String = "New tools, ideas, and institutions are spreading across the world."
			if new_idx == AGE_NAMES.size() - 1:
				if all_mastered:
					era_cause = "Every living realm has mastered all known sciences and completed %d Great Works between them." % total_works
				else:
					era_cause = "The learned realms have mastered every known science, every other living realm stands within one discovery of mastery, and they have completed %d Great Works between them." % total_works
				era_next = "Grand public works now reshape trade, health, learning, and the power of the state."
			world.record_event("culture", "The world enters the %s" % world.era_name,
				"The shared learning of the world's civilizations has crossed a new threshold. Scholars now speak of the %s, leaving behind the %s." % [world.era_name, old_name],
				3, {"civ_ids": [], "causes": [era_cause],
				"immediate": era_next, "location": "Known World", "icon": "sun"})
	else:
		world.era_name = AGE_NAMES[new_idx]
	# Keep it fresh even if only the index was loaded from an older save.
	world.era_index = new_idx
