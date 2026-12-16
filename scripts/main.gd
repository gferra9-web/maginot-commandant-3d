extends Node3D
## Boucle de jeu : reconnaissance -> fortification -> assaut -> bilan.

const D = preload("res://scripts/data.gd")
const N = preload("res://scripts/niveaux.gd")
const TerrainScript = preload("res://scripts/terrain.gd")
const OuvrageScript = preload("res://scripts/ouvrage.gd")
const EnemyScript = preload("res://scripts/enemy.gd")
const CommanderScript = preload("res://scripts/commander.gd")
const UIScript = preload("res://scripts/ui.gd")

enum Phase { TITRE, RECO, FORTIF, ASSAUT, BILAN, FIN }

var phase := Phase.TITRE
var terrain
var cmd
var ui
var cam: Camera3D
var sun: DirectionalLight3D
var world_env: Environment
var ouvrages: Array = []
var enemies: Array = []
var credits := D.CREDITS_DEPART
var fuites := 0
var vague := 0
var carnet: Array = []
var visited := {}
var lvl: Dictionary
var regles: Array = []
var epreuves: Array = []
var allies: Array = []
var contre_dispo := false
var art_timer := 12.0
var logi_t := 0.0
var obs_ennemi_pos := Vector3.ZERO

# caméra
var cam_mode := "titre"
var yaw := 0.0
var pitch := -0.42
var dist := 13.0
var map_focus := Vector2(0, 0)
var map_height := 200.0
var bino_pitch := 0.0
var bino_fov := 24.0
var cam_look := Vector3.ZERO
var title_t := 0.0

# entrées
var joy_id := -1
var joy_origin := Vector2.ZERO
var joy_vec := Vector2.ZERO
var touches := {}
var pinch_dist := 0.0
var tap_start := {}
var ghost_drag_id := -1
var mouse_down := false
var mouse_moved := 0.0
var mouse_dragging_ghost := false

# placement
var ghost = null
var ghost_dirty := false
var ghost_timer := 0.0
var selected = null
var overlay_on := false
var view_seul := false
var overlay_dirty := true

# assaut
var spawn_queue: Array = []
var t_assaut := 0.0
var speed_mult := 1.0
var view_ouv = null
var view_yaw := 0.0
var view_pitch := 0.0
var view_free := 0.0
var view_fov := 55.0
var paused := false
var stats := {}
var fx: Array = []
var tracer_mat: StandardMaterial3D
var tracer_mat_red: StandardMaterial3D
var boom_mat: StandardMaterial3D
var box_unit := BoxMesh.new()
var sphere_unit := SphereMesh.new()


func _ready() -> void:
	randomize()
	lvl = N.NIVEAUX[clampi(Campagne.niveau, 0, N.NIVEAUX.size() - 1)]
	regles = lvl["regles"]
	carnet = Campagne.carnet
	_setup_env()
	terrain = TerrainScript.new()
	terrain.name = "Secteur"
	add_child(terrain)
	terrain.build(lvl["terrain"])
	for poi in lvl["pois"]:
		terrain.add_flag(poi[0], poi[1])
	if lvl.has("obs_ennemi"):
		_build_obs_ennemi(lvl["obs_ennemi"])
	if regles.has("brouillard"):
		world_env.fog_density = 0.011
		world_env.fog_light_color = Color(0.78, 0.80, 0.82)
		world_env.fog_sky_affect = 0.6
	credits = int(lvl["credits"]) + (25 if Campagne.a("budget") else 0)
	cmd = CommanderScript.new()
	cmd.name = "Commandant"
	add_child(cmd)
	cmd.build(terrain)
	var st: Vector2 = lvl["start"]
	cmd.position = Vector3(st.x, 0, st.y)
	cmd.snap()
	cam = Camera3D.new()
	cam.far = 1400.0
	cam.near = 0.2
	add_child(cam)
	cam.current = true
	ui = UIScript.new()
	add_child(ui)
	ui.area_input.connect(_on_area_input)
	ui.action.connect(_on_action)
	get_viewport().size_changed.connect(_on_resize)
	_on_resize()
	tracer_mat = _fx_mat(Color(1.0, 0.9, 0.5))
	tracer_mat_red = _fx_mat(Color(1.0, 0.45, 0.3))
	boom_mat = _fx_mat(Color(1.0, 0.6, 0.2))
	sphere_unit.radius = 1.0
	sphere_unit.height = 2.0
	sphere_unit.radial_segments = 10
	sphere_unit.rings = 5
	_refresh_top()
	ui.set_hud(false)
	if Campagne.lancer_direct:
		Campagne.lancer_direct = false
		ui.hide_title()
		call_deferred("_start_game")


## Poste d'observation ennemi (tour en bois) sur la colline du nord.
func _build_obs_ennemi(p: Vector3) -> void:
	var y: float = terrain.height_at(p.x, p.z)
	obs_ennemi_pos = Vector3(p.x, y + 9.0, p.z)
	var n := Node3D.new()
	n.position = Vector3(p.x, y, p.z)
	add_child(n)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.35, 0.26, 0.17)
	for k in 4:
		var a := k * TAU / 4.0 + PI * 0.25
		var leg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.35, 9.0, 0.35)
		leg.mesh = bm
		leg.material_override = wood
		leg.position = Vector3(sin(a) * 1.8, 4.5, cos(a) * 1.8)
		n.add_child(leg)
	var top := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(4.4, 1.6, 4.4)
	top.mesh = tb
	top.material_override = wood
	top.position.y = 9.4
	n.add_child(top)
	var flag := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(0.05, 1.0, 1.6)
	flag.mesh = fb
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.7, 0.1, 0.1)
	flag.material_override = fm
	flag.position = Vector3(0, 11.5, 0.8)
	n.add_child(flag)
	var lab := Label3D.new()
	lab.text = "Observateurs ennemis"
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.no_depth_test = true
	lab.fixed_size = true
	lab.pixel_size = 0.0012
	lab.font_size = 26
	lab.outline_size = 10
	lab.modulate = Color(1.0, 0.5, 0.4)
	lab.position.y = 14.0
	n.add_child(lab)


func _fx_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _setup_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.42, 0.75)
	sm.sky_horizon_color = Color(0.66, 0.72, 0.80)
	sm.ground_horizon_color = Color(0.62, 0.68, 0.75)
	sm.ground_bottom_color = Color(0.62, 0.68, 0.75)
	sm.sun_angle_max = 25.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.68, 0.75)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.2
	env.glow_enabled = false
	world_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36, -40, 0)
	sun.light_energy = 1.1
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)


func _on_resize() -> void:
	var s := DisplayServer.window_get_size()
	var portrait := s.x < s.y
	if portrait:
		get_tree().root.content_scale_size = Vector2i(640, 1100)
	else:
		get_tree().root.content_scale_size = Vector2i(1280, 720)
	if ui:
		ui.set_portrait(portrait)
	if cam:
		cam.keep_aspect = Camera3D.KEEP_WIDTH if portrait else Camera3D.KEEP_HEIGHT


# ================================================================ boucle

func _process(delta: float) -> void:
	_keyboard(delta)
	_update_camera(delta)
	if phase == Phase.RECO or phase == Phase.FORTIF or phase == Phase.ASSAUT:
		_check_pois()
	if ghost != null:
		ghost_timer -= delta
		if ghost_dirty and ghost_timer <= 0.0:
			_update_ghost()
	if overlay_dirty and overlay_on:
		_compute_overlay()
	if phase == Phase.ASSAUT and not paused:
		# sous-pas : à x4 ou x8 la simulation reste précise
		var steps := int(speed_mult)
		for i in steps:
			if phase != Phase.ASSAUT:
				break
			_assaut_step(minf(delta, 0.05))
	if not paused:
		_update_fx(delta * (speed_mult if phase == Phase.ASSAUT else 1.0))
	_animate_flags(delta)
	if phase != Phase.TITRE:
		_update_guide(delta)
	ui.show_joy_hint(cam_mode == "cmd" and phase != Phase.TITRE and joy_id == -1 and ghost == null)


func _keyboard(delta: float) -> void:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1
	if joy_id != -1:
		v = joy_vec
	if v.length() >= 0.05 and walk_target != null:
		_clear_walk()
	if v.length() < 0.05 and walk_target != null and not ui.popup_visible() and phase != Phase.TITRE:
		var to: Vector2 = walk_target - Vector2(cmd.position.x, cmd.position.z)
		if to.length() < 1.5:
			_clear_walk()
		else:
			var dir := to.normalized()
			cmd.move(dir, delta)
			if cam_mode == "cmd":
				yaw = lerp_angle(yaw, atan2(-dir.x, -dir.y), clamp(delta * 1.2, 0.0, 1.0))
			return
	if v.length() < 0.05 or ui.popup_visible():
		if cmd:
			cmd.move(Vector2.ZERO, delta)
		return
	var right := Vector2(cos(yaw), -sin(yaw))
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var world := right * v.x + fwd * (-v.y)
	if cam_mode == "cmd" and phase != Phase.TITRE:
		cmd.move(world, delta)
	elif cam_mode == "carte":
		map_focus += world * delta * map_height * 0.8
		_clamp_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				_set_cam("cmd")
			KEY_2:
				_set_cam("jum")
			KEY_3:
				_set_cam("carte")
			KEY_R:
				if ghost:
					_rotate_ghost(1)
			KEY_ENTER, KEY_KP_ENTER:
				if ghost:
					_validate_placement()
			KEY_ESCAPE:
				if ghost:
					_cancel_placement()
			KEY_TAB:
				_toggle_overlay()
			KEY_P, KEY_SPACE:
				if phase == Phase.ASSAUT:
					_set_pause(not paused)


# ================================================================ caméra

func _set_cam(mode: String) -> void:
	if phase == Phase.TITRE:
		return
	if mode == "carte" and cam_mode != "carte":
		map_focus = Vector2(cmd.position.x, cmd.position.z)
		if ghost:
			map_focus = Vector2(ghost.position.x, ghost.position.z)
	if mode == "combat":
		var e = _combat_target()
		if e == null:
			ui.show_toast("Aucun ennemi en vue pour l'instant.")
			return
		if cam_mode != "combat":
			combat_focus = e.position
	if mode != "ouvrage":
		ui.set_view_frame("")
	if mode == "jum":
		bino_pitch = 0.0
		ui.show_toast("Jumelles : vous voyez ce que verrait un ouvrage placé ici.")
		_unlock("jumelles", false)
	cam_mode = mode
	world_env.fog_density = 0.0005 if mode == "carte" else 0.0016
	ui.set_cam(mode)
	cmd.set_marker(mode == "carte")
	_refresh_sectors()
	ui.show_crosshair(mode == "carte" and ghost != null)


func _update_camera(delta: float) -> void:
	var target: Vector3
	var look: Vector3
	var fov := 74.0 if cam.keep_aspect == Camera3D.KEEP_WIDTH else 62.0
	var smooth := 1.0 - exp(-delta * 9.0)
	match cam_mode:
		"titre":
			title_t += delta * 0.05
			target = Vector3(sin(title_t) * 210.0, 95.0, cos(title_t) * 210.0)
			look = Vector3(0, 10, 0)
			smooth = 1.0
		"cmd":
			var pivot: Vector3 = cmd.position + Vector3(0, 1.9, 0)
			var off := Vector3(0, 0, dist).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
			target = pivot + off
			var gh: float = terrain.height_at(target.x, target.z) + 1.2
			target.y = max(target.y, gh)
			look = pivot
		"jum":
			var eye: Vector3 = cmd.position + Vector3(0, 1.75, 0)
			target = eye
			look = eye + Vector3(0, 0, -1).rotated(Vector3.RIGHT, bino_pitch).rotated(Vector3.UP, yaw)
			fov = bino_fov
			smooth = 1.0
		"combat":
			var e = _combat_target()
			if e != null:
				combat_focus = combat_focus.lerp(e.position, 1.0 - exp(-delta * 4.0))
			var cp: Vector3 = combat_focus + Vector3(0, 1.5, 0)
			target = cp + Vector3(0, 0, combat_dist).rotated(Vector3.RIGHT, -0.55).rotated(Vector3.UP, yaw)
			target.y = max(target.y, terrain.height_at(target.x, target.z) + 3.0)
			look = cp
		"ouvrage":
			if view_ouv == null or not is_instance_valid(view_ouv):
				_set_cam("cmd")
				return
			var o = view_ouv
			var eye: Vector3 = _view_eye(o)
			target = eye
			smooth = 1.0
			fov = view_fov
			view_free -= delta
			var tg = o.target
			if view_free <= 0.0 and tg != null and is_instance_valid(tg) and not tg.dead:
				var to: Vector3 = tg.world_pos() - eye
				var want_yaw := atan2(-to.x, -to.z)
				var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
				view_yaw = lerp_angle(view_yaw, want_yaw, 1.0 - exp(-delta * 5.0))
				view_pitch = lerp(view_pitch, want_pitch, 1.0 - exp(-delta * 5.0))
			look = eye + Vector3(0, 0, -1).rotated(Vector3.RIGHT, view_pitch).rotated(Vector3.UP, view_yaw)
			cam_look = look
			ui.set_view_info(o, tg if (tg != null and is_instance_valid(tg) and not tg.dead) else null)
		"carte":
			var piv := Vector3(map_focus.x, terrain.height_at(map_focus.x, map_focus.y), map_focus.y)
			target = piv + Vector3(0, map_height, map_height * 0.42).rotated(Vector3.UP, yaw)
			look = piv
	cam.global_position = cam.global_position.lerp(target, smooth)
	cam_look = cam_look.lerp(look, smooth)
	cam.fov = lerp(cam.fov, fov, smooth)
	if cam.global_position.distance_to(cam_look) > 0.01:
		cam.look_at(cam_look, Vector3.UP)


