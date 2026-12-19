class_name GodMode
extends RefCounted
## Interactive God Mode. Every function here changes the living simulation
## directly (no reset) and records a causally explained chronicle event.

const DEFAULT_BUILDINGS: Dictionary = {"house": 1, "cropland": 1, "market_garden": 1, "pasture": 1, "lumber_camp": 1, "market": 1, "council_hall": 1, "well": 1}


static func _fmt_num(v: float) -> String:
	return str(int(round(v)))


## Keeps stored moisture in step with mean annual rainfall after a God edit.
static func _refresh_region_moisture(r: RegionState) -> void:
	if r == null or not r.land:
		return
	r.moisture = EnvironmentSim.moisture_equilibrium_for(r.rainfall / 12.0, r.temp_current, r.river, r.forest)


static func _require_god(world: WorldState) -> Dictionary:
	if world == null:
		return {"ok": false, "message": "No world is loaded."}
	if str(world.settings.get("mode", "")) != "god":
		return {"ok": false, "message": "God Mode tools are only available in a God Mode world."}
	return {"ok": true}


static func _pick_free_color(world: WorldState, new_id: int) -> String:
	var used: Dictionary = {}
	for c: CivilizationState in world.civs:
		used[c.color_hex] = true
	for i: int in range(WorldGen.CIV_PALETTE.size()):
		var cand: String = WorldGen.CIV_PALETTE[(new_id + i) % WorldGen.CIV_PALETTE.size()]
		if not used.has(cand):
			return cand
	return WorldGen.CIV_PALETTE[new_id % WorldGen.CIV_PALETTE.size()]


static func _find_free_land(world: WorldState, preferred_rid: int = -1) -> RegionState:
	if preferred_rid >= 0:
		var pr: RegionState = world.region(preferred_rid)
		if pr != null and pr.land and pr.settlement_id < 0:
			return pr
	var best: RegionState = null
	var best_score: float = -999.0
	for r: RegionState in world.regions:
		if not r.land or r.settlement_id >= 0:
			continue
		if r.biome == "mountains" or r.elevation > 0.78:
			continue
		var s: float = r.base_fertility + (0.25 if r.owner < 0 else 0.0) + (0.1 if r.river else 0.0)
		if s > best_score:
			best_score = s
			best = r
	return best


static func create_civilization(world: WorldState, args: Dictionary = {}) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var r: RegionState = _find_free_land(world, int(args.get("region_id", -1)))
	if r == null:
		return {"ok": false, "message": "No free land district is available. Lower land or free a district first."}
	var rng: RandomNumberGenerator = world.rng("god")
	var cid_rng: RandomNumberGenerator = world.rng("culture")
	var civ: CivilizationState = CivilizationState.new()
	civ.id = world.civs.size()
	civ.alive = true
	civ.monuments_placed = true
	civ.founded_year = world.year
	var ckeys: Array = GameData.cultures.keys()
	civ.culture_id = str(args.get("culture_id", ""))
	if civ.culture_id == "" or not GameData.cultures.has(civ.culture_id):
		civ.culture_id = str(ckeys[rng.randi_range(0, maxi(0, ckeys.size() - 1))]) if not ckeys.is_empty() else ""
	var cdef: Dictionary = GameData.cultures.get(civ.culture_id, {})
	civ.culture_name = str(cdef.get("name", "Folk"))
	for t: Variant in cdef.get("traditions", []):
		civ.culture_traditions.append(str(t))
	civ.culture_architecture = str(cdef.get("architecture", ""))
	civ.language_family = str(cdef.get("language_family", ""))
	civ.name = str(args.get("name", "")).strip_edges()
	var used_names: Dictionary = {}
	for c: CivilizationState in world.civs:
		used_names[c.name] = true
	if civ.name == "":
		civ.name = NameGen.civ_name(civ.culture_id, rng, used_names)
	elif used_names.has(civ.name):
		civ.name += " II"
	civ.adjective = NameGen.adjective_for(civ.culture_id, civ.name)
	civ.color_hex = _pick_free_color(world, civ.id)
	civ.treasury = float(args.get("treasury", 200.0))
	civ.tax_rate = 0.18
	civ.stability = 0.6
	civ.legitimacy = 0.62
	civ.prestige = float(args.get("prestige", 4.0))
	civ.government = str(args.get("government", "monarchy"))
	if not GameData.governments.has(civ.government):
		civ.government = "monarchy" if GameData.governments.has("monarchy") else str(GameData.governments.keys()[0])
	# Culture profile, ruler and personality are built before the realm enters the list.
	CultureSim.ensure_identity(civ, cid_rng)
	civ.ruler = NotableFactory.ruler(world, civ, rng, false, null, "ruler")
	civ.ruler.history.clear()
	if civ.ruler.name == "":
		civ.ruler.name = NameGen.person_name(civ.culture_id, rng, civ.ruler.dynasty)
	civ.ruler.history.append("Year %d — Proclaimed %s of %s." % [world.year, civ.ruler_title(), civ.name])
	civ.personality = WorldGen._initial_personality(civ, rng)
	civ.goals = ["secure food", "grow the capital"]
	world.civs.append(civ)
	# Capital settlement on the chosen district.
	var s: SettlementState = SettlementState.new()
	s.id = world.next_settlement_id
	world.next_settlement_id += 1
	s.name = str(args.get("settlement_name", "")).strip_edges()
	if s.name == "":
		var used_s: Dictionary = {}
		for old_s: SettlementState in world.settlements:
			used_s[old_s.name] = true
		s.name = NameGen.settlement_name(civ.culture_id, rng, used_s)
	s.region_id = r.id
	s.civ_id = civ.id
	s.founded_year = world.year
	var pop: float = clampf(float(args.get("population", 240.0)), 20.0, 20000.0)
	s.population = pop
	s.cohorts = {"children": pop * 0.29, "adults": pop * 0.61, "elders": pop * 0.10}
	s.classes = PopulationSim.CLASS_BASE_SHARES.duplicate()
	s.buildings = DEFAULT_BUILDINGS.duplicate()
	world.touch_buildings(s)
	s.inventory = WorldGen._initial_inventory(rng, r)
	s.wealth = maxf(40.0, pop * 0.35)
	s.infrastructure = 20.0
	s.satisfaction = 0.6
	s.tier = s.tier_for_population(pop)
	s.governor = NotableFactory.governor(world, civ, rng)
	s.governor.name = NameGen.person_name(civ.culture_id, rng, s.governor.dynasty)
	s.faith_mix = {}
	s.culture_mix = {}
	world.settlements.append(s)
	civ.capital_id = s.id
	civ.settlement_ids = [s.id]
	world.rebuild_civ_settlement_lists()
	r.owner = civ.id
	world._border_counts_dirty = true
	world._region_count_cache.clear()
	world._owner_rev += 1
	world._reach_dist_cache.clear()
	r.settlement_id = s.id
	r.was_settled = true
	r.owner_history.append({"year": world.year, "civ": civ.id})
	for nid: int in r.neighbors:
		var n: RegionState = world.region(nid)
		if n != null and n.land and n.owner < 0 and n.settlement_id < 0 and n.biome != "mountains":
			world.set_region_owner(nid, civ.id)
	world._border_cache.clear()
	world._land_neighbors_cache.clear()
	world._owned_reach_cache.clear()
	world._trade_partners_sig = ""
	world._trade_partner_sets = {}
	# Faith, society, notables, modifiers and initial diplomacy.
	ReligionSim.found_religion(world, civ, {}, true)
	civ.religion_id = int(civ.religion_id)
	for n2: NotablePerson in [NotableFactory.courtier(world, civ, rng, "scholar"), NotableFactory.courtier(world, civ, rng, "merchant"), NotableFactory.courtier(world, civ, rng, "magistrate")]:
		_populate_notable_persona(civ, n2)
		civ.notables.append(n2)
	civ.religious_tolerance = 0.5
	civ.social_mobility = 0.35
	civ.class_wealth = SocietySim._base_class_wealth()
	civ.society_type = "tribal" if civ.government in ["tribal_confederation", "clan_chiefdom"] else "monarchy"
	SocietySim._update_society_type(world, civ, true, rng)
	for member: NotablePerson in [civ.ruler, s.governor] + civ.notables:
		_populate_notable_persona(civ, member)
	_populate_notable_persona(civ, civ.ruler)
	_populate_notable_persona(civ, s.governor)
	SocietySim._populate_citizens(world, civ, s, rng)
	IdentitySim.prepare_civ(world, civ)
	StatecraftSim.register_new_civ(world, civ)
	Effects.refresh(civ)
	for other: CivilizationState in world.civs:
		if other.id == civ.id or not other.alive:
			continue
		other.relations[str(civ.id)] = 0.0
		civ.relations[str(other.id)] = 0.0
		DiplomacySim.update_relation(world, other, civ, true)
		DiplomacySim.update_relation(world, civ, other, true)
	world.record_event("civ", "%s is founded at %s" % [civ.name, s.name],
		"A new people, the %s, take shape around %s under %s, %s. %d settlers begin the chronicle of %s." % [civ.culture_name, s.name, civ.ruler.name, civ.ruler_title().to_lower(), int(round(pop)), civ.name],
		3, {"civ_ids": [civ.id], "settlement_id": s.id, "region_id": r.id, "location": s.name,
			"causes": ["A divine hand gathered a people and raised a capital on fresh land."],
			"immediate": "A new realm enters the world with its own culture, faith, ruler and society.", "icon": "flag"})
	return {"ok": true, "message": "%s is founded at %s." % [civ.name, s.name], "civ_id": civ.id, "settlement_id": s.id, "region_id": r.id}


