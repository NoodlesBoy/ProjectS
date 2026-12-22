class_name GalaxyAiDroneWeapon
extends Node2D

## Drone Galaxy AI — Unlocked from S24 (perm_s24_galaxy_ai_drone).
## Accompanying autonomous AI drone orbiting Sam, firing rapid plasma pulses (360 deg)
## and marking high-HP targets (+15% vulnerability).

signal hit_landed(world_pos: Vector2, damage: float, is_heavy: bool)
signal enemy_killed()

const WEAPON_ID: String = "weapon_galaxy_ai_drone"
const DRONE_SHEET_PATH: String = "res://assets/sprites/galaxy_ai_drone_sheet.png"
const ORBIT_RADIUS_PX: float = 52.0
const PULSE_SPEED_PX: float = 640.0

var weapon_data: WeaponData = null
var run_state: RunState = null
var owner_sam: Node2D = null
var attacks_enabled: bool = false

var _cooldown_timer: float = 0.25
var _orbit_angle: float = 0.0
var _prev_orbit_angle: float = 0.0
var _anim_timer: float = 0.0
var _enemy_grid: SpatialGrid = null
var _cached_audio: Node = null
var _drone_sprite: Sprite2D = null
var _drone_fallback: Node2D = null
var _world_fx_node: Node2D = null
var _pulses: Array[Dictionary] = []
var _had_pulses_drawn: bool = false
var _query_buf: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	z_index = 4
	weapon_data = CampaignCatalog.get_weapon(WEAPON_ID)
	_cached_audio = get_node_or_null("/root/AudioManager")
	_setup_drone_visual()
	_world_fx_node = Node2D.new()
	_world_fx_node.name = "DroneWorldFX"
	_world_fx_node.top_level = true
	_world_fx_node.z_index = 6
	_world_fx_node.draw.connect(_draw_world_fx)
	add_child(_world_fx_node)


func _setup_drone_visual() -> void:
	_drone_sprite = Sprite2D.new()
	_drone_sprite.name = "DroneSprite"
	_drone_sprite.z_index = 4
	_drone_sprite.visible = false
	add_child(_drone_sprite)

	_drone_fallback = Node2D.new()
	_drone_fallback.name = "DroneFallback"
	_drone_fallback.z_index = 4
	var outer := Polygon2D.new()
	outer.polygon = PackedVector2Array([
		Vector2(0, -11), Vector2(12, -3), Vector2(9, 9), Vector2(-9, 9), Vector2(-12, -3)
	])
	outer.color = Color(0.16, 0.22, 0.36, 1.0)
	_drone_fallback.add_child(outer)
	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([
		Vector2(0, -6), Vector2(6, 0), Vector2(0, 6), Vector2(-6, 0)
	])
	core.color = Color(0.28, 0.94, 1.0, 1.0)
	_drone_fallback.add_child(core)
	add_child(_drone_fallback)

	if ResourceLoader.exists(DRONE_SHEET_PATH):
		var tex := load(DRONE_SHEET_PATH) as Texture2D
		if tex != null:
			_drone_sprite.texture = tex
			var hframes_est: int = clampi(roundi(float(tex.get_width()) / maxf(1.0, float(tex.get_height()))), 1, 8)
			_drone_sprite.hframes = hframes_est
			_drone_sprite.vframes = 1
			var fh: float = maxf(16.0, float(tex.get_height()))
			var sf: float = 46.0 / fh
			_drone_sprite.scale = Vector2(sf, sf)
			_drone_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if fh >= 64.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			_drone_sprite.visible = false
			_drone_fallback.visible = false


func setup(p_owner: Node2D, p_run_state: RunState) -> void:
	owner_sam = p_owner
	run_state = p_run_state
	_pulses.clear()


func set_enemy_grid(grid: SpatialGrid) -> void:
	_enemy_grid = grid


func _is_unlocked() -> bool:
	if run_state == null:
		return false
	return run_state.is_weapon_unlocked(WEAPON_ID)


func _get_candidates_into(origin: Vector2, radius: float, out: Array) -> Array:
	if not is_inside_tree():
		out.clear()
		return out
	if _enemy_grid != null:
		_enemy_grid.query_radius_into(origin, radius + 84.0, out)
		return out
	var tree := get_tree()
	return tree.get_nodes_in_group("enemies") if tree != null else []


