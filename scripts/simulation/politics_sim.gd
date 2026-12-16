class_name PoliticsSim
extends RefCounted
## Government legitimacy, stability, taxation, laws, factions, reforms,
## succession, and political crises. Changes have visible causes and effects.

const FACTION_INTERESTS: Dictionary = {
	"landowners": "Low taxes, secure estates, and free land",
	"merchants": "Open trade, sound coin, and charter rights",
	"artisans": "Guild protection, steady demand, and fair tariffs",
	"farmers": "Secure land, fair grain prices, and relief in lean years",
	"laborers": "Bread, work, and relief when harvests fail",
	"scholars": "Schools, libraries, and freedom to inquire",
	"officials": "Regular pay, clear laws, and enough authority"
}
const FACTION_INFLUENCE: Dictionary = {"landowners": 1.4, "merchants": 1.35, "artisans": 0.85, "farmers": 0.85, "laborers": 0.65, "scholars": 1.05, "officials": 1.15}


static func administer_month(world: WorldState) -> void:
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		_update_politics(world, civ)


static func _update_politics(world: WorldState, civ: CivilizationState) -> void:
	var total_pop: float = 0.0
	var sat_sum: float = 0.0
	var food_sum: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s == null or s.civ_id != civ.id or s.population < 1.0:
			continue
		sat_sum += s.satisfaction * s.population
		food_sum += s.last_food_ratio * s.population
		total_pop += s.population
	if total_pop > 0.0:
		civ.avg_satisfaction = sat_sum / total_pop
		civ.food_security = food_sum / total_pop
	# Class shares may come from saved games created before classes existed.
	if civ.classes.is_empty():
		civ.classes = PopulationSim.CLASS_BASE_SHARES.duplicate()
	var over: float = overstretch(world, civ)
	var expectations: float = _class_spread(civ)
	# Legitimacy drifts toward what current conditions justify.
	var legit_target: float = 0.34 + civ.modifier("legitimacy") + civ.modifier("stability") * 0.2
	legit_target += civ.avg_satisfaction * 0.25
	legit_target += minf(0.1, civ.prestige / 300.0)
	legit_target -= civ.war_exhaustion * 0.22 + over * 0.28 + expectations * 0.12
	if civ.ruler != null:
		legit_target += (civ.ruler.skill("charm") - 0.5) * 0.08
	civ.legitimacy = clampf(civ.legitimacy + (legit_target - civ.legitimacy) * 0.045, 0.0, 1.0)
	# Stability responds to satisfaction, legitimacy, fairness, and stress.
	var stability_target: float = 0.48 * civ.avg_satisfaction + 0.24 * civ.legitimacy + 0.11
	stability_target += civ.modifier("stability")
	stability_target -= over * 0.22 + civ.war_exhaustion * 0.16 + expectations * 0.1
	stability_target += 0.05 * (civ.food_security - 0.7)
	if civ.ruler != null and civ.ruler.traits.has("charismatic"):
		stability_target += 0.03
	civ.stability = clampf(civ.stability + (stability_target - civ.stability) * 0.075, 0.0, 1.0)
	# Unrest accumulates from hunger, unfairness, taxation, and war.
	var tax_pressure: float = maxf(0.0, civ.tax_rate - 0.2)
	var unrest_target: float = maxf(0.0, 0.42 - civ.avg_satisfaction) * 1.25 + maxf(0.0, 0.4 - civ.stability) * 0.55
	unrest_target += expectations * 0.18 + tax_pressure * 0.55 + civ.war_exhaustion * 0.22 + civ.modifier("lower_satisfaction")
	unrest_target = clampf(unrest_target, 0.0, 1.0)
	civ.unrest = clampf(civ.unrest + (unrest_target - civ.unrest) * 0.12, 0.0, 1.0)
	# Crisis clock.
	if civ.stability < 0.3 or civ.avg_satisfaction < 0.34:
		civ.crisis_months += 1
	else:
		civ.crisis_months = maxi(0, civ.crisis_months - 1)
	_update_factions(civ)
	_update_military(world, civ, total_pop)


