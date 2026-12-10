class_name BronzeGuardian
extends Enemy
## Bronz Muhafız: dev zırhlı heykel. Önden gelen vuruşlar zırhta seker.
## Tek zayıf noktası sırtındaki parlayan kızıl çekirdektir: arkadan vuruşlar 1.6x hasar verir.
## Yavaş döner; yuvarlanarak arkasına geç. Saldırıları: yere vurma (şok dalgası) ve geniş savuruş.

var j: Dictionary = {}
var core_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var attack_name := ""
var walk_phase := 0.0


func _init() -> void:
	display_name = "Bronz Muhafız"
	max_hp = 380.0
	max_stun = 120.0
	stun_time = 4.5
	radius = 1.1
	height = 4.6
	move_speed = 2.2
	turn_speed = 1.4
	damage = 22.0
	attack_range = 4.2
	attack_cooldown = 2.2
	super_armor = true
	soul_value = 120
	alert_sound = "step_big"
	death_sound = "crumble"


func _build() -> void:
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color(0.6, 0.42, 0.18)
	bronze.metallic = 0.9
	bronze.roughness = 0.35
	flash_mats.append(bronze)
	var patina := Builder.mat(Color(0.25, 0.45, 0.38), 0.6, 0.5)
	core_mat = Builder.emissive(Color(1.0, 0.2, 0.05), 4.0)
	eye_mat = Builder.emissive(Color(1.0, 0.6, 0.15), 4.0)
	var hips := Builder.pivot(model, Vector3(0, 2.0, 0))
	j["hips"] = hips
	Builder.box(hips, Vector3(1.3, 0.6, 0.8), bronze)
	var torso := Builder.pivot(hips, Vector3(0, 0.3, 0))
	j["torso"] = torso
	Builder.box(torso, Vector3(1.6, 1.3, 1.0), bronze, Vector3(0, 0.7, 0))
	Builder.box(torso, Vector3(1.1, 0.5, 0.2), patina, Vector3(0, 0.9, -0.5))
	Builder.sphere(torso, 0.5, bronze, Vector3(-1.0, 1.3, 0), Vector3(1, 0.7, 1), 10)
	Builder.sphere(torso, 0.5, bronze, Vector3(1.0, 1.3, 0), Vector3(1, 0.7, 1), 10)
	# Zayıf nokta: sırttaki çekirdek
	Builder.sphere(torso, 0.3, core_mat, Vector3(0, 0.8, 0.5), Vector3(1, 1, 0.5), 10, false)
	Builder.torus(torso, 0.3, 0.42, bronze, Vector3(0, 0.8, 0.52), Vector3(PI / 2.0, 0, 0), true)
	var head := Builder.pivot(torso, Vector3(0, 1.45, 0))
	j["head"] = head
	Builder.box(head, Vector3(0.55, 0.65, 0.6), bronze, Vector3(0, 0.3, 0))
	Builder.box(head, Vector3(0.45, 0.06, 0.05), eye_mat, Vector3(0, 0.38, -0.31))
	Builder.box(head, Vector3(0.1, 0.55, 0.9), Builder.mat(Color(0.6, 0.08, 0.05)), Vector3(0, 0.75, 0))
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ua := Builder.pivot(torso, Vector3(1.05 * sx, 1.25, 0))
		Builder.cyl(ua, 0.28, 0.24, 1.1, bronze, Vector3(0, -0.5, 0), Vector3.ZERO, 10)
		var la := Builder.pivot(ua, Vector3(0, -1.05, 0))
		Builder.cyl(la, 0.25, 0.3, 1.0, bronze, Vector3(0, -0.45, 0), Vector3.ZERO, 10)
		var hand := Builder.pivot(la, Vector3(0, -1.0, 0))
		Builder.box(hand, Vector3(0.45, 0.45, 0.45), bronze)
		j["ua_" + side] = ua
		j["la_" + side] = la
		if side == "r":
			Builder.cyl(hand, 0.1, 0.1, 3.4, bronze, Vector3(0, 0, -1.4), Vector3(PI / 2.0, 0, 0), 8)
			Builder.box(hand, Vector3(0.12, 0.9, 1.4), patina, Vector3(0, 0, -3.0))
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ul := Builder.pivot(hips, Vector3(0.45 * sx, -0.2, 0))
		Builder.cyl(ul, 0.32, 0.28, 0.95, bronze, Vector3(0, -0.45, 0), Vector3.ZERO, 10)
		var ll := Builder.pivot(ul, Vector3(0, -0.9, 0))
		Builder.cyl(ll, 0.28, 0.32, 0.8, bronze, Vector3(0, -0.4, 0), Vector3.ZERO, 10)
		Builder.box(ll, Vector3(0.6, 0.25, 0.8), bronze, Vector3(0, -0.85, -0.1))
		j["ul_" + side] = ul
		j["ll_" + side] = ll


