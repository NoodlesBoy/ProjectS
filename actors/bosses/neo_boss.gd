class_name NeoBoss
extends CharacterBody2D

## Boss Neo — Guardian of the Ha Noi R&D Center Exit Hall (Sảnh Thoát).
## State machine: COMBAT -> PACIFIED_DIALOGUE -> FRIENDLY_IDLE.
## CRITICAL (R2): At HP <= 0, Neo NEVER dies or calls queue_free(); he stops attacking,
## becomes invulnerable/non-hostile, plays "neo_pacify", triggers dlg_neo_post_battle,
## and transitions to FRIENDLY_IDLE to unlock the Exit Hall.

signal battle_pacified()
signal dialogue_requested(dialogue_id: String)
signal exit_unlocked()
signal hp_changed(hp: float, max_hp: float)

enum State { COMBAT, PACIFIED_DIALOGUE, FRIENDLY_IDLE }
enum CombatPhase { CHASE, TELEGRAPH_DASH, DASHING, TELEGRAPH_WAVE, RECOVER }

const SPRITE_PATH: String = "res://assets/sprites/neo_sheet.png"
const HIT_FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const SLASH_WAVE_SCENE: PackedScene = preload("res://actors/bosses/neo_slash_wave.tscn")

const MOVE_SPEED: float = 115.0
const DASH_SPEED: float = 540.0
const DASH_TELEGRAPH_SEC: float = 0.55
const DASH_DURATION_SEC: float = 0.28
const WAVE_TELEGRAPH_SEC: float = 0.50
const RECOVER_DURATION_SEC: float = 0.55
const WAVE_FAN_ANGLES_DEG: Array[float] = [-20.0, 0.0, 20.0]

@export var max_hp: float = 2520.0
@export var contact_damage: float = 12.0
@export var dash_damage: float = 18.0
@export var wave_damage: float = 15.0

var hp: float = 2520.0
var collision_radius: float = 22.0
var target_sam: Node2D = null
var projectiles_parent: Node = null

var _state: State = State.COMBAT
var _combat_phase: CombatPhase = CombatPhase.CHASE
var _phase_timer: float = 1.15
var _next_pattern_is_dash: bool = true
var _aim_dir: Vector2 = Vector2.DOWN
var _knockback_vel: Vector2 = Vector2.ZERO
var _hitbox_cd: float = 0.0
var _dash_hit_dealt: bool = false
var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _has_sprite_sheet: bool = false
var _hit_flash_material: ShaderMaterial = null
var _hit_flash_tween: Tween = null
var _base_captured: bool = false
var _base_max_hp: float = 2520.0
var _base_contact_damage: float = 12.0
var _base_dash_damage: float = 18.0
var _base_wave_damage: float = 15.0
var _boss_hp_mult: float = 1.0
var _damage_mult: float = 1.0
var _campaign_boss_hp_mult: float = 1.0
var _campaign_dmg_mult: float = 1.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual
@onready var hitbox_area: Area2D = $HitboxArea
@onready var hitbox_shape: CollisionShape2D = $HitboxArea/CollisionShape2D


func _ready() -> void:
	z_index = 1
	_capture_base_stats()
	hp = max_hp
	if _state == State.COMBAT:
		add_to_group("enemies")
	if hitbox_area != null:
		hitbox_area.body_entered.connect(_on_hitbox_body_entered)
	_setup_visuals()
	ContactShadow.attach(self, 22.0, 8.0, 22.0, 0.56)


func _capture_base_stats() -> void:
	if _base_captured:
		return
	_base_captured = true
	_base_max_hp = max_hp
	_base_contact_damage = contact_damage
	_base_dash_damage = dash_damage
	_base_wave_damage = wave_damage


func _apply_scaled_stats() -> void:
	max_hp = _base_max_hp * _boss_hp_mult * _campaign_boss_hp_mult
	hp = max_hp
	contact_damage = _base_contact_damage * _damage_mult * _campaign_dmg_mult
	dash_damage = _base_dash_damage * _damage_mult * _campaign_dmg_mult
	wave_damage = _base_wave_damage * _damage_mult * _campaign_dmg_mult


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


