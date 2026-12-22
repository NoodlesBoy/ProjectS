class_name EnemyBase
extends CharacterBody2D

## Base enemy supporting chaser, runner, heavy, and ranged turret probe (with telegraph ring).
## Collision layer 3 (4), mask 1|3 (5: World + Enemy).

signal died(enemy: Node2D, world_pos: Vector2, xp_value: int)

const PROJECTILE_SCENE: PackedScene = preload("res://combat/projectiles/enemy_projectile.tscn")
const HIT_FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const ELITE_OUTLINE_SHADER_PATH: String = "res://shaders/elite_outline.gdshader"

static var _shape_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}
static var _cached_flash_shader: Shader = null
static var _cached_elite_shader: Shader = null
static var _cached_elite_material: ShaderMaterial = null
static var _cached_reduce_flash: bool = false
static var _settings_cache_init: bool = false

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual

var enemy_data: EnemyData = null
var target_sam: Node2D = null
var hp: float = 30.0
var max_hp: float = 30.0
var collision_radius: float = 14.0

var _is_dead: bool = false
var _knockback_vel: Vector2 = Vector2.ZERO
var _contact_cd: float = 0.0
var _weave_phase: float = 0.0
var _fire_timer: float = 1.6
var _is_telegraphing: bool = false
var _telegraph_timer: float = 0.0
var _telegraph_duration: float = 0.65
var _telegraph_aim_dir: Vector2 = Vector2.RIGHT
var _charge_state: int = 0 # 0=chase, 1=telegraph, 2=charging, 3=recover
var _charge_timer: float = 0.0
var _charge_cd: float = 3.2
var _charge_dir: Vector2 = Vector2.RIGHT
var _flock_flyby: bool = false
var _flock_dir: Vector2 = Vector2.RIGHT
var _flock_speed: float = 195.0
var _flock_ttl: float = 0.0
var _is_elite: bool = false
var _hp_mult: float = 1.0
var _speed_mult: float = 1.0
var _diff_hp_mult: float = 1.0
var _diff_speed_mult: float = 1.0
var _diff_damage_mult: float = 1.0
var _campaign_hp_mult: float = 1.0
var _campaign_dmg_mult: float = 1.0
var _vulnerability_mult: float = 1.0
var _vulnerability_timer: float = 0.0
var _has_sprite: bool = false
var _hit_flash_material: ShaderMaterial = null

var _pool_ref: WeakRef = null
var _projectile_pool: ObjectPool = null
var _enemy_grid: SpatialGrid = null
var _arena_bounds_half: Vector2 = Vector2.ZERO
var _obstacle_rects: Array[Rect2] = []
var _horizontal_unbounded: bool = false
var _vertical_unbounded: bool = false
var _flash_tween: Tween = null
var _death_tween: Tween = null
var _flash_timer: float = 0.0
var _death_timer: float = 0.0
var _anim_timer: float = 0.0
var _anim_hframes: int = 1
var _cached_audio: Node = null
var _cached_cp: Node = null
var _obs_slide_rect: Rect2 = Rect2()
var _obs_slide_sign: float = 0.0
var _obs_slide_ttl: float = 0.0
var _cached_sep_vel: Vector2 = Vector2.ZERO
var _sep_phase: int = 0
var _obstacle_aabb: Rect2 = Rect2()
var _has_obstacles: bool = false


func _ready() -> void:
	if not is_in_group("enemies"):
		add_to_group("enemies")
	set_process(false)
	_cached_audio = get_node_or_null("/root/AudioManager")
	_cached_cp = get_node_or_null("/root/CampaignProgress")
	_ensure_settings_cache()


static func _refresh_settings_cache() -> void:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree and (ml as SceneTree).root != null:
		var cp: Node = (ml as SceneTree).root.get_node_or_null("CampaignProgress")
		if cp != null:
			var cp_settings: Variant = cp.get("settings")
			if cp_settings is Dictionary:
				var raw_rf: Variant = (cp_settings as Dictionary).get("reduce_flash", false)
				if typeof(raw_rf) == TYPE_BOOL:
					_cached_reduce_flash = raw_rf as bool
					return
	_cached_reduce_flash = false


func _ensure_settings_cache() -> void:
	if _settings_cache_init:
		return
	_settings_cache_init = true
	_refresh_settings_cache()
	var cp: Node = _cached_cp if is_instance_valid(_cached_cp) else (get_node_or_null("/root/CampaignProgress") if is_inside_tree() else null)
	if cp == null:
		var ml: MainLoop = Engine.get_main_loop()
		if ml is SceneTree and (ml as SceneTree).root != null:
			cp = (ml as SceneTree).root.get_node_or_null("CampaignProgress")
	if cp != null and cp.has_signal("progress_changed") and not cp.is_connected("progress_changed", _refresh_settings_cache):
		cp.connect("progress_changed", _refresh_settings_cache)


func set_pool(pool: ObjectPool) -> void:
	_pool_ref = weakref(pool) if pool != null else null


func is_pooled() -> bool:
	return _pool_ref != null and _pool_ref.get_ref() != null


func release_to_pool() -> void:
	if is_pooled():
		var pool: Object = _pool_ref.get_ref()
		if pool != null and pool.has_method("release"):
			pool.call("release", self)
			return
	queue_free()


func set_projectile_pool(pool: ObjectPool) -> void:
	_projectile_pool = pool


