class_name Game
extends Node3D
## Game: ana döngü ve durum yönetimi.
## Durumlar: MENU, CINEMATIC (harf harf metin), PLAYING, PAUSED, DEAD, CUTSCENE (boss girişi vb.)
## Ayrıca: hit-stop ve ağır çekim (Engine.time_scale), kombo sayacı, ruh küreleri,
## ortam (gökyüzü / sis / bloom) ayarı, boss ara sahneleri ve bölüm akışı.

enum GS { MENU, CINEMATIC, PLAYING, PAUSED, DEAD, CUTSCENE }

const INTRO_TEXT := [
	"Arkon, Sparta'nın en büyük savaşçısıydı. Tanrılar ona zafer sözü verdi... ve karşılığında ailesini aldı.",
	"Ailesinin yakıldığı tapınağın küllerini yüzüne süren Arkon, o gece göğe tek bir yemin haykırdı.",
	"\"Tanrılar kanayacak. Olimpos'ta tek bir taht ayakta kalmayana dek.\"",
]
const L1_START := [
	"BÖLÜM I\nYANIK TAPINAK",
	"Tapınak hâlâ tütüyor. Küllerin arasında ölüler yeniden ayağa kalkıyor; tanrılar Arkon'un yolunu kemikten bir orduyla kesmek istiyor.",
]
const L1_END := [
	"Kiklop'un tek gözü söndüğünde tapınak derin bir sessizliğe gömüldü.",
	"Yerin altından gelen boğuk bir uğultu Arkon'u çağırıyordu: ölülerin nehri... Yeraltı Nehri.",
]
const L2_START := [
	"BÖLÜM II\nYERALTI NEHRİ",
	"Yeşil bir ışık mağaranın derinliklerinden sızıyor. Nehrin her damlası, tanrılara kurban edilmiş bir ruhun gözyaşı.",
	"Ölüler Kraliçesi, Olimpos'a giden yolun anahtarını taşıyor.",
]
const L2_END := [
	"Kraliçenin çığlığı nehrin dibine gömüldü; ruhlar, yüzyıllar sonra ilk kez sustu.",
	"Elinde kraliçenin taç parçası, Arkon bulutların ötesine, Olimpos Kapısı'na tırmandı.",
]
const L3_START := [
	"BÖLÜM III\nOLİMPOS KAPISI",
	"Bulutların üstünde altın ve mermer parlıyor. Şimşekler, Arkon'un adını haykırıyor.",
	"Kapının ardında, ona zafer vaat eden tanrı bekliyor: Savaş Tanrısı.",
]
const FINAL_END := [
	"Savaş Tanrısı dizlerinin üstüne çöktü. Olimpos'un altın tahtı boş kaldı.",
	"Tanrılar Arkon'a tahtı sundu: ölümsüzlük, sonsuz zafer, sonsuz güç.",
	"Arkon tahta bir kez baktı... ve arkasını döndü.",
	"Yüzündeki son külleri avucuna aldı ve rüzgâra savurdu. Ailesinin külleri, nihayet özgürdü.",
	"Sparta'nın en büyük savaşçısı artık kimsenin kulu değildi. Ne insanların... ne de tanrıların.",
]
const SPEAR_TEXT := "Kiklop'un hazinesinden Arkon'a eski bir Sparta mızrağı ve kalkanı kaldı.\n\nYENİ SİLAH: Sparta Mızrağı ve Kalkanı\n(V tuşu ile Kor Zincirleri arasında geçiş yap)"
const CREDITS :="KÜLDEN DOĞAN\nARKON'UN ÖFKESİ\n\n\n— SON —\n\n\n\nOyun Tasarımı ve Kod\nGodot Engine 4 + GDScript\n\nModeller\nTamamı primitive şekillerden kodla\n\nDokular\nProsedürel olarak üretildi\n\nSesler ve Müzik\nKodla sentezlendi\n\n\nBölümler\nYanık Tapınak · Yeraltı Nehri · Olimpos Kapısı\n\nBoss'lar\nDev Kiklop · Ölüler Kraliçesi · Savaş Tanrısı\n\n\n\nOynadığın için teşekkürler.\n\nKüller rüzgârla dağılır,\nama öfke hatırlanır."

