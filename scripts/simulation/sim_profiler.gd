extends RefCounted
## Optional low-overhead timing hooks used by tests/perf_bench.gd.
## Nothing is recorded unless enabled is set to true by a benchmark.

static var enabled: bool = false
static var totals: Dictionary = {}
static var calls: Dictionary = {}


static func reset() -> void:
	totals.clear()
	calls.clear()


static func add(key: String, t0_usec: int) -> void:
	if not enabled:
		return
	totals[key] = float(totals.get(key, 0.0)) + float(Time.get_ticks_usec() - t0_usec)
	calls[key] = int(calls.get(key, 0)) + 1


static func report(min_ms: float = 0.0) -> Array:
	var rows: Array = []
	for key: String in totals:
		var ms: float = float(totals[key]) / 1000.0
		if ms >= min_ms:
			rows.append([key, ms, int(calls.get(key, 0))])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	return rows
