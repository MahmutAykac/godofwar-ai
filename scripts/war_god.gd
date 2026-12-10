class_name WarGod
extends Boss
## SAVAŞ TANRISI (Bölüm 3, final boss'u)
## Aşama 1: oyuncu boyutunda, altın zırhlı; çok hızlı ve akıllı. Mızrak kombosu, kalkanla itme,
##          mızrak fırlatma, yandan kaçınma ve oyuncunun hareketlerini taklit eden saldırılar
##          (oyuncu zıpladıysa sıçrayıp yere vurur, ağır saldırı yaptıysa zincir gibi döner).
##          Önden gelen hafif vuruşları kalkanla karşılayabilir.
## Aşama 2: dev boyuta büyür, arena parçalanır; şimşek yağmuru, dev savuruş ve şok dalgası.
## Can bitince diz çöker: F ile final infazı (sinematik açı, ağır çekim, beyaz ekran).

var j: Dictionary = {}
var spear: Node3D
var shield: Node3D
var spear_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var attack_name := ""
var think := 1.0
var lightning_cd := 4.0
var size_k := 1.0
var final_ready := false
var combo_step := 0
var _strikes := 0
var _thrown := false
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _player_last_jump := 99.0
var _player_last_heavy := 99.0
var _dodge_cd := 0.0
var _cs: CollisionShape3D


func _init() -> void:
	super._init()
	display_name = "SAVAŞ TANRISI"
	subtitle = "Olimpos'un Kanlı Eli"
	max_hp = 1100.0
	max_stun = 140.0
	stun_time = 4.0
	radius = 0.5
	height = 2.3
	move_speed = 6.5
	turn_speed = 9.0
	damage = 16.0
	soul_value = 1000
	alert_sound = "god_laugh"
	death_sound = "roar_pain"


func _ready() -> void:
	super._ready()
	for c in get_children():
		if c is CollisionShape3D:
			_cs = c


