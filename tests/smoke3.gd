extends Node
## Geçici duman testi (3. Aşama): yeni düşmanlar, Bölüm 2-3, boss'lar ve final.

func _w(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


func _run() -> void:
	var g := Game.inst
	await _w(0.5)
	# --- Yeni düşmanlar test arenasında ---
	g.start_test_arena()
	await _w(0.5)
	for e0 in get_tree().get_nodes_in_group("enemies"):
		e0.die({})
	var p := g.player
	p.invuln = 999.0
	for k in ["archer", "harpy", "minotaur", "shadow", "guardian"]:
		var e := g.level.spawn_enemy(k, Vector3(0, 0.1, -4), PI)
		e.alert_now()
	await _w(6.0)
	print("SMOKE3: enemies alive=", get_tree().get_nodes_in_group("enemies").size(), " player hp=", p.hp)
	for i in 4:
		p._start_attack("heavy")
		await _w(1.0)
	for e1 in get_tree().get_nodes_in_group("enemies"):
		print("SMOKE3:  ", e1.display_name, " hp=", int(e1.hp), " es=", e1.es, " flying=", e1.flying)
	for e2 in get_tree().get_nodes_in_group("enemies"):
		e2.die({})
	await _w(1.0)

	# --- Bölüm 2 ---
	g.start_level("2", 0)
	await _w(1.0)
	p = g.player
	p.invuln = 999.0
	print("SMOKE3: L2 spawn pos=", p.global_position, " floor=", p.is_on_floor())
	for e3 in get_tree().get_nodes_in_group("enemies"):
		if not e3.is_boss:
			e3.die({})
	p.global_position = Vector3(0, 0.5, -18.5)
	await _w(5.0)
	print("SMOKE3: raft running=", g.level._raft.running, " raft pos=", g.level._raft.global_position, " player=", p.global_position)
	await _w(13.0)
	print("SMOKE3: raft finished=", g.level._raft.finished, " player=", p.global_position, " harpies=", get_tree().get_nodes_in_group("enemies").size())
	for e4 in get_tree().get_nodes_in_group("enemies"):
		if not e4.is_boss:
			e4.die({})
	for l in get_tree().get_nodes_in_group("interactable"):
		if l is LevelProps.Lever:
			l.interact(p)
	await _w(5.0)
	print("SMOKE3: bridge level=", g.level._bridge.level_n, " y=", g.level._bridge.position.y)
	p.global_position = Vector3(0, 0.5, -83)
	await _w(1.0)
	print("SMOKE3: on bridge pos=", p.global_position, " floor=", p.is_on_floor())
	p.global_position = Vector3(0, 0.5, -117)
	await _w(5.0)
	await _w(1.5)
	p.invuln = 999.0
	var q: DeadQueen = g.level.boss
	print("SMOKE3: queen active=", q.active, " es=", q.es, " state=", g.state)
	q._begin("volley")
	await _w(3.0)
	print("SMOKE3: after volley hp=", p.hp)
	for i in 3:
		q.take_hit({"dmg": 30.0, "reflected": true, "stun": 10.0, "kb_dir": Vector3.ZERO})
	print("SMOKE3: shield_down=", q.shield_down_t, " hp=", q.hp)
	q.take_hit({"dmg": q.max_hp * 0.55, "stun": 5.0, "kb_dir": Vector3.ZERO})
	print("SMOKE3: queen phase=", q.phase)
	await _w(8.0)
	print("SMOKE3: water=", g.level.water_y)
	q.shield_down_t = 5.0
	q._begin("teleport")
	await _w(2.0)
	q.shield_down_t = 5.0
	q.take_hit({"dmg": 99999.0, "stun": 0.0, "kb_dir": Vector3.ZERO})
	print("SMOKE3: queen dead=", q.dead)
	await _w(7.0)
	print("SMOKE3: state after queen=", g.state, " level saved=", SaveManager.data["level"])

	# --- Bölüm 3 ---
	g.start_level("3", 0)
	await _w(1.0)
	p = g.player
	p.invuln = 999.0
	print("SMOKE3: L3 spawn pos=", p.global_position, " floor=", p.is_on_floor())
	for e5 in get_tree().get_nodes_in_group("enemies"):
		if not e5.is_boss:
			e5.die({})
	p.global_position = Vector3(0, 0.5, -20)
	await _w(3.0)
	print("SMOKE3: on moving platforms pos=", p.global_position)
	p.global_position = Vector3(0, 4.0, -72.5)
	await _w(4.0)
	print("SMOKE3: collapse running=", g.level._cbridge.running, " player y=", p.global_position.y)
	var ez: float = -71.0 - g.level._cbridge.length() - 7.0
	p.global_position = Vector3(0, 4.0, ez - 14.0)
	await _w(5.0)
	await _w(1.5)
	p.invuln = 999.0
	var w: WarGod = g.level.boss
	print("SMOKE3: wargod active=", w.active, " es=", w.es, " state=", g.state)
	p.global_position = w.global_position + Vector3(0, 0.3, 5)
	for atk in ["combo", "bash", "throw", "spin", "leap"]:
		w._begin(atk)
		await _w(2.5)
		print("SMOKE3:  after ", atk, " es=", w.es)
	w.take_hit({"dmg": w.max_hp * 0.6, "stun": 0.0, "kb_dir": Vector3.ZERO, "heavy": true})
	print("SMOKE3: wargod phase=", w.phase)
	await _w(5.0)
	print("SMOKE3: size=", w.size_k, " height=", w.height, " php=", p.hp, " pstate=", p.state)
	p.invuln = 999.0
	p.hp = p.max_hp
	for atk2 in ["lightning", "stomp", "sweep", "slam"]:
		w._begin(atk2)
		await _w(5.0)
		print("SMOKE3:  after ", atk2, " player y=", p.global_position.y)
	w.take_hit({"dmg": 99999.0, "stun": 0.0, "kb_dir": Vector3.ZERO, "heavy": true})
	print("SMOKE3: final_ready=", w.final_ready, " can_exec=", w.can_execute(), " dead=", w.dead)
	p.global_position = w.global_position + w.fwd() * 3.0 + Vector3.UP * 0.5
	await _w(0.2)
	p._start_execute(w)
	await _w(5.0)
	print("SMOKE3: wargod dead=", w.dead)
	await _w(8.0)
	print("SMOKE3: final state=", g.state)
	print("SMOKE3: DONE")
	get_tree().quit()
