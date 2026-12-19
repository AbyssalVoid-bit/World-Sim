class_name GovernmentSim
extends RefCounted
## Political development: elections, succession pressure, coups, revolutions,
## constitutional change and the rise of new government forms from conditions.

const ELECTION_TERM_YEARS: int = 4


static func _in_any_war(world: WorldState, cid: int) -> bool:
	for w: WarState in world.wars:
		if w.active and (w.attacker == cid or w.defender == cid):
			return true
	return false


static func is_elective(gov_id: String) -> bool:
	var g: Dictionary = GameData.governments.get(gov_id, {})
	return str(g.get("succession", "election")) == "election"


static func annual_step(world: WorldState) -> void:
	var rng: RandomNumberGenerator = world.rng("government")
	for civ: CivilizationState in world.alive_civs():
		if not civ.alive:
			continue
		if civ.next_election_year <= 0:
			civ.next_election_year = world.year + 2 + (civ.id % 3)
		_consider_coup(world, civ, rng)
		if not civ.alive:
			continue
		_consider_election(world, civ, rng)
		if not civ.alive:
			continue
		_consider_constitutional_change(world, civ, rng)


static func _consider_election(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	if not is_elective(civ.government):
		return
	if world.year < civ.next_election_year:
		return
	civ.next_election_year = world.year + ELECTION_TERM_YEARS
	var old: NotablePerson = civ.ruler
	var old_name: String = old.name if old != null else "the old government"
	# The incumbent's party stands on the realm's condition; challengers rise
	# from the merchant, scholarly and official classes.
	var incumbent_strength: float = 0.35 + civ.legitimacy * 0.25 + civ.avg_satisfaction * 0.35 - civ.unrest * 0.35
	if old != null:
		incumbent_strength += old.skill("charm") * 0.10
	var challengers: Array[NotablePerson] = []
	for n: NotablePerson in civ.notables:
		if n.alive and n.role in ["scholar", "merchant", "magistrate"]:
			var score: float = n.skill("charm") * 0.3 + n.skill("statecraft") * 0.3 + float(civ.classes.get(_role_class(n.role), 0.0)) * 1.5 + rng.randf() * 0.15
			if score > 0.25:
				challengers.append(n)
	var winner: NotablePerson = old
	var changed: bool = false
	if not challengers.is_empty() and rng.randf() < clampf(1.0 - incumbent_strength, 0.08, 0.92):
		challengers.sort_custom(func(a: NotablePerson, b: NotablePerson) -> bool:
			return (a.skill("charm") + a.skill("statecraft")) > (b.skill("charm") + b.skill("statecraft")))
		winner = challengers[0]
		changed = true
	if winner == null:
		return
	if changed and old != null:
		old.role = "courtier" if old.role == "ruler" else old.role
		# Keep the former ruler as an elder statesman in the court if alive.
		if old.alive:
			old.role = "magistrate"
			old.background = "Former " + civ.ruler_title()
			if not notable_present(civ, old):
				civ.notables.append(old)
		winner.role = "ruler"
		civ.ruler = winner
		StatecraftSim.on_ruler_changed(world, civ, winner, "election")
		civ.legitimacy = clampf(civ.legitimacy + 0.08, 0.0, 1.0)
		civ.stability = clampf(civ.stability + 0.02, 0.0, 1.0)
		# Policy shifts follow the new leader's class base and traits. The realm's
		# long-run personality stays anchored to its culture and institutions, so a
		# string of elections cannot drift every realm toward the same temperament.
		var base_class: String = _role_class(winner.role)
		if winner.traits.has("diplomatic"):
			civ.personality["diplomatic"] = clampf(float(civ.personality.get("diplomatic", 0.5)) + (0.5 - float(civ.personality.get("diplomatic", 0.5))) * 0.04, 0.1, 0.9)
		winner.add_history("Year %d — Won election as %s of %s." % [world.year, civ.ruler_title(), civ.name])
		world.record_event("politics", "%s wins election in %s" % [winner.name, civ.name],
			"After a hard campaign, %s defeats %s and becomes %s. The electorate was moved by %s." % [winner.name, old_name, civ.ruler_title(), _election_issue(world, civ, base_class)],
			2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
				"causes": ["The constitution of %s requires an election every %d years." % [GameData.government_name(civ.government), ELECTION_TERM_YEARS],
					"Household satisfaction was %d%% and legitimacy %d%%." % [int(round(civ.avg_satisfaction * 100.0)), int(round(civ.legitimacy * 100.0))]],
				"immediate": "A new administration takes office with a fresh mandate; legitimacy rises.", "icon": "crown"})
		Effects.refresh(civ)
	else:
		if old != null:
			civ.legitimacy = clampf(civ.legitimacy + 0.025, 0.0, 1.0)
			old.add_history("Year %d — Re-elected as %s." % [world.year, civ.ruler_title()])
			world.record_event("politics", "%s is re-elected in %s" % [old.name, civ.name],
				"Voters return %s for another term as %s. Satisfaction stands at %d%%." % [old.name, civ.ruler_title(), int(round(civ.avg_satisfaction * 100.0))],
				1, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
					"causes": ["The electorate judged the incumbent's record favourably."],
					"immediate": "Continuity; legitimacy firms slightly.", "icon": "crown"})


