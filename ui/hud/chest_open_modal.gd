class_name ChestOpenModal
extends CanvasLayer

## Vampire Survivors-style Cyberpunk Treasure Chest Opening Ceremony (~5.2s):
## - Phase 1 (0.0 -> 1.4s): Chest shakes & charges + upbeat synth buildup SFX (`chest_buildup`)
## - Phase 2 (1.4 -> 3.3s): 12 rotating neon gold/cyan/purple light rays + rapid slot-machine upgrade reel
## - Phase 3 (3.3 -> 5.2s): Flash burst + celebratory fanfare (`chest_fanfare`) + cascading neon-gold coin fountain + reward reveal!

signal closed()

const CHEST_TEX_PATH: String = "res://assets/sprites/elite_chest.png"
const BUILDUP_END_SEC: float = 2.0
const REEL_END_SEC: float = 6.0
const REVEAL_SETTLE_SEC: float = 8.0

@onready var _fx_layer: Control = $Root/FxCanvas
@onready var _chest_rect: TextureRect = %ChestIconRect
@onready var _reel_rect: TextureRect = %ReelIconRect
@onready var _title_label: Label = %ChestTitleLabel
@onready var _rewards_box: VBoxContainer = %RewardsBox
@onready var _claim_btn: Button = %ClaimButton

var _active: bool = false
var _elapsed: float = 0.0
var _revealed: bool = false
var _rewards: Array[Dictionary] = []
var _reel_textures: Array[Texture2D] = []
var _reel_timer: float = 0.0
var _reel_idx: int = 0
var _ray_angle: float = 0.0
var _flash_alpha: float = 0.0
var _coins: Array[Dictionary] = []
var _fireworks: Array[Dictionary] = []
var _base_chest_pos: Vector2 = Vector2.ZERO
var _unlock_played: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	if _fx_layer != null and not _fx_layer.draw.is_connected(_on_fx_draw):
		_fx_layer.draw.connect(_on_fx_draw)
	if _claim_btn != null:
		_claim_btn.pressed.connect(_on_claim_pressed)
	if _chest_rect != null:
		_base_chest_pos = _chest_rect.position
		if ResourceLoader.exists(CHEST_TEX_PATH):
			_chest_rect.texture = load(CHEST_TEX_PATH) as Texture2D


func open_chest(rewards: Array[Dictionary], reel_icon_paths: Array[String] = []) -> void:
	_rewards = rewards
	_reel_textures.clear()
	for p: String in reel_icon_paths:
		if not p.is_empty() and ResourceLoader.exists(p):
			var t := load(p) as Texture2D
			if t != null:
				_reel_textures.append(t)
	if _reel_textures.is_empty():
		for r: Dictionary in _rewards:
			var ip: String = str(r.get("icon_path", ""))
			if not ip.is_empty() and ResourceLoader.exists(ip):
				var t := load(ip) as Texture2D
				if t != null:
					_reel_textures.append(t)

	_active = true
	_elapsed = 0.0
	_revealed = false
	_reel_timer = 0.0
	_reel_idx = 0
	_ray_angle = 0.0
	_flash_alpha = 0.0
	_unlock_played = false
	_coins.clear()
	_fireworks.clear()

	for child: Node in _rewards_box.get_children():
		child.queue_free()
	_rewards_box.visible = false
	_claim_btn.visible = false
	_reel_rect.visible = false
	if _chest_rect != null and _chest_rect.get_parent() is Control:
		(_chest_rect.get_parent() as Control).visible = true
	_chest_rect.visible = true
	_chest_rect.scale = Vector2.ONE
	_chest_rect.modulate = Color.WHITE
	_title_label.text = L10n.t("ĐANG MỞ RƯƠNG ELITE...") if has_node("/root/L10n") else "ĐANG MỞ RƯƠNG ELITE..."

	visible = true
	set_process(true)
	_play_sfx("chest_buildup")


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return

	_elapsed += delta
	_flash_alpha = maxf(0.0, _flash_alpha - delta * 2.4)

	if not _revealed:
		if _elapsed < BUILDUP_END_SEC:
			var p: float = _elapsed / BUILDUP_END_SEC
			var shake: float = lerpf(2.0, 9.0, p * p)
			_chest_rect.position = _base_chest_pos + Vector2(randf_range(-shake, shake), randf_range(-shake * 0.6, shake * 0.6))
			var s: float = lerpf(1.0, 1.24, p)
			_chest_rect.scale = Vector2(s, s)
			_ray_angle += delta * (1.2 + 2.0 * p)
		elif _elapsed < REEL_END_SEC:
			var p: float = (_elapsed - BUILDUP_END_SEC) / (REEL_END_SEC - BUILDUP_END_SEC)
			if not _unlock_played:
				_unlock_played = true
				_play_sfx("chest_unlock")
			_chest_rect.visible = false
			_reel_rect.visible = true
			_ray_angle += delta * (3.2 + 5.5 * p)
			_reel_timer -= delta
			if _reel_timer <= 0.0 and not _reel_textures.is_empty():
				_reel_timer = lerpf(0.06, 0.14, p)
				_reel_idx = (_reel_idx + 1) % _reel_textures.size()
				_reel_rect.texture = _reel_textures[_reel_idx]
				var pulse_s: float = lerpf(1.15, 1.45, p)
				_reel_rect.scale = Vector2(pulse_s, pulse_s)
				_play_sfx_pitched("chest_reel_tick", lerpf(0.90, 1.48, p))
		else:
			_trigger_reveal()
	else:
		_ray_angle += delta * 1.15
		_update_celebration_particles(delta)

	if _fx_layer != null:
		_fx_layer.queue_redraw()


