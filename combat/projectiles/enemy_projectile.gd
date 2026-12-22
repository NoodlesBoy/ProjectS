class_name EnemyProjectile
extends Area2D

## Ranged enemy projectile. Collision layer 5 (16), mask 1|2 (3: World + Player).

const SPRITE_PATH: String = "res://assets/sprites/enemy_bullet.png"

var direction: Vector2 = Vector2.RIGHT
var speed: float = 235.0 # Prototype default
var damage: float = 11.0 # Prototype default
var lifetime: float = 3.5
var is_boss_projectile: bool = false

var _pool_ref: WeakRef = null
var _active: bool = true

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Polygon2D = $FallbackVisual


func _ready() -> void:
	if not is_in_group("enemy_projectiles"):
		add_to_group("enemy_projectiles")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	z_index = 4
	NeoTitanLighting.attach_additive_glow(self, Color(1.0, 0.30, 0.48, 1.0), 34.0, 0.48)
	if ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var max_dim: float = maxf(16.0, maxf(float(tex.get_width()), float(tex.get_height())))
			var sf: float = 24.0 / max_dim
			sprite.scale = Vector2(sf, sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if max_dim >= 48.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			fallback_visual.visible = false
			queue_redraw()
			return
	sprite.visible = false
	fallback_visual.visible = true
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 9.0, Color(1.0, 0.18, 0.40, 0.42))
	draw_arc(Vector2.ZERO, 8.0, 0.0, TAU, 18, Color(1.0, 0.36, 0.56, 0.90), 1.6)
	draw_circle(Vector2.ZERO, 3.8, Color(1.0, 0.98, 0.96, 0.96))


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


func activate() -> void:
	_active = true
	lifetime = 3.5
	is_boss_projectile = false
	visible = true
	set_physics_process(true)
	if not is_in_group("enemy_projectiles"):
		add_to_group("enemy_projectiles")
	collision_layer = 16
	collision_mask = 3
	if Engine.is_in_physics_frame():
		set_deferred("monitoring", true)
		set_deferred("monitorable", true)
	else:
		monitoring = true
		monitorable = true


func deactivate() -> void:
	_active = false
	lifetime = 3.5
	is_boss_projectile = false
	visible = false
	set_physics_process(false)
	if is_in_group("enemy_projectiles"):
		remove_from_group("enemy_projectiles")
	if is_in_group("combat_hazards"):
		remove_from_group("combat_hazards")
	collision_layer = 0
	collision_mask = 0
	if Engine.is_in_physics_frame():
		set_deferred("monitoring", false)
		set_deferred("monitorable", false)
	else:
		monitoring = false
		monitorable = false


func reset_for_pool() -> void:
	deactivate()


func setup(p_pos: Vector2, p_dir: Vector2, p_damage: float = 11.0, p_speed: float = 235.0, p_is_boss: bool = false) -> void:
	global_position = p_pos
	direction = p_dir.normalized() if p_dir.length_squared() > 0.001 else Vector2.RIGHT
	damage = p_damage
	speed = p_speed
	is_boss_projectile = p_is_boss
	rotation = direction.angle()
	lifetime = 3.5
	_active = true
	visible = true
	reset_physics_interpolation()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not _active:
		return
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		_despawn()


func _on_body_entered(body: Node2D) -> void:
	if not _active:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.call("take_damage", damage, global_position, is_boss_projectile)
		_despawn()
	elif body is StaticBody2D or body is TileMapLayer:
		_despawn()


func _despawn() -> void:
	if not _active:
		return
	_active = false
	if is_pooled():
		if Engine.is_in_physics_frame():
			visible = false
			set_physics_process(false)
			if is_in_group("enemy_projectiles"):
				remove_from_group("enemy_projectiles")
			if is_in_group("combat_hazards"):
				remove_from_group("combat_hazards")
			collision_layer = 0
			collision_mask = 0
			set_deferred("monitoring", false)
			set_deferred("monitorable", false)
			call_deferred("_finish_pool_release")
		else:
			release_to_pool()
	else:
		queue_free()


func _finish_pool_release() -> void:
	if is_instance_valid(self) and not _active:
		release_to_pool()