static func _populate_notable_persona(civ: CivilizationState, n: NotablePerson) -> void:
	if n == null:
		return
	if n.religion_id < 0:
		n.religion_id = civ.religion_id
	var ident: Dictionary = CultureSim.ensure_identity(civ)
	n.culture_name = str(ident.get("name", civ.culture_name))
	if n.aspiration == "":
		var r: RandomNumberGenerator = RandomNumberGenerator.new()
		r.seed = hash("persona:%d:%s" % [n.id, n.name])
		var pool: Array = ["leader", "wealth", "faith", "scholar", "military", "influence", "community"] if n.role == "ruler" else ["wealth", "scholar", "faith", "community", "influence", "leader"]
		n.aspiration = str(pool[r.randi_range(0, pool.size() - 1)])
		n.personality = {"ambition": snappedf(r.randf_range(0.25, 0.9), 0.01), "compassion": snappedf(r.randf_range(0.2, 0.85), 0.01), "caution": snappedf(r.randf_range(0.2, 0.85), 0.01), "piety": snappedf(r.randf_range(0.15, 0.9), 0.01), "loyalty": snappedf(r.randf_range(0.35, 0.95), 0.01)}
		n.fears = ["losing the realm's trust", "a rival's ambition", "famine or plague", "foreign conquest"]
		n.values = ["legacy", "duty", "honour"]
		n.loyalties = ["the realm", "their house", "the faith"]
		n.wealth = float(60 + n.age * 2)
	if n.family.is_empty():
		var r2: RandomNumberGenerator = RandomNumberGenerator.new()
		r2.seed = hash("family:%d:%s" % [n.id, n.name])
		n.family = ["Spouse: " + NameGen.person_name(civ.culture_id, r2).split(" ")[0], "Heir: " + NameGen.person_name(civ.culture_id, r2).split(" ")[0]]


static func destroy_civilization(world: WorldState, cid: int) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(cid)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "That civilization no longer exists."}
	var name_old: String = civ.name
	var s_list: Array[SettlementState] = world.civ_settlements(cid)
	for s: SettlementState in s_list:
		ConstructionSim.abandon_settlement(world, s, "The old realm was unmade and its people scattered.")
	civ.alive = false
	for r: RegionState in world.regions:
		if r.owner == cid:
			world.set_region_owner(r.id, -1)
	for w: WarState in world.wars:
		if w.active and (w.attacker == cid or w.defender == cid):
			w.active = false
	civ.settlement_ids.clear()
	world.rebuild_civ_settlement_lists()
	world._border_cache.clear()
	var cid_w: int = world.events.size()
	for w2: WarState in world.wars:
		if w2.end_event_id == 0 and w2.active == false and (w2.attacker == cid or w2.defender == cid):
			w2.end_event_id = cid_w
	world.record_event("civ", "%s passes from history" % name_old,
		"The realm of %s is no more. Its cities are emptied, its territories return to the wild, and neighbouring powers look on in awe and dread." % name_old,
		3, {"civ_ids": [cid], "location": name_old, "causes": ["A divine act unmade the realm and dispersed its people."],
			"immediate": "All its settlements are abandoned and its land becomes unclaimed.", "icon": "flag"})
	return {"ok": true, "message": "%s has been removed from the world." % name_old}


static func found_settlement(world: WorldState, civ_id: int, rid: int, name: String = "", pop: float = 120.0) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living civilization."}
	var r: RegionState = world.region(rid)
	if r == null or not r.land:
		return {"ok": false, "message": "Select a land district for the new settlement."}
	if r.settlement_id >= 0:
		return {"ok": false, "message": "There is already a settlement in that district."}
	var rng: RandomNumberGenerator = world.rng("god")
	var s: SettlementState = SettlementState.new()
	s.id = world.next_settlement_id
	world.next_settlement_id += 1
	var used_s: Dictionary = {}
	for old_s: SettlementState in world.settlements:
		used_s[old_s.name] = true
	s.name = name.strip_edges()
	if s.name == "":
		s.name = NameGen.settlement_name(civ.culture_id, rng, used_s)
	s.region_id = r.id
	s.civ_id = civ.id
	s.founded_year = world.year
	var amount: float = clampf(pop, 25.0, 20000.0)
	s.population = amount
	s.cohorts = {"children": amount * 0.29, "adults": amount * 0.61, "elders": amount * 0.10}
	s.classes = (civ.classes.duplicate(true) if not civ.classes.is_empty() else PopulationSim.CLASS_BASE_SHARES.duplicate(true))
	s.buildings = DEFAULT_BUILDINGS.duplicate()
	world.touch_buildings(s)
	s.inventory = WorldGen._initial_inventory(rng, r)
	s.wealth = maxf(30.0, amount * 0.3)
	s.infrastructure = 15.0
	s.satisfaction = 0.58
	s.tier = s.tier_for_population(amount)
	s.governor = NotableFactory.governor(world, civ, rng)
	s.governor.name = NameGen.person_name(civ.culture_id, rng, s.governor.dynasty)
	_populate_notable_persona(civ, s.governor)
	world.settlements.append(s)
	r.settlement_id = s.id
	r.was_settled = true
	world.set_region_owner(r.id, civ.id)
	var religion_mix: Dictionary = civ.religion_mix.duplicate(true)
	s.faith_mix = religion_mix
	var ident: Dictionary = CultureSim.ensure_identity(civ)
	s.culture_mix = {str(ident.get("name", civ.culture_name)): 1.0}
	world.rebuild_civ_settlement_lists()
	SocietySim._populate_citizens(world, civ, s, rng)
	world._border_cache.clear()
	world._trade_partners_sig = ""
	world.record_event("settlement", "%s is founded in %s" % [s.name, civ.name],
		"By a wonder of creation, %s rises in a single season. %d settlers raise homes, fields and a hall in the %s district." % [s.name, int(round(amount)), r.biome_display().to_lower()],
		2, {"civ_ids": [civ.id], "settlement_id": s.id, "region_id": r.id, "location": s.name,
			"causes": ["A divine hand planted a new settlement on chosen land."],
			"immediate": "%s joins %s as a new settlement of %d people." % [s.name, civ.name, int(round(amount))], "icon": "home"})
	s.add_history("Year %d — Founded by divine will with %d settlers." % [world.year, int(round(amount))])
	return {"ok": true, "message": "%s is founded in %s." % [s.name, civ.name], "settlement_id": s.id}


