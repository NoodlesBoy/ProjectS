class_name NeoS25Boss
extends CampaignBossBase

## S25 Red-Eyed Corrupted Neo (neo_red_eye_sheet.png).
## Non-lethal dual boss: NEVER calls queue_free(). At pacify_and_restore(), halts combat
## cleanly, restores neo_sheet.png (cyan eyes), and enters friendly idle.

signal pacification_threshold_reached()

enum Phase { CHASE, TELEGRAPH_DASH, DASHING, TELEGRAPH_WAVE, RECOVER }

const CORRUPTED_SHEET_PATH: String = "res://assets/sprites/neo_red_eye_sheet.png"
const RESTORED_SHEET_PATH: String = "res://assets/sprites/neo_sheet.png"

var _ai_phase: Phase = Phase.CHASE
var _phase_timer: float = 0.9
var _cycle: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _dash_hit: bool = false
var _threshold_emitted: bool = false


func _init() -> void:
	max_hp = 1800.0
	contact_damage = 16.0
	special_damage = 26.0
	projectile_damage = 18.0
	move_speed = 128.0
	collision_radius = 24.0
	_non_lethal = true


func _get_sprite_path() -> String:
	return RESTORED_SHEET_PATH if _pacified else CORRUPTED_SHEET_PATH


func _get_target_visual_px() -> float:
	return 112.0


func _on_boss_setup() -> void:
	_non_lethal = true
	_pacified = false
	_threshold_emitted = false
	_ai_phase = Phase.CHASE
	_phase_timer = 0.9
	_cycle = 0
	_dash_hit = false
	_load_sheet_texture(CORRUPTED_SHEET_PATH)


func _on_damage_taken() -> void:
	if not _threshold_emitted and hp <= max_hp * 0.60:
		_threshold_emitted = true
		pacification_threshold_reached.emit()


func pacify_and_restore() -> void:
	if _pacified:
		return
	_pacified = true
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	if is_in_group("enemies"):
		remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if hitbox_area != null:
		hitbox_area.set_deferred("monitoring", false)
		hitbox_area.set_deferred("monitorable", false)
	_load_sheet_texture(RESTORED_SHEET_PATH)
	_set_frame(8)
	if sprite != null:
		sprite.modulate = Color.WHITE
	if fallback_visual != null:
		fallback_visual.modulate = Color.WHITE
	_play_sfx_safe("chip_restore", 0.0)
	queue_redraw()


func _process_pacified(delta: float) -> void:
	if _has_sprite_sheet and sprite != null:
		_anim_timer += delta * 4.0
		_anim_frame = int(_anim_timer) % 4
		sprite.frame = 8 + _anim_frame
	if target_sam != null and is_instance_valid(target_sam):
		var dx: float = target_sam.global_position.x - global_position.x
		if absf(dx) > 8.0:
			_update_facing(Vector2(dx, 0.0))


func _process_boss_ai(delta: float) -> void:
	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	var dir: Vector2 = to_sam / dist if dist > 0.5 else Vector2.RIGHT

	match _ai_phase:
		Phase.CHASE:
			velocity = dir * move_speed + _knockback_vel
			_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 920.0 * delta)
			move_and_slide()
			_clamp_inside_arena()
			_update_facing(dir)
			_update_walk_anim(delta, 7.5)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_aim_dir = dir
				if _cycle % 2 == 0:
					_ai_phase = Phase.TELEGRAPH_DASH
					_phase_timer = 0.45
				else:
					_ai_phase = Phase.TELEGRAPH_WAVE
					_phase_timer = 0.42
				_cycle += 1
				queue_redraw()
		Phase.TELEGRAPH_DASH:
			velocity = Vector2.ZERO
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.DASHING
				_phase_timer = 0.28
				_dash_hit = false
				_play_sfx_safe("neo_dash")
		Phase.DASHING:
			velocity = _aim_dir * 550.0
			move_and_slide()
			_clamp_inside_arena()
			_set_frame(6)
			if not _dash_hit and global_position.distance_to(target_sam.global_position) <= collision_radius + 20.0:
				_dash_hit = true
				_deal_boss_damage_to_sam(special_damage)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.48
				queue_redraw()
		Phase.TELEGRAPH_WAVE:
			velocity = Vector2.ZERO
			_set_frame(5)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				for deg: float in [-22.0, 0.0, 22.0]:
					var d: Vector2 = _aim_dir.rotated(deg_to_rad(deg))
					_spawn_boss_projectile(global_position + d * (collision_radius + 8.0), d, projectile_damage, 320.0)
				_play_sfx_safe("enemy_shoot")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.50
				queue_redraw()
		Phase.RECOVER:
			velocity = Vector2.ZERO
			_set_frame(0)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.CHASE
				_phase_timer = 0.78
				queue_redraw()


func _draw() -> void:
	if not is_alive():
		return
	match _ai_phase:
		Phase.TELEGRAPH_DASH:
			draw_line(Vector2.ZERO, _aim_dir * 200.0, Color(1.0, 0.18, 0.22, 0.76), 10.0, true)
		Phase.TELEGRAPH_WAVE:
			for deg: float in [-22.0, 0.0, 22.0]:
				draw_line(Vector2.ZERO, _aim_dir.rotated(deg_to_rad(deg)) * 150.0, Color(1.0, 0.24, 0.28, 0.72), 3.0, true)
