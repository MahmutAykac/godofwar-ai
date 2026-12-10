class_name Player
extends CharacterBody3D
## Player: Arkon. Hareket ("ağır ama tepkili": ivmelenme / yavaşlama), durum makinesi,
## saldırılar (hafif 1-2-3, ağır zincir, havaya kaldırma, hava kombosu, yere çakılma),
## blok / mükemmel savuşturma, yuvarlanma, infaz, öfke modu ve tamamen kodla
## yapılan iskelet animasyonu (eklemler döndürülerek, yumuşak geçişli).

signal died

# --- Hareket sabitleri -------------------------------------------------------------
const WALK_SPEED := 4.6
const RUN_SPEED := 8.2
const ACCEL := 20.0
const DECEL := 16.0
const AIR_ACCEL := 9.0
const GRAVITY := 26.0
const JUMP_VEL := 10.0
const DOUBLE_JUMP_VEL := 9.2
const ROLL_SPEED := 10.5
const ROLL_TIME := 0.5
const ROLL_IFRAME := 0.3
const ROLL_COOLDOWN := 1.0
const PARRY_WINDOW_MS := 200
const RAGE_DURATION := 8.0
const COYOTE := 0.12

enum S { MOVE, AIR, ATTACK, ROLL, BLOCK, HURT, DEAD, SLAM, EXECUTE }

## Saldırı tanımları. Süreler saniye; "active" = hitbox'ın aktif olduğu pencere.
const ATTACKS := {
	"light1": {"dur": 0.45, "active": [0.13, 0.24], "dmg": 10.0, "range": 2.7, "arc": 120.0, "kb": 3.0,
		"stun": 8.0, "hitstop": 0.055, "lunge": 3.2, "next": "light2", "pose": "slash_r", "hand": "r"},
	"light2": {"dur": 0.45, "active": [0.13, 0.24], "dmg": 11.0, "range": 2.7, "arc": 120.0, "kb": 3.5,
		"stun": 8.0, "hitstop": 0.055, "lunge": 3.2, "next": "light3", "pose": "slash_l", "hand": "l"},
	"light3": {"dur": 0.66, "active": [0.25, 0.35], "dmg": 17.0, "range": 3.0, "arc": 150.0, "kb": 8.0,
		"stun": 14.0, "hitstop": 0.075, "lunge": 4.5, "next": "", "pose": "overhead", "hand": "b"},
	"light4": {"dur": 0.75, "active": [0.22, 0.42], "dmg": 24.0, "range": 3.4, "arc": 360.0, "kb": 10.0,
		"stun": 18.0, "hitstop": 0.09, "lunge": 3.0, "next": "", "pose": "chain_sweep", "hand": "b",
		"heavy": true, "spin": 1.0},
	"whirl": {"dur": 1.1, "active": [0.2, 0.9], "dmg": 9.0, "range": 4.0, "arc": 360.0, "kb": 5.0,
		"stun": 7.0, "hitstop": 0.04, "lunge": 0.0, "next": "", "pose": "chain_sweep", "hand": "b",
		"heavy": true, "spin": 3.0, "multi": 0.18, "chain_both": 2.6},
	# --- Sparta Mızrağı ve Kalkanı: uzun menzilli dar dürtüşler, fırlatma, kalkan darbeleri ---
	"s_light1": {"dur": 0.38, "active": [0.11, 0.2], "dmg": 11.0, "range": 3.6, "arc": 50.0, "kb": 3.0,
		"stun": 9.0, "hitstop": 0.05, "lunge": 4.0, "next": "s_light2", "pose": "thrust", "hand": "r"},
	"s_light2": {"dur": 0.38, "active": [0.11, 0.2], "dmg": 12.0, "range": 3.6, "arc": 50.0, "kb": 3.5,
		"stun": 9.0, "hitstop": 0.05, "lunge": 4.0, "next": "s_light3", "pose": "thrust", "hand": "r"},
	"s_light3": {"dur": 0.62, "active": [0.22, 0.34], "dmg": 18.0, "range": 3.6, "arc": 200.0, "kb": 9.0,
		"stun": 15.0, "hitstop": 0.075, "lunge": 3.0, "next": "", "pose": "spear_sweep", "hand": "r", "heavy": true},
	"s_heavy": {"dur": 0.7, "active": [0.32, 0.36], "dmg": 0.0, "range": 0.0, "arc": 0.0, "kb": 0.0,
		"stun": 0.0, "hitstop": 0.0, "lunge": 0.5, "next": "", "pose": "throw", "hand": "r", "throw": true},
	"s_launcher": {"dur": 0.55, "active": [0.16, 0.28], "dmg": 12.0, "range": 2.6, "arc": 110.0, "kb": 1.0,
		"stun": 14.0, "hitstop": 0.07, "lunge": 2.0, "next": "", "pose": "shield_up", "hand": "r",
		"heavy": true, "launch": 11.5, "self_launch": 11.0},
	"s_air1": {"dur": 0.36, "active": [0.1, 0.2], "dmg": 10.0, "range": 3.4, "arc": 70.0, "kb": 1.0,
		"stun": 8.0, "hitstop": 0.05, "lunge": 1.5, "next": "s_air2", "pose": "thrust", "hand": "r",
		"air": true, "float": 4.2},
	"s_air2": {"dur": 0.5, "active": [0.16, 0.28], "dmg": 15.0, "range": 3.4, "arc": 160.0, "kb": 6.0,
		"stun": 12.0, "hitstop": 0.07, "lunge": 1.5, "next": "", "pose": "spear_sweep", "hand": "r",
		"air": true, "launch": -9.0},
	"s_bash": {"dur": 0.7, "active": [0.12, 0.4], "dmg": 14.0, "range": 2.4, "arc": 120.0, "kb": 13.0,
		"stun": 28.0, "hitstop": 0.09, "lunge": 9.0, "next": "", "pose": "shield_bash", "hand": "r", "heavy": true},
	"heavy": {"dur": 0.92, "active": [0.36, 0.56], "dmg": 22.0, "range": 6.8, "arc": 170.0, "kb": 10.0,
		"stun": 20.0, "hitstop": 0.1, "lunge": 1.0, "next": "", "pose": "chain_sweep", "hand": "r",
		"heavy": true, "chain": 5.8},
	"launcher": {"dur": 0.55, "active": [0.16, 0.28], "dmg": 12.0, "range": 2.8, "arc": 120.0, "kb": 1.0,
		"stun": 10.0, "hitstop": 0.07, "lunge": 2.0, "next": "", "pose": "uppercut", "hand": "r",
		"heavy": true, "launch": 11.5, "self_launch": 11.0},
	"air1": {"dur": 0.38, "active": [0.1, 0.2], "dmg": 9.0, "range": 2.8, "arc": 150.0, "kb": 1.0,
		"stun": 7.0, "hitstop": 0.05, "lunge": 1.5, "next": "air2", "pose": "slash_r", "hand": "r",
		"air": true, "float": 4.2},
	"air2": {"dur": 0.38, "active": [0.1, 0.2], "dmg": 9.0, "range": 2.8, "arc": 150.0, "kb": 1.0,
		"stun": 7.0, "hitstop": 0.05, "lunge": 1.5, "next": "air3", "pose": "slash_l", "hand": "l",
		"air": true, "float": 4.2},
	"air3": {"dur": 0.5, "active": [0.16, 0.28], "dmg": 14.0, "range": 3.0, "arc": 160.0, "kb": 6.0,
		"stun": 12.0, "hitstop": 0.07, "lunge": 1.5, "next": "", "pose": "overhead", "hand": "b",
		"air": true, "launch": -9.0},
}

var state: int = S.MOVE
var input_locked := false

# İstatistikler
var max_hp := 100.0
var hp := 100.0
var max_rage := 100.0
var rage := 0.0
var rage_active := false
var rage_timer := 0.0
var damage_mult := 1.0
var rage_gain_mult := 1.0
var rage_duration := 8.0
var chain_bonus := 0.0
var block_mult := 1.0

# Hareket durumu
var facing := 0.0
var jumps_left := 2
var coyote := 0.0
var was_on_floor := true
var land_t := 1.0
var flip_t := 1.0
var safe_timer := 0.0

# Zamanlayıcılar
var invuln := 0.0
var roll_t := 0.0
var roll_cd := 0.0
var roll_dir := Vector3.FORWARD
var block_t := 0.0
var hurt_t := 0.0
var dead_t := 0.0
var slam_t := 0.0
var slam_landed := false

# Saldırı
var attack: Dictionary = {}
var attack_name := ""
var attack_t := 0.0
var queued := ""
var hit_set: Dictionary = {}
var swing_played := false
var self_launched := false
var air_attacks := 0

