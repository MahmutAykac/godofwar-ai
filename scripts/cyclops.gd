class_name Cyclops
extends Boss
## DEV KİKLOP (Bölüm 1 boss'u)
## Aşama 1: yumrukla yere vurma (şok dalgası — zıplayarak kaçılır), kaya fırlatma, tekme.
## Aşama 2: sopasını alır; geniş yatay savuruş (zıpla ya da yuvarlan), öfkelenip arenayı
##          sarsar ve gökten kayalar düşer.
## Zayıf nokta: göz — havadayken yapılan vuruşlar göze isabet eder (2x hasar + sersemletme).
## Sersemleyince F ile tırmanma infazı: Arkon başına sıçrar ve gözüne kılıç saplar.

var j: Dictionary = {}
var club: Node3D
var rock_in_hand: Node3D
var eye_mat: StandardMaterial3D
var club_mat: StandardMaterial3D
var skin_mat: StandardMaterial3D
var attack_name := ""
var think := 1.5
var rockfall_cd := 5.0
var rocks_spawned := 0
var walk_phase := 0.0
var last_step_sign := 1.0
var _thrown := false
var _fell := false


func _init() -> void:
	super._init()
	display_name = "DEV KİKLOP"
	subtitle = "Yanık Tapınağın Bekçisi"
	max_hp = 900.0
	max_stun = 160.0
	stun_time = 6.0
	radius = 1.7
	height = 6.5
	move_speed = 3.0
	turn_speed = 2.5
	damage = 18.0
	soul_value = 600
	recover_time = 1.2


