class_name CivilizationState
extends RefCounted
## A political community with its own government, ruler, economy, technology,
## culture, factions and diplomatic ties.

var id: int = 0
var name: String = ""
var adjective: String = ""
var color_hex: String = "#C9A45C"
var culture_id: String = ""
var culture_name: String = ""
var culture_traditions: Array[String] = []
var culture_architecture: String = ""
var language_family: String = ""
var culture_influence: float = 10.0
var government: String = "monarchy"
var alive: bool = true
var capital_id: int = -1
var founded_year: int = 1
var settlement_ids: Array[int] = []
var treasury: float = 180.0
var tax_rate: float = 0.18
var stability: float = 0.6
var legitimacy: float = 0.62
var admin_capacity: float = 2.0
var military: float = 16.0
var war_exhaustion: float = 0.0
var prestige: float = 5.0
var avg_satisfaction: float = 0.55
var ruler: NotablePerson = null
var notables: Array[NotablePerson] = []
var techs: Dictionary = {}
var research: Dictionary = {}
var research_focus: String = ""
var mastery_event_id: int = 0
var great_works: Dictionary = {}
var active_great_work: String = ""
var great_work_tradition: String = ""
var great_work_progress: float = 0.0
var great_work_start_event: int = 0
var last_great_work_event: int = 0
# True once monuments for this realm's completed Great Works have been placed
# (or there were none to backfill). Legacy saves backfill once on load.
var monuments_placed: bool = false
var laws: Dictionary = {}
var law_cooldowns: Dictionary = {}
var modifiers: Dictionary = {}
var relations: Dictionary = {}
var relation_reasons: Dictionary = {}
var goodwill: Dictionary = {}
var treaties: Dictionary = {}
var embargoes: Array[int] = []
var truces: Dictionary = {}
var classes: Dictionary = {}
var class_satisfaction: Dictionary = {}
var factions: Dictionary = {}
var unrest: float = 0.0
var crisis_months: int = 0
var personality: Dictionary = {"expansive": 0.5, "martial": 0.5, "industrious": 0.5, "scholarly": 0.5, "diplomatic": 0.5, "piety": 0.5, "risk": 0.5}
var history: Array[Dictionary] = []
var decision_log: Array[String] = []
var last_decision: String = ""
var goals: Array[String] = []
# Crown ambition of the ruling monarch (added with backward-compatible defaults).
var ambition_id: String = ""
var ambition_ruler_id: int = -1
var ambition_start_year: int = 0
var ambition_start_value: float = 0.0
var ambition_target_value: float = 0.0
var ambition_progress: float = 0.0
var ambition_done: bool = false
var ambition_done_year: int = 0
var ambition_event_id: int = 0
var ambition_done_event_id: int = 0
var last_tax_income: float = 0.0
var last_expenses: float = 0.0
var last_tariff_income: float = 0.0
var tariff_rate: float = 0.04
var military_supply: float = 1.0
var economic_output: float = 0.0
var gini: float = 0.0
var poverty_rate: float = 0.0
var food_security: float = 1.0
var last_building_year: int = -99
var last_found_year: int = -99
var reform_cooldown: int = 0
var war_cooldown: int = 0
var generated_names: Dictionary = {}
# Deep civilization simulation fields (added with backward-compatible defaults).
var culture_identity: Dictionary = {}
var religion_id: int = -1
var denomination_id: int = 0
var religion_mix: Dictionary = {}
var state_religion_id: int = -1
var religious_tolerance: float = 0.5
var secularism: float = 0.0
var clergy_power: float = 0.25
var religious_tension: float = 0.0
var society_type: String = ""
var social_mobility: float = 0.35
var class_wealth: Dictionary = {}
var next_election_year: int = -1
var last_coup_year: int = -999
var last_constitutional_year: int = -999
# Breakaway / autonomy fields (added with backward-compatible defaults).
var is_rebel: bool = false
var parent_civ_id: int = -1
var revolt_cause: String = ""
var autonomy_level: float = 0.0
var autonomy_regions: Array[int] = []
var rebellion_cooldown_year: int = -999
var last_revolt_id: int = -1
# Statecraft fields (councils, opinion, succession, diplomacy, military readiness).
var council: Dictionary = {}
var institutions: Dictionary = {}
var corruption: float = 0.08
var public_opinion: float = 0.55
var opinion_issues: Dictionary = {}
var succession: Dictionary = {}
var diplomatic_influence: float = 10.0
var subjects: Dictionary = {}
var overlord_id: int = -1
var subject_type: String = ""
var overlord_tribute_rate: float = 0.0
var rivalries: Dictionary = {}
var territorial_disputes: Dictionary = {}
var cultural_relations: Dictionary = {}
var military_doctrine: String = ""
var recruitment_policy: String = ""
var military_training: float = 0.35
var military_equipment: float = 0.35
var military_command: float = 0.35
var military_defense: float = 0.35
var war_recovery: float = 0.0
var reconstruction_months: int = 0
var reconstruction_total: int = 0


