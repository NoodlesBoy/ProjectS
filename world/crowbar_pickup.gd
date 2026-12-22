class_name CrowbarPickup
extends Area2D

## S1 Weapon Pickup Interactable: Xà Beng bảo trì (Maintenance Crowbar).
## Collision layer 7 (64), mask 2 (2: Player).

signal collected()

const SPRITE_PATH: String = "res://assets/sprites/item_crowbar_pickup.png"
const STANDARD_PICKUP_SIZE_PX: float = 67.2 # Match Galaxy S1 world size standard

var _collected: bool = false
var _collection_enabled: bool = true
var _pulse_time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var max_dim: float = maxf(float(tex.get_width()), float(tex.get_height()))
			var s: float = STANDARD_PICKUP_SIZE_PX / maxf(1.0, max_dim)
			sprite.scale = Vector2(s, s)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if max_dim >= 64.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			fallback_visual.visible = false
			return
	sprite.visible = false
	fallback_visual.visible = true


func _process(delta: float) -> void:
	if _collected:
		return
	_pulse_time += delta
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if _collected or not _collection_enabled:
		return
	_check_overlapping_player()


func set_collection_enabled(enabled: bool) -> void:
	_collection_enabled = enabled
	if _collection_enabled and not _collected:
		_check_overlapping_player()


func is_collection_enabled() -> bool:
	return _collection_enabled


func _draw() -> void:
	if _collected:
		return
	var phase1: float = fmod(_pulse_time * 0.9, 1.0)
	var phase2: float = fmod(_pulse_time * 0.9 + 0.5, 1.0)
	var r1: float = lerpf(16.0, 54.0, phase1)
	var r2: float = lerpf(16.0, 54.0, phase2)
	draw_arc(Vector2.ZERO, r1, 0.0, TAU, 32, Color(0.35, 0.92, 1.0, (1.0 - phase1) * 0.85), 2.5)
	draw_arc(Vector2.ZERO, r2, 0.0, TAU, 32, Color(0.75, 0.96, 1.0, (1.0 - phase2) * 0.65), 2.0)
	draw_circle(Vector2.ZERO, 20.0 + sin(_pulse_time * 4.0) * 2.5, Color(0.25, 0.85, 1.0, 0.16))


func _on_body_entered(body: Node2D) -> void:
	if not _collection_enabled or _collected or body == null:
		return
	if body.is_in_group("player"):
		_collect()


func _check_overlapping_player() -> void:
	if not _collection_enabled or _collected or not is_inside_tree():
		return
	for body: Node2D in get_overlapping_bodies():
		if body != null and body.is_in_group("player"):
			_collect()
			return


func _collect() -> void:
	if not _collection_enabled or _collected:
		return
	_collected = true
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", "level_up")
	collected.emit()
	queue_free()