# ======================================================================
#  MODEL
# ======================================================================
func _build() -> void:
	skin_mat = StandardMaterial3D.new()
	skin_mat.albedo_texture = Builder.noise_texture(Color(0.42, 0.38, 0.3), Color(0.62, 0.56, 0.45), 0.06, 11)
	skin_mat.roughness = 0.85
	flash_mats.append(skin_mat)
	var leather := Builder.mat(Color(0.3, 0.18, 0.09), 0.9)
	var bronze := Builder.mat(Color(0.55, 0.36, 0.16), 0.4, 0.8)
	var bone := Builder.mat(Color(0.85, 0.8, 0.68), 0.6)
	var dark := Builder.mat(Color(0.08, 0.05, 0.04), 0.9)
	eye_mat = Builder.emissive(Color(1.0, 0.4, 0.05), 2.5, Color(1.0, 0.6, 0.2))
	club_mat = StandardMaterial3D.new()
	club_mat.albedo_color = Color(0.3, 0.2, 0.12)
	club_mat.roughness = 0.9
	club_mat.emission_enabled = true
	club_mat.emission = Color(1.0, 0.15, 0.02)
	club_mat.emission_energy_multiplier = 0.0

	var hips := Builder.pivot(model, Vector3(0, 3.0, 0))
	j["hips"] = hips
	Builder.box(hips, Vector3(1.7, 0.9, 1.3), leather, Vector3(0, -0.25, 0))
	Builder.box(hips, Vector3(1.8, 0.2, 1.4), bronze, Vector3(0, 0.15, 0))
	Builder.box(hips, Vector3(0.7, 1.0, 0.08), leather, Vector3(0, -0.8, -0.66), Vector3(0.1, 0, 0))

	var torso := Builder.pivot(hips, Vector3(0, 0.2, 0))
	j["torso"] = torso
	Builder.sphere(torso, 1.0, skin_mat, Vector3(0, 0.6, -0.05), Vector3(1.1, 0.9, 0.95), 14)
	Builder.sphere(torso, 1.05, skin_mat, Vector3(0, 1.5, 0), Vector3(1.25, 0.85, 0.9), 14)
	Builder.sphere(torso, 0.5, skin_mat, Vector3(-1.15, 1.75, 0), Vector3.ONE, 10)
	Builder.sphere(torso, 0.5, skin_mat, Vector3(1.15, 1.75, 0), Vector3.ONE, 10)
	# Kemik kolye
	for i in 7:
		var a := -0.9 + i * 0.3
		Builder.cone(torso, 0.08, 0.3, bone, Vector3(sin(a) * 0.9, 1.6 - cos(a) * 0.15, -0.75 + absf(a) * 0.15), Vector3(PI, 0, 0), 6)

	var head := Builder.pivot(torso, Vector3(0, 2.25, -0.15))
	j["head"] = head
	Builder.sphere(head, 0.72, skin_mat, Vector3(0, 0.45, 0), Vector3(1.0, 1.05, 0.95), 14)
	Builder.sphere(head, 0.32, Builder.mat(Color(0.95, 0.92, 0.85), 0.3), Vector3(0, 0.58, -0.55), Vector3(1.0, 1.0, 0.6), 12)
	Builder.sphere(head, 0.17, eye_mat, Vector3(0, 0.58, -0.7), Vector3(1.0, 1.0, 0.5), 10)
	Builder.sphere(head, 0.07, dark, Vector3(0, 0.58, -0.76), Vector3.ONE, 6)
	Builder.box(head, Vector3(0.9, 0.16, 0.25), skin_mat, Vector3(0, 0.95, -0.52), Vector3(0.3, 0, 0))
	Builder.box(head, Vector3(0.75, 0.22, 0.4), skin_mat, Vector3(0, 0.08, -0.45))
	for i in 4:
		Builder.cone(head, 0.05, 0.16, bone, Vector3(-0.24 + i * 0.16, 0.2, -0.62), Vector3(PI, 0, 0), 5)
	Builder.cone(head, 0.16, 0.6, bone, Vector3(0, 1.2, -0.1), Vector3(-0.3, 0, 0), 8)
	Builder.sphere(head, 0.16, skin_mat, Vector3(-0.72, 0.5, 0), Vector3(0.5, 1.0, 0.8), 6)
	Builder.sphere(head, 0.16, skin_mat, Vector3(0.72, 0.5, 0), Vector3(0.5, 1.0, 0.8), 6)

	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ua := Builder.pivot(torso, Vector3(1.3 * sx, 1.7, 0))
		Builder.capsule(ua, 0.38, 1.45, skin_mat, Vector3(0, -0.65, 0))
		var la := Builder.pivot(ua, Vector3(0, -1.3, 0))
		Builder.capsule(la, 0.36, 1.35, skin_mat, Vector3(0, -0.6, 0))
		Builder.cyl(la, 0.42, 0.4, 0.5, bronze, Vector3(0, -0.75, 0), Vector3.ZERO, 12)
		var hand := Builder.pivot(la, Vector3(0, -1.3, 0))
		Builder.sphere(hand, 0.5, skin_mat, Vector3.ZERO, Vector3(1.0, 0.9, 1.1), 10)
		j["ua_" + side] = ua
		j["la_" + side] = la
		j["hand_" + side] = hand
		if side == "r":
			club = Builder.pivot(hand, Vector3(0, -0.1, 0))
			Builder.cyl(club, 0.42, 0.16, 3.4, club_mat, Vector3(0, 0, -1.6), Vector3(PI / 2.0, 0, 0), 10)
			for k in 8:
				var a2 := k * TAU / 8.0
				Builder.cone(club, 0.12, 0.45, bone, Vector3(cos(a2) * 0.4, sin(a2) * 0.4, -2.6 - (k % 2) * 0.5),
					Vector3(0, 0, a2 - PI / 2.0), 5)
			club.visible = false
			rock_in_hand = Builder.pivot(hand, Vector3(0, -0.4, 0))
			Builder.sphere(rock_in_hand, 0.75, Builder.mat(Color(0.35, 0.3, 0.27), 0.95), Vector3.ZERO, Vector3(1.0, 0.85, 0.95), 8)
			rock_in_hand.visible = false

	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ul := Builder.pivot(hips, Vector3(0.6 * sx, -0.2, 0))
		Builder.capsule(ul, 0.5, 1.6, skin_mat, Vector3(0, -0.7, 0))
		var ll := Builder.pivot(ul, Vector3(0, -1.45, 0))
		Builder.capsule(ll, 0.42, 1.5, skin_mat, Vector3(0, -0.65, 0))
		Builder.cyl(ll, 0.48, 0.46, 0.6, bronze, Vector3(0, -0.6, -0.04), Vector3.ZERO, 12)
		Builder.box(ll, Vector3(0.75, 0.3, 1.05), leather, Vector3(0, -1.35, -0.18))
		j["ul_" + side] = ul
		j["ll_" + side] = ll


func eye_position() -> Vector3:
	var head: Node3D = j["head"]
	return head.global_transform * Vector3(0, 0.58, -0.7)


# ======================================================================
#  AI
# ======================================================================
func _ai(dt: float) -> void:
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
		ES.STUNNED:
			if st > stun_time:
				stun = 0.0
				f_icon.visible = false
				Audio.play("roar", -4.0, 1.1)
				set_state(ES.CHASE)
		_:
			pass


