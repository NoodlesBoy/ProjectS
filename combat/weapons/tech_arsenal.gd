class_name TechArsenal
extends Node2D

## Cyberpunk Tech Arsenal for Sam — 4 Vampire Survivors base weapon archetypes redesigned for CHRONICLES OF S:
## 1. Vệ Tinh Vi Mạch (King Bible)  — Orbiting holographic cyan microchips spinning around Sam
## 2. Trường Xung Từ (Garlic)        — Pulsing neon-purple/cyan EMP aura pulsing damage & pushback around Sam
## 3. Tia Laser Phản Xạ (Runetracer) — Piercing neon-magenta/cyan laser bolts ricocheting off viewport edges
## 4. Lõi Nhiệt Quá Tải (Santa Water)— Dropped thermal plasma cores burning ground AOE zones over time

signal hit_landed(world_pos: Vector2, damage: float, is_crit: bool)
signal enemy_killed()

const VFX_ATLAS_PATH: String = "res://assets/vfx/weapon_vfx_atlas.png"

var owner_sam: Node2D = null
var run_state: RunState = null
var attacks_enabled: bool = true

var _enemy_grid: SpatialGrid = null
var _cached_audio: Node = null
var _world_fx_node: Node2D = null
var _ground_fx_node: Node2D = null
var _vfx_atlas: Texture2D = null
var _neon_layer: NeonVfxLayer = null
var _cached_vfx_style: String = "pixelfx"
var _had_base_drawn: bool = false
var _had_world_drawn: bool = false
var _had_ground_drawn: bool = false
var _query_buf: Array = []
var _sub_query_buf: Array = []

# 1. Orbiting Chips (King Bible)
var _orbit_angle: float = 0.0
var _prev_orbit_angle: float = 0.0
var _orbit_hit_cd: Dictionary = {} # instance_id -> remaining cd

# 2. EMP Aura (Garlic)
var _emp_tick_timer: float = 0.0
var _emp_pulse_anim: float = 0.0
var _prev_emp_pulse_anim: float = 0.0

# 3. Ricochet Beams (Runetracer)
var _ricochet_cd: float = 0.6
var _ricochet_bolts: Array[Dictionary] = []

# 4. Thermal Plasma Zones (Santa Water)
var _thermal_cd: float = 1.0
var _thermal_zones: Array[Dictionary] = []

# 5. Plasma Axe (Axe -> Death Spiral)
var _axe_cd: float = 0.7
var _axes: Array[Dictionary] = []

# 6. Signal Pillar (Song of Mana -> Mannajja)
var _pillar_cd: float = 0.9
var _pillars: Array[Dictionary] = []

# 7. Laser Knife (Knife -> Thousand Edge)
var _knife_cd: float = 0.35
var _knives: Array[Dictionary] = []

# 8. Arc Lightning (Lightning Ring -> Thunder Loop)
var _lightning_cd: float = 0.8
var _lightning_flashes: Array[Dictionary] = []
var _lightning_loops: Array[Dictionary] = []
var _no_future_explosions: Array[Dictionary] = []


func _ready() -> void:
	_cached_audio = get_node_or_null("/root/AudioManager")
	if ResourceLoader.exists(VFX_ATLAS_PATH):
		_vfx_atlas = load(VFX_ATLAS_PATH) as Texture2D
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# World-space drawers so ricochet bolts & thermal floor zones stay pinned in world coords (not dragged with Sam)
	_ground_fx_node = Node2D.new()
	_ground_fx_node.name = "ThermalGroundFX"
	_ground_fx_node.top_level = true
	_ground_fx_node.z_index = -1
	_ground_fx_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ground_fx_node.draw.connect(_draw_ground_fx)
	add_child(_ground_fx_node)

	_world_fx_node = Node2D.new()
	_world_fx_node.name = "RicochetWorldFX"
	_world_fx_node.top_level = true
	_world_fx_node.z_index = 6
	_world_fx_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_world_fx_node.draw.connect(_draw_world_fx)
	add_child(_world_fx_node)

	_neon_layer = NeonVfxLayer.new()
	_neon_layer.name = "NeonVfxLayer"
	add_child(_neon_layer)

	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null and cp.has_signal("progress_changed") and not cp.is_connected("progress_changed", _refresh_vfx_style_cache):
		cp.connect("progress_changed", _refresh_vfx_style_cache)
	_refresh_vfx_style_cache()


func _refresh_vfx_style_cache() -> void:
	_cached_vfx_style = NeonVfxLayer.get_active_vfx_style(get_tree())
	var use_pixelfx: bool = (_cached_vfx_style == "pixelfx")
	var mat: CanvasItemMaterial = PixelFxLibrary.get_additive_material() if use_pixelfx else null
	if _ground_fx_node != null:
		_ground_fx_node.material = mat
	if _world_fx_node != null:
		_world_fx_node.material = mat


func setup(p_owner: Node2D, p_run_state: RunState) -> void:
	owner_sam = p_owner
	run_state = p_run_state
	_prev_orbit_angle = _orbit_angle
	_prev_emp_pulse_anim = _emp_pulse_anim
	_orbit_hit_cd.clear()
	_ricochet_bolts.clear()
	_thermal_zones.clear()
	_axes.clear()
	_pillars.clear()
	_knives.clear()
	_lightning_flashes.clear()
	_lightning_loops.clear()
	_no_future_explosions.clear()
	_refresh_vfx_style_cache()


func set_enemy_grid(grid: SpatialGrid) -> void:
	_enemy_grid = grid


func set_attacks_enabled(enabled: bool) -> void:
	attacks_enabled = enabled
	if not enabled:
		_ricochet_bolts.clear()
		_thermal_zones.clear()
		_axes.clear()
		_pillars.clear()
		_knives.clear()
		_lightning_flashes.clear()
		_lightning_loops.clear()
		_no_future_explosions.clear()
		queue_redraw()
		if _world_fx_node != null:
			_world_fx_node.queue_redraw()
		if _ground_fx_node != null:
			_ground_fx_node.queue_redraw()


func _get_stats() -> Dictionary:
	if owner_sam is SamPlayer:
		return (owner_sam as SamPlayer)._get_stats()
	if run_state != null:
		return run_state.get_computed_stats()
	return {}


func _get_candidates_into(origin: Vector2, radius: float, out: Array) -> Array:
	if _enemy_grid != null:
		_enemy_grid.query_radius_into(origin, radius + 64.0, out)
		return out
	out.clear()
	var tree := get_tree()
	return tree.get_nodes_in_group("enemies") if tree != null else out


func _is_target_alive(node: Node2D) -> bool:
	if not is_instance_valid(node):
		return false
	if node is EnemyBase:
		return (node as EnemyBase).is_alive()
	if node.has_method("is_alive"):
		return bool(node.call("is_alive"))
	return true


func _get_target_radius(node: Node2D) -> float:
	if node is EnemyBase:
		return (node as EnemyBase).collision_radius
	var rv: Variant = node.get("collision_radius")
	return float(rv) if rv != null else 16.0


