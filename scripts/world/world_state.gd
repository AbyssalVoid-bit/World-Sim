class_name WorldState
extends RefCounted
## The complete simulation state. Contains no visual nodes, so it runs just as
## well headless as it does behind the map.

const SAVE_VERSION: int = 1
const SIM_VERSION: int = 1
const DEFAULT_SETTINGS: Dictionary = {
	"width": 40, "height": 25, "land_fraction": 0.44, "civ_count": 6,
	"size": "standard", "mode": "steward", "player_civ_id": -1, "volatility": 1.0
}

var save_version: int = SAVE_VERSION
var sim_version: int = SIM_VERSION
var seed_value: int = 1
var world_name: String = "Eldoria"
var width: int = 40
var height: int = 25
var settings: Dictionary = {}
var regions: Array[RegionState] = []
var settlements: Array[SettlementState] = []
var civs: Array[CivilizationState] = []
var trade_routes: Array[TradeRouteState] = []
var trade_pacts: Dictionary = {}
var shipments: Array[Dictionary] = []
var next_shipment_id: int = 1
var wars: Array[WarState] = []
var armies: Array[ArmyState] = []
var battles: Array[BattleState] = []
var revolts: Array[RevoltState] = []
var events: Array[Dictionary] = []
var year: int = 1
var month: int = 0
var tick_count: int = 0
var next_settlement_id: int = 0
var next_route_id: int = 1
var next_war_id: int = 1
var next_army_id: int = 1
var next_battle_id: int = 1
var next_revolt_id: int = 1
var next_notable_id: int = 1
var prices: Dictionary = {}
var market_supply: Dictionary = {}
var market_demand: Dictionary = {}
var world_history: Array[Dictionary] = []
var era_index: int = 0
var era_name: String = "Age of First Hearths"
var power_cooldowns: Dictionary = {}
var first_buildings: Dictionary = {}
# Deep civilization registries and IDs.
var religions: Array[Dictionary] = []
var next_religion_id: int = 1
var next_citizen_id: int = 1
var last_emergence_year: int = -99
# Dynamic planet state and summary indices (PlanetSim).
var planet: Dictionary = {}
var rng_states: Dictionary = {}
var _rngs: Dictionary = {}
var _trade_partners: Dictionary = {}
var _trade_partners_sig: String = ""
var _trade_partner_sets: Dictionary = {}
var _fast_land_dist_cache: Dictionary = {}
var _fast_land_dist_full_cache: Dictionary = {}
var _army_order_cost_cache: Dictionary = {}
var _owned_reach_cache: Dictionary = {}
var _owned_regions_cache: Dictionary = {}
var _owned_regions_cache_rev: int = -1
var _reach_cache: Dictionary = {}
var _border_cache: Dictionary = {}
var _border_counts_cache: Dictionary = {}
var _border_counts_land_cache: Dictionary = {}
var _border_counts_dirty: bool = true
var _region_count_cache: Dictionary = {}
var _settlement_plan_cache: Dictionary = {}
var _owner_rev: int = 0
# Terrain edits made while the game is running (God Mode terraforming). The 3D
# view polls _terrain_rev and refreshes only the districts listed here.
var _terrain_rev: int = 0
var _terrain_dirty_regions: Array[int] = []
var _terrain_dirty_all: bool = false
var _reach_dist_cache: Dictionary = {}
var _two_ring_cache: Dictionary = {}
# Non-serialized lookup caches. Rebuilt lazily when the underlying lists change.
var _settlement_index: Dictionary = {}
var _land_neighbors_cache: Dictionary = {}
var _coastal_cache: Dictionary = {}
var _army_path_cache: Dictionary = {}

const MONTH_NAMES: Array[String] = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const SEASON_NAMES: Array[String] = ["Winter", "Winter", "Spring", "Spring", "Spring", "Summer", "Summer", "Summer", "Autumn", "Autumn", "Autumn", "Winter"]


func rng(stream_name: String) -> RandomNumberGenerator:
	if _rngs.has(stream_name):
		return _rngs[stream_name]
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	if rng_states.has(stream_name):
		r.state = int(str(rng_states[stream_name]))
	else:
		r.seed = RngStreams.seed_for(seed_value, stream_name)
	_rngs[stream_name] = r
	return r


func capture_rng_states() -> void:
	for name: String in _rngs:
		var r: RandomNumberGenerator = _rngs[name]
		rng_states[name] = str(r.state)


func region(rid: int) -> RegionState:
	if rid < 0 or rid >= regions.size():
		return null
	return regions[rid]


func region_at(x: int, y: int) -> RegionState:
	if x < 0 or y < 0 or x >= width or y >= height:
		return null
	return regions[y * width + x]


func _rebuild_settlement_index() -> void:
	_settlement_index.clear()
	for s: SettlementState in settlements:
		_settlement_index[s.id] = s


func settlement(sid: int) -> SettlementState:
	if _settlement_index.size() != settlements.size():
		_rebuild_settlement_index()
	var hit: Variant = _settlement_index.get(sid)
	if hit != null and (hit as SettlementState).id == sid:
		return hit
	for s: SettlementState in settlements:
		if s.id == sid:
			_rebuild_settlement_index()
			return s
	return null


func civ(cid: int) -> CivilizationState:
	if cid < 0 or cid >= civs.size():
		return null
	return civs[cid]


