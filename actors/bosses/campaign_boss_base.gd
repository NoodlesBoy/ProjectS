class_name CampaignBossBase
extends CharacterBody2D

## Shared base class for S8-S27 campaign bosses.
## Provides campaign + difficulty scaling, vulnerability marks, hit flash,
## boss-tagged damage/projectiles, and safe sprite loading with fallbacks.

signal hp_changed(hp: float, max_hp: float)
signal defeated(world_pos: Vector2)
signal phase_changed(phase: int)

const HIT_FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const PROJECTILE_SCENE: PackedScene = preload("res://combat/projectiles/enemy_projectile.tscn")

@export var max_hp: float = 1200.0
@export var contact_damage: float = 16.0
@export var special_damage: float = 24.0
@export var projectile_damage: float = 18.0
@export var move_speed: float = 105.0
@export var collision_radius: float = 42.0

var hp: float = 1200.0
var target_sam: Node2D = null
var effects_parent: Node = null

var _alive: bool = true
var _pacified: bool = false
var _non_lethal: bool = false
var _arena_half: Vector2 = Vector2(960.0, 700.0)
var _contact_cd: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _has_sprite_sheet: bool = false
var _sheet_hframes: int = 4
var _sheet_vframes: int = 2
var _hit_flash_material: ShaderMaterial = null
var _hit_flash_tween: Tween = null

var _base_captured: bool = false
var _base_max_hp: float = 1200.0
var _base_contact_damage: float = 16.0
var _base_special_damage: float = 24.0
var _base_projectile_damage: float = 18.0
var _boss_hp_mult: float = 1.0
var _damage_mult: float = 1.0
var _campaign_boss_hp_mult: float = 1.0
var _campaign_dmg_mult: float = 1.0
var _vulnerability_mult: float = 1.0
var _vulnerability_timer: float = 0.0
var _current_phase: int = 1

@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
@onready var sprite: Sprite2D = get_node_or_null("Sprite2D") as Sprite2D
@onready var fallback_visual: Node2D = get_node_or_null("FallbackVisual") as Node2D
@onready var hitbox_area: Area2D = get_node_or_null("HitboxArea") as Area2D


func _ready() -> void:
	z_index = 2
	_capture_base_stats()
	hp = max_hp
	if not _pacified and not is_in_group("enemies"):
		add_to_group("enemies")
	if hitbox_area != null and not hitbox_area.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox_area.body_entered.connect(_on_hitbox_body_entered)
	_setup_visuals()
	ContactShadow.attach(self, collision_radius * 1.1, collision_radius * 0.36, collision_radius * 1.05, 0.54)


func _get_sprite_path() -> String:
	return ""


func _get_target_visual_px() -> float:
	return 148.0


func _capture_base_stats() -> void:
	if _base_captured:
		return
	_base_captured = true
	_base_max_hp = max_hp
	_base_contact_damage = contact_damage
	_base_special_damage = special_damage
	_base_projectile_damage = projectile_damage


func _apply_scaled_stats() -> void:
	max_hp = _base_max_hp * _boss_hp_mult * _campaign_boss_hp_mult
	hp = max_hp
	contact_damage = _base_contact_damage * _damage_mult * _campaign_dmg_mult
	special_damage = _base_special_damage * _damage_mult * _campaign_dmg_mult
	projectile_damage = _base_projectile_damage * _damage_mult * _campaign_dmg_mult


func apply_difficulty_multipliers(boss_hp_mult: float, damage_mult: float) -> void:
	_capture_base_stats()
	_boss_hp_mult = boss_hp_mult if (not is_nan(boss_hp_mult) and is_finite(boss_hp_mult) and boss_hp_mult > 0.0) else 1.0
	_damage_mult = damage_mult if (not is_nan(damage_mult) and is_finite(damage_mult) and damage_mult > 0.0) else 1.0
	_apply_scaled_stats()
	hp_changed.emit(hp, max_hp)


func apply_campaign_multipliers(boss_hp_mult: float, damage_mult: float = 1.0) -> void:
	_capture_base_stats()
	_campaign_boss_hp_mult = boss_hp_mult if (not is_nan(boss_hp_mult) and is_finite(boss_hp_mult) and boss_hp_mult > 0.0) else 1.0
	_campaign_dmg_mult = damage_mult if (not is_nan(damage_mult) and is_finite(damage_mult) and damage_mult > 0.0) else 1.0
	_apply_scaled_stats()
	hp_changed.emit(hp, max_hp)


