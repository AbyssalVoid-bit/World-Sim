class_name Explain
extends RefCounted
## Turns simulation state into short, plain-language causal explanations.
## These are the same conditions the AI and events use, so the story matches the mechanics.

const NEED_LABELS: Dictionary = {
	"food": "Food", "water": "Water", "housing": "Housing", "clothing": "Clothing",
	"comfort": "Home comforts", "health": "Health", "education": "Education",
	"security": "Security", "employment": "Work", "prosperity": "Prosperity",
	"community": "Community"
}


static func settlement_report(world: WorldState, s: SettlementState) -> Array[String]:
	var out: Array[String] = []
	if s == null:
		return out
	var r: RegionState = world.region(s.region_id)
	var civ: CivilizationState = world.civ(s.civ_id)
	# Food and environment
	if s.last_food_ratio < 0.96:
		var line: String = "Food covers %d%% of household needs; stores hold about %.1f months of grain-equivalent." % [int(round(s.last_food_ratio * 100.0)), s.food_months]
		if r != null and r.anomaly != "":
			line += " A %s is cutting yields." % r.anomaly_display().to_lower()
		out.append(line)
	else:
		out.append("Harvests and imports cover household food needs, with about %.1f months in store." % s.food_months)
	if r != null:
		if r.anomaly != "":
			out.append("%s is active here: production and water access are reduced until it passes." % r.anomaly_display())
		if r.soil_health < 0.8:
			out.append("Soil health has fallen to %d%% after years of intensive cropping." % int(round(r.soil_health * 100.0)))
		if r.pollution > 0.25:
			out.append("Pollution from mines and furnaces stands at %d%%, raising illness and lowering health." % int(round(r.pollution * 100.0)))
		if r.forest < r.forest_climax * 0.6:
			out.append("Forest cover is down to %d%% against a natural cover of %d%% after heavy cutting." % [int(round(r.forest * 100.0)), int(round(r.forest_climax * 100.0))])
	# Weakest needs
	var worst_keys: Array[String] = []
	var worst_vals: Array[float] = []
	for key: String in PopulationSim.NEED_WEIGHTS:
		var v: float = float(s.needs.get(key, 1.0))
		if worst_keys.size() < 2:
			worst_keys.append(key)
			worst_vals.append(v)
		else:
			var swap: int = -1
			if v < worst_vals[0]:
				swap = 0
			elif v < worst_vals[1]:
				swap = 1
			if swap >= 0:
				worst_vals[swap] = v
				worst_keys[swap] = key
	var weakness: Array[String] = []
	for i: int in range(worst_keys.size()):
		weakness.append("%s (%d%%)" % [str(NEED_LABELS.get(worst_keys[i], worst_keys[i])).to_lower(), int(round(worst_vals[i] * 100.0))])
	out.append("Satisfaction is %d%%. The weakest needs are %s." % [int(round(s.satisfaction * 100.0)), " and ".join(weakness)])
	# Economy
	if s.production_value > 0.0:
		var main_good: String = ""
		var best_value: float = -1.0
		for rid: String in s.last_production:
			if rid.begins_with("_"):
				continue
			var val: float = float(s.last_production[rid]) * float(world.prices.get(rid, 1.0))
			if val > best_value:
				best_value = val
				main_good = rid
		if main_good != "":
			out.append("Its economy is led by %s (about %.0f gold of monthly output in total)." % [GameData.resource_name(main_good).to_lower(), s.production_value])
	if s.import_value > 5.0:
		out.append("Imports cost about %.0f gold this month; exports earn about %.0f gold." % [s.import_value, s.export_value])
	if s.workforce > 0.0:
		if s.unemployment > 0.15:
			out.append("Work is scarce: %d%% of the workforce cannot find a job, weakening demand and satisfaction." % int(round(s.unemployment * 100.0)))
		elif s.jobs_total > s.workforce * 1.05:
			out.append("Jobs outnumber workers, so some workshops run short-handed and produce less.")
	if civ != null:
		if PoliticsSim.overstretch(world, civ) > 0.1:
			out.append("The realm is administratively overstretched; taxes are harder to collect and unrest grows.")
		if civ.tax_rate > 0.24:
			out.append("Taxes take %d%% of taxable income, pressing hard on farmers, laborers, and craftspeople." % int(round(civ.tax_rate * 100.0)))
		if s.taxes > 0.0:
			out.append("The settlement pays about %.0f gold in monthly taxes to %s." % [s.taxes, civ.name])
	if s.governor != null:
		out.append("Governor %s (statecraft %d/100) runs the district." % [s.governor.name, int(round(s.governor.skill("statecraft") * 100.0))])
	return out


