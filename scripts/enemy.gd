class_name Enemy
extends CharacterBody3D
## Enemy: tüm düşmanların temel sınıfı.
## Basit durum makinesi: devriye → fark etme → takip → saldırı (uyarı / vuruş / toparlanma)
## → geri çekilme. Ayrıca hasar alma, sersemleme (stun barı + "F" ikonu), infaz,
## havaya kaldırılma (juggle), knockback ve ölümde küre düşürme burada yönetilir.
## Alt sınıflar: _build() (model), _attack_update() (saldırı), _animate() (animasyon).

signal died(enemy)

enum ES { IDLE, PATROL, ALERT, CHASE, ATTACK, RECOVER, RETREAT, HURT, STUNNED, DEAD, EXECUTED, SPECIAL }

var display_name := "Düşman"
var max_hp := 40.0
var hp := 40.0
var max_stun := 40.0
var stun := 0.0
var stun_time := 3.5
var radius := 0.5
var height := 1.9
var move_speed := 3.2
var turn_speed := 7.0
var damage := 10.0
var attack_range := 2.0
var sight_range := 16.0
var attack_cooldown := 1.6
var hurt_time := 0.35
var recover_time := 1.0
var soul_value := 15
var gravity := 24.0
var super_armor := false
var flying := false
var is_boss := false
var dead := false
var active := true
var alert_sound := "rattle"
var death_sound := "enemy_death"

var es: int = ES.PATROL
var st := 0.0
var cooldown := 0.0
var facing := 0.0
var home := Vector3.ZERO
var patrol_target := Vector3.ZERO
var patrol_wait := 0.0
var desired := Vector3.ZERO
var knock_vel := Vector3.ZERO
var juggled := false
var did_hit := false
var telegraph := 0.0
var strafe_sign := 1.0
var last_hit_t := 99.0
var flash := 0.0

var model: Node3D
var flash_mats: Array[StandardMaterial3D] = []
var f_icon: Label3D
var bar_root: Node3D
var hp_fill: MeshInstance3D
var stun_fill: MeshInstance3D
var bar_show := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.3
	add_to_group("enemies")
	_rng.randomize()
	strafe_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	max_hp *= Game.inst.enemy_hp_mult()
	hp = max_hp
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(height, radius * 2.0 + 0.02)
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	home = global_position
	patrol_target = home
	model = Node3D.new()
	add_child(model)
	_build()
	_build_ui()
	model.rotation.y = facing


# --- Alt sınıfların dolduracağı fonksiyonlar ----------------------------------------
func _build() -> void:
	Builder.capsule(model, radius, height, Builder.mat(Color(0.5, 0.5, 0.5)), Vector3(0, height * 0.5, 0))


func _attack_update(_dt: float) -> void:
	end_attack()


func _animate(_dt: float) -> void:
	pass


func _pre_hit(_info: Dictionary) -> String:
	return ""


func _on_death() -> void:
	pass


# --- 3D can / sersemletme barı ve "F" ikonu ----------------------------------------
func _build_ui() -> void:
	f_icon = Label3D.new()
	f_icon.text = "F"
	f_icon.font_size = 110
	f_icon.pixel_size = 0.006
	f_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f_icon.no_depth_test = true
	f_icon.modulate = Color(1.0, 0.82, 0.35)
	f_icon.outline_size = 18
	f_icon.outline_modulate = Color(0.25, 0.05, 0.0)
	f_icon.position = Vector3(0, height + 0.75, 0)
	f_icon.visible = false
	add_child(f_icon)
	if is_boss:
		return
	bar_root = Node3D.new()
	bar_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	bar_root.position = Vector3(0, height + 0.35, 0)
	add_child(bar_root)
	var bg := Builder.box(bar_root, Vector3(0.9, 0.1, 0.01), Builder.unshaded(Color(0.05, 0.03, 0.02)), Vector3.ZERO, Vector3.ZERO, false)
	bg.position.z = -0.01
	hp_fill = Builder.box(bar_root, Vector3(0.86, 0.055, 0.012), Builder.unshaded(Color(0.85, 0.12, 0.05)), Vector3(0, 0.012, 0), Vector3.ZERO, false)
	stun_fill = Builder.box(bar_root, Vector3(0.86, 0.022, 0.012), Builder.unshaded(Color(1.0, 0.8, 0.2)), Vector3(0, -0.033, 0), Vector3.ZERO, false)
	bar_root.visible = false