# İnfaz
var exec_target: Enemy = null
var exec_t := 0.0
var exec_start := Vector3.ZERO
var exec_anchor := Vector3.ZERO
var exec_hit_done := false

# Model / animasyon
var model: Node3D
var body: Node3D
var joints: Dictionary = {}
var poses: Dictionary = {}
var blades: Dictionary = {}
var hands: Dictionary = {}
# --- Mağaza ---
var speed_mult := 1.0
var cape_material: StandardMaterial3D
var flame_color := Color(1.0, 0.42, 0.08)
# --- Sparta Mızrağı ve Kalkanı (ikinci silah) ---
var weapon := "chains"
var spear_node: Node3D
var spear_tip: Node3D
var spear_base: Node3D
var spear_mat: StandardMaterial3D
var shield_node: Node3D
var spear_thrown := false
var spear_return_t := 0.0
var _switch_t := 0.0
var trails: Dictionary = {}
var cape: Array[Node3D] = []
var cape_ang: Array[float] = []
var cape_vel: Array[float] = []
var anim_phase := 0.0
var time := 0.0
var interact_target: Node = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50.0)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	add_to_group("player")
	apply_skills()
	hp = max_hp
	_build_model()
	_build_poses()
	apply_shop()
	model.rotation.y = facing


# ======================================================================
#  MODEL (primitive'lerden iskelet hiyerarşisi)
#  gövde → baş, kollar (üst/alt), bacaklar (üst/alt); pelerin segmentleri
# ======================================================================
func _build_model() -> void:
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = Builder.ash_skin_texture()
	skin.roughness = 0.85
	var skin_plain := Builder.mat(Color(0.76, 0.74, 0.72), 0.9)
	var bronze := Builder.mat(Color(0.62, 0.4, 0.17), 0.35, 0.85)
	var leather := Builder.mat(Color(0.28, 0.16, 0.08), 0.9)
	var dark := Builder.mat(Color(0.12, 0.1, 0.09), 0.9)
	var red_paint := Builder.mat(Color(0.62, 0.03, 0.02), 0.7)
	var cape_mat := StandardMaterial3D.new()
	cape_mat.albedo_color = Color(0.52, 0.03, 0.03)
	cape_mat.roughness = 0.85
	cape_material = cape_mat
	var eye := Builder.emissive(Color(1.0, 0.55, 0.15), 4.0)

	model = Node3D.new()
	add_child(model)
	body = Builder.pivot(model, Vector3(0, 0.98, 0))

	# Kalça, kemer ve deri etek (pteruges)
	Builder.box(body, Vector3(0.44, 0.2, 0.26), leather, Vector3(0, 0.02, 0))
	Builder.box(body, Vector3(0.48, 0.07, 0.3), bronze, Vector3(0, 0.1, 0))
	for i in 5:
		var x := -0.2 + i * 0.1
		Builder.box(body, Vector3(0.09, 0.34, 0.03), leather, Vector3(x, -0.17, -0.15), Vector3(0.14, 0, 0))
		Builder.box(body, Vector3(0.09, 0.34, 0.03), leather, Vector3(x, -0.17, 0.15), Vector3(-0.14, 0, 0))

	# Gövde
	var torso := Builder.pivot(body, Vector3(0, 0.1, 0))
	Builder.box(torso, Vector3(0.42, 0.3, 0.26), skin, Vector3(0, 0.17, 0))
	Builder.box(torso, Vector3(0.6, 0.34, 0.32), skin, Vector3(0, 0.46, 0))
	Builder.sphere(torso, 0.15, skin, Vector3(-0.13, 0.47, -0.1), Vector3(1.1, 0.8, 0.6))
	Builder.sphere(torso, 0.15, skin, Vector3(0.13, 0.47, -0.1), Vector3(1.1, 0.8, 0.6))
	Builder.sphere(torso, 0.16, skin, Vector3(-0.34, 0.6, 0))
	Builder.sphere(torso, 0.16, skin, Vector3(0.34, 0.6, 0))
	Builder.box(torso, Vector3(0.24, 0.12, 0.24), skin, Vector3(0, 0.66, 0))
	Builder.sphere(torso, 0.19, bronze, Vector3(-0.37, 0.66, 0), Vector3(1, 0.55, 1))
	# Göğüs kayışı
	Builder.box(torso, Vector3(0.07, 0.62, 0.36), leather, Vector3(0, 0.38, 0), Vector3(0, 0, 0.75))
	joints["torso"] = torso

	# Baş
	var head := Builder.pivot(torso, Vector3(0, 0.7, 0))
	Builder.cyl(head, 0.08, 0.09, 0.14, skin_plain, Vector3(0, 0.06, 0))
	Builder.sphere(head, 0.14, skin, Vector3(0, 0.24, -0.01), Vector3(0.95, 1.12, 1.0))
	Builder.box(head, Vector3(0.18, 0.1, 0.1), dark, Vector3(0, 0.12, -0.07))
	Builder.sphere(head, 0.022, eye, Vector3(-0.05, 0.26, -0.13))
	Builder.sphere(head, 0.022, eye, Vector3(0.05, 0.26, -0.13))
	Builder.box(head, Vector3(0.035, 0.24, 0.02), red_paint, Vector3(0.045, 0.28, -0.135))
	Builder.box(head, Vector3(0.03, 0.03, 0.26), red_paint, Vector3(0, 0.38, 0.0))
	joints["head"] = head

	# Kollar + Kor Zincirleri kılıçları
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ua := Builder.pivot(torso, Vector3(0.38 * sx, 0.6, 0))
		Builder.capsule(ua, 0.1, 0.4, skin, Vector3(0, -0.17, 0))
		var la := Builder.pivot(ua, Vector3(0, -0.34, 0))
		Builder.capsule(la, 0.085, 0.36, skin, Vector3(0, -0.15, 0))
		Builder.cyl(la, 0.1, 0.095, 0.2, bronze, Vector3(0, -0.17, 0))
		Builder.torus(la, 0.08, 0.11, Builder.mat(Color(0.3, 0.28, 0.26), 0.5, 0.9), Vector3(0, -0.06, 0), Vector3.ZERO, true)
		var hand := Builder.pivot(la, Vector3(0, -0.32, 0))
		hands[side] = hand
		Builder.box(hand, Vector3(0.11, 0.11, 0.11), skin_plain)
		joints["ua_" + side] = ua
		joints["la_" + side] = la
		blades[side] = _make_blade(hand, bronze, leather)
		var tr := SwordTrail.new()
		add_child(tr)
		trails[side] = tr

	# Bacaklar
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ul := Builder.pivot(body, Vector3(0.13 * sx, -0.04, 0))
		Builder.capsule(ul, 0.12, 0.48, skin, Vector3(0, -0.22, 0))
		var ll := Builder.pivot(ul, Vector3(0, -0.45, 0))
		Builder.capsule(ll, 0.09, 0.44, skin, Vector3(0, -0.2, 0))
		Builder.cyl(ll, 0.105, 0.1, 0.22, bronze, Vector3(0, -0.22, -0.01))
		Builder.box(ll, Vector3(0.13, 0.07, 0.26), leather, Vector3(0, -0.46, -0.05))
		joints["ul_" + side] = ul
		joints["ll_" + side] = ll

	_build_spear(torso, bronze, leather)

	# Kızıl pelerin: sırttan sarkan 4 segment (basit yay-sönüm fiziği ile sallanır)
	var attach := Builder.pivot(torso, Vector3(0, 0.66, 0.18))
	var parent: Node3D = attach
	for i in 4:
		var seg := Builder.pivot(parent, Vector3(0, 0.0 if i == 0 else -0.3, 0))
		Builder.box(seg, Vector3(0.5 + i * 0.05, 0.31, 0.025), cape_mat, Vector3(0, -0.15, 0))
		cape.append(seg)
		cape_ang.append(0.1)
		cape_vel.append(0.0)
		parent = seg


