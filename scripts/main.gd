extends Node3D
## Boucle de jeu : reconnaissance -> fortification -> assaut -> bilan.

const D = preload("res://scripts/data.gd")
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
var stats := {}
var fx: Array = []
var tracer_mat: StandardMaterial3D
var tracer_mat_red: StandardMaterial3D
var boom_mat: StandardMaterial3D
var box_unit := BoxMesh.new()
var sphere_unit := SphereMesh.new()


func _ready() -> void:
	randomize()
	_setup_env()
	terrain = TerrainScript.new()
	terrain.name = "Secteur"
	add_child(terrain)
	terrain.build()
	for poi in D.POIS:
		terrain.add_flag(poi[0], poi[1])
	cmd = CommanderScript.new()
	cmd.name = "Commandant"
	add_child(cmd)
	cmd.build(terrain)
	cmd.position = Vector3(-10, 0, 95)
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
	if phase == Phase.ASSAUT:
		var d := delta * speed_mult
		_assaut_step(d)
	_update_fx(delta)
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
	for poi in D.POIS:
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
		var f: Dictionary = D.FICHES[poi[0]]
		ui.set_guide("Prochain point : %s - %d m" % [f["titre"], me.distance_to(poi[1])])


func _select(o) -> void:
	selected = o
	ui.show_selection(o, phase == Phase.FORTIF)
	_refresh_sectors()
	overlay_dirty = true
	if o != null and not o.is_obstacle() and view_seul:
		if not overlay_on:
			_toggle_overlay()
		ui.show_toast("Champ de tir de %s affiché seul." % o.label_text(), 3.0)


## Met à jour l'affichage des secteurs de tir (normal, mis en avant, atténué, caché).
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
			_start_game()
		"cam":
			_set_cam(arg)
		"overlay":
			_toggle_overlay()
		"carnet":
			ui.show_carnet(carnet)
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
				if credits >= 5:
					credits -= 5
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
		"speed":
			speed_mult = 2.0 if speed_mult < 1.5 else 1.0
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
			get_tree().reload_current_scene()


func _toggle_overlay() -> void:
	overlay_on = not overlay_on
	overlay_dirty = true
	terrain.set_overlay_visible(overlay_on)
	ui.set_overlay(overlay_on)
	_refresh_sectors()
	if overlay_on:
		_unlock("champs", ouvrages.size() == 0 and ghost == null)


func _unlock(key: String, popup: bool) -> void:
	if carnet.has(key):
		return
	carnet.append(key)
	var f: Dictionary = D.FICHES[key]
	if popup and phase != Phase.ASSAUT:
		ui.show_popup(f["titre"], f["texte"] + "\n\n[i]Fiche ajoutée au carnet.[/i]")
	else:
		ui.show_toast("Nouvelle fiche au carnet : " + f["titre"])


func _refresh_top() -> void:
	var t := ""
	match phase:
		Phase.TITRE:
			t = ""
		Phase.RECO:
			t = "Reconnaissance du secteur - approchez des fanions"
		Phase.FORTIF:
			t = "Fortification - avant la vague %d/%d : %s" % [vague + 1, D.VAGUES.size(), D.VAGUES[vague]["nom"]]
		Phase.ASSAUT:
			t = "Assaut - vague %d/%d : %s" % [vague + 1, D.VAGUES.size(), D.VAGUES[vague]["nom"]]
		Phase.BILAN:
			t = "Bilan de la vague %d" % (vague + 1)
		Phase.FIN:
			t = "Fin de la bataille"
	ui.set_top(t, credits, fuites, phase != Phase.RECO and phase != Phase.TITRE)
	if phase == Phase.FORTIF:
		ui.refresh_build(credits)


# ================================================================ phases

