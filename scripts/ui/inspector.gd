class_name InspectorPanel
extends PanelContainer
## Right-hand inspector. Shows real state for the world, regions, settlements,
## civilizations, notables, wars, and trade routes, with actions in Manage mode.

var app: Node = null
var _scroll: ScrollContainer = null
var _content: VBoxContainer = null
var _kicker: Label = null
var _title: Label = null
var _subtitle: Label = null
var _overview_btn: Button = null
var _pending_scroll: int = 0
var _last_sel_key: String = ""
var _built: bool = false


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 1.0
	offset_left = -402.0
	offset_right = -10.0
	offset_top = 76.0
	offset_bottom = -46.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sbx: StyleBoxFlat = UIKit.sb(UITheme.panel(), UITheme.border_soft(), 10, 1)
	add_theme_stylebox_override("panel", sbx)
	var root: VBoxContainer = UIKit.vbox(0)
	add_child(root)
	# Header.
	var head: VBoxContainer = UIKit.vbox(5)
	root.add_child(UIKit.margin(head, 16, 12, 12, 10))
	var top_row: HBoxContainer = UIKit.hbox(6)
	_kicker = UIKit.label("", 10, UITheme.faint())
	_kicker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kicker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_kicker)
	_overview_btn = UIKit.small_button("Overview", "ghost", 11)
	_overview_btn.custom_minimum_size = Vector2(64, 26)
	_overview_btn.tooltip_text = "Return to the world overview"
	_overview_btn.pressed.connect(func() -> void: app.set_selection({"type": "world", "id": -1}))
	top_row.add_child(_overview_btn)
	head.add_child(top_row)
	_title = UIKit.label("", 26, UITheme.text(), true)
	_title.clip_text = true
	head.add_child(_title)
	_subtitle = UIKit.label("", 11, UITheme.dim())
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(_subtitle)
	root.add_child(UIKit.hsep())
	# Scroll body.
	_scroll = UIKit.make_scroll()
	root.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	_scroll.add_child(UIKit.margin(_content, 14, 12, 14, 16))
	_built = true


func _set_header(kicker: String, title: String, subtitle: String) -> void:
	_kicker.text = kicker.to_upper()
	_title.text = title
	_title.tooltip_text = title
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""


func refresh() -> void:
	if not _built or app == null or app.world == null:
		return
	var world: WorldState = app.world
	var sel: Dictionary = app.selection
	var t: String = str(sel.get("type", "world"))
	var key: String = "%s:%d:%d" % [t, int(sel.get("id", -1)), int(sel.get("civ_id", -1))]
	if key != _last_sel_key:
		_last_sel_key = key
		_pending_scroll = 0
	else:
		_pending_scroll = _scroll.scroll_vertical
	_overview_btn.visible = t != "world"
	UIKit.clear(_content)
	_set_header("", "", "")
	match t:
		"region":
			_build_region(world, int(sel.get("id", -1)))
		"settlement":
			_build_settlement(world, int(sel.get("id", -1)))
		"civ":
			_build_civ(world, int(sel.get("id", -1)))
		"notable":
			_build_notable(world, sel)
		"citizen":
			_build_citizen(world, sel)
		"building":
			_build_building(world, sel)
		"religion":
			_build_religion(world, int(sel.get("id", -1)))
		"war":
			_build_war(world, int(sel.get("id", -1)))
		"army":
			_build_army(world, int(sel.get("id", -1)))
		"battle":
			_build_battle(world, int(sel.get("id", -1)))
		"revolt":
			_build_revolt(world, int(sel.get("id", -1)))
		"route":
			_build_route(world, int(sel.get("id", -1)))
		_:
			_build_world(world)
	call_deferred("_apply_scroll")


func _apply_scroll() -> void:
	if _scroll != null and is_instance_valid(_scroll):
		_scroll.scroll_vertical = _pending_scroll


# ------------------------------ BUILD HELPERS ------------------------------

func _section(text: String) -> void:
	_content.add_child(UIKit.spacer(true, Vector2(0, 2)))
	_content.add_child(UIKit.section(text))


func _card_vbox(pad_h: int = 12, pad_v: int = 10) -> VBoxContainer:
	var p: PanelContainer = UIKit.card(pad_h, pad_v)
	var v: VBoxContainer = UIKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(v)
	_content.add_child(p)
	return v


func _kv(parent: Control, name_text: String, value_text: String, col: Variant = null) -> HBoxContainer:
	return UIKit.stat_row(parent, name_text, value_text, col)


func _kv_wrap(parent: Control, name_text: String, value_text: String, col: Variant = null) -> void:
	parent.add_child(UIKit.wrapped("%s: %s" % [name_text, value_text], 12, col if col != null else UITheme.text()))


func _bar_stat(parent: Control, label_text: String, ratio: float, value_text: String, color: Color) -> void:
	var top: HBoxContainer = UIKit.hbox(6)
	var l: Label = UIKit.label(label_text, 12, UITheme.dim())
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v: Label = UIKit.label(value_text, 12, UITheme.text())
	top.add_child(l)
	top.add_child(v)
	parent.add_child(top)
	parent.add_child(UIKit.bar(ratio, color, 7))


func _chip_flow(parent: Control, texts: Array) -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(flow)
	for item: Variant in texts:
		flow.add_child(UIKit.chip(str(item), UITheme.inset(), UITheme.dim(), 10))
	return flow


func _list_button(parent: Control, title: String, sub: String, on_press: Callable, btn_text: String = "View", variant: String = "secondary", disabled: bool = false, tooltip: String = "") -> Button:
	# Title wraps beside the action button; the detail line runs the full card
	# width below them so long names, costs, and reasons are never cut off.
	var h: HBoxContainer = UIKit.hbox(8)
	parent.add_child(h)
	var tl: Label = UIKit.label(title, 12, UITheme.text())
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.tooltip_text = title
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tl)
	var b: Button = UIKit.small_button(btn_text, variant, 11)
	b.custom_minimum_size = Vector2(maxf(56.0, float(btn_text.length()) * 7.4 + 18.0), 28)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = disabled
	b.tooltip_text = tooltip if tooltip != "" else title
	if not disabled:
		b.pressed.connect(on_press)
	h.add_child(b)
	if sub != "":
		var sl: Label = UIKit.wrapped(sub, 10, UITheme.faint())
		parent.add_child(sl)
		parent.add_child(UIKit.spacer(false, Vector2(0, 3)))
	return b


func _action_button(parent: Control, text: String, on_press: Callable, variant: String = "secondary", disabled: bool = false, tooltip: String = "") -> Button:
	var b: Button = UIKit.small_button(text, variant, 11)
	b.disabled = disabled
	b.tooltip_text = tooltip
	if not disabled:
		b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _make_chart(parent: Control, series: Array, suffix: String = "", y_format: String = "%.0f") -> LineChart:
	var ch: LineChart = LineChart.new()
	parent.add_child(ch)
	ch.set_series(series, suffix, y_format)
	return ch


func _hist_points(hist: Array, key: String) -> Array:
	var pts: Array = []
	for e: Variant in hist:
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = e
		if not d.has(key):
			continue
		var x: float = float(d.get("year", 0))
		var y: float = float(d.get(key, 0.0))
		if is_nan(y) or is_inf(y):
			continue
		pts.append(Vector2(x, y))
	return pts


func _cost_text(cost: Dictionary) -> String:
	var parts: Array[String] = []
	var gold: float = float(cost.get("gold", 0.0))
	if gold > 0.0:
		parts.append("%d gold" % int(round(gold)))
	var goods: Dictionary = cost.get("goods", {})
	for gid: String in goods:
		parts.append("%d %s" % [int(round(float(goods[gid]))), GameData.resource_name(gid).to_lower()])
	if parts.is_empty():
		return "no cost"
	return ", ".join(parts)


func _region_label(r: RegionState) -> String:
	if r == null:
		return "Unknown"
	if not r.land:
		return "Lake" if r.lake else "Open Sea"
	if r.settlement_id >= 0:
		var s: SettlementState = app.world.settlement(r.settlement_id)
		if s != null:
			return s.name
	return "%s District %d,%d" % [r.biome_display(), r.x + 1, r.y + 1]


func _event_button(parent: Control, e: Dictionary) -> void:
	var eid: int = int(e.get("id", 0))
	var title: String = "[Year %d] %s" % [int(e.get("year", 0)), str(e.get("title", ""))]
	var b: Button = UIKit.small_button(title, "ghost", 11)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.tooltip_text = "Open this event in the chronicle"
	b.pressed.connect(func() -> void: app.open_chronicle(eid))
	parent.add_child(b)


# ------------------------------ WORLD PANEL --------------------------------

func _build_world(world: WorldState) -> void:
	_set_header("World overview", world.world_name, "%s %d, Year %d · %s · Seed %d" % [WorldState.MONTH_NAMES[clampi(world.month, 0, 11)], 15, world.year, world.era_name, world.seed_value])
	var alive: Array[CivilizationState] = world.alive_civs()
	var pop: float = 0.0
	for s: SettlementState in world.settlements:
		pop += s.population
	var stability: float = 0.0
	var treasury: float = 0.0
	var techs: int = 0
	for c: CivilizationState in alive:
		stability += c.stability
		treasury += c.treasury
		techs += c.techs.size()
	stability /= float(maxi(1, alive.size()))
	var active_wars: int = 0
	for w: WarState in world.wars:
		if w.active:
			active_wars += 1
	var field_armies: int = 0
	for a_c: ArmyState in world.armies:
		if a_c.active:
			field_armies += 1
	var active_clashes: int = 0
	for b_c: BattleState in world.battles:
		if b_c.status == "active":
			active_clashes += 1
	var active_revolts: int = 0
	for rv_c: RevoltState in world.revolts:
		if rv_c.status == "active":
			active_revolts += 1
	var trade_total: float = 0.0
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			trade_total += rt.value
	# Role banner.
	var role: String = app.role()
	var role_title: String = {"observer": "Observer", "steward": "Steward", "manage": "Manage"}.get(role, "Observer")
	var role_desc: String = {
		"observer": "You watch. The world writes its own story without your hand.",
		"steward": "You cannot edit realms, but you may use world powers on the map: rains, harvests, inspiration, and aid.",
		"manage": "You govern one realm. Build, tax, pass laws, set research, and direct diplomacy for your people."
	}.get(role, "")
	var banner: VBoxContainer = _card_vbox(12, 10)
	var bh: HBoxContainer = UIKit.hbox(8)
	var rl: Label = UIKit.label(role_title.to_upper(), 11, UITheme.accent())
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(rl)
	if role == "manage":
		var pc: CivilizationState = app.player_civ()
		bh.add_child(UIKit.chip(pc.name if pc != null else "Realm lost", UITheme.accent_soft(), UITheme.accent(), 10))
	banner.add_child(bh)
	banner.add_child(UIKit.wrapped(role_desc, 12, UITheme.dim()))
	# Headline numbers.
	var card: VBoxContainer = _card_vbox()
	_kv(card, "People", UIKit.fmt_int(pop))
	_kv(card, "Living realms", "%d of %d" % [alive.size(), world.civs.size()])
	_kv(card, "Settlements", str(world.settlements.size()))
	_kv(card, "Combined knowledge", "%d discoveries" % techs)
	_kv(card, "Average stability", "%d%%" % int(round(stability * 100.0)), UITheme.value_color(stability))
	_kv(card, "Combined treasury", UIKit.fmt_money(treasury), UITheme.accent())
	_kv(card, "Active wars", str(active_wars), UITheme.bad() if active_wars > 0 else UITheme.good())
	_kv(card, "Armies in the field", str(field_armies), UITheme.accent())
	_kv(card, "Battles fought", "%d (%d active)" % [world.battles.size(), active_clashes], UITheme.bad() if active_clashes > 0 else UITheme.text())
	_kv(card, "Civil wars / revolts", "%d active of %d" % [active_revolts, world.revolts.size()], UITheme.bad() if active_revolts > 0 else UITheme.text())
	_kv(card, "Trade value", "%s gold/mo" % UIKit.fmt_int(trade_total), UITheme.accent())
	_kv(card, "Grain price", "%.2f gold" % float(world.prices.get("grain", 2.0)))
	_kv(card, "Food coverage", "%d%%" % int(round(_world_food(world) * 100.0)), UITheme.value_color(_world_food(world)))
	# Armies, battles and civil wars.
	if not world.armies.is_empty():
		_section("Armies in the field")
		var army_card: VBoxContainer = _card_vbox(10, 8)
		var shown_armies: int = 0
		for a_w: ArmyState in world.armies:
			if shown_armies >= 8:
				break
			if not a_w.active:
				continue
			var a_id: int = a_w.id
			var a_civ: CivilizationState = world.civ(a_w.civ_id)
			_list_button(army_card, a_w.display_name(), "%s · %s · %d soldiers · morale %d%%" % [a_civ.name if a_civ != null else "Unknown", a_w.status_label(), int(round(a_w.strength)), int(round(a_w.morale * 100.0))], func() -> void: app.set_selection({"type": "army", "id": a_id}), "Inspect")
			shown_armies += 1
		if shown_armies == 0:
			army_card.add_child(UIKit.dim_label("No field armies are mustered."))
	if not world.battles.is_empty():
		_section("Battles")
		var battle_card: VBoxContainer = _card_vbox(10, 8)
		for i_b: int in range(world.battles.size() - 1, maxi(-1, world.battles.size() - 7), -1):
			var b_w: BattleState = world.battles[i_b]
			var b_id: int = b_w.id
			var w_c: CivilizationState = world.civ(b_w.winner_civ) if b_w.winner_civ >= 0 else null
			var b_sub: String = ("Active · round %d" % maxi(1, b_w.rounds)) if b_w.is_active() else ("%s won · %d losses" % [w_c.name if w_c != null else "Ended", b_w.losses_att + b_w.losses_def])
			_list_button(battle_card, b_w.title(world), "%s · Year %d" % [b_sub, b_w.start_year], func() -> void: app.set_selection({"type": "battle", "id": b_id}), "Inspect")
	if not world.revolts.is_empty():
		_section("Civil wars and revolts")
		var revolt_card: VBoxContainer = _card_vbox(10, 8)
		for i_r: int in range(world.revolts.size() - 1, maxi(-1, world.revolts.size() - 7), -1):
			var rv_w: RevoltState = world.revolts[i_r]
			var r_id: int = rv_w.id
			var r_rebel: CivilizationState = world.civ(rv_w.rebel_civ)
			var r_parent: CivilizationState = world.civ(rv_w.parent_civ)
			_list_button(revolt_card, "%s vs %s" % [r_rebel.name if r_rebel != null else "Rebels", r_parent.name if r_parent != null else "Parent"], "%s · %s · began Year %d" % [rv_w.cause_text(), rv_w.outcome_label(), rv_w.start_year], func() -> void: app.set_selection({"type": "revolt", "id": r_id}), "Inspect")
	# Charts.
	_section("Long trends")
	var p1: Array = _hist_points(world.world_history, "population")
	_make_chart(_content, [{"name": "People", "color": UITheme.accent(), "points": p1}], "", "%.0f")
	var p2: Array = _hist_points(world.world_history, "grain_price")
	_make_chart(_content, [{"name": "Grain price", "color": UITheme.warn(), "points": p2}], " gold", "%.2f")
	# Rankings.
	_section("Great realms by population")
	var ranked: Array = []
	for c: CivilizationState in alive:
		ranked.append([_civ_pop(world, c), c])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var rank_card: VBoxContainer = _card_vbox(10, 8)
	for i: int in range(mini(6, ranked.size())):
		var c2: CivilizationState = ranked[i][1]
		var cid: int = c2.id
		_list_button(rank_card, "%d. %s" % [i + 1, c2.name], "%s · %s · %d people · %d districts · %d discoveries" % [c2.culture_name, GameData.government_name(c2.government), int(round(float(ranked[i][0]))), world.region_count(cid), c2.techs.size()], func() -> void: app.set_selection({"type": "civ", "id": cid}), "View")
	if ranked.is_empty():
		rank_card.add_child(UIKit.dim_label("No realms remain."))
	# Active wars.
	if active_wars > 0:
		_section("Wars")
		var war_card: VBoxContainer = _card_vbox(10, 8)
		for w: WarState in world.wars:
			if not w.active:
				continue
			var wid: int = w.id
			_list_button(war_card, w.display_name(world), "Began Year %d · war score %s · %d battles" % [w.start_year, UIKit.signed_int(w.warscore), w.battles], func() -> void: app.set_selection({"type": "war", "id": wid}), "View", "danger")
	# Recent events.
	_section("Latest chronicle entries")
	var ev_card: VBoxContainer = _card_vbox(10, 8)
	var recent: Array[Dictionary] = Chronicle.latest(world, 5, 2)
	if recent.is_empty():
		ev_card.add_child(UIKit.dim_label("No major events yet."))
	for e: Dictionary in recent:
		_event_button(ev_card, e)
	# Quick links.
	_section("Explore")
	var qrow: HFlowContainer = HFlowContainer.new()
	qrow.add_theme_constant_override("h_separation", 6)
	qrow.add_theme_constant_override("v_separation", 6)
	_content.add_child(qrow)
	_action_button(qrow, "Open Atlas", func() -> void: app.open_modal("overview"), "secondary")
	_action_button(qrow, "Full Chronicle", func() -> void: app.open_modal("chronicle"), "secondary")
	_action_button(qrow, "World Powers", func() -> void: app.open_modal("powers"), "secondary")


func _world_food(world: WorldState) -> float:
	var sum: float = 0.0
	var wsum: float = 0.0
	for s: SettlementState in world.settlements:
		sum += s.last_food_ratio * s.population
		wsum += s.population
	return sum / maxf(1.0, wsum)


func _civ_pop(world: WorldState, civ: CivilizationState) -> float:
	var sum: float = 0.0
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id:
			sum += s.population
	return sum


# ------------------------------ REGION PANEL -------------------------------

func _build_region(world: WorldState, rid: int) -> void:
	var r: RegionState = world.region(rid)
	if r == null:
		_set_header("District", "Unknown district", "")
		return
	var owner: CivilizationState = world.civ(r.owner) if r.owner >= 0 else null
	var sub: String = r.biome_display()
	if owner != null:
		sub += " · " + owner.name
	else:
		sub += " · unclaimed"
	_set_header("District" if r.land else "Water", _region_label(r), sub)
	var card: VBoxContainer = _card_vbox()
	if r.land and owner != null:
		var ocid: int = owner.id
		_list_button(card, "Realm: " + owner.name, "%s · %s · led by %s" % [GameData.government_name(owner.government), owner.culture_name, owner.ruler.name if owner.ruler != null else "no ruler"], func() -> void: app.set_selection({"type": "civ", "id": ocid}), "View")
	if r.settlement_id >= 0:
		var s: SettlementState = world.settlement(r.settlement_id)
		if s != null:
			var sid: int = s.id
			_list_button(card, "Settlement: " + s.name, "%s people · %s · satisfaction %d%%" % [UIKit.fmt_int(s.population), s.tier, int(round(s.satisfaction * 100.0))], func() -> void: app.set_selection({"type": "settlement", "id": sid}), "View")
	_kv(card, "Coordinates", "%d, %d" % [r.x + 1, r.y + 1])
	_kv(card, "Biome", r.biome_display())
	_kv(card, "Elevation", "%d%%" % int(round(r.elevation * 100.0)))
	_kv(card, "Coast or river", ("Coast" if world.is_coastal(r.id) else "Inland") + (" · River" if r.river else ""))
	if not r.land:
		_kv(card, "Pollution", "%d%%" % int(round(r.pollution * 100.0)), UITheme.value_color(1.0 - r.pollution))
		return
	_section("Climate")
	var ccard: VBoxContainer = _card_vbox()
	_kv(ccard, "Temperature", "%d°C (now %d°C)" % [int(round(r.temperature)), int(round(r.temp_current))])
	_kv(ccard, "Rainfall", "%d mm/year" % int(round(r.rainfall)))
	_kv(ccard, "Weather now", "%s · %.1f mm/season · %s" % [PlanetSim.weather_label(r.weather), r.rain_current, PlanetSim.season_label(world)])
	_kv(ccard, "Snow and wind", "%d%% snow · %d%% wind" % [int(round(r.snow * 100.0)), int(round(r.wind * 100.0))])
	_section("Land and ecology")
	var ecard: VBoxContainer = _card_vbox()
	_kv(ecard, "Fertility (base)", "%d%%" % int(round(r.base_fertility * 100.0)))
	_bar_stat(ecard, "Soil health", clampf((r.soil_health - 0.3) / 0.85, 0.0, 1.0), "%d%%" % int(round(r.soil_health * 100.0)), UITheme.value_color(clampf((r.soil_health - 0.3) / 0.85, 0.0, 1.0)))
	_bar_stat(ecard, "Forest cover", clampf(r.forest, 0.0, 1.0), "%d%%" % int(round(r.forest * 100.0)), Color("#6fae72"))
	_bar_stat(ecard, "Plant cover", clampf(r.vegetation, 0.0, 1.0), "%d%%" % int(round(r.vegetation * 100.0)), Color("#8fbf6a"))
	_bar_stat(ecard, "Erosion", clampf(r.erosion, 0.0, 1.0), "%d%%" % int(round(r.erosion * 100.0)), UITheme.value_color(1.0 - r.erosion))
	_bar_stat(ecard, "Water table", clampf(r.water_table, 0.0, 1.0), "%d%% (supply %d%%)" % [int(round(r.water_table * 100.0)), int(round(PlanetSim.water_availability(r) * 100.0))], UITheme.teal())
	_bar_stat(ecard, "Habitat", clampf(r.habitat_health, 0.0, 1.0), "%d%%" % int(round(r.habitat_health * 100.0)), Color("#6fae72"))
	_bar_stat(ecard, "Pollution", clampf(r.pollution, 0.0, 1.0), "%d%%" % int(round(r.pollution * 100.0)), UITheme.value_color(1.0 - r.pollution))
	_kv_wrap(ecard, "Wildlife", PlanetSim.wildlife_summary(r))
	_kv_wrap(ecard, "Ecosystem", "forage %d%% of food need · wildlife health %d%%%s" % [int(round(PlanetSim.forage_share(world, r) * 100.0)), int(round(r.wildlife_health * 100.0)), " · " + r.eco_stage if r.eco_stage != "" else ""])
	if r.anomaly != "":
		var acard: VBoxContainer = _card_vbox()
		_kv(acard, "Disaster", r.anomaly_display(), UITheme.bad())
		_kv(acard, "Months remaining", str(r.anomaly_months))
		_kv(acard, "Severity", "%d%%" % int(round(r.anomaly_severity * 100.0)), UITheme.bad())
		if r.anomaly_event > 0:
			_action_button(acard, "Open disaster entry", func() -> void: app.open_chronicle(r.anomaly_event), "ghost")
	_section("Deposits")
	var dcard: VBoxContainer = _card_vbox()
	var any_dep: bool = false
	for k: Variant in r.deposits:
		var rich: float = float(r.deposits[k])
		if rich < 0.04:
			continue
		any_dep = true
		var key: String = str(k)
		_bar_stat(dcard, GameData.resource_name(key), clampf(rich, 0.0, 1.0), "%d%% rich" % int(round(rich * 100.0)), Color(str(WorldMap.RESOURCE_COLORS.get(key, "#b0b7c3"))))
	if not any_dep:
		dcard.add_child(UIKit.dim_label("No deposits worth mining here."))
	_section("District history")
	var hcard: VBoxContainer = _card_vbox(10, 8)
	var found_ev: bool = false
	for e: Dictionary in Chronicle.filtered(world, "all", -1, 1, 60):
		if int(e.get("region_id", -1)) == r.id:
			_event_button(hcard, e)
			found_ev = true
			break
	if not found_ev:
		hcard.add_child(UIKit.dim_label("Nothing notable has happened in this district yet."))
	if owner != null and app.is_manage() and owner.id == app.player_civ().id:
		hcard.add_child(UIKit.wrapped("To settle this district, open one of your settlements and use the Found Settlement list.", 11, UITheme.dim()))