## Sparta Mızrağı (sağ el) ve Kalkanı (gövdenin önünde, sol kolla tutulur)
func _build_spear(torso: Node3D, bronze: Material, leather: Material) -> void:
	spear_node = Builder.pivot(hands["r"], Vector3(0, -0.02, 0))
	Builder.cyl(spear_node, 0.03, 0.035, 2.5, Builder.mat(Color(0.35, 0.22, 0.12), 0.8), Vector3(0, 0, -0.45), Vector3(PI / 2.0, 0, 0), 6)
	Builder.cyl(spear_node, 0.045, 0.045, 0.25, leather, Vector3.ZERO, Vector3(PI / 2.0, 0, 0), 6)
	spear_mat = Builder.emissive(Color(1.0, 0.55, 0.15), 1.2, Color(0.85, 0.6, 0.25))
	spear_mat.metallic = 0.9
	Builder.cone(spear_node, 0.08, 0.5, spear_mat, Vector3(0, 0, -1.95), Vector3(-PI / 2.0, 0, 0), 6)
	Builder.cone(spear_node, 0.045, 0.2, bronze, Vector3(0, 0, 0.85), Vector3(PI / 2.0, 0, 0), 6)
	spear_tip = Builder.pivot(spear_node, Vector3(0, 0, -2.2))
	spear_base = Builder.pivot(spear_node, Vector3(0, 0, -1.2))
	shield_node = Builder.pivot(torso, Vector3(-0.28, 0.42, -0.32))
	var gold := Builder.mat(Color(0.85, 0.6, 0.22), 0.3, 0.95)
	Builder.cyl(shield_node, 0.44, 0.44, 0.06, gold, Vector3.ZERO, Vector3(PI / 2.0, 0, 0), 18)
	Builder.torus(shield_node, 0.4, 0.47, bronze, Vector3.ZERO, Vector3(PI / 2.0, 0, 0), true)
	var red := Builder.mat(Color(0.6, 0.04, 0.03), 0.6)
	Builder.box(shield_node, Vector3(0.06, 0.5, 0.02), red, Vector3(-0.1, -0.02, -0.04), Vector3(0, 0, -0.35))
	Builder.box(shield_node, Vector3(0.06, 0.5, 0.02), red, Vector3(0.1, -0.02, -0.04), Vector3(0, 0, 0.35))
	spear_node.visible = false
	shield_node.visible = false


## Silah değiştir (V / D-pad yukarı). Mızrak 1. Bölüm bitince açılır.
func switch_weapon() -> void:
	if not Game.inst.spear_unlocked():
		Game.inst.ui.toast("Sparta Mızrağı henüz kazanılmadı (Bölüm I'i bitir).", 2.5)
		return
	set_weapon("spear" if weapon == "chains" else "chains")
	SaveManager.data["weapon"] = weapon
	Audio.play("chain" if weapon == "chains" else "clang", -4.0, 1.2)
	Game.inst.fx.sparks(global_position + Vector3.UP * 1.2, 16, Color(3.0, 1.6, 0.4), 4.0)
	Game.inst.ui.toast("Silah: " + weapon_name(), 1.5)


func set_weapon(w: String) -> void:
	weapon = w
	var sp := weapon == "spear"
	for side in blades:
		var b: Dictionary = blades[side]
		(b["root"] as Node3D).visible = not sp
	_set_chain("r", 0.0)
	_set_chain("l", 0.0)
	spear_node.visible = sp and not spear_thrown
	shield_node.visible = sp


func weapon_name() -> String:
	return "Sparta Mızrağı ve Kalkanı" if weapon == "spear" else "Kor Zincirleri"


## Seçili silaha göre saldırı adını çevir
func _wa(aname: String) -> String:
	if weapon != "spear":
		return aname
	var m := {"light1": "s_light1", "air1": "s_air1", "heavy": "s_heavy", "launcher": "s_launcher", "whirl": "s_bash"}
	return m.get(aname, aname)


func _throw_spear() -> void:
	spear_thrown = true
	spear_node.visible = false
	spear_return_t = 1.1
	var ps := Effects.PlayerSpear.new()
	ps.owner_player = self
	ps.dir = fwd()
	ps.dmg = 26.0 * get_damage_mult()
	Game.inst.level.root.add_child(ps)
	ps.global_position = global_position + Vector3.UP * 1.5 + fwd() * 0.6
	Audio.play("whoosh_big", -2.0, 1.4)


func _make_blade(hand: Node3D, bronze: Material, leather: Material) -> Dictionary:
	var holder := Builder.pivot(hand, Vector3(0, -0.02, 0))
	var root := Builder.pivot(holder)
	Builder.cyl(root, 0.025, 0.025, 0.16, leather, Vector3.ZERO, Vector3(PI / 2.0, 0, 0), 6)
	Builder.box(root, Vector3(0.2, 0.04, 0.05), bronze, Vector3(0, 0, -0.1))
	var blade_mat := Builder.emissive(Color(1.0, 0.42, 0.08), 2.2, Color(0.85, 0.45, 0.2))
	Builder.box(root, Vector3(0.075, 0.025, 0.72), blade_mat, Vector3(0, 0, -0.47))
	var flame := Builder.sphere(root, 0.5, Builder.additive(Color(1.0, 0.35, 0.05, 0.4)), Vector3(0, 0, -0.47),
		Vector3(0.14, 0.11, 0.85), 8, false)
	var tip := Builder.pivot(root, Vector3(0, 0, -0.86))
	var base := Builder.pivot(root, Vector3(0, 0, -0.16))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.2)
	light.omni_range = 4.0
	light.light_energy = 0.9
	light.position = Vector3(0, 0, -0.45)
	root.add_child(light)
	# Zincir: el ile kılıç arasında; ağır saldırıda uzar
	var chain := Builder.pivot(holder)
	Builder.cyl(chain, 0.02, 0.02, 1.0, Builder.emissive(Color(1.0, 0.3, 0.05), 1.5, Color(0.25, 0.2, 0.18)),
		Vector3(0, 0, -0.5), Vector3(PI / 2.0, 0, 0), 6, false)
	chain.visible = false
	return {"root": root, "chain": chain, "tip": tip, "base": base, "light": light, "flame": flame, "ext": 0.0,
		"blade_mat": blade_mat, "flame_mat": flame.material_override}


func _set_chain(side: String, ext: float) -> void:
	var b: Dictionary = blades[side]
	b["ext"] = ext
	var root: Node3D = b["root"]
	root.position.z = -ext
	var chain: Node3D = b["chain"]
	chain.visible = ext > 0.05
	chain.scale = Vector3(1, 1, maxf(ext, 0.01))


# ======================================================================
#  POZLAR (eklem hedef açıları)
# ======================================================================
func _rest() -> Dictionary:
	return {
		"torso": Vector3(-0.04, 0, 0), "head": Vector3.ZERO,
		"ua_l": Vector3(0.12, 0, -0.16), "la_l": Vector3(0.45, 0, 0),
		"ua_r": Vector3(0.12, 0, 0.16), "la_r": Vector3(0.45, 0, 0),
		"ul_l": Vector3(0.05, 0, -0.03), "ll_l": Vector3(-0.1, 0, 0),
		"ul_r": Vector3(-0.05, 0, 0.03), "ll_r": Vector3(-0.1, 0, 0),
	}


func _P(over: Dictionary) -> Dictionary:
	var p := _rest()
	for k in over:
		p[k] = over[k]
	return p


func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var r := a.duplicate()
	for k in b:
		r[k] = b[k]
	return r


## Sol/sağ ayna pozu
func _mirror(p: Dictionary) -> Dictionary:
	var m := {}
	for k in p:
		var v: Vector3 = p[k]
		var key: String = k
		if key.ends_with("_l"):
			key = key.substr(0, key.length() - 2) + "_r"
		elif key.ends_with("_r"):
			key = key.substr(0, key.length() - 2) + "_l"
		m[key] = Vector3(v.x, -v.y, -v.z)
	return m


