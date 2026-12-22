class_name SpatialGrid
extends RefCounted

## 2D uniform spatial hash grid for fast O(1)-cell neighbor, targeting,
## XP gem pickup, and enemy soft-separation queries.

const MAX_CACHED_CELLS: int = 512

var _cell_size: float = 96.0
var _inv_cell_size: float = 1.0 / 96.0
var _cell_items: Dictionary = {} # Vector2i -> Array
var _cell_positions: Dictionary = {} # Vector2i -> Array[Vector2]
var _active_cells: Array[Vector2i] = []
var _item_count: int = 0


func _init(p_cell_size: float = 96.0) -> void:
	if is_nan(p_cell_size) or not is_finite(p_cell_size):
		p_cell_size = 96.0
	_cell_size = maxf(16.0, p_cell_size)
	_inv_cell_size = 1.0 / _cell_size


func clear() -> void:
	if _cell_items.size() > MAX_CACHED_CELLS:
		_cell_items.clear()
		_cell_positions.clear()
	else:
		for cell: Vector2i in _active_cells:
			(_cell_items[cell] as Array).clear()
			(_cell_positions[cell] as Array).clear()
	_active_cells.clear()
	_item_count = 0


func insert(item: Variant, pos: Variant = null) -> void:
	if item == null:
		return
	if typeof(item) == TYPE_OBJECT and not is_instance_valid(item):
		return

	var p: Vector2
	if pos is Vector2:
		p = pos
	elif pos is Vector2i:
		p = Vector2(pos)
	elif item is Node2D:
		p = (item as Node2D).global_position
	else:
		return

	if not is_finite(p.x) or not is_finite(p.y):
		return

	var cell := Vector2i(int(floorf(p.x * _inv_cell_size)), int(floorf(p.y * _inv_cell_size)))
	var bucket: Variant = _cell_items.get(cell, null)
	if bucket == null:
		_cell_items[cell] = [item]
		_cell_positions[cell] = [p]
		_active_cells.append(cell)
	else:
		var arr := bucket as Array
		if arr.is_empty():
			_active_cells.append(cell)
		arr.append(item)
		(_cell_positions[cell] as Array).append(p)
	_item_count += 1


func add(item: Variant, pos: Variant = null) -> void:
	insert(item, pos)


func query_radius(center: Vector2, radius: float) -> Array:
	var results: Array = []
	query_radius_into(center, radius, results)
	return results


func query_radius_into(center: Vector2, radius: float, out: Array) -> void:
	out.clear()
	if not is_finite(center.x) or not is_finite(center.y) or is_nan(radius) or not is_finite(radius) or radius <= 0.0 or _active_cells.is_empty():
		return

	var r_sq: float = radius * radius
	var cell_span: float = (2.0 * radius) * _inv_cell_size + 2.0
	if cell_span * cell_span > float(_active_cells.size() * 4):
		for cell: Vector2i in _active_cells:
			var items := _cell_items[cell] as Array
			var positions := _cell_positions[cell] as Array
			var n: int = items.size()
			for i: int in range(n):
				var item: Variant = items[i]
				if typeof(item) == TYPE_OBJECT and not is_instance_valid(item):
					continue
				if (positions[i] as Vector2).distance_squared_to(center) <= r_sq:
					out.append(item)
		return

	var min_cx: int = int(floorf((center.x - radius) * _inv_cell_size))
	var max_cx: int = int(floorf((center.x + radius) * _inv_cell_size))
	var min_cy: int = int(floorf((center.y - radius) * _inv_cell_size))
	var max_cy: int = int(floorf((center.y + radius) * _inv_cell_size))

	for cx: int in range(min_cx, max_cx + 1):
		for cy: int in range(min_cy, max_cy + 1):
			var cell := Vector2i(cx, cy)
			var bucket_var: Variant = _cell_items.get(cell, null)
			if bucket_var == null:
				continue
			var items := bucket_var as Array
			if items.is_empty():
				continue
			var positions := _cell_positions[cell] as Array
			var n: int = items.size()
			for i: int in range(n):
				var item: Variant = items[i]
				if typeof(item) == TYPE_OBJECT and not is_instance_valid(item):
					continue
				if (positions[i] as Vector2).distance_squared_to(center) <= r_sq:
					out.append(item)


func query(center: Vector2, radius: float) -> Array:
	return query_radius(center, radius)