# ------------------------------ SETTLEMENT PANEL ---------------------------

func _build_settlement(world: WorldState, sid: int) -> void:
	var s: SettlementState = world.settlement(sid)
	if s == null:
		_set_header("Settlement", "Abandoned", "")
		return
	var civ: CivilizationState = world.civ(s.civ_id)
	var r: RegionState = world.region(s.region_id)
	var sub: String = "%s%s" % [civ.name if civ != null else "No realm", " · " + r.biome_display() if r != null else ""]
	sub += " · founded Year %d" % s.founded_year
	_set_header("Settlement · " + s.tier, s.name, sub)
	var can_manage: bool = app.is_manage() and civ != null and app.player_civ() != null and app.player_civ().id == civ.id
	if civ != null:
		var cid: int = civ.id
		var cc: VBoxContainer = _card_vbox(12, 8)
		_list_button(cc, civ.name, "%s · %s" % [GameData.government_name(civ.government), civ.culture_name], func() -> void: app.set_selection({"type": "civ", "id": cid}), "Realm")
		if r != null:
			var rid: int = r.id
			_list_button(cc, "%s District %d,%d" % [r.biome_display(), r.x + 1, r.y + 1], "Biome and climate of the home district", func() -> void: app.set_selection({"type": "region", "id": rid}), "District")
	# Vital statistics.
	var card: VBoxContainer = _card_vbox()
	_kv(card, "People", UIKit.fmt_int(s.population))
	_kv(card, "Settlement wealth", UIKit.fmt_int(s.wealth) + " gold")
	_kv(card, "Output", "%s gold/mo" % UIKit.fmt_int(s.production_value), UITheme.accent())
	_kv(card, "Income / taxes", "%s / %s gold per month" % [UIKit.fmt_int(s.income), UIKit.fmt_int(s.taxes)])
	_kv(card, "Exports / imports", "%s / %s gold per month" % [UIKit.fmt_int(s.export_value), UIKit.fmt_int(s.import_value)])
	_bar_stat(card, "Satisfaction", clampf(s.satisfaction, 0.0, 1.0), "%d%%" % int(round(s.satisfaction * 100.0)), UITheme.value_color(s.satisfaction))
	_bar_stat(card, "Food coverage", clampf(s.last_food_ratio, 0.0, 1.0), "%d%% · %.1f months stored" % [int(round(s.last_food_ratio * 100.0)), s.food_months], UITheme.value_color(s.last_food_ratio))
	_bar_stat(card, "Clothing", clampf(s.last_clothing_ratio, 0.0, 1.0), "%d%%" % int(round(s.last_clothing_ratio * 100.0)), UITheme.value_color(s.last_clothing_ratio))
	_bar_stat(card, "Infrastructure", clampf(s.infrastructure / 100.0, 0.0, 1.0), "%d%%" % int(round(s.infrastructure)), UITheme.teal())
	_bar_stat(card, "Housing occupancy", clampf(s.housing_use_ratio(), 0.0, 1.5) / 1.5 * 1.0, "%s of %s places" % [UIKit.fmt_int(s.population), UIKit.fmt_int(s.housing_cap)], UITheme.value_color(1.0 - maxf(0.0, s.housing_use_ratio() - 1.0) * 2.0))
	_kv(card, "Workforce", "%s of %s jobs · %d%% without work" % [UIKit.fmt_int(s.workforce), UIKit.fmt_int(s.jobs_total), int(round(s.unemployment * 100.0))])
	_kv(card, "Trade volume", "%s units per month" % UIKit.fmt_int(s.trade_volume))
	if s.epidemic_months > 0:
		_kv(card, "Epidemic", "Fever for %d more months" % s.epidemic_months, UITheme.bad())
	if s.unrest > 0.35:
		_kv(card, "Unrest", "%d%%" % int(round(s.unrest * 100.0)), UITheme.warn())
	if s.governor != null:
		var gid: int = s.governor.id
		var gcid: int = s.civ_id
		_list_button(card, "Governor: " + s.governor.name, "Age %d · %s" % [s.governor.age, s.governor.trait_names()], func() -> void: app.set_selection({"type": "notable", "civ_id": gcid, "id": gid}), "View")
	# Economy: production, costs, labor, markets and trade.
	_section("Economy")
	var ec: VBoxContainer = _card_vbox(12, 8)
	_kv(ec, "Specialization", "%s · %d%% of output" % [s.specialization if s.specialization != "" else "Mixed", int(round(s.specialization_score * 100.0))], UITheme.accent())
	if not s.specialization_goods.is_empty():
		var sg_names: Array[String] = []
		for sg: String in s.specialization_goods:
			sg_names.append(GameData.resource_name(sg))
		_kv(ec, "Main goods", ", ".join(sg_names))
	_kv(ec, "Production value", "%s gold per month" % UIKit.fmt_int(s.production_value))
	_kv(ec, "Production cost", "%s gold per month" % UIKit.fmt_int(s.production_cost))
	_kv(ec, "Profit", "%s gold per month" % UIKit.fmt_int(s.profit), UITheme.good() if s.profit >= 0.0 else UITheme.bad())
	_kv(ec, "Input cost / wages", "%s / %s gold per month" % [UIKit.fmt_int(s.input_cost), UIKit.fmt_int(s.wage_bill)])
	_kv(ec, "Average wage", "%.2f gold per worker · real wage index %.2f" % [s.avg_wage, s.real_wage])
	_kv(ec, "Cost of living", "%.2f times the base basket" % s.cost_of_living)
	_kv(ec, "Freight", "%s of %s capacity used" % [UIKit.fmt_int(s.freight_used), UIKit.fmt_int(s.freight_capacity)])
	_kv(ec, "Tariffs", "%s gold paid · %s gold received this month" % [UIKit.fmt_int(s.tariff_paid), UIKit.fmt_int(s.tariff_income)])
	# Labor and wages.
	_section("Labor and wages")
	var lc: VBoxContainer = _card_vbox(12, 8)
	_kv(lc, "Workforce / jobs", "%s workers for %s jobs" % [UIKit.fmt_int(s.workforce), UIKit.fmt_int(s.jobs_total)])
	var lshort: float = clampf(s.labor_shortage, 0.0, 1.0)
	if lshort > 0.02:
		_kv(lc, "Labor shortage", "%d%% of jobs share too few workers" % int(round(lshort * 100.0)), UITheme.warn())
	var sector_labels: Dictionary = {"farm": "Farming", "extract": "Mines and logging", "industry": "Workshops", "trade": "Trade", "civic": "Civic services"}
	for sec: String in ["farm", "extract", "industry", "trade", "civic"]:
		var se: float = float(s.sector_employment.get(sec, 0.0))
		var sw: float = float(s.sector_wages.get(sec, 0.0))
		if se <= 0.0 and sw <= 0.0:
			continue
		_kv(lc, str(sector_labels.get(sec, sec)), "%s workers · %.2f gold wage" % [UIKit.fmt_int(se), sw])
	# Local market.
	_section("Local market")
	var mc: VBoxContainer = _card_vbox(12, 8)
	if s.local_prices.is_empty():
		mc.add_child(UIKit.dim_label("No local price records yet."))
	else:
		var price_parts: Array[String] = []
		for rid_p: String in GameData.resource_ids:
			if s.local_prices.has(rid_p):
				price_parts.append("%s %.2f" % [GameData.resource_name(rid_p), float(s.local_prices[rid_p])])
		mc.add_child(UIKit.wrapped("Local prices: " + " · ".join(price_parts), 11, UITheme.dim()))
	if s.market_shortages.is_empty():
		mc.add_child(UIKit.label("No acute shortages.", 12, UITheme.good(), false, true))
	else:
		mc.add_child(UIKit.wrapped("Shortages: " + _goods_amount_text(s.market_shortages, true), 12, UITheme.bad()))
	if s.market_surpluses.is_empty():
		mc.add_child(UIKit.label("No large surpluses.", 12, UITheme.dim(), false, true))
	else:
		mc.add_child(UIKit.wrapped("Surpluses: " + _goods_amount_text(s.market_surpluses, true), 12, UITheme.good()))
	if not s.input_shortages.is_empty():
		mc.add_child(UIKit.wrapped("Input shortages: " + _goods_amount_text(s.input_shortages, true), 12, UITheme.warn()))
	if s.input_shortage_loss > 0.05:
		_kv(mc, "Lost output", "%.1f units from missing inputs" % s.input_shortage_loss, UITheme.bad())
	# Trade network.
	_section("Trade and transport")
	var tc: VBoxContainer = _card_vbox(12, 8)
	_kv(tc, "Exports", "%s gold per month" % UIKit.fmt_int(s.export_value), UITheme.good())
	_kv(tc, "Imports", "%s gold per month" % UIKit.fmt_int(s.import_value), UITheme.warn())
	if not s.exports_by_good.is_empty():
		tc.add_child(UIKit.wrapped("Exported goods: " + _goods_amount_text(s.exports_by_good, false), 11, UITheme.dim()))
	if not s.imports_by_good.is_empty():
		tc.add_child(UIKit.wrapped("Imported goods: " + _goods_amount_text(s.imports_by_good, false), 11, UITheme.dim()))
	var partners: Array = _top_entries(s.trade_partners, 4)
	if partners.is_empty():
		tc.add_child(UIKit.dim_label("No active trade partners this month."))
	else:
		for pe: Array in partners:
			var ps: SettlementState = world.settlement(int(pe[0]))
			var pdata: Dictionary = pe[1]
			tc.add_child(UIKit.wrapped("Partner: %s — %s units, %s gold" % [ps.name if ps != null else "Unknown", UIKit.fmt_int(float(pdata.get("volume", 0.0))), UIKit.fmt_int(float(pdata.get("value", 0.0)))], 11, UITheme.dim()))
	var shipping_in: int = 0
	var shipping_out: int = 0
	for sh: Dictionary in world.shipments:
		if int(sh.get("to", -1)) == s.id:
			shipping_in += 1
		if int(sh.get("from", -1)) == s.id:
			shipping_out += 1
	_kv(tc, "Shipments in transit", "%d inbound · %d outbound" % [shipping_in, shipping_out])
	var my_routes: Array[TradeRouteState] = []
	for rt: TradeRouteState in world.trade_routes:
		if rt.a_settlement == s.id or rt.b_settlement == s.id:
			my_routes.append(rt)
	if my_routes.is_empty():
		tc.add_child(UIKit.dim_label("No trade routes recorded yet."))
	else:
		for rt2: TradeRouteState in my_routes:
			if not rt2.active:
				continue
			var other_id: int = rt2.b_settlement if rt2.a_settlement == s.id else rt2.a_settlement
			var other: SettlementState = world.settlement(other_id)
			var rtid: int = rt2.id
			_list_button(tc, "Route to " + (other.name if other != null else "Lost settlement"), "%s units · %s gold · tariff %d%% · risk %d%%" % [UIKit.fmt_int(rt2.volume), UIKit.fmt_int(rt2.value), int(round(rt2.tariff_rate * 100.0)), int(round(rt2.risk * 100.0))], func() -> void: app.set_selection({"type": "route", "id": rtid}), "Route")
	# Disruptions and strikes.
	if not s.disruptions.is_empty():
		_section("Economic disruptions")
		var dc: VBoxContainer = _card_vbox(12, 8)
		for dk: Variant in s.disruptions:
			var dd: Variant = s.disruptions[dk]
			if typeof(dd) != TYPE_DICTIONARY:
				continue
			var ddict: Dictionary = dd
			_kv(dc, str(ddict.get("label", str(dk))), "%d%% severity · %d month(s) left · %s" % [int(round(float(ddict.get("severity", 0.0)) * 100.0)), int(ddict.get("months", 0)), str(ddict.get("cause", ""))], UITheme.warn())
	# Wealth distribution.
	_section("Wealth and inequality")
	var wc: VBoxContainer = _card_vbox(12, 8)
	_kv(wc, "Gini index", "%.2f" % s.gini, UITheme.value_color(1.0 - s.gini))
	_kv(wc, "Poverty rate", "%d%% below 45%% of mean wealth" % int(round(s.poverty_rate * 100.0)), UITheme.bad() if s.poverty_rate > 0.3 else UITheme.text())
	var wheat: Array = []
	for cid_w: String in GameData.CLASS_IDS:
		var sh_w: float = float(s.classes.get(cid_w, 0.0))
		if sh_w <= 0.004:
			continue
		var cw: float = float(s.class_wealth.get(cid_w, 0.0))
		var pcw: float = cw / maxf(s.population * sh_w, 0.001)
		wheat.append("%s %s gold (%s each)" % [GameData.class_display(cid_w), UIKit.fmt_int(cw), UIKit.fmt_int(pcw)])
	if not wheat.is_empty():
		wc.add_child(UIKit.wrapped("Class wealth: " + " · ".join(wheat), 11, UITheme.dim()))
	# Services.
	_section("Public services")
	var sv: VBoxContainer = _card_vbox()
	var svc_defs: Array = [["water", "Water", UITheme.info()], ["health", "Health", UITheme.good()], ["education", "Education", UITheme.accent()], ["research", "Research", UITheme.teal()], ["commerce", "Commerce", UITheme.warn()], ["order", "Public order", UITheme.bad()]]
	for def: Array in svc_defs:
		var val: float = float(s.services.get(def[0], 0.0))
		_bar_stat(sv, str(def[1]), clampf(val / 1.6, 0.0, 1.0), "%d" % int(round(val * 100.0)), def[2])
	# Classes.
	_section("Social classes")
	var cl: VBoxContainer = _card_vbox(12, 8)
	for cid2: String in GameData.CLASS_IDS:
		var share: float = float(s.classes.get(cid2, 0.0))
		if share <= 0.004:
			continue
		var csat: float = float(s.class_satisfaction.get(cid2, 0.5))
		_bar_stat(cl, "%s · %d%% of people" % [GameData.class_display(cid2), int(round(share * 100.0))], clampf(csat, 0.0, 1.0), "%d%% content" % int(round(csat * 100.0)), UITheme.value_color(csat))
	# Local culture, faith and residents.
	_section("Culture and faith here")
	var cf_card: VBoxContainer = _card_vbox(12, 10)
	var cmix: Dictionary = s.culture_mix
	if cmix.is_empty() and civ != null:
		cmix = {civ.culture_name: 1.0}
	for ck: Variant in cmix:
		cf_card.add_child(UIKit.wrapped("Culture: %s — %d%% of households" % [str(ck), int(round(float(cmix[ck]) * 100.0))], 11, UITheme.dim()))
	var fmix: Dictionary = s.faith_mix
	if fmix.is_empty() and civ != null:
		fmix = civ.religion_mix
	var local_fb: Array[Dictionary] = ReligionSim.faith_breakdown(world, fmix)
	if local_fb.is_empty():
		cf_card.add_child(UIKit.dim_label("No local faith mix recorded."))
	for fi: Dictionary in local_fb:
		var frid2: int = int(fi.get("id", -1))
		_list_button(cf_card, "%s — %d%%" % [str(fi.get("name", "Faith")), int(round(float(fi.get("share", 0.0)) * 100.0))], "Local worshippers", func() -> void: app.set_selection({"type": "religion", "id": frid2}), "Faith")
	if civ != null:
		var local_ident: Dictionary = civ.culture_identity
		if not local_ident.is_empty():
			cf_card.add_child(UIKit.wrapped("Local ways: %s (%s). Holidays: %s. Cuisine: %s. Dress: %s." % [
				str(local_ident.get("dialect", local_ident.get("language", "local speech"))),
				str(local_ident.get("script", "oral tradition")),
				_join_strings(local_ident.get("holidays", [])),
				_join_strings(local_ident.get("foods", [])),
				str(local_ident.get("clothing", ""))
			], 11, UITheme.dim()))
			_kv(cf_card, "Temples and shrines here", "%d levels in this settlement" % int(s.buildings.get("temple", 0)))
		var cid_l: int = civ.id
		_list_button(cf_card, civ.name + " — culture & society", "%s · %s" % [SocietySim.society_name(civ.society_type), civ.culture_name], func() -> void: app.set_selection({"type": "civ", "id": cid_l}), "Realm")
	if typeof(s.neighborhoods) == TYPE_DICTIONARY and not s.neighborhoods.is_empty():
		_section("Neighborhoods of " + s.name)
		var nb_card: VBoxContainer = _card_vbox()
		for nb_name: String in CitizenLife.NEIGHBORHOODS:
			if not s.neighborhoods.has(nb_name):
				continue
			var nst: Dictionary = s.neighborhoods[nb_name] if typeof(s.neighborhoods[nb_name]) == TYPE_DICTIONARY else {}
			var nq: float = clampf(float(nst.get("quality", 0.4)), 0.0, 1.0)
			_bar_stat(nb_card, "%s · level %d" % [nb_name, int(nst.get("level", 1))], nq, "%d%% · %d residents" % [int(round(nq * 100.0)), int(nst.get("residents", 0))], UITheme.value_color(nq))
			var nbh: Array = nst.get("history", []) if typeof(nst.get("history")) == TYPE_ARRAY else []
			var nb_line: String = "%d community project(s)" % int(nst.get("projects", 0))
			if not nbh.is_empty():
				nb_line += " · " + str(nbh[nbh.size() - 1])
			nb_card.add_child(UIKit.wrapped(nb_line, 11, UITheme.dim()))
	var people_here: Array = s.citizens + s.household_members
	if not people_here.is_empty():
		_section("People of " + s.name)
		var pc_card: VBoxContainer = _card_vbox(10, 8)
		for cv2: Variant in people_here:
			if typeof(cv2) != TYPE_DICTIONARY or not bool((cv2 as Dictionary).get("alive", true)):
				continue
			var cd2: Dictionary = cv2
			var ccid: int = int(cd2.get("id", -1))
			var sid_local: int = s.id
			var life_txt: String = CitizenLife.describe_life(cd2) if typeof(cd2.get("temperament")) == TYPE_DICTIONARY else str(cd2.get("life_stage", "Citizen"))
			_list_button(pc_card, SocietySim.describe_citizen(world, cd2), "%s · aims to %s" % [life_txt, SocietySim.aspiration_name(str(cd2.get("aspiration", "community"))).to_lower()], func() -> void: app.set_selection({"type": "citizen", "sid": sid_local, "id": ccid}), "Inspect")
		if not s.citizen_archive.is_empty():
			pc_card.add_child(UIKit.wrapped("%d former resident(s) remembered in the town's archive." % s.citizen_archive.size(), 11, UITheme.faint()))
	# Food and stores.
	_section("Granaries and stores")
	var inv: VBoxContainer = _card_vbox(12, 8)
	var food_ids: Array[String] = GameData.food_ids()
	var food_row: HFlowContainer = HFlowContainer.new()
	food_row.add_theme_constant_override("h_separation", 5)
	food_row.add_theme_constant_override("v_separation", 5)
	inv.add_child(food_row)
	for fid: String in food_ids:
		var amt: float = float(s.inventory.get(fid, 0.0))
		if amt >= 0.05:
			food_row.add_child(UIKit.chip("%s %s" % [GameData.resource_name(fid), UIKit.fmt_int(amt)], UITheme.inset(), UITheme.text(), 10))
	inv.add_child(UIKit.label("Stored: %s units of %s capacity" % [UIKit.fmt_int(_inv_total(s)), UIKit.fmt_int(s.storage_cap)], 11, UITheme.dim()))
	var goods_row: HFlowContainer = HFlowContainer.new()
	goods_row.add_theme_constant_override("h_separation", 5)
	goods_row.add_theme_constant_override("v_separation", 5)
	inv.add_child(goods_row)
	for gid2: String in GameData.resources:
		if food_ids.has(gid2):
			continue
		var amt2: float = float(s.inventory.get(gid2, 0.0))
		if amt2 >= 0.5:
			goods_row.add_child(UIKit.chip("%s %s" % [GameData.resource_name(gid2), UIKit.fmt_int(amt2)], UITheme.inset(), UITheme.dim(), 10))
	# Buildings owned.
	_section("Buildings")
	var bcard: VBoxContainer = _card_vbox(12, 8)
	var bflow: HFlowContainer = HFlowContainer.new()
	bflow.add_theme_constant_override("h_separation", 5)
	bflow.add_theme_constant_override("v_separation", 5)
	bcard.add_child(bflow)
	for bid: String in s.buildings:
		if int(s.buildings[bid]) > 0:
			bflow.add_child(UIKit.chip("%s %d" % [GameData.building_name(bid), int(s.buildings[bid])], UITheme.panel_hi(), UITheme.text(), 10))
	if s.buildings.is_empty():
		bcard.add_child(UIKit.dim_label("No buildings stand here yet."))
	# Great Works monuments raised in this settlement. They belong to the place,
	# so they remain listed even after a change of ruler or realm.
	if not s.monuments.is_empty():
		_section("Great Works")
		var gw_card: VBoxContainer = _card_vbox(12, 8)
		for wid_m: String in s.monuments:
			var mwdef: Dictionary = GameData.great_works.get(wid_m, {})
			if mwdef.is_empty():
				continue
			gw_card.add_child(UIKit.label("★ " + str(mwdef.get("name", wid_m.capitalize())), 12, UITheme.accent(), false, true))
			gw_card.add_child(UIKit.wrapped("%s monument. %s" % [str(mwdef.get("category", "Great Work")), str(mwdef.get("description", ""))], 11, UITheme.dim()))
	# History chart and log.
	_section("Local history")
	var hp: Array = _hist_points(s.history, "pop")
	_make_chart(_content, [{"name": "People", "color": UITheme.accent(), "points": hp}], "", "%.0f")
	if not s.log.is_empty():
		var log_card: VBoxContainer = _card_vbox(10, 8)
		for i: int in range(s.log.size() - 1, maxi(-1, s.log.size() - 8), -1):
			log_card.add_child(UIKit.label(s.log[i], 11, UITheme.dim(), false, true))
	# Recent local events.
	var ev_card: VBoxContainer = _card_vbox(10, 8)
	var ev_count: int = 0
	for e: Dictionary in Chronicle.events_for_settlement(world, s.id, 4):
		_event_button(ev_card, e)
		ev_count += 1
	if ev_count == 0:
		ev_card.add_child(UIKit.dim_label("No recorded events for this settlement yet."))
	if can_manage:
		# Player actions.
		_section("Govern this settlement")
		var act: VBoxContainer = _card_vbox(12, 10)
		var upkeep: Dictionary = ConstructionSim.can_upgrade_infrastructure(world, civ, s)
		var icost: Dictionary = ConstructionSim.infrastructure_cost(world, civ, s)
		_list_button(act, "Improve roads and bridges", "Cost: %s · raises infrastructure by 8 points (now %d%%)" % [_cost_text(icost), int(round(s.infrastructure))], func() -> void: _do_infra(sid), "Build", "primary" if bool(upkeep["ok"]) else "secondary", not bool(upkeep["ok"]), str(upkeep.get("reason", "")))
		act.add_child(UIKit.dim_label("Building and upgrading"))
		for bid2: String in GameData.buildings:
			_add_build_row(act, s, civ, bid2)
		act.add_child(UIKit.dim_label("Found a new settlement"))
		var sites: Array[Dictionary] = ConstructionSim.valid_found_sites(world, civ, 6)
		if sites.is_empty():
			act.add_child(UIKit.wrapped("No suitable site is within reach (three land steps). Your realm may be boxed in, or the land nearby is poor.", 11, UITheme.faint()))
		for site: Dictionary in sites:
			var target_rid: int = int(site["region_id"])
			var origin_id: int = int(site["origin_id"])
			var tr: RegionState = world.region(target_rid)
			var chk: Dictionary = ConstructionSim.can_found(world, civ, origin_id, target_rid)
			var tlabel: String = "%s District %d,%d" % [tr.biome_display() if tr != null else "Land", (tr.x + 1) if tr != null else 0, (tr.y + 1) if tr != null else 0]
			var needed: String = "Needs 58 gold, %s" % _cost_text({"goods": ConstructionSim.FOUND_GOODS, "gold": 0.0})
			var ok: bool = bool(chk["ok"])
			var site_desc: String = ("Suitability %d%% · %s" % [int(round(float(site.get("suitability", 0.5)) * 100.0)), needed]) if ok else str(chk.get("reason", ""))
			_list_button(act, "Found at " + tlabel, site_desc, func() -> void: _do_found(origin_id, target_rid), "Found", "primary" if ok else "secondary", not ok, "" if ok else site_desc)
	else:
		_section("Actions")
		var note: VBoxContainer = _card_vbox(12, 10)
		if app.is_manage():
			note.add_child(UIKit.wrapped("You can only direct your own realm. Switch to its settlements to build and govern.", 11, UITheme.dim()))
		else:
			note.add_child(UIKit.wrapped("This settlement governs itself. Choose the Manage role for a new world to direct a realm yourself, or use Steward world powers on the map.", 11, UITheme.dim()))