func _build() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.72, 0.28)
	gold.metallic = 1.0
	gold.roughness = 0.25
	flash_mats.append(gold)
	var skin := Builder.mat(Color(0.75, 0.6, 0.5), 0.6)
	var red := Builder.mat(Color(0.6, 0.05, 0.04), 0.8)
	var white := Builder.mat(Color(0.92, 0.9, 0.85), 0.7)
	eye_mat = Builder.emissive(Color(1.0, 0.9, 0.5), 5.0)
	spear_mat = Builder.emissive(Color(1.0, 0.85, 0.4), 1.5, Color(1.0, 0.85, 0.5))
	var body := Builder.pivot(model, Vector3(0, 1.05, 0))
	j["body"] = body
	Builder.box(body, Vector3(0.46, 0.2, 0.28), gold)
	for i in 6:
		Builder.box(body, Vector3(0.09, 0.36, 0.03), white, Vector3(-0.22 + i * 0.088, -0.18, -0.15), Vector3(0.12, 0, 0))
	var torso := Builder.pivot(body, Vector3(0, 0.1, 0))
	j["torso"] = torso
	Builder.box(torso, Vector3(0.62, 0.66, 0.36), gold, Vector3(0, 0.36, 0))
	Builder.sphere(torso, 0.2, gold, Vector3(-0.38, 0.6, 0), Vector3(1, 0.7, 1), 8)
	Builder.sphere(torso, 0.2, gold, Vector3(0.38, 0.6, 0), Vector3(1, 0.7, 1), 8)
	var cape := Builder.box(torso, Vector3(0.6, 1.3, 0.04), red, Vector3(0, -0.05, 0.22), Vector3(-0.15, 0, 0))
	cape.name = "cape"
	var head := Builder.pivot(torso, Vector3(0, 0.72, 0))
	j["head"] = head
	Builder.sphere(head, 0.15, skin, Vector3(0, 0.12, 0), Vector3(0.95, 1.1, 1.0), 8)
	Builder.cyl(head, 0.17, 0.16, 0.26, gold, Vector3(0, 0.2, 0), Vector3.ZERO, 10)
	Builder.box(head, Vector3(0.22, 0.04, 0.05), eye_mat, Vector3(0, 0.15, -0.16))
	Builder.box(head, Vector3(0.05, 0.25, 0.5), red, Vector3(0, 0.42, 0.02))
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ua := Builder.pivot(torso, Vector3(0.38 * sx, 0.6, 0))
		Builder.capsule(ua, 0.09, 0.38, skin, Vector3(0, -0.16, 0))
		var la := Builder.pivot(ua, Vector3(0, -0.33, 0))
		Builder.capsule(la, 0.08, 0.34, skin, Vector3(0, -0.14, 0))
		Builder.cyl(la, 0.1, 0.09, 0.2, gold, Vector3(0, -0.16, 0), Vector3.ZERO, 8)
		var hand := Builder.pivot(la, Vector3(0, -0.3, 0))
		Builder.box(hand, Vector3(0.1, 0.1, 0.1), skin)
		j["ua_" + side] = ua
		j["la_" + side] = la
		j["hand_" + side] = hand
	spear = Builder.pivot(j["hand_r"], Vector3.ZERO)
	Builder.cyl(spear, 0.03, 0.03, 2.6, gold, Vector3(0, 0, -0.5), Vector3(PI / 2.0, 0, 0), 6)
	Builder.cone(spear, 0.09, 0.45, spear_mat, Vector3(0, 0, -2.0), Vector3(-PI / 2.0, 0, 0), 6)
	shield = Builder.pivot(j["la_l"], Vector3(-0.1, -0.15, 0))
	Builder.cyl(shield, 0.45, 0.45, 0.06, gold, Vector3.ZERO, Vector3(0, 0, PI / 2.0), 16)
	Builder.sphere(shield, 0.12, eye_mat, Vector3(-0.05, 0, 0), Vector3(0.5, 1, 1), 8)
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ul := Builder.pivot(body, Vector3(0.13 * sx, -0.04, 0))
		Builder.capsule(ul, 0.11, 0.48, skin, Vector3(0, -0.22, 0))
		var ll := Builder.pivot(ul, Vector3(0, -0.45, 0))
		Builder.capsule(ll, 0.09, 0.44, gold, Vector3(0, -0.2, 0))
		Builder.box(ll, Vector3(0.13, 0.07, 0.26), gold, Vector3(0, -0.44, -0.05))
		j["ul_" + side] = ul
		j["ll_" + side] = ll


# --- Oyuncuyu izleme (taklit için) ---------------------------------------------------
func _watch_player(dt: float) -> void:
	_player_last_jump += dt
	_player_last_heavy += dt
	var p := Game.inst.player
	if p == null:
		return
	if not p.is_on_floor():
		_player_last_jump = 0.0
	if p.state == Player.S.ATTACK and (p.attack_name == "heavy" or p.attack_name == "launcher"):
		_player_last_heavy = 0.0


# --- AI -------------------------------------------------------------------------------
func _ai(dt: float) -> void:
	_watch_player(dt)
	_dodge_cd -= dt
	match es:
		ES.SPECIAL:
			_special_update(dt)
		ES.CHASE:
			_think(dt)
		ES.ATTACK:
			_attack_update(dt)
		ES.RECOVER:
			if st > recover_time:
				set_state(ES.CHASE)
		ES.RETREAT:
			desired = _dodge_dir * 11.0
			if st > 0.25:
				set_state(ES.CHASE)
		ES.STUNNED:
			if final_ready:
				return
			if st > stun_time:
				stun = 0.0
				f_icon.visible = false
				set_state(ES.CHASE)
		_:
			pass


var _dodge_dir := Vector3.ZERO


