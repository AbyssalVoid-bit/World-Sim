class_name UITheme
extends RefCounted
## Colours, fonts, and accessibility palettes for the WORLDSEED interface.

static var high_contrast: bool = false
static var colorblind: bool = false
static var font_scale: float = 1.0
static var _display: Font = null
static var _body: Font = null

const CIV_COLORBLIND: Array[String] = [
	"#E69F00", "#56B4E9", "#009E73", "#F0E442", "#0072B2", "#D55E00",
	"#CC79A7", "#B8C4D0", "#66C2A5", "#FC8D62", "#8DA0CB", "#E78AC3"
]
const CULTURE_PALETTE: Array[String] = [
	"#D9A441", "#5FB3D9", "#D97B8A", "#8CC17A", "#B58CD9", "#E08E5A", "#6FC7B8", "#C9C06A"
]
const LAYER_SWATCHES: Dictionary = {
	"terrain": "#8FA36B", "political": "#D9A441", "population": "#E07A5F",
	"climate": "#5FA8D3", "resources": "#C9A227", "economy": "#7CC08A",
	"infrastructure": "#9BA7B8", "trade": "#E0A458", "culture": "#C78EDB",
	"religion": "#E7CE8A", "society": "#9CC7B5",
	"environment": "#6FB98F"
}
const LAYER_NAMES: Dictionary = {
	"terrain": "Terrain", "political": "Political", "population": "Population",
	"climate": "Climate", "resources": "Resources", "economy": "Economy",
	"infrastructure": "Infrastructure", "trade": "Trade", "culture": "Culture",
	"religion": "Religion", "society": "Society",
	"environment": "Environment"
}
const LAYER_DESCRIPTIONS: Dictionary = {
	"terrain": "Biomes, rivers, lakes, and relief.",
	"political": "Realm borders, capitals, and settlements.",
	"population": "Where people live and how crowded each district is.",
	"climate": "Temperature and rainfall bands with rivers and lakes.",
	"resources": "Deposits of stone, clay, iron, copper, and coal.",
	"economy": "Settlement production, wealth, and market prices.",
	"infrastructure": "Roads, bridges, and public works by district.",
	"trade": "Active trade flows between settlements, sized by value.",
	"culture": "Cultural identities, values, and the reach of each tradition.",
	"religion": "Majority faiths, religious diversity, and sacred landscapes.",
	"society": "Social structure, class balance, and the character of each realm.",
	"environment": "Soil health, forest cover, pollution, and disasters."
}


const FONT_BOOST: float = 1.08
const BODY_WEIGHT: int = 520
const DISPLAY_WEIGHT: int = 560


static func fs(size: int) -> int:
	return maxi(9, int(round(float(size) * FONT_BOOST * font_scale)))


static func _weighted_font(path: String, weight: int) -> Font:
	var res: Resource = load(path)
	if not (res is Font):
		return ThemeDB.fallback_font
	# Both bundled families are variable fonts whose default instance is very
	# light (Manrope 200, Cormorant 300). Selecting a medium weight keeps small
	# UI text solid and crisp instead of thin and washed out.
	var fv: FontVariation = FontVariation.new()
	fv.base_font = res as Font
	var tag: int = TextServerManager.get_primary_interface().name_to_tag("wght")
	fv.variation_opentype = {tag: weight}
	return fv


static func display_font() -> Font:
	if _display == null:
		_display = _weighted_font("res://assets/fonts/CormorantGaramond-Variable.ttf", DISPLAY_WEIGHT)
	return _display


static func body_font() -> Font:
	if _body == null:
		_body = _weighted_font("res://assets/fonts/Manrope-Variable.ttf", BODY_WEIGHT)
	return _body


static func c(hex: String) -> Color:
	return Color(hex)


static func bg() -> Color:
	return Color("#05090d") if high_contrast else Color("#0a1017")


static func bg_deep() -> Color:
	return Color("#020406") if high_contrast else Color("#070c12")


static func panel() -> Color:
	return Color("#0b1119") if high_contrast else Color("#101a25")


static func panel_solid() -> Color:
	return Color("#0c131c") if high_contrast else Color("#111b27")


static func panel_alt() -> Color:
	return Color("#152232") if high_contrast else Color("#172433")


static func panel_hi() -> Color:
	return Color("#1d2e42") if high_contrast else Color("#1f2f42")


static func border() -> Color:
	return Color("#6d8dae") if high_contrast else Color("#30455c")


static func border_soft() -> Color:
	return Color("#466179") if high_contrast else Color("#223447")


static func text() -> Color:
	return Color("#ffffff") if high_contrast else Color("#ece5d4")


static func dim() -> Color:
	return Color("#d7e2ee") if high_contrast else Color("#b3c1d2")


static func faint() -> Color:
	return Color("#a9bbd0") if high_contrast else Color("#8a9db3")


static func accent() -> Color:
	return Color("#ffd24d") if high_contrast else Color("#d9a441")


static func accent_soft() -> Color:
	return Color(accent().r, accent().g, accent().b, 0.16)


static func on_accent() -> Color:
	return Color("#15110a")


static func teal() -> Color:
	return Color("#6fe3d2") if high_contrast else Color("#55b8ab")


static func good() -> Color:
	return Color("#8be098") if high_contrast else Color("#7cc08a")


static func warn() -> Color:
	return Color("#ffc65c") if high_contrast else Color("#e0a458")


static func bad() -> Color:
	return Color("#ff8674") if high_contrast else Color("#d86c5c")


static func info() -> Color:
	return Color("#7fc4ee") if high_contrast else Color("#6ea8cf")


static func inset() -> Color:
	return Color("#070c12") if high_contrast else Color("#0c141d")


static func overlay_dim() -> Color:
	return Color(0.01, 0.02, 0.03, 0.86) if high_contrast else Color(0.02, 0.035, 0.055, 0.76)


static func civ_color(civ: CivilizationState) -> Color:
	if civ == null:
		return Color("#637287")
	if colorblind:
		var cc: Color = Color(CIV_COLORBLIND[civ.id % CIV_COLORBLIND.size()])
		if high_contrast:
			cc = cc.lightened(0.1)
		return cc
	var col: Color = Color(civ.color_hex)
	if high_contrast:
		col = col.lightened(0.18)
	return col


static func culture_color(culture_id: String, civ_id: int = 0) -> Color:
	var keys: Array = GameData.cultures.keys()
	var idx: int = keys.find(culture_id)
	if idx < 0:
		idx = civ_id
	var col: Color = Color(CULTURE_PALETTE[posmod(idx, CULTURE_PALETTE.size())])
	if high_contrast:
		col = col.lightened(0.12)
	return col


static func layer_swatch(layer: String) -> Color:
	return Color(str(LAYER_SWATCHES.get(layer, "#8FA36B")))


static func value_color(v: float, invert: bool = false) -> Color:
	# Green for good, amber for middling, red for poor. Value is 0..1.
	var x: float = clampf(v, 0.0, 1.0)
	if invert:
		x = 1.0 - x
	if x >= 0.66:
		return good()
	if x >= 0.4:
		return warn()
	return bad()