func _apply_hit(target: Node2D, base_dmg: float, kb_vec: Vector2, stats: Dictionary) -> void:
	var crit_chance: float = float(stats.get("crit_chance", 0.0))
	var crit_mult: float = float(stats.get("crit_damage_multiplier", 1.3))
	var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
	var final_dmg: float = base_dmg * crit_mult if is_crit else base_dmg
	var died: bool = false
	if target is EnemyBase:
		died = (target as EnemyBase).take_damage(final_dmg, kb_vec)
	elif target.has_method("take_damage"):
		died = bool(target.call("take_damage", final_dmg, kb_vec))
	var is_breakable: bool = target.is_in_group("breakables")
	if run_state != null and not is_breakable:
		run_state.damage_dealt += final_dmg
	var st_hit: String = _cached_vfx_style
	if st_hit == "pixelfx" and _world_fx_node != null and (is_crit or died):
		PixelFxLibrary.spawn_oneshot(_world_fx_node, "hit_spark", target.global_position, 44.0 if died else 34.0, kb_vec.angle(), false, 0.22)
	elif _neon_layer != null and (st_hit == "neon" or st_hit == "hybrid"):
		_neon_layer.spawn_shockwave(target.global_position, 22.0 if is_crit else 15.0, Color(0.85, 0.98, 1.0, 0.85), 0.16)
		_neon_layer.spawn_sparks(target.global_position, 5 if died else 3, Color(1.0, 0.72, 0.25, 0.95) if is_crit else Color(0.28, 0.96, 1.0, 0.92), kb_vec)
		if died and not is_breakable:
			_neon_layer.spawn_explosion(target.global_position, 24.0, Color(1.0, 0.45, 0.18, 0.92))
	hit_landed.emit(target.global_position, final_dmg, is_crit)
	if died and not is_breakable:
		enemy_killed.emit()


func _process(_delta: float) -> void:
	if owner_sam == null or run_state == null or bool(owner_sam.get("is_dead")) or not attacks_enabled:
		if _had_base_drawn:
			_had_base_drawn = false
			queue_redraw()
		if _had_world_drawn and _world_fx_node != null:
			_had_world_drawn = false
			_world_fx_node.queue_redraw()
		if _had_ground_drawn and _ground_fx_node != null:
			_had_ground_drawn = false
			_ground_fx_node.queue_redraw()
		return

	var stats: Dictionary = _get_stats()
	var need_base: bool = int(stats.get("orbit_chips_level", 0)) > 0 or int(stats.get("emp_aura_level", 0)) > 0
	if need_base or _had_base_drawn:
		_had_base_drawn = need_base
		queue_redraw()

	var need_world: bool = not _ricochet_bolts.is_empty() or not _no_future_explosions.is_empty() or not _axes.is_empty() or not _knives.is_empty() or not _lightning_flashes.is_empty()
	if _world_fx_node != null and (need_world or _had_world_drawn):
		_had_world_drawn = need_world
		_world_fx_node.queue_redraw()

	var need_ground: bool = not _thermal_zones.is_empty() or not _pillars.is_empty()
	if _ground_fx_node != null and (need_ground or _had_ground_drawn):
		_had_ground_drawn = need_ground
		_ground_fx_node.queue_redraw()


func _physics_process(delta: float) -> void:
	if owner_sam == null or run_state == null or bool(owner_sam.get("is_dead")):
		return
	if not attacks_enabled:
		return

	var stats: Dictionary = _get_stats()
	var dmg_mult: float = float(stats.get("damage_multiplier", 1.0))
	var cd_mult: float = float(stats.get("cooldown_multiplier", 1.0))
	var range_mult: float = float(stats.get("range_multiplier", 1.0))

	var orbit_lvl: int = int(stats.get("orbit_chips_level", 0))
	var emp_lvl: int = int(stats.get("emp_aura_level", 0))
	var ricochet_lvl: int = int(stats.get("ricochet_beam_level", 0))
	var thermal_lvl: int = int(stats.get("thermal_core_level", 0))
	var axe_lvl: int = int(stats.get("plasma_axe_level", 0))
	var pillar_lvl: int = int(stats.get("signal_pillar_level", 0))
	var knife_lvl: int = int(stats.get("laser_knife_level", 0))
	var lightning_lvl: int = int(stats.get("arc_lightning_level", 0))

	if orbit_lvl > 0:
		_process_orbit_chips(delta, orbit_lvl, dmg_mult, range_mult, stats)
	else:
		_prev_orbit_angle = _orbit_angle
	if emp_lvl > 0:
		_process_emp_aura(delta, emp_lvl, dmg_mult, range_mult, stats)
	else:
		_prev_emp_pulse_anim = _emp_pulse_anim
	if ricochet_lvl > 0 or not _ricochet_bolts.is_empty() or not _no_future_explosions.is_empty():
		_process_ricochet_beams(delta, ricochet_lvl, dmg_mult, cd_mult, stats)
	if thermal_lvl > 0 or not _thermal_zones.is_empty():
		_process_thermal_cores(delta, thermal_lvl, dmg_mult, cd_mult, range_mult, stats)
	if axe_lvl > 0 or not _axes.is_empty():
		_process_plasma_axes(delta, axe_lvl, dmg_mult, cd_mult, range_mult, stats)
	if pillar_lvl > 0 or not _pillars.is_empty():
		_process_signal_pillars(delta, pillar_lvl, dmg_mult, cd_mult, range_mult, stats)
	if knife_lvl > 0 or not _knives.is_empty():
		_process_laser_knives(delta, knife_lvl, dmg_mult, cd_mult, stats)
	if lightning_lvl > 0 or not _lightning_flashes.is_empty() or not _lightning_loops.is_empty():
		_process_arc_lightning(delta, lightning_lvl, dmg_mult, cd_mult, range_mult, stats)


# --- 1. Vệ Tinh Vi Mạch (King Bible) ---

func _process_orbit_chips(delta: float, lvl: int, dmg_mult: float, range_mult: float, stats: Dictionary) -> void:
	var is_evo: bool = run_state != null and run_state.is_evolved("ult_orbit_chips")
	var proj_speed_mult: float = float(stats.get("projectile_speed_multiplier", 1.0))
	var spin_speed: float = (2.8 + float(lvl) * 0.45) * proj_speed_mult * (1.35 if is_evo else 1.0)
	_prev_orbit_angle = _orbit_angle
	_orbit_angle = wrapf(_orbit_angle + delta * spin_speed, 0.0, TAU)

	# Decay per-enemy hit cooldowns
	var expired: Array = []
	for k: Variant in _orbit_hit_cd.keys():
		var rem: float = float(_orbit_hit_cd[k]) - delta
		if rem <= 0.0:
			expired.append(k)
		else:
			_orbit_hit_cd[k] = rem
	for k: Variant in expired:
		_orbit_hit_cd.erase(k)

	var count: int = 1 + lvl + int(stats.get("extra_strikes", 0))
	var orbit_r: float = (68.0 + float(lvl) * 8.0) * minf(2.0, range_mult)
	var chip_hit_r: float = 18.0 if is_evo else 16.0
	var dmg: float = (10.0 + float(lvl) * 5.0) * 0.9 * dmg_mult * (1.4 if is_evo else 1.0)
	var kb_force: float = 195.0 if is_evo else 135.0
	var origin: Vector2 = owner_sam.global_position
	var candidates: Array = _get_candidates_into(origin, orbit_r + chip_hit_r + 24.0, _query_buf)

	for i: int in range(count):
		var ang: float = _orbit_angle + (TAU * float(i) / float(count))
		var chip_pos: Vector2 = origin + Vector2(cos(ang), sin(ang)) * orbit_r
		for node_var: Variant in candidates:
			if not (node_var is Node2D):
				continue
			var enemy := node_var as Node2D
			if not _is_target_alive(enemy):
				continue
			var eid: int = enemy.get_instance_id()
			if _orbit_hit_cd.has(eid):
				continue
			var hit_r: float = chip_hit_r + _get_target_radius(enemy)
			if chip_pos.distance_squared_to(enemy.global_position) <= hit_r * hit_r:
				_orbit_hit_cd[eid] = 0.28 if is_evo else 0.35
				var kb_dir: Vector2 = (enemy.global_position - origin).normalized()
				_apply_hit(enemy, dmg, kb_dir * kb_force, stats)

	# Evolved counter-rotating inner ring
	if is_evo:
		var inner_r: float = orbit_r * 0.54
		var inner_count: int = maxi(3, count - 1)
		for i: int in range(inner_count):
			var ang: float = -_orbit_angle * 1.25 + (TAU * float(i) / float(inner_count))
			var chip_pos: Vector2 = origin + Vector2(cos(ang), sin(ang)) * inner_r
			for node_var: Variant in candidates:
				if not (node_var is Node2D):
					continue
				var enemy := node_var as Node2D
				if not _is_target_alive(enemy):
					continue
				var eid: int = enemy.get_instance_id()
				if _orbit_hit_cd.has(eid):
					continue
				var hit_r: float = 16.0 + _get_target_radius(enemy)
				if chip_pos.distance_squared_to(enemy.global_position) <= hit_r * hit_r:
					_orbit_hit_cd[eid] = 0.28
					var kb_dir: Vector2 = (enemy.global_position - origin).normalized()
					_apply_hit(enemy, dmg * 0.85, kb_dir * kb_force, stats)


