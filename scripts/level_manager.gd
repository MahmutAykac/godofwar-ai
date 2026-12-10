class_name LevelManager
extends Node3D
## LevelManager: bölümleri tamamen kodla kurar (geometri, ışık ayarları, düşmanlar,
## sandıklar, sunaklar, arenalar, boss). Her bölüm için ayrı bir kurulum fonksiyonu vardır.
##   "menu" : ana menü arka planı (dönen kamera ile yıkık tapınak)
##   "test" : 1. Aşama test arenası
##   "1"    : BÖLÜM 1 — YANIK TAPINAK (+ DEV KİKLOP)

var root: Node3D
var level_id := ""
var title := ""
var subtitle := ""
var kill_y := -30.0
var music := "level1"
var ambient := "fire"
var env_cfg: Dictionary = {}
var spawns: Array = []
var boss: Boss = null
var arena_center := Vector3.ZERO
var mats: Dictionary = {}
var rng := RandomNumberGenerator.new()

var _ash: CPUParticles3D
var _embers: CPUParticles3D
var _test_wait := 0.0
var _boss_gate: LevelObjects.Gate


func load_level(id: String, checkpoint: int = 0) -> Dictionary:
	_clear()
	root = Node3D.new()
	root.name = "LevelRoot"
	add_child(root)
	level_id = id
	boss = null
	spawns = []
	title = ""
	subtitle = ""
	_make_materials()
	match id:
		"menu":
			_build_menu()
		"1":
			_build_level1()
		_:
			_build_test()
	Game.inst.apply_env(env_cfg)
	var cp := clampi(checkpoint, 0, spawns.size() - 1)
	return spawns[cp]


func _clear() -> void:
	if root != null and is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	root = null
	_ash = null
	_embers = null
	_boss_gate = null


func has_level(id: String) -> bool:
	return id in ["1", "test"]


func spawn_enemy(kind: String, pos: Vector3, yaw: float = 0.0) -> Enemy:
	var e: Enemy
	match kind:
		"cyclops":
			e = Cyclops.new()
		_:
			e = SkeletonSoldier.new()
	e.position = pos
	e.facing = yaw
	root.add_child(e)
	return e


func _process(_delta: float) -> void:
	var p := Game.inst.player if Game.inst != null else null
	var center := Vector3.ZERO
	if p != null and is_instance_valid(p):
		center = p.global_position
	if _ash != null:
		_ash.global_position = center + Vector3.UP * 12.0
	if _embers != null:
		_embers.global_position = center + Vector3.DOWN * 2.0


func _physics_process(dt: float) -> void:
	# Test arenasında düşmanlar bitince yeni grup gelir
	if level_id != "test" or Game.inst.state != Game.GS.PLAYING:
		return
	if get_tree().get_nodes_in_group("enemies").is_empty():
		_test_wait += dt
		if _test_wait > 3.0:
			_test_wait = 0.0
			for i in 3:
				var a := rng.randf() * TAU
				var e := spawn_enemy("soldier", Vector3(cos(a) * 9.0, 0.1, sin(a) * 9.0 - 6.0), 0.0)
				e.alert_now()
			Game.inst.ui.toast("Yeni iskelet grubu!")


# ======================================================================
#  MATERYALLER VE YARDIMCI KURUCULAR
# ======================================================================
func _make_materials() -> void:
	if not mats.is_empty():
		return
	mats["stone"] = Builder.surface_mat(Builder.noise_texture(Color(0.3, 0.28, 0.26), Color(0.52, 0.48, 0.44), 0.05, 3, 128, 18), 0.22)
	mats["floor"] = Builder.surface_mat(Builder.noise_texture(Color(0.2, 0.18, 0.17), Color(0.4, 0.37, 0.33), 0.04, 5, 128, 30), 0.15)
	mats["marble"] = Builder.surface_mat(Builder.noise_texture(Color(0.5, 0.47, 0.43), Color(0.75, 0.72, 0.66), 0.03, 8, 128, 8), 0.3, 0.6)
	mats["rock"] = Builder.surface_mat(Builder.noise_texture(Color(0.14, 0.12, 0.11), Color(0.3, 0.26, 0.23), 0.07, 9), 0.12)
	mats["dark"] = Builder.mat(Color(0.1, 0.08, 0.07), 0.95)
	mats["bronze"] = Builder.mat(Color(0.55, 0.35, 0.15), 0.35, 0.8)
	mats["lava"] = Builder.emissive(Color(1.0, 0.25, 0.03), 2.5, Color(0.4, 0.05, 0.0))
	mats["ember"] = Builder.emissive(Color(1.0, 0.35, 0.05), 1.2, Color(0.2, 0.08, 0.04))


