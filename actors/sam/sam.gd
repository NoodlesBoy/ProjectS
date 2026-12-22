class_name SamPlayer
extends CharacterBody2D

## Sam — Hi-Bit 2D Arcade cyborg brawler (LV1 sleek dark-navy/white/cobalt bodysuit, auburn hair + ahoge, winged ear headset).
## Collision layer 2 (Player), mask 1 (World).

signal damaged(current_hp: float, max_hp: float, amount: float)
signal healed(current_hp: float, max_hp: float)
signal revived(current_hp: float, max_hp: float)
signal died()

const SAM_SHEET_PATH: String = "res://assets/sprites/sam_sheet.png"
const ARMOR_SHEET_PATHS: Dictionary = {
	"lv1": "res://assets/sprites/sam_lv1_unarmed_sheet.png",
	"lv2_s6": "res://assets/sprites/sam_lv2_s6_sheet.png",
	"lv2_s7": "res://assets/sprites/sam_lv2_s7_sheet.png",
	"lv2_s8": "res://assets/sprites/sam_lv2_s7_sheet.png",
	"lv2_s9": "res://assets/sprites/sam_lv2_s9_sheet.png",
	"lv2_full": "res://assets/sprites/sam_lv2_full_sheet.png",
	"lv3": "res://assets/sprites/sam_lv3_sheet.png"
}
const HELD_WEAPON_SHEET_PATHS: Dictionary = {
	"crowbar": "res://assets/sprites/weapon_held_crowbar_sheet.png",
	"s_beam": "res://assets/sprites/weapon_held_s_beam_sheet.png",
	"s_pen": "res://assets/sprites/weapon_held_s_pen_sheet.png"
}
const HIT_FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const SWING_ANIM_DURATION: float = 0.44
const SWING_FRAME_DURATIONS: Array[float] = [0.040, 0.045, 0.070, 0.040, 0.080, 0.065, 0.055, 0.045]
const SWING_IMPACT_FRAME: int = 4
const IDLE_FRAME_COUNT: int = 8
const RUN_FRAME_COUNT: int = 8
const SWING_FRAME_COUNT: int = 8

const TITANIUM_SHIELD_COOLDOWN_SEC: float = 5.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var weapon_visual_sprite: Sprite2D = get_node_or_null("WeaponVisualSprite") as Sprite2D
@onready var fallback_visual: Node2D = $FallbackVisual
@onready var camera: Camera2D = $Camera2D
@onready var crowbar_weapon: CrowbarWeapon = $CrowbarWeapon
@onready var s_beam_weapon: SBeamWeapon = get_node_or_null("SBeamWeapon") as SBeamWeapon
@onready var s_pen_weapon: SPenWeapon = get_node_or_null("SPenWeapon") as SPenWeapon
@onready var galaxy_ai_drone_weapon: GalaxyAiDroneWeapon = get_node_or_null("GalaxyAiDroneWeapon") as GalaxyAiDroneWeapon
@onready var health_bar_fill: ColorRect = get_node_or_null("HealthBar/Fill") as ColorRect

const HEALTH_BAR_MAX_WIDTH: float = 34.0

var run_state: RunState = null
var facing_dir: Vector2 = Vector2.RIGHT
var is_dead: bool = false
var attacks_enabled: bool = true
var test_armor_tier_override: String = ""

var _invuln_timer: float = 0.0
var _anim_timer: float = 0.0
var _anim_frame: int = 0
var _swing_anim_timer: float = 0.0
var _has_sprite_sheet: bool = false
var _shake_intensity: float = 0.0
var _hit_flash_material: ShaderMaterial = null
var _regen_accum: float = 0.0
var _gem_grid: SpatialGrid = null
var _enemy_grid: SpatialGrid = null
var _cached_stats: Dictionary = {}
var _stats_hash: int = -1
var _stats_dirty: bool = true
var _touch_move_input: Vector2 = Vector2.ZERO
var tech_arsenal: TechArsenal = null
var _base_sprite_scale: Vector2 = Vector2.ONE
var _base_sprite_offset: Vector2 = Vector2(0.0, -22.0)
var _swing_impact_triggered: bool = false
var _dust_timer: float = 0.0
var _dust_layer: Node2D = null
var _dust_puffs: Array[Dictionary] = []
var _squash_active: bool = false
var _squash_mode: int = 0
var _squash_elapsed: float = 0.0
var _squash_duration: float = 0.11
var _squash_start_scale: Vector2 = Vector2.ONE
var _squash_target_scale: Vector2 = Vector2.ONE
var _squash_start_offset: Vector2 = Vector2.ZERO
var _squash_target_offset: Vector2 = Vector2.ZERO
var _attack_weapon_visual_override: String = ""
var _attack_weapon_visual_timer: float = 0.0
var _loaded_armor_path: String = ""
var _loaded_weapon_path: String = ""
var _titanium_shield_cd: float = 0.0
var _nightography_override: bool = false
var _cached_reduce_shake: bool = false
var _cached_reduce_flash: bool = false
var _gem_query_buf: Array = []


func _ready() -> void:
	add_to_group("player")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		if cp.has_signal("permanent_upgrade_unlocked") and not cp.is_connected("permanent_upgrade_unlocked", _on_perm_upgrade_unlocked):
			cp.connect("permanent_upgrade_unlocked", _on_perm_upgrade_unlocked)
		if cp.has_signal("progress_changed") and not cp.is_connected("progress_changed", _refresh_settings_cache):
			cp.connect("progress_changed", _refresh_settings_cache)
	_refresh_settings_cache()
	_ensure_weapon_nodes()
	_setup_visuals()
	ContactShadow.attach(self, 25.0, 9.0, 22.0, 0.56)
	NeoTitanLighting.attach_point_light(self, Color(1.0, 1.0, 1.0, 1.0), 175.0, 0.0)
	refresh_unlocked_weapons()


