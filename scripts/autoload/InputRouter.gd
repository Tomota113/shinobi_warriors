extends Node
## Routeur d'entrées multi-joueurs (2 slots : J1 = 0, J2 = 1).
## Pas de class_name : ce script est enregistré comme autoload InputRouter.
##
## Périphériques supportés :
##   - "keyboard_left"  : côté gauche du clavier partagé (touches physiques, AZERTY/QWERTY)
##   - "keyboard_right" : côté droit du clavier partagé (flèches + pavé numérique)
##   - "joypad:<id>"    : manette connectée d'identifiant Godot <id>
##   - "touch"          : contrôles tactiles (remplis via set_touch_move / set_touch_action)
##
## Mapping clavier partagé (physical_keycode) — DESIGN.md §5.7 :
##   keyboard_left (J1 par défaut) :
##     Déplacement       : W (Haut / Z en AZERTY), S (Bas), A (Gauche / Q en AZERTY), D (Droite)
##     attack_melee      : F    | attack_projectile : G    | jutsu_sp1      : H
##     chakra_charge     : V    | guard_kawarimi    : B    | chakra_dash    : N
##     tag_swap          : R    | awaken_ultimate   : T    | jutsu_sp2      : Y
##     jump              : Space| fast_drop         : C
##   keyboard_right (J2 par défaut) :
##     Déplacement       : Flèches Haut / Bas / Gauche / Droite
##     attack_melee      : Num 4| attack_projectile : Num 5| jutsu_sp1      : Num 6
##     chakra_charge     : Num 1| guard_kawarimi    : Num 2| chakra_dash    : Num 3
##     tag_swap          : Num 7| awaken_ultimate   : Num 8| jutsu_sp2      : Num 9
##     jump              : Num 0| fast_drop         : Num .
##
## Mapping manette standard Godot ("joypad:<id>") :
##   Déplacement         : Stick gauche (JOY_AXIS_LEFT_X / JOY_AXIS_LEFT_Y, deadzone 0.2)
##                         + Croix directionnelle (JOY_BUTTON_DPAD_UP/DOWN/LEFT/RIGHT)
##   jump                : JOY_BUTTON_A (Sud / Croix)
##   guard_kawarimi      : JOY_BUTTON_B (Est / Rond)
##   attack_melee        : JOY_BUTTON_X (Ouest / Carré)
##   attack_projectile   : JOY_BUTTON_Y (Nord / Triangle)
##   chakra_charge       : JOY_BUTTON_LEFT_SHOULDER (L1 / LB)
##   chakra_dash         : JOY_BUTTON_RIGHT_SHOULDER (R1 / RB)
##   jutsu_sp1           : JOY_AXIS_TRIGGER_RIGHT >= 0.5 (R2 / RT)
##   jutsu_sp2           : JOY_AXIS_TRIGGER_LEFT >= 0.5 (L2 / LT)
##   fast_drop           : JOY_BUTTON_LEFT_STICK (L3)
##   awaken_ultimate     : JOY_BUTTON_RIGHT_STICK (R3)
##   tag_swap            : JOY_BUTTON_BACK (Select / Share)

signal device_disconnected(slot: int)
signal device_reconnected(slot: int)
signal slot_assigned(slot: int, device: String)
signal slot_unassigned(slot: int)

const SLOT_COUNT: int = 2
const JOY_DEADZONE: float = 0.2
const JOY_JOIN_DEADZONE: float = 0.5
const TRIGGER_THRESHOLD: float = 0.5

const DEVICE_KB_LEFT: String = "keyboard_left"
const DEVICE_KB_RIGHT: String = "keyboard_right"
const DEVICE_TOUCH: String = "touch"
const DEVICE_JOYPAD_PREFIX: String = "joypad:"

const KB_LEFT_MOVE: Dictionary = {
	&"up": KEY_W,
	&"down": KEY_S,
	&"left": KEY_A,
	&"right": KEY_D,
}