func _floor(top_center: Vector3, sx: float, sz: float, m: Material = null, thick: float = 1.0) -> StaticBody3D:
	return Builder.static_box(root, top_center - Vector3(0, thick * 0.5, 0), Vector3(sx, thick, sz), m if m != null else mats["floor"])


func _wall(a: Vector3, b: Vector3, h: float = 4.5, thick: float = 1.0, ruined: bool = true) -> void:
	var d := b - a
	d.y = 0.0
	var length := d.length()
	if length < 0.01:
		return
	var c := (a + b) * 0.5 + Vector3.UP * h * 0.5
	var yaw := atan2(d.x, d.z)
	Builder.static_box(root, c, Vector3(thick, h, length), mats["stone"], Vector3(0, yaw, 0))
	if ruined:
		var n := int(length / 1.8)
		for i in n:
			if rng.randf() < 0.35:
				continue
			var p := a.lerp(b, (i + 0.5) / float(n))
			var bh := rng.randf_range(0.3, 1.3)
			Builder.box(root, Vector3(thick * 0.92, bh, rng.randf_range(0.8, 1.8)), mats["stone"],
				Vector3(p.x, a.y + h + bh * 0.5 - 0.1, p.z), Vector3(rng.randf_range(-0.12, 0.12), yaw, rng.randf_range(-0.1, 0.1)))


func _column(pos: Vector3, h: float = 6.0, broken: bool = false) -> void:
	var hh := h if not broken else h * rng.randf_range(0.25, 0.65)
	var sb := StaticBody3D.new()
	sb.position = pos
	root.add_child(sb)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.62
	sh.height = hh
	cs.shape = sh
	cs.position.y = hh * 0.5
	sb.add_child(cs)
	Builder.box(sb, Vector3(1.5, 0.35, 1.5), mats["marble"], Vector3(0, 0.17, 0))
	Builder.cyl(sb, 0.52, 0.6, hh, mats["marble"], Vector3(0, hh * 0.5, 0), Vector3.ZERO, 14)
	for i in 3:
		Builder.cyl(sb, 0.62, 0.62, 0.08, mats["marble"], Vector3(0, 0.5 + i * hh * 0.3, 0), Vector3.ZERO, 14)
	if not broken:
		Builder.box(sb, Vector3(1.4, 0.4, 1.4), mats["marble"], Vector3(0, hh + 0.2, 0))
		Builder.cyl(sb, 0.75, 0.5, 0.3, mats["marble"], Vector3(0, hh - 0.1, 0), Vector3.ZERO, 14)
	else:
		Builder.box(sb, Vector3(0.9, 0.5, 0.7), mats["marble"], Vector3(0.1, hh + 0.1, 0), Vector3(0.3, rng.randf() * 3.0, 0.4))
		Builder.box(sb, Vector3(0.5, 0.4, 0.6), mats["marble"], Vector3(0.9, 0.2, 0.3), Vector3(0.2, rng.randf() * 3.0, 0.5))


func _fallen_column(pos: Vector3, yaw: float, length: float = 5.0) -> void:
	Builder.static_cyl(root, pos + Vector3.UP * 0.55, 0.55, length, mats["marble"], Vector3(0, yaw, PI / 2.0), 14)
	var drum := Builder.static_cyl(root, pos + Vector3.UP * 0.5 + Vector3(cos(yaw), 0, -sin(yaw)) * (length * 0.5 + 1.0), 0.5, 1.1,
		mats["marble"], Vector3(rng.randf_range(-0.3, 0.3), yaw + 0.4, PI / 2.0), 14)
	drum.name = "drum"