func _refresh_settings_cache() -> void:
	if not is_inside_tree():
		return
	_cached_reduce_shake = _get_setting_bool("reduce_shake", false)
	_cached_reduce_flash = _get_setting_bool("reduce_flash", false)


func _ensure_weapon_nodes() -> void:
	if weapon_visual_sprite == null:
		weapon_visual_sprite = Sprite2D.new()
		weapon_visual_sprite.name = "WeaponVisualSprite"
		weapon_visual_sprite.visible = false
		weapon_visual_sprite.z_index = 3
		weapon_visual_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		weapon_visual_sprite.hframes = RUN_FRAME_COUNT
		weapon_visual_sprite.vframes = 3
		add_child(weapon_visual_sprite)
	if s_pen_weapon == null:
		s_pen_weapon = SPenWeapon.new()
		s_pen_weapon.name = "SPenWeapon"
		add_child(s_pen_weapon)
	if galaxy_ai_drone_weapon == null:
		galaxy_ai_drone_weapon = GalaxyAiDroneWeapon.new()
		galaxy_ai_drone_weapon.name = "GalaxyAiDroneWeapon"
		add_child(galaxy_ai_drone_weapon)


func set_attacks_enabled(enabled: bool) -> void:
	attacks_enabled = enabled
	refresh_unlocked_weapons()


func is_attacks_enabled() -> bool:
	return attacks_enabled


func set_gem_grid(grid: SpatialGrid) -> void:
	_gem_grid = grid


func set_enemy_grid(grid: SpatialGrid) -> void:
	_enemy_grid = grid
	if crowbar_weapon != null:
		crowbar_weapon.set_enemy_grid(grid)
	if s_beam_weapon != null:
		s_beam_weapon.set_enemy_grid(grid)
	if s_pen_weapon != null:
		s_pen_weapon.set_enemy_grid(grid)
	if galaxy_ai_drone_weapon != null:
		galaxy_ai_drone_weapon.set_enemy_grid(grid)
	if tech_arsenal != null:
		tech_arsenal.set_enemy_grid(grid)


func refresh_unlocked_weapons() -> void:
	if crowbar_weapon != null:
		crowbar_weapon.attacks_enabled = attacks_enabled
	var s_beam_unlocked: bool = false
	var s_pen_unlocked: bool = false
	var drone_unlocked: bool = false
	if run_state != null:
		s_beam_unlocked = run_state.is_weapon_unlocked("weapon_s_beam")
		if s_beam_unlocked:
			run_state.unlock_weapon("weapon_s_beam")
		s_pen_unlocked = run_state.is_weapon_unlocked("weapon_s_pen")
		if s_pen_unlocked:
			run_state.unlock_weapon("weapon_s_pen")
		drone_unlocked = run_state.is_weapon_unlocked("weapon_galaxy_ai_drone")
		if drone_unlocked:
			run_state.unlock_weapon("weapon_galaxy_ai_drone")
	if s_beam_weapon != null:
		s_beam_weapon.attacks_enabled = attacks_enabled and s_beam_unlocked
	if s_pen_weapon != null:
		s_pen_weapon.attacks_enabled = attacks_enabled and s_pen_unlocked
	if galaxy_ai_drone_weapon != null:
		galaxy_ai_drone_weapon.attacks_enabled = attacks_enabled and drone_unlocked
	if tech_arsenal != null:
		tech_arsenal.set_attacks_enabled(attacks_enabled)
	refresh_visual_loadout()
	_apply_camera_zoom()
	_update_nightography_aura()


func get_active_weapon_ids() -> Array[String]:
	var ids: Array[String] = []
	if crowbar_weapon != null:
		ids.append("weapon_crowbar")
	if s_beam_weapon != null and run_state != null and run_state.is_weapon_unlocked("weapon_s_beam"):
		ids.append("weapon_s_beam")
	if s_pen_weapon != null and run_state != null and run_state.is_weapon_unlocked("weapon_s_pen"):
		ids.append("weapon_s_pen")
	if galaxy_ai_drone_weapon != null and run_state != null and run_state.is_weapon_unlocked("weapon_galaxy_ai_drone"):
		ids.append("weapon_galaxy_ai_drone")
	return ids


func invalidate_stats_cache() -> void:
	_stats_dirty = true
	_apply_camera_zoom()
	_update_nightography_aura()
	refresh_visual_loadout()


func _on_perm_upgrade_unlocked(_upgrade_id: String) -> void:
	_stats_dirty = true
	if run_state != null:
		run_state.sync_permanent_upgrades()
	refresh_unlocked_weapons()
	_update_health_bar()


func _get_stats() -> Dictionary:
	if run_state == null:
		return {}
	var cur_hash: int = run_state.run_upgrade_levels.hash() ^ run_state.temp_modifiers.hash()
	if _stats_dirty or _cached_stats.is_empty() or cur_hash != _stats_hash:
		_cached_stats = run_state.get_computed_stats()
		_stats_hash = cur_hash
		_stats_dirty = false
	return _cached_stats


