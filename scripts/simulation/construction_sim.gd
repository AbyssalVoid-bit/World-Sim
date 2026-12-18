class_name ConstructionSim
extends RefCounted
## Buildings, upgrades, infrastructure, and the founding of new settlements.
## Used both by the player's actions and by autonomous civilizations.

const FOUND_GOLD: float = 58.0
const FOUND_GOODS: Dictionary = {"timber": 16.0, "tools": 1.0}
const FOUND_FOOD: Dictionary = {"grain": 10.0, "vegetables": 5.0}
const FOUND_MIGRANTS: float = 55.0
const INFRA_INCREMENT: float = 8.0


static func _terrain_ok(world: WorldState, r: RegionState, need: String) -> bool:
	if need == "":
		return true
	if need == "farmland":
		return r.base_fertility >= 0.22
	if need == "orchard":
		return r.base_fertility >= 0.28 and r.rainfall >= 220.0
	if need == "pasture":
		return r.base_fertility >= 0.26
	if need == "forest":
		return r.forest_climax >= 0.2 or r.forest >= 0.1
	if need.begins_with("deposit:"):
		var dep: String = need.replace("deposit:", "")
		return float(r.deposits.get(dep, 0.0)) >= 0.1
	return true


static func terrain_requirement_text(need: String) -> String:
	if need == "farmland":
		return "needs fertile land"
	if need == "orchard":
		return "needs mild land with some rain"
	if need == "pasture":
		return "needs grazing land"
	if need == "forest":
		return "needs woodland"
	if need.begins_with("deposit:"):
		return "needs a local %s deposit" % GameData.resource_name(need.replace("deposit:", "")).to_lower()
	return ""


static func can_build(world: WorldState, civ: CivilizationState, s: SettlementState, bid: String, cost_cache: Dictionary = {}, quiet: bool = false) -> Dictionary:
	if not civ.alive:
		return {"ok": false, "reason": "This civilization no longer exists."}
	if s == null or s.civ_id != civ.id:
		return {"ok": false, "reason": "This settlement is not yours to govern."}
	if not GameData.buildings.has(bid):
		return {"ok": false, "reason": "Unknown building."}
	var bdef: Dictionary = GameData.buildings[bid]
	var current: int = int(s.buildings.get(bid, 0))
	var max_level: int = int(bdef.get("max_level", 3))
	if current >= max_level:
		return {"ok": false, "reason": ""} if quiet else {"ok": false, "reason": "%s is already at its highest level." % GameData.building_name(bid)}
	var tech: String = str(bdef.get("requires_tech", ""))
	if tech != "" and not civ.has_tech(tech):
		return {"ok": false, "reason": ""} if quiet else {"ok": false, "reason": "Requires %s." % GameData.tech_name(tech)}
	var r: RegionState = world.region(s.region_id)
	if current == 0 and r != null:
		var need: String = str(bdef.get("recipe", {}).get("need", ""))
		if not _terrain_ok(world, r, need):
			return {"ok": false, "reason": ""} if quiet else {"ok": false, "reason": "%s %s." % [GameData.building_name(bid), terrain_requirement_text(need)]}
	var next_level: int = current + 1
	var cost: Dictionary = {}
	if cost_cache.is_empty():
		cost = DevelopmentSim.building_cost(world, civ, bid, next_level)
	else:
		var by_level: Dictionary = cost_cache.get(bid, {})
		if by_level.has(next_level):
			cost = by_level[next_level]
		else:
			cost = DevelopmentSim.building_cost(world, civ, bid, next_level)
			by_level[next_level] = cost
			cost_cache[bid] = by_level
	if quiet:
		for gid: String in cost.get("goods", {}):
			if float(s.inventory.get(gid, 0.0)) < float(cost["goods"][gid]):
				return {"ok": false, "reason": ""}
		if civ.treasury < float(cost.get("gold", 0.0)):
			return {"ok": false, "reason": ""}
		return {"ok": true, "reason": "", "cost": cost, "current": current, "next_level": next_level, "is_upgrade": current > 0}
	var missing: Array[String] = []
	for gid: String in cost.get("goods", {}):
		var have: float = float(s.inventory.get(gid, 0.0))
		if have < float(cost["goods"][gid]):
			missing.append("%.0f %s" % [float(cost["goods"][gid]) - have, GameData.resource_name(gid)])
	if civ.treasury < float(cost.get("gold", 0.0)):
		missing.append("%.0f gold" % (float(cost.get("gold", 0.0)) - civ.treasury))
	if not missing.is_empty():
		return {"ok": false, "reason": "Lacks " + ", ".join(missing) + ".", "cost": cost, "next_level": next_level}
	return {"ok": true, "reason": "", "cost": cost, "current": current, "next_level": next_level, "is_upgrade": current > 0}


