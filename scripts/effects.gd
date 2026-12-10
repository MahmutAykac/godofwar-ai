class_name Effects
extends RefCounted
## Effects: oyun içi geçici nesneler (iç sınıflar).
##  - Orb: ruh küresi (para), yeşil can küresi, kızıl öfke küresi; oyuncuya çekilir
##  - Projectile: fırlatılan kaya vb. (balistik uçuş, çarpışma, alan hasarı, savuşturmayla yansıma)
##  - Shockwave: yere vurma şok dalgası (zıplayarak kaçılır)
##  - FallingRock: gökten düşen kaya (önce yerde uyarı işareti)
##  - Debris: kırılan kalkan vb. savrulan parçalar


class Orb extends Node3D:
	var kind := "soul"
	var value := 10.0
	var vel := Vector3.ZERO
	var t := 0.0
	var ground_y := -999.0
	var _mesh: MeshInstance3D

	func _ready() -> void:
		var c := Color(1.0, 0.8, 0.3)
		var r := 0.13
		match kind:
			"health":
				c = Color(0.3, 1.0, 0.35)
				r = 0.17
			"rage":
				c = Color(1.0, 0.15, 0.05)
				r = 0.17
		_mesh = Builder.sphere(self, r, Builder.emissive(c, 4.0, c), Vector3.ZERO, Vector3.ONE, 8, false)
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.DOWN * 30.0, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			ground_y = (hit["position"] as Vector3).y

	func _physics_process(dt: float) -> void:
		t += dt
		var p := Game.inst.player
		var attracted := false
		if p != null and not p.is_dead() and t > 0.45:
			var to := p.global_position + Vector3.UP * 1.0 - global_position
			var d := to.length()
			var rad := Game.inst.orb_radius
			if d < rad:
				attracted = true
				vel = vel.lerp(to / maxf(d, 0.01) * (7.0 + (rad - d) * 3.0), 1.0 - exp(-6.0 * dt))
			if d < 0.8:
				_collect(p)
				return
		if not attracted:
			vel.y -= 12.0 * dt
			vel.x *= 0.96
			vel.z *= 0.96
		global_position += vel * dt
		if not attracted and global_position.y < ground_y + 0.35:
			global_position.y = ground_y + 0.35
			vel.y = absf(vel.y) * 0.3
		_mesh.position.y = sin(t * 5.0) * 0.06
		if t > 30.0:
			queue_free()

	func _collect(p: Player) -> void:
		match kind:
			"soul":
				Game.inst.add_souls(int(value))
			"health":
				p.heal(value)
			"rage":
				p.add_rage(value)
		Audio.play("pickup", -10.0, 1.0 + randf() * 0.3)
		var c := Color(3.0, 2.2, 0.6)
		if kind == "health":
			c = Color(0.6, 3.0, 0.7)
		elif kind == "rage":
			c = Color(3.0, 0.4, 0.1)
		Game.inst.fx.burst(global_position, 8, c, 2.5, 0.35, 0.05, 0.0)
		queue_free()


