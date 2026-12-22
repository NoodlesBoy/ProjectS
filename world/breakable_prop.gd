class_name BreakableProp
extends StaticBody2D

## Destructible sci-fi energy supply crate with a subtle glowing aura ring.
## Can be smashed by Sam's Crowbar to drop 3-4 XP gems or translucent green Health Pickups (8% Max HP each).

signal broken(world_pos: Vector2)

const SPRITE_PATH: String = "res://assets/sprites/rd_breakable_prop.png"

@export var max_hp: float = 32.0

var hp: float = 32.0
var collision_radius: float = 26.0

var _alive: bool = true
var _aura_phase: float = 0.0
var _flash_timer: float = 0.0
var _base_sprite_pos: Vector2 = Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	hp = max_hp
	_alive = true
	_aura_phase = randf_range(0.0, TAU)
	add_to_group("breakables")
	if sprite != null:
		if ResourceLoader.exists(SPRITE_PATH):
			var tex := load(SPRITE_PATH) as Texture2D
			if tex != null:
				sprite.texture = tex
				sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tex.get_width() >= 96 else CanvasItem.TEXTURE_FILTER_NEAREST
				var target_s: float = 68.0 / maxf(16.0, float(tex.get_width()))
				sprite.scale = Vector2(target_s, target_s)
		_base_sprite_pos = sprite.position
	queue_redraw()


func is_alive() -> bool:
	return _alive


func _process(delta: float) -> void:
	if not _alive:
		return
	_aura_phase += delta * 3.2
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if sprite != null:
			var ft: float = clampf(_flash_timer / 0.12, 0.0, 1.0)
			var boost: float = 1.0 + 1.5 * ft
			sprite.modulate = Color(boost, boost, boost, 1.0)
			sprite.position = _base_sprite_pos + Vector2(randf_range(-2.5, 2.5) * ft, randf_range(-2.0, 2.0) * ft)
		if _flash_timer <= 0.0 and sprite != null:
			sprite.modulate = Color.WHITE
			sprite.position = _base_sprite_pos
	queue_redraw()


func take_damage(amount: float, _knockback_vec: Vector2 = Vector2.ZERO) -> bool:
	if not _alive or is_nan(amount) or not is_finite(amount) or amount <= 0.0:
		return false
	hp -= amount
	_flash_timer = 0.12
	if hp <= 0.0:
		_shatter()
		return true
	return false


func _shatter() -> void:
	if not _alive:
		return
	_alive = false
	if is_in_group("breakables"):
		remove_from_group("breakables")
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	collision_layer = 0

	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "enemy_die", 0.0)

	broken.emit(global_position)
	queue_free()


func _draw() -> void:
	if not _alive:
		return
	var pulse: float = 0.5 + 0.5 * sin(_aura_phase)
	var outer_r: float = lerpf(34.0, 41.0, pulse)
	var inner_r: float = lerpf(26.0, 31.0, pulse)
	# Soft glowing cyan-amber aura around breakable prop for instant visual recognition
	draw_circle(Vector2.ZERO, outer_r, Color(0.18, 0.94, 0.88, 0.11 + 0.07 * pulse))
	draw_arc(Vector2.ZERO, outer_r, 0.0, TAU, 32, Color(0.32, 0.96, 1.0, 0.34 + 0.22 * pulse), 1.8)
	draw_arc(Vector2.ZERO, inner_r, 0.0, TAU, 24, Color(1.0, 0.78, 0.28, 0.25 + 0.18 * pulse), 1.4)
