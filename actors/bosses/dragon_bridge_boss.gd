class_name DragonBridgeBoss
extends CharacterBody2D

## Boss Thủ Lĩnh Cầu Rồng — Golden Dragon guardian of Cầu Rồng Đà Nẵng (Map S5).
## Multi-phase telegraphed attacks using 4x2 spritesheet (frames 0..3 idle/stalk,
## 4 crouched telegraph, 5 claw strike, 6 leap slam, 7 fire breath).
## Enrages below 50% HP: wider 5-wave DragonFireWave fan, faster attack cadence,
## and radial ember burst on Leap Slam landing.

signal hp_changed(hp: float, max_hp: float)
signal defeated(world_pos: Vector2)

enum CombatPhase {
	CHASE,
	TELEGRAPH_CLAW,
	CLAW_STRIKE,
	TELEGRAPH_SLAM,
	LEAP_AIR,
	TELEGRAPH_FIRE_BREATH,
	FIRE_BREATH,
	RECOVER
}

const SPRITE_PATH: String = "res://assets/sprites/dragon_bridge_boss_sheet.png"
const HIT_FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const FIRE_WAVE_SCENE: PackedScene = preload("res://actors/bosses/dragon_fire_wave.tscn")

const MOVE_SPEED: float = 104.0
const CLAW_RANGE: float = 152.0
const CLAW_TELEGRAPH_SEC: float = 0.40
const CLAW_STRIKE_SEC: float = 0.20
const SLAM_TELEGRAPH_SEC: float = 0.52
const SLAM_AIR_SEC: float = 0.42
const SLAM_CORE_RADIUS: float = 106.0
const FIRE_TELEGRAPH_SEC: float = 0.50
const FIRE_BREATH_SEC: float = 0.24
const RECOVER_DURATION_SEC: float = 0.68

const PHASE1_WAVE_ANGLES_DEG: Array[float] = [-22.0, 0.0, 22.0]
const PHASE2_WAVE_ANGLES_DEG: Array[float] = [-36.0, -18.0, 0.0, 18.0, 36.0]

@export var max_hp: float = 720.0
@export var contact_damage: float = 15.0
@export var claw_damage: float = 20.0
@export var slam_damage: float = 24.0
@export var fire_wave_damage: float = 16.0

var hp: float = 720.0
var collision_radius: float = 52.0
var target_sam: Node2D = null
var effects_parent: Node = null

var _alive: bool = true
var _phase: CombatPhase = CombatPhase.CHASE
var _phase_timer: float = 1.0
var _attack_cycle: int = 0
var _aim_dir: Vector2 = Vector2.LEFT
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
var _arena_half: Vector2 = Vector2(1216.0, 576.0)
var _slam_ring_timer: float = 0.0
var _base_captured: bool = false
var _base_max_hp: float = 720.0
var _base_contact_damage: float = 15.0
var _base_claw_damage: float = 20.0
var _base_slam_damage: float = 24.0
var _base_fire_wave_damage: float = 16.0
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
	ContactShadow.attach(self, 68.0, 20.0, 74.0, 0.56)


func _capture_base_stats() -> void:
	if _base_captured:
		return
	_base_captured = true
	_base_max_hp = max_hp
	_base_contact_damage = contact_damage
	_base_claw_damage = claw_damage
	_base_slam_damage = slam_damage
	_base_fire_wave_damage = fire_wave_damage


func _apply_scaled_stats() -> void:
	max_hp = _base_max_hp * _boss_hp_mult * _campaign_boss_hp_mult
	hp = max_hp
	contact_damage = _base_contact_damage * _damage_mult * _campaign_dmg_mult
	claw_damage = _base_claw_damage * _damage_mult * _campaign_dmg_mult
	slam_damage = _base_slam_damage * _damage_mult * _campaign_dmg_mult
	fire_wave_damage = _base_fire_wave_damage * _damage_mult * _campaign_dmg_mult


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


func setup(p_target: Node2D, p_effects_parent: Node = null, p_arena_half: Vector2 = Vector2(1216.0, 576.0)) -> void:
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
	_phase_timer = 0.95
	_attack_cycle = 0
	_knockback_vel = Vector2.ZERO
	_contact_cd = 0.0
	_slam_ring_timer = 0.0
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
	_clamp_inside_arena()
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


