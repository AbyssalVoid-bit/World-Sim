class_name DiplomacySim
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
## Diplomatic attitudes, treaties, gifts, embargoes, alliances, and peaceful unions.
## Every attitude shows its reasons so the player can understand foreign policy.

const TRADE_THRESHOLD: float = 14.0
const NAP_THRESHOLD: float = 36.0
const ALLIANCE_THRESHOLD: float = 60.0
const UNION_THRESHOLD: float = 82.0
const TREATY_KINDS: Array[String] = ["trade", "non_aggression", "alliance"]
const TREATY_NAMES: Dictionary = {"trade": "Trade Agreement", "non_aggression": "Non-Aggression Pact", "alliance": "Alliance"}
# Pacts are not eternal: non-aggression and alliance terms expire, can be
# renounced when relations sour, and need a cooling-off gap before renewal.
const NAP_TERM_MONTHS: int = 432
const ALLIANCE_TERM_MONTHS: int = 720
const NAP_RENEW_GAP_MONTHS: int = 96
const ALLIANCE_RENEW_GAP_MONTHS: int = 144
const NAP_BREAK_RELATION: float = 18.0
const ALLIANCE_BREAK_RELATION: float = 36.0
const INCIDENT_BASE_CHANCE: float = 0.010


static func _pact_expiry_key(kind: String, other_id: int) -> String:
	return "pact_%s_%d" % [kind, other_id]


static func _pact_renew_key(kind: String, other_id: int) -> String:
	return "renew_%s_%d" % [kind, other_id]


static func _pact_term(kind: String) -> float:
	if kind == "alliance":
		return float(ALLIANCE_TERM_MONTHS)
	return float(NAP_TERM_MONTHS)


static func _pact_gap(kind: String) -> float:
	if kind == "alliance":
		return float(ALLIANCE_RENEW_GAP_MONTHS)
	return float(NAP_RENEW_GAP_MONTHS)


static func _set_pact_term(a: CivilizationState, b: CivilizationState, kind: String, world: WorldState) -> void:
	var until: float = float(world.tick_count) + _pact_term(kind)
	a.law_cooldowns[_pact_expiry_key(kind, b.id)] = until
	b.law_cooldowns[_pact_expiry_key(kind, a.id)] = until


static func recent_shared_event_id(world: WorldState, a_id: int, b_id: int, types: Array = []) -> int:
	var count: int = world.events.size()
	var lowest: int = maxi(0, count - 400)
	for idx: int in range(count - 1, lowest - 1, -1):
		var ev: Dictionary = world.events[idx]
		if not types.is_empty() and not types.has(str(ev.get("type", ""))):
			continue
		var civs: Array = ev.get("civ_ids", [])
		if civs.has(a_id) and civs.has(b_id):
			return int(ev.get("id", 0))
	return 0


static func _renounce_pact(world: WorldState, civ: CivilizationState, other: CivilizationState, kind: String, reason: String, lapsed: bool = false) -> void:
	if not civ.alive or not other.alive:
		return
	if not civ.treaty_with(other.id, kind):
		return
	civ.treaties[str(other.id)][kind] = false
	other.treaties[str(civ.id)][kind] = false
	var gap_until: float = float(world.tick_count) + _pact_gap(kind)
	civ.law_cooldowns[_pact_renew_key(kind, other.id)] = gap_until
	other.law_cooldowns[_pact_renew_key(kind, civ.id)] = gap_until
	var hit: float = 6.0 if lapsed else 10.0
	civ.goodwill[str(other.id)] = clampf(float(civ.goodwill.get(str(other.id), 0.0)) - hit, -30.0, 30.0)
	other.goodwill[str(civ.id)] = clampf(float(other.goodwill.get(str(civ.id), 0.0)) - hit, -30.0, 30.0)
	update_relation(world, civ, other, false)
	update_relation(world, other, civ, false)
	var title: String = ""
	if lapsed:
		if kind == "alliance":
			title = "%s and %s let their alliance lapse" % [civ.name, other.name]
		else:
			title = "%s and %s let their non-aggression pact lapse" % [civ.name, other.name]
	else:
		if kind == "alliance":
			title = "%s and %s dissolve their alliance" % [civ.name, other.name]
		else:
			title = "%s tears up its non-aggression pact with %s" % [civ.name, other.name]
	var cause_ids: Array[int] = []
	var recent: int = recent_shared_event_id(world, civ.id, other.id, ["diplomacy", "war", "politics"])
	if recent > 0:
		cause_ids.append(recent)
	world.record_event("diplomacy", title,
		"%s %s" % [reason, "The agreement has run its term and both courts decline to renew it at once." if lapsed else "Envoys return home and the pledge is struck from the treaty rolls."], 2, {
			"civ_ids": [civ.id, other.id], "causes": [reason], "cause_ids": cause_ids,
			"immediate": "%s and %s are no longer bound by %s." % [civ.name, other.name, str(TREATY_NAMES.get(kind, kind)).to_lower()],
			"location": "%s & %s" % [civ.name, other.name], "icon": "scroll"
		})
	# Tell statecraft whether the pact lapsed or was broken: broken pledges cost
	# influence, council approval and can start a rivalry.
	StatecraftSim.on_treaty_ended(world, civ, other, kind, not lapsed)