static func build_or_upgrade(world: WorldState, civ: CivilizationState, s: SettlementState, bid: String, player: bool = false, silent: bool = false) -> Dictionary:
	var check: Dictionary = can_build(world, civ, s, bid)
	if not bool(check["ok"]):
		return {"ok": false, "message": str(check["reason"])}
	var cost: Dictionary = check["cost"]
	for gid: String in cost.get("goods", {}):
		var used: float = float(cost["goods"][gid])
		s.inventory[gid] = maxf(0.0, float(s.inventory.get(gid, 0.0)) - used)
		world.market_demand[gid] = float(world.market_demand.get(gid, 0.0)) + used
	civ.treasury = maxf(0.0, civ.treasury - float(cost.get("gold", 0.0)))
	var next_level: int = int(check["next_level"])
	s.buildings[bid] = next_level
	world.touch_buildings(s)
	DevelopmentSim.calculate_services(world, s)
	DevelopmentSim.update_civ_admin(world, civ)
	var bname: String = GameData.building_name(bid)
	var first_ever: bool = not bool(world.first_buildings.get(bid, false))
	if first_ever:
		world.first_buildings[bid] = true
		if not silent:
			world.record_event("economy", "The first %s in the world rises at %s" % [bname, s.name],
				"%s has built the first %s known to history. %s" % [civ.name, bname, str(GameData.buildings[bid].get("description", ""))],
				2, {"civ_ids": [civ.id], "settlement_id": s.id, "region_id": s.region_id,
				"causes": ["A growing settlement and a full treasury allowed %s to invest." % civ.name],
				"immediate": "%s gains %s at level %d." % [s.name, bname, next_level],
				"location": s.name, "icon": "hammer"})
	elif next_level >= 3 and not silent and not player:
		world.record_event("economy", "%s completes great %s" % [s.name, bname],
			"%s has expanded its %s to the third and highest level, a work of local pride and usefulness." % [s.name, bname],
			1, {"civ_ids": [civ.id], "settlement_id": s.id, "region_id": s.region_id,
			"causes": ["Steady investment and a competent governor."],
			"immediate": "The %s now operates at full capacity." % bname, "location": s.name, "icon": "hammer"})
	if player:
		var title: String = ("%s upgrades %s in %s" if bool(check.get("is_upgrade", false)) else "%s builds %s in %s") % [civ.name, bname, s.name]
		world.record_event("economy", title, "%s has invested %d gold to %s the %s in %s." % [civ.name, int(round(float(cost.get("gold", 0.0)))), "upgrade" if bool(check.get("is_upgrade", false)) else "build", bname, s.name], 1, {
			"civ_ids": [civ.id], "settlement_id": s.id, "region_id": s.region_id,
			"causes": ["The ruler ordered the work and the treasury paid for it."],
			"immediate": "%s now has %s at level %d." % [s.name, bname, next_level], "location": s.name, "icon": "hammer"
		})
	s.add_history("Year %d — %s reached level %d." % [world.year, bname, next_level])
	return {"ok": true, "message": "%s is now level %d in %s." % [bname, next_level, s.name], "level": next_level}


static func infrastructure_cost(world: WorldState, civ: CivilizationState, s: SettlementState) -> Dictionary:
	var scale: float = 1.0 + s.infrastructure / 70.0
	var discount: float = clampf(Effects.mod(civ, "building_discount"), 0.0, 0.4)
	return {"gold": ceil(12.0 * scale * (1.0 - discount)), "stone": ceil(6.0 * scale * (1.0 - discount)), "timber": ceil(4.0 * scale * (1.0 - discount))}


