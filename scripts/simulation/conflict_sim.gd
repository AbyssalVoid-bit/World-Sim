class_name ConflictSim
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
## Abstract strategic conflict: war declarations, quarterly battles, casualties,
## occupation of border districts, peace treaties, and state collapse.

# Numbers quoted in docs/REALISM.md. Refactored code reads these keys.
const WAR_RULES: Dictionary = {
	"min_military": 3.0, "declare_cooldown_ticks": 144, "peace_cooldown_ticks": 180,
	"ai_exhaustion_limit": 0.38, "ai_stability_min": 0.36, "ai_treasury_min": 22.0,
	"exhaustion_gain": 0.013, "exhaustion_leader_bonus": 0.006,
	"exhaustion_gap": 10.0, "exhaustion_cap": 1.2,
	"peace_exhaustion": 0.95, "peace_years": 12, "surrender_warscore": 92.0,
	"truce_base_years": 12, "truce_per_prior_war": 4, "truce_cap_years": 32,
	"prior_war_window_years": 60,
}


static func next_exhaustion_for(current: float, side_warscore: float) -> float:
	var r: Dictionary = WAR_RULES
	var raised: float = current + float(r["exhaustion_gain"])
	if side_warscore < -float(r["exhaustion_gap"]):
		raised += float(r["exhaustion_leader_bonus"])
	return clampf(raised, 0.0, float(r["exhaustion_cap"]))


static func war_peace_reason_for(exhaustion_att: float, exhaustion_def: float, duration_years: int, warscore: float) -> String:
	var r: Dictionary = WAR_RULES
	if (exhaustion_att >= float(r["peace_exhaustion"]) and exhaustion_def >= float(r["peace_exhaustion"])) or duration_years >= int(r["peace_years"]):
		return "exhausted"
	if absf(warscore) >= float(r["surrender_warscore"]):
		return "broken"
	return ""


static func civ_at_war(world: WorldState, cid: int) -> bool:
	for w: WarState in world.wars:
		if w.active and (w.attacker == cid or w.defender == cid):
			return true
	return false


static func war_perspective(war: WarState, cid: int) -> float:
	return war.warscore if war.attacker == cid else -war.warscore


static func war_exhaustion_for(war: WarState, cid: int) -> float:
	return war.exhaustion_att if war.attacker == cid else war.exhaustion_def


static func total_pop(world: WorldState, civ: CivilizationState) -> float:
	var total: float = 0.0
	for sid: int in civ.settlement_ids:
		var s: SettlementState = world.settlement(sid)
		if s != null and s.civ_id == civ.id:
			total += s.population
	return total


static func can_declare_war(world: WorldState, attacker: CivilizationState, defender: CivilizationState) -> Dictionary:
	if not attacker.alive or not defender.alive:
		return {"ok": false, "reason": "One of the realms no longer exists."}
	if attacker.id == defender.id:
		return {"ok": false, "reason": "A realm cannot declare war on itself."}
	if world.at_war(attacker.id, defender.id):
		return {"ok": false, "reason": "War already rages between you."}
	if float(attacker.truces.get(str(defender.id), 0.0)) > float(world.year):
		return {"ok": false, "reason": "A truce holds until year %d." % int(attacker.truces.get(str(defender.id), 0.0))}
	if attacker.military < float(WAR_RULES["min_military"]):
		return {"ok": false, "reason": "The army is too weak to campaign."}
	if defender.overlord_id == attacker.id:
		return {"ok": false, "reason": "%s is your %s. Release it from subjection before making war." % [defender.name, defender.subject_type if defender.subject_type != "" else "subject"]}
	if attacker.overlord_id == defender.id:
		return {"ok": false, "reason": "%s is your overlord. Break free before you can make war on it." % defender.name}
	return {"ok": true, "reason": ""}