func alive_civs() -> Array[CivilizationState]:
	var out: Array[CivilizationState] = []
	for c: CivilizationState in civs:
		if c.alive:
			out.append(c)
	return out


func religion(rid: int) -> Dictionary:
	return ReligionSim.religion_by_id(self, rid)


func find_citizen(citizen_id: int) -> Dictionary:
	return SocietySim.find_citizen(self, citizen_id)


func civ_settlements(cid: int) -> Array[SettlementState]:
	var out: Array[SettlementState] = []
	for s: SettlementState in settlements:
		if s.civ_id == cid:
			out.append(s)
	return out


func region_count(cid: int) -> int:
	if _region_count_cache.has(cid):
		return int(_region_count_cache[cid])
	var n: int = 0
	for r: RegionState in regions:
		if r.owner == cid:
			n += 1
	_region_count_cache[cid] = n
	return n


func land_neighbors(rid: int) -> Array[int]:
	if _land_neighbors_cache.has(rid):
		return _land_neighbors_cache[rid]
	var out: Array[int] = []
	var r: RegionState = region(rid)
	if r != null:
		for nid: int in r.neighbors:
			var n: RegionState = region(nid)
			if n != null and n.land:
				out.append(nid)
	_land_neighbors_cache[rid] = out
	return out


func is_coastal(rid: int) -> bool:
	if _coastal_cache.has(rid):
		return bool(_coastal_cache[rid])
	var r: RegionState = region(rid)
	var result: bool = false
	if r != null and r.land:
		for nid: int in r.neighbors:
			var n: RegionState = region(nid)
			if n != null and not n.land and not n.lake:
				result = true
				break
	_coastal_cache[rid] = result
	return result


func is_lake_adjacent(rid: int) -> bool:
	var r: RegionState = region(rid)
	if r == null:
		return false
	for nid: int in r.neighbors:
		var n: RegionState = region(nid)
		if n != null and n.lake:
			return true
	return false


func hex_distance(a_rid: int, b_rid: int) -> float:
	var a: RegionState = region(a_rid)
	var b: RegionState = region(b_rid)
	if a == null or b == null:
		return 9999.0
	var ax: float = float(a.x) + 0.5 * float(a.y & 1)
	var bx: float = float(b.x) + 0.5 * float(b.y & 1)
	var dx: float = ax - bx
	var dy: float = (float(a.y) - float(b.y)) * 0.8660254
	return sqrt(dx * dx + dy * dy)


func land_distance(from_rid: int, to_rid: int, max_depth: int = 99) -> int:
	if from_rid == to_rid:
		return 0
	if from_rid < 0 or to_rid < 0 or from_rid >= regions.size() or to_rid >= regions.size():
		return -1
	# Reuse the shared array breadth-first table. It is cached per source region
	# and only rebuilt when a caller asks for a deeper horizon or terrain changes.
	var d: int = land_distances_fast(from_rid, max_depth)[to_rid]
	# A cached table built for a deeper horizon must still respect this call's
	# limit, exactly like a fresh breadth-first search would.
	if d < 0 or d > max_depth:
		return -1
	return d



func land_distances_fast(from_rid: int, max_depth: int) -> PackedInt32Array:
	# Array-backed breadth-first distance table for hot reach checks. The full
	# connected-component table is cached once per source region, then each
	# requested depth gets its own exact truncated copy. Distances beyond
	# max_depth stay -1, even when a deeper table was requested first. Both
	# caches are cleared on terrain edits.
	var n: int = regions.size()
	if from_rid < 0 or from_rid >= n:
		var empty: PackedInt32Array = PackedInt32Array()
		empty.resize(n)
		empty.fill(-1)
		return empty
	if max_depth < -1:
		max_depth = -1
	var full: PackedInt32Array
	if _fast_land_dist_full_cache.has(from_rid):
		full = _fast_land_dist_full_cache[from_rid]
	else:
		full = PackedInt32Array()
		full.resize(n)
		full.fill(-1)
		var a: RegionState = region(from_rid)
		if a != null and a.land:
			full[from_rid] = 0
			var queue: PackedInt32Array = PackedInt32Array()
			queue.resize(n)
			queue[0] = from_rid
			var head: int = 0
			var tail: int = 1
			var neighbor_cache: Dictionary = _land_neighbors_cache
			while head < tail:
				var rid: int = queue[head]
				head += 1
				var nd: int = full[rid] + 1
				var nbs: Array[int]
				if neighbor_cache.has(rid):
					nbs = neighbor_cache[rid]
				else:
					nbs = land_neighbors(rid)
				for nid: int in nbs:
					if full[nid] < 0:
						full[nid] = nd
						queue[tail] = nid
						tail += 1
		_fast_land_dist_full_cache[from_rid] = full
	if max_depth >= n:
		return full
	var key: int = from_rid * 1000003 + max_depth
	if _fast_land_dist_cache.has(key):
		return _fast_land_dist_cache[key]
	var dist: PackedInt32Array = full.duplicate()
	for i: int in range(n):
		var d: int = dist[i]
		if d >= 0 and i != from_rid and d > max_depth:
			dist[i] = -1
	if max_depth < 0 and from_rid >= 0 and from_rid < n:
		# A fresh shallow search still reports the source itself at distance 0.
		dist[from_rid] = full[from_rid]
	_fast_land_dist_cache[key] = dist
	return dist