func _is_grid_managed() -> bool:
	return _enemy_grid != null and _arena_bounds_half.x > 0.0 and _arena_bounds_half.y > 0.0


func _sync_physics_broadphase_mode() -> void:
	if _is_dead:
		collision_layer = 0
		collision_mask = 0
		if collision_shape != null:
			if Engine.is_in_physics_frame():
				collision_shape.set_deferred("disabled", true)
			else:
				collision_shape.disabled = true
		return
	if _is_grid_managed():
		collision_layer = 0
		collision_mask = 0
		if collision_shape != null:
			if Engine.is_in_physics_frame():
				collision_shape.set_deferred("disabled", true)
			else:
				collision_shape.disabled = true
	else:
		collision_layer = 4
		collision_mask = 1 if _enemy_grid != null else 5
		if collision_shape != null:
			if Engine.is_in_physics_frame():
				collision_shape.set_deferred("disabled", false)
			else:
				collision_shape.disabled = false


func set_enemy_grid(grid: SpatialGrid) -> void:
	_enemy_grid = grid
	_sync_physics_broadphase_mode()


func set_arena_constraints(bounds_half: Vector2, obstacles: Array[Rect2], horizontal_unbounded: bool = false, vertical_unbounded: bool = false) -> void:
	_arena_bounds_half = bounds_half
	_obstacle_rects = obstacles
	_horizontal_unbounded = horizontal_unbounded
	_vertical_unbounded = vertical_unbounded
	_has_obstacles = not _obstacle_rects.is_empty()
	if _has_obstacles:
		var min_x: float = _obstacle_rects[0].position.x
		var min_y: float = _obstacle_rects[0].position.y
		var max_x: float = _obstacle_rects[0].end.x
		var max_y: float = _obstacle_rects[0].end.y
		for i: int in range(1, _obstacle_rects.size()):
			var r: Rect2 = _obstacle_rects[i]
			if r.position.x < min_x:
				min_x = r.position.x
			if r.position.y < min_y:
				min_y = r.position.y
			if r.end.x > max_x:
				max_x = r.end.x
			if r.end.y > max_y:
				max_y = r.end.y
		_obstacle_aabb = Rect2(min_x, min_y, max_x - min_x, max_y - min_y)
	else:
		_obstacle_aabb = Rect2()
	_sync_physics_broadphase_mode()


func activate() -> void:
	_kill_tweens()
	_is_dead = false
	_is_telegraphing = false
	_telegraph_timer = 0.0
	_charge_state = 0
	_charge_timer = 0.0
	_charge_cd = 3.2
	_flock_flyby = false
	_flock_ttl = 0.0
	_horizontal_unbounded = false
	_vertical_unbounded = false
	_is_elite = false
	_hp_mult = 1.0
	_speed_mult = 1.0
	_diff_hp_mult = 1.0
	_diff_speed_mult = 1.0
	_diff_damage_mult = 1.0
	_campaign_hp_mult = 1.0
	_campaign_dmg_mult = 1.0
	_vulnerability_mult = 1.0
	_vulnerability_timer = 0.0
	_knockback_vel = Vector2.ZERO
	_contact_cd = 0.0
	_obs_slide_rect = Rect2()
	_obs_slide_sign = 0.0
	_obs_slide_ttl = 0.0
	_cached_sep_vel = Vector2.ZERO
	_sep_phase = get_instance_id() % 3
	visible = true
	scale = Vector2.ONE
	modulate = Color.WHITE
	rotation = 0.0
	if sprite != null:
		sprite.material = null
		sprite.modulate = Color.WHITE
		sprite.flip_h = false
		sprite.frame = 0
		sprite.position = Vector2.ZERO
	if fallback_visual != null:
		fallback_visual.scale = Vector2.ONE
		fallback_visual.modulate = Color.WHITE
		fallback_visual.rotation = 0.0
	if _hit_flash_material != null:
		_hit_flash_material.set_shader_parameter("flash_amount", 0.0)
	_sync_physics_broadphase_mode()
	if not is_in_group("enemies"):
		add_to_group("enemies")
	set_physics_process(true)
	queue_redraw()


func deactivate() -> void:
	_kill_tweens()
	_is_dead = false
	_is_telegraphing = false
	_telegraph_timer = 0.0
	_charge_state = 0
	_charge_timer = 0.0
	_charge_cd = 3.2
	_flock_flyby = false
	_flock_ttl = 0.0
	_is_elite = false
	_hp_mult = 1.0
	_speed_mult = 1.0
	_diff_hp_mult = 1.0
	_diff_speed_mult = 1.0
	_diff_damage_mult = 1.0
	_campaign_hp_mult = 1.0
	_campaign_dmg_mult = 1.0
	_vulnerability_mult = 1.0
	_vulnerability_timer = 0.0
	_knockback_vel = Vector2.ZERO
	_contact_cd = 0.0
	_obs_slide_rect = Rect2()
	_obs_slide_sign = 0.0
	_obs_slide_ttl = 0.0
	_cached_sep_vel = Vector2.ZERO
	_sep_phase = get_instance_id() % 3
	enemy_data = null
	target_sam = null
	_projectile_pool = null
	_enemy_grid = null
	_arena_bounds_half = Vector2.ZERO
	_obstacle_rects = []
	_obstacle_aabb = Rect2()
	_has_obstacles = false
	_horizontal_unbounded = false
	_vertical_unbounded = false
	visible = false
	scale = Vector2.ONE
	modulate = Color.WHITE
	rotation = 0.0
	if sprite != null:
		sprite.material = null
		sprite.modulate = Color.WHITE
		sprite.flip_h = false
		sprite.frame = 0
		sprite.position = Vector2.ZERO
	if fallback_visual != null:
		fallback_visual.scale = Vector2.ONE
		fallback_visual.modulate = Color.WHITE
		fallback_visual.rotation = 0.0
	if _hit_flash_material != null:
		_hit_flash_material.set_shader_parameter("flash_amount", 0.0)
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	if is_in_group("enemies"):
		remove_from_group("enemies")
	queue_redraw()