func _clamp_focus() -> void:
	map_focus.x = clamp(map_focus.x, -220.0, 220.0)
	map_focus.y = clamp(map_focus.y, -220.0, 220.0)


func _drag(rel: Vector2) -> void:
	match cam_mode:
		"cmd":
			yaw -= rel.x * 0.007
			pitch = clamp(pitch - rel.y * 0.005, -1.35, -0.05)
		"jum":
			yaw -= rel.x * 0.0025 * bino_fov / 24.0
			bino_pitch = clamp(bino_pitch - rel.y * 0.0025 * bino_fov / 24.0, -0.7, 0.5)
		"combat":
			yaw -= rel.x * 0.006
		"ouvrage":
			view_yaw -= rel.x * 0.004 * view_fov / 55.0
			view_pitch = clamp(view_pitch - rel.y * 0.003, -0.6, 0.6)
			view_free = 3.0
		"carte":
			var k := map_height * 0.0028
			var right := Vector2(cos(yaw), -sin(yaw))
			var fwd := Vector2(-sin(yaw), -cos(yaw))
			map_focus += -right * rel.x * k + fwd * rel.y * k
			_clamp_focus()


func _zoom(f: float) -> void:
	match cam_mode:
		"cmd":
			dist = clamp(dist * f, 4.0, 60.0)
		"jum":
			bino_fov = clamp(bino_fov * f, 8.0, 60.0)
		"carte":
			map_height = clamp(map_height * f, 40.0, 420.0)
		"combat":
			combat_dist = clamp(combat_dist * f, 12.0, 160.0)
		"ouvrage":
			view_fov = clamp(view_fov * f, 12.0, 75.0)


# ================================================================ entrées tactiles / souris

func _screen_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _ghost_screen_dist(pos: Vector2) -> float:
	if ghost == null or cam.is_position_behind(ghost.global_position):
		return 1e9
	return cam.unproject_position(ghost.global_position + Vector3(0, 1.5, 0)).distance_to(pos)


func _on_area_input(ev: InputEvent) -> void:
	if phase == Phase.TITRE or ui.popup_visible():
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			tap_start[ev.index] = [ev.position, Time.get_ticks_msec()]
			if ghost != null and _ghost_screen_dist(ev.position) < 90.0 and ghost_drag_id == -1:
				ghost_drag_id = ev.index
			elif joy_id == -1 and ev.position.x < _screen_size().x * 0.42 and cam_mode == "cmd":
				joy_id = ev.index
				joy_origin = ev.position
				joy_vec = Vector2.ZERO
				ui.show_joystick(joy_origin, Vector2.ZERO)
			else:
				touches[ev.index] = ev.position
				pinch_dist = 0.0
		else:
			if ev.index == joy_id:
				joy_id = -1
				joy_vec = Vector2.ZERO
				ui.hide_joystick()
			elif ev.index == ghost_drag_id:
				ghost_drag_id = -1
			else:
				touches.erase(ev.index)
			pinch_dist = 0.0
			if tap_start.has(ev.index):
				var st: Array = tap_start[ev.index]
				tap_start.erase(ev.index)
				if ev.position.distance_to(st[0]) < 16.0 and Time.get_ticks_msec() - int(st[1]) < 400:
					_on_tap(ev.position)
	elif ev is InputEventScreenDrag:
		if ev.index == joy_id:
			var v: Vector2 = ev.position - joy_origin
			joy_vec = v.limit_length(72.0) / 72.0
			ui.show_joystick(joy_origin, joy_vec * 72.0)
		elif ev.index == ghost_drag_id:
			_move_ghost_to_screen(ev.position)
		elif touches.has(ev.index):
			touches[ev.index] = ev.position
			if touches.size() >= 2:
				var pts: Array = touches.values()
				var dd: float = pts[0].distance_to(pts[1])
				if pinch_dist > 0.0 and dd > 1.0:
					_zoom(pinch_dist / dd)
				pinch_dist = dd
			else:
				_drag(ev.relative)
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP and ev.pressed:
			_zoom(0.9)
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN and ev.pressed:
			_zoom(1.1)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				mouse_down = true
				mouse_moved = 0.0
				mouse_dragging_ghost = ghost != null and _ghost_screen_dist(ev.position) < 70.0
			else:
				mouse_down = false
				if mouse_moved < 8.0:
					_on_tap(ev.position)
				mouse_dragging_ghost = false
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
			mouse_moved += ev.relative.length()
			if mouse_dragging_ghost:
				_move_ghost_to_screen(ev.position)
			else:
				_drag(ev.relative)
		elif ev.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			if cam_mode == "carte":
				yaw -= ev.relative.x * 0.006
			else:
				_drag(ev.relative)


func pick_ground(screen: Vector2) -> Variant:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	var t := 0.0
	var prev := o
	while t < 1200.0:
		var step: float = 2.0 + t * 0.01
		t += step
		var p := o + d * t
		if abs(p.x) > terrain.HALF or abs(p.z) > terrain.HALF:
			if d.y >= 0.0:
				return null
		var h: float = max(terrain.height_at(p.x, p.z), terrain.WATER_Y)
		if p.y <= h:
			# affinage
			var a := prev
			var b := p
			for k in 8:
				var m := (a + b) * 0.5
				if m.y <= max(terrain.height_at(m.x, m.z), terrain.WATER_Y):
					b = m
				else:
					a = m
			return b
		prev = p
	return null


func _on_tap(pos: Vector2) -> void:
	var p = pick_ground(pos)
	if p == null:
		return
	if ghost != null:
		_place_ghost_at(Vector2(p.x, p.z))
		return
	var best = null
	if phase == Phase.FORTIF or phase == Phase.ASSAUT or phase == Phase.BILAN:
		var bd := 10.0
		for o in ouvrages:
			var d: float = Vector2(o.position.x - p.x, o.position.z - p.z).length()
			if d < bd:
				bd = d
				best = o
		_select(best)
	if best == null and cam_mode != "jum" and cam_mode != "combat" and phase != Phase.TITRE and phase != Phase.FIN:
		_walk_to(Vector2(p.x, p.z))


# ---------------------------------------------------------------- marche guidée

var walk_target = null
var walk_marker: MeshInstance3D
var guide_arrow: Node3D
var guide_t := 0.0
var guide_target = null


func _walk_to(p: Vector2) -> void:
	p.x = clamp(p.x, -terrain.HALF + 14.0, terrain.HALF - 14.0)
	p.y = clamp(p.y, -terrain.HALF + 14.0, terrain.HALF - 14.0)
	walk_target = p
	if walk_marker == null:
		walk_marker = MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 1.0
		t.outer_radius = 1.4
		walk_marker.mesh = t
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.35, 0.7, 1.0)
		walk_marker.material_override = m
		walk_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(walk_marker)
	walk_marker.visible = true
	walk_marker.position = Vector3(p.x, terrain.walk_height(p.x, p.y) + 0.3, p.y)


func _clear_walk() -> void:
	walk_target = null
	if walk_marker:
		walk_marker.visible = false


func _next_poi():
	var best = null
	var bd := 1e9
	var me := Vector2(cmd.position.x, cmd.position.z)
	for poi in lvl["pois"]:
		if visited.has(poi[0]):
			continue
		var d: float = me.distance_to(poi[1])
		if d < bd:
			bd = d
			best = poi
	return best


func _update_guide(delta: float) -> void:
	if guide_arrow == null:
		guide_arrow = Node3D.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.82, 0.15)
		var shaft := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 0.12, 2.6)
		shaft.mesh = bm
		shaft.material_override = m
		shaft.position = Vector3(0, 0, 0.3)
		guide_arrow.add_child(shaft)
		var head := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(2.0, 1.6, 0.12)
		head.mesh = pm
		head.material_override = m
		head.rotation.x = -PI * 0.5
		head.position = Vector3(0, 0, -1.8)
		guide_arrow.add_child(head)
		for c in guide_arrow.get_children():
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(guide_arrow)
	guide_t -= delta
	var show := phase == Phase.RECO and cam_mode != "jum"
	var poi = _next_poi() if show else null
	guide_arrow.visible = poi != null
	if poi == null:
		guide_target = null
		if guide_t <= 0.0:
			ui.set_guide("")
			guide_t = 0.3
		return
	guide_target = poi[1]
	var me := Vector2(cmd.position.x, cmd.position.z)
	var dir: Vector2 = (poi[1] - me).normalized()
	var pulse := 0.4 * sin(Time.get_ticks_msec() * 0.006)
	var ap := me + dir * (4.5 + pulse)
	guide_arrow.position = Vector3(ap.x, terrain.walk_height(ap.x, ap.y) + 0.35, ap.y)
	guide_arrow.basis = Basis.looking_at(Vector3(dir.x, 0, dir.y))
	var rel := wrapf(atan2(-dir.x, -dir.y) - yaw, -PI, PI)
	ui.set_guide_angle(-rel)
	if guide_t <= 0.0:
		guide_t = 0.3
		var f: Dictionary = D.fiche(poi[0])
		ui.set_guide("Prochain point : %s - %d m" % [f["titre"], me.distance_to(poi[1])])


func _select(o) -> void:
	if selected != null and is_instance_valid(selected):
		selected.show_ring(false)
	selected = o
	ui.show_selection(o, phase == Phase.FORTIF)
	_refresh_sectors()
	overlay_dirty = true
	if o != null:
		o.show_ring(true)
	if o != null and not o.is_obstacle() and not o.is_support() and view_seul:
		if not overlay_on:
			_toggle_overlay()
		ui.show_toast("Champ de tir de %s affiché seul." % o.label_text(), 3.0)


func _refresh_sectors() -> void:
	var focus = selected if selected != null and is_instance_valid(selected) and not selected.is_obstacle() else null
	for o in ouvrages:
		var mode := 0
		if not overlay_on:
			mode = 3
		elif focus != null:
			mode = 1 if o == focus else 2
		elif ghost != null:
			mode = 2
		o.set_sector_mode(mode)
		o.set_label(cam_mode == "carte" or cam_mode == "combat" or overlay_on)
	if ghost != null:
		ghost.set_sector_mode(1 if overlay_on else 3)


# ================================================================ actions UI

