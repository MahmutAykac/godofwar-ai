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

# 3. Aşama: su seviyesi (Kraliçe arenası), sal, çöken köprü, parçalanan arena, şimşek
var water_y := 0.0
var water_target := 0.0
var _water_mesh: MeshInstance3D
var _water_dmg_t := 0.0
var _raft: LevelProps.Raft
var _cbridge: LevelProps.CollapseBridge
var _bridge: LevelProps.LowerBridge
var _wisps: Array = []
var _tiles: Array = []
var _tile_fall: Array = []
var _lightning_t := 5.0
var _wail_t := 6.0
var _time := 0.0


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
	water_y = 0.0
	water_target = 0.0
	_water_mesh = null
	_raft = null
	_cbridge = null
	_wisps.clear()
	_tiles.clear()
	_lightning_t = 5.0
	match id:
		"menu":
			_build_menu()
		"1":
			_build_level1()
		"2":
			_build_level2()
		"3":
			_build_level3()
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
	return id in ["1", "2", "3", "test"]


func spawn_enemy(kind: String, pos: Vector3, yaw: float = 0.0) -> Enemy:
	var e: Enemy
	match kind:
		"cyclops":
			e = Cyclops.new()
		"queen":
			e = DeadQueen.new()
		"wargod":
			e = WarGod.new()
		"archer":
			e = SkeletonArcher.new()
		"harpy":
			e = Harpy.new()
		"minotaur":
			e = Minotaur.new()
		"shadow":
			e = ShadowSpirit.new()
		"guardian":
			e = BronzeGuardian.new()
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
	_time += dt
	_update_water(dt)
	_update_tiles(dt)
	_update_ambience(dt)
	# Test arenasında düşmanlar bitince yeni (karışık) grup gelir
	if level_id != "test" or Game.inst.state != Game.GS.PLAYING:
		return
	if get_tree().get_nodes_in_group("enemies").is_empty():
		_test_wait += dt
		if _test_wait > 3.0:
			_test_wait = 0.0
			var kinds := ["soldier", "soldier", "archer", "harpy", "minotaur", "shadow", "guardian"]
			for i in 3:
				var a := rng.randf() * TAU
				var k: String = kinds[rng.randi() % kinds.size()]
				var e := spawn_enemy(k, Vector3(cos(a) * 9.0, 0.1, sin(a) * 9.0 - 6.0), 0.0)
				e.alert_now()
			Game.inst.ui.toast("Yeni düşman grubu!")


# --- Su (Ölüler Kraliçesi arenası 2. aşama) -------------------------------------------
func water_level() -> float:
	return water_y


func set_water_target(h: float) -> void:
	water_target = h
	if h > 0.0:
		Game.inst.ui.toast("Zehirli su yükseliyor — platformlara çık!", 3.5)
		Audio.play("splash", 0.0, 0.6)


func _update_water(dt: float) -> void:
	if _water_mesh == null:
		return
	water_y = move_toward(water_y, water_target, dt * 0.25)
	_water_mesh.position.y = arena_center.y + water_y - 0.05
	_water_mesh.visible = water_y > 0.02
	var p := Game.inst.player
	if p == null or p.is_dead() or water_y < 0.1:
		return
	var flat := Vector2(p.global_position.x - arena_center.x, p.global_position.z - arena_center.z).length()
	if flat < 19.0 and p.global_position.y < arena_center.y + water_y - 0.15:
		p.hp -= 12.0 * dt * Game.inst.enemy_damage_mult()
		_water_dmg_t -= dt
		if _water_dmg_t <= 0.0:
			_water_dmg_t = 0.6
			Game.inst.ui.flash_damage()
			Game.inst.fx.burst(p.global_position + Vector3.UP * 0.3, 6, Color(0.4, 2.5, 0.8), 2.0, 0.5, 0.08, -1.0)
		if p.hp <= 0.0:
			p.die()