func is_enraged() -> bool:
	return hp <= max_hp * 0.5


func _physics_process(delta: float) -> void:
	if not _alive:
		velocity = Vector2.ZERO
		return

	if _contact_cd > 0.0:
		_contact_cd -= delta
	if _slam_ring_timer > 0.0:
		_slam_ring_timer = maxf(0.0, _slam_ring_timer - delta)
		queue_redraw()

	if target_sam == null or not is_instance_valid(target_sam):
		velocity = Vector2.ZERO
		return

	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	var dir_to_sam: Vector2 = to_sam.normalized() if dist > 0.5 else Vector2.LEFT
	var enraged: bool = is_enraged()

	match _phase:
		CombatPhase.CHASE:
			var speed_mult: float = 1.18 if enraged else 1.0
			velocity = dir_to_sam * (MOVE_SPEED * speed_mult) + _knockback_vel
			_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 900.0 * delta)
			move_and_slide()
			_clamp_inside_arena()
			_update_facing(dir_to_sam)
			_update_walk_anim(delta)

			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_choose_next_attack(dist, dir_to_sam)

		CombatPhase.TELEGRAPH_CLAW:
			velocity = Vector2.ZERO
			_update_facing(_aim_dir)
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_phase = CombatPhase.CLAW_STRIKE
				_phase_timer = CLAW_STRIKE_SEC
				_attack_hit_dealt = false
				_perform_claw_strike()

		CombatPhase.CLAW_STRIKE:
			velocity = _aim_dir * 165.0
			move_and_slide()
			_clamp_inside_arena()
			_set_frame(5)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_enter_recover(0.45 if enraged else 0.58)

		CombatPhase.TELEGRAPH_SLAM:
			velocity = Vector2.ZERO
			_update_facing(dir_to_sam)
			_set_frame(4)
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
			var arc_height: float = sin(t * PI) * 92.0
			sprite.position.y = -arc_height
			fallback_visual.position.y = -arc_height
			_set_frame(6)
			queue_redraw()
			if t >= 1.0:
				sprite.position.y = 0.0
				fallback_visual.position.y = 0.0
				_set_collision_airborne(false)
				_clamp_inside_arena()
				_perform_slam_impact()
				_enter_recover(0.48 if enraged else RECOVER_DURATION_SEC)

		CombatPhase.TELEGRAPH_FIRE_BREATH:
			velocity = Vector2.ZERO
			_update_facing(_aim_dir)
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_phase = CombatPhase.FIRE_BREATH
				_phase_timer = FIRE_BREATH_SEC
				_fire_dragon_breath_fan(_aim_dir)

		CombatPhase.FIRE_BREATH:
			velocity = Vector2.ZERO
			_update_facing(_aim_dir)
			_set_frame(7)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_enter_recover(0.48 if enraged else RECOVER_DURATION_SEC)

		CombatPhase.RECOVER:
			velocity = Vector2.ZERO
			_set_frame(0)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_phase = CombatPhase.CHASE
				_phase_timer = 0.62 if enraged else 0.90
				queue_redraw()

	if _phase != CombatPhase.LEAP_AIR and _contact_cd <= 0.0:
		_check_contact_overlap()


func _choose_next_attack(dist: float, dir_to_sam: Vector2) -> void:
	_aim_dir = dir_to_sam
	var slot: int = _attack_cycle % 3
	if slot == 0:
		if dist <= CLAW_RANGE * 1.35:
			_start_claw(dir_to_sam)
		else:
			_start_fire_breath(dir_to_sam)
	elif slot == 1:
		_start_leap_slam()
	else:
		_start_fire_breath(dir_to_sam)
	_attack_cycle += 1


func _start_claw(dir_to_sam: Vector2) -> void:
	_aim_dir = dir_to_sam
	_phase = CombatPhase.TELEGRAPH_CLAW
	_phase_timer = CLAW_TELEGRAPH_SEC * (0.82 if is_enraged() else 1.0)
	_play_sfx_safe("neo_telegraph", 0.06)
	queue_redraw()