func _think(dt: float) -> void:
	var d := dist_player()
	face_toward(player_pos(), dt, 8.0 if phase == 1 else 3.0)
	think -= dt
	lightning_cd -= dt
	var close := 2.4 if phase == 1 else 7.0
	if d > close:
		desired = to_player().normalized() * move_speed
	# Kaçınma: oyuncu saldırırken yana sıçra
	var p := Game.inst.player
	if phase == 1 and _dodge_cd <= 0.0 and p != null and p.state == Player.S.ATTACK and d < 3.5 and _rng.randf() < 0.35:
		_dodge_cd = 2.5
		_dodge_dir = to_player().normalized().cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
		Audio.play("roll", -2.0)
		set_state(ES.RETREAT)
		return
	if think > 0.0:
		return
	var r := _rng.randf()
	var choice := ""
	if phase == 1:
		if _player_last_jump < 1.2 and d < 9.0 and r < 0.6:
			choice = "leap"
		elif _player_last_heavy < 1.5 and d < 5.0 and r < 0.6:
			choice = "spin"
		elif d < 3.2:
			choice = "combo" if r < 0.6 else "bash"
		elif d > 8.0:
			choice = "throw" if r < 0.6 else "leap"
		elif r < 0.25:
			choice = "throw"
	else:
		if lightning_cd <= 0.0:
			choice = "lightning"
		elif d < 8.0:
			choice = "sweep" if r < 0.55 else "stomp"
		elif r < 0.5:
			choice = "slam"
	if choice != "":
		_begin(choice)


func _begin(aname: String) -> void:
	attack_name = aname
	set_state(ES.ATTACK)
	did_hit = false
	combo_step = 0
	_strikes = 0
	_thrown = false
	telegraph = 0.0
	if aname == "leap" or aname == "slam":
		_leap_from = global_position
		_leap_to = player_pos()


func _end(rec: float) -> void:
	telegraph = 0.0
	spear_mat.emission_energy_multiplier = 1.5
	spear.visible = true
	recover_time = rec
	think = _rng.randf_range(0.3, 0.9) * Game.inst.aggression_mult()
	set_state(ES.RECOVER)


