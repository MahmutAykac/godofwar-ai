class_name LevelObjects
extends RefCounted
## LevelObjects: bölümlerde kullanılan etkileşimli / dekoratif nesneler (iç sınıflar).
##  - Chest: gizli sandık (ruh küresi, Gorgon Gözü, Kor Tüyü)
##  - Altar: kayıt sunağı (canı doldurur, ilerlemeyi kaydeder)
##  - Gate: arena kapısı (yerden yükselip kapanır)
##  - Torch: titreyen meşale (dinamik ışık)
##  - Trigger: oyuncu girince/çıkınca fonksiyon çağıran alan
##  - Arena: kapıları kapatan ve dalga dalga düşman çıkaran savaş alanı
##
## Etkileşim protokolü ("interactable" grubu): can_interact(), prompt(), interact(player)


class Chest extends Node3D:
	var chest_id := ""
	var reward := "souls"
	var amount := 150
	var opened := false
	var _lid: Node3D
	var _light: OmniLight3D

	func _ready() -> void:
		add_to_group("interactable")
		var wood := Builder.mat(Color(0.3, 0.17, 0.08), 0.85)
		var bronze := Builder.mat(Color(0.7, 0.48, 0.18), 0.3, 0.9)
		var sb := StaticBody3D.new()
		add_child(sb)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.3, 0.8, 0.85)
		cs.shape = sh
		cs.position.y = 0.4
		sb.add_child(cs)
		Builder.box(self, Vector3(1.2, 0.6, 0.8), wood, Vector3(0, 0.3, 0))
		Builder.box(self, Vector3(1.24, 0.08, 0.84), bronze, Vector3(0, 0.1, 0))
		Builder.box(self, Vector3(1.24, 0.08, 0.84), bronze, Vector3(0, 0.55, 0))
		_lid = Builder.pivot(self, Vector3(0, 0.6, 0.4))
		Builder.box(_lid, Vector3(1.22, 0.22, 0.82), wood, Vector3(0, 0.11, -0.4))
		Builder.box(_lid, Vector3(1.26, 0.06, 0.86), bronze, Vector3(0, 0.2, -0.4))
		Builder.box(_lid, Vector3(0.18, 0.2, 0.05), Builder.emissive(Color(1.0, 0.7, 0.2), 2.5), Vector3(0, 0.0, -0.83))
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.75, 0.3)
		_light.omni_range = 3.0
		_light.light_energy = 0.8
		_light.position = Vector3(0, 1.0, -0.3)
		add_child(_light)
		if SaveManager.data["chests"].has(chest_id):
			opened = true
			_lid.rotation.x = 1.9
			_light.visible = false

	func can_interact() -> bool:
		return not opened

	func prompt() -> String:
		return "F - Sandığı Aç"

	func interact(_p: Node) -> void:
		if opened:
			return
		opened = true
		Audio.play("chest")
		var g := Game.inst
		g.fx.burst(global_position + Vector3.UP * 0.8, 30, Color(3.0, 2.2, 0.6), 4.0, 0.8, 0.06, -1.0)
		if g.level.level_id != "test":
			SaveManager.data["chests"].append(chest_id)
		match reward:
			"gorgon":
				g.collect_relic("gorgon")
			"feather":
				g.collect_relic("feather")
			_:
				g.ui.toast("Gizli sandık: %d ruh küresi" % amount)
		g.spawn_orbs(global_position + Vector3.UP * 0.5, amount, 1, 1)
		if g.level.level_id != "test":
			SaveManager.data["souls"] = g.souls
			SaveManager.save_game()

	func _process(dt: float) -> void:
		if opened and _lid.rotation.x < 1.9:
			_lid.rotation.x = move_toward(_lid.rotation.x, 1.9, dt * 3.0)
			_light.light_energy = maxf(0.0, _light.light_energy - dt)


