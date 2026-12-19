class_name ArmySim
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
## First-class armies, on-map battles and sieges. Armies recruit real people
## from settlements, draw upkeep from the treasury, march along land paths,
## suffer attrition, fight when hostile armies meet, and besiege settlements.

const BIOME_MOVE: Dictionary = {
	"grassland": 1.0, "mediterranean": 1.0, "savanna": 1.0, "steppe": 1.0,
	"temperate_forest": 1.35, "taiga": 1.45, "hills": 1.35, "wetland": 1.55,
	"desert": 1.65, "tropical_rainforest": 1.85, "tundra": 1.45, "mountains": 2.4
}
const BIOME_DEFENSE: Dictionary = {
	"grassland": 1.0, "mediterranean": 1.04, "savanna": 1.0, "steppe": 1.02,
	"temperate_forest": 1.12, "taiga": 1.15, "hills": 1.18, "wetland": 1.16,
	"desert": 1.06, "tropical_rainforest": 1.2, "tundra": 1.08, "mountains": 1.26
}
const ARMY_NAMES: Array[String] = ["Vanguard", "Host", "Guard", "Spearhost", "Marchwardens", "Free Company", "Levy", "Bannerhost"]
const GENERAL_AMBITIONS: Array[String] = ["glory", "conquest", "duty", "legacy", "wealth", "security"]


static func _war_between(world: WorldState, a: int, b: int) -> WarState:
	for w: WarState in world.wars:
		if w.active and ((w.attacker == a and w.defender == b) or (w.attacker == b and w.defender == a)):
			return w
	return null


static func _at_war(world: WorldState, a: int, b: int) -> bool:
	if a < 0 or b < 0 or a == b:
		return false
	return _war_between(world, a, b) != null


static func _at_war_cached(a: int, b: int, war_pairs: Dictionary) -> bool:
	if a < 0 or b < 0 or a == b:
		return false
	return war_pairs.has(mini(a, b) * 1000 + maxi(a, b))


static func war_for_civ(world: WorldState, cid: int) -> WarState:
	for w: WarState in world.wars:
		if w.active and (w.attacker == cid or w.defender == cid):
			return w
	return null


static func commander_of(world: WorldState, army: ArmyState) -> NotablePerson:
	if army == null:
		return null
	var civ: CivilizationState = world.civ(army.civ_id)
	if civ == null:
		return null
	for n: NotablePerson in civ.notables:
		if n.id == army.commander_id and n.alive:
			return n
	if civ.ruler != null and civ.ruler.id == army.commander_id and civ.ruler.alive:
		return civ.ruler
	return null


static func _commander_name(world: WorldState, army: ArmyState) -> String:
	var n: NotablePerson = commander_of(world, army)
	return n.name if n != null else "a captain"


static func _fort_bonus(world: WorldState, r: RegionState) -> float:
	if r == null:
		return 0.0
	var bonus: float = 0.0
	if r.settlement_id >= 0:
		var s: SettlementState = world.settlement(r.settlement_id)
		if s != null:
			var walls: int = int(s.buildings.get("walls", 0)) + int(s.buildings.get("stone_walls", 0)) + int(s.buildings.get("fortifications", 0)) + int(s.buildings.get("castle", 0)) + int(s.buildings.get("watchtower", 0))
			bonus += float(walls) * 0.07
			bonus += clampf(s.population / 900.0, 0.0, 0.22)
			bonus += 0.06 if s.civ_id >= 0 else 0.0
			bonus += StatecraftSim.garrison_bonus(world, r)
	if bonus > 0.55:
		bonus = 0.55
	return bonus


static func _terrain_defense(r: RegionState) -> float:
	if r == null:
		return 1.0
	return float(BIOME_DEFENSE.get(r.biome, 1.06)) + (0.05 if r.river else 0.0)


# ----------------------------- CREATION / COMMANDERS -----------------------

static func _ensure_world(world: WorldState) -> void:
	var has_army: Dictionary = {}
	for a: ArmyState in world.armies:
		if a.active:
			has_army[a.civ_id] = true
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		if not has_army.has(civ.id):
			_raise_empty_army(world, civ, null)
			has_army[civ.id] = true


static func _army_name(world: WorldState, civ: CivilizationState, seed_idx: int) -> String:
	var count: int = 0
	for a: ArmyState in world.armies:
		if a.civ_id == civ.id:
			count += 1
	var label: String = ARMY_NAMES[(civ.id * 3 + seed_idx) % ARMY_NAMES.size()]
	if count > 0:
		return "%s %s" % [civ.name, label] + " %s" % _roman(count + 1)
	return "%s %s" % [civ.name, label]


