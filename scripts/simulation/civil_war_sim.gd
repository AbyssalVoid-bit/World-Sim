class_name CivilWarSim
extends RefCounted
## Internal conflicts driven by society, religion, culture, class, aspiration
## and stability. A disloyal region or faction raises a real breakaway realm
## with its own territory, capital, ruler, army and war. Outcomes change
## territory, government, rulers, laws and autonomy.

const CAUSE_LABELS: Dictionary = {
	"autonomy": "Frontier districts demand self-government",
	"class": "Disaffected classes rise against the old order",
	"religious": "A religious minority takes up arms for its faith",
	"pretender": "A rival claimant challenges the throne"
}
const CAUSE_SUFFIX: Dictionary = {
	"autonomy": "Free State", "class": "Commune", "religious": "Covenant", "pretender": "Principality"
}
const REVOLT_THRESHOLD: float = 0.72
const REVOLT_COOLDOWN_YEARS: int = 36


static func _faith_minority_share(world: WorldState, civ: CivilizationState, s: SettlementState) -> float:
	if s == null or world == null or civ == null:
		return 0.0
	if s.faith_mix.is_empty():
		return 0.0
	var own: float = float(s.faith_mix.get(str(civ.religion_id), 0.0))
	if own <= 0.0 and s.faith_mix.has("local"):
		own = float(s.faith_mix.get("local", 0.0))
	return clampf(1.0 - own, 0.0, 1.0)


static func _culture_minority_share(civ: CivilizationState, s: SettlementState) -> float:
	if s == null or civ == null or s.culture_mix.is_empty():
		return 0.0
	var own: float = 0.0
	for k: Variant in s.culture_mix:
		if str(k) == civ.culture_id or str(k) == civ.culture_name:
			own += float(s.culture_mix[k])
	return clampf(1.0 - own, 0.0, 1.0)


static func _lowest_class(civ: CivilizationState) -> Dictionary:
	var worst_cls: String = ""
	var worst_sat: float = 1.0
	for cid: Variant in civ.class_satisfaction:
		var sat: float = float(civ.class_satisfaction[cid])
		if sat < worst_sat:
			worst_sat = sat
			worst_cls = str(cid)
	var power: float = 0.0
	var loyalty: float = 0.5
	if worst_cls != "" and civ.factions.has(worst_cls):
		power = float(civ.factions[worst_cls].get("power", 0.0))
		loyalty = float(civ.factions[worst_cls].get("loyalty", 0.5))
	return {"class": worst_cls, "satisfaction": worst_sat, "power": power, "loyalty": loyalty}


static func _seed_discontent(world: WorldState, civ: CivilizationState, s: SettlementState, cap_row: PackedInt32Array = PackedInt32Array()) -> float:
	var score: float = 0.0
	score += s.unrest * 0.5 + (1.0 - s.satisfaction) * 0.35
	score += _faith_minority_share(world, civ, s) * 0.3
	score += _culture_minority_share(civ, s) * 0.2
	var d: int = -1
	if cap_row.size() > 0:
		if s.region_id >= 0 and s.region_id < cap_row.size():
			d = cap_row[s.region_id]
			if d < 0 or d > 40:
				d = -1
	else:
		var cap: SettlementState = world.settlement(civ.capital_id)
		if cap != null:
			d = world.land_distance(s.region_id, cap.region_id, 40)
	if d > 0:
		score += minf(0.2, float(d) * 0.015)
	return score


static func _pick_seed(world: WorldState, civ: CivilizationState, preferred_sid: int = -1, preferred_rid: int = -1, cap_row: PackedInt32Array = PackedInt32Array(), known: Array = []) -> SettlementState:
	var settlements: Array[SettlementState] = []
	if not known.is_empty():
		for s: SettlementState in known:
			settlements.append(s)
	else:
		for s: SettlementState in world.settlements:
			if s.civ_id == civ.id and s.population > 0.0:
				settlements.append(s)
	if settlements.is_empty():
		return null
	if preferred_sid >= 0:
		for s: SettlementState in settlements:
			if s.id == preferred_sid:
				return s
	if preferred_rid >= 0:
		for s: SettlementState in settlements:
			if s.region_id == preferred_rid:
				return s
	var pool: Array[SettlementState] = []
	if settlements.size() > 1:
		for s: SettlementState in settlements:
			if s.id != civ.capital_id:
				pool.append(s)
	if pool.is_empty():
		pool = settlements
	var row: PackedInt32Array = cap_row
	if row.is_empty():
		var cap: SettlementState = world.settlement(civ.capital_id)
		if cap != null:
			row = world.land_distances_fast(cap.region_id, 40)
	var best: SettlementState = pool[0]
	var best_score: float = -999.0
	for s: SettlementState in pool:
		var sc: float = _seed_discontent(world, civ, s, row)
		if sc > best_score:
			best_score = sc
			best = s
	return best


