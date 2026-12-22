class_name FAlly
extends Node2D

## Ally F — Cybernetic butterfly-wing ally rescued in S10 and upgraded in S23+.
## Uses f_sheet.png (768x576, 4x3) and f_upgraded_sheet.png when is_upgraded = true.

signal bolt_hit(world_pos: Vector2, damage: float)

const SHEET_PATH: String = "res://assets/sprites/f_sheet.png"
const UPGRADED_SHEET_PATH: String = "res://assets/sprites/f_upgraded_sheet.png"

@export var is_upgraded: bool = false

var target_sam: Node2D = null
var run_state: RunState = null
var _enemy_grid: SpatialGrid = null
var _combat_enabled: bool = true

var _hover_phase: float = 0.0
var _prev_hover_phase: float = 0.0
var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _fire_timer: float = 0.35
var _has_sprite: bool = false
var _bolts: Array[Dictionary] = []
var _world_fx: Node2D = null
var _had_bolts_drawn: bool = false
var _query_buf: Array = []

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	z_index = 2
	ContactShadow.attach(self, 20.0, 7.0, 20.0, 0.44)
	_world_fx = Node2D.new()
	_world_fx.name = "FAllyBoltsFX"
	_world_fx.top_level = true
	_world_fx.z_index = 6
	_world_fx.draw.connect(_draw_bolts)
	add_child(_world_fx)
	_refresh_sprite()


func setup(p_sam: Node2D, p_enemy_grid: SpatialGrid = null, p_run_state: RunState = null, p_upgraded: bool = false) -> void:
	target_sam = p_sam
	_enemy_grid = p_enemy_grid
	run_state = p_run_state
	is_upgraded = p_upgraded
	_bolts.clear()
	_refresh_sprite()


func set_enemy_grid(grid: SpatialGrid) -> void:
	_enemy_grid = grid


func set_combat_enabled(enabled: bool) -> void:
	_combat_enabled = enabled


func set_upgraded(enabled: bool) -> void:
	if is_upgraded == enabled and _has_sprite:
		return
	is_upgraded = enabled
	_refresh_sprite()
	queue_redraw()


