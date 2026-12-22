class_name SBeamWeapon
extends Node2D

## Gươm S-Beam (S-Beam Energy Blade) — Unlocked from S3 milestone (perm_s3_s_beam).
## Auto-fires electric-cyan energy crescent slashes & waves at nearest enemy (or facing dir).

signal attack_started(aim_dir: Vector2)
signal hit_landed(world_pos: Vector2, damage: float, is_heavy: bool)
signal enemy_killed()

const WEAPON_ID: String = "weapon_s_beam"
const SLASH_TEXTURE_PATH: String = "res://assets/sprites/s_beam_slash.png"
const VFX_ATLAS_PATH: String = "res://assets/vfx/weapon_vfx_atlas.png"

var weapon_data: WeaponData = null
var run_state: RunState = null
var owner_sam: Node2D = null
var attacks_enabled: bool = false

var _cooldown_timer: float = 0.20
var _slash_texture: Texture2D = null
var _vfx_atlas: Texture2D = null
var _enemy_grid: SpatialGrid = null
var _cached_audio: Node = null
var _swing_sign: float = 1.0
var _astral_counter: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	weapon_data = CampaignCatalog.get_weapon(WEAPON_ID)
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


func _physics_process(delta: float) -> void:
	if not is_inside_tree() or not is_instance_valid(owner_sam) or not owner_sam.is_inside_tree():
		return
	if run_state == null or weapon_data == null or owner_sam.get("is_dead") == true:
		return
	if not attacks_enabled or not _is_unlocked():
		return

	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		var stats: Dictionary = _get_owner_stats()
		var cd_mult: float = float(stats.get("cooldown_multiplier", 1.0)) * float(stats.get("s_beam_cooldown_multiplier", 1.0))
		var cd: float = maxf(0.18, weapon_data.cooldown * cd_mult)
		if run_state.is_evolved("ult_s_beam"):
			cd = minf(cd, 0.42)
		_cooldown_timer = cd
		_perform_attack_cycle(stats)


func _get_owner_stats() -> Dictionary:
	if owner_sam is SamPlayer:
		return (owner_sam as SamPlayer)._get_stats()
	return run_state.get_computed_stats()


func _perform_attack_cycle(stats: Dictionary) -> void:
	if not is_inside_tree() or not is_instance_valid(owner_sam) or not owner_sam.is_inside_tree():
		return
	if run_state == null or weapon_data == null or owner_sam.get("is_dead") == true:
		return
	if not attacks_enabled or not _is_unlocked():
		return
	var aim_dir: Vector2 = _find_aim_direction(stats)
	_execute_sweep(aim_dir, stats)
	if run_state != null and run_state.is_evolved("ult_s_beam"):
		_astral_counter += 1
		_execute_sweep(aim_dir.rotated(deg_to_rad(35.0 * _swing_sign)), stats)
		_fire_astral_sword_wave(aim_dir, stats, (_astral_counter % 5) == 0)

	if not is_inside_tree() or not is_instance_valid(owner_sam) or not owner_sam.is_inside_tree():
		return
	var tree := get_tree()
	var extra_strikes: int = int(stats.get("extra_strikes", 0))
	if extra_strikes > 0 and tree != null:
		for i: int in range(extra_strikes):
			var angle_offset: float = 0.0 if (i % 2 == 0) else PI * 0.25
			var extra_dir: Vector2 = aim_dir.rotated(angle_offset)
			var delay: float = 0.10 * float(i + 1)
			tree.create_timer(delay, false).timeout.connect(
				func() -> void:
					if (
						is_instance_valid(self)
						and is_inside_tree()
						and is_instance_valid(owner_sam)
						and owner_sam.is_inside_tree()
						and run_state != null
						and weapon_data != null
						and attacks_enabled
						and _is_unlocked()
						and owner_sam.get("is_dead") != true
					):
						_execute_sweep(extra_dir, _get_owner_stats())
			)