static func _analyze(world: WorldState, civ: CivilizationState, seed: SettlementState, cap_row: PackedInt32Array = PackedInt32Array()) -> Dictionary:
	var reasons: Array[String] = []
	var lowest: Dictionary = _lowest_class(civ)
	var cls_pen: float = maxf(0.0, 0.46 - float(lowest["satisfaction"])) * 1.5 + float(lowest["power"]) * (1.0 - float(lowest["loyalty"])) * 0.4
	if float(lowest["satisfaction"]) < 0.46:
		var cname: String = str(GameData.class_names.get(str(lowest["class"]), str(lowest["class"]).capitalize()))
		reasons.append("%s satisfaction has fallen to %d%% (faction loyalty %d%%)." % [cname, int(round(float(lowest["satisfaction"]) * 100.0)), int(round(float(lowest["loyalty"]) * 100.0))])
	var alien: float = 0.0
	if seed != null:
		alien = _faith_minority_share(world, civ, seed)
	var toleration_gap: float = maxf(0.0, alien - (0.14 + civ.religious_tolerance * 0.36))
	var rel_pen: float = toleration_gap * 1.4 + maxf(0.0, civ.religious_tension - 0.16) * 0.6
	if rel_pen > 0.04:
		reasons.append("Faith tension is %d%% and %s holds a %d%% minority under %d%% toleration." % [int(round(civ.religious_tension * 100.0)), seed.name if seed != null else "the province", int(round(alien * 100.0)), int(round(civ.religious_tolerance * 100.0))])
	var auto_pen: float = 0.0
	if seed != null:
		var dist: int = 0
		if cap_row.size() > 0:
			if seed.region_id >= 0 and seed.region_id < cap_row.size():
				dist = cap_row[seed.region_id]
				if dist < 0 or dist > 40:
					dist = -1
		else:
			var cap: SettlementState = world.settlement(civ.capital_id)
			if cap != null:
				dist = world.land_distance(seed.region_id, cap.region_id, 40)
		auto_pen = seed.unrest * 0.3 + _culture_minority_share(civ, seed) * 0.35 + maxf(0.0, float(dist) - 2) * 0.02
		if ["centralized_empire", "monarchy", "feudal_monarchy", "dictatorship"].has(civ.government):
			auto_pen += 0.06
		if float(civ.autonomy_level) > 0.0:
			auto_pen -= minf(0.15, float(civ.autonomy_level) * 0.35)
		if dist > 2:
			reasons.append("%s lies %d districts from the capital and its people feel poorly governed." % [seed.name, dist])
		if seed.unrest > 0.25:
			reasons.append("Local unrest in %s is %d%%." % [seed.name, int(round(seed.unrest * 100.0))])
	var pretender_pen: float = maxf(0.0, 0.5 - civ.legitimacy) * 0.9 + maxf(0.0, 0.5 - civ.stability) * 0.35
	for n: NotablePerson in civ.notables:
		if n.alive and n.role == "general" and n.traits.has("ambitious") and float(n.personality.get("ambition", 0.5)) > 0.62:
			pretender_pen += 0.16
			break
	if civ.legitimacy < 0.5:
		reasons.append("The government's legitimacy has fallen to %d%%." % int(round(civ.legitimacy * 100.0)))
	# Blocked personal aspirations: people whose aims for office, land, military
	# honour, learning or wealth stall under hardship and exclusion add pressure.
	var asp_pen: float = 0.0
	if seed != null:
		var tracked: int = 0
		var blocked: int = 0
		for cv: Variant in seed.citizens:
			if typeof(cv) != TYPE_DICTIONARY:
				continue
			var cd: Dictionary = cv
			if not bool(cd.get("alive", true)):
				continue
			tracked += 1
			var asp: String = str(cd.get("aspiration", "community"))
			var prog: float = float(cd.get("goal_progress", 0.5))
			if prog < 0.18 and ["influence", "land", "military", "leader", "scholar"].has(asp):
				blocked += 1
		if tracked > 0:
			var blocked_share: float = float(blocked) / float(tracked)
			asp_pen = blocked_share * 0.08
			if asp_pen >= 0.02:
				reasons.append("In %s, %d%% of citizens see their ambitions for land, office, learning or advancement blocked." % [seed.name, int(round(blocked_share * 100.0))])
	var cause: String = "autonomy"
	var best: float = auto_pen
	if cls_pen > best:
		best = cls_pen
		cause = "class"
	if rel_pen > best:
		best = rel_pen
		cause = "religious"
	if pretender_pen > best:
		best = pretender_pen
		cause = "pretender"
	if asp_pen > best:
		best = asp_pen
		cause = "class"
	# Base unrest is offset slightly so the added aspiration pressure keeps the
	# long-run revolt pace close to the tuned 0.72 threshold.
	var base_risk: float = 0.02
	base_risk += (seed.unrest if seed != null else 0.0) * 0.22
	base_risk += (1.0 - (seed.satisfaction if seed != null else 0.5)) * 0.2
	base_risk += cls_pen * 0.75
	base_risk += rel_pen * 0.75
	base_risk += auto_pen * 0.55
	base_risk += pretender_pen * 0.55
	base_risk += asp_pen * 0.5
	base_risk += maxf(0.0, 0.52 - civ.stability) * 0.55
	base_risk += maxf(0.0, civ.war_exhaustion - 0.2) * 0.4
	base_risk += civ.unrest * 0.12
	if civ.stability > 0.68 and civ.legitimacy > 0.64 and civ.avg_satisfaction > 0.55:
		base_risk -= 0.08
	return {
		"risk": clampf(base_risk, 0.0, 1.0), "cause": cause,
		"cause_label": str(CAUSE_LABELS.get(cause, cause.capitalize())),
		"reasons": reasons, "seed": seed, "lowest_class": lowest,
		"alien_share": alien, "auto_pen": auto_pen, "cls_pen": cls_pen,
		"rel_pen": rel_pen, "pretender_pen": pretender_pen, "asp_pen": asp_pen
	}


static func revolt_risk_breakdown(world: WorldState, civ: CivilizationState, known: Array = []) -> Dictionary:
	if civ == null or not civ.alive or civ.is_rebel:
		return {"risk": 0.0, "cause": "", "cause_label": "", "reasons": [], "seed": null}
	var cap: SettlementState = world.settlement(civ.capital_id)
	var cap_row: PackedInt32Array = world.land_distances_fast(cap.region_id, 40) if cap != null else PackedInt32Array()
	var seed: SettlementState = _pick_seed(world, civ, -1, -1, cap_row, known)
	return _analyze(world, civ, seed, cap_row)


static func revolt_risk(world: WorldState, civ: CivilizationState) -> float:
	return float(revolt_risk_breakdown(world, civ).get("risk", 0.0))


static func is_active_rebel(world: WorldState, civ: CivilizationState) -> bool:
	# A breakaway realm that won its war keeps is_rebel as a protected
	# successor marker for simulation stability, but it is no longer an active
	# rebel faction: UI labels and God Mode treat it as a sovereign realm.
	if world == null or civ == null or not civ.is_rebel:
		return false
	var rv: RevoltState = world.revolt(civ.last_revolt_id)
	return rv != null and rv.status == "active"


static func active_revolt_for(world: WorldState, parent_id: int) -> RevoltState:
	for rv: RevoltState in world.revolts:
		if rv.status == "active" and rv.parent_civ == parent_id:
			return rv
	return null


static func annual_step(world: WorldState) -> void:
	var active_total: int = 0
	for rv: RevoltState in world.revolts:
		if rv.status == "active":
			active_total += 1
	if active_total >= 2:
		return
	var by_civ: Dictionary = {}
	for s: SettlementState in world.settlements:
		if s.population > 0.0:
			var bucket: Variant = by_civ.get(s.civ_id)
			if bucket == null:
				bucket = []
				by_civ[s.civ_id] = bucket
			(bucket as Array).append(s)
	for civ: CivilizationState in world.civs:
		if not civ.alive or civ.is_rebel:
			continue
		if active_total >= 2:
			break
		if world.year - civ.rebellion_cooldown_year < REVOLT_COOLDOWN_YEARS:
			continue
		if active_revolt_for(world, civ.id) != null:
			continue
		var info: Dictionary = revolt_risk_breakdown(world, civ, by_civ.get(civ.id, []))
		if float(info["risk"]) < REVOLT_THRESHOLD:
			continue
		var seed: SettlementState = info["seed"]
		if seed == null:
			continue
		# One-settlement realms normally stay whole; only a severe crisis (risk
		# 0.88+) with a frontier district can break away naturally, so tiny
		# successor states do not endlessly fracture. start_revolt still checks
		# that a free district exists and fails cleanly otherwise.
		var count: int = 0
		for s: SettlementState in world.settlements:
			if s.civ_id == civ.id and s.population > 0.0:
				count += 1
		if count < 2 and (world.region_count(civ.id) < 2 or float(info["risk"]) < 0.88):
			continue
		var cause_arr: Array[String] = []
		for rsn: Variant in info.get("reasons", []):
			cause_arr.append(str(rsn))
		if cause_arr.is_empty():
			cause_arr.append(str(info["cause_label"]))
		var res: Dictionary = start_revolt(world, civ, {
			"cause": str(info["cause"]), "cause_label": str(info["cause_label"]),
			"causes": cause_arr, "trigger": "society", "risk": float(info["risk"]),
			"settlement_id": seed.id
		})
		if bool(res.get("ok", false)):
			active_total += 1


