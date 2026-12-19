class_name GodToolsPanel
extends VBoxContainer
## Builds the God Mode tool drawer. Every button calls a real GodMode,
## ReligionSim, CultureSim or GovernmentSim action on the current world.

var app: Node = null
var overlay: Node = null
var draft: Dictionary = {}
var body: VBoxContainer = null
var _civ_id: int = -1
var _sid: int = -1
var _rid: int = -1
var _army_id: int = -1
var _battle_id: int = -1
var _revolt_id: int = -1


func setup(app_ref: Node, overlay_ref: Node, draft_ref: Dictionary, body_ref: VBoxContainer) -> void:
	app = app_ref
	overlay = overlay_ref
	draft = draft_ref
	body = body_ref
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_build()


# ----------------------------- TARGETS ------------------------------------

static func resolve_civ(app_ref: Node, world: WorldState) -> CivilizationState:
	if app_ref == null or world == null:
		return null
	var sel: Dictionary = app_ref.selection
	var t: String = str(sel.get("type", "world"))
	var id: int = int(sel.get("id", -1))
	match t:
		"civ":
			var c: CivilizationState = world.civ(id)
			return c if c != null and c.alive else null
		"settlement", "building":
			var s: SettlementState = world.settlement(int(sel.get("sid", id)))
			if s == null:
				return null
			var sc: CivilizationState = world.civ(s.civ_id)
			return sc if sc != null and sc.alive else null
		"citizen":
			var cs: SettlementState = world.settlement(int(sel.get("sid", -1)))
			if cs == null:
				cs = SocietySim.citizen_settlement(world, id)
			if cs == null:
				return null
			var cc: CivilizationState = world.civ(cs.civ_id)
			return cc if cc != null and cc.alive else null
		"notable":
			var nc: CivilizationState = world.civ(int(sel.get("civ_id", -1)))
			return nc if nc != null and nc.alive else null
		"region":
			var r: RegionState = world.region(id)
			if r != null and r.owner >= 0:
				var oc: CivilizationState = world.civ(r.owner)
				return oc if oc != null and oc.alive else null
		"war":
			for w: WarState in world.wars:
				if w.id == id:
					var wc: CivilizationState = world.civ(w.attacker)
					if wc != null and wc.alive:
						return wc
			return null
		"army":
			var ga: ArmyState = world.army(id)
			if ga != null:
				var gc: CivilizationState = world.civ(ga.civ_id)
				return gc if gc != null and gc.alive else null
			return null
		"battle":
			var gb: BattleState = world.battle(id)
			if gb != null:
				var gbc: CivilizationState = world.civ(gb.attacker_civ)
				if gbc == null or not gbc.alive:
					gbc = world.civ(gb.defender_civ)
				return gbc if gbc != null and gbc.alive else null
			return null
		"revolt":
			var gr: RevoltState = world.revolt(id)
			if gr != null:
				var grc: CivilizationState = world.civ(gr.parent_civ)
				if grc == null or not grc.alive:
					grc = world.civ(gr.rebel_civ)
				return grc if grc != null and grc.alive else null
			return null
		"route":
			for rt: TradeRouteState in world.trade_routes:
				if rt.id == id:
					var tc: CivilizationState = world.civ(rt.a_civ)
					if tc != null and tc.alive:
						return tc
			return null
	return null


static func resolve_settlement(app_ref: Node, world: WorldState) -> SettlementState:
	if app_ref == null or world == null:
		return null
	var sel: Dictionary = app_ref.selection
	var t: String = str(sel.get("type", "world"))
	var id: int = int(sel.get("id", -1))
	match t:
		"settlement", "building":
			return world.settlement(int(sel.get("sid", id)))
		"citizen":
			var s: SettlementState = world.settlement(int(sel.get("sid", -1)))
			if s == null:
				s = SocietySim.citizen_settlement(world, id)
			return s
		"region":
			var r: RegionState = world.region(id)
			if r != null and r.settlement_id >= 0:
				return world.settlement(r.settlement_id)
			return null
		"notable":
			var c: CivilizationState = world.civ(int(sel.get("civ_id", -1)))
			if c != null and c.alive:
				return world.settlement(c.capital_id)
			return null
		"civ":
			var c2: CivilizationState = world.civ(id)
			if c2 != null and c2.alive:
				return world.settlement(c2.capital_id)
		"army":
			var ga2: ArmyState = world.army(id)
			if ga2 != null:
				var gr2: RegionState = world.region(ga2.region_id)
				if gr2 != null and gr2.settlement_id >= 0:
					return world.settlement(gr2.settlement_id)
		"battle":
			var gb2: BattleState = world.battle(id)
			if gb2 != null:
				var gbr: RegionState = world.region(gb2.region_id)
				if gbr != null and gbr.settlement_id >= 0:
					return world.settlement(gbr.settlement_id)
		"revolt":
			var grv: RevoltState = world.revolt(id)
			if grv != null:
				return world.settlement(grv.seed_settlement_id)
	return null


static func resolve_region(app_ref: Node, world: WorldState) -> RegionState:
	if app_ref == null or world == null:
		return null
	var sel: Dictionary = app_ref.selection
	var t: String = str(sel.get("type", "world"))
	var id: int = int(sel.get("id", -1))
	match t:
		"region":
			return world.region(id)
		"settlement", "building":
			var s: SettlementState = world.settlement(int(sel.get("sid", id)))
			return world.region(s.region_id) if s != null else null
		"citizen":
			var cs: SettlementState = world.settlement(int(sel.get("sid", -1)))
			if cs == null:
				cs = SocietySim.citizen_settlement(world, id)
			return world.region(cs.region_id) if cs != null else null
		"notable":
			var c: CivilizationState = world.civ(int(sel.get("civ_id", -1)))
			if c != null and c.alive:
				var cap: SettlementState = world.settlement(c.capital_id)
				if cap != null:
					return world.region(cap.region_id)
		"civ":
			var c2: CivilizationState = world.civ(id)
			if c2 != null and c2.alive:
				var cap2: SettlementState = world.settlement(c2.capital_id)
				if cap2 != null:
					return world.region(cap2.region_id)
		"army":
			var ga3: ArmyState = world.army(id)
			if ga3 != null:
				return world.region(ga3.region_id)
		"battle":
			var gb3: BattleState = world.battle(id)
			if gb3 != null:
				return world.region(gb3.region_id)
		"revolt":
			var gr3: RevoltState = world.revolt(id)
			if gr3 != null:
				var grs: SettlementState = world.settlement(gr3.seed_settlement_id)
				if grs != null:
					return world.region(grs.region_id)
			if gr3 != null and not gr3.region_ids.is_empty():
				return world.region(gr3.region_ids[0])
	return null