static func _class_spread(civ: CivilizationState) -> float:
	var vals: Array[float] = []
	for cid: String in GameData.CLASS_IDS:
		if float(civ.classes.get(cid, 0.0)) > 0.04 and civ.class_satisfaction.has(cid):
			vals.append(float(civ.class_satisfaction[cid]))
	if vals.size() < 2:
		return 0.0
	vals.sort()
	return clampf(vals[vals.size() - 1] - vals[0], 0.0, 1.0)


static func _update_factions(civ: CivilizationState) -> void:
	var powers: Dictionary = {}
	var total: float = 0.0
	for cid: String in GameData.CLASS_IDS:
		var share: float = float(civ.classes.get(cid, 0.0))
		var infl: float = float(FACTION_INFLUENCE.get(cid, 1.0))
		var gov_bonus: float = 1.0
		match cid:
			"landowners":
				if civ.government == "oligarchy" or civ.government == "monarchy":
					gov_bonus = 1.25
				elif civ.has_law("land_reform"):
					gov_bonus = 0.8
			"merchants":
				if civ.government in ["republic", "oligarchy", "city_state"]:
					gov_bonus = 1.25
			"officials":
				if civ.government in ["monarchy", "theocracy", "oligarchy"]:
					gov_bonus = 1.2
			"scholars":
				if civ.has_law("public_schooling"):
					gov_bonus = 1.15
			"laborers":
				if civ.has_law("grain_dole"):
					gov_bonus = 1.1
			"farmers":
				if civ.has_law("land_reform"):
					gov_bonus = 1.15
		var raw: float = share * infl * gov_bonus
		powers[cid] = raw
		total += raw
	if total <= 0.0:
		return
	for cid: String in GameData.CLASS_IDS:
		civ.factions[cid] = {
			"power": float(powers.get(cid, 0.0)) / total,
			"loyalty": float(civ.class_satisfaction.get(cid, 0.5)),
			"interest": str(FACTION_INTERESTS.get(cid, ""))
		}


static func _update_military(world: WorldState, civ: CivilizationState, total_pop: float) -> void:
	var at_war: bool = ConflictSim.civ_at_war(world, civ.id)
	var martial: float = float(civ.personality.get("martial", 0.5))
	var target: float = total_pop * 0.06 * (1.0 + civ.modifier("military")) * (0.82 + martial * 0.36)
	if at_war:
		target *= 1.22
	target *= 1.0 - clampf(civ.war_exhaustion, 0.0, 0.9) * 0.3
	if civ.treasury <= 1.0:
		target *= 0.75
	var rate: float = 0.07 if at_war else 0.035
	civ.military = maxf(0.0, civ.military + (target - civ.military) * rate)
	if not at_war:
		civ.war_exhaustion = maxf(0.0, civ.war_exhaustion - 0.012)


static func overstretch(world: WorldState, civ: CivilizationState) -> float:
	var n: int = 0
	var pop: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			n += 1
			pop += s.population
	var regions: int = world.region_count(civ.id)
	var load: float = 1.5 * float(n) + pop * 0.0015 + float(regions) * 0.04
	return clampf(load / maxf(civ.admin_capacity, 0.5) - 1.0, 0.0, 1.0)


static func admin_load(world: WorldState, civ: CivilizationState) -> float:
	var n: int = 0
	var pop: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			n += 1
			pop += s.population
	return 1.5 * float(n) + pop * 0.0015 + float(world.region_count(civ.id)) * 0.04


static func can_change_law(world: WorldState, civ: CivilizationState, lid: String) -> Dictionary:
	if not GameData.laws.has(lid):
		return {"ok": false, "reason": "Unknown law."}
	var law: Dictionary = GameData.laws[lid]
	var req: String = str(law.get("requires_tech", ""))
	if req != "" and not civ.has_tech(req):
		return {"ok": false, "reason": "Requires %s." % GameData.tech_name(req)}
	if float(civ.law_cooldowns.get(lid, 0.0)) > float(world.tick_count):
		var months_left: int = int(ceil((float(civ.law_cooldowns.get(lid, 0.0)) - float(world.tick_count)) / 3.0))
		return {"ok": false, "reason": "Council will revisit this in about %d months." % maxi(1, months_left)}
	return {"ok": true, "reason": ""}