# --- Parçalanan arena (Savaş Tanrısı 2. aşama) ---------------------------------------------
func break_arena() -> void:
	for i in _tiles.size():
		_tile_fall[i] = -rng.randf_range(0.05, 2.5)
	Audio.play("crumble", 3.0, 0.7)
	Game.inst.cam.add_trauma(0.6)
	Game.inst.ui.toast("Arena gökyüzünde parçalanıyor!", 3.0)


func _update_tiles(dt: float) -> void:
	for i in _tiles.size():
		var f: float = _tile_fall[i]
		if f == 0.0:
			continue
		f += dt
		_tile_fall[i] = f
		if f <= 0.0:
			continue
		var t: StaticBody3D = _tiles[i]
		if f < dt * 1.5:
			Audio.play("crumble", -4.0, rng.randf_range(0.7, 1.1))
			Game.inst.fx.dust(t.global_position, 14, 3.0, Color(0.9, 0.86, 0.78), 4.0)
		t.position.y -= 14.0 * f * dt
		t.rotation.x += dt * 0.4
		if f > 0.2:
			t.collision_layer = 0
		if f > 4.0:
			t.visible = false
			_tile_fall[i] = 0.0


# --- Ortam: ruh ışıkları, çığlıklar, şimşekler ---------------------------------------
func _update_ambience(dt: float) -> void:
	for i in _wisps.size():
		var w: Node3D = _wisps[i]
		var base: Vector3 = w.get_meta("base")
		w.position = base + Vector3(sin(_time * 0.5 + i) * 2.0, sin(_time * 0.8 + i * 2.0) * 0.8, cos(_time * 0.4 + i) * 2.0)
	if level_id == "2":
		_wail_t -= dt
		if _wail_t <= 0.0:
			_wail_t = rng.randf_range(6.0, 13.0)
			Audio.play("wail", -14.0, rng.randf_range(0.8, 1.2))
	if level_id == "3":
		_lightning_t -= dt
		if _lightning_t <= 0.0:
			_lightning_t = rng.randf_range(4.0, 9.0)
			_ambient_lightning()


func _ambient_lightning() -> void:
	var p := Game.inst.player
	var c := p.global_position if p != null else Vector3.ZERO
	var a := rng.randf() * TAU
	var pos := c + Vector3(cos(a) * 45.0, -10.0, sin(a) * 45.0)
	var bolt := Builder.pivot(root, pos)
	var m := Builder.emissive(Color(0.8, 0.85, 1.0), 10.0, Color(1, 1, 1))
	var q := Vector3.ZERO
	for i in 12:
		var nxt := q + Vector3(rng.randf_range(-3, 3), 6.0, rng.randf_range(-3, 3))
		var seg := Builder.box(bolt, Vector3(0.4, 0.4, q.distance_to(nxt)), m, (q + nxt) * 0.5, Vector3.ZERO, false)
		seg.look_at_from_position(pos + (q + nxt) * 0.5, pos + nxt, Vector3.RIGHT)
		q = nxt
	Game.inst.ui.flash_white(0.12)
	Game.inst.sun.light_energy *= 2.5
	Audio.play("thunder", -6.0, rng.randf_range(0.7, 1.0))
	get_tree().create_timer(0.18, true, false, true).timeout.connect(func():
		if is_instance_valid(bolt):
			bolt.queue_free()
		Game.inst.sun.light_energy = float(env_cfg.get("sun_energy", 1.2)))


## Oyuncu düşünce özel yeniden doğma noktası (sal / çöken köprü); yoksa null
func respawn_override() -> Variant:
	if _raft != null and is_instance_valid(_raft) and _raft.running:
		return _raft.respawn_point()
	if _cbridge != null and is_instance_valid(_cbridge) and _cbridge.running and not _cbridge.done:
		_cbridge.reset()
		return _cbridge.start_pos()
	return null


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


