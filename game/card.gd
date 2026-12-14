extends Control
## One side of a card, drawn at scale k (base size 150 x 210).

const UI = preload("res://game/ui.gd")
const D = preload("res://game/data.gd")
const TX = preload("res://game/texts.gd")

const BASE := Vector2(150, 210)
const ART_POS := Vector2(12, 31)
const ART_SIZE := Vector2(126, 94)
const FACE_SHADER := """
shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, vec2(1.0 - UV.x, UV.y));
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 duo = mix(vec3(0.13, 0.04, 0.07), vec3(1.0, 0.80, 0.58), smoothstep(0.02, 0.85, l));
	COLOR = vec4(mix(c.rgb, duo, 0.72), c.a);
}
"""

static var face_mat: ShaderMaterial

var c: Dictionary
var k := 1.0
var battle = null
var show_face := false
var dim := false
var digest_w := 0.0          # > 0: only this much of the card shows in the hand, so its numbers go there as emblems

static func make(card: Dictionary, scale_k: float, b = null, side := -1, strip := 0.0) -> Control:
	var n: Control = load("res://game/card.gd").new()
	n.digest_w = strip
	n.c = card
	n.k = scale_k
	n.battle = b
	n.show_face = card.face if side == -1 else side == 1
	n.build()
	return n

func build() -> void:
	for ch in get_children(): ch.queue_free()
	size = BASE * k
	custom_minimum_size = size
	pivot_offset = Vector2(size.x / 2, size.y)
	var view := c.duplicate()
	view.face = show_face
	var s := D.side_of(view)
	var def: Dictionary = D.cards[c.id]
	var ink := UI.IVORY if show_face else UI.INK
	var frame := UI.image(frame_path(def.house, show_face), size)
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(frame)
	# illustration
	# the Face side has its own otherworldly picture; until one is drawn, the shader darkens the Mask picture
	var own_face := show_face and UI.tex("cards/%s_f.png" % c.id) != null
	var art := UI.image("cards/%s_f.png" % c.id if own_face else "cards/%s.png" % c.id, ART_SIZE * k, true)
	art.position = ART_POS * k
	if show_face and not own_face:
		if face_mat == null:
			face_mat = ShaderMaterial.new()
			var sh := Shader.new()
			sh.code = FACE_SHADER
			face_mat.shader = sh
		art.material = face_mat
	add_child(art)
	var edge := UI.panel(Color.TRANSPARENT, UI.GOLD if show_face else UI.GOLD_DARK, 2, maxi(1, int(round(1.5 * k))))
	UI.place(self, edge, art.position, art.size)
	# title
	var upgraded: bool = view.get("up_f" if show_face else "up_m", false)
	_plate("ui/title_face.png" if show_face else "ui/title_mask.png", Vector2(30, 7) * k, Vector2(118, 26) * k, 34)
	var title := UI.fit_label(UI.name_of(def) + ("+" if upgraded else ""), int(15 * k), 92 * k, UI.GOLD if show_face else UI.INK, true, true)
	UI.place(self, title, Vector2(43, 8) * k, Vector2(92, 22) * k)
	# cost
	var cost: int = battle.cost_of(c) if battle != null and view.face == c.face else s.cost
	var medal := UI.medal(show_face, 30 * k)
	UI.place(self, medal, Vector2(5, 5) * k)
	var cost_l := UI.label("–" if cost >= 9 else str(cost), int(18 * k), Color("9fe08f") if cost < s.cost else (Color("ff9a8f") if cost > s.cost and cost < 9 else UI.IVORY), true, true)
	UI.place(self, cost_l, Vector2(7, 6) * k, Vector2(26, 26) * k)
	# rules text
	var txt := RichTextLabel.new()
	txt.bbcode_enabled = true
	txt.scroll_active = false
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	txt.add_theme_font_override("normal_font", UI.regular)
	txt.add_theme_font_override("bold_font", UI.bold)
	txt.add_theme_color_override("default_color", ink)
	txt.add_theme_constant_override("line_separation", int(-3 * k))
	var body := TX.side_text(s, show_face, battle if view.face == c.face else null, c)
	var fs := 17.5
	var box := Vector2(132, 66 if s.type != "P" or k < 0.75 else 60) * k
	var probe := TX.iconize(body, 10)
	while fs > 8.0:
		var h: float = UI.regular.get_multiline_string_size(TX.measure_text(probe), HORIZONTAL_ALIGNMENT_CENTER, box.x, int(fs * k)).y
		if h <= box.y + 2 * k: break
		fs -= 0.5
	body = TX.iconize(body, int(fs * k * 1.4))
	txt.add_theme_font_size_override("normal_font_size", int(fs * k))
	txt.add_theme_font_size_override("bold_font_size", int(fs * k))
	txt.text = "[center]%s[/center]" % body
	if digest_w > 0: _digest(s, ink)
	else: UI.place(self, txt, Vector2(9, 127) * k, box + Vector2(0, 6 * k))
	if k >= 0.55: _caption(def, s, ink)
	if def.rar in ["u", "r"]:
		var gem := UI.panel(UI.ROSE if def.rar == "u" else UI.GOLD, UI.INK, int(4 * k), 1)
		UI.place(self, gem, Vector2(131, 120) * k, Vector2(8, 8) * k)
		gem.rotation = PI / 4
		gem.pivot_offset = Vector2(4, 4) * k
	# ability badges on the lower edge of the picture, like keyword gems
	if k >= 0.55:
		# an ability whose emblem already stands in the rules text needs no second badge
		var kws: Array = TX.badges(s, def.nf).filter(func(kw): return kw != "nf" and not ("icons/%s.png" % TX.kw_icon(kw)) in body)
		var bx := 8.0
		for kw in kws.slice(0, 3):
			var ring := UI.panel(Color(0.08, 0.06, 0.05, 0.85), UI.GOLD, int(15 * k), maxi(1, int(round(1.5 * k))))
			UI.place(self, ring, Vector2(bx, 104) * k, Vector2(29, 29) * k)
			var md := UI.medal(show_face, 27 * k)
			UI.place(self, md, Vector2(bx + 1, 105) * k)
			var ic := UI.icon(TX.kw_icon(kw), 19 * k)
			UI.place(self, ic, Vector2(bx + 5, 109) * k)
			bx += 28
	var ed: String = c.get("ed", "")
	if ed != "":
		var badge := UI.icon(ed, 30 * k)
		UI.place(self, badge, Vector2(112, 98) * k, Vector2(30, 30) * k)
	if c.get("temp", false):
		var tag := UI.label(UI.t("на бой", "this duel") if not c.get("mirrored", false) else UI.t("копия", "copy"), int(9 * k), UI.IVORY, true, true)
		var bg := UI.panel(Color(0.08, 0.1, 0.12, 0.82), UI.GOLD_DARK, int(4 * k), 1)
		UI.place(self, bg, Vector2(14, 34) * k, Vector2(56, 15) * k)
		UI.place(self, tag, Vector2(14, 34) * k, Vector2(56, 15) * k)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if dim: modulate = Color(0.62, 0.62, 0.66)

