class_name ProgressSim
extends RefCounted
## Late-game progression. Once a realm has mastered every known technology,
## its scholars, treasury, and public stores can undertake Great Works:
## one-at-a-time national projects that take years and leave lasting effects.


static func is_mastered(civ: CivilizationState) -> bool:
	return TechnologySim.is_fully_learned(civ)


const TRADITION_NAMES: Dictionary = {
	"commerce": "Commerce and Communications",
	"industry": "Industry and Enterprise",
	"civic": "Civic and Culture",
}
# Numbers quoted in docs/REALISM.md. Refactored code reads these keys.
const WORK_PROGRESS: Dictionary = {
	"base": 0.6, "research_share": 0.10, "capstone_research_cap": 5.0,
	"capstone_effort": 6000.0, "admin_share": 0.7, "monthly_pace": 1.22,
	"capstone_finish_threshold": 0.9, "capstone_finish_boost": 2.0,
}


static func work_progress_for(research_points: float, admin_term: float, capstone: bool) -> float:
	var p: Dictionary = WORK_PROGRESS
	var research_part: float = research_points * float(p["research_share"])
	if capstone:
		research_part = minf(research_part, float(p["capstone_research_cap"]))
	return float(p["base"]) + research_part + admin_term * float(p["admin_share"])


static func completed_count(civ: CivilizationState) -> int:
	var n: int = 0
	for wid: String in civ.great_works:
		if bool(civ.great_works[wid]) and GameData.great_works.has(wid):
			n += 1
	return n


static func work_branch(wid: String) -> String:
	return str(GameData.great_works.get(wid, {}).get("branch", ""))


static func ensure_monuments(world: WorldState) -> void:
	# Backfill monuments once for legacy saves created before monuments existed.
	# Each realm is handled once; monuments then remain on the settlement where
	# they were raised, even if the realm later loses or abandons the capital.
	if world == null:
		return
	for civ: CivilizationState in world.civs:
		if civ.monuments_placed:
			continue
		civ.monuments_placed = true
		var cap: SettlementState = world.settlement(civ.capital_id)
		if cap == null:
			continue
		for wid: String in civ.great_works:
			if bool(civ.great_works[wid]) and GameData.great_works.has(wid) and not cap.monuments.has(wid):
				cap.monuments.append(wid)


static func tradition_name(branch: String) -> String:
	if branch == "":
		return "No tradition"
	return str(TRADITION_NAMES.get(branch, branch.capitalize()))


static func reconcile_tradition(civ: CivilizationState) -> String:
	if civ == null:
		return ""
	if civ.great_work_tradition != "":
		return civ.great_work_tradition
	# Legacy saves have no tradition field. An active branch project defines the
	# tradition under construction (and _complete_work persists it when it finishes);
	# otherwise infer it only when every completed branch work belongs to one
	# tradition. Mixed legacy saves with no active branch work keep an open choice.
	var active_branch: String = work_branch(civ.active_great_work)
	if active_branch != "":
		return active_branch
	var found: String = ""
	for wid: String in civ.great_works:
		if not bool(civ.great_works[wid]):
			continue
		var b: String = work_branch(wid)
		if b == "":
			continue
		if found == "":
			found = b
		elif found != b:
			return ""
	return found


static func foreclosed_work_count(civ: CivilizationState) -> int:
	if civ == null:
		return 0
	var tradition: String = reconcile_tradition(civ)
	if tradition == "":
		return 0
	var n: int = 0
	for wid: String in GameData.great_works:
		if bool(civ.great_works.get(wid, false)):
			continue
		var b: String = work_branch(wid)
		if b != "" and b != tradition:
			n += 1
	return n


static func accessible_work_count(civ: CivilizationState) -> int:
	if civ == null:
		return 0
	var tradition: String = reconcile_tradition(civ)
	var n: int = 0
	for wid: String in GameData.great_works:
		var b: String = work_branch(wid)
		if b == "" or tradition == "" or b == tradition:
			n += 1
	return n


static func work_target_count(civ: CivilizationState) -> int:
	return maxi(accessible_work_count(civ), completed_count(civ))