static var inst: Game

var state: int = GS.MENU
var world: Node3D
var env: WorldEnvironment
var sun: DirectionalLight3D
var player: Player
var cam: CameraController
var ui: UIManager
var fx: ParticleSystem
var combat: CombatSystem
var level: LevelManager
var updater: Updater
var orb_radius := 8.0

var difficulty := 1
var souls := 0
var combo := 0
var combo_timer := 0.0
var current_level := ""

var _hitstop_until := 0
var _slow_until := 0
var _slow_scale := 1.0
var _timers: Array = []
var _last_ticks := 0
var _safe: Array = []
var _safe_t := 0.0


func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	env = WorldEnvironment.new()
	env.environment = Environment.new()
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 70.0
	sun.shadow_bias = 0.05
	world.add_child(sun)
	combat = CombatSystem.new()
	world.add_child(combat)
	fx = ParticleSystem.new()
	world.add_child(fx)
	level = LevelManager.new()
	world.add_child(level)
	cam = CameraController.new()
	world.add_child(cam)
	ui = UIManager.new()
	add_child(ui)
	updater = Updater.new()
	add_child(updater)
	_last_ticks = Time.get_ticks_msec()
	apply_settings()
	show_main_menu()
	if "--smoke" in OS.get_cmdline_user_args():
		add_child(load("res://tests/smoke.gd").new())
	if "--smoke3" in OS.get_cmdline_user_args():
		add_child(load("res://tests/smoke3.gd").new())
	if "--smoke4" in OS.get_cmdline_user_args():
		add_child(load("res://tests/smoke4.gd").new())
	if "--smoke5" in OS.get_cmdline_user_args():
		add_child(load("res://tests/smoke5.gd").new())
	if "--smoke6" in OS.get_cmdline_user_args():
		add_child(load("res://tests/smoke6.gd").new())


# ======================================================================
#  AKIŞ
# ======================================================================
func show_main_menu() -> void:
	state = GS.MENU
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player = null
	level.load_level("menu")
	cam.menu_orbit(Vector3(0, 1.0, 0), 17.0)
	ui.show_main_menu(SaveManager.has_save())
	ui.fade_in(0.8)
	Audio.set_rage(false)
	Audio.play_music("menu")
	Audio.play_ambient("fire")
	if updater.ready_to_install:
		updater.try_install()
	else:
		updater.check()


func start_new_game(diff: int) -> void:
	SaveManager.new_game(diff)
	difficulty = diff
	souls = 0
	ui.hide_menus()
	play_cinematic(INTRO_TEXT, func(): play_cinematic(L1_START, func(): start_level("1", 0)))


func continue_game() -> void:
	SaveManager.load_game()
	difficulty = int(SaveManager.data["difficulty"])
	souls = int(SaveManager.data["souls"])
	var lv := str(SaveManager.data["level"])
	if not level.has_level(lv):
		lv = "1"
	start_level(lv, int(SaveManager.data["checkpoint"]))


func start_test_arena() -> void:
	difficulty = 1
	start_level("test", 0)


func play_cinematic(pages: Array, cb: Callable) -> void:
	state = GS.CINEMATIC
	Engine.time_scale = 1.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.set_hud_visible(false)
	ui.play_cinematic(pages, func():
		get_tree().paused = false
		cb.call())