class Projectile extends Node3D:
	var vel := Vector3.ZERO
	var grav := 20.0
	var radius := 0.6
	var damage := 15.0
	var knock := 7.0
	var aoe := 0.0
	var source: Node = null
	var reflectable := false
	var reflected := false
	var life := 8.0
	var color := Color(0.35, 0.3, 0.27)
	var shape := "rock"  # rock / arrow / soul / spear
	var _mesh: Node3D
	var _spin := Vector3.ZERO

	func _ready() -> void:
		match shape:
			"arrow":
				_mesh = Builder.pivot(self)
				Builder.box(_mesh, Vector3(0.035, 0.035, 0.85), Builder.mat(Color(0.3, 0.2, 0.1)), Vector3.ZERO, Vector3.ZERO, false)
				Builder.box(_mesh, Vector3(0.07, 0.07, 0.14), Builder.emissive(Color(1.0, 0.3, 0.05), 3.0), Vector3(0, 0, -0.45), Vector3.ZERO, false)
			"spear":
				_mesh = Builder.pivot(self)
				Builder.cyl(_mesh, 0.05, 0.05, 2.6, Builder.mat(Color(0.85, 0.65, 0.25), 0.3, 0.9), Vector3.ZERO, Vector3(PI / 2.0, 0, 0), 6, false)
				Builder.cone(_mesh, 0.14, 0.5, Builder.emissive(Color(1.0, 0.85, 0.4), 3.0), Vector3(0, 0, -1.5), Vector3(-PI / 2.0, 0, 0), 6)
			"soul":
				_mesh = Builder.sphere(self, radius, Builder.emissive(Color(0.3, 1.0, 0.5), 5.0, Color(0.3, 1.0, 0.5)), Vector3.ZERO, Vector3.ONE, 8, false)
			_:
				_mesh = Builder.sphere(self, radius, Builder.mat(color, 0.95), Vector3.ZERO, Vector3(1.0, 0.82, 0.95), 8)
				_spin = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))

	func _physics_process(delta: float) -> void:
		var dt := delta * (Game.inst.enemy_time_mult() if not reflected else 1.0)
		life -= dt
		if life <= 0.0:
			queue_free()
			return
		vel.y -= grav * dt
		var from := global_position
		var to := from + vel * dt
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, to + vel.normalized() * radius * 0.6, 1)
		var hit := space.intersect_ray(q)
		global_position = to
		if shape == "rock":
			_mesh.rotation += _spin * dt
		elif vel.length() > 0.1 and absf(vel.normalized().y) < 0.99:
			look_at(global_position + vel, Vector3.UP)
		if shape == "soul":
			Game.inst.fx.emit(global_position, Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5)),
				0.35, 0.12, Color(3.0, 2.2, 0.5) if reflected else Color(0.5, 3.0, 0.9), 0.0, 1.0)
		var p := Game.inst.player
		if not reflected and p != null and not p.is_dead():
			var pc := p.global_position + Vector3.UP * 0.9
			if pc.distance_to(global_position) < radius + 0.55:
				var r := p.take_damage(damage * Game.inst.enemy_damage_mult(), global_position - vel.normalized(),
					knock, source, false, reflectable)
				if r == "parry" and reflectable:
					_reflect()
					return
				if r != "dodge":
					_explode(false)
					return
		if reflected and source != null and is_instance_valid(source) and not source.dead:
			var sc: Vector3 = source.global_position + Vector3.UP * float(source.height) * 0.6
			if sc.distance_to(global_position) < radius + float(source.radius) + 0.5:
				source.take_hit({"dmg": damage * 2.0, "kb": 0.0, "kb_dir": vel.normalized(), "stun": 25.0,
					"heavy": true, "reflected": true, "from": global_position})
				_explode(false)
				return
		if not hit.is_empty():
			global_position = hit["position"]
			_explode(true)

	func _reflect() -> void:
		reflected = true
		if source != null and is_instance_valid(source):
			var tgt: Vector3 = source.global_position + Vector3.UP * float(source.height) * 0.6
			vel = (tgt - global_position).normalized() * 24.0
			grav = 0.0

	func _explode(ground: bool) -> void:
		var g := Game.inst
		if shape != "rock":
			var c := Color(0.5, 3.0, 0.9) if shape == "soul" else Color(3.0, 1.5, 0.4)
			g.fx.sparks(global_position, 12, c, 5.0)
			Audio.play("hit", -8.0, 1.6)
			queue_free()
			return
		g.fx.dust(global_position, 14, radius, Color(0.38, 0.33, 0.29), 4.0)
		g.fx.burst(global_position, 10, Color(0.3, 0.27, 0.25), 6.0, 0.7, 0.14, 14.0)
		Audio.play("boom_small", -4.0)
		var p := g.player
		if p != null:
			var d := p.global_position.distance_to(global_position)
			g.cam.add_trauma(clampf(0.5 - d * 0.03, 0.0, 0.4))
			if ground and aoe > 0.0 and not reflected:
				g.combat.enemy_aoe(source, global_position, aoe, damage * 0.7, knock, 2.0, false)
		queue_free()