func setup(p_target: Node2D, p_projectiles_parent: Node = null) -> void:
	_capture_base_stats()
	_boss_hp_mult = 1.0
	_damage_mult = 1.0
	_campaign_boss_hp_mult = 1.0
	_campaign_dmg_mult = 1.0
	_apply_scaled_stats()
	target_sam = p_target
	projectiles_parent = p_projectiles_parent
	hp = max_hp
	_state = State.COMBAT
	_combat_phase = CombatPhase.CHASE
	_phase_timer = 1.1
	_knockback_vel = Vector2.ZERO
	_hitbox_cd = 0.0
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
	hp_changed.emit(hp, max_hp)
	queue_redraw()


func _setup_visuals() -> void:
	if ResourceLoader.exists(HIT_FLASH_SHADER_PATH):
		var sh := load(HIT_FLASH_SHADER_PATH) as Shader
		if sh != null:
			_hit_flash_material = ShaderMaterial.new()
			_hit_flash_material.shader = sh
			_hit_flash_material.set_shader_parameter("flash_amount", 0.0)

	if ResourceLoader.exists(SPRITE_PATH):
		var tex := load(SPRITE_PATH) as Texture2D
		if tex != null:
			sprite.texture = tex
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			sprite.hframes = 4
			sprite.vframes = 3
			sprite.frame = 0
			var fw: float = maxf(16.0, float(tex.get_width()) / 4.0)
			var target_s: float = 112.0 / fw
			sprite.scale = Vector2(target_s, target_s)
			sprite.offset = Vector2(0.0, -24.0 / target_s)
			sprite.visible = true
			fallback_visual.visible = false
			_has_sprite_sheet = true
			if _hit_flash_material != null:
				sprite.material = _hit_flash_material
			return

	sprite.visible = false
	fallback_visual.visible = true
	_has_sprite_sheet = false


func is_alive() -> bool:
	return _state == State.COMBAT


func is_hostile() -> bool:
	return _state == State.COMBAT


func get_state() -> int:
	return _state


func _physics_process(delta: float) -> void:
	if _state == State.FRIENDLY_IDLE:
		velocity = Vector2.ZERO
		_update_friendly_animation(delta)
		return

	if _state != State.COMBAT:
		velocity = Vector2.ZERO
		return

	if _hitbox_cd > 0.0:
		_hitbox_cd -= delta

	if target_sam == null or not is_instance_valid(target_sam):
		velocity = Vector2.ZERO
		return

	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	var dir_to_sam: Vector2 = to_sam.normalized() if dist > 0.5 else Vector2.DOWN

	match _combat_phase:
		CombatPhase.CHASE:
			velocity = dir_to_sam * MOVE_SPEED + _knockback_vel
			_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 920.0 * delta)
			move_and_slide()
			_update_facing(dir_to_sam)
			_update_combat_walk_anim(delta)

			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_aim_dir = dir_to_sam
				if _next_pattern_is_dash and dist <= 460.0:
					_combat_phase = CombatPhase.TELEGRAPH_DASH
					_phase_timer = DASH_TELEGRAPH_SEC
					_play_sfx_safe("neo_telegraph", 0.02)
				else:
					_combat_phase = CombatPhase.TELEGRAPH_WAVE
					_phase_timer = WAVE_TELEGRAPH_SEC
					_play_sfx_safe("neo_telegraph", 0.02)
				_next_pattern_is_dash = not _next_pattern_is_dash
				queue_redraw()

		CombatPhase.TELEGRAPH_DASH:
			velocity = Vector2.ZERO
			_knockback_vel = Vector2.ZERO
			_update_facing(_aim_dir)
			_set_combat_row_frame(4, 5, delta)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_combat_phase = CombatPhase.DASHING
				_phase_timer = DASH_DURATION_SEC
				_dash_hit_dealt = false
				_play_sfx_safe("neo_dash", 0.04)
				queue_redraw()

		CombatPhase.DASHING:
			velocity = _aim_dir * DASH_SPEED
			move_and_slide()
			_update_facing(_aim_dir)
			_set_combat_row_frame(6, 7, delta)
			_check_hitbox_overlap(dash_damage, true)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_combat_phase = CombatPhase.RECOVER
				_phase_timer = RECOVER_DURATION_SEC
				velocity = Vector2.ZERO
				queue_redraw()

		CombatPhase.TELEGRAPH_WAVE:
			velocity = Vector2.ZERO
			_knockback_vel = Vector2.ZERO
			_update_facing(_aim_dir)
			_set_combat_row_frame(4, 5, delta)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_fire_slash_wave_fan(_aim_dir)
				_combat_phase = CombatPhase.RECOVER
				_phase_timer = RECOVER_DURATION_SEC
				queue_redraw()

		CombatPhase.RECOVER:
			velocity = _knockback_vel
			_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 920.0 * delta)
			move_and_slide()
			_update_combat_walk_anim(delta)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_combat_phase = CombatPhase.CHASE
				_phase_timer = 1.25

	if _combat_phase != CombatPhase.DASHING and _hitbox_cd <= 0.0:
		_check_hitbox_overlap(contact_damage, false)