func _top_entries(source: Dictionary, limit: int) -> Array:
	var arr: Array = []
	for k: Variant in source:
		arr.append([k, source[k]])
	arr.sort_custom(func(a: Array, b: Array) -> bool:
		var av: float = float((a[1] as Dictionary).get("volume", 0.0)) if typeof(a[1]) == TYPE_DICTIONARY else float(a[1])
		var bv: float = float((b[1] as Dictionary).get("volume", 0.0)) if typeof(b[1]) == TYPE_DICTIONARY else float(b[1])
		return av > bv
	)
	if arr.size() > limit:
		arr.resize(limit)
	return arr


func _goods_amount_text(d: Dictionary, percent: bool) -> String:
	var arr: Array = []
	for k: Variant in d:
		arr.append([str(k), float(d[k])])
	arr.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	var parts: Array[String] = []
	for item: Array in arr:
		var label: String = GameData.resource_name(str(item[0]))
		if percent:
			parts.append("%s %d%%" % [label, int(round(clampf(float(item[1]), 0.0, 1.0) * 100.0))])
		else:
			parts.append("%s %.1f" % [label, float(item[1])])
	return ", ".join(parts)


func _inv_total(s: SettlementState) -> float:
	var t: float = 0.0
	for k: Variant in s.inventory:
		t += maxf(0.0, float(s.inventory[k]))
	return t


func _add_build_row(parent: Control, s: SettlementState, civ: CivilizationState, bid: String) -> void:
	var bdef: Dictionary = GameData.buildings.get(bid, {})
	var lvl: int = int(s.buildings.get(bid, 0))
	var chk: Dictionary = ConstructionSim.can_build(app.world, civ, s, bid)
	var bname: String = str(bdef.get("name", bid.capitalize()))
	var cat: String = str(bdef.get("category", ""))
	var cost: Dictionary = chk.get("cost", {})
	var sub: String = "%s · %s" % [cat, _cost_text(cost) if not cost.is_empty() else "—"]
	if lvl > 0:
		sub = "Level %d · %s · %s" % [lvl, cat, _cost_text(cost) if not cost.is_empty() else "—"]
	var title: String = "%s%s" % [bname, ("  (%d)" % lvl) if lvl > 0 else ""]
	var ok: bool = bool(chk["ok"])
	var reason: String = str(bdef.get("description", ""))
	if not ok:
		reason = str(chk.get("reason", "")) + "\n" + reason
	_list_button(parent, title, sub, func() -> void: _do_build(s.id, bid), "Upgrade" if lvl > 0 else "Build", "primary" if ok else "secondary", not ok, reason)


# ------------------------------ CIV PANEL ----------------------------------