func _start_leap_slam() -> void:
	var target_pos: Vector2 = target_sam.global_position if target_sam != null else global_position
	var delta_vec: Vector2 = target_pos - global_position
	if delta_vec.length() > 340.0:
		target_pos = global_position + delta_vec.normalized() * 340.0
	var pad: float = collision_radius + 16.0
	var max_x: float = maxf(64.0, _arena_half.x - pad)
	var max_y: float = maxf(64.0, _arena_half.y - pad)
	_leap_target_pos = Vector2(
		clampf(target_pos.x, -max_x, max_x),
		clampf(target_pos.y, -max_y, max_y)
	)
	_phase = CombatPhase.TELEGRAPH_SLAM
	_phase_timer = SLAM_TELEGRAPH_SEC * (0.85 if is_enraged() else 1.0)
	_play_sfx_safe("neo_telegraph", -0.05)
	queue_redraw()


func _start_fire_breath(dir_to_sam: Vector2) -> void:
	_aim_dir = dir_to_sam
	_phase = CombatPhase.TELEGRAPH_FIRE_BREATH
	_phase_timer = FIRE_TELEGRAPH_SEC * (0.82 if is_enraged() else 1.0)
	_play_sfx_safe("neo_telegraph", 0.0)
	queue_redraw()


func _perform_claw_strike() -> void:
	_play_sfx_safe("crowbar_hit", -0.10)
	if target_sam == null or not is_instance_valid(target_sam):
		return
	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	if dist <= CLAW_RANGE + 18.0:
		var ang: float = absf(_aim_dir.angle_to(to_sam.normalized())) if dist > 1.0 else 0.0
		if ang <= deg_to_rad(72.0):
			_attack_hit_dealt = true
			if target_sam.has_method("take_damage"):
				target_sam.call("take_damage", claw_damage, global_position, true)
			if target_sam.has_method("add_shake"):
				target_sam.call("add_shake", 6.5)


func _perform_slam_impact() -> void:
	_play_sfx_safe("enemy_die", -0.18)
	_slam_ring_timer = 0.36
	if target_sam != null and is_instance_valid(target_sam):
		if target_sam.has_method("add_shake"):
			target_sam.call("add_shake", 9.5)
		if global_position.distance_to(target_sam.global_position) <= SLAM_CORE_RADIUS:
			if target_sam.has_method("take_damage"):
				target_sam.call("take_damage", slam_damage, global_position, true)

	if is_enraged():
		var burst_angles: Array[float] = [-135.0, -45.0, 45.0, 135.0]
		_spawn_fire_waves(burst_angles, Vector2.RIGHT, 250.0)


func _fire_dragon_breath_fan(base_dir: Vector2) -> void:
	_play_sfx_safe("neo_dash", 0.08)
	var angles: Array[float] = PHASE2_WAVE_ANGLES_DEG if is_enraged() else PHASE1_WAVE_ANGLES_DEG
	var spd: float = 340.0 if is_enraged() else 305.0
	_spawn_fire_waves(angles, base_dir, spd)


func _spawn_fire_waves(angles_deg: Array[float], base_dir: Vector2, wave_speed: float) -> void:
	var spawn_parent: Node = effects_parent if (effects_parent != null and is_instance_valid(effects_parent)) else get_parent()
	if spawn_parent == null:
		return
	for deg: float in angles_deg:
		var wave_dir: Vector2 = base_dir.rotated(deg_to_rad(deg))
		var wave := FIRE_WAVE_SCENE.instantiate() as DragonFireWave
		spawn_parent.add_child(wave)
		wave.setup(global_position + wave_dir * (collision_radius + 10.0), wave_dir, fire_wave_damage, wave_speed)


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


func _clamp_inside_arena() -> void:
	var pad: float = collision_radius + 8.0
	var max_x: float = maxf(64.0, _arena_half.x - pad)
	var max_y: float = maxf(64.0, _arena_half.y - pad)
	global_position = Vector2(
		clampf(global_position.x, -max_x, max_x),
		clampf(global_position.y, -max_y, max_y)
	)