func setup(p_run_state: RunState, arena_half_size: Vector2) -> void:
	_ensure_weapon_nodes()
	run_state = p_run_state
	_stats_dirty = true
	is_dead = false
	_invuln_timer = 0.0
	_swing_anim_timer = 0.0
	_attack_weapon_visual_override = ""
	_attack_weapon_visual_timer = 0.0
	_titanium_shield_cd = 0.0
	if crowbar_weapon != null:
		crowbar_weapon.setup(self, run_state)
		if not crowbar_weapon.attack_started.is_connected(_on_crowbar_attack_started):
			crowbar_weapon.attack_started.connect(_on_crowbar_attack_started)
	if s_beam_weapon != null:
		s_beam_weapon.setup(self, run_state)
		if not s_beam_weapon.attack_started.is_connected(_on_s_beam_attack_started):
			s_beam_weapon.attack_started.connect(_on_s_beam_attack_started)
	if s_pen_weapon != null:
		s_pen_weapon.setup(self, run_state)
		if not s_pen_weapon.attack_started.is_connected(_on_s_pen_attack_started):
			s_pen_weapon.attack_started.connect(_on_s_pen_attack_started)
	if galaxy_ai_drone_weapon != null:
		galaxy_ai_drone_weapon.setup(self, run_state)
	if tech_arsenal == null:
		tech_arsenal = TechArsenal.new()
		tech_arsenal.name = "TechArsenal"
		add_child(tech_arsenal)
	tech_arsenal.setup(self, run_state)
	refresh_unlocked_weapons()

	if camera != null:
		camera.limit_left = int(-arena_half_size.x)
		camera.limit_right = int(arena_half_size.x)
		camera.limit_top = int(-arena_half_size.y)
		camera.limit_bottom = int(arena_half_size.y)
		_apply_camera_zoom()
	_update_health_bar()


func _update_health_bar() -> void:
	if health_bar_fill == null or run_state == null:
		return
	var ratio: float = clampf(run_state.hp / maxf(run_state.max_hp, 1.0), 0.0, 1.0)
	health_bar_fill.size.x = HEALTH_BAR_MAX_WIDTH * ratio


func _has_perm_upgrade(upgrade_id: String) -> bool:
	if not is_inside_tree():
		return false
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		if cp.has_method("has_permanent_upgrade") and bool(cp.call("has_permanent_upgrade", upgrade_id)):
			return true
		var raw: Variant = cp.get("unlocked_permanent_upgrades")
		if raw is Array and (raw as Array).has(upgrade_id):
			return true
	return false


func _has_story_flag(flag_key: String) -> bool:
	if run_state != null and bool(run_state.get_run_story_flag(flag_key, false)):
		return true
	if not is_inside_tree():
		return false
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		var flags: Variant = cp.get("story_flags")
		if flags is Dictionary and bool((flags as Dictionary).get(flag_key, false)):
			return true
	return false


func get_armor_tier() -> String:
	if not test_armor_tier_override.is_empty():
		return test_armor_tier_override
	var stats: Dictionary = _get_stats()
	if _has_perm_upgrade("perm_s22_armor_combo") or _has_story_flag("sam_lv3_equipped") or int(stats.get("sam_armor_tier", 1)) >= 3:
		return "lv3"
	if _has_perm_upgrade("perm_s10_powershare"):
		return "lv2_full"
	if _has_perm_upgrade("perm_s9_dual_aperture"):
		return "lv2_s9"
	if _has_perm_upgrade("perm_s8_infinity_display"):
		return "lv2_s8"
	if _has_perm_upgrade("perm_s7_dual_pixel"):
		return "lv2_s7"
	if _has_perm_upgrade("perm_s6_curved_display"):
		return "lv2_s6"
	return "lv1"


func get_held_weapon_visual() -> String:
	if _attack_weapon_visual_timer > 0.0 and not _attack_weapon_visual_override.is_empty():
		return _attack_weapon_visual_override
	if run_state != null:
		if run_state.is_weapon_unlocked("weapon_s_pen"):
			return "s_pen"
		if run_state.is_weapon_unlocked("weapon_s_beam"):
			return "s_beam"
		return "crowbar"
	if _has_perm_upgrade("perm_s21_s_pen"):
		return "s_pen"
	if _has_perm_upgrade("perm_s3_s_beam"):
		return "s_beam"
	return "crowbar"


func _resolve_armor_sheet_path(armor_tier: String) -> String:
	var candidates: Array[String] = []
	match armor_tier:
		"lv3":
			candidates = [ARMOR_SHEET_PATHS["lv3"], ARMOR_SHEET_PATHS["lv2_full"], ARMOR_SHEET_PATHS["lv1"], SAM_SHEET_PATH]
		"lv2_full":
			candidates = [ARMOR_SHEET_PATHS["lv2_full"], ARMOR_SHEET_PATHS["lv2_s9"], ARMOR_SHEET_PATHS["lv2_s7"], ARMOR_SHEET_PATHS["lv2_s6"], ARMOR_SHEET_PATHS["lv1"], SAM_SHEET_PATH]
		"lv2_s9":
			candidates = [ARMOR_SHEET_PATHS["lv2_s9"], ARMOR_SHEET_PATHS["lv2_s7"], ARMOR_SHEET_PATHS["lv2_s6"], ARMOR_SHEET_PATHS["lv1"], SAM_SHEET_PATH]
		"lv2_s8", "lv2_s7":
			candidates = [ARMOR_SHEET_PATHS["lv2_s7"], ARMOR_SHEET_PATHS["lv2_s6"], ARMOR_SHEET_PATHS["lv1"], SAM_SHEET_PATH]
		"lv2_s6":
			candidates = [ARMOR_SHEET_PATHS["lv2_s6"], ARMOR_SHEET_PATHS["lv1"], SAM_SHEET_PATH]
		_:
			candidates = [ARMOR_SHEET_PATHS["lv1"], SAM_SHEET_PATH]
	for p: String in candidates:
		if ResourceLoader.exists(p):
			return p
	return SAM_SHEET_PATH


