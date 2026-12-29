extends CanvasLayer

signal pause_requested()

const DEFAULT_WEAPON_ICON_PATH: String = "res://assets/icons/weapon_crowbar.png"
const S_BEAM_WEAPON_ICON_PATH: String = "res://assets/icons/weapon_s_beam.png"
const S_PEN_WEAPON_ICON_PATH: String = "res://assets/icons/weapon_s_pen.png"
const GALAXY_AI_DRONE_ICON_PATH: String = "res://assets/icons/weapon_galaxy_ai_drone.png"
const MIN_ICON_SLOTS: int = 6
const ICON_SLOT_SIZE: Vector2 = Vector2(31, 31)

@onready var _level_label: Label = %LevelLabel
@onready var _xp_bar: ProgressBar = %XpBar
@onready var _item_icons_grid: GridContainer = %ItemIconsGrid
@onready var _timer_label: Label = %TimerLabel
@onready var _gold_label: Label = %GoldLabel
@onready var _kills_label: Label = %KillsLabel
@onready var _objective_label: Label = %ObjectiveLabel
@onready var _pause_btn: Button = %PauseButton
@onready var _boss_panel: PanelContainer = %BossPanel
@onready var _boss_name_label: Label = %BossNameLabel
@onready var _boss_hp_bar: ProgressBar = %BossHpBar
@onready var _beacon_container: PanelContainer = %BeaconIndicator
@onready var _beacon_arrow: Label = %BeaconArrow
@onready var _beacon_text: Label = %BeaconText

var _slot_style_filled: StyleBoxFlat = null
var _slot_style_empty: StyleBoxFlat = null
var _skill_pips_box: HBoxContainer = null
var _skill_pip_nodes: Dictionary = {}
var _boat_panel: PanelContainer = null
var _boat_hp_bar: ProgressBar = null
var _boat_hp_label: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_btn.pressed.connect(_on_pause_pressed)
	_pause_btn.mouse_entered.connect(_on_hover)
	_boss_panel.visible = false
	_beacon_container.visible = false
	if _objective_label != null:
		UiTypography.apply_body_bold(_objective_label, 15, 4)
	if _boss_hp_bar != null and not _boss_hp_bar.draw.is_connected(_on_boss_hp_draw):
		_boss_hp_bar.draw.connect(_on_boss_hp_draw)
	_init_slot_styles()
	_init_optional_hud_widgets()
	update_upgrades([])
	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func _on_boss_hp_draw() -> void:
	if _boss_hp_bar == null or not _boss_hp_bar.visible:
		return
	var sz: Vector2 = _boss_hp_bar.size
	if sz.x < 20.0 or sz.y < 4.0:
		return
	var segs: int = 10
	for i: int in range(1, segs):
		var x: float = roundf(sz.x * float(i) / float(segs))
		_boss_hp_bar.draw_line(Vector2(x, 2.0), Vector2(x, sz.y - 2.0), Color(0.031, 0.027, 0.078, 0.72), 2.0)


func _init_slot_styles() -> void:
	_slot_style_filled = StyleBoxFlat.new()
	_slot_style_filled.bg_color = Color(0.055, 0.063, 0.149, 0.94)
	_slot_style_filled.border_width_left = 2
	_slot_style_filled.border_width_top = 2
	_slot_style_filled.border_width_right = 2
	_slot_style_filled.border_width_bottom = 2
	_slot_style_filled.border_color = Color(0.176, 0.886, 0.902, 0.95)

	_slot_style_empty = StyleBoxFlat.new()
	_slot_style_empty.bg_color = Color(0.031, 0.027, 0.078, 0.56)
	_slot_style_empty.border_width_left = 1
	_slot_style_empty.border_width_top = 1
	_slot_style_empty.border_width_right = 1
	_slot_style_empty.border_width_bottom = 1
	_slot_style_empty.border_color = Color(0.306, 0.337, 0.518, 0.55)


func update_vitals(_hp: float, _max_hp: float, xp: float, xp_next: float, level: int) -> void:
	# HP is displayed directly under Sam's feet (no numbers); top bar is EXP + centered Level.
	var safe_xp_next: float = maxf(xp_next, 1.0)
	_xp_bar.max_value = safe_xp_next
	_xp_bar.value = clampf(xp, 0.0, safe_xp_next)
	_level_label.text = "LV %d" % maxi(level, 1)


func update_timer(elapsed_sec: float, _duration_sec: float, _wave_index: int, kills: int, gold: int = 0) -> void:
	var clamped_elapsed: float = maxf(elapsed_sec, 0.0)
	_timer_label.text = _format_time(clamped_elapsed)
	_kills_label.text = "%d" % maxi(kills, 0)
	_gold_label.text = "%d" % maxi(gold, 0)