static func can_upgrade_infrastructure(world: WorldState, civ: CivilizationState, s: SettlementState, quiet: bool = false) -> Dictionary:
	if s.infrastructure >= 99.0:
		return {"ok": false, "reason": ""} if quiet else {"ok": false, "reason": "Roads and bridges are already excellent here."}
	var cost: Dictionary = infrastructure_cost(world, civ, s)
	if civ.treasury < float(cost["gold"]):
		return {"ok": false, "reason": ""} if quiet else {"ok": false, "reason": "Lacks %.0f gold." % (float(cost["gold"]) - civ.treasury)}
	if float(s.inventory.get("stone", 0.0)) < float(cost["stone"]) or float(s.inventory.get("timber", 0.0)) < float(cost["timber"]):
		if quiet:
			return {"ok": false, "reason": ""}
		for gid: String in ["stone", "timber"]:
			if float(s.inventory.get(gid, 0.0)) < float(cost[gid]):
				return {"ok": false, "reason": "Lacks %.0f %s." % [float(cost[gid]) - float(s.inventory.get(gid, 0.0)), GameData.resource_name(gid).to_lower()]}
	return {"ok": true, "reason": "", "cost": cost}


static func upgrade_infrastructure(world: WorldState, civ: CivilizationState, s: SettlementState, player: bool = false, silent: bool = false) -> Dictionary:
	var check: Dictionary = can_upgrade_infrastructure(world, civ, s)
	if not bool(check["ok"]):
		return {"ok": false, "message": str(check["reason"])}
	var cost: Dictionary = check["cost"]
	civ.treasury = maxf(0.0, civ.treasury - float(cost["gold"]))
	s.inventory["stone"] = maxf(0.0, float(s.inventory.get("stone", 0.0)) - float(cost["stone"]))
	s.inventory["timber"] = maxf(0.0, float(s.inventory.get("timber", 0.0)) - float(cost["timber"]))
	world.market_demand["stone"] = float(world.market_demand.get("stone", 0.0)) + float(cost["stone"])
	world.market_demand["timber"] = float(world.market_demand.get("timber", 0.0)) + float(cost["timber"])
	s.infrastructure = minf(100.0, s.infrastructure + INFRA_INCREMENT)
	s.add_history("Year %d — Roads and bridges improved (%d%%)." % [world.year, int(round(s.infrastructure))])
	if player and not silent:
		world.record_event("economy", "Roads improved around %s" % s.name,
			"%s has rebuilt roads, bridges, and storehouses around %s. Infrastructure now stands at %d%%." % [civ.name, s.name, int(round(s.infrastructure))],
			1, {"civ_ids": [civ.id], "settlement_id": s.id, "region_id": s.region_id,
			"causes": ["The ruler paid for public works from the treasury and local stone."],
			"immediate": "Trade costs fall and goods move more easily.", "location": s.name, "icon": "road"})
	return {"ok": true, "message": "Infrastructure in %s rises to %d%%." % [s.name, int(round(s.infrastructure))]}


static func _two_ring_regions(world: WorldState, r: RegionState) -> Array[int]:
	# A candidate's distance checks only need hexes within two steps: anything
	# farther away is farther than 2.5 in the hex-distance metric. Region
	# adjacency is static, so the two-ring list is cached per region.
	var hit: Variant = world._two_ring_cache.get(r.id)
	if hit != null:
		return hit
	var ids: Array[int] = [r.id]
	var seen: Dictionary = {r.id: true}
	for nid: int in r.neighbors:
		if not seen.has(nid):
			seen[nid] = true
			ids.append(nid)
		var n: RegionState = world.region(nid)
		if n == null:
			continue
		for n2: int in n.neighbors:
			if not seen.has(n2):
				seen[n2] = true
				ids.append(n2)
	world._two_ring_cache[r.id] = ids
	return ids


