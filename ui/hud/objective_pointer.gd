extends CanvasLayer

@onready var _pointer_container: PanelContainer = %PointerContainer
@onready var _pointer_arrow: Label = %PointerArrow
@onready var _pointer_text: Label = %PointerText


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 12
	_pointer_container.visible = false
	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func update_pointer(active: bool, screen_dir: Vector2, distance_px: float, label_text: String = "") -> void:
	_pointer_container.visible = active
	if not active:
		return

	var dir: Vector2 = screen_dir.normalized() if screen_dir.length_squared() > 0.0001 else Vector2.RIGHT
	_pointer_arrow.text = _direction_arrow(dir)
	var meters: int = maxi(int(roundf(distance_px / 32.0)), 1)
	var trimmed: String = label_text.strip_edges()
	_pointer_text.text = ("%dm" % meters) if trimmed.is_empty() else ("%s (%dm)" % [trimmed, meters])

	var vp_size: Vector2 = Vector2(540.0, 960.0)
	var vp: Viewport = get_viewport()
	if vp != null:
		var rect_size: Vector2 = vp.get_visible_rect().size
		if rect_size.x >= 10.0 and rect_size.y >= 10.0:
			vp_size = rect_size

	var center: Vector2 = vp_size * 0.5
	var min_y: float = 24.0
	var bottom_pad: float = 24.0
	var margin_x: float = 96.0
	var margin_y: float = 84.0
	var half_x: float = maxf(center.x - margin_x, 60.0)
	var half_y: float = maxf(center.y - margin_y, 80.0)

	var scale_x: float = half_x / maxf(absf(dir.x), 0.001)
	var scale_y: float = half_y / maxf(absf(dir.y), 0.001)
	var dist_to_edge: float = minf(scale_x, scale_y)
	var edge_pos: Vector2 = center + dir * dist_to_edge

	var min_box: Vector2 = _pointer_container.get_combined_minimum_size()
	var box_size: Vector2 = Vector2(
		maxf(_pointer_container.size.x, min_box.x),
		maxf(_pointer_container.size.y, min_box.y)
	)
	if box_size.x < 10.0:
		box_size = Vector2(210.0, 42.0)

	var max_x: float = maxf(12.0, vp_size.x - box_size.x - 12.0)
	var max_y: float = maxf(min_y, vp_size.y - box_size.y - bottom_pad)
	_pointer_container.position = Vector2(
		clampf(edge_pos.x - box_size.x * 0.5, 12.0, max_x),
		clampf(edge_pos.y - box_size.y * 0.5, min_y, max_y)
	)


func is_pointer_active() -> bool:
	return _pointer_container.visible


func _direction_arrow(dir: Vector2) -> String:
	var angle: float = rad_to_deg(dir.angle())
	if angle >= -22.5 and angle < 22.5:
		return "→"
	elif angle >= 22.5 and angle < 67.5:
		return "↘"
	elif angle >= 67.5 and angle < 112.5:
		return "↓"
	elif angle >= 112.5 and angle < 157.5:
		return "↙"
	elif angle >= 157.5 or angle < -157.5:
		return "←"
	elif angle >= -157.5 and angle < -112.5:
		return "↖"
	elif angle >= -112.5 and angle < -67.5:
		return "↑"
	return "↗"
