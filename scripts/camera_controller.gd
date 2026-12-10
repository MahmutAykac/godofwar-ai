class_name CameraController
extends Node3D
## CameraController: omuz üstü 3. şahıs kamera.
## - Fare / sağ çubuk ile serbest dönüş (dikey açı sınırlı)
## - Raycast ile duvar çarpışması (kamera duvarın içine girmez)
## - Hedefe kilitlenme: kamera hem oyuncuyu hem hedefi kadrajda tutar
## - Ekran sarsıntısı (trauma), vuruşlarda FOV zoom'u, infaz yakın çekimi
## - Sinematik çekimler (boss girişi, ara sahneler) ve ana menü yörüngesi

const PITCH_MIN := -1.1
const PITCH_MAX := 0.65

var cam: Camera3D
var target: Player
var yaw := 0.0
var pitch := -0.2
var distance := 4.4
var shoulder := 0.62
var pivot_height := 1.6
var base_fov := 70.0
var lock_target: Enemy = null
var trauma := 0.0
var fov_kick := 0.0
var exec_mode := false

var cinematic := false
var cine_pos := Vector3.ZERO
var cine_look := Vector3.ZERO
var cine_speed := 2.0

var menu_mode := false
var menu_center := Vector3.ZERO
var menu_radius := 16.0
var menu_t := 0.0

var _pivot := Vector3.ZERO
var _cur_len := 4.4
var _look := Vector3.ZERO
var _sharp := 40.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam = Camera3D.new()
	cam.fov = base_fov
	cam.near = 0.08
	cam.far = 700.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.current = true


func attach(p: Player) -> void:
	target = p
	menu_mode = false
	cinematic = false
	exec_mode = false
	lock_target = null
	yaw = p.facing
	pitch = -0.2
	_pivot = p.global_position + Vector3.UP * pivot_height
	_cur_len = distance
	_sharp = 40.0
	_update_camera(0.016, true)


func menu_orbit(center: Vector3, radius: float = 16.0) -> void:
	menu_mode = true
	menu_center = center
	menu_radius = radius
	target = null
	lock_target = null
	cinematic = false


func forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func right_flat() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func add_trauma(a: float) -> void:
	trauma = minf(1.0, trauma + a)


func kick(deg: float) -> void:
	fov_kick = maxf(fov_kick, deg)


func cinematic_to(pos: Vector3, look: Vector3, speed: float = 2.0) -> void:
	cinematic = true
	cine_pos = pos
	cine_look = look
	cine_speed = speed


func release_cinematic() -> void:
	cinematic = false
	_sharp = 3.0


# --- Kilitlenme ---------------------------------------------------------------------
func toggle_lock() -> void:
	if lock_target != null:
		lock_target = null
		return
	lock_target = _find_target()
	if lock_target != null:
		Audio.play("ui", -10.0)


func _find_target() -> Enemy:
	if target == null:
		return null
	var best: Enemy = null
	var best_score := 1e9
	var pp := target.global_position
	var f := forward_flat()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.dead:
			continue
		var to: Vector3 = e.global_position - pp
		to.y = 0.0
		var d := to.length()
		if d > 30.0:
			continue
		var dirv := to / d if d > 0.01 else f
		var score := d + (1.0 - f.dot(dirv)) * 9.0
		if score < best_score:
			best_score = score
			best = e
	return best


# --- Güncelleme --------------------------------------------------------------------
func _process(delta: float) -> void:
	var dt := minf(delta / maxf(Engine.time_scale, 0.01), 0.05)
	if menu_mode:
		_menu(dt)
		return
	if target == null or not is_instance_valid(target):
		return
	if lock_target != null:
		if not is_instance_valid(lock_target) or lock_target.dead or \
				lock_target.global_position.distance_to(target.global_position) > 34.0:
			lock_target = null
	_handle_input(dt)
	_update_camera(dt, false)


func _handle_input(dt: float) -> void:
	var look := InputManager.get_look(dt)
	if Game.inst.state != Game.GS.PLAYING or cinematic:
		return
	if lock_target == null:
		yaw -= look.x
		pitch = clampf(pitch - look.y, PITCH_MIN, PITCH_MAX)
	else:
		var to := lock_target.global_position - target.global_position
		to.y = 0.0
		if to.length() > 0.2:
			yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1.0 - exp(-7.0 * dt))
		var h := lock_target.height
		var want := -0.26
		if h > 3.0:
			var d := maxf(2.0, to.length())
			want = clampf(atan2(h * 0.55 - pivot_height, d) * 0.6, -0.2, 0.45)
		pitch = lerpf(pitch, want, 1.0 - exp(-4.0 * dt))


func _update_camera(dt: float, snap: bool) -> void:
	var tp := target.get_global_transform_interpolated().origin
	var want_pivot := tp + Vector3.UP * pivot_height
	_pivot = want_pivot if snap else _pivot.lerp(want_pivot, 1.0 - exp(-22.0 * dt))

	trauma = maxf(0.0, trauma - dt * 1.6)
	fov_kick = move_toward(fov_kick, 0.0, dt * 22.0)
	var sh := trauma * trauma
	var shake := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.35 * sh

	var want_fov := base_fov - fov_kick - (14.0 if exec_mode else 0.0)
	cam.fov = lerpf(cam.fov, want_fov, 1.0 - exp(-10.0 * dt))

	if cinematic:
		var p := cam.global_position.lerp(cine_pos, 1.0 - exp(-cine_speed * dt))
		_look = _look.lerp(cine_look, 1.0 - exp(-cine_speed * 1.5 * dt))
		if p.distance_to(_look) > 0.01:
			cam.look_at_from_position(p + shake, _look, Vector3.UP)
		return

	var b := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var dist := distance
	if lock_target != null and lock_target.is_boss:
		dist = 7.0
	if exec_mode:
		dist = 2.8
	var origin := _pivot + b.x * shoulder * (0.5 if exec_mode else 1.0)
	var want := origin + b.z * dist
	var v := want - _pivot
	var full_len := v.length()
	var dir := v / full_len
	# Çarpışma: pivot → istenen konum arasında dünya (katman 1) ile raycast
	var allowed := full_len
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(_pivot, want + dir * 0.3, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			allowed = maxf(0.35, _pivot.distance_to(hit["position"]) - 0.35)
	if allowed < _cur_len or snap:
		_cur_len = allowed
	else:
		_cur_len = lerpf(_cur_len, allowed, 1.0 - exp(-5.0 * dt))
	var pos := _pivot + dir * _cur_len

	_sharp = move_toward(_sharp, 40.0, dt * 30.0)
	var new_pos := pos if snap else cam.global_position.lerp(pos, 1.0 - exp(-_sharp * dt))
	var basis_now := b
	if not snap and _sharp < 39.0:
		basis_now = cam.global_transform.basis.orthonormalized().slerp(b, 1.0 - exp(-_sharp * dt))
	cam.global_transform = Transform3D(basis_now, new_pos + shake)
	if sh > 0.001:
		cam.rotate_object_local(Vector3.FORWARD, _rng.randf_range(-1, 1) * 0.035 * sh)
	_look = new_pos - b.z * 5.0


func _menu(dt: float) -> void:
	menu_t += dt * 0.09
	var pos := menu_center + Vector3(sin(menu_t) * menu_radius, 5.0, cos(menu_t) * menu_radius)
	cam.fov = base_fov
	cam.look_at_from_position(pos, menu_center + Vector3.UP * 2.0, Vector3.UP)
