class_name LevelUpBanner
extends CanvasLayer

## Crisp pixel-arcade "Lên Level!" / "Level UP!" / "레벨 업!" white-to-gold gradient banner.
## Spawns above Sam's screen position on level-up and animates smoothly even while
## LevelUpModal pauses SceneTree (process_mode = PROCESS_MODE_ALWAYS, layer = 28).

const GRADIENT_SHADER_PATH: String = "res://shaders/arcade_title_gradient.gdshader"
const FONT_PIXEL_EN: Font = preload("res://ui/theme/font_arcade.tres")
const FONT_PIXEL_VN: Font = preload("res://ui/theme/font_pixel_vn.tres")
const FONT_PIXEL_KO: Font = preload("res://assets/fonts/Galmuri11.ttf")

const DURATION_SEC: float = 1.65

var _root: Control = null
var _anchor: Control = null
var _spark_ctrl: Control = null
var _label: Label = null
var _elapsed: float = 0.0
var _sparkles: Array[Dictionary] = []


func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS


func show_at_screen_pos(screen_pos: Vector2) -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(540.0, 960.0)
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		vp_size = Vector2(540.0, 960.0)

	var clamped_pos := Vector2(
		clampf(screen_pos.x, 128.0, vp_size.x - 128.0),
		clampf(screen_pos.y - 54.0, 118.0, vp_size.y - 160.0)
	)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_anchor = Control.new()
	_anchor.position = clamped_pos
	_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_anchor)

	# Pixel sparkle burst layer behind the text
	_spark_ctrl = Control.new()
	_spark_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spark_ctrl.draw.connect(_on_sparkles_draw)
	_anchor.add_child(_spark_ctrl)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_sparkles.clear()
	for i: int in range(14):
		var ang: float = (TAU * float(i) / 14.0) + rng.randf_range(-0.18, 0.18)
		var spd: float = rng.randf_range(58.0, 128.0)
		var is_white: bool = (i % 3 == 0)
		_sparkles.append({
			"dir": Vector2(cos(ang), sin(ang) * 0.58),
			"spd": spd,
			"size": 5.0 if (i % 2 == 0) else 3.5,
			"col": Color(1.0, 1.0, 1.0, 1.0) if is_white else Color(1.0, 0.90, 0.28, 1.0)
		})

	var lang: String = "en"
	if has_node("/root/L10n"):
		lang = str(get_node("/root/L10n").call("get_language"))
	var text_str: String = "Level UP!"
	var font_use: Font = FONT_PIXEL_EN
	var font_sz: int = 24
	var glyph_top: float = 24.0
	var glyph_h: float = 20.0
	match lang:
		"vi":
			text_str = "Lên Level!"
			font_use = FONT_PIXEL_VN
			font_sz = 44
			glyph_top = 20.0
			glyph_h = 24.0
		"ko":
			text_str = "레벨 업!"
			font_use = FONT_PIXEL_KO
			font_sz = 30
			glyph_top = 18.0
			glyph_h = 28.0
		_:
			text_str = "Level UP!"
			font_use = FONT_PIXEL_EN
			font_sz = 24
			glyph_top = 24.0
			glyph_h = 20.0

	_label = Label.new()
	_label.set_meta("_l10n_ignore", true)
	_label.text = text_str
	_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", font_use)
	_label.add_theme_font_size_override("font_size", font_sz)
	_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0.031, 0.027, 0.078, 1.0))
	_label.add_theme_color_override("font_shadow_color", Color(0.76, 0.44, 0.02, 0.92))
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 3)
	_label.add_theme_constant_override("shadow_outline_size", 2)

	# Stepped pixel white-to-gold gradient shader
	if ResourceLoader.exists(GRADIENT_SHADER_PATH):
		var sh := load(GRADIENT_SHADER_PATH) as Shader
		if sh != null:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("top_color", Color(1.0, 1.0, 1.0, 1.0))
			mat.set_shader_parameter("mid_color", Color(1.0, 0.965, 0.54, 1.0))
			mat.set_shader_parameter("bot_color", Color(1.0, 0.72, 0.06, 1.0))
			mat.set_shader_parameter("glyph_top_y", glyph_top)
			mat.set_shader_parameter("glyph_height", glyph_h)
			mat.set_shader_parameter("steps", 5.0)
			_label.material = mat

	var box_w: float = 340.0
	var box_h: float = 64.0
	_label.position = Vector2(-box_w * 0.5, -box_h * 0.5)
	_label.size = Vector2(box_w, box_h)
	_label.pivot_offset = Vector2(box_w * 0.5, box_h * 0.5)
	_anchor.add_child(_label)

	# Juicy pop-in spring + smooth rise + clean fade (works even when SceneTree is paused!)
	_label.scale = Vector2(0.42, 0.42)
	_anchor.modulate = Color(1.0, 1.0, 1.0, 0.0)

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(_anchor, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_label, "scale", Vector2(1.22, 1.22), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_anchor, "position:y", clamped_pos.y - 62.0, DURATION_SEC).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_property(_label, "scale", Vector2(1.0, 1.0), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.76)
	tw.tween_property(_anchor, "modulate:a", 0.0, 0.52).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _process(delta: float) -> void:
	_elapsed += delta
	if _spark_ctrl != null and is_instance_valid(_spark_ctrl):
		_spark_ctrl.queue_redraw()


func _on_sparkles_draw() -> void:
	if _spark_ctrl == null:
		return
	var prog: float = clampf(_elapsed / 0.95, 0.0, 1.0)
	if prog >= 1.0:
		return
	var alpha: float = (1.0 - prog) * (1.0 - prog)
	for sp: Dictionary in _sparkles:
		var dir: Vector2 = sp["dir"] as Vector2
		var spd: float = float(sp["spd"])
		var sz: float = float(sp["size"])
		var c: Color = sp["col"] as Color
		var dist: float = spd * (1.0 - pow(1.0 - prog, 2.2))
		var p := Vector2(snappedf(dir.x * dist, 2.0), snappedf(dir.y * dist, 2.0))
		# Crisp pixel cross-sparkle
		_spark_ctrl.draw_rect(Rect2(p.x - sz * 0.5, p.y - sz * 0.5, sz, sz), Color(c.r, c.g, c.b, alpha))
		if sz >= 4.0:
			_spark_ctrl.draw_rect(Rect2(p.x - sz, p.y - 1.0, sz * 2.0, 2.0), Color(c.r, c.g, c.b, alpha * 0.72))
			_spark_ctrl.draw_rect(Rect2(p.x - 1.0, p.y - sz, 2.0, sz * 2.0), Color(c.r, c.g, c.b, alpha * 0.72))
