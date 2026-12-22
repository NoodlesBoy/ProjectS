class_name NeoAlly
extends Node2D

## Ally Neo — Fights alongside Sam in S8, S20, S21 (until sacrifice), S26, and S27.
## Uses official neo_sheet.png (768x576, 4x3) and fights with cyan S-Pen dashes & crescent slashes.

signal slash_hit(world_pos: Vector2, damage: float)
signal sacrifice_triggered()

const SHEET_PATH: String = "res://assets/sprites/neo_sheet.png"
const SLASH_TEXTURE_PATH: String = "res://assets/sprites/s_pen_slash.png"

@export var power_level: int = 1

var target_sam: Node2D = null
var run_state: RunState = null
var _enemy_grid: SpatialGrid = null
var _combat_enabled: bool = true

var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _attack_cd: float = 0.45
var _dash_timer: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _has_sprite: bool = false
var _slash_texture: Texture2D = null
var _slash_fx: Array[Dictionary] = []
var _world_fx: Node2D = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	z_index = 2
	ContactShadow.attach(self, 22.0, 8.0, 22.0, 0.52)
	if ResourceLoader.exists(SLASH_TEXTURE_PATH):
		_slash_texture = load(SLASH_TEXTURE_PATH) as Texture2D
	_world_fx = Node2D.new()
	_world_fx.name = "NeoAllyFX"
	_world_fx.top_level = true
	_world_fx.z_index = 6
	_world_fx.draw.connect(_draw_slash_fx)
	add_child(_world_fx)
	_setup_visuals()


func setup(p_sam: Node2D, p_enemy_grid: SpatialGrid = null, p_run_state: RunState = null, p_power_level: int = 1) -> void:
	target_sam = p_sam
	_enemy_grid = p_enemy_grid
	run_state = p_run_state
	power_level = maxi(1, p_power_level)
	_slash_fx.clear()
	_combat_enabled = true


func set_enemy_grid(grid: SpatialGrid) -> void:
	_enemy_grid = grid


func set_power_level(lvl: int) -> void:
	power_level = maxi(1, lvl)


func set_combat_enabled(enabled: bool) -> void:
	_combat_enabled = enabled


func trigger_sacrifice_sequence() -> void:
	_combat_enabled = false
	_slash_fx.append({"pos": global_position, "dir": Vector2.RIGHT, "reach": 86.0, "ttl": 0.45, "max_ttl": 0.45})
	if _world_fx != null:
		_world_fx.queue_redraw()
	sacrifice_triggered.emit()


