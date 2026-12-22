class_name DragonFireWave
extends Area2D

## Boss Thủ Lĩnh Cầu Rồng fire-breath wave projectile.
## Collision layer 5 (16: EnemyAttack), mask 1|2 (3: World + Player).
## Joins both "enemy_projectiles" and "combat_hazards" so MissionControllerBase.clear_all_combat_hazards() removes it cleanly.

const SPRITE_PATH: String = "res://assets/sprites/dragon_fire_wave.png"

var direction: Vector2 = Vector2.RIGHT
var speed: float = 310.0
var damage: float = 16.0
var lifetime: float = 3.2

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Polygon2D = $FallbackVisual


func _ready() -> void:
	add_to_group("enemy_projectiles")
	add_to_group("combat_hazards")
	body_entered.connect(_on_body_entered)
	if ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			sprite.visible = true
			fallback_visual.visible = false
			return
	sprite.visible = false
	fallback_visual.visible = true


func setup(p_pos: Vector2, p_dir: Vector2, p_damage: float = 16.0, p_speed: float = 310.0) -> void:
	global_position = p_pos
	direction = p_dir.normalized() if p_dir.length_squared() > 0.001 else Vector2.RIGHT
	damage = p_damage
	speed = p_speed
	lifetime = 3.2
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.call("take_damage", damage, global_position, true)
		queue_free()
	elif body is StaticBody2D or body is TileMapLayer:
		queue_free()
