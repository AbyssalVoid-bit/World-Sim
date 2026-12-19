class_name SaveManager
extends RefCounted
## Save slots, autosave, metadata, atomic writes with .bak recovery, and settings.
## Files are JSON so they can be inspected and survive engine updates.

const FORMAT_NAME: String = "worldseed_save"
const SAVE_VERSION: int = 1
const SLOT_KEYS: Array[String] = ["1", "2", "3", "4", "5", "6"]
const AUTO_KEY: String = "auto"
const DEFAULT_SETTINGS: Dictionary = {
	"high_contrast": false, "colorblind": false, "reduced_motion": false,
	"speed": 1, "font_scale": 1.0, "last_slot": "",
	"graphics_quality": "high", "population_limit": 0, "show_citizens": true,
	"show_weather": true, "shadows": true, "foliage_density": 1.0,
	"render_scale": 1.0, "rich_people": true, "auto_performance": true
}

static var base_dir: String = "user://saves"
static var settings_path: String = "user://settings.json"
static var _slot_info_cache: Dictionary = {}


static func configure_for_tests(dir_path: String) -> void:
	# Keeps automated tests away from real player saves.
	base_dir = dir_path
	settings_path = dir_path.path_join("settings.json")
	_slot_info_cache.clear()


static func _dir_global() -> String:
	var g: String = ProjectSettings.globalize_path(base_dir)
	DirAccess.make_dir_recursive_absolute(g)
	return g


static func _file_name(key: String) -> String:
	return "save_%s.json" % key


static func _meta_for(world: WorldState) -> Dictionary:
	var pop: float = 0.0
	for s: SettlementState in world.settlements:
		pop += s.population
	var alive: Array[CivilizationState] = world.alive_civs()
	return {
		"world_name": world.world_name, "seed_value": world.seed_value,
		"year": world.year, "month": world.month, "population": int(round(pop)),
		"settlements": world.settlements.size(), "civs_alive": alive.size(),
		"civs_total": world.civs.size(), "era_name": world.era_name,
		"mode": str(world.settings.get("mode", "steward")),
		"player_civ_id": int(world.settings.get("player_civ_id", -1)),
		"saved_at": int(Time.get_unix_time_from_system()),
		"save_version": SAVE_VERSION
	}


static func save_game(world: WorldState, key: String, label: String = "") -> Dictionary:
	_slot_info_cache.erase(key)
	if world == null:
		return {"ok": false, "message": "There is no world to save."}
	if not SLOT_KEYS.has(key) and key != AUTO_KEY:
		return {"ok": false, "message": "Unknown save slot."}
	world.capture_rng_states()
	var dir_g: String = _dir_global()
	var fname: String = _file_name(key)
	var tmp_name: String = fname + ".tmp"
	var bak_name: String = fname + ".bak"
	var meta: Dictionary = _meta_for(world)
	if label != "":
		meta["label"] = label
	var world_dict: Dictionary = world.to_dict()
	# JSON floats lose low-order precision, so an exact binary copy rides along.
	# The readable JSON world remains the fallback if the blob is ever damaged.
	var blob: String = Marshalls.raw_to_base64(var_to_bytes(world_dict))
	var payload: Dictionary = {
		"format": FORMAT_NAME, "save_version": SAVE_VERSION,
		"meta": meta, "world": world_dict,
		"world_blob": blob, "world_blob_hash": blob.sha256_text()
	}
	var text: String = JSON.stringify(payload)
	var f: FileAccess = FileAccess.open(dir_g.path_join(tmp_name), FileAccess.WRITE)
	if f == null:
		return {"ok": false, "message": "Could not write the save file."}
	f.store_string(text)
	f.close()
	# Verify the temporary file parses before replacing the real save.
	var check: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir_g.path_join(tmp_name)))
	if typeof(check) != TYPE_DICTIONARY or str((check as Dictionary).get("format", "")) != FORMAT_NAME:
		DirAccess.remove_absolute(dir_g.path_join(tmp_name))
		return {"ok": false, "message": "The save did not verify and was not kept."}
	var dir: DirAccess = DirAccess.open(dir_g)
	if dir == null:
		return {"ok": false, "message": "Could not open the save folder."}
	var final_path: String = dir_g.path_join(fname)
	if FileAccess.file_exists(final_path):
		# Keep the previous good save as a backup.
		if FileAccess.file_exists(dir_g.path_join(bak_name)):
			DirAccess.remove_absolute(dir_g.path_join(bak_name))
		DirAccess.copy_absolute(final_path, dir_g.path_join(bak_name))
	var err: Error = dir.rename(tmp_name, fname)
	if err != OK:
		return {"ok": false, "message": "Could not finish writing the save file (error %d)." % int(err)}
	return {"ok": true, "message": "Saved.", "meta": meta, "key": key}