func _process(delta: float) -> void:
	if bar_root == null:
		return
	bar_show -= delta
	bar_root.visible = bar_show > 0.0 and not dead
	if bar_root.visible:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var away := bar_root.global_position * 2.0 - cam.global_position
			if away.distance_to(bar_root.global_position) > 0.01:
				bar_root.look_at(away, Vector3.UP)
		var k := clampf(hp / max_hp, 0.0, 1.0)
		hp_fill.scale.x = maxf(k, 0.001)
		hp_fill.position.x = -0.43 * (1.0 - k)
		var s := clampf(stun / max_stun, 0.0, 1.0)
		stun_fill.scale.x = maxf(s, 0.001)
		stun_fill.position.x = -0.43 * (1.0 - s)


# --- Fizik / AI döngüsü --------------------------------------------------------------
func _physics_process(delta: float) -> void:
	var g := Game.inst
	if g == null:
		return
	var tm := g.enemy_time_mult()
	var dt := delta * tm
	st += dt
	cooldown -= dt
	last_hit_t += dt
	if flash > 0.0:
		flash -= delta
		_set_flash(flash > 0.0)
	if dead:
		_update_dead(dt, tm)
		return
	if flying:
		pass
	elif not is_on_floor():
		velocity.y -= gravity * dt * (0.5 if juggled else 1.0)
	elif juggled and velocity.y <= 0.0:
		juggled = false
	knock_vel = knock_vel.move_toward(Vector3.ZERO, 16.0 * dt)
	desired = Vector3.ZERO
	telegraph = move_toward(telegraph, 0.0, dt * 2.0) if es != ES.ATTACK else telegraph
	if last_hit_t > 3.0 and es != ES.STUNNED:
		stun = maxf(0.0, stun - max_stun * 0.12 * dt)
	if (g.ai_active() and active) or es == ES.SPECIAL:
		_ai(dt)
	elif es == ES.ATTACK:
		end_attack()
	var vy := velocity.y
	velocity = Vector3((desired.x + knock_vel.x) * tm, vy * tm, (desired.z + knock_vel.z) * tm)
	move_and_slide()
	velocity.y = velocity.y / tm
	model.rotation.y = facing
	_animate(dt)


func _ai(dt: float) -> void:
	match es:
		ES.IDLE, ES.PATROL:
			_patrol(dt)
		ES.ALERT:
			face_toward(player_pos(), dt)
			if st > 0.55:
				set_state(ES.CHASE)
		ES.CHASE:
			_chase(dt)
		ES.ATTACK:
			_attack_update(dt)
		ES.RECOVER:
			if st > recover_time:
				set_state(ES.CHASE)
		ES.RETREAT:
			var away := -to_player().normalized()
			desired = away * move_speed * 0.7
			face_toward(player_pos(), dt)
			if st > 0.6:
				set_state(ES.CHASE)
		ES.HURT:
			if st > hurt_time and (is_on_floor() or not juggled):
				set_state(ES.CHASE)
		ES.STUNNED:
			if st > stun_time:
				stun = 0.0
				f_icon.visible = false
				set_state(ES.CHASE)
		_:
			pass