const KB_LEFT_ACTIONS: Dictionary = {
	&"jump": KEY_SPACE,
	&"fast_drop": KEY_C,
	&"attack_melee": KEY_F,
	&"attack_projectile": KEY_G,
	&"chakra_charge": KEY_V,
	&"guard_kawarimi": KEY_B,
	&"chakra_dash": KEY_N,
	&"jutsu_sp1": KEY_H,
	&"jutsu_sp2": KEY_Y,
	&"awaken_ultimate": KEY_T,
	&"tag_swap": KEY_R,
}

const KB_RIGHT_MOVE: Dictionary = {
	&"up": KEY_UP,
	&"down": KEY_DOWN,
	&"left": KEY_LEFT,
	&"right": KEY_RIGHT,
}

const KB_RIGHT_ACTIONS: Dictionary = {
	&"jump": KEY_KP_0,
	&"fast_drop": KEY_KP_PERIOD,
	&"attack_melee": KEY_KP_4,
	&"attack_projectile": KEY_KP_5,
	&"chakra_charge": KEY_KP_1,
	&"guard_kawarimi": KEY_KP_2,
	&"chakra_dash": KEY_KP_3,
	&"jutsu_sp1": KEY_KP_6,
	&"jutsu_sp2": KEY_KP_9,
	&"awaken_ultimate": KEY_KP_8,
	&"tag_swap": KEY_KP_7,
}

const JOY_BUTTON_ACTIONS: Dictionary = {
	&"jump": JOY_BUTTON_A,
	&"guard_kawarimi": JOY_BUTTON_B,
	&"attack_melee": JOY_BUTTON_X,
	&"attack_projectile": JOY_BUTTON_Y,
	&"chakra_charge": JOY_BUTTON_LEFT_SHOULDER,
	&"chakra_dash": JOY_BUTTON_RIGHT_SHOULDER,
	&"fast_drop": JOY_BUTTON_LEFT_STICK,
	&"awaken_ultimate": JOY_BUTTON_RIGHT_STICK,
	&"tag_swap": JOY_BUTTON_BACK,
}

var _slot_devices: Array[String] = []
var _slot_disconnected: Array[bool] = []
var _inputs: Array[FighterInput] = []
var _touch_move: Vector2 = Vector2.ZERO
var _touch_actions: Dictionary = {}
var _kb_left_keys: PackedInt32Array = PackedInt32Array()
var _kb_right_keys: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	_slot_devices.resize(SLOT_COUNT)
	_slot_disconnected.resize(SLOT_COUNT)
	_inputs.resize(SLOT_COUNT)
	for i: int in range(SLOT_COUNT):
		_slot_devices[i] = ""
		_slot_disconnected[i] = false
		_inputs[i] = FighterInput.new()
	for action: StringName in FighterInput.ACTIONS:
		_touch_actions[action] = false
	_kb_left_keys = _collect_keys(KB_LEFT_MOVE, KB_LEFT_ACTIONS)
	_kb_right_keys = _collect_keys(KB_RIGHT_MOVE, KB_RIGHT_ACTIONS)


func _ready() -> void:
	# Continue à lire les périphériques pendant la pause (menus, reconnexion).
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _physics_process(_delta: float) -> void:
	for slot: int in range(SLOT_COUNT):
		if not _slot_devices[slot].is_empty():
			poll_slot(slot)


## Met à jour manuellement le FighterInput d'un slot depuis son périphérique assigné.
func poll_slot(slot: int) -> void:
	if not _is_valid_slot(slot):
		return
	var input: FighterInput = _inputs[slot]
	input.begin_tick()

	var device: String = _slot_devices[slot]
	if device.is_empty() or _slot_disconnected[slot]:
		return

	if device == DEVICE_KB_LEFT:
		_poll_keyboard(input, KB_LEFT_MOVE, KB_LEFT_ACTIONS)
	elif device == DEVICE_KB_RIGHT:
		_poll_keyboard(input, KB_RIGHT_MOVE, KB_RIGHT_ACTIONS)
	elif device == DEVICE_TOUCH:
		_poll_touch(input)
	elif device.begins_with(DEVICE_JOYPAD_PREFIX):
		var joy_id: int = _parse_joypad_id(device)
		if joy_id >= 0:
			_poll_joypad(input, joy_id)