static func has_unfinished_accessible_work(civ: CivilizationState) -> bool:
	if civ == null:
		return false
	var tradition: String = reconcile_tradition(civ)
	for wid: String in GameData.great_works:
		if bool(civ.great_works.get(wid, false)):
			continue
		var b: String = work_branch(wid)
		if b == "" or tradition == "" or b == tradition:
			return true
	return false


static func tradition_affinity(civ: CivilizationState, branch: String) -> float:
	if civ == null:
		return 0.0
	var pers: Dictionary = civ.personality
	var industrious: float = float(pers.get("industrious", 0.5))
	var martial: float = float(pers.get("martial", 0.5))
	var expansive: float = float(pers.get("expansive", 0.5))
	var diplomatic: float = float(pers.get("diplomatic", 0.5))
	var scholarly: float = float(pers.get("scholarly", 0.5))
	var piety: float = float(pers.get("piety", 0.5))
	match branch:
		"commerce":
			return (industrious - 0.5) * 0.3 + (diplomatic - 0.5) * 0.8 + Effects.ai_bias(civ, "wealth") * 0.7
		"industry":
			return (industrious - 0.5) * 0.45 + (martial - 0.5) * 1.0 + (expansive - 0.5) * 0.5 + Effects.ai_bias(civ, "military") * 0.3
		"civic":
			return (scholarly - 0.5) * 0.8 + (piety - 0.5) * 0.6 + Effects.ai_bias(civ, "culture") * 0.6 + Effects.ai_bias(civ, "research") * 0.4 + maxf(0.0, 0.64 - civ.stability) * 1.2
	return 0.0


static func work_cost(world: WorldState, civ: CivilizationState, wid: String) -> Dictionary:
	var def: Dictionary = GameData.great_works.get(wid, {})
	if def.is_empty():
		return {"gold": 0.0, "goods": {}}
	var scale: float = 1.0 + 0.02 * float(civ.settlement_ids.size())
	var goods: Dictionary = {}
	for gid: String in def.get("goods", {}):
		goods[gid] = float(def["goods"][gid])
	return {"gold": ceil(float(def.get("gold", 0.0)) * scale * 0.5 * 100.0) / 100.0, "goods": goods}


static func _realm_stock(world: WorldState, civ: CivilizationState, gid: String) -> float:
	var total: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			total += float(s.inventory.get(gid, 0.0))
	return total


static func _ordered_settlements(world: WorldState, civ: CivilizationState) -> Array[SettlementState]:
	var out: Array[SettlementState] = []
	var cap: SettlementState = world.settlement(civ.capital_id)
	if cap != null and cap.civ_id == civ.id:
		out.append(cap)
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id and not out.has(s):
			out.append(s)
	return out


static func can_start_work(world: WorldState, civ: CivilizationState, wid: String) -> Dictionary:
	if not civ.alive:
		return {"ok": false, "reason": "This realm no longer exists."}
	if not GameData.great_works.has(wid):
		return {"ok": false, "reason": "Unknown Great Work."}
	var def: Dictionary = GameData.great_works[wid]
	if bool(civ.great_works.get(wid, false)):
		return {"ok": false, "reason": "The %s is already complete." % str(def.get("name", wid))}
	if not is_mastered(civ):
		return {"ok": false, "reason": "Requires mastery of all %d known sciences." % GameData.technologies.size()}
	if civ.active_great_work != "":
		return {"ok": false, "reason": "%s is already under construction." % str(GameData.great_works.get(civ.active_great_work, {}).get("name", "Another Great Work"))}
	var branch: String = str(def.get("branch", ""))
	var current_tradition: String = reconcile_tradition(civ)
	if branch != "" and current_tradition != "" and current_tradition != branch:
		return {"ok": false, "reason": "This realm follows the %s tradition and cannot begin %s works." % [tradition_name(current_tradition), tradition_name(branch)]}
	var min_works: int = int(def.get("min_works", 0))
	var done: int = completed_count(civ)
	if done < min_works:
		return {"ok": false, "reason": "Needs %d completed Great Works first (%d of %d)." % [min_works, done, min_works]}
	var cost: Dictionary = work_cost(world, civ, wid)
	var missing: Array[String] = []
	if civ.treasury < float(cost["gold"]):
		missing.append("%d gold" % int(ceil(float(cost["gold"]) - civ.treasury)))
	for gid: String in cost.get("goods", {}):
		var have: float = _realm_stock(world, civ, gid)
		if have < float(cost["goods"][gid]):
			missing.append("%d %s" % [int(ceil(float(cost["goods"][gid]) - have)), GameData.resource_name(gid).to_lower()])
	if not missing.is_empty():
		return {"ok": false, "reason": "Lacks " + ", ".join(missing) + ".", "cost": cost}
	return {"ok": true, "reason": "", "cost": cost}