func _think(dt: float) -> void:
	var d := dist_player()
	face_toward(player_pos(), dt, 2.2 if phase == 1 else 3.0)
	think -= dt
	rockfall_cd -= dt
	if d > 6.0:
		desired = to_player().normalized() * move_speed * (1.3 if phase == 2 else 1.0)
	if think > 0.0:
		return
	var choice := ""
	var r := _rng.randf()
	if phase == 2 and rockfall_cd <= 0.0:
		choice = "rockfall"
	elif d < 5.5:
		if phase == 1:
			choice = "kick" if r < 0.45 else "pound"
		else:
			choice = "sweep" if r < 0.55 else ("pound" if r < 0.85 else "kick")
	elif d < 11.0:
		if phase == 1:
			choice = "pound" if r < 0.6 else "throw"
		else:
			choice = "sweep" if (r < 0.5 and d < 9.5) else ("pound" if r < 0.75 else "throw")
	elif r < 0.55:
		choice = "throw"
	else:
		think = 0.6
	if choice != "":
		_begin(choice)


func _begin(aname: String) -> void:
	attack_name = aname
	set_state(ES.ATTACK)
	did_hit = false
	_thrown = false
	rocks_spawned = 0
	telegraph = 0.0
	if aname == "rockfall":
		Audio.play("roar", 2.0, 0.9)


func _end(recover: float) -> void:
	telegraph = 0.0
	club_mat.emission_energy_multiplier = 0.0
	rock_in_hand.visible = false
	recover_time = recover
	think = _rng.randf_range(0.7, 1.4) * Game.inst.aggression_mult() * (0.75 if phase == 2 else 1.0)
	set_state(ES.RECOVER)


func _ground_y() -> float:
	return global_position.y


func _attack_update(dt: float) -> void:
	var aggr := Game.inst.aggression_mult()
	var g := Game.inst
	match attack_name:
		"pound":
			var tele := 1.0 * aggr
			if st < tele:
				telegraph = st / tele
				face_toward(player_pos(), dt, 1.5)
			elif not did_hit and st > tele + 0.18:
				did_hit = true
				telegraph = 0.0
				var c := global_position + fwd() * 3.4
				c.y = _ground_y()
				var sw := Effects.Shockwave.new()
				sw.damage = damage
				sw.source = self
				sw.max_r = 15.0 if phase == 1 else 18.0
				g.level.root.add_child(sw)
				sw.global_position = c + Vector3.UP * 0.1
				g.combat.enemy_aoe(self, c, 3.2, damage * 1.3, 10.0, 2.5, false)
				g.fx.dust(c, 40, 2.0, Color(0.4, 0.34, 0.3), 8.0)
				g.fx.sparks(c + Vector3.UP * 0.3, 18, Color(3.0, 0.8, 0.15), 8.0)
				Audio.play("boom", 2.0)
				_shake_by_distance(0.8)
			elif st > tele + 0.2 + 1.1:
				_end(0.4)
		"throw":
			var tele2 := 1.15 * aggr
			if st < tele2:
				face_toward(player_pos(), dt, 3.0)
				telegraph = st / tele2
				if st > tele2 * 0.45:
					rock_in_hand.visible = true
			elif not _thrown:
				_thrown = true
				telegraph = 0.0
				rock_in_hand.visible = false
				_throw_rock()
			elif st > tele2 + 0.8:
				_end(0.3)
		"kick":
			var tele3 := 0.65 * aggr
			if st < tele3:
				telegraph = st / tele3
				face_toward(player_pos(), dt, 4.0)
			elif not did_hit and st > tele3 + 0.1:
				did_hit = true
				telegraph = 0.0
				Audio.play("whoosh_big", 0.0, 0.7)
				g.combat.enemy_melee(self, global_position, fwd(), 5.8, 100.0, damage * 1.1, 14.0, 2.5)
			elif st > tele3 + 0.9:
				_end(0.3)
		"sweep":
			var tele4 := 1.1 * aggr
			if st < tele4:
				telegraph = st / tele4
				club_mat.emission_energy_multiplier = telegraph * 4.0
				face_toward(player_pos(), dt, 3.0)
			elif not did_hit and st > tele4 + 0.15:
				did_hit = true
				telegraph = 0.0
				club_mat.emission_energy_multiplier = 0.0
				Audio.play("whoosh_big", 3.0, 0.6)
				g.fx.dust(global_position + fwd() * 5.0, 20, 4.0, Color(0.4, 0.34, 0.3), 6.0)
				# Alçak, geniş savuruş: havadaysan üstünden geçer
				g.combat.enemy_melee(self, global_position, fwd(), 10.5, 230.0, damage * 1.5, 15.0, 1.3)
				_shake_by_distance(0.4)
			elif st > tele4 + 1.1:
				_end(0.5)
		"rockfall":
			if st < 1.5:
				telegraph = 1.0
				if int(st * 10.0) % 3 == 0:
					_shake_by_distance(0.15)
			else:
				telegraph = 0.0
				var due := int((st - 1.5) / 0.22)
				while rocks_spawned < mini(due, 14):
					_spawn_falling_rock(rocks_spawned % 3 == 0)
					rocks_spawned += 1
				if st > 1.5 + 14 * 0.22 + 0.6:
					rockfall_cd = 13.0
					_end(0.2)
		_:
			_end(0.2)


