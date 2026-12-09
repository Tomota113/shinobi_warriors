class_name TouchControls
extends Control
## Commandes tactiles multitouch (DESIGN.md §2 et §5.7), pour le joueur dont le périphérique est "touch".
## - Gauche : joystick flottant 360° (pousser vers le haut = saut), bouton de descente rapide,
##   bouton Étoile (éveil ou ultime) qui n'apparaît que quand le chakra est plein.
## - Droite : grille 2 × 3 (Dash | SP / Charge | Garde / Projectile | Mêlée) et SP2 au-dessus.
## Elles n'écrivent que dans InputRouter (set_touch_move / set_touch_action), comme une manette.

const JOY_RADIUS: float = 38.0
const JOY_KNOB_RADIUS: float = 16.0
const JOY_DEADZONE: float = 0.15
const JOY_ZONE_RATIO: float = 0.42
const JUMP_PRESS_Y: float = -0.55
const JUMP_RELEASE_Y: float = -0.35
const BUTTON_RADIUS: float = 22.0
const BUTTON_GAP: float = 6.0
const MARGIN: float = 14.0
const SMALL_RADIUS: float = 16.0
const FONT_SIZE: int = 8

const COLOR_FILL: Color = Color(0.08, 0.10, 0.18, 0.40)
const COLOR_FILL_PRESSED: Color = Color(0.98, 0.80, 0.30, 0.55)
const COLOR_RING: Color = Color(0.93, 0.92, 0.86, 0.55)
const COLOR_TEXT: Color = Color(0.97, 0.96, 0.92, 0.9)
const COLOR_STAR: Color = Color(1.0, 0.82, 0.25, 0.95)

## Grille de droite : [action, clé de libellé, colonne (0 = gauche), ligne (0 = haut)].
const GRID: Array = [
	[&"chakra_dash", "TOUCH_DASH", 0, 0],
	[&"jutsu_sp1", "TOUCH_SP", 1, 0],
	[&"chakra_charge", "TOUCH_CHARGE", 0, 1],
	[&"guard_kawarimi", "TOUCH_GUARD", 1, 1],
	[&"attack_projectile", "TOUCH_SHOT", 0, 2],
	[&"attack_melee", "TOUCH_HIT", 1, 2],
]

## Combattant contrôlé (pour afficher l'Étoile quand son chakra est plein).
var fighter: Fighter

var _router: Node
## Boutons : action -> { center: Vector2, radius: float, label: String }.
var _buttons: Dictionary = {}
var _joy_rest: Vector2 = Vector2.ZERO
var _joy_origin: Vector2 = Vector2.ZERO
var _joy_vector: Vector2 = Vector2.ZERO
var _joy_touch: int = -1
var _jump_held: bool = false
## Doigt -> action du bouton qu'il presse.
var _button_touches: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_router = get_node("/root/InputRouter")
	get_viewport().size_changed.connect(_layout)
	visibility_changed.connect(release_all)
	_layout()


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


## Relâche tous les doigts (pause, reprise, masquage) : aucune action ne doit rester enfoncée.
func release_all() -> void:
	_joy_touch = -1
	_joy_vector = Vector2.ZERO
	_joy_origin = _joy_rest
	_jump_held = false
	_button_touches.clear()
	_push_state()


func is_star_visible() -> bool:
	return fighter != null and fighter.is_chakra_full()


## Centre et rayon d'un bouton (pour les tests et le dessin).
func get_button_center(action: StringName) -> Vector2:
	return (_buttons[action] as Dictionary)["center"]


func get_joystick_rest() -> Vector2:
	return _joy_rest


func _view_size() -> Vector2:
	return get_viewport_rect().size


func _layout() -> void:
	var view: Vector2 = _view_size()
	_buttons.clear()
	var step: float = BUTTON_RADIUS * 2.0 + BUTTON_GAP
	var right_col_x: float = view.x - MARGIN - BUTTON_RADIUS
	var bottom_row_y: float = view.y - MARGIN - BUTTON_RADIUS
	for entry: Array in GRID:
		var col: int = entry[2]
		var row: int = entry[3]
		var center: Vector2 = Vector2(right_col_x - step * float(1 - col), bottom_row_y - step * float(2 - row))
		_buttons[entry[0]] = {"center": center, "radius": BUTTON_RADIUS, "label": entry[1]}
	var grid_top: float = bottom_row_y - step * 2.0 - BUTTON_RADIUS
	_buttons[&"jutsu_sp2"] = {"center": Vector2(right_col_x, grid_top - BUTTON_GAP - SMALL_RADIUS), "radius": SMALL_RADIUS, "label": "TOUCH_SP2"}

	_joy_rest = Vector2(MARGIN + JOY_RADIUS + 10.0, view.y - MARGIN - JOY_RADIUS - 6.0)
	if _joy_touch == -1:
		_joy_origin = _joy_rest
	_buttons[&"fast_drop"] = {"center": _joy_rest + Vector2(JOY_RADIUS + SMALL_RADIUS + 18.0, 14.0), "radius": SMALL_RADIUS, "label": ""}
	_buttons[&"awaken_ultimate"] = {"center": _joy_rest + Vector2(0.0, -JOY_RADIUS - 44.0), "radius": BUTTON_RADIUS, "label": ""}


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if get_tree().paused:
		if not _button_touches.is_empty() or _joy_touch != -1:
			release_all()
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			_on_touch_down(touch.index, touch.position)
		else:
			_on_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		_on_touch_move(drag.index, drag.position)