func apply_vulnerability_mark(mult: float = 1.15, duration: float = 4.0) -> void:
	if not is_alive():
		return
	_vulnerability_mult = maxf(_vulnerability_mult, clampf(mult, 1.0, 2.5))
	_vulnerability_timer = maxf(_vulnerability_timer, duration)
	queue_redraw()


func setup(p_target: Node2D, p_effects_parent: Node = null, p_arena_half: Vector2 = Vector2(960.0, 700.0)) -> void:
	_capture_base_stats()
	_boss_hp_mult = 1.0
	_damage_mult = 1.0
	_campaign_boss_hp_mult = 1.0
	_campaign_dmg_mult = 1.0
	_vulnerability_mult = 1.0
	_vulnerability_timer = 0.0
	_apply_scaled_stats()
	target_sam = p_target
	effects_parent = p_effects_parent
	_arena_half = p_arena_half
	hp = max_hp
	_alive = true
	_pacified = false
	_current_phase = 1
	_knockback_vel = Vector2.ZERO
	_contact_cd = 0.0
	if not is_in_group("enemies"):
		add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	if collision_shape != null:
		collision_shape.disabled = false
	if hitbox_area != null:
		hitbox_area.collision_layer = 16
		hitbox_area.collision_mask = 2
		hitbox_area.monitoring = true
		hitbox_area.monitorable = true
	_on_boss_setup()
	hp_changed.emit(hp, max_hp)
	queue_redraw()


func _on_boss_setup() -> void:
	pass


func _setup_visuals() -> void:
	if ResourceLoader.exists(HIT_FLASH_SHADER_PATH):
		var sh := load(HIT_FLASH_SHADER_PATH) as Shader
		if sh != null:
			_hit_flash_material = ShaderMaterial.new()
			_hit_flash_material.shader = sh
			_hit_flash_material.set_shader_parameter("flash_amount", 0.0)
	_load_sheet_texture(_get_sprite_path())


func _load_sheet_texture(path: String) -> void:
	if sprite == null:
		return
	if not path.is_empty() and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			sprite.texture = tex
			var tw: int = tex.get_width()
			var th: int = maxi(1, tex.get_height())
			var hf: int = clampi(roundi(float(tw) / 192.0), 1, 8) if tw >= 384 else 1
			var vf: int = clampi(roundi(float(th) / 192.0), 1, 4) if th >= 384 else 1
			if tw == 768 and th == 576:
				hf = 4
				vf = 3
			elif tw == 768 and th == 384:
				hf = 4
				vf = 2
			_sheet_hframes = hf
			_sheet_vframes = vf
			sprite.hframes = hf
			sprite.vframes = vf
			sprite.frame = 0
			var fh: float = float(th) / float(maxi(1, vf))
			var sf: float = _get_target_visual_px() / maxf(16.0, fh)
			sprite.scale = Vector2(sf, sf)
			sprite.offset = Vector2(0.0, -24.0 / sf)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if fh >= 64.0 else CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.visible = true
			if fallback_visual != null:
				fallback_visual.visible = false
			_has_sprite_sheet = true
			if _hit_flash_material != null:
				sprite.material = _hit_flash_material
			return
	_has_sprite_sheet = false
	sprite.visible = false
	if fallback_visual != null:
		fallback_visual.visible = true


func is_alive() -> bool:
	return _alive and not _pacified


func _physics_process(delta: float) -> void:
	if _vulnerability_timer > 0.0:
		_vulnerability_timer -= delta
		if _vulnerability_timer <= 0.0:
			_vulnerability_mult = 1.0
	if _contact_cd > 0.0:
		_contact_cd -= delta
	if not _alive or _pacified:
		velocity = Vector2.ZERO
		_process_pacified(delta)
		return
	if target_sam == null or not is_instance_valid(target_sam):
		velocity = Vector2.ZERO
		return
	_process_boss_ai(delta)


func _process_pacified(_delta: float) -> void:
	pass


func _process_boss_ai(_delta: float) -> void:
	pass


func _deal_boss_damage_to_sam(amount: float) -> void:
	if target_sam != null and is_instance_valid(target_sam) and target_sam.has_method("take_damage"):
		target_sam.call("take_damage", amount, global_position, true)