static func _roman(n: int) -> String:
	var vals: Array[Array] = [[10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]
	var out: String = ""
	var left: int = n
	for pair: Array in vals:
		var v: int = int(pair[0])
		while left >= v:
			out += str(pair[1])
			left -= v
	return out


static func _ensure_commander(world: WorldState, civ: CivilizationState, army: ArmyState) -> NotablePerson:
	var existing: NotablePerson = commander_of(world, army)
	if existing != null:
		return existing
	var rng: RandomNumberGenerator = world.rng("army")
	var n: NotablePerson = NotableFactory.ruler(world, civ, rng, false, null, "general")
	if not n.traits.has("martial") and rng.randf() < 0.55:
		n.traits.append("martial")
		n.skills["martial"] = minf(0.98, float(n.skills.get("martial", 0.5)) + 0.12)
	n.aspiration = GENERAL_AMBITIONS[rng.randi_range(0, GENERAL_AMBITIONS.size() - 1)]
	n.add_history("Year %d — Given command of the %s." % [world.year, army.display_name() if army.name != "" else "new army"])
	civ.notables.append(n)
	army.commander_id = n.id
	return n


static func _raise_empty_army(world: WorldState, civ: CivilizationState, preferred_region: RegionState) -> ArmyState:
	var home_rid: int = -1
	if preferred_region != null and preferred_region.land:
		home_rid = preferred_region.id
	else:
		var cap: SettlementState = world.settlement(civ.capital_id)
		if cap != null:
			home_rid = cap.region_id
		else:
			for sid: int in civ.settlement_ids:
				var s: SettlementState = world.settlement(sid)
				if s != null and s.civ_id == civ.id:
					home_rid = s.region_id
					break
	if home_rid < 0:
		for r: RegionState in world.regions:
			if r.land and r.owner == civ.id:
				home_rid = r.id
				break
	if home_rid < 0:
		return null
	var army: ArmyState = ArmyState.new()
	army.id = world.next_army_id
	world.next_army_id += 1
	army.civ_id = civ.id
	army.region_id = home_rid
	army.home_region_id = home_rid
	army.raised_year = world.year
	army.raised_month = world.month
	army.name = _army_name(world, civ, world.armies.size())
	army.status = "idle"
	world.armies.append(army)
	_ensure_commander(world, civ, army)
	return army


static func spawn_army(world: WorldState, civ: CivilizationState, region: RegionState, strength: float, recruit_from_pop: bool = true) -> ArmyState:
	if civ == null or not civ.alive or region == null or not region.land:
		return null
	var army: ArmyState = _raise_empty_army(world, civ, region)
	if army == null:
		return null
	if recruit_from_pop:
		var got: int = recruit(world, civ, army, strength, float(army.strength))
		var missing: float = maxf(0.0, strength - float(army.strength))
		if missing > 0.0:
			# Divine musters may fill what the population cannot supply.
			army.strength += missing
	else:
		army.strength = maxf(0.0, strength)
	if army.strength < 1.0 and strength > 0.0:
		army.strength = 1.0
	return army


static func materialize_world(world: WorldState) -> void:
	_ensure_world(world)
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		_fill_civ_armies(world, civ, 1.0)


static func _army_count_target(world: WorldState, civ: CivilizationState, at_war_hint: int = -1) -> int:
	var settlements: int = 0
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id and s.population > 0.0:
			settlements += 1
	if settlements <= 0:
		return 0
	var n: int = 1
	if settlements >= 3:
		n = 2
	if settlements >= 6:
		n = 3
	if settlements >= 10:
		n = 4
	var martial: float = 0.5
	if civ.ruler != null:
		martial = maxf(martial, civ.ruler.skill("martial"))
	martial = maxf(martial, float(civ.personality.get("martial", 0.5)))
	if martial >= 0.68:
		n += 1
	if at_war_hint == 1 or (at_war_hint < 0 and ConflictSim.civ_at_war(world, civ.id)):
		n += 1
	if CivilWarSim.is_active_rebel(world, civ):
		n = 1 if settlements < 4 else 2
	return clampi(n, 1, mini(6, settlements + 1))


static func _civ_armies(world: WorldState, cid: int) -> Array[ArmyState]:
	var out: Array[ArmyState] = []
	for a: ArmyState in world.armies:
		if a.active and a.civ_id == cid:
			out.append(a)
	return out


static func civ_strength(world: WorldState, cid: int) -> float:
	var total: float = 0.0
	for a: ArmyState in world.armies:
		if a.active and a.civ_id == cid:
			total += a.strength
	return total


static func _drain_population(s: SettlementState, amount: float) -> float:
	if s == null or amount <= 0.0 or s.population <= 6.0:
		return 0.0
	var take: float = minf(amount, maxf(0.0, s.population - 6.0))
	var adults: float = float(s.cohorts.get("adults", take))
	var from_adults: float = minf(take, adults)
	s.cohorts["adults"] = maxf(0.0, adults - from_adults)
	var rest: float = take - from_adults
	if rest > 0.0:
		var others: float = maxf(0.01, float(s.cohorts.get("children", 0.0)) + float(s.cohorts.get("elders", 0.0)))
		for k: String in ["children", "elders"]:
			var share: float = float(s.cohorts.get(k, 0.0)) / others
			s.cohorts[k] = maxf(0.0, float(s.cohorts.get(k, 0.0)) - rest * share)
	s.population = maxf(0.0, s.population - take)
	return take


static func _return_population(world: WorldState, cid: int, amount: float) -> void:
	if amount <= 0.0:
		return
	var civ: CivilizationState = world.civ(cid)
	if civ == null:
		return
	var targets: Array[SettlementState] = []
	for s: SettlementState in world.settlements:
		if s.civ_id == cid and s.population > 0.0:
			targets.append(s)
	if targets.is_empty():
		return
	var total_pop: float = 0.0
	for s: SettlementState in targets:
		total_pop += s.population
	var left: float = amount
	for i: int in range(targets.size()):
		var s2: SettlementState = targets[i]
		var part: float = amount * (s2.population / maxf(total_pop, 1.0)) if i < targets.size() - 1 else left
		part = minf(part, left)
		if part <= 0.0:
			continue
		s2.population += part
		s2.cohorts["adults"] = float(s2.cohorts.get("adults", 0.0)) + part
		left -= part


static func recruit(world: WorldState, civ: CivilizationState, army: ArmyState, wanted: float, budget_pop_limit: float = 0.0) -> int:
	if civ == null or army == null or wanted <= 0.0:
		return 0
	var remaining: float = wanted
	var total_recruited: float = 0.0
	var settlements: Array[SettlementState] = []
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id and s.population > 12.0:
			settlements.append(s)
	settlements.sort_custom(func(a: SettlementState, b: SettlementState) -> bool: return a.population > b.population)
	var pop_cap: float = total_pop_cap(world, civ) * 0.085 if budget_pop_limit <= 0.0 else budget_pop_limit
	pop_cap = minf(pop_cap, wanted) if budget_pop_limit > 0.0 else pop_cap
	for s2: SettlementState in settlements:
		if remaining <= 0.0 or total_recruited >= pop_cap:
			break
		var room: float = minf(remaining, pop_cap - total_recruited)
		var max_here: float = maxf(0.0, s2.population * 0.055)
		var take: float = minf(room, max_here)
		if take < 0.5:
			continue
		var got: float = _drain_population(s2, take)
		if got > 0.0:
			total_recruited += got
			remaining -= got
	if total_recruited > 0.0:
		var cost: float = total_recruited * 0.05 * StatecraftSim.recruit_cost_mult(civ)
		var paid: float = minf(civ.treasury, cost)
		civ.treasury = maxf(0.0, civ.treasury - paid)
		if paid < cost * 0.6:
			# Unpaid levies arrive with lower spirits.
			army.morale = clampf(army.morale - 0.04, 0.15, 1.0)
		army.strength += total_recruited
		StatecraftSim.on_recruit(world, civ, army, total_recruited)
	return int(round(total_recruited))


static func total_pop_cap(world: WorldState, civ: CivilizationState) -> float:
	var total: float = 0.0
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id:
			total += s.population
	return total


static func _fill_civ_armies(world: WorldState, civ: CivilizationState, fraction: float, at_war_hint: int = -1) -> void:
	var at_war_now: bool = (at_war_hint == 1) if at_war_hint >= 0 else ConflictSim.civ_at_war(world, civ.id)
	var armies: Array[ArmyState] = _civ_armies(world, civ.id)
	var count_target: int = _army_count_target(world, civ, 1 if at_war_now else 0)
	# Keep enough active armies even if their strength is zero.
	var active_count: int = armies.size()
	while active_count < count_target:
		var extra: ArmyState = _raise_empty_army(world, civ, null)
		if extra == null:
			break
		active_count += 1
		armies.append(extra)
	# Never keep too many idle field armies.
	if active_count > count_target:
		var by_strength: Array[ArmyState] = []
		for a: ArmyState in armies:
			# Armies under a standing manual order (a God Mode spawn, a hold or a
			# march) are not surplus to be disbanded by the automatic garrison
			# housekeeping. Otherwise a spawned reinforcement would vanish on the
			# next month before the player could use it.
			if a.active and a.civ_id == civ.id and a.battle_id < 0 and a.besieging_settlement_id < 0 and not a.manual_order:
				by_strength.append(a)
		by_strength.sort_custom(func(x: ArmyState, y: ArmyState) -> bool: return x.strength < y.strength)
		while active_count > count_target and not by_strength.is_empty():
			var small: ArmyState = by_strength.pop_back()
			disband_army_internal(world, small, true)
			active_count -= 1
	var current_armies: Array[ArmyState] = []
	for a: ArmyState in armies:
		if a.active:
			current_armies.append(a)
	armies = current_armies
	if armies.is_empty():
		return
	# Peacetime standing armies are small cadres; war mobilises a much larger
	# share of the realm's military potential. The rest stays with the militia,
	# garrisons and reserve, so the economy and demography are not drained by a
	# permanent mass army.
	var target: float = maxf(0.0, civ.military * (0.45 if at_war_now else 0.18))
	var current: float = 0.0
	for a: ArmyState in armies:
		current += a.strength
	if current < target - 1.0:
		var need: float = (target - current) * fraction
		# Recruit into the weakest armies first so the line evens out.
		var weak: Array[ArmyState] = armies.duplicate()
		weak.sort_custom(func(x: ArmyState, y: ArmyState) -> bool: return x.strength < y.strength)
		var per_army: float = need / float(weak.size())
		for a2: ArmyState in weak:
			if need <= 0.5:
				break
			var want: float = minf(need, per_army)
			var got: int = recruit(world, civ, a2, want, minf(per_army, need))
			need -= float(got)
			if got <= 0 and fraction >= 1.0:
				break
	# Demobilise surplus slowly when not fighting, returning soldiers home.
	if current > target * 1.24 and not at_war_now:
		var excess: float = (current - target) * 0.25 * fraction
		for a3: ArmyState in armies:
			if excess <= 0.5:
				break
			if a3.battle_id >= 0:
				continue
			var take: float = minf(excess, a3.strength * 0.2)
			if take > 0.5:
				a3.strength -= take
				_return_population(world, civ.id, take)
				excess -= take


static func _sync_armies(world: WorldState) -> void:
	var n_civs: int = world.civs.size()
	var pop_by_civ: PackedFloat64Array = PackedFloat64Array()
	pop_by_civ.resize(n_civs)
	pop_by_civ.fill(0.0)
	for s: SettlementState in world.settlements:
		if s.civ_id >= 0 and s.civ_id < n_civs:
			pop_by_civ[s.civ_id] = pop_by_civ[s.civ_id] + s.population
	var war_by_civ: PackedByteArray = PackedByteArray()
	war_by_civ.resize(n_civs)
	war_by_civ.fill(0)
	for w: WarState in world.wars:
		if w.active:
			if w.attacker >= 0 and w.attacker < n_civs:
				war_by_civ[w.attacker] = 1
			if w.defender >= 0 and w.defender < n_civs:
				war_by_civ[w.defender] = 1
	for civ: CivilizationState in world.civs:
		if not civ.alive:
			continue
		var civ_pop: float = pop_by_civ[civ.id] if civ.id >= 0 and civ.id < n_civs else total_pop_cap(world, civ)
		if civ_pop <= 0.0:
			continue
		var at_war_hint: int = (1 if war_by_civ[civ.id] == 1 else 0) if civ.id >= 0 and civ.id < n_civs else -1
		_fill_civ_armies(world, civ, 0.10, at_war_hint)
		var armies: Array[ArmyState] = _civ_armies(world, civ.id)
		for army: ArmyState in armies:
			_ensure_commander(world, civ, army)
			var upkeep: float = army.upkeep_monthly()
			if civ.treasury >= upkeep:
				civ.treasury = maxf(0.0, civ.treasury - upkeep)
				army.supply = clampf(army.supply + 0.02, 0.0, 1.0)
				army.morale = clampf(army.morale + 0.004, 0.1, 0.97)
			else:
				# Unpaid soldiers grow hungry and desert.
				var paid: float = civ.treasury
				civ.treasury = 0.0
				var shortfall: float = 1.0 if upkeep <= 0.0 else (upkeep - paid) / upkeep
				army.supply = clampf(army.supply - 0.14 * shortfall, 0.0, 1.0)
				army.morale = clampf(army.morale - 0.045 * shortfall, 0.08, 0.97)
				if army.battle_id < 0 and army.strength > 4.0:
					var desert: float = army.strength * 0.035 * shortfall
					army.strength = maxf(0.0, army.strength - desert)
					_return_population(world, civ.id, desert * 0.6)
					army.losses_total += int(round(desert))


# ----------------------------- PATHFINDING ---------------------------------

static func move_cost(r: RegionState) -> float:
	if r == null:
		return 1.0
	return float(BIOME_MOVE.get(r.biome, 1.15))


static var _ast_size: int = -1
static var _ast_g: PackedFloat64Array = PackedFloat64Array()
static var _ast_f: PackedFloat64Array = PackedFloat64Array()
static var _ast_came: PackedInt32Array = PackedInt32Array()
static var _ast_state: PackedByteArray = PackedByteArray()
static var _ast_seq: PackedInt32Array = PackedInt32Array()
static var _h_f: Array[float] = []
static var _h_s: Array[int] = []
static var _h_n: Array[int] = []
static var _path_touched: Array[int] = []


static func find_path(world: WorldState, from_rid: int, to_rid: int) -> Array[int]:
	var out: Array[int] = []
	if from_rid < 0 or to_rid < 0:
		return out
	var regions: Array[RegionState] = world.regions
	var n: int = regions.size()
	if from_rid >= n or to_rid >= n:
		return out
	var a: RegionState = regions[from_rid]
	var b: RegionState = regions[to_rid]
	if a == null or b == null or not a.land or not b.land:
		return out
	if from_rid == to_rid:
		out.append(from_rid)
		return out
	var cache_key: int = from_rid * 100000 + to_rid
	if world._army_path_cache.has(cache_key):
		var cached: Array = world._army_path_cache[cache_key]
		for v: Variant in cached:
			out.append(int(v))
		return out
	# Array-backed A* with a binary heap ordered by (f, open insertion order).
	# The tie-break matches the old linear open-list scan exactly so every path,
	# and therefore every order and RNG draw, stays identical. Workspace arrays
	# are reused across searches and reset only for the nodes each search touched.
	if _ast_size != n:
		_ast_size = n
		_ast_g.resize(n)
		_ast_g.fill(99999.0)
		_ast_f.resize(n)
		_ast_f.fill(99999.0)
		_ast_came.resize(n)
		_ast_came.fill(-1)
		_ast_state.resize(n)
		_ast_state.fill(0)
		_ast_seq.resize(n)
		_ast_seq.fill(0)
	var g: PackedFloat64Array = _ast_g
	var f_arr: PackedFloat64Array = _ast_f
	var came: PackedInt32Array = _ast_came
	var state: PackedByteArray = _ast_state
	var seq_arr: PackedInt32Array = _ast_seq
	var touched: Array[int] = _path_touched
	touched.clear()
	var hf: Array[float] = _h_f
	var hs: Array[int] = _h_s
	var hn: Array[int] = _h_n
	hf.clear()
	hs.clear()
	hn.clear()
	var tx: float = float(b.x) + 0.5 * float(b.y & 1)
	var ty: float = float(b.y)
	var dx0: float = (float(a.x) + 0.5 * float(a.y & 1)) - tx
	var dy0: float = (float(a.y) - ty) * 0.8660254
	var h0: float = sqrt(dx0 * dx0 + dy0 * dy0)
	g[from_rid] = 0.0
	f_arr[from_rid] = h0
	came[from_rid] = -1
	state[from_rid] = 1
	seq_arr[from_rid] = 0
	touched.append(from_rid)
	var next_seq: int = 1
	hf.append(h0)
	hs.append(0)
	hn.append(from_rid)
	var result: Array[int] = []
	while not hn.is_empty():
		var cur: int = hn[0]
		var cur_f: float = hf[0]
		var cur_seq: int = hs[0]
		var last: int = hn.size() - 1
		if last > 0:
			var mf: float = hf[last]
			var ms: int = hs[last]
			var mn: int = hn[last]
			hf.pop_back()
			hs.pop_back()
			hn.pop_back()
			var i: int = 0
			var size: int = hn.size()
			while true:
				var left: int = i * 2 + 1
				if left >= size:
					break
				var right: int = left + 1
				var pick: int = left
				if right < size and (hf[right] < hf[left] or (hf[right] == hf[left] and hs[right] < hs[left])):
					pick = right
				if mf < hf[pick] or (mf == hf[pick] and ms <= hs[pick]):
					break
				hf[i] = hf[pick]
				hs[i] = hs[pick]
				hn[i] = hn[pick]
				i = pick
			hf[i] = mf
			hs[i] = ms
			hn[i] = mn
		else:
			hf.pop_back()
			hs.pop_back()
			hn.pop_back()
		if state[cur] != 1 or f_arr[cur] != cur_f or seq_arr[cur] != cur_seq:
			continue
		if cur == to_rid:
			var rev: Array[int] = []
			var node: int = cur
			while node != -1:
				rev.append(node)
				node = came[node]
			rev.reverse()
			world._army_path_cache[cache_key] = rev.duplicate()
			result = rev
			break
		state[cur] = 2
		var cur_cost: float = float(BIOME_MOVE.get(regions[cur].biome, 1.15))
		for nb: int in world.land_neighbors(cur):
			if state[nb] == 2:
				continue
			var nr: RegionState = regions[nb] if nb >= 0 and nb < n else null
			if nr == null:
				continue
			var step: float = (float(BIOME_MOVE.get(nr.biome, 1.15)) + cur_cost) * 0.5
			var tentative: float = g[cur] + step
			if tentative < g[nb]:
				if state[nb] == 0:
					touched.append(nb)
					state[nb] = 1
					seq_arr[nb] = next_seq
					next_seq += 1
				came[nb] = cur
				g[nb] = tentative
				var hdx: float = (float(nr.x) + 0.5 * float(nr.y & 1)) - tx
				var hdy: float = (float(nr.y) - ty) * 0.8660254
				var fn: float = tentative + sqrt(hdx * hdx + hdy * hdy)
				f_arr[nb] = fn
				var push_seq: int = seq_arr[nb]
				hf.append(fn)
				hs.append(push_seq)
				hn.append(nb)
				var pi: int = hf.size() - 1
				while pi > 0:
					var parent: int = (pi - 1) >> 1
					if hf[parent] < fn or (hf[parent] == fn and hs[parent] <= push_seq):
						break
					hf[pi] = hf[parent]
					hs[pi] = hs[parent]
					hn[pi] = hn[parent]
					pi = parent
				hf[pi] = fn
				hs[pi] = push_seq
				hn[pi] = nb
	for id: int in touched:
		g[id] = 99999.0
		f_arr[id] = 99999.0
		came[id] = -1
		state[id] = 0
		seq_arr[id] = 0
	touched.clear()
	hf.clear()
	hs.clear()
	hn.clear()
	return result


static func _set_path(world: WorldState, army: ArmyState, target_region: int) -> bool:
	var p: Array[int] = find_path(world, army.region_id, target_region)
	if p.size() < 1:
		army.path.clear()
		army.path_index = 0
		return false
	army.path = p
	army.path_index = 0
	army.move_progress = 0.0
	return true


static func _next_step(army: ArmyState) -> int:
	if army.path_index + 1 < army.path.size():
		return army.path[army.path_index + 1]
	return -1


static func set_army_target(world: WorldState, army: ArmyState, region_id: int, manual: bool = true) -> bool:
	if army == null or not army.active:
		return false
	var r: RegionState = world.region(region_id)
	if r == null or not r.land:
		return false
	army.target_region_id = region_id
	army.target_settlement_id = r.settlement_id
	army.manual_order = manual
	var ok: bool = _set_path(world, army, region_id)
	if ok and army.region_id != region_id:
		army.status = "march"
	elif ok:
		army.status = "idle"
		army.path.clear()
		army.path_index = 0
	return ok


# ----------------------------- MONTHLY STEP --------------------------------

static func monthly_step(world: WorldState) -> void:
	var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
	_ensure_world(world)
	if Prof.enabled: Prof.add("army.ensure", _pt); _pt = Time.get_ticks_usec() if Prof.enabled else 0
	_sync_armies(world)
	if Prof.enabled: Prof.add("army.sync", _pt); _pt = Time.get_ticks_usec() if Prof.enabled else 0
	_update_orders(world)
	if Prof.enabled: Prof.add("army.orders", _pt); _pt = Time.get_ticks_usec() if Prof.enabled else 0
	_move_armies(world)
	if Prof.enabled: Prof.add("army.move", _pt); _pt = Time.get_ticks_usec() if Prof.enabled else 0
	_resolve_battles(world)
	if Prof.enabled: Prof.add("army.battles", _pt); _pt = Time.get_ticks_usec() if Prof.enabled else 0
	_start_battles(world)
	if Prof.enabled: Prof.add("army.start_battles", _pt); _pt = Time.get_ticks_usec() if Prof.enabled else 0
	_resolve_sieges(world)
	if Prof.enabled: Prof.add("army.sieges", _pt); _pt = Time.get_ticks_usec() if Prof.enabled else 0
	_cleanup_armies(world)
	if Prof.enabled: Prof.add("army.cleanup", _pt)


static func _update_orders(world: WorldState) -> void:
	var war_by_civ: Dictionary = {}
	var war_pairs: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			if not war_by_civ.has(w.attacker):
				war_by_civ[w.attacker] = w
			if not war_by_civ.has(w.defender):
				war_by_civ[w.defender] = w
			war_pairs[mini(w.attacker, w.defender) * 1000 + maxi(w.attacker, w.defender)] = true
	var order_ctx: Dictionary = {
		"enemy_targets": {}, "own_armies": {}, "nearest_enemy": {}
	}
	for army: ArmyState in world.armies:
		if not army.active:
			continue
		var civ: CivilizationState = world.civ(army.civ_id)
		if civ == null or not civ.alive:
			army.active = false
			army.status = "disbanded"
			continue
		if army.battle_id >= 0:
			continue
		if army.manual_order:
			if army.target_region_id >= 0:
				var tr: RegionState = world.region(army.target_region_id)
				if tr == null or not tr.land:
					army.manual_order = false
					army.target_region_id = -1
				elif army.region_id == army.target_region_id:
					army.status = "idle"
					army.path.clear()
					army.path_index = 0
				elif army.path.is_empty():
					_set_path(world, army, army.target_region_id)
					army.status = "march"
			if army.manual_order:
				continue
		if army.status == "retreating":
			if army.region_id == army.home_region_id or army.path_index + 1 >= army.path.size():
				army.status = "idle"
				army.path.clear()
				army.path_index = 0
			continue
		var war: WarState = war_by_civ.get(civ.id)
		if war == null:
			if army.besieging_settlement_id >= 0:
				_lift_siege(world, army, true)
			army.target_region_id = -1
			army.target_settlement_id = -1
			if army.home_region_id >= 0 and army.region_id != army.home_region_id:
				if _set_path(world, army, army.home_region_id):
					army.status = "march"
			elif army.status == "march":
				army.status = "idle"
			continue
		# Keep an existing useful order if its target is still enemy-held.
		if army.target_region_id >= 0:
			var tr2: RegionState = world.region(army.target_region_id)
			if tr2 != null and tr2.owner >= 0 and _at_war_cached(civ.id, tr2.owner, war_pairs):
				if army.region_id == army.target_region_id:
					continue
				if army.path_index + 1 < army.path.size():
					continue
		_assign_war_orders(world, army, civ, war, order_ctx)


static func _nearest_enemy_for(world: WorldState, civ: CivilizationState, enemy_id: int) -> ArmyState:
	var nearest_enemy: ArmyState = null
	var nearest_d: int = 4
	var rr_cap: SettlementState = world.settlement(civ.capital_id)
	var cap_rid: int = rr_cap.region_id if rr_cap != null else -1
	for ea: ArmyState in world.armies:
		if not ea.active or ea.civ_id != enemy_id or ea.strength < 3.0:
			continue
		var rr: RegionState = world.region(ea.region_id)
		if rr == null or rr.owner != civ.id:
			continue
		var d: int = world.land_distance(ea.region_id, cap_rid, 8) if cap_rid >= 0 else -1
		if d >= 0 and d < nearest_d:
			nearest_d = d
			nearest_enemy = ea
	return nearest_enemy


static func _assign_war_orders(world: WorldState, army: ArmyState, civ: CivilizationState, war: WarState, order_ctx: Dictionary = {}) -> void:
	var enemy_id: int = war.defender if war.attacker == civ.id else war.attacker
	var enemy: CivilizationState = world.civ(enemy_id)
	if enemy == null or not enemy.alive:
		return
	var targets: Array[SettlementState] = []
	var use_cache: bool = not order_ctx.is_empty()
	if use_cache:
		var et: Dictionary = order_ctx["enemy_targets"]
		if et.has(enemy_id):
			targets = et[enemy_id]
		else:
			for s: SettlementState in world.settlements:
				if s.civ_id == enemy_id and s.population > 0.0:
					targets.append(s)
			if targets.is_empty():
				# No settlement left: march on enemy armies or their old capital.
				var cap0: SettlementState = world.settlement(enemy.capital_id)
				if cap0 != null:
					targets.append(cap0)
			et[enemy_id] = targets
	else:
		for s: SettlementState in world.settlements:
			if s.civ_id == enemy_id and s.population > 0.0:
				targets.append(s)
		if targets.is_empty():
			# No settlement left: march on enemy armies or their old capital.
			var cap: SettlementState = world.settlement(enemy.capital_id)
			if cap != null:
				targets.append(cap)
	if targets.is_empty():
		return
	# Pick the nearest enemy settlement, with a small garrison preference and
	# army rotation so several armies do not all sit on one road.
	var own_armies: Array[ArmyState] = []
	if use_cache:
		var oa_cache: Dictionary = order_ctx["own_armies"]
		if oa_cache.has(civ.id):
			own_armies = oa_cache[civ.id]
		else:
			own_armies = _civ_armies(world, civ.id)
			own_armies.sort_custom(func(a: ArmyState, b: ArmyState) -> bool: return a.id < b.id)
			oa_cache[civ.id] = own_armies
	else:
		own_armies = _civ_armies(world, civ.id)
		own_armies.sort_custom(func(a: ArmyState, b: ArmyState) -> bool: return a.id < b.id)
	var slot: int = 0
	for i: int in range(own_armies.size()):
		if own_armies[i].id == army.id:
			slot = i
			break
	var scored: Array = []
	var from_rid: int = army.region_id
	for s2: SettlementState in targets:
		var pkey: int = from_rid * 1000000 + s2.region_id
		var cached_cost: float = float(world._army_order_cost_cache.get(pkey, -2.0))
		var path_cost: float = 0.0
		if cached_cost != -2.0:
			if cached_cost < 0.0:
				continue
			path_cost = cached_cost
		else:
			var p: Array[int] = find_path(world, from_rid, s2.region_id)
			if p.is_empty():
				world._army_order_cost_cache[pkey] = -1.0
				continue
			var sum_cost: float = 0.0
			for rid: int in p:
				var pr: RegionState = world.region(rid)
				if pr != null:
					sum_cost += float(BIOME_MOVE.get(pr.biome, 1.15))
				else:
					sum_cost += 1.0
			path_cost = sum_cost
			world._army_order_cost_cache[pkey] = path_cost
		var cost: float = path_cost
		cost += clampf(s2.population / 400.0, 0.0, 4.0)
		if s2.id == enemy.capital_id:
			cost -= 0.8
		scored.append([cost, s2])
	if scored.is_empty():
		return
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var chosen: SettlementState = scored[slot % scored.size()][1]
	# If an enemy army is camped in our own land nearby, intercept it.
	if war.warscore < 15.0 or (war.attacker == civ.id and war.warscore < 0.0) or (war.defender == civ.id and war.warscore > 0.0):
		var nearest_enemy: ArmyState = null
		if use_cache:
			var ne_cache: Dictionary = order_ctx["nearest_enemy"]
			var nkey: int = civ.id * 1000000 + enemy_id
			if ne_cache.has(nkey):
				nearest_enemy = ne_cache[nkey]
			else:
				nearest_enemy = _nearest_enemy_for(world, civ, enemy_id)
				ne_cache[nkey] = nearest_enemy
		else:
			nearest_enemy = _nearest_enemy_for(world, civ, enemy_id)
		if nearest_enemy != null:
			army.target_settlement_id = -1
			army.target_region_id = nearest_enemy.region_id
			if army.region_id == nearest_enemy.region_id:
				army.status = "idle"
				army.path.clear()
				army.path_index = 0
			elif _set_path(world, army, nearest_enemy.region_id):
				army.status = "march"
			return
	army.target_settlement_id = chosen.id
	army.target_region_id = chosen.region_id
	if army.region_id == chosen.region_id:
		army.status = "idle"
		army.path.clear()
		army.path_index = 0
		army.move_progress = 0.0
	elif _set_path(world, army, chosen.region_id):
		army.status = "march"


static func _move_armies(world: WorldState) -> void:
	var war_pairs: Dictionary = {}
	var war_civs: PackedByteArray = PackedByteArray()
	var n_civs: int = world.civs.size()
	war_civs.resize(n_civs)
	war_civs.fill(0)
	for w: WarState in world.wars:
		if w.active:
			war_pairs[mini(w.attacker, w.defender) * 1000 + maxi(w.attacker, w.defender)] = true
			if w.attacker >= 0 and w.attacker < n_civs:
				war_civs[w.attacker] = 1
			if w.defender >= 0 and w.defender < n_civs:
				war_civs[w.defender] = 1
	for army: ArmyState in world.armies:
		if not army.active or army.battle_id >= 0 or army.status == "siege" or army.status == "idle":
			if not army.active:
				continue
			if army.status == "siege":
				continue
			_recover_idle(world, army)
			continue
		if army.status != "march" and army.status != "retreating":
			continue
		var civ: CivilizationState = world.civ(army.civ_id)
		if civ == null or not civ.alive:
			continue
		var step_rid: int = _next_step(army)
		if step_rid < 0 or army.region_id == army.target_region_id:
			army.status = "idle"
			army.path.clear()
			army.path_index = 0
			_recover_idle(world, army)
			continue
		var nr: RegionState = world.region(step_rid)
		if nr == null or not nr.land:
			if army.target_region_id >= 0:
				_set_path(world, army, army.target_region_id)
			continue
		var speed: float = 1.0
		var cmd: NotablePerson = commander_of(world, army)
		if cmd != null:
			speed += maxf(0.0, cmd.skill("martial") - 0.5) * 0.25
			if cmd.traits.has("cautious"):
				speed -= 0.05
			elif cmd.traits.has("reckless"):
				speed += 0.1
		army.move_progress += speed
		var cost: float = move_cost(nr)
		if army.move_progress >= cost - 0.001:
			army.move_progress = maxf(0.0, army.move_progress - cost)
			army.region_id = step_rid
			army.path_index += 1
			if army.region_id == army.target_region_id or army.status == "retreating":
				if army.status == "march":
					army.status = "idle"
				army.path.clear()
				army.path_index = 0
				army.move_progress = 0.0
		var march_hint: int = 1 if civ.id >= 0 and civ.id < n_civs and war_civs[civ.id] != 0 else 0
		_march_attrition(world, army, civ, march_hint)
		if not army.active:
			continue
		# Besieging armies pause on an enemy settlement instead of walking past.
		if army.status == "march" and army.battle_id < 0:
			var rr: RegionState = world.region(army.region_id)
			if rr != null and rr.settlement_id >= 0:
				var es: SettlementState = world.settlement(rr.settlement_id)
				if es != null and es.civ_id != civ.id and _at_war_cached(civ.id, es.civ_id, war_pairs):
					if army.target_settlement_id == es.id or army.target_region_id == army.region_id:
						army.status = "idle"
						army.path.clear()
						army.path_index = 0


static func _recover_idle(world: WorldState, army: ArmyState) -> void:
	if army.besieging_settlement_id >= 0 or army.battle_id >= 0:
		return
	var rr: RegionState = world.region(army.region_id)
	if rr == null:
		return
	if rr.owner == army.civ_id:
		army.supply = clampf(army.supply + 0.09, 0.0, 1.0)
		army.morale = clampf(army.morale + 0.006, 0.08, 0.95)


static func _march_attrition(world: WorldState, army: ArmyState, civ: CivilizationState, at_war_hint: int = -1) -> void:
	var rr: RegionState = world.region(army.region_id)
	if rr == null:
		return
	var terrain_mul: float = move_cost(rr)
	var dist: int = world.land_distance(army.home_region_id, army.region_id, 60)
	if dist < 0:
		dist = 8
	var friendly: bool = rr.owner == civ.id
	if friendly:
		army.supply = clampf(army.supply + 0.1, 0.0, 1.0)
	else:
		army.supply = clampf(army.supply - 0.055, 0.0, 1.0)
	var at_war: bool = (at_war_hint == 1) if at_war_hint >= 0 else ConflictSim.civ_at_war(world, civ.id)
	var base: float = 0.009 if at_war or army.status == "retreating" else 0.0035
	var rate: float = base * terrain_mul
	if dist > 7:
		rate += 0.01 + float(dist - 7) * 0.0015
	if army.supply < 0.45:
		rate += (0.45 - army.supply) * 0.055
		army.morale = clampf(army.morale - 0.008, 0.06, 0.97)
	if army.status == "retreating":
		rate *= 1.8
	rate = clampf(rate, 0.0, 0.085)
	var losses: float = army.strength * rate
	if losses >= 0.5:
		army.attrition_total += int(round(losses))
		_apply_losses(world, army, losses)


# ----------------------------- BATTLES -------------------------------------

static func _start_battles(world: WorldState) -> void:
	var by_region: Dictionary = {}
	for army: ArmyState in world.armies:
		if not army.active or army.strength < 1.0 or army.battle_id >= 0:
			continue
		if world.tick_count < army.no_fight_until:
			continue
		var civ: CivilizationState = world.civ(army.civ_id)
		if civ == null or not civ.alive:
			continue
		if not by_region.has(army.region_id):
			by_region[army.region_id] = []
		by_region[army.region_id].append(army)
	for rid: Variant in by_region:
		var group: Array = by_region[rid]
		if group.size() < 2:
			continue
		group.sort_custom(func(a: ArmyState, b: ArmyState) -> bool: return a.strength > b.strength)
		for i: int in range(group.size()):
			var a1: ArmyState = group[i]
			if a1.battle_id >= 0 or not a1.active:
				continue
			for j: int in range(i + 1, group.size()):
				var a2: ArmyState = group[j]
				if a2.battle_id >= 0 or not a2.active:
					continue
				if a1.civ_id == a2.civ_id:
					continue
				if not _at_war(world, a1.civ_id, a2.civ_id):
					continue
				var war: WarState = _war_between(world, a1.civ_id, a2.civ_id)
				if war == null:
					continue
				_start_battle(world, war, a1, a2, int(rid))
				break


static func _start_battle(world: WorldState, war: WarState, a1: ArmyState, a2: ArmyState, rid: int) -> BattleState:
	var att: ArmyState = a1
	var def: ArmyState = a2
	if a1.civ_id != war.attacker and a2.civ_id == war.attacker:
		att = a2
		def = a1
	var b: BattleState = BattleState.new()
	b.id = world.next_battle_id
	world.next_battle_id += 1
	b.war_id = war.id
	b.region_id = rid
	b.attacker_civ = att.civ_id
	b.defender_civ = def.civ_id
	b.attacker_army = att.id
	b.defender_army = def.id
	b.is_civil_war = war.is_civil_war
	b.start_year = world.year
	b.start_month = world.month
	b.attacker_start = att.strength
	b.defender_start = def.strength
	b.attacker_morale = att.morale
	b.defender_morale = def.morale
	var rr: RegionState = world.region(rid)
	b.terrain = rr.biome_display() if rr != null else "Open ground"
	b.fort_bonus = _fort_bonus(world, rr)
	b.status = "active"
	world.battles.append(b)
	war.battles += 1
	war.last_year = world.year
	for arm: ArmyState in [att, def]:
		arm.battle_id = b.id
		arm.status = "fighting"
		arm.path.clear()
		arm.path_index = 0
		arm.move_progress = 0.0
		if arm.besieging_settlement_id >= 0:
			# A relief army breaks the siege lines; the siege must be rebuilt.
			arm.siege_progress = maxf(0.0, arm.siege_progress - 30.0)
			arm.besieging_settlement_id = -1
	return b


static func _army_power(world: WorldState, army: ArmyState, civ: CivilizationState, b: BattleState, side_attacker: bool, rng: RandomNumberGenerator) -> float:
	if army == null or civ == null:
		return 0.1
	var cmd: NotablePerson = commander_of(world, army)
	var cmd_mult: float = 0.82
	if cmd != null:
		cmd_mult += cmd.skill("martial") * 0.32
		cmd_mult += (float(cmd.personality.get("ambition", 0.5)) - 0.5) * 0.06
		if cmd.traits.has("martial"):
			cmd_mult += 0.09
		if cmd.traits.has("cautious"):
			cmd_mult += 0.04 if not side_attacker else -0.02
		if cmd.traits.has("reckless"):
			cmd_mult += 0.08 if side_attacker else -0.04
		if cmd.traits.has("ambitious"):
			cmd_mult += 0.03
	var tech_mult: float = 1.0 + minf(0.34, float(civ.techs.size()) * 0.014)
	var morale_mult: float = 0.5 + army.morale * 0.62
	var supply_mult: float = 0.72 + army.supply * 0.3
	var rr: RegionState = world.region(b.region_id)
	var terrain_mult: float = 1.0
	if rr != null:
		var owner_side_here: bool = (side_attacker and rr.owner == b.attacker_civ) or ((not side_attacker) and rr.owner == b.defender_civ)
		if owner_side_here:
			terrain_mult += (_terrain_defense(rr) - 1.0) + b.fort_bonus
		elif rr.owner >= 0 and rr.owner != civ.id:
			terrain_mult -= 0.05 if rr.biome in ["mountains", "hills", "temperate_forest", "tropical_rainforest", "wetland"] else 0.0
	var stability: float = 0.78 + civ.stability * 0.25
	var quality: float = StatecraftSim.army_quality(civ)
	var power: float = army.strength * cmd_mult * tech_mult * morale_mult * supply_mult * terrain_mult * stability * quality * rng.randf_range(0.86, 1.14)
	return maxf(0.1, power)


static func _resolve_battles(world: WorldState) -> void:
	for b: BattleState in world.battles:
		if b.status != "active":
			continue
		var war: WarState = world.war(b.war_id)
		if war == null or not war.active:
			_abort_battle(world, b, "The battle ended when the war stopped.")
			continue
		var att: ArmyState = world.army(b.attacker_army)
		var def: ArmyState = world.army(b.defender_army)
		var att_civ: CivilizationState = world.civ(b.attacker_civ)
		var def_civ: CivilizationState = world.civ(b.defender_civ)
		if att == null or def == null or att_civ == null or def_civ == null:
			_abort_battle(world, b, "The armies scattered.")
			continue
		if not att.active or att.strength <= 0.6 or not def.active or def.strength <= 0.6:
			var w_id: int = b.defender_civ if (att == null or not att.active or att.strength <= 0.6) else b.attacker_civ
			_finish_battle(world, b, war, w_id)
			continue
		att.morale = b.attacker_morale
		def.morale = b.defender_morale
		var rng: RandomNumberGenerator = world.rng("battle")
		var p_att: float = _army_power(world, att, att_civ, b, true, rng)
		var p_def: float = _army_power(world, def, def_civ, b, false, rng)
		var share: float = p_att / maxf(p_att + p_def, 0.01)
		var dmg_to_def: float = def.strength * (0.02 + share * 0.055) * rng.randf_range(0.85, 1.15)
		var dmg_to_att: float = att.strength * (0.02 + (1.0 - share) * 0.055) * rng.randf_range(0.85, 1.15)
		dmg_to_def = minf(dmg_to_def, def.strength * 0.2)
		dmg_to_att = minf(dmg_to_att, att.strength * 0.2)
		_apply_losses(world, def, dmg_to_def)
		_apply_losses(world, att, dmg_to_att)
		b.losses_att += int(round(dmg_to_att))
		b.losses_def += int(round(dmg_to_def))
		att.kills_total += int(round(dmg_to_def))
		def.kills_total += int(round(dmg_to_att))
		# Morale swings with the round: the side getting the worse of it wavers.
		if share >= 0.5:
			b.defender_morale = clampf(b.defender_morale - (0.14 + (share - 0.5) * 0.22), 0.02, 1.0)
			b.attacker_morale = clampf(b.attacker_morale - 0.045, 0.05, 1.0)
		else:
			b.attacker_morale = clampf(b.attacker_morale - (0.14 + (0.5 - share) * 0.22), 0.02, 1.0)
			b.defender_morale = clampf(b.defender_morale - 0.045, 0.05, 1.0)
		b.rounds += 1
		if att.active:
			att.morale = b.attacker_morale
		if def.active:
			def.morale = b.defender_morale
		var att_broken: bool = not att.active or att.strength <= maxf(1.0, b.attacker_start * 0.11) or b.attacker_morale <= 0.16
		var def_broken: bool = not def.active or def.strength <= maxf(1.0, b.defender_start * 0.11) or b.defender_morale <= 0.16
		if att_broken or def_broken or b.rounds >= 4:
			var winner_id: int = b.attacker_civ
			if att_broken and not def_broken:
				winner_id = b.defender_civ
			elif def_broken and not att_broken:
				winner_id = b.attacker_civ
			else:
				var att_score: float = att.strength * maxf(att.morale, 0.05)
				var def_score: float = def.strength * maxf(def.morale, 0.05)
				winner_id = b.attacker_civ if att_score >= def_score else b.defender_civ
			if not att.active and not def.active:
				winner_id = b.defender_civ if att.strength <= def.strength else b.attacker_civ
			_finish_battle(world, b, war, winner_id)


static func _abort_battle(world: WorldState, b: BattleState, why: String) -> void:
	if b.status != "active":
		return
	b.status = "ended"
	b.end_year = world.year
	b.end_month = world.month
	b.summary = why
	for aid: int in [b.attacker_army, b.defender_army]:
		var a: ArmyState = world.army(aid)
		if a != null and a.battle_id == b.id:
			a.battle_id = -1
			a.status = "idle"
			a.no_fight_until = world.tick_count + 1


static func _finish_battle(world: WorldState, b: BattleState, war: WarState, winner_civ_id: int) -> void:
	if b.status != "active":
		return
	var loser_civ_id: int = b.defender_civ if winner_civ_id == b.attacker_civ else b.attacker_civ
	b.winner_civ = winner_civ_id
	b.loser_civ = loser_civ_id
	b.status = "attacker_won" if winner_civ_id == b.attacker_civ else "defender_won"
	b.end_year = world.year
	b.end_month = world.month
	var winner: CivilizationState = world.civ(winner_civ_id)
	var loser: CivilizationState = world.civ(loser_civ_id)
	var att: ArmyState = world.army(b.attacker_army)
	var def: ArmyState = world.army(b.defender_army)
	var win_army: ArmyState = att if winner_civ_id == b.attacker_civ else def
	var lose_army: ArmyState = def if winner_civ_id == b.attacker_civ else att
	var place: String = b.place_name(world)
	var att_win: bool = winner_civ_id == b.attacker_civ
	var total_losses: int = b.losses_att + b.losses_def
	# War score and exhaustion from the real battle outcome.
	var delta: float = clampf(5.0 + 10.0 * (float(b.losses_def) / maxf(1.0, float(total_losses))), 4.0, 16.0)
	if att_win:
		war.warscore = clampf(war.warscore + delta, -100.0, 100.0)
		war.exhaustion_def = clampf(war.exhaustion_def + 0.035, 0.0, 1.2)
		war.exhaustion_att = clampf(war.exhaustion_att + 0.015, 0.0, 1.2)
	else:
		war.warscore = clampf(war.warscore - delta, -100.0, 100.0)
		war.exhaustion_att = clampf(war.exhaustion_att + 0.035, 0.0, 1.2)
		war.exhaustion_def = clampf(war.exhaustion_def + 0.015, 0.0, 1.2)
	war.casualties_att += b.losses_att
	war.casualties_def += b.losses_def
	war.last_year = world.year
	if win_army != null:
		win_army.battles_fought += 1
	if lose_army != null:
		lose_army.battles_fought += 1
	# Winner and loser aftermath.
	if win_army != null and win_army.active:
		win_army.battle_id = -1
		win_army.status = "idle"
		win_army.morale = clampf(win_army.morale + 0.06, 0.1, 0.98)
		win_army.no_fight_until = world.tick_count + 1
		win_army.path.clear()
		win_army.path_index = 0
		win_army.move_progress = 0.0
	if lose_army != null:
		lose_army.battle_id = -1
		if lose_army.active and lose_army.strength > 0.8:
			lose_army.status = "retreating"
			lose_army.morale = clampf(lose_army.morale - 0.12, 0.05, 0.9)
			lose_army.supply = clampf(lose_army.supply - 0.15, 0.0, 1.0)
			lose_army.no_fight_until = world.tick_count + 2
			var dest: int = -1
			if lose_army.home_region_id >= 0:
				var cached: Array = world._army_path_cache.get(lose_army.region_id * 100000 + lose_army.home_region_id, [])
				if not cached.is_empty() or world.region(lose_army.home_region_id) != null:
					var test_path: Array[int] = find_path(world, lose_army.region_id, lose_army.home_region_id)
					if not test_path.is_empty():
						dest = lose_army.home_region_id
			if dest < 0 and loser != null:
				for rid: int in world.land_neighbors(lose_army.region_id):
					var rr: RegionState = world.region(rid)
					if rr != null and rr.owner == loser.id:
						dest = rid
						break
			if dest >= 0 and dest != lose_army.region_id:
				_set_path(world, lose_army, dest)
			else:
				lose_army.path.clear()
				lose_army.path_index = 0
	# Small civilian toll in the district where the battle was fought.
	_battle_civilian_loss(world, b)
	var winner_name: String = winner.name if winner != null else "Unknown"
	var loser_name: String = loser.name if loser != null else "Unknown"
	var title: String = "Battle of %s: %s victorious" % [place, winner_name]
	var text: String = "Armies of %s and %s clashed at %s (%s). %s held the field after %d round(s), with %d casualties on the attacker's side and %d on the defender's. The war effort of %s falters; %s gains the upper hand." % [
		winner_name, loser_name, place, b.terrain, winner_name, maxi(1, b.rounds), b.losses_att, b.losses_def, loser_name, winner_name
	]
	var causes: Array[String] = []
	if winner != null and loser != null:
		causes.append("%s's %s met %s's %s at %s." % [winner.name, win_army.display_name() if win_army != null else "army", loser.name, lose_army.display_name() if lose_army != null else "army", place])
	causes.append("Terrain and fortifications favoured the defence at %s (%s; %s)." % [place, b.terrain, "fortified" if b.fort_bonus > 0.02 else "open"])
	var eid: int = world.record_event("war", title, text, 3, {
		"civ_ids": [b.attacker_civ, b.defender_civ], "settlement_id": _region_settlement(world, b.region_id),
		"region_id": b.region_id, "location": place, "causes": causes,
		"cause_ids": ConflictSim._war_cause_ids(world, war),
		"immediate": "%s's army retreats in disorder. %s controls the battlefield." % [loser_name, winner_name],
		"icon": "sword"
	})
	b.end_event_id = eid
	var summary: String = "Year %d — Battle of %s: %s defeated %s (%d losses)." % [world.year, place, winner_name, loser_name, total_losses]
	b.summary = summary
	war.turning_points.append(summary)
	if war.turning_points.size() > 20:
		war.turning_points.pop_front()
	if winner != null:
		winner.prestige += 2.5
		if winner.ruler != null:
			winner.ruler.add_history("Year %d — Victory at the Battle of %s." % [world.year, place])
	if loser != null:
		loser.stability = clampf(loser.stability - 0.015, 0.0, 1.0)


static func _region_settlement(world: WorldState, rid: int) -> int:
	var r: RegionState = world.region(rid)
	return r.settlement_id if r != null else -1


static func _battle_civilian_loss(world: WorldState, b: BattleState) -> void:
	var r: RegionState = world.region(b.region_id)
	if r == null or r.settlement_id < 0:
		return
	var s: SettlementState = world.settlement(r.settlement_id)
	if s == null or s.population <= 12.0:
		return
	var total_losses: int = b.losses_att + b.losses_def
	var kills: float = minf(s.population * 0.008, float(total_losses) * 0.02 + 0.2)
	if kills <= 0.0:
		return
	var share: float = kills / maxf(s.population, 1.0)
	for cohort: String in ["children", "adults", "elders"]:
		s.cohorts[cohort] = maxf(0.0, float(s.cohorts.get(cohort, 0.0)) * (1.0 - share))
	s.population = maxf(0.0, s.population - kills)


static func _apply_losses(world: WorldState, army: ArmyState, losses: float) -> void:
	if army == null or not army.active or losses <= 0.0:
		return
	var real: float = minf(losses, army.strength)
	army.strength = maxf(0.0, army.strength - real)
	army.losses_total += int(round(real))
	if army.strength < 0.8:
		army.active = false
		army.strength = 0.0
		army.status = "destroyed"
		if army.besieging_settlement_id >= 0:
			army.besieging_settlement_id = -1
			army.siege_progress = 0.0


# ----------------------------- SIEGES --------------------------------------

static func _resolve_sieges(world: WorldState) -> void:
	for army: ArmyState in world.armies:
		# An explicit Hold Position order (manual order with no siege target and
		# the army already in its ordered district) keeps the army in quarters:
		# without this check it would silently rejoin the siege of an enemy
		# settlement in the same district on the next month.
		if army.active and army.manual_order and army.target_region_id == army.region_id and army.target_settlement_id < 0 and army.battle_id < 0 and army.status != "retreating":
			if army.besieging_settlement_id >= 0:
				_lift_siege(world, army, false)
			continue
		if not army.active or army.battle_id >= 0 or army.status == "retreating" or army.manual_order and army.target_region_id >= 0 and army.target_region_id != army.region_id:
			# A besieging army that got new orders abandons the siege.
			if army.active and army.besieging_settlement_id >= 0 and (army.battle_id >= 0 or army.status == "retreating" or (army.manual_order and army.target_region_id != army.region_id)):
				_lift_siege(world, army, true)
			continue
		var civ: CivilizationState = world.civ(army.civ_id)
		if civ == null or not civ.alive:
			continue
		var rr: RegionState = world.region(army.region_id)
		var enemy_s: SettlementState = null
		if rr != null and rr.settlement_id >= 0:
			var es: SettlementState = world.settlement(rr.settlement_id)
			if es != null and es.civ_id != civ.id and _at_war(world, civ.id, es.civ_id) and es.population > 0.0:
				enemy_s = es
		if enemy_s == null:
			if army.besieging_settlement_id >= 0:
				_lift_siege(world, army, true)
			continue
		var war: WarState = _war_between(world, civ.id, enemy_s.civ_id)
		if war == null:
			continue
		# Start or join the siege.
		if army.besieging_settlement_id != enemy_s.id:
			army.besieging_settlement_id = enemy_s.id
			army.siege_progress = 0.0
			army.siege_started_year = world.year
			army.siege_started_month = world.month
		army.status = "siege"
		army.supply = clampf(army.supply - 0.03, 0.0, 1.0)
		army.morale = clampf(army.morale - 0.006, 0.05, 0.97)
		# If morale or supply collapses, the siege fails and the army withdraws.
		if army.morale <= 0.17 or army.supply <= 0.06:
			_lift_siege(world, army, true)
			army.status = "retreating"
			army.no_fight_until = world.tick_count + 2
			if army.home_region_id >= 0:
				_set_path(world, army, army.home_region_id)
			continue
		# All besiegers in the district press the same works.
		var siege_power: float = 0.0
		for other: ArmyState in world.armies:
			if other.active and other.civ_id == civ.id and other.region_id == army.region_id and other.besieging_settlement_id == enemy_s.id and other.battle_id < 0:
				siege_power += other.strength * maxf(0.3, other.morale) * (0.72 + 0.28 * other.supply)
		if army.id != _lead_besieger(world, civ.id, army.region_id, enemy_s.id):
			continue
		var fort: float = _fort_bonus(world, rr)
		var defense: float = enemy_s.population * 0.035 + 26.0 + fort * 220.0
		var rate: float = 100.0 * (siege_power / maxf(0.01, siege_power + defense * 2.2)) / 2.4
		rate = clampf(rate, 2.5, 42.0)
		army.siege_progress = clampf(army.siege_progress + rate, 0.0, 100.0)
		# Share the progress value with the other besiegers for UI consistency.
		for other2: ArmyState in world.armies:
			if other2.active and other2.civ_id == civ.id and other2.region_id == army.region_id and other2.besieging_settlement_id == enemy_s.id:
				other2.siege_progress = army.siege_progress
		if army.siege_progress >= 100.0:
			capture_settlement(world, army, war, enemy_s)


static func _lead_besieger(world: WorldState, cid: int, rid: int, sid: int) -> int:
	var best_id: int = -1
	var best_str: float = -1.0
	for a: ArmyState in world.armies:
		if a.active and a.civ_id == cid and a.region_id == rid and a.besieging_settlement_id == sid and a.strength > best_str:
			best_str = a.strength
			best_id = a.id
	return best_id


static func _lift_siege(world: WorldState, army: ArmyState, failed: bool) -> void:
	var sid: int = army.besieging_settlement_id
	var progress: float = army.siege_progress
	army.besieging_settlement_id = -1
	army.siege_progress = 0.0
	if army.status == "siege":
		army.status = "idle"
	if failed and sid >= 0 and progress >= 18.0:
		var s: SettlementState = world.settlement(sid)
		if s != null:
			var civ: CivilizationState = world.civ(army.civ_id)
			world.record_event("war", "Siege of %s lifted" % s.name,
				"The siege of %s by %s has failed after %d%% of the works were completed. Supply lines and morale could not sustain the effort." % [s.name, civ.name if civ != null else "the besiegers", int(round(progress))],
				2, {"civ_ids": [army.civ_id, s.civ_id], "settlement_id": s.id, "region_id": s.region_id,
					"location": s.name, "causes": ["The besieging army withdrew before the walls could be breached."],
					"immediate": "The garrison holds the town. The besiegers fall back to regroup.", "icon": "shield"})


static func capture_settlement(world: WorldState, army: ArmyState, war: WarState, s: SettlementState) -> bool:
	if s == null or war == null or not war.active:
		return false
	var captor: CivilizationState = world.civ(army.civ_id)
	var old_owner_id: int = s.civ_id
	var loser: CivilizationState = world.civ(old_owner_id)
	if captor == null or loser == null or captor.id == loser.id:
		return false
	var rid: int = s.region_id
	var region_name: String = s.name
	world.set_region_owner(rid, captor.id, true)
	var r: RegionState = world.region(rid)
	if r != null:
		r.occupied_from = old_owner_id
		r.occupied_year = world.year
	s.civ_id = captor.id
	s.satisfaction = clampf(s.satisfaction - 0.08, 0.0, 1.0)
	s.unrest = clampf(s.unrest + 0.12, 0.0, 1.0)
	s.add_history("Year %d — Captured by %s." % [world.year, captor.name])
	var loot: float = loser.treasury * 0.12
	loser.treasury = maxf(0.0, loser.treasury - loot)
	captor.treasury += loot
	world.rebuild_civ_settlement_lists()
	if s.id == loser.capital_id:
		var new_cap: int = -1
		for sid: int in loser.settlement_ids:
			var ns: SettlementState = world.settlement(sid)
			if ns != null and ns.civ_id == loser.id and ns.population > 0.0:
				new_cap = sid
				break
		loser.capital_id = new_cap
	# War score for the capture.
	if war.attacker == captor.id:
		war.warscore = clampf(war.warscore + 22.0, -100.0, 100.0)
		war.att_seized += 1
	else:
		war.warscore = clampf(war.warscore - 22.0, -100.0, 100.0)
		war.def_seized += 1
	war.last_year = world.year
	army.morale = clampf(army.morale + 0.08, 0.08, 0.98)
	army.supply = clampf(army.supply + 0.15, 0.0, 1.0)
	captor.prestige += 4.0
	var siege_months: int = maxi(1, (world.year - army.siege_started_year) * 12 + (world.month - army.siege_started_month) + 1)
	if army.siege_started_year < 0:
		siege_months = 1
	for a: ArmyState in world.armies:
		if a.active and a.besieging_settlement_id == s.id:
			a.besieging_settlement_id = -1
			a.siege_progress = 0.0
			a.status = "idle"
			if a.target_settlement_id == s.id:
				a.target_settlement_id = -1
				a.target_region_id = -1
				a.manual_order = false
			a.path.clear()
			a.path_index = 0
	var title: String = "%s captures %s" % [captor.name, s.name]
	var text: String = "After a siege of %d month(s), armies of %s have taken %s from %s. War score now stands at %s for %s." % [siege_months, captor.name, s.name, loser.name, ("+" if war.warscore >= 0.0 else "") + str(int(round(war.warscore))), war.attacker_name(world)]
	var eid: int = world.record_event("war", title, text, 3, {
		"civ_ids": [captor.id, loser.id], "settlement_id": s.id, "region_id": rid,
		"location": region_name, "causes": ["%s's army broke the siege after %d month(s)." % [captor.name, siege_months]],
		"cause_ids": ConflictSim._war_cause_ids(world, war),
		"immediate": "The district is occupied by %s. Its people, buildings and treasury pass to the victor." % captor.name,
		"icon": "flag"
	})
	war.turning_points.append("Year %d — %s captured by %s." % [world.year, s.name, captor.name])
	if war.turning_points.size() > 20:
		war.turning_points.pop_front()
	if captor.ruler != null:
		captor.ruler.add_history("Year %d — %s captured %s." % [world.year, captor.name, s.name])
	# Collapse if this was the loser's last settlement.
	var loser_still: bool = false
	for s2: SettlementState in world.settlements:
		if s2.civ_id == loser.id and s2.population > 0.0:
			loser_still = true
			break
	if not loser_still:
		ConflictSim._eliminate_civ(world, loser, captor, war, eid)
	return true


static func on_war_ended(world: WorldState, war: WarState) -> void:
	for b: BattleState in world.battles:
		if b.status == "active" and b.war_id == war.id:
			_abort_battle(world, b, "The battle ended when peace was signed.")
	for a: ArmyState in world.armies:
		if not a.active or (a.civ_id != war.attacker and a.civ_id != war.defender):
			continue
		if a.besieging_settlement_id >= 0:
			_lift_siege(world, a, true)
		a.manual_order = false
		a.target_region_id = -1
		a.target_settlement_id = -1
		a.path.clear()
		a.path_index = 0
		a.move_progress = 0.0
		if a.status == "march" or a.status == "siege":
			a.status = "idle"
	# Occupation marks last only while the war that made them is active.
	for r: RegionState in world.regions:
		if r.occupied_from >= 0 and (r.owner == war.attacker or r.owner == war.defender or r.occupied_from == war.attacker or r.occupied_from == war.defender):
			r.occupied_from = -1
			r.occupied_year = -1


static func _cleanup_armies(world: WorldState) -> void:
	var active_kept: Array[ArmyState] = []
	var inactive: Array[ArmyState] = []
	for a: ArmyState in world.armies:
		if a.active:
			active_kept.append(a)
		else:
			inactive.append(a)
	var kept: Array[ArmyState] = []
	kept.append_array(active_kept)
	if inactive.size() > 80:
		inactive = inactive.slice(inactive.size() - 80)
	kept.append_array(inactive)
	world.armies = kept
	# Trim very old ended battles to keep saves small; active ones always stay.
	if world.battles.size() > 140:
		var keep_b: Array[BattleState] = []
		for b: BattleState in world.battles:
			if b.status == "active":
				keep_b.append(b)
		var ended: Array[BattleState] = []
		for b2: BattleState in world.battles:
			if b2.status != "active":
				ended.append(b2)
		if ended.size() > 80:
			ended = ended.slice(ended.size() - 80)
		keep_b.append_array(ended)
		keep_b.sort_custom(func(x: BattleState, y: BattleState) -> bool: return x.id < y.id)
		world.battles = keep_b


static func disband_army_internal(world: WorldState, army: ArmyState, return_pop: bool = true) -> void:
	if army == null or not army.active:
		return
	if army.besieging_settlement_id >= 0:
		_lift_siege(world, army, false)
	if return_pop and army.strength > 0.0:
		_return_population(world, army.civ_id, army.strength)
	army.strength = 0.0
	army.active = false
	army.status = "disbanded"
	army.battle_id = -1
	army.path.clear()
	army.path_index = 0
	army.manual_order = false