static var cap_font: FontVariation

## A piece of the card label kit stretched to a size; its ends (margin m in texture pixels) keep their shape at any scale.
func _plate(path: String, pos: Vector2, sz: Vector2, m: int) -> void:
	var t := UI.tex(path)
	if t == null:
		UI.place(self, UI.panel(UI.PAPER, UI.GOLD_DARK, int(5 * k), 1), pos, sz)
		return
	var f := sz.y / t.get_height()
	var n := UI.nine(path, m, 0, m, 0)
	n.size = Vector2(sz.x / f, t.get_height())
	n.scale = Vector2(f, f)
	n.position = pos
	add_child(n)

## The foot of the card: a small cameo for the side in the corner (porcelain mask, pale face, or a chained mask when the card
## has no reverse), and only for a Manner – a card that stays for the whole duel – a plaque saying so.
func _caption(def: Dictionary, s: Dictionary, ink: Color) -> void:
	if cap_font == null:
		cap_font = FontVariation.new()
		cap_font.base_font = UI.bold
		cap_font.spacing_glyph = 1
	var d := 21.0 * k
	var pos := Vector2(4, 181) * k
	UI.place(self, UI.icon("seal_nf" if def.nf else ("seal_face" if show_face else "seal_mask"), d), pos)
	if s.type != "P": return
	var word: String = UI.t("до конца боя", "for the duel").to_upper()
	var fsz := maxi(9, int(round(8.5 * k)))
	var tw: float = cap_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
	var ich := 13.0 * k
	var hgt := maxf(14.0 * k, fsz + 5.0)
	var w := ich + 4 * k + tw + maxf(14 * k, 11.0)
	var pp := Vector2((size.x - w) / 2, 201.0 * k - hgt)
	_plate("ui/lbl_type.png", pp, Vector2(w, hgt), 40)
	UI.place(self, UI.icon("seal_manner", ich), pp + Vector2(maxf(7 * k, 5.5), (hgt - ich) / 2))
	var l := Label.new()
	l.text = word
	l.add_theme_font_override("font", cap_font)
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", UI.IVORY)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04))
	l.add_theme_constant_override("outline_size", 2)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, l, pp + Vector2(maxf(7 * k, 5.5) + ich + 3 * k, -1), Vector2(tw + 4, hgt))