## Assigne un périphérique à un slot (0 ou 1). Retourne false si slot ou périphérique invalide.
func assign(slot: int, device: String) -> bool:
	if not _is_valid_slot(slot):
		push_warning("InputRouter: slot invalide %d" % slot)
		return false
	if not _is_valid_device(device):
		push_warning("InputRouter: périphérique invalide '%s'" % device)
		return false

	var existing_slot: int = find_slot_for_device(device)
	if existing_slot != -1 and existing_slot != slot:
		unassign(existing_slot)

	_slot_devices[slot] = device
	_slot_disconnected[slot] = false
	_inputs[slot].reset()
	slot_assigned.emit(slot, device)
	return true


## Libère un slot et réinitialise son FighterInput.
func unassign(slot: int) -> void:
	if not _is_valid_slot(slot):
		return
	var had_device: bool = not _slot_devices[slot].is_empty()
	_slot_devices[slot] = ""
	_slot_disconnected[slot] = false
	_inputs[slot].reset()
	if had_device:
		slot_unassigned.emit(slot)


func is_slot_disconnected(slot: int) -> bool:
	if not _is_valid_slot(slot):
		return false
	return _slot_disconnected[slot]


func get_device(slot: int) -> String:
	if not _is_valid_slot(slot):
		return ""
	return _slot_devices[slot]


func get_input(slot: int) -> FighterInput:
	if not _is_valid_slot(slot):
		return null
	return _inputs[slot]


func find_slot_for_device(device: String) -> int:
	if device.is_empty():
		return -1
	for slot: int in range(SLOT_COUNT):
		if _slot_devices[slot] == device:
			return slot
	return -1


## Si event provient d'un périphérique non assigné, l'assigne au premier slot libre et le renvoie (sinon -1).
func try_join(event: InputEvent) -> int:
	var device: String = _resolve_event_device(event)
	if device.is_empty():
		return -1
	if find_slot_for_device(device) != -1:
		return -1
	for slot: int in range(SLOT_COUNT):
		if _slot_devices[slot].is_empty():
			if assign(slot, device):
				return slot
			return -1
	return -1


func set_touch_move(v: Vector2) -> void:
	_touch_move = v.limit_length(1.0)


## Relâche tout le tactile (joystick et boutons).
func clear_touch() -> void:
	_touch_move = Vector2.ZERO
	for action: StringName in _touch_actions.keys():
		_touch_actions[action] = false


func set_touch_action(action: StringName, pressed: bool) -> void:
	if _touch_actions.has(action):
		_touch_actions[action] = pressed


func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	var device: String = "%s%d" % [DEVICE_JOYPAD_PREFIX, device_id]
	var slot: int = find_slot_for_device(device)
	if slot == -1:
		return
	if connected:
		if _slot_disconnected[slot]:
			_slot_disconnected[slot] = false
			_inputs[slot].reset()
			device_reconnected.emit(slot)
	else:
		if not _slot_disconnected[slot]:
			_slot_disconnected[slot] = true
			_inputs[slot].reset()
			device_disconnected.emit(slot)


func _poll_keyboard(input: FighterInput, move_map: Dictionary, action_map: Dictionary) -> void:
	var dir: Vector2 = Vector2.ZERO
	if Input.is_physical_key_pressed(int(move_map[&"left"])):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(int(move_map[&"right"])):
		dir.x += 1.0
	if Input.is_physical_key_pressed(int(move_map[&"up"])):
		dir.y -= 1.0
	if Input.is_physical_key_pressed(int(move_map[&"down"])):
		dir.y += 1.0
	input.set_move(dir)

	for action: StringName in FighterInput.ACTIONS:
		var keycode: int = int(action_map.get(action, KEY_NONE))
		input.set_action(action, keycode != KEY_NONE and Input.is_physical_key_pressed(keycode))


