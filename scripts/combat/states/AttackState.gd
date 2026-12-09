class_name AttackState
extends FighterState
## Exécution d'un MoveData : startup, active, recovery et annulations via buffer.

var _move: MoveData = null
var _started_in_air: bool = false


func enter(_prev: StringName) -> void:
	_move = fighter.pending_move
	fighter.pending_move = null
	fighter.attack_combo_index = fighter.pending_combo_index
	fighter.pending_combo_index = -1

	fighter.active_move = _move
	fighter.active_move_instance_id += 1
	fighter.attack_tick = 0
	fighter.attack_connected = false
	_started_in_air = not fighter.is_on_floor()

	if _move == null:
		return

	if _move.chakra_cost > 0:
		fighter.spend_chakra(_move.chakra_cost)

	var impulse_x: float = _move.move_impulse.x * float(fighter.facing)
	var impulse_y: float = _move.move_impulse.y if _move.move_impulse.y != 0.0 else fighter.velocity.y
	fighter.velocity = Vector2(impulse_x, impulse_y)


func exit() -> void:
	fighter.active_move = null
	fighter.attack_tick = 0
	fighter.attack_connected = false


func physics_update(delta: float) -> StringName:
	if _move == null:
		return &"Idle" if fighter.is_on_floor() else &"Air"

	fighter.attack_tick += 1

	var in_cancel_window: bool = (
		(fighter.attack_connected and fighter.attack_tick >= _move.startup)
		or fighter.attack_tick >= _move.startup + _move.active
	)
	if in_cancel_window:
		var cancel_next: StringName = _try_cancel_from_input()
		if cancel_next != &"":
			return cancel_next

	if fighter.is_on_floor():
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.GROUND_FRICTION * delta)
	else:
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.AIR_DRAG * delta)
	fighter.apply_gravity(delta)
	fighter.move_and_slide()

	if _started_in_air and fighter.is_on_floor():
		fighter.recharge_air_jumps()
		return &"Idle"

	if fighter.attack_tick >= _move.total_ticks():
		return &"Idle" if fighter.is_on_floor() else &"Air"
	return &""


func _try_cancel_from_input() -> StringName:
	var fi: FighterInput = fighter.input
	var form: FormData = fighter.current_form()
	if fi == null or form == null or not fi.buffered(&"attack_melee"):
		return &""

	if fi.move.x * float(fighter.facing) > 0.5 and form.smash != null and form.smash.id in _move.cancel_into:
		fi.consume(&"attack_melee")
		fighter.queue_move(form.smash, -1)
		return &"Attack"

	if fighter.attack_combo_index >= 0 and fighter.attack_combo_index + 1 < form.combo.size():
		var next_move: MoveData = form.combo[fighter.attack_combo_index + 1]
		if next_move != null and next_move.id in _move.cancel_into:
			fi.consume(&"attack_melee")
			fighter.queue_move(next_move, fighter.attack_combo_index + 1)
			return &"Attack"

	return &""