func _build_civ(world: WorldState, cid: int) -> void:
	var civ: CivilizationState = world.civ(cid)
	if civ == null or not civ.alive:
		_set_header("Realm", "Realm vanished", "")
		return
	var can_manage: bool = app.is_manage() and app.player_civ() != null and app.player_civ().id == civ.id
	var active_rebel: bool = CivilWarSim.is_active_rebel(world, civ)
	var sub: String = "%s · %s · founded Year %d" % [GameData.government_name(civ.government), civ.culture_name, civ.founded_year]
	if active_rebel:
		var pciv: CivilizationState = world.civ(civ.parent_civ_id)
		sub = "Rebel faction against %s · %s · founded Year %d" % [pciv.name if pciv != null else "its parent realm", GameData.government_name(civ.government), civ.founded_year]
	elif civ.is_rebel and civ.parent_civ_id >= 0:
		var pciv2: CivilizationState = world.civ(civ.parent_civ_id)
		sub = "Independent former breakaway from %s · %s · founded Year %d" % [pciv2.name if pciv2 != null else "its parent realm", GameData.government_name(civ.government), civ.founded_year]
	if can_manage:
		sub += " · your realm"
	_set_header("Realm" + (" · Rebel faction" if active_rebel else (" · Your realm" if can_manage else "")), civ.name, sub)
	var pop: float = _civ_pop(world, civ)
	# Vital statistics.
	var card: VBoxContainer = _card_vbox()
	_kv(card, "People", UIKit.fmt_int(pop))
	_kv(card, "Settlements / districts", "%d / %d" % [civ.settlement_ids.size(), world.region_count(civ.id)])
	_bar_stat(card, "Stability", clampf(civ.stability, 0.0, 1.0), "%d%%" % int(round(civ.stability * 100.0)), UITheme.value_color(civ.stability))
	_bar_stat(card, "Average satisfaction", clampf(civ.avg_satisfaction, 0.0, 1.0), "%d%%" % int(round(civ.avg_satisfaction * 100.0)), UITheme.value_color(civ.avg_satisfaction))
	_bar_stat(card, "Food security", clampf(civ.food_security, 0.0, 1.0), "%d%%" % int(round(civ.food_security * 100.0)), UITheme.value_color(civ.food_security))
	_bar_stat(card, "Legitimacy", clampf(civ.legitimacy, 0.0, 1.0), "%d%%" % int(round(civ.legitimacy * 100.0)), UITheme.value_color(civ.legitimacy))
	_kv(card, "Treasury", "%s gold" % UIKit.fmt_int(civ.treasury), UITheme.accent())
	_kv(card, "Income / expenses", "+%s / -%s gold per month" % [UIKit.fmt_int(civ.last_tax_income), UIKit.fmt_int(civ.last_expenses)], UITheme.good() if civ.last_tax_income >= civ.last_expenses else UITheme.warn())
	_kv(card, "Tax rate", "%d%% · tariff income %s gold/mo" % [int(round(civ.tax_rate * 100.0)), UIKit.fmt_int(civ.last_tariff_income)])
	_kv(card, "Economic output", "%s gold per month" % UIKit.fmt_int(civ.economic_output), UITheme.accent())
	_kv(card, "Inequality", "Gini %.2f · poverty %d%%" % [civ.gini, int(round(civ.poverty_rate * 100.0))], UITheme.warn() if civ.gini > 0.4 else UITheme.text())
	_kv(card, "Military supply", "%d%% supplied with tools and iron" % int(round(clampf(civ.military_supply, 0.0, 1.2) * 100.0)), UITheme.good() if civ.military_supply >= 0.8 else UITheme.warn())
	_kv(card, "Army", "%s soldiers · prestige %d" % [UIKit.fmt_int(civ.military), int(round(civ.prestige))])
	_kv(card, "Administration", "%d districts capacity · load %d%%" % [int(round(civ.admin_capacity)), int(round(PoliticsSim.admin_load(world, civ) / maxf(civ.admin_capacity, 0.1) * 100.0))], UITheme.bad() if PoliticsSim.overstretch(world, civ) > 0.1 else UITheme.text())
	_kv(card, "Unrest", "%d%%" % int(round(civ.unrest * 100.0)), UITheme.value_color(1.0 - civ.unrest))
	if civ.is_rebel:
		var rv_here: RevoltState = world.revolt(civ.last_revolt_id)
		if rv_here != null:
			var rvhid: int = rv_here.id
			_list_button(card, "Civil war: %s" % rv_here.cause_text(), "%s · began Year %d · rebel capital %s" % [rv_here.outcome_label(), rv_here.start_year, world.settlement(rv_here.capital_settlement_id).name if world.settlement(rv_here.capital_settlement_id) != null else "?"], func() -> void: app.set_selection({"type": "revolt", "id": rvhid}), "Revolt")
	if civ.autonomy_level > 0.0:
		_kv(card, "Provincial autonomy", "%d%% · %d district(s)" % [int(round(civ.autonomy_level * 100.0)), civ.autonomy_regions.size()], UITheme.teal())
	var revolt_risk_now: float = CivilWarSim.revolt_risk(world, civ) if not civ.is_rebel else 0.0
	if not civ.is_rebel:
		_kv(card, "Revolt risk", "%d%%" % int(round(revolt_risk_now * 100.0)), UITheme.bad() if revolt_risk_now >= 0.5 else (UITheme.warn() if revolt_risk_now >= 0.3 else UITheme.good()))
	# Realm economy and trade pacts.
	_section("Economy and trade")
	var rec: VBoxContainer = _card_vbox(12, 8)
	if civ.economic_output <= 0.0 and civ.last_tariff_income <= 0.0 and civ.last_tax_income <= 0.0:
		rec.add_child(UIKit.dim_label("No economic records yet."))
	var pacts_here: Array[Dictionary] = []
	for pkey: Variant in world.trade_pacts:
		var pv: Variant = world.trade_pacts[pkey]
		if typeof(pv) != TYPE_DICTIONARY:
			continue
		var pd: Dictionary = pv
		if int(pd.get("a", -1)) == civ.id or int(pd.get("b", -1)) == civ.id:
			pacts_here.append(pd)
	if pacts_here.is_empty():
		rec.add_child(UIKit.dim_label("No trade pacts recorded yet."))
	else:
		for pd2: Dictionary in pacts_here:
			var oid: int = int(pd2.get("b", -1)) if int(pd2.get("a", -1)) == civ.id else int(pd2.get("a", -1))
			var oc: CivilizationState = world.civ(oid)
			if oc == null:
				continue
			var oid_copy: int = oc.id
			var status_text: String = "Active" if bool(pd2.get("active", false)) else "Inactive"
			var sub2: String = "%s · tariff %d%% · quota %s units/mo · this month %s units · total %s units" % [status_text, int(round(float(pd2.get("tariff", 0.0)) * 100.0)), UIKit.fmt_int(float(pd2.get("quota", 0.0))), UIKit.fmt_int(float(pd2.get("month_volume", 0.0))), UIKit.fmt_int(float(pd2.get("total_volume", 0.0)))]
			_list_button(rec, "Trade pact with " + oc.name, sub2, func() -> void: app.set_selection({"type": "civ", "id": oid_copy}), "Realm")
	var active_pacts: int = 0
	for pd3: Dictionary in pacts_here:
		if bool(pd3.get("active", false)):
			active_pacts += 1
	_kv(rec, "Trade pacts", "%d active of %d recorded" % [active_pacts, pacts_here.size()])
	for pkey2: Variant in world.trade_pacts:
		var pv2: Variant = world.trade_pacts[pkey2]
		if typeof(pv2) != TYPE_DICTIONARY:
			continue
		var pd4: Dictionary = pv2
		if not bool(pd4.get("active", false)):
			continue
		if int(pd4.get("a", -1)) != civ.id and int(pd4.get("b", -1)) != civ.id:
			continue
		var oid2: int = int(pd4.get("b", -1)) if int(pd4.get("a", -1)) == civ.id else int(pd4.get("a", -1))
		var oc2: CivilizationState = world.civ(oid2)
		rec.add_child(UIKit.wrapped("Pact with %s: quota %s/mo, tariff %d%%, used %s units this month." % [oc2.name if oc2 != null else "unknown", UIKit.fmt_int(float(pd4.get("quota", 0.0))), int(round(float(pd4.get("tariff", 0.0)) * 100.0)), UIKit.fmt_int(float(pd4.get("month_volume", 0.0)))], 11, UITheme.dim()))
	# Ruler.
	if civ.ruler != null:
		var rid: int = civ.ruler.id
		var rc: VBoxContainer = _card_vbox(12, 8)
		_list_button(rc, "%s, %s" % [civ.ruler.name, civ.ruler_title()], "Age %d · %s" % [civ.ruler.age, civ.ruler.trait_names()], func() -> void: app.set_selection({"type": "notable", "civ_id": civ.id, "id": rid}), "Ruler")
	# Government, council and internal politics.
	_section("Government and politics")
	var pol_card: VBoxContainer = _card_vbox(12, 8)
	if civ.council.is_empty():
		pol_card.add_child(UIKit.dim_label("No statecraft records yet."))
	else:
		var council: Dictionary = civ.council
		_kv(pol_card, "Council", "%s · %s" % [str(council.get("name", "Council")), str(council.get("type", "Council"))])
		var appr: float = clampf(float(council.get("approval", 0.5)), 0.0, 1.0)
		_bar_stat(pol_card, "Council approval", appr, "%d%%" % int(round(appr * 100.0)), UITheme.value_color(appr))
		var opp: float = clampf(civ.public_opinion, 0.0, 1.0)
		_bar_stat(pol_card, "Public opinion", opp, "%d%%" % int(round(opp * 100.0)), UITheme.value_color(opp))
		var corr: float = clampf(civ.corruption, 0.0, 1.0)
		_bar_stat(pol_card, "Corruption", corr, "%d%%" % int(round(corr * 100.0)), UITheme.bad() if corr >= 0.45 else (UITheme.warn() if corr >= 0.25 else UITheme.good()))
		var agenda: String = str(council.get("agenda", ""))
		if agenda != "":
			pol_card.add_child(UIKit.wrapped("Agenda: " + agenda, 11, UITheme.dim()))
		var seat_bits: Array[String] = []
		var seats: Dictionary = council.get("seats", {})
		for sk: Variant in seats:
			seat_bits.append("%s %d%%" % [GameData.class_display(str(sk)), int(round(float(seats[sk]) * 100.0))])
		if not seat_bits.is_empty():
			_kv_wrap(pol_card, "Council seats", ", ".join(seat_bits))
		var inst_bits: Array[String] = []
		for ik: Variant in civ.institutions:
			var inst: Dictionary = civ.institutions[ik]
			inst_bits.append("%s (%s, power %d%%, integrity %d%%)" % [str(inst.get("name", "Office")), str(inst.get("role", "office")), int(round(float(inst.get("power", 0.5)) * 100.0)), int(round(float(inst.get("integrity", 0.6)) * 100.0))])
		if not inst_bits.is_empty():
			pol_card.add_child(UIKit.wrapped("Institutions: " + "; ".join(inst_bits), 11, UITheme.dim()))
		var issue_bits: Array[String] = []
		for ipair: Array in [["taxes", "Taxes"], ["war", "War"], ["ruler", "Ruler"], ["order", "Order"], ["faith", "Faith"], ["economy", "Economy"], ["corruption", "Corruption"], ["reform", "Reform"]]:
			var ikey: String = str(ipair[0])
			if civ.opinion_issues.has(ikey):
				issue_bits.append("%s %d%%" % [str(ipair[1]), int(round(float(civ.opinion_issues[ikey]) * 100.0))])
		if not issue_bits.is_empty():
			_kv_wrap(pol_card, "Public issues", ", ".join(issue_bits))
		var succ_text: String = str(civ.succession.get("law", "council")).capitalize()
		var heir_name: String = str(civ.succession.get("heir_name", ""))
		if heir_name != "":
			succ_text += " · heir %s" % heir_name
		if bool(civ.succession.get("disputed", false)):
			succ_text += " · disputed (%d claimants)" % (civ.succession.get("claimants", []) as Array).size()
		_kv_wrap(pol_card, "Succession", succ_text)
		var diplo_style: String = str(StatecraftSim.profile_of(civ).get("diplomacy_style", ""))
		if diplo_style != "":
			_kv(pol_card, "Diplomatic style", diplo_style)
		_kv(pol_card, "Diplomatic influence", "%d / 100" % int(round(clampf(civ.diplomatic_influence, 0.0, 100.0))))
		if civ.overlord_id >= 0:
			var ov_civ: CivilizationState = world.civ(civ.overlord_id)
			_kv_wrap(pol_card, "Overlord", "%s (%s, %d%% tribute)" % [ov_civ.name if ov_civ != null else "Unknown", str(civ.subject_type).capitalize() if civ.subject_type != "" else "Subject", int(round(civ.overlord_tribute_rate * 100.0))], UITheme.warn())
		var subject_bits: Array[String] = []
		for sub_key: Variant in civ.subjects:
			var sub_civ: CivilizationState = world.civ(int(sub_key))
			var sub_data: Dictionary = civ.subjects[sub_key]
			if sub_civ != null:
				subject_bits.append("%s (%s, %d%% tribute, %d%% autonomy, loyalty %d%%)" % [sub_civ.name, str(sub_data.get("type", "subject")), int(round(float(sub_data.get("tribute_rate", 0.0)) * 100.0)), int(round(float(sub_data.get("autonomy", 0.3)) * 100.0)), int(round(float(sub_data.get("loyalty", 0.5)) * 100.0))])
		if not subject_bits.is_empty():
			pol_card.add_child(UIKit.wrapped("Subjects: " + "; ".join(subject_bits), 11, UITheme.teal()))
		var rival_bits: Array[String] = []
		for rk: Variant in civ.rivalries:
			var rciv: CivilizationState = world.civ(int(rk))
			var rdata: Variant = civ.rivalries[rk]
			var rlevel: int = int((rdata as Dictionary).get("level", 1)) if typeof(rdata) == TYPE_DICTIONARY else 1
			if rciv != null:
				rival_bits.append("%s (%s)" % [rciv.name, ["", "wary", "bitter", "sworn"][clampi(rlevel, 1, 3)]])
		if not rival_bits.is_empty():
			_kv_wrap(pol_card, "Rivalries", ", ".join(rival_bits), UITheme.bad())
		var dispute_bits: Array[String] = []
		for dk: Variant in civ.territorial_disputes:
			var ddata: Variant = civ.territorial_disputes[dk]
			if typeof(ddata) == TYPE_DICTIONARY and not bool((ddata as Dictionary).get("resolved", false)):
				var dciv: CivilizationState = world.civ(int(dk))
				if dciv != null:
					dispute_bits.append("%s (%d districts)" % [dciv.name, ((ddata as Dictionary).get("regions", []) as Array).size()])
		if not dispute_bits.is_empty():
			_kv_wrap(pol_card, "Border disputes", ", ".join(dispute_bits), UITheme.warn())
	# Military organization and readiness.
	_section("Military organization")
	var mil_card: VBoxContainer = _card_vbox(12, 8)
	if civ.military_doctrine == "":
		mil_card.add_child(UIKit.dim_label("No military organization recorded yet."))
	else:
		var doc_def: Dictionary = StatecraftSim.doctrine_of(civ)
		_kv(mil_card, "Doctrine", "%s · %s" % [str(doc_def.get("name", civ.military_doctrine.capitalize())), civ.recruitment_policy])
		var cmd_structure: String = str(doc_def.get("command_structure", ""))
		if cmd_structure != "":
			_kv(mil_card, "Command structure", cmd_structure)
		var doc_desc: String = str(doc_def.get("description", ""))
		if doc_desc != "":
			mil_card.add_child(UIKit.wrapped(doc_desc, 11, UITheme.dim()))
		_bar_stat(mil_card, "Training", clampf(civ.military_training, 0.0, 1.0), "%d%%" % int(round(civ.military_training * 100.0)), UITheme.value_color(civ.military_training))
		_bar_stat(mil_card, "Equipment", clampf(civ.military_equipment, 0.0, 1.0), "%d%%" % int(round(civ.military_equipment * 100.0)), UITheme.value_color(civ.military_equipment))
		_bar_stat(mil_card, "Command", clampf(civ.military_command, 0.0, 1.0), "%d%%" % int(round(civ.military_command * 100.0)), UITheme.value_color(civ.military_command))
		_bar_stat(mil_card, "Defense", clampf(civ.military_defense, 0.0, 1.0), "%d%%" % int(round(civ.military_defense * 100.0)), UITheme.value_color(civ.military_defense))
		if civ.war_recovery > 0.0 or civ.reconstruction_months > 0:
			_kv(mil_card, "War recovery", "%d%% · %d month(s) of reconstruction left" % [int(round(civ.war_recovery * 100.0)), civ.reconstruction_months], UITheme.warn())
	# Crown ambition of the current ruler.
	if civ.ambition_id != "" and AmbitionSim.AMBITIONS.has(civ.ambition_id):
		var amb: Dictionary = AmbitionSim.AMBITIONS[civ.ambition_id]
		var amb_prog: float = AmbitionSim.progress_fraction(world, civ)
		_section("Crown ambition")
		var amb_card: VBoxContainer = _card_vbox(12, 8)
		_bar_stat(amb_card, str(amb.get("name", "Legacy")), amb_prog, "%d%%" % int(round(amb_prog * 100.0)), UITheme.accent())
		amb_card.add_child(UIKit.wrapped(str(amb.get("summary", "")), 12, UITheme.dim()))
		_kv(amb_card, "Progress", AmbitionSim.progress_label(world, civ), UITheme.accent())
		var amb_ruler: String = civ.ruler.name if civ.ruler != null else "the ruler"
		_kv(amb_card, "Adopted", "Year %d by %s" % [civ.ambition_start_year, amb_ruler])
		if civ.ambition_done:
			_kv(amb_card, "Fulfilled", "Year %d" % civ.ambition_done_year, UITheme.good())
	# Goals and decisions (the ambition goal is always shown, including for player realms).
	var shown_goals: Array[String] = civ.goals.duplicate()
	var ambition_goal: String = AmbitionSim.goal_text(civ)
	if ambition_goal != "" and not shown_goals.has(ambition_goal):
		shown_goals.append(ambition_goal)
	if not shown_goals.is_empty():
		_section("Current goals")
		var gcard: VBoxContainer = _card_vbox(12, 8)
		for g: String in shown_goals:
			gcard.add_child(UIKit.label("• " + g, 12, UITheme.text(), false, true))
	var dcard: VBoxContainer = _card_vbox(12, 8)
	if civ.last_decision != "":
		dcard.add_child(UIKit.label("Latest decision: " + civ.last_decision, 11, UITheme.dim(), false, true))
	if not civ.decision_log.is_empty():
		var start_i: int = maxi(0, civ.decision_log.size() - 5)
		for i: int in range(civ.decision_log.size() - 1, start_i - 1, -1):
			dcard.add_child(UIKit.label("· " + civ.decision_log[i], 10, UITheme.faint(), false, true))
	# Armies of this realm.
	var own_armies: Array[ArmyState] = []
	for aa: ArmyState in world.armies:
		if aa.active and aa.civ_id == civ.id:
			own_armies.append(aa)
	if not own_armies.is_empty():
		_section("Armies")
		var acard: VBoxContainer = _card_vbox(10, 8)
		for oa: ArmyState in own_armies:
			var oaid: int = oa.id
			var ocmd: NotablePerson = ArmySim.commander_of(world, oa)
			_list_button(acard, oa.display_name(), "%s · %d soldiers · morale %d%% · led by %s" % [oa.status_label(), int(round(oa.strength)), int(round(oa.morale * 100.0)), ocmd.name if ocmd != null else "no commander"], func() -> void: app.set_selection({"type": "army", "id": oaid}), "Inspect")
	# Settlements.
	_section("Settlements")
	var scard: VBoxContainer = _card_vbox(10, 8)
	for sid2: int in civ.settlement_ids:
		var cs: SettlementState = world.settlement(sid2)
		if cs == null or cs.civ_id != civ.id:
			continue
		var sid_copy: int = cs.id
		_list_button(scard, cs.name + ("  (capital)" if civ.capital_id == cs.id else ""), "%s people · %s · satisfaction %d%% · food %d%%" % [UIKit.fmt_int(cs.population), cs.tier, int(round(cs.satisfaction * 100.0)), int(round(cs.last_food_ratio * 100.0))], func() -> void: app.set_selection({"type": "settlement", "id": sid_copy}), "View")
	# Notables.
	_section("Notable people")
	var ncard: VBoxContainer = _card_vbox(10, 8)
	var seen: Dictionary = {}
	if civ.ruler != null:
		seen[civ.ruler.id] = true
	for n: NotablePerson in civ.notables:
		seen[n.id] = true
	var shown: int = 0
	if civ.ruler != null and shown < 6:
		var nrid: int = civ.ruler.id
		_list_button(ncard, "%s — %s" % [civ.ruler.name, civ.ruler_title()], "Age %d · %s" % [civ.ruler.age, civ.ruler.trait_names()], func() -> void: app.set_selection({"type": "notable", "civ_id": civ.id, "id": nrid}), "View")
		shown += 1
	for n2: NotablePerson in civ.notables:
		if shown >= 6 or not n2.alive:
			continue
		var nid2: int = n2.id
		_list_button(ncard, "%s — %s" % [n2.name, n2.role_display()], "Age %d · %s" % [n2.age, n2.trait_names()], func() -> void: app.set_selection({"type": "notable", "civ_id": civ.id, "id": nid2}), "View")
		shown += 1
	if shown == 0:
		ncard.add_child(UIKit.dim_label("No living notables are recorded."))
	# Living culture, faith and society.
	_section("Culture and identity")
	var cult_card: VBoxContainer = _card_vbox(12, 10)
	var ident: Dictionary = civ.culture_identity
	if ident.is_empty():
		cult_card.add_child(UIKit.dim_label("No detailed cultural identity recorded yet."))
	else:
		_kv(cult_card, "Culture", "%s · %s era · generation %d" % [str(ident.get("name", civ.culture_name)), str(ident.get("era_name", "Founding Age")), int(ident.get("generation", 1))])
		_kv(cult_card, "Language", "%s (%s) · %s · dialect: %s" % [str(ident.get("language", civ.language_family)), str(ident.get("language_family", "")), str(ident.get("script", "oral tradition")), str(ident.get("dialect", "local speech"))])
		_kv(cult_card, "Openness to others", "%d%%" % int(round(float(ident.get("openness", 0.5)) * 100.0)))
		var val_chips: Array = []
		if typeof(ident.get("values")) == TYPE_ARRAY:
			for vv: Variant in ident["values"]:
				val_chips.append(str(vv))
		if not val_chips.is_empty():
			_chip_flow(cult_card, val_chips)
		var customs: Array = []
		if typeof(ident.get("customs")) == TYPE_ARRAY:
			customs = ident["customs"]
		elif typeof(ident.get("customs")) == TYPE_DICTIONARY:
			for ck: Variant in (ident["customs"] as Dictionary):
				customs.append(str(ck))
		var rows: Array = [
			["Traditions", _join_strings(ident.get("traditions", []))],
			["Holidays", _join_strings(ident.get("holidays", []))],
			["Customs", _join_strings(customs)],
			["Cultural practices", _join_strings(ident.get("practices", []))],
			["Cuisine", _join_strings(ident.get("foods", []))],
			["Clothing", str(ident.get("clothing", "")) + ((" · " + str(ident.get("dress_details", ""))) if str(ident.get("dress_details", "")) != "" else "")],
			["Architecture", str(ident.get("architecture", civ.culture_architecture))],
			["Art", str(ident.get("art", "")) + ((" · motifs: " + _join_strings(ident.get("art_motifs", []))) if typeof(ident.get("art_motifs")) == TYPE_ARRAY else "")],
			["Music", str(ident.get("music", ""))],
			["Social norms", _join_strings(ident.get("norms", []))],
			["Family", str(ident.get("family", ""))],
			["Learning", str(ident.get("education", ""))],
			["Greeting", str(ident.get("greeting", ""))]
		]
		for hrow: Array in rows:
			if str(hrow[1]) != "":
				cult_card.add_child(UIKit.wrapped("%s: %s" % [str(hrow[0]), str(hrow[1])], 11, UITheme.dim()))
		var loans_txt: String = _join_strings(ident.get("loanwords", []))
		if loans_txt != "":
			cult_card.add_child(UIKit.wrapped("Loanwords and borrowed ideas: " + loans_txt, 11, UITheme.faint()))
		var shared: Array = ident.get("shared_traditions", []) if typeof(ident.get("shared_traditions")) == TYPE_ARRAY else []
		if not shared.is_empty():
			cult_card.add_child(UIKit.wrapped("Cultural exchange: " + ", ".join(shared), 11, UITheme.faint()))
		if str(ident.get("historical_identity", "")) != "":
			cult_card.add_child(UIKit.wrapped("Historical memory: " + str(ident.get("historical_identity", "")), 11, UITheme.dim()))
		if str(ident.get("identity_story", "")) != "":
			cult_card.add_child(UIKit.wrapped(str(ident.get("identity_story", "")), 11, UITheme.faint()))
		if str(ident.get("faith_name", "")) != "":
			var dn: String = str(ident.get("denomination_name", ""))
			_kv(cult_card, "Faith in daily life", "%s%s · symbol %s %s" % [str(ident.get("faith_name", "")), (" (" + dn + ")") if dn != "" else "", str(ident.get("faith_glyph", "")), str(ident.get("faith_symbol", ""))])
		cult_card.add_child(UIKit.wrapped("Cultural influence: %d" % int(round(civ.culture_influence)), 11, UITheme.faint()))
	_section("Faith and belief")
	var faith_card: VBoxContainer = _card_vbox(12, 10)
	var state_rel: int = civ.state_religion_id
	if state_rel >= 0:
		_list_button(faith_card, "State religion: " + ReligionSim.religion_name(world, state_rel), "The realm's official faith", func() -> void: app.set_selection({"type": "religion", "id": state_rel}), "Open")
	else:
		_kv(faith_card, "State religion", "None (secular or plural)")
	var fb: Array[Dictionary] = ReligionSim.faith_breakdown(world, civ.religion_mix)
	if fb.is_empty():
		faith_card.add_child(UIKit.dim_label("No faith is recorded in this realm."))
	for fitem: Dictionary in fb:
		var frid: int = int(fitem.get("id", -1))
		var fshare: float = float(fitem.get("share", 0.0))
		_list_button(faith_card, "%s — %s" % [str(fitem.get("name", "Faith")), ReligionSim.denomination_name(world, frid, civ.denomination_id) if frid == civ.religion_id else ""], "%d%% of people follow this faith" % int(round(fshare * 100.0)), func() -> void: app.set_selection({"type": "religion", "id": frid}), "Open")
	var maj_rel: Dictionary = ReligionSim.religion_by_id(world, civ.religion_id)
	if not maj_rel.is_empty():
		_kv(faith_card, "Majority symbol", "%s %s — %s" % [str(maj_rel.get("symbol_glyph", "")), str(maj_rel.get("symbol", "")), str(maj_rel.get("symbol_meaning", ""))])
		_kv(faith_card, "Religious leader", "%s (%s)" % [str(maj_rel.get("leader_name", maj_rel.get("prophet", "Unknown"))), str(maj_rel.get("leader_title", maj_rel.get("clergy_title", "Leader")))])
		_kv(faith_card, "Places of worship", "%d temple levels in %d settlements" % [int(maj_rel.get("places_of_worship", 0)), int(maj_rel.get("temple_settlements", 0))])
	_bar_stat(faith_card, "Religious tolerance", clampf(civ.religious_tolerance, 0.0, 1.0), "%d%%" % int(round(civ.religious_tolerance * 100.0)), UITheme.value_color(civ.religious_tolerance))
	_bar_stat(faith_card, "Secularism", clampf(civ.secularism, 0.0, 1.0), "%d%%" % int(round(civ.secularism * 100.0)), UITheme.info())
	_bar_stat(faith_card, "Clergy power", clampf(civ.clergy_power, 0.0, 1.0), "%d%%" % int(round(civ.clergy_power * 100.0)), UITheme.warn())
	_bar_stat(faith_card, "Religious tension", clampf(civ.religious_tension, 0.0, 1.0), "%d%%" % int(round(civ.religious_tension * 100.0)), UITheme.value_color(1.0 - civ.religious_tension))
	_section("Society and classes")
	var soc_card: VBoxContainer = _card_vbox(12, 10)
	_kv(soc_card, "Society type", SocietySim.society_name(civ.society_type), UITheme.teal())
	soc_card.add_child(UIKit.wrapped(SocietySim.society_desc(civ.society_type), 11, UITheme.dim()))
	_kv(soc_card, "Institutions", _join_strings(SocietySim.society_institutions(civ.society_type)))
	_kv(soc_card, "Power structure", SocietySim.power_structure(civ.society_type))
	_kv(soc_card, "Laws and custom", _join_strings(SocietySim.society_laws(civ.society_type)))
	_kv(soc_card, "Social relations", SocietySim.social_relations(civ.society_type))
	var soc_traits: Array = SocietySim.society_traits(civ.society_type)
	if not soc_traits.is_empty():
		_chip_flow(soc_card, soc_traits)
	_bar_stat(soc_card, "Social mobility", clampf(civ.social_mobility, 0.0, 1.0), "%d%%" % int(round(civ.social_mobility * 100.0)), UITheme.value_color(civ.social_mobility))
	var wealth_flow: HFlowContainer = HFlowContainer.new()
	wealth_flow.add_theme_constant_override("h_separation", 4)
	wealth_flow.add_theme_constant_override("v_separation", 4)
	soc_card.add_child(wealth_flow)
	for cidw: String in GameData.CLASS_IDS:
		if civ.class_wealth.has(cidw):
			wealth_flow.add_child(UIKit.chip("%s x%.1f" % [GameData.class_display(cidw), float(civ.class_wealth[cidw])], UITheme.inset(), UITheme.dim(), 10))
	if GovernmentSim.is_elective(civ.government):
		_kv(soc_card, "Next election", "Year %d" % int(civ.next_election_year))
	_section("Citizens to follow")
	var cit_card: VBoxContainer = _card_vbox(10, 8)
	var shown_citizens: int = 0
	for s_cit: SettlementState in world.civ_settlements(civ.id):
		for cv: Variant in (s_cit.citizens + s_cit.household_members):
			if shown_citizens >= 6 or typeof(cv) != TYPE_DICTIONARY or not bool((cv as Dictionary).get("alive", true)):
				continue
			var cd: Dictionary = cv
			var cid_c: int = int(cd.get("id", -1))
			var sid_c: int = s_cit.id
			var stage_c: String = str(cd.get("life_stage", CitizenLife.life_stage_for(int(cd.get("age", 0)))))
			_list_button(cit_card, SocietySim.describe_citizen(world, cd), "%s · %s · aims to %s" % [s_cit.name, stage_c, SocietySim.aspiration_name(str(cd.get("aspiration", "community"))).to_lower()], func() -> void: app.set_selection({"type": "citizen", "sid": sid_c, "id": cid_c}), "Citizen")
			shown_citizens += 1
	if shown_citizens == 0:
		cit_card.add_child(UIKit.dim_label("No representative citizens are recorded yet."))
	# Wars involving the realm.
	var wars_here: Array[WarState] = []
	for w: WarState in world.wars:
		if w.active and (w.attacker == civ.id or w.defender == civ.id):
			wars_here.append(w)
	if not wars_here.is_empty():
		_section("Active wars")
		var wcard: VBoxContainer = _card_vbox(10, 8)
		for w2: WarState in wars_here:
			var wid2: int = w2.id
			var persp: float = ConflictSim.war_perspective(w2, civ.id)
			_list_button(wcard, w2.display_name(world), "Your side's war score %s · exhaustion %d%%" % [UIKit.signed_int(persp), int(round(ConflictSim.war_exhaustion_for(w2, civ.id) * 100.0))], func() -> void: app.set_selection({"type": "war", "id": wid2}), "View", "danger")
	# Government and taxation.
	if can_manage:
		_section("Government and taxation")
		var gv: VBoxContainer = _card_vbox(12, 10)
		var tax_row: HBoxContainer = UIKit.hbox(6)
		var tl: Label = UIKit.label("Tax rate: %d%%" % int(round(civ.tax_rate * 100.0)), 12, UITheme.text())
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tax_row.add_child(tl)
		_action_button(tax_row, "-1%", func() -> void: _do_tax(-0.01), "secondary")
		_action_button(tax_row, "+1%", func() -> void: _do_tax(0.01), "secondary")
		gv.add_child(tax_row)
		gv.add_child(UIKit.wrapped("Taxes pay for administration, roads, and armies, but high rates and war weariness reduce satisfaction.", 11, UITheme.faint()))
		gv.add_child(UIKit.dim_label("Government: %s" % GameData.government_name(civ.government)))
		var reform_chk: Dictionary = PoliticsSim.can_reform_government(world, civ)
		var gov_flow: HFlowContainer = HFlowContainer.new()
		gov_flow.add_theme_constant_override("h_separation", 5)
		gov_flow.add_theme_constant_override("v_separation", 5)
		gv.add_child(gov_flow)
		for gid: String in GameData.governments:
			if gid == civ.government:
				continue
			var gdef: Dictionary = GameData.governments[gid]
			var gname: String = str(gdef.get("name", gid.capitalize()))
			var gb: Button = UIKit.small_button("Reform: " + gname, "secondary", 10)
			gb.disabled = not bool(reform_chk["ok"])
			gb.tooltip_text = ("Costs 30 gold and lowers stability briefly. %s" % str(gdef.get("description", ""))) if bool(reform_chk["ok"]) else str(reform_chk.get("reason", ""))
			if not gb.disabled:
				var gid_copy: String = gid
				gb.pressed.connect(func() -> void: _do_reform(gid_copy))
			gov_flow.add_child(gb)
		if not bool(reform_chk["ok"]):
			gv.add_child(UIKit.wrapped(str(reform_chk.get("reason", "")), 11, UITheme.faint()))
	# Laws.
	_section("Laws")
	var lcard: VBoxContainer = _card_vbox(12, 10)
	if can_manage:
		for lid: String in GameData.laws:
			var ldef: Dictionary = GameData.laws[lid]
			var active: bool = civ.has_law(lid)
			var lchk: Dictionary = PoliticsSim.can_change_law(world, civ, lid)
			var lname: String = str(ldef.get("name", lid.capitalize()))
			var eff_txt: String = TechnologySim.effects_summary(ldef.get("effects", {}))
			var lsub: String = eff_txt if eff_txt != "" else str(ldef.get("description", ""))
			if bool(ldef.get("upkeep_pct", 0.0) > 0.0):
				lsub += " · upkeep %d%% of taxes" % int(round(float(ldef.get("upkeep_pct", 0.0)) * 100.0))
			var lreason: String = str(ldef.get("description", ""))
			if not bool(lchk["ok"]):
				lreason += "\n" + str(lchk.get("reason", ""))
			_list_button(lcard, lname + ("  • active" if active else ""), lsub, func() -> void: _do_toggle_law(lid), "Repeal" if active else "Enact", "danger" if active else "secondary", not bool(lchk["ok"]), lreason)
	else:
		var active_names: Array = []
		for lid2: String in civ.laws:
			if bool(civ.laws[lid2]):
				active_names.append(GameData.law_name(lid2))
		if active_names.is_empty():
			lcard.add_child(UIKit.dim_label("No standing laws."))
		else:
			_chip_flow(lcard, active_names)
		lcard.add_child(UIKit.wrapped("Only the Manage role can change laws, taxes, research, and government.", 11, UITheme.faint()))
	# Technology.
	_section("Knowledge and research")
	var tcard: VBoxContainer = _card_vbox(12, 10)
	_kv(tcard, "Research output", "%.1f points per month" % TechnologySim.research_points(world, civ))
	_kv(tcard, "Discoveries", "%d of %d" % [_tech_count(civ), GameData.technologies.size()])
	var focus: String = civ.research_focus
	var focus_cost: float = 50.0
	var mastered: bool = TechnologySim.is_fully_learned(civ)
	if mastered:
		tcard.add_child(UIKit.wrapped("All %d known sciences are mastered. Scholars and engineers now speed the realm's Great Works." % GameData.technologies.size(), 11, UITheme.dim()))
	elif focus != "":
		var fdef: Dictionary = GameData.technologies.get(focus, {})
		focus_cost = float(fdef.get("cost", 50.0))
		var prog: float = clampf(float(civ.research.get(focus, 0.0)) / maxf(focus_cost, 1.0), 0.0, 1.0)
		_bar_stat(tcard, "Studying: " + GameData.tech_name(focus), prog, "%d%%" % int(round(prog * 100.0)), UITheme.teal())
		tcard.add_child(UIKit.wrapped(str(fdef.get("description", "")), 11, UITheme.dim()))
	else:
		tcard.add_child(UIKit.dim_label("No research focus is set. Scholars will choose one soon."))
	if can_manage and not mastered:
		var avail: Array[String] = TechnologySim.available_techs(civ)
		avail.sort_custom(func(a: String, b: String) -> bool: return float(GameData.technologies[a].get("cost", 50.0)) < float(GameData.technologies[b].get("cost", 50.0)))
		for tid: String in avail:
			if tid == focus:
				continue
			var tdef: Dictionary = GameData.technologies.get(tid, {})
			var tcost: float = float(tdef.get("cost", 50.0))
			var cur: float = float(civ.research.get(tid, 0.0))
			var tname: String = str(tdef.get("name", tid.capitalize()))
			_list_button(tcard, tname, "%d research points%s · %s" % [int(tcost), (" · %d already gathered" % int(cur)) if cur > 0.5 else "", str(tdef.get("description", ""))], func() -> void: _do_focus(tid), "Study")
	# Great Works: late-game national projects that open after full mastery.
	_section("Great Works")
	var gcard: VBoxContainer = _card_vbox(12, 10)
	var done_works: int = ProgressSim.completed_count(civ)
	if not mastered:
		gcard.add_child(UIKit.wrapped("Great Works open when the realm has mastered all %d known sciences (%d of %d so far). Each is a long national project with a lasting effect on the realm." % [GameData.technologies.size(), _tech_count(civ), GameData.technologies.size()], 11, UITheme.faint()))
	else:
		var chosen_tradition: String = ProgressSim.reconcile_tradition(civ)
		_kv(gcard, "Completed", "%d of %d" % [done_works, ProgressSim.work_target_count(civ)])
		if chosen_tradition != "":
			_kv(gcard, "Tradition", ProgressSim.tradition_name(chosen_tradition))
		else:
			gcard.add_child(UIKit.wrapped("Choose a tradition by starting its first branch work: Commerce and Communications, Industry and Enterprise, or Civic and Culture. The other two traditions then close to this realm.", 11, UITheme.dim()))
		if civ.active_great_work != "":
			var awid: String = civ.active_great_work
			var adef: Dictionary = GameData.great_works.get(awid, {})
			var effort: float = maxf(float(adef.get("effort", 1.0)), 1.0)
			var wprog: float = clampf(civ.great_work_progress / effort, 0.0, 1.0)
			_bar_stat(gcard, "Building: " + str(adef.get("name", awid)), wprog, "%d%%" % int(round(wprog * 100.0)), UITheme.teal())
			var again: String = TechnologySim.effects_summary(adef.get("effects", {}))
			gcard.add_child(UIKit.wrapped("%s%s" % [str(adef.get("description", "")), (" Gains: " + again + ".") if again != "" else ""], 11, UITheme.dim()))
		else:
			gcard.add_child(UIKit.dim_label("No Great Work is under construction."))
		var done_names: Array = []
		for wid: String in GameData.great_works:
			if bool(civ.great_works.get(wid, false)):
				done_names.append(str(GameData.great_works[wid].get("name", wid)))
		if not done_names.is_empty():
			gcard.add_child(UIKit.wrapped("Completed: " + ", ".join(done_names), 11, UITheme.dim()))
		if ProgressSim.has_unfinished_accessible_work(civ):
			if not can_manage:
				gcard.add_child(UIKit.wrapped("Autonomous rulers choose a Great Work when the treasury and stores are ready.", 11, UITheme.faint()))
			for wid2: String in GameData.great_works:
				if bool(civ.great_works.get(wid2, false)) or wid2 == civ.active_great_work:
					continue
				var wdef: Dictionary = GameData.great_works[wid2]
				var wname: String = str(wdef.get("name", wid2))
				var wchk: Dictionary = ProgressSim.can_start_work(world, civ, wid2)
				var wcost: Dictionary = wchk.get("cost", ProgressSim.work_cost(world, civ, wid2))
				var wbranch: String = str(wdef.get("branch", ""))
				var wbranch_text: String = ("Tradition: %s · " % ProgressSim.tradition_name(wbranch)) if wbranch != "" else "Common work · "
				var wsub: String = "%sCost: %s · Gains: %s · +%d prestige" % [wbranch_text, _cost_text(wcost), TechnologySim.effects_summary(wdef.get("effects", {})), int(round(float(wdef.get("prestige", 0.0))))]
				if not bool(wchk["ok"]):
					wsub = str(wchk.get("reason", "")) + " · " + wsub
				if can_manage:
					var wid_copy: String = wid2
					_list_button(gcard, wname, wsub, func() -> void: _do_start_work(wid_copy), "Start", "primary" if bool(wchk["ok"]) else "secondary", not bool(wchk["ok"]), str(wchk.get("reason", "")))
				else:
					gcard.add_child(UIKit.wrapped("%s — %s" % [wname, wsub], 11, UITheme.dim()))
			if can_manage:
				gcard.add_child(UIKit.wrapped("Only one Great Work can be under construction at a time. Each realm follows one of three exclusive traditions, so its choice of branch works shapes its late-game path. Monthly progress rises with research output and the quality of administration.", 11, UITheme.faint()))
		else:
			gcard.add_child(UIKit.wrapped("All Great Works available to this realm are complete. Rival traditions remain closed.", 11, UITheme.dim()))
	# Charts.
	_section("Realm history")
	var hp: Array = _hist_points(civ.history, "pop")
	_make_chart(_content, [{"name": "People", "color": UITheme.accent(), "points": hp}], "", "%.0f")
	var tp: Array = _hist_points(civ.history, "treasury")
	_make_chart(_content, [{"name": "Treasury", "color": UITheme.good(), "points": tp}], " gold", "%.0f")
	# Diplomacy.
	_section("Diplomacy")
	var dcard2: VBoxContainer = _card_vbox(12, 10)
	var others: Array[CivilizationState] = []
	for o: CivilizationState in world.alive_civs():
		if o.id != civ.id:
			others.append(o)
	if others.is_empty():
		dcard2.add_child(UIKit.dim_label("No other realms exist."))
	for other: CivilizationState in others:
		_add_diplomacy_card(dcard2, world, civ, other, can_manage)


