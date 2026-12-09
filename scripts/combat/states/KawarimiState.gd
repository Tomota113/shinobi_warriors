class_name KawarimiState
extends FighterState
## Permutation (Kawarimi) : 25 chakra, 10 ticks d'invincibilité, téléportation dans le dos.


func enter(_prev: StringName) -> void:
	var origin: Vector2 = fighter.global_position
	fighter.spawn_kawarimi_log(origin)
	fighter.spend_chakra(Fighter.KAWARIMI_COST)
	fighter.kawarimi_cooldown_ticks = Fighter.KAWARIMI_COOLDOWN_TICKS
	fighter.invincible_ticks = Fighter.KAWARIMI_INVINCIBLE_TICKS
	fighter.stun_ticks = 0
	fighter.active_move = null
	fighter.velocity = Vector2.ZERO

	var opp: Fighter = fighter.opponent
	if opp != null:
		var raw_x: float = opp.global_position.x - float(opp.facing) * Fighter.KAWARIMI_BEHIND_OFFSET
		var clamped_x: float = clampf(raw_x, Fighter.ARENA_MIN_X, Fighter.ARENA_MAX_X)
		fighter.global_position = Vector2(clamped_x, opp.global_position.y)
		var dx: float = opp.global_position.x - fighter.global_position.x
		fighter.facing = (1 if dx > 0.0 else -1) if absf(dx) > 1.0 else opp.facing


func physics_update(_delta: float) -> StringName:
	fighter.velocity = Vector2.ZERO
	if fighter.test_move(fighter.global_transform, Vector2(0.0, 2.0)):
		fighter.recharge_air_jumps()
		return &"Idle"
	return fighter.air_return_state()
