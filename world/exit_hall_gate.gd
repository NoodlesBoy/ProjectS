class_name ExitHallGate
extends Node2D

## Exit Hall (Sảnh Thoát) security gate at the north end of S2 R&D Center.
## Frame 0 = locked/closed (StaticBody2D blocker active, trigger disabled).
## Frame 1 = unlocked/open (blocker disabled, EnterTrigger active -> emits entered_exit_hall).

signal entered_exit_hall()

const SPRITE_PATH: String = "res://assets/sprites/exit_gate.png"

@onready var sprite: Sprite2D = $Sprite2D
@onready var blocker_body: StaticBody2D = $BlockerBody
@onready var blocker_shape: CollisionShape2D = $BlockerBody/CollisionShape2D
@onready var enter_trigger: Area2D = $EnterTrigger
@onready var fallback_visual: Node2D = $FallbackVisual
@onready var fallback_frame: Polygon2D = $FallbackVisual/GatePanel

var is_open: bool = false
var _triggered: bool = false
var _pulse_time: float = 0.0
var _has_sprite: bool = false


func _ready() -> void:
	if ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if tex.get_height() >= 160 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.hframes = 2
			sprite.vframes = 1
			sprite.frame = 0
			var sf: float = 156.0 / maxf(16.0, float(tex.get_height()))
			sprite.scale = Vector2(sf, sf)
			sprite.visible = true
			fallback_visual.visible = false
			_has_sprite = true
	if not _has_sprite:
		sprite.visible = false
		fallback_visual.visible = true

	enter_trigger.body_entered.connect(_on_enter_trigger_body_entered)
	ContactShadow.attach(self, 68.0, 16.0, 66.0, 0.50)
	lock_gate()


func _process(delta: float) -> void:
	_pulse_time += delta
	queue_redraw()


func _physics_process(_delta: float) -> void:
	if not is_open or _triggered or enter_trigger == null or not enter_trigger.monitoring:
		return
	for body: Node2D in enter_trigger.get_overlapping_bodies():
		if body != null and body.is_in_group("player"):
			_triggered = true
			entered_exit_hall.emit()
			return


func _draw() -> void:
	if is_open:
		var pulse: float = 0.55 + 0.35 * sin(_pulse_time * 4.5)
		var outer_col := Color(0.18, 0.94, 0.86, 0.20 * pulse)
		var inner_col := Color(0.55, 1.0, 0.96, 0.42 * pulse)
		# Smooth grounded emerald-cyan portal threshold glow pad
		var pts_o := PackedVector2Array()
		var pts_i := PackedVector2Array()
		for i: int in range(24):
			var a: float = (TAU * float(i)) / 24.0
			pts_o.append(Vector2(cos(a) * 62.0, 52.0 + sin(a) * 18.0))
			pts_i.append(Vector2(cos(a) * 40.0, 52.0 + sin(a) * 11.0))
		draw_colored_polygon(pts_o, outer_col)
		draw_colored_polygon(pts_i, inner_col)


func is_gate_open() -> bool:
	return is_open


func is_unlocked() -> bool:
	return is_open


func lock_gate() -> void:
	is_open = false
	_triggered = false
	if _has_sprite:
		sprite.frame = 0
	if fallback_frame != null:
		fallback_frame.color = Color(0.75, 0.22, 0.22, 1.0)

	if blocker_body != null:
		blocker_body.collision_layer = 1
	if blocker_shape != null:
		if Engine.is_in_physics_frame():
			blocker_shape.set_deferred("disabled", false)
		else:
			blocker_shape.disabled = false

	if enter_trigger != null:
		if Engine.is_in_physics_frame():
			enter_trigger.set_deferred("monitoring", false)
			enter_trigger.set_deferred("monitorable", false)
		else:
			enter_trigger.monitoring = false
			enter_trigger.monitorable = false
	queue_redraw()


func unlock_gate() -> void:
	is_open = true
	if _has_sprite:
		sprite.frame = 1
	if fallback_frame != null:
		fallback_frame.color = Color(0.24, 0.92, 0.74, 1.0)

	if blocker_body != null:
		blocker_body.collision_layer = 0
	if blocker_shape != null:
		if Engine.is_in_physics_frame():
			blocker_shape.set_deferred("disabled", true)
		else:
			blocker_shape.disabled = true

	if enter_trigger != null:
		if Engine.is_in_physics_frame():
			enter_trigger.set_deferred("monitoring", true)
			enter_trigger.set_deferred("monitorable", true)
		else:
			enter_trigger.monitoring = true
			enter_trigger.monitorable = true
	queue_redraw()


func _on_enter_trigger_body_entered(body: Node2D) -> void:
	if not is_open or _triggered:
		return
	if body.is_in_group("player"):
		_triggered = true
		entered_exit_hall.emit()
