class_name CombatWorld
extends Node
## Arbitre déterministe des collisions (mêlée et projectiles) et de la résolution des coups.

signal hit_landed(attacker: Fighter, defender: Fighter, move: MoveData, blocked: bool)
signal fighter_ko(loser: Fighter, winner: Fighter)
signal projectiles_clashed(a: Projectile, b: Projectile)

const CHAKRA_GAIN_ATTACKER: int = 3
const CHAKRA_GAIN_DEFENDER: int = 1

var fighters: Array[Fighter] = []
var projectiles: Array[Projectile] = []
var projectile_parent: Node = null
var _hit_registry: Dictionary = {}


func _ready() -> void:
	process_physics_priority = 10


func register_fighter(fighter: Fighter) -> void:
	if fighter != null and not fighters.has(fighter):
		fighters.append(fighter)
		var cb: Callable = _on_projectile_requested.bind(fighter)
		if not fighter.projectile_requested.is_connected(cb):
			fighter.projectile_requested.connect(cb)


func register_projectile(proj: Projectile) -> void:
	if proj != null and not projectiles.has(proj):
		projectiles.append(proj)


func spawn_projectile(
	data: ProjectileData,
	owner_fighter: Fighter,
	spawn_pos: Vector2,
	facing: int,
	custom_velocity: Vector2 = Vector2.ZERO
) -> Projectile:
	if data == null:
		return null
	var proj: Projectile = Projectile.new()
	var team: int = owner_fighter.team if owner_fighter != null else 0
	var vel: Vector2 = custom_velocity if custom_velocity != Vector2.ZERO else Vector2(data.velocity.x * float(facing), data.velocity.y)
	proj.setup(data, owner_fighter, team, facing, vel)
	proj.global_position = spawn_pos

	var parent_node: Node = projectile_parent if projectile_parent != null else get_parent()
	if parent_node != null:
		parent_node.add_child(proj)
	register_projectile(proj)
	return proj


func _on_projectile_requested(data: ProjectileData, spawn_pos: Vector2, velocity: Vector2, owner_fighter: Fighter) -> void:
	var dir: int = owner_fighter.facing if owner_fighter != null else 1
	spawn_projectile(data, owner_fighter, spawn_pos, dir, velocity)


func _physics_process(delta: float) -> void:
	_prune_projectiles()
	resolve_ground_separation(delta)
	resolve_projectile_clashes()
	_prune_projectiles()
	resolve_hits()
	_prune_projectiles()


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


func resolve_projectile_clashes() -> void:
	var count: int = projectiles.size()
	for i: int in range(count):
		var a: Projectile = projectiles[i]
		if not is_instance_valid(a) or a.is_destroyed:
			continue
		for j: int in range(i + 1, count):
			var b: Projectile = projectiles[j]
			if not is_instance_valid(b) or b.is_destroyed or a.is_destroyed:
				continue
			if a.team == b.team:
				continue
			if a.get_hitbox_world().intersects(b.get_hitbox_world()):
				var a_major: bool = a.is_major()
				var b_major: bool = b.is_major()
				if a_major and b_major:
					a.destroy()
					b.destroy()
					projectiles_clashed.emit(a, b)
				elif a_major and not b_major:
					b.destroy()
				elif not a_major and b_major:
					a.destroy()
				else:
					a.destroy()
					b.destroy()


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

		var active_elapsed: int = maxi(0, attacker.attack_tick - move.startup)
		var is_intermediate: bool = (
			move.multi_hit_interval > 0
			and (active_elapsed + move.multi_hit_interval) < move.active
		)
		var hit_targets: Array[int] = _get_or_reset_hit_targets(attacker, move, active_elapsed)
		for defender: Fighter in fighters:
			if (
				defender == null
				or defender == attacker
				or defender.team == attacker.team
				or defender.is_ko()
				or defender.is_invincible()
			):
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
					"intermediate": is_intermediate,
				})

	for entry: Dictionary in pending_hits:
		var attacker: Fighter = entry["attacker"] as Fighter
		var defender: Fighter = entry["defender"] as Fighter
		var move: MoveData = entry["move"] as MoveData
		var is_intermediate: bool = bool(entry["intermediate"])

		var blocked: bool = defender.receive_hit(attacker, move)
		attacker.mark_attack_connected()
		attacker.add_chakra(CHAKRA_GAIN_ATTACKER)
		defender.add_chakra(CHAKRA_GAIN_DEFENDER)

		var hs: int = mini(maxi(0, move.hitstop), 2) if is_intermediate else maxi(0, move.hitstop)
		attacker.hitstop_ticks = maxi(attacker.hitstop_ticks, hs)
		defender.hitstop_ticks = maxi(defender.hitstop_ticks, hs)

		hit_landed.emit(attacker, defender, move, blocked)
		if defender.is_ko():
			fighter_ko.emit(defender, attacker)

	_resolve_projectile_hits()


func _resolve_projectile_hits() -> void:
	for proj: Projectile in projectiles:
		if not is_instance_valid(proj) or proj.is_destroyed:
			continue
		if proj.data == null or proj.data.hit == null:
			continue
		var p_box: Rect2 = proj.get_hitbox_world()
		var hit_move: MoveData = proj.data.hit

		for defender: Fighter in fighters:
			if (
				defender == null
				or defender == proj.owner_fighter
				or defender.team == proj.team
				or defender.is_ko()
				or defender.is_invincible()
			):
				continue
			var def_id: int = defender.get_instance_id()
			if def_id in proj.hit_target_ids:
				continue
			if p_box.intersects(defender.get_hurtbox_world()):
				proj.hit_target_ids.append(def_id)
				var blocked: bool = defender.receive_hit(proj.owner_fighter, hit_move, true, proj.get_hit_direction())
				if proj.owner_fighter != null:
					proj.owner_fighter.add_chakra(CHAKRA_GAIN_ATTACKER)
				defender.add_chakra(CHAKRA_GAIN_DEFENDER)

				var hs: int = maxi(0, hit_move.hitstop)
				if proj.owner_fighter != null:
					proj.owner_fighter.hitstop_ticks = maxi(proj.owner_fighter.hitstop_ticks, hs)
				defender.hitstop_ticks = maxi(defender.hitstop_ticks, hs)

				hit_landed.emit(proj.owner_fighter, defender, hit_move, blocked)
				if defender.is_ko():
					fighter_ko.emit(defender, proj.owner_fighter)
				if not proj.is_piercing():
					proj.destroy()
					break


func _prune_projectiles() -> void:
	var alive: Array[Projectile] = []
	for p: Projectile in projectiles:
		if is_instance_valid(p) and not p.is_destroyed:
			alive.append(p)
	projectiles = alive


func _get_or_reset_hit_targets(attacker: Fighter, move: MoveData, active_elapsed: int) -> Array[int]:
	var atk_id: int = attacker.get_instance_id()
	var move_inst: int = attacker.active_move_instance_id
	var phase: int = int(active_elapsed / move.multi_hit_interval) if move.multi_hit_interval > 0 else 0

	if not _hit_registry.has(atk_id):
		var empty_targets: Array[int] = []
		_hit_registry[atk_id] = {
			"move_id": move_inst,
			"phase": phase,
			"targets": empty_targets,
		}
		return empty_targets

	var record: Dictionary = _hit_registry[atk_id] as Dictionary
	if int(record["move_id"]) != move_inst or int(record["phase"]) != phase:
		record["move_id"] = move_inst
		record["phase"] = phase
		(record["targets"] as Array[int]).clear()
	return record["targets"] as Array[int]
