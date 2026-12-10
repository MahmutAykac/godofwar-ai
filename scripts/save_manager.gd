extends Node
## SaveManager: ilerlemeyi user:// klasörüne JSON olarak kaydeder
## (tarayıcıdaki localStorage'ın karşılığı): bölüm, kayıt noktası, ruh küreleri,
## açılan sandıklar, temizlenen arenalar ve kalıcı yükseltmeler.

const PATH := "user://kulden_dogan_save.json"

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func default_data() -> Dictionary:
	return {
		"level": "1",
		"checkpoint": 0,
		"souls": 0,
		"chests": [],
		"cleared": [],
		"completed": [],
		"max_hp": 100.0,
		"max_rage": 100.0,
		"gorgon": 0,
		"feather": 0,
		"difficulty": 1,
	}


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func load_game() -> void:
	data = default_data()
	if not has_save():
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		data.merge(parsed, true)


func save_game() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Kayıt dosyası yazılamadı")
		return
	f.store_string(JSON.stringify(data, "\t"))


func new_game(difficulty: int) -> void:
	data = default_data()
	data["difficulty"] = difficulty
	save_game()