func _get_owner_stats() -> Dictionary:
	if owner_sam is SamPlayer:
		return (owner_sam as SamPlayer)._get_stats()
	if run_state != null:
		return run_state.get_computed_stats()
	return {}


func _update_drone_visual_offset(angle: float) -> void:
	var drone_offset := Vector2(cos(angle) * ORBIT_RADIUS_PX, sin(angle) * (ORBIT_RADIUS_PX * 0.65) - 22.0)
	if _drone_sprite != null:
		_drone_sprite.position = drone_offset
	if _drone_fallback != null:
		_drone_fallback.position = drone_offset


func _process(_delta: float) -> void:
	if not is_inside_tree() or not is_instance_valid(owner_sam) or not owner_sam.is_inside_tree():
		return
	if run_state != null and weapon_data != null and owner_sam.get("is_dead") != true:
		var interp_ang: float = lerp_angle(_prev_orbit_angle, _orbit_angle, Engine.get_physics_interpolation_fraction())
		_update_drone_visual_offset(interp_ang)
	if _world_fx_node != null and (not _pulses.is_empty() or _had_pulses_drawn):
		_had_pulses_drawn = not _pulses.is_empty()
		_world_fx_node.queue_redraw()


func _physics_process(delta: float) -> void:
	if not is_inside_tree() or not is_instance_valid(owner_sam) or not owner_sam.is_inside_tree():
		return
	if run_state == null or weapon_data == null or owner_sam.get("is_dead") == true:
		_set_drone_visible(false)
		return

	var unlocked: bool = _is_unlocked()
	_set_drone_visible(unlocked and attacks_enabled)

	_prev_orbit_angle = _orbit_angle
	_orbit_angle = wrapf(_orbit_angle + delta * 2.1, 0.0, TAU)
	var drone_offset := Vector2(cos(_orbit_angle) * ORBIT_RADIUS_PX, sin(_orbit_angle) * (ORBIT_RADIUS_PX * 0.65) - 22.0)
	if _drone_sprite != null:
		if _drone_sprite.hframes > 1:
			_anim_timer += delta * 8.0
			_drone_sprite.frame = int(_anim_timer) % _drone_sprite.hframes

	_update_pulses(delta)

	if not attacks_enabled or not unlocked:
		return

	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		var stats: Dictionary = _get_owner_stats()
		var cd_mult: float = float(stats.get("cooldown_multiplier", 1.0))
		_cooldown_timer = maxf(0.18, weapon_data.cooldown * cd_mult)
		_fire_drone_pulse(drone_offset, stats)


func _set_drone_visible(vis: bool) -> void:
	if _drone_sprite != null and _drone_sprite.texture != null:
		_drone_sprite.visible = vis
		if _drone_fallback != null:
			_drone_fallback.visible = false
	elif _drone_fallback != null:
		_drone_fallback.visible = vis


func _fire_drone_pulse(drone_local_offset: Vector2, stats: Dictionary) -> void:
	var range_mult: float = float(stats.get("range_multiplier", 1.0))
	var dmg_mult: float = float(stats.get("damage_multiplier", 1.0))
	var spd_mult: float = float(stats.get("projectile_speed_multiplier", 1.0))
	var search_range: float = weapon_data.range_px * range_mult
	var drone_world_pos: Vector2 = owner_sam.global_position + drone_local_offset
	var target: Node2D = _pick_priority_target(drone_world_pos, search_range)
	if target == null:
		return

	var dir: Vector2 = (target.global_position - drone_world_pos).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT

	var dmg: float = weapon_data.base_damage * dmg_mult
	var spd: float = PULSE_SPEED_PX * spd_mult
	var shots: int = 1 + mini(2, int(stats.get("extra_strikes", 0)))
	for i: int in range(shots):
		var spread: float = (float(i) - float(shots - 1) * 0.5) * 0.14
		var shot_dir: Vector2 = dir.rotated(spread)
		_pulses.append({
			"pos": drone_world_pos,
			"prev_pos": drone_world_pos,
			"dir": shot_dir,
			"speed": spd,
			"ttl": (search_range * 1.2) / maxf(100.0, spd),
			"dmg": dmg,
			"kb": weapon_data.knockback * float(stats.get("knockback_multiplier", 1.0))
		})
	_play_sfx_safe("drone_fire")


