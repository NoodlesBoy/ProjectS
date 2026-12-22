class_name ObjectPool
extends RefCounted

## Reusable Node object pool for enemies, XP gems, projectiles, and combat VFX.
## Keeps inactive instances detached from the SceneTree so child counts and
## group queries only reflect active entities, while freeing all owned nodes
## in clear() and NOTIFICATION_PREDELETE to guarantee zero ObjectDB leaks.

var _scene: PackedScene = null
var _parent: Node = null
var _max_size: int = 0

var _active: Array[Node] = []
var _active_indices: Dictionary = {}
var _inactive: Array[Node] = []

var _acquired_count: int = 0
var _reused_count: int = 0
var _created_count: int = 0
var _released_count: int = 0
var _peak_active: int = 0


func _init(p_scene: PackedScene = null, p_parent: Node = null, p_max_size: int = 0) -> void:
	configure(p_scene, p_parent, p_max_size)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for item: Variant in _inactive:
			if item != null and is_instance_valid(item) and item is Node:
				var node: Node = item as Node
				if node.is_inside_tree():
					if not node.is_queued_for_deletion():
						node.queue_free()
				else:
					node.free()
		_inactive.clear()
		for item: Variant in _active:
			if item != null and is_instance_valid(item) and item is Node:
				var node: Node = item as Node
				if node.is_inside_tree():
					if not node.is_queued_for_deletion():
						node.queue_free()
				else:
					node.free()
		_active.clear()
		_active_indices.clear()


func configure(p_scene: PackedScene, p_parent: Node, p_max_size: int = 0) -> void:
	_scene = p_scene
	_parent = p_parent
	_max_size = maxi(0, p_max_size)


func prewarm(count: int) -> void:
	if _scene == null or count <= 0:
		return
	var target_add: int = count
	if _max_size > 0:
		var remaining: int = maxi(0, _max_size - get_total_count())
		target_add = mini(target_add, remaining)
	for _i: int in range(target_add):
		var node: Node = _instantiate_node()
		if node == null:
			break
		if node.has_method("deactivate"):
			node.call("deactivate")
		elif node.has_method("reset_for_pool"):
			node.call("reset_for_pool")
		_inactive.append(node)


func acquire() -> Node:
	if _scene == null and _inactive.is_empty():
		return null

	var node: Node = null
	var was_reused: bool = false

	while not _inactive.is_empty():
		var cand_var: Variant = _inactive.pop_back()
		if cand_var != null and is_instance_valid(cand_var) and cand_var is Node:
			var cand: Node = cand_var as Node
			if not cand.is_queued_for_deletion():
				node = cand
				was_reused = true
				break

	if node == null:
		_purge_invalid_entries()
		if _max_size > 0 and get_total_count() >= _max_size:
			return null
		node = _instantiate_node()
		if node == null:
			return null

	if node.has_method("set_pool"):
		node.call("set_pool", self)

	if _parent != null and is_instance_valid(_parent):
		if node.get_parent() != _parent:
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			_parent.add_child(node)

	if node.has_method("activate"):
		node.call("activate")

	_active.append(node)
	_active_indices[node.get_instance_id()] = _active.size() - 1
	_acquired_count += 1
	if was_reused:
		_reused_count += 1
	if _active.size() > _peak_active:
		_peak_active = _active.size()
	return node