func _on_action(name: String, arg: String) -> void:
	match name:
		"start":
			ui.show_campagne()
		"campagne":
			ui.show_campagne()
		"niveau":
			var i := int(arg)
			if i == Campagne.niveau and phase == Phase.TITRE:
				ui.hide_campagne()
				_start_game()
			else:
				Campagne.niveau = i
				Campagne.lancer_direct = true
				get_tree().reload_current_scene()
		"acheter":
			if Campagne.acheter(arg):
				ui.show_arsenal()
			else:
				ui.show_toast("Pas assez d'étoiles.")
		"arsenal":
			ui.show_arsenal()
		"suivant":
			Campagne.niveau = min(Campagne.niveau + 1, N.NIVEAUX.size() - 1)
			Campagne.lancer_direct = true
			get_tree().reload_current_scene()
		"rejouer":
			Campagne.lancer_direct = true
			get_tree().reload_current_scene()
		"pont":
			_blow_bridge(int(arg))
		"contre":
			_launch_contre()
		"cam":
			_set_cam(arg)
		"overlay":
			_toggle_overlay()
		"carnet":
			ui.show_carnet(carnet)
		"reset":
			Campagne.reinitialiser()
			ui.show_campagne()
		"to_fortify":
			_start_fortify()
		"build":
			_start_placement(arg)
		"rotate":
			_rotate_ghost(int(arg))
		"validate":
			_validate_placement()
		"cancel":
			_cancel_placement()
		"camo":
			if selected and not selected.camo:
				var cc := 0 if Campagne.a("filets") else 5
				if credits >= cc:
					credits -= cc
					selected.set_camo(true)
					_unlock("camouflage", true)
					_refresh_top()
					ui.show_selection(selected, phase == Phase.FORTIF)
				else:
					ui.show_toast("Pas assez de crédits.")
		"demolish":
			if selected and phase != Phase.ASSAUT:
				credits += int(selected.spec["cout"]) / 2
				ouvrages.erase(selected)
				selected.queue_free()
				selected = null
				_select(null)
				overlay_dirty = true
				_update_logistics()
				_refresh_top()
			elif selected:
				ui.show_toast("Impossible pendant l'assaut.")
		"view":
			view_seul = not view_seul
			ui.set_view_mode(view_seul)
			overlay_dirty = true
			if not overlay_on:
				_toggle_overlay()
			if view_seul and ghost == null and (selected == null or selected.is_obstacle()):
				ui.show_toast("Placez un ouvrage ou touchez-en un pour voir son champ de tir seul.", 3.5)
		"deselect":
			_select(null)
		"assault":
			_start_assault()
		"combat":
			_set_cam("combat")
		"combat_next":
			_next_combat()
		"pause":
			_set_pause(not paused)
		"vue_ouvrage":
			_next_view_ouvrage()
		"speed":
			speed_mult = speed_mult * 2.0 if speed_mult < 7.5 else 1.0
			ui.set_speed(int(speed_mult))
		"next":
			_after_debrief()
		"goto":
			var poi = _next_poi()
			if poi != null:
				var me := Vector2(cmd.position.x, cmd.position.z)
				var p: Vector2 = poi[1]
				_walk_to(p + (me - p).normalized() * 5.0)
				if cam_mode == "jum":
					_set_cam("cmd")
		"fullscreen":
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"restart":
			Campagne.lancer_direct = true
			get_tree().reload_current_scene()


## Vue depuis l'intérieur d'un ouvrage : créneau, cloche ou périscope de tourelle.
func _view_list() -> Array:
	var l: Array = []
	for o in ouvrages:
		if not o.detruit and (o.is_shooter() or o.kind == "obs"):
			l.append(o)
	return l


func _next_view_ouvrage() -> void:
	var l := _view_list()
	if l.is_empty():
		ui.show_toast("Aucun ouvrage armé en état.")
		return
	var i := l.find(view_ouv) if cam_mode == "ouvrage" else -1
	view_ouv = l[(i + 1) % l.size()]
	var fwd: Vector3 = -view_ouv.global_transform.basis.z
	view_yaw = atan2(-fwd.x, -fwd.z)
	view_pitch = -0.05
	view_free = 0.0
	view_fov = 55.0
	_set_cam("ouvrage")
	ui.set_view_frame(view_ouv.kind)
	ui.show_toast("Vous êtes dans : %s. Glissez pour regarder, pincez pour zoomer." % view_ouv.label_text(), 3.0)


func _view_eye(o) -> Vector3:
	var fwd: Vector3 = -o.global_transform.basis.z
	var base: Vector3 = o.global_position
	match o.kind:
		"mg":
			return base + Vector3(0, 1.35, 0) + fwd * 2.9
		"ac":
			return base + Vector3(0, 1.35, 0) + fwd * 3.4
		"art":
			return base + Vector3(0, 3.6, 0)
		"obs":
			return base + Vector3(0, 2.75, 0)
		"dca":
			return base + Vector3(0, 2.6, 0)
	return base + Vector3(0, 2.5, 0)


## Pause : l'assaut s'arrête, mais on peut toujours regarder et changer de caméra.
func _set_pause(v: bool) -> void:
	paused = v and phase == Phase.ASSAUT
	ui.set_pause(paused)


func _toggle_overlay() -> void:
	overlay_on = not overlay_on
	overlay_dirty = true
	terrain.set_overlay_visible(overlay_on)
	ui.set_overlay(overlay_on)
	_refresh_sectors()
	if overlay_on:
		_unlock("champs", ouvrages.size() == 0 and ghost == null)


func _unlock(key: String, popup: bool, force := false) -> void:
	var known := carnet.has(key)
	if known and not force:
		return
	Campagne.noter_fiche(key)
	var f: Dictionary = D.fiche(key)
	if popup and phase != Phase.ASSAUT:
		ui.show_popup(f["titre"], f["texte"] + ("" if known else "\n\n[i]Fiche ajoutée au carnet.[/i]"))
	elif not known:
		ui.show_toast("Nouvelle fiche au carnet : " + f["titre"])


func _refresh_top() -> void:
	var t := ""
	var nb: int = N.NB_VAGUES
	var ep := ""
	if not epreuves.is_empty():
		var names: Array = []
		for k in epreuves:
			names.append(N.EPREUVES[k]["nom"])
		ep = " - " + ", ".join(names)
	match phase:
		Phase.TITRE:
			t = ""
		Phase.RECO:
			t = "%s - reconnaissance : approchez des fanions" % lvl["nom"]
		Phase.FORTIF:
			t = "%s - fortification avant la vague %d/%d%s" % [lvl["nom"], vague + 1, nb, ep]
		Phase.ASSAUT:
			t = "%s - assaut, vague %d/%d%s" % [lvl["nom"], vague + 1, nb, ep]
		Phase.BILAN:
			t = "Bilan de la vague %d/%d" % [vague + 1, nb]
		Phase.FIN:
			t = lvl["nom"] + " - fin"
	ui.set_top(t, credits, fuites, phase != Phase.RECO and phase != Phase.TITRE)
	if phase == Phase.FORTIF:
		ui.refresh_build(credits)


# ================================================================ phases

func _start_game() -> void:
	ui.hide_title()
	ui.hide_campagne()
	ui.set_hud(true)
	phase = Phase.RECO
	cam.global_position = cmd.position + Vector3(0, 40, 60)
	cam_mode = "cmd"
	yaw = 0.0
	ui.set_cam("cmd")
	_refresh_top()
	ui.bottom_recon(0, lvl["pois"].size())
	if not carnet.has("commandant"):
		Campagne.noter_fiche("commandant")
	Campagne.noter_fiche(lvl["fiche"])
	var txt := "[b]Notion : %s[/b]\n\n%s" % [lvl["notion"], lvl["intro"]]
	var lab: Dictionary = lvl["terrain"]["labels"]
	txt += "\n\nL'ennemi vient du nord par trois itinéraires : [b]%s[/b], [b]%s[/b] et [b]%s[/b]. %d vagues à repousser ; au-delà de %d percées, le secteur tombe." % [lab["route"], lab["chemin"], lab["champ"], N.NB_VAGUES, D.FUITES_MAX]
	txt += "\n\n[b]Fanions tricolores[/b] = points à reconnaître. La flèche dorée et le bouton [b]Y aller[/b] vous guident. Touchez le sol pour y marcher."
	ui.show_popup("Secteur %d : %s" % [Campagne.niveau + 1, lvl["nom"]], txt, "En avant")


func _check_pois() -> void:
	for poi in lvl["pois"]:
		var key: String = poi[0]
		if visited.has(key):
			continue
		var p: Vector2 = poi[1]
		if Vector2(cmd.position.x, cmd.position.z).distance_to(p) < 10.0:
			visited[key] = true
			var flag: Node3D = terrain.flags[key]
			flag.get_node("Anneau").visible = false
			_unlock(key, true, true)
			if phase == Phase.RECO:
				ui.bottom_recon(visited.size(), lvl["pois"].size())
			break


func _animate_flags(delta: float) -> void:
	for key in terrain.flags:
		var f: Node3D = terrain.flags[key]
		var ring: Node3D = f.get_node("Anneau")
		if ring.visible:
			ring.rotation.y += delta
			var s := 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.004)
			ring.scale = Vector3(s, 1, s)


func _start_fortify() -> void:
	phase = Phase.FORTIF
	_update_logistics()
	_refresh_top()
	ui.bottom_fortify(credits, lvl["ouvrages"], _bridge_buttons())
	if not overlay_on:
		_toggle_overlay()
	if vague == 0:
		var txt := "Vous disposez de [b]%d crédits[/b]. Choisissez un ouvrage en bas de l'écran : il apparaît devant vous.\n\n- [b]Faites-le glisser[/b] du doigt (ou touchez le sol) pour le déplacer.\n- [b]Pivotez[/b]-le vers l'ennemi.\n- Observez les couleurs au sol, puis [b]Valider[/b]. Une fois coulé, le béton ne pivote plus." % credits
		txt += _regles_texte()
		ui.show_popup("Fortifier le secteur", txt, "Au travail")
	elif vague == 2 or vague == 5 or vague == 8:
		var pool: Array = []
		for k in N.EPREUVES:
			if not epreuves.has(k):
				pool.append(k)
		if not pool.is_empty():
			var k: String = pool[randi() % pool.size()]
			epreuves.append(k)
			_refresh_top()
			ui.show_popup("Épreuve : " + N.EPREUVES[k]["nom"], N.EPREUVES[k]["texte"] + "\n\nElle s'ajoute aux précédentes jusqu'à la fin du secteur.", "Compris")


func _regles_texte() -> String:
	var t: Array = []
	for r in regles:
		match r:
			"feu_croise":
				t.append("[b]Tirs croisés[/b] : un ennemi pris sous le feu d'une seule direction, même par plusieurs armes côte à côte, est seulement cloué au sol : il ralentit mais garde un tiers de ses forces et finit par passer. Seuls deux feux qui se croisent à au moins 50° l'achèvent. Seul le sol doré compte.")
			"assaut":
				t.append("[b]Groupes d'assaut[/b] : ils foncent sur la casemate la plus proche. Elle ne voit pas le pied de ses murs : une voisine doit la couvrir.")
			"artillerie":
				t.append("[b]Artillerie ennemie[/b] : tout ouvrage non camouflé visible depuis la tour d'observation ennemie est bombardé.")
			"munitions":
				t.append("[b]Munitions[/b] : chaque arme a une réserve limitée. Un dépôt la ravitaille à moins de 120 m.")
			"energie":
				t.append("[b]Énergie et vivres[/b] : tourelles, observatoires et DCA veulent une usine électrique à moins de 170 m ; dès la 3e vague, une garnison sans casernement à 170 m tire deux fois moins vite.")
			"brouillard":
				t.append("[b]Brume[/b] : vos armes ne voient qu'à 75 m, sauf ce que voient les observatoires.")
			"genie":
				t.append("[b]Génie[/b] : le fleuve est profond, les chars ne passent que sur les ponts. Faites-les sauter (boutons en bas) ; les pontonniers ennemis tenteront de les rétablir.")
			"contre_attaque":
				t.append("[b]Contre-attaque[/b] : une fois par vague, le bouton Contre-attaque lance deux chars B1 bis sur l'ennemi le plus avancé.")
			"aviation":
				t.append("[b]Aviation[/b] : des Stukas piquent sur vos ouvrages. Seule la DCA les arrête.")
	if t.is_empty():
		return ""
	return "\n\n[b]Règles de ce secteur :[/b]\n- " + "\n- ".join(t)


func _bridge_buttons() -> Array:
	var out: Array = []
	if not regles.has("genie"):
		return out
	var lab: Dictionary = lvl["terrain"]["labels"]
	for i in terrain.bridges.size():
		var b: Dictionary = terrain.bridges[i]
		if b["intact"]:
			out.append([str(i), "Faire sauter\n%s (15)" % lab[b["route"]]])
	return out


func _blow_bridge(i: int) -> void:
	if phase != Phase.FORTIF or i >= terrain.bridges.size():
		return
	var b: Dictionary = terrain.bridges[i]
	if not b["intact"]:
		return
	if credits < 15:
		ui.show_toast("Pas assez de crédits.")
		return
	credits -= 15
	terrain.set_bridge(b, false)
	var p: Vector2 = b["pos"]
	_explosion(Vector3(p.x, terrain.WATER_Y + 2.0, p.y), 9.0)
	_unlock("genie", true)
	_refresh_top()
	ui.bottom_fortify(credits, lvl["ouvrages"], _bridge_buttons())