func _throw_rock() -> void:
	var pr := Effects.Projectile.new()
	pr.radius = 0.75
	pr.damage = damage
	pr.knock = 9.0
	pr.aoe = 2.0
	pr.source = self
	var start: Vector3 = (j["hand_r"] as Node3D).global_position
	var p := Game.inst.player
	var target := player_pos() + (p.velocity * 0.4 if p != null else Vector3.ZERO)
	target.y = player_pos().y + 0.5
	var flat := Vector3(target.x - start.x, 0, target.z - start.z).length()
	var T := clampf(0.7 + flat / 25.0, 0.7, 1.6)
	var v := (target - start) / T
	v.y = (target.y - start.y) / T + 0.5 * pr.grav * T
	pr.vel = v
	Game.inst.level.root.add_child(pr)
	pr.global_position = start
	Audio.play("whoosh_big", 0.0, 0.8)


func _spawn_falling_rock(at_player: bool) -> void:
	var c := Game.inst.level.arena_center
	var pos: Vector3
	if at_player:
		pos = player_pos()
	else:
		var a := _rng.randf() * TAU
		pos = c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(2.0, 16.0)
	pos.y = c.y
	var fr := Effects.FallingRock.new()
	fr.damage = damage * 0.9
	fr.source = self
	Game.inst.level.root.add_child(fr)
	fr.global_position = pos


func _shake_by_distance(amount: float) -> void:
	var d := dist_player()
	Game.inst.cam.add_trauma(clampf(amount * (1.0 - d / 35.0), 0.0, 1.0))


# --- Ara sahneler ----------------------------------------------------------------------
func _special_update(dt: float) -> void:
	face_toward(player_pos(), dt, 2.0)
	if special == "phase2":
		if st > 1.7 and not club.visible:
			club.visible = true
			Audio.play("step_big", 0.0, 0.8)
			Game.inst.fx.dust((j["hand_r"] as Node3D).global_position, 20, 1.0, Color(0.4, 0.34, 0.3), 4.0)
		if st > 2.3 and st < 2.4:
			Audio.play("roar", 3.0, 0.85)
			Game.inst.cam.add_trauma(0.6)


# --- Zayıf nokta / infaz -----------------------------------------------------------------
func _pre_hit(info: Dictionary) -> String:
	if info.get("air", false) or info.get("reflected", false):
		info["dmg"] = float(info["dmg"]) * 2.0
		info["stun"] = float(info.get("stun", 5.0)) * 2.0
		return "crit"
	return ""


func get_execute_anchor(_p: Node3D) -> Vector3:
	var e := eye_position()
	return e + fwd() * 1.1 + Vector3.DOWN * 0.6


func execution_time() -> float:
	return 2.3


func begin_execution(_p: Node) -> void:
	set_state(ES.EXECUTED)
	f_icon.visible = false


func execution_hit(_p: Node3D) -> void:
	var g := Game.inst
	var ep := eye_position()
	g.fx.sparks(ep, 60, Color(3.0, 0.7, 0.1), 14.0)
	g.fx.ash(ep, 30, 1.0)
	g.fx.burst(ep, 30, Color(3.0, 2.0, 0.4), 8.0, 0.6, 0.1)
	Audio.play("execute", 2.0)
	Audio.play("roar_pain", 3.0)
	g.hitstop(0.15)
	g.cam.add_trauma(0.7)
	g.ui.popup("GÖZ!", ep, Color(1.0, 0.85, 0.3))
	eye_mat.emission_energy_multiplier = 0.3
	hp -= max_hp * 0.12
	stun = 0.0
	flash = 0.2
	if hp <= 0.0:
		die({})
		return
	if phase == 1 and hp <= max_hp * 0.5:
		start_phase_two()
		return
	recover_time = 1.6
	set_state(ES.RECOVER)


