class_name S20LockedChest
extends Area2D

## S20 Hidden Security Chest — Locked until perm_s22_armor_combo (S22 Giáp 3) is unlocked.
## Pre-S22 emits locked_interacted(); once unlocked, entering emits opened() and clears.

signal locked_interacted()
signal opened()

const SPRITE_PATH: String = "res://assets/sprites/prop_locked_vault_chest.png"
const FALLBACK_CHEST_PATH: String = "res://assets/sprites/elite_chest.png"
const REQUIRED_PERM_ID: String = "perm_s22_armor_combo"

var _opened: bool = false
var _locked_prompt_cd: float = 0.0
var _pulse_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_apply_visual()


func is_unlocked() -> bool:
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		if cp.has_method("has_permanent_upgrade") and bool(cp.call("has_permanent_upgrade", REQUIRED_PERM_ID)):
			return true
		var raw: Variant = cp.get("unlocked_permanent_upgrades")
		if raw is Array and (raw as Array).has(REQUIRED_PERM_ID):
			return true
	return false


func mark_already_opened() -> void:
	_opened = true
	visible = false
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)


func refresh_lock_state() -> void:
	queue_redraw()


func _apply_visual() -> void:
	if sprite == null:
		return
	var path: String = SPRITE_PATH if ResourceLoader.exists(SPRITE_PATH) else (FALLBACK_CHEST_PATH if ResourceLoader.exists(FALLBACK_CHEST_PATH) else "")
	if not path.is_empty():
		var tex := load(path) as Texture2D
		if tex != null:
			sprite.texture = tex
			var sf: float = 62.0 / maxf(16.0, float(tex.get_width()))
			sprite.scale = Vector2(sf, sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tex.get_width() >= 64 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			return
	sprite.visible = false
	if fallback_visual != null:
		fallback_visual.visible = true


func _process(delta: float) -> void:
	if _opened:
		return
	if _locked_prompt_cd > 0.0:
		_locked_prompt_cd = maxf(0.0, _locked_prompt_cd - delta)
	_pulse_time += delta * 3.0
	queue_redraw()


func _draw() -> void:
	if _opened:
		return
	var unlocked: bool = is_unlocked()
	var col: Color = Color(0.28, 0.96, 0.78, 0.78) if unlocked else Color(1.0, 0.36, 0.32, 0.78)
	var r: float = 34.0 + sin(_pulse_time) * 3.0
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, col, 2.4)


func _on_body_entered(body: Node2D) -> void:
	if _opened or body == null or not body.is_in_group("player"):
		return
	if is_unlocked():
		_opened = true
		var audio_node: Node = get_node_or_null("/root/AudioManager")
		if audio_node != null and audio_node.has_method("play_sfx"):
			audio_node.call("play_sfx", "permanent_unlock")
		opened.emit()
		queue_free()
	elif _locked_prompt_cd <= 0.0:
		_locked_prompt_cd = 1.6
		var audio_node: Node = get_node_or_null("/root/AudioManager")
		if audio_node != null and audio_node.has_method("play_sfx"):
			audio_node.call("play_sfx", "beacon_alert")
		locked_interacted.emit()