func _draw() -> void:
	if _state != State.COMBAT:
		return
	if _combat_phase == CombatPhase.TELEGRAPH_DASH:
		var t: float = clampf(1.0 - (_phase_timer / DASH_TELEGRAPH_SEC), 0.0, 1.0)
		var dash_reach: float = DASH_SPEED * DASH_DURATION_SEC
		var end_pt: Vector2 = _aim_dir * dash_reach
		var line_col := Color(1.0, 0.32, 0.24, 0.45 + 0.45 * t)
		draw_line(Vector2.ZERO, end_pt, line_col, 14.0)
		draw_line(Vector2.ZERO, end_pt, Color(1.0, 0.85, 0.45, 0.85), 2.5)
		draw_arc(end_pt, 18.0, 0.0, TAU, 20, Color(1.0, 0.45, 0.28, 0.75), 2.5)
	elif _combat_phase == CombatPhase.TELEGRAPH_WAVE:
		var t: float = clampf(1.0 - (_phase_timer / WAVE_TELEGRAPH_SEC), 0.0, 1.0)
		var ring_r: float = lerpf(48.0, 26.0, t)
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 24, Color(1.0, 0.52, 0.24, 0.55 + 0.4 * t), 2.5)
		for deg: float in WAVE_FAN_ANGLES_DEG:
			var ray_dir: Vector2 = _aim_dir.rotated(deg_to_rad(deg))
			draw_line(Vector2.ZERO, ray_dir * 135.0, Color(1.0, 0.62, 0.32, 0.65), 2.5)


func _fire_slash_wave_fan(base_dir: Vector2) -> void:
	var spawn_parent: Node = projectiles_parent if (projectiles_parent != null and is_instance_valid(projectiles_parent)) else get_parent()
	if spawn_parent == null:
		return
	_play_sfx_safe("neo_dash", 0.05)
	for deg: float in WAVE_FAN_ANGLES_DEG:
		var wave_dir: Vector2 = base_dir.rotated(deg_to_rad(deg))
		var wave := SLASH_WAVE_SCENE.instantiate() as NeoSlashWave
		spawn_parent.add_child(wave)
		wave.setup(global_position + wave_dir * (collision_radius + 8.0), wave_dir, wave_damage, 290.0)


func _check_hitbox_overlap(dmg: float, is_dash: bool) -> void:
	if hitbox_area == null or not hitbox_area.monitoring:
		return
	if is_dash and _dash_hit_dealt:
		return
	for body: Node2D in hitbox_area.get_overlapping_bodies():
		if body != null and body.is_in_group("player") and body.has_method("take_damage"):
			body.call("take_damage", dmg, global_position, true)
			if is_dash:
				_dash_hit_dealt = true
			_hitbox_cd = 0.65
			return


func _on_hitbox_body_entered(body: Node2D) -> void:
	if _state != State.COMBAT:
		return
	if body != null and body.is_in_group("player") and body.has_method("take_damage"):
		var is_dash: bool = _combat_phase == CombatPhase.DASHING
		if is_dash and _dash_hit_dealt:
			return
		if not is_dash and _hitbox_cd > 0.0:
			return
		body.call("take_damage", dash_damage if is_dash else contact_damage, global_position, true)
		if is_dash:
			_dash_hit_dealt = true
		_hitbox_cd = 0.65


func take_damage(amount: float, knockback_vec: Vector2 = Vector2.ZERO) -> bool:
	if is_nan(amount) or not is_finite(amount) or amount <= 0.0 or _state != State.COMBAT:
		return false

	var safe_kb: Vector2 = knockback_vec if (is_finite(knockback_vec.x) and is_finite(knockback_vec.y)) else Vector2.ZERO
	hp = maxf(0.0, hp - amount)
	_knockback_vel += safe_kb * 0.15
	_trigger_hit_flash()
	hp_changed.emit(hp, max_hp)

	if hp <= 0.0:
		_begin_pacification()
	return false


