class_name Minotaur
extends Enemy
## Minotor: büyük ve zırhlı. Balta savurur ve uzaktan koşarak boynuz saldırısı yapar.
## Uyarı: yeri eşeler, burnundan buhar çıkar, boynuzları kızarır.
## Koşarken duvara çarparsa sersemler (F ile infaz fırsatı).

var j: Dictionary = {}
var horn_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var attack_name := ""
var walk_phase := 0.0
var _charge_t := 0.0


func _init() -> void:
	display_name = "Minotor"
	max_hp = 220.0
	max_stun = 90.0
	stun_time = 4.0
	radius = 0.8
	height = 2.9
	move_speed = 3.6
	turn_speed = 4.0
	damage = 20.0
	attack_range = 3.2
	attack_cooldown = 2.0
	super_armor = true
	soul_value = 80
	alert_sound = "bull_roar"


func _build() -> void:
	var fur := StandardMaterial3D.new()
	fur.albedo_texture = Builder.noise_texture(Color(0.2, 0.12, 0.07), Color(0.38, 0.24, 0.14), 0.09, 21)
	fur.roughness = 1.0
	flash_mats.append(fur)
	var bronze := Builder.mat(Color(0.55, 0.36, 0.15), 0.35, 0.85)
	var dark := Builder.mat(Color(0.12, 0.09, 0.07), 0.9)
	horn_mat = Builder.emissive(Color(1.0, 0.2, 0.05), 0.0, Color(0.85, 0.8, 0.7))
	eye_mat = Builder.emissive(Color(1.0, 0.2, 0.05), 3.0)
	var hips := Builder.pivot(model, Vector3(0, 1.3, 0))
	j["hips"] = hips
	Builder.box(hips, Vector3(0.8, 0.5, 0.55), dark, Vector3(0, -0.1, 0))
	var torso := Builder.pivot(hips, Vector3(0, 0.15, 0))
	j["torso"] = torso
	Builder.sphere(torso, 0.6, fur, Vector3(0, 0.55, 0), Vector3(1.2, 1.0, 0.85), 12)
	Builder.box(torso, Vector3(1.0, 0.5, 0.65), bronze, Vector3(0, 0.75, -0.05))
	Builder.sphere(torso, 0.3, bronze, Vector3(-0.72, 0.95, 0), Vector3(1, 0.6, 1), 8)
	Builder.sphere(torso, 0.3, bronze, Vector3(0.72, 0.95, 0), Vector3(1, 0.6, 1), 8)
	var head := Builder.pivot(torso, Vector3(0, 1.15, -0.25))
	j["head"] = head
	Builder.sphere(head, 0.3, fur, Vector3(0, 0.1, 0), Vector3(1.0, 1.0, 1.1), 10)
	Builder.box(head, Vector3(0.32, 0.26, 0.38), fur, Vector3(0, -0.02, -0.3))
	Builder.box(head, Vector3(0.28, 0.12, 0.08), dark, Vector3(0, -0.06, -0.5))
	Builder.torus(head, 0.05, 0.08, Builder.mat(Color(0.8, 0.65, 0.3), 0.3, 0.9), Vector3(0, -0.1, -0.52), Vector3(PI / 2.0, 0, 0), true)
	Builder.sphere(head, 0.04, eye_mat, Vector3(-0.15, 0.15, -0.22), Vector3.ONE, 5)
	Builder.sphere(head, 0.04, eye_mat, Vector3(0.15, 0.15, -0.22), Vector3.ONE, 5)
	for side in [-1.0, 1.0]:
		var h1 := Builder.cyl(head, 0.06, 0.1, 0.45, horn_mat, Vector3(0.38 * side, 0.3, -0.05), Vector3(0, 0, -1.1 * side), 6)
		h1.name = "horn"
		Builder.cone(head, 0.06, 0.4, horn_mat, Vector3(0.62 * side, 0.55, -0.2), Vector3(-0.6, 0, -0.3 * side), 6)
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ua := Builder.pivot(torso, Vector3(0.8 * sx, 0.9, 0))
		Builder.capsule(ua, 0.2, 0.75, fur, Vector3(0, -0.32, 0))
		var la := Builder.pivot(ua, Vector3(0, -0.65, 0))
		Builder.capsule(la, 0.18, 0.7, fur, Vector3(0, -0.3, 0))
		Builder.cyl(la, 0.21, 0.2, 0.3, bronze, Vector3(0, -0.35, 0), Vector3.ZERO, 8)
		var hand := Builder.pivot(la, Vector3(0, -0.65, 0))
		Builder.sphere(hand, 0.18, fur, Vector3.ZERO, Vector3.ONE, 6)
		j["ua_" + side] = ua
		j["la_" + side] = la
		if side == "r":
			Builder.cyl(hand, 0.05, 0.05, 1.8, Builder.mat(Color(0.3, 0.2, 0.1)), Vector3(0, 0, -0.5), Vector3(PI / 2.0, 0, 0), 6)
			var blade := Builder.emissive(Color(1.0, 0.2, 0.05), 0.0, Color(0.5, 0.5, 0.52))
			blade.metallic = 0.8
			Builder.box(hand, Vector3(0.04, 0.6, 0.45), blade, Vector3(0, 0.25, -1.2))
			Builder.box(hand, Vector3(0.04, 0.6, 0.45), blade, Vector3(0, -0.25, -1.2))
			j["axe_mat"] = blade
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ul := Builder.pivot(hips, Vector3(0.28 * sx, -0.15, 0))
		Builder.capsule(ul, 0.22, 0.7, fur, Vector3(0, -0.3, 0))
		var ll := Builder.pivot(ul, Vector3(0, -0.6, 0))
		Builder.capsule(ll, 0.16, 0.6, fur, Vector3(0, -0.25, 0))
		Builder.box(ll, Vector3(0.25, 0.18, 0.32), dark, Vector3(0, -0.55, -0.04))
		j["ul_" + side] = ul
		j["ll_" + side] = ll