static func _nearest_foreign_settlement(world: WorldState, civ_id: int, rid: int) -> float:
	var regs: Array[RegionState] = world.regions
	var origin: RegionState = regs[rid] if rid >= 0 and rid < regs.size() else null
	if origin == null:
		return 999.0
	var ax: float = float(origin.x) + 0.5 * float(origin.y & 1)
	var oy: float = float(origin.y)
	var nearest: float = 999.0
	for nid: int in _two_ring_regions(world, origin):
		var r2: RegionState = regs[nid] if nid >= 0 and nid < regs.size() else null
		if r2 == null or r2.settlement_id < 0:
			continue
		if r2.owner == civ_id:
			continue
		var dx: float = ax - (float(r2.x) + 0.5 * float(r2.y & 1))
		var dy: float = (oy - float(r2.y)) * 0.8660254
		var d: float = sqrt(dx * dx + dy * dy)
		if d < nearest:
			nearest = d
	return nearest


static func _nearest_any_settlement(world: WorldState, rid: int) -> float:
	var regs: Array[RegionState] = world.regions
	var origin: RegionState = regs[rid] if rid >= 0 and rid < regs.size() else null
	if origin == null:
		return 999.0
	var ax: float = float(origin.x) + 0.5 * float(origin.y & 1)
	var oy: float = float(origin.y)
	var nearest: float = 999.0
	for nid: int in _two_ring_regions(world, origin):
		var r2: RegionState = regs[nid] if nid >= 0 and nid < regs.size() else null
		if r2 == null or r2.settlement_id < 0:
			continue
		var dx: float = ax - (float(r2.x) + 0.5 * float(r2.y & 1))
		var dy: float = (oy - float(r2.y)) * 0.8660254
		var d: float = sqrt(dx * dx + dy * dy)
		if d < nearest:
			nearest = d
	return nearest


static func _reach_distances(world: WorldState, civ_id: int) -> Array:
	# Distances from the civilization's territory, up to three land steps.
	# Cached per ownership revision so expansion checks do not repeat the BFS.
	# Returns [owner_rev, PackedInt32Array distances, sorted reachable ids].
	var hit: Variant = world._reach_dist_cache.get(civ_id)
	if hit != null and int((hit as Array)[0]) == world._owner_rev:
		return hit
	var n: int = world.regions.size()
	var dist: PackedInt32Array = PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	var ids: PackedInt32Array = PackedInt32Array()
	var frontier: Array[int] = []
	for r: RegionState in world.regions:
		if r.land and r.owner == civ_id:
			dist[r.id] = 0
			ids.append(r.id)
			frontier.append(r.id)
	for depth: int in range(1, 4):
		var nxt: Array[int] = []
		for rid: int in frontier:
			for nid: int in world.land_neighbors(rid):
				if dist[nid] < 0:
					dist[nid] = depth
					ids.append(nid)
					nxt.append(nid)
		frontier = nxt
		if frontier.is_empty():
			break
	ids.sort()
	var data: Array = [world._owner_rev, dist, ids]
	world._reach_dist_cache[civ_id] = data
	return data