static func _fresh_rebel_color(world: WorldState, new_id: int) -> String:
	var used: Dictionary = {}
	for c: CivilizationState in world.civs:
		used[c.color_hex] = true
	var palette: Array[String] = WorldGen.CIV_PALETTE
	if palette.is_empty():
		return "#d94f45"
	for i: int in range(palette.size()):
		var cand: String = palette[(new_id + i) % palette.size()]
		if not used.has(cand):
			return cand
	return "#d94f45"


static func _rebel_government(parent: CivilizationState, cause: String) -> String:
	var gov: String = "republic"
	match cause:
		"class":
			gov = "democratic_republic" if GameData.governments.has("democratic_republic") and parent.government != "democratic_republic" else "republic"
		"religious":
			gov = "theocracy" if parent.government != "theocracy" else "republic"
		"pretender":
			gov = "monarchy" if parent.government != "monarchy" else "feudal_monarchy"
		_:
			gov = "republic" if parent.government != "republic" else "federation"
	if not GameData.governments.has(gov):
		gov = parent.government
	return gov


static func _unique_rebel_name(world: WorldState, seed: SettlementState, cause: String, wanted: String = "") -> String:
	var base: String = wanted.strip_edges()
	if base == "":
		base = "%s %s" % [seed.name, str(CAUSE_SUFFIX.get(cause, "Free State"))]
	var name: String = base
	var n: int = 2
	while true:
		var used: bool = false
		for c: CivilizationState in world.civs:
			if c.name == name:
				used = true
				break
		if not used:
			break
		name = "%s %s" % [base, ["II", "III", "IV", "V", "VI"][mini(n - 2, 4)]]
		n += 1
	return name


static func _copy_rebel_base(parent: CivilizationState, rebel: CivilizationState, world: WorldState) -> void:
	rebel.culture_id = parent.culture_id
	rebel.culture_name = parent.culture_name
	rebel.culture_traditions = parent.culture_traditions.duplicate()
	rebel.culture_architecture = parent.culture_architecture
	rebel.language_family = parent.language_family
	rebel.culture_identity = parent.culture_identity.duplicate(true)
	rebel.culture_influence = parent.culture_influence * 0.75
	rebel.religion_id = parent.religion_id
	rebel.denomination_id = parent.denomination_id
	rebel.religion_mix = parent.religion_mix.duplicate(true)
	rebel.state_religion_id = parent.state_religion_id
	rebel.secularism = parent.secularism
	rebel.clergy_power = parent.clergy_power
	rebel.religious_tension = parent.religious_tension
	rebel.religious_tolerance = parent.religious_tolerance
	rebel.society_type = parent.society_type
	rebel.social_mobility = parent.social_mobility
	rebel.class_wealth = parent.class_wealth.duplicate(true)
	rebel.classes = parent.classes.duplicate(true)
	rebel.class_satisfaction = parent.class_satisfaction.duplicate(true)
	rebel.personality = parent.personality.duplicate(true)
	rebel.techs = parent.techs.duplicate(true)
	for tid: String in parent.techs:
		if bool(parent.techs[tid]):
			rebel.mastery_event_id = parent.mastery_event_id
			break
	rebel.laws = {}
	for lid: String in parent.laws:
		if bool(parent.laws[lid]) and lid != "tariff_walls":
			rebel.laws[lid] = true
	rebel.color_hex = _fresh_rebel_color(world, rebel.id)
	rebel.tax_rate = clampf(parent.tax_rate - 0.02, 0.08, 0.3)
	rebel.stability = 0.52
	rebel.legitimacy = 0.62
	rebel.prestige = 3.0
	rebel.avg_satisfaction = maxf(0.4, parent.avg_satisfaction)
	rebel.war_cooldown = 0
	rebel.is_rebel = true
	rebel.parent_civ_id = parent.id
	rebel.founded_year = world.year


static func _pick_rebel_district(world: WorldState, parent: CivilizationState) -> RegionState:
	var cap: SettlementState = world.settlement(parent.capital_id)
	var cap_rid: int = cap.region_id if cap != null else -1
	var cap_row: PackedInt32Array = world.land_distances_fast(cap_rid, 40) if cap != null else PackedInt32Array()
	var best: RegionState = null
	var best_sc: float = -999.0
	for r: RegionState in world.regions:
		if not r.land or r.owner != parent.id or r.id == cap_rid:
			continue
		if r.settlement_id >= 0:
			continue
		var sc: float = 0.0
		if cap != null:
			var d: int = -1
			if r.id >= 0 and r.id < cap_row.size():
				d = cap_row[r.id]
				if d < 0 or d > 40:
					d = -1
			sc += float(d) * 0.04
		var has_neighbor_owner: bool = false
		for nb: int in world.land_neighbors(r.id):
			var nr: RegionState = world.region(nb)
			if nr != null and nr.owner == parent.id:
				has_neighbor_owner = true
				break
		if has_neighbor_owner:
			sc += 0.2
		sc += float(absi(hash("%d:%d" % [world.seed_value, r.id])) % 100) * 0.0008
		if sc > best_sc:
			best_sc = sc
			best = r
	return best


static func _take_migrants(s: SettlementState, amount: float) -> float:
	if s == null or s.population <= 20.0 or amount <= 0.0:
		return 0.0
	var take: float = minf(amount, maxf(0.0, s.population * 0.42))
	var share: float = take / maxf(s.population, 1.0)
	for cohort: String in ["children", "adults", "elders"]:
		s.cohorts[cohort] = maxf(0.0, float(s.cohorts.get(cohort, 0.0)) * (1.0 - share))
	s.population = maxf(0.0, s.population - take)
	return take


