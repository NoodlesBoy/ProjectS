class_name CrowbarWeapon
extends Node2D

## Maintenance Crowbar (Xà Beng bảo trì) — Sam's canon starting weapon in R&D Center.
## Auto-attacks nearest enemy (or facing direction), supports double strike, electric cleave, and execute haste.

signal attack_started(aim_dir: Vector2)
signal hit_landed(world_pos: Vector2, damage: float, is_heavy: bool)
signal enemy_killed()

const SLASH_TEXTURE_PATH: String = "res://assets/sprites/crowbar_slash.png"
const VFX_ATLAS_PATH: String = "res://assets/vfx/weapon_vfx_atlas.png"

var weapon_data: WeaponData = null
var run_state: RunState = null
var owner_sam: Node2D = null
var attacks_enabled: bool = true

var _cooldown_timer: float = 0.25
var _execute_haste_timer: float = 0.0
var _slash_texture: Texture2D = null
var _vfx_atlas: Texture2D = null
var _enemy_grid: SpatialGrid = null
var _cached_audio: Node = null


func _ready() -> void:
	weapon_data = CampaignCatalog.get_weapon("weapon_crowbar")
	if ResourceLoader.exists(SLASH_TEXTURE_PATH):
		_slash_texture = load(SLASH_TEXTURE_PATH) as Texture2D
	if ResourceLoader.exists(VFX_ATLAS_PATH):
		_vfx_atlas = load(VFX_ATLAS_PATH) as Texture2D
	_cached_audio = get_node_or_null("/root/AudioManager")


func setup(p_owner: Node2D, p_run_state: RunState) -> void:
	owner_sam = p_owner
	run_state = p_run_state


func set_enemy_grid(grid: SpatialGrid) -> void:
	_enemy_grid = grid


func _get_candidate_enemies(origin: Vector2, radius: float) -> Array:
	if _enemy_grid != null:
		return _enemy_grid.query_radius(origin, radius + 84.0)
	var tree := get_tree()
	return tree.get_nodes_in_group("enemies") if tree != null else []


func _physics_process(delta: float) -> void:
	if owner_sam == null or run_state == null or weapon_data == null or bool(owner_sam.get("is_dead")):
		return

	if _execute_haste_timer > 0.0:
		_execute_haste_timer -= delta
		if _execute_haste_timer <= 0.0:
			run_state.temp_modifiers.erase("attack_speed_pct")

	if not attacks_enabled:
		return

	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		var stats: Dictionary = _get_owner_stats()
		var cd: float = maxf(0.18, weapon_data.cooldown * float(stats["cooldown_multiplier"]))
		_cooldown_timer = cd
		_perform_attack_cycle(stats)


func _get_owner_stats() -> Dictionary:
	if owner_sam is SamPlayer:
		return (owner_sam as SamPlayer)._get_stats()
	return run_state.get_computed_stats()


func _perform_attack_cycle(stats: Dictionary) -> void:
	if not attacks_enabled:
		return
	var aim_dir: Vector2 = _find_aim_direction(stats)
	_execute_sweep(aim_dir, stats)

	var extra_strikes: int = int(stats.get("extra_strikes", 0))
	if extra_strikes > 0:
		for i: int in range(extra_strikes):
			var angle_offset: float = PI if (i % 2 == 0) else (PI * 0.5)
			var extra_dir: Vector2 = aim_dir.rotated(angle_offset)
			var delay: float = 0.09 * float(i + 1)
			get_tree().create_timer(delay, false).timeout.connect(
				func() -> void:
					if is_instance_valid(self) and is_inside_tree() and is_instance_valid(owner_sam) and owner_sam.is_inside_tree() and run_state != null and attacks_enabled and not bool(owner_sam.get("is_dead")):
						_execute_sweep(extra_dir, _get_owner_stats())
			)


func _find_aim_direction(stats: Dictionary) -> Vector2:
	var search_range: float = weapon_data.range_px * float(stats["range_multiplier"]) * 3.0
	var nearest: Node2D = null
	var nearest_dist_sq: float = search_range * search_range
	var nearest_breakable: Node2D = null
	var nearest_breakable_dist_sq: float = search_range * search_range

	var candidates: Array = _get_candidate_enemies(owner_sam.global_position, search_range)
	for node_var: Variant in candidates:
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not is_instance_valid(enemy):
			continue
		if enemy is EnemyBase:
			if not (enemy as EnemyBase).is_alive():
				continue
		elif enemy.has_method("is_alive") and not bool(enemy.call("is_alive")):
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
		var dir: Vector2 = (chosen.global_position - owner_sam.global_position).normalized()
		if dir.length_squared() > 0.001:
			return dir

	if owner_sam.has_method("get_facing_direction"):
		return owner_sam.call("get_facing_direction") as Vector2
	return Vector2.RIGHT


