class_name ContactShadow
extends Node2D

## Grounded 2.5D top-down contact shadow under characters, enemies, vehicles, and props.

const TEX_W: int = 128
const TEX_H: int = 64

static var _shadow_tex: ImageTexture = null
static var _batch_layers: Dictionary = {}

@export var radius_x: float = 16.0
@export var radius_y: float = 7.0
@export var offset_y: float = 14.0
@export var shadow_alpha: float = 0.42

var _batched: bool = false
var _batch_layer: ContactShadowBatchLayer = null
var _prev_world_pos: Vector2 = Vector2.ZERO
var _curr_world_pos: Vector2 = Vector2.ZERO


class ContactShadowBatchLayer extends Node2D:
	var _shadows: Array[ContactShadow] = []
	var _had_drawn: bool = false

	func _ready() -> void:
		name = "ContactShadowBatchLayer"
		top_level = true
		z_index = -1

	func register_shadow(shadow: ContactShadow) -> void:
		if shadow != null:
			shadow.sync_batch_pos()
			if not _shadows.has(shadow):
				_shadows.append(shadow)

	func unregister_shadow(shadow: ContactShadow) -> void:
		_shadows.erase(shadow)

	func _physics_process(_delta: float) -> void:
		for s: ContactShadow in _shadows:
			if is_instance_valid(s) and s.is_inside_tree() and s.is_visible_in_tree():
				s._prev_world_pos = s._curr_world_pos
				s._curr_world_pos = s.global_position

	func _process(_delta: float) -> void:
		if not _shadows.is_empty() or _had_drawn:
			_had_drawn = not _shadows.is_empty()
			queue_redraw()

	func _draw() -> void:
		var tex: Texture2D = ContactShadow._get_shadow_texture()
		if tex == null:
			return
		var frac: float = Engine.get_physics_interpolation_fraction()
		var write_idx: int = 0
		for i: int in range(_shadows.size()):
			var s: ContactShadow = _shadows[i]
			if not is_instance_valid(s) or not s.is_inside_tree():
				continue
			_shadows[write_idx] = s
			write_idx += 1
			if not s.is_visible_in_tree():
				continue
			var pos: Vector2 = s._prev_world_pos.lerp(s._curr_world_pos, frac)
			var rx_out: float = s.radius_x * 1.12
			var ry_out: float = s.radius_y * 1.12
			var mod_a: float = clampf(s.shadow_alpha * 1.65, 0.35, 1.0)
			draw_texture_rect(
				tex,
				Rect2(pos.x - rx_out, pos.y + s.offset_y - ry_out, rx_out * 2.0, ry_out * 2.0),
				false,
				Color(1.0, 1.0, 1.0, mod_a)
			)
		if write_idx < _shadows.size():
			_shadows.resize(write_idx)


static func _get_shadow_texture() -> ImageTexture:
	if _shadow_tex != null:
		return _shadow_tex
	var img := Image.create(TEX_W, TEX_H, false, Image.FORMAT_RGBA8)
	var half_w: float = float(TEX_W) * 0.5
	var half_h: float = float(TEX_H) * 0.5
	for y: int in range(TEX_H):
		var dy: float = (float(y) + 0.5 - half_h) / half_h
		for x: int in range(TEX_W):
			var dx: float = (float(x) + 0.5 - half_w) / half_w
			var d_out: float = sqrt((dx / 0.96) * (dx / 0.96) + (dy / 0.96) * (dy / 0.96))
			if d_out >= 1.0:
				img.set_pixel(x, y, Color(0.031, 0.027, 0.078, 0.0))
				continue
			var cov_out: float = clampf((1.0 - d_out) * 16.0, 0.0, 1.0)
			var a_out: float = 0.38 * cov_out
			var d_in: float = sqrt((dx / 0.74) * (dx / 0.74) + (dy / 0.72) * (dy / 0.72))
			var a_in: float = 0.0
			if d_in < 1.0:
				a_in = 0.44 * clampf((1.0 - d_in) * 16.0, 0.0, 1.0)
			var alpha: float = clampf(a_out + a_in * (1.0 - a_out), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.031, 0.027, 0.078, alpha))
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


func _find_batch_host() -> Node:
	var p: Node = get_parent()
	while p != null:
		if p.name == "World":
			return p
		p = p.get_parent()
	return null


func sync_batch_pos() -> void:
	if is_inside_tree():
		var gp: Vector2 = global_position
		_prev_world_pos = gp
		_curr_world_pos = gp


func _enter_tree() -> void:
	sync_batch_pos()
	_sync_batch_registration()


func _ready() -> void:
	z_index = -1
	show_behind_parent = true
	_get_shadow_texture()
	sync_batch_pos()
	_sync_batch_registration()
	if not _batched:
		queue_redraw()


func _exit_tree() -> void:
	if _batch_layer != null and is_instance_valid(_batch_layer):
		_batch_layer.unregister_shadow(self)
	_batch_layer = null
	_batched = false


func _sync_batch_registration() -> void:
	if not is_inside_tree():
		return
	var host: Node = _find_batch_host()
	if host == null:
		_batched = false
		return
	var hid: int = host.get_instance_id()
	var layer: ContactShadowBatchLayer = _batch_layers.get(hid, null) as ContactShadowBatchLayer
	if layer == null or not is_instance_valid(layer):
		layer = host.get_node_or_null("ContactShadowBatchLayer") as ContactShadowBatchLayer
		if layer == null:
			layer = ContactShadowBatchLayer.new()
			host.add_child(layer)
		_batch_layers[hid] = layer
	_batch_layer = layer
	_batch_layer.register_shadow(self)
	_batched = true


func configure(rx: float, ry: float, off_y: float, alpha: float = 0.42) -> void:
	radius_x = maxf(2.0, rx)
	radius_y = maxf(1.5, ry)
	offset_y = off_y
	shadow_alpha = clampf(alpha, 0.0, 0.95)
	sync_batch_pos()
	if not _batched:
		queue_redraw()


func _draw() -> void:
	if _batched:
		return
	var tex: Texture2D = _get_shadow_texture()
	if tex == null:
		return
	var rx_out: float = radius_x * 1.12
	var ry_out: float = radius_y * 1.12
	var mod_a: float = clampf(shadow_alpha * 1.65, 0.35, 1.0)
	draw_texture_rect(
		tex,
		Rect2(-rx_out, offset_y - ry_out, rx_out * 2.0, ry_out * 2.0),
		false,
		Color(1.0, 1.0, 1.0, mod_a)
	)


static func attach(target: Node2D, rx: float = 16.0, ry: float = 7.0, off_y: float = 14.0, alpha: float = 0.42) -> ContactShadow:
	if target == null or not is_instance_valid(target):
		return null
	var existing := target.get_node_or_null("ContactShadow") as ContactShadow
	if existing != null:
		existing.configure(rx, ry, off_y, alpha)
		existing.sync_batch_pos()
		return existing
	var shadow := ContactShadow.new()
	shadow.name = "ContactShadow"
	shadow.configure(rx, ry, off_y, alpha)
	target.add_child(shadow)
	return shadow
