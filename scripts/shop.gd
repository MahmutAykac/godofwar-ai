class_name Shop
extends RefCounted
## Shop: Hermes'in Tüccarı. Kayıt sunaklarında ruh küreleriyle alışveriş.
## Üç tür ürün:
##  - "potion"   : taşınabilir iksirler (sınırlı adet), H / G tuşlarıyla kullanılır
##  - "charm"    : kalıcı tılsımlar ve kalıntılar (bir kez alınır)
##  - "cosmetic" : pelerin ve alev renkleri (bir kez alınır, sonra kuşanılır)
## Kayıt: SaveManager.data["shop"] = {owned:[], potions:{heal,rage}, cape, flame}

const ITEMS := [
	{"id": "heal", "kind": "potion", "name": "Ambrosia", "price": 150, "max": 3,
		"desc": "Canın yarısını anında doldurur. Kullan: H (gamepad: D-pad aşağı). En fazla 3 taşınır."},
	{"id": "rage", "kind": "potion", "name": "Öfke İksiri", "price": 250, "max": 2,
		"desc": "Öfke barını anında doldurur. Kullan: G (gamepad: D-pad sol). En fazla 2 taşınır."},
	{"id": "sandals", "kind": "charm", "name": "Hermes'in Sandaletleri", "price": 800,
		"desc": "Kalıcı: hareket ve koşu hızı +%12."},
	{"id": "magnet", "kind": "charm", "name": "Mıknatıs Tılsımı", "price": 700,
		"desc": "Kalıcı: küreler iki kat uzaktan sana çekilir."},
	{"id": "ares_seal", "kind": "charm", "name": "Ares Mührü", "price": 1000,
		"desc": "Kalıcı: düşmanlardan +%25 ruh küresi."},
	{"id": "gorgon", "kind": "relic", "name": "Gorgon Gözü", "price": 600,
		"desc": "Bir Gorgon Gözü kalıntısı (3 tanesi = +25 can kapasitesi). Tekrar alınabilir."},
	{"id": "feather", "kind": "relic", "name": "Kor Tüyü", "price": 600,
		"desc": "Bir Kor Tüyü kalıntısı (3 tanesi = +25 öfke kapasitesi). Tekrar alınabilir."},
	{"id": "cape_red", "kind": "cosmetic", "slot": "cape", "name": "Pelerin: Sparta Kızılı", "price": 0,
		"color": Color(0.52, 0.03, 0.03), "desc": "Arkon'un ilk pelerini."},
	{"id": "cape_gold", "kind": "cosmetic", "slot": "cape", "name": "Pelerin: Olimpos Altını", "price": 300,
		"color": Color(0.75, 0.55, 0.12), "desc": "Tanrıların rengiyle alay et."},
	{"id": "cape_blue", "kind": "cosmetic", "slot": "cape", "name": "Pelerin: Gece Mavisi", "price": 300,
		"color": Color(0.06, 0.12, 0.38), "desc": "Yeraltı Nehri'nin karanlık suları."},
	{"id": "cape_black", "kind": "cosmetic", "slot": "cape", "name": "Pelerin: Kül Siyahı", "price": 300,
		"color": Color(0.06, 0.05, 0.05), "desc": "Yas tutan bir savaşçının pelerini."},
	{"id": "flame_orange", "kind": "cosmetic", "slot": "flame", "name": "Alev: Kor Turuncusu", "price": 0,
		"color": Color(1.0, 0.42, 0.08), "desc": "Kor Zincirleri'nin doğal ateşi."},
	{"id": "flame_blue", "kind": "cosmetic", "slot": "flame", "name": "Alev: Zeus Mavisi", "price": 450,
		"color": Color(0.25, 0.55, 1.0), "desc": "Şimşeğin soğuk alevi."},
	{"id": "flame_green", "kind": "cosmetic", "slot": "flame", "name": "Alev: Ruh Yeşili", "price": 450,
		"color": Color(0.3, 1.0, 0.45), "desc": "Ölüler Kraliçesi'nden kalan lanetli ateş."},
	{"id": "flame_purple", "kind": "cosmetic", "slot": "flame", "name": "Alev: Gölge Moru", "price": 450,
		"color": Color(0.7, 0.25, 1.0), "desc": "Gölge Ruhlarının karanlık parıltısı."},
]


static func item(id: String) -> Dictionary:
	for it in ITEMS:
		if it["id"] == id:
			return it
	return {}


static func state() -> Dictionary:
	var d := SaveManager.data
	if not (d.get("shop") is Dictionary):
		d["shop"] = {}
	var s: Dictionary = d["shop"]
	if not (s.get("owned") is Array):
		s["owned"] = []
	if not (s.get("potions") is Dictionary):
		s["potions"] = {"heal": 0, "rage": 0}
	if not s.has("cape"):
		s["cape"] = "cape_red"
	if not s.has("flame"):
		s["flame"] = "flame_orange"
	return s


static func owns(id: String) -> bool:
	var it := item(id)
	if it.get("price", 1) == 0:
		return true
	return (state()["owned"] as Array).has(id)


static func potions(id: String) -> int:
	return int((state()["potions"] as Dictionary).get(id, 0))


static func equipped(slot: String) -> String:
	return str(state()[slot])


static func equipped_color(slot: String) -> Color:
	return item(equipped(slot)).get("color", Color.WHITE)


## Satın alınabilir mi? ("" = evet, değilse sebep)
static func block_reason(id: String) -> String:
	var it := item(id)
	match str(it["kind"]):
		"potion":
			if potions(id) >= int(it["max"]):
				return "Dolu"
		"charm", "cosmetic":
			if owns(id):
				return "Sahipsin"
	if Game.inst.souls < int(it["price"]):
		return "Yetersiz ruh"
	return ""


static func buy(id: String) -> bool:
	if block_reason(id) != "":
		return false
	var it := item(id)
	var g := Game.inst
	g.souls -= int(it["price"])
	var s := state()
	match str(it["kind"]):
		"potion":
			s["potions"][id] = potions(id) + 1
		"relic":
			g.collect_relic(id)
		"cosmetic":
			(s["owned"] as Array).append(id)
			equip(id)
		_:
			(s["owned"] as Array).append(id)
	_save()
	if g.player != null:
		g.player.apply_shop()
	return true


static func equip(id: String) -> void:
	var it := item(id)
	if not owns(id) or str(it.get("kind", "")) != "cosmetic":
		return
	state()[str(it["slot"])] = id
	_save()
	if Game.inst.player != null:
		Game.inst.player.apply_shop()


static func use_potion(id: String) -> bool:
	if potions(id) <= 0:
		return false
	state()["potions"][id] = potions(id) - 1
	_save()
	return true


static func _save() -> void:
	SaveManager.data["souls"] = Game.inst.souls
	if Game.inst.current_level != "test":
		SaveManager.save_game()