func reset_for_pool() -> void:
	deactivate()


func _kill_tweens() -> void:
	_flash_timer = 0.0
	_death_timer = 0.0
	set_process(false)
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	_death_tween = null


func _process(delta: float) -> void:
	if _death_timer > 0.0:
		_death_timer -= delta
		var t: float = clampf(1.0 - (_death_timer / 0.10), 0.0, 1.0)
		var s: float = lerpf(1.0, 1.35, t)
		scale = Vector2(s, s)
		modulate.a = 1.0 - t
		if _death_timer <= 0.0:
			set_process(false)
			release_to_pool()
		return

	if _flash_timer > 0.0:
		_flash_timer -= delta
		var ft: float = clampf(_flash_timer / 0.12, 0.0, 1.0)
		var boost: float = 1.0 + 1.4 * ft
		var target_node: CanvasItem = sprite if _has_sprite else fallback_visual
		if target_node != null:
			target_node.modulate = Color(boost, boost, boost, 1.0)
		if _flash_timer <= 0.0:
			if target_node != null:
				target_node.modulate = Color.WHITE
			set_process(false)
	else:
		set_process(false)


func setup(data: EnemyData, p_target: Node2D, rng: RandomNumberGenerator = null) -> void:
	_kill_tweens()
	enemy_data = data
	target_sam = p_target
	_hp_mult = 1.0
	_speed_mult = 1.0
	_diff_hp_mult = 1.0
	_diff_speed_mult = 1.0
	_diff_damage_mult = 1.0
	_campaign_hp_mult = 1.0
	_campaign_dmg_mult = 1.0
	_vulnerability_mult = 1.0
	_vulnerability_timer = 0.0
	max_hp = data.max_hp
	hp = max_hp
	collision_radius = data.radius
	_is_dead = false
	_is_telegraphing = false
	_telegraph_timer = 0.0
	_charge_state = 0
	_charge_timer = 0.0
	_charge_cd = 3.2
	_flock_flyby = false
	_flock_ttl = 0.0
	_is_elite = false
	_knockback_vel = Vector2.ZERO
	_contact_cd = 0.0
	_obs_slide_rect = Rect2()
	_obs_slide_sign = 0.0
	_obs_slide_ttl = 0.0
	_cached_sep_vel = Vector2.ZERO
	_sep_phase = get_instance_id() % 3
	_weave_phase = rng.randf_range(0.0, TAU) if rng != null else randf_range(0.0, TAU)
	_fire_timer = data.fire_interval * (rng.randf_range(0.65, 1.05) if rng != null else 0.85)

	visible = true
	scale = Vector2.ONE
	modulate = Color.WHITE
	rotation = 0.0
	if collision_shape != null:
		var cached_shape: CircleShape2D = _shape_cache.get(collision_radius, null) as CircleShape2D
		if cached_shape == null:
			cached_shape = CircleShape2D.new()
			cached_shape.radius = collision_radius
			_shape_cache[collision_radius] = cached_shape
		collision_shape.shape = cached_shape
	_sync_physics_broadphase_mode()
	if not is_in_group("enemies"):
		add_to_group("enemies")
	set_physics_process(true)

	_setup_visuals()
	ContactShadow.attach(self, collision_radius * 1.15, collision_radius * 0.46, collision_radius + 4.0, 0.40)
	reset_physics_interpolation()
	queue_redraw()


func _compute_visual_cell_px(base_radius: float) -> float:
	var mult: float = 4.9 if base_radius >= 22.0 else 4.4
	return clampf(base_radius * mult, 76.0, 156.0)


func _apply_sprite_scale(is_elite_mode: bool) -> void:
	if not _has_sprite or sprite == null or enemy_data == null:
		return
	var tex_w: int = sprite.texture.get_width() if sprite.texture != null else 64
	var frame_w: float = float(tex_w) / float(maxi(1, _anim_hframes))
	var scale_mult: float = 2.0 if is_elite_mode else 1.0
	if frame_w >= 192.0:
		var visual_cell_px: float = _compute_visual_cell_px(enemy_data.radius) * scale_mult
		var target_scale: float = visual_cell_px / frame_w
		sprite.scale = Vector2(target_scale, target_scale)
		sprite.position = Vector2(0.0, -visual_cell_px * 0.16)
	else:
		var target_scale: float = ((enemy_data.radius * 2.75) / maxf(16.0, frame_w)) * scale_mult
		sprite.scale = Vector2(target_scale, target_scale)
		sprite.position = Vector2(0.0, -collision_radius * 0.35)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if frame_w >= 192.0 else CanvasItem.TEXTURE_FILTER_NEAREST