static func _pay_goods(world: WorldState, civ: CivilizationState, goods: Dictionary) -> void:
	for gid: String in goods:
		var remaining: float = float(goods[gid])
		for s: SettlementState in _ordered_settlements(world, civ):
			if remaining <= 0.0:
				break
			var have: float = float(s.inventory.get(gid, 0.0))
			if have <= 0.0:
				continue
			var take: float = minf(have, remaining)
			s.inventory[gid] = maxf(0.0, have - take)
			remaining -= take


static func start_work(world: WorldState, civ: CivilizationState, wid: String, player: bool = false) -> Dictionary:
	var chk: Dictionary = can_start_work(world, civ, wid)
	if not bool(chk["ok"]):
		return {"ok": false, "message": str(chk["reason"])}
	var def: Dictionary = GameData.great_works[wid]
	var cost: Dictionary = chk["cost"]
	var branch: String = str(def.get("branch", ""))
	var current_tradition: String = reconcile_tradition(civ)
	var begins_tradition: bool = branch != "" and current_tradition == ""
	civ.treasury = maxf(0.0, civ.treasury - float(cost["gold"]))
	_pay_goods(world, civ, cost.get("goods", {}))
	if branch != "":
		civ.great_work_tradition = branch
	civ.active_great_work = wid
	civ.great_work_progress = 0.0
	var cap: SettlementState = world.settlement(civ.capital_id)
	if cap == null:
		for sid: int in civ.settlement_ids:
			cap = world.settlement(sid)
			if cap != null:
				break
	var loc: String = cap.name if cap != null else civ.name
	var region_id: int = cap.region_id if cap != null else -1
	var why: Array[String] = []
	var cause_ids: Array[int] = []
	if civ.mastery_event_id > 0:
		why.append("%s has mastered all %d known sciences." % [civ.name, GameData.technologies.size()])
		cause_ids.append(civ.mastery_event_id)
	else:
		why.append("The realm has mastered every known science.")
	if begins_tradition:
		why.append("This work begins the realm's %s tradition. Rival traditions are now closed to it." % tradition_name(branch))
	var done: int = completed_count(civ)
	if int(def.get("min_works", 0)) > 0:
		why.append("%d earlier Great Works gave the realm the hands and tools for a larger one." % done)
	if civ.last_great_work_event > 0 and not cause_ids.has(civ.last_great_work_event):
		cause_ids.append(civ.last_great_work_event)
	if player:
		why.append("The ruler ordered the work and the treasury and public stores met its cost.")
	else:
		why.append("The council judged the time right and the treasury and public stores met its cost.")
	var eff_text: String = TechnologySim.effects_summary(def.get("effects", {}))
	if eff_text == "":
		eff_text = "lasting improvements for the realm"
	var eid: int = world.record_event("work", "%s begins the %s" % [civ.name, str(def.get("name", wid))],
		"%s has begun the %s. %s Work will take years and will draw on scholars, engineers, and public stores." % [civ.name, str(def.get("name", wid)), str(def.get("description", ""))],
		2, {"civ_ids": [civ.id], "settlement_id": cap.id if cap != null else -1, "region_id": region_id,
			"causes": why, "cause_ids": cause_ids,
			"immediate": "When complete it will give %s." % eff_text,
			"location": loc, "icon": "hammer"})
	civ.great_work_start_event = eid
	civ.log_decision("Began the %s — a Great Work of the realm." % str(def.get("name", wid)), world.year)
	if cap != null:
		cap.add_history("Year %d — Work began on the %s." % [world.year, str(def.get("name", wid))])
	if civ.ruler != null:
		civ.ruler.add_history("Year %d — Ordered work to begin on the %s." % [world.year, str(def.get("name", wid))])
	return {"ok": true, "message": "Work begins on the %s in %s." % [str(def.get("name", wid)), loc], "event_id": eid}


