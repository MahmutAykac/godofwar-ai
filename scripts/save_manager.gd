extends Node
## SaveManager: ilerlemeyi user:// klasörüne JSON olarak kaydeder
## (tarayıcıdaki localStorage'ın karşılığı): bölüm, kayıt noktası, ruh küreleri,
## açılan sandıklar, temizlenen arenalar ve kalıcı yükseltmeler.

## Testler (--smoke*) gerçek kaydı bozmasın diye ayrı dosya kullanır
var PATH := "user://kulden_dogan_save.json"

var data: Dictionary = {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--smoke"):
			PATH = "user://test_save.json"
			SETTINGS_PATH = "user://test_settings.json"
	load_game()
	load_settings()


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
		"skills": {"sword": 0, "chain": 0, "body": 0, "rage": 0},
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


func skill(key: String) -> int:
	var s: Variant = data.get("skills", {})
	if s is Dictionary:
		return int((s as Dictionary).get(key, 0))
	return 0


func set_skill(key: String, lvl: int) -> void:
	if not (data.get("skills") is Dictionary):
		data["skills"] = {}
	data["skills"][key] = lvl


# --- Ayarlar (kayıttan bağımsız, ayrı dosya) ----------------------------------------
var SETTINGS_PATH := "user://kulden_dogan_settings.json"
var settings: Dictionary = {}


func default_settings() -> Dictionary:
	return {"master": 0.8, "music": 0.7, "sens": 1.0, "invert": false, "quality": 2}


func load_settings() -> void:
	settings = default_settings()
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		settings.merge(parsed, true)


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings, "\t"))


func new_game(difficulty: int) -> void:
	data = default_data()
	data["difficulty"] = difficulty
	save_game()