func _setup_visuals() -> void:
	if enemy_data == null:
		return

	if _hit_flash_material == null:
		if _cached_flash_shader == null and ResourceLoader.exists(HIT_FLASH_SHADER_PATH):
			_cached_flash_shader = load(HIT_FLASH_SHADER_PATH) as Shader
		if _cached_flash_shader != null:
			_hit_flash_material = ShaderMaterial.new()
			_hit_flash_material.shader = _cached_flash_shader
	if _hit_flash_material != null:
		_hit_flash_material.set_shader_parameter("flash_amount", 0.0)

	if sprite == null:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
	if fallback_visual == null:
		fallback_visual = get_node_or_null("FallbackVisual") as Node2D
	if sprite == null:
		return

	if not enemy_data.sprite_path.is_empty():
		var tex: Texture2D = _texture_cache.get(enemy_data.sprite_path, null) as Texture2D
		if tex == null and ResourceLoader.exists(enemy_data.sprite_path):
			tex = load(enemy_data.sprite_path) as Texture2D
			if tex != null:
				_texture_cache[enemy_data.sprite_path] = tex
		if tex != null:
			sprite.texture = tex
			var tex_w: int = tex.get_width()
			var tex_h: int = maxi(1, tex.get_height())
			var detected_frames: int = 1
			if tex_w >= tex_h * 2:
				detected_frames = clampi(roundi(float(tex_w) / float(tex_h)), 2, 16)
			_anim_hframes = detected_frames
			_anim_timer = _weave_phase
			sprite.hframes = _anim_hframes
			sprite.vframes = 1
			sprite.frame = int(_anim_timer) % _anim_hframes
			sprite.visible = true
			sprite.modulate = Color.WHITE
			sprite.material = null
			fallback_visual.visible = false
			_has_sprite = true
			_apply_sprite_scale(_is_elite)
			return

	sprite.visible = false
	sprite.material = null
	fallback_visual.visible = true
	fallback_visual.scale = Vector2.ONE
	fallback_visual.modulate = Color.WHITE
	fallback_visual.rotation = 0.0
	_has_sprite = false
	_build_fallback_shape()


func _build_fallback_shape() -> void:
	for child: Node in fallback_visual.get_children():
		child.queue_free()

	var r: float = collision_radius
	var outer := Polygon2D.new()
	var inner := Polygon2D.new()

	match enemy_data.role:
		"runner":
			outer.polygon = PackedVector2Array([
				Vector2(r * 1.2, 0), Vector2(-r * 0.9, r * 0.85), Vector2(-r * 0.45, 0), Vector2(-r * 0.9, -r * 0.85)
			])
			outer.color = Color(0.95, 0.72, 0.18, 1.0)
			inner.polygon = PackedVector2Array([
				Vector2(r * 0.5, 0), Vector2(-r * 0.3, r * 0.35), Vector2(-r * 0.3, -r * 0.35)
			])
			inner.color = Color(1.0, 0.95, 0.75, 1.0)
		"heavy":
			outer.polygon = PackedVector2Array([
				Vector2(-r, -r * 0.85), Vector2(r, -r * 0.85), Vector2(r, r * 0.85), Vector2(-r, r * 0.85)
			])
			outer.color = Color(0.75, 0.25, 0.35, 1.0)
			inner.polygon = PackedVector2Array([
				Vector2(-r * 0.55, -r * 0.45), Vector2(r * 0.55, -r * 0.45), Vector2(r * 0.55, r * 0.45), Vector2(-r * 0.55, r * 0.45)
			])
			inner.color = Color(0.95, 0.52, 0.45, 1.0)
		"ranged":
			outer.polygon = PackedVector2Array([
				Vector2(0, -r * 1.1), Vector2(r * 1.1, 0), Vector2(0, r * 1.1), Vector2(-r * 1.1, 0)
			])
			outer.color = Color(0.86, 0.32, 0.92, 1.0)
			inner.polygon = PackedVector2Array([
				Vector2(0, -r * 0.45), Vector2(r * 0.45, 0), Vector2(0, r * 0.45), Vector2(-r * 0.45, 0)
			])
			inner.color = Color(1.0, 0.85, 1.0, 1.0)
		_:
			# chaser hexagon
			var pts := PackedVector2Array()
			for i: int in range(6):
				var a: float = TAU * float(i) / 6.0
				pts.append(Vector2(cos(a), sin(a)) * r)
			outer.polygon = pts
			outer.color = Color(0.92, 0.32, 0.28, 1.0)
			inner.polygon = PackedVector2Array([
				Vector2(-r * 0.35, -r * 0.35), Vector2(r * 0.35, -r * 0.35),
				Vector2(r * 0.35, r * 0.35), Vector2(-r * 0.35, r * 0.35)
			])
			inner.color = Color(1.0, 0.86, 0.78, 1.0)

	fallback_visual.add_child(outer)
	fallback_visual.add_child(inner)


func is_elite() -> bool:
	return _is_elite


func _recalculate_hp(reset_current: bool = true) -> void:
	if enemy_data == null:
		return
	max_hp = enemy_data.max_hp * _hp_mult * _diff_hp_mult * _campaign_hp_mult * (4.0 if _is_elite else 1.0)
	hp = max_hp if reset_current else minf(hp, max_hp)


func apply_campaign_multipliers(hp_mult: float, dmg_mult: float = 1.0) -> void:
	_campaign_hp_mult = hp_mult if (not is_nan(hp_mult) and is_finite(hp_mult) and hp_mult > 0.0) else 1.0
	_campaign_dmg_mult = dmg_mult if (not is_nan(dmg_mult) and is_finite(dmg_mult) and dmg_mult > 0.0) else 1.0
	_recalculate_hp(true)