func _rubble(center: Vector3, radius: float, n: int) -> void:
	for i in n:
		var a := rng.randf() * TAU
		var r := rng.randf() * radius
		var s := rng.randf_range(0.2, 0.7)
		Builder.box(root, Vector3(s, s * rng.randf_range(0.4, 0.9), s * rng.randf_range(0.6, 1.3)), mats["stone"],
			center + Vector3(cos(a) * r, s * 0.25, sin(a) * r), Vector3(rng.randf(), rng.randf() * 3.0, rng.randf()))


func _torch(pos: Vector3) -> void:
	var t := LevelObjects.Torch.new()
	t.position = pos
	root.add_child(t)


func _altar(pos: Vector3, index: int) -> void:
	var a := LevelObjects.Altar.new()
	a.index = index
	a.position = pos
	root.add_child(a)


func _chest(id: String, pos: Vector3, yaw: float, reward: String, amount: int = 150) -> void:
	var c := LevelObjects.Chest.new()
	c.chest_id = id
	c.reward = reward
	c.amount = amount
	c.position = pos
	c.rotation.y = yaw
	root.add_child(c)


func _gate(center: Vector3, size: Vector3, yaw: float = 0.0, start_open: bool = true) -> LevelObjects.Gate:
	var g := LevelObjects.Gate.new()
	g.size = size
	g.start_open = start_open
	g.position = center
	g.rotation.y = yaw
	root.add_child(g)
	return g


func _trigger(center: Vector3, size: Vector3, on_enter: Callable, on_exit: Callable = Callable(), once: bool = false) -> void:
	var t := LevelObjects.Trigger.new()
	t.size = size
	t.once = once
	t.on_enter = on_enter
	t.on_exit = on_exit
	t.position = center
	root.add_child(t)


func _hint(center: Vector3, size: Vector3, text: String) -> void:
	_trigger(center, size, func(): Game.inst.ui.set_tutorial(text), func(): Game.inst.ui.clear_tutorial(text))


func _platform(top_center: Vector3, sx: float, sz: float) -> void:
	_floor(top_center, sx, sz, mats["stone"], 1.2)
	Builder.cyl(root, sx * 0.45, 0.05, 3.5, mats["rock"], top_center + Vector3.DOWN * 2.9, Vector3.ZERO, 7)


func _add_ash(ash_color: Color, ember: bool) -> void:
	_ash = CPUParticles3D.new()
	_ash.amount = 450
	_ash.lifetime = 7.0
	_ash.preprocess = 7.0
	_ash.local_coords = false
	_ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ash.emission_box_extents = Vector3(24, 1, 24)
	_ash.direction = Vector3(0.3, -1, 0.1)
	_ash.spread = 25.0
	_ash.gravity = Vector3(0.3, -0.6, 0.0)
	_ash.initial_velocity_min = 0.4
	_ash.initial_velocity_max = 1.2
	_ash.scale_amount_min = 0.5
	_ash.scale_amount_max = 1.5
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = ash_color
	q.material = m
	_ash.mesh = q
	root.add_child(_ash)
	if ember:
		_embers = CPUParticles3D.new()
		_embers.amount = 80
		_embers.lifetime = 5.0
		_embers.preprocess = 5.0
		_embers.local_coords = false
		_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_embers.emission_box_extents = Vector3(20, 3, 20)
		_embers.direction = Vector3(0, 1, 0)
		_embers.spread = 30.0
		_embers.gravity = Vector3(0.4, 0.5, 0)
		_embers.initial_velocity_min = 0.3
		_embers.initial_velocity_max = 1.0
		var q2 := QuadMesh.new()
		q2.size = Vector2(0.05, 0.05)
		var m2 := StandardMaterial3D.new()
		m2.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m2.albedo_color = Color(4.0, 1.4, 0.25)
		q2.material = m2
		_embers.mesh = q2
		root.add_child(_embers)


func _fire_env() -> Dictionary:
	return {
		"sky_top": Color(0.08, 0.03, 0.03), "sky_horizon": Color(0.72, 0.27, 0.1), "ground": Color(0.05, 0.02, 0.02),
		"fog": Color(0.4, 0.16, 0.07), "fog_density": 0.017, "sun_color": Color(1.0, 0.56, 0.32), "sun_energy": 1.3,
		"sun_rot": Vector3(-32, 35, 0), "ambient": Color(0.55, 0.36, 0.28), "ambient_energy": 0.55,
	}