func start_level(id: String, checkpoint: int) -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	_hitstop_until = 0
	_slow_until = 0
	_timers.clear()
	current_level = id
	ui.hide_menus()
	ui.hide_boss_bar()
	var spawn: Dictionary = level.load_level(id, checkpoint)
	player = Player.new()
	player.position = spawn["pos"]
	player.facing = float(spawn["yaw"])
	level.root.add_child(player)
	player.reset_physics_interpolation()
	cam.attach(player)
	if spear_unlocked() and str(SaveManager.data.get("weapon", "chains")) == "spear":
		player.set_weapon("spear")
	combo = 0
	ui.set_combo(0, 1.0)
	ui.set_hud_visible(true)
	state = GS.PLAYING
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	InputManager.clear_buffer()
	Audio.set_rage(false)
	Audio.play_music(level.music)
	Audio.play_ambient(level.ambient)
	ui.fade_in(1.0)
	if level.title != "":
		ui.show_title(level.title, level.subtitle)
	_safe.clear()


func pause() -> void:
	if state != GS.PLAYING:
		return
	state = GS.PAUSED
	Engine.time_scale = 1.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_pause()


func resume() -> void:
	if state != GS.PAUSED:
		return
	ui.hide_menus()
	get_tree().paused = false
	state = GS.PLAYING
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	InputManager.clear_buffer()


## Sunakta yetenek ağacını aç (oyun duraklar)
func open_skills() -> void:
	if state != GS.PLAYING:
		return
	state = GS.PAUSED
	Engine.time_scale = 1.0
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.set_prompt("")
	ui.show_skills()


## Ayarları uygula: ses, fare, kamera, grafik kalitesi
func apply_settings() -> void:
	var s := SaveManager.settings
	Audio.set_master_volume(float(s["master"]))
	Audio.set_music_volume(float(s["music"]))
	InputManager.sensitivity = 0.0024 * float(s["sens"])
	InputManager.stick_sensitivity = 2.8 * float(s["sens"])
	InputManager.invert_y = bool(s["invert"])
	apply_quality(int(s["quality"]))


## Grafik kalitesi: 0 düşük (gölge yok, az partikül, %67 çözünürlük), 1 orta, 2 yüksek
func apply_quality(q: int) -> void:
	q = clampi(q, 0, 2)
	sun.shadow_enabled = q > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0 if q == 2 else 45.0
	fx.quality = [0.4, 0.7, 1.0][q]
	get_viewport().scaling_3d_scale = [0.67, 0.85, 1.0][q]
	env.environment.glow_enabled = q > 0
	RenderingServer.directional_shadow_atlas_set_size(4096 if q == 2 else 2048, true)


func restart_checkpoint() -> void:
	var cp := 0
	if current_level != "test":
		cp = int(SaveManager.data["checkpoint"])
		souls = int(SaveManager.data["souls"])
	start_level(current_level, cp)


func on_player_died() -> void:
	state = GS.DEAD
	cam.lock_target = null
	ui.set_prompt("")
	slowmo(0.35, 1.0)
	Audio.stop_music()
	_after(2.2, func():
		if state == GS.DEAD:
			Engine.time_scale = 1.0
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			ui.show_death())


func player_fell() -> void:
	if player == null or player.is_dead():
		return
	player.hp -= 15.0
	Audio.play("hurt")
	ui.flash_damage()
	if player.hp <= 0.0:
		player.die()
		return
	var pos := _pick_respawn()
	var ov: Variant = level.respawn_override()
	if ov != null:
		pos = ov
		_safe.clear()
	player.global_position = pos + Vector3.UP * 0.3
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	ui.fade_in(2.0)


## Altında hâlâ zemin olan en güvenli noktayı seç (çöken zeminler için)
func _pick_respawn() -> Vector3:
	for p in _safe:
		if _has_ground(p):
			return p
	var c := level.arena_center
	if player != null and Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length() < 35.0 and _has_ground(c):
		return c + Vector3(0, 0, 4)
	var cp := 0 if current_level == "test" else clampi(int(SaveManager.data["checkpoint"]), 0, level.spawns.size() - 1)
	return level.spawns[cp]["pos"]