static func _is_capstone(wid: String) -> bool:
	var def: Dictionary = GameData.great_works.get(wid, {})
	return float(def.get("effort", 0.0)) >= float(WORK_PROGRESS["capstone_effort"])


static func monthly_progress(world: WorldState, civ: CivilizationState) -> float:
	# Research keeps its value after the last discovery: scholars and engineers
	# now turn study into progress on the realm's active Great Work.
	var admin_sum: float = 1.0
	var n: int = 0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			admin_sum += float(s.services.get("admin_efficiency", 1.0))
			n += 1
	var admin_term: float = admin_sum / float(maxi(1, n))
	var pace: float = work_progress_for(TechnologySim.research_points(world, civ), admin_term, _is_capstone(civ.active_great_work)) * float(WORK_PROGRESS["monthly_pace"])
	# A capstone in its last tenth draws on every guild and store in a final push,
	# pressing on through weather until it is done.
	var final_push: bool = false
	if _is_capstone(civ.active_great_work):
		var def: Dictionary = GameData.great_works.get(civ.active_great_work, {})
		var effort: float = float(def.get("effort", 0.0))
		if effort > 0.0 and civ.great_work_progress >= effort * float(WORK_PROGRESS["capstone_finish_threshold"]):
			pace *= float(WORK_PROGRESS["capstone_finish_boost"])
			final_push = true
	if not final_push:
		pace *= PlanetSim.construction_factor(world, civ)
	return pace


static func simulate_month(world: WorldState) -> void:
	for civ: CivilizationState in world.civs:
		if not civ.alive or not is_mastered(civ):
			continue
		_ensure_mastery_event(world, civ)
		if civ.active_great_work == "":
			if not Simulation.is_player_controlled(world, civ):
				_consider_start(world, civ)
			continue
		if not GameData.great_works.has(civ.active_great_work):
			civ.active_great_work = ""
			civ.great_work_progress = 0.0
			continue
		var def: Dictionary = GameData.great_works[civ.active_great_work]
		civ.great_work_progress = maxf(0.0, civ.great_work_progress + monthly_progress(world, civ))
		if civ.great_work_progress >= float(def.get("effort", 500.0)):
			_complete_work(world, civ)


