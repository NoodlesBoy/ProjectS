class_name TouchJoystick
extends CanvasLayer

## Vampire Survivors-style floating virtual touch joystick for mobile browsers & touchscreens.
## Appears wherever the player touches & drags on the gameplay area; uses _unhandled_input so HUD/modal buttons always take priority.

signal direction_changed(dir: Vector2)

const OUTER_RADIUS: float = 56.0
const KNOB_RADIUS: float = 22.0
const DEADZONE_PX: float = 8.0

var _touch_index: int = -1
var _origin: Vector2 = Vector2.ZERO
var _knob_pos: Vector2 = Vector2.ZERO
var _current_dir: Vector2 = Vector2.ZERO
var _drawer: Control = null


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_drawer = Control.new()
	_drawer.name = "JoystickDraw"
	_drawer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drawer.draw.connect(_on_draw)
	add_child(_drawer)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		reset()


func reset() -> void:
	if _touch_index != -1 or _current_dir != Vector2.ZERO:
		_touch_index = -1
		_current_dir = Vector2.ZERO
		direction_changed.emit(Vector2.ZERO)
		if _drawer != null:
			_drawer.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree() != null and get_tree().paused:
		return

	if event is InputEventScreenTouch:
		var ev := event as InputEventScreenTouch
		if ev.pressed:
			if _touch_index == -1:
				# Ignore top-right pause button corner (top 110px, right 96px)
				var vp_w: float = get_viewport().get_visible_rect().size.x
				if ev.position.y < 110.0 and ev.position.x > vp_w - 96.0:
					return
				_touch_index = ev.index
				_origin = ev.position
				_knob_pos = ev.position
				_current_dir = Vector2.ZERO
				direction_changed.emit(Vector2.ZERO)
				if _drawer != null:
					_drawer.queue_redraw()
		elif ev.index == _touch_index:
			reset()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			var delta_vec: Vector2 = drag.position - _origin
			var dist: float = delta_vec.length()
			if dist <= DEADZONE_PX:
				_knob_pos = _origin + delta_vec
				if _current_dir != Vector2.ZERO:
					_current_dir = Vector2.ZERO
					direction_changed.emit(Vector2.ZERO)
			else:
				var clamped: Vector2 = delta_vec.limit_length(OUTER_RADIUS)
				_knob_pos = _origin + clamped
				_current_dir = delta_vec / dist
				direction_changed.emit(_current_dir)
			if _drawer != null:
				_drawer.queue_redraw()


func _make_octagon(center: Vector2, r: float) -> PackedVector2Array:
	var c: float = r * 0.42
	return PackedVector2Array([
		center + Vector2(-c, -r),
		center + Vector2(c, -r),
		center + Vector2(r, -c),
		center + Vector2(r, c),
		center + Vector2(c, r),
		center + Vector2(-c, r),
		center + Vector2(-r, c),
		center + Vector2(-r, -c),
	])


func _on_draw() -> void:
	if _touch_index == -1 or _drawer == null:
		return
	# Scott Pilgrim hi-bit pixel-arcade octagonal base & thumb pad
	var outer_pts: PackedVector2Array = _make_octagon(_origin, OUTER_RADIUS)
	var outer_closed: PackedVector2Array = outer_pts.duplicate()
	outer_closed.append(outer_pts[0])
	var inner_pts: PackedVector2Array = _make_octagon(_origin, OUTER_RADIUS - 4.0)
	var inner_closed: PackedVector2Array = inner_pts.duplicate()
	inner_closed.append(inner_pts[0])

	_drawer.draw_colored_polygon(outer_pts, Color(0.055, 0.063, 0.149, 0.48))
	_drawer.draw_polyline(outer_closed, Color(0.031, 0.027, 0.078, 0.88), 3.0)
	_drawer.draw_polyline(inner_closed, Color(0.176, 0.886, 0.902, 0.65), 2.0)

	# 4 cardinal arcade gold pips on the base rim
	var pip_dist: float = OUTER_RADIUS - 9.0
	var pip_col := Color(1.0, 0.882, 0.302, 0.72)
	for off: Vector2 in [Vector2(0, -pip_dist), Vector2(0, pip_dist), Vector2(-pip_dist, 0), Vector2(pip_dist, 0)]:
		_drawer.draw_rect(Rect2(_origin + off - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), pip_col, true)

	# Pixel-arcade octagonal thumb pad
	var knob_pts: PackedVector2Array = _make_octagon(_knob_pos, KNOB_RADIUS)
	var knob_closed: PackedVector2Array = knob_pts.duplicate()
	knob_closed.append(knob_pts[0])
	_drawer.draw_colored_polygon(knob_pts, Color(0.176, 0.886, 0.902, 0.68))
	_drawer.draw_polyline(knob_closed, Color(0.031, 0.027, 0.078, 0.95), 2.5)
	_drawer.draw_rect(Rect2(_knob_pos - Vector2(6.0, 6.0), Vector2(12.0, 4.0)), Color(0.659, 0.988, 1.0, 0.82), true)
