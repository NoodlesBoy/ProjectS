extends Node2D

const MOVE_DURATION: float = 0.58
const FADE_DELAY: float = 0.25
const FADE_DURATION: float = 0.35
const TOTAL_DURATION: float = 0.60

static var _cached_show_damage_numbers: bool = true
static var _settings_cache_init: bool = false

@onready var _label: Label = $Label

var _pool_ref: WeakRef = null
var _anim_active: bool = false
var _elapsed: float = 0.0
var _start_pos: Vector2 = Vector2.ZERO
var _delta_pos: Vector2 = Vector2.ZERO
var _base_scale: float = 1.0


func _ready() -> void:
	set_process(false)
	_ensure_settings_cache()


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
	_anim_active = false
	_elapsed = 0.0
	set_process(false)
	visible = true
	if _label == null:
		_label = get_node_or_null("Label") as Label
	if _label != null:
		_label.modulate = Color.WHITE
		_label.scale = Vector2.ONE


func deactivate() -> void:
	_anim_active = false
	_elapsed = 0.0
	set_process(false)
	visible = false
	if _label != null:
		_label.modulate = Color.WHITE
		_label.scale = Vector2.ONE


func reset_for_pool() -> void:
	deactivate()


static func format_damage_amount(amount: int) -> String:
	var n: int = maxi(0, amount)
	if n >= 100000:
		return "%.1fK" % (float(n) / 1000.0)
	if n < 1000:
		return str(n)
	var s: String = str(n)
	var out: String = ""
	var rem: int = s.length() % 3
	if rem > 0:
		out = s.substr(0, rem)
	for i: int in range(rem, s.length(), 3):
		if not out.is_empty():
			out += ","
		out += s.substr(i, 3)
	return out


func setup(amount: int, world_pos: Vector2, is_crit: bool = false) -> void:
	_anim_active = false
	_elapsed = 0.0
	set_process(false)

	if not _should_show_damage_numbers():
		release_to_pool()
		return

	_start_pos = world_pos + Vector2(randf_range(-10.0, 10.0), randf_range(-14.0, -6.0))
	_delta_pos = Vector2(randf_range(-8.0, 8.0), -38.0 if amount >= 500 else -34.0)
	global_position = _start_pos
	reset_physics_interpolation()
	if _label == null:
		_label = get_node_or_null("Label") as Label
	if _label == null:
		release_to_pool()
		return

	visible = true
	var formatted: String = format_damage_amount(amount)
	_label.text = "%s!" % formatted if is_crit else formatted

	# Escalating arcade impact tiers so late-game big numbers pop cleanly on screen
	var tier_scale: float = 1.0
	var base_col: Color = Color(0.95, 0.98, 1.0, 1.0)
	if amount >= 2000:
		tier_scale = 1.36
		base_col = Color(1.0, 0.80, 0.24, 1.0)
	elif amount >= 500:
		tier_scale = 1.22
		base_col = Color(1.0, 0.94, 0.56, 1.0)
	elif amount >= 100:
		tier_scale = 1.11
		base_col = Color(0.99, 0.99, 0.88, 1.0)

	if is_crit:
		_base_scale = minf(1.68, tier_scale * 1.22)
		_label.modulate = Color(1.0, 0.50, 0.16, 1.0) if amount >= 2000 else (Color(1.0, 0.68, 0.14, 1.0) if amount >= 500 else Color(1.0, 0.86, 0.12, 1.0))
	else:
		_base_scale = tier_scale
		_label.modulate = base_col
	_label.scale = Vector2(_base_scale * 1.24, _base_scale * 1.24)

	_anim_active = true
	set_process(true)


func _process(delta: float) -> void:
	if not _anim_active:
		set_process(false)
		return
	_elapsed += delta
	var move_t: float = clampf(_elapsed / MOVE_DURATION, 0.0, 1.0)
	var ease_t: float = 1.0 - (1.0 - move_t) * (1.0 - move_t)
	global_position = _start_pos + _delta_pos * ease_t
	if _label != null:
		if _elapsed < 0.09:
			var pop_t: float = _elapsed / 0.09
			var s: float = lerpf(_base_scale * 1.24, _base_scale, pop_t)
			_label.scale = Vector2(s, s)
		else:
			_label.scale = Vector2(_base_scale, _base_scale)
		if _elapsed >= FADE_DELAY:
			var fade_t: float = clampf((_elapsed - FADE_DELAY) / FADE_DURATION, 0.0, 1.0)
			_label.modulate.a = 1.0 - fade_t
	if _elapsed >= TOTAL_DURATION:
		_anim_active = false
		set_process(false)
		release_to_pool()


static func _refresh_settings_cache() -> void:
	var ml: MainLoop = Engine.get_main_loop()
	if ml is SceneTree and (ml as SceneTree).root != null:
		var cp: Node = (ml as SceneTree).root.get_node_or_null("CampaignProgress")
		if cp != null:
			var settings_val: Variant = cp.get("settings")
			if settings_val is Dictionary:
				var raw: Variant = (settings_val as Dictionary).get("show_damage_numbers", true)
				if typeof(raw) == TYPE_BOOL:
					_cached_show_damage_numbers = raw as bool
					return
	_cached_show_damage_numbers = true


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


func _should_show_damage_numbers() -> bool:
	_ensure_settings_cache()
	return _cached_show_damage_numbers
