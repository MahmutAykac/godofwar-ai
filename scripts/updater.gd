class_name Updater
extends Node
## Updater: otomatik güncelleme.
## Kurulu (dışa aktarılmış) oyunda açılışta GitHub Releases'taki son sürüm kontrol edilir.
## Daha yeni bir sürüm varsa kurulum dosyası (…Setup.exe) arka planda indirilir;
## oyun ana menüdeyken sessizce kurulur ve oyun yeniden açılır. Oyun sırasında indirme
## biterse kurulum, oyuncu ana menüye döndüğünde yapılır (ilerleme kaybolmaz).

const VERSION := "1.1.0"
const REPO := "MahmutAykac/godofwar-ai"
const API_URL := "https://api.github.com/repos/" + REPO + "/releases/latest"

var latest := ""
var ready_to_install := false
var _installer_path := ""
var _check: HTTPRequest
var _dl: HTTPRequest
var _busy := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_installer_path = OS.get_user_data_dir().path_join("update/Kulden-Dogan-Setup.exe")


## Yalnızca dışa aktarılmış Windows sürümünde çalışır (düzenleyicide / testlerde kapalı)
func enabled() -> bool:
	if not OS.has_feature("template") or OS.get_name() != "Windows":
		return false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--smoke") or a == "--no-update":
			return false
	return true


func check() -> void:
	if not enabled() or _busy or ready_to_install:
		return
	_busy = true
	_check = HTTPRequest.new()
	_check.timeout = 15.0
	add_child(_check)
	_check.request_completed.connect(_on_checked)
	var err := _check.request(API_URL, ["User-Agent: KuldenDogan-Updater", "Accept: application/vnd.github+json"])
	if err != OK:
		_busy = false


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_check.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_busy = false
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (data is Dictionary):
		_busy = false
		return
	latest = str(data.get("tag_name", "")).trim_prefix("v")
	var current := VERSION
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fake-version="):
			current = a.trim_prefix("--fake-version=")
	if "--update-dry-run" in OS.get_cmdline_user_args():
		print("UPDATER: son sürüm v%s, kurulu v%s" % [latest, current])
	if not is_newer(latest, current):
		_busy = false
		return
	var url := ""
	for a in data.get("assets", []):
		if str(a.get("name", "")).ends_with("Setup.exe"):
			url = str(a.get("browser_download_url", ""))
	if url == "":
		_busy = false
		return
	Game.inst.ui.toast("Yeni sürüm v%s bulundu — arka planda indiriliyor..." % latest, 4.0)
	DirAccess.make_dir_recursive_absolute(_installer_path.get_base_dir())
	_dl = HTTPRequest.new()
	_dl.download_file = _installer_path
	_dl.timeout = 600.0
	add_child(_dl)
	_dl.request_completed.connect(_on_downloaded)
	if _dl.request(url, ["User-Agent: KuldenDogan-Updater"]) != OK:
		_busy = false


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_dl.queue_free()
	_busy = false
	var f := FileAccess.open(_installer_path, FileAccess.READ)
	var size := f.get_length() if f != null else 0
	if f != null:
		f.close()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or size < 1000000:
		Game.inst.ui.toast("Güncelleme indirilemedi, sonra tekrar denenecek.", 3.0)
		return
	ready_to_install = true
	if "--update-dry-run" in OS.get_cmdline_user_args():
		print("UPDATER: indirildi v%s, %d bayt -> %s" % [latest, size, _installer_path])
		get_tree().quit()
		return
	try_install()


## Ana menüdeyse hemen kurar; oyundaysa ana menüye dönüşte kurulur.
func try_install() -> void:
	if not ready_to_install:
		return
	if Game.inst.state != Game.GS.MENU:
		Game.inst.ui.toast("Güncelleme hazır: ana menüye dönünce kurulacak.", 3.0)
		return
	Game.inst.ui.toast("v%s kuruluyor — oyun birazdan yeniden açılacak..." % latest, 5.0)
	await get_tree().create_timer(1.5, true, false, true).timeout
	var pid := OS.create_process(_installer_path, ["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/CLOSEAPPLICATIONS"])
	if pid > 0:
		get_tree().quit()
	else:
		ready_to_install = false
		Game.inst.ui.toast("Güncelleme başlatılamadı.", 3.0)


## "1.10.0" > "1.9.2" gibi sürüm karşılaştırması
static func is_newer(a: String, b: String) -> bool:
	if a == "":
		return false
	var pa := a.split(".")
	var pb := b.split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false
