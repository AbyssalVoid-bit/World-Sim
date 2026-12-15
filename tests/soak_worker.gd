extends SceneTree
## Worker process for one historical soak profile.
## Spawned by soak_core.gd / soak_test.gd with:
##   godot --headless --path . --script res://tests/soak_worker.gd -- --profile=N --out=/path/report.json

const SoakCore = preload("res://tests/soak_core.gd")


func _init() -> void:
	var idx: int = -1
	var out_path: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):
			idx = int(arg.trim_prefix("--profile="))
		elif arg.begins_with("--out="):
			out_path = arg.trim_prefix("--out=")
	if idx < 0 or idx >= SoakCore.PROFILES.size() or out_path == "":
		print("soak_worker: expected --profile=N --out=PATH")
		quit(2)
		return
	var report: Dictionary = SoakCore.run_profile(idx)
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		print("soak_worker: could not write report to %s" % out_path)
		quit(3)
		return
	f.store_string(JSON.stringify(report))
	f.close()
	quit(0)
