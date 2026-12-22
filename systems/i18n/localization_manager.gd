extends Node

## Global EN (default) / VI / KO localization manager with live tree translation
## and procedural crisp UK / Vietnam / South Korea flag icons.

signal language_changed(lang: String)

const VALID_LANGUAGES: Array[String] = ["en", "vi", "ko"]
const DEFAULT_LANGUAGE: String = "en"
const TRANSLATIONS_PATH: String = "res://data/i18n/translations.json"

var _table: Dictionary = {}
var _current_lang: String = DEFAULT_LANGUAGE
var _flag_cache: Dictionary = {}
var test_language_override: String = ""


func _ready() -> void:
	_load_translations()
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null and cp.has_method("get_language"):
		_current_lang = str(cp.call("get_language"))
	else:
		_current_lang = DEFAULT_LANGUAGE
	if get_tree() != null:
		get_tree().node_added.connect(_on_node_added)
		if get_tree().current_scene != null:
			call_deferred("apply_to_tree", get_tree().current_scene)


func _load_translations() -> void:
	_table.clear()
	if not FileAccess.file_exists(TRANSLATIONS_PATH):
		return
	var f := FileAccess.open(TRANSLATIONS_PATH, FileAccess.READ)
	if f == null:
		return
	var raw: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		_table = parsed as Dictionary


func get_language() -> String:
	if not test_language_override.is_empty() and VALID_LANGUAGES.has(test_language_override):
		return test_language_override
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null and cp.has_method("get_language"):
		var lang: String = str(cp.call("get_language"))
		if VALID_LANGUAGES.has(lang):
			_current_lang = lang
			return lang
	return _current_lang


func set_language(lang: String) -> void:
	var clean: String = lang if VALID_LANGUAGES.has(lang) else DEFAULT_LANGUAGE
	_current_lang = clean
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null and cp.has_method("update_settings"):
		cp.call("update_settings", {"language": clean})
	language_changed.emit(clean)
	if get_tree() != null and get_tree().current_scene != null:
		apply_to_tree(get_tree().current_scene)


func t(src: String) -> String:
	if src.is_empty():
		return src
	var lang: String = get_language()
	if lang == "vi":
		return src
	if _table.has(src):
		var entry: Variant = _table[src]
		if entry is Dictionary:
			var val: String = str((entry as Dictionary).get(lang, ""))
			if not val.is_empty():
				return val
	var trimmed: String = src.strip_edges()
	if trimmed != src and _table.has(trimmed):
		var entry2: Variant = _table[trimmed]
		if entry2 is Dictionary:
			var val2: String = str((entry2 as Dictionary).get(lang, ""))
			if not val2.is_empty():
				return src.replace(trimmed, val2)
	return src


func _on_node_added(node: Node) -> void:
	if node is Control:
		call_deferred("_translate_weak", weakref(node))


func _translate_weak(ref: WeakRef) -> void:
	if ref == null:
		return
	var obj: Variant = ref.get_ref()
	if obj is Node and is_instance_valid(obj):
		translate_node(obj as Node)


func apply_to_tree(root: Node) -> void:
	if root == null or not is_instance_valid(root):
		return
	translate_node(root)
	for child: Node in root.get_children():
		apply_to_tree(child)


func translate_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.has_meta("_l10n_ignore"):
		return
	if node is OptionButton:
		var opt := node as OptionButton
		var orig_items: Array = []
		if opt.has_meta("_l10n_items"):
			orig_items = opt.get_meta("_l10n_items") as Array
		if orig_items.size() != opt.item_count:
			orig_items = []
			for i: int in range(opt.item_count):
				orig_items.append(opt.get_item_text(i))
			opt.set_meta("_l10n_items", orig_items)
		for i: int in range(mini(opt.item_count, orig_items.size())):
			opt.set_item_text(i, t(str(orig_items[i])))
	elif node is Button:
		var btn := node as Button
		var src: String = str(btn.get_meta("_l10n_src")) if btn.has_meta("_l10n_src") else btn.text
		if not btn.has_meta("_l10n_src") and not btn.text.is_empty():
			btn.set_meta("_l10n_src", btn.text)
			src = btn.text
		if not src.is_empty() and _table.has(src):
			btn.text = t(src)
	elif node is Label:
		var lbl := node as Label
		var src: String = str(lbl.get_meta("_l10n_src")) if lbl.has_meta("_l10n_src") else lbl.text
		if not lbl.has_meta("_l10n_src") and not lbl.text.is_empty():
			lbl.set_meta("_l10n_src", lbl.text)
			src = lbl.text
		if not src.is_empty() and _table.has(src):
			lbl.text = t(src)
	elif node is RichTextLabel:
		var rtl := node as RichTextLabel
		var src: String = str(rtl.get_meta("_l10n_src")) if rtl.has_meta("_l10n_src") else rtl.text
		if not rtl.has_meta("_l10n_src") and not rtl.text.is_empty():
			rtl.set_meta("_l10n_src", rtl.text)
			src = rtl.text
		if not src.is_empty() and _table.has(src):
			rtl.text = t(src)