func _execute_sweep(aim_dir: Vector2, stats: Dictionary) -> void:
	var is_evolved: bool = run_state != null and run_state.is_evolved("ult_crowbar")
	var cb_range_mult: float = float(stats.get("crowbar_range_multiplier", 1.0))
	var cb_dmg_mult: float = float(stats.get("crowbar_damage_multiplier", 1.0))
	var sweep_range: float = weapon_data.range_px * float(stats["range_multiplier"]) * cb_range_mult * (1.22 if is_evolved else 1.0)
	var sweep_arc_deg: float = 360.0 if is_evolved else minf(360.0, weapon_data.arc_deg + float(stats["arc_bonus_deg"]))
	var half_arc_rad: float = deg_to_rad(sweep_arc_deg * 0.5)
	var damage: float = weapon_data.base_damage * float(stats["damage_multiplier"]) * cb_dmg_mult * (1.35 if is_evolved else 1.0)
	var knockback_force: float = weapon_data.knockback * float(stats["knockback_multiplier"])
	var crit_chance: float = float(stats.get("crit_chance", 0.0))
	var crit_mult: float = float(stats.get("crit_damage_multiplier", 1.3))

	attack_started.emit(aim_dir)
	_spawn_slash_visual(aim_dir, sweep_range, sweep_arc_deg, is_evolved)
	_play_sfx_safe("crowbar_swing")
	if is_evolved:
		_fire_arc_breaker_wave(aim_dir, damage * 0.85, stats)

	var hit_count: int = 0
	var killed_any: bool = false
	var origin: Vector2 = owner_sam.global_position

	var candidates: Array = _get_candidate_enemies(origin, sweep_range)
	for node_var: Variant in candidates:
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not is_instance_valid(enemy):
			continue

		var enemy_radius: float = 14.0
		if enemy is EnemyBase:
			var eb := enemy as EnemyBase
			if not eb.is_alive():
				continue
			enemy_radius = eb.collision_radius
		else:
			if enemy.has_method("is_alive") and not bool(enemy.call("is_alive")):
				continue
			var r_val: Variant = enemy.get("collision_radius")
			if r_val != null:
				enemy_radius = float(r_val)

		var to_enemy: Vector2 = enemy.global_position - origin
		var max_r: float = sweep_range + enemy_radius
		var dist_sq: float = to_enemy.length_squared()
		if dist_sq > max_r * max_r:
			continue

		var dist: float = sqrt(dist_sq)
		var in_arc: bool = sweep_arc_deg >= 355.0 or dist <= enemy_radius + 10.0
		if not in_arc:
			var angle_diff: float = absf(aim_dir.angle_to(to_enemy / maxf(0.001, dist)))
			in_arc = angle_diff <= half_arc_rad

		if in_arc:
			hit_count += 1
			var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
			var hit_damage: float = damage * crit_mult if is_crit else damage
			var kb_dir: Vector2 = (to_enemy / dist) if dist > 1.0 else aim_dir
			var died: bool = false
			if enemy is EnemyBase:
				died = (enemy as EnemyBase).take_damage(hit_damage, kb_dir * knockback_force)
			elif enemy.has_method("take_damage"):
				died = bool(enemy.call("take_damage", hit_damage, kb_dir * knockback_force))
			var is_breakable: bool = enemy.is_in_group("breakables")
			if not is_breakable:
				run_state.damage_dealt += hit_damage
			hit_landed.emit(enemy.global_position, hit_damage, is_crit)
			if died and not is_breakable:
				killed_any = true
				enemy_killed.emit()

	# Sốc Điện Lan (upg_crowbar_cleave): >= 3 hits (or every swing when evolved) triggers electric AOE burst
	var cleave_level: int = int(stats.get("cleave_level", 0))
	if cleave_level > 0 and (hit_count >= 3 or is_evolved):
		_trigger_electric_cleave(origin, sweep_range * 1.45, cleave_level, stats)

	# Khai Phá Kết Liễu (upg_crowbar_execute): kill grants temporary attack speed buff
	var execute_haste: float = float(stats.get("execute_haste_pct", 0.0))
	if killed_any and execute_haste > 0.0:
		run_state.temp_modifiers["attack_speed_pct"] = execute_haste
		_execute_haste_timer = 2.5 * float(stats.get("duration_multiplier", 1.0))

	if hit_count > 0:
		_play_sfx_safe("crowbar_hit")
		if owner_sam.has_method("add_shake"):
			owner_sam.call("add_shake", 2.8 if hit_count >= 3 else 1.4)