# ======================================================================
#  BÖLÜM 2: YERALTI NEHRİ
# ======================================================================
func _cave_env() -> Dictionary:
	return {
		"sky_top": Color(0.01, 0.03, 0.02), "sky_horizon": Color(0.05, 0.16, 0.1), "ground": Color(0.01, 0.02, 0.01),
		"fog": Color(0.08, 0.25, 0.14), "fog_density": 0.03, "sun_color": Color(0.45, 0.9, 0.6), "sun_energy": 0.35,
		"sun_rot": Vector3(-70, 20, 0), "ambient": Color(0.25, 0.5, 0.35), "ambient_energy": 0.55,
	}


func _wisp(pos: Vector3, with_light: bool) -> void:
	var w := Builder.pivot(root, pos)
	w.set_meta("base", pos)
	Builder.sphere(w, 0.18, Builder.emissive(Color(0.4, 1.0, 0.7), 6.0), Vector3.ZERO, Vector3.ONE, 8, false)
	Builder.sphere(w, 0.45, Builder.additive(Color(0.3, 1.0, 0.6, 0.15)), Vector3.ZERO, Vector3.ONE, 8, false)
	if with_light:
		var li := OmniLight3D.new()
		li.light_color = Color(0.4, 1.0, 0.65)
		li.omni_range = 10.0
		li.light_energy = 1.6
		w.add_child(li)
	_wisps.append(w)


func _poison_water(center: Vector3, sx: float, sz: float) -> void:
	Builder.box(root, Vector3(sx, 0.2, sz), Builder.emissive(Color(0.2, 0.9, 0.35), 1.4, Color(0.05, 0.3, 0.12)),
		center, Vector3.ZERO, false)


func _stalactites(center: Vector3, radius: float, n: int, top_y: float) -> void:
	for i in n:
		var a := rng.randf() * TAU
		var r := rng.randf() * radius
		var h := rng.randf_range(1.5, 4.5)
		Builder.cyl(root, rng.randf_range(0.3, 0.8), 0.02, h, mats["rock"], center + Vector3(cos(a) * r, top_y - h * 0.5, sin(a) * r), Vector3.ZERO, 6)


func _rock_wall(a: Vector3, b: Vector3, h: float = 14.0, thick: float = 3.0) -> void:
	var d := b - a
	d.y = 0.0
	var c := (a + b) * 0.5 + Vector3.UP * h * 0.5
	Builder.static_box(root, c, Vector3(thick, h, d.length()), mats["rock"], Vector3(0, atan2(d.x, d.z), 0))


