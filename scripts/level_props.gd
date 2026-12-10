class_name LevelProps
extends RefCounted
## LevelProps: 3. Aşamada eklenen bölüm mekanikleri (iç sınıflar).
##  - Lever: kaldıraç (köprü bulmacası); durumu kayda yazılır
##  - LowerBridge: her kaldıraçta biraz inen köprü
##  - MovingPlatform: iki nokta arasında gidip gelen platform (oyuncuyu taşır)
##  - Raft: oyuncu binince zehirli nehirde yol noktalarını izleyen sal
##  - CollapseBridge: oyuncu bastıkça arkadan öne doğru çöken köprü (kaçış sahnesi)


class Lever extends Node3D:
	var lever_id := ""
	var on_pull: Callable
	var pulled := false
	var _handle: Node3D
	var _glow: StandardMaterial3D

	func _ready() -> void:
		add_to_group("interactable")
		var stone := Builder.mat(Color(0.3, 0.32, 0.3), 0.8)
		var bronze := Builder.mat(Color(0.55, 0.36, 0.15), 0.35, 0.85)
		_glow = Builder.emissive(Color(0.3, 1.0, 0.5), 3.0)
		var sb := StaticBody3D.new()
		add_child(sb)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.9, 1.0, 0.6)
		cs.shape = sh
		cs.position.y = 0.5
		sb.add_child(cs)
		Builder.box(self, Vector3(0.9, 1.0, 0.6), stone, Vector3(0, 0.5, 0))
		_handle = Builder.pivot(self, Vector3(0, 1.0, 0))
		Builder.cyl(_handle, 0.05, 0.05, 1.1, bronze, Vector3(0, 0.55, 0), Vector3.ZERO, 6)
		Builder.sphere(_handle, 0.12, _glow, Vector3(0, 1.1, 0), Vector3.ONE, 8, false)
		_handle.rotation.x = -0.7
		var li := OmniLight3D.new()
		li.light_color = Color(0.4, 1.0, 0.6)
		li.omni_range = 4.0
		li.light_energy = 1.2
		li.position = Vector3(0, 2.2, 0)
		add_child(li)
		if SaveManager.data["cleared"].has(lever_id):
			pulled = true
			_handle.rotation.x = 0.7
			_glow.emission = Color(1.0, 0.7, 0.2)

	func can_interact() -> bool:
		return not pulled

	func prompt() -> String:
		return "F - Kaldıracı Çek"

	func interact(_p: Node) -> void:
		if pulled:
			return
		pulled = true
		_glow.emission = Color(1.0, 0.7, 0.2)
		Audio.play("lever")
		Game.inst.fx.sparks(global_position + Vector3.UP * 1.5, 14, Color(3.0, 2.0, 0.6), 4.0)
		if Game.inst.level.level_id != "test":
			SaveManager.data["cleared"].append(lever_id)
			SaveManager.save_game()
		if on_pull.is_valid():
			on_pull.call()

	func _process(dt: float) -> void:
		if pulled and _handle.rotation.x < 0.7:
			_handle.rotation.x = move_toward(_handle.rotation.x, 0.7, dt * 3.0)


class LowerBridge extends AnimatableBody3D:
	var size := Vector3(4, 0.6, 14)
	var low_y := 0.0
	var high_y := 7.5
	var steps := 3
	var level_n := 0

	func _ready() -> void:
		sync_to_physics = true
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)
		var wood := Builder.mat(Color(0.3, 0.2, 0.12), 0.9)
		var bronze := Builder.mat(Color(0.5, 0.33, 0.14), 0.4, 0.8)
		Builder.box(self, size, wood)
		for i in int(size.z / 1.5):
			Builder.box(self, Vector3(size.x + 0.1, 0.08, 0.15), bronze, Vector3(0, size.y * 0.5, -size.z * 0.5 + 0.75 + i * 1.5))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				Builder.cyl(self, 0.04, 0.04, 14.0, bronze, Vector3(sx * size.x * 0.5, 7.0, sz * size.z * 0.45), Vector3.ZERO, 4)
		position.y = _target_y()

	func _target_y() -> float:
		return lerpf(high_y, low_y, float(level_n) / steps)

	func lower_one() -> void:
		level_n = mini(steps, level_n + 1)
		Audio.play("gate", 0.0, 0.8)
		Game.inst.cam.add_trauma(0.2)
		if level_n >= steps:
			Game.inst.ui.toast("Köprü indi! Yol açıldı.", 3.0)
		else:
			Game.inst.ui.toast("Köprü biraz indi (%d / %d)" % [level_n, steps], 3.0)

	func _physics_process(dt: float) -> void:
		position.y = move_toward(position.y, _target_y(), dt * 2.0)


class MovingPlatform extends AnimatableBody3D:
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var period := 5.0
	var size := Vector3(3, 0.6, 3)
	var phase := 0.0
	var _t := 0.0

	func _ready() -> void:
		sync_to_physics = true
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)
		Builder.box(self, size, Builder.mat(Color(0.88, 0.85, 0.78), 0.5))
		Builder.box(self, Vector3(size.x + 0.1, 0.12, size.z + 0.1), Builder.emissive(Color(1.0, 0.8, 0.35), 1.8),
			Vector3(0, -size.y * 0.5, 0), Vector3.ZERO, false)
		position = a

	func _physics_process(dt: float) -> void:
		_t += dt
		var k := (sin(_t * TAU / period + phase) + 1.0) * 0.5
		position = a.lerp(b, k)