func _trigger_electric_cleave(origin: Vector2, radius: float, cleave_level: int, stats: Dictionary) -> void:
	var aoe_damage: float = 12.0 * float(cleave_level) * float(stats["damage_multiplier"])
	var crit_chance: float = float(stats.get("crit_chance", 0.0))
	var crit_mult: float = float(stats.get("crit_damage_multiplier", 1.3))
	_spawn_cleave_visual(radius)
	_play_sfx_safe("electric_cleave")

	var radius_sq: float = radius * radius
	var candidates: Array = _get_candidate_enemies(origin, radius)
	for node_var: Variant in candidates:
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not is_instance_valid(enemy):
			continue
		if enemy is EnemyBase:
			if not (enemy as EnemyBase).is_alive():
				continue
		elif enemy.has_method("is_alive") and not bool(enemy.call("is_alive")):
			continue
		if origin.distance_squared_to(enemy.global_position) <= radius_sq:
			var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
			var hit_aoe: float = aoe_damage * crit_mult if is_crit else aoe_damage
			var died: bool = false
			if enemy is EnemyBase:
				died = (enemy as EnemyBase).take_damage(hit_aoe, Vector2.ZERO)
			elif enemy.has_method("take_damage"):
				died = bool(enemy.call("take_damage", hit_aoe, Vector2.ZERO))
			run_state.damage_dealt += hit_aoe
			hit_landed.emit(enemy.global_position, hit_aoe, is_crit)
			if died:
				enemy_killed.emit()


