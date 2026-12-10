class_name SkeletonSoldier
extends Enemy
## İskelet Asker: kılıç ve kalkan taşır, gruplar halinde gelir.
## Kalkan önden gelen hafif saldırıları engeller; ağır saldırı (zincir, havaya kaldırma,
## yere çakılma) kalkanı kırar. Saldırmadan önce kılıcını kaldırır, gözleri ve kılıcı
## kızıl parlar (telegraph).

var shield_intact := true
var has_shield := true
var has_sword := true
var shield: Node3D
var sword_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var j: Dictionary = {}
var hands: Dictionary = {}
var walk_phase := 0.0
var tele_time := 0.6


func _init() -> void:
	display_name = "İskelet Asker"
	max_hp = 45.0
	max_stun = 35.0
	stun_time = 4.0
	radius = 0.42
	height = 1.9
	move_speed = 3.4
	damage = 12.0
	attack_range = 2.1
	attack_cooldown = 1.8
	soul_value = 20


func _build() -> void:
	var bone := StandardMaterial3D.new()
	bone.albedo_color = Color(0.82, 0.78, 0.66)
	bone.roughness = 0.7
	flash_mats.append(bone)
	var rust := Builder.mat(Color(0.36, 0.22, 0.12), 0.6, 0.6)
	var cloth := Builder.mat(Color(0.22, 0.08, 0.06), 0.95)
	eye_mat = Builder.emissive(Color(1.0, 0.35, 0.05), 3.0)
	sword_mat = StandardMaterial3D.new()
	sword_mat.albedo_color = Color(0.45, 0.42, 0.4)
	sword_mat.metallic = 0.8
	sword_mat.roughness = 0.4
	sword_mat.emission_enabled = true
	sword_mat.emission = Color(1.0, 0.12, 0.02)
	sword_mat.emission_energy_multiplier = 0.0

	var hips := Builder.pivot(model, Vector3(0, 0.95, 0))
	j["hips"] = hips
	Builder.box(hips, Vector3(0.34, 0.12, 0.18), bone)
	Builder.box(hips, Vector3(0.38, 0.36, 0.04), cloth, Vector3(0, -0.2, -0.1), Vector3(0.1, 0, 0))
	var torso := Builder.pivot(hips, Vector3(0, 0.06, 0))
	j["torso"] = torso
	Builder.cyl(torso, 0.035, 0.045, 0.4, bone, Vector3(0, 0.2, 0.03), Vector3.ZERO, 6)
	for i in 4:
		Builder.box(torso, Vector3(0.38 - i * 0.025, 0.035, 0.24), bone, Vector3(0, 0.28 + i * 0.075, 0))
	Builder.box(torso, Vector3(0.5, 0.08, 0.16), rust, Vector3(0, 0.6, 0))
	var head := Builder.pivot(torso, Vector3(0, 0.66, 0))
	j["head"] = head
	Builder.sphere(head, 0.15, bone, Vector3(0, 0.14, 0), Vector3(0.9, 1.0, 1.0), 10)
	Builder.box(head, Vector3(0.13, 0.06, 0.1), bone, Vector3(0, 0.02, -0.06))
	Builder.sphere(head, 0.03, eye_mat, Vector3(-0.05, 0.15, -0.12), Vector3.ONE, 6)
	Builder.sphere(head, 0.03, eye_mat, Vector3(0.05, 0.15, -0.12), Vector3.ONE, 6)
	Builder.cyl(head, 0.14, 0.165, 0.13, rust, Vector3(0, 0.25, 0), Vector3.ZERO, 10)
	Builder.box(head, Vector3(0.03, 0.14, 0.3), Builder.mat(Color(0.5, 0.06, 0.04)), Vector3(0, 0.36, 0))

	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ua := Builder.pivot(torso, Vector3(0.25 * sx, 0.57, 0))
		Builder.cyl(ua, 0.035, 0.03, 0.3, bone, Vector3(0, -0.15, 0), Vector3.ZERO, 6)
		var la := Builder.pivot(ua, Vector3(0, -0.3, 0))
		Builder.cyl(la, 0.03, 0.025, 0.28, bone, Vector3(0, -0.14, 0), Vector3.ZERO, 6)
		var hand := Builder.pivot(la, Vector3(0, -0.28, 0))
		Builder.box(hand, Vector3(0.07, 0.08, 0.07), bone)
		j["ua_" + side] = ua
		j["la_" + side] = la
		hands[side] = hand
		if side == "r" and has_sword:
			Builder.box(hand, Vector3(0.16, 0.03, 0.04), rust, Vector3(0, 0, -0.06))
			Builder.box(hand, Vector3(0.06, 0.015, 0.8), sword_mat, Vector3(0, 0, -0.48))
	# Kalkan: gövdenin önünde, sol kolla tutulur
	shield_intact = has_shield
	shield = Builder.pivot(torso, Vector3(-0.2, 0.38, -0.3))
	shield.visible = has_shield
	Builder.cyl(shield, 0.34, 0.34, 0.05, Builder.mat(Color(0.5, 0.32, 0.14), 0.4, 0.8), Vector3.ZERO, Vector3(PI / 2.0, 0, 0), 14)
	Builder.cyl(shield, 0.1, 0.12, 0.08, rust, Vector3(0, 0, -0.04), Vector3(PI / 2.0, 0, 0), 8)
	Builder.torus(shield, 0.3, 0.36, Builder.mat(Color(0.3, 0.2, 0.1), 0.5, 0.7), Vector3.ZERO, Vector3(PI / 2.0, 0, 0), true)

	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ul := Builder.pivot(hips, Vector3(0.1 * sx, -0.04, 0))
		Builder.cyl(ul, 0.04, 0.035, 0.45, bone, Vector3(0, -0.22, 0), Vector3.ZERO, 6)
		var ll := Builder.pivot(ul, Vector3(0, -0.45, 0))
		Builder.cyl(ll, 0.035, 0.03, 0.44, bone, Vector3(0, -0.22, 0), Vector3.ZERO, 6)
		Builder.box(ll, Vector3(0.09, 0.05, 0.2), bone, Vector3(0, -0.45, -0.04))
		j["ul_" + side] = ul
		j["ll_" + side] = ll


