class_name UIManager
extends CanvasLayer
## UIManager: HUD (can / öfke barları, ruh küresi sayısı, kombo sayacı, etkileşim ipuçları,
## kilit işareti, boss barı), menüler (ana menü, zorluk, duraklatma, ölüm ekranı),
## harf harf beliren sinematik metinler ve ekran efektleri (vignette, öfke filtresi,
## hasar / beyaz flaş, karartma). Tüm arayüz kodla kurulur; Yunan motifli altın çerçeveler.

const GOLD := Color(0.96, 0.78, 0.38)
const GOLD_DIM := Color(0.62, 0.46, 0.2)
const POST_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float rage = 0.0;
uniform float damage = 0.0;
uniform float white = 0.0;
uniform float vignette = 0.5;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 rc = vec3(lum * 1.35 + c.r * 0.3, lum * 0.22, lum * 0.14);
	c = mix(c, rc, rage * 0.6);
	vec2 d = SCREEN_UV - 0.5;
	float v = 1.0 - smoothstep(0.25, 0.85, length(d) * (1.0 + vignette));
	c *= mix(1.0, v, 0.8 + rage * 0.15);
	c = mix(c, vec3(0.55, 0.0, 0.0), damage * (1.0 - v) * 0.9);
	c = mix(c, vec3(1.0, 0.97, 0.9), white);
	COLOR = vec4(c, 1.0);
}
"""


## Yunan menderes (meander) deseni çizen süs çizgisi
class Meander extends Control:
	var color := Color(0.96, 0.78, 0.38)

	func _init() -> void:
		custom_minimum_size = Vector2(360, 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var u := 18.0
		var x := 0.0
		draw_line(Vector2(0, 16), Vector2(size.x, 16), color, 2.0)
		while x + u <= size.x:
			var pts := PackedVector2Array([Vector2(x, 16), Vector2(x, 2), Vector2(x + 12, 2),
				Vector2(x + 12, 11), Vector2(x + 5, 11), Vector2(x + 5, 6), Vector2(x + 8, 6)])
			draw_polyline(pts, color, 2.0)
			x += u


var font: SystemFont
var root: Control
var post: ColorRect
var post_mat: ShaderMaterial
var hud: Control
var hp_fill: ColorRect
var hp_chip: ColorRect
var rage_fill: ColorRect
var rage_frame: Panel
var rage_label: Label
var weapon_label: Label
var souls_label: Label
var combo_label: Label
var combo_sub: Label
var prompt_panel: PanelContainer
var prompt_label: Label
var tutorial_label: Label
var toast_label: Label
var title_label: Label
var subtitle_label: Label
var boss_root: Control
var boss_name: Label
var boss_fill: ColorRect
var boss_chip: ColorRect
var lock_marker: Label
var fade_rect: ColorRect
var cine_root: ColorRect
var cine_label: Label
var cine_hint: Label
var menu_root: Control
var diff_root: Control
var pause_root: Control
var death_root: Control
var continue_btn: Button

var boss: Enemy = null
var _rage_v := 0.0
var _damage_v := 0.0
var _white_v := 0.0
var _hp_chip_k := 1.0
var _boss_chip_k := 1.0
var _combo_t := 99.0
var _combo_scale := 1.0
var _toast_t := 0.0
var _title_t := 99.0
var _tutorial_text := ""
var _fade_target := 0.0
var _fade_speed := 1.5
var _popups: Array = []
var _cine_pages: Array = []
var _cine_idx := 0
var _cine_acc := 0.0
var _cine_cb: Callable
var _cine_active := false
var _cine_last_chars := 0
var _last_ticks := 0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "serif"])
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 20
	th.set_stylebox("normal", "Button", _btn_style(Color(0.1, 0.07, 0.04, 0.95), GOLD_DIM))
	th.set_stylebox("hover", "Button", _btn_style(Color(0.3, 0.17, 0.05, 0.95), GOLD))
	th.set_stylebox("focus", "Button", _btn_style(Color(0.3, 0.17, 0.05, 0.95), GOLD))
	th.set_stylebox("pressed", "Button", _btn_style(Color(0.45, 0.22, 0.05, 0.95), GOLD))
	th.set_stylebox("disabled", "Button", _btn_style(Color(0.08, 0.06, 0.05, 0.7), Color(0.3, 0.25, 0.2)))
	th.set_color("font_color", "Button", GOLD)
	th.set_color("font_hover_color", "Button", Color(1, 0.95, 0.85))
	th.set_color("font_focus_color", "Button", Color(1, 0.95, 0.85))
	th.set_color("font_disabled_color", "Button", Color(0.4, 0.35, 0.3))
	th.set_font_size("font_size", "Button", 24)

	root = Control.new()
	root.theme = th
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full(root)
	add_child(root)

	# Post-process: vignette + öfke filtresi + hasar/beyaz flaş
	post = ColorRect.new()
	_full(post)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = POST_SHADER
	post_mat = ShaderMaterial.new()
	post_mat.shader = sh
	post.material = post_mat
	root.add_child(post)

	_build_hud()
	_build_overlays()
	_build_menus()
	_last_ticks = Time.get_ticks_msec()


# --- Yardımcılar ------------------------------------------------------------------
func _full(c: Control) -> void:
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


func _place(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, orr: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(2)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _gold_box(bg: Color = Color(0.05, 0.035, 0.025, 0.93)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = GOLD
	s.set_border_width_all(3)
	s.set_corner_radius_all(3)
	s.content_margin_left = 40
	s.content_margin_right = 40
	s.content_margin_top = 28
	s.content_margin_bottom = 28
	s.shadow_color = Color(0, 0, 0, 0.6)
	s.shadow_size = 14
	return s


func _label(parent: Node, text: String, size: int, color: Color = GOLD, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _rect(parent: Node, color: Color, pos: Vector2, size: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.position = pos
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _frame(parent: Node, pos: Vector2, size: Vector2) -> Panel:
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.03, 0.02, 0.85)
	s.border_color = GOLD_DIM
	s.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", s)
	p.position = pos
	p.size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 52)
	b.pressed.connect(func():
		Audio.play("ui", -6.0)
		cb.call())
	b.focus_entered.connect(func(): Audio.play("tick", -8.0))
	parent.add_child(b)
	return b


## Ortalanmış altın çerçeveli menü paneli döndürür: {screen, box}
func _menu_screen(title: String, sub: String, bg: Color = Color(0, 0, 0, 0.0)) -> Dictionary:
	var scr := ColorRect.new()
	scr.color = bg
	_full(scr)
	scr.mouse_filter = Control.MOUSE_FILTER_STOP if bg.a > 0.0 else Control.MOUSE_FILTER_IGNORE
	root.add_child(scr)
	var cc := CenterContainer.new()
	_full(cc)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scr.add_child(cc)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _gold_box())
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)
	vb.add_child(Meander.new())
	if title != "":
		_label(vb, title, 54)
	if sub != "":
		_label(vb, sub, 26, Color(0.85, 0.3, 0.15))
	vb.add_child(Meander.new())
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	vb.add_child(sp)
	scr.visible = false
	return {"screen": scr, "box": vb}


# --- HUD --------------------------------------------------------------------------
func _build_hud() -> void:
	hud = Control.new()
	_full(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)

	# Sol üst: can (yeşil) ve öfke (kızıl) barları
	_frame(hud, Vector2(28, 26), Vector2(346, 26))
	hp_chip = _rect(hud, Color(0.95, 0.85, 0.6, 0.85), Vector2(31, 29), Vector2(340, 20))
	hp_fill = _rect(hud, Color(0.28, 0.72, 0.22), Vector2(31, 29), Vector2(340, 20))
	_label(hud, "CAN", 15, Color(0.9, 0.95, 0.85), HORIZONTAL_ALIGNMENT_LEFT).position = Vector2(38, 27)
	rage_frame = _frame(hud, Vector2(28, 58), Vector2(296, 18))
	rage_fill = _rect(hud, Color(0.85, 0.1, 0.04), Vector2(31, 61), Vector2(290, 12))
	weapon_label = _label(hud, "", 17, Color(0.95, 0.85, 0.65), HORIZONTAL_ALIGNMENT_LEFT)
	weapon_label.position = Vector2(32, 80)
	rage_label = _label(hud, "", 18, Color(1.0, 0.35, 0.2), HORIZONTAL_ALIGNMENT_LEFT)
	rage_label.position = Vector2(334, 53)

	# Sağ üst: ruh küresi sayısı
	souls_label = _label(hud, "◆ 0", 30, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(souls_label, 1, 0, 1, 0, -320, 20, -30, 64)

	# Sağ orta: kombo sayacı
	combo_label = _label(hud, "", 72, Color(1.0, 0.85, 0.45), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(combo_label, 1, 0.5, 1, 0.5, -330, -110, -40, -20)
	combo_label.pivot_offset = Vector2(250, 45)
	combo_sub = _label(hud, "", 22, Color(1.0, 0.55, 0.3), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(combo_sub, 1, 0.5, 1, 0.5, -330, -20, -40, 10)

	# Alt orta: etkileşim ipucu
	prompt_panel = PanelContainer.new()
	var ps := _btn_style(Color(0.05, 0.03, 0.02, 0.8), GOLD)
	prompt_panel.add_theme_stylebox_override("panel", ps)
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(prompt_panel)
	_place(prompt_panel, 0.5, 1, 0.5, 1, -220, -120, 220, -74)
	prompt_label = _label(prompt_panel, "", 24)
	prompt_panel.visible = false

	# Üst orta: öğretici ipucu ve bildirimler
	tutorial_label = _label(hud, "", 21, Color(0.95, 0.9, 0.8))
	_place(tutorial_label, 0, 1, 1, 1, 40, -60, -40, -24)
	toast_label = _label(hud, "", 26, GOLD)
	_place(toast_label, 0, 0, 1, 0, 40, 120, -40, 160)

	# Boss barı
	boss_root = Control.new()
	boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(boss_root, 0.5, 0, 0.5, 0, -380, 16, 380, 90)
	hud.add_child(boss_root)
	boss_name = _label(boss_root, "", 28, GOLD)
	boss_name.position = Vector2(0, 0)
	boss_name.size = Vector2(760, 34)
	_frame(boss_root, Vector2(0, 40), Vector2(760, 24))
	boss_chip = _rect(boss_root, Color(1.0, 0.9, 0.6, 0.8), Vector2(3, 43), Vector2(754, 18))
	boss_fill = _rect(boss_root, Color(0.75, 0.08, 0.04), Vector2(3, 43), Vector2(754, 18))
	boss_root.visible = false

	# Kilit işareti
	lock_marker = _label(hud, "◈", 36, Color(1.0, 0.35, 0.2))
	lock_marker.size = Vector2(40, 40)
	lock_marker.visible = false

	hud.visible = false


func _build_overlays() -> void:
	# Büyük başlık (bölüm / boss adı)
	title_label = _label(root, "", 76, GOLD)
	_place(title_label, 0, 0.5, 1, 0.5, 0, -150, 0, -60)
	subtitle_label = _label(root, "", 30, Color(0.95, 0.5, 0.3))
	_place(subtitle_label, 0, 0.5, 1, 0.5, 0, -60, 0, -20)
	title_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0

	fade_rect = ColorRect.new()
	fade_rect.color = Color(0, 0, 0, 0)
	_full(fade_rect)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)

	# Sinematik metin ekranı: siyah zemin, altın yazı
	cine_root = ColorRect.new()
	cine_root.color = Color(0, 0, 0, 1)
	_full(cine_root)
	cine_root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(cine_root)
	cine_label = _label(cine_root, "", 34, GOLD)
	cine_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(cine_label, 0.15, 0.3, 0.85, 0.7, 0, 0, 0, 0)
	cine_hint = _label(cine_root, "Enter ↵", 20, GOLD_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_place(cine_hint, 1, 1, 1, 1, -260, -70, -40, -30)
	cine_root.visible = false


func _build_menus() -> void:
	# Ana menü
	var m := _menu_screen("KÜLDEN DOĞAN", "Arkon'un Öfkesi")
	menu_root = m["screen"]
	var vb: VBoxContainer = m["box"]
	_button(vb, "Yeni Oyun", func(): _show_only(diff_root))
	continue_btn = _button(vb, "Devam Et", func(): Game.inst.continue_game())
	_button(vb, "Test Arenası", func(): Game.inst.start_test_arena())
	_button(vb, "Ayarlar", func(): show_settings(func(): _show_only(menu_root)))
	_button(vb, "Çıkış", func(): get_tree().quit())
	_label(vb, "WASD · Fare · Space · Sol/Sağ Tık · Q · E · R · F · Tab · Esc  ·  Gamepad desteklenir", 15, GOLD_DIM)
	_label(vb, "Sürüm " + Updater.VERSION, 14, GOLD_DIM)

	# Zorluk seçimi
	var d := _menu_screen("ZORLUK", "Sparta seni izliyor")
	diff_root = d["screen"]
	var dvb: VBoxContainer = d["box"]
	_button(dvb, "Kolay", func(): Game.inst.start_new_game(0))
	_button(dvb, "Normal", func(): Game.inst.start_new_game(1))
	_button(dvb, "Spartalı", func(): Game.inst.start_new_game(2))
	_button(dvb, "Geri", func(): _show_only(menu_root))

	# Duraklatma
	var p := _menu_screen("DURAKLATILDI", "", Color(0, 0, 0, 0.55))
	pause_root = p["screen"]
	var pvb: VBoxContainer = p["box"]
	_button(pvb, "Devam Et", func(): Game.inst.resume())
	_button(pvb, "Ayarlar", func(): show_settings(func(): _show_only(pause_root)))
	_button(pvb, "Son Sunaktan Başla", func(): Game.inst.restart_checkpoint())
	_button(pvb, "Ana Menü", func(): Game.inst.show_main_menu())

	# Ölüm ekranı
	var de := _menu_screen("Sparta seni bekliyor...", "Arkon düştü", Color(0.15, 0.0, 0.0, 0.6))
	death_root = de["screen"]
	var devb: VBoxContainer = de["box"]
	_button(devb, "Tekrar Dene", func(): Game.inst.restart_checkpoint())
	_button(devb, "Ana Menü", func(): Game.inst.show_main_menu())

	_build_skills()
	_build_shop()
	_build_settings()


# --- Yetenek ağacı ---------------------------------------------------------------
const SKILLS := [
	["sword", "Kılıç Ustalığı", 5, "Her seviye +%10 hasar. 3. seviye: 4. kombo vuruşu (dönen kılıç darbesi)."],
	["chain", "Zincir Sanatı", 3, "Her seviye ağır saldırı menzili +0.7 m. 2. seviye: Alev Girdabı (E basılıyken Sağ Tık)."],
	["body", "Savaşçı Bedeni", 3, "Her seviye +15 maksimum can ve daha dayanıklı blok."],
	["rage", "Tanrı Öfkesi", 3, "Her seviye Öfke Modu +1.5 sn ve %15 daha hızlı öfke dolumu."],
]
var skills_root: Control
var _skill_rows: Dictionary = {}
var _skill_souls: Label
var settings_root: Control
var _settings_back: Callable


func skill_cost(lvl: int) -> int:
	return 200 * (lvl + 1)


func _build_skills() -> void:
	var s := _menu_screen("YETENEKLER", "Ruh kürelerini güce dönüştür", Color(0, 0, 0, 0.6))
	skills_root = s["screen"]
	var vb: VBoxContainer = s["box"]
	_skill_souls = _label(vb, "", 26, GOLD)
	for sk in SKILLS:
		var key: String = sk[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		vb.add_child(row)
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(560, 0)
		row.add_child(info)
		var name_l := _label(info, "", 26, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		var desc := _label(info, str(sk[3]), 16, Color(0.85, 0.8, 0.7), HORIZONTAL_ALIGNMENT_LEFT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(560, 0)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(240, 52)
		btn.pressed.connect(func(): _buy_skill(key))
		row.add_child(btn)
		_skill_rows[key] = {"name": name_l, "btn": btn, "max": int(sk[2]), "title": str(sk[1])}
	_button(vb, "Hermes'in Tüccarı (Mağaza)", func(): show_shop())
	_button(vb, "Kapat", func(): Game.inst.resume())


# --- Mağaza (Hermes'in Tüccarı) ----------------------------------------------------------
var shop_root: Control
var _shop_souls: Label
var _shop_rows: Dictionary = {}


func _build_shop() -> void:
	var s := _menu_screen("HERMES'İN TÜCCARI", "Ruh kürelerinle alışveriş yap", Color(0, 0, 0, 0.6))
	shop_root = s["screen"]
	var vb: VBoxContainer = s["box"]
	_shop_souls = _label(vb, "", 26, GOLD)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var last_kind := ""
	var headers := {"potion": "— İKSİRLER —", "charm": "— TILSIMLAR —", "relic": "— KALINTILAR —", "cosmetic": "— GÖRÜNÜM —"}
	for it in Shop.ITEMS:
		var kind: String = it["kind"]
		if kind != last_kind:
			last_kind = kind
			_label(list, str(headers[kind]), 20, Color(0.85, 0.35, 0.15))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		list.add_child(row)
		var info := VBoxContainer.new()
		info.custom_minimum_size = Vector2(560, 0)
		row.add_child(info)
		var nm := _label(info, "", 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		var desc := _label(info, str(it["desc"]), 15, Color(0.85, 0.8, 0.7), HORIZONTAL_ALIGNMENT_LEFT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(560, 0)
		if kind == "cosmetic":
			var sw := ColorRect.new()
			sw.color = it["color"]
			sw.custom_minimum_size = Vector2(28, 28)
			row.add_child(sw)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(230, 48)
		var id: String = it["id"]
		btn.pressed.connect(func(): _shop_action(id))
		row.add_child(btn)
		_shop_rows[id] = {"name": nm, "btn": btn}
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	var back := _button(hb, "Yeteneklere Dön", func(): show_skills())
	back.custom_minimum_size = Vector2(260, 52)
	var close := _button(hb, "Kapat", func(): Game.inst.resume())
	close.custom_minimum_size = Vector2(260, 52)


func show_shop() -> void:
	_refresh_shop()
	_show_only(shop_root)


func _refresh_shop() -> void:
	_shop_souls.text = "◆ %d ruh küresi" % Game.inst.souls
	for it in Shop.ITEMS:
		var id: String = it["id"]
		var r: Dictionary = _shop_rows[id]
		var btn: Button = r["btn"]
		var title: String = it["name"]
		var price: int = it["price"]
		match str(it["kind"]):
			"potion":
				title += "   (%d / %d)" % [Shop.potions(id), int(it["max"])]
			"relic":
				title += "   (%d / 3)" % int(SaveManager.data.get(id, 0))
		(r["name"] as Label).text = title
		if str(it["kind"]) == "cosmetic" and Shop.owns(id):
			var on := Shop.equipped(str(it["slot"])) == id
			btn.text = "Kuşanıldı" if on else "Kuşan"
			btn.disabled = on
			continue
		var why := Shop.block_reason(id)
		btn.text = "Satın Al (%d ◆)" % price if why == "" or why == "Yetersiz ruh" else why
		btn.disabled = why != ""


func _shop_action(id: String) -> void:
	var it := Shop.item(id)
	if str(it["kind"]) == "cosmetic" and Shop.owns(id):
		Shop.equip(id)
		Audio.play("ui", -4.0)
	elif Shop.buy(id):
		Audio.play("chest", -4.0)
		toast("%s satın alındı!" % it["name"], 2.0)
	_refresh_shop()


func show_skills() -> void:
	_refresh_skills()
	_show_only(skills_root)


func _refresh_skills() -> void:
	var souls := Game.inst.souls
	_skill_souls.text = "◆ %d ruh küresi" % souls
	for key in _skill_rows:
		var r: Dictionary = _skill_rows[key]
		var lvl := SaveManager.skill(key)
		var mx: int = r["max"]
		var dots := ""
		for i in mx:
			dots += "◆" if i < lvl else "◇"
		(r["name"] as Label).text = "%s   %s" % [r["title"], dots]
		var btn: Button = r["btn"]
		if lvl >= mx:
			btn.text = "Tamamlandı"
			btn.disabled = true
		else:
			var c := skill_cost(lvl)
			btn.text = "Yükselt (%d ◆)" % c
			btn.disabled = souls < c


func _buy_skill(key: String) -> void:
	var lvl := SaveManager.skill(key)
	var c := skill_cost(lvl)
	if Game.inst.souls < c:
		return
	Game.inst.souls -= c
	SaveManager.set_skill(key, lvl + 1)
	SaveManager.data["souls"] = Game.inst.souls
	if Game.inst.current_level != "test":
		SaveManager.save_game()
	if Game.inst.player != null:
		Game.inst.player.apply_skills()
	Audio.play("altar", -4.0, 1.2)
	_refresh_skills()
	toast("%s yükseltildi!" % _skill_rows[key]["title"], 2.0)


# --- Ayarlar ------------------------------------------------------------------------
func _slider(parent: Node, title: String, minv: float, maxv: float, val: float, cb: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	var l := _label(row, title, 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(260, 40)
	var s := HSlider.new()
	s.min_value = minv
	s.max_value = maxv
	s.step = 0.05
	s.value = val
	s.custom_minimum_size = Vector2(320, 40)
	s.value_changed.connect(cb)
	row.add_child(s)


func _build_settings() -> void:
	var s := _menu_screen("AYARLAR", "", Color(0, 0, 0, 0.6))
	settings_root = s["screen"]
	var vb: VBoxContainer = s["box"]
	var st := SaveManager.settings
	_slider(vb, "Ana Ses", 0.0, 1.0, float(st["master"]), func(v: float): _set_setting("master", v))
	_slider(vb, "Müzik", 0.0, 1.0, float(st["music"]), func(v: float): _set_setting("music", v))
	_slider(vb, "Fare Hassasiyeti", 0.2, 3.0, float(st["sens"]), func(v: float): _set_setting("sens", v))
	var inv := CheckButton.new()
	inv.text = "Kamerayı Ters Çevir (Y ekseni)"
	inv.button_pressed = bool(st["invert"])
	inv.add_theme_color_override("font_color", GOLD)
	inv.add_theme_font_size_override("font_size", 22)
	inv.toggled.connect(func(on: bool): _set_setting("invert", on))
	vb.add_child(inv)
	var row := HBoxContainer.new()
	vb.add_child(row)
	var ql := _label(row, "Grafik Kalitesi", 22, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	ql.custom_minimum_size = Vector2(260, 40)
	var opt := OptionButton.new()
	for n in ["Düşük", "Orta", "Yüksek"]:
		opt.add_item(n)
	opt.select(int(st["quality"]))
	opt.custom_minimum_size = Vector2(320, 44)
	opt.item_selected.connect(func(i: int): _set_setting("quality", i))
	row.add_child(opt)
	_label(vb, "Düşük: gölge yok, az partikül, düşük çözünürlük  ·  Yüksek: tam kalite", 15, GOLD_DIM)
	_button(vb, "Geri", func():
		SaveManager.save_settings()
		if _settings_back.is_valid():
			_settings_back.call())


func _set_setting(key: String, v: Variant) -> void:
	SaveManager.settings[key] = v
	Game.inst.apply_settings()


func show_settings(back: Callable) -> void:
	_settings_back = back
	_show_only(settings_root)


func _show_only(c: Control) -> void:
	for s in [menu_root, diff_root, pause_root, death_root, skills_root, settings_root, shop_root]:
		s.visible = s == c
	if c != null:
		var b := _first_button(c)
		if b != null:
			b.grab_focus()


func _first_button(c: Node) -> Button:
	for ch in c.get_children():
		if ch is Button and not (ch as Button).disabled:
			return ch as Button
		var b := _first_button(ch)
		if b != null:
			return b
	return null


# --- Genel API ----------------------------------------------------------------------
func show_main_menu(has_save: bool) -> void:
	continue_btn.disabled = not has_save
	set_hud_visible(false)
	hide_boss_bar()
	_show_only(menu_root)


func show_pause() -> void:
	_show_only(pause_root)


func show_death() -> void:
	_show_only(death_root)


func hide_menus() -> void:
	_show_only(null)


func set_hud_visible(v: bool) -> void:
	hud.visible = v
	if not v:
		set_prompt("")
		_tutorial_text = ""
		tutorial_label.text = ""
		combo_label.text = ""
		combo_sub.text = ""


func set_prompt(text: String) -> void:
	prompt_panel.visible = text != ""
	prompt_label.text = text


func set_tutorial(text: String) -> void:
	_tutorial_text = text
	tutorial_label.text = text


func clear_tutorial(text: String) -> void:
	if _tutorial_text == text:
		_tutorial_text = ""
		tutorial_label.text = ""


func toast(text: String, dur: float = 3.0) -> void:
	toast_label.text = text
	_toast_t = dur


func show_title(t: String, sub: String = "") -> void:
	title_label.text = t
	subtitle_label.text = sub
	_title_t = 0.0


func set_combo(n: int, mult: float) -> void:
	if n <= 1:
		combo_label.text = ""
		combo_sub.text = ""
		_combo_t = 99.0
		return
	combo_label.text = str(n)
	combo_sub.text = "VURUŞ" + ("   ×%.1f RUH" % mult if mult > 1.0 else "")
	_combo_t = 0.0
	_combo_scale = 1.35 if n in [10, 25, 50] else 1.15


func show_boss_bar(b: Enemy) -> void:
	boss = b
	boss_name.text = b.display_name
	boss_root.visible = true
	_boss_chip_k = 1.0


func hide_boss_bar() -> void:
	boss = null
	boss_root.visible = false


func flash_damage() -> void:
	_damage_v = 1.0


func flash_white(a: float) -> void:
	_white_v = maxf(_white_v, a)


func fade_in(speed: float = 1.2) -> void:
	fade_rect.color.a = 1.0
	_fade_target = 0.0
	_fade_speed = speed


func fade_out(speed: float = 1.2) -> void:
	_fade_target = 1.0
	_fade_speed = speed


## Dünyadaki bir noktanın üstünde yukarı süzülen yazı
func popup(text: String, world_pos: Vector3, color: Color = GOLD) -> void:
	var l := _label(hud, text, 28, color)
	l.size = Vector2(400, 40)
	_popups.append({"label": l, "pos": world_pos, "t": 0.0})


## Bitiş jeneriği: siyah zeminde yukarı kayan altın yazı (Enter ile geçilir)
var _credits: Label
var _credits_active := false
var _credits_cb: Callable


func show_credits(text: String, cb: Callable) -> void:
	if _credits == null:
		_credits = _label(cine_root, "", 30, GOLD)
		_credits.anchor_left = 0.0
		_credits.anchor_right = 1.0
		_credits.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_credits.text = text
	_credits.visible = true
	_credits.position.y = get_viewport().get_visible_rect().size.y
	cine_label.text = ""
	cine_root.visible = true
	_credits_active = true
	_credits_cb = cb
	InputManager.clear_buffer()


func _update_credits(dt: float) -> void:
	if not _credits_active:
		return
	_credits.position.y -= dt * 55.0
	_credits.size.x = get_viewport().get_visible_rect().size.x
	var done := _credits.position.y + _credits.get_minimum_size().y < 0.0
	if done or InputManager.consume("confirm", 400):
		_credits_active = false
		_credits.visible = false
		cine_root.visible = false
		if _credits_cb.is_valid():
			_credits_cb.call()


func play_cinematic(pages: Array, cb: Callable) -> void:
	_cine_pages = pages
	_cine_idx = 0
	_cine_cb = cb
	_cine_active = true
	_cine_acc = 0.0
	_cine_last_chars = 0
	cine_label.text = str(pages[0])
	cine_label.visible_characters = 0
	cine_root.visible = true
	InputManager.clear_buffer()


# --- Her kare ------------------------------------------------------------------------
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _last_ticks) / 1000.0, 0.0, 0.1)
	_last_ticks = now
	var g := Game.inst
	if g == null:
		return
	_update_cinematic(dt)
	_update_credits(dt)

	# Ekran efektleri
	var p := g.player
	var rage_on := p != null and is_instance_valid(p) and p.rage_active
	_rage_v = move_toward(_rage_v, 1.0 if rage_on else 0.0, dt * 3.0)
	_damage_v = move_toward(_damage_v, 0.0, dt * 2.5)
	_white_v = move_toward(_white_v, 0.0, dt * 1.2)
	post_mat.set_shader_parameter("rage", _rage_v)
	post_mat.set_shader_parameter("damage", _damage_v)
	post_mat.set_shader_parameter("white", _white_v)
	fade_rect.color.a = move_toward(fade_rect.color.a, _fade_target, dt * _fade_speed)

	# Başlık
	_title_t += dt
	var ta := 0.0
	if _title_t < 4.0:
		ta = clampf(_title_t / 0.6, 0.0, 1.0) * clampf((4.0 - _title_t) / 0.8, 0.0, 1.0)
	title_label.modulate.a = ta
	subtitle_label.modulate.a = ta

	if not hud.visible:
		return
	if p != null and is_instance_valid(p):
		var hk := clampf(p.hp / p.max_hp, 0.0, 1.0)
		hp_fill.size.x = 340.0 * hk
		_hp_chip_k = move_toward(_hp_chip_k, hk, dt * 0.5) if _hp_chip_k > hk else hk
		hp_chip.size.x = 340.0 * _hp_chip_k
		hp_fill.color = Color(0.28, 0.72, 0.22) if hk > 0.3 else Color(0.8, 0.6, 0.1)
		var rk := clampf(p.rage / p.max_rage, 0.0, 1.0)
		rage_fill.size.x = 290.0 * rk
		var full := rk >= 0.999 and not p.rage_active
		var pulse := 0.5 + 0.5 * sin(now * 0.008)
		rage_fill.color = Color(0.85, 0.1, 0.04).lerp(Color(1.0, 0.5, 0.2), pulse if full else 0.0)
		rage_frame.modulate = Color(1.0 + pulse * 0.6, 1.0, 1.0) if full else Color.WHITE
		rage_label.text = "R - ÖFKE!" if full else ("ÖFKE MODU" if p.rage_active else "")
		var wt := "⚔ " + p.weapon_name()
		if g.spear_unlocked():
			wt += "   [V]"
		if p.weapon == "spear" and p.spear_thrown:
			wt += "  (mızrak dönüyor...)"
		wt += "      Ambrosia ×%d [H]   Öfke İksiri ×%d [G]" % [Shop.potions("heal"), Shop.potions("rage")]
		weapon_label.text = wt
	souls_label.text = "◆ %d" % g.souls

	# Kombo
	_combo_t += dt
	_combo_scale = lerpf(_combo_scale, 1.0, 1.0 - exp(-10.0 * dt))
	combo_label.scale = Vector2.ONE * _combo_scale
	var ca := clampf((3.0 - _combo_t) / 0.5, 0.0, 1.0)
	combo_label.modulate.a = ca
	combo_sub.modulate.a = ca

	# Bildirim
	_toast_t -= dt
	toast_label.modulate.a = clampf(_toast_t / 0.5, 0.0, 1.0)

	# Boss barı
	if boss != null and is_instance_valid(boss):
		var bk := clampf(boss.hp / boss.max_hp, 0.0, 1.0)
		boss_fill.size.x = 754.0 * bk
		_boss_chip_k = move_toward(_boss_chip_k, bk, dt * 0.3) if _boss_chip_k > bk else bk
		boss_chip.size.x = 754.0 * _boss_chip_k
		var b2 := boss as Boss
		if b2 != null and b2.phase == 2:
			boss_fill.color = Color(0.95, 0.25, 0.04)

	# Kilit işareti
	var cam := g.cam
	var lt := cam.lock_target
	if lt != null and is_instance_valid(lt) and not lt.dead:
		var wp := lt.global_position + Vector3.UP * (lt.height * 0.6)
		if not cam.cam.is_position_behind(wp):
			var sp := cam.cam.unproject_position(wp)
			lock_marker.position = sp - Vector2(20, 22)
			lock_marker.visible = true
			lock_marker.rotation = 0.0
			lock_marker.modulate.a = 0.75 + 0.25 * sin(now * 0.01)
		else:
			lock_marker.visible = false
	else:
		lock_marker.visible = false

	# Süzülen yazılar
	for i in range(_popups.size() - 1, -1, -1):
		var pp: Dictionary = _popups[i]
		pp["t"] = float(pp["t"]) + dt
		var l: Label = pp["label"]
		var t: float = pp["t"]
		var wpos: Vector3 = pp["pos"] + Vector3.UP * t * 0.8
		if t > 1.2 or cam.cam.is_position_behind(wpos):
			l.queue_free()
			_popups.remove_at(i)
			continue
		l.position = cam.cam.unproject_position(wpos) - l.size * 0.5
		l.modulate.a = clampf((1.2 - t) / 0.4, 0.0, 1.0)


func _update_cinematic(dt: float) -> void:
	if not _cine_active:
		return
	_cine_acc += dt
	var total := cine_label.get_total_character_count()
	var chars := int(_cine_acc / 0.038)
	if chars < total:
		cine_label.visible_characters = chars
		if chars - _cine_last_chars >= 2:
			_cine_last_chars = chars
			Audio.play("tick", -12.0, 1.0, 0.2)
	else:
		cine_label.visible_characters = -1
	cine_hint.modulate.a = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005) if chars >= total else 0.25
	if InputManager.consume("confirm", 400):
		if chars < total:
			_cine_acc = total * 0.038 + 0.01
		else:
			_cine_idx += 1
			if _cine_idx >= _cine_pages.size():
				_cine_active = false
				cine_root.visible = false
				if _cine_cb.is_valid():
					_cine_cb.call()
			else:
				cine_label.text = str(_cine_pages[_cine_idx])
				cine_label.visible_characters = 0
				_cine_acc = 0.0
				_cine_last_chars = 0