func has_tech(tid: String) -> bool:
	return bool(techs.get(tid, false))


func has_law(lid: String) -> bool:
	return bool(laws.get(lid, false))


func government_def() -> Dictionary:
	return GameData.governments.get(government, {})


func ruler_title() -> String:
	return str(government_def().get("ruler_title", "Ruler"))


func color() -> Color:
	return Color(color_hex)


func modifier(key: String, default_value: float = 0.0) -> float:
	return float(modifiers.get(key, default_value))


func treaty_with(other_id: int, kind: String) -> bool:
	var key: String = str(other_id)
	if not treaties.has(key):
		return false
	return bool(treaties[key].get(kind, false))


func relation_with(other_id: int) -> float:
	return float(relations.get(str(other_id), 0.0))


func add_history(entry: Dictionary) -> void:
	history.append(entry)
	if history.size() > 400:
		# Keep every year early on, then thin oldest half gently.
		var kept: Array[Dictionary] = []
		for i: int in range(history.size()):
			if i % 2 == 0 or i >= history.size() - 120:
				kept.append(history[i])
		history = kept


func log_decision(text: String, year: int) -> void:
	last_decision = text
	decision_log.append("Year %d — %s" % [year, text])
	if decision_log.size() > 8:
		decision_log.pop_front()