func apply_vulnerability_mark(mult: float = 1.15, duration: float = 4.0) -> void:
	if not is_alive():
		return
	_vulnerability_mult = maxf(_vulnerability_mult, clampf(mult, 1.0, 2.5))
	_vulnerability_timer = maxf(_vulnerability_timer, duration)
	queue_redraw()


func apply_difficulty_multipliers(hp_mult: float, speed_mult: float, damage_mult: float) -> void:
	_diff_hp_mult = hp_mult if (not is_nan(hp_mult) and is_finite(hp_mult) and hp_mult > 0.0) else 1.0
	_diff_speed_mult = speed_mult if (not is_nan(speed_mult) and is_finite(speed_mult) and speed_mult > 0.0) else 1.0
	_diff_damage_mult = damage_mult if (not is_nan(damage_mult) and is_finite(damage_mult) and damage_mult > 0.0) else 1.0
	_recalculate_hp(true)


func apply_curse_multiplier(mult: float) -> void:
	if enemy_data == null:
		return
	var safe_m: float = clampf(mult, 0.5, 2.5) if (not is_nan(mult) and is_finite(mult) and mult > 0.0) else 1.0
	_hp_mult = safe_m
	_speed_mult = safe_m
	_recalculate_hp(true)


func set_elite(enabled: bool) -> void:
	_is_elite = enabled
	if enemy_data == null:
		return
	if _is_elite:
		_recalculate_hp(true)
		collision_radius = enemy_data.radius * 1.65
		if collision_shape != null:
			var cached_shape: CircleShape2D = _shape_cache.get(collision_radius, null) as CircleShape2D
			if cached_shape == null:
				cached_shape = CircleShape2D.new()
				cached_shape.radius = collision_radius
				_shape_cache[collision_radius] = cached_shape
			collision_shape.shape = cached_shape
		ContactShadow.attach(self, collision_radius * 1.95, collision_radius * 0.72, collision_radius + 14.0, 0.50)
		if _has_sprite and sprite != null:
			_apply_sprite_scale(true)
			if _cached_elite_material == null:
				if _cached_elite_shader == null and ResourceLoader.exists(ELITE_OUTLINE_SHADER_PATH):
					_cached_elite_shader = load(ELITE_OUTLINE_SHADER_PATH) as Shader
				if _cached_elite_shader != null:
					_cached_elite_material = ShaderMaterial.new()
					_cached_elite_material.shader = _cached_elite_shader
					_cached_elite_material.set_shader_parameter("outline_color", Color(1.0, 0.14, 0.16, 1.0))
					_cached_elite_material.set_shader_parameter("outline_width", 3.0)
			if _cached_elite_material != null:
				sprite.material = _cached_elite_material
		elif fallback_visual != null:
			fallback_visual.scale = Vector2(2.0, 2.0)
	else:
		_recalculate_hp(false)
		collision_radius = enemy_data.radius
		if collision_shape != null:
			var cached_shape: CircleShape2D = _shape_cache.get(collision_radius, null) as CircleShape2D
			if cached_shape == null:
				cached_shape = CircleShape2D.new()
				cached_shape.radius = collision_radius
				_shape_cache[collision_radius] = cached_shape
			collision_shape.shape = cached_shape
		ContactShadow.attach(self, collision_radius * 1.15, collision_radius * 0.46, collision_radius + 4.0, 0.40)
		if _has_sprite and sprite != null:
			_apply_sprite_scale(false)
			sprite.material = null
		elif fallback_visual != null:
			fallback_visual.scale = Vector2.ONE
	queue_redraw()


func start_flock_flyby(fly_dir: Vector2, fly_speed: float = 195.0, lifetime: float = 6.2) -> void:
	_flock_flyby = true
	_flock_dir = fly_dir.normalized() if fly_dir.length_squared() > 0.001 else Vector2.RIGHT
	_flock_speed = fly_speed
	_flock_ttl = lifetime
	_is_telegraphing = false
	_charge_state = 0


