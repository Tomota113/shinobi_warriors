extends Control
## Scène de diagnostic Bootstrap : rejoint les slots J1/J2 via InputRouter.try_join
## et affiche en direct l'état des entrées de chaque combattant.

const BATTLE_SCENE_PATH: String = "res://scenes/battle/Battle.tscn"

@onready var _header_label: Label = $MarginContainer/VBoxContainer/HeaderLabel
@onready var _status_label: Label = $MarginContainer/VBoxContainer/StatusLabel
@onready var _slot_labels: Array[Label] = [
	$MarginContainer/VBoxContainer/SlotsContainer/Slot0Label,
	$MarginContainer/VBoxContainer/SlotsContainer/Slot1Label,
]


var _p1_ready_for_launch: bool = false


func _ready() -> void:
	_update_header()
	if not InputRouter.device_disconnected.is_connected(_on_device_disconnected):
		InputRouter.device_disconnected.connect(_on_device_disconnected)
	if not InputRouter.device_reconnected.is_connected(_on_device_reconnected):
		InputRouter.device_reconnected.connect(_on_device_reconnected)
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

	var p1_connected: bool = (
		not InputRouter.get_device(0).is_empty()
		and not InputRouter.is_slot_disconnected(0)
	)
	if not p1_connected:
		_p1_ready_for_launch = false
		return

	var p1_input: FighterInput = InputRouter.get_input(0)
	if p1_input == null:
		return
	if not _p1_ready_for_launch:
		if not p1_input.is_pressed(&"attack_melee"):
			_p1_ready_for_launch = true
	elif p1_input.is_just_pressed(&"attack_melee"):
		get_tree().change_scene_to_file(BATTLE_SCENE_PATH)


func _format_slot(slot: int) -> String:
	var slot_key: String = "SLOT_P1" if slot == 0 else "SLOT_P2"
	var device: String = InputRouter.get_device(slot)
	var device_text: String = tr("JOIN_WAITING") if device.is_empty() else device
	if not device.is_empty() and InputRouter.is_slot_disconnected(slot):
		device_text = "%s (déconnecté)" % device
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
	_header_label.text = "%s — %s  [J1 attack_melee: Combat | ESC: reset]" % [tr("GAME_TITLE"), tr("JOIN_PROMPT")]


func _on_device_disconnected(slot: int) -> void:
	_status_label.text = "Périphérique débranché sur J%d (slot réservé)" % (slot + 1)


func _on_device_reconnected(slot: int) -> void:
	_status_label.text = "Périphérique rebranché sur J%d" % (slot + 1)


func _on_locale_changed(_new_locale: String) -> void:
	_update_header()
