extends Node
## Geçici duman testi (6. Aşama): mağaza.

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
	g.souls = 6000
	for a in g.level.root.get_children():
		if a is LevelObjects.Altar:
			a.interact(p)
	await _w(0.2)
	g.ui.show_shop()
	await _w(0.2)
	print("SMOKE6: shop visible=", g.ui.shop_root.visible)
	for id in ["heal", "heal", "heal", "heal", "rage", "sandals", "magnet", "ares_seal", "gorgon", "cape_gold", "flame_blue"]:
		g.ui._shop_action(id)
	print("SMOKE6: souls=", g.souls, " heal=", Shop.potions("heal"), " rage=", Shop.potions("rage"))
	print("SMOKE6: speed=", p.speed_mult, " orb_r=", g.orb_radius, " cape=", Shop.equipped("cape"), " flame=", Shop.equipped("flame"))
	print("SMOKE6: cape color=", p.cape_material.albedo_color, " flame color=", p.flame_color)
	g.ui._shop_action("cape_red")
	print("SMOKE6: cape after equip red=", Shop.equipped("cape"))
	g.resume()
	await _w(0.3)
	p.hp = 20.0
	InputManager._buffer["use_heal"] = Time.get_ticks_msec()
	await _w(0.3)
	print("SMOKE6: hp after potion=", p.hp, " heal left=", Shop.potions("heal"))
	InputManager._buffer["use_rage"] = Time.get_ticks_msec()
	await _w(0.3)
	print("SMOKE6: rage after potion=", p.rage)
	print("SMOKE6: DONE")
	get_tree().quit()