func to_dict() -> Dictionary:
	var notable_list: Array = []
	for n: NotablePerson in notables:
		notable_list.append(n.to_dict())
	return {
		"id": id, "name": name, "adjective": adjective, "color_hex": color_hex,
		"culture_id": culture_id, "culture_name": culture_name,
		"culture_traditions": culture_traditions.duplicate(),
		"culture_architecture": culture_architecture, "language_family": language_family,
		"culture_influence": culture_influence, "government": government, "alive": alive,
		"capital_id": capital_id, "founded_year": founded_year,
		"settlement_ids": settlement_ids.duplicate(), "treasury": treasury,
		"tax_rate": tax_rate, "stability": stability, "legitimacy": legitimacy,
		"admin_capacity": admin_capacity, "military": military,
		"war_exhaustion": war_exhaustion, "prestige": prestige,
		"avg_satisfaction": avg_satisfaction,
		"ruler": ruler.to_dict() if ruler != null else null, "notables": notable_list,
		"techs": techs.duplicate(true), "research": research.duplicate(true),
		"research_focus": research_focus, "mastery_event_id": mastery_event_id,
		"great_works": great_works.duplicate(true), "active_great_work": active_great_work,
		"great_work_tradition": great_work_tradition,
		"great_work_progress": great_work_progress, "great_work_start_event": great_work_start_event,
		"last_great_work_event": last_great_work_event, "monuments_placed": monuments_placed,
		"laws": laws.duplicate(true),
		"law_cooldowns": law_cooldowns.duplicate(true), "modifiers": modifiers.duplicate(true),
		"relations": relations.duplicate(true), "relation_reasons": relation_reasons.duplicate(true),
		"goodwill": goodwill.duplicate(true),
		"treaties": treaties.duplicate(true), "embargoes": embargoes.duplicate(),
		"truces": truces.duplicate(true), "classes": classes.duplicate(true),
		"class_satisfaction": class_satisfaction.duplicate(true),
		"factions": factions.duplicate(true), "unrest": unrest,
		"crisis_months": crisis_months, "personality": personality.duplicate(true),
		"history": history.duplicate(true), "decision_log": decision_log.duplicate(),
		"last_decision": last_decision, "goals": goals.duplicate(),
		"ambition_id": ambition_id, "ambition_ruler_id": ambition_ruler_id,
		"ambition_start_year": ambition_start_year, "ambition_start_value": ambition_start_value,
		"ambition_target_value": ambition_target_value, "ambition_progress": ambition_progress,
		"ambition_done": ambition_done, "ambition_done_year": ambition_done_year,
		"ambition_event_id": ambition_event_id, "ambition_done_event_id": ambition_done_event_id,
		"last_tax_income": last_tax_income, "last_expenses": last_expenses,
		"last_tariff_income": last_tariff_income, "tariff_rate": tariff_rate,
		"military_supply": military_supply, "economic_output": economic_output,
		"gini": gini, "poverty_rate": poverty_rate,
		"food_security": food_security, "last_building_year": last_building_year,
		"last_found_year": last_found_year,
		"reform_cooldown": reform_cooldown, "war_cooldown": war_cooldown,
		"generated_names": generated_names.duplicate(true),
		"culture_identity": culture_identity.duplicate(true), "religion_id": religion_id,
		"denomination_id": denomination_id, "religion_mix": religion_mix.duplicate(true),
		"state_religion_id": state_religion_id, "religious_tolerance": religious_tolerance,
		"secularism": secularism, "clergy_power": clergy_power,
		"religious_tension": religious_tension, "society_type": society_type,
		"social_mobility": social_mobility, "class_wealth": class_wealth.duplicate(true),
		"next_election_year": next_election_year, "last_coup_year": last_coup_year,
		"last_constitutional_year": last_constitutional_year,
		"is_rebel": is_rebel, "parent_civ_id": parent_civ_id,
		"revolt_cause": revolt_cause, "autonomy_level": autonomy_level,
		"autonomy_regions": autonomy_regions.duplicate(),
		"rebellion_cooldown_year": rebellion_cooldown_year,
		"last_revolt_id": last_revolt_id,
		"council": council.duplicate(true), "institutions": institutions.duplicate(true),
		"corruption": corruption, "public_opinion": public_opinion,
		"opinion_issues": opinion_issues.duplicate(true), "succession": succession.duplicate(true),
		"diplomatic_influence": diplomatic_influence, "subjects": subjects.duplicate(true),
		"overlord_id": overlord_id, "subject_type": subject_type,
		"overlord_tribute_rate": overlord_tribute_rate,
		"rivalries": rivalries.duplicate(true), "territorial_disputes": territorial_disputes.duplicate(true),
		"cultural_relations": cultural_relations.duplicate(true),
		"military_doctrine": military_doctrine, "recruitment_policy": recruitment_policy,
		"military_training": military_training, "military_equipment": military_equipment,
		"military_command": military_command, "military_defense": military_defense,
		"war_recovery": war_recovery, "reconstruction_months": reconstruction_months,
		"reconstruction_total": reconstruction_total
	}