func _fire_arc_breaker_wave(aim_dir: Vector2, wave_dmg: float, stats: Dictionary) -> void:
	var origin: Vector2 = owner_sam.global_position
	var reach: float = 140.0 * float(stats.get("range_multiplier", 1.0))
	var crit_chance: float = float(stats.get("crit_chance", 0.0))
	var crit_mult: float = float(stats.get("crit_damage_multiplier", 1.3))
	for node_var: Variant in _get_candidate_enemies(origin + aim_dir * (reach * 0.5), reach * 0.75):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not is_instance_valid(enemy):
			continue
		if enemy is EnemyBase and not (enemy as EnemyBase).is_alive():
			continue
		var to_e: Vector2 = enemy.global_position - origin
		var proj: float = to_e.dot(aim_dir)
		if proj >= 0.0 and proj <= reach and absf(to_e.cross(aim_dir)) <= 44.0:
			var is_crit: bool = crit_chance > 0.0 and randf() < crit_chance
			var d: float = wave_dmg * crit_mult if is_crit else wave_dmg
			var died: bool = false
			if enemy is EnemyBase:
				died = (enemy as EnemyBase).take_damage(d, aim_dir * 95.0)
			elif enemy.has_method("take_damage"):
				died = bool(enemy.call("take_damage", d, aim_dir * 95.0))
			if not enemy.is_in_group("breakables"):
				run_state.damage_dealt += d
			hit_landed.emit(enemy.global_position, d, is_crit)
			if died and not enemy.is_in_group("breakables"):
				enemy_killed.emit()

	var wave_fx := Line2D.new()
	wave_fx.top_level = true
	wave_fx.z_index = 6
	wave_fx.width = 5.0
	wave_fx.default_color = Color(0.55, 0.98, 1.0, 0.95)
	wave_fx.points = PackedVector2Array([origin, origin + aim_dir * reach])
	add_child(wave_fx)
	var tw := create_tween()
	tw.tween_property(wave_fx, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(wave_fx.queue_free)


func _spawn_slash_visual(aim_dir: Vector2, sweep_range: float, sweep_arc_deg: float, is_evolved: bool = false) -> void:
	var vfx_style: String = NeonVfxLayer.get_active_vfx_style(get_tree())
	if vfx_style == "pixelfx":
		if is_evolved:
			PixelFxLibrary.spawn_oneshot(self, "spin_slash", Vector2.ZERO, sweep_range * 2.25, aim_dir.angle(), false, 0.36, Color.WHITE, 5)
		else:
			PixelFxLibrary.spawn_oneshot(self, "double_slash", aim_dir.normalized() * (sweep_range * 0.32), sweep_range * 1.65, aim_dir.angle(), false, 0.32, Color.WHITE, 5)
		return
	var use_sprite: bool = (vfx_style == "sprite" or vfx_style == "hybrid")
	var use_neon: bool = (vfx_style == "neon" or vfx_style == "hybrid")

	var container := Node2D.new()
	container.rotation = aim_dir.angle()
	container.z_index = 5
	if use_neon:
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		container.material = add_mat
	add_child(container)

	var main_col: Color = Color(1.0, 0.34, 0.42, 0.84) if is_evolved else Color(0.28, 0.88, 1.0, 0.72)
	var edge_col: Color = Color(1.0, 0.98, 1.0, 1.0) if use_neon else Color(0.75, 0.99, 1.0, 0.98)

	if use_sprite and _slash_texture != null and sweep_arc_deg < 240.0 and not is_evolved:
		var spr := Sprite2D.new()
		spr.texture = _slash_texture
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _slash_texture.get_width() >= 128 else CanvasItem.TEXTURE_FILTER_LINEAR
		var scale_factor: float = (sweep_range * 1.25) / maxf(16.0, float(_slash_texture.get_width()))
		spr.scale = Vector2(scale_factor, scale_factor)
		spr.position = Vector2(sweep_range * 0.42, 0.0)
		spr.modulate = Color(0.68, 0.96, 1.0, 0.92)
		container.add_child(spr)
	elif use_sprite and _vfx_atlas != null:
		var spr := Sprite2D.new()
		spr.texture = _vfx_atlas
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		spr.region_enabled = true
		spr.region_rect = Rect2(0.0, 0.0, 64.0, 64.0)
		var target_px: float = sweep_range * (2.15 if is_evolved else 1.55)
		var sf: float = target_px / 64.0
		spr.scale = Vector2(sf, sf)
		spr.position = Vector2.ZERO if is_evolved else Vector2(sweep_range * 0.42, 0.0)
		spr.modulate = Color(1.0, 0.55, 0.72, 0.96) if is_evolved else Color(0.78, 0.98, 1.0, 0.95)
		container.add_child(spr)
		var anim_tw := create_tween()
		anim_tw.tween_method(func(f: int) -> void:
			if is_instance_valid(spr):
				spr.region_rect = Rect2(float(clampi(f, 0, 3)) * 64.0, 0.0, 64.0, 64.0)
		, 0, 3, 0.16)

	var poly := Polygon2D.new()
	var pts := PackedVector2Array()
	var segments: int = clampi(int(sweep_arc_deg / 10.0), 8, 36)
	var half_rad: float = deg_to_rad(sweep_arc_deg * 0.5)
	for i: int in range(segments + 1):
		var t: float = float(i) / float(segments)
		var ang: float = lerpf(-half_rad, half_rad, t)
		pts.append(Vector2(cos(ang), sin(ang)) * sweep_range)
	for i: int in range(segments, -1, -1):
		var t: float = float(i) / float(segments)
		var ang: float = lerpf(-half_rad, half_rad, t)
		var inner_r: float = sweep_range * (0.58 if is_evolved else lerpf(0.86, 0.44, sin(t * PI)))
		pts.append(Vector2(cos(ang), sin(ang)) * inner_r)
	poly.polygon = pts
	poly.color = main_col
	container.add_child(poly)

	var core_arc := Line2D.new()
	core_arc.width = 4.2 if is_evolved else 3.0
	core_arc.default_color = edge_col
	core_arc.joint_mode = Line2D.LINE_JOINT_ROUND
	var arc_pts := PackedVector2Array()
	for i: int in range(segments + 1):
		var t: float = float(i) / float(segments)
		var ang: float = lerpf(-half_rad, half_rad, t)
		arc_pts.append(Vector2(cos(ang), sin(ang)) * (sweep_range * 0.94))
	core_arc.points = arc_pts
	container.add_child(core_arc)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(container, "modulate:a", 0.0, 0.18)
	tw.tween_property(container, "scale", Vector2(1.14, 1.14), 0.18)
	tw.chain().tween_callback(container.queue_free)


func _spawn_cleave_visual(radius: float) -> void:
	if NeonVfxLayer.get_active_vfx_style(get_tree()) == "pixelfx":
		PixelFxLibrary.spawn_oneshot(self, "plasma_explosion", Vector2.ZERO, radius * 2.15, 0.0, false, 0.38, Color(1.0, 0.68, 0.42, 0.96), 5)
		return
	var ring := Line2D.new()
	ring.width = 4.0
	ring.default_color = Color(0.45, 0.95, 1.0, 0.9)
	ring.closed = true
	var pts := PackedVector2Array()
	for i: int in range(24):
		var ang: float = TAU * float(i) / 24.0
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	ring.points = pts
	ring.scale = Vector2(0.35, 0.35)
	add_child(ring)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.24)
	tw.chain().tween_callback(ring.queue_free)


func _play_sfx_safe(sfx_name: String) -> void:
	var audio_node: Node = _cached_audio if is_instance_valid(_cached_audio) else get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", sfx_name)
