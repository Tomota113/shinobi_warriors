class_name PixelMenu
extends Control
## Menu vertical en pixel art, utilisable au clavier (J1 et J2), à la manette et à la souris.
## Il fonctionne aussi quand le jeu est en pause (process_mode ALWAYS).
## Entrées : actions ui_* de Godot (flèches, Entrée, Espace, croix et bouton A des manettes),
## complétées au démarrage par ZQSD et F (J1) et Num 4 / Num 0 (J2), en touches physiques.

signal activated(item_id: StringName)
signal value_changed(item_id: StringName, value_index: int)

const ROW_H: float = 18.0
const PAD: float = 8.0
const FONT_SIZE: int = 10
const COLOR_BG: Color = Color(0.05, 0.07, 0.12, 0.88)
const COLOR_TEXT: Color = Color(0.93, 0.92, 0.86, 1.0)
const COLOR_SELECTED: Color = Color(0.98, 0.80, 0.30, 1.0)
const COLOR_DIM: Color = Color(0.55, 0.58, 0.66, 1.0)

static var _bindings_done: bool = false

## Titre affiché au-dessus des options (clé de traduction ou texte déjà traduit).
var title: String = "":
	set(value):
		title = value
		_resize_to_content()
## Ligne d'information sous le titre (texte déjà traduit).
var subtitle: String = "":
	set(value):
		subtitle = value
		_resize_to_content()
var selected: int = 0
## Chaque entrée : { id: StringName, label: String (clé), values: Array[String] (clés, optionnel), value_index: int }
var _items: Array[Dictionary] = []
var _row_rects: Array[Rect2] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	ensure_ui_bindings()


func set_items(items: Array[Dictionary]) -> void:
	_items = items
	selected = clampi(selected, 0, maxi(0, _items.size() - 1))
	_resize_to_content()
	queue_redraw()


func get_value_index(item_id: StringName) -> int:
	for item: Dictionary in _items:
		if item["id"] == item_id:
			return int(item.get("value_index", 0))
	return -1


func set_value_index(item_id: StringName, value_index: int) -> void:
	for item: Dictionary in _items:
		if item["id"] == item_id:
			item["value_index"] = value_index
	queue_redraw()


func move_selection(step: int) -> void:
	if _items.is_empty():
		return
	selected = posmod(selected + step, _items.size())
	_sfx(&"ui_move")
	queue_redraw()


func change_value(step: int) -> void:
	if _items.is_empty():
		return
	var item: Dictionary = _items[selected]
	var values: Array = item.get("values", [])
	if values.is_empty():
		return
	item["value_index"] = posmod(int(item.get("value_index", 0)) + step, values.size())
	_sfx(&"ui_move")
	value_changed.emit(item["id"], int(item["value_index"]))
	queue_redraw()


func activate() -> void:
	if _items.is_empty():
		return
	var item: Dictionary = _items[selected]
	if not (item.get("values", []) as Array).is_empty():
		change_value(1)
		return
	_sfx(&"ui_select")
	activated.emit(item["id"])


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _items.is_empty():
		return
	if event.is_action_pressed(&"ui_up", true):
		move_selection(-1)
	elif event.is_action_pressed(&"ui_down", true):
		move_selection(1)
	elif event.is_action_pressed(&"ui_left", true):
		change_value(-1)
	elif event.is_action_pressed(&"ui_right", true):
		change_value(1)
	elif event.is_action_pressed(&"ui_accept"):
		activate()
	else:
		return
	get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hovered: int = _row_at((event as InputEventMouseMotion).position)
		if hovered >= 0 and hovered != selected:
			selected = hovered
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var row: int = _row_at(mb.position)
			if row >= 0:
				selected = row
				activate()
				accept_event()


func _row_at(pos: Vector2) -> int:
	for i: int in range(_row_rects.size()):
		if _row_rects[i].has_point(pos):
			return i
	return -1


func _header_height() -> float:
	var h: float = PAD
	if not title.is_empty():
		h += ROW_H
	if not subtitle.is_empty():
		h += ROW_H * 0.8
	return h


func _resize_to_content() -> void:
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, 200.0), _header_height() + ROW_H * float(_items.size()) + PAD)
	size = custom_minimum_size
	queue_redraw()


func _draw() -> void:
	var font: Font = FighterHUDPanel._ensure_font()
	var w: float = size.x
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_BG)
	draw_rect(Rect2(Vector2.ZERO, size), FighterHUDPanel.COLOR_GOLD_BORDER, false, 1.0)

	var y: float = PAD
	if not title.is_empty():
		draw_string(font, Vector2(0.0, y + 11.0), tr(title), HORIZONTAL_ALIGNMENT_CENTER, w, FONT_SIZE + 2, COLOR_SELECTED)
		y += ROW_H
	if not subtitle.is_empty():
		draw_string(font, Vector2(0.0, y + 8.0), subtitle, HORIZONTAL_ALIGNMENT_CENTER, w, FONT_SIZE, COLOR_DIM)
		y += ROW_H * 0.8

	_row_rects.clear()
	for i: int in range(_items.size()):
		var item: Dictionary = _items[i]
		var rect: Rect2 = Rect2(PAD, y, w - PAD * 2.0, ROW_H - 2.0)
		_row_rects.append(rect)
		var is_sel: bool = i == selected
		if is_sel:
			draw_rect(rect, Color(COLOR_SELECTED, 0.18))
		var text: String = tr(String(item["label"]))
		var values: Array = item.get("values", [])
		if not values.is_empty():
			text += " : < %s >" % tr(String(values[int(item.get("value_index", 0))]))
		var color: Color = COLOR_SELECTED if is_sel else COLOR_TEXT
		draw_string(font, Vector2(rect.position.x, y + 11.0), ("> " if is_sel else "  ") + text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, FONT_SIZE, color)
		y += ROW_H


## Ajoute les touches des joueurs aux actions ui_* (une seule fois, en touches physiques).
static func ensure_ui_bindings() -> void:
	if _bindings_done:
		return
	_bindings_done = true
	var extra: Dictionary = {
		&"ui_up": [KEY_W],
		&"ui_down": [KEY_S],
		&"ui_left": [KEY_A],
		&"ui_right": [KEY_D],
		# Mêlée et saut de J1 (F) et de J2 (Num 4, Num 0) valident aussi.
		&"ui_accept": [KEY_F, KEY_KP_4, KEY_KP_0],
	}
	for action: StringName in extra.keys():
		if not InputMap.has_action(action):
			continue
		for code: int in extra[action]:
			var ev: InputEventKey = InputEventKey.new()
			ev.physical_keycode = code as Key
			InputMap.action_add_event(action, ev)


func _sfx(id: StringName) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", id)