func _selection_text(world: WorldState) -> String:
	var civ: CivilizationState = resolve_civ(app, world)
	if civ == null:
		return "No realm selected. Click a realm, settlement, citizen, district or notable on the map."
	var txt: String = "Realm: %s" % civ.name
	var s: SettlementState = resolve_settlement(app, world)
	if s != null:
		txt += "  ·  Settlement: %s" % s.name
	var r: RegionState = resolve_region(app, world)
	if r != null:
		txt += "  ·  District: %d,%d (%s)" % [r.x + 1, r.y + 1, r.biome_display()]
	if _army_id >= 0:
		var sa_t: ArmyState = world.army(_army_id)
		if sa_t != null:
			var pin_prefix: String = "Pinned army" if str(app.selection.get("type", "")) != "army" else "Army"
			txt += "  ·  %s: %s (%d soldiers)" % [pin_prefix, sa_t.display_name(), int(round(sa_t.strength))]
	if _battle_id >= 0:
		var sb_t: BattleState = world.battle(_battle_id)
		if sb_t != null:
			txt += "  ·  Battle: %s" % sb_t.title(world)
	if _revolt_id >= 0:
		var sr_t: RevoltState = world.revolt(_revolt_id)
		if sr_t != null:
			txt += "  ·  Revolt: %s" % sr_t.cause_text()
	return txt


# ----------------------------- BUILD --------------------------------------

func _build() -> void:
	var world: WorldState = app.world
	var civ: CivilizationState = resolve_civ(app, world)
	var sel_settle: SettlementState = resolve_settlement(app, world)
	var sel_region: RegionState = resolve_region(app, world)
	_civ_id = civ.id if civ != null else -1
	_sid = sel_settle.id if sel_settle != null else -1
	_rid = sel_region.id if sel_region != null else -1
	_army_id = -1
	_battle_id = -1
	_revolt_id = -1
	var gsel_t: String = str(app.selection.get("type", ""))
	var gsel_id: int = int(app.selection.get("id", -1))
	if gsel_t == "army":
		_army_id = gsel_id
		# A different army must start from its own target, not the destination
		# picked for the previous army.
		if str(draft.get("pinned_army_id", "")) != str(gsel_id):
			draft.erase("army_dest")
		draft["pinned_army_id"] = str(gsel_id)
	elif gsel_t in ["region", "settlement", "building", "citizen"]:
		# Selecting a map destination must not drop the army the player just
		# picked. Keep it pinned while a district or settlement is selected so
		# it can be marched, besieged, strengthened or disbanded from here.
		var pin_id: int = int(str(draft.get("pinned_army_id", "-1")))
		if pin_id >= 0:
			var pin_army: ArmyState = world.army(pin_id)
			if pin_army != null and pin_army.active:
				_army_id = pin_id
			else:
				draft.erase("pinned_army_id")
				draft.erase("army_dest")
	else:
		# Selecting a realm, battle, revolt, war or notable is not a map
		# destination; release the pin so army actions cannot hit a stale unit.
		draft.erase("pinned_army_id")
		draft.erase("army_dest")
	if gsel_t == "battle":
		_battle_id = gsel_id
	elif gsel_t == "revolt":
		_revolt_id = gsel_id
	elif gsel_t == "war":
		var gw: WarState = world.war(gsel_id)
		if gw != null and gw.is_civil_war:
			_revolt_id = gw.revolt_id
	var sel_card: PanelContainer = UIKit.card(12, 10)
	var sel_v: VBoxContainer = UIKit.vbox(3)
	sel_card.add_child(sel_v)
	sel_v.add_child(UIKit.label("CURRENT TARGET", 10, UITheme.faint()))
	var stxt: Label = UIKit.wrapped(_selection_text(world), 12, UITheme.text())
	sel_v.add_child(stxt)
	if civ != null and sel_region != null:
		sel_v.add_child(UIKit.label("%s · %s · %s" % [GameData.government_name(civ.government), SocietySim.society_name(civ.society_type), ReligionSim.religion_name(world, civ.religion_id)], 11, UITheme.dim()))
	add_child(sel_card)
	if not app.is_god():
		var warn: PanelContainer = UIKit.card(12, 10)
		warn.add_child(UIKit.wrapped("God Mode tools are available only in a God Mode world. Start a new world and choose the God role to reshape reality directly.", 12, UITheme.warn()))
		add_child(warn)
		return
	_build_creation(world, civ, sel_region)
	_build_realm_tools(world, civ, sel_settle)
	_build_military(world, civ, sel_region)
	_build_terrain_tools(world, sel_region)
	_build_faith_culture(world, civ)
	_build_government(world, civ)
	_build_tech_law(world, civ)
	_build_diplomacy(world, civ)
	_build_events(world, civ, sel_settle)
	_build_great_works(world, civ)


func _build_great_works(world: WorldState, civ: CivilizationState) -> void:
	var v: VBoxContainer = _add_card("Great Works and monuments", "Raise a Great Work at once in the selected realm's capital. Its monument appears on the map and in the settlement panel, and the realm gains its effects and prestige.")
	var opts: Array = []
	for wid: String in GameData.great_works:
		opts.append([wid, str(GameData.great_works[wid].get("name", wid.capitalize()))])
	opts.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]) < str(b[1]))
	if opts.is_empty():
		v.add_child(UIKit.dim_label("No Great Works are defined in this world."))
		return
	var default_work: String = str(opts[0][0])
	if civ != null:
		var all_done: bool = true
		for item: Array in opts:
			if not bool(civ.great_works.get(str(item[0]), false)):
				default_work = str(item[0])
				all_done = false
				break
		if all_done:
			v.add_child(UIKit.dim_label("Every Great Work already stands in this realm."))
			return
	_option_row(v, "Great Work", "great_work", opts, default_work)
	v.add_child(UIKit.wrapped("A divine command completes the work at once and leaves any project already under construction untouched. A work the realm has already completed cannot be raised twice.", 11, UITheme.faint()))
	_flow(v, [
		["Raise Great Work", "primary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var chosen: String = str(draft.get("great_work", ""))
			if chosen == "":
				chosen = default_work
			_run(GodMode.raise_great_work(world, _civ_id, chosen))],
	])