func _chase(dt: float) -> void:
	var p := Game.inst.player
	if p == null or p.is_dead():
		set_state(ES.PATROL)
		return
	var d := dist_player()
	face_toward(player_pos(), dt)
	if cooldown <= 0.0:
		if d > 7.0 and d < 20.0:
			_begin("charge")
			return
		if d <= attack_range and Game.inst.combat.request_token(self):
			_begin("axe")
			return
	if d > attack_range * 0.8:
		desired = to_player().normalized() * move_speed


func _begin(aname: String) -> void:
	attack_name = aname
	start_attack()
	_charge_t = 0.0


func _attack_update(dt: float) -> void:
	var aggr := Game.inst.aggression_mult()
	var g := Game.inst
	if attack_name == "axe":
		var tele := 0.8 * aggr
		if st < tele:
			telegraph = st / tele
			face_toward(player_pos(), dt, 5.0)
		elif not did_hit and st > tele + 0.12:
			did_hit = true
			telegraph = 0.0
			Audio.play("whoosh_big", -2.0, 0.9)
			g.combat.enemy_melee(self, global_position, fwd(), attack_range + 0.4, 130.0, damage, 9.0)
		elif st > tele + 0.9:
			end_attack()
		return
	# Koşarak boynuz saldırısı
	var tele2 := 1.0 * aggr
	if st < tele2:
		telegraph = st / tele2
		face_toward(player_pos(), dt, 6.0)
		if _rng.randf() < 0.3:
			g.fx.dust(global_position + fwd() * 0.4, 1, 0.3, Color(0.35, 0.3, 0.26), 1.5)
		if st < dt * 1.5:
			Audio.play("bull_roar", -2.0)
		return
	telegraph = 1.0
	_charge_t += dt
	face_toward(player_pos(), dt, 0.8)
	desired = fwd() * 15.0
	if _rng.randf() < 0.5:
		g.fx.dust(global_position, 2, 0.5, Color(0.35, 0.3, 0.26), 2.0)
	if not did_hit and dist_player() < radius + 1.2:
		did_hit = true
		g.combat.enemy_melee(self, global_position, fwd(), 2.5, 160.0, damage * 1.3, 16.0)
	# Duvara çarpma kontrolü
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_collider() is StaticBody3D and absf(c.get_normal().y) < 0.5 and _charge_t > 0.15:
			_crash()
			return
	if _charge_t > 1.6:
		telegraph = 0.0
		end_attack()


