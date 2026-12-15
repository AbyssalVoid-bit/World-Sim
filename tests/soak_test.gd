extends SceneTree
## WORLDSEED historical soak test (standalone entry point).
## Run: godot --headless --path . --script res://tests/soak_test.gd
## Runs deterministic small and large worlds for 400 simulated years in parallel
## worker processes and checks numeric, price, population, technology, diplomacy,
## war, market, chronicle, save round-trip, and long-run determinism invariants.

const SoakCore = preload("res://tests/soak_core.gd")


func _init() -> void:
	GameData.load_all(true)
	var summary: Dictionary = SoakCore.run_all_parallel()
	print("=== WORLDSEED historical soak ===")
	print(SoakCore.format_summary(summary))
	var failed: int = 0
	var total: int = 0
	for c: Variant in summary.get("checks", []):
		var cd: Dictionary = c
		total += 1
		var ok: bool = bool(cd.get("ok", false))
		if not ok:
			failed += 1
		print("%s [%s] %s%s" % ["PASS" if ok else "FAIL", str(cd.get("profile", "?")), str(cd.get("name", "?")), (" — " + str(cd.get("detail", ""))) if not ok or str(cd.get("profile", "")) == "all" else ""])
	for r: Variant in summary.get("reports", []):
		var rd: Dictionary = r
		var m: Dictionary = rd.get("metrics", {})
		print("metrics %s: %s" % [str(rd.get("id", "?")), JSON.stringify(m)])
	print("SOAK TOTAL: %d passed, %d failed in %.1fs" % [total - failed, failed, float(summary.get("elapsed_ms", 0)) / 1000.0])
	quit(0 if failed == 0 else 1)