func _patrol(dt: float) -> void:
	var p := Game.inst.player
	if p != null and not p.is_dead():
		var d := dist_player()
		var dy := absf(p.global_position.y - global_position.y)
		if d < sight_range and dy < 5.0:
			var to := to_player().normalized()
			if fwd().dot(to) > -0.2 or d < sight_range * 0.45:
				alert()
				return
	if patrol_wait > 0.0:
		patrol_wait -= dt
		return
	var to_t := patrol_target - global_position
	to_t.y = 0.0
	if to_t.length() < 0.6:
		patrol_wait = _rng.randf_range(1.0, 2.5)
		var a := _rng.randf() * TAU
		patrol_target = home + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(1.5, 4.0)
		return
	desired = to_t.normalized() * move_speed * 0.4
	face_toward(patrol_target, dt, 4.0)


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
	var combat := Game.inst.combat
	if d <= attack_range and cooldown <= 0.0:
		if combat.request_token(self):
			start_attack()
			return
	var dir := to_player().normalized()
	if combat.has_token(self) or d > 4.2:
		if d > attack_range * 0.8:
			desired = dir * move_speed
	else:
		# Jetonu olmayanlar oyuncunun etrafında dolanır
		var tangent := dir.cross(Vector3.UP) * strafe_sign
		desired = tangent * move_speed * 0.45
		if d < 3.0:
			desired -= dir * move_speed * 0.4
		elif d > 3.8:
			desired += dir * move_speed * 0.4
		if _rng.randf() < 0.005:
			strafe_sign = -strafe_sign


func start_attack() -> void:
	set_state(ES.ATTACK)
	did_hit = false
	telegraph = 0.0


func end_attack() -> void:
	Game.inst.combat.release_token(self)
	cooldown = attack_cooldown * Game.inst.aggression_mult() * _rng.randf_range(0.8, 1.3)
	telegraph = 0.0
	set_state(ES.CHASE)


func alert() -> void:
	if es == ES.ALERT or es == ES.CHASE or dead:
		return
	set_state(ES.ALERT)
	Audio.play(alert_sound, -6.0, 1.0, 0.15)


## Arena dalgalarında doğan düşmanlar doğrudan saldırıya geçer.
func alert_now() -> void:
	set_state(ES.ALERT)
	Game.inst.fx.ash(global_position + Vector3.UP, 25, 0.8)
	Game.inst.fx.embers(global_position + Vector3.UP * 0.3, 12, 0.6)


# --- Yardımcılar ----------------------------------------------------------------------
func set_state(s: int) -> void:
	es = s
	st = 0.0


func player_pos() -> Vector3:
	var p := Game.inst.player
	return p.global_position if p != null else global_position


func to_player() -> Vector3:
	var v := player_pos() - global_position
	v.y = 0.0
	return v


func dist_player() -> float:
	return to_player().length()


func fwd() -> Vector3:
	return Vector3(-sin(facing), 0.0, -cos(facing))


func face_toward(pos: Vector3, dt: float, speed: float = -1.0) -> void:
	var d := pos - global_position
	d.y = 0.0
	if d.length() < 0.05:
		return
	var sp := turn_speed if speed < 0.0 else speed
	facing = lerp_angle(facing, atan2(-d.x, -d.z), 1.0 - exp(-sp * dt))


func _set_flash(on: bool) -> void:
	for m in flash_mats:
		m.emission_enabled = on
		if on:
			m.emission = Color(1.0, 0.45, 0.25)
			m.emission_energy_multiplier = 1.4


# --- Hasar ----------------------------------------------------------------------------
## Dönüş: "hit", "crit", "kill", "blocked", "immune"
func take_hit(info: Dictionary) -> String:
	if dead or es == ES.EXECUTED or es == ES.DEAD:
		return "immune"
	var pre := _pre_hit(info)
	if pre == "blocked" or pre == "immune":
		return pre
	var dmg: float = info["dmg"]
	hp -= dmg
	flash = 0.1
	bar_show = 4.0
	last_hit_t = 0.0
	if es != ES.STUNNED:
		stun = minf(max_stun, stun + float(info.get("stun", 5.0)))
	if es == ES.PATROL or es == ES.IDLE:
		alert()
	if hp <= 0.0:
		die(info)
		return "kill"
	if stun >= max_stun and es != ES.STUNNED:
		enter_stun()
	var launch: float = info.get("launch", 0.0)
	var flt: float = info.get("float", 0.0)
	var kb_dir: Vector3 = info.get("kb_dir", Vector3.ZERO)
	if not super_armor:
		knock_vel = kb_dir * float(info.get("kb", 3.0))
		if launch != 0.0:
			velocity.y = launch
			juggled = launch > 0.0
		elif not is_on_floor() and flt > 0.0:
			velocity.y = maxf(velocity.y, flt)
			juggled = true
		if es != ES.STUNNED:
			Game.inst.combat.release_token(self)
			set_state(ES.HURT)
	return pre if pre != "" else "hit"