class Altar extends Node3D:
	var index := 0
	var _flame: MeshInstance3D
	var _light: OmniLight3D
	var _t := 0.0

	func _ready() -> void:
		add_to_group("interactable")
		var stone := Builder.mat(Color(0.55, 0.52, 0.48), 0.8)
		var gold := Builder.mat(Color(0.85, 0.62, 0.22), 0.3, 0.9)
		var sb := StaticBody3D.new()
		add_child(sb)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.8
		sh.height = 1.2
		cs.shape = sh
		cs.position.y = 0.6
		sb.add_child(cs)
		Builder.cyl(self, 1.0, 1.15, 0.3, stone, Vector3(0, 0.15, 0), Vector3.ZERO, 16)
		Builder.cyl(self, 0.55, 0.7, 0.8, stone, Vector3(0, 0.7, 0), Vector3.ZERO, 12)
		Builder.cyl(self, 0.85, 0.6, 0.2, gold, Vector3(0, 1.2, 0), Vector3.ZERO, 16)
		_flame = Builder.sphere(self, 0.35, Builder.additive(Color(1.0, 0.75, 0.25, 0.8)), Vector3(0, 1.55, 0), Vector3(1, 1.6, 1), 10, false)
		Builder.sphere(self, 0.18, Builder.emissive(Color(1.0, 0.85, 0.4), 6.0), Vector3(0, 1.45, 0), Vector3.ONE, 8, false)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.8, 0.45)
		_light.omni_range = 7.0
		_light.light_energy = 1.6
		_light.position = Vector3(0, 2.0, 0)
		add_child(_light)

	func can_interact() -> bool:
		return true

	func prompt() -> String:
		return "F - Sunakta Dua Et (Can · Kayıt · Yetenekler)"

	func interact(p: Node) -> void:
		var g := Game.inst
		var pl := p as Player
		pl.hp = pl.max_hp
		Audio.play("altar")
		g.fx.burst(global_position + Vector3.UP * 1.5, 40, Color(3.0, 2.4, 0.8), 3.0, 1.0, 0.06, -1.5)
		g.fx.ring(global_position + Vector3.UP * 0.2, 1.4, 40, Color(3.0, 2.2, 0.6), 3.0)
		if g.level.level_id != "test":
			SaveManager.data["level"] = g.level.level_id
			SaveManager.data["checkpoint"] = index
			SaveManager.data["souls"] = g.souls
			SaveManager.data["difficulty"] = g.difficulty
			SaveManager.save_game()
			g.ui.toast("Sunak kutsandı: can yenilendi, ilerleme kaydedildi.")
		else:
			g.ui.toast("Can yenilendi.")
		g.open_skills()

	func _process(dt: float) -> void:
		_t += dt
		var f := 0.85 + 0.15 * sin(_t * 9.0) * sin(_t * 5.3)
		_flame.scale = Vector3(1, 1.4 + f * 0.4, 1)
		_light.light_energy = 1.6 * f


class Gate extends StaticBody3D:
	var size := Vector3(6, 5, 0.5)
	var start_open := true
	var _base_y := 0.0
	var _target_y := 0.0

	func _ready() -> void:
		_base_y = position.y
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)
		var bronze := Builder.mat(Color(0.5, 0.33, 0.14), 0.4, 0.85)
		var dark := Builder.mat(Color(0.18, 0.12, 0.08), 0.6, 0.7)
		Builder.box(self, Vector3(size.x, 0.3, size.z + 0.1), bronze, Vector3(0, size.y * 0.5 - 0.15, 0))
		Builder.box(self, Vector3(size.x, 0.3, size.z + 0.1), bronze, Vector3(0, -size.y * 0.5 + 0.15, 0))
		Builder.box(self, Vector3(size.x, 0.2, size.z), bronze, Vector3(0, 0, 0))
		var n := int(size.x / 0.55)
		for i in n:
			var x := -size.x * 0.5 + (i + 0.5) * size.x / n
			Builder.cyl(self, 0.08, 0.08, size.y, dark, Vector3(x, 0, 0), Vector3.ZERO, 6)
			Builder.cone(self, 0.12, 0.35, bronze, Vector3(x, size.y * 0.5 + 0.15, 0), Vector3.ZERO, 6)
		_target_y = _open_y() if start_open else _base_y
		position.y = _target_y

	func _open_y() -> float:
		return _base_y - size.y - 0.4

	func close() -> void:
		_target_y = _base_y
		Audio.play("gate", -2.0)

	func open() -> void:
		_target_y = _open_y()
		Audio.play("gate", -2.0)

	func _physics_process(dt: float) -> void:
		if absf(position.y - _target_y) > 0.001:
			position.y = move_toward(position.y, _target_y, dt * 7.0)