static func _check_pact_lifecycle(world: WorldState, civ: CivilizationState, other: CivilizationState) -> bool:
	# Returns true when a pact was ended this quarter.
	var changed: bool = false
	for kind: String in ["alliance", "non_aggression"]:
		if not civ.treaty_with(other.id, kind):
			continue
		var expiry_key: String = _pact_expiry_key(kind, other.id)
		if not civ.law_cooldowns.has(expiry_key) and not other.law_cooldowns.has(_pact_expiry_key(kind, civ.id)):
			# Treaties carried over from older saves receive a full fresh term.
			_set_pact_term(civ, other, kind, world)
			continue
		var until: float = float(civ.law_cooldowns.get(expiry_key, other.law_cooldowns.get(_pact_expiry_key(kind, civ.id), 0.0)))
		if until <= float(world.tick_count):
			_renounce_pact(world, civ, other, kind, "The %s reached the end of its term." % str(TREATY_NAMES.get(kind, kind)).to_lower(), true)
			changed = true
			continue
		var rel: float = mutual_relation(civ, other)
		var floor: float = ALLIANCE_BREAK_RELATION if kind == "alliance" else NAP_BREAK_RELATION
		if rel < floor:
			_renounce_pact(world, civ, other, kind, "Relations between %s and %s have fallen to %d." % [civ.name, other.name, int(round(rel))])
			changed = true
	return changed


static func _pair_key(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]


static func _monthly_context(world: WorldState) -> Dictionary:
	# One pass per month builds the trade and war tables using integer pair keys.
	# Border counts come from the world's cached ownership table.
	var trade_by_pair: Dictionary = {}
	for rt: TradeRouteState in world.trade_routes:
		if not rt.active or rt.a_civ == rt.b_civ:
			continue
		var tk: int = mini(rt.a_civ, rt.b_civ) * 1000 + maxi(rt.a_civ, rt.b_civ)
		trade_by_pair[tk] = float(trade_by_pair.get(tk, 0.0)) + rt.value
	var trade_bonus: Dictionary = {}
	var trade_reason: Dictionary = {}
	for tk: int in trade_by_pair:
		var tv: float = float(trade_by_pair[tk])
		if tv > 0.5:
			var bonus: float = clampf(sqrt(tv) * 1.4, 1.0, 18.0)
			trade_bonus[tk] = bonus
			trade_reason[tk] = "Mutual trade (+%d)" % int(round(bonus))
	var wars: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			wars[mini(w.attacker, w.defender) * 1000 + maxi(w.attacker, w.defender)] = true
	var shared_reason: Dictionary = {}
	var alive: Array[CivilizationState] = world.alive_civs()
	for ai: int in range(alive.size()):
		var a: CivilizationState = alive[ai]
		for bi: int in range(ai + 1, alive.size()):
			var b: CivilizationState = alive[bi]
			var pk: int = mini(a.id, b.id) * 1000 + maxi(a.id, b.id)
			for c: CivilizationState in world.civs:
				if not c.alive or c.id == a.id or c.id == b.id:
					continue
				if wars.has(mini(c.id, a.id) * 1000 + maxi(c.id, a.id)) and wars.has(mini(c.id, b.id) * 1000 + maxi(c.id, b.id)):
					shared_reason[pk] = "Shared enemy: %s (+6)" % c.name
					break
	return {"trade": trade_by_pair, "trade_bonus": trade_bonus, "trade_reason": trade_reason,
		"wars": wars, "borders": world.border_count_table(true), "shared_reason": shared_reason}


static func _ctx_at_war(world: WorldState, ctx: Dictionary, a: int, b: int) -> bool:
	if ctx.has("wars"):
		return bool((ctx["wars"] as Dictionary).get(mini(a, b) * 1000 + maxi(a, b), false))
	return world.at_war(a, b)