func _crash() -> void:
	telegraph = 0.0
	Audio.play("boom", 0.0, 1.2)
	Game.inst.fx.dust(global_position + fwd() * 1.0, 30, 1.0, Color(0.4, 0.34, 0.3), 6.0)
	Game.inst.cam.add_trauma(0.5)
	Game.inst.ui.popup("DUVARA ÇARPTI!", global_position + Vector3.UP * 3.0, Color(1.0, 0.8, 0.3))
	enter_stun()
	cooldown = attack_cooldown


func _animate(dt: float) -> void:
	var sp := desired.length()
	walk_phase += dt * (sp * 1.6 + 0.4)
	var s := sin(walk_phase)
	var amp := clampf(sp / 4.0, 0.0, 1.0) * 0.7
	var t := {
		"torso": Vector3(-0.15, 0, 0), "head": Vector3(0.1, 0, 0),
		"ua_l": Vector3(0.2 - s * amp * 0.5, 0, -0.25), "la_l": Vector3(0.5, 0, 0),
		"ua_r": Vector3(0.5 + s * amp * 0.5, 0, 0.2), "la_r": Vector3(0.9, 0, 0),
		"ul_l": Vector3(s * amp, 0, 0), "ll_l": Vector3(-0.2 - maxf(0.0, cos(walk_phase)) * amp, 0, 0),
		"ul_r": Vector3(-s * amp, 0, 0), "ll_r": Vector3(-0.2 - maxf(0.0, -cos(walk_phase)) * amp, 0, 0),
	}
	var follow := 10.0
	if es == ES.ATTACK:
		if attack_name == "axe":
			if not did_hit:
				t["ua_r"] = Vector3(2.6, 0, 0.4)
				t["torso"] = Vector3(0.15, -0.4, 0)
			else:
				t["ua_r"] = Vector3(0.8, 0, -0.3)
				t["torso"] = Vector3(-0.4, 0.5, 0)
				follow = 22.0
		else:
			t["torso"] = Vector3(-0.7, 0, 0)
			t["head"] = Vector3(-0.5, 0, 0)
			if telegraph < 1.0:
				t["ul_r"] = Vector3(-0.3 + sin(st * 18.0) * 0.4, 0, 0)
	elif es == ES.STUNNED or es == ES.EXECUTED:
		t["torso"] = Vector3(-0.6, 0, 0.2)
		t["head"] = Vector3(-0.4, 0.3, 0)
		t["ul_l"] = Vector3(1.0, 0, 0)
		t["ll_l"] = Vector3(-1.4, 0, 0)
	var k := 1.0 - exp(-follow * dt)
	for key in ["torso", "head", "ua_l", "la_l", "ua_r", "la_r", "ul_l", "ll_l", "ul_r", "ll_r"]:
		var n: Node3D = j[key]
		n.rotation = n.rotation.lerp(t[key], k)
	horn_mat.emission_energy_multiplier = telegraph * 5.0
	(j["axe_mat"] as StandardMaterial3D).emission_energy_multiplier = telegraph * 4.0 if attack_name == "axe" else 0.0
	eye_mat.emission_energy_multiplier = 3.0 + telegraph * 6.0


func _on_death() -> void:
	horn_mat.emission_energy_multiplier = 0.0
	eye_mat.emission_energy_multiplier = 0.0