static func _complete_work(world: WorldState, civ: CivilizationState, extra_cause_id: int = 0, god_raised: bool = false) -> Dictionary:
	var wid: String = civ.active_great_work
	if wid == "" or not GameData.great_works.has(wid):
		return {"completed": false}
	var def: Dictionary = GameData.great_works[wid]
	var wname: String = str(def.get("name", wid))
	var start_event: int = civ.great_work_start_event
	var start_ev: Dictionary = Chronicle.event_by_id(world, start_event)
	var has_start_event: bool = not start_ev.is_empty()
	var duration: int = 0
	if has_start_event:
		duration = maxi(1, world.year - int(start_ev.get("year", world.year)))
	var span_text: String = "After long effort,"
	if has_start_event:
		span_text = "After %d %s," % [duration, "year" if duration == 1 else "years"]
	if god_raised:
		span_text = "By divine command,"
	var completed_branch: String = work_branch(wid)
	if completed_branch != "" and civ.great_work_tradition == "":
		# Legacy saves with a completed rival work and an active branch project
		# resolve to that active project's tradition once it completes.
		civ.great_work_tradition = completed_branch
	civ.great_works[wid] = true
	civ.monuments_placed = true
	civ.active_great_work = ""
	civ.great_work_progress = 0.0
	civ.great_work_start_event = 0
	civ.prestige += float(def.get("prestige", 6.0))
	Effects.refresh(civ)
	var first_key: String = "great_work_" + wid
	var first_world: bool = not bool(world.first_buildings.get(first_key, false))
	if first_world:
		world.first_buildings[first_key] = true
	var cap: SettlementState = world.settlement(civ.capital_id)
	var loc: String = cap.name if cap != null else civ.name
	var region_id: int = cap.region_id if cap != null else -1
	var eff_text: String = TechnologySim.effects_summary(def.get("effects", {}))
	var causes: Array[String] = ["%s invested years of scholarly and public effort in the %s." % [civ.name, wname]]
	if god_raised:
		causes = ["A divine command raised the %s without years of labour." % wname]
	var cause_ids: Array[int] = []
	if not god_raised and start_event > 0 and has_start_event:
		cause_ids.append(start_event)
	if extra_cause_id > 0 and not cause_ids.has(extra_cause_id):
		cause_ids.append(extra_cause_id)
	if not god_raised and civ.mastery_event_id > 0 and not cause_ids.has(civ.mastery_event_id):
		cause_ids.append(civ.mastery_event_id)
	var title: String = "%s completes the %s" % [civ.name, wname]
	if first_world:
		title = "%s completes the first %s in the world" % [civ.name, wname]
	if god_raised:
		title = "%s raises the %s by divine will" % [civ.name, wname]
		if first_world:
			title = "%s raises the first %s in the world by divine will" % [civ.name, wname]
	var body_text: String = "%s %s has completed the %s in %s." % [span_text, civ.name, wname, loc]
	if god_raised:
		body_text = "By divine command, %s raised the %s in %s." % [civ.name, wname, loc]
	var eid: int = world.record_event("work", title,
		"%s %s %s" % [body_text, str(def.get("description", "")), "It will long serve the realm: %s." % eff_text],
		3, {"civ_ids": [civ.id], "settlement_id": cap.id if cap != null else -1, "region_id": region_id,
			"causes": causes, "cause_ids": cause_ids,
			"immediate": "The realm gains %s and %d prestige." % [eff_text, int(round(float(def.get("prestige", 6.0))))],
			"location": loc, "icon": "sun"})
	civ.last_great_work_event = eid
	if god_raised:
		civ.log_decision("Raised the %s by divine will — %d prestige won." % [wname, int(round(float(def.get("prestige", 6.0))))], world.year)
	else:
		civ.log_decision("Completed the %s — %d prestige won." % [wname, int(round(float(def.get("prestige", 6.0))))], world.year)
	if cap != null:
		# The completed work becomes a standing monument on the map and in the
		# settlement panel. It stays there regardless of later conquest.
		if not cap.monuments.has(wid):
			cap.monuments.append(wid)
		if god_raised:
			cap.add_history("Year %d — The %s was raised as a monument by divine will." % [world.year, wname])
		else:
			cap.add_history("Year %d — The %s was completed." % [world.year, wname])
	if civ.ruler != null:
		if god_raised:
			civ.ruler.add_history("Year %d — Saw the %s raised by divine will." % [world.year, wname])
		else:
			civ.ruler.add_history("Year %d — Saw the %s completed." % [world.year, wname])
	return {"completed": true, "event_id": eid, "work_id": wid}


static func add_progress(world: WorldState, civ: CivilizationState, amount: float, extra_cause_id: int = 0) -> Dictionary:
	if civ == null or not civ.alive or civ.active_great_work == "" or not GameData.great_works.has(civ.active_great_work):
		return {"completed": false, "progress": civ.great_work_progress if civ != null else 0.0, "effort": 0.0}
	var def: Dictionary = GameData.great_works[civ.active_great_work]
	civ.great_work_progress = maxf(0.0, civ.great_work_progress + amount)
	var effort: float = float(def.get("effort", 500.0))
	if civ.great_work_progress >= effort:
		var res: Dictionary = _complete_work(world, civ, extra_cause_id)
		res["progress"] = effort
		res["effort"] = effort
		return res
	return {"completed": false, "progress": civ.great_work_progress, "effort": effort}


static func _ensure_mastery_event(world: WorldState, civ: CivilizationState) -> void:
	if civ.mastery_event_id > 0:
		return
	TechnologySim.record_mastery_event(world, civ, 0)


