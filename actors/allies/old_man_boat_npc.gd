class_name OldManBoatNpc
extends Node2D

## Story NPC (Lão Nông Chợ Nổi) piloting the S6 Mekong fruit boat.
## Tracks boat HP across the Mekong crossing; emits boat_hp_changed and boat_destroyed.

signal boat_hp_changed(hp: float, max_hp: float)
signal boat_destroyed()

const SHEET_PATH: String = "res://assets/sprites/old_man_boat_sheet.png"
const PORTRAIT_FALLBACK_PATH: String = "res://assets/sprites/old_man_portrait.png"

@export var boat_max_hp: float = 250.0
var boat_hp: float = 250.0

var _has_sprite: bool = false
var _anim_timer: float = 0.0
var _anim_hframes: int = 1
var _destroyed: bool = false
var _is_rowing: bool = false
var _row_phase: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual


func _ready() -> void:
	z_index = 2
	ContactShadow.attach(self, 24.0, 8.0, 20.0, 0.48)
	_setup_visuals()
	boat_hp = boat_max_hp
	boat_hp_changed.emit(boat_hp, boat_max_hp)


func setup_boat(p_max_hp: float = 250.0) -> void:
	boat_max_hp = maxf(20.0, p_max_hp)
	boat_hp = boat_max_hp
	_destroyed = false
	_is_rowing = false
	queue_redraw()
	boat_hp_changed.emit(boat_hp, boat_max_hp)


func set_rowing(active: bool) -> void:
	_is_rowing = active
	if not _is_rowing and sprite != null:
		sprite.frame = 0
		sprite.position = Vector2.ZERO
		sprite.rotation = 0.0


func take_boat_damage(amount: float) -> void:
	if _destroyed or is_nan(amount) or not is_finite(amount) or amount <= 0.0:
		return
	boat_hp = maxf(0.0, boat_hp - amount)
	boat_hp_changed.emit(boat_hp, boat_max_hp)
	if sprite != null:
		sprite.modulate = Color(1.8, 0.55, 0.55, 1.0)
		var tw := create_tween()
		tw.tween_property(sprite, "modulate", Color.WHITE, 0.16)
	if boat_hp <= 0.0:
		_destroyed = true
		boat_destroyed.emit()


func heal_boat(amount: float) -> void:
	if _destroyed or amount <= 0.0:
		return
	boat_hp = minf(boat_max_hp, boat_hp + amount)
	boat_hp_changed.emit(boat_hp, boat_max_hp)


func _setup_visuals() -> void:
	if sprite == null:
		return
	var path: String = SHEET_PATH if ResourceLoader.exists(SHEET_PATH) else (PORTRAIT_FALLBACK_PATH if ResourceLoader.exists(PORTRAIT_FALLBACK_PATH) else "")
	if not path.is_empty():
		var tex := load(path) as Texture2D
		if tex != null:
			sprite.texture = tex
			var tw: int = tex.get_width()
			var th: int = maxi(1, tex.get_height())
			if tw >= th * 2:
				_anim_hframes = clampi(roundi(float(tw) / float(th)), 2, 8)
				sprite.hframes = _anim_hframes
				sprite.vframes = 1
			else:
				_anim_hframes = 1
				sprite.hframes = 1
				sprite.vframes = 1
			var fh: float = float(th)
			var sf: float = 124.0 / maxf(16.0, fh)
			sprite.scale = Vector2(sf, sf)
			sprite.offset = Vector2(0.0, -28.0 / sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if fh >= 64.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			_has_sprite = true
			return
	_has_sprite = false
	sprite.visible = false
	if fallback_visual != null:
		fallback_visual.visible = true


func _process(delta: float) -> void:
	if _is_rowing:
		_row_phase += delta * 3.6
		if _has_sprite and _anim_hframes > 1 and sprite != null:
			_anim_timer += delta * 4.2
			var row_seq: Array[int] = [1, 2, 3, 2]
			var seq_idx: int = int(_anim_timer) % row_seq.size()
			sprite.frame = mini(row_seq[seq_idx], _anim_hframes - 1)
			var dip: float = clampf(-cos(_row_phase) * 0.5 + 0.5, 0.0, 1.0)
			sprite.position = Vector2(dip * 3.0, dip * 6.0)
			sprite.rotation = dip * 0.06
	else:
		if _has_sprite and sprite != null:
			sprite.frame = 0
			sprite.position = Vector2.ZERO
			sprite.rotation = 0.0
