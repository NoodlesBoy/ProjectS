class_name UiInspector
extends RefCounted

## Recursive UI walker for verifying Vietnamese text, layout bounds, and button wiring.

const VIETNAMESE_DIACRITICS := (
	"àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ" +
	"ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴĐ"
)


static func has_vietnamese_diacritics(text: String) -> bool:
	for i: int in range(text.length()):
		if VIETNAMESE_DIACRITICS.contains(text[i]):
			return true
	return false


static func collect_labels(root: Node) -> Array[Label]:
	var out: Array[Label] = []
	_walk_labels(root, out)
	return out


static func _walk_labels(node: Node, out: Array[Label]) -> void:
	if node is Label:
		out.append(node as Label)
	for child: Node in node.get_children():
		_walk_labels(child, out)


static func collect_buttons(root: Node) -> Array[BaseButton]:
	var out: Array[BaseButton] = []
	_walk_buttons(root, out)
	return out


static func _walk_buttons(node: Node, out: Array[BaseButton]) -> void:
	if node is BaseButton:
		out.append(node as BaseButton)
	for child: Node in node.get_children():
		_walk_buttons(child, out)


static func find_unwired_buttons(root: Node) -> Array[BaseButton]:
	var unwired: Array[BaseButton] = []
	for btn: BaseButton in collect_buttons(root):
		if btn.is_queued_for_deletion():
			continue
		if btn is OptionButton:
			if btn.get_signal_connection_list("item_selected").is_empty() and btn.get_signal_connection_list("pressed").is_empty():
				unwired.append(btn)
		elif btn is CheckBox or btn is CheckButton:
			if btn.get_signal_connection_list("toggled").is_empty() and btn.get_signal_connection_list("pressed").is_empty():
				unwired.append(btn)
		elif btn.get_signal_connection_list("pressed").is_empty():
			unwired.append(btn)
	return unwired


static func find_zero_size_visible_controls(root: Node) -> Array[Control]:
	var bad: Array[Control] = []
	_walk_visible_controls(root, bad)
	return bad


static func _walk_visible_controls(node: Node, bad: Array[Control]) -> void:
	if node is Control:
		var ctrl := node as Control
		if ctrl.is_visible_in_tree():
			if ctrl.size.x <= 0.0 or ctrl.size.y <= 0.0:
				bad.append(ctrl)
	for child: Node in node.get_children():
		_walk_visible_controls(child, bad)


static func find_button_by_text_contains(root: Node, fragment: String) -> Button:
	for btn: BaseButton in collect_buttons(root):
		if btn is Button:
			var b := btn as Button
			if b.text.to_lower().contains(fragment.to_lower()):
				return b
	return null


static func find_all_text(root: Node) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for lbl: Label in collect_labels(root):
		if not lbl.text.strip_edges().is_empty():
			parts.append(lbl.text)
	for btn: BaseButton in collect_buttons(root):
		if btn is Button and not (btn as Button).text.strip_edges().is_empty():
			parts.append((btn as Button).text)
	return "\n".join(parts)