func refresh_visual_loadout() -> void:
	if sprite == null:
		return
	var armor_tier: String = get_armor_tier()
	var held_weapon: String = get_held_weapon_visual()
	var use_legacy_sheet: bool = (armor_tier == "lv1" and held_weapon == "crowbar")
	var target_armor_path: String = SAM_SHEET_PATH if use_legacy_sheet else _resolve_armor_sheet_path(armor_tier)

	if target_armor_path != _loaded_armor_path or sprite.texture == null:
		if ResourceLoader.exists(target_armor_path):
			var tex := load(target_armor_path) as Texture2D
			if tex != null:
				_loaded_armor_path = target_armor_path
				sprite.texture = tex
				sprite.hframes = RUN_FRAME_COUNT
				sprite.vframes = 3
				sprite.frame = clampi(sprite.frame, 0, RUN_FRAME_COUNT * 3 - 1)
				var frame_h: float = float(tex.get_height()) / 3.0
				var target_cell: float = 112.0 if frame_h > 128.0 else 96.0
				var s: float = target_cell / maxf(1.0, frame_h)
				_base_sprite_scale = Vector2(s, s)
				_base_sprite_offset = Vector2(0.0, -26.0 / s)
				if not _squash_active:
					sprite.scale = _base_sprite_scale
					sprite.offset = _base_sprite_offset
				sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if frame_h > 128.0 else CanvasItem.TEXTURE_FILTER_NEAREST
				sprite.visible = true
				fallback_visual.visible = false
				_has_sprite_sheet = true
				if _hit_flash_material != null:
					_hit_flash_material.set_shader_parameter("outline_width", 0.0)
					sprite.material = _hit_flash_material

	if weapon_visual_sprite != null:
		if not _has_sprite_sheet or target_armor_path == SAM_SHEET_PATH:
			weapon_visual_sprite.visible = false
			_loaded_weapon_path = ""
		else:
			var w_path: String = str(HELD_WEAPON_SHEET_PATHS.get(held_weapon, HELD_WEAPON_SHEET_PATHS["crowbar"]))
			if ResourceLoader.exists(w_path):
				if w_path != _loaded_weapon_path or weapon_visual_sprite.texture == null:
					var w_tex := load(w_path) as Texture2D
					if w_tex != null:
						_loaded_weapon_path = w_path
						weapon_visual_sprite.texture = w_tex
						weapon_visual_sprite.hframes = RUN_FRAME_COUNT
						weapon_visual_sprite.vframes = 3
						weapon_visual_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if float(w_tex.get_height()) / 3.0 > 128.0 else CanvasItem.TEXTURE_FILTER_NEAREST
				weapon_visual_sprite.visible = weapon_visual_sprite.texture != null
				_sync_weapon_visual_sprite()
			else:
				weapon_visual_sprite.visible = false
				_loaded_weapon_path = ""


func _sync_weapon_visual_sprite() -> void:
	if weapon_visual_sprite == null or sprite == null:
		return
	if not weapon_visual_sprite.visible:
		return
	weapon_visual_sprite.frame = sprite.frame
	weapon_visual_sprite.flip_h = sprite.flip_h
	weapon_visual_sprite.offset = sprite.offset
	weapon_visual_sprite.scale = sprite.scale
	weapon_visual_sprite.position = sprite.position


func _setup_visuals() -> void:
	if ResourceLoader.exists(HIT_FLASH_SHADER_PATH):
		var sh := load(HIT_FLASH_SHADER_PATH) as Shader
		if sh != null:
			_hit_flash_material = ShaderMaterial.new()
			_hit_flash_material.shader = sh
			_hit_flash_material.set_shader_parameter("flash_amount", 0.0)
			_hit_flash_material.set_shader_parameter("outline_width", 0.0)
			_hit_flash_material.set_shader_parameter("outline_color", Color(0.031, 0.027, 0.078, 0.0))

	if ResourceLoader.exists(SAM_SHEET_PATH):
		refresh_visual_loadout()
		if _has_sprite_sheet:
			return

	sprite.visible = false
	if weapon_visual_sprite != null:
		weapon_visual_sprite.visible = false
	fallback_visual.visible = true
	_has_sprite_sheet = false
	_build_fallback_silhouette()


func _build_fallback_silhouette() -> void:
	for child: Node in fallback_visual.get_children():
		child.queue_free()

	# Shadow
	var shadow := Polygon2D.new()
	shadow.polygon = _make_ellipse_pts(13.0, 6.0, 12)
	shadow.position = Vector2(0.0, 13.0)
	shadow.color = Color(0.0, 0.0, 0.0, 0.45)
	fallback_visual.add_child(shadow)

	# Flowing hair silhouette (indigo-violet accent)
	var hair := Polygon2D.new()
	hair.name = "Hair"
	hair.polygon = PackedVector2Array([
		Vector2(-10, -14), Vector2(6, -15), Vector2(10, -6),
		Vector2(-4, 6), Vector2(-14, 4), Vector2(-13, -7)
	])
	hair.color = Color(0.24, 0.22, 0.48, 1.0)
	fallback_visual.add_child(hair)

	# Tactical cyborg body (white-blue armor)
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-7, -8), Vector2(7, -8), Vector2(9, 10), Vector2(-9, 10)
	])
	body.color = Color(0.92, 0.96, 1.0, 1.0)
	fallback_visual.add_child(body)

	# Blue chest visor stripe
	var stripe := Polygon2D.new()
	stripe.polygon = PackedVector2Array([
		Vector2(-6, -3), Vector2(6, -3), Vector2(5, 3), Vector2(-5, 3)
	])
	stripe.color = Color(0.18, 0.62, 1.0, 1.0)
	fallback_visual.add_child(stripe)

	# Head
	var head := Polygon2D.new()
	head.polygon = _make_ellipse_pts(7.5, 7.5, 12)
	head.position = Vector2(0.0, -13.0)
	head.color = Color(0.96, 0.94, 0.92, 1.0)
	fallback_visual.add_child(head)

	# Visor eye accent
	var visor := Polygon2D.new()
	visor.polygon = PackedVector2Array([
		Vector2(-4, -15), Vector2(5, -15), Vector2(5, -12), Vector2(-4, -12)
	])
	visor.color = Color(0.22, 0.88, 1.0, 1.0)
	fallback_visual.add_child(visor)