static func from_dict(d: Dictionary, notable_lookup: Dictionary = {}) -> CivilizationState:
	var c: CivilizationState = CivilizationState.new()
	c.id = int(d.get("id", 0))
	c.name = str(d.get("name", "Unnamed"))
	c.adjective = str(d.get("adjective", ""))
	c.color_hex = str(d.get("color_hex", "#C9A45C"))
	c.culture_id = str(d.get("culture_id", ""))
	c.culture_name = str(d.get("culture_name", ""))
	c.culture_traditions.clear()
	for t: Variant in d.get("culture_traditions", []):
		c.culture_traditions.append(str(t))
	c.culture_architecture = str(d.get("culture_architecture", ""))
	c.language_family = str(d.get("language_family", ""))
	c.culture_influence = float(d.get("culture_influence", 10.0))
	c.government = str(d.get("government", "monarchy"))
	c.alive = bool(d.get("alive", true))
	c.capital_id = int(d.get("capital_id", -1))
	c.founded_year = int(d.get("founded_year", 1))
	c.settlement_ids.clear()
	for sid: Variant in d.get("settlement_ids", []):
		c.settlement_ids.append(int(sid))
	c.treasury = float(d.get("treasury", 0.0))
	c.tax_rate = float(d.get("tax_rate", 0.18))
	c.stability = float(d.get("stability", 0.5))
	c.legitimacy = float(d.get("legitimacy", 0.5))
	c.admin_capacity = float(d.get("admin_capacity", 2.0))
	c.military = float(d.get("military", 0.0))
	c.war_exhaustion = float(d.get("war_exhaustion", 0.0))
	c.prestige = float(d.get("prestige", 0.0))
	c.avg_satisfaction = float(d.get("avg_satisfaction", 0.5))
	if typeof(d.get("ruler")) == TYPE_DICTIONARY:
		c.ruler = NotablePerson.from_dict(d["ruler"])
	else:
		c.ruler = null
	c.notables.clear()
	for n: Variant in d.get("notables", []):
		if typeof(n) == TYPE_DICTIONARY:
			var nd: Dictionary = n
			# Keep the ruler and their court entry as one shared object, matching a
			# live world (otherwise a ruler who also sits in notables ages twice per
			# year in memory but only once after a save is loaded).
			if c.ruler != null and int(nd.get("id", -2)) == c.ruler.id:
				c.notables.append(c.ruler)
			else:
				c.notables.append(NotablePerson.from_dict(nd))
	c.techs = {}
	for k: Variant in d.get("techs", {}):
		c.techs[str(k)] = bool(d["techs"][k])
	c.research = _float_dict(d.get("research", {}))
	c.research_focus = str(d.get("research_focus", ""))
	c.mastery_event_id = int(d.get("mastery_event_id", 0))
	c.great_works = {}
	var raw_works: Variant = d.get("great_works", {})
	if typeof(raw_works) == TYPE_DICTIONARY:
		for wk: Variant in raw_works:
			if bool(raw_works[wk]):
				c.great_works[str(wk)] = true
	c.active_great_work = str(d.get("active_great_work", ""))
	c.great_work_tradition = str(d.get("great_work_tradition", ""))
	if c.great_work_tradition != "" and not GameData.GREAT_WORK_BRANCHES.has(c.great_work_tradition):
		c.great_work_tradition = ""
	c.great_work_progress = maxf(0.0, float(d.get("great_work_progress", 0.0)))
	c.great_work_start_event = int(d.get("great_work_start_event", 0))
	c.last_great_work_event = int(d.get("last_great_work_event", 0))
	c.monuments_placed = bool(d.get("monuments_placed", false))
	c.laws = {}
	for k: Variant in d.get("laws", {}):
		c.laws[str(k)] = bool(d["laws"][k])
	c.law_cooldowns = _float_dict(d.get("law_cooldowns", {}))
	c.modifiers = _float_dict(d.get("modifiers", {}))
	c.relations = _float_dict(d.get("relations", {}))
	c.goodwill = _float_dict(d.get("goodwill", {}))
	c.relation_reasons = {}
	for k: Variant in d.get("relation_reasons", {}):
		var arr: Array[String] = []
		for s: Variant in d["relation_reasons"][k]:
			arr.append(str(s))
		c.relation_reasons[str(k)] = arr
	c.treaties = {}
	for k: Variant in d.get("treaties", {}):
		var t: Dictionary = {}
		var src: Dictionary = d["treaties"][k]
		for kind: Variant in src:
			t[str(kind)] = bool(src[kind])
		c.treaties[str(k)] = t
	c.embargoes.clear()
	for e: Variant in d.get("embargoes", []):
		c.embargoes.append(int(e))
	c.truces = _float_dict(d.get("truces", {}))
	c.classes = _float_dict(d.get("classes", {}))
	c.class_satisfaction = _float_dict(d.get("class_satisfaction", {}))
	c.factions = {}
	for k: Variant in d.get("factions", {}):
		var raw_f: Variant = d["factions"][k]
		if typeof(raw_f) != TYPE_DICTIONARY:
			continue
		# Faction entries mix numbers (power, loyalty) with text (interest).
		c.factions[str(k)] = {
			"power": float(raw_f.get("power", 0.0)),
			"loyalty": float(raw_f.get("loyalty", 0.5)),
			"interest": str(raw_f.get("interest", ""))
		}
	c.unrest = float(d.get("unrest", 0.0))
	c.crisis_months = int(d.get("crisis_months", 0))
	c.personality = _float_dict(d.get("personality", {}))
	for key: String in ["expansive", "martial", "industrious", "scholarly", "diplomatic", "piety", "risk"]:
		if not c.personality.has(key):
			c.personality[key] = 0.5
	c.history.clear()
	for h: Variant in d.get("history", []):
		if typeof(h) == TYPE_DICTIONARY:
			var e: Dictionary = {}
			for hk: Variant in h:
				var hv: Variant = h[hk]
				if typeof(hv) == TYPE_STRING:
					e[str(hk)] = str(hv)
				else:
					e[str(hk)] = float(hv)
			c.history.append(e)
	c.decision_log.clear()
	for s: Variant in d.get("decision_log", []):
		c.decision_log.append(str(s))
	c.last_decision = str(d.get("last_decision", ""))
	c.ambition_id = str(d.get("ambition_id", ""))
	c.ambition_ruler_id = int(d.get("ambition_ruler_id", -1))
	c.ambition_start_year = int(d.get("ambition_start_year", 0))
	c.ambition_start_value = float(d.get("ambition_start_value", 0.0))
	c.ambition_target_value = float(d.get("ambition_target_value", 0.0))
	c.ambition_progress = float(d.get("ambition_progress", 0.0))
	c.ambition_done = bool(d.get("ambition_done", false))
	c.ambition_done_year = int(d.get("ambition_done_year", 0))
	c.ambition_event_id = int(d.get("ambition_event_id", 0))
	c.ambition_done_event_id = int(d.get("ambition_done_event_id", 0))
	c.goals.clear()
	for g: Variant in d.get("goals", []):
		c.goals.append(str(g))
	c.last_tax_income = float(d.get("last_tax_income", 0.0))
	c.last_expenses = float(d.get("last_expenses", 0.0))
	c.last_tariff_income = float(d.get("last_tariff_income", 0.0))
	c.tariff_rate = float(d.get("tariff_rate", 0.04))
	c.military_supply = float(d.get("military_supply", 1.0))
	c.economic_output = float(d.get("economic_output", 0.0))
	c.gini = float(d.get("gini", 0.0))
	c.poverty_rate = float(d.get("poverty_rate", 0.0))
	c.food_security = float(d.get("food_security", 1.0))
	c.last_building_year = int(d.get("last_building_year", -99))
	c.last_found_year = int(d.get("last_found_year", -99))
	c.reform_cooldown = int(d.get("reform_cooldown", 0))
	c.war_cooldown = int(d.get("war_cooldown", 0))
	c.generated_names = {}
	for k: Variant in d.get("generated_names", {}):
		c.generated_names[str(k)] = str(d["generated_names"][k])
	c.culture_identity = {}
	var raw_ident: Variant = d.get("culture_identity", {})
	if typeof(raw_ident) == TYPE_DICTIONARY:
		c.culture_identity = (raw_ident as Dictionary).duplicate(true)
	c.religion_id = int(d.get("religion_id", -1))
	c.denomination_id = int(d.get("denomination_id", 0))
	c.religion_mix = _float_dict(d.get("religion_mix", {}))
	c.state_religion_id = int(d.get("state_religion_id", -1))
	c.religious_tolerance = float(d.get("religious_tolerance", 0.5))
	c.secularism = float(d.get("secularism", 0.0))
	c.clergy_power = float(d.get("clergy_power", 0.25))
	c.religious_tension = float(d.get("religious_tension", 0.0))
	c.society_type = str(d.get("society_type", ""))
	c.social_mobility = float(d.get("social_mobility", 0.35))
	c.class_wealth = _float_dict(d.get("class_wealth", {}))
	c.next_election_year = int(d.get("next_election_year", -1))
	c.last_coup_year = int(d.get("last_coup_year", -999))
	c.last_constitutional_year = int(d.get("last_constitutional_year", -999))
	c.is_rebel = bool(d.get("is_rebel", false))
	c.parent_civ_id = int(d.get("parent_civ_id", -1))
	c.revolt_cause = str(d.get("revolt_cause", ""))
	c.autonomy_level = float(d.get("autonomy_level", 0.0))
	c.autonomy_regions.clear()
	for arid: Variant in d.get("autonomy_regions", []):
		c.autonomy_regions.append(int(arid))
	c.rebellion_cooldown_year = int(d.get("rebellion_cooldown_year", -999))
	c.last_revolt_id = int(d.get("last_revolt_id", -1))
	_parse_statecraft_fields(c, d)
	return c


