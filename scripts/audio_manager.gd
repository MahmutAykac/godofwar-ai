extends Node
## AudioManager: tüm ses efektleri ve müzik kodla sentezlenir (dışarıdan ses dosyası yok).
## Ses örnekleri açılışta PackedFloat32Array olarak üretilip AudioStreamWAV'a çevrilir.
## Müzik: bölüme göre değişen davul ritmi + dron; döngüsel WAV olarak ilk kullanımda üretilir.
## Öfke Modu'nda müzik veri yolunda bas EQ açılır ve ses yükselir.

const SR := 22050

var master_volume := 0.8
var music_volume_db := -6.0

var _sfx: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _ambient: AudioStreamPlayer
var _music_cache: Dictionary = {}
var _ambient_cache: Dictionary = {}
var _current_music := ""
var _current_ambient := ""
var _rng := RandomNumberGenerator.new()
var _rage := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 1337
	_setup_buses()
	for i in 24:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = music_volume_db
	add_child(_music)
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = "Music"
	_ambient.volume_db = -10.0
	add_child(_ambient)
	_generate_sfx()
	set_master_volume(master_volume)


func _setup_buses() -> void:
	for n in ["Music", "SFX"]:
		if AudioServer.get_bus_index(n) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, n)
			AudioServer.set_bus_send(idx, "Master")
	var mi := AudioServer.get_bus_index("Music")
	var eq := AudioEffectEQ6.new()
	eq.set_band_gain_db(0, 14.0)
	eq.set_band_gain_db(1, 9.0)
	eq.set_band_gain_db(2, 2.0)
	AudioServer.add_bus_effect(mi, eq)
	AudioServer.set_bus_effect_enabled(mi, 0, false)
	var si := AudioServer.get_bus_index("SFX")
	var rev := AudioEffectReverb.new()
	rev.wet = 0.12
	rev.room_size = 0.6
	AudioServer.add_bus_effect(si, rev)


# --- Genel API -----------------------------------------------------------------
func play(sname: String, vol_db: float = 0.0, pitch: float = 1.0, rand: float = 0.07) -> void:
	if not _sfx.has(sname):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _sfx[sname]
	p.volume_db = vol_db
	p.pitch_scale = maxf(0.05, pitch * (1.0 + _rng.randf_range(-rand, rand)))
	p.play()


func play_music(mname: String) -> void:
	if mname == _current_music:
		return
	_current_music = mname
	if mname == "":
		_music.stop()
		return
	if not _music_cache.has(mname):
		_music_cache[mname] = _make_music(mname)
	_music.stream = _music_cache[mname]
	_music.play()


func stop_music() -> void:
	_current_music = ""
	_music.stop()


func play_ambient(aname: String) -> void:
	if aname == _current_ambient:
		return
	_current_ambient = aname
	if aname == "":
		_ambient.stop()
		return
	if not _ambient_cache.has(aname):
		_ambient_cache[aname] = _make_ambient(aname)
	_ambient.stream = _ambient_cache[aname]
	_ambient.play()


func set_rage(on: bool) -> void:
	_rage = on
	var mi := AudioServer.get_bus_index("Music")
	AudioServer.set_bus_effect_enabled(mi, 0, on)
	_music.volume_db = music_volume_db + (5.0 if on else 0.0)


func set_music_volume(v: float) -> void:
	music_volume_db = linear_to_db(maxf(v, 0.0001)) - 3.0
	_music.volume_db = music_volume_db + (5.0 if _rage else 0.0)
	_ambient.volume_db = music_volume_db - 4.0


func set_master_volume(v: float) -> void:
	master_volume = clampf(v, 0.0, 1.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.0001)))


# --- Sentez yardımcıları --------------------------------------------------------
func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * SR))
	return b


func _rnd() -> float:
	return _rng.randf_range(-1.0, 1.0)


## Filtrelenmiş beyaz gürültü süpürmesi (kılıç savurma, rüzgâr).
func _noise_sweep(sec: float, c0: float, c1: float, amp: float, attack: float = 0.15) -> PackedFloat32Array:
	var b := _buf(sec)
	var n := b.size()
	var l1 := 0.0
	var l2 := 0.0
	for i in n:
		var t := float(i) / n
		var env := minf(1.0, t / attack) * pow(1.0 - t, 2.0)
		var c := lerpf(c0, c1, sin(t * PI))
		l1 += (_rnd() - l1) * c
		l2 += (l1 - l2) * c * 0.5
		b[i] = (l1 - l2) * env * amp * 3.0
	return b