func update_objective(text: String) -> void:
	_objective_label.text = L10n.t(text) if has_node("/root/L10n") else text


func update_upgrades(upgrade_summary: Array, active_weapon_ids: Array = []) -> void:
	if _item_icons_grid == null:
		return
	for child: Node in _item_icons_grid.get_children():
		child.queue_free()

	# Slot 0+: Sam's unlocked story weapons (Crowbar, S-Beam, S-Pen, Galaxy AI Drone)
	var items: Array[Dictionary] = []
	var has_crowbar_entry: bool = false
	var has_s_beam_entry: bool = false
	var has_s_pen_entry: bool = false
	var has_drone_entry: bool = false
	for entry: Variant in upgrade_summary:
		if entry is Dictionary:
			var eid: String = str((entry as Dictionary).get("id", ""))
			if eid == "weapon_crowbar":
				has_crowbar_entry = true
			elif eid == "weapon_s_beam":
				has_s_beam_entry = true
			elif eid == "weapon_s_pen":
				has_s_pen_entry = true
			elif eid == "weapon_galaxy_ai_drone":
				has_drone_entry = true
	if not has_crowbar_entry:
		items.append({
			"id": "weapon_crowbar",
			"name": "Xà Beng bảo trì",
			"icon_path": DEFAULT_WEAPON_ICON_PATH,
			"level": 1
		})
	if active_weapon_ids.has("weapon_s_beam") and not has_s_beam_entry:
		var s_beam_icon: String = S_BEAM_WEAPON_ICON_PATH
		if not ResourceLoader.exists(s_beam_icon):
			if ResourceLoader.exists("res://assets/icons/upg_s_beam_surge.png"):
				s_beam_icon = "res://assets/icons/upg_s_beam_surge.png"
			elif ResourceLoader.exists("res://assets/sprites/s_beam_slash.png"):
				s_beam_icon = "res://assets/sprites/s_beam_slash.png"
			else:
				s_beam_icon = DEFAULT_WEAPON_ICON_PATH
		items.append({
			"id": "weapon_s_beam",
			"name": "Gươm S-Beam",
			"icon_path": s_beam_icon,
			"level": 1
		})
	if active_weapon_ids.has("weapon_s_pen") and not has_s_pen_entry:
		var s_pen_icon: String = S_PEN_WEAPON_ICON_PATH
		if not ResourceLoader.exists(s_pen_icon):
			s_pen_icon = "res://assets/icons/upg_laser_knife.png" if ResourceLoader.exists("res://assets/icons/upg_laser_knife.png") else DEFAULT_WEAPON_ICON_PATH
		items.append({
			"id": "weapon_s_pen",
			"name": "Súng S-Pen",
			"icon_path": s_pen_icon,
			"level": 1
		})
	if active_weapon_ids.has("weapon_galaxy_ai_drone") and not has_drone_entry:
		var drone_icon: String = GALAXY_AI_DRONE_ICON_PATH
		if not ResourceLoader.exists(drone_icon):
			drone_icon = "res://assets/icons/upg_orbit_chips.png" if ResourceLoader.exists("res://assets/icons/upg_orbit_chips.png") else DEFAULT_WEAPON_ICON_PATH
		items.append({
			"id": "weapon_galaxy_ai_drone",
			"name": "Drone Galaxy AI",
			"icon_path": drone_icon,
			"level": 1
		})
	for entry: Variant in upgrade_summary:
		if entry is Dictionary:
			items.append(entry as Dictionary)

	var total_slots: int = maxi(MIN_ICON_SLOTS, items.size())
	if total_slots > 6 and total_slots < 12:
		total_slots = 12
	for idx: int in range(total_slots):
		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = ICON_SLOT_SIZE
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if idx < items.size():
			var entry: Dictionary = items[idx]
			slot.set_meta("upgrade_id", str(entry.get("id", "")))
			slot.add_theme_stylebox_override("panel", _slot_style_filled)
			var icon_box: Control = Control.new()
			icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot.add_child(icon_box)

			var icon_path: String = str(entry.get("icon_path", ""))
			if icon_path.is_empty() or not ResourceLoader.exists(icon_path):
				icon_path = DEFAULT_WEAPON_ICON_PATH
			if ResourceLoader.exists(icon_path):
				var tex: Texture2D = load(icon_path) as Texture2D
				if tex != null:
					var tr: TextureRect = TextureRect.new()
					tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					tr.set_anchors_preset(Control.PRESET_FULL_RECT)
					tr.offset_left = 2.0
					tr.offset_top = 2.0
					tr.offset_right = -2.0
					tr.offset_bottom = -2.0
					tr.texture = tex
					tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
					icon_box.add_child(tr)

			var is_evolved: bool = bool(entry.get("is_evolved", false))
			var lvl: int = maxi(1, int(entry.get("level", 1)))
			var lvl_lbl: Label = Label.new()
			lvl_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			lvl_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			lvl_lbl.offset_left = -26.0
			lvl_lbl.offset_top = -13.0
			lvl_lbl.offset_right = -1.0
			lvl_lbl.offset_bottom = 0.0
			lvl_lbl.text = "ULT" if is_evolved else ("x%d" % lvl)
			lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			lvl_lbl.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
			lvl_lbl.add_theme_font_size_override("font_size", 10)
			lvl_lbl.add_theme_color_override("font_color", Color(1.0, 0.231, 0.604, 1.0) if is_evolved else Color(1.0, 0.882, 0.302, 1.0))
			lvl_lbl.add_theme_color_override("font_outline_color", UiTypography.DEFAULT_OUTLINE_COLOR)
			lvl_lbl.add_theme_constant_override("outline_size", 2)
			lvl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_box.add_child(lvl_lbl)
		else:
			slot.add_theme_stylebox_override("panel", _slot_style_empty)
		_item_icons_grid.add_child(slot)