func _has_ground(p: Vector3) -> bool:
	var space := world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.5, p + Vector3.DOWN * 3.0, 1)
	return not space.intersect_ray(q).is_empty()


func _track_safe(dt: float) -> void:
	_safe_t += dt
	if _safe_t < 0.3 or player == null:
		return
	_safe_t = 0.0
	if player.is_on_floor() and player.state == Player.S.MOVE and player.on_static_floor():
		_safe.append(player.global_position)
		if _safe.size() > 5:
			_safe.pop_front()


# ======================================================================
#  ANA DÖNGÜ: zaman ölçeği (hit-stop / ağır çekim), duraklatma, kombo
# ======================================================================
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var real_dt := clampf((now - _last_ticks) / 1000.0, 0.0, 0.1)
	_last_ticks = now
	_update_timers(now)
	match state:
		GS.PLAYING, GS.CUTSCENE, GS.DEAD:
			var ts := 1.0
			if now < _slow_until:
				ts = _slow_scale
			if now < _hitstop_until:
				ts = 0.03
			Engine.time_scale = ts
			if state == GS.PLAYING:
				if InputManager.consume("pause"):
					pause()
					return
				if combo > 0:
					combo_timer += real_dt
					if combo_timer > 3.0:
						reset_combo()
				_track_safe(real_dt)
			if state != GS.DEAD and player != null and player.global_position.y < level.kill_y:
				player_fell()
		GS.PAUSED:
			Engine.time_scale = 1.0
			if InputManager.consume("pause"):
				resume()
		_:
			Engine.time_scale = 1.0


func _after(sec: float, cb: Callable) -> void:
	_timers.append([Time.get_ticks_msec() + int(sec * 1000.0), cb])


func _update_timers(now: int) -> void:
	if _timers.is_empty():
		return
	var due: Array = []
	for t in _timers:
		if now >= int(t[0]):
			due.append(t)
	for t in due:
		_timers.erase(t)
		var cb: Callable = t[1]
		if cb.is_valid():
			cb.call()


## Vuruş anında kısa donma (ms gerçek zaman)
func hitstop(sec: float) -> void:
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + int(sec * 1000.0))


## Ağır çekim (gerçek zaman süresi)
func slowmo(scale: float, sec: float) -> void:
	_slow_scale = scale
	_slow_until = maxi(_slow_until, Time.get_ticks_msec() + int(sec * 1000.0))


# ======================================================================
#  SAVAŞ YARDIMCILARI
# ======================================================================
func ai_active() -> bool:
	return state == GS.PLAYING


func enemy_time_mult() -> float:
	return 0.7 if (player != null and is_instance_valid(player) and player.rage_active) else 1.0


func enemy_damage_mult() -> float:
	return [0.55, 1.0, 1.5][clampi(difficulty, 0, 2)]


func enemy_hp_mult() -> float:
	return [0.8, 1.0, 1.25][clampi(difficulty, 0, 2)]


## Uyarı ve bekleme sürelerini çarpar (küçük = daha saldırgan)
func aggression_mult() -> float:
	return [1.35, 1.0, 0.72][clampi(difficulty, 0, 2)]


func register_hit() -> void:
	combo += 1
	combo_timer = 0.0
	ui.set_combo(combo, combo_mult())


func reset_combo() -> void:
	combo = 0
	combo_timer = 0.0
	ui.set_combo(0, 1.0)


func combo_mult() -> float:
	if combo >= 50:
		return 3.0
	if combo >= 25:
		return 2.0
	if combo >= 10:
		return 1.5
	return 1.0


func add_souls(n: int) -> void:
	souls += n


## Sparta Mızrağı ve Kalkanı: Bölüm I bitince (Kiklop'u yenince) açılır; test arenasında hep açık
func spear_unlocked() -> bool:
	if current_level == "test":
		return true
	return bool(SaveManager.data.get("spear", false)) or SaveManager.data["completed"].has("1")