func _on_touch_down(index: int, pos: Vector2) -> void:
	var action: StringName = _button_at(pos)
	if action != &"":
		_button_touches[index] = action
	elif _joy_touch == -1 and pos.x < _view_size().x * JOY_ZONE_RATIO and pos.y > _view_size().y * 0.3:
		# Joystick flottant : il se place sous le doigt, dans la moitié basse gauche.
		_joy_touch = index
		_joy_origin = pos
		_joy_vector = Vector2.ZERO
	else:
		return
	_push_state()


func _on_touch_move(index: int, pos: Vector2) -> void:
	if index == _joy_touch:
		var offset: Vector2 = (pos - _joy_origin) / JOY_RADIUS
		_joy_vector = offset.limit_length(1.0) if offset.length() >= JOY_DEADZONE else Vector2.ZERO
		_push_state()
	elif _button_touches.has(index):
		# Glisser d'un bouton à l'autre change d'action (pratique pour enchaîner).
		var action: StringName = _button_at(pos)
		if action != &"" and action != _button_touches[index]:
			_button_touches[index] = action
			_push_state()


func _on_touch_up(index: int) -> void:
	if index == _joy_touch:
		_joy_touch = -1
		_joy_vector = Vector2.ZERO
		_joy_origin = _joy_rest
	elif not _button_touches.erase(index):
		return
	_push_state()


func _button_at(pos: Vector2) -> StringName:
	for action: StringName in _buttons.keys():
		if action == &"awaken_ultimate" and not is_star_visible():
			continue
		var b: Dictionary = _buttons[action]
		# Zone de toucher un peu plus large que le dessin, pour les gros doigts.
		if pos.distance_to(b["center"]) <= float(b["radius"]) + BUTTON_GAP * 0.5:
			return action
	return &""


func _push_state() -> void:
	if _router == null:
		return
	# Saut : pousser le joystick vers le haut (avec hystérésis pour ne pas sauter en boucle).
	if _jump_held:
		_jump_held = _joy_vector.y < JUMP_RELEASE_Y
	else:
		_jump_held = _joy_vector.y < JUMP_PRESS_Y
	_router.set_touch_move(_joy_vector)
	for action: StringName in FighterInput.ACTIONS:
		var pressed: bool = _button_touches.values().has(action)
		if action == &"jump":
			pressed = pressed or _jump_held
		_router.set_touch_action(action, pressed)


func _draw() -> void:
	var font: Font = FighterHUDPanel._ensure_font()
	var held: Array = _button_touches.values()

	# Joystick.
	draw_circle(_joy_origin, JOY_RADIUS, COLOR_FILL)
	draw_arc(_joy_origin, JOY_RADIUS, 0.0, TAU, 32, COLOR_RING, 1.5)
	var knob: Vector2 = _joy_origin + _joy_vector * JOY_RADIUS
	draw_circle(knob, JOY_KNOB_RADIUS, COLOR_FILL_PRESSED if _joy_touch != -1 else COLOR_RING)

	for action: StringName in _buttons.keys():
		if action == &"awaken_ultimate" and not is_star_visible():
			continue
		var b: Dictionary = _buttons[action]
		var center: Vector2 = b["center"]
		var radius: float = b["radius"]
		draw_circle(center, radius, COLOR_FILL_PRESSED if held.has(action) else COLOR_FILL)
		draw_arc(center, radius, 0.0, TAU, 28, COLOR_STAR if action == &"awaken_ultimate" else COLOR_RING, 1.5)
		match action:
			&"awaken_ultimate":
				draw_colored_polygon(_star_points(center, radius * 0.7, radius * 0.3), COLOR_STAR)
			&"fast_drop":
				draw_colored_polygon(PackedVector2Array([center + Vector2(-7, -4), center + Vector2(7, -4), center + Vector2(0, 7)]), COLOR_TEXT)
			_:
				var text: String = tr(String(b["label"]))
				draw_string(font, center + Vector2(-radius, 3.0), text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, FONT_SIZE, COLOR_TEXT)


static func _star_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(10):
		var r: float = outer if i % 2 == 0 else inner
		var a: float = -PI / 2.0 + float(i) * PI / 5.0
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts
