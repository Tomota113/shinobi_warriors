class_name IdleState
extends FighterState
## État au sol immobile : observe l'adversaire et déclenche les actions de base.


func enter(_prev: StringName) -> void:
	fighter.recharge_air_jumps()
	fighter.update_facing_towards_opponent()


func physics_update(delta: float) -> StringName:
	fighter.recharge_air_jumps()
	fighter.update_facing_towards_opponent()

	var fi: FighterInput = fighter.input
	var form: FormData = fighter.current_form()
	if fi != null:
		if fi.buffered(&"awaken_ultimate"):
			fi.consume(&"awaken_ultimate")
			var next_awaken: StringName = fighter.try_awaken_or_ultimate()
			if next_awaken != &"":
				return next_awaken
		if fi.buffered(&"jutsu_sp1"):
			fi.consume(&"jutsu_sp1")
			if form != null and fighter.try_start_move(form.sp1, -1):
				return &"Attack"
		if fi.buffered(&"jutsu_sp2"):
			fi.consume(&"jutsu_sp2")
			if form != null and fighter.try_start_move(form.sp2, -1):
				return &"Attack"
		if fi.is_pressed(&"guard_kawarimi"):
			return &"Guard"
		if fi.is_pressed(&"chakra_charge"):
			return &"Charge"
		if fi.buffered(&"chakra_dash"):
			fi.consume(&"chakra_dash")
			if fighter.can_dash():
				return &"Dash"
		if fi.buffered(&"attack_projectile"):
			fi.consume(&"attack_projectile")
			if form != null and fighter.try_start_move(form.projectile, -1):
				return &"Attack"
		if fi.buffered(&"attack_melee"):
			fi.consume(&"attack_melee")
			if fighter.queue_combo_start():
				return &"Attack"
		if fi.buffered(&"jump"):
			fi.consume(&"jump")
			fighter.velocity.y = Fighter.JUMP_VELOCITY
			fighter.move_and_slide()
			return &"Air"
		if absf(fi.move.x) > 0.1:
			return &"Run"

	fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.GROUND_FRICTION * delta)
	fighter.apply_gravity(delta)
	fighter.move_and_slide()

	if not fighter.is_on_floor():
		return &"Air"
	return &""