func update_boss_bar(visible_flag: bool, boss_name: String = "", hp: float = 0.0, max_hp: float = 1.0) -> void:
	_boss_panel.visible = visible_flag
	if not visible_flag:
		return
	var tr_boss: String = L10n.t(boss_name) if (not boss_name.is_empty() and has_node("/root/L10n")) else boss_name
	_boss_name_label.text = tr_boss
	var safe_max: float = maxf(max_hp, 1.0)
	_boss_hp_bar.max_value = safe_max
	_boss_hp_bar.value = clampf(hp, 0.0, safe_max)


func update_beacon_indicator(active: bool, screen_dir: Vector2, distance_px: float, label_text: String = "Mục tiêu") -> void:
	_beacon_container.visible = active
	if not active:
		return

	var dir: Vector2 = screen_dir.normalized() if screen_dir.length_squared() > 0.0001 else Vector2.RIGHT
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var center: Vector2 = vp_size * 0.5
	var top_margin: Control = get_node_or_null("Root/TopMargin") as Control
	var min_y: float = 136.0
	if top_margin != null:
		min_y = maxf(min_y, top_margin.position.y + top_margin.size.y + 8.0)
	var bottom_pad: float = 92.0 if _boss_panel.visible else 16.0
	var margin_x: float = 96.0
	var margin_y: float = maxf(95.0, min_y + 24.0)
	var half_x: float = maxf(center.x - margin_x, 60.0)
	var half_y: float = maxf(center.y - margin_y, 80.0)

	var scale_x: float = half_x / maxf(absf(dir.x), 0.001)
	var scale_y: float = half_y / maxf(absf(dir.y), 0.001)
	var dist_to_edge: float = minf(scale_x, scale_y)
	var edge_pos: Vector2 = center + dir * dist_to_edge

	var box_size: Vector2 = _beacon_container.size
	if box_size.x < 10.0:
		box_size = Vector2(210.0, 42.0)
	var max_y: float = maxf(min_y, vp_size.y - box_size.y - bottom_pad)
	_beacon_container.position = Vector2(
		clampf(edge_pos.x - box_size.x * 0.5, 12.0, vp_size.x - box_size.x - 12.0),
		clampf(edge_pos.y - box_size.y * 0.5, min_y, max_y)
	)

	_beacon_arrow.text = _direction_arrow(dir)
	var meters: int = maxi(int(roundf(distance_px / 32.0)), 1)
	var tr_label: String = L10n.t(label_text) if has_node("/root/L10n") else label_text
	_beacon_text.text = "%s (%dm)" % [tr_label, meters]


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


func _format_time(sec: float) -> String:
	var total: int = int(floorf(sec))
	var mins: int = total / 60
	var rem: int = total % 60
	return "%02d:%02d" % [mins, rem]


func _on_pause_pressed() -> void:
	AudioManager.play_ui("ui_click")
	pause_requested.emit()


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")


