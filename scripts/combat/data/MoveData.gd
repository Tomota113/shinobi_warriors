class_name MoveData
extends Resource
## Données d'un coup de mêlée (frame data, dégâts, hitbox, annulations).

@export var id: StringName = &""
@export var animation: StringName = &""
@export var startup: int = 3
@export var active: int = 2
@export var recovery: int = 7
@export var damage: int = 10
@export var chakra_cost: int = 0
@export var hitstun: int = 12
@export var blockstun: int = 6
@export var hitstop: int = 4
@export var knockback: Vector2 = Vector2.ZERO
@export var launches: bool = false
@export var hitbox: Rect2 = Rect2()
@export var cancel_into: Array[StringName] = []
@export var move_impulse: Vector2 = Vector2.ZERO
@export var spawn_projectile: ProjectileData
@export var spawn_tick: int = 0
@export var projectile_count: int = 1
@export var projectile_spread_deg: float = 0.0
@export var projectile_burst_interval: int = 0
@export var multi_hit_interval: int = 0


func total_ticks() -> int:
	return startup + active + recovery