static func claim_region(world: WorldState, civ_id: int, rid: int) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	var r: RegionState = world.region(rid)
	if civ == null or not civ.alive or r == null or not r.land:
		return {"ok": false, "message": "Select a living realm and a land district."}
	var old_owner: int = r.owner
	var old_name: String = world.civ(old_owner).name if old_owner >= 0 and world.civ(old_owner) != null else "unclaimed land"
	world.set_region_owner(rid, civ_id)
	world._border_cache.clear()
	world.record_event("politics", "%s claims %s District %d,%d" % [civ.name, r.biome_display().to_lower(), r.x + 1, r.y + 1],
		"%s extends its sovereignty over the district, taken from %s. The old borders are redrawn." % [civ.name, old_name], 2,
		{"civ_ids": [civ.id], "region_id": r.id, "location": civ.name, "causes": ["A divine decree redrew the map of sovereignty."],
		"immediate": "The district now belongs to %s." % civ.name, "icon": "flag"})
	return {"ok": true, "message": "%s now claims the district." % civ.name}


static func change_population(world: WorldState, sid: int, mode: String, amount: float) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var s: SettlementState = world.settlement(sid)
	if s == null:
		return {"ok": false, "message": "Select a settlement first."}
	var before: float = s.population
	var next: float = before + amount if mode == "add" else amount
	next = clampf(next, 1.0, 120000.0)
	s.population = next
	var children_share: float = float(s.cohorts.get("children", 0.29)) / maxf(1.0, before) if before > 0.0 else 0.29
	var adults_share: float = float(s.cohorts.get("adults", 0.61)) / maxf(1.0, before) if before > 0.0 else 0.61
	var elders_share: float = maxf(0.0, 1.0 - children_share - adults_share)
	s.cohorts = {"children": next * children_share, "adults": next * adults_share, "elders": next * elders_share}
	var civ: CivilizationState = world.civ(s.civ_id)
	if civ != null:
		SocietySim._populate_citizens(world, civ, s, world.rng("god"))
	world.record_event("settlement", "%s's population changes to %s" % [s.name, _fmt_num(next)],
		"Where there were %s people in %s, there are now %s. Homes, markets and fields feel the sudden change." % [_fmt_num(before), s.name, _fmt_num(next)],
		2, {"civ_ids": [s.civ_id], "settlement_id": s.id, "region_id": s.region_id, "location": s.name,
			"causes": ["A divine act moved the tide of births, newcomers or departures."],
			"immediate": "The settlement now holds %s people." % _fmt_num(next), "icon": "citizen"})
	return {"ok": true, "message": "%s now has %s people." % [s.name, _fmt_num(next)]}


static func edit_resource(world: WorldState, civ_id: int, sid: int, resource_id: String, mode: String, amount: float) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living civilization."}
	if resource_id == "gold" or resource_id == "treasury":
		var next_gold: float = maxf(0.0, civ.treasury + amount if mode == "add" else amount)
		civ.treasury = minf(next_gold, 999999.0)
		world.record_event("economy", "%s's treasury swells" % civ.name if next_gold >= civ.treasury else "%s's treasury is lightened" % civ.name,
			"By a divine act the treasury of %s now holds %s gold." % [civ.name, _fmt_num(civ.treasury)], 1,
			{"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name, "causes": ["A divine hand touched the royal coffers."],
			"immediate": "Treasury is %s gold." % _fmt_num(civ.treasury), "icon": "coin"})
		return {"ok": true, "message": "%s treasury is now %s gold." % [civ.name, _fmt_num(civ.treasury)]}
	if not GameData.resources.has(resource_id):
		return {"ok": false, "message": "Unknown resource."}
	var s: SettlementState = world.settlement(sid)
	if s == null:
		s = world.settlement(civ.capital_id)
	if s == null:
		return {"ok": false, "message": "Select a settlement of that realm."}
	var before: float = float(s.inventory.get(resource_id, 0.0))
	var next: float = maxf(0.0, before + amount if mode == "add" else amount)
	s.inventory[resource_id] = next
	world.record_event("economy", "%s's stores of %s change" % [s.name, GameData.resource_name(resource_id)],
		"Stores of %s in %s shift from %s to %s units at a word." % [GameData.resource_name(resource_id).to_lower(), s.name, _fmt_num(before), _fmt_num(next)], 1,
		{"civ_ids": [civ.id], "settlement_id": s.id, "region_id": s.region_id, "location": s.name,
		"causes": ["A divine hand altered the settlement's stores."], "immediate": "%s now holds %s %s." % [s.name, _fmt_num(next), GameData.resource_name(resource_id).to_lower()], "icon": "cart"})
	return {"ok": true, "message": "%s now holds %s %s." % [s.name, _fmt_num(next), GameData.resource_name(resource_id)]}


static func _clear_geo_caches(world: WorldState, rid: int = -1) -> void:
	world.invalidate_terrain(rid)


