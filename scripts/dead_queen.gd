class_name DeadQueen
extends Boss
## ÖLÜLER KRALİÇESİ (Bölüm 2 boss'u)
## Ruh kalkanı her hasarı engeller. Kalkan yalnızca Mükemmel Savuşturma (E) ile geri
## yansıtılan ruh mermileriyle kırılır (3 isabet). Kalkan düşünce kraliçe yere iner ve savunmasızdır.
## Aşama 1: havada süzülür, ruh mermisi yağdırır, iskelet çağırır.
## Aşama 2: arena zehirli suyla dolar (platformlara çık), kraliçe ışınlanarak pençe saldırısı yapar.

const SHIELD_MAX := 3

var j: Dictionary = {}
var shield_hp := SHIELD_MAX
var shield_down_t := 0.0
var shield_mesh: MeshInstance3D
var shield_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var hand_mat: StandardMaterial3D
var attack_name := ""
var think := 1.5
var summon_cd := 8.0
var orbit_a := 0.0
var float_h := 3.0
var _shots := 0
var _bob := 0.0
var _tp_done := false


func _init() -> void:
	super._init()
	display_name = "ÖLÜLER KRALİÇESİ"
	subtitle = "Yeraltı Nehrinin Hükümdarı"
	flying = true
	max_hp = 650.0
	max_stun = 120.0
	stun_time = 5.0
	radius = 0.8
	height = 3.0
	move_speed = 5.0
	damage = 14.0
	soul_value = 800
	alert_sound = "wail"
	death_sound = "wail"


func _build() -> void:
	var robe := StandardMaterial3D.new()
	robe.albedo_color = Color(0.08, 0.12, 0.1)
	robe.roughness = 0.9
	robe.cull_mode = BaseMaterial3D.CULL_DISABLED
	flash_mats.append(robe)
	var bone := Builder.mat(Color(0.78, 0.8, 0.7), 0.6)
	var gold := Builder.mat(Color(0.8, 0.6, 0.2), 0.3, 0.9)
	eye_mat = Builder.emissive(Color(0.3, 1.0, 0.5), 5.0)
	hand_mat = Builder.emissive(Color(0.3, 1.0, 0.5), 1.0, Color(0.7, 0.75, 0.65))
	var root := Builder.pivot(model, Vector3(0, 0.2, 0))
	j["root"] = root
	Builder.cone(root, 0.9, 2.0, robe, Vector3(0, 1.0, 0), Vector3(PI, 0, 0), 14)
	for i in 8:
		var a := i * TAU / 8.0
		Builder.box(root, Vector3(0.2, 0.9, 0.04), robe, Vector3(cos(a) * 0.75, -0.2, sin(a) * 0.75), Vector3(0.2 * sin(a), -a, 0.2 * cos(a)))
	var torso := Builder.pivot(root, Vector3(0, 1.9, 0))
	j["torso"] = torso
	Builder.sphere(torso, 0.34, robe, Vector3(0, 0.1, 0), Vector3(1.0, 1.0, 0.75), 10)
	for i in 3:
		Builder.box(torso, Vector3(0.36 - i * 0.04, 0.03, 0.2), bone, Vector3(0, 0.05 + i * 0.09, -0.18))
	var head := Builder.pivot(torso, Vector3(0, 0.5, 0))
	j["head"] = head
	Builder.sphere(head, 0.18, bone, Vector3(0, 0.05, 0), Vector3(0.9, 1.1, 1.0), 10)
	Builder.sphere(head, 0.035, eye_mat, Vector3(-0.06, 0.08, -0.15), Vector3.ONE, 5)
	Builder.sphere(head, 0.035, eye_mat, Vector3(0.06, 0.08, -0.15), Vector3.ONE, 5)
	Builder.cyl(head, 0.2, 0.17, 0.08, gold, Vector3(0, 0.22, 0), Vector3.ZERO, 12)
	for i in 7:
		var a2 := i * TAU / 7.0
		Builder.cone(head, 0.035, 0.28, gold, Vector3(cos(a2) * 0.18, 0.38, sin(a2) * 0.18), Vector3.ZERO, 4)
	Builder.box(head, Vector3(0.5, 0.9, 0.05), robe, Vector3(0, -0.2, 0.2), Vector3(-0.2, 0, 0))
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ua := Builder.pivot(torso, Vector3(0.32 * sx, 0.25, 0))
		Builder.cyl(ua, 0.05, 0.04, 0.6, bone, Vector3(0, -0.3, 0), Vector3.ZERO, 6)
		Builder.box(ua, Vector3(0.25, 0.6, 0.2), robe, Vector3(0.05 * sx, -0.3, 0))
		var la := Builder.pivot(ua, Vector3(0, -0.6, 0))
		Builder.cyl(la, 0.04, 0.03, 0.55, bone, Vector3(0, -0.27, 0), Vector3.ZERO, 6)
		var hand := Builder.pivot(la, Vector3(0, -0.58, 0))
		Builder.sphere(hand, 0.08, hand_mat, Vector3.ZERO, Vector3.ONE, 6)
		for c in 4:
			Builder.cone(hand, 0.015, 0.2, bone, Vector3((c - 1.5) * 0.035, -0.12, 0), Vector3(PI, 0, 0), 4)
		j["ua_" + side] = ua
		j["la_" + side] = la
		j["hand_" + side] = hand
	shield_mat = Builder.additive(Color(0.3, 1.0, 0.55, 0.22))
	shield_mesh = Builder.sphere(model, 1.6, shield_mat, Vector3(0, 1.7, 0), Vector3(1.0, 1.25, 1.0), 16, false)