func _make_ellipse_pts(rx: float, ry: float, count: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in range(count):
		var ang: float = TAU * float(i) / float(count)
		pts.append(Vector2(cos(ang) * rx, sin(ang) * ry))
	return pts


func set_touch_move_input(dir: Vector2) -> void:
	if is_nan(dir.x) or is_nan(dir.y) or not is_finite(dir.x) or not is_finite(dir.y):
		_touch_move_input = Vector2.ZERO
		return
	_touch_move_input = dir.limit_length(1.0)


func _is_modal_blocking() -> bool:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		return true
	var p: Node = get_parent()
	while p != null:
		var am: Variant = p.get("_active_modal")
		if am is String and not (am as String).is_empty():
			return true
		p = p.get_parent()
	return false


func _process(delta: float) -> void:
	if is_dead or run_state == null:
		return
	_update_camera_shake(delta)
	_update_squash_anim(delta)
	_sync_weapon_visual_sprite()
	if not _dust_puffs.is_empty():
		_update_footstep_dust(delta)


func _update_squash_anim(delta: float) -> void:
	if not _squash_active or sprite == null:
		return
	_squash_elapsed += delta
	var t: float = clampf(_squash_elapsed / maxf(0.001, _squash_duration), 0.0, 1.0)
	var ease_quad: float = 1.0 - (1.0 - t) * (1.0 - t)
	if _squash_mode == 2:
		var tm1: float = t - 1.0
		var c1: float = 1.70158
		var ease_back: float = 1.0 + (c1 + 1.0) * tm1 * tm1 * tm1 + c1 * tm1 * tm1
		sprite.scale = _squash_start_scale.lerp(_squash_target_scale, ease_back)
	else:
		sprite.scale = _squash_start_scale.lerp(_squash_target_scale, ease_quad)
	sprite.offset = _squash_start_offset.lerp(_squash_target_offset, ease_quad)
	if t >= 1.0:
		sprite.scale = _squash_target_scale
		sprite.offset = _squash_target_offset
		_squash_active = false


func _physics_process(delta: float) -> void:
	if is_dead or run_state == null:
		return

	if _is_modal_blocking():
		return

	if _titanium_shield_cd > 0.0:
		_titanium_shield_cd = maxf(0.0, _titanium_shield_cd - delta)

	if _attack_weapon_visual_timer > 0.0:
		_attack_weapon_visual_timer = maxf(0.0, _attack_weapon_visual_timer - delta)
		if _attack_weapon_visual_timer <= 0.0 and not _attack_weapon_visual_override.is_empty():
			_attack_weapon_visual_override = ""
			refresh_visual_loadout()

	var stats: Dictionary = _get_stats()
	var move_input: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move_input.length_squared() < 0.001 and _touch_move_input.length_squared() > 0.001:
		move_input = _touch_move_input
	if move_input.length_squared() > 0.001:
		move_input = move_input.normalized()
		facing_dir = move_input

	velocity = move_input * float(stats["move_speed"])
	move_and_slide()

	_magnetize_nearby_xp_gems(stats)

	_update_animation(delta, move_input)
	_update_regen(delta, stats)
	_update_health_bar()

	if _invuln_timer > 0.0:
		_invuln_timer -= delta


func _magnetize_nearby_xp_gems(stats: Dictionary) -> void:
	if _gem_grid == null:
		return
	var pickup_r: float = float(stats["pickup_radius"])
	_gem_grid.query_radius_into(global_position, pickup_r, _gem_query_buf)
	for gem_item: Variant in _gem_query_buf:
		if gem_item is XpGem:
			var gem := gem_item as XpGem
			if not is_instance_valid(gem) or gem.is_collected() or gem.is_magnetized():
				continue
			gem.start_magnet()


func _spawn_titanium_hex_ring() -> void:
	if not is_inside_tree():
		return
	var ring := Line2D.new()
	ring.width = 4.5
	ring.default_color = Color(1.0, 0.86, 0.34, 0.96)
	ring.closed = true
	var pts := PackedVector2Array()
	for i: int in range(6):
		var ang: float = TAU * float(i) / 6.0
		pts.append(Vector2(cos(ang), sin(ang)) * 42.0)
	ring.points = pts
	ring.scale = Vector2(0.4, 0.4)
	add_child(ring)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(1.35, 1.35), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.30)
	tw.chain().tween_callback(ring.queue_free)


func set_nightography_active(enabled: bool) -> void:
	_nightography_override = enabled
	_update_nightography_aura()


func _update_nightography_aura() -> void:
	var stats: Dictionary = _get_stats()
	var active: bool = _nightography_override or float(stats.get("night_vision", 0.0)) > 0.0
	var pt := get_node_or_null("NeoPointLight") as PointLight2D
	if pt != null:
		pt.energy = 0.0
		pt.visible = false
		pt.texture_scale = ((340.0 * 2.0) / 128.0) if active else ((175.0 * 2.0) / 128.0)


func get_defense_skill_states() -> Dictionary:
	var stats: Dictionary = _get_stats()
	return {
		"titanium_unlocked": float(stats.get("titanium_shield", 0.0)) > 0.0,
		"titanium_cd": _titanium_shield_cd,
		"titanium_max_cd": TITANIUM_SHIELD_COOLDOWN_SEC,
		"night_vision": _nightography_override or float(stats.get("night_vision", 0.0)) > 0.0
	}


func _trigger_attack_animation(aim_dir: Vector2, weapon_visual_id: String) -> void:
	_attack_weapon_visual_override = weapon_visual_id
	_attack_weapon_visual_timer = SWING_ANIM_DURATION
	refresh_visual_loadout()
	_swing_anim_timer = SWING_ANIM_DURATION
	_swing_impact_triggered = false
	_anim_timer = 0.0
	_anim_frame = 0
	if absf(aim_dir.x) > 0.05:
		var aim_left: bool = aim_dir.x < -0.05
		if _has_sprite_sheet:
			sprite.flip_h = aim_left
		else:
			fallback_visual.scale.x = -1.0 if aim_left else 1.0
	# Phase 1 (Overhead Hoist Anticipation): tall vertical stretch + slight rise while lifting weapon high
	if _has_sprite_sheet and sprite != null:
		var inv_s: float = 1.0 / maxf(0.05, _base_sprite_scale.y)
		sprite.scale = _base_sprite_scale
		sprite.offset = _base_sprite_offset
		_squash_mode = 1
		_squash_elapsed = 0.0
		_squash_duration = 0.11
		_squash_start_scale = _base_sprite_scale
		_squash_target_scale = Vector2(_base_sprite_scale.x * 0.90, _base_sprite_scale.y * 1.14)
		_squash_start_offset = _base_sprite_offset
		_squash_target_offset = _base_sprite_offset + Vector2(0.0, -3.5 * inv_s)
		_squash_active = true
	_sync_weapon_visual_sprite()