func _attack_update(dt: float) -> void:
	var aggr := Game.inst.aggression_mult()
	var g := Game.inst
	var s := size_k
	match attack_name:
		"combo":
			# 3'lü mızrak dürtüşü
			var step_t := 0.55 * aggr
			var i := int(st / step_t)
			var lt := fmod(st, step_t)
			if i >= 3:
				_end(0.6)
				return
			face_toward(player_pos(), dt, 12.0)
			telegraph = clampf(lt / (step_t * 0.6), 0.0, 1.0) if lt < step_t * 0.6 else 0.0
			if combo_step == i and lt > step_t * 0.6:
				combo_step += 1
				desired = fwd() * 6.0
				Audio.play("swing_enemy", -2.0, 1.2)
				g.combat.enemy_melee(self, global_position, fwd(), 3.0, 60.0, damage, 4.0 + i * 2.0)
		"bash":
			var tele := 0.4 * aggr
			if st < tele:
				telegraph = st / tele
				face_toward(player_pos(), dt, 12.0)
			elif not did_hit:
				did_hit = true
				telegraph = 0.0
				desired = fwd() * 9.0
				Audio.play("clang", 0.0, 0.7)
				g.combat.enemy_melee(self, global_position, fwd(), 2.4, 100.0, damage * 0.8, 14.0, 2.5, true)
			elif st > tele + 0.6:
				_end(0.4)
		"throw":
			var tele2 := 0.7 * aggr
			if st < tele2:
				telegraph = st / tele2
				face_toward(player_pos(), dt, 10.0)
			elif not _thrown:
				_thrown = true
				telegraph = 0.0
				spear.visible = false
				var pr := Effects.Projectile.new()
				pr.shape = "spear"
				pr.radius = 0.35
				pr.grav = 2.0
				pr.damage = damage * 1.2
				pr.knock = 8.0
				pr.source = self
				var start := global_position + Vector3.UP * 1.7 * s
				var target := player_pos() + Vector3.UP * 1.0
				pr.vel = (target - start).normalized() * 30.0
				g.level.root.add_child(pr)
				pr.global_position = start
				Audio.play("whoosh_big", 0.0, 1.3)
			elif st > tele2 + 0.8:
				_end(0.3)
		"spin":
			# Taklit: oyuncunun zincir saldırısı gibi dönen savuruş
			var tele3 := 0.5 * aggr
			if st < tele3:
				telegraph = st / tele3
			elif not did_hit:
				did_hit = true
				telegraph = 0.0
				Audio.play("whoosh_big", 0.0, 1.1)
				g.fx.ring(global_position + Vector3.UP * 1.0, 1.5, 30, Color(3.0, 2.4, 0.8), 8.0)
				g.combat.enemy_melee(self, global_position, fwd(), 4.5, 360.0, damage * 1.1, 10.0)
			elif st > tele3 + 0.7:
				_end(0.5)
		"leap", "slam":
			# Taklit: sıçrayıp hedefe yere vurma
			var tele4 := (0.35 if attack_name == "leap" else 0.8) * aggr
			var air := 0.7
			if st < tele4:
				telegraph = st / tele4
				face_toward(player_pos(), dt, 10.0)
				_leap_to = player_pos()
			elif st < tele4 + air:
				telegraph = 0.0
				var k := (st - tele4) / air
				var p := _leap_from.lerp(_leap_to, k)
				p.y = lerpf(_leap_from.y, _leap_to.y, k) + sin(k * PI) * (4.0 + 2.0 * s)
				global_position = p
				velocity = Vector3.ZERO
			elif not did_hit:
				did_hit = true
				var c := global_position
				var r := 3.2 * s
				g.combat.enemy_aoe(self, c, r, damage * 1.4, 11.0, 2.5, false)
				g.fx.dust(c, 30, r * 0.5, Color(0.8, 0.75, 0.65), 7.0)
				g.fx.ring(c, 1.0, 40, Color(3.0, 2.4, 0.8), 8.0)
				Audio.play("boom", 0.0, 1.2)
				g.cam.add_trauma(0.45)
				_leap_from = global_position
			elif st > tele4 + air + 0.7:
				_end(0.5)
		"sweep":
			var tele5 := 1.0 * aggr
			if st < tele5:
				telegraph = st / tele5
				spear_mat.emission_energy_multiplier = 1.5 + telegraph * 5.0
				face_toward(player_pos(), dt, 3.0)
			elif not did_hit and st > tele5 + 0.15:
				did_hit = true
				telegraph = 0.0
				Audio.play("whoosh_big", 3.0, 0.6)
				g.combat.enemy_melee(self, global_position, fwd(), 11.0, 230.0, damage * 1.5, 15.0, 1.3)
				g.cam.add_trauma(0.4)
			elif st > tele5 + 1.0:
				_end(0.5)
		"stomp":
			var tele6 := 1.0 * aggr
			if st < tele6:
				telegraph = st / tele6
			elif not did_hit:
				did_hit = true
				telegraph = 0.0
				var sw := Effects.Shockwave.new()
				sw.damage = damage
				sw.source = self
				sw.max_r = 20.0
				sw.speed = 12.0
				g.level.root.add_child(sw)
				sw.global_position = global_position + Vector3.UP * 0.1
				Audio.play("boom", 3.0, 0.8)
				g.cam.add_trauma(0.7)
				g.fx.dust(global_position, 50, 3.0, Color(0.8, 0.75, 0.65), 9.0)
			elif st > tele6 + 1.0:
				_end(0.4)
		"lightning":
			if st < 1.2:
				telegraph = 1.0
				spear_mat.emission_energy_multiplier = 8.0
			else:
				telegraph = 0.0
				var due := int((st - 1.2) / 0.2)
				while _strikes < mini(due, 16):
					_spawn_lightning(_strikes % 3 == 0)
					_strikes += 1
				if st > 1.2 + 16 * 0.2 + 0.5:
					lightning_cd = 11.0
					_end(0.3)


func _spawn_lightning(at_player: bool) -> void:
	var c := Game.inst.level.arena_center
	var pos: Vector3
	if at_player:
		pos = player_pos()
	else:
		var a := _rng.randf() * TAU
		pos = c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 13.0)
	pos.y = c.y
	var ls := Effects.LightningStrike.new()
	ls.damage = damage * 1.1
	ls.source = self
	Game.inst.level.root.add_child(ls)
	ls.global_position = pos