# --- Kalkan ve hasar ---------------------------------------------------------------
func _pre_hit(info: Dictionary) -> String:
	if shield_down_t > 0.0:
		return ""
	if info.get("reflected", false):
		shield_hp -= 1
		Audio.play("parry", 0.0, 0.7)
		Game.inst.fx.sparks(global_position + Vector3.UP * 2.0, 30, Color(0.5, 3.0, 1.0), 10.0)
		Game.inst.cam.add_trauma(0.3)
		if shield_hp <= 0:
			_break_shield()
		else:
			Game.inst.ui.popup("KALKAN ÇATLIYOR (%d)" % shield_hp, global_position + Vector3.UP * 3.5, Color(0.5, 1.0, 0.6))
		return "immune"
	if _rng.randf() < 0.3:
		Game.inst.ui.popup("Ruh mermisini E ile yansıt!", global_position + Vector3.UP * 3.5, Color(0.6, 1.0, 0.7))
	return "immune"


func _break_shield() -> void:
	shield_down_t = 8.0
	shield_mesh.visible = false
	Audio.play("shield_break", 2.0, 0.8)
	Audio.play("wail", 0.0, 0.8)
	Game.inst.ui.popup("KALKAN KIRILDI!", global_position + Vector3.UP * 3.5, Color(1.0, 0.85, 0.3))
	Game.inst.fx.burst(global_position + Vector3.UP * 1.7, 50, Color(0.5, 3.0, 1.0), 7.0, 0.8, 0.1, 2.0)
	Game.inst.combat.release_token(self)
	if es == ES.ATTACK:
		set_state(ES.CHASE)


func _restore_shield() -> void:
	shield_hp = SHIELD_MAX
	shield_mesh.visible = true
	Audio.play("teleport", -2.0, 0.6)


func can_execute() -> bool:
	return es == ES.STUNNED and not dead and not transitioning


# --- AI -------------------------------------------------------------------------------
func _ai(dt: float) -> void:
	_bob += dt
	summon_cd -= dt
	if shield_down_t > 0.0 and es != ES.EXECUTED:
		shield_down_t -= dt
		if shield_down_t <= 0.0:
			_restore_shield()
	var ground := Game.inst.level.arena_center.y + Game.inst.level.water_level()
	var want_h := 0.4 if shield_down_t > 0.0 else float_h
	if es == ES.STUNNED or es == ES.EXECUTED:
		want_h = 0.3
	velocity.y = ((ground + want_h + sin(_bob * 1.5) * 0.25) - global_position.y) * 2.5
	match es:
		ES.SPECIAL:
			face_toward(player_pos(), dt, 3.0)
		ES.CHASE:
			_think(dt)
		ES.ATTACK:
			_attack_update(dt)
		ES.RECOVER:
			if st > recover_time:
				set_state(ES.CHASE)
		ES.STUNNED:
			if st > stun_time:
				stun = 0.0
				f_icon.visible = false
				set_state(ES.CHASE)
		_:
			pass