class Raft extends AnimatableBody3D:
	var points: Array = []
	var speed := 3.4
	var running := false
	var finished := false
	var on_point: Callable
	var _idx := 1

	func _ready() -> void:
		sync_to_physics = true
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(3.6, 0.5, 4.6)
		cs.shape = sh
		add_child(cs)
		var wood := Builder.mat(Color(0.32, 0.22, 0.13), 0.9)
		for i in 6:
			Builder.cyl(self, 0.3, 0.3, 4.6, wood, Vector3(-1.5 + i * 0.6, 0, 0), Vector3(PI / 2.0, 0, 0), 8)
		var lamp := Builder.pivot(self, Vector3(1.4, 0, 1.9))
		Builder.cyl(lamp, 0.05, 0.05, 2.0, wood, Vector3(0, 1.0, 0), Vector3.ZERO, 5)
		Builder.sphere(lamp, 0.15, Builder.emissive(Color(0.4, 1.0, 0.6), 5.0), Vector3(0, 2.1, 0), Vector3.ONE, 8, false)
		var li := OmniLight3D.new()
		li.light_color = Color(0.5, 1.0, 0.7)
		li.omni_range = 9.0
		li.light_energy = 1.5
		li.position = Vector3(0, 2.2, 0)
		lamp.add_child(li)
		var area := Area3D.new()
		area.collision_layer = 0
		area.collision_mask = 2
		var acs := CollisionShape3D.new()
		var ash := BoxShape3D.new()
		ash.size = Vector3(3.4, 2.0, 4.4)
		acs.shape = ash
		acs.position.y = 1.2
		area.add_child(acs)
		add_child(area)
		area.body_entered.connect(_on_board)

	func _on_board(b: Node) -> void:
		if b is Player and not running and not finished:
			running = true
			Game.inst.ui.toast("Sal yola çıktı. Harpiyalara dikkat!", 3.0)

	func _physics_process(dt: float) -> void:
		if not running or finished or _idx >= points.size():
			return
		var target: Vector3 = points[_idx]
		var to := target - global_position
		var step := speed * dt
		if to.length() <= step:
			global_position = target
			if on_point.is_valid():
				on_point.call(_idx)
			_idx += 1
			if _idx >= points.size():
				finished = true
				running = false
				Game.inst.ui.toast("Sal kıyıya ulaştı.", 2.5)
		else:
			global_position += to.normalized() * step
		if randf() < 0.3:
			Game.inst.fx.dust(global_position + Vector3(randf_range(-2, 2), -0.2, 2.3), 1, 0.2, Color(0.3, 0.8, 0.5), 1.0)

	func respawn_point() -> Vector3:
		return global_position + Vector3.UP * 0.8


class CollapseBridge extends Node3D:
	var segments := 14
	var seg_len := 2.6
	var width := 4.0
	var interval := 0.36
	var delay := 1.2
	var running := false
	var done := false
	var _t := 0.0
	var _segs: Array = []
	var _fall: Array = []

	func _ready() -> void:
		var marble := Builder.mat(Color(0.88, 0.85, 0.78), 0.5)
		var gold := Builder.mat(Color(0.9, 0.7, 0.3), 0.3, 0.9)
		for i in segments:
			var sb := StaticBody3D.new()
			sb.position = _home(i)
			add_child(sb)
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(width, 0.6, seg_len - 0.04)
			cs.shape = sh
			sb.add_child(cs)
			Builder.box(sb, Vector3(width, 0.6, seg_len - 0.04), marble)
			Builder.box(sb, Vector3(0.2, 0.9, seg_len - 0.04), gold, Vector3(-width * 0.5, 0.45, 0))
			Builder.box(sb, Vector3(0.2, 0.9, seg_len - 0.04), gold, Vector3(width * 0.5, 0.45, 0))
			_segs.append(sb)
			_fall.append(0.0)

	func _home(i: int) -> Vector3:
		return Vector3(0, -0.3, -i * seg_len - seg_len * 0.5)

	func length() -> float:
		return segments * seg_len

	func start_pos() -> Vector3:
		return global_position + Vector3(0, 0.3, 1.5)

	func start() -> void:
		if running or done:
			return
		running = true
		_t = 0.0
		Game.inst.ui.toast("KÖPRÜ ÇÖKÜYOR — KOŞ!", 3.0)
		Audio.play("crumble", 2.0)
		Game.inst.cam.add_trauma(0.5)

	func reset() -> void:
		running = false
		_t = 0.0
		for i in _segs.size():
			var sb: StaticBody3D = _segs[i]
			sb.position = _home(i)
			sb.rotation = Vector3.ZERO
			sb.visible = true
			sb.collision_layer = 1
			_fall[i] = 0.0

	func finish() -> void:
		if running:
			done = true

	func _physics_process(dt: float) -> void:
		if not running:
			return
		_t += dt
		if randf() < 0.1:
			Game.inst.cam.add_trauma(0.08)
		for i in _segs.size():
			if _t < delay + i * interval:
				break
			var sb: StaticBody3D = _segs[i]
			if float(_fall[i]) == 0.0:
				Audio.play("crumble", -6.0, randf_range(0.8, 1.2))
				Game.inst.fx.dust(sb.global_position, 10, 1.5, Color(0.85, 0.82, 0.75), 3.0)
			_fall[i] = float(_fall[i]) + dt
			var f: float = _fall[i]
			sb.position.y = -0.3 - 12.0 * f * f
			sb.rotation = Vector3(f * 0.8, 0, f * 0.5 * (1.0 if i % 2 == 0 else -1.0))
			if f > 0.25:
				sb.collision_layer = 0
			if f > 3.0:
				sb.visible = false
		if _t > delay + _segs.size() * interval + 3.5:
			running = false
			done = true