func _start_placement(kind: String) -> void:
	if phase != Phase.FORTIF:
		return
	var cost: int = D.OUVRAGES[kind]["cout"]
	if credits < cost:
		ui.show_toast("Pas assez de crédits.")
		return
	if ghost != null:
		ghost.queue_free()
	_select(null)
	ghost = OuvrageScript.new()
	ghost.setup(kind, true)
	add_child(ghost)
	var start: Vector2
	if cam_mode == "carte":
		start = map_focus
	else:
		start = Vector2(cmd.position.x, cmd.position.z) + Vector2(-sin(yaw), -cos(yaw)) * 14.0
	ghost.rotation.y = yaw if cam_mode != "carte" else 0.0
	_place_ghost_at(start)
	ui.show_placement(true)
	ui.show_crosshair(cam_mode == "carte")
	if not overlay_on:
		_toggle_overlay()
	ui.show_toast(D.OUVRAGES[kind]["desc"], 6.0)
	if kind == "art":
		_unlock("observation", true)
	elif kind == "barb" or kind == "rails":
		_unlock("obstacles", true)
	if ghost.is_support() or kind == "dca":
		ui.show_toast(D.OUVRAGES[kind]["desc"] + " Le cercle montre sa zone d'action.", 6.0)


func _move_ghost_to_screen(pos: Vector2) -> void:
	var p = pick_ground(pos)
	if p != null:
		_place_ghost_at(Vector2(p.x, p.z))


func _place_ghost_at(p: Vector2) -> void:
	p.x = clamp(p.x, -terrain.HALF + 14.0, terrain.HALF - 14.0)
	p.y = clamp(p.y, -terrain.HALF + 14.0, terrain.HALF - 14.0)
	var h: float = terrain.height_at(p.x, p.y)
	ghost.position = Vector3(p.x, h - (0.6 if not ghost.is_obstacle() else 0.0), p.y)
	if ghost.is_obstacle():
		ghost.position.y = terrain.walk_height(p.x, p.y)
	ghost.set_ghost_valid(_placement_error() == "")
	ghost_dirty = true


func _rotate_ghost(dir: int) -> void:
	if ghost == null:
		return
	ghost.rotation.y += dir * PI / 8.0
	ghost_dirty = true


func _update_ghost() -> void:
	ghost_dirty = false
	ghost_timer = 0.12
	ghost.update_vis(terrain)
	_refresh_sectors()
	overlay_dirty = true


func _placement_error() -> String:
	if ghost == null:
		return "?"
	var p := Vector2(ghost.position.x, ghost.position.z)
	if not terrain.in_bounds(p.x, p.y):
		return "Hors du secteur."
	var h: float = terrain.height_at(p.x, p.y)
	if not ghost.is_obstacle():
		if h < terrain.WATER_Y + 0.8:
			return "Terrain inondable : impossible de couler le béton ici."
		if terrain.normal_at(p.x, p.y).y < 0.86:
			return "Pente trop forte pour un ouvrage."
		if p.y < float(lvl["terrain"]["front"]):
			return "Trop en avant : l'ennemi est déjà là. Restez en deçà de la ligne de front."
	for o in ouvrages:
		var d: float = Vector2(o.position.x, o.position.z).distance_to(p)
		if d < (8.0 if not (o.is_obstacle() or ghost.is_obstacle()) else 5.0):
			return "Trop près d'un autre ouvrage."
	var vz: float = lvl["terrain"]["village"].y
	if p.y > vz - 25.0 and not ghost.is_obstacle():
		return "Trop en arrière : le village doit rester derrière vos lignes."
	return ""


func _validate_placement() -> void:
	if ghost == null:
		return
	var err := _placement_error()
	if err != "":
		ui.show_toast(err)
		return
	var cost: int = ghost.spec["cout"]
	if credits < cost:
		ui.show_toast("Pas assez de crédits.")
		return
	credits -= cost
	var o = OuvrageScript.new()
	o.setup(ghost.kind)
	add_child(o)
	o.global_transform = ghost.global_transform
	o.update_vis(terrain)
	var num := 1
	for x in ouvrages:
		if x.kind == o.kind:
			num += 1
	o.number = num
	ouvrages.append(o)
	ghost.queue_free()
	ghost = null
	_refresh_sectors()
	ui.show_placement(false)
	ui.show_crosshair(false)
	overlay_dirty = true
	_refresh_top()
	var casemates := 0
	for x in ouvrages:
		if x.kind == "mg" or x.kind == "ac":
			casemates += 1
	if casemates >= 2:
		_unlock("tirs_croises", true)
	var fk: String = {"depot": "munitions", "centrale": "energie", "caserne": "vivres", "dca": "dca", "mines": "mines"}.get(o.kind, "")
	if fk != "":
		_unlock(fk, true)
	_update_logistics()


func _cancel_placement() -> void:
	if ghost:
		ghost.queue_free()
		ghost = null
	_refresh_sectors()
	ui.show_placement(false)
	ui.show_crosshair(false)
	overlay_dirty = true


# ================================================================ champs de tir

func _compute_overlay() -> void:
	overlay_dirty = false
	var n: int = terrain.OV_RES * terrain.OV_RES
	var cnt := PackedByteArray()
	cnt.resize(n)
	var dead := PackedByteArray()
	dead.resize(n)
	var obs := PackedByteArray()
	obs.resize(n)
	var list: Array = []
	var ghost_ok: bool = ghost != null and ghost.vis.size() == n
	var focus = null
	if view_seul and not ghost_ok and selected != null and is_instance_valid(selected) and selected.vis.size() == n:
		focus = selected
	for o in ouvrages:
		if o.detruit or o.vis.size() != n or not o.powered:
			continue
		if view_seul and ghost_ok:
			continue
		if focus == null or o == focus:
			list.append(o)
	if ghost_ok:
		list.append(ghost)
	var fog := regles.has("brouillard")
	for o in list:
		if o.kind != "obs":
			continue
		var v: PackedByteArray = o.vis
		for i in n:
			if v[i] == 2:
				obs[i] = 1
	var res: int = terrain.OV_RES
	var ocell: float = terrain.SIZE / res
	var ang1 := PackedFloat32Array()
	ang1.resize(n)
	var min_sep := deg_to_rad(50.0)
	for o in list:
		if not (o.kind == "mg" or o.kind == "ac"):
			continue
		var v: PackedByteArray = o.vis
		var ox: float = o.position.x
		var oz: float = o.position.z
		for i in n:
			var c := v[i]
			if c == 0:
				continue
			var cx: float = -terrain.HALF + (i % res + 0.5) * ocell
			var cz: float = -terrain.HALF + (i / res + 0.5) * ocell
			if c == 2 and fog and obs[i] == 0:
				if Vector2(cx - ox, cz - oz).length() > 75.0:
					c = 1
			if c == 2:
				var a := atan2(cx - ox, cz - oz)
				if cnt[i] == 0:
					cnt[i] = 1
					ang1[i] = a
				elif cnt[i] == 1 and abs(wrapf(a - ang1[i], -PI, PI)) >= min_sep:
					cnt[i] = 2
			else:
				dead[i] = 1
	var img: Image = terrain.overlay_img
	var green := Color(0.42, 0.78, 0.40, 0.42)
	var gold := Color(1.0, 0.78, 0.2, 0.58)
	var red := Color(0.95, 0.22, 0.15, 0.55)
	var blue := Color(0.35, 0.6, 1.0, 0.22)
	var none := Color(0, 0, 0, 0)
	for j in res:
		for i in res:
			var k := j * res + i
			var col := none
			if cnt[k] >= 2:
				col = gold
			elif cnt[k] == 1:
				col = green
			elif obs[k] == 1:
				col = blue
			elif dead[k] == 1:
				col = red
			img.set_pixel(i, j, col)
	terrain.push_overlay()


## Ravitaillement, courant et casernement selon les distances.
func _update_logistics() -> void:
	var energie := regles.has("energie")
	for o in ouvrages:
		if o.is_obstacle():
			continue
		var was_p: bool = o.powered
		var was_f: bool = o.fed
		o.powered = true
		o.fed = true
		if energie and o.needs_power():
			o.powered = _support_near(o, "centrale")
		if energie and vague >= 2 and o.is_shooter():
			o.fed = _support_near(o, "caserne")
		if was_p != o.powered or was_f != o.fed:
			o.set_label(cam_mode == "carte" or cam_mode == "combat" or overlay_on)
			overlay_dirty = true


func _support_near(o, kind: String) -> bool:
	for x in ouvrages:
		if x.kind == kind and not x.detruit:
			if Vector2(x.position.x - o.position.x, x.position.z - o.position.z).length() <= x.portee:
				return true
	return false


# ================================================================ assaut

func _start_assault() -> void:
	if ghost:
		_cancel_placement()
	var shooters := 0
	for o in ouvrages:
		if o.is_shooter():
			shooters += 1
	if shooters == 0:
		ui.show_toast("Placez au moins un ouvrage armé avant l'assaut.")
		return
	_select(null)
	phase = Phase.ASSAUT
	t_assaut = 0.0
	spawn_queue.clear()
	stats = {"total": 0, "tues": 0, "fuites": 0, "fuites_route": {}, "unseen": {}, "count_route": {},
		"char_fuite": 0, "contact": [], "art_muet": 0.0, "bloques": 0, "vide": {}, "sans_courant": {},
		"epuises": {}, "obus": 0, "obus_cibles": [], "bombes": 0, "avions_abattus": 0, "ponts_retablis": 0,
		"seul": 0, "croise": 0, "mines": 0}
	var groups: Array = N.vague(Campagne.niveau, vague, regles, int(lvl["chars_des"]))
	if epreuves.has("renforts"):
		var extra := int(ceil(groups.size() * 0.3))
		for k in extra:
			var g: Array = groups[k % groups.size()].duplicate()
			g[3] = float(g[3]) + 20.0 + k * 4.0
			groups.append(g)
	var counts := {}
	for g in groups:
		var kind: String = g[0]
		for k in int(g[2]):
			var lat := randf_range(-3.0, 3.0)
			spawn_queue.append([float(g[3]) + k * 7.0, kind, g[1], lat])
			stats["total"] += 1
			counts[kind] = counts.get(kind, 0) + 1
	spawn_queue.sort_custom(func(a, b): return a[0] < b[0])
	contre_dispo = regles.has("contre_attaque")
	art_timer = 10.0
	_update_logistics()
	# épreuves avant la vague
	if epreuves.has("sabotage"):
		var cand: Array = []
		for o in ouvrages:
			if not o.detruit and not o.is_obstacle():
				cand.append(o)
		if not cand.is_empty():
			var o = cand[randi() % cand.size()]
			o.damage(o.hp * 0.5)
			ui.show_toast("Sabotage : %s perd la moitié de son intégrité." % o.label_text(), 4.0)
	if epreuves.has("bombardement"):
		for k in 3:
			var cand2: Array = []
			for o in ouvrages:
				if not o.detruit and not o.is_obstacle():
					cand2.append(o)
			if cand2.is_empty():
				break
			var o = cand2[randi() % cand2.size()]
			var ip: Vector3 = o.position + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
			_shell_at(ip, 45.0, 8.0)
	_refresh_top()
	ui.bottom_assault(contre_dispo)
	ui.set_speed(int(speed_mult))
	ui.set_pause(paused)
	var parts: Array = []
	var noms := {"inf": "section(s) d'infanterie", "char": "char(s)", "assaut": "groupe(s) d'assaut", "genie": "groupe(s) de pontonniers", "avion": "Stuka(s)"}
	for k in ["inf", "char", "assaut", "genie", "avion"]:
		if counts.has(k):
			parts.append("%d %s" % [counts[k], noms[k]])
	ui.show_toast("Vague %d : %s." % [vague + 1, ", ".join(parts)], 6.0)
	for o in ouvrages:
		o.cooldown = randf() * 0.5


var combat_idx := 0
var combat_ref = null
var combat_focus := Vector3.ZERO
var combat_dist := 45.0
var _marker_tex: ImageTexture


func _alive_sorted() -> Array:
	var list: Array = []
	for e in enemies:
		if not e.dead and not e.arrived and is_instance_valid(e):
			list.append(e)
	list.sort_custom(func(a, b): return a.seg > b.seg)
	return list