# ======================================================================
#  ANA MENÜ SAHNESİ
# ======================================================================
func _build_menu() -> void:
	rng.seed = 77
	music = "menu"
	ambient = "fire"
	env_cfg = _fire_env()
	env_cfg["fog_density"] = 0.012
	spawns = [{"pos": Vector3.ZERO, "yaw": 0.0}]
	_floor(Vector3.ZERO, 70, 70, mats["rock"])
	Builder.static_cyl(root, Vector3(0, 0.3, 0), 11.0, 0.6, mats["floor"], Vector3.ZERO, 32)
	Builder.static_cyl(root, Vector3(0, 0.75, 0), 9.5, 0.3, mats["marble"], Vector3.ZERO, 32)
	for i in 12:
		var a := i * TAU / 12.0
		_column(Vector3(cos(a) * 8.0, 0.9, sin(a) * 8.0), 7.5, i % 3 == 1)
	for i in 4:
		var a2 := i * TAU / 12.0 + 0.1
		Builder.box(root, Vector3(4.6, 0.8, 1.3), mats["marble"], Vector3(cos(a2 + 0.26) * 8.0, 9.2, sin(a2 + 0.26) * 8.0), Vector3(0, -a2 - 0.26 + PI / 2.0, 0))
	_altar(Vector3(0, 0.9, 0), 0)
	_fallen_column(Vector3(13, 0, 4), 0.7, 6.0)
	_fallen_column(Vector3(-12, 0, -6), -0.4, 5.0)
	_rubble(Vector3(0, 0, 0), 20.0, 40)
	for i in 6:
		var a3 := i * TAU / 6.0 + 0.3
		_torch(Vector3(cos(a3) * 12.5, 0, sin(a3) * 12.5))
	_add_ash(Color(0.35, 0.33, 0.31), true)


# ======================================================================
#  TEST ARENASI (1. Aşama)
# ======================================================================
func _build_test() -> void:
	rng.seed = 5
	title = "TEST ARENASI"
	subtitle = "Kontrolleri ve savaşı dene"
	music = "arena"
	ambient = "fire"
	kill_y = -20.0
	env_cfg = _fire_env()
	spawns = [{"pos": Vector3(0, 0.2, 12), "yaw": 0.0}]
	_floor(Vector3.ZERO, 60, 60)
	_wall(Vector3(-30, 0, -30), Vector3(30, 0, -30), 5.0)
	_wall(Vector3(-30, 0, 30), Vector3(30, 0, 30), 5.0)
	_wall(Vector3(-30, 0, -30), Vector3(-30, 0, 30), 5.0)
	_wall(Vector3(30, 0, -30), Vector3(30, 0, 30), 5.0)
	_altar(Vector3(-6, 0, 14), 0)
	# Zıplama denemesi için basamak platformlar
	_floor(Vector3(18, 1.0, 10), 4, 4, mats["stone"])
	_floor(Vector3(18, 2.2, 4), 4, 4, mats["stone"])
	_floor(Vector3(18, 3.6, -2), 4, 4, mats["stone"])
	_chest("test_chest", Vector3(18, 3.6, -2.5), 0.0, "souls", 100)
	for i in 6:
		var a := i * TAU / 6.0
		_column(Vector3(cos(a) * 20.0, 0, sin(a) * 20.0), 7.0, i % 2 == 0)
		_torch(Vector3(cos(a + 0.5) * 24.0, 0, sin(a + 0.5) * 24.0))
	_fallen_column(Vector3(-15, 0, -8), 0.5, 6.0)
	_rubble(Vector3.ZERO, 25.0, 30)
	for i in 3:
		spawn_enemy("soldier", Vector3(-4.0 + i * 4.0, 0.1, -6.0), PI)
	_hint(Vector3(0, 1.5, 10), Vector3(30, 3, 10), "WASD hareket · Shift koş · Space zıpla · Sol/Sağ tık saldırı · E blok · Q yuvarlan · Tab kilitlen · R öfke · F infaz")
	_add_ash(Color(0.35, 0.33, 0.31), true)