func _tech_count(civ: CivilizationState) -> int:
	var n: int = 0
	for k: Variant in civ.techs:
		if bool(civ.techs[k]):
			n += 1
	return n


func _add_diplomacy_card(parent: Control, world: WorldState, civ: CivilizationState, other: CivilizationState, can_manage: bool) -> void:
	var ocard: VBoxContainer = _card_vbox(12, 10)
	# Header row: name + relation.
	var head: HBoxContainer = UIKit.hbox(6)
	var name_l: Label = UIKit.label(other.name, 14, UITheme.civ_color(other).lightened(0.25))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	var rel: float = civ.relation_with(other.id)
	head.add_child(UIKit.chip("%s%d" % ["+" if rel >= 0.0 else "", int(round(rel))], UITheme.inset(), UITheme.value_color((rel + 100.0) / 200.0), 10))
	ocard.add_child(head)
	# Relation bar from -100..+100.
	var norm: float = clampf((rel + 100.0) / 200.0, 0.0, 1.0)
	var rel_color: Color = UITheme.good() if rel >= 30.0 else (UITheme.warn() if rel >= -10.0 else UITheme.bad())
	ocard.add_child(UIKit.bar(norm, rel_color, 6))
	# Reasons.
	var reasons: Array = civ.relation_reasons.get(str(other.id), [])
	if not reasons.is_empty():
		var rtxt: String = ""
		var max_r: int = mini(3, reasons.size())
		for i: int in range(max_r):
			rtxt += ("\n" if i > 0 else "") + "· " + str(reasons[i])
		var rl: Label = UIKit.label(rtxt.strip_edges(), 10, UITheme.faint(), false, true)
		ocard.add_child(rl)
	# Status row: treaties / war / truce.
	var status_flow: HFlowContainer = HFlowContainer.new()
	status_flow.add_theme_constant_override("h_separation", 5)
	status_flow.add_theme_constant_override("v_separation", 5)
	ocard.add_child(status_flow)
	var war: WarState = world.war_between(civ.id, other.id)
	if war != null:
		status_flow.add_child(UIKit.chip("AT WAR", Color(UITheme.bad().r, UITheme.bad().g, UITheme.bad().b, 0.2), UITheme.bad(), 10))
	else:
		var truce_year: float = float(civ.truces.get(str(other.id), 0.0))
		if truce_year > float(world.year):
			status_flow.add_child(UIKit.chip("Truce until Year %d" % int(truce_year), UITheme.inset(), UITheme.dim(), 10))
		for kind: String in DiplomacySim.TREATY_KINDS:
			if civ.treaty_with(other.id, kind) and other.treaty_with(civ.id, kind):
				status_flow.add_child(UIKit.chip(str(DiplomacySim.TREATY_NAMES.get(kind, kind)), Color(UITheme.good().r, UITheme.good().g, UITheme.good().b, 0.14), UITheme.good(), 10))
		if civ.embargoes.has(other.id):
			status_flow.add_child(UIKit.chip("Your embargo", Color(UITheme.bad().r, UITheme.bad().g, UITheme.bad().b, 0.16), UITheme.bad(), 10))
		if other.embargoes.has(civ.id):
			status_flow.add_child(UIKit.chip("Their embargo", Color(UITheme.warn().r, UITheme.warn().g, UITheme.warn().b, 0.16), UITheme.warn(), 10))
	# Summary line.
	var relation_extra: String = ""
	if war != null:
		relation_extra = "War score for %s: %s · began Year %d" % [civ.name, UIKit.signed_int(ConflictSim.war_perspective(war, civ.id)), war.start_year]
	else:
		relation_extra = "%s · %s · army %s" % [GameData.government_name(other.government), other.culture_name, UIKit.fmt_int(other.military)]
	if relation_extra != "":
		ocard.add_child(UIKit.label(relation_extra, 11, UITheme.dim(), false, true))
	if not can_manage:
		return
	# Action buttons.
	var act: HFlowContainer = HFlowContainer.new()
	act.add_theme_constant_override("h_separation", 5)
	act.add_theme_constant_override("v_separation", 5)
	ocard.add_child(act)
	var oid: int = other.id
	if war != null:
		var wid: int = war.id
		_action_button(act, "Sue for Peace", func() -> void: _do_diplomacy("peace", oid), "primary")
		_action_button(act, "View War", func() -> void: app.set_selection({"type": "war", "id": wid}), "secondary")
		return
	_action_button(act, "Send Gift (20)", func() -> void: _do_diplomacy("gift", oid), "secondary")
	if not (civ.treaty_with(oid, "trade") and other.treaty_with(civ.id, "trade")):
		_action_button(act, "Trade Pact", func() -> void: _do_diplomacy("trade", oid), "secondary")
	if not (civ.treaty_with(oid, "non_aggression") and other.treaty_with(civ.id, "non_aggression")):
		_action_button(act, "Non-Aggression Pact", func() -> void: _do_diplomacy("non_aggression", oid), "secondary")
	if not (civ.treaty_with(oid, "alliance") and other.treaty_with(civ.id, "alliance")):
		_action_button(act, "Alliance", func() -> void: _do_diplomacy("alliance", oid), "secondary")
	if civ.treaty_with(oid, "alliance") and other.treaty_with(civ.id, "alliance"):
		_action_button(act, "Propose Union", func() -> void: _do_diplomacy("union", oid), "secondary", false, "Invite a smaller allied realm to unite peacefully under your government (relations 82+ needed).")
	if other.overlord_id == civ.id:
		_action_button(act, "Release Subject", func() -> void: _do_diplomacy("release_subject", oid), "secondary", false, "End the tribute or vassal tie and restore full independence.")
	elif civ.overlord_id < 0 and other.overlord_id < 0 and other.subjects.is_empty():
		_action_button(act, "Offer Tributary", func() -> void: _do_diplomacy("tributary", oid), "secondary", false, "Offer protection in exchange for annual tribute. Needs strength or war pressure and a willing court.")
		_action_button(act, "Offer Vassalage", func() -> void: _do_diplomacy("vassal", oid), "secondary", false, "Offer a binding vassal oath. Needs clear strength and friendly relations.")
	if civ.embargoes.has(oid):
		_action_button(act, "Lift Embargo", func() -> void: _do_diplomacy("embargo_off", oid), "secondary")
	else:
		_action_button(act, "Embargo", func() -> void: _do_diplomacy("embargo_on", oid), "secondary")
	var war_chk: Dictionary = ConflictSim.can_declare_war(world, civ, other)
	_action_button(act, "Declare War", func() -> void: _do_diplomacy("war", oid), "danger", not bool(war_chk["ok"]), str(war_chk.get("reason", "Declare war on this realm.")))


# ------------------------------ NOTABLE PANEL ------------------------------

func _build_notable(world: WorldState, sel: Dictionary) -> void:
	var n: NotablePerson = app.find_notable(sel)
	if n == null:
		_set_header("Notable", "Person not found", "")
		return
	var civ: CivilizationState = world.civ(int(sel.get("civ_id", -1)))
	var cname: String = civ.name if civ != null else "Unknown realm"
	_set_header("Notable · " + n.role_display(), n.name, "%s%s" % [n.role_display(), " of " + cname if cname != "" else ""])
	var card: VBoxContainer = _card_vbox()
	_kv(card, "Role", n.role_display())
	_kv(card, "Age", str(n.age))
	_kv(card, "Alive", "Yes" if n.alive else "No", UITheme.good() if n.alive else UITheme.bad())
	if n.dynasty != "":
		_kv(card, "Dynasty", n.dynasty)
	_kv(card, "Background", n.background if n.background != "" else "Unknown")
	if n.culture_name != "":
		_kv(card, "Culture", n.culture_name)
	if n.religion_id >= 0 and world != null:
		_kv(card, "Faith", ReligionSim.religion_name(world, n.religion_id))
	if n.aspiration != "":
		_kv(card, "Aspiration", SocietySim.aspiration_name(n.aspiration), UITheme.accent())
	if n.role == "ruler" and civ != null and civ.ruler != null and civ.ruler.id == n.id and civ.ambition_id != "" and AmbitionSim.AMBITIONS.has(civ.ambition_id):
		var camb: Dictionary = AmbitionSim.AMBITIONS[civ.ambition_id]
		var amb_text: String = str(camb.get("name", "Legacy"))
		if civ.ambition_done:
			amb_text += " (fulfilled Year %d)" % civ.ambition_done_year
		_kv(card, "Crown ambition", amb_text, UITheme.accent())
	if not n.personality.is_empty():
		var pchips: Array = []
		for pk: Variant in n.personality:
			pchips.append("%s %d%%" % [str(pk).capitalize(), int(round(float(n.personality[pk]) * 100.0))])
		_chip_flow(card, pchips)
	if not n.fears.is_empty():
		_kv(card, "Fears", ", ".join(n.fears))
	if not n.values.is_empty():
		_kv(card, "Values", ", ".join(n.values))
	if not n.loyalties.is_empty():
		_kv(card, "Loyalties", ", ".join(n.loyalties))
	if n.wealth > 0.0:
		_kv(card, "Personal wealth", "%d gold" % int(round(n.wealth)), UITheme.accent())
	if not n.family.is_empty():
		_kv(card, "Family", ", ".join(n.family))
	if civ != null:
		var fsel: Dictionary = {"type": "notable", "civ_id": civ.id, "id": n.id}
		_action_button(card, "Stop Following" if app.is_following(fsel) else "Follow", func() -> void: app.toggle_follow(fsel), "secondary", not n.alive)
	if not n.traits.is_empty():
		var ch: VBoxContainer = _card_vbox(12, 8)
		ch.add_child(UIKit.section("Traits"))
		var flow: HFlowContainer = HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 5)
		flow.add_theme_constant_override("v_separation", 5)
		ch.add_child(flow)
		for t: String in n.traits:
			var tt: String = GameData.trait_name(t)
			var chip: PanelContainer = UIKit.chip(tt, UITheme.accent_soft(), UITheme.accent(), 11)
			chip.tooltip_text = str(GameData.leader_traits.get(t, {}).get("description", ""))
			flow.add_child(chip)
	_section("Abilities")
	var skill_card: VBoxContainer = _card_vbox()
	for p: Array in [["statecraft", "Statecraft"], ["martial", "Command"], ["learning", "Learning"], ["charm", "Charm"]]:
		var v: float = n.skill(str(p[0]))
		_bar_stat(skill_card, str(p[1]), v, "%d%%" % int(round(v * 100.0)), UITheme.accent())
	if civ != null:
		_section("Realm")
		var rc: VBoxContainer = _card_vbox(10, 8)
		_list_button(rc, civ.name, "%s · stability %d%% · %d people" % [GameData.government_name(civ.government), int(round(civ.stability * 100.0)), int(round(_civ_pop(world, civ)))], func() -> void: app.set_selection({"type": "civ", "id": civ.id}), "View")
		if n.role == "governor":
			for s: SettlementState in world.settlements:
				if s.governor != null and s.governor.id == n.id:
					var sid: int = s.id
					_list_button(rc, "Governs " + s.name, "%s people · satisfaction %d%%" % [UIKit.fmt_int(s.population), int(round(s.satisfaction * 100.0))], func() -> void: app.set_selection({"type": "settlement", "id": sid}), "View")
					break
	_section("Life and deeds")
	var hcard: VBoxContainer = _card_vbox(10, 8)
	if n.history.is_empty():
		hcard.add_child(UIKit.dim_label("No notable deeds are recorded yet."))
	else:
		for i: int in range(n.history.size() - 1, maxi(-1, n.history.size() - 10), -1):
			hcard.add_child(UIKit.wrapped(n.history[i], 11, UITheme.dim()))


# ------------------------------ CITIZEN PANEL ------------------------------

func _citizen_bond_pct(c: Dictionary, tid: int) -> String:
	for bv: Variant in c.get("bonds", []):
		if typeof(bv) == TYPE_DICTIONARY and int((bv as Dictionary).get("id", -1)) == tid:
			return " (%d%%)" % int(round(float((bv as Dictionary).get("strength", 0.3)) * 100.0))
	return ""


func _citizen_link(parent: Control, world: WorldState, tid: int, label: String, suffix: String = "") -> void:
	if tid < 0:
		return
	var target: Dictionary = SocietySim.find_citizen(world, tid)
	var ts: SettlementState = SocietySim.citizen_settlement(world, tid)
	if target.is_empty() or ts == null:
		parent.add_child(UIKit.wrapped("• %s: unknown" % label, 11, UITheme.faint()))
		return
	var tcid: int = tid
	var tsid: int = ts.id
	var status: String = "Alive" if bool(target.get("alive", true)) else "In memory"
	var sub: String = "%s · %s · %s" % [status, SocietySim.describe_citizen(world, target), ts.name]
	_list_button(parent, "%s: %s%s" % [label, str(target.get("name", "Citizen")), suffix], sub, func() -> void: app.set_selection({"type": "citizen", "sid": tsid, "id": tcid}), "View")