func _add_card(title_text: String, desc: String = "") -> VBoxContainer:
	var card: PanelContainer = UIKit.card(14, 11)
	var v: VBoxContainer = UIKit.vbox(7)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(v)
	v.add_child(UIKit.section(title_text))
	if desc != "":
		v.add_child(UIKit.wrapped(desc, 11, UITheme.faint()))
	add_child(card)
	return v


func _field_row(parent: Control, label_text: String, key: String, placeholder: String = "", width: int = 260) -> LineEdit:
	var row: HBoxContainer = UIKit.hbox(8)
	var l: Label = UIKit.label(label_text, 12, UITheme.dim())
	l.custom_minimum_size = Vector2(150, 0)
	row.add_child(l)
	var edit: LineEdit = LineEdit.new()
	edit.text = str(draft.get(key, ""))
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.custom_minimum_size = Vector2(width, 32)
	edit.add_theme_font_override("font", UITheme.body_font())
	edit.add_theme_font_size_override("font_size", UITheme.fs(12))
	edit.add_theme_color_override("font_color", UITheme.text())
	edit.add_theme_color_override("font_placeholder_color", UITheme.faint())
	edit.add_theme_color_override("caret_color", UITheme.accent())
	edit.add_theme_stylebox_override("normal", UIKit.sb(UITheme.inset(), UITheme.border(), 6, 1, 9, 6))
	edit.add_theme_stylebox_override("focus", UIKit.sb(UITheme.inset(), UITheme.accent(), 6, 1, 9, 6))
	var k: String = key
	edit.text_changed.connect(func(t: String) -> void: draft[k] = t)
	row.add_child(edit)
	parent.add_child(row)
	return edit


func _option_row(parent: Control, label_text: String, key: String, options: Array, default_id: String = "") -> OptionButton:
	var row: HBoxContainer = UIKit.hbox(8)
	var l: Label = UIKit.label(label_text, 12, UITheme.dim())
	l.custom_minimum_size = Vector2(150, 0)
	row.add_child(l)
	var ob: OptionButton = OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.custom_minimum_size = Vector2(240, 32)
	ob.add_theme_font_override("font", UITheme.body_font())
	ob.add_theme_font_size_override("font_size", UITheme.fs(12))
	ob.add_theme_color_override("font_color", UITheme.text())
	ob.add_theme_color_override("font_hover_color", UITheme.accent())
	var ids: Array[String] = []
	var current: String = str(draft.get(key, default_id))
	var selected_idx: int = 0
	for item: Array in options:
		var oid: String = str(item[0])
		ob.add_item(str(item[1]), ids.size())
		ids.append(oid)
		if oid == current:
			selected_idx = ids.size() - 1
	if not ids.is_empty():
		ob.select(selected_idx)
		if not draft.has(key) or not ids.has(current):
			draft[key] = ids[selected_idx]
	ob.set_meta("ids", ids)
	var k: String = key
	var ids_ref: Array[String] = ids
	ob.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < ids_ref.size():
			draft[k] = ids_ref[idx])
	row.add_child(ob)
	parent.add_child(row)
	return ob


func _flow(parent: Control, buttons: Array) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item: Array in buttons:
		var text: String = str(item[0])
		var variant: String = str(item[1])
		var cb: Callable = item[2]
		var tooltip: String = str(item[3]) if item.size() > 3 else ""
		var b: Button = UIKit.small_button(text, variant, 11)
		b.custom_minimum_size = Vector2(0, 30)
		b.tooltip_text = tooltip
		b.pressed.connect(cb)
		flow.add_child(b)
	parent.add_child(flow)
	return flow


func _num(key: String, fallback: float) -> float:
	var raw: String = str(draft.get(key, "")).strip_edges()
	if raw.is_valid_float():
		return float(raw)
	return fallback


func _run(res: Dictionary, select: Dictionary = {}) -> void:
	if bool(res.get("ok", false)) and not select.is_empty():
		app.set_selection(select)
	app.god_result(res)


func _need_civ() -> Dictionary:
	if _civ_id < 0:
		return {"ok": false, "message": "Select a realm on the map first."}
	return {"ok": true}


func _clear_army_pin() -> void:
	draft.erase("pinned_army_id")
	draft.erase("army_dest")
	if overlay != null:
		overlay.refresh_current()


# ----------------------------- CREATION -----------------------------------