func _combat_target():
	if combat_ref != null and is_instance_valid(combat_ref) and not combat_ref.dead and not combat_ref.arrived:
		return combat_ref
	var list := _alive_sorted()
	if list.is_empty():
		combat_ref = null
		return null
	combat_ref = list[0]
	return combat_ref


func _next_combat() -> void:
	var list := _alive_sorted()
	if list.is_empty():
		ui.show_toast("Aucun ennemi en vue pour l'instant.")
		return
	combat_idx = (combat_idx + 1) % list.size()
	combat_ref = list[combat_idx]
	if cam_mode != "combat":
		_set_cam("combat")
	ui.show_toast("Vous observez : %s sur %s" % [D.ENNEMIS[combat_ref.kind]["nom"], _route_label(combat_ref.route_name)], 2.5)


func _marker_texture() -> ImageTexture:
	if _marker_tex == null:
		var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in 48:
			var half := int((48 - y) * 0.5)
			for x in range(24 - half, 24 + half):
				var edge := y < 3 or x < 24 - half + 3 or x >= 24 + half - 3
				img.set_pixel(x, y, Color(0.1, 0, 0, 1) if edge else Color(0.95, 0.15, 0.1, 1))
		_marker_tex = ImageTexture.create_from_image(img)
	return _marker_tex


func _spawn(kind: String, route: String, lat: float) -> void:
	var e = EnemyScript.new()
	add_child(e)
	var hpm := 1.25 if epreuves.has("elite") else 1.0
	var spm := 0.85 if epreuves.has("pluie") else 1.0
	e.setup(terrain, kind, route, lat, hpm, spm)
	enemies.append(e)
	if e.is_air():
		e.air_target = _air_target()
		if not stats.has("avion_vu"):
			stats["avion_vu"] = true
			ui.show_toast("Stukas en approche ! Seule la DCA peut les arrêter.", 4.0)
	var sp := Sprite3D.new()
	sp.texture = _marker_texture()
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.fixed_size = true
	sp.pixel_size = 0.0006
	sp.position.y = 9.0 if kind == "char" else (4.0 if kind == "avion" else 8.0)
	sp.name = "Repere"
	e.add_child(sp)
	if cam_mode == "cmd" and enemies.size() == 1 and not ui.popup_visible():
		ui.show_toast("L'ennemi arrive ! Touchez « Voir le combat » pour l'observer.", 4.0)
	stats["count_route"][route] = stats["count_route"].get(route, 0) + 1


func _air_target():
	var cand: Array = []
	for o in ouvrages:
		if o.detruit or o.is_obstacle():
			continue
		cand.append(o)
		if not o.camo:
			cand.append(o) # un ouvrage visible attire davantage les avions
	if cand.is_empty():
		return null
	return cand[randi() % cand.size()]


func _assaut_step(delta: float) -> void:
	t_assaut += delta
	while not spawn_queue.is_empty() and spawn_queue[0][0] <= t_assaut:
		var s: Array = spawn_queue.pop_front()
		_spawn(s[1], s[2], s[3])
	logi_t -= delta
	if logi_t <= 0.0:
		logi_t = 1.0
		_update_logistics()
	var obs_list: Array = []
	var art_list: Array = []
	for o in ouvrages:
		if o.detruit or not o.powered:
			continue
		if o.kind == "obs":
			obs_list.append(o)
		elif o.kind == "art":
			art_list.append(o)
	# mouvements, obstacles, visibilité
	for e in enemies:
		if e.dead or e.arrived or e.gone:
			continue
		if e.is_air():
			var drop = e.fly(delta)
			if drop != null:
				_bomb(drop, e)
			continue
		var idx: int = terrain.vis_index(e.position.x, e.position.z)
		e.seen = false
		for o in ouvrages:
			if (o.kind == "mg" or o.kind == "ac") and o.sees_cell(idx):
				e.seen = true
				break
		if not e.seen and not art_list.is_empty():
			for o in obs_list + art_list:
				if o.sees_cell(idx):
					e.seen = true
					break
		if e.kind == "assaut" and e.assault_target == null:
			var bd := 45.0
			for o in ouvrages:
				if o.detruit or o.is_obstacle():
					continue
				var d: float = Vector2(o.position.x - e.position.x, o.position.z - e.position.z).length()
				if d < bd and terrain.los(e.world_pos(), o.eye()):
					bd = d
					e.assault_target = o
		for o in ouvrages:
			if not o.is_obstacle() or e.obstacles_done.has(o.get_instance_id()):
				continue
			if o.kind == "mines" and o.charges <= 0:
				continue
			var d: float = Vector2(o.position.x - e.position.x, o.position.z - e.position.z).length()
			if d < o.spec["rayon"]:
				e.obstacles_done[o.get_instance_id()] = true
				if o.kind == "barb" and e.is_squad():
					e.block_timer = 7.0
					stats["bloques"] += 1
				elif o.kind == "rails" and e.kind == "char":
					e.block_timer = 11.0
					stats["bloques"] += 1
				elif o.kind == "rails":
					e.block_timer = 1.5
				elif o.kind == "mines":
					o.charges -= 1
					stats["mines"] += 1
					_explosion(e.position + Vector3(0, 1, 0), 4.5)
					e.damage(150.0 if e.kind == "char" else 60.0)
					if e.kind == "char":
						e.block_timer = 4.0
					if o.charges <= 0:
						o.model.visible = false
		var pin := 0.5 if (e.has_meta("pin") and float(e.get_meta("pin")) > t_assaut) else 1.0
		e.advance(delta, pin)
		if e.arrived:
			_on_arrival(e)
	# le génie ennemi rétablit les ponts détruits
	if regles.has("genie"):
		for b in terrain.bridges:
			if b["intact"]:
				continue
			var working := false
			for e in enemies:
				if e.kind == "genie" and not e.dead and not e.arrived:
					if Vector2(e.position.x, e.position.z).distance_to(b["pos"]) < float(b["half"]) + 14.0:
						working = true
						e.block_timer = 0.3
			if working:
				b["rebuild"] = float(b["rebuild"]) + delta
				if b["rebuild"] >= 25.0:
					b["rebuild"] = 0.0
					terrain.set_bridge(b, true)
					stats["ponts_retablis"] += 1
					ui.show_toast("Le génie ennemi a rétabli le passage sur %s !" % _route_label(b["route"]), 4.0)
	# tirs des ouvrages
	var mun := regles.has("munitions")
	for o in ouvrages:
		if o.detruit or not o.is_shooter():
			continue
		if not o.powered:
			stats["sans_courant"][o.label_text()] = true
			continue
		if not o.fed:
			stats["epuises"][o.label_text()] = true
		o.cooldown -= delta
		if mun and o.ammo_max > 0.0:
			if _support_near(o, "depot"):
				o.ammo = minf(o.ammo_max, o.ammo + o.ammo_rate() * delta)
			if o.ammo < 1.0:
				if not stats["vide"].has(o.label_text()):
					stats["vide"][o.label_text()] = true
					ui.show_toast("%s n'a plus de munitions !" % o.label_text(), 3.5)
					o.set_label(true)
				continue
		o.retarget -= delta
		if o.retarget <= 0.0 or o.target == null or not is_instance_valid(o.target) or o.target.dead or o.target.gone:
			o.retarget = 0.4
			o.target = _find_target(o, obs_list)
		if o.target != null and is_instance_valid(o.target) and not o.target.dead:
			o.aim_at(o.target.position, delta)
			if o.cooldown <= 0.0:
				o.cooldown = o.cadence * (1.0 if o.fed else 2.0)
				_fire(o, o.target)
				if mun and o.ammo_max > 0.0:
					o.ammo -= 1.0
	_allies_step(delta)
	# artillerie ennemie réglée depuis la colline
	if regles.has("artillerie") and lvl.has("obs_ennemi"):
		art_timer -= delta
		if art_timer <= 0.0:
			art_timer = 16.0
			_enemy_shell()
	# tirs ennemis
	for e in enemies:
		if e.dead or e.arrived or e.is_air():
			continue
		e.fire_cd -= delta
		if e.fire_cd > 0.0:
			continue
		var spec: Dictionary = D.ENNEMIS[e.kind]
		var period := 3.0 if e.kind == "char" else 1.0
		e.fire_cd = period * randf_range(0.8, 1.2)
		var best = null
		var bd := 1e9
		for o in ouvrages:
			if o.detruit or o.is_obstacle():
				continue
			var d: float = Vector2(o.position.x - e.position.x, o.position.z - e.position.z).length()
			if d < min(spec["portee"], o.detect_range()) and d < bd:
				if terrain.los(e.world_pos(), o.eye()):
					bd = d
					best = o
		if best != null:
			var dmg: float = spec["dmg"] * period
			if bd < 22.0:
				dmg *= 4.0 # assaut au contact : grenades, charges
				if e.kind == "assaut" and bd < 9.0:
					dmg = 12.0 * period # charges explosives, lance-flammes
				if not stats["contact"].has(best.label_text()):
					stats["contact"].append(best.label_text())
			if best.camo:
				dmg *= 0.6
			var was: bool = best.detruit
			best.damage(dmg)
			e.show_flash()
			if e.kind == "char":
				_muzzle(e.world_pos() + Vector3(0, 0.2, 0) - e.global_transform.basis.z * 3.5, 1.0)
				_shell(e.world_pos() - e.global_transform.basis.z * 3.5, best.eye(), 0.0, 110.0, false, Callable())
			else:
				_burst(e.world_pos(), best.eye(), false, 2)
			if best.detruit and not was:
				_on_ouvrage_detruit(best)
				if bd < 22.0:
					_unlock("appui", false)
	# nettoyage
	for e in enemies.duplicate():
		if e.gone:
			enemies.erase(e)
			e.queue_free()
			continue
		if e.dead:
			if not e.has_meta("t_dead"):
				e.set_meta("t_dead", 0.0)
				if e.has_node("Repere"):
					e.get_node("Repere").visible = false
				stats["tues"] += 1
				credits += int(D.ENNEMIS[e.kind]["prime"])
				_refresh_top()
				if e.is_air():
					stats["avions_abattus"] += 1
					_explosion(e.position, 5.0)
				else:
					_record_unseen(e)
				if e.kind == "char":
					_explosion(e.position + Vector3(0, 2, 0), 4.0)
			if e.is_air():
				e.position.y = maxf(terrain.height_at(e.position.x, e.position.z), e.position.y - 30.0 * delta)
				e.rotation.x = lerp(e.rotation.x, -0.9, 0.05)
			var td: float = e.get_meta("t_dead") + delta
			e.set_meta("t_dead", td)
			if td > 6.0:
				enemies.erase(e)
				e.queue_free()
	if spawn_queue.is_empty():
		var alive := 0
		for e in enemies:
			if not e.dead:
				alive += 1
		if alive == 0:
			_end_wave()


func _on_ouvrage_detruit(o) -> void:
	_explosion(o.global_position + Vector3(0, 2, 0), 5.0)
	ui.show_toast("%s détruit(e) !" % o.label_text())
	overlay_dirty = true
	_update_logistics()


func _route_label(r: String) -> String:
	return lvl["terrain"]["labels"].get(r, r)


## Obus : dégâts aux ouvrages proches du point d'impact.
func _shell_at(p: Vector3, dmg: float, radius: float) -> void:
	p.y = terrain.height_at(p.x, p.z)
	_explosion(p + Vector3(0, 1, 0), 7.0)
	for o in ouvrages:
		if o.detruit or o.is_obstacle():
			continue
		var d: float = Vector2(o.position.x - p.x, o.position.z - p.z).length()
		if d < radius:
			var was: bool = o.detruit
			o.damage(dmg * (1.0 - d / radius * 0.5))
			if o.detruit and not was:
				_on_ouvrage_detruit(o)


func _enemy_shell() -> void:
	var cand: Array = []
	for o in ouvrages:
		if o.detruit or o.is_obstacle() or o.camo:
			continue
		if terrain.los(obs_ennemi_pos, o.eye()):
			cand.append(o)
	if cand.is_empty():
		var rp := Vector3(randf_range(-150, 150), 0, float(lvl["terrain"]["front"]) + randf_range(-20, 40))
		_shell_at(rp, 0.0, 1.0)
		return
	var o = cand[randi() % cand.size()]
	stats["obus"] += 1
	if not stats["obus_cibles"].has(o.label_text()):
		stats["obus_cibles"].append(o.label_text())
	if stats["obus"] == 1:
		ui.show_toast("L'artillerie ennemie frappe %s, repéré depuis la colline. Camouflez-le !" % o.label_text(), 4.5)
	_shell_at(o.position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), 60.0, 9.0)