func _build_level2() -> void:
	rng.seed = 2002
	title = "BÖLÜM II"
	subtitle = "Yeraltı Nehri"
	music = "level2"
	ambient = "cave"
	kill_y = -1.4
	env_cfg = _cave_env()
	spawns = [
		{"pos": Vector3(0, 0.2, 9), "yaw": 0.0},
		{"pos": Vector3(2.5, 0.2, -97), "yaw": 0.0},
		{"pos": Vector3(0, 0.2, -108), "yaw": 0.0},
	]
	var cave_floor: Material = mats["rock"]
	# Tavan ve genel zehirli su
	Builder.box(root, Vector3(90, 2, 190), mats["rock"], Vector3(0, 17, -70), Vector3.ZERO, false)
	_poison_water(Vector3(0, -0.6, -70), 90, 190)

	# ---------------- A: İniş Mağarası ----------------
	_floor(Vector3(0, 0, 0), 24, 24, cave_floor)
	_rock_wall(Vector3(-12, 0, 12), Vector3(12, 0, 12))
	_rock_wall(Vector3(-12, 0, 12), Vector3(-12, 0, -12))
	_rock_wall(Vector3(12, 0, 12), Vector3(12, 0, -12))
	_rock_wall(Vector3(-12, 0, -12), Vector3(-3, 0, -12), 14.0)
	_rock_wall(Vector3(3, 0, -12), Vector3(12, 0, -12), 14.0)
	_stalactites(Vector3(0, 0, 0), 11.0, 14, 16.0)
	_altar(Vector3(-5, 0, 9), 0)
	_floor(Vector3(8, 2.5, -8), 4, 4, mats["stone"], 2.5)
	Builder.static_box(root, Vector3(-9, 2.5, -6), Vector3(2, 5, 3), mats["rock"])
	_chest("l2_c1", Vector3(-10.2, 0, -9.5), PI / 2.0, "gorgon", 150)
	spawn_enemy("soldier", Vector3(-3, 0.1, -4), PI)
	spawn_enemy("soldier", Vector3(3, 0.1, -5), PI)
	spawn_enemy("archer", Vector3(8, 2.6, -8), PI)
	_hint(Vector3(0, 1.5, 5), Vector3(20, 3, 8), "Okçular uzaktan ok atar ve yaklaşınca kaçar. Okları E ile bloklayabilirsin.")
	for p in [Vector3(-8, 4, 4), Vector3(6, 5, -2), Vector3(0, 6, -9)]:
		_wisp(p, true)

	# ---------------- B: Nehir ve sal ----------------
	_floor(Vector3(0, 0, -14), 6, 4, Builder.mat(Color(0.3, 0.2, 0.12), 0.9))
	_rock_wall(Vector3(-7.5, 0, -12), Vector3(-7.5, 0, -64), 16.0)
	_rock_wall(Vector3(7.5, 0, -12), Vector3(7.5, 0, -64), 16.0)
	_stalactites(Vector3(0, 0, -38), 6.0, 20, 16.0)
	_raft = LevelProps.Raft.new()
	_raft.position = Vector3(0, -0.35, -18.5)
	_raft.points = [Vector3(0, -0.35, -18.5), Vector3(2, -0.35, -30), Vector3(-2, -0.35, -42), Vector3(0, -0.35, -52), Vector3(0, -0.35, -61.5)]
	_raft.on_point = _on_raft_point
	root.add_child(_raft)
	_hint(Vector3(0, 1.5, -15), Vector3(6, 3, 3), "Sala bin. Harpiyaları ağır saldırı (zincir) ile yere çek!")
	for i in 5:
		_wisp(Vector3(rng.randf_range(-5, 5), rng.randf_range(2, 6), -20.0 - i * 9.0), i % 2 == 0)

	# ---------------- C: Bulmaca Salonu (3 kaldıraç → köprü) ----------------
	_floor(Vector3(0, 0, -70), 30, 12, cave_floor)
	_floor(Vector3(0, 0, -96), 30, 12, cave_floor)
	_rock_wall(Vector3(-15, 0, -64), Vector3(-15, 0, -102), 16.0)
	_rock_wall(Vector3(15, 0, -64), Vector3(15, 0, -102), 16.0)
	_rock_wall(Vector3(-15, 0, -64), Vector3(-6, 0, -64), 16.0)
	_rock_wall(Vector3(6, 0, -64), Vector3(15, 0, -64), 16.0)
	_stalactites(Vector3(0, 0, -83), 13.0, 24, 16.0)
	_bridge = LevelProps.LowerBridge.new()
	_bridge.position = Vector3(0, 7.5, -83)
	_bridge.low_y = -0.3
	_bridge.high_y = 7.5
	for id in ["l2_lever1", "l2_lever2", "l2_lever3"]:
		if SaveManager.data["cleared"].has(id):
			_bridge.level_n += 1
	root.add_child(_bridge)
	# Kaldıraç 1: Minotor'un koruduğu batı köşesi
	_lever("l2_lever1", Vector3(-12.5, 0, -67))
	spawn_enemy("minotaur", Vector3(-8, 0.1, -71), PI / 2.0)
	# Kaldıraç 2: yüksek kaya çıkıntısı (basamaklar)
	_floor(Vector3(9, 1.4, -67), 3, 3, mats["stone"], 1.4)
	_floor(Vector3(12.5, 3.0, -72), 4, 4, mats["stone"], 3.0)
	_lever("l2_lever2", Vector3(12.5, 3.0, -71))
	_chest("l2_c2", Vector3(12.5, 3.0, -73.4), 0.0, "feather", 150)
	# Kaldıraç 3: zehirli suyun üstündeki adacık
	_platform(Vector3(-5.5, 0.5, -79), 2.5, 2.5)
	_platform(Vector3(-9.5, 1.0, -82.5), 2.5, 2.5)
	_platform(Vector3(-12.5, 1.0, -86.5), 4.0, 4.0)
	_lever("l2_lever3", Vector3(-12.5, 1.0, -86.5))
	_hint(Vector3(0, 1.5, -68), Vector3(26, 3, 6), "Köprüyü indirmek için salondaki 3 kaldıracı bul (F).")
	for p2 in [Vector3(-10, 4, -70), Vector3(10, 6, -74), Vector3(0, 5, -84), Vector3(-11, 4, -88), Vector3(8, 4, -96)]:
		_wisp(p2, true)

	# ---------------- D: Karşı kıyı ----------------
	Builder.static_box(root, Vector3(12, 2, -99.5), Vector3(4, 4, 1), mats["rock"])
	_chest("l2_c3", Vector3(13, 0, -100.6), 0.0, "souls", 300)
	spawn_enemy("archer", Vector3(-10, 0.1, -98), PI)
	spawn_enemy("archer", Vector3(10, 0.1, -95), PI)
	spawn_enemy("soldier", Vector3(-2, 0.1, -94), PI)
	spawn_enemy("soldier", Vector3(3, 0.1, -95), PI)
	_altar(Vector3(5, 0, -98.5), 1)
	_rock_wall(Vector3(-15, 0, -102), Vector3(-5.5, 0, -102), 16.0)
	_rock_wall(Vector3(5.5, 0, -102), Vector3(15, 0, -102), 16.0)

	# ---------------- E: Kraliçenin Arenası ----------------
	_floor(Vector3(0, 0, -108), 8, 12, cave_floor)
	_rock_wall(Vector3(-5.5, 0, -102), Vector3(-5.5, 0, -114), 16.0)
	_rock_wall(Vector3(5.5, 0, -102), Vector3(5.5, 0, -114), 16.0)
	_altar(Vector3(2.5, 0, -110), 2)
	var bc := Vector3(0, 0, -132)
	arena_center = bc
	Builder.static_cyl(root, Vector3(0, -2, -132), 18.5, 4.0, cave_floor, Vector3.ZERO, 40)
	for i in 22:
		if i == 0:
			continue
		var a := i * TAU / 22.0
		Builder.static_box(root, bc + Vector3(sin(a) * 19.0, 7.0, cos(a) * 19.0), Vector3(6.0, 14.0, 2.0), mats["rock"], Vector3(0, a, 0))
	for i in 6:
		var a2 := i * TAU / 6.0 + PI / 6.0
		var pp := bc + Vector3(sin(a2) * 11.0, 0, cos(a2) * 11.0)
		Builder.static_cyl(root, pp + Vector3.UP * 0.8, 1.7, 1.6, mats["stone"], Vector3.ZERO, 12)
		_wisp(pp + Vector3.UP * 5.0, i % 2 == 0)
	_water_mesh = Builder.cyl(root, 18.4, 18.4, 0.1, Builder.additive(Color(0.25, 1.0, 0.4, 0.55)), bc, Vector3.ZERO, 40, false)
	_water_mesh.visible = false
	_stalactites(bc, 16.0, 20, 16.0)
	_boss_gate = _gate(Vector3(0, 2.5, -113.6), Vector3(7.0, 5, 0.6))
	boss = spawn_enemy("queen", bc + Vector3(0, 3.0, -6), PI) as Boss
	_trigger(Vector3(0, 1.5, -117), Vector3(10, 3, 3), _on_boss_trigger, Callable(), true)
	_add_ash(Color(0.25, 0.6, 0.4), false)


