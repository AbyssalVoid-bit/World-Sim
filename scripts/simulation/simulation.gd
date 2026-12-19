class_name Simulation
extends RefCounted
const Prof = preload("res://scripts/simulation/sim_profiler.gd")
## Orchestrates simulation time. Monthly steps handle economy, population,
## technology, conflict, and politics. Quarterly steps handle decisions and
## weather. Annual steps handle succession, reforms, and historical snapshots.

const TICKS_PER_YEAR: int = 12
const POWERS: Dictionary = {
	"rain": {"name": "Gentle Rains", "desc": "End a drought and nourish the soil of the selected region.", "target": "region", "cooldown_months": 24, "icon": "cloud"},
	"harvest": {"name": "Bountiful Harvest", "desc": "Fill granaries in the selected settlement with grain, vegetables, and livestock.", "target": "settlement", "cooldown_months": 48, "icon": "grain"},
	"inspiration": {"name": "Spark of Insight", "desc": "Grant 28 research points to the selected civilization's current study, or 50 progress to its active Great Work.", "target": "civ", "cooldown_months": 36, "icon": "book"},
	"aid": {"name": "Aid Caravan", "desc": "Send food, clothing, tools, and building goods to the selected settlement.", "target": "settlement", "cooldown_months": 18, "icon": "cart"}
}


static func is_player_controlled(world: WorldState, civ: CivilizationState) -> bool:
	if civ == null:
		return false
	if str(world.settings.get("mode", "observer")) != "manage":
		return false
	return int(world.settings.get("player_civ_id", -1)) == civ.id