func _build_poses() -> void:
	var stance := {"ul_l": Vector3(0.4, 0, -0.08), "ll_l": Vector3(-0.35, 0, 0),
		"ul_r": Vector3(-0.3, 0, 0.08), "ll_r": Vector3(-0.25, 0, 0)}
	var lunge := {"ul_l": Vector3(0.65, 0, -0.08), "ll_l": Vector3(-0.55, 0, 0),
		"ul_r": Vector3(-0.45, 0, 0.08), "ll_r": Vector3(-0.2, 0, 0)}
	var sr_w := _P(_merge(stance, {"torso": Vector3(-0.08, -0.75, 0), "ua_r": Vector3(1.1, 0, 1.35),
		"la_r": Vector3(0.6, 0, 0), "ua_l": Vector3(0.5, 0, -0.5), "la_l": Vector3(1.1, 0, 0)}))
	var sr_s := _P(_merge(stance, {"torso": Vector3(-0.18, 0.85, 0), "ua_r": Vector3(1.45, 0, -0.35),
		"la_r": Vector3(0.1, 0, 0), "ua_l": Vector3(0.2, 0, -0.7), "la_l": Vector3(0.7, 0, 0)}))
	poses["slash_r"] = {"windup": sr_w, "strike": sr_s}
	poses["slash_l"] = {"windup": _mirror(sr_w), "strike": _mirror(sr_s)}
	poses["overhead"] = {
		"windup": _P(_merge(stance, {"torso": Vector3(0.3, 0, 0), "ua_l": Vector3(2.7, 0, -0.35),
			"ua_r": Vector3(2.7, 0, 0.35), "la_l": Vector3(0.5, 0, 0), "la_r": Vector3(0.5, 0, 0)})),
		"strike": _P(_merge(lunge, {"torso": Vector3(-0.5, 0, 0), "ua_l": Vector3(0.95, 0, -0.12),
			"ua_r": Vector3(0.95, 0, 0.12), "la_l": Vector3(0.05, 0, 0), "la_r": Vector3(0.05, 0, 0)})),
	}
	poses["chain_sweep"] = {
		"windup": _P(_merge(stance, {"torso": Vector3(-0.05, -1.25, 0), "ua_r": Vector3(1.3, 0, 1.5),
			"la_r": Vector3(0.2, 0, 0), "ua_l": Vector3(0.6, 0, -0.9), "la_l": Vector3(0.8, 0, 0)})),
		"strike": _P(_merge(stance, {"torso": Vector3(-0.12, 1.35, 0), "ua_r": Vector3(1.5, 0, -0.5),
			"la_r": Vector3(0.0, 0, 0), "ua_l": Vector3(0.3, 0, -1.0), "la_l": Vector3(0.6, 0, 0)})),
	}
	var crouch := {"ul_l": Vector3(0.7, 0, -0.1), "ll_l": Vector3(-1.0, 0, 0),
		"ul_r": Vector3(0.2, 0, 0.1), "ll_r": Vector3(-0.9, 0, 0)}
	poses["uppercut"] = {
		"windup": _P(_merge(crouch, {"torso": Vector3(-0.35, -0.3, 0), "ua_r": Vector3(-0.5, 0, 0.3),
			"la_r": Vector3(0.8, 0, 0), "ua_l": Vector3(0.6, 0, -0.4), "la_l": Vector3(1.0, 0, 0)})),
		"strike": _P(_merge(stance, {"torso": Vector3(0.25, 0.2, 0), "ua_r": Vector3(2.9, 0, 0.15),
			"la_r": Vector3(0.1, 0, 0), "ua_l": Vector3(0.3, 0, -0.6)})),
	}
	# Mızrak pozları (mızrak elin -Z yönünde: kol açısı ~0 iken ileri bakar)
	var shield_arm := {"ua_l": Vector3(0.9, 0, 0.25), "la_l": Vector3(1.1, 0, 0)}
	poses["thrust"] = {
		"windup": _P(_merge(_merge(stance, shield_arm), {"torso": Vector3(0, 0.35, 0), "ua_r": Vector3(-0.5, 0, 0.2), "la_r": Vector3(0.3, 0, 0)})),
		"strike": _P(_merge(_merge(lunge, shield_arm), {"torso": Vector3(-0.15, -0.35, 0), "ua_r": Vector3(0.45, 0, 0.05), "la_r": Vector3(0.0, 0, 0)})),
	}
	poses["spear_sweep"] = {
		"windup": _P(_merge(_merge(stance, shield_arm), {"torso": Vector3(0, -0.9, 0), "ua_r": Vector3(0.3, 0, 1.3), "la_r": Vector3(0.2, 0, 0)})),
		"strike": _P(_merge(_merge(stance, shield_arm), {"torso": Vector3(-0.1, 1.0, 0), "ua_r": Vector3(0.4, 0, -0.2), "la_r": Vector3(0.0, 0, 0)})),
	}
	poses["throw"] = {
		"windup": _P(_merge(_merge(stance, shield_arm), {"torso": Vector3(0.25, 0.5, 0), "ua_r": Vector3(2.8, 0, 0.3), "la_r": Vector3(0.4, 0, 0)})),
		"strike": _P(_merge(_merge(lunge, shield_arm), {"torso": Vector3(-0.25, -0.4, 0), "ua_r": Vector3(1.2, 0, 0.1), "la_r": Vector3(0.0, 0, 0)})),
	}
	poses["shield_up"] = {
		"windup": _P(_merge(crouch, {"torso": Vector3(-0.35, 0, 0), "ua_l": Vector3(0.5, 0, 0.2), "la_l": Vector3(1.2, 0, 0)})),
		"strike": _P(_merge(stance, {"torso": Vector3(0.3, 0, 0), "ua_l": Vector3(2.2, 0, 0.2), "la_l": Vector3(0.3, 0, 0)})),
	}
	poses["shield_bash"] = {
		"windup": _P(_merge(stance, {"torso": Vector3(0, 0.6, 0), "ua_l": Vector3(0.9, 0, 0.3), "la_l": Vector3(1.2, 0, 0)})),
		"strike": _P(_merge(lunge, {"torso": Vector3(-0.3, -0.4, 0), "ua_l": Vector3(1.4, 0, 0.3), "la_l": Vector3(0.6, 0, 0)})),
	}

	poses["block"] = _P({"torso": Vector3(-0.15, 0, 0), "ua_l": Vector3(1.35, 0, 0.35), "la_l": Vector3(1.35, 0, 0),
		"ua_r": Vector3(1.35, 0, -0.35), "la_r": Vector3(1.35, 0, 0), "ul_l": Vector3(0.35, 0, -0.1),
		"ll_l": Vector3(-0.4, 0, 0), "ul_r": Vector3(-0.2, 0, 0.1), "ll_r": Vector3(-0.35, 0, 0)})
	poses["tuck"] = _P({"torso": Vector3(-0.6, 0, 0), "head": Vector3(-0.4, 0, 0), "ua_l": Vector3(1.2, 0, -0.2),
		"ua_r": Vector3(1.2, 0, 0.2), "la_l": Vector3(1.6, 0, 0), "la_r": Vector3(1.6, 0, 0),
		"ul_l": Vector3(1.7, 0, 0), "ll_l": Vector3(-2.2, 0, 0), "ul_r": Vector3(1.7, 0, 0), "ll_r": Vector3(-2.2, 0, 0)})
	poses["hurt"] = _P({"torso": Vector3(0.4, 0, 0.12), "head": Vector3(0.35, 0, 0), "ua_l": Vector3(-0.3, 0, -0.7),
		"ua_r": Vector3(-0.3, 0, 0.7), "ul_l": Vector3(0.3, 0, 0), "ll_l": Vector3(-0.5, 0, 0)})
	poses["dead"] = _P({"torso": Vector3(0.2, 0, 0), "head": Vector3(0.5, 0, 0), "ua_l": Vector3(0.3, 0, -1.3),
		"ua_r": Vector3(0.3, 0, 1.3), "la_l": Vector3(0.2, 0, 0), "la_r": Vector3(0.2, 0, 0),
		"ul_l": Vector3(0.2, 0, -0.2), "ul_r": Vector3(0.1, 0, 0.2)})


# ======================================================================
#  ANA DÖNGÜ
# ======================================================================
func _physics_process(delta: float) -> void:
	if Game.inst == null:
		return
	var dt := delta
	time += dt
	invuln = maxf(0.0, invuln - dt)
	roll_cd = maxf(0.0, roll_cd - dt)
	land_t += dt
	flip_t += dt * 2.2

	match state:
		S.MOVE, S.AIR:
			_update_locomotion(dt)
		S.ATTACK:
			_update_attack(dt)
		S.ROLL:
			_update_roll(dt)
		S.BLOCK:
			_update_block(dt)
		S.HURT:
			_update_hurt(dt)
		S.SLAM:
			_update_slam(dt)
		S.EXECUTE:
			_update_execute(dt)
		S.DEAD:
			_update_dead(dt)

	var pre_vy := velocity.y
	move_and_slide()
	_post_move(dt, pre_vy)
	_animate(dt)
	_update_cape(dt)
	_update_blades(dt)
	_update_trails()
	_update_rage(dt)
	_update_spear(dt)
	if state != S.DEAD and state != S.EXECUTE:
		_scan_interact()


func _gravity(dt: float, scale: float = 1.0) -> void:
	velocity.y = maxf(velocity.y - GRAVITY * scale * dt, -40.0)


func _decel(dt: float, rate: float = DECEL) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(Vector3.ZERO, rate * dt)
	velocity.x = hv.x
	velocity.z = hv.z


## Hareketli platform / sal üstünde değil mi? (güvenli yeniden doğma noktası kaydı için)
func on_static_floor() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.6:
			var col := c.get_collider()
			if col is AnimatableBody3D:
				return false
			if col is StaticBody3D and (col as StaticBody3D).collision_layer == 0:
				return false
	return true


func fwd() -> Vector3:
	return Vector3(-sin(facing), 0.0, -cos(facing))


func is_dead() -> bool:
	return state == S.DEAD


func _cam_dir() -> Vector3:
	var inp := InputManager.get_move()
	var cam := Game.inst.cam
	return cam.forward_flat() * inp.y + cam.right_flat() * inp.x


func _face_dir(dir: Vector3, dt: float, speed: float = 12.0) -> void:
	if dir.length() > 0.05:
		facing = lerp_angle(facing, atan2(-dir.x, -dir.z), 1.0 - exp(-speed * dt))