static func civ_report(world: WorldState, civ: CivilizationState) -> Array[String]:
	var out: Array[String] = []
	if civ == null or not civ.alive:
		out.append("This civilization no longer exists as a living state.")
		return out
	out.append("Average satisfaction is %d%%; food security is %d%%." % [int(round(civ.avg_satisfaction * 100.0)), int(round(civ.food_security * 100.0))])
	var worst_class: String = ""
	var worst_sat: float = 2.0
	for cid: String in civ.class_satisfaction:
		var share: float = float(civ.classes.get(cid, 0.0))
		if share > 0.04 and float(civ.class_satisfaction[cid]) < worst_sat:
			worst_sat = float(civ.class_satisfaction[cid])
			worst_class = cid
	if worst_class != "":
		out.append("The most disaffected group is %s at %d%% satisfaction (share %d%%)." % [GameData.class_display(worst_class).to_lower(), int(round(worst_sat * 100.0)), int(round(float(civ.classes.get(worst_class, 0.0)) * 100.0))])
	var over: float = PoliticsSim.overstretch(world, civ)
	var load: float = PoliticsSim.admin_load(world, civ)
	if over > 0.05:
		out.append("Administration is overloaded: load %.1f against capacity %.1f (%d%% overstretch)." % [load, civ.admin_capacity, int(round(over * 100.0))])
	else:
		out.append("Administration is keeping pace: load %.1f against capacity %.1f." % [load, civ.admin_capacity])
	var focus: String = GameData.tech_name(civ.research_focus) if civ.research_focus != "" else ""
	if focus != "":
		out.append("Research produces %.1f points a month toward %s." % [TechnologySim.research_points(world, civ), focus])
	if civ.last_tax_income > 0.0 or civ.last_expenses > 0.0:
		out.append("The treasury holds %.0f gold; last month it collected %.0f in taxes and spent %.0f on administration and the army." % [civ.treasury, civ.last_tax_income, civ.last_expenses])
	var best_ally: CivilizationState = null
	var best_rel: float = -999.0
	var worst_enemy: CivilizationState = null
	var worst_rel: float = 999.0
	for other: CivilizationState in world.civs:
		if other.id == civ.id or not other.alive:
			continue
		var rel: float = civ.relation_with(other.id)
		if rel > best_rel:
			best_rel = rel
			best_ally = other
		if rel < worst_rel:
			worst_rel = rel
			worst_enemy = other
	if best_ally != null and worst_enemy != null and best_ally.id != worst_enemy.id:
		out.append("Closest friend: %s (relations %d). Greatest rival: %s (relations %d)." % [best_ally.name, int(round(best_rel)), worst_enemy.name, int(round(worst_rel))])
	if civ.stability < 0.4:
		out.append("Stability is low at %d%%; legitimacy stands at %d%% and unrest at %d%%." % [int(round(civ.stability * 100.0)), int(round(civ.legitimacy * 100.0)), int(round(civ.unrest * 100.0))])
	if civ.ruler != null:
		out.append("%s rules as %s (age %d, %s)." % [civ.ruler.name, civ.ruler_title(), civ.ruler.age, civ.ruler.trait_names().to_lower()])
	return out


static func world_report(world: WorldState) -> Array[String]:
	var out: Array[String] = []
	var pop: float = 0.0
	for s: SettlementState in world.settlements:
		pop += s.population
	out.append("%d people live in %d settlements across %d living civilizations." % [int(round(pop)), world.settlements.size(), world.alive_civs().size()])
	out.append("%s: civilizations have mastered %d of %d arts and sciences in total." % [world.era_name, _total_techs(world), GameData.technologies.size()])
	var grain_price: float = float(world.prices.get("grain", 2.0))
	out.append("Grain trades at %.1f gold per unit (base 2.0); the overall price level is %d%% of base." % [grain_price, int(round(EconomySim.price_index(world) * 100.0))])
	var active_wars: int = 0
	for w: WarState in world.wars:
		if w.active:
			active_wars += 1
	var active_routes: int = 0
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			active_routes += 1
	out.append("%d wars and %d active trade routes link the world." % [active_wars, active_routes])
	return out


static func _total_techs(world: WorldState) -> int:
	var n: int = 0
	for c: CivilizationState in world.civs:
		if c.alive:
			n += c.techs.size()
	return n


static func region_report(world: WorldState, r: RegionState) -> Array[String]:
	var out: Array[String] = []
	if r == null:
		return out
	if not r.land:
		out.append("This is %s water." % ("a freshwater lake" if r.lake else "open ocean"))
		return out
	out.append("%s with average temperature %.0f°C and about %d mm of rain a year." % [r.biome_display(), r.temperature, int(r.rainfall)])
	out.append("Effective soil fertility is %d%% (natural %d%%, soil health %d%%)." % [int(round(r.effective_fertility() * 100.0)), int(round(r.base_fertility * 100.0)), int(round(r.soil_health * 100.0))])
	out.append("Forest cover is %d%% (natural cover %d%%); %s." % [int(round(r.forest * 100.0)), int(round(r.forest_climax * 100.0)), "a river runs through the district" if r.river else "no river crosses the district"])
	var best_dep: String = ""
	var best_val: float = 0.0
	for key: String in r.deposits:
		if float(r.deposits[key]) > best_val:
			best_val = float(r.deposits[key])
			best_dep = key
	if best_val > 0.1:
		out.append("Richest mineral deposit: %s at %d%% richness." % [GameData.resource_name(best_dep).to_lower(), int(round(best_val * 100.0))])
	if r.pollution > 0.1:
		out.append("Pollution stands at %d%%." % int(round(r.pollution * 100.0)))
	if r.anomaly != "":
		out.append("%s active: severity %d%%, about %d months remaining." % [r.anomaly_display(), int(round(r.anomaly_severity * 100.0)), r.anomaly_months])
	return out