static func simulate_month(world: WorldState) -> void:
	var alive: Array[CivilizationState] = world.alive_civs()
	var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
	var ctx: Dictionary = _monthly_context(world)
	if Prof.enabled: Prof.add("diplo.context", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	for i: int in range(alive.size()):
		for j: int in range(alive.size()):
			if i == j:
				continue
			update_relation(world, alive[i], alive[j], false, ctx)
	if Prof.enabled: Prof.add("diplo.pairs", _pt)
	# Goodwill from gifts and envoys decays very slowly.
	if world.tick_count % 24 == 0:
		for c: CivilizationState in alive:
			for k: String in c.goodwill:
				c.goodwill[k] = float(c.goodwill[k]) * 0.92


static func update_relation(world: WorldState, civ: CivilizationState, other: CivilizationState, initial: bool = false, ctx: Dictionary = {}) -> void:
	if civ == null or other == null or civ.id == other.id:
		return
	var key: String = str(other.id)
	var pk: int = mini(civ.id, other.id) * 1000 + maxi(civ.id, other.id)
	var target: float = 4.0
	var reasons: Array[String] = ["Peacetime courtesy (+4)"]
	# Culture
	if civ.culture_id == other.culture_id:
		target += 16.0
		reasons.append("Shared culture (+16)")
	elif civ.language_family == other.language_family:
		target += 8.0
		reasons.append("Kindred language (+8)")
	# Treaties
	var td: Dictionary = civ.treaties.get(key, {})
	if bool(td.get("trade", false)):
		target += 10.0
		reasons.append("Trade agreement (+10)")
	if bool(td.get("non_aggression", false)):
		target += 8.0
		reasons.append("Non-aggression pact (+8)")
	if bool(td.get("alliance", false)):
		target += 18.0
		reasons.append("Alliance (+18)")
	if _ctx_at_war(world, ctx, civ.id, other.id):
		target -= 85.0
		reasons.append("At war (−85)")
	elif float(civ.truces.get(key, 0.0)) > float(world.year):
		target += 4.0
		reasons.append("Truce still holds (+4)")
	# Trade interdependence (actual monthly flows).
	if ctx.has("trade_bonus"):
		var tb: float = float((ctx["trade_bonus"] as Dictionary).get(pk, 0.0))
		if tb > 0.0:
			target += tb
			reasons.append(str((ctx["trade_reason"] as Dictionary).get(pk, "")))
	else:
		var trade_value: float = 0.0
		if ctx.has("trade"):
			trade_value = float((ctx["trade"] as Dictionary).get(pk, 0.0))
		else:
			for rt: TradeRouteState in world.trade_routes:
				if not rt.active:
					continue
				if ((rt.a_civ == civ.id and rt.b_civ == other.id) or (rt.a_civ == other.id and rt.b_civ == civ.id)):
					trade_value += rt.value
		if trade_value > 0.5:
			var bonus: float = clampf(sqrt(trade_value) * 1.4, 1.0, 18.0)
			target += bonus
			reasons.append("Mutual trade (+%d)" % int(round(bonus)))
	# Shared enemies
	if ctx.has("shared_reason"):
		var sr: Dictionary = ctx["shared_reason"]
		if sr.has(pk):
			target += 6.0
			reasons.append(str(sr[pk]))
	elif ctx.has("wars"):
		var war_map: Dictionary = ctx["wars"]
		for c: CivilizationState in world.civs:
			if not c.alive or c.id == civ.id or c.id == other.id:
				continue
			if war_map.has(mini(c.id, civ.id) * 1000 + maxi(c.id, civ.id)) and war_map.has(mini(c.id, other.id) * 1000 + maxi(c.id, other.id)):
				target += 6.0
				reasons.append("Shared enemy: %s (+6)" % c.name)
				break
	else:
		for c: CivilizationState in world.civs:
			if not c.alive or c.id == civ.id or c.id == other.id:
				continue
			if world.at_war(c.id, civ.id) and world.at_war(c.id, other.id):
				target += 6.0
				reasons.append("Shared enemy: %s (+6)" % c.name)
				break
	# Border friction and threat
	var border_regions: int = 0
	if ctx.has("borders"):
		# Directed count: districts of this realm that touch the other realm.
		border_regions = int((ctx["borders"] as Dictionary).get(civ.id * 1000 + other.id, 0))
	else:
		border_regions = world.shared_border_regions(civ.id, other.id).size()
	if border_regions > 0:
		var friction: float = clampf(float(border_regions) * 0.8, 1.0, 9.0)
		target -= friction
		reasons.append("Border friction (%d districts, −%d)" % [border_regions, int(round(friction))])
		var ratio: float = other.military / maxf(civ.military, 1.0)
		if ratio > 1.25:
			var threat: float = clampf((ratio - 1.0) * 4.0, 1.0, 12.0)
			target -= threat
			reasons.append("Stronger neighbor (%s) (−%d)" % [other.name, int(round(threat))])
	# Environmental scarcity across a shared border strains relations.
	var eco_delta: float = PlanetSim.diplomacy_environment_delta(world, civ, other)
	if absf(eco_delta) >= 0.1:
		target += eco_delta
		reasons.append("Scarcity and refugees strain the border (−%d)" % int(round(absf(eco_delta))))
	# Leadership and goodwill
	if other.ruler != null:
		if other.ruler.traits.has("diplomatic"):
			target += 4.0
			reasons.append("%s is known for courtesy (+4)" % other.ruler.name)
		elif other.ruler.traits.has("reckless") or other.ruler.traits.has("greedy"):
			target -= 3.0
			reasons.append("%s is seen as unpredictable (−3)" % other.ruler.name)
	if civ.has_law("open_borders") and other.has_law("open_borders"):
		target += 4.0
		reasons.append("Both realms keep open borders (+4)")
	if civ.embargoes.has(other.id) or other.embargoes.has(civ.id):
		target -= 22.0
		reasons.append("Trade embargo (−22)")
	# Rivalries, disputes, subject bonds and cultural familiarity.
	var st_terms: Dictionary = StatecraftSim.relation_terms(civ, other)
	target += float(st_terms.get("score", 0.0))
	var st_reasons: Variant = st_terms.get("reasons", [])
	if typeof(st_reasons) == TYPE_ARRAY:
		for st_line: Variant in (st_reasons as Array):
			reasons.append(str(st_line))
	var gw: float = float(civ.goodwill.get(key, 0.0))
	if absf(gw) > 0.2:
		target += gw
		reasons.append("Recent envoys and gifts (%s%d)" % ["+" if gw >= 0.0 else "−", int(round(absf(gw)))])
	target = clampf(target, -100.0, 100.0)
	var current: float = float(civ.relations.get(key, 0.0))
	if initial:
		civ.relations[key] = target
	else:
		civ.relations[key] = clampf(current + (target - current) * 0.14, -100.0, 100.0)
	civ.relation_reasons[key] = reasons


static func treaty_threshold(kind: String) -> float:
	match kind:
		"trade": return TRADE_THRESHOLD
		"non_aggression": return NAP_THRESHOLD
		"alliance": return ALLIANCE_THRESHOLD
		_: return 100.0


static func mutual_relation(a: CivilizationState, b: CivilizationState) -> float:
	return (a.relation_with(b.id) + b.relation_with(a.id)) * 0.5


static func trade_reachable(world: WorldState, a: CivilizationState, b: CivilizationState) -> bool:
	var ck: String = "%d:%d" % [mini(a.id, b.id), maxi(a.id, b.id)]
	if world._reach_cache.has(ck):
		return bool(world._reach_cache[ck])
	var res: bool = _trade_reachable_raw(world, a, b)
	world._reach_cache[ck] = res
	return res


static func _trade_reachable_raw(world: WorldState, a: CivilizationState, b: CivilizationState) -> bool:
	# Would at least one pair of settlements be able to trade once a pact exists?
	var sa: Array[SettlementState] = world.civ_settlements(a.id)
	var sb: Array[SettlementState] = world.civ_settlements(b.id)
	if sa.is_empty() or sb.is_empty():
		return false
	if world.border_contact(a.id, b.id):
		return true
	var reach_a: float = 12.0 + a.modifier("trade_capacity") * 8.0
	var reach_b: float = 12.0 + b.modifier("trade_capacity") * 8.0
	var land_reach: float = maxf(reach_a, reach_b) + 3.0
	var range_a: float = Effects.sea_trade_range(a)
	var range_b: float = Effects.sea_trade_range(b)
	var sea_limit: float = maxf(range_a, range_b) + 4.0
	var sea_ok: bool = range_a > 0.0 and range_b > 0.0
	var regs: Array[RegionState] = world.regions
	var a_rid: Array[int] = []
	var a_coast: Array[bool] = []
	var a_ax: Array[float] = []
	var a_y: Array[float] = []
	var a_coord: Array[bool] = []
	for x: SettlementState in sa:
		a_rid.append(x.region_id)
		a_coast.append(world.is_coastal(x.region_id))
		var xr: RegionState = regs[x.region_id] if x.region_id >= 0 and x.region_id < regs.size() else null
		if xr != null:
			a_ax.append(float(xr.x) + 0.5 * float(xr.y & 1))
			a_y.append(float(xr.y))
			a_coord.append(true)
		else:
			a_ax.append(0.0)
			a_y.append(0.0)
			a_coord.append(false)
	var b_rid: Array[int] = []
	var b_coast: Array[bool] = []
	var b_ax: Array[float] = []
	var b_y: Array[float] = []
	var b_coord: Array[bool] = []
	for y: SettlementState in sb:
		b_rid.append(y.region_id)
		b_coast.append(world.is_coastal(y.region_id))
		var yr: RegionState = regs[y.region_id] if y.region_id >= 0 and y.region_id < regs.size() else null
		if yr != null:
			b_ax.append(float(yr.x) + 0.5 * float(yr.y & 1))
			b_y.append(float(yr.y))
			b_coord.append(true)
		else:
			b_ax.append(0.0)
			b_y.append(0.0)
			b_coord.append(false)
	var land_depth: int = int(land_reach) + 3
	for ia: int in range(sa.size()):
		var x_rid: int = a_rid[ia]
		for ib: int in range(sb.size()):
			var y_rid: int = b_rid[ib]
			var ld: int = world.land_distance(x_rid, y_rid, land_depth)
			if ld >= 0 and float(ld) <= land_reach:
				return true
			if sea_ok and a_coast[ia] and b_coast[ib]:
				var dist: float = 9999.0
				if a_coord[ia] and b_coord[ib]:
					var dx: float = a_ax[ia] - b_ax[ib]
					var dy: float = (a_y[ia] - b_y[ib]) * 0.8660254
					dist = sqrt(dx * dx + dy * dy)
				else:
					dist = world.hex_distance(x_rid, y_rid)
				if dist <= sea_limit:
					return true
	return false


static func proposal_result(world: WorldState, from_civ: CivilizationState, to_civ: CivilizationState, kind: String) -> Dictionary:
	if not to_civ.alive or not from_civ.alive:
		return {"ok": false, "reason": "That realm no longer exists."}
	if world.at_war(from_civ.id, to_civ.id):
		return {"ok": false, "reason": "Envoys will not cross a battlefield. Make peace first."}
	if from_civ.treaty_with(to_civ.id, kind) and to_civ.treaty_with(from_civ.id, kind):
		return {"ok": false, "reason": "%s is already in force." % TREATY_NAMES.get(kind, kind)}
	if from_civ.embargoes.has(to_civ.id) or to_civ.embargoes.has(from_civ.id):
		return {"ok": false, "reason": "An embargo stands in the way."}
	var relation: float = mutual_relation(from_civ, to_civ)
	var threshold: float = treaty_threshold(kind)
	# Diplomatic influence, cultural familiarity and negotiation skill can open doors.
	threshold -= StatecraftSim.negotiation_bonus(from_civ, to_civ)
	# Shared enemies and desperation can soften the threshold for alliances.
	if kind == "alliance":
		if ConflictSim.civ_at_war(world, to_civ.id):
			threshold -= 8.0
		for c: CivilizationState in world.civs:
			if c.alive and c.id != from_civ.id and c.id != to_civ.id and world.at_war(c.id, from_civ.id) and world.at_war(c.id, to_civ.id):
				threshold -= 8.0
				break
	if relation < threshold:
		return {"ok": false, "reason": "%s decline. Trust is too low (relations %d, need about %d)." % [to_civ.name, int(round(relation)), int(round(threshold))]}
	if kind == "trade" and not trade_reachable(world, from_civ, to_civ):
		return {"ok": false, "reason": "%s decline: no road or sea lane can yet carry goods between you." % to_civ.name}
	return {"ok": true, "reason": ""}


static func propose_treaty(world: WorldState, from_civ: CivilizationState, to_civ: CivilizationState, kind: String, player: bool = false) -> Dictionary:
	if not TREATY_KINDS.has(kind):
		return {"ok": false, "accepted": false, "reason": "Unknown treaty."}
	var result: Dictionary = proposal_result(world, from_civ, to_civ, kind)
	if not bool(result["ok"]):
		var msg: String = str(result["reason"])
		if msg.contains("Trust is too low"):
			from_civ.goodwill[str(to_civ.id)] = float(from_civ.goodwill.get(str(to_civ.id), 0.0)) - 2.0
		return {"ok": false, "accepted": false, "reason": msg}
	# AI acceptance has a small amount of caution noise unless the player asks.
	var accepted: bool = true
	if not player:
		var rng: RandomNumberGenerator = world.rng("diplomacy")
		var relation: float = mutual_relation(from_civ, to_civ)
		if relation < treaty_threshold(kind) + 8.0 and rng.randf() < 0.25:
			accepted = false
	if not accepted:
		return {"ok": false, "accepted": false, "reason": "%s are not ready to sign %s yet." % [to_civ.name, TREATY_NAMES.get(kind, kind)]}
	from_civ.treaties[str(to_civ.id)] = _treaty_dict(from_civ.treaties.get(str(to_civ.id), {}))
	to_civ.treaties[str(from_civ.id)] = _treaty_dict(to_civ.treaties.get(str(from_civ.id), {}))
	from_civ.treaties[str(to_civ.id)][kind] = true
	to_civ.treaties[str(from_civ.id)][kind] = true
	if kind == "trade":
		LogisticsSim.ensure_pact(world, from_civ, to_civ)
		LogisticsSim.refresh_pacts(world)
	else:
		_set_pact_term(from_civ, to_civ, kind, world)
	_sign_event(world, from_civ, to_civ, kind, player)
	StatecraftSim.on_treaty_signed(world, from_civ, to_civ, kind)
	update_relation(world, from_civ, to_civ, false)
	update_relation(world, to_civ, from_civ, false)
	return {"ok": true, "accepted": true, "reason": "%s signed with %s." % [TREATY_NAMES.get(kind, kind), to_civ.name]}


static func _treaty_dict(existing: Variant) -> Dictionary:
	var out: Dictionary = {"trade": false, "non_aggression": false, "alliance": false}
	if typeof(existing) == TYPE_DICTIONARY:
		for k: Variant in existing:
			out[str(k)] = bool(existing[k])
	return out


static func _sign_event(world: WorldState, a: CivilizationState, b: CivilizationState, kind: String, player: bool) -> void:
	var title: String = ""
	match kind:
		"trade": title = "Trade pact signed between %s and %s" % [a.name, b.name]
		"non_aggression": title = "%s and %s swear non-aggression" % [a.name, b.name]
		"alliance": title = "%s and %s forge an alliance" % [a.name, b.name]
		_: title = "Treaty signed"
	var text: String = ""
	match kind:
		"trade": text = "Merchants from %s and %s may now carry goods along safe roads and sea lanes. Tariffs will enrich both treasuries." % [a.name, b.name]
		"non_aggression": text = "The rulers of %s and %s have pledged not to wage war on one another while the pact holds." % [a.name, b.name]
		"alliance": text = "%s and %s have bound themselves to common defense. An attack on one is now a call to arms for the other." % [a.name, b.name]
	var rel: float = mutual_relation(a, b)
	var causes: Array[String] = ["Relations had risen to %d." % int(round(rel))]
	var reasons: Array = a.relation_reasons.get(str(b.id), [])
	if not reasons.is_empty():
		causes.append("Chief cause of friendship: %s." % str(reasons[reasons.size() - 1]))
	if player:
		causes.append("The ruler's envoys pressed the case in person.")
	else:
		causes.append("Both courts judged the agreement useful.")
	world.record_event("diplomacy", title, text, 3 if kind == "alliance" else 2, {
		"civ_ids": [a.id, b.id], "settlement_id": a.capital_id,
		"causes": causes, "immediate": "Relations improve and the agreement takes effect at once.",
		"location": "%s & %s" % [a.name, b.name], "icon": "handshake"
	})


static func cancel_treaty(world: WorldState, civ: CivilizationState, other_id: int, kind: String, reason: String = "") -> void:
	var other: CivilizationState = world.civ(other_id)
	if other == null:
		return
	var key_o: String = str(civ.id)
	if other.treaties.has(key_o):
		other.treaties[key_o][kind] = false
	if civ.treaties.has(str(other_id)):
		civ.treaties[str(other_id)][kind] = false
	civ.goodwill[str(other_id)] = float(civ.goodwill.get(str(other_id), 0.0)) - 8.0
	other.goodwill[key_o] = float(other.goodwill.get(key_o, 0.0)) - 8.0
	if kind == "trade":
		var tp: Dictionary = LogisticsSim.pact_for(world, civ, other)
		if not tp.is_empty():
			tp["active"] = false
		LogisticsSim.refresh_pacts(world)
	if reason != "":
		world.record_event("diplomacy", "%s ends %s with %s" % [civ.name, str(TREATY_NAMES.get(kind, kind)).to_lower(), other.name], reason, 2, {
			"civ_ids": [civ.id, other.id], "causes": [reason],
			"immediate": "Trust falls and the agreement is void.", "location": "%s & %s" % [civ.name, other.name], "icon": "scroll"
		})
	StatecraftSim.on_treaty_ended(world, civ, other, kind)


static func set_embargo(world: WorldState, civ: CivilizationState, other_id: int, active: bool, player: bool = false) -> Dictionary:
	var other: CivilizationState = world.civ(other_id)
	if other == null or not other.alive or other.id == civ.id:
		return {"ok": false, "reason": "No such trading partner."}
	if active:
		if civ.embargoes.has(other_id):
			return {"ok": false, "reason": "An embargo already applies."}
		civ.embargoes.append(other_id)
		civ.goodwill[str(other_id)] = float(civ.goodwill.get(str(other_id), 0.0)) - 10.0
		other.goodwill[str(civ.id)] = float(other.goodwill.get(str(civ.id), 0.0)) - 8.0
		if civ.treaty_with(other_id, "trade") or other.treaty_with(civ.id, "trade"):
			if civ.treaties.has(str(other_id)):
				civ.treaties[str(other_id)]["trade"] = false
			if other.treaties.has(str(civ.id)):
				other.treaties[str(civ.id)]["trade"] = false
		var ep: Dictionary = LogisticsSim.pact_for(world, civ, other)
		if not ep.is_empty():
			ep["active"] = false
		LogisticsSim.refresh_pacts(world)
		world.record_event("diplomacy", "%s embargoes %s" % [civ.name, other.name], "All trade between %s and %s is forbidden. Merchants on both sides will feel the loss." % [civ.name, other.name], 2, {
			"civ_ids": [civ.id, other.id], "causes": ["Political rivalry and disputes led %s to close its markets." % civ.name if not player else "The ruler ordered an embargo against %s." % other.name],
			"immediate": "Trade stops and relations worsen.", "location": "%s & %s" % [civ.name, other.name], "icon": "scroll"
		})
		return {"ok": true, "reason": "Embargo declared on %s." % other.name}
	else:
		if not civ.embargoes.has(other_id):
			return {"ok": false, "reason": "No embargo is in force."}
		civ.embargoes.erase(other_id)
		civ.goodwill[str(other_id)] = float(civ.goodwill.get(str(other_id), 0.0)) + 3.0
		other.goodwill[str(civ.id)] = float(other.goodwill.get(str(civ.id), 0.0)) + 3.0
		return {"ok": true, "reason": "Embargo on %s lifted." % other.name}


static func send_gift(world: WorldState, from_civ: CivilizationState, to_civ: CivilizationState, player: bool = false, announce: bool = true, cooldown_ticks: int = 24) -> Dictionary:
	if to_civ == null or not to_civ.alive:
		return {"ok": false, "reason": "That realm no longer exists."}
	if world.at_war(from_civ.id, to_civ.id):
		return {"ok": false, "reason": "Gifts cannot cross an active war."}
	var cooldown_key: String = "gift_%d" % to_civ.id
	if float(from_civ.law_cooldowns.get(cooldown_key, 0.0)) > float(world.tick_count):
		return {"ok": false, "reason": "Your envoys are still guests at the court of %s. Wait a few months." % to_civ.name}
	if from_civ.treasury < 20.0:
		return {"ok": false, "reason": "The treasury cannot spare 20 gold for a gift."}
	from_civ.treasury -= 20.0
	var charm_bonus: float = (from_civ.ruler.skill("charm") - 0.5) * 6.0 if from_civ.ruler != null else 0.0
	var gain: float = clampf(9.0 + charm_bonus, 3.0, 15.0)
	var key: String = str(to_civ.id)
	from_civ.goodwill[key] = clampf(float(from_civ.goodwill.get(key, 0.0)) + gain, -30.0, 30.0)
	from_civ.law_cooldowns[cooldown_key] = float(world.tick_count + cooldown_ticks)
	# The gift also encourages some reciprocity.
	var back: String = str(from_civ.id)
	to_civ.goodwill[back] = clampf(float(to_civ.goodwill.get(back, 0.0)) + gain * 0.35, -30.0, 30.0)
	if announce:
		world.record_event("diplomacy", "Envoys from %s bring gifts to %s" % [from_civ.name, to_civ.name],
			"Rich presents and careful words from %s have improved the mood at the court of %s." % [from_civ.name, to_civ.name], 1, {
				"civ_ids": [from_civ.id, to_civ.id], "causes": ["The court of %s sent 20 gold in gifts." % from_civ.name],
				"immediate": "Goodwill rises; relations should improve in the coming months.", "location": "%s & %s" % [from_civ.name, to_civ.name], "icon": "handshake"
			})
	update_relation(world, to_civ, from_civ, false)
	update_relation(world, from_civ, to_civ, false)
	return {"ok": true, "reason": "Gifts delivered. Relations with %s should warm." % to_civ.name}


static func can_unite(world: WorldState, senior: CivilizationState, junior: CivilizationState, player: bool = false) -> Dictionary:
	if not senior.alive or not junior.alive:
		return {"ok": false, "reason": "One of the realms no longer exists."}
	if world.at_war(senior.id, junior.id):
		return {"ok": false, "reason": "Two warring states cannot unite."}
	if not (senior.treaty_with(junior.id, "alliance") and junior.treaty_with(senior.id, "alliance")):
		return {"ok": false, "reason": "An alliance must come first."}
	if ConflictSim.civ_at_war(world, junior.id):
		return {"ok": false, "reason": "%s is at war and cannot dissolve its government now." % junior.name}
	var relation: float = mutual_relation(senior, junior)
	if relation < UNION_THRESHOLD:
		return {"ok": false, "reason": "%s will not surrender its independence yet (relations %d, need %d)." % [junior.name, int(round(relation)), int(round(UNION_THRESHOLD))]}
	var s_sen: Array[SettlementState] = world.civ_settlements(senior.id)
	var s_jun: Array[SettlementState] = world.civ_settlements(junior.id)
	if s_jun.size() > 3:
		return {"ok": false, "reason": "%s is too large and proud to dissolve into another realm." % junior.name}
	var pop_sen: float = 0.0
	var pop_jun: float = 0.0
	for s: SettlementState in s_sen:
		pop_sen += s.population
	for s: SettlementState in s_jun:
		pop_jun += s.population
	if pop_sen < pop_jun * 1.25:
		return {"ok": false, "reason": "%s does not see %s as a senior partner." % [junior.name, senior.name]}
	if senior.culture_id != junior.culture_id and senior.language_family != junior.language_family:
		return {"ok": false, "reason": "The two peoples do not share enough culture for a peaceful union."}
	return {"ok": true, "reason": ""}


static func propose_union(world: WorldState, senior: CivilizationState, junior: CivilizationState, player: bool = false) -> Dictionary:
	var check: Dictionary = can_unite(world, senior, junior, player)
	if not bool(check["ok"]):
		return {"ok": false, "accepted": false, "reason": str(check["reason"])}
	# AI caution unless the player is the one proposing.
	if not player:
		var rng: RandomNumberGenerator = world.rng("diplomacy")
		if mutual_relation(senior, junior) < UNION_THRESHOLD + 8.0 and rng.randf() < 0.35:
			return {"ok": false, "accepted": false, "reason": "%s's council still values independence too highly." % junior.name}
	_merge_civs(world, senior, junior)
	return {"ok": true, "accepted": true, "reason": "%s and %s unite under one government." % [senior.name, junior.name]}


static func _merge_civs(world: WorldState, senior: CivilizationState, junior: CivilizationState) -> void:
	var junior_name: String = junior.name
	var junior_ruler: String = junior.ruler.name if junior.ruler != null else "its council"
	# Transfer settlements and territory.
	for rid: int in range(world.regions.size()):
		var r: RegionState = world.regions[rid]
		if r.owner == junior.id:
			world.set_region_owner(rid, senior.id)
	for s: SettlementState in world.settlements:
		if s.civ_id == junior.id:
			s.civ_id = senior.id
			s.add_history("Year %d — %s and %s united peacefully." % [world.year, senior.name, junior.name])
	senior.treasury += junior.treasury * 0.8
	for tid: String in junior.techs:
		if bool(junior.techs[tid]):
			senior.techs[tid] = true
	senior.prestige += 8.0
	senior.culture_influence += junior.culture_influence * 0.4
	Effects.refresh(senior)
	# End treaties and clean up references to the junior realm.
	for c: CivilizationState in world.civs:
		if c.id == junior.id or c.id == senior.id:
			continue
		if c.treaties.has(str(junior.id)):
			c.treaties.erase(str(junior.id))
		c.relations.erase(str(junior.id))
		if c.embargoes.has(junior.id):
			c.embargoes.erase(junior.id)
	junior.alive = false
	StatecraftSim.on_civ_removed(world, junior, senior)
	junior.settlement_ids.clear()
	world.rebuild_civ_settlement_lists()
	var senior_cap: SettlementState = world.settlement(senior.capital_id)
	if senior_cap == null:
		for sid: int in senior.settlement_ids:
			var cand: SettlementState = world.settlement(sid)
			if cand != null:
				senior.capital_id = sid
				senior_cap = cand
				break
	world.record_event("diplomacy", "%s and %s unite as one realm" % [senior.name, junior.name],
		"After years of alliance and friendship, the people of %s have joined %s. %s becomes a province of the larger state, governed from %s." % [junior_name, senior.name, junior_name, senior_cap.name if senior_cap != null else senior.name],
		3, {"civ_ids": [senior.id, junior.id], "settlement_id": senior.capital_id, "region_id": senior_cap.region_id if senior_cap != null else -1,
		"causes": ["The two realms shared an alliance and warm relations.", "The smaller realm's council accepted union under %s." % senior.name],
		"immediate": "The realm of %s ceases to exist as a separate state; its cities and treasury join %s." % [junior_name, senior.name],
		"location": senior_cap.name if senior_cap != null else senior.name, "icon": "flag"})
	Effect_cleanup_after_change(world, senior, junior)


static func Effect_cleanup_after_change(world: WorldState, senior: CivilizationState, junior: CivilizationState) -> void:
	# Remove stale treaties between the merged pair and refresh relations.
	for c: CivilizationState in world.civs:
		if not c.alive or c.id == senior.id:
			continue
		c.treaties.erase(str(junior.id))
		if c.treaties.has(str(senior.id)):
			# Inherit trade agreements the junior realm held with third parties.
			if junior.treaty_with(c.id, "trade"):
				c.treaties[str(senior.id)]["trade"] = true
	update_relation(world, senior, junior, true)
	# Refresh settlement ownership lists and modifiers.
	world.rebuild_civ_settlement_lists()
	for c: CivilizationState in world.civs:
		if c.alive:
			Effects.refresh(c)


static func quarterly_ai(world: WorldState, civ: CivilizationState) -> void:
	if not civ.alive or Simulation.is_player_controlled(world, civ):
		return
	var rng: RandomNumberGenerator = world.rng("diplomacy")
	var at_war_others: Dictionary = {}
	var war_civs: Dictionary = {}
	for w: WarState in world.wars:
		if not w.active:
			continue
		war_civs[w.attacker] = true
		war_civs[w.defender] = true
		if w.attacker == civ.id:
			at_war_others[w.defender] = true
		elif w.defender == civ.id:
			at_war_others[w.attacker] = true
	var civ_at_war: bool = war_civs.has(civ.id)
	var bias_diplomacy: float = Effects.ai_bias(civ, "diplomacy")
	var bias_defense: float = Effects.ai_bias(civ, "defense")
	# Avoid duplicate work if another civ already merged this one this quarter.
	for other: CivilizationState in world.civs:
		if other.id == civ.id or not other.alive:
			continue
		if at_war_others.has(other.id):
			continue
		if _check_pact_lifecycle(world, civ, other):
			continue
		var rel: float = mutual_relation(civ, other)
		# Occasional border and court quarrels keep a long peace from freezing.
		# Only one side of each pair rolls so incidents are not doubled.
		if civ.id < other.id and world.border_contact(civ.id, other.id):
			var incident_chance: float = INCIDENT_BASE_CHANCE * (0.7 + 0.3 * float(world.settings.get("volatility", 1.0)))
			if rel > 70.0:
				incident_chance *= 0.55
			if rng.randf() < incident_chance:
				var hurt: float = rng.randf_range(9.0, 17.0)
				var incident_kinds: Array[String] = ["A border dispute", "A tariff quarrel", "An insult at court", "A river-usage quarrel", "A succession quarrel"]
				var incident_name: String = incident_kinds[rng.randi_range(0, incident_kinds.size() - 1)]
				civ.goodwill[str(other.id)] = clampf(float(civ.goodwill.get(str(other.id), 0.0)) - hurt, -30.0, 30.0)
				other.goodwill[str(civ.id)] = clampf(float(other.goodwill.get(str(civ.id), 0.0)) - hurt, -30.0, 30.0)
				update_relation(world, civ, other, false)
				update_relation(world, other, civ, false)
				var incident_causes: Array[int] = []
				var old_grievance: int = recent_shared_event_id(world, civ.id, other.id, ["diplomacy"])
				if old_grievance > 0:
					incident_causes.append(old_grievance)
				world.record_event("diplomacy", "%s strains %s and %s" % [incident_name, civ.name, other.name],
					"%s has chilled relations between %s and %s. Goodwill fell on both sides." % [incident_name, civ.name, other.name], 2, {
						"civ_ids": [civ.id, other.id], "causes": ["%s worsened the mood between the two courts." % incident_name],
						"cause_ids": incident_causes,
						"immediate": "Relations cool by about %d points; treaties may come under strain." % int(round(hurt)),
						"location": "%s & %s" % [civ.name, other.name], "icon": "quill"
					})
				continue
		# Quiet envoys and gifts are used to open the way to a first trade pact.
		# Envoys and gifts open the way to pacts, and offer a road back from rivalry.
		if rel > -55.0 and rel < 22.0 and not civ.treaty_with(other.id, "trade") and civ.treasury > 70.0:
			var key: String = "gift_%d" % other.id
			if float(civ.law_cooldowns.get(key, 0.0)) <= float(world.tick_count):
				var gift_chance: float = 0.12 + float(civ.personality.get("diplomatic", 0.5)) * 0.22 + bias_diplomacy * 0.18
				if rel < 0.0:
					gift_chance *= 0.75
				if rng.randf() < gift_chance:
					send_gift(world, civ, other, false, false, 72)
					continue
		if civ.embargoes.has(other.id) and rel > -55.0 and rng.randf() < 0.22:
			set_embargo(world, civ, other.id, false, false)
			continue
		# Treaties
		if not civ.treaty_with(other.id, "trade") and rel >= TRADE_THRESHOLD and trade_reachable(world, civ, other):
			if rng.randf() < 0.4 + float(civ.personality.get("diplomatic", 0.5)) * 0.25:
				propose_treaty(world, civ, other, "trade", false)
				continue
		if not civ.treaty_with(other.id, "non_aggression") and rel >= NAP_THRESHOLD and (world.border_contact(civ.id, other.id) or civ_at_war) and float(civ.law_cooldowns.get(_pact_renew_key("non_aggression", other.id), 0.0)) <= float(world.tick_count):
			if rng.randf() < 0.16 + bias_defense * 0.2 - float(civ.personality.get("risk", 0.5)) * 0.14:
				propose_treaty(world, civ, other, "non_aggression", false)
				continue
		if not civ.treaty_with(other.id, "alliance") and rel >= ALLIANCE_THRESHOLD and float(civ.law_cooldowns.get(_pact_renew_key("alliance", other.id), 0.0)) <= float(world.tick_count):
			var threat: bool = civ_at_war or war_civs.has(other.id)
			if threat or rng.randf() < 0.1 + float(civ.personality.get("diplomatic", 0.5)) * 0.14:
				propose_treaty(world, civ, other, "alliance", false)
				continue
		if civ.treaty_with(other.id, "alliance") and rel >= UNION_THRESHOLD and world.year - civ.founded_year > 10:
			var s_sen: int = world.civ_settlements(civ.id).size()
			var s_oth: int = world.civ_settlements(other.id).size()
			if s_oth <= 2 and s_oth < s_sen and not war_civs.has(other.id):
				if rng.randf() < 0.06:
					propose_union(world, civ, other, false)
					continue
		# Embargoes as a tool of rivalry.
		if rel < -24.0 and not civ.treaty_with(other.id, "non_aggression") and not civ.treaty_with(other.id, "alliance"):
			if not civ.embargoes.has(other.id) and rng.randf() < 0.1 + float(civ.personality.get("martial", 0.5)) * 0.08:
				set_embargo(world, civ, other.id, true, false)