func _check_contact_overlap() -> void:
	if hitbox_area == null or not hitbox_area.monitoring:
		return
	for body: Node2D in hitbox_area.get_overlapping_bodies():
		if body != null and body == target_sam and body.has_method("take_damage"):
			_contact_cd = 0.65
			body.call("take_damage", contact_damage, global_position, true)
			return


func _on_hitbox_body_entered(body: Node) -> void:
	if not _alive or _contact_cd > 0.0:
		return
	if body == target_sam and body.has_method("take_damage"):
		_contact_cd = 0.65
		body.call("take_damage", contact_damage, global_position, true)


func take_damage(amount: float, knockback: Vector2 = Vector2.ZERO) -> bool:
	if is_nan(amount) or not is_finite(amount) or amount <= 0.0 or not _alive:
		return false
	var safe_kb: Vector2 = knockback if (is_finite(knockback.x) and is_finite(knockback.y)) else Vector2.ZERO
	hp = maxf(0.0, hp - amount)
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
	_knockback_vel = Vector2.ZERO
	if is_in_group("enemies"):
		remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if hitbox_area != null:
		hitbox_area.collision_layer = 0
		hitbox_area.collision_mask = 0
		hitbox_area.set_deferred("monitoring", false)
		hitbox_area.set_deferred("monitorable", false)
	if _hit_flash_tween != null and _hit_flash_tween.is_valid():
		_hit_flash_tween.kill()
		_hit_flash_tween = null
	_play_sfx_safe("victory", 0.0)
	defeated.emit(global_position)
	queue_free()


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
	if _anim_timer >= 0.14:
		_anim_timer = 0.0
		_anim_frame = (_anim_frame + 1) % 4
	sprite.frame = _anim_frame


func _set_frame(idx: int) -> void:
	if _has_sprite_sheet:
		sprite.frame = clampi(idx, 0, 7)


func _draw() -> void:
	if not _alive:
		return
	if _slam_ring_timer > 0.0:
		var p: float = 1.0 - (_slam_ring_timer / 0.36)
		var ring_r: float = lerpf(42.0, SLAM_CORE_RADIUS + 46.0, p)
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 36, Color(1.0, 0.65, 0.18, (1.0 - p) * 0.9), 5.0, true)

	match _phase:
		CombatPhase.TELEGRAPH_CLAW:
			var ang: float = _aim_dir.angle()
			draw_arc(Vector2.ZERO, CLAW_RANGE, ang - 1.15, ang + 1.15, 24, Color(1.0, 0.42, 0.14, 0.9), 5.0, true)
			draw_line(Vector2.ZERO, _aim_dir * CLAW_RANGE, Color(1.0, 0.82, 0.28, 0.72), 3.0)
		CombatPhase.CLAW_STRIKE:
			var ang: float = _aim_dir.angle()
			draw_arc(Vector2.ZERO, CLAW_RANGE, ang - 1.15, ang + 1.15, 24, Color(1.0, 0.88, 0.35, 0.95), 10.0, true)
		CombatPhase.TELEGRAPH_SLAM, CombatPhase.LEAP_AIR:
			var local_target: Vector2 = to_local(_leap_target_pos)
			draw_circle(local_target, SLAM_CORE_RADIUS, Color(1.0, 0.45, 0.12, 0.22))
			draw_arc(local_target, SLAM_CORE_RADIUS, 0.0, TAU, 32, Color(1.0, 0.68, 0.18, 0.92), 4.0, true)
		CombatPhase.TELEGRAPH_FIRE_BREATH:
			var angles: Array[float] = PHASE2_WAVE_ANGLES_DEG if is_enraged() else PHASE1_WAVE_ANGLES_DEG
			draw_arc(Vector2.ZERO, 48.0, 0.0, TAU, 24, Color(1.0, 0.56, 0.16, 0.85), 2.5)
			for deg: float in angles:
				var ray_dir: Vector2 = _aim_dir.rotated(deg_to_rad(deg))
				draw_line(Vector2.ZERO, ray_dir * 180.0, Color(1.0, 0.64, 0.24, 0.78), 3.0)


func _play_sfx_safe(sfx_name: String, pitch_var: float = 0.05) -> void:
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", sfx_name, pitch_var)