func _bomb(p: Vector3, e) -> void:
	e.bomb_done = true
	var ip := Vector3(p.x + randf_range(-3, 3), 0, p.z + randf_range(-3, 3))
	ip.y = terrain.height_at(ip.x, ip.z)
	_explosion(ip + Vector3(0, 1, 0), 9.0)
	for o in ouvrages:
		if o.detruit or o.is_obstacle():
			continue
		var d: float = Vector2(o.position.x - ip.x, o.position.z - ip.z).length()
		if d < 10.0:
			var was: bool = o.detruit
			o.damage(110.0 * (1.0 - d / 20.0))
			stats["bombes"] += 1
			if o.detruit and not was:
				_on_ouvrage_detruit(o)
	_unlock("dca", false)


## Contre-attaque : deux chars B1 bis partent du village vers l'ennemi le plus avancé.
func _launch_contre() -> void:
	if not contre_dispo or phase != Phase.ASSAUT:
		ui.show_toast("Contre-attaque déjà engagée pour cette vague.")
		return
	var vz: Vector2 = lvl["terrain"]["village"]
	var best = null
	var bd := 1e9
	for e in enemies:
		if e.dead or e.arrived or e.is_air():
			continue
		var d: float = Vector2(e.position.x, e.position.z).distance_to(vz)
		if d < bd:
			bd = d
			best = e
	if best == null:
		ui.show_toast("Aucun ennemi au sol pour l'instant.")
		return
	contre_dispo = false
	ui.bottom_assault(false)
	ui.set_speed(int(speed_mult))
	ui.set_pause(paused)
	var tgt := Vector2(best.position.x, best.position.z)
	for k in 2:
		var a = EnemyScript.new()
		add_child(a)
		var from := vz + Vector2(-6.0 + k * 12.0, -18.0)
		a.setup_ally(terrain, from, tgt + Vector2(-5.0 + k * 10.0, 6.0))
		a.set_meta("t", 35.0)
		a.set_meta("cd", 0.0)
		allies.append(a)
	_unlock("contre_attaque", false)
	ui.show_toast("Les chars B1 bis contre-attaquent vers %s !" % _route_label(best.route_name), 4.0)


func _allies_step(delta: float) -> void:
	for a in allies.duplicate():
		var t: float = a.get_meta("t") - delta
		a.set_meta("t", t)
		var cd: float = a.get_meta("cd") - delta
		var near = null
		var nd := 1e9
		for e in enemies:
			if e.dead or e.arrived or e.is_air():
				continue
			var d: float = a.position.distance_to(e.position)
			if d < nd:
				nd = d
				near = e
		if near != null and nd < 120.0 and fmod(t, 2.0) < delta:
			a.path = PackedVector2Array([Vector2(a.position.x, a.position.z), Vector2(near.position.x, near.position.z)])
			a.seg = 0
			a.arrived = false
		if near == null or nd > 25.0:
			a.advance(delta, 1.0)
		if near != null and nd < 60.0 and cd <= 0.0:
			cd = 1.5
			near.damage(90.0 if near.kind == "char" else 70.0)
			a.show_flash()
			_muzzle(a.world_pos() - a.global_transform.basis.z * 3.0, 1.0)
			_shell(a.world_pos() - a.global_transform.basis.z * 3.0, near.world_pos(), 0.0, 110.0, true, Callable())
			if near.kind == "char" and not near.dead:
				a.hp -= 40.0
		a.set_meta("cd", cd)
		if t <= 0.0 or a.hp <= 0.0:
			if a.hp <= 0.0:
				_explosion(a.position + Vector3(0, 2, 0), 5.0)
			allies.erase(a)
			a.queue_free()


func _record_unseen(e) -> void:
	var u: Dictionary = stats["unseen"]
	if not u.has(e.route_name):
		u[e.route_name] = [0.0, 0]
	u[e.route_name][0] += e.unseen_dist
	u[e.route_name][1] += 1


func _on_arrival(e) -> void:
	fuites += 1
	stats["fuites"] += 1
	stats["fuites_route"][e.route_name] = stats["fuites_route"].get(e.route_name, 0) + 1
	if e.kind == "char":
		stats["char_fuite"] += 1
	_record_unseen(e)
	enemies.erase(e)
	e.queue_free()
	_refresh_top()
	ui.show_toast("Percée par %s ! (%d/%d)" % [_route_label(e.route_name), fuites, D.FUITES_MAX])
	if fuites >= D.FUITES_MAX:
		_defeat()


func _find_target(o, obs_list: Array):
	var best = null
	var bs := 1e9
	var muet := false
	var rmult := 0.85 if epreuves.has("pluie") else 1.0
	var nuit := epreuves.has("nuit")
	var fog := regles.has("brouillard")
	for e in enemies:
		if e.dead or e.arrived or e.gone:
			continue
		var p: Vector3 = e.position
		var d: float = Vector2(p.x - o.position.x, p.z - o.position.z).length()
		if e.is_air():
			if o.kind == "dca" and d <= o.portee:
				if d < bs:
					bs = d
					best = e
			elif o.kind == "mg" and d < 110.0 and best == null:
				best = e
				bs = 5000.0
			continue
		if o.kind == "dca":
			continue
		if d > o.portee * rmult or d < o.spec["min"]:
			continue
		var idx: int = terrain.vis_index(p.x, p.z)
		var by_obs := false
		for ob in obs_list:
			if ob.sees_cell(idx):
				by_obs = true
				break
		var ok: bool = o.sees_cell(idx)
		if ok and not by_obs:
			if fog and d > 75.0:
				ok = false
			if nuit and d > o.portee * 0.65:
				ok = false
		if not ok and o.kind == "art":
			ok = by_obs
			if not ok:
				muet = true
		if not ok:
			continue
		var score := d
		if o.kind == "mg" and e.kind == "char":
			score += 1000.0
		if o.kind == "ac" and e.kind != "char":
			score += 1000.0
		if e.kind == "assaut" and e.assault_target != null:
			score -= 60.0
		if score < bs:
			bs = score
			best = e
	if muet and best == null:
		stats["art_muet"] += 0.4
	return best


func _fire(o, e) -> void:
	o.tirs += 1
	var tp: Vector3 = e.world_pos() + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	if e.is_air():
		if o.kind == "dca":
			_burst(o.eye() + Vector3(0, 1.0, 0), tp, true, 2, 0.12)
			if randf() < 0.55:
				_explosion(tp + Vector3(randf_range(-2, 2), randf_range(-2, 2), 0), 1.2)
				e.damage(o.spec["dmg_air"])
		else:
			_burst(o.eye(), tp, true, 1)
			if randf() < 0.3:
				e.damage(0.6)
		if not e.dead and e.air_state == "pique" and not e.bomb_done and e.hp < e.hp_max * 0.5:
			e.air_state = "degage"
			_bomb(e.position + Vector3(randf_range(-25, 25), 0, randf_range(-25, 25)), e)
		return
	var mult := 1.0
	var pinned := false
	if e.is_squad() and regles.has("feu_croise"):
		var to_e: Vector3 = e.position - o.position
		var ang := atan2(to_e.x, to_e.z)
		e.hit_by[o.get_instance_id()] = [t_assaut, ang]
		var croise := false
		for k in e.hit_by:
			if k == o.get_instance_id():
				continue
			var h: Array = e.hit_by[k]
			if t_assaut - float(h[0]) < 1.5 and abs(wrapf(float(h[1]) - ang, -PI, PI)) >= deg_to_rad(50.0):
				croise = true
				break
		if croise:
			mult = 1.4
			stats["croise"] += 1
			e.set_meta("cross_t", t_assaut)
		else:
			# feu d'une seule direction : l'ennemi est cloué au sol dans son trou d'obus,
			# il ralentit mais ne peut pas être achevé
			mult = 0.6
			stats["seul"] += 1
			e.set_meta("pin", t_assaut + 1.2)
			pinned = true
	match o.kind:
		"mg":
			_burst(o.global_position + Vector3(0, 1.85, 0) - o.global_transform.basis.z * 3.2, tp, true, 3)
			var dm: float = o.spec["dmg_char"] if e.kind == "char" else o.spec["dmg_inf"]
			if Campagne.a("reibel"):
				dm *= 1.25
			_hit(e, dm * mult, pinned)
		"ac":
			var mz: Vector3 = o.global_position + Vector3(0, 1.2, 0) - o.global_transform.basis.z * 5.4
			_muzzle(mz, 1.2)
			_shell(mz, tp, 0.0, 130.0, true, Callable())
			var dm2: float = o.spec["dmg_char"] if e.kind == "char" else o.spec["dmg_inf"]
			if Campagne.a("canon47"):
				dm2 *= 1.25
			_hit(e, dm2 * mult, pinned)
		"art":
			var impact: Vector3 = e.position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
			impact.y = terrain.height_at(impact.x, impact.z)
			var mz2: Vector3 = o.global_position + Vector3(0, 2.4, 0)
			if o.turret:
				mz2 = o.turret.global_position + Vector3(0, 0.6, 0) - o.turret.global_transform.basis.z * 5.0
			_muzzle(mz2, 2.2)
			_shell(mz2, impact + Vector3(0, 0.5, 0), 40.0, 150.0, true, _art_hit.bind(o, e, impact, mult))