func _start_game() -> void:
	ui.hide_title()
	ui.set_hud(true)
	phase = Phase.RECO
	cam.global_position = cmd.position + Vector3(0, 40, 60)
	cam_mode = "cmd"
	yaw = 0.0
	ui.set_cam("cmd")
	_refresh_top()
	ui.bottom_recon(0, D.POIS.size())
	var f: Dictionary = D.FICHES["commandant"]
	carnet.append("commandant")
	ui.show_popup(f["titre"], f["texte"] + "\n\n[b]Fanions tricolores[/b] = points à reconnaître. La flèche dorée et le bouton [b]Y aller[/b] vous guident vers le plus proche. Touchez le sol pour y marcher. Le nord (d'où vient l'ennemi) est droit devant vous.", "En avant")


func _check_pois() -> void:
	for poi in D.POIS:
		var key: String = poi[0]
		if visited.has(key):
			continue
		var p: Vector2 = poi[1]
		if Vector2(cmd.position.x, cmd.position.z).distance_to(p) < 10.0:
			visited[key] = true
			var flag: Node3D = terrain.flags[key]
			flag.get_node("Anneau").visible = false
			_unlock(key, true)
			if phase == Phase.RECO:
				ui.bottom_recon(visited.size(), D.POIS.size())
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
	_refresh_top()
	ui.bottom_fortify(credits)
	if not overlay_on:
		_toggle_overlay()
	if vague == 0:
		ui.show_popup("Fortifier le secteur",
			"Vous disposez de [b]%d crédits[/b]. Choisissez un ouvrage en bas de l'écran : il apparaît devant vous.\n\n- [b]Faites-le glisser[/b] du doigt (ou touchez le sol) pour le déplacer.\n- [b]Pivotez[/b]-le vers l'ennemi.\n- Observez les couleurs au sol, puis [b]Valider[/b]. Attention : une fois coulé, le béton ne pivote plus, son champ de tir est définitif.\n\nL'ennemi vient du nord par trois itinéraires : la route du col, le chemin forestier à l'ouest, le thalweg à l'est." % credits,
			"Au travail")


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
		if p.y < -60.0:
			return "Trop en avant : l'ennemi est déjà là. Restez au sud de la rivière."
	for o in ouvrages:
		var d: float = Vector2(o.position.x, o.position.z).distance_to(p)
		if d < (8.0 if not (o.is_obstacle() or ghost.is_obstacle()) else 5.0):
			return "Trop près d'un autre ouvrage."
	if p.y > 125.0 and not ghost.is_obstacle():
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
	var ghost_ok: bool = ghost != null and not ghost.is_obstacle()
	var focus = null
	if view_seul and not ghost_ok and selected != null and is_instance_valid(selected) and not selected.is_obstacle():
		focus = selected
	for o in ouvrages:
		if o.detruit or o.is_obstacle():
			continue
		if view_seul and ghost_ok:
			continue
		if focus == null or o == focus:
			list.append(o)
	if ghost_ok and ghost.vis.size() == n:
		list.append(ghost)
	for o in list:
		var v: PackedByteArray = o.vis
		if v.size() != n:
			continue
		var shooter: bool = o.kind == "mg" or o.kind == "ac"
		for i in n:
			var c := v[i]
			if c == 0:
				continue
			if shooter:
				if c == 2:
					cnt[i] = min(cnt[i] + 1, 9)
				else:
					dead[i] = 1
			elif c == 2 and o.kind == "obs":
				obs[i] = 1
	var img: Image = terrain.overlay_img
	var res: int = terrain.OV_RES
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


# ================================================================ assaut

