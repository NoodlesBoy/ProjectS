class_name NeoTitanLighting
extends Node2D

## NEO TITAN-inspired 2D atmospheric lighting (CanvasModulate + cached radial PointLight2D)
## and micro hit-stop helper with reduce_shake/reduce_flash accessibility guards.

const DEFAULT_AMBIENT: Color = Color(1.0, 1.0, 1.0, 1.0)
const HITSTOP_COOLDOWN_MSEC: int = 200

static var _radial_light_tex: ImageTexture = null
static var _additive_mat: CanvasItemMaterial = null
static var _last_hitstop_msec: int = -1000
static var _hitstop_active: bool = false

var ambient_modulate: CanvasModulate = null


func _ready() -> void:
	name = "NeoTitanLighting"
	ambient_modulate = CanvasModulate.new()
	ambient_modulate.name = "NeoTitanCanvasModulate"
	ambient_modulate.color = DEFAULT_AMBIENT
	add_child(ambient_modulate)


func set_ambient_color(col: Color) -> void:
	if ambient_modulate != null and is_instance_valid(ambient_modulate):
		ambient_modulate.color = col


static func get_radial_light_texture() -> ImageTexture:
	if _radial_light_tex != null:
		return _radial_light_tex
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = clampf(sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var falloff: float = pow(1.0 - d, 2.2)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, falloff))
	_radial_light_tex = ImageTexture.create_from_image(img)
	return _radial_light_tex


static func attach_point_light(
	target: Node2D,
	col: Color,
	radius_px: float = 140.0,
	energy: float = 0.72,
	node_name: String = "NeoPointLight"
) -> PointLight2D:
	if target == null or not is_instance_valid(target):
		return null
	var existing := target.get_node_or_null(node_name) as PointLight2D
	if existing != null:
		existing.color = col
		existing.energy = energy
		existing.texture_scale = maxf(0.1, (radius_px * 2.0) / 128.0)
		return existing
	var light := PointLight2D.new()
	light.name = node_name
	light.texture = get_radial_light_texture()
	light.color = col
	light.energy = energy
	light.blend_mode = Light2D.BLEND_MODE_ADD
	light.texture_scale = maxf(0.1, (radius_px * 2.0) / 128.0)
	target.add_child(light)
	return light


static func get_additive_material() -> CanvasItemMaterial:
	if _additive_mat == null:
		_additive_mat = CanvasItemMaterial.new()
		_additive_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _additive_mat


static func attach_additive_glow(
	target: Node2D,
	col: Color,
	radius_px: float = 120.0,
	alpha: float = 0.38,
	node_name: String = "NeoAdditiveGlow"
) -> Sprite2D:
	## Zero-multipass GPU glow sprite (identical additive halo to PointLight2D without GL Compatibility multi-pass cost).
	if target == null or not is_instance_valid(target):
		return null
	var existing := target.get_node_or_null(node_name) as Sprite2D
	if existing != null:
		existing.modulate = Color(col.r, col.g, col.b, clampf(alpha, 0.0, 1.0))
		var s: float = maxf(0.1, (radius_px * 2.0) / 128.0)
		existing.scale = Vector2(s, s)
		return existing
	var spr := Sprite2D.new()
	spr.name = node_name
	spr.texture = get_radial_light_texture()
	spr.material = get_additive_material()
	spr.modulate = Color(col.r, col.g, col.b, clampf(alpha, 0.0, 1.0))
	var sf: float = maxf(0.1, (radius_px * 2.0) / 128.0)
	spr.scale = Vector2(sf, sf)
	spr.z_index = 2
	target.add_child(spr)
	return spr


static func trigger_hit_stop(tree: SceneTree, duration_sec: float = 0.024, time_scale_val: float = 0.18) -> bool:
	if tree == null or _hitstop_active:
		return false
	var cp: Node = tree.root.get_node_or_null("CampaignProgress") if tree.root != null else null
	if cp != null:
		var s: Variant = cp.get("settings")
		if s is Dictionary:
			var sd := s as Dictionary
			if bool(sd.get("reduce_flash", false)) or bool(sd.get("reduce_shake", false)):
				return false
	var now_msec: int = Time.get_ticks_msec()
	if now_msec - _last_hitstop_msec < HITSTOP_COOLDOWN_MSEC:
		return false
	_last_hitstop_msec = now_msec
	_hitstop_active = true
	Engine.time_scale = clampf(time_scale_val, 0.05, 1.0)
	var timer: SceneTreeTimer = tree.create_timer(clampf(duration_sec, 0.01, 0.06), true, false, true)
	timer.timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		_hitstop_active = false
	)
	return true


static func reset_hit_stop() -> void:
	Engine.time_scale = 1.0
	_hitstop_active = false