func _on_crowbar_attack_started(aim_dir: Vector2) -> void:
	_trigger_attack_animation(aim_dir, "crowbar")


func _trigger_heavy_slam_impact_fx() -> void:
	if _swing_impact_triggered:
		return
	_swing_impact_triggered = true
	var facing_sign: float = -1.0 if (sprite != null and sprite.flip_h) else 1.0
	# Phase 2 (Heavy Ground Slam Impact): deep arcade squash + forward lunge + rebound spring
	if _has_sprite_sheet and sprite != null:
		var inv_s: float = 1.0 / maxf(0.05, _base_sprite_scale.y)
		_squash_start_scale = Vector2(_base_sprite_scale.x * 1.24, _base_sprite_scale.y * 0.78)
		_squash_start_offset = _base_sprite_offset + Vector2(facing_sign * 4.5 * inv_s, 3.0 * inv_s)
		sprite.scale = _squash_start_scale
		sprite.offset = _squash_start_offset
		_squash_mode = 2
		_squash_elapsed = 0.0
		_squash_duration = 0.16
		_squash_target_scale = _base_sprite_scale
		_squash_target_offset = _base_sprite_offset
		_squash_active = true
	_sync_weapon_visual_sprite()
	_spawn_slam_impact_burst(facing_sign)


func _on_s_beam_attack_started(aim_dir: Vector2) -> void:
	if _swing_anim_timer <= 0.05:
		_trigger_attack_animation(aim_dir, "s_beam")


func _on_s_pen_attack_started(aim_dir: Vector2) -> void:
	if _swing_anim_timer <= 0.05:
		_trigger_attack_animation(aim_dir, "s_pen")


func _update_animation(delta: float, move_input: Vector2) -> void:
	var is_moving: bool = move_input.length_squared() > 0.01
	var flip_left: bool = facing_dir.x < -0.05
	if is_moving:
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = 0.14
			_spawn_footstep_dust()
	else:
		_dust_timer = 0.0

	if _has_sprite_sheet:
		if _swing_anim_timer > 0.0:
			_swing_anim_timer = maxf(0.0, _swing_anim_timer - delta)
			_anim_timer += delta
			var step_dur: float = SWING_FRAME_DURATIONS[clampi(_anim_frame, 0, SWING_FRAME_DURATIONS.size() - 1)]
			while _anim_timer >= step_dur and _anim_frame < SWING_FRAME_COUNT - 1:
				_anim_timer -= step_dur
				_anim_frame += 1
				if _anim_frame == SWING_IMPACT_FRAME:
					_trigger_heavy_slam_impact_fx()
				step_dur = SWING_FRAME_DURATIONS[clampi(_anim_frame, 0, SWING_FRAME_DURATIONS.size() - 1)]
			sprite.frame = IDLE_FRAME_COUNT + RUN_FRAME_COUNT + _anim_frame
		elif is_moving:
			sprite.flip_h = flip_left
			_anim_timer += delta
			if _anim_timer >= 0.065:
				_anim_timer -= 0.065
				_anim_frame = (_anim_frame + 1) % RUN_FRAME_COUNT
			sprite.frame = IDLE_FRAME_COUNT + _anim_frame
		else:
			sprite.flip_h = flip_left
			_anim_timer += delta
			if _anim_timer >= 0.13:
				_anim_timer -= 0.13
				_anim_frame = (_anim_frame + 1) % IDLE_FRAME_COUNT
			sprite.frame = _anim_frame
	else:
		if _swing_anim_timer > 0.0:
			_swing_anim_timer = maxf(0.0, _swing_anim_timer - delta)
		else:
			fallback_visual.scale.x = -1.0 if flip_left else 1.0
		if is_moving:
			_anim_timer += delta * 12.0
			fallback_visual.position.y = sin(_anim_timer) * 2.2
		else:
			fallback_visual.position.y = lerpf(fallback_visual.position.y, 0.0, 0.2)
	_sync_weapon_visual_sprite()


func _spawn_footstep_dust() -> void:
	if not is_inside_tree():
		return
	if _dust_layer == null:
		_dust_layer = Node2D.new()
		_dust_layer.name = "SamFootstepDust"
		_dust_layer.top_level = true
		_dust_layer.z_index = -1
		_dust_layer.draw.connect(_draw_footstep_dust)
		add_child(_dust_layer)
	if _dust_puffs.size() >= 12:
		_dust_puffs.pop_front()
	_dust_puffs.append({
		"pos": global_position + Vector2(randf_range(-6.0, 6.0), 16.0),
		"ttl": 0.22,
		"max_ttl": 0.22
	})
	_dust_layer.queue_redraw()