func can_execute() -> bool:
	return es == ES.STUNNED and not dead and not transitioning


# ======================================================================
#  ANİMASYON
# ======================================================================
func _animate(dt: float) -> void:
	var sp := desired.length()
	walk_phase += dt * (sp * 1.1 + 0.3)
	var s := sin(walk_phase)
	var amp := clampf(sp / 3.0, 0.0, 1.0) * 0.5
	var club_hold := phase == 2 and club.visible
	var t := {
		"torso": Vector3(-0.1 + sin(st * 1.5) * 0.03, s * 0.08 * amp, 0), "head": Vector3(0.05, 0, 0),
		"ua_l": Vector3(0.15 - s * amp * 0.6, 0, -0.3), "la_l": Vector3(0.4, 0, 0),
		"ua_r": Vector3(0.15 + s * amp * 0.6, 0, 0.3), "la_r": Vector3(0.4, 0, 0),
		"ul_l": Vector3(s * amp, 0, -0.05), "ll_l": Vector3(-0.1 - maxf(0.0, cos(walk_phase)) * amp * 1.2, 0, 0),
		"ul_r": Vector3(-s * amp, 0, 0.05), "ll_r": Vector3(-0.1 - maxf(0.0, -cos(walk_phase)) * amp * 1.2, 0, 0),
	}
	if club_hold:
		t["ua_r"] = Vector3(0.5, 0, 0.35)
		t["la_r"] = Vector3(0.9, 0, 0)
	# Adım sarsıntısı
	if amp > 0.05 and signf(s) != last_step_sign:
		last_step_sign = signf(s)
		Audio.play("step_big", -6.0)
		_shake_by_distance(0.12)
	var follow := 6.0
	var hips_y := 3.0
	var tele := telegraph
	match es:
		ES.ATTACK:
			follow = 9.0
			match attack_name:
				"pound":
					if tele > 0.0 and not did_hit:
						t["ua_l"] = Vector3(2.8, 0, -0.35)
						t["ua_r"] = Vector3(2.8, 0, 0.35)
						t["la_l"] = Vector3(0.6, 0, 0)
						t["la_r"] = Vector3(0.6, 0, 0)
						t["torso"] = Vector3(0.3, 0, 0)
						t["head"] = Vector3(0.3, 0, 0)
					else:
						t["ua_l"] = Vector3(0.9, 0, -0.1)
						t["ua_r"] = Vector3(0.9, 0, 0.1)
						t["la_l"] = Vector3(0.1, 0, 0)
						t["la_r"] = Vector3(0.1, 0, 0)
						t["torso"] = Vector3(-0.75, 0, 0)
						t["ul_l"] = Vector3(0.6, 0, -0.1)
						t["ul_r"] = Vector3(0.6, 0, 0.1)
						t["ll_l"] = Vector3(-0.9, 0, 0)
						t["ll_r"] = Vector3(-0.9, 0, 0)
						hips_y = 2.5
						follow = 16.0
				"throw":
					if not _thrown and tele < 0.45:
						t["torso"] = Vector3(-0.75, 0, 0)
						t["ua_r"] = Vector3(0.9, 0, 0.2)
						hips_y = 2.6
					elif not _thrown:
						t["torso"] = Vector3(0.25, -0.3, 0)
						t["ua_r"] = Vector3(2.9, 0, 0.3)
						t["la_r"] = Vector3(0.9, 0, 0)
					else:
						t["torso"] = Vector3(-0.35, 0.3, 0)
						t["ua_r"] = Vector3(1.3, 0, -0.1)
						t["la_r"] = Vector3(0.1, 0, 0)
						follow = 18.0
				"kick":
					if not did_hit:
						t["ul_r"] = Vector3(-0.8, 0, 0)
						t["ll_r"] = Vector3(-0.8, 0, 0)
						t["torso"] = Vector3(0.25, 0, 0)
					else:
						t["ul_r"] = Vector3(1.4, 0, 0)
						t["ll_r"] = Vector3(-0.1, 0, 0)
						t["torso"] = Vector3(0.3, 0, 0)
						follow = 18.0
				"sweep":
					if not did_hit:
						t["torso"] = Vector3(0, -1.3, 0)
						t["ua_r"] = Vector3(1.2, 0, 1.4)
						t["la_r"] = Vector3(0.2, 0, 0)
					else:
						t["torso"] = Vector3(-0.15, 1.3, 0)
						t["ua_r"] = Vector3(1.4, 0, -0.5)
						t["la_r"] = Vector3(0.0, 0, 0)
						follow = 18.0
				"rockfall":
					if st < 1.5:
						t["torso"] = Vector3(0.4, 0, 0)
						t["head"] = Vector3(0.6, 0, 0)
						t["ua_l"] = Vector3(0.7, 0, -1.2)
						t["ua_r"] = Vector3(0.7, 0, 1.2)
						t["la_l"] = Vector3(1.0, 0, 0)
						t["la_r"] = Vector3(1.0, 0, 0)
					else:
						var sl := sin(st * 9.0)
						t["ua_l"] = Vector3(2.6 if sl > 0.0 else 1.0, 0, -0.3)
						t["ua_r"] = Vector3(1.0 if sl > 0.0 else 2.6, 0, 0.3)
						t["torso"] = Vector3(-0.4, 0, 0)
		ES.SPECIAL:
			if special == "intro" or (special == "phase2" and (st < 1.2 or st > 2.2)):
				t["torso"] = Vector3(0.45, 0, 0)
				t["head"] = Vector3(0.7, 0, 0)
				t["ua_l"] = Vector3(0.8, 0, -1.3)
				t["ua_r"] = Vector3(0.8, 0, 1.3)
				t["la_l"] = Vector3(1.2, 0, 0)
				t["la_r"] = Vector3(1.2, 0, 0)
				if special == "phase2" and st > 2.2:
					t["ua_r"] = Vector3(2.9, 0, 0.3)
			else:
				t["torso"] = Vector3(-0.8, 0, 0)
				t["ua_r"] = Vector3(0.6, 0, 0.3)
				hips_y = 2.5
		ES.RECOVER:
			t["torso"] = Vector3(-0.3, 0, 0)
			t["head"] = Vector3(-0.2, 0, 0)
		ES.STUNNED, ES.EXECUTED:
			t["torso"] = Vector3(-0.7, 0, 0.1)
			t["head"] = Vector3(-0.25, 0.2 * sin(st * 2.0), 0)
			t["ua_l"] = Vector3(0.3, 0, -0.2)
			t["ua_r"] = Vector3(0.3, 0, 0.2)
			t["ul_l"] = Vector3(1.4, 0, -0.1)
			t["ll_l"] = Vector3(-2.0, 0, 0)
			t["ul_r"] = Vector3(0.6, 0, 0.1)
			t["ll_r"] = Vector3(-1.3, 0, 0)
			hips_y = 1.6
			follow = 5.0
		ES.DEAD:
			follow = 3.0
			t["ua_l"] = Vector3(0.6, 0, -1.4)
			t["ua_r"] = Vector3(0.6, 0, 1.4)
			model.rotation.x = lerpf(model.rotation.x, 1.45, 1.0 - exp(-1.2 * dt))
			if model.rotation.x > 1.3 and not _fell:
				_fell = true
				Audio.play("boom", 4.0, 0.7)
				Game.inst.fx.dust(global_position - fwd() * 4.0, 60, 4.0, Color(0.4, 0.34, 0.3), 9.0)
				Game.inst.cam.add_trauma(0.8)
	var k := 1.0 - exp(-follow * dt)
	for key in ["torso", "head", "ua_l", "la_l", "ua_r", "la_r", "ul_l", "ll_l", "ul_r", "ll_r"]:
		var n: Node3D = j[key]
		n.rotation = n.rotation.lerp(t.get(key, Vector3.ZERO), k)
	var hips: Node3D = j["hips"]
	hips.position.y = lerpf(hips.position.y, hips_y, 1.0 - exp(-6.0 * dt))
	if es != ES.EXECUTED and not dead:
		eye_mat.emission_energy_multiplier = lerpf(eye_mat.emission_energy_multiplier, 2.5 + tele * 9.0, 1.0 - exp(-8.0 * dt))
		eye_mat.emission = Color(1.0, 0.4, 0.05).lerp(Color(1.0, 0.05, 0.0), tele)


func _on_death() -> void:
	eye_mat.emission_energy_multiplier = 0.0
	club_mat.emission_energy_multiplier = 0.0