static func _found_rebel_settlement(world: WorldState, rebel: CivilizationState, parent: CivilizationState, region: RegionState) -> SettlementState:
	if world == null or rebel == null or parent == null or region == null:
		return null
	var rng: RandomNumberGenerator = world.rng("revolt")
	var s: SettlementState = SettlementState.new()
	s.id = world.next_settlement_id
	world.next_settlement_id += 1
	var used_s: Dictionary = {}
	for old_s: SettlementState in world.settlements:
		used_s[old_s.name] = true
	s.name = NameGen.settlement_name(rebel.culture_id, rng, used_s)
	s.region_id = region.id
	s.civ_id = rebel.id
	s.founded_year = world.year
	# Migrants leave the disaffected capital for the rebel district.
	var source: SettlementState = null
	for ps: SettlementState in world.settlements:
		if ps.civ_id == parent.id and ps.population > 40.0:
			if source == null or ps.population > source.population:
				source = ps
	if source == null:
		return null
	var amount: float = clampf(source.population * 0.18, 24.0, 140.0)
	var moved: float = _take_migrants(source, amount)
	if moved < 12.0:
		return null
	s.population = moved
	s.cohorts = {
		"children": maxf(0.0, float(source.cohorts.get("children", moved * 0.29)) / maxf(source.population + moved, 1.0) * moved),
		"adults": maxf(0.0, float(source.cohorts.get("adults", moved * 0.61)) / maxf(source.population + moved, 1.0) * moved),
		"elders": maxf(0.0, float(source.cohorts.get("elders", moved * 0.10)) / maxf(source.population + moved, 1.0) * moved)
	}
	var cohort_sum: float = float(s.cohorts["children"]) + float(s.cohorts["adults"]) + float(s.cohorts["elders"])
	if cohort_sum > 0.01:
		var scale: float = moved / cohort_sum
		for ck: String in ["children", "adults", "elders"]:
			s.cohorts[ck] = float(s.cohorts[ck]) * scale
	else:
		s.cohorts = {"children": moved * 0.28, "adults": moved * 0.62, "elders": moved * 0.10}
	s.classes = (rebel.classes.duplicate(true) if not rebel.classes.is_empty() else PopulationSim.CLASS_BASE_SHARES.duplicate(true))
	s.class_satisfaction = rebel.class_satisfaction.duplicate(true)
	s.buildings = GodMode.DEFAULT_BUILDINGS.duplicate()
	world.touch_buildings(s)
	s.inventory = WorldGen._initial_inventory(rng, region)
	s.wealth = maxf(25.0, moved * 0.28)
	s.infrastructure = 14.0
	s.satisfaction = 0.46
	s.unrest = 0.35
	s.tier = s.tier_for_population(moved)
	s.governor = NotableFactory.governor(world, rebel, rng)
	GodMode._populate_notable_persona(rebel, s.governor)
	s.faith_mix = rebel.religion_mix.duplicate(true)
	if s.faith_mix.is_empty():
		s.faith_mix = {str(rebel.religion_id): 1.0}
	s.culture_mix = {rebel.culture_name: 1.0}
	world.settlements.append(s)
	region.settlement_id = s.id
	region.was_settled = true
	s.add_history("Year %d — Founded by migrants who broke from %s." % [world.year, parent.name])
	world.rebuild_civ_settlement_lists()
	SocietySim._populate_citizens(world, rebel, s, rng)
	world._border_cache.clear()
	world._trade_partners_sig = ""
	return s


static func _claim_regions(world: WorldState, parent: CivilizationState, rebel: CivilizationState, seed_region_id: int, max_regions: int) -> void:
	var parent_cap: SettlementState = world.settlement(parent.capital_id)
	var cap_rid: int = parent_cap.region_id if parent_cap != null else -1
	var claimed: Dictionary = {}
	var order: Array[int] = []
	if seed_region_id >= 0 and seed_region_id != cap_rid:
		claimed[seed_region_id] = true
		order.append(seed_region_id)
	var frontier: Array[int] = [seed_region_id]
	# Exclude the capital district so the parent realm always keeps its seat.
	var banned: Dictionary = {}
	if cap_rid >= 0:
		banned[cap_rid] = true
	var parent_total: int = 0
	for r: RegionState in world.regions:
		if r.owner == parent.id and r.land:
			parent_total += 1
	if parent_total <= 1:
		return
	while order.size() < max_regions and order.size() < parent_total:
		var candidates: Array = []
		for rid: int in frontier:
			for nb: int in world.land_neighbors(rid):
				var nr: RegionState = world.region(nb)
				if nr == null or nr.owner != parent.id or banned.has(nb) or claimed.has(nb):
					continue
				var sc: float = 0.0
				if nr.settlement_id >= 0:
					var ns: SettlementState = world.settlement(nr.settlement_id)
					if ns != null:
						if ns.id == parent.capital_id:
							continue
						sc = _seed_discontent(world, parent, ns) * 1.2 + 0.2
						sc += _culture_minority_share(parent, ns)
				else:
					sc = 0.25
					if parent_cap != null:
						sc += minf(0.2, float(world.hex_distance(nb, cap_rid)) * 0.015)
				sc += float(absi(hash("%d:%d:%d" % [world.seed_value, nb, seed_region_id])) % 100) * 0.0005
				candidates.append([sc, nb])
		if candidates.is_empty():
			break
		candidates.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		var picked: int = int(candidates[0][1])
		claimed[picked] = true
		order.append(picked)
		frontier.append(picked)
	for rid2: int in order:
		var r2: RegionState = world.region(rid2)
		if r2 == null:
			continue
		world.set_region_owner(rid2, rebel.id)
		r2.occupied_from = -1
		r2.occupied_year = -1
		if r2.settlement_id >= 0:
			var s2: SettlementState = world.settlement(r2.settlement_id)
			if s2 != null and s2.civ_id == parent.id and s2.id != parent.capital_id:
				s2.civ_id = rebel.id
				s2.unrest = clampf(s2.unrest + 0.05, 0.0, 1.0)


static func _find_rebel_military(world: WorldState, parent: CivilizationState, seed: SettlementState) -> float:
	# A breakaway faction can draw on the disloyalty of the region and the
	# parent's existing military establishment.
	var base: float = 24.0 + seed.population * 0.09 + parent.military * 0.22
	if parent.stability < 0.4:
		base *= 1.2
	return clampf(base, 28.0, 520.0)


static func _raise_rebel_army(world: WorldState, rebel: CivilizationState, seed_region: RegionState, wanted: float, force_strength: bool = false) -> ArmyState:
	var army: ArmyState = ArmySim._raise_empty_army(world, rebel, seed_region)
	if army == null:
		return null
	var settlements: Array[SettlementState] = []
	var total: float = 0.0
	for s: SettlementState in world.settlements:
		if s.civ_id == rebel.id and s.population > 10.0:
			settlements.append(s)
			total += s.population
	if total <= 0.0:
		if force_strength and wanted > 0.0:
			army.strength = wanted
		return army
	settlements.sort_custom(func(a: SettlementState, b: SettlementState) -> bool: return a.population > b.population)
	var rate: float = 0.09
	var remaining: float = minf(wanted, total * rate)
	var recruited: float = 0.0
	for s2: SettlementState in settlements:
		if remaining <= 0.5:
			break
		var take: float = minf(remaining, s2.population * rate)
		var got: float = ArmySim._drain_population(s2, take)
		remaining -= got
		recruited += got
	if force_strength and recruited < wanted:
		# A divine or scripted rising may muster beyond ordinary recruitment.
		recruited = wanted
	army.strength = maxf(1.0, recruited)
	army.morale = 0.86
	army.supply = 0.9
	army.status = "idle"
	ArmySim._ensure_commander(world, rebel, army)
	return army


