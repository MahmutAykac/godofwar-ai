extends Node
## Geçici duman testi (5. Aşama): Sparta Mızrağı ve Kalkanı.

func _w(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


func _run() -> void:
	var g := Game.inst
	await _w(0.5)
	g.start_test_arena()
	await _w(1.0)
	var p := g.player
	p.invuln = 999.0
	InputManager._buffer["switch_weapon"] = Time.get_ticks_msec()
	await _w(0.3)
	print("SMOKE5: weapon=", p.weapon, " spear vis=", p.spear_node.visible, " blade vis=", p.blades["r"]["root"].visible)
	for e0 in get_tree().get_nodes_in_group("enemies"):
		e0.die({})
	var dummy := g.level.spawn_enemy("archer", p.global_position + p.fwd() * 2.8, 0.0)
	dummy.active = false
	var dummy2 := g.level.spawn_enemy("archer", p.global_position + p.fwd() * 9.0, 0.0)
	dummy2.active = false
	await _w(0.2)
	for a in ["s_light1", "s_light2", "s_light3"]:
		p._start_attack(a)
		await _w(0.7)
	print("SMOKE5: combo after thrusts=", g.combo, " dummy hp=", dummy.hp)
	p._start_heavy()
	await _w(0.6)
	print("SMOKE5: thrown=", p.spear_thrown, " attack=", p.attack_name, " far dummy hp=", dummy2.hp)
	await _w(1.5)
	print("SMOKE5: returned thrown=", p.spear_thrown, " spear vis=", p.spear_node.visible, " combo=", g.combo)
	Input.action_press("block")
	await _w(0.2)
	InputManager._buffer["attack_heavy"] = Time.get_ticks_msec()
	await _w(0.3)
	print("SMOKE5: bash attack=", p.attack_name, " state=", p.state)
	Input.action_release("block")
	await _w(1.0)
	p._start_attack("s_launcher")
	await _w(0.8)
	print("SMOKE5: launcher air=", not p.is_on_floor())
	p._start_attack("s_air1")
	await _w(1.0)
	InputManager._buffer["switch_weapon"] = Time.get_ticks_msec()
	await _w(0.3)
	print("SMOKE5: weapon back=", p.weapon, " spear vis=", p.spear_node.visible)
	print("SMOKE5: DONE")
	get_tree().quit()