static func valid_found_sites(world: WorldState, civ: CivilizationState, max_results: int = 10) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not civ.alive:
		return out
	var reach_data: Array = _reach_distances(world, civ.id)
	var reach: PackedInt32Array = reach_data[1]
	var reach_ids: PackedInt32Array = reach_data[2]
	var regs: Array[RegionState] = world.regions
	var origins: Array = []
	for sid: int in civ.settlement_ids:
		var os: SettlementState = world.settlement(sid)
		if os == null or os.civ_id != civ.id or os.population < 150.0:
			continue
		var oreg: RegionState = world.region(os.region_id)
		origins.append([os, oreg])
	for rid: int in reach_ids:
		if reach[rid] > 3:
			continue
		var r: RegionState = regs[rid]
		if not r.land or r.lake or r.settlement_id >= 0:
			continue
		if r.owner != -1 and r.owner != civ.id:
			continue
		if r.base_fertility < 0.25 or r.elevation > 0.8:
			continue
		if world.land_neighbors(r.id).size() < 2:
			continue
		if _nearest_any_settlement(world, r.id) < 1.82:
			continue
		if _nearest_foreign_settlement(world, civ.id, r.id) < 2.5:
			continue
		var suitability: float = r.base_fertility * 0.48 + r.water * 0.14
		if r.river:
			suitability += 0.12
		if world.is_coastal(r.id):
			suitability += 0.06
		suitability += r.forest_climax * 0.04
		suitability -= absf(r.elevation - 0.4) * 0.12
		var best_origin: SettlementState = null
		var best_origin_score: float = -999.0
		var best_origin_dist: float = 9999.0
		var r_ax: float = float(r.x) + 0.5 * float(r.y & 1)
		var r_oy: float = float(r.y)
		for oe: Array in origins:
			var s: SettlementState = oe[0]
			var oreg: RegionState = oe[1]
			var d: float = 9999.0
			if oreg != null:
				var dx: float = (float(oreg.x) + 0.5 * float(oreg.y & 1)) - r_ax
				var dy: float = (float(oreg.y) - r_oy) * 0.8660254
				d = sqrt(dx * dx + dy * dy)
			var origin_score: float = s.population - d * 14.0
			if origin_score > best_origin_score:
				best_origin_score = origin_score
				best_origin = s
				best_origin_dist = d
		if best_origin == null:
			continue
		var total_score: float = suitability - minf(0.2, best_origin_dist * 0.018)
		out.append({"region_id": r.id, "origin_id": best_origin.id, "score": total_score, "suitability": suitability})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))
	if out.size() > max_results:
		out.resize(max_results)
	return out


static func can_found(world: WorldState, civ: CivilizationState, origin_sid: int, target_rid: int) -> Dictionary:
	if not civ.alive:
		return {"ok": false, "reason": "This civilization no longer exists."}
	var origin: SettlementState = world.settlement(origin_sid)
	if origin == null or origin.civ_id != civ.id:
		return {"ok": false, "reason": "Choose one of your own settlements as the home of the pioneers."}
	if origin.population < 150.0:
		return {"ok": false, "reason": "%s is too small to spare pioneers (150 people needed)." % origin.name}
	var r: RegionState = world.region(target_rid)
	if r == null or not r.land or r.lake:
		return {"ok": false, "reason": "Pioneers need open, workable land."}
	if r.settlement_id >= 0:
		return {"ok": false, "reason": "A settlement already stands there."}
	if r.owner != -1 and r.owner != civ.id:
		return {"ok": false, "reason": "That land belongs to another realm."}
	var reach: PackedInt32Array = _reach_distances(world, civ.id)[1]
	if target_rid < 0 or target_rid >= reach.size() or reach[target_rid] < 0 or reach[target_rid] > 3:
		return {"ok": false, "reason": "That site lies beyond your reach. Settle within three steps of your territory."}
	if r.base_fertility < 0.25 or r.elevation > 0.8:
		return {"ok": false, "reason": "The soil and terrain there cannot support a settlement."}
	if world.land_neighbors(target_rid).size() < 2:
		return {"ok": false, "reason": "The site is too isolated to grow."}
	if _nearest_any_settlement(world, target_rid) < 1.82:
		return {"ok": false, "reason": "Too close to an existing settlement. Leave room for fields and pasture."}
	if _nearest_foreign_settlement(world, civ.id, target_rid) < 2.5:
		return {"ok": false, "reason": "Too close to another realm's settlement; the border would be disputed at once."}
	if civ.treasury < FOUND_GOLD:
		return {"ok": false, "reason": "The treasury needs %.0f gold to equip the expedition." % (FOUND_GOLD - civ.treasury)}
	for gid: String in FOUND_GOODS:
		if float(origin.inventory.get(gid, 0.0)) < float(FOUND_GOODS[gid]):
			var missing_amt: float = float(FOUND_GOODS[gid]) - float(origin.inventory.get(gid, 0.0))
			var amt_text: String = "%.1f" % missing_amt if missing_amt < 2.0 else "%.0f" % missing_amt
			return {"ok": false, "reason": "%s lacks %s %s for the pioneers." % [origin.name, amt_text, GameData.resource_name(gid).to_lower()]}
	for gid: String in FOUND_FOOD:
		if float(origin.inventory.get(gid, 0.0)) < float(FOUND_FOOD[gid]):
			return {"ok": false, "reason": "%s lacks %.0f %s to feed the expedition." % [origin.name, float(FOUND_FOOD[gid]) - float(origin.inventory.get(gid, 0.0)), GameData.resource_name(gid).to_lower()]}
	return {"ok": true, "reason": ""}