## Frekans süpürmeli ton. wave: 0 sinüs, 1 testere, 2 kare, 3 üçgen
func _tone(sec: float, f0: float, f1: float, amp: float, decay: float, wave: int = 0,
		noise: float = 0.0, noise_decay: float = 30.0) -> PackedFloat32Array:
	var b := _buf(sec)
	var n := b.size()
	var ph := 0.0
	for i in n:
		var t := float(i) / SR
		var k := float(i) / n
		var f := f0 * pow(f1 / f0, k)
		ph += f / SR
		var s := 0.0
		var fr := fmod(ph, 1.0)
		match wave:
			0:
				s = sin(ph * TAU)
			1:
				s = fr * 2.0 - 1.0
			2:
				s = 1.0 if fr < 0.5 else -1.0
			_:
				s = absf(fr * 4.0 - 2.0) - 1.0
		var e := exp(-t * decay) * minf(1.0, t * 500.0)
		b[i] = s * e * amp + _rnd() * noise * exp(-t * noise_decay)
	return b


## Metalik çınlama (inharmonik kısmi sinüsler).
func _metal(sec: float, f: float, amp: float, decay: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var ratios := [1.0, 1.47, 2.09, 2.76, 3.41]
	for i in b.size():
		var t := float(i) / SR
		var s := 0.0
		for r in ratios.size():
			s += sin(TAU * f * float(ratios[r]) * t) * exp(-t * decay * (1.0 + r * 0.5)) / (1.0 + r * 0.6)
		b[i] = s * amp * minf(1.0, t * 800.0) + _rnd() * 0.3 * exp(-t * 80.0)
	return b


func _lowpass(b: PackedFloat32Array, c: float) -> PackedFloat32Array:
	var l := 0.0
	for i in b.size():
		l += (b[i] - l) * c
		b[i] = l
	return b


func _mix(a: PackedFloat32Array, b: PackedFloat32Array, offset: int = 0, gain: float = 1.0) -> PackedFloat32Array:
	if a.size() < offset + b.size():
		a.resize(offset + b.size())
	for i in b.size():
		a[offset + i] += b[i] * gain
	return a


func _make_ticks(sec: float, count: int, freq: float, amp: float) -> PackedFloat32Array:
	var b := _buf(sec)
	for c in count:
		var start := int(_rng.randf_range(0.0, sec * 0.85) * SR)
		var f := freq * _rng.randf_range(0.8, 1.3)
		for i in int(0.03 * SR):
			if start + i >= b.size():
				break
			var t := float(i) / SR
			b[start + i] += sin(TAU * f * t) * exp(-t * 160.0) * amp
	return b


func _make_roar(sec: float, base: float = 70.0) -> PackedFloat32Array:
	var b := _buf(sec)
	var n := b.size()
	var ph := 0.0
	var ph2 := 0.0
	var lp := 0.0
	var lpn := 0.0
	for i in n:
		var t := float(i) / SR
		var k := float(i) / n
		var f := base + base * 0.35 * sin(k * PI) + sin(t * 38.0) * 6.0
		ph += f / SR
		ph2 += f * 1.51 / SR
		var s := (fmod(ph, 1.0) * 2.0 - 1.0) + 0.5 * (fmod(ph2, 1.0) * 2.0 - 1.0)
		lpn += (_rnd() - lpn) * 0.2
		var raw := s * 0.6 + lpn * 1.2
		lp += (raw - lp) * 0.12
		var env := minf(1.0, k * 6.0) * minf(1.0, (1.0 - k) * 3.0) * (0.75 + 0.25 * sin(t * 23.0))
		b[i] = lp * env * 1.6
	return b


func _make_boom(sec: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var n := b.size()
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / SR
		var k := float(i) / n
		lp += (_rnd() - lp) * 0.035
		ph += lerpf(75.0, 28.0, k) / SR
		b[i] = (lp * 3.0 + sin(ph * TAU) * 0.9) * exp(-t * 4.5 / sec) * minf(1.0, t * 300.0)
	return b


func _to_wav(b: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = b.size()
	return w


# --- Ses efektleri -----------------------------------------------------------------
func _generate_sfx() -> void:
	_sfx["swing"] = _to_wav(_noise_sweep(0.24, 0.08, 0.55, 0.9))
	var heavy := _noise_sweep(0.45, 0.03, 0.35, 1.0)
	_sfx["swing_heavy"] = _to_wav(heavy)
	_sfx["swing_enemy"] = _to_wav(_noise_sweep(0.3, 0.05, 0.3, 0.7))
	_sfx["chain"] = _to_wav(_make_ticks(0.45, 14, 2600.0, 0.35))
	_sfx["hit"] = _to_wav(_tone(0.25, 170.0, 45.0, 0.9, 14.0, 0, 0.6, 45.0))
	var hh := _tone(0.5, 130.0, 30.0, 1.0, 7.0, 0, 0.9, 16.0)
	_sfx["hit_heavy"] = _to_wav(_mix(hh, _metal(0.3, 400.0, 0.25, 12.0)))
	_sfx["clang"] = _to_wav(_metal(0.55, 820.0, 0.45, 7.0))
	_sfx["parry"] = _to_wav(_mix(_metal(1.0, 1250.0, 0.5, 3.5), _metal(1.0, 1870.0, 0.3, 4.5)))
	_sfx["shield_break"] = _to_wav(_mix(_metal(0.7, 520.0, 0.5, 6.0), _tone(0.4, 200.0, 50.0, 0.5, 8.0, 0, 1.0, 10.0)))
	_sfx["jump"] = _to_wav(_noise_sweep(0.2, 0.05, 0.25, 0.5, 0.3))
	_sfx["land"] = _to_wav(_tone(0.2, 90.0, 40.0, 0.7, 18.0, 0, 0.4, 35.0))
	_sfx["roll"] = _to_wav(_noise_sweep(0.38, 0.02, 0.12, 0.9, 0.3))
	var grunt := _lowpass(_tone(0.32, 150.0, 95.0, 0.6, 7.0, 1), 0.15)
	_sfx["hurt"] = _to_wav(_mix(grunt, _tone(0.2, 120.0, 40.0, 0.6, 15.0, 0, 0.5, 40.0)))
	_sfx["death"] = _to_wav(_lowpass(_tone(1.4, 140.0, 45.0, 0.8, 2.2, 1), 0.1))
	var rattle := _make_ticks(0.5, 22, 1400.0, 0.4)
	_sfx["rattle"] = _to_wav(_mix(rattle, _lowpass(_tone(0.45, 700.0, 300.0, 0.25, 5.0, 1), 0.3)))
	_sfx["enemy_death"] = _to_wav(_mix(_lowpass(_tone(0.7, 520.0, 110.0, 0.35, 4.0, 1), 0.25), _make_ticks(0.7, 30, 1100.0, 0.35)))
	_sfx["roar"] = _to_wav(_make_roar(2.0))
	_sfx["roar_pain"] = _to_wav(_make_roar(1.2, 95.0))
	_sfx["boom"] = _to_wav(_make_boom(1.5))
	_sfx["boom_small"] = _to_wav(_make_boom(0.6))
	_sfx["step_big"] = _to_wav(_tone(0.35, 60.0, 28.0, 0.9, 9.0, 0, 0.4, 25.0))
	_sfx["whoosh_big"] = _to_wav(_noise_sweep(0.7, 0.02, 0.22, 1.2, 0.2))
	var pick := _tone(0.3, 1320.0, 1320.0, 0.25, 12.0)
	_sfx["pickup"] = _to_wav(_mix(pick, _tone(0.3, 1980.0, 1980.0, 0.15, 16.0), int(0.04 * SR)))
	var chest := _buf(0.9)
	var notes := [523.0, 659.0, 784.0, 1046.0]
	for i in notes.size():
		_mix(chest, _tone(0.5, notes[i], notes[i], 0.25, 6.0, 3), int(i * 0.1 * SR))
	_sfx["chest"] = _to_wav(chest)
	var altar := _buf(1.6)
	for f in [392.0, 494.0, 587.0, 784.0]:
		_mix(altar, _tone(1.5, f, f * 1.01, 0.14, 2.0, 0))
	_sfx["altar"] = _to_wav(altar)
	_sfx["rage"] = _to_wav(_mix(_make_boom(1.2), _lowpass(_tone(1.0, 60.0, 240.0, 0.5, 2.0, 1), 0.2)))
	_sfx["ui"] = _to_wav(_tone(0.07, 900.0, 900.0, 0.25, 50.0))
	_sfx["tick"] = _to_wav(_tone(0.03, 1800.0, 1600.0, 0.08, 120.0))
	var gate := _buf(1.2)
	var gl := 0.0
	for i in gate.size():
		var t := float(i) / SR
		gl += (_rnd() - gl) * 0.02
		gate[i] = gl * 3.0 * minf(1.0, t * 5.0) * minf(1.0, (1.2 - t) * 4.0) + sin(TAU * 45.0 * t) * 0.2
	_sfx["gate"] = _to_wav(gate)
	_sfx["stun"] = _to_wav(_mix(_tone(0.5, 1500.0, 900.0, 0.2, 5.0, 3), _tone(0.5, 1200.0, 700.0, 0.15, 5.0, 3), int(0.12 * SR)))
	_sfx["execute"] = _to_wav(_mix(_make_boom(1.0), _metal(0.6, 300.0, 0.4, 6.0)))
	# --- 3. Aşama sesleri ---
	var thunder := _make_boom(2.2)
	for i in int(0.15 * SR):
		thunder[i] += _rnd() * 0.9 * exp(-float(i) / SR * 18.0)
	_sfx["thunder"] = _to_wav(thunder)
	_sfx["screech"] = _to_wav(_mix(_lowpass(_tone(0.6, 1900.0, 900.0, 0.35, 4.0, 1), 0.35), _noise_sweep(0.5, 0.2, 0.6, 0.4)))
	_sfx["wail"] = _to_wav(_make_wail(2.2))
	_sfx["teleport"] = _to_wav(_mix(_noise_sweep(0.5, 0.3, 0.05, 0.7, 0.05), _tone(0.5, 300.0, 1400.0, 0.2, 4.0, 3)))
	_sfx["bull_roar"] = _to_wav(_make_roar(1.3, 110.0))
	_sfx["lever"] = _to_wav(_mix(_metal(0.4, 260.0, 0.4, 8.0), _make_ticks(0.5, 10, 900.0, 0.3)))
	_sfx["splash"] = _to_wav(_noise_sweep(0.6, 0.15, 0.04, 1.0, 0.05))
	_sfx["crumble"] = _to_wav(_mix(_make_boom(0.9), _make_ticks(0.9, 30, 500.0, 0.4)))
	_sfx["god_laugh"] = _to_wav(_lowpass(_tone(1.4, 120.0, 90.0, 0.6, 1.5, 1), 0.12))


## Ruh çığlığı: vibratolu, kayan sinüs + fısıltı gürültüsü
func _make_wail(sec: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var n := b.size()
	var ph := 0.0
	var lp := 0.0
	var f0 := _rng.randf_range(400.0, 650.0)
	for i in n:
		var t := float(i) / SR
		var k := float(i) / n
		var f := f0 * (1.0 + 0.35 * sin(k * PI)) + sin(t * 30.0) * 18.0
		ph += f / SR
		lp += (_rnd() - lp) * 0.08
		var env := sin(k * PI)
		b[i] = (sin(ph * TAU) * 0.25 + lp * 0.5) * env * 0.6
	return b


# --- Müzik ---------------------------------------------------------------------
func _drum(b: PackedFloat32Array, start: int, kind: int, gain: float) -> void:
	var len := int((0.4 if kind == 0 else 0.25) * SR)
	if kind == 2:
		len = int(0.06 * SR)
	var ph := 0.0
	var lp := 0.0
	for i in len:
		var idx := start + i
		if idx >= b.size():
			break
		var t := float(i) / SR
		var s := 0.0
		match kind:
			0: # bas davul
				ph += lerpf(120.0, 42.0, minf(1.0, t * 8.0)) / SR
				s = sin(ph * TAU) * exp(-t * 8.0)
			1: # çerçeve davulu / tom
				ph += lerpf(200.0, 110.0, minf(1.0, t * 10.0)) / SR
				lp += (_rnd() - lp) * 0.3
				s = (sin(ph * TAU) * 0.8 + lp * 0.6) * exp(-t * 14.0)
			_: # zil / shaker
				var r := _rnd()
				s = (r - lp) * exp(-t * 60.0) * 0.6
				lp = r
		b[idx] += s * gain


func _make_music(mname: String) -> AudioStreamWAV:
	var bpm := 84.0
	var root := 55.0
	var intensity := 0.4
	var bars := 4
	match mname:
		"menu":
			bpm = 66.0
			root = 49.0
			intensity = 0.15
		"level1":
			bpm = 84.0
			root = 55.0
			intensity = 0.4
		"arena":
			bpm = 112.0
			root = 55.0
			intensity = 0.75
		"boss":
			bpm = 136.0
			root = 49.0
			intensity = 1.0
			bars = 4
		"level2":
			bpm = 72.0
			root = 46.25
			intensity = 0.3
		"level3":
			bpm = 96.0
			root = 61.7
			intensity = 0.55
		"final":
			bpm = 150.0
			root = 41.2
			intensity = 1.0
	var beat := 60.0 / bpm
	var total := beat * 4.0 * bars
	var b := _buf(total)
	var n := b.size()
	# Dron: iki hafif ayarsız testere + beşli, yumuşak filtreli
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / SR
		p1 += root / SR
		p2 += root * 1.006 / SR
		p3 += root * 1.5 / SR
		var saw := (fmod(p1, 1.0) * 2.0 - 1.0) + (fmod(p2, 1.0) * 2.0 - 1.0) + 0.5 * (fmod(p3, 1.0) * 2.0 - 1.0)
		lp += (saw - lp) * (0.025 + intensity * 0.03)
		var swell := 0.75 + 0.25 * sin(TAU * t / total * 2.0)
		b[i] = lp * 0.16 * swell
	# Davul kalıpları (16'lık)
	var kick := [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0]
	var tom := [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1]
	if intensity >= 0.7:
		kick = [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0]
		tom = [0, 0, 1, 0, 1, 0, 0, 1, 0, 0, 1, 0, 1, 1, 0, 1]
	var step := beat / 4.0
	for s in bars * 16:
		var idx := s % 16
		var start := int(s * step * SR)
		if intensity < 0.2:
			if idx == 0 or idx == 8:
				_drum(b, start, 0, 0.5)
			continue
		if kick[idx] == 1:
			_drum(b, start, 0, 0.75)
		if tom[idx] == 1:
			_drum(b, start, 1, 0.45 * intensity + 0.15)
		if intensity >= 0.7 and idx % 2 == 0:
			_drum(b, start, 2, 0.25)
	# Yumuşak kırpma + döngü ek yerinde kısa yumuşatma
	for i in n:
		var x := b[i] * 1.2
		b[i] = x / (1.0 + absf(x))
	var fade := int(0.01 * SR)
	for i in fade:
		var k := float(i) / fade
		b[i] *= k
		b[n - 1 - i] *= k
	return _to_wav(b, true)


func _make_ambient(aname: String) -> AudioStreamWAV:
	var sec := 6.0
	var b := _buf(sec)
	var n := b.size()
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / SR
		lp += (_rnd() - lp) * 0.01
		lp2 += (lp - lp2) * 0.05
		var wind := lp2 * 4.0 * (0.6 + 0.4 * sin(TAU * t / sec * 2.0))
		b[i] = wind
	if aname == "cave":
		# Uzaktan gelen ruh çığlıkları
		for c in 3:
			_mix(b, _make_wail(1.8), int(_rng.randf_range(0.2, sec - 2.0) * SR), 0.5)
	if aname == "wind":
		for i in n:
			b[i] *= 1.8
	if aname == "fire":
		for c in 140:
			var start := int(_rng.randf_range(0.0, sec - 0.05) * SR)
			var amp := _rng.randf_range(0.05, 0.25)
			for i in int(0.012 * SR):
				if start + i < n:
					b[start + i] += _rnd() * amp * exp(-float(i) / SR * 300.0)
	var fade := int(0.3 * SR)
	for i in fade:
		var k := float(i) / fade
		b[i] *= k
		b[n - 1 - i] *= k
	return _to_wav(b, true)