static func autosave(world: WorldState) -> Dictionary:
	return save_game(world, AUTO_KEY, "Autosave")


static func _parse_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "message": "missing"}
	var text: String = FileAccess.get_file_as_string(path)
	if text.strip_edges() == "":
		return {"ok": false, "message": "empty file"}
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return {"ok": false, "message": "damaged file"}
	var data: Variant = parser.data
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "message": "damaged file"}
	var root: Dictionary = data
	if str(root.get("format", "")) != FORMAT_NAME:
		return {"ok": false, "message": "not a Worldseed save"}
	var ver: int = int(root.get("save_version", 0))
	if ver > SAVE_VERSION:
		return {"ok": false, "message": "This save was made by a newer version of Worldseed."}
	if ver < 1:
		return {"ok": false, "message": "This save is too old to read."}
	if root.has("meta") and typeof(root["meta"]) != TYPE_DICTIONARY:
		return {"ok": false, "message": "damaged file"}
	if root.has("world_blob") and typeof(root["world_blob"]) != TYPE_STRING:
		return {"ok": false, "message": "the save has damaged world data"}
	if root.has("world_blob_hash") and typeof(root["world_blob_hash"]) != TYPE_STRING:
		return {"ok": false, "message": "the save has damaged world data"}
	var has_world: bool = false
	if typeof(root.get("world")) == TYPE_DICTIONARY:
		var wd: Dictionary = root["world"]
		has_world = typeof(wd.get("regions")) == TYPE_ARRAY and typeof(wd.get("civs")) == TYPE_ARRAY
	# An intact, hash-verified binary copy can rescue a badly damaged readable world.
	var has_blob: bool = typeof(root.get("world_blob")) == TYPE_STRING and str(root.get("world_blob", "")) != ""
	if not has_world and not has_blob:
		return {"ok": false, "message": "the save is incomplete"}
	return {"ok": true, "root": root}


static func _inspect_file(path: String) -> Dictionary:
	var parsed: Dictionary = _parse_file(path)
	if not bool(parsed["ok"]):
		return {"ok": false, "message": str(parsed.get("message", "unknown error")), "root": {}, "world_dict": {}}
	var root: Dictionary = parsed["root"] as Dictionary
	var world_dict: Dictionary = _read_world_dict(root)
	var problem: String = WorldState.validate_dict(world_dict)
	if problem != "":
		return {"ok": false, "message": problem, "root": root, "world_dict": {}}
	return {"ok": true, "message": "", "root": root, "world_dict": world_dict}


static func _read_world_dict(root: Dictionary) -> Dictionary:
	var ver: int = int(root.get("save_version", 0))
	if ver < SAVE_VERSION:
		root = _migrate(root)
	# Prefer the exact binary copy when it is present and intact.
	var blob_v: Variant = root.get("world_blob", "")
	if typeof(blob_v) == TYPE_STRING and str(blob_v) != "":
		var blob: String = str(blob_v)
		var expected_hash: String = str(root.get("world_blob_hash", ""))
		if expected_hash != "" and blob.sha256_text() == expected_hash:
			var bytes: PackedByteArray = Marshalls.base64_to_raw(blob)
			if not bytes.is_empty():
				var decoded: Variant = bytes_to_var(bytes)
				if typeof(decoded) == TYPE_DICTIONARY and (decoded as Dictionary).has("regions"):
					return decoded
	# Readable JSON fallback when the exact blob is missing or damaged.
	var world_v: Variant = root.get("world", {})
	if typeof(world_v) == TYPE_DICTIONARY:
		return world_v
	return {}