func _spawn_slam_impact_burst(facing_sign: float) -> void:
	if not is_inside_tree():
		return
	if _dust_layer == null:
		_dust_layer = Node2D.new()
		_dust_layer.name = "SamFootstepDust"
		_dust_layer.top_level = true
		_dust_layer.z_index = 1
		_dust_layer.draw.connect(_draw_footstep_dust)
		add_child(_dust_layer)
	var impact_origin: Vector2 = global_position + Vector2(facing_sign * 26.0, 14.0)
	for i: int in range(8):
		var spread_x: float = randf_range(-24.0, 24.0) + facing_sign * randf_range(4.0, 16.0)
		var col: Color = Color(0.32, 0.98, 1.0, 0.95) if (i % 2 == 0) else Color(1.0, 0.92, 0.52, 0.92)
		if _dust_puffs.size() >= 24:
			_dust_puffs.pop_front()
		_dust_puffs.append({
			"pos": impact_origin + Vector2(spread_x * 0.45, randf_range(-3.0, 3.0)),
			"vel": Vector2(spread_x * 6.5, randf_range(-95.0, -35.0)),
			"color": col,
			"size": randf_range(2.2, 3.4),
			"ttl": 0.18,
			"max_ttl": 0.18
		})
	_dust_layer.queue_redraw()


func _update_footstep_dust(delta: float) -> void:
	if _dust_puffs.is_empty():
		return
	var write_idx: int = 0
	for i: int in range(_dust_puffs.size()):
		var p: Dictionary = _dust_puffs[i]
		var t: float = float(p["ttl"]) - delta
		if t > 0.0:
			p["ttl"] = t
			var v: Vector2 = p.get("vel", Vector2(0.0, -26.0)) as Vector2
			p["pos"] = (p["pos"] as Vector2) + v * delta
			_dust_puffs[write_idx] = p
			write_idx += 1
	if write_idx < _dust_puffs.size():
		_dust_puffs.resize(write_idx)
	if _dust_layer != null:
		_dust_layer.queue_redraw()


func _draw_footstep_dust() -> void:
	if _dust_layer == null:
		return
	for p: Dictionary in _dust_puffs:
		var ratio: float = clampf(float(p["ttl"]) / maxf(0.01, float(p["max_ttl"])), 0.0, 1.0)
		var pos: Vector2 = p["pos"] as Vector2
		if p.has("color"):
			var c: Color = p["color"] as Color
			var s: float = float(p.get("size", 2.8)) * lerpf(0.45, 1.15, ratio)
			var pts := PackedVector2Array([
				pos + Vector2(0.0, -s * 1.4),
				pos + Vector2(s * 0.85, 0.0),
				pos + Vector2(0.0, s * 1.4),
				pos + Vector2(-s * 0.85, 0.0)
			])
			_dust_layer.draw_colored_polygon(pts, Color(c.r, c.g, c.b, c.a * ratio))
			_dust_layer.draw_circle(pos, maxf(0.8, s * 0.4), Color(1.0, 1.0, 1.0, 0.85 * ratio))
		else:
			var rx: float = lerpf(5.0, 3.0, ratio)
			var ry: float = lerpf(3.2, 2.0, ratio)
			_dust_layer.draw_rect(Rect2(pos.x - rx, pos.y - ry, rx * 2.0, ry * 2.0), Color(0.76, 0.84, 0.94, 0.42 * ratio))


func _update_regen(delta: float, stats: Dictionary) -> void:
	var regen: float = float(stats.get("hp_regen", 0.0))
	if regen <= 0.0 or run_state.hp >= run_state.max_hp:
		return
	_regen_accum += regen * delta
	if _regen_accum >= 0.5:
		var heal_amt: float = _regen_accum
		_regen_accum = 0.0
		var before_hp: float = run_state.hp
		run_state.hp = minf(run_state.max_hp, run_state.hp + heal_amt)
		run_state.record_soul_eater_heal(run_state.hp - before_hp)
		healed.emit(run_state.hp, run_state.max_hp)


func _update_camera_shake(delta: float) -> void:
	if camera == null:
		return
	if _shake_intensity > 0.05:
		camera.offset = Vector2(
			randf_range(-_shake_intensity, _shake_intensity),
			randf_range(-_shake_intensity, _shake_intensity)
		)
		_shake_intensity = lerpf(_shake_intensity, 0.0, minf(1.0, delta * 14.0))
	else:
		_shake_intensity = 0.0
		camera.offset = Vector2.ZERO


func _apply_camera_zoom() -> void:
	if camera == null or run_state == null:
		return
	var stats: Dictionary = _get_stats()
	var zoom_out: float = float(stats.get("camera_zoom_out", 0.0))
	var base_zoom: float = maxf(0.65, 1.0 - zoom_out)
	camera.zoom = Vector2(base_zoom, base_zoom)


func add_shake(intensity: float) -> void:
	if _cached_reduce_shake:
		return
	_shake_intensity = maxf(_shake_intensity, intensity)


func _get_setting_bool(key: String, default_val: bool = false) -> bool:
	if not is_inside_tree():
		return default_val
	var cp: Node = get_node_or_null("/root/CampaignProgress")
	if cp != null:
		var cp_settings: Variant = cp.get("settings")
		if cp_settings is Dictionary:
			var raw: Variant = (cp_settings as Dictionary).get(key, default_val)
			if typeof(raw) == TYPE_BOOL:
				return raw as bool
	return default_val


func get_facing_direction() -> Vector2:
	return facing_dir


func get_pickup_radius() -> float:
	if run_state == null:
		return 72.0
	var stats: Dictionary = _get_stats()
	return float(stats["pickup_radius"])