func _think(dt: float) -> void:
	face_toward(player_pos(), dt, 3.0)
	var c := Game.inst.level.arena_center
	if shield_down_t > 0.0:
		desired = Vector3.ZERO
		return
	orbit_a += dt * 0.3
	var target := c + Vector3(cos(orbit_a), 0, sin(orbit_a)) * 9.0
	var to := target - global_position
	to.y = 0.0
	desired = to.normalized() * minf(move_speed, to.length())
	think -= dt
	if think > 0.0:
		return
	var r := _rng.randf()
	if summon_cd <= 0.0 and _count_minions() < 3:
		_begin("summon")
	elif phase == 2 and r < 0.45:
		_begin("teleport")
	else:
		_begin("volley")


func _count_minions() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self and not e.dead:
			n += 1
	return n


func _begin(aname: String) -> void:
	attack_name = aname
	set_state(ES.ATTACK)
	did_hit = false
	_shots = 0
	_tp_done = false
	telegraph = 0.0


func _end(rec: float) -> void:
	telegraph = 0.0
	recover_time = rec
	think = _rng.randf_range(1.0, 2.0) * Game.inst.aggression_mult() * (0.7 if phase == 2 else 1.0)
	set_state(ES.RECOVER)


func _attack_update(dt: float) -> void:
	var aggr := Game.inst.aggression_mult()
	face_toward(player_pos(), dt, 4.0)
	match attack_name:
		"volley":
			var tele := 0.8 * aggr
			if st < tele:
				telegraph = st / tele
			else:
				telegraph = 0.0
				var count := 3 if phase == 1 else 5
				var due := int((st - tele) / 0.38) + 1
				while _shots < mini(due, count):
					_fire_soul()
					_shots += 1
				if _shots >= count and st > tele + count * 0.38 + 0.4:
					_end(0.4)
		"summon":
			if st < 1.2:
				telegraph = st / 1.2
			elif not did_hit:
				did_hit = true
				summon_cd = 16.0
				Audio.play("wail", 0.0, 0.9)
				for i in 2:
					var a := _rng.randf() * TAU
					var pos := player_pos() + Vector3(cos(a), 0, sin(a)) * 5.0
					pos.y = Game.inst.level.arena_center.y + 0.2
					var e := Game.inst.level.spawn_enemy("soldier", pos, 0.0)
					e.alert_now()
			elif st > 1.8:
				_end(0.5)
		"teleport":
			if st < 0.35:
				model.scale = Vector3.ONE * maxf(0.05, 1.0 - st * 3.0)
			elif not _tp_done:
				_tp_done = true
				var p := Game.inst.player
				var side := p.fwd().cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
				global_position = p.global_position + side * 3.0 + Vector3.UP * 1.0
				reset_physics_interpolation()
				Audio.play("teleport", 0.0)
				Game.inst.fx.burst(global_position + Vector3.UP * 1.5, 25, Color(0.5, 3.0, 1.0), 4.0, 0.6, 0.08, 0.0)
			elif st < 0.6:
				model.scale = Vector3.ONE * minf(1.0, (st - 0.35) * 4.0 + 0.05)
			elif st < 0.6 + 0.5 * aggr:
				model.scale = Vector3.ONE
				telegraph = (st - 0.6) / (0.5 * aggr)
			elif not did_hit:
				did_hit = true
				telegraph = 0.0
				desired = fwd() * 10.0
				Audio.play("swing_enemy", 0.0, 0.8)
				Game.inst.combat.enemy_melee(self, global_position, fwd(), 3.2, 140.0, damage * 1.3, 9.0, 3.5)
			elif st > 1.6:
				_end(0.6)


