class_name S5TrafficVehicle
extends Area2D

## Active one-way traffic vehicle hazard on S5 Cầu Rồng.
## Collision layer 5 (16: EnemyAttack), mask 2 (Player).
## Joins "combat_hazards" and "bridge_vehicles" (NEVER "enemy_projectiles")
## so MissionControllerBase.clear_all_combat_hazards() removes it cleanly.

const HIT_COOLDOWN_SEC: float = 0.55
const MOTO_TEX_PATH: String = "res://assets/sprites/dn_s5_moto.png"
const CAR_TEX_PATH: String = "res://assets/sprites/dn_s5_car.png"
const BUS_TEX_PATH: String = "res://assets/sprites/dn_s5_bus.png"

var lane: int = 0 # 0 = left lane (downward +Y), 1 = right lane (upward -Y)
var vehicle_kind: String = "car" # "moto" | "car" | "bus"
var direction: Vector2 = Vector2.DOWN
var speed: float = 410.0
var velocity: Vector2 = Vector2(0.0, 410.0)
var damage: float = 18.0
var exit_y: float = 1420.0
var body_size: Vector2 = Vector2(38.0, 72.0)

var _body_color: Color = Color(0.14, 0.72, 0.44, 1.0)
var _accent_color: Color = Color(0.82, 0.94, 0.98, 1.0)
var _hit_cd: float = 0.0
var _collision_shape: CollisionShape2D = null
var _sprite: Sprite2D = null
var _headlight_root: Node2D = null
static var _beam_tex: GradientTexture2D = null
static var _beam_mat: CanvasItemMaterial = null


func _ready() -> void:
	collision_layer = 16
	collision_mask = 2
	monitoring = true
	monitorable = false
	z_index = 1
	add_to_group("combat_hazards")
	add_to_group("bridge_vehicles")
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func setup(
	p_lane: int,
	p_kind: String,
	p_pos: Vector2,
	p_dir: Vector2,
	p_exit_y: float,
	p_damage_mult: float = 1.0
) -> void:
	lane = p_lane
	vehicle_kind = p_kind if p_kind in ["moto", "car", "bus"] else "car"
	global_position = p_pos
	direction = Vector2.DOWN if p_dir.y >= 0.0 else Vector2.UP
	exit_y = p_exit_y
	_hit_cd = 0.0

	match vehicle_kind:
		"moto":
			body_size = Vector2(34.0, 66.0)
			speed = 480.0
			damage = 12.0 * maxf(0.5, p_damage_mult)
			_body_color = Color(0.88, 0.24, 0.26, 1.0)
			_accent_color = Color(0.95, 0.86, 0.34, 1.0)
		"bus":
			body_size = Vector2(64.0, 178.0)
			speed = 340.0
			damage = 24.0 * maxf(0.5, p_damage_mult)
			_body_color = Color(0.92, 0.78, 0.44, 1.0)
			_accent_color = Color(0.86, 0.42, 0.16, 1.0)
		_:
			body_size = Vector2(50.0, 108.0)
			speed = 410.0
			damage = 18.0 * maxf(0.5, p_damage_mult)
			# Emerald green taxi or cobalt sedan
			if p_lane == 1:
				_body_color = Color(0.14, 0.72, 0.42, 1.0)
			else:
				_body_color = Color(0.24, 0.48, 0.86, 1.0)
			_accent_color = Color(0.76, 0.90, 0.98, 1.0)

	velocity = direction * speed
	_ensure_collision_shape()
	_ensure_sprite()
	_ensure_headlight_glows()
	queue_redraw()


func _ensure_sprite() -> void:
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "VehicleSprite"
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(_sprite)
	var tex_path: String = CAR_TEX_PATH
	var target_h: float = 132.0
	match vehicle_kind:
		"moto":
			tex_path = MOTO_TEX_PATH
			target_h = 86.0
		"bus":
			tex_path = BUS_TEX_PATH
			target_h = 208.0
		_:
			tex_path = CAR_TEX_PATH
			target_h = 132.0
	if ResourceLoader.exists(tex_path):
		var tex := load(tex_path) as Texture2D
		if tex != null:
			_sprite.texture = tex
			var sf: float = target_h / maxf(16.0, float(tex.get_height()))
			_sprite.scale = Vector2(sf, sf)
			_sprite.flip_v = direction.y > 0.0
			_sprite.modulate = Color(0.82, 0.92, 1.0, 1.0) if (vehicle_kind == "car" and lane == 0) else Color.WHITE
			_sprite.visible = true
			return
	_sprite.visible = false