func _face_lock(dt: float) -> bool:
	var lt := Game.inst.cam.lock_target
	if lt == null:
		return false
	var to := lt.global_position - global_position
	to.y = 0.0
	_face_dir(to, dt, 14.0)
	return true


# --- Hareket -------------------------------------------------------------------
func _update_locomotion(dt: float) -> void:
	var dir := Vector3.ZERO if input_locked else _cam_dir()
	var amount := minf(1.0, dir.length())
	var run := InputManager.held("sprint") and not input_locked
	var locked := Game.inst.cam.lock_target != null
	var spd := (RUN_SPEED if run else WALK_SPEED) * amount * speed_mult
	if locked and not run:
		spd *= 0.85
	var target := (dir.normalized() * spd) if amount > 0.05 else Vector3.ZERO
	var hv := Vector3(velocity.x, 0, velocity.z)
	var acc := ACCEL if target.length() > hv.length() else DECEL
	if not is_on_floor():
		acc = AIR_ACCEL
	hv = hv.move_toward(target, acc * dt)
	velocity.x = hv.x
	velocity.z = hv.z
	if not (locked and not run and _face_lock(dt)):
		_face_dir(dir, dt, 11.0)
	_gravity(dt)

	if input_locked:
		return
	var on_floor := is_on_floor()
	if InputManager.consume("jump"):
		if (on_floor or coyote > 0.0) and jumps_left == 2:
			velocity.y = JUMP_VEL
			jumps_left = 1
			coyote = 0.0
			state = S.AIR
			Audio.play("jump", -4.0)
		elif jumps_left > 0:
			velocity.y = DOUBLE_JUMP_VEL
			jumps_left = 0
			flip_t = 0.0
			Audio.play("jump", -2.0, 1.25)
			Game.inst.fx.embers(global_position + Vector3.UP * 0.3, 10, 0.4)
	if InputManager.consume("roll") and roll_cd <= 0.0 and on_floor:
		_start_roll(dir)
		return
	if InputManager.consume("attack_light"):
		if on_floor:
			_start_attack(_wa("light1"))
		elif air_attacks < 3:
			_start_attack(_wa("air1"))
		return
	if InputManager.consume("attack_heavy"):
		if on_floor:
			_start_heavy()
		else:
			_start_slam()
		return
	if InputManager.consume("slam") and not on_floor:
		_start_slam()
		return
	if InputManager.held("block") and on_floor:
		state = S.BLOCK
		block_t = 0.0
		return
	_common_actions()


## Ağır saldırı: zincir savuruşu ya da mızrak fırlatma (mızrak elde değilse kalkan darbesi)
func _start_heavy() -> void:
	if weapon == "spear" and spear_thrown:
		_start_attack("s_bash")
	else:
		_start_attack(_wa("heavy"))


## Her durumda kullanılabilen eylemler: öfke, etkileşim, kilitlenme, silah değiştirme
func _common_actions() -> void:
	if InputManager.consume("use_heal"):
		use_potion("heal")
	if InputManager.consume("use_rage"):
		use_potion("rage")
	if InputManager.consume("switch_weapon"):
		switch_weapon()
	if InputManager.consume("rage"):
		try_rage()
	if InputManager.consume("interact"):
		_try_interact()
	if InputManager.consume("lock_on"):
		Game.inst.cam.toggle_lock()


# --- Saldırılar -----------------------------------------------------------------
func _start_attack(aname: String) -> void:
	attack = ATTACKS[aname]
	attack_name = aname
	attack_t = 0.0
	queued = ""
	hit_set.clear()
	swing_played = false
	self_launched = false
	state = S.ATTACK
	_aim_assist()
	if attack.get("air", false):
		air_attacks += 1
		velocity.y = maxf(velocity.y, 1.5)


## Yumuşak hedefleme: kilitli hedefe ya da yakındaki düşmana dön.
func _aim_assist() -> void:
	if _face_lock(1.0):
		return
	var dir := _cam_dir()
	var best: Node3D = null
	var bd := 5.5
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead:
			continue
		var to: Vector3 = e.global_position - global_position
		to.y = 0.0
		var d := to.length() - float(e.radius)
		if d > bd:
			continue
		if dir.length() > 0.2 and to.length() > 0.1 and rad_to_deg(dir.angle_to(to)) > 75.0:
			continue
		best = e
		bd = d
	if best != null:
		var to2 := best.global_position - global_position
		facing = atan2(-to2.x, -to2.z)
	elif dir.length() > 0.2:
		facing = atan2(-dir.x, -dir.z)


## Yetenek ağacı etkileri:
##  Kılıç Ustalığı  : her seviye +%10 hasar; 3. seviyede 4. kombo vuruşu
##  Zincir Sanatı   : her seviye ağır saldırı menzili +0.7 m; 2. seviyede Alev Girdabı (E + Sağ Tık)
##  Savaşçı Bedeni  : her seviye +15 maksimum can ve daha dayanıklı blok
##  Tanrı Öfkesi    : her seviye Öfke Modu +1.5 sn ve %15 daha hızlı öfke dolumu
## Mağaza etkileri: tılsımlar (hız) ve görünüm (pelerin / alev rengi)
func apply_shop() -> void:
	speed_mult = 1.12 if Shop.owns("sandals") else 1.0
	Game.inst.orb_radius = 16.0 if Shop.owns("magnet") else 8.0
	if cape_material != null:
		cape_material.albedo_color = Shop.equipped_color("cape")
	flame_color = Shop.equipped_color("flame")
	for side in blades:
		var b: Dictionary = blades[side]
		var bm: StandardMaterial3D = b["blade_mat"]
		bm.emission = flame_color
		bm.albedo_color = flame_color.lerp(Color(0.85, 0.8, 0.75), 0.5)
		var fm: StandardMaterial3D = b["flame_mat"]
		fm.albedo_color = Color(flame_color.r, flame_color.g * 0.85, flame_color.b, 0.4)
		if trails.has(side):
			(trails[side] as SwordTrail).color = flame_color


## İksir kullan (H: Ambrosia, G: Öfke İksiri)
func use_potion(id: String) -> void:
	if state == S.DEAD:
		return
	if id == "heal" and hp >= max_hp:
		Game.inst.ui.toast("Canın zaten dolu.", 1.2)
		return
	if id == "rage" and (rage_active or rage >= max_rage):
		Game.inst.ui.toast("Öfken zaten dolu.", 1.2)
		return
	if not Shop.use_potion(id):
		Game.inst.ui.toast("%s kalmadı — sunaktaki mağazadan al." % Shop.item(id)["name"], 2.0)
		return
	var c := Color(0.6, 3.0, 0.7)
	if id == "heal":
		heal(max_hp * 0.5)
	else:
		rage = max_rage
		c = Color(3.0, 0.4, 0.1)
	Audio.play("pickup", -2.0, 0.8)
	Game.inst.fx.burst(global_position + Vector3.UP * 1.2, 24, c, 3.0, 0.7, 0.07, -1.5)


func apply_skills() -> void:
	var sw := SaveManager.skill("sword")
	var ch := SaveManager.skill("chain")
	var bd := SaveManager.skill("body")
	var rg := SaveManager.skill("rage")
	var old_max := max_hp
	max_hp = float(SaveManager.data.get("max_hp", 100.0)) + bd * 15.0
	max_rage = float(SaveManager.data.get("max_rage", 100.0))
	if old_max > 0.0 and hp > 0.0:
		hp = minf(max_hp, hp + (max_hp - old_max))
	damage_mult = 1.0 + sw * 0.1
	block_mult = 1.0 + bd * 0.35
	rage_duration = 8.0 + rg * 1.5
	rage_gain_mult = 1.0 + rg * 0.15
	chain_bonus = ch * 0.7


func has_fourth_combo() -> bool:
	return SaveManager.skill("sword") >= 3


func has_whirl() -> bool:
	return SaveManager.skill("chain") >= 2


func reach_bonus(atk: Dictionary) -> float:
	return chain_bonus if atk.has("chain") else 0.0