func _build_creation(world: WorldState, civ: CivilizationState, region: RegionState) -> void:
	var v: VBoxContainer = _add_card("Create and destroy", "Raise a brand new realm on free land, destroy the selected realm, or plant a city, claim a district or change a population.")
	_field_row(v, "New realm name", "new_civ_name", "Leave blank to generate a name")
	var cultures: Array = []
	for cid: String in GameData.cultures:
		cultures.append([cid, str(GameData.cultures[cid].get("name", cid.capitalize()))])
	cultures.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]) < str(b[1]))
	_option_row(v, "Culture", "new_civ_culture", cultures, str(cultures[0][0]) if not cultures.is_empty() else "")
	var govs: Array = []
	for gid: String in GameData.governments:
		govs.append([gid, str(GameData.governments[gid].get("name", gid.capitalize()))])
	govs.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]) < str(b[1]))
	_option_row(v, "Government", "new_civ_gov", govs, "monarchy" if GameData.governments.has("monarchy") else str(govs[0][0]) if not govs.is_empty() else "")
	_field_row(v, "Starting people", "new_civ_pop", "240")
	var rid: int = _rid
	_flow(v, [
		["Create Realm", "primary", func() -> void:
			var cid: String = str(draft.get("new_civ_culture", ""))
			var res: Dictionary = GodMode.create_civilization(world, {
				"name": str(draft.get("new_civ_name", "")),
				"culture_id": cid,
				"government": str(draft.get("new_civ_gov", "monarchy")),
				"population": _num("new_civ_pop", 240.0),
				"region_id": rid
			})
			var next: Dictionary = {}
			if bool(res.get("ok", false)) and res.has("civ_id"):
				next = {"type": "civ", "id": int(res["civ_id"])}
			_run(res, next), "Creates a realm with a capital, faith, culture, society and citizens on the selected district or the best free land."],
		["Destroy Selected Realm", "danger", func() -> void:
			var guard: Dictionary = _need_civ()
			if not bool(guard["ok"]):
				_run(guard)
				return
			_run(GodMode.destroy_civilization(world, _civ_id)), "Removes the selected realm from the world. Its settlements are abandoned."],
	])
	var sid: int = _sid
	_flow(v, [
		["Found Settlement", "secondary", func() -> void:
			var guard: Dictionary = _need_civ()
			if not bool(guard["ok"]):
				_run(guard)
				return
			var res: Dictionary = GodMode.found_settlement(world, _civ_id, rid, str(draft.get("new_settle_name", "")), _num("new_civ_pop", 120.0))
			var next: Dictionary = {}
			if bool(res.get("ok", false)) and res.has("settlement_id"):
				next = {"type": "settlement", "id": int(res["settlement_id"])}
			_run(res, next), "Found a new settlement for the selected realm in the selected land district."],
		["Claim District", "secondary", func() -> void:
			var guard: Dictionary = _need_civ()
			if not bool(guard["ok"]):
				_run(guard)
				return
			_run(GodMode.claim_region(world, _civ_id, rid)), "Brings the selected land district under the selected realm's rule."],
	])
	_field_row(v, "New settlement name", "new_settle_name", "Leave blank to generate")
	_section_gap(v)


func _section_gap(parent: Control) -> void:
	parent.add_child(UIKit.spacer(false, Vector2(0, 2)))


# ----------------------------- ARMIES AND CIVIL WARS -----------------------