func _lever(id: String, pos: Vector3) -> void:
	var l := LevelProps.Lever.new()
	l.lever_id = id
	l.position = pos
	l.on_pull = func(): _bridge.lower_one()
	root.add_child(l)


func _on_raft_point(idx: int) -> void:
	if idx == 1 or idx == 3:
		for i in 2:
			var p := _raft.global_position + Vector3(rng.randf_range(-4, 4), 5.0, -10.0 - i * 3.0)
			var e := spawn_enemy("harpy", p, 0.0)
			e.alert_now()
		Audio.play("screech", 0.0)


# ======================================================================
#  BÖLÜM 3: OLİMPOS KAPISI
# ======================================================================
func _sky_env() -> Dictionary:
	return {
		"sky_top": Color(0.3, 0.45, 0.8), "sky_horizon": Color(1.0, 0.85, 0.6), "ground": Color(0.9, 0.88, 0.85),
		"fog": Color(0.95, 0.88, 0.75), "fog_density": 0.007, "sun_color": Color(1.0, 0.9, 0.72), "sun_energy": 1.6,
		"sun_rot": Vector3(-40, -30, 0), "ambient": Color(0.8, 0.75, 0.68), "ambient_energy": 0.7,
	}


func _clouds(center: Vector3, radius: float, n: int, y: float) -> void:
	var m := Builder.mat(Color(1.0, 0.97, 0.93), 1.0)
	for i in n:
		var a := rng.randf() * TAU
		var r := rng.randf() * radius
		var s := rng.randf_range(5.0, 12.0)
		Builder.sphere(root, s, m, center + Vector3(cos(a) * r, y + rng.randf_range(-3, 3), sin(a) * r),
			Vector3(1.6, 0.45, 1.2), 10, false)


