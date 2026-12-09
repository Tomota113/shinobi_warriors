extends Node2D
## Menu principal : J1 et J2 rejoignent en appuyant sur un bouton de leur périphérique
## (DESIGN.md §5.7), puis choix de la difficulté de l'IA et de la langue.
## Si J2 n'a pas rejoint, l'IA le contrôle.

const BATTLE_SCENE_PATH: String = "res://scenes/battle/Battle.tscn"
const ARENA_SCENE: PackedScene = preload("res://scenes/arenas/KazaDake.tscn")
const DIFFICULTIES: Array[String] = ["easy", "normal", "hard", "very_hard"]
const DIFFICULTY_KEYS: Array[String] = ["DIFF_EASY", "DIFF_NORMAL", "DIFF_HARD", "DIFF_VERY_HARD"]
const LANGUAGES: Array[String] = ["fr", "en"]
const LANGUAGE_KEYS: Array[String] = ["LANG_FR", "LANG_EN"]
const COLOR_TITLE: Color = Color(0.98, 0.80, 0.30, 1.0)
const COLOR_TEXT: Color = Color(0.93, 0.92, 0.86, 1.0)
const COLOR_DIM: Color = Color(0.60, 0.64, 0.72, 1.0)
const COLOR_P1: Color = Color(0.35, 0.65, 1.0, 1.0)
const COLOR_P2: Color = Color(1.0, 0.42, 0.40, 1.0)

var menu: PixelMenu
var _overlay: Control
var _router: Node
var _game_state: Node
var _locale: Node


func _ready() -> void:
	_router = get_node("/root/InputRouter")
	_game_state = get_node("/root/GameState")
	_locale = get_node("/root/LocaleManager")

	var arena: Arena = ARENA_SCENE.instantiate() as Arena
	add_child(arena)
	var cam: Camera2D = Camera2D.new()
	var spawn_y: float = arena.get_spawn_position(0).y
	cam.position = Vector2(arena.get_bounds().get_center().x, spawn_y - 140.0)
	add_child(cam)
	cam.make_current()

	var ui: CanvasLayer = CanvasLayer.new()
	add_child(ui)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.07, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	ui.add_child(_overlay)

	menu = PixelMenu.new()
	menu.custom_minimum_size = Vector2(230.0, 0.0)
	ui.add_child(menu)
	menu.set_items([
		{"id": &"fight", "label": "MENU_FIGHT"},
		{"id": &"difficulty", "label": "MENU_DIFFICULTY", "values": DIFFICULTY_KEYS,
			"value_index": maxi(0, DIFFICULTIES.find(String(_game_state.difficulty)))},
		{"id": &"language", "label": "MENU_LANGUAGE", "values": LANGUAGE_KEYS,
			"value_index": maxi(0, LANGUAGES.find(String(_game_state.language)))},
	])
	menu.position = Vector2((_screen_width() - menu.size.x) * 0.5, 228.0)
	menu.activated.connect(_on_menu_activated)
	menu.value_changed.connect(_on_value_changed)

	_router.slot_assigned.connect(_on_slots_changed.unbind(2))
	_router.slot_unassigned.connect(_on_slots_changed.unbind(1))


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
			_router.unassign(0)
			_router.unassign(1)
			get_viewport().set_input_as_handled()
			return
	# Le premier appui d'un périphérique libre sert à rejoindre : il ne doit pas aussi valider le menu.
	if int(_router.try_join(event)) != -1:
		get_viewport().set_input_as_handled()


func start_battle() -> void:
	if String(_router.get_device(0)).is_empty():
		# Sur téléphone, J1 joue au tactile par défaut ; sur PC, au clavier.
		_router.assign(0, "touch" if DisplayServer.is_touchscreen_available() else "keyboard_left")
	var j2_human: bool = not String(_router.get_device(1)).is_empty()
	_game_state.match_ai_slots[0] = false
	_game_state.match_ai_slots[1] = not j2_human
	_game_state.save_data()
	get_tree().change_scene_to_file(BATTLE_SCENE_PATH)


func _on_menu_activated(item_id: StringName) -> void:
	if item_id == &"fight":
		start_battle()


func _on_value_changed(item_id: StringName, value_index: int) -> void:
	match item_id:
		&"difficulty":
			_game_state.difficulty = DIFFICULTIES[value_index]
		&"language":
			_game_state.language = LANGUAGES[value_index]
			_locale.set_locale(LANGUAGES[value_index])
	_game_state.save_data()
	menu.queue_redraw()
	_overlay.queue_redraw()


func _on_slots_changed() -> void:
	_overlay.queue_redraw()


func _device_label(device: String) -> String:
	if device == "keyboard_left":
		return tr("DEVICE_KB_LEFT")
	if device == "keyboard_right":
		return tr("DEVICE_KB_RIGHT")
	if device == "touch":
		return tr("DEVICE_TOUCH")
	if device.begins_with("joypad:"):
		return tr("DEVICE_JOYPAD_FMT") % (int(device.substr(7)) + 1)
	return device


func _screen_width() -> float:
	return get_viewport().get_visible_rect().size.x


func _draw_overlay() -> void:
	var font: Font = FighterHUDPanel._ensure_font()
	var w: float = _screen_width()
	_overlay.draw_string(font, Vector2(0.0, 60.0), tr("GAME_TITLE").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 24, COLOR_TITLE)
	_overlay.draw_string(font, Vector2(0.0, 84.0), tr("JOIN_PROMPT"), HORIZONTAL_ALIGNMENT_CENTER, w, 10, COLOR_DIM)
	for slot: int in range(2):
		var box: Rect2 = Rect2(w * 0.5 - 250.0 + 300.0 * slot, 108.0, 200.0, 92.0)
		var accent: Color = COLOR_P1 if slot == 0 else COLOR_P2
		_overlay.draw_rect(box, Color(0.05, 0.07, 0.12, 0.85))
		_overlay.draw_rect(box, accent, false, 2.0)
		_overlay.draw_string(font, box.position + Vector2(0.0, 26.0), tr("SLOT_P1" if slot == 0 else "SLOT_P2"), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 20, accent)
		var device: String = String(_router.get_device(slot))
		var text: String
		var color: Color = COLOR_TEXT
		if not device.is_empty():
			text = _device_label(device)
		elif slot == 1:
			text = "%s  (%s)" % [tr("JOIN_CPU"), tr(DIFFICULTY_KEYS[menu.get_value_index(&"difficulty")])]
			color = COLOR_DIM
		else:
			text = tr("JOIN_PRESS")
			color = COLOR_DIM
		_overlay.draw_string(font, box.position + Vector2(0.0, 60.0), text, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 10, color)
	_overlay.draw_string(font, Vector2(0.0, 348.0), "%s   ·   %s : %d" % [tr("MAIN_HINT"), "Ryo", int(_game_state.ryo)], HORIZONTAL_ALIGNMENT_CENTER, w, 10, COLOR_DIM)