# --- 2. Trường Xung Từ (Garlic) ---

func _process_emp_aura(delta: float, lvl: int, dmg_mult: float, range_mult: float, stats: Dictionary) -> void:
	var is_evo: bool = run_state != null and run_state.is_evolved("ult_emp_aura")
	_prev_emp_pulse_anim = _emp_pulse_anim
	_emp_pulse_anim += delta * (5.5 if is_evo else 4.0)
	_emp_tick_timer -= delta
	if _emp_tick_timer > 0.0:
		return
	_emp_tick_timer = 0.30 if is_evo else 0.45

	var aura_r: float = (64.0 + float(lvl) * 14.0) * minf(2.0, range_mult) * (1.35 if is_evo else 1.0)
	var soul_bonus: float = run_state.soul_eater_bonus if (is_evo and run_state != null) else 0.0
	var dmg: float = ((6.0 + float(lvl) * 4.0) * 0.9 + soul_bonus) * dmg_mult
	var origin: Vector2 = owner_sam.global_position
	var candidates: Array = _get_candidates_into(origin, aura_r + 20.0, _query_buf)
	for node_var: Variant in candidates:
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not _is_target_alive(enemy):
			continue
		var max_r: float = aura_r + _get_target_radius(enemy)
		var to_e: Vector2 = enemy.global_position - origin
		if to_e.length_squared() <= max_r * max_r:
			var kb_dir: Vector2 = to_e.normalized() if to_e.length_squared() > 1.0 else Vector2.RIGHT
			_apply_hit(enemy, dmg, kb_dir * (110.0 if is_evo else 72.0), stats)


# --- 3. Tia Laser Phản Xạ (Runetracer) ---

func fire_no_future_retaliation(stats: Dictionary) -> void:
	if owner_sam == null or not is_instance_valid(owner_sam):
		return
	var dmg: float = 28.0 * float(stats.get("damage_multiplier", 1.0))
	var spd: float = 480.0 * float(stats.get("projectile_speed_multiplier", 1.0))
	for i: int in range(6):
		var ang: float = TAU * float(i) / 6.0
		_ricochet_bolts.append({
			"pos": owner_sam.global_position,
			"prev_pos": owner_sam.global_position,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"ttl": 2.4,
			"dmg": dmg,
			"trail": [owner_sam.global_position],
			"hit_cd": {},
			"bounce_cd": 0.0
		})


func _trigger_no_future_explosion(pos: Vector2, dmg: float, stats: Dictionary) -> void:
	_no_future_explosions.append({"pos": pos, "radius": 54.0, "ttl": 0.24, "max_ttl": 0.24})
	for node_var: Variant in _get_candidates_into(pos, 54.0, _sub_query_buf):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not _is_target_alive(enemy):
			continue
		var r: float = 54.0 + _get_target_radius(enemy)
		if pos.distance_squared_to(enemy.global_position) <= r * r:
			_apply_hit(enemy, dmg, Vector2.ZERO, stats)


func _process_ricochet_beams(delta: float, lvl: int, dmg_mult: float, cd_mult: float, stats: Dictionary) -> void:
	var is_evo: bool = run_state != null and run_state.is_evolved("ult_ricochet_beam")
	if not _no_future_explosions.is_empty():
		var keep_exp: Array[Dictionary] = []
		for ex: Dictionary in _no_future_explosions:
			var et: float = float(ex["ttl"]) - delta
			if et > 0.0:
				ex["ttl"] = et
				keep_exp.append(ex)
		_no_future_explosions = keep_exp

	if lvl > 0:
		_ricochet_cd -= delta
		if _ricochet_cd <= 0.0:
			_ricochet_cd = maxf(0.95 if is_evo else 1.15, (2.4 - float(lvl) * 0.22) * cd_mult)
			var proj_speed_mult: float = float(stats.get("projectile_speed_multiplier", 1.0))
			var duration_mult: float = float(stats.get("duration_multiplier", 1.0))
			var bolt_speed: float = (390.0 + float(lvl) * 28.0) * proj_speed_mult * (1.2 if is_evo else 1.0)
			var bolt_dmg: float = (14.0 + float(lvl) * 6.0) * 0.9 * dmg_mult * (1.35 if is_evo else 1.0)
			var bolt_count: int = lvl + int(stats.get("extra_strikes", 0))
			var bolt_ttl: float = 3.4 * duration_mult
			var base_ang: float = randf_range(0.0, TAU)
			for i: int in range(bolt_count):
				var ang: float = base_ang + (TAU * float(i) / float(bolt_count)) + randf_range(-0.18, 0.18)
				var vel := Vector2(cos(ang), sin(ang)) * bolt_speed
				_ricochet_bolts.append({
					"pos": owner_sam.global_position,
					"prev_pos": owner_sam.global_position,
					"vel": vel,
					"ttl": bolt_ttl,
					"dmg": bolt_dmg,
					"trail": [owner_sam.global_position],
					"hit_cd": {},
					"bounce_cd": 0.0
				})

	if _ricochet_bolts.is_empty():
		return

	# Compute visible camera viewport bounds for true Vampire Survivors screen-edge ricochet
	var cam_center: Vector2 = owner_sam.global_position
	var half_vp := Vector2(260.0, 460.0)
	var vp := get_viewport()
	if vp != null:
		var vp_sz: Vector2 = vp.get_visible_rect().size
		if vp_sz.x > 64.0 and vp_sz.y > 64.0:
			var cam := vp.get_camera_2d()
			if cam != null:
				cam_center = cam.get_screen_center_position()
				half_vp = (vp_sz * 0.5) / maxf(0.25, cam.zoom.x) - Vector2(14.0, 14.0)
			else:
				half_vp = vp_sz * 0.5 - Vector2(14.0, 14.0)

	var min_x: float = cam_center.x - half_vp.x
	var max_x: float = cam_center.x + half_vp.x
	var min_y: float = cam_center.y - half_vp.y
	var max_y: float = cam_center.y + half_vp.y

	var keep: Array[Dictionary] = []
	for bolt: Dictionary in _ricochet_bolts:
		var ttl: float = float(bolt["ttl"]) - delta
		if ttl <= 0.0:
			continue
		bolt["ttl"] = ttl

		var pos: Vector2 = bolt["pos"] as Vector2
		bolt["prev_pos"] = pos
		var vel: Vector2 = bolt["vel"] as Vector2
		var bounced: bool = false
		pos += vel * delta
		if pos.x < min_x:
			pos.x = min_x
			vel.x = absf(vel.x)
			bounced = true
		elif pos.x > max_x:
			pos.x = max_x
			vel.x = -absf(vel.x)
			bounced = true
		if pos.y < min_y:
			pos.y = min_y
			vel.y = absf(vel.y)
			bounced = true
		elif pos.y > max_y:
			pos.y = max_y
			vel.y = -absf(vel.y)
			bounced = true
		bolt["pos"] = pos
		bolt["vel"] = vel
		var b_cd: float = maxf(0.0, float(bolt.get("bounce_cd", 0.0)) - delta)
		var st: String = _cached_vfx_style
		if bounced and st == "pixelfx" and _world_fx_node != null:
			PixelFxLibrary.spawn_oneshot(_world_fx_node, "hit_spark", pos, 44.0, 0.0, false, 0.24)
		elif bounced and _neon_layer != null and (st == "neon" or st == "hybrid"):
			_neon_layer.spawn_shockwave(pos, 26.0, Color(1.0, 0.55, 0.98, 0.92), 0.18)
		if bounced and is_evo and b_cd <= 0.0:
			b_cd = 0.15
			_trigger_no_future_explosion(pos, float(bolt["dmg"]) * 0.75, stats)
			if _neon_layer != null and (st == "neon" or st == "hybrid"):
				_neon_layer.spawn_explosion(pos, 52.0, Color(1.0, 0.35, 0.85, 0.95))
		bolt["bounce_cd"] = b_cd

		var trail: Array = bolt["trail"] as Array
		trail.append(pos)
		if trail.size() > 7:
			trail.pop_front()

		var hit_cd: Dictionary = bolt["hit_cd"] as Dictionary
		var exp_ids: Array = []
		for k: Variant in hit_cd.keys():
			var r: float = float(hit_cd[k]) - delta
			if r <= 0.0:
				exp_ids.append(k)
			else:
				hit_cd[k] = r
		for k: Variant in exp_ids:
			hit_cd.erase(k)

		var candidates: Array = _get_candidates_into(pos, 32.0, _query_buf)
		for node_var: Variant in candidates:
			if not (node_var is Node2D):
				continue
			var enemy := node_var as Node2D
			if not _is_target_alive(enemy):
				continue
			var eid: int = enemy.get_instance_id()
			if hit_cd.has(eid):
				continue
			var hit_r: float = 14.0 + _get_target_radius(enemy)
			if pos.distance_squared_to(enemy.global_position) <= hit_r * hit_r:
				hit_cd[eid] = 0.28
				_apply_hit(enemy, float(bolt["dmg"]), vel.normalized() * 65.0, stats)

		keep.append(bolt)
	_ricochet_bolts = keep


