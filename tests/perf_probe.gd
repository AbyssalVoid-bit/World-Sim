extends SceneTree
## Developer timing probe for the monthly simulation loop.

func _init() -> void:
	GameData.load_all(true)
	var world: WorldState = WorldGen.generate(12345, {"size": "standard", "mode": "steward"})
	for y: int in range(25):
		Simulation.simulate_years(world, 1)
	print("settlements=", world.settlements.size(), " wars=", world.wars.size(), " routes=", world.trade_routes.size())
	var totals: Dictionary = {}
	for i: int in range(12):
		world.month += 1
		var new_year: bool = false
		if world.month >= 12:
			world.month = 0
			world.year += 1
			new_year = true
		world.tick_count += 1
		_tick(totals, "env", func() -> void: EnvironmentSim.monthly_step(world))
		_tick(totals, "economy", func() -> void: EconomySim.simulate_month(world))
		_tick(totals, "population", func() -> void: PopulationSim.simulate_month(world))
		_tick(totals, "technology", func() -> void: TechnologySim.simulate_month(world))
		_tick(totals, "conflict", func() -> void: ConflictSim.simulate_month(world))
		_tick(totals, "politics", func() -> void: PoliticsSim.administer_month(world))
		_tick(totals, "diplomacy", func() -> void: DiplomacySim.simulate_month(world))
		if world.tick_count % 3 == 0:
			_tick(totals, "ai_quarterly", func() -> void:
				for civ: CivilizationState in world.alive_civs():
					CivilizationAI.quarterly_step(world, civ))
			_tick(totals, "diplo_quarterly", func() -> void:
				for civ: CivilizationState in world.alive_civs():
					if civ.alive:
						DiplomacySim.quarterly_ai(world, civ))
			_tick(totals, "war_quarterly", func() -> void:
				for civ: CivilizationState in world.alive_civs():
					if civ.alive:
						ConflictSim.ai_quarterly(world, civ))
		if new_year:
			_tick(totals, "annual", func() -> void: Simulation._annual_step(world))
	print("totals ms over 12 months:")
	var arr: Array = []
	for k: String in totals:
		arr.append([k, float(totals[k]) / 1000.0])
	arr.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var sum: float = 0.0
	for e: Array in arr:
		print("  %-16s %8.1f ms" % [str(e[0]), float(e[1])])
		sum += float(e[1])
	print("  %-16s %8.1f ms" % ["TOTAL", sum])
	quit(0)


func _tick(totals: Dictionary, key: String, fn: Callable) -> void:
	var t0: int = Time.get_ticks_usec()
	fn.call()
	totals[key] = float(totals.get(key, 0.0)) + float(Time.get_ticks_usec() - t0)
