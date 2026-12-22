class_name HtcM7Boss
extends CharacterBody2D

## Boss HTC M7 — Hulking silver unibody scrap-mecha boss for Map 1 (S1).
## 3 Signature Attacks:
## 1. Melee Punch (close-range heavy fist sweep with clear arc telegraph)
## 2. Leap Slam + BoomSound Shockwave (telegraphed landing circle + expanding shockwave ring)
## 3. Bull-Rush Charge (telegraphed charge lane straight toward player + wall-slam recovery)

signal hp_changed(hp: float, max_hp: float)
signal defeated(world_pos: Vector2)

enum CombatPhase {
	CHASE,
	TELEGRAPH_PUNCH,
	PUNCH_STRIKE,
	TELEGRAPH_SLAM,
	LEAP_AIR,
	TELEGRAPH_CHARGE,
	CHARGING,
	RECOVER
}

const SPRITE_PATH: String = "res://assets/sprites/htc_m7_sheet.png"
const HIT_FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const SHOCKWAVE_SCENE: PackedScene = preload("res://combat/projectiles/htc_m7_shockwave.tscn")

const MOVE_SPEED: float = 92.0
const CHARGE_SPEED: float = 470.0
const PUNCH_RANGE: float = 148.0
const PUNCH_TELEGRAPH_SEC: float = 0.42
const PUNCH_STRIKE_SEC: float = 0.18
const SLAM_TELEGRAPH_SEC: float = 0.55
const SLAM_AIR_SEC: float = 0.42
const SLAM_CORE_RADIUS: float = 92.0
const CHARGE_TELEGRAPH_SEC: float = 0.60
const CHARGE_DURATION_SEC: float = 0.62
const RECOVER_DURATION_SEC: float = 0.72

@export var max_hp: float = 1040.0
@export var contact_damage: float = 14.0
@export var punch_damage: float = 22.0
@export var slam_damage: float = 24.0
@export var shockwave_damage: float = 18.0
@export var charge_damage: float = 24.0

var hp: float = 1040.0
var collision_radius: float = 56.0
var target_sam: Node2D = null
var effects_parent: Node = null

var _alive: bool = true
var _phase: CombatPhase = CombatPhase.CHASE
var _phase_timer: float = 1.2
var _attack_cycle: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _leap_start_pos: Vector2 = Vector2.ZERO
var _leap_target_pos: Vector2 = Vector2.ZERO
var _leap_elapsed: float = 0.0
var _attack_hit_dealt: bool = false
var _contact_cd: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _has_sprite_sheet: bool = false
var _hit_flash_material: ShaderMaterial = null
var _hit_flash_tween: Tween = null
var _arena_half: Vector2 = Vector2(960.0, 700.0)
var _base_captured: bool = false
var _base_max_hp: float = 1040.0
var _base_contact_damage: float = 14.0
var _base_punch_damage: float = 22.0
var _base_slam_damage: float = 24.0
var _base_shockwave_damage: float = 18.0
var _base_charge_damage: float = 24.0
var _boss_hp_mult: float = 1.0
var _damage_mult: float = 1.0
var _campaign_boss_hp_mult: float = 1.0
var _campaign_dmg_mult: float = 1.0

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual
@onready var hitbox_area: Area2D = $HitboxArea


func _ready() -> void:
	z_index = 1
	_capture_base_stats()
	hp = max_hp
	add_to_group("enemies")
	if hitbox_area != null and not hitbox_area.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox_area.body_entered.connect(_on_hitbox_body_entered)
	_setup_visuals()
	ContactShadow.attach(self, 62.0, 20.0, 62.0, 0.56)


func _capture_base_stats() -> void:
	if _base_captured:
		return
	_base_captured = true
	_base_max_hp = max_hp
	_base_contact_damage = contact_damage
	_base_punch_damage = punch_damage
	_base_slam_damage = slam_damage
	_base_shockwave_damage = shockwave_damage
	_base_charge_damage = charge_damage


func _apply_scaled_stats() -> void:
	max_hp = _base_max_hp * _boss_hp_mult * _campaign_boss_hp_mult
	hp = max_hp
	contact_damage = _base_contact_damage * _damage_mult * _campaign_dmg_mult
	punch_damage = _base_punch_damage * _damage_mult * _campaign_dmg_mult
	slam_damage = _base_slam_damage * _damage_mult * _campaign_dmg_mult
	shockwave_damage = _base_shockwave_damage * _damage_mult * _campaign_dmg_mult
	charge_damage = _base_charge_damage * _damage_mult * _campaign_dmg_mult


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


