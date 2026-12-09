class_name KOState
extends FighterState
## État final à 0 PV : tombe au sol et reste inactif.


func enter(_prev: StringName) -> void:
	fighter.active_move = null
	fighter.stun_ticks = 0


func physics_update(delta: float) -> StringName:
	if fighter.is_on_floor():
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.GROUND_FRICTION * delta)
	else:
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.AIR_DRAG * delta)
	fighter.apply_gravity(delta)
	fighter.move_and_slide()
	return &""