# --- Kalkan: önden gelen hafif vuruşları karşılar --------------------------------------
func _pre_hit(info: Dictionary) -> String:
	if phase == 1 and (es == ES.CHASE or es == ES.RECOVER) and not info.get("heavy", false):
		var from: Vector3 = info.get("from", player_pos())
		var to := from - global_position
		to.y = 0.0
		if to.length() > 0.01 and fwd().dot(to.normalized()) > 0.4 and _rng.randf() < 0.45:
			if _rng.randf() < 0.5:
				call_deferred("_begin", "bash")
			return "blocked"
	return ""


func take_hit(info: Dictionary) -> String:
	if final_ready:
		return "immune"
	var r := super.take_hit(info)
	if dead:
		return r
	if hp <= 1.0 and phase == 2:
		_enter_final()
	return r


## Can bitti ama ölmedi: diz çöker, F ile final infazı beklenir.
func die(info: Dictionary = {}) -> void:
	if not final_ready and phase == 2:
		hp = 1.0
		_enter_final()
		return
	if not final_ready and phase == 1:
		hp = max_hp * 0.5
		start_phase_two()
		return
	super.die(info)


func _enter_final() -> void:
	if final_ready:
		return
	final_ready = true
	hp = 1.0
	stun = max_stun
	set_state(ES.STUNNED)
	f_icon.visible = true
	telegraph = 0.0
	Game.inst.combat.release_token(self)
	Game.inst.ui.toast("F - SON DARBE", 5.0)
	Audio.play("roar_pain", 2.0, 1.2)


func can_execute() -> bool:
	return es == ES.STUNNED and not dead and not transitioning


func execution_time() -> float:
	return 3.0 if final_ready else 1.6


func get_execute_anchor(p: Node3D) -> Vector3:
	var to := p.global_position - global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.1 else fwd()
	return global_position + dir * (radius + 1.0) + Vector3.UP * (height * 0.55 - 1.0)


func begin_execution(p: Node) -> void:
	super.begin_execution(p)
	if final_ready:
		Game.inst.final_execution_start(self)


func execution_hit(_p: Node3D) -> void:
	var g := Game.inst
	g.fx.sparks(global_position + Vector3.UP * height * 0.6, 60, Color(3.0, 2.5, 0.8), 14.0)
	Audio.play("execute", 3.0)
	g.hitstop(0.18)
	g.cam.add_trauma(0.7)
	if final_ready:
		hp = 0.0
		g.ui.flash_white(1.0)
		super.die({})
		return
	hp -= max_hp * 0.1
	stun = 0.0
	flash = 0.2
	if phase == 1 and hp <= max_hp * 0.5:
		start_phase_two()
		return
	recover_time = 1.0
	set_state(ES.RECOVER)


# --- 2. aşama: devleşme + arena parçalanması ---------------------------------------------
func start_phase_two() -> void:
	super.start_phase_two()
	Game.inst.level.break_arena()


func _special_update(dt: float) -> void:
	face_toward(player_pos(), dt, 2.0)
	if special == "phase2":
		var k := clampf((st - 0.5) / 2.0, 0.0, 1.0)
		size_k = lerpf(1.0, 2.8, k * k * (3.0 - 2.0 * k))
		model.scale = Vector3.ONE * size_k
		if int(st * 10.0) % 4 == 0:
			Game.inst.cam.add_trauma(0.05)
		if k >= 1.0 and radius < 1.3:
			radius = 1.4
			height = 2.3 * 2.8
			move_speed = 4.0
			turn_speed = 3.0
			if _cs != null:
				var cap := CapsuleShape3D.new()
				cap.radius = radius
				cap.height = height
				_cs.shape = cap
				_cs.position.y = height * 0.5
			f_icon.position.y = height + 0.75