# ======================================================================
#  BÖLÜM 1: YANIK TAPINAK
# ======================================================================
func _build_level1() -> void:
	rng.seed = 1001
	title = "BÖLÜM I"
	subtitle = "Yanık Tapınak"
	music = "level1"
	ambient = "fire"
	kill_y = -16.0
	env_cfg = _fire_env()
	spawns = [
		{"pos": Vector3(0, 0.2, 14), "yaw": 0.0},
		{"pos": Vector3(2.5, 0.2, -58), "yaw": 0.0},
		{"pos": Vector3(0, 2.2, -77), "yaw": 0.0},
	]

	# ---------------- A: Giriş Avlusu (öğretici alan) ----------------
	_floor(Vector3(0, 0, 4), 30, 28)
	_wall(Vector3(-15, 0, 18), Vector3(15, 0, 18))
	_wall(Vector3(-15, 0, 18), Vector3(-15, 0, -10))
	_wall(Vector3(15, 0, 18), Vector3(15, 0, 6.5))
	_wall(Vector3(15, 0, 2.0), Vector3(15, 0, -10))
	_wall(Vector3(-15, 0, -10), Vector3(-3.5, 0, -10), 2.0)
	_wall(Vector3(3.5, 0, -10), Vector3(15, 0, -10), 2.0)
	# Tapınak sütun sıraları
	for z in [12.0, 6.0, 0.0, -6.0]:
		_column(Vector3(-7, 0, z), 6.5, z == 0.0)
		_column(Vector3(7, 0, z), 6.5, z == 6.0 or z == -6.0)
	Builder.static_box(root, Vector3(-7, 7.2, 9), Vector3(1.8, 0.9, 8.0), mats["marble"])
	Builder.box(root, Vector3(1.6, 0.8, 4.0), mats["marble"], Vector3(7, 2.0, 2.5), Vector3(0.2, 0.1, 1.2))
	_fallen_column(Vector3(-11, 0, 2), 0.4, 6.0)
	_fallen_column(Vector3(10, 0, -3), -0.6, 5.0)
	_rubble(Vector3(0, 0, 4), 13.0, 45)
	for p in [Vector3(-3.5, 0, 16), Vector3(3.5, 0, 16), Vector3(-12, 0, -8), Vector3(12, 0, -8), Vector3(-12, 0, 9), Vector3(12, 0, 13)]:
		_torch(p)
	_altar(Vector3(-4.5, 0, 12.5), 0)
	# Gizli geçit (doğu duvarı) → gizli sandık 1
	_fallen_column(Vector3(13.4, 0, 4.25), PI / 2.0, 3.0)
	_floor(Vector3(18.5, 0, 4.25), 7, 6)
	_wall(Vector3(22, 0, 1.25), Vector3(22, 0, 7.25), 3.5)
	_wall(Vector3(15, 0, 1.25), Vector3(22, 0, 1.25), 3.5)
	_wall(Vector3(15, 0, 7.25), Vector3(22, 0, 7.25), 3.5)
	_chest("l1_c1", Vector3(20, 0, 4.25), PI / 2.0, "gorgon", 120)
	# Öğretici ipuçları
	_hint(Vector3(0, 1.5, 13), Vector3(14, 3, 8), "WASD: Hareket   ·   Shift: Koş   ·   Fare: Kamera   ·   Space: Zıpla (havada tekrar: Çift Zıplama)")
	_hint(Vector3(0, 1.5, 5), Vector3(14, 3, 7), "Sol Tık: Hafif Saldırı (3'lü kombo)   ·   Sağ Tık: Ağır Zincir Saldırısı   ·   Tab / Orta Tık: Kilitlen")
	_hint(Vector3(0, 1.5, -3.5), Vector3(28, 3, 6), "E: Blok (tam zamanında: Mükemmel Savuşturma)   ·   Q: Yuvarlan   ·   Kombo içinde Sağ Tık: Havaya Kaldır")
	_hint(Vector3(0, 1.5, -8.5), Vector3(28, 3, 3), "Havada Sol Tık: Hava Kombosu  ·  Havada Ctrl: Yere Çakıl  ·  Sersemleyene F: İnfaz  ·  Öfke dolunca R")
	spawn_enemy("soldier", Vector3(-2, 0.1, -2), PI)
	spawn_enemy("soldier", Vector3(3, 0.1, -4), PI)
	spawn_enemy("soldier", Vector3(9, 0.1, -7), PI)

	# ---------------- B: Uçurum (platform bölümü) ----------------
	Builder.box(root, Vector3(80, 1, 40), mats["lava"], Vector3(0, -28, -22), Vector3.ZERO, false)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.3, 0.05)
	glow.omni_range = 30.0
	glow.light_energy = 2.0
	glow.position = Vector3(0, -15, -22)
	root.add_child(glow)
	Builder.box(root, Vector3(8, 30, 30), mats["rock"], Vector3(-19, -15, -22))
	Builder.box(root, Vector3(8, 30, 30), mats["rock"], Vector3(19, -15, -22))
	_platform(Vector3(0, 0, -13), 4.0, 4.0)
	_platform(Vector3(3.5, 0.8, -18.5), 3.5, 3.5)
	_platform(Vector3(-0.5, 1.6, -24), 3.5, 3.5)
	_platform(Vector3(2.5, 0.8, -29.5), 3.5, 3.5)
	# Çift zıplamayla ulaşılan yüksek kaya → gizli sandık 2
	_platform(Vector3(9.5, 3.4, -19), 3.0, 3.0)
	_chest("l1_c2", Vector3(9.8, 3.4, -19), PI / 2.0, "feather", 120)
	_hint(Vector3(3.5, 2.3, -18.5), Vector3(3.5, 3, 3.5), "Sağdaki yüksek kayaya ulaşmak için havada tekrar Space: Çift Zıplama")
	# Havada süzülen sütun parçaları (dekor)
	for i in 5:
		Builder.cyl(root, 0.5, 0.55, rng.randf_range(1.0, 2.5), mats["marble"],
			Vector3(rng.randf_range(-12, 12), rng.randf_range(-4, 4), rng.randf_range(-32, -14)),
			Vector3(rng.randf() * 3.0, rng.randf() * 3.0, rng.randf() * 3.0), 12)

	# ---------------- C: Yanık Avlu (arena savaşı) ----------------
	_floor(Vector3(0, 0, -48), 28, 30)
	_wall(Vector3(-14, 0, -33), Vector3(-3, 0, -33), 5.0)
	_wall(Vector3(3, 0, -33), Vector3(14, 0, -33), 5.0)
	_wall(Vector3(-14, 0, -63), Vector3(-3, 0, -63), 5.0)
	_wall(Vector3(3, 0, -63), Vector3(14, 0, -63), 5.0)
	_wall(Vector3(14, 0, -33), Vector3(14, 0, -63), 5.0)
	_wall(Vector3(-14, 0, -33), Vector3(-14, 0, -53.5), 5.0)
	_wall(Vector3(-14, 0, -56.5), Vector3(-14, 0, -63), 5.0)
	var south_gate := _gate(Vector3(0, 2.5, -33), Vector3(6.4, 5, 0.6))
	var north_gate := _gate(Vector3(0, 2.5, -63), Vector3(6.4, 5, 0.6))
	for c in [Vector3(-9, 0, -40), Vector3(9, 0, -40), Vector3(-9, 0, -56), Vector3(9, 0, -56)]:
		_column(c, 6.0, c.z < -50.0 and c.x < 0.0)
	for p2 in [Vector3(-12.5, 0, -36), Vector3(12.5, 0, -36), Vector3(-12.5, 0, -48), Vector3(12.5, 0, -48), Vector3(-5, 0, -61.5), Vector3(5, 0, -61.5)]:
		_torch(p2)
	_rubble(Vector3(0, 0, -48), 12.0, 30)
	# Gizli oyuk (batı duvarı) → gizli sandık 3
	_floor(Vector3(-17.5, 0, -55), 7, 5)
	_wall(Vector3(-21, 0, -52.5), Vector3(-21, 0, -57.5), 3.5)
	_wall(Vector3(-21, 0, -52.5), Vector3(-14, 0, -52.5), 3.5)
	_wall(Vector3(-21, 0, -57.5), Vector3(-14, 0, -57.5), 3.5)
	_rubble(Vector3(-12.5, 0, -55), 1.2, 8)
	_chest("l1_c3", Vector3(-19.2, 0, -55), -PI / 2.0, "souls", 300)
	var arena := LevelObjects.Arena.new()
	arena.arena_id = "l1_arena"
	arena.gates = [south_gate, north_gate]
	arena.music_after = "level1"
	arena.waves = [
		[["soldier", Vector3(-6, 0.1, -50), 0.0], ["soldier", Vector3(0, 0.1, -55), 0.0], ["soldier", Vector3(6, 0.1, -50), 0.0]],
		[["soldier", Vector3(-8, 0.1, -45), 0.0], ["soldier", Vector3(8, 0.1, -45), 0.0], ["soldier", Vector3(-4, 0.1, -58), 0.0], ["soldier", Vector3(4, 0.1, -58), 0.0]],
	]
	root.add_child(arena)
	_trigger(Vector3(0, 1.5, -41), Vector3(24, 3, 6), arena.start, Callable(), true)
	_altar(Vector3(5.5, 0, -60), 1)

	# ---------------- D: Yükselen yol ----------------
	_floor(Vector3(0, 0, -65.5), 8, 5)
	var ang := atan2(2.0, 8.0)
	var ramp_len := sqrt(64.0 + 4.0)
	var top_mid := Vector3(0, 1, -72)
	var normal := Vector3(0, cos(ang), sin(ang))
	Builder.static_box(root, top_mid - normal * 0.5, Vector3(8, 1, ramp_len + 0.2), mats["floor"], Vector3(ang, 0, 0))
	_floor(Vector3(0, 2, -78), 8, 4)
	_wall(Vector3(-4.5, 0, -63), Vector3(-4.5, 0, -80), 8.0)
	_wall(Vector3(4.5, 0, -63), Vector3(4.5, 0, -80), 8.0)
	_torch(Vector3(-3.4, 0, -66))
	_torch(Vector3(3.4, 0, -66))
	_torch(Vector3(-3.4, 2, -78.5))
	spawn_enemy("soldier", Vector3(-1.5, 0.1, -66.5), PI)
	spawn_enemy("soldier", Vector3(1.5, 0.1, -67), PI)
	_altar(Vector3(2.8, 2, -78.5), 2)

	# ---------------- E: Kiklop'un Arenası ----------------
	var bc := Vector3(0, 2, -100)
	arena_center = bc
	Builder.static_cyl(root, Vector3(0, 0, -100), 20.5, 4.0, mats["floor"], Vector3.ZERO, 40)
	for i in 24:
		var a := i * TAU / 24.0
		if i == 0:
			continue
		var h := rng.randf_range(6.0, 9.5)
		var c2 := bc + Vector3(sin(a) * 20.0, h * 0.5, cos(a) * 20.0)
		Builder.static_box(root, c2, Vector3(5.6, h, 1.6), mats["stone"], Vector3(0, a, 0))
	for i in 4:
		var a2 := PI / 4.0 + i * PI / 2.0
		_column(bc + Vector3(sin(a2) * 13.0, 0, cos(a2) * 13.0), 6.0, true)
	for i in 8:
		var a3 := i * TAU / 8.0 + PI / 8.0
		_torch(bc + Vector3(sin(a3) * 17.0, 0, cos(a3) * 17.0))
	_rubble(bc, 16.0, 30)
	_boss_gate = _gate(Vector3(0, 4.5, -80.6), Vector3(7.0, 5, 0.6))
	boss = spawn_enemy("cyclops", bc + Vector3(0, 0.1, -6), PI) as Boss
	_trigger(Vector3(0, 3.5, -85), Vector3(12, 4, 3), _on_boss_trigger, Callable(), true)

	_add_ash(Color(0.35, 0.33, 0.31), true)


func _on_boss_trigger() -> void:
	if boss == null or boss.dead:
		return
	if _boss_gate != null:
		_boss_gate.close()
	Game.inst.boss_intro(boss)
