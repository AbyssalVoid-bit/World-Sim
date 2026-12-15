class_name UIKit
extends RefCounted
## Small construction helpers so every screen shares the same visual language.


static func sb(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 8, bw: int = 0, pad_h: int = 0, pad_v: int = 0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.anti_aliasing = true
	return s


static func panel(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 10, bw: int = 0, pad_h: int = 0, pad_v: int = 0) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(bg, border, radius, bw, pad_h, pad_v))
	# Cards must not swallow mouse-wheel events, or scroll containers stop scrolling.
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p


static func card(pad_h: int = 12, pad_v: int = 10) -> PanelContainer:
	return panel(UITheme.panel_alt(), UITheme.border_soft(), 8, 1, pad_h, pad_v)


static func label(text: String, size: int = 13, color: Variant = null, display: bool = false, wrap: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override("font", UITheme.display_font() if display else UITheme.body_font())
	l.add_theme_font_size_override("font_size", UITheme.fs(size))
	l.add_theme_color_override("font_color", color if color != null else UITheme.text())
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func heading(text: String, size: int = 24) -> Label:
	return label(text, size, UITheme.text(), true)


static func section(text: String) -> Label:
	var l: Label = label(text.to_upper(), 10, UITheme.faint())
	l.add_theme_constant_override("outline_size", 0)
	return l


static func wrapped(text: String, size: int = 13, color: Variant = null) -> Label:
	var l: Label = label(text, size, color, false, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func dim_label(text: String, size: int = 12) -> Label:
	return label(text, size, UITheme.dim(), false, true)


static func hbox(sep: int = 8) -> HBoxContainer:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 8) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func margin(child: Control, l: int = 0, t: int = 0, r: int = 0, b: int = 0) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	if child != null:
		m.add_child(child)
	return m


static func spacer(expand: bool = true, min_size: Vector2 = Vector2.ZERO) -> Control:
	var c: Control = Control.new()
	c.custom_minimum_size = min_size
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func button(text: String, variant: String = "secondary", size: int = 13, min_height: int = 34) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, min_height)
	style_button(b, variant, size)
	return b