static func _consider_start(world: WorldState, civ: CivilizationState) -> void:
	if civ.active_great_work != "" or civ.stability < 0.42 or civ.food_security < 0.85 or civ.war_exhaustion > 0.5:
		return
	# AI decision pacing: after mastery a court needs time to survey, plan and
	# commission its first great project before builders break ground. This is
	# deliberate AI pacing (players choose their own start through the UI), and
	# it keeps late-game Great Works spread across several decades.
	if not Simulation.is_player_controlled(world, civ) and civ.mastery_event_id > 0:
		var mev: Dictionary = Chronicle.event_by_id(world, civ.mastery_event_id)
		if not mev.is_empty() and int(mev.get("year", 0)) > 0 and world.year - int(mev["year"]) < 12:
			return
		# After each completed project the court rests, surveys its works and
			# gathers stores again before commissioning the next one (45 months).
		if civ.last_great_work_event > 0:
			var lev: Dictionary = Chronicle.event_by_id(world, civ.last_great_work_event)
			if not lev.is_empty() and int(lev.get("year", 0)) > 0:
				var done_month: int = int(lev.get("year", 0)) * 12 + int(lev.get("month", 0))
				if world.year * 12 + world.month - done_month < 45:
					return
	var rng: RandomNumberGenerator = world.rng("progress")
	var best_wid: String = ""
	var best_score: float = 0.92
	for wid: String in GameData.great_works:
		if bool(civ.great_works.get(wid, false)):
			continue
		var chk: Dictionary = can_start_work(world, civ, wid)
		if not bool(chk["ok"]):
			continue
		var cost: Dictionary = chk["cost"]
		var reserve: float = 40.0 + 4.0 * float(civ.settlement_ids.size())
		if civ.treasury < float(cost["gold"]) + reserve:
			continue
		var score: float = work_utility(world, civ, wid) + rng.randf_range(-0.28, 0.28)
		if score > best_score:
			best_score = score
			best_wid = wid
	if best_wid == "":
		return
	start_work(world, civ, best_wid, false)


static func work_utility(world: WorldState, civ: CivilizationState, wid: String) -> float:
	var def: Dictionary = GameData.great_works.get(wid, {})
	var effects: Dictionary = def.get("effects", {})
	var pers: Dictionary = civ.personality
	var score: float = 0.35 + float(def.get("min_works", 0)) * 0.22 + float(completed_count(civ)) * 0.04
	var scholarly: float = float(pers.get("scholarly", 0.5))
	var industrious: float = float(pers.get("industrious", 0.5))
	var piety: float = float(pers.get("piety", 0.5))
	var health_sum: float = 0.0
	var count: int = 0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			health_sum += float(s.services.get("health", 0.5))
			count += 1
	var avg_health: float = health_sum / float(maxi(1, count))
	var over: float = PoliticsSim.overstretch(world, civ)
	var branch: String = str(def.get("branch", ""))
	if branch != "":
		score += tradition_affinity(civ, branch) * 2.5
	for key: String in effects:
		var v: float = float(effects[key])
		match key:
			"research_rate", "education":
				score += v * (1.1 + scholarly * 1.8)
			"scholar_satisfaction":
				score += v * (1.0 + scholarly * 1.5)
			"health", "plague_resistance", "water_efficiency":
				score += v * (1.2 + maxf(0.0, 0.78 - avg_health) * 4.0 + Effects.ai_bias(civ, "welfare") * 0.7)
			"farm_output", "soil_recovery", "drought_resistance", "food_reserve":
				score += v * (1.1 + maxf(0.0, 1.0 - civ.food_security) * 4.0)
			"commerce", "tax_efficiency", "building_discount", "trade_capacity":
				score += v * (1.1 + (0.6 if civ.treasury < 1200.0 else 0.0) + industrious * 0.6 + Effects.ai_bias(civ, "wealth") * 0.5)
			"industry_efficiency", "tools_output", "smelter_output", "mine_output", "infrastructure":
				score += v * (1.0 + industrious * 0.9)
			"admin", "stability", "legitimacy":
				score += v * (1.2 + maxf(0.0, 0.64 - civ.stability) * 3.5 + over * 2.5)
			"culture", "culture_spread":
				score += v * (0.9 + piety * 1.0 + Effects.ai_bias(civ, "culture") * 0.4)
			_:
				score += v * 0.8
	return score
