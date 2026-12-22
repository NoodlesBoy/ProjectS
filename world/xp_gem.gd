class_name XpGem
extends Area2D

## Collectible XP gem. Magnetizes toward Sam within pickup_radius.
## Collision layer 6 (32), mask 2 (2: Player).

signal collected(xp_amount: int)
signal magnetized(gem: XpGem)

const SPRITE_SMALL_PATH: String = "res://assets/sprites/xp_gem_small.png"
const SPRITE_LARGE_PATH: String = "res://assets/sprites/xp_gem_large.png"

static var _tex_small: Texture2D = null
static var _tex_large: Texture2D = null
static var _tex_checked: bool = false

var xp_value: int = 10
var target_sam: Node2D = null
var _magnetized: bool = false
var _magnet_speed: float = 340.0
var _collected: bool = false
var _use_external_magnet: bool = false
var _pool_ref: WeakRef = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Polygon2D = $FallbackVisual


func _ready() -> void:
	if not is_in_group("pickups"):
		add_to_group("pickups")
	_apply_visual()
	if _use_external_magnet and not _magnetized:
		set_physics_process(false)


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


func set_external_magnet(enabled: bool) -> void:
	_use_external_magnet = enabled
	if enabled:
		collision_layer = 0
		collision_mask = 0
		if Engine.is_in_physics_frame():
			set_deferred("monitoring", false)
			set_deferred("monitorable", false)
		else:
			monitoring = false
			monitorable = false
		if not _magnetized and not _collected:
			set_physics_process(false)
	else:
		collision_layer = 32
		collision_mask = 2
		if Engine.is_in_physics_frame():
			set_deferred("monitoring", true)
			set_deferred("monitorable", true)
		else:
			monitoring = true
			monitorable = true
		if not _collected:
			set_physics_process(true)


func is_magnetized() -> bool:
	return _magnetized


func is_collected() -> bool:
	return _collected


func start_magnet() -> void:
	if _collected or _magnetized:
		return
	_magnetized = true
	set_physics_process(true)
	magnetized.emit(self)


func activate() -> void:
	_collected = false
	_magnetized = false
	_magnet_speed = 340.0
	visible = true
	reset_physics_interpolation()
	if not is_in_group("pickups"):
		add_to_group("pickups")
	if _use_external_magnet:
		collision_layer = 0
		collision_mask = 0
		if Engine.is_in_physics_frame():
			set_deferred("monitoring", false)
			set_deferred("monitorable", false)
		else:
			monitoring = false
			monitorable = false
		set_physics_process(false)
	else:
		collision_layer = 32
		collision_mask = 2
		if Engine.is_in_physics_frame():
			set_deferred("monitoring", true)
			set_deferred("monitorable", true)
		else:
			monitoring = true
			monitorable = true
		set_physics_process(true)


func deactivate() -> void:
	_collected = true
	_magnetized = false
	_magnet_speed = 340.0
	_use_external_magnet = false
	target_sam = null
	visible = false
	set_physics_process(false)
	if is_in_group("pickups"):
		remove_from_group("pickups")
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


func setup(p_pos: Vector2, p_xp: int, p_sam: Node2D) -> void:
	global_position = p_pos
	xp_value = p_xp
	target_sam = p_sam
	_collected = false
	_magnetized = false
	_magnet_speed = 340.0
	visible = true
	reset_physics_interpolation()
	set_physics_process(not _use_external_magnet)
	if is_node_ready():
		_apply_visual()


func _apply_visual() -> void:
	if sprite == null or fallback_visual == null:
		return
	if not _tex_checked:
		_tex_checked = true
		if ResourceLoader.exists(SPRITE_SMALL_PATH):
			_tex_small = load(SPRITE_SMALL_PATH) as Texture2D
		if ResourceLoader.exists(SPRITE_LARGE_PATH):
			_tex_large = load(SPRITE_LARGE_PATH) as Texture2D
	var tex: Texture2D = _tex_large if xp_value >= 20 else _tex_small
	if tex != null:
		sprite.texture = tex
		sprite.z_index = 1 if xp_value >= 20 else 0
		var target_px: float = 32.0 if xp_value >= 20 else 24.0
		var max_dim: float = maxf(16.0, maxf(float(tex.get_width()), float(tex.get_height())))
		var sf: float = target_px / max_dim
		sprite.scale = Vector2(sf, sf)
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if max_dim >= 48.0 else CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.visible = true
		fallback_visual.visible = false
		return
	sprite.visible = false
	fallback_visual.visible = true


func _physics_process(delta: float) -> void:
	if _collected or target_sam == null or not is_instance_valid(target_sam):
		return

	var dist_sq: float = global_position.distance_squared_to(target_sam.global_position)
	if not _magnetized:
		if _use_external_magnet:
			set_physics_process(false)
			return
		var radius: float = 72.0
		if target_sam.has_method("get_pickup_radius"):
			radius = float(target_sam.call("get_pickup_radius"))
		if dist_sq <= radius * radius:
			_magnetized = true

	if _magnetized:
		_magnet_speed = minf(620.0, _magnet_speed + 480.0 * delta)
		var dir: Vector2 = (target_sam.global_position - global_position).normalized()
		global_position += dir * _magnet_speed * delta
		if global_position.distance_squared_to(target_sam.global_position) <= 18.0 * 18.0:
			_collect()


func _collect() -> void:
	if _collected:
		return
	_collected = true
	set_physics_process(false)
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", "xp_pickup")
	collected.emit(xp_value)
	release_to_pool()