# --- Saldırı: kılıcı kaldır (uyarı) → aşağı indir → toparlan -------------------------------
func _attack_update(dt: float) -> void:
	var tele := tele_time * Game.inst.aggression_mult()
	if st < tele:
		face_toward(player_pos(), dt, 8.0)
		telegraph = st / tele
	elif st < tele + 0.2:
		telegraph = 0.0
		desired = fwd() * 3.0
		if not did_hit and st > tele + 0.06:
			did_hit = true
			Audio.play("swing_enemy", -4.0)
			Game.inst.combat.enemy_melee(self, global_position, fwd(), attack_range + 0.3, 100.0, damage, 5.0)
	elif st > tele + 0.85:
		if _rng.randf() < 0.35:
			Game.inst.combat.release_token(self)
			cooldown = attack_cooldown * Game.inst.aggression_mult()
			set_state(ES.RETREAT)
		else:
			end_attack()


# --- Kalkan ---------------------------------------------------------------------------
func _pre_hit(info: Dictionary) -> String:
	if not shield_intact:
		return ""
	if not (es == ES.PATROL or es == ES.IDLE or es == ES.ALERT or es == ES.CHASE or es == ES.RETREAT):
		return ""
	var from: Vector3 = info.get("from", player_pos())
	var to := from - global_position
	to.y = 0.0
	if to.length() < 0.01 or fwd().dot(to.normalized()) < 0.3:
		return ""
	if info.get("heavy", false):
		_break_shield()
		info["dmg"] = float(info["dmg"]) * 0.5
		return ""
	stun = minf(max_stun, stun + float(info.get("stun", 5.0)) * 0.5)
	knock_vel = -to.normalized() * 1.5
	bar_show = 4.0
	last_hit_t = 0.0
	if stun >= max_stun:
		enter_stun()
	return "blocked"


func _break_shield() -> void:
	shield_intact = false
	Audio.play("shield_break")
	Game.inst.fx.sparks(shield.global_position, 26, Color(3.0, 1.8, 0.5), 9.0)
	var deb := Effects.Debris.new()
	Game.inst.level.root.add_child(deb)
	deb.global_position = shield.global_position
	deb.ground_y = global_position.y + 0.1
	deb.vel = -fwd() * 5.0 + Vector3.UP * 5.0
	shield.reparent(deb)
	Game.inst.ui.popup("KALKAN KIRILDI", global_position + Vector3.UP * 2.3, Color(1.0, 0.7, 0.3))
	set_state(ES.HURT)