static func _pick_leader_note(rebel: CivilizationState, cause: String) -> void:
	if rebel.ruler == null:
		return
	if cause == "pretender" and not rebel.ruler.traits.has("ambitious"):
		rebel.ruler.traits.append("ambitious")
	if cause == "religious" and not rebel.ruler.traits.has("pious"):
		rebel.ruler.traits.append("pious")
	if cause == "class" and not rebel.ruler.traits.has("charismatic"):
		rebel.ruler.traits.append("charismatic")
	if cause == "autonomy" and not rebel.ruler.traits.has("diplomatic"):
		rebel.ruler.traits.append("diplomatic")


static func start_revolt(world: WorldState, parent: CivilizationState, opts: Dictionary = {}) -> Dictionary:
	if world == null or parent == null or not parent.alive:
		return {"ok": false, "message": "A living realm is needed to trigger a revolt."}
	if parent.is_rebel:
		return {"ok": false, "message": "A rebel faction cannot revolt against itself."}
	if active_revolt_for(world, parent.id) != null:
		return {"ok": false, "message": "%s already faces an active civil war." % parent.name}
	var count: int = 0
	for s: SettlementState in world.settlements:
		if s.civ_id == parent.id and s.population > 0.0:
			count += 1
	if count <= 0:
		return {"ok": false, "message": "%s has no settlements to break away." % parent.name}
	var multi: bool = count >= 2
	var seed: SettlementState = _pick_seed(world, parent, int(opts.get("settlement_id", -1)), int(opts.get("region_id", -1)))
	if seed == null:
		return {"ok": false, "message": "No suitable settlement could be found for the rising."}
	if multi and seed.id == parent.capital_id:
		seed = _pick_seed(world, parent)
		if seed == null:
			return {"ok": false, "message": "No suitable settlement could be found for the rising."}
	if not multi and int(opts.get("settlement_id", -1)) < 0:
		# Single-settlement realms can still split: a disloyal frontier district
		# declares itself the rebel capital and migrants flock to it.
		var extra_ok: bool = opts.has("force_strength") or str(opts.get("trigger", "")) == "god"
		if not extra_ok and world.region_count(parent.id) < 2:
			return {"ok": false, "message": "%s controls no district that could break away." % parent.name}
	var info: Dictionary = _analyze(world, parent, seed)
	var cause: String = str(opts.get("cause", info["cause"]))
	if not CAUSE_LABELS.has(cause):
		cause = str(info["cause"])
	var cause_label: String = str(opts.get("cause_label", CAUSE_LABELS[cause]))
	var risk: float = clampf(float(opts.get("risk", info["risk"])), 0.0, 1.0)
	var seed_region: RegionState = null
	if multi:
		seed_region = world.region(seed.region_id)
	else:
		seed_region = _pick_rebel_district(world, parent)
		if seed_region == null:
			return {"ok": false, "message": "%s has no free frontier district for a breakaway capital." % parent.name}
	var rng: RandomNumberGenerator = world.rng("revolt")
	var rebel: CivilizationState = CivilizationState.new()
	rebel.id = world.civs.size()
	rebel.alive = true
	rebel.monuments_placed = true
	rebel.founded_year = world.year
	_copy_rebel_base(parent, rebel, world)
	rebel.government = _rebel_government(parent, cause)
	rebel.revolt_cause = cause
	rebel.name = _unique_rebel_name(world, seed, cause, str(opts.get("rebel_name", "")))
	rebel.adjective = NameGen.adjective_for(rebel.culture_id, rebel.name) if rebel.culture_id != "" else rebel.name
	world.civs.append(rebel)
	var max_regions: int = 1 + int(round(risk * 2.0)) + int(opts.get("regions", 0))
	max_regions = clampi(max_regions, 1, 6)
	_claim_regions(world, parent, rebel, seed_region.id, max_regions)
	if not multi:
		var found_s: SettlementState = _found_rebel_settlement(world, rebel, parent, seed_region)
		if found_s == null:
			# Roll back the claimed land if no migrants could be raised.
			rebel.alive = false
			for r_back: RegionState in world.regions:
				if r_back.owner == rebel.id:
					world.set_region_owner(r_back.id, parent.id, false)
			return {"ok": false, "message": "No settlers could be drawn to the breakaway district."}
		seed = found_s
	world.rebuild_civ_settlement_lists()
	rebel.capital_id = seed.id
	# Move a share of the treasury into the rebel war chest.
	var war_chest: float = maxf(25.0, parent.treasury * 0.2)
	parent.treasury = maxf(0.0, parent.treasury - war_chest)
	rebel.treasury = war_chest
	# A new ruler leads the rising.
	var leader: NotablePerson = NotableFactory.ruler(world, rebel, rng, false, null, "ruler")
	leader.add_history("Year %d — Raised the standard of revolt in %s." % [world.year, seed.name])
	_pick_leader_note(rebel, cause)
	rebel.ruler = leader
	rebel.notables.clear()
	rebel.notables.append(leader)
	for role: String in ["scholar", "merchant", "magistrate"]:
		rebel.notables.append(NotableFactory.courtier(world, rebel, rng, role))
	if rebel.capital_id < 0:
		rebel.capital_id = seed.id
	for ns: SettlementState in world.civ_settlements(rebel.id):
		if ns.faith_mix.is_empty():
			ns.faith_mix = rebel.religion_mix.duplicate(true)
		if ns.citizens.is_empty():
			SocietySim._populate_citizens(world, rebel, ns, rng)
	StatecraftSim.register_new_civ(world, rebel)
	var desired_strength: float = float(opts.get("strength", _find_rebel_military(world, parent, seed)))
	var force_strength: bool = opts.has("strength") or bool(opts.get("force_strength", false))
	var rebel_army: ArmyState = _raise_rebel_army(world, rebel, seed_region, desired_strength, force_strength)
	rebel.military = maxf(rebel.military, rebel_army.strength * 1.15 if rebel_army != null else 0.0)
	# Record the revolt and start the civil war through the same war registry.
	var revolt: RevoltState = RevoltState.new()
	revolt.id = world.next_revolt_id
	world.next_revolt_id += 1
	revolt.parent_civ = parent.id
	revolt.rebel_civ = rebel.id
	revolt.cause = cause
	revolt.cause_label = cause_label
	revolt.trigger = str(opts.get("trigger", "society"))
	revolt.leader_id = leader.id
	for r: RegionState in world.regions:
		if r.owner == rebel.id:
			revolt.region_ids.append(r.id)
	revolt.seed_settlement_id = seed.id
	revolt.capital_settlement_id = seed.id
	revolt.parent_capital_id = parent.capital_id
	revolt.start_year = world.year
	revolt.start_month = world.month
	revolt.risk_at_start = risk
	var war: WarState = WarState.new()
	war.id = world.next_war_id
	world.next_war_id += 1
	war.attacker = parent.id
	war.defender = rebel.id
	war.start_year = world.year
	war.start_month = world.month
	war.active = true
	war.is_civil_war = true
	war.revolt_id = revolt.id
	revolt.war_id = war.id
	world.wars.append(war)
	var causes: Array[String] = []
	var raw_causes: Variant = opts.get("causes", [])
	if typeof(raw_causes) == TYPE_ARRAY and not (raw_causes as Array).is_empty():
		for c: Variant in raw_causes:
			causes.append(str(c))
	else:
		for rsn: Variant in info.get("reasons", []):
			causes.append(str(rsn))
	if causes.is_empty():
		causes.append(cause_label)
	var cause_ids: Array[int] = []
	for ci: Variant in opts.get("cause_ids", []):
		cause_ids.append(int(ci))
	for c2: String in causes:
		war.cause.append(c2)
	for ci2: int in cause_ids:
		war.cause_ids.append(ci2)
	var title: String = "Civil war: %s rises against %s" % [rebel.name, parent.name]
	var text: String = "Delegates and armed bands in %s have proclaimed the %s, led by %s. Civil war has broken out against %s. %s" % [seed.name, rebel.name, leader.name, parent.name, causes[0]]
	var eid: int = world.record_event("war", title, text, 3, {
		"civ_ids": [parent.id, rebel.id], "settlement_id": seed.id, "region_id": seed.region_id,
		"location": seed.name, "causes": causes, "cause_ids": cause_ids,
		"immediate": "The rebel realm holds %d district(s) around %s, raises an army under %s, and its government is a %s." % [revolt.region_ids.size(), seed.name, leader.name, GameData.government_name(rebel.government).to_lower()],
		"icon": "flame"
	})
	war.start_event_id = eid
	revolt.start_event_id = eid
	world.revolts.append(revolt)
	parent.rebellion_cooldown_year = world.year
	parent.last_revolt_id = revolt.id
	rebel.last_revolt_id = revolt.id
	rebel.rebellion_cooldown_year = world.year
	parent.stability = clampf(parent.stability - 0.06, 0.0, 1.0)
	parent.legitimacy = clampf(parent.legitimacy - 0.04, 0.0, 1.0)
	if parent.ruler != null:
		parent.ruler.add_history("Year %d — %s rose in revolt; civil war began." % [world.year, rebel.name])
	leader.add_history("Year %d — Proclaimed %s of the breakaway %s." % [world.year, rebel.ruler_title(), rebel.name])
	IdentitySim.on_breakaway(world, rebel)
	Effects.refresh(parent)
	Effects.refresh(rebel)
	return {
		"ok": true, "revolt_id": revolt.id, "rebel_civ_id": rebel.id, "war_id": war.id,
		"army_id": rebel_army.id if rebel_army != null else -1,
		"message": "Civil war begins: %s rises against %s under %s." % [rebel.name, parent.name, leader.name]
	}