func get_flag_texture(lang: String) -> ImageTexture:
	if _flag_cache.has(lang):
		return _flag_cache[lang] as ImageTexture
	var tex: ImageTexture = null
	match lang:
		"vi":
			tex = _build_vn_flag()
		"ko":
			tex = _build_kr_flag()
		_:
			tex = _build_uk_flag()
	_flag_cache[lang] = tex
	return tex


func _build_uk_flag() -> ImageTexture:
	var w: int = 108
	var h: int = 72
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var navy := Color(0.004, 0.13, 0.41, 1.0)
	var white := Color(1.0, 1.0, 1.0, 1.0)
	var red := Color(0.80, 0.06, 0.18, 1.0)
	img.fill(navy)
	for y: int in range(h):
		for x: int in range(w):
			var nx: float = float(x) / float(w - 1)
			var ny: float = float(y) / float(h - 1)
			var d1: float = absf(nx - ny)
			var d2: float = absf(nx - (1.0 - ny))
			if d1 < 0.13 or d2 < 0.13:
				img.set_pixel(x, y, white)
			if d1 < 0.055 or d2 < 0.055:
				img.set_pixel(x, y, red)
			if absf(float(x) - float(w - 1) * 0.5) <= 10.5 or absf(float(y) - float(h - 1) * 0.5) <= 10.5:
				img.set_pixel(x, y, white)
			if absf(float(x) - float(w - 1) * 0.5) <= 6.0 or absf(float(y) - float(h - 1) * 0.5) <= 6.0:
				img.set_pixel(x, y, red)
	img.resize(72, 48, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


func _build_vn_flag() -> ImageTexture:
	var w: int = 108
	var h: int = 72
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var red := Color(0.855, 0.145, 0.114, 1.0)
	var gold := Color(1.0, 0.92, 0.08, 1.0)
	img.fill(red)
	var cx: float = float(w - 1) * 0.5
	var cy: float = float(h - 1) * 0.5
	var r_out: float = 20.5
	var r_in: float = 8.0
	var pts: PackedVector2Array = []
	for i: int in range(10):
		var ang: float = -PI * 0.5 + float(i) * PI / 5.0
		var r: float = r_out if (i % 2 == 0) else r_in
		pts.append(Vector2(cx + cos(ang) * r, cy + sin(ang) * r))
	for y: int in range(h):
		for x: int in range(w):
			if Geometry2D.is_point_in_polygon(Vector2(float(x), float(y)), pts):
				img.set_pixel(x, y, gold)
	img.resize(72, 48, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


func _build_kr_flag() -> ImageTexture:
	var w: int = 108
	var h: int = 72
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var white := Color(0.98, 0.98, 1.0, 1.0)
	var red := Color(0.80, 0.10, 0.18, 1.0)
	var blue := Color(0.0, 0.28, 0.62, 1.0)
	var black := Color(0.08, 0.09, 0.12, 1.0)
	img.fill(white)
	var cx: float = float(w - 1) * 0.5
	var cy: float = float(h - 1) * 0.5
	var rad: float = 16.8
	for y: int in range(h):
		for x: int in range(w):
			var dx: float = float(x) - cx
			var dy: float = float(y) - cy
			var dist: float = sqrt(dx * dx + dy * dy)
			if dist <= rad:
				var top_half: bool = dy < 0.0
				var left_swirl: float = Vector2(dx + rad * 0.5, dy).length()
				var right_swirl: float = Vector2(dx - rad * 0.5, dy).length()
				if left_swirl <= rad * 0.5:
					img.set_pixel(x, y, red)
				elif right_swirl <= rad * 0.5:
					img.set_pixel(x, y, blue)
				else:
					img.set_pixel(x, y, red if top_half else blue)
	# 4 corner trigrams (crisp diagonal bar marks)
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			var bx: int = int(roundf(cx + float(sx) * 31.5))
			var by: int = int(roundf(cy + float(sy) * 19.5))
			for k: int in range(-1, 2):
				var ox: int = bx + k * sx * 3
				var oy: int = by - k * sy * 3
				for d: int in range(-6, 7):
					for th: int in range(-1, 2):
						var px: int = clampi(ox + d * sy + th, 2, w - 3)
						var py: int = clampi(oy + d * sx + th, 2, h - 3)
						img.set_pixel(px, py, black)
	img.resize(72, 48, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)
