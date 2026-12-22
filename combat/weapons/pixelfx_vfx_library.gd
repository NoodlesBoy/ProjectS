class_name PixelFxLibrary
extends RefCounted

## Shared PixelFX sprite-sheet catalog & renderer for all weapon/skill VFX.
## Assets live under res://assets/vfx/pixelfx/ (generated via patch-gg/pixelfx).

const SPECS: Dictionary = {
	"sword_slash": {
		"path": "res://assets/vfx/pixelfx/pfx_sword_slash.png",
		"frames": 24,
		"fps": 30.0,
		"loop": false,
		"fw": 136,
		"fh": 104,
		"cols": 5
	},
	"double_slash": {
		"path": "res://assets/vfx/pixelfx/pfx_double_slash.png",
		"frames": 25,
		"fps": 30.0,
		"loop": false,
		"fw": 164,
		"fh": 108,
		"cols": 5
	},
	"spin_slash": {
		"path": "res://assets/vfx/pixelfx/pfx_spin_slash.png",
		"frames": 25,
		"fps": 30.0,
		"loop": false,
		"fw": 208,
		"fh": 104,
		"cols": 4
	},
	"energy_core": {
		"path": "res://assets/vfx/pixelfx/pfx_energy_core.png",
		"frames": 72,
		"fps": 30.0,
		"loop": true,
		"fw": 112,
		"fh": 100,
		"cols": 9
	},
	"emp_blast": {
		"path": "res://assets/vfx/pixelfx/pfx_emp_blast.png",
		"frames": 97,
		"fps": 30.0,
		"loop": false,
		"fw": 152,
		"fh": 116,
		"cols": 9
	},
	"plasma_explosion": {
		"path": "res://assets/vfx/pixelfx/pfx_plasma_explosion.png",
		"frames": 52,
		"fps": 30.0,
		"loop": false,
		"fw": 224,
		"fh": 200,
		"cols": 7
	},
	"laser_bolt": {
		"path": "res://assets/vfx/pixelfx/pfx_laser_bolt.png",
		"frames": 15,
		"fps": 30.0,
		"loop": true,
		"fw": 128,
		"fh": 32,
		"cols": 2
	},
	"hit_spark": {
		"path": "res://assets/vfx/pixelfx/pfx_hit_spark.png",
		"frames": 16,
		"fps": 30.0,
		"loop": false,
		"fw": 136,
		"fh": 80,
		"cols": 4
	},
	"small_explosion": {
		"path": "res://assets/vfx/pixelfx/pfx_small_explosion.png",
		"frames": 163,
		"fps": 30.0,
		"loop": false,
		"fw": 300,
		"fh": 240,
		"cols": 12
	},
	"energy_disc": {
		"path": "res://assets/vfx/pixelfx/pfx_energy_disc.png",
		"frames": 15,
		"fps": 30.0,
		"loop": true,
		"fw": 120,
		"fh": 52,
		"cols": 3
	},
	"teleporter_pad": {
		"path": "res://assets/vfx/pixelfx/pfx_teleporter_pad.png",
		"frames": 72,
		"fps": 30.0,
		"loop": true,
		"fw": 96,
		"fh": 104,
		"cols": 9
	},
	"lightning_strike": {
		"path": "res://assets/vfx/pixelfx/pfx_lightning_strike.png",
		"frames": 91,
		"fps": 30.0,
		"loop": false,
		"fw": 240,
		"fh": 264,
		"cols": 11
	}
}

static var _tex_cache: Dictionary = {}
static var _add_mat: CanvasItemMaterial = null
static var _batch_layers: Dictionary = {}


class PixelFxBatchLayer extends Node2D:
	const MAX_ACTIVE: int = 96
	var _items: Array[Dictionary] = []

	func _ready() -> void:
		name = "PixelFxBatchLayer"
		top_level = true
		z_index = 6
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		material = PixelFxLibrary.get_additive_material()
		set_process(false)

	func add_oneshot(effect_id: String, world_pos: Vector2, target_px: float, rot: float, flip_y: bool, dur: float, tint: Color) -> void:
		if _items.size() >= MAX_ACTIVE:
			_items.pop_front()
		_items.append({
			"id": effect_id,
			"pos": world_pos,
			"px": target_px,
			"rot": rot,
			"flip_y": flip_y,
			"elapsed": 0.0,
			"dur": maxf(0.05, dur),
			"tint": tint
		})
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		if _items.is_empty():
			set_process(false)
			return
		var write_idx: int = 0
		for i: int in range(_items.size()):
			var it: Dictionary = _items[i]
			var el: float = float(it["elapsed"]) + delta
			if el < float(it["dur"]):
				it["elapsed"] = el
				_items[write_idx] = it
				write_idx += 1
		_items.resize(write_idx)
		queue_redraw()
		if _items.is_empty():
			set_process(false)

	func _draw() -> void:
		var glow_tex: Texture2D = NeoTitanLighting.get_radial_light_texture()
		for it: Dictionary in _items:
			var eid: String = str(it["id"])
			var tex: Texture2D = PixelFxLibrary.get_texture(eid)
			if tex == null or not PixelFxLibrary.SPECS.has(eid):
				continue
			var spec: Dictionary = PixelFxLibrary.SPECS[eid] as Dictionary
			var total: int = maxi(1, int(spec["frames"]))
			var fw: float = float(spec["fw"])
			var fh: float = float(spec["fh"])
			var dur: float = float(it["dur"])
			var el: float = float(it["elapsed"])
			var p: float = clampf(el / dur, 0.0, 0.999)
			var f_idx: int = mini(int(floorf(p * float(total))), total - 1)
			var src: Rect2 = PixelFxLibrary.get_region(eid, f_idx)
			var pos: Vector2 = it["pos"] as Vector2
			var px: float = float(it["px"])
			var rot: float = float(it["rot"])
			var flip_y: bool = bool(it["flip_y"])
			var tint: Color = it["tint"] as Color
			# Batched additive glow halo (replaces per-hit PointLight2D)
			if glow_tex != null:
				var glow_r: float = clampf(px * 0.58, 36.0, 128.0)
				var glow_a: float = (1.0 - p) * 0.42
				draw_texture_rect(glow_tex, Rect2(pos - Vector2(glow_r, glow_r), Vector2(glow_r * 2.0, glow_r * 2.0)), false, Color(tint.r, tint.g, tint.b, glow_a))
			# Batched PixelFX frame
			var sf: float = px / maxf(1.0, maxf(fw, fh))
			draw_set_transform(pos, rot, Vector2(sf, -sf if flip_y else sf))
			draw_texture_rect_region(tex, Rect2(-fw * 0.5, -fh * 0.5, fw, fh), src, tint)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _get_or_create_batch_layer(parent: Node) -> PixelFxBatchLayer:
	if parent == null or not parent.is_inside_tree():
		return null
	var tree: SceneTree = parent.get_tree()
	if tree == null:
		return null
	var host: Node = tree.current_scene if tree.current_scene != null else tree.root
	if host == null:
		return null
	var hid: int = host.get_instance_id()
	if _batch_layers.has(hid):
		var existing: Variant = _batch_layers[hid]
		if existing is PixelFxBatchLayer and is_instance_valid(existing):
			return existing as PixelFxBatchLayer
	var layer := PixelFxBatchLayer.new()
	host.add_child(layer)
	_batch_layers[hid] = layer
	return layer