func invalidate_terrain(rid: int = -1) -> void:
	# One place for every cache that depends on land shape, ownership, or
	# settlement reach. Used by God Mode terraforming and other rare map edits.
	_border_cache.clear()
	_border_counts_dirty = true
	_region_count_cache.clear()
	_owner_rev += 1
	_reach_dist_cache.clear()
	_two_ring_cache.clear()
	_trade_partners_sig = ""
	_trade_partner_sets = {}
	_owned_reach_cache.clear()
	_owned_regions_cache.clear()
	_owned_regions_cache_rev = -1
	_reach_cache.clear()
	_settlement_plan_cache.clear()
	_land_neighbors_cache.clear()
	_coastal_cache.clear()
	_fast_land_dist_cache.clear()
	_fast_land_dist_full_cache.clear()
	_army_order_cost_cache.clear()
	_army_path_cache.clear()
	_terrain_rev += 1
	if rid < 0:
		# No district named: treat every district as changed.
		_terrain_dirty_all = true
		_terrain_dirty_regions.clear()
	elif not _terrain_dirty_all and not _terrain_dirty_regions.has(rid):
		_terrain_dirty_regions.append(rid)


## Hands the terrain edits recorded since the last call to the caller (the 3D
## view) so it can refresh just those districts. The simulation data is ready
## to read at once; only the visuals are rebuilt.
func take_terrain_edits() -> Dictionary:
	var out: Dictionary = {"all": _terrain_dirty_all, "regions": _terrain_dirty_regions.duplicate()}
	_terrain_dirty_all = false
	_terrain_dirty_regions.clear()
	return out


func owned_reach_from(civ_id: int, from_rid: int) -> Dictionary:
	# Cached owned-land flood (same 28-step horizon as the trade check).
	var civ_cache: Dictionary = _owned_reach_cache.get(civ_id, {})
	if civ_cache.has(from_rid):
		return civ_cache[from_rid]
	var seen: Dictionary = {from_rid: true}
	var frontier: Array[int] = [from_rid]
	for _d: int in range(28):
		if frontier.is_empty():
			break
		var nxt: Array[int] = []
		for rid: int in frontier:
			for nid: int in land_neighbors(rid):
				if seen.has(nid):
					continue
				var n: RegionState = region(nid)
				if n != null and n.owner == civ_id:
					seen[nid] = true
					nxt.append(nid)
		frontier = nxt
	civ_cache[from_rid] = seen
	_owned_reach_cache[civ_id] = civ_cache
	return seen


func owned_region_set(civ_id: int) -> Dictionary:
	if _owned_regions_cache_rev != _owner_rev:
		_owned_regions_cache.clear()
		for r: RegionState in regions:
			if r.owner >= 0:
				var bucket: Variant = _owned_regions_cache.get(r.owner)
				if bucket == null:
					bucket = {}
					_owned_regions_cache[r.owner] = bucket
				(bucket as Dictionary)[r.id] = true
		_owned_regions_cache_rev = _owner_rev
	var out: Variant = _owned_regions_cache.get(civ_id)
	return out if out != null else {}


func war_between(a: int, b: int) -> WarState:
	for w: WarState in wars:
		if not w.active:
			continue
		if (w.attacker == a and w.defender == b) or (w.attacker == b and w.defender == a):
			return w
	return null


func at_war(a: int, b: int) -> bool:
	return war_between(a, b) != null


func active_wars() -> Array[WarState]:
	var out: Array[WarState] = []
	for w: WarState in wars:
		if w.active:
			out.append(w)
	return out