func _start_assault() -> void:
	if ghost:
		_cancel_placement()
	var shooters := 0
	for o in ouvrages:
		if not o.is_obstacle():
			shooters += 1
	if shooters == 0:
		ui.show_toast("Placez au moins un ouvrage armé avant l'assaut.")
		return
	_select(null)
	phase = Phase.ASSAUT
	t_assaut = 0.0
	spawn_queue.clear()
	stats = {"total": 0, "tues": 0, "fuites": 0, "fuites_route": {}, "unseen": {}, "count_route": {},
		"char_fuite": 0, "contact": [], "art_muet": 0.0, "bloques": 0}
	var w: Dictionary = D.VAGUES[vague]
	for g in w["groupes"]:
		var kind: String = g[0]
		var route: String = g[1]
		var nb: int = g[2]
		var delay: float = g[3]
		for k in nb:
			var lat := randf_range(-3.0, 3.0)
			spawn_queue.append([delay + k * (7.0 if kind == "inf" else 9.0), kind, route, lat])
			stats["total"] += 1
	spawn_queue.sort_custom(func(a, b): return a[0] < b[0])
	_refresh_top()
	ui.bottom_assault()
	ui.show_toast(w["brief"], 6.0)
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
	ui.show_toast("Vous observez : %s sur %s" % [D.ENNEMIS[combat_ref.kind]["nom"], D.ITINERAIRES[combat_ref.route_name]], 2.5)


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
	e.setup(terrain, kind, route, lat)
	enemies.append(e)
	var sp := Sprite3D.new()
	sp.texture = _marker_texture()
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.fixed_size = true
	sp.pixel_size = 0.0006
	sp.position.y = 8.0 if kind == "inf" else 9.0
	sp.name = "Repere"
	e.add_child(sp)
	if cam_mode == "cmd" and enemies.size() == 1 and not ui.popup_visible():
		ui.show_toast("L'ennemi arrive ! Touchez « Voir le combat » pour l'observer.", 4.0)
	stats["count_route"][route] = stats["count_route"].get(route, 0) + 1


func _assaut_step(delta: float) -> void:
	t_assaut += delta
	while not spawn_queue.is_empty() and spawn_queue[0][0] <= t_assaut:
		var s: Array = spawn_queue.pop_front()
		_spawn(s[1], s[2], s[3])
	var obs_list: Array = []
	var art_list: Array = []
	for o in ouvrages:
		if o.detruit:
			continue
		if o.kind == "obs":
			obs_list.append(o)
		elif o.kind == "art":
			art_list.append(o)
	# mouvements, obstacles, visibilité
	for e in enemies:
		if e.dead or e.arrived:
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
		var slow := 1.0
		for o in ouvrages:
			if not o.is_obstacle() or e.obstacles_done.has(o.get_instance_id()):
				continue
			var d: float = Vector2(o.position.x - e.position.x, o.position.z - e.position.z).length()
			if d < o.spec["rayon"]:
				e.obstacles_done[o.get_instance_id()] = true
				if o.kind == "barb" and e.kind == "inf":
					e.block_timer = 7.0
					stats["bloques"] += 1
				elif o.kind == "rails" and e.kind == "char":
					e.block_timer = 11.0
					stats["bloques"] += 1
				elif o.kind == "rails":
					e.block_timer = 1.5
		e.advance(delta, slow)
		if e.arrived:
			_on_arrival(e)
	# tirs des ouvrages
	for o in ouvrages:
		if o.detruit or o.is_obstacle() or o.kind == "obs":
			continue
		o.cooldown -= delta
		o.retarget -= delta
		if o.retarget <= 0.0 or o.target == null or not is_instance_valid(o.target) or o.target.dead:
			o.retarget = 0.4
			o.target = _find_target(o, obs_list)
		if o.target != null and is_instance_valid(o.target) and not o.target.dead:
			o.aim_at(o.target.position, delta)
			if o.cooldown <= 0.0:
				o.cooldown = o.spec["cadence"]
				_fire(o, o.target)
	# tirs ennemis
	for e in enemies:
		if e.dead or e.arrived:
			continue
		e.fire_cd -= delta
		if e.fire_cd > 0.0:
			continue
		var spec: Dictionary = D.ENNEMIS[e.kind]
		var period := 1.0 if e.kind == "inf" else 3.0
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
				if not stats["contact"].has(best.spec["court"]):
					stats["contact"].append(best.spec["court"])
			if best.camo:
				dmg *= 0.6
			var was: bool = best.detruit
			best.damage(dmg)
			e.show_flash()
			_tracer(e.world_pos(), best.eye(), tracer_mat_red, 0.07)
			if best.detruit and not was:
				_explosion(best.global_position + Vector3(0, 2, 0), 5.0)
				ui.show_toast("%s détruit(e) !" % best.spec["nom"])
				overlay_dirty = true
				if bd < 22.0:
					_unlock("appui", false)
	# nettoyage
	for e in enemies.duplicate():
		if e.dead:
			if not e.has_meta("t_dead"):
				e.set_meta("t_dead", 0.0)
				if e.has_node("Repere"):
					e.get_node("Repere").visible = false
				stats["tues"] += 1
				credits += int(D.ENNEMIS[e.kind]["prime"])
				_refresh_top()
				_record_unseen(e)
				if e.kind == "char":
					_explosion(e.position + Vector3(0, 2, 0), 4.0)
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
	ui.show_toast("Percée par %s ! (%d/%d)" % [D.ITINERAIRES[e.route_name], fuites, D.FUITES_MAX])
	if fuites >= D.FUITES_MAX:
		_defeat()