class Shockwave extends Node3D:
	var radius := 0.6
	var max_r := 16.0
	var speed := 11.0
	var damage := 18.0
	var source: Node = null
	var _hit := false
	var _mesh: MeshInstance3D
	var _mat: StandardMaterial3D

	func _ready() -> void:
		_mat = Builder.additive(Color(1.0, 0.45, 0.1, 0.9))
		_mesh = Builder.torus(self, 0.86, 1.0, _mat)
		_mesh.scale = Vector3(radius, 1.5, radius)

	func _physics_process(delta: float) -> void:
		var dt := delta * Game.inst.enemy_time_mult()
		radius += speed * dt
		_mesh.scale = Vector3(radius, 1.5, radius)
		var k := radius / max_r
		_mat.albedo_color.a = 0.9 * (1.0 - k)
		if randf() < 0.6:
			var a := randf() * TAU
			Game.inst.fx.dust(global_position + Vector3(cos(a), 0, sin(a)) * radius, 1, 0.1, Color(0.4, 0.33, 0.28), 1.0)
		var p := Game.inst.player
		if not _hit and p != null and not p.is_dead():
			var to := p.global_position - global_position
			var vy := to.y
			to.y = 0.0
			if absf(to.length() - radius) < 0.9 and vy < 0.7:
				_hit = true
				p.take_damage(damage * Game.inst.enemy_damage_mult(), global_position, 9.0, source, true, false)
		if radius >= max_r:
			queue_free()


class FallingRock extends Node3D:
	var warn := 1.15
	var damage := 16.0
	var source: Node = null
	var _t := 0.0
	var _spawned := false
	var _marker: MeshInstance3D

	func _ready() -> void:
		_marker = Builder.cyl(self, 1.7, 1.7, 0.04, Builder.additive(Color(1.0, 0.1, 0.02, 0.55)), Vector3(0, 0.06, 0), Vector3.ZERO, 20, false)
		_marker.scale = Vector3(0.1, 1, 0.1)

	func _physics_process(delta: float) -> void:
		_t += delta * Game.inst.enemy_time_mult()
		var k := minf(1.0, _t / warn)
		_marker.scale = Vector3(k, 1, k)
		if not _spawned and _t >= warn - 0.45:
			_spawned = true
			var pr := Projectile.new()
			pr.vel = Vector3(0, -30, 0)
			pr.grav = 0.0
			pr.radius = 0.9
			pr.damage = damage
			pr.aoe = 2.3
			pr.source = source
			Game.inst.level.root.add_child(pr)
			pr.global_position = global_position + Vector3(0, 13.5, 0)
		if _t > warn + 0.4:
			queue_free()


class Debris extends Node3D:
	var vel := Vector3.ZERO
	var spin := Vector3(4, 7, 3)
	var ground_y := 0.0
	var life := 3.0

	func _physics_process(dt: float) -> void:
		vel.y -= 18.0 * dt
		position += vel * dt
		rotation += spin * dt
		if position.y < ground_y:
			position.y = ground_y
			vel *= 0.3
			vel.y = absf(vel.y)
			spin *= 0.4
		life -= dt
		if life < 0.5:
			scale = Vector3.ONE * maxf(0.01, life * 2.0)
		if life <= 0.0:
			queue_free()


