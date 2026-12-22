class_name SPenWeapon
extends Node2D

## Súng S-Pen (S-Pen Energy Launcher) — Unlocked from S21 (perm_s21_s_pen).
## Fires piercing cyan/gold S-Pen stylus energy bolts, telekinetic slash finisher every 4th shot,
## and 3-shot burst fan every 3rd cycle when S22 Combo Shot (perm_s22_armor_combo) is unlocked.

signal attack_started(aim_dir: Vector2)
signal hit_landed(world_pos: Vector2, damage: float, is_heavy: bool)
signal enemy_killed()

const WEAPON_ID: String = "weapon_s_pen"
const SLASH_TEXTURE_PATH: String = "res://assets/sprites/s_pen_slash.png"
const BOLT_SPEED_PX: float = 740.0

var weapon_data: WeaponData = null
var run_state: RunState = null
var owner_sam: Node2D = null
var attacks_enabled: bool = false

var _cooldown_timer: float = 0.25
var _shot_counter: int = 0
var _cycle_counter: int = 0
var _enemy_grid: SpatialGrid = null
var _cached_audio: Node = null
var _slash_texture: Texture2D = null
var _world_fx_node: Node2D = null
var _bolts: Array[Dictionary] = []
var _slash_waves: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	weapon_data = CampaignCatalog.get_weapon(WEAPON_ID)
	if ResourceLoader.exists(SLASH_TEXTURE_PATH):
		_slash_texture = load(SLASH_TEXTURE_PATH) as Texture2D
	_cached_audio = get_node_or_null("/root/AudioManager")
	_world_fx_node = Node2D.new()
	_world_fx_node.name = "SPenWorldFX"
	_world_fx_node.top_level = true
	_world_fx_node.z_index = 6
	_world_fx_node.draw.connect(_draw_world_fx)
	add_child(_world_fx_node)


func setup(p_owner: Node2D, p_run_state: RunState) -> void:
	owner_sam = p_owner
	run_state = p_run_state
	_bolts.clear()
	_slash_waves.clear()
	_shot_counter = 0
	_cycle_counter = 0
	if _world_fx_node != null:
		_world_fx_node.queue_redraw()


func set_enemy_grid(grid: SpatialGrid) -> void:
	_enemy_grid = grid


func _is_unlocked() -> bool:
	if run_state == null:
		return false
	return run_state.is_weapon_unlocked(WEAPON_ID)


func _get_candidate_enemies(origin: Vector2, radius: float) -> Array:
	if not is_inside_tree():
		return []
	if _enemy_grid != null:
		return _enemy_grid.query_radius(origin, radius + 84.0)
	var tree := get_tree()
	return tree.get_nodes_in_group("enemies") if tree != null else []


func _get_owner_stats() -> Dictionary:
	if owner_sam is SamPlayer:
		return (owner_sam as SamPlayer)._get_stats()
	if run_state != null:
		return run_state.get_computed_stats()
	return {}


func _process(_delta: float) -> void:
	if _world_fx_node != null and (not _bolts.is_empty() or not _slash_waves.is_empty()):
		_world_fx_node.queue_redraw()


func _physics_process(delta: float) -> void:
	if not is_inside_tree() or not is_instance_valid(owner_sam) or not owner_sam.is_inside_tree():
		return
	if run_state == null or weapon_data == null or owner_sam.get("is_dead") == true:
		return

	var had_fx: bool = not _bolts.is_empty() or not _slash_waves.is_empty()
	_update_bolts(delta)
	_update_slash_waves(delta)
	if had_fx and _bolts.is_empty() and _slash_waves.is_empty() and _world_fx_node != null:
		_world_fx_node.queue_redraw()

	if not attacks_enabled or not _is_unlocked():
		return

	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		var stats: Dictionary = _get_owner_stats()
		var cd_mult: float = float(stats.get("cooldown_multiplier", 1.0))
		_cooldown_timer = maxf(0.16, weapon_data.cooldown * cd_mult)
		_perform_attack_cycle(stats)