func _physics_process(delta: float) -> void:
	if _is_dead or enemy_data == null or target_sam == null or not is_instance_valid(target_sam):
		return

	if _contact_cd > 0.0:
		_contact_cd -= delta
	if _vulnerability_timer > 0.0:
		_vulnerability_timer -= delta
		if _vulnerability_timer <= 0.0:
			_vulnerability_mult = 1.0
			queue_redraw()

	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist_sq: float = to_sam.length_squared()
	var dist: float = sqrt(dist_sq) if dist_sq > 0.0 else 0.0
	var dir: Vector2 = (to_sam / dist) if dist > 0.5 else Vector2.RIGHT

	if _flock_flyby:
		_flock_ttl -= delta
		if _flock_ttl <= 0.0:
			release_to_pool()
			return
		velocity = _flock_dir * (_flock_speed * _speed_mult * _diff_speed_mult) + _knockback_vel
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 880.0 * delta)
		global_position += velocity * delta
		if _has_sprite:
			var want_flock_flip: bool = _flock_dir.x < -0.1
			if sprite.flip_h != want_flock_flip:
				sprite.flip_h = want_flock_flip
			if _anim_hframes > 1:
				_anim_timer += delta * 11.0
				var want_flock_frame: int = int(_anim_timer) % _anim_hframes
				if sprite.frame != want_flock_frame:
					sprite.frame = want_flock_frame
				sprite.position.y = sin(_anim_timer * 1.4) * 1.6
		if _contact_cd <= 0.0 and dist <= collision_radius + 14.0:
			if target_sam.has_method("take_damage"):
				target_sam.call("take_damage", enemy_data.contact_damage * _diff_damage_mult * _campaign_dmg_mult, global_position)
				_contact_cd = 0.65
		return

	var move_vel: Vector2 = Vector2.ZERO
	var eff_move_speed: float = enemy_data.move_speed * _speed_mult * _diff_speed_mult

	if enemy_data.shoots_projectiles and enemy_data.role == "ranged":
		if _is_telegraphing:
			_telegraph_timer -= delta
			queue_redraw()
			if _telegraph_timer <= 0.0:
				_is_telegraphing = false
				_fire_projectile(_telegraph_aim_dir)
				_fire_timer = enemy_data.fire_interval
				queue_redraw()
		else:
			if dist > enemy_data.preferred_range + 24.0:
				move_vel = dir * eff_move_speed
			elif dist < enemy_data.preferred_range - 48.0:
				move_vel = -dir * eff_move_speed * 0.65
			else:
				var strafe: Vector2 = Vector2(-dir.y, dir.x)
				move_vel = strafe * eff_move_speed * 0.4

			_fire_timer -= delta
			if _fire_timer <= 0.0 and dist < 440.0:
				_is_telegraphing = true
				_telegraph_timer = _telegraph_duration
				_telegraph_aim_dir = dir
				queue_redraw()
	elif enemy_data.role == "heavy":
		# Heavy (Cyber Mantis): chases Sam and periodically telegraphs + performs a fast charge lunge
		if _charge_state == 1:
			_charge_timer -= delta
			move_vel = Vector2.ZERO
			queue_redraw()
			if _charge_timer <= 0.0:
				_charge_state = 2
				_charge_timer = 0.42
				queue_redraw()
		elif _charge_state == 2:
			_charge_timer -= delta
			move_vel = _charge_dir * (eff_move_speed * 3.2)
			if _charge_timer <= 0.0:
				_charge_state = 3
				_charge_timer = 0.45
				_charge_cd = 3.6
				queue_redraw()
		elif _charge_state == 3:
			_charge_timer -= delta
			move_vel = dir * (eff_move_speed * 0.35)
			if _charge_timer <= 0.0:
				_charge_state = 0
		else:
			move_vel = dir * eff_move_speed
			_charge_cd -= delta
			if _charge_cd <= 0.0 and dist >= 85.0 and dist <= 340.0:
				_charge_state = 1
				_charge_timer = 0.45
				_charge_dir = dir
				queue_redraw()
	else:
		if enemy_data.role == "runner":
			_weave_phase += delta * 6.5
			var perp: Vector2 = Vector2(-dir.y, dir.x)
			move_vel = (dir + perp * sin(_weave_phase) * 0.32).normalized() * eff_move_speed
		else:
			move_vel = dir * eff_move_speed

		# Chaser with shooting capability (Drone Chaser): chases Sam while periodically firing
		if enemy_data.shoots_projectiles and enemy_data.fire_interval > 0.0:
			if _is_telegraphing:
				_telegraph_timer -= delta
				queue_redraw()
				if _telegraph_timer <= 0.0:
					_is_telegraphing = false
					_fire_projectile(_telegraph_aim_dir)
					_fire_timer = enemy_data.fire_interval
					queue_redraw()
			else:
				_fire_timer -= delta
				if _fire_timer <= 0.0 and dist < 380.0:
					_is_telegraphing = true
					_telegraph_timer = 0.55
					_telegraph_aim_dir = dir
					queue_redraw()

	var sep_vel: Vector2 = Vector2.ZERO
	if _enemy_grid != null:
		if ((Engine.get_physics_frames() + _sep_phase) % 3) == 0:
			_cached_sep_vel = _compute_soft_separation()
		sep_vel = _cached_sep_vel

	velocity = move_vel + sep_vel + _knockback_vel
	_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 880.0 * delta)

	if _is_grid_managed():
		var next_pos: Vector2 = global_position + velocity * delta
		var can_steer: bool = not _is_telegraphing and _charge_state != 1 and _charge_state != 2 and move_vel.length_squared() > 1.0
		var steered: bool = false
		if can_steer and _has_obstacles and _obstacle_aabb.grow(collision_radius + 4.0).has_point(next_pos):
			var move_dir: Vector2 = move_vel.normalized()
			var best_dot: float = -0.35
			var hit_rect: Rect2 = Rect2()
			var hit_normal: Vector2 = Vector2.ZERO
			var r: float = collision_radius
			for rect: Rect2 in _obstacle_rects:
				var cx: float = clampf(next_pos.x, rect.position.x, rect.position.x + rect.size.x)
				var cy: float = clampf(next_pos.y, rect.position.y, rect.position.y + rect.size.y)
				var dx: float = next_pos.x - cx
				var dy: float = next_pos.y - cy
				var d_sq: float = dx * dx + dy * dy
				if d_sq < r * r:
					var n: Vector2
					if d_sq > 0.0001:
						n = Vector2(dx, dy) / sqrt(d_sq)
					else:
						var to_pos: Vector2 = next_pos - rect.get_center()
						if absf(to_pos.x) > absf(to_pos.y):
							n = Vector2.RIGHT if to_pos.x >= 0.0 else Vector2.LEFT
						else:
							n = Vector2.DOWN if to_pos.y >= 0.0 else Vector2.UP
					var d_dot: float = move_dir.dot(n)
					if d_dot < best_dot:
						best_dot = d_dot
						hit_rect = rect
						hit_normal = n
			if hit_normal != Vector2.ZERO:
				var tangent: Vector2 = Vector2(-hit_normal.y, hit_normal.x)
				if absf(move_dir.dot(tangent)) < 0.72:
					if _obs_slide_ttl <= 0.0 or _obs_slide_rect != hit_rect:
						_obs_slide_rect = hit_rect
						_obs_slide_sign = _choose_obs_bypass_sign(hit_rect, tangent)
					_obs_slide_ttl = 0.28
					var move_speed_mag: float = move_vel.length()
					move_vel = (tangent * _obs_slide_sign * 0.94 - hit_normal * 0.34).normalized() * move_speed_mag
					velocity = move_vel + sep_vel + _knockback_vel
					next_pos = global_position + velocity * delta
					steered = true
		if not steered:
			_obs_slide_ttl = maxf(0.0, _obs_slide_ttl - delta)
		next_pos = _resolve_arena_and_obstacles(next_pos)
		global_position = next_pos
	else:
		move_and_slide()

	if _has_sprite:
		var want_flip: bool = dir.x < -0.1
		if sprite.flip_h != want_flip:
			sprite.flip_h = want_flip
		if _anim_hframes > 1:
			var anim_fps: float = 10.0 if enemy_data.role == "runner" else (9.0 if enemy_data.role == "chaser" else (6.0 if enemy_data.role == "heavy" else 7.0))
			_anim_timer += delta * anim_fps
			var want_frame: int = int(_anim_timer) % _anim_hframes
			if sprite.frame != want_frame:
				sprite.frame = want_frame
			sprite.position.y = sin(_anim_timer * 1.2) * 1.4 if enemy_data.role == "chaser" else 0.0
		else:
			var bob_speed: float = 9.0 if enemy_data.role == "runner" else (5.5 if enemy_data.role == "heavy" else 7.5)
			if enemy_data.role != "runner":
				_weave_phase += delta * bob_speed
			sprite.position.y = sin(_weave_phase) * (2.0 if enemy_data.role == "chaser" else 1.4)
	elif enemy_data.role == "runner":
		fallback_visual.rotation = velocity.angle()

	# Contact damage check against Sam
	if _contact_cd <= 0.0 and dist <= collision_radius + 14.0:
		if target_sam.has_method("take_damage"):
			target_sam.call("take_damage", enemy_data.contact_damage * _diff_damage_mult * _campaign_dmg_mult, global_position)
			_contact_cd = 0.65


