extends Node
## Geçici duman testi (4. Aşama): yetenek ağacı, ayarlar, kalite, jenerik.

func _w(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


func _run() -> void:
	var g := Game.inst
	await _w(0.5)
	g.ui.show_settings(func(): pass)
	await _w(0.3)
	for q in [0, 1, 2]:
		SaveManager.settings["quality"] = q
		g.apply_settings()
		print("SMOKE4: quality ", q, " shadows=", g.sun.shadow_enabled, " scale=", get_viewport().scaling_3d_scale, " fxq=", g.fx.quality)
	g.start_test_arena()
	await _w(1.0)
	var p := g.player
	p.invuln = 999.0
	g.souls = 5000
	for a in g.level.root.get_children():
		if a is LevelObjects.Altar:
			a.interact(p)
	await _w(0.3)
	print("SMOKE4: state after altar=", g.state, " skills visible=", g.ui.skills_root.visible)
	for k in ["sword", "sword", "sword", "chain", "chain", "body", "rage"]:
		g.ui._buy_skill(k)
	print("SMOKE4: skills=", SaveManager.data["skills"], " souls=", g.souls)
	print("SMOKE4: dmg_mult=", p.damage_mult, " max_hp=", p.max_hp, " rage_dur=", p.rage_duration, " chain_bonus=", p.chain_bonus)
	g.resume()
	await _w(0.3)
	print("SMOKE4: state after close=", g.state)
	p._start_attack("light3")
	await _w(0.3)
	InputManager._buffer["attack_light"] = Time.get_ticks_msec()
	await _w(0.6)
	print("SMOKE4: after light3 queue attack=", p.attack_name)
	await _w(1.0)
	Input.action_press("block")
	await _w(0.2)
	InputManager._buffer["attack_heavy"] = Time.get_ticks_msec()
	await _w(0.3)
	print("SMOKE4: whirl attack=", p.attack_name, " state=", p.state)
	Input.action_release("block")
	await _w(1.5)
	print("SMOKE4: combo=", g.combo)
	g.ui.show_credits("TEST\n\nJENERİK", func(): print("SMOKE4: credits done"))
	await _w(0.5)
	InputManager._buffer["confirm"] = Time.get_ticks_msec()
	await _w(0.5)
	print("SMOKE4: DONE")
	get_tree().quit()