# --- Animasyon -------------------------------------------------------------------------
func _animate(dt: float) -> void:
	var sp := desired.length()
	var ph := Time.get_ticks_msec() * 0.001 * (sp * 1.6 + 0.5)
	var s := sin(ph * 3.0)
	var amp := clampf(sp / 5.0, 0.0, 1.0) * 0.8
	var t := {
		"torso": Vector3(-0.1, 0.2, 0), "head": Vector3.ZERO,
		"ua_l": Vector3(1.0, 0, -0.1), "la_l": Vector3(1.2, 0, 0),
		"ua_r": Vector3(0.4, 0, 0.25), "la_r": Vector3(0.9, 0, 0),
		"ul_l": Vector3(0.35 + s * amp, 0, -0.1), "ll_l": Vector3(-0.35, 0, 0),
		"ul_r": Vector3(-0.25 - s * amp, 0, 0.1), "ll_r": Vector3(-0.3, 0, 0),
	}
	var follow := 14.0
	if es == ES.ATTACK:
		follow = 22.0
		match attack_name:
			"combo":
				t["ua_r"] = Vector3(1.5, 0, 0.0) if telegraph == 0.0 else Vector3(0.6, 0, 0.5)
				t["la_r"] = Vector3(0.0, 0, 0) if telegraph == 0.0 else Vector3(1.6, 0, 0)
				t["torso"] = Vector3(-0.2, -0.3 if telegraph == 0.0 else 0.4, 0)
			"bash":
				t["ua_l"] = Vector3(1.5, 0, 0.3)
				t["la_l"] = Vector3(0.3, 0, 0)
				t["torso"] = Vector3(-0.3, -0.5, 0)
			"throw":
				t["ua_r"] = Vector3(2.8, 0, 0.3) if not _thrown else Vector3(1.2, 0, 0)
				t["torso"] = Vector3(0.2, 0.4, 0) if not _thrown else Vector3(-0.3, -0.3, 0)
			"spin":
				t["torso"] = Vector3(0, -1.3 if not did_hit else 1.3, 0)
				t["ua_r"] = Vector3(1.4, 0, 1.2)
			"leap", "slam":
				t["ua_r"] = Vector3(2.8, 0, 0.2) if not did_hit else Vector3(0.5, 0, 0)
				t["torso"] = Vector3(0.2, 0, 0) if not did_hit else Vector3(-0.6, 0, 0)
			"sweep":
				t["torso"] = Vector3(0, -1.3 if not did_hit else 1.3, 0)
				t["ua_r"] = Vector3(1.3, 0, 1.4) if not did_hit else Vector3(1.4, 0, -0.5)
			"stomp", "lightning":
				t["ua_r"] = Vector3(3.0, 0, 0.2)
				t["head"] = Vector3(0.4, 0, 0)
				t["ul_r"] = Vector3(1.0 if not did_hit else 0.0, 0, 0)
	elif es == ES.STUNNED or es == ES.EXECUTED:
		t["torso"] = Vector3(-0.6, 0, 0)
		t["head"] = Vector3(-0.3, 0, 0)
		t["ul_l"] = Vector3(1.5, 0, 0)
		t["ll_l"] = Vector3(-1.6, 0, 0)
		t["ul_r"] = Vector3(0.0, 0, 0)
		t["ll_r"] = Vector3(-1.6, 0, 0)
	elif es == ES.SPECIAL:
		t["ua_l"] = Vector3(0.6, 0, -1.3)
		t["ua_r"] = Vector3(0.6, 0, 1.3)
		t["head"] = Vector3(0.5, 0, 0)
	var k := 1.0 - exp(-follow * dt)
	for key in t:
		var n: Node3D = j[key]
		n.rotation = n.rotation.lerp(t[key], k)
	var body: Node3D = j["body"]
	var low := 0.35 if (es == ES.STUNNED or es == ES.EXECUTED) else 0.0
	body.position.y = lerpf(body.position.y, 1.05 - low, 1.0 - exp(-8.0 * dt))
	eye_mat.emission_energy_multiplier = 5.0 + telegraph * 8.0
	if dead:
		model.rotation.x = lerpf(model.rotation.x, -1.45, 1.0 - exp(-1.5 * dt))