func _compute_soft_separation() -> Vector2:
	return _enemy_grid.compute_separation(global_position, collision_radius * 2.2, collision_radius * 2.0, self, 8)


func _choose_obs_bypass_sign(hit_rect: Rect2, tangent: Vector2) -> float:
	var r: float = collision_radius
	var tie_break: float = 1.0 if (get_instance_id() & 1) == 0 else -1.0
	if absf(tangent.y) >= absf(tangent.x):
		var hy: float = maxf(r, _arena_bounds_half.y - r)
		var top_y: float = hit_rect.position.y - r
		var bot_y: float = hit_rect.end.y + r
		var top_valid: bool = _vertical_unbounded or top_y >= -hy
		var bot_valid: bool = _vertical_unbounded or bot_y <= hy
		var want_y: float
		if top_valid and not bot_valid:
			want_y = -1.0
		elif bot_valid and not top_valid:
			want_y = 1.0
		else:
			var cost_top: float = absf(global_position.y - top_y) + absf(target_sam.global_position.y - top_y)
			var cost_bot: float = absf(global_position.y - bot_y) + absf(target_sam.global_position.y - bot_y)
			if absf(cost_top - cost_bot) < 1.0:
				want_y = tie_break
			else:
				want_y = -1.0 if cost_top < cost_bot else 1.0
		return 1.0 if (tangent.y * want_y) >= 0.0 else -1.0
	else:
		var hx: float = maxf(r, _arena_bounds_half.x - r)
		var left_x: float = hit_rect.position.x - r
		var right_x: float = hit_rect.end.x + r
		var left_valid: bool = _horizontal_unbounded or left_x >= -hx
		var right_valid: bool = _horizontal_unbounded or right_x <= hx
		var want_x: float
		if left_valid and not right_valid:
			want_x = -1.0
		elif right_valid and not left_valid:
			want_x = 1.0
		else:
			var cost_left: float = absf(global_position.x - left_x) + absf(target_sam.global_position.x - left_x)
			var cost_right: float = absf(global_position.x - right_x) + absf(target_sam.global_position.x - right_x)
			if absf(cost_left - cost_right) < 1.0:
				want_x = tie_break
			else:
				want_x = -1.0 if cost_left < cost_right else 1.0
		return 1.0 if (tangent.x * want_x) >= 0.0 else -1.0


