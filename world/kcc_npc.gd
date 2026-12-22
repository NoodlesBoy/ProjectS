class_name KccNpc
extends Node2D

## NPC Kiên Cún Con in Map 1 (R&D Center).
## Emits sam_approached() once when Sam enters proximity Area2D.

signal sam_approached()

const SPRITE_PATH: String = "res://assets/sprites/kcc_npc.png"

var _approached: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual
@onready var proximity_area: Area2D = $ProximityArea


func _ready() -> void:
	proximity_area.body_entered.connect(_on_proximity_body_entered)
	ContactShadow.attach(self, 26.0, 9.0, 20.0, 0.48)
	if ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			var h: float = float(tex.get_height())
			if h > 128.0:
				var s: float = 98.0 / h
				sprite.scale = Vector2(s, s)
				sprite.offset = Vector2(0.0, -22.0 / s)
				sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			elif h > 0.0 and (h < 48.0 or h > 96.0):
				var s: float = 84.0 / h
				sprite.scale = Vector2(s, s)
			else:
				sprite.scale = Vector2(1.0, 1.0)
			sprite.visible = true
			fallback_visual.visible = false
			return
	sprite.visible = false
	fallback_visual.visible = true


func _physics_process(_delta: float) -> void:
	if _approached or proximity_area == null:
		return
	for body: Node2D in proximity_area.get_overlapping_bodies():
		if body != null and body.is_in_group("player"):
			trigger_approach()
			return


func _on_proximity_body_entered(body: Node2D) -> void:
	if _approached or body == null:
		return
	if body.is_in_group("player"):
		trigger_approach()


func trigger_approach() -> void:
	if _approached:
		return
	_approached = true
	sam_approached.emit()


func has_approached() -> bool:
	return _approached