func _find_aim_direction(stats: Dictionary) -> Vector2:
	if not is_inside_tree() or not is_instance_valid(owner_sam) or not owner_sam.is_inside_tree() or weapon_data == null:
		return Vector2.RIGHT
	var range_mult: float = float(stats.get("range_multiplier", 1.0)) * float(stats.get("s_beam_range_multiplier", 1.0))
	var search_range: float = weapon_data.range_px * range_mult * 3.0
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
	if not is_inside_tree() or not is_instance_valid(owner_sam) or not owner_sam.is_inside_tree():
		return
	if run_state == null or weapon_data == null or owner_sam.get("is_dead") == true:
		return
	if not _is_unlocked():
		return
	var range_mult: float = float(stats.get("range_multiplier", 1.0)) * float(stats.get("s_beam_range_multiplier", 1.0))
	var dmg_mult: float = float(stats.get("damage_multiplier", 1.0)) * float(stats.get("s_beam_damage_multiplier", 1.0))
	var arc_bonus: float = float(stats.get("arc_bonus_deg", 0.0)) + float(stats.get("s_beam_arc_bonus_deg", 0.0))

	var sweep_range: float = weapon_data.range_px * range_mult
	var sweep_arc_deg: float = minf(360.0, weapon_data.arc_deg + arc_bonus)
	var half_arc_rad: float = deg_to_rad(sweep_arc_deg * 0.5)
	var damage: float = weapon_data.base_damage * dmg_mult
	var knockback_force: float = weapon_data.knockback * float(stats.get("knockback_multiplier", 1.0))
	var crit_chance: float = float(stats.get("crit_chance", 0.0))
	var crit_mult: float = float(stats.get("crit_damage_multiplier", 1.3))

	attack_started.emit(aim_dir)
	_spawn_slash_visual(aim_dir, sweep_range, sweep_arc_deg)
	_play_swing_sfx_safe()

	var hit_count: int = 0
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
			var is_breakable: bool = enemy.is_in_group("breakables")
			var hit_pos: Vector2 = enemy.global_position
			var died: bool = false
			if enemy is EnemyBase:
				died = (enemy as EnemyBase).take_damage(hit_damage, kb_dir * knockback_force)
			elif enemy.has_method("take_damage"):
				died = bool(enemy.call("take_damage", hit_damage, kb_dir * knockback_force))
			if not is_breakable:
				run_state.damage_dealt += hit_damage
			hit_landed.emit(hit_pos, hit_damage, is_crit)
			if died and not is_breakable:
				enemy_killed.emit()

	if hit_count > 0:
		_play_hit_sfx_safe()
		if is_instance_valid(owner_sam) and owner_sam.has_method("add_shake"):
			owner_sam.call("add_shake", 2.4 if hit_count >= 3 else 1.2)


func _is_reduce_flash_enabled() -> bool:
	if not is_inside_tree():
		return false
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		var cp_settings: Variant = cp.get("settings")
		if cp_settings is Dictionary:
			var raw: Variant = (cp_settings as Dictionary).get("reduce_flash", false)
			if typeof(raw) == TYPE_BOOL:
				return raw as bool
	return false