# --- 4. Lõi Nhiệt Quá Tải (Santa Water) ---

func _process_thermal_cores(delta: float, lvl: int, dmg_mult: float, cd_mult: float, range_mult: float, stats: Dictionary) -> void:
	var is_evo: bool = run_state != null and run_state.is_evolved("ult_thermal_core")
	if lvl > 0:
		_thermal_cd -= delta
		if _thermal_cd <= 0.0:
			_thermal_cd = maxf(1.3 if is_evo else 1.6, (3.4 - float(lvl) * 0.28) * cd_mult)
			var duration_mult: float = float(stats.get("duration_multiplier", 1.0))
			var zone_r: float = (48.0 + float(lvl) * 8.0) * minf(2.0, range_mult)
			var zone_count: int = lvl + int(stats.get("extra_strikes", 0))
			var zone_ttl: float = 3.6 * duration_mult * (1.25 if is_evo else 1.0)
			var tick_dmg: float = (8.0 + float(lvl) * 4.5) * 0.9 * dmg_mult * (1.35 if is_evo else 1.0)
			var origin: Vector2 = owner_sam.global_position
			var nearby: Array = _get_candidates_into(origin, 260.0, _query_buf)
			for i: int in range(zone_count):
				var drop_pos: Vector2 = origin + Vector2(randf_range(-190.0, 190.0), randf_range(-190.0, 190.0))
				if i < nearby.size() and nearby[i] is Node2D and is_instance_valid(nearby[i]):
					drop_pos = (nearby[i] as Node2D).global_position + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0))
				_thermal_zones.append({
					"pos": drop_pos,
					"prev_pos": drop_pos,
					"base_radius": zone_r,
					"radius": zone_r,
					"ttl": zone_ttl,
					"max_ttl": zone_ttl,
					"tick_timer": 0.12,
					"dmg": tick_dmg,
					"evolved": is_evo
				})

	if _thermal_zones.is_empty():
		return

	var keep: Array[Dictionary] = []
	for z: Dictionary in _thermal_zones:
		var ttl: float = float(z["ttl"]) - delta
		if ttl <= 0.0:
			continue
		z["ttl"] = ttl
		var zp: Vector2 = z["pos"] as Vector2
		z["prev_pos"] = zp
		if bool(z.get("evolved", false)) and owner_sam != null:
			var max_ttl: float = maxf(0.1, float(z["max_ttl"]))
			var age_p: float = clampf(1.0 - (ttl / max_ttl), 0.0, 1.0)
			z["radius"] = float(z.get("base_radius", 60.0)) * lerpf(1.0, 1.65, age_p)
			z["pos"] = zp.move_toward(owner_sam.global_position, 44.0 * delta)
		var tt: float = float(z["tick_timer"]) - delta
		if tt <= 0.0:
			tt = 0.38
			var pos: Vector2 = z["pos"] as Vector2
			var rad: float = float(z["radius"])
			var candidates: Array = _get_candidates_into(pos, rad + 18.0, _query_buf)
			for node_var: Variant in candidates:
				if not (node_var is Node2D):
					continue
				var enemy := node_var as Node2D
				if not _is_target_alive(enemy):
					continue
				var hit_r: float = rad + _get_target_radius(enemy) * 0.7
				if pos.distance_squared_to(enemy.global_position) <= hit_r * hit_r:
					_apply_hit(enemy, float(z["dmg"]), Vector2.ZERO, stats)
		z["tick_timer"] = tt
		keep.append(z)
	_thermal_zones = keep


# --- 5. Rìu Plasma Trọng Lực (Axe -> Death Spiral) ---

