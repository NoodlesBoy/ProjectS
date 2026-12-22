class_name NeonVfxLayer
extends Node2D

## Self-contained Real 2D Bloom & Additive HDR Glow VFX Pool.
## Combines a real WorldEnvironment 2D Glow (BG_CANVAS) pass with a dual-stage
## optical radial bloom texture (128x128) and HDR overbright white cores.

const MAX_RINGS: int = 32
const MAX_PUFFS: int = 40
const MAX_SPARKS: int = 80

var glow_tex: Texture2D = null

var _rings: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _world_env: WorldEnvironment = null
var _env: Environment = null
var _active_vfx_style: String = "pixelfx"


func _ready() -> void:
	top_level = true
	z_index = 8
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat
	glow_tex = _build_radial_glow_texture(128)
	_setup_2d_glow_environment()
	var cp: Node = get_node_or_null("/root/CampaignProgress") if is_inside_tree() else null
	if cp != null and cp.has_signal("progress_changed"):
		if not cp.is_connected("progress_changed", _on_progress_changed):
			cp.connect("progress_changed", _on_progress_changed)


func _exit_tree() -> void:
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null and cp.has_signal("progress_changed"):
		if cp.is_connected("progress_changed", _on_progress_changed):
			cp.disconnect("progress_changed", _on_progress_changed)


func _on_progress_changed() -> void:
	_apply_vfx_style_to_env()


func _setup_2d_glow_environment() -> void:
	if not is_inside_tree() or get_viewport() == null:
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_hdr_scale = 1.8
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for lvl: int in range(7):
		env.set_glow_level(lvl, lvl <= 2)
	_env = env
	_apply_vfx_style_to_env()
	_world_env = WorldEnvironment.new()
	_world_env.name = "Neon2DGlowEnv"
	_world_env.environment = env
	add_child(_world_env)


func _apply_vfx_style_to_env() -> void:
	_active_vfx_style = get_active_vfx_style(get_tree())
	if _env == null:
		return
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var use_hdr: bool = vp != null and vp.use_hdr_2d
	_env.glow_enabled = (_active_vfx_style == "neon" or _active_vfx_style == "hybrid") and use_hdr
	_env.glow_hdr_threshold = 1.08
	_env.glow_bloom = 0.0
	_env.glow_intensity = 0.72
	_env.glow_strength = 0.85


static func get_active_vfx_style(tree: SceneTree) -> String:
	if tree == null or tree.root == null:
		return "pixelfx"
	var cp: Node = tree.root.get_node_or_null("CampaignProgress")
	if cp != null and cp.has_method("get_vfx_style"):
		return str(cp.call("get_vfx_style"))
	return "pixelfx"