func _update_attack(dt: float) -> void:
	attack_t += dt
	var a0: float = attack["active"][0]
	var a1: float = attack["active"][1]
	var dur: float = attack["dur"]
	var is_air: bool = attack.get("air", false)
	var f := fwd()
	var lunge: float = attack["lunge"]
	if attack_t < a1:
		var k := 1.0 - attack_t / a1
		velocity.x = f.x * lunge * k * 1.6
		velocity.z = f.z * lunge * k * 1.6
	else:
		_decel(dt, 20.0)
	if is_air:
		velocity.y = lerpf(velocity.y, 0.4, 1.0 - exp(-10.0 * dt))
	else:
		_gravity(dt)

	# Zincir uzaması (ağır saldırı)
	var chain_len: float = attack.get("chain", 0.0)
	if chain_len > 0.0:
		var s0 := a0 - 0.1
		var u := clampf((attack_t - s0) / (a1 - s0 + 0.18), 0.0, 1.0)
		_set_chain("r", chain_len * sin(u * PI))
	var both: float = attack.get("chain_both", 0.0)
	if both > 0.0:
		var u2 := clampf(attack_t / dur, 0.0, 1.0)
		var e2 := both * minf(1.0, sin(u2 * PI) * 2.0)
		_set_chain("r", e2)
		_set_chain("l", e2)
		if Engine.get_physics_frames() % 3 == 0:
			for sd in ["r", "l"]:
				Game.inst.fx.embers((blades[sd]["tip"] as Node3D).global_position, 2, 0.2)
	# Çoklu vuruş (Alev Girdabı): isabet listesi aralıklarla temizlenir
	var multi: float = attack.get("multi", 0.0)
	if multi > 0.0 and fmod(attack_t, multi) < dt:
		hit_set.clear()
		if attack_t > a0:
			Audio.play("swing", -8.0, 1.3)

	if not swing_played and attack_t >= a0 - 0.05:
		swing_played = true
		Audio.play("swing_heavy" if chain_len > 0.0 or attack_name == "launcher" else "swing", -3.0)
		if chain_len > 0.0:
			Audio.play("chain", -6.0)
	if attack.has("throw"):
		if attack_t >= a0 and not spear_thrown:
			_throw_spear()
	elif attack_t >= a0 and attack_t <= a1:
		Game.inst.combat.player_attack_tick(self, attack, hit_set)

	# Kombo tamponu
	if attack_t > 0.08 and queued == "":
		var nxt: String = attack["next"]
		if attack_name == "light3" and has_fourth_combo():
			nxt = "light4"
		if nxt != "" and InputManager.consume("attack_light"):
			queued = nxt
		elif InputManager.consume("attack_heavy"):
			if attack_name in ["light1", "light2", "s_light1", "s_light2"]:
				queued = _wa("launcher")
			elif is_air:
				queued = "!slam"
		elif is_air and InputManager.consume("slam"):
			queued = "!slam"
	var cancel_t := a1 + (dur - a1) * 0.3
	if attack_t >= cancel_t and queued != "":
		var q := queued
		queued = ""
		_set_chain("r", 0.0)
		if q == "!slam":
			_start_slam()
		else:
			_start_attack(q)
		return
	if attack_t > a1 and roll_cd <= 0.0 and is_on_floor() and InputManager.consume("roll"):
		_set_chain("r", 0.0)
		_start_roll(_cam_dir())
		return
	# Havaya kaldırma: kendini de havaya fırlat
	if attack.has("self_launch") and attack_t >= a1 and not self_launched:
		self_launched = true
		velocity.y = float(attack["self_launch"])
		air_attacks = 0
		jumps_left = 0
		state = S.AIR
		Audio.play("jump", -3.0)
		return
	if is_air and is_on_floor() and attack_t > a1:
		_end_attack()
		return
	if attack_t >= dur:
		_end_attack()


func _end_attack() -> void:
	_set_chain("r", 0.0)
	_set_chain("l", 0.0)
	state = S.MOVE if is_on_floor() else S.AIR


# --- Yere çakılma ---------------------------------------------------------------
func _start_slam() -> void:
	state = S.SLAM
	slam_t = 0.0
	slam_landed = false
	velocity = Vector3(0, 4.0, 0)
	Audio.play("whoosh_big", -4.0)


func _update_slam(dt: float) -> void:
	slam_t += dt
	velocity.x = 0.0
	velocity.z = 0.0
	if not slam_landed:
		if slam_t < 0.16:
			velocity.y = lerpf(velocity.y, 1.0, 1.0 - exp(-12.0 * dt))
		else:
			velocity.y = -34.0
		if slam_t > 0.16 and is_on_floor():
			slam_landed = true
			slam_t = 0.0
			_slam_impact()
	else:
		_gravity(dt)
		if slam_t > 0.42:
			state = S.MOVE


func _slam_impact() -> void:
	var g := Game.inst
	var c := global_position
	g.combat.player_aoe(self, c, 4.8, {"dmg": 20.0, "kb": 9.0, "launch": 7.0, "stun": 16.0, "heavy": true})
	g.fx.dust(c, 34, 1.5, Color(0.4, 0.34, 0.3), 7.0)
	g.fx.ring(c, 1.0, 40, Color(3.0, 0.8, 0.15), 9.0)
	g.fx.sparks(c + Vector3.UP * 0.3, 20, Color(3.0, 0.7, 0.1), 8.0)
	Audio.play("boom", -2.0)
	g.cam.add_trauma(0.55)
	g.cam.kick(6.0)
	g.hitstop(0.07)


# --- Yuvarlanma -----------------------------------------------------------------
func _start_roll(dir: Vector3) -> void:
	if dir.length() < 0.1:
		dir = fwd()
	roll_dir = dir.normalized()
	facing = atan2(-roll_dir.x, -roll_dir.z)
	state = S.ROLL
	roll_t = 0.0
	invuln = ROLL_IFRAME
	roll_cd = ROLL_COOLDOWN
	_set_chain("r", 0.0)
	Audio.play("roll", -3.0)


func _update_roll(dt: float) -> void:
	roll_t += dt
	var sp := ROLL_SPEED * (1.0 - roll_t / ROLL_TIME * 0.6)
	velocity.x = roll_dir.x * sp
	velocity.z = roll_dir.z * sp
	_gravity(dt)
	if roll_t >= ROLL_TIME:
		state = S.MOVE
		if roll_t < ROLL_TIME + 0.05:
			Game.inst.fx.dust(global_position, 6, 0.4)


# --- Blok / savuşturma ----------------------------------------------------------
func _update_block(dt: float) -> void:
	block_t += dt
	_decel(dt, 30.0)
	_gravity(dt)
	_face_lock(dt)
	if not InputManager.held("block") or input_locked:
		state = S.MOVE
		return
	if roll_cd <= 0.0 and InputManager.consume("roll"):
		_start_roll(_cam_dir())
		return
	# Kalkan Hücumu (mızrak): blok tutarken ağır saldırı
	if weapon == "spear" and InputManager.consume("attack_heavy"):
		_start_attack("s_bash")
		Audio.play("clang", -4.0, 0.8)
		return
	# Alev Girdabı: blok tutarken ağır saldırı (Zincir Sanatı 2. seviye)
	if has_whirl() and InputManager.consume("attack_heavy"):
		_start_attack("whirl")
		Audio.play("chain", -2.0)
		Game.inst.fx.ring(global_position, 1.0, 30, Color(3.0, 0.7, 0.1), 6.0)
		return
	_common_actions()


func _on_parry(attacker: Node) -> void:
	var g := Game.inst
	var bp: Vector3 = (blades["r"]["tip"] as Node3D).global_position
	Audio.play("parry", 0.0)
	g.fx.sparks(bp, 34, Color(3.0, 2.4, 0.9), 11.0)
	g.slowmo(0.25, 0.45)
	g.cam.kick(7.0)
	g.cam.add_trauma(0.2)
	g.ui.popup("MÜKEMMEL SAVUŞTURMA", global_position + Vector3.UP * 2.4, Color(1.0, 0.85, 0.35))
	g.ui.flash_white(0.25)
	add_rage(12.0)
	invuln = 0.3
	if attacker != null and is_instance_valid(attacker) and attacker.has_method("on_parried"):
		attacker.on_parried(self)


# --- Hasar alma -----------------------------------------------------------------
## Dönüş: "parry", "block", "hit", "dodge" veya "none"
func take_damage(amount: float, from: Vector3, knock: float = 4.0, attacker: Node = null,
		unblockable: bool = false, parryable: bool = true) -> String:
	if state == S.DEAD or state == S.EXECUTE:
		return "none"
	if invuln > 0.0:
		return "dodge"
	var to := from - global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.01 else fwd()
	var front := fwd().dot(dir) > 0.15
	var g := Game.inst
	if state == S.BLOCK and front and not unblockable:
		var pw := PARRY_WINDOW_MS + (100 if weapon == "spear" else 0)
		if parryable and InputManager.ms_since_press("block") <= pw:
			_on_parry(attacker)
			return "parry"
		hp -= amount * (0.1 if weapon == "spear" else 0.2) / block_mult
		velocity -= dir * knock * 0.6
		Audio.play("clang", -2.0)
		g.fx.sparks(global_position + Vector3.UP * 1.3 + fwd() * 0.5, 12, Color(3.0, 1.8, 0.6))
		g.cam.add_trauma(0.15)
		add_rage(amount * 0.3)
		if hp <= 0.0:
			die()
		return "block"
	hp -= amount
	add_rage(amount * 0.45)
	Audio.play("hurt", -1.0)
	g.ui.flash_damage()
	g.cam.add_trauma(0.4)
	g.fx.sparks(global_position + Vector3.UP * 1.2, 12, Color(3.0, 0.4, 0.05))
	g.fx.ash(global_position + Vector3.UP * 1.2, 8)
	g.reset_combo()
	_set_chain("r", 0.0)
	_set_chain("l", 0.0)
	if hp <= 0.0:
		velocity = -dir * knock + Vector3.UP * 3.0
		die()
		return "hit"
	state = S.HURT
	hurt_t = 0.3 + minf(0.35, knock * 0.025)
	velocity = -dir * knock
	velocity.y = 3.0 if knock > 7.0 else maxf(velocity.y, 0.0)
	return "hit"