func release(node: Variant) -> bool:
	if node == null or not is_instance_valid(node):
		_purge_invalid_active()
		return false
	if not (node is Node):
		return false
	var n: Node = node as Node
	var nid: int = n.get_instance_id()
	var idx_var: Variant = _active_indices.get(nid, -1)
	var idx: int = int(idx_var) if idx_var != null else -1
	if idx < 0 or idx >= _active.size() or _active[idx] != n:
		return false
	var last_idx: int = _active.size() - 1
	if idx != last_idx:
		var last_node: Node = _active[last_idx]
		_active[idx] = last_node
		if last_node != null and is_instance_valid(last_node):
			_active_indices[last_node.get_instance_id()] = idx
	_active.resize(last_idx)
	_active_indices.erase(nid)

	if n.has_method("deactivate"):
		n.call("deactivate")
	elif n.has_method("reset_for_pool"):
		n.call("reset_for_pool")

	var p: Node = n.get_parent()
	if p != null and is_instance_valid(p):
		p.remove_child(n)

	if n.is_queued_for_deletion():
		if n.has_method("set_pool"):
			n.call("set_pool", null)
		return false

	_released_count += 1

	if _max_size > 0 and get_total_count() >= _max_size:
		if n.has_method("set_pool"):
			n.call("set_pool", null)
		if Engine.get_main_loop() is SceneTree:
			if not n.is_queued_for_deletion():
				n.queue_free()
		else:
			n.free()
		return true

	_inactive.append(n)
	return true


func release_all() -> void:
	var active_copy: Array = _active.duplicate()
	for node_var: Variant in active_copy:
		if node_var == null or not is_instance_valid(node_var):
			continue
		release(node_var)
	_purge_invalid_active()


func _purge_invalid_active() -> void:
	var dirty: bool = false
	var write_idx: int = 0
	for i: int in range(_active.size()):
		var v: Variant = _active[i]
		if v == null or not is_instance_valid(v):
			dirty = true
			continue
		_active[write_idx] = v
		write_idx += 1
	if dirty:
		_active.resize(write_idx)
		_active_indices.clear()
		for i: int in range(write_idx):
			var n: Node = _active[i]
			if n != null and is_instance_valid(n):
				_active_indices[n.get_instance_id()] = i


func _purge_invalid_inactive() -> void:
	for i: int in range(_inactive.size() - 1, -1, -1):
		var v: Variant = _inactive[i]
		if v == null or not is_instance_valid(v) or (v is Node and (v as Node).is_queued_for_deletion()):
			_inactive.remove_at(i)


func _purge_invalid_entries() -> void:
	_purge_invalid_active()
	_purge_invalid_inactive()


func clear() -> void:
	for item: Variant in _inactive:
		if item != null and is_instance_valid(item) and item is Node:
			var node: Node = item as Node
			if node.has_method("set_pool"):
				node.call("set_pool", null)
			if node.is_inside_tree():
				if not node.is_queued_for_deletion():
					node.queue_free()
			else:
				node.free()
	_inactive.clear()

	for item: Variant in _active:
		if item != null and is_instance_valid(item) and item is Node:
			var node: Node = item as Node
			if node.has_method("set_pool"):
				node.call("set_pool", null)
			if node.is_inside_tree():
				if not node.is_queued_for_deletion():
					node.queue_free()
			else:
				node.free()
	_active.clear()
	_active_indices.clear()


func get_active_count() -> int:
	_purge_invalid_active()
	return _active.size()


func get_inactive_count() -> int:
	_purge_invalid_inactive()
	return _inactive.size()


func get_total_count() -> int:
	_purge_invalid_entries()
	return _active.size() + _inactive.size()


func is_exhausted() -> bool:
	_purge_invalid_entries()
	return _max_size > 0 and _inactive.is_empty() and _active.size() >= _max_size


func get_stats() -> Dictionary:
	_purge_invalid_entries()
	var reuse_pct: float = (float(_reused_count) / float(_acquired_count) * 100.0) if _acquired_count > 0 else 0.0
	return {
		"acquired": _acquired_count,
		"reused": _reused_count,
		"created": _created_count,
		"released": _released_count,
		"active": _active.size(),
		"inactive": _inactive.size(),
		"total": _active.size() + _inactive.size(),
		"peak_active": _peak_active,
		"max_size": _max_size,
		"reuse_pct": snappedf(reuse_pct, 0.01)
	}


func _instantiate_node() -> Node:
	if _scene == null:
		return null
	var node: Node = _scene.instantiate()
	if node != null:
		_created_count += 1
		if node.has_method("set_pool"):
			node.call("set_pool", self)
	return node