func _perform_attack_cycle(stats: Dictionary) -> void:
	if not is_inside_tree() or not is_instance_valid(owner_sam) or run_state == null or weapon_data == null:
		return
	var aim_dir: Vector2 = _find_aim_direction(stats)
	_cycle_counter += 1
	var combo_unlocked: bool = float(stats.get("combo_shot_unlocked", 0.0)) > 0.0
	var is_combo_fan: bool = combo_unlocked and (_cycle_counter % 3 == 0)

	attack_started.emit(aim_dir)
	_play_sfx_safe("s_pen_fire")

	if is_combo_fan:
		for deg: float in [-14.0, 0.0, 14.0]:
			_fire_single_shot(aim_dir.rotated(deg_to_rad(deg)), stats, true)
		_trigger_telekinetic_slash(aim_dir, stats, 1.35)
	else:
		_fire_single_shot(aim_dir, stats, false)

	var extra_strikes: int = int(stats.get("extra_strikes", 0))
	if extra_strikes > 0:
		var tree := get_tree()
		if tree != null:
			for i: int in range(extra_strikes):
				var spread: float = (0.12 if (i % 2 == 0) else -0.12) * float(1 + i / 2)
				var extra_dir: Vector2 = aim_dir.rotated(spread)
				tree.create_timer(0.08 * float(i + 1), false).timeout.connect(
					func() -> void:
						if is_instance_valid(self) and is_inside_tree() and is_instance_valid(owner_sam) and run_state != null and attacks_enabled and _is_unlocked() and owner_sam.get("is_dead") != true:
							_fire_single_shot(extra_dir, _get_owner_stats(), false)
				)


func _fire_single_shot(aim_dir: Vector2, stats: Dictionary, is_combo_bonus: bool) -> void:
	_shot_counter += 1
	var is_finisher: bool = (_shot_counter % 4 == 0)
	var range_mult: float = float(stats.get("range_multiplier", 1.0))
	var dmg_mult: float = float(stats.get("damage_multiplier", 1.0))
	var spd_mult: float = float(stats.get("projectile_speed_multiplier", 1.0))
	var max_dist: float = weapon_data.range_px * range_mult
	var spd: float = BOLT_SPEED_PX * spd_mult
	var dmg: float = weapon_data.base_damage * dmg_mult * (1.25 if is_finisher else 1.0) * (1.10 if is_combo_bonus else 1.0)
	var origin: Vector2 = owner_sam.global_position + aim_dir * 16.0

	_bolts.append({
		"pos": origin,
		"prev_pos": origin,
		"dir": aim_dir.normalized(),
		"speed": spd,
		"ttl": max_dist / maxf(100.0, spd),
		"dmg": dmg,
		"kb": weapon_data.knockback * float(stats.get("knockback_multiplier", 1.0)),
		"pierce": 5 if is_finisher else 3,
		"finisher": is_finisher,
		"trail": [origin],
		"hit_ids": {}
	})

	if is_finisher:
		_trigger_telekinetic_slash(aim_dir, stats, 1.55)


func _trigger_telekinetic_slash(aim_dir: Vector2, stats: Dictionary, dmg_scale: float) -> void:
	var origin: Vector2 = owner_sam.global_position
	var reach: float = weapon_data.range_px * 0.68 * float(stats.get("range_multiplier", 1.0))
	var vis_reach: float = minf(reach * 0.56, 124.0)
	var dmg: float = weapon_data.base_damage * float(stats.get("damage_multiplier", 1.0)) * dmg_scale
	var crit_chance: float = float(stats.get("crit_chance", 0.0))
	var crit_mult: float = float(stats.get("crit_damage_multiplier", 1.3))
	var half_arc: float = deg_to_rad(56.0)

	_slash_waves.append({
		"origin": origin,
		"dir": aim_dir,
		"reach": vis_reach,
		"ttl": 0.24,
		"max_ttl": 0.24
	})
	_spawn_slash_sprite(origin, aim_dir, vis_reach)

	for node_var: Variant in _get_candidate_enemies(origin, reach):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not _is_target_alive(enemy):
			continue
		var to_e: Vector2 = enemy.global_position - origin
		var dist: float = to_e.length()
		var er: float = _get_target_radius(enemy)
		if dist > reach + er:
			continue
		if dist <= er + 14.0 or absf(aim_dir.angle_to(to_e / maxf(0.001, dist))) <= half_arc:
			var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
			var final_dmg: float = dmg * crit_mult if is_crit else dmg
			var kb_dir: Vector2 = (to_e / maxf(1.0, dist))
			_deal_damage(enemy, final_dmg, kb_dir * 130.0, true)