static func _build_radial_glow_texture(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			if d >= 1.0:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			else:
				var edge_fade: float = clampf((1.0 - d) * 3.5, 0.0, 1.0)
				var core_a: float = exp(-d * d * 11.0) * 0.85
				var aura_a: float = exp(-d * 3.4) * 0.55
				var a: float = clampf((core_a + aura_a) * edge_fade, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func draw_neon_orb(canvas: CanvasItem, pos: Vector2, radius: float, halo_col: Color, core_col: Color = Color.WHITE) -> void:
	if canvas == null:
		return
	var hdr_halo := Color(halo_col.r * 1.45, halo_col.g * 1.45, halo_col.b * 1.45, halo_col.a * 0.72)
	var hdr_core := Color(core_col.r * 1.9, core_col.g * 1.9, core_col.b * 1.9, core_col.a)
	if glow_tex != null:
		var wide_sz: float = radius * 5.2
		canvas.draw_texture_rect(
			glow_tex,
			Rect2(pos - Vector2(wide_sz * 0.5, wide_sz * 0.5), Vector2(wide_sz, wide_sz)),
			false,
			Color(halo_col.r, halo_col.g, halo_col.b, halo_col.a * 0.36)
		)
		var halo_sz: float = radius * 3.0
		canvas.draw_texture_rect(
			glow_tex,
			Rect2(pos - Vector2(halo_sz * 0.5, halo_sz * 0.5), Vector2(halo_sz, halo_sz)),
			false,
			hdr_halo
		)
		var core_sz: float = radius * 1.55
		canvas.draw_texture_rect(
			glow_tex,
			Rect2(pos - Vector2(core_sz * 0.5, core_sz * 0.5), Vector2(core_sz, core_sz)),
			false,
			hdr_core
		)
	else:
		canvas.draw_circle(pos, radius * 0.58, hdr_core)


func spawn_shockwave(pos: Vector2, max_radius: float, col: Color = Color(0.95, 0.98, 1.0, 0.95), duration: float = 0.20) -> void:
	if _rings.size() >= MAX_RINGS:
		_rings.pop_front()
	_rings.append({
		"pos": pos,
		"max_r": maxf(10.0, max_radius),
		"ttl": duration,
		"max_ttl": duration,
		"col": col
	})


func spawn_explosion(pos: Vector2, radius: float, outer_col: Color = Color(1.0, 0.52, 0.12, 0.95), core_col: Color = Color(1.0, 0.96, 0.72, 1.0)) -> void:
	spawn_shockwave(pos, radius * 1.35, Color(1.0, 0.95, 0.85, 0.92), 0.24)
	var puff_count: int = 5
	for i: int in range(puff_count):
		if _puffs.size() >= MAX_PUFFS:
			_puffs.pop_front()
		var ang: float = TAU * float(i) / float(puff_count) + randf_range(-0.35, 0.35)
		var dist: float = randf_range(0.0, radius * 0.36)
		var p_r: float = randf_range(radius * 0.36, radius * 0.62)
		_puffs.append({
			"pos": pos + Vector2(cos(ang), sin(ang)) * dist,
			"vel": Vector2(cos(ang), sin(ang)) * randf_range(18.0, 55.0),
			"r": p_r,
			"ttl": randf_range(0.18, 0.30),
			"max_ttl": 0.30,
			"outer": outer_col,
			"core": core_col
		})
	spawn_sparks(pos, 6, outer_col)


func spawn_sparks(pos: Vector2, count: int, col: Color, dir_hint: Vector2 = Vector2.ZERO) -> void:
	var has_dir: bool = dir_hint.length_squared() > 0.01
	var base_ang: float = dir_hint.angle() if has_dir else 0.0
	for _i: int in range(count):
		if _sparks.size() >= MAX_SPARKS:
			_sparks.pop_front()
		var ang: float = (base_ang + randf_range(-1.1, 1.1)) if has_dir else randf_range(0.0, TAU)
		var spd: float = randf_range(120.0, 290.0)
		_sparks.append({
			"pos": pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"ttl": randf_range(0.12, 0.24),
			"max_ttl": 0.24,
			"col": col
		})


func _process(delta: float) -> void:
	var dirty: bool = false
	if not _rings.is_empty():
		dirty = true
		var keep_r: Array[Dictionary] = []
		for r: Dictionary in _rings:
			var t: float = float(r["ttl"]) - delta
			if t > 0.0:
				r["ttl"] = t
				keep_r.append(r)
		_rings = keep_r

	if not _puffs.is_empty():
		dirty = true
		var keep_p: Array[Dictionary] = []
		for p: Dictionary in _puffs:
			var t: float = float(p["ttl"]) - delta
			if t > 0.0:
				p["ttl"] = t
				p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
				keep_p.append(p)
		_puffs = keep_p

	if not _sparks.is_empty():
		dirty = true
		var keep_s: Array[Dictionary] = []
		for s: Dictionary in _sparks:
			var t: float = float(s["ttl"]) - delta
			if t > 0.0:
				s["ttl"] = t
				var v: Vector2 = (s["vel"] as Vector2) * (1.0 - minf(1.0, delta * 5.0))
				s["vel"] = v
				s["pos"] = (s["pos"] as Vector2) + v * delta
				keep_s.append(s)
		_sparks = keep_s

	if dirty:
		queue_redraw()


func _draw() -> void:
	for p: Dictionary in _puffs:
		var prog: float = 1.0 - float(p["ttl"]) / maxf(0.01, float(p["max_ttl"]))
		var pos: Vector2 = p["pos"] as Vector2
		var r: float = float(p["r"]) * lerpf(0.75, 1.35, prog)
		var alpha: float = (1.0 - prog)
		var outer: Color = p["outer"] as Color
		outer.a *= alpha * 0.85
		var core: Color = p["core"] as Color
		core.a *= alpha
		draw_neon_orb(self, pos, r * 0.78, outer, core)

	for r: Dictionary in _rings:
		var prog: float = 1.0 - float(r["ttl"]) / maxf(0.01, float(r["max_ttl"]))
		var pos: Vector2 = r["pos"] as Vector2
		var rad: float = float(r["max_r"]) * lerpf(0.28, 1.0, prog)
		var col: Color = r["col"] as Color
		col.a *= (1.0 - prog)
		var w: float = lerpf(4.8, 1.6, prog)
		if glow_tex != null:
			var halo_sz: float = rad * 2.4
			draw_texture_rect(
				glow_tex,
				Rect2(pos - Vector2(halo_sz * 0.5, halo_sz * 0.5), Vector2(halo_sz, halo_sz)),
				false,
				Color(col.r, col.g, col.b, col.a * 0.24)
			)
		draw_arc(pos, rad, 0.0, TAU, 24, Color(col.r * 1.3, col.g * 1.3, col.b * 1.3, col.a), w)
		draw_arc(pos, rad * 0.94, 0.0, TAU, 24, Color(1.6, 1.6, 1.6, col.a * 0.9), maxf(1.0, w * 0.45))

	for s: Dictionary in _sparks:
		var prog: float = 1.0 - float(s["ttl"]) / maxf(0.01, float(s["max_ttl"]))
		var pos: Vector2 = s["pos"] as Vector2
		var vel: Vector2 = s["vel"] as Vector2
		var col: Color = s["col"] as Color
		col.a *= (1.0 - prog)
		var tail: Vector2 = pos - vel.normalized() * lerpf(12.0, 3.0, prog)
		draw_line(tail, pos, Color(col.r * 1.4, col.g * 1.4, col.b * 1.4, col.a), 2.8)
		if glow_tex != null:
			draw_texture_rect(glow_tex, Rect2(pos - Vector2(10.0, 10.0), Vector2(20.0, 20.0)), false, Color(col.r, col.g, col.b, col.a * 0.65))
		draw_circle(pos, 2.0, Color(1.6, 1.6, 1.6, col.a))