func compute_separation(center: Vector2, search_radius: float, min_sep: float, exclude: Variant, max_neighbors: int = 8) -> Vector2:
	if max_neighbors <= 0 or not is_finite(center.x) or not is_finite(center.y) or is_nan(search_radius) or not is_finite(search_radius) or search_radius <= 0.0 or is_nan(min_sep) or not is_finite(min_sep) or min_sep <= 0.0 or _active_cells.is_empty():
		return Vector2.ZERO

	var min_sep_sq: float = min_sep * min_sep
	var search_sq: float = search_radius * search_radius
	var sep := Vector2.ZERO
	var count: int = 0
	var cell_span: float = (2.0 * search_radius) * _inv_cell_size + 2.0
	if cell_span * cell_span > float(_active_cells.size() * 4):
		for cell: Vector2i in _active_cells:
			var items := _cell_items[cell] as Array
			var positions := _cell_positions[cell] as Array
			var n: int = items.size()
			for i: int in range(n):
				var item: Variant = items[i]
				if typeof(item) == TYPE_OBJECT and not is_instance_valid(item):
					continue
				if item == exclude:
					continue
				var diff: Vector2 = center - (positions[i] as Vector2)
				var d_sq: float = diff.length_squared()
				if d_sq > 0.001 and d_sq < min_sep_sq and d_sq <= search_sq:
					var d: float = sqrt(d_sq)
					sep += (diff / d) * ((min_sep - d) / min_sep) * 145.0
					count += 1
					if count >= max_neighbors:
						return sep
				elif d_sq <= 0.001:
					sep.x += 60.0
					count += 1
					if count >= max_neighbors:
						return sep
		return sep

	var min_cx: int = int(floorf((center.x - search_radius) * _inv_cell_size))
	var max_cx: int = int(floorf((center.x + search_radius) * _inv_cell_size))
	var min_cy: int = int(floorf((center.y - search_radius) * _inv_cell_size))
	var max_cy: int = int(floorf((center.y + search_radius) * _inv_cell_size))

	for cx: int in range(min_cx, max_cx + 1):
		for cy: int in range(min_cy, max_cy + 1):
			var cell := Vector2i(cx, cy)
			var bucket_var: Variant = _cell_items.get(cell, null)
			if bucket_var == null:
				continue
			var items := bucket_var as Array
			if items.is_empty():
				continue
			var positions := _cell_positions[cell] as Array
			var n: int = items.size()
			for i: int in range(n):
				var item: Variant = items[i]
				if typeof(item) == TYPE_OBJECT and not is_instance_valid(item):
					continue
				if item == exclude:
					continue
				var diff: Vector2 = center - (positions[i] as Vector2)
				var d_sq: float = diff.length_squared()
				if d_sq > 0.001 and d_sq < min_sep_sq and d_sq <= search_sq:
					var d: float = sqrt(d_sq)
					sep += (diff / d) * ((min_sep - d) / min_sep) * 145.0
					count += 1
					if count >= max_neighbors:
						return sep
				elif d_sq <= 0.001:
					sep.x += 60.0
					count += 1
					if count >= max_neighbors:
						return sep
	return sep


func query_nearest(center: Vector2, max_radius: float) -> Variant:
	if not is_finite(center.x) or not is_finite(center.y) or is_nan(max_radius) or not is_finite(max_radius) or max_radius <= 0.0 or _active_cells.is_empty():
		return null

	var max_r_sq: float = max_radius * max_radius
	var best_item: Variant = null
	var best_d_sq: float = max_r_sq
	var cell_span: float = (2.0 * max_radius) * _inv_cell_size + 2.0
	if cell_span * cell_span > float(_active_cells.size() * 4):
		for cell: Vector2i in _active_cells:
			var items := _cell_items[cell] as Array
			var positions := _cell_positions[cell] as Array
			var n: int = items.size()
			for i: int in range(n):
				var item: Variant = items[i]
				if typeof(item) == TYPE_OBJECT and not is_instance_valid(item):
					continue
				var d_sq: float = (positions[i] as Vector2).distance_squared_to(center)
				if d_sq <= max_r_sq and (best_item == null or d_sq < best_d_sq):
					best_d_sq = d_sq
					best_item = item
		return best_item

	var min_cx: int = int(floorf((center.x - max_radius) * _inv_cell_size))
	var max_cx: int = int(floorf((center.x + max_radius) * _inv_cell_size))
	var min_cy: int = int(floorf((center.y - max_radius) * _inv_cell_size))
	var max_cy: int = int(floorf((center.y + max_radius) * _inv_cell_size))

	for cx: int in range(min_cx, max_cx + 1):
		for cy: int in range(min_cy, max_cy + 1):
			var cell := Vector2i(cx, cy)
			var bucket_var: Variant = _cell_items.get(cell, null)
			if bucket_var == null:
				continue
			var items := bucket_var as Array
			if items.is_empty():
				continue
			var positions := _cell_positions[cell] as Array
			var n: int = items.size()
			for i: int in range(n):
				var item: Variant = items[i]
				if typeof(item) == TYPE_OBJECT and not is_instance_valid(item):
					continue
				var d_sq: float = (positions[i] as Vector2).distance_squared_to(center)
				if d_sq <= max_r_sq and (best_item == null or d_sq < best_d_sq):
					best_d_sq = d_sq
					best_item = item
	return best_item


func get_item_count() -> int:
	return _item_count


func get_cell_count() -> int:
	return _active_cells.size()