func enter_stun() -> void:
	Game.inst.combat.release_token(self)
	stun = max_stun
	set_state(ES.STUNNED)
	f_icon.visible = true
	telegraph = 0.0
	Audio.play("stun", -4.0)
	Game.inst.fx.sparks(global_position + Vector3.UP * (height + 0.2), 14, Color(3.0, 2.5, 0.6), 4.0)


## Mükemmel savuşturma: normal düşmanlar sersemler, boss'lar sendeler.
func on_parried(_p: Node) -> void:
	if dead:
		return
	Game.inst.combat.release_token(self)
	if is_boss:
		stun = minf(max_stun, stun + max_stun * 0.35)
		if stun >= max_stun:
			enter_stun()
		else:
			set_state(ES.RECOVER)
	else:
		enter_stun()


func can_execute() -> bool:
	return es == ES.STUNNED and not dead


func get_execute_anchor(p: Node3D) -> Vector3:
	var to := p.global_position - global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.1 else fwd()
	return global_position + dir * (radius + 0.9)


func execution_time() -> float:
	return 1.1


func begin_execution(_p: Node) -> void:
	set_state(ES.EXECUTED)
	f_icon.visible = false
	Game.inst.combat.release_token(self)


func execution_hit(p: Node3D) -> void:
	var g := Game.inst
	g.fx.sparks(global_position + Vector3.UP * 1.2, 40, Color(3.0, 0.6, 0.1), 12.0)
	g.fx.ash(global_position + Vector3.UP * 1.2, 30, 0.8)
	Audio.play("execute")
	g.hitstop(0.12)
	g.cam.add_trauma(0.5)
	var dir := global_position - p.global_position
	dir.y = 0.0
	die({"kb_dir": dir.normalized(), "kb": 6.0, "execution": true})


func die(info: Dictionary = {}) -> void:
	if dead:
		return
	dead = true
	hp = 0.0
	set_state(ES.DEAD)
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	Game.inst.combat.release_token(self)
	f_icon.visible = false
	if bar_root != null:
		bar_root.visible = false
	var kb: Vector3 = info.get("kb_dir", Vector3.ZERO)
	knock_vel = kb * float(info.get("kb", 4.0)) * 1.3
	var execution: bool = info.get("execution", false)
	var hn := 2 if execution else (1 if _rng.randf() < 0.3 else 0)
	var rn := 2 if execution else (1 if _rng.randf() < 0.35 else 0)
	Game.inst.spawn_orbs(global_position, soul_value, hn, rn)
	Game.inst.fx.ash(global_position + Vector3.UP * 1.0, 30, 0.7)
	Game.inst.fx.sparks(global_position + Vector3.UP * 1.0, 16, Color(3.0, 0.5, 0.1))
	Audio.play(death_sound, -3.0)
	died.emit(self)
	_on_death()


func _update_dead(dt: float, tm: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * dt
	knock_vel = knock_vel.move_toward(Vector3.ZERO, 10.0 * dt)
	var vy := velocity.y
	velocity = Vector3(knock_vel.x * tm, vy * tm, knock_vel.z * tm)
	move_and_slide()
	velocity.y = velocity.y / tm
	if is_boss:
		_animate(dt)
		return
	model.rotation.x = lerpf(model.rotation.x, -1.4, 1.0 - exp(-5.0 * dt))
	if st > 1.0:
		model.position.y -= dt * 0.9
		if _rng.randf() < 0.3:
			Game.inst.fx.ash(global_position + Vector3.UP * 0.3, 1, 0.5)
	if st > 2.4:
		queue_free()