static func toggle_law(world: WorldState, civ: CivilizationState, lid: String, player: bool = false) -> Dictionary:
	if not civ.alive:
		return {"ok": false, "reason": "This civilization no longer exists."}
	var check: Dictionary = can_change_law(world, civ, lid)
	if not bool(check["ok"]):
		return check
	var law: Dictionary = GameData.laws[lid]
	var was_active: bool = civ.has_law(lid)
	if was_active:
		civ.laws.erase(lid)
	else:
		civ.laws[lid] = true
	civ.law_cooldowns[lid] = float(world.tick_count + 72)
	Effects.refresh(civ)
	var title: String = ("%s enacts %s" if not was_active else "%s repeals %s") % [civ.name, str(law.get("name", lid))]
	var causes: Array[String] = []
	if player:
		causes.append("The ruler's council pressed the measure through.")
	else:
		causes.append("Coalition pressure and the government's priorities brought the measure forward.")
	causes.append(str(law.get("description", "")))
	world.record_event("politics", title, "%s %s the %s." % [civ.name, "adopts" if not was_active else "repeals", str(law.get("name", lid)).to_lower()], 2, {
		"civ_ids": [civ.id], "settlement_id": civ.capital_id,
		"causes": causes, "immediate": "The law's effects will show in taxes, classes, and daily life.",
		"location": civ.name, "icon": "scroll"
	})
	if civ.ruler != null:
		civ.ruler.add_history("Year %d — %s %s." % [world.year, "Enacted" if not was_active else "Repealed", str(law.get("name", lid))])
	return {"ok": true, "reason": "Law changed.", "active": not was_active}


static func set_tax_rate(world: WorldState, civ: CivilizationState, rate: float) -> void:
	civ.tax_rate = clampf(rate, 0.05, 0.4)


static func can_reform_government(world: WorldState, civ: CivilizationState) -> Dictionary:
	if civ.reform_cooldown > world.tick_count:
		var months_left: int = int(ceil(float(civ.reform_cooldown - world.tick_count) / 3.0))
		return {"ok": false, "reason": "The realm must settle before another reform (about %d months)." % maxi(1, months_left)}
	if civ.treasury < 30.0:
		return {"ok": false, "reason": "The treasury cannot pay for a transition (30 gold needed)."}
	if civ.stability < 0.28:
		return {"ok": false, "reason": "Too much unrest; the government cannot organize a reform."}
	return {"ok": true, "reason": ""}


static func reform_government(world: WorldState, civ: CivilizationState, new_gov: String, cause_text: String = "", player: bool = false) -> Dictionary:
	if not GameData.governments.has(new_gov):
		return {"ok": false, "reason": "Unknown form of government."}
	if civ.government == new_gov:
		return {"ok": false, "reason": "That is already the form of government."}
	var check: Dictionary = can_reform_government(world, civ)
	if not bool(check["ok"]):
		return check
	var old_gov: String = civ.government
	civ.treasury -= 30.0
	civ.government = new_gov
	civ.legitimacy = clampf(civ.legitimacy - 0.08, 0.0, 1.0)
	civ.stability = clampf(civ.stability - 0.04, 0.0, 1.0)
	civ.reform_cooldown = world.tick_count + 360
	Effects.refresh(civ)
	var causes: Array[String] = []
	if cause_text != "":
		causes.append(cause_text)
	else:
		causes.append("A reform movement argued that the old system no longer answered the realm's needs.")
	var title: String = "%s becomes a %s" % [civ.name, GameData.government_name(new_gov)]
	world.record_event("politics", title, "After a tense transition, %s replaces its %s with a %s." % [civ.name, GameData.government_name(old_gov).to_lower(), GameData.government_name(new_gov).to_lower()], 3, {
		"civ_ids": [civ.id], "settlement_id": civ.capital_id, "causes": causes,
		"immediate": "The new %s changes how power, taxes, and laws work." % GameData.government_name(new_gov).to_lower(),
		"location": civ.name, "icon": "crown"
	})
	# A new order brings a new title and often a new leader.
	if civ.ruler != null:
		civ.ruler.role = "ruler"
		# Keep the ruler for continuity unless their title was tied to the old order.
		var succession: String = str(GameData.governments[new_gov].get("succession", "election"))
		if old_gov != new_gov and succession != "hereditary":
			civ.ruler = _new_ruler(world, civ, false, civ.ruler, _succession_word(succession))
			civ.ruler.history.append("Year %d — Took office after the %s was proclaimed." % [world.year, GameData.government_name(new_gov)])
		else:
			civ.ruler.add_history("Year %d — Continued as %s under the new %s." % [world.year, civ.ruler_title(), GameData.government_name(new_gov)])
	civ.notables.clear()
	civ.notables.append(NotableFactory.courtier(world, civ, world.rng("politics"), "scholar"))
	civ.notables.append(NotableFactory.courtier(world, civ, world.rng("politics"), "merchant"))
	civ.notables.append(NotableFactory.courtier(world, civ, world.rng("politics"), "magistrate"))
	Effects.refresh(civ)
	return {"ok": true, "reason": "A new government takes office."}