func _pick_priority_target(origin: Vector2, search_range: float) -> Node2D:
	var best_high_hp: Node2D = null
	var best_hp_val: float = -1.0
	var nearest: Node2D = null
	var nearest_dist_sq: float = search_range * search_range

	for node_var: Variant in _get_candidates_into(origin, search_range, _query_buf):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not _is_target_alive(enemy) or enemy.is_in_group("breakables"):
			continue
		var d_sq: float = origin.distance_squared_to(enemy.global_position)
		if d_sq > search_range * search_range:
			continue
		if d_sq < nearest_dist_sq:
			nearest_dist_sq = d_sq
			nearest = enemy
		var m_hp_var: Variant = enemy.get("max_hp")
		var m_hp: float = float(m_hp_var) if m_hp_var != null else 30.0
		var is_priority: bool = m_hp >= 80.0 or (enemy is EnemyBase and (enemy as EnemyBase).is_elite()) or not (enemy is EnemyBase)
		if is_priority and m_hp > best_hp_val:
			best_hp_val = m_hp
			best_high_hp = enemy

	return best_high_hp if best_high_hp != null else nearest


func _update_pulses(delta: float) -> void:
	if _pulses.is_empty():
		return
	var stats: Dictionary = _get_owner_stats()
	var crit_chance: float = float(stats.get("crit_chance", 0.0))
	var crit_mult: float = float(stats.get("crit_damage_multiplier", 1.3))
	var keep: Array[Dictionary] = []

	for p: Dictionary in _pulses:
		var ttl: float = float(p["ttl"]) - delta
		if ttl <= 0.0:
			continue
		p["ttl"] = ttl
		var dir: Vector2 = p["dir"] as Vector2
		var cur_pos: Vector2 = p["pos"] as Vector2
		p["prev_pos"] = cur_pos
		var pos: Vector2 = cur_pos + dir * float(p["speed"]) * delta
		p["pos"] = pos

		var hit_enemy: Node2D = null
		for node_var: Variant in _get_candidates_into(pos, 24.0, _query_buf):
			if not (node_var is Node2D):
				continue
			var enemy := node_var as Node2D
			if not _is_target_alive(enemy):
				continue
			var hr: float = 12.0 + _get_target_radius(enemy)
			if pos.distance_squared_to(enemy.global_position) <= hr * hr:
				hit_enemy = enemy
				break

		if hit_enemy != null:
			var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
			var dmg: float = float(p["dmg"]) * (crit_mult if is_crit else 1.0)
			var is_high_hp: bool = not (hit_enemy is EnemyBase) or (hit_enemy as EnemyBase).is_elite() or float(hit_enemy.get("max_hp")) >= 80.0
			if is_high_hp and hit_enemy.has_method("apply_vulnerability_mark"):
				hit_enemy.call("apply_vulnerability_mark", 1.15, 4.0)
			var is_breakable: bool = hit_enemy.is_in_group("breakables")
			var died: bool = false
			if hit_enemy is EnemyBase:
				died = (hit_enemy as EnemyBase).take_damage(dmg, dir * float(p["kb"]))
			elif hit_enemy.has_method("take_damage"):
				died = bool(hit_enemy.call("take_damage", dmg, dir * float(p["kb"])))
			if run_state != null and not is_breakable:
				run_state.damage_dealt += dmg
			hit_landed.emit(hit_enemy.global_position, dmg, is_crit)
			if died and not is_breakable:
				enemy_killed.emit()
		else:
			keep.append(p)
	_pulses = keep


func _draw_world_fx() -> void:
	if _world_fx_node == null:
		return
	var frac: float = Engine.get_physics_interpolation_fraction()
	for p: Dictionary in _pulses:
		var raw_pos: Vector2 = p["pos"] as Vector2
		var prev_pos: Vector2 = p.get("prev_pos", raw_pos) as Vector2
		var pos: Vector2 = prev_pos.lerp(raw_pos, frac)
		var dir: Vector2 = p["dir"] as Vector2
		_world_fx_node.draw_line(pos - dir * 10.0, pos + dir * 6.0, Color(0.32, 0.94, 1.0, 0.92), 4.0, true)
		_world_fx_node.draw_circle(pos, 4.5, Color(0.76, 0.56, 1.0, 0.85))
		_world_fx_node.draw_circle(pos, 2.2, Color(1.0, 1.0, 1.0, 0.95))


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


func _play_sfx_safe(sfx_name: String) -> void:
	var audio_node: Node = _cached_audio if is_instance_valid(_cached_audio) else (get_node_or_null("/root/AudioManager") if is_inside_tree() else null)
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", sfx_name)
