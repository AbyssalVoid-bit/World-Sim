extends SceneTree
## Quick developer smoke test (also runnable with --headless --script).

func _init() -> void:
	var t0: int = Time.get_ticks_msec()
	var loaded: bool = GameData.load_all(true)
	print("GameData loaded: ", loaded, " error: ", GameData.load_error())
	if not loaded:
		quit(1)
		return
	var world: WorldState = WorldGen.generate(12345, {"size": "standard", "mode": "steward"})
	var land: int = 0
	var lakes: int = 0
	var rivers: int = 0
	for r: RegionState in world.regions:
		if r.land:
			land += 1
		if r.lake:
			lakes += 1
		if r.river:
			rivers += 1
	print("World: ", world.world_name, " ", world.width, "x", world.height, " land=", land, " lakes=", lakes, " rivers=", rivers, " civs=", world.civs.size(), " settlements=", world.settlements.size())
	for c: CivilizationState in world.civs:
		var s: SettlementState = world.settlement(c.capital_id)
		print("  ", c.name, " | ", c.culture_name, " | ", c.government, " | ", c.ruler.name, " | pop=", int(s.population), " | buildings=", s.buildings.keys().size(), " | treasury=", snappedf(c.treasury, 0.1))
	print("gen ms=", Time.get_ticks_msec() - t0)
	var t1: int = Time.get_ticks_msec()
	for i: int in range(12):
		Simulation.advance_month(world)
	print("After 1 year: pop=", int(_world_pop(world)), " events=", world.events.size(), " routes=", world.trade_routes.size(), " wars=", world.wars.size(), " ms=", Time.get_ticks_msec() - t1)
	for c: CivilizationState in world.civs:
		var s: SettlementState = world.settlement(c.capital_id)
		if s == null:
			continue
		print("  ", c.name, " pop=", int(s.population), " sat=", snappedf(s.satisfaction, 0.01), " food=", snappedf(s.last_food_ratio, 0.01), " months=", snappedf(s.food_months, 0.1), " wealth=", snappedf(s.wealth, 0.1), " treasury=", snappedf(c.treasury, 0.1), " stab=", snappedf(c.stability, 0.01), " techs=", c.techs.size(), " focus=", c.research_focus, " progress=", snappedf(float(c.research.get(c.research_focus, 0.0)), 0.1))
	print("grain price=", snappedf(float(world.prices.get("grain", 0.0)), 0.01), " food=", snappedf(float(world.prices.get("food", 0.0)), 0.01), " events=", world.events.size())
	print("last events:")
	for i: int in range(maxi(0, world.events.size() - 6), world.events.size()):
		var e: Dictionary = world.events[i]
		print("  [", e["year"], "/", e["month"], "] ", e["title"], " :: ", str(e["text"]).substr(0, 110))
	print("total ms=", Time.get_ticks_msec() - t0)
	quit(0)


func _world_pop(world: WorldState) -> float:
	var p: float = 0.0
	for s: SettlementState in world.settlements:
		p += s.population
	return p