func _digest(s: Dictionary, ink: Color) -> void:
	var rows: Array = TX.digest(s, battle, c)
	var y := 132.0 * k
	var room: float = maxf(digest_w - 8 * k, 30 * k)
	for r in rows.slice(0, 3):
		var px: float = minf(24 * k, room * 0.5)
		UI.place(self, UI.icon(r[0], px), Vector2(8 * k, y))
		if r[1] != "":
			var l := UI.fit_label(r[1], int(20 * k), room - px - 2 * k, (UI.GOLD if show_face else Color("2f6b35")) if r[2] else ink, true, true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			UI.place(self, l, Vector2(8 * k + px + 3 * k, y - 2 * k), Vector2(room - px, 26 * k))
		y += 26 * k

## A small tab above the card's top-left corner, over its cost: the cost and the main job of its other side,
## so the hand shows at a glance what a flip would give. It sits in the corner that stays in sight when the hand
## fans out, and when only a narrow strip shows it sheds the flip mark, then the cost, to stay inside the strip.
func add_peek() -> void:
	if D.cards[c.id].nf or c.get("temp", false) and c.id == "shard": return
	var view := c.duplicate()
	view.face = not show_face
	var s := D.side_of(view)
	var other_face: bool = view.face
	var room := 58.0 if digest_w <= 0 else (digest_w / k) - 6
	var with_flip := room >= 58
	var with_cost := room >= 40
	var w := 58.0 if with_flip else (40.0 if with_cost else 26.0)
	var tab := UI.panel(Color(0.12, 0.15, 0.17, 0.96) if other_face else Color(0.93, 0.88, 0.76, 0.97), UI.GOLD if other_face else UI.GOLD_DARK, int(6 * k), maxi(1, int(round(1.5 * k))))
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(self, tab, Vector2(4, -21) * k, Vector2(w, 25) * k)
	var x := 8.0
	if with_flip:
		var fl := UI.icon("flip", 14 * k)
		fl.modulate = Color(1, 1, 1, 0.7)
		UI.place(self, fl, Vector2(x, -16) * k)
		x += 14
	if with_cost:
		var cl := UI.label("–" if s.cost >= 9 else str(s.cost), int(14 * k), UI.IVORY if other_face else UI.INK, true, true)
		UI.place(self, cl, Vector2(x, -20) * k, Vector2(14, 22) * k)
		x += 16
	UI.place(self, UI.icon(side_icon(s), 19 * k), Vector2(x, -18) * k)

## Each House has its own card stock; the base frame stays for neutral cards and curses.
static func frame_path(house: String, face: bool) -> String:
	var p := "ui/card_%s_%s.png" % ["face" if face else "mask", house]
	if UI.tex(p) != null: return p
	return "ui/card_face.png" if face else "ui/card_mask.png"

static func side_icon(s: Dictionary) -> String:
	if s.type == "P": return "star"
	for fx in s.fx:
		match fx[0]:
			"dmg", "dmg_per", "dmg_cour", "dmg_ail", "dmg_block", "dmg_hand", "dmg_comp", "sac_all": return "atk"
			"block", "block_per", "block_comp", "retal": return "shield"
			"poise", "poise_comp": return "mask"
			"ail", "ail_x2": return "ail"
			"heal": return "heart"
			"draw", "seek", "fetch": return "deck"
			"shards": return "shard"
			"summon", "pull", "speed": return "crew"
			"cour": return "cour"
			"hold": return "comp"
			"energy": return "beat"
			"weak": return "weak"
			"steal": return "steal"
			"flip", "flipdis": return "flip"
			"mirror": return "mirror"
			"tuck": return "sleeve"
	return "star"

static func _plain(bb: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(bb, "", true)