func _process_plasma_axes(delta: float, lvl: int, dmg_mult: float, cd_mult: float, range_mult: float, stats: Dictionary) -> void:
	var is_evo: bool = run_state != null and run_state.is_evolved("ult_plasma_axe")
	if lvl > 0:
		_axe_cd -= delta
		if _axe_cd <= 0.0:
			_axe_cd = maxf(1.05 if is_evo else 1.35, (2.6 - float(lvl) * 0.20) * cd_mult)
			var proj_spd: float = float(stats.get("projectile_speed_multiplier", 1.0))
			var axe_dmg: float = (22.0 + float(lvl) * 8.0) * dmg_mult * (1.45 if is_evo else 1.0)
			var axe_r: float = (24.0 if is_evo else 18.0) * minf(1.8, range_mult)
			if is_evo:
				var ring_count: int = 9 + int(stats.get("extra_strikes", 0))
				for i: int in range(ring_count):
					var ang: float = TAU * float(i) / float(ring_count)
					_axes.append({
						"pos": owner_sam.global_position,
						"prev_pos": owner_sam.global_position,
						"vel": Vector2(cos(ang), sin(ang)) * 340.0 * proj_spd,
						"gravity": 0.0,
						"radius": axe_r,
						"rot": ang,
						"prev_rot": ang,
						"ttl": 1.65,
						"dmg": axe_dmg,
						"evolved": true,
						"hit_ids": {}
					})
			else:
				var count: int = 1 + int(lvl >= 3) + int(lvl >= 5) + int(stats.get("extra_strikes", 0))
				for i: int in range(count):
					var spread_x: float = randf_range(-115.0, 115.0)
					_axes.append({
						"pos": owner_sam.global_position,
						"prev_pos": owner_sam.global_position,
						"vel": Vector2(spread_x, -420.0 * proj_spd),
						"gravity": 640.0,
						"radius": axe_r,
						"rot": 0.0,
						"prev_rot": 0.0,
						"ttl": 2.1,
						"dmg": axe_dmg,
						"evolved": false,
						"hit_ids": {}
					})

	if _axes.is_empty():
		return
	var keep: Array[Dictionary] = []
	for ax: Dictionary in _axes:
		var ttl: float = float(ax["ttl"]) - delta
		if ttl <= 0.0:
			continue
		ax["ttl"] = ttl
		var vel: Vector2 = ax["vel"] as Vector2
		vel.y += float(ax["gravity"]) * delta
		ax["vel"] = vel
		var cur_pos: Vector2 = ax["pos"] as Vector2
		ax["prev_pos"] = cur_pos
		var pos: Vector2 = cur_pos + vel * delta
		ax["pos"] = pos
		var cur_rot: float = float(ax["rot"])
		ax["prev_rot"] = cur_rot
		ax["rot"] = wrapf(cur_rot + delta * 11.0, 0.0, TAU)
		var hit_ids: Dictionary = ax["hit_ids"] as Dictionary
		var rad: float = float(ax["radius"])
		for node_var: Variant in _get_candidates_into(pos, rad + 18.0, _query_buf):
			if not (node_var is Node2D):
				continue
			var enemy := node_var as Node2D
			if not _is_target_alive(enemy):
				continue
			var eid: int = enemy.get_instance_id()
			if hit_ids.has(eid):
				continue
			var hr: float = rad + _get_target_radius(enemy)
			if pos.distance_squared_to(enemy.global_position) <= hr * hr:
				hit_ids[eid] = true
				_apply_hit(enemy, float(ax["dmg"]), vel.normalized() * 85.0, stats)
		keep.append(ax)
	_axes = keep


# --- 6. Cột Sóng Tần Số (Song of Mana -> Mannajja) ---

func _process_signal_pillars(delta: float, lvl: int, dmg_mult: float, cd_mult: float, range_mult: float, stats: Dictionary) -> void:
	var is_evo: bool = run_state != null and run_state.is_evolved("ult_signal_pillar")
	if lvl > 0:
		_pillar_cd -= delta
		if _pillar_cd <= 0.0:
			_pillar_cd = maxf(0.85 if is_evo else 1.25, (2.2 - float(lvl) * 0.16) * cd_mult)
			var half_w: float = (175.0 if is_evo else (38.0 + float(lvl) * 7.0)) * minf(1.8, range_mult)
			var half_h: float = 480.0
			var dmg: float = (16.0 + float(lvl) * 6.5) * dmg_mult * (1.4 if is_evo else 1.0)
			var origin: Vector2 = owner_sam.global_position
			_pillars.append({
				"pos": origin,
				"prev_pos": origin,
				"half_w": half_w,
				"half_h": half_h,
				"ttl": 0.42,
				"max_ttl": 0.42,
				"evolved": is_evo
			})
			for node_var: Variant in _get_candidates_into(origin, half_h, _query_buf):
				if not (node_var is Node2D):
					continue
				var enemy := node_var as Node2D
				if not _is_target_alive(enemy):
					continue
				var diff: Vector2 = enemy.global_position - origin
				var er: float = _get_target_radius(enemy)
				if absf(diff.x) <= half_w + er and absf(diff.y) <= half_h + er:
					_apply_hit(enemy, dmg, Vector2(signf(diff.x) * 40.0, 0.0), stats)
					if is_evo and enemy is EnemyBase:
						(enemy as EnemyBase).speed = minf((enemy as EnemyBase).speed, 48.0)

	if _pillars.is_empty():
		return
	var keep: Array[Dictionary] = []
	for p: Dictionary in _pillars:
		var ttl: float = float(p["ttl"]) - delta
		if ttl > 0.0:
			p["ttl"] = ttl
			p["prev_pos"] = p["pos"]
			if owner_sam != null:
				p["pos"] = owner_sam.global_position
			keep.append(p)
	_pillars = keep


# --- 7. Dao Găm Quang Học (Knife -> Thousand Edge) ---

func _process_laser_knives(delta: float, lvl: int, dmg_mult: float, cd_mult: float, stats: Dictionary) -> void:
	var is_evo: bool = run_state != null and run_state.is_evolved("ult_laser_knife")
	if lvl > 0:
		_knife_cd -= delta
		if _knife_cd <= 0.0:
			_knife_cd = 0.12 if is_evo else maxf(0.28, (0.72 - float(lvl) * 0.07) * cd_mult)
			var facing: Vector2 = Vector2.RIGHT
			if owner_sam.has_method("get_facing_direction"):
				facing = owner_sam.call("get_facing_direction") as Vector2
			if facing.length_squared() < 0.01:
				facing = Vector2.RIGHT
			var proj_spd: float = float(stats.get("projectile_speed_multiplier", 1.0))
			var spd: float = (820.0 if is_evo else 600.0) * proj_spd
			var dmg: float = (11.0 + float(lvl) * 4.2) * dmg_mult * (1.25 if is_evo else 1.0)
			var count: int = 1 if is_evo else mini(4, 1 + int(lvl >= 2) + int(lvl >= 4) + int(stats.get("extra_strikes", 0)))
			var base_ang: float = facing.angle()
			for i: int in range(count):
				var spread: float = (float(i) - float(count - 1) * 0.5) * 0.14
				var dir := Vector2(cos(base_ang + spread), sin(base_ang + spread))
				var spawn_pos: Vector2 = owner_sam.global_position + dir * 16.0
				_knives.append({
					"pos": spawn_pos,
					"prev_pos": spawn_pos,
					"vel": dir * spd,
					"ttl": 1.15,
					"dmg": dmg,
					"pierce": 3 if is_evo else 1,
					"evolved": is_evo,
					"hit_ids": {}
				})

	if _knives.is_empty():
		return
	var keep: Array[Dictionary] = []
	for kn: Dictionary in _knives:
		var ttl: float = float(kn["ttl"]) - delta
		if ttl <= 0.0:
			continue
		kn["ttl"] = ttl
		var vel: Vector2 = kn["vel"] as Vector2
		var cur_pos: Vector2 = kn["pos"] as Vector2
		kn["prev_pos"] = cur_pos
		var pos: Vector2 = cur_pos + vel * delta
		kn["pos"] = pos
		var hit_ids: Dictionary = kn["hit_ids"] as Dictionary
		var pierce_left: int = int(kn["pierce"])
		for node_var: Variant in _get_candidates_into(pos, 26.0, _query_buf):
			if pierce_left <= 0:
				break
			if not (node_var is Node2D):
				continue
			var enemy := node_var as Node2D
			if not _is_target_alive(enemy):
				continue
			var eid: int = enemy.get_instance_id()
			if hit_ids.has(eid):
				continue
			var hr: float = 12.0 + _get_target_radius(enemy)
			if pos.distance_squared_to(enemy.global_position) <= hr * hr:
				hit_ids[eid] = true
				pierce_left -= 1
				_apply_hit(enemy, float(kn["dmg"]), vel.normalized() * 55.0, stats)
		kn["pierce"] = pierce_left
		if pierce_left > 0:
			keep.append(kn)
	_knives = keep


# --- 8. Cuộn Sét Hồ Quang (Lightning Ring -> Thunder Loop) ---

