extends CPUParticles2D

static var _cached_reduce_flash: bool = false
static var _settings_cache_init: bool = false

var _pool_ref: WeakRef = null
var _life_timer: float = 0.0
var _active: bool = false


func _ready() -> void:
	one_shot = true
	explosiveness = 0.92
	_ensure_settings_cache()
	if not _active:
		set_process(false)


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
	visible = true


func deactivate() -> void:
	_active = false
	_life_timer = 0.0
	emitting = false
	set_process(false)
	visible = false


func reset_for_pool() -> void:
	deactivate()


func setup(world_pos: Vector2, spark_color: Color = Color(0.42, 0.88, 1.0, 1.0), scale_mult: float = 1.0) -> void:
	global_position = world_pos
	visible = true
	reset_physics_interpolation()
	_active = true
	var reduce_flash: bool = _is_reduce_flash_enabled()
	if reduce_flash:
		amount = 4
		color = Color(spark_color.r, spark_color.g, spark_color.b, 0.45)
		scale_amount_min = 1.5 * scale_mult
		scale_amount_max = 2.5 * scale_mult
	else:
		amount = 9
		color = spark_color
		scale_amount_min = 2.0 * scale_mult
		scale_amount_max = 4.0 * scale_mult

	emitting = false
	restart()
	emitting = true
	_life_timer = lifetime + 0.12
	set_process(true)


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return
	_life_timer -= delta
	if _life_timer <= 0.0:
		_active = false
		emitting = false
		set_process(false)
		release_to_pool()


static func _refresh_settings_cache() -> void:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree and (ml as SceneTree).root != null:
		var cp: Node = (ml as SceneTree).root.get_node_or_null("CampaignProgress")
		if cp != null:
			var settings_val: Variant = cp.get("settings")
			if settings_val is Dictionary:
				_cached_reduce_flash = bool((settings_val as Dictionary).get("reduce_flash", false))
				return
	_cached_reduce_flash = false


func _ensure_settings_cache() -> void:
	if _settings_cache_init:
		return
	_settings_cache_init = true
	_refresh_settings_cache()
	var cp: Node = get_node_or_null("/root/CampaignProgress") if is_inside_tree() else null
	if cp == null:
		var ml: MainLoop = Engine.get_main_loop()
		if ml is SceneTree and (ml as SceneTree).root != null:
			cp = (ml as SceneTree).root.get_node_or_null("CampaignProgress")
	if cp != null and cp.has_signal("progress_changed") and not cp.is_connected("progress_changed", _refresh_settings_cache):
		cp.connect("progress_changed", _refresh_settings_cache)


func _is_reduce_flash_enabled() -> bool:
	_ensure_settings_cache()
	return _cached_reduce_flash