func _spawn_boss_projectile(origin: Vector2, dir: Vector2, dmg: float, spd: float = 280.0) -> void:
	var spawn_parent: Node = effects_parent if (effects_parent != null and is_instance_valid(effects_parent)) else get_parent()
	if spawn_parent == null:
		return
	var proj := PROJECTILE_SCENE.instantiate() as EnemyProjectile
	if proj == null:
		return
	spawn_parent.add_child(proj)
	proj.setup(origin, dir, dmg, spd, true)


func _on_hitbox_body_entered(body: Node) -> void:
	if not is_alive() or _contact_cd > 0.0:
		return
	if body == target_sam and body.has_method("take_damage"):
		_contact_cd = 0.65
		body.call("take_damage", contact_damage, global_position, true)


func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO) -> bool:
	if not is_alive() or is_nan(amount) or not is_finite(amount) or amount <= 0.0:
		return false
	var safe_kb: Vector2 = knockback if (is_finite(knockback.x) and is_finite(knockback.y)) else Vector2.ZERO
	var dmg_taken: float = amount * (_vulnerability_mult if _vulnerability_timer > 0.0 else 1.0)
	if _non_lethal:
		hp = maxf(max_hp * 0.05, hp - dmg_taken)
	else:
		hp = maxf(0.0, hp - dmg_taken)
	if safe_kb.length_squared() > 0.01:
		_knockback_vel = safe_kb * 0.12
	_trigger_hit_flash()
	_on_damage_taken()
	hp_changed.emit(hp, max_hp)

	if not _non_lethal and hp <= 0.0:
		_die()
		return true
	return false


func _on_damage_taken() -> void:
	pass


func _die() -> void:
	if not _alive:
		return
	_alive = false
	velocity = Vector2.ZERO
	remove_from_group("enemies")
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if hitbox_area != null:
		hitbox_area.set_deferred("monitoring", false)
		hitbox_area.set_deferred("monitorable", false)
	_play_sfx_safe("victory", 0.0)
	defeated.emit(global_position)
	queue_free()


func _clamp_inside_arena() -> void:
	var pad: float = collision_radius + 10.0
	var max_x: float = maxf(64.0, _arena_half.x - pad)
	var max_y: float = maxf(64.0, _arena_half.y - pad)
	global_position = Vector2(
		clampf(global_position.x, -max_x, max_x),
		clampf(global_position.y, -max_y, max_y)
	)


func _update_facing(dir: Vector2) -> void:
	if absf(dir.x) > 0.05:
		var flip_left: bool = dir.x < -0.05
		if _has_sprite_sheet and sprite != null:
			sprite.flip_h = flip_left
		elif fallback_visual != null:
			fallback_visual.scale.x = -1.0 if flip_left else 1.0


func _update_walk_anim(delta: float, fps: float = 6.5) -> void:
	if not _has_sprite_sheet or sprite == null:
		return
	_anim_timer += delta * fps
	var row_frames: int = maxi(1, _sheet_hframes)
	_anim_frame = int(_anim_timer) % row_frames
	sprite.frame = _anim_frame


func _set_frame(idx: int) -> void:
	if _has_sprite_sheet and sprite != null:
		var max_idx: int = maxi(0, _sheet_hframes * _sheet_vframes - 1)
		sprite.frame = clampi(idx, 0, max_idx)


func _trigger_hit_flash() -> void:
	if _hit_flash_material != null and _has_sprite_sheet:
		if _hit_flash_tween != null and _hit_flash_tween.is_valid():
			_hit_flash_tween.kill()
		_hit_flash_material.set_shader_parameter("flash_amount", 1.0)
		_hit_flash_tween = create_tween()
		_hit_flash_tween.tween_method(
			func(v: float) -> void:
				if is_instance_valid(self) and _hit_flash_material != null:
					_hit_flash_material.set_shader_parameter("flash_amount", v),
			1.0, 0.0, 0.12
		)
	elif fallback_visual != null:
		fallback_visual.modulate = Color(2.2, 2.2, 2.2, 1.0)
		var tw := create_tween()
		tw.tween_property(fallback_visual, "modulate", Color.WHITE, 0.12)


func _play_sfx_safe(sfx_name: String, pitch_var: float = 0.05) -> void:
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", sfx_name, pitch_var)