func _fire_soul() -> void:
	var pr := Effects.Projectile.new()
	pr.shape = "soul"
	pr.radius = 0.32
	pr.grav = 0.0
	pr.damage = damage
	pr.knock = 5.0
	pr.reflectable = true
	pr.source = self
	pr.life = 6.0
	var hand: Node3D = j["hand_r"] if _shots % 2 == 0 else j["hand_l"]
	var start := hand.global_position
	var target := player_pos() + Vector3.UP * 1.0
	pr.vel = (target - start).normalized() * 11.0
	Game.inst.level.root.add_child(pr)
	pr.global_position = start
	Audio.play("teleport", -8.0, 1.6)


# --- Ara sahne ve ölüm ----------------------------------------------------------------
func start_phase_two() -> void:
	super.start_phase_two()
	Game.inst.level.set_water_target(1.3)


func _on_death() -> void:
	shield_mesh.visible = false
	eye_mat.emission_energy_multiplier = 0.0
	Game.inst.level.set_water_target(0.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != self:
			e.die({})


func execution_time() -> float:
	return 1.8


func get_execute_anchor(p: Node3D) -> Vector3:
	var to := p.global_position - global_position
	to.y = 0.0
	return global_position + to.normalized() * 1.3 + Vector3.UP * 1.2


func execution_hit(_p: Node3D) -> void:
	var g := Game.inst
	g.fx.sparks(global_position + Vector3.UP * 2.0, 50, Color(0.5, 3.0, 1.0), 12.0)
	Audio.play("execute", 2.0)
	Audio.play("wail", 2.0, 0.7)
	g.hitstop(0.15)
	g.cam.add_trauma(0.6)
	hp -= max_hp * 0.15
	stun = 0.0
	flash = 0.2
	if hp <= 0.0:
		die({})
		return
	if phase == 1 and hp <= max_hp * 0.5:
		start_phase_two()
		return
	recover_time = 1.2
	set_state(ES.RECOVER)


# --- Animasyon -----------------------------------------------------------------------
func _animate(dt: float) -> void:
	var t := {
		"torso": Vector3(0.05, 0, 0), "head": Vector3(-0.1, 0, 0),
		"ua_l": Vector3(0.3, 0, -0.5), "la_l": Vector3(0.6, 0, 0),
		"ua_r": Vector3(0.3, 0, 0.5), "la_r": Vector3(0.6, 0, 0),
	}
	if es == ES.ATTACK:
		match attack_name:
			"volley":
				t["ua_l"] = Vector3(1.6, 0, -0.3)
				t["ua_r"] = Vector3(1.6 + sin(st * 12.0) * 0.3, 0, 0.3)
				t["la_l"] = Vector3(0.1, 0, 0)
				t["la_r"] = Vector3(0.1, 0, 0)
			"summon":
				t["ua_l"] = Vector3(2.6, 0, -0.6)
				t["ua_r"] = Vector3(2.6, 0, 0.6)
				t["head"] = Vector3(0.5, 0, 0)
			"teleport":
				t["ua_r"] = Vector3(2.5 if telegraph > 0.0 else 0.8, 0, 0.3)
				t["torso"] = Vector3(-0.3, 0, 0)
	elif es == ES.STUNNED or es == ES.EXECUTED or shield_down_t > 0.0:
		t["torso"] = Vector3(-0.5, 0, 0.2)
		t["head"] = Vector3(-0.4, 0, 0)
		t["ua_l"] = Vector3(0.0, 0, -0.2)
		t["ua_r"] = Vector3(0.0, 0, 0.2)
	elif es == ES.SPECIAL:
		t["ua_l"] = Vector3(2.0, 0, -1.2)
		t["ua_r"] = Vector3(2.0, 0, 1.2)
		t["head"] = Vector3(0.6, 0, 0)
	var k := 1.0 - exp(-10.0 * dt)
	for key in t:
		var n: Node3D = j[key]
		n.rotation = n.rotation.lerp(t[key], k)
	shield_mat.albedo_color.a = 0.18 + 0.06 * sin(_bob * 4.0) + 0.05 * float(SHIELD_MAX - shield_hp)
	hand_mat.emission_energy_multiplier = 1.0 + telegraph * 6.0
	if dead:
		model.rotation.x = lerpf(model.rotation.x, -1.4, 1.0 - exp(-2.0 * dt))
		model.position.y = lerpf(model.position.y, -1.5, 1.0 - exp(-0.8 * dt))
