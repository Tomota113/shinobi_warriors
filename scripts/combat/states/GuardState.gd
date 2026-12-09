class_name GuardState
extends FighterState
## Garde au sol ou en lévitation : maintient l'orientation courante et réduit les dégâts frontaux de 80 %.

var _levitating: bool = false


func enter(prev: StringName) -> void:
	_levitating = (prev == &"Levitate") or (not fighter.is_on_floor() and fighter.can_levitate())
	if fighter.input != null:
		fighter.input.consume(&"guard_kawarimi")


func physics_update(delta: float) -> StringName:
	if _levitating and fighter.can_levitate():
		fighter.velocity = fighter.velocity.move_toward(Vector2.ZERO, Fighter.LEVITATE_DECEL * delta)
		fighter.move_and_slide()
		if fighter.is_on_floor():
			_levitating = false
	else:
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.GROUND_FRICTION * delta)
		fighter.apply_gravity(delta)
		fighter.move_and_slide()
		if not fighter.is_on_floor():
			return &"Air"

	var fi: FighterInput = fighter.input
	if fi == null or not fi.is_pressed(&"guard_kawarimi"):
		if fighter.is_on_floor():
			return &"Idle"
		return &"Levitate" if _levitating and fighter.can_levitate() else &"Air"
	return &""