static func _role_class(role: String) -> String:
	match role:
		"scholar": return "scholars"
		"merchant": return "merchants"
		"magistrate": return "officials"
		"ruler": return "officials"
		_: return "artisans"


static func _election_issue(world: WorldState, civ: CivilizationState, base_class: String) -> String:
	if civ.avg_satisfaction < 0.45 or civ.food_security < 0.8:
		return "bread, harvests and the cost of living"
	if civ.unrest > 0.4:
		return "order, taxes and a fairer hearing for ordinary people"
	if _in_any_war(world, civ.id):
		return "the conduct of the war and the terms of peace"
	if civ.treasury < 60.0:
		return "debts, taxes and honest administration"
	if float(civ.personality.get("scholarly", 0.5)) > 0.6:
		return "schools, learning and reform"
	return "%s interests and steady government" % GameData.class_display(base_class).to_lower()


static func _consider_coup(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	if world.year - civ.last_coup_year < 18 or civ.ruler == null:
		return
	var military_share: float = clampf(civ.military / maxf(1.0, _civ_pop(world, civ)), 0.0, 1.0)
	var general: NotablePerson = null
	for n: NotablePerson in civ.notables:
		if n.alive and n.role == "general":
			general = n
			break
	var risk: float = 0.0
	if civ.ruler.traits.has("cruel") or civ.ruler.traits.has("greedy"):
		risk += 0.10
	if civ.ruler.traits.has("just") or civ.ruler.traits.has("charismatic"):
		risk -= 0.10
	risk += maxf(0.0, 0.42 - civ.legitimacy) * 0.9
	risk += maxf(0.0, 0.42 - civ.stability) * 0.7
	risk += civ.war_exhaustion * 0.35
	risk += civ.unrest * 0.25
	if _in_any_war(world, civ.id):
		risk += 0.08
	if military_share > 0.07:
		risk += 0.12
	if civ.government in ["dictatorship", "centralized_empire", "monarchy", "feudal_monarchy"]:
		risk += 0.06
	if general != null:
		risk += general.skill("martial") * 0.12
	risk -= 0.16
	if risk < 0.10 or rng.randf() > risk:
		return
	civ.last_coup_year = world.year
	var old_ruler: NotablePerson = civ.ruler
	var plotter: NotablePerson = general
	if plotter == null:
		plotter = NotableFactory.courtier(world, civ, rng, "magistrate")
		plotter.role = "general"
		plotter.background = "Commander of the realm's army"
		plotter.dynasty = NameGen.dynasty_name(civ.culture_id, rng)
		plotter.traits = ["ambitious", "martial", "shrewd"]
		civ.notables.append(plotter)
	old_ruler.alive = true
	old_ruler.role = "magistrate"
	old_ruler.background = "Deposed " + civ.ruler_title()
	if not notable_present(civ, old_ruler):
		civ.notables.append(old_ruler)
	plotter.role = "ruler"
	plotter.alive = true
	civ.ruler = plotter
	var old_gov: String = civ.government
	# Soldiers rarely restore the old constitution; they impose a strong state.
	var new_gov: String = "dictatorship"
	if civ.has_tech("constitution") and rng.randf() < 0.22:
		new_gov = "centralized_empire"
	civ.government = new_gov
	civ.legitimacy = 0.42
	civ.stability = clampf(civ.stability - 0.10, 0.0, 1.0)
	civ.unrest = clampf(civ.unrest + 0.08, 0.0, 1.0)
	civ.military += 8.0
	plotter.add_history("Year %d — Seized power in a coup and proclaimed a %s." % [world.year, GameData.government_name(new_gov)])
	Effects.refresh(civ)
	world.record_event("politics", "%s seizes power in %s" % [plotter.name, civ.name],
		"Troops loyal to %s surround the capital of %s. %s is deposed and %s is proclaimed a %s under %s." % [plotter.name, civ.name, old_ruler.name, civ.name, GameData.government_name(new_gov).to_lower(), plotter.name],
		3, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["Legitimacy had fallen to %d%% and stability to %d%%." % [int(round(civ.legitimacy * 100.0)), int(round(civ.stability * 100.0))],
				"War exhaustion (%d%%) and the army's growing political weight convinced commanders to intervene." % int(round(civ.war_exhaustion * 100.0))],
			"immediate": "The old %s is overthrown and a %s takes power; stability falls." % [GameData.government_name(old_gov).to_lower(), GameData.government_name(new_gov).to_lower()], "icon": "crown"})
	StatecraftSim.on_ruler_changed(world, civ, plotter, "coup")
	StatecraftSim.on_government_changed(world, civ, old_gov, true)