func _tracer(a: Vector3, b: Vector3, m: Material, ttl: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 1.0)
	mi.mesh = bm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var l := a.distance_to(b)
	mi.global_position = (a + b) * 0.5
	if l > 0.1:
		mi.look_at(b, Vector3.UP if abs((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	mi.scale = Vector3(1, 1, l)
	fx.append([mi, ttl, ttl, "tracer"])


func _explosion(p: Vector3, size: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = sphere_unit
	var m := boom_mat.duplicate()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = p
	mi.scale = Vector3.ONE * size * 0.2
	fx.append([mi, 0.6, 0.6, "boom", size])
	# gerbe de terre
	var part := CPUParticles3D.new()
	part.one_shot = true
	part.amount = 14
	part.lifetime = 1.0
	part.explosiveness = 0.95
	part.direction = Vector3.UP
	part.spread = 35.0
	part.initial_velocity_min = size * 2.0
	part.initial_velocity_max = size * 3.5
	part.gravity = Vector3(0, -18, 0)
	part.scale_amount_min = size * 0.12
	part.scale_amount_max = size * 0.25
	var pm := BoxMesh.new()
	pm.size = Vector3.ONE
	part.mesh = pm
	part.material_override = Terrain_mat_dirt()
	add_child(part)
	part.global_position = p
	part.emitting = true
	fx.append([part, 1.6, 1.6, "part"])


var _dirt_mat: StandardMaterial3D


func Terrain_mat_dirt() -> StandardMaterial3D:
	if _dirt_mat == null:
		_dirt_mat = StandardMaterial3D.new()
		_dirt_mat.albedo_color = Color(0.28, 0.22, 0.16)
	return _dirt_mat


## Dégâts d'un tir direct ; sous la règle des tirs croisés, un ennemi pris d'une seule
## direction ne descend pas sous son plancher (il reste cloué au sol, vivant).
func _hit(e, amount: float, capped: bool) -> void:
	if capped:
		amount = minf(amount, maxf(0.0, e.hp - e.hp_max * 0.35))
	e.damage(amount)


func _art_hit(o, e, impact: Vector3, mult: float) -> void:
	for x in enemies:
		if x.dead or x.is_air():
			continue
		var d: float = x.position.distance_to(impact)
		if d < o.spec["aoe"]:
			var dmg: float = o.spec["dmg"] * (1.0 - d / o.spec["aoe"] * 0.5)
			if x.kind == "char":
				dmg *= 0.6
			x.damage(dmg * (mult if x == e else 1.0))


# ---------------------------------------------------------------- effets de tir
# Mitrailleuse : rafale de balles traçantes fines et rapides, petites gerbes de poussière.
# Canon / obus : projectile lumineux plus lent, traînée de fumée, explosion et fumée à l'impact.

var _bullet_mesh: BoxMesh
var _shell_mesh: SphereMesh
var _puff_mesh: SphereMesh
var _bullet_fr: StandardMaterial3D
var _bullet_de: StandardMaterial3D
var _shell_mat: StandardMaterial3D


func _fx_res() -> void:
	if _bullet_mesh != null:
		return
	_bullet_mesh = BoxMesh.new()
	_bullet_mesh.size = Vector3(0.13, 0.13, 3.6)
	_shell_mesh = SphereMesh.new()
	_shell_mesh.radius = 0.45
	_shell_mesh.height = 0.9
	_shell_mesh.radial_segments = 8
	_shell_mesh.rings = 4
	_puff_mesh = SphereMesh.new()
	_puff_mesh.radius = 1.0
	_puff_mesh.height = 2.0
	_puff_mesh.radial_segments = 8
	_puff_mesh.rings = 4
	_bullet_fr = _fx_mat(Color(1.0, 0.92, 0.45))
	_bullet_de = _fx_mat(Color(1.0, 0.35, 0.25))
	_shell_mat = _fx_mat(Color(1.0, 0.55, 0.15))


func _burst(a: Vector3, b: Vector3, french: bool, n: int, gap := 0.06) -> void:
	_fx_res()
	var dist_ab := a.distance_to(b)
	var dur: float = clamp(dist_ab / 300.0, 0.06, 0.6)
	for k in n:
		var mi := MeshInstance3D.new()
		mi.mesh = _bullet_mesh
		mi.material_override = _bullet_fr if french else _bullet_de
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		var jitter := Vector3(randf_range(-0.8, 0.8), randf_range(-0.3, 0.5), randf_range(-0.8, 0.8))
		fx.append([mi, dur + k * gap, dur + k * gap, "bullet", a, b + jitter, k * gap, dur])


func _shell(a: Vector3, b: Vector3, arc: float, speed: float, french: bool, cb: Callable) -> void:
	_fx_res()
	var mi := MeshInstance3D.new()
	mi.mesh = _shell_mesh
	mi.material_override = _shell_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = a
	var dur: float = clamp(a.distance_to(b) / speed, 0.08, 2.5)
	fx.append([mi, dur, dur, "shell", a, b, arc, cb, 0.0])


func _muzzle(p: Vector3, size: float) -> void:
	_fx_res()
	var mi := MeshInstance3D.new()
	mi.mesh = sphere_unit
	mi.material_override = boom_mat.duplicate()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = p
	fx.append([mi, 0.12, 0.12, "boom", size * 0.8])
	_puff(p, size * 1.2, 1.6, 0.55)


func _puff(p: Vector3, size: float, ttl: float, grey: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _puff_mesh
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(grey, grey, grey * 0.95, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = p
	mi.scale = Vector3.ONE * size * 0.3
	fx.append([mi, ttl, ttl, "puff", size])


func _dust(p: Vector3) -> void:
	_puff(p, 0.8, 0.5, 0.45)


func _update_fx(delta: float) -> void:
	for f in fx.duplicate():
		f[1] -= delta
		var node: Node3D = f[0]
		if f[1] <= 0.0:
			fx.erase(f)
			node.queue_free()
			continue
		if f[3] == "bullet":
			var el: float = f[2] - f[1]
			var t0: float = f[6]
			if el < t0:
				continue
			var u: float = clamp((el - t0) / f[7], 0.0, 1.0)
			var a: Vector3 = f[4]
			var b: Vector3 = f[5]
			node.visible = true
			node.global_position = a.lerp(b, u)
			if a.distance_to(b) > 0.5:
				var dn := (b - a).normalized()
				node.basis = Basis.looking_at(dn, Vector3.UP if abs(dn.y) < 0.99 else Vector3.RIGHT)
			if f[1] - delta <= 0.0 and randf() < 0.5:
				_dust(b)
			continue
		if f[3] == "shell":
			var u2: float = 1.0 - f[1] / f[2]
			var a2: Vector3 = f[4]
			var b2: Vector3 = f[5]
			var p2: Vector3 = a2.lerp(b2, u2) + Vector3(0, float(f[6]) * 4.0 * u2 * (1.0 - u2), 0)
			node.global_position = p2
			f[8] = float(f[8]) - delta
			if f[8] <= 0.0:
				f[8] = 0.035
				_puff(p2, 0.9, 0.9, 0.7)
			if f[1] - delta <= 0.0:
				_explosion(b2, 3.0 if f[6] == 0.0 else 6.0)
				_puff(b2 + Vector3(0, 1.5, 0), 4.0, 2.5, 0.3)
				var cb: Callable = f[7]
				if cb.is_valid():
					cb.call()
			continue
		if f[3] == "puff":
			var t3: float = 1.0 - f[1] / f[2]
			node.scale = Vector3.ONE * f[4] * (0.3 + t3 * 0.9)
			node.position.y += delta * 1.2
			var m3: StandardMaterial3D = node.material_override
			m3.albedo_color.a = 0.6 * (1.0 - t3)
			continue
		if f[3] == "boom":
			var t: float = 1.0 - f[1] / f[2]
			node.scale = Vector3.ONE * f[4] * (0.2 + t * 0.8)
			var m: StandardMaterial3D = node.material_override
			m.albedo_color = Color(1.0, 0.6 - t * 0.4, 0.2 - t * 0.15, 1.0 - t)


# ================================================================ bilans

func _end_wave() -> void:
	if cam_mode == "combat" or cam_mode == "ouvrage":
		_set_cam("cmd")
	phase = Phase.BILAN
	_refresh_top()
	_set_pause(false)
	ui.clear_bottom()
	for a in allies:
		a.queue_free()
	allies.clear()
	var txt := "Ennemis arrêtés : [b]%d / %d[/b]   -   percées : [b]%d[/b] (total %d/%d)\n\n" % [stats["tues"], stats["total"], stats["fuites"], fuites, D.FUITES_MAX]
	var conseils: Array = []
	var u: Dictionary = stats["unseen"]
	var rc: Dictionary = lvl["terrain"]["routes"]
	for r in u:
		var moy: float = u[r][0] / max(u[r][1], 1)
		var f: int = stats["fuites_route"].get(r, 0)
		if moy > 120.0 or f > 0:
			var c := "Sur [b]%s[/b], l'ennemi a progressé en moyenne [b]%d m sans être vu[/b] par vos armes" % [_route_label(r), moy]
			c += (" (%d percée(s))." % f) if f > 0 else "."
			if (rc.get(r, []) as Array).has("ravin"):
				c += " Le ravin est un angle mort : prenez-le de flanc depuis ses bords, ou guidez la tourelle avec un observatoire."
			elif r == "route":
				c += " Placez un canon antichar face à l'axe et un obstacle battu par le feu."
			else:
				c += " Battez sa sortie à découvert, là où il quitte le couvert."
			conseils.append(c)
	if stats["char_fuite"] > 0:
		conseils.append("Des chars sont passés : seuls les canons antichars, l'artillerie et les mines les arrêtent.")
	if stats["art_muet"] > 4.0:
		conseils.append("Votre tourelle de 75 avait des cibles à portée mais ne les voyait pas : il lui faut un observatoire bien placé.")
		_unlock("observation", false)
	if not stats["contact"].is_empty():
		conseils.append("Attaqué(s) au contact : %s. Aucun voisin ne battait ses abords : pensez à l'appui mutuel." % ", ".join(stats["contact"]))
		_unlock("appui", false)
	if regles.has("feu_croise") and stats["seul"] > stats["croise"] * 2:
		conseils.append("La plupart de vos tirs venaient d'une seule direction (l'ennemi n'était que cloué au sol). Entasser des ouvrages côte à côte ne sert à rien : placez-les de part et d'autre de l'axe, pour que leurs tirs se croisent à au moins 50°.")
	if not stats["vide"].is_empty():
		conseils.append("À court de munitions : %s. Un dépôt à moins de 120 m les aurait ravitaillés." % ", ".join(stats["vide"].keys()))
	if not stats["sans_courant"].is_empty():
		conseils.append("Sans courant : %s. Placez une usine électrique à moins de 170 m." % ", ".join(stats["sans_courant"].keys()))
	if not stats["epuises"].is_empty():
		conseils.append("Garnison épuisée (tir deux fois moins rapide) : %s. Un casernement à moins de 170 m la nourrit." % ", ".join(stats["epuises"].keys()))
	if stats["obus"] > 0:
		conseils.append("L'artillerie ennemie a frappé %d fois (%s) : ces ouvrages étaient vus depuis la tour d'observation. Camouflez-les ou abritez-les derrière le relief." % [stats["obus"], ", ".join(stats["obus_cibles"])])
	if stats["bombes"] > 0:
		conseils.append("Des bombes ont touché vos ouvrages %d fois. Placez de la DCA près de ce qu'elle doit protéger." % stats["bombes"])
	if stats["ponts_retablis"] > 0:
		conseils.append("Le génie ennemi a rétabli %d pont(s). Abattez les pontonniers sur la berge : battez les têtes de pont." % stats["ponts_retablis"])
	if regles.has("contre_attaque") and contre_dispo and stats["fuites"] > 0:
		conseils.append("Vous n'avez pas lancé la contre-attaque alors que l'ennemi perçait. Elle est là pour ça.")
	if conseils.is_empty():
		conseils.append("Dispositif solide : l'ennemi a été vu et battu sur tout son parcours. Bravo, mon commandant.")
	txt += "[b]Retour d'expérience :[/b]\n- " + "\n- ".join(conseils)
	if vague + 1 < N.NB_VAGUES:
		var renf := 20 + (10 if Campagne.a("intendance") else 0)
		if epreuves.has("penurie"):
			renf = int(renf / 2)
		credits += renf
		txt += "\n\nRenforts : [b]+%d crédits[/b]." % renf
		ui.show_popup("Vague %d/%d repoussée" % [vague + 1, N.NB_VAGUES], txt, "Renforcer le secteur", "next")
	else:
		var nb := 1 + (1 if fuites <= 2 else 0) + (1 if fuites == 0 else 0)
		var avant: int = Campagne.etoiles[Campagne.niveau]
		Campagne.gagner(Campagne.niveau, nb)
		var grade := "Secteur tenu de justesse."
		if fuites == 0:
			grade = "Citation à l'ordre de l'armée : aucune percée !"
		elif fuites <= 2:
			grade = "Secteur tenu. Belle défense."
		txt += "\n\n[b]%s[/b]  %s" % [grade, "★".repeat(nb) + "☆".repeat(3 - nb)]
		if nb > avant:
			txt += "\n+%d étoile(s) à dépenser dans l'arsenal de modernisation." % (nb - avant)
		phase = Phase.FIN
		if Campagne.niveau + 1 < N.NIVEAUX.size():
			txt += "\n\nSecteur suivant débloqué : [b]%s[/b] (%s)." % [N.NIVEAUX[Campagne.niveau + 1]["nom"], N.NIVEAUX[Campagne.niveau + 1]["notion"]]
			ui.show_popup("Victoire : %s a tenu" % lvl["nom"], txt, "Secteur suivant", "suivant")
		else:
			txt += "\n\n[b]La campagne est terminée. Vous avez tenu la ligne.[/b]"
			ui.show_popup("Victoire finale", txt, "Campagne", "campagne")
	_refresh_top()


func _after_debrief() -> void:
	vague += 1
	for e in enemies:
		e.queue_free()
	enemies.clear()
	# réparation partielle et ravitaillement
	var mun := regles.has("munitions")
	for o in ouvrages:
		if not o.detruit and not o.is_obstacle():
			o.hp = min(o.hp_max, o.hp + o.hp_max * 0.5)
			o._update_bar()
		if o.ammo_max > 0.0:
			if not mun or _support_near(o, "depot"):
				o.ammo = o.ammo_max
			else:
				o.ammo = minf(o.ammo_max, o.ammo + o.ammo_max * 0.25)
	_start_fortify()


func _defeat() -> void:
	phase = Phase.FIN
	ui.clear_bottom()
	var txt := "L'ennemi a percé %d fois : le village est tombé.\n\nNotion de ce secteur : [b]%s[/b]. Relisez votre carnet, puis observez aux jumelles et avec les champs de tir où l'ennemi passait sans être vu." % [fuites, lvl["notion"]]
	ui.show_popup("Le secteur est percé", txt, "Recommencer le secteur", "rejouer")
	_refresh_top()


# ================================================================ outil de capture (tests)

var _shot_path := ""
var _shot_frames := 0


func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_path = a.substr(7)
		if a.begins_with("--niveau="):
			Campagne.niveau = int(a.substr(9))


func _auto_place() -> void:
	credits = 2000
	var front: float = lvl["terrain"]["front"]
	var vz: float = lvl["terrain"]["village"].y
	var zline: float = clamp(front + 70.0, front + 20.0, vz - 60.0)
	var plan: Array = []
	for r in ["route", "chemin", "champ"]:
		var pts: PackedVector2Array = terrain.routes[r]
		var best := pts[0]
		for k in range(pts.size() - 1):
			for t in 10:
				var q := pts[k].lerp(pts[k + 1], t / 10.0)
				if abs(q.y - zline) < abs(best.y - zline):
					best = q
		var mode := "std"
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--place="):
				mode = a.substr(8)
		if mode == "stack":
			for dx in [-16.0, -8.0, 0.0, 8.0, 16.0]:
				plan.append(["mg", best + Vector2(dx, 25), 0.0])
		elif mode == "cross":
			for sx in [-1.0, 1.0]:
				var pos := best + Vector2(sx * 45.0, 25.0)
				var aim := best + Vector2(0, -40) - pos
				plan.append(["mg", pos, atan2(-aim.x, -aim.y)])
				plan.append(["mg", pos + Vector2(0, 12), atan2(-aim.x, -aim.y)])
		else:
			plan.append(["mg", best + Vector2(22, 8), 0.3])
			plan.append(["mg", best + Vector2(-22, 8), -0.3])
		plan.append(["ac", best + Vector2(0, 30), 0.0])
		plan.append(["barb", best + Vector2(0, -15), 0.0])
		plan.append(["mines", best + Vector2(0, -30), 0.0])
	var c := Vector2(0, zline + 45.0)
	plan.append(["art", c, 0.0])
	plan.append(["obs", Vector2(-30, zline + 10.0), 0.0])
	plan.append(["depot", c + Vector2(40, 0), 0.0])
	plan.append(["centrale", c + Vector2(-40, 0), 0.0])
	plan.append(["caserne", c + Vector2(0, 25), 0.0])
	plan.append(["dca", c + Vector2(70, -10), 0.0])
	plan.append(["dca", c + Vector2(-70, -10), 0.0])
	for spec in plan:
		if not lvl["ouvrages"].has(spec[0]):
			continue
		_start_placement(spec[0])
		if ghost == null:
			continue
		ghost.rotation.y = spec[2]
		var placed := false
		for tries in 12:
			_place_ghost_at(spec[1] + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * tries * 4.0)
			if _placement_error() == "":
				placed = true
				break
		if placed:
			_update_ghost()
			_validate_placement()
		else:
			_cancel_placement()
		ui.popup_center.visible = false
	for o in ouvrages:
		if not o.is_obstacle():
			o.set_camo(true)
	if regles.has("feu_croise"):
		credits = 0


func _debug_setup(scenario: String) -> void:
	match scenario:
		"camp":
			ui.show_campagne()
		"vueo", "vuea":
			_debug_setup("niv3d")
			vague = 3
			_start_assault()
			for k in 500:
				_assaut_step(1.0 / 15.0)
			if overlay_on:
				_toggle_overlay()
			for o in ouvrages:
				if o.kind == ("mg" if scenario == "vueo" else "art") and o.target != null:
					view_ouv = o
			if view_ouv == null:
				_next_view_ouvrage()
			else:
				_set_cam("ouvrage")
				ui.set_view_frame(view_ouv.kind)
		"pause":
			_debug_setup("niv3d")
			_start_assault()
			for k in 300:
				_assaut_step(1.0 / 15.0)
			_set_pause(true)
		"vitrine", "tirs":
			_start_game()
			ui.popup_center.visible = false
			_start_fortify()
			ui.popup_center.visible = false
			credits = 999
			var base := Vector2(-40, 100)
			for spec in [["mg", Vector2(0, 0), 0.5], ["ac", Vector2(18, -4), 0.2], ["art", Vector2(-20, 6), 0.0], ["obs", Vector2(-6, 20), 0.0]]:
				_start_placement(spec[0])
				ghost.rotation.y = spec[2]
				_place_ghost_at(base + spec[1])
				_update_ghost()
				_validate_placement()
				ui.popup_center.visible = false
			if overlay_on:
				_toggle_overlay()
			var pz = EnemyScript.new()
			add_child(pz)
			pz.setup(terrain, "char", "route", 0.0)
			pz.position = Vector3(base.x + 8, 0, base.y - 22)
			pz.position.y = terrain.walk_height(pz.position.x, pz.position.z)
			pz.rotation.y = 2.4
			var b1 = EnemyScript.new()
			add_child(b1)
			b1.setup_ally(terrain, base + Vector2(-14, -20), base)
			b1.position.y = terrain.walk_height(b1.position.x, b1.position.z)
			b1.rotation.y = -0.6
			cmd.position = Vector3(base.x + 2, 0, base.y + 6)
			cmd.snap()
			cmd.visible = false
			yaw = 0.25
			pitch = -0.3
			dist = 16.0
			if scenario == "tirs":
				cmd.position = Vector3(base.x + 16, 0, base.y - 8)
				cmd.snap()
				yaw = PI * 0.5
				pitch = -0.18
				dist = 12.0
				_demo_tirs = [pz]
				_demo_t = 1.25
				for o in ouvrages:
					o.cooldown = {"ac": 1.3, "art": 1.0}.get(o.kind, 0.0)
		"air", "contre":
			_debug_setup("niv3d")
			vague = 5
			_start_assault()
			for k in (520 if scenario == "contre" else 150):
				if scenario == "contre" and k == 300:
					_launch_contre()
				_assaut_step(1.0 / 15.0)
			var tgt = null
			if scenario == "air":
				for e in enemies:
					if e.is_air() and not e.dead:
						tgt = e
						break
			else:
				tgt = allies[0] if not allies.is_empty() else null
			if tgt != null:
				combat_ref = tgt
				_set_cam("combat")
				combat_dist = 30.0
				if overlay_on:
					_toggle_overlay()
		"arsenal":
			Campagne.points = 3
			ui.show_arsenal()
		"intro":
			_start_game()
		"niv", "niv3d":
			_start_game()
			ui.popup_center.visible = false
			_start_fortify()
			ui.popup_center.visible = false
			_auto_place()
			if scenario == "niv":
				_set_cam("carte")
				map_focus = Vector2(0, 0)
				map_height = 330.0
			else:
				cmd.position = Vector3(lvl["start"].x, 0, lvl["start"].y)
				cmd.snap()
				pitch = -0.25
				dist = 30.0
		"sim":
			_start_game()
			ui.popup_center.visible = false
			_start_fortify()
			_auto_place()
			var res: Array = []
			for w in N.NB_VAGUES:
				ui.popup_center.visible = false
				_start_assault()
				var k := 0
				while phase == Phase.ASSAUT and k < 40000:
					if contre_dispo and t_assaut > 30.0:
						_launch_contre()
					_assaut_step(1.0 / 15.0)
					_update_fx(1.0 / 15.0)
					k += 1
				res.append("v%d:%d/%d f%d" % [w + 1, stats.get("tues", 0), stats.get("total", 0), stats.get("fuites", 0)])
				if phase == Phase.FIN:
					break
				_after_debrief()
			var alive := 0
			for o in ouvrages:
				if not o.detruit and not o.is_obstacle():
					alive += 1
			print("SIM niveau=", Campagne.niveau, " ", " ".join(res), " fuites=", fuites, " ouvrages=", alive, "/", ouvrages.size(), " ep=", epreuves, " stats=", stats)
		"reco":
			_start_game()
			ui.popup_center.visible = false
			_on_action("goto", "")
			for k in 60:
				_keyboard(0.1)
		"jum":
			_start_game()
			ui.popup_center.visible = false
			cmd.position = Vector3(-10, 0, 40)
			cmd.snap()
			_set_cam("jum")
		"fortif", "carte", "assaut":
			_start_game()
			ui.popup_center.visible = false
			_start_fortify()
			ui.popup_center.visible = false
			credits = 400
			for spec in [["mg", Vector2(-20, 22), 0.3], ["ac", Vector2(18, 20), -0.2], ["mg", Vector2(80, 28), -0.9], ["obs", Vector2(-150, 95), 0.0], ["art", Vector2(-40, 70), 0.0], ["rails", Vector2(9, -40), 0.0]]:
				_start_placement(spec[0])
				ghost.rotation.y = spec[2]
				_place_ghost_at(spec[1])
				_update_ghost()
				_validate_placement()
				ui.popup_center.visible = false
			if scenario == "carte":
				_set_cam("carte")
				_start_placement("mg")
				_place_ghost_at(Vector2(125, 40))
				ghost.rotation.y = 1.2
				_update_ghost()
				ui.popup_center.visible = false
			if scenario == "assaut":
				vague = 2
				_start_assault()
				speed_mult = 1.0
				cmd.position = Vector3(5, 0, 30)
				cmd.snap()
				yaw = 0.2
				pitch = -0.5
				dist = 30.0
		"portrait", "portrait2":
			_start_game()
			ui.popup_center.visible = false
			ui.set_guide("")
			cmd.position = Vector3(-60, 0, 110)
			cmd.snap()
			cmd.rotation.y = PI + 0.5
			yaw = 0.75
			pitch = -0.1
			dist = 3.0
			phase = Phase.FIN
			var e = EnemyScript.new()
			add_child(e)
			e.setup(terrain, "inf", "route", 0.0)
			e.position = cmd.position + Vector3(-0.48, 0, -0.88) * 7.0 + Vector3(-1.5, 0, 0.8)
			e.position.y = terrain.walk_height(e.position.x, e.position.z)
			e.rotation.y = PI + 0.5
			for k in 6:
				e.soldiers[k].animate(k * 1.3, 1.0)
			cmd.body.animate(1.2, 1.0)
			if scenario == "portrait2":
				cmd.position = e.position + Vector3(-1, 0, 3)
				cmd.snap()
				yaw = 0.2
				pitch = -0.08
				dist = 6.5
				cmd.visible = false
		"bilan":
			_debug_setup("assaut")
			var k := 0
			while phase == Phase.ASSAUT and k < 20000:
				_assaut_step(1.0 / 20.0)
				k += 1
		"combat":
			_debug_setup("assaut")
			for k in 700:
				_assaut_step(1.0 / 30.0)
			_set_cam("combat")
			cam.global_position = combat_focus + Vector3(0, 40, 40)
		"seul":
			_debug_setup("carte")
			_on_action("view", "")
		"secteurs", "focus":
			_debug_setup("fortif")
			_set_cam("carte")
			map_focus = Vector2(0, 30)
			map_height = 230.0
			if scenario == "focus":
				_select(ouvrages[0])
		"guide":
			_start_game()
			ui.popup_center.visible = false
			yaw = 1.0
		"assaut2":
			_debug_setup("assaut")
			for k in 900:
				_assaut_step(1.0 / 30.0)
			for e in enemies:
				if not e.dead:
					cmd.position = e.position + Vector3(10, 0, 30)
					cmd.snap()
					yaw = 0.3
					pitch = -0.35
					dist = 18.0
					break


var _demo_tirs: Array = []
var _demo_t := 0.0


func _physics_process(_d: float) -> void:
	if _shot_path == "":
		return
	if not _demo_tirs.is_empty():
		_demo_t -= _d
		var pz = _demo_tirs[0]
		pz.hp = 999.0
		stats = {"contact": [], "seul": 0, "croise": 0}
		for o in ouvrages:
			o.cooldown -= _d
			if o.cooldown <= 0.0 and o.kind != "obs":
				o.cooldown = o.cadence * (1.0 if o.kind == "mg" else 3.0)
				_fire(o, pz)
		if _demo_t <= 0.0:
			_demo_t = 2.0
			var tgt = ouvrages[1]
			_muzzle(pz.world_pos() - pz.global_transform.basis.z * 3.5, 1.0)
			_shell(pz.world_pos() - pz.global_transform.basis.z * 3.5, tgt.eye(), 0.0, 110.0, false, Callable())
	_shot_frames += 1
	if _shot_frames == 2:
		var sc := "titre"
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--scene="):
				sc = a.substr(8)
		_debug_setup(sc)
		if sc == "assaut":
			for k in 1500:
				_assaut_step(1.0 / 30.0)
	if _shot_frames == 90:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("SHOT ", _shot_path, " fx=", fx.size(), " demo=", _demo_tirs.size(), " ghost=", ghost.position if ghost else null, " yaw=", yaw, " arrow=", ui.guide_arrow_ui.angle, " camfwd=", -cam.global_transform.basis.z, " cmd=", cmd.position, " fuites=", fuites, " stats=", stats)
		get_tree().quit()