static func terraform(world: WorldState, rid: int, op: String, value: float = 0.0) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var r: RegionState = world.region(rid)
	if r == null:
		return {"ok": false, "message": "Select a district first."}
	var label: String = ""
	match op:
		"mountain":
			if not r.land:
				return {"ok": false, "message": "Raise land from the sea before lifting mountains."}
			r.elevation = clampf(maxf(r.elevation, 0.78) + 0.12, 0.0, 1.0)
			r.biome = "mountains"
			r.forest = minf(r.forest, 0.24)
			r.forest_climax = minf(r.forest_climax, 0.3)
			r.base_fertility = minf(r.base_fertility, 0.25)
			r.fertility = r.base_fertility * r.soil_health
			r.deposits["stone"] = maxf(float(r.deposits.get("stone", 0.0)), 0.62)
			r.deposits["iron_ore"] = maxf(float(r.deposits.get("iron_ore", 0.0)), 0.42)
			r.deposit_max["stone"] = maxf(float(r.deposit_max.get("stone", 0.0)), float(r.deposits["stone"]))
			r.deposit_max["iron_ore"] = maxf(float(r.deposit_max.get("iron_ore", 0.0)), float(r.deposits["iron_ore"]))
			r.temperature = clampf(r.temperature - 3.0, -18.0, 34.0)
			label = "mountains rise"
		"hills":
			if not r.land:
				return {"ok": false, "message": "Only land can rise."}
			r.elevation = clampf(r.elevation + 0.18, 0.0, 0.98)
			if r.biome != "mountains" and r.elevation > 0.72:
				r.biome = "mountains"
			label = "hills uplift"
		"level":
			if not r.land:
				return {"ok": false, "message": "Only land can be levelled."}
			r.elevation = 0.36
			if r.biome == "mountains":
				r.biome = "grassland"
				r.base_fertility = maxf(r.base_fertility, 0.62)
			r.fertility = r.base_fertility * r.soil_health
			label = "land is levelled"
		"river":
			if not r.land:
				return {"ok": false, "message": "Rivers need land to run through."}
			r.river = true
			var best_to: int = -1
			var best_e: float = 2.0
			for nid: int in r.neighbors:
				var n: RegionState = world.region(nid)
				if n != null:
					var e: float = n.elevation - (0.3 if not n.land and not n.lake else 0.0)
					if e < best_e:
						best_e = e
						best_to = nid
			r.flow_to = best_to
			r.water = clampf(r.water + 0.2, 0.0, 1.0)
			r.base_fertility = minf(1.25, r.base_fertility + 0.12)
			r.fertility = r.base_fertility * r.soil_health
			label = "a new river runs to the sea"
		"forest":
			if not r.land:
				return {"ok": false, "message": "Forests need land."}
			r.forest = clampf(r.forest + 0.35, 0.0, 0.96)
			r.forest_climax = maxf(r.forest_climax, r.forest)
			label = "groves and woodlands spread"
		"fertile":
			if not r.land:
				return {"ok": false, "message": "Only land can be made fertile."}
			r.base_fertility = minf(1.25, r.base_fertility + 0.25)
			r.soil_health = 1.0
			r.fertility = r.base_fertility
			if r.biome in ["desert", "tundra", "mountains"]:
				r.biome = "grassland"
			label = "the soil grows dark and fertile"
		"make_land":
			if r.land:
				return {"ok": false, "message": "That district is already land."}
			if r.settlement_id >= 0:
				return {"ok": false, "message": "A settlement occupies that district."}
			r.land = true
			r.lake = false
			r.biome = "grassland"
			r.elevation = 0.38
			r.temperature = 15.0
			r.rainfall = 950.0
			r.temp_current = 15.0
			r.rain_current = r.rainfall / 12.0
			r.base_fertility = 0.68
			r.fertility = 0.68
			r.soil_health = 1.0
			r.forest = 0.25
			r.forest_climax = 0.4
			r.water = 0.55
			r.moisture = 0.55
			r.vegetation_climax = 0.0
			r.deposits = {"stone": 0.3, "clay": 0.35, "iron_ore": 0.2, "copper_ore": 0.22, "coal": 0.15}
			r.deposit_max = r.deposits.duplicate(true)
			r.owner = -1
			world._border_counts_dirty = true
			world._region_count_cache.clear()
			world._owner_rev += 1
			world._reach_dist_cache.clear()
			r.was_settled = false
			PlanetSim.ensure_region(world, r)
			label = "land rises from the water"
		"make_bay":
			if not r.land:
				return {"ok": false, "message": "That district is already water."}
			if r.settlement_id >= 0:
				return {"ok": false, "message": "A settlement stands here. Remove it before flooding the district."}
			r.land = false
			r.lake = false
			r.biome = "ocean"
			r.elevation = 0.0
			r.forest = 0.0
			r.forest_climax = 0.0
			r.base_fertility = 0.0
			r.fertility = 0.0
			r.river = false
			r.flow_to = -1
			r.water = 1.0
			r.deposits = {}
			r.deposit_max = {}
			if r.owner >= 0:
				world.set_region_owner(r.id, -1)
			r.vegetation = 0.0
			r.vegetation_climax = 0.0
			r.wildlife = {}
			r.snow = 0.0
			r.erosion = 0.0
			r.eco_stage = ""
			label = "the land sinks beneath a new bay"
		"forest_fire":
			if not r.land:
				return {"ok": false, "message": "Only land can burn."}
			var fire_res: Dictionary = EnvironmentSim.ignite_wildfire(world, r, 0.72)
			if not bool(fire_res.get("ok", false)):
				return fire_res
			r.soil_health = maxf(0.55, r.soil_health - 0.15)
			_refresh_region_moisture(r)
			label = "wildfire sweeps the district and may spread to dry neighbours"
			return {"ok": true, "message": "District reshaped: %s." % label}
		"clear_anomaly":
			r.anomaly = ""
			r.anomaly_months = 0
			r.anomaly_severity = 0.0
			r.disaster_cooldown = 6
			label = "the skies calm and the disaster ends"
		"seed_wildlife":
			if not r.land:
				return {"ok": false, "message": "Only land can host wildlife."}
			PlanetSim.ensure_region(world, r)
			PlanetSim.seed_wildlife(world, r, 1.0, true)
			r.eco_stage = "healthy"
			r.habitat_health = PlanetSim.habitat_quality(world, r)
			label = "wildlife, birds and fish return to the district"
		"restore_ecology":
			if not r.land:
				return {"ok": false, "message": "Only land ecology can be restored."}
			PlanetSim.ensure_region(world, r)
			r.soil_health = 1.0
			r.erosion = 0.0
			r.pollution = 0.0
			r.water_table = 0.85
			r.moisture = maxf(r.moisture, 0.55)
			r.vegetation = clampf(r.vegetation_climax, 0.05, 1.0)
			r.forest = minf(0.95, maxf(r.forest, r.forest_climax * 0.9))
			r.eco_stage = "healthy"
			r.eco_cooldown = 0
			r.eco_event_id = 0
			PlanetSim.seed_wildlife(world, r, 0.9, true)
			r.habitat_health = PlanetSim.habitat_quality(world, r)
			label = "soil, water, woodland and wildlife are restored"
		"climate":
			if not r.land:
				return {"ok": false, "message": "Select a land district to shape its climate."}
			var temp_delta: float = float(value)
			var rain_delta: float = 0.0
			var parts: Array[String] = []
			# value packs temperature delta; rain is handled by separate op.
			r.temperature = clampf(r.temperature + temp_delta, -18.0, 36.0)
			r.temp_current = r.temperature
			r.biome = WorldGen._pick_biome(r.temperature, r.rainfall, r.elevation, 0.0)
			parts.append("temperature shifts to %d°C" % int(round(r.temperature)))
			label = ", ".join(parts)
		"rainfall":
			if not r.land:
				return {"ok": false, "message": "Select a land district."}
			r.rainfall = clampf(r.rainfall * (1.0 + clampf(value, -0.6, 0.9)), 70.0, 3000.0)
			r.rain_current = r.rainfall / 12.0
			r.biome = WorldGen._pick_biome(r.temperature, r.rainfall, r.elevation, 0.0)
			label = "rainfall becomes %d mm a year" % int(round(r.rainfall))
		_:
			return {"ok": false, "message": "Unknown terrain action."}
	if not r.land:
		r.temperature = 14.0
		r.rainfall = 1000.0
	_refresh_region_moisture(r)
	if r.land:
		if r.vegetation_climax <= 0.0:
			PlanetSim.ensure_region(world, r)
		PlanetSim._refresh_weather(world, r)
	_clear_geo_caches(world, r.id)
	world.record_event("environment", "%s: %s" % [r.biome_display() + " District %d,%d" % [r.x + 1, r.y + 1], label.capitalize()],
		"A divine act reshapes the district: %s. Climate, neighbours, wildlife and the people who live nearby will feel the change." % label,
		2, {"region_id": r.id, "settlement_id": r.settlement_id, "civ_ids": [r.owner] if r.owner >= 0 else [], "location": "District %d,%d" % [r.x + 1, r.y + 1],
			"causes": ["A divine hand reshaped land, water or climate."], "immediate": "The map and local conditions change at once.", "icon": "mountain"})
	return {"ok": true, "message": "District reshaped: %s." % label}


static func set_tech(world: WorldState, civ_id: int, tid: String, learned: bool) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living civilization."}
	if not GameData.technologies.has(tid):
		return {"ok": false, "message": "Unknown technology."}
	var was: bool = civ.has_tech(tid)
	if was == learned:
		return {"ok": true, "message": "%s already %s %s." % [civ.name, "knows" if learned else "lacks", GameData.tech_name(tid)]}
	if learned:
		civ.techs[tid] = true
	else:
		civ.techs.erase(tid)
	Effects.refresh(civ)
	TechnologySim.update_world_era(world, false)
	world.record_event("tech", "%s %s %s" % [civ.name, "discovers" if learned else "forgets", GameData.tech_name(tid)],
		"By a divine gift, %s %s the secrets of %s." % [civ.name, "gains" if learned else "loses", GameData.tech_name(tid)], 3 if learned else 2,
		{"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
		"causes": ["A divine hand opened or closed the gates of knowledge."], "immediate": "The realm's abilities and research change at once.", "icon": "book"})
	return {"ok": true, "message": "%s %s %s." % [civ.name, "now knows" if learned else "no longer knows", GameData.tech_name(tid)]}