func _strike_lightning_at(pos: Vector2, rad: float, dmg: float, is_evo: bool, stats: Dictionary) -> void:
	_lightning_flashes.append({"pos": pos, "radius": rad, "ttl": 0.28, "max_ttl": 0.28, "evolved": is_evo})
	var st_bolt: String = _cached_vfx_style
	if _neon_layer != null and (st_bolt == "neon" or st_bolt == "hybrid"):
		_neon_layer.spawn_explosion(pos, rad * 0.72, Color(1.0, 0.82, 0.24, 0.95) if is_evo else Color(0.28, 0.94, 1.0, 0.95))
	for node_var: Variant in _get_candidates_into(pos, rad + 16.0, _sub_query_buf):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not _is_target_alive(enemy):
			continue
		var hr: float = rad + _get_target_radius(enemy)
		if pos.distance_squared_to(enemy.global_position) <= hr * hr:
			_apply_hit(enemy, dmg, Vector2.ZERO, stats)


func _process_arc_lightning(delta: float, lvl: int, dmg_mult: float, cd_mult: float, range_mult: float, stats: Dictionary) -> void:
	var is_evo: bool = run_state != null and run_state.is_evolved("ult_arc_lightning")
	if not _lightning_loops.is_empty():
		var rem_loops: Array[Dictionary] = []
		for lp: Dictionary in _lightning_loops:
			var t: float = float(lp["delay"]) - delta
			if t <= 0.0:
				_strike_lightning_at(lp["pos"] as Vector2, float(lp["rad"]) * 1.25, float(lp["dmg"]) * 0.85, true, stats)
			else:
				lp["delay"] = t
				rem_loops.append(lp)
		_lightning_loops = rem_loops

	if lvl > 0:
		_lightning_cd -= delta
		if _lightning_cd <= 0.0:
			_lightning_cd = maxf(0.95 if is_evo else 1.25, (2.4 - float(lvl) * 0.20) * cd_mult)
			var strikes: int = lvl + int(stats.get("extra_strikes", 0))
			var rad: float = (46.0 + float(lvl) * 6.0) * minf(1.8, range_mult)
			var dmg: float = (20.0 + float(lvl) * 7.5) * dmg_mult * (1.35 if is_evo else 1.0)
			var origin: Vector2 = owner_sam.global_position
			var candidates: Array = _get_candidates_into(origin, 420.0, _query_buf)
			for i: int in range(strikes):
				var target_pos: Vector2 = origin + Vector2(randf_range(-210.0, 210.0), randf_range(-340.0, 340.0))
				if not candidates.is_empty():
					var picked: Variant = candidates[randi() % candidates.size()]
					if picked is Node2D and is_instance_valid(picked) and _is_target_alive(picked as Node2D):
						target_pos = (picked as Node2D).global_position
				_strike_lightning_at(target_pos, rad, dmg, is_evo, stats)
				if is_evo:
					_lightning_loops.append({"pos": target_pos, "rad": rad, "dmg": dmg, "delay": 0.25})

	if not _lightning_flashes.is_empty():
		var keep_fl: Array[Dictionary] = []
		for fl: Dictionary in _lightning_flashes:
			var ft: float = float(fl["ttl"]) - delta
			if ft > 0.0:
				fl["ttl"] = ft
				keep_fl.append(fl)
		_lightning_flashes = keep_fl


# --- Drawing (Unified Weapon VFX Atlas + Cyberpunk Neon Accents) ---

func _draw_vfx_frame(canvas: CanvasItem, row: int, frame: int, pos: Vector2, size_vec: Vector2, rot: float = 0.0, tint: Color = Color.WHITE) -> void:
	if _vfx_atlas == null:
		return
	var f: int = posmod(frame, 4)
	canvas.draw_set_transform(pos, rot, Vector2.ONE)
	canvas.draw_texture_rect_region(
		_vfx_atlas,
		Rect2(-size_vec * 0.5, size_vec),
		Rect2(float(f) * 64.0, float(row) * 64.0, 64.0, 64.0),
		tint
	)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	if not attacks_enabled or owner_sam == null or run_state == null:
		return
	var stats: Dictionary = _get_stats()
	var range_mult: float = float(stats.get("range_multiplier", 1.0))
	var anim_tick: int = int(Time.get_ticks_msec() / 110)
	var time_sec: float = float(Time.get_ticks_msec()) * 0.001
	var frac: float = Engine.get_physics_interpolation_fraction()
	var vfx_style: String = _cached_vfx_style
	var use_pixelfx: bool = (vfx_style == "pixelfx")
	var use_sprite: bool = (vfx_style == "sprite" or vfx_style == "hybrid")
	var use_neon: bool = (vfx_style == "neon" or vfx_style == "hybrid")

	# 2. EMP Aura (Row 3: Garlic -> Soul Eater)
	var emp_lvl: int = int(stats.get("emp_aura_level", 0))
	if emp_lvl > 0:
		var emp_evo: bool = run_state.is_evolved("ult_emp_aura")
		var aura_r: float = (64.0 + float(emp_lvl) * 14.0) * minf(2.0, range_mult) * (1.35 if emp_evo else 1.0)
		var emp_anim: float = lerpf(_prev_emp_pulse_anim, _emp_pulse_anim, frac)
		var pulse: float = 0.5 + 0.5 * sin(emp_anim)
		if use_pixelfx:
			var pfx_emp_tint: Color = Color(1.0, 0.45, 0.72, 0.88) if emp_evo else Color(0.84, 0.72, 1.0, 0.85)
			PixelFxLibrary.draw_frame(self, "emp_blast", fmod(time_sec, 3.2), Vector2.ZERO, aura_r * 2.2, 0.0, pfx_emp_tint)
		else:
			var fill_col: Color = Color(0.75, 0.10, 0.36, 0.10 + 0.05 * pulse) if emp_evo else Color(0.62, 0.16, 0.96, 0.08 + 0.04 * pulse)
			draw_circle(Vector2.ZERO, aura_r, fill_col)
			if use_neon and _neon_layer != null:
				var ring_col: Color = Color(1.0, 0.28, 0.56, 0.72 + 0.22 * pulse) if emp_evo else Color(0.76, 0.32, 1.0, 0.65 + 0.20 * pulse)
				draw_arc(Vector2.ZERO, aura_r, 0.0, TAU, 44, ring_col, 3.0 if emp_evo else 2.4)
				draw_arc(Vector2.ZERO, aura_r * 0.96, 0.0, TAU, 44, Color(1.0, 0.96, 1.0, 0.42), 1.2)
			if use_sprite and _vfx_atlas != null:
				var emp_tint: Color = Color(1.0, 0.36, 0.62, 0.72 + 0.20 * pulse) if emp_evo else Color(0.84, 0.62, 1.0, 0.68 + 0.20 * pulse)
				_draw_vfx_frame(self, 3, anim_tick, Vector2.ZERO, Vector2(aura_r * 2.1, aura_r * 2.1), emp_anim * 0.25, emp_tint)

	# 1. Orbiting Chips (Row 2: King Bible -> Unholy Vespers)
	var orbit_lvl: int = int(stats.get("orbit_chips_level", 0))
	if orbit_lvl > 0:
		var orbit_evo: bool = run_state.is_evolved("ult_orbit_chips")
		var count: int = 1 + orbit_lvl + int(stats.get("extra_strikes", 0))
		var orbit_r: float = (68.0 + float(orbit_lvl) * 8.0) * minf(2.0, range_mult)
		var orbit_ang: float = lerp_angle(_prev_orbit_angle, _orbit_angle, frac)
		var chip_tint: Color = Color(0.95, 0.58, 1.0, 1.0) if orbit_evo else Color.WHITE
		var neon_halo: Color = Color(0.92, 0.34, 1.0, 0.65) if orbit_evo else Color(0.0, 0.92, 1.0, 0.65)
		draw_arc(Vector2.ZERO, orbit_r, 0.0, TAU, 44, Color(0.0, 0.96, 1.0, 0.22), 1.4)
		var prev_pos := Vector2.ZERO
		var first_pos := Vector2.ZERO
		for i: int in range(count):
			var ang: float = orbit_ang + (TAU * float(i) / float(count))
			var cpos := Vector2(cos(ang), sin(ang)) * orbit_r
			if i == 0:
				first_pos = cpos
			elif orbit_evo:
				draw_line(prev_pos, cpos, Color(0.72, 0.34, 1.0, 0.45), 1.8)
			prev_pos = cpos
			if use_pixelfx:
				PixelFxLibrary.draw_frame(self, "energy_core", time_sec + float(i) * 0.2, cpos, 34.0, ang, chip_tint)
			else:
				if use_neon and _neon_layer != null:
					_neon_layer.draw_neon_orb(self, cpos, 11.0, neon_halo, Color(1.0, 1.0, 1.0, 0.92))
				if use_sprite and _vfx_atlas != null:
					_draw_vfx_frame(self, 2, anim_tick + i, cpos, Vector2(30.0, 30.0), ang, chip_tint)
		if orbit_evo and count >= 2:
			draw_line(prev_pos, first_pos, Color(0.72, 0.34, 1.0, 0.45), 1.8)
			var inner_r: float = orbit_r * 0.54
			var inner_count: int = maxi(3, count - 1)
			draw_arc(Vector2.ZERO, inner_r, 0.0, TAU, 36, Color(0.0, 0.94, 1.0, 0.22), 1.2)
			for i: int in range(inner_count):
				var ang: float = -orbit_ang * 1.25 + (TAU * float(i) / float(inner_count))
				var ipos := Vector2(cos(ang), sin(ang)) * inner_r
				if use_pixelfx:
					PixelFxLibrary.draw_frame(self, "energy_core", time_sec + float(i) * 0.2, ipos, 26.0, -ang, Color(0.55, 0.98, 1.0, 0.96))
				else:
					if use_neon and _neon_layer != null:
						_neon_layer.draw_neon_orb(self, ipos, 8.5, Color(0.0, 0.94, 1.0, 0.65), Color.WHITE)
					if use_sprite and _vfx_atlas != null:
						_draw_vfx_frame(self, 2, anim_tick + i, ipos, Vector2(22.0, 22.0), -ang, Color(0.55, 0.98, 1.0, 0.96))


