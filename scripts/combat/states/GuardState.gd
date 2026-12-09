class_name GuardState
extends FighterState
## Garde au sol : maintient l'orientation courante et réduit les dégâts frontaux de 80 %.


func physics_update(delta: float) -> StringName:
	fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.GROUND_FRICTION * delta)
	fighter.apply_gravity(delta)
	fighter.move_and_slide()

	if not fighter.is_on_floor():
		return &"Air"

	var fi: FighterInput = fighter.input
	if fi == null or not fi.is_pressed(&"guard_kawarimi"):
		return &"Idle"
	return &""