func setup(p_target: Node2D, p_effects_parent: Node = null, p_arena_half: Vector2 = Vector2(960.0, 700.0)) -> void:
	_capture_base_stats()
	_boss_hp_mult = 1.0
	_damage_mult = 1.0
	_campaign_boss_hp_mult = 1.0
	_campaign_dmg_mult = 1.0
	_apply_scaled_stats()
	target_sam = p_target
	effects_parent = p_effects_parent
	_arena_half = p_arena_half
	hp = max_hp
	_alive = true
	_phase = CombatPhase.CHASE
	_phase_timer = 1.1
	_attack_cycle = 0
	_knockback_vel = Vector2.ZERO
	_contact_cd = 0.0
	if not is_in_group("enemies"):
		add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	if collision_shape != null:
		collision_shape.disabled = false
	if hitbox_area != null:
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
			sprite.vframes = 2
			sprite.frame = 0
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
	return _alive


func get_combat_phase() -> int:
	return _phase


func _physics_process(delta: float) -> void:
	if not _alive:
		velocity = Vector2.ZERO
		return

	if _contact_cd > 0.0:
		_contact_cd -= delta

	if target_sam == null or not is_instance_valid(target_sam):
		velocity = Vector2.ZERO
		return

	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	var dir_to_sam: Vector2 = to_sam.normalized() if dist > 0.5 else Vector2.RIGHT

	match _phase:
		CombatPhase.CHASE:
			velocity = dir_to_sam * MOVE_SPEED + _knockback_vel
			_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 900.0 * delta)
			move_and_slide()
			_update_facing(dir_to_sam)
			_update_walk_anim(delta)

			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_choose_next_attack(dist, dir_to_sam)

		CombatPhase.TELEGRAPH_PUNCH:
			velocity = Vector2.ZERO
			_update_facing(_aim_dir)
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_phase = CombatPhase.PUNCH_STRIKE
				_phase_timer = PUNCH_STRIKE_SEC
				_attack_hit_dealt = false
				_perform_punch_strike()

		CombatPhase.PUNCH_STRIKE:
			velocity = _aim_dir * 120.0
			move_and_slide()
			_set_frame(5)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_enter_recover(0.55)

		CombatPhase.TELEGRAPH_SLAM:
			velocity = Vector2.ZERO
			_update_facing(dir_to_sam)
			_set_frame(6)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_phase = CombatPhase.LEAP_AIR
				_leap_start_pos = global_position
				_leap_elapsed = 0.0
				_set_collision_airborne(true)
				_play_sfx_safe("neo_dash", 0.05)

		CombatPhase.LEAP_AIR:
			_leap_elapsed += delta
			var t: float = clampf(_leap_elapsed / SLAM_AIR_SEC, 0.0, 1.0)
			global_position = _leap_start_pos.lerp(_leap_target_pos, t)
			var arc_height: float = sin(t * PI) * 86.0
			sprite.position.y = -arc_height
			fallback_visual.position.y = -arc_height
			_set_frame(6)
			queue_redraw()
			if t >= 1.0:
				sprite.position.y = 0.0
				fallback_visual.position.y = 0.0
				_set_collision_airborne(false)
				_perform_slam_impact()
				_enter_recover(RECOVER_DURATION_SEC)

		CombatPhase.TELEGRAPH_CHARGE:
			velocity = Vector2.ZERO
			_update_facing(_aim_dir)
			_set_frame(7)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_phase = CombatPhase.CHARGING
				_phase_timer = CHARGE_DURATION_SEC
				_attack_hit_dealt = false
				_play_sfx_safe("neo_dash", 0.0)

		CombatPhase.CHARGING:
			velocity = _aim_dir * CHARGE_SPEED
			move_and_slide()
			_set_frame(7)
			_check_charge_hit()
			_phase_timer -= delta
			queue_redraw()
			if get_slide_collision_count() > 0 or _phase_timer <= 0.0:
				if get_slide_collision_count() > 0 and target_sam.has_method("add_shake"):
					target_sam.call("add_shake", 7.5)
				_enter_recover(RECOVER_DURATION_SEC)

		CombatPhase.RECOVER:
			velocity = Vector2.ZERO
			_set_frame(0)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_phase = CombatPhase.CHASE
				_phase_timer = 0.95
				queue_redraw()


