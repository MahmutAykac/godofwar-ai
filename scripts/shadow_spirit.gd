class_name ShadowSpirit
extends Enemy
## Gölge Ruhu: ışınlanır, oyuncunun arkasında belirip pençe saldırısı yapar.
## Yalnızca Öfke Modu'nda tam hasar alır; normalde vuruşlar onu sadece %20 yaralar.

var body_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var j: Dictionary = {}
var fade := 1.0
var hits_taken := 0
var _warned := 0.0
var _bob := 0.0
var _tp_done := false


func _init() -> void:
	display_name = "Gölge Ruhu"
	flying = true
	max_hp = 60.0
	max_stun = 40.0
	radius = 0.45
	height = 2.0
	move_speed = 4.0
	damage = 13.0
	attack_range = 2.2
	attack_cooldown = 2.0
	soul_value = 40
	alert_sound = "wail"
	death_sound = "wail"


func _build() -> void:
	body_mat = StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.05, 0.03, 0.1, 0.8)
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mat.emission_enabled = true
	body_mat.emission = Color(0.25, 0.1, 0.5)
	body_mat.emission_energy_multiplier = 0.6
	body_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	eye_mat = Builder.emissive(Color(0.7, 0.3, 1.0), 6.0)
	var root := Builder.pivot(model, Vector3(0, 0.3, 0))
	j["root"] = root
	Builder.cone(root, 0.5, 1.4, body_mat, Vector3(0, 0.7, 0), Vector3(PI, 0, 0), 10)
	Builder.sphere(root, 0.35, body_mat, Vector3(0, 1.4, 0), Vector3(1.0, 1.1, 0.8), 10)
	Builder.sphere(root, 0.2, body_mat, Vector3(0, 1.85, 0), Vector3(1.0, 1.2, 1.0), 8)
	Builder.cone(root, 0.24, 0.5, body_mat, Vector3(0, 2.05, 0.05), Vector3(0.3, 0, 0), 8)
	Builder.sphere(root, 0.04, eye_mat, Vector3(-0.07, 1.88, -0.17), Vector3.ONE, 5)
	Builder.sphere(root, 0.04, eye_mat, Vector3(0.07, 1.88, -0.17), Vector3.ONE, 5)
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var arm := Builder.pivot(root, Vector3(0.35 * sx, 1.55, 0))
		Builder.cyl(arm, 0.06, 0.03, 0.9, body_mat, Vector3(0, -0.45, 0), Vector3.ZERO, 5)
		for c in 3:
			Builder.cone(arm, 0.025, 0.25, eye_mat, Vector3((c - 1) * 0.04, -0.95, -0.03), Vector3(PI, 0, 0), 4)
		j["arm_" + side] = arm


func _ai(dt: float) -> void:
	_bob += dt
	velocity.y = ((player_pos().y + 0.2 + sin(_bob * 2.0) * 0.15) - global_position.y) * 3.0
	match es:
		ES.CHASE:
			var d := dist_player()
			face_toward(player_pos(), dt)
			if d > 9.0 or (cooldown <= 0.0 and d > attack_range):
				_teleport_behind()
				return
			if d > attack_range * 0.8:
				desired = to_player().normalized() * move_speed
			if d <= attack_range + 0.3 and cooldown <= 0.0:
				start_attack()
		ES.ATTACK:
			_attack_update(dt)
		ES.SPECIAL:
			# Işınlanma: kaybol → oyuncunun arkasında belir
			fade = maxf(0.0, 1.0 - st * 4.0) if st < 0.3 else minf(1.0, (st - 0.3) * 4.0)
			if st >= 0.3 and not _tp_done:
				_tp_done = true
				var p := Game.inst.player
				if p != null:
					var behind := p.global_position - p.fwd() * 2.6
					global_position = Vector3(behind.x, p.global_position.y + 0.2, behind.z)
					reset_physics_interpolation()
					face_toward(player_pos(), 1.0, 50.0)
					Game.inst.fx.burst(global_position + Vector3.UP, 20, Color(0.6, 0.2, 1.2), 3.0, 0.6, 0.08, 0.0)
			if st > 0.6:
				fade = 1.0
				start_attack()
		_:
			super._ai(dt)


func _teleport_behind() -> void:
	_tp_done = false
	set_state(ES.SPECIAL)
	Audio.play("teleport", -4.0)
	Game.inst.fx.burst(global_position + Vector3.UP, 20, Color(0.6, 0.2, 1.2), 3.0, 0.6, 0.08, 0.0)


func _attack_update(dt: float) -> void:
	var tele := 0.55 * Game.inst.aggression_mult()
	if st < tele:
		telegraph = st / tele
		face_toward(player_pos(), dt, 10.0)
	elif not did_hit and st > tele + 0.08:
		did_hit = true
		telegraph = 0.0
		desired = fwd() * 4.0
		Audio.play("swing_enemy", -4.0, 1.3)
		Game.inst.combat.enemy_melee(self, global_position, fwd(), attack_range + 0.3, 120.0, damage, 5.0)
	elif st > tele + 0.7:
		end_attack()


func _pre_hit(info: Dictionary) -> String:
	if es == ES.SPECIAL:
		return "immune"
	var p := Game.inst.player
	if p == null or not p.rage_active:
		info["dmg"] = float(info["dmg"]) * 0.2
		_warned -= 1.0
		if _warned <= 0.0:
			_warned = 4.0
			Game.inst.ui.popup("ÖFKE GEREKLİ", global_position + Vector3.UP * 2.4, Color(1.0, 0.3, 0.2))
	hits_taken += 1
	if hits_taken >= 4 and not dead:
		hits_taken = 0
		call_deferred("_teleport_behind")
	return ""


func _animate(dt: float) -> void:
	var root: Node3D = j["root"]
	root.position.y = 0.3 + sin(_bob * 2.0) * 0.1
	var reach := 0.3
	if es == ES.ATTACK:
		reach = 2.6 if telegraph > 0.0 else 1.2
	for side in ["l", "r"]:
		var arm: Node3D = j["arm_" + side]
		var sx := -1.0 if side == "l" else 1.0
		arm.rotation = arm.rotation.lerp(Vector3(reach + sin(_bob * 3.0 + sx) * 0.1, 0, 0.2 * sx), 1.0 - exp(-12.0 * dt))
	body_mat.albedo_color.a = 0.8 * fade
	eye_mat.emission_energy_multiplier = (6.0 + telegraph * 8.0) * fade
	model.visible = fade > 0.02
