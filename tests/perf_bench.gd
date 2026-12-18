extends SceneTree
## Permanent performance benchmark for WORLDSEED.
## Run: godot --headless --path . --script res://tests/perf_bench.gd
## Optional flags: --only=plus_1_month,plus_1_year,...  --single-thread
##                 --out=/tmp/worldseed_perf.json
## The full suite includes a 1,000-year stress run and can take several
## minutes. Each scenario uses a fixed seed and reports real measured times.

var _only: Array[String] = []
var _out_path: String = ""
var _single_thread: bool = false
var _results: Array = []


func _init() -> void:
	_run.call_deferred()


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			for part: String in arg.substr(7).split(","):
				if part != "":
					_only.append(part)
		elif arg.begins_with("--out="):
			_out_path = arg.substr(6)
		elif arg == "--single-thread":
			_single_thread = true


func _run() -> void:
	_parse_args()
	GameData.load_all(true)
	if _single_thread:
		PopulationSim.use_threads = false
		EconomySim.use_threads = false
		CivilizationAI.use_threads = false
	print("WORLDSEED perf_bench | threads=%s | godot=%s" % ["single" if _single_thread else "parallel", Engine.get_version_info().get("string", "?")])
	var t_all: int = Time.get_ticks_msec()
	if _want("plus_1_month"):
		_bench_fresh("plus_1_month", 4242, {"size": "standard", "mode": "observer"}, 1)
	if _want("plus_1_year"):
		_bench_fresh("plus_1_year", 4242, {"size": "standard", "mode": "observer"}, 12)
	if _want("plus_10_years"):
		_bench_fresh("plus_10_years", 4242, {"size": "standard", "mode": "observer"}, 120)
	if _want("plus_100_years"):
		_bench_fresh("plus_100_years", 4242, {"size": "standard", "mode": "observer"}, 1200)
	if _want("plus_1000_years"):
		_bench_fresh("plus_1000_years", 4242, {"size": "small", "mode": "observer"}, 12000)
	if _want("large_population"):
		_bench_large_population()
	if _want("many_civs"):
		_bench_many_civs()
	if _want("large_history"):
		_bench_large_history()
	_write_results(Time.get_ticks_msec() - t_all)
	quit(0)


func _want(name: String) -> bool:
	return _only.is_empty() or _only.has(name)


func _bench_fresh(name: String, seed_value: int, settings: Dictionary, months: int) -> void:
	var world: WorldState = WorldGen.generate(seed_value, settings)
	_run_timed(name, world, months)


func _bench_large_population() -> void:
	# Grow a dense population first, then measure ten more years.
	var world: WorldState = WorldGen.generate(4242, {"size": "standard", "mode": "observer"})
	for _i: int in range(1200):
		Simulation.advance_month(world)
	var pop_before: float = _population(world)
	_run_timed("large_population", world, 120, "(%d years warm-up, population %s)" % [100, _fmt_int(pop_before)])


func _bench_many_civs() -> void:
	# Maximum map and the largest allowed number of civilizations.
	var world: WorldState = WorldGen.generate(777, {"size": "large", "width": 64, "height": 42, "civ_count": 9, "mode": "observer"})
	for _i: int in range(300):
		Simulation.advance_month(world)
	_run_timed("many_civs", world, 120, "(64x42 map, %d civilizations before timed run)" % world.alive_civs().size())


func _bench_large_history() -> void:
	# A century-old world with a large chronicle and long economic history.
	var world: WorldState = WorldGen.generate(4242, {"size": "standard", "mode": "observer"})
	for _i: int in range(1200):
		Simulation.advance_month(world)
	_run_timed("large_history", world, 24, "(%d years warm-up, %d events before timed run)" % [100, world.events.size()])