class LightningStrike extends Node3D:
	var warn := 1.0
	var damage := 20.0
	var radius := 2.4
	var source: Node = null
	var _t := 0.0
	var _struck := false
	var _marker: MeshInstance3D
	var _bolt: Node3D

	func _ready() -> void:
		_marker = Builder.cyl(self, radius, radius, 0.04, Builder.additive(Color(0.6, 0.8, 1.0, 0.5)), Vector3(0, 0.06, 0), Vector3.ZERO, 20, false)
		_marker.scale = Vector3(0.1, 1, 0.1)

	func _physics_process(delta: float) -> void:
		_t += delta * Game.inst.enemy_time_mult()
		var k := minf(1.0, _t / warn)
		_marker.scale = Vector3(k, 1, k)
		if not _struck and _t >= warn:
			_struck = true
			_strike()
		if _t > warn + 0.3:
			queue_free()

	func _strike() -> void:
		var g := Game.inst
		_bolt = Builder.pivot(self)
		var m := Builder.emissive(Color(0.75, 0.85, 1.0), 9.0, Color(1, 1, 1))
		var p := Vector3.ZERO
		for i in 9:
			var nxt := Vector3(randf_range(-1.2, 1.2), (i + 1) * 4.0, randf_range(-1.2, 1.2))
			var mid := (p + nxt) * 0.5
			var seg := Builder.box(_bolt, Vector3(0.16, 0.16, p.distance_to(nxt)), m, mid, Vector3.ZERO, false)
			seg.look_at_from_position(global_position + mid, global_position + nxt, Vector3.RIGHT)
			p = nxt
		var li := OmniLight3D.new()
		li.light_color = Color(0.7, 0.8, 1.0)
		li.light_energy = 8.0
		li.omni_range = 18.0
		li.position = Vector3(0, 3, 0)
		add_child(li)
		g.fx.sparks(global_position + Vector3.UP * 0.2, 26, Color(2.0, 2.4, 3.0), 9.0)
		g.fx.ring(global_position, radius * 0.6, 30, Color(1.5, 2.0, 3.0), 6.0)
		Audio.play("thunder", -2.0, 1.2)
		g.ui.flash_white(0.15)
		g.cam.add_trauma(0.25)
		g.combat.enemy_aoe(source, global_position, radius, damage, 8.0, 3.0, true)


## Oyuncunun fırlattığı Sparta Mızrağı: düz uçar, yolundaki düşmanları deler, sonra kaybolur
## (mızrak kısa süre sonra oyuncunun eline döner).
class PlayerSpear extends Node3D:
	var owner_player: Node = null
	var dir := Vector3.FORWARD
	var speed := 34.0
	var dmg := 26.0
	var life := 0.75
	var _hit: Dictionary = {}

	func _ready() -> void:
		var m := Builder.emissive(Color(1.0, 0.55, 0.15), 3.0, Color(0.9, 0.6, 0.25))
		Builder.cyl(self, 0.035, 0.035, 2.4, Builder.mat(Color(0.35, 0.22, 0.12)), Vector3.ZERO, Vector3(PI / 2.0, 0, 0), 6, false)
		Builder.cone(self, 0.09, 0.5, m, Vector3(0, 0, -1.4), Vector3(-PI / 2.0, 0, 0), 6)
		look_at(global_position + dir, Vector3.UP)

	func _physics_process(dt: float) -> void:
		life -= dt
		var from := global_position
		global_position += dir * speed * dt
		Game.inst.fx.emit(global_position, Vector3.ZERO, 0.2, 0.08, Color(3.0, 1.4, 0.3), 0.0, 1.0)
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(from, global_position + dir * 1.4, 1)
		if not space.intersect_ray(q).is_empty():
			Game.inst.fx.sparks(global_position, 14, Color(3.0, 1.6, 0.4), 6.0)
			Audio.play("clang", -6.0, 1.3)
			queue_free()
			return
		var p := owner_player as Player
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.dead or _hit.has(e):
				continue
			var ep: Vector3 = e.global_position
			var to := Vector3(ep.x - global_position.x, 0, ep.z - global_position.z)
			if to.length() > float(e.radius) + 0.9:
				continue
			if global_position.y < ep.y - 0.5 or global_position.y > ep.y + float(e.height) + 0.5:
				continue
			_hit[e] = true
			var info := {"dmg": dmg, "kb": 6.0, "kb_dir": dir, "stun": 18.0, "heavy": true, "from": global_position - dir * 2.0}
			var res: String = e.take_hit(info)
			if p != null and is_instance_valid(p):
				Game.inst.combat._on_player_hit(p, e, res, info, 0.06)
		if life <= 0.0:
			queue_free()
