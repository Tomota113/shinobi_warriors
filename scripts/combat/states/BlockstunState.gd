class_name BlockstunState
extends FighterState
## État de blocage après avoir paré un coup de face.


func physics_update(delta: float) -> StringName:
	if fighter.is_on_floor():
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.GROUND_FRICTION * delta)
	else:
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.AIR_DRAG * delta)
	fighter.apply_gravity(delta)
	fighter.move_and_slide()

	fighter.stun_ticks -= 1
	if fighter.stun_ticks <= 0:
		if not fighter.is_on_floor():
			return &"Air"
		var fi: FighterInput = fighter.input
		if fi != null and fi.is_pressed(&"guard_kawarimi"):
			return &"Guard"
		return &"Idle"
	return &""