func _find_target(o, obs_list: Array):
	var best = null
	var bs := 1e9
	var muet := false
	for e in enemies:
		if e.dead or e.arrived:
			continue
		var p: Vector3 = e.position
		var d: float = Vector2(p.x - o.position.x, p.z - o.position.z).length()
		if d > o.spec["portee"] or d < o.spec["min"]:
			continue
		var idx: int = terrain.vis_index(p.x, p.z)
		var ok: bool = o.sees_cell(idx)
		if not ok and o.kind == "art":
			for ob in obs_list:
				if ob.sees_cell(idx):
					ok = true
					break
			if not ok:
				muet = true
		if not ok:
			continue
		var score := d
		if o.kind == "mg" and e.kind == "char":
			score += 1000.0
		if o.kind == "ac" and e.kind == "inf":
			score += 1000.0
		if score < bs:
			bs = score
			best = e
	if muet and best == null:
		stats["art_muet"] += 0.4
	return best


func _fire(o, e) -> void:
	o.tirs += 1
	var tp: Vector3 = e.world_pos() + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	match o.kind:
		"mg":
			_tracer(o.eye(), tp, tracer_mat, 0.05)
			e.damage(o.spec["dmg_inf"] if e.kind == "inf" else o.spec["dmg_char"])
		"ac":
			_tracer(o.eye(), tp, tracer_mat, 0.12)
			_explosion(tp, 1.5)
			e.damage(o.spec["dmg_inf"] if e.kind == "inf" else o.spec["dmg_char"])
		"art":
			var impact: Vector3 = e.position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
			impact.y = terrain.height_at(impact.x, impact.z)
			_explosion(impact + Vector3(0, 1, 0), 6.0)
			for x in enemies:
				if x.dead:
					continue
				var d: float = x.position.distance_to(impact)
				if d < o.spec["aoe"]:
					var dmg: float = o.spec["dmg"] * (1.0 - d / o.spec["aoe"] * 0.5)
					if x.kind == "char":
						dmg *= 0.6
					x.damage(dmg)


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


func _update_fx(delta: float) -> void:
	for f in fx.duplicate():
		f[1] -= delta
		var node: Node3D = f[0]
		if f[1] <= 0.0:
			fx.erase(f)
			node.queue_free()
			continue
		if f[3] == "boom":
			var t: float = 1.0 - f[1] / f[2]
			node.scale = Vector3.ONE * f[4] * (0.2 + t * 0.8)
			var m: StandardMaterial3D = node.material_override
			m.albedo_color = Color(1.0, 0.6 - t * 0.4, 0.2 - t * 0.15, 1.0 - t)


# ================================================================ bilans