func _build_military(world: WorldState, civ: CivilizationState, region: RegionState) -> void:
	var v: VBoxContainer = _add_card("Armies and civil wars", "Spawn, strengthen, disband and command armies; trigger a real breakaway revolt, resolve it, or bring an outside realm into a civil war. Select an army to pin it, then choose a destination in the list or click a district or settlement on the map. Select a realm or district to spawn or trigger a revolt.")
	# --- selected army / spawn controls ---
	var gsel_type: String = str(app.selection.get("type", ""))
	var sel_army: ArmyState = world.army(_army_id) if _army_id >= 0 else null
	if _army_id >= 0:
		if sel_army != null and sel_army.active:
			var aciv: CivilizationState = world.civ(sel_army.civ_id)
			var acmd: NotablePerson = ArmySim.commander_of(world, sel_army)
			var army_lead: String = "Selected army" if gsel_type == "army" else "Pinned army (map destination selected)"
			v.add_child(UIKit.wrapped("%s: %s — %s, %d soldiers, morale %d%%, supply %d%%. Commander %s." % [army_lead, sel_army.display_name(), aciv.name if aciv != null else "?", int(round(sel_army.strength)), int(round(sel_army.morale * 100.0)), int(round(sel_army.supply * 100.0)), acmd.name if acmd != null else "none"], 11, UITheme.accent()))
		else:
			v.add_child(UIKit.wrapped("The selected army is no longer active. Select a living army on the map.", 11, UITheme.warn()))
	else:
		v.add_child(UIKit.wrapped("No army selected. Spawn a new army for the current realm at the selected district (or its capital), or select an army on the map to command it.", 11, UITheme.faint()))
	_field_row(v, "Soldiers / reinforcement", "army_amount", "120")
	if civ != null:
		var rid_a: int = region.id if region != null and region.land else -1
		_flow(v, [
			["Spawn Army Here", "primary", func() -> void:
				if _civ_id < 0:
					_run(_need_civ())
					return
				var res: Dictionary = GodMode.spawn_army(world, {"civ_id": _civ_id, "region_id": rid_a, "strength": _num("army_amount", 120.0)})
				var next: Dictionary = {}
				if bool(res.get("ok", false)) and res.has("army_id"):
					next = {"type": "army", "id": int(res["army_id"])}
				_run(res, next), "Recruits soldiers from the selected realm's population (with a divine fill if needed) and raises a new army at the selected district or capital. It holds its post until you command it."],
			["Spawn 3 Armies", "secondary", func() -> void:
				if _civ_id < 0:
					_run(_need_civ())
					return
				var last_res: Dictionary = {}
				for _i: int in range(3):
					last_res = GodMode.spawn_army(world, {"civ_id": _civ_id, "region_id": rid_a, "strength": _num("army_amount", 120.0) * 0.6})
				_run(last_res), "Musters three smaller armies for the selected realm."]
		])
	else:
		v.add_child(UIKit.wrapped("Select a realm or district to spawn an army.", 11, UITheme.faint()))
	# Destination picker for the selected / pinned army. Keeps the army target
	# usable even when no foreign district is selected on the map.
	if sel_army != null and sel_army.active:
		var dest_list: Array = []
		var dest_seen: Dictionary = {}
		var selection_is_dest: bool = gsel_type in ["region", "settlement", "building", "citizen"]
		var preferred: int = -1
		if selection_is_dest and _rid >= 0:
			preferred = _rid
		elif sel_army.target_region_id >= 0:
			preferred = sel_army.target_region_id
		elif sel_army.region_id >= 0:
			preferred = sel_army.region_id
		if preferred >= 0 and world.region(preferred) != null:
			var pr: RegionState = world.region(preferred)
			var pr_s: SettlementState = world.settlement(pr.settlement_id) if pr.settlement_id >= 0 else null
			var pr_txt: String = ("Selected: " if selection_is_dest else "Current / ordered target: ") + (pr_s.name if pr_s != null else "%s district %d,%d" % [pr.biome_display(), pr.x + 1, pr.y + 1])
			dest_list.append([str(preferred), pr_txt])
			dest_seen[preferred] = true
		for s_opt: SettlementState in world.settlements:
			if s_opt.region_id < 0 or s_opt.population <= 0.0 or dest_seen.has(s_opt.region_id):
				continue
			var ociv: CivilizationState = world.civ(s_opt.civ_id)
			dest_list.append([str(s_opt.region_id), "%s — %s" % [s_opt.name, ociv.name if ociv != null else "unclaimed"]])
			dest_seen[s_opt.region_id] = true
		if not dest_list.is_empty():
			var default_dest: String = str(preferred) if dest_seen.has(preferred) else str(dest_list[0][0])
			var cur_dest: String = str(draft.get("army_dest", ""))
			if selection_is_dest and _rid >= 0:
				draft["army_dest"] = str(_rid)
				default_dest = str(_rid)
			elif not cur_dest.is_valid_int() or not dest_seen.has(int(cur_dest)):
				draft["army_dest"] = default_dest
			_option_row(v, "March / siege destination", "army_dest", dest_list, default_dest)
	_flow(v, [
		["Strengthen +", "secondary", func() -> void:
			if _army_id < 0:
				_run({"ok": false, "message": "Select an army on the map first."})
				return
			_run(GodMode.strengthen_army(world, _army_id, _num("army_amount", 60.0))), "Adds reinforcements to the selected army and raises its morale and supply."],
		["March to Destination", "primary", func() -> void:
			if _army_id < 0:
				_run({"ok": false, "message": "Select an army on the map first."})
				return
			var dest_id: int = int(str(draft.get("army_dest", "-1"))) if str(draft.get("army_dest", "-1")).is_valid_int() else -1
			if dest_id < 0:
				_run({"ok": false, "message": "Select a destination district on the map or pick one in the destination list."})
				return
			var march_army: ArmyState = world.army(_army_id)
			if march_army != null and march_army.besieging_settlement_id >= 0:
				ArmySim._lift_siege(world, march_army, false)
			_run(GodMode.move_army(world, _army_id, dest_id)), "Orders the pinned army to march to the chosen destination along a real land path."],
		["Besiege Destination", "secondary", func() -> void:
			if _army_id < 0:
				_run({"ok": false, "message": "Select an army on the map first."})
				return
			var dest_id2: int = int(str(draft.get("army_dest", "-1"))) if str(draft.get("army_dest", "-1")).is_valid_int() else -1
			var dest_reg: RegionState = world.region(dest_id2) if dest_id2 >= 0 else null
			if dest_reg == null:
				_run({"ok": false, "message": "Pick a destination district with a settlement first."})
				return
			if dest_reg.settlement_id < 0:
				_run({"ok": false, "message": "That destination has no settlement to besiege. Pick a settlement or its district."})
				return
			_run(GodMode.command_army(world, _army_id, dest_id2, "siege", dest_reg.settlement_id)), "Orders the pinned army to march on the destination and besiege its settlement if it is hostile."],
		["Hold Position", "ghost", func() -> void:
			if _army_id < 0:
				_run({"ok": false, "message": "Select a living army first."})
				return
			var hold_army: ArmyState = world.army(_army_id)
			if hold_army == null or not hold_army.active:
				_run({"ok": false, "message": "Select a living army first."})
				return
			_run(GodMode.command_army(world, _army_id, hold_army.region_id, "hold")), "Cancels the army's current order and keeps it in its district, including refusing to join a siege there."],
		["Disband Army", "danger", func() -> void:
			if _army_id < 0:
				_run({"ok": false, "message": "Select an army on the map first."})
				return
			_run(GodMode.disband_army(world, _army_id), {})]
	])
	if sel_army != null and sel_army.active and gsel_type != "army":
		_flow(v, [["Clear Pinned Army", "ghost", func() -> void: _clear_army_pin(), "Releases the army pinned from the last selection so army buttons need a fresh army selection."]])
	# --- civil wars ---
	var causes_opts: Array = [["auto", "Automatic (from society, faith, class, stability)"], ["autonomy", "Autonomy / frontier grievance"], ["class", "Class revolt"], ["religious", "Religious minority uprising"], ["pretender", "Pretender / legitimacy crisis"]]
	v.add_child(UIKit.spacer(true, Vector2(0, 4)))
	v.add_child(UIKit.section("Civil war and rebellion"))
	_option_row(v, "Revolt cause", "revolt_cause", causes_opts, "auto")
	_field_row(v, "Rebel name (optional)", "rebel_name", "Leave blank to name after the breakaway capital")
	var trigger_btns: Array = []
	trigger_btns.append(["Trigger Revolt", "danger", func() -> void:
		if _civ_id < 0:
			_run(_need_civ())
			return
		var args: Dictionary = {"cause": str(draft.get("revolt_cause", "auto")), "rebel_name": str(draft.get("rebel_name", ""))}
		if _rid >= 0:
			args["region_id"] = _rid
		else:
			args["settlement_id"] = _sid
		var res: Dictionary = GodMode.trigger_civil_war(world, _civ_id, args)
		var next: Dictionary = {}
		if bool(res.get("ok", false)) and res.has("revolt_id"):
			next = {"type": "revolt", "id": int(res["revolt_id"])}
		_run(res, next), "Spawns a real breakaway realm with territory, a capital, a ruler, an army and a civil war against the selected realm."])
	_flow(v, trigger_btns)
	var rev_options: Array = []
	for rv: RevoltState in world.revolts:
		var rp: CivilizationState = world.civ(rv.parent_civ)
		var rb: CivilizationState = world.civ(rv.rebel_civ)
		rev_options.append([str(rv.id), "%s vs %s — %s (%s)" % [rb.name if rb != null else "Rebels", rp.name if rp != null else "Parent", rv.cause_text(), rv.outcome_label()]])
	if rev_options.is_empty():
		v.add_child(UIKit.wrapped("No revolts have occurred yet. Trigger one above, or push a realm into crisis through unrest, class grievance, religious tension, lost wars and low legitimacy.", 11, UITheme.faint()))
		return
	var default_rev: String = str(rev_options[rev_options.size() - 1][0])
	if _revolt_id >= 0 and world.revolt(_revolt_id) != null:
		default_rev = str(_revolt_id)
	_option_row(v, "Revolt / civil war", "revolt_id", rev_options, default_rev)
	var resolve_btns: Array = []
	for pair_o: Array in [["independent", "Grant Independence", "secondary"], ["autonomy", "Settle Autonomy", "primary"], ["reform", "Settle Reforms", "primary"], ["crushed", "Crush Revolt", "danger"]]:
		var outcome_k: String = str(pair_o[0])
		var outcome_lbl: String = str(pair_o[1])
		var outcome_var: String = str(pair_o[2])
		resolve_btns.append([outcome_lbl, outcome_var, func() -> void:
			var rv_id: int = int(str(draft.get("revolt_id", "-1")))
			var res: Dictionary = GodMode.resolve_civil_war(world, rv_id, outcome_k)
			var next: Dictionary = {}
			if bool(res.get("ok", false)):
				next = {"type": "revolt", "id": rv_id}
			_run(res, next), "Resolves the selected civil war as %s, changing territory, government, ruler, laws or autonomy." % outcome_k])
	_flow(v, resolve_btns)
	v.add_child(UIKit.wrapped("The selected realm can intervene in the chosen civil war. Select an outside realm first (not one of the two belligerents).", 11, UITheme.faint()))
	_flow(v, [
		["Selected Realm Joins Rebels", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var rv_id2: int = int(str(draft.get("revolt_id", "-1")))
			_run(GodMode.join_civil_war(world, rv_id2, _civ_id, "rebels")), "The selected outside realm declares war on the parent government and joins the rebels."],
		["Selected Realm Joins Government", "ghost", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var rv_id3: int = int(str(draft.get("revolt_id", "-1")))
			_run(GodMode.join_civil_war(world, rv_id3, _civ_id, "parent")), "The selected outside realm declares war on the rebels and joins the parent government."]
	])