func _trigger_reveal() -> void:
	if _revealed:
		return
	_revealed = true
	_flash_alpha = 1.0
	_chest_rect.visible = false
	_reel_rect.visible = false
	if _chest_rect != null and _chest_rect.get_parent() is Control:
		(_chest_rect.get_parent() as Control).visible = false
	_stop_sfx("chest_buildup")
	_play_sfx("chest_fanfare")

	var count: int = _rewards.size()
	if count >= 3:
		_title_label.text = L10n.t("SIÊU RƯƠNG ELITE\nx3 NÂNG CẤP!")
	elif count == 2:
		_title_label.text = L10n.t("RƯƠNG ELITE\nx2 NÂNG CẤP!")
	else:
		_title_label.text = L10n.t("RƯƠNG ELITE\nx1 NÂNG CẤP!")

	_build_reward_rows()
	_rewards_box.visible = true
	_claim_btn.visible = true
	_claim_btn.grab_focus()
	_spawn_coin_fountain(56)
	_spawn_fireworks(6)


func _build_reward_rows() -> void:
	for child: Node in _rewards_box.get_children():
		child.queue_free()

	for r: Dictionary in _rewards:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER

		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.custom_minimum_size = Vector2(40, 40)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ip: String = str(r.get("icon_path", ""))
		if not ip.is_empty() and ResourceLoader.exists(ip):
			icon.texture = load(ip) as Texture2D
		row.add_child(icon)

		var lbl := Label.new()
		var lvl_txt: String = str(r.get("level_text", "")).strip_edges()
		var item_name: String = str(r.get("name", "Nâng cấp"))
		var tr_item_name: String = L10n.t(item_name) if has_node("/root/L10n") else item_name
		lbl.text = tr_item_name if lvl_txt.is_empty() else ("%s  (%s)" % [tr_item_name, L10n.t(lvl_txt) if has_node("/root/L10n") else lvl_txt])
		UiTypography.apply_subhead(lbl, 19, 3)
		var is_ult: bool = bool(r.get("is_ultimate", false)) or int(r.get("rarity", 0)) >= 4
		if is_ult:
			lbl.add_theme_color_override("font_color", Color.WHITE)
			if ResourceLoader.exists("res://shaders/rainbow_text.gdshader"):
				var rsh := load("res://shaders/rainbow_text.gdshader") as Shader
				if rsh != null:
					var mat := ShaderMaterial.new()
					mat.shader = rsh
					lbl.material = mat
		else:
			lbl.add_theme_color_override("font_color", RunUpgradeData.get_rarity_color(int(r.get("rarity", 0))))
		row.add_child(lbl)

		_rewards_box.add_child(row)


func _spawn_coin_fountain(count: int) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 10.0:
		vp = Vector2(540.0, 960.0)
	var origin := Vector2(vp.x * 0.5, vp.y * 0.44)
	for i: int in range(count):
		var ang: float = randf_range(-PI * 0.88, -PI * 0.12)
		var spd: float = randf_range(220.0, 560.0)
		_coins.append({
			"pos": origin + Vector2(randf_range(-18.0, 18.0), randf_range(-10.0, 10.0)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-10.0, 10.0),
			"size": randf_range(4.5, 8.0),
			"col": Color(1.0, 0.86, 0.16, 1.0) if (i % 3 != 0) else Color(0.0, 0.94, 1.0, 1.0)
		})


func _spawn_fireworks(count: int) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 10.0:
		vp = Vector2(540.0, 960.0)
	var colors: Array[Color] = [
		Color(1.0, 0.84, 0.18, 1.0),
		Color(0.0, 0.96, 1.0, 1.0),
		Color(0.88, 0.28, 1.0, 1.0)
	]
	for i: int in range(count):
		_fireworks.append({
			"pos": Vector2(randf_range(vp.x * 0.16, vp.x * 0.84), randf_range(vp.y * 0.18, vp.y * 0.48)),
			"age": -float(i) * 0.14,
			"max_age": 0.72,
			"col": colors[i % colors.size()]
		})