func _spawn_slash_sprite(origin: Vector2, aim_dir: Vector2, vis_reach: float) -> void:
	if _slash_texture == null or not is_inside_tree():
		return
	var spr := Sprite2D.new()
	spr.top_level = true
	spr.z_index = 6
	spr.texture = _slash_texture
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _slash_texture.get_width() >= 64 else CanvasItem.TEXTURE_FILTER_NEAREST
	var max_dim: float = maxf(16.0, float(_slash_texture.get_width()))
	var sf: float = (vis_reach * 1.05) / max_dim
	spr.scale = Vector2(sf * 0.85, sf * 0.85)
	spr.rotation = aim_dir.angle()
	spr.global_position = origin + aim_dir * (vis_reach * 0.44)
	spr.modulate = Color(0.88, 0.98, 1.0, 0.94)
	add_child(spr)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(spr, "scale", Vector2(sf * 1.12, sf * 1.12), 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "modulate:a", 0.0, 0.22)
	tw.chain().tween_callback(spr.queue_free)


func _update_bolts(delta: float) -> void:
	if _bolts.is_empty():
		return
	var stats: Dictionary = _get_owner_stats()
	var crit_chance: float = float(stats.get("crit_chance", 0.0))
	var crit_mult: float = float(stats.get("crit_damage_multiplier", 1.3))
	var keep: Array[Dictionary] = []

	for b: Dictionary in _bolts:
		var ttl: float = float(b["ttl"]) - delta
		if ttl <= 0.0:
			continue
		b["ttl"] = ttl
		var dir: Vector2 = b["dir"] as Vector2
		var old_pos: Vector2 = b["pos"] as Vector2
		b["prev_pos"] = old_pos
		var pos: Vector2 = old_pos + dir * float(b["speed"]) * delta
		b["pos"] = pos

		var trail: Array = b["trail"] as Array
		trail.append(pos)
		if trail.size() > 6:
			trail.pop_front()

		var hit_ids: Dictionary = b["hit_ids"] as Dictionary
		var pierce_left: int = int(b["pierce"])
		for node_var: Variant in _get_candidate_enemies(pos, 26.0):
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
			var hit_r: float = 14.0 + _get_target_radius(enemy)
			if pos.distance_squared_to(enemy.global_position) <= hit_r * hit_r:
				hit_ids[eid] = true
				pierce_left -= 1
				var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
				var final_dmg: float = float(b["dmg"]) * (crit_mult if is_crit else 1.0)
				_deal_damage(enemy, final_dmg, dir * float(b["kb"]), is_crit or bool(b["finisher"]))
		b["pierce"] = pierce_left
		if pierce_left > 0:
			keep.append(b)
	_bolts = keep


func _update_slash_waves(delta: float) -> void:
	if _slash_waves.is_empty():
		return
	var keep: Array[Dictionary] = []
	for w: Dictionary in _slash_waves:
		var ttl: float = float(w["ttl"]) - delta
		if ttl > 0.0:
			w["ttl"] = ttl
			keep.append(w)
	_slash_waves = keep


func _deal_damage(enemy: Node2D, dmg: float, kb_vec: Vector2, is_heavy: bool) -> void:
	var is_breakable: bool = enemy.is_in_group("breakables")
	var died: bool = false
	if enemy is EnemyBase:
		died = (enemy as EnemyBase).take_damage(dmg, kb_vec)
	elif enemy.has_method("take_damage"):
		died = bool(enemy.call("take_damage", dmg, kb_vec))
	if run_state != null and not is_breakable:
		run_state.damage_dealt += dmg
	hit_landed.emit(enemy.global_position, dmg, is_heavy)
	if died and not is_breakable:
		enemy_killed.emit()