static func declare_war(world: WorldState, attacker_id: int, defender_id: int, causes: Array = [], cause_ids: Array = [], depth: int = 0) -> WarState:
	var attacker: CivilizationState = world.civ(attacker_id)
	var defender: CivilizationState = world.civ(defender_id)
	if attacker == null or defender == null:
		return null
	var check: Dictionary = can_declare_war(world, attacker, defender)
	if not bool(check["ok"]):
		return null
	var war: WarState = WarState.new()
	war.id = world.next_war_id
	world.next_war_id += 1
	war.attacker = attacker_id
	war.defender = defender_id
	war.start_year = world.year
	war.start_month = world.month
	war.active = true
	for c: Variant in causes:
		war.cause.append(str(c))
	for cid: Variant in cause_ids:
		war.cause_ids.append(int(cid))
	if war.cause.is_empty():
		war.cause.append("Old grievances and rival ambitions.")
	# Tear up existing pacts.
	var cause_extra: Array[String] = []
	var key_d: String = str(defender_id)
	var key_a: String = str(attacker_id)
	if attacker.treaty_with(defender_id, "non_aggression"):
		attacker.treaties[key_d]["non_aggression"] = false
		defender.treaties[key_a]["non_aggression"] = false
		cause_extra.append("%s tore up the non-aggression pact." % attacker.name)
		attacker.legitimacy = clampf(attacker.legitimacy - 0.05, 0.0, 1.0)
	if attacker.treaty_with(defender_id, "alliance"):
		attacker.treaties[key_d]["alliance"] = false
		defender.treaties[key_a]["alliance"] = false
		cause_extra.append("%s betrayed its alliance with %s." % [attacker.name, defender.name])
		attacker.legitimacy = clampf(attacker.legitimacy - 0.08, 0.0, 1.0)
		attacker.prestige = maxf(0.0, attacker.prestige - 6.0)
	# Trade collapses when war begins.
	if attacker.treaty_with(defender_id, "trade"):
		attacker.treaties[key_d]["trade"] = false
		defender.treaties[key_a]["trade"] = false
	for c: String in cause_extra:
		war.cause.append(c)
	world.wars.append(war)
	DiplomacySim.update_relation(world, attacker, defender, true)
	DiplomacySim.update_relation(world, defender, attacker, true)
	attacker.war_cooldown = world.tick_count + int(WAR_RULES["declare_cooldown_ticks"])
	attacker.log_decision("Declared war on %s: %s" % [defender.name, war.cause[0]], world.year)
	defender.log_decision("%s declared war on us: %s" % [attacker.name, war.cause[0]], world.year)
	var cap: SettlementState = world.settlement(defender.capital_id)
	var eid: int = world.record_event("war", "%s declares war on %s" % [attacker.name, defender.name],
		"Armies muster in %s. The government of %s declares war on %s. %s" % [attacker.name, attacker.name, defender.name, war.cause[0]],
		3, {"civ_ids": [attacker_id, defender_id], "settlement_id": defender.capital_id,
		"region_id": cap.region_id if cap != null else -1, "causes": war.cause.duplicate(), "cause_ids": war.cause_ids.duplicate(),
		"immediate": "Trade between the two realms stops. Soldiers march and frontier districts prepare for raids.",
		"location": "%s & %s" % [attacker.name, defender.name], "icon": "sword"})
	war.start_event_id = eid
	if attacker.ruler != null:
		attacker.ruler.add_history("Year %d — Declared war on %s." % [world.year, defender.name])
	# Allies of the defender may answer the call to arms.
	StatecraftSim.on_war_declared(world, attacker, defender)
	if depth == 0:
		_call_allies(world, attacker, defender, eid)
	return war


static func _call_allies(world: WorldState, attacker: CivilizationState, defender: CivilizationState, war_event: int) -> void:
	for ally: CivilizationState in world.civs:
		if not ally.alive or ally.id == attacker.id or ally.id == defender.id:
			continue
		if Simulation.is_player_controlled(world, ally):
			continue
		if world.at_war(ally.id, attacker.id):
			continue
		var subject_reason: String = StatecraftSim.subject_call_reason(world, ally, defender, attacker)
		var allied: bool = ally.treaty_with(defender.id, "alliance") and defender.treaty_with(ally.id, "alliance")
		if subject_reason == "":
			if not allied:
				continue
			if ally.relation_with(defender.id) < 48.0:
				continue
			if ally.treaty_with(attacker.id, "non_aggression"):
				continue
		var causes: Array[String] = []
		if subject_reason != "":
			causes.append(subject_reason)
		if allied and subject_reason == "":
			causes.append("The alliance with %s bound %s to answer a call to arms." % [defender.name, ally.name])
		declare_war(world, ally.id, attacker.id, causes, [war_event], 1)