static func _set_government(civ: CivilizationState, new_gov: String, why: String) -> String:
	if civ == null or not civ.alive:
		return ""
	if not GameData.governments.has(new_gov) or civ.government == new_gov:
		return ""
	var old_name: String = GameData.government_name(civ.government)
	civ.government = new_gov
	Effects.refresh(civ)
	var note: String = "%s changes from %s to %s (%s)." % [civ.name, old_name, GameData.government_name(new_gov), why]
	return note


static func _enact_law(civ: CivilizationState, law_ids: Array, why: String) -> String:
	if civ == null:
		return ""
	for lid_v: Variant in law_ids:
		var lid: String = str(lid_v)
		if GameData.laws.has(lid) and not civ.has_law(lid):
			civ.laws[lid] = true
			Effects.refresh(civ)
			return "%s enacts the %s (%s)." % [civ.name, GameData.law_name(lid), why]
	return ""


static func _replace_ruler(world: WorldState, civ: CivilizationState, why: String) -> String:
	if civ == null or not civ.alive:
		return ""
	var old_ruler: NotablePerson = civ.ruler
	var rng: RandomNumberGenerator = world.rng("revolt")
	var new_ruler: NotablePerson = NotableFactory.ruler(world, civ, rng, false, old_ruler, "ruler")
	new_ruler.add_history("Year %d — Took power as %s: %s" % [world.year, GameData.governments.get(civ.government, {}).get("ruler_title", "Ruler"), why])
	if old_ruler != null:
		old_ruler.add_history("Year %d — Deposed as ruler." % world.year)
		old_ruler.role = "elder"
		if not civ.notables.has(old_ruler):
			civ.notables.append(old_ruler)
	civ.ruler = new_ruler
	if not civ.notables.has(new_ruler):
		civ.notables.append(new_ruler)
	return "%s is deposed and %s becomes %s." % [old_ruler.name if old_ruler != null else "The old ruler", new_ruler.name, civ.ruler_title()]


static func _merge_rebel(world: WorldState, parent: CivilizationState, rebel: CivilizationState) -> void:
	# Return rebel soldiers to their homes before the territory is reunified.
	for a: ArmyState in world.armies:
		if a.active and a.civ_id == rebel.id:
			ArmySim.disband_army_internal(world, a, true)
	for r: RegionState in world.regions:
		if r.owner == rebel.id:
			world.set_region_owner(r.id, parent.id, true)
			r.occupied_from = -1
			r.occupied_year = -1
	for s: SettlementState in world.settlements:
		if s.civ_id == rebel.id:
			s.civ_id = parent.id
			s.unrest = clampf(s.unrest * 0.65, 0.0, 1.0)
	if rebel.treasury > 0.0:
		parent.treasury += rebel.treasury * 0.7
		rebel.treasury *= 0.3
	rebel.alive = false
	rebel.military = 0.0
	world.rebuild_civ_settlement_lists()