func _begin_pacification() -> void:
	_state = State.PACIFIED_DIALOGUE
	hp = 0.0
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	_combat_phase = CombatPhase.CHASE
	_phase_timer = 0.0
	queue_redraw()

	if is_in_group("enemies"):
		remove_from_group("enemies")

	collision_layer = 0
	collision_mask = 0
	if collision_shape != null:
		if Engine.is_in_physics_frame():
			collision_shape.set_deferred("disabled", true)
		else:
			collision_shape.disabled = true

	if hitbox_area != null:
		hitbox_area.collision_layer = 0
		hitbox_area.collision_mask = 0
		if Engine.is_in_physics_frame():
			hitbox_area.set_deferred("monitoring", false)
			hitbox_area.set_deferred("monitorable", false)
		else:
			hitbox_area.monitoring = false
			hitbox_area.monitorable = false

	if _hit_flash_tween != null and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
	_hit_flash_tween = null

	if _has_sprite_sheet:
		sprite.frame = 8
	if sprite != null:
		sprite.modulate = Color.WHITE
	if fallback_visual != null:
		fallback_visual.modulate = Color.WHITE
	if _hit_flash_material != null:
		_hit_flash_material.set_shader_parameter("flash_amount", 0.0)

	_play_sfx_safe("neo_pacify", 0.0)
	battle_pacified.emit()
	dialogue_requested.emit("dlg_neo_post_battle")


func enter_friendly_idle() -> void:
	_state = State.FRIENDLY_IDLE
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	if is_in_group("enemies"):
		remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	if _has_sprite_sheet:
		_anim_timer = 0.0
		_anim_frame = 0
		sprite.frame = 8
	queue_redraw()
	exit_unlocked.emit()


func _update_facing(dir: Vector2) -> void:
	if absf(dir.x) > 0.08:
		if _has_sprite_sheet:
			sprite.flip_h = dir.x < -0.08
		else:
			fallback_visual.scale.x = -1.0 if dir.x < -0.08 else 1.0


func _update_combat_walk_anim(delta: float) -> void:
	if not _has_sprite_sheet:
		return
	_anim_timer += delta
	if _anim_timer >= 0.14:
		_anim_timer = 0.0
		_anim_frame = (_anim_frame + 1) % 4
	sprite.frame = _anim_frame


func _set_combat_row_frame(frame_a: int, frame_b: int, delta: float) -> void:
	if not _has_sprite_sheet:
		return
	_anim_timer += delta
	if _anim_timer >= 0.12:
		_anim_timer = 0.0
		_anim_frame = 1 - (_anim_frame % 2)
	sprite.frame = frame_a if (_anim_frame % 2) == 0 else frame_b


func _update_friendly_animation(delta: float) -> void:
	if target_sam != null and is_instance_valid(target_sam):
		var dx: float = target_sam.global_position.x - global_position.x
		if absf(dx) > 6.0:
			_update_facing(Vector2(dx, 0.0))
	if not _has_sprite_sheet:
		return
	_anim_timer += delta
	if _anim_timer >= 0.24:
		_anim_timer = 0.0
		_anim_frame = (_anim_frame + 1) % 4
	sprite.frame = 8 + _anim_frame


func _trigger_hit_flash() -> void:
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		var cp_settings: Variant = cp.get("settings")
		if cp_settings is Dictionary:
			var raw_rf: Variant = (cp_settings as Dictionary).get("reduce_flash", false)
			if typeof(raw_rf) == TYPE_BOOL and bool(raw_rf):
				return
	if _hit_flash_tween != null and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null
	if _has_sprite_sheet and _hit_flash_material != null:
		_hit_flash_material.set_shader_parameter("flash_amount", 1.0)
		_hit_flash_tween = create_tween()
		_hit_flash_tween.tween_method(
			func(v: float) -> void:
				if is_instance_valid(self) and _hit_flash_material != null:
					_hit_flash_material.set_shader_parameter("flash_amount", v),
			1.0, 0.0, 0.12
		)
	else:
		var target_node: CanvasItem = sprite if _has_sprite_sheet else fallback_visual
		target_node.modulate = Color(2.2, 2.2, 2.2, 1.0)
		_hit_flash_tween = create_tween()
		_hit_flash_tween.tween_property(target_node, "modulate", Color.WHITE, 0.12)


func _play_sfx_safe(sfx_name: String, pitch_variance: float = 0.04) -> void:
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", sfx_name, pitch_variance)