func _update_hurt(dt: float) -> void:
	hurt_t -= dt
	_decel(dt, 12.0)
	_gravity(dt)
	if hurt_t <= 0.0:
		state = S.MOVE if is_on_floor() else S.AIR


func die() -> void:
	if state == S.DEAD:
		return
	state = S.DEAD
	hp = 0.0
	dead_t = 0.0
	if rage_active:
		rage_active = false
		Game.inst.on_rage(false)
	Audio.play("death")
	died.emit()
	Game.inst.on_player_died()


func _update_dead(dt: float) -> void:
	dead_t += dt
	_decel(dt, 8.0)
	_gravity(dt)


func heal(v: float) -> void:
	hp = minf(max_hp, hp + v)


func get_damage_mult() -> float:
	return damage_mult * (2.0 if rage_active else 1.0)


# --- Öfke Modu ------------------------------------------------------------------
func add_rage(v: float) -> void:
	if rage_active:
		return
	rage = minf(max_rage, rage + v * rage_gain_mult)


func try_rage() -> void:
	if rage_active or rage < max_rage - 0.01:
		return
	rage_active = true
	rage_timer = rage_duration
	Audio.play("rage")
	Game.inst.fx.sparks(global_position + Vector3.UP, 40, Color(3.0, 0.3, 0.05), 12.0)
	Game.inst.fx.ring(global_position, 0.8, 40, Color(3.0, 0.3, 0.05), 8.0)
	Game.inst.cam.add_trauma(0.5)
	Game.inst.cam.kick(8.0)
	Game.inst.on_rage(true)


func _update_rage(dt: float) -> void:
	if not rage_active:
		return
	rage_timer -= dt
	rage = max_rage * maxf(0.0, rage_timer) / rage_duration
	if _rng.randf() < 0.5:
		Game.inst.fx.embers(global_position + Vector3.UP * _rng.randf_range(0.3, 1.8), 1, 0.4)
	if rage_timer <= 0.0:
		rage_active = false
		rage = 0.0
		Game.inst.on_rage(false)


# --- Etkileşim ve infaz -----------------------------------------------------------
func _scan_interact() -> void:
	var best: Node = null
	var bd := 99.0
	var text := ""
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.can_execute():
			continue
		var d: float = Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length() - float(e.radius)
		if d < 2.3 and d < bd:
			best = e
			bd = d
			text = "F - İnfaz"
	if best == null:
		for o in get_tree().get_nodes_in_group("interactable"):
			if not o.can_interact():
				continue
			var d2: float = o.global_position.distance_to(global_position)
			if d2 < 2.6 and d2 < bd:
				best = o
				bd = d2
				text = o.prompt()
	interact_target = best
	Game.inst.ui.set_prompt(text if (state == S.MOVE or state == S.BLOCK) else "")


func _try_interact() -> void:
	if interact_target == null or not is_instance_valid(interact_target):
		return
	if interact_target is Enemy:
		_start_execute(interact_target as Enemy)
	else:
		interact_target.interact(self)


func _start_execute(e: Enemy) -> void:
	exec_target = e
	exec_t = 0.0
	exec_hit_done = false
	state = S.EXECUTE
	exec_start = global_position
	exec_anchor = e.get_execute_anchor(self)
	collision_mask = 1
	var to := e.global_position - global_position
	facing = atan2(-to.x, -to.z)
	e.begin_execution(self)
	Game.inst.on_execution_start(e)
	Game.inst.ui.set_prompt("")
	Audio.play("whoosh_big", -2.0)


func _update_execute(dt: float) -> void:
	exec_t += dt
	velocity = Vector3.ZERO
	var valid := exec_target != null and is_instance_valid(exec_target)
	var T := exec_target.execution_time() if valid else 1.0
	var k := exec_t / T
	var big := valid and exec_target.is_boss
	if k < 0.4:
		var u := k / 0.4
		var p := exec_start.lerp(exec_anchor, u)
		p.y += sin(u * PI) * (2.0 if big else 1.0)
		global_position = p
	elif k < 0.7:
		global_position = exec_anchor
		if not exec_hit_done and k > 0.52:
			exec_hit_done = true
			if valid:
				exec_target.execution_hit(self)
	elif big:
		var u2 := clampf((k - 0.7) / 0.3, 0.0, 1.0)
		var p2 := exec_anchor.lerp(exec_start, u2)
		p2.y += sin(u2 * PI) * 1.2
		global_position = p2
	if valid:
		var head: Vector3 = exec_target.global_position
		var to := head - global_position
		to.y = 0.0
		if to.length() > 0.1:
			facing = atan2(-to.x, -to.z)
	if k >= 1.0:
		state = S.MOVE
		collision_mask = 1 | 4
		invuln = 0.4
		exec_target = null
		Game.inst.on_execution_end()


# --- Hareket sonrası kontroller -----------------------------------------------------
func _post_move(dt: float, pre_vy: float) -> void:
	var on_floor := is_on_floor()
	if on_floor:
		coyote = COYOTE
		if not was_on_floor:
			land_t = 0.0
			jumps_left = 2
			air_attacks = 0
			if pre_vy < -7.0 and state != S.SLAM:
				Audio.play("land", -4.0)
				Game.inst.fx.dust(global_position, 8, 0.5, Color(0.35, 0.3, 0.27), 2.5)
			if state == S.AIR:
				state = S.MOVE
	else:
		coyote = maxf(0.0, coyote - dt)
		if state == S.MOVE:
			state = S.AIR
	was_on_floor = on_floor


# ======================================================================
#  ANİMASYON
# ======================================================================
func _animate(dt: float) -> void:
	model.rotation.y = facing
	# Dönen saldırılar (4. kombo, Alev Girdabı): model kendi etrafında döner
	if state == S.ATTACK and attack.has("spin"):
		var a0: float = attack["active"][0]
		var a1: float = attack["active"][1]
		var u := clampf((attack_t - a0) / (a1 - a0), 0.0, 1.0)
		model.rotation.y = facing - TAU * float(attack["spin"]) * u
	var target: Dictionary
	var follow := 14.0
	var body_y := 0.98
	var body_rx := 0.0
	var hv := Vector2(velocity.x, velocity.z).length()
	match state:
		S.MOVE:
			if hv > 0.4:
				target = _locomotion_pose(hv, dt)
				body_y += (absf(cos(anim_phase)) - 0.5) * 0.06 * clampf(hv / 4.0, 0.0, 1.0)
			else:
				target = _idle_pose()
			if land_t < 0.22:
				var c := 1.0 - land_t / 0.22
				body_y -= c * 0.2
				target = _merge(target, {"ll_l": Vector3(-0.8 * c, 0, 0), "ll_r": Vector3(-0.8 * c, 0, 0),
					"ul_l": Vector3(0.5 * c, 0, 0), "ul_r": Vector3(0.5 * c, 0, 0)})
		S.AIR:
			target = _air_pose()
		S.BLOCK:
			target = poses["block"]
			follow = 22.0
		S.ATTACK:
			target = _attack_pose()
			follow = 28.0
		S.ROLL:
			target = poses["tuck"]
			follow = 25.0
			var k := clampf(roll_t / ROLL_TIME, 0.0, 1.0)
			body_rx = -TAU * k
			body_y = 0.98 - sin(k * PI) * 0.45
		S.HURT:
			target = poses["hurt"]
			follow = 20.0
		S.SLAM:
			target = poses["overhead"]["windup"] if not slam_landed else poses["overhead"]["strike"]
			follow = 25.0
			if slam_landed:
				body_y = 0.75
		S.EXECUTE:
			var T := exec_target.execution_time() if (exec_target != null and is_instance_valid(exec_target)) else 1.0
			target = poses["overhead"]["windup"] if exec_t / T < 0.5 else poses["overhead"]["strike"]
			follow = 22.0
		S.DEAD:
			target = poses["dead"]
			follow = 6.0
			body_rx = minf(1.45, dead_t * 2.5)
			body_y = lerpf(0.98, 0.28, minf(1.0, dead_t * 1.6))
		_:
			target = _idle_pose()
	if flip_t < 1.0 and state == S.AIR:
		body_rx = -TAU * (1.0 - pow(1.0 - flip_t, 2.0))
		target = poses["tuck"]
		follow = 22.0

	# Mızrak elindeyken sol kol kalkanı tutar
	if weapon == "spear" and (state == S.MOVE or state == S.AIR or state == S.HURT):
		target = _merge(target, {"ua_l": Vector3(0.9, 0, 0.25), "la_l": Vector3(1.1, 0, 0)})
	var k2 := 1.0 - exp(-follow * dt)
	for key in joints:
		var n: Node3D = joints[key]
		var tv: Vector3 = target.get(key, Vector3.ZERO)
		n.rotation = n.rotation.lerp(tv, k2)
	body.position.y = lerpf(body.position.y, body_y, 1.0 - exp(-18.0 * dt))
	if state == S.ROLL or (flip_t < 1.0 and state == S.AIR):
		body.rotation.x = body_rx
	else:
		body.rotation.x = lerp_angle(body.rotation.x, body_rx, 1.0 - exp(-10.0 * dt))