static func annual_step(world: WorldState) -> void:
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		_age_notables(world, civ)
		_refresh_factions_events(world, civ)
		if civ.crisis_months >= 9:
			_handle_crisis(world, civ)
		for lid: String in civ.laws:
			pass
		# Keep law cooldown keys that belong to laws clean.
		for lid: String in GameData.laws:
			if civ.law_cooldowns.has(lid) and float(civ.law_cooldowns[lid]) <= float(world.tick_count):
				civ.law_cooldowns.erase(lid)
	# Also age governors (settlement-level) and replace the dead.
	for s: SettlementState in world.settlements:
		if s.population < 1.0 or s.governor == null:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null or not civ.alive:
			continue
		s.governor.age += 1
		var death_chance: float = 0.0
		if s.governor.age >= 48:
			death_chance = clampf((float(s.governor.age) - 44.0) * 0.011, 0.0, 0.6)
		if s.governor.traits.has("ailing"):
			death_chance += 0.05
		if world.rng("politics").randf() < death_chance:
			var old_name: String = s.governor.name
			s.governor = NotableFactory.governor(world, civ, world.rng("politics"))
			world.record_event("politics", "New governor for %s" % s.name, "%s succeeds %s as governor of %s." % [s.governor.name, old_name, s.name], 1, {
				"region_id": s.region_id, "settlement_id": s.id, "civ_ids": [civ.id],
				"causes": ["Governor %s died at the age of %d." % [old_name, int(age_before_death(s.governor))]],
				"immediate": "The new governor's skill will shape local administration.", "location": s.name, "icon": "crown"
			})
			s.add_history("Year %d — %s became governor." % [world.year, s.governor.name])


static func age_before_death(n: NotablePerson) -> int:
	return maxi(0, n.age - 1)


static func _age_notables(world: WorldState, civ: CivilizationState) -> void:
	var rng: RandomNumberGenerator = world.rng("politics")
	# Court notables
	var new_court: Array[NotablePerson] = []
	for n: NotablePerson in civ.notables:
		if not n.alive:
			continue
		n.age += 1
		var death_chance: float = 0.0
		if n.age >= 48:
			death_chance = clampf((float(n.age) - 45.0) * 0.009, 0.0, 0.55)
		if n.traits.has("ailing"):
			death_chance += 0.04
		if rng.randf() < death_chance:
			n.alive = false
			var role: String = n.role
			if role in ["scholar", "merchant", "magistrate"]:
				new_court.append(NotableFactory.courtier(world, civ, rng, role))
				world.record_event("politics", "A new %s serves %s" % [role, civ.name], "%s succeeds the late %s at the court of %s." % [new_court[new_court.size() - 1].name, n.name, civ.name], 1, {
					"civ_ids": [civ.id], "settlement_id": civ.capital_id,
					"causes": ["%s died at the age of %d." % [n.name, n.age]],
					"immediate": "Court counsel passes to a new generation.", "location": civ.name, "icon": "crown"
				})
		else:
			new_court.append(n)
	civ.notables = new_court
	# Guarantee core court roles exist.
	for role: String in ["scholar", "merchant", "magistrate"]:
		var found: bool = false
		for n: NotablePerson in civ.notables:
			if n.role == role and n.alive:
				found = true
				break
		if not found:
			civ.notables.append(NotableFactory.courtier(world, civ, rng, role))
	# Ruler aging and death.
	if civ.ruler == null:
		civ.ruler = _new_ruler(world, civ, false, null, "elected")
		return
	civ.ruler.age += 1
	var death_chance_r: float = 0.0
	if civ.ruler.age >= 42:
		death_chance_r = clampf((float(civ.ruler.age) - 40.0) * 0.0115, 0.0, 0.72)
	if civ.ruler.traits.has("ailing"):
		death_chance_r += 0.055
	if civ.ruler.age >= 72:
		death_chance_r = maxf(death_chance_r, 0.25)
	if rng.randf() < death_chance_r:
		_ruler_dies(world, civ, rng)