func _setup_visuals() -> void:
	if sprite != null and ResourceLoader.exists(SHEET_PATH):
		var tex := load(SHEET_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			sprite.hframes = 4
			sprite.vframes = 3
			sprite.frame = 0
			var fw: float = maxf(16.0, float(tex.get_width()) / 4.0)
			var sf: float = 112.0 / fw
			sprite.scale = Vector2(sf, sf)
			sprite.offset = Vector2(0.0, -24.0 / sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			_has_sprite = true
			return
	_has_sprite = false
	if sprite != null:
		sprite.visible = false
	if fallback_visual != null:
		fallback_visual.visible = true


func _process(delta: float) -> void:
	var had_fx: bool = not _slash_fx.is_empty()
	_update_slash_fx(delta)
	if _world_fx != null and (had_fx or not _slash_fx.is_empty()):
		_world_fx.queue_redraw()


func _physics_process(delta: float) -> void:
	if not _combat_enabled:
		if _has_sprite and sprite != null:
			_anim_timer += delta
			if _anim_timer >= 0.22:
				_anim_timer = 0.0
				_anim_frame = (_anim_frame + 1) % 4
			sprite.frame = 8 + _anim_frame
		return

	var target: Node2D = _find_nearest_enemy(320.0)
	var move_dir: Vector2 = Vector2.ZERO
	if _dash_timer > 0.0:
		_dash_timer -= delta
		global_position += _dash_dir * 420.0 * delta
		if _has_sprite and sprite != null:
			sprite.frame = 6
	elif target != null:
		var to_t: Vector2 = target.global_position - global_position
		var dist: float = to_t.length()
		if dist > 68.0:
			move_dir = to_t / dist
			global_position += move_dir * (195.0 + float(power_level - 1) * 20.0) * delta
	elif target_sam != null and is_instance_valid(target_sam):
		var guard_pos: Vector2 = target_sam.global_position + Vector2(64.0, -16.0)
		var to_guard: Vector2 = guard_pos - global_position
		if to_guard.length() > 24.0:
			move_dir = to_guard.normalized()
			global_position += move_dir * 205.0 * delta

	if absf(move_dir.x) > 0.05:
		var flip_left: bool = move_dir.x < 0.0
		if _has_sprite and sprite != null:
			sprite.flip_h = flip_left
		elif fallback_visual != null:
			fallback_visual.scale.x = -1.0 if flip_left else 1.0

	if _has_sprite and sprite != null and _dash_timer <= 0.0:
		_anim_timer += delta
		if _anim_timer >= 0.14:
			_anim_timer = 0.0
			_anim_frame = (_anim_frame + 1) % 4
		sprite.frame = _anim_frame

	_attack_cd -= delta
	if _attack_cd <= 0.0 and target != null:
		var d: float = global_position.distance_to(target.global_position)
		if d <= 115.0:
			_attack_cd = maxf(0.45, 0.85 - float(power_level - 1) * 0.10)
			_perform_s_pen_slash((target.global_position - global_position).normalized())
		elif d <= 260.0:
			_attack_cd = 1.0
			_dash_dir = (target.global_position - global_position).normalized()
			_dash_timer = 0.18
			_perform_s_pen_slash(_dash_dir)


func _perform_s_pen_slash(aim_dir: Vector2) -> void:
	var dir: Vector2 = aim_dir.normalized() if aim_dir.length_squared() > 0.001 else Vector2.RIGHT
	if _has_sprite and sprite != null:
		sprite.flip_h = dir.x < -0.05
		sprite.frame = 5
	var reach: float = 112.0 + float(power_level - 1) * 14.0
	var vis_reach: float = minf(reach * 0.62, 86.0)
	var stage_dmg_scale: float = CampaignScaler.get_player_damage_multiplier(run_state.mission_id) if run_state != null else 1.0
	var dmg: float = (26.0 + float(power_level - 1) * 10.0) * stage_dmg_scale
	_slash_fx.append({"pos": global_position, "dir": dir, "reach": vis_reach, "ttl": 0.22, "max_ttl": 0.22})
	_spawn_slash_sprite(dir, vis_reach)

	var candidates: Array = _enemy_grid.query_radius(global_position, reach + 36.0) if _enemy_grid != null else (get_tree().get_nodes_in_group("enemies") if get_tree() != null else [])
	for item: Variant in candidates:
		if not (item is Node2D):
			continue
		var enemy := item as Node2D
		if not is_instance_valid(enemy) or enemy.is_in_group("breakables"):
			continue
		if enemy is EnemyBase and not (enemy as EnemyBase).is_alive():
			continue
		elif enemy.has_method("is_alive") and not bool(enemy.call("is_alive")):
			continue
		var to_e: Vector2 = enemy.global_position - global_position
		var dist: float = to_e.length()
		var er: float = (enemy as EnemyBase).collision_radius if enemy is EnemyBase else 18.0
		if dist <= reach + er and (dist <= er + 14.0 or absf(dir.angle_to(to_e / maxf(0.001, dist))) <= deg_to_rad(72.0)):
			if enemy is EnemyBase:
				(enemy as EnemyBase).take_damage(dmg, dir * 130.0)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", dmg, dir * 130.0)
			if run_state != null:
				run_state.damage_dealt += dmg
			slash_hit.emit(enemy.global_position, dmg)


func _spawn_slash_sprite(dir: Vector2, vis_reach: float) -> void:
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
	spr.rotation = dir.angle()
	spr.global_position = global_position + dir * (vis_reach * 0.44)
	spr.modulate = Color(0.84, 0.98, 1.0, 0.94)
	add_child(spr)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(spr, "scale", Vector2(sf * 1.10, sf * 1.10), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "modulate:a", 0.0, 0.20)
	tw.chain().tween_callback(spr.queue_free)


func _find_nearest_enemy(max_range: float) -> Node2D:
	var candidates: Array = _enemy_grid.query_radius(global_position, max_range) if _enemy_grid != null else (get_tree().get_nodes_in_group("enemies") if get_tree() != null else [])
	var best: Node2D = null
	var best_sq: float = max_range * max_range
	for item: Variant in candidates:
		if not (item is Node2D):
			continue
		var enemy := item as Node2D
		if not is_instance_valid(enemy) or enemy.is_in_group("breakables"):
			continue
		if enemy is EnemyBase and not (enemy as EnemyBase).is_alive():
			continue
		elif enemy.has_method("is_alive") and not bool(enemy.call("is_alive")):
			continue
		var d_sq: float = global_position.distance_squared_to(enemy.global_position)
		if d_sq < best_sq:
			best_sq = d_sq
			best = enemy
	return best


func _update_slash_fx(delta: float) -> void:
	if _slash_fx.is_empty():
		return
	var keep: Array[Dictionary] = []
	for fx: Dictionary in _slash_fx:
		var ttl: float = float(fx["ttl"]) - delta
		if ttl > 0.0:
			fx["ttl"] = ttl
			keep.append(fx)
	_slash_fx = keep


func _draw_slash_fx() -> void:
	if _world_fx == null:
		return
	for fx: Dictionary in _slash_fx:
		var ratio: float = clampf(float(fx["ttl"]) / maxf(0.01, float(fx["max_ttl"])), 0.0, 1.0)
		var pos: Vector2 = fx["pos"] as Vector2
		var dir: Vector2 = fx["dir"] as Vector2
		var r: float = float(fx["reach"]) * lerpf(1.04, 0.72, ratio)
		var ang: float = dir.angle()
		_world_fx.draw_arc(pos, r, ang - 1.15, ang + 1.15, 20, Color(0.24, 0.94, 1.0, 0.92 * ratio), 6.0 * ratio + 1.5, true)
		_world_fx.draw_arc(pos, r * 0.82, ang - 0.95, ang + 0.95, 16, Color(1.0, 0.86, 0.34, 0.85 * ratio), 2.5, true)