func _draw_world_fx() -> void:
	if _world_fx_node == null:
		return
	var anim_tick: int = int(Time.get_ticks_msec() / 90)
	var time_sec: float = float(Time.get_ticks_msec()) * 0.001
	var frac: float = Engine.get_physics_interpolation_fraction()
	var vfx_style: String = _cached_vfx_style
	var use_pixelfx: bool = (vfx_style == "pixelfx")
	var use_sprite: bool = (vfx_style == "sprite" or vfx_style == "hybrid")
	var use_neon: bool = (vfx_style == "neon" or vfx_style == "hybrid")
	var ric_evo: bool = run_state != null and run_state.is_evolved("ult_ricochet_beam")
	for bolt: Dictionary in _ricochet_bolts:
		var raw_pos: Vector2 = bolt["pos"] as Vector2
		var prev_bpos: Vector2 = bolt.get("prev_pos", raw_pos) as Vector2
		var pos: Vector2 = prev_bpos.lerp(raw_pos, frac)
		var trail: Array = bolt["trail"] as Array
		if trail.size() >= 2 and not use_pixelfx:
			var pts := PackedVector2Array()
			var trail_n: int = trail.size()
			for idx: int in range(trail_n - 1):
				pts.append(trail[idx] as Vector2)
			pts.append(pos)
			_world_fx_node.draw_polyline(pts, Color(0.28, 0.98, 1.0, 0.55) if ric_evo else Color(0.88, 0.22, 1.0, 0.52), 6.0 if use_neon else 5.0)
			if use_neon:
				_world_fx_node.draw_polyline(pts, Color(1.0, 0.96, 1.0, 0.90), 2.2)
		var vel: Vector2 = bolt["vel"] as Vector2
		var b_tint: Color = Color(1.0, 0.90, 0.55, 1.0) if ric_evo else Color.WHITE
		if use_pixelfx:
			PixelFxLibrary.draw_frame(_world_fx_node, "laser_bolt", time_sec, pos, 46.0 if ric_evo else 38.0, vel.angle(), b_tint)
		else:
			if use_neon and _neon_layer != null:
				var halo: Color = Color(1.0, 0.78, 0.22, 0.80) if ric_evo else Color(0.98, 0.22, 1.0, 0.78)
				_neon_layer.draw_neon_orb(_world_fx_node, pos, 13.0 if ric_evo else 11.0, halo, Color.WHITE)
			if use_sprite and _vfx_atlas != null:
				_draw_vfx_frame(_world_fx_node, 4, anim_tick, pos, Vector2(36.0, 36.0) if ric_evo else Vector2(30.0, 30.0), vel.angle(), b_tint)

	for ex: Dictionary in _no_future_explosions:
		var ep: float = 1.0 - float(ex["ttl"]) / maxf(0.01, float(ex["max_ttl"]))
		var er: float = float(ex["radius"]) * lerpf(0.35, 1.1, ep)
		if use_pixelfx:
			PixelFxLibrary.draw_frame(_world_fx_node, "plasma_explosion", float(ex["max_ttl"]) - float(ex["ttl"]), ex["pos"] as Vector2, float(ex["radius"]) * 2.4, 0.0, Color.WHITE, 2.2)
		else:
			_world_fx_node.draw_circle(ex["pos"] as Vector2, er, Color(0.24, 0.96, 1.0, 0.26 * (1.0 - ep)))
			_world_fx_node.draw_arc(ex["pos"] as Vector2, er, 0.0, TAU, 24, Color(1.0, 0.42, 0.96, 0.88 * (1.0 - ep)), 2.8)

	# 5. Plasma Axes / Death Spiral (Row 6)
	for ax: Dictionary in _axes:
		var raw_apos: Vector2 = ax["pos"] as Vector2
		var prev_apos: Vector2 = ax.get("prev_pos", raw_apos) as Vector2
		var apos: Vector2 = prev_apos.lerp(raw_apos, frac)
		var ar: float = float(ax["radius"])
		var raw_arot: float = float(ax["rot"])
		var prev_arot: float = float(ax.get("prev_rot", raw_arot))
		var arot: float = lerp_angle(prev_arot, raw_arot, frac)
		var aevo: bool = bool(ax.get("evolved", false))
		var ax_tint: Color = Color(1.0, 0.42, 0.65, 1.0) if aevo else Color.WHITE
		if use_pixelfx:
			PixelFxLibrary.draw_frame(_world_fx_node, "energy_disc", time_sec, apos, ar * 2.35, arot, ax_tint)
		else:
			if use_neon and _neon_layer != null:
				var ax_halo: Color = Color(1.0, 0.24, 0.52, 0.68) if aevo else Color(0.72, 0.28, 1.0, 0.65)
				_neon_layer.draw_neon_orb(_world_fx_node, apos, ar * 0.72, ax_halo, Color(1.0, 0.96, 1.0, 0.85))
			if use_sprite and _vfx_atlas != null:
				_draw_vfx_frame(_world_fx_node, 6, anim_tick, apos, Vector2(ar * 2.2, ar * 2.2), arot, ax_tint)

	# 7. Laser Knives / Thousand Edge (Row 8)
	for kn: Dictionary in _knives:
		var raw_kpos: Vector2 = kn["pos"] as Vector2
		var prev_kpos: Vector2 = kn.get("prev_pos", raw_kpos) as Vector2
		var kpos: Vector2 = prev_kpos.lerp(raw_kpos, frac)
		var kdir: Vector2 = (kn["vel"] as Vector2).normalized()
		var kevo: bool = bool(kn.get("evolved", false))
		var kn_tint: Color = Color(0.75, 1.0, 1.0, 1.0) if kevo else Color(0.65, 1.0, 0.78, 1.0)
		if use_pixelfx:
			PixelFxLibrary.draw_frame(_world_fx_node, "laser_bolt", time_sec, kpos, 42.0 if kevo else 34.0, kdir.angle(), kn_tint)
		else:
			if use_neon and _neon_layer != null:
				var khalo: Color = Color(0.28, 1.0, 0.92, 0.72) if kevo else Color(0.35, 0.98, 0.45, 0.68)
				_neon_layer.draw_neon_orb(_world_fx_node, kpos, 10.0 if kevo else 8.0, khalo, Color.WHITE)
			if use_sprite and _vfx_atlas != null:
				_draw_vfx_frame(_world_fx_node, 8, anim_tick, kpos, Vector2(36.0, 28.0) if kevo else Vector2(28.0, 22.0), kdir.angle(), kn_tint)

	# 8. Arc Lightning / Thunder Loop (Row 9)
	for fl: Dictionary in _lightning_flashes:
		var fp: float = float(fl["ttl"]) / maxf(0.01, float(fl["max_ttl"]))
		var fpos: Vector2 = fl["pos"] as Vector2
		var frad: float = float(fl["radius"])
		var fevo: bool = bool(fl.get("evolved", false))
		var bolt_col: Color = Color(1.0, 0.92, 0.45, fp) if fevo else Color(0.85, 0.98, 1.0, fp)
		if use_pixelfx:
			PixelFxLibrary.draw_frame(_world_fx_node, "lightning_strike", float(fl["max_ttl"]) - float(fl["ttl"]), fpos + Vector2(0.0, -52.0), maxf(110.0, frad * 2.2), 0.0, bolt_col, 3.0)
		else:
			if use_neon and _neon_layer != null:
				_neon_layer.draw_neon_orb(_world_fx_node, fpos, frad * 0.55, Color(bolt_col.r, bolt_col.g, bolt_col.b, 0.65 * fp), Color(1.0, 1.0, 1.0, fp))
			if use_sprite and _vfx_atlas != null:
				var lframe: int = clampi(int((1.0 - fp) * 4.0), 0, 3)
				_draw_vfx_frame(_world_fx_node, 9, lframe, fpos + Vector2(0.0, -56.0), Vector2(frad * 1.9, 136.0), 0.0, bolt_col)
			elif use_neon:
				_world_fx_node.draw_polyline(PackedVector2Array([
					fpos + Vector2(-8.0, -280.0), fpos + Vector2(10.0, -160.0),
					fpos + Vector2(-12.0, -70.0), fpos
				]), bolt_col, 4.5)
			_world_fx_node.draw_circle(fpos, frad * (1.1 - 0.3 * fp), Color(bolt_col.r, bolt_col.g, bolt_col.b, 0.20 * fp))
			_world_fx_node.draw_arc(fpos, frad, 0.0, TAU, 24, bolt_col, 2.0)