static func get_additive_material() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


static func prewarm_common() -> void:
	get_additive_material()
	for eid: String in [
		"sword_slash",
		"double_slash",
		"spin_slash",
		"hit_spark",
		"plasma_explosion",
		"laser_bolt",
		"energy_core",
		"energy_disc",
		"emp_blast"
	]:
		get_texture(eid)


static func get_texture(effect_id: String) -> Texture2D:
	if _tex_cache.has(effect_id):
		return _tex_cache[effect_id] as Texture2D
	if not SPECS.has(effect_id):
		return null
	var path: String = str((SPECS[effect_id] as Dictionary).get("path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	_tex_cache[effect_id] = tex
	return tex


static func get_region(effect_id: String, frame_idx: int) -> Rect2:
	if not SPECS.has(effect_id):
		return Rect2()
	var spec: Dictionary = SPECS[effect_id] as Dictionary
	var total: int = int(spec["frames"])
	var idx: int = clampi(frame_idx, 0, maxi(0, total - 1))
	var cols: int = maxi(1, int(spec["cols"]))
	var fw: float = float(spec["fw"])
	var fh: float = float(spec["fh"])
	var col: int = idx % cols
	var row: int = idx / cols
	return Rect2(float(col) * fw, float(row) * fh, fw, fh)


static func get_frame_index(effect_id: String, elapsed: float, fps_mult: float = 1.0) -> int:
	if not SPECS.has(effect_id):
		return 0
	var spec: Dictionary = SPECS[effect_id] as Dictionary
	var total: int = maxi(1, int(spec["frames"]))
	var fps: float = float(spec["fps"]) * maxf(0.1, fps_mult)
	var raw: int = int(floorf(maxf(0.0, elapsed) * fps))
	if bool(spec.get("loop", false)):
		return raw % total
	return mini(raw, total - 1)


static func draw_frame(
	canvas: CanvasItem,
	effect_id: String,
	elapsed: float,
	pos: Vector2,
	target_px: float,
	rot: float = 0.0,
	tint: Color = Color.WHITE,
	fps_mult: float = 1.0
) -> void:
	if canvas == null or not SPECS.has(effect_id):
		return
	var tex: Texture2D = get_texture(effect_id)
	if tex == null:
		return
	var spec: Dictionary = SPECS[effect_id] as Dictionary
	var fw: float = float(spec["fw"])
	var fh: float = float(spec["fh"])
	var max_dim: float = maxf(fw, fh)
	var sf: float = target_px / maxf(1.0, max_dim)
	var idx: int = get_frame_index(effect_id, elapsed, fps_mult)
	var src: Rect2 = get_region(effect_id, idx)
	var dst := Rect2(-fw * 0.5, -fh * 0.5, fw, fh)
	canvas.draw_set_transform(pos, rot, Vector2(sf, sf))
	canvas.draw_texture_rect_region(tex, dst, src, tint)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func spawn_oneshot(
	parent: Node,
	effect_id: String,
	pos: Vector2,
	target_px: float,
	rot: float = 0.0,
	flip_y: bool = false,
	duration_override: float = -1.0,
	tint: Color = Color.WHITE,
	_z_idx: int = 5
) -> Node2D:
	if parent == null or not parent.is_inside_tree() or not SPECS.has(effect_id):
		return null
	var spec: Dictionary = SPECS[effect_id] as Dictionary
	var total: int = int(spec["frames"])
	var fps: float = float(spec["fps"])
	var dur: float = duration_override if duration_override > 0.0 else (float(total) / maxf(1.0, fps))
	var world_pos: Vector2 = (parent as Node2D).to_global(pos) if parent is Node2D else pos
	var layer := _get_or_create_batch_layer(parent)
	if layer != null:
		layer.add_oneshot(effect_id, world_pos, target_px, rot, flip_y, dur, tint)
	return layer