static func style_button(b: Button, variant: String = "secondary", size: int = 13) -> void:
	var bg: Color = UITheme.panel_alt()
	var bg_hover: Color = UITheme.panel_hi()
	var bg_pressed: Color = UITheme.panel_hi().darkened(0.15)
	var bd: Color = UITheme.border()
	var fg: Color = UITheme.text()
	var bd_hover: Color = UITheme.accent()
	match variant:
		"primary":
			bg = UITheme.accent()
			bg_hover = UITheme.accent().lightened(0.12)
			bg_pressed = UITheme.accent().darkened(0.12)
			bd = UITheme.accent()
			fg = UITheme.on_accent()
			bd_hover = UITheme.accent().lightened(0.2)
		"ghost":
			bg = Color(0, 0, 0, 0)
			bg_hover = UITheme.panel_alt()
			bg_pressed = UITheme.panel_hi()
			bd = Color(0, 0, 0, 0)
			bd_hover = UITheme.border_soft()
		"active":
			bg = UITheme.accent_soft()
			bg_hover = UITheme.accent_soft().lightened(0.08)
			bg_pressed = UITheme.accent_soft().darkened(0.1)
			bd = UITheme.accent()
			fg = UITheme.accent()
		"danger":
			bg = Color(UITheme.bad().r, UITheme.bad().g, UITheme.bad().b, 0.13)
			bg_hover = Color(UITheme.bad().r, UITheme.bad().g, UITheme.bad().b, 0.24)
			bg_pressed = Color(UITheme.bad().r, UITheme.bad().g, UITheme.bad().b, 0.32)
			bd = UITheme.bad()
			fg = UITheme.bad()
		"good":
			bg = Color(UITheme.good().r, UITheme.good().g, UITheme.good().b, 0.13)
			bg_hover = Color(UITheme.good().r, UITheme.good().g, UITheme.good().b, 0.24)
			bd = UITheme.good()
			fg = UITheme.good()
		_:
			pass
	b.add_theme_stylebox_override("normal", sb(bg, bd, 7, 1, 12, 6))
	b.add_theme_stylebox_override("hover", sb(bg_hover, bd_hover, 7, 1, 12, 6))
	b.add_theme_stylebox_override("pressed", sb(bg_pressed, bd_hover, 7, 1, 12, 6))
	b.add_theme_stylebox_override("disabled", sb(UITheme.panel().lerp(UITheme.inset(), 0.4), UITheme.border_soft(), 7, 1, 12, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", UITheme.body_font())
	b.add_theme_font_size_override("font_size", UITheme.fs(size))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg if variant in ["primary", "active", "danger", "good"] else UITheme.text())
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_disabled_color", UITheme.faint())


static func set_active(b: Button, active: bool) -> void:
	style_button(b, "active" if active else "secondary", int(b.get_meta("base_font_size", 13)))
	if active:
		style_button(b, "active", int(b.get_meta("base_font_size", 13)))
	else:
		style_button(b, "secondary", int(b.get_meta("base_font_size", 13)))


static func small_button(text: String, variant: String = "secondary", size: int = 12) -> Button:
	var b: Button = button(text, variant, size, 28)
	b.set_meta("base_font_size", size)
	return b


static func chip(text: String, bg: Color, fg: Color, size: int = 10) -> PanelContainer:
	var p: PanelContainer = panel(bg, Color(0, 0, 0, 0), 20, 0, 8, 3)
	var l: Label = label(text, size, fg)
	p.add_child(l)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func bar(value: float, color: Color, height: int = 8, bg_color: Variant = null) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 1.0
	pb.value = clampf(value, 0.0, 1.0)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, height)
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rad: int = maxi(2, height / 2)
	var back: Color = bg_color if bg_color != null else UITheme.inset()
	pb.add_theme_stylebox_override("background", sb(back, Color(0, 0, 0, 0), rad, 0, 0, 0))
	pb.add_theme_stylebox_override("fill", sb(color, Color(0, 0, 0, 0), rad, 0, 0, 0))
	return pb


static func hsep(color: Variant = null) -> ColorRect:
	var cr: ColorRect = ColorRect.new()
	cr.color = color if color != null else UITheme.border_soft()
	cr.custom_minimum_size = Vector2(0, 1)
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cr


static func vsep(color: Variant = null) -> ColorRect:
	var cr: ColorRect = ColorRect.new()
	cr.color = color if color != null else UITheme.border_soft()
	cr.custom_minimum_size = Vector2(1, 0)
	cr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cr


static func clear(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func stat_row(parent: Control, label_text: String, value_text: String, value_color: Variant = null) -> HBoxContainer:
	var h: HBoxContainer = hbox(8)
	var l: Label = label(label_text, 12, UITheme.dim())
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v: Label = label(value_text, 12, value_color if value_color != null else UITheme.text())
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(l)
	h.add_child(v)
	parent.add_child(h)
	return h


static func fmt_int(v: float) -> String:
	var n: int = int(round(v))
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-" if n < 0 else "") + out


static func fmt_money(v: float) -> String:
	return "%.0f gold" % v


static func fmt_pct(v: float, digits: int = 0) -> String:
	return ("%." + str(digits) + "f%%") % (v * 100.0)


static func signed_int(v: float) -> String:
	var n: int = int(round(v))
	return ("+%d" % n) if n >= 0 else str(n)


static func wrap_style(parent: PanelContainer, bg: Color, border: Color, radius: int = 10, bw: int = 1) -> void:
	parent.add_theme_stylebox_override("panel", sb(bg, border, radius, bw, 0, 0))


static func scroll_content(scroll: ScrollContainer) -> VBoxContainer:
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	return v


static func make_scroll() -> ScrollContainer:
	var sc: ScrollContainer = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return sc