static func advance_month(world: WorldState) -> void:
	if world == null:
		return
	world.month += 1
	var new_year: bool = false
	if world.month >= 12:
		world.month = 0
		world.year += 1
		new_year = true
	world.tick_count += 1
	# Monthly core systems.
	var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
	EnvironmentSim.monthly_step(world)
	if Prof.enabled: Prof.add("sim.env", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	PlanetSim.monthly_step(world)
	if Prof.enabled: Prof.add("sim.planet", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	EconomySim.simulate_month(world)
	if Prof.enabled: Prof.add("sim.economy", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	PopulationSim.simulate_month(world)
	if Prof.enabled: Prof.add("sim.population", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	TechnologySim.simulate_month(world)
	if Prof.enabled: Prof.add("sim.technology", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	ProgressSim.simulate_month(world)
	if Prof.enabled: Prof.add("sim.progress", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	ConflictSim.simulate_month(world)
	if Prof.enabled: Prof.add("sim.conflict", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	PoliticsSim.administer_month(world)
	if Prof.enabled: Prof.add("sim.politics", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	DiplomacySim.simulate_month(world)
	if Prof.enabled: Prof.add("sim.diplomacy", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	StatecraftSim.monthly_step(world)
	if Prof.enabled: Prof.add("sim.statecraft", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	SocietySim.monthly_step(world)
	if Prof.enabled: Prof.add("sim.society", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	AmbitionSim.monthly_step(world)
	if Prof.enabled: Prof.add("sim.ambition", _pt)
	if world.tick_count % 3 == 0:
		_pt = Time.get_ticks_usec() if Prof.enabled else 0
		CultureSim.spread_step(world)
		if Prof.enabled: Prof.add("sim.culture_q", _pt)
		_pt = Time.get_ticks_usec() if Prof.enabled else 0
		ReligionSim.spread_step(world)
		if Prof.enabled: Prof.add("sim.religion_q", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	_handle_food_crises(world)
	_check_abandoned(world)
	if Prof.enabled: Prof.add("sim.crises", _pt)
	# Quarterly strategic evaluation. Construction and expansion choices are
	# staggered so each realm reviews its works once a year during its quarter.
	if world.tick_count % 3 == 0:
		_pt = Time.get_ticks_usec() if Prof.enabled else 0
		StatecraftSim.quarterly_step(world)
		if Prof.enabled: Prof.add("sim.statecraft_q", _pt)
		for civ: CivilizationState in world.alive_civs():
			if (world.tick_count + civ.id * 3) % 12 == 0:
				_pt = Time.get_ticks_usec() if Prof.enabled else 0
				CivilizationAI.quarterly_step(world, civ)
				if Prof.enabled: Prof.add("sim.ai_q", _pt)
		_pt = Time.get_ticks_usec() if Prof.enabled else 0
		for civ: CivilizationState in world.alive_civs():
			if civ.alive:
				DiplomacySim.quarterly_ai(world, civ)
		if Prof.enabled: Prof.add("sim.diplo_q", _pt)
		_pt = Time.get_ticks_usec() if Prof.enabled else 0
		for civ: CivilizationState in world.alive_civs():
			if civ.alive:
				ConflictSim.ai_quarterly(world, civ)
		if Prof.enabled: Prof.add("sim.war_q", _pt)
	# Settle market prices once every flow of the month is known, including
	# army supply, construction purchases, and government demand.
	EconomySim.update_market_prices(world)
	# Annual institutional updates.
	if new_year:
		world._reach_cache.clear()
		_pt = Time.get_ticks_usec() if Prof.enabled else 0
		_annual_step(world)
		if Prof.enabled: Prof.add("sim.annual", _pt)


static func _annual_step(world: WorldState) -> void:
	var _pt: int = Time.get_ticks_usec() if Prof.enabled else 0
	PopulationSim.annual_step(world)
	if Prof.enabled: Prof.add("annual.population", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	for civ: CivilizationState in world.alive_civs():
		if civ.alive:
			AmbitionSim.annual_step(world, civ)
	if Prof.enabled: Prof.add("annual.ambition", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	for civ: CivilizationState in world.alive_civs():
		if civ.alive:
			CivilizationAI.annual_step(world, civ)
	if Prof.enabled: Prof.add("annual.ai", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	PoliticsSim.annual_step(world)
	if Prof.enabled: Prof.add("annual.politics", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	GovernmentSim.annual_step(world)
	if Prof.enabled: Prof.add("annual.government", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	StatecraftSim.annual_step(world)
	if Prof.enabled: Prof.add("annual.statecraft", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	CivilWarSim.annual_step(world)
	if Prof.enabled: Prof.add("annual.civil_war", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	CultureSim.annual_step(world)
	if Prof.enabled: Prof.add("annual.culture", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	ReligionSim.annual_step(world)
	if Prof.enabled: Prof.add("annual.religion", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	SocietySim.annual_step(world)
	IdentitySim.annual_step(world)
	if Prof.enabled: Prof.add("annual.society", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	TechnologySim.update_world_era(world, true)
	if Prof.enabled: Prof.add("annual.technology", _pt)
	# Prune old inactive routes.
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	var kept_routes: Array[TradeRouteState] = []
	for rt: TradeRouteState in world.trade_routes:
		if rt.active or world.year - rt.last_year <= 2:
			kept_routes.append(rt)
	world.trade_routes = kept_routes
	if Prof.enabled: Prof.add("annual.routes", _pt)
	_pt = Time.get_ticks_usec() if Prof.enabled else 0
	capture_yearly_snapshot(world)
	if Prof.enabled: Prof.add("annual.snapshot", _pt)


static func simulate_years(world: WorldState, years: int) -> void:
	for _y: int in range(years):
		for _m: int in range(12):
			advance_month(world)


static func _handle_food_crises(world: WorldState) -> void:
	for s: SettlementState in world.settlements:
		if s.food_crisis_cooldown > 0:
			s.food_crisis_cooldown -= 1
		var r: RegionState = world.region(s.region_id)
		if s.last_food_ratio < 0.62 and s.population >= 55.0 and s.food_crisis_cooldown <= 0:
			var pct: int = int(round(s.last_food_ratio * 100.0))
			var causes: Array[String] = ["Harvests and imports cover only %d%% of household food needs." % pct]
			var cause_ids: Array[int] = []
			if r != null and r.anomaly != "":
				causes.append("%s is cutting yields and raising prices." % r.anomaly_display())
				if r.anomaly_event > 0:
					cause_ids.append(r.anomaly_event)
			if r != null and r.soil_health < 0.78:
				causes.append("Soil health has slipped to %d%% after years of heavy cropping." % int(round(r.soil_health * 100.0)))
			if float(s.import_value) > 0.0:
				causes.append("Imports were not enough to close the gap.")
			var civ: CivilizationState = world.civ(s.civ_id)
			var grain_price: float = float(world.prices.get("grain", 2.0))
			var text: String = "Food stores in %s cover only %d%% of needs. Grain trades at %.1f gold against a base of 2.0, and poor households are already cutting meals." % [s.name, pct, grain_price]
			var eid: int = world.record_event("economy", "Hunger stalks %s" % s.name, text, 3 if s.last_food_ratio < 0.38 else 2, {
				"civ_ids": [s.civ_id] if civ != null else [], "settlement_id": s.id,
				"region_id": s.region_id, "location": s.name,
				"causes": causes, "cause_ids": cause_ids,
				"immediate": "Households eat through reserves. Satisfaction falls, migration rises, and deaths increase among the weakest.",
				"icon": "grain"
			})
			s.last_food_crisis_event = eid
			s.food_crisis_cooldown = 18
			s.add_history("Year %d — Hunger crisis (%d%% of food needs met)." % [world.year, pct])
		elif s.last_food_crisis_event > 0 and s.food_crisis_cooldown <= 0 and s.last_food_ratio >= 0.9:
			world.record_event("economy", "Food supply recovers in %s" % s.name,
				"Granaries and markets in %s again cover household needs. The worst of the shortage has passed." % s.name, 1, {
				"civ_ids": [s.civ_id], "settlement_id": s.id, "region_id": s.region_id, "location": s.name,
				"causes": ["Harvests, trade, or relief supplies closed the food gap."],
				"cause_ids": [s.last_food_crisis_event],
				"immediate": "Satisfaction recovers and migration eases.", "icon": "grain"})
			s.add_history("Year %d — Food supply recovered." % world.year)
			s.last_food_crisis_event = 0


static func _check_abandoned(world: WorldState) -> void:
	var to_check: Array[SettlementState] = world.settlements.duplicate()
	for s: SettlementState in to_check:
		if s.population < 15.0:
			ConstructionSim.abandon_settlement(world, s, "Population fell to %d after hunger, war, or emigration." % int(round(s.population)))


static func _trim_history(arr: Array[Dictionary], limit: int) -> void:
	# Keep every second entry plus the newest entry when the count is even, in
	# place and in the original order, without allocating a second array.
	var n: int = arr.size()
	if n <= limit:
		return
	var write: int = 0
	for read: int in range(0, n, 2):
		arr[write] = arr[read]
		write += 1
	if (n - 1) % 2 != 0:
		arr[write] = arr[n - 1]
		write += 1
	arr.resize(write)


static func capture_yearly_snapshot(world: WorldState) -> void:
	var snap_year: int = world.year if world.tick_count == 0 else world.year - 1
	var total_pop: float = 0.0
	var food_sum: float = 0.0
	var sat_sum: float = 0.0
	var production_sum: float = 0.0
	var active_settlements: int = 0
	for s: SettlementState in world.settlements:
		total_pop += s.population
		food_sum += s.last_food_ratio * s.population
		sat_sum += s.satisfaction * s.population
		production_sum += s.production_value
		active_settlements += 1
	var alive_count: int = 0
	var stability_sum: float = 0.0
	var techs_sum: int = 0
	var treasury_sum: float = 0.0
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		alive_count += 1
		stability_sum += c.stability
		techs_sum += c.techs.size()
		treasury_sum += c.treasury
	var land_count: int = 0
	var forest_sum: float = 0.0
	var pollution_sum: float = 0.0
	for r: RegionState in world.regions:
		if r.land:
			land_count += 1
			forest_sum += r.forest
			pollution_sum += r.pollution
	var trade_sum: float = 0.0
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			trade_sum += rt.value
	var active_wars: int = 0
	for w: WarState in world.wars:
		if w.active:
			active_wars += 1
	var active_armies: int = 0
	for a: ArmyState in world.armies:
		if a.active:
			active_armies += 1
	var active_revolts: int = 0
	for rv: RevoltState in world.revolts:
		if rv.status == "active":
			active_revolts += 1
	var entry: Dictionary = {
		"year": snap_year, "population": total_pop, "settlements": active_settlements,
		"civs": alive_count, "techs": techs_sum, "stability": stability_sum / float(maxi(1, alive_count)),
		# Satisfaction and food coverage are averages weighted by population.
		"satisfaction": sat_sum / maxf(1.0, total_pop),
		"food_index": food_sum / maxf(1.0, total_pop),
		"economy": production_sum, "prices": EconomySim.price_index(world) * 100.0,
		"grain_price": float(world.prices.get("grain", 2.0)),
		"forest": forest_sum / float(maxi(1, land_count)),
		"pollution": pollution_sum / float(maxi(1, land_count)),
		"trade": trade_sum, "wars": active_wars, "treasury": treasury_sum,
		"armies": active_armies, "battles_total": world.battles.size(),
		"revolts": active_revolts, "revolts_total": world.revolts.size(),
		"era_index": world.era_index, "era": world.era_name
	}
	var replaced: bool = false
	if not world.world_history.is_empty() and int(world.world_history[world.world_history.size() - 1].get("year", -1)) == snap_year:
		world.world_history[world.world_history.size() - 1] = entry
		replaced = true
	else:
		world.world_history.append(entry)
	_trim_history(world.world_history, 500)
	# Per-settlement snapshots for charts and local histories.
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var sentry: Dictionary = {
			"year": snap_year, "pop": s.population, "satisfaction": s.satisfaction,
			"food": s.last_food_ratio, "wealth": s.wealth, "production": s.production_value
		}
		if not s.history.is_empty() and int(s.history[s.history.size() - 1].get("year", -1)) == snap_year:
			s.history[s.history.size() - 1] = sentry
		else:
			s.history.append(sentry)
			_trim_history(s.history, 260)
	# Per-civilization snapshots.
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		var cpop: float = 0.0
		for sid: int in c.settlement_ids:
			var cs: SettlementState = world.settlement(sid)
			if cs != null and cs.civ_id == c.id:
				cpop += cs.population
		var centry: Dictionary = {
			"year": snap_year, "pop": cpop, "regions": world.region_count(c.id),
			"settlements": c.settlement_ids.size(), "treasury": c.treasury,
			"techs": c.techs.size(), "stability": c.stability, "military": c.military,
			"satisfaction": c.avg_satisfaction
		}
		if not c.history.is_empty() and int(c.history[c.history.size() - 1].get("year", -1)) == snap_year:
			c.history[c.history.size() - 1] = centry
		else:
			c.history.append(centry)
			_trim_history(c.history, 300)


static func power_cooldown_months(world: WorldState, power_id: String) -> int:
	if not POWERS.has(power_id):
		return 0
	var remaining_ticks: float = float(world.power_cooldowns.get(power_id, 0.0)) - float(world.tick_count)
	if remaining_ticks <= 0.0:
		return 0
	return int(ceil(remaining_ticks / 3.0))


## Resolves any map selection into the [region, settlement, civilization] a power acts on.
## Trade routes stand in for their first settlement; wars stand in for the selected side.
static func _resolve_power_selection(world: WorldState, selection: Dictionary) -> Array:
	var r: RegionState = null
	var s: SettlementState = null
	var civ: CivilizationState = null
	var sel_type: String = str(selection.get("type", "world"))
	var sel_id: int = int(selection.get("id", -1))
	match sel_type:
		"region":
			r = world.region(sel_id)
		"settlement":
			s = world.settlement(sel_id)
			if s != null:
				r = world.region(s.region_id)
		"route":
			for rt: TradeRouteState in world.trade_routes:
				if rt.id == sel_id:
					s = world.settlement(rt.a_settlement)
					if s != null:
						r = world.region(s.region_id)
					break
		"civ":
			civ = world.civ(sel_id)
		"notable":
			civ = world.civ(int(selection.get("civ_id", -1)))
		"war":
			var w: WarState = null
			for cand: WarState in world.wars:
				if cand.id == sel_id:
					w = cand
					break
			if w != null:
				civ = world.civ(int(selection.get("civ_id", w.attacker)))
	if s == null and r != null and r.settlement_id >= 0:
		s = world.settlement(r.settlement_id)
	if civ == null and s != null:
		civ = world.civ(s.civ_id)
	if civ == null and r != null and r.owner >= 0:
		civ = world.civ(r.owner)
	return [r, s, civ]


## Single source of truth for whether a power can target the current selection.
## The Powers dialog and apply_power both use this function.
static func power_target_status(world: WorldState, power_id: String, selection: Dictionary) -> Dictionary:
	if world == null or not POWERS.has(power_id):
		return {"ok": false, "hint": "Unknown power."}
	var pdef: Dictionary = POWERS[power_id]
	var target_type: String = str(pdef.get("target", "region"))
	var resolved: Array = _resolve_power_selection(world, selection)
	var r: RegionState = resolved[0]
	var s: SettlementState = resolved[1]
	var civ: CivilizationState = resolved[2]
	if target_type == "region":
		if r == null:
			return {"ok": false, "hint": "Select a land district (or a settlement in one) on the map first."}
		if not r.land:
			return {"ok": false, "hint": "Choose a land district, not open water."}
		return {"ok": true, "hint": "The current selection is a valid target."}
	if target_type == "settlement":
		if s == null:
			return {"ok": false, "hint": "Select a settlement (or a district with a settlement) on the map first."}
		return {"ok": true, "hint": "The current selection is a valid target."}
	if target_type == "civ":
		if civ == null or not civ.alive:
			return {"ok": false, "hint": "Select a realm, one of its settlements, a district it owns, a notable person, a trade route, or a war it fights."}
		return {"ok": true, "hint": "The current selection is a valid target."}
	return {"ok": false, "hint": "This power has no valid target type."}


static func apply_power(world: WorldState, power_id: String, selection: Dictionary) -> Dictionary:
	if not POWERS.has(power_id):
		return {"ok": false, "message": "Unknown power."}
	if str(world.settings.get("mode", "observer")) != "steward":
		return {"ok": false, "message": "Only the Steward role can use world powers."}
	var cd: int = power_cooldown_months(world, power_id)
	if cd > 0:
		return {"ok": false, "message": "%s is not ready for another %d months." % [str(POWERS[power_id]["name"]), cd]}
	var pdef: Dictionary = POWERS[power_id]
	var status: Dictionary = power_target_status(world, power_id, selection)
	if not bool(status.get("ok", false)):
		return {"ok": false, "message": str(status.get("hint", "Select a valid target first."))}
	var resolved: Array = _resolve_power_selection(world, selection)
	var r: RegionState = resolved[0]
	var s: SettlementState = resolved[1]
	var civ: CivilizationState = resolved[2]
	var loc_name: String = ""
	if s != null:
		loc_name = s.name
	elif r != null:
		loc_name = "%s district" % r.biome_display()
	else:
		loc_name = civ.name if civ != null else "Known World"
	var cooldown_ticks: int = int(pdef.get("cooldown_months", 24)) * 3
	match power_id:
		"rain":
			if r == null:
				return {"ok": false, "message": "Select a land region first."}
			var ended_drought: bool = r.anomaly == "drought"
			var old_event: int = r.anomaly_event if ended_drought else 0
			if ended_drought:
				r.anomaly = ""
				r.anomaly_months = 0
				r.anomaly_severity = 0.0
				r.anomaly_event = 0
			r.soil_health = minf(1.12, r.soil_health + 0.07)
			r.forest = minf(0.98, r.forest + 0.015)
			r.disaster_cooldown = maxi(r.disaster_cooldown, 4)
			if s != null:
				s.satisfaction = clampf(s.satisfaction + 0.035, 0.0, 1.0)
				s.add_history("Year %d — Gentle rains ended the drought." % world.year if ended_drought else "Year %d — Gentle rains nourished the fields." % world.year)
			var title: String = ("Gentle rains end the drought in %s" if ended_drought else "Gentle rains nourish %s") % loc_name
			world.record_event("environment", title, ("A soft, steady rain breaks the drought around %s. Wells rise and the soil drinks deep." if ended_drought else "A soft, steady rain falls over %s, refreshing soil and woodland.") % loc_name, 2, {
				"region_id": r.id, "settlement_id": s.id if s != null else -1,
				"civ_ids": [civ.id] if civ != null and s != null else [],
				"causes": ["A steward of the world called gentle rains."], "cause_ids": [old_event] if old_event > 0 else [],
				"immediate": "Soil health improves and fields recover.", "location": loc_name, "icon": "cloud"})
			world.power_cooldowns[power_id] = float(world.tick_count + cooldown_ticks)
			return {"ok": true, "message": "Gentle rains fall over %s%s." % [loc_name, "; the drought has ended" if ended_drought else ""], "cooldown_months": int(pdef["cooldown_months"])}
		"harvest":
			if s == null:
				return {"ok": false, "message": "Select a settlement first."}
			var grain: float = s.population * 0.16
			var veg: float = s.population * 0.07
			var meat: float = s.population * 0.025
			s.inventory["grain"] = float(s.inventory.get("grain", 0.0)) + grain
			s.inventory["vegetables"] = float(s.inventory.get("vegetables", 0.0)) + veg
			s.inventory["livestock"] = float(s.inventory.get("livestock", 0.0)) + meat
			if r != null:
				r.soil_health = minf(1.12, r.soil_health + 0.04)
			s.add_history("Year %d — A bountiful harvest filled the granaries." % world.year)
			world.record_event("environment", "Bountiful harvest blesses %s" % s.name,
				"Favourable weather and careful tending bring unusually full granaries to %s. Stores gain about %.0f units of food." % [s.name, grain + veg + meat],
				2, {"region_id": s.region_id, "settlement_id": s.id, "civ_ids": [s.civ_id],
				"causes": ["A steward of the world blessed the fields."],
				"immediate": "Food security improves and prices should ease.", "location": s.name, "icon": "grain"})
			world.power_cooldowns[power_id] = float(world.tick_count + cooldown_ticks)
			return {"ok": true, "message": "Bountiful harvest fills %s's granaries." % s.name, "cooldown_months": int(pdef["cooldown_months"])}
		"inspiration":
			if civ == null or not civ.alive:
				return {"ok": false, "message": "Select a living civilization first."}
			# After the full tree is mastered, insight serves the realm's active Great Work.
			if TechnologySim.is_fully_learned(civ):
				if civ.active_great_work == "":
					return {"ok": false, "message": "%s has mastered every known science and has no active Great Work to advance." % civ.name}
				var awid: String = civ.active_great_work
				var wname: String = str(GameData.great_works.get(awid, {}).get("name", awid))
				var boost_eid: int = world.record_event("culture", "A spark of insight reaches %s" % civ.name,
					"An unexpected flash of clarity spreads through the engineers and scholars of %s, advancing work on the %s." % [civ.name, wname],
					2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id,
					"causes": ["A steward of the world whispered an idea into careful minds."], "cause_ids": [civ.great_work_start_event] if civ.great_work_start_event > 0 else [],
					"immediate": "The %s gains 50 progress." % wname, "location": civ.name, "icon": "book"})
				var pres: Dictionary = ProgressSim.add_progress(world, civ, 50.0, boost_eid)
				world.power_cooldowns[power_id] = float(world.tick_count + cooldown_ticks)
				if bool(pres.get("completed", false)):
					return {"ok": true, "message": "Inspiration completes the %s in %s." % [wname, civ.name], "cooldown_months": int(pdef["cooldown_months"])}
				return {"ok": true, "message": "Inspiration advances %s's %s by 50 progress." % [civ.name, wname], "cooldown_months": int(pdef["cooldown_months"])}
			var focus: String = civ.research_focus
			if focus == "":
				focus = TechnologySim.choose_research_focus(world, civ)
				civ.research_focus = focus
			if focus == "":
				return {"ok": false, "message": "%s has already mastered every known art." % civ.name}
			civ.research[focus] = float(civ.research.get(focus, 0.0)) + 28.0
			world.record_event("culture", "A spark of insight reaches %s" % civ.name,
				"An unexpected flash of clarity spreads through the scholars of %s, advancing their work on %s." % [civ.name, GameData.tech_name(focus)],
				2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id,
				"causes": ["A steward of the world whispered an idea into careful minds."],
				"immediate": "Research on %s gains 28 points." % GameData.tech_name(focus), "location": civ.name, "icon": "book"})
			world.power_cooldowns[power_id] = float(world.tick_count + cooldown_ticks)
			return {"ok": true, "message": "Inspiration advances %s's study of %s." % [civ.name, GameData.tech_name(focus)], "cooldown_months": int(pdef["cooldown_months"])}
		"aid":
			if s == null:
				return {"ok": false, "message": "Select a settlement first."}
			var g_add: float = s.population * 0.16
			var c_add: float = s.population * 0.004
			s.inventory["grain"] = float(s.inventory.get("grain", 0.0)) + g_add
			s.inventory["vegetables"] = float(s.inventory.get("vegetables", 0.0)) + s.population * 0.05
			s.inventory["clothing"] = float(s.inventory.get("clothing", 0.0)) + c_add
			s.inventory["tools"] = float(s.inventory.get("tools", 0.0)) + 3.0
			s.inventory["timber"] = float(s.inventory.get("timber", 0.0)) + 10.0
			s.inventory["stone"] = float(s.inventory.get("stone", 0.0)) + 8.0
			if civ != null:
				civ.treasury += 12.0
			s.add_history("Year %d — An aid caravan arrived." % world.year)
			world.record_event("economy", "Aid caravans reach %s" % s.name,
				"Pack trains arrive in %s with grain, clothing, tools, timber, and a little coin for the treasury." % s.name,
				2, {"region_id": s.region_id, "settlement_id": s.id, "civ_ids": [s.civ_id],
				"causes": ["A steward of the world sent aid to the settlement."],
				"immediate": "Stores gain about %.0f units of food and emergency supplies." % (g_add + s.population * 0.05), "location": s.name, "icon": "cart"})
			world.power_cooldowns[power_id] = float(world.tick_count + cooldown_ticks)
			return {"ok": true, "message": "Aid supplies reach %s." % s.name, "cooldown_months": int(pdef["cooldown_months"])}
	return {"ok": false, "message": "Nothing happened."}


static func _settlement_food_imports(s: SettlementState) -> float:
	return 1.0 if float(s.import_value) > 0.0 else 0.0