static func _consider_constitutional_change(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> void:
	if world.year - civ.last_constitutional_year < 12:
		return
	if civ.stability < 0.48 or civ.legitimacy < 0.42:
		return
	var from_gov: String = civ.government
	var to_gov: String = ""
	var cause: String = ""
	var edu: float = 0.0
	var pop: float = 0.0
	if from_gov == "feudal_monarchy":
		pop = _civ_pop(world, civ)
	elif from_gov in ["monarchy", "oligarchy", "republic", "theocracy"]:
		edu = _average_education(world, civ)
	# Peaceful evolution follows real social and intellectual conditions.
	if from_gov in ["tribal_confederation", "clan_chiefdom"] and civ.settlement_ids.size() >= 3 and civ.has_tech("writing") and civ.treasury > 70.0:
		to_gov = "feudal_monarchy" if float(civ.classes.get("landowners", 0.0)) > 0.09 else "monarchy"
		cause = "Writing, standing settlements and a class of great landholders made loose tribal custom unworkable."
	elif from_gov == "tribal_confederation" and civ.has_tech("currency") and float(civ.classes.get("merchants", 0.0)) > 0.07 and civ.settlement_ids.size() >= 2:
		to_gov = "merchant_republic"
		cause = "Merchant houses and guilds demanded chartered self-government."
	elif from_gov == "feudal_monarchy" and (civ.has_tech("bureaucracy") or civ.has_tech("codified_law")) and pop > 1200.0 and civ.legitimacy > 0.55:
		to_gov = "centralized_empire" if float(civ.personality.get("expansive", 0.5)) > 0.5 else "monarchy"
		cause = "Salaried officials and codified law allowed the crown to bind feudal lords under a central state."
	elif from_gov == "monarchy" and (civ.has_tech("enlightenment") or civ.has_tech("constitution")) and edu > 0.42 and civ.unrest > 0.25:
		to_gov = "democratic_republic" if civ.has_tech("constitution") and edu > 0.5 else "republic"
		cause = "An educated merchant and scholarly class demanded a written constitution and elected assembly."
	elif from_gov == "monarchy" and float(civ.personality.get("piety", 0.5)) > 0.68 and civ.religious_tension > 0.2:
		to_gov = "theocracy"
		cause = "A popular religious revival placed the clergy at the head of the state."
	elif from_gov == "oligarchy" and (civ.unrest > 0.35 or edu > 0.45) and civ.has_tech("enlightenment"):
		to_gov = "republic" if not civ.has_tech("constitution") else "democratic_republic"
		cause = "Merchants, scholars and artisans united against patrician privilege."
	elif from_gov == "republic" and civ.has_tech("constitution") and edu > 0.5 and civ.stability > 0.55 and float(civ.classes.get("merchants", 0.0)) < 0.12:
		to_gov = "democratic_republic"
		cause = "A constitutional convention widened the franchise beyond property-holders."
	elif from_gov == "republic" and civ.settlement_ids.size() >= 5 and civ.stability > 0.5 and float(civ.classes.get("landowners", 0.0)) > 0.08 and civ.unrest > 0.2:
		to_gov = "democratic_republic" if edu > 0.5 else "federation"
		cause = "Provincial assemblies negotiated a federal charter with the capital."
	elif from_gov == "republic" and float(civ.classes.get("merchants", 0.0)) > 0.10 and civ.treasury > 160.0 and civ.has_tech("banking") and rng.randf() < 0.35:
		to_gov = "merchant_republic"
		cause = "Chartered trading companies bought political control from the assembly."
	elif from_gov == "city_state" and civ.settlement_ids.size() >= 3 and civ.treasury > 120.0 and civ.has_tech("currency"):
		to_gov = "republic" if float(civ.classes.get("landowners", 0.0)) < 0.09 else "oligarchy"
		cause = "The city's growing hinterland required a wider constitution than a single city-state."
	elif from_gov == "theocracy" and edu > 0.5 and civ.secularism > 0.45 and civ.has_tech("enlightenment"):
		to_gov = "republic" if not civ.has_tech("constitution") else "democratic_republic"
		cause = "Secular schools and a rising middle class ended clerical rule."
	elif from_gov == "dictatorship" and civ.legitimacy < 0.55 and civ.has_tech("constitution") and civ.stability > 0.48:
		to_gov = "republic"
		cause = "A negotiated transition restored constitutional government after the strongman's failure."
	elif from_gov == "merchant_republic" and civ.settlement_ids.size() >= 5 and civ.has_tech("bureaucracy") and float(civ.classes.get("merchants", 0.0)) > 0.09:
		to_gov = "federation"
		cause = "Distant trading towns won home rule within a federal charter."
	if to_gov == "" or to_gov == from_gov or not GameData.governments.has(to_gov):
		return
	if rng.randf() > 0.55:
		return
	civ.last_constitutional_year = world.year
	var res: Dictionary = PoliticsSim.reform_government(world, civ, to_gov, cause, false)
	if bool(res.get("ok", false)):
		# PoliticsSim.reform_government owns the constitutional-change event;
		# here we only keep the annual path's shorter cooldown and final legitimacy.
		civ.reform_cooldown = world.tick_count + 120
		civ.legitimacy = clampf(civ.legitimacy + 0.06, 0.0, 1.0)


static func notable_present(civ: CivilizationState, person: NotablePerson) -> bool:
	# Compare by id, not object identity: after a save/load the ruler and the
	# court entry can be separate objects that represent the same person.
	if civ == null or person == null:
		return true
	for n: NotablePerson in civ.notables:
		if n.id == person.id:
			return true
	return false


static func _civ_pop(world: WorldState, civ: CivilizationState) -> float:
	var p: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			p += s.population
	return p


static func _average_education(world: WorldState, civ: CivilizationState) -> float:
	var edu: float = 0.0
	var pop: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			edu += float(s.services.get("education", 0.3)) * s.population
			pop += s.population
	return edu / maxf(1.0, pop)


static func force_change(world: WorldState, civ: CivilizationState, new_gov: String, method: String) -> Dictionary:
	if civ == null or not civ.alive:
		return {"ok": false, "message": "No living realm selected."}
	if not GameData.governments.has(new_gov):
		return {"ok": false, "message": "Unknown government type."}
	if civ.government == new_gov:
		return {"ok": false, "message": "%s is already a %s." % [civ.name, GameData.government_name(new_gov)]}
	var old_gov: String = civ.government
	var cause: String = ""
	match method:
		"election":
			civ.next_election_year = world.year
			civ.government = new_gov
			cause = "A founding election installed the new constitution of %s." % civ.name
		"coup":
			cause = "A military coup dissolved the old %s." % GameData.government_name(old_gov).to_lower()
		"revolution":
			cause = "A popular revolution overthrew the %s." % GameData.government_name(old_gov).to_lower()
		"reform":
			cause = "The government enacted a peaceful constitutional reform."
		_:
			cause = "A sovereign act of the world's maker reshaped the constitution."
	civ.government = new_gov
	civ.reform_cooldown = world.tick_count + 120
	civ.legitimacy = clampf(civ.legitimacy + (0.05 if method in ["election", "reform"] else -0.15), 0.0, 1.0)
	civ.stability = clampf(civ.stability + (0.02 if method in ["election", "reform"] else -0.08), 0.0, 1.0)
	var gdef: Dictionary = GameData.governments.get(new_gov, {})
	if str(gdef.get("succession", "council")) != "hereditary" or method in ["revolution", "coup"]:
		if civ.ruler != null and method in ["coup", "revolution"]:
			var rng: RandomNumberGenerator = world.rng("government")
			var n: NotablePerson = NotableFactory.ruler(world, civ, rng, false, civ.ruler, "took power")
			if civ.ruler != null:
				civ.ruler.alive = true
			civ.ruler = n
			n.history.append("Year %d — Became %s after a %s." % [world.year, civ.ruler_title(), method])
	Effects.refresh(civ)
	world.record_event("politics", "%s becomes a %s" % [civ.name, GameData.government_name(new_gov)],
		"%s replaces its %s with a %s. %s" % [civ.name, GameData.government_name(old_gov).to_lower(), GameData.government_name(new_gov).to_lower(), cause],
		3, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": [cause], "immediate": "Power, titles and succession now follow the new constitution.", "icon": "crown"})
	if civ.ruler != null:
		StatecraftSim.on_ruler_changed(world, civ, civ.ruler, method)
	StatecraftSim.on_government_changed(world, civ, old_gov, true)
	return {"ok": true, "message": "%s is now a %s." % [civ.name, GameData.government_name(new_gov)]}