func border_contact(a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0:
		return false
	return border_count_table().has(mini(a, b) * 1000 + maxi(a, b))


func border_count_table(land_only: bool = false) -> Dictionary:
	# Shared border tables for every pair of realm owners, rebuilt in one pass
	# only after an owner changes. The plain table is unordered (used by
	# border_contact). The land-only table keeps directed keys (owner * 1000 +
	# neighbor owner) and land filtering, matching diplomacy border friction.
	if not _border_counts_dirty:
		return _border_counts_land_cache if land_only else _border_counts_cache
	_border_counts_cache.clear()
	_border_counts_land_cache.clear()
	for r: RegionState in regions:
		if r.owner < 0:
			continue
		var seen: Dictionary = {}
		var seen_land: Dictionary = {}
		for nid: int in r.neighbors:
			var n: RegionState = region(nid)
			if n != null and n.owner >= 0 and n.owner != r.owner:
				seen[n.owner] = true
				if r.land and n.land:
					seen_land[n.owner] = true
		for other: Variant in seen:
			var k: int = mini(r.owner, int(other)) * 1000 + maxi(r.owner, int(other))
			_border_counts_cache[k] = int(_border_counts_cache.get(k, 0)) + 1
		for other2: Variant in seen_land:
			var k2: int = r.owner * 1000 + int(other2)
			_border_counts_land_cache[k2] = int(_border_counts_land_cache.get(k2, 0)) + 1
	_border_counts_dirty = false
	return _border_counts_land_cache if land_only else _border_counts_cache


func shared_border_regions(a: int, b: int) -> Array[int]:
	var out: Array[int] = []
	for r: RegionState in regions:
		if r.owner != a:
			continue
		for nid: int in r.neighbors:
			var n: RegionState = region(nid)
			if n != null and n.owner == b:
				out.append(r.id)
				break
	return out


func date_string() -> String:
	return "%s %d, Year %d" % [MONTH_NAMES[clampi(month, 0, 11)], day_anchor(), year]


func day_anchor() -> int:
	# A readable mid-month date for chronicle entries.
	return 15


func short_date() -> String:
	return "%s %d" % [MONTH_NAMES[clampi(month, 0, 11)].substr(0, 3), year]


func season_name() -> String:
	return SEASON_NAMES[clampi(month, 0, 11)]


func touch_buildings(s: SettlementState) -> void:
	s._plan_rev += 1


static func _plan_kind(bid: String) -> int:
	match bid:
		"cropland": return 1
		"market_garden": return 2
		"orchard": return 3
		"pasture": return 4
		"lumber_camp": return 5
		"quarry", "clay_pit", "iron_mine", "copper_mine", "coal_mine": return 6
		"iron_smelter": return 7
		"copper_smelter": return 8
		"smithy", "forge": return 9
		"mason": return 10
		"kiln": return 11
		_: return 0


func settlement_plan(s: SettlementState) -> Dictionary:
	# Building-derived constants for a settlement. Rebuilt only when that
	# settlement's building levels change (tracked by its plan revision).
	var hit: Variant = _settlement_plan_cache.get(s.id)
	if hit != null and int((hit as Dictionary)["rev"]) == s._plan_rev:
		return hit
	if GameData.building_meta.size() != GameData.buildings.size():
		GameData.ensure_meta()
	var bmeta: Dictionary = GameData.building_meta
	var jobs: float = 0.0
	var housing: float = 0.0
	var storage: float = 0.0
	var health: float = 0.0
	var water: float = 0.0
	var education: float = 0.0
	var research: float = 0.0
	var admin: float = 0.0
	var commerce: float = 0.0
	var order: float = 0.0
	var legitimacy: float = 0.0
	var plague: float = 0.0
	var upkeep: float = 0.0
	var farm_jobs: float = 0.0
	var extract_jobs: float = 0.0
	var industry_jobs: float = 0.0
	var trade_jobs: float = 0.0
	var scholar_jobs: float = 0.0
	var admin_jobs: float = 0.0
	var recipes: Array = []
	for bid: String in s.buildings:
		var lvl: int = int(s.buildings[bid])
		var m: Dictionary = bmeta.get(bid, {})
		if m.is_empty():
			continue
		var job_count: float = float(m.get("jobs", 0.0)) * (1.0 + 0.4 * float(maxi(0, lvl - 1)))
		if bid in ["cropland", "market_garden", "orchard", "pasture"]:
			farm_jobs += job_count
		elif bid in ["lumber_camp", "quarry", "clay_pit", "iron_mine", "copper_mine", "coal_mine"]:
			extract_jobs += job_count
		elif bid == "market" or bid == "warehouse":
			trade_jobs += job_count
		elif bid in ["school", "library", "hospital"]:
			scholar_jobs += job_count * 0.55
			admin_jobs += job_count * 0.2
		elif bid == "council_hall":
			admin_jobs += job_count
		else:
			industry_jobs += job_count
		if lvl > 0:
			var lvl_extra: float = float(lvl - 1)
			var scale: float = 1.0 + 0.45 * lvl_extra
			var jobs_mul: float = 1.0 + 0.4 * lvl_extra
			jobs += float(m["jobs"]) * jobs_mul
			housing += float(m["eff_housing"]) * scale
			storage += float(m["eff_storage"]) * scale
			health += float(m["eff_health"]) * scale
			water += float(m["eff_water"]) * scale
			education += float(m["eff_education"]) * scale
			research += float(m["eff_research"]) * scale
			admin += float(m["eff_admin"]) * scale
			commerce += float(m["eff_commerce"]) * scale
			order += float(m["eff_order"]) * scale
			legitimacy += float(m["eff_legitimacy"]) * scale
			plague += float(m["eff_plague"]) * scale
			upkeep += float(m["upkeep"]) * (1.0 + 0.35 * lvl_extra)
		if bool(m["has_recipe"]):
			if lvl <= 0:
				continue
			var inputs: Dictionary = m["inputs"]
			var dep_key: String = ""
			if bid == "quarry" or bid == "clay_pit" or bid == "iron_mine" or bid == "copper_mine" or bid == "coal_mine":
				dep_key = str(m["need"]).replace("deposit:", "")
			var scaled_inputs: Dictionary = {}
			var input_scale: float = 1.0 + 0.55 * float(maxi(0, lvl - 1))
			for in_id: String in inputs:
				scaled_inputs[in_id] = float(inputs[in_id]) * input_scale
			var out_id: String = str(m["output"])
			var out_food: bool = bool((GameData.resource_meta.get(out_id, {}) as Dictionary).get("is_food", false))
			recipes.append([_plan_kind(bid), lvl, out_id, inputs, dep_key, float(m["amount"]), scaled_inputs, out_food, bid])
	var plan: Dictionary = {
		"rev": s._plan_rev,
		"svc": [jobs, housing, storage, health, water, education, research, admin, commerce, order, legitimacy, plague],
		"job_mix": [farm_jobs, extract_jobs, industry_jobs, trade_jobs, scholar_jobs, admin_jobs],
		"upkeep": upkeep, "recipes": recipes
	}
	_settlement_plan_cache[s.id] = plan
	return plan


func set_region_owner(rid: int, new_owner: int, record: bool = true) -> void:
	var r: RegionState = region(rid)
	if r == null or r.owner == new_owner:
		return
	var old_owner: int = r.owner
	var old_rev: int = _owner_rev
	r.owner = new_owner
	_border_cache.clear()
	_border_counts_dirty = true
	if _region_count_cache.has(old_owner):
		_region_count_cache[old_owner] = maxi(0, int(_region_count_cache[old_owner]) - 1)
	if new_owner >= 0 and _region_count_cache.has(new_owner):
		_region_count_cache[new_owner] = int(_region_count_cache[new_owner]) + 1
	_owner_rev += 1
	_trade_partners_sig = ""
	_trade_partner_sets = {}
	if old_owner >= 0:
		_owned_reach_cache.erase(old_owner)
	if new_owner >= 0:
		_owned_reach_cache.erase(new_owner)
	if _owned_regions_cache_rev == old_rev:
		if old_owner >= 0:
			var old_bucket: Variant = _owned_regions_cache.get(old_owner)
			if old_bucket != null:
				(old_bucket as Dictionary).erase(rid)
		if new_owner >= 0:
			var new_bucket: Variant = _owned_regions_cache.get(new_owner)
			if new_bucket == null:
				new_bucket = {}
				_owned_regions_cache[new_owner] = new_bucket
			(new_bucket as Dictionary)[rid] = true
		_owned_regions_cache_rev = _owner_rev
	if record:
		r.owner_history.append({"year": year, "civ": new_owner})
		if r.owner_history.size() > 24:
			r.owner_history.pop_front()


func army(aid: int) -> ArmyState:
	for a: ArmyState in armies:
		if a.id == aid:
			return a
	return null


func battle(bid: int) -> BattleState:
	for b: BattleState in battles:
		if b.id == bid:
			return b
	return null


func revolt(rvid: int) -> RevoltState:
	for rv: RevoltState in revolts:
		if rv.id == rvid:
			return rv
	return null


func war(wid: int) -> WarState:
	for w: WarState in wars:
		if w.id == wid:
			return w
	return null


func rebuild_civ_settlement_lists() -> void:
	_rebuild_settlement_index()
	for c: CivilizationState in civs:
		c.settlement_ids.clear()
	for s: SettlementState in settlements:
		var c: CivilizationState = civ(s.civ_id)
		if c != null:
			c.settlement_ids.append(s.id)


func to_dict() -> Dictionary:
	capture_rng_states()
	var region_list: Array = []
	for r: RegionState in regions:
		region_list.append(r.to_dict())
	var settlement_list: Array = []
	for s: SettlementState in settlements:
		settlement_list.append(s.to_dict())
	var civ_list: Array = []
	for c: CivilizationState in civs:
		civ_list.append(c.to_dict())
	var route_list: Array = []
	for rt: TradeRouteState in trade_routes:
		route_list.append(rt.to_dict())
	var war_list: Array = []
	for w: WarState in wars:
		war_list.append(w.to_dict())
	var army_list: Array = []
	for a: ArmyState in armies:
		army_list.append(a.to_dict())
	var battle_list: Array = []
	for b: BattleState in battles:
		battle_list.append(b.to_dict())
	var revolt_list: Array = []
	for rv: RevoltState in revolts:
		revolt_list.append(rv.to_dict())
	return {
		"save_version": save_version, "sim_version": sim_version, "seed_value": seed_value,
		"world_name": world_name, "width": width, "height": height,
		"settings": settings.duplicate(true), "regions": region_list,
		"settlements": settlement_list, "civs": civ_list, "trade_routes": route_list,
		"trade_pacts": trade_pacts.duplicate(true), "shipments": shipments.duplicate(true),
		"next_shipment_id": next_shipment_id,
		"wars": war_list, "armies": army_list, "battles": battle_list,
		"revolts": revolt_list, "next_army_id": next_army_id,
		"next_battle_id": next_battle_id, "next_revolt_id": next_revolt_id,
		"events": events.duplicate(true), "year": year, "month": month,
		"tick_count": tick_count, "next_settlement_id": next_settlement_id,
		"next_route_id": next_route_id, "next_war_id": next_war_id,
		"next_notable_id": next_notable_id, "prices": prices.duplicate(true),
		"market_supply": market_supply.duplicate(true),
		"market_demand": market_demand.duplicate(true),
		"world_history": world_history.duplicate(true), "era_index": era_index,
		"era_name": era_name, "power_cooldowns": power_cooldowns.duplicate(true),
		"first_buildings": first_buildings.duplicate(true),
		"religions": religions.duplicate(true), "next_religion_id": next_religion_id,
		"next_citizen_id": next_citizen_id, "last_emergence_year": last_emergence_year,
		"planet": planet.duplicate(true), "rng_states": rng_states.duplicate(true)
	}


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


static func _is_whole(v: Variant) -> bool:
	if not _is_num(v):
		return false
	var f: float = float(v)
	return is_finite(f) and f == floorf(f)


static func _is_finite_num(v: Variant) -> bool:
	return _is_num(v) and is_finite(float(v))


static func validate_dict(wd: Dictionary) -> String:
	# Refuse a structurally damaged world instead of letting from_dict fill gaps
	# with defaults and hand back a partially loaded world. Optional deep fields
	# added after the first save format are still allowed to be absent.
	for key: String in ["width", "height", "year", "month", "tick_count", "seed_value"]:
		if not _is_whole(wd.get(key)):
			return "the world's %s is missing or damaged" % key
	var w: int = int(wd["width"])
	var h: int = int(wd["height"])
	if w < 8 or h < 8 or w > 512 or h > 512:
		return "the world dimensions are out of range"
	if int(wd["year"]) < 0 or int(wd["month"]) < 0 or int(wd["month"]) > 11 or int(wd["tick_count"]) < 0:
		return "the calendar is damaged"
	for key: String in ["regions", "settlements", "civs"]:
		if typeof(wd.get(key)) != TYPE_ARRAY:
			return "the %s list is missing" % key
	var regions: Array = wd["regions"]
	var settlements: Array = wd["settlements"]
	var civs: Array = wd["civs"]
	if regions.size() != w * h:
		return "the regions do not cover the whole map"
	for i: int in range(regions.size()):
		if typeof(regions[i]) != TYPE_DICTIONARY:
			return "region %d is damaged" % i
		var rd: Dictionary = regions[i]
		if not _is_whole(rd.get("id")) or int(rd.get("id", -1)) != i:
			return "region %d is damaged" % i
		if typeof(rd.get("biome")) != TYPE_STRING or str(rd.get("biome", "")) == "":
			return "region %d is damaged" % i
		if not _is_whole(rd.get("x")) or not _is_whole(rd.get("y")):
			return "region %d is missing its coordinates" % i
		var rx: int = int(rd.get("x", -1))
		var ry: int = int(rd.get("y", -1))
		if rx < 0 or ry < 0 or rx >= w or ry >= h or ry * w + rx != i:
			return "region %d has invalid coordinates" % i
		if typeof(rd.get("land")) != TYPE_BOOL or typeof(rd.get("neighbors")) != TYPE_ARRAY:
			return "region %d is damaged" % i
		if not _is_whole(rd.get("owner")) or not _is_whole(rd.get("settlement_id")):
			return "region %d is damaged" % i
	if settlements.is_empty():
		return "the save has no settlements"
	var seen_sids: Dictionary = {}
	for sv: Variant in settlements:
		if typeof(sv) != TYPE_DICTIONARY:
			return "a settlement record is damaged"
		var sd: Dictionary = sv
		for key: String in ["id", "region_id", "civ_id", "founded_year"]:
			if not _is_whole(sd.get(key)):
				return "a settlement record is incomplete"
		var sid: int = int(sd.get("id", -1))
		if sid < 0 or seen_sids.has(sid):
			return "a settlement id is invalid"
		seen_sids[sid] = true
		if typeof(sd.get("name")) != TYPE_STRING or str(sd.get("name", "")).strip_edges() == "":
			return "a settlement is missing its name"
		var rid: int = int(sd.get("region_id", -1))
		if rid < 0 or rid >= regions.size():
			return "a settlement lies outside the map"
		var cid: int = int(sd.get("civ_id", -1))
		if cid < -1 or cid >= civs.size():
			return "a settlement belongs to an unknown realm"
		var pop_v: Variant = sd.get("population")
		if not _is_num(pop_v) or not is_finite(float(pop_v)) or float(pop_v) < 0.0:
			return "a settlement has an invalid population"
		for key: String in ["satisfaction", "wealth"]:
			if not _is_finite_num(sd.get(key)):
				return "a settlement's %s is damaged" % key
		for key: String in ["cohorts", "classes", "buildings", "inventory", "services"]:
			if typeof(sd.get(key)) != TYPE_DICTIONARY:
				return "a settlement's %s are damaged" % key
		var cohorts: Dictionary = sd["cohorts"]
		for ck: String in ["children", "adults", "elders"]:
			if not _is_finite_num(cohorts.get(ck)) or float(cohorts.get(ck, -1.0)) < 0.0:
				return "a settlement's age cohorts are damaged"
		for dict_key: String in ["classes", "buildings", "inventory", "services"]:
			var sub: Dictionary = sd[dict_key]
			for entry_key: Variant in sub:
				if not _is_finite_num(sub[entry_key]):
					return "a settlement's %s are damaged" % dict_key
				if dict_key != "services" and float(sub[entry_key]) < 0.0:
					return "a settlement's %s are damaged" % dict_key
	if civs.is_empty():
		return "the save has no realms"
	for i: int in range(civs.size()):
		if typeof(civs[i]) != TYPE_DICTIONARY:
			return "realm %d is damaged" % i
		var cd: Dictionary = civs[i]
		if not _is_whole(cd.get("id")) or int(cd.get("id", -1)) != i:
			return "realm %d is damaged" % i
		if typeof(cd.get("name")) != TYPE_STRING or str(cd.get("name", "")).strip_edges() == "":
			return "realm %d is missing its name" % i
		var gov: Variant = cd.get("government")
		if typeof(gov) != TYPE_STRING or not GameData.governments.has(str(gov)):
			return "realm %d has an invalid government" % i
		if typeof(cd.get("alive")) != TYPE_BOOL or not _is_whole(cd.get("capital_id")):
			return "realm %d is damaged" % i
		if typeof(cd.get("settlement_ids")) != TYPE_ARRAY:
			return "realm %d is missing its settlement list" % i
		for sid_v: Variant in (cd["settlement_ids"] as Array):
			if not _is_whole(sid_v):
				return "realm %d has a damaged settlement list" % i
		for key: String in ["treasury", "tax_rate", "stability", "legitimacy", "admin_capacity", "military", "war_exhaustion", "prestige", "avg_satisfaction"]:
			if not _is_finite_num(cd.get(key)):
				return "realm %d is missing its %s" % [i, key]
		for key: String in ["techs", "research", "laws", "relations", "classes", "factions"]:
			if typeof(cd.get(key)) != TYPE_DICTIONARY:
				return "realm %d is missing its %s" % [i, key]
	for rd_v: Variant in regions:
		var rd2: Dictionary = rd_v
		var owner: int = int(rd2.get("owner", -1))
		if owner < -1 or owner >= civs.size():
			return "a region belongs to an unknown realm"
		var rsid: int = int(rd2.get("settlement_id", -1))
		if rsid >= 0 and not seen_sids.has(rsid):
			return "a region belongs to an unknown settlement"
	for key: String in ["events", "world_history", "trade_routes", "wars", "armies", "battles", "revolts", "religions"]:
		if not wd.has(key):
			continue
		if typeof(wd[key]) != TYPE_ARRAY:
			return "the %s list is damaged" % key
		for entry: Variant in (wd[key] as Array):
			if typeof(entry) != TYPE_DICTIONARY:
				return "the %s list is damaged" % key
	for key: String in ["prices", "market_supply", "market_demand", "power_cooldowns", "first_buildings", "rng_states", "settings", "trade_pacts"]:
		if wd.has(key) and typeof(wd[key]) != TYPE_DICTIONARY:
			return "the %s data is damaged" % key
	if wd.has("rng_states"):
		var rng_data: Dictionary = wd["rng_states"]
		for stream_name: Variant in rng_data:
			var state: Variant = rng_data[stream_name]
			if typeof(state) == TYPE_STRING:
				var text: String = str(state)
				var start: int = 1 if text.begins_with("-") else 0
				if text.length() <= start:
					return "a saved random stream is damaged"
				for ch_idx: int in range(start, text.length()):
					var ch: String = text[ch_idx]
					if ch < "0" or ch > "9":
						return "a saved random stream is damaged"
			elif not _is_whole(state) or float(state) < 0.0:
				return "a saved random stream is damaged"
	return ""


static func from_dict(d: Dictionary) -> WorldState:
	var w: WorldState = WorldState.new()
	w.save_version = int(d.get("save_version", SAVE_VERSION))
	w.sim_version = int(d.get("sim_version", SIM_VERSION))
	w.seed_value = int(d.get("seed_value", 1))
	w.world_name = str(d.get("world_name", "World"))
	w.width = int(d.get("width", 40))
	w.height = int(d.get("height", 25))
	w.settings = {}
	var raw_settings: Variant = d.get("settings", {})
	if typeof(raw_settings) == TYPE_DICTIONARY:
		for k: Variant in raw_settings:
			var v: Variant = raw_settings[k]
			if typeof(v) == TYPE_BOOL:
				w.settings[str(k)] = v
			elif typeof(v) == TYPE_STRING:
				w.settings[str(k)] = str(v)
			else:
				w.settings[str(k)] = float(v)
	w.regions.clear()
	for rd: Variant in d.get("regions", []):
		if typeof(rd) == TYPE_DICTIONARY:
			w.regions.append(RegionState.from_dict(rd))
	w.settlements.clear()
	for sd: Variant in d.get("settlements", []):
		if typeof(sd) == TYPE_DICTIONARY:
			w.settlements.append(SettlementState.from_dict(sd))
	w.civs.clear()
	for cd: Variant in d.get("civs", []):
		if typeof(cd) == TYPE_DICTIONARY:
			w.civs.append(CivilizationState.from_dict(cd))
	w.trade_routes.clear()
	for rtd: Variant in d.get("trade_routes", []):
		if typeof(rtd) == TYPE_DICTIONARY:
			w.trade_routes.append(TradeRouteState.from_dict(rtd))
	w.trade_pacts = {}
	var raw_pacts: Variant = d.get("trade_pacts", {})
	if typeof(raw_pacts) == TYPE_DICTIONARY:
		for pk: Variant in raw_pacts:
			if typeof(raw_pacts[pk]) == TYPE_DICTIONARY:
				w.trade_pacts[str(pk)] = (raw_pacts[pk] as Dictionary).duplicate(true)
	w.shipments.clear()
	for shd: Variant in d.get("shipments", []):
		if typeof(shd) == TYPE_DICTIONARY:
			w.shipments.append((shd as Dictionary).duplicate(true))
	w.next_shipment_id = int(d.get("next_shipment_id", 1))
	w.wars.clear()
	for wd: Variant in d.get("wars", []):
		if typeof(wd) == TYPE_DICTIONARY:
			w.wars.append(WarState.from_dict(wd))
	w.armies.clear()
	for ad: Variant in d.get("armies", []):
		if typeof(ad) == TYPE_DICTIONARY:
			w.armies.append(ArmyState.from_dict(ad))
	w.battles.clear()
	for bd: Variant in d.get("battles", []):
		if typeof(bd) == TYPE_DICTIONARY:
			w.battles.append(BattleState.from_dict(bd))
	w.revolts.clear()
	for rvd: Variant in d.get("revolts", []):
		if typeof(rvd) == TYPE_DICTIONARY:
			w.revolts.append(RevoltState.from_dict(rvd))
	w.events.clear()
	for ed: Variant in d.get("events", []):
		if typeof(ed) == TYPE_DICTIONARY:
			w.events.append(_normalize_event(ed))
	w.year = int(d.get("year", 1))
	w.month = int(d.get("month", 0))
	w.tick_count = int(d.get("tick_count", 0))
	w.next_settlement_id = int(d.get("next_settlement_id", w.settlements.size()))
	w.next_route_id = int(d.get("next_route_id", 1))
	w.next_war_id = int(d.get("next_war_id", 1))
	w.next_army_id = int(d.get("next_army_id", 1))
	w.next_battle_id = int(d.get("next_battle_id", 1))
	w.next_revolt_id = int(d.get("next_revolt_id", 1))
	w.next_notable_id = int(d.get("next_notable_id", 1))
	w.prices = _float_dict(d.get("prices", {}))
	w.market_supply = _float_dict(d.get("market_supply", {}))
	w.market_demand = _float_dict(d.get("market_demand", {}))
	w.world_history.clear()
	for h: Variant in d.get("world_history", []):
		if typeof(h) == TYPE_DICTIONARY:
			w.world_history.append(_normalize_history(h))
	w.era_index = int(d.get("era_index", 0))
	w.era_name = str(d.get("era_name", "Age of First Hearths"))
	w.power_cooldowns = _float_dict(d.get("power_cooldowns", {}))
	w.first_buildings = {}
	for k: Variant in d.get("first_buildings", {}):
		w.first_buildings[str(k)] = bool(d["first_buildings"][k])
	w.religions = []
	var raw_rels: Variant = d.get("religions", [])
	if typeof(raw_rels) == TYPE_ARRAY:
		for rd2: Variant in raw_rels:
			if typeof(rd2) == TYPE_DICTIONARY:
				w.religions.append((rd2 as Dictionary).duplicate(true))
	w.next_religion_id = int(d.get("next_religion_id", w.religions.size() + 1))
	w.next_citizen_id = int(d.get("next_citizen_id", 1))
	w.last_emergence_year = int(d.get("last_emergence_year", -99))
	w.planet = {}
	var raw_planet: Variant = d.get("planet", {})
	if typeof(raw_planet) == TYPE_DICTIONARY:
		for pk: Variant in raw_planet:
			w.planet[str(pk)] = raw_planet[pk]
	w.rng_states = {}
	for k: Variant in d.get("rng_states", {}):
		w.rng_states[str(k)] = str(d["rng_states"][k])
	w._rngs.clear()
	w._settlement_index.clear()
	w._settlement_plan_cache.clear()
	w._land_neighbors_cache.clear()
	w._fast_land_dist_cache.clear()
	w._fast_land_dist_full_cache.clear()
	w._army_path_cache.clear()
	w._army_order_cost_cache.clear()
	w._trade_partners.clear()
	w._trade_partners_sig = ""
	w._owned_reach_cache.clear()
	w._owned_regions_cache.clear()
	w._owned_regions_cache_rev = -1
	w._reach_cache.clear()
	w._border_cache.clear()
	w._border_counts_dirty = true
	w._region_count_cache.clear()
	w._owner_rev += 1
	w._reach_dist_cache.clear()
	w._two_ring_cache.clear()
	return w


static func _float_dict(src: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(src) != TYPE_DICTIONARY:
		return out
	for k: Variant in src:
		out[str(k)] = float(src[k])
	return out


static func _normalize_event(d: Dictionary) -> Dictionary:
	var e: Dictionary = {}
	e["id"] = int(d.get("id", 0))
	e["year"] = int(d.get("year", 1))
	e["month"] = int(d.get("month", 0))
	e["type"] = str(d.get("type", "misc"))
	e["title"] = str(d.get("title", ""))
	e["text"] = str(d.get("text", ""))
	e["importance"] = int(d.get("importance", 1))
	e["region_id"] = int(d.get("region_id", -1))
	e["settlement_id"] = int(d.get("settlement_id", -1))
	e["civ_ids"] = []
	for cid: Variant in d.get("civ_ids", []):
		e["civ_ids"].append(int(cid))
	e["causes"] = []
	for c: Variant in d.get("causes", []):
		e["causes"].append(str(c))
	e["cause_ids"] = []
	for c: Variant in d.get("cause_ids", []):
		e["cause_ids"].append(int(c))
	e["followed_by"] = []
	for c: Variant in d.get("followed_by", []):
		e["followed_by"].append(int(c))
	e["immediate"] = str(d.get("immediate", ""))
	e["location"] = str(d.get("location", ""))
	e["icon"] = str(d.get("icon", "dot"))
	return e


static func _normalize_history(h: Dictionary) -> Dictionary:
	var e: Dictionary = {}
	for k: Variant in h:
		var v: Variant = h[k]
		if typeof(v) == TYPE_BOOL:
			e[str(k)] = v
		elif typeof(v) == TYPE_STRING:
			e[str(k)] = str(v)
		else:
			e[str(k)] = float(v)
	return e


func record_event(ev_type: String, title: String, text: String, importance: int = 2, opts: Dictionary = {}) -> int:
	return Chronicle.add_event(self, ev_type, title, text, importance, opts)
