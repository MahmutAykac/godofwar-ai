class_name CombatSystem
extends Node
## CombatSystem: hitbox / hurtbox kontrolleri, hasar uygulama, hit-stop, knockback,
## kombo kaydı ve grup savaşında aynı anda saldıran düşman sayısını sınırlayan
## "saldırı jetonu" sistemi.
##
## Oyuncu hitbox'ı: saldırının aktif karelerinde, oyuncunun önünde bir yay (arc),
## menzil ve yükseklik aralığı. Düşman hurtbox'ı: kapsül (radius + height).

var _tokens: Array = []


# --- Saldırı jetonları (gruplar sırayla saldırsın) -----------------------------------
func max_tokens() -> int:
	return [1, 2, 3][clampi(Game.inst.difficulty, 0, 2)]


func request_token(e: Node) -> bool:
	_tokens = _tokens.filter(func(x): return is_instance_valid(x) and not x.dead)
	if e in _tokens:
		return true
	if _tokens.size() < max_tokens():
		_tokens.append(e)
		return true
	return false


func has_token(e: Node) -> bool:
	return e in _tokens


func release_token(e: Node) -> void:
	_tokens.erase(e)


# --- Oyuncu → düşman ----------------------------------------------------------------
## Saldırının aktif karelerinde her fizik karesinde çağrılır.
func player_attack_tick(p: Player, atk: Dictionary, hit_set: Dictionary) -> void:
	var f := p.fwd()
	var pp := p.global_position
	var is_air: bool = atk.get("air", false)
	var reach: float = float(atk["range"]) + p.reach_bonus(atk)
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead or hit_set.has(e):
			continue
		var ep: Vector3 = e.global_position
		var to := Vector3(ep.x - pp.x, 0.0, ep.z - pp.z)
		var flat := to.length()
		if flat - float(e.radius) > reach:
			continue
		var y0 := pp.y - (1.4 if is_air else 0.5)
		var y1 := pp.y + (3.4 if atk.has("launch") else 2.5)
		if atk.has("chain"):
			y1 = pp.y + 6.5  # zincir havadaki düşmanlara (harpiya) ulaşır
		if ep.y > y1 or ep.y + float(e.height) < y0:
			continue
		if flat > float(e.radius) + 0.7:
			var ang := rad_to_deg(f.angle_to(to / flat))
			if ang > float(atk["arc"]) * 0.5:
				continue
		hit_set[e] = true
		var info := {
			"dmg": float(atk["dmg"]) * p.get_damage_mult(),
			"kb": float(atk["kb"]),
			"kb_dir": (to / flat) if flat > 0.01 else f,
			"stun": float(atk["stun"]),
			"heavy": atk.get("heavy", false),
			"chain": atk.has("chain"),
			"launch": float(atk.get("launch", 0.0)),
			"float": float(atk.get("float", 0.0)),
			"air": not p.is_on_floor(),
			"from": pp,
		}
		var res: String = e.take_hit(info)
		_on_player_hit(p, e, res, info, float(atk["hitstop"]))


## Alan saldırısı (yere çakılma, Alev Girdabı vb.)
func player_aoe(p: Player, center: Vector3, radius: float, info_base: Dictionary) -> int:
	var count := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead:
			continue
		var ep: Vector3 = e.global_position
		var to := Vector3(ep.x - center.x, 0.0, ep.z - center.z)
		var flat := to.length()
		if flat - float(e.radius) > radius:
			continue
		if ep.y > center.y + 2.5 or ep.y + float(e.height) < center.y - 1.0:
			continue
		var info := info_base.duplicate()
		info["dmg"] = float(info_base["dmg"]) * p.get_damage_mult()
		info["kb_dir"] = (to / flat) if flat > 0.01 else p.fwd()
		info["from"] = center
		var res: String = e.take_hit(info)
		_on_player_hit(p, e, res, info, 0.0)
		count += 1
	return count


func _on_player_hit(p: Player, e: Node, res: String, info: Dictionary, hitstop: float) -> void:
	var g := Game.inst
	var h: float = minf(float(e.height) * 0.55, 1.3)
	if e.is_boss:
		h = 2.6 if not info.get("air", false) else 4.6
	var hit_pos: Vector3 = (e.global_position + Vector3.UP * h).lerp(p.global_position + Vector3.UP * 1.2, 0.35)
	match res:
		"blocked":
			Audio.play("clang", -2.0)
			g.fx.sparks(hit_pos, 16, Color(3.0, 2.2, 0.8))
			g.hitstop(0.035)
			g.cam.add_trauma(0.1)
		"immune":
			Audio.play("clang", -8.0, 0.7)
			g.fx.burst(hit_pos, 8, Color(0.6, 0.6, 0.8), 3.0, 0.4)
		_:
			var heavy: bool = info.get("heavy", false)
			Audio.play("hit_heavy" if heavy else "hit", 0.0 if heavy else -2.0)
			g.fx.sparks(hit_pos, 24 if heavy else 13, Color(3.0, 0.6, 0.1))
			g.fx.ash(hit_pos, 8 if heavy else 5)
			var hs := hitstop
			if res == "kill":
				hs *= 1.5
			if hs > 0.0:
				g.hitstop(hs)
			g.cam.add_trauma(0.32 if heavy else 0.16)
			if heavy:
				g.cam.kick(4.0)
			g.register_hit()
			p.add_rage(4.5 if heavy else 2.5)
			if res == "crit":
				g.ui.popup("GÖZ!", hit_pos, Color(1.0, 0.85, 0.3))
				g.fx.sparks(hit_pos, 20, Color(3.0, 2.5, 0.5), 12.0)


# --- Düşman → oyuncu ----------------------------------------------------------------
## Yakın dövüş vuruşu: origin'den fwd yönünde reach menzil ve arc açısı içinde mi?
func enemy_melee(e: Node, origin: Vector3, fwd: Vector3, reach: float, arc: float, dmg: float,
		knock: float, y_max: float = 2.6, unblockable: bool = false) -> String:
	var p := Game.inst.player
	if p == null or p.is_dead():
		return "none"
	var to := p.global_position - origin
	var vy := to.y
	to.y = 0.0
	var d := to.length()
	if d > reach + 0.4:
		return "miss"
	if vy > y_max or vy < -2.0:
		return "miss"
	if d > 0.9 and rad_to_deg(fwd.angle_to(to / d)) > arc * 0.5:
		return "miss"
	return p.take_damage(dmg * Game.inst.enemy_damage_mult(), e.global_position, knock, e, unblockable)


## Alan hasarı (yere vurma, düşen kaya)
func enemy_aoe(e: Node, center: Vector3, radius: float, dmg: float, knock: float,
		y_max: float = 2.0, unblockable: bool = false) -> String:
	var p := Game.inst.player
	if p == null or p.is_dead():
		return "none"
	var to := p.global_position - center
	var vy := to.y
	to.y = 0.0
	if to.length() > radius or vy > y_max or vy < -2.0:
		return "miss"
	var from := center
	if e != null and is_instance_valid(e):
		from = e.global_position
	return p.take_damage(dmg * Game.inst.enemy_damage_mult(), from, knock, e, unblockable, false)