static func _ruler_dies(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	var old: NotablePerson = civ.ruler
	var old_name: String = old.name
	var old_age: int = old.age
	var death_event: int = world.record_event("politics", "%s, %s of %s, dies at %d" % [old_name, civ.ruler_title().to_lower(), civ.name, old_age],
		"%s has died after %d years at the head of %s. The court now turns to the question of succession." % [old_name, maxi(1, world.year - (world.year - min(world.year, old_age))), civ.name],
		2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id,
		"causes": ["Age and illness claimed %s at the age of %d." % [old_name, old_age] if old.traits.has("ailing") else "The death of %s at the age of %d left the succession open." % [old_name, old_age]],
		"immediate": "Government business pauses while the succession is settled.", "location": civ.name, "icon": "crown"})
	old.alive = false
	var gov: Dictionary = civ.government_def()
	var succession: String = str(gov.get("succession", "council"))
	var inherited: bool = succession == "hereditary"
	var new_ruler: NotablePerson = _new_ruler(world, civ, inherited, old, _succession_word(succession))
	civ.ruler = new_ruler
	var title: String = civ.ruler_title()
	var text: String = ""
	var contested: bool = civ.stability < 0.42 or rng.randf() < 0.12
	if inherited and not contested and rng.randf() < 0.06:
		contested = true
	if contested:
		civ.legitimacy = clampf(civ.legitimacy - 0.14, 0.0, 1.0)
		civ.stability = clampf(civ.stability - 0.09, 0.0, 1.0)
		text = "The succession was disputed. %s takes the title of %s, but rival claimants weaken the government." % [new_ruler.name, title]
	else:
		text = "%s succeeds as %s with the court's backing." % [new_ruler.name, title]
	world.record_event("politics", "%s takes power in %s" % [new_ruler.name, civ.name], text, 2 if not contested else 3, {
		"civ_ids": [civ.id], "settlement_id": civ.capital_id, "cause_ids": [death_event],
		"causes": ["The %s's rules of succession named the next ruler." % GameData.government_name(civ.government).to_lower() if not contested else "The old ruler died without an undisputed successor, and factions backed rival claimants."],
		"immediate": "Legitimacy now stands at %d%% and stability at %d%%." % [int(round(civ.legitimacy * 100.0)), int(round(civ.stability * 100.0))],
		"location": civ.name, "icon": "crown"
	})
	Effects.refresh(civ)


static func _succession_word(succession: String) -> String:
	match succession:
		"hereditary": return "inherited the crown"
		"election": return "won election"
		"council": return "was chosen by the council"
		"clergy": return "was anointed by the clergy"
		"patrician": return "was chosen by the great houses"
		_: return "took office"


static func _new_ruler(world: WorldState, civ: CivilizationState, inherited: bool, predecessor: NotablePerson, verb: String) -> NotablePerson:
	var rng: RandomNumberGenerator = world.rng("politics")
	var n: NotablePerson = NotableFactory.ruler(world, civ, rng, inherited, predecessor, "ruler")
	n.history.clear()
	n.history.append("Year %d — %s as %s of %s." % [world.year, verb.capitalize(), civ.ruler_title(), civ.name])
	return n


