class_name Harpy
extends Enemy
## Harpiya: uçar, oyuncunun çevresinde süzülür ve yukarıdan dalış saldırısı yapar.
## Uyarı: havada durup çığlık atar, gözleri parlar ve kanatlarını kaldırır.
## Zincir (ağır saldırı) ile vurulursa yere çekilir, birkaç saniye yerde sersem kalır.

const HOVER := 4.2

var j: Dictionary = {}
var eye_mat: StandardMaterial3D
var ground_y := 0.0
var flap := 0.0
var grounded_t := 0.0
var circle_a := 0.0
var _ground_check := 0.0
var _dive_dir := Vector3.ZERO


func _init() -> void:
	display_name = "Harpiya"
	flying = true
	max_hp = 35.0
	max_stun = 30.0
	stun_time = 3.0
	radius = 0.5
	height = 1.5
	move_speed = 6.0
	damage = 11.0
	attack_cooldown = 2.4
	sight_range = 24.0
	soul_value = 22
	alert_sound = "screech"


func _build() -> void:
	var feather := StandardMaterial3D.new()
	feather.albedo_color = Color(0.25, 0.18, 0.24)
	feather.roughness = 0.9
	flash_mats.append(feather)
	var skin := Builder.mat(Color(0.62, 0.66, 0.56), 0.8)
	var hair := Builder.mat(Color(0.1, 0.08, 0.1))
	var claw := Builder.mat(Color(0.85, 0.8, 0.7), 0.5)
	eye_mat = Builder.emissive(Color(1.0, 0.9, 0.2), 3.0)
	var body := Builder.pivot(model, Vector3(0, 0.8, 0))
	j["body"] = body
	Builder.sphere(body, 0.32, feather, Vector3.ZERO, Vector3(1.0, 1.2, 0.85), 10)
	Builder.sphere(body, 0.2, skin, Vector3(0, 0.3, -0.12), Vector3(1.1, 0.8, 0.7), 8)
	var head := Builder.pivot(body, Vector3(0, 0.5, -0.05))
	Builder.sphere(head, 0.15, skin, Vector3.ZERO, Vector3(0.9, 1.05, 1.0), 8)
	Builder.sphere(head, 0.17, hair, Vector3(0, 0.05, 0.05), Vector3(1.0, 1.0, 1.0), 8)
	Builder.box(head, Vector3(0.24, 0.5, 0.08), hair, Vector3(0, -0.2, 0.12))
	Builder.sphere(head, 0.03, eye_mat, Vector3(-0.05, 0.02, -0.13), Vector3.ONE, 5)
	Builder.sphere(head, 0.03, eye_mat, Vector3(0.05, 0.02, -0.13), Vector3.ONE, 5)
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var w := Builder.pivot(body, Vector3(0.25 * sx, 0.2, 0.05))
		var w2 := Builder.pivot(w, Vector3(0.7 * sx, 0, 0))
		Builder.box(w, Vector3(0.75, 0.05, 0.5), feather, Vector3(0.37 * sx, 0, 0.1))
		Builder.box(w2, Vector3(0.8, 0.04, 0.4), feather, Vector3(0.38 * sx, 0, 0.15))
		for f in 3:
			Builder.box(w2, Vector3(0.15, 0.03, 0.55), feather, Vector3((0.5 + f * 0.15) * sx, 0, 0.4))
		j["w_" + side] = w
		j["w2_" + side] = w2
		var leg := Builder.pivot(body, Vector3(0.12 * sx, -0.3, 0))
		Builder.cyl(leg, 0.05, 0.04, 0.45, skin, Vector3(0, -0.22, 0), Vector3.ZERO, 5)
		for c in 3:
			Builder.cone(leg, 0.03, 0.15, claw, Vector3((c - 1) * 0.05, -0.47, -0.05), Vector3(-2.2, 0, 0), 4)
		j["leg_" + side] = leg
	Builder.box(body, Vector3(0.3, 0.05, 0.5), feather, Vector3(0, -0.2, 0.4), Vector3(-0.4, 0, 0))


func _update_ground(dt: float) -> void:
	_ground_check -= dt
	if _ground_check > 0.0:
		return
	_ground_check = 0.3
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 40.0, 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		ground_y = (hit["position"] as Vector3).y
	else:
		ground_y = player_pos().y


func _hover_to(target_y: float, dt: float) -> void:
	velocity.y = lerpf(velocity.y, (target_y - global_position.y) * 3.0, 1.0 - exp(-4.0 * dt))