static func set_law(world: WorldState, civ_id: int, lid: String, active: bool) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living civilization."}
	if not GameData.laws.has(lid):
		return {"ok": false, "message": "Unknown law."}
	if active:
		civ.laws[lid] = true
	else:
		civ.laws.erase(lid)
	civ.law_cooldowns.erase(lid)
	Effects.refresh(civ)
	var lname: String = str(GameData.laws[lid].get("name", lid.capitalize()))
	world.record_event("politics", "%s %s %s" % [civ.name, "enacts" if active else "repeals", lname],
		"By divine decree, %s becomes law in %s%s" % [lname, civ.name, " and the realm begins to live under it." if active else " no longer binds the realm."], 2,
		{"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
		"causes": ["A divine hand rewrote the law of the realm."], "immediate": "Laws, taxes and class moods adjust at once.", "icon": "scroll"})
	return {"ok": true, "message": "%s is %s in %s." % [lname, "now law" if active else "repealed", civ.name]}


static func set_treaty(world: WorldState, a_id: int, b_id: int, kind: String, active: bool) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var a: CivilizationState = world.civ(a_id)
	var b: CivilizationState = world.civ(b_id)
	if a == null or b == null or not a.alive or not b.alive or a.id == b.id:
		return {"ok": false, "message": "Choose two different living realms."}
	if not DiplomacySim.TREATY_KINDS.has(kind):
		return {"ok": false, "message": "Unknown treaty kind."}
	if not a.treaties.has(str(b.id)):
		a.treaties[str(b.id)] = {}
	if not b.treaties.has(str(a.id)):
		b.treaties[str(a.id)] = {}
	(a.treaties[str(b.id)] as Dictionary)[kind] = active
	(b.treaties[str(a.id)] as Dictionary)[kind] = active
	if active and kind in ["alliance", "non_aggression"]:
		var until: float = float(world.tick_count) + (720.0 if kind == "alliance" else 432.0)
		a.law_cooldowns["pact_%s_%d" % [kind, b.id]] = until
		b.law_cooldowns["pact_%s_%d" % [kind, a.id]] = until
	if active:
		a.relations[str(b.id)] = clampf(a.relation_with(b.id) + 12.0, -100.0, 100.0)
		b.relations[str(a.id)] = clampf(b.relation_with(a.id) + 12.0, -100.0, 100.0)
	else:
		a.relations[str(b.id)] = clampf(a.relation_with(b.id) - 8.0, -100.0, 100.0)
		b.relations[str(a.id)] = clampf(b.relation_with(a.id) - 8.0, -100.0, 100.0)
	var tname: String = str(DiplomacySim.TREATY_NAMES.get(kind, kind))
	if active:
		StatecraftSim.on_treaty_signed(world, a, b, kind)
	else:
		StatecraftSim.on_treaty_ended(world, a, b, kind)
	world.record_event("diplomacy", "%s and %s %s %s" % [a.name, b.name, "sign" if active else "dissolve", tname],
		"By a divine will, %s and %s %s %s. Envoys seal the agreement in the sight of both courts." % [a.name, b.name, "conclude" if active else "renounce", tname.to_lower()], 2,
		{"civ_ids": [a.id, b.id], "location": "%s & %s" % [a.name, b.name],
		"causes": ["A divine hand guided the diplomacy of both courts."], "immediate": "%s is %s." % [tname, "now in force" if active else "no longer in force"], "icon": "handshake"})
	return {"ok": true, "message": "%s %s %s." % [tname, "signed between" if active else "dissolved between", "%s and %s" % [a.name, b.name]]}


static func set_subjection(world: WorldState, senior_id: int, junior_id: int, kind: String, active: bool) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var senior: CivilizationState = world.civ(senior_id)
	var junior: CivilizationState = world.civ(junior_id)
	if senior == null or junior == null or not senior.alive or not junior.alive or senior.id == junior.id:
		return {"ok": false, "message": "Choose two different living realms."}
	if kind != "vassal" and kind != "tributary":
		return {"ok": false, "message": "Choose vassal or tributary status."}
	if active:
		if junior.overlord_id >= 0:
			return {"ok": false, "message": "%s already has an overlord." % junior.name}
		if senior.overlord_id >= 0:
			return {"ok": false, "message": "%s is itself a subject." % senior.name}
		StatecraftSim._set_subject(world, senior, junior, kind, false)
		return {"ok": true, "message": "%s is now a %s of %s." % [junior.name, kind, senior.name]}
	if junior.overlord_id != senior.id:
		return {"ok": false, "message": "%s does not answer to %s." % [junior.name, senior.name]}
	var res: Dictionary = StatecraftSim.release_subject(world, senior, junior, "release", false)
	return {"ok": bool(res.get("ok", false)), "message": str(res.get("reason", ""))}


static func set_war(world: WorldState, attacker_id: int, defender_id: int, start: bool) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var a: CivilizationState = world.civ(attacker_id)
	var b: CivilizationState = world.civ(defender_id)
	if a == null or b == null or not a.alive or not b.alive or a.id == b.id:
		return {"ok": false, "message": "Choose two different living realms."}
	if start:
		if world.at_war(a.id, b.id):
			return {"ok": false, "message": "%s and %s are already at war." % [a.name, b.name]}
		var war: WarState = ConflictSim.declare_war(world, a.id, b.id, ["A divine command set %s against %s." % [a.name, b.name], "Old ambitions and fear found a pretext in the border dispute."], [], 0)
		if war == null:
			return {"ok": false, "message": "War could not be declared."}
		return {"ok": true, "message": "War begins between %s and %s." % [a.name, b.name]}
	var war2: WarState = world.war_between(a.id, b.id)
	if war2 == null:
		return {"ok": false, "message": "%s and %s are not at war." % [a.name, b.name]}
	ConflictSim.make_peace(world, war2, "A divine command stilled the armies of both realms.", true)
	return {"ok": true, "message": "Peace is made between %s and %s." % [a.name, b.name]}