static func simulate_month(world: WorldState) -> void:
	# First-class armies march, fight and besiege on the map; internal revolts
	# check their win conditions.
	var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
	ArmySim.monthly_step(world)
	if Prof.enabled: Prof.add("conflict.army", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	CivilWarSim.monthly_step(world)
	if Prof.enabled: Prof.add("conflict.civil_war", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	for wi: int in range(world.wars.size()):
		var war: WarState = world.wars[wi]
		if not war.active:
			continue
		var attacker: CivilizationState = world.civ(war.attacker)
		var defender: CivilizationState = world.civ(war.defender)
		if attacker == null or defender == null or not attacker.alive or not defender.alive:
			war.active = false
			continue
		# Attrition and war weariness.
		war.exhaustion_att = next_exhaustion_for(war.exhaustion_att, war_perspective(war, war.attacker))
		war.exhaustion_def = next_exhaustion_for(war.exhaustion_def, war_perspective(war, war.defender))
		# High exhaustion on both sides or a very long war ends in a negotiated peace.
		if war.active:
			var duration: int = world.year - war.start_year
			var peace_reason: String = war_peace_reason_for(war.exhaustion_att, war.exhaustion_def, duration, war.warscore)
			if peace_reason == "exhausted":
				make_peace(world, war, "Both sides were exhausted after %d years of war." % duration, false)
			elif peace_reason == "broken":
				make_peace(world, war, "One side broke completely and accepted terms.", false)
	if Prof.enabled: Prof.add("conflict.wars", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	# Reflect active wars in civilization war exhaustion.
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		var max_exh: float = 0.0
		for w: WarState in world.wars:
			if w.active and (w.attacker == c.id or w.defender == c.id):
				max_exh = maxf(max_exh, war_exhaustion_for(w, c.id))
		if max_exh > 0.0:
			c.war_exhaustion = clampf(maxf(c.war_exhaustion * 0.9, max_exh), 0.0, 1.0)
	if Prof.enabled: Prof.add("conflict.exhaustion", _pt)


static func _latest_war_event_id(world: WorldState, war: WarState) -> int:
	if war.start_event_id <= 0:
		return 0
	var attacker_id: int = war.attacker
	var defender_id: int = war.defender
	var count: int = world.events.size()
	var lowest: int = maxi(0, count - 500)
	for idx: int in range(count - 1, lowest - 1, -1):
		var ev: Dictionary = world.events[idx]
		var eid: int = int(ev.get("id", 0))
		if eid <= war.start_event_id:
			break
		if str(ev.get("type", "")) != "war":
			continue
		var civs: Array = ev.get("civ_ids", [])
		if civs.has(attacker_id) and civs.has(defender_id):
			return eid
	return 0


static func _war_cause_ids(world: WorldState, war: WarState, extra: Array[int] = []) -> Array[int]:
	var ids: Array[int] = []
	if war.start_event_id > 0:
		ids.append(war.start_event_id)
	var latest: int = _latest_war_event_id(world, war)
	if latest > 0 and not ids.has(latest):
		ids.append(latest)
	for eid: int in extra:
		if eid > 0 and not ids.has(eid):
			ids.append(eid)
	return ids


static func _seize_region(world: WorldState, war: WarState, winner_id: int, loser_id: int, mark_occupied: bool = true) -> bool:
	var winner: CivilizationState = world.civ(winner_id)
	var loser: CivilizationState = world.civ(loser_id)
	if winner == null or loser == null or not loser.alive:
		return false
	var candidates: Array[RegionState] = []
	for r: RegionState in world.regions:
		if r.owner == loser_id and r.land:
			candidates.append(r)
	if candidates.is_empty():
		return false
	var best: RegionState = null
	var best_score: float = -999.0
	var winner_cap: SettlementState = world.settlement(winner.capital_id)
	var cap_region: int = winner_cap.region_id if winner_cap != null else -1
	for r: RegionState in candidates:
		var adjacent_winner: bool = false
		for nid: int in r.neighbors:
			var n: RegionState = world.region(nid)
			if n != null and n.owner == winner_id:
				adjacent_winner = true
				break
		var score: float = 0.0
		if adjacent_winner:
			score += 12.0
		if r.settlement_id >= 0:
			score += 7.0
			if r.settlement_id == loser.capital_id:
				score += 2.0
		# Prefer footholds near the winner's capital.
		score -= world.hex_distance(r.id, cap_region) * 0.05
		if score > best_score:
			best_score = score
			best = r
	if best == null:
		return false
	var region_id: int = best.id
	var sett_id: int = best.settlement_id
	var region_name: String = ""
	var captured_settlement: SettlementState = null
	var prev_owner: int = best.owner
	world.set_region_owner(region_id, winner_id)
	if mark_occupied:
		best.occupied_from = prev_owner
		best.occupied_year = world.year
	else:
		best.occupied_from = -1
		best.occupied_year = -1
	if sett_id >= 0:
		captured_settlement = world.settlement(sett_id)
		if captured_settlement != null:
			region_name = captured_settlement.name
			captured_settlement.civ_id = winner_id
			captured_settlement.satisfaction = clampf(captured_settlement.satisfaction - 0.08, 0.0, 1.0)
			captured_settlement.unrest = clampf(captured_settlement.unrest + 0.12, 0.0, 1.0)
			captured_settlement.add_history("Year %d — Captured by %s." % [world.year, winner.name])
			var loot: float = loser.treasury * 0.12
			loser.treasury = maxf(0.0, loser.treasury - loot)
			winner.treasury += loot
	else:
		# Name the district after its closest settlement for readable history.
		var r: RegionState = world.region(region_id)
		region_name = r.biome_display() if r != null else "border district"
	# Relocate the loser's capital if needed and detect collapse.
	world.rebuild_civ_settlement_lists()
	if captured_settlement != null and captured_settlement.id == loser.capital_id:
		var new_capital: int = -1
		for sid: int in loser.settlement_ids:
			var s: SettlementState = world.settlement(sid)
			if s != null and s.civ_id == loser.id:
				new_capital = sid
				break
		loser.capital_id = new_capital
	var loser_still: bool = false
	for s: SettlementState in world.settlements:
		if s.civ_id == loser.id and s.population > 0.0:
			loser_still = true
			break
	var title: String = ""
	var text: String = ""
	if captured_settlement != null:
		title = "%s captures %s" % [winner.name, captured_settlement.name]
		text = "After %d battles, armies of %s have taken %s from %s. The town's streets are under new rule and the old treasury has been plundered." % [war.battles, winner.name, captured_settlement.name, loser.name]
	else:
		title = "%s annexes border districts of %s" % [winner.name, loser.name]
		text = "Forces of %s have occupied a strip of %s territory along the frontier after sustained pressure." % [winner.name, loser.name]
	var eid: int = world.record_event("war", title, text, 3 if captured_settlement != null else 2, {
		"civ_ids": [winner_id, loser_id], "settlement_id": sett_id,
		"region_id": region_id, "location": region_name,
		"causes": ["Armies of %s broke through after %d battles; war score reached %+d." % [winner.name, war.battles, int(round(war.warscore))]],
		"cause_ids": _war_cause_ids(world, war),
		"immediate": "%s now controls %s. %s %s." % [winner.name, region_name, loser.name, "still holds %d settlements." % loser.settlement_ids.size() if loser_still else "has lost all its settlements."],
		"icon": "flag"})
	war.turning_points.append("Year %d — %s seized %s." % [world.year, winner.name, region_name])
	if war.turning_points.size() > 12:
		war.turning_points.pop_front()
	if not loser_still:
		_eliminate_civ(world, loser, winner, war, eid)
		return true
	Effects.refresh(loser)
	Effects.refresh(winner)
	return true


static func _eliminate_civ(world: WorldState, loser: CivilizationState, winner: CivilizationState, war: WarState, cause_event: int) -> void:
	loser.alive = false
	# Any remaining territory passes to the conqueror.
	for r: RegionState in world.regions:
		if r.owner == loser.id:
			world.set_region_owner(r.id, winner.id)
			r.occupied_from = -1
			r.occupied_year = -1
	for r2: RegionState in world.regions:
		if r2.occupied_from == loser.id or r2.occupied_from == winner.id:
			r2.occupied_from = -1
			r2.occupied_year = -1
	loser.settlement_ids.clear()
	world.rebuild_civ_settlement_lists()
	var fall_causes: Array[int] = [cause_event]
	fall_causes.append_array(_war_cause_ids(world, war))
	var fall_id: int = world.record_event("war", "The fall of %s" % loser.name,
		"With its last settlement lost, %s has ceased to exist as a state. Its lands and surviving people now answer to %s." % [loser.name, winner.name],
		3, {"civ_ids": [loser.id, winner.id], "cause_ids": fall_causes,
		"causes": ["%s lost its final stronghold to %s after %d battles." % [loser.name, winner.name, war.battles]],
		"immediate": "%s is absorbed by %s. Its ruler and court scatter into exile." % [loser.name, winner.name],
		"location": loser.name, "icon": "flag"})
	winner.prestige += 12.0
	# End every active war involving the fallen state.
	for w: WarState in world.wars:
		if w.active and (w.attacker == loser.id or w.defender == loser.id):
			w.active = false
			w.end_event_id = fall_id
	# Clean treaties and embargoes that referred to the dead state.
	for c: CivilizationState in world.civs:
		if c.id == loser.id:
			continue
		c.treaties.erase(str(loser.id))
		c.embargoes.erase(loser.id)
		c.goodwill.erase(str(loser.id))
	if loser.ruler != null:
		loser.ruler.add_history("Year %d — The realm of %s fell." % [world.year, loser.name])
	StatecraftSim.on_civ_removed(world, loser, winner)
	Effects.refresh(winner)


static func truce_length(prior_wars: int) -> int:
	var r: Dictionary = WAR_RULES
	return clampi(int(r["truce_base_years"]) + prior_wars * int(r["truce_per_prior_war"]), int(r["truce_base_years"]), int(r["truce_cap_years"]))


static func recent_own_wars(world: WorldState, civ_id: int, years: int = 30) -> int:
	var count: int = 0
	for w: WarState in world.wars:
		if w.start_year >= world.year - years and w.start_year <= world.year and (w.attacker == civ_id or w.defender == civ_id):
			count += 1
	return count


static func recent_pair_wars(world: WorldState, a_id: int, b_id: int, years: int = 45) -> int:
	var count: int = 0
	for w: WarState in world.wars:
		if w.start_year < world.year - years or w.start_year > world.year:
			continue
		if (w.attacker == a_id and w.defender == b_id) or (w.attacker == b_id and w.defender == a_id):
			count += 1
	return count


static func ai_can_seek_war(world: WorldState, civ: CivilizationState) -> bool:
	if civ == null or not civ.alive or Simulation.is_player_controlled(world, civ):
		return false
	var r: Dictionary = WAR_RULES
	if civ_at_war(world, civ.id) or civ.war_exhaustion > float(r["ai_exhaustion_limit"]) or civ.stability < float(r["ai_stability_min"]) or civ.treasury < float(r["ai_treasury_min"]):
		return false
	if civ.war_cooldown > world.tick_count:
		return false
	return true


static func war_strength_ratio(civ: CivilizationState, other: CivilizationState) -> float:
	var my_str: float = civ.military * (0.62 + 0.38 * civ.stability)
	var their_str: float = other.military * (0.62 + 0.38 * other.stability) * 1.14
	return my_str / maxf(their_str, 1.0)


static func war_score_for_target(world: WorldState, civ: CivilizationState, other: CivilizationState, my_pop: float, other_pop: float, recent_own_count: int, pair_wars_recent: int) -> float:
	var rel: float = civ.relation_with(other.id)
	var ratio: float = war_strength_ratio(civ, other)
	var score: float = 0.0
	score += (float(civ.personality.get("martial", 0.5)) - 0.5) * 0.9
	score += (float(civ.personality.get("expansive", 0.5)) - 0.5) * 0.7
	score += (float(civ.personality.get("risk", 0.5)) - 0.5) * 0.5
	score += Effects.ai_bias(civ, "war") * 0.55
	score += (0.25 - clampf(rel / 100.0, -0.4, 0.6)) * 0.9
	score += clampf((ratio - 1.0) * 0.8, -0.45, 0.45)
	score += (civ.stability - 0.55) * 0.5
	# Repeated campaigns against the same neighbour are costly and unpopular.
	# These are decision penalties only; war_rationale never cites them.
	score -= float(pair_wars_recent) * 0.24
	score -= float(recent_own_count) * 0.10
	if civ.ruler != null:
		if civ.ruler.traits.has("martial"):
			score += 0.16
		if civ.ruler.traits.has("ambitious"):
			score += 0.12
		if civ.ruler.traits.has("reckless"):
			score += 0.1
		if civ.ruler.traits.has("diplomatic") or civ.ruler.traits.has("just") or civ.ruler.traits.has("cautious"):
			score -= 0.14
	if civ.food_security < 0.9:
		score += 0.2
	if other.stability < 0.4:
		score += 0.15
	var allied_threat: bool = false
	for ally: CivilizationState in world.civs:
		if ally.alive and ally.id != other.id and ally.id != civ.id:
			if ally.treaty_with(other.id, "alliance") and ally.relation_with(other.id) > 50.0 and ally.military > civ.military * 0.7:
				allied_threat = true
				break
	if allied_threat:
		score -= 0.28
	# AI should not attack a much weaker harmless neighbor without reason.
	if other_pop < civ_pop_ratio_target(my_pop) and rel > 10.0:
		score -= 0.2
	score += float(StatecraftSim.rivalry_level(civ, other.id)) * 0.05
	if StatecraftSim.has_dispute(civ, other.id):
		score += 0.07
	return score


static func war_rationale(civ: CivilizationState, other: CivilizationState) -> Array[String]:
	# Pro-war motives only. War weariness and repeat-pair penalties stay in
	# war_score_for_target and must never become a declaration cause.
	var rel: float = civ.relation_with(other.id)
	var ratio: float = war_strength_ratio(civ, other)
	var reasons: Array[String] = []
	reasons.append("Relations with %s stand at %d." % [other.name, int(round(rel))])
	reasons.append("The two realms share a border with room for dispute.")
	if ratio > 1.2:
		reasons.append("Military advisers estimate %s is the weaker side (strength ratio %.1f)." % [other.name, ratio])
	elif ratio < 0.85:
		reasons.append("Military advisers warn that %s looks stronger (strength ratio %.1f), but ambition outweighs caution." % [other.name, ratio])
	if civ.ruler != null:
		if civ.ruler.traits.has("martial"):
			reasons.append("The martial ruler %s favors a show of force." % civ.ruler.name)
		if civ.ruler.traits.has("ambitious"):
			reasons.append("The ambitious ruler %s seeks new territory and prestige." % civ.ruler.name)
		if civ.ruler.traits.has("reckless"):
			reasons.append("The reckless ruler %s discounts the risks of war." % civ.ruler.name)
	if civ.food_security < 0.9:
		reasons.append("Food insecurity at home makes %s's granaries and farmland tempting." % other.name)
	if other.stability < 0.4:
		reasons.append("Unrest in %s suggests a quick victory." % other.name)
	var riv_lvl: int = StatecraftSim.rivalry_level(civ, other.id)
	if riv_lvl > 0:
		reasons.append("%s is a %s with a history of hostility." % [other.name, ["", "wary rival", "bitter rival", "sworn enemy"][clampi(riv_lvl, 1, 3)]])
	if StatecraftSim.has_dispute(civ, other.id):
		var disp: Dictionary = civ.territorial_disputes.get(str(other.id), {})
		reasons.append("A territorial dispute gives %s a claim on %d border districts held by %s." % [civ.name, maxi(1, (disp.get("regions", []) as Array).size()), other.name])
	return reasons


static func make_peace(world: WorldState, war: WarState, reason: String, by_player: bool = false) -> int:
	if war.is_civil_war:
		return CivilWarSim.resolve_civil_war(world, war, reason, "")
	if not war.active:
		return war.end_event_id
	# Settle the map: occupied districts remain with their holders. If a side
	# won a clear victory without occupying ground, it takes a frontier district
	# as indemnity so the treaty reflects what the war decided.
	if absf(war.warscore) >= 45.0:
		var winner_id: int = war.attacker if war.warscore >= 0.0 else war.defender
		var loser_id: int = war.defender if war.warscore >= 0.0 else war.attacker
		var has_gain: bool = war.att_seized > 0 if winner_id == war.attacker else war.def_seized > 0
		if not has_gain:
			var extra: int = 1 + (1 if absf(war.warscore) >= 75.0 else 0)
			for _i: int in range(extra):
				# Indemnity districts are ceded by treaty, not held under occupation.
				if not _seize_region(world, war, winner_id, loser_id, false):
					break
	war.active = false
	ArmySim.on_war_ended(world, war)
	var attacker: CivilizationState = world.civ(war.attacker)
	var defender: CivilizationState = world.civ(war.defender)
	if attacker == null or defender == null:
		return 0
	# A hard peace grows longer when the same two realms have fought recently.
	# This stops a victor from returning every decade to take one more district.
	var prior_wars: int = 0
	for w0: WarState in world.wars:
		if w0.id == war.id or w0.start_year < war.start_year - int(WAR_RULES["prior_war_window_years"]):
			continue
		if (w0.attacker == war.attacker and w0.defender == war.defender) or (w0.attacker == war.defender and w0.defender == war.attacker):
			prior_wars += 1
	var truce_years: int = truce_length(prior_wars)
	var truce_until: float = float(world.year + truce_years)
	attacker.truces[str(defender.id)] = truce_until
	defender.truces[str(attacker.id)] = truce_until
	attacker.war_cooldown = world.tick_count + int(WAR_RULES["peace_cooldown_ticks"])
	defender.war_cooldown = world.tick_count + int(WAR_RULES["peace_cooldown_ticks"])
	attacker.war_exhaustion = clampf(war.exhaustion_att, 0.0, 1.0)
	defender.war_exhaustion = clampf(war.exhaustion_def, 0.0, 1.0)
	# Relations warm slightly from the depths of war, though suspicion remains.
	attacker.goodwill[str(defender.id)] = float(attacker.goodwill.get(str(defender.id), 0.0)) - 4.0
	defender.goodwill[str(attacker.id)] = float(defender.goodwill.get(str(attacker.id), 0.0)) - 4.0
	DiplomacySim.update_relation(world, attacker, defender, false)
	DiplomacySim.update_relation(world, defender, attacker, false)
	var winner_name: String = ""
	if war.warscore >= 15.0:
		winner_name = attacker.name
	elif war.warscore <= -15.0:
		winner_name = defender.name
	var immediate: String = ""
	if winner_name != "":
		immediate = "%s ends the war with the advantage. About %d soldiers and civilians died in the fighting." % [winner_name, war.casualties_att + war.casualties_def]
	else:
		immediate = "The war ends without a clear victor. About %d soldiers and civilians died in the fighting." % (war.casualties_att + war.casualties_def)
	var text: String = "Envoys of %s and %s have agreed to lay down arms after %d battles over %d years. %s" % [attacker.name, defender.name, war.battles, maxi(1, world.year - war.start_year), reason]
	var eid: int = world.record_event("war", "Peace agreed between %s and %s" % [attacker.name, defender.name], text, 3, {
		"civ_ids": [war.attacker, war.defender], "settlement_id": defender.capital_id,
		"causes": [reason], "cause_ids": _war_cause_ids(world, war),
		"immediate": immediate, "location": "%s & %s" % [attacker.name, defender.name], "icon": "handshake"})
	war.end_event_id = eid
	if attacker.ruler != null:
		attacker.ruler.add_history("Year %d — Peace agreed with %s." % [world.year, defender.name])
	if defender.ruler != null:
		defender.ruler.add_history("Year %d — Peace agreed with %s." % [world.year, attacker.name])
	StatecraftSim.on_peace_made(world, war, eid, by_player)
	return eid


static func sue_for_peace(world: WorldState, cid: int, other_id: int, player: bool = false) -> Dictionary:
	var war: WarState = world.war_between(cid, other_id)
	if war == null:
		return {"ok": false, "accepted": false, "reason": "You are not at war with that realm."}
	var self_civ: CivilizationState = world.civ(cid)
	var opp_civ: CivilizationState = world.civ(other_id)
	if self_civ == null or opp_civ == null:
		return {"ok": false, "accepted": false, "reason": "That realm no longer exists."}
	var own_persp: float = war_perspective(war, cid)
	var opp_persp: float = -own_persp
	var own_exh: float = war_exhaustion_for(war, cid)
	var opp_exh: float = war_exhaustion_for(war, other_id)
	var duration: int = world.year - war.start_year
	var accept: bool = false
	var reason: String = ""
	if opp_persp >= 22.0:
		accept = true
		reason = "%s is winning the war and accepts terms that preserve its gains." % opp_civ.name
	elif opp_exh >= 0.72:
		accept = true
		reason = "%s is exhausted by the fighting and welcomes peace." % opp_civ.name
	elif duration >= 10:
		accept = true
		reason = "Both governments are weary of a war that has lasted %d years." % duration
	elif absf(war.warscore) <= 12.0 and own_exh >= 0.45 and opp_exh >= 0.45:
		accept = true
		reason = "Neither side can force a decision, and both accept an honourable peace."
	if not accept:
		return {"ok": false, "accepted": false, "reason": "%s refuses to lay down arms while the war still seems winnable." % opp_civ.name}
	var peace_reason: String = reason
	if player and opp_persp < own_persp:
		peace_reason = "Envoys from %s requested peace, and %s accepted." % [self_civ.name, opp_civ.name]
	var eid: int = make_peace(world, war, peace_reason, player)
	return {"ok": true, "accepted": true, "reason": "Peace signed with %s." % opp_civ.name, "event_id": eid}


static func ai_quarterly(world: WorldState, civ: CivilizationState) -> void:
	if not civ.alive or Simulation.is_player_controlled(world, civ):
		return
	# 1. Consider peace in each war.
	for w: WarState in world.wars:
		if not w.active or (w.attacker != civ.id and w.defender != civ.id):
			continue
		var persp: float = war_perspective(w, civ.id)
		var exh: float = war_exhaustion_for(w, civ.id)
		var duration: int = world.year - w.start_year
		if persp < -32.0 or exh > 0.74 or duration >= 9:
			var other_id: int = w.defender if w.attacker == civ.id else w.attacker
			sue_for_peace(world, civ.id, other_id, false)
	# 2. Consider declaring a new war (at most one per quarter, and not while already fighting).
	# Active rebel factions fight their civil war and do not open ordinary foreign wars;
	# a breakaway realm that won independence is an ordinary sovereign realm again.
	if CivilWarSim.is_active_rebel(world, civ):
		return
	if not ai_can_seek_war(world, civ):
		return
	var rng: RandomNumberGenerator = world.rng("war")
	var my_pop: float = total_pop(world, civ)
	if civ.military < my_pop * 0.03 or my_pop < 80.0:
		return
	# War weariness lingers: recent campaigns make fresh wars less attractive.
	var recent_own_count: int = recent_own_wars(world, civ.id, 30)
	var best_target: CivilizationState = null
	var best_score: float = -999.0
	for other: CivilizationState in world.civs:
		if other.id == civ.id or not other.alive or CivilWarSim.is_active_rebel(world, other):
			continue
		if world.at_war(civ.id, other.id):
			continue
		if civ.treaty_with(other.id, "non_aggression") or civ.treaty_with(other.id, "alliance"):
			continue
		if float(civ.truces.get(str(other.id), 0.0)) > float(world.year):
			continue
		if not world.border_contact(civ.id, other.id):
			continue
		var other_pop: float = total_pop(world, other)
		if other_pop < 60.0:
			continue
		if other.treaty_with(civ.id, "alliance"):
			continue
		var pair_wars_recent: int = recent_pair_wars(world, civ.id, other.id, 45)
		var score: float = war_score_for_target(world, civ, other, my_pop, other_pop, recent_own_count, pair_wars_recent)
		if score > best_score:
			best_score = score
			best_target = other
	if best_target == null:
		return
	if best_score < 0.18:
		return
	var chance: float = clampf((best_score - 0.14) * 0.30, 0.02, 0.18) * float(world.settings.get("volatility", 1.0))
	if rng.randf() > chance:
		return
	var cause_ids: Array[int] = []
	var pretext: int = DiplomacySim.recent_shared_event_id(world, civ.id, best_target.id, ["diplomacy", "politics"])
	if pretext > 0:
		cause_ids.append(pretext)
	# Narrative rationale is built separately from the scoring penalties.
	var reasons: Array[String] = war_rationale(civ, best_target)
	declare_war(world, civ.id, best_target.id, reasons, cause_ids, 0)


static func civ_pop_ratio_target(my_pop: float) -> float:
	return maxf(100.0, my_pop * 0.32)