static func resolve_civil_war(world: WorldState, war: WarState, reason: String, forced_outcome: String = "") -> int:
	if war == null:
		return 0
	var revolt: RevoltState = world.revolt(war.revolt_id) if war.revolt_id > 0 else null
	if revolt == null:
		for rv: RevoltState in world.revolts:
			if rv.war_id == war.id:
				revolt = rv
				break
	if revolt == null:
		war.active = false
		return war.end_event_id
	if revolt.status != "active":
		war.active = false
		return revolt.end_event_id
	var parent: CivilizationState = world.civ(revolt.parent_civ)
	var rebel: CivilizationState = world.civ(revolt.rebel_civ)
	if parent == null:
		parent = world.civ(war.attacker)
	if rebel == null:
		rebel = world.civ(war.defender)
	var rebel_region_count: int = world.region_count(rebel.id) if rebel != null else 0
	var outcome: String = forced_outcome
	match outcome:
		"won", "independence", "independent":
			outcome = "independent"
		"lost", "crushed", "victory":
			outcome = "crushed"
		"negotiated":
			outcome = "autonomy" if war.warscore <= 0.0 else "reform"
		"autonomy", "reform", "independent", "crushed":
			pass
		_:
			outcome = ""
	if outcome == "":
		if rebel == null or not rebel.alive or rebel_region_count <= 0:
			outcome = "crushed"
		elif parent == null or not parent.alive:
			outcome = "independent"
		elif war.warscore <= -32.0:
			outcome = "independent"
		elif war.warscore >= 32.0:
			outcome = "crushed"
		elif war.warscore <= 0.0:
			outcome = "autonomy"
		else:
			outcome = "reform"
	if rebel == null:
		outcome = "crushed"
	var cause: String = revolt.cause
	var changes: Array[String] = []
	var original_regions: Array[int] = revolt.region_ids.duplicate()
	var rebel_name: String = rebel.name if rebel != null else "the rebels"
	var parent_name: String = parent.name if parent != null else "the old realm"
	var seed_name: String = ""
	var seed_s: SettlementState = world.settlement(revolt.seed_settlement_id)
	if seed_s != null:
		seed_name = seed_s.name
	if outcome == "independent":
		# The breakaway realm survives with its own government, ruler and land.
		if parent != null and parent.alive:
			parent.stability = clampf(parent.stability - 0.08, 0.0, 1.0)
			parent.legitimacy = clampf(parent.legitimacy - 0.06, 0.0, 1.0)
			parent.prestige = maxf(0.0, parent.prestige - 6.0)
			parent.unrest = clampf(parent.unrest + 0.08, 0.0, 1.0)
			match cause:
				"pretender":
					var rr: String = _replace_ruler(world, parent, "blamed for losing the civil war")
					if rr != "": changes.append(rr)
				"religious":
					var ch1: String = _enact_law(parent, ["religious_toleration", "open_borders"], "part of the peace after the revolt")
					if ch1 != "": changes.append(ch1)
					var ch2: String = _set_government(parent, "republic", "the old order was discredited") if not ["republic", "democratic_republic"].has(parent.government) else _set_government(parent, "democratic_republic", "the old order was discredited")
					if ch2 != "": changes.append(ch2)
				"class":
					var ch3: String = _enact_law(parent, ["land_reform", "debt_relief", "communal_granaries"], "to answer the grievances behind the revolt")
					if ch3 != "": changes.append(ch3)
					var ch4: String = _set_government(parent, "democratic_republic", "power passed to the dissatisfied classes") if parent.government != "democratic_republic" else ""
					if ch4 == "":
						ch4 = _set_government(parent, "republic", "power passed to the dissatisfied classes")
					if ch4 != "": changes.append(ch4)
				_:
					var ch5: String = _enact_law(parent, ["free_cities", "religious_toleration"], "to keep the remaining provinces loyal")
					if ch5 != "": changes.append(ch5)
					var ch6: String = _set_government(parent, "federation", "the remaining provinces demanded a weaker centre") if parent.government != "federation" else ""
					if ch6 != "": changes.append(ch6)
			if parent.ruler != null:
				parent.ruler.add_history("Year %d — Lost the civil war; %s became independent." % [world.year, rebel_name])
		if rebel != null and rebel.alive:
			if rebel.ruler != null:
				rebel.ruler.add_history("Year %d — Won independence for %s." % [world.year, rebel.name])
			rebel.prestige += 8.0
			rebel.stability = clampf(rebel.stability + 0.08, 0.0, 1.0)
			rebel.legitimacy = clampf(rebel.legitimacy + 0.08, 0.0, 1.0)
			if parent != null and parent.alive:
				rebel.truces[str(parent.id)] = float(world.year + 18)
				parent.truces[str(rebel.id)] = float(world.year + 18)
				DiplomacySim.update_relation(world, rebel, parent, true)
				DiplomacySim.update_relation(world, parent, rebel, true)
				TechnologySim.share_kin_knowledge(world, rebel, parent)
		revolt.region_ids.clear()
		if rebel != null and rebel.alive:
			for r2: RegionState in world.regions:
				if r2.owner == rebel.id:
					revolt.region_ids.append(r2.id)
		revolt.outcome = "independent"
		revolt.outcome_text = "%s broke free from %s after winning the civil war." % [rebel_name, parent_name]
	elif outcome == "crushed":
		# The rising is broken and its territory is folded back into the parent.
		if parent != null and rebel != null:
			_merge_rebel(world, parent, rebel)
		if parent != null and parent.alive:
			parent.stability = clampf(parent.stability + 0.05, 0.0, 1.0)
			parent.legitimacy = clampf(parent.legitimacy + 0.04, 0.0, 1.0)
			parent.prestige += 8.0
			parent.unrest = clampf(parent.unrest - 0.1, 0.0, 1.0)
			var central: String = ""
			if ["tribal_confederation", "feudal_monarchy", "federation", "city_state", "merchant_republic", "clan_chiefdom", "oligarchy"].has(parent.government):
				central = _set_government(parent, "centralized_empire", "the crown used victory to centralise power") if GameData.governments.has("centralized_empire") and parent.techs.size() >= 2 else _set_government(parent, "monarchy", "the crown used victory to strengthen the sovereign")
			if central == "" and parent.ruler != null:
				parent.ruler.skills["martial"] = minf(0.98, parent.ruler.skill("martial") + 0.04)
				changes.append("%s's authority is strengthened by the victory." % parent.ruler.name)
			elif central != "":
				changes.append(central)
			if parent.ruler != null:
				parent.ruler.add_history("Year %d — Crushed the %s revolt." % [world.year, rebel_name])
		revolt.outcome = "crushed"
		revolt.outcome_text = "%s crushed the revolt of %s and restored its authority over the breakaway districts." % [parent_name, rebel_name]
	elif outcome == "autonomy":
		if parent != null and rebel != null:
			_merge_rebel(world, parent, rebel)
		if parent != null and parent.alive:
			parent.autonomy_level = clampf(parent.autonomy_level + 0.3, 0.0, 1.0)
			for rid: int in original_regions:
				if not parent.autonomy_regions.has(rid):
					parent.autonomy_regions.append(rid)
			for rid2: int in revolt.region_ids:
				if not parent.autonomy_regions.has(rid2):
					parent.autonomy_regions.append(rid2)
			parent.stability = clampf(parent.stability + 0.04, 0.0, 1.0)
			parent.legitimacy = clampf(parent.legitimacy + 0.02, 0.0, 1.0)
			parent.unrest = clampf(parent.unrest - 0.12, 0.0, 1.0)
			var law_set: Array = ["free_cities", "religious_toleration"]
			if cause == "religious":
				law_set = ["religious_toleration", "open_borders"]
			elif cause == "class":
				law_set = ["land_reform", "debt_relief", "communal_granaries"]
			elif cause == "pretender":
				law_set = ["free_cities", "religious_toleration"]
			var ch_law: String = _enact_law(parent, law_set, "part of the autonomy settlement")
			if ch_law != "": changes.append(ch_law)
			var ch_gov: String = _set_government(parent, "federation", "autonomy was written into the constitution") if parent.government != "federation" else ""
			if ch_gov != "": changes.append(ch_gov)
			changes.append("%s gains autonomy over %d district(s)." % [parent.name, parent.autonomy_regions.size()])
			if parent.ruler != null:
				parent.ruler.add_history("Year %d — Granted autonomy to end the %s revolt." % [world.year, rebel_name])
		revolt.outcome = "autonomy"
		revolt.outcome_text = "%s granted autonomy to the disaffected districts and enacted reforms to end the civil war." % parent_name
	else:
		outcome = "reform"
		if parent != null and rebel != null:
			_merge_rebel(world, parent, rebel)
		if parent != null and parent.alive:
			parent.autonomy_level = clampf(parent.autonomy_level + 0.1, 0.0, 1.0)
			parent.stability = clampf(parent.stability + 0.025, 0.0, 1.0)
			parent.legitimacy = clampf(parent.legitimacy + 0.02, 0.0, 1.0)
			parent.unrest = clampf(parent.unrest - 0.1, 0.0, 1.0)
			var new_gov: String = "republic"
			if parent.government == "republic":
				new_gov = "democratic_republic" if GameData.governments.has("democratic_republic") else "federation"
			elif parent.government == "democratic_republic":
				new_gov = ""
			elif parent.government == "federation":
				new_gov = "democratic_republic" if GameData.governments.has("democratic_republic") else ""
			if new_gov != "":
				var ch_g: String = _set_government(parent, new_gov, "the civil war ended in a constitutional settlement")
				if ch_g != "": changes.append(ch_g)
			var law_choices: Array = ["land_reform", "debt_relief", "public_schooling", "religious_toleration", "free_cities", "communal_granaries"]
			if cause == "religious":
				law_choices = ["religious_toleration", "open_borders", "public_schooling"]
			elif cause == "class":
				law_choices = ["land_reform", "debt_relief", "communal_granaries", "public_schooling"]
			var ch_l: String = _enact_law(parent, law_choices, "as part of the reform settlement")
			if ch_l != "": changes.append(ch_l)
			if changes.is_empty() and parent.ruler != null:
				var rr2: String = _replace_ruler(world, parent, "the old leadership was blamed for the civil war")
				if rr2 != "": changes.append(rr2)
			if parent.ruler != null:
				parent.ruler.add_history("Year %d — Enacted reforms to end the %s revolt." % [world.year, rebel_name])
		revolt.outcome = "reform"
		revolt.outcome_text = "%s enacted reforms and preserved the realm after the civil war." % parent_name
	# Close the war and any other conflicts involving the rebel faction.
	var title: String = ""
	var text: String = ""
	var summary_changes: String = " ".join(changes) if not changes.is_empty() else ""
	match outcome:
		"independent":
			title = "Civil war ends: %s wins independence from %s" % [rebel_name, parent_name]
			text = "After %d year(s) of civil war and %d battles, %s has secured independence from %s. %s %s" % [maxi(1, world.year - revolt.start_year), war.battles, rebel_name, parent_name, reason, summary_changes]
		"crushed":
			title = "Civil war ends: %s crushes the %s revolt" % [parent_name, rebel_name]
			text = "Government forces have crushed the %s rising after %d year(s) and %d battles. Its districts return to %s. %s %s" % [rebel_name, maxi(1, world.year - revolt.start_year), war.battles, parent_name, reason, summary_changes]
		"autonomy":
			title = "Civil war ends: %s grants autonomy to %s" % [parent_name, rebel_name]
			text = "The civil war in %s has ended in a negotiated autonomy settlement after %d year(s). %s %s" % [parent_name, maxi(1, world.year - revolt.start_year), reason, summary_changes]
		_:
			title = "Civil war ends: %s enacts reforms after the %s revolt" % [parent_name, rebel_name]
			text = "A negotiated reform settlement has ended the %s revolt after %d year(s) and %d battles. %s %s" % [rebel_name, maxi(1, world.year - revolt.start_year), war.battles, reason, summary_changes]
	var causes_ev: Array[String] = [reason, revolt.cause_label]
	if summary_changes != "":
		causes_ev.append(summary_changes)
	var civ_ids: Array[int] = []
	if parent != null:
		civ_ids.append(parent.id)
	if rebel != null:
		civ_ids.append(rebel.id)
	var eid: int = world.record_event("war", title, text, 3, {
		"civ_ids": civ_ids, "settlement_id": revolt.seed_settlement_id if seed_s != null else -1,
		"region_id": seed_s.region_id if seed_s != null else -1,
		"location": seed_name if seed_name != "" else parent_name, "causes": causes_ev,
		"cause_ids": ConflictSim._war_cause_ids(world, war),
		"immediate": revolt.outcome_text,
		"icon": "handshake" if outcome in ["autonomy", "reform"] else ("flag" if outcome == "independent" else "shield")
	})
	war.active = false
	war.end_event_id = eid
	for w2: WarState in world.wars:
		if w2.id != war.id and w2.active and rebel != null and (w2.attacker == rebel.id or w2.defender == rebel.id):
			w2.active = false
			w2.end_event_id = eid
	revolt.status = outcome
	revolt.outcome = outcome
	if revolt.outcome_text == "":
		revolt.outcome_text = text
	revolt.end_year = world.year
	revolt.end_month = world.month
	revolt.end_event_id = eid
	if parent != null and parent.alive:
		Effects.refresh(parent)
	if rebel != null and rebel.alive:
		Effects.refresh(rebel)
	ArmySim.on_war_ended(world, war)
	world.rebuild_civ_settlement_lists()
	return eid