func _ensure_headlight_glows() -> void:
	if _beam_tex == null:
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		g.set_offset(0, 0.0)
		g.set_color(0, Color(1.0, 0.96, 0.72, 0.58))
		g.add_point(0.38, Color(1.0, 0.86, 0.38, 0.24))
		g.set_offset(g.get_point_count() - 1, 1.0)
		g.set_color(g.get_point_count() - 1, Color(1.0, 0.78, 0.22, 0.0))
		_beam_tex = GradientTexture2D.new()
		_beam_tex.gradient = g
		_beam_tex.fill = GradientTexture2D.FILL_RADIAL
		_beam_tex.fill_from = Vector2(0.5, 0.5)
		_beam_tex.fill_to = Vector2(0.5, 0.0)
		_beam_tex.width = 96
		_beam_tex.height = 96
	if _beam_mat == null:
		_beam_mat = CanvasItemMaterial.new()
		_beam_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if _headlight_root != null and is_instance_valid(_headlight_root):
		_headlight_root.queue_free()
	_headlight_root = Node2D.new()
	_headlight_root.name = "HeadlightGlows"
	_headlight_root.z_index = -1
	add_child(_headlight_root)
	var hw: float = body_size.x * 0.5
	var hh: float = body_size.y * 0.5
	var forward_sign: float = 1.0 if direction.y >= 0.0 else -1.0
	var beam_y: float = (hh + 28.0) * forward_sign
	var xs: Array[float] = []
	if vehicle_kind == "moto":
		xs.append(0.0)
	else:
		xs.append(-hw * 0.48)
		xs.append(hw * 0.48)
	for bx: float in xs:
		var glow := Sprite2D.new()
		glow.texture = _beam_tex
		glow.material = _beam_mat
		glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		glow.position = Vector2(bx, beam_y)
		var sx: float = 0.42 if vehicle_kind == "moto" else 0.56
		var sy: float = 0.85 if vehicle_kind == "moto" else 1.15
		glow.scale = Vector2(sx, sy)
		_headlight_root.add_child(glow)


func _ensure_collision_shape() -> void:
	if _collision_shape == null:
		_collision_shape = CollisionShape2D.new()
		_collision_shape.name = "CollisionShape2D"
		add_child(_collision_shape)
	var rect := RectangleShape2D.new()
	rect.size = body_size
	_collision_shape.shape = rect


func _physics_process(delta: float) -> void:
	if _hit_cd > 0.0:
		_hit_cd = maxf(0.0, _hit_cd - delta)

	velocity = direction * speed
	global_position += velocity * delta

	if _hit_cd <= 0.0:
		for body: Node2D in get_overlapping_bodies():
			if _try_damage_player(body):
				break

	if direction.y > 0.0 and global_position.y > exit_y:
		queue_free()
	elif direction.y < 0.0 and global_position.y < exit_y:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _hit_cd > 0.0:
		return
	_try_damage_player(body)


func _try_damage_player(body: Node2D) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return false
	_hit_cd = HIT_COOLDOWN_SEC
	body.call("take_damage", damage, global_position)
	if body.has_method("add_shake"):
		body.call("add_shake", 4.5)
	return true


func _draw() -> void:
	var hw: float = body_size.x * 0.5
	var hh: float = body_size.y * 0.5
	var forward_sign: float = 1.0 if direction.y >= 0.0 else -1.0

	# Soft grounded shadow (additive radial headlight glows render via _headlight_root!)
	draw_rect(Rect2(-hw * 0.86 + 3.0, -hh * 0.88 + 4.0, body_size.x * 0.86, body_size.y * 0.88), Color(0.02, 0.03, 0.08, 0.34))

	if _sprite != null and _sprite.visible:
		return

	# Wheels
	var wheel_col := Color(0.08, 0.09, 0.11, 1.0)
	if vehicle_kind == "moto":
		draw_rect(Rect2(-3.5, -hh - 2.0, 7.0, 10.0), wheel_col)
		draw_rect(Rect2(-3.5, hh - 8.0, 7.0, 10.0), wheel_col)
	else:
		var wy_top: float = -hh + 10.0
		var wy_bot: float = hh - 22.0
		draw_rect(Rect2(-hw - 2.5, wy_top, 4.0, 12.0), wheel_col)
		draw_rect(Rect2(hw - 1.5, wy_top, 4.0, 12.0), wheel_col)
		draw_rect(Rect2(-hw - 2.5, wy_bot, 4.0, 12.0), wheel_col)
		draw_rect(Rect2(hw - 1.5, wy_bot, 4.0, 12.0), wheel_col)

	# Main chassis
	draw_rect(Rect2(-hw, -hh, body_size.x, body_size.y), _body_color)
	draw_rect(Rect2(-hw, -hh, body_size.x, body_size.y), Color(0.08, 0.10, 0.14, 0.85), false, 1.5)

	if vehicle_kind == "moto":
		# Scooter seat, handlebars, and rider helmet
		draw_rect(Rect2(-hw + 4.0, -hh + 6.0, body_size.x - 8.0, body_size.y - 12.0), _body_color.darkened(0.2))
		var bar_y: float = (hh - 10.0) * forward_sign
		draw_line(Vector2(-hw - 2.0, bar_y), Vector2(hw + 2.0, bar_y), Color(0.84, 0.88, 0.92, 1.0), 2.5)
		draw_circle(Vector2(0.0, -2.0 * forward_sign), 6.5, _accent_color)
	elif vehicle_kind == "bus":
		# Roof stripe, AC pods, wide front windshield
		draw_rect(Rect2(-hw + 4.0, -hh + 6.0, body_size.x - 8.0, body_size.y - 12.0), _body_color.lightened(0.08))
		draw_rect(Rect2(-hw + 2.0, -4.0, body_size.x - 4.0, 8.0), _accent_color)
		draw_rect(Rect2(-10.0, -26.0, 20.0, 14.0), Color(0.72, 0.76, 0.82, 0.9))
		draw_rect(Rect2(-10.0, 12.0, 20.0, 14.0), Color(0.72, 0.76, 0.82, 0.9))
		var ws_y: float = (hh - 18.0) if forward_sign > 0.0 else (-hh + 4.0)
		draw_rect(Rect2(-hw + 5.0, ws_y, body_size.x - 10.0, 14.0), Color(0.16, 0.24, 0.34, 0.95))
	else:
		# Car cabin roof + front & rear windshields
		var cabin_rect := Rect2(-hw + 5.0, -hh + 14.0, body_size.x - 10.0, body_size.y - 28.0)
		draw_rect(cabin_rect, _body_color.lightened(0.14))
		var front_ws_y: float = (hh - 20.0) if forward_sign > 0.0 else (-hh + 9.0)
		var rear_ws_y: float = (-hh + 8.0) if forward_sign > 0.0 else (hh - 17.0)
		draw_rect(Rect2(-hw + 6.0, front_ws_y, body_size.x - 12.0, 11.0), Color(0.14, 0.24, 0.36, 0.95))
		draw_rect(Rect2(-hw + 7.0, rear_ws_y, body_size.x - 14.0, 9.0), Color(0.16, 0.24, 0.34, 0.9))
		draw_rect(Rect2(-5.0, -3.0, 10.0, 6.0), Color(0.98, 0.88, 0.30, 0.95))

	# Headlights (front) & taillights (rear)
	var head_y: float = (hh - 4.0) if forward_sign > 0.0 else -hh
	var tail_y: float = -hh if forward_sign > 0.0 else (hh - 4.0)
	if vehicle_kind == "moto":
		draw_rect(Rect2(-4.0, head_y, 8.0, 4.0), Color(1.0, 0.96, 0.72, 1.0))
		draw_rect(Rect2(-4.0, tail_y, 8.0, 4.0), Color(0.96, 0.18, 0.18, 1.0))
	else:
		draw_rect(Rect2(-hw + 4.0, head_y, 7.0, 4.0), Color(1.0, 0.96, 0.72, 1.0))
		draw_rect(Rect2(hw - 11.0, head_y, 7.0, 4.0), Color(1.0, 0.96, 0.72, 1.0))
		draw_rect(Rect2(-hw + 4.0, tail_y, 7.0, 4.0), Color(0.96, 0.16, 0.16, 1.0))
		draw_rect(Rect2(hw - 11.0, tail_y, 7.0, 4.0), Color(0.96, 0.16, 0.16, 1.0))