func _build_citizen(world: WorldState, sel: Dictionary) -> void:
	var c: Dictionary = app.find_citizen(sel)
	if c.is_empty():
		_set_header("Citizen", "Citizen not found", "This person is no longer recorded in the settlement.")
		return
	var cid: int = int(c.get("id", -1))
	var s: SettlementState = SocietySim.citizen_settlement(world, cid)
	if s == null:
		s = world.settlement(int(sel.get("sid", -1)))
	var civ: CivilizationState = world.civ(int(c.get("civ_id", s.civ_id if s != null else -1)))
	var place: String = s.name if s != null else "Unknown place"
	var alive: bool = bool(c.get("alive", true))
	var stage: String = str(c.get("life_stage", CitizenLife.life_stage_for(int(c.get("age", 0)))))
	_set_header("Citizen" if alive else "Citizen · In memory", str(c.get("name", "Citizen")), "%s, %d · %s · %s" % [str(c.get("occupation", "Villager")), int(c.get("age", 0)), place, civ.name if civ != null else "unknown realm"])
	if s != null and alive:
		var fsel: Dictionary = {"type": "citizen", "sid": s.id, "id": cid}
		_action_button(_content, "Stop Following" if app.is_following(fsel) else "Follow Citizen", func() -> void: app.toggle_follow(fsel), "secondary")
		_content.add_child(UIKit.wrapped("Follow this person to zoom in and watch their daily routine, home, work and choices as the realm changes around them.", 11, UITheme.faint()))
	# Life overview.
	_section("Life")
	var card: VBoxContainer = _card_vbox()
	_kv(card, "Age and stage", "%d · %s" % [int(c.get("age", 0)), stage])
	_kv(card, "Class", GameData.class_display(str(c.get("class_id", "farmers"))))
	_kv(card, "Occupation", str(c.get("occupation", "Villager")))
	_kv(card, "Work", "%s · %s" % [str(c.get("employment_status", "Working")), str(c.get("workplace_name", CitizenLife.workplace_label(str(c.get("workplace", "work")), s)))])
	_kv(card, "Neighborhood", str(c.get("neighborhood", "Old Town")))
	var comm: Dictionary = c.get("community", {}) if typeof(c.get("community")) == TYPE_DICTIONARY else {}
	_kv(card, "Community role", "%s · standing %d%%" % [str(comm.get("role", "Resident")), int(round(float(comm.get("standing", 0.3)) * 100.0))])
	_kv(card, "Culture", str(c.get("culture", civ.culture_name if civ != null else "Unknown")))
	_kv(card, "Faith", str(c.get("religion_name", "Unknown")))
	_kv(card, "Living standard", "%s (%d%%)" % [str(c.get("living_standard", "Modest")), int(round(float(c.get("living_score", 0.4)) * 100.0))])
	_kv(card, "Personal wealth", "%d gold" % int(round(float(c.get("wealth", 0.0)))), UITheme.accent())
	_kv(card, "Income", "%.1f gold a year" % float(c.get("income", 0.0)))
	if alive:
		_kv(card, "Status", "Alive", UITheme.good())
	else:
		_kv_wrap(card, "Status", "%s in Year %d" % [str(c.get("archive_reason", "Died")), int(c.get("death_year", world.year))], UITheme.bad())
	if float(c.get("migrated_year", -999)) > -900:
		_kv(card, "Moved here", "Year %d" % int(c.get("migrated_year", 0)))
	# Needs and preferences.
	_section("Needs and preferences")
	var ncard: VBoxContainer = _card_vbox()
	var needs: Dictionary = c.get("needs", {}) if typeof(c.get("needs")) == TYPE_DICTIONARY else {}
	for nk: String in CitizenLife.NEED_NAMES.keys():
		var nv: float = clampf(float(needs.get(nk, 0.5)), 0.0, 1.0)
		_bar_stat(ncard, str(CitizenLife.NEED_NAMES[nk]), nv, "%d%%" % int(round(nv * 100.0)), UITheme.value_color(nv))
	var mood_v: float = clampf(float(c.get("mood", 0.5)), 0.0, 1.0)
	_bar_stat(ncard, "Mood", mood_v, "%d%%" % int(round(mood_v * 100.0)), UITheme.value_color(mood_v))
	var prefs: Dictionary = c.get("preferences", {}) if typeof(c.get("preferences")) == TYPE_DICTIONARY else {}
	if not prefs.is_empty():
		_chip_flow(ncard, ["Likes %s" % str(prefs.get("favorite_food", "bread")), "Pastime: %s" % str(prefs.get("pastime", "rest")), "Values %s" % str(prefs.get("ideal", "family"))])
	# Aspiration, decisions and agency.
	var asp: String = str(c.get("aspiration", "community"))
	var adef: Dictionary = SocietySim.ASPIRATIONS.get(asp, {})
	_section("Aspiration")
	var acard: VBoxContainer = _card_vbox()
	_bar_stat(acard, str(adef.get("name", SocietySim.aspiration_name(asp))), clampf(float(c.get("goal_progress", 0.0)), 0.0, 1.0), "%d%%" % int(round(float(c.get("goal_progress", 0.0)) * 100.0)), UITheme.accent())
	acard.add_child(UIKit.wrapped(str(adef.get("desc", "")), 11, UITheme.dim()))
	acard.add_child(UIKit.wrapped("This season: %s" % str(c.get("current_activity", "At daily work")), 11, UITheme.text()))
	if alive:
		var last_d: Dictionary = c.get("last_decision", {}) if typeof(c.get("last_decision")) == TYPE_DICTIONARY else {}
		if not last_d.is_empty():
			_section("Choices and decisions")
			var dcard: VBoxContainer = _card_vbox()
			_kv_wrap(dcard, "Latest choice", "%s (Year %d, age %d)" % [str(last_d.get("label", "A personal choice")), int(last_d.get("year", 0)), int(last_d.get("age", 0))], UITheme.teal())
			dcard.add_child(UIKit.wrapped("Why: " + str(last_d.get("reason", "")), 11, UITheme.dim()))
			var dlog: Array = c.get("decision_log", []) if typeof(c.get("decision_log")) == TYPE_ARRAY else []
			for di: int in range(dlog.size() - 1, maxi(-1, dlog.size() - 7), -1):
				var de: Dictionary = dlog[di] if typeof(dlog[di]) == TYPE_DICTIONARY else {}
				dcard.add_child(UIKit.wrapped("• Year %d — %s: %s" % [int(de.get("year", 0)), str(CitizenLife.ACTION_LABELS.get(str(de.get("action", "")), str(de.get("action", "")))), str(de.get("reason", ""))], 11, UITheme.dim()))
	# Personality and beliefs.
	_section("Personality and beliefs")
	var pcard: VBoxContainer = _card_vbox()
	var traits: Array = c.get("personality", []) if typeof(c.get("personality")) == TYPE_ARRAY else []
	if not traits.is_empty():
		var tchips: Array = []
		for t: Variant in traits:
			tchips.append(str(t).capitalize())
		_chip_flow(pcard, tchips)
	var temp: Dictionary = c.get("temperament", {}) if typeof(c.get("temperament")) == TYPE_DICTIONARY else {}
	if not temp.is_empty():
		var tkeys: Array = temp.keys()
		tkeys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(temp[a]) > float(temp[b]))
		var descr: Array = []
		for i: int in range(mini(4, tkeys.size())):
			descr.append("%s %d%%" % [str(CitizenLife.TEMPERAMENT_NAMES.get(str(tkeys[i]), str(tkeys[i]).capitalize())), int(round(float(temp[tkeys[i]]) * 100.0))])
		_chip_flow(pcard, descr)
		for i2: int in range(mini(3, tkeys.size())):
			var tv: float = clampf(float(temp[tkeys[i2]]), 0.0, 1.0)
			_bar_stat(pcard, str(CitizenLife.TEMPERAMENT_NAMES.get(str(tkeys[i2]), str(tkeys[i2]).capitalize())), tv, "%d%%" % int(round(tv * 100.0)), UITheme.info())
	var beliefs: Array = c.get("beliefs", []) if typeof(c.get("beliefs")) == TYPE_ARRAY else []
	for b: Variant in beliefs:
		pcard.add_child(UIKit.wrapped("• " + str(b), 11, UITheme.dim()))
	pcard.add_child(UIKit.wrapped("Loyal to %s. Fears %s." % [str(c.get("loyalty", "family")), str(c.get("fear", "hard times"))], 11, UITheme.dim()))
	# Skills, education and career.
	_section("Skills, education and career")
	var scard: VBoxContainer = _card_vbox()
	_kv(scard, "Career rank", str(c.get("career_rank", "Novice")), UITheme.accent())
	var skills: Dictionary = c.get("skills", {}) if typeof(c.get("skills")) == TYPE_DICTIONARY else {}
	for sk: String in CitizenLife.SKILL_NAMES.keys():
		var sv: float = clampf(float(skills.get(sk, 0.0)), 0.0, 1.0)
		_bar_stat(scard, str(CitizenLife.SKILL_NAMES[sk]), sv, "%d%%" % int(round(sv * 100.0)), UITheme.value_color(sv))
	var edu: Dictionary = c.get("education", {}) if typeof(c.get("education")) == TYPE_DICTIONARY else {}
	_kv(scard, "Education", "%s · literacy %d%% · %d years" % [str(edu.get("level", "None")), int(round(float(edu.get("literacy", 0.0)) * 100.0)), int(edu.get("years", 0))])
	if str(edu.get("apprenticeship", "")) != "":
		_kv(scard, "Apprenticeship", str(edu.get("apprenticeship", "")))
	if str(edu.get("mentor_name", "")) != "":
		_kv(scard, "Mentor", str(edu.get("mentor_name", "")))
	_kv(scard, "Experience", "%d years of work" % int(c.get("work_years", 0)))
	var chist: Array = c.get("career_history", []) if typeof(c.get("career_history")) == TYPE_ARRAY else []
	for ci: int in range(chist.size() - 1, maxi(-1, chist.size() - 5), -1):
		var ce: Dictionary = chist[ci] if typeof(chist[ci]) == TYPE_DICTIONARY else {}
		scard.add_child(UIKit.wrapped("• Year %d — %s as a %s (%s)" % [int(ce.get("year", 0)), str(ce.get("note", "Role change")).to_lower(), str(ce.get("occupation", "worker")).to_lower(), str(ce.get("rank", ""))], 11, UITheme.dim()))
	# Wealth, home and possessions.
	_section("Wealth, home and possessions")
	var wcard: VBoxContainer = _card_vbox()
	_kv(wcard, "Personal wealth", "%d gold" % int(round(float(c.get("wealth", 0.0)))), UITheme.accent())
	_kv(wcard, "Home", "%s · quality %d%%" % [str(c.get("home", "House")), int(round(float(c.get("home_quality", 0.4)) * 100.0))])
	_bar_stat(wcard, "Living standard", clampf(float(c.get("living_score", 0.4)), 0.0, 1.0), str(c.get("living_standard", "Modest")), UITheme.value_color(float(c.get("living_score", 0.4))))
	var poss: Array = c.get("possessions", []) if typeof(c.get("possessions")) == TYPE_ARRAY else []
	if not poss.is_empty():
		var pchips: Array = []
		for pv: Variant in poss:
			if typeof(pv) == TYPE_DICTIONARY:
				var pd: Dictionary = pv
				pchips.append("%s (%d gold)" % [str(pd.get("name", "Item")), int(round(float(pd.get("value", 0.0))))])
		_chip_flow(wcard, pchips)
	wcard.add_child(UIKit.wrapped("Total possessions value: %d gold." % int(round(float(c.get("possessions_value", 0.0)))), 11, UITheme.dim()))
	# Daily routine.
	_section("Daily routine")
	var rcard: VBoxContainer = _card_vbox()
	for line: String in CitizenLife.routine_lines(c, s):
		rcard.add_child(UIKit.wrapped(line, 11, UITheme.text()))
	rcard.add_child(UIKit.wrapped("Season and circumstances shift these hours; temperament, needs and opportunities decide what a citizen does with each year.", 11, UITheme.faint()))
	# Family, household and social bonds.
	_section("Family, household and bonds")
	var fcard: VBoxContainer = _card_vbox(10, 8)
	_kv(fcard, "Household", "%s · %s" % [str(c.get("household_id", "Household")), str(c.get("household_role", "Member"))])
	var spouse_tid: int = int(c.get("spouse_id", -1))
	_citizen_link(fcard, world, spouse_tid, "Spouse", _citizen_bond_pct(c, spouse_tid))
	for pv2: Variant in c.get("parents", []):
		_citizen_link(fcard, world, int(pv2), "Parent", _citizen_bond_pct(c, int(pv2)))
	for cv2: Variant in c.get("children", []):
		_citizen_link(fcard, world, int(cv2), "Child", _citizen_bond_pct(c, int(cv2)))
	for sv2: Variant in c.get("siblings", []):
		_citizen_link(fcard, world, int(sv2), "Sibling", _citizen_bond_pct(c, int(sv2)))
	var kin_ids: Array = [int(c.get("id", -1)), spouse_tid]
	for pv3: Variant in c.get("parents", []):
		kin_ids.append(int(pv3))
	for cv3: Variant in c.get("children", []):
		kin_ids.append(int(cv3))
	for sv3: Variant in c.get("siblings", []):
		kin_ids.append(int(sv3))
	if s != null and str(c.get("household_id", "")) != "":
		for hv: Variant in (s.citizens + s.household_members):
			if typeof(hv) != TYPE_DICTIONARY:
				continue
			var hd: Dictionary = hv
			var hid: int = int(hd.get("id", -1))
			if kin_ids.has(hid) or not bool(hd.get("alive", true)):
				continue
			if str(hd.get("household_id", "")) == str(c.get("household_id", "")):
				_citizen_link(fcard, world, hid, "Household member", _citizen_bond_pct(c, hid))
	var deps: Array = c.get("dependents", []) if typeof(c.get("dependents")) == TYPE_ARRAY else []
	for dv: Variant in deps:
		if typeof(dv) == TYPE_DICTIONARY:
			var dd: Dictionary = dv
			fcard.add_child(UIKit.wrapped("• %s: %s (born Year %d, %s)" % [str(dd.get("relation", "Child")), str(dd.get("name", "Child")), int(dd.get("born_year", 0)), str(dd.get("note", "at home"))], 11, UITheme.text()))
	var fam: Array = c.get("family", []) if typeof(c.get("family")) == TYPE_ARRAY else []
	if fam.is_empty() and deps.is_empty() and int(c.get("spouse_id", -1)) < 0 and (c.get("parents", []) as Array).is_empty() and (c.get("children", []) as Array).is_empty():
		fcard.add_child(UIKit.dim_label("No close kin recorded."))
	var bonds: Array = c.get("bonds", []) if typeof(c.get("bonds")) == TYPE_ARRAY else []
	if not bonds.is_empty():
		var other_bonds: Array = []
		for bv: Variant in bonds:
			if typeof(bv) != TYPE_DICTIONARY:
				continue
			var bd: Dictionary = bv
			if str(bd.get("kind", "Friend")) in ["Spouse", "Parent", "Child", "Sibling"]:
				continue
			other_bonds.append(bd)
		if not other_bonds.is_empty():
			fcard.add_child(UIKit.label("Friends, rivals and other bonds", 12, UITheme.accent()))
			for bd2: Dictionary in other_bonds:
				_citizen_link(fcard, world, int(bd2.get("id", -1)), str(bd2.get("kind", "Friend")), " · %d%%" % int(round(float(bd2.get("strength", 0.3)) * 100.0)))
	if not bonds.is_empty():
		_bar_stat(fcard, "Community standing", clampf(float(comm.get("standing", 0.3)), 0.0, 1.0), "%d%%" % int(round(float(comm.get("standing", 0.3)) * 100.0)), UITheme.value_color(float(comm.get("standing", 0.3))))
		fcard.add_child(UIKit.wrapped("%s · %s" % [str(comm.get("name", "Local community")), str(comm.get("role", "Resident"))], 11, UITheme.dim()))
	# Opinions.
	_section("Opinions on society and rule")
	var ocard: VBoxContainer = _card_vbox()
	var op: Dictionary = c.get("opinions", {}) if typeof(c.get("opinions")) == TYPE_DICTIONARY else {}
	for ok: String in CitizenLife.OPINION_NAMES.keys():
		var ov: float = clampf(float(op.get(ok, 0.5)), 0.0, 1.0)
		_bar_stat(ocard, str(CitizenLife.OPINION_NAMES[ok]), ov, "%d%%" % int(round(ov * 100.0)), UITheme.value_color(ov))
	# Life history.
	_section("Life history")
	var hcard: VBoxContainer = _card_vbox()
	var hist: Array = c.get("history", []) if typeof(c.get("history")) == TYPE_ARRAY else []
	if hist.is_empty():
		hcard.add_child(UIKit.dim_label("No life events recorded yet."))
	for i3: int in range(hist.size() - 1, maxi(-1, hist.size() - 22), -1):
		hcard.add_child(UIKit.wrapped("• " + str(hist[i3]), 11, UITheme.dim()))
	if s != null:
		_section("Place and community")
		var pcard2: VBoxContainer = _card_vbox(10, 8)
		var sid: int = s.id
		_list_button(pcard2, s.name, "%s people · %s" % [UIKit.fmt_int(s.population), s.tier], func() -> void: app.set_selection({"type": "settlement", "id": sid}), "Settlement")
		var nb_st: Dictionary = s.neighborhoods.get(str(c.get("neighborhood", "")), {}) if typeof(s.neighborhoods) == TYPE_DICTIONARY else {}
		if not nb_st.is_empty():
			var nbq: float = clampf(float(nb_st.get("quality", 0.4)), 0.0, 1.0)
			_bar_stat(pcard2, "%s (level %d, %d residents)" % [str(c.get("neighborhood", "Old Town")), int(nb_st.get("level", 1)), int(nb_st.get("residents", 0))], nbq, "%d%%" % int(round(nbq * 100.0)), UITheme.value_color(nbq))
		if civ != null:
			var cid2: int = civ.id
			_list_button(pcard2, civ.name, "%s · %s" % [GameData.government_name(civ.government), SocietySim.society_name(civ.society_type)], func() -> void: app.set_selection({"type": "civ", "id": cid2}), "Realm")


# ------------------------------ BUILDING PANEL -----------------------------

func _build_building(world: WorldState, sel: Dictionary) -> void:
	var sid: int = int(sel.get("sid", -1))
	var bid: String = str(sel.get("id", ""))
	var s: SettlementState = world.settlement(sid)
	if s == null or not s.buildings.has(bid):
		_set_header("Building", "Building not found", "")
		return
	var civ: CivilizationState = world.civ(s.civ_id)
	var bdef_v: Variant = GameData.buildings.get(bid)
	var def: Dictionary = bdef_v if typeof(bdef_v) == TYPE_DICTIONARY else {}
	var lvl: int = int(s.buildings.get(bid, 0))
	var max_lvl: int = int(def.get("max_level", 3))
	_set_header("Building · " + str(def.get("category", "Settlement")), GameData.building_name(bid), "%s · level %d of %d" % [s.name, lvl, max_lvl])
	var card: VBoxContainer = _card_vbox()
	_kv(card, "Level", "%d of %d" % [lvl, max_lvl])
	_kv(card, "Category", str(def.get("category", "—")))
	_kv(card, "Jobs", str(int(def.get("jobs", 0))))
	_kv(card, "Upkeep", "%.1f gold per month" % float(def.get("upkeep", 0.0)))
	if str(def.get("description", "")) != "":
		card.add_child(UIKit.wrapped(str(def.get("description", "")), 12, UITheme.dim()))
	var eff_v: Variant = def.get("effects")
	if typeof(eff_v) == TYPE_DICTIONARY:
		var eff_txt: String = TechnologySim.effects_summary(eff_v)
		if eff_txt != "":
			_kv(card, "Effects", eff_txt, UITheme.good())
	var rec_v: Variant = def.get("recipe")
	if typeof(rec_v) == TYPE_DICTIONARY:
		var recipe: Dictionary = rec_v
		if not recipe.is_empty():
			_kv(card, "Produces", "%s %.1f" % [GameData.resource_name(str(recipe.get("output", ""))), float(recipe.get("amount", 0.0))])
	var cost_v: Variant = def.get("cost")
	if typeof(cost_v) == TYPE_DICTIONARY:
		_kv(card, "Next level cost", _cost_text(cost_v))
	if str(def.get("requires_tech", "")) != "":
		_kv(card, "Requires", GameData.tech_name(str(def.get("requires_tech", ""))))
	_section("Actions")
	var acard: VBoxContainer = _card_vbox(10, 8)
	var sid_copy: int = s.id
	_list_button(acard, "Back to " + s.name, "Settlement panel with every building and store", func() -> void: app.set_selection({"type": "settlement", "id": sid_copy}), "Settlement")
	var can_manage: bool = app.is_manage() and civ != null and app.player_civ() != null and app.player_civ().id == civ.id
	if can_manage:
		var chk: Dictionary = ConstructionSim.can_build(world, civ, s, bid)
		var bid_copy: String = bid
		_list_button(acard, "Upgrade " + GameData.building_name(bid), "Raise this building to level %d" % mini(lvl + 1, max_lvl), func() -> void: _do_build(sid_copy, bid_copy), "Upgrade", "primary" if bool(chk.get("ok", false)) else "secondary", not bool(chk.get("ok", false)), str(chk.get("reason", "")))
	if civ != null:
		var cid2: int = civ.id
		_list_button(acard, civ.name, "Realm that owns this settlement", func() -> void: app.set_selection({"type": "civ", "id": cid2}), "Realm")


# ------------------------------ RELIGION PANEL -----------------------------

func _join_strings(src: Variant) -> String:
	var out: Array[String] = []
	if typeof(src) == TYPE_ARRAY:
		for v: Variant in src:
			out.append(str(v))
	return ", ".join(out)


