class_name CityWardenBoss
extends CampaignBossBase

## S24 City Wardens A/B & S26 Lair Wardens (boss_city_warden_a_sheet.png / boss_city_warden_b_sheet.png).

enum Phase { CHASE, TELEGRAPH_BASH, BASHING, TELEGRAPH_BARRAGE, RECOVER }

const SHEET_A_PATH: String = "res://assets/sprites/boss_city_warden_a_sheet.png"
const SHEET_B_PATH: String = "res://assets/sprites/boss_city_warden_b_sheet.png"

@export var warden_variant: String = "a"

var _ai_phase: Phase = Phase.CHASE
var _phase_timer: float = 0.85
var _cycle: int = 0
var _aim_dir: Vector2 = Vector2.RIGHT
var _bash_hit: bool = false


func _init() -> void:
	max_hp = 1420.0
	contact_damage = 18.0
	special_damage = 28.0
	projectile_damage = 19.0
	move_speed = 114.0
	collision_radius = 40.0


func set_variant(variant_id: String) -> void:
	warden_variant = "b" if variant_id == "b" else "a"
	_load_sheet_texture(_get_sprite_path())


func _get_sprite_path() -> String:
	return SHEET_B_PATH if warden_variant == "b" else SHEET_A_PATH


func _get_target_visual_px() -> float:
	return 148.0


func _on_boss_setup() -> void:
	_ai_phase = Phase.CHASE
	_phase_timer = 0.85
	_cycle = 0
	_bash_hit = false


func _process_boss_ai(delta: float) -> void:
	var to_sam: Vector2 = target_sam.global_position - global_position
	var dist: float = to_sam.length()
	var dir: Vector2 = to_sam / dist if dist > 0.5 else Vector2.RIGHT

	match _ai_phase:
		Phase.CHASE:
			velocity = dir * move_speed + _knockback_vel
			_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 900.0 * delta)
			move_and_slide()
			_clamp_inside_arena()
			_update_facing(dir)
			_update_walk_anim(delta)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_aim_dir = dir
				if _cycle % 2 == 0:
					_ai_phase = Phase.TELEGRAPH_BASH
					_phase_timer = 0.45
				else:
					_ai_phase = Phase.TELEGRAPH_BARRAGE
					_phase_timer = 0.48
				_cycle += 1
				queue_redraw()
		Phase.TELEGRAPH_BASH:
			velocity = Vector2.ZERO
			_set_frame(4)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				_ai_phase = Phase.BASHING
				_phase_timer = 0.34
				_bash_hit = false
				_play_sfx_safe("neo_dash")
		Phase.BASHING:
			velocity = _aim_dir * 490.0
			move_and_slide()
			_clamp_inside_arena()
			_set_frame(5)
			if not _bash_hit and global_position.distance_to(target_sam.global_position) <= collision_radius + 22.0:
				_bash_hit = true
				_deal_boss_damage_to_sam(special_damage)
			_phase_timer -= delta
			if _phase_timer <= 0.0:
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.50
				queue_redraw()
		Phase.TELEGRAPH_BARRAGE:
			velocity = Vector2.ZERO
			_set_frame(6)
			_phase_timer -= delta
			queue_redraw()
			if _phase_timer <= 0.0:
				var spread: Array[float] = [-24.0, -8.0, 8.0, 24.0] if warden_variant == "b" else [-20.0, 0.0, 20.0]
				for deg: float in spread:
					var d: Vector2 = _aim_dir.rotated(deg_to_rad(deg))
					_spawn_boss_projectile(global_position + d * (collision_radius + 8.0), d, projectile_damage, 305.0)
				_play_sfx_safe("enemy_shoot")
				_ai_phase = Phase.RECOVER
				_phase_timer = 0.52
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
		Phase.TELEGRAPH_BASH:
			draw_line(Vector2.ZERO, _aim_dir * 250.0, Color(1.0, 0.34, 0.24, 0.68), 10.0, true)
		Phase.TELEGRAPH_BARRAGE:
			draw_arc(Vector2.ZERO, 62.0, 0.0, TAU, 24, Color(1.0, 0.42, 0.32, 0.82), 3.0, true)