func _draw_world_fx() -> void:
	if _world_fx_node == null:
		return
	for w: Dictionary in _slash_waves:
		var ratio: float = clampf(float(w["ttl"]) / maxf(0.01, float(w["max_ttl"])), 0.0, 1.0)
		var origin: Vector2 = w["origin"] as Vector2
		var dir: Vector2 = w["dir"] as Vector2
		var reach: float = float(w["reach"]) * lerpf(1.06, 0.72, ratio)
		var ang: float = dir.angle()
		_world_fx_node.draw_arc(origin, reach, ang - 0.92, ang + 0.92, 18, Color(0.28, 0.96, 1.0, 0.85 * ratio), 6.0 * ratio + 1.5, true)
		_world_fx_node.draw_arc(origin, reach * 0.88, ang - 0.82, ang + 0.82, 16, Color(1.0, 0.86, 0.34, 0.90 * ratio), 3.0 * ratio + 1.0, true)

	var frac: float = Engine.get_physics_interpolation_fraction()
	for b: Dictionary in _bolts:
		var prev_pos: Vector2 = b.get("prev_pos", b["pos"]) as Vector2
		var pos: Vector2 = prev_pos.lerp(b["pos"] as Vector2, frac)
		var dir: Vector2 = b["dir"] as Vector2
		var trail: Array = b["trail"] as Array
		var is_finisher: bool = bool(b["finisher"])
		if trail.size() >= 1:
			var pts := PackedVector2Array()
			var last_idx: int = trail.size() - 1
			for idx: int in range(last_idx):
				pts.append(trail[idx] as Vector2)
			pts.append(pos)
			if pts.size() >= 2:
				_world_fx_node.draw_polyline(pts, Color(1.0, 0.84, 0.30, 0.78) if is_finisher else Color(0.24, 0.94, 1.0, 0.78), 5.6 if is_finisher else 3.6, true)
		var perp := Vector2(-dir.y, dir.x)
		var tip: Vector2 = pos + dir * (22.0 if is_finisher else 17.0)
		var base_l: Vector2 = pos - dir * (14.0 if is_finisher else 11.0) + perp * (6.0 if is_finisher else 4.5)
		var base_r: Vector2 = pos - dir * (14.0 if is_finisher else 11.0) - perp * (6.0 if is_finisher else 4.5)
		_world_fx_node.draw_colored_polygon(PackedVector2Array([tip, base_l, base_r]), Color(1.0, 0.88, 0.36, 0.98) if is_finisher else Color(0.26, 0.95, 1.0, 0.96))
		var inner_tip: Vector2 = pos + dir * (16.0 if is_finisher else 12.5)
		var inner_l: Vector2 = pos - dir * (9.0 if is_finisher else 7.0) + perp * (3.2 if is_finisher else 2.4)
		var inner_r: Vector2 = pos - dir * (9.0 if is_finisher else 7.0) - perp * (3.2 if is_finisher else 2.4)
		_world_fx_node.draw_colored_polygon(PackedVector2Array([inner_tip, inner_l, inner_r]), Color(0.95, 0.99, 1.0, 0.98))
		_world_fx_node.draw_circle(pos - dir * (8.5 if is_finisher else 6.5), 4.2 if is_finisher else 3.0, Color(1.0, 0.86, 0.34, 0.96))


func _find_aim_direction(stats: Dictionary) -> Vector2:
	var range_mult: float = float(stats.get("range_multiplier", 1.0))
	var search_range: float = weapon_data.range_px * range_mult * 1.45
	var nearest: Node2D = null
	var nearest_dist_sq: float = search_range * search_range
	var nearest_breakable: Node2D = null
	var nearest_breakable_dist_sq: float = search_range * search_range

	for node_var: Variant in _get_candidate_enemies(owner_sam.global_position, search_range):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not _is_target_alive(enemy):
			continue
		var d_sq: float = owner_sam.global_position.distance_squared_to(enemy.global_position)
		if enemy.is_in_group("breakables"):
			if d_sq < nearest_breakable_dist_sq:
				nearest_breakable_dist_sq = d_sq
				nearest_breakable = enemy
		elif d_sq < nearest_dist_sq:
			nearest_dist_sq = d_sq
			nearest = enemy

	var chosen: Node2D = nearest if nearest != null else nearest_breakable
	if chosen != null:
		var d: Vector2 = (chosen.global_position - owner_sam.global_position).normalized()
		if d.length_squared() > 0.001:
			return d
	if owner_sam.has_method("get_facing_direction"):
		return owner_sam.call("get_facing_direction") as Vector2
	return Vector2.RIGHT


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