func _poll_joypad(input: FighterInput, joy_id: int) -> void:
	var axis_x: float = Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_X)
	var axis_y: float = Input.get_joy_axis(joy_id, JOY_AXIS_LEFT_Y)
	var stick: Vector2 = Vector2(
		axis_x if absf(axis_x) >= JOY_DEADZONE else 0.0,
		axis_y if absf(axis_y) >= JOY_DEADZONE else 0.0
	)

	var dpad: Vector2 = Vector2.ZERO
	if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_LEFT):
		dpad.x -= 1.0
	if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_RIGHT):
		dpad.x += 1.0
	if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_UP):
		dpad.y -= 1.0
	if Input.is_joy_button_pressed(joy_id, JOY_BUTTON_DPAD_DOWN):
		dpad.y += 1.0

	input.set_move(dpad if dpad != Vector2.ZERO else stick)

	for action: StringName in JOY_BUTTON_ACTIONS.keys():
		var button: int = int(JOY_BUTTON_ACTIONS[action])
		input.set_action(action, Input.is_joy_button_pressed(joy_id, button as JoyButton))

	input.set_action(&"jutsu_sp1", Input.get_joy_axis(joy_id, JOY_AXIS_TRIGGER_RIGHT) >= TRIGGER_THRESHOLD)
	input.set_action(&"jutsu_sp2", Input.get_joy_axis(joy_id, JOY_AXIS_TRIGGER_LEFT) >= TRIGGER_THRESHOLD)


func _poll_touch(input: FighterInput) -> void:
	input.set_move(_touch_move)
	for action: StringName in FighterInput.ACTIONS:
		input.set_action(action, bool(_touch_actions.get(action, false)))


func _resolve_event_device(event: InputEvent) -> String:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return ""
		var code: int = int(key_event.physical_keycode)
		if code in _kb_left_keys:
			return DEVICE_KB_LEFT
		if code in _kb_right_keys:
			return DEVICE_KB_RIGHT
		return ""
	if event is InputEventJoypadButton:
		var btn_event: InputEventJoypadButton = event as InputEventJoypadButton
		if btn_event.pressed:
			return "%s%d" % [DEVICE_JOYPAD_PREFIX, btn_event.device]
		return ""
	if event is InputEventJoypadMotion:
		var motion_event: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(motion_event.axis_value) >= JOY_JOIN_DEADZONE:
			return "%s%d" % [DEVICE_JOYPAD_PREFIX, motion_event.device]
		return ""
	if event is InputEventScreenTouch:
		var touch_event: InputEventScreenTouch = event as InputEventScreenTouch
		if touch_event.pressed:
			return DEVICE_TOUCH
		return ""
	return ""


func _is_valid_slot(slot: int) -> bool:
	return slot >= 0 and slot < SLOT_COUNT


func _is_valid_device(device: String) -> bool:
	if device == DEVICE_KB_LEFT or device == DEVICE_KB_RIGHT or device == DEVICE_TOUCH:
		return true
	if device.begins_with(DEVICE_JOYPAD_PREFIX):
		return _parse_joypad_id(device) >= 0
	return false


func _parse_joypad_id(device: String) -> int:
	var suffix: String = device.substr(DEVICE_JOYPAD_PREFIX.length())
	if suffix.is_valid_int():
		var id: int = int(suffix)
		if id >= 0:
			return id
	return -1


func _collect_keys(move_map: Dictionary, action_map: Dictionary) -> PackedInt32Array:
	var keys: PackedInt32Array = PackedInt32Array()
	for v: Variant in move_map.values():
		keys.append(int(v))
	for v: Variant in action_map.values():
		keys.append(int(v))
	return keys