# ----------------------------- REALM TOOLS --------------------------------

func _build_realm_tools(world: WorldState, civ: CivilizationState, s: SettlementState) -> void:
	var v: VBoxContainer = _add_card("Population, resources and treasury", "Move people, stock granaries and treasuries, or edit any stored resource of the selected realm and settlement.")
	_field_row(v, "Amount", "amount", "100")
	var res_opts: Array = [["gold", "Gold (realm treasury)"]]
	for rid: String in GameData.resources:
		res_opts.append([rid, GameData.resource_name(rid)])
	_option_row(v, "Resource", "resource", res_opts, "grain")
	var sid: int = _sid
	_flow(v, [
		["Add People", "secondary", func() -> void:
			_run(GodMode.change_population(world, sid, "add", _num("amount", 100.0))), "Adds people to the selected settlement."],
		["Set Population", "secondary", func() -> void:
			_run(GodMode.change_population(world, sid, "set", maxf(1.0, _num("amount", 100.0)))), "Sets the selected settlement's population to the amount."],
		["Give Resource", "primary", func() -> void:
			var guard: Dictionary = _need_civ()
			if not bool(guard["ok"]):
				_run(guard)
				return
			_run(GodMode.edit_resource(world, _civ_id, sid, str(draft.get("resource", "gold")), "add", absf(_num("amount", 100.0)))), "Adds the amount of the chosen resource (or gold) to the realm."],
		["Set Resource", "secondary", func() -> void:
			var guard: Dictionary = _need_civ()
			if not bool(guard["ok"]):
				_run(guard)
				return
			_run(GodMode.edit_resource(world, _civ_id, sid, str(draft.get("resource", "gold")), "set", maxf(0.0, _num("amount", 100.0)))), "Sets the chosen resource (or gold treasury) to the amount."],
		["Take Resource", "danger", func() -> void:
			var guard: Dictionary = _need_civ()
			if not bool(guard["ok"]):
				_run(guard)
				return
			_run(GodMode.edit_resource(world, _civ_id, sid, str(draft.get("resource", "gold")), "add", -absf(_num("amount", 100.0)))), "Removes the amount of the chosen resource (or gold)."],
	])
	if _sid < 0:
		v.add_child(UIKit.wrapped("Population edits need a selected settlement. Select one on the map or in a realm's settlement list.", 11, UITheme.faint()))


func _build_terrain_tools(world: WorldState, r: RegionState) -> void:
	var v: VBoxContainer = _add_card("Terrain and climate", "Reshape the selected district: raise mountains, carve rivers, sink bays, plant forests, bless soil or shift temperature and rainfall. Select any district on the map first. The 3D map refreshes the changed district in place, including carved river channels.")
	var rid: int = _rid
	var ops: Array = [
		["Raise Mountains", "mountain", 0.0], ["Uplift Hills", "hills", 0.0], ["Level Land", "level", 0.0],
		["Carve River", "river", 0.0], ["Grow Forest", "forest", 0.0], ["Bless Soil", "fertile", 0.0],
		["Raise Land", "make_land", 0.0], ["Sink to Bay", "make_bay", 0.0], ["Wildfire", "forest_fire", 0.0],
		["Clear Disaster", "clear_anomaly", 0.0], ["Warm +3°C", "climate", 3.0], ["Cool -3°C", "climate", -3.0],
		["More Rain +25%", "rainfall", 0.25], ["Less Rain -25%", "rainfall", -0.25],
		["Seed Wildlife", "seed_wildlife", 0.0], ["Restore Ecology", "restore_ecology", 0.0]
	]
	var btns: Array = []
	for o: Array in ops:
		var op: String = str(o[1])
		var val: float = float(o[2])
		var variant: String = "danger" if op in ["make_bay", "forest_fire"] else ("primary" if op == "mountain" or op == "river" else "secondary")
		btns.append([str(o[0]), variant, func() -> void: _run(GodMode.terraform(world, rid, op, val))])
	_flow(v, btns)
	if _rid < 0:
		v.add_child(UIKit.wrapped("No district is selected. Click any district on the map to shape it.", 11, UITheme.faint()))


# ----------------------------- FAITH AND CULTURE --------------------------