class Torch extends Node3D:
	var base_energy := 2.2
	var _light: OmniLight3D
	var _flame: MeshInstance3D
	var _t := 0.0

	func _ready() -> void:
		_t = randf() * 10.0
		var iron := Builder.mat(Color(0.15, 0.12, 0.1), 0.6, 0.7)
		var sb := StaticBody3D.new()
		add_child(sb)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.2
		sh.height = 2.2
		cs.shape = sh
		cs.position.y = 1.1
		sb.add_child(cs)
		Builder.cyl(self, 0.07, 0.1, 2.0, iron, Vector3(0, 1.0, 0), Vector3.ZERO, 6)
		Builder.cyl(self, 0.32, 0.12, 0.28, iron, Vector3(0, 2.1, 0), Vector3.ZERO, 8)
		Builder.sphere(self, 0.16, Builder.emissive(Color(1.0, 0.6, 0.15), 6.0), Vector3(0, 2.3, 0), Vector3.ONE, 6, false)
		_flame = Builder.sphere(self, 0.28, Builder.additive(Color(1.0, 0.45, 0.08, 0.7)), Vector3(0, 2.45, 0), Vector3(1, 1.6, 1), 8, false)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.55, 0.22)
		_light.omni_range = 9.0
		_light.light_energy = base_energy
		_light.position = Vector3(0, 2.7, 0)
		add_child(_light)

	func _process(dt: float) -> void:
		_t += dt
		var f := 0.78 + 0.22 * sin(_t * 13.0) * sin(_t * 7.3 + 1.0) + randf() * 0.08
		_light.light_energy = base_energy * f
		_flame.scale = Vector3(1, 1.2 + f * 0.6, 1)
		if randf() < dt * 3.0 and Game.inst != null:
			Game.inst.fx.embers(global_position + Vector3.UP * 2.5, 1, 0.15)


class Trigger extends Area3D:
	var size := Vector3.ONE
	var once := false
	var on_enter: Callable
	var on_exit: Callable
	var _fired := false

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 2
		monitoring = true
		monitorable = false
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		add_child(cs)
		body_entered.connect(_on_in)
		body_exited.connect(_on_out)

	func _on_in(b: Node) -> void:
		if not (b is Player):
			return
		if once and _fired:
			return
		_fired = true
		if on_enter.is_valid():
			on_enter.call()

	func _on_out(b: Node) -> void:
		if b is Player and on_exit.is_valid():
			on_exit.call()


class Arena extends Node3D:
	var arena_id := ""
	var waves: Array = []
	var gates: Array = []
	var music_after := "level1"
	var _wave := -1
	var _alive := 0
	var _state := 0
	var _wait := 0.0

	func start() -> void:
		if _state != 0:
			return
		if SaveManager.data["cleared"].has(arena_id):
			_state = 2
			return
		_state = 1
		for g in gates:
			g.close()
		Game.inst.ui.toast("Kapılar mühürlendi! Tüm düşmanları yok et.")
		Audio.play_music("arena")
		_wait = 0.8

	func _physics_process(dt: float) -> void:
		if _state != 1:
			return
		if _alive <= 0:
			_wait -= dt
			if _wait <= 0.0:
				_next_wave()

	func _next_wave() -> void:
		_wave += 1
		if _wave >= waves.size():
			_finish()
			return
		for spec in waves[_wave]:
			var yaw: float = spec[2] if spec.size() > 2 else 0.0
			var e: Enemy = Game.inst.level.spawn_enemy(spec[0], spec[1], yaw)
			e.died.connect(_on_died)
			e.alert_now()
			_alive += 1
		Game.inst.ui.toast("Dalga %d / %d" % [_wave + 1, waves.size()])
		Audio.play("rattle", 0.0, 0.8)

	func _on_died(_e: Node) -> void:
		_alive -= 1
		if _alive <= 0:
			_wait = 1.5

	func _finish() -> void:
		_state = 2
		for g in gates:
			g.open()
		if Game.inst.level.level_id != "test":
			SaveManager.data["cleared"].append(arena_id)
			SaveManager.save_game()
		Game.inst.ui.toast("Arena temizlendi. Kapılar açıldı.")
		Audio.play_music(music_after)