static func _refresh_factions_events(world: WorldState, civ: CivilizationState) -> void:
	# Powerful, unhappy factions make demands and raise the political temperature.
	var worst_id: String = ""
	var worst_loyalty: float = 0.4
	var worst_power: float = 0.0
	for cid: String in civ.factions:
		var f: Dictionary = civ.factions[cid]
		var power: float = float(f.get("power", 0.0))
		var loyalty: float = float(f.get("loyalty", 0.5))
		if power > 0.14 and loyalty < worst_loyalty and power * (1.0 - loyalty) > worst_power:
			worst_power = power * (1.0 - loyalty)
			worst_loyalty = loyalty
			worst_id = cid
	if worst_id == "":
		return
	if float(civ.law_cooldowns.get("faction_" + worst_id, 0.0)) > float(world.tick_count):
		return
	civ.law_cooldowns["faction_" + worst_id] = float(world.tick_count + 240)
	var fdef: Dictionary = civ.factions[worst_id]
	var title: String = ""
	match worst_id:
		"merchants": title = "Merchants press %s for freer trade" % civ.name
		"landowners": title = "Landowners resist taxes in %s" % civ.name
		"laborers", "farmers": title = "Commoners voice grievances in %s" % civ.name
		"artisans": title = "Guilds demand protection in %s" % civ.name
		"scholars": title = "Scholars petition %s" % civ.name
		"officials": title = "Officials warn of overstretched rule in %s" % civ.name
		_: title = "Factions stir in %s" % civ.name
	var causes: Array[String] = ["Only %d%% of %s are satisfied with the government's course." % [int(round(float(fdef.get("loyalty", 0.3)) * 100.0)), GameData.class_display(worst_id).to_lower()]]
	causes.append("Their interest: %s" % str(fdef.get("interest", "a voice in policy")))
	civ.legitimacy = clampf(civ.legitimacy - 0.015, 0.0, 1.0)
	world.record_event("politics", title, "%s hold %d%% of factional influence and openly press for change. Their loyalty has fallen to %d%%." % [GameData.class_display(worst_id), int(round(float(fdef.get("power", 0.0)) * 100.0)), int(round(float(fdef.get("loyalty", 0.0)) * 100.0))], 2, {
		"civ_ids": [civ.id], "settlement_id": civ.capital_id, "causes": causes,
		"immediate": "Legitimacy slips slightly; the government may need to respond.", "location": civ.name, "icon": "scroll"
	})


static func _handle_crisis(world: WorldState, civ: CivilizationState) -> void:
	if float(civ.law_cooldowns.get("crisis", 0.0)) > float(world.tick_count):
		return
	civ.law_cooldowns["crisis"] = float(world.tick_count + 120)
	var settlements: Array[SettlementState] = world.civ_settlements(civ.id)
	var causes: Array[String] = []
	if civ.avg_satisfaction < 0.4:
		causes.append("Average household satisfaction has fallen to %d%%." % int(round(civ.avg_satisfaction * 100.0)))
	if civ.food_security < 0.85:
		causes.append("Food security is only %d%%." % int(round(civ.food_security * 100.0)))
	if civ.tax_rate > 0.22:
		causes.append("Taxes take %d%% of taxable income." % int(round(civ.tax_rate * 100.0)))
	if civ.war_exhaustion > 0.35:
		causes.append("War exhaustion stands at %d%%." % int(round(civ.war_exhaustion * 100.0)))
	var over: float = overstretch(world, civ)
	if over > 0.15:
		causes.append("The realm is overstretched by %d%%." % int(round(over * 100.0)))
	var cause_ids: Array[int] = []
	for s: SettlementState in settlements:
		if s.last_food_crisis_event > 0 and causes.size() < 5 and s.last_food_ratio < 0.8:
			cause_ids.append(s.last_food_crisis_event)
			break
	if causes.is_empty():
		causes.append("Persistent instability has eroded trust in the government.")
	# Decide between reform, revolution, or a secession attempt.
	var active_count: int = world.alive_civs().size()
	var can_split: bool = settlements.size() >= 2 and active_count < int(world.settings.get("civ_count", 4)) + 4
	var strongest_disaffected: String = ""
	var best_power: float = 0.0
	for cid: String in civ.factions:
		var f: Dictionary = civ.factions[cid]
		if float(f.get("loyalty", 0.5)) < 0.32 and float(f.get("power", 0.0)) > best_power:
			best_power = float(f.get("power", 0.0))
			strongest_disaffected = cid
	if can_split and civ.stability < 0.26 and civ.crisis_months >= 14:
		_try_secession(world, civ, settlements, causes, cause_ids, strongest_disaffected)
		return
	# Otherwise a reform movement shakes the state. Government change is handled
	# by the AI reformer or the player, but the event records the pressure.
	var title: String = "Reform movement shakes %s" % civ.name
	world.record_event("politics", title, "Crowds and petitions demand a change of course in %s. The government's legitimacy stands at %d%%." % [civ.name, int(round(civ.legitimacy * 100.0))], 3, {
		"civ_ids": [civ.id], "settlement_id": civ.capital_id, "causes": causes, "cause_ids": cause_ids,
		"immediate": "Unrest is high and the regime must respond or risk losing control.", "location": civ.name, "icon": "scroll"
	})
	# If the regime is very weak, a revolution may force a new government.
	if civ.stability < 0.22 and civ.reform_cooldown <= world.tick_count:
		var new_gov: String = _revolutionary_government(civ)
		if new_gov != civ.government:
			reform_government(world, civ, new_gov, "A revolution toppled the old order after months of unrest.", false)
			civ.crisis_months = 0


