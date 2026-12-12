extends RefCounted
## Colours, fonts and small widget builders shared by every screen.

const INK := Color("1b2226")
const NIGHT := Color("0f1b22")
const TEAL := Color("1f3f47")
const TEAL_LIGHT := Color("3b6a70")
const ROSE := Color("b9737a")
const GOLD := Color("d2a857")
const GOLD_DARK := Color("8a6a2c")
const IVORY := Color("efe3c8")
const PAPER := Color("e4d3ad")
const CRIMSON := Color("9a3340")
const GREEN := Color("6f9a6a")

static var lang := "ru"
static var cache := {}
static var bold: Font
static var regular: Font
static var top := 0.0        # status bar inset on phones
## Every interface font is this much bigger than the size written in the code (cards scale on their own).
static var K := 1.22

static func fs(size: int) -> int:
	return int(round(size * K))

static func setup() -> void:
	var base: Font = load("res://art/type/Alegreya.ttf")
	regular = base
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 750}
	bold = fv
	if OS.has_feature("mobile"): top = 34.0

static func t(ru: String, en: String) -> String:
	return ru if lang == "ru" else en

static func name_of(d: Dictionary) -> String:
	return d.ru if lang == "ru" else d.en

static func plural(n: int, one: String, few: String, many: String) -> String:
	var a := absi(n) % 100
	var b := a % 10
	if a > 10 and a < 20: return many
	if b == 1: return one
	if b >= 2 and b <= 4: return few
	return many

static func tex(path: String) -> Texture2D:
	if not cache.has(path):
		cache[path] = load("res://art/" + path) if ResourceLoader.exists("res://art/" + path) else null
	return cache[path]

static func label(text: String, size: int, color := IVORY, is_bold := false, raw := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", bold if is_bold else regular)
	l.add_theme_font_size_override("font_size", size if raw else fs(size))
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## A label that shrinks its font until the text fits the given width on one line.
static func fit_label(text: String, size: int, width: float, color := IVORY, is_bold := false, raw := false) -> Label:
	var f: Font = bold if is_bold else regular
	var s := size if raw else fs(size)
	while s > 7 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > width: s -= 1
	var l := label(text, s, color, is_bold, true)
	l.clip_text = true
	return l

static func box(fill: Color, border := Color.TRANSPARENT, radius := 6, bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(bw if border.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	return s

static func panel(fill: Color, border := Color.TRANSPARENT, radius := 6, bw := 2) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", box(fill, border, radius, bw))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## A round brass button with an emblem and its name under it.
static func round_button(icon_name: String, caption: String, cb: Callable, d := 64.0) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	var clear := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, clear)
	b.custom_minimum_size = Vector2(d + 30, d + 24)
	b.size = b.custom_minimum_size
	var ring := image("ui/btn_round.png", Vector2(d, d))
	ring.position = Vector2(15, 0)
	b.add_child(ring)
	var ic := icon(icon_name, d * 0.56)
	ic.position = Vector2(15 + d * 0.22, d * 0.22)
	b.add_child(ic)
	var l := label(caption, 13, IVORY, true)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04))
	l.add_theme_constant_override("outline_size", 4)
	l.position = Vector2(0, d + 2)
	l.size = Vector2(d + 30, 22)
	b.add_child(l)
	for ch in b.get_children(): ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(cb)
	b.button_down.connect(func(): ring.modulate = Color(0.8, 0.8, 0.82))
	b.button_up.connect(func(): ring.modulate = Color.WHITE)
	return b

static func sbox(path: String, m: int, pad := 10) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(path)
	sb.set_texture_margin_all(m)
	sb.set_content_margin_all(pad)
	return sb

## A stretchable piece of the interface kit (art/ui): margins are left, top, right, bottom in texture pixels.
static func nine(path: String, l: int, t_: int, r: int, b: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = tex(path)
	n.patch_margin_left = l
	n.patch_margin_top = t_
	n.patch_margin_right = r
	n.patch_margin_bottom = b
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n

static func wood() -> NinePatchRect: return nine("ui/wood_tall.png", 30, 30, 30, 30)
static func board() -> NinePatchRect: return nine("ui/wood_wide.png", 24, 24, 24, 24)
static func paper() -> NinePatchRect: return nine("ui/parchment.png", 26, 26, 26, 26)
static func oval() -> NinePatchRect: return nine("ui/oval.png", 34, 0, 34, 0)
static func ribbon() -> NinePatchRect: return nine("ui/ribbon.png", 70, 0, 70, 0)

static func medal(red: bool, d: float) -> TextureRect:
	return image("ui/medal_red.png" if red else "ui/medal_teal.png", Vector2(d, d))

## A plaque button from the kit. kind: "gold" (parchment in brass, main action), "dark" (teal velvet), "rose" (crimson velvet).
static func button(text: String, cb: Callable, kind := "gold", size := 19) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", bold)
	b.add_theme_font_size_override("font_size", fs(size))
	var path := "ui/btn_ivory.png"
	var ink := INK
	if kind == "dark":
		path = "ui/btn_teal.png"
		ink = IVORY
	elif kind == "rose":
		path = "ui/btn_rose.png"
		ink = IVORY
	elif kind.begins_with("grand"):
		path = "ui/btn_grand_teal.png" if kind == "grand_teal" else "ui/btn_grand.png"
		ink = Color("f8e2a0")
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := sbox(path, 15, 12)
		if kind.begins_with("grand"):
			# carved ends keep their shape; only the velvet middle stretches
			sb.texture_margin_left = 46
			sb.texture_margin_right = 46
			sb.texture_margin_top = 30
			sb.texture_margin_bottom = 30
			sb.content_margin_left = 44
			sb.content_margin_right = 44
		sb.content_margin_top = 6
		sb.content_margin_bottom = 8
		if st == "pressed": sb.modulate_color = Color(0.78, 0.78, 0.8)
		if st == "hover": sb.modulate_color = Color(1.06, 1.06, 1.04)
		if st == "disabled": sb.modulate_color = Color(0.55, 0.55, 0.58, 0.6)
		b.add_theme_stylebox_override(st, sb)
	if kind.begins_with("grand"):
		b.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.04))
		b.add_theme_constant_override("outline_size", 6)
	b.add_theme_color_override("font_color", ink)
	b.add_theme_color_override("font_hover_color", ink)
	b.add_theme_color_override("font_pressed_color", ink)
	b.add_theme_color_override("font_disabled_color", Color(ink.r, ink.g, ink.b, 0.5))
	b.pressed.connect(cb)
	return b

static func image(path: String, size: Vector2, cover := false) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(path)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = size
	r.custom_minimum_size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func icon(name: String, px: float) -> TextureRect:
	return image("icons/%s.png" % name, Vector2(px, px))

static func place(parent: Node, child: Control, pos: Vector2, size := Vector2.ZERO) -> Control:
	parent.add_child(child)
	child.position = pos
	if size != Vector2.ZERO: child.size = size
	return child

## Full-screen background picture with a dark wash on top.
static func backdrop(parent: Control, path: String, dim := 0.0) -> void:
	var bg := image(path, parent.size, true)
	parent.add_child(bg)
	if dim > 0.0:
		var c := ColorRect.new()
		c.color = Color(0.03, 0.06, 0.08, dim)
		c.size = parent.size
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(c)

static func wrap_label(text: String, size: int, width: float, color := IVORY) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.size.x = width
	return l