static func _migrate(root: Dictionary) -> Dictionary:
	# Placeholder for future save migrations. Version 1 is the first format.
	return root


static func load_slot(key: String, allow_backup: bool = true) -> Dictionary:
	if not SLOT_KEYS.has(key) and key != AUTO_KEY:
		return {"ok": false, "message": "Unknown save slot.", "world": null}
	var dir_g: String = _dir_global()
	var fname: String = _file_name(key)
	var primary: Dictionary = _inspect_file(dir_g.path_join(fname))
	var chosen: Dictionary = primary
	var used_backup: bool = false
	if not bool(primary["ok"]) and allow_backup:
		var backup: Dictionary = _inspect_file(dir_g.path_join(fname + ".bak"))
		if bool(backup["ok"]):
			chosen = backup
			used_backup = true
		elif not (primary["root"] as Dictionary).is_empty() or (backup["root"] as Dictionary).is_empty():
			chosen = primary
		else:
			chosen = backup
	if not bool(chosen["ok"]):
		return {"ok": false, "message": "Save could not be loaded: %s." % str(chosen.get("message", "unknown error")), "world": null}
	var world: WorldState = WorldState.from_dict(chosen["world_dict"] as Dictionary)
	if world == null or world.regions.is_empty() or world.civs.is_empty():
		return {"ok": false, "message": "The save data is incomplete.", "world": null}
	if world.settlements.is_empty():
		return {"ok": false, "message": "The save has no living settlements.", "world": null}
	# Rebuild settlement ownership lists, but trust saved service values, stocks,
	# and modifiers as-is so a loaded game continues along the exact same
	# timeline. Older saves that lack persisted modifiers get them refreshed.
	world.rebuild_civ_settlement_lists()
	# Fill deep-simulation fields only when an older save lacks them.
	CultureSim.ensure_world(world)
	ReligionSim.ensure_world(world)
	SocietySim.ensure_world(world)
	IdentitySim.ensure_world(world)
	StatecraftSim.ensure_world(world)
	PlanetSim.ensure_world(world)
	ProgressSim.ensure_monuments(world)
	for c: CivilizationState in world.civs:
		if c.modifiers.is_empty():
			Effects.refresh(c)
	world.capture_rng_states()
	world._trade_partners_sig = ""
	world._reach_cache.clear()
	return {"ok": true, "world": world, "recovered": used_backup,
		"message": "Save was damaged; the previous good backup was restored." if used_backup else ""}


static func _file_sig(path: String) -> String:
	if not FileAccess.file_exists(path):
		return "missing"
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "unreadable"
	var sz: int = f.get_length()
	f.close()
	return "%d:%d" % [sz, FileAccess.get_modified_time(path)]


static func _inspect_file_meta(path: String) -> Dictionary:
	# Slot lists only need to know whether a save is structurally sound and its
	# metadata. Validate the readable world first and skip the expensive blob
	# hash/decode path unless the readable world is damaged (then the exact
	# loader check decides whether the binary copy rescues it).
	var parsed: Dictionary = _parse_file(path)
	if not bool(parsed["ok"]):
		return {"ok": false, "message": str(parsed.get("message", "unknown error")), "root": {}, "world_dict": {}}
	var root: Dictionary = parsed["root"] as Dictionary
	var world_v: Variant = root.get("world", {})
	if typeof(world_v) == TYPE_DICTIONARY:
		var wd: Dictionary = world_v
		if WorldState.validate_dict(wd) == "":
			return {"ok": true, "message": "", "root": root, "world_dict": wd}
	return _inspect_file(path)