func _ai(dt: float) -> void:
	_update_ground(dt)
	if grounded_t > 0.0:
		grounded_t -= dt
		if grounded_t <= 0.0:
			flying = true
			f_icon.visible = false
			stun = 0.0
			set_state(ES.CHASE)
		elif es != ES.STUNNED and es != ES.EXECUTED and es != ES.HURT:
			desired = to_player().normalized() * 1.2
			face_toward(player_pos(), dt)
		super._ai(dt)
		return
	match es:
		ES.IDLE, ES.PATROL:
			_hover_to(ground_y + HOVER, dt)
			super._ai(dt)
		ES.CHASE:
			_circle(dt)
		ES.ATTACK:
			_attack_update(dt)
		ES.RECOVER:
			_hover_to(ground_y + HOVER, dt)
			desired = -to_player().normalized() * 3.0
			if st > 1.0:
				Game.inst.combat.release_token(self)
				cooldown = attack_cooldown * Game.inst.aggression_mult()
				set_state(ES.CHASE)
		ES.HURT:
			_hover_to(ground_y + HOVER - 1.0, dt)
			if st > hurt_time:
				set_state(ES.CHASE)
		ES.STUNNED:
			flying = false
			if st > stun_time:
				flying = true
				stun = 0.0
				f_icon.visible = false
				set_state(ES.CHASE)
		_:
			super._ai(dt)


func _circle(dt: float) -> void:
	var p := Game.inst.player
	if p == null or p.is_dead():
		set_state(ES.PATROL)
		return
	circle_a += dt * 0.7
	var c := player_pos() + Vector3(cos(circle_a), 0, sin(circle_a)) * 6.5
	var to := c - global_position
	to.y = 0.0
	desired = to.normalized() * minf(move_speed, to.length() * 2.0)
	face_toward(player_pos(), dt)
	_hover_to(ground_y + HOVER, dt)
	if cooldown <= 0.0 and Game.inst.combat.request_token(self):
		start_attack()


func _attack_update(dt: float) -> void:
	var tele := 0.75 * Game.inst.aggression_mult()
	if st < tele:
		if st < dt * 1.5:
			Audio.play("screech", -4.0)
		telegraph = st / tele
		face_toward(player_pos(), dt, 10.0)
		_hover_to(ground_y + HOVER + 1.0, dt)
		_dive_dir = (player_pos() + Vector3.UP * 0.8 - global_position).normalized()
	elif st < tele + 0.9:
		telegraph = 0.0
		velocity.y = _dive_dir.y * 16.0
		desired = Vector3(_dive_dir.x, 0, _dive_dir.z) * 16.0
		if not did_hit:
			var pc := player_pos() + Vector3.UP * 0.9
			if pc.distance_to(global_position + Vector3.UP * 0.7) < 1.7:
				did_hit = true
				Game.inst.combat.enemy_melee(self, global_position, fwd(), 2.2, 180.0, damage, 6.0, 3.0)
				set_state(ES.RECOVER)
		if global_position.y < ground_y + 0.8:
			set_state(ES.RECOVER)
	else:
		set_state(ES.RECOVER)


func _pre_hit(info: Dictionary) -> String:
	if flying and info.get("chain", false):
		_pull_down()
	return ""


func _pull_down() -> void:
	flying = false
	grounded_t = 3.5
	velocity.y = -14.0
	stun = minf(max_stun, stun + max_stun * 0.6)
	Game.inst.combat.release_token(self)
	Game.inst.ui.popup("YERE ÇEKİLDİ", global_position + Vector3.UP, Color(1.0, 0.7, 0.3))
	Audio.play("chain", -2.0)
	Audio.play("screech", -2.0, 0.8)


func _animate(dt: float) -> void:
	flap += dt * (14.0 if flying else 3.0)
	var a := sin(flap) * (0.8 if flying else 0.2)
	if es == ES.ATTACK and telegraph > 0.0:
		a = -0.9 + sin(flap * 2.0) * 0.1
	elif es == ES.ATTACK:
		a = 0.9
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		(j["w_" + side] as Node3D).rotation = Vector3(0, 0, a * sx)
		(j["w2_" + side] as Node3D).rotation = Vector3(0, 0, a * 0.6 * sx)
		(j["leg_" + side] as Node3D).rotation.x = 0.9 if (es == ES.ATTACK and telegraph == 0.0) else 0.2
	var body: Node3D = j["body"]
	body.rotation.x = lerpf(body.rotation.x, -0.9 if (es == ES.ATTACK and telegraph == 0.0) else 0.0, 1.0 - exp(-10.0 * dt))
	body.position.y = 0.8 + sin(flap * 0.5) * 0.06
	eye_mat.emission_energy_multiplier = 3.0 + telegraph * 10.0


func _on_death() -> void:
	flying = false
	eye_mat.emission_energy_multiplier = 0.0