func _idle_pose() -> Dictionary:
	var p := _rest()
	var br := sin(time * 2.2)
	p["torso"] = Vector3(-0.04 + br * 0.025, 0, 0)
	p["head"] = Vector3(-br * 0.02, 0, 0)
	p["ua_l"] = Vector3(0.12 + br * 0.03, 0, -0.18 - br * 0.02)
	p["ua_r"] = Vector3(0.12 + br * 0.03, 0, 0.18 + br * 0.02)
	return p


func _locomotion_pose(hv: float, dt: float) -> Dictionary:
	var run_k := clampf((hv - WALK_SPEED * 0.7) / (RUN_SPEED - WALK_SPEED * 0.7), 0.0, 1.0)
	anim_phase += dt * (hv * 1.5 + 1.0)
	var s := sin(anim_phase)
	var c := cos(anim_phase)
	var amp := lerpf(0.55, 0.95, run_k) * clampf(hv / 3.0, 0.3, 1.0)
	var p := _rest()
	p["ul_l"] = Vector3(s * amp, 0, -0.03)
	p["ul_r"] = Vector3(-s * amp, 0, 0.03)
	p["ll_l"] = Vector3(-(0.15 + maxf(0.0, c) * 1.3 * amp), 0, 0)
	p["ll_r"] = Vector3(-(0.15 + maxf(0.0, -c) * 1.3 * amp), 0, 0)
	p["ua_l"] = Vector3(-s * amp * 0.7 + 0.1, 0, -0.2)
	p["ua_r"] = Vector3(s * amp * 0.7 + 0.1, 0, 0.2)
	p["la_l"] = Vector3(0.5 + run_k * 0.8, 0, 0)
	p["la_r"] = Vector3(0.5 + run_k * 0.8, 0, 0)
	p["torso"] = Vector3(-0.06 - run_k * 0.24, s * 0.12, 0)
	return p


func _air_pose() -> Dictionary:
	if velocity.y > 0.0:
		return _P({"torso": Vector3(-0.15, 0, 0), "ua_l": Vector3(0.6, 0, -0.7), "ua_r": Vector3(0.6, 0, 0.7),
			"la_l": Vector3(0.8, 0, 0), "la_r": Vector3(0.8, 0, 0), "ul_l": Vector3(0.9, 0, 0),
			"ll_l": Vector3(-1.3, 0, 0), "ul_r": Vector3(0.3, 0, 0), "ll_r": Vector3(-0.6, 0, 0)})
	return _P({"torso": Vector3(0.05, 0, 0), "ua_l": Vector3(0.3, 0, -1.0), "ua_r": Vector3(0.3, 0, 1.0),
		"la_l": Vector3(0.4, 0, 0), "la_r": Vector3(0.4, 0, 0), "ul_l": Vector3(0.4, 0, -0.05),
		"ll_l": Vector3(-0.4, 0, 0), "ul_r": Vector3(-0.1, 0, 0.05), "ll_r": Vector3(-0.3, 0, 0)})


func _lerp_pose(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var r := {}
	for k in a:
		var va: Vector3 = a[k]
		var vb: Vector3 = b.get(k, va)
		r[k] = va.lerp(vb, w)
	return r


func _attack_pose() -> Dictionary:
	var ps: Dictionary = poses[attack["pose"]]
	var a0: float = attack["active"][0]
	var a1: float = attack["active"][1]
	var dur: float = attack["dur"]
	var rest := _rest()
	var wind: Dictionary = ps["windup"]
	var strike: Dictionary = ps["strike"]
	if attack_t < a0:
		var w := attack_t / a0
		return _lerp_pose(rest, wind, 1.0 - pow(1.0 - w, 2.0))
	elif attack_t < a1:
		var w2 := (attack_t - a0) / (a1 - a0)
		return _lerp_pose(wind, strike, 1.0 - pow(1.0 - w2, 3.0))
	var w3 := clampf((attack_t - a1) / maxf(0.01, dur - a1), 0.0, 1.0)
	return _lerp_pose(strike, rest, w3 * w3)


# --- Pelerin fiziği (yay + sönüm) ----------------------------------------------------
func _update_cape(dt: float) -> void:
	var local_v := model.global_transform.basis.inverse() * velocity
	var fwd_speed := maxf(0.0, -local_v.z)
	for i in cape.size():
		var tgt := 0.08 + fwd_speed * 0.07 + clampf(velocity.y * 0.035, -0.25, 0.5) + sin(time * 3.0 + i * 0.8) * 0.04 * (1.0 + fwd_speed * 0.2)
		if state == S.ROLL:
			tgt = 0.2
		if i > 0:
			tgt *= 0.35
		var a := (tgt - cape_ang[i]) * 70.0 - cape_vel[i] * 9.0
		cape_vel[i] += a * dt
		cape_ang[i] = clampf(cape_ang[i] + cape_vel[i] * dt, -0.2, 1.4)
		cape[i].rotation.x = -cape_ang[i]


# --- Kılıç alevleri ve ışıkları ------------------------------------------------------
func _update_blades(_dt: float) -> void:
	var rage_k := 1.0 + (0.8 if rage_active else 0.0)
	for side in blades:
		var b: Dictionary = blades[side]
		var fl: Node3D = b["flame"]
		var f := rage_k * (1.0 + sin(time * 23.0 + (0.0 if side == "l" else 1.7)) * 0.08)
		fl.scale = Vector3(0.14 * f, 0.11 * f, 0.85 * (0.9 + 0.1 * f))
		var li: OmniLight3D = b["light"]
		li.light_energy = (0.75 + _rng.randf() * 0.25) * (1.7 if rage_active else 1.0)
		li.light_color = Color(1.0, 0.25, 0.1) if rage_active else flame_color.lerp(Color(1, 1, 1), 0.2)


func _update_trails() -> void:
	var act_r := false
	var act_l := false
	if state == S.ATTACK:
		var a0: float = attack["active"][0]
		var a1: float = attack["active"][1]
		if attack_t >= a0 - 0.06 and attack_t <= a1 + 0.05:
			var h: String = attack["hand"]
			act_r = h == "r" or h == "b"
			act_l = h == "l" or h == "b"
	elif state == S.SLAM and not slam_landed and slam_t > 0.1:
		act_r = true
		act_l = true
	elif state == S.EXECUTE and exec_t > 0.3:
		act_r = true
		act_l = true
	for side in ["r", "l"]:
		var on := act_r if side == "r" else act_l
		if not on:
			continue
		if weapon == "spear":
			if side == "r" and spear_node.visible:
				(trails["r"] as SwordTrail).add_point(spear_base.global_position, spear_tip.global_position)
			continue
		var b: Dictionary = blades[side]
		(trails[side] as SwordTrail).add_point((b["base"] as Node3D).global_position, (b["tip"] as Node3D).global_position)


## Fırlatılan mızrak geri döner; öfke modunda mızrak ucu daha parlak
func _update_spear(dt: float) -> void:
	if spear_thrown:
		spear_return_t -= dt
		if spear_return_t <= 0.0:
			spear_thrown = false
			spear_node.visible = weapon == "spear"
			if weapon == "spear":
				Game.inst.fx.sparks(spear_tip.global_position, 10, Color(3.0, 1.8, 0.5), 3.0)
				Audio.play("clang", -10.0, 1.6)
	spear_mat.emission_energy_multiplier = (4.0 if rage_active else 1.2) + sin(time * 8.0) * 0.3