static func slot_info(key: String) -> Dictionary:
	var dir_g: String = _dir_global()
	var fname: String = _file_name(key)
	var primary_path: String = dir_g.path_join(fname)
	var backup_path: String = dir_g.path_join(fname + ".bak")
	var sig: String = _file_sig(primary_path) + "|" + _file_sig(backup_path)
	if _slot_info_cache.has(key) and str((_slot_info_cache[key] as Dictionary).get("sig", "")) == sig:
		return ((_slot_info_cache[key] as Dictionary)["info"] as Dictionary).duplicate(true)
	var info: Dictionary = {"key": key, "exists": false, "valid": false, "corrupt": false, "backup_ok": false, "meta": {}}
	var primary: Dictionary = _inspect_file_meta(primary_path)
	if bool(primary["ok"]):
		# A healthy primary is enough for the slot list; the backup is only
		# parsed when it is needed to describe a damaged slot.
		info["exists"] = true
		info["valid"] = true
		info["meta"] = (primary["root"] as Dictionary).get("meta", {})
	else:
		var backup: Dictionary = _inspect_file_meta(backup_path)
		var backup_good: bool = bool(backup["ok"])
		info["backup_ok"] = backup_good
		if backup_good:
			info["exists"] = true
			info["corrupt"] = true
			info["valid"] = true
			info["meta"] = (backup["root"] as Dictionary).get("meta", {})
		elif FileAccess.file_exists(primary_path):
			info["exists"] = true
			info["corrupt"] = true
	_slot_info_cache[key] = {"sig": sig, "info": info}
	return info.duplicate(true)


static func list_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: String in SLOT_KEYS:
		out.append(slot_info(key))
	return out


static func latest_key() -> String:
	var best_key: String = ""
	var best_time: int = -1
	for key: String in ([AUTO_KEY] + SLOT_KEYS):
		var info: Dictionary = slot_info(key)
		if bool(info["valid"]):
			var t: int = int((info["meta"] as Dictionary).get("saved_at", 0))
			if t > best_time:
				best_time = t
				best_key = key
	return best_key


static func delete_slot(key: String) -> void:
	_slot_info_cache.erase(key)
	if not SLOT_KEYS.has(key) and key != AUTO_KEY:
		return
	var dir_g: String = _dir_global()
	for suffix: String in ["", ".bak", ".tmp"]:
		var p: String = dir_g.path_join(_file_name(key) + suffix)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


static func load_settings() -> Dictionary:
	var out: Dictionary = DEFAULT_SETTINGS.duplicate(true)
	if FileAccess.file_exists(settings_path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(settings_path))
		if typeof(data) == TYPE_DICTIONARY:
			for k: Variant in data:
				if out.has(str(k)):
					var dv: Variant = out[str(k)]
					var sv: Variant = data[k]
					if typeof(dv) == TYPE_BOOL:
						out[str(k)] = bool(sv)
					elif typeof(dv) == TYPE_STRING:
						out[str(k)] = str(sv)
					else:
						out[str(k)] = float(sv)
	out["font_scale"] = clampf(float(out.get("font_scale", 1.0)), 0.85, 1.3)
	out["speed"] = clampi(int(out.get("speed", 1)), 0, 3)
	out["population_limit"] = clampi(int(out.get("population_limit", 0)), 0, 500000)
	if not ["low", "medium", "high", "custom"].has(str(out.get("graphics_quality", "high"))):
		out["graphics_quality"] = "high"
	out["foliage_density"] = clampf(float(out.get("foliage_density", 1.0)), 0.2, 1.0)
	out["render_scale"] = clampf(float(out.get("render_scale", 1.0)), 0.55, 1.0)
	return out


static func save_settings(settings: Dictionary) -> void:
	var data: Dictionary = DEFAULT_SETTINGS.duplicate(true)
	for k: Variant in data:
		if settings.has(k):
			data[str(k)] = settings[k]
	var f: FileAccess = FileAccess.open(settings_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