static func monthly_step(world: WorldState) -> void:
	for revolt: RevoltState in world.revolts:
		if revolt.status != "active":
			continue
		var war: WarState = world.war(revolt.war_id)
		var parent: CivilizationState = world.civ(revolt.parent_civ)
		var rebel: CivilizationState = world.civ(revolt.rebel_civ)
		if war == null:
			if rebel != null and rebel.alive and parent != null and parent.alive:
				continue
			revolt.status = "crushed" if (rebel == null or not rebel.alive) else "independent"
			revolt.outcome = revolt.status
			revolt.end_year = world.year
			continue
		if rebel == null or not rebel.alive or world.region_count(rebel.id) <= 0:
			resolve_civil_war(world, war, "The rebel government collapsed.", "crushed")
			continue
		if parent == null or not parent.alive:
			resolve_civil_war(world, war, "The old government fell.", "independent")
			continue
		# A captured capital decides the war.
		var old_parent_cap: SettlementState = world.settlement(revolt.parent_capital_id)
		if old_parent_cap != null and old_parent_cap.civ_id == rebel.id:
			resolve_civil_war(world, war, "%s fell to the rebels." % old_parent_cap.name, "independent")
			continue
		if not war.active:
			resolve_civil_war(world, war, "The fighting has ended.", "")