func _build_faith_culture(world: WorldState, civ: CivilizationState) -> void:
	var v: VBoxContainer = _add_card("Faith and culture", "Plant a new faith, reform the majority religion, or transform the selected realm's culture. New faiths and cultures reshape laws, identity, architecture and daily life.")
	_field_row(v, "Faith name", "rel_name", "Church of the Dawn")
	_field_row(v, "Deity or ideal", "rel_deity", "the Radiant Sun")
	_field_row(v, "Prophet or founder", "rel_prophet", "the first prophet")
	_field_row(v, "Doctrine", "rel_doctrine", "The first fire must never die.")
	_field_row(v, "Tolerance (0-1)", "rel_tolerance", "0.6")
	var current_rel: String = "none"
	if civ != null and civ.religion_id >= 0:
		current_rel = ReligionSim.religion_name(world, civ.religion_id)
	v.add_child(UIKit.wrapped("Current majority faith: %s · tolerance %d%%" % [current_rel, int(round((civ.religious_tolerance if civ != null else 0.5) * 100.0))], 11, UITheme.faint()))
	_flow(v, [
		["Plant Minority Faith (35%)", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var nm: String = str(draft.get("rel_name", "")).strip_edges()
			if nm == "":
				nm = "Church of the Dawn"
			var doc: Array = []
			if str(draft.get("rel_doctrine", "")).strip_edges() != "":
				doc.append(str(draft.get("rel_doctrine", "")).strip_edges())
			_run(ReligionSim.create_state_religion(world, world.civ(_civ_id), nm, str(draft.get("rel_deity", "the Radiant Sun")), doc, str(draft.get("rel_prophet", "the first prophet")), 0.35, false, clampf(_num("rel_tolerance", 0.6), 0.05, 0.98))), "Adds a new faith as a sizable minority in the selected realm."],
		["Make State Faith (100%)", "primary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var nm: String = str(draft.get("rel_name", "")).strip_edges()
			if nm == "":
				nm = "Church of the Dawn"
			var doc: Array = []
			if str(draft.get("rel_doctrine", "")).strip_edges() != "":
				doc.append(str(draft.get("rel_doctrine", "")).strip_edges())
			_run(ReligionSim.create_state_religion(world, world.civ(_civ_id), nm, str(draft.get("rel_deity", "the Radiant Sun")), doc, str(draft.get("rel_prophet", "the first prophet")), 1.0, true, clampf(_num("rel_tolerance", 0.6), 0.05, 0.98))), "Replaces the realm's majority faith with a new state religion."],
		["Reform Faith", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var c: CivilizationState = world.civ(_civ_id)
			_run(ReligionSim.institute_reform(world, c, c.religion_id, str(draft.get("rel_doctrine", "")), clampf(_num("rel_tolerance", 0.65), 0.05, 0.98), false)), "Adds a doctrine and updates religious tolerance."],
		["Secular Reform", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var c: CivilizationState = world.civ(_civ_id)
			_run(ReligionSim.institute_reform(world, c, c.religion_id, str(draft.get("rel_doctrine", "")), clampf(_num("rel_tolerance", 0.75), 0.05, 0.98), true)), "Reduces clergy power, raises secularism and broadens tolerance."],
	])
	_section_gap(v)
	_field_row(v, "Culture name", "cul_name", "Leave blank to keep the current name")
	_field_row(v, "Architecture style", "cul_arch", "e.g. whitewashed domes")
	_field_row(v, "Language", "cul_lang", "e.g. Old Vellish")
	_flow(v, [
		["Transform Culture", "primary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var c: CivilizationState = world.civ(_civ_id)
			var ident: Dictionary = c.culture_identity
			var nm: String = str(draft.get("cul_name", "")).strip_edges()
			if nm == "":
				nm = str(ident.get("name", c.culture_name))
			_run(CultureSim.create_or_transform(world, c, nm, [], str(draft.get("cul_arch", "")), str(draft.get("cul_lang", "")))), "Renames or transforms the realm's culture and records the change in the chronicle."],
	])


# ----------------------------- GOVERNMENT ---------------------------------

func _build_government(world: WorldState, civ: CivilizationState) -> void:
	var v: VBoxContainer = _add_card("Government and leaders", "Change the constitution by decree, election, coup or revolution, and shape the ruler's personality and gifts.")
	var gov_opts: Array = []
	for gid: String in GameData.governments:
		gov_opts.append([gid, str(GameData.governments[gid].get("name", gid.capitalize()))])
	gov_opts.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]) < str(b[1]))
	_option_row(v, "Government", "gov", gov_opts, str(civ.government) if civ != null else "monarchy")
	_flow(v, [
		["Reform", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GovernmentSim.force_change(world, world.civ(_civ_id), str(draft.get("gov", "monarchy")), "reform")), "Peacefully installs the chosen constitution."],
		["Election", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GovernmentSim.force_change(world, world.civ(_civ_id), str(draft.get("gov", "monarchy")), "election")), "Installs the chosen constitution through a founding election."],
		["Coup", "danger", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GovernmentSim.force_change(world, world.civ(_civ_id), str(draft.get("gov", "monarchy")), "coup")), "A coup replaces the government and ruler, costing legitimacy."],
		["Revolution", "danger", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GovernmentSim.force_change(world, world.civ(_civ_id), str(draft.get("gov", "monarchy")), "revolution")), "A revolution overthrows the old order and its ruler."],
	])
	var trait_opts: Array = []
	for tid: String in GameData.leader_traits:
		trait_opts.append([tid, GameData.trait_name(tid)])
	_option_row(v, "Ruler trait", "leader_trait", trait_opts, "charismatic" if GameData.leader_traits.has("charismatic") else str(trait_opts[0][0]) if not trait_opts.is_empty() else "")
	_flow(v, [
		["Replace Ruler", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GodMode.influence_leader(world, _civ_id, "replace", str(draft.get("leader_trait", "")))), "Replaces the ruler with a new leader who carries the chosen trait."],
		["Inspire Ruler", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GodMode.influence_leader(world, _civ_id, "inspire", "")), "Raises the ruler's charm and statecraft."],
		["Charismatic Ruler", "primary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GodMode.influence_leader(world, _civ_id, "charismatic", "")), "Turns the ruler into a charismatic leader with maximum charm."],
	])


# ----------------------------- TECH AND LAWS ------------------------------