static func found_settlement(world: WorldState, civ: CivilizationState, origin_sid: int, target_rid: int, player: bool = false) -> Dictionary:
	var check: Dictionary = can_found(world, civ, origin_sid, target_rid)
	if not bool(check["ok"]):
		return {"ok": false, "message": str(check["reason"])}
	var origin: SettlementState = world.settlement(origin_sid)
	var r: RegionState = world.region(target_rid)
	# Pay and provision the expedition.
	civ.treasury -= FOUND_GOLD
	for gid: String in FOUND_GOODS:
		origin.inventory[gid] = maxf(0.0, float(origin.inventory.get(gid, 0.0)) - float(FOUND_GOODS[gid]))
	for gid: String in FOUND_FOOD:
		origin.inventory[gid] = maxf(0.0, float(origin.inventory.get(gid, 0.0)) - float(FOUND_FOOD[gid]))
	# Move pioneers.
	var moving: float = minf(FOUND_MIGRANTS, origin.population - 100.0)
	var share: float = moving / maxf(origin.population, 1.0)
	for cohort: String in ["children", "adults", "elders"]:
		var amt: float = float(origin.cohorts.get(cohort, 0.0)) * share
		origin.cohorts[cohort] = maxf(0.0, float(origin.cohorts.get(cohort, 0.0)) - amt)
	origin.population = maxf(0.0, origin.population - moving)
	origin.migration_out += moving
	# Build the daughter settlement.
	var used_names: Dictionary = {}
	for s0: SettlementState in world.settlements:
		used_names[s0.name] = true
	var s: SettlementState = SettlementState.new()
	s.id = world.next_settlement_id
	world.next_settlement_id += 1
	s.name = NameGen.settlement_name(civ.culture_id, world.rng("names"), used_names)
	s.region_id = target_rid
	s.civ_id = civ.id
	s.founded_year = world.year
	s.population = moving
	s.cohorts = {"children": moving * 0.28, "adults": moving * 0.64, "elders": moving * 0.08}
	s.classes = {"farmers": 0.48, "laborers": 0.25, "artisans": 0.08, "merchants": 0.05, "scholars": 0.02, "officials": 0.04, "landowners": 0.08}
	s.class_satisfaction = {}
	for cid: String in GameData.CLASS_IDS:
		s.class_satisfaction[cid] = 0.55
	s.buildings = {"house": 1, "cropland": 1, "market_garden": 1, "well": 1}
	world.touch_buildings(s)
	s.inventory = _starter_inventory(r)
	s.wealth = 18.0
	s.infrastructure = 10.0
	s.satisfaction = 0.56
	s.last_food_ratio = 1.0
	s.last_clothing_ratio = 1.0
	s.tier = s.tier_for_population(s.population)
	s.governor = NotableFactory.governor(world, civ, world.rng("names"))
	s.add_history("Year %d — Founded by pioneers from %s." % [world.year, origin.name])
	world.settlements.append(s)
	# Territory and ownership.
	if r.owner != civ.id:
		world.set_region_owner(target_rid, civ.id)
	r.settlement_id = s.id
	r.was_settled = true
	for nid: int in r.neighbors:
		var n: RegionState = world.region(nid)
		if n == null or not n.land or n.owner >= 0:
			continue
		# Claim nearby empty land. Sharing a frontier with another realm is normal
		# and becomes a source of trade, friction, and border disputes.
		world.set_region_owner(nid, civ.id)
	world.rebuild_civ_settlement_lists()
	world._trade_partners_sig = ""
	world._reach_cache.clear()
	civ.last_found_year = world.year
	DevelopmentSim.calculate_services(world, s)
	DevelopmentSim.update_civ_admin(world, civ)
	origin.add_history("Year %d — Pioneers founded %s." % [world.year, s.name])
	# Pick a readable reason for the site.
	var site_reason: String = ""
	if r.river:
		site_reason = "A river valley offered fresh water and fertile soil."
	elif world.is_coastal(r.id):
		site_reason = "A sheltered coast offered water, fish, and a landing for boats."
	else:
		site_reason = "Open, fertile land offered room for fields and pasture."
	var eid: int = world.record_event("settlement", "%s is founded at %s" % [civ.name, s.name],
		"Pioneers from %s have settled at %s with %d people, seed grain, timber, and tools. %s The surrounding districts now answer to %s." % [origin.name, s.name, int(round(s.population)), site_reason, civ.name],
		2, {"civ_ids": [civ.id], "settlement_id": s.id, "region_id": target_rid,
		"causes": ["A growing population and a full treasury made expansion attractive." if not player else "The ruler sponsored an expedition to settle new land.", site_reason],
		"immediate": "The new settlement begins with homes, croplands, gardens, and a well. It will need time to grow.",
		"location": s.name, "icon": "flag"})
	return {"ok": true, "message": "Pioneers founded %s in %s." % [s.name, r.biome_display().to_lower()], "settlement_id": s.id, "event_id": eid}