func _run_timed(name: String, world: WorldState, months: int, note: String = "") -> void:
	var mem_before: int = OS.get_static_memory_usage()
	var t_start: int = Time.get_ticks_usec()
	var worst_usec: int = 0
	var worst_index: int = 0
	var sum_usec: int = 0
	var count: int = maxi(1, months)
	var sample: Dictionary = {}
	var progress_every: int = 1200
	if count >= 6000:
		progress_every = 1200
	elif count >= 1200:
		progress_every = 240
	else:
		progress_every = 0
	for i: int in range(months):
		var m0: int = Time.get_ticks_usec()
		Simulation.advance_month(world)
		var dt: int = Time.get_ticks_usec() - m0
		sum_usec += dt
		if dt > worst_usec:
			worst_usec = dt
			worst_index = i + 1
		if progress_every > 0 and (i + 1) % progress_every == 0:
			print("  ... %s: %d / %d months (avg %.2f ms/mo)" % [name, i + 1, months, float(sum_usec) / 1000.0 / float(i + 1)])
		if months <= 120 and i < 12:
			sample["m%d_ms" % (i + 1)] = snappedf(float(dt) / 1000.0, 0.001)
	var total_usec: int = Time.get_ticks_usec() - t_start
	var mem_after: int = OS.get_static_memory_usage()
	var avg_ms: float = float(sum_usec) / 1000.0 / float(count)
	var entry: Dictionary = {
		"scenario": name,
		"months": months,
		"wall_ms": snappedf(float(total_usec) / 1000.0, 0.01),
		"avg_month_ms": snappedf(avg_ms, 0.001),
		"worst_month_ms": snappedf(float(worst_usec) / 1000.0, 0.001),
		"worst_month_index": worst_index,
		"ms_per_simulated_month": snappedf(avg_ms, 0.001),
		"simulated_months_per_sec": snappedf(1000.0 / maxf(avg_ms, 0.0001), 0.1),
		"static_mem_before_mb": snappedf(float(mem_before) / 1048576.0, 0.01),
		"static_mem_after_mb": snappedf(float(mem_after) / 1048576.0, 0.01),
		"year_reached": world.year,
		"settlements": world.settlements.size(),
		"population": int(round(_population(world))),
		"civs_alive": world.alive_civs().size(),
		"wars_total": world.wars.size(),
		"trade_routes": world.trade_routes.size(),
		"events": world.events.size(),
		"armies": world.armies.size(),
		"note": note,
	}
	if not sample.is_empty():
		entry["sample_months"] = sample
	_results.append(entry)
	print("RESULT %s: %d months in %.1f ms | avg %.3f ms/mo | worst %.3f ms (month %d) | %.2f ms memory delta | pop %s | civs %d | settlements %d | events %d | routes %d %s" % [
		name, months, entry["wall_ms"], entry["avg_month_ms"], entry["worst_month_ms"], worst_index,
		float(mem_after - mem_before) / 1048576.0, _fmt_int(float(entry["population"])), int(entry["civs_alive"]),
		int(entry["settlements"]), int(entry["events"]), int(entry["trade_routes"]), note])


func _population(world: WorldState) -> float:
	var p: float = 0.0
	for s: SettlementState in world.settlements:
		p += s.population
	return p


func _fmt_int(v: float) -> String:
	return str(int(round(v)))


func _write_results(elapsed_ms: int) -> void:
	print("TOTAL benchmark wall: %.1f s" % (float(elapsed_ms) / 1000.0))
	var summary: Dictionary = {
		"threads": "single" if _single_thread else "parallel",
		"godot": Engine.get_version_info().get("string", "?"),
		"total_wall_ms": snappedf(float(elapsed_ms) / 1000.0, 0.01),
		"results": _results,
	}
	var json_text: String = JSON.stringify(summary, "  ")
	if _out_path != "":
		var f: FileAccess = FileAccess.open(_out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(json_text)
			f.close()
			print("Wrote ", _out_path)
	else:
		print("JSON_BEGIN")
		print(json_text)
		print("JSON_END")