func _build_tech_law(world: WorldState, civ: CivilizationState) -> void:
	var v: VBoxContainer = _add_card("Technology and laws", "Grant or revoke any known science, and enact or repeal any law instantly.")
	var tech_opts: Array = []
	for tid: String in GameData.technologies:
		tech_opts.append([tid, str(GameData.technologies[tid].get("name", tid.capitalize()))])
	tech_opts.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]) < str(b[1]))
	var default_tech: String = str(tech_opts[0][0]) if not tech_opts.is_empty() else ""
	if civ != null and civ.research_focus != "":
		default_tech = civ.research_focus
	_option_row(v, "Technology", "tech", tech_opts, default_tech)
	_flow(v, [
		["Grant Technology", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GodMode.set_tech(world, _civ_id, str(draft.get("tech", "")), true)), "Teaches the selected realm the chosen technology."],
		["Remove Technology", "danger", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GodMode.set_tech(world, _civ_id, str(draft.get("tech", "")), false)), "Removes the chosen technology from the selected realm."],
	])
	var law_opts: Array = []
	for lid: String in GameData.laws:
		law_opts.append([lid, str(GameData.laws[lid].get("name", lid.capitalize()))])
	law_opts.sort_custom(func(a: Array, b: Array) -> bool: return str(a[1]) < str(b[1]))
	_option_row(v, "Law", "law", law_opts, str(law_opts[0][0]) if not law_opts.is_empty() else "")
	_flow(v, [
		["Enact Law", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GodMode.set_law(world, _civ_id, str(draft.get("law", "")), true)), "Makes the chosen law active in the selected realm."],
		["Repeal Law", "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GodMode.set_law(world, _civ_id, str(draft.get("law", "")), false)), "Repeals the chosen law in the selected realm."],
	])


# ----------------------------- DIPLOMACY ----------------------------------

func _build_diplomacy(world: WorldState, civ: CivilizationState) -> void:
	var v: VBoxContainer = _add_card("Diplomacy and war", "Force treaties between the selected realm and another, or start and end wars with a word.")
	var others: Array = []
	for o: CivilizationState in world.alive_civs():
		if civ != null and o.id == civ.id:
			continue
		others.append([str(o.id), "%s (%s)" % [o.name, GameData.government_name(o.government)]])
	if others.is_empty():
		v.add_child(UIKit.wrapped("Another living realm is needed for diplomacy. Create one above first.", 11, UITheme.faint()))
		return
	var default_other: String = str(others[0][0])
	if str(draft.get("other_id", "")) != "":
		for item: Array in others:
			if str(item[0]) == str(draft.get("other_id", "")):
				default_other = str(item[0])
	_option_row(v, "Other realm", "other_id", others, default_other)
	var btns: Array = []
	for pair: Array in [["trade", "Trade"], ["non_aggression", "Non-Aggression"], ["alliance", "Alliance"]]:
		var kind: String = str(pair[0])
		var label: String = str(pair[1])
		btns.append(["Sign " + label, "secondary", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var oid: int = int(str(draft.get("other_id", "-1")))
			_run(GodMode.set_treaty(world, _civ_id, oid, kind, true))])
		btns.append(["End " + label, "ghost", func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			var oid: int = int(str(draft.get("other_id", "-1")))
			_run(GodMode.set_treaty(world, _civ_id, oid, kind, false))])
	btns.append(["Start War", "danger", func() -> void:
		if _civ_id < 0:
			_run(_need_civ())
			return
		var oid: int = int(str(draft.get("other_id", "-1")))
		_run(GodMode.set_war(world, _civ_id, oid, true), {"type": "civ", "id": _civ_id}), "Declares war with the selected realm as attacker."])
	btns.append(["Make Peace", "primary", func() -> void:
		if _civ_id < 0:
			_run(_need_civ())
			return
		var oid: int = int(str(draft.get("other_id", "-1")))
		_run(GodMode.set_war(world, _civ_id, oid, false), {"type": "civ", "id": _civ_id}), "Ends the war between the two realms."])
	btns.append(["Make Tributary", "secondary", func() -> void:
		if _civ_id < 0:
			_run(_need_civ())
			return
		var oid: int = int(str(draft.get("other_id", "-1")))
		_run(GodMode.set_subjection(world, _civ_id, oid, "tributary", true), {"type": "civ", "id": _civ_id}), "Binds the other realm as a tributary paying annual tribute to the selected realm."])
	btns.append(["Make Vassal", "secondary", func() -> void:
		if _civ_id < 0:
			_run(_need_civ())
			return
		var oid: int = int(str(draft.get("other_id", "-1")))
		_run(GodMode.set_subjection(world, _civ_id, oid, "vassal", true), {"type": "civ", "id": _civ_id}), "Binds the other realm as a vassal that follows the selected realm's wars."])
	btns.append(["Release Subject", "ghost", func() -> void:
		if _civ_id < 0:
			_run(_need_civ())
			return
		var oid: int = int(str(draft.get("other_id", "-1")))
		_run(GodMode.set_subjection(world, _civ_id, oid, "vassal", false), {"type": "civ", "id": _civ_id}), "Releases the other realm from tribute or vassalage."])
	_flow(v, btns)


# ----------------------------- EVENTS -------------------------------------

func _build_events(world: WorldState, civ: CivilizationState, s: SettlementState) -> void:
	var v: VBoxContainer = _add_card("Shape history", "Trigger a great event in the selected realm. Each becomes a full chronicle entry with causes and consequences, and the simulation carries on from there.")
	var sid: int = _sid
	var defs: Array = [
		["Golden Age", "golden_age", "primary"], ["Plague", "plague", "danger"], ["Migration Wave", "migration_wave", "secondary"],
		["Spiritual Revival", "revival", "secondary"], ["Rebellion", "rebellion", "danger"], ["Scholar's Discovery", "discovery", "secondary"]
	]
	var btns: Array = []
	for d: Array in defs:
		var kind: String = str(d[1])
		btns.append([str(d[0]), str(d[2]), func() -> void:
			if _civ_id < 0:
				_run(_need_civ())
				return
			_run(GodMode.trigger_event(world, kind, _civ_id, sid))])
	_flow(v, btns)