func _gold_column(pos: Vector3, h: float = 8.0) -> void:
	var sb := Builder.static_cyl(root, pos + Vector3.UP * h * 0.5, 0.55, h, mats["white"], Vector3.ZERO, 14)
	Builder.box(sb, Vector3(1.4, 0.4, 1.4), mats["gold"], Vector3(0, -h * 0.5 + 0.2, 0))
	Builder.box(sb, Vector3(1.5, 0.45, 1.5), mats["gold"], Vector3(0, h * 0.5 + 0.2, 0))


func _build_level3() -> void:
	rng.seed = 3003
	title = "BÖLÜM III"
	subtitle = "Olimpos Kapısı"
	music = "level3"
	ambient = "wind"
	kill_y = -14.0
	env_cfg = _sky_env()
	mats["white"] = Builder.surface_mat(Builder.noise_texture(Color(0.82, 0.8, 0.75), Color(0.98, 0.96, 0.92), 0.03, 31, 128, 6), 0.25, 0.4)
	mats["gold"] = Builder.mat(Color(0.95, 0.72, 0.3), 0.3, 0.95)
	var white: Material = mats["white"]
	spawns = [
		{"pos": Vector3(0, 0.2, 8), "yaw": 0.0},
		{"pos": Vector3(3, 3.7, -65), "yaw": 0.0},
		{"pos": Vector3(2, 3.7, -111), "yaw": 0.0},
	]
	_clouds(Vector3(0, 0, -70), 90.0, 40, -16.0)
	_clouds(Vector3(0, 0, -70), 120.0, 14, 25.0)

	# ---------------- A: Başlangıç terası ----------------
	_floor(Vector3(0, 0, 0), 22, 22, white)
	for p in [Vector3(-9, 0, 9), Vector3(9, 0, 9), Vector3(-9, 0, -9), Vector3(9, 0, -9)]:
		_gold_column(p, 9.0)
	Builder.static_box(root, Vector3(-9, 9.6, 0), Vector3(1.8, 0.8, 19.6), mats["gold"])
	_altar(Vector3(-5, 0, 8), 0)
	_floor(Vector3(14.5, 2.5, 0), 3, 3, white, 1.0)
	_chest("l3_c1", Vector3(14.5, 2.5, -0.5), 0.0, "gorgon", 200)
	spawn_enemy("guardian", Vector3(0, 0.1, -6), PI)
	spawn_enemy("archer", Vector3(7, 0.1, -9), PI)
	_hint(Vector3(0, 1.5, 6), Vector3(20, 3, 6), "Bronz Muhafız önden zırhlıdır: yuvarlanıp sırtındaki kızıl çekirdeğe vur!")

	# ---------------- B: Hareketli platformlar ----------------
	_moving(Vector3(0, -0.3, -14), Vector3(0, -0.3, -22), 5.0, 0.0)
	_moving(Vector3(-4, 0.7, -26), Vector3(4, 0.7, -26), 4.0, 1.0)
	_moving(Vector3(0, 0.2, -31), Vector3(0, 3.2, -31), 5.0, 2.0)
	_hint(Vector3(0, 1.5, -10), Vector3(12, 3, 2), "Hareketli platformlar: zamanlamaya dikkat et.")

	_floor(Vector3(0, 3.5, -37), 6, 8, white)
	# ---------------- C: Avlu arenası ----------------
	_floor(Vector3(0, 3.5, -55), 30, 28, white)
	_wall(Vector3(-15, 3.5, -41), Vector3(-3, 3.5, -41), 4.0, 1.0, false)
	_wall(Vector3(3, 3.5, -41), Vector3(15, 3.5, -41), 4.0, 1.0, false)
	_wall(Vector3(-15, 3.5, -69), Vector3(-3, 3.5, -69), 4.0, 1.0, false)
	_wall(Vector3(3, 3.5, -69), Vector3(15, 3.5, -69), 4.0, 1.0, false)
	_wall(Vector3(15, 3.5, -41), Vector3(15, 3.5, -69), 4.0, 1.0, false)
	_wall(Vector3(-15, 3.5, -41), Vector3(-15, 3.5, -58), 4.0, 1.0, false)
	_wall(Vector3(-15, 3.5, -61), Vector3(-15, 3.5, -69), 4.0, 1.0, false)
	_floor(Vector3(-18.5, 3.5, -59.5), 7, 4, white)
	_chest("l3_c2", Vector3(-20, 3.5, -59.5), -PI / 2.0, "feather", 200)
	for c in [Vector3(-9, 3.5, -47), Vector3(9, 3.5, -47), Vector3(-9, 3.5, -63), Vector3(9, 3.5, -63)]:
		_gold_column(c, 7.0)
	var g1 := _gate(Vector3(0, 6.0, -41), Vector3(6.4, 5, 0.6))
	var g2 := _gate(Vector3(0, 6.0, -69), Vector3(6.4, 5, 0.6))
	var arena := LevelObjects.Arena.new()
	arena.arena_id = "l3_arena"
	arena.gates = [g1, g2]
	arena.music_after = "level3"
	arena.waves = [
		[["minotaur", Vector3(0, 3.6, -58), 0.0], ["soldier", Vector3(-6, 3.6, -55), 0.0], ["soldier", Vector3(6, 3.6, -55), 0.0]],
		[["shadow", Vector3(-5, 3.8, -60), 0.0], ["shadow", Vector3(5, 3.8, -60), 0.0], ["archer", Vector3(-10, 3.6, -64), 0.0],
			["archer", Vector3(10, 3.6, -64), 0.0], ["harpy", Vector3(0, 8.0, -62), 0.0]],
	]
	root.add_child(arena)
	_trigger(Vector3(0, 5.0, -46), Vector3(24, 3, 5), arena.start, Callable(), true)
	_hint(Vector3(0, 5.0, -43), Vector3(10, 3, 3), "Gölge Ruhları yalnızca Öfke Modu'nda (R) tam hasar alır.")
	_altar(Vector3(6, 3.5, -66), 1)

	# ---------------- D: Çöken köprü (kaçış) ----------------
	_floor(Vector3(0, 3.5, -70), 6, 2, white)
	_cbridge = LevelProps.CollapseBridge.new()
	_cbridge.position = Vector3(0, 3.5, -71)
	root.add_child(_cbridge)
	var bridge_end := -71.0 - _cbridge.length()
	_trigger(Vector3(0, 5.0, -73), Vector3(4, 3, 2.5), func(): _cbridge.start())
	_trigger(Vector3(0, 5.0, bridge_end - 1.5), Vector3(8, 3, 2), func(): _cbridge.finish())

	# ---------------- E: Kapı terası ----------------
	var ez := bridge_end - 7.0
	_floor(Vector3(0, 3.5, ez), 20, 14, white)
	_altar(Vector3(5, 3.5, ez + 2.0), 2)
	spawns[2] = {"pos": Vector3(2, 3.7, ez + 3.0), "yaw": 0.0}
	_floor(Vector3(8.5, 3.5, ez + 5.5), 3, 3, white)
	_chest("l3_c3", Vector3(-8, 3.5, ez + 4.5), PI / 2.0, "souls", 400)
	# Olimpos Kapısı kemeri
	var gz := ez - 7.0
	_gold_column(Vector3(-5, 3.5, gz), 12.0)
	_gold_column(Vector3(5, 3.5, gz), 12.0)
	Builder.static_box(root, Vector3(0, 16.0, gz), Vector3(13, 1.4, 1.6), mats["gold"])
	Builder.box(root, Vector3(4, 4, 0.3), Builder.emissive(Color(1.0, 0.85, 0.45), 3.0), Vector3(0, 18.5, gz), Vector3(0, 0, PI / 4.0), false)
	_floor(Vector3(0, 3.5, gz - 2.0), 8, 4, white)

	# ---------------- F: Tanrının Arenası (parçalanabilir) ----------------
	var bc := Vector3(0, 3.5, gz - 24.0)
	arena_center = bc
	Builder.static_cyl(root, bc + Vector3.DOWN * 0.5, 13.0, 1.0, white, Vector3.ZERO, 40)
	for i in 16:
		var a := i * TAU / 16.0
		var t := StaticBody3D.new()
		t.position = bc + Vector3(sin(a) * 16.5, -0.5, cos(a) * 16.5)
		t.rotation.y = a
		root.add_child(t)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(6.8, 1.0, 7.2)
		cs.shape = sh
		t.add_child(cs)
		Builder.box(t, Vector3(6.8, 1.0, 7.2), white)
		Builder.box(t, Vector3(6.8, 0.12, 0.3), mats["gold"], Vector3(0, 0.5, -3.4), Vector3.ZERO, false)
		if i != 0:
			Builder.static_box(t, Vector3(0, 1.1, 3.3), Vector3(6.6, 1.2, 0.5), white)
			if i % 2 == 1:
				_gold_column_on(t, Vector3(0, 0.5, 2.6))
		_tiles.append(t)
		_tile_fall.append(0.0)
	_boss_gate = _gate(Vector3(0, 6.0, gz - 3.5), Vector3(7.0, 5, 0.6))
	boss = spawn_enemy("wargod", bc + Vector3(0, 0.1, -6), PI) as Boss
	_trigger(Vector3(0, 5.0, gz - 7.0), Vector3(10, 3, 3), _on_boss_trigger, Callable(), true)
	_add_wind()