func _end_wave() -> void:
	if cam_mode == "combat":
		_set_cam("cmd")
	phase = Phase.BILAN
	_refresh_top()
	ui.clear_bottom()
	speed_mult = 1.0
	var w: Dictionary = D.VAGUES[vague]
	var txt := "Ennemis arrêtés : [b]%d / %d[/b]   -   percées : [b]%d[/b]\n\n" % [stats["tues"], stats["total"], stats["fuites"]]
	var conseils: Array = []
	var u: Dictionary = stats["unseen"]
	for r in u:
		var moy: float = u[r][0] / max(u[r][1], 1)
		var f: int = stats["fuites_route"].get(r, 0)
		if moy > 120.0 or f > 0:
			var c := "Sur [b]%s[/b], l'ennemi a progressé en moyenne [b]%d m sans être vu[/b] par vos armes" % [D.ITINERAIRES[r], moy]
			c += (" (%d percée(s))." % f) if f > 0 else "."
			match r:
				"route":
					c += " Placez un canon antichar face au col et un obstacle à la sortie du pont."
				"chemin":
					c += " La forêt le cache : battez la lisière sud, là où il sort du bois."
				"thalweg":
					c += " Le ravin est un angle mort : prenez-le de flanc depuis ses bords, ou guidez la tourelle avec un observatoire."
			conseils.append(c)
	if stats["char_fuite"] > 0:
		conseils.append("Des chars sont passés : seuls les canons antichars et l'artillerie les arrêtent.")
	if stats["art_muet"] > 4.0:
		conseils.append("Votre tourelle de 75 avait des cibles à portée mais ne les voyait pas : il lui faut un observatoire bien placé.")
		_unlock("observation", false)
	if not stats["contact"].is_empty():
		conseils.append("Ouvrage(s) attaqué(s) au contact : %s. Aucun voisin ne battait ses abords : pensez à l'appui mutuel." % ", ".join(stats["contact"]))
		_unlock("appui", false)
	if conseils.is_empty():
		conseils.append("Dispositif solide : l'ennemi a été vu et battu sur tout son parcours. Bravo, mon commandant.")
	txt += "[b]Retour d'expérience :[/b]\n- " + "\n- ".join(conseils)
	if vague + 1 < D.VAGUES.size():
		credits += D.CREDITS_PAR_VAGUE
		txt += "\n\nRenforts : [b]+%d crédits[/b]. Prochaine vague : [b]%s[/b]." % [D.CREDITS_PAR_VAGUE, D.VAGUES[vague + 1]["nom"]]
		ui.show_popup("Vague %d repoussée : %s" % [vague + 1, w["nom"]], txt, "Renforcer le secteur", "next")
	else:
		var grade := "Secteur tenu de justesse."
		if fuites == 0:
			grade = "Citation à l'ordre de l'armée : aucune percée !"
		elif fuites <= 2:
			grade = "Secteur tenu. Belle défense."
		txt += "\n\n[b]%s[/b]" % grade
		phase = Phase.FIN
		ui.show_popup("Victoire : le secteur a tenu", txt, "Rejouer", "restart")
	_refresh_top()


func _after_debrief() -> void:
	vague += 1
	for e in enemies:
		e.queue_free()
	enemies.clear()
	# réparation partielle
	for o in ouvrages:
		if not o.detruit and not o.is_obstacle():
			o.hp = min(o.hp_max, o.hp + o.hp_max * 0.5)
			o._update_bar()
	_start_fortify()


func _defeat() -> void:
	phase = Phase.FIN
	ui.clear_bottom()
	var txt := "L'ennemi a percé %d fois : le village est tombé.\n\nRelisez votre carnet : où l'ennemi passait-il sans être vu ? Utilisez les jumelles et les champs de tir pour supprimer les angles morts sur ses itinéraires." % fuites
	ui.show_popup("Le secteur est percé", txt, "Recommencer", "restart")
	_refresh_top()


# ================================================================ outil de capture (tests)

var _shot_path := ""
var _shot_frames := 0


func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_path = a.substr(7)


func _debug_setup(scenario: String) -> void:
	match scenario:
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


func _physics_process(_d: float) -> void:
	if _shot_path == "":
		return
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
		print("SHOT ", _shot_path, " ghost=", ghost.position if ghost else null, " yaw=", yaw, " arrow=", ui.guide_arrow_ui.angle, " camfwd=", -cam.global_transform.basis.z, " cmd=", cmd.position, " fuites=", fuites, " stats=", stats)
		get_tree().quit()
