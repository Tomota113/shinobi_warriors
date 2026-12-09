class_name FighterInput
extends RefCounted
## Représente l'état des entrées logiques d'un combattant pour le tick courant,
## avec un buffer d'inputs de 8 ticks. Rempli par InputRouter ou par une IA.

const ACTIONS: Array[StringName] = [
	&"jump",
	&"fast_drop",
	&"attack_melee",
	&"attack_projectile",
	&"chakra_charge",
	&"guard_kawarimi",
	&"chakra_dash",
	&"jutsu_sp1",
	&"jutsu_sp2",
	&"awaken_ultimate",
	&"tag_swap",
]

const BUFFER_TICKS: int = 8

var move: Vector2 = Vector2.ZERO

var _current: Dictionary = {}
var _previous: Dictionary = {}
var _last_pressed_tick: Dictionary = {}
var _tick: int = 0


func _init() -> void:
	for action: StringName in ACTIONS:
		_current[action] = false
		_previous[action] = false
		_last_pressed_tick[action] = -1


## Démarre un nouveau tick : archive l'état précédent et remet à zéro les entrées courantes.
func begin_tick() -> void:
	_tick += 1
	for action: StringName in ACTIONS:
		_previous[action] = _current[action]
		_current[action] = false
	move = Vector2.ZERO


## Définit l'état d'une action pour le tick courant et alimente le buffer sur front montant.
func set_action(action: StringName, pressed: bool) -> void:
	if not _current.has(action):
		push_warning("FighterInput: action inconnue '%s'" % String(action))
		return
	_current[action] = pressed
	if pressed and not bool(_previous[action]):
		_last_pressed_tick[action] = _tick


## Définit le vecteur de déplacement (borné à la norme 1.0, analogique conservé).
func set_move(v: Vector2) -> void:
	move = v.limit_length(1.0)


func is_pressed(action: StringName) -> bool:
	return bool(_current.get(action, false))


func is_just_pressed(action: StringName) -> bool:
	return bool(_current.get(action, false)) and not bool(_previous.get(action, false))


func is_just_released(action: StringName) -> bool:
	return not bool(_current.get(action, false)) and bool(_previous.get(action, false))


## Retourne true si l'action a été pressée au cours des BUFFER_TICKS derniers ticks.
func buffered(action: StringName) -> bool:
	var last: int = int(_last_pressed_tick.get(action, -1))
	return last >= 0 and (_tick - last) <= BUFFER_TICKS


## Consomme l'entrée bufferisée pour éviter un double déclenchement.
func consume(action: StringName) -> void:
	if _last_pressed_tick.has(action):
		_last_pressed_tick[action] = -1


## Réinitialise complètement l'état et les buffers.
func reset() -> void:
	_tick = 0
	move = Vector2.ZERO
	for action: StringName in ACTIONS:
		_current[action] = false
		_previous[action] = false
		_last_pressed_tick[action] = -1