func spawn_orbs(pos: Vector3, soul_amount: int, health_n: int, rage_n: int) -> void:
	var total := int(soul_amount * combo_mult() * (1.25 if Shop.owns("ares_seal") else 1.0))
	while total > 0:
		var v := mini(total, 25)
		total -= v
		_spawn_orb("soul", float(v), pos)
	for i in health_n:
		_spawn_orb("health", 15.0, pos)
	for i in rage_n:
		_spawn_orb("rage", 12.0, pos)


func _spawn_orb(kind: String, value: float, pos: Vector3) -> void:
	var o := Effects.Orb.new()
	o.kind = kind
	o.value = value
	o.position = pos + Vector3.UP * 1.0
	o.vel = Vector3(randf_range(-3.0, 3.0), randf_range(3.0, 6.0), randf_range(-3.0, 3.0))
	level.root.add_child(o)


## Gizli sandık eşyaları: 3 Gorgon Gözü → +25 can kapasitesi, 3 Kor Tüyü → +25 öfke kapasitesi
func collect_relic(kind: String) -> void:
	var d := SaveManager.data
	d[kind] = int(d.get(kind, 0)) + 1
	var nm := "Gorgon Gözü" if kind == "gorgon" else "Kor Tüyü"
	if int(d[kind]) >= 3:
		d[kind] = 0
		if kind == "gorgon":
			d["max_hp"] = float(d["max_hp"]) + 25.0
			if player != null:
				player.max_hp = float(d["max_hp"])
				player.hp = player.max_hp
			ui.toast("3 %s birleşti: Can kapasitesi arttı!" % nm, 4.0)
		else:
			d["max_rage"] = float(d["max_rage"]) + 25.0
			if player != null:
				player.max_rage = float(d["max_rage"])
			ui.toast("3 %s birleşti: Öfke kapasitesi arttı!" % nm, 4.0)
	else:
		ui.toast("%s bulundu (%d / 3)" % [nm, int(d[kind])], 4.0)


func on_rage(on: bool) -> void:
	Audio.set_rage(on)
	if on:
		ui.toast("ÖFKE MODU", 1.5)


func on_execution_start(_e: Enemy) -> void:
	slowmo(0.4, 1.2)
	cam.exec_mode = true
	cam.kick(6.0)


func on_execution_end() -> void:
	cam.exec_mode = false
	if cam.cinematic and state == GS.PLAYING:
		cam.release_cinematic()


# ======================================================================
#  BOSS ARA SAHNELERİ
# ======================================================================
func boss_intro(b: Boss) -> void:
	state = GS.CUTSCENE
	player.input_locked = true
	player.invuln = 5.0
	player.velocity = Vector3(0, player.velocity.y, 0)
	ui.set_prompt("")
	ui.set_tutorial("")
	var head := b.global_position + Vector3.UP * b.height * 0.8
	var cpos := b.global_position + b.fwd() * (b.height * 1.25) + Vector3.UP * b.height * 0.55
	cam.lock_target = null
	cam.cinematic_to(cpos, head, 1.6)
	b.play_intro()
	Audio.play_music("final" if b is WarGod else "boss")
	_after(0.9, func():
		Audio.play("roar", 3.0)
		cam.add_trauma(0.7))
	_after(1.1, func(): ui.show_title(b.display_name, b.subtitle))
	_after(3.8, func(): _end_boss_intro(b))


func _end_boss_intro(b: Boss) -> void:
	if not is_instance_valid(b) or player == null:
		return
	cam.release_cinematic()
	ui.show_boss_bar(b)
	b.activate()
	cam.lock_target = b
	player.input_locked = false
	state = GS.PLAYING