func _build_religion(world: WorldState, rid: int) -> void:
	var rel: Dictionary = ReligionSim.religion_by_id(world, rid)
	if rel.is_empty():
		_set_header("Faith", "Religion not found", "")
		return
	var rname: String = str(rel.get("name", "Faith"))
	_set_header("Faith", rname, "%s · %s" % [ReligionSim.historical_origin(world, rel), str(rel.get("deity", "spiritual tradition"))])
	var card: VBoxContainer = _card_vbox()
	_kv(card, "Deity or ideal", str(rel.get("deity", "—")))
	_kv(card, "Founder / prophet", str(rel.get("prophet", rel.get("founder_name", "Unknown"))))
	var fc: CivilizationState = world.civ(int(rel.get("founder_civ_id", -1)))
	if fc != null:
		_kv(card, "Found among", "%s (Year %d)" % [fc.name, int(rel.get("founded_year", 1))])
	_kv(card, "Clergy", str(rel.get("clergy_title", "Clergy")))
	_kv(card, "Sacred symbol", "%s %s — %s" % [str(rel.get("symbol_glyph", "◎")), str(rel.get("symbol", "Sacred sign")), str(rel.get("symbol_meaning", ""))])
	_kv(card, "Current leader", "%s (%s, since Year %d)" % [str(rel.get("leader_name", rel.get("prophet", "Unknown"))), str(rel.get("leader_title", rel.get("clergy_title", "Leader"))), int(rel.get("leader_since", 1))])
	_kv(card, "Institutions", _join_strings(rel.get("institutions", [])))
	_kv(card, "Places of worship", "%d temple levels across %d settlements" % [int(rel.get("places_of_worship", 0)), int(rel.get("temple_settlements", 0))])
	_kv(card, "Sacred text", "%s (%s)" % [str(rel.get("text", "Oral tradition")), str(rel.get("text_mode", "oral tradition"))])
	var oral_txt: String = _join_strings(rel.get("oral_traditions", []))
	if oral_txt != "":
		_kv(card, "Oral traditions", oral_txt)
	_bar_stat(card, "Tolerance", clampf(float(rel.get("tolerance", 0.5)), 0.0, 1.0), "%d%%" % int(round(float(rel.get("tolerance", 0.5)) * 100.0)), UITheme.value_color(float(rel.get("tolerance", 0.5))))
	_bar_stat(card, "Zeal", clampf(float(rel.get("zeal", 0.5)), 0.0, 1.0), "%d%%" % int(round(float(rel.get("zeal", 0.5)) * 100.0)), UITheme.warn())
	_bar_stat(card, "Religious influence", clampf(float(rel.get("influence", 0.0)) / 100.0, 0.0, 1.0), "%d" % int(round(float(rel.get("influence", 0.0)))), UITheme.accent())
	_section("Doctrine and sacred traditions")
	var dcard: VBoxContainer = _card_vbox()
	var doctrines: Array = rel.get("doctrines", []) if typeof(rel.get("doctrines")) == TYPE_ARRAY else []
	for d: Variant in doctrines:
		dcard.add_child(UIKit.wrapped("• " + str(d), 12, UITheme.text()))
	var rit_txt: String = _join_strings(rel.get("rituals", []))
	if rit_txt != "":
		_kv(dcard, "Rituals", rit_txt)
	var cer_txt: String = _join_strings(rel.get("ceremonies", []))
	if cer_txt != "":
		_kv(dcard, "Ceremonies", cer_txt)
	var rel_trad_txt: String = _join_strings(rel.get("traditions", []))
	if rel_trad_txt != "":
		_kv(dcard, "Religious traditions", rel_trad_txt)
	var moral_txt: String = _join_strings(rel.get("moral_values", []))
	if moral_txt != "":
		_kv(dcard, "Moral values", moral_txt)
	var dress_txt: String = str(rel.get("dress_code", ""))
	if dress_txt != "":
		_kv(dcard, "Dress and daily mark", dress_txt)
	var fest_txt: String = _join_strings(rel.get("festivals", []))
	if fest_txt != "":
		_kv(dcard, "Festivals", fest_txt)
	var sites: Array = rel.get("holy_sites", []) if typeof(rel.get("holy_sites")) == TYPE_ARRAY else []
	if not sites.is_empty():
		var snames: Array[String] = []
		for sv: Variant in sites:
			var hs: SettlementState = world.settlement(int(sv))
			if hs != null:
				snames.append(hs.name)
		_kv(dcard, "Holy sites", ", ".join(snames))
	var hist_sec: VBoxContainer = _section_follow(dcard, "Denominations")
	var denoms: Array = rel.get("denominations", []) if typeof(rel.get("denominations")) == TYPE_ARRAY else []
	if denoms.is_empty():
		hist_sec.add_child(UIKit.dim_label("No denominations recorded."))
	for dv: Variant in denoms:
		if typeof(dv) == TYPE_DICTIONARY:
			var dd: Dictionary = dv
			hist_sec.add_child(UIKit.label("%s — founded Year %d" % [str(dd.get("name", "Denomination")), int(dd.get("founded_year", 1))], 12, UITheme.text()))
			hist_sec.add_child(UIKit.wrapped(str(dd.get("summary", dd.get("doctrine", ""))), 11, UITheme.dim()))
			if str(dd.get("festival", "")) != "":
				hist_sec.add_child(UIKit.wrapped("Festival: %s · Tradition: %s" % [str(dd.get("festival", "")), str(dd.get("tradition", ""))], 11, UITheme.faint()))
	var lead_sec: VBoxContainer = _section_follow(dcard, "Religious leaders")
	var leaders: Array = rel.get("leaders", []) if typeof(rel.get("leaders")) == TYPE_ARRAY else []
	if leaders.is_empty():
		lead_sec.add_child(UIKit.dim_label("No leaders recorded."))
	for lv: Variant in leaders:
		if typeof(lv) == TYPE_DICTIONARY:
			var ld: Dictionary = lv
			lead_sec.add_child(UIKit.wrapped("%s — Year %d to %s" % [str(ld.get("name", "Leader")), int(ld.get("since", 1)), ("Year %d" % int(ld.get("until", 1))) if int(ld.get("until", -1)) >= 0 else "present"], 11, UITheme.dim()))
	_section("Religious communities")
	var comm_card: VBoxContainer = _card_vbox()
	var comms: Array = rel.get("communities", []) if typeof(rel.get("communities")) == TYPE_ARRAY else []
	if comms.is_empty():
		comm_card.add_child(UIKit.dim_label("No organized communities recorded yet."))
	for cv: Variant in comms:
		if typeof(cv) == TYPE_DICTIONARY:
			var cm: Dictionary = cv
			var cm_id: int = int(cm.get("civ_id", -1))
			_list_button(comm_card, "%s — %d%% of realm" % [str(cm.get("name", "Realm")), int(round(float(cm.get("share", 0.0)) * 100.0))], "%d believers · %d temple levels" % [int(round(float(cm.get("population", 0.0)) * float(cm.get("share", 0.0)))), int(cm.get("temples", 0))], func() -> void: app.set_selection({"type": "civ", "id": cm_id}), "Realm")
	_section("Realms that follow this faith")
	var fcard: VBoxContainer = _card_vbox()
	var followers: int = 0
	for c: CivilizationState in world.alive_civs():
		var share: float = float(c.religion_mix.get(str(rid), 0.0))
		if share > 0.001:
			var cid: int = c.id
			_list_button(fcard, "%s — majority %s" % [str(c.name), ReligionSim.religion_name(world, c.religion_id)], "%d%% of the realm follows %s%s" % [int(round(share * 100.0)), rname, " · state religion" if c.state_religion_id == rid else ""], func() -> void: app.set_selection({"type": "civ", "id": cid}), "Realm")
			followers += 1
	if followers == 0:
		fcard.add_child(UIKit.dim_label("No living realm follows this faith now. It survives only in memory."))
	_section("History")
	var hcard: VBoxContainer = _card_vbox()
	var hist: Array = rel.get("history", []) if typeof(rel.get("history")) == TYPE_ARRAY else []
	if hist.is_empty():
		hcard.add_child(UIKit.dim_label("No history recorded."))
	for i: int in range(hist.size() - 1, maxi(-1, hist.size() - 12), -1):
		hcard.add_child(UIKit.wrapped("• " + str(hist[i]), 11, UITheme.dim()))


func _section_follow(parent: Control, title_text: String) -> VBoxContainer:
	parent.add_child(UIKit.section(title_text))
	return parent


# ------------------------------ WAR PANEL ----------------------------------

func _build_war(world: WorldState, wid: int) -> void:
	var war: WarState = null
	for w: WarState in world.wars:
		if w.id == wid:
			war = w
			break
	if war == null:
		_set_header("War", "War not found", "")
		return
	var att: CivilizationState = world.civ(war.attacker)
	var def: CivilizationState = world.civ(war.defender)
	_set_header(("Civil war · " if war.is_civil_war else "War · ") + ("Active" if war.active else "Ended"), war.display_name(world), "Began Year %d · %d battles · %s" % [war.start_year, war.battles, ("ongoing" if war.active else ("resolved" if war.is_civil_war else "peace agreed"))])
	if war.is_civil_war:
		var rv_w: RevoltState = world.revolt(war.revolt_id)
		if rv_w != null:
			var rvwid: int = rv_w.id
			var rcard_w: VBoxContainer = _card_vbox(12, 8)
			_list_button(rcard_w, "Revolt: " + rv_w.cause_text(), "%s · began Year %d" % [rv_w.outcome_label(), rv_w.start_year], func() -> void: app.set_selection({"type": "revolt", "id": rvwid}), "Inspect revolt")
	# War score.
	var wcard: VBoxContainer = _card_vbox(12, 10)
	var names_h: HBoxContainer = UIKit.hbox(6)
	var an: Label = UIKit.label(war.attacker_name(world), 12, UITheme.civ_color(att).lightened(0.2) if att != null else UITheme.text())
	an.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dn: Label = UIKit.label(war.defender_name(world), 12, UITheme.civ_color(def).lightened(0.2) if def != null else UITheme.text())
	dn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	names_h.add_child(an)
	names_h.add_child(dn)
	wcard.add_child(names_h)
	var score_ratio: float = clampf((war.warscore + 100.0) / 200.0, 0.0, 1.0)
	var score_color: Color = UITheme.good() if war.warscore >= 0.0 else UITheme.info()
	wcard.add_child(UIKit.bar(score_ratio, score_color, 10))
	var sc_l: Label = UIKit.label("War score %s in favour of %s" % [UIKit.signed_int(war.warscore), war.attacker_name(world) if war.warscore >= 0.0 else war.defender_name(world)], 11, UITheme.dim())
	sc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wcard.add_child(sc_l)
	_bar_stat(wcard, war.attacker_name(world) + " exhaustion", clampf(war.exhaustion_att, 0.0, 1.0), "%d%%" % int(round(war.exhaustion_att * 100.0)), UITheme.warn())
	_bar_stat(wcard, war.defender_name(world) + " exhaustion", clampf(war.exhaustion_def, 0.0, 1.0), "%d%%" % int(round(war.exhaustion_def * 100.0)), UITheme.warn())
	_kv(wcard, "Casualties", "%s attackers · %s defenders" % [UIKit.fmt_int(war.casualties_att), UIKit.fmt_int(war.casualties_def)], UITheme.bad())
	_kv(wcard, "Districts seized", "%d by attackers · %d by defenders" % [war.att_seized, war.def_seized])
	# Belligerents.
	_section("Belligerents")
	var bcard: VBoxContainer = _card_vbox(10, 8)
	if att != null:
		var aid: int = att.id
		_list_button(bcard, "Attacker: " + att.name, "%s · army %s" % [GameData.government_name(att.government), UIKit.fmt_int(att.military)], func() -> void: app.set_selection({"type": "civ", "id": aid}), "View")
	if def != null:
		var did: int = def.id
		_list_button(bcard, "Defender: " + def.name, "%s · army %s" % [GameData.government_name(def.government), UIKit.fmt_int(def.military)], func() -> void: app.set_selection({"type": "civ", "id": did}), "View")
	# Actions.
	if war.active and app.is_manage():
		var me: CivilizationState = app.player_civ()
		if me != null and (me.id == war.attacker or me.id == war.defender):
			var other_id: int = war.defender if me.id == war.attacker else war.attacker
			var ac: VBoxContainer = _card_vbox(12, 10)
			ac.add_child(UIKit.wrapped("Your envoys can ask for peace. The other side accepts if it is losing badly, exhausted, or weary after years of war — or if the war is truly deadlocked.", 11, UITheme.dim()))
			_action_button(ac, "Sue for Peace", func() -> void: _do_sue_peace(wid, other_id), "primary")
	# On-map armies and battles of this war.
	_section("Armies in this war")
	var w_army_card: VBoxContainer = _card_vbox(10, 8)
	var w_army_count: int = 0
	for wa: ArmyState in world.armies:
		if not wa.active or (wa.civ_id != war.attacker and wa.civ_id != war.defender):
			continue
		var waid: int = wa.id
		var wac: CivilizationState = world.civ(wa.civ_id)
		_list_button(w_army_card, wa.display_name(), "%s · %s · %d soldiers · %s" % [wac.name if wac != null else "?", wa.status_label(), int(round(wa.strength)), "besieging " + (world.settlement(wa.besieging_settlement_id).name if world.settlement(wa.besieging_settlement_id) != null else "a town") if wa.besieging_settlement_id >= 0 else "in " + (world.region(wa.region_id).biome_display() if world.region(wa.region_id) != null else "the field")], func() -> void: app.set_selection({"type": "army", "id": waid}), "Inspect")
		w_army_count += 1
	if w_army_count == 0:
		w_army_card.add_child(UIKit.dim_label("No armies of either side remain in the field."))
	_section("Battles of this war")
	var w_battle_card: VBoxContainer = _card_vbox(10, 8)
	var w_battle_count: int = 0
	for wb: BattleState in world.battles:
		if wb.war_id != war.id:
			continue
		var wbid: int = wb.id
		var wb_win: CivilizationState = world.civ(wb.winner_civ) if wb.winner_civ >= 0 else null
		_list_button(w_battle_card, wb.title(world), "%s · %s · losses %d vs %d" % ["Active clash" if wb.is_active() else ("%s won" % wb_win.name if wb_win != null else "Ended"), wb.terrain, wb.losses_att, wb.losses_def], func() -> void: app.set_selection({"type": "battle", "id": wbid}), "Inspect")
		w_battle_count += 1
		if w_battle_count >= 8:
			break
	if w_battle_count == 0:
		w_battle_card.add_child(UIKit.dim_label("No battles have been fought on the map yet."))
	# Causes and turning points.
	_section("Causes of the war")
	var ccard: VBoxContainer = _card_vbox(10, 8)
	for c: String in war.cause:
		ccard.add_child(UIKit.wrapped("• " + c, 11, UITheme.dim()))
	for cid_e: int in war.cause_ids:
		var ev: Dictionary = Chronicle.event_by_id(world, cid_e)
		if not ev.is_empty():
			_event_button(ccard, ev)
	if war.start_event_id > 0:
		_action_button(ccard, "Declaration of war", func() -> void: app.open_chronicle(war.start_event_id), "ghost")
	if war.end_event_id > 0:
		_action_button(ccard, "Peace treaty", func() -> void: app.open_chronicle(war.end_event_id), "ghost")
	_section("Turning points")
	var tcard: VBoxContainer = _card_vbox(10, 8)
	if war.turning_points.is_empty():
		tcard.add_child(UIKit.dim_label("No battles have been fought yet."))
	else:
		for i: int in range(war.turning_points.size() - 1, maxi(-1, war.turning_points.size() - 8), -1):
			tcard.add_child(UIKit.wrapped(war.turning_points[i], 11, UITheme.dim()))


# ------------------------------ ROUTE PANEL --------------------------------

func _build_route(world: WorldState, rid: int) -> void:
	var rt: TradeRouteState = null
	for r: TradeRouteState in world.trade_routes:
		if r.id == rid:
			rt = r
			break
	if rt == null:
		_set_header("Trade route", "Route closed", "")
		return
	var a: SettlementState = world.settlement(rt.a_settlement)
	var b: SettlementState = world.settlement(rt.b_settlement)
	var labels: String = "%s – %s" % [a.name if a != null else "Lost settlement", b.name if b != null else "Lost settlement"]
	_set_header("Trade route · " + ("Active" if rt.active else "Dormant"), labels, "First recorded Year %d · last active Year %d" % [rt.created_year, rt.last_year])
	var card: VBoxContainer = _card_vbox()
	if a != null:
		var aid: int = a.id
		_list_button(card, "Starts at " + a.name, "%s · %s people" % [world.civ(a.civ_id).name if world.civ(a.civ_id) != null else "?", UIKit.fmt_int(a.population)], func() -> void: app.set_selection({"type": "settlement", "id": aid}), "View")
	if b != null:
		var bid: int = b.id
		_list_button(card, "Ends at " + b.name, "%s · %s people" % [world.civ(b.civ_id).name if world.civ(b.civ_id) != null else "?", UIKit.fmt_int(b.population)], func() -> void: app.set_selection({"type": "settlement", "id": bid}), "View")
	_kv(card, "Value", "%s gold per month" % UIKit.fmt_int(rt.value), UITheme.accent())
	_kv(card, "Volume", "%s units per month" % UIKit.fmt_int(rt.volume))
	_kv(card, "Type", "Between realms" if rt.a_civ != rt.b_civ else "Within one realm")
	_kv(card, "Distance", "%.1f districts" % rt.distance)
	_kv(card, "Freight capacity", "%.1f units per month" % rt.capacity)
	_kv(card, "Freight cost", "%.3f gold per unit" % rt.freight_cost)
	_kv(card, "Tariff", "%d%% · %s gold paid this month" % [int(round(rt.tariff_rate * 100.0)), UIKit.fmt_int(rt.tariff_paid)])
	_kv(card, "Disruption risk", "%d%%%s" % [int(round(rt.risk * 100.0)), (" · disrupted for %d month(s)" % rt.disrupted_months) if rt.disrupted_months > 0 else ""], UITheme.bad() if rt.risk > 0.3 else UITheme.text())
	if rt.a_civ != rt.b_civ:
		var ca: CivilizationState = world.civ(rt.a_civ)
		var cb: CivilizationState = world.civ(rt.b_civ)
		var dcard: VBoxContainer = _card_vbox(10, 8)
		if ca != null and ca.alive:
			var caid: int = ca.id
			_list_button(dcard, ca.name, "Trading realm · %s" % GameData.government_name(ca.government), func() -> void: app.set_selection({"type": "civ", "id": caid}), "View")
		if cb != null and cb.alive:
			var cbid: int = cb.id
			_list_button(dcard, cb.name, "Trading realm · %s" % GameData.government_name(cb.government), func() -> void: app.set_selection({"type": "civ", "id": cbid}), "View")
	_section("Goods carried this month")
	var gcard: VBoxContainer = _card_vbox(10, 8)
	var sorted_goods: Array = []
	for k: String in rt.goods:
		sorted_goods.append([k, float(rt.goods[k])])
	sorted_goods.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
	if sorted_goods.is_empty():
		gcard.add_child(UIKit.dim_label("No goods moved recently."))
	var max_g: float = 1.0
	for sg: Array in sorted_goods:
		max_g = maxf(max_g, float(sg[1]))
	for sg2: Array in sorted_goods:
		_bar_stat(gcard, GameData.resource_name(str(sg2[0])), clampf(float(sg2[1]) / max_g, 0.0, 1.0), "%.1f units" % float(sg2[1]), GameData.resource_color(str(sg2[0])))
	# Shipments physically in transit on this corridor.
	var on_route: Array[Dictionary] = []
	for sh: Dictionary in world.shipments:
		var sfrom: int = int(sh.get("from", -1))
		var sto: int = int(sh.get("to", -1))
		if (sfrom == rt.a_settlement and sto == rt.b_settlement) or (sfrom == rt.b_settlement and sto == rt.a_settlement):
			on_route.append(sh)
	_section("Shipments in transit")
	var tcard: VBoxContainer = _card_vbox(10, 8)
	if on_route.is_empty():
		tcard.add_child(UIKit.dim_label("No shipments are moving on this route right now."))
	else:
		for sh2: Dictionary in on_route:
			var from_s: SettlementState = world.settlement(int(sh2.get("from", -1)))
			var to_s: SettlementState = world.settlement(int(sh2.get("to", -1)))
			tcard.add_child(UIKit.wrapped("%.1f %s from %s to %s · %d month(s) left · freight %.1f gold · tariff %.1f gold" % [float(sh2.get("qty", 0.0)), GameData.resource_name(str(sh2.get("good", ""))).to_lower(), from_s.name if from_s != null else "?", to_s.name if to_s != null else "?", int(sh2.get("months_left", 0)), float(sh2.get("freight", 0.0)), float(sh2.get("tariff", 0.0))], 11, UITheme.dim()))


# ------------------------------ ACTIONS ------------------------------------

func _my_civ_and_settlement(sid: int) -> Array:
	var world: WorldState = app.world
	var s: SettlementState = world.settlement(sid)
	if s == null:
		return [null, null]
	var civ: CivilizationState = world.civ(s.civ_id)
	if civ == null or app.player_civ() == null or civ.id != app.player_civ().id:
		return [null, null]
	return [civ, s]


func _after_action(ok: bool, message: String) -> void:
	app.toast(message, "good" if ok else "warn")
	if ok:
		app._validate_selection()
		app._refresh_ui()
	else:
		refresh()


func _do_build(sid: int, bid: String) -> void:
	var pair: Array = _my_civ_and_settlement(sid)
	if pair[0] == null:
		return
	var res: Dictionary = ConstructionSim.build_or_upgrade(app.world, pair[0], pair[1], bid, true, false)
	_after_action(bool(res.get("ok", false)), str(res.get("message", "It cannot be built now.")))