func _draw_ground_fx() -> void:
	if _ground_fx_node == null:
		return
	var anim_tick: int = int(Time.get_ticks_msec() / 130)
	var frac: float = Engine.get_physics_interpolation_fraction()
	var vfx_style: String = _cached_vfx_style
	var use_pixelfx: bool = (vfx_style == "pixelfx")
	var use_sprite: bool = (vfx_style == "sprite" or vfx_style == "hybrid")
	var use_neon: bool = (vfx_style == "neon" or vfx_style == "hybrid")
	for z: Dictionary in _thermal_zones:
		var raw_pos: Vector2 = z["pos"] as Vector2
		var prev_pos: Vector2 = z.get("prev_pos", raw_pos) as Vector2
		var pos: Vector2 = prev_pos.lerp(raw_pos, frac)
		var rad: float = float(z["radius"])
		var ttl: float = float(z["ttl"])
		var max_ttl: float = maxf(0.1, float(z["max_ttl"]))
		var fade: float = clampf(minf(ttl * 2.5, (max_ttl - ttl) * 5.0 + 0.35), 0.0, 1.0)
		var pulse: float = 0.92 + 0.08 * sin(ttl * 10.0)
		var zevo: bool = bool(z.get("evolved", false))
		var z_tint: Color = Color(0.45, 0.90, 1.0, 0.88 * fade) if zevo else Color(1.0, 0.94, 0.85, 0.85 * fade)
		if use_pixelfx:
			PixelFxLibrary.draw_frame(_ground_fx_node, "small_explosion", max_ttl - ttl, pos, rad * 2.35 * pulse, 0.0, z_tint, 2.0)
		else:
			if use_neon and _neon_layer != null:
				var zhalo: Color = Color(0.22, 0.82, 1.0, 0.50 * fade) if zevo else Color(1.0, 0.52, 0.12, 0.48 * fade)
				_neon_layer.draw_neon_orb(_ground_fx_node, pos, rad * 0.85 * pulse, zhalo, Color(1.0, 0.96, 0.86, 0.55 * fade))
			if use_sprite and _vfx_atlas != null:
				_draw_vfx_frame(_ground_fx_node, 5, anim_tick, pos, Vector2(rad * 2.15 * pulse, rad * 1.75 * pulse), 0.0, z_tint)

	# 6. Signal Pillars / Mannajja (Row 7)
	for p: Dictionary in _pillars:
		var raw_ppos: Vector2 = p["pos"] as Vector2
		var prev_ppos: Vector2 = p.get("prev_pos", raw_ppos) as Vector2
		var ppos: Vector2 = prev_ppos.lerp(raw_ppos, frac)
		var hw: float = float(p["half_w"])
		var hh: float = float(p["half_h"])
		var pf: float = float(p["ttl"]) / maxf(0.01, float(p["max_ttl"]))
		var pevo: bool = bool(p.get("evolved", false))
		if use_pixelfx:
			var pfx_sz: float = clampf(hw * 2.2, 96.0, 250.0)
			var pfx_tint: Color = Color(0.88, 0.72, 0.42, 0.56 * pf) if pevo else Color(0.58, 0.88, 0.92, 0.52 * pf)
			PixelFxLibrary.draw_frame(_ground_fx_node, "teleporter_pad", float(p["max_ttl"]) - float(p["ttl"]), ppos, pfx_sz, 0.0, pfx_tint, 2.2)
		else:
			var p_tint: Color = Color(0.95, 0.78, 0.45, 0.62 * pf) if pevo else Color(0.72, 0.94, 0.98, 0.58 * pf)
			if use_neon and _neon_layer != null:
				var phalo: Color = Color(0.95, 0.74, 0.30, 0.34 * pf) if pevo else Color(0.18, 0.88, 0.84, 0.32 * pf)
				_neon_layer.draw_neon_orb(_ground_fx_node, ppos, minf(hw * 0.85, 110.0), phalo, Color(0.95, 0.98, 1.0, 0.36 * pf))
			if use_sprite and _vfx_atlas != null:
				var pframe: int = clampi(int((1.0 - pf) * 4.0), 0, 3)
				_draw_vfx_frame(_ground_fx_node, 7, pframe, ppos, Vector2(minf(hw * 1.9, 260.0), minf(hh * 0.95, 360.0)), 0.0, p_tint)