static func _parse_statecraft_fields(c: CivilizationState, d: Dictionary) -> void:
	c.corruption = float(d.get("corruption", 0.08))
	c.public_opinion = float(d.get("public_opinion", 0.55))
	c.opinion_issues = _float_dict(d.get("opinion_issues", {}))
	c.diplomatic_influence = float(d.get("diplomatic_influence", 10.0))
	c.overlord_id = int(d.get("overlord_id", -1))
	c.subject_type = str(d.get("subject_type", ""))
	c.overlord_tribute_rate = float(d.get("overlord_tribute_rate", 0.0))
	c.military_doctrine = str(d.get("military_doctrine", ""))
	c.recruitment_policy = str(d.get("recruitment_policy", ""))
	c.military_training = float(d.get("military_training", 0.35))
	c.military_equipment = float(d.get("military_equipment", 0.35))
	c.military_command = float(d.get("military_command", 0.35))
	c.military_defense = float(d.get("military_defense", 0.35))
	c.war_recovery = float(d.get("war_recovery", 0.0))
	c.reconstruction_months = int(d.get("reconstruction_months", 0))
	c.reconstruction_total = int(d.get("reconstruction_total", 0))
	c.cultural_relations = _float_dict(d.get("cultural_relations", {}))
	c.council = {}
	var raw_council: Variant = d.get("council", {})
	if d.has("council") and typeof(raw_council) == TYPE_DICTIONARY:
		c.council = (raw_council as Dictionary).duplicate(true)
		c.council["seats"] = _float_dict(c.council.get("seats", {}))
		if c.council.has("power"):
			c.council["power"] = float(c.council["power"])
		if c.council.has("public_voice"):
			c.council["public_voice"] = float(c.council["public_voice"])
		if c.council.has("approval"):
			c.council["approval"] = float(c.council["approval"])
		c.council["last_session_year"] = int(c.council.get("last_session_year", 0))
		c.council["petitions"] = int(c.council.get("petitions", 0))
		if c.council.has("last_region_count"):
			c.council["last_region_count"] = int(c.council["last_region_count"])
	c.institutions = {}
	var raw_inst: Variant = d.get("institutions", {})
	if typeof(raw_inst) == TYPE_DICTIONARY:
		for ik: Variant in (raw_inst as Dictionary):
			var iv: Variant = raw_inst[ik]
			if typeof(iv) != TYPE_DICTIONARY:
				continue
			var inst: Dictionary = (iv as Dictionary).duplicate(true)
			inst["power"] = float(inst.get("power", 0.5))
			inst["integrity"] = float(inst.get("integrity", 0.6))
			inst["order"] = int(inst.get("order", 0))
			inst["name"] = str(inst.get("name", "Office"))
			inst["role"] = str(inst.get("role", ""))
			c.institutions[str(ik)] = inst
	c.succession = {}
	var raw_succ: Variant = d.get("succession", {})
	if d.has("succession") and typeof(raw_succ) == TYPE_DICTIONARY:
		c.succession = (raw_succ as Dictionary).duplicate(true)
		c.succession["law"] = str(c.succession.get("law", "council"))
		c.succession["ruler_id"] = int(c.succession.get("ruler_id", -1))
		c.succession["rival_id"] = int(c.succession.get("rival_id", -1))
		c.succession["heir_id"] = int(c.succession.get("heir_id", -1))
		c.succession["dispute_until"] = int(c.succession.get("dispute_until", 0))
		c.succession["last_dispute_year"] = int(c.succession.get("last_dispute_year", -999))
		c.succession["disputes"] = int(c.succession.get("disputes", 0))
		c.succession["last_succession_year"] = int(c.succession.get("last_succession_year", 0))
		c.succession["heir_claim"] = float(c.succession.get("heir_claim", 0.0))
		c.succession["claim_strength"] = float(c.succession.get("claim_strength", 0.7))
		c.succession["disputed"] = bool(c.succession.get("disputed", false))
		if typeof(c.succession.get("claimants")) != TYPE_ARRAY:
			c.succession["claimants"] = []
	c.subjects = {}
	var raw_subj: Variant = d.get("subjects", {})
	if typeof(raw_subj) == TYPE_DICTIONARY:
		for sk: Variant in (raw_subj as Dictionary):
			var sv: Variant = raw_subj[sk]
			if typeof(sv) != TYPE_DICTIONARY:
				continue
			var sub: Dictionary = (sv as Dictionary).duplicate(true)
			sub["type"] = str(sub.get("type", "tributary"))
			sub["since"] = int(sub.get("since", 0))
			sub["tribute_rate"] = float(sub.get("tribute_rate", 0.06))
			sub["loyalty"] = float(sub.get("loyalty", 0.6))
			sub["last_tribute"] = float(sub.get("last_tribute", 0.0))
			sub["tribute_paid_ratio"] = float(sub.get("tribute_paid_ratio", 1.0))
			sub["autonomy"] = float(sub.get("autonomy", 0.4))
			c.subjects[str(sk)] = sub
	c.rivalries = {}
	var raw_riv: Variant = d.get("rivalries", {})
	if typeof(raw_riv) == TYPE_DICTIONARY:
		for rk: Variant in (raw_riv as Dictionary):
			var rv: Variant = raw_riv[rk]
			if typeof(rv) != TYPE_DICTIONARY:
				continue
			var riv: Dictionary = (rv as Dictionary).duplicate(true)
			riv["level"] = clampi(int(riv.get("level", 1)), 1, 3)
			riv["since"] = int(riv.get("since", 0))
			riv["cause"] = str(riv.get("cause", ""))
			c.rivalries[str(rk)] = riv
	c.territorial_disputes = {}
	var raw_disp: Variant = d.get("territorial_disputes", {})
	if typeof(raw_disp) == TYPE_DICTIONARY:
		for dk: Variant in (raw_disp as Dictionary):
			var dv: Variant = raw_disp[dk]
			if typeof(dv) != TYPE_DICTIONARY:
				continue
			var disp: Dictionary = (dv as Dictionary).duplicate(true)
			var regs: Array[int] = []
			if typeof(disp.get("regions")) == TYPE_ARRAY:
				for rid_v: Variant in (disp["regions"] as Array):
					regs.append(int(rid_v))
			disp["regions"] = regs
			disp["since"] = int(disp.get("since", 0))
			disp["resolved"] = bool(disp.get("resolved", false))
			disp["resolved_year"] = int(disp.get("resolved_year", 0))
			disp["cause"] = str(disp.get("cause", ""))
			disp["outcome"] = str(disp.get("outcome", ""))
			c.territorial_disputes[str(dk)] = disp


static func _float_dict(src: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k: Variant in src:
		out[str(k)] = float(src[k])
	return out