func _update_celebration_particles(delta: float) -> void:
	for c: Dictionary in _coins:
		var vel: Vector2 = c["vel"] as Vector2
		vel.y += 740.0 * delta
		c["vel"] = vel
		c["pos"] = (c["pos"] as Vector2) + vel * delta
		c["rot"] = float(c["rot"]) + float(c["spin"]) * delta
	for fw: Dictionary in _fireworks:
		fw["age"] = float(fw["age"]) + delta


func _on_fx_draw() -> void:
	if _fx_layer == null or not _active:
		return
	var sz: Vector2 = _fx_layer.size
	if sz.x < 10.0:
		sz = Vector2(540.0, 960.0)
	var center := Vector2(sz.x * 0.5, sz.y * 0.42)

	# Rotating 12-beam Vampire Survivors-style neon light rays
	if _elapsed >= 0.45:
		var ray_alpha: float = clampf((_elapsed - 0.45) * 0.65, 0.0, 0.36) if not _revealed else 0.24
		var ray_count: int = 12
		var ray_len: float = maxf(sz.x, sz.y) * 0.78
		for i: int in range(ray_count):
			var a0: float = _ray_angle + (TAU * float(i) / float(ray_count))
			var a1: float = a0 + (TAU / float(ray_count * 2))
			var col := Color(1.0, 0.82, 0.22, ray_alpha) if (i % 3 == 0) else (
				Color(0.0, 0.92, 1.0, ray_alpha * 0.9) if (i % 3 == 1) else Color(0.84, 0.24, 1.0, ray_alpha * 0.85)
			)
			_fx_layer.draw_colored_polygon(PackedVector2Array([
				center,
				center + Vector2(cos(a0), sin(a0)) * ray_len,
				center + Vector2(cos(a1), sin(a1)) * ray_len
			]), col)

	# Pixel-arcade firework bursts
	for fw: Dictionary in _fireworks:
		var age: float = float(fw["age"])
		var max_age: float = float(fw["max_age"])
		if age <= 0.0 or age >= max_age:
			continue
		var t: float = age / max_age
		var pos: Vector2 = fw["pos"] as Vector2
		var col: Color = fw["col"] as Color
		col.a = (1.0 - t) * 0.92
		var r: float = lerpf(8.0, 72.0, t)
		var sz_px: float = maxf(3.0, 7.0 * (1.0 - t) + 2.0)
		for k: int in range(8):
			var ka: float = TAU * float(k) / 8.0
			var sp: Vector2 = pos + Vector2(cos(ka), sin(ka)) * r
			_fx_layer.draw_rect(Rect2(sp - Vector2(sz_px * 0.5, sz_px * 0.5), Vector2(sz_px, sz_px)), col, true)

	# Cascading golden-cyan coin fountain
	for c: Dictionary in _coins:
		var pos: Vector2 = c["pos"] as Vector2
		if pos.y > sz.y + 30.0:
			continue
		var s: float = float(c["size"])
		var col: Color = c["col"] as Color
		var w_scale: float = absf(cos(float(c["rot"])))
		_fx_layer.draw_rect(Rect2(pos - Vector2(s * w_scale, s), Vector2(maxf(2.0, s * 2.0 * w_scale), s * 2.0)), col, true)

	# Grand reveal screen flash
	if _flash_alpha > 0.01:
		_fx_layer.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.96, 0.82, _flash_alpha * 0.72), true)


func _unhandled_input(event: InputEvent) -> void:
	if not _active or not visible:
		return
	var pressed_confirm: bool = event.is_action_pressed("confirm") or event.is_action_pressed("ui_accept")
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pressed_confirm = true
	if pressed_confirm:
		if not _revealed and _elapsed >= 0.75:
			get_viewport().set_input_as_handled()
			_trigger_reveal()
		elif _revealed and _elapsed >= 0.3:
			get_viewport().set_input_as_handled()
			_on_claim_pressed()


func _on_claim_pressed() -> void:
	if not _active:
		return
	_active = false
	visible = false
	set_process(false)
	_stop_sfx("chest_buildup")
	_play_sfx("chest_claim")
	_play_ui("ui_click")
	closed.emit()


func _play_sfx(id: String) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", id, 0.0)


func _play_sfx_pitched(id: String, pitch: float) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx_pitched"):
		audio.call("play_sfx_pitched", id, pitch)


func _stop_sfx(id: String) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("stop_sfx"):
		audio.call("stop_sfx", id)


func _play_ui(id: String) -> void:
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_ui"):
		audio.call("play_ui", id)