func _spawn_slash_visual(aim_dir: Vector2, sweep_range: float, sweep_arc_deg: float) -> void:
	if not is_inside_tree():
		return
	var vis_sweep_range: float = minf(sweep_range, 136.0)
	var reduce_flash: bool = _is_reduce_flash_enabled()
	var vfx_style: String = NeonVfxLayer.get_active_vfx_style(get_tree())
	if vfx_style == "pixelfx" and sweep_arc_deg < 240.0:
		var tint := Color(0.88, 0.98, 1.0, 0.72 if reduce_flash else 0.98)
		PixelFxLibrary.spawn_oneshot(self, "sword_slash", aim_dir.normalized() * (vis_sweep_range * 0.35), vis_sweep_range * 1.25, aim_dir.angle(), _swing_sign < 0.0, 0.30, tint, 5)
		return
	var use_sprite: bool = (vfx_style == "sprite" or vfx_style == "hybrid")
	var use_neon: bool = (vfx_style == "neon" or vfx_style == "hybrid")
	var vis_radius: float = vis_sweep_range * 0.86

	var container := Node2D.new()
	container.z_index = 5
	container.rotation = aim_dir.angle() - 0.12 * _swing_sign
	container.scale = Vector2(0.78, 0.78)
	if use_neon:
		container.material = NeoTitanLighting.get_additive_material()
	add_child(container)

	if use_sprite and _vfx_atlas != null and sweep_arc_deg < 240.0:
		var spr := Sprite2D.new()
		spr.texture = _vfx_atlas
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.region_enabled = true
		spr.region_rect = Rect2(0.0, 64.0, 64.0, 64.0)
		var sf: float = (vis_sweep_range * 1.28) / 64.0
		spr.scale = Vector2(sf, sf * _swing_sign)
		spr.position = Vector2(vis_radius * 0.44, 0.0)
		spr.modulate = Color(0.75, 0.98, 1.0, 0.68 if reduce_flash else 0.96)
		container.add_child(spr)
		var anim_tw := create_tween()
		anim_tw.tween_method(func(f: int) -> void:
			if is_instance_valid(spr):
				spr.region_rect = Rect2(float(clampi(f, 0, 3)) * 64.0, 64.0, 64.0, 64.0)
		, 0, 3, 0.16)
	elif use_sprite and _slash_texture != null and sweep_arc_deg < 240.0:
		var spr := Sprite2D.new()
		spr.texture = _slash_texture
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _slash_texture.get_width() >= _slash_texture.get_height() * 2:
			spr.hframes = 2
			spr.vframes = 1
			spr.frame = 0 if _swing_sign > 0.0 else 1
		var frame_w: float = float(_slash_texture.get_width()) / float(maxi(1, spr.hframes))
		var scale_factor: float = (vis_sweep_range * 1.05) / maxf(16.0, frame_w)
		spr.scale = Vector2(scale_factor, scale_factor * _swing_sign)
		spr.position = Vector2(vis_radius * 0.44, 0.0)
		spr.modulate = Color(0.55, 0.96, 1.0, 0.68 if reduce_flash else 0.95)
		container.add_child(spr)

		var wave := _build_arc_line(vis_radius * 0.96, sweep_arc_deg, 2.5, Color(0.75, 0.98, 1.0, 0.50 if reduce_flash else 0.85))
		container.add_child(wave)
	else:
		var segments: int = clampi(int(sweep_arc_deg / 10.0), 8, 36)
		var half_rad: float = deg_to_rad(sweep_arc_deg * 0.5)

		# Layered electric-cyan crescent energy blade
		var poly := Polygon2D.new()
		var pts := PackedVector2Array()
		for i: int in range(segments + 1):
			var t: float = float(i) / float(segments)
			var ang: float = lerpf(-half_rad, half_rad, t)
			pts.append(Vector2(cos(ang), sin(ang)) * vis_radius)
		for i: int in range(segments, -1, -1):
			var t: float = float(i) / float(segments)
			var ang: float = lerpf(-half_rad, half_rad, t)
			var taper: float = sin(t * PI)
			var inner_r: float = lerpf(vis_radius * 0.90, vis_radius * 0.46, taper)
			pts.append(Vector2(cos(ang), sin(ang)) * inner_r)
		poly.polygon = pts
		poly.color = Color(0.16, 0.84, 1.0, 0.42 if reduce_flash else 0.72)
		container.add_child(poly)

		# Bright plasma blade edge
		var core_line := _build_arc_line(
			vis_radius * 0.88,
			sweep_arc_deg,
			4.0,
			Color(0.86, 0.99, 1.0, 0.58 if reduce_flash else 0.95)
		)
		container.add_child(core_line)

		# Inner energy wave arc
		var wave_line := _build_arc_line(
			vis_radius * 0.66,
			sweep_arc_deg * 0.85,
			2.2,
			Color(0.28, 0.68, 1.0, 0.38 if reduce_flash else 0.75)
		)
		container.add_child(wave_line)

	var end_rot: float = aim_dir.angle() + 0.10 * _swing_sign
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(container, "rotation", end_rot, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(container, "scale", Vector2(1.02, 1.02), 0.18)
	tw.tween_property(container, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(container.queue_free)
	_swing_sign = -_swing_sign


func _build_arc_line(radius: float, arc_deg: float, line_width: float, color: Color) -> Line2D:
	var line := Line2D.new()
	line.width = line_width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var segments: int = clampi(int(arc_deg / 10.0), 8, 36)
	var half_rad: float = deg_to_rad(arc_deg * 0.5)
	var pts := PackedVector2Array()
	for i: int in range(segments + 1):
		var t: float = float(i) / float(segments)
		var ang: float = lerpf(-half_rad, half_rad, t)
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	line.points = pts
	return line


func _fire_astral_sword_wave(aim_dir: Vector2, stats: Dictionary, is_nebula_burst: bool) -> void:
	if not is_inside_tree() or not is_instance_valid(owner_sam):
		return
	var origin: Vector2 = owner_sam.global_position
	var reach: float = 280.0 * float(stats.get("range_multiplier", 1.0))
	var dmg: float = weapon_data.base_damage * float(stats.get("damage_multiplier", 1.0)) * float(stats.get("s_beam_damage_multiplier", 1.0)) * (1.85 if is_nebula_burst else 1.15)
	for node_var: Variant in _get_candidate_enemies(origin + aim_dir * (reach * 0.5), reach * 0.65):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not is_instance_valid(enemy):
			continue
		if enemy is EnemyBase and not (enemy as EnemyBase).is_alive():
			continue
		var to_e: Vector2 = enemy.global_position - origin
		var proj: float = to_e.dot(aim_dir)
		if proj >= 0.0 and proj <= reach and absf(to_e.cross(aim_dir)) <= (68.0 if is_nebula_burst else 42.0):
			var died: bool = false
			if enemy is EnemyBase:
				died = (enemy as EnemyBase).take_damage(dmg, aim_dir * 110.0)
			elif enemy.has_method("take_damage"):
				died = bool(enemy.call("take_damage", dmg, aim_dir * 110.0))
			if not enemy.is_in_group("breakables"):
				run_state.damage_dealt += dmg
			hit_landed.emit(enemy.global_position, dmg, is_nebula_burst)
			if died and not enemy.is_in_group("breakables"):
				enemy_killed.emit()

	var reduce_flash: bool = _is_reduce_flash_enabled()
	var wave := Line2D.new()
	wave.top_level = true
	wave.z_index = 6
	wave.width = 14.0 if is_nebula_burst else 8.0
	wave.default_color = Color(1.0, 0.88, 0.36, 0.55 if reduce_flash else 0.92) if is_nebula_burst else Color(0.26, 0.94, 1.0, 0.52 if reduce_flash else 0.88)
	wave.points = PackedVector2Array([origin, origin + aim_dir * reach])
	add_child(wave)
	var tw := create_tween()
	tw.tween_property(wave, "modulate:a", 0.0, 0.22)
	tw.chain().tween_callback(wave.queue_free)

	if _vfx_atlas != null:
		var wspr := Sprite2D.new()
		wspr.top_level = true
		wspr.z_index = 7
		wspr.texture = _vfx_atlas
		wspr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		wspr.region_enabled = true
		wspr.region_rect = Rect2(128.0, 64.0, 64.0, 64.0) if is_nebula_burst else Rect2(64.0, 64.0, 64.0, 64.0)
		wspr.global_position = origin + aim_dir * 24.0
		wspr.rotation = aim_dir.angle()
		var ws: float = 1.30 if is_nebula_burst else 0.95
		wspr.scale = Vector2(ws, ws)
		wspr.modulate = Color(1.0, 0.90, 0.42, 0.65 if reduce_flash else 0.96) if is_nebula_burst else Color(0.55, 0.96, 1.0, 0.60 if reduce_flash else 0.94)
		add_child(wspr)
		var stw := create_tween()
		stw.set_parallel(true)
		stw.tween_property(wspr, "global_position", origin + aim_dir * reach, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		stw.tween_property(wspr, "modulate:a", 0.0, 0.24)
		stw.chain().tween_callback(wspr.queue_free)


func _has_audio_clip(audio_node: Node, clip_name: String) -> bool:
	var clips_var: Variant = audio_node.get("_clips")
	if clips_var is Dictionary:
		return (clips_var as Dictionary).has(clip_name)
	return false


func _play_swing_sfx_safe() -> void:
	var audio_node: Node = _cached_audio if is_instance_valid(_cached_audio) else (get_node_or_null("/root/AudioManager") if is_inside_tree() else null)
	if audio_node == null or not audio_node.has_method("play_sfx"):
		return
	if _has_audio_clip(audio_node, "s_beam_swing"):
		audio_node.call("play_sfx", "s_beam_swing")
	elif _has_audio_clip(audio_node, "electric_cleave"):
		audio_node.call("play_sfx", "electric_cleave", 0.10)
	else:
		audio_node.call("play_sfx", "crowbar_swing")


func _play_hit_sfx_safe() -> void:
	var audio_node: Node = _cached_audio if is_instance_valid(_cached_audio) else (get_node_or_null("/root/AudioManager") if is_inside_tree() else null)
	if audio_node == null or not audio_node.has_method("play_sfx"):
		return
	if _has_audio_clip(audio_node, "s_beam_hit"):
		audio_node.call("play_sfx", "s_beam_hit")
	else:
		audio_node.call("play_sfx", "crowbar_hit")