func _resolve_arena_and_obstacles(pos: Vector2) -> Vector2:
	var r: float = collision_radius
	var hx: float = maxf(r, _arena_bounds_half.x - r)
	var hy: float = maxf(r, _arena_bounds_half.y - r)
	if not _horizontal_unbounded:
		pos.x = clampf(pos.x, -hx, hx)
	if not _vertical_unbounded:
		pos.y = clampf(pos.y, -hy, hy)

	if _has_obstacles and _obstacle_aabb.grow(r + 4.0).has_point(pos):
		for rect: Rect2 in _obstacle_rects:
			var closest_x: float = clampf(pos.x, rect.position.x, rect.position.x + rect.size.x)
			var closest_y: float = clampf(pos.y, rect.position.y, rect.position.y + rect.size.y)
			var dx: float = pos.x - closest_x
			var dy: float = pos.y - closest_y
			var d_sq: float = dx * dx + dy * dy
			if d_sq < r * r:
				if d_sq > 0.0001:
					var d: float = sqrt(d_sq)
					var push: float = r - d
					pos.x += (dx / d) * push
					pos.y += (dy / d) * push
				else:
					var center: Vector2 = rect.get_center()
					var to_pos: Vector2 = pos - center
					if absf(to_pos.x) > absf(to_pos.y):
						pos.x = rect.position.x + rect.size.x + r if to_pos.x >= 0.0 else rect.position.x - r
					else:
						pos.y = rect.position.y + rect.size.y + r if to_pos.y >= 0.0 else rect.position.y - r
	return pos


func _draw() -> void:
	if _vulnerability_timer > 0.0 and not _is_dead:
		draw_arc(Vector2.ZERO, collision_radius + 7.0, 0.0, TAU, 20, Color(0.32, 0.92, 1.0, 0.72), 1.8)
	if _is_elite and not _is_dead:
		draw_circle(Vector2.ZERO, collision_radius + 5.0, Color(1.0, 0.12, 0.14, 0.14))
		draw_arc(Vector2.ZERO, collision_radius + 4.0, 0.0, TAU, 28, Color(1.0, 0.16, 0.18, 0.85), 2.4)
	if _is_telegraphing:
		var t: float = clampf(1.0 - (_telegraph_timer / maxf(0.1, _telegraph_duration)), 0.0, 1.0)
		var ring_r: float = lerpf(collision_radius + 18.0, collision_radius + 3.0, t)
		var col := Color(1.0, 0.35, 0.25, 0.55 + 0.45 * t)
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 24, col, 2.5)
		draw_line(Vector2.ZERO, _telegraph_aim_dir * 72.0, Color(1.0, 0.55, 0.35, 0.65), 2.0)
	if _charge_state == 1:
		var ct: float = clampf(1.0 - (_charge_timer / 0.45), 0.0, 1.0)
		draw_line(Vector2.ZERO, _charge_dir * 160.0, Color(1.0, 0.55, 0.14, 0.35 + 0.45 * ct), 6.0)
		draw_arc(Vector2.ZERO, collision_radius + 8.0, 0.0, TAU, 24, Color(0.0, 0.96, 1.0, 0.75), 2.2)
	elif _charge_state == 2:
		draw_circle(Vector2.ZERO, collision_radius + 6.0, Color(0.0, 0.94, 1.0, 0.22))


func _fire_projectile(aim_dir: Vector2) -> void:
	var proj: EnemyProjectile = null
	if _projectile_pool != null:
		proj = _projectile_pool.acquire() as EnemyProjectile
	else:
		proj = PROJECTILE_SCENE.instantiate() as EnemyProjectile
		if get_parent() != null:
			get_parent().add_child(proj)
	if proj != null:
		proj.setup(global_position + aim_dir * (collision_radius + 4.0), aim_dir, (enemy_data.contact_damage + 2.0) * _diff_damage_mult * _campaign_dmg_mult, 235.0, false)
	var audio_node: Node = _cached_audio if is_instance_valid(_cached_audio) else get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", "enemy_shoot")


func is_alive() -> bool:
	return not _is_dead and enemy_data != null and is_inside_tree()


func take_damage(amount: float, knockback_vec: Vector2 = Vector2.ZERO) -> bool:
	if not is_alive() or is_nan(amount) or not is_finite(amount) or amount <= 0.0:
		return false

	var safe_kb: Vector2 = knockback_vec if (is_finite(knockback_vec.x) and is_finite(knockback_vec.y)) else Vector2.ZERO
	var dmg_taken: float = amount * (_vulnerability_mult if _vulnerability_timer > 0.0 else 1.0)
	hp -= dmg_taken
	var resist: float = enemy_data.knockback_resist if enemy_data != null else 0.0
	_knockback_vel += safe_kb * (1.0 - clampf(resist, 0.0, 0.95))
	_trigger_hit_flash()

	if hp <= 0.0:
		_die()
		return true
	return false


func _trigger_hit_flash() -> void:
	_ensure_settings_cache()
	if _cached_reduce_flash:
		return
	var target_node: CanvasItem = sprite if _has_sprite else fallback_visual
	if target_node != null:
		target_node.modulate = Color(2.4, 2.4, 2.4, 1.0)
	_flash_timer = 0.12
	set_process(true)


func _die() -> void:
	_kill_tweens()
	_is_dead = true
	_is_telegraphing = false
	if sprite != null:
		sprite.material = null
		sprite.modulate = Color.WHITE
	if fallback_visual != null:
		fallback_visual.modulate = Color.WHITE
	queue_redraw()
	set_physics_process(false)
	if is_in_group("enemies"):
		remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	var xp_val: int = enemy_data.xp_value if enemy_data != null else 10
	died.emit(self, global_position, xp_val)
	var audio_node: Node = _cached_audio if is_instance_valid(_cached_audio) else get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", "enemy_die")

	_death_timer = 0.10
	set_process(true)
