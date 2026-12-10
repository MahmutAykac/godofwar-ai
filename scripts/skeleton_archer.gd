class_name SkeletonArcher
extends SkeletonSoldier
## İskelet Okçu: uzaktan ok atar, oyuncu yaklaşınca kaçar. Kalkanı ve kılıcı yoktur.
## Uyarı: yayı gerer, gözleri ve ok ucu kızarır.

var bow: Node3D
var arrow_glow: StandardMaterial3D
var _shot := false


func _init() -> void:
	super._init()
	display_name = "İskelet Okçu"
	has_shield = false
	has_sword = false
	max_hp = 30.0
	max_stun = 25.0
	move_speed = 3.8
	damage = 9.0
	attack_range = 20.0
	attack_cooldown = 2.2
	sight_range = 22.0
	tele_time = 0.85
	soul_value = 18


func _build() -> void:
	super._build()
	var wood := Builder.mat(Color(0.32, 0.2, 0.1), 0.8)
	var hand_l: Node3D = hands["l"]
	bow = Builder.pivot(hand_l, Vector3(0, -0.02, 0))
	for i in 5:
		var a := -0.9 + i * 0.45
		Builder.box(bow, Vector3(0.04, 0.3, 0.04), wood, Vector3(0, sin(a) * 0.55, -cos(a) * 0.18 - 0.05), Vector3(-a, 0, 0))
	Builder.box(bow, Vector3(0.01, 1.05, 0.01), Builder.unshaded(Color(0.9, 0.85, 0.7)), Vector3(0, 0, 0.08))
	arrow_glow = Builder.emissive(Color(1.0, 0.25, 0.02), 0.0)
	Builder.box(hands["r"], Vector3(0.05, 0.05, 0.12), arrow_glow, Vector3(0, 0, -0.1))


func _chase(dt: float) -> void:
	var p := Game.inst.player
	if p == null or p.is_dead():
		set_state(ES.PATROL)
		return
	var d := dist_player()
	face_toward(player_pos(), dt)
	if d > sight_range * 2.0:
		set_state(ES.PATROL)
		return
	var dir := to_player().normalized()
	if d < 6.0:
		desired = -dir * move_speed  # yaklaşınca kaç
	elif d > 16.0:
		desired = dir * move_speed * 0.8
	else:
		desired = dir.cross(Vector3.UP) * strafe_sign * move_speed * 0.3
	if cooldown <= 0.0 and d > 3.5 and d < attack_range:
		start_attack()
		_shot = false


func _attack_update(dt: float) -> void:
	var tele := tele_time * Game.inst.aggression_mult()
	face_toward(player_pos(), dt, 10.0)
	if st < tele:
		telegraph = st / tele
	elif not _shot:
		_shot = true
		telegraph = 0.0
		_fire()
	elif st > tele + 0.5:
		end_attack()


func _fire() -> void:
	var pr := Effects.Projectile.new()
	pr.shape = "arrow"
	pr.radius = 0.25
	pr.grav = 3.0
	pr.damage = damage
	pr.knock = 3.0
	pr.source = self
	var start := global_position + Vector3.UP * 1.45 + fwd() * 0.5
	var p := Game.inst.player
	var target := player_pos() + Vector3.UP * 1.0 + (p.velocity * 0.25 if p != null else Vector3.ZERO)
	var T := maxf(0.15, start.distance_to(target) / 24.0)
	var v := (target - start) / T
	v.y += 0.5 * pr.grav * T
	pr.vel = v
	Game.inst.level.root.add_child(pr)
	pr.global_position = start
	Audio.play("swing", -6.0, 1.6)


func _attack_pose(t: Dictionary) -> float:
	t["ua_l"] = Vector3(1.55, 0, -0.1)
	t["la_l"] = Vector3(0.0, 0, 0)
	t["ua_r"] = Vector3(1.5, 0, -0.5)
	t["la_r"] = Vector3(2.0 * telegraph, 0, 0)
	t["torso"] = Vector3(0, 0.5, 0)
	arrow_glow.emission_energy_multiplier = telegraph * 5.0
	return 14.0


func _animate(dt: float) -> void:
	super._animate(dt)
	if es != ES.ATTACK:
		arrow_glow.emission_energy_multiplier = 0.0
		var ua: Node3D = j["ua_l"]
		ua.rotation = ua.rotation.lerp(Vector3(0.6, 0, -0.2), 1.0 - exp(-8.0 * dt))