static func _starter_inventory(r: RegionState) -> Dictionary:
	var inv: Dictionary = {}
	for rid: String in GameData.resources:
		inv[rid] = 0.0
	inv["grain"] = 20.0
	inv["vegetables"] = 10.0
	inv["livestock"] = 5.0
	inv["timber"] = 16.0
	inv["stone"] = 8.0
	inv["clay"] = 6.0
	inv["lumber"] = 6.0
	inv["tools"] = 4.0
	inv["clothing"] = 7.0
	inv["pottery"] = 2.0
	inv["building_materials"] = 4.0
	if r.forest < 0.25:
		inv["timber"] = 22.0
	return inv


static func abandon_settlement(world: WorldState, s: SettlementState, cause_text: String = "") -> void:
	if s == null or not world.settlements.has(s):
		return
	var civ: CivilizationState = world.civ(s.civ_id)
	var region: RegionState = world.region(s.region_id)
	var fallback_cap: int = -1
	if civ != null:
		for sid: int in civ.settlement_ids:
			if sid != s.id:
				var other: SettlementState = world.settlement(sid)
				if other != null and other.civ_id == civ.id:
					fallback_cap = sid
					break
	world.settlements.erase(s)
	world._settlement_plan_cache.erase(s.id)
	if region != null:
		region.settlement_id = -1
	world.rebuild_civ_settlement_lists()
	world._trade_partners_sig = ""
	world._reach_cache.clear()
	var causes: Array[String] = []
	if cause_text != "":
		causes.append(cause_text)
	if s.last_food_crisis_event > 0:
		causes.append("Hunger and its aftermath drove families away.")
	if causes.is_empty():
		causes.append("Too few people remained to keep homes, fields, and wells tended.")
	var last_of_civ: bool = civ == null or fallback_cap < 0
	var title: String = "The last hearths of %s go dark" if last_of_civ else "%s is abandoned" % s.name
	var text: String = "The settlement of %s has been abandoned after its population fell below %d." % [s.name, int(round(s.population))]
	if last_of_civ and civ != null:
		text += " With no settlements left, %s can no longer act as a state." % civ.name
	world.record_event("settlement", title, text, 3 if last_of_civ else 2, {
		"civ_ids": [civ.id] if civ != null else [], "settlement_id": s.id,
		"region_id": s.region_id, "causes": causes,
		"cause_ids": [s.last_food_crisis_event] if s.last_food_crisis_event > 0 else [],
		"immediate": "Its fields and houses fall silent; nearby realms may claim the empty district.",
		"location": s.name, "icon": "home"})
	if last_of_civ and civ != null:
		civ.alive = false
		civ.settlement_ids.clear()
		# Release any territory still marked as owned by the vanished state.
		for r: RegionState in world.regions:
			if r.owner == civ.id:
				world.set_region_owner(r.id, -1)
		for w: WarState in world.wars:
			if w.active and (w.attacker == civ.id or w.defender == civ.id):
				w.active = false
	else:
		if civ != null and civ.capital_id == s.id:
			civ.capital_id = fallback_cap