static func _revolutionary_government(civ: CivilizationState) -> String:
	if civ.classes.is_empty():
		return "republic"
	if float(civ.classes.get("merchants", 0.0)) + float(civ.classes.get("scholars", 0.0)) > 0.15 and civ.has_tech("writing"):
		return "republic"
	if float(civ.classes.get("landowners", 0.0)) > 0.12 and civ.government != "oligarchy":
		return "monarchy"
	if civ.has_tech("writing") and civ.government != "republic":
		return "republic"
	if civ.government == "tribal_confederation":
		return "monarchy"
	return "republic"


static func _try_secession(world: WorldState, civ: CivilizationState, settlements: Array[SettlementState], causes: Array[String], cause_ids: Array[int], faction: String) -> void:
	# Pick the most disaffected non-capital settlement with enough people.
	var capital: SettlementState = world.settlement(civ.capital_id)
	var rebel: SettlementState = null
	var worst: float = 999.0
	for s: SettlementState in settlements:
		if s.id == civ.capital_id or s.population < 130.0:
			continue
		var score: float = s.satisfaction + 0.15 * (float(s.services.get("health", 0.5)) - 0.5)
		if capital != null:
			score -= minf(0.15, float(world.land_distance(s.region_id, capital.region_id, 30)) * 0.01)
		if score < worst:
			worst = score
			rebel = s
	if rebel == null:
		return
	var rng: RandomNumberGenerator = world.rng("politics")
	# Build a successor state.
	var new_civ: CivilizationState = CivilizationState.new()
	new_civ.id = world.civs.size()
	new_civ.alive = true
	new_civ.culture_id = civ.culture_id
	new_civ.culture_name = civ.culture_name
	new_civ.culture_traditions = civ.culture_traditions.duplicate()
	new_civ.culture_architecture = civ.culture_architecture
	new_civ.language_family = civ.language_family
	new_civ.culture_identity = civ.culture_identity.duplicate(true)
	new_civ.culture_influence = civ.culture_influence
	# The successor state inherits the parent's faith and social structure.
	new_civ.religion_id = civ.religion_id
	new_civ.state_religion_id = civ.state_religion_id
	new_civ.religion_mix = civ.religion_mix.duplicate(true)
	new_civ.denomination_id = civ.denomination_id
	new_civ.religious_tolerance = civ.religious_tolerance
	new_civ.secularism = civ.secularism
	new_civ.clergy_power = civ.clergy_power
	new_civ.society_type = civ.society_type
	new_civ.social_mobility = civ.social_mobility
	new_civ.class_wealth = civ.class_wealth.duplicate(true)
	new_civ.color_hex = _fresh_color(world, new_civ.id)
	new_civ.founded_year = world.year
	var used_names: Dictionary = {}
	for c: CivilizationState in world.civs:
		used_names[c.name] = true
	new_civ.name = NameGen.civ_name(new_civ.culture_id, rng, used_names)
	new_civ.adjective = NameGen.adjective_for(new_civ.culture_id, new_civ.name)
	new_civ.government = _revolutionary_government(civ)
	new_civ.treasury = maxf(30.0, civ.treasury * 0.22)
	civ.treasury = maxf(0.0, civ.treasury - new_civ.treasury)
	new_civ.tax_rate = clampf(civ.tax_rate - 0.03, 0.08, 0.3)
	new_civ.stability = 0.46
	new_civ.legitimacy = 0.58
	new_civ.prestige = 2.0
	new_civ.personality = civ.personality.duplicate(true)
	for tid: String in civ.techs:
		if bool(civ.techs[tid]):
			new_civ.techs[tid] = true
	for lid: String in civ.laws:
		if bool(civ.laws[lid]) and not ["land_reform", "military_conscription", "tariff_walls"].has(lid):
			new_civ.laws[lid] = true
	new_civ.ruler = null
	new_civ.ruler = _new_ruler(world, new_civ, false, null, "led the secession")
	new_civ.capital_id = rebel.id
	world.civs.append(new_civ)
	# Transfer the rebel settlement and nearby regions.
	rebel.civ_id = new_civ.id
	new_civ.settlement_ids = [rebel.id]
	Effects.refresh(civ)
	Effects.refresh(new_civ)
	var parent_regions: Array[int] = []
	for r: RegionState in world.regions:
		if r.owner == civ.id:
			parent_regions.append(r.id)
	for rid: int in parent_regions:
		var rr: RegionState = world.region(rid)
		var d_rebel: float = world.hex_distance(rid, rebel.region_id)
		var d_cap: float = world.hex_distance(rid, capital.region_id) if capital != null else 99.0
		if rr.settlement_id == rebel.id or (d_rebel < d_cap and d_rebel <= 2.6):
			world.set_region_owner(rid, new_civ.id)
			if rr.settlement_id >= 0 and rr.settlement_id != rebel.id:
				var other_s: SettlementState = world.settlement(rr.settlement_id)
				if other_s != null:
					other_s.civ_id = new_civ.id
					if not new_civ.settlement_ids.has(other_s.id):
						new_civ.settlement_ids.append(other_s.id)
	world.rebuild_civ_settlement_lists()
	new_civ.notables.append(NotableFactory.courtier(world, new_civ, rng, "scholar"))
	new_civ.notables.append(NotableFactory.courtier(world, new_civ, rng, "merchant"))
	new_civ.notables.append(NotableFactory.courtier(world, new_civ, rng, "magistrate"))
	# Settlements that joined the secession keep the faith they had.
	for ns: SettlementState in world.civ_settlements(new_civ.id):
		if ns.faith_mix.is_empty():
			ns.faith_mix = new_civ.religion_mix.duplicate(true)
		if ns.citizens.is_empty():
			SocietySim._populate_citizens(world, new_civ, ns, rng)
	# Acknowledge independence for the seed of a new state.
	world.record_event("politics", "%s declares independence from %s" % [new_civ.name, civ.name],
		"After months of unrest, %s has broken away from %s and proclaimed a %s. %s leads the new state from %s." % [rebel.name, civ.name, GameData.government_name(new_civ.government).to_lower(), new_civ.ruler.name, rebel.name],
		3, {"civ_ids": [civ.id, new_civ.id], "settlement_id": rebel.id, "region_id": rebel.region_id,
		"causes": causes, "cause_ids": cause_ids,
		"immediate": "The old realm loses %s and its surrounding districts. The dispute may turn to war." % rebel.name,
		"location": rebel.name, "icon": "flag"})
	# Set relations and start a war of secession.
	for c: CivilizationState in world.civs:
		if c.id == new_civ.id or c.id == civ.id or not c.alive:
			continue
		c.relations[str(new_civ.id)] = c.relation_with(civ.id) * 0.5
		new_civ.relations[str(c.id)] = c.relation_with(new_civ.id)
	civ.relations[str(new_civ.id)] = -60.0
	new_civ.relations[str(civ.id)] = -55.0
	if civ.stability < 0.24:
		ConflictSim.declare_war(world, civ.id, new_civ.id, ["Secession of %s" % rebel.name, "The old government refuses to accept the loss of its province."], cause_ids, 0)
	civ.stability = clampf(civ.stability - 0.05, 0.0, 1.0)
	civ.crisis_months = 0


static func _fresh_color(world: WorldState, new_id: int) -> String:
	var palette: Array[String] = WorldGen.CIV_PALETTE
	var used: Dictionary = {}
	for c: CivilizationState in world.civs:
		used[c.color_hex] = true
	for i: int in range(palette.size()):
		var cand: String = palette[(new_id + i) % palette.size()]
		if not used.has(cand):
			return cand
	return palette[new_id % palette.size()]