# --- Animasyon ------------------------------------------------------------------------
func _animate(dt: float) -> void:
	var sp := desired.length()
	walk_phase += dt * (sp * 2.4 + 0.5)
	var s := sin(walk_phase)
	var amp := clampf(sp / 3.0, 0.0, 1.0) * 0.7
	var t := {
		"torso": Vector3(-0.05, 0, 0), "head": Vector3.ZERO,
		"ua_l": Vector3(1.0, 0, 0.2), "la_l": Vector3(0.6, 0, 0),
		"ua_r": Vector3(0.3 + -s * amp * 0.5, 0, 0.2), "la_r": Vector3(0.6, 0, 0),
		"ul_l": Vector3(s * amp, 0, 0), "ll_l": Vector3(-0.1 - maxf(0.0, cos(walk_phase)) * amp * 1.2, 0, 0),
		"ul_r": Vector3(-s * amp, 0, 0), "ll_r": Vector3(-0.1 - maxf(0.0, -cos(walk_phase)) * amp * 1.2, 0, 0),
	}
	if not shield_intact or es == ES.STUNNED:
		t["ua_l"] = Vector3(0.2 + s * amp * 0.5, 0, -0.2)
	var follow := 12.0
	match es:
		ES.ATTACK:
			follow = _attack_pose(t)
		ES.HURT:
			t["torso"] = Vector3(0.45, 0, 0.1)
			t["head"] = Vector3(0.4, 0, 0)
			follow = 20.0
		ES.STUNNED, ES.EXECUTED:
			t["torso"] = Vector3(-0.6, 0, 0.15)
			t["head"] = Vector3(-0.5, 0.3, 0)
			t["ua_r"] = Vector3(0.0, 0, 0.1)
			t["ul_l"] = Vector3(0.6, 0, 0)
			t["ll_l"] = Vector3(-1.0, 0, 0)
			t["ul_r"] = Vector3(0.4, 0, 0)
			t["ll_r"] = Vector3(-0.9, 0, 0)
			t["head"] = Vector3(-0.5, 0.3 + sin(st * 3.0) * 0.1, 0)
		ES.ALERT:
			t["head"] = Vector3(0.3, sin(st * 20.0) * 0.2, 0)
	var k := 1.0 - exp(-follow * dt)
	for key in j:
		if key == "hips":
			continue
		var n: Node3D = j[key]
		n.rotation = n.rotation.lerp(t.get(key, Vector3.ZERO), k)
	var hips: Node3D = j["hips"]
	var low := 0.0
	if es == ES.STUNNED or es == ES.EXECUTED:
		low = 0.25
	hips.position.y = lerpf(hips.position.y, 0.95 - low + absf(cos(walk_phase)) * 0.03 * amp, 1.0 - exp(-10.0 * dt))
	# Uyarı parlaması
	eye_mat.emission_energy_multiplier = 3.0 + telegraph * 10.0
	eye_mat.emission = Color(1.0, 0.35, 0.05).lerp(Color(1.0, 0.05, 0.0), telegraph)
	sword_mat.emission_energy_multiplier = telegraph * 5.0


## Saldırı pozu (alt sınıflar değiştirebilir). Takip hızını döndürür.
func _attack_pose(t: Dictionary) -> float:
	var tele := tele_time * Game.inst.aggression_mult()
	if st < tele:
		t["ua_r"] = Vector3(2.7, 0, 0.25)
		t["la_r"] = Vector3(0.6, 0, 0)
		t["torso"] = Vector3(0.2, -0.3, 0)
		t["ul_r"] = Vector3(-0.3, 0, 0)
		t["ul_l"] = Vector3(0.35, 0, 0)
		t["ll_l"] = Vector3(-0.4, 0, 0)
		return 12.0
	t["ua_r"] = Vector3(0.7, 0, -0.1)
	t["la_r"] = Vector3(0.0, 0, 0)
	t["torso"] = Vector3(-0.4, 0.3, 0)
	t["ul_l"] = Vector3(0.6, 0, 0)
	t["ll_l"] = Vector3(-0.6, 0, 0)
	t["ul_r"] = Vector3(-0.4, 0, 0)
	return 30.0


func _on_death() -> void:
	eye_mat.emission_energy_multiplier = 0.0
	sword_mat.emission_energy_multiplier = 0.0