func _init_optional_hud_widgets() -> void:
	var root_ctrl: Control = get_node_or_null("Root") as Control
	if root_ctrl == null:
		return

	# Compact defense/mobility skill pips container (kept empty & hidden; all Sam permanent defenses are pure passives)
	_skill_pips_box = HBoxContainer.new()
	_skill_pips_box.name = "DefenseSkillPips"
	_skill_pips_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skill_pips_box.offset_left = -260.0
	_skill_pips_box.offset_top = -124.0
	_skill_pips_box.offset_right = -14.0
	_skill_pips_box.offset_bottom = -94.0
	_skill_pips_box.alignment = BoxContainer.ALIGNMENT_END
	_skill_pips_box.add_theme_constant_override("separation", 5)
	_skill_pips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_pips_box.visible = false
	root_ctrl.add_child(_skill_pips_box)

	# S6 Boat HP Bar (hidden except during S6)
	_boat_panel = PanelContainer.new()
	_boat_panel.name = "BoatHpPanel"
	_boat_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_boat_panel.offset_left = 40.0
	_boat_panel.offset_top = -80.0
	_boat_panel.offset_right = -40.0
	_boat_panel.offset_bottom = -24.0
	_boat_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boat_panel.visible = false
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0.067, 0.114, 0.165, 0.95)
	bsb.border_color = Color(0.32, 0.92, 0.84, 1.0)
	bsb.set_border_width_all(2)
	bsb.set_content_margin_all(7)
	_boat_panel.add_theme_stylebox_override("panel", bsb)
	root_ctrl.add_child(_boat_panel)

	var bvbox := VBoxContainer.new()
	bvbox.add_theme_constant_override("separation", 3)
	bvbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boat_panel.add_child(bvbox)

	_boat_hp_label = Label.new()
	_boat_hp_label.text = "Độ bền Thuyền Trái Cây: 250 / 250"
	_boat_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boat_hp_label.add_theme_font_override("font", UiTypography.FONT_SUBHEAD)
	_boat_hp_label.add_theme_font_size_override("font_size", 13)
	_boat_hp_label.add_theme_color_override("font_color", Color(0.76, 1.0, 0.94, 1.0))
	_boat_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvbox.add_child(_boat_hp_label)

	_boat_hp_bar = ProgressBar.new()
	_boat_hp_bar.custom_minimum_size = Vector2(0, 14)
	_boat_hp_bar.show_percentage = false
	_boat_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.18, 0.84, 0.56, 1.0)
	_boat_hp_bar.add_theme_stylebox_override("fill", fill_sb)
	bvbox.add_child(_boat_hp_bar)


func update_boat_hp(visible_flag: bool, hp: float = 0.0, max_hp: float = 1.0) -> void:
	if _boat_panel == null:
		return
	_boat_panel.visible = visible_flag
	if not visible_flag:
		return
	var safe_max: float = maxf(1.0, max_hp)
	var clamped_hp: float = clampf(hp, 0.0, safe_max)
	if _boat_hp_bar != null:
		_boat_hp_bar.max_value = safe_max
		_boat_hp_bar.value = clamped_hp
	if _boat_hp_label != null:
		var prefix: String = L10n.t("Độ bền Thuyền Trái Cây") if has_node("/root/L10n") else "Độ bền Thuyền Trái Cây"
		_boat_hp_label.text = "%s: %d / %d" % [prefix, int(roundf(clamped_hp)), int(roundf(safe_max))]


func update_skill_pips(_states: Dictionary) -> void:
	if _skill_pips_box != null:
		_skill_pips_box.visible = false


func _find_upgrade_slot_node(upgrade_id: String) -> Control:
	if _item_icons_grid == null:
		return null
	var last_filled: Control = null
	for ch: Node in _item_icons_grid.get_children():
		if not (ch is Control):
			continue
		var ctrl := ch as Control
		var meta_id: String = str(ctrl.get_meta("upgrade_id", ""))
		if not meta_id.is_empty():
			last_filled = ctrl
			if meta_id == upgrade_id:
				return ctrl
	return last_filled


func get_upgrade_slot_screen_center(upgrade_id: String) -> Vector2:
	var slot: Control = _find_upgrade_slot_node(upgrade_id)
	if slot != null:
		var sz: Vector2 = slot.size if slot.size.x > 1.0 else ICON_SLOT_SIZE
		return slot.global_position + sz * 0.5
	if _item_icons_grid != null:
		return _item_icons_grid.global_position + ICON_SLOT_SIZE * 0.5
	return Vector2(44.0, 60.0)


func pulse_upgrade_slot(upgrade_id: String) -> void:
	var slot: Control = _find_upgrade_slot_node(upgrade_id)
	if slot == null or not is_instance_valid(slot):
		return
	slot.pivot_offset = (slot.size if slot.size.x > 1.0 else ICON_SLOT_SIZE) * 0.5
	slot.scale = Vector2(1.45, 1.45)
	slot.modulate = Color(1.6, 1.5, 1.0, 1.0)
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(slot, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(slot, "modulate", Color.WHITE, 0.24)