static func influence_leader(world: WorldState, civ_id: int, mode: String = "replace", trait_id: String = "") -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living civilization."}
	var rng: RandomNumberGenerator = world.rng("politics")
	var old_name: String = civ.ruler.name if civ.ruler != null else "no one"
	if mode == "replace":
		var old: NotablePerson = civ.ruler
		if old != null:
			old.alive = true
			old.role = "magistrate"
			old.background = "Former " + civ.ruler_title()
			if not GovernmentSim.notable_present(civ, old):
				civ.notables.append(old)
		var n: NotablePerson = NotableFactory.ruler(world, civ, rng, false, null, "divine appointment")
		_populate_notable_persona(civ, n)
		if trait_id != "":
			n.traits.append(trait_id)
		civ.ruler = n
		n.history.append("Year %d — Raised to %s by divine will." % [world.year, civ.ruler_title()])
		Effects.refresh(civ)
		world.record_event("politics", "%s becomes %s of %s" % [n.name, civ.ruler_title(), civ.name],
			"In a single hour, %s is raised above every rival and takes the place of %s as %s of %s." % [n.name, old_name, civ.ruler_title(), civ.name], 3,
			{"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["A divine hand chose a new leader for the realm."], "immediate": "The new ruler's traits and skills begin shaping policy at once.", "icon": "crown"})
		return {"ok": true, "message": "%s now rules %s." % [n.name, civ.name]}
	if mode == "inspire":
		if civ.ruler != null:
			civ.ruler.skills["charm"] = clampf(civ.ruler.skill("charm") + 0.15, 0.0, 1.0)
			civ.ruler.skills["statecraft"] = clampf(civ.ruler.skill("statecraft") + 0.1, 0.0, 1.0)
			civ.ruler.add_history("Year %d — Felt a divine inspiration in statecraft and speech." % world.year)
		civ.legitimacy = clampf(civ.legitimacy + 0.08, 0.0, 1.0)
		civ.stability = clampf(civ.stability + 0.04, 0.0, 1.0)
		Effects.refresh(civ)
		world.record_event("politics", "A divine spark inspires %s" % civ.name,
			"The ruler of %s wakes with sudden clarity in speech and statecraft. Courtiers say the change is unmistakable." % civ.name, 2,
			{"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["A divine hand touched the mind of the ruler."], "immediate": "The ruler's charm and statecraft improve; legitimacy rises.", "icon": "crown"})
		return {"ok": true, "message": "%s's ruler is inspired." % civ.name}
	if mode == "charismatic":
		if civ.ruler != null:
			civ.ruler.skills["charm"] = 0.95
			if not civ.ruler.traits.has("charismatic"):
				civ.ruler.traits.append("charismatic")
			civ.ruler.background = "A leader of uncommon presence"
			civ.ruler.add_history("Year %d — A charismatic movement gathered around them." % world.year)
		civ.legitimacy = clampf(civ.legitimacy + 0.10, 0.0, 1.0)
		Effects.refresh(civ)
		world.record_event("politics", "A charismatic leader captures %s" % civ.name,
			"Crowds gather wherever %s speaks. A political movement forms around the ruler's person, changing the mood of the capital." % (civ.ruler.name if civ.ruler != null else "the ruler"), 2,
			{"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["A divine gift of presence turned a ruler into a charismatic figure."], "immediate": "Legitimacy and stability rise; the ruler becomes charismatic.", "icon": "crown"})
		return {"ok": true, "message": "%s's ruler becomes a charismatic leader." % civ.name}
	return {"ok": false, "message": "Unknown leadership action."}


static func raise_great_work(world: WorldState, civ_id: int, wid: String = "") -> Dictionary:
	# A God can raise any Great Work at once. The work completes through the
	# normal path (effects, prestige, event, monument), but the completion text
	# says plainly that divine will raised it, not years of labour.
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living civilization."}
	if wid == "":
		for candidate: String in GameData.great_works:
			if not bool(civ.great_works.get(candidate, false)):
				wid = candidate
				break
	if not GameData.great_works.has(wid):
		return {"ok": false, "message": "Unknown Great Work."}
	var wname: String = str(GameData.great_works[wid].get("name", wid))
	if bool(civ.great_works.get(wid, false)):
		return {"ok": false, "message": "The %s is already complete in %s." % [wname, civ.name]}
	var prev_work: String = civ.active_great_work
	var prev_progress: float = civ.great_work_progress
	var prev_start: int = civ.great_work_start_event
	if prev_work != wid:
		civ.active_great_work = wid
		civ.great_work_progress = 0.0
		civ.great_work_start_event = 0
	var res: Dictionary = ProgressSim._complete_work(world, civ, 0, true)
	if not bool(res.get("completed", false)):
		if prev_work != wid:
			civ.active_great_work = prev_work
			civ.great_work_progress = prev_progress
			civ.great_work_start_event = prev_start
		return {"ok": false, "message": "The Great Work could not be raised."}
	# Leave an existing project under construction untouched when a different
	# work is raised. Raising the active work itself completes it as normal.
	if prev_work != "" and prev_work != wid:
		civ.active_great_work = prev_work
		civ.great_work_progress = prev_progress
		civ.great_work_start_event = prev_start
	var cap: SettlementState = world.settlement(civ.capital_id)
	var loc: String = cap.name if cap != null else civ.name
	var msg: String = "%s raises the %s by divine will." % [civ.name, wname]
	if cap != null and cap.monuments.has(wid):
		msg += " Its monument now stands in %s." % loc
	else:
		msg += " No capital stands to hold its monument."
	return {"ok": true, "message": msg, "work_id": wid, "event_id": int(res.get("event_id", 0)), "settlement_id": cap.id if cap != null else -1}


static func trigger_event(world: WorldState, kind: String, civ_id: int = -1, sid: int = -1) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living civilization."}
	var rng: RandomNumberGenerator = world.rng("god")
	var capital: SettlementState = world.settlement(sid) if sid >= 0 else world.settlement(civ.capital_id)
	if capital == null:
		capital = world.settlement(civ.capital_id)
	var homes: Array[SettlementState] = world.civ_settlements(civ.id)
	match kind:
		"golden_age":
			civ.prestige += 15.0
			civ.treasury += 60.0
			civ.stability = clampf(civ.stability + 0.07, 0.0, 1.0)
			civ.legitimacy = clampf(civ.legitimacy + 0.05, 0.0, 1.0)
			for s: SettlementState in homes:
				s.satisfaction = clampf(s.satisfaction + 0.07, 0.0, 1.0)
				s.wealth += s.population * 0.4
			world.record_event("society", "A golden age dawns in %s" % civ.name,
				"Harvests are full, workshops hum and poets call this the great age of %s. The crown's prestige spreads across the known world." % civ.name, 3,
				{"civ_ids": [civ.id], "settlement_id": capital.id if capital != null else -1, "location": civ.name,
				"causes": ["A divine blessing crowned years of effort with extraordinary good fortune."], "immediate": "Satisfaction, legitimacy, prestige and treasury all rise.", "icon": "star"})
			if capital != null:
				capital.add_history("Year %d — A golden age begins." % world.year)
			return {"ok": true, "message": "A golden age begins in %s." % civ.name}
		"plague":
			for s2: SettlementState in homes:
				s2.epidemic_months = maxi(s2.epidemic_months, 7)
				s2.epidemic_severity = maxf(s2.epidemic_severity, 0.5)
				s2.satisfaction = clampf(s2.satisfaction - 0.10, 0.0, 1.0)
			civ.stability = clampf(civ.stability - 0.04, 0.0, 1.0)
			world.record_event("disaster", "A wasting fever breaks out in %s" % civ.name,
				"Physicians in %s report a swift fever spreading through crowded streets. Markets empty and the sick are carried to the temples." % civ.name, 3,
				{"civ_ids": [civ.id], "settlement_id": capital.id if capital != null else -1, "location": civ.name,
				"causes": ["Crowded ports and tired travellers carried the fever into the realm."], "immediate": "Epidemics begin across the realm; satisfaction and stability fall.", "icon": "plague"})
			return {"ok": true, "message": "A fever epidemic begins in %s." % civ.name}
		"migration_wave":
			for s3: SettlementState in homes:
				var arrivals: float = maxf(8.0, s3.population * 0.06)
				s3.population += arrivals
				s3.cohorts["adults"] = float(s3.cohorts.get("adults", s3.population * 0.6)) + arrivals * 0.7
				s3.cohorts["children"] = float(s3.cohorts.get("children", s3.population * 0.28)) + arrivals * 0.25
				s3.cohorts["elders"] = float(s3.cohorts.get("elders", s3.population * 0.1)) + arrivals * 0.05
				SocietySim.spawn_citizens(world, s3, 1)
			civ.legitimacy = clampf(civ.legitimacy - 0.015, 0.0, 1.0)
			world.record_event("migration", "A great migration reaches %s" % civ.name,
				"Caravans and boatloads of newcomers arrive in %s, driven from distant troubles. Their labour and hunger will reshape the realm." % civ.name, 2,
				{"civ_ids": [civ.id], "settlement_id": capital.id if capital != null else -1, "location": civ.name,
				"causes": ["Drought and war elsewhere pushed families onto the roads, and %s offered land and safety." % civ.name],
				"immediate": "Settlements gain new people; housing and food supplies feel the strain.", "icon": "migration"})
			return {"ok": true, "message": "Migrants arrive across %s." % civ.name}
		"revival":
			var rel: Dictionary = ReligionSim.religion_by_id(world, ReligionSim.majority_id(civ))
			if not rel.is_empty():
				rel["influence"] = clampf(float(rel.get("influence", 20.0)) + 12.0, 0.0, 100.0)
				rel["zeal"] = clampf(float(rel.get("zeal", 0.5)) + 0.15, 0.0, 1.0)
			civ.clergy_power = clampf(civ.clergy_power + 0.12, 0.0, 0.95)
			civ.legitimacy = clampf(civ.legitimacy + 0.04, 0.0, 1.0)
			for s4: SettlementState in homes:
				s4.satisfaction = clampf(s4.satisfaction + 0.02, 0.0, 1.0)
			world.record_event("religion", "A spiritual revival sweeps %s" % civ.name,
				"Open-air preaching, processions and renewed charity draw crowds across %s. The temples fill again and clergy gain a new public voice." % civ.name, 2,
				{"civ_ids": [civ.id], "settlement_id": capital.id if capital != null else -1, "location": civ.name,
				"causes": ["A wave of devotional fervour followed years of uncertainty and a call for renewal."], "immediate": "The majority faith and clergy grow stronger; legitimacy firms.", "icon": "faith"})
			return {"ok": true, "message": "A spiritual revival sweeps %s." % civ.name}
		"rebellion":
			civ.stability = clampf(civ.stability - 0.16, 0.0, 1.0)
			civ.unrest = clampf(civ.unrest + 0.22, 0.0, 1.0)
			civ.legitimacy = clampf(civ.legitimacy - 0.10, 0.0, 1.0)
			civ.crisis_months = maxi(civ.crisis_months, 10)
			world.record_event("politics", "Rebellion flares in %s" % civ.name,
				"Tax collectors are driven from the streets and a crowd storms the governor's hall in %s. The government's authority hangs in the balance." % civ.name, 3,
				{"civ_ids": [civ.id], "settlement_id": capital.id if capital != null else -1, "location": civ.name,
				"causes": ["Satisfaction has fallen to %d%% while taxes stand at %d%%." % [int(round(civ.avg_satisfaction * 100.0)), int(round(civ.tax_rate * 100.0))],
					"Organisers demand a change of government or independence."], "immediate": "Stability collapses, unrest surges and the crisis clock runs.", "icon": "flag"})
			return {"ok": true, "message": "Rebellion flares in %s." % civ.name}
		"discovery":
			var focus: String = civ.research_focus
			if focus == "":
				var avail: Array[String] = TechnologySim.available_techs(civ)
				focus = avail[0] if not avail.is_empty() else ""
			if focus != "":
				civ.research[focus] = float(civ.research.get(focus, 0.0)) + 35.0
				civ.prestige += 2.0
				world.record_event("tech", "Scholars in %s make a sudden leap" % civ.name,
					"A midnight experiment and a lucky argument advance %s's work on %s by 35 research points." % [civ.name, GameData.tech_name(focus)], 2,
					{"civ_ids": [civ.id], "settlement_id": capital.id if capital != null else -1, "location": civ.name,
					"causes": ["A divine spark of inspiration lit a scholar's imagination."], "immediate": "Research on %s advances sharply." % GameData.tech_name(focus), "icon": "book"})
				return {"ok": true, "message": "Research on %s leaps forward." % GameData.tech_name(focus)}
			return {"ok": false, "message": "%s has already mastered every science." % civ.name}
		_:
			return {"ok": false, "message": "Unknown event."}


# ----------------------------- ARMIES AND CIVIL WARS -----------------------

static func _living_army(world: WorldState, army_id: int) -> ArmyState:
	var a: ArmyState = world.army(army_id)
	if a == null or not a.active:
		return null
	return a


static func spawn_army(world: WorldState, args: Dictionary = {}) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(int(args.get("civ_id", -1)))
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living realm first."}
	var rid: int = int(args.get("region_id", -1))
	var region: RegionState = world.region(rid)
	if region == null or not region.land:
		var cap: SettlementState = world.settlement(civ.capital_id)
		region = world.region(cap.region_id) if cap != null else null
	if region == null or not region.land:
		return {"ok": false, "message": "No land district is available to muster the army."}
	var strength: float = clampf(float(args.get("strength", 120.0)), 5.0, 5000.0)
	var army: ArmyState = ArmySim.spawn_army(world, civ, region, strength, true)
	if army == null:
		return {"ok": false, "message": "The army could not be raised."}
	var wanted_name: String = str(args.get("name", "")).strip_edges()
	if wanted_name != "":
		army.name = wanted_name
	army.home_region_id = army.region_id
	# A magically mustered army waits at its muster district under a standing
	# hold order until God Mode gives it a new destination. This also protects
	# it from automatic surplus disbanding on the next month.
	army.manual_order = true
	army.target_region_id = army.region_id
	army.target_settlement_id = -1
	army.status = "idle"
	var cmd: NotablePerson = ArmySim.commander_of(world, army)
	var s: SettlementState = world.settlement(region.settlement_id)
	var eid: int = world.record_event("war", "%s raises the %s" % [civ.name, army.display_name()],
		"A new army of %d soldiers musters at %s under %s. %s" % [int(round(army.strength)), s.name if s != null else "the frontier", cmd.name if cmd != null else "a captain", "Their upkeep now falls on the treasury."],
		2, {"civ_ids": [civ.id], "region_id": region.id, "settlement_id": region.settlement_id,
			"location": s.name if s != null else region.biome_display(),
			"causes": ["A divine command called the realm's levies to the standards."],
			"immediate": "The new army can be marched, strengthened, commanded or disbanded from God Mode.",
			"icon": "flag"})
	return {"ok": true, "army_id": army.id, "event_id": eid,
		"message": "%s musters at %s with %d soldiers." % [army.display_name(), s.name if s != null else "the frontier", int(round(army.strength))]}


static func command_army(world: WorldState, army_id: int, target_region_id: int, stance: String = "march", target_settlement_id: int = -1) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var army: ArmyState = _living_army(world, army_id)
	if army == null:
		return {"ok": false, "message": "Select a living army first."}
	if army.battle_id >= 0:
		return {"ok": false, "message": "%s is in the middle of a battle." % army.display_name()}
	var tr: RegionState = null
	if target_settlement_id >= 0:
		var ts: SettlementState = world.settlement(target_settlement_id)
		if ts != null:
			tr = world.region(ts.region_id)
	if tr == null:
		tr = world.region(target_region_id)
	if tr == null or not tr.land:
		return {"ok": false, "message": "Choose a land district as the destination."}
	if stance == "hold":
		army.manual_order = true
		army.target_region_id = army.region_id
		army.target_settlement_id = -1
		army.path.clear()
		army.path_index = 0
		army.move_progress = 0.0
		if army.besieging_settlement_id >= 0:
			ArmySim._lift_siege(world, army, false)
		if army.status != "fighting" and army.status != "retreating":
			army.status = "idle"
		return {"ok": true, "message": "%s holds position in %s." % [army.display_name(), _region_place(world, army.region_id)]}
	if tr.id == army.region_id:
		army.manual_order = true
		army.target_region_id = tr.id
		army.target_settlement_id = target_settlement_id if target_settlement_id >= 0 else (tr.settlement_id if stance == "siege" else -1)
		army.path.clear()
		army.path_index = 0
		army.move_progress = 0.0
		if army.besieging_settlement_id >= 0:
			ArmySim._lift_siege(world, army, false)
		army.status = "idle"
		return {"ok": true, "message": "%s is ordered to %s at %s." % [army.display_name(), "besiege" if stance == "siege" else "hold", _region_place(world, tr.id)]}
	if not ArmySim.set_army_target(world, army, tr.id, true):
		return {"ok": false, "message": "No land route reaches %s." % _region_place(world, tr.id)}
	if target_settlement_id >= 0:
		army.target_settlement_id = target_settlement_id
	army.status = "march"
	var verb: String = "march on" if stance != "siege" else "besiege"
	var place: String = _region_place(world, tr.id)
	var eid: int = world.record_event("war", "%s ordered to %s %s" % [army.display_name(), verb, place],
		"A divine command sends the %s along a %d-district route toward %s." % [army.display_name(), maxi(0, army.path.size() - 1), place], 1,
		{"civ_ids": [army.civ_id], "region_id": tr.id, "settlement_id": tr.settlement_id,
			"location": place, "causes": ["A divine order directs the army's march."],
			"immediate": "The army will march one district at a time and fight or besiege what it meets.",
			"icon": "sword"})
	return {"ok": true, "message": "%s marches on %s." % [army.display_name(), place], "event_id": eid}


static func move_army(world: WorldState, army_id: int, region_id: int) -> Dictionary:
	return command_army(world, army_id, region_id, "march", -1)


static func strengthen_army(world: WorldState, army_id: int, amount: float = 60.0) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var army: ArmyState = _living_army(world, army_id)
	if army == null:
		return {"ok": false, "message": "Select a living army first."}
	var civ: CivilizationState = world.civ(army.civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "That army's realm no longer exists."}
	var add: float = clampf(amount, 1.0, 2000.0)
	var before: float = army.strength
	var recruited: int = ArmySim.recruit(world, civ, army, add, add)
	var missing: float = maxf(0.0, add - float(recruited))
	if missing > 0.0:
		army.strength += missing
	army.strength = minf(army.strength, 6000.0)
	army.morale = clampf(army.morale + 0.06, 0.1, 0.98)
	army.supply = clampf(army.supply + 0.08, 0.0, 1.0)
	var gained: int = int(round(army.strength - before))
	var eid: int = world.record_event("war", "%s strengthened" % army.display_name(),
		"%d new soldiers join the %s, raising its strength to %d." % [gained, army.display_name(), int(round(army.strength))], 2,
		{"civ_ids": [civ.id], "region_id": army.region_id,
			"settlement_id": _army_region_settlement(world, army),
			"location": _region_place(world, army.region_id),
			"causes": ["A divine command poured reinforcements into the army's ranks."],
			"immediate": "Morale and supply improve along with the army's numbers.", "icon": "shield"})
	return {"ok": true, "army_id": army.id, "event_id": eid,
		"message": "%s grows to %d soldiers." % [army.display_name(), int(round(army.strength))]}


static func disband_army(world: WorldState, army_id: int) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var army: ArmyState = _living_army(world, army_id)
	if army == null:
		return {"ok": false, "message": "Select a living army first."}
	var civ: CivilizationState = world.civ(army.civ_id)
	var nm: String = army.display_name()
	var returned: int = int(round(army.strength))
	var rid: int = army.region_id
	ArmySim.disband_army_internal(world, army, true)
	var eid: int = world.record_event("war", "%s disbands" % nm,
		"%d soldiers of the %s lay down their arms and return to their homes." % [returned, nm], 2,
		{"civ_ids": [civ.id] if civ != null else [], "region_id": rid,
			"settlement_id": _army_region_settlement(world, army),
			"location": _region_place(world, rid),
			"causes": ["A divine command released the soldiers from service."],
			"immediate": "The soldiers return to the fields and workshops; upkeep falls.",
			"icon": "flag"})
	return {"ok": true, "army_id": army_id, "event_id": eid, "message": "%s disbands; %d soldiers return home." % [nm, returned]}


static func _army_region_settlement(world: WorldState, army: ArmyState) -> int:
	var r: RegionState = world.region(army.region_id)
	return r.settlement_id if r != null else -1


static func _region_place(world: WorldState, rid: int) -> String:
	var r: RegionState = world.region(rid)
	if r == null:
		return "unknown lands"
	if r.settlement_id >= 0:
		var s: SettlementState = world.settlement(r.settlement_id)
		if s != null:
			return s.name
	return "%s District %d,%d" % [r.biome_display(), r.x + 1, r.y + 1]


static func trigger_civil_war(world: WorldState, civ_id: int, args: Dictionary = {}) -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var civ: CivilizationState = world.civ(civ_id)
	if civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living realm first."}
	var opts: Dictionary = args.duplicate(true)
	opts["trigger"] = "god"
	var cause_opt: String = str(opts.get("cause", "auto"))
	if cause_opt == "auto" or not CivilWarSim.CAUSE_LABELS.has(cause_opt):
		opts.erase("cause")
	if int(opts.get("region_id", -1)) >= 0:
		var r: RegionState = world.region(int(opts["region_id"]))
		if r != null and r.owner == civ.id and r.settlement_id >= 0:
			opts["settlement_id"] = r.settlement_id
		else:
			opts.erase("region_id")
	var res: Dictionary = CivilWarSim.start_revolt(world, civ, opts)
	if not bool(res.get("ok", false)):
		return res
	return res


static func resolve_civil_war(world: WorldState, revolt_id: int, outcome: String = "negotiated") -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var revolt: RevoltState = world.revolt(revolt_id)
	if revolt == null:
		return {"ok": false, "message": "That revolt could not be found."}
	if revolt.status != "active":
		return {"ok": false, "message": "That civil war has already ended (%s)." % revolt.outcome_label()}
	var war: WarState = world.war(revolt.war_id)
	if war == null:
		return {"ok": false, "message": "The revolt has no active war record."}
	var eid: int = CivilWarSim.resolve_civil_war(world, war, "A divine judgement ended the civil war.", outcome)
	if eid <= 0:
		return {"ok": false, "message": "The civil war could not be resolved."}
	return {"ok": true, "revolt_id": revolt.id, "rebel_civ_id": revolt.rebel_civ, "event_id": eid, "outcome": revolt.outcome,
		"message": "Civil war resolved: %s." % revolt.outcome_label()}


static func join_civil_war(world: WorldState, revolt_id: int, civ_id: int, side: String = "rebels") -> Dictionary:
	var guard: Dictionary = _require_god(world)
	if not bool(guard["ok"]):
		return guard
	var revolt: RevoltState = world.revolt(revolt_id)
	if revolt == null or revolt.status != "active":
		return {"ok": false, "message": "Choose an active civil war first."}
	var joiner: CivilizationState = world.civ(civ_id)
	if joiner == null or not joiner.alive:
		return {"ok": false, "message": "Select a living realm to intervene."}
	if CivilWarSim.is_active_rebel(world, joiner) or joiner.id == revolt.parent_civ or joiner.id == revolt.rebel_civ:
		return {"ok": false, "message": "Choose an outside realm to join the civil war."}
	var target_id: int = revolt.parent_civ if side == "rebels" else revolt.rebel_civ
	var target: CivilizationState = world.civ(target_id)
	if target == null or not target.alive:
		return {"ok": false, "message": "That side no longer exists."}
	if world.at_war(joiner.id, target.id):
		return {"ok": false, "message": "%s is already at war with %s." % [joiner.name, target.name]}
	# Divine intervention can break a truce or pact that would block entry.
	joiner.truces.erase(str(target.id))
	target.truces.erase(str(joiner.id))
	if joiner.treaty_with(target.id, "non_aggression"):
		joiner.treaties[str(target.id)]["non_aggression"] = false
		target.treaties[str(joiner.id)]["non_aggression"] = false
	if joiner.treaty_with(target.id, "alliance"):
		joiner.treaties[str(target.id)]["alliance"] = false
		target.treaties[str(joiner.id)]["alliance"] = false
	var side_name: String = "the rebels" if side == "rebels" else "the lawful government"
	var war: WarState = ConflictSim.declare_war(world, joiner.id, target.id,
		["%s intervenes in the civil war on the side of %s." % [joiner.name, side_name],
		 "A divine command drew the realm into the internal conflict of %s." % (world.civ(revolt.parent_civ).name if world.civ(revolt.parent_civ) != null else "its neighbour")],
		[revolt.start_event_id], 1)
	if war == null:
		return {"ok": false, "message": "War could not be declared against %s." % target.name}
	var eid: int = world.record_event("war", "%s enters the civil war" % joiner.name,
		"%s declares war on %s and joins the civil war in %s on the side of %s." % [joiner.name, target.name, GameData.government_name(world.civ(revolt.parent_civ).government) if world.civ(revolt.parent_civ) != null else "the realm", side_name],
		3, {"civ_ids": [joiner.id, target.id, revolt.parent_civ, revolt.rebel_civ],
			"location": joiner.name, "causes": ["A divine command brought an outside power into the civil war."],
			"cause_ids": [revolt.start_event_id], "immediate": "The conflict widens beyond the original borders.",
			"icon": "sword"})
	return {"ok": true, "war_id": war.id, "event_id": eid,
		"message": "%s joins the civil war on the side of %s against %s." % [joiner.name, side_name, target.name]}
