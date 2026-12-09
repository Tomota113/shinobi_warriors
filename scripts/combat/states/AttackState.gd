class_name AttackState
extends FighterState
## Exécution d'un MoveData : startup, active, recovery, projectiles et annulations via buffer.

var _move: MoveData = null
var _started_in_air: bool = false
var _from_levitate: bool = false
var _projectiles_spawned: int = 0


func enter(prev: StringName) -> void:
	_move = fighter.pending_move
	fighter.pending_move = null
	fighter.attack_combo_index = fighter.pending_combo_index
	fighter.pending_combo_index = -1

	fighter.active_move = _move
	fighter.active_move_instance_id += 1
	fighter.attack_tick = 0
	fighter.attack_connected = false
	_started_in_air = not fighter.is_on_floor()
	_from_levitate = (prev == &"Levitate") or (_from_levitate and prev == &"Attack")
	_projectiles_spawned = 0

	if _move == null:
		return

	var form: FormData = fighter.current_form()
	if form != null and _move == form.ultimate:
		fighter.chakra = 0
	elif _move.chakra_cost > 0:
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
		return _exit_state()

	fighter.attack_tick += 1
	_process_projectile_spawns()

	var in_cancel_window: bool = (
		(fighter.attack_connected and fighter.attack_tick >= _move.startup)
		or fighter.attack_tick >= _move.startup + _move.active
	)
	if in_cancel_window:
		var cancel_next: StringName = _try_cancel_from_input()
		if cancel_next != &"":
			return cancel_next

	if _from_levitate and fighter.can_levitate():
		fighter.velocity.x = move_toward(fighter.velocity.x, 0.0, Fighter.AIR_DRAG * delta)
		fighter.velocity.y = move_toward(fighter.velocity.y, 0.0, Fighter.AIR_DRAG * delta)
		fighter.move_and_slide()
		if fighter.is_on_floor() and fighter.velocity.y >= 0.0:
			fighter.recharge_air_jumps()
			return &"Idle"
	else:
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
		return _exit_state()
	return &""


func _exit_state() -> StringName:
	if fighter.is_on_floor():
		return &"Idle"
	if _from_levitate and fighter.can_levitate():
		return &"Levitate"
	return &"Air"


func _process_projectile_spawns() -> void:
	if _move.spawn_projectile == null:
		return
	var count: int = maxi(1, _move.projectile_count)
	if _projectiles_spawned >= count:
		return

	if _move.projectile_burst_interval > 0 and count > 1:
		while _projectiles_spawned < count:
			var trigger_tick: int = _move.spawn_tick + _projectiles_spawned * _move.projectile_burst_interval
			if fighter.attack_tick < trigger_tick:
				break
			_spawn_single_projectile(_move.spawn_projectile, 0.0)
			_projectiles_spawned += 1
		return

	if fighter.attack_tick < _move.spawn_tick:
		return

	if count == 1 or _move.projectile_spread_deg <= 0.0:
		for _i: int in range(count):
			_spawn_single_projectile(_move.spawn_projectile, 0.0)
	else:
		var spread_rad: float = deg_to_rad(_move.projectile_spread_deg)
		for i: int in range(count):
			var t: float = float(i) / float(count - 1) - 0.5
			_spawn_single_projectile(_move.spawn_projectile, t * spread_rad)
	_projectiles_spawned = count


func _spawn_single_projectile(proj_data: ProjectileData, angle_offset_rad: float) -> void:
	var spawn_pos: Vector2 = fighter.get_center_world() + Vector2(
		float(fighter.facing) * (Fighter.BODY_WIDTH * 0.5 + 8.0),
		-2.0
	)
	var base_vel: Vector2 = Vector2(proj_data.velocity.x * float(fighter.facing), proj_data.velocity.y)
	var final_vel: Vector2 = base_vel.rotated(angle_offset_rad) if absf(angle_offset_rad) > 0.0001 else base_vel
	fighter.request_projectile(proj_data, spawn_pos, final_vel)


func _try_cancel_from_input() -> StringName:
	var fi: FighterInput = fighter.input
	var form: FormData = fighter.current_form()
	if fi == null or form == null:
		return &""

	if fighter.attack_connected:
		if (
			fi.buffered(&"jutsu_sp1")
			and form.sp1 != null
			and form.sp1.id in _move.cancel_into
			and fighter.chakra >= form.sp1.chakra_cost
		):
			fi.consume(&"jutsu_sp1")
			fighter.queue_move(form.sp1, -1)
			return &"Attack"
		if (
			fi.buffered(&"jutsu_sp2")
			and form.sp2 != null
			and form.sp2.id in _move.cancel_into
			and fighter.chakra >= form.sp2.chakra_cost
		):
			fi.consume(&"jutsu_sp2")
			fighter.queue_move(form.sp2, -1)
			return &"Attack"

	if not fi.buffered(&"attack_melee"):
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
