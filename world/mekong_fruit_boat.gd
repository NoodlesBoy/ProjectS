class_name MekongFruitBoat
extends Node2D

## S6 Walkable Wooden Fruit-Boat Deck & Hull Boundary.
## Keeps Sam & enemies cleanly inside the boat deck while Mekong river water scrolls around it.

const DECK_SPRITE_PATH: String = "res://assets/sprites/prop_mekong_wooden_hull.png"

@export var deck_half_size: Vector2 = Vector2(360.0, 210.0)

var _bob_phase: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var top_wall: CollisionShape2D = $HullWalls/TopWall
@onready var bottom_wall: CollisionShape2D = $HullWalls/BottomWall
@onready var left_wall: CollisionShape2D = $HullWalls/LeftWall
@onready var right_wall: CollisionShape2D = $HullWalls/RightWall


func _ready() -> void:
	z_index = -2
	_load_boat_sprite()
	_rebuild_hull_walls()
	queue_redraw()


func set_deck_size(half_size: Vector2) -> void:
	deck_half_size = Vector2(maxf(120.0, half_size.x), maxf(100.0, half_size.y))
	_rebuild_hull_walls()
	queue_redraw()


func get_deck_half_size() -> Vector2:
	return deck_half_size


func _load_boat_sprite() -> void:
	if sprite != null and ResourceLoader.exists(DECK_SPRITE_PATH):
		var tex := load(DECK_SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var sx: float = (deck_half_size.x * 2.15) / maxf(16.0, float(tex.get_width()))
			var sy: float = (deck_half_size.y * 2.15) / maxf(16.0, float(tex.get_height()))
			sprite.scale = Vector2(sx, sy)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tex.get_width() >= 128 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			return
	if sprite != null:
		sprite.visible = false


func _rebuild_hull_walls() -> void:
	var hx: float = deck_half_size.x
	var hy: float = deck_half_size.y
	var wall_t: float = 36.0
	if top_wall != null:
		var s := RectangleShape2D.new()
		s.size = Vector2(hx * 2.0 + wall_t * 2.0, wall_t)
		top_wall.shape = s
		top_wall.position = Vector2(0.0, -hy - wall_t * 0.5)
	if bottom_wall != null:
		var s := RectangleShape2D.new()
		s.size = Vector2(hx * 2.0 + wall_t * 2.0, wall_t)
		bottom_wall.shape = s
		bottom_wall.position = Vector2(0.0, hy + wall_t * 0.5)
	if left_wall != null:
		var s := RectangleShape2D.new()
		s.size = Vector2(wall_t, hy * 2.0)
		left_wall.shape = s
		left_wall.position = Vector2(-hx - wall_t * 0.5, 0.0)
	if right_wall != null:
		var s := RectangleShape2D.new()
		s.size = Vector2(wall_t, hy * 2.0)
		right_wall.shape = s
		right_wall.position = Vector2(hx + wall_t * 0.5, 0.0)


func _process(delta: float) -> void:
	_bob_phase += delta * 2.0
	if sprite == null or not sprite.visible:
		queue_redraw()


func _draw() -> void:
	if sprite != null and sprite.visible:
		return
	var hx: float = deck_half_size.x
	var hy: float = deck_half_size.y
	var bob: float = sin(_bob_phase) * 2.0
	# Outer dark hull rim
	var outer := PackedVector2Array([
		Vector2(-hx - 16.0, -hy - 12.0 + bob),
		Vector2(hx + 28.0, -hy * 0.72 + bob),
		Vector2(hx + 52.0, bob),
		Vector2(hx + 28.0, hy * 0.72 + bob),
		Vector2(-hx - 16.0, hy + 12.0 + bob)
	])
	draw_colored_polygon(outer, Color(0.24, 0.14, 0.08, 1.0))
	# Walkable plank deck
	var deck := Rect2(-hx, -hy + bob, hx * 2.0, hy * 2.0)
	draw_rect(deck, Color(0.56, 0.36, 0.20, 1.0))
	# Plank seams
	var y: float = -hy + 28.0
	while y < hy:
		draw_line(Vector2(-hx + 4.0, y + bob), Vector2(hx - 4.0, y + bob), Color(0.36, 0.22, 0.12, 0.75), 2.0)
		y += 28.0
	# Gunwale outline
	draw_rect(deck, Color(0.18, 0.10, 0.06, 1.0), false, 5.0)
