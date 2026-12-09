extends Control
## Scène de diagnostic Bootstrap : rejoint les slots J1/J2 via InputRouter.try_join
## et affiche en direct l'état des entrées de chaque combattant.

@onready var _header_label: Label = $MarginContainer/VBoxContainer/HeaderLabel
@onready var _status_label: Label = $MarginContainer/VBoxContainer/StatusLabel
@onready var _slot_labels: Array[Label] = [
	$MarginContainer/VBoxContainer/SlotsContainer/Slot0Label,
	$MarginContainer/VBoxContainer/SlotsContainer/Slot1Label,
]


func _ready() -> void:
	_update_header()
	if not InputRouter.device_disconnected.is_connected(_on_device_disconnected):
		InputRouter.device_disconnected.connect(_on_device_disconnected)
	if not LocaleManager.locale_changed.is_connected(_on_locale_changed):
		LocaleManager.locale_changed.connect(_on_locale_changed)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_ESCAPE:
			InputRouter.unassign(0)
			InputRouter.unassign(1)
			_status_label.text = "Slots réinitialisés (ESC)."
			return

	var joined_slot: int = InputRouter.try_join(event)
	if joined_slot != -1:
		var device: String = InputRouter.get_device(joined_slot)
		_status_label.text = "J%d rejoint : %s" % [joined_slot + 1, device]


func _physics_process(_delta: float) -> void:
	for slot: int in range(InputRouter.SLOT_COUNT):
		_slot_labels[slot].text = _format_slot(slot)


func _format_slot(slot: int) -> String:
	var slot_key: String = "SLOT_P1" if slot == 0 else "SLOT_P2"
	var device: String = InputRouter.get_device(slot)
	var device_text: String = tr("JOIN_WAITING") if device.is_empty() else device
	var lines: PackedStringArray = PackedStringArray([
		"%s — %s" % [tr(slot_key), device_text],
	])

	var fighter_input: FighterInput = InputRouter.get_input(slot)
	if fighter_input == null:
		return "\n".join(lines)

	lines.append("move: (%.2f, %.2f)" % [fighter_input.move.x, fighter_input.move.y])
	for action: StringName in FighterInput.ACTIONS:
		var pressed_flag: String = "ON " if fighter_input.is_pressed(action) else "---"
		var buf_flag: String = "[BUF]" if fighter_input.buffered(action) else ""
		lines.append("%-18s %s %s" % [String(action), pressed_flag, buf_flag])

	return "\n".join(lines)


func _update_header() -> void:
	_header_label.text = "%s — %s  [ESC: reset]" % [tr("GAME_TITLE"), tr("JOIN_PROMPT")]


func _on_device_disconnected(slot: int) -> void:
	_status_label.text = "Périphérique débranché sur J%d" % (slot + 1)


func _on_locale_changed(_new_locale: String) -> void:
	_update_header()
