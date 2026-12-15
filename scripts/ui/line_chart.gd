class_name LineChart
extends Control
## Lightweight multi-series line chart drawn directly with CanvasItem calls.

var series: Array = []
var x_title: String = "Year"
var y_suffix: String = ""
var value_format: String = "%.0f"
var empty_text: String = "Waiting for yearly records..."


func _ready() -> void:
	custom_minimum_size = Vector2(120, 136)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_series(new_series: Array, suffix: String = "", y_format: String = "%.0f") -> void:
	series = new_series
	y_suffix = suffix
	value_format = y_format
	queue_redraw()


func _draw() -> void:
	var full: Rect2 = Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.sb(UITheme.inset(), UITheme.border_soft(), 8, 1), full)
	var pad_l: float = 42.0
	var pad_r: float = 12.0
	var pad_t: float = 24.0
	var pad_b: float = 20.0
	var plot: Rect2 = Rect2(pad_l, pad_t, maxf(10.0, size.x - pad_l - pad_r), maxf(10.0, size.y - pad_t - pad_b))
	var font: Font = UITheme.body_font()
	var xmin: float = INF
	var xmax: float = -INF
	var ymin: float = INF
	var ymax: float = -INF
	var total_points: int = 0
	for s: Dictionary in series:
		for p: Variant in s.get("points", []):
			var pt: Vector2 = p
			if is_nan(pt.x) or is_nan(pt.y) or is_inf(pt.x) or is_inf(pt.y):
				continue
			xmin = minf(xmin, pt.x)
			xmax = maxf(xmax, pt.x)
			ymin = minf(ymin, pt.y)
			ymax = maxf(ymax, pt.y)
			total_points += 1
	if total_points == 0:
		draw_string(font, Vector2(0.0, size.y * 0.5 + 4.0), empty_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, UITheme.fs(11), UITheme.faint())
		return
	if absf(xmax - xmin) < 0.0001:
		xmin -= 1.0
		xmax += 1.0
	if absf(ymax - ymin) < 0.0001:
		var pad: float = maxf(1.0, absf(ymax) * 0.2)
		ymin -= pad
		ymax += pad
	else:
		var yr: float = ymax - ymin
		ymin -= yr * 0.14
		ymax += yr * 0.14
	if ymin > 0.0 and ymin < (ymax - ymin) * 1.5:
		ymin = 0.0
	# Horizontal grid and y labels.
	for i: int in range(4):
		var frac: float = float(i) / 3.0
		var gy: float = plot.position.y + plot.size.y * (1.0 - frac)
		draw_line(Vector2(plot.position.x, gy), Vector2(plot.position.x + plot.size.x, gy), Color(UITheme.border_soft(), 0.7), 1.0)
		var val: float = ymin + (ymax - ymin) * frac
		var txt: String = (value_format % val) + y_suffix
		draw_string(font, Vector2(4.0, gy + 3.5), txt, HORIZONTAL_ALIGNMENT_LEFT, pad_l - 8.0, UITheme.fs(9), UITheme.faint())
	# X labels.
	draw_string(font, Vector2(plot.position.x, size.y - 5.0), "%s %d" % [x_title, int(round(xmin))], HORIZONTAL_ALIGNMENT_LEFT, 120.0, UITheme.fs(9), UITheme.faint())
	draw_string(font, Vector2(plot.position.x + plot.size.x - 120.0, size.y - 5.0), "%s %d" % [x_title, int(round(xmax))], HORIZONTAL_ALIGNMENT_RIGHT, 120.0, UITheme.fs(9), UITheme.faint())
	# Series lines.
	var legend_x: float = 8.0
	var legend_y: float = 15.0
	for si: int in range(series.size()):
		var s: Dictionary = series[si]
		var col: Color = s.get("color", UITheme.accent())
		var pts: Array = s.get("points", [])
		var last_pt: Vector2 = Vector2.ZERO
		var have_last: bool = false
		var prev_pt: Vector2 = Vector2.ZERO
		var have_prev: bool = false
		for p: Variant in pts:
			var pt: Vector2 = p
			if is_nan(pt.x) or is_nan(pt.y):
				have_prev = false
				continue
			var nx: float = plot.position.x + (pt.x - xmin) / (xmax - xmin) * plot.size.x
			var ny: float = plot.position.y + (1.0 - (pt.y - ymin) / (ymax - ymin)) * plot.size.y
			var cur: Vector2 = Vector2(nx, ny)
			if have_prev:
				draw_line(prev_pt, cur, col, 2.2, true)
			prev_pt = cur
			have_prev = true
			last_pt = cur
			have_last = true
		if have_last:
			draw_circle(last_pt, 3.2, col)
			draw_circle(last_pt, 1.4, UITheme.bg_deep())
		# Legend entry.
		var name: String = str(s.get("name", "Series"))
		var latest_txt: String = ""
		if have_last and not pts.is_empty():
			var raw_pts: Array = pts
			for pi: int in range(raw_pts.size() - 1, -1, -1):
				var rp: Vector2 = raw_pts[pi]
				if not is_nan(rp.y):
					latest_txt = " " + (value_format % rp.y) + y_suffix
					break
		draw_circle(Vector2(legend_x + 4.0, legend_y - 3.0), 3.0, col)
		var entry: String = name + latest_txt
		draw_string(font, Vector2(legend_x + 11.0, legend_y), entry, HORIZONTAL_ALIGNMENT_LEFT, 200.0, UITheme.fs(10), UITheme.dim())
		legend_x += 20.0 + float(entry.length()) * 5.8 * UITheme.font_scale