func _do_infra(sid: int) -> void:
	var pair: Array = _my_civ_and_settlement(sid)
	if pair[0] == null:
		return
	var res: Dictionary = ConstructionSim.upgrade_infrastructure(app.world, pair[0], pair[1], true, false)
	_after_action(bool(res.get("ok", false)), str(res.get("message", "Public works could not be started.")))


func _do_found(origin_sid: int, rid: int) -> void:
	var world: WorldState = app.world
	var origin: SettlementState = world.settlement(origin_sid)
	if origin == null:
		return
	var civ: CivilizationState = world.civ(origin.civ_id)
	if civ == null or app.player_civ() == null or civ.id != app.player_civ().id:
		return
	var res: Dictionary = ConstructionSim.found_settlement(world, civ, origin_sid, rid, true)
	_after_action(bool(res.get("ok", false)), str(res.get("message", "The expedition could not be sent.")))


func _do_toggle_law(lid: String) -> void:
	var me: CivilizationState = app.player_civ()
	if me == null:
		return
	var res: Dictionary = PoliticsSim.toggle_law(app.world, me, lid, true)
	_after_action(bool(res.get("ok", false)), str(res.get("reason", "The law could not be changed.")))


func _do_tax(delta: float) -> void:
	var me: CivilizationState = app.player_civ()
	if me == null:
		return
	PoliticsSim.set_tax_rate(app.world, me, me.tax_rate + delta)
	app._refresh_ui()
	refresh()


func _do_focus(tid: String) -> void:
	var me: CivilizationState = app.player_civ()
	if me == null:
		return
	me.research_focus = tid
	app.toast("Scholars of %s now study %s." % [me.name, GameData.tech_name(tid)], "good")
	app._refresh_ui()
	refresh()


func _do_reform(gid: String) -> void:
	var me: CivilizationState = app.player_civ()
	if me == null:
		return
	var gname: String = GameData.government_name(gid)
	var res: Dictionary = PoliticsSim.reform_government(app.world, me, gid, "The ruler and council proclaimed a new %s." % gname, true)
	_after_action(bool(res.get("ok", false)), str(res.get("message", res.get("reason", "The reform failed."))))


func _do_start_work(wid: String) -> void:
	var me: CivilizationState = app.player_civ()
	if me == null:
		return
	var res: Dictionary = ProgressSim.start_work(app.world, me, wid, true)
	_after_action(bool(res.get("ok", false)), str(res.get("message", "The Great Work could not be started.")))


func _do_diplomacy(kind: String, other_id: int) -> void:
	var world: WorldState = app.world
	var me: CivilizationState = app.player_civ()
	if me == null:
		return
	var other: CivilizationState = world.civ(other_id)
	if other == null or not other.alive:
		app.toast("That realm no longer exists.", "warn")
		return
	var res: Dictionary = {"ok": false, "reason": "Nothing happened."}
	match kind:
		"gift":
			res = DiplomacySim.send_gift(world, me, other, true)
			if bool(res.get("ok", false)):
				res["reason"] = str(res.get("reason", "Gifts delivered."))
		"trade", "non_aggression", "alliance":
			var pr: Dictionary = DiplomacySim.propose_treaty(world, me, other, kind, true)
			res = {"ok": bool(pr.get("ok", false)) and bool(pr.get("accepted", false)), "reason": str(pr.get("reason", ""))}
			if bool(pr.get("ok", false)) and bool(pr.get("accepted", false)):
				res["reason"] = "%s accepted. %s" % [other.name, str(DiplomacySim.TREATY_NAMES.get(kind, kind)) + " is now in force."]
		"tributary", "vassal":
			var sr: Dictionary = StatecraftSim.propose_subjection(world, me, other, kind, true)
			res = {"ok": bool(sr.get("ok", false)) and bool(sr.get("accepted", false)), "reason": str(sr.get("reason", "The offer was refused."))}
		"release_subject":
			res = StatecraftSim.release_subject(world, me, other, "release", true)
		"embargo_on":
			res = DiplomacySim.set_embargo(world, me, other_id, true, true)
		"embargo_off":
			res = DiplomacySim.set_embargo(world, me, other_id, false, true)
		"peace":
			res = ConflictSim.sue_for_peace(world, me.id, other_id, true)
		"union":
			res = DiplomacySim.propose_union(world, me, other, true)
		"war":
			var chk: Dictionary = ConflictSim.can_declare_war(world, me, other)
			if not bool(chk["ok"]):
				res = {"ok": false, "reason": str(chk.get("reason", "War cannot be declared now."))}
			else:
				var causes: Array[String] = ["The ruler of %s declared war on %s." % [me.name, other.name]]
				if me.ruler != null:
					causes.append("%s judged the moment favourable for war." % me.ruler.name)
				var war: WarState = ConflictSim.declare_war(world, me.id, other_id, causes, [], 0)
				res = {"ok": war != null, "reason": ("War declared on %s." % other.name) if war != null else "War could not be declared."}
	_after_action(bool(res.get("ok", false)), str(res.get("reason", "Nothing happened.")))


func _do_sue_peace(wid: int, other_id: int) -> void:
	var me: CivilizationState = app.player_civ()
	if me == null:
		return
	var res: Dictionary = ConflictSim.sue_for_peace(app.world, me.id, other_id, true)
	_after_action(bool(res.get("ok", false)), str(res.get("reason", "Peace could not be agreed.")))

# ------------------------------ ARMY PANEL ---------------------------------
func _find_revolt_by_rebel(world: WorldState, rebel_cid: int) -> RevoltState:
	for rv: RevoltState in world.revolts:
		if rv.rebel_civ == rebel_cid:
			return rv
	return null


func _build_army(world: WorldState, aid: int) -> void:
	var army: ArmyState = world.army(aid)
	if army == null:
		_set_header("Army", "Army not found", "")
		return
	var civ: CivilizationState = world.civ(army.civ_id)
	var cmd: NotablePerson = ArmySim.commander_of(world, army)
	_set_header("Army · " + army.status_label(), army.display_name(), "%s · raised Year %d" % [civ.name if civ != null else "Unknown realm", army.raised_year])
	var sel_a: Dictionary = {"type": "army", "id": aid}
	var fcard: VBoxContainer = _card_vbox(12, 10)
	_action_button(fcard, "Stop following" if app.is_following(sel_a) else "Follow army with camera", func() -> void: app.toggle_follow(sel_a), "primary" if not app.is_following(sel_a) else "secondary")
	_kv(fcard, "Status", army.status_label())
	_kv(fcard, "Strength", "%d soldiers" % int(round(army.strength)), UITheme.accent())
	_bar_stat(fcard, "Morale", clampf(army.morale, 0.0, 1.0), "%d%%" % int(round(army.morale * 100.0)), UITheme.info())
	_bar_stat(fcard, "Supply", clampf(army.supply, 0.0, 1.0), "%d%%" % int(round(army.supply * 100.0)), UITheme.good())
	_kv(fcard, "Upkeep", "%.1f gold/month" % army.upkeep_monthly(), UITheme.warn())
	_kv(fcard, "Losses / attrition", "%d battle · %d attrition" % [army.losses_total, army.attrition_total])
	_kv(fcard, "Battles fought", str(army.battles_fought))
	if not army.active:
		_section("This army is no longer in the field")
		return
	if civ != null:
		var cid: int = civ.id
		_section("Realm and commander")
		var ccard: VBoxContainer = _card_vbox(10, 8)
		_list_button(ccard, civ.name + (" (rebel faction)" if CivilWarSim.is_active_rebel(world, civ) else ""), "%s · %d districts · %d people" % [GameData.government_name(civ.government), world.region_count(civ.id), int(round(ConflictSim.total_pop(world, civ)))], func() -> void: app.set_selection({"type": "civ", "id": cid}), "Realm")
		if not civ.council.is_empty():
			var army_doc: Dictionary = StatecraftSim.doctrine_of(civ)
			_kv_wrap(ccard, "Doctrine", "%s · %s" % [str(army_doc.get("name", "Army doctrine")), civ.recruitment_policy], UITheme.info())
			_kv_wrap(ccard, "Readiness", "training %d%% · equipment %d%% · command %d%% · defense %d%%" % [int(round(civ.military_training * 100.0)), int(round(civ.military_equipment * 100.0)), int(round(civ.military_command * 100.0)), int(round(civ.military_defense * 100.0))])
			if civ.war_recovery > 0.0 or civ.reconstruction_months > 0:
				_kv_wrap(ccard, "War recovery", "%d%% · %d month(s) of reconstruction left" % [int(round(civ.war_recovery * 100.0)), civ.reconstruction_months], UITheme.warn())
		if cmd != null:
			var cmid: int = cmd.id
			var cmcid: int = civ.id
			_list_button(ccard, "%s — Commander" % cmd.name, "Age %d · martial %d%% · ambition %s · %s" % [cmd.age, int(round(cmd.skill("martial") * 100.0)), cmd.aspiration if cmd.aspiration != "" else "unknown", cmd.trait_names()], func() -> void: app.set_selection({"type": "notable", "civ_id": cmcid, "id": cmid}), "View")
		if civ.is_rebel:
			var rv_reb: RevoltState = _find_revolt_by_rebel(world, civ.id)
			if rv_reb != null:
				var rv_reb_id: int = rv_reb.id
				_list_button(ccard, "Civil war: " + rv_reb.cause_text(), "%s · begun Year %d" % [rv_reb.outcome_label(), rv_reb.start_year], func() -> void: app.set_selection({"type": "revolt", "id": rv_reb_id}), "Revolt")
	_section("Position and orders")
	var pcard: VBoxContainer = _card_vbox(12, 10)
	var reg: RegionState = world.region(army.region_id)
	_kv(pcard, "Location", "%s (%s)" % [reg.biome_display() if reg != null else "Unknown", world.civ(reg.owner).name if reg != null and reg.owner >= 0 and world.civ(reg.owner) != null else "unclaimed"])
	_kv(pcard, "Home district", world.region(army.home_region_id).biome_display() if world.region(army.home_region_id) != null else "unknown")
	var dist_home: int = world.land_distance(army.region_id, army.home_region_id, 60) if army.home_region_id >= 0 else -1
	_kv(pcard, "Distance from home", "%d district(s)" % maxi(0, dist_home))
	if army.target_region_id >= 0:
		var trg: RegionState = world.region(army.target_region_id)
		_kv(pcard, "Objective", GameDev_place(world, trg, army.target_settlement_id))
	if army.besieging_settlement_id >= 0:
		var bset: SettlementState = world.settlement(army.besieging_settlement_id)
		_kv(pcard, "Besieging", bset.name if bset != null else "settlement")
		_bar_stat(pcard, "Siege progress", clampf(army.siege_progress / 100.0, 0.0, 1.0), "%d%%" % int(round(army.siege_progress)), UITheme.warn())
	if army.battle_id >= 0:
		var ab: BattleState = world.battle(army.battle_id)
		if ab != null:
			var abid: int = ab.id
			_list_button(pcard, ab.title(world), "Battle in progress", func() -> void: app.set_selection({"type": "battle", "id": abid}), "View battle")
	if not (army.status == "march" and army.path.size() > 1) and app.is_god():
		pcard.add_child(UIKit.dim_label("God Mode keeps this army pinned after you select it. Pick a destination in the God Mode army list, or select a district on the map and reopen God Mode to march or besiege it there."))


func GameDev_place(world: WorldState, trg: RegionState, target_sid: int = -1) -> String:
	if target_sid >= 0:
		var ts: SettlementState = world.settlement(target_sid)
		if ts != null:
			return ts.name
	if trg == null:
		return "Unknown"
	if trg.settlement_id >= 0:
		var s: SettlementState = world.settlement(trg.settlement_id)
		if s != null:
			return s.name
	return "%s District %d,%d" % [trg.biome_display(), trg.x + 1, trg.y + 1]


# ------------------------------ BATTLE PANEL -------------------------------
func _build_battle(world: WorldState, bid: int) -> void:
	var b: BattleState = world.battle(bid)
	if b == null:
		_set_header("Battle", "Battle not found", "")
		return
	var att_c: CivilizationState = world.civ(b.attacker_civ)
	var def_c: CivilizationState = world.civ(b.defender_civ)
	_set_header("Battle · " + ("Active" if b.is_active() else "Ended"), b.title(world), "Year %d · %s · %d round(s)" % [b.start_year, b.terrain, b.rounds])
	var sel_b: Dictionary = {"type": "battle", "id": bid}
	var fcard: VBoxContainer = _card_vbox(12, 10)
	_action_button(fcard, "Stop following" if app.is_following(sel_b) else "Follow battle with camera", func() -> void: app.toggle_follow(sel_b), "primary" if not app.is_following(sel_b) else "secondary")
	_kv(fcard, "Status", "Active clash" if b.is_active() else ("%s won" % (world.civ(b.winner_civ).name if b.winner_civ >= 0 and world.civ(b.winner_civ) != null else "Ended")))
	_kv(fcard, "Terrain / fortifications", "%s · fort bonus %d%%" % [b.terrain, int(round(b.fort_bonus * 100.0))])
	_kv(fcard, "Attacker losses", "%d of %d engaged" % [b.losses_att, int(round(b.attacker_start))], UITheme.warn())
	_kv(fcard, "Defender losses", "%d of %d engaged" % [b.losses_def, int(round(b.defender_start))], UITheme.warn())
	if b.is_civil_war:
		_kv(fcard, "Conflict", "Civil war")
	_section("Combatants")
	var ccard: VBoxContainer = _card_vbox(10, 8)
	if att_c != null:
		var att_cid: int = att_c.id
		_list_button(ccard, "Attacker: " + att_c.name, "%s · %d soldiers at start" % [GameData.government_name(att_c.government), int(round(b.attacker_start))], func() -> void: app.set_selection({"type": "civ", "id": att_cid}), "Realm")
	var att_a: ArmyState = world.army(b.attacker_army)
	if att_a != null:
		var att_aid: int = att_a.id
		_list_button(ccard, "Army: " + att_a.display_name(), "%s · %d soldiers now" % [att_a.status_label(), int(round(att_a.strength))], func() -> void: app.set_selection({"type": "army", "id": att_aid}), "Inspect")
	if def_c != null:
		var def_cid: int = def_c.id
		_list_button(ccard, "Defender: " + def_c.name, "%s · %d soldiers at start" % [GameData.government_name(def_c.government), int(round(b.defender_start))], func() -> void: app.set_selection({"type": "civ", "id": def_cid}), "Realm")
	var def_a: ArmyState = world.army(b.defender_army)
	if def_a != null:
		var def_aid: int = def_a.id
		_list_button(ccard, "Army: " + def_a.display_name(), "%s · %d soldiers now" % [def_a.status_label(), int(round(def_a.strength))], func() -> void: app.set_selection({"type": "army", "id": def_aid}), "Inspect")
	_section("Battlefield")
	var lcard: VBoxContainer = _card_vbox(10, 8)
	var rr: RegionState = world.region(b.region_id)
	if rr != null:
		var rrid: int = rr.id
		_list_button(lcard, "District", "%s · %s" % [rr.biome_display(), "occupied" if rr.occupied_from >= 0 else "in local hands"], func() -> void: app.set_selection({"type": "region", "id": rrid}), "View")
	_kv(lcard, "War", "Civil war" if b.is_civil_war else "Interstate war")
	if b.summary != "":
		lcard.add_child(UIKit.wrapped(b.summary, 11, UITheme.dim()))
	if b.end_event_id > 0:
		var eid_b: int = b.end_event_id
		_action_button(lcard, "Read battle chronicle", func() -> void: app.open_chronicle(eid_b), "ghost")


# ------------------------------ REVOLT PANEL -------------------------------
func _build_revolt(world: WorldState, rvid: int) -> void:
	var rv: RevoltState = world.revolt(rvid)
	if rv == null:
		_set_header("Civil war", "Revolt not found", "")
		return
	var parent: CivilizationState = world.civ(rv.parent_civ)
	var rebel: CivilizationState = world.civ(rv.rebel_civ)
	_set_header("Civil war · " + rv.outcome_label(), "%s vs %s" % [rebel.name if rebel != null else "Rebels", parent.name if parent != null else "Parent"], "%s · began Year %d" % [rv.cause_text(), rv.start_year])
	var sel_r: Dictionary = {"type": "revolt", "id": rvid}
	var fcard: VBoxContainer = _card_vbox(12, 10)
	_action_button(fcard, "Stop following" if app.is_following(sel_r) else "Follow revolt with camera", func() -> void: app.toggle_follow(sel_r), "primary" if not app.is_following(sel_r) else "secondary")
	_kv(fcard, "Cause", rv.cause_text())
	_kv(fcard, "Trigger", "Divine command" if rv.trigger == "god" else ("Crisis in the old order" if rv.trigger == "crisis" else "Society, class and faith pressures"))
	_kv(fcard, "Status", rv.outcome_label())
	_kv(fcard, "Risk at outbreak", "%d%%" % int(round(rv.risk_at_start * 100.0)), UITheme.bad() if rv.risk_at_start >= 0.5 else UITheme.warn())
	_kv(fcard, "Districts held", str(world.region_count(rv.rebel_civ) if rebel != null and rebel.alive else rv.region_ids.size()))
	if rv.outcome_text != "":
		fcard.add_child(UIKit.wrapped(rv.outcome_text, 12, UITheme.text()))
	_section("Sides")
	var scard: VBoxContainer = _card_vbox(10, 8)
	if parent != null:
		var pid: int = parent.id
		_list_button(scard, "Parent realm: " + parent.name, "%s · %d districts · stability %d%%" % [GameData.government_name(parent.government), world.region_count(parent.id), int(round(parent.stability * 100.0))], func() -> void: app.set_selection({"type": "civ", "id": pid}), "Realm")
	if rebel != null:
		var ridc: int = rebel.id
		_list_button(scard, "Rebel faction: " + rebel.name, "%s · %d districts · %d people" % [GameData.government_name(rebel.government), world.region_count(rebel.id), int(round(ConflictSim.total_pop(world, rebel)))], func() -> void: app.set_selection({"type": "civ", "id": ridc}), "Realm")
		if rebel.ruler != null:
			var lid: int = rebel.ruler.id
			var lcid: int = rebel.id
			_list_button(scard, "Leaders: %s" % rebel.ruler.name, "Age %d · %s" % [rebel.ruler.age, rebel.ruler.trait_names()], func() -> void: app.set_selection({"type": "notable", "civ_id": lcid, "id": lid}), "View")
	var rwar: WarState = world.war(rv.war_id)
	if rwar != null:
		var rwid: int = rwar.id
		_list_button(scard, "Civil war: " + rwar.display_name(world), "War score %s · %d battles · %s" % [UIKit.signed_int(rwar.warscore), rwar.battles, "active" if rwar.active else "ended"], func() -> void: app.set_selection({"type": "war", "id": rwid}), "War")
	var rseed: SettlementState = world.settlement(rv.seed_settlement_id)
	if rseed != null:
		var rsid: int = rseed.id
		_list_button(scard, "Rebel capital: " + rseed.name, "%s · %s people" % [rseed.tier, UIKit.fmt_int(rseed.population)], func() -> void: app.set_selection({"type": "settlement", "id": rsid}), "View")
	_section("Rebel armies and battles")
	var mcard: VBoxContainer = _card_vbox(10, 8)
	var m_count: int = 0
	for ra: ArmyState in world.armies:
		if not ra.active or (ra.civ_id != rv.rebel_civ and ra.civ_id != rv.parent_civ):
			continue
		if rebel != null and rebel.alive and ra.civ_id != rv.rebel_civ and ra.civ_id != rv.parent_civ:
			continue
		var raid: int = ra.id
		var rac: CivilizationState = world.civ(ra.civ_id)
		_list_button(mcard, ra.display_name(), "%s · %s · %d soldiers" % [rac.name if rac != null else "?", ra.status_label(), int(round(ra.strength))], func() -> void: app.set_selection({"type": "army", "id": raid}), "Inspect")
		m_count += 1
		if m_count >= 8:
			break
	for rb: BattleState in world.battles:
		if rb.war_id != rv.war_id:
			continue
		var rbid: int = rb.id
		var rb_win: CivilizationState = world.civ(rb.winner_civ) if rb.winner_civ >= 0 else null
		_list_button(mcard, rb.title(world), "%s · %s" % ["Active clash" if rb.is_active() else ("%s won" % rb_win.name if rb_win != null else "Ended"), rb.terrain], func() -> void: app.set_selection({"type": "battle", "id": rbid}), "Inspect")
		m_count += 1
	if m_count == 0:
		mcard.add_child(UIKit.dim_label("No armies or battles remain from this conflict."))
	if parent != null and parent.alive and rv.status == "active":
		_section("Why rebellion grew")
		var wcard: VBoxContainer = _card_vbox(10, 8)
		var info: Dictionary = CivilWarSim.revolt_risk_breakdown(world, parent)
		wcard.add_child(UIKit.wrapped("Current revolt risk: %d%%." % int(round(float(info.get("risk", 0.0)) * 100.0)), 12, UITheme.warn()))
		for rsn: Variant in info.get("reasons", []):
			wcard.add_child(UIKit.wrapped("• " + str(rsn), 11, UITheme.dim()))
	if rv.end_event_id > 0:
		var reid: int = rv.end_event_id
		var ecard: VBoxContainer = _card_vbox(10, 8)
		_action_button(ecard, "Read civil war outcome", func() -> void: app.open_chronicle(reid), "ghost")
