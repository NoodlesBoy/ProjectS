extends CanvasLayer

signal acknowledged()

@onready var _gen_label: Label = %GenLabel
@onready var _title_label: Label = %TitleLabel
@onready var _item_label: Label = %ItemLabel
@onready var _desc_label: Label = %DescLabel
@onready var _confirm_btn: Button = %ConfirmButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	_confirm_btn.mouse_entered.connect(_on_hover)
	if has_node("/root/CampaignProgress"):
		get_node("/root/CampaignProgress").call("apply_font_scale_to_tree", self)


func show_upgrade(gen_label: String, title: String, item_name: String, description: String) -> void:
	_gen_label.text = L10n.t(gen_label)
	_title_label.text = L10n.t(title)
	_item_label.text = L10n.t("Vật phẩm thu hồi: %s") % L10n.t(item_name)
	_desc_label.text = L10n.t(description)
	visible = true
	AudioManager.play_sfx("perm_upgrade", 0.0)
	_confirm_btn.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("confirm"):
		get_viewport().set_input_as_handled()
		_on_confirm_pressed()


func _on_confirm_pressed() -> void:
	AudioManager.play_ui("ui_click")
	visible = false
	acknowledged.emit()


func cancel() -> void:
	if _confirm_btn != null and _confirm_btn.has_focus():
		_confirm_btn.release_focus()
	visible = false


func _on_hover() -> void:
	AudioManager.play_ui("ui_hover")