func _refresh_sprite() -> void:
	if sprite == null:
		return
	var chosen_path: String = UPGRADED_SHEET_PATH if (is_upgraded and ResourceLoader.exists(UPGRADED_SHEET_PATH)) else SHEET_PATH
	if ResourceLoader.exists(chosen_path):
		var tex := load(chosen_path) as Texture2D
		if tex != null:
			sprite.texture = tex
			sprite.hframes = 4
			sprite.vframes = 3
			sprite.frame = 0
			var fh: float = maxf(16.0, float(tex.get_height()) / 3.0)
			var sf: float = 96.0 / fh
			sprite.scale = Vector2(sf, sf)
			sprite.offset = Vector2(0.0, -20.0 / sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if fh >= 96.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			_has_sprite = true
			return
	_has_sprite = false
	sprite.visible = false
	if fallback_visual != null:
		fallback_visual.visible = true


func _process(_delta: float) -> void:
	if is_upgraded:
		queue_redraw()
	if _world_fx != null and (not _bolts.is_empty() or _had_bolts_drawn):
		_had_bolts_drawn = not _bolts.is_empty()
		_world_fx.queue_redraw()


func _physics_process(delta: float) -> void:
	_prev_hover_phase = _hover_phase
	_hover_phase += delta * 3.8
	_update_bolts(delta)

	if target_sam != null and is_instance_valid(target_sam):
		var facing_sign: float = -1.0 if (target_sam.get("facing_dir") is Vector2 and (target_sam.get("facing_dir") as Vector2).x < 0.0) else 1.0
		var desired_pos: Vector2 = target_sam.global_position + Vector2(-54.0 * facing_sign, -26.0 + sin(_hover_phase) * 7.0)
		global_position = global_position.lerp(desired_pos, minf(1.0, delta * 5.8))
		var dx: float = target_sam.global_position.x - global_position.x
		if absf(dx) > 8.0:
			var flip_left: bool = dx < 0.0
			if _has_sprite and sprite != null:
				sprite.flip_h = flip_left
			elif fallback_visual != null:
				fallback_visual.scale.x = -1.0 if flip_left else 1.0

	if _has_sprite and sprite != null:
		_anim_timer += delta
		if _anim_timer >= 0.14:
			_anim_timer = 0.0
			_anim_frame = (_anim_frame + 1) % 4
		sprite.frame = _anim_frame

	if not _combat_enabled:
		return

	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_timer = 0.36 if is_upgraded else 0.56
		_fire_sonic_bolts()


func _fire_sonic_bolts() -> void:
	var target: Node2D = _find_nearest_enemy(360.0 if is_upgraded else 300.0)
	if target == null:
		return
	var dir: Vector2 = (target.global_position - global_position).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT
	if _has_sprite and sprite != null:
		sprite.flip_h = dir.x < -0.05
	var stage_dmg_scale: float = CampaignScaler.get_player_damage_multiplier(run_state.mission_id) if run_state != null else 1.0
	var dmg: float = (34.0 if is_upgraded else 19.0) * stage_dmg_scale
	var count: int = 2 if is_upgraded else 1
	for i: int in range(count):
		var spread: float = (float(i) - float(count - 1) * 0.5) * 0.16
		var shot_dir: Vector2 = dir.rotated(spread)
		var spawn_pos: Vector2 = global_position + shot_dir * 16.0
		_bolts.append({
			"pos": spawn_pos,
			"prev_pos": spawn_pos,
			"dir": shot_dir,
			"speed": 620.0 if is_upgraded else 520.0,
			"ttl": 0.95,
			"dmg": dmg
		})


func _find_nearest_enemy(max_range: float) -> Node2D:
	var candidates: Array = _query_buf
	if _enemy_grid != null:
		_enemy_grid.query_radius_into(global_position, max_range, _query_buf)
	elif get_tree() != null:
		candidates = get_tree().get_nodes_in_group("enemies")
	else:
		_query_buf.clear()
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


func _update_bolts(delta: float) -> void:
	if _bolts.is_empty():
		return
	var keep: Array[Dictionary] = []
	for b: Dictionary in _bolts:
		var ttl: float = float(b["ttl"]) - delta
		if ttl <= 0.0:
			continue
		b["ttl"] = ttl
		var dir: Vector2 = b["dir"] as Vector2
		var cur_pos: Vector2 = b["pos"] as Vector2
		b["prev_pos"] = cur_pos
		var pos: Vector2 = cur_pos + dir * float(b["speed"]) * delta
		b["pos"] = pos

		var hit: Node2D = null
		var candidates: Array = _query_buf
		if _enemy_grid != null:
			_enemy_grid.query_radius_into(pos, 26.0, _query_buf)
		elif get_tree() != null:
			candidates = get_tree().get_nodes_in_group("enemies")
		else:
			_query_buf.clear()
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
			var er: float = (enemy as EnemyBase).collision_radius if enemy is EnemyBase else 18.0
			if pos.distance_squared_to(enemy.global_position) <= (12.0 + er) * (12.0 + er):
				hit = enemy
				break

		if hit != null:
			var dmg: float = float(b["dmg"])
			if hit is EnemyBase:
				(hit as EnemyBase).take_damage(dmg, dir * 85.0)
			elif hit.has_method("take_damage"):
				hit.call("take_damage", dmg, dir * 85.0)
			if run_state != null:
				run_state.damage_dealt += dmg
			bolt_hit.emit(hit.global_position, dmg)
		else:
			keep.append(b)
	_bolts = keep


func _draw() -> void:
	if is_upgraded:
		var phase: float = lerpf(_prev_hover_phase, _hover_phase, Engine.get_physics_interpolation_fraction())
		var pulse: float = 0.5 + 0.5 * sin(phase * 1.4)
		draw_arc(Vector2.ZERO, 28.0 + pulse * 4.0, 0.0, TAU, 24, Color(1.0, 0.42, 0.78, 0.45), 2.2)


func _draw_bolts() -> void:
	if _world_fx == null:
		return
	var frac: float = Engine.get_physics_interpolation_fraction()
	for b: Dictionary in _bolts:
		var raw_pos: Vector2 = b["pos"] as Vector2
		var prev_pos: Vector2 = b.get("prev_pos", raw_pos) as Vector2
		var pos: Vector2 = prev_pos.lerp(raw_pos, frac)
		var dir: Vector2 = b["dir"] as Vector2
		var outer_col: Color = Color(1.0, 0.84, 0.42, 0.92) if is_upgraded else Color(1.0, 0.34, 0.72, 0.92)
		_world_fx.draw_line(pos - dir * 12.0, pos + dir * 6.0, outer_col, 4.5, true)
		_world_fx.draw_circle(pos, 4.2, Color(1.0, 0.65, 0.92, 0.95))
