extends Node
## Geçici duman testi (geliştirme amaçlı): oyunu otomatik oynatır, hataları konsola yazar.

func _w(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


func _run() -> void:
	var g := Game.inst
	await _w(0.5)
	print("SMOKE: test arena")
	g.start_test_arena()
	await _w(1.0)
	var p := g.player
	p.global_position = Vector3(0, 0.2, -3)
	for a in ["light1", "light2", "light3", "heavy", "launcher"]:
		p._start_attack(a)
		await _w(0.9)
	p.velocity.y = 10
	await _w(0.2)
	p._start_attack("air1")
	await _w(0.4)
	p._start_slam()
	await _w(1.0)
	p.rage = p.max_rage
	p.try_rage()
	print("SMOKE: rage=", p.rage_active, " combo=", g.combo, " souls=", g.souls)
	var es := get_tree().get_nodes_in_group("enemies")
	if es.size() > 0:
		var e = es[0]
		e.enter_stun()
		p.global_position = e.global_position + Vector3(0, 0, 1.5)
		await _w(0.1)
		p._start_execute(e)
		await _w(2.0)
		print("SMOKE: executed dead=", e.dead if is_instance_valid(e) else "freed")
	p.take_damage(10, p.global_position + Vector3(0, 0, -1), 4.0, null)
	p.state = Player.S.BLOCK
	InputManager._last_press["block"] = Time.get_ticks_msec()
	print("SMOKE: parry result=", p.take_damage(10, p.global_position + p.fwd(), 4.0, null))
	await _w(1.0)

	print("SMOKE: level 1")
	g.start_level("1", 0)
	await _w(1.5)
	p = g.player
	print("SMOKE: hp=", p.hp, " pos=", p.global_position, " on_floor=", p.is_on_floor())
	# Arena tetikleyici
	p.global_position = Vector3(0, 0.3, -41)
	await _w(3.0)
	print("SMOKE: enemies in arena=", get_tree().get_nodes_in_group("enemies").size())
	for e2 in get_tree().get_nodes_in_group("enemies"):
		if not e2.is_boss: e2.die({})
	await _w(4.0)
	for e2 in get_tree().get_nodes_in_group("enemies"):
		if e2.global_position.z < -35 and e2.global_position.z > -64:
			if not e2.is_boss: e2.die({})
	await _w(4.0)
	# Boss
	p.global_position = Vector3(0, 2.3, -84.5)
	await _w(0.5)
	print("SMOKE: state after boss trigger=", g.state)
	await _w(4.5)
	var b: Cyclops = g.level.boss
	print("SMOKE: boss active=", b.active, " es=", b.es, " state=", g.state)
	p.global_position = b.global_position + Vector3(0, 0, 7)
	for atk in ["pound", "throw", "kick"]:
		b._begin(atk)
		await _w(2.8)
		print("SMOKE: after ", atk, " player hp=", p.hp, " boss es=", b.es)
		p.hp = p.max_hp
	b.hp = b.max_hp * 0.52
	b.take_hit({"dmg": 50.0, "stun": 5.0, "kb_dir": Vector3.ZERO})
	print("SMOKE: phase=", b.phase)
	await _w(4.0)
	for atk in ["sweep", "rockfall"]:
		b._begin(atk)
		await _w(5.0)
		print("SMOKE: after ", atk, " player hp=", p.hp)
		p.hp = p.max_hp
		if p.is_dead():
			return
	b.enter_stun()
	p.global_position = b.global_position + b.fwd() * 4.0
	await _w(0.1)
	p._start_execute(b)
	await _w(3.0)
	print("SMOKE: after exec boss hp=", b.hp, " es=", b.es, " pstate=", p.state)
	b.take_hit({"dmg": 99999.0, "stun": 0.0, "kb_dir": Vector3.ZERO})
	print("SMOKE: boss dead=", b.dead)
	await _w(7.0)
	print("SMOKE: game state=", g.state, " (1=CINEMATIC)")
	print("SMOKE: DONE")
	get_tree().quit()