func _choose_next_attack(dist: float, dir_to_sam: Vector2) -> void:
	_aim_dir = dir_to_sam
	# Priority: close range favors Melee Punch; otherwise cycle Punch / Leap Slam / Charge
	if dist <= PUNCH_RANGE * 1.15 and _attack_cycle % 3 == 0:
		_start_punch(dir_to_sam)
	elif _attack_cycle % 3 == 1:
		_start_leap_slam()
	elif _attack_cycle % 3 == 2:
		_start_charge(dir_to_sam)
	else:
		if dist <= PUNCH_RANGE * 1.45:
			_start_punch(dir_to_sam)
		else:
			_start_charge(dir_to_sam)
	_attack_cycle += 1


func _start_punch(dir_to_sam: Vector2) -> void:
	_aim_dir = dir_to_sam
	_phase = CombatPhase.TELEGRAPH_PUNCH
	_phase_timer = PUNCH_TELEGRAPH_SEC
	_play_sfx_safe("neo_telegraph", 0.05)
	queue_redraw()


func _start_leap_slam() -> void:
	var target_pos: Vector2 = target_sam.global_position if target_sam != null else global_position
	var delta_vec: Vector2 = target_pos - global_position
	if delta_vec.length() > 300.0:
		target_pos = global_position + delta_vec.normalized() * 300.0
	_leap_target_pos = Vector2(
		clampf(target_pos.x, -_arena_half.x + 64.0, _arena_half.x - 64.0),
		clampf(target_pos.y, -_arena_half.y + 64.0, _arena_half.y - 64.0)
	)
	_phase = CombatPhase.TELEGRAPH_SLAM
	_phase_timer = SLAM_TELEGRAPH_SEC
	_play_sfx_safe("neo_telegraph", -0.05)
	queue_redraw()


func _start_charge(dir_to_sam: Vector2) -> void:
	_aim_dir = dir_to_sam
	_phase = CombatPhase.TELEGRAPH_CHARGE
	_phase_timer = CHARGE_TELEGRAPH_SEC
	_play_sfx_safe("neo_telegraph", 0.0)
	queue_redraw()


func _perform_punch_strike() -> void:
	_play_sfx_safe("crowbar_hit", -0.15)
	if target_sam == null or not is_instance_valid(target_sam):
		return
	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	if dist <= PUNCH_RANGE + 14.0:
		var ang: float = absf(_aim_dir.angle_to(to_sam.normalized())) if dist > 1.0 else 0.0
		if ang <= deg_to_rad(68.0):
			_attack_hit_dealt = true
			if target_sam.has_method("take_damage"):
				target_sam.call("take_damage", punch_damage, global_position, true)
			if target_sam.has_method("add_shake"):
				target_sam.call("add_shake", 6.5)


func _perform_slam_impact() -> void:
	_play_sfx_safe("enemy_die", -0.2)
	if target_sam != null and is_instance_valid(target_sam):
		if target_sam.has_method("add_shake"):
			target_sam.call("add_shake", 10.0)
		if global_position.distance_to(target_sam.global_position) <= SLAM_CORE_RADIUS:
			if target_sam.has_method("take_damage"):
				target_sam.call("take_damage", slam_damage, global_position, true)

	# Spawn expanding BoomSound shockwave ring
	var wave: HtcM7Shockwave = SHOCKWAVE_SCENE.instantiate() as HtcM7Shockwave
	var parent_node: Node = effects_parent if (effects_parent != null and is_instance_valid(effects_parent)) else get_parent()
	if parent_node != null:
		parent_node.add_child(wave)
		wave.setup(global_position, target_sam, shockwave_damage, 230.0)


func _check_charge_hit() -> void:
	if _attack_hit_dealt or target_sam == null or not is_instance_valid(target_sam):
		return
	if global_position.distance_to(target_sam.global_position) <= collision_radius + 20.0:
		_attack_hit_dealt = true
		if target_sam.has_method("take_damage"):
			target_sam.call("take_damage", charge_damage, global_position, true)
		if target_sam.has_method("add_shake"):
			target_sam.call("add_shake", 8.0)


func _enter_recover(sec: float) -> void:
	_phase = CombatPhase.RECOVER
	_phase_timer = sec
	velocity = Vector2.ZERO
	queue_redraw()


func _set_collision_airborne(airborne: bool) -> void:
	if collision_shape != null:
		collision_shape.disabled = airborne
	if hitbox_area != null:
		hitbox_area.monitoring = not airborne