func _chase(dt: float) -> void:
	var p := Game.inst.player
	if p == null or p.is_dead():
		set_state(ES.PATROL)
		return
	var d := dist_player()
	face_toward(player_pos(), dt)
	if d <= attack_range + 1.0 and cooldown <= 0.0:
		attack_name = "slam" if _rng.randf() < 0.45 else "sweep"
		start_attack()
		return
	if d > attack_range * 0.7:
		desired = to_player().normalized() * move_speed


func _attack_update(dt: float) -> void:
	var aggr := Game.inst.aggression_mult()
	var g := Game.inst
	var tele := (1.1 if attack_name == "slam" else 0.9) * aggr
	if st < tele:
		telegraph = st / tele
		face_toward(player_pos(), dt, 1.6)
	elif not did_hit and st > tele + 0.15:
		did_hit = true
		telegraph = 0.0
		if attack_name == "slam":
			var c := global_position + fwd() * 3.2
			var sw := Effects.Shockwave.new()
			sw.damage = damage * 0.8
			sw.source = self
			sw.max_r = 9.0
			sw.speed = 9.0
			g.level.root.add_child(sw)
			sw.global_position = c + Vector3.UP * 0.1
			g.combat.enemy_aoe(self, c, 2.5, damage, 10.0, 2.5, false)
			g.fx.dust(c, 30, 1.5, Color(0.45, 0.4, 0.33), 6.0)
			Audio.play("boom", 0.0, 1.1)
			g.cam.add_trauma(0.4)
		else:
			Audio.play("whoosh_big", 0.0, 0.7)
			g.combat.enemy_melee(self, global_position, fwd(), 4.8, 200.0, damage, 12.0, 1.6)
	elif st > tele + 1.2:
		end_attack()


func _pre_hit(info: Dictionary) -> String:
	var from: Vector3 = info.get("from", player_pos())
	var to := from - global_position
	to.y = 0.0
	if to.length() > 0.01 and fwd().dot(to.normalized()) > -0.35:
		Game.inst.ui.popup("ZIRH", global_position + Vector3.UP * 3.5, Color(0.8, 0.8, 0.9))
		stun = minf(max_stun, stun + float(info.get("stun", 5.0)) * 0.15)
		return "blocked"
	info["dmg"] = float(info["dmg"]) * 1.6
	info["stun"] = float(info.get("stun", 5.0)) * 1.5
	Game.inst.fx.sparks(global_position + Vector3.UP * 3.0 - fwd() * 0.6, 14, Color(3.0, 0.6, 0.1))
	return "crit"


func get_execute_anchor(_p: Node3D) -> Vector3:
	return global_position - fwd() * 1.4 + Vector3.UP * 2.6


func _animate(dt: float) -> void:
	var sp := desired.length()
	walk_phase += dt * (sp * 1.2 + 0.2)
	var s := sin(walk_phase)
	var amp := clampf(sp / 2.0, 0.0, 1.0) * 0.4
	var t := {
		"torso": Vector3(0, 0, 0), "head": Vector3.ZERO,
		"ua_l": Vector3(0.1, 0, -0.2), "la_l": Vector3(0.3, 0, 0),
		"ua_r": Vector3(0.6, 0, 0.2), "la_r": Vector3(0.6, 0, 0),
		"ul_l": Vector3(s * amp, 0, 0), "ll_l": Vector3(-0.1, 0, 0),
		"ul_r": Vector3(-s * amp, 0, 0), "ll_r": Vector3(-0.1, 0, 0),
	}
	var follow := 6.0
	if es == ES.ATTACK:
		if attack_name == "slam":
			if not did_hit:
				t["ua_r"] = Vector3(2.8, 0, 0.2)
				t["ua_l"] = Vector3(2.8, 0, -0.2)
				t["torso"] = Vector3(0.25, 0, 0)
			else:
				t["ua_r"] = Vector3(0.9, 0, 0)
				t["ua_l"] = Vector3(0.9, 0, 0)
				t["torso"] = Vector3(-0.5, 0, 0)
				follow = 16.0
		else:
			if not did_hit:
				t["torso"] = Vector3(0, -1.1, 0)
				t["ua_r"] = Vector3(1.3, 0, 1.3)
			else:
				t["torso"] = Vector3(0, 1.1, 0)
				t["ua_r"] = Vector3(1.4, 0, -0.4)
				follow = 16.0
	elif es == ES.STUNNED or es == ES.EXECUTED:
		t["torso"] = Vector3(-0.5, 0, 0.2)
		t["head"] = Vector3(-0.4, 0, 0)
	var k := 1.0 - exp(-follow * dt)
	for key in ["torso", "head", "ua_l", "la_l", "ua_r", "la_r", "ul_l", "ll_l", "ul_r", "ll_r"]:
		var n: Node3D = j[key]
		n.rotation = n.rotation.lerp(t[key], k)
	eye_mat.emission_energy_multiplier = 4.0 + telegraph * 8.0
	core_mat.emission_energy_multiplier = 3.0 + sin(walk_phase * 3.0) * 1.0 + telegraph * 3.0


func _on_death() -> void:
	eye_mat.emission_energy_multiplier = 0.0
	core_mat.emission_energy_multiplier = 0.0