func take_damage(amount: float, _from_pos: Vector2 = Vector2.ZERO, is_boss_attack: bool = false) -> void:
	if is_dead or _invuln_timer > 0.0 or run_state == null or is_nan(amount) or not is_finite(amount) or amount <= 0.0:
		return

	var stats: Dictionary = _get_stats()

	var effective_amount: float = amount
	if is_boss_attack and float(stats.get("titanium_shield", 0.0)) > 0.0 and _titanium_shield_cd <= 0.0:
		_titanium_shield_cd = TITANIUM_SHIELD_COOLDOWN_SEC
		effective_amount *= 0.50
		_spawn_titanium_hex_ring()
		_play_sfx_safe("parry_deflect")

	var armor: float = float(stats.get("armor", 0.0))
	var final_damage: float = maxf(1.0, effective_amount - armor)

	_invuln_timer = 0.55 + float(stats.get("invuln_bonus_sec", 0.0))
	run_state.hp = maxf(0.0, run_state.hp - final_damage)
	damaged.emit(run_state.hp, run_state.max_hp, final_damage)

	add_shake(5.5)
	_trigger_hit_flash()
	_play_sfx_safe("player_hurt")

	var ret_pct: float = float(stats.get("retaliation_pct", 0.0))
	if ret_pct > 0.0:
		_trigger_retaliation_shockwave(stats, armor, ret_pct)
	if run_state.is_evolved("ult_ricochet_beam") and tech_arsenal != null and tech_arsenal.has_method("fire_no_future_retaliation"):
		tech_arsenal.call("fire_no_future_retaliation", stats)

	if run_state.hp <= 0.0:
		if run_state.get_remaining_revivals() > 0:
			_trigger_revival(stats)
		else:
			is_dead = true
			velocity = Vector2.ZERO
			died.emit()


func _get_retaliation_candidates(radius: float) -> Array:
	if _enemy_grid != null:
		return _enemy_grid.query_radius(global_position, radius + 36.0)
	var tree: SceneTree = get_tree()
	return tree.get_nodes_in_group("enemies") if tree != null else []


func _trigger_retaliation_shockwave(stats: Dictionary, armor: float, ret_pct: float) -> void:
	var radius: float = 110.0 * float(stats.get("range_multiplier", 1.0))
	var dmg: float = (16.0 + armor * 8.0) * ret_pct * float(stats.get("damage_multiplier", 1.0))
	for node_var: Variant in _get_retaliation_candidates(radius):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not is_instance_valid(enemy) or enemy.is_in_group("breakables"):
			continue
		var target_r: float = 14.0
		if enemy is EnemyBase:
			var eb := enemy as EnemyBase
			if not eb.is_alive():
				continue
			target_r = eb.collision_radius
		elif enemy.has_method("is_alive") and not bool(enemy.call("is_alive")):
			continue
		else:
			var rv: Variant = enemy.get("collision_radius")
			if rv != null:
				target_r = float(rv)
		var to_e: Vector2 = enemy.global_position - global_position
		var max_r: float = radius + target_r
		if to_e.length_squared() <= max_r * max_r:
			var kb_dir: Vector2 = to_e.normalized() if to_e.length_squared() > 1.0 else Vector2.RIGHT
			if enemy is EnemyBase:
				(enemy as EnemyBase).take_damage(dmg, kb_dir * 160.0)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", dmg, kb_dir * 160.0)
			run_state.damage_dealt += dmg
	_spawn_shockwave_ring(radius, Color(0.32, 0.92, 1.0, 0.85))


func _trigger_revival(stats: Dictionary) -> void:
	run_state.revivals_used += 1
	run_state.hp = maxf(1.0, run_state.max_hp * 0.50)
	is_dead = false
	_invuln_timer = maxf(2.0, 2.0 + float(stats.get("invuln_bonus_sec", 0.0)))
	_update_health_bar()
	healed.emit(run_state.hp, run_state.max_hp)
	revived.emit(run_state.hp, run_state.max_hp)

	var blast_radius: float = 220.0
	var blast_dmg: float = 30.0
	for node_var: Variant in _get_retaliation_candidates(blast_radius):
		if not (node_var is Node2D):
			continue
		var enemy := node_var as Node2D
		if not is_instance_valid(enemy) or enemy.is_in_group("breakables"):
			continue
		if enemy is EnemyBase:
			if not (enemy as EnemyBase).is_alive():
				continue
		elif enemy.has_method("is_alive") and not bool(enemy.call("is_alive")):
			continue
		var to_e: Vector2 = enemy.global_position - global_position
		if to_e.length_squared() <= blast_radius * blast_radius:
			var kb_dir: Vector2 = to_e.normalized() if to_e.length_squared() > 1.0 else Vector2.RIGHT
			if enemy is EnemyBase:
				(enemy as EnemyBase).take_damage(blast_dmg, kb_dir * 420.0)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", blast_dmg, kb_dir * 420.0)
			run_state.damage_dealt += blast_dmg
	_spawn_shockwave_ring(blast_radius, Color(1.0, 0.85, 0.32, 0.95))
	add_shake(7.0)
	_play_sfx_safe("level_up")


func _spawn_shockwave_ring(radius: float, color: Color) -> void:
	if not is_inside_tree():
		return
	var ring := Line2D.new()
	ring.width = 4.0
	ring.default_color = color
	ring.closed = true
	var pts := PackedVector2Array()
	for i: int in range(24):
		var ang: float = TAU * float(i) / 24.0
		pts.append(Vector2(cos(ang), sin(ang)) * radius)
	ring.points = pts
	ring.scale = Vector2(0.25, 0.25)
	add_child(ring)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.26)
	tw.chain().tween_callback(ring.queue_free)


func _trigger_hit_flash() -> void:
	if _cached_reduce_flash:
		return
	if _has_sprite_sheet and _hit_flash_material != null:
		_hit_flash_material.set_shader_parameter("flash_amount", 1.0)
		var tw := create_tween()
		tw.tween_method(
			func(v: float) -> void: _hit_flash_material.set_shader_parameter("flash_amount", v),
			1.0, 0.0, 0.16
		)
	else:
		var target_node: CanvasItem = sprite if _has_sprite_sheet else fallback_visual
		target_node.modulate = Color(1.8, 0.45, 0.45, 1.0)
		var tw := create_tween()
		tw.tween_property(target_node, "modulate", Color.WHITE, 0.18)


func _play_sfx_safe(sfx_name: String) -> void:
	if not is_inside_tree():
		return
	var audio_node: Node = get_node_or_null("/root/AudioManager")
	if audio_node != null and audio_node.has_method("play_sfx"):
		audio_node.call("play_sfx", sfx_name)
