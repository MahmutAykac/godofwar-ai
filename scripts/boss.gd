class_name Boss
extends Enemy
## Boss: iki aşamalı boss temel sınıfı.
## - Ekranın üstünde büyük can barı ve adı (UIManager okur)
## - Can %50'nin altına inince kısa ara sahne (SPECIAL durumu) ve 2. aşama
## - Süper zırh: normal vuruşlarla sendelemez; sersemletme barı dolunca F ile infaz
## - Giriş sahnesi (kükreme) ve ölüm sahnesi

var phase := 1
var subtitle := ""
var special := ""
var transitioning := false


func _init() -> void:
	is_boss = true
	super_armor = true
	active = false
	alert_sound = "roar"
	death_sound = "roar_pain"


## Giriş ara sahnesi başlarken çağrılır.
func play_intro() -> void:
	special = "intro"
	set_state(ES.SPECIAL)


## Ara sahne bitince savaşı başlat.
func activate() -> void:
	active = true
	special = ""
	set_state(ES.CHASE)


func take_hit(info: Dictionary) -> String:
	if transitioning or not active:
		return "immune"
	var r := super.take_hit(info)
	if not dead and phase == 1 and hp <= max_hp * 0.5:
		start_phase_two()
	return r


func start_phase_two() -> void:
	phase = 2
	transitioning = true
	special = "phase2"
	f_icon.visible = false
	stun = 0.0
	set_state(ES.SPECIAL)
	Game.inst.combat.release_token(self)
	Game.inst.boss_phase_cutscene(self)


func finish_transition() -> void:
	transitioning = false
	special = ""
	set_state(ES.CHASE)


func die(info: Dictionary = {}) -> void:
	if dead:
		return
	dead = true
	hp = 0.0
	set_state(ES.DEAD)
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	f_icon.visible = false
	Game.inst.combat.release_token(self)
	knock_vel = Vector3.ZERO
	Game.inst.spawn_orbs(global_position + Vector3.UP * 2.0, soul_value, 4, 4)
	Audio.play(death_sound, 2.0, 0.8)
	died.emit(self)
	_on_death()
	Game.inst.on_boss_defeated(self)