func _gold_column_on(parent: Node3D, pos: Vector3) -> void:
	var h := 7.0
	Builder.cyl(parent, 0.5, 0.55, h, mats["white"], pos + Vector3.UP * h * 0.5, Vector3.ZERO, 12)
	Builder.box(parent, Vector3(1.3, 0.4, 1.3), mats["gold"], pos + Vector3.UP * (h + 0.2))


func _moving(a: Vector3, b: Vector3, period: float, phase: float) -> void:
	var mp := LevelProps.MovingPlatform.new()
	mp.a = a
	mp.b = b
	mp.period = period
	mp.phase = phase
	mp.size = Vector3(3.5, 0.6, 3.5)
	root.add_child(mp)


func _add_wind() -> void:
	_ash = CPUParticles3D.new()
	_ash.amount = 160
	_ash.lifetime = 2.5
	_ash.preprocess = 2.5
	_ash.local_coords = false
	_ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ash.emission_box_extents = Vector3(25, 8, 25)
	_ash.direction = Vector3(1, 0, 0.2)
	_ash.spread = 5.0
	_ash.gravity = Vector3.ZERO
	_ash.initial_velocity_min = 14.0
	_ash.initial_velocity_max = 22.0
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.025)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.35)
	q.material = m
	_ash.mesh = q
	root.add_child(_ash)