func _on_hitbox_body_entered(body: Node) -> void:
	if not _alive or _contact_cd > 0.0:
		return
	if body == target_sam and body.has_method("take_damage"):
		_contact_cd = 0.65
		body.call("take_damage", contact_damage, global_position, true)


func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO) -> bool:
	if not _alive or is_nan(amount) or not is_finite(amount) or amount <= 0.0:
		return false
	var safe_kb: Vector2 = knockback if (is_finite(knockback.x) and is_finite(knockback.y)) else Vector2.ZERO
	hp = maxf(0.0, hp - amount)
	# Heavy scrap-mecha resists 85% of knockback
	if _phase == CombatPhase.CHASE and safe_kb.length_squared() > 0.01:
		_knockback_vel = safe_kb * 0.15
	_trigger_hit_flash()
	hp_changed.emit(hp, max_hp)

	if hp <= 0.0:
		_die()
		return true
	return false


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


func _trigger_hit_flash() -> void:
	if _hit_flash_material == null:
		return
	if _hit_flash_tween != null and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
	_hit_flash_material.set_shader_parameter("flash_amount", 1.0)
	_hit_flash_tween = create_tween()
	_hit_flash_tween.tween_method(
		func(v: float) -> void:
			if _hit_flash_material != null:
				_hit_flash_material.set_shader_parameter("flash_amount", v),
		1.0, 0.0, 0.12
	)


func _update_facing(dir: Vector2) -> void:
	if absf(dir.x) > 0.05:
		var flip_left: bool = dir.x < -0.05
		if _has_sprite_sheet:
			sprite.flip_h = flip_left
		else:
			fallback_visual.scale.x = -1.0 if flip_left else 1.0


func _update_walk_anim(delta: float) -> void:
	if not _has_sprite_sheet:
		return
	_anim_timer += delta
	if _anim_timer >= 0.15:
		_anim_timer = 0.0
		_anim_frame = (_anim_frame + 1) % 4
	sprite.frame = _anim_frame


func _set_frame(idx: int) -> void:
	if _has_sprite_sheet:
		sprite.frame = clampi(idx, 0, 7)


func _draw() -> void:
	if not _alive:
		return
	match _phase:
		CombatPhase.TELEGRAPH_PUNCH:
			var ang: float = _aim_dir.angle()
			draw_arc(Vector2.ZERO, PUNCH_RANGE, ang - 1.05, ang + 1.05, 24, Color(1.0, 0.45, 0.15, 0.9), 5.0, true)
			draw_line(Vector2.ZERO, _aim_dir * PUNCH_RANGE, Color(1.0, 0.72, 0.25, 0.65), 3.0)
		CombatPhase.PUNCH_STRIKE:
			var ang: float = _aim_dir.angle()
			draw_arc(Vector2.ZERO, PUNCH_RANGE, ang - 1.05, ang + 1.05, 24, Color(1.0, 0.85, 0.35, 0.95), 10.0, true)
		CombatPhase.TELEGRAPH_SLAM, CombatPhase.LEAP_AIR:
			var local_target: Vector2 = to_local(_leap_target_pos)
			draw_circle(local_target, SLAM_CORE_RADIUS, Color(1.0, 0.35, 0.1, 0.22))
			draw_arc(local_target, SLAM_CORE_RADIUS, 0.0, TAU, 32, Color(1.0, 0.55, 0.15, 0.92), 4.0, true)
			draw_arc(local_target, 140.0, 0.0, TAU, 36, Color(1.0, 0.75, 0.25, 0.35), 2.0, true)
		CombatPhase.TELEGRAPH_CHARGE:
			var lane_end: Vector2 = _aim_dir * 340.0
			var perp: Vector2 = Vector2(-_aim_dir.y, _aim_dir.x) * 28.0
			var poly := PackedVector2Array([perp, lane_end + perp, lane_end - perp, -perp])
			draw_colored_polygon(poly, Color(1.0, 0.25, 0.12, 0.24))
			draw_line(perp, lane_end + perp, Color(1.0, 0.45, 0.15, 0.9), 2.5)
			draw_line(-perp, lane_end - perp, Color(1.0, 0.45, 0.15, 0.9), 2.5)
			draw_line(Vector2.ZERO, lane_end, Color(1.0, 0.82, 0.3, 0.75), 3.0)


func _play_sfx_safe(sfx_name: String, pitch_var: float = 0.05) -> void:
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", sfx_name, pitch_var)