func boss_phase_cutscene(b: Boss) -> void:
	state = GS.CUTSCENE
	player.input_locked = true
	player.invuln = 4.0
	var head := b.global_position + Vector3.UP * b.height * 0.75
	var cpos := b.global_position + b.fwd() * (b.height * 1.1) + Vector3.UP * b.height * 0.4 + b.fwd().cross(Vector3.UP) * 4.0
	cam.cinematic_to(cpos, head, 2.0)
	Audio.play("roar", 3.0, 0.9)
	cam.add_trauma(0.6)
	ui.toast("%s ÖFKELENDİ!" % b.display_name, 2.5)
	_after(3.2, func():
		if not is_instance_valid(b) or player == null:
			return
		cam.release_cinematic()
		b.finish_transition()
		player.input_locked = false
		if state == GS.CUTSCENE:
			state = GS.PLAYING)


func on_boss_defeated(_b: Boss) -> void:
	ui.hide_boss_bar()
	cam.lock_target = null
	slowmo(0.25, 2.5)
	ui.flash_white(0.7)
	cam.add_trauma(0.8)
	if player != null:
		player.invuln = 99.0
	Audio.stop_music()
	_after(5.0, func():
		if state == GS.PLAYING or state == GS.CUTSCENE:
			level_complete())


func level_complete() -> void:
	var d := SaveManager.data
	if current_level != "test":
		if not d["completed"].has(current_level):
			d["completed"].append(current_level)
		d["souls"] = souls
		var next_id := str(int(current_level) + 1)
		if level.has_level(next_id):
			d["level"] = next_id
			d["checkpoint"] = 0
		SaveManager.save_game()
	match current_level:
		"1":
			SaveManager.data["spear"] = true
			SaveManager.save_game()
			play_cinematic(L1_END + [SPEAR_TEXT] + L2_START, func(): start_level("2", 0))
		"2":
			play_cinematic(L2_END + L3_START, func(): start_level("3", 0))
		"3":
			play_cinematic(FINAL_END, func():
				state = GS.CINEMATIC
				get_tree().paused = true
				ui.show_credits(CREDITS, func():
					get_tree().paused = false
					show_main_menu()))
		_:
			play_cinematic(["Zafer."], func(): show_main_menu())


## Final infazı: sinematik açı, ağır çekim, beyaz ekran
func final_execution_start(b: Boss) -> void:
	var side := b.fwd().cross(Vector3.UP)
	var head := b.global_position + Vector3.UP * b.height * 0.7
	cam.cinematic_to(head + side * 4.5 + b.fwd() * 3.0 + Vector3.UP * 1.0, head, 3.0)
	slowmo(0.2, 2.4)
	Audio.stop_music()
	Audio.play("whoosh_big", 4.0, 0.5)


# ======================================================================
#  ORTAM: gökyüzü (gradient), sis, bloom, güneş
# ======================================================================
func apply_env(c: Dictionary) -> void:
	var e := env.environment
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = c.get("sky_top", Color(0.1, 0.05, 0.05))
	sm.sky_horizon_color = c.get("sky_horizon", Color(0.6, 0.3, 0.1))
	sm.ground_bottom_color = c.get("ground", Color(0.05, 0.03, 0.02))
	sm.ground_horizon_color = c.get("sky_horizon", Color(0.6, 0.3, 0.1))
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = c.get("ambient", Color(0.5, 0.4, 0.35))
	e.ambient_light_energy = float(c.get("ambient_energy", 0.5))
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.0
	e.glow_enabled = int(SaveManager.settings.get("quality", 2)) > 0
	e.glow_intensity = 0.9
	e.glow_strength = 1.0
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 0.95
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	e.fog_enabled = true
	e.fog_light_color = c.get("fog", Color(0.4, 0.2, 0.1))
	e.fog_density = float(c.get("fog_density", 0.015))
	e.fog_sky_affect = 0.5
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 0.95
	sun.light_color = c.get("sun_color", Color(1, 0.6, 0.4))
	sun.light_energy = float(c.get("sun_energy", 1.2))
	sun.rotation_degrees = c.get("sun_rot", Vector3(-35, 30, 0))
