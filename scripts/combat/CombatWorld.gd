class_name CombatWorld
extends Node
## Arbitre déterministe des collisions corps-à-corps et de la résolution des coups.

signal hit_landed(attacker: Fighter, defender: Fighter, move: MoveData, blocked: bool)
signal fighter_ko(loser: Fighter, winner: Fighter)

const CHAKRA_GAIN_ATTACKER: int = 3
const CHAKRA_GAIN_DEFENDER: int = 1

var fighters: Array[Fighter] = []
var _hit_registry: Dictionary = {}


func _ready() -> void:
	process_physics_priority = 10


func register_fighter(fighter: Fighter) -> void:
	if fighter != null and not fighters.has(fighter):
		fighters.append(fighter)


func _physics_process(delta: float) -> void:
	resolve_ground_separation(delta)
	resolve_hits()


func resolve_ground_separation(delta: float) -> void:
	var count: int = fighters.size()
	for i: int in range(count):
		var a: Fighter = fighters[i]
		if a == null or a.is_ko() or a.hitstop_ticks > 0 or not a.is_on_floor():
			continue
		for j: int in range(i + 1, count):
			var b: Fighter = fighters[j]
			if b == null or b.is_ko() or b.hitstop_ticks > 0 or not b.is_on_floor():
				continue
			var dx: float = b.global_position.x - a.global_position.x
			var abs_dx: float = absf(dx)
			if abs_dx < Fighter.BODY_WIDTH:
				var overlap: float = Fighter.BODY_WIDTH - abs_dx
				var push_dist: float = minf(overlap * 0.5, Fighter.SOFT_PUSH_SPEED * delta)
				var dir: float = 1.0 if dx >= 0.0 else -1.0
				a.move_and_collide(Vector2(-dir * push_dist, 0.0))
				b.move_and_collide(Vector2(dir * push_dist, 0.0))


func resolve_hits() -> void:
	var pending_hits: Array[Dictionary] = []

	for attacker: Fighter in fighters:
		if attacker == null or attacker.is_ko() or attacker.hitstop_ticks > 0:
			continue
		var move: MoveData = attacker.active_move
		if move == null:
			continue
		var hitbox: Rect2 = attacker.get_active_hitbox_world()
		if hitbox.size.x <= 0.0 or hitbox.size.y <= 0.0:
			continue

		var hit_targets: Array[int] = _get_or_reset_hit_targets(attacker)
		for defender: Fighter in fighters:
			if defender == null or defender == attacker or defender.team == attacker.team or defender.is_ko():
				continue
			var def_id: int = defender.get_instance_id()
			if def_id in hit_targets:
				continue
			if hitbox.intersects(defender.get_hurtbox_world()):
				hit_targets.append(def_id)
				pending_hits.append({
					"attacker": attacker,
					"defender": defender,
					"move": move,
				})

	for entry: Dictionary in pending_hits:
		var attacker: Fighter = entry["attacker"] as Fighter
		var defender: Fighter = entry["defender"] as Fighter
		var move: MoveData = entry["move"] as MoveData

		var blocked: bool = defender.receive_hit(attacker, move)
		attacker.mark_attack_connected()
		attacker.add_chakra(CHAKRA_GAIN_ATTACKER)
		defender.add_chakra(CHAKRA_GAIN_DEFENDER)

		var hs: int = maxi(0, move.hitstop)
		attacker.hitstop_ticks = maxi(attacker.hitstop_ticks, hs)
		defender.hitstop_ticks = maxi(defender.hitstop_ticks, hs)

		hit_landed.emit(attacker, defender, move, blocked)
		if defender.is_ko():
			fighter_ko.emit(defender, attacker)


func _get_or_reset_hit_targets(attacker: Fighter) -> Array[int]:
	var atk_id: int = attacker.get_instance_id()
	var move_inst: int = attacker.active_move_instance_id
	if not _hit_registry.has(atk_id):
		var empty_targets: Array[int] = []
		_hit_registry[atk_id] = {
			"move_id": move_inst,
			"targets": empty_targets,
		}
		return empty_targets

	var record: Dictionary = _hit_registry[atk_id] as Dictionary
	if int(record["move_id"]) != move_inst:
		record["move_id"] = move_inst
		(record["targets"] as Array[int]).clear()
	return record["targets"] as Array[int]
